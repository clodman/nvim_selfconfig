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

return M
