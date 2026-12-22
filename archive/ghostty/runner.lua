-- Command runner in a separate Ghostty window: the backend used OUTSIDE
-- tmux (inside tmux, plugins/vimux.lua runs commands in a pane instead).
-- Same keys/commands either way. Driven through Ghostty's AppleScript API
-- (macOS, Ghostty >= 1.3); the window is a normal window, so aerospace
-- tiles it like any other.
--
-- State lives in one dir, shared with the runner's shell via the
-- NVIM_GHOSTTY_RUNNER env var (see the runner block in ~/.zshrc):
--   id      runner terminal id, so a new nvim reuses the window
--   return  nvim's own terminal id, for <space>tt back to nvim
--   server  nvim's RPC socket, for `e file:line` from the runner
local M = {}

if vim.env.TMUX then
    return M
end

-- no tmux-navigator outside tmux: plain window moves
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Window: left" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Window: down" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Window: up" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Window: right" })

local state_dir = vim.fn.stdpath("state") .. "/runner"
vim.fn.mkdir(state_dir, "p")
local last_cmd = nil
local self_id = nil -- nvim's own Ghostty terminal id, cached

-- run an AppleScript; argv items are passed safely (no quoting games)
local function osa(lines, ...)
    local args = { "osascript" }
    for _, l in ipairs(lines) do
        table.insert(args, "-e")
        table.insert(args, l)
    end
    vim.list_extend(args, { ... })
    local res = vim.system(args, { text = true }):wait()
    if res.code ~= 0 then
        return nil, vim.trim(res.stderr or "")
    end
    return vim.trim(res.stdout or "")
end

local function read_state(name)
    local f = io.open(state_dir .. "/" .. name, "r")
    if not f then return nil end
    local s = vim.trim(f:read("*a") or "")
    f:close()
    return s ~= "" and s or nil
end

local function write_state(name, s)
    local f = io.open(state_dir .. "/" .. name, "w")
    if not f then return end
    f:write(s or "")
    f:close()
end

-- point the runner's shell at THIS nvim (last nvim to use it wins)
local function claim()
    if not self_id then
        -- only called from a keypress in nvim, so nvim is frontmost
        self_id = osa({
            'tell application "Ghostty" to return id of focused terminal of selected tab of front window',
        })
    end
    write_state("return", self_id)
    write_state("server", vim.v.servername)
end

-- runner terminal id if its window is still alive
local function runner_id()
    local id = read_state("id")
    if not id then return nil end
    local ok = osa({
        "on run argv",
        'tell application "Ghostty" to return exists terminal id (item 1 of argv)',
        "end run",
    }, id)
    if ok == "true" then return id end
    write_state("id", nil)
    return nil
end

-- dir oil is browsing (local adapter only), else nvim's cwd
local function start_dir()
    local ok, oil = pcall(require, "oil")
    local dir = ok and oil.get_current_dir() or nil
    return dir or vim.fn.getcwd()
end

-- open a new Ghostty window in start_dir(); refocus nvim unless `focus`
local function open_runner(focus)
    local out, err = osa({
        "on run argv",
        'tell application "Ghostty"',
        "  set prev to focused terminal of selected tab of front window",
        "  set cfg to new surface configuration",
        "  set initial working directory of cfg to (item 1 of argv)",
        '  set environment variables of cfg to {"NVIM_GHOSTTY_RUNNER=" & (item 3 of argv)}',
        "  set w to new window with configuration cfg",
        "  set t to focused terminal of selected tab of w",
        '  if (item 2 of argv) is "0" then focus prev',
        '  return (id of t) & " " & (id of prev)',
        "end tell",
        "end run",
    }, start_dir(), focus and "1" or "0", state_dir)
    if not out then
        vim.notify("Ghostty runner: " .. (err or "failed"), vim.log.levels.ERROR)
        return nil
    end
    local id, prev = out:match("(%S+) (%S+)")
    write_state("id", id)
    self_id = self_id or prev
    -- give the shell a moment to draw its prompt before input arrives
    vim.wait(400)
    return id
end

-- paste text into the runner (bracketed, like a real paste) + enter
function M.send(text)
    local id = runner_id() or open_runner(false)
    if not id then return end
    claim()
    local _, err = osa({
        "on run argv",
        'tell application "Ghostty"',
        "  set t to terminal id (item 1 of argv)",
        "  input text (item 2 of argv) to t",
        '  send key "enter" to t',
        "end tell",
        "end run",
    }, id, text)
    if err then
        vim.notify("Ghostty runner: " .. err, vim.log.levels.ERROR)
    end
end

