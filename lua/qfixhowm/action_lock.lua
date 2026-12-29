-- lua/qfixhowm/action_lock.lua
-- Context-aware Action Lock (<CR> inside howm_memo buffers)
--
-- Resolution priority on current cursor line:
--   1. Goto link (`>>> keyword`) / Come-from link (`<<< keyword`) -> follow / search backlinks
--   2. `howm://relative/path` or `https://...` -> open file or external URL via vim.ui.open()
--   3. Timestamp stamp `{_}` -> replace with `[YYYY-MM-DD HH:MM]` (or cycle if configured)
--   4. User-defined switch cycles (`[ ]` -> `[.]` -> `[X]` -> `[-]`, `{_}` -> `{*}` -> `{-}`)
--   5. Reminder type toggle on `[YYYY-MM-DD]+` -> cycles `+` -> `!` -> `-` -> `~` -> `.` -> `+`

local config = require("qfixhowm.config")
local search = require("qfixhowm.search")
local schedule = require("qfixhowm.schedule")
local ui = require("qfixhowm.ui")

local M = {}

local REMINDER_CYCLE = { "+", "!", "-", "~", "." }

---Find next token in a cyclic array
---@param list string[]
---@param current string
---@return string
local function next_in_cycle(list, current)
  for idx, item in ipairs(list) do
    if item == current then
      return list[(idx % #list) + 1]
    end
  end
  return list[1]
end

---Try following `>>> keyword`, `<<< keyword`, `howm://`, or `http(s)://` on the current line
---@param line string
---@return boolean handled
local function try_follow_link(line)
  -- Goto link: >>> keyword
  local goto_kw = line:match(">>>%s*(.+)$")
  if goto_kw and vim.trim(goto_kw) ~= "" then
    local kw = vim.trim(goto_kw)
    search.find_links(kw, function(items)
      if #items == 0 then
        vim.notify(("qfixhowm: '%s' のリンク先が見つかりません"):format(kw), vim.log.levels.INFO)
        return
      end
      if #items == 1 then
        ui.jump_to(items[1])
      else
        ui.open_list({
          title = ("QFixHowm Link >>> %s"):format(kw),
          items = items,
        })
      end
    end)
    return true
  end

  -- Come-from link: <<< keyword (search all references)
  local cf_kw = line:match("<<<%s*(.+)$")
  if cf_kw and vim.trim(cf_kw) ~= "" then
    local kw = vim.trim(cf_kw)
    search.grep(kw, function(items)
      ui.open_list({
        title = ("QFixHowm Backlinks <<< %s"):format(kw),
        items = items,
      })
    end)
    return true
  end

  -- howm:// internal relative file URI
  local howm_rel = line:match("howm://([^%s%)]+)")
  if howm_rel then
    local cfg = config.get()
    local target = vim.fs.normalize(vim.fs.joinpath(cfg.howm_dir, howm_rel))
    vim.cmd.edit(vim.fn.fnameescape(target))
    return true
  end

  -- External HTTP/HTTPS URL via Neovim 0.10+ vim.ui.open()
  local url = line:match("(https?://[^%s%)]+)")
  if url then
    if vim.ui.open then
      vim.ui.open(url)
    else
      vim.notify("URL: " .. url, vim.log.levels.INFO)
    end
    return true
  end

  return false
end

---Try toggling checkbox / custom action-lock cycle tokens on the current line
---@param bufnr number
---@param row number 1-based line number
---@param line string
---@return boolean handled
local function try_cycle_tokens(bufnr, row, line)
  local cfg = config.get()

  -- Classic howm `{_}` timestamp stamp (when `{_}` is alone and user wants immediate timestamp)
  local s_ts, e_ts = line:find("{_}", 1, true)
  if s_ts and not line:find("{*}", 1, true) then
    local stamp = os.date(cfg.action_lock.datetime_format)
    local updated = line:sub(1, s_ts - 1) .. stamp .. line:sub(e_ts + 1)
    vim.api.nvim_buf_set_lines(bufnr, row - 1, row, false, { updated })
    return true
  end

  -- User-configured switch cycles (e.g. [ ] -> [.] -> [X] -> [-])
  for _, cycle in ipairs(cfg.action_lock.cycles) do
    for _, token in ipairs(cycle) do
      local s_idx, e_idx = line:find(token, 1, true)
      if s_idx then
        local replacement = next_in_cycle(cycle, token)
        local updated = line:sub(1, s_idx - 1) .. replacement .. line:sub(e_idx + 1)
        vim.api.nvim_buf_set_lines(bufnr, row - 1, row, false, { updated })
        return true
      end
    end
  end

  return false
end

---Try cycling reminder status marker on `[YYYY-MM-DD( HH:MM)?][+!-~.]`
---@param bufnr number
---@param row number 1-based line number
---@param line string
---@return boolean handled
local function try_cycle_reminder(bufnr, row, line)
  local prefix, marker, suffix =
    line:match("^(.*%[%d%d%d%d%-%d%d%-%d%d[^%]]*%])([%+!%-~%.])(.*)$")
  if not marker then
    return false
  end

  local next_marker = next_in_cycle(REMINDER_CYCLE, marker)
  local updated = prefix .. next_marker .. suffix
  vim.api.nvim_buf_set_lines(bufnr, row - 1, row, false, { updated })
  schedule.invalidate_cache()
  return true
end

---Execute Action Lock at the current cursor position
---@return boolean triggered True if an action lock rule fired
function M.trigger()
  local bufnr = vim.api.nvim_get_current_buf()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_buf_get_lines(bufnr, row - 1, row, false)[1] or ""

  if try_follow_link(line) then
    return true
  end
  if try_cycle_tokens(bufnr, row, line) then
    return true
  end
  if try_cycle_reminder(bufnr, row, line) then
    return true
  end

  return false
end

return M
