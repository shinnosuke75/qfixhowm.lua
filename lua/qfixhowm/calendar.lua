-- lua/qfixhowm/calendar.lua
-- Pure-Lua floating monthly calendar with schedule markers and <CR> diary open

local config = require("qfixhowm.config")
local entry = require("qfixhowm.entry")
local schedule = require("qfixhowm.schedule")

local M = {}

local function days_in_month(year, month)
  return os.date("*t", os.time({ year = year, month = month + 1, day = 0 })).day
end

---@param year? number
---@param month? number
function M.open(year, month)
  local now = os.date("*t")
  local cur_year = year or now.year
  local cur_month = month or now.month
  local today_str = os.date("%Y-%m-%d")
  local date_counts = schedule.get_date_counts()

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local cell_map = {} -- [row] -> { { col_start, col_end, date_str }, ... }

  local function render()
    cell_map = {}
    local lines = {}
    local first_wday = os.date("*t", os.time({ year = cur_year, month = cur_month, day = 1 })).wday
    local total_days = days_in_month(cur_year, cur_month)

    table.insert(lines, ("       %04d年 %02d月"):format(cur_year, cur_month))
    table.insert(lines, " Su  Mo  Tu  We  Th  Fr  Sa")
    table.insert(lines, " --------------------------")

    local row_cells = {}
    local row_parts = {}
    for _ = 1, first_wday - 1 do
      table.insert(row_parts, "    ")
    end

    for day = 1, total_days do
      local dstr = ("%04d-%02d-%02d"):format(cur_year, cur_month, day)
      local mark = " "
      if dstr == today_str then
        mark = "*"
      elseif date_counts[dstr] then
        mark = "+"
      end
      local cell = ("%s%2d "):format(mark, day)
      local col_start = #table.concat(row_parts)
      table.insert(row_parts, cell)
      table.insert(row_cells, { col_start = col_start, col_end = col_start + #cell, date_str = dstr })

      if #row_parts == 7 or day == total_days then
        table.insert(lines, table.concat(row_parts))
        cell_map[#lines] = row_cells
        row_parts = {}
        row_cells = {}
      end
    end

    table.insert(lines, "")
    table.insert(lines, " [<CR>]日記  [h/l]前月/翌月  [q]閉じる")

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
  end

  render()

  local cfg = config.get()
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = 32,
    height = 12,
    row = math.floor((vim.o.lines - 12) / 2),
    col = math.floor((vim.o.columns - 32) / 2),
    style = "minimal",
    border = cfg.ui.border,
    title = " QFixHowm Calendar ",
    title_pos = "center",
  })

  local map = function(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, silent = true, nowait = true })
  end

  map("q", function()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end)
  map("<Esc>", function()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end)

  map("h", function()
    cur_month = cur_month - 1
    if cur_month < 1 then
      cur_month = 12
      cur_year = cur_year - 1
    end
    render()
  end)

  map("l", function()
    cur_month = cur_month + 1
    if cur_month > 12 then
      cur_month = 1
      cur_year = cur_year + 1
    end
    render()
  end)

  map("<CR>", function()
    local pos = vim.api.nvim_win_get_cursor(win)
    local row_entries = cell_map[pos[1]]
    if not row_entries then
      return
    end
    local col = pos[2]
    for _, cell in ipairs(row_entries) do
      if col >= cell.col_start and col < cell.col_end then
        vim.api.nvim_win_close(win, true)
        entry.open_diary(cell.date_str)
        return
      end
    end
  end)
end

return M
