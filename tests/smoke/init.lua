-- Minimal config for tmux smoke tests: this checkout on the rtp, a leader,
-- a few mappings, and a section that scans the fixture file. <leader>km is
-- NOT mapped here: plugin/keymap-helper.lua installs it, so the list and hint
-- smokes exercise the default key.
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h:h")
vim.opt.runtimepath:prepend(root)
dofile(root .. "/tests/deps.lua").setup(root)
vim.g.mapleader = " "
vim.cmd "runtime plugin/keymap-helper.lua"

local map = vim.keymap.set
map("n", ";", ":", { desc = "CMD enter command mode" })
map({ "n", "x" }, "<leader>gb", "<cmd>echo 1<cr>", { desc = "git blame line" })
map("i", "jk", "<ESC>")
map("n", "<leader>zz", "<cmd>echo 'z'<cr>", { desc = "unclaimed smoke map" })

require("keymap-helper").setup {
  sections = {
    { title = "Custom", subtitle = "fixture", files = { root .. "/tests/fixtures/mappings.lua" }, group_by = "header" },
    { title = "Default", rest = true, collapsed = true },
  },
  hint = { timeout_ms = 60000 },
  -- these smokes assert the built-in renderer's chrome (⏎ toggle, its legend); the core's list is
  -- covered by tests/live/list_core.sh and the frame parity spec
  window = { backend = "legacy" },
}
