-- lua/qfixhowm/ui.lua
-- Split / Floating list viewer with live preview & optional Quickfix sync (Lua port of qfixlist.vim)

local config = require("qfixhowm.config")

local M = {}

local state = {
  list_win = nil,
  list_buf = nil,
  preview_win = nil,
  preview_buf = nil,
  origin_win = nil,
  items = {},
}

local function close_preview()
  if state.preview_win and vim.api.nvim_win_is_valid(state.preview_win) then
    pcall(vim.api.nvim_win_close, state.preview_win, true)
  end
  state.preview_win = nil
end

function M.close()
  close_preview()
  if state.list_win and vim.api.nvim_win_is_valid(state.list_win) then
    pcall(vim.api.nvim_win_close, state.list_win, true)
  end
  state.list_win = nil
end

---Jump to a HowmListItem in the origin window (or a split/vsplit)
---@param item HowmListItem
---@param split_cmd? "edit"|"split"|"vsplit"
function M.jump_to(item, split_cmd)
  if not item or not item.filename then
    return
  end

  local target_win = state.origin_win
  M.close()

  if target_win and vim.api.nvim_win_is_valid(target_win) then
    vim.api.nvim_set_current_win(target_win)
  end

  vim.cmd((split_cmd or "edit") .. " " .. vim.fn.fnameescape(item.filename))
  local lnum = math.max(1, item.lnum or 1)
  local col = math.max(0, (item.col or 1) - 1)
  pcall(vim.api.nvim_win_set_cursor, 0, { lnum, col })
  vim.cmd("normal! zz")
end

---Render a read-only floating preview of the currently highlighted item
---@param item? HowmListItem
local function update_preview(item)
  local cfg = config.get()
  if not cfg.ui.preview or not item or not item.filename then
    return
  end

  local ok, lines = pcall(vim.fn.readfile, item.filename, "", 80)
  if not ok then
    return
  end

  if not state.preview_buf or not vim.api.nvim_buf_is_valid(state.preview_buf) then
    state.preview_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[state.preview_buf].bufhidden = "wipe"
    vim.bo[state.preview_buf].filetype = cfg.filetype
  end

  vim.bo[state.preview_buf].modifiable = true
  vim.api.nvim_buf_set_lines(state.preview_buf, 0, -1, false, lines)
  vim.bo[state.preview_buf].modifiable = false

  local width = math.floor(vim.o.columns * 0.45)
  local height = math.max(10, math.floor(vim.o.lines * 0.45))
  local opts = {
    relative = "editor",
    width = width,
    height = height,
    row = 2,
    col = vim.o.columns - width - 3,
    style = "minimal",
    border = cfg.ui.border,
    title = " " .. vim.fs.basename(item.filename) .. " ",
    title_pos = "left",
    focusable = false,
  }

  if state.preview_win and vim.api.nvim_win_is_valid(state.preview_win) then
    vim.api.nvim_win_set_config(state.preview_win, opts)
  else
    state.preview_win = vim.api.nvim_open_win(state.preview_buf, false, opts)
  end

  pcall(vim.api.nvim_win_set_cursor, state.preview_win, { math.max(1, item.lnum or 1), 0 })
end

---Open the interactive QFixHowm result list
---@param opts { title: string, items: HowmListItem[] }
function M.open_list(opts)
  local cfg = config.get()
  local items = opts.items or {}

  -- Sync to native Quickfix list when configured
  if cfg.use_quickfix then
    local qf = vim.tbl_map(function(it)
      return {
        filename = it.filename,
        lnum = it.lnum or 1,
        col = it.col or 1,
        text = it.meta and (it.meta .. "  " .. it.text) or it.text,
      }
    end, items)
    vim.fn.setqflist({}, "r", { title = opts.title, items = qf })
    vim.cmd("copen")
    return
  end

  M.close()
  state.origin_win = vim.api.nvim_get_current_win()
  state.items = items

  local buf = vim.api.nvim_create_buf(false, true)
  state.list_buf = buf
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "qfixhowm_list"

  local display_lines = {}
  if #items == 0 then
    display_lines = { "  (一致するエントリはありません)" }
  else
    for _, item in ipairs(items) do
      local prefix = item.meta and (item.meta .. "  ") or ""
      table.insert(display_lines, (" %s%s"):format(prefix, item.text))
    end
  end

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, display_lines)
  vim.bo[buf].modifiable = false

  if cfg.ui.mode == "float" then
    local width = math.floor(vim.o.columns * cfg.ui.width)
    local height = math.min(math.max(#display_lines + 2, 8), math.floor(vim.o.lines * 0.6))
    state.list_win = vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = width,
      height = height,
      row = math.floor((vim.o.lines - height) / 2),
      col = math.floor((vim.o.columns - width) / 2),
      style = "minimal",
      border = cfg.ui.border,
      title = (" %s (%d) "):format(opts.title, #items),
      title_pos = "left",
    })
  else
    vim.cmd(("botright %dsplit"):format(cfg.ui.height))
    state.list_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(state.list_win, buf)
    vim.wo[state.list_win].winbar = (" %%#Title#%s%%* (%d)  [<CR>:開く o:分割 v:縦分割 p:プレビュー q:閉じる]"):format(
      opts.title,
      #items
    )
  end

  vim.wo[state.list_win].cursorline = true
  vim.wo[state.list_win].number = false
  vim.wo[state.list_win].wrap = false

  local function current_item()
    local row = vim.api.nvim_win_get_cursor(state.list_win)[1]
    return state.items[row]
  end

  local map = function(lhs, fn, desc)
    vim.keymap.set("n", lhs, fn, { buffer = buf, silent = true, nowait = true, desc = desc })
  end

  map("<CR>", function()
    M.jump_to(current_item(), "edit")
  end, "Open memo")
  map("o", function()
    M.jump_to(current_item(), "split")
  end, "Open memo in horizontal split")
  map("v", function()
    M.jump_to(current_item(), "vsplit")
  end, "Open memo in vertical split")
  map("p", function()
    if state.preview_win and vim.api.nvim_win_is_valid(state.preview_win) then
      close_preview()
    else
      update_preview(current_item())
    end
  end, "Toggle preview")
  map("q", M.close, "Close list")
  map("<Esc>", M.close, "Close list")

  -- Live preview sync on cursor movement
  vim.api.nvim_create_autocmd("CursorMoved", {
    buffer = buf,
    callback = function()
      if state.preview_win and vim.api.nvim_win_is_valid(state.preview_win) then
        update_preview(current_item())
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    callback = close_preview,
  })
end

return M
