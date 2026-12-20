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

-- ── Search ───────────────────────────────────────────────────────────────────
vim.keymap.set("n", "<leader>j", function()
    local q = vim.fn.input("Grep > ")
    if q == "" then return end
    vim.cmd("silent grep! " .. vim.fn.shellescape(q))
    vim.cmd("copen")
end, { desc = "Search: grep (quickfix)" })

-- ── Buffers ──────────────────────────────────────────────────────────────────
vim.keymap.set("n", "<leader>n", ":bn<CR>", { silent = true, desc = "Buffer: next" })
vim.keymap.set("n", "<leader>N", ":bp<CR>", { silent = true, desc = "Buffer: previous" })
vim.keymap.set("n", "<leader>w", ":bd<CR>", { silent = true, desc = "Buffer: delete" })

-- ── Whitespace ──────────────────────────────────────────────────────────────
-- Toggle showing every space as "·" (tabs keep showing as "»")
vim.keymap.set("n", "<leader>uw", function()
    local lc = vim.opt.listchars:get()
    if lc.space then
        vim.opt.listchars:remove("space")
    else
        vim.opt.listchars:append({ space = "·" })
    end
end, { desc = "Whitespace: toggle show spaces" })
vim.keymap.set("n", "<leader>ul", function()
    vim.opt.list = not vim.opt.list:get()
end, { desc = "Whitespace: toggle list chars" })
vim.keymap.set("n", "<leader>us", function()
    local view = vim.fn.winsaveview()
    vim.cmd([[keeppatterns %s/\s\+$//e]])
    vim.fn.winrestview(view)
end, { desc = "Whitespace: strip trailing" })
vim.keymap.set("n", "<leader>ut", function()
    vim.bo.expandtab = not vim.bo.expandtab
    vim.cmd("retab!")
    vim.notify("Indent: " .. (vim.bo.expandtab and "spaces" or "tabs"))
end, { desc = "Whitespace: retab (toggle tabs/spaces)" })

-- ── Shell ───────────────────────────────────────────────────────────────────
vim.api.nvim_create_user_command("B", function(opts)
    local cmd = opts.args
    local out = vim.fn.system(cmd)
    local lines = vim.split(out, "\n", { plain = true })
    -- trim trailing empty line from system()
    if lines[#lines] == "" then table.remove(lines) end
    vim.cmd("enew")
    vim.bo.buftype = "nofile"
    vim.bo.swapfile = false
    vim.api.nvim_buf_set_name(0, "[!: " .. cmd .. "]")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end, { nargs = "+", complete = "shellcmd", desc = "Shell: run cmd into scratch buffer" })

-- ── AI ──────────────────────────────────────────────────────────────────────
-- Filter selection through bin/ai (local Ollama). Type the request, then <CR>.
vim.keymap.set("x", "<leader>a", ":!ai ", { desc = "AI: rewrite selection" })

-- Toggle the model bin/ai uses (passed via $AI_MODEL, inherited by :!).
local ai_models = { "qwen2.5-coder:14b", "qwen2.5-coder:7b" }
vim.env.AI_MODEL = vim.env.AI_MODEL or ai_models[1]
vim.keymap.set({ "n", "x" }, "<leader>A", function()
    vim.env.AI_MODEL = vim.env.AI_MODEL == ai_models[1] and ai_models[2] or ai_models[1]
    vim.notify("AI model: " .. vim.env.AI_MODEL)
end, { desc = "AI: toggle model 14b/7b" })

-- ── Windows ──────────────────────────────────────────────────────────────────
-- Inside tmux, C-h/j/k/l come from vim-tmux-navigator (plugins/vimux.lua)
if not vim.env.TMUX then
    vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Window: left" })
    vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Window: down" })
    vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Window: up" })
    vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Window: right" })
end

-- ── Build ───────────────────────────────────────────────────────────────────
-- All build maps route through the tmux runner (RunnerMake/RunnerBang in
-- lua/runner.lua); outside tmux they fall back to plain :make / :!.
vim.keymap.set("n", "<leader>bm", "<cmd>RunnerMake<CR>", { desc = "Build: make" })
vim.api.nvim_create_autocmd("FileType", {
    pattern = "c",
    callback = function()
        vim.keymap.set("n", "<leader>bf", function()
            vim.cmd("RunnerBang gcc -Wall -Wextra -o " .. vim.fn.expand("%:r") .. " " .. vim.fn.expand("%"))
        end, { buffer = true, desc = "Build: gcc current file" })
    end,
})
vim.api.nvim_create_autocmd("FileType", {
    pattern = "cpp",
    callback = function()
        vim.keymap.set("n", "<leader>bf", function()
            vim.cmd("RunnerBang g++ -Wall -Wextra -o " .. vim.fn.expand("%:r") .. " " .. vim.fn.expand("%"))
        end, { buffer = true, desc = "Build: g++ current file" })
    end,
})
