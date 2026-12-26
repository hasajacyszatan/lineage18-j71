#pragma once

#include <android/hardware/sensors/1.0/ISensors.h>
#include <hidl/Status.h>
#include <array>
#include <atomic>
#include <condition_variable>
#include <mutex>
#include <string>

namespace android::hardware::sensors::V1_0::implementation {

class Sensors : public ISensors {
  public:
    Sensors();

    Return<void> getSensorsList(getSensorsList_cb _hidl_cb) override;
    Return<Result> setOperationMode(OperationMode mode) override;
    Return<Result> activate(int32_t sensorHandle, bool enabled) override;
    Return<void> poll(int32_t maxCount, poll_cb _hidl_cb) override;
    Return<Result> batch(int32_t sensorHandle, int64_t samplingPeriodNs,
                         int64_t maxReportLatencyNs) override;
    Return<Result> flush(int32_t sensorHandle) override;
    Return<Result> injectSensorData(const Event& event) override;
    Return<void> registerDirectChannel(const SharedMemInfo& mem,
                                       registerDirectChannel_cb _hidl_cb) override;
    Return<Result> unregisterDirectChannel(int32_t channelHandle) override;
    Return<void> configDirectReport(int32_t sensorHandle, int32_t channelHandle,
                                    RateLevel rate, configDirectReport_cb _hidl_cb) override;

  private:
    struct IioPaths {
        std::string accel;
        std::string gyro;
        std::string magn;
        std::string als;
        float accelScale = 0.000149637f;
        float gyroScale = 0.000000266f;
        float magnScale = 0.000000152f;
    };

    void discoverIio();
    bool readEvent(int handle, Event& out);

    IioPaths mPaths;
    std::mutex mLock;
    std::condition_variable mCv;
    std::array<bool, 4> mEnabled{};
    std::array<int64_t, 4> mPeriodNs{20000000, 20000000, 50000000, 200000000};
    std::array<bool, 4> mFlushPending{};
};

}  // namespace android::hardware::sensors::V1_0::implementation
