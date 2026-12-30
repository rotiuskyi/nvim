# Neovim

A small config for Neovim 0.12+: C, Rust, Odin, C3 and C# with their
language servers, syntax highlighting for the rest. Plugins come through
`vim.pack`, and nothing needs a Nerd Font.

## Setup

```bash
brew install neovim fzf ripgrep tree-sitter-cli
git clone <this repository> ~/.config/nvim
rustup component add rust-analyzer
nvim        # the first start installs the plugins, parsers and language servers
```

`clangd` comes with the Xcode Command Line Tools. A C project with its own
include paths or flags needs a `compile_commands.json` or `compile_flags.txt`.

The C# server is installed only if the .NET SDK is there. `:Mason` shows the
servers, `:lua vim.pack.update()` updates the plugins.

## Keys

The leader is `Space`.

### Files and search

| Key | Does |
|---|---|
| `Ctrl+P`, `Space Space` | find a file |
| `Space /` | grep the project |
| `Space f b` | buffers |
| `Space f h` | help |
| `Space e` | file explorer (netrw) |
| `Ctrl+F` | find in the file; with a selection, find the selection |
| `Esc` | clear the search highlight |

In a picker: `Ctrl+Q` sends the selection to the quickfix list, `Ctrl+H`
shows hidden files, `Ctrl+N` the ignored ones, `Ctrl+P` toggles the preview.

### Editing

| Key | Does |
|---|---|
| `Ctrl+S` | save |
| `Ctrl+Z`, `Ctrl+Y` | undo, redo |
| `Ctrl+A`, `Ctrl+E` | start, end of the line |
| `Space a` | select all |
| `Ctrl+/` | toggle a comment |
| `Alt+Up`, `Alt+Down` | move the line or the selection |
| `Tab`, `Shift+Tab` | indent, outdent the selection |

`Alt+Up` and `Alt+Down` need "Use Option as Meta key" in Terminal.app.

### Windows and buffers

| Key | Does |
|---|---|
| `Ctrl+H` `J` `K` `L` | focus the window to the left, below, above, to the right |
| `Space W` | the window prefix, in place of `Ctrl+W`: `Space W v` splits |
| `Ctrl+W` | close the buffer |
| `Space z` | Zen Mode |

### Code

| Key | Does |
|---|---|
| `gd` | go to the definition |
| `K` | documentation |
| `grn` | rename |
| `gra` | code action |
| `grr` | references |
| `gri`, `grt` | implementation, type definition |
| `Space w s` | workspace symbol |
| `Space f o` | format the buffer |
| `Space t h` | toggle the inlay hints of the cursor line |
| `Space t k` | toggle the documentation shown as the cursor rests |
| `Space d` | the diagnostic under the cursor |
| `[d`, `]d` | previous, next diagnostic |
| `Space q` | diagnostics in the location list |

Rust is formatted on save.

### Completion

| Key | Does |
|---|---|
| `Tab`, `Shift+Tab` | next, previous item |
| `Ctrl+J`, `Ctrl+K` | the same |
| `Enter` | accept |
| `Ctrl+N` | accept the first item |
| `Ctrl+B`, `Ctrl+F` | scroll the documentation |

### Rust

| Key | Does |
|---|---|
| `Space r b` | `cargo build` |
| `Space r t` | `cargo test` |
| `Space r c` | `cargo clippy` |
| `Space c t` | toggle crates.nvim in `Cargo.toml` |
| `Space c r` | reload the crates |
| `Space c u` | upgrade the crate under the cursor |
| `Space c A` | upgrade every crate |

## Layout

```
init.lua
lua/
  plugins.lua      the plugins and their settings
  config.lua       options
  keymap.lua       keys
  lsp.lua          what every language server shares
  diagnostics.lua  inline diagnostics cut and wrapped to the window
  hover.lua        documentation as the cursor rests on a symbol
  inlayhint.lua    inlay hints for the cursor line only
  autocmd.lua      format on save, per-language settings
lsp/               a file per language server
```
