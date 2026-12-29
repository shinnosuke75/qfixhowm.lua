-- lua/qfixhowm/config.lua
-- Configuration schema, defaults, and legacy vim.g.QFixHowm_* compatibility bridge

local M = {}

---@class QFixHowmConfig
---@field howm_dir string Root directory for howm memos
---@field filename_format string strftime format relative to howm_dir for new memos
---@field diary_format string strftime format relative to howm_dir for daily diary
---@field filetype string Default filetype for howm memos ("howm_memo" | "markdown")
---@field title_prefix string Entry title marker ("=" for classic howm, "#" for markdown)
---@field keymap_prefix string Prefix chord for global keymaps (default: "g,")
---@field default_keymaps boolean Register default keymaps during setup()
---@field schedule_days number Number of upcoming days shown in schedule list
---@field past_schedule_days number Number of past days kept in schedule list
---@field reminder_cache_ttl number Cache TTL in seconds (0 disables cache)
---@field mru_max number Maximum number of entries retained in MRU history
---@field use_ripgrep boolean Prefer `rg` via vim.system() when installed
---@field use_quickfix boolean Populate Neovim quickfix list in addition to custom UI
---@field ui { mode: "split"|"float", height: number, width: number, preview: boolean, border: string }
---@field action_lock { cycles: string[][], date_format: string, datetime_format: string }
---@field template string[] Default lines inserted into a new memo

---@type QFixHowmConfig
M.defaults = {
  howm_dir = vim.fn.expand("~/howm"),
  filename_format = "%Y/%m/%Y-%m-%d-%H%M%S.howm",
  diary_format = "%Y/%m/%Y-%m-%d.howm",
  filetype = "howm_memo",
  title_prefix = "=",
  keymap_prefix = "g,",
  default_keymaps = true,
  schedule_days = 30,
  past_schedule_days = 7,
  reminder_cache_ttl = 60,
  mru_max = 50,
  use_ripgrep = true,
  use_quickfix = false,
  ui = {
    mode = "split",
    height = 14,
    width = 0.82,
    preview = true,
    border = "rounded",
  },
  action_lock = {
    cycles = {
      { "[ ]", "[.]", "[X]", "[-]" },
      { "{_}", "{*}", "{-}" },
    },
    date_format = "[%Y-%m-%d]",
    datetime_format = "[%Y-%m-%d %H:%M]",
  },
  template = {
    "%TITLE_PREFIX% %TITLE%",
    "[%DATE% %TIME%]",
    "",
  },
}

---@type QFixHowmConfig
M.options = vim.deepcopy(M.defaults)

---Import legacy VimScript globals (e.g. g:howm_dir, g:QFixHowm_Key) if set by migrating users
---@return table
local function read_legacy_globals()
  local legacy = {}

  if type(vim.g.howm_dir) == "string" and vim.g.howm_dir ~= "" then
    legacy.howm_dir = vim.fn.expand(vim.g.howm_dir)
  end
  if type(vim.g.howm_filename) == "string" and vim.g.howm_filename ~= "" then
    legacy.filename_format = vim.g.howm_filename
  end
  if type(vim.g.QFixHowm_Title) == "string" and vim.g.QFixHowm_Title ~= "" then
    legacy.title_prefix = vim.g.QFixHowm_Title
  end
  if type(vim.g.QFixHowm_Key) == "string" and vim.g.QFixHowm_Key ~= "" then
    local key2 = type(vim.g.QFixHowm_KeyB) == "string" and vim.g.QFixHowm_KeyB or ","
    legacy.keymap_prefix = vim.g.QFixHowm_Key .. key2
  end
  if type(vim.g.QFixHowm_ShowSchedule) == "number" then
    legacy.schedule_days = vim.g.QFixHowm_ShowSchedule
  end
  if type(vim.g.QFixHowm_ListReminderCacheTime) == "number" then
    legacy.reminder_cache_ttl = vim.g.QFixHowm_ListReminderCacheTime
  end
  if type(vim.g.QFixHowm_UserSwActionLock) == "table" and #vim.g.QFixHowm_UserSwActionLock > 0 then
    legacy.action_lock = {
      cycles = { vim.g.QFixHowm_UserSwActionLock, { "{_}", "{*}", "{-}" } },
    }
  end

  return legacy
end

---@param user_opts? table
---@return QFixHowmConfig
function M.setup(user_opts)
  local legacy = read_legacy_globals()
  M.options = vim.tbl_deep_extend("force", {}, M.defaults, legacy, user_opts or {})
  M.options.howm_dir = vim.fs.normalize(vim.fn.expand(M.options.howm_dir))
  return M.options
end

---@return QFixHowmConfig
function M.get()
  return M.options
end

return M
