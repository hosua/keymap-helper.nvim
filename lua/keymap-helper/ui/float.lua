--- The only module that opens windows: the keymap list and the startup hint,
--- both on popup.nvim's float layer.
local float = require "popup.float"
local geometry = require "popup.geometry"

local M = {}

local NS = vim.api.nvim_create_namespace "keymap_helper"

--- The open list, if any. There is at most one.
--- @type { win: integer, buf: integer }|nil
local current

--- Make `win` modal: whenever focus lands anywhere else, put it back.
--- Floats are exempt, because everything keymap-helper opens while the list
--- is up (the editor terminal, confirm questions, popup menus) is a float.
--- The autocmd group dies with the window, however the window dies.
--- @param win integer
--- @param buf integer
local function make_modal(win, buf)
  local group = vim.api.nvim_create_augroup("KeymapHelperModal" .. win, { clear = true })
  local pending = false
  local function pull_back()
    if pending then
      return
    end
    pending = true
    vim.schedule(function()
      pending = false
      if not vim.api.nvim_win_is_valid(win) then
        return
      end
      local cur = vim.api.nvim_get_current_win()
      if cur == win or vim.api.nvim_win_get_config(cur).relative ~= "" or vim.fn.getcmdwintype() ~= "" then
        return
      end
      pcall(vim.api.nvim_set_current_win, win)
    end)
  end
  vim.api.nvim_create_autocmd({ "WinLeave", "WinEnter" }, { group = group, callback = pull_back })
  -- :split, :vsplit and :tab split in the list copy the window, buffer
  -- included. Close every such copy so none is left showing a dead list.
  local function close_copies()
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    for _, w in ipairs(vim.fn.win_findbuf(buf)) do
      if w ~= win and vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative == "" then
        pcall(vim.api.nvim_win_close, w, true)
      end
    end
  end
  vim.api.nvim_create_autocmd({ "WinNew", "BufWinEnter" }, {
    group = group,
    callback = function()
      vim.schedule(close_copies)
    end,
  })
  local function teardown()
    pcall(vim.api.nvim_del_augroup_by_id, group)
    vim.schedule(function()
      close_copies()
      if vim.api.nvim_buf_is_valid(buf) and #vim.fn.win_findbuf(buf) == 0 then
        pcall(vim.api.nvim_buf_delete, buf, { force = true })
      end
    end)
    if current and current.win == win then
      current = nil
    end
  end
  vim.api.nvim_create_autocmd("WinClosed", { pattern = tostring(win), once = true, callback = teardown })
  vim.api.nvim_create_autocmd("BufWipeout", { buffer = buf, once = true, callback = teardown })
end

--- Move focus back to the open list.
--- @return integer|nil win nil when no list is open
function M.focus_list()
  if current and vim.api.nvim_win_is_valid(current.win) then
    vim.api.nvim_set_current_win(current.win)
    return current.win
  end
  current = nil
  return nil
end

--- Close the open list from anywhere.
--- @return boolean closed false when none was open
function M.close_list()
  if current and vim.api.nvim_win_is_valid(current.win) then
    vim.api.nvim_win_close(current.win, true)
    current = nil
    return true
  end
  current = nil
  return false
end

local NS_SEL = vim.api.nvim_create_namespace "keymap_helper_selection"

