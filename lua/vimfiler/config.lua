---@class vimfiler.Config
---@field width integer Sidebar width in columns.
---@field position "left" | "right" Which side the sidebar opens on.
---@field root "git" | "cwd" Tree root: git project root or the current working directory.
---@field show_hidden boolean Show dotfiles.
---@field respect_gitignore boolean Respect .gitignore (only relevant when `root = "git"`).
---@field max_buffer_jumps integer Number of open buffers that get a single-key jump (1..N).
---@field buffer_jump_prefix string Global key prefix for buffer jumps (e.g. "<leader>"), "" to disable.
---@field buffer_focus_key string Global key to focus the buffer list (e.g. "<leader>b"), "" to disable.
---@field focus_sidebar_key string Global key to focus the sidebar (e.g. "<leader><Left>"), "" to disable.
---@field focus_editor_key string Global key to focus the editor (e.g. "<leader><Right>"), "" to disable.
---@field icons table Folder/file icons.

local M = {}

local defaults = {
  width = 30,
  position = "left",
  root = "git",
  show_hidden = false,
  respect_gitignore = false,
  max_buffer_jumps = 9,
  buffer_jump_prefix = "<leader>",
  buffer_focus_key = "<leader>b",
  focus_sidebar_key = "<leader><Left>",
  focus_editor_key = "<leader><Right>",
  icons = {
    folder_closed = "▸",
    folder_open = "▹",
    file = " ",
  },
}

M.options = nil

---@param opts? vimfiler.Config
function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  return M.options
end

---@return vimfiler.Config
function M.get()
  if not M.options then
    M.options = vim.deepcopy(defaults)
  end
  return M.options
end

return M
