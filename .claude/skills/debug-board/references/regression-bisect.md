# Bisecting a firmware regression

Only needed if the question is "did a `west update` / upstream merge /
app commit change this behavior". Slower and more fragile than the main
build/flash/trace loop in `SKILL.md`, because you're also changing the
Zephyr base, not just the app code — budget real time and expect at least
one extra build fix.

1. `git checkout <older-commit>` in the app repo (`/home/roman/projects/zmk`).
2. Check what Zephyr revision that commit's `app/west.yml` pins, then
   `west update` to actually fetch it — the modules on disk must match
   the manifest at the commit you checked out, or the build mixes
   mismatched versions.
3. Zephyr's board identifier scheme changed around v4.0: pre-v4.x boards
   use a bare name like `nice_nano_v2`; v4.x+ uses the
   `nice_nano/nrf52840/zmk` hardware-model/variant form. If the build
   fails with `Invalid BOARD; see above.`, switch the `-b` argument to
   match the Zephyr version you just checked out, not the one you're used
   to.
4. The shield config in `zmk-config` is a **separate repo** and doesn't
   automatically match an old app commit's driver bindings. A devicetree
   property that didn't exist yet at the old commit fails parsing with
   `devicetree error: 'X' appears in ... but is not declared in
   'properties:'`. If so, make a minimal, clearly-commented temporary edit
   to the offending overlay/conf file just to get the test build to
   compile — don't reach for a bigger rewrite than the test needs.
5. However the test comes out, restore both repos before you're done:
   `git checkout -- <file>` in `zmk-config` for any temporary edit, then
   in the app repo `git checkout <branch-or-commit-you-started-from>` and
   `west update` again. Then rebuild and reflash the known-good firmware
   (steps 1–2 in `SKILL.md`) so the board is left in a working state — a
   regression test is not finished until the board can actually be used
   again.
