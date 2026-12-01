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

--- @param opts { root: string|nil }|nil
function M.edit(opts)
  opts = opts or {}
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
