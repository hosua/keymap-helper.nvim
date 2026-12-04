--- The keymap list on the OpenTUI core's `ui.list`: window, folds, cursor, `/` search, focus and
--- the legend all belong to the core. This module only turns the analysed state into a spec
--- (keymap-helper.listspec) and answers the two things a plugin owns: ⏎ on a row jumps to where
--- the map is written, and `d` filters to duplicated keys.
local listspec = require "keymap-helper.listspec"

local M = {}

--- The open handle, if any.
--- @type table|nil
local current

--- @return table|nil handle
local function open_handle()
  if current and current:is_open() then
    return current
  end
  current = nil
  return nil
end

--- Move focus back to the open list.
--- @return table|nil handle nil when no list is open
function M.focus()
  local h = open_handle()
  if h then
    h:focus()
  end
  return h
end

--- Close the open list from anywhere.
--- @return boolean closed
function M.close()
  local h = open_handle()
  if h then
    h:close()
    current = nil
    return true
  end
  return false
end

--- The window the built-in list would open: the same estimate (its renderer at the width the
--- editor allows, the legend's width as the floor), so the core opens with the same inner size
--- and position. `width`/`height` of a core spec are inner cells; the core centres the window
--- exactly where `popup.geometry.list` does.
--- @param state KeymapHelperState
--- @param view KeymapHelperView
--- @param opts { max_width: integer|nil, columns: "auto"|1|2|nil }
--- @param env PopupEnv
--- @return integer width, integer height
function M.size(state, view, opts, env)
  local geometry = require "popup.geometry"
  local avail = math.max(20, env.columns - 6)
  local _, legend_w = require("keymap-helper.ui.keys").footer(avail)
  local r = require("keymap-helper.render").render(state, view, {
    avail = avail,
    columns = opts.columns,
    max_width = opts.max_width or listspec.LAYOUT.max_width,
    min_width = legend_w,
  })
  local rect = geometry.list(env, r.width, #r.lines)
  return rect.width, rect.height
end

--- The `ui.list` spec of the list, sized like the built-in one. Pure given `env`.
--- @param state KeymapHelperState
--- @param view KeymapHelperView
--- @param opts { title: string, columns: "auto"|1|2|nil, max_width: integer|nil }
--- @param env PopupEnv|nil defaults to the live editor
--- @return table spec
function M.spec(state, view, opts, env)
  local spec = listspec.build(state, view, { title = opts.title, columns = opts.columns, max_width = opts.max_width })
  local ok, w, h = pcall(M.size, state, view, opts, env or require("popup.geometry").env())
  if ok then
    spec.width, spec.height = w, h
  end
  return spec
end

--- @param state KeymapHelperState
--- @param view KeymapHelperView
--- @param opts { title: string, columns: "auto"|1|2|nil, max_width: integer|nil }
--- @return table handle
function M.open(state, view, opts)
  local ui = require "opentui.ui"
  local only -- row ids kept by the duplicates filter; nil = all rows
  local jump_to

  local function title()
    return only and (vim.trim(opts.title) .. " · duplicates ") or opts.title
  end

  local spec = M.spec(state, view, opts)
  spec.on_select = function(row, ctx)
    if not row or row.kind ~= "map" then
      return
    end
    jump_to = { loc = row.data and row.data.loc, lhs = row.lhs }
    ctx.handle:close "select"
  end
  spec.on_action = function(action, ctx)
    if action ~= "dups" then
      return
    end
    only = (not only) and listspec.duplicates(state) or nil
    local next_spec = listspec.build(state, view, { only = only })
    for _, s in ipairs(next_spec.sections) do
      ctx.handle:set_rows(s.id, s.groups)
    end
    ctx.handle:set_title(vim.trim(title()))
    if only and vim.tbl_isempty(only) then
      vim.notify("keymap-helper: no key is mapped twice in the same mode", vim.log.levels.INFO)
    end
  end
  spec.on_close = function()
    current = nil
    local target = jump_to
    jump_to = nil
    if target then
      local function go()
        require("keymap-helper.jump").to(target.loc, target.lhs)
      end
      -- the core hands the cursor back before on_close, so the file can open at once
      if require("opentui.ui").features.close_restores_focus then
        go()
      else
        vim.schedule(go)
      end
    end
  end

  current = ui.list(spec)
  return current
end

return M
