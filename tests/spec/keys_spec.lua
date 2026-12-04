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

describe("popup.nvim feature check", function()
  local function with_legend(stub, fn)
    local saved = package.loaded["popup.legend"]
    package.loaded["popup.legend"] = stub
    local ok_, err = pcall(fn)
    package.loaded["popup.legend"] = saved
    assert(ok_, err)
  end

  it("is supported with the installed popup.nvim", function()
    eq(true, (keys.supported()))
  end)

  it("says popup.nvim is too old when legend.footer is missing", function()
    with_legend({ rows = function() end }, function()
      local ok_, msg = keys.supported()
      eq(false, ok_)
      ok(msg:find("popup.nvim is too old, update it", 1, true), msg)
      ok(msg:find("legend.footer", 1, true), msg)
      ok(msg:find("e078ff7", 1, true), msg)
    end)
  end)

  it(":KeymapHelper notifies instead of raising, and opens nothing", function()
    with_legend({ rows = function() end }, function()
      local seen
      local notify = vim.notify
      vim.notify = function(msg, level)
        seen = { msg, level }
      end
      -- the built-in list is the one that needs popup.legend; "auto" would pick the core
      local cfg = require("keymap-helper.config").get()
      local backend = cfg.window.backend
      cfg.window.backend = "legacy"
      local win = require("keymap-helper").show()
      cfg.window.backend = backend
      vim.notify = notify
      eq(nil, win)
      eq(vim.log.levels.ERROR, seen[2])
      ok(seen[1]:find("too old", 1, true))
    end)
  end)

  it(":checkhealth reports the same message", function()
    with_legend({}, function()
      local errors = {}
      local health = vim.health
      vim.health = vim.tbl_extend("force", health, {
        error = function(msg)
          errors[#errors + 1] = msg
        end,
      })
      pcall(require("keymap-helper.health").check)
      vim.health = health
      ok(
        vim.tbl_contains(
          vim.tbl_map(function(m)
            return m:find("popup.nvim is too old", 1, true) ~= nil
          end, errors),
          true
        ),
        vim.inspect(errors)
      )
    end)
  end)
end)
