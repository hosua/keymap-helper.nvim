local tui = require "keymap-helper.tui"
local commands = require "keymap-helper.commands"

describe("edit command", function()
  it("builds the opentui-nvim run line from the paths it is given", function()
    if not pcall(require, "opentui") then
      print "    skipped: opentui.nvim is not on the runtimepath (set OPENTUI_DIR)"
      return
    end
    eq(
      {
        "run",
        "/p/tui/src/index.tsx",
        "--",
        "--root=/c",
        "--template=t.json",
        "--analysis=/tmp/a",
        "--result=/tmp/r",
      },
      tui.argv {
        plugin_root = "/p",
        root = "/c",
        template = "t.json",
        analysis = "/tmp/a",
        result = "/tmp/r",
      }
    )
    eq({ "run", "/p/tui/src/index.tsx", "--", "--root=/c" }, tui.argv { plugin_root = "/p", root = "/c" })
  end)

  it("is a subcommand and completes", function()
    ok(commands.subcommands.edit)
    ok(vim.tbl_contains(commands.complete("ed", "KeymapHelper ed", 0), "edit"))
  end)

  it("finds the plugin root", function()
    ok(vim.uv.fs_stat(tui.plugin_root() .. "/tui/src/index.tsx"))
  end)
end)

describe("edit as a core app", function()
  local spec = tui.app_spec {
    plugin_root = "/p",
    root = "/c",
    template = "t.json",
    analysis = "/tmp/a",
    columns = 200,
    lines = 50,
  }

  it("describes the window with the app entry and its args", function()
    eq("keymap-helper.edit", spec.id)
    eq("/p/tui/src/app.tsx", spec.entry)
    eq({ root = "/c", plugin_root = "/p", template = "t.json", analysis = "/tmp/a" }, spec.args)
    eq({ 180, 42 }, { spec.width, spec.height })
  end)

  it("never asks for less than the editor's minimum", function()
    local small = tui.app_spec { plugin_root = "/p", root = "/c", columns = 40, lines = 10 }
    eq({ 60, 14 }, { small.width, small.height })
  end)

  it("passes the core's own validator", function()
    local ok, app = pcall(require, "opentui.app")
    if not ok then
      print "    skipped: opentui.nvim is not on the runtimepath (set OPENTUI_DIR)"
      return
    end
    local s = tui.app_spec {
      plugin_root = tui.plugin_root(),
      root = "/c",
      handlers = { saved = function() end },
      on_close = function() end,
    }
    local norm = app.normalize(s)
    eq("keymap-helper.edit", norm.id)
  end)

  it("reports whether the core can run an app", function()
    eq("boolean", type(tui.core_app_available()))
  end)
end)
