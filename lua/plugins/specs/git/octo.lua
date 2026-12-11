return {
  "pwntester/octo.nvim",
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
      mappings = {
        review_diff = {
          add_review_comment = { lhs = "a", desc = "add a new review comment", mode = { "n" } },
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
        local reviews = require("octo.reviews")
        vim.keymap.set("n", "i", function()
          reviews.add_review_comment(false)
        end, { buffer = ev.buf, desc = "add a new review comment" })
        vim.keymap.set("x", "c", function()
          reviews.add_review_comment(false)
        end, { buffer = ev.buf, desc = "comment on the selected lines" })
      end,
    })
  end,
}
