--- The kh file (`lua/mappings.kh.lua`): the template spelled as Lua that reads
--- like the mappings file. `render` writes it from a template, `parse` reads it
--- back; both go through the items of items.lua, so a template survives
--- template -> kh -> template unchanged.
---
--- The file is data for the scripts (see keymap-helper.kh). It is parsed with
--- treesitter, never sourced: only the `kh.*` statements are evaluated, with
--- the recorder from keymap-helper.kh.
local generate = require "keymap-helper.template.generate"
local items_mod = require "keymap-helper.template.items"
local kh = require "keymap-helper.kh"

local M = {}

M.PROLOGUE = 'local kh = require "keymap-helper.kh"'

--- @return string[]
function M.header_lines()
  return {
    "-- kh source of the keymap template: a Lua spelling of mappings.template.json that keeps",
    "-- comments, headers and blank lines. keymap-helper writes and reads this file; do not edit it",
    "-- by hand, and do not source it (see lua/keymap-helper/kh.lua).",
  }
end

--- Path of the kh file for a template path: `x.template.json` -> `x.kh.lua`.
--- @param template string
--- @return string
function M.path_for(template)
  local p = template:gsub("%.template%.json$", ".kh.lua")
  if p == template then
    p = template:gsub("%.json$", "") .. ".kh.lua"
  end
  return p
end

