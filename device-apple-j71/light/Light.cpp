#define LOG_TAG "android.hardware.light@2.0-service.j71"

#include "Light.h"

#include <android-base/file.h>
#include <android-base/logging.h>
#include <android-base/strings.h>

#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include <string>

namespace android::hardware::light::V2_0::implementation {

namespace {

constexpr const char* kBacklightDir =
    "/sys/class/backlight/20a110000.i2c:pmic@3c:backlight@600";
constexpr const char* kBrightnessPath =
    "/sys/class/backlight/20a110000.i2c:pmic@3c:backlight@600/brightness";
constexpr const char* kMaxBrightnessPath =
    "/sys/class/backlight/20a110000.i2c:pmic@3c:backlight@600/max_brightness";
constexpr const char* kBlPowerPath =
    "/sys/class/backlight/20a110000.i2c:pmic@3c:backlight@600/bl_power";

constexpr int kFbBlankUnblank = 0;
constexpr int kFbBlankPowerdown = 4;
constexpr int kDefaultMaxBrightness = 2047;

uint32_t rgbToBrightness(const LightState& state) {
    uint32_t color = state.color;
    uint32_t r = (color >> 16) & 0xff;
    uint32_t g = (color >> 8) & 0xff;
    uint32_t b = color & 0xff;
    return ((77 * r) + (150 * g) + (29 * b)) >> 8;
}

bool writeInt(const char* path, int value) {
    return android::base::WriteStringToFile(std::to_string(value) + "\n", path, true);
}

}  // namespace

Light::Light() : mMaxBrightness(kDefaultMaxBrightness) {
    std::string content;
    if (android::base::ReadFileToString(kMaxBrightnessPath, &content)) {
        int val = std::atoi(android::base::Trim(content).c_str());
        if (val > 0) {
            mMaxBrightness = val;
        }
    }
    LOG(INFO) << "Initialized j71 backlight HAL (" << kBacklightDir
              << ", max_brightness=" << mMaxBrightness << ")";
}

Return<Status> Light::setLight(Type type, const LightState& state) {
    if (type != Type::BACKLIGHT) {
        return Status::LIGHT_NOT_SUPPORTED;
    }

    std::lock_guard<std::mutex> lock(mLock);
    uint32_t level = rgbToBrightness(state);
    int scaled = 0;
    if (level > 0) {
        scaled = static_cast<int>((level * static_cast<uint32_t>(mMaxBrightness) + 127) / 255);
        scaled = std::clamp(scaled, 1, mMaxBrightness);
    }

    if (scaled == 0) {
        if (!writeInt(kBrightnessPath, 0)) {
            LOG(ERROR) << "Failed to write 0 to " << kBrightnessPath;
            return Status::UNKNOWN;
        }
        writeInt(kBlPowerPath, kFbBlankPowerdown);
    } else {
        writeInt(kBlPowerPath, kFbBlankUnblank);
        if (!writeInt(kBrightnessPath, scaled)) {
            LOG(ERROR) << "Failed to write " << scaled << " to " << kBrightnessPath;
            return Status::UNKNOWN;
        }
    }
    return Status::SUCCESS;
}

Return<void> Light::getSupportedTypes(getSupportedTypes_cb _hidl_cb) {
    hidl_vec<Type> types{Type::BACKLIGHT};
    _hidl_cb(types);
    return Void();
}

}  // namespace android::hardware::light::V2_0::implementation
