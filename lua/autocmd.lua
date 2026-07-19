local M = {}

-- Sets colors to line numbers Above, Current and Below  in this order
function M.VisualTweaks()
    vim.api.nvim_set_hl(0, 'LineNrAbove', { fg = '#a6adc8', bold = false })
    vim.api.nvim_set_hl(0, 'LineNr', { fg = '#cdd6f4', bold = true })
    vim.api.nvim_set_hl(0, 'LineNrBelow', { fg = '#a6adc8', bold = false })
end

vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, {
    callback = function()
        M.VisualTweaks()
    end,
})

local grp = vim.api.nvim_create_augroup("remember_folds", { clear = true })

local function is_text_buffer(buf)
    return vim.api.nvim_buf_get_option(buf, "buftype") == ""
        and vim.api.nvim_buf_get_option(buf, "filetype") ~= ""
end

vim.api.nvim_create_autocmd("BufWinLeave", {
    group = grp,
    callback = function(args)
        if is_text_buffer(args.buf) then
            vim.cmd("mkview")
        end
    end,
})

vim.api.nvim_create_autocmd("BufWinEnter", {
    group = grp,
    callback = function(args)
        if is_text_buffer(args.buf) then
            vim.cmd("silent! loadview")
        end
    end,
})

vim.api.nvim_create_autocmd("TermOpen", {
    callback = function()
        vim.opt_local.number = false
        vim.opt_local.relativenumber = false
        vim.opt_local.signcolumn = "no"
        vim.opt_local.statusline = " "
        vim.opt.showmode = false
        vim.opt.cmdheight = 0
        vim.cmd("startinsert")
    end,
})

vim.api.nvim_create_autocmd("TermClose", {
    callback = function()
        vim.opt.showmode = true
        vim.opt.cmdheight = 1
    end,
})

-- ── Quickfix preview ─────────────────────────────────────────────────────────
local _qf_preview_win = nil

function M.qf_preview()
    local item = vim.fn.getqflist()[vim.fn.line(".")]
    if not item or item.bufnr == 0 then return end

    -- close stale preview
    if _qf_preview_win and vim.api.nvim_win_is_valid(_qf_preview_win) then
        vim.api.nvim_win_close(_qf_preview_win, true)
    end

    local qf_win = vim.api.nvim_get_current_win()
    vim.cmd("noautocmd vertical rightbelow 80vsplit")
    local preview_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(preview_win, item.bufnr)
    vim.bo[item.bufnr].buflisted = false

    if item.lnum and item.lnum > 0 then
        vim.api.nvim_win_set_cursor(preview_win, { item.lnum, math.max(0, (item.col or 1) - 1) })
    end

    _qf_preview_win = preview_win
    vim.api.nvim_set_current_win(qf_win)

    local qf_buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_create_autocmd({ "CursorMoved", "BufLeave" }, {
        buffer = qf_buf,
        once = true,
        callback = function()
            if _qf_preview_win and vim.api.nvim_win_is_valid(_qf_preview_win) then
                vim.api.nvim_win_close(_qf_preview_win, true)
                _qf_preview_win = nil
            end
        end,
    })
end

vim.api.nvim_create_autocmd("FileType", {
    pattern = "qf",
    callback = function()
        vim.keymap.set("n", "<C-p>", M.qf_preview, { buffer = true, desc = "QF: preview file under cursor" })
    end,
})

return M
