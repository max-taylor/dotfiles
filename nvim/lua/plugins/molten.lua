-- Images: molten uses snacks.nvim (configured in snacks.lua), not image.nvim.
-- image.nvim positions kitty images itself and misplaces them on redraw (over
-- `Out[X]` text or code; open issues benlubas/molten-nvim#346 and #322). snacks
-- uses kitty unicode placeholders, so the terminal positions them as text.
-- The snacks provider is only on molten's main branch (last release v1.9.2,
-- Jan 2025), hence `version = false`.
-- Rollback if main breaks: `version = "^1.0.0"`, provider "image.nvim", plus a
-- lazy 3rd/image.nvim spec (dependency of molten, build = false) with opts:
--   backend = "kitty", processor = "magick_cli", max_width = 100, max_height = 12,
--   max_height_window_percentage = math.huge, max_width_window_percentage = math.huge,
--   window_overlap_clear_enabled = true, editor_only_render_when_focused = true,
--   tmux_show_only_in_active_window = true
-- (needs `brew install imagemagick`; tmux needs visual-activity off).
local CELL_MARKER = "^# %%"

-- Lines between the surrounding `# %%` markers (or buffer edges), exclusive of markers
local function get_cell_range()
  local start = vim.fn.search(CELL_MARKER, "bcnW")
  local finish = vim.fn.search(CELL_MARKER, "nW")
  start = start == 0 and 1 or start + 1
  finish = finish == 0 and vim.fn.line("$") or finish - 1
  return start, finish
end

-- Gutter bars on code that has run: green when fresh, yellow once edited.
-- Molten exposes no "cell ran" event, so the run keymaps below record ranges
-- themselves (\e is unmarked: its operator range isn't exposed).
-- Ranges are invisible extmarks that follow edits; signs are redrawn one per
-- line because snacks' statuscolumn only draws a ranged sign on its first line.
local RANGE_NS = vim.api.nvim_create_namespace("molten-run-ranges")
local SIGN_NS = vim.api.nvim_create_namespace("molten-run-signs")
local RUN_SIGN = "▎"
local FRESH_HL = "DiagnosticOk"
local STALE_HL = "DiagnosticWarn"
local range_hl = {} -- buf -> range extmark id -> sign highlight

-- Range marks whose 0-based [row, end_row] intersects [first, last]
local function find_ranges_in_rows(buf, first, last)
  local ranges = vim.api.nvim_buf_get_extmarks(buf, RANGE_NS, 0, -1, { details = true })
  return vim.tbl_filter(function(range)
    return range[2] <= last and range[4].end_row >= first
  end, ranges)
end

local function render_signs(buf)
  vim.api.nvim_buf_clear_namespace(buf, SIGN_NS, 0, -1)
  for _, range in ipairs(find_ranges_in_rows(buf, 0, math.huge)) do
    for row = range[2], range[4].end_row do
      vim.api.nvim_buf_set_extmark(buf, SIGN_NS, row, 0, {
        sign_text = RUN_SIGN,
        sign_hl_group = range_hl[buf][range[1]],
      })
    end
  end
end

local function set_ranges_hl(buf, first, last, hl)
  for _, range in ipairs(find_ranges_in_rows(buf, first, last)) do
    range_hl[buf][range[1]] = hl
  end
  render_signs(buf)
end

local function watch_for_edits(buf)
  if range_hl[buf] then
    return
  end
  range_hl[buf] = {}
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function(_, _, _, first, _, last_new)
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(buf) and range_hl[buf] then
          set_ranges_hl(buf, first, math.max(first, last_new - 1), STALE_HL)
        end
      end)
    end,
    on_detach = function()
      range_hl[buf] = nil
    end,
  })
end

-- 1-based inclusive line range
local function mark_ran(start, finish)
  local buf = vim.api.nvim_get_current_buf()
  watch_for_edits(buf)
  for _, range in ipairs(find_ranges_in_rows(buf, start - 1, finish - 1)) do
    vim.api.nvim_buf_del_extmark(buf, RANGE_NS, range[1])
    range_hl[buf][range[1]] = nil
  end
  local last_line = vim.api.nvim_buf_get_lines(buf, finish - 1, finish, false)[1] or ""
  -- end at the end of the last line, and grow with lines appended to the cell
  local id = vim.api.nvim_buf_set_extmark(buf, RANGE_NS, start - 1, 0, {
    end_row = finish - 1,
    end_col = #last_line,
    end_right_gravity = true,
  })
  range_hl[buf][id] = FRESH_HL
  render_signs(buf)
end

