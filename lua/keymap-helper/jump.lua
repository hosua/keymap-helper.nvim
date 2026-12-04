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

--- The line without a trailing `-- comment` (a `--` inside a quoted string is kept).
--- @param line string
--- @return string
local function code_of(line)
  local quote
  local i = 1
  while i <= #line do
    local c = line:sub(i, i)
    if quote then
      if c == "\\" then
        i = i + 1
      elseif c == quote then
        quote = nil
      end
    elseif c == '"' or c == "'" then
      quote = c
    elseif c == "-" and line:sub(i + 1, i + 1) == "-" then
      return line:sub(1, i - 1)
    end
    i = i + 1
  end
  return line
end

--- Whether the code of `line` spells `lhs` anywhere.
local function spells(line, lhs)
  local code = code_of(line)
  for _, needle in ipairs(needles(lhs)) do
    if code:find(needle, 1, true) then
      return true
    end
  end
  return false
end

--- Whether the code of `line` has `lhs` as a quoted argument followed by a comma: the way a
--- map call (`map(`, `vim.keymap.set(`, `nvim_set_keymap(`) or a helper (`telescope_menu(`) takes it.
local function is_argument(line, lhs)
  local code = code_of(line)
  for _, needle in ipairs(needles(lhs)) do
    for _, q in ipairs { '"', "'" } do
      local word = q .. needle .. q
      local from = 1
      while true do
        local _, e = code:find(word, from, true)
        if not e then
          break
        end
        if code:sub(e + 1):match "^%s*," then
          return true
        end
        from = e + 1
      end
    end
  end
  return false
end

--- The line of `file` that names `lhs`, 1-based: the first line where the key is a quoted
--- argument followed by a comma (comments after `--` do not count), else the first line that
--- spells it at all (a comment included). nil when the file has none.
--- @param lines string[]
--- @param lhs string
--- @return integer|nil
function M.find_line(lines, lhs)
  if lhs == nil or lhs == "" then
    return nil
  end
  for i, line in ipairs(lines) do
    if is_argument(line, lhs) then
      return i
    end
  end
  for i, line in ipairs(lines) do
    for _, needle in ipairs(needles(lhs)) do
      if line:find(needle, 1, true) then
        return i
      end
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
