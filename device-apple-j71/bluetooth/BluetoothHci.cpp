#define LOG_TAG "android.hardware.bluetooth@1.0-service.j71"

#include "BluetoothHci.h"

#include <android-base/logging.h>
#include <errno.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <unistd.h>

#include <cstring>
#include <vector>

namespace android::hardware::bluetooth::V1_0::implementation {

namespace {

#ifndef AF_BLUETOOTH
#define AF_BLUETOOTH 31
#endif
#ifndef BTPROTO_HCI
#define BTPROTO_HCI 1
#endif
#ifndef HCI_CHANNEL_USER
#define HCI_CHANNEL_USER 1
#endif
#ifndef HCIDEVDOWN
#define HCIDEVDOWN _IOW('H', 202, int)
#endif

constexpr uint8_t kHciCommand = 0x01;
constexpr uint8_t kHciAcl = 0x02;
constexpr uint8_t kHciSco = 0x03;
constexpr uint8_t kHciEvent = 0x04;

struct sockaddr_hci_local {
    sa_family_t hci_family;
    unsigned short hci_dev;
    unsigned short hci_channel;
};

int openHciUserChannel(unsigned short devIdx) {
    int fd = socket(AF_BLUETOOTH, SOCK_RAW | SOCK_CLOEXEC, BTPROTO_HCI);
    if (fd < 0) {
        LOG(ERROR) << "socket(AF_BLUETOOTH, BTPROTO_HCI) failed: " << strerror(errno);
        return -1;
    }

    // Kernel requires device to be DOWN before binding HCI_CHANNEL_USER.
    ioctl(fd, HCIDEVDOWN, static_cast<unsigned long>(devIdx));

    sockaddr_hci_local addr{};
    addr.hci_family = AF_BLUETOOTH;
    addr.hci_dev = devIdx;
    addr.hci_channel = HCI_CHANNEL_USER;

    if (bind(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) < 0) {
        LOG(ERROR) << "bind(hci" << devIdx << ", HCI_CHANNEL_USER) failed: " << strerror(errno);
        ::close(fd);
        return -1;
    }
    return fd;
}

}  // namespace

BluetoothHci::~BluetoothHci() {
    close();
}

Return<void> BluetoothHci::initialize(const sp<IBluetoothHciCallbacks>& cb) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mFd >= 0) {
        LOG(WARNING) << "BluetoothHci already initialized";
        cb->initializationComplete(Status::SUCCESS);
        return Void();
    }

    mFd = openHciUserChannel(0);
    if (mFd < 0) {
        cb->initializationComplete(Status::INITIALIZATION_ERROR);
        return Void();
    }

    mCb = cb;
    mRunning = true;
    mReader = std::thread(&BluetoothHci::readLoop, this);
    LOG(INFO) << "Opened hci0 via HCI_CHANNEL_USER";
    cb->initializationComplete(Status::SUCCESS);
    return Void();
}

void BluetoothHci::readLoop() {
    std::vector<uint8_t> buf(2048);
    while (mRunning) {
        struct pollfd pfd{};
        pfd.fd = mFd;
        pfd.events = POLLIN;
        int ret = poll(&pfd, 1, 200);
        if (ret < 0) {
            if (errno == EINTR) continue;
            LOG(ERROR) << "poll(hci0) failed: " << strerror(errno);
            break;
        }
        if (ret == 0 || !(pfd.revents & POLLIN)) continue;

        ssize_t n = read(mFd, buf.data(), buf.size());
        if (n <= 1) {
            if (n < 0 && errno == EINTR) continue;
            continue;
        }

        sp<IBluetoothHciCallbacks> cb;
        {
            std::lock_guard<std::mutex> lock(mLock);
            cb = mCb;
        }
        if (!cb) continue;

        hidl_vec<uint8_t> pkt;
        pkt.setToExternal(buf.data() + 1, static_cast<size_t>(n - 1));
        switch (buf[0]) {
            case kHciEvent:
                cb->hciEventReceived(pkt);
                break;
            case kHciAcl:
                cb->aclDataReceived(pkt);
                break;
            case kHciSco:
                cb->scoDataReceived(pkt);
                break;
            default:
                break;
        }
    }
}

void BluetoothHci::sendPacket(uint8_t type, const hidl_vec<uint8_t>& payload) {
    std::lock_guard<std::mutex> lock(mLock);
    if (mFd < 0 || payload.size() == 0) return;
    std::vector<uint8_t> out;
    out.reserve(payload.size() + 1);
    out.push_back(type);
    out.insert(out.end(), payload.data(), payload.data() + payload.size());
    ssize_t written = TEMP_FAILURE_RETRY(write(mFd, out.data(), out.size()));
    if (written < 0) {
        LOG(ERROR) << "write(hci0, type=" << int(type) << ") failed: " << strerror(errno);
    }
}

Return<void> BluetoothHci::sendHciCommand(const hidl_vec<uint8_t>& command) {
    sendPacket(kHciCommand, command);
    return Void();
}

Return<void> BluetoothHci::sendAclData(const hidl_vec<uint8_t>& data) {
    sendPacket(kHciAcl, data);
    return Void();
}

Return<void> BluetoothHci::sendScoData(const hidl_vec<uint8_t>& data) {
    sendPacket(kHciSco, data);
    return Void();
}

Return<void> BluetoothHci::close() {
    mRunning = false;
    if (mReader.joinable()) {
        mReader.join();
    }
    std::lock_guard<std::mutex> lock(mLock);
    if (mFd >= 0) {
        ::close(mFd);
        mFd = -1;
    }
    mCb = nullptr;
    return Void();
}

}  // namespace android::hardware::bluetooth::V1_0::implementation