--- Scrollable, focused float holding the rendered list. Owns the fold
--- state and the cursor: every toggle or resize re-renders, repaints and
--- re-lays-out the window (the width follows the content).
--- @param state KeymapHelperState
--- @param view KeymapHelperView
--- @param opts { title: string, max_width: integer, columns: "auto"|1|2|nil }
--- @return integer win, integer buf
function M.open_list(state, view, opts)
  local render = require "keymap-helper.render"
  local model = require "keymap-helper.model"
  local nav = require "keymap-helper.nav"
  local keys = require "keymap-helper.ui.keys"

  --- Render for the current editor size.
  local function compute()
    local env = geometry.env()
    local avail = math.max(20, env.columns - 6)
    local chunks, legend_w = keys.footer(avail)
    local out = render.render(state, view, {
      avail = avail,
      columns = opts.columns,
      max_width = opts.max_width,
      min_width = legend_w,
    })
    return out, geometry.list(env, out.width, #out.lines), chunks
  end

  local r, rect, footer = compute()
  -- winhl keeps the list on the theme's own float groups instead of popup's
  -- Popup* links. "EndOfBuffer:" is what style = "minimal" sets itself, and
  -- an explicit winhl replaces it.
  local f = float.open {
    rect = rect,
    lines = r.lines,
    spans = r.spans,
    ns = NS,
    title = opts.title,
    title_pos = "center",
    footer = footer,
    footer_pos = "center",
    border = "rounded",
    filetype = "keymap-helper",
    -- Search matches use opentui's readable search groups when the core has them (light themes
    -- paint light text on yellow otherwise).
    winhl = (function()
      local ok, theme = pcall(require, "opentui.theme")
      if ok and type(theme.SEARCH_WINHL) == "string" and theme.SEARCH_WINHL ~= "" then
        pcall(theme.resolve)
        return "EndOfBuffer:," .. theme.SEARCH_WINHL
      end
      return "EndOfBuffer:"
    end)(),
    -- winfixbuf makes :buffer in the list window an error instead of
    -- swapping the list's buffer out from under it. The selected row is
    -- drawn by extmarks (two columns share a line), so no cursorline.
    wo = { cursorline = false, winfixbuf = true },
  }
  local win, buf = f.win, f.buf

  local function mark(row, c0, c1, hl, priority)
    pcall(vim.api.nvim_buf_set_extmark, buf, NS_SEL, row, c0, { end_col = c1, hl_group = hl, priority = priority })
  end

  --- Entry index under the cursor.
  local function cursor_index()
    local pos = vim.api.nvim_win_get_cursor(win)
    return nav.index_at(r.sel, pos[1] - 1, pos[2])
  end

  --- Light the selected row, and the whole scope when it is a header.
  local function highlight()
    vim.api.nvim_buf_clear_namespace(buf, NS_SEL, 0, -1)
    local e = r.sel[cursor_index() or 0]
    if not e then
      return
    end
    for _, range in ipairs(e.scope) do
      mark(range.row, range.col_start, range.col_end, "KeymapHelperScope", 100)
    end
    mark(e.row, e.col, e.col_end, "KeymapHelperSelected", 200)
    if e.desc_start and e.desc_end > e.desc_start then
      mark(e.row, e.desc_start, e.desc_end, "KeymapHelperDescSelected", 300)
    end
  end

  local function goto_index(i)
    local e = i and r.sel[i]
    if e then
      vim.api.nvim_win_set_cursor(win, { e.row + 1, e.col })
      highlight()
    end
  end

  --- Repaint after a fold or a resize and put the cursor on entry `idx`.
  --- @param idx integer|nil entry to keep (a relayout keeps reading order)
  --- @param id integer|string|nil section header to move to instead
  local function refresh(idx, id)
    r, rect, footer = compute()
    float.paint(f, r)
    float.configure(f, rect, opts.title, footer, { title_pos = "center", footer_pos = "center" })
    if id ~= nil then
      local row, col = render.pos_of(r, id)
      if row then
        vim.api.nvim_win_set_cursor(win, { row + 1, col })
      end
      highlight()
    else
      goto_index(math.min(idx or 1, #r.sel))
    end
  end

  local function apply(action, id)
    view = model.reduce(view, action)
    refresh(nil, id)
  end

  local function cursor_section()
    local pos = vim.api.nvim_win_get_cursor(win)
    return render.section_at(r, pos[1] - 1, pos[2])
  end

  local function bind(lhs_list, desc, fn)
    for _, lhs in ipairs(lhs_list) do
      vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, silent = true, desc = desc })
    end
  end

  local A = keys.ACTIONS
  for _, name in ipairs { "toggle", "open", "close" } do
    bind(A[name].keys, A[name].desc, function()
      local id = cursor_section()
      if id then
        apply({ type = name, id = id }, id)
      end
    end)
  end
  for _, name in ipairs { "open_all", "close_all" } do
    bind(A[name].keys, A[name].desc, function()
      local id = cursor_section()
      apply({ type = name, id = id }, id)
    end)
  end

  -- Moves: j/k step through the selectable rows only; J/K jump header to header.
  bind({ "j", "<Down>" }, A.move.desc, function()
    goto_index(nav.step(r.sel, cursor_index() or 1, vim.v.count1))
  end)
  bind({ "k", "<Up>" }, A.move.desc, function()
    goto_index(nav.step(r.sel, cursor_index() or 1, -vim.v.count1))
  end)
  bind({ "J", "<S-Down>", "<C-d>" }, A.header.desc, function()
    goto_index(nav.next_header(r.sel, cursor_index() or 1))
  end)
  bind({ "K", "<S-Up>", "<C-u>" }, A.header.desc, function()
    goto_index(nav.prev_header(r.sel, cursor_index() or 1))
  end)
  bind({ "gg" }, A.ends.desc, function()
    goto_index(nav.first(r.sel))
  end)
  bind({ "G" }, A.ends.desc, function()
    goto_index(nav.last(r.sel))
  end)

  vim.keymap.set("n", "<LeftMouse>", function()
    local pos = vim.fn.getmousepos()
    if pos.winid == win then
      local id = render.header_at(r, pos.line, pos.column)
      if id ~= nil then
        apply({ type = "toggle", id = id }, id)
        return
      end
    end
    -- Anything but a header click (including a click in another window,
    -- since this map is live whenever the list buffer is current) gets the
    -- built-in behaviour; "n" keeps this map from catching it again.
    vim.api.nvim_feedkeys(vim.keycode "<LeftMouse>", "n", false)
  end, { buffer = buf, nowait = true, silent = true, desc = A.click.desc })

  bind(A.quit.keys, A.quit.desc, function()
    M.close_list()
  end)

  -- Any other motion (a count, a click, a search) lands on the nearest
  -- selectable row, so the cursor never rests on blank or intro text.
  local last_row = 0
  vim.api.nvim_create_autocmd("CursorMoved", {
    buffer = buf,
    callback = function()
      local pos = vim.api.nvim_win_get_cursor(win)
      local row = pos[1] - 1
      local on_entry = false
      for _, e in ipairs(r.sel) do
        if e.row == row then
          on_entry = true
          break
        end
      end
      if not on_entry then
        local i = nav.snap(r.sel, row, row - last_row)
        if i then
          return goto_index(i)
        end
      end
      last_row = row
      highlight()
    end,
  })

  float.on_resize(f, function()
    refresh(cursor_index())
  end)

  goto_index(1)
  current = { win = win, buf = buf }
  make_modal(win, buf)
  return win, buf
end

--- Non-focusable, self-closing hint (popup.float.toast).
--- @param lines string[]
--- @param opts { timeout_ms: integer, position: "center"|"bottom_right"|nil }
--- @return integer win
function M.toast(lines, opts)
  return float.toast(lines, {
    timeout_ms = opts.timeout_ms,
    position = opts.position,
    border = "rounded",
    winhl = "FloatBorder:KeymapHelperHintBorder",
  })
end

return M
