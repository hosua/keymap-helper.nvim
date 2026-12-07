#!/usr/bin/env bash
# Live check of `:KeymapHelper edit` on the CORE path (ui.app) with THIS checkout, on a copy of
# the config repo: import, open the editor, the window title and border legend, `]c` jumps to a
# conflict, q closes. Nothing is written to the real config or its data.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=tests/live/core_lib.sh
source "$HERE/core_lib.sh"
fail=0
chk() { "$@" || fail=1; }
live_nvim 170 48
live_wait_nvim
cmd 'KeymapHelper import' 2
cmd 'KeymapHelper generate!' 2
smoke_keys ':lua vim.g.kh_core = require("keymap-helper.tui").core_app_available()' Enter
smoke_keys ':KeymapHelper edit' Enter
live_wait_screen '[0-9]+ overrides?' 40
chk smoke_expect 'keymap-helper edit'
chk smoke_expect 'Categories'
chk smoke_expect '[0-9]+ overrides?'
chk smoke_expect 'w save'
chk smoke_expect 'u .?r'
chk smoke_reject 'E[0-9]+:'
smoke_type ']c'
chk smoke_expect 'conflict 1/'
smoke_type q
sleep 2
chk smoke_reject 'Categories'
live_teardown
exit $fail
