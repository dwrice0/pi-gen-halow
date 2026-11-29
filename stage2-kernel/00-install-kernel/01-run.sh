#!/bin/bash -e

KERNEL_BRANCH="rpi-7.4.y"
KERNEL_SRC_DIR="${WORK_DIR}/linux-${KERNEL_BRANCH}"
BUILD_OUT_DIR="${WORK_DIR}/linux-build"

# 1. Clone or update Raspberry Pi's 7.4 kernel branch on the host
if [ ! -d "${KERNEL_SRC_DIR}/.git" ]; then
    git clone --depth=1 --branch "${KERNEL_BRANCH}" \
        https://github.com/raspberrypi/linux.git "${KERNEL_SRC_DIR}"
else
    git -C "${KERNEL_SRC_DIR}" fetch --depth=1 origin "${KERNEL_BRANCH}"
    git -C "${KERNEL_SRC_DIR}" checkout -B "${KERNEL_BRANCH}" "origin/${KERNEL_BRANCH}"
fi

rm -rf "${BUILD_OUT_DIR}"
mkdir -p "${BUILD_OUT_DIR}"

# 2. Configure for 64-bit Raspberry Pi (Pi 4 / CM4 / Pi 3 = bcm2711_defconfig; Pi 5 = bcm2712_defconfig)
DEFCONFIG="bcm2711_defconfig"
KERNEL_IMAGE_NAME="kernel8.img"

make -C "${KERNEL_SRC_DIR}" O="${BUILD_OUT_DIR}" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- "${DEFCONFIG}"

# 3. Enable Morse Micro MM81x vendor, core, USB, and SDIO drivers as modules
"${KERNEL_SRC_DIR}/scripts/config" --file "${BUILD_OUT_DIR}/.config" \
    --enable WLAN_VENDOR_MORSEMICRO \
    --module MM81X \
    --module MM81X_USB \
    --module MM81X_SDIO

make -C "${KERNEL_SRC_DIR}" O="${BUILD_OUT_DIR}" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig

# 4. Cross-compile kernel Image, modules, and Device Tree blobs
make -C "${KERNEL_SRC_DIR}" O="${BUILD_OUT_DIR}" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    -j"$(nproc)" Image modules dtbs

# 5. Install modules and boot files into ROOTFS_DIR
BOOT_FW_DIR="${ROOTFS_DIR}/boot/firmware"
mkdir -p "${BOOT_FW_DIR}/overlays" "${ROOTFS_DIR}/lib/modules"

make -C "${KERNEL_SRC_DIR}" O="${BUILD_OUT_DIR}" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    INSTALL_MOD_PATH="${ROOTFS_DIR}" modules_install

cp "${BUILD_OUT_DIR}/arch/arm64/boot/Image" "${BOOT_FW_DIR}/${KERNEL_IMAGE_NAME}"
cp "${BUILD_OUT_DIR}/arch/arm64/boot/dts/broadcom/"*.dtb "${BOOT_FW_DIR}/"
cp "${BUILD_OUT_DIR}/arch/arm64/boot/dts/overlays/"*.dtb* "${BOOT_FW_DIR}/overlays/"
cp "${KERNEL_SRC_DIR}/arch/arm64/boot/dts/overlays/README" "${BOOT_FW_DIR}/overlays/"

# 6. Disable auto_initramfs so bootloader boots the custom kernel directly
for cfg in "${BOOT_FW_DIR}/config.txt" "${ROOTFS_DIR}/boot/config.txt"; do
    if [ -f "$cfg" ]; then
        sed -i 's/^auto_initramfs=1/auto_initramfs=0/' "$cfg"
    fi
done

# 7. Regenerate module dependencies inside chroot
KERNEL_VER=$(make -s -C "${KERNEL_SRC_DIR}" O="${BUILD_OUT_DIR}" ARCH=arm64 kernelrelease)
on_chroot << EOF
depmod -a "${KERNEL_VER}"
EOF

