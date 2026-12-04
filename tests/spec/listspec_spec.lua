local listspec = require "keymap-helper.listspec"
local model = require "keymap-helper.model"
local state =
  dofile(vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h") .. "/fixtures/list_state.lua")()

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
    eq(true, norm.search)
  end)

  it("has one section per state section, titled with its subtitle", function()
    eq(
      { "s1", "s2", "s3" },
      vim.tbl_map(function(s)
        return s.id
      end, spec.sections)
    )
    eq("Custom  ·  lua/mappings.lua", spec.sections[1].title)
    eq("Default  ·  everything else with a description", spec.sections[3].title)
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
    local row = spec.sections[1].rows[3]
    eq("kind", "kind")
    eq(
      { mode = "n,x", lhs = "<leader>q", label = "quit the window, or the editor when it is the last one", kind = "map" },
      { mode = row.mode, lhs = row.lhs, label = row.label, kind = row.kind }
    )
    -- the key column uses the same icons as the old list
    eq("<leader>⏎", spec.sections[1].rows[4].lhs)
  end)

  it("keeps group titles as rows ahead of their rows, in order", function()
    local labels = vim.tbl_map(function(r)
      return r.kind == "group" and ("# " .. r.label) or r.lhs
    end, spec.sections[1].rows)
    eq(
      {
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
      },
      labels
    )
  end)

  it("gives every row a unique id and keeps the location as data", function()
    local seen = {}
    for _, s in ipairs(spec.sections) do
      for _, r in ipairs(s.rows) do
        ok(not seen[r.id], "duplicate id " .. r.id)
        seen[r.id] = true
      end
    end
    local with_loc =
      dofile(vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h") .. "/fixtures/list_state.lua")()
    with_loc.sections[1].groups[1].rows[1].loc = { file = "/c/a.lua", line = 5 }
    local s2 = listspec.build(with_loc, nil)
    eq({ file = "/c/a.lua", line = 5 }, s2.sections[1].rows[2].data.loc)
  end)

  it("turns the intro into lines and drops it when the state has none", function()
    eq(state.intro.lines, spec.intro)
    local bare = { sections = state.sections }
    eq(nil, listspec.build(bare, nil).intro)
  end)

  it("offers search and the duplicates key, and no key the core reserves", function()
    eq(true, spec.search)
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
    eq(
      { "Git", "<leader>gb" },
      vim.tbl_map(function(r)
        return r.kind == "group" and r.label or r.lhs
      end, spec.sections[1].rows)
    )
    eq(0, #spec.sections[2].rows)
    eq(1, #spec.sections[3].rows)
  end)
end)
