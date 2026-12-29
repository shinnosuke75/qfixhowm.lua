-- lua/qfixhowm/schedule.lua
-- Authentic howm schedule & reminder priority engine (Lua port of howm_schedule.vim)
--
-- Supported howm reminder markers after [YYYY-MM-DD] or [YYYY-MM-DD HH:MM]:
--   @  Schedule (予定): Appears in schedule view for specified range
--   !  Deadline (締切): Priority surges sharply as deadline approaches / passes
--   +  Todo     (TODO): Slowly floats upward over days (default span: 7d)
--   -  Reminder (覚書): Slowly sinks downward over days (default span: 1d)
--   ~  Defer    (保留): Oscillates periodically up and down (default period: 30d)
--   .  Finished (完了): Excluded from active schedule and TODO lists

local config = require("qfixhowm.config")
local entry = require("qfixhowm.entry")

local M = {}

local cache = {
  timestamp = 0,
  reminders = nil,
}

---@class HowmReminder
---@field filename string
---@field lnum number
---@field col number
---@field date_str string YYYY-MM-DD
---@field time_str? string HH:MM
---@field kind "@"|"!"|"+"|"-"|"~"|"%"|"."
---@field span number Optional modifier number (e.g. !7, +14, ~30)
---@field days_diff number (target_date - today) in whole days
---@field priority number Computed howm priority score (higher = more urgent)
---@field body string Task/event description
---@field raw string Raw matched line

function M.invalidate_cache()
  cache.timestamp = 0
  cache.reminders = nil
end

---Return midnight epoch seconds for a YYYY-MM-DD date string
---@param y number
---@param m number
---@param d number
---@return number
local function day_epoch(y, m, d)
  return os.time({ year = y, month = m, day = d, hour = 0, min = 0, sec = 0 })
end

---Return today's midnight epoch seconds
---@return number
local function today_epoch()
  local now = os.date("*t")
  return day_epoch(now.year, now.month, now.day)
end

---Compute authentic howm priority curve for TODO / Reminder / Deadline / Defer
---@param kind string
---@param days_diff number (target_day - today): negative means date is in the past
---@param span number
---@return number
function M.compute_priority(kind, days_diff, span)
  -- days_since = how many days have elapsed since the item's anchor date
  local days_since = -days_diff

  if kind == "!" then
    -- Deadline: rises dramatically within `span` days before deadline; overdue stays highest
    local window = math.max(span > 0 and span or 7, 1)
    if days_diff <= 0 then
      return 10000 + math.abs(days_diff) * 100
    elseif days_diff <= window then
      return 5000 + math.floor(((window - days_diff) / window) * 4500)
    else
      return 1000 - days_diff
    end
  elseif kind == "+" then
    -- Todo: slowly floats up after start date over `span` days
    local window = math.max(span > 0 and span or 7, 1)
    if days_since < 0 then
      return -1000 + days_since
    end
    return math.min(4000, math.floor((days_since / window) * 3500))
  elseif kind == "-" then
    -- Reminder: starts high on anchor date and gradually sinks away
    local window = math.max(span > 0 and span or 1, 1)
    if days_since < 0 then
      return -2000 + days_since
    end
    return math.max(-500, 3000 - math.floor((days_since / window) * 500))
  elseif kind == "~" then
    -- Defer: sinusoidal float/sink cycle every `span` days
    local period = math.max(span > 0 and span or 30, 2)
    if days_since < 0 then
      return -1500 + days_since
    end
    local phase = (days_since % period) / period
    return math.floor(1500 + math.cos(phase * 2 * math.pi) * 1200)
  elseif kind == "@" then
    -- Schedule: ordered chronologically by proximity to today
    return 8000 - math.abs(days_diff) * 50
  end

  return -9999
end

