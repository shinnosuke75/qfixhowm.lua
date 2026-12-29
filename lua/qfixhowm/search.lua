-- lua/qfixhowm/search.lua
-- High-speed search & grep using vim.system() + ripgrep with pure-Lua fallback

local config = require("qfixhowm.config")
local entry = require("qfixhowm.entry")

local M = {}

---Pure Lua fallback grep across all memos when `rg` is unavailable
---@param query string
---@return HowmListItem[]
local function lua_fallback_grep(query)
  local lower_q = query:lower()
  local items = {}

  for _, filepath in ipairs(entry.list_files()) do
    local ok, lines = pcall(vim.fn.readfile, filepath)
    if ok and type(lines) == "table" then
      for lnum, line in ipairs(lines) do
        local col = line:lower():find(lower_q, 1, true)
        if col then
          table.insert(items, {
            filename = filepath,
            lnum = lnum,
            col = col,
            meta = ("%s:%d"):format(vim.fs.basename(filepath), lnum),
            text = vim.trim(line),
            mtime = 0,
          })
        end
      end
    end
  end

  return items
end

---Run asynchronous ripgrep (or fallback pure-Lua grep) across howm_dir
---@param query string
---@param callback fun(items: HowmListItem[])
function M.grep(query, callback)
  local cfg = config.get()

  if not cfg.use_ripgrep or vim.fn.executable("rg") == 0 then
    callback(lua_fallback_grep(query))
    return
  end

  vim.system(
    {
      "rg",
      "--vimgrep",
      "--smart-case",
      "--no-heading",
      "--color=never",
      query,
      cfg.howm_dir,
    },
    { text = true },
    function(result)
      vim.schedule(function()
        local items = {}
        if result.stdout and result.stdout ~= "" then
          for line in result.stdout:gmatch("[^\r\n]+") do
            local fname, lnum, col, text = line:match("^(.+):(%d+):(%d+):(.*)$")
            if fname then
              table.insert(items, {
                filename = vim.fs.normalize(fname),
                lnum = tonumber(lnum) or 1,
                col = tonumber(col) or 1,
                meta = ("%s:%s"):format(vim.fs.basename(fname), lnum),
                text = vim.trim(text),
                mtime = 0,
              })
            end
          end
        end
        callback(items)
      end)
    end
  )
end

---Filter memo entry titles matching query (case-insensitive)
---@param query string
---@return HowmListItem[]
function M.search_titles(query)
  local lower_q = query:lower()
  local all = entry.scan_entries()
  return vim.tbl_filter(function(item)
    return item.text:lower():find(lower_q, 1, true) ~= nil
  end, all)
end

---Find come-from (`<<< keyword`) anchors or occurrences across howm_dir
---@param keyword string
---@param callback fun(items: HowmListItem[])
function M.find_links(keyword, callback)
  M.grep(keyword, function(items)
    -- Prioritize exact come-from definitions (`<<< keyword`) at the top
    table.sort(items, function(a, b)
      local a_cf = a.text:find("<<<", 1, true) ~= nil
      local b_cf = b.text:find("<<<", 1, true) ~= nil
      if a_cf ~= b_cf then
        return a_cf
      end
      return a.filename > b.filename
    end)
    callback(items)
  end)
end

return M
