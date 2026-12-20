local o = vim.opt
o.number = true
o.relativenumber = true
o.termguicolors = true
o.signcolumn = "yes"
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.smartindent = true
o.mouse = "a"
o.undofile = true
o.ignorecase = true
o.smartcase = true
o.updatetime = 300
o.wrap = false
o.expandtab = true
o.termguicolors = true
o.scrolloff = 0
-- o.clipboard = "unnamedplus"
o.encoding = "utf-8"
o.shada:append("!")
-- use ripgrep for :grep — results go to quickfix
if vim.fn.executable("rg") == 1 then
    o.grepprg = "rg --vimgrep --smart-case"
    o.grepformat = "%f:%l:%c:%m"
end

-- Show invisible chars: tabs as "» ", trailing spaces as "·", nbsp as "␣".
-- Leading spaces stay blank so tabs stand out against space-indentation.
o.list = true
o.listchars = { tab = "» ", trail = "·", nbsp = "␣", extends = "›", precedes = "‹" }
