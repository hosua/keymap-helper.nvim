#!/usr/bin/env bash
# Live check: `/local` in the keymap list (legacy float and core backend) leaves the matched text at
# >= 4.5:1 in dark and light base46 themes; without opentui.theme the legacy float still opens.
#   NVIM_CONFIG_REPO=<config checkout> OPENTUI_DIR=<opentui.nvim checkout> tests/live/search_contrast.sh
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
[ -x "$OT/bin/opentui-nvim" ] || { echo "live search_contrast: opentui binary not built, skipping"; exit 0; }
live_setup
live_config_from_repo
cp -r "$LIVE_REAL_DATA/base46" "$LIVE_TMP/data/nvim/base46"
srv="$LIVE_TMP/server"
rx() { nvim --server "$(cat "$srv")" --remote-expr "$1"; }
fail() { echo "  FAIL $*"; smoke_screen | sed 's/^/        |/'; live_teardown; exit 1; }
live_nvim 150 45
smoke_keys ":call writefile([v:servername], '$srv')" Enter
sleep 2
rx "luaeval('(function() vim.keymap.set(\"n\", \"<leader>zq\", function() end, { desc = \"local alpha search probe\" }) return 1 end)()')" >/dev/null
backend() { rx "luaeval('(function() require(\"keymap-helper.config\").get().window.backend = \"$1\" return 1 end)()')" >/dev/null; }
switch_theme() {
  rx "luaeval('(function() require(\"nvconfig\").base46.theme=\"$1\"; require(\"base46\").load_all_highlights() return 1 end)()')" >/dev/null
  sleep 1.5
}
measure() { # label
  local bg rgb
  bg=$(rx "luaeval('(function() return string.format(\"#%06x\", vim.api.nvim_get_hl(0,{name=\"Normal\",link=false}).bg or 0) end)()')")
  rgb=$(printf '%d,%d,%d' "0x${bg:1:2}" "0x${bg:3:2}" "0x${bg:5:2}")
  tmux -L "$SMOKE_SOCK" capture-pane -p -e >"$LIVE_TMP/m.txt"
  python3 -I - "$HERE/cells.py" "$LIVE_TMP/m.txt" "$rgb" "$1" <<'PY'
import sys, importlib.util
spec = importlib.util.spec_from_file_location("cells", sys.argv[1]); c = importlib.util.module_from_spec(spec); spec.loader.exec_module(c)
default = tuple(int(x) for x in sys.argv[3].split(","))
worst = (99, None); seen = 0; bgs = set()
for r in c.parse(open(sys.argv[2]).read()):
    line = "".join(x[0] for x in r)
    if "local" not in line or "\u2502" not in line: continue
    for i in [j for j in range(len(line)) if line.startswith("local", j)]:
        for ch, fg, bg, _b, rev in r[i:i + 5]:
            if fg is None: continue
            b = bg or default
            if rev: fg, b = b, fg
            seen += 1; bgs.add(b)
            v = c.cr(fg, b)
            if v < worst[0]: worst = (v, (ch, fg, b))
print(f"  [{sys.argv[4]}] lowest 'local' cell {worst[0]:.2f} {worst[1]} (cells {seen}, distinct bgs {len(bgs)})")
sys.exit(0 if worst[1] is not None and worst[0] >= 4.5 else 1)
PY
}
bad=0
for b in legacy core; do
  backend "$b"
  for theme in catppuccin ashes one_light catppuccin-latte; do
    switch_theme "$theme"
    smoke_keys ":KeymapHelper" Enter
    sleep 3.5
    smoke_screen | grep -q 'How to read this list' || fail "$b/$theme: the list did not open"
    smoke_keys / l o c a l
    smoke_keys Enter
    sleep 1.2
    measure "$b/$theme" || { echo "  FAIL $b/$theme below 4.5:1"; bad=1; }
    smoke_keys Escape
    rx "luaeval('(function() require(\"keymap-helper\").close() return 1 end)()')" >/dev/null
    sleep 1
  done
done
# no opentui.theme: the legacy float still opens
backend legacy
rx "luaeval('(function() package.loaded[\"opentui.theme\"]=nil package.preload[\"opentui.theme\"]=function() error(\"absent\") end return 1 end)()')" >/dev/null
switch_theme one_light
smoke_keys ":KeymapHelper" Enter
sleep 3.5
smoke_screen | grep -q 'How to read this list' || fail "legacy without opentui.theme: the list did not open"
echo "  ok    legacy float opens without opentui.theme"
smoke_reject 'E[0-9]+:'
live_teardown
[ "$bad" = 0 ] && echo "live search_contrast: ok" || { echo "live search_contrast: FAILED"; exit 1; }
