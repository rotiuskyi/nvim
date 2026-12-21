-- C3. Install with `:MasonInstall c3-lsp`.
return {
  cmd = { "c3lsp" },
  -- .c3, .c3i and .c3t all land on the c3 filetype
  filetypes = { "c3" },
  root_markers = { "project.json", "manifest.json", ".git" },
}
