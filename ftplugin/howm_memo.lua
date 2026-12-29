-- ftplugin/howm_memo.lua
-- Buffer-local configuration, Lua folding, and Action Lock mapping for howm_memo buffers

if vim.b.did_ftplugin then
  return
end
vim.b.did_ftplugin = 1

local bufnr = vim.api.nvim_get_current_buf()

vim.bo[bufnr].commentstring = "# %s"
vim.wo.foldmethod = "expr"
vim.wo.foldexpr = "v:lua.QFixHowmFoldExpr(v:lnum)"
vim.wo.foldlevel = 99

---Global Lua foldexpr for `= ` / `== ` howm section headings
---@param lnum number
---@return string
function _G.QFixHowmFoldExpr(lnum)
  local line = vim.fn.getline(lnum)
  local eqs = line:match("^(=+)%s")
  if eqs then
    return ">" .. tostring(#eqs)
  end
  return "="
end

-- Context-aware Action Lock on <CR> in normal mode
vim.keymap.set("n", "<CR>", function()
  local handled = require("qfixhowm.action_lock").trigger()
  if not handled then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "n", false)
  end
end, { buffer = bufnr, silent = true, desc = "QFixHowm: Action Lock / Follow Link" })

vim.b.undo_ftplugin = "setlocal commentstring< foldmethod< foldexpr< foldlevel< | silent! nunmap <buffer> <CR>"
