# LineageOS 18.1 (Android 11) for iPad Air 1st gen (`j71` / `j72` / `j73`)

## Overview
- Target: Apple iPad Air 1st gen (`s5l8960x` / Apple A7, 1 GB RAM, 2048×1536 @ 9.7", 4 KB pages).
- DTBs supported: `s5l8960x-j71.dtb` (Wi-Fi), `s5l8960x-j72.dtb` (Cellular), `s5l8960x-j73.dtb` (China Cellular).
- Kernel: latest `OrchardLinux/linux` (`orchard_apple4k_defconfig` + `device-apple-j71/configs/kernel/j71.config`).
- Builder VM: GCE `<BUILDER>` (`<PROJECT_ID>`, `<ZONE>`).
  - Keep `/mnt/build/lineage` untouched (it belongs to `lineage24-j97`).
  - Use `/mnt/scratch/lineage18` for LineageOS 18.1 sources and kernel builds; persist artifacts in `/mnt/build/out-j71` and staging copies in `/mnt/build/patches-j71`.

## Rules
- Update `notes.md` with build results, errors, fixes, and device status.
- Never commit build outputs or large binaries.
