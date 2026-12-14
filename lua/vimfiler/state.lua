---@class vimfiler.State
local M = {}

--- Buffer and window handles.
M.bufnr = nil
M.winid = nil
M.prev_win = nil
M.ns = nil

--- Expanded folders (absolute path -> true).
M.expanded = {}
--- Absolute path of the file to reveal/highlight.
M.current_file = nil
--- The buffer currently active in the editor window (for the highlight).
M.active_buf = nil

--- Cached scan results (invalidated on `:cd` / refresh).
M.root = nil
M.files = nil
M.tree = nil

--- Per-line metadata and path -> line lookup for the current render.
M.meta = {}
M.path_to_line = {}

---@param path string
function M.toggle_expanded(path)
  if M.expanded[path] then
    M.expanded[path] = nil
  else
    M.expanded[path] = true
  end
end

return M
