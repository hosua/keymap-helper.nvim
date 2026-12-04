.PHONY: test integration smoke fmt check tui-test

# Every target runs against a throwaway XDG tree: no user config or plugins on
# the runtimepath (so CI and local runs see the same thing), and a bug can
# never touch real user data.
XDG_TMP = tmp=$$(mktemp -d) && \
  XDG_CONFIG_HOME=$$tmp/config XDG_DATA_HOME=$$tmp/data XDG_STATE_HOME=$$tmp/state XDG_CACHE_HOME=$$tmp/cache

test:
	@$(XDG_TMP) nvim --headless -u NONE -l tests/run.lua spec; rc=$$?; rm -rf $$tmp; exit $$rc
	@$(MAKE) --no-print-directory tui-test

# The terminal UI (tui/) is an app for the opentui.nvim binary; its typecheck and tests resolve
# `opentui-nvim` to that checkout's TypeScript library. Found the way lazy.nvim's dev resolver
# finds plugins. tui-test.mk links tui/.opentui and tui/node_modules into it: nothing is installed here. Not found: say so and skip, so `make test` still passes on a box without it.
# $(OPENTUI_DIR), when set, is the checkout directory: the variable tests/deps.lua reads too.
OPENTUI_TSCONFIG := $(firstword $(wildcard $(OPENTUI_DIR)/ts/tsconfig.plugin.json \
  $(HOME)/dev/hosua/nvim/submodules/opentui.nvim/ts/tsconfig.plugin.json \
  $(HOME)/dev/hosua/opentui.nvim/ts/tsconfig.plugin.json $(HOME)/dev/opentui.nvim/ts/tsconfig.plugin.json))
TUI_DIR := tui

ifeq ($(strip $(OPENTUI_TSCONFIG)),)
tui-test:
	@echo "tui-test: opentui.nvim not found (looked in ~/dev/hosua/nvim/submodules, ~/dev/hosua, ~/dev; set OPENTUI_DIR=<checkout>), skipping the terminal UI tests"
else
include $(dir $(OPENTUI_TSCONFIG))../scripts/tui-test.mk
endif

integration:
	@$(XDG_TMP) nvim --headless -u NONE -l tests/run.lua integration; rc=$$?; rm -rf $$tmp; exit $$rc

smoke:
	@for t in tests/smoke/*_smoke.sh; do [ -e "$$t" ] || continue; echo "== $$t"; bash "$$t" || exit 1; done

fmt:
	stylua .

check:
	stylua --check .
