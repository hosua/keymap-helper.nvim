--- How keys are shown in the list: one pure function, used by the rows and
--- the intro legend so they always agree. Display only; nothing is mapped.
local M = {}

--- Whole-token icons. Keys inside combos (`<leader><CR>`) are converted too.
M.ICONS = {
  ["<CR>"] = "⏎",
  ["<BS>"] = "⌫",
  ["<Space>"] = "␣",
  ["<Tab>"] = "⇥",
}

--- `<CR>` -> `⏎`, `<BS>` -> `⌫`, `<Space>` -> `␣`, `<Tab>` -> `⇥`, `<M-x>` -> `<A-x>`.
--- @param lhs string
--- @return string
function M.lhs(lhs)
  local out = lhs:gsub("<[^<>]+>", function(token)
    if M.ICONS[token] then
      return M.ICONS[token]
    end
    local rest = token:match "^<[Mm]%-(.+)>$"
    if rest then
      return "<A-" .. rest .. ">"
    end
  end)
  return out
end

return M
