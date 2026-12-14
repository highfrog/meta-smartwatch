#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# No audio request, service start, or module insertion.
set -eu
[ "${1:-}" = --device ] || exit 2
grep -qx ID=asteroid /etc/os-release
grep -qi 'Google Sol' /proc/device-tree/model
cd /etc/sol-board
sha256sum -c manifest
[ ! -e /sys/module/sol_board_trial ] && echo helper-unloaded
if [ -f armed ] && [ ! -e spent ]; then
    echo guard-armed
    if [ "$(cat armed)" = "$(cat /proc/sys/kernel/random/boot_id)" ]; then echo armed-this-boot; fi
elif [ -f spent ] && [ ! -e armed ]; then
    echo guard-waiting-or-disabled
else
    echo check-guard-files
fi
[ ! -e /run/sol-board-published ] && echo no-current-ticket
systemctl show sol-adsp-boot.service -p DropInPaths -p ActiveState
systemctl show sol-board-health.service -p LoadState -p ActiveState
sh health.sh --status
awk '{print "uptime-s=" int($1)}' /proc/uptime
echo status-complete
