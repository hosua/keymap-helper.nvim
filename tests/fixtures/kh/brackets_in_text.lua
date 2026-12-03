local map = vim.keymap.set

-- [General]

-- a comment with ]] inside it and a ]=] too
map("n", "a", "b")

local t = [==[ x ]] y ]==]
map("n", "c", "d")
