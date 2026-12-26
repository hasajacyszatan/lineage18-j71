#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/apple/j71
PRODUCT_SOONG_NAMESPACES += $(DEVICE_PATH)

# Shipping API level for LineageOS 18.1 (Android 11)
PRODUCT_SHIPPING_API_LEVEL := 30

# Low-RAM tuning (iPad Air 1st gen has 1 GB RAM)
PRODUCT_PROPERTY_OVERRIDES += \
    ro.config.low_ram=true \
    ro.config.per_app_memcg=false \
    ro.lmk.use_minfree_levels=false \
    ro.lmk.use_psi=true \
    ro.lmk.use_new_strategy=true \
    ro.lmk.psi_partial_stall_ms=70 \
    ro.lmk.psi_complete_stall_ms=350 \
    ro.lmk.swap_free_low_percentage=20 \
    ro.lmk.thrashing_limit=30 \
    ro.lmk.kill_heaviest_task=true \
    ro.lmk.kill_timeout_ms=100 \
    dalvik.vm.heapstartsize=8m \
    dalvik.vm.heapgrowthlimit=96m \
    dalvik.vm.heapsize=192m \
    dalvik.vm.dex2oat-threads=2 \
    dalvik.vm.heaptargetutilization=0.75 \
    dalvik.vm.heapminfree=512k \
    dalvik.vm.heapmaxfree=8m \
    ro.surface_flinger.supports_background_blur=0 \
    persist.sys.fflag.override.settings_enable_monitor_phantom_procs=false \
    ro.sf.lcd_density=260

# Graphics: Orchard Mesa PowerVR G6430 (A7) Vulkan + Zink EGL/GLES + minigbm + drm_hwcomposer on adbe-h4
PRODUCT_PROPERTY_OVERRIDES += \
    ro.hardware.egl=mesa \
    ro.hardware.vulkan=imagination \
    ro.hardware.gralloc=minigbm \
    ro.hardware.hwcomposer=drm_minigbm \
    ro.opengles.version=196608 \
    ro.hwui.use_vulkan=true \
    ro.hwui.texture_cache_size=24 \
    ro.hwui.layer_cache_size=12 \
    ro.hwui.r_buffer_cache_size=4 \
    ro.hwui.path_cache_size=8 \
    ro.hwui.gradient_cache_size=0.5 \
    ro.hwui.drop_shadow_cache_size=2 \
    ro.hwui.text_small_cache_width=512 \
    ro.hwui.text_small_cache_height=512 \
    ro.hwui.text_large_cache_width=1024 \
    ro.hwui.text_large_cache_height=512 \
    qemu.hw.mainkeys=0 \
    debug.sf.hw=1 \
    debug.egl.hw=1 \
    ro.kernel.qemu=0 \
    ro.surface_flinger.max_frame_buffer_acquired_buffers=3 \
    ro.surface_flinger.vsync_event_phase_offset_ns=2000000 \
    ro.surface_flinger.vsync_sf_event_phase_offset_ns=10000000 \
    ro.surface_flinger.use_content_detection_for_refresh_rate=false \
    hwc.drm.use_overlay_planes=1 \
    debug.sf.latch_unsignaled=1 \
    debug.sf.disable_backpressure=1 \
    debug.sf.enable_gl_backpressure=0 \
    debug.sf.early_phase_offset_ns=10000000 \
    debug.sf.early_app_phase_offset_ns=2000000 \
    debug.sf.early_gl_phase_offset_ns=9000000 \
    debug.sf.early_gl_app_phase_offset_ns=2000000 \
    debug.sf.high_fps_late_app_phase_offset_ns=2000000 \
    debug.sf.high_fps_late_sf_phase_offset_ns=10000000 \
    debug.sf.high_fps_early_phase_offset_ns=9000000 \
    debug.sf.high_fps_early_gl_phase_offset_ns=9000000 \
    ro.hwui.render_ahead=1 \
    mesa.shader.cache.disable=false \
    mesa.shader.cache.dir=/data/vendor/mesa_cache \
    mesa.shader.cache.max.size=128M \
    ro.vendor.v4l2_codec2.decoder.supported.h264=1 \
    ro.vendor.v4l2_codec2.decode_concurrent_instances=4 \
    debug.stagefright.ccodec=4 \
    debug.stagefright.c2-poolmask=327680

# Linux 7.4 ashmem compatibility (memfd) & USB ADB
PRODUCT_PROPERTY_OVERRIDES += \
    sys.use_memfd=true \
    ro.adb.secure=0 \
    persist.sys.usb.config=adb \
    sys.usb.config=adb

# Device configs, audio policy, and hardware permissions
PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/configs/fstab/fstab.normal:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.normal \
    $(DEVICE_PATH)/configs/init/init.j71.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.j71.rc \
    $(DEVICE_PATH)/configs/modprobe/modules.load.normal:$(TARGET_COPY_OUT_VENDOR)/lib/modules/modules.load.normal \
    frameworks/av/services/audiopolicy/config/audio_policy_configuration_stub.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/stub_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/stub_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    $(DEVICE_PATH)/configs/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    $(DEVICE_PATH)/configs/wifi/wpa_supplicant.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf \
    $(DEVICE_PATH)/configs/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf \
    $(DEVICE_PATH)/configs/permissions/android.software.app_widgets.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.app_widgets.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.gyroscope.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.gyroscope.xml \
    frameworks/native/data/etc/android.hardware.sensor.compass.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.compass.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml

