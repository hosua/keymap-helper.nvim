local layout = require "keymap-helper.layout"

local function blocks(...)
  local out = {}
  for i, h in ipairs { ... } do
    out[i] = { h = h, lead_blank = i > 1 }
  end
  return out
end

describe("layout.ncols", function()
  it("is 2 only when two columns and the gutter fit", function()
    eq(1, layout.ncols("auto", 100, 60, 5))
    eq(2, layout.ncols("auto", 214, 60, 5))
    eq(1, layout.ncols("auto", 121, 60, 5))
    eq(2, layout.ncols("auto", 122, 60, 5))
  end)

  it("honours 1 and 2, and never splits fewer than two blocks", function()
    eq(1, layout.ncols(1, 500, 60, 5))
    eq(2, layout.ncols(2, 100, 60, 5))
    eq(1, layout.ncols("auto", 500, 60, 1))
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
