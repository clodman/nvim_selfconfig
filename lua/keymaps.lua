-- Leader
vim.g.mapleader = " "

vim.keymap.set("t", "<C-q>", "<C-\\><C-n>", { desc = "exit terminal" })
-- ── Editing QoL ──────────────────────────────────────────────────────────────
vim.keymap.set({ "n", "x" }, "s", '"_s', { desc = "Edit: subst (blackhole)" })
vim.keymap.set({ "n", "x" }, "S", '"_S', { desc = "Edit: S (blackhole)" })
vim.keymap.set({ "n", "x" }, "x", '"_x', { desc = "Edit: x (blackhole)" })
vim.keymap.set({ "n", "x" }, "X", '"_X', { desc = "Edit: X (blackhole)" })
vim.keymap.set("x", "p", "P", { desc = "Edit: keep default reg" })
vim.keymap.set("x", "P", "p", { desc = "Edit: swap paste" })
vim.keymap.set("n", "0", "^", { desc = "Move: smart line start" })
vim.keymap.set("n", "gg", "gg0", { desc = "Move: file top" })
vim.keymap.set("n", "G", "G$", { desc = "Move: file bottom" })
vim.keymap.set("x", ">", ">gv", { desc = "Indent: right" })
vim.keymap.set("x", "<", "<gv", { desc = "Indent: left" })
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR><Esc>", { desc = "Search: clear highlights" })
vim.keymap.set("i", "<C-d>", "<Del>", { noremap = true })     -- forward delete
vim.keymap.set("i", "<C-c>", "<Esc>", { noremap = true })     -- forward delete

-- ── Buffers ──────────────────────────────────────────────────────────────────
vim.keymap.set("n", "<leader>n", ":bn<CR>", { silent = true, desc = "Buffer: next" })
vim.keymap.set("n", "<leader>N", ":bp<CR>", { silent = true, desc = "Buffer: previous" })

-- ── Build ───────────────────────────────────────────────────────────────────
vim.keymap.set("n", "<leader>bm", "<cmd>make<CR>", { desc = "Build: make" })
vim.api.nvim_create_autocmd("FileType", {
    pattern = "c",
    callback = function()
        vim.keymap.set("n", "<leader>bf", function()
            vim.cmd("!gcc -Wall -Wextra -o " .. vim.fn.expand("%:r") .. " " .. vim.fn.expand("%"))
        end, { buffer = true, desc = "Build: gcc current file" })
    end,
})
vim.api.nvim_create_autocmd("FileType", {
    pattern = "cpp",
    callback = function()
        vim.keymap.set("n", "<leader>bf", function()
            vim.cmd("!g++ -Wall -Wextra -o " .. vim.fn.expand("%:r") .. " " .. vim.fn.expand("%"))
        end, { buffer = true, desc = "Build: g++ current file" })
    end,
})
