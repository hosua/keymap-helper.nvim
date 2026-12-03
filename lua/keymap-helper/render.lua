--- Pure renderer: state + view + width options in, buffer lines, highlight
--- spans, hit regions and selectable rows out.
---
--- Spans and regions use 0-based rows and byte columns (what extmarks and
--- getmousepos() use), so the window layer applies them without converting.
--- The list is laid out as one column, or two when there is room: the intro
--- stays full width on top, then whole sections and groups are dealt into a
--- left and a right column (see keymap-helper.layout). Reading order is
--- always the one-column order, which is the order of `sel`.
local keydisplay = require "keymap-helper.keydisplay"
local layout = require "keymap-helper.layout"

local M = {}

M.ROW_INDENT = 4
M.MODE_WIDTH = 5
M.LHS_MAX = 22
M.CHEVRON_OPEN = "▾"
M.CHEVRON_CLOSED = "▸"

local dw = vim.fn.strdisplaywidth

--- @class KeymapHelperSpan
--- @field row integer
--- @field col_start integer
--- @field col_end integer
--- @field hl string

--- @class KeymapHelperRegion
--- @field row integer
--- @field col_start integer
--- @field col_end integer
--- @field kind string
--- @field id integer|string

--- One place the cursor can stop (see keymap-helper.nav).
--- @class KeymapHelperEntry
--- @field kind "section"|"group"|"row"
--- @field header boolean section header or group title
--- @field sec integer|string owning section id ("intro" for the intro)
--- @field grp integer|nil group index inside the section
--- @field row integer
--- @field col integer first byte column of the cell
--- @field col_end integer end of the cell (exclusive)
--- @field desc_start integer|nil byte column of a row's description
--- @field desc_end integer|nil
--- @field scope { row: integer, col_start: integer, col_end: integer }[] cells lit while a header is selected

--- @class KeymapHelperRender
--- @field lines string[]
--- @field spans KeymapHelperSpan[]
--- @field regions KeymapHelperRegion[]
--- @field sel KeymapHelperEntry[]
--- @field width integer
--- @field ncols integer
--- @field col_width integer

--- Pad to a display width, so multibyte keys keep the columns straight.
local function pad(text, width)
  return text .. (" "):rep(math.max(0, width - dw(text)))
end

--- Cut to `width` cells with an ellipsis.
local function fit(text, width)
  if dw(text) <= width then
    return text
  end
  local n = vim.fn.strchars(text)
  local cut = text
  while n > 0 and dw(cut) > width - 1 do
    n = n - 1
    cut = vim.fn.strcharpart(text, 0, n)
  end
  return cut .. "…"
end

--- A line of the list before layout. `spans` are { c0, c1, hl } in bytes of `text`.
local function cell(kind, text, spans, meta)
  return vim.tbl_extend("force", { kind = kind, text = text, spans = spans or {} }, meta or {})
end

