#!/usr/bin/env bash
# Flash a UF2 firmware to a nice_nano half and verify it actually booted —
# collapses the wait-for-bootloader / mount / copy / sync / dmesg-check
# sequence into one call instead of one tool call per step per flash.
#
# Usage:
#   scripts/flash.sh <path-to-zmk.uf2> [expected-product-substring]
#
# expected-product-substring defaults to "Skeletyl" — pass the shield's
# actual product string if testing a different board.
#
# Exit 0  = booted real firmware (dmesg showed the ZMK product line).
# Exit 1  = still in bootloader (idProduct 00b3 / "nice!nano" again) —
#           firmware crashed or was invalid.
# Exit 2  = timed out waiting for a device node; nothing was flashed.
set -uo pipefail

uf2="${1:?usage: flash.sh <path-to-zmk.uf2> [expected-product-substring]}"
expect="${2:-Skeletyl}"
sdb_timeout="${FLASH_SDB_TIMEOUT:-120}"
boot_timeout="${FLASH_BOOT_TIMEOUT:-20}"

if [ ! -f "$uf2" ]; then
    echo "flash.sh: no such file: $uf2" >&2
    exit 2
fi

echo "waiting for /dev/sdb (bootloader) — double-tap reset on the board now..."
waited=0
while [ ! -e /dev/sdb ]; do
    sleep 1
    waited=$((waited + 1))
    if [ "$waited" -ge "$sdb_timeout" ]; then
        echo "flash.sh: timed out after ${sdb_timeout}s waiting for /dev/sdb" >&2
        exit 2
    fi
done
sleep 1
command -v udevadm >/dev/null 2>&1 && udevadm settle || true

mount_out="$(udisksctl mount -b /dev/sdb 2>&1)"
echo "$mount_out"
mount_point="$(printf '%s\n' "$mount_out" | sed -n 's/^Mounted .* at \(.*\)$/\1/p')"
if [ -z "$mount_point" ]; then
    # Already mounted elsewhere, or udisksctl phrased it differently — fall
    # back to the usual nice!nano label.
    mount_point="/run/media/$USER/NICENANO"
fi

# Remember where dmesg is right now so we only look at lines this flash
# produces — an earlier flash's lines must never satisfy the check below.
dmesg_mark="$(dmesg | wc -l)"

cp -v "$uf2" "$mount_point/"
sync

echo "flashed; waiting up to ${boot_timeout}s for the board to re-enumerate..."
waited=0
result=2
while [ "$waited" -lt "$boot_timeout" ]; do
    sleep 1
    waited=$((waited + 1))
    new_lines="$(dmesg | tail -n "+$((dmesg_mark + 1))")"

    if printf '%s\n' "$new_lines" | grep -q "Product: $expect"; then
        echo "--- booted: firmware running ---"
        printf '%s\n' "$new_lines" | grep -E "Product:|Manufacturer:|cdc_acm|input:"
        result=0
        break
    fi

    if printf '%s\n' "$new_lines" | grep -q "Product: nice!nano"; then
        echo "--- still in bootloader: flash failed (firmware crashed or invalid) ---"
        printf '%s\n' "$new_lines" | grep -E "Product:|Manufacturer:|idProduct"
        result=1
        break
    fi
done

if [ "$result" -eq 2 ]; then
    echo "flash.sh: no clear boot/bootloader signature seen within ${boot_timeout}s — check dmesg manually" >&2
fi

exit "$result"
