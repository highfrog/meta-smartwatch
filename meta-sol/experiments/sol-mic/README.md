# Pixel Watch 3 microphone bring-up

**Experimental, 45 mm Wi-Fi sol only.** On one watch, publishing the
board record before starting the audio DSP restored microphone levels.
Two four-second local checks registered sound and the wearer saw the
meter move. The microphone control returned to off afterward. The
persistent boot guard is installed on the test watch. Its first complete
boot and automatic rearm are still pending.

This directory is outside the default BitBake recipes. Checking out the
branch leaves the image and boot sequence unchanged. It contains kernel
and service source for review. Running a custom module can crash the
watch. Removing the module cannot reverse a shared memory allocation.

## Why board information matters

The factory configuration uses Google's
[modemsmem driver](https://android.googlesource.com/kernel/msm-modules/modem/+/be39a35f8a3486c4493a5ade3b231bbf95fd73ff/modemsmem/modemsmem.c#181)
to publish a [76-byte record](https://android.googlesource.com/kernel/msm-modules/modem/+/be39a35f8a3486c4493a5ade3b231bbf95fd73ff/modemsmem/modemsmem.h#13)
in Qualcomm shared memory item 134. This supplies board identity even on
the Wi-Fi model. The cellular processor stays unbound.

The test port exposed the seven board properties under `/chosen/plat`.
The corresponding platform device had no driver. On the original running
system, item 134 had the right length and a platform value different from
the expected 2 at offset 8. Firmware analysis indicates that the sensor
task checks this word before initializing its audio path. The actual
internal task state was not traced.

On a separate boot the lookup returned ENOENT **before** the audio DSP
started. The publisher allocated a blank item, wrote version 1 and the
seven device tree fields, then verified them and unloaded. The normal
ADSP service started afterward. The previous input failure (-131) did
not recur in the available logs during the two meter checks.

The test used platform 2, product 11, kernel 5.15.148 and AW2A.241105.012.
Nine early codec command errors persisted and PulseAudio restarted once
during startup. Capture quality, transcription, echo, LTE models and
other firmware versions remain unverified.

## Offline tests and build

From this directory, run `sh tests/run.sh` with a host C compiler and
Python 3. It simulates the module against fake records and exercises
startup and rearm with fake services. It never inserts a module.

For a matching prepared sol build with the kernel, module toolchain and
boot image work directories still present, use a separate source copy.
Run these commands from the AsteroidOS build directory, setting SRC to
the absolute path to this experiment.

```sh
work=$(mktemp -d)
cp "$SRC/Makefile" "$SRC/sol_board_trial.c" "$SRC/build.sh" "$work/"
bash "$work/build.sh"
```

The build compares module vermagic against the boot image's smem.ko and
checks symbol versions. These checks alone cannot establish hardware
compatibility. No binary, firmware or installer is included.

## Startup contract

The [publisher](sol_board_trial.c) is intended for a supervised early
boot. Never insert it manually while the DSP is running. It relies on
the [pre-start hook](guard/start.sh.in) to enforce ordering and verify
the build. The hook is specific to the tested slot B layout. Keep the
existing modem unbind service enabled and cellular startup disabled.

* Only ENOENT permits allocation. An allocation race, an unexpected
  length or any nonzero word prevents writes. The module writes the
  platform field last and leaves factory and radio flags untouched.
* Result 6 means the record already matched. Results 8 and 9 mean
  verified publication to existing blank and newly allocated blank
  storage respectively. Any other result blocks rearming.
* The guard consumes its boot token before insertion. The optional
  pre-start step lets ADSP startup continue on a normal refusal.
  [Health checks](guard/health.sh) run separately after the processor and
  Android container start. The first snapshot is taken after 90 seconds,
  then compared with a second 15 seconds later. An early crash can leave
  the publisher disabled on the next boot. Later crashes remain possible.

The template keeps build-specific hashes local. For offline review,
`python3 guard/render.py SMEM_BUILD_ID reviewed.sha256 > start.sh` expects
the matching smem.ko GNU build ID and one lowercase SHA-256 digest, two
spaces and the exact target per line in [target order](guard/targets).
Use independently verified build artifacts. Each new binary needs review.

The reference layout uses a root-owned mode 0700 directory
`/etc/sol-board` with start.sh, health.sh, remove.sh, sol_board_trial.ko
and a sha256sum manifest covering those four files and both systemd files.
The service belongs under `/etc/systemd/system` and the drop-in under
`sol-adsp-boot.service.d` there. The guard requires an explicit armed
file containing the previous boot ID. No file is armed by this branch.
An occupied record, changed build or failed health check calls for
investigation before rearming. The [status](guard/status.sh) and
[removal](guard/remove.sh) scripts assume that exact managed layout.

Developed with OpenAI Codex. The module and boot logic use GPL-2.0-only.
