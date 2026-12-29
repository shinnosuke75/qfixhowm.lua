-- lua/qfixhowm/init.lua
-- Public API surface for qfixhowm.nvim

local config = require("qfixhowm.config")
local entry = require("qfixhowm.entry")
local schedule = require("qfixhowm.schedule")
local search = require("qfixhowm.search")
local action_lock = require("qfixhowm.action_lock")
local ui = require("qfixhowm.ui")
local menu = require("qfixhowm.menu")
local calendar = require("qfixhowm.calendar")
local keymaps = require("qfixhowm.keymaps")

local M = {}
local augroup = vim.api.nvim_create_augroup("QFixHowmNvim", { clear = true })

---@param opts? table
function M.setup(opts)
  local cfg = config.setup(opts)

  vim.api.nvim_clear_autocmds({ group = augroup })

  -- Track opened/saved howm memos in MRU history and invalidate schedule cache on write
  vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
    group = augroup,
    callback = function(ev)
      local path = vim.fs.normalize(vim.api.nvim_buf_get_name(ev.buf))
      if path ~= "" and vim.startswith(path, cfg.howm_dir) then
        entry.record_mru(path)
        if ev.event == "BufWritePost" then
          schedule.invalidate_cache()
        end
      end
    end,
  })

  if cfg.default_keymaps then
    keymaps.setup(cfg)
  end
end

---@param title? string
function M.new_memo(title)
  entry.create_memo(title)
end

---@param date_str? string Optional YYYY-MM-DD date string (defaults to today)
function M.open_diary(date_str)
  entry.open_diary(date_str)
end

function M.list_entries()
  local items = entry.scan_entries()
  ui.open_list({
    title = "QFixHowm: メモ一覧",
    items = items,
  })
end

function M.list_mru()
  local items = entry.get_mru_items()
  ui.open_list({
    title = "QFixHowm: MRU (最近開いたメモ)",
    items = items,
  })
end

function M.random_walk()
  local items = entry.scan_entries()
  math.randomseed(os.time())
  for i = #items, 2, -1 do
    local j = math.random(i)
    items[i], items[j] = items[j], items[i]
  end
  ui.open_list({
    title = "QFixHowm: ランダムウォーク",
    items = items,
  })
end

---@param query? string
function M.grep(query)
  local run = function(q)
    if not q or q == "" then
      return
    end
    search.grep(q, function(items)
      ui.open_list({
        title = ("QFixHowm Grep: %s"):format(q),
        items = items,
      })
    end)
  end

  if query and query ~= "" then
    run(query)
  else
    vim.ui.input({ prompt = "Howm Grep: " }, run)
  end
end

---@param query? string
function M.search_title(query)
  local run = function(q)
    if not q or q == "" then
      return
    end
    local items = search.search_titles(q)
    ui.open_list({
      title = ("QFixHowm Title Search: %s"):format(q),
      items = items,
    })
  end

  if query and query ~= "" then
    run(query)
  else
    vim.ui.input({ prompt = "Howm タイトル検索: " }, run)
  end
end

---@param opts? { force_refresh?: boolean }
function M.schedule(opts)
  local items = schedule.get_schedule_items(opts)
  ui.open_list({
    title = "QFixHowm: 予定一覧 (Schedule)",
    items = items,
  })
end

---@param opts? { force_refresh?: boolean }
function M.todo(opts)
  local items = schedule.get_todo_items(opts)
  ui.open_list({
    title = "QFixHowm: TODO一覧 (Priority Sorted)",
    items = items,
  })
end

function M.menu()
  menu.open()
end

function M.calendar()
  calendar.open()
end

function M.action_lock()
  action_lock.trigger()
end

function M.insert_date()
  local cfg = config.get()
  local stamp = os.date(cfg.action_lock.date_format)
  vim.api.nvim_put({ stamp }, "c", true, true)
end

function M.insert_time()
  local cfg = config.get()
  local stamp = os.date(cfg.action_lock.datetime_format)
  vim.api.nvim_put({ stamp }, "c", true, true)
end

return M
