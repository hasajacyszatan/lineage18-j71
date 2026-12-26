# Installation Guide — LineageOS 18.1 on iPad Air 1st gen (`j71` / `j72` / `j73`)

> [!WARNING]
> This is an experimental **tethered** port (booted from a host PC over USB using `orchard` / `checkra1n`).
> **Back up all data** from your iPad before modifying partitions. Incorrect `gdisk` or `dd` usage can erase your iPadOS partition.

---

## 1. Requirements

- **Device:** iPad Air 1st gen (`iPad4,1` / `j71`, `iPad4,2` / `j72`, or `iPad4,3` / `j73`) on iOS 12.
- **Host PC (Linux x86_64):**
  - `orchard` (in `PATH` or `~/.local/bin/orchard`)
  - `adb` (`android-tools-adb` / `platform-tools`)
  - `python3`, `sudo`, `curl`, `cpio`, `gzip`
  - USB udev rules (`orchard setup usb`)
- **Release / build assets placed in `out/`:**
  - `Image.gz` (`OrchardLinux/linux` 7.4+ kernel with Rust Binder)
  - `s5l8960x-j71.dtb` (or `j72` / `j73`)
  - `ramdisk-j71.img`
  - `ramdisk-recovery-j71.img`
  - `system.img.gz` (decompresses to `2048 MiB` `ext4` image)
  - `vendor.img.gz` (decompresses to `256 MiB` `ext4` image)

---

## 2. Fetch and Apply Apple A7 Firmware

This repository and its GitHub Releases **do not redistribute** proprietary Apple or Broadcom firmware. Extract them locally on your machine using [`scripts/fetch_and_apply_firmware.sh`](scripts/fetch_and_apply_firmware.sh) (uses `orchard fw build --type peripheral` + `wireless-regdb`):

```bash
# For iPad Air Wi-Fi (j71); use MODEL=j72 or MODEL=j73 for Cellular variants
./scripts/fetch_and_apply_firmware.sh
```

The script stores files under `firmware-j71/` (gitignored) and verifies SHA-256 checksums:
- `apple/j72-fwstart.z2fw` (touchscreen — required)
- `apple/s5l8960x-smartio.bin` (SmartIO — required)
- `apple/gfx-s5l8960x.bin`, `apple/gfx-s5l8960x-border.bin` (GPU)
- `apple/s5l8960x-oscar.bin` (M7 motion coprocessor)
- `apple/isp-s5l8960x.bin` (ISP / camera)
- `brcm/*` (`BCM.apple,j71*.hcd`, `brcmfmac43241-j71-usb*.bin` — Wi-Fi / Bluetooth)
- `regulatory.db`, `regulatory.db.p7s` (Wi-Fi regulatory database)

### Apply firmware

If you downloaded clean release images, decompress `vendor.img.gz` first (`gunzip -k out/vendor.img.gz`), then inject firmware into the ramdisks and `vendor.img`:

```bash
# Inject into ramdisk (preserves /dev/* nodes and saves a .bak backup)
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-ramdisk out/ramdisk-j71.img
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-ramdisk out/ramdisk-recovery-j71.img

# Inject into vendor.img (loop-mount, saves a .bak backup)
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-vendor-img out/vendor.img

# Or push directly to /vendor/firmware/ on a live booted device over ADB:
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-adb
```

*(You can also combine flags in a single run. Re-compress `vendor.img` to `vendor.img.gz` after modifying it before flashing.)*

> [!NOTE]
> An `orchard fw build` error for optional `isp-s8000-set-*` files (dyld cache > 1 GiB) is non-fatal on iPad Air (A7 / `s5l8960x`).

---

## 3. Partition the iPad (Dual-Boot Alongside iPadOS 12)

1. Free at least **~6.6 GiB** of space inside iPadOS 12.
2. Shrink the APFS container using **ResizeAPFS** (`--ios 12`, `checkra1n` route).
3. Put the iPad into **DFU mode** (hold `Home + Power` ~10 s, release `Power`, keep holding `Home` ~10 s) and boot recovery with ADB:
   ```bash
   RAMDISK_OVERRIDE="$PWD/out/ramdisk-recovery-j71.img" ./scripts/boot-checkra1n.sh
   ```
