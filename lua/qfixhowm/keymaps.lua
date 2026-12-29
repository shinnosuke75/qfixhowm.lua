-- lua/qfixhowm/keymaps.lua
-- Classic QFixHowm keymap bindings using configurable prefix (default: `g,`)

local M = {}

---@param cfg QFixHowmConfig
function M.setup(cfg)
  local p = cfg.keymap_prefix
  local howm = require("qfixhowm")

  local bindings = {
    { p .. "c",  function() howm.new_memo() end,                      "QFixHowm: 新規メモ作成" },
    { p .. ",",  function() howm.open_diary() end,                    "QFixHowm: 今日の日記を開く" },
    { p .. "m",  function() howm.menu() end,                          "QFixHowm: メニューを開く" },
    { p .. "l",  function() howm.list_entries() end,                  "QFixHowm: メモ一覧" },
    { p .. "u",  function() howm.list_mru() end,                      "QFixHowm: MRU履歴一覧" },
    { p .. "r",  function() howm.random_walk() end,                   "QFixHowm: ランダムウォーク" },
    { p .. "g",  function() howm.grep() end,                          "QFixHowm: Grep検索" },
    { p .. "s",  function() howm.search_title() end,                  "QFixHowm: タイトル検索" },
    { p .. "y",  function() howm.schedule() end,                      "QFixHowm: 予定一覧" },
    { p .. "ry", function() howm.schedule({ force_refresh = true }) end, "QFixHowm: 予定一覧 (キャッシュ更新)" },
    { p .. "t",  function() howm.todo() end,                          "QFixHowm: TODO一覧" },
    { p .. "rt", function() howm.todo({ force_refresh = true }) end,  "QFixHowm: TODO一覧 (キャッシュ更新)" },
    { p .. "q",  function() howm.calendar() end,                      "QFixHowm: カレンダーを開く" },
    { p .. "d",  function() howm.insert_date() end,                   "QFixHowm: 日付を挿入" },
    { p .. "T",  function() howm.insert_time() end,                   "QFixHowm: 日時を挿入" },
  }

  for _, bind in ipairs(bindings) do
    vim.keymap.set("n", bind[1], bind[2], { silent = true, desc = bind[3] })
  end
end

return M
