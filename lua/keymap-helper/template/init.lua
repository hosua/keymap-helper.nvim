--- The keymap template workflow: import a hand-written mappings file into the
--- template, generate the mappings file back out of it. Every function returns
--- `result, err`: a table on success, nil and a message on failure. Nothing
--- here prints or opens a window; the command and the scripts decide how to
--- show it, and pass `confirm` when a step needs a yes.
local Path = require "plenary.path"
local backup = require "keymap-helper.template.backup"
local generate = require "keymap-helper.template.generate"
local edit = require "keymap-helper.template.edit"
local import = require "keymap-helper.template.import"
local json = require "keymap-helper.template.json"
local khfile = require "keymap-helper.template.khfile"
local schema = require "keymap-helper.template.schema"

local M = {}

--- @class KeymapHelperTemplateOpts
--- @field root string|nil config root; relative paths resolve against it (default stdpath("config"))
--- @field template string|nil template path (default config `template.path`)
--- @field target string|nil generated file (default the template's `target`, else config `template.target`)
--- @field backups boolean|nil default config `template.backups`
--- @field drop_headers boolean|nil import: ignore the file's category headers (default: they become categories)
--- @field keep_headers boolean|nil import: legacy, `false` means `drop_headers`
--- @field confirm (fun(message: string): boolean)|nil asked before a risky overwrite; absent means "no"
--- @field now integer|nil epoch seconds, for tests
--- @field timeout number|nil analyze: seconds to wait for the scratch nvim

local function absolute(root, p)
  if vim.startswith(p, "/") or vim.startswith(p, "~") then
    return vim.fn.fnamemodify(p, ":p")
  end
  return root .. "/" .. p
end

--- @param opts KeymapHelperTemplateOpts|nil
--- @return { root: string, template: string, target: string, backups: boolean, template_name: string }
function M.paths(opts)
  opts = opts or {}
  local cfg = require("keymap-helper.config").get().template
  local root = (opts.root or vim.fn.stdpath "config"):gsub("/+$", "")
  local template = absolute(root, opts.template or cfg.path)
  local name = opts.template or cfg.path
  if vim.startswith(template, root .. "/") then
    name = template:sub(#root + 2)
  end
  local backups = opts.backups
  if backups == nil then
    backups = cfg.backups
  end
  return {
    root = root,
    template = template,
    template_name = name,
    kh = khfile.path_for(template),
    target = opts.target and absolute(root, opts.target) or nil,
    default_target = cfg.target,
    backups = backups,
  }
end

--- Read, decode, normalise and validate the template file.
--- @param path string
--- @return table|nil template, string|nil err
function M.load(path)
  local text = generate.read(path)
  if not text then
    return nil, ("no template at %s (run :KeymapHelper import)"):format(path)
  end
  local tpl, err = json.decode(require("keymap-helper.template.items").lf(text))
  if not tpl then
    return nil, ("%s is not valid JSON: %s"):format(path, err)
  end
  tpl = schema.normalize(tpl)
  local errs = schema.validate(tpl)
  if #errs > 0 then
    return nil, ("%s is invalid:\n  %s"):format(path, table.concat(errs, "\n  "))
  end
  return tpl
end

--- Write the template JSON, backing up the file it replaces.
--- @return string|nil backup_path, string|nil err
local function save(tpl, path, p, now)
  local errs = schema.validate(tpl)
  if #errs > 0 then
    return nil, "template is invalid, nothing was written:\n  " .. table.concat(errs, "\n  ")
  end
  local bak, err
  if p.backups then
    bak, err = backup.create(path, now)
    if err then
      return nil, err
    end
  end
  local ok, werr = generate.atomic_write(path, json.encode(tpl))
  if not ok then
    return nil, werr
  end
  return bak or ""
end

--- Write the kh file that mirrors the template. It is derived, so no backup.
--- @return boolean|nil ok, string|nil err
local function save_kh(tpl, p)
  if generate.read(p.kh) == khfile.render(tpl) then
    return true
  end
  return generate.atomic_write(p.kh, khfile.render(tpl))
end

local function ask(opts, message)
  if not opts.confirm then
    return false, message .. "\n  (needs a yes: pass --yes, or use the :KeymapHelper command)"
  end
  return opts.confirm(message) == true
end

--- Where `generate` writes: an explicit target, else the template's own.
local function target_of(p, tpl)
  return p.target or absolute(p.root, tpl and tpl.target or p.default_target)
end

local function counts(tpl)
  local maps, raw = 0, 0
  for _, e in ipairs(tpl.entries) do
    if e.kind == "map" then
      maps = maps + 1
    else
      raw = raw + 1
    end
  end
  return maps, raw
end

local function parse_source(p, opts, source, disk)
  local cfg = require("keymap-helper.config").get()
  return import.parse(generate.strip_header(disk), {
    drop_headers = opts.drop_headers,
    keep_headers = opts.keep_headers,
    map_functions = cfg.map_functions,
    header_pattern = cfg.header_pattern,
    target = vim.startswith(source, p.root .. "/") and source:sub(#p.root + 2) or source,
  })
end

--- Build the template from the mappings file. Does nothing when the template
--- already generates that file. Never touches the mappings file.
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil result { status = "imported"|"in_sync", template, maps, raw, backup? }, string|nil err
function M.import(opts)
  opts = opts or {}
  local p = M.paths(opts)
  local existing, load_err
  if Path:new(p.template):exists() then
    existing, load_err = M.load(p.template)
  end
  local source = target_of(p, existing)
  local disk = generate.read(source)
  if not disk then
    return nil, ("nothing to import: %s does not exist"):format(source)
  end
  if existing then
    local want = generate.render(existing, { target = source, template_name = p.template_name })
    if generate.strip_header(disk) == generate.strip_header(want) then
      local maps, raw = counts(existing)
      return { status = "in_sync", template = p.template, maps = maps, raw = raw }
    end
  end
  if Path:new(p.template):exists() then
    local head = load_err and ("The template is unreadable (%s):"):format(load_err:match "^[^\n]*")
      or "This file does not match the template:"
    local yes, msg = ask(
      opts,
      ("%s\n  %s\nImport it again and replace the template?\n  %s\nThe old template is backed up first."):format(
        head,
        source,
        p.template
      )
    )
    if not yes then
      return nil, msg or "import cancelled, the template is unchanged"
    end
  end
  local tpl = parse_source(p, opts, source, disk)
  local bak, err = save(tpl, p.template, p, opts.now)
  if err then
    return nil, err
  end
  local _, kerr = save_kh(tpl, p)
  if kerr then
    return nil, kerr
  end
  local maps, raw = counts(tpl)
  return {
    status = "imported",
    template = p.template,
    kh = p.kh,
    maps = maps,
    raw = raw,
    backup = bak ~= "" and bak or nil,
  }
end

--- One step for an existing hand-written mappings file: build the template
--- and the kh file from it, replacing (and backing up) any template that is
--- there. The mappings file is left alone unless `opts.write` asks for it to
--- be generated again (with the usual backup).
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil result, string|nil err
function M.migrate(opts)
  opts = opts or {}
  local p = M.paths(opts)
  local source = opts.target and p.target or absolute(p.root, p.default_target)
  local disk = generate.read(source)
  if not disk then
    return nil, ("nothing to migrate: %s does not exist"):format(source)
  end
  local tpl = parse_source(p, opts, source, disk)
  local errs = schema.validate(schema.normalize(tpl))
  if #errs > 0 then
    return nil, "the imported template is invalid, nothing was written:\n  " .. table.concat(errs, "\n  ")
  end
  local bak, err = save(tpl, p.template, p, opts.now)
  if err then
    return nil, err
  end
  local _, kerr = save_kh(tpl, p)
  if kerr then
    return nil, kerr
  end
  local maps, raw = counts(tpl)
  local res = {
    status = "migrated",
    template = p.template,
    kh = p.kh,
    target = source,
    maps = maps,
    raw = raw,
    backup = bak ~= "" and bak or nil,
  }
  if opts.write then
    local w, werr = generate.write(
      schema.normalize(tpl),
      source,
      { backups = p.backups, now = opts.now, template_name = p.template_name }
    )
    if not w then
      return nil, werr
    end
    res.written = w.changed
    res.target_backup = w.backup
  end
  return res
end

local function info(p, tpl)
  local target = target_of(p, tpl)
  local disk = generate.read(target)
  return {
    root = p.root,
    template = p.template,
    template_name = p.template_name,
    target = target,
    backups = p.backups,
    target_exists = disk ~= nil,
    target_generated = disk ~= nil and generate.has_header(disk),
  }
end

--- What the terminal UI shows: the template (or `status = "missing"` when
--- there is none yet), with the Lua line of every map. Writes nothing.
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil view, string|nil err
function M.show(opts)
  local p = M.paths(opts)
  if not Path:new(p.template):exists() then
    local missing = info(p, nil)
    missing.status = "missing"
    missing.source_exists = Path:new(missing.target):exists()
    return missing
  end
  local tpl, err = M.load(p.template)
  if not tpl then
    return nil, err
  end
  return vim.tbl_extend("error", info(p, tpl), edit.view(tpl), { status = "ready" })
end

--- What an import would build from the mappings file, without writing it.
--- `opts.drop_headers` picks the mode. Same shape as `show`, status "preview".
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil view, string|nil err
function M.preview(opts)
  opts = opts or {}
  local p = M.paths(opts)
  local existing = Path:new(p.template):exists() and M.load(p.template) or nil
  local source = target_of(p, existing)
  local disk = generate.read(source)
  if not disk then
    return nil, ("nothing to import: %s does not exist"):format(source)
  end
  local tpl = parse_source(p, opts, source, disk)
  return vim.tbl_extend("error", info(p, tpl), edit.view(tpl), { status = "preview" })
end

--- Apply a plan from the UI (see edit.lua) to the template on disk, backing
--- up the old file first.
--- @param plan table
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil result { template, backup? }, string|nil err
function M.save_plan(plan, opts)
  opts = opts or {}
  local p = M.paths(opts)
  local tpl, err = M.load(p.template)
  if not tpl then
    return nil, err
  end
  local new, perr = edit.apply_plan(tpl, plan)
  if not new then
    return nil, perr
  end
  local bak, serr = save(new, p.template, p, opts.now)
  if serr then
    return nil, serr
  end
  return { template = p.template, backup = bak ~= "" and bak or nil }
end

--- Write the mappings file from the template.
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil result { status = "written"|"unchanged", target, backup? }, string|nil err
function M.generate(opts)
  opts = opts or {}
  local p = M.paths(opts)
  local tpl, err = M.load(p.template)
  if not tpl then
    return nil, err
  end
  local target = target_of(p, tpl)
  local disk = generate.read(target)
  if disk and not generate.has_header(disk) then
    local yes, msg = ask(
      opts,
      ("This file was not generated by keymap-helper (no AUTOGENERATED header):\n  %s\nOverwrite it? It is backed up first."):format(
        target
      )
    )
    if not yes then
      return nil, msg or "generate cancelled, nothing was written"
    end
  end
  local res, werr =
    generate.write(tpl, target, { backups = p.backups, now = opts.now, template_name = p.template_name })
  if not res then
    return nil, werr
  end
  local _, kerr = save_kh(tpl, p)
  if kerr then
    return nil, kerr
  end
  return {
    status = res.changed and "written" or "unchanged",
    target = target,
    kh = p.kh,
    backup = res.backup,
  }
end

--- Who defines each key, by running your real config in a scratch nvim and
--- the generated file on top of it (see analyze.lua). Writes nothing.
--- @param opts KeymapHelperTemplateOpts|nil
--- @return table|nil result, string|nil err
function M.analyze(opts)
  opts = opts or {}
  local p = M.paths(opts)
  local tpl, err = M.load(p.template)
  if not tpl then
    return nil, err
  end
  local plugin_root =
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)))))
  return require("keymap-helper.template.analyze").run {
    tpl = tpl,
    root = p.root,
    target = target_of(p, tpl),
    template_name = p.template_name,
    timeout = opts.timeout,
    plugin_root = plugin_root,
  }
