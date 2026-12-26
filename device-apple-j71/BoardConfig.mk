#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

USES_DEVICE_APPLE_J71 := true

# A/B
AB_OTA_UPDATER := false

# Architecture (Apple A7 / S5L8960X - 4K page size, ARMv8.0)
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic

# Boot parameters
BOARD_KERNEL_CMDLINE := \
    androidboot.boot_devices=any \
    androidboot.fstab_suffix=normal \
    androidboot.hardware=j71 \
    androidboot.serialno=j71 \
    androidboot.verifiedbootstate=orange \
    androidboot.selinux=permissive \
    androidboot.mount_firmware=false \
    audit=0 \
    panic=-1 \
    console=tty0

# Display (iPad Air 1st gen: 2048x1536 @ 9.7" = 264 ppi)
TARGET_SCREEN_DENSITY := 260

# Filesystem
TARGET_USERIMAGES_SPARSE_EXT_DISABLED := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_USERIMAGES_USE_EXT4 := true

# Kernel (prebuilt latest OrchardLinux/linux 7.4.0+ with Rust Binder, 4K pages)
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_KERNEL_IMAGE_NAME := Image.gz
TARGET_FORCE_PREBUILT_KERNEL := true
TARGET_PREBUILT_KERNEL := /mnt/build/out-j71/Image.gz
BOARD_PREBUILT_DTBIMAGE_DIR := /mnt/build/out-j71
TARGET_DTB_LIST_WILDCARD := apple/s5l8960x-j71.dtb apple/s5l8960x-j72.dtb apple/s5l8960x-j73.dtb
TARGET_KERNEL_CONFIG := orchard_apple4k_defconfig

# Kernel modules (storage + touch + SIO; Wi-Fi uses apple-a7-wlan + brcmfmac USB)
BOARD_RECOVERY_RAMDISK_KERNEL_MODULES_LOAD := \
    $(strip $(shell cat $(DEVICE_PATH)/configs/modprobe/modules.include.basic))
BOARD_VENDOR_RAMDISK_KERNEL_MODULES_LOAD := \
    $(strip $(shell cat $(DEVICE_PATH)/configs/modprobe/modules.include.basic))
BOARD_VENDOR_KERNEL_MODULES_LOAD := \
    $(strip $(shell cat $(DEVICE_PATH)/configs/modprobe/modules.load.normal))
BOOT_KERNEL_MODULES := \
    $(strip $(shell cat $(DEVICE_PATH)/configs/modprobe/modules.include.basic))
RECOVERY_KERNEL_MODULES := \
    $(strip $(shell cat $(DEVICE_PATH)/configs/modprobe/modules.include.basic))

# Partitions (normal GPT scheme alongside shrunk APFS)
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_USES_METADATA_PARTITION := true
TARGET_COPY_OUT_VENDOR := vendor

BOARD_SYSTEMIMAGE_EXTFS_INODE_COUNT := -1
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 2147483648
BOARD_SYSTEMIMAGE_PARTITION_RESERVED_SIZE := 67108864
BOARD_VENDORIMAGE_EXTFS_INODE_COUNT := -1
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_PARTITION_SIZE := 268435456
BOARD_VENDORIMAGE_PARTITION_RESERVED_SIZE := 67108864

# Platform
TARGET_BOARD_PLATFORM := j71

# Wi-Fi (upstream Linux brcmfmac / nl80211 with j71 libwifi-hal wrapper)
BOARD_WLAN_DEVICE := j71
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
WPA_SUPPLICANT_VERSION := VER_0_8_X
BOARD_HOSTAPD_DRIVER := NL80211
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true

# VINTF & SELinux
DEVICE_MANIFEST_FILE := $(DEVICE_PATH)/configs/vintf/manifest.xml
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor

# Recovery
TARGET_NO_RECOVERY := false
BOARD_USES_RECOVERY_AS_BOOT := false
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864
TARGET_RECOVERY_DENSITY := xhdpi
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/configs/fstab/fstab.normal
