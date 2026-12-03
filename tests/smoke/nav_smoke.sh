#!/usr/bin/env bash
# Cursor movement, header jumps and the two-column layout of the keymap list, in a real TUI.
set -euo pipefail
cd "$(dirname "$0")/../.."
source tests/smoke/lib.sh
tmp=$(mktemp -d)
env_xdg=(env XDG_CONFIG_HOME="$tmp/c" XDG_DATA_HOME="$tmp/d" XDG_STATE_HOME="$tmp/s" XDG_CACHE_HOME="$tmp/x")

# What the cursor is on: the text from the cursor to 14 cells on.
cur() { smoke_keys ':echo "cur=[" . strpart(getline("."), col(".") - 1, 14) . "]"' Enter; }

smoke_start 120 40 "${env_xdg[@]}" nvim --clean -u tests/smoke/init.lua
smoke_keys ' ' 'k' 'm'
smoke_expect 'How to read this list'
cur; smoke_expect 'cur=\[  ▾ How to r'
# j skips the intro body and the blank line: next stop is the Custom header.
smoke_keys j; cur; smoke_expect 'cur=\[  ▾ Custom'
smoke_keys j; cur; smoke_expect 'cur=\[  General'
smoke_keys j; cur; smoke_expect 'cur=\[    n     ;'
# J: next header (the Git group sits in the right column); K: back to the owner.
smoke_keys J; cur; smoke_expect 'cur=\[  Git  \(<lea'
smoke_keys K; cur; smoke_expect 'cur=\[  General'
smoke_keys K; cur; smoke_expect 'cur=\[  ▾ Custom'
smoke_keys G; cur; smoke_expect 'cur=\[  ▸ Default'
smoke_keys gg; cur; smoke_expect 'cur=\[  ▾ How to r'
# At 120 columns two columns fit this short list: Git (right) shares a line with the left column.
smoke_expect '▾ Custom \(3\) .*Git'

# Narrow: one column again, and the legend still ends in "q close".
smoke_resize 70 30
smoke_expect 'q close'
smoke_reject 'Custom \(3\) .*Git'
smoke_reject 'E[0-9]+:'
smoke_resize 120 40
smoke_expect '▾ Custom \(3\) .*Git'
smoke_stop
rm -rf "$tmp"
echo "nav smoke: ok"
