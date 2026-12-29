-- plugin/qfixhowm.lua
-- Entry point for qfixhowm.nvim (Neovim 0.10+ pure Lua rewrite of fuenor/qfixhowm)

if vim.g.loaded_qfixhowm == 1 then
  return
end
vim.g.loaded_qfixhowm = 1

-- Register howm_memo filetype detection using Neovim's native Lua filetype API
vim.filetype.add({
  extension = {
    howm = "howm_memo",
    qfix = "howm_memo",
  },
  pattern = {
    [".*/howm/.*%.txt"] = "howm_memo",
    [".*/howm/.*%.howm"] = "howm_memo",
    [".*/howm/.*%.md"] = "howm_memo",
  },
})

local subcommands = {
  new = function(args)
    require("qfixhowm").new_memo(args ~= "" and args or nil)
  end,
  diary = function(args)
    require("qfixhowm").open_diary(args ~= "" and args or nil)
  end,
  list = function()
    require("qfixhowm").list_entries()
  end,
  mru = function()
    require("qfixhowm").list_mru()
  end,
  random = function()
    require("qfixhowm").random_walk()
  end,
  grep = function(args)
    require("qfixhowm").grep(args ~= "" and args or nil)
  end,
  search = function(args)
    require("qfixhowm").search_title(args ~= "" and args or nil)
  end,
  schedule = function(args)
    local force = args == "refresh" or args == "!"
    require("qfixhowm").schedule({ force_refresh = force })
  end,
  todo = function(args)
    local force = args == "refresh" or args == "!"
    require("qfixhowm").todo({ force_refresh = force })
  end,
  menu = function()
    require("qfixhowm").menu()
  end,
  calendar = function()
    require("qfixhowm").calendar()
  end,
  action_lock = function()
    require("qfixhowm").action_lock()
  end,
  insert_date = function()
    require("qfixhowm").insert_date()
  end,
  insert_time = function()
    require("qfixhowm").insert_time()
  end,
}

vim.api.nvim_create_user_command("QFixHowm", function(cmd)
  local parts = vim.split(vim.trim(cmd.args), "%s+", { trimempty = true })
  local sub = parts[1] or "menu"
  local rest = table.concat(parts, " ", 2)

  local fn = subcommands[sub]
  if not fn then
    vim.notify(
      ("qfixhowm.nvim: unknown subcommand '%s'. Try :QFixHowm menu"):format(sub),
      vim.log.levels.WARN
    )
    return
  end

  fn(rest)
end, {
  nargs = "*",
  desc = "qfixhowm.nvim command dispatcher",
  complete = function(arg_lead, cmd_line)
    local tokens = vim.split(cmd_line, "%s+", { trimempty = true })
    if #tokens <= 2 then
      local keys = vim.tbl_keys(subcommands)
      table.sort(keys)
      return vim.tbl_filter(function(item)
        return vim.startswith(item, arg_lead)
      end, keys)
    end
    return {}
  end,
})
