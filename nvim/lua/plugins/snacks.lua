return {
  "folke/snacks.nvim",
  opts = {
    -- Inline images for molten-nvim output (see molten.lua). force skips terminal
    -- detection: Ghostty speaks the kitty protocol, even over SSH/tmux.
    image = {
      enabled = true,
      force = true,
      -- molten reads its image size limits from doc
      doc = { max_width = 100, max_height = 12 },
    },
    picker = {
      sources = {
        recent = {
          filter = {
            cwd = true,
          },
        },
      },
    },
  },
  keys = {
    -- Override LazyVim keymaps to use cwd explicitly
    {
      "<leader><leader>",
      function()
        Snacks.picker.files({ cwd = vim.fn.getcwd() })
      end,
      desc = "Find Files (cwd)",
    },
    {
      "<leader>sg",
      function()
        Snacks.picker.grep({ cwd = vim.fn.getcwd() })
      end,
      desc = "Grep (cwd)",
    },
  },
}
