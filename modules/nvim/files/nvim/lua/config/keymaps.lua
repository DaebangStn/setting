-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Ctrl+/ to toggle comments
vim.keymap.set("n", "<C-_>", "gccj", { remap = true, desc = "Toggle comment (line)" })
vim.keymap.set("v", "<C-_>", "gc", { remap = true, desc = "Toggle comment (selection)" })
