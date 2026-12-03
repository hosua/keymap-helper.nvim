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
