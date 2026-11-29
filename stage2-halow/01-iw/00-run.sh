#!/bin/bash -e

IW_REPO_DIR="${WORK_DIR}/iw-src"
REQUIRED_COMMIT="952672f"

rm -rf "${IW_REPO_DIR}"
git clone https://git.sipsolutions.net/iw.git "${IW_REPO_DIR}"

if git -C "${IW_REPO_DIR}" show-ref --verify --quiet refs/remotes/origin/main; then
	git -C "${IW_REPO_DIR}" checkout -B main origin/main
else
	git -C "${IW_REPO_DIR}" checkout -B master origin/master
fi

if ! git -C "${IW_REPO_DIR}" merge-base --is-ancestor "${REQUIRED_COMMIT}" HEAD; then
	echo "ERROR: Commit ${REQUIRED_COMMIT} is not present in HEAD" >&2
	exit 1
fi

CHROOT_BUILD_DIR="/tmp/iw-build"
mkdir -p "${ROOTFS_DIR}${CHROOT_BUILD_DIR}"
trap 'umount -l "${ROOTFS_DIR}${CHROOT_BUILD_DIR}" 2>/dev/null || true; rmdir "${ROOTFS_DIR}${CHROOT_BUILD_DIR}" 2>/dev/null || true' EXIT
mount --bind "${IW_REPO_DIR}" "${ROOTFS_DIR}${CHROOT_BUILD_DIR}"

on_chroot << 'EOF'
set -e
cd /tmp/iw-build
make -j"$(nproc)"

# Tell dpkg to redirect the stock Debian /usr/sbin/iw to /usr/sbin/iw.distrib
if [ ! -e /usr/sbin/iw.distrib ]; then
    dpkg-divert --add --rename --divert /usr/sbin/iw.distrib /usr/sbin/iw
fi

make PREFIX=/usr install
EOF

