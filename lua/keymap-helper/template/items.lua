--- The layout of a mappings file as a flat list of items, in file order. The
--- template, the plain Lua file and the kh file are three spellings of the
--- same list, so this is the one place that knows how they correspond:
---
---   { t = "literal", text }                       Lua written as it stands
---   { t = "comment", lines }                      a standalone `-- ` comment
---   { t = "section", title, id?, subtitle?, header? }   a category header
---   { t = "map", entry }                          a map call (entry.comment / entry.trailing ride along)
---
--- Every item has `blank`: the blank lines above it. The template stores
--- `blank_before` only where it differs from `default_blank`, so a template
--- made by hand (or by version 1) spaces itself the way it always did.
local schema = require "keymap-helper.template.schema"

local M = {}

--- `\r\n` and a lone `\r` become `\n`, so headers are recognised and the output never mixes line endings.
--- @param text string
--- @return string
function M.lf(text)
  return (text:gsub("\r\n?", "\n"))
end

--- Does a map sit tight against its neighbour: no comment and one line.
local function tight(item)
  local e = item.entry
  return item.t == "map"
    and not (e.comment and e.comment ~= "")
    and not require("keymap-helper.template.generate").map_call(e):find("\n", 1, true)
end

--- Spacing when the template does not say: one-line maps with no comment
--- sit right under each other, everything else is set off by a blank line.
--- @param prev table|nil previous item
--- @param item table
--- @return integer
function M.default_blank(prev, item)
  if not prev then
    return 0
  end
  return (tight(prev) and tight(item)) and 0 or 1
end

--- The standalone-comment-above-a-map pair would read back as an attached comment.
local function keep_apart(prev, item)
  return prev and prev.t == "comment" and item.t == "map"
end

