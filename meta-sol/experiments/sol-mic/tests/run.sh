#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
cd "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/linux/soc/qcom"
for hdr in err io module of soc/qcom/smem; do
    : >"$tmp/linux/$hdr.h"
done
cc -Wall -Wextra -Werror -std=gnu11 -I"$tmp" -I. tests/board.c -o "$tmp/check"
"$tmp/check"
echo 'Board record simulation passed'
for file in guard/*.sh; do sh -n "$file"; done
bash -n build.sh
python3 -B -m unittest discover -s tests
