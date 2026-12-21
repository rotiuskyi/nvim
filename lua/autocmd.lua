local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

autocmd("TextYankPost", {
  group = augroup("YankHighlight", { clear = true }),
  pattern = "*",
  callback = function()
    vim.hl.on_yank({ timeout = 170 })
  end,
})

autocmd("VimResized", {
  group = augroup("ResizeSplits", { clear = true }),
  command = "tabdo wincmd =",
})

autocmd("BufWritePre", {
  group = augroup("RustFormatOnSave", { clear = true }),
  pattern = "*.rs",
  callback = function(args)
    if #vim.lsp.get_clients({ bufnr = args.buf, name = "rust-analyzer" }) > 0 then
      vim.lsp.buf.format({ bufnr = args.buf, timeout_ms = 3000 })
    end
  end,
  desc = "Format Rust buffers with rustfmt via rust-analyzer",
})

autocmd("FileType", {
  group = augroup("RustFileSettings", { clear = true }),
  pattern = "rust",
  -- indentation already matches rustfmt globally; only the line length differs
  callback = function()
    vim.opt_local.colorcolumn = "100"
  end,
  desc = "rustfmt's line length for Rust files",
})

autocmd("FileType", {
  group = augroup("OdinFileSettings", { clear = true }),
  pattern = "odin",
  callback = function()
    vim.opt_local.expandtab = false
  end,
  desc = "Tabs, as odinfmt writes them",
})
