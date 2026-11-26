-- Project-local Neovim settings. Loaded only when nvim is started from this
-- directory and 'exrc' is on (`vim.o.exrc = true` in your config); Neovim asks
-- once whether to trust the file.

-- Anomaly mod scripts are Lua, so lua-language-server (.luarc.json) attaches to them
vim.filetype.add({
  extension = { script = "lua" },
})