---Parse a single line for a howm reminder token `[YYYY-MM-DD( HH:MM)?][@!+-~.](\d*)`
---@param line string
---@param today_sec number
---@return table?
function M.parse_line(line, today_sec)
  local y, m, d, time_part, kind, span_str, body =
    line:match("%[(%d%d%d%d)%-(%d%d)%-(%d%d)%s*(%d?%d?:?%d?%d?)%]([@!%+%-~%.])(%d*)%s*(.*)")
  if not y then
    return nil
  end

  local target_sec = day_epoch(tonumber(y), tonumber(m), tonumber(d))
  local days_diff = math.floor((target_sec - today_sec) / 86400 + 0.5)
  local span = tonumber(span_str) or 0
  local priority = M.compute_priority(kind, days_diff, span)

  return {
    date_str = ("%s-%s-%s"):format(y, m, d),
    time_str = time_part ~= "" and time_part or nil,
    kind = kind,
    span = span,
    days_diff = days_diff,
    priority = priority,
    body = vim.trim(body),
    raw = line,
  }
end

---Scan all memos in howm_dir and collect every reminder entry (with TTL cache)
---@param opts? { force_refresh?: boolean }
---@return HowmReminder[]
function M.scan_all(opts)
  local cfg = config.get()
  local now = os.time()
  local force = opts and opts.force_refresh

  if
    not force
    and cache.reminders
    and cfg.reminder_cache_ttl > 0
    and (now - cache.timestamp) < cfg.reminder_cache_ttl
  then
    return cache.reminders
  end

  local today_sec = today_epoch()
  local results = {}

  for _, filepath in ipairs(entry.list_files()) do
    local ok, lines = pcall(vim.fn.readfile, filepath)
    if ok and type(lines) == "table" then
      for lnum, line in ipairs(lines) do
        local parsed = M.parse_line(line, today_sec)
        if parsed then
          parsed.filename = filepath
          parsed.lnum = lnum
          parsed.col = 1
          table.insert(results, parsed)
        end
      end
    end
  end

  cache.timestamp = now
  cache.reminders = results
  return results
end

---Return formatted schedule items (`@` and upcoming `!`) sorted chronologically
---@param opts? { force_refresh?: boolean }
---@return HowmListItem[]
function M.get_schedule_items(opts)
  local cfg = config.get()
  local all = M.scan_all(opts)
  local filtered = {}

  for _, r in ipairs(all) do
    if (r.kind == "@" or r.kind == "!") and r.days_diff >= -cfg.past_schedule_days and r.days_diff <= cfg.schedule_days then
      table.insert(filtered, r)
    end
  end

  table.sort(filtered, function(a, b)
    if a.date_str ~= b.date_str then
      return a.date_str < b.date_str
    end
    return (a.time_str or "") < (b.time_str or "")
  end)

  local items = {}
  for _, r in ipairs(filtered) do
    local rel_label = r.days_diff == 0 and "TODAY"
      or (r.days_diff > 0 and ("+%dd"):format(r.days_diff) or ("%dd"):format(r.days_diff))
    local time_suffix = r.time_str and (" " .. r.time_str) or ""
    table.insert(items, {
      filename = r.filename,
      lnum = r.lnum,
      col = r.col,
      meta = ("[%s%s]%s (%s)"):format(r.date_str, time_suffix, r.kind, rel_label),
      text = r.body,
      mtime = 0,
    })
  end

  return items
end

---Return active TODO / Deadline / Reminder / Defer items sorted by howm priority score
---@param opts? { force_refresh?: boolean }
---@return HowmListItem[]
function M.get_todo_items(opts)
  local all = M.scan_all(opts)
  local filtered = {}

  for _, r in ipairs(all) do
    if r.kind == "!" or r.kind == "+" or r.kind == "-" or r.kind == "~" then
      table.insert(filtered, r)
    end
  end

  table.sort(filtered, function(a, b)
    if a.priority ~= b.priority then
      return a.priority > b.priority
    end
    return a.date_str < b.date_str
  end)

  local items = {}
  for _, r in ipairs(filtered) do
    table.insert(items, {
      filename = r.filename,
      lnum = r.lnum,
      col = r.col,
      meta = ("[%s]%s%s"):format(r.date_str, r.kind, r.span > 0 and tostring(r.span) or ""),
      text = r.body,
      mtime = 0,
    })
  end

  return items
end

---Return a set of YYYY-MM-DD keys that have at least one schedule/deadline or diary file
---@return table<string, number>
function M.get_date_counts()
  local counts = {}
  for _, r in ipairs(M.scan_all()) do
    if r.kind ~= "." then
      counts[r.date_str] = (counts[r.date_str] or 0) + 1
    end
  end
  return counts
end

return M
