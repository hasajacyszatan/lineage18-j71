#pragma once

#include <android/hardware/light/2.0/ILight.h>
#include <hidl/Status.h>
#include <mutex>

namespace android::hardware::light::V2_0::implementation {

class Light : public ILight {
  public:
    Light();

    Return<Status> setLight(Type type, const LightState& state) override;
    Return<void> getSupportedTypes(getSupportedTypes_cb _hidl_cb) override;

  private:
    int mMaxBrightness;
    std::mutex mLock;
};

}  // namespace android::hardware::light::V2_0::implementation
