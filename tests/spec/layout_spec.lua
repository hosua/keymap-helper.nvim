local layout = require "keymap-helper.layout"

local function blocks(...)
  local out = {}
  for i, h in ipairs { ... } do
    out[i] = { h = h, lead_blank = i > 1 }
  end
  return out
end

describe("layout.ncols", function()
  local function o(over)
    return vim.tbl_extend("force", { avail = 154, content = 96, nblocks = 5, min_col = 58 }, over or {})
  end

  it("is 2 when each column of the window that will exist keeps its minimum", function()
    -- the owner's list at 160 columns: content wants 96, window 154 wide -> 76 per column
    eq(2, layout.ncols("auto", o()))
    -- at 90 columns: 84 wide -> 41 per column, below the 58 a row needs
    eq(1, layout.ncols("auto", o { avail = 84 }))
  end)

  it("counts the legend: a wide legend makes a short list two columns", function()
    -- content 60 (2 x 60 + 2 = 122) in a 134-wide window: 66 per column
    eq(2, layout.ncols("auto", o { content = 60, min_width = 134, avail = 154 }))
    eq(1, layout.ncols("auto", o { content = 60, min_width = 100, avail = 100, min_col = 58 }))
  end)

  it("accepts a column that fits the whole content even when below the minimum", function()
    eq(2, layout.ncols("auto", o { content = 30, min_col = 58, avail = 62 }))
  end)

  it("honours 1 and 2, and never splits fewer than two blocks", function()
    eq(1, layout.ncols(1, o()))
    eq(2, layout.ncols(2, o { avail = 40 }))
    eq(1, layout.ncols("auto", o { nblocks = 1 }))
  end)
end)

describe("layout.balance", function()
  it("cuts so the taller column is as short as possible", function()
    -- heights 5,7,7,5 (a leading blank is dropped at a column top)
    eq(2, layout.balance(blocks(5, 7, 7, 5)))
  end)

  it("never splits a block, even a huge one", function()
    eq(1, layout.balance(blocks(40, 3, 3)))
  end)

  it("keeps reading order: the left column is a prefix", function()
    local b = blocks(4, 4, 4, 4, 4, 4)
    eq(3, layout.balance(b))
  end)
end)

describe("layout.widths", function()
  it("one column: content, capped, at least the legend, at most avail", function()
    eq(60, (layout.widths { ncols = 1, content = 60, max_width = 96, avail = 200 }))
    eq(96, (layout.widths { ncols = 1, content = 150, max_width = 96, avail = 200 }))
    eq(100, (layout.widths { ncols = 1, content = 60, max_width = 96, avail = 200, min_width = 100 }))
    eq(40, (layout.widths { ncols = 1, content = 60, max_width = 96, avail = 40 }))
  end)

  it("two columns: 2 columns plus the gutter", function()
    local w, col = layout.widths { ncols = 2, content = 60, max_width = 96, avail = 200 }
    eq(122, w)
    eq(60, col)
  end)
end)
