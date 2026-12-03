-- Probe for tests/live/contrast.sh, run inside the real config: switches theme/transparency the way base46 does (without the chadrc.lua rewrite toggle_transparency does), opens the list, and prints the effective fg of the muted groups with an independent WCAG ratio.
local out = assert(io.open(vim.env.PROBE_OUT, "a"))
local function w(s)
  out:write(s .. "\n")
end
local function rgb(n)
  return math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
end
local function lin(c)
  c = c / 255
  if c <= 0.04045 then
    return c / 12.92
  end
  return ((c + 0.055) / 1.055) ^ 2.4
end
local function L(n)
  local r, g, b = rgb(n)
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end
local function cr(a, b)
  local x, y = L(a), L(b)
  if x < y then
    x, y = y, x
  end
  return (x + 0.05) / (y + 0.05)
end
local function hx(n)
  return n and ("#%06x"):format(n) or "nil"
end

local label = vim.env.PROBE_LABEL or "?"
-- close floats left by an earlier probe
for _, win in ipairs(vim.api.nvim_list_wins()) do
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    pcall(vim.api.nvim_win_close, win, true)
  end
end
if vim.env.PROBE_THEME and vim.env.PROBE_THEME ~= "" then
  require("nvconfig").base46.theme = vim.env.PROBE_THEME
  require("base46").load_all_highlights()
  require("plenary.reload").reload_module "volt.highlights"
  require "volt.highlights"
end
if vim.env.PROBE_TRANSP and vim.env.PROBE_TRANSP ~= "" then
  -- toggle_transparency() minus the chadrc.lua rewrite it does
  require("nvconfig").base46.transparency = vim.env.PROBE_TRANSP == "1"
  require("base46").load_all_highlights()
end
local gl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
local ok, err = pcall(vim.cmd, "KeymapHelper")
if not ok then
  w(label .. " ERROR opening: " .. tostring(err))
  out:close()
  return
end
vim.wait(800)
local fwin = vim.api.nvim_get_current_win()
if vim.api.nvim_win_get_config(fwin).relative == "" then
  w(label .. " ERROR: current win is not a float")
  out:close()
  return
end
local winhl = vim.wo[fwin].winhighlight
local ns = 0
local map = {}
for from, to in winhl:gmatch "([^,:]+):([^,:]*)" do
  map[from] = to
end
local function eff(name)
  if map[name] and map[name] ~= "" then
    name = map[name]
  end
  return vim.api.nvim_get_hl(0, { name = name, link = false })
end
local bg = eff("NormalFloat").bg or eff("Normal").bg
local assumed = false
if not bg then
  assumed = true
  bg = vim.o.background == "light" and 0xffffff or 0x000000
end
local buf = vim.api.nvim_win_get_buf(fwin)
local used = {}
for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, -1, 0, -1, { details = true })) do
  local d = m[4]
  for _, k in ipairs { "hl_group", "line_hl_group" } do
    if d[k] then
      used[d[k]] = true
    end
  end
end
-- footer chunks
local cfg = vim.api.nvim_win_get_config(fwin)
local foot = {}
if type(cfg.footer) == "table" then
  for _, ch in ipairs(cfg.footer) do
    if type(ch) == "table" and ch[2] then
      foot[ch[2]] = true
    end
  end
end
w(
  ("== %s theme=%s bg=%s transp=%s winhl=%q ns=%d floatbg=%s%s Normal.fg=%s"):format(
    label,
    vim.env.PROBE_THEME or "-",
    vim.o.background,
    tostring(require("nvconfig").base46.transparency),
    winhl,
    ns,
    hx(bg),
    assumed and "(assumed)" or "",
    hx(eff("Normal").fg)
  )
)
local cc = gl.fg
w(("   Comment fg=%s ratio_before=%.2f"):format(hx(cc), cc and cr(cc, bg) or 0))
for _, g in ipairs {
  "KeymapHelperDesc",
  "KeymapHelperFooter",
  "KeymapHelperIntro",
  "KeymapHelperDescSelected",
  "KeymapHelperKey",
  "KeymapHelperHintBorder",
} do
  local d = eff(g)
  local l = vim.api.nvim_get_hl(0, { name = g, link = true })
  w(
    ("   %-26s fg=%s link=%s ratio=%.2f used_in_extmarks=%s in_footer=%s"):format(
      g,
      hx(d.fg),
      tostring(l.link),
      d.fg and cr(d.fg, bg) or 0,
      tostring(used[g] or false),
      tostring(foot[g] or false)
    )
  )
end
out:close()
