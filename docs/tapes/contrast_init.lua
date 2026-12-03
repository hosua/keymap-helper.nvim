-- Hermetic init for docs/tapes/contrast.tape: a dark theme whose Comment is too dim
-- (contrast about 2:1 on the float), the repo on the runtimepath, the fixture mappings.
-- KMH_CONTRAST=off turns the guard off (the "before" frame).
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h:h")
vim.opt.runtimepath:prepend(root)
dofile(root .. "/tests/deps.lua").setup(root)
vim.g.mapleader = " "
vim.o.termguicolors = true
vim.o.background = "dark"
local set = vim.api.nvim_set_hl
set(0, "Normal", { fg = "#bfc6d4", bg = "#191828" })
set(0, "NormalFloat", { fg = "#bfc6d4", bg = "#191828" })
set(0, "Comment", { fg = "#4e4d5d", italic = true })
set(0, "Special", { fg = "#8cf8f7" })
set(0, "Title", { fg = "#f5c2e7", bold = true })
set(0, "Type", { fg = "#f9e2af" })
set(0, "Constant", { fg = "#fab387" })
set(0, "CursorLine", { bg = "#2a2940" })
set(0, "CursorColumn", { bg = "#222136" })
vim.cmd "runtime plugin/keymap-helper.lua"
vim.keymap.set("n", ";", ":", { desc = "CMD enter command mode" })
vim.keymap.set({ "n", "x" }, "<leader>gb", "<cmd>echo 1<cr>", { desc = "git blame line" })
vim.keymap.set("n", "<leader>zz", "<cmd>echo 'z'<cr>", { desc = "unclaimed example map" })
require("keymap-helper").setup {
  sections = {
    { title = "Custom", subtitle = "fixture", files = { root .. "/tests/fixtures/mappings.lua" }, group_by = "header" },
  },
  hint = { enabled = false },
  ui = { min_contrast = vim.env.KMH_CONTRAST ~= "off" and 4.5 or false },
}
