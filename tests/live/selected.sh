#!/usr/bin/env bash
# Live check: muted text on the selected row and on scope rows stays >= 4.5:1 against the
# background it is really drawn on. Switches base46 themes the way <leader>th does, opens the
# list, steps the cursor over a group header (scope rows) and a key row, reads the real cell
# colours from `tmux capture-pane -e` and measures every text cell (tests/live/cells.py).
# base46's cache dir is COPIED so theme switches never touch the real one.
set -u
LIVE_ISOLATE="keymap-helper base46"
S=${NVIM_PLUGIN_SCRIPTS:-$HOME/.config/nvim/.claude/skills/nvim-create-and-integrate-plugin/scripts}
# shellcheck source=/dev/null
source "${S}/live_lib.sh"
# shellcheck source=tests/ready_lib.sh
source "$(dirname "$0")/../ready_lib.sh"
HERE=$(cd "$(dirname "$0")" && pwd)
fail=0
live_setup
cp -r "${LIVE_REAL_DATA}/base46" "${LIVE_TMP}/data/nvim/base46"
live_nvim 150 45
live_wait_nvim
srv="${LIVE_TMP}/server"
smoke_keys ":call writefile([v:servername], '${srv}')" Enter
rx() { nvim --server "$(cat "${srv}")" --remote-expr "$1"; }
colors() { tmux -L "${SMOKE_SOCK}" capture-pane -p -e; }
for theme in ${THEMES:-catppuccin ashes one_light}; do
  smoke_keys Escape
  smoke_keys ":lua require('nvconfig').base46.theme='${theme}'; require('base46').load_all_highlights()" Enter
  smoke_keys ":lua local w=vim.api.nvim_list_wins(); for _,x in ipairs(w) do if vim.api.nvim_win_get_config(x).relative~='' then pcall(vim.api.nvim_win_close,x,true) end end" Enter
  smoke_keys ":KeymapHelper" Enter
  sleep 1.5
  bg=$(rx "luaeval('(function() local b=vim.api.nvim_get_hl(0,{name=\"NormalFloat\",link=false}).bg or vim.api.nvim_get_hl(0,{name=\"Normal\",link=false}).bg or 0 return string.format(\"%d,%d,%d\", math.floor(b/65536)%256, math.floor(b/256)%256, b%256) end)()')")
  hlfg() { rx "luaeval('(function() local f=vim.api.nvim_get_hl(0,{name=\"$1\",link=false}).fg return string.format(\"%d,%d,%d\", math.floor(f/65536)%256, math.floor(f/256)%256, f%256) end)()')"; }
  mfg=$(hlfg KeymapHelperDesc); ffg=$(hlfg KeymapHelperFooter)
  for step in 0 1 2 3 4 5; do
    cap=$(colors)
    # description cells (float, scope and selected rows) + footer cells (border row), each by its own colour
    out=$({ echo "$cap" | python3 -I "${HERE}/cells.py" "${bg}" "${mfg}" | grep '^body'; echo "$cap" | python3 -I "${HERE}/cells.py" "${bg}" "${ffg}" | grep '^legend'; }) &&
      ! echo "$out" | awk '/min contrast/ && $4+0 < 4.5 {bad=1} END{exit !bad}' || { echo "  FAIL ${theme} step ${step}:"; echo "$out"; fail=1; }
    echo "  ${theme} step ${step}: $(echo "$out" | tr '\n' ' ')"
    smoke_keys j
    sleep 0.3
  done
done
live_teardown
exit "${fail}"
