local parser = require("blood.parser")

local M = {}

function M.check()
  vim.health.start("blood.nvim")

  if vim.fn.has("nvim-0.11") == 1 then
    vim.health.ok("Neovim is 0.11 or newer")
  else
    vim.health.error("Neovim 0.11 or newer is required")
  end

  for _, tool in ipairs({ "git", parser.compiler() }) do
    if vim.fn.executable(tool) == 1 then
      vim.health.ok(tool .. " is installed")
    else
      vim.health.error(tool .. " is not installed; :BloodBuild needs it")
    end
  end

  -- A missing parser is returned as nil and a message, a broken one is raised.
  local ok, loaded, err = pcall(vim.treesitter.language.add, "blood")
  if not (ok and loaded) then
    vim.health.error("The parser does not load: " .. tostring(err or loaded), "Run :BloodBuild")
  elseif parser.installed_revision() ~= parser.revision then
    vim.health.warn("The parser is not the version this plugin expects", "Run :BloodBuild and restart Neovim")
  else
    vim.health.ok("The parser is installed and up to date")
  end
end

return M
