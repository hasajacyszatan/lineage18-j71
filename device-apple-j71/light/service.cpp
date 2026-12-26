#define LOG_TAG "android.hardware.light@2.0-service.j71"

#include "Light.h"

#include <android-base/logging.h>
#include <hidl/HidlTransportSupport.h>

using android::hardware::configureRpcThreadpool;
using android::hardware::joinRpcThreadpool;
using android::hardware::light::V2_0::ILight;
using android::hardware::light::V2_0::implementation::Light;

int main() {
    configureRpcThreadpool(1, true);
    android::sp<ILight> service = new Light();
    android::status_t status = service->registerAsService();
    if (status != android::OK) {
        LOG(FATAL) << "Failed to register j71 ILight service: " << status;
    }
    joinRpcThreadpool();
    return 0;
}
