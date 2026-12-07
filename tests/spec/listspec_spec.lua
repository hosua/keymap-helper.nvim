local listspec = require "keymap-helper.listspec"
local model = require "keymap-helper.model"
local state =
  dofile(vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h") .. "/fixtures/list_state.lua")()

--- The rows of a section, group by group.
local function flat(section)
  local out = {}
  for _, g in ipairs(section.groups) do
    vim.list_extend(out, g.rows)
  end
  return out
end

describe("listspec.build", function()
  local view = model.initial_view(state)
  local spec = listspec.build(state, view, { title = " Keymaps " })

  it("is a plain table the core accepts as a ui.list spec", function()
    local ok_core, specs = pcall(require, "opentui.spec")
    if not ok_core then
      return
    end
    local norm, err = specs.check(spec)
    ok(norm, err)
    ok(norm.search == true or norm.search == "filter")
  end)

  it("has one section per state section, with its subtitle as a field", function()
    eq(
      { "s1", "s2", "s3" },
      vim.tbl_map(function(s)
        return s.id
      end, spec.sections)
    )
    eq("Custom", spec.sections[1].title)
    eq("lua/mappings.lua", spec.sections[1].subtitle)
    eq("Default", spec.sections[3].title)
    eq("everything else with a description", spec.sections[3].subtitle)
    eq("inline", spec.section_style)
  end)

  it("takes each section's fold from the view", function()
    eq(
      { false, false, true },
      vim.tbl_map(function(s)
        return s.collapsed
      end, spec.sections)
    )
    local opened = listspec.build(state, model.reduce(view, { type = "open_all" }))
    eq(
      { false, false, false },
      vim.tbl_map(function(s)
        return s.collapsed
      end, opened.sections)
    )
  end)

  it("puts mode letters, the displayed key and the description in their own fields", function()
    local row = flat(spec.sections[1])[2]
    eq({
      mode = "n,x",
      lhs = "<leader>q",
      label = "quit the window, or the editor when it is the last one",
      kind = "map",
    }, { mode = row.mode, lhs = row.lhs, label = row.label, kind = row.kind })
    -- the key column uses the same icons as the old list
    eq("<leader>⏎", flat(spec.sections[1])[3].lhs)
  end)

  it("keeps group titles as core groups ahead of their rows, in order", function()
    local labels = {}
    for _, g in ipairs(spec.sections[1].groups) do
      labels[#labels + 1] = "# " .. g.title
      for _, r in ipairs(g.rows) do
        labels[#labels + 1] = r.lhs
      end
    end
    eq({
      "# General",
      ";",
      "<leader>q",
      "<leader>⏎",
      "<C-s>",
      "# Splits",
      "<leader>sv",
      "<leader>sh",
      "<A-h>",
      "# Git",
      "<leader>gb",
      "<leader>gd",
    }, labels)
  end)

  it("sends the layout fields the core needs for the old frame", function()
    eq({ mode = 5, lhs_max = 22 }, spec.row_columns)
    eq(24, spec.label_min)
    eq(96, spec.max_width)
    eq(130, listspec.build(state, view, { max_width = 130 }).max_width)
    eq("auto", spec.columns)
  end)

  it("gives every row a unique id and keeps the location as data", function()
    local seen = {}
    for _, s in ipairs(spec.sections) do
      for _, r in ipairs(flat(s)) do
        ok(not seen[r.id], "duplicate id " .. r.id)
        seen[r.id] = true
      end
    end
    local with_loc =
      dofile(vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h") .. "/fixtures/list_state.lua")()
    with_loc.locs = { ["n;"] = { file = "/c/a.lua", line = 5 } }
    local s2 = listspec.build(with_loc, nil)
    eq({ file = "/c/a.lua", line = 5 }, flat(s2.sections[1])[1].data.loc)
  end)

  it("turns the intro into styled lines with its title and fold, and drops it when absent", function()
    eq(#state.intro.rows, #spec.intro)
    eq(state.intro.title, spec.intro_title)
    eq(false, spec.intro_collapsed)
    local modes = spec.intro[4]
    eq(8, modes.hang)
    eq({ "Modes   ", "section" }, { modes.segs[1][1], modes.segs[1][2] })
    eq({ "n", "mode" }, modes.segs[2])
    eq({ " · ", "desc", true }, modes.segs[4])
    eq({}, spec.intro[3].segs)
    local folded = listspec.build(state, { collapsed = { intro = true } })
    eq(true, folded.intro_collapsed)
    local bare = { sections = state.sections }
    eq(nil, listspec.build(bare, nil).intro)
  end)

  it("searches by filtering only when the core can, else by jumping", function()
    eq("filter", listspec.search_mode({ search_filter = true }))
    eq(true, listspec.search_mode({}))
    eq(true, listspec.search_mode({ search_filter = false }))
    eq("filter", listspec.build(state, view, { features = { search_filter = true } }).search)
    eq(true, listspec.build(state, view, { features = {} }).search)
  end)

  it("offers search and the duplicates key, and no key the core reserves", function()
    ok(spec.search == true or spec.search == "filter")
    eq("dups", spec.keys[1].action)
    local ok_core, keys = pcall(require, "opentui.keys")
    if ok_core then
      for _, k in ipairs(spec.keys) do
        eq(false, keys.is_reserved(k.key, false), k.key .. " is a standard navigation key")
      end
    end
  end)
end)

describe("listspec.duplicates", function()
  it("finds the same key in the same mode across sections", function()
    local dup = listspec.duplicates(state)
    -- <leader>gb is in Custom/Git and in Default
    ok(dup[listspec.row_id(1, 3, 1)])
    ok(dup[listspec.row_id(3, 1, 5)])
    eq(2, vim.tbl_count(dup))
  end)

  it("filters the rows and drops groups left empty", function()
    local only = listspec.duplicates(state)
    local spec = listspec.build(state, nil, { only = only })
    eq({ "Git", "<leader>gb" }, { spec.sections[1].groups[1].title, spec.sections[1].groups[1].rows[1].lhs })
    eq(1, #spec.sections[1].groups)
    eq(0, #spec.sections[2].groups)
    eq(1, #flat(spec.sections[3]))
  end)
end)
