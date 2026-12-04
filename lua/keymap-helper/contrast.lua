--- Colour maths for readable muted text. Pure: no vim API, so it unit-tests
--- without an editor. Colours are "#rrggbb" strings.
local M = {}

--- @param hex string "#rrggbb" (or "rrggbb")
--- @return integer r, integer g, integer b
function M.to_rgb(hex)
  local h = hex:gsub("^#", "")
  assert(#h == 6 and h:match "^%x+$", "bad hex colour: " .. tostring(hex))
  return tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)
end

--- @return string "#rrggbb", channels clamped to 0..255
function M.to_hex(r, g, b)
  local function c(v)
    return math.max(0, math.min(255, math.floor(v + 0.5)))
  end
  return ("#%02x%02x%02x"):format(c(r), c(g), c(b))
end

--- WCAG relative luminance, 0 (black) to 1 (white).
function M.luminance(hex)
  local function lin(v)
    v = v / 255
    return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  local r, g, b = M.to_rgb(hex)
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

--- WCAG contrast ratio, 1 (same colour) to 21 (black on white).
function M.ratio(a, b)
  local la, lb = M.luminance(a), M.luminance(b)
  if la < lb then
    la, lb = lb, la
  end
  return (la + 0.05) / (lb + 0.05)
end

--- `from` moved `t` (0..1) of the way to `to`.
function M.blend(from, to, t)
  local r1, g1, b1 = M.to_rgb(from)
  local r2, g2, b2 = M.to_rgb(to)
  return M.to_hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

--- `fg` itself when it already reaches `min_ratio` against every colour in
--- `bgs`; otherwise the first blend toward `target_fg` (in 5% steps, never past
--- it) that does, or `target_fg` when none does.
--- @param bgs string[]
--- @return string hex, boolean changed
function M.ensure_all(fg, bgs, target_fg, min_ratio)
  local function passes(c)
    for _, bg in ipairs(bgs) do
      if M.ratio(c, bg) < min_ratio then
        return false
      end
    end
    return true
  end
  if passes(fg) then
    return fg, false
  end
  for step = 1, 20 do
    local c = M.blend(fg, target_fg, step / 20)
    if passes(c) then
      return c, true
    end
  end
  return target_fg, true
end

--- Single-background form of `ensure_all`.
--- @return string hex, boolean changed
function M.ensure(fg, bg, target_fg, min_ratio)
  return M.ensure_all(fg, { bg }, target_fg, min_ratio)
end

return M
