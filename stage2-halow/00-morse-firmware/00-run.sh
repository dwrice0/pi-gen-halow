#!/bin/bash -e

FW_REPO_DIR="${WORK_DIR}/linux-firmware"

if [ ! -d "${FW_REPO_DIR}/.git" ]; then
	git clone --depth 1 --filter=blob:none --sparse \
		https://gitlab.com/kernel-firmware/linux-firmware.git \
		"${FW_REPO_DIR}"
	git -C "${FW_REPO_DIR}" sparse-checkout set morsemicro WHENCE copy-firmware.sh
else
	git -C "${FW_REPO_DIR}" pull --ff-only
fi

TMP_FW_STAGE="${WORK_DIR}/morse-fw-stage"
TMP_FW_OUT="${WORK_DIR}/morse-fw-out"
rm -rf "${TMP_FW_STAGE}" "${TMP_FW_OUT}"
mkdir -p "${TMP_FW_STAGE}" "${TMP_FW_OUT}"

cp -a "${FW_REPO_DIR}/morsemicro" "${TMP_FW_STAGE}/"
cp "${FW_REPO_DIR}/copy-firmware.sh" "${TMP_FW_STAGE}/"
grep -E '^(File|Link):.*morsemicro/' "${FW_REPO_DIR}/WHENCE" > "${TMP_FW_STAGE}/WHENCE"

(
	cd "${TMP_FW_STAGE}"
	./copy-firmware.sh -v "${TMP_FW_OUT}"
)

install -d "${ROOTFS_DIR}/usr/lib/firmware"
cp -a "${TMP_FW_OUT}/." "${ROOTFS_DIR}/usr/lib/firmware/"

rm -rf "${TMP_FW_STAGE}" "${TMP_FW_OUT}"

