#!/usr/bin/env bash
set -euo pipefail

# Build latest OrchardLinux/linux kernel + DTBs (j71, j72, j73) for LineageOS 18.1 (Android 11)
# Runs on the GCE builder VM without touching /mnt/build/lineage (lineage24-j97).

WORK_DIR=/mnt/scratch/lineage18
KERNEL_SRC="$WORK_DIR/kernel-orchard-j71"
OUT_DIR="$WORK_DIR/out-kernel-j71"
PERSIST_OUT=/mnt/build/out-j71
FRAG="/mnt/build/patches-j71/j71.config"
PATCH_DIR="$WORK_DIR/android_kernel_patches"

mkdir -p "$WORK_DIR" "$OUT_DIR" "$PERSIST_OUT" "$PATCH_DIR"

if [ ! -d "$KERNEL_SRC/.git" ]; then
  echo "[1/5] Cloning OrchardLinux/linux (shallow) into $KERNEL_SRC..."
  git clone --depth=1 https://github.com/OrchardLinux/linux.git "$KERNEL_SRC"
else
  echo "[1/5] Using existing kernel source at $KERNEL_SRC"
fi

cd "$KERNEL_SRC"
git reset --hard HEAD
git clean -fd

echo "[2/5] Downloading and applying Android kernel patches..."
BASE_URL="https://android.googlesource.com/kernel/common-patches/+/refs/heads/main-kernel/android-mainline"
for p in \
  "ANDROID-usb-gadget-configfs-Add-Uevent-to-notify-userspace.patch" \
  "ANDROID-mm-memfd-ashmem-shim-Introduce-shim-layer.patch" \
  "ANDROID-mm-shmem-Use-memfd-ashmem-shim-ioctl-handler.patch"; do
  curl -fsSL "${BASE_URL}/${p}?format=TEXT" | base64 -d > "$PATCH_DIR/$p"
  if git apply --check "$PATCH_DIR/$p" 2>/dev/null; then
    git apply "$PATCH_DIR/$p"
    echo "  applied $p"
  else
    echo "  WARN: $p did not apply cleanly, trying patch --fuzz=3..."
    patch -p1 --fuzz=3 < "$PATCH_DIR/$p" || echo "  WARN: skipped/partial $p"
  fi
done

# Drop ASHMEM_C dependency from MEMFD_ASHMEM_SHIM if present
python3 - <<'PY'
from pathlib import Path
p = Path("mm/Kconfig")
text = p.read_text()
if "MEMFD_ASHMEM_SHIM" in text:
    lines = text.splitlines(keepends=True)
    out = []
    in_block = False
    for line in lines:
        if "config MEMFD_ASHMEM_SHIM" in line:
            in_block = True
        elif in_block and line.startswith("config "):
            in_block = False
        if in_block and "depends on" in line and "ASHMEM_C" in line:
            line = line.replace("ASHMEM_C && ", "").replace("&& ASHMEM_C", "").replace("depends on ASHMEM_C\n", "")
        out.append(line)
    p.write_text("".join(out))
    print("  updated mm/Kconfig for MEMFD_ASHMEM_SHIM")
PY

echo "[3/5] Applying SELinux permissive hack..."
curl -fsSL "https://github.com/LineageOS/android_kernel_virt_virtio/commit/a723c1431987aec6e44f5ef20c9424a95727adf8.patch" -o "$PATCH_DIR/selinux_permissive.patch"
if git apply --check "$PATCH_DIR/selinux_permissive.patch" 2>/dev/null; then
  git apply "$PATCH_DIR/selinux_permissive.patch"
else
  patch -p1 --fuzz=3 < "$PATCH_DIR/selinux_permissive.patch" || echo "  WARN: selinux patch partial"
fi

echo "[4/5] Configuring kernel (orchard_apple4k_defconfig + j71.config)..."
export PATH="$HOME/.cargo/bin:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1

if [ ! -x "$HOME/.cargo/bin/bindgen" ]; then
  echo "  installing bindgen-cli (>=0.71.1) via cargo..."
  cargo install --locked bindgen-cli
fi
rustup component add rust-src || true

make O="$OUT_DIR" orchard_apple4k_defconfig
./scripts/kconfig/merge_config.sh -m -O "$OUT_DIR" "$OUT_DIR/.config" "$FRAG"
make O="$OUT_DIR" olddefconfig

if ! grep -q '^CONFIG_ANDROID_BINDER_IPC_RUST=y$' "$OUT_DIR/.config"; then
  echo "ERROR: CONFIG_ANDROID_BINDER_IPC_RUST=y missing from .config!"
  make O="$OUT_DIR" rustavailable || true
  exit 1
fi

echo "[5/5] Building Image.gz, modules, and s5l8960x-j71/j72/j73 DTBs..."
make -j"$(nproc)" O="$OUT_DIR" \
  Image.gz \
  modules \
  apple/s5l8960x-j71.dtb \
  apple/s5l8960x-j72.dtb \
  apple/s5l8960x-j73.dtb

cp -v "$OUT_DIR/arch/arm64/boot/Image.gz" "$PERSIST_OUT/Image.gz"
cp -v "$OUT_DIR/arch/arm64/boot/dts/apple/s5l8960x-j71.dtb" "$PERSIST_OUT/"
cp -v "$OUT_DIR/arch/arm64/boot/dts/apple/s5l8960x-j72.dtb" "$PERSIST_OUT/"
cp -v "$OUT_DIR/arch/arm64/boot/dts/apple/s5l8960x-j73.dtb" "$PERSIST_OUT/"
make O="$OUT_DIR" INSTALL_MOD_PATH="$PERSIST_OUT/modules" modules_install

echo "DONE! Kernel artifacts in $PERSIST_OUT:"
ls -lh "$PERSIST_OUT"
