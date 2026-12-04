local origin = require "keymap-helper.origin"

local function ctx(over)
  return vim.tbl_extend("force", {
    tracked = {},
    lazy_keys = {},
    index = {},
    getinfo = function() end,
    callback_loc = function() end,
    scriptinfo = function() end,
  }, over or {})
end

describe("origin.location", function()
  local map = { mode = "n", lhs = "<Space>a" }

  it("prefers the track() registry: file and line", function()
    local c = ctx {
      tracked = { ["n<Space>a"] = { source = "/c/init.lua", line = 12 } },
      callback_loc = function()
        return "/other.lua", 1
      end,
    }
    eq({ file = "/c/init.lua", line = 12 }, origin.location(map, { kind = "config" }, c))
  end)

  it("uses where the callback was defined", function()
    local c = ctx {
      callback_loc = function()
        return "/p/lua/p.lua", 40
      end,
    }
    eq({ file = "/p/lua/p.lua", line = 40 }, origin.location(vim.tbl_extend("force", map, { callback = print }), {}, c))
  end)

  it("skips lazy.nvim's stub callback and falls through to the script id", function()
    local c = ctx {
      callback_loc = function()
        return "/x/lazy.nvim/lua/lazy/core/handler/keys.lua", 9
      end,
      scriptinfo = function(sid)
        return sid == 7 and "/c/plugin.vim" or nil
      end,
    }
    local m = vim.tbl_extend("force", map, { callback = print, sid = 7, lnum = 3 })
    eq({ file = "/c/plugin.vim", line = 3 }, origin.location(m, {}, c))
  end)

  it("marks a config file's callback and script-id lines as approximate, so the jump can refine them", function()
    local c = ctx {
      callback_loc = function()
        return "/c/lua/mappings.lua", 277
      end,
    }
    local m = vim.tbl_extend("force", map, { callback = print })
    eq({ file = "/c/lua/mappings.lua", line = 277, refine = true }, origin.location(m, { kind = "config" }, c))
    local c2 = ctx {
      scriptinfo = function()
        return "/c/plugin/x.vim"
      end,
    }
    eq(
      { file = "/c/plugin/x.vim", line = 3, refine = true },
      origin.location(vim.tbl_extend("force", map, { sid = 7, lnum = 3 }), { kind = "config" }, c2)
    )
  end)

  it("never marks the track() registry's exact line", function()
    local c = ctx { tracked = { ["n<Space>a"] = { source = "/c/init.lua", line = 12 } } }
    eq({ file = "/c/init.lua", line = 12 }, origin.location(map, { kind = "config" }, c))
  end)

  it("falls back to the file of a text-index hit, without a line", function()
    eq({ file = "/c/lua/mappings.lua" }, origin.location(map, { kind = "config", file = "/c/lua/mappings.lua" }, ctx()))
  end)

  it("is nil when nothing says where the map is written", function()
    eq(nil, origin.location(map, { kind = "unknown" }, ctx()))
  end)
end)
