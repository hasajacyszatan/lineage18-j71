#!/usr/bin/env bash
set -euo pipefail

# Sync LineageOS 18.1 (Android 11) into /mnt/scratch/lineage18
# Note: does NOT touch /mnt/build/lineage (lineage24-j97).

LINEAGE_DIR=/mnt/scratch/lineage18/src
mkdir -p "$LINEAGE_DIR"
cd "$LINEAGE_DIR"

if [ ! -d .repo ]; then
  repo init -u https://github.com/LineageOS/android.git -b lineage-18.1 --git-lfs --depth=1
fi

repo sync -c -j"$(nproc)" --force-sync --no-clone-bundle --no-tags

mkdir -p device/apple
rm -rf device/apple/j71
cp -a /mnt/build/patches-j71/device-apple-j71 device/apple/j71

echo "LineageOS 18.1 sync complete at $LINEAGE_DIR"
