--- The keymap list as `opentui.ui.list` data. Pure: the analysed state (sections of groups of
--- rows) and the fold view in, one plain spec table out. No windows, no callbacks: `ui/core.lua`
--- adds those, so the shape can be tested on tables and rendered by the host without Neovim.
---
--- Mapping (see design/docs/plugins/keymap-helper.md):
---   section            -> one list section, id "s<id>", title + subtitle (`section_style = "inline"`)
---   group              -> a core group (titled run of rows; title nil when the run has none)
---   keymap row         -> a row with `mode`, `lhs` and `label`, kind "map", `data` = its location
---   state.intro        -> styled `intro` lines, `intro_title`, `intro_collapsed`
local keydisplay = require "keymap-helper.keydisplay"

local M = {}

M.ID = "keymap-helper.list"

--- Keys the list adds to the core's standard navigation.
--- @type { key: string, desc: string, action: string, priority: integer }[]
M.KEYS = {
  { key = "d", desc = "dups", action = "dups", priority = 2 },
}

--- `"filter"` when the installed core narrows the list as you type (`features.search_filter`:
--- `/` shows a query line, a match count and "No matches"), else plain `true` (jump).
--- @param features table<string, boolean>|nil defaults to the installed core's
--- @return true|"filter"
function M.search_mode(features)
  if features == nil then
    local ok, ui = pcall(require, "opentui.ui")
    features = ok and type(ui) == "table" and ui.features or nil
  end
  return features and features.search_filter and "filter" or true
end

--- Section id the core sees for a state section.
--- @param id integer|string
--- @return string
function M.section_id(id)
  return "s" .. tostring(id)
end

--- Row id of a keymap row: stable across folds and filters.
--- @param sec integer|string
--- @param grp integer
--- @param i integer
--- @return string
function M.row_id(sec, grp, i)
  return ("%s:%d:%d"):format(M.section_id(sec), grp, i)
end

--- The key a row is found by when looking for duplicates: same mode letters + lhs.
local function dup_keys(row)
  local out = {}
  for mode in row.modes:gmatch "[^,]+" do
    out[#out + 1] = mode .. "\0" .. row.lhs
  end
  return out
end

--- Which rows show the same key in the same mode more than once, across every section
--- (a plugin default overridden by the config, the same map twice).
--- @param state KeymapHelperState
--- @return table<string, boolean> set of row ids
function M.duplicates(state)
  local seen, ids = {}, {}
  for _, section in ipairs(state.sections) do
    for g, group in ipairs(section.groups) do
      for i, row in ipairs(group.rows) do
        local id = M.row_id(section.id, g, i)
        for _, k in ipairs(dup_keys(row)) do
          seen[k] = seen[k] or {}
          table.insert(seen[k], id)
        end
      end
    end
  end
  for _, list in pairs(seen) do
    if #list > 1 then
      for _, id in ipairs(list) do
        ids[id] = true
      end
    end
  end
  return ids
end

--- Where a row's map is written: the first of its modes that has a recorded location.
--- @param locs table<string, KeymapHelperLocation>|nil
--- @param row KeymapHelperRow
--- @return KeymapHelperLocation|nil
local function loc_of(locs, row)
  for mode in row.modes:gmatch "[^,]+" do
    local loc = locs and locs[mode .. row.lhs]
    if loc then
      return loc
    end
  end
end

--- Groups of one section, as `ui.list` groups (titled runs of rows; a group-less run has no title).
--- @param locs table<string, KeymapHelperLocation>|nil
--- @param section KeymapHelperSectionState
--- @param only table<string, boolean>|nil keep only these row ids (the duplicates filter)
--- @return table[]
local function groups_of(locs, section, only)
  local out = {}
  for g, group in ipairs(section.groups) do
    local rows = {}
    for i, row in ipairs(group.rows) do
      local id = M.row_id(section.id, g, i)
      if not only or only[id] then
        rows[#rows + 1] = {
          id = id,
          mode = row.modes,
          lhs = keydisplay.lhs(row.lhs),
          label = row.desc or "",
          kind = "map",
          data = { lhs = row.lhs, modes = row.modes, loc = loc_of(locs, row) },
        }
      end
    end
    if #rows > 0 then
      out[#out + 1] = { id = ("%s:g%d"):format(M.section_id(section.id), g), title = group.title, rows = rows }
    end
  end
  return out
end

--- The intro's highlight groups as the core's tokens.
local INTRO_TOKEN = {
  KeymapHelperIntroLabel = "section",
  KeymapHelperKey = "key",
  KeymapHelperMode = "mode",
  KeymapHelperIntro = "desc",
}

--- The intro as styled lines that wrap at their separators.
--- @param intro KeymapHelperIntro
--- @return table[]
local function intro_lines(intro)
  local out = {}
  for _, row in ipairs(intro.rows) do
    local segs = {}
    for _, seg in ipairs(row[1]) do
      segs[#segs + 1] = { seg[1], INTRO_TOKEN[seg[2] or "KeymapHelperIntro"] or "desc", seg[3] or nil }
    end
    out[#out + 1] = { segs = segs, hang = row.hang }
  end
  return out
end

--- Defaults for the layout fields the core takes (the old renderer's constants).
M.LAYOUT = { mode = 5, lhs_max = 22, label_min = 24, max_width = 96 }

--- @param state KeymapHelperState
--- @param view KeymapHelperView|nil fold state; nil = each section's own `collapsed`
--- @param opts { title: string|nil, columns: "auto"|1|2|nil, only: table<string, boolean>|nil, max_width: integer|nil }|nil
--- @return table spec a `ui.list` spec without callbacks
function M.build(state, view, opts)
  opts = opts or {}
  local function folded(id, own)
    if view and view.collapsed[id] ~= nil then
      return view.collapsed[id]
    end
    return own == true
  end

  local sections = {}
  for _, section in ipairs(state.sections) do
    sections[#sections + 1] = {
      id = M.section_id(section.id),
      title = section.title,
      subtitle = section.subtitle,
      collapsed = folded(section.id, section.collapsed),
      groups = groups_of(state.locs, section, opts.only),
    }
  end

  local spec = {
    id = M.ID,
    title = opts.title and vim.trim(opts.title) or nil, -- the core pads the title with one space each side
    columns = opts.columns or "auto",
    search = M.search_mode(opts.features),
    section_style = "inline",
    row_columns = { mode = M.LAYOUT.mode, lhs_max = M.LAYOUT.lhs_max },
    label_min = M.LAYOUT.label_min,
    max_width = opts.max_width or M.LAYOUT.max_width,
    select_desc = "jump",
    sections = sections,
    keys = vim.deepcopy(M.KEYS),
  }
  if state.intro then
    spec.intro = intro_lines(state.intro)
    spec.intro_title = state.intro.title
    spec.intro_collapsed = folded("intro", state.intro_collapsed)
  end
  return spec
end

--- The row `data` the core hands back for a row id, looked up in the state (rows carry it
--- already; this is for tests and for the duplicates filter).
--- @param state KeymapHelperState
--- @param id string
--- @return KeymapHelperRow|nil
function M.find(state, id)
  for _, section in ipairs(state.sections) do
    for g, group in ipairs(section.groups) do
      for i, row in ipairs(group.rows) do
        if M.row_id(section.id, g, i) == id then
          return row
        end
      end
    end
  end
end

return M
