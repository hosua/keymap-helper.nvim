--- Highlight groups, linked with default=true so a theme or the user wins.
--- Re-applied on every open: NvChad's base46 swaps themes without firing
--- ColorScheme, which would otherwise leave the links cleared.
---
--- The muted groups (description, footer, intro) link to Comment, which many
--- dark themes set too dim to read on the float. When `ui.min_contrast` is
--- on and Comment's colour fails it against any background the group is drawn
--- on (the float, the scope and selected rows, the border row: see ON), they
--- get Comment's colour blended toward Normal's until it passes everywhere
--- (see contrast.lua).
local contrast = require "keymap-helper.contrast"

local M = {}

M.LINKS = {
  KeymapHelperSection = "Type",
  KeymapHelperGroup = "Title",
  -- Rows: the key stands out, its description stays muted.
  KeymapHelperMode = "Constant",
  KeymapHelperKey = "Special",
  KeymapHelperDesc = "Comment",
  KeymapHelperFooter = "Comment",
  KeymapHelperIntro = "Comment",
  -- "Modes" and "Keys" in the intro: apart from section, group and key colours.
  KeymapHelperIntroLabel = "Title",
  -- The row under the cursor, its description redrawn so it keeps contrast.
  KeymapHelperSelected = "CursorLine",
  KeymapHelperDescSelected = "Normal",
  -- Every row of the section or group whose header is selected.
  KeymapHelperScope = "CursorColumn",
  KeymapHelperHintBorder = "DiagnosticInfo",
}

--- The groups whose link target is Comment and that get the contrast fix.
M.MUTED = { "KeymapHelperDesc", "KeymapHelperFooter", "KeymapHelperIntro" }

--- Accent groups: the colour carries meaning (section arrow, group, mode, key),
--- so a failing one keeps its hue and is only blended toward Normal.
M.ACCENT =
  { "KeymapHelperSection", "KeymapHelperGroup", "KeymapHelperMode", "KeymapHelperKey", "KeymapHelperIntroLabel" }

--- The backgrounds a guarded group is drawn on ("Float" is the float's own
--- background): the float, the scope rows (CursorColumn) and the CursorLine row.
--- The footer legend (its text and the key chunks) is drawn on the border row,
--- which shows Normal.
local ROWS = { "Float", "CursorColumn", "CursorLine" }
local ON = {
  KeymapHelperFooter = { "Float", "Normal" },
  KeymapHelperKey = { "Float", "CursorColumn", "CursorLine", "Normal" },
}

-- fg we set per group on the last apply(): how a later apply() tells its own
-- definition from one the user or a theme made.
local applied = {}

local function hex(n)
  return n and ("#%06x"):format(n) or nil
end

local function get(name)
  return vim.api.nvim_get_hl(0, { name = name, link = false })
end

--- The colour the list's text sits on. The float uses NormalFloat (its winhl
--- only touches EndOfBuffer), then Normal; with neither (transparent theme)
--- the terminal is assumed black on dark and white on light.
--- @return string hex
function M.float_bg()
  return hex(get("NormalFloat").bg) or hex(get("Normal").bg) or (vim.o.background == "light" and "#ffffff" or "#000000")
end

--- Whether `name` is still the definition apply() would (re)write: undefined,
--- the default link, or exactly what we set last time.
local function ours(name, target)
  local def = vim.api.nvim_get_hl(0, { name = name, link = true })
  if next(def) == nil then
    return true
  end
  if def.link then
    return def.link == target
  end
  return applied[name] ~= nil and hex(def.fg) == applied[name]
end

--- The backgrounds `name` is drawn on that the theme defines.
local function backgrounds(name)
  local bgs = {}
  for _, g in ipairs(ON[name] or ROWS) do
    local bg = g == "Float" and M.float_bg() or hex(get(g).bg)
    if bg then
      bgs[#bgs + 1] = bg
    end
  end
  return bgs
end

--- The adjusted fg for guarded group `name` linked to `target`, or nil to keep
--- the plain link. Blends toward Normal's fg until every background passes.
local function guarded_fg(name, target)
  local min = require("keymap-helper.config").get().ui.min_contrast
  if type(min) ~= "number" or min <= 0 then
    return nil
  end
  local base = hex(get(target).fg)
  if not base then
    return nil
  end
  local normal = hex(get("Normal").fg) or (vim.o.background == "light" and "#000000" or "#ffffff")
  local fg, changed = contrast.ensure_all(base, backgrounds(name), normal, min)
  return changed and fg or nil
end

local guarded = {}
for _, n in ipairs(M.MUTED) do
  guarded[n] = true
end
for _, n in ipairs(M.ACCENT) do
  guarded[n] = true
end

--- Recompute on a theme switch, so a list that is already open follows it:
--- ColorScheme, and the User events base46/NvChad fire instead of it.
local function watch()
  local group = vim.api.nvim_create_augroup("KeymapHelperHighlights", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = M.apply })
  vim.api.nvim_create_autocmd(
    "User",
    { group = group, pattern = { "NvThemeReload", "Base46Reload" }, callback = M.apply }
  )
end

local watching = false

function M.apply()
  if not watching then
    watching = true
    watch()
  end
  for name, target in pairs(M.LINKS) do
    if not guarded[name] then
      vim.api.nvim_set_hl(0, name, { link = target, default = true })
    elseif ours(name, target) then
      local fg = guarded_fg(name, target)
      if fg then
        local def = get(target)
        def.bg, def.fg = nil, fg
        vim.api.nvim_set_hl(0, name, def)
        applied[name] = fg
      else
        applied[name] = nil
        vim.api.nvim_set_hl(0, name, { link = target })
      end
    end
  end
end

return M
