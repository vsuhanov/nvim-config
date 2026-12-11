local M = {}

_G.__pr_review_sessions = _G.__pr_review_sessions or {}
local sessions = _G.__pr_review_sessions

local function parse_url(url)
  local repo, number = (url or ""):match("github%.com/([^/]+/[^/]+)/pull/(%d+)")
  if not repo then
    return nil
  end
  return repo, tonumber(number)
end

local function pr_key(repo, number)
  return string.format("%s#%s", repo, number)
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

vim.api.nvim_create_autocmd("User", {
  pattern = "OctoReviewSubmitted",
  group = vim.api.nvim_create_augroup("pr-review", { clear = true }),
  callback = function(ev)
    local data = ev.data
    local session = sessions[pr_key(data.repo, data.number)]
    if not session or not session.chan then
      return
    end
    local text = string.format(
      "I submitted a review (%s) on %s. Run `nvim-pr comments %s %s`, address every comment, push the fixes, then answer each thread with `nvim-pr reply <thread-id> \"<what you changed>\"`.",
      data.event,
      data.url,
      data.url,
      data.review_id
    )
    send_to_agent(session, text)
    vim.notify("pr-review: sent the review to the agent", vim.log.levels.INFO)
  end,
})

function M.open(args)
  local repo, number = parse_url(args.url)
  if not repo then
    return "error: not a GitHub PR url: " .. tostring(args.url)
  end
  local buf, chan = terminal_for_pids(args.pids)
  if not buf then
    return "error: could not find the agent's terminal in this nvim"
  end
  local url = string.format("https://github.com/%s/pull/%s", repo, number)
  sessions[pr_key(repo, number)] = { url = url, buf = buf, chan = chan }
  vim.schedule(function()
    require("octo.reviews").review_pr(repo, number, { cwd = args.cwd })
  end)
  return "opened " .. url .. " for review in nvim; the review will be typed into this terminal when submitted"
end

function M.sessions()
  return sessions
end

return M
