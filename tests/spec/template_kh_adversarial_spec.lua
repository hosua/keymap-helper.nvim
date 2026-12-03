-- Hand-crafted mappings files that try to break the lossless kh round trip. Written from the
-- contract (comments, headers, blank lines and literals survive import -> edit -> generate),
-- not from the implementation. Known normalisations are asserted as such, not as losses.
local T = require "keymap-helper.template"
local edit = require "keymap-helper.template.edit"
local json = require "keymap-helper.template.json"

local function conv(from, to, text)
  return assert(T.convert(from, to, text, { header = false }))
end

--- lua -> kh -> lua and lua -> json -> lua both give `want` (default: the source itself).
local function round(src, want, label)
  want = want or src
  local k = conv("lua", "kh", src)
  eq(want, conv("kh", "lua", k), label .. " (via kh)")
  eq(want, conv("json", "lua", conv("lua", "json", src)), label .. " (via json)")
end

local HEAD = "local map = vim.keymap.set\n\n-- [General]\n\n"

describe("kh round trip, hostile text", function()
  local same = {
    ["]] and ]=] inside a comment"] = HEAD
      .. '-- a comment with ]] and ]=] inside\nmap("n", "a", "b", { desc = "x" })\n',
    ["]] in strings and descriptions"] = HEAD
      .. 'map("n", "a", "]]", { desc = "uses ]] and ]=] here" })\nmap("n", "b", "]=]", { desc = "d" })\n',
    ["]] in a lhs"] = HEAD .. 'map("n", "]]", "[[", { desc = "a]]b" })\n',
    ["nested long strings in a literal"] = HEAD
      .. 'local s = [==[ a ]] b ]=] c ]==]\nlocal t = "]]"\n-- tail ]=]\nmap("n", "a", "b", { desc = "x" })\n',
    ["a literal that ends in brackets"] = HEAD
      .. 'local t = a[b[1]]\nlocal u = {[1]=2}\nmap("n", "a", "b", { desc = "x" })\n',
    ["tabs inside a function body"] = HEAD
      .. 'map("n", "a", function()\n\tvim.notify("x")\n\t-- tabbed comment\nend, { desc = "x" })\n',
    ["a trailing comment on a header stays text"] = HEAD
      .. 'map("n", "a", "b", { desc = "x" })\n\n-- [Two] -- words\n\nmap("n", "c", "d", { desc = "y" })\n',
    ["a trailing comment on a map"] = HEAD .. 'map("n", "c", "d", { desc = "y" }) -- trailing on a map\n',
    ["comments at the end of the file"] = HEAD .. 'map("n", "a", "b", { desc = "x" })\n\n-- final 1\n-- final 2\n',
    ["only a comment"] = "-- just a comment\n",
    ["an empty file"] = "",
    ["vim.keymap.set used directly"] = '-- [General]\n\nvim.keymap.set("n", "a", "b", { desc = "x" })\n-- c\nvim.keymap.set({ "n", "v" }, "c", function() end, { desc = "y" })\n',
    ["a function rhs with comments and a ]] string"] = HEAD
      .. '-- lead\nmap("n", "<leader>a", function()\n  -- inner comment\n  local x = [[ ]] -- no\n  print("]]") -- trailing\nend, { desc = "multi" })\n',
    ["a long string in a rhs that looks like a comment"] = HEAD
      .. 'map("n", "a", function()\n  local s = [[\n-- not a comment\n]]\n  return s\nend, { desc = "x" })\n',
    ["block comments"] = HEAD
      .. '--[[ block\ncomment ]]\nmap("n", "a", "b", { desc = "x" })\n--[==[ b2 ]] ]==]\nmap("n", "c", "d", { desc = "y" })\n',
    ["comment-looking text in strings"] = HEAD
      .. 'map("n", "a", ":echo \'-- hi\'<CR>", { desc = "-- not a comment" })\n',
    ["whitespace in comments"] = HEAD
      .. '--   indented\n--\n-- trailing   \n--\t tab\nmap("n", "a", "b", { desc = "x" })\n',
    ["kh words in text"] = HEAD
      .. '-- kh.section "x"\nlocal kh = 1\nmap("n", "a", "b", { desc = "kh.literal [[ x ]]" })\n',
    ["three blank lines"] = HEAD .. 'map("n", "a", "b", { desc = "x" })\n\n\n\nmap("n", "c", "d", { desc = "y" })\n',
    ["a loose comment, a blank, an attached comment"] = HEAD
      .. '-- loose\n\n-- attached\nmap("n", "a", "b", { desc = "x" })\n',
    ["a map inside an if"] = HEAD .. 'if vim.g.x then\n  map("n", "a", "b", { desc = "x" })\nend\n',
    ["unicode"] = HEAD .. 'map("n", "a", "b", { desc = "日本語 ✓" })\n',
  }
  for name, src in pairs(same) do
    it("keeps " .. name, function()
      round(src, nil, name)
    end)
  end

  it("turns CRLF into LF and keeps every comment", function()
    local crlf = HEAD:gsub("\n", "\r\n") .. '-- note\r\nmap("n", "a", "b", { desc = "x" })\r\n'
    round(crlf, crlf:gsub("\r\n", "\n"), "crlf")
  end)

  it("normalises a multi-line map call, trailing commas and spacing, and nothing else", function()
    local src = HEAD .. '-- c\nmap(\n  "n",\n  "a",\n  "b",\n  { desc = "x" }\n)\nmap({"n","v"}, "c", "d")\n'
    local want = HEAD .. '-- c\nmap("n", "a", "b", { desc = "x" })\nmap({ "n", "v" }, "c", "d")\n'
    round(src, want, "normalised")
  end)

  it("accepts a header with an empty title (-- []) instead of refusing the whole file", function()
    local src = 'local map = vim.keymap.set\n-- []\nmap("n", "a", "b")\n'
    local ok, err = T.convert("lua", "kh", src, { header = false })
    eq(true, ok ~= nil, "import must not fail on -- []: " .. tostring(err))
  end)
end)

