local M = {}

M.url = "https://github.com/anomalyco/tree-sitter-blood"
-- queries/blood/highlights.scm is written for this revision; change them together.
M.revision = "53868306130cb4039580b2d12bf9d57684f93ab8"

local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h")

-- Neovim loads any parser/blood.* as the parser, so no other file may be named so.
M.path = root .. "/parser/blood.so"
M.revision_path = root .. "/parser/revision"

local function run(cmd, cwd)
  local started, process = pcall(vim.system, cmd, { cwd = cwd, text = true })
  if not started then
    error(("could not run %s: is it installed?"):format(cmd[1]), 0)
  end
  local result = process:wait()
  if result.code ~= 0 then
    error(("%s failed:\n%s"):format(table.concat(cmd, " "), result.stderr), 0)
  end
end

--- The C compiler to use: $CC when set, else cc.
function M.compiler()
  local cc = vim.env.CC
  return (cc and cc ~= "") and cc or "cc"
end

--- The revision the installed parser was built from, or nil.
function M.installed_revision()
  local file = io.open(M.revision_path)
  if not file then
    return nil
  end
  local revision = file:read("*l")
  file:close()
  return revision
end

local function download_and_compile(dir)
  run({ "git", "init", "--quiet" }, dir)
  run({ "git", "fetch", "--quiet", "--depth", "1", M.url, M.revision }, dir)
  run({ "git", "checkout", "--quiet", "FETCH_HEAD" }, dir)
  vim.fn.mkdir(vim.fs.dirname(M.path), "p")
  -- Compile beside the old parser and rename over it: a failed build leaves the
  -- old one working, and a running Neovim keeps the file it has loaded.
  local new = vim.fs.dirname(M.path) .. "/new-blood.so"
  run({ M.compiler(), "-O2", "-shared", "-fPIC", "-Isrc", "src/parser.c", "src/scanner.c", "-o", new }, dir)
  assert(vim.uv.fs_rename(new, M.path))
end

--- Downloads the pinned grammar and compiles it. Raises an error on failure.
function M.build()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local ok, err = pcall(download_and_compile, dir)
  vim.fn.delete(dir, "rf")
  if not ok then
    error(err, 0)
  end
  local file = assert(io.open(M.revision_path, "w"))
  file:write(M.revision, "\n")
  file:close()
end

return M
