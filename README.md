# zmk-config

ZMK firmware config for a Skeletyl v2 split keyboard on nice_nano boards. The right half carries a Cirque Pinnacle touchpad (SPI, absolute mode) with custom gestures: right-edge vertical scroll, upper-right double-tap for a right click, tap detection, and inertial cursor movement after a fast swipe.

This repo pulls the firmware itself from [rmskkn/zmk](https://github.com/rmskkn/zmk) (a fork of [zmkfirmware/zmk](https://github.com/zmkfirmware/zmk)) via `config/west.yml`, plus two extra modules for the gestures and the touchpad driver.

## Set up the toolchain

Install the Zephyr SDK. Version 0.17.0 is required, and later versions do not currently work: 0.17.1 broke the build with a picolibc change, and 0.17.2 through 0.17.4 fail the same way, with `zephyr/lib/libc/picolibc/locks.c` erroring on a conflicting type for `__lock___libc_recursive_mutex`. Our Zephyr tree (`v4.1.0+zmk-fixes`) has its libc glue written against 0.17.0's picolibc ABI specifically. The SDK also renumbered past 0.17.x to 1.0.0/1.0.1, with a different, modular installer; that line is untested here too. Stick with 0.17.0 until the Zephyr fork catches up.

Run `./install.sh` to download, extract, and set it up.

West needs `ZEPHYR_TOOLCHAIN_VARIANT` and `ZEPHYR_SDK_INSTALL_DIR` set every time you build. `install.sh` writes both to `~/.zephyrrc` and sources it from `~/.bashrc` (adding the `source` line only if it isn't already there), so open a new shell after running it.

Without `~/.zephyrrc` sourced, CMake fails at `FindZephyr-sdk.cmake` with `Unknown arguments specified` instead of a clear "toolchain not found" error.

On Arch Linux, the SDK ships its own `dtc` binary, which is missing some features the devicetree compiler needs. Install the system one:

```sh
pacman -S dtc
```

Then point CMake at it instead of touching the SDK install, with `-DDTC`:

```sh
source ~/.zephyrrc && west build -p -s zmk/app -b nice_nano/nrf52840/zmk -- -DSHIELD=skeletyl_v2_elitec_right -DZMK_CONFIG=$(pwd)/config -DDTC=/usr/bin/dtc
```

`FindDtc.cmake`'s `find_program(DTC dtc)` skips its own search once `DTC` is already set, so this gets CMake to use the system `dtc` without touching anything under the SDK install.

## Get the workspace

```sh
git clone git@github.com:rmskkn/zmk-config.git
cd zmk-config
west init -l config
west update
west zephyr-export
```

`west update` pulls the zmk fork into `zmk/`, plus Zephyr itself and every module listed in its `app/west.yml` (the Cirque touchpad driver, the gesture processor, the pmw3389 driver, and so on).

## Build

```sh
source ~/.zephyrrc && west build -s zmk/app -b nice_nano/nrf52840/zmk -- -DSHIELD=skeletyl_v2_elitec_right -DZMK_CONFIG=$(pwd)/config
```

Swap `_right` for `_left` for the other half. The board id is `nice_nano/nrf52840/zmk`, not the old `nice_nano_v2`; Zephyr moved to a board/soc/variant naming scheme, and the old id now just fails with "Invalid BOARD."

Pass `-p` (or `-p always`) when switching boards or shields between builds, since Zephyr's incremental build cache does not detect that change on its own. Reusing `build/` for a different board or shield fails with:

```
ERROR: Build directory build targets board <old>, but board <new> was specified.
```

Rebuild with:

```sh
source ~/.zephyrrc && west build -p -s zmk/app -b nice_nano/nrf52840/zmk -- -DSHIELD=skeletyl_v2_elitec_right -DZMK_CONFIG=$(pwd)/config
```

The resulting firmware is at `build/zephyr/zmk.uf2`.

### Debug build

To get a USB serial console instead of flying blind, add these two extra files to the build command:

```sh
-DEXTRA_DTC_OVERLAY_FILE=$(pwd)/config/boards/shields/skeletyl_v2_elitec/debug.overlay \
-DOVERLAY_CONFIG=$(pwd)/config/boards/shields/skeletyl_v2_elitec/skeletyl_v2_elitec_debug.conf
```

This adds a CDC ACM UART and routes Zephyr's console to it.

### Resetting the central side

If the two halves stop pairing or behave like they are stuck on an old keymap, flash the special `settings_reset` shield to each side first, then reflash the real firmware:

```sh
west build -s zmk/app -b nice_nano/nrf52840/zmk -- -DSHIELD=settings_reset -p
```

## CI and releases

Every push and PR builds both halves (`.github/workflows/build.yml`). Pushing a tag like `v1.0.0` also builds a GitHub Release with both `.uf2` files attached, one per shield.
