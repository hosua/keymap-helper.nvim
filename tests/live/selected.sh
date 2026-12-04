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
# Classes: each highlight group's real fg is looked up in nvim and every cell of that colour in the
# list (float rows, scope rows, selected row, border row with the legend) is measured against the
# background tmux says it is drawn on. The list stays OPEN across theme switches (base46 fires
# User NvThemeReload, not ColorScheme), so a stale colour after a switch shows up as a failure.
hlfg() { rx "luaeval('(function() local f=vim.api.nvim_get_hl(0,{name=\"$1\",link=false}).fg return string.format(\"%d,%d,%d\", math.floor(f/65536)%256, math.floor(f/256)%256, f%256) end)()')"; }
float_bg() { rx "luaeval('(function() local b=vim.api.nvim_get_hl(0,{name=\"NormalFloat\",link=false}).bg or vim.api.nvim_get_hl(0,{name=\"Normal\",link=false}).bg or 0 return string.format(\"%d,%d,%d\", math.floor(b/65536)%256, math.floor(b/256)%256, b%256) end)()')"; }
CLASSES="Desc Footer Intro Section Group Mode Key IntroLabel"
smoke_keys Escape
smoke_keys ":KeymapHelper" Enter
sleep 1.5
declare -A worst
for theme in ${THEMES:-catppuccin ashes one_light}; do
  smoke_keys ":lua require('nvconfig').base46.theme='${theme}'; require('base46').load_all_highlights()" Enter
  sleep 1
  bg=$(float_bg)
  for step in 0 1 2 3 4 5 6 7; do
    cap=$(colors)
    line=""
    for c in ${CLASSES}; do
      fgc=$(hlfg "KeymapHelper${c}")
      # min over body and legend rows; 99 = class not on screen at this step
      m=$(echo "$cap" | python3 -I "${HERE}/cells.py" "${bg}" "${fgc}" | awk '/min contrast/ {print $4}' | sort -n | head -1)
      line="${line} ${c}=${m}"
      k="${theme}/${c}"
      if awk -v m="$m" -v w="${worst[$k]:-99}" 'BEGIN{exit !(m+0 < w+0)}'; then worst[$k]=$m; fi
      if awk -v m="$m" 'BEGIN{exit !(m+0 < 4.5)}'; then echo "  FAIL ${theme} step ${step}: ${c} ${m} < 4.5"; fail=1; fi
    done
    echo "  ${theme} step ${step}:${line}"
    smoke_keys j
    sleep 0.3
  done
  # everything else in the window body, for the report (not a gate: groups we do not own)
  echo "$cap" | python3 -I "${HERE}/cells.py" "${bg}" | sed "s/^/  ${theme} all cells: /" | head -2
done
echo "== minimum per theme and class"
for theme in ${THEMES:-catppuccin ashes one_light}; do
  line=""
  for c in ${CLASSES}; do line="${line} ${c}=${worst[${theme}/${c}]}"; done
  echo "  ${theme}:${line}"
done
live_teardown
exit "${fail}"
