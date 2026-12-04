--- The one place that decides how the keymap list is drawn.
---
--- "core": the OpenTUI core's `ui.list` (keymap-helper.ui.core).
--- "legacy": this plugin's own renderer on popup.nvim (keymap-helper.ui.float), the reference
--- the core is tested against (same frame at 100, 140 and 200 columns). `window.backend = "auto"`
--- picks the core when `require("opentui.ui").features` names every item of `M.REQUIRED` and the
--- binary exists, and this renderer otherwise, silently.
local M = {}

--- What the core must offer before "auto" prefers it. Names are `opentui.ui.features` flags.
M.REQUIRED = {
  "groups", -- titled groups inside a section, as cursor stops, that stay together in a column
  "subtitle", -- `Title (N)  ·  subtitle`, count over rows only
  "section_style", -- "inline": the old header, blocks and spacing
  "intro_title", -- the intro's own title
  "intro_collapsed", -- the intro starts folded
  "intro_segs", -- styled intro lines that wrap at their separators
  "row_columns", -- modes padded to a fixed width, key column shared by every open section
  "label_min", -- a label keeps this much before the layout goes to one column
  "max_width", -- the window is sized to its content up to this width
  "select_desc", -- the word for ⏎ in the legend
  "close_restores_focus", -- ctx.handle:close() returns to the calling window at once
}

--- @alias KeymapHelperBackend "core"|"legacy"

--- Pure. `env.features` is what the installed core says it offers (nil = no `features` table).
--- @param option "auto"|"core"|"legacy"|nil window.backend
--- @param env { has_core: boolean, features: table<string, boolean>|nil, bin_ok: boolean|nil } bin_ok false = the opentui-nvim binary is missing
--- @return KeymapHelperBackend backend
--- @return string|nil why when "core" was asked for and is not available
function M.choose(option, env)
  option = option or "auto"
  if option == "legacy" then
    return "legacy"
  end
  if not env.has_core then
    return "legacy", option == "core" and "opentui.nvim is not installed" or nil
  end
  if env.bin_ok == false then
    return "legacy",
      option == "core" and "the opentui-nvim binary is not built (run :OpenTUI build, it needs bun)" or nil
  end
  if option == "core" then
    return "core"
  end
  for _, name in ipairs(M.REQUIRED) do
    if not (env.features and env.features[name]) then
      return "legacy"
    end
  end
  return "core"
end

--- Features the missing pieces of the installed core, for health and tests.
--- @param features table<string, boolean>|nil
--- @return string[] missing
function M.missing(features)
  local out = {}
  for _, name in ipairs(M.REQUIRED) do
    if not (features and features[name]) then
      out[#out + 1] = name
    end
  end
  return out
end

--- @return { has_core: boolean, features: table|nil, bin_ok: boolean|nil }
local function environment()
  local ok, ui = pcall(require, "opentui.ui")
  local has_core = ok and type(ui) == "table" and type(ui.list) == "function"
  local bin_ok
  if has_core then
    local built, build = pcall(require, "opentui.build")
    bin_ok = built and vim.fn.executable(build.bin()) == 1 or false
  end
  return { has_core = has_core, features = ok and ui.features or nil, bin_ok = bin_ok }
end

--- Backend for the current config and editor.
--- @return KeymapHelperBackend, string|nil
function M.backend()
  local cfg = require("keymap-helper.config").get()
  return M.choose(cfg.window.backend, environment())
end

local function impl(backend)
  return backend == "core" and require "keymap-helper.ui.core" or require "keymap-helper.ui.float"
end

--- Move focus back to the open list, whichever backend drew it.
--- @return integer|table|nil win the window (legacy) or the core's handle; nil when none is open
function M.focus()
  return require("keymap-helper.ui.core").focus() or require("keymap-helper.ui.float").focus_list()
end

--- Close the open list from anywhere.
--- @return boolean closed
function M.close()
  local a = require("keymap-helper.ui.core").close()
  local b = require("keymap-helper.ui.float").close_list()
  return a or b
end

--- Open the list.
--- @param state KeymapHelperState
--- @param view KeymapHelperView
--- @param opts { title: string, max_width: integer, columns: "auto"|1|2|nil }
--- @return integer|table|nil win the window (legacy) or the core's handle
function M.open(state, view, opts)
  local backend, why = M.backend()
  if why then
    vim.notify("keymap-helper: using the built-in list: " .. why, vim.log.levels.WARN)
  end
  if backend == "core" then
    return impl("core").open(state, view, opts)
  end
  local supported, msg = require("keymap-helper.ui.keys").supported()
  if not supported then
    vim.notify(msg, vim.log.levels.ERROR)
    return nil
  end
  return (impl("legacy").open_list(state, view, opts))
end

return M
