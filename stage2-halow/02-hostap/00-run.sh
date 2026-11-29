#!/bin/bash -e

install -m 644 files/S1G-support.patch "${ROOTFS_DIR}/tmp/S1G-support.patch"

on_chroot << 'EOF'
set -e

# 1. Divert stock Debian binaries before overwriting so apt upgrades never clobber them
for bin in /usr/sbin/hostapd /usr/sbin/hostapd_cli /usr/sbin/wpa_supplicant /usr/sbin/wpa_cli /usr/sbin/wpa_passphrase; do
    if [ -f "$bin" ] && ! dpkg-divert --list "$bin" | grep -q "$bin"; then
        dpkg-divert --add --rename --divert "${bin}.distrib" "$bin"
    fi
done

apt-mark hold hostapd wpasupplicant || true

# 2. Clone upstream hostap at the exact base commit and apply patchset
rm -rf /tmp/hostap-build
git clone https://git.w1.fi/hostap.git /tmp/hostap-build
cd /tmp/hostap-build
git checkout 9c6ac75f731c
git -c user.name="pi-gen" -c user.email="build@localhost" am /tmp/S1G-support.patch

# 3. Build and install hostapd
cd /tmp/hostap-build/hostapd
cp defconfig .config
cat << 'CFG' >> .config
CONFIG_DRIVER_NL80211=y
CONFIG_LIBNL32=y
CONFIG_IEEE80211N=y
CONFIG_IEEE80211AC=y
CONFIG_IEEE80211AX=y
CONFIG_IEEE80211AH=y
CONFIG_IEEE80211BE=y
CONFIG_ACS=y
CONFIG_SAE=y
CONFIG_OWE=y
CONFIG_SUITEB192=y
CONFIG_DPP=y
CONFIG_DPP2=y
CONFIG_WPS=y
CONFIG_CTRL_IFACE_DBUS_NEW=y
CONFIG_CTRL_IFACE_DBUS_INTRO=y
CFG
make -j"$(nproc)"
make install BINDIR=/usr/sbin

# 4. Build and install wpa_supplicant
cd /tmp/hostap-build/wpa_supplicant
cp defconfig .config
cat << 'CFG' >> .config
CONFIG_DRIVER_NL80211=y
CONFIG_LIBNL32=y
CONFIG_IEEE80211N=y
CONFIG_IEEE80211AC=y
CONFIG_IEEE80211AX=y
CONFIG_IEEE80211AH=y
CONFIG_IEEE80211BE=y
CONFIG_SAE=y
CONFIG_OWE=y
CONFIG_SUITEB192=y
CONFIG_DPP=y
CONFIG_DPP2=y
CONFIG_WPS=y
CONFIG_CTRL_IFACE_DBUS_NEW=y
CONFIG_CTRL_IFACE_DBUS_INTRO=y
CFG
make -j"$(nproc)"
make install BINDIR=/usr/sbin

# 5. Clean up
rm -rf /tmp/hostap-build /tmp/S1G-support.patch
systemctl unmask hostapd
systemctl disable hostapd
systemctl disable wpa_supplicant@halow0.service || true
systemctl enable systemd-networkd
EOF

#Install AP related items
install -d -m 755 "${ROOTFS_DIR}/etc/NetworkManager/conf.d"
install -m 644 files/99-unmanaged-halow.conf "${ROOTFS_DIR}/etc/NetworkManager/conf.d/99-unmanaged-halow.conf"

install -d -m 755 "${ROOTFS_DIR}/etc/hostapd"
install -m 600 files/hostapd.conf "${ROOTFS_DIR}/etc/hostapd/hostapd.conf"

install -d -m 755 "${ROOTFS_DIR}/etc/systemd/network"
install -m 644 files/10-halow0.link "${ROOTFS_DIR}/etc/systemd/network/10-halow0.link"

#Install STA related items
install -d -m 755 "${ROOTFS_DIR}/etc/systemd/network"
install -m 644 files/10-halow0.link "${ROOTFS_DIR}/etc/systemd/network/10-halow0.link"
install -m 644 files/20-halow0-client.network "${ROOTFS_DIR}/etc/systemd/network/20-halow0-client.network"

install -d -m 755 "${ROOTFS_DIR}/etc/wpa_supplicant"
install -m 600 files/wpa_supplicant-halow0.conf "${ROOTFS_DIR}/etc/wpa_supplicant/wpa_supplicant-halow0.conf"
