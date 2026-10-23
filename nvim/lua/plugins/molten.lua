local CELL_MARKER = "^# %%"

-- Lines between the surrounding `# %%` markers (or buffer edges), exclusive of markers
local function get_cell_range()
  local start = vim.fn.search(CELL_MARKER, "bcnW")
  local finish = vim.fn.search(CELL_MARKER, "nW")
  start = start == 0 and 1 or start + 1
  finish = finish == 0 and vim.fn.line("$") or finish - 1
  return start, finish
end

local function run_cell()
  local start, finish = get_cell_range()
  vim.fn.MoltenEvaluateRange(start, finish)
  return finish
end

local function run_cell_and_move()
  local finish = run_cell()
  vim.fn.cursor(math.min(finish + 2, vim.fn.line("$")), 1)
end

return {
  {
    "benlubas/molten-nvim",
    version = "^1.0.0", -- stay below 2.0.0 to avoid breaking changes
    ft = "python",
    dependencies = { "3rd/image.nvim" },
    build = ":UpdateRemotePlugins",
    init = function()
      vim.g.molten_image_provider = "image.nvim"
      vim.g.molten_output_win_max_height = 20
      vim.g.molten_virt_text_output = true -- keep output inline after leaving the cell
      vim.g.molten_auto_open_output = false
    end,
    keys = {
      { "<localleader>mi", ":MoltenInit<CR>", ft = "python", silent = true, desc = "Initialize the plugin" },
      { "<localleader>e", ":MoltenEvaluateOperator<CR>", ft = "python", silent = true, desc = "Run operator selection" },
      { "<localleader>rl", ":MoltenEvaluateLine<CR>", ft = "python", silent = true, desc = "Evaluate line" },
      { "<localleader>rr", ":MoltenReevaluateCell<CR>", ft = "python", silent = true, desc = "Re-evaluate cell" },
      {
        "<localleader>r",
        ":<C-u>MoltenEvaluateVisual<CR>gv",
        mode = "v",
        ft = "python",
        silent = true,
        desc = "Evaluate visual selection",
      },
      { "<localleader>rc", run_cell, ft = "python", desc = "Run # %% cell" },
      { "<localleader>rn", run_cell_and_move, ft = "python", desc = "Run # %% cell and move to next" },
      -- ]h/[h are taken by gitsigns hunks
      { "]x", function() vim.fn.search(CELL_MARKER, "W") end, ft = "python", desc = "Next # %% cell" },
      { "[x", function() vim.fn.search(CELL_MARKER, "bW") end, ft = "python", desc = "Previous # %% cell" },
      { "<localleader>os", ":noautocmd MoltenEnterOutput<CR>", ft = "python", silent = true, desc = "Show/enter output" },
      { "<localleader>oh", ":MoltenHideOutput<CR>", ft = "python", silent = true, desc = "Hide output" },
    },
  },
  {
    "3rd/image.nvim",
    lazy = true,
    build = false, -- magick_cli needs no Lua rock
    opts = {
      -- Explicit kitty backend: Ghostty speaks the kitty graphics protocol, and
      -- this avoids relying on TERM_PROGRAM, which SSH and tmux strip.
      backend = "kitty",
      processor = "magick_cli",
      -- max_width/max_height must be set or large images can crash the terminal
      max_width = 100,
      max_height = 12,
      -- molten sizes its own output windows, so percentage caps distort images
      max_height_window_percentage = math.huge,
      max_width_window_percentage = math.huge,
      window_overlap_clear_enabled = true,
      window_overlap_clear_ft_ignore = { "cmp_menu", "cmp_docs", "" },
      -- kitty images live in the terminal, so hide them when Neovim or its tmux
      -- window isn't visible (needs focus-events on / visual-activity off in tmux)
      editor_only_render_when_focused = true,
      tmux_show_only_in_active_window = true,
    },
  },
}
