return {
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPre", "BufNewFile" },
        opts = { numhl = false, signcolumn = true },
        config = function(_, opts)
            local gs = require("gitsigns")
            gs.setup(opts)
            vim.keymap.set("n", "<leader>gc", function()
                gs.setqflist("all"); vim.cmd("copen")
            end, { desc = "Git: hunks → qflist" })
            vim.keymap.set("n", "<leader>gp", gs.preview_hunk,  { desc = "Git: preview hunk (float)" })
            vim.keymap.set("n", "<leader>gs", gs.stage_hunk,    { desc = "Git: stage hunk" })
            vim.keymap.set("n", "<leader>gr", gs.reset_hunk,    { desc = "Git: reset hunk" })
            vim.keymap.set("n", "<leader>gb", gs.toggle_current_line_blame, { desc = "Git: toggle blame" })
        end,
    },
}
