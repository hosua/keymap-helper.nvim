--- Intro header: the short "how to read this list" text shown above the
--- keymap sections. Pure: leader values come in as arguments, and the
--- highlight spans come out with the lines.
local M = {}

M.TITLE = "How to read this list"

local INDENT = "    "
local LABEL, KEY, MODE, TEXT = "KeymapHelperIntroLabel", "KeymapHelperKey", "KeymapHelperMode", "KeymapHelperIntro"

--- Plain text of the leader value: what is actually set.
--- @param key string|nil vim.g.mapleader / vim.g.maplocalleader
--- @return string
function M.describe_key(key)
  if key == nil then
    return "\\ (default)"
  end
  if key == " " then
    return "␣ (Space)"
  end
  return require("keymap-helper.keydisplay").lhs(vim.fn.keytrans(key))
end

--- Join segments `{ text, hl|nil }` into a line and its spans (0-based row
--- `row`, byte columns). Segments without a group get the intro text group.
--- @param row integer
--- @param segs table[]
--- @return string line, table[] spans
local function compose(row, segs)
  local line, spans = INDENT, {}
  for _, seg in ipairs(segs) do
    local text, hl = seg[1], seg[2] or TEXT
    if text ~= "" and text:find "%S" then
      spans[#spans + 1] = { row = row, col_start = #line, col_end = #line + #text, hl = hl }
    end
    line = line .. text
  end
  return line, spans
end

local function pad(text, width)
  return text .. (" "):rep(math.max(0, width - vim.fn.strdisplaywidth(text)))
end

--- A mode word whose first letter is the mode letter: `n` + `ormal`.
local function word(letter, rest)
  return { { letter, MODE }, { rest, TEXT } }
end

local SEP = { " · ", TEXT }

--- Words joined with " · " into a flat segment list.
local function joined(items)
  local segs = {}
  for i, item in ipairs(items) do
    if i > 1 then
      segs[#segs + 1] = SEP
    end
    vim.list_extend(segs, item)
  end
  return segs
end

--- @class KeymapHelperIntro
--- @field title string
--- @field lines string[]
--- @field spans table[] row is an index into `lines`, 0-based

--- @param mapleader string|nil
--- @param maplocalleader string|nil
--- @return KeymapHelperIntro
function M.build(mapleader, maplocalleader)
  local rows = {}
  local function leader(name, value, var)
    local set = value ~= nil
    return {
      { pad(name, 14) .. " ", KEY },
      { pad(M.describe_key(value), 12) .. " ", MODE },
      { set and ("vim.g.%s = %s"):format(var, vim.inspect(value)) or ("vim.g.%s is unset"):format(var), "Comment" },
    }
  end
  rows[#rows + 1] = leader("<leader>", mapleader, "mapleader")
  rows[#rows + 1] = leader("<localleader>", maplocalleader, "maplocalleader")
  rows[#rows + 1] = {}

  local label_pad = ("Modes"):len() + 3
  local function labelled(label, segs)
    local out = { { pad(label, label_pad), LABEL } }
    return vim.list_extend(out, segs)
  end
  local blank_label = { (" "):rep(label_pad) }

  rows[#rows + 1] = labelled(
    "Modes",
    joined {
      word("n", "ormal"),
      word("i", "nsert"),
      word("v", "isual+select"),
      word("s", "elect"),
    }
  )
  rows[#rows + 1] = vim.list_extend(
    { blank_label },
    joined {
      word("o", "perator-pending"),
      word("t", "erminal"),
      word("c", "ommand-line"),
    }
  )
  rows[#rows + 1] = vim.list_extend(
    { blank_label },
    joined {
      { { "x", MODE }, { " visual only", TEXT } },
      { { "!", MODE }, { " insert+command-line", TEXT } },
      { { "n,x", MODE }, { " several modes", TEXT } },
    }
  )
  rows[#rows + 1] = labelled(
    "Keys",
    joined {
      { { "<C-x>", KEY }, { " Ctrl+x", TEXT } },
      { { "<A-x>", KEY }, { " Alt+x", TEXT } },
      { { "<S-x>", KEY }, { " Shift+x", TEXT } },
    }
  )
  rows[#rows + 1] = vim.list_extend(
    { blank_label },
    joined {
      { { "⏎", KEY }, { " Enter", TEXT } },
      { { "⌫", KEY }, { " Backspace", TEXT } },
      { { "␣", KEY }, { " Space", TEXT } },
      { { "⇥", KEY }, { " Tab", TEXT } },
    }
  )

  local lines, spans = {}, {}
  for i, segs in ipairs(rows) do
    local line, sp = compose(i - 1, segs)
    lines[i] = #segs == 0 and "" or line
    vim.list_extend(spans, sp)
  end
  return { title = M.TITLE, lines = lines, spans = spans }
end

return M
