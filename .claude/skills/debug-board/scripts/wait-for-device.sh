#!/usr/bin/env bash
# Block until a device node appears. Run with run_in_background (or &) —
# this is meant to be waited on, not polled from the foreground.
#
# Usage:
#   scripts/wait-for-device.sh /dev/sdb        # wait for bootloader mass-storage device
#   scripts/wait-for-device.sh /dev/ttyACM0    # wait for the serial console after boot
set -euo pipefail

dev="${1:?usage: wait-for-device.sh <device-path>}"

until [ -e "$dev" ]; do
    sleep 1
done

# Let udev finish setting permissions/symlinks before anything tries to use it.
sleep 1
command -v udevadm >/dev/null 2>&1 && udevadm settle || true

echo "$dev ready"
