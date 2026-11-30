# Agent instructions for this repo

Before debugging this keyboard, check `.claude/skills/` first and use
whichever skill matches, instead of improvising the build/flash/trace
steps from scratch.

Currently available:
- `debug-board` — build a debug firmware, flash it, read serial print
  traces, diagnose hardware vs firmware. Covers firmware regression
  bisecting too.

List the directory (`ls .claude/skills/`) if unsure what's there — this
file may lag behind new skills added later.
