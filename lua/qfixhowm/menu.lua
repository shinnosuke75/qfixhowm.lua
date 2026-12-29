-- lua/qfixhowm/menu.lua
-- Interactive howm Menu dashboard buffer (today's schedule, top TODOs, recent memos, and shortcuts)

local entry = require("qfixhowm.entry")
local schedule = require("qfixhowm.schedule")
local ui = require("qfixhowm.ui")

local M = {}

function M.open()
  local howm = require("qfixhowm")
  local schedules = schedule.get_schedule_items()
  local todos = schedule.get_todo_items()
  local recent = entry.scan_entries()

  local lines = {}
  local line_targets = {}

  local function push(text, target)
    table.insert(lines, text)
    if target then
      line_targets[#lines] = target
    end
  end

  push(("= QFixHowm Menu  [%s]"):format(os.date("%Y-%m-%d (%a) %H:%M")))
  push("")
  push("  [c] 新規メモ   [d] 今日の日記   [y] 予定一覧   [t] TODO一覧")
  push("  [l] メモ一覧   [m] MRU履歴      [g] Grep検索   [r] ランダム   [k] カレンダー   [q] 閉じる")
  push("")
  push("== 予定 (Schedule)")
  if #schedules == 0 then
    push("  (直近の予定はありません)")
  else
    for i = 1, math.min(6, #schedules) do
      local it = schedules[i]
      push(("  %s  %s"):format(it.meta or "", it.text), it)
    end
  end

  push("")
  push("== TODO (優先度順)")
  if #todos == 0 then
    push("  (未完了のTODOはありません)")
  else
    for i = 1, math.min(8, #todos) do
      local it = todos[i]
      push(("  %s  %s"):format(it.meta or "", it.text), it)
    end
  end

  push("")
  push("== 最近のメモ (Recent)")
  if #recent == 0 then
    push("  (メモがまだありません — 'c' で作成)")
  else
    for i = 1, math.min(8, #recent) do
      local it = recent[i]
      push(("  %s  %s"):format(it.meta or "", it.text), it)
    end
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "howm_memo"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  vim.api.nvim_set_current_buf(buf)

  local map = function(lhs, fn, desc)
    vim.keymap.set("n", lhs, fn, { buffer = buf, silent = true, nowait = true, desc = desc })
  end

  map("<CR>", function()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    if line_targets[row] then
      ui.jump_to(line_targets[row], "edit")
    end
  end, "Jump to menu item")

  map("c", function() howm.new_memo() end, "New memo")
  map("d", function() howm.open_diary() end, "Open today's diary")
  map("y", function() howm.schedule() end, "Schedule list")
  map("t", function() howm.todo() end, "TODO list")
  map("l", function() howm.list_entries() end, "List all entries")
  map("m", function() howm.list_mru() end, "MRU list")
  map("g", function() howm.grep() end, "Grep memos")
  map("r", function() howm.random_walk() end, "Random walk")
  map("k", function() howm.calendar() end, "Calendar")
  map("q", function() vim.cmd("bdelete!") end, "Close menu")
end

return M