function M.run(cmd)
    last_cmd = cmd
    M.send(cmd)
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
    M.send(table.concat(lines, "\n"))
end

-- open runner, or bring the existing one to the front
function M.focus()
    local id = runner_id()
    if not id then
        open_runner(true)
        claim()
        return
    end
    claim()
    osa({
        "on run argv",
        'tell application "Ghostty" to focus terminal id (item 1 of argv)',
        "end run",
    }, id)
end

-- called by the runner's `e` over RPC: open path[:line[:col]] here,
-- then raise nvim's window. Scheduled so the RPC call returns at once.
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
        local id = self_id or read_state("return")
        if id then
            osa({
                "on run argv",
                'tell application "Ghostty" to focus terminal id (item 1 of argv)',
                "end run",
            }, id)
        end
    end)
    return ""
end

function M.close()
    local id = runner_id()
    if not id then return end
    osa({
        "on run argv",
        'tell application "Ghostty" to close terminal id (item 1 of argv)',
        "end run",
    }, id)
    write_state("id", nil)
end

function M.prompt()
    vim.ui.input({ prompt = "Command? ", completion = "shellcmd" }, function(cmd)
        if cmd and cmd ~= "" then M.run(cmd) end
    end)
end

function M.run_last()
    if not last_cmd then
        vim.notify("No previous runner command", vim.log.levels.WARN)
        return
    end
    M.run(last_cmd)
end

-- output of the last command: text between the last two prompts (❯)
function M.capture()
    local id = runner_id()
    if not id then
        vim.notify("No Ghostty runner window", vim.log.levels.ERROR)
        return
    end
    -- Ghostty writes screen+scrollback to a temp file and copies its path
    -- to the clipboard; save and restore the user's clipboard around it.
    local saved = vim.fn.system("pbpaste")
    vim.fn.system("pbcopy", "")
    osa({
        "on run argv",
        'tell application "Ghostty" to perform action "write_screen_file:copy" on terminal id (item 1 of argv)',
        "end run",
    }, id)
    local path = ""
    vim.wait(1000, function()
        path = vim.trim(vim.fn.system("pbpaste"))
        return path ~= ""
    end, 50)
    vim.fn.system("pbcopy", saved)
    if path == "" or vim.fn.filereadable(path) == 0 then
        vim.notify("Ghostty runner: capture failed", vim.log.levels.ERROR)
        return
    end
    local all = vim.fn.readfile(path)
    local idxs = {}
    for i, l in ipairs(all) do
        if l:sub(1, #"❯") == "❯" then table.insert(idxs, i) end
    end
    local lines = all
    if #idxs >= 2 then
        lines = vim.list_slice(all, idxs[#idxs - 1] + 1, idxs[#idxs] - 2)
    end
    while #lines > 0 and lines[#lines]:match("^%s*$") do
        table.remove(lines)
    end
    vim.cmd("enew")
    vim.cmd("setlocal buftype=nofile")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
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

-- :make in runner window + populate quickfix
vim.api.nvim_create_user_command("RunnerMake", function(opts)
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
end, { nargs = "*", desc = "Run makeprg in Ghostty runner + quickfix" })
vim.cmd("cnoreabbrev <expr> make (getcmdtype() == ':' && getcmdline() ==# 'make') ? 'RunnerMake' : 'make'")

-- run raw shell command in runner window (backs :! redirect)
vim.api.nvim_create_user_command("RunnerBang", function(opts)
    M.run(vim.fn.expandcmd(opts.args))
end, { nargs = "+", desc = "Run shell command in Ghostty runner" })

-- typing :!cmd redirects to runner window (abbrev won't fire on '!')
vim.keymap.set("c", "<CR>", function()
    local line = vim.fn.getcmdline()
    if vim.fn.getcmdtype() == ":" and line:sub(1, 1) == "!" and #line > 1 then
        return "<C-u>RunnerBang " .. line:sub(2) .. "<CR>"
    end
    return "<CR>"
end, { expr = true, desc = "Redirect :! to Ghostty runner" })

vim.keymap.set("n", "<leader>tt", M.focus,     { desc = "Terminal: open/focus runner" })
vim.keymap.set("n", "<leader>ts", M.prompt,    { desc = "Terminal: prompt & run" })
vim.keymap.set("n", "<leader>tr", M.run_last,  { desc = "Terminal: run last" })
vim.keymap.set("n", "<leader>tq", M.close,     { desc = "Terminal: close runner" })
vim.keymap.set("n", "<leader>ty", M.capture,   { desc = "Terminal: capture last output" })
vim.keymap.set({ "n", "x" }, "<leader>te", M.send_code, { desc = "Terminal: send line/selection" })

return M
