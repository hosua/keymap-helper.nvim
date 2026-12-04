--- Frame text of a `ui.list` spec from the opentui-nvim host in its deterministic driver (no
--- terminal, no Neovim), and of the old renderer, so the two can be compared line by line.
local M = {}

--- The opentui-nvim binary, or nil (look where the lazy dev resolver does; $OPENTUI_DIR first).
--- @return string|nil
function M.binary()
  local dirs = { vim.env.OPENTUI_DIR, "~/dev/hosua/nvim/submodules/opentui.nvim", "~/dev/hosua/opentui.nvim" }
  for _, d in ipairs(dirs) do
    if d and d ~= "" then
      local bin = vim.fn.expand(d) .. "/bin/opentui-nvim"
      if vim.fn.executable(bin) == 1 then
        return bin
      end
    end
  end
end

local THEME =
  [[{"tokens":{"bg":"#1a1b26","fg":"#c0caf5","border":"#7aa2f7","select_bg":"#2f3549","select_fg":"#ffffff","dim":"#565f89","title":"#c0caf5","section":"#e0af68","key":"#7dcfff","desc":"#9aa5ce","label":"#c0caf5","mode":"#ff9e64","bullet":"#7dcfff","match":"#2ac3de","danger":"#f7768e","warn":"#e0af68","ok":"#9ece6a","info":"#7aa2f7"},"transparent":false,"truecolor":true}]]

--- Frames of `spec` at `size` after each key script. Standalone chrome included.
--- @param bin string
--- @param spec table a ui.list spec (callbacks and `data` are dropped)
--- @param size { w: integer, h: integer }
--- @param steps table[] driver steps, e.g. { { key = "j" }, { frame = "a" } }
--- @return table<string, string[]> frames name -> lines, table effects
function M.run(bin, spec, size, steps)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local specs = require "opentui.spec"
  local wire = specs.wire(specs.normalize(spec))
  local function write(name, text)
    local f = assert(io.open(dir .. "/" .. name, "w"))
    f:write(text)
    f:close()
  end
  write("spec.json", vim.json.encode(wire))
  write("theme.json", THEME)
  write("keys.json", vim.json.encode(steps))
  local res = vim
    .system({
      bin,
      "host",
      "--spec=" .. dir .. "/spec.json",
      "--theme=" .. dir .. "/theme.json",
      "--script=" .. dir .. "/keys.json",
      "--frames=" .. dir .. "/out",
      ("--size=%dx%d"):format(size.w, size.h),
    }, { text = true })
    :wait()
  if res.code ~= 0 then
    error(("host exited %d: %s"):format(res.code, res.stderr or ""))
  end
  local frames = {}
  for _, step in ipairs(steps) do
    if step.frame then
      frames[step.frame] = vim.fn.readfile(dir .. "/out/" .. step.frame .. ".txt")
    end
  end
  local effects = vim.json.decode(table.concat(vim.fn.readfile(dir .. "/out/effects.json"), "\n"))
  vim.fn.delete(dir, "rf")
  return frames, effects
end

--- The inside of a standalone frame: border, title, legend and padding off. `nil` rows kept blank.
--- @param lines string[]
--- @return string[]
function M.inner(lines)
  local out = {}
  for _, l in ipairs(lines) do
    local body = l:match "^│(.*)│%s*$"
    if body then
      out[#out + 1] = (body:gsub("%s+$", ""))
    end
  end
  return out
end

return M
