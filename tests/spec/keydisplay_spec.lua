local kd = require "keymap-helper.keydisplay"

describe("keydisplay.lhs", function()
  it("shows Enter, Backspace, Space and Tab as icons", function()
    eq("⏎", kd.lhs "<CR>")
    eq("⌫", kd.lhs "<BS>")
    eq("␣", kd.lhs "<Space>")
    eq("⇥", kd.lhs "<Tab>")
  end)

  it("shows Alt as <A-x>, never <M-x>", function()
    eq("<A-x>", kd.lhs "<M-x>")
    eq("<A-S-j>", kd.lhs "<M-S-j>")
  end)

  it("converts inside combos too", function()
    eq("<leader>⏎", kd.lhs "<leader><CR>")
    eq("<leader>␣x", kd.lhs "<leader><Space>x")
    eq("g<A-k>⌫", kd.lhs "g<M-k><BS>")
  end)

  it("leaves everything else alone", function()
    eq("<C-x>", kd.lhs "<C-x>")
    eq("<S-Tab>", kd.lhs "<S-Tab>")
    eq("<leader>gb", kd.lhs "<leader>gb")
    eq("jk", kd.lhs "jk")
  end)
end)
