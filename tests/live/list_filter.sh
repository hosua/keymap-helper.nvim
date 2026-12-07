#!/usr/bin/env bash
# Tester check of `/` on the core list: filter mode (N of M, ⏎ keeps, Esc clears, No matches,
# honest legend, contrast in three themes) and the jump fallback when the core lacks search_filter.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
KH=$(cd "$HERE/../.." && pwd)
export NVIM_CONFIG_REPO=${NVIM_CONFIG_REPO:-$HOME/.config/nvim}
OT=${OPENTUI_DIR:-$HOME/dev/hosua/nvim/submodules/opentui.nvim}
export LIVE_SUBMODULE_OVERRIDES="opentui.nvim=$OT keymap-helper.nvim=$KH ${LIVE_SUBMODULE_OVERRIDES:-}"
# shellcheck disable=SC2034
LIVE_ISOLATE="base46"
# shellcheck source=/dev/null
source "$NVIM_CONFIG_REPO/scripts/live_lib.sh"
[ -x "$OT/bin/opentui-nvim" ] || { echo "live list_core: opentui binary not built in $OT, skipping"; exit 0; }
live_setup
live_config_from_repo
cp -r "$LIVE_REAL_DATA/base46" "$LIVE_TMP/data/nvim/base46"
echo "resolved keymap-helper -> $(readlink -f "$LIVE_CONFIG_HOME/nvim/submodules/keymap-helper.nvim")"

# A plain file behind the window: indent guides and syntax colours in the text behind it would be
# read as part of the window (cells.py reads every cell of a row that has a border).
echo "# a note" >"$LIVE_PROJ/a.txt"
live_nvim 170 50 "$LIVE_PROJ/a.txt"
srv="$LIVE_TMP/server"
smoke_keys ":call writefile([v:servername], '$srv')" Enter
rx() { nvim --server "$(cat "$srv")" --remote-expr "$1"; }
colors() { tmux -L "$SMOKE_SOCK" capture-pane -p -e; }
fail() { echo "  FAIL $*"; smoke_screen | sed 's/^/        |/'; live_teardown; exit 1; }
cmd() { smoke_keys ":$1" Enter; sleep "${2:-1.5}"; }
expr_is() { local got; got=$(rx "$1"); [ "$got" = "$2" ] || fail "$1 is '$got', expected '$2'"; echo "  ok    $1 = $2"; }
on_screen() { smoke_screen | grep -qE "$1" || fail "expected on screen: $1"; echo "  ok    on screen: $1"; }
off_screen() { if smoke_screen | grep -qE "$1"; then fail "unexpected on screen: $1"; fi; echo "  ok    not on screen: $1"; }
switch_theme() {
  rx "luaeval('(function() require(\"nvconfig\").base46.theme=\"$1\"; require(\"base46\").load_all_highlights() return 1 end)()')" >/dev/null
  sleep 1.5
}
contrast() { # <label>
  colors | python3 -I "$HERE/cells.py" "$rgb" >"$LIVE_TMP/contrast.txt" || {
    echo "  FAIL contrast on $theme ($1):"; cat "$LIVE_TMP/contrast.txt"; colors | sed 's/\x1b\[[0-9;:]*m//g'; live_teardown; exit 1; }
  sed "s/^/  [$1] /" "$LIVE_TMP/contrast.txt"
}

cmd 'set nonumber norelativenumber laststatus=0 filetype=text'
legend() { smoke_screen | grep -E 'q close' | tail -1; }
for theme in catppuccin ashes one_light; do
  switch_theme "$theme"
  bg=$(rx "luaeval('require(\"opentui.theme\").resolve().tokens.bg')")
  rgb=$(printf '%d,%d,%d' "0x${bg:1:2}" "0x${bg:3:2}" "0x${bg:5:2}")
  echo "== $theme filter"
  cmd 'KeymapHelper' 3.5
  smoke_reject 'E[0-9]+:'
  on_screen 'How to read this list'
  smoke_keys /
  sleep 0.6
  smoke_type 'picker'
  sleep 1
  smoke_reject 'E[0-9]+:'
  on_screen '/picker'
  on_screen '[0-9]+ of [0-9]+'
  off_screen 'blame the current line'
  echo "  legend while typing: $(legend)"
  smoke_keys Enter; sleep 0.8
  on_screen '/picker'; on_screen '[0-9]+ of [0-9]+'
  echo "  legend after enter: $(legend)"
  contrast "kept"
  smoke_keys Escape; sleep 0.8
  off_screen '/picker'; on_screen 'How to read this list'
  echo "  legend after esc: $(legend)"
  on_screen 'q close'
  smoke_keys /; sleep 0.5
  smoke_type 'zzzqqxw'; sleep 1
  on_screen 'No matches'
  contrast "no-matches"
  smoke_keys Enter; sleep 0.8
  on_screen 'No matches'   # Enter on nothing must not jump or crash
  smoke_reject 'E[0-9]+:'
  smoke_keys Escape; sleep 0.8
  off_screen 'No matches'
  # second filter session starts empty
  smoke_keys /; sleep 0.5; smoke_keys Escape; sleep 0.5
  on_screen 'How to read this list'
  smoke_keys q; sleep 1
  off_screen 'How to read this list'
  rx "luaeval('(function() require(\"keymap-helper\").close() return 1 end)()')" >/dev/null
done

echo "== fallback: core without search_filter jumps"
switch_theme catppuccin
rx "luaeval('(function() require(\"keymap-helper.listspec\").search_mode=function() return true end return 1 end)()')" >/dev/null
cmd 'KeymapHelper' 3.5
smoke_keys /; sleep 0.5; smoke_type 'picker'; smoke_keys Enter; sleep 1
smoke_reject 'E[0-9]+:'
on_screen 'How to read this list'
on_screen 'n/N'
off_screen 'No matches'
echo "  legend (jump): $(legend)"
smoke_keys Escape; smoke_keys q; sleep 1
echo "live list_filter: ok"
live_teardown
