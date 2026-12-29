-- syntax/howm_memo.lua
-- Pure-Lua highlight groups and syntax matching for howm_memo buffers

if vim.b.current_syntax then
  return
end

local hl_links = {
  QFixHowmTitle = { link = "Title", default = true },
  QFixHowmSection = { link = "Statement", default = true },
  QFixHowmDate = { link = "Constant", default = true },
  QFixHowmSchedule = { fg = "#38BDF8", bold = true, default = true },
  QFixHowmDeadline = { fg = "#F87171", bold = true, default = true },
  QFixHowmTodo = { fg = "#FBBF24", bold = true, default = true },
  QFixHowmReminder = { fg = "#94A3B8", default = true },
  QFixHowmDefer = { fg = "#A78BFA", default = true },
  QFixHowmFinished = { fg = "#4ADE80", strikethrough = true, default = true },
  QFixHowmActionLock = { fg = "#34D399", bold = true, default = true },
  QFixHowmGotoLink = { fg = "#60A5FA", underline = true, default = true },
  QFixHowmComeFrom = { fg = "#C084FC", bold = true, default = true },
}

for group, spec in pairs(hl_links) do
  vim.api.nvim_set_hl(0, group, spec)
end

-- Register syntax rules via Neovim API
vim.cmd([[
  syntax match QFixHowmTitle       /^=\s\+.*$/
  syntax match QFixHowmSection     /^==\+\s\+.*$/
  syntax match QFixHowmDate        /\[\d\{4}-\d\{2}-\d\{2}\(\s\+\d\{2}:\d\{2}\)\?\]/
  syntax match QFixHowmSchedule    /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]@\d*.*/
  syntax match QFixHowmDeadline    /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]!\d*.*/
  syntax match QFixHowmTodo        /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]+\d*.*/
  syntax match QFixHowmReminder    /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]-\d*.*/
  syntax match QFixHowmDefer       /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]\~\d*.*/
  syntax match QFixHowmFinished    /\[\d\{4}-\d\{2}-\d\{2}[^\]]*\]\..*/
  syntax match QFixHowmActionLock  /\({[_*-]}\|\[\s\|\[[.X-]\]\)/
  syntax match QFixHowmGotoLink    />>>\s\+.*$/
  syntax match QFixHowmComeFrom    /<<<\s\+.*$/
]])

vim.b.current_syntax = "howm_memo"
