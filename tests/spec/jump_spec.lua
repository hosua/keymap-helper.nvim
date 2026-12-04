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
