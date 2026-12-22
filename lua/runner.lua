-- Runner glue around vimux (plugins/vimux.lua). Only active inside tmux;
-- outside it :make and :! behave as stock nvim. (The old Ghostty-window
-- runner lives in archive/ghostty/.)
--
-- vimux does the pane work: open, send (leaving copy mode, clearing the
-- line first), toggle split <-> own window, close, prompt, run last. This
-- file adds what vimux lacks:
--   * one runner per project: the pane is tagged with the pane option
--     @vimux-runner = project root, so a restarted nvim re-adopts its own
--     pane (split or hidden) and other projects never share it
--   * starts in oil's dir; :make/:! into the runner with quickfix
--   * capture of the last command's output (<leader>ty)
--   * runner shell helpers (see the runner block in ~/.zshrc), which read
--     @nvim-server (RPC socket) and @nvim-pane, rewritten on every send:
--       C-x C-t                     jump back to nvim
--       e [file[:line[:col]]] ...   open in that nvim (no args: cwd in oil)
--       make [args]                 real make, output also -> nvim quickfix
local M = {}

local in_tmux = vim.env.TMUX ~= nil and vim.env.TMUX_PANE ~= nil
local self_pane = vim.env.TMUX_PANE
local project = vim.fs.root(vim.fn.getcwd(), ".git") or vim.fn.getcwd()
local want_hidden = false -- last <leader>tt state: runner in its own window

-- run tmux; argv items are passed as-is (no shell quoting). Returns stdout.
local function tmux(args)
    local res = vim.system(vim.list_extend({ "tmux" }, args), { text = true }):wait()
    if res.code ~= 0 then
        return nil, vim.trim(res.stderr or "")
    end
    return res.stdout or ""
end

-- call a vimux function; vimux throws when a tmux command fails
local function vimux(fn, ...)
    local ok, res = pcall(vim.fn[fn], ...)
    if not ok then
        vim.notify("vimux: " .. tostring(res), vim.log.levels.ERROR)
        return nil
    end
    return res
end

local function has_runner()
    return vimux("VimuxHasRunner") == true
end

-- dir oil is browsing (local adapter only), else nvim's cwd
local function start_dir()
    local ok, oil = pcall(require, "oil")
    local dir = ok and oil.get_current_dir() or nil
    return dir or vim.fn.getcwd()
end

-- re-adopt this project's runner left by an earlier nvim, in the shape
-- vimux expects: a split in nvim's window is a 'pane' keyed by pane id,
-- one broken out by <leader>tt is a 'window' keyed by window id
local function adopt()
    local out = tmux({ "list-panes", "-a", "-F", "#{pane_id} #{window_id} #{@vimux-runner}" })
    local own_win = vim.trim(tmux({ "display-message", "-p", "-t", self_pane, "#{window_id}" }) or "")
    for line in (out or ""):gmatch("[^\n]+") do
        local pane, win, tag = line:match("^(%S+) (%S+) (.*)$")
        if tag == project and pane ~= self_pane then
            if win == own_win then
                vim.g.VimuxRunnerIndex, vim.g.VimuxRunnerType = pane, "pane"
                want_hidden = false
            else
                vim.g.VimuxRunnerIndex, vim.g.VimuxRunnerType = win, "window"
                want_hidden = true
            end
            return
        end
    end
end

-- make sure a runner exists, creating a tagged one (split, then hidden if
-- the runner was last toggled hidden) without leaving nvim
local function ensure()
    if has_runner() then return true end
    vim.g.VimuxRunnerType = "pane"
    vim.g.VimuxOpenExtraArgs = "-c " .. vim.fn.shellescape(start_dir()) .. " -e NVIM_RUNNER=1"
    if vimux("VimuxOpenRunner") == nil or not has_runner() then return false end
    tmux({ "set-option", "-p", "-t", vim.g.VimuxRunnerIndex, "@vimux-runner", project })
    if want_hidden then vimux("VimuxTogglePane") end
    -- give the shell a moment to draw its prompt before input arrives
    vim.wait(300)
    return true
end

