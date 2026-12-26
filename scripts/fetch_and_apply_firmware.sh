#!/usr/bin/env bash
# Fetch Apple A7 (S5L8960X) peripheral firmware via Orchard and optionally apply
# it to a ramdisk, a vendor.img image, or a live booted iPad Air over ADB.
#
# Apple proprietary firmware blobs are NEVER stored in git. This script extracts
# them locally on your machine using `orchard fw build --type peripheral`.
#
# Usage:
#   ./scripts/fetch_and_apply_firmware.sh
#   MODEL=j72 ./scripts/fetch_and_apply_firmware.sh
#   ./scripts/fetch_and_apply_firmware.sh --apply-ramdisk out/ramdisk-j71.img
#   ./scripts/fetch_and_apply_firmware.sh --apply-vendor-img out/vendor.img
#   ./scripts/fetch_and_apply_firmware.sh --apply-adb
#
# Options:
#   --out DIR               Target firmware directory (default: ./firmware-j71)
#   --apply-ramdisk FILE    Inject firmware into an existing ramdisk (creates .bak)
#   --apply-vendor-img IMG  Loop-mount IMG and copy firmware into /firmware (creates .bak)
#   --apply-adb             Push firmware to /vendor/firmware/ on a live device via adb
#   --no-regdb              Skip copying/downloading wireless regulatory.db
#   --skip-fetch            Reuse existing files in --out (skip orchard fw build)
#   -h, --help              Show this help
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ORCHARD="${ORCHARD:-}"
ADB="${ADB:-adb}"
MODEL="${MODEL:-j71}"
FW_DIR="$ROOT_DIR/firmware-j71"
APPLY_RAMDISK=""
APPLY_VENDOR_IMG=""
APPLY_ADB=0
WITH_REGDB=1
SKIP_FETCH=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --out)
            FW_DIR="$2"; shift 2 ;;
        --apply-ramdisk)
            APPLY_RAMDISK="$2"; shift 2 ;;
        --apply-vendor-img)
            APPLY_VENDOR_IMG="$2"; shift 2 ;;
        --apply-adb)
            APPLY_ADB=1; shift ;;
        --no-regdb)
            WITH_REGDB=0; shift ;;
        --skip-fetch)
            SKIP_FETCH=1; shift ;;
        -h|--help)
            sed -n '2,22p' "${BASH_SOURCE[0]}"
            exit 0 ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1 ;;
    esac
done

case "$MODEL" in
    j71|j72|j73) ;;
    *)
        echo "ERROR: MODEL must be j71, j72, or j73 (got '$MODEL')." >&2
        exit 1 ;;
esac

if [[ -z "$ORCHARD" ]]; then
    if command -v orchard >/dev/null 2>&1; then
        ORCHARD="$(command -v orchard)"
    elif [[ -x "$HOME/.local/bin/orchard" ]]; then
        ORCHARD="$HOME/.local/bin/orchard"
    fi
fi

# Required & optional files used on S5L8960X (iPad Air 1st gen)
APPLE_FILES=(
    j72-fwstart.z2fw
    s5l8960x-smartio.bin
    gfx-s5l8960x.bin
    gfx-s5l8960x-border.bin
    s5l8960x-oscar.bin
    isp-s5l8960x.bin
)
REQUIRED_APPLE=(
    j72-fwstart.z2fw
    s5l8960x-smartio.bin
)

STAGE_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

mkdir -p "$FW_DIR/apple" "$FW_DIR/brcm"

if [[ "$SKIP_FETCH" -eq 0 ]]; then
    if [[ -z "$ORCHARD" || ! -x "$ORCHARD" ]]; then
        echo "ERROR: 'orchard' not found. Install it or set ORCHARD=/path/to/orchard." >&2
        exit 1
    fi

    echo "[1/4] Fetching peripheral firmware for '$MODEL' via orchard..."
    echo "      (Note: optional isp-s8000-set-* warnings on >1 GiB dyld cache are non-fatal for A7.)"
    set +e
    "$ORCHARD" fw build --type peripheral --skip-unsupported --out "$STAGE_DIR" "$MODEL"
    orchard_rc=$?
    set -e
    if [[ $orchard_rc -ne 0 ]]; then
        echo "WARN: orchard exited with code $orchard_rc; verifying extracted A7 files..."
    fi

    copied=0
    for f in "${APPLE_FILES[@]}"; do
        src="$(find "$STAGE_DIR" -type f -name "$f" -print -quit)"
        if [[ -n "$src" ]]; then
            cp -f "$src" "$FW_DIR/apple/$f"
            copied=$((copied + 1))
        fi
    done
    # Copy Broadcom Wi-Fi & Bluetooth firmware
    while IFS= read -r -d '' src; do
        cp -f "$src" "$FW_DIR/brcm/$(basename "$src")"
        copied=$((copied + 1))
    done < <(find "$STAGE_DIR" -type f -path '*/brcm/*' -print0)

    echo "      Copied $copied firmware file(s) into $FW_DIR."
else
    echo "[1/4] Skipping fetch; using existing files in $FW_DIR."
fi

