local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    { import = "plugins.specs.core" },
    { import = "plugins.specs.editor" },
    { import = "plugins.specs.lsp" },
    { import = "plugins.specs.git" },
    { import = "plugins.specs.tools" },
    { import = "plugins.specs.dap" },
    { import = "plugins.specs.database" },
    { import = "plugins.specs.misc" },
    { 'kkharji/sqlite.lua' },
    {
      "vsuhanov/github-commenter.nvim",
      dependencies = { 'kkharji/sqlite.lua' },
      config = function()
        require('github_commenter').setup()
      end,
    },
  },
  defaults = {
    lazy = false,
  },
  dev = {
    path = "~/projects",
    fallback = true,
  },
  change_detection = {
    notify = false,
  },
  ui = {
    notify = false,
  },
  performance = {
    rtp = {
      disabled_plugins = {
        "gzip",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})
