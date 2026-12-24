vim.api.nvim_create_user_command("BloodBuild", function()
  local ok, err = pcall(require("blood.parser").build)
  if ok then
    vim.notify("blood.nvim: parser built. Restart Neovim to use it.")
  else
    vim.notify("blood.nvim: " .. tostring(err), vim.log.levels.ERROR)
  end
end, { desc = "Download and compile the Blood parser" })