local function clear_marks(buf)
  vim.api.nvim_buf_clear_namespace(buf, RANGE_NS, 0, -1)
  vim.api.nvim_buf_clear_namespace(buf, SIGN_NS, 0, -1)
  if range_hl[buf] then
    range_hl[buf] = {}
  end
  -- snacks' statuscolumn caches signs for its refresh interval (50ms), and
  -- nothing else redraws the gutter after a deinit
  vim.defer_fn(function()
    vim.cmd("redraw!")
  end, 100)
end

local function is_output_open()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "molten_output" then
      return true
    end
  end
  return false
end

-- With the default "open_then_enter", the first call opens the float and the second enters it
local function enter_output()
  vim.cmd("noautocmd MoltenEnterOutput")
  if vim.bo.filetype ~= "molten_output" then
    vim.cmd("noautocmd MoltenEnterOutput")
  end
end

-- Workaround for molten-nvim#321: since the snacks commit, molten never auto-opens
-- the float for a finished cell. Open it ourselves when the cursor enters a run range.
local last_entered_range = nil
local function open_output_on_enter()
  local buf = vim.api.nvim_get_current_buf()
  if not range_hl[buf] then
    return
  end
  local row = vim.fn.line(".") - 1
  local range = find_ranges_in_rows(buf, row, row)[1]
  local id = range and range[1]
  if id == last_entered_range then
    return
  end
  last_entered_range = id
  if id then
    vim.schedule(function()
      if vim.api.nvim_get_current_buf() == buf and not is_output_open() then
        vim.cmd("noautocmd MoltenEnterOutput")
      end
    end)
  end
end

local function run_cell()
  local start, finish = get_cell_range()
  vim.fn.MoltenEvaluateRange(start, finish)
  mark_ran(start, finish)
  return finish
end

local function run_line()
  vim.cmd("MoltenEvaluateLine")
  local line = vim.fn.line(".")
  mark_ran(line, line)
end

local function run_visual()
  local start, finish = vim.fn.line("v"), vim.fn.line(".")
  if start > finish then
    start, finish = finish, start
  end
  vim.cmd("normal! \27") -- leave visual mode so '< and '> are set
  vim.cmd("MoltenEvaluateVisual")
  mark_ran(start, finish)
  vim.cmd("normal! gv")
end

local function rerun_cell()
  vim.cmd("MoltenReevaluateCell")
  local buf = vim.api.nvim_get_current_buf()
  if range_hl[buf] then
    local row = vim.fn.line(".") - 1
    set_ranges_hl(buf, row, row, FRESH_HL)
  end
end

local function run_cell_and_move()
  local finish = run_cell()
  vim.fn.cursor(math.min(finish + 2, vim.fn.line("$")), 1)
end

return {
  {
    "benlubas/molten-nvim",
    version = false, -- snacks image provider is unreleased (see top of file)
    ft = "python",
    build = ":UpdateRemotePlugins",
    init = function()
      vim.g.molten_image_provider = "snacks.nvim"
      vim.g.molten_output_win_max_height = 20
    end,
    config = function()
      vim.api.nvim_create_autocmd("CursorMoved", {
        pattern = "*.py",
        desc = "Open molten output when entering a cell that has run",
        callback = open_output_on_enter,
      })
      vim.api.nvim_create_autocmd("User", {
        pattern = "MoltenDeinitPost",
        desc = "Clear run marks when the kernel stops",
        callback = function(ev)
          clear_marks(ev.buf)
        end,
      })
    end,
    keys = {
      { "<localleader>mi", ":MoltenInit<CR>", ft = "python", silent = true, desc = "Initialize the plugin" },
      { "<localleader>e", ":MoltenEvaluateOperator<CR>", ft = "python", silent = true, desc = "Run operator selection" },
      { "<localleader>rl", run_line, ft = "python", desc = "Evaluate line" },
      { "<localleader>rr", rerun_cell, ft = "python", desc = "Re-evaluate cell" },
      { "<localleader>r", run_visual, mode = "v", ft = "python", desc = "Evaluate visual selection" },
      { "<localleader>rc", run_cell, ft = "python", desc = "Run # %% cell" },
      { "<localleader>rn", run_cell_and_move, ft = "python", desc = "Run # %% cell and move to next" },
      -- ]h/[h are taken by gitsigns hunks
      { "]x", function() vim.fn.search(CELL_MARKER, "W") end, ft = "python", desc = "Next # %% cell" },
      { "[x", function() vim.fn.search(CELL_MARKER, "bW") end, ft = "python", desc = "Previous # %% cell" },
      { "<localleader>os", enter_output, ft = "python", desc = "Show/enter output" },
      { "<localleader>oh", ":MoltenHideOutput<CR>", ft = "python", silent = true, desc = "Hide output" },
    },
  },
}
