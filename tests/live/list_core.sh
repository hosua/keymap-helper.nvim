#!/usr/bin/env bash
# Live check of the keymap list drawn by the OpenTUI core (the default, window.backend = "auto"), with the real
# config of NVIM_CONFIG_REPO and this checkout of the plugin, in catppuccin (dark), ashes (muted
# dark) and one_light: the list opens, the intro folds and unfolds, `/` search finds a row, `d`
# filters to duplicated keys, ⏎ jumps to where the map is written, `q` closes, and every cell of
# the window reads at 4.5:1 or better (tests/live/cells.py). Needs tmux, python3 and a built
# opentui-nvim binary (else it skips).
#
#   NVIM_CONFIG_REPO=~/.claude/worktrees/nvim/nvim-opentui-rewrite-08f588 \
#   OPENTUI_DIR=<opentui.nvim checkout> tests/live/list_core.sh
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
# A fixture in the config directory (so its maps are the config's own), written like the owner's
# file: a helper builds the callback on line 1, a comment names the key on line 8, the map call is on
# line FIXLINE (the jump must choose the call, not the comment).
FIXLINE=9
cat >"$LIVE_CONFIG_HOME/nvim/kh_fixture_maps.lua" <<'LUA'
local function menu(cmd)
  return function()
    vim.cmd(cmd)
  end
end

-- [Fixture]
-- <leader>zq is bound on the next line; this comment names it first
vim.keymap.set("n", "<leader>zq", menu("echo 'khfix'"), { desc = "khfix wanted row" })
vim.keymap.set("n", "<leader>zw", menu("echo 'other'"), { desc = "khfix other row" })
LUA
cmd "luafile $LIVE_CONFIG_HOME/nvim/kh_fixture_maps.lua"
# The default config (window.backend = "auto") draws the list on the core: nothing is forced here.
expr_is "luaeval('require(\"keymap-helper.config\").get().window.backend')" auto
expr_is "luaeval('require(\"keymap-helper.ui.list\").backend()')" core

# The built-in list when the binary is missing: silently (auto), and a list that opens.
rx "luaeval('(function() require(\"opentui.config\").get().bin = \"/nonexistent/opentui-nvim\" return 1 end)()')" >/dev/null
expr_is "luaeval('(require(\"keymap-helper.ui.list\").backend())')" legacy
cmd 'KeymapHelper' 2
on_screen 'How to read this list'
off_screen 'using the built-in list'
rx "luaeval('(function() require(\"keymap-helper\").close() require(\"opentui.config\").get().bin = nil return 1 end)()')" >/dev/null
expr_is "luaeval('(require(\"keymap-helper.ui.list\").backend())')" core
smoke_keys Escape

first=1
for theme in catppuccin ashes one_light; do
  switch_theme "$theme"
  bg=$(rx "luaeval('require(\"opentui.theme\").resolve().tokens.bg')")
  rgb=$(printf '%d,%d,%d' "0x${bg:1:2}" "0x${bg:3:2}" "0x${bg:5:2}")
  echo "== $theme (bg $bg)"

  cmd 'KeymapHelper' 3.5
  smoke_reject 'E[0-9]+:'
  on_screen 'How to read this list'
  on_screen 'Custom'
  on_screen 'd dups'
  on_screen 'q close'
  contrast "list"

  # fold: ⏎ on the intro header (first stop) hides its text, a second ⏎ brings it back
  on_screen 'operator-pending'
  smoke_keys gg
  smoke_keys Enter
  sleep 0.8
  off_screen 'operator-pending'
  smoke_keys Enter
  sleep 0.8
  on_screen 'operator-pending'

  # search: / then the text; the status line keeps the query and says how to go on
  smoke_keys /
  smoke_type 'pick any picker'
  smoke_keys Enter
  sleep 1
  on_screen '/pick any picker'
  on_screen '1 of '  # filter mode: the query line carries the match count
  contrast "search"

  # duplicates filter: d narrows, the title says so, d again restores
  smoke_keys Escape
  smoke_keys d
  sleep 1.2
  on_screen 'duplicates'
  contrast "duplicates"
  smoke_keys d
  sleep 1.2
  off_screen 'duplicates'
  on_screen 'Custom'

  if [ "$first" = 1 ]; then
    # ⏎ on a row jumps to where the map is written: the list closes and the file opens
    smoke_keys /
    smoke_type 'pick any picker'
    smoke_keys Enter
    sleep 1
    smoke_keys Enter
    sleep 2
    off_screen 'How to read this list'
    f=$(rx "expand('%:t')")
    case "$f" in *.lua) echo "  ok    ⏎ jumped to $f line $(rx "line('.')")";; *) fail "⏎ did not open a Lua file, buffer is '$f'";; esac
    # back to the plain file, so the code just opened is not behind the window in the next theme
    cmd "edit $LIVE_PROJ/a.txt"
    cmd "bwipeout $f"
    # a map built by a shared helper opens on the line that names its key, not on the closure
    cmd 'KeymapHelper' 3.5
    smoke_keys zR
    smoke_keys /
    smoke_type 'khfix wanted'
    smoke_keys Enter
    sleep 1
    smoke_keys Enter
    sleep 2
    expr_is "expand('%:t')" kh_fixture_maps.lua
    expr_is "line('.')" "$FIXLINE"
    first=0
    cmd "edit $LIVE_PROJ/a.txt"
    cmd 'bwipeout kh_fixture_maps.lua'
  else
    smoke_keys q
    sleep 1.2
    off_screen 'How to read this list'
  fi
  smoke_keys Escape
  sleep 0.5
  # the list is closed on every path: reopen next theme from a clean state
  rx "luaeval('(function() require(\"keymap-helper\").close() return 1 end)()')" >/dev/null
done
echo "live list_core: ok"
live_teardown
