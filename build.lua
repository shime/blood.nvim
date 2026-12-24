-- lazy.nvim runs this file when it installs or updates the plugin.
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
dofile(root .. "/lua/blood/parser.lua").build()
