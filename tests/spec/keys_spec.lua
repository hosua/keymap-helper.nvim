local keys = require "keymap-helper.ui.keys"

local function legend_keys(entries)
  local set = {}
  for _, e in ipairs(entries) do
    for _, k in ipairs(e.keys) do
      set[k] = true
    end
  end
  return set
end

describe("list keys", function()
  it("the full legend names exactly the keys the actions bind", function()
    local expected = {}
    for _, a in pairs(keys.ACTIONS) do
      for _, k in ipairs(a.keys) do
        expected[k] = true
      end
    end
    eq(expected, legend_keys(keys.legend()))
  end)

  it("uses icons, never <CR>", function()
    local text = {}
    for _, e in ipairs(keys.legend()) do
      text[#text + 1] = e.key
    end
    local s = table.concat(text, " ")
    ok(s:find("⏎", 1, true), s)
    ok(not s:find("<CR>", 1, true), s)
    ok(not s:find("<", 1, true), s)
  end)

  it("follows the table: change a key and the legend changes", function()
    local saved = keys.ACTIONS.quit.keys
    keys.ACTIONS.quit.keys = { "x" }
    local list = keys.legend()
    keys.ACTIONS.quit.keys = saved
    ok(legend_keys(list).x)
  end)

  it("drops the least important entries in a narrow editor but keeps q close", function()
    local full_w = select(2, keys.footer())
    local chunks, w, list = keys.footer(60)
    ok(w <= 60, w)
    ok(w < full_w)
    local last = list[#list]
    eq("q", last.key)
    eq("close", last.desc)
    ok(#chunks > 0)
    local tiny = select(3, keys.footer(1))
    eq(1, #tiny)
    eq("q", tiny[1].key)
  end)

  it("binds every legend key in the real list buffer, and nothing else", function()
    local model = require "keymap-helper.model"
    local state = { sections = {} }
    local _, buf = require("keymap-helper.ui.float").open_list(
      state,
      model.initial_view(state),
      { title = "t", max_width = 40, columns = 1 }
    )
    local bound = {}
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(buf, "n")) do
      bound[vim.fn.keytrans(m.lhsraw or vim.keycode(m.lhs))] = true
    end
    vim.cmd "bwipeout!"
    local expected = {}
    for k in pairs(legend_keys(keys.legend())) do
      expected[vim.fn.keytrans(vim.keycode(k))] = true
    end
    eq(expected, bound)
  end)
end)
