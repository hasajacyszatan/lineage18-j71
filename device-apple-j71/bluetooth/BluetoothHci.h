#pragma once

#include <android/hardware/bluetooth/1.0/IBluetoothHci.h>
#include <hidl/Status.h>
#include <atomic>
#include <mutex>
#include <thread>

namespace android::hardware::bluetooth::V1_0::implementation {

class BluetoothHci : public IBluetoothHci {
  public:
    BluetoothHci() = default;
    ~BluetoothHci() override;

    Return<void> initialize(const sp<IBluetoothHciCallbacks>& cb) override;
    Return<void> sendHciCommand(const hidl_vec<uint8_t>& command) override;
    Return<void> sendAclData(const hidl_vec<uint8_t>& data) override;
    Return<void> sendScoData(const hidl_vec<uint8_t>& data) override;
    Return<void> close() override;

  private:
    void readLoop();
    void sendPacket(uint8_t type, const hidl_vec<uint8_t>& payload);

    std::mutex mLock;
    sp<IBluetoothHciCallbacks> mCb;
    int mFd = -1;
    std::atomic<bool> mRunning{false};
    std::thread mReader;
};

}  // namespace android::hardware::bluetooth::V1_0::implementation
