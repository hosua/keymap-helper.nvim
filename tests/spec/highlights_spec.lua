local hl = require "keymap-helper.highlights"
local config = require "keymap-helper.config"
local contrast = require "keymap-helper.contrast"

local function fg(name)
  return ("#%06x"):format(vim.api.nvim_get_hl(0, { name = name, link = false }).fg)
end

local function theme()
  for _, n in ipairs { "KeymapHelperDesc", "KeymapHelperFooter", "KeymapHelperIntro" } do
    vim.api.nvim_set_hl(0, n, {})
  end
  vim.api.nvim_set_hl(0, "Normal", { fg = "#d9e0ee", bg = "#1e1d2d" })
  vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#d9e0ee", bg = "#1e1d2d" })
  vim.api.nvim_set_hl(0, "Comment", { fg = "#4e4d5d", italic = true })
  vim.o.background = "dark"
end

describe("highlights.apply", function()
  it("lifts a dim Comment to the minimum contrast", function()
    theme()
    config.resolve {}
    hl.apply()
    for _, n in ipairs { "KeymapHelperDesc", "KeymapHelperFooter", "KeymapHelperIntro" } do
      ok(contrast.ratio(fg(n), "#1e1d2d") >= 4.5, n)
    end
    ok(vim.api.nvim_get_hl(0, { name = "KeymapHelperDesc", link = false }).italic)
  end)

  it("keeps the plain link when Comment already passes", function()
    theme()
    vim.api.nvim_set_hl(0, "Comment", { fg = "#a0a0b0" })
    config.resolve {}
    hl.apply()
    eq("Comment", vim.api.nvim_get_hl(0, { name = "KeymapHelperDesc", link = true }).link)
  end)

  it("follows a theme switch, back to the link and to a new colour", function()
    theme()
    config.resolve {}
    hl.apply()
    vim.api.nvim_set_hl(0, "Comment", { fg = "#a0a0b0" })
    hl.apply()
    eq("Comment", vim.api.nvim_get_hl(0, { name = "KeymapHelperDesc", link = true }).link)
    vim.api.nvim_set_hl(0, "Comment", { fg = "#333344" })
    hl.apply()
    ok(contrast.ratio(fg "KeymapHelperDesc", "#1e1d2d") >= 4.5)
  end)

  it("handles a light theme", function()
    theme()
    vim.o.background = "light" -- nvim redoes its default groups here
    vim.api.nvim_set_hl(0, "Normal", { fg = "#202020", bg = "#ffffff" })
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#202020", bg = "#ffffff" })
    vim.api.nvim_set_hl(0, "Comment", { fg = "#cccccc" })
    config.resolve {}
    hl.apply()
    ok(contrast.ratio(fg "KeymapHelperDesc", "#ffffff") >= 4.5)
  end)

  it("assumes black on a transparent dark theme", function()
    theme()
    vim.api.nvim_set_hl(0, "Normal", { fg = "#d9e0ee" })
    vim.api.nvim_set_hl(0, "NormalFloat", { link = "Normal" })
    eq("#000000", hl.float_bg())
    vim.o.background = "light" -- nvim redoes its default groups here
    vim.api.nvim_set_hl(0, "Normal", { fg = "#202020" })
    vim.api.nvim_set_hl(0, "NormalFloat", { link = "Normal" })
    eq("#ffffff", hl.float_bg())
  end)

  it("leaves a group the user defined alone", function()
    theme()
    config.resolve {}
    vim.api.nvim_set_hl(0, "KeymapHelperDesc", { fg = "#010203" })
    hl.apply()
    eq("#010203", fg "KeymapHelperDesc")
    vim.api.nvim_set_hl(0, "KeymapHelperFooter", { link = "Normal" })
    hl.apply()
    eq("Normal", vim.api.nvim_get_hl(0, { name = "KeymapHelperFooter", link = true }).link)
  end)

  it("does not take over a user colour that replaced one it set", function()
    theme()
    config.resolve {}
    hl.apply()
    vim.api.nvim_set_hl(0, "KeymapHelperIntro", { fg = "#445566" })
    hl.apply()
    eq("#445566", fg "KeymapHelperIntro")
  end)

  it("keeps the plain link with min_contrast = false or 0", function()
    for _, v in ipairs { false, 0 } do
      theme()
      config.resolve { ui = { min_contrast = v } }
      hl.apply()
      eq("Comment", vim.api.nvim_get_hl(0, { name = "KeymapHelperDesc", link = true }).link)
    end
    config.resolve {}
  end)

  it("rejects a bad min_contrast", function()
    eq(false, (pcall(config.resolve, { ui = { min_contrast = "x" } })))
    eq(false, (pcall(config.resolve, { ui = { min_contrast = 30 } })))
    config.resolve {}
  end)

  it("lifts muted text on the scope and selection backgrounds too", function()
    theme()
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#d9e0ee", bg = "#191828" })
    vim.api.nvim_set_hl(0, "Comment", { fg = "#818393" }) -- passes on the float, not on the scope row
    vim.api.nvim_set_hl(0, "CursorColumn", { bg = "#282737" })
    vim.api.nvim_set_hl(0, "CursorLine", { bg = "#252434" })
    config.resolve {}
    hl.apply()
    for _, bg in ipairs { "#191828", "#282737", "#252434" } do
      ok(contrast.ratio(fg "KeymapHelperDesc", bg) >= 4.5, "desc on " .. bg)
    end
  end)

  it("lifts the footer against Normal, which the border row shows", function()
    theme()
    vim.api.nvim_set_hl(0, "Normal", { fg = "#bfc6d4", bg = "#1e1d2d" })
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#d9e0ee", bg = "#191828" })
    vim.api.nvim_set_hl(0, "Comment", { fg = "#818393" })
    config.resolve {}
    hl.apply()
    ok(contrast.ratio(fg "KeymapHelperFooter", "#1e1d2d") >= 4.5)
  end)

  it("keeps the link when Comment passes on every row background", function()
    theme()
    vim.api.nvim_set_hl(0, "Comment", { fg = "#d0d0e0" })
    vim.api.nvim_set_hl(0, "CursorColumn", { bg = "#282737" })
    config.resolve {}
    hl.apply()
    eq("Comment", vim.api.nvim_get_hl(0, { name = "KeymapHelperDesc", link = true }).link)
  end)

  it("lifts the intro text on the scope and selection backgrounds", function()
    theme()
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#d9e0ee", bg = "#191828" })
    vim.api.nvim_set_hl(0, "Comment", { fg = "#818393" })
    vim.api.nvim_set_hl(0, "CursorColumn", { bg = "#282737" })
    vim.api.nvim_set_hl(0, "CursorLine", { bg = "#252434" })
    config.resolve {}
    hl.apply()
    for _, bg in ipairs { "#191828", "#282737", "#252434" } do
      ok(contrast.ratio(fg "KeymapHelperIntro", bg) >= 4.5, "intro on " .. bg)
    end
  end)

  local function light()
    vim.o.background = "light" -- nvim redoes its default groups here
    vim.api.nvim_set_hl(0, "Normal", { fg = "#383a42", bg = "#fafafa" })
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#383a42", bg = "#eaeaeb" })
    vim.api.nvim_set_hl(0, "CursorColumn", { bg = "#efeff0" })
    vim.api.nvim_set_hl(0, "CursorLine", { bg = "#eaeaeb" })
    vim.api.nvim_set_hl(0, "Comment", { fg = "#a0a1a7" })
    vim.api.nvim_set_hl(0, "Type", { fg = "#c18401", bold = true })
    vim.api.nvim_set_hl(0, "Title", { fg = "#d75f00", bold = true })
    vim.api.nvim_set_hl(0, "Constant", { fg = "#4078f2" })
    vim.api.nvim_set_hl(0, "Special", { fg = "#0070a8" })
  end

  it("lifts accent groups, keeping hue and attributes", function()
    theme()
    light()
    config.resolve {}
    hl.apply()
    for _, n in ipairs(hl.ACCENT) do
      for _, bg in ipairs { "#eaeaeb", "#efeff0" } do
        ok(contrast.ratio(fg(n), bg) >= 4.5, n .. " on " .. bg)
      end
    end
    ok(vim.api.nvim_get_hl(0, { name = "KeymapHelperSection", link = false }).bold)
    -- the key legend sits on Normal too
    ok(contrast.ratio(fg "KeymapHelperKey", "#fafafa") >= 4.5)
  end)

  it("keeps the accent link when the theme colour already passes", function()
    theme()
    light()
    vim.api.nvim_set_hl(0, "Special", { fg = "#000000" })
    config.resolve {}
    hl.apply()
    eq("Special", vim.api.nvim_get_hl(0, { name = "KeymapHelperKey", link = true }).link)
  end)

  it("never overrides an accent group the user set", function()
    theme()
    light()
    config.resolve {}
    vim.api.nvim_set_hl(0, "KeymapHelperSection", { fg = "#ffee00" })
    hl.apply()
    eq("#ffee00", fg "KeymapHelperSection")
  end)

  it("recomputes on ColorScheme and on base46's User events", function()
    for _, ev in ipairs { "ColorScheme", "NvThemeReload", "Base46Reload" } do
      theme()
      config.resolve {}
      hl.apply()
      ok(contrast.ratio(fg "KeymapHelperDesc", "#1e1d2d") >= 4.5)
      light()
      if ev == "ColorScheme" then
        vim.api.nvim_exec_autocmds("ColorScheme", {})
      else
        vim.api.nvim_exec_autocmds("User", { pattern = ev })
      end
      ok(contrast.ratio(fg "KeymapHelperDesc", "#eaeaeb") >= 4.5, ev)
      ok(contrast.ratio(fg "KeymapHelperKey", "#eaeaeb") >= 4.5, ev)
    end
  end)
end)