--- Clip a cell to `width` cells, keeping its spans inside the text.
local function clip(c, width)
  if dw(c.text) <= width then
    return c.text, c.spans
  end
  local text = fit(c.text, width)
  local keep = #text - #"…"
  local spans = {}
  for _, s in ipairs(c.spans) do
    if s.c0 < keep then
      spans[#spans + 1] = { c0 = s.c0, c1 = (s.c1 >= #c.text) and #text or math.min(s.c1, keep), hl = s.hl }
    end
  end
  return text, spans
end

--- @param state KeymapHelperState
--- @param view KeymapHelperView|nil fold state; nil = each section's own `collapsed`
--- @param opts { avail: integer|nil, columns: "auto"|1|2|nil, max_width: integer|nil, min_width: integer|nil }|nil
---   avail: widest window allowed; max_width: cap of one column; min_width: the legend's width
--- @return KeymapHelperRender
function M.render(state, view, opts)
  opts = opts or {}
  local function folded_of(id, own)
    if view and view.collapsed[id] ~= nil then
      return view.collapsed[id]
    end
    return own
  end

  -- LHS column: as wide as the longest displayed key that is on screen.
  local lhs_w = 3
  for _, section in ipairs(state.sections) do
    if not folded_of(section.id, section.collapsed) then
      for _, group in ipairs(section.groups) do
        for _, row in ipairs(group.rows) do
          lhs_w = math.max(lhs_w, dw(keydisplay.lhs(row.lhs)))
        end
      end
    end
  end
  lhs_w = math.min(lhs_w, M.LHS_MAX)

  local function row_cell(row, sec, grp)
    local modes = pad(row.modes, M.MODE_WIDTH)
    local lhs = fit(keydisplay.lhs(row.lhs), lhs_w)
    local lhs_padded = pad(lhs, lhs_w)
    local text = (" "):rep(M.ROW_INDENT) .. modes .. " " .. lhs_padded .. " " .. row.desc
    local key_start = M.ROW_INDENT + #modes + 1
    local desc_start = key_start + #lhs_padded + 1
    local spans = {
      { c0 = M.ROW_INDENT, c1 = M.ROW_INDENT + #row.modes, hl = "KeymapHelperMode" },
      { c0 = key_start, c1 = key_start + #lhs, hl = "KeymapHelperKey" },
    }
    if row.desc ~= "" then
      spans[#spans + 1] = { c0 = desc_start, c1 = #text, hl = "KeymapHelperDesc" }
    end
    return cell("row", text, spans, {
      sec = sec,
      grp = grp,
      entry = { kind = "row", header = false, sec = sec, grp = grp, desc_start = desc_start },
    })
  end

  local function header_cell(kind, text, hl, sec, grp)
    return cell(kind, text, { { c0 = 0, c1 = #text, hl = hl } }, {
      sec = sec,
      grp = grp,
      entry = { kind = kind, header = true, sec = sec, grp = grp },
    })
  end

  local function blank(sec, grp)
    return cell("blank", "", nil, { sec = sec, grp = grp })
  end

  -- Intro: full width, folds like a section (id "intro"). Its text wraps to
  -- the window width (state.intro.rows), so it is built again once that is known.
  local intro_folded = state.intro and folded_of("intro", state.intro_collapsed == true)
  local function make_top(wrap_width)
    local top = {}
    if not state.intro then
      return top
    end
    top[#top + 1] = header_cell(
      "section",
      ("  %s %s"):format(intro_folded and M.CHEVRON_CLOSED or M.CHEVRON_OPEN, state.intro.title),
      "KeymapHelperSection",
      "intro"
    )
    top[1].region = "intro"
    if not intro_folded then
      local lines, ispans = state.intro.lines, state.intro.spans or {}
      if wrap_width and state.intro.rows then
        lines, ispans = require("keymap-helper.intro").wrap(state.intro.rows, wrap_width)
      end
      local by_row = {}
      for _, sp in ipairs(ispans) do
        by_row[sp.row] = by_row[sp.row] or {}
        table.insert(by_row[sp.row], { c0 = sp.col_start, c1 = sp.col_end, hl = sp.hl })
      end
      for i, line in ipairs(lines) do
        local spans = by_row[i - 1]
        if not spans and line ~= "" then
          spans = { { c0 = 0, c1 = #line, hl = "KeymapHelperIntro" } }
        end
        top[#top + 1] = cell(line == "" and "blank" or "text", line, spans, { sec = "intro" })
      end
    end
    top[#top + 1] = blank()
    return top
  end
  local top = make_top(nil)

  -- Blocks: what may move to the other column whole.
  local blocks = {}
  for i, section in ipairs(state.sections) do
    local folded = folded_of(section.id, section.collapsed)
    local title = ("  %s %s (%d)"):format(folded and M.CHEVRON_CLOSED or M.CHEVRON_OPEN, section.title, section.count)
    local head = header_cell(
      "section",
      section.subtitle and (title .. "  ·  " .. section.subtitle) or title,
      "KeymapHelperSection",
      section.id
    )
    head.region = section.id
    local block = { cells = {}, lead_blank = i > 1 }
    if i > 1 then
      block.cells[1] = blank()
    end
    table.insert(block.cells, head)
    blocks[#blocks + 1] = block

    for g, group in ipairs(not folded and section.groups or {}) do
      if group.title then
        if g > 1 then
          block = { cells = {}, lead_blank = true }
          blocks[#blocks + 1] = block
        end
        table.insert(block.cells, blank(section.id, g))
        table.insert(block.cells, header_cell("group", "  " .. group.title, "KeymapHelperGroup", section.id, g))
      end
      for _, row in ipairs(group.rows) do
        table.insert(block.cells, row_cell(row, section.id, g))
      end
    end
  end

  -- Widths and column count.
  local content, intro_w = 0, 0
  -- Every line keeps one cell of padding before the border (the +1).
  for _, c in ipairs(top) do
    intro_w = math.max(intro_w, dw(c.text) + 1)
  end
  for _, b in ipairs(blocks) do
    for _, c in ipairs(b.cells) do
      content = math.max(content, dw(c.text) + 1)
    end
  end
  content = math.max(content, 20)
  local max_width = opts.max_width or 96
  local avail = opts.avail or math.huge
  local ncols = layout.ncols(opts.columns or (opts.avail and "auto" or 1), {
    avail = avail,
    content = math.min(content, max_width),
    nblocks = #blocks,
    min_col = M.ROW_INDENT + M.MODE_WIDTH + 1 + lhs_w + 1 + layout.MIN_DESC + 1,
    min_width = opts.min_width,
  })
  local width, col_w = layout.widths {
    ncols = ncols,
    content = content,
    intro = intro_w,
    max_width = max_width,
    avail = avail,
    min_width = opts.min_width,
  }

  top = make_top(width - 1)

  -- Place cells on lines.
  local lines, spans, regions, placed = {}, {}, {}, {}
  local function emit(c, row, offset, cell_w)
    local text, cspans = clip(c, cell_w - 1)
    local padded = pad(text, cell_w)
    c.row, c.c0, c.c1 = row, offset, offset + #padded
    for _, s in ipairs(cspans) do
      table.insert(spans, { row = row, col_start = offset + s.c0, col_end = offset + s.c1, hl = s.hl })
    end
    placed[#placed + 1] = c
    return padded
  end

  for _, c in ipairs(top) do
    lines[#lines + 1] = emit(c, #lines, 0, width)
  end

  local gutter = (" "):rep(layout.GUTTER)
  if ncols == 1 then
    for _, b in ipairs(blocks) do
      for _, c in ipairs(b.cells) do
        lines[#lines + 1] = emit(c, #lines, 0, width)
      end
    end
  else
    local metas = {}
    for i, b in ipairs(blocks) do
      metas[i] = { h = #b.cells, lead_blank = b.lead_blank }
    end
    local k = layout.balance(metas)
    local left, right = {}, {}
    for i, b in ipairs(blocks) do
      local into = i <= k and left or right
      for j, c in ipairs(b.cells) do
        if not (j == 1 and b.lead_blank and #into == 0) then
          into[#into + 1] = c
        end
      end
    end
    local base = #lines
    for i = 1, math.max(#left, #right) do
      local row = base + i - 1
      local l = left[i] and emit(left[i], row, 0, col_w) or (" "):rep(col_w)
      local r = ""
      if right[i] then
        r = emit(right[i], row, #l + #gutter, col_w)
      end
      lines[#lines + 1] = l .. gutter .. r
    end
  end

  -- Selectable rows in reading order, hit regions, and scopes.
  local by_sec, by_grp = {}, {}
  for _, c in ipairs(placed) do
    local range = { row = c.row, col_start = c.c0, col_end = c.c1 }
    if c.sec ~= nil then
      by_sec[c.sec] = by_sec[c.sec] or {}
      table.insert(by_sec[c.sec], range)
      if c.grp and c.kind ~= "blank" then
        local key = tostring(c.sec) .. ":" .. c.grp
        by_grp[key] = by_grp[key] or {}
        table.insert(by_grp[key], range)
      end
    end
  end

  local sel = {}
  local function collect(c)
    if c.row == nil then
      return
    end
    local e = c.entry
    if c.region ~= nil then
      table.insert(regions, { row = c.row, col_start = c.c0, col_end = c.c1, kind = "section", id = c.region })
    end
    if e then
      e.row, e.col, e.col_end = c.row, c.c0, c.c1
      if e.desc_start then
        e.desc_start = c.c0 + e.desc_start
        e.desc_end = c.c1
      end
      if e.kind == "section" then
        e.scope = by_sec[e.sec] or {}
      elseif e.kind == "group" then
        e.scope = by_grp[tostring(e.sec) .. ":" .. e.grp] or {}
      else
        e.scope = {}
      end
      sel[#sel + 1] = e
    end
  end
  for _, c in ipairs(top) do
    collect(c)
  end
  for _, b in ipairs(blocks) do
    for _, c in ipairs(b.cells) do
      collect(c)
    end
  end

  return {
    lines = lines,
    spans = spans,
    regions = regions,
    sel = sel,
    width = width,
    ncols = ncols,
    col_width = col_w,
  }
end

--- Owning section id of the entry under the cursor; nil when none.
--- @param r KeymapHelperRender
--- @param row integer 0-based
--- @param col integer|nil 0-based byte column
--- @return integer|string|nil
function M.section_at(r, row, col)
  local i = require("keymap-helper.nav").index_at(r.sel, row, col)
  return i and r.sel[i].sec or nil
end

--- Position of a section's header: 0-based row and byte column.
--- @param r KeymapHelperRender
--- @param id integer|string
--- @return integer|nil row, integer|nil col
function M.pos_of(r, id)
  for _, region in ipairs(r.regions) do
    if region.id == id then
      return region.row, region.col_start
    end
  end
  return nil
end

--- 0-based row of a section's header line.
--- @param r KeymapHelperRender
--- @param id integer|string
--- @return integer|nil
function M.row_of(r, id)
  return (M.pos_of(r, id))
end

--- Section header under a mouse click (1-based line, 1-based byte column).
--- @param r KeymapHelperRender
--- @param line integer
--- @param column integer
--- @return integer|string|nil id
function M.header_at(r, line, column)
  for _, region in ipairs(r.regions) do
    if region.row == line - 1 and column - 1 >= region.col_start and column - 1 < region.col_end then
      return region.id
    end
  end
  return nil
end

return M
