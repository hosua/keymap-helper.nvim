-- The scripts end to end, as the owner runs them, on a throwaway copy of a real mappings.lua.
local plugin = vim.fn.fnamemodify(debug.getinfo(1, "S").source:gsub("^@", ""), ":p:h:h:h")
local OWNER = plugin .. "/tests/fixtures/template/owner_mappings.lua"

local function run(script, args, stdin)
  local env = vim.tbl_extend("force", vim.fn.environ(), {})
  local cmd = vim.list_extend({ plugin .. "/scripts/" .. script }, args)
  local res = vim.system(cmd, { text = true, stdin = stdin, env = env }):wait()
  return res
end

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read "*a"
  f:close()
  return s
end

describe("kh scripts", function()
  it("kh-migrate, then kh-migrate --write, then kh-generate --check", function()
    local root = tmpdir()
    vim.fn.mkdir(root .. "/lua", "p")
    local src = read(OWNER)
    vim.fn.writefile(vim.fn.readfile(OWNER), root .. "/lua/mappings.lua")

    local r = run("kh-migrate", { "--root=" .. root })
    eq(0, r.code, r.stderr)
    ok(r.stdout:find("migrated 78 maps", 1, true), r.stdout)
    eq(src, read(root .. "/lua/mappings.lua"), "migrate must not touch mappings.lua")

    r = run("kh-migrate", { "--root=" .. root, "--write" })
    eq(0, r.code, r.stderr)
    ok(r.stdout:find("backup:", 1, true), r.stdout)
    r = run("kh-generate", { "--root=" .. root, "--check" })
    eq(0, r.code, r.stderr)
    local out = read(root .. "/lua/mappings.lua")
    eq(src, require("keymap-helper.template.generate").strip_header(out))
  end)

  it("kh-convert goes json -> kh -> json -> lua through files and pipes", function()
    local dir = tmpdir()
    local r = run("kh-convert", { "--from", "lua", "--to", "json", "--input", OWNER, "--output", dir .. "/a.json" })
    eq(0, r.code, r.stderr)
    r =
      run("kh-convert", { "--from", "json", "--to", "kh", "--input", dir .. "/a.json", "--output", dir .. "/a.kh.lua" })
    eq(0, r.code, r.stderr)
    r = run("kh-convert", { "--from", "kh", "--to", "lua", "--no-header", "--input", dir .. "/a.kh.lua" })
    eq(0, r.code, r.stderr)
    eq(read(OWNER), r.stdout)
    r = run("kh-convert", { "--from", "json", "--to", "lua" }, "{")
    eq(1, r.code)
    ok(r.stderr:find("not valid JSON", 1, true), r.stderr)
    r = run("kh-convert", { "--to", "lua" })
    eq(2, r.code)
  end)
end)
