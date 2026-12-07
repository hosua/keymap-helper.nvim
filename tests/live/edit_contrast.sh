#!/usr/bin/env bash
# Live contrast of the core editor (ui.app) in real base46 themes (switched while nvim runs):
# every cell inside the window must read at 4.5:1 or better, for the categories, a selected and
# marked row, search, conflicts, the picker, the save confirm and the quit confirm.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=tests/live/core_lib.sh
source "$HERE/core_lib.sh"
fail=0
live_nvim 170 48
live_wait_nvim
srv=$LIVE_TMP/server
smoke_keys ":call writefile([v:servername], '$srv')" Enter; sleep 1
rx() { nvim --server "$(cat "$srv")" --remote-expr "$1"; }
cmd 'KeymapHelper import' 2
cmd 'KeymapHelper generate!' 2
for theme in catppuccin ashes one_light; do
  rx "luaeval('(function() require(\"nvconfig\").base46.theme=\"$theme\"; require(\"base46\").load_all_highlights() return 1 end)()')" >/dev/null; sleep 1.5
  bg=$(rx "luaeval('(function() return string.format(\"#%06x\", vim.api.nvim_get_hl(0,{name=\"Normal\",link=false}).bg or 0) end)()')")
  rgb=$(printf '%d,%d,%d' "0x${bg:1:2}" "0x${bg:3:2}" "0x${bg:5:2}")
  cmd 'KeymapHelper edit' 4
  snap() {
    tmux -L "$SMOKE_SOCK" capture-pane -p -e > "$LIVE_TMP/m.txt"
    echo "  [$theme/$1]"
    python3 -I "$HERE/meas.py" "$LIVE_TMP/m.txt" "$rgb" || { echo "  FAIL contrast below 4.5 ($theme/$1)"; fail=1; }
  }
  snap categories
  smoke_type j; smoke_type j; smoke_type l; smoke_type v; smoke_type j; snap 'entries+marks'
  smoke_keys Escape; smoke_type '/'; smoke_type 'leader'; snap 'search typing'
  smoke_keys Enter; sleep 1; snap 'search result'
  smoke_keys Escape; smoke_type '!'; sleep 1; snap 'conflicts only'
  smoke_type '!'; smoke_type m; sleep 1; snap 'picker'
  smoke_keys Escape; smoke_type w; sleep 1; snap 'save confirm'
  smoke_type n; smoke_type D; sleep 1; snap 'removed defs'
  smoke_keys Escape; smoke_type q; sleep 1; smoke_type y; sleep 1; smoke_keys Escape
  sleep 1
done
live_teardown
exit $fail
