# Sourced by the scripts that start the terminal UI. Sets OPENTUI_BIN to the opentui-nvim
# binary and TUI_RUN to the command prefix (`$OPENTUI_BIN run`). Looks where the lazy dev
# resolver does ($OPENTUI_DIR first). Prints why and exits 0 (skip) when it is not built.
for _d in "${OPENTUI_DIR:-}" "$HOME/dev/hosua/nvim/submodules/opentui.nvim" "$HOME/dev/hosua/opentui.nvim" "$HOME/dev/opentui.nvim"; do
  if [ -n "$_d" ] && [ -x "$_d/bin/opentui-nvim" ]; then
    OPENTUI_BIN="$_d/bin/opentui-nvim"
    break
  fi
done
if [ -z "${OPENTUI_BIN:-}" ]; then
  echo "skipping: the opentui-nvim binary was not found (build opentui.nvim with \`make build\`, or set OPENTUI_DIR)"
  exit 0
fi
export OPENTUI_BIN
