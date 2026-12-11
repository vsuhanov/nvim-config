local M = {}

local function open_float(title)
  local width = math.min(100, math.floor(vim.o.columns * 0.7))
  local height = math.max(10, math.floor(vim.o.lines * 0.4))
  local scratch = vim.api.nvim_create_buf(false, true)
  vim.bo[scratch].bufhidden = "wipe"
  return vim.api.nvim_open_win(scratch, false, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
    border = "rounded",
    title = " " .. title .. " ",
    title_pos = "center",
  })
end

local function current_file()
  local review = require("octo.reviews").get_current_review()
  return review and review.layout:get_current_file()
end

local function in_float(title, fn)
  local file = current_file()
  if not file then
    return
  end
  local thread_panel = require("octo.reviews.thread-panel")
  local diff_win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(diff_win)
  local float

  local orig_hide = thread_panel.hide_thread_buffer
  thread_panel.hide_thread_buffer = function() end
  file.get_alternative_win = function()
    float = float or open_float(title)
    return float
  end

  local ok, err = pcall(fn)

  file.get_alternative_win = nil
  thread_panel.hide_thread_buffer = orig_hide

  if not float then
    if not ok then
      vim.notify(tostring(err), vim.log.levels.ERROR)
    end
    return
  end

  local function restore()
    file:show_diff()
    if vim.api.nvim_win_is_valid(diff_win) then
      vim.api.nvim_set_current_win(diff_win)
      pcall(vim.api.nvim_win_set_cursor, diff_win, cursor)
    end
  end

  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(float),
    once = true,
    callback = function()
      vim.schedule(restore)
    end,
  })

  local float_buf = vim.api.nvim_win_get_buf(float)
  if vim.api.nvim_buf_get_name(float_buf) == "" then
    vim.api.nvim_win_close(float, true)
    return
  end
  vim.wo[float].wrap = true
  vim.keymap.set("n", "q", function()
    if vim.api.nvim_win_is_valid(float) then
      vim.api.nvim_win_close(float, true)
    end
  end, { buffer = float_buf, nowait = true })
end

function M.add_comment(is_suggestion)
  in_float(is_suggestion and "Suggestion · :w saves, q closes" or "Comment · :w saves, q closes", function()
    require("octo.reviews").add_review_comment(is_suggestion)
  end)
end

function M.show_threads()
  in_float("Threads · q closes", function()
    require("octo.reviews.thread-panel").show_review_threads(true)
  end)
end

function M.attach(bufnr)
  if vim.api.nvim_buf_get_name(bufnr):match("/threads/") then
    return
  end
  local opts = function(desc)
    return { buffer = bufnr, desc = desc }
  end
  vim.keymap.set("n", "a", function() M.add_comment(false) end, opts("add a review comment"))
  vim.keymap.set("n", "i", function() M.add_comment(false) end, opts("add a review comment"))
  vim.keymap.set("x", "c", function() M.add_comment(false) end, opts("comment on the selected lines"))
  vim.keymap.set("n", "s", function() M.add_comment(true) end, opts("add a suggestion"))
  vim.keymap.set("x", "s", function() M.add_comment(true) end, opts("suggest a change to the selected lines"))
  vim.keymap.set("n", "<CR>", M.show_threads, opts("show comment threads on this line"))
end

return M
