--- Window and buffer management, keymaps, and rendering orchestration.
local M = {}

local config = require("vimfiler.config")
local state = require("vimfiler.state")
local tree = require("vimfiler.tree")
local buffers = require("vimfiler.buffers")

local function get_target_win()
  if state.prev_win and vim.api.nvim_win_is_valid(state.prev_win) then
    return state.prev_win
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if w ~= state.winid then
      return w
    end
  end
  return 0
end

function M.render()
  if not state.bufnr or not vim.api.nvim_buf_is_valid(state.bufnr) then
    return
  end
  local cfg = config.get()
  local buf_lines, buf_meta = buffers.render_section(state, cfg)
  local tree_lines, tree_meta, path_to_line = tree.render_section(state)

  local lines, meta = {}, {}
  for _, l in ipairs(buf_lines) do
    table.insert(lines, l)
  end
  for _, m in ipairs(buf_meta) do
    table.insert(meta, m)
  end

  if #buf_lines > 0 then
    table.insert(lines, "")
    table.insert(meta, { type = "sep" })
  end

  -- ".." entry to navigate up to the parent directory.
  table.insert(lines, cfg.icons.folder_closed .. " ..")
  table.insert(meta, { type = "parent" })

  local offset = #lines
  for _, l in ipairs(tree_lines) do
    table.insert(lines, l)
  end
  for _, m in ipairs(tree_meta) do
    table.insert(meta, m)
  end

  state.meta = meta
  state.path_to_line = {}
  for path, line in pairs(path_to_line) do
    state.path_to_line[path] = line + offset
  end

  -- Pad lines to the window width so full-width highlights (the active buffer
  -- background) stretch to the edge rather than stopping at the text.
  local width = (state.winid and vim.api.nvim_win_is_valid(state.winid))
      and vim.api.nvim_win_get_width(state.winid)
    or cfg.width
  for i, l in ipairs(lines) do
    local w = vim.fn.strdisplaywidth(l)
    if w < width then
      lines[i] = l .. string.rep(" ", width - w)
    end
  end

  vim.bo[state.bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(state.bufnr, 0, -1, false, lines)
  vim.bo[state.bufnr].modifiable = false

  tree.apply_highlights(state.bufnr, state.ns, meta, state.active_buf)

  local target = 1
  if state.current_file and state.path_to_line[state.current_file] then
    target = state.path_to_line[state.current_file]
  end
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    vim.api.nvim_win_set_cursor(state.winid, { target, 0 })
  end
end

function M.open_file(path)
  local win = get_target_win()
  if win == 0 then
    return
  end
  vim.api.nvim_set_current_win(win)
  vim.cmd("edit " .. vim.fn.fnameescape(path))
end

function M.jump_to_buffer(num)
  local list = buffers.list(state)
  local b = list[num]
  if not b then
    return
  end
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    -- Sidebar is open: open the buffer in the editor window.
    local win = get_target_win()
    if win == 0 then
      return
    end
    vim.api.nvim_set_current_win(win)
    vim.api.nvim_win_set_buf(win, b.bufnr)
  else
    -- Sidebar is closed: switch the current buffer directly.
    vim.api.nvim_set_current_buf(b.bufnr)
  end
end

function M.focus_buffers()
  local is_open = state.winid and vim.api.nvim_win_is_valid(state.winid)
  if not is_open then
    M.open()
    vim.api.nvim_set_current_win(state.winid)
    vim.api.nvim_win_set_cursor(state.winid, { 1, 0 })
    return
  end
  if vim.api.nvim_get_current_win() == state.winid then
    -- Already focused: jump back to the editor.
    local win = get_target_win()
    if win ~= 0 then
      vim.api.nvim_set_current_win(win)
    end
  else
    -- Focus the sidebar, preserving the cursor position.
    vim.api.nvim_set_current_win(state.winid)
  end
end

--- Open (if needed) and focus the sidebar.
function M.focus_sidebar()
  local is_open = state.winid and vim.api.nvim_win_is_valid(state.winid)
  if not is_open then
    M.open()
  else
    vim.api.nvim_set_current_win(state.winid)
  end
end

--- Focus the editor window (the window the sidebar split from).
function M.focus_editor()
  if not (state.winid and vim.api.nvim_win_is_valid(state.winid)) then
    return
  end
  local win = get_target_win()
  if win ~= 0 then
    vim.api.nvim_set_current_win(win)
  end
end

function M.on_enter()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local m = state.meta[line]
  if not m then
    return
  end
  if m.type == "dir" then
    state.toggle_expanded(m.path)
    M.render()
    local newline = state.path_to_line[m.path]
    if newline then
      vim.api.nvim_win_set_cursor(0, { newline, 0 })
    end
  elseif m.type == "file" then
    M.open_file(m.path)
  elseif m.type == "buf" then
    M.jump_to_buffer(m.num)
  elseif m.type == "parent" then
    if tree.go_up(state) then
      M.render()
    end
  end
end

--- Shift+Enter: make the folder under the cursor the new root (like `:cd`).
function M.on_shift_enter()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local m = state.meta[line]
  if not m then
    return
  end
  if m.type == "dir" then
    tree.go_into(state, m.path)
    M.render()
  elseif m.type == "file" then
    M.open_file(m.path)
  end
end

local function set_keymaps()
  local opts = { buffer = state.bufnr, nowait = true, silent = true }
  vim.keymap.set("n", "<CR>", function()
    M.on_enter()
  end, opts)
  vim.keymap.set("n", "<S-CR>", function()
    M.on_shift_enter()
  end, opts)
  vim.keymap.set("n", "q", function()
    require("vimfiler").close()
  end, opts)
  vim.keymap.set("n", "R", function()
    require("vimfiler").invalidate()
  end, opts)
  vim.keymap.set("n", "h", function()
    require("vimfiler").toggle_hidden()
  end, opts)
  vim.keymap.set("n", "H", function()
    require("vimfiler").toggle_hidden()
  end, opts)
  for i = 1, 9 do
    vim.keymap.set("n", tostring(i), function()
      M.jump_to_buffer(i)
    end, opts)
  end
end

function M.open()
  local cfg = config.get()
  state.ns = vim.api.nvim_create_namespace("vimfiler")

  local target_path = vim.api.nvim_buf_get_name(0)

  if not state.bufnr or not vim.api.nvim_buf_is_valid(state.bufnr) then
    state.bufnr = vim.api.nvim_create_buf(false, false)
    vim.api.nvim_buf_set_name(state.bufnr, "vimfiler://")
    vim.bo[state.bufnr].buftype = "nofile"
    vim.bo[state.bufnr].bufhidden = "hide"
    vim.bo[state.bufnr].swapfile = false
    vim.bo[state.bufnr].modifiable = false
    vim.bo[state.bufnr].filetype = "vimfiler"
  end

  state.prev_win = vim.api.nvim_get_current_win()

  if cfg.position == "right" then
    vim.cmd("rightbelow " .. cfg.width .. "vsplit")
  else
    vim.cmd("leftabove " .. cfg.width .. "vsplit")
  end
  state.winid = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(state.winid, state.bufnr)

  vim.wo[state.winid].number = false
  vim.wo[state.winid].relativenumber = false
  vim.wo[state.winid].cursorline = true
  vim.wo[state.winid].signcolumn = "no"
  vim.wo[state.winid].foldcolumn = "0"
  vim.wo[state.winid].winfixwidth = true
  vim.wo[state.winid].list = false

  set_keymaps()
  M.render()

  local root = tree.get_root(state)
  tree.reveal(state, root, target_path)
  if state.current_file then
    M.render()
  end
end

function M.close()
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    vim.api.nvim_win_close(state.winid, true)
  end
  state.winid = nil
end

return M
