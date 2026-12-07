--- `:KeymapHelper edit`: the terminal UI (tui/) in a floating terminal.
---
--- The UI is an app for the shared opentui.nvim binary (`opentui-nvim run <entry> -- args`),
--- so there is no bun and no node_modules at run time. The window (centered title, popup.nvim
--- float) comes from `require("opentui").open`. The live nvim hands the UI an analysis
--- snapshot through a temp file (template/live.lua), so the UI does not start a scratch
--- nvim. When the snapshot cannot be built the UI falls back to `kh-template analyze`.
local M = {}

--- @return string
function M.plugin_root()
  return vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h")
end

--- The arguments for the opentui binary that start the UI. Pure.
--- @param o { plugin_root: string, root: string, template: string|nil, analysis: string|nil, result: string|nil }
--- @return string[]
function M.argv(o)
  local app = { "--root=" .. o.root }
  if o.template then
    app[#app + 1] = "--template=" .. o.template
  end
  if o.analysis then
    app[#app + 1] = "--analysis=" .. o.analysis
  end
  if o.result then
    app[#app + 1] = "--result=" .. o.result
  end
  return require("opentui").argv("run", { _ = { o.plugin_root .. "/tui/src/index.tsx" }, ["--"] = app })
end

local function say(title, lines, danger)
  local chunks = vim.tbl_map(function(l)
    return { { l } }
  end, lines)
  require("popup.confirm").open {
    title = title,
    danger = danger,
    lines = chunks,
    choices = { { key = "q", label = "close" } },
    on_choice = function() end,
  }
end

--- The `ui.app` spec of the editor. Pure: handlers and `on_close` are passed in.
--- @param o { plugin_root: string, root: string, template: string|nil, analysis: string|nil, handlers: table|nil, on_close: function|nil, columns: integer|nil, lines: integer|nil }
--- @return table
function M.app_spec(o)
  local args = { root = o.root, plugin_root = o.plugin_root }
  args.template = o.template
  args.analysis = o.analysis
  return {
    id = "keymap-helper.edit",
    title = "keymap-helper edit",
    entry = o.plugin_root .. "/tui/src/app.tsx",
    args = args,
    handlers = o.handlers or {},
    on_close = o.on_close,
    width = math.max(60, math.floor((o.columns or vim.o.columns) * 0.9)),
    height = math.max(14, math.floor((o.lines or vim.o.lines) * 0.85)),
  }
end

--- Whether the core can run the editor as a `ui.app` (feature flag and the binary).
--- @return boolean
function M.core_app_available()
  local ok, ui = pcall(function()
    require "opentui"
    return require "opentui.ui"
  end)
  if not ok or not (ui.features and ui.features.app) then
    return false
  end
  local built, build = pcall(require, "opentui.build")
  return built and vim.fn.executable(build.bin()) == 1
end

local function notify_saved()
  vim.notify(
    "keymap-helper: the template and the mappings file were saved. Restart nvim to load them "
      .. "(:source lua/mappings.lua re-applies maps but keeps ones you deleted).",
    vim.log.levels.WARN
  )
end

--- The editor on the core's `ui.app`.
local function edit_app(root, cfg)
  local tmp = vim.fn.tempname()
  vim.fn.mkdir(tmp, "p")
  local analysis
  local ok, snap = pcall(require("keymap-helper.template.live").snapshot)
  if ok then
    analysis = tmp .. "/analysis.json"
    vim.fn.writefile({ vim.json.encode(snap) }, analysis)
  end
  local saved = false
  require("opentui.ui").app(M.app_spec {
    plugin_root = M.plugin_root(),
    root = root,
    template = cfg.template.path,
    analysis = analysis,
    handlers = {
      saved = function()
        saved = true
        return true
      end,
    },
    on_close = function(reason)
      vim.fn.delete(tmp, "rf")
      if saved and reason ~= "error" then
        notify_saved()
      end
    end,
  })
end

--- @param opts { root: string|nil }|nil
function M.edit(opts)
  opts = opts or {}
  if M.core_app_available() then
    local cfg = require("keymap-helper.config").get()
    return edit_app((opts.root or vim.fn.stdpath "config"):gsub("/+$", ""), cfg)
  end
  local has_opentui = pcall(require, "opentui")
  if not has_opentui then
    return say("keymap-helper", {
      "opentui.nvim is not installed.",
      "The editor runs on its binary. Add `hosua/opentui.nvim` to the plugin's dependencies,",
      "then run :KeymapHelper edit again.",
    }, true)
  end
  local plugin_root = M.plugin_root()
  local cfg = require("keymap-helper.config").get()
  local root = (opts.root or vim.fn.stdpath "config"):gsub("/+$", "")
  local tmp = vim.fn.tempname()
  vim.fn.mkdir(tmp, "p")
  local analysis
  local ok, snap = pcall(require("keymap-helper.template.live").snapshot)
  if ok then
    analysis = tmp .. "/analysis.json"
    vim.fn.writefile({ vim.json.encode(snap) }, analysis)
  end
  local result = tmp .. "/result.json"
  local args = M.argv {
    plugin_root = plugin_root,
    root = root,
    template = cfg.template.path,
    analysis = analysis,
    result = result,
  }
  -- The keys change with the mode (move, mark, pick, confirm...), so the UI publishes the
  -- current mode's keys through $OPENTUI_NVIM_LEGEND and opentui redraws the footer.
  require("opentui").open(args, {
    title = "keymap-helper edit",
    on_exit = function(code)
      local saved = false
      local fh = io.open(result, "r")
      if fh then
        local text = fh:read "*a"
        fh:close()
        local decoded, d = pcall(vim.json.decode, text)
        saved = decoded and type(d) == "table" and d.saved == true
      end
      vim.fn.delete(tmp, "rf")
      if code ~= 0 then
        return
      end
      if saved then
        vim.notify(
          "keymap-helper: the template and the mappings file were saved. Restart nvim to load them "
            .. "(:source lua/mappings.lua re-applies maps but keeps ones you deleted).",
          vim.log.levels.WARN
        )
      end
    end,
  })
end

return M
