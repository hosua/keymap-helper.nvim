--- Open the file a keymap is written in, on the line when known, else on the line that names the
--- key. Every failure says why (a toast, never a silent no-op).
local M = {}

--- The line of `file` that spells `lhs`, 1-based. Plain text match of the key as written
--- (`<leader>gb`), the first hit. nil when the file has none.
--- @param lines string[]
--- @param lhs string
--- @return integer|nil
function M.find_line(lines, lhs)
  if lhs == nil or lhs == "" then
    return nil
  end
  local needles = { lhs }
  -- `<leader>` is also written `<Leader>`; keys differ in case in nobody's file but this one.
  local alt = lhs:gsub("^<leader>", "<Leader>")
  if alt ~= lhs then
    needles[#needles + 1] = alt
  end
  for i, line in ipairs(lines) do
    for _, needle in ipairs(needles) do
      if line:find(needle, 1, true) then
        return i
      end
    end
  end
  return nil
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
  local line = loc.line
  if not line or line < 1 then
    line = M.find_line(vim.fn.readfile(loc.file), lhs)
  end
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
