-- Runs every test inside a real Neovim: make test
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
local parser = require("blood.parser")
local sample = root .. "/tests/fixtures/sample.blood"

local tests = {}
local function test(name, fn)
  table.insert(tests, { name = name, fn = fn })
end

local function eq(want, got, what)
  if not vim.deep_equal(want, got) then
    error(("%s: want %s, got %s"):format(what, vim.inspect(want), vim.inspect(got)), 2)
  end
end

local function open(path)
  vim.cmd("silent edit! " .. vim.fn.fnameescape(path))
  return vim.api.nvim_get_current_buf()
end

local function highlighted(buf)
  return vim.treesitter.highlighter.active[buf] ~= nil
end

--- Runs Lua in a separate Neovim that sees the plugin at `dir`.
local function child(dir, lua, env)
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(vim.split(lua, "\n"), script)
  local result = vim
    .system({
      vim.v.progpath, "--clean", "--headless", "-n",
      "--cmd", "set runtimepath^=" .. vim.fn.fnameescape(dir),
      "-c", "luafile " .. vim.fn.fnameescape(script),
      "-c", "qall!",
    }, { text = true, env = env })
    :wait(60000)
  vim.fn.delete(script)
  return result.stdout .. result.stderr
end

--- Lua that runs :checkhealth and returns the report. Newer Neovims fill it in
--- the background, so it waits for the parser's line, which comes last.
local health_report = [[
  vim.cmd("checkhealth blood")
  local report
  vim.wait(10000, function()
    report = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    return report:find("The parser", 1, true) ~= nil
  end)
  return report
]]

--- A copy of the plugin without a parser, as after a clone with no build.
local function copy_without_parser()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  for _, name in ipairs({ "ftdetect", "ftplugin", "plugin", "queries", "lua", "build.lua" }) do
    vim.fn.system({ "cp", "-R", root .. "/" .. name, dir })
    eq(0, vim.v.shell_error, "copy of " .. name)
  end
  return dir
end

test("a .blood file is detected and highlighted", function()
  local buf = open(sample)
  eq("blood", vim.bo[buf].filetype, "filetype")
  eq(true, highlighted(buf), "highlighting")
end)

test("the sample parses without errors", function()
  local tree = vim.treesitter.get_parser(open(sample), "blood"):parse(true)[1]
  eq(false, tree:root():has_error(), "parse error")
end)

test("each kind of code gets its highlight", function()
  local buf = open(sample)
  local tree = vim.treesitter.get_parser(buf, "blood"):parse(true)[1]
  local query = vim.treesitter.query.get("blood", "highlights")
  -- The last capture over a position is the one Neovim shows.
  local function capture_at(row, col)
    local winner
    for id, node in query:iter_captures(tree:root(), buf, row, row + 1) do
      if vim.treesitter.is_in_node_range(node, row, col) then
        winner = query.captures[id]
      end
    end
    return winner
  end
  -- { text of a line, text within it, the capture that wins there }
  local cases = {
    { "namespace sample", "namespace", "keyword" },
    { "/// A point", "A point", "comment.documentation" },
    { "// Two shapes", "Two", "comment" },
    { "@derive(Copy, Eq)", "@derive", "attribute" },
    { "pub struct Point", "pub", "keyword" },
    { "    x: i64", "x", "property" },
    { "    x: i64", "i64", "type.builtin" },
    { "    y: i64 = 0", "0", "number" },
    { "    Line { a: Point", "Line", "constructor" },
    { "    Line { a: Point", "Point", "type" },
    { "pub fn area", "area", "function" },
    { "pub fn area", "s: Shape", "variable.parameter" },
    { "    match s", "match", "keyword" },
    { "        .Dot => 0", "=>", "operator" },
    { 'if ready { "hi', "hi", "string" },
    { 'if ready { "hi', "\\n", "string.escape" },
    { 'write_out(label("Ada", true))', "write_out", "function.call" },
    { 'write_out(label("Ada", true))', "true", "boolean" },
  }
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for _, case in ipairs(cases) do
    local line, text, want = unpack(case)
    local row, col
    for i, content in ipairs(lines) do
      local at = content:find(line, 1, true)
      if at then
        row, col = i - 1, content:find(text, at, true) - 1
        break
      end
    end
    assert(row, "not in the sample: " .. line)
    eq(want, capture_at(row, col), ("%q in %q"):format(text, line))
  end
end)

