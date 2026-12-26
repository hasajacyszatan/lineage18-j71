#!/usr/bin/env bash
set -euo pipefail

# Repack LineageOS 18.1 ramdisk.img with Apple A7 (S5L8960X) early-boot modules
# and firmware from /mnt/build/patches-j71/firmware (if present).
#
# Usage (on GCE builder VM):
#   /mnt/build/patches-j71/scripts/pack_ramdisk_j71.sh

BASE_RAMDISK="${BASE_RAMDISK:-/mnt/scratch/lineage18/src/out/target/product/j71/ramdisk.img}"
MOD_ROOT="${MOD_ROOT:-/mnt/build/out-j71/modules}"
FW_ROOT="${FW_ROOT:-/mnt/build/patches-j71/firmware}"
OUT_RAMDISK="${OUT_RAMDISK:-/mnt/build/out-j71/ramdisk-j71.img}"

if [ ! -f "$BASE_RAMDISK" ]; then
  echo "ERROR: Base ramdisk not found: $BASE_RAMDISK" >&2
  echo "Run: mka ramdisk in /mnt/scratch/lineage18/src first." >&2
  exit 1
fi

KVER="$(ls -1 "$MOD_ROOT/lib/modules" | head -n1)"
if [ -z "$KVER" ]; then
  echo "ERROR: No kernel modules found under $MOD_ROOT/lib/modules" >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "[1/4] Extracting base ramdisk ($BASE_RAMDISK)..."
cd "$WORK"
gzip -dc "$BASE_RAMDISK" | cpio -idmu --quiet

echo "[2/4] Injecting early-boot A7 kernel modules ($KVER)..."
mkdir -p "$WORK/lib/modules"
for mod in asp.ko apple_z2.ko apple-sio.ko apple-sio-dma.ko; do
  src="$(find "$MOD_ROOT/lib/modules/$KVER" -name "$mod" -print -quit)"
  if [ -n "$src" ]; then
    cp -v "$src" "$WORK/lib/modules/$mod"
  else
    echo "  WARN: module $mod not found under $MOD_ROOT/lib/modules/$KVER"
  fi
done
# Also create modules.load in load order
cat > "$WORK/lib/modules/modules.load" <<'EOF'
asp.ko
apple-sio-dma.ko
apple-sio.ko
apple_z2.ko
EOF

echo "[3/4] Injecting early-boot Apple A7 firmware (if provided in $FW_ROOT)..."
mkdir -p "$WORK/lib/firmware/apple" "$WORK/vendor/firmware/apple"
fw_count=0
for fw in j72-fwstart.z2fw s5l8960x-smartio.bin gfx-s5l8960x.bin isp-s5l8960x.bin; do
  if [ -f "$FW_ROOT/apple/$fw" ]; then
    cp -v "$FW_ROOT/apple/$fw" "$WORK/lib/firmware/apple/$fw"
    cp -f "$FW_ROOT/apple/$fw" "$WORK/vendor/firmware/apple/$fw"
    fw_count=$((fw_count + 1))
  elif [ -f "$FW_ROOT/$fw" ]; then
    cp -v "$FW_ROOT/$fw" "$WORK/lib/firmware/apple/$fw"
    cp -f "$FW_ROOT/$fw" "$WORK/vendor/firmware/apple/$fw"
    fw_count=$((fw_count + 1))
  else
    echo "  MISSING firmware (supply from iPad Air iOS 12 / orchard): apple/$fw"
  fi
done
# Also copy any brcm firmware if present
if [ -d "$FW_ROOT/brcm" ]; then
  mkdir -p "$WORK/lib/firmware/brcm" "$WORK/vendor/firmware/brcm"
  cp -av "$FW_ROOT/brcm/." "$WORK/lib/firmware/brcm/"
  cp -a "$FW_ROOT/brcm/." "$WORK/vendor/firmware/brcm/"
  fw_count=$((fw_count + 1))
fi
echo "  Injected $fw_count firmware item(s)."

echo "[4/4] Repacking ramdisk -> $OUT_RAMDISK..."
find . | cpio -o -H newc --quiet | gzip -9 > "$OUT_RAMDISK"
ls -lh "$OUT_RAMDISK"
sha256sum "$OUT_RAMDISK"
