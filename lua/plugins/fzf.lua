return {
    {
        "ibhagwan/fzf-lua",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        cmd = "FzfLua",
        keys = { "<leader>f" },
        config = function()
            require("fzf-lua").setup({
                winopts = { preview = { default = "bat" } },
            })
            vim.keymap.set("n", "<leader>f", function()
                require("fzf-lua").files({ fd_opts = "--no-hidden --exclude '*.o'" })
            end, { desc = "Search: files" })
        end,
    },
}
