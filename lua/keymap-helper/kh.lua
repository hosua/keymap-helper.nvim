--- The three words of a `mappings.kh.lua` file: `section`, `comment`, `literal`.
---
--- That file is DATA for the keymap-helper scripts (kh-import, kh-generate,
--- kh-migrate, kh-convert), written and read by them; you never write it by
--- hand and it is not meant to be sourced. It is valid Lua only so your LSP
--- stays quiet and so it reads like the mappings file it came from:
---
---   local kh = require "keymap-helper.kh"
---   kh.section "General"                       -- a category header
---   kh.comment [[text without the -- prefix]]  -- a comment (above a map, with no
---                                              -- blank line: that map's own comment)
---   kh.literal [[ any non-map Lua ]]           -- written to mappings.lua verbatim
---   map("n", ";", ":", { desc = "..." })       -- a plain map call
---
--- The scripts parse the file with treesitter and evaluate only the `kh.*`
--- statements, with this module in "record" mode (`record`). Sourced for real,
--- `section` and `comment` do nothing and `literal` runs its chunk, which is
--- as far as sourcing goes: the `map` helper is a local of the literal that
--- defines it, so the map calls would fail.
local M = {}

--- Where the scripts collect what the `kh.*` calls say; nil when sourced.
--- @type table[]|nil
M.sink = nil

--- @param item table
local function emit(item)
  if M.sink then
    M.sink[#M.sink + 1] = item
  end
end

--- A category header.
--- @param title string
--- @param opts { id?: string, subtitle?: string, style?: "box"|"bracket"|"none", lines?: string[] }|nil
---   only given when the header is not the default box: `style` picks another
---   style, `lines` gives the header lines exactly
function M.section(title, opts)
  emit { t = "section", title = title, opts = opts }
end

--- Comment text, one `-- ` line per line of `text` (an empty line is a bare `--`).
--- @param text string
function M.comment(text)
  emit { t = "comment", text = text }
end

--- Lua written to the mappings file as it stands.
--- @param text string
function M.literal(text)
  emit { t = "literal", text = text }
  if not M.sink then
    local chunk = load(text, "=kh.literal")
    if chunk then
      pcall(chunk)
    end
  end
end

--- Text of a `[[...]]` argument as the scripts store it: a one-line chunk
--- loses its surrounding spaces; a multi-line chunk loses the newline after
--- `[[` (Lua does that itself) and the one before `]]`.
--- @param value string the evaluated long string
--- @return string
function M.unwrap(value)
  if not value:find("\n", 1, true) then
    return (value:gsub("^ +", ""):gsub(" +$", ""))
  end
  return (value:gsub("\n$", ""))
end

--- A long-bracket string literal for `text`, at a level that cannot be closed by the text.
--- @param text string
--- @return string
function M.long(text)
  local level = 0
  while text:find("]" .. ("="):rep(level) .. "]", 1, true) do
    level = level + 1
  end
  local eq = ("="):rep(level)
  if not text:find("\n", 1, true) and text ~= "" and text == vim.trim(text) and text:sub(1, 1) ~= "\n" then
    return ("[%s[ %s ]%s]"):format(eq, text, eq)
  end
  return ("[%s[\n%s\n]%s]"):format(eq, text, eq)
end

return M
