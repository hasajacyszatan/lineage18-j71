#define LOG_TAG "android.hardware.sensors@1.0-service.j71"

#include "Sensors.h"

#include <android-base/logging.h>
#include <hidl/HidlTransportSupport.h>

using android::hardware::configureRpcThreadpool;
using android::hardware::joinRpcThreadpool;
using android::hardware::sensors::V1_0::ISensors;
using android::hardware::sensors::V1_0::implementation::Sensors;

int main() {
    configureRpcThreadpool(4, true);
    android::sp<ISensors> service = new Sensors();
    android::status_t status = service->registerAsService();
    if (status != android::OK) {
        LOG(FATAL) << "Failed to register j71 ISensors service: " << status;
    }
    joinRpcThreadpool();
    return 0;
}