--- @param header table|nil category.header
--- @param title string
--- @param subtitle string|nil
--- @return string[] lines
function M.header_lines(header, title, subtitle)
  local lines
  if header and header.lines then
    lines = vim.deepcopy(header.lines)
  elseif header and header.style == "bracket" then
    lines = { "-- [" .. title .. "]" }
  else
    lines = M.box(title)
  end
  if subtitle and subtitle ~= "" and not (header and header.lines) then
    lines[#lines + 1] = "-- " .. subtitle
  end
  return lines
end

M.BOX_INNER = 75

--- The default header: a three-line box, `M.BOX_INNER` cells wide.
--- @param title string
--- @return string[]
function M.box(title)
  local pad = (" "):rep(math.max(0, M.BOX_INNER - 2 - vim.fn.strdisplaywidth(title)))
  return {
    "-- ┌" .. ("─"):rep(M.BOX_INNER) .. "┐",
    "-- │ " .. title .. pad .. " │",
    "-- └" .. ("─"):rep(M.BOX_INNER) .. "┘",
  }
end

--- The `header` field that reproduces `lines` for `title`, nil when the default box does.
--- @param lines string[] the header lines as they are in the file
--- @param title string
--- @return table|nil
function M.header_for(lines, title)
  if vim.deep_equal(lines, M.box(title)) then
    return nil
  end
  if #lines == 1 and lines[1] == "-- [" .. title .. "]" then
    return { style = "bracket" }
  end
  return { lines = vim.deepcopy(lines) }
end

--- Plain `-- text` lines of a comment, without the prefix; nil when any line
--- is something else (a block comment, `--text`, indentation, `-- ` alone).
--- @param text string
--- @return string[]|nil
function M.comment_lines(text)
  local out = {}
  for _, line in ipairs(vim.split(text, "\n", { plain = true })) do
    if line == "--" then
      out[#out + 1] = ""
    elseif line:match "^%-%- [^\n]" then
      out[#out + 1] = line:sub(4)
    else
      return nil
    end
  end
  return out
end

--- @param lines string[]
--- @return string
function M.comment_text(lines)
  return table.concat(
    vim.tbl_map(function(l)
      return l == "" and "--" or "-- " .. l
    end, lines),
    "\n"
  )
end

--- Items of a template, in file order, with `blank` resolved.
--- @param tpl table valid, normalized
--- @return table[]
function M.from_template(tpl)
  local cats = {}
  for _, c in ipairs(tpl.categories) do
    cats[c.id] = c
  end
  local items = {}
  for i, chunk in ipairs(tpl.preamble) do
    items[#items + 1] = { t = "literal", text = chunk, blank_before = tpl.preamble_blank and tpl.preamble_blank[i] }
  end
  local current
  for _, e in ipairs(tpl.entries) do
    if e.category ~= current then
      local first = current == nil
      current = e.category
      local c = cats[current]
      if not (first and c.header and c.header.style == "none") then
        items[#items + 1] = {
          t = "section",
          id = c.id,
          title = c.title,
          subtitle = c.subtitle,
          header = c.header,
          blank_before = c.blank_before,
        }
      end
    end
    if e.kind == "raw" then
      items[#items + 1] = { t = "literal", text = e.text, blank_before = e.blank_before }
    elseif e.kind == "comment" then
      items[#items + 1] = { t = "comment", lines = e.lines, blank_before = e.blank_before }
    else
      items[#items + 1] = { t = "map", entry = e, blank_before = e.blank_before }
    end
  end
  local prev
  for _, it in ipairs(items) do
    it.blank = it.blank_before
    if it.blank == nil then
      it.blank = M.default_blank(prev, it)
    end
    if keep_apart(prev, it) then
      it.blank = math.max(it.blank, 1)
    end
    prev = it
  end
  return items
end

--- @class KeymapHelperItemsOpts
--- @field target string|nil
--- @field drop_headers boolean|nil

--- A template from items. `blank_before` is kept only where it differs from
--- the default spacing, so imports of tidy files stay free of it.
--- @param items table[] each with `blank`
--- @param opts KeymapHelperItemsOpts|nil
--- @return table template
function M.to_template(items, opts)
  opts = opts or {}
  local tpl = schema.new(opts.target)
  local by_title, by_id, current, n = {}, { [schema.UNCATEGORIZED] = tpl.categories[1] }, schema.UNCATEGORIZED, 0
  local preamble_open = true
  local blanks, any_blank = {}, false
  local prev -- the previous item as the generator will lay it out

  local function next_id()
    n = n + 1
    return ("e%03d"):format(n)
  end

  --- Blank lines worth storing for `item` placed after `prev`: nil when the default says the same.
  local function stored(item)
    local want = item.blank
    local default = M.default_blank(prev, item)
    if keep_apart(prev, item) then
      default = math.max(default, 1)
    end
    return want ~= default and want or nil
  end

  for _, it in ipairs(items) do
    if it.t == "section" then
      if not opts.drop_headers then
        preamble_open = false
        local id = it.id or by_title[it.title]
        local cat = id and by_id[id]
        if not cat then
          id = id or schema.slug(it.title)
          if by_id[id] then
            id = id .. "-" .. (#tpl.categories + 1)
          end
          cat = { id = id, title = it.title, subtitle = it.subtitle, header = it.header }
          tpl.categories[#tpl.categories + 1] = cat
          by_id[id] = cat
          cat.blank_before = stored(it)
        end
        by_title[it.title] = cat.id
        current = cat.id
        prev = it
      end
    else
      local probe = it
      if it.t == "map" then
        probe = { t = "map", entry = it.entry, blank = it.blank }
      end
      local blank_before = stored(probe)
      if it.t == "comment" and preamble_open then
        -- Nothing in the template can hold a comment before the first map or
        -- header, so it is written back as Lua.
        it = { t = "literal", text = M.comment_text(it.lines), blank = it.blank }
      end
      if it.t == "literal" and preamble_open then
        tpl.preamble[#tpl.preamble + 1] = it.text
        blanks[#tpl.preamble] = it.blank
        local default = (#tpl.preamble == 1) and 0 or 1
        any_blank = any_blank or it.blank ~= default
      elseif it.t == "literal" then
        tpl.entries[#tpl.entries + 1] =
          { id = next_id(), kind = "raw", category = current, text = it.text, blank_before = blank_before }
      elseif it.t == "comment" then
        tpl.entries[#tpl.entries + 1] =
          { id = next_id(), kind = "comment", category = current, lines = it.lines, blank_before = blank_before }
      else
        preamble_open = false
        local e = it.entry
        e.id, e.category, e.blank_before = next_id(), current, blank_before
        tpl.entries[#tpl.entries + 1] = e
      end
      -- what the generator will lay out next to what follows
      prev = it.t == "map" and { t = "map", entry = it.entry } or it
    end
  end
  if any_blank then
    tpl.preamble_blank = blanks
  end
  return tpl
end

return M
