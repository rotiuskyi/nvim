-- C. Comes with the Xcode Command Line Tools: `xcode-select --install`.
return {
  cmd = { "clangd" },
  filetypes = { "c" },
  root_markers = { ".clangd", "compile_commands.json", "compile_flags.txt", ".git" },
}
