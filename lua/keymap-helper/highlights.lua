--- Highlight groups, linked with default=true so a theme or the user wins.
--- Re-applied on every open: NvChad's base46 swaps themes without firing
--- ColorScheme, which would otherwise leave the links cleared.
local M = {}

M.LINKS = {
  KeymapHelperSection = "Type",
  KeymapHelperGroup = "Title",
  -- Rows: the key stands out, its description stays muted.
  KeymapHelperMode = "Constant",
  KeymapHelperKey = "Special",
  KeymapHelperDesc = "Comment",
  KeymapHelperFooter = "Comment",
  KeymapHelperIntro = "Comment",
  -- "Modes" and "Keys" in the intro: apart from section, group and key colours.
  KeymapHelperIntroLabel = "Title",
  -- The row under the cursor, its description redrawn so it keeps contrast.
  KeymapHelperSelected = "CursorLine",
  KeymapHelperDescSelected = "Normal",
  -- Every row of the section or group whose header is selected.
  KeymapHelperScope = "CursorColumn",
  KeymapHelperHintBorder = "DiagnosticInfo",
}

function M.apply()
  for name, target in pairs(M.LINKS) do
    vim.api.nvim_set_hl(0, name, { link = target, default = true })
  end
end

return M
