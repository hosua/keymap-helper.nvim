local render = require "keymap-helper.render"
local nav = require "keymap-helper.nav"

local ROW_HL = { KeymapHelperMode = true, KeymapHelperKey = true, KeymapHelperDesc = true }

--- Lines without the padding that makes every line as wide as the window.
local function trimmed(lines)
  return vim.tbl_map(function(l)
    return (l:gsub("%s+$", ""))
  end, lines)
end

-- Whole-line spans only (headers, groups); row spans have their own test.
local function header_spans(spans)
  return vim.tbl_filter(function(sp)
    return not ROW_HL[sp.hl]
  end, spans)
end

local function row_spans(spans, row)
  return vim.tbl_filter(function(sp)
    return sp.row == row and ROW_HL[sp.hl]
  end, spans)
end

describe("render", function()
  local state = {
    sections = {
      {
        id = 1,
        title = "Custom",
        subtitle = "lua/mappings.lua",
        count = 2,
        groups = {
          { title = "General", rows = { { modes = "n", lhs = ";", desc = "cmd" } } },
          { title = "Git", rows = { { modes = "n,x", lhs = "<leader>gb", desc = "blame" } } },
        },
      },
      { id = 2, title = "Default", count = 1, groups = { { rows = { { modes = "n", lhs = "Y", desc = "yank" } } } } },
    },
  }
  local r = render.render(state)

  it("renders expanded sections with a down chevron when view is nil, with no footer line", function()
    eq({
      "  ▾ Custom (2)  ·  lua/mappings.lua",
      "",
      "  General",
      "    n     ;          cmd",
      "",
      "  Git",
      "    n,x   <leader>gb blame",
      "",
      "  ▾ Default (1)",
      "    n     Y          yank",
    }, trimmed(r.lines))
  end)

  it("fits the width to the content, one column by default", function()
    eq(36, r.width)
    eq(1, r.ncols)
    for _, l in ipairs(r.lines) do
      eq(36, vim.fn.strdisplaywidth(l))
    end
  end)

  it("sizes the LHS column to the longest displayed key", function()
    local short = render.render {
      sections = {
        { id = 1, title = "S", count = 1, groups = { { rows = { { modes = "n", lhs = "gx", desc = "d" } } } } },
      },
    }
    eq("    n     gx  d", trimmed(short.lines)[2])
  end)

  it("caps the LHS column at 22 and cuts longer keys", function()
    local long = render.render {
      sections = {
        {
          id = 1,
          title = "S",
          count = 1,
          groups = { { rows = { { modes = "n", lhs = ("x"):rep(30), desc = "d" } } } },
        },
      },
    }
    eq("    n     " .. ("x"):rep(21) .. "… d", trimmed(long.lines)[2])
  end)

  it("shows keys as icons in the rows", function()
    local s = render.render {
      sections = {
        {
          id = 1,
          title = "S",
          count = 3,
          groups = {
            {
              rows = {
                { modes = "n", lhs = "<leader><CR>", desc = "a" },
                { modes = "n", lhs = "<M-j>", desc = "b" },
                { modes = "i", lhs = "<BS>", desc = "c" },
              },
            },
          },
        },
      },
    }
    local text = table.concat(s.lines, "\n")
    ok(text:find("<leader>⏎", 1, true))
    ok(text:find("<A-j>", 1, true))
    ok(text:find("⌫", 1, true))
    ok(not text:find("<CR>", 1, true) and not text:find("<M-", 1, true))
  end)

  it("highlights section and group lines", function()
    local t = trimmed(r.lines)
    eq({
      { row = 0, col_start = 0, col_end = #t[1], hl = "KeymapHelperSection" },
      { row = 2, col_start = 0, col_end = 9, hl = "KeymapHelperGroup" },
      { row = 5, col_start = 0, col_end = 5, hl = "KeymapHelperGroup" },
      { row = 8, col_start = 0, col_end = #t[9], hl = "KeymapHelperSection" },
    }, header_spans(r.spans))
  end)

  it("highlights each row's modes, key and description separately", function()
    -- "    n,x   <leader>gb blame"
    eq({
      { row = 6, col_start = 4, col_end = 7, hl = "KeymapHelperMode" },
      { row = 6, col_start = 10, col_end = 20, hl = "KeymapHelperKey" },
      { row = 6, col_start = 21, col_end = #trimmed(r.lines)[7], hl = "KeymapHelperDesc" },
    }, row_spans(r.spans, 6))
  end)

  it("pads by display width and skips the span of an empty description", function()
    local wide = render.render {
      sections = {
        {
          id = 1,
          title = "S",
          count = 2,
          groups = {
            {
              rows = {
                { modes = "n", lhs = "é│", desc = "wide" },
                { modes = "i", lhs = "jk", desc = "" },
              },
            },
          },
        },
      },
    }
    eq(vim.fn.strdisplaywidth(wide.lines[2]), vim.fn.strdisplaywidth(wide.lines[3]))
    eq(3, #row_spans(wide.spans, 1))
    eq(2, #row_spans(wide.spans, 2))
  end)

  it("records a hit region per section header, with its columns", function()
    eq({
      { row = 0, col_start = 0, col_end = #r.lines[1], kind = "section", id = 1 },
      { row = 8, col_start = 0, col_end = #r.lines[9], kind = "section", id = 2 },
    }, r.regions)
    eq(1, render.header_at(r, 1, 3))
    eq(nil, render.header_at(r, 4, 3))
    eq(nil, render.header_at(r, 1, 40))
  end)

  it("honours each section's own collapsed flag when view is nil", function()
    local s = vim.deepcopy(state)
    s.sections[2].collapsed = true
    eq("  ▸ Default (1)", trimmed(render.render(s).lines)[9])
  end)

  it("view overrides the section's own collapsed flag", function()
    local s = vim.deepcopy(state)
    s.sections[1].collapsed = true
    local rr = render.render(s, { collapsed = { [1] = false, [2] = false } })
    eq(r.lines, rr.lines)
  end)

  describe("all collapsed", function()
    local ra = render.render(state, { collapsed = { [1] = true, [2] = true } })

    it("shows only headers", function()
      eq({ "  ▸ Custom (2)  ·  lua/mappings.lua", "", "  ▸ Default (1)" }, trimmed(ra.lines))
      eq({ 1, 2 }, {
        ra.regions[1].id,
        ra.regions[2].id,
      })
    end)
  end)

  describe("section_at / row_of", function()
    it("returns the owning section for any selectable row", function()
      eq(1, render.section_at(r, 0, 0))
      eq(1, render.section_at(r, 2, 0)) -- group title
      eq(1, render.section_at(r, 3, 0)) -- keymap row
      eq(1, render.section_at(r, 6, 0))
      eq(2, render.section_at(r, 8, 0))
      eq(2, render.section_at(r, 9, 0))
    end)

    it("returns nil on a row that holds nothing", function()
      eq(nil, render.section_at(r, 4, 0))
    end)

    it("row_of finds a header row or nil", function()
      eq(0, render.row_of(r, 1))
      eq(8, render.row_of(r, 2))
      eq(nil, render.row_of(r, 99))
      local rc = render.render(state, { collapsed = { [1] = true, [2] = false } })
      eq(2, render.row_of(rc, 2))
    end)
  end)

  describe("selectable rows", function()
    it("are the headers, group titles and keymap rows, in reading order", function()
      local rows, kinds = {}, {}
      for _, e in ipairs(r.sel) do
        rows[#rows + 1], kinds[#kinds + 1] = e.row, e.kind
      end
      eq({ 0, 2, 3, 5, 6, 8, 9 }, rows)
      eq({ "section", "group", "row", "group", "row", "section", "row" }, kinds)
    end)

    it("J and K walk the headers: from a row, K reaches the owning group, J the next", function()
      -- sel: 1 Custom, 2 General, 3 n ;, 4 Git, 5 n,x <leader>gb, 6 Default, 7 Y
      eq(4, nav.next_header(r.sel, 3))
      eq(2, nav.prev_header(r.sel, 3))
      eq(2, nav.prev_header(r.sel, 4))
      eq(6, nav.next_header(r.sel, 5))
    end)

    it("carry the description columns of a row", function()
      local e = r.sel[5]
      eq({ 21, #r.lines[7] }, { e.desc_start, e.desc_end })
      eq(nil, r.sel[1].desc_start)
    end)
  end)

  describe("illumination scopes", function()
    it("a section header lights every line of its section", function()
      local rows = vim.tbl_map(function(x)
        return x.row
      end, r.sel[1].scope)
      eq({ 0, 1, 2, 3, 4, 5, 6 }, rows)
      eq({ 0, #r.lines[1] }, { r.sel[1].scope[1].col_start, r.sel[1].scope[1].col_end })
    end)

    it("a group title lights only its title and rows", function()
      local rows = vim.tbl_map(function(x)
        return x.row
      end, r.sel[4].scope)
      eq({ 5, 6 }, rows)
    end)

    it("a plain row lights nothing extra", function()
      eq({}, r.sel[3].scope)
    end)
  end)
end)

describe("render with intro", function()
  local intro = require("keymap-helper.intro").build(" ", nil)
  local state = {
    intro = intro,
    sections = {
      {
        id = 1,
        title = "Custom",
        count = 1,
        groups = { { title = "General", rows = { { modes = "n", lhs = ";", desc = "cmd" } } } },
      },
    },
  }
  local r = render.render(state)
  local n = #intro.lines

  it("emits the title, the intro lines, a blank line, then the first section", function()
    eq("  ▾ How to read this list", trimmed(r.lines)[1])
    eq(trimmed(intro.lines), { unpack(trimmed(r.lines), 2, n + 1) })
    eq("", trimmed(r.lines)[n + 2])
    eq("  ▾ Custom (1)", trimmed(r.lines)[n + 3])
  end)

  it("paints the intro with its own spans, shifted below the title", function()
    local found = 0
    for _, s in ipairs(r.spans) do
      if s.hl == "KeymapHelperIntroLabel" then
        found = found + 1
        ok(s.row >= 1 and s.row <= n)
      end
    end
    eq(2, found)
  end)

  it("makes only the intro title selectable, not its body", function()
    eq(0, r.sel[1].row)
    eq("intro", r.sel[1].sec)
    eq(n + 2, r.sel[2].row)
  end)

  it("records an intro region at row 0 and shifts section regions", function()
    eq({ "intro", 1 }, { r.regions[1].id, r.regions[2].id })
    eq({ 0, n + 2 }, { r.regions[1].row, r.regions[2].row })
  end)

  it("folds the intro to its header, from the state or from the view", function()
    local folded = render.render(vim.tbl_extend("force", state, { intro_collapsed = true }))
    eq({ "  ▸ How to read this list", "", "  ▾ Custom (1)" }, { unpack(trimmed(folded.lines), 1, 3) })
    local by_view = render.render(state, { collapsed = { intro = true, [1] = false } })
    eq(folded.lines, by_view.lines)
  end)
end)

describe("render in two columns", function()
  --- Display column of a byte column (rows differ in bytes when the left cell holds multibyte text).
  local function dcol(r, row, col)
    return vim.fn.strdisplaywidth(r.lines[row + 1]:sub(1, col))
  end
  local function section(id, groups, rows_per_group)
    local gs = {}
    for g = 1, groups do
      local rows = {}
      for i = 1, rows_per_group do
        rows[i] = {
          modes = "n",
          lhs = ("<leader>%d%d%d"):format(id, g, i),
          desc = ("desc %d.%d.%d "):format(id, g, i) .. ("x"):rep(40),
        }
      end
      gs[g] = { title = ("Group %d.%d"):format(id, g), rows = rows }
    end
    return { id = id, title = "Section " .. id, count = groups * rows_per_group, groups = gs }
  end
  local state = { sections = { section(1, 3, 4), section(2, 2, 6), section(3, 3, 3) } }

  local one = render.render(state, nil, { avail = 100 - 6, columns = "auto", max_width = 96 })
  local two = render.render(state, nil, { avail = 220 - 6, columns = "auto", max_width = 96 })

  it("stays one column at 100 columns and goes to two at 220", function()
    eq(1, one.ncols)
    eq(2, two.ncols)
  end)

  it("columns = 1 or 2 overrides auto", function()
    eq(1, render.render(state, nil, { avail = 214, columns = 1 }).ncols)
    eq(2, render.render(state, nil, { avail = 90, columns = 2 }).ncols)
  end)

  it("is narrower than two full columns and wider than one", function()
    ok(two.width > one.width, two.width)
    ok(two.width >= 2 * two.col_width + 2)
  end)

  it("has fewer lines than the one-column list and balances the columns", function()
    ok(#two.lines < #one.lines, #two.lines)
    local left_h, right_h = 0, 0
    for i, line in ipairs(two.lines) do
      if line:sub(1, two.col_width):find "%S" then
        left_h = i
      end
      if line:sub(two.col_width + 3):find "%S" then
        right_h = i
      end
    end
    ok(math.abs(left_h - right_h) <= 6, left_h .. " vs " .. right_h)
  end)

  it("keeps the same rows and the same reading order as the one-column list", function()
    eq(#one.sel, #two.sel)
    for i, e in ipairs(one.sel) do
      eq({ e.kind, e.sec, e.grp }, { two.sel[i].kind, two.sel[i].sec, two.sel[i].grp })
    end
    -- down the left column, then down the right one
    local split
    for i = 1, #two.sel do
      if dcol(two, two.sel[i].row, two.sel[i].col) > 0 then
        split = split or i
      else
        ok(not split, "left entries come first")
      end
    end
    ok(split and split > 1, "right column starts somewhere")
    for i = split, #two.sel do
      eq(two.col_width + 2, dcol(two, two.sel[i].row, two.sel[i].col))
    end
  end)

  it("never splits a group across columns", function()
    local col_of_group = {}
    for _, e in ipairs(two.sel) do
      local key = e.sec .. ":" .. tostring(e.grp)
      if e.kind ~= "section" then
        local c = dcol(two, e.row, e.col)
        col_of_group[key] = col_of_group[key] or c
        eq(col_of_group[key], c, key)
      end
    end
  end)

  it("puts a section header with its first group", function()
    for i, e in ipairs(two.sel) do
      if e.kind == "section" then
        eq(dcol(two, e.row, e.col), dcol(two, two.sel[i + 1].row, two.sel[i + 1].col))
      end
    end
  end)

  it("lights scopes inside their own column", function()
    for _, e in ipairs(two.sel) do
      if e.header and e.kind == "group" then
        for _, range in ipairs(e.scope) do
          eq(dcol(two, e.row, e.col), dcol(two, range.row, range.col_start))
        end
      end
    end
  end)

  it("keeps spans inside their column", function()
    for _, s in ipairs(two.spans) do
      ok(s.col_end <= #two.lines[s.row + 1], "span past line end")
    end
  end)

  it("hit regions carry their column range", function()
    local right
    for _, region in ipairs(two.regions) do
      if region.col_start > 0 then
        right = region
      end
    end
    if right then
      eq(right.id, render.header_at(two, right.row + 1, right.col_start + 3))
    end
  end)

  it("keeps the intro full width on top", function()
    local intro = require("keymap-helper.intro").build(" ", nil)
    local s = vim.tbl_extend("force", state, { intro = intro })
    local r = render.render(s, nil, { avail = 214, columns = "auto" })
    eq(2, r.ncols)
    eq("  ▾ How to read this list", trimmed(r.lines)[1])
    eq(0, r.sel[1].col)
    ok(r.width >= vim.fn.strdisplaywidth(intro.lines[1]))
  end)
end)

describe("render at narrow widths", function()
  local intro = require("keymap-helper.intro").build(" ", nil)
  local long = ("an unreasonably long description of what this key does in the editor"):rep(1)
  local state = {
    intro = intro,
    sections = {
      {
        id = 1,
        title = "S",
        count = 2,
        groups = {
          { rows = { { modes = "n", lhs = "gx", desc = long }, { modes = "n", lhs = "gy", desc = "short" } } },
        },
      },
    },
  }
  local r = render.render(state, nil, { avail = 54, columns = 1, max_width = 96 })

  it("wraps the intro to the window and keeps one cell before the border", function()
    eq(54, r.width)
    for i, l in ipairs(r.lines) do
      eq(54, vim.fn.strdisplaywidth(l))
      ok(l:sub(-1) == " ", "row " .. i .. " reaches the border")
    end
    local text = table.concat(r.lines, "\n")
    ok(text:find("several modes", 1, true))
  end)

  it("truncates a long description with an ellipsis and keeps the spans inside the line", function()
    local row
    for i, l in ipairs(r.lines) do
      if l:find("gx", 1, true) then
        row = i - 1
      end
    end
    local line = r.lines[row + 1]
    ok(vim.trim(line):sub(-3) == "…", line)
    for _, s in ipairs(r.spans) do
      ok(s.col_end <= #line or s.row ~= row, "span past the line")
    end
    local desc = vim.tbl_filter(function(s)
      return s.row == row and s.hl == "KeymapHelperDesc"
    end, r.spans)[1]
    eq(#line:gsub("%s+$", ""), desc.col_end)
  end)

  it("lets a two-column list cut descriptions", function()
    local rows = {}
    for i = 1, 6 do
      rows[i] = { modes = "n", lhs = "<leader>x" .. i, desc = long }
    end
    local two = render.render({
      sections = {
        { id = 1, title = "A", count = 6, groups = { { title = "g", rows = rows } } },
        { id = 2, title = "B", count = 6, groups = { { title = "g", rows = rows } } },
      },
    }, nil, { avail = 120, columns = "auto", min_width = 100 })
    eq(2, two.ncols)
    ok(two.width <= 120)
    for _, l in ipairs(two.lines) do
      ok(vim.fn.strdisplaywidth(l) <= two.width)
    end
  end)
end)
