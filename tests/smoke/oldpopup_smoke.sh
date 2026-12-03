#!/usr/bin/env bash
# With the old lazy-installed popup.nvim (no legend.footer), :KeymapHelper and :checkhealth
# give a clear message, not a stack trace. Skips when that install is absent.
set -euo pipefail
cd "$(dirname "$0")/../.."
source tests/smoke/lib.sh
old="$HOME/.local/share/nvim/lazy/popup.nvim"
if [ ! -f "$old/lua/popup/init.lua" ] || grep -q "function M.footer" "$old/lua/popup/legend.lua" 2>/dev/null; then
  echo "oldpopup smoke: skipped (no old popup.nvim install)"; exit 0
fi
tmp=$(mktemp -d)
smoke_start 120 30 env POPUP_DIR="$old" XDG_CONFIG_HOME="$tmp/c" XDG_DATA_HOME="$tmp/d" \
  XDG_STATE_HOME="$tmp/s" XDG_CACHE_HOME="$tmp/x" nvim --clean -u tests/smoke/init.lua
smoke_keys ':KeymapHelper' Enter
sleep 1
smoke_expect 'popup'
smoke_reject 'stack traceback'
smoke_reject "attempt to call"
smoke_screen | grep -i popup | head -3; smoke_keys Enter
smoke_keys ':checkhealth keymap-helper' Enter
sleep 2
smoke_expect 'popup'
smoke_reject 'stack traceback'
smoke_stop
rm -rf "$tmp"
echo "oldpopup smoke: ok"