-- point the runner shell's helpers at this nvim (last nvim to send wins)
local function claim()
    local t = vim.g.VimuxRunnerIndex
    tmux({
        "set-option", "-p", "-t", t, "@nvim-server", vim.v.servername, ";",
        "set-option", "-p", "-t", t, "@nvim-pane", self_pane,
    })
end

function M.run(cmd)
    if not ensure() then return end
    claim()
    vimux("VimuxRunCommand", cmd)
end

-- current line (normal) or selection (visual) into the runner, e.g. a REPL
function M.send_code()
    local mode = vim.fn.mode()
    local lines
    if mode == "n" then
        lines = { vim.api.nvim_get_current_line() }
    else
        lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = mode })
        vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
    end
    M.run(table.concat(lines, "\n"))
end

-- no runner: open it as a split. Else move it between a split under nvim
-- and its own background window. Focus stays in nvim.
function M.toggle()
    if not has_runner() then
        want_hidden = false
        ensure()
        return
    end
    vimux("VimuxTogglePane")
    want_hidden = vim.g.VimuxRunnerType == "window"
end

function M.prompt()
    if not ensure() then return end
    claim()
    vimux("VimuxPromptCommand") -- input() with shell completion
end

function M.run_last()
    if not ensure() then return end
    claim()
    vimux("VimuxRunLastCommand")
end

function M.close()
    vimux("VimuxCloseRunner")
end

-- last command's output from a screen dump: the lines between the last
-- "❯ cmd" line (p10k transient prompt) and the live prompt at the bottom.
-- Same rule as _last_output_from_dump in ~/.zshrc.
local function last_output(lines)
    local function starts(l) return l:sub(1, #"❯") == "❯" or l:sub(1, #"❮") == "❮" end
    local function has(l) return l:find("❯", 1, true) or l:find("❮", 1, true) end
    local p
    for i = #lines, 1, -1 do
        if has(lines[i]) then p = i break end
    end
    if not p then return nil end
    -- live prompt: "dir" line + "❯ ..." line, or one line when p10k's right
    -- prompt fills the row and the two get joined
    local stop = starts(lines[p]) and p - 2 or p - 1
    local c
    for i = stop, 1, -1 do
        if starts(lines[i]) then c = i break end
    end
    if not c or c >= stop then return nil end
    return vim.list_slice(lines, c + 1, stop)
end

-- output of the runner's last command (full scrollback) into a scratch buffer
function M.capture()
    if not has_runner() then
        vim.notify("No vimux runner", vim.log.levels.ERROR)
        return
    end
    local out = tmux({ "capture-pane", "-p", "-J", "-S", "-", "-t", vim.g.VimuxRunnerIndex })
    if not out then
        vim.notify("runner: capture failed", vim.log.levels.ERROR)
        return
    end
    local all = vim.split(out, "\n")
    for i, l in ipairs(all) do all[i] = l:gsub("%s+$", "") end
    local lines = last_output(all)
    if not lines then
        vim.notify("runner: no output found", vim.log.levels.WARN)
        return
    end
    vim.cmd("enew")
    vim.cmd("setlocal buftype=nofile")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

-- called by the runner's `e` over RPC: open path[:line[:col]] here, then
-- select nvim's pane. Scheduled so the RPC call returns at once.
function M.open_from_shell(arg)
    vim.schedule(function()
        local path, line, col = arg, nil, nil
        if vim.fn.filereadable(arg) == 0 and vim.fn.isdirectory(arg) == 0 then
            local p, l, c = arg:match("^(.-):(%d+):?(%d*):?$")
            if p then path, line, col = p, tonumber(l), tonumber(c) end
        end
        vim.cmd("drop " .. vim.fn.fnameescape(path))
        if line then
            pcall(vim.api.nvim_win_set_cursor, 0, { line, math.max((col or 1) - 1, 0) })
            vim.cmd("normal! zz")
        end
        if in_tmux then
            tmux({ "select-window", "-t", self_pane, ";", "select-pane", "-t", self_pane })
        end
    end)
    return ""
end

-- parse a make log through &errorformat into quickfix (like :make).
-- `dir` is where make ran: relative paths in the log resolve against it,
-- so we parse from there, not from nvim's cwd. Returns the error count.
-- Shared by :RunnerMake and the runner shell's `make` wrapper (over RPC).
function M.load_quickfix(file, dir)
    local cwd = vim.fn.getcwd()
    if dir and dir ~= "" then vim.fn.chdir(dir) end
    vim.cmd("cgetfile " .. vim.fn.fnameescape(file))
    vim.fn.chdir(cwd)
    vim.fn.delete(file)
    -- count real matches; only surface qfl if errors exist
    local errors = 0
    for _, e in ipairs(vim.fn.getqflist()) do
        if e.valid == 1 then errors = errors + 1 end
    end
    -- window changes are deferred: this may run inside an RPC call
    vim.schedule(function()
        if errors > 0 then
            vim.cmd("copen")
            vim.cmd("cfirst")
        else
            vim.cmd("cclose")
            vim.notify("make: no errors", vim.log.levels.INFO)
        end
    end)
    return errors
end

-- :make in the runner + populate quickfix (plain :make outside tmux)
vim.api.nvim_create_user_command("RunnerMake", function(opts)
    if not in_tmux then
        vim.cmd("make " .. opts.args)
        return
    end
    local prg = vim.o.makeprg:gsub("%$%*", opts.args)
    prg = vim.fn.expandcmd(prg)
    local out = vim.fn.tempname()
    local done = out .. ".done"
    -- tee -> runner shows output, file captures it; done marks completion
    -- and records the shell's cwd (may differ from nvim's); written via
    -- mv so the poller never sees a half-written file
    M.run(string.format("%s 2>&1 | tee %s; pwd > %s.tmp; mv %s.tmp %s", prg, out, done, done, done))
    -- poll for completion, then load quickfix
    local timer = vim.uv.new_timer()
    local elapsed = 0
    timer:start(200, 200, vim.schedule_wrap(function()
        elapsed = elapsed + 200
        if vim.fn.filereadable(done) == 1 then
            timer:stop()
            timer:close()
            local dir = vim.trim(table.concat(vim.fn.readfile(done), ""))
            vim.fn.delete(done)
            M.load_quickfix(out, dir)
        elseif elapsed >= 300000 then
            timer:stop()
            timer:close()
        end
    end))
end, { nargs = "*", desc = "Run makeprg in runner + quickfix" })

