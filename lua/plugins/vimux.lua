-- tmux plugins, only inside tmux. The runner glue around vimux (project
-- tagging, make/quickfix, capture, shell helpers) is in lua/runner.lua.
local in_tmux = vim.env.TMUX ~= nil

return {
    {
        "preservim/vimux",
        cond = in_tmux,
        lazy = false, -- lua/runner.lua calls its functions directly
        init = function()
            -- never adopt a random neighbour pane: runners are found by their
            -- project tag (lua/runner.lua), so projects don't share one
            vim.g.VimuxUseNearest = 0
            -- clear the whole shell line, not just left of the cursor
            vim.g.VimuxResetSequence = "C-e C-u"
        end,
    },
    {
        -- C-h/j/k/l across nvim splits and tmux panes (is_vim binds in
        -- tmux.conf). Outside tmux they are plain window moves (keymaps.lua).
        "christoomey/vim-tmux-navigator",
        cond = in_tmux,
        cmd = {
            "TmuxNavigateLeft", "TmuxNavigateDown",
            "TmuxNavigateUp", "TmuxNavigateRight",
        },
        keys = {
            { "<C-h>", "<cmd>TmuxNavigateLeft<CR>",  desc = "Window: left" },
            { "<C-j>", "<cmd>TmuxNavigateDown<CR>",  desc = "Window: down" },
            { "<C-k>", "<cmd>TmuxNavigateUp<CR>",    desc = "Window: up" },
            { "<C-l>", "<cmd>TmuxNavigateRight<CR>", desc = "Window: right" },
        },
    },
}
