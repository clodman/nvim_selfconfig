-- open runner pane (visible) and tag it so it's re-findable across sessions
local function open_runner()
    vim.cmd("VimuxOpenRunner")
    local runner = vim.g.VimuxRunnerIndex
    if runner then
        vim.fn.system("tmux set-option -p -t " .. runner .. " @vimux-runner 1")
    end
end

return {
    {
        "preservim/vimux",
        init = function()
            vim.g.VimuxUseNearest = 1
            -- Find tagged runner pane anywhere in session, with its window.
            -- The tag survives break-pane (tt -> own window), so a broken-out
            -- runner is still findable; we just have to restore vimux's state
            -- in the SHAPE vimux expects, or hasRunner() (which greps only the
            -- CURRENT window's list-panes) fails and vimux spawns a new pane.
            local tagged = vim.fn.system(
                "tmux list-panes -a -F '#{pane_id} #{window_id} #{@vimux-runner}' 2>/dev/null"
                .. " | awk '$3==1{print $1, $2; exit}'"):gsub("%s+$", "")
            if tagged ~= "" then
                local pane_id, win_id = tagged:match("(%S+)%s+(%S+)")
                -- vim's own tmux window; runner in same window => split pane,
                -- runner in a different window => it was broken out via tt.
                local vim_pane = vim.env.TMUX_PANE or ""
                local vim_win = vim.fn.system(
                    "tmux display-message -p" .. (vim_pane ~= "" and " -t " .. vim_pane or "")
                    .. " '#{window_id}'"):gsub("%s+", "")
                if win_id == vim_win then
                    -- split pane: vimux keys off pane_id, type 'pane'
                    vim.g.VimuxRunnerIndex = pane_id
                    vim.g.VimuxRunnerType = "pane"
                    vim.g.vimux_want_hidden = false
                else
                    -- broken-out window: vimux keys off window_id, type 'window'
                    vim.g.VimuxRunnerIndex = win_id
                    vim.g.VimuxRunnerType = "window"
                    vim.g.vimux_want_hidden = true
                end
            end
            -- VimuxRunCommand lives in plugin/vimux.vim, only sourced once lazy
            -- loads the plugin (keys-lazy). Force-load before calling it.
            -- Scripts never change pane visibility. If a runner already exists,
            -- VimuxRunCommand sends to it as-is (hidden window OR visible pane).
            -- If none exists, create one matching the last <leader>tt toggle.
            local function vimux_run(cmd)
                if vim.fn.exists("*VimuxRunCommand") == 0 then
                    require("lazy").load({ plugins = { "vimux" } })
                end
                if not vim.g.VimuxRunnerIndex then
                    open_runner()
                    if vim.g.vimux_want_hidden then
                        vim.cmd("VimuxTogglePane")
                    end
                end
                vim.fn["VimuxRunCommand"](cmd)
            end
            -- :make in vimux pane (visible) + populate quickfix
            vim.api.nvim_create_user_command("VimuxMake", function(opts)
                local prg = vim.o.makeprg:gsub("%$%*", opts.args)
                prg = vim.fn.expandcmd(prg)
                local out = vim.fn.tempname()
                local done = out .. ".done"
                -- tee -> pane shows output, file captures it; done marks completion
                vimux_run(string.format("%s 2>&1 | tee %s; touch %s", prg, out, done))
                -- poll for completion, then load quickfix
                local timer = vim.uv.new_timer()
                local elapsed = 0
                timer:start(200, 200, vim.schedule_wrap(function()
                    elapsed = elapsed + 200
                    if vim.fn.filereadable(done) == 1 then
                        timer:stop()
                        timer:close()
                        -- parse output through &errorformat (like :make)
                        vim.cmd("cgetfile " .. vim.fn.fnameescape(out))
                        vim.fn.delete(out)
                        vim.fn.delete(done)
                        -- count real matches; only surface qfl if errors exist
                        local errors = 0
                        for _, e in ipairs(vim.fn.getqflist()) do
                            if e.valid == 1 then errors = errors + 1 end
                        end
                        if errors > 0 then
                            vim.cmd("copen")
                            vim.cmd("cfirst")
                        else
                            vim.cmd("cclose")
                            vim.notify("make: no errors", vim.log.levels.INFO)
                        end
                    elseif elapsed >= 300000 then
                        timer:stop()
                        timer:close()
                    end
                end))
            end, { nargs = "*", desc = "Run makeprg in vimux pane + quickfix" })
            vim.cmd("cnoreabbrev <expr> make (getcmdtype() == ':' && getcmdline() ==# 'make') ? 'VimuxMake' : 'make'")
            -- run raw shell command in vimux pane (backs :! redirect)
            vim.api.nvim_create_user_command("VimuxBang", function(opts)
                vimux_run(vim.fn.expandcmd(opts.args))
            end, { nargs = "+", desc = "Run shell command in vimux pane" })
            -- typing :!cmd redirects to vimux pane (abbrev won't fire on '!')
            vim.keymap.set("c", "<CR>", function()
                local line = vim.fn.getcmdline()
                if vim.fn.getcmdtype() == ":" and line:sub(1, 1) == "!" and #line > 1 then
                    return "<C-u>VimuxBang " .. line:sub(2) .. "<CR>"
                end
                return "<CR>"
            end, { expr = true, desc = "Redirect :! to vimux pane" })
        end,
        keys = {
            { "<leader>tt", function()
                -- ONLY place that changes visibility; records desired state so
                -- script-driven runs (VimuxMake/VimuxBang) can honor it.
                if not vim.g.VimuxRunnerIndex then
                    open_runner()
                    vim.g.vimux_want_hidden = false
                else
                    vim.cmd("VimuxTogglePane")
                    vim.g.vimux_want_hidden = (vim.g.VimuxRunnerType == "window")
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
