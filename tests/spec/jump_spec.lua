local jump = require "keymap-helper.jump"

describe("jump.find_line", function()
  local lines = {
    "-- [General]",
    'map("n", ";", ":", "cmd")',
    'map("n", "<leader>gb", "<cmd>Blame<CR>", "blame")',
    'map("n", "<Leader>x", "y")',
  }

  it("finds the line that spells the key, first hit", function()
    eq(3, jump.find_line(lines, "<leader>gb"))
    eq(2, jump.find_line(lines, ";"))
  end)

  it("finds <Leader> written with a capital", function()
    eq(4, jump.find_line(lines, "<leader>x"))
  end)

  it("is nil when the file never names the key", function()
    eq(nil, jump.find_line(lines, "<leader>zz"))
    eq(nil, jump.find_line(lines, ""))
  end)
end)

describe("jump.find_line prefers the map call", function()
  local lines = {
    "-- [Pickers]",
    'map("n", "<leader>cm", fn, "commits") -- telescope git commits -> <leader>fg',
    "-- <leader>fg is also bound in plugins/telescope.lua",
    'local note = "see <leader>fg for files"',
    'vim.keymap.set("n", "<leader>fg", fn, { desc = "live grep" })',
    'telescope_menu("<leader>zz", "Telescope")',
    'map("n", "<leader>other", fn) -- <leader>zz',
  }

  it("skips comments and plain strings for the line where the key is a quoted argument", function()
    eq(5, jump.find_line(lines, "<leader>fg"))
  end)

  it("accepts every map-setting call, single quotes and a space before the comma", function()
    eq(1, jump.find_line({ 'keymap.set("n", "x", f)', "text x" }, "x"))
    eq(3, jump.find_line({ "-- q", "local s = 'q'", "map('n', 'q' , f)" }, "q"))
    eq(1, jump.find_line({ 'vim.api.nvim_set_keymap("n", "<leader>a", "x", {})', 'use "<leader>a"' }, "<leader>a"))
  end)

  it("takes a helper call whose key is quoted and followed by a comma", function()
    eq(6, jump.find_line(lines, "<leader>zz"))
  end)

  it("falls back to the first mention when nothing is a quoted argument", function()
    eq(3, jump.find_line({ "-- top", "x = 1", "-- <leader>q is here", "-- <leader>q again" }, "<leader>q"))
  end)

  it("a callback line that only mentions the key in a comment is not kept", function()
    local code = { "local function menu() -- <leader>fg", 'map("n", "<leader>fg", menu())' }
    eq(2, jump.resolve_line({ file = "f", line = 1, refine = true }, "<leader>fg", code))
  end)
end)

describe("jump.resolve_line", function()
  -- The owner's pattern: a helper builds the callback, the map call (with the key) is further down.
  local lines = {
    "local function telescope_menu(cmd)",
    "  return function()",
    "    vim.cmd(cmd)",
    "  end",
    "end",
    "",
    'map("n", "<leader>f?", telescope_menu("Telescope"), "pick a command")',
  }

  it("keeps an exact line", function()
    eq(7, jump.resolve_line({ file = "f", line = 7 }, "<leader>f?", lines))
    eq(2, jump.resolve_line({ file = "f", line = 2 }, "<leader>f?", lines))
  end)

  it("moves a callback's line to the line that spells the key when it does not", function()
    eq(7, jump.resolve_line({ file = "f", line = 2, refine = true }, "<leader>f?", lines))
  end)

  it("keeps the callback's line when it spells the key, or the file never does", function()
    eq(7, jump.resolve_line({ file = "f", line = 7, refine = true }, "<leader>f?", lines))
    eq(2, jump.resolve_line({ file = "f", line = 2, refine = true }, "<leader>zz", lines))
  end)

  it("searches for the key when no line is known", function()
    eq(7, jump.resolve_line({ file = "f" }, "<leader>f?", lines))
    eq(nil, jump.resolve_line({ file = "f" }, "<leader>zz", lines))
  end)
end)

describe("jump.to", function()
  local notes
  local orig_notify = vim.notify
  local function capture()
    notes = {}
    vim.notify = function(msg)
      notes[#notes + 1] = msg
    end
  end

  it("opens the file on the recorded line", function()
    local dir = tmpdir()
    local file = dir .. "/m.lua"
    vim.fn.writefile({ "a", "b", "c", "d" }, file)
    ok(jump.to({ file = file, line = 3 }, "x"))
    eq(file, vim.api.nvim_buf_get_name(0))
    eq(3, vim.api.nvim_win_get_cursor(0)[1])
    vim.cmd "enew!"
  end)

  it("searches the file for the key when only the file is known", function()
    local dir = tmpdir()
    local file = dir .. "/n.lua"
    vim.fn.writefile({ "-- top", "-- x", 'map("n", "<leader>gb", "y")' }, file)
    ok(jump.to({ file = file }, "<leader>gb"))
    eq(3, vim.api.nvim_win_get_cursor(0)[1])
    vim.cmd "enew!"
  end)

  it("opens a map built by a shared helper on the line that names the key", function()
    local dir = tmpdir()
    local file = dir .. "/h.lua"
    vim.fn.writefile({
      "local function menu(cmd)",
      "  return function() vim.cmd(cmd) end",
      "end",
      "",
      "-- [Pickers]",
      'map("n", "<leader>f?", menu("Telescope"), "pick")',
    }, file)
    ok(jump.to({ file = file, line = 2, refine = true }, "<leader>f?"))
    eq(6, vim.api.nvim_win_get_cursor(0)[1])
    vim.cmd "enew!"
  end)

  it("says why when the location is unknown or the file is gone", function()
    capture()
    eq(false, jump.to(nil, "<leader>gb"))
    eq(false, jump.to({ file = "/nonexistent/x.lua", line = 1 }, "<leader>gb"))
    vim.notify = orig_notify
    eq(2, #notes)
    ok(notes[1]:find("do not know where <leader>gb is defined", 1, true), notes[1])
    ok(notes[2]:find("cannot be read", 1, true), notes[2])
  end)
end)
