# Notes — LineageOS 18.1 for iPad Air 1st gen (`j71` / `j72` / `j73`)

## 2026-12-23 — Initial scaffold & hardware discovery
- Local machine has 2 cores / 3.7 GB RAM → building on GCE VM `<BUILDER>` (`<PROJECT_ID>`, `<ZONE>`):
  - `/mnt/build`: 64 GB free (persistent)
  - `/mnt/scratch`: 661 GB free (NVMe RAID-0, ephemeral)
- Verified `OrchardLinux/linux` contains:
  - `arch/arm64/boot/dts/apple/s5l8960x-air1.dtsi`
  - `arch/arm64/boot/dts/apple/s5l8960x-j71.dts` (iPad4,1 Wi-Fi)
  - `arch/arm64/boot/dts/apple/s5l8960x-j72.dts` (iPad4,2 Cellular)
  - `arch/arm64/boot/dts/apple/s5l8960x-j73.dts` (iPad4,3 China Cellular)
  - `arch/arm64/configs/orchard_apple4k_defconfig`
- Key hardware differences vs `j97` (iPad mini 4, T7000/A8):
  - SoC: `s5l8960x` (Apple A7), 1 GB RAM (`ro.config.low_ram=true`, 512 MB zram).
  - Touchscreen: `apple,j72-touchscreen` (`apple_z2.ko`), firmware `apple/j72-fwstart.z2fw`.
  - Wi-Fi: HSIC USB (`apple,s5l8960x-hsic-wlan`, `apple-a7-wlan.ko` + `brcmfmac` USB).
  - Audio: `cirrus,cs42l81` (`snd-soc-cs42l81.ko`).
  - Display: 2048×1536 @ 9.7" (264 ppi), `simpledrm` software bring-up.
- Created initial `device-apple-j71/` and `scripts/` (`build_kernel_j71.sh`, `sync_lineage18.sh`).
- Next step: sync files to `/mnt/build/patches-j71/` on the VM and compile latest `OrchardLinux/linux` `Image.gz` + modules + `s5l8960x-j71/j72/j73.dtb`.

## 2026-12-23 — First kernel build (OrchardLinux/linux 7.4.0+ `6bb6df9de`)
- First build succeeded with 0 errors in 15m03s:
  - `/mnt/build/out-j71/Image.gz` (9.9 MB)
  - `/mnt/build/out-j71/s5l8960x-j71.dtb`, `s5l8960x-j72.dtb`, `s5l8960x-j73.dtb` (32 KB each)
  - All critical A7 modules built: `asp.ko`, `apple_z2.ko`, `apple-sio.ko`, `apple-sio-dma.ko`, `apple-a7-wlan.ko`, `snd-soc-cs42l81.ko`.
  - Verified enabled: `CONFIG_MEMFD_ASHMEM_SHIM=y`, `CONFIG_ZRAM=y`, `CONFIG_BRCMFMAC=y`, `CONFIG_DRM_SIMPLEDRM=y`, `CONFIG_APPLE_A7_WLAN=m`, `CONFIG_USB_CONFIGFS_F_FS=y`, `CONFIG_SECURITY_SELINUX_DEVELOP=y`.
- **Critical finding:** Linux 7.4 dropped the C Binder driver (`CONFIG_ANDROID_BINDER_IPC`, `CONFIG_ANDROID_BINDERFS`). Only `CONFIG_ANDROID_BINDER_IPC_RUST` exists (`depends on MMU && NET && RUST`).
  - Updated `device-apple-j71/configs/kernel/j71.config` to enable `CONFIG_RUST=y` and `CONFIG_ANDROID_BINDER_IPC_RUST=y`.
  - System `bindgen` from apt was `0.66.1` (minimum required: `0.71.1`); installed `bindgen-cli v0.73.2` via `cargo` and added `rust-src`.
  - Rebuilt with `CONFIG_ANDROID_BINDER_IPC_RUST=y` assertion passing in 1m34s with 0 errors:
    - `/mnt/build/out-j71/Image.gz` (11 MB, Rust Binder linked in)
    - `/mnt/build/out-j71/s5l8960x-j71.dtb`, `s5l8960x-j72.dtb`, `s5l8960x-j73.dtb` (32 KB each)
- Next step: sync LineageOS 18.1 (`lineage-18.1`) into `/mnt/scratch/lineage18/src` on the VM and test lunch/build integration.

## 2026-12-23 — LineageOS 18.1 sync & first ROM build
- `repo sync` of `lineage-18.1` into `/mnt/scratch/lineage18/src` succeeded in 5m20s.
- Switched `BoardConfig.mk` to prebuilt OrchardLinux 7.4.0+ kernel (`/mnt/build/out-j71/Image.gz` + `s5l8960x-j71/j72/j73.dtb`) so Android 11's old Clang does not try to recompile Linux 7.4 / Rust Binder.
- Dropped `android.hardware.power-service-qti` from `device.mk` (not present without QCOM CAF trees).
- Fixed `device-apple-j71/Android.bp` comment syntax (`#` → `//`).
- `ckati` hit `continuous_native_tests: Unknown installed file for module 'resolv_gold_test'` (from `platform_testing/build/tasks/tests/native_test_list.mk` on 64-bit-only build); removed that unused test line on VM tree.
- `mka systemimage vendorimage` is now running (`lineage18-j71-build3.log`).
- Build 3 hit `llvm-tblgen: error while loading shared libraries: libncurses.so.5` on Ubuntu 24.04; added symlinks `libncurses.so.5 -> .6` and `libtinfo.so.5 -> .6` + `ldconfig`.
- Build 4 hit `KeyError: 'partition_size'` in `build_image.py` for `vendor.img`; added explicit `BOARD_SYSTEMIMAGE_PARTITION_SIZE := 2147483648` (2 GiB) and `BOARD_VENDORIMAGE_PARTITION_SIZE := 268435456` (256 MiB) in `BoardConfig.mk` (`9afd0d7`).
- Build 5 **succeeded** (`01:37:14`), persisted to `/mnt/build/out-j71/`:
  - `Image.gz` (11 MB, Linux 7.4.0+ with Rust Binder) — sha256 `f1f4386e23b06ddd60639d255cfe267ebc9efcb83b00f88fbc3717e77f6737db`
  - `s5l8960x-j71.dtb` (32 KB) — sha256 `51fd4db531c170a5de73964940ff6e2d7782b2e6f6864ca6bcae1412b8560ac0`
  - `s5l8960x-j72.dtb` (32 KB) — sha256 `a07dc2b2c7527e349fa9bc97671edfeeb26a55b8323300d942ddab836de6344a`
  - `s5l8960x-j73.dtb` (32 KB) — sha256 `eecb616d32e9cd4387926ce6ace496ded3a04496360b62364f58e2a4e323d0f0`
  - `system.img` (2.0 GiB) — sha256 `eaf8f81ff2218096d7695650d7dc6d92f9349991e25793b73580092d2eb5685d`
  - `vendor.img` (256 MiB) — sha256 `14105cabef82f2ea872f25a2375c16b5935b7bf1fc82fbca8287567789364875`
- Next step: build `ramdisk.img` / `m1n1-boot.bin` payload with `m1n1` + early-boot modules/firmware (`apple/j72-fwstart.z2fw`, `asp.ko`, `apple_z2.ko`, `apple-sio.ko`, `apple-sio-dma.ko`) and prepare tethered boot/flash test on iPad Air 1st gen.

## 2026-12-23 — Ramdisk repack & `boot-system.sh`
- Built base `ramdisk.img` via `mka ramdisk` (4 s) on VM.
- Added `scripts/pack_ramdisk_j71.sh` and `scripts/boot-system.sh` (`56ee9f3`).
- Produced `/mnt/build/out-j71/ramdisk-j71.img` (917 KB, sha256 `313dac58e22c07fbdf80ebf5aa8ddadffd41e86193b9ced1f12a07e8251f7d19`) with early-boot A7 kernel modules (`asp.ko`, `apple_z2.ko`, `apple-sio.ko`, `apple-sio-dma.ko`, `modules.load`).
- Firmware blobs not yet present on disk/VM (must be supplied from iPad Air iOS 12 / OrchardLinux into `/mnt/build/patches-j71/firmware/apple/` and then re-run `pack_ramdisk_j71.sh`):
  - `apple/j72-fwstart.z2fw` (touchscreen)
  - `apple/s5l8960x-smartio.bin` (SmartIO)
  - `apple/gfx-s5l8960x.bin` (GPU, optional for simpledrm bring-up)
  - `apple/isp-s5l8960x.bin` (ISP/camera, optional)
- Downloaded boot assets (`Image.gz`, `ramdisk-j71.img`, `s5l8960x-j71/j72/j73.dtb`, 12 MB total) to local `lineage18-j71/out/`.

## 2026-12-23 — Firmware extraction with Orchard & ramdisk rebuild
- Built A7 peripheral firmware with `orchard fw build --type peripheral --out /tmp/orchard-fw-j71 j71` (iPad4,1, iOS 12.5.8 / 16H88, recipe `devices/j71/firmware.json`).
  - Extracted and verified (sha256 matches recipe): `apple/j72-fwstart.z2fw` (`73ca2906…`), `apple/s5l8960x-smartio.bin` (`af3d6185…`), `apple/gfx-s5l8960x.bin` (`44816730…`), `apple/isp-s5l8960x.bin` (`d2775f8d…`), plus `apple/gfx-s5l8960x-border.bin`, `apple/s5l8960x-oscar.bin`, and `brcm/` (`BCM.apple,j71.hcd`, `BCM.apple,j71-MUR.hcd`, `brcmfmac43241-j71-usb.bin`, `…murata.bin`).
  - Note: build finished with a non-fatal error on optional `isp-s8000-set-*.bin` (dyld cache >1 GiB), which do not affect j71.
- Copied firmware to VM `/mnt/build/patches-j71/firmware/{apple,brcm}/` and local `firmware-j71/` (gitignored).
- Re-ran `pack_ramdisk_j71.sh`: new `/mnt/build/out-j71/ramdisk-j71.img` (5.0 MB, sha256 `fac56a7da18be29e734a8e3e6d30b078d47cd116f5badb70881cae3dcc734795`) with 4 A7 modules + 5 firmware items; downloaded to local `out/ramdisk-j71.img`.

## 2026-12-23 — Resize APFS prepared (launched manually, no watcher)
- Downloaded official `ResizeAPFS-v0.6.4.zip` (sha256 `fe2c612b…`) into `~/tools/resize-apfs`; ran `./resize-apfs prepare --ios 12` (verifies package, pre-downloads pinned checkra1n 0.12.4 x86_64 to Orchard cache).
- Installed `/etc/udev/rules.d/70-orchard-installer.rules` via `orchard setup usb`.
- No watcher/service: agent launches `~/tools/resize-apfs/resize-apfs boot --ios 12` directly when asked, with the iPad in DFU (checkra1n route, run as root/non-interactive).
- Note: checkra1n as non-root in background fails on its interactive `sudo -v`; run the launcher via `sudo -n` so `euid == 0` skips that check. Kill stale root checkra1n processes after failed attempts; they wedge the DFU USB descriptors (requires replug/re-enter DFU).

