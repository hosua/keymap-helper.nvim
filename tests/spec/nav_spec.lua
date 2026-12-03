local nav = require "keymap-helper.nav"

-- Reading order: section A, group General (rows 1, 2), group Splits (row 1), section B.
local sel = {
  { row = 0, col = 0, col_end = 9, header = true, kind = "section" }, -- 1 Custom
  { row = 2, col = 0, col_end = 9, header = true, kind = "group" }, -- 2 General
  { row = 3, col = 0, col_end = 9, header = false, kind = "row" }, -- 3 n ;
  { row = 4, col = 0, col_end = 9, header = false, kind = "row" }, -- 4 n,x <leader>q
  { row = 6, col = 0, col_end = 9, header = true, kind = "group" }, -- 5 Splits
  { row = 7, col = 0, col_end = 9, header = false, kind = "row" }, -- 6 n <leader>sv
  { row = 9, col = 0, col_end = 9, header = true, kind = "section" }, -- 7 Default
}

describe("nav", function()
  it("j/k step over entries, skipping blank rows, and stop at the ends", function()
    eq(2, nav.step(sel, 1, 1))
    eq(5, nav.step(sel, 4, 1)) -- row 4 -> row 6
    eq(4, nav.step(sel, 5, -1))
    eq(7, nav.step(sel, 7, 1))
    eq(1, nav.step(sel, 1, -1))
    eq(6, nav.step(sel, 3, 3))
  end)

  it("gg and G land on the first and last entry", function()
    eq(1, nav.first(sel))
    eq(7, nav.last(sel))
    eq(nil, nav.first {})
  end)

  it("J goes to the next header, K to the owning or previous header", function()
    -- the owner's example: on the n,x <leader>q row (group General)
    eq(5, nav.next_header(sel, 4)) -- J lands on Splits
    eq(2, nav.prev_header(sel, 4)) -- K lands on General
    eq(2, nav.prev_header(sel, 5)) -- from Splits, K lands back on General
    eq(5, nav.next_header(sel, 2))
    eq(1, nav.prev_header(sel, 2))
  end)

  it("stays put at the first and last header", function()
    eq(1, nav.prev_header(sel, 1))
    eq(7, nav.next_header(sel, 7))
    eq(7, nav.next_header(sel, 6))
  end)

  it("index_at finds the entry by row, and by column when a row holds two", function()
    eq(3, nav.index_at(sel, 3, 0))
    eq(nil, nav.index_at(sel, 1, 0))
    local two = {
      { row = 0, col = 0, col_end = 10 },
      { row = 0, col = 12, col_end = 22 },
    }
    eq(1, nav.index_at(two, 0, 5))
    eq(2, nav.index_at(two, 0, 13))
    eq(1, nav.index_at(two, 0, 11)) -- the gutter: first on the row
  end)

  it("snap picks the nearest selectable row in the direction of travel", function()
    eq(2, nav.snap(sel, 1, 1))
    eq(1, nav.snap(sel, 1, -1))
    eq(5, nav.snap(sel, 5, 1))
    eq(7, nav.snap(sel, 12, 1)) -- nothing below: the last one above
  end)
end)
