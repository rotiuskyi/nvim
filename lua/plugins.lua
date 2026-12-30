-- Plugins are managed by vim.pack, Neovim's own package manager. There is no
-- bootstrap step: vim.pack.add clones what is missing on startup, at the
-- revisions in nvim-pack-lock.json, and `:lua vim.pack.update()` opens a
-- confirmation buffer with the changelog before pulling anything.

-- 1. colours
vim.pack.add({
  { src = "https://github.com/folke/tokyonight.nvim" },
})

-- 2. status line
vim.pack.add({
  { src = "https://github.com/nvim-lualine/lualine.nvim" },
})

require("lualine").setup({
  options = {
    -- nothing here needs a Nerd Font: no icons anywhere in this config
    icons_enabled = false,
    -- one line for every split, and the one Zen Mode leaves in sight
    globalstatus = true,
    theme = "tokyonight",
    component_separators = { left = "│", right = "│" },
    section_separators = { left = "", right = "" },
  },
})

-- 3. language server installer
vim.pack.add({
  { src = "https://github.com/mason-org/mason.nvim" },
})

require("mason").setup()

-- the servers install themselves on the first start; rust-analyzer comes with
-- rustup, clangd with the Xcode Command Line Tools, and the C# one is a .NET
-- tool, so it waits for the SDK
local servers = { "ols", "c3-lsp" }
if vim.fn.executable("dotnet") == 1 then
  table.insert(servers, "roslyn-language-server")
end

local registry = require("mason-registry")
local absent = vim.tbl_filter(function(name)
  return not registry.is_installed(name)
end, servers)
if #absent > 0 then
  registry.refresh(vim.schedule_wrap(function()
    for _, name in ipairs(absent) do
      local found, package = pcall(registry.get_package, name)
      if found and not package:is_installing() then
        package:install({}, vim.schedule_wrap(function(ok)
          if ok then
            vim.notify(name .. " installed")
          else
            vim.notify(name .. " did not install, see :MasonLog", vim.log.levels.WARN)
          end
        end))
      end
    end
  end))
end

-- 4. pickers
vim.pack.add({
  { src = "https://github.com/ibhagwan/fzf-lua" },
})

local fzf_actions = require("fzf-lua.actions")
require("fzf-lua").setup({
  winopts = { backdrop = 85 },
  defaults = { file_icons = false },
  keymap = {
    builtin = {
      ["<C-f>"] = "preview-page-down",
      ["<C-b>"] = "preview-page-up",
      ["<C-p>"] = "toggle-preview",
    },
    fzf = {
      ["ctrl-a"] = "toggle-all",
      ["ctrl-t"] = "first",
      ["ctrl-g"] = "last",
      ["ctrl-d"] = "half-page-down",
      ["ctrl-u"] = "half-page-up",
    },
  },
  actions = {
    files = {
      ["ctrl-q"] = fzf_actions.file_sel_to_qf,
      ["ctrl-n"] = fzf_actions.toggle_ignore,
      ["ctrl-h"] = fzf_actions.toggle_hidden,
      ["enter"] = fzf_actions.file_edit_or_qf,
    },
  },
})

-- 5. completion
vim.pack.add({
  { src = "https://github.com/saghen/blink.cmp", version = vim.version.range("^1") },
})

require("blink.cmp").setup({
  fuzzy = { implementation = "prefer_rust_with_warning" },
  signature = { enabled = true },
  keymap = {
    preset = "default",
    ["<C-space>"] = {},
    ["<C-p>"] = {},
    -- the end of the line, see lua/keymap.lua; the menu closes on <Esc>
    ["<C-e>"] = {},
    -- Enter accepts the highlighted item and Tab walks the list, the way the
    -- previous nvim-cmp setup behaved. Both fall through when the menu is
    -- closed, so Enter still breaks a line and Tab still indents.
    ["<CR>"] = { "accept", "fallback" },
    ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
    ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
    -- redo, see lua/keymap.lua; the documentation shows by itself
    ["<C-y>"] = {},
    ["<C-n>"] = { "select_and_accept" },
    ["<C-k>"] = { "select_prev", "fallback" },
    ["<C-j>"] = { "select_next", "fallback" },
    ["<C-b>"] = { "scroll_documentation_up", "fallback" },
    ["<C-f>"] = { "scroll_documentation_down", "fallback" },
    ["<C-l>"] = { "snippet_forward", "fallback" },
    ["<C-h>"] = { "snippet_backward", "fallback" },
  },

  completion = {
    -- the kind of an item as a word, not as an icon
    menu = { draw = { columns = { { "label", "label_description", gap = 1 }, { "kind" } } } },
    documentation = {
      auto_show = true,
      auto_show_delay_ms = 200,
    },
  },

  cmdline = {
    keymap = {
      preset = "inherit",
      ["<CR>"] = { "accept_and_enter", "fallback" },
    },
  },

  sources = { default = { "lsp" } },
})

-- 6. syntax
vim.pack.add({
  { src = "https://github.com/nvim-treesitter/nvim-treesitter" },
})

local treesitter = require("nvim-treesitter")

local parsers = { "c", "rust", "toml", "ron", "lua", "vim", "vimdoc", "c_sharp", "c3", "odin", "xml", "markdown", "markdown_inline" }
local installed = treesitter.get_installed()
local missing = vim.tbl_filter(function(lang)
  return not vim.tbl_contains(installed, lang)
end, parsers)
if #missing > 0 then
  if vim.fn.executable("tree-sitter") == 1 then
    treesitter.install(missing)
  else
    vim.notify("No syntax parsers: `brew install tree-sitter-cli` and restart", vim.log.levels.WARN)
  end
end

-- the main branch installs parsers but never starts a highlighter itself
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("TreesitterHighlight", { clear = true }),
  callback = function(args)
    local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
    if not lang then
      return
    end
    if pcall(vim.treesitter.start, args.buf, lang) then
      vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
  desc = "Enable treesitter highlighting when a parser is available",
})

-- 7. C#: roslyn.nvim finds the server on PATH and starts it by itself
vim.pack.add({
  { src = "https://github.com/seblyng/roslyn.nvim" },
})

-- 8. Cargo.toml
vim.pack.add({
  { src = "https://github.com/saecki/crates.nvim", version = "stable" },
})

require("crates").setup({
  completion = { crates = { enabled = true } },
  -- crates.nvim answers as an in-process language server, so its completions
  -- and hovers arrive through blink.cmp's lsp source with nothing to wire up
  lsp = { enabled = true, actions = true, completion = true, hover = true },
})

-- 9. distraction-free editing
vim.pack.add({
  { src = "https://github.com/folke/zen-mode.nvim" },
})

require("zen-mode").setup({
  window = { backdrop = 0.95, width = 120, height = 1 },
})

-- :q in Zen Mode would only close its window and leave the one underneath, so
-- it took two. Zen Mode is closed here and the quit asked again.
vim.api.nvim_create_autocmd("QuitPre", {
  group = vim.api.nvim_create_augroup("ZenQuit", { clear = true }),
  callback = function()
    local zen = require("zen-mode.view")
    if zen.is_open() and vim.api.nvim_get_current_win() == zen.win then
      zen.close()
      vim.schedule(function()
        vim.cmd("quit")
      end)
    end
  end,
  desc = "Quit through Zen Mode",
})