-- run raw shell command in the runner (plain :! outside tmux)
vim.api.nvim_create_user_command("RunnerBang", function(opts)
    if not in_tmux then
        vim.cmd("!" .. opts.args)
        return
    end
    M.run(vim.fn.expandcmd(opts.args))
end, { nargs = "+", complete = "shellcmd", desc = "Run shell command in runner" })

if not in_tmux then
    return M
end

adopt()

vim.cmd("cnoreabbrev <expr> make (getcmdtype() == ':' && getcmdline() ==# 'make') ? 'RunnerMake' : 'make'")

-- typing :!cmd redirects to the runner (abbrev won't fire on '!')
vim.keymap.set("c", "<CR>", function()
    local line = vim.fn.getcmdline()
    if vim.fn.getcmdtype() == ":" and line:sub(1, 1) == "!" and #line > 1 then
        return "<C-u>RunnerBang " .. line:sub(2) .. "<CR>"
    end
    return "<CR>"
end, { expr = true, desc = "Redirect :! to runner" })

vim.keymap.set("n", "<leader>tt", M.toggle,    { desc = "Terminal: open/toggle runner" })
vim.keymap.set("n", "<leader>ts", M.prompt,    { desc = "Terminal: prompt & run" })
vim.keymap.set("n", "<leader>tr", M.run_last,  { desc = "Terminal: run last" })
vim.keymap.set("n", "<leader>tq", M.close,     { desc = "Terminal: close runner" })
vim.keymap.set("n", "<leader>ty", M.capture,   { desc = "Terminal: capture last output" })
vim.keymap.set({ "n", "x" }, "<leader>te", M.send_code, { desc = "Terminal: send line/selection" })

return M
