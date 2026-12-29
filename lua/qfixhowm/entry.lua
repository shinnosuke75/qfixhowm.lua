-- lua/qfixhowm/entry.lua
-- Memo creation, directory traversal via vim.fs / vim.uv, template expansion, and MRU store

local config = require("qfixhowm.config")

local M = {}

local uv = vim.uv or vim.loop

---@class HowmListItem
---@field filename string Absolute path
---@field lnum number 1-based line number
---@field col number 1-based column
---@field text string Display text / entry title
---@field mtime number Modification timestamp (epoch seconds)
---@field meta? string Optional badge/date prefix

local function mru_store_path()
  return vim.fs.joinpath(vim.fn.stdpath("data"), "qfixhowm_mru.json")
end

---Ensure parent directories exist using vim.fn.mkdir(..., "p")
---@param filepath string
local function ensure_parent_dir(filepath)
  local parent = vim.fs.dirname(filepath)
  if parent and parent ~= "" and vim.fn.isdirectory(parent) == 0 then
    vim.fn.mkdir(parent, "p")
  end
end

---Expand template tokens (%TITLE_PREFIX%, %TITLE%, %DATE%, %TIME%, %WEEKDAY%)
---@param title string
---@param timestamp? number
---@return string[]
function M.render_template(title, timestamp)
  local cfg = config.get()
  local ts = timestamp or os.time()
  local date_str = os.date("%Y-%m-%d", ts)
  local time_str = os.date("%H:%M", ts)
  local weekday = os.date("%a", ts)

  local lines = {}
  for _, raw in ipairs(cfg.template) do
    local line = raw
      :gsub("%%TITLE_PREFIX%%", cfg.title_prefix)
      :gsub("%%TITLE%%", title or "")
      :gsub("%%DATE%%", date_str)
      :gsub("%%TIME%%", time_str)
      :gsub("%%WEEKDAY%%", weekday)
    table.insert(lines, line)
  end
  return lines
end

---Open a memo file in Neovim and apply template if newly created
---@param filepath string
---@param title? string
---@param timestamp? number
local function open_or_create(filepath, title, timestamp)
  local cfg = config.get()
  ensure_parent_dir(filepath)
  local exists = uv.fs_stat(filepath) ~= nil

  vim.cmd.edit(vim.fn.fnameescape(filepath))
  local bufnr = vim.api.nvim_get_current_buf()

  if vim.bo[bufnr].filetype == "" then
    vim.bo[bufnr].filetype = cfg.filetype
  end

  if not exists or (vim.api.nvim_buf_line_count(bufnr) == 1 and vim.api.nvim_buf_get_lines(bufnr, 0, 1, false)[1] == "") then
    local lines = M.render_template(title or "", timestamp)
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    -- Place cursor at end of title line so user can type immediately
    local first_line = lines[1] or ""
    vim.api.nvim_win_set_cursor(0, { 1, #first_line })
    if not title or title == "" then
      vim.cmd("startinsert!")
    end
  end

  M.record_mru(filepath)
end

---Create a brand-new timestamped howm memo
---@param title? string
function M.create_memo(title)
  local cfg = config.get()
  local now = os.time()
  local rel = os.date(cfg.filename_format, now)
  local filepath = vim.fs.normalize(vim.fs.joinpath(cfg.howm_dir, rel))
  open_or_create(filepath, title, now)
end

---Open or create a daily diary memo (defaults to today)
---@param date_str? string Format: YYYY-MM-DD
function M.open_diary(date_str)
  local cfg = config.get()
  local ts = os.time()
  if date_str and date_str:match("^%d%d%d%d%-%d%d%-%d%d$") then
    local y, m, d = date_str:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    ts = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 9 })
  end
  local rel = os.date(cfg.diary_format, ts)
  local filepath = vim.fs.normalize(vim.fs.joinpath(cfg.howm_dir, rel))
  local default_title = os.date("%Y-%m-%d (%a) 日記", ts)
  open_or_create(filepath, default_title, ts)