local function section_opts(it)
  local parts = {}
  local h = it.header
  if it.id and it.id ~= require("keymap-helper.template.schema").slug(it.title) then
    parts[#parts + 1] = "id = " .. generate.quote(it.id)
  end
  if it.subtitle and it.subtitle ~= "" then
    parts[#parts + 1] = "subtitle = " .. generate.quote(it.subtitle)
  end
  if h and h.style then
    parts[#parts + 1] = "style = " .. generate.quote(h.style)
  end
  if h and h.lines then
    local q = vim.tbl_map(generate.quote, h.lines)
    parts[#parts + 1] = "lines = { " .. table.concat(q, ", ") .. " }"
  end
  return parts
end

--- @param it table an item
--- @return string
local function item_text(it)
  if it.t == "literal" then
    return "kh.literal " .. kh.long(it.text)
  elseif it.t == "comment" then
    return "kh.comment " .. kh.long(table.concat(it.lines, "\n"))
  elseif it.t == "section" then
    local parts = section_opts(it)
    if #parts == 0 then
      return "kh.section " .. generate.quote(it.title)
    end
    return ("kh.section(%s, { %s })"):format(generate.quote(it.title), table.concat(parts, ", "))
  end
  local e = it.entry
  local bare = vim.deepcopy(e)
  bare.comment = nil
  local call = generate.map_call(bare)
  local c = e.comment
  if c and c ~= "" then
    local lines = items_mod.comment_lines(c)
    if lines then
      return "kh.comment " .. kh.long(table.concat(lines, "\n")) .. "\n" .. call
    end
    -- a comment that is not `-- text` lines goes above as Lua
    return "kh.literal " .. kh.long(c) .. "\n" .. call
  end
  return call
end

--- @param tpl table valid, normalized
--- @return string
function M.render(tpl)
  local out = { table.concat(M.header_lines(), "\n"), "\n", M.PROLOGUE, "\n" }
  for i, it in ipairs(items_mod.from_template(tpl)) do
    -- the first item sits under the prologue's own blank line
    out[#out + 1] = ("\n"):rep(i == 1 and it.blank + 1 or it.blank)
    out[#out + 1] = item_text(it)
    out[#out + 1] = "\n"
  end
  if #out == 4 then
    out[#out + 1] = "\n"
  end
  return table.concat(out)
end

local function node_text(node, src)
  return vim.treesitter.get_node_text(node, src)
end

--- Run one `kh.*` statement with the recorder; returns what it recorded.
local function record(text)
  local saved, sink = kh.sink, {}
  kh.sink = sink
  local chunk, err = load(text, "=kh", "t", { kh = kh })
  local ok, rerr
  if chunk then
    ok, rerr = pcall(chunk)
  end
  kh.sink = saved
  if not chunk or not ok then
    return nil, tostring(err or rerr)
  end
  return sink[1]
end

--- The items of a kh file.
--- @param src string
--- @param opts { map_functions: string[]|nil }|nil
--- @return table[]|nil items, string|nil err
function M.items(src, opts)
  opts = opts or {}
  src = items_mod.lf(src)
  local import = require "keymap-helper.template.import"
  local fns = vim.deepcopy(opts.map_functions or { "map", "vim.keymap.set", "keymap.set" })
  if not vim.tbl_contains(fns, "map") then
    fns[#fns + 1] = "map"
  end
  local root = vim.treesitter.get_string_parser(src, "lua"):parse()[1]:root()
  local lines = vim.split(src, "\n", { plain = true })
  local out, prev_end, pending, started = {}, nil, nil, false

  --- blank lines above a statement starting at `row`; the first one counts from the prologue
  local function blank_for(row)
    local n = row - prev_end - 1
    if #out == 0 and not pending then
      n = n - 1
    end
    return math.max(0, n)
  end

  local function flush_pending()
    if pending then
      out[#out + 1] = pending.item
      prev_end = pending.e
      pending = nil
    end
  end

  for child in root:iter_children() do
    local sr, _, er, ec = child:range()
    local ctype = child:type()
    if ctype == "comment" then
      -- the header comment and anything else written between statements is not data
      local last = out[#out]
      if last and last.t == "map" and not last.entry.trailing and prev_end == sr then
        last.entry.trailing = node_text(child, src)
      end
    elseif not started and ctype == "variable_declaration" and node_text(child, src) == M.PROLOGUE then
      started, prev_end = true, er
    else
      prev_end = prev_end or -1
      local text = node_text(child, src)
      local name = ctype == "function_call" and child:field("name")[1] and node_text(child:field("name")[1], src)
      if name == "kh.section" or name == "kh.comment" or name == "kh.literal" then
        local rec, err = record(text)
        if not rec then
          return nil, ("line %d: %s"):format(sr + 1, err)
        end
        if rec.t == "literal" then
          flush_pending()
          out[#out + 1] = { t = "literal", text = kh.unwrap(rec.text), blank = blank_for(sr) }
          prev_end = er
        elseif rec.t == "section" then
          flush_pending()
          local o = rec.opts or {}
          local header
          if o.lines then
            header = { lines = o.lines }
          elseif o.style then
            header = { style = o.style }
          end
          out[#out + 1] = {
            t = "section",
            title = rec.title,
            id = o.id,
            subtitle = o.subtitle,
            header = header,
            blank = blank_for(sr),
          }
          prev_end = er
        else
          flush_pending()
          local clines = vim.split(kh.unwrap(rec.text), "\n", { plain = true })
          pending = { item = { t = "comment", lines = clines, blank = blank_for(sr) }, s = sr, e = er }
        end
      else
        local e
        if ctype == "function_call" then
          e = import.read_map(child, src, fns)
        end
        if e then
          if pending and pending.e == sr - 1 then
            -- a comment right above a map is that map's own
            e.comment = items_mod.comment_text(pending.item.lines)
            out[#out + 1] = { t = "map", entry = e, blank = pending.item.blank }
            pending = nil
          else
            flush_pending()
            out[#out + 1] = { t = "map", entry = e, blank = blank_for(sr) }
          end
          prev_end = er
        else
          flush_pending()
          local t = text
          local last_row = lines[er + 1]
          local nxt = child:next_sibling()
          if nxt and nxt:type() == "comment" and select(1, nxt:range()) == er then
            t = t .. last_row:sub(ec + 1, select(4, nxt:range()))
          end
          out[#out + 1] = { t = "literal", text = t, blank = blank_for(sr) }
          prev_end = er
        end
      end
    end
  end
  flush_pending()
  if not started then
    return nil, 'this is not a kh file (no `local kh = require "keymap-helper.kh"`)'
  end
  return out
end

--- @param src string
--- @param opts { target: string|nil, map_functions: string[]|nil }|nil
--- @return table|nil template, string|nil err
function M.parse(src, opts)
  opts = opts or {}
  local items, err = M.items(src, opts)
  if not items then
    return nil, err
  end
  return items_mod.to_template(items, { target = opts.target })
end

return M
