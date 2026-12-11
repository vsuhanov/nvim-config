local M = {}

_G.__pr_review_sessions = _G.__pr_review_sessions or {}
local sessions = _G.__pr_review_sessions

local function pr_key(owner, name, number)
  return string.format("%s/%s#%s", owner, name, number)
end

local function key_from_url(url)
  local owner, name, number = url:match("github%.com/([^/]+)/([^/]+)/pull/(%d+)")
  if not owner then
    return nil
  end
  return pr_key(owner, name, number)
end

local function terminal_for_pids(pids)
  local wanted = {}
  for _, pid in ipairs(pids or {}) do
    wanted[tonumber(pid)] = true
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" then
      local chan = vim.bo[buf].channel
      if chan and chan > 0 then
        local ok, pid = pcall(vim.fn.jobpid, chan)
        if ok and wanted[pid] then
          return buf, chan
        end
      end
    end
  end
end

local function send_to_agent(session, text)
  if not vim.api.nvim_buf_is_valid(session.buf) then
    vim.notify("pr-review: agent terminal for " .. session.url .. " is gone", vim.log.levels.WARN)
    return
  end
  vim.fn.chansend(session.chan, text)
  vim.defer_fn(function()
    if vim.api.nvim_buf_is_valid(session.buf) then
      vim.fn.chansend(session.chan, "\r")
    end
  end, 150)
end

local function notify_agent(review, event)
  local pr = review.pull_request
  local session = sessions[pr_key(pr.owner, pr.name, pr.number)]
  if not session then
    return
  end
  local text = string.format(
    "I submitted a review (%s) on %s. Run `nvim-pr comments %s %s`, address every comment, push the fixes, then answer each thread with `nvim-pr reply <thread-id> \"<what you changed>\"`.",
    event,
    session.url,
    session.url,
    review.id
  )
  send_to_agent(session, text)
  vim.notify("pr-review: sent the review to the agent", vim.log.levels.INFO)
end

local function patch_review_class(tries)
  local review = next(require("octo.reviews").reviews) and select(2, next(require("octo.reviews").reviews))
  if not review then
    if tries > 0 then
      vim.defer_fn(function()
        patch_review_class(tries - 1)
      end, 300)
    end
    return
  end
  local Review = getmetatable(review)
  if Review.__pr_review_patched then
    return
  end
  local orig_submit = Review.submit
  Review.submit = function(self, event)
    local layout = self.layout
    local snapshot = { pull_request = self.pull_request, id = self.id }
    layout.close = function(l, ...)
      layout.close = nil
      l:close(...)
      notify_agent(snapshot, event)
    end
    return orig_submit(self, event)
  end
  Review.__pr_review_patched = true
end

local function wait_for_pr_buffer(bufnr, tries, cb)
  local b = _G.octo_buffers and _G.octo_buffers[bufnr]
  if b and b.node then
    cb()
    return
  end
  if tries <= 0 then
    vim.notify("pr-review: PR did not load", vim.log.levels.ERROR)
    return
  end
  vim.defer_fn(function()
    wait_for_pr_buffer(bufnr, tries - 1, cb)
  end, 200)
end

local function review_tab(session)
  for tab, review in pairs(require("octo.reviews").reviews) do
    local pr = review.pull_request
    local handle = tonumber(tab)
    if session.url:match("/" .. pr.owner .. "/" .. pr.name .. "/pull/" .. pr.number .. "$")
      and handle and vim.api.nvim_tabpage_is_valid(handle) then
      return handle
    end
  end
end

local function adopt_review_tab(session, pr_tab, cwd, tries)
  local tab = review_tab(session)
  if not tab then
    if tries > 0 then
      vim.defer_fn(function()
        adopt_review_tab(session, pr_tab, cwd, tries - 1)
      end, 200)
    end
    return
  end
  session.tab = tab
  if cwd and cwd ~= "" then
    local current = vim.api.nvim_get_current_tabpage()
    vim.api.nvim_set_current_tabpage(tab)
    vim.cmd("tcd " .. vim.fn.fnameescape(cwd))
    vim.api.nvim_set_current_tabpage(current)
  end
  if pr_tab ~= tab and vim.api.nvim_tabpage_is_valid(pr_tab) then
    vim.cmd("tabclose " .. vim.api.nvim_tabpage_get_number(pr_tab))
  end
  vim.api.nvim_set_current_tabpage(tab)
end

local function open_ui(session, cwd)
  local tab = review_tab(session)
  if tab then
    vim.api.nvim_set_current_tabpage(tab)
    return
  end
  vim.cmd("tabnew")
  local pr_tab = vim.api.nvim_get_current_tabpage()
  if cwd and cwd ~= "" then
    vim.cmd("tcd " .. vim.fn.fnameescape(cwd))
  end
  vim.cmd("Octo " .. session.url)
  local bufnr = vim.api.nvim_get_current_buf()
  wait_for_pr_buffer(bufnr, 150, function()
    if vim.api.nvim_get_current_buf() ~= bufnr then
      return
    end
    require("octo.reviews").start_or_resume_review()
    patch_review_class(100)
    adopt_review_tab(session, pr_tab, cwd, 150)
  end)
end

function M.open(args)
  local url = args.url or ""
  local key = key_from_url(url)
  if not key then
    return "error: not a GitHub PR url: " .. url
  end
  local buf, chan = terminal_for_pids(args.pids)
  if not buf then
    return "error: could not find the agent's terminal in this nvim"
  end
  local session = sessions[key] or {}
  session.url = url:match("^(https://github%.com/[^/]+/[^/]+/pull/%d+)")
  session.buf = buf
  session.chan = chan
  sessions[key] = session
  vim.schedule(function()
    open_ui(session, args.cwd)
  end)
  return "opened " .. session.url .. " for review in nvim; the review will be typed into this terminal when submitted"
end

function M.sessions()
  return sessions
end

return M
