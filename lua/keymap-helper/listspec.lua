--- The keymap list as `opentui.ui.list` data. Pure: the analysed state (sections of groups of
--- rows) and the fold view in, one plain spec table out. No windows, no callbacks: `ui/core.lua`
--- adds those, so the shape can be tested on tables and rendered by the host without Neovim.
---
--- Mapping (see design/docs/plugins/keymap-helper.md):
---   section            -> one list section, id "s<id>", title "Title  ·  subtitle"
---   group title        -> a row of kind "group" (the core has no groups yet; see DECISIONS.md)
---   keymap row         -> a row with `mode`, `lhs` and `label`, kind "map", `data` = its location
---   state.intro        -> `intro` lines (plain text; the core wraps and styles them later)
local keydisplay = require "keymap-helper.keydisplay"

local M = {}

M.ID = "keymap-helper.list"

--- Keys the list adds to the core's standard navigation.
--- @type { key: string, desc: string, action: string, priority: integer }[]
M.KEYS = {
  { key = "d", desc = "dups", action = "dups", priority = 2 },
}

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

--- Rows of one section.
--- @param locs table<string, KeymapHelperLocation>|nil
--- @param section KeymapHelperSectionState
--- @param only table<string, boolean>|nil keep only these row ids (the duplicates filter)
--- @return table[]
local function rows_of(locs, section, only)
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
      if group.title then
        table.insert(out, {
          id = ("%s:%d:title"):format(M.section_id(section.id), g),
          label = group.title,
          hl = "section",
          kind = "group",
        })
      end
      vim.list_extend(out, rows)
    end
  end
  return out
end

--- @param state KeymapHelperState
--- @param view KeymapHelperView|nil fold state; nil = each section's own `collapsed`
--- @param opts { title: string|nil, columns: "auto"|1|2|nil, only: table<string, boolean>|nil }|nil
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
    local title = section.title
    if section.subtitle then
      title = title .. "  ·  " .. section.subtitle
    end
    sections[#sections + 1] = {
      id = M.section_id(section.id),
      title = title,
      collapsed = folded(section.id, section.collapsed),
      rows = rows_of(state.locs, section, opts.only),
    }
  end

  local spec = {
    id = M.ID,
    title = opts.title,
    columns = opts.columns or "auto",
    search = true,
    sections = sections,
    keys = vim.deepcopy(M.KEYS),
  }
  if state.intro then
    spec.intro = vim.deepcopy(state.intro.lines)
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
