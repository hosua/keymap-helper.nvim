#!/usr/bin/env bash
# :KeymapHelper edit in a real nvim: the float opens over the buffer, the TUI
# renders inside it, a move and a save write the template, and q closes the
# float. Then the same command without opentui.nvim must say so in a popup.
# Skipped with a message when the opentui-nvim binary is not built.
set -euo pipefail
cd "$(dirname "$0")/../.."
# shellcheck source=tests/opentui_lib.sh
source tests/opentui_lib.sh
source tests/smoke/lib.sh
tmp=$(mktemp -d)
mkdir -p "$tmp/c/nvim/lua"
cp tests/fixtures/mappings.lua "$tmp/c/nvim/lua/mappings.lua"
env_xdg=(env XDG_CONFIG_HOME="$tmp/c" XDG_DATA_HOME="$tmp/d" XDG_STATE_HOME="$tmp/s" XDG_CACHE_HOME="$tmp/x")
trap 'smoke_stop; smoke_rmdir "$tmp"' EXIT
fail=0
chk() { "$@" || fail=1; }

smoke_start 140 40 "${env_xdg[@]}" nvim --clean -u tests/smoke/init.lua
smoke_keys ':KeymapHelper import drop_headers' Enter
chk smoke_expect 'imported [0-9]+ maps'
smoke_keys ':KeymapHelper edit' Enter
sleep 3
chk smoke_expect 'keymap-helper edit'
chk smoke_expect 'Categories'
chk smoke_expect 'Details'
# (the legend lives in the window border now and drops entries when narrow, so no body-text check for ]c)
# The float's bottom border carries the short normal-mode legend, written with icons.
chk smoke_expect '␣ mark'
chk smoke_reject '<CR>|<Space>'
chk smoke_reject 'E[0-9]+:'

# Move one entry to a new category, save, leave.
smoke_keys l
smoke_keys Space
smoke_keys m
smoke_type 'Edit smoke'
smoke_keys Enter
chk smoke_expect 'moved 1 entry to the new category'
smoke_type w
smoke_type y
sleep 2
chk smoke_expect 'template saved'
smoke_type x
smoke_type q
sleep 2
chk smoke_reject 'Categories'
chk smoke_expect 'Restart nvim to load them'
grep -q '"title": "Edit smoke"' "$tmp/c/nvim/lua/mappings.template.json" \
  && echo "  ok    the template has the new category" || { echo "  FAIL  template lacks the category"; fail=1; }
smoke_stop

# A narrow screen: the footer drops entries instead of clipping, and keeps move and quit.
smoke_start 80 24 "${env_xdg[@]}" nvim --clean -u tests/smoke/init.lua
smoke_keys ':KeymapHelper edit' Enter
sleep 3
chk smoke_expect 'j k move'
chk smoke_expect 'q quit'
chk smoke_reject 'E[0-9]+:'
smoke_type q
smoke_stop

# No opentui.nvim on the runtimepath: a popup says so, nothing else opens. (-u picks the
# checkout up through deps.lua, so it is hidden with a bad OPENTUI_DIR and by deleting the
# candidates' probe: here the config just drops it from the rtp after loading.)
smoke_start 100 30 "${env_xdg[@]}" nvim --clean -u tests/smoke/init.lua \
  -c 'lua package.loaded.opentui = nil; package.preload.opentui = function() error("hidden") end'
smoke_keys ':KeymapHelper edit' Enter
chk smoke_expect 'opentui.nvim is not installed'
smoke_keys q
chk smoke_reject 'opentui.nvim is not installed'

[ "$fail" -eq 0 ] && echo "edit smoke: ok"
exit "$fail"
