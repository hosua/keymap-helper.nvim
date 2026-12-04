local list = require "keymap-helper.ui.list"

local ALL = {}
for _, name in ipairs(list.REQUIRED) do
  ALL[name] = true
end

describe("ui.list.choose", function()
  it("stays on the built-in list while the core lacks something the list needs", function()
    eq("legacy", (list.choose("auto", { has_core = true, features = nil })))
    local partial = vim.deepcopy(ALL)
    partial.groups = nil
    eq("legacy", (list.choose("auto", { has_core = true, features = partial })))
    eq({ "groups" }, list.missing(partial))
  end)

  it("moves to the core by itself once every required feature is offered", function()
    eq("core", (list.choose("auto", { has_core = true, features = ALL })))
    eq({}, list.missing(ALL))
  end)

  it("'core' forces the core, 'legacy' forces the built-in list", function()
    eq("core", (list.choose("core", { has_core = true, features = nil })))
    eq("legacy", (list.choose("legacy", { has_core = true, features = ALL })))
  end)

  it("falls back, and says why, when 'core' is asked for and opentui.nvim is missing", function()
    local backend, why = list.choose("core", { has_core = false })
    eq("legacy", backend)
    ok(why and why:find("opentui.nvim", 1, true), tostring(why))
    eq({ "legacy", nil }, { list.choose("auto", { has_core = false }) })
  end)

  it("falls back, and says why, when the core is installed but its binary is not built", function()
    local backend, why = list.choose("core", { has_core = true, features = ALL, bin_ok = false })
    eq("legacy", backend)
    ok(why and why:find("binary", 1, true) and not why:find("\n", 1, true), tostring(why))
    -- auto never warns: it only moves to the core when everything is there
    eq({ "legacy", nil }, { list.choose("auto", { has_core = true, features = ALL, bin_ok = false }) })
    eq("core", (list.choose("core", { has_core = true, bin_ok = true })))
  end)

  it("defaults to auto, and the config rejects any other word", function()
    local config = require "keymap-helper.config"
    eq("auto", config.defaults.window.backend)
    local ok_call = pcall(config.resolve, { window = { backend = "fancy" } })
    eq(false, ok_call)
    config.resolve {}
  end)
end)
