# pi-gen-halow

This pi-gen build is specifically targeted at enabling Morse Micro mm81x driver
on boot.  Currently only builds for Raspberry Pi 4, but can easily be extended to
Raspberry Pi 5.

## Getting started 

This adds 2 new stages to the default pi-gen setup.  These are

 * `stage2-kernel`

   Configures, compiles and install the lastest [`rpi-7.4.y`](https://github.com/raspberrypi/linux/tree/rpi-7.4.y) branch

 * `stage2-halow`

   Made up of the following substages:

     * `00-morse-firmware` copies and install the required firmware files for the
       mm81x driver from the master linux-firmware repo.

     * `01-iw` installs iw from the latest main commit so S1G features are
       included.

     * `02-hostap` patches hostap with S1G features to work with mm81x from
       patchset [here](https://patchwork.ozlabs.org/project/hostap/cover/20261009033206.132095-1-lachlan.hodges@morsemicro.com/) starting with hostap commit `9c6ac75f731c`. This stage also installs a
       sample hostapd.conf in /etc/hostapd and unmasks (but disables) the
       hostapd service.  Separately it sets a rule to name the first mm81x
       adapter to halow0 and makes it independent of NetworkManager.


## Config

Copy `config-halow` to `config` for a default minimal image. As currently
configured, `build.sh` will source the file `config` in the current working
directory and build stage0 through stage2-halow which yields a minimal
Raspberry Pi OS with mm81x enabled, ssh enabled and halow-user / password as
the initial user.

## Usage

On first boot, neither AP nor STA mode is enabled by default.  However, there
are sample hostapd.conf and wpa_supplicant.conf files that can be customized
located at:

```
/etc/hostapd/hostapd.conf
/etc/wpa_supplicant/wpa_supplicant-halow0.conf
```
Once edited, enable AP or STA mode using the following:

 * AP Mode

   ```
   sudo systemctl stop wpa_supplicant@halow0
   sudo systemctl start hostapd
   ```

 * STA Mode

   ```
   sudo systemctl stop hostapd
   sudo systemctl start wpa_supplicant@halow0
   ```
