--- The keys bound inside the list. float.lua binds from this table and the
--- bottom-border legend is generated from it, so the legend can never name a
--- key that is not bound, and a bound key is never missing from it (except
--- when the editor is too narrow, then the least important entries drop).
--- Not configurable on purpose.
local M = {}

--- @class KeymapHelperListKey
--- @field keys string[] every key that triggers it
--- @field label string legend wording
--- @field desc string mapping desc
--- @field priority integer 0 = never dropped; higher drops first
--- @field short integer|nil how many keys the compact legend shows (default 1)
--- @field bind boolean|nil false = not a keymap (the mouse click is bound in float.lua)

--- Legend order is the order of ORDER; the table is keyed by action name.
--- @type table<string, KeymapHelperListKey>
M.ACTIONS = {
  move = {
    keys = { "j", "k", "<Down>", "<Up>" },
    label = "move",
    desc = "next / previous row",
    priority = 1,
    short = 2,
  },
  toggle = { keys = { "<CR>", "za", "<Tab>" }, label = "toggle", desc = "toggle section", priority = 2 },
  header = {
    keys = { "J", "K", "<S-Down>", "<S-Up>", "<C-d>", "<C-u>" },
    label = "header",
    desc = "next / previous header",
    priority = 3,
    short = 2,
  },
  open = { keys = { "l" }, label = "open", desc = "open section", priority = 5 },
  close = { keys = { "h" }, label = "close", desc = "close section", priority = 5 },
  open_all = { keys = { "zR" }, label = "open all", desc = "open all sections", priority = 6 },
  close_all = { keys = { "zM" }, label = "close all", desc = "close all sections", priority = 6 },
  ends = { keys = { "gg", "G" }, label = "ends", desc = "first / last row", priority = 7, short = 2 },
  click = { keys = { "<LeftMouse>" }, label = "toggle", desc = "toggle section / click", priority = 8, bind = false },
  quit = { keys = { "q" }, label = "close", desc = "close keymap list", priority = 0 },
}

M.ORDER = { "move", "toggle", "header", "open", "close", "open_all", "close_all", "ends", "click", "quit" }

--- Icons for the legend; keys not listed show as written.
local ICONS = {
  ["<CR>"] = "⏎",
  ["<Tab>"] = "⇥",
  ["<Down>"] = "↓",
  ["<Up>"] = "↑",
  ["<S-Down>"] = "⇧↓",
  ["<S-Up>"] = "⇧↑",
  ["<C-d>"] = "^d",
  ["<C-u>"] = "^u",
  ["<LeftMouse>"] = "click",
}

--- @param key string
--- @return string
function M.icon(key)
  return ICONS[key] or key
end

--- @class KeymapHelperLegendEntry
--- @field key string shown key text, aliases joined with "/"
--- @field desc string
--- @field keys string[] the real keys behind it
--- @field priority integer

local function entries(compact)
  local out = {}
  for _, name in ipairs(M.ORDER) do
    local a = M.ACTIONS[name]
    local shown = {}
    for i, k in ipairs(a.keys) do
      if not compact or i <= (a.short or 1) then
        shown[#shown + 1] = k
      end
    end
    local icons = vim.tbl_map(M.icon, shown)
    out[#out + 1] = { key = table.concat(icons, "/"), desc = a.label, keys = shown, priority = a.priority }
  end
  return out
end

--- Minimum popup.nvim: the first release with `popup.legend.footer`.
M.MIN_POPUP = "popup.nvim >= e078ff7 (needs popup.legend.footer)"

--- Whether the installed popup.nvim has what the legend needs.
--- @return boolean ok, string|nil message
function M.supported()
  local ok, legend = pcall(require, "popup.legend")
  if ok and type(legend) == "table" and type(legend.footer) == "function" then
    return true
  end
  return false, "keymap-helper: popup.nvim is too old, update it (needs legend.footer, " .. M.MIN_POPUP .. ")"
end

local function width_of(list)
  local _, w = require("popup.legend").footer(list)
  return w
end

--- The entries to show in a legend at most `max_width` cells wide: every key
--- when it fits, else one or two keys per action, else the least important
--- entries dropped. `q close` always stays.
--- @param max_width integer|nil
--- @return KeymapHelperLegendEntry[]
function M.legend(max_width)
  max_width = max_width or math.huge
  local full = entries(false)
  if width_of(full) <= max_width then
    return full
  end
  local list = entries(true)
  while width_of(list) > max_width do
    local drop, worst = nil, 0
    for i, e in ipairs(list) do
      if e.priority > worst then
        drop, worst = i, e.priority
      end
    end
    if not drop then
      break
    end
    table.remove(list, drop)
  end
  return list
end

--- Footer chunks for nvim_open_win and the width they need.
--- @param max_width integer|nil
--- @return table[] chunks, integer width, KeymapHelperLegendEntry[] entries
function M.footer(max_width)
  local list = M.legend(max_width)
  local chunks, width =
    require("popup.legend").footer(list, { key_hl = "KeymapHelperKey", desc_hl = "KeymapHelperFooter" })
  return chunks, width, list
end

return M
