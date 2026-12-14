#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run from the Asteroid build directory with the scripts staged separately.
set -euo pipefail
export LC_ALL=C
src=$(cd -- "$(dirname -- "$0")" && pwd)
KDIR=$PWD/tmp/work-shared/sol/kernel-source
KOUT=$PWD/tmp/work-shared/sol/kernel-build-artifacts
work=$PWD/tmp/work/armv7vehf-neon-oe-linux-gnueabi
B=$work/linux-sol-modules/5.15.148/recipe-sysroot-native/usr/bin
smem="$work/sol-boot-images/1.0/vkb_ramdisk/lib/modules/smem.ko"
test "$(cat "$KOUT/include/config/kernel.release")" = 5.15.148
grep -q '^CONFIG_MODULE_UNLOAD=y$' "$KOUT/.config"
grep -q '^CONFIG_MODVERSIONS=y$' "$KOUT/.config"
grep -q '^0xeeffa750[[:space:]]qcom_smem_get[[:space:]]' "$KOUT/Module.symvers"
export PATH="$B:$PATH"
make -s -C "$KDIR" O="$KOUT" M="$src" ARCH=arm64 LLVM=1 LLVM_IAS=1 \
    CROSS_COMPILE=aarch64-linux-gnu- CC="$B/clang --target=aarch64-linux-gnu -fuse-ld=lld" \
    LD="$B/ld.lld" AR="$B/llvm-ar" NM="$B/llvm-nm" OBJCOPY="$B/llvm-objcopy" modules
cd "$src"
ko=sol_board_trial.ko
test "$(modinfo -F vermagic "$ko")" = "$(modinfo -F vermagic "$smem")"
test "$(modinfo -F depends "$ko")" = smem
"$B/llvm-strip" --strip-debug "$ko"
modinfo -F vermagic "$ko"
modprobe --show-modversions "./$ko" | sort
nm -u "$ko"
sha256sum "$ko"
test "$(modprobe --show-modversions "./$ko" | sort | awk '{print $1,$2}')" = "$(cat <<'VERSIONS'
0x34b57571 qcom_smem_alloc
0x35fbfdde module_layout
0x47ef81c6 of_find_node_opts_by_path
0x50f66ccb param_ops_int
0x665938fd param_ops_bool
0x9976c4ef of_property_read_variable_u32_array
0xac6ca272 of_device_is_available
0xae621790 of_find_compatible_node
0xeeffa750 qcom_smem_get
VERSIONS
)"
