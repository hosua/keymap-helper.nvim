-- A KeymapHelperState with the shapes the list has to draw: titled groups, a group-less section,
-- a folded section, long descriptions, multibyte keys, several modes on one row, and the intro.
local function rows(list)
  local out = {}
  for _, r in ipairs(list) do
    out[#out + 1] = { modes = r[1], lhs = r[2], desc = r[3], loc = r[4] }
  end
  return out
end

return function()
  local state = {
    sections = {
      {
        id = 1,
        title = "Custom",
        subtitle = "lua/mappings.lua",
        count = 9,
        collapsed = false,
        groups = {
          {
            title = "General",
            rows = rows {
              { "n", ";", "enter command mode" },
              { "n,x", "<leader>q", "quit the window, or the editor when it is the last one" },
              { "n", "<leader><CR>", "clear search highlight" },
              { "n", "<C-s>", "save the file" },
            },
          },
          {
            title = "Splits",
            rows = rows {
              { "n", "<leader>sv", "split vertically" },
              { "n", "<leader>sh", "split horizontally" },
              { "n", "<A-h>", "focus the left split" },
            },
          },
          {
            title = "Git",
            rows = rows {
              { "n", "<leader>gb", "blame the current line" },
              { "n", "<leader>gd", "diff against HEAD" },
            },
          },
        },
      },
      {
        id = 2,
        title = "Plugins",
        subtitle = "set by plugins",
        count = 6,
        collapsed = false,
        groups = {
          {
            title = "Telescope",
            rows = rows {
              { "n", "<leader>ff", "find files" },
              { "n", "<leader>fg", "live grep" },
              { "n", "<leader>fb", "buffers" },
            },
          },
          {
            title = "Sessions",
            rows = rows {
              { "n", "<leader>ss", "save session" },
              { "n", "<leader>sr", "restore session" },
              { "n", "<leader>sd", "delete a session and every file it remembered" },
            },
          },
        },
      },
      {
        id = 3,
        title = "Default",
        subtitle = "everything else with a description",
        count = 5,
        collapsed = true,
        groups = {
          {
            rows = rows {
              { "n", "Y", "yank to end of line" },
              { "n", "gx", "open the link under the cursor" },
              { "n,x", "<Space>", "move right" },
              { "i", "<C-w>", "delete the word before the cursor" },
              { "n", "<leader>gb", "duplicate of the custom blame map" },
            },
          },
        },
      },
    },
  }
  state.intro = require("keymap-helper.intro").build(" ", ",")
  state.intro_collapsed = false
  return state
end
