# blood.nvim

Syntax highlighting for [Blood](https://github.com/anomalyco/blood) in Neovim.

- Recognizes `.blood` files
- Highlights them with Blood's official [tree-sitter grammar](https://github.com/anomalyco/tree-sitter-blood)
- Sets `//` comments, so `gcc` and `gc` work

It uses Neovim's built-in tree-sitter, so you don't need `nvim-treesitter`.
This is an unofficial plugin, not affiliated with the Blood project.

## Install

You need Neovim 0.11 or newer on macOS or Linux, `git` and a C compiler.

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "shime/blood.nvim" }
```

lazy.nvim builds the parser when it installs or updates the plugin. With another
plugin manager, run `:BloodBuild` after installing and after each update, then
restart Neovim.

## No colors?

Run `:checkhealth blood`. It checks Neovim, the build tools and the parser.

## Development

```sh
make lint
make test
```

`make lint` runs [selene](https://github.com/Kampfkarren/selene), at the version
in `mise.toml`, so it needs [mise](https://mise.jdx.dev).

The tests drive a real Neovim. They build the parser first, so they need a
network connection.

The grammar is pinned to one commit. To move to a newer one:

1. Change `M.revision` in `lua/blood/parser.lua`.
2. Copy over changes from the grammar's `queries/highlights.scm`, keeping two
   differences:
   - Neovim themes don't know three of the names. `@comment.doc` is
     `@comment.documentation` here, `@variable.special` is `@variable.builtin`
     and `@variant` is `@constructor`.
   - "Members, fields, parameters" comes before "Functions", because in Neovim
     the last match wins.
3. Run `make test`.

## License

[MIT](LICENSE). The highlight queries are adapted from tree-sitter-blood, also MIT.
