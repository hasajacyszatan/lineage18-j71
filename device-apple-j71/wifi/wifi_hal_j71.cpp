#include <errno.h>
#include <poll.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include <atomic>
#include <mutex>

#include "hardware_legacy/wifi_hal.h"

namespace {

struct J71WifiHandle {
    int wakeup_pipe[2]{-1, -1};
    std::atomic<bool> stopping{false};
    wifi_cleaned_up_handler cleanup_cb{nullptr};
};

struct J71IfaceHandle {
    char name[16]{"wlan0"};
};

J71WifiHandle g_handle;
J71IfaceHandle g_iface;
std::mutex g_mutex;

wifi_error j71_wait_for_driver_ready() {
    struct stat st{};
    for (int i = 0; i < 50; i++) {
        if (stat("/sys/class/net/wlan0", &st) == 0) {
            return WIFI_SUCCESS;
        }
        usleep(100000);
    }
    return WIFI_ERROR_TIMED_OUT;
}

wifi_error j71_initialize(wifi_handle* handle) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (pipe(g_handle.wakeup_pipe) != 0) {
        return WIFI_ERROR_UNKNOWN;
    }
    g_handle.stopping = false;
    g_handle.cleanup_cb = nullptr;
    *handle = reinterpret_cast<wifi_handle>(&g_handle);
    return WIFI_SUCCESS;
}

void j71_cleanup(wifi_handle handle, wifi_cleaned_up_handler handler) {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (handle != reinterpret_cast<wifi_handle>(&g_handle)) return;
    g_handle.cleanup_cb = handler;
    g_handle.stopping = true;
    if (g_handle.wakeup_pipe[1] >= 0) {
        char b = 1;
        TEMP_FAILURE_RETRY(write(g_handle.wakeup_pipe[1], &b, 1));
    }
}

void j71_event_loop(wifi_handle handle) {
    if (handle != reinterpret_cast<wifi_handle>(&g_handle)) return;
    while (!g_handle.stopping) {
        struct pollfd pfd{};
        pfd.fd = g_handle.wakeup_pipe[0];
        pfd.events = POLLIN;
        int ret = poll(&pfd, 1, -1);
        if (ret < 0 && errno == EINTR) continue;
        break;
    }
    wifi_cleaned_up_handler cb = nullptr;
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        if (g_handle.wakeup_pipe[0] >= 0) {
            close(g_handle.wakeup_pipe[0]);
            g_handle.wakeup_pipe[0] = -1;
        }
        if (g_handle.wakeup_pipe[1] >= 0) {
            close(g_handle.wakeup_pipe[1]);
            g_handle.wakeup_pipe[1] = -1;
        }
        cb = g_handle.cleanup_cb;
        g_handle.cleanup_cb = nullptr;
    }
    if (cb) cb(handle);
}

wifi_error j71_get_ifaces(wifi_handle /*handle*/, int* num, wifi_interface_handle** ifaces) {
    static wifi_interface_handle s_ifaces[1];
    s_ifaces[0] = reinterpret_cast<wifi_interface_handle>(&g_iface);
    *num = 1;
    *ifaces = s_ifaces;
    return WIFI_SUCCESS;
}

wifi_error j71_get_iface_name(wifi_interface_handle iface, char* name, size_t size) {
    auto* ih = reinterpret_cast<J71IfaceHandle*>(iface);
    if (!ih || !name || size == 0) return WIFI_ERROR_INVALID_ARGS;
    strlcpy(name, ih->name, size);
    return WIFI_SUCCESS;
}

wifi_error j71_get_supported_feature_set(wifi_interface_handle /*iface*/, feature_set* set) {
    if (!set) return WIFI_ERROR_INVALID_ARGS;
    *set = WIFI_FEATURE_INFRA | WIFI_FEATURE_INFRA_5G;
    return WIFI_SUCCESS;
}

wifi_error j71_get_concurrency_matrix(wifi_interface_handle /*iface*/, int /*set_size_max*/,
                                      feature_set /*set*/[], int* set_size) {
    if (set_size) *set_size = 0;
    return WIFI_SUCCESS;
}

}  // namespace

extern "C" wifi_error init_wifi_vendor_hal_func_table(wifi_hal_fn* fn) {
    if (!fn) return WIFI_ERROR_INVALID_ARGS;
    fn->wifi_initialize = j71_initialize;
    fn->wifi_wait_for_driver_ready = j71_wait_for_driver_ready;
    fn->wifi_cleanup = j71_cleanup;
    fn->wifi_event_loop = j71_event_loop;
    fn->wifi_get_ifaces = j71_get_ifaces;
    fn->wifi_get_iface_name = j71_get_iface_name;
    fn->wifi_get_supported_feature_set = j71_get_supported_feature_set;
    fn->wifi_get_concurrency_matrix = j71_get_concurrency_matrix;
    return WIFI_SUCCESS;
}
