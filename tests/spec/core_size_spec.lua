-- The core opens in the window the built-in list opens in: same inner size, same position.
local core = require "keymap-helper.ui.core"
local model = require "keymap-helper.model"
local geometry = require "popup.geometry"
local state =
  dofile(vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h") .. "/fixtures/list_state.lua")()
local view = model.initial_view(state)

local function env_of(cols, lines)
  return { columns = cols, lines = lines, cmdheight = 1, laststatus = 0, showtabline = 0, tabpages = 1 }
end

describe("ui.core.spec size", function()
  it("asks for the inner size the built-in list opens with", function()
    for _, cols in ipairs { 60, 100, 140, 200 } do
      for _, lines in ipairs { 24, 30, 50, 80 } do
        local env = env_of(cols, lines)
        local avail = math.max(20, cols - 6)
        local _, legend_w = require("keymap-helper.ui.keys").footer(avail)
        local r =
          require("keymap-helper.render").render(state, view, { avail = avail, max_width = 96, min_width = legend_w })
        local rect = geometry.list(env, r.width, #r.lines)
        local spec = core.spec(state, view, { title = " Keymaps ", max_width = 96 }, env)
        eq({ rect.width, rect.height }, { spec.width, spec.height }, ("%dx%d"):format(cols, lines))
      end
    end
  end)

  it("is centred by the core where the built-in list is (row one above centre, same column)", function()
    for _, cols in ipairs { 100, 140, 200 } do
      for _, lines in ipairs { 24, 30, 50, 80 } do
        local env = env_of(cols, lines)
        local spec = core.spec(state, view, { title = " Keymaps ", max_width = 96 }, env)
        local want = geometry.list(env, spec.width, spec.height)
        -- popup.geometry.fractional is what opentui.term uses for a window of this size in cells
        local got = geometry.fractional(env, spec.width, spec.height)
        eq({ want.row, want.col }, { got.row, got.col }, ("%dx%d"):format(cols, lines))
      end
    end
  end)

  it("sends the title without the padding the core adds itself", function()
    eq("Keymaps", core.spec(state, view, { title = " Keymaps " }, env_of(100, 50)).title)
  end)
end)
