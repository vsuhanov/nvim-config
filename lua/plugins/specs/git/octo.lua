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
      reviews = {
        auto_show_threads = false,
      },
      mappings = {
        review_diff = {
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
        require("not-plugins.octo-float").attach(ev.buf)
      end,
    })
  end,
}