if [[ "$WITH_REGDB" -eq 1 ]]; then
    echo "[2/4] Checking wireless regulatory.db..."
    for f in regulatory.db regulatory.db.p7s; do
        if [[ -f "$FW_DIR/$f" ]]; then
            continue
        elif [[ -f "/lib/firmware/$f" ]]; then
            cp -f "/lib/firmware/$f" "$FW_DIR/$f"
            echo "      Copied /lib/firmware/$f"
        elif command -v curl >/dev/null 2>&1; then
            echo "      Downloading $f from kernel.org wireless-regdb..."
            curl -fsSL "https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git/plain/$f" \
                -o "$FW_DIR/$f" || echo "      WARN: could not download $f"
        else
            echo "      WARN: missing $f (install wireless-regdb or curl)"
        fi
    done
else
    echo "[2/4] Skipping regulatory.db (--no-regdb)."
fi

echo "[3/4] Verifying extracted firmware files in $FW_DIR..."
missing_req=0
for f in "${REQUIRED_APPLE[@]}"; do
    if [[ ! -s "$FW_DIR/apple/$f" ]]; then
        echo "ERROR: Required firmware missing: $FW_DIR/apple/$f" >&2
        missing_req=1
    fi
done
if [[ "$missing_req" -ne 0 ]]; then
    echo "Aborting because required early-boot A7 firmware is missing." >&2
    exit 1
fi

(
    cd "$FW_DIR"
    find . -type f | sort | xargs sha256sum
)

copy_fw_tree() {
    local dst="$1"
    local use_sudo="${2:-0}"
    local cmd=()
    if [[ "$use_sudo" -eq 1 ]]; then
        cmd=(sudo)
    fi
    "${cmd[@]}" mkdir -p "$dst/apple" "$dst/brcm"
    "${cmd[@]}" cp -af "$FW_DIR/apple/." "$dst/apple/"
    if [[ -d "$FW_DIR/brcm" ]] && compgen -G "$FW_DIR/brcm/*" >/dev/null; then
        "${cmd[@]}" cp -af "$FW_DIR/brcm/." "$dst/brcm/"
    fi
    for f in regulatory.db regulatory.db.p7s; do
        if [[ -f "$FW_DIR/$f" ]]; then
            "${cmd[@]}" cp -f "$FW_DIR/$f" "$dst/$f"
        fi
    done
}

echo "[4/4] Applying firmware..."
applied=0

if [[ -n "$APPLY_RAMDISK" ]]; then
    if [[ ! -f "$APPLY_RAMDISK" ]]; then
        echo "ERROR: Ramdisk not found: $APPLY_RAMDISK" >&2
        exit 1
    fi
    cp -f "$APPLY_RAMDISK" "${APPLY_RAMDISK}.bak"
    echo "      Backup saved to ${APPLY_RAMDISK}.bak"
    RD_WORK="$(mktemp -d)"
    # Use sudo so /dev/{console,kmsg,null,urandom} nodes inside the ramdisk are preserved.
    sudo bash -c "set -euo pipefail; cd '$RD_WORK' && gzip -dc '$APPLY_RAMDISK' | cpio -idmu --quiet"
    copy_fw_tree "$RD_WORK/lib/firmware" 1
    copy_fw_tree "$RD_WORK/vendor/firmware" 1
    sudo bash -c "set -euo pipefail; cd '$RD_WORK' && find . | cpio -o -H newc --quiet | gzip -9 > '$APPLY_RAMDISK'"
    sudo chown "$(id -u):$(id -g)" "$APPLY_RAMDISK"
    sudo rm -rf "$RD_WORK"
    echo "      Updated ramdisk: $APPLY_RAMDISK"
    applied=1
fi

if [[ -n "$APPLY_VENDOR_IMG" ]]; then
    if [[ ! -f "$APPLY_VENDOR_IMG" ]]; then
        echo "ERROR: vendor.img not found: $APPLY_VENDOR_IMG" >&2
        exit 1
    fi
    cp -f "$APPLY_VENDOR_IMG" "${APPLY_VENDOR_IMG}.bak"
    echo "      Backup saved to ${APPLY_VENDOR_IMG}.bak"
    MNT_DIR="$(mktemp -d)"
    sudo mount -o loop,rw "$APPLY_VENDOR_IMG" "$MNT_DIR"
    copy_fw_tree "$MNT_DIR/firmware" 1
    sudo sync
    sudo umount "$MNT_DIR"
    rmdir "$MNT_DIR"
    echo "      Updated vendor image: $APPLY_VENDOR_IMG"
    applied=1
fi

if [[ "$APPLY_ADB" -eq 1 ]]; then
    if ! command -v "$ADB" >/dev/null 2>&1; then
        echo "ERROR: adb not found." >&2
        exit 1
    fi
    "$ADB" root
    "$ADB" remount
    "$ADB" shell "mkdir -p /vendor/firmware/apple /vendor/firmware/brcm"
    "$ADB" push "$FW_DIR/apple/." /vendor/firmware/apple/
    if [[ -d "$FW_DIR/brcm" ]] && compgen -G "$FW_DIR/brcm/*" >/dev/null; then
        "$ADB" push "$FW_DIR/brcm/." /vendor/firmware/brcm/
    fi
    for f in regulatory.db regulatory.db.p7s; do
        if [[ -f "$FW_DIR/$f" ]]; then
            "$ADB" push "$FW_DIR/$f" "/vendor/firmware/$f"
        fi
    done
    "$ADB" shell "sync"
    echo "      Pushed firmware to /vendor/firmware/ on live device."
    applied=1
fi

if [[ "$applied" -eq 0 ]]; then
    echo "      Firmware extracted to $FW_DIR."
    echo "      Next: re-run with --apply-ramdisk, --apply-vendor-img, or --apply-adb."
fi

echo "Done."
