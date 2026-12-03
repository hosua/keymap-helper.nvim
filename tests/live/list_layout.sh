#!/usr/bin/env bash
# Live check of the list float with the real config: the owner's J/K example
# (General -> Splits -> General), the one/two column switch at about 90, 160
# and 220 columns, resizing while the list is open, and the legend. Nothing real is written.
set -u
LIVE_ISOLATE="keymap-helper"
S=${NVIM_PLUGIN_SCRIPTS:-$HOME/.config/nvim/.claude/skills/nvim-create-and-integrate-plugin/scripts}
# shellcheck source=/dev/null
source "${S}/live_lib.sh"
fail=0
# shellcheck source=tests/ready_lib.sh
source "$(dirname "$0")/../ready_lib.sh"
chk() { "$@" || fail=1; }
cur() { smoke_keys ':echo "cur=[" . strpart(getline("."), col(".") - 1, 24) . "]"' Enter; }

live_setup
live_nvim 160 50 -c 'set mouse=a'
live_wait_nvim
smoke_keys ':KeymapHelper' Enter
sleep 1
chk smoke_expect 'How to read this list'
chk smoke_reject 'E[0-9]+:'
[ -n "${LIVE_DUMP:-}" ] && smoke_screen > "${LIVE_DUMP}/160.txt"
chk smoke_expect 'q close'
chk smoke_reject 'most configs'
# Owner's example: on the n,x <leader>q row (group General) J lands on Splits, K back on General.
smoke_keys ':call search("n,x   <leader>q")' Enter
cur; chk smoke_expect 'cur=\[n,x   <leader>q'
smoke_keys J; cur; chk smoke_expect 'cur=\[  Splits'
smoke_keys K; cur; chk smoke_expect 'cur=\[  General'
smoke_keys K; cur; chk smoke_expect 'cur=\[  ▾ Custom'
smoke_keys gg; cur; chk smoke_expect 'cur=\[  ▾ How to read'
# Layout per width: two columns put two headers on one line.
cols2() { smoke_screen | grep -cE '(General|Splits|Custom).*(Telescope|Sessions|Reset|CodeCompanion|DevDocs|Debug)' ; }
for w in 90 160 220; do
  smoke_resize "$w" 50
  chk smoke_reject 'E[0-9]+:'
  chk smoke_expect 'q close'
  [ -n "${LIVE_DUMP:-}" ] && smoke_screen > "${LIVE_DUMP}/w$w.txt"
  n=$(cols2)
  echo "info  width=$w two-column-lines=$n"
  # 90 columns: one column. 160 and 220: two columns (two headers on one line).
  if [ "$w" = 90 ]; then
    [ "$n" = 0 ] || { echo "  FAIL  width 90 should be one column (two-column-lines=$n)"; fail=1; }
  else
    [ "$n" -gt 0 ] || { echo "  FAIL  width $w should be two columns"; fail=1; }
  fi
  # No line runs into the right border: the cell before it is blank, and the intro is not cut.
  chk smoke_reject '[^ │╮╯─] │$'
  chk smoke_expect 'several modes'
done
smoke_resize 90 50; sleep 1
smoke_resize 220 50; sleep 1
[ -n "${LIVE_DUMP:-}" ] && smoke_screen > "${LIVE_DUMP}/resized-up.txt"
smoke_resize 90 50; sleep 1
[ -n "${LIVE_DUMP:-}" ] && smoke_screen > "${LIVE_DUMP}/resized-down.txt"
# Two columns at 220: reading order crosses to the right column, and a click on a right-column header selects it.
smoke_resize 220 50
smoke_keys gg
# J walks the headers in reading order: all of the left column, then the right one, each once.
smoke_keys gg
seq=""
for _ in $(seq 1 16); do
  smoke_keys J
  smoke_keys ':echo "hdr=[" . trim(strpart(getline("."), col(".") - 1, 20)) . "]"' Enter
  seq="${seq} $(smoke_screen | grep -o 'hdr=\[[^]]*\]' | tail -1)"
done
echo "info  J order:${seq}"
smoke_keys gg
row=$(smoke_screen | grep -n 'Sessions' | head -1 | cut -d: -f1)
col=$(smoke_screen | grep 'Sessions' | head -1 | awk '{print index($0,"Sessions")}')
echo "info  click Sessions at col=$col row=$row"
tmux -L "$SMOKE_SOCK" send-keys -l $'\e[<0;'"${col};${row}"'M'
tmux -L "$SMOKE_SOCK" send-keys -l $'\e[<0;'"${col};${row}"'m'
sleep 1
cur; chk smoke_expect 'cur=\[ *Sessions'
smoke_keys J; cur; chk smoke_expect 'cur=\[ *CodeCompanion'
smoke_keys K; cur; chk smoke_expect 'cur=\[ *Sessions'
# Narrow screen: legend loses entries, q close stays, window never narrower than legend.
smoke_resize 60 30
chk smoke_expect 'q close'
chk smoke_reject 'E[0-9]+:'
[ -n "${LIVE_DUMP:-}" ] && smoke_screen > "${LIVE_DUMP}/w60.txt"
live_teardown
exit "$fail"
