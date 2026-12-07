# Shared by edit.sh and edit_contrast.sh: a live nvim from the config repo with THIS checkout
# (and the built opentui.nvim core, and popup.nvim when POPUP_DIR is set) swapped in as the
# plugin submodules. The owner's lua/ is copied, never written.
# Needs: NVIM_CONFIG_REPO (default ~/dev/hosua/nvim-opentui-rewrite) and OPENTUI_DIR (a build with bin/opentui-nvim).
KH=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
NVIM_CONFIG_REPO=${NVIM_CONFIG_REPO:-$HOME/dev/hosua/nvim-opentui-rewrite}
export NVIM_CONFIG_REPO
# shellcheck source=tests/opentui_lib.sh
source "$KH/tests/opentui_lib.sh"
OT=${OPENTUI_DIR:-$(dirname "$(dirname "$OPENTUI_BIN")")}
export LIVE_SUBMODULE_OVERRIDES="opentui.nvim=$OT keymap-helper.nvim=$KH${POPUP_DIR:+ popup.nvim=$POPUP_DIR}"
LIVE_ISOLATE="base46"
# shellcheck source=/dev/null
source "$NVIM_CONFIG_REPO/scripts/live_lib.sh"
# shellcheck source=tests/ready_lib.sh
source "$KH/tests/ready_lib.sh"
live_setup
live_config_from_repo
cp -r "$LIVE_REAL_DATA/base46" "$LIVE_TMP/data/nvim/base46"
rm "$LIVE_TMP/cfg/nvim/lua"
cp -r "$NVIM_CONFIG_REPO/lua" "$LIVE_TMP/cfg/nvim/lua"
cmd() { smoke_keys ":$1" Enter; sleep "${2:-1.5}"; }
