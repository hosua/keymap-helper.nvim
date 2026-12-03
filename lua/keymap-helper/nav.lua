--- Cursor navigation over the selectable rows of a render. Pure: entries in,
--- an index out; the window layer moves the cursor.
---
--- An entry is `render.sel[i]`: { row, col, col_end, kind = "section"|"group"|"row", header, ... },
--- listed in reading order (down the left column, then down the right one).
local M = {}

--- Entry under the cursor. In two columns a row can hold two entries, so
--- the column picks; a column with no entry falls back to the first on the row.
--- @param sel table[]
--- @param row integer 0-based
--- @param col integer|nil 0-based byte column
--- @return integer|nil
function M.index_at(sel, row, col)
  local first
  for i, e in ipairs(sel) do
    if e.row == row then
      first = first or i
      if col and col >= e.col and col < e.col_end then
        return i
      end
    end
  end
  return first
end

--- Nearest selectable entry to a row that holds none: below when `dir` > 0, above when < 0.
--- @param sel table[]
--- @param row integer
--- @param dir integer|nil
--- @return integer|nil
function M.snap(sel, row, dir)
  local above, below
  for i, e in ipairs(sel) do
    if e.row < row then
      above = i
    elseif e.row > row and not below then
      below = i
    end
  end
  if dir and dir < 0 then
    return above or below
  end
  return below or above
end

--- `n` entries down (positive) or up (negative), stopping at the ends.
--- @param sel table[]
--- @param idx integer
--- @param n integer
--- @return integer
function M.step(sel, idx, n)
  return math.max(1, math.min(#sel, idx + n))
end

--- Next section header or group title after `idx`; stays put on the last.
--- @param sel table[]
--- @param idx integer
--- @return integer
function M.next_header(sel, idx)
  for i = idx + 1, #sel do
    if sel[i].header then
      return i
    end
  end
  return idx
end

--- Header that owns a keymap row, or the previous header when already on one.
--- @param sel table[]
--- @param idx integer
--- @return integer
function M.prev_header(sel, idx)
  for i = idx - 1, 1, -1 do
    if sel[i].header then
      return i
    end
  end
  return idx
end

function M.first(sel)
  return #sel > 0 and 1 or nil
end

function M.last(sel)
  return #sel > 0 and #sel or nil
end

return M