test("every highlight name is one that Neovim themes color", function()
  for _, name in ipairs(vim.treesitter.query.get("blood", "highlights").captures) do
    local group = name
    while group and vim.fn.hlexists("@" .. group) == 0 do
      group = group:match("^(.*)%.[^.]*$")
    end
    assert(group, "@" .. name .. " is not a standard highlight group")
  end
end)

test("gcc toggles a // comment", function()
  local buf = open(sample)
  local before = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  vim.cmd("normal gcc")
  eq("// " .. before, vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1], "commented")
  vim.cmd("normal gcc")
  eq(before, vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1], "uncommented")
end)

test("changing the filetype turns it all off", function()
  local buf = open(sample)
  vim.bo[buf].filetype = "text"
  eq(false, highlighted(buf), "highlighting")
  assert(vim.bo[buf].commentstring ~= "// %s", "commentstring stayed")
end)

test("the parser is the pinned revision", function()
  eq(parser.revision, parser.installed_revision(), "revision")
end)

test("checkhealth finds nothing wrong", function()
  local report = assert(loadstring(health_report))()
  assert(report:find("installed and up to date", 1, true), report)
  assert(not report:find("ERROR", 1, true) and not report:find("WARNING", 1, true), report)
end)

test("without a parser a file still opens and says what to run", function()
  local dir = copy_without_parser()
  local output = child(dir, ([[
    vim.cmd.edit(%q)
    print("filetype=" .. vim.bo.filetype .. " lines=" .. vim.api.nvim_buf_line_count(0))
    print("highlighted=" .. tostring(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil))
  ]]):format(sample))
  vim.fn.delete(dir, "rf")
  assert(output:find("filetype=blood lines=" .. #vim.fn.readfile(sample), 1, true), output)
  assert(output:find("highlighted=false", 1, true), output)
  assert(output:find("run :BloodBuild", 1, true), output)
end)

test("checkhealth reports a missing and a broken parser", function()
  local dir = copy_without_parser()
  local report = "print((function() " .. health_report .. " end)())"
  local missing = child(dir, report)
  vim.fn.mkdir(dir .. "/parser")
  vim.fn.writefile({ "not a parser" }, dir .. "/parser/blood.so")
  local broken = child(dir, report)
  vim.fn.delete(dir, "rf")
  assert(missing:find("The parser does not load", 1, true), missing)
  assert(broken:find("The parser does not load", 1, true), broken)
end)

test("a failed :BloodBuild says why and keeps the old parser", function()
  local dir = copy_without_parser()
  vim.fn.mkdir(dir .. "/parser")
  vim.fn.writefile({ "old" }, dir .. "/parser/blood.so")
  local output = child(dir, 'vim.cmd("BloodBuild")', { CC = "no-such-compiler" })
  local kept = vim.fn.readfile(dir .. "/parser/blood.so")
  vim.fn.delete(dir, "rf")
  assert(output:find("could not run no-such-compiler", 1, true), output)
  eq({ "old" }, kept, "old parser")
end)

test("build.lua installs a parser that works", function()
  local dir = copy_without_parser()
  local output = child(dir, ([[
    dofile(%q)
    vim.cmd.edit(%q)
    print("highlighted=" .. tostring(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil))
  ]]):format(dir .. "/build.lua", sample))
  vim.fn.delete(dir, "rf")
  assert(output:find("highlighted=true", 1, true), output)
end)

local failed = 0
for _, t in ipairs(tests) do
  local ok, err = xpcall(t.fn, debug.traceback)
  io.stdout:write((ok and "ok    " or "FAIL  ") .. t.name .. "\n")
  if not ok then
    failed = failed + 1
    io.stdout:write(err .. "\n")
  end
end
io.stdout:write(("%d passed, %d failed\n"):format(#tests - failed, failed))
vim.cmd(failed == 0 and "qall!" or "cquit 1")