# Prebuilt A7 kernel modules (touch, Wi-Fi, BT, M7 Oscar, ALS; ALSA/ASoC built-in; staged from /mnt/build/out-j71/modules)
J71_MOD_BASE := $(DEVICE_PATH)/prebuilt-modules
PRODUCT_COPY_FILES += \
    $(J71_MOD_BASE)/virt-dma.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/virt-dma.ko \
    $(J71_MOD_BASE)/apple-sio.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/apple-sio.ko \
    $(J71_MOD_BASE)/apple-sio-dma.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/apple-sio-dma.ko \
    $(J71_MOD_BASE)/apple_z2.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/apple_z2.ko \
    $(J71_MOD_BASE)/apple-a7-wlan.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/apple-a7-wlan.ko \
    $(J71_MOD_BASE)/bluetooth.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/bluetooth.ko \
    $(J71_MOD_BASE)/rfcomm.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/rfcomm.ko \
    $(J71_MOD_BASE)/bnep.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/bnep.ko \
    $(J71_MOD_BASE)/hidp.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/hidp.ko \
    $(J71_MOD_BASE)/btbcm.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/btbcm.ko \
    $(J71_MOD_BASE)/hci_uart.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/hci_uart.ko \
    $(J71_MOD_BASE)/industrialio.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/industrialio.ko \
    $(J71_MOD_BASE)/kfifo_buf.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/kfifo_buf.ko \
    $(J71_MOD_BASE)/industrialio-triggered-buffer.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/industrialio-triggered-buffer.ko \
    $(J71_MOD_BASE)/apple-oscar.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/apple-oscar.ko \
    $(J71_MOD_BASE)/tsl2583.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/tsl2583.ko

# Apple A7 firmware (touchscreen, SmartIO, Wi-Fi/BT, regulatory DB)
J71_FW_BASE := $(DEVICE_PATH)/prebuilt-firmware
ifneq ($(wildcard $(J71_FW_BASE)/apple/j72-fwstart.z2fw),)
PRODUCT_COPY_FILES += \
    $(J71_FW_BASE)/apple/j72-fwstart.z2fw:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/j72-fwstart.z2fw \
    $(J71_FW_BASE)/apple/s5l8960x-smartio.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/s5l8960x-smartio.bin \
    $(J71_FW_BASE)/apple/s5l8960x-oscar.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/s5l8960x-oscar.bin \
    $(J71_FW_BASE)/apple/gfx-s5l8960x.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/gfx-s5l8960x.bin \
    $(J71_FW_BASE)/apple/gfx-s5l8960x-border.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/gfx-s5l8960x-border.bin \
    $(J71_FW_BASE)/apple/isp-s5l8960x.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/apple/isp-s5l8960x.bin \
    $(J71_FW_BASE)/brcm/brcmfmac43241-j71-usb.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/brcm/brcmfmac43241-j71-usb.bin \
    $(J71_FW_BASE)/brcm/brcmfmac43241-j71-usb.murata.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/brcm/brcmfmac43241-j71-usb.murata.bin \
    $(J71_FW_BASE)/brcm/BCM.apple,j71.hcd:$(TARGET_COPY_OUT_VENDOR)/firmware/brcm/BCM.apple,j71.hcd \
    $(J71_FW_BASE)/brcm/BCM.apple,j71-MUR.hcd:$(TARGET_COPY_OUT_VENDOR)/firmware/brcm/BCM.apple,j71-MUR.hcd \
    $(J71_FW_BASE)/regulatory.db:$(TARGET_COPY_OUT_VENDOR)/firmware/regulatory.db \
    $(J71_FW_BASE)/regulatory.db.p7s:$(TARGET_COPY_OUT_VENDOR)/firmware/regulatory.db.p7s
endif

# Packages (complete 64-bit HALs + SwiftShader + minigbm + Wi-Fi + Audio)
PRODUCT_PACKAGES += \
    libEGL_swiftshader \
    libGLESv1_CM_swiftshader \
    libGLESv2_swiftshader \
    vulkan.pastel \
    gralloc.minigbm \
    hwcomposer.drm_minigbm \
    hwcomposer.drm \
    android.hardware.configstore@1.1-service \
    android.hardware.graphics.composer@2.1-service \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.mapper@2.0-impl-2.1 \
    android.hardware.health@2.1-service \
    android.hardware.health@2.1-impl \
    android.hardware.audio.service \
    android.hardware.audio@6.0-impl \
    android.hardware.audio.effect@6.0-impl \
    audio.primary.j71 \
    android.hardware.wifi@1.0-service \
    wpa_supplicant \
    wpa_cli \
    libwifi-hal \
    android.hardware.light@2.0-service.j71 \
    android.hardware.sensors@1.0-service.j71 \
    android.hardware.bluetooth@1.0-service.j71 \
    android.hardware.power@1.0-service \
    android.hardware.power@1.0-impl \
    android.hardware.thermal@1.0-service \
    android.hardware.thermal@1.0-impl \
    libtinyalsa \
    android.hardware.usb@1.0-service.basic \
    android.hardware.keymaster@4.0-service \
    android.hardware.gatekeeper@1.0-service.software
