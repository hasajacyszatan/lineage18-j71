#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)

# Inherit some common Lineage stuff.
$(call inherit-product, vendor/lineage/config/common_mini_tablet_wifionly.mk)

# Inherit from device (4K page size on Apple A7 / S5L8960X)
$(call inherit-product, device/apple/j71/device.mk)

PRODUCT_NAME := lineage_j71
PRODUCT_DEVICE := j71
PRODUCT_BRAND := Apple
PRODUCT_MANUFACTURER := Apple
PRODUCT_MODEL := iPad Air (1st gen)
PRODUCT_CHARACTERISTICS := tablet
