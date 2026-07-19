return {
    {
        "mfussenegger/nvim-dap",
        lazy = true,
        dependencies = {
            "jay-babu/mason-nvim-dap.nvim",
            "williamboman/mason.nvim",
            "rcarriga/nvim-dap-ui",
            "nvim-neotest/nvim-nio",
        },
        config = function()
            local dap = require("dap")
            local dapui = require("dapui")

            local last_program = nil

            -- codelldb adapter (installed by mason-nvim-dap)
            dap.adapters.codelldb = {
                type = "server",
                port = "${port}",
                executable = {
                    command = vim.fn.stdpath("data") .. "/mason/bin/codelldb",
                    args = { "--port", "${port}" },
                },
            }

            -- C / C++ configurations
            local c_cpp_config = {
                {
                    name = "Launch executable",
                    type = "codelldb",
                    request = "launch",
                    program = function()
                        local path = vim.fn.input("Path to executable: ", last_program or (vim.fn.getcwd() .. "/"), "file")
                        last_program = path
                        return path
                    end,
                    cwd = function()
                        return vim.fn.getcwd()
                    end,
                    stopOnEntry = false,
                    sourceLanguages = { "c", "cpp" },
                    sourceMap = {
                        ["."] = "${workspaceFolder}",
                    },
                },
                {
                    name = "Attach to process",
                    type = "codelldb",
                    request = "attach",
                    pid = require("dap.utils").pick_process,
                    cwd = "${workspaceFolder}",
                },
            }
            dap.configurations.c = c_cpp_config
            dap.configurations.cpp = c_cpp_config

            -- Python (debugpy, installed by mason-nvim-dap)
            dap.adapters.python = {
                type = "executable",
                command = vim.fn.stdpath("data") .. "/mason/packages/debugpy/venv/bin/python",
                args = { "-m", "debugpy.adapter" },
            }
            dap.configurations.python = {
                {
                    name = "Launch file",
                    type = "python",
                    request = "launch",
                    program = "${file}",
                    cwd = function()
                        return vim.fn.getcwd()
                    end,
                    pythonPath = function()
                        return "python"
                    end,
                },
            }

            -- Signs
            vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError" })
            vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn" })
            vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual" })

            -- DAP UI
            dapui.setup({
                layouts = {
                    {
                        elements = {
                            { id = "scopes", size = 0.6 },
                            { id = "stacks", size = 0.4 },
                        },
                        size = 40,
                        position = "left",
                    },
                    {
                        elements = {
                            { id = "repl",    size = 0.5 },
                            { id = "console", size = 0.5 },
                        },
                        size = 10,
                        position = "bottom",
                    },
                },
            })

            -- Auto open/close UI on debug session
            dap.listeners.after.event_initialized["dapui_config"] = function()
                dapui.open()
            end
            dap.listeners.before.event_terminated["dapui_config"] = function()
                dapui.close()
            end
            dap.listeners.before.event_exited["dapui_config"] = function()
                dapui.close()
            end

            -- ── Keymaps (<leader>d*) ────────────────────────────────────────────────────
            local _last_dap_action = nil
            local function tracked(fn)
                return function()
                    _last_dap_action = fn
                    fn()
                end
            end

            -- Action table: { lhs_suffix, fn, desc, mode }
            local function relaunch_fn()
                if not last_program or last_program == "" then
                    vim.notify("No executable cached — launch first", vim.log.levels.WARN)
                    dap.continue()
                    return
                end
                local function relaunch()
                    dap.run({
                        name = "Launch executable",
                        type = "codelldb",
                        request = "launch",
                        program = last_program,
                        cwd = vim.fn.getcwd(),
                        stopOnEntry = false,
                        sourceLanguages = { "c", "cpp" },
                        sourceMap = { ["."] = "${workspaceFolder}" },
                    })
                end
                if dap.session() then
                    dap.terminate(nil, nil, function() vim.defer_fn(relaunch, 150) end)
                else
                    relaunch()
                end
            end

            local dap_actions = {
                { "c", tracked(function() dap.continue() end),                              "Debug: continue",               "n" },
                { "n", tracked(function() dap.step_over() end),                             "Debug: step over",              "n" },
                { "s", tracked(function() dap.step_into() end),                             "Debug: step into",              "n" },
                { "o", tracked(function() dap.step_out() end),                              "Debug: step out",               "n" },
                { "b", function() dap.toggle_breakpoint() end,                              "Debug: toggle breakpoint",      "n" },
                { "B", function() dap.set_breakpoint(vim.fn.input("Condition: ")) end,      "Debug: conditional breakpoint", "n" },
                { "t", function() dap.terminate() end,                                      "Debug: terminate",              "n" },
                { "u", function() dapui.toggle() end,                                       "Debug: toggle UI",              "n" },
                { "e", function() dapui.eval() end,                                         "Debug: eval under cursor",      "n" },
                { "e", function() dapui.eval() end,                                         "Debug: eval selection",         "v" },
                { "K", tracked(function() dap.up() end),                                    "Debug: frame up",               "n" },
                { "J", tracked(function() dap.down() end),                                  "Debug: frame down",             "n" },
                { "R", function() dap.restart() end,                                        "Debug: restart",                "n" },
                { "r", relaunch_fn,                                                         "Debug: relaunch binary",        "n" },
                { "d", function()
                    if _last_dap_action then _last_dap_action() else vim.notify("No debug action to repeat", vim.log.levels.WARN) end
                end, "Debug: repeat last action", "n" },
            }

            -- Always register <leader>d* keymaps
            for _, a in ipairs(dap_actions) do
                vim.keymap.set(a[4], "<leader>d" .. a[1], a[2], { desc = a[3] })
            end

            -- ── Session short keys (bare letters, live only while debugging) ────────────
            -- Auto-enabled at session start, auto-removed at stop. Keep to a safe set
            -- that doesn't clobber destructive normal-mode ops (d/u/r).
            local short_keys = {
                { "c", tracked(function() dap.continue() end),  "Debug: continue"        },
                { "n", tracked(function() dap.step_over() end), "Debug: step over"       },
                { "s", tracked(function() dap.step_into() end), "Debug: step into"       },
                { "o", tracked(function() dap.step_out() end),  "Debug: step out"        },
                { "b", function() dap.toggle_breakpoint() end,  "Debug: toggle breakpoint" },
                { "t", function() dap.terminate() end,          "Debug: terminate"       },
            }

            local function show_short_help()
                local lines = { " DAP short keys ", "" }
                local width = 0
                for _, k in ipairs(short_keys) do
                    local desc = k[3]:gsub("^Debug: ", "")
                    local line = string.format("  %s   %s", k[1], desc)
                    lines[#lines + 1] = line
                    width = math.max(width, #line)
                end
                lines[#lines + 1] = ""
                width = math.max(width, 20)

                local buf = vim.api.nvim_create_buf(false, true)
                vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
                vim.bo[buf].modifiable = false
                vim.bo[buf].bufhidden = "wipe"

                local win = vim.api.nvim_open_win(buf, false, {
                    relative = "editor",
                    anchor = "SE",
                    row = vim.o.lines - 2,
                    col = vim.o.columns - 2,
                    width = width + 2,
                    height = #lines,
                    style = "minimal",
                    border = "rounded",
                    focusable = false,
                    noautocmd = true,
                })
                vim.wo[win].winhl = "Normal:NormalFloat,FloatBorder:FloatBorder"
                vim.defer_fn(function()
                    if vim.api.nvim_win_is_valid(win) then
                        vim.api.nvim_win_close(win, true)
                    end
                end, 3000)
            end
            short_keys[#short_keys + 1] = { "?", show_short_help, "Debug: show short keys" }

            local function set_short_keys()
                for _, k in ipairs(short_keys) do
                    vim.keymap.set("n", k[1], k[2], { desc = k[3], nowait = true })
                end
            end

            local function del_short_keys()
                for _, k in ipairs(short_keys) do
                    pcall(vim.keymap.del, "n", k[1])
                end
            end

            -- ── Lock source buffers while debugging ─────────────────────────────────────
            -- Set real file buffers 'nomodifiable' during a session (incl. files stepped
            -- into) and restore only the ones we changed when it ends.
            local _locked = {}
            local _lock_augroup = nil

            local function lock_buf(buf)
                if not vim.api.nvim_buf_is_valid(buf) then return end
                if _locked[buf] then return end
                if vim.bo[buf].buftype ~= "" then return end
                if not vim.bo[buf].modifiable then return end
                vim.bo[buf].modifiable = false
                _locked[buf] = true
            end

            local function lock_sources()
                _lock_augroup = vim.api.nvim_create_augroup("dap_lock_sources", { clear = true })
                vim.api.nvim_create_autocmd({ "BufEnter", "BufReadPost" }, {
                    group = _lock_augroup,
                    callback = function(a) lock_buf(a.buf) end,
                })
                for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                    lock_buf(buf)
                end
            end

            local function unlock_sources()
                if _lock_augroup then
                    pcall(vim.api.nvim_del_augroup_by_id, _lock_augroup)
                    _lock_augroup = nil
                end
                for buf in pairs(_locked) do
                    if vim.api.nvim_buf_is_valid(buf) then
                        vim.bo[buf].modifiable = true
                    end
                end
                _locked = {}
            end

            dap.listeners.after.event_initialized["dap_short_keys"] = function()
                set_short_keys()
                lock_sources()
            end
            dap.listeners.before.event_terminated["dap_short_keys"] = function()
                del_short_keys()
                unlock_sources()
            end
            dap.listeners.before.event_exited["dap_short_keys"] = function()
                del_short_keys()
                unlock_sources()
            end
        end,
    },
    {
        "jay-babu/mason-nvim-dap.nvim",
        dependencies = { "williamboman/mason.nvim" },
        opts = {
            ensure_installed = { "codelldb", "python" },
            automatic_installation = true,
        },
    },
    {
        "rcarriga/nvim-dap-ui",
        dependencies = { "nvim-neotest/nvim-nio" },
    },
}
