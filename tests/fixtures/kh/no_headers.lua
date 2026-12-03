require "x"
local map = vim.keymap.set
map("n", "a", "b")
map("n", "c", "d", { silent = true })
