#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Only remove this installation. This does not revert volatile SMEM or reboot.
set -eu
[ "$#" = 1 ] && [ "$1" = --remove-sol-board ] || exit 2
[ "$(id -u)" = 0 ] && grep -qi 'Google Sol' /proc/device-tree/model || exit 3
d=/etc/sol-board
drop=/etc/systemd/system/sol-adsp-boot.service.d
unit=/etc/systemd/system/sol-board-health.service
[ ! -L "$d" ] && [ "$(stat -c %u:%a "$d")" = 0:700 ] || exit 4
[ ! -L "$drop" ] && [ ! -e /sys/module/sol_board_trial ] || exit 5
cd "$d"
sha256sum -c manifest >/dev/null
if systemctl is-active --quiet sol-board-health.service; then systemctl stop sol-board-health.service; fi
rm -f armed spent /run/sol-board-published
sync
rm "$drop/85-sol-board.conf" "$unit"
rmdir "$drop" 2>/dev/null || :
systemctl daemon-reload
rm start.sh health.sh sol_board_trial.ko manifest remove.sh
cd /
rmdir "$d"
sync
echo sol-board-removed
