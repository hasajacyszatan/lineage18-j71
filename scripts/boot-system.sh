#!/usr/bin/env bash
# Boot LineageOS 18.1 (Android 11) on iPad Air 1st gen (j71/j72/j73)
# via orchard's ibss route (tethered boot with latest OrchardLinux 7.4 + Rust Binder).
#
# Usage:
#   ./scripts/boot-system.sh                # defaults to j71 (Wi-Fi)
#   MODEL=j72 ./scripts/boot-system.sh      # Cellular (iPad4,2)
#   MODEL=j73 ./scripts/boot-system.sh      # China Cellular (iPad4,3)
#   USB_LOCATION=1-4 ./scripts/boot-system.sh
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/out}"
ORCHARD="${ORCHARD:-$HOME/.local/bin/orchard}"
ADB="${ADB:-adb}"
MODEL="${MODEL:-j71}"
USB_LOCATION="${USB_LOCATION:-}"
ASSET_DIR="${ASSET_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/j71-boot-assets}"
LOG="${LOG:-$ASSET_DIR/boot-system-$(date +%Y%m%d-%H%M%S).log}"

KERNEL_FILE="${KERNEL_OVERRIDE:-$OUT_DIR/Image.gz}"
RAMDISK_FILE="${RAMDISK_OVERRIDE:-$OUT_DIR/ramdisk-j71.img}"
DTB_FILE="${DTB_OVERRIDE:-$OUT_DIR/s5l8960x-${MODEL}.dtb}"

# Boot arguments for LineageOS 18.1 on OrchardLinux 7.4.0+ with Rust Binder.
BOOTARGS="androidboot.init_fatal_reboot_target=recovery binder.devices=binder,hwbinder,vndbinder binder.impl=rust firmware_class.path=/vendor/firmware/ log_buf_len=4M loop.max_part=7 printk.devkmsg=on rw androidboot.boot_devices=any androidboot.fstab_suffix=normal androidboot.hardware=j71 androidboot.serialno=j71 androidboot.verifiedbootstate=orange androidboot.selinux=permissive androidboot.mount_firmware=false audit=0 panic=-1 console=tty0"

for tool in "$ORCHARD" "$ADB"; do
    if [[ ! -x "$tool" ]] && ! command -v "$tool" >/dev/null 2>&1; then
        echo "Tool not available: $tool" >&2
        exit 1
    fi
done
if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 is required to verify the DTB header" >&2
    exit 1
fi
if ! command -v sudo >/dev/null 2>&1; then
    echo "sudo is required for USB access" >&2
    exit 1
fi

for f in "$KERNEL_FILE" "$RAMDISK_FILE" "$DTB_FILE"; do
    if [[ ! -s "$f" ]]; then
        echo "Boot asset missing or empty: $f" >&2
        exit 1
    fi
done

mkdir -p "$ASSET_DIR"

# Verify DTB header and compatible string matches apple,j71 / apple,j72 / apple,j73.
python3 - "$DTB_FILE" <<'PY'
import struct, sys

df = sys.argv[1]
dtb = open(df, "rb").read()
magic, total, off_struct, off_strings, _, _, _, _, _, size_struct = struct.unpack(">10I", dtb[:40])
if magic != 0xd00dfeed or total > len(dtb):
    raise SystemExit(f"Invalid DTB header in {df}")
block = dtb[off_struct:off_struct + size_struct]
strings = dtb[off_strings:]
def string_at(off):
    end = strings.find(b"\0", off)
    return strings[off:end].decode("utf-8", "replace")
compat = None
i = 0
while i + 8 <= len(block):
    tag = struct.unpack(">I", block[i:i + 4])[0]
    i += 4
    if tag == 1:
        end = block.find(b"\0", i)
        if end < 0:
            break
        i = (end + 1 + 3) & ~3
    elif tag == 2:
        pass
    elif tag == 3:
        length, name_off = struct.unpack(">II", block[i:i + 8])
        i += 8
        value = block[i:i + length]
        i = (i + length + 3) & ~3
        if string_at(name_off) == "compatible":
            compat = value.split(b"\0")[0].decode("utf-8", "replace")
            break
    elif tag == 9:
        break
    else:
        break
if compat not in ("apple,j71", "apple,j72", "apple,j73"):
    raise SystemExit(f"DTB {df} is for {compat!r}, expected apple,j71/j72/j73")
print(f"Verified DTB: {df} ({compat})")
PY

device_mode_and_loc() {
    if [[ -n "$USB_LOCATION" ]]; then
        sudo -n "$ORCHARD" devices 2>/dev/null |
            awk -v loc="$USB_LOCATION" '$4 == loc {print $2, $4; exit}'
    else
        sudo -n "$ORCHARD" devices 2>/dev/null |
            awk '$2 == "dfu" || $2 == "recovery" {print $2, $4; exit}'
    fi
}

read -r mode loc <<< "$(device_mode_and_loc || true)"
if [[ -z "${mode:-}" ]]; then
    echo "No iPad Air in DFU/Recovery found${USB_LOCATION:+ at $USB_LOCATION}." >&2
    echo "Connect the iPad Air and enter DFU: hold Home+Power ~10 s," >&2
    echo "release Power and keep holding Home ~10 s." >&2
    deadline=$((SECONDS + 180))
    while [[ -z "${mode:-}" && $SECONDS -lt $deadline ]]; do
        sleep 2
        read -r mode loc <<< "$(device_mode_and_loc || true)"
    done
fi

if [[ "${mode:-}" == "recovery" ]]; then
    echo "Device at $loc is in recovery; asking orchard to enter DFU..."
    sudo -n "$ORCHARD" --location "$loc" dfu enter --wait 180
    read -r mode loc <<< "$(device_mode_and_loc || true)"
fi

if [[ "${mode:-}" != "dfu" ]]; then
    echo "Expected DFU mode, got '${mode:-none}'." >&2
    exit 1
fi

echo "Model:   $MODEL"
echo "USB loc: $loc"
echo "Kernel:  $KERNEL_FILE"
echo "Ramdisk: $RAMDISK_FILE"
echo "DTB:     $DTB_FILE"
echo "Log:     $LOG"

set +e
sudo -n "$ORCHARD" --location "$loc" run --ibss \
    --kernel "$KERNEL_FILE" \
    --dtb "$DTB_FILE" \
    --initramfs "$RAMDISK_FILE" \
    --bootargs "$BOOTARGS" \
    --timeout 180 2>&1 | tee "$LOG"
orchard_rc=${PIPESTATUS[0]}
set -e

if [[ $orchard_rc -ne 0 ]]; then
    echo "orchard run exited $orchard_rc; checking ADB before declaring failure."
fi

echo "Waiting for ADB (device:j71)..."
adb_ready=0
for _ in $(seq 1 60); do
    if "$ADB" devices -l 2>/dev/null | grep -qE 'device:j71|	device '; then
        adb_ready=1
        break
    fi
    sleep 2
done
if [[ $adb_ready -ne 1 ]]; then
    echo "ADB device did not appear; boot failed. See $LOG" >&2
    exit 1
fi

echo "Waiting for sys.boot_completed..."
boot_completed=0
for _ in $(seq 1 60); do
    value="$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
    if [[ "$value" == "1" ]]; then
        boot_completed=1
        break
    fi
    sleep 2
done
if [[ $boot_completed -ne 1 ]]; then
    echo "ADB is up but sys.boot_completed never became 1. See $LOG" >&2
    exit 1
fi

"$ADB" devices -l
echo "iPad Air ($MODEL) boot completed!"
