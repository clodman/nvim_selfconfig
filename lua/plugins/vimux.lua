return {
    {
        "preservim/vimux",
        init = function()
            vim.g.VimuxUseNearest = 1
            -- find tagged runner pane anywhere in session
            local found = vim.fn.system("tmux list-panes -a -F '#{pane_id} #{@vimux-runner}' 2>/dev/null | grep ' 1$' | cut -d' ' -f1"):gsub("%s+", "")
            if found ~= "" then
                vim.g.VimuxRunnerIndex = found
            end
        end,
        keys = {
            { "<leader>tt", function()
                if not vim.g.VimuxRunnerIndex then
                    vim.cmd("VimuxOpenRunner")
                    local runner = vim.g.VimuxRunnerIndex
                    if runner then
                        vim.fn.system("tmux set-option -p -t " .. runner .. " @vimux-runner 1")
                    end
                else
                    vim.cmd("VimuxTogglePane")
                end
            end, desc = "Terminal: toggle/open pane" },
            { "<leader>ts", "<cmd>VimuxPromptCommand<CR>",  desc = "Terminal: prompt & run" },
            { "<leader>tr", "<cmd>VimuxRunLastCommand<CR>", desc = "Terminal: run last" },
            { "<leader>tq", "<cmd>VimuxCloseRunner<CR>",    desc = "Terminal: close pane" },
            { "<leader>ty", function()
                local runner = vim.g.VimuxRunnerIndex
                if not runner then
                    vim.notify("No vimux runner pane", vim.log.levels.ERROR)
                    return
                end
                local output = vim.fn.system(
                    "tmux capture-pane -t " .. runner .. " -p | python3 -c \""
                    .. "import sys; lines=sys.stdin.readlines(); "
                    .. "idxs=[i for i,l in enumerate(lines) if l.startswith('\\u276f')]; "
                    .. "print(''.join(lines[idxs[-2]+1:idxs[-1]-1]),end='') if len(idxs)>=2 else print(''.join(lines),end='')"
                    .. "\""
                )
                vim.cmd("enew")
                vim.cmd("setlocal buftype=nofile")
                local lines = vim.split(output, "\n")
                while #lines > 0 and lines[#lines]:match("^%s*$") do
                    table.remove(lines)
                end
                vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
            end, desc = "Terminal: capture last output" },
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
