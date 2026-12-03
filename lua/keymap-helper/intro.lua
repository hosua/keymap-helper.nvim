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

local SEP = { " · ", TEXT, true }

--- Words joined with " · " into a flat segment list. Separators are flagged
--- (third field), so a row can wrap between words but never inside one.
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

--- Lines and spans for `rows` wrapped to `width` cells. A row is
--- `{ segs, hang }`: segments (separators flagged) and the indent of its
--- continuation lines, which hangs under the label.
--- @param rows { [1]: table[], hang: integer }[]
--- @param width integer
--- @return string[] lines, table[] spans
function M.wrap(rows, width)
  local lines, spans = {}, {}
  local function emit(segs)
    local line, sp = compose(#lines, segs)
    lines[#lines + 1] = #segs == 0 and "" or line
    vim.list_extend(spans, sp)
  end
  for _, row in ipairs(rows) do
    local segs = row[1]
    local items, cur = {}, {}
    for _, seg in ipairs(segs) do
      if seg[3] then
        items[#items + 1] = cur
        cur = {}
      else
        cur[#cur + 1] = seg
      end
    end
    items[#items + 1] = cur
    local hang = { (" "):rep(row.hang or 0) }
    local line_segs, line_w = {}, 0
    for i, item in ipairs(items) do
      local w = 0
      for _, seg in ipairs(item) do
        w = w + vim.fn.strdisplaywidth(seg[1])
      end
      if i > 1 and #line_segs > 0 and #INDENT + line_w + vim.fn.strdisplaywidth(SEP[1]) + w > width then
        -- the separator is dropped at the break; the next line hangs under the label
        emit(line_segs)
        line_segs, line_w = { hang }, row.hang or 0
      elseif i > 1 then
        vim.list_extend(line_segs, { SEP })
        line_w = line_w + vim.fn.strdisplaywidth(SEP[1])
      end
      vim.list_extend(line_segs, item)
      line_w = line_w + w
    end
    emit(line_segs)
  end
  return lines, spans
end

--- @class KeymapHelperIntro
--- @field title string
--- @field lines string[] at full width
--- @field spans table[] row is an index into `lines`, 0-based
--- @field rows table[] what `wrap` re-flows for a narrower window

--- @param mapleader string|nil
--- @param maplocalleader string|nil
--- @return KeymapHelperIntro
function M.build(mapleader, maplocalleader)
  local rows = {}
  local function add(segs, hang)
    rows[#rows + 1] = { segs, hang = hang }
  end
  local function leader(name, value, var)
    local set = value ~= nil
    add {
      { pad(name, 14) .. " ", KEY },
      { pad(M.describe_key(value), 12) .. " ", MODE },
      { set and ("vim.g.%s = %s"):format(var, vim.inspect(value)) or ("vim.g.%s is unset"):format(var), "Comment" },
    }
  end
  leader("<leader>", mapleader, "mapleader")
  leader("<localleader>", maplocalleader, "maplocalleader")
  add {}

  local label_pad = ("Modes"):len() + 3
  local function labelled(label, segs)
    local out = { { pad(label, label_pad), LABEL } }
    add(vim.list_extend(out, segs), label_pad)
  end
  local function more(segs)
    add(vim.list_extend({ { (" "):rep(label_pad) } }, segs), label_pad)
  end

  labelled(
    "Modes",
    joined {
      word("n", "ormal"),
      word("i", "nsert"),
      word("v", "isual+select"),
      word("s", "elect"),
    }
  )
  more(joined {
    word("o", "perator-pending"),
    word("t", "erminal"),
    word("c", "ommand-line"),
  })
  more(joined {
    { { "x", MODE }, { " visual only", TEXT } },
    { { "!", MODE }, { " insert+command-line", TEXT } },
    { { "n,x", MODE }, { " several modes", TEXT } },
  })
  labelled(
    "Keys",
    joined {
      { { "<C-x>", KEY }, { " Ctrl+x", TEXT } },
      { { "<A-x>", KEY }, { " Alt+x", TEXT } },
      { { "<S-x>", KEY }, { " Shift+x", TEXT } },
    }
  )
  more(joined {
    { { "⏎", KEY }, { " Enter", TEXT } },
    { { "⌫", KEY }, { " Backspace", TEXT } },
    { { "␣", KEY }, { " Space", TEXT } },
    { { "⇥", KEY }, { " Tab", TEXT } },
  })

  local lines, spans = M.wrap(rows, math.huge)
  return { title = M.TITLE, lines = lines, spans = spans, rows = rows }
end

return M