end

--- Whether the file on disk is what the template generates.
--- @param opts KeymapHelperTemplateOpts|nil
--- @return boolean|nil in_sync, string|nil reason (an error when the template cannot be read)
function M.check(opts)
  local p = M.paths(opts)
  local tpl, err = M.load(p.template)
  if not tpl then
    return nil, err
  end
  local target = target_of(p, tpl)
  local ok, reason = generate.check(tpl, target, { template_name = p.template_name })
  if not ok then
    return ok, reason
  end
  local disk = generate.read(p.kh)
  if not disk then
    return false, p.kh .. " does not exist (run generate or migrate)"
  end
  if disk ~= khfile.render(tpl) then
    return false, p.kh .. " differs from what the template says (run generate)"
  end
  return true
end

local FORMATS = { json = true, kh = true, lua = true }

--- Convert between the three spellings of the same keymaps.
--- @param from "json"|"kh"|"lua"
--- @param to "json"|"kh"|"lua"
--- @param text string the input file's text
--- @param opts { header: boolean|nil, template_name: string|nil, target: string|nil }|nil
---   header: write the AUTOGENERATED header on `lua` output (default true)
--- @return string|nil text, string|nil err
function M.convert(from, to, text, opts)
  opts = opts or {}
  if not (FORMATS[from] and FORMATS[to]) then
    return nil, "formats are json, kh and lua"
  end
  local cfg = require("keymap-helper.config").get()
  local tpl, err
  if from == "json" then
    local decoded, derr = json.decode(require("keymap-helper.template.items").lf(text))
    if not decoded then
      return nil, "the input is not valid JSON: " .. derr
    end
    tpl = schema.normalize(decoded)
  elseif from == "kh" then
    tpl, err = khfile.parse(text, { target = opts.target, map_functions = cfg.map_functions })
    if not tpl then
      return nil, err
    end
    tpl = schema.normalize(tpl)
  else
    tpl = schema.normalize(import.parse(generate.strip_header(text), {
      map_functions = cfg.map_functions,
      header_pattern = cfg.header_pattern,
      target = opts.target,
    }))
  end
  local errs = schema.validate(tpl)
  if #errs > 0 then
    return nil, "the input makes an invalid template:\n  " .. table.concat(errs, "\n  ")
  end
  if to == "json" then
    return json.encode(tpl)
  elseif to == "kh" then
    return khfile.render(tpl)
  end
  if opts.header == false then
    local body = generate.body(tpl)
    return body .. (body ~= "" and "\n" or "")
  end
  return generate.render(tpl, { template_name = opts.template_name })
end

return M
