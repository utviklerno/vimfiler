local M = {}

local config = require("vimfiler.config")
local state = require("vimfiler.state")
local tree = require("vimfiler.tree")
local window = require("vimfiler.window")

---@type vimfiler.Config
M.config = config

--- Configure the plugin. Must be called before opening (or rely on defaults).
---@param opts? vimfiler.Config
function M.setup(opts)
  config.setup(opts)
  M.set_buffer_keymaps()
  return M
end

--- Create the global buffer jump / focus keymaps (from config).
function M.set_buffer_keymaps()
  local cfg = config.get()
  if cfg.buffer_jump_prefix and cfg.buffer_jump_prefix ~= "" then
    for i = 1, cfg.max_buffer_jumps do
      vim.keymap.set("n", cfg.buffer_jump_prefix .. i, function()
        window.jump_to_buffer(i)
      end, { desc = "Jump to buffer " .. i })
    end
  end
  if cfg.buffer_focus_key and cfg.buffer_focus_key ~= "" then
    vim.keymap.set("n", cfg.buffer_focus_key, function()
      M.focus_buffers()
    end, { desc = "Focus vimfiler buffer list" })
  end
  if cfg.focus_sidebar_key and cfg.focus_sidebar_key ~= "" then
    vim.keymap.set("n", cfg.focus_sidebar_key, function()
      M.focus_sidebar()
    end, { desc = "Focus vimfiler sidebar" })
  end
  if cfg.focus_editor_key and cfg.focus_editor_key ~= "" then
    vim.keymap.set("n", cfg.focus_editor_key, function()
      M.focus_editor()
    end, { desc = "Focus editor" })
  end
end

--- Toggle the sidebar.
function M.toggle()
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    M.close()
  else
    M.open()
  end
end

--- Open the sidebar.
function M.open()
  window.open()
end

--- Close the sidebar.
function M.close()
  window.close()
end

--- Re-scan the tree (root, files, structure) and re-render.
function M.invalidate()
  tree.invalidate(state)
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    window.render()
  end
end

--- Toggle showing hidden (dot) files.
function M.toggle_hidden()
  local cfg = config.get()
  cfg.show_hidden = not cfg.show_hidden
  tree.invalidate(state)
  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    window.render()
  end
end

--- Called on BufEnter: track the active buffer and reveal it in the tree.
function M.on_buf_enter()
  local bufnr = vim.api.nvim_get_current_buf()
  if bufnr == state.bufnr then
    return
  end
  state.active_buf = bufnr
  if not (state.winid and vim.api.nvim_win_is_valid(state.winid)) then
    return
  end
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path ~= "" then
    local root = tree.get_root(state)
    tree.reveal(state, root, path)
  end
  window.render()
end

--- Jump to the i-th open buffer.
---@param i integer
function M.jump_to_buffer(i)
  window.jump_to_buffer(i)
end

--- Open the sidebar (if needed) and focus the buffer list.
function M.focus_buffers()
  window.focus_buffers()
end

--- Open (if needed) and focus the sidebar.
function M.focus_sidebar()
  window.focus_sidebar()
end

--- Focus the editor window.
function M.focus_editor()
  window.focus_editor()
end

return M
