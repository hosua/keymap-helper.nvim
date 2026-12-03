local intro = require "keymap-helper.intro"

local function spans_of(built, row)
  return vim.tbl_filter(function(s)
    return s.row == row
  end, built.spans)
end

--- "hl:text" for every span on a row, in order.
local function painted(built, row)
  local out = {}
  for _, s in ipairs(spans_of(built, row)) do
    out[#out + 1] = s.hl:gsub("^KeymapHelper", "") .. ":" .. built.lines[row + 1]:sub(s.col_start + 1, s.col_end)
  end
  return out
end

describe("intro.describe_key", function()
  it("shows nil as the default leader", function()
    eq("\\ (default)", intro.describe_key(nil))
  end)

  it("shows space as the icon and its name", function()
    eq("␣ (Space)", intro.describe_key " ")
  end)

  it("leaves plain keys alone", function()
    eq(",", intro.describe_key ",")
  end)

  it("uses the same icons as the rows", function()
    eq("⇥", intro.describe_key "\t")
  end)
end)

describe("intro.build", function()
  it("has the fixed title", function()
    eq("How to read this list", intro.build(" ", nil).title)
  end)

  it("says what is actually set, not what a leader is for", function()
    local lines = intro.build(" ", nil).lines
    eq('    <leader>       ␣ (Space)    vim.g.mapleader = " "', lines[1])
    eq("    <localleader>  \\ (default)  vim.g.maplocalleader is unset", lines[2])
    for _, l in ipairs(lines) do
      ok(not l:find("prefix for", 1, true), l)
    end
  end)

  it("shows a set localleader and an unset leader", function()
    local lines = intro.build(nil, ",").lines
    ok(lines[1]:find("vim.g.mapleader is unset", 1, true), lines[1])
    ok(lines[2]:find('vim.g.maplocalleader = ","', 1, true), lines[2])
  end)

  it("colours the mode letter as part of the word", function()
    local b = intro.build(" ", nil)
    eq({ "IntroLabel:Modes   ", "Mode:n", "Intro:ormal", "Intro: · ", "Mode:i", "Intro:nsert" }, {
      unpack(painted(b, 3), 1, 6),
    })
    ok(b.lines[5]:find("perator-pending", 1, true))
    local words = table.concat(b.lines, "\n")
    for _, w in ipairs { "ormal", "nsert", "isual+select", "elect", "perator-pending", "erminal", "ommand-line" } do
      ok(words:find(w, 1, true), w)
    end
  end)

  it("keeps letters that are not part of a word as their own coloured text", function()
    local b = intro.build(" ", nil)
    eq({ "Mode:x", "Intro: visual only" }, { unpack(painted(b, 5), 1, 2) })
    ok(table.concat(painted(b, 5), "|"):find("Mode:!|Intro: insert+command-line", 1, true))
    ok(table.concat(painted(b, 5), "|"):find("Mode:n,x|Intro: several modes", 1, true))
  end)

  it("lists Alt only as <A-x> and puts the key tokens in the key group", function()
    local b = intro.build(" ", nil)
    local text = table.concat(b.lines, "\n")
    ok(not text:find("<M-", 1, true))
    ok(text:find("<A-x> Alt+x", 1, true))
    local keys = table.concat(painted(b, 6), "|") .. "|" .. table.concat(painted(b, 7), "|")
    for _, tok in ipairs { "Key:<C-x>", "Key:<A-x>", "Key:<S-x>", "Key:⏎", "Key:⌫", "Key:␣", "Key:⇥" } do
      ok(keys:find(tok, 1, true), tok)
    end
    ok(painted(b, 6)[1]:find("IntroLabel:Keys", 1, true))
  end)
end)

describe("intro.wrap", function()
  local built = intro.build(" ", nil)

  it("is the full-width text when the window is wide", function()
    local lines, spans = intro.wrap(built.rows, 200)
    eq(built.lines, lines)
    eq(built.spans, spans)
  end)

  it("wraps every line to the width, hanging under the label", function()
    for _, w in ipairs { 60, 48, 40 } do
      local lines = intro.wrap(built.rows, w)
      -- the two leader lines are one unit; the window clips them
      for i = 3, #lines do
        ok(vim.fn.strdisplaywidth(lines[i]) <= w, w .. ": " .. lines[i])
      end
      local text = table.concat(lines, "\n")
      for _, word in ipairs { "several modes", "insert+command-line", "Backspace", "⇥ Tab" } do
        ok(text:find(word, 1, true), w .. " lost " .. word)
      end
    end
    local lines = intro.wrap(built.rows, 40)
    ok(#lines > #built.lines)
    for i = 3, #lines do
      -- continuation lines hang under the words, never back at the label
      ok(not lines[i]:find "^    %S" or lines[i]:find "^    Modes" or lines[i]:find "^    Keys", lines[i])
    end
  end)

  it("keeps the spans on the right text after wrapping", function()
    local lines, spans = intro.wrap(built.rows, 40)
    local colored = {}
    for _, s in ipairs(spans) do
      local text = lines[s.row + 1]:sub(s.col_start + 1, s.col_end)
      eq(s.col_end <= #lines[s.row + 1], true)
      if s.hl == "KeymapHelperMode" then
        colored[#colored + 1] = vim.trim(text)
      end
    end
    for _, letter in ipairs { "n", "i", "v", "s", "o", "t", "c", "x", "!", "n,x" } do
      ok(vim.tbl_contains(colored, letter), letter)
    end
  end)
end)

describe("intro highlight groups", function()
  it("uses only guarded muted groups or the plugin's own groups, never a built-in", function()
    local highlights = require "keymap-helper.highlights"
    local allowed = {}
    for _, g in ipairs(highlights.MUTED) do
      allowed[g] = true
    end
    for _, g in ipairs { "KeymapHelperIntroLabel", "KeymapHelperKey", "KeymapHelperMode" } do
      allowed[g] = true
    end
    for _, args in ipairs { { nil, nil }, { " ", "," }, { "\\", nil } } do
      local built = intro.build(args[1], args[2])
      for _, s in ipairs(built.spans) do
        ok(allowed[s.hl] == true, "unguarded group in intro: " .. tostring(s.hl))
      end
    end
  end)
end)
