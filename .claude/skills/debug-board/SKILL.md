---
name: debug-board
description: Build a debug ZMK firmware, flash it to the nice_nano half of the skeletyl_v2_elitec split keyboard, and read live serial print traces to diagnose a hardware or firmware problem (a key, row, or column not registering, matrix noise, touchpad/input issues). Use this whenever the user wants to debug the physical keyboard, asks to "enable serial" / "check debug output" / "add print traces" / "flash firmware" / "test a row or key", or reports a key, row, or input device not working on the skeletyl_v2_elitec board. Also use it to bisect whether a firmware update (west update, upstream merge, app commit) caused a regression, since it covers reverting the board to known-good firmware afterward.
---

# Debug the skeletyl_v2_elitec board

Procedure for turning "a key/row doesn't work" into hard evidence from the
board itself, using ZMK's own `LOG_DBG` traces over a USB serial console.
Everything here was exercised live against real hardware — follow it in
order, and don't skip the dmesg check in step 2, it's the part that's easy
to get wrong.

Paths below assume the layout used by this project:
- `/home/roman/projects/zmk` — the west topdir (the ZMK app fork itself,
  `app/` is the manifest repo). Build from **here**, not from inside
  `zmk-config/`, even though `zmk-config/README.md` reads as if it were its
  own workspace.
- `/home/roman/projects/zmk/zmk-config` — a separate git repo holding the
  user's shield config (`config/boards/shields/skeletyl_v2_elitec/`).

If this skill is copied to another machine/project, adjust those two paths
and the shield name (`skeletyl_v2_elitec`) to match.

## 1. Build a debug firmware

The normal build has no console — you're flying blind. A debug build adds
a USB CDC serial console and turns on verbose ZMK logging so
`kscan_gpio_matrix.c`'s existing `LOG_DBG("Sending event at %i,%i state %s", ...)`
trace (and others) actually print.

First, check `skeletyl_v2_elitec_debug.conf` — these two lines need to be
**uncommented**, or the debug build looks identical to a normal one and
you'll get silence and wonder why:

```
CONFIG_ZMK_LOG_LEVEL_DBG=y
CONFIG_LOG_PROCESS_THREAD_STARTUP_DELAY_MS=4000
```

Then build (swap `_left`/`_right` for the half you're testing):

```sh
cd /home/roman/projects/zmk
source .venv/bin/activate
west build -p -s app -b nice_nano/nrf52840/zmk -- \
  -DSHIELD=skeletyl_v2_elitec_right \
  -DZMK_CONFIG=$(pwd)/zmk-config/config \
  -DEXTRA_DTC_OVERLAY_FILE=$(pwd)/zmk-config/config/boards/shields/skeletyl_v2_elitec/debug.overlay \
  -DOVERLAY_CONFIG=$(pwd)/zmk-config/config/boards/shields/skeletyl_v2_elitec/skeletyl_v2_elitec_debug.conf
```

`-p` forces a clean build dir. It's required whenever the board or shield
changes from the previous build — Zephyr's incremental cache doesn't
detect that on its own and fails with `Build directory build targets
board <old>, but board <new> was specified.` It costs a few extra minutes;
skipping it costs you a confusing failure instead.

Run this in the background (it takes a few minutes) and wait for
completion rather than polling the output file.

## 2. Flash it — and actually verify the flash

Use `scripts/flash.sh` rather than driving `udisksctl`/`cp`/`dmesg` by hand
each time — it's the exact same few steps every flash, so one script call
replaces several tool calls per iteration (and per half, when testing
both):

```sh
scripts/flash.sh build/zephyr/zmk.uf2 Skeletyl
```

Second argument is a substring of the expected `Product:` dmesg line
(`Skeletyl Left` / `Skeletyl Right` both match `Skeletyl`) — adjust it for
a different shield. Double-tap the half's reset button to drop it into
UF2 bootloader mode when it says to wait for `/dev/sdb`.

The script mounts `/dev/sdb`, copies the uf2, `sync`s, then checks
`dmesg` for what the board re-enumerates as once it reboots — that's the
only reliable success/failure signal, not the `cp` exit code. Exit codes:

- **0** — booted real firmware (`Product: Skeletyl ...`, `Manufacturer:
  ZMK Project`).
- **1** — bootloader fallback (`Product: nice!nano`, `idProduct=00b3`):
  firmware crashed or was invalid. Don't flash again yet — go find why
  (bad devicetree edit, wrong board/Zephyr combination — see step 5).
- **2** — timed out waiting for a device node; nothing was flashed.

`dmesg` will also show `Buffer I/O error` / `device offline error` /
`unable to read boot sector` lines right after the copy — ignore those,
they're the bootloader yanking itself away mid-write once it already has
the full image, before Linux finishes its own filesystem housekeeping.
They mean nothing on their own; `flash.sh` already looks past them to the
re-enumeration line.

## 3. Capture the trace

The serial device re-enumerates fresh after every flash/reboot — don't
assume it's still `/dev/ttyACM0` from before:

```sh
scripts/wait-for-device.sh /dev/ttyACM0
```

Then tell the human which keys to press and capture a real-time window —
say it **before** starting the capture, since you're racing a physical
action against a timeout, not replaying a log:

```sh
timeout 15 cat /dev/ttyACM0 > /tmp/trace.log
```

## 4. Read the trace

Grep for the matrix event line:

```sh
grep -n "Sending event" /tmp/trace.log
```

This comes from `kscan_gpio_matrix.c`'s debounced state-change log, under
the `zmk` log module. The `row,col` printed are **local, per-half matrix
indices** (0-indexed, before the shield's `matrix-transform`/`col-offset`
remaps them into the combined keymap) — translate using the shield's
`.dtsi`/`.overlay` `row-gpios`/`col-gpios` order, not the keymap layout
directly.

How to read the result:
- A key presses and produces no `Sending event` line at all, while **other
  keys on the same half do** produce clean on/off pairs in the same
  capture → the local kscan matrix itself never saw an edge on that
  row/col. That's hardware (wiring, diode, connector pin), not firmware —
  the scan loop treats every row/col identically, so a firmware bug would
  not usually single one out while leaving its neighbors clean.
- If *nothing* on the half produces any event, suspect the debug config
  itself first (the two `.conf` lines from step 1) before suspecting
  hardware.

## 5. Bisecting a firmware regression

Only if the question is "did a `west update` / upstream merge / app
commit change this" — a slower, separate procedure (checking out old app
commits, matching Zephyr revisions, restoring state afterward). See
[references/regression-bisect.md](references/regression-bisect.md).
