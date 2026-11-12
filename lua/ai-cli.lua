local SESSION_VAR = "ai_cli_session"
local BASE_NAME = "AI_CLI"

local function ai_command()
  local cmd = vim.fn.getenv("NVIM_AI_CLI_COMMAND")
  if cmd == vim.NIL or cmd == "" then
    return "claude"
  end
  return cmd
end

local function term_env()
  if not vim.o.termguicolors then
    return nil
  end
  local colorterm = vim.fn.getenv("COLORTERM")
  if colorterm == vim.NIL or colorterm == "" then
    colorterm = "truecolor"
  end
  return { COLORTERM = colorterm, FORCE_COLOR = "3" }
end

local function session_index(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return nil
  end
  local ok, idx = pcall(vim.api.nvim_buf_get_var, buf, SESSION_VAR)
  if ok and type(idx) == "number" then
    return idx
  end
  return nil
end

local function find_wins_in_tab()
  local wins = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if session_index(vim.api.nvim_win_get_buf(win)) then
      table.insert(wins, win)
    end
  end
  return wins
end

local function job_running(buf)
  local ok, chan = pcall(function() return vim.bo[buf].channel end)
  return ok and chan > 0 and vim.fn.jobwait({ chan }, 0)[1] == -1
end

local function find_session_buf(wanted)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if session_index(buf) == wanted then
      return buf
    end
  end
end

local function next_session_index()
  local max = 0
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local idx = session_index(buf)
    if idx and idx > max then
      max = idx
    end
  end
  return max + 1
end

local function focus_terminal(win)
  vim.api.nvim_set_current_win(win)
  vim.cmd("startinsert")
end

local SPLITS = {
  left = "leftabove vsplit",
  right = "rightbelow vsplit",
  up = "leftabove split",
  down = "rightbelow split",
}

local function split_cmd(direction)
  return SPLITS[direction] or "vsplit"
end

local function open_session(idx, direction)
  vim.cmd(split_cmd(direction))
  vim.cmd("enew")
  vim.fn.jobstart(ai_command(), { term = true, env = term_env() })
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_var(buf, SESSION_VAR, idx)
  local name = idx == 1 and BASE_NAME or (BASE_NAME .. " " .. idx)
  pcall(vim.api.nvim_buf_set_name, buf, name)
  vim.cmd("startinsert")
end

local function open_default_session(direction)
  local buf = find_session_buf(1)
  if buf and job_running(buf) then
    vim.cmd(split_cmd(direction))
    vim.api.nvim_set_current_buf(buf)
    vim.cmd("startinsert")
  else
    if buf then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
    open_session(1, direction)
  end
end

local function pick_session_win(wins)
  local set = {}
  for _, win in ipairs(wins) do
    set[win] = true
  end
  return require("window-picker").pick_window({
    filter_func = function(win_ids)
      return vim.tbl_filter(function(win) return set[win] end, win_ids)
    end,
  })
end

local function ai_cli_command(direction, force_new)
  if force_new then
    open_session(next_session_index(), direction)
    return
  end

  local wins = find_wins_in_tab()

  if #wins == 0 then
    open_default_session(direction)
    return
  end

  if #wins == 1 then
    focus_terminal(wins[1])
    return
  end

  local win = pick_session_win(wins)
  if win and vim.api.nvim_win_is_valid(win) then
    focus_terminal(win)
  end
end

vim.api.nvim_create_user_command('AiCli', function(opts)
  ai_cli_command(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  complete = function()
    return { "left", "right", "up", "down" }
  end,
})

local function map(lhs, direction, force_new)
  vim.keymap.set("n", lhs, function() ai_cli_command(direction, force_new) end, { silent = true })
end

map("<leader>ai", nil)
map("<leader>3", nil)
map("<leader>3h", "left", true)
map("<leader>3l", "right", true)
map("<leader>3k", "up", true)
map("<leader>3j", "down", true)
map("<leader>aih", "left", true)
map("<leader>ail", "right", true)
map("<leader>aik", "up", true)
map("<leader>aij", "down", true)
map("<leader>nch", "left", true)
map("<leader>ncl", "right", true)
map("<leader>nck", "up", true)
map("<leader>ncj", "down", true)
