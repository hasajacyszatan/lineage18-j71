# LineageOS 18.1 for iPad Air 1st gen (`j71` / `j72` / `j73`)

Experimental bring-up of **LineageOS 18.1 (Android 11)** on the **Apple iPad Air (1st generation)** powered by **Apple A7 (`S5L8960X`)**, running on the **OrchardLinux 7.4+** kernel with **Rust Binder**.

> Firmware blobs (`firmware-j71/`) and build artifacts (`out/`) are intentionally excluded from this repository.

See **[`INSTALL.md`](INSTALL.md)** for the full step-by-step installation guide (Polish).

## Hardware Target
- **Devices:**
  - `j71` — iPad Air Wi-Fi (`iPad4,1`)
  - `j72` — iPad Air Cellular (`iPad4,2`)
  - `j73` — iPad Air China Cellular (`iPad4,3`)
- **SoC:** Apple A7 (`S5L8960X`, ARMv8.0, 4 KB pages, 2 cores, 1 GB RAM / ~931 MB usable)
- **Display:** 2048×1536 @ 9.7" (`adbe_h4` / `simpledrm`)
- **Kernel:** `OrchardLinux/linux` 7.4.0+ (`orchard_apple4k_defconfig` + `j71.config`), **Rust Binder** (`CONFIG_ANDROID_BINDER_IPC_RUST=y`)

## Bring-up Status
See [`notes.md`](notes.md) for detailed logs, measurements, and the optimization roadmap.
- **Boot:** Tethered boot to `sys.boot_completed=1` via `orchard` (`--checkra1n` / `--ibss`)
- **Storage:** `asp.ko` (ANS1 block storage), `system`, `vendor`, `metadata`, `userdata`
- **Touch:** `apple_z2.ko` (`apple,j72-touchscreen` + `apple/j72-fwstart.z2fw`)
- **Graphics:** Apple A7 GPU (PowerVR G6430) with Orchard Mesa + Zink, `hwcomposer.drm`
- **Video:** Hardware H.264 decode via `v4l2_codec2` (720p & 1080p High Profile verified)
- **Wi-Fi / Bluetooth:** HSIC WLAN (`apple-a7-wlan.ko` + `brcmfmac`), Bluetooth (`hci_uart.ko` + `bluetooth@1.0-service.j71`)
- **Audio / Light / Sensors:** Custom vendor HALs (`audio`, `light`, `sensors`)
- **Memory:** `zram` (`lz4`) + swapfile tuning for 1 GB RAM

## Repository Layout
```text
device-apple-j71/     # LineageOS 18.1 device tree, HALs, configs, sepolicy, kernel fragment
  audio/              # Audio HAL
  bluetooth/          # Bluetooth HCI HAL service
  configs/            # audio, fstab, init, kernel (j71.config), modprobe, permissions, vintf, wifi
  light/              # Backlight HAL service
  sensors/            # Sensors HAL service
  sepolicy/vendor/    # Vendor file_contexts
  wifi/               # Wi-Fi HAL shim
scripts/
  build_kernel_j71.sh        # Build OrchardLinux 7.4+ kernel, Rust Binder, modules, and j71/j72/j73 DTBs
  sync_lineage18.sh          # Sync lineage-18.1 sources on the builder VM
  fetch_and_apply_firmware.sh # Fetch A7 peripheral firmware via orchard and apply to ramdisk/vendor/adb
  pack_ramdisk_j71.sh        # Repack ramdisk.img with A7 early-boot modules & firmware
  boot-system.sh             # Tethered boot via orchard --ibss
  boot-checkra1n.sh          # Tethered boot via orchard --checkra1n
INSTALL.md                   # Step-by-step installation guide (Polish)
AGENTS.md                    # Working rules and VM layout
notes.md                     # Engineering notebook, build results, and optimization plan
```

## Quick Usage
### Fetch & apply Apple A7 firmware
```bash
./scripts/fetch_and_apply_firmware.sh
# optionally apply right away:
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-ramdisk out/ramdisk-j71.img
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-vendor-img out/vendor.img
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-adb
```

### Build kernel & DTBs (on builder VM)
```bash
./scripts/build_kernel_j71.sh
```

### Repack ramdisk with A7 modules & firmware
Place extracted Apple A7 firmware files under `firmware/apple/` (`j72-fwstart.z2fw`, `s5l8960x-smartio.bin`, etc.) and run:
```bash
./scripts/pack_ramdisk_j71.sh
```

### Tethered boot
```bash
# Default (j71 Wi-Fi)
./scripts/boot-system.sh
# or checkra1n route
./scripts/boot-checkra1n.sh
# Cellular variants
MODEL=j72 ./scripts/boot-checkra1n.sh
MODEL=j73 ./scripts/boot-checkra1n.sh
```

## Credits
Built on [LineageOS 18.1](https://github.com/LineageOS) and [OrchardLinux](https://github.com/OrchardLinux).
