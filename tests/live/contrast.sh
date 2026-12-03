#!/usr/bin/env bash
# Live check of the muted-text contrast guard with the real config: for several
# base46 themes (switched while nvim runs, as <leader>th does) and transparency
# on/off, open the list and compute WCAG contrast of the description, legend and
# intro text against the float background with an implementation independent of
# lua/keymap-helper/contrast.lua (tests/live/contrast_probe.lua). Also: the colour
# the terminal really got (tmux -e), a user-set group staying red, the hint float.
# base46's cache dir is COPIED, not linked, so theme switches never touch the real one,
# and transparency is set on nvconfig directly (toggle_transparency() rewrites chadrc.lua).
set -u
LIVE_ISOLATE="keymap-helper base46"
S=${NVIM_PLUGIN_SCRIPTS:-$HOME/.config/nvim/.claude/skills/nvim-create-and-integrate-plugin/scripts}
# shellcheck source=/dev/null
source "${S}/live_lib.sh"
# shellcheck source=tests/ready_lib.sh
source "$(dirname "$0")/../ready_lib.sh"
fail=0
HERE=$(cd "$(dirname "$0")" && pwd)
MIN=4.5

live_setup
cp -r "${LIVE_REAL_DATA}/base46" "${LIVE_TMP}/data/nvim/base46"
export PROBE_OUT="${LIVE_TMP}/out.txt"
live_nvim 150 45
live_wait_nvim
smoke_keys ":let \$PROBE_OUT='${PROBE_OUT}'" Enter
# The startup hint is on screen right after VimEnter (6 s timeout), border group untouched.
probe() { # label theme transparency(1|0|"")
  smoke_keys Escape
  smoke_keys ":let \$PROBE_LABEL='$1' | let \$PROBE_THEME='$2' | let \$PROBE_TRANSP='${3:-}' | luafile ${HERE}/contrast_probe.lua" Enter
  sleep 1.5
  smoke_reject 'E[0-9]+:' >/dev/null || { echo "  FAIL  error on screen for $1"; smoke_screen; fail=1; }
  if [ -z "${3:-}" ] || [ "$3" = 0 ]; then
    # Real colours: the first description cell's fg must be the probed fg (tmux gives true colour).
    local want got
    want=$(awk -v l="== $1 " 'index($0,l)==1{f=1;next} f&&/KeymapHelperDesc /{print $2; exit}' "${PROBE_OUT}" | sed 's/fg=#//')
    got=$(tmux -L "${SMOKE_SOCK}" capture-pane -p -e | grep -a 'telescope pick any picker' | head -1 \
      | grep -aoE '38;2;[0-9]+;[0-9]+;[0-9]+mtelescope pick any' | head -1 | sed -E 's/^38;2;([0-9]+);([0-9]+);([0-9]+)m.*/\1 \2 \3/' | awk '{printf "%02x%02x%02x", $1,$2,$3}')
    if [ "${want}" = "${got}" ]; then echo "  ok    $1 terminal fg #${got} == probed"; else echo "  FAIL  $1 terminal fg #${got} != probed #${want}"; fail=1; fi
  fi
}
probe startup ""
for t in onedark ashes dark_horizon one_light catppuccin; do probe "sw_$t" "$t"; done
for t in onedark one_light ashes; do probe "tr_$t" "$t" 1; probe "trOff_$t" "$t" 0; done
cat "${PROBE_OUT}"
# Every muted group >= MIN in every probe, and the rows under the cursor stay Normal.
awk -v min="${MIN}" '/^   KeymapHelper(Desc|Footer|Intro) /{split($0,a,"ratio="); r=a[2]+0; if (r<min) {print "  FAIL  ratio " r " < " min ": " $0; bad=1} else n++} END{print "  checked " n " muted-group ratios >= " min; exit bad}' "${PROBE_OUT}" || fail=1
grep -q 'ERROR' "${PROBE_OUT}" && { echo "  FAIL  probe error"; fail=1; }
# User override set after first open survives a reopen.
smoke_keys Escape
smoke_keys ':hi KeymapHelperDesc guifg=#ff0000' Enter
probe override ""
awk '/^== override /{f=1} f&&/KeymapHelperDesc /{print; exit}' "${PROBE_OUT}" | grep -q 'fg=#ff0000' && echo "  ok    user-set KeymapHelperDesc stays #ff0000" || { echo "  FAIL  override lost"; fail=1; }
live_teardown
exit "${fail}"
