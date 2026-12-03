--- Layout math for the keymap list: how wide, one column or two, where the
--- two-column split falls. Pure numbers in, numbers out.
local M = {}

M.GUTTER = 2

--- @param option "auto"|1|2|nil window.columns
--- @param avail integer widest the window may be (editor columns minus border and margin)
--- @param col_width integer width of one content column
--- @param nblocks integer blocks that can be spread over columns
--- @return 1|2
function M.ncols(option, avail, col_width, nblocks)
  if option == 1 or nblocks < 2 then
    return 1
  end
  if option == 2 then
    return 2
  end
  return (2 * col_width + M.GUTTER <= avail) and 2 or 1
end

--- Height of blocks[i..j] in one column. A block's leading blank line is
--- dropped when it starts the column.
--- @param blocks { h: integer, lead_blank: boolean }[]
local function span_height(blocks, i, j)
  if i > j then
    return 0
  end
  local h = 0
  for k = i, j do
    h = h + blocks[k].h
  end
  if blocks[i].lead_blank then
    h = h - 1
  end
  return h
end

--- Where to cut the ordered blocks into a left and a right column so the
--- taller of the two is as short as possible (the left one wins a tie, so
--- reading order fills it first). Blocks never split.
--- @param blocks { h: integer, lead_blank: boolean }[]
--- @return integer last block index of the left column (the right one is the rest)
function M.balance(blocks)
  local best, best_h = #blocks, math.huge
  for k = 1, #blocks do
    local h = math.max(span_height(blocks, 1, k), span_height(blocks, k + 1, #blocks))
    if h < best_h then
      best, best_h = k, h
    end
  end
  return best
end

--- Window width for a content width and a legend width.
--- One column: content, capped at `max_width`, at least `min_width`, at most `avail`.
--- Two columns: 2 columns + gutter, at least the full-width intro and `min_width`.
--- @param o { ncols: integer, content: integer, intro: integer|nil, max_width: integer, avail: integer, min_width: integer|nil }
--- @return integer width, integer col_width
function M.widths(o)
  local min_w = o.min_width or 0
  local col = math.min(o.content, o.max_width)
  local width
  if o.ncols == 2 then
    width = math.max(2 * col + M.GUTTER, math.min(o.intro or 0, o.max_width * 2 + M.GUTTER), min_w)
  else
    width = math.max(math.max(col, math.min(o.intro or 0, o.max_width)), min_w)
  end
  width = math.min(width, math.max(o.avail, min_w))
  if o.ncols == 2 then
    col = math.floor((width - M.GUTTER) / 2)
  else
    col = width
  end
  return width, col
end

return M
