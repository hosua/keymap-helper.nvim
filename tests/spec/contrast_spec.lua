local c = require "keymap-helper.contrast"

describe("contrast", function()
  it("ratio: black on white is 21, a colour on itself is 1", function()
    eq(21, math.floor(c.ratio("#000000", "#ffffff") + 0.5))
    eq(21, math.floor(c.ratio("#ffffff", "#000000") + 0.5))
    eq(1, c.ratio("#4e4d5d", "#4e4d5d"))
  end)

  it("hex round-trips and blend hits both ends and the middle", function()
    eq({ 30, 29, 45 }, { c.to_rgb "#1e1d2d" })
    eq("#1e1d2d", c.to_hex(30, 29, 45))
    eq("#000000", c.blend("#000000", "#ffffff", 0))
    eq("#ffffff", c.blend("#000000", "#ffffff", 1))
    eq("#808080", c.blend("#000000", "#ffffff", 0.5))
  end)

  it("ensure reaches the threshold on a dark theme without passing the target", function()
    local out, changed = c.ensure("#4e4d5d", "#1e1d2d", "#d9e0ee", 4.5)
    ok(changed)
    ok(c.ratio(out, "#1e1d2d") >= 4.5, "ratio " .. c.ratio(out, "#1e1d2d"))
    ok(c.ratio(out, "#1e1d2d") < c.ratio("#d9e0ee", "#1e1d2d"))
  end)

  it("ensure is a no-op when already passing", function()
    local out, changed = c.ensure("#a0a0b0", "#1e1d2d", "#ffffff", 4.5)
    eq("#a0a0b0", out)
    eq(false, changed)
  end)

  it("ensure works on a light theme (darkens toward Normal)", function()
    local out, changed = c.ensure("#b0b0b0", "#ffffff", "#202020", 4.5)
    ok(changed)
    ok(c.ratio(out, "#ffffff") >= 4.5)
  end)

  it("ensure falls back to the target when nothing passes", function()
    local out = c.ensure("#444444", "#555555", "#666666", 4.5)
    eq("#666666", out)
  end)

  it("ensure_all passes against every background, not just the first", function()
    local bgs = { "#191828", "#282737", "#252434" } -- float, scope (CursorColumn), selection
    local out, changed = c.ensure_all("#818393", bgs, "#bfc6d4", 4.5)
    ok(changed)
    for _, bg in ipairs(bgs) do
      ok(c.ratio(out, bg) >= 4.5, bg .. " ratio " .. c.ratio(out, bg))
    end
    -- the old single-bg guard stops at the float and leaves the scope row dim
    ok(c.ratio(c.ensure("#818393", bgs[1], "#bfc6d4", 4.5), bgs[2]) < 4.5)
  end)

  it("ensure_all leaves a colour that already passes everywhere", function()
    local out, changed = c.ensure_all("#e0e0e0", { "#191828", "#282737" }, "#ffffff", 4.5)
    eq("#e0e0e0", out)
    eq(false, changed)
  end)
end)
