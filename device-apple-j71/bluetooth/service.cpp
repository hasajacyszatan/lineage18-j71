#define LOG_TAG "android.hardware.bluetooth@1.0-service.j71"

#include "BluetoothHci.h"

#include <android-base/logging.h>
#include <hidl/HidlTransportSupport.h>

using android::hardware::configureRpcThreadpool;
using android::hardware::joinRpcThreadpool;
using android::hardware::bluetooth::V1_0::IBluetoothHci;
using android::hardware::bluetooth::V1_0::implementation::BluetoothHci;

int main() {
    configureRpcThreadpool(2, true);
    android::sp<IBluetoothHci> service = new BluetoothHci();
    android::status_t status = service->registerAsService();
    if (status != android::OK) {
        LOG(FATAL) << "Failed to register j71 IBluetoothHci service: " << status;
    }
    joinRpcThreadpool();
    return 0;
}