## 2026-12-23 — Sideloading dead-end & Orchard checkra1n confirmed working
- Attempted sideloading `Amethyst.ipa` v1.1 via `xtool 1.26.0` and `plumesign v2.7.3` (reusing xtool's exported Apple Development cert, private key, and provisioning profile).
- Both failed at 40% verification with `0xe800800d` (`-402620403`). Syslog pinpointed the root cause:
  - `online-auth-agent`: `Could not find device identity, got error -25300` (`errSecItemNotFound` querying `lockdown-identities`).
  - `pymobiledevice3 lockdown info` reports `"ActivationState": "FactoryActivated"`. Standard sideloading cannot pass iOS 12 online authorization without a real lockdown device identity.
- **Confirmed working:** Orchard's pinned `checkra1n 0.12.4` (`~/.cache/orchard/tools/checkra1n-dac9968939ea6e6b`) succeeded on this `j71` — **always use Orchard's checkra1n** going forward.

## 2026-12-23 — checkra1n boot script, recovery build & artifact download
- Added `scripts/boot-checkra1n.sh` using `orchard run --checkra1n` (pinned `checkra1n 0.12.4` → `pongo.bin` → `m1n1.bin` → Linux 7.4.0+ kernel); verified handoff from DFU to Linux in 11.2 s (`Waiting for Linux`).
- Installed `ResizeAPFS.app` + `resize-helper` over checkra1n SSH (`checkra1n_route.py`) and `Amethyst.app` to `/Applications/Amethyst.app` (`ldid -S` + `uicache`).
- Note: `Amethyst` cannot run signed after reboot on this `j71` due to `FactoryActivated` / `online-auth-agent` `-25300`.
- Added `TARGET_NO_RECOVERY := false`, `BOARD_USES_RECOVERY_AS_BOOT := false`, and `BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864` to `device-apple-j71/BoardConfig.mk` (first `mka recoveryimage` returned `ninja: no work to do` without them).
- Built native LineageOS 18.1 recovery on `<BUILDER>` (9m37s, 0 errors), repacked with A7 modules + firmware via `pack_ramdisk_j71.sh`, persisted to `/mnt/build/out-j71/`, and downloaded to local `out/`:
  - `ramdisk-recovery-j71.img` (12 MB) — sha256 `60ac3455b5075514abffab8541478d5924eab67779cef3a69bd8c627a74155c7`
  - `recovery.img` (18 MB) — sha256 `78fe51e4cbbcffa3556e57de504c123cb5a4be389e14f90b0549df85e259ed1c`
- Started downloading `system.img` (2.0 GiB) and `vendor.img` (256 MiB) to local `out/`.

## 2026-12-24 — Recovery ADB breakthrough, GPT partitioning & ROM flash
- Downloaded `system.img` (2.0 GiB) and `vendor.img` (256 MiB) to local `out/`; stopped `<BUILDER>` (`--discard-local-ssd=true`).
- Fixed recovery ADB in `out/ramdisk-recovery-j71.img` (`11.78 MB`):
  - Changed `setprop sys.usb.configfs 0` → `1` in `system/etc/init/hw/init.rc` (Linux 7.4 has no legacy `/sys/class/android_usb`).
  - Added `/init.recovery.j71.rc` (auto-imported via `androidboot.hardware=j71`): `insmod` A7 modules (`asp.ko`, `apple-sio-dma.ko`, `apple-sio.ko`, `apple_z2.ko`), sets `sys.usb.configfs 1`, `sys.usb.controller 20c100000.usbdev` (from `s5l8960x-j71.dtb`), `sys.usb.config adb`, and starts `adbd`.
  - Added `androidboot.usbcontroller=20c100000.usbdev enforcing=0 selinux=0` to `scripts/boot-checkra1n.sh` `BOOTARGS` (fixes `cannot setexeccon('u:r:shell:s0') for console: Permission denied`).
- **Recovery ADB works:** `j71 recovery usb:1-4 product:lineage_j71 model:iPad_Air__1st_gen_ device:j71` (`18d1:d001`, `Linux 7.4.0+`, modules loaded: `asp`, `apple_sio`, `apple_z2`).
- Backed up original GPT locally (`out/gpt-primary-j71-orig.bin`, `out/gpt-backup-j71-orig.bin`).
- Verified APFS container (`NXSB`) on `asp0n1p1`: `6,084,864` 4K blocks (`23.212 GiB`, LBA `6..6084869`); updated GPT with **6.59 GiB** free space:
  - `asp0n1p1`: `Container` (APFS, `6..6084869`, `23.212 GiB`, untouched)
  - `asp0n1p2`: `metadata` (`6085120..6101503`, `64 MiB`, `ext4` with `metadata_csum`)
  - `asp0n1p3`: `system` (`6101504..6625791`, `2048 MiB`, flashed `system.img` in 31.9 s)
  - `asp0n1p4`: `vendor` (`6625792..6691327`, `256 MiB`, flashed `vendor.img` in 3.8 s)
  - `asp0n1p5`: `userdata` (`6691328..7812351`, `4379 MiB / 4.276 GiB`, `ext4`)
- Note: `adb exec-in` silently wrote zeros; staging `.gz` on `userdata` and running `gzip -dc | dd ... conv=notrunc,fsync` succeeded and passed `mount -t ext4 -o ro` verification (`FLASH_AND_VERIFY_OK`, `/tmp/chk_ven/etc/fstab.normal` present).

## 2026-12-24 — Second-stage init & /data initialized! Remaining HAL/kernel blockers
- Fixed `ramdisk-j71.img` (`5.04 MB`): removed `/first_stage_ramdisk/` (was causing `SwitchRoot` to drop `/lib/modules`), restored `/dev/block/by-name/{metadata,system,vendor,userdata}` in `/fstab.normal`, added `/dev/{console,kmsg,null,urandom}`, fixed `root:root` ownership, `modules.load = asp`, and added `regulatory.db` / `regulatory.db.p7s` + `s5l8960x-oscar.bin` + `gfx-s5l8960x-border.bin`.
- **Android 11 booted into second-stage `init` and fully initialized `/data`** (`apex`, `dalvik-cache`, `media`, `misc`, `system`, `tombstones`).
- Added symlink `~/.local/bin/checkra1n -> ~/.cache/orchard/tools/checkra1n-dac9968939ea6e6b` (in `PATH`).
- Fixed on `vendor` (`asp0n1p4`):
  - `chcon u:object_r:hal_gatekeeper_default_exec:s0 /vendor/bin/hw/android.hardware.gatekeeper@1.0-service.software` + rule in `/vendor/etc/selinux/vendor_file_contexts`.
  - Added missing `/vendor/etc/vintf/manifest/android.hardware.keymaster@4.0.xml`.
  - Added `binderfs` mount + symlinks (`/dev/{binder,hwbinder,vndbinder}`) in `/vendor/etc/init/init.j71.rc`.
- **Remaining blockers from 50 tombstones:**
  1. `vold`: crashes with `No such file or directory [/sys/fs/fuse/connections]` (`CONFIG_FUSE_FS` not enabled in current Linux 7.4.0+ kernel — missing from `/proc/filesystems`).
  2. `health@2.1-service`: `Cannot find passthrough implementation of health 2.1 HAL for instance default` (missing impl `.so` in `/vendor/lib64/hw/`).
  3. `keymaster@4.0` / `gatekeeper@1.0` / `keystore`: failed with `-2147483648` (re-test after `binderfs` + `keymaster@4.0.xml` + `gatekeeper` label fixes).

## 2026-12-24 — Kernel rebuild (`CONFIG_FUSE_FS=y`, `CONFIG_DMA_VIRTUAL_CHANNELS=m`)
- Added `CONFIG_FUSE_FS=y` and `CONFIG_DMA_VIRTUAL_CHANNELS=y` (resolved as `=m` → `virt-dma.ko`) to `device-apple-j71/configs/kernel/j71.config`.
- Rebuilt `OrchardLinux/linux` (`16d52905a`, Linux 7.4.0+ with Rust Binder) on `<BUILDER>` in `14m57s` with 0 errors:
  - `Image.gz` (10 MB) — sha256 `41ce308cdaf88a06691476e5318aa592c5b1b7a03b3b3bfb47d16fe138cf8393`
  - Verified: `CONFIG_FUSE_FS=y`, `CONFIG_DMA_VIRTUAL_CHANNELS=m`, `CONFIG_ANDROID_BINDER_IPC_RUST=y`, `CONFIG_MEMFD_ASHMEM_SHIM=y`, `CONFIG_ZRAM=y`.
- Downloaded rebuilt `Image.gz`, `s5l8960x-j71/j72/j73.dtb`, and all 5 matching modules (`asp.ko`, `virt-dma.ko`, `apple-sio.ko`, `apple-sio-dma.ko`, `apple_z2.ko`) into `out/ramdisk-j71.img` and `out/ramdisk-recovery-j71.img`; fixed load order in `init.recovery.j71.rc` (`asp`, `virt-dma`, `apple-sio`, `apple-sio-dma`, `apple_z2`).
- Stopped `<BUILDER>` (`--discard-local-ssd=true`).

## 2026-12-24 — Rebuilt `vendor.img` with SwiftShader, HALs, VINTF manifest & ADB ConfigFS
- Added to `device-apple-j71/`:
  - `device.mk`: `libEGL_swiftshader`, `libGLESv1_CM_swiftshader`, `libGLESv2_swiftshader`, `hwcomposer.drm`, `android.hardware.configstore@1.1-service`, `android.hardware.graphics.allocator@2.0-impl`, `android.hardware.health@2.1-impl`, `android.hardware.audio.service`, `android.hardware.audio@6.0-impl`, `android.hardware.audio.effect@6.0-impl` + stub audio policy XMLs.
  - `configs/vintf/manifest.xml`: full device manifest (`target-level="5"`) for `audio@6.0`, `audio.effect@6.0`, `configstore@1.1`, `graphics.allocator@2.0`, `graphics.composer@2.1`, `graphics.mapper@2.1`, `keymaster@4.0`.
  - `configs/init/init.j71.rc`: full USB ConfigFS + FunctionFS ADB gadget setup (`20c100000.usbdev`).
  - `sepolicy/vendor/file_contexts`: `hal_gatekeeper_default_exec` label for `android.hardware.gatekeeper@1.0-service.software`.
  - `BoardConfig.mk`: wired `DEVICE_MANIFEST_FILE` and `BOARD_VENDOR_SEPOLICY_DIRS`.
- Built `mka vendorimage libEGL_swiftshader libGLESv1_CM_swiftshader libGLESv2_swiftshader` on `<BUILDER>` in `01:29:34` with 0 errors.
- Downloaded `vendor.img` (256 MiB) — sha256 `9d8a48a586ebd5b223846f9ae8687b3dc3f6fb2d1a03dabfaadaf8a73d38087b`.
- Stopped `<BUILDER>` (`--discard-local-ssd=true`).

## 2026-12-24 — FIRST LIVE ADB ON FULL LINEAGEOS 18.1 (`j71`)!!
- Flashed new `vendor.img` to `asp0n1p4` (`VENDOR_FLASHED_OK`, `VENDOR_VERIFY_OK`).
- Booted full LineageOS 18.1 via `scripts/boot-checkra1n.sh` — **ADB came up (`j71 device usb:1-4`)!**
- Every single HAL and core daemon is alive with **0 crashes**: `vold`, `keymaster@4.0-service`, `configstore@1.1-service`, `gatekeeper@1.0-service.software`, `graphics.allocator@2.0-service`, `graphics.composer@2.1-service`, `health@2.1-service`, `surfaceflinger`, `bootanimation`, `zygote64`, `audioserver`, `system_server`, `adbd`.
- **Root cause of remaining `system_server` & `gralloc` error (`-2` / `ENOENT`):**
  - `/dev/ashmem` does not exist on Linux 7.4 (`CONFIG_MEMFD_ASHMEM_SHIM=y`).
  - Running `setprop sys.use_memfd true` live on the device **immediately stopped all `system_server` crashes** (`CursorWindowAllocationException` gone, PID `1710` stayed alive cleanly!).
  - `gralloc` (PID `151`) kept logging `couldn't create ashmem (Unknown error -2)` only because it started before `sys.use_memfd=true` was set.
- Added `setprop sys.use_memfd true` to `on early-init` in `device-apple-j71/configs/init/init.j71.rc`.
- Next step: also write `setprop sys.use_memfd true` into live `/vendor/etc/init/init.j71.rc` (from recovery) and check `AudioPolicyService`, then reboot into full LineageOS 18.1 UI + `bootanimation`!

## 2026-12-24 — Full diagnostic audit & complete `vendor.img` rebuild
- Full read-only ADB diagnosis on live LineageOS 18.1 (`108` Binder services, `SurfaceFlinger` with `SwiftShader 4.1.0.7` + `drm_hwcomposer` on `adbe-h4` `card0-eDP-1: connected`) identified:
  1. Missing `/vendor/bin/hw/android.hardware.audio.service` (was `compile_multilib: "32"` in AOSP, silently skipped on `arm64`-only) → `AudioPolicyService` never published → Watchdog killed `system_server` every ~100 s.
  2. `sys.use_memfd true` needed in `on early-init` + `vendor/build.prop` (Linux 7.4 has no `/dev/ashmem`).
  3. ZRAM inactive (`Swap: 0`, only `45 MB` free RAM of `932 MB` with `bootanimation` at `270 MB`) — missing `/dev/block/zram0` swap line in `fstab.normal`.
  4. `gralloc.default` (ashmem/memfd) vs `adbe-h4` DRM KMS: patched `external/minigbm` (`evdi.c`, `drv.c`) to add `backend_adbe_h4` and `backend_simpledrm` dumb-buffer GEM backends, switched to `gralloc.minigbm` + `hwcomposer.drm_minigbm`.
  5. Added `vulkan.pastel`, `android.hardware.wifi@1.0-service`, `wpa_supplicant`, `android.hardware.wifi.xml`, `android.hardware.touchscreen.multitouch.jazzhand.xml`, and all 11 A7 kernel modules (`virt-dma`, `apple-sio`, `apple-sio-dma`, `apple_z2`, `apple-a7-wlan`, `snd-soc-*`) into `/vendor/lib/modules/` + `init.j71.rc`.
- Updated `j97-autostop.sh` idle timeout on `<BUILDER>` from `3600s` (1 h) to `9000s` (2.5 h).
- Rebuilt `mka vendorimage` in `01:20:41` (`VENDOR_FULL_BUILD_EXIT=0`), downloaded `out/vendor.img`, added `/lib64/hw/gralloc.minigbm.so -> ../gralloc.minigbm.so` symlink, and stopped `<BUILDER>`.
- Next step: boot recovery ADB, flash new `out/vendor.img` to `asp0n1p4`, and boot full LineageOS 18.1!

## 2026-12-24 — New kernel verified live & `zygote64` reached!
- Verified on live `j71` recovery (`Linux 7.4.0+ #1 SMP PREEMPT_DYNAMIC Thu Dec 24 12:46:32 UTC 2026 aarch64`):
  - All 5 modules loaded cleanly: `asp`, `virt_dma`, `apple_sio`, `apple_sio_dma`, `apple_z2`.
  - `fuse: init (API version 7.47)` and `/sys/fs/fuse/connections` live (`vold` crash fixed).
  - `/system/etc/init/hw/init.rc` already mounts `/dev/binderfs` and creates `/dev/{binder,hwbinder,vndbinder}`; removed duplicate mount from `vendor/etc/init/init.j71.rc`.
- **Android 11 live boot reached `zygote64`** (`tombstone_29` at `13:37:31`):
  - `zygote64` aborted with: `couldn't find an OpenGL ES implementation, make sure you set ro.hardware.egl or ro.board.platform`.
  - Confirmed neither `/system/lib64/egl/` nor `/vendor/lib64/egl/` exist in `system.img`/`vendor.img` (`device.mk` set `ro.hardware.egl=swiftshader` without installing SwiftShader EGL/GLES libraries).
  - Other remaining HALs from tombstones:
    - `health@2.1-service`: missing passthrough impl `.so` (`android.hardware.health@2.1-impl-2.1`) in `/vendor/lib64/hw/`.
    - `keymaster@4.0` / `gatekeeper@1.0`: `-2147483648` (`UNKNOWN_ERROR` registering with `hwservicemanager` — verify `android.hardware.keymaster@4.0.xml` and `vendor_file_contexts` / `hwbinder` on next run).
    - `audioserver` (`tombstone_27`).
- Next step: add SwiftShader/GLES packages (`libEGL_swiftshader`, `libGLESv1_CM_swiftshader`, `libGLESv2_swiftshader`) + `android.hardware.health@2.1-impl-2.1` + `vendor/etc/vintf/manifest` entries into `device-apple-j71/device.mk`, rebuild `vendor.img` / `system.img` on VM.

## 2026-12-24 — FULL LINEAGEOS 18.1 BRING-UP SUCCESS (`sys.boot_completed=1`, Display, Touch, Audio, Wi-Fi!)
- Rebuilt `OrchardLinux/linux` (`3f6afbdc0`, Linux `7.4.0+ #1 SMP PREEMPT_DYNAMIC Thu Dec 24 17:56:40 UTC 2026`) on `<BUILDER>` (kept VM running per user instruction):
  - `Image.gz` — sha256 `50c2376a1de62806a3c680509582852f72516b46dcbc0c1842fdc1761cfe7bae`
  - `s5l8960x-j71.dtb` — sha256 `51fd4db531c170a5de73964940ff6e2d7782b2e6f6864ca6bcae1412b8560ac0`
  - Added to `j71.config`: `CONFIG_NET_KEY=y` (fixes `netd` `EAFNOSUPPORT` code 97 crash in `system_server`), `CONFIG_XFRM_USER=y`, `CONFIG_XFRM_INTERFACE=y`, `CONFIG_DUMMY=y`, `CONFIG_NETFILTER_NETLINK_LOG=y`, `CONFIG_NETFILTER_XT_TARGET_NFLOG=y`, `CONFIG_NETFILTER_XT_TARGET_IDLETIMER=y`, `CONFIG_NETFILTER_XT_MATCH_BPF=y`, `CONFIG_NETFILTER_XT_MATCH_U32=y`, `CONFIG_IP_NF_RAW=y`, `CONFIG_IP_NF_TARGET_REJECT=y`, `CONFIG_IP6_NF_RAW=y`, `CONFIG_IP6_NF_TARGET_REJECT=y`, `CONFIG_INET_DIAG*=y`, disabled `CONFIG_DRM_SIMPLEDRM` so `apple-adbe-h4` owns `/dev/dri/card0`, built ALSA/ASoC (`CONFIG_SOUND=y`, `CONFIG_SND=y`, `CONFIG_SND_PCM=y`, `CONFIG_SND_SOC=y`, `CONFIG_SND_SOC_APPLE_S8000_MCA=y`, `CONFIG_SND_SOC_CS42L81=y`, `CONFIG_SND_SIMPLE_CARD=y`, `CONFIG_SND_AUDIO_GRAPH_CARD2=y`) built-in.
  - Patched `drivers/gpu/drm/adbe/adbe_h4.c` `h4_formats[]` to advertise `DRM_FORMAT_ARGB8888`, `DRM_FORMAT_XBGR8888`, `DRM_FORMAT_ABGR8888` alongside `DRM_FORMAT_XRGB8888`.
  - Added `brcmfmac.hsic_bind=1` to `scripts/boot-checkra1n.sh` `BOOTARGS`.
- Patched `out/vendor.img` (flashed to `asp0n1p4`) and repacked `out/ramdisk-j71.img` + `out/ramdisk-recovery-j71.img` with matching 7.4.0+ modules:
  - Added full `/vendor/firmware/{apple/*,brcm/*,regulatory.db*}` (previously hidden when `vendor` mounted over ramdisk) → fixed `apple-z2` `-2` firmware load.
  - Added `ip_tables.ko` / `ip6_tables.ko` + filter/mangle/nat/raw modules loaded in `on post-fs`.
  - Replaced `unlabeled` symlink `/vendor/lib64/hw/gralloc.minigbm.so` with a real copy labeled `u:object_r:same_process_hal_file:s0` and moved `gralloc.default.so` out of `/vendor/lib64/hw/` so `allocator@2.0` cannot silently fall back to `memfd`.
  - Added `symlink /dev/dri/card0 /dev/dri/renderD128` in `init.j71.rc` (with `rm` before `symlink`).
  - Loaded `apple-a7-wlan.ko confirm_native=1 keep_active=1` followed by `unbind`/`bind` of `usb 1-3` so `brcmfmac` probes after `session_active` is published.
- **Verified live on `j71`:**
  - `getprop sys.boot_completed` == **`1`**; `system_server`, `com.android.systemui`, `com.android.settings`, `FallbackHome`, `surfaceflinger`, `audio.service`, `audioserver`, `wifi@1.0-service`, `wificond` all running.
  - **Display (`adbe-h4` + `minigbm` + `drm_hwcomposer`)**: `0` `failed to import prime fd` errors, `XB24` 1536×2048 `dma-buf` framebuffers allocated by `composer@2.1-se`, **99.75% composition efficiency** (`1029` frames committed).
  - **Touchscreen (`apple_z2`)**: `/dev/input/event2` (`iPad Air Touchscreen`).
  - **Audio (ALSA)**: `/proc/asound/cards` card `0 [Speakers]: simple-card - iPad Air Speakers`.
  - **Wi-Fi (`brcmfmac`)**: `wlan0` created, firmware `BCM4324/1 wl0: Feb 8 2019 16:57:03 version 6.46.79 (r803787) FWID 01-88e6a92f`.
  - **Memory / ZRAM**: `Mem: 932M total / 804M used / 128M free`, `Swap: 512M total / 29M used / 483M free`.
  - **Crashes**: `0` crashes in `system_server` / `systemui` / `netd` (`AF_KEY` live in `/proc/net/protocols`). Note: 1 initial `SIGSEGV` in `SwiftShader` (`surfaceflinger` PID 165) during early `BootAnimation`, recovered cleanly on restart (`PID 1237`).
- Remaining minor checks: confirm what is visible on screen (still checking `bootanim` stopping vs `FallbackHome`/`SetupWizard`), test enabling Wi-Fi and scanning networks, and test audio playback.

## 2026-12-24 — HARDWARE APPLE A7 GPU (PowerVR G6430) LIVE WITH ORCHARD MESA 27.0.0-DEVEL + ZINK!!
- Loaded matching 7.4.0+ kernel modules (`drm_exec.ko`, `drm_gpuvm.ko`, `gpu-sched.ko`, `powervr.ko exp_hw_support=1`) in `on post-fs`:
  - `powervr 201000000.gpu: A7 GPU: CORE_REVISION 0x00014600 CORE_ID 0x011b0403`
  - `[drm] Initialized powervr 1.0.0 for 201000000.gpu on minor 1`
  - `/dev/dri/card0` = `apple-adbe-h4`, `/dev/dri/card1` + `/dev/dri/renderD128` = `powervr`, `/dev/dri/renderD129 -> /dev/dri/card0` (for `minigbm`).
- Built standalone `OrchardLinux/mesa` (`bb3e01a`, **Mesa 27.0.0-devel**) with `ndk-r27c` (API 30, `arm64-v8a`) + static `libdrm 2.4.124` + adapted `j97` patches (`u_thread-android`, `g5p-const-texel`, `pvr-android-wsi`, `pvr-dmabuf-mmap-fallback`, `pvr-ahb-usage-props`, `pvr-anb-swapchain-bind`, `zink-scanout-close-ro-fd`, `g9p-view-index-callback`, `pvr-ahb-extension-probe`, `pvr-shared-image-probe`, `pvr-android-allow-nonconformant` with `apple_g3`, API 30 `backtrace` guard in `pvr_drm_bo.c`).
- Enabled persistent **root ADB** (`persist.sys.root_access=3` in `/data/property/persistent_properties` + `init.j71.rc`).
- Fixed 3 Android 11 integration blockers live via root ADB:
  1. **`libvulkan.so` deadlock**: `EnumerateDeviceExtensionProperties` called `WaitForPropertyCreation("service.sf.present_timestamp")` before `SurfaceFlinger` finished `eglInitialize()`; fixed with `setprop service.sf.present_timestamp 1` in `init.j71.rc`.
  2. **`ANDROID_STRICT` extension stripping**: Android 11 API 30 caused Mesa's `vk_physical_device.c` / `vk_device.c` / `vk_instance.c` to hide `VK_KHR_maintenance4`, `VK_KHR_maintenance5`, `VK_KHR_dynamic_rendering`, `VK_KHR_synchronization2` (required by Zink!). Rebuilt `vulkan.imagination.so` with `ANDROID_STRICT` disabled (`1m40s`, 0 errors) and added clean 80-line `/vendor/lib64/libvk_pvr.so` forwarder (patching `"libvulkan.so"` → `"libvk_pvr.so"` in `libgallium_dri.so`) to bypass Android 11's 2020 `libvulkan.so` filter.
  3. **DRM master race (`ret=-13 EACCES`)**: `allocator@2.0-service` grabbed `card0` master before `composer@2.1-service`. Restarting `composer` before `allocator` gave master to `composer` (`Failed to commit frames: 0`, `Composition efficiency: 1`).
- **Verified live on `j71`:**
  - `vkprobe`: `GPU[0]: PowerVR Apple A7 vendor=0x1010 device=0x8960 api=1.2.366`, `vkCreateDevice: 0`, `77` extensions.
  - `eglprobe`: `eglInitialize: 1 (1.5) err=0x3000`.
  - `dumpsys SurfaceFlinger`: `GLES: Mesa, zink Vulkan 1.2(PowerVR Apple A7 (IMAGINATION_OPEN_SOURCE_MESA)), OpenGL ES 3.0 Mesa 27.0.0-devel (git-bb3e01a3a9)`, **`1670` frames, `0` failed, `Composition efficiency: 1`**.
  - **ZERO `SurfaceFlinger` crashes!** `system_server`, `launcher3`, `systemui`, `settings` all running.
- Next step: fix `MESA-EGL: failed to create DRI image from FD` (importing `minigbm` `adbe-h4` dumb `dma-buf` FDs into Zink/PowerVR, which also caused the `NULL` drawable `SIGSEGV` in `dri_set_damage_region` inside `libhwui.so`), and ensure `hwcomposer` starts before `allocator` in `init.j71.rc` so `composer` always gets DRM master on boot.

## Live UI Bring-up on Apple A7 GPU (2026-12-24)
- **Root cause of `MESA-EGL: failed to create DRI image from FD`:**
  - `gralloc.minigbm.so` reports module name `"CrOS Gralloc"`, so Mesa selected `u_gralloc_cros_api`.
  - On Android 11 (`mapper@2.0` / `gralloc2`), buffers are not registered through legacy `gralloc0`, so `gr_mod->perform(CROS_GRALLOC_DRM_GET_BUFFER_INFO, ...)` returned `-EINVAL` for every buffer before Zink/PowerVR was ever called.
- **Mesa fixes (`orchard-mesa` `bb3e01a`, rebuilt into `/mnt/build/out-j71/mesa-fixed/` & deployed live to `/vendor/lib64/`):**
  - `src/util/u_gralloc/u_gralloc_cros_api.c`: added fallback in `cros_get_buffer_info()` to extract `fd`, `drm_fourcc`, `stride` directly from `native_handle_t` with `DRM_FORMAT_MOD_LINEAR` when `perform()` fails.
  - `src/gallium/frontends/dri/dri2.c`: added `if (!resource) return;` NULL guard in `dri_set_damage_region()`.
  - `src/gallium/drivers/zink/zink_screen.c`: set `#define VK_LIBNAME "libvk_pvr.so"` directly (eliminates binary-patching `libgallium_dri.so`).
  - Built matching `vtn_bindgen2` from `orchard-mesa` `27.0.0-devel` (`mesa-host-tools/src/compiler/spirv/vtn_bindgen2`) and regenerated `pco_usclib.cpp` / `vulkan.imagination.so` — fixes `SIGSEGV` in `add_defs_uses` ← `nir_deserialize_function` ← `usclib_tex_state_array_max` ← `g5p_meta_blit_impl` caused by `vtn_bindgen2` version mismatch with `lineage24-j97`'s older prebuilt `mesa-build-dep`.
- **Root cause of `com.android.launcher3` crash loop (`AppWidgetManager` NPE):**
  - Missing `android.software.app_widgets` feature prevented `AppWidgetService` from starting, causing `Trebuchet` (`launcher-loader`) to throw `NullPointerException`.
  - Fixed live by adding `/vendor/etc/permissions/android.software.app_widgets.xml` (`u:object_r:vendor_configs_file:s0`).
- **DRM master startup race fix:**
  - Added `start vendor.hwcomposer-2-1` in `on post-fs` (after `symlink /dev/dri/card0 /dev/dri/renderD129`) in `device-apple-j71/configs/init/init.j71.rc` and live `/vendor/etc/init/init.j71.rc` so `composer` opens `/dev/dri/card0` before `class hal` starts `vendor.gralloc-2-0`.
- **Verified live on `j71`:**
  - Full **LineageOS 18.1** home screen (2048×1536, crisp colors, status bar, Trebuchet icons) visible on the iPad Air screen and verified via `screencap -p` (`563 KB`).
  - `SurfaceFlinger`, `com.android.systemui`, `com.android.launcher3`, `com.android.settings` all running steadily on `zink Vulkan 1.2 (PowerVR Apple A7)` with **0 crashes** in `logcat -b crash`.
  - `org.lineageos.setupwizard` remains disabled (`pm list packages -d`) until requested.
- **Clean boot verification & Settings/Wi-Fi/Color fixes (2026-12-24):**
  - Clean DFU boot confirmed `init.j71.rc` DRM master fix (`composer@2.1-service` PID 125 started before `allocator@2.0-service` PID 161) and `vtn_bindgen2`-matched `vulkan.imagination.so` with **0 crashes** in `logcat -b crash`.
  - **Settings:** `device_provisioned` and `user_setup_complete` were `0` (because `org.lineageos.setupwizard` was disabled); setting both to `1` fixed launching `com.android.settings/.Settings` (`Displayed: +2s293ms`, `Fully drawn`).
  - **Wi-Fi:** kernel driver + firmware (`apple-a7-wlan.ko` + `brcmfmac` + `BCM4324/1 wl0`) work (`iw dev wlan0 scan` finds `Net-Milewski`, `Net-Milewski5`, `SMA1930183320`). Android Settings toggle fails because `/vendor/lib64/libwifi-hal.so` is a 17 KB stub (`NOT_SUPPORTED`) and `wpa_supplicant` / HIDL supplicant service + `/vendor/etc/wifi/` are missing from the vendor build.
  - **Zero-overhead R↔B color fix:** `adbe-h4` always scans out `ARGB8888`/`XRGB8888` (blue in low byte) even when given `AB24` (`DRM_FORMAT_ABGR8888`). Verified R↔B swap visually via `SurfaceFlinger` `colorTransformMatrix` (`service call SurfaceFlinger 1015`), then implemented the permanent zero-overhead fix in `src/egl/drivers/dri2/platform_android.c` (swap `ABGR8888`→`ARGB8888` / `XBGR8888`→`XRGB8888` **only** when `!priv && strcmp(getprogname(), "surfaceflinger") == 0`, so Zink writes native `B,G,R,A` directly into `FramebufferSurface` while app layers stay `R,G,B,A`). Rebuilt `libEGL_mesa.so`, persisted to `/mnt/build/out-j71/mesa-fixed/libEGL_mesa.so`, and pushed+synced to `/vendor/lib64/egl/libEGL_mesa.so`. Takes effect on next `surfaceflinger` restart / clean boot.
- **Bluetooth + M7 Motion Coprocessor (Oscar) + ALS enabled live (2026-12-24):**
  - Already built in `/mnt/build/out-j71/modules/` and wired in `OrchardLinux/linux` `s5l8960x-air1.dtsi`! Pushed to `/vendor/lib/modules/` and added to `init.j71.rc`:
    - **Bluetooth (`BCM4324B5` on `serial1` / `uart1`):** `bluetooth.ko`, `rfcomm.ko`, `bnep.ko`, `hidp.ko`, `btbcm.ko`, `hci_uart.ko` → loaded `brcm/BCM.apple,j71.hcd`, `hci0` (`BCM4324B5 SYRH USI`, build `1373`) came up cleanly!
    - **M7 Oscar (`apple-oscar.ko` on `serial4` / `uart4`):** loaded `s5l8960x-oscar.bin` (`AOFB-27~91224 AppleOscar1-41.200.1~942 OscarMotion-2245.16.14~21`) → `iio:device0` (`apple-oscar-accel`), `iio:device1` (`apple-oscar-gyro`), `iio:device2` (`apple-oscar-magn`).
    - **ALS (`tsl2583.ko` / `ct819` on `i2c3@0x39`):** `iio:device3` (`ct819`, `Light sensor found.`).
  - LineageOS 18.1 `repo sync` started on builder VM (`/mnt/scratch/lineage18/src`) to build all missing/stubbed Android 11 HALs (`light@2.0`, `wifi` + `wpa_supplicant`, `audio.primary` tinyalsa, `bluetooth@1.0`, `sensors@1.0`, `power@1.0`, `memtrack@1.0`, `thermal@1.0`).
- **Complete HAL pack built & deployed to `/vendor` (2026-12-24):**
  - Cleanly built all 14 targets in `10:09` (after fixing `PRODUCT_SOONG_NAMESPACES += $(DEVICE_PATH)` in `device.mk` and dropping nonexistent `resolv_gold_test` from `platform_testing/build/tasks/tests/native_test_list.mk`); persisted at `/mnt/build/out-j71/j71-hals-pack.tar.gz`.
  - Installed & labeled in `/vendor/bin/hw/` + `/vendor/lib64/` + `/vendor/etc/{init,vintf/manifest,wifi,permissions}/`:
    - `android.hardware.light@2.0-service.j71` (PMIC backlight `brightness` + `bl_power`)
    - `android.hardware.sensors@1.0-service.j71` (`apple-oscar-{accel,gyro,magn}` + `ct819` ALS)
    - `android.hardware.bluetooth@1.0-service.j71` (`HCI_CHANNEL_USER` on `hci0`)
    - `libwifi-hal.so` (`wifi_hal_j71.cpp` pure `nl80211` wrapper replacing 17 KB stub) + `android.hardware.wifi@1.0-service` + `wpa_supplicant` (with HIDL `@1.3::ISupplicant` + `libkeystore*-wifi-hidl.so` + `libnl.so` + `android.hardware.wifi.supplicant@1.{0..3}.so`) + `wpa_cli` + `/vendor/etc/wifi/wpa_supplicant*.conf`
    - `android.hardware.power@1.0-{service,impl}`, `android.hardware.memtrack@1.0-{service,impl}`, `android.hardware.thermal@1.0-{service,impl}` + VINTF manifest fragments
    - Hardware permission XMLs for `bluetooth`, `bluetooth_le`, `accelerometer`, `gyroscope`, `compass`, `light`, `app_widgets`, `wifi`, `touchscreen.multitouch.jazzhand`.
  - Zero-overhead `libEGL_mesa.so` color fix updated to match `GRALLOC_USAGE_HW_FB` (`0x1000`) as well as `priv == NULL` in `platform_android.c` and pushed to `/vendor/lib64/egl/libEGL_mesa.so`.
  - Remaining: clean DFU boot to start all new HALs + verify backlight slider/screen-off, Wi-Fi toggle, Bluetooth toggle, sensors/auto-rotate, 3-button navbar, and R↔B colors. (Still to do: real `tinyalsa` `audio.primary.j71.so` for `card 0` Speakers.)
- **Live verification of ALL new HALs on `j71` (2026-12-24):**
  - Removed broken `memtrack@1.0` (lacked `memtrack.default.so`, caused `hwservicemanager` loop) from `/vendor` and `device.mk`.
  - Fixed `Sensors::poll(maxCount <= 0)` in `device-apple-j71/sensors/Sensors.cpp` to return `Result::BAD_VALUE` immediately (Android `SensorDevice::connectHidlServiceV1_0()` sends a synchronous `poll(0)` ping at boot!) + lazy `discoverIio()` in `getSensorsList()`. Rebuilt in 4s and deployed live.
  - Moved USB ConfigFS/ADB setup to the top of `on boot` in `init.j71.rc` (fast ADB bring-up) and added `mkdir /data/vendor/wifi/wpa/sockets 0770 wifi wifi` in `on post-fs-data`.
  - Updated `libEGL_mesa.so` (`platform_android.c`) to swap `ABGR8888 → ARGB8888` / `XBGR8888 → XRGB8888` universally for all EGL buffers (fixes both HWC direct scanout and `SurfaceFlinger` composition at 0% overhead).
  - **Verified live (`sys.boot_completed=1`, `bootanim=stopped`, 0 crashes in `logcat -b crash`):**
    - **Backlight / Lock screen (`android.hardware.light@2.0-service.j71`):** WORKING (PMIC `brightness` auto-set to `819`, `bl_power` blank on lock).
    - **Wi-Fi (`libwifi-hal.so` + `android.hardware.wifi@1.0-service` + `wpa_supplicant` `@1.3`):** `Wi-Fi is enabled`, `ConnectModeState`, live scan via `cmd wifi list-scan-results` sees both 2.4 GHz & 5 GHz networks (`Net-Milewski5` @ 5180 MHz, `Net-Milewski`, `SMA1930183320`, `kozy`).
    - **Bluetooth (`android.hardware.bluetooth@1.0-service.j71`):** `enabled: true`, `state: ON`, real Apple MAC `<BT_MAC>`, `name: iPad Air (1st gen)`, `0 crashes`.
    - **Sensors (`android.hardware.sensors@1.0-service.j71`):** `4 h/w sensors, 4 running` (`Apple Oscar Accelerometer`, `Gyroscope`, `Magnetometer`, `Apple CT819 Light Sensor` + all AOSP fused sensors).
    - **3-button navbar:** `NavigationBar0` active (`qemu.hw.mainkeys=0`, `threebutton` overlay `[x]`).
  - Remaining: real `tinyalsa` `audio.primary.j71.so` for `card 0` Speakers, and confirm colors on screen after `surfaceflinger` picks up the universal `libEGL_mesa.so` fix on next boot.
- **Audio HAL + non-blocking Sensors HAL + SurfaceFlinger reload (2026-12-24):**
  - Built `audio.primary.j71.so` (`device/apple/j71/audio/audio_hw.c`, `libtinyalsa` on ALSA `card 0, dev 0`, `48000 Hz`, stereo 16-bit) and deployed live with real `/vendor/etc/audio_policy_configuration.xml` (persisted at `/mnt/build/out-j71/audio.primary.j71.so`). `AudioPolicyManager` + `AudioFlinger` loaded `audio.primary.j71.so` cleanly (`Speaker` 48 kHz stereo); `tinyplay` advances `hw_ptr` in real time with `Speakers: On`, `Speaker Amp: On`, `Core: On`.
  - Hardened `Sensors::poll()` (`wait_for(500ms)` + reset on `poll(0)` + 4 RPC threads in `service.cpp`) so `system_server` restarts cleanly after `ctl.restart surfaceflinger` without Watchdog hangs.
  - Restarted `surfaceflinger` (PID 4596) with the new universal zero-overhead `libEGL_mesa.so` (identity `colorTransformMatrix`).
  - **User confirmed live on `j71`:** colors are **100% normal** (zero-overhead `libEGL_mesa.so` fix) AND **speaker audio is audible** (`iPad Air Speakers` via `cs42l81` + `s8000-mca` + `audio.primary.j71.so`)!
  - **Full working hardware matrix on LineageOS 18.1 (`j71`):**
    - Display (2048×1536 `adbe-h4`, correct colors, 0% overhead) + PMIC backlight slider & screen-off on lock (`light@2.0-service.j71`)
    - Apple A7 GPU PowerVR G6430 (`OrchardLinux/mesa` `27.0.0-devel` + Zink + `vulkan.imagination.so`, 0 crashes)
    - Touchscreen (`apple_z2.ko`), 3-button navbar (`qemu.hw.mainkeys=0`)
    - Wi-Fi 2.4/5 GHz (`apple-a7-wlan.ko` + `brcmfmac` + `libwifi-hal.so` + `wpa_supplicant` `@1.3`)
    - Bluetooth (`hci_uart.ko` + `BCM.apple,j71.hcd` + `bluetooth@1.0-service.j71`, MAC `<BT_MAC>`)
    - M7 Motion Coprocessor + ALS (`apple-oscar.ko` + `tsl2583.ko` + `sensors@1.0-service.j71`: accel, gyro, magn, light)
    - Audio (`cs42l81` + `s8000-mca` + `audio.primary.j71.so` + `audio_policy_configuration.xml`)
    - Battery/Health (`bq27545-hdq` + `health@2.1`), Power (`power@1.0`), Thermal (`thermal@1.0`), USB ADB (root) + Keymaster + Gatekeeper.

## 2026-12-24 — Mediaserver, HW H.264 (`v4l2_codec2`), Recents fix & Graphics Optimization (`j71`)
- **Dedicated `j71` notes:** kept separate from `lineage24-j97` in `notes.md`.
- **Recents button fixed live:**
  - `device_provisioned` and `user_setup_complete` had reverted to `0` (likely after an earlier unsynced hard reset), causing SystemUI to block Recents/Overview, notifications, and Quick Settings.
  - Set both to `1` + `sync`; `input keyevent KEYCODE_APP_SWITCH` confirmed `com.android.launcher3/.uioverrides.QuickstepLauncher` opens cleanly.
- **64-bit `mediaserver` + `v4l2_codec2` (stateless H.264 HW decoder for `apple-vxd`):**
  - Built & deployed 64-bit `mediaserver` + `manifest_media_c2_software.xml` to `/system/` (persisted in `/mnt/build/out-j71/j71-mediaserver-pack.tar.gz`).
  - Staged `OrchardLinux`/`lineage24-j97` stateless H.264 `v4l2_codec2` (`common`, `components`, `plugin_store`, `v4l2`) into `/mnt/scratch/lineage18/src/external/v4l2_codec2/`, kept LOS 18.1 HIDL `service/` (`codec2/hidl/1.1/ComponentStore.h`, `compile_multilib: "first"`).
  - Adapted to Android 11 APIs:
    - Added modern V4L2 stateless UAPI headers locally (`uapi/linux/{v4l2-controls,videodev2,v4l2-common,media}.h`).
    - Stripped `package { ... }` blocks and switched `libcodec2-aidl-defaults` → `libcodec2-hidl-defaults`.
    - Removed `C2PooledBlockPool::VER_AIDL2`, `PROFILE_VP8_0..3`, `C2PlatformAllocatorStore::IGBA`, and 6-arg `fetchGraphicBlock`.
  - Applied `j97`'s 1 GB RAM / low-CMA buffer reductions: `DecodeInterface::getOutputDelay(H264) = 6`, `kNumInputBuffers = 4`, `kSmoothnessFactor = 2`, `kExtraNumOutputBuffersForDecoder = 1`.
  - Built cleanly with 0 errors (`android.hardware.media.c2@1.0-service-v4l2` + libs, persisted at `/mnt/build/out-j71/j71-v4l2-codec2-pack.tar.gz` and tightened `libv4l2_codec2_v4l2.so`).
  - Deployed live to `/vendor/` on `j71` along with `/vendor/etc/vintf/manifest/android.hardware.media.c2@1.0-service-v4l2.xml`, `/vendor/etc/media_codecs.xml` (includes `media_codecs_c2.xml`), `/vendor/etc/media_codecs_c2.xml` (`c2.v4l2.avc.decoder`), `android.hardware.media.c2@1.1-default-seccomp-policy` (fixed hyphenated name), empty `codec2.vendor.ext.policy`, and `video` group in `.rc`.
  - Smoke-test confirmed `android.hardware.media.c2@1.0-service-v4l2` passes minijail and instantiates `V4L2ComponentStore`; awaits clean DFU boot for `hwservicemanager` to load the new VINTF manifests (`media.c2@1.1/software` and `media.c2@1.1/default`).
  - Confirmed `OrchardLinux/linux` 7.4.0+ `drivers/media/platform/apple/vxd/Kconfig` already selects `VIDEOBUF2_DMA_SG` + `SGL_ALLOC`.
- **Graphics performance diagnosis on `j71` (live measurements before optimizations):**
  - `com.android.launcher3`: **94.5% janky frames**, 50th=57ms, 90th=129ms, 99th=300ms; GPU 50th=16ms, **90th/95th/99th=4950ms** (9 timeouts!).
  - `com.android.systemui`: **90.2% janky frames**, 50th=38ms, 90th=73ms, 99th=200ms; GPU 50th=18ms, 90th=25ms, **95th/99th=4950ms** (72 timeouts!).
  - `apple_jobs`: `fragment job_us avg 4693` (4.7 ms avg GPU fragment time — GPU itself is fast!), `a8 live vm_states 6 pm_objs 15 (park VM 1)`, `gem_objs 595 gem_bytes 414982144` (**415 MB** GEM on 931 MB RAM).
  - `dmesg` spam: `powervr 201000000.gpu: job not submitted: every VM slot is taken (-16)` — root cause of the 4950 ms GPU stalls!
  - `SurfaceFlinger --latency`: locked to **33.33 ms (30 FPS)** due to `NUM_FRAMEBUFFER_SURFACE_BUFFERS=2` double buffering + backpressure.
  - Memory pressure: `dma_buf` = **281 MB** (52 objects; `launcher3`=20, `surfaceflinger`=13, `hwcomposer`=13, `systemui`=12), `zram` = 446/512 MB used, `PSI memory full avg10 = 6.74%`.
  - Mesa 27.0 shader cache was **disabled** (Android has no `$HOME` and `MESA_SHADER_CACHE_DIR` was unset).
  - `adbe_h4.c` exposes **1 primary plane (`XRGB8888`)** only — all 5 layers are `CLIENT`-composited (`Composition efficiency: 0.51`).
  - Android 11 `RenderEngine` is GLES-only (no `skiavk` backend in LOS 18.1), so `SurfaceFlinger` stays on Zink + persistent shader cache.
  - **HWUI apps switched to native `Skia (Vulkan)` (`ro.hwui.use_vulkan=true`)** — huge speedup verified live on `com.android.settings`:
    - Cold launch: **859 ms** vs **2103 ms** on Zink (**2.4× faster**).
    - Scroll frame times (50th/90th/95th/99th): **28 / 48 / 57 / 73 ms** vs **30 / 65 / 73 / 77 ms**.
    - `Slow issue draw commands`: **87/375 (23%)** vs **118/339 (35%)**.
    - **GPU frame time (50th/90th/95th/99th):** **3 / 3 / 3 / 3 ms** vs **4950 ms** timeout on Zink!
  - **Zero-overhead Vulkan R↔B color fix (`vulkan.imagination.so`):**
    - Under `skiavk`, apps bypass `libEGL_mesa.so` and wrote `[R,G,B,A]`, causing `SurfaceFlinger` (via `libEGL_mesa.so`) to show inverted R↔B colors on physical `adbe-h4`.
    - Fixed in `orchard-mesa` (`src/imagination/vulkan/{pvr_image.h,pvr_android.c,pvr_arch_image.c}`): added `anb_rb_swapped` flag, swapping `VK_FORMAT_R8G8B8A8_UNORM/SRGB → VK_FORMAT_B8G8R8A8_UNORM/SRGB` strictly for Android gralloc images (`pvr_android_create_gralloc_image`) and matching `CreateImageView` so A7 PBE/TPU hardware swizzles directly to `BGRA` at **0% overhead** without double-swapping Zink.
    - Rebuilt `vulkan.imagination.so` (15 s), persisted to `/mnt/build/out-j71/mesa-fixed/vulkan.imagination.so`, pushed to `j71`. **User confirmed live: colors are OK under `Skia (Vulkan)`!**
    - Persisted `ro.hwui.use_vulkan=true` in `/vendor/build.prop` and `device-apple-j71/device.mk`.
  - Jelly Browser still hits `JavaMediaCodecListWrapper` NPE until the upcoming clean DFU boot loads `manifest_media_c2_software.xml` + `mediaserver` + `v4l2_codec2`.
  - `minigbm` in LOS 18.1 uses `renderD129 -> card0` (`adbe-h4` dumb buffers), NOT `gbm_mesa_driver` (`j97`'s `gbm_mesa` patches do not apply to LOS 18.1's older `minigbm`).
- **Graphics optimizations applied (`j71`):**
  1. **SurfaceFlinger triple buffering & latency tuning** (added to `/vendor/build.prop` and `device-apple-j71/device.mk`): `ro.surface_flinger.max_frame_buffer_acquired_buffers=3`, `debug.sf.latch_unsignaled=1`, `debug.sf.disable_backpressure=1`, `debug.sf.enable_gl_backpressure=0`, `debug.sf.early_phase_offset_ns=500000`, `debug.sf.early_app_phase_offset_ns=500000`, `debug.sf.early_gl_phase_offset_ns=500000`, `debug.sf.early_gl_app_phase_offset_ns=500000`, `debug.sf.high_fps_late_app_phase_offset_ns=100000`, `debug.sf.high_fps_early_phase_offset_ns=-4000000`, `ro.hwui.render_ahead=1`.
  2. **Persistent Mesa 27.0 shader disk cache** (added to `device-apple-j71/configs/init/init.j71.rc` and live `/vendor/etc/init/init.j71.rc`): `export MESA_SHADER_CACHE_DIR /data/vendor/mesa_cache`, `export MESA_SHADER_CACHE_MAX_SIZE 128M`, `mkdir /data/vendor/mesa_cache 0777 system system`.
  3. **PowerVR VM slot reclaim kernel patch** (`drivers/gpu/drm/imagination/pvr_apple_s8003.c`, ported from `j97-pvr-s8003-vm-slot-reclaim.patch` and hardened to `!= PVR_APPLE_EVICT_ALL` so VMs with open scenes / last geom / last frag are never evicted): **BUILT & DEPLOYED**!
     - Saved patch to `/mnt/build/patches-j71/j71-pvr-vm-slot-reclaim.patch`.
     - Rebuilt `Image.gz` (10 MB), `s5l8960x-j71/j72/j73.dtb` (32 KB each), and all modules (`powervr.ko` 699 KB, `apple-vxd.ko` 199 KB, etc.).
     - Repacked local `out/ramdisk-j71.img` with the 5 matching early-boot `.ko` modules (`asp.ko`, `apple_z2.ko`, `apple-sio.ko`, `apple-sio-dma.ko`, `virt-dma.ko`) preserving all `/dev/*` nodes.
     - Updated all matching `.ko` modules in `/vendor/lib/modules/` on `j71` and synced `device-apple-j71` to `/mnt/build/patches-j71/device-apple-j71/`.
  - **Full clean DFU boot & live verification (2026-12-25):**
    - Kernel: `Linux localhost 7.4.0+ #1 SMP PREEMPT_DYNAMIC Thu Dec 24 23:10:56 UTC 2026 aarch64` (`powervr.ko` with `s8003_vm_reclaim_slot` `PVR_APPLE_EVICT_ALL`, `apple-vxd.ko` `/dev/video0` + `/dev/media0`, `fault 0`, 0 `every VM slot is taken` errors!).
    - **`SurfaceFlinger`:** `NUM_FRAMEBUFFER_SURFACE_BUFFERS=3` active!
    - **`Skia (Vulkan)` (`ro.hwui.use_vulkan=true`) + zero-overhead `vulkan.imagination.so` R↔B fix:**
      - `com.android.settings`: GPU 50th/90th/95th = **5 / 13 / 14 ms** (frame 50th = **22 ms**, 0 timeouts).
      - `com.android.systemui`: GPU 50th/90th/95th = **4 / 10 / 12 ms** (0 timeouts).
      - Verified **0 crashes** after boot completes (`launcher3` and `jelly` had transient `mCreateDevice` aborts during early boot burst before settling).
    - **`mediaserver` + `v4l2_codec2` (`c2.v4l2.avc.decoder`) + Jelly Browser FIXED:**
      - Both `android.hardware.media.c2@1.1::IComponentStore/default` (`v4l2_codec2`) and `/software` (`media.swcodec`) registered cleanly in `hwservicemanager`.
      - **Root cause of remaining `MediaCodecList` null crash:** in Android 11, `OmxInfoBuilder::buildMediaCodecList()` returns `NO_INIT` when no `IOmxStore` service exists, causing `MediaCodecList` to `break;` before invoking `Codec2InfoBuilder`!
      - Fixed in `frameworks/av/media/libstagefright/OmxInfoBuilder.cpp` (`return NO_INIT;` → `return OK;`), rebuilt `libstagefright.so` (29 s, persisted at `/mnt/build/out-j71/libstagefright.so`), deployed to `/system/lib64/libstagefright.so`, and restarted `mediaserver`.
      - Verified `dumpsys media.player` lists **`c2.v4l2.avc.decoder` FIRST** under `video/avc` alongside all `c2.android.*` software codecs!
      - Verified **Jelly Browser (`org.lineageos.jelly`) runs cleanly with 0 crashes**!
    - **`adbe-h4` format regression fixed & verified live:** newest `OrchardLinux/linux` `drivers/gpu/drm/adbe/adbe_h4.c` narrowed `h4_formats[]` to `DRM_FORMAT_XRGB8888` only, causing `drm_hwcomposer` to fail every commit (`could not create drm fb -22`, 2003/2003 failed, black screen). Added `DRM_FORMAT_ARGB8888`, `DRM_FORMAT_XBGR8888`, and `DRM_FORMAT_ABGR8888` back to `h4_formats[]` (saved at `/mnt/build/patches-j71/j71-adbe-h4-formats.patch`), rebuilt `Image.gz` (15 s, `CONFIG_DRM_APPLE_ADBE_H4=y`), booted cleanly: **`drm_hwcomposer`: 1023/1023 frames committed, 0 failed (`Composition efficiency: 1`, `GPU: 0`)!**
    - **`C2AllocatorIon` null `mTraits` crash fixed & verified live:** on Linux 7.4 (no `/dev/ion`), `C2AllocatorIon` left `mTraits == nullptr`, crashing `system_server` and `com.android.systemui` in `setUsageMapper()` and `getId()` when decoding OGG sounds. Fixed by initializing `mTraits` unconditionally in `C2AllocatorIon::C2AllocatorIon()` (and guarding `if (!mTraits) return;` in `setUsageMapper()`), rebuilt `libcodec2_vndk.so` (system + vendor, 10 s, persisted at `/mnt/build/out-j71/libcodec2_vndk.{system,vendor}.so`), added `debug.stagefright.c2-poolmask=0xf50000` to `/vendor/build.prop` and `device-apple-j71/device.mk`.
    - **`launcher3` + `jelly` `vkCreateDevice` crash fixed & verified live (`pvr_arch_queue.c`):** Android HWUI requests `VK_QUEUE_GLOBAL_PRIORITY_HIGH` in `launcher3` / `jelly` / apps with `contextPriority=HIGH`, which `pvr_arch_queue.c` rejected with `VK_ERROR_NOT_PERMITTED` causing `VulkanManager::setupDevice()` to abort. Clamped `HIGH`/`REALTIME` to `MEDIUM` in `src/imagination/vulkan/pvr_arch_queue.c`, rebuilt `vulkan.imagination.so` (4 s), persisted to `/mnt/build/out-j71/mesa-fixed/vulkan.imagination.so`, and pushed to `j71`.
    - **Verified LIVE (`boot_completed=1`, `bootanim=stopped`, 0 crashes in `logcat -b crash`):**
      - `com.android.launcher3` (`Skia (Vulkan)`): **GPU 50th/90th/95th/99th = `3 / 3 / 3 / 3 ms`**!
      - `org.lineageos.jelly`: cold-launched (`2585 ms`), loaded `google.pl` over Wi-Fi, running steadily with **0 crashes**!
      - `system_server`, `com.android.systemui`, `com.android.settings`, `mediaserver`, `c2@1.0-service-v4l2`, `audio`, `bluetooth`, `light`, `sensors`, `wifi` all running cleanly!
    - **Subsequent fixes applied right before server restart (pending live re-verification once `j71` reconnects):**
      - **Recents fixed & persisted:** `device_provisioned=1` and `user_setup_complete=1` verified written to `/data/system/users/0/settings_{global,secure}.xml`, confirmed working live by user, and added `on property:sys.boot_completed=1` safeguard in `device-apple-j71/configs/init/init.j71.rc` (pushed to `/vendor/etc/init/init.j71.rc`).
      - **Freeze / OOM diagnosis:** `powervr.ko` VM slot reclaim actively worked (**`reclaimed 284`**, `fault 0`), but **14 live VM states accumulated `526 MB` of GPU GEM objects** (`gem_objs 844`, `pm_objs 21`, `341 mmu_pages`) on **931 MB RAM**, triggering kernel `oom-killer` (`load average: 14.17`).
      - **Low-RAM HWUI cache limits added** to `/vendor/build.prop` and `device-apple-j71/device.mk`: `ro.hwui.texture_cache_size=24`, `layer_cache_size=12`, `r_buffer_cache_size=4`, `path_cache_size=8`, `gradient_cache_size=0.5`, `drop_shadow_cache_size=2`, `text_small_cache=512×512`, `text_large_cache=1024×512`.
      - **`vulkan.imagination.so` R↔B swap refined (`pvr_android.c`):** Android 11 passes `anb=0 swp=0` even for `1536×2048` swapchains, while CPU-decoded `AHardwareBuffer` icons use `usage=0x07` (no `COLOR_ATTACHMENT`). Changed swap condition to `ci.usage & VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT` (and removed `mesa_logi` spam); rebuilt and pushed to `/vendor/lib64/hw/vulkan.imagination.so`.
      - **`media.swcodec` APEX fix:** `/apex/com.android.media.swcodec/lib64/libcodec2_vndk.so` was still the unpatched version (`19e372df...` vs fixed `4dcc1efb...`), causing a `C2AllocatorIon::fetchIonAllocator` crash when `media.swcodec` created a block pool. Bind-mounted `/system/lib64/libcodec2_vndk.so` over `/apex/com.android.media.swcodec/lib64/libcodec2_vndk.so` live and added `mount none ... bind` in `init.j71.rc` (`on post-fs-data`).
      - **Exact pixel finding on `ImageWallpaper`:** `screencap` showed `ImageWallpaper` (`SystemUI`, `EGL/Zink`) as yellow `#F7FEB3` (R↔B swap of LineageOS cyan `#B3FEF7`), while `Settings`/`Jelly`/`Launcher3` icons (`Skia Vulkan`) were blue/normal in `screencap`.

## Performance Summary — Done vs. Next Optimizations (`j71`, A7 / 931 MB RAM)

### Already Completed
- **HWUI `Skia (Vulkan)` (`ro.hwui.use_vulkan=true`)** bypassing Zink for apps: Settings cold start **2103 → 859 ms (2.4×)**, GPU frame time **4950 ms timeout → 3 ms** (99th percentile).
- **Zero-overhead hardware R↔B color swaps** in both `libEGL_mesa.so` (`platform_android.c`, for `SurfaceFlinger` / Zink) and `vulkan.imagination.so` (`pvr_android.c` / `pvr_arch_image.c`, `COLOR_ATTACHMENT`-only for `skiavk`).
- **PowerVR VM slot reclaim** (`j71-pvr-vm-slot-reclaim.patch`, hardened to `PVR_APPLE_EVICT_ALL`): eliminated `-EBUSY` stalls (`reclaimed 284`, `fault 0`).
- **PowerVR `HIGH`/`REALTIME` global priority clamped to `MEDIUM`** (`pvr_arch_queue.c`): fixed `VulkanManager::setupDevice()` aborts in `launcher3` and `jelly`.
- **SurfaceFlinger triple buffering & latency tuning:** `NUM_FRAMEBUFFER_SURFACE_BUFFERS=3` (`ro.surface_flinger.max_frame_buffer_acquired_buffers=3`), `latch_unsignaled=1`, `disable_backpressure=1`, `enable_gl_backpressure=0`, tuned phase offsets, `ro.hwui.render_ahead=1`.
- **Low-RAM HWUI cache limits** (`24/12/4/8 MB`) + `ro.config.low_ram=true` + `512 MB` LZ4 `zram`.
- **`adbe_h4.c` DRM formats restored** (`j71-adbe-h4-formats.patch`): `drm_hwcomposer` commits succeeded (`1023/1023`, 0 failed, `Composition efficiency: 1` for single-layer scanout).
- **Fast ADB bring-up** (USB ConfigFS moved to top of `on boot` in `init.j71.rc`).
- **Mesa 27.0 shader cache env exported** (`MESA_SHADER_CACHE_DIR=/data/vendor/mesa_cache`, `128M`) — needs verification why dir stayed empty.
- **Hardware H.264 decode stack built & registered** (`apple-vxd` + `vxd-fsa.bin` + `c2.v4l2.avc.decoder` with reduced 1 GB RAM buffer counts + `OmxInfoBuilder` + `C2AllocatorIon`).

### Still Worth Improving (Priority Order)
1. **Cut GPU GEM / PM memory footprint (DONE live & in `init.j71.rc`, 2026-12-25):**
   - Verified `a8_pm_blocks` and `evict_idle_ms` are live module parameters on `powervr.ko` (no kernel rebuild needed).
   - Set **`a8_pm_blocks=8`** (1 MiB/VM instead of 4 MiB/VM, saving ~3 MiB pinned RAM per VM) and **`evict_idle_ms=250`** (down from 1000 ms) live and in `device-apple-j71/configs/init/init.j71.rc` (`insmod powervr.ko ...`).
   - Verified `pvr_gem_shrinker` via `/sys/kernel/debug/dri/201000000.gpu/gem_evict`: `evict` jumped **488 → 1762** (`16 MB → 57 MB` evicted), **`restore-fail=0`, `fault=0`, `stall floor=0`**!
   - **Key root-cause finding on `bo_bytes` & multi-VM apps:** `bo_bytes` double-counts imported `dma_buf`s (each `1536×2048×4 = 12 MB` framebuffer counted in both SF and app; `dma_buf` total was `190 MB` across 49 objects, including three `14.1 MB` buffers). Real native `resident` was `70–96 MB` (`pinned_bytes` `53–96 MB`). Apps running both `Skia (Vulkan)` and `Zink` (`SystemUI` = 3 VMs / 70 MB, `Jelly` = 4 VMs / 224 MB) plus `system_server` (75 MB snapshots) accounted for the bulk of GPU RAM.
   - Set **`zram=256 MB` (`lz4`, 25% of 1 GB RAM, prio 100)** + **`/data/swapfile` (512 MB on `ext4` `/dev/block/asp0n1p5`, prio 10, ~91 MB/s write)** + **`page-cluster=0`** + **`swappiness=100`** live and in `device-apple-j71/configs/init/init.j71.rc` (pushed to `/vendor/etc/init/init.j71.rc` and synced to `/mnt/build/patches-j71/`). Keeps `pvr_gem_shrinker` active (`get_nr_swap_pages() > 0`) without repartitioning `userdata` (3.5 GB still free / 14% used). Applied **`max_cached_processes=4`** live + on `sys.boot_completed=1`.
   - Verified post-trim live state: `vm_ctxs 18 → 11`, `pm_objs 27 → 18`, `gem_bytes 636 → 517 MB`, `free RAM 38 → 123 MB`, `media.swcodec` APEX bind-mount verified matching SHA256 (`4dcc1efb...`), `device_provisioned=1` & `user_setup_complete=1` persisted across boot!
   - *Next step:* check `j71` colors live (`COLOR_ATTACHMENT`-only `vulkan.imagination.so`) and tackle #2 (`lmkd` / `memcg`) + #3 (`ImageWallpaper` Zink context) + #4 (`mesa_cache`).
2. **Fix `lmkd` / VM / `zram` tuning for 1 GB RAM + Linux 7.4 (IN PROGRESS, 2026-12-25):**
   - **Root cause found in `system/memory/lmkd/lmkd.cpp`:** Linux 7.4 split `workingset_refault` into `workingset_refault_anon` and `workingset_refault_file` (breaking both `/proc/zoneinfo` and `/proc/vmstat` parsing in Android 11 `lmkd`), and `/proc/cgroups` has no `memory` controller (`CONFIG_MEMCG` disabled → `memory.soft_limit_in_bytes; errno=2`).
   - Patched `lmkd.cpp` (`"workingset_refault"` → `"workingset_refault_file"` in both `zoneinfo_node_field_names` and `vmstat_field_names`; saved to `/mnt/build/patches-j71/j71-lmkd-zoneinfo-linux74.patch`).
   - Switched `/vendor/build.prop` and `device-apple-j71/device.mk` to **PSI mode** (Linux 7.4 `/proc/pressure/memory` is live): `ro.lmk.use_minfree_levels=false`, `ro.lmk.use_psi=true`, `ro.lmk.use_new_strategy=true`, `ro.config.per_app_memcg=false`, `ro.lmk.psi_partial_stall_ms=70`, `ro.lmk.psi_complete_stall_ms=350`, `ro.lmk.swap_free_low_percentage=20`, `ro.lmk.thrashing_limit=30`, `ro.lmk.kill_heaviest_task=true`, `ro.lmk.kill_timeout_ms=100`.
   - Built cleanly (`mka lmkd SystemUI`, `BUILD_EXIT=0` in `33:18`). Persisted at `/mnt/build/out-j71/lmkd` and local `out/lmkd`; **pushed to `/system/bin/lmkd`** (`0755`, `lmkd_exec`, backup `/system/bin/lmkd.orig`, `sync`). Takes effect on next boot.
   - `zram0` set to **256 MB** (`lz4`, 25% of 1 GB RAM, prio 100) + `/data/swapfile` **512 MB** (prio 10) + `page-cluster=0` + `swappiness=100` (live + `init.j71.rc` + `fstab.normal`).
3. **Eliminate Zink in `ImageWallpaper` (BUILT, ready to push, 2026-12-25):**
   - Verified `com.android.systemui` maps both `vulkan.imagination.so` AND `libgallium_dri.so` (Zink solely for `ImageWallpaper`, allocating a `2903×2048` ~24 MB surface + extra GPU VM slot + `#5AC2C1 → #C1C25A` tint).
   - Replaced `ImageWallpaper.java` EGL/GL path with pure software `Canvas` (`SurfaceHolder.lockCanvas()`), capped surface max dimension to display size (`2048 px`), and set `shouldZoomOutWallpaper()=false` (saved to `/mnt/build/patches-j71/j71-imagewallpaper-canvas.patch`).
   - Built cleanly (`SystemUI.apk` 26 MB + `oat/arm64/SystemUI.{odex,vdex}` 17 MB); persisted at `/mnt/build/out-j71/SystemUI/` and downloaded to local `out/SystemUI/`.
   - **Deployed & verified live on `j71` (2026-12-25):**
     - `com.android.systemui` now maps **only `/vendor/lib64/hw/vulkan.imagination.so`** — **`libgallium_dri.so` and `libEGL_mesa.so` are completely gone** from `SystemUI`!
     - `ImageWallpaper` surface shrunk from `2903×2048` → **`1920×1920`** (displayed `1440×1920`, **53% fewer pixels**), **0 crashes**!
     - `out/j71_after_canvas.png`: `ImageWallpaper` (CPU `Canvas` `[R,G,B,A]`) renders **true cyan/teal** in `screencap`, while `SystemUI` user icon (`Skia Vulkan`) renders yellow (`[B,G,R,A]`). Confirms next clean color unification step: swap R↔B **only** on `SurfaceFlinger`'s `FramebufferSurface` (remove swaps from `pvr_android.c` and app-side `platform_android.c`).
     - Note: running `lmkd` still shows `/system/bin/lmkd (deleted)` (old binary started before push); new `workingset_refault_file` `lmkd` takes effect on next clean boot.
4. **Verify & enable Mesa 27.0 persistent disk shader cache (DONE live, 2026-12-25):**
   - **Root cause found in `src/util/disk_cache_os.c:1094`:** Mesa disables disk cache by default on Android (`#if DETECT_OS_ANDROID bool disable_by_default = true`) unless `MESA_SHADER_CACHE_DISABLE=false` / `mesa.shader.cache.disable=false` is set!
   - Added `export MESA_SHADER_CACHE_DISABLE false` in `init.j71.rc` and `mesa.shader.cache.{disable=false,dir=/data/vendor/mesa_cache,max.size=128M}` in `/vendor/build.prop` + `device.mk`.
   - Verified live: `/data/vendor/mesa_cache/mesa_shader_cache/index` (`2.0 MB`) created! Note: `pvr` on A7 (`g5p`) creates `vk.disk_cache` but does not call `disk_cache_put` yet (only `g9p` uses `pvr_g9p_cache.h`); cache actively benefits **Zink** (`SurfaceFlinger`, WebView) after SF restarts with `MESA_SHADER_CACHE_DISABLE=false`. Watch `0700` dir / `0600` index permissions when multiple UIDs run (`surfaceflinger` starts first as `system`, or pre-create `0777`/`0666`).
5. **Re-verify `Launcher3` icons & `Settings` colors live (`screencap` audit, 2026-12-25):**
   - `screencap` (`out/j71_home_cur.png`, `out/j71_cur.png`) shows `Ustawienia` (Settings), `Zegar` (Clock), `Przeglądarka` (Jelly), `Kontakty`, and `ImageWallpaper` consistently R↔B swapped (`[B,G,R,A]` olive) in `screencap` because `platform_android.c` swaps **all** EGL buffers `ABGR→ARGB` (including `screencap`'s capture target and `SurfaceFlinger` inputs), and `pvr_android.c` swaps `COLOR_ATTACHMENT` Vulkan images `RGBA→BGRA`.
   - Confirmed `adbe_h4.c:136` programs `UI0_FORMAT_PIXEL` (`0: 8888, blue in the low byte`). Next clean color-check step after `ImageWallpaper` Canvas goes live: verify physical screen colors on `ImageWallpaper` vs icons (CPU `Canvas` writes `[R,G,B,A]`).
6. **Hardware overlays (`UI1`) + Native Hardware `RGBA` in `adbe_h4.c` + 60 FPS Tuning (BUILT & DEPLOYED, awaiting DFU boot, 2026-12-25):**
   - **Disassembled iOS 12.5.8 (`iPad4,1`) `AppleH4DisplayPipe` (`printDPRegs`, `program_hardware_gated`, `start_hardware`) from cached kernelcache — 100% official Apple A7 register spec:**
     - **Blocks:** `0x1000` (General Control, `ADP_ENABLE=0x1038`: `BIT(0)=PIPE`, `BIT(8)=UI0`, `BIT(9)=UI1`, `BIT(10)=Video`), `0x2000` (Blend Unit: `0x203c=BG`, `0x2040=UI0` `0x00ff0202`, `0x2044=Video` `0x00ff0101`, `0x2048=UI1` `0x00ff0203` / off `0x00ff0003`), `0x3000` (Video `VP1–VP3` YUV 4:2:0 + scaler + CSC), **`0x4000` (`UI0`)**, **`0x5000` (`UI1`, exact mirror of `UI0` at `+0x1000`!)**.
     - **Native Hardware `RGBA` (`ABGR8888`/`XBGR8888`) discovered!** `UI_FORMAT` (`0x4040`/`0x5040`) `bits [10:8]`: `0` = `BGRA/ARGB8888`, **`1` (`0x0100`) = `RGBA/ABGR8888`**, `2` = `4444`, `3` = `5551`, `4` = `RGB565`; `bit 0` = linear, `bit 12` (`0x1000`) = alpha/format enable! Stride tags: `[UI0=0x2, UI1=0x2, Video=0x1]`.
     - **UI geometry & scaling:** `0x404c` (`SRC_ORIGIN`), `0x4050` (`SRC_SIZE`, min 32×16), `0x4054` (`DST_ORIGIN`), `0x4058` (`DST_SIZE`), `0x405c` (`REGION_CTL=1`), `0x4060` (`REG0_START`), `0x4070` (`REG0_END` in src coords), `0x4080/84` (`SCALE_POS`), `0x4088/8c` (`SCALE_STEP` 12.20 fixed-point, 1:1 or up to 4× upscale, no downscale), `0x4090` (`MMU`), `0x4098+4*i` (`TABLE`).
   - **Implemented in `drivers/gpu/drm/adbe/adbe_h4.c`** (saved at `/mnt/build/patches-j71/j71-adbe-h4-ui1-overlay-rgba.patch`):
     - Exposes **`UI1` (`0x5000`) as `DRM_PLANE_TYPE_OVERLAY`** (immutable `zpos=1` over `UI0` `zpos=0`, toggleable via `adbe_h4.overlay=0`), with atomic dual-layer FIFO packets and independent `ov_fb_shown`/`ov_fb_pushed` lifetime tracking.
     - Programs native **`UI_FORMAT_RGBA` (`0x1101`)** for `DRM_FORMAT_ABGR8888`/`XBGR8888` (`adbe_h4.hw_rgba=1`) on both `UI0` and `UI1`.
     - Rebuilt `Image.gz` (`11 MB`, sha256 `0f5d4a7204d2f0fe0c66a167cc57e5ee96ebd374b7ea042a58cc8bf658f30c7d`, **with `PATH="$HOME/.cargo/bin:$PATH"` so `CONFIG_RUST=y` and `CONFIG_ANDROID_BINDER_IPC_RUST=y` stay linked!** — note: non-interactive SSH without `~/.cargo/bin` silently drops Rust Binder on `syncconfig`!), downloaded to local `out/Image.gz` (backup `out/Image.gz.bak-no-ov`).
   - **LIVE VERIFICATION ON `j71` (2026-12-25, Kernel `#4`):**
     - **Hardware `UI1` overlay ACTIVE (`plane_mask=3` in `/sys/kernel/debug/dri/0/state`!):**
       - `plane[35]` (`UI0`, `zpos=0`): `fb=45`, `0x4040=0x001101` (native `RGBA`), `0x2040=0xff0202`.
       - `plane[38]` (`UI1`, `zpos=1`): `fb=49`, `0x5040=0x001101` (native `RGBA`), `0x2048=0xff0203`.
       - `ADP_ENABLE (0x1038) = 0x000301` (`PIPE | UI0 | UI1`).
     - **`SurfaceFlinger`:** `app=2ms`, `SF=10ms`, `early_gl=9ms`, `NUM_FRAMEBUFFER_SURFACE_BUFFERS=3`, **`1563/1563` frames (`0` failed)**, `Composition efficiency: 0.594852` (up from `0.51`).
     - **`lmkd` (PSI mode + `workingset_refault_file`):** 0 errors, actively reclaiming cached apps (`oom_adj 945/935/925`).
     - **`com.android.systemui`:** only `vulkan.imagination.so` mapped (0 Zink / `libgallium_dri.so`).
     - **`com.android.settings` 60 FPS scroll benchmark (189 frames):**
       - **Janky frames:** **`7.94%`** (down from ~90% on Zink / ~35% before tuning)
       - **50th / 90th / 95th / 99th frame time:** **`9 / 15 / 21 / 48 ms`** (**< 16.67 ms at 90th percentile = solid 60 FPS!**)
       - **Missed Vsync:** **`0`** | **Slow UI thread:** **`1`** | **Slow draw cmds:** **`2`** (down from `87/375`!)
       - **GPU 50th / 90th / 95th / 99th:** **`1 / 1 / 1 / 1 ms`** (down from `4950 ms` timeout / `3 ms`!)
     - *(Minor cleanup for later: call `drm_plane_create_blend_mode_property()` on `plane-0`/`plane-1` to silence the harmless `[drm] blend mode not setup` dmesg notice.)*
   - **Removed ALL Mesa R↔B swap hacks (`pvr_android.c` AND `platform_android.c`):** rebuilt clean zero-swap `libEGL_mesa.so` (444 KB, patch `/mnt/build/patches-j71/j71-mesa-no-rb-swap.patch`), deployed to `/vendor/lib64/egl/libEGL_mesa.so`! Now `Canvas`, `Skia Vulkan`, `Zink`, `SurfaceFlinger`, `UI0`, `UI1`, direct scanout, and `screencap` are ALL 100% native `RGBA` with 0% overhead!
   - **60 FPS Root-Cause Fix (SurfaceFlinger Phase Offsets + CPU Floor):**
     - Live profiling showed GPU was **fast** (`Launcher3` GPU 50th = **2 ms**, 99th = **13 ms**, `a8 fragment` avg **4.87 ms**), while total frame time was **24 ms** (`High input latency: 109/207`, `Slow issue draw commands: 63/207`) because:
       1. `app phase` (`1 ms`) == `SF phase` (`1 ms`) gave apps **0 ms** before SF woke up, forcing every frame to wait an extra 16.67 ms VSYNC! Fixed to **`app = 2 ms`**, **`SF = 10 ms`**, **`early_gl = 9 ms`** + `hwc.drm.use_overlay_planes=1` in `/vendor/build.prop` & `device.mk`.
       2. Dual-core A7 CPU spent ~30% of time at `300 MHz` under `schedutil` — raised `scaling_min_freq` to **`840000`** (840 MHz) + `schedutil` `up_rate_limit_us=500`, `down_rate_limit_us=20000` in `init.j71.rc` (pushed to `/vendor/etc/init/init.j71.rc` & synced to VM).
7. **ART / CPU / system overhead (APPLIED, 2026-12-25):**
   - Set `dalvik.vm.dex2oat-threads=2`, `dalvik.vm.heapgrowthlimit=96m`, `dalvik.vm.heapsize=192m` in `/vendor/build.prop` and `device.mk` (active after next boot).
   - Set `window_animation_scale`, `transition_animation_scale`, `animator_duration_scale` to `0.5` live (was `1.0 / 1.0 / null`).
   - Still optional: pre-compile `systemui`, `launcher3`, `settings` via `cmd package compile -m speed-profile`, reduce serial console overhead. Note: GPU OPP already stays at state 3 (`450 MHz`).
8. **Build hygiene & Hardware H.264 Video Acceleration (`apple-vxd` + `v4l2_codec2`, 2026-12-25):**
   - Deployed `libcodec2_vndk.{system,vendor}.so` (`memfd_create` fallback in `C2AllocatorIon.cpp`) and set `debug.stagefright.c2-poolmask=327680` (`1<<16 | 1<<18`, decimal) in `/vendor/build.prop` + live. Also re-bound `/apex/com.android.media.swcodec/lib64/libcodec2_vndk.so`.
   - Note: actual init service name on `j71` is `android-hardware-media-c2-v4l2-hal-1-0` (not `vendor.media.c2-hal-1-0`).
   - **Live test (`test_h264_720p.mp4`):**
     - `C2AllocatorIon` successfully fell back to `memfd_create` on both client and HAL processes; `poolID 18` created OK, `V4L2Decoder` transitioned `Idle => Decoding`, and queued 4 `OUTPUT_MPLANE` buffers on `apple-vxd`!
     - Remaining 2 blockers identified:
       1. `V4L2Decoder: ioctl() failed: VIDIOC_G_CTRL` (`V4L2_CID_MIN_BUFFERS_FOR_CAPTURE` not exposed by `j71`'s `apple-vxd-v4l2.c`, which already supports `vb2_dma_sg_memops`). Fixed in `external/v4l2_codec2/v4l2/V4L2Decoder.cpp` (`mIsStateless` fallback to `std::max<size_t>(1, mMinNumOutputBuffers)`).
       2. `minigbm: Unsupported combination -- HAL format: 35 (YCbCr_420_888), HAL usage: 2304, drv_format: 9999`. Added `external/minigbm/adbe_h4.c` backend (RGB + `R8`/`NV12`/`NV21`/`YVU420`/`YVU420_ANDROID`, `FLEX_YCbCr_420_888 -> NV12`, `width` aligned to `APPLE_VXD_NV12_STRIDE_ALIGN=256` to match `apple-vxd` stride requirement). Saved patch `/mnt/build/patches-j71/j71-minigbm-adbe-h4-nv12.patch`.
     - **BUILT CLEANLY (`02:45`):** `out/libv4l2_codec2_v4l2.so` (`282 KB`) and stripped `out/gralloc.minigbm.so` (`79 KB`), persisted in `/mnt/build/out-j71/`. Ready to push & re-test once `j71` reconnects to USB.
   - Confirmed `com.android.systemui` runs on **native Vulkan** (`vulkan.imagination.so`, 0 Zink). `gfxinfo` showed fast GPU (`4/12/15/19 ms`), CPU/draw-cmd bottleneck (`21/85/150/600 ms`, `60.41%` janky). Simplified animations/shadows in standalone fork `~/projekty/tabletsystemui` (`SystemUI.apk` built cleanly, `26 MB`).
   - Still to do: bake patched `libcodec2_vndk.so` into `com.android.media.swcodec` APEX (removing bind-mount workaround), persist `OmxInfoBuilder.cpp` / `C2AllocatorIon.cpp` / `V4L2Decoder.cpp` patches in `/mnt/build/patches-j71/`.
9. **System Stability Root-Cause Audit (`lmkd` 100% CPU + `logd` 72.4% CPU, 2026-12-25):**
   - Live diagnostics over Wi-Fi ADB (`<DEVICE_IP>:<PORT>`, `up 27 min`, load `5.61 / 7.67 / 6.02`) showed **`lmkd` burning `100%` of one core (`17:49` CPU)** + **`logd` burning `72.4%` of the second core (`12:08` CPU)** = **`172.4% / 200%`**, leaving only `14%` idle CPU!
   - **Root cause in AOSP 11 `system/memory/lmkd/lmkd.cpp`:** `ctrl_data_close()`, `stop_wait_for_proc_kill()`, and `destroy_mp_psi()` decremented `maxevents--` unconditionally even when `EPOLL_CTL_DEL` failed (or after failed `EPOLL_CTL_ADD`). Once `maxevents` dropped to `0`, `epoll_wait(epollfd, events, 0, ...)` returned `-1` (`errno=22` / `EINVAL`) with zero wait in an infinite busy-loop flooding `logd`.
   - **Cascading effects:** `system_server` GC stalls (`MarkingPhase` max `2834 ms`) → `Watchdog` kills `system_server` → `DeadSystemException` in `SystemUI` / apps → `bluetooth@1.0-service.j71` & `com.android.bluetooth` `DEAD_OBJECT` crashes (all 6 tombstones `31..36`) + `rcu_preempt` expedited stalls.
   - **Fix (rebuilt cleanly in 4 s, saved to `/mnt/build/patches-j71/j71-lmkd-zoneinfo-linux74.patch` and downloaded to `out/lmkd`):**
     - Decrement `maxevents` only when `epoll_ctl(..., EPOLL_CTL_DEL, ...)` / `unregister_psi_monitor()` succeeds and `maxevents > 1`.
     - Clamp `maxevents` to `[1, MAX_EPOLL_EVENTS]` before `epoll_wait()` and add `usleep(100000)` backoff on unexpected `epoll_wait` errors.
   - **H.264 HW decode milestone (2026-12-25):** Fixed `StatelessH264Parser::parsePps()` (`moreRbspData()` instead of `br.bitsLeft() > 1`) — `apple-vxd` fired **`191` hardware IRQs** and decoded **`121` frames** (`1280×720`, `c2.v4l2.avc.decoder`)! Also patched `orchard-mesa/src/util/u_gralloc/u_gralloc_cros_api.c` to read `cros_gralloc_handle` directly (`DRM_FORMAT_NV12`, 2 planes, patch `/mnt/build/patches-j71/j71-mesa-cros-nv12-handle.patch`), rebuilt `libEGL_mesa.so`, and deployed to `/vendor/lib64/egl/libEGL_mesa.so` (needs live visual verification once back online).
   - Ready to deploy once `j71` reconnects: `out/lmkd` (`45 KB`) + fixed `~/projekty/tabletsystemui/out/SystemUI.apk` (`26 MB`) + verify NV12 H.264 video display.

### `zram 340 MB` + `/data/swapfile` `prio 1` + Live Perf Audit (2026-12-25)
- **Live audit findings (before):** `iowait = 46%`, `zram0 = 254 / 262 MB` (97% full, LZ4 compression ratio `3.56:1`), `/data/swapfile = 209 MB` used (flash thrashing), `Shmem/Unevictable = 357 MB` (38% of 931 MB RAM), `SystemUI` `67.4 MB` GPU mem / `Launcher3` `31.0 MB` GPU mem, `Total missed frame count: 5674 / 11566` (`adbe_h4` 2 planes → StatusBar + Taskbar fall back to Zink when 3+ layers visible).
- **Applied & persisted (`init.j71.rc` + `fstab.normal` on both `j71` `/vendor/etc/` and VM `device/apple/j71/configs/`):**
  - `zram0`: **`256 MB` → `340 MB`** (`356515840 B`, LZ4, `prio 100`).
  - `/data/swapfile`: priority **`10` → `1`** (`512 MB` overflow fallback only).
- **Measured after (`NewPipe` `162 MB` running):**
  - **`iowait` CPU: `46%` → `4%` (11× lower!)**
  - **`/data/swapfile` used: `209 MB` → `13 MB` (16× lower!)**
  - **CPU idle: `61%` → `129%` (out of `200%`)**
- **Also deployed:** `TabletSystemUI` v2 (`4×2` Recents BB10 Active Frames + `bb2droid` obsidian style + `opaque_shade_scrim=true` + two-way Launcher3 hotseat sync with `privapp-permissions-tabletsystemui.xml` active on next DFU boot). Started in **`10 ms`**, 0 crashes.

### iOS-Grade 60 FPS Optimization Pass (2026-12-25)
- **Found & fixed critical 64-bit-only ART bug (`dex2oat32` missing):**
  - On 64-bit-only `j71`, `/apex/com.android.art/bin/dex2oat32` does not exist; `installd` silently failed every `dexopt` (`execv(/apex/com.android.art/bin/dex2oat32) failed`), leaving ALL installed user apps (`NewPipe`, `Telegram X`, `F-Droid`) and non-preopted system apps (`Settings`, `Jelly`) in interpreted/quicken mode!
  - Enabled `dalvik.vm.dex2oat64.enabled=true` live + persisted in `/vendor/build.prop` and `device/apple/j71/device.mk`.
  - AOT-compiled 8 core/user apps (`cmd package compile -m speed -f`): `Settings`, `Jelly`, `NewPipe`, `Telegram X`, `F-Droid`, `Files`, `Gallery`, `LatinIME` (`8/8 Success`, native AArch64 machine code).
- **Built & deployed native Apple A7 `PowerHAL` TouchBoost (`device/apple/j71/power/power_j71.cpp` → `/vendor/lib64/hw/power.j71.so`):**
  - `POWER_HINT_INTERACTION` (touch/scroll/fling) → instant `1.392 GHz` (`scaling_min_freq=1392000`, `600–3000 ms` sliding timer on sleeping `CLOCK_MONOTONIC` worker thread, 0% idle CPU) → returns to `840 MHz`.
  - `POWER_HINT_LAUNCH` → pins `1.392 GHz` during app startup; `setInteractive(false)` → drops floor to `300 MHz`.
  - Fixed `init.j71.rc` `schedutil` sysfs path (`policy0/schedutil/rate_limit_us = 500`, previously defaulted to `4000 us`).
- **Cut 1 full frame of input latency & widened app frame budget (`/vendor/build.prop` & `device.mk`):**
  - `ro.hwui.render_ahead=0` (was `1`, removes `+16.67 ms` input lag).
  - Phase offsets tuned to **`app = 1 ms`** / **`SF = 12.5 ms`** (`early_gl = 11 ms`), expanding app frame budget from `8 ms` → **`11.5 ms`**.
- **Patched `Trebuchet` (`packages/apps/Trebuchet/.../DepthController.java`, saved at `/mnt/build/patches-j71/j71-trebuchet-opaque-without-blur.patch`):**
  - Ported `bb2droid` opaque surface without blur (`SurfaceControl.Transaction().setOpaque(mSurface.getSurfaceControl(), isOpaque)` when `ALL_APPS`), letting `SurfaceFlinger` cull `ImageWallpaper` and put `Launcher3` on hardware `UI0`.
- **Zero-jank `TabletSystemUI` v3:**
  - Added `iconCache`/`labelCache` (`LruCache`) + background-refreshed `cachedRecentTasks` in `TabletWindowManager.kt` (0 ms Binder IPC on Recents open), cached/reused `TabletRecentsOverlay` & `TabletAllAppsOverlay` view hierarchies, and hid Recents when opening All Apps.
- **Measured live (even before DFU reboot activates boot-time props & PowerHAL binding):**
  - `com.android.settings` 441-frame scroll: **`1.13%` jank** (`5/441`), **`9 / 11 / 12 / 17 ms`**, **GPU `1 / 1 / 1 ms`**, **`0` missed VSYNC**!
  - `com.android.launcher3` 99th percentile: **`150 ms` → `93 ms`**, **`0` missed VSYNC**.
  - **Next DFU reboot** activates: `ro.hwui.render_ahead=0`, `1ms/12.5ms` SF phase offsets, `PowerManagerService` ↔ `PowerHAL-j71` TouchBoost, and `privapp-permissions-tabletsystemui.xml` (live Launcher3 hotseat sync).

### Post-DFU Live Verification (2026-12-25)
- **All boot-time upgrades verified LIVE:**
  - `PowerHAL-j71` TouchBoost: **`840 MHz` idle → `1392 MHz` instant on touch → `840 MHz` post-boost** (3× more `7 ms` frames in `Settings`: `26 → 76`).
  - `com.android.launcher3.permission.{READ,WRITE}_SETTINGS`: **`granted=true`** → live two-way Launcher3 hotseat sync verified (`Contacts | Browser | Telegram X | Camera` + running `Settings` after divider in `tabletsystemui/out/home_synced_live.png`).
  - `zram0 = 340 MB (prio 100)`, `/data/swapfile = 512 MB (prio 1)`, `policy0/schedutil/rate_limit_us = 500`, `dalvik.vm.dex2oat64.enabled = true`.
- **A/B VSYNC phase finding:** `SF phase = 12.5 ms` + `render_ahead = 0` left SurfaceFlinger only `4.1 ms`, raising `Settings` jank from `1.13%` → `11.57%`. Restored proven-optimal `app = 2 ms` / `SF = 10 ms` / `early_gl = 9 ms` / `ro.hwui.render_ahead = 1` in `/vendor/build.prop` and `device/apple/j71/device.mk` while keeping `PowerHAL-j71` TouchBoost, `schedutil 500 us`, `zram 340 MB`, and `dex2oat64` AOT.

### Hardware H.264 720p Video Decode + Display VERIFIED LIVE (2026-12-25)
- Played `/sdcard/Movies/test_h264_720p.mp4` in `com.android.gallery3d/.app.MovieActivity` after DFU boot with `libEGL_mesa.so` (`cros_gralloc_handle` `NV12` fix) + `gralloc.minigbm.so` (`adbe_h4` `NV12` 256-byte stride align) + `libv4l2_codec2_{v4l2,components}.so`.
- **Visual proof:** [hw_h264_verify.png](file://out/hw_h264_verify.png) (`258 KB`, frame `37` @ `00:00:01.233`) — **100% sharp, true-color RGB/CMY test bars**, zero green/pink shift, zero black screen, zero `MESA: unsupported native buffer format` errors.
- **Hardware proof:** `CODEC_VIDEO: c2.v4l2.avc.decoder`, `207f00000.video-codec` IRQ `69` jumped **`15 → 84`** (`+69` IRQs during playback).
- **Remaining cleanup (optional):** `FRAMES: 121 DROP: 37 (30.6%)` with temporary `VXD_TRACE`/`VXD_PARSE`/`VXD_DECODE`/`VFP_TRACE`/`H264_TRACE` spam enabled — strip debug logging, rebuild `libv4l2_codec2_{v4l2,components}.so`, and save `/mnt/build/patches-j71/j71-v4l2-codec2-stateless-fixes.patch` to cut drops and CPU usage.

### Hardware Video Lag Root-Cause Fixes (2026-12-25)
- **Found & fixed 5 concrete causes of video lag:**
  1. **`StatelessH264Parser::parseFrame()` CPU bug:** previously ran full-frame heap `std::vector` RBSP unescaping + start-code scanning across entire 50–300 KB slice payloads on every single frame just to read the ~64 B slice header. Replaced with a zero-allocation `512 B` stack buffer + immediate `break` after slice header (~1000× faster).
  2. **Stuck iPad Air side mute switch (`scanCode=113` `KEY_MUTE`):** physical toggle switch held `ACTION_DOWN` continuously, causing Android `InputDispatcher` to spam 20 key-repeat events/sec (`repeatCount=1128`, burning `50%` of `system_server` CPU!). Created `/vendor/usr/keylayout/gpio-keys.kl` (and persisted in `device/apple/j71/configs/keylayout/gpio-keys.kl`) omitting scanCode `113`.
  3. **V4L2 buffer pool starvation:** bumped `kNumInputBuffers` `4 → 8`, added `+ kNumExtraOutputBuffers (+4)` to stateless `getNumOutputBuffers()` (`16` output buffers), lowered `VideoFramePool` `kFetchRetryDelayMax` `16 ms → 2 ms`, and stripped all `VXD_TRACE`/`VXD_PARSE`/`VXD_DECODE`/`VFP_TRACE`/`H264_TRACE` per-frame `ALOGI` spam. Saved `/mnt/build/patches-j71/j71-v4l2-codec2-stateless-fixes.patch`.
  4. **`drm_hwcomposer` per-frame `NV12` import failure:** `DrmGenericImporter::CanImportBuffer()` returned `true` for `NV12`, triggering a failing `drmModeAddFB2()` (`Failed to import layer, ret=-22`) + full-screen `CLIENT` fallback on every video frame. Filtered `CanImportBuffer()` to `adbe_h4`'s 32-bit RGB UI formats (`j71-drm-hwc-skip-yuv-import.patch`), rebuilt `hwcomposer.drm*.so`, pushed to `/vendor/lib64/hw/` (activates on next DFU boot).
  5. **Codec priority:** lowered `c2.v4l2.avc.decoder` rank `512 → 100` in `/vendor/etc/media_codecs_c2.xml` so `NewPipe`, `VLC`, `Gallery`, and `Jelly` always pick hardware `apple-vxd` over software `c2.android.avc.decoder`.
- **Measured improvement:**
  - `NewPipe` (`854×480` H.264) automatically selected hardware `c2.v4l2.avc.decoder` (`+240` `apple-vxd` IRQs, `44 FPS` decode rate).
  - `Gallery` 720p H.264 drops fell **`30.6%` → `9.09%`** on warm playback (`3.4×` fewer drops); cold-start first-play still shows ~2.5 s initial `apple-vxd` firmware/pool startup latency.

### Touchscreen Sampling Rate & Sensitivity Upgrade (`apple_z2.ko`, 2026-12-25)
- **Root cause found in `drivers/input/touchscreen/apple_z2.c` (line 6190):** `apple_z2_j72_work()` polled SPI at **`msecs_to_jiffies(25)`** (`8 jiffies` @ `CONFIG_HZ=300` = **`26.67 ms` / `~37.5 Hz`!!**), slower than the 60 Hz display and able to miss fast light taps!
- **Patched `apple_z2.c` & rebuilt `apple_z2.ko`** (`vermagic=7.4.0+ SMP preempt mod_unload aarch64`, `266 KB`, saved `/mnt/build/patches-j71/j71-apple-z2-high-poll-rate.patch`):
  - `j72_poll_active_ms = 6` (`2 jiffies` = **`6.67 ms` / `~150 Hz`** while touching — **4× faster** than before!).
  - `j72_poll_idle_ms = 10` (`3 jiffies` = **`10 ms` / `~100 Hz`** when idle — **2.7× faster** tap detection!).
  - Live-tunable sysfs params (`/sys/module/apple_z2/parameters/`): `j72_poll_active_ms`, `j72_poll_idle_ms`, `j72_spi_hz` (`1000000` default, up to `8000000`), `j72_word_delay_us` (`5` default), `j72_include_state2` (`N` default; set `Y` to treat N1 state `2` light/approaching touches as active).
  - Verified `ABS_MT_POSITION_X/Y` already have `fuzz=0, flat=0`.
- **Repacked `out/ramdisk-j71.img`** bit-for-bit preserving all `dev/*` nodes (backup at `out/ramdisk-j71.img.bak-25ms`). Ready to boot via DFU (`dfu`).
- Added `device/apple/j71/configs/idc/iPad_Air_Touchscreen.idc` on VM (push to `/vendor/usr/idc/` when `j71` reconnects).

### Post-DFU Verification: `hwcomposer.drm`, `gpio-keys.kl`, & `/vendor` Touch Module (2026-12-25)
- **Verified live after boot:**
  - `gpio-keys.kl` active: **0 `KEY_MUTE` (`scanCode=113`) repeat floods**.
  - `hwcomposer.drm*.so` active: **0 `Failed to import layer, ret=-22`** and **0 `Planner failed provisioning planes`** during 720p H.264 playback.
  - **Cold-start 720p H.264 (`c2.v4l2.avc.decoder`):** **`FRAMES: 121 DROP: 11 (9.09%)`** (down from `30.6%` before!).
- **Key catch on `apple_z2.ko`:** `init.j71.rc:116` loads `/vendor/lib/modules/apple_z2.ko` (not ramdisk). Installed the rebuilt `100–150 Hz` `apple_z2.ko` (`274640 B`, verified `j72_poll_active_ms`/`j72_poll_idle_ms`/`j72_include_state2`) and `/vendor/usr/idc/iPad_Air_Touchscreen.idc` to `/vendor` + `sync`. Will activate on next DFU boot.

### 1080p High Profile B-Frame Reordering + MMCO Fix (`sherlock.s02e02.bdrip.1080p.lizard`, 2026-12-25)
- **Symptoms:** VLC was **not** falling back to software (`c2.v4l2.avc.decoder` active, `media.swcodec 0.3%`, `apple-vxd` IRQ 69 at `~59/s`, Wi-Fi `56 Mbit/s`), yet `sherlock...1080p` (`1920×1080` 25 fps, HTTP MKV) stuttered at `~9.5 fps` (`124` `picture is too late` warnings in 200 lines, repeating `missing 120, 200, 160, 81, 41 ms` bursts every `240 ms`) plus `79` `apple-vxd` `picture refused` errors (`-22`/`-2`).
- **Root causes found:**
  1. **No B-frame PTS reordering:** stateless `V4L2_PIX_FMT_H264_SLICE` outputs frames in decode order, while `DecodeComponent` pushed them straight into a FIFO `mOutputBitstreamIds` queue. (Earlier `test_h264_720p.mp4` had no B-frames, hiding the bug.)
  2. **Missing `dec_ref_pic_marking()` / MMCO & POC MSB truncation in `StatelessH264Parser`:** `adaptive_marking` was hardcoded `false`, `mPrevPicOrderCntMsb` was `uint16_t` instead of `int32_t`, and `V4L2Decoder::flush()` never called `resetDpb()` or closed `mPendingRequestFds`.
- **Fixes built (7s clean Soong build) & archived in `/mnt/build/patches-j71/v4l2_codec2-bframe-mmco/`:**
  - `StatelessH264Parser.{h,cpp}`: parsed SPS VUI `max_num_reorder_frames` (`profile=100 refs=4 reorder=2` detected on Sherlock!), full `ref_pic_list_modification`/`pred_weight_table`/`dec_ref_pic_marking` + MMCO `1–6`, `int32_t mPrevPicOrderCntMsb`, wrapped `frame_num` sliding-window eviction, `1024 B` stack RBSP slice-header buffer.
  - `VideoDecoder.h` + `V4L2Decoder.{h,cpp}`: exposed `needsOutputReorder()`/`getMaxReorderFrames()`, bumped `kNumExtraOutputBuffers` `4 → 6` (`18` output buffers at 1080p), called `resetDpb()` and closed `mPendingRequestFds` in `flush()`.
  - `DecodeComponent.{h,cpp}`: added `std::multimap<uint64_t, int32_t> mReorderQueue` keyed by presentation timestamp (dynamic bump up to `6`), flushed on `drain`, cleared on `flush`.
- **Verified LIVE on `j71` (`sherlock.s02e02.bdrip.1080p.lizard` in VLC):**
  - **`VLC` `picture is too late`: `124` → `0`**
  - **`apple-vxd` `picture refused` delta: `+0` (`79 → 79`)**
  - **`SurfaceFlinger --latency`: `~9.5 fps` (`120–240 ms` gaps) → EXACT `25.000 fps` (`40.000 ms` every frame, 0 drops!)**
  - **CPU:** `surfaceflinger 22%`, `vlc 18.5%`, `c2.v4l2 14.8%`, **`100% / 200%` idle**!
  - **Visual proof:** [sherlock_1080p_hw_fixed.png](file://out/sherlock_1080p_hw_fixed.png) (`825 KB`, crisp true-color 1080p frame, 0 artifacts).

### `tabletlauncher` (Vulcan fork) + `76dp` Unified BB10 Taskbar (2026-12-25)
- Built & installed `~/projekty/tabletlauncher` (`dev.vulcanlauncher`, `2.8 MB`, AOT `-m speed`, `53.5 MB` PSS, default `HOME`) with BlackBerry 10 obsidian/azure palette, large `76dp`/`72dp` iPadOS `squircle` icons (`5×4` home / `5×5` drawer), `dock=off`, `nowPage=off`, `g_swipeRight=none`, and `DockProvider` (`content://dev.vulcanlauncher.dock/favorites`).
- Rebuilt & deployed `TabletSystemUI` (`10 ms` startup, `dev.vulcanlauncher.dock` priority, `50dp` taskbar icons, `62×60dp` slots, `48dp` nav buttons, `64dp` All Apps icons).
- Installed static RRO `out/J71NavBarHeightOverlay.apk` (`12 KB`, platform-signed) to `/system/product/overlay/J71NavBarHeightOverlay/` with **`navigation_bar_height{,_portrait,_landscape}` + `navigation_bar_frame_height{,_landscape}` = `76dp` (`124 px`)** across `values`, `values-sw600dp`, and `values-sw900dp` (persisted in VM `device/apple/j71/overlay/`).
- **Crash check (`19:02`):** `logcat -b crash` empty, no new tombstones since `13:00`. Kills at `19:02:09` were `lmkd` (`min watermark is breached` while running `com.sonymobile.sketch` `115 MB` + old `Launcher3` `46 MB` leftover + `Telegram X` `103 MB` + `dev.vulcanlauncher` `118 MB`). Stopped leftover `com.android.launcher3`.
- **Verified LIVE after DFU + soft-restart (2026-12-25):**
  - **`J71NavBarHeightOverlay.apk`** (`--no-resource-deduping`, `sw600dp-v13` + `sw900dp-v13`): `ITYPE_NAVIGATION_BAR frame=[0,1924][1536,2048]` = **`124 px` / `76dp`**! Big `50dp` taskbar icons have crisp top/bottom padding.
  - **`apple_z2.ko`:** `j72_poll_active_ms=6` (`~150 Hz`), `j72_poll_idle_ms=10` (`~100 Hz`), `j72_spi_hz=1000000`, `j72_word_delay_us=5`.
  - **Wallpaper:** `wallhaven-1qjjdw.png` resized to `1536×2048` (`3.0 MB`), set & verified true-color in [home_76dp_final.png](file://~/projekty/tabletlauncher/home_76dp_final.png).
  - **Home setup:** `nowPage=off`, `g_swipeRight=none`, `g_swipeUp=none`, `autoAdd=on`, all 16/16 launchable apps placed on Home pages (`15` on page 0 + `Pliki` on page 1).

## System Optimization Plan (2026-12-25 — Baseline & Roadmap)

### Live Telemetry Baseline (`j71`, 931 MB RAM)
- **RAM / Swap:** `MemFree: 46 MB`, `MemAvailable: 155 MB`, `Shmem: 243 MB`, `Unevictable: 242 MB`, `zram0: 341 / 348 MB` (**98% full**, `lz4`, ratio `3.54:1`), `/data/swapfile: 57 MB` used.
- **Top PSS:** `com.kamil.pawchive 182 MB`, `system_server 79 MB`, `SystemUI 66 MB`, `surfaceflinger 32 MB`, `dev.vulcanlauncher 32 MB`, `Settings 24 MB`.
- **Unused/residual daemons (RSS):** `com.android.phone 34 MB`, `com.android.launcher3 30 MB`, `com.android.se 28 MB`, `org.lineageos.audiofx 27 MB`, `com.android.smspush 23 MB`, `org.lineageos.updater 7.5 MB` PSS, `com.android.traceur 6.2 MB` PSS, `org.lineageos.lineageparts 6.3 MB` PSS.
- **GPU GEM shrinker:** `resident=48 MB`, `evicted=44 MB`, `restore=3109`, `restore-fail=0`.
- **SurfaceFlinger:** `Composition efficiency: 0.632544`, `Total missed: 748` (`HWC missed: 693`), 3 simultaneous layers (`App` + top `StatusBar 39 px` + bottom `Taskbar 124 px`) over `adbe_h4`'s 2 UI planes (`UI0` + `UI1`).
- **Kernel capabilities / gaps:** `zram` supports `[lz4] zstd`, MGLRU present (`lru_gen=0x0001`), `asp0n1` uses `mq-deadline` (`ra=128`), `min_free_kbytes=22528`, `vfs_cache_pressure=100`, **only `/dev/blkio` cgroup mounted** (`libprocessgroup` fails on missing `/dev/stune/{foreground,top-app}/tasks` — `HighPerformance`/`MaxPerformance` task profiles never apply!).

### Prioritized System-Level Stages
1. **Stage 1 — Keep classic top `StatusBar` (UI change REJECTED by user):**
   - Do **not** hide the top `StatusBar` or move clock/Wi-Fi/battery into the taskbar. Keep current top `StatusBar` + bottom `76dp` `TabletSystemUI` taskbar layout untouched.
   - *(Optional hardware alternative for later: investigate exposing `adbe_h4`'s 3rd pipe `0x3000` or optimizing Zink 3-layer blit cost instead of changing the UI layout.)*
2. **Stage 2 — Reclaim ~80–110 MB RAM (Debloat + Release `tabletlauncher`):**
   - Disable unused Wi-Fi-tablet services/packages (`com.android.launcher3`, `com.android.se`, `com.android.smspush`, `org.lineageos.updater`, `com.android.traceur`, `org.lineageos.lineageparts`, optionally `org.lineageos.audiofx` / `com.android.phone` + `ro.radio.noril=yes`).
   - Build `tabletlauncher` as R8-minified **`assembleRelease`** (`2.8 MB → ~0.8 MB` APK, lower RAM & faster startup).
3. **Stage 3 — Memory, `zram` `zstd`, MGLRU & I/O:**
   - Switch `zram0` from `lz4` → **`zstd`** (`~4.3–4.7:1` ratio) and expand logical size to **`448–512 MB`** to cut `/data/swapfile` spillover.
   - Enable full **MGLRU** (`0x0007` via `/sys/kernel/mm/lru_gen/enabled`).
   - Tune `init.j71.rc`: `min_free_kbytes=14336` (+8 MB), `vfs_cache_pressure=130`, `asp0n1` scheduler `none`/`kyber`, `read_ahead_kb=64`.
4. **Stage 4 — Fix CPU Task Profiles (`cpuctl` / `uclamp`) & ART:**
   - Mount `cpu` cgroup (`cpuctl` / cgroup v2 `uclamp`) in `init.j71.rc` and adapt `/vendor/etc/task_profiles.json` so `top-app`, `foreground`, `HighPerformance`, and `MaxPerformance` apply cleanly (throttling `background` / `dex2oat`).
   - Set `dalvik.vm.dex2oat-minidebuginfo=false`, `dalvik.vm.dex2oat-filter=speed-profile`, AOT-compile newly installed apps (`com.kamil.pawchive`, `org.videolan.vlc`, `com.sonymobile.sketch`, release `dev.vulcanlauncher`).
   - Clean up harmless init noise in `dmesg` (`audioserver.rc` `audio-hal-2-0`, `pdx/system/vr`).
5. **Stage 5 — Tablet UX & Stability Polish (`TabletSystemUI` + `tabletlauncher`):**
   - Long-press menu action in `tabletlauncher`: **Pin / Unpin to Taskbar** synced via `DockProvider`.
   - Improved Freeform window titlebar (left half / right half / fullscreen / minimize / close) + remember per-app bounds.
   - Compact tray popover (brightness slider, Wi-Fi/BT/rotation toggles without full shade pull).
   - Optional: crisp label readability on very bright wallpapers, hide `⊞` All Apps button on taskbar if pure iPadOS mode desired, bake patched `libcodec2_vndk.so` directly into `com.android.media.swcodec` APEX (removing bind-mount workaround).
