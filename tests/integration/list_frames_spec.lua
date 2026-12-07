-- Frame snapshot: the old renderer's frame against the core's frame (the opentui-nvim host in its
-- deterministic driver) for the same state at 100, 140 and 200 columns.
--
-- The exact frame in the window the plugin really opens (size from the built-in list's own
-- estimate, in a 30-line editor so the clipping is compared too), one column and auto.
-- Both frames are written to $KH_FRAMES_DIR (default build/logs/frames).
local frames = require "frames"
local render = require "keymap-helper.render"
local listspec = require "keymap-helper.listspec"
local model = require "keymap-helper.model"
local core = require "keymap-helper.ui.core"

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

--- The editor the real window opens in: `cols` x LINES, one command line, no tabline.
local LINES = 30 -- short enough that the list is taller than the window: clipping must agree too
local function env_of(cols)
  return { columns = cols, lines = LINES, cmdheight = 1, laststatus = 0, showtabline = 0, tabpages = 1 }
end

--- What the built-in list opens with in `env` (the same steps as ui/float.lua `compute`): its
--- inner rect and the lines it shows (the window clips to its height; the cursor starts at the top).
local function old_frame(cols, columns)
  local env = env_of(cols)
  local avail = math.max(20, env.columns - 6)
  local _, legend_w = require("keymap-helper.ui.keys").footer(avail)
  local r = render.render(state, view, { avail = avail, columns = columns, max_width = 96, min_width = legend_w })
  local rect = require("popup.geometry").list(env, r.width, #r.lines)
  local lines = {}
  for i = 1, rect.height do
    lines[i] = ((r.lines[i] or ""):gsub("%s+$", ""))
  end
  return lines, rect
end

--- The core's frame for the spec the plugin really sends, in a window of the size that spec asks for.
local function new_frame(cols, columns)
  local spec = core.spec(state, view, { title = " Keymaps ", columns = columns, max_width = 96 }, env_of(cols))
  local f = frames.run(bin, spec, { w = spec.width + 2, h = spec.height + 2 }, { { frame = "a" } })
  local lines = frames.inner(f.a)
  for i, l in ipairs(lines) do
    lines[i] = (l:gsub("%s+$", ""))
  end
  return lines, spec
end

local function save(name, lines)
  vim.fn.writefile(lines, ("%s/%s.txt"):format(out_dir, name))
end

describe("list frames, old renderer vs core", function()
  for _, columns in ipairs { 1, "auto" } do
    for _, cols in ipairs(WIDTHS) do
      it(("%s column(s) at %d columns: same window size and the same rows"):format(tostring(columns), cols), function()
        local old, rect = old_frame(cols, columns)
        local new, spec = new_frame(cols, columns)
        save(("%d-%s-old"):format(cols, tostring(columns)), old)
        save(("%d-%s-new"):format(cols, tostring(columns)), new)
        -- the window the core opens is the one the built-in list opens: inner size (the core
        -- centres it where popup.geometry.list does: see tests/spec/core_size_spec.lua)
        eq({ rect.width, rect.height }, { spec.width, spec.height })
        eq(old, new)
      end)
    end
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

  it("`/` narrows the list as you type and says No matches (core with search_filter)", function()
    if listspec.search_mode() ~= "filter" then
      return -- an older core: `/` jumps between matches, there is no filter to test
    end
    local state2 = dofile(root .. "/tests/fixtures/list_state.lua")()
    local spec = listspec.build(state2, view, { title = " Keymaps ", columns = 1 })
    eq("filter", spec.search)
    local function shown(typed)
      local steps = { { key = "/" }, { keys = typed }, { frame = "shot" } }
      local f = frames.run(bin, spec, { w = 110, h = 60 }, steps)
      return table.concat(frames.inner(f.shot), "\n")
    end
    local narrowed = shown { "e", "n", "t", "e", "r" }
    ok(narrowed:find("enter", 1, true), narrowed)
    ok(not narrowed:find("blame the current line", 1, true), "the filter left an unrelated row:\n" .. narrowed)
    local none = shown { "z", "z", "z", "q", "q", "x" }
    ok(none:find("No matches", 1, true), none)
  end)
end)
