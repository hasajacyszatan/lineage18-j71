#define LOG_TAG "android.hardware.sensors@1.0-service.j71"

#include "Sensors.h"

#include <android-base/file.h>
#include <android-base/logging.h>
#include <android-base/strings.h>
#include <dirent.h>
#include <time.h>

#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <vector>

namespace android::hardware::sensors::V1_0::implementation {

namespace {

constexpr int32_t kHandleAccel = 0;
constexpr int32_t kHandleGyro = 1;
constexpr int32_t kHandleMagn = 2;
constexpr int32_t kHandleAls = 3;

int64_t nowNs() {
    struct timespec ts{};
    clock_gettime(CLOCK_BOOTTIME, &ts);
    return static_cast<int64_t>(ts.tv_sec) * 1000000000LL + ts.tv_nsec;
}

bool readFloat(const std::string& path, float& out) {
    std::string content;
    if (!android::base::ReadFileToString(path, &content)) return false;
    out = std::strtof(android::base::Trim(content).c_str(), nullptr);
    return true;
}

}  // namespace

Sensors::Sensors() {
    discoverIio();
}

void Sensors::discoverIio() {
    DIR* dir = opendir("/sys/bus/iio/devices");
    if (!dir) {
        LOG(WARNING) << "No /sys/bus/iio/devices directory found";
        return;
    }
    struct dirent* ent;
    while ((ent = readdir(dir)) != nullptr) {
        if (strncmp(ent->d_name, "iio:device", 10) != 0) continue;
        std::string base = std::string("/sys/bus/iio/devices/") + ent->d_name;
        std::string name;
        if (!android::base::ReadFileToString(base + "/name", &name)) continue;
        name = android::base::Trim(name);
        if (name == "apple-oscar-accel") {
            mPaths.accel = base;
            readFloat(base + "/in_accel_scale", mPaths.accelScale);
        } else if (name == "apple-oscar-gyro") {
            mPaths.gyro = base;
            readFloat(base + "/in_anglvel_scale", mPaths.gyroScale);
        } else if (name == "apple-oscar-magn") {
            mPaths.magn = base;
            readFloat(base + "/in_magn_scale", mPaths.magnScale);
        } else if (name == "ct819") {
            mPaths.als = base;
        }
    }
    closedir(dir);
    LOG(INFO) << "Discovered IIO: accel=" << mPaths.accel << " gyro=" << mPaths.gyro
              << " magn=" << mPaths.magn << " als=" << mPaths.als;
}

Return<void> Sensors::getSensorsList(getSensorsList_cb _hidl_cb) {
    {
        std::lock_guard<std::mutex> lock(mLock);
        if (mPaths.accel.empty() && mPaths.gyro.empty() && mPaths.magn.empty() &&
            mPaths.als.empty()) {
            discoverIio();
        }
    }
    std::vector<SensorInfo> list;
    if (!mPaths.accel.empty()) {
        SensorInfo s{};
        s.sensorHandle = kHandleAccel;
        s.name = "Apple Oscar Accelerometer";
        s.vendor = "Apple";
        s.version = 1;
        s.type = SensorType::ACCELEROMETER;
        s.typeAsString = "android.sensor.accelerometer";
        s.maxRange = 78.4f;
        s.resolution = mPaths.accelScale;
        s.power = 0.2f;
        s.minDelay = 10000;
        s.maxDelay = 1000000;
        s.flags = static_cast<uint32_t>(SensorFlagBits::CONTINUOUS_MODE);
        list.push_back(s);
    }
    if (!mPaths.gyro.empty()) {
        SensorInfo s{};
        s.sensorHandle = kHandleGyro;
        s.name = "Apple Oscar Gyroscope";
        s.vendor = "Apple";
        s.version = 1;
        s.type = SensorType::GYROSCOPE;
        s.typeAsString = "android.sensor.gyroscope";
        s.maxRange = 34.9f;
        s.resolution = mPaths.gyroScale;
        s.power = 0.5f;
        s.minDelay = 10000;
        s.maxDelay = 1000000;
        s.flags = static_cast<uint32_t>(SensorFlagBits::CONTINUOUS_MODE);
        list.push_back(s);
    }
    if (!mPaths.magn.empty()) {
        SensorInfo s{};
        s.sensorHandle = kHandleMagn;
        s.name = "Apple Oscar Magnetometer";
        s.vendor = "Apple";
        s.version = 1;
        s.type = SensorType::MAGNETIC_FIELD;
        s.typeAsString = "android.sensor.magnetic_field";
        s.maxRange = 4900.0f;
        s.resolution = mPaths.magnScale;
        s.power = 0.5f;
        s.minDelay = 20000;
        s.maxDelay = 1000000;
        s.flags = static_cast<uint32_t>(SensorFlagBits::CONTINUOUS_MODE);
        list.push_back(s);
    }
    if (!mPaths.als.empty()) {
        SensorInfo s{};
        s.sensorHandle = kHandleAls;
        s.name = "Apple CT819 Light Sensor";
        s.vendor = "Apple";
        s.version = 1;
        s.type = SensorType::LIGHT;
        s.typeAsString = "android.sensor.light";
        s.maxRange = 30000.0f;
        s.resolution = 1.0f;
        s.power = 0.1f;
        s.minDelay = 0;
        s.maxDelay = 1000000;
        s.flags = static_cast<uint32_t>(SensorFlagBits::ON_CHANGE_MODE);
        list.push_back(s);
    }
    _hidl_cb(list);
    return Void();
}

Return<Result> Sensors::setOperationMode(OperationMode mode) {
    return mode == OperationMode::NORMAL ? Result::OK : Result::BAD_VALUE;
}

Return<Result> Sensors::activate(int32_t sensorHandle, bool enabled) {
    if (sensorHandle < 0 || sensorHandle >= 4) return Result::BAD_VALUE;
    {
        std::lock_guard<std::mutex> lock(mLock);
        mEnabled[sensorHandle] = enabled;
    }
    mCv.notify_all();
    return Result::OK;
}

Return<Result> Sensors::batch(int32_t sensorHandle, int64_t samplingPeriodNs,
                              int64_t /*maxReportLatencyNs*/) {
    if (sensorHandle < 0 || sensorHandle >= 4) return Result::BAD_VALUE;
    std::lock_guard<std::mutex> lock(mLock);
    mPeriodNs[sensorHandle] = std::max<int64_t>(samplingPeriodNs, 10000000LL);
    return Result::OK;
}

Return<Result> Sensors::flush(int32_t sensorHandle) {
    if (sensorHandle < 0 || sensorHandle >= 4) return Result::BAD_VALUE;
    {
        std::lock_guard<std::mutex> lock(mLock);
        if (!mEnabled[sensorHandle]) return Result::BAD_VALUE;
        mFlushPending[sensorHandle] = true;
    }
    mCv.notify_all();
    return Result::OK;
}

bool Sensors::readEvent(int handle, Event& out) {
    float x = 0, y = 0, z = 0;
    out = Event{};
    out.sensorHandle = handle;
    out.timestamp = nowNs();

    if (handle == kHandleAccel && !mPaths.accel.empty()) {
        if (!readFloat(mPaths.accel + "/in_accel_x_raw", x) ||
            !readFloat(mPaths.accel + "/in_accel_y_raw", y) ||
            !readFloat(mPaths.accel + "/in_accel_z_raw", z)) return false;
        out.sensorType = SensorType::ACCELEROMETER;
        out.u.vec3.x = x * mPaths.accelScale;
        out.u.vec3.y = y * mPaths.accelScale;
        out.u.vec3.z = z * mPaths.accelScale;
        out.u.vec3.status = SensorStatus::ACCURACY_HIGH;
        return true;
    }
    if (handle == kHandleGyro && !mPaths.gyro.empty()) {
        if (!readFloat(mPaths.gyro + "/in_anglvel_x_raw", x) ||
            !readFloat(mPaths.gyro + "/in_anglvel_y_raw", y) ||
            !readFloat(mPaths.gyro + "/in_anglvel_z_raw", z)) return false;
        out.sensorType = SensorType::GYROSCOPE;
        out.u.vec3.x = x * mPaths.gyroScale;
        out.u.vec3.y = y * mPaths.gyroScale;
        out.u.vec3.z = z * mPaths.gyroScale;
        out.u.vec3.status = SensorStatus::ACCURACY_HIGH;
        return true;
    }
    if (handle == kHandleMagn && !mPaths.magn.empty()) {
        if (!readFloat(mPaths.magn + "/in_magn_x_raw", x) ||
            !readFloat(mPaths.magn + "/in_magn_y_raw", y) ||
            !readFloat(mPaths.magn + "/in_magn_z_raw", z)) return false;
        out.sensorType = SensorType::MAGNETIC_FIELD;
        out.u.vec3.x = x * mPaths.magnScale;
        out.u.vec3.y = y * mPaths.magnScale;
        out.u.vec3.z = z * mPaths.magnScale;
        out.u.vec3.status = SensorStatus::ACCURACY_MEDIUM;
        return true;
    }
    if (handle == kHandleAls && !mPaths.als.empty()) {
        float lux = 0;
        if (!readFloat(mPaths.als + "/in_illuminance_input", lux)) return false;
        out.sensorType = SensorType::LIGHT;
        out.u.scalar = lux;
        return true;
    }
    return false;
}

Return<void> Sensors::poll(int32_t maxCount, poll_cb _hidl_cb) {
    if (maxCount <= 0) {
        {
            std::lock_guard<std::mutex> lock(mLock);
            mEnabled.fill(false);
            mFlushPending.fill(false);
        }
        mCv.notify_all();
        hidl_vec<Event> empty{};
        hidl_vec<SensorInfo> dynamic{};
        _hidl_cb(Result::BAD_VALUE, empty, dynamic);
        return Void();
    }

    std::vector<Event> events;
    std::array<bool, 4> enabled{};
    std::array<bool, 4> flush{};
    int64_t sleepNs = 20000000LL;

    {
        std::unique_lock<std::mutex> lock(mLock);
        bool active = mCv.wait_for(lock, std::chrono::milliseconds(500), [&]() {
            for (int i = 0; i < 4; i++) {
                if (mEnabled[i] || mFlushPending[i]) return true;
            }
            return false;
        });
        if (!active) {
            hidl_vec<Event> empty{};
            hidl_vec<SensorInfo> dynamic{};
            _hidl_cb(Result::OK, empty, dynamic);
            return Void();
        }
        enabled = mEnabled;
        flush = mFlushPending;
        mFlushPending.fill(false);
        sleepNs = 500000000LL;
        for (int i = 0; i < 4; i++) {
            if (enabled[i]) sleepNs = std::min(sleepNs, mPeriodNs[i]);
        }
    }

    for (int i = 0; i < 4 && static_cast<int32_t>(events.size()) < maxCount; i++) {
        if (flush[i]) {
            Event fe{};
            fe.sensorHandle = i;
            fe.sensorType = SensorType::META_DATA;
            fe.u.meta.what = MetaDataEventType::META_DATA_FLUSH_COMPLETE;
            events.push_back(fe);
        }
    }

    if (events.empty()) {
        std::unique_lock<std::mutex> lock(mLock);
        mCv.wait_for(lock, std::chrono::nanoseconds(sleepNs));
        enabled = mEnabled;
    }

    for (int i = 0; i < 4 && static_cast<int32_t>(events.size()) < maxCount; i++) {
        if (!enabled[i]) continue;
        Event ev{};
        if (readEvent(i, ev)) events.push_back(ev);
    }

    hidl_vec<Event> out(events);
    hidl_vec<SensorInfo> dynamic{};
    _hidl_cb(Result::OK, out, dynamic);
    return Void();
}

Return<Result> Sensors::injectSensorData(const Event&) {
    return Result::INVALID_OPERATION;
}

Return<void> Sensors::registerDirectChannel(const SharedMemInfo&,
                                            registerDirectChannel_cb _hidl_cb) {
    _hidl_cb(Result::INVALID_OPERATION, -1);
    return Void();
}

Return<Result> Sensors::unregisterDirectChannel(int32_t) {
    return Result::INVALID_OPERATION;
}

Return<void> Sensors::configDirectReport(int32_t, int32_t, RateLevel,
                                         configDirectReport_cb _hidl_cb) {
    _hidl_cb(Result::INVALID_OPERATION, -1);
    return Void();
}

}  // namespace android::hardware::sensors::V1_0::implementation
