--- Open the file a keymap is written in, on the line when known, else on the line that names the
--- key. Every failure says why (a toast, never a silent no-op).
local M = {}

--- The spellings of a key a file may use: `<leader>` is also written `<Leader>`.
local function needles(lhs)
  local out = { lhs }
  local alt = lhs:gsub("^<leader>", "<Leader>")
  if alt ~= lhs then
    out[#out + 1] = alt
  end
  return out
end

local function spells(line, lhs)
  for _, needle in ipairs(needles(lhs)) do
    if line:find(needle, 1, true) then
      return true
    end
  end
  return false
end

--- The line of `file` that spells `lhs`, 1-based. Plain text match of the key as written
--- (`<leader>gb`), the first hit. nil when the file has none.
--- @param lines string[]
--- @param lhs string
--- @return integer|nil
function M.find_line(lines, lhs)
  if lhs == nil or lhs == "" then
    return nil
  end
  for i, line in ipairs(lines) do
    if spells(line, lhs) then
      return i
    end
  end
  return nil
end

--- The line to open. An exact line (the track() registry) is kept. An approximate one (where a
--- callback was defined: a helper's closure, not the call that names the key) is kept only when
--- it spells the key; else the first line that does wins, and the callback's line is the fallback.
--- @param loc KeymapHelperLocation
--- @param lhs string
--- @param lines string[] the file's lines
--- @return integer|nil
function M.resolve_line(loc, lhs, lines)
  local line = loc.line
  if line and line >= 1 and not loc.refine then
    return line
  end
  if line and lines[line] and lhs and lhs ~= "" and spells(lines[line], lhs) then
    return line
  end
  local found = M.find_line(lines, lhs)
  if found then
    return found
  end
  return line and line >= 1 and line or nil
end

--- @param loc KeymapHelperLocation|nil
--- @param lhs string the key as displayed
--- @return boolean jumped
function M.to(loc, lhs)
  local function fail(msg)
    vim.notify("keymap-helper: " .. msg, vim.log.levels.WARN)
    return false
  end
  if not loc or not loc.file then
    return fail(("do not know where %s is defined (it may come from a plugin or a :map command)"):format(lhs))
  end
  if vim.fn.filereadable(loc.file) == 0 then
    return fail(("%s is defined in %s, which cannot be read"):format(lhs, loc.file))
  end
  local line = M.resolve_line(loc, lhs, vim.fn.readfile(loc.file))
  local ok, err = pcall(vim.cmd.edit, vim.fn.fnameescape(loc.file))
  if not ok then
    return fail("cannot open " .. loc.file .. ": " .. tostring(err))
  end
  if line then
    pcall(vim.api.nvim_win_set_cursor, 0, { math.min(line, vim.api.nvim_buf_line_count(0)), 0 })
    vim.cmd "normal! zz"
  end
  return true
end

return M
