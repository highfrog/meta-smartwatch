#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Called in a separate service. Never start or restart any dependency.
set -eu
export LC_ALL=C
umask 077
healthy() {
    for unit in sol-adsp-boot sol-unbind-modem-remoteproc sol-lxc-android; do
        systemctl is-active --quiet "$unit.service" || return 1
    done
    grep -qx running /sys/class/remoteproc/remoteproc0/state || return 1
    [ ! -L /sys/bus/platform/devices/6080000.remoteproc-mss/driver ] || return 1
    [ ! -e /sys/module/sol_board_trial ] || return 1
    su -s /bin/sh ceres -c '
        export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
        for unit in pulseaudio.service asteroid-launcher.service; do
            systemctl --user is-active --quiet "$unit" || exit 1
            systemctl --user show "$unit" -p ActiveEnterTimestampMonotonic -p NRestarts || exit 1
        done' || return 1
}
case "${1:-}" in
    --status) healthy; exit ;;
    "") ;;
    *) exit 2 ;;
esac
d=/etc/sol-board
[ "$(id -u)" = 0 ] && [ ! -L "$d" ] && [ "$(stat -c %u:%a "$d")" = 0:700 ] || exit 3
cd "$d"
current=$(cat /proc/sys/kernel/random/boot_id)
valid() {
    [ -n "$current" ] && [ -f spent ] && [ ! -L spent ] &&
        [ ! -e armed ] && [ ! -L armed ] &&
        [ ! -L /run/sol-board-published ] &&
        [ "$(cat /run/sol-board-published)" = "$current" ] &&
        [ "$(cat spent)" != "$current" ]
}
valid || exit 4
sleep 90
before=$(healthy) || exit 5
sleep 15
after=$(healthy) || exit 6
[ -n "$before" ] && [ "$before" = "$after" ] && valid || exit 7
sha256sum -c manifest >/dev/null
printf '%s\n' "$current" > spent
mv spent armed
sync
echo sol-board=rearmed
