#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
export LC_ALL=C
[ "$(id -u)" = 0 ]
grep -qx ID=asteroid /etc/os-release
grep -qi 'Google Sol' /proc/device-tree/model
grep -q '^/dev/mmcblk0p81 / ext4 ' /proc/mounts
grep -q '_b' /proc/bootconfig
[ "$(stat -c %u:%a /etc/systemd/system)" = 0:755 ]
[ "$(systemctl is-enabled sol-modem-boot.service || :)" = disabled ]
[ "$(systemctl is-active sol-modem-boot.service || :)" = inactive ]
[ "$(systemctl show sol-adsp-boot.service -p DropInPaths)" = DropInPaths= ]
[ "$(systemctl show sol-board-health.service -p LoadState)" = LoadState=not-found ]
[ "$(cat /sys/class/power_supply/battery/capacity)" -ge 50 ]
grep -qxE 'Charging|Full' /sys/class/power_supply/battery/status
for p in /etc/sol-board /etc/sol-board-trial /etc/systemd/system/sol-adsp-boot.service.d \
    /etc/systemd/system/sol-board-health.service /run/sol-board-published /sys/module/sol_board_trial; do
    [ ! -e "$p" ] && [ ! -L "$p" ] || exit 3
done
echo paths-ok
