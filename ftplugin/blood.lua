if vim.b.did_ftplugin then
  return
end
vim.b.did_ftplugin = 1

vim.bo.commentstring = "// %s"
vim.bo.comments = ":///,://"
vim.b.undo_ftplugin = "setlocal commentstring< comments< | lua vim.treesitter.stop()"

local ok, err = pcall(vim.treesitter.start, 0, "blood")
if not ok then
  vim.notify_once("blood.nvim: no highlighting, run :BloodBuild\n" .. tostring(err), vim.log.levels.WARN)
end