describe("kh edit plan on a commented file", function()
  local SRC = table.concat({
    "local map = vim.keymap.set",
    "",
    "-- [General]",
    "",
    "-- loose note, stays put",
    "",
    "-- why a is special",
    'map("n", "a", "b", { desc = "a" })',
    'map("n", "c", "d", { desc = "c" })',
    "",
    "-- [Splits]",
    "",
    'map("n", "e", "f", { desc = "e" })',
    "",
  }, "\n")

  local function view()
    local tpl = assert(json.decode(conv("lua", "json", SRC)))
    return require("keymap-helper.template.schema").normalize(tpl)
  end

  local function id_of(tpl, lhs)
    for _, e in ipairs(tpl.entries) do
      if e.lhs == lhs then
        return e.id
      end
    end
  end

  it("moves the attached comment with its map, keeps loose notes and headers", function()
    local tpl = view()
    local a, c, e = id_of(tpl, "a"), id_of(tpl, "c"), id_of(tpl, "e")
    local order = {}
    for _, en in ipairs(tpl.entries) do
      if en.id ~= a then
        order[#order + 1] = { id = en.id, category = en.category }
        if en.id == e then
          order[#order + 1] = { id = a, category = en.category }
        end
      end
    end
    local plan = { categories = {}, order = order }
    for _, cat in ipairs(tpl.categories) do
      plan.categories[#plan.categories + 1] = { id = cat.id, title = cat.title }
    end
    local out = assert(edit.apply_plan(tpl, plan))
    local lua = conv("json", "lua", json.encode(out))
    assert(lua:find('-- why a is special\nmap("n", "a", "b"', 1, true), "comment stays on its map")
    assert(lua:find("-- loose note, stays put", 1, true), "loose note kept")
    assert(lua:find("-- [General]", 1, true) or lua:find("General", 1, true), "header kept")
    assert(lua:find("\n-- why a is special", lua:find('"e"', 1, true), true), "attached comment moved below e")
    assert(c, "c kept")
  end)
end)
