return {
    {
        "preservim/vimux",
        keys = {
            { "<leader>tt", "<cmd>VimuxTogglePane<CR>",     desc = "Terminal: toggle pane" },
            { "<leader>ts", "<cmd>VimuxPromptCommand<CR>",  desc = "Terminal: prompt & run" },
            { "<leader>tr", "<cmd>VimuxRunLastCommand<CR>", desc = "Terminal: run last" },
            { "<leader>tq", "<cmd>VimuxCloseRunner<CR>",    desc = "Terminal: close pane" },
            { "<leader>ti", "<cmd>VimuxInspectRunner<CR>",  desc = "Terminal: inspect pane" },
        },
    },
    {
        "christoomey/vim-tmux-navigator",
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