end

---Recursively collect all memo files under howm_dir
---@return string[]
function M.list_files()
  local cfg = config.get()
  if vim.fn.isdirectory(cfg.howm_dir) == 0 then
    return {}
  end

  local files = {}
  for name, kind in vim.fs.dir(cfg.howm_dir, { depth = 8 }) do
    if kind == "file" and (name:match("%.howm$") or name:match("%.txt$") or name:match("%.md$")) then
      table.insert(files, vim.fs.normalize(vim.fs.joinpath(cfg.howm_dir, name)))
    end
  end
  return files
end

---Scan all memo files and extract entry headings (`= Title` or `# Title`)
---@return HowmListItem[]
function M.scan_entries()
  local cfg = config.get()
  local prefix_pat = "^" .. vim.pesc(cfg.title_prefix) .. "%s+(.+)$"
  local files = M.list_files()
  local entries = {}

  for _, filepath in ipairs(files) do
    local stat = uv.fs_stat(filepath)
    local mtime = stat and stat.mtime and stat.mtime.sec or 0
    local ok, lines = pcall(vim.fn.readfile, filepath)
    if ok and type(lines) == "table" then
      local found_heading = false
      for lnum, line in ipairs(lines) do
        local title = line:match(prefix_pat)
        if title then
          found_heading = true
          table.insert(entries, {
            filename = filepath,
            lnum = lnum,
            col = 1,
            text = vim.trim(title),
            mtime = mtime,
            meta = os.date("%Y-%m-%d %H:%M", mtime),
          })
        end
      end
      if not found_heading then
        table.insert(entries, {
          filename = filepath,
          lnum = 1,
          col = 1,
          text = vim.fs.basename(filepath),
          mtime = mtime,
          meta = os.date("%Y-%m-%d %H:%M", mtime),
        })
      end
    end
  end

  table.sort(entries, function(a, b)
    if a.mtime ~= b.mtime then
      return a.mtime > b.mtime
    end
    return a.filename > b.filename
  end)

  return entries
end

---Read MRU file paths from stdpath("data")
---@return string[]
local function load_mru_paths()
  local path = mru_store_path()
  local ok, content = pcall(vim.fn.readfile, path)
  if not ok or #content == 0 then
    return {}
  end
  local decoded_ok, list = pcall(vim.json.decode, table.concat(content, "\n"))
  if decoded_ok and type(list) == "table" then
    return list
  end
  return {}
end

---Record a file path at the top of MRU history
---@param filepath string
function M.record_mru(filepath)
  local cfg = config.get()
  local normalized = vim.fs.normalize(filepath)
  local list = load_mru_paths()
  local next_list = { normalized }

  for _, item in ipairs(list) do
    if item ~= normalized and #next_list < cfg.mru_max then
      table.insert(next_list, item)
    end
  end

  local store = mru_store_path()
  ensure_parent_dir(store)
  pcall(vim.fn.writefile, { vim.json.encode(next_list) }, store)
end

---Return MRU items enriched with their first entry title
---@return HowmListItem[]
function M.get_mru_items()
  local cfg = config.get()
  local prefix_pat = "^" .. vim.pesc(cfg.title_prefix) .. "%s+(.+)$"
  local paths = load_mru_paths()
  local items = {}

  for _, filepath in ipairs(paths) do
    local stat = uv.fs_stat(filepath)
    if stat then
      local title = vim.fs.basename(filepath)
      local ok, lines = pcall(vim.fn.readfile, filepath, "", 20)
      if ok then
        for _, line in ipairs(lines) do
          local matched = line:match(prefix_pat)
          if matched then
            title = vim.trim(matched)
            break
          end
        end
      end
      local mtime = stat.mtime and stat.mtime.sec or 0
      table.insert(items, {
        filename = filepath,
        lnum = 1,
        col = 1,
        text = title,
        mtime = mtime,
        meta = os.date("%Y-%m-%d %H:%M", mtime),
      })
    end
  end

  return items
end

return M