4. **Back up the original GPT** before making any changes (dump primary & backup headers from `/dev/block/asp0n1`).
5. Create 4 new GPT partitions after the untouched APFS container (`asp0n1p1`):

   | Partition | GPT Name | Size | Filesystem |
   | :--- | :--- | ---: | :--- |
   | `asp0n1p1` | `Container` | *(untouched)* | APFS (iPadOS 12) |
   | `asp0n1p2` | `metadata` | `64 MiB` | `ext4` (`metadata_csum`) |
   | `asp0n1p3` | `system` | `2048 MiB` | `ext4` |
   | `asp0n1p4` | `vendor` | `256 MiB` | `ext4` |
   | `asp0n1p5` | `userdata` | remaining (~4+ GiB) | `ext4` |

6. Format `metadata` (`asp0n1p2`) and `userdata` (`asp0n1p5`).

---

## 4. Flash `system.img` and `vendor.img`

> [!IMPORTANT]
> Do **not** use `adb exec-in` in recovery — on this build it can silently write zeros. Stage `.gz` images on `userdata`, flash via `gzip -dc | dd ... conv=notrunc,fsync`, and verify with read-only mounts.

```bash
# Temporarily mount userdata in recovery and push compressed images
adb shell "mkdir -p /tmp/ud && mount -t ext4 /dev/block/asp0n1p5 /tmp/ud"
adb push out/system.img.gz /tmp/ud/
adb push out/vendor.img.gz /tmp/ud/

# Flash target partitions
adb shell "gzip -dc /tmp/ud/system.img.gz | dd of=/dev/block/asp0n1p3 bs=4M conv=notrunc,fsync"
adb shell "gzip -dc /tmp/ud/vendor.img.gz | dd of=/dev/block/asp0n1p4 bs=4M conv=notrunc,fsync"

# Verify with read-only mounts and clean up
adb shell "mkdir -p /tmp/chk_sys /tmp/chk_ven && mount -t ext4 -o ro /dev/block/asp0n1p3 /tmp/chk_sys && mount -t ext4 -o ro /dev/block/asp0n1p4 /tmp/chk_ven && ls /tmp/chk_ven/etc/fstab.normal && umount /tmp/chk_sys /tmp/chk_ven"
adb shell "rm -f /tmp/ud/system.img.gz /tmp/ud/vendor.img.gz && sync"
```

---

## 5. First Boot (Tethered)

Put the iPad into **DFU mode** and run:

```bash
# Recommended route (pinned checkra1n 0.12.4 -> pongo -> m1n1 -> Linux 7.4+)
./scripts/boot-checkra1n.sh

# Alternative ibss route:
./scripts/boot-system.sh

# Cellular variants:
MODEL=j72 ./scripts/boot-checkra1n.sh
MODEL=j73 ./scripts/boot-checkra1n.sh
```

Verify with `adb devices -l` and `adb shell getprop sys.boot_completed` (expected: `1`). If firmware has not yet been applied to `/vendor`, push it now:

```bash
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-adb
```

---

## 6. Building from Source (Optional)

On a build host (full ROM builds require substantial RAM/disk; see [`AGENTS.md`](AGENTS.md)):

```bash
./scripts/build_kernel_j71.sh   # OrchardLinux 7.4+ kernel (Rust Binder), modules, j71/j72/j73 DTBs
./scripts/sync_lineage18.sh     # Sync LineageOS 18.1 sources
./scripts/pack_ramdisk_j71.sh   # Repack ramdisk-j71.img with A7 modules & firmware
```

---

## 7. Troubleshooting

- **`orchard` missing / USB permission issues:** run `orchard setup usb`, replug the cable, or re-enter DFU.
- **Hung `checkra1n` after a failed boot:** kill stale `checkra1n` processes, replug USB, and re-enter DFU.
- **Black screen / no touch:** confirm `s5l8960x-${MODEL}.dtb` matches your board (`apple,j71`/`j72`/`j73`), and verify `apple/j72-fwstart.z2fw` is present in both the ramdisk and `/vendor/firmware/apple/`.
- **No Wi-Fi or Bluetooth:** verify `/vendor/firmware/brcm/*` and `regulatory.db*` exist, and check `device-apple-j71/configs/init/init.j71.rc`.
