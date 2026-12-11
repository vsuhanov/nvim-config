return {
  "vsuhanov/octo.nvim",
  dev = true,
  cmd = "Octo",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-telescope/telescope.nvim",
    "nvim-tree/nvim-web-devicons",
  },
  config = function()
    require("octo").setup({
      picker = "telescope",
      enable_builtin = true,
      reviews = {
        auto_show_threads = false,
        thread_window = "float",
        conversation = {
          enabled = true,
          position = "files",
          size = 30,
        },
      },
      pull_requests = {
        open_in_review = true,
      },
      file_panel = {
        position = "left",
        width = 55,
      },
      mappings = {
        review_diff = {
          add_review_comment = { lhs = "a", desc = "add a new review comment", mode = { "n" } },
          add_review_suggestion = { lhs = "s", desc = "add a new review suggestion", mode = { "n", "x" } },
          select_next_entry = { lhs = "<Tab>", desc = "move to next changed file" },
          select_prev_entry = { lhs = "<S-Tab>", desc = "move to previous changed file" },
        },
        file_panel = {
          select_next_entry = { lhs = "<Tab>", desc = "move to next changed file" },
          select_prev_entry = { lhs = "<S-Tab>", desc = "move to previous changed file" },
        },
      },
    })

    vim.api.nvim_create_autocmd("BufEnter", {
      pattern = "octo://*/review/*",
      group = vim.api.nvim_create_augroup("octo-review-keys", { clear = true }),
      callback = function(ev)
        if vim.api.nvim_buf_get_name(ev.buf):match("/threads/") then
          return
        end
        local reviews = require("octo.reviews")
        vim.keymap.set("n", "i", function()
          reviews.add_review_comment(false)
        end, { buffer = ev.buf, desc = "add a new review comment" })
        vim.keymap.set("x", "c", function()
          reviews.add_review_comment(false)
        end, { buffer = ev.buf, desc = "comment on the selected lines" })
        vim.keymap.set("n", "<CR>", function()
          require("octo.reviews.thread-panel").show_review_threads(true)
        end, { buffer = ev.buf, desc = "show comment threads on this line" })
      end,
    })
  end,
}
