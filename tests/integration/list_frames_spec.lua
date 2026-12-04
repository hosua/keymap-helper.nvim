-- Frame snapshot: the old renderer's frame against the core's frame (the opentui-nvim host in its
-- deterministic driver) for the same state at 100, 140 and 200 columns.
--
-- Level 1: same content, same order, same folds, in one column.
-- Level 2: the exact frame, two columns included (auto).
-- Both frames are written to $KH_FRAMES_DIR (default build/logs/frames).
local frames = require "frames"
local render = require "keymap-helper.render"
local listspec = require "keymap-helper.listspec"
local model = require "keymap-helper.model"

local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h:h")
local bin = frames.binary()
if not bin or not pcall(require, "opentui.spec") then
  io.stdout:write "skipping list_frames: the opentui-nvim binary (or opentui.nvim) was not found\n"
  return
end
local out_dir = vim.env.KH_FRAMES_DIR or (root .. "/build/logs/frames")
vim.fn.mkdir(out_dir, "p")

local state = dofile(root .. "/tests/fixtures/list_state.lua")()
local view = model.initial_view(state)
local WIDTHS = { 100, 140, 200 }

--- Old frame lines (no padding) and the window width.
local function old_frame(cols, columns)
  local r = render.render(state, view, { avail = cols - 6, columns = columns, max_width = 96 })
  return vim.tbl_map(function(l)
    return (l:gsub("%s+$", ""))
  end, r.lines), r.width, r.ncols
end

local function new_frame(width, columns)
  local spec = listspec.build(state, view, { title = " Keymaps ", columns = columns })
  local f = frames.run(bin, spec, { w = width + 2, h = 60 }, { { frame = "a" } })
  local lines = frames.inner(f.a)
  while #lines > 0 and lines[#lines]:match "^%s*$" do -- the host fills its terminal; the old frame ends at its last line
    lines[#lines] = nil
  end
  return lines
end

local function save(name, lines)
  vim.fn.writefile(lines, ("%s/%s.txt"):format(out_dir, name))
end

describe("list frames, old renderer vs core", function()
  for _, cols in ipairs(WIDTHS) do
    it(("one column at %d columns: the exact frame"):format(cols), function()
      local old, width = old_frame(cols, 1)
      local new = new_frame(width, 1)
      save(cols .. "-1col-old", old)
      save(cols .. "-1col-new", new)
      eq(old, new)
    end)
  end

  for _, cols in ipairs(WIDTHS) do
    it(("the exact frame at %d columns (auto)"):format(cols), function()
      local old, width = old_frame(cols, "auto")
      local new = new_frame(width, "auto")
      save(cols .. "-auto-old", old)
      save(cols .. "-auto-new", new)
      eq(old, new)
    end)
  end

  it("folding a section in the core hides its rows, as the old list does", function()
    local spec = listspec.build(state, view, { title = " Keymaps ", columns = 1 })
    local f = frames.run(bin, spec, { w = 110, h = 60 }, {
      { frame = "open" },
      { key = "j" }, -- from the intro header to the first section header
      { key = "return" },
      { frame = "folded" },
    })
    local open = table.concat(frames.inner(f.open), "\n")
    local folded = table.concat(frames.inner(f.folded), "\n")
    ok(open:find("blame the current line", 1, true), open)
    ok(not folded:find("blame the current line", 1, true), "Custom still shows its rows after the fold:\n" .. folded)
    ok(folded:find("find files", 1, true), "Plugins must stay open:\n" .. folded)
    ok(folded:find("▸ Custom", 1, true), folded)
  end)

  it("searches with /, and selecting a row reports it with its location", function()
    local state2 = dofile(root .. "/tests/fixtures/list_state.lua")()
    state2.locs = { ["n;"] = { file = "/c/lua/mappings.lua", line = 7 } }
    local spec = listspec.build(state2, view, { title = " Keymaps ", columns = 1 })
    local _, effects = frames.run(bin, spec, { w = 110, h = 60 }, {
      { key = "/" },
      { keys = { "e", "n", "t", "e", "r" } },
      { key = "return" },
      { key = "return" },
    })
    local seen
    for _, e in ipairs(effects.effects) do
      if e.event and e.event.action == "select" then
        seen = e.event
      end
    end
    ok(seen, "no select effect: " .. vim.inspect(effects))
    eq("s1:1:1", seen.row)
  end)
end)
