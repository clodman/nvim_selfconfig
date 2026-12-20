vim.loader.enable()
vim.g.mapleader = " "
require("options")
require("lazy-setup")
require("keymaps")
require("runner")
require("autocmd")
pcall(require, "private") -- gitignored local extras
