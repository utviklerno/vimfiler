--- File-tree scanning and rendering.
local M = {}

local config = require("vimfiler.config")

---@return string? git top-level, or nil if not inside a repo.
local function git_root()
  local ok, out = pcall(vim.fn.systemlist, { "git", "rev-parse", "--show-toplevel" })
  if not ok or vim.v.shell_error ~= 0 then
    return nil
  end
  out = out or {}
  if #out == 0 or out[1] == "" then
    return nil
  end
  return vim.fn.resolve(out[1])
end

local function has_hidden_component(rel)
  for part in rel:gmatch("[^/]+") do
    if part:sub(1, 1) == "." then
      return true
    end
  end
  return false
end

---@param dir string
---@return { name: string, type: string }[]
local function list_dir_entries(dir)
  local entries = {}
  local it = vim.fs.dir(dir)
  if it then
    for name, type in it do
      if name ~= "." and name ~= ".." then
        table.insert(entries, { name = name, type = type })
      end
    end
  end
  return entries
end

--- Recursive filesystem scan (fallback for non-git roots).
---@return string[] relative paths
local function scan_files(root, show_hidden)
  local files = {}
  local function scan(dir, prefix)
    local entries = list_dir_entries(dir)
    table.sort(entries, function(a, b)
      return a.name < b.name
    end)
    for _, e in ipairs(entries) do
      if show_hidden or e.name:sub(1, 1) ~= "." then
        local rel = prefix == "" and e.name or prefix .. "/" .. e.name
        if e.type == "directory" then
          scan(dir .. "/" .. e.name, rel)
        else
          table.insert(files, rel)
        end
      end
    end
  end
  scan(root, "")
  return files
end

--- List files via git (respects .gitignore automatically).
---@return string[]? relative paths, or nil on failure.
local function git_list_files(root)
  local ok, out = pcall(vim.fn.systemlist, {
    "git",
    "-C",
    root,
    "ls-files",
    "--cached",
    "--others",
    "--exclude-standard",
  })
  if not ok or vim.v.shell_error ~= 0 then
    return nil
  end
  local files = {}
  for _, line in ipairs(out or {}) do
    if line ~= "" then
      table.insert(files, line)
    end
  end
  return files
end

local function list_files(root, cfg)
  if cfg.root == "git" then
    local files = git_list_files(root)
    if files then
      return files
    end
  end
  return scan_files(root, cfg.show_hidden)
end

---@param node table
---@param root string
---@param rel string
local function insert_path(node, root, rel)
  local parts = {}
  for part in rel:gmatch("[^/]+") do
    table.insert(parts, part)
  end
  local cur = node
  for i, part in ipairs(parts) do
    local child
    for _, c in ipairs(cur.children) do
      if c.name == part then
        child = c
        break
      end
    end
    if not child then
      child = {
        type = i == #parts and "file" or "dir",
        name = part,
        path = cur.path .. "/" .. part,
        children = {},
      }
      table.insert(cur.children, child)
    end
    cur = child
  end
end

local function sort_children(node)
  local dirs, files = {}, {}
  for _, c in ipairs(node.children) do
    if c.type == "dir" then
      table.insert(dirs, c)
    else
      table.insert(files, c)
    end
  end
  local cmp = function(a, b)
    return a.name:lower() < b.name:lower()
  end
  table.sort(dirs, cmp)
  table.sort(files, cmp)
  node.children = {}
  for _, d in ipairs(dirs) do
    table.insert(node.children, d)
    sort_children(d)
  end
  for _, f in ipairs(files) do
    table.insert(node.children, f)
  end
end

---@return table root node
local function build_tree(root, files, show_hidden)
  local node = { type = "dir", name = root, path = root, children = {} }
  for _, rel in ipairs(files) do
    if show_hidden or not has_hidden_component(rel) then
      insert_path(node, root, rel)
    end
  end
  sort_children(node)
  return node
end

---@param state vimfiler.State
---@return string root path
function M.get_root(state)
  if state.root then
    return state.root
  end
  local cfg = config.get()
  local root = nil
  if cfg.root == "git" then
    root = git_root()
  end
  if not root then
    root = vim.fn.getcwd()
  end
  state.root = root
  return root
end

---@param state vimfiler.State
function M.invalidate(state)
  state.root = nil
  state.files = nil
  state.tree = nil
end

--- Change the tree root to its parent directory.
---@param state vimfiler.State
---@return boolean true if the root changed
function M.go_up(state)
  local root = M.get_root(state)
  local parent = vim.fn.fnamemodify(root, ":h")
  if parent == "" or parent == root then
    return false
  end
  state.root = parent
  state.files = nil
  state.tree = nil
  state.expanded = {}
  return true
end

--- Change the tree root to the given directory (like `:cd`).
---@param state vimfiler.State
---@param dir string absolute directory path
function M.go_into(state, dir)
  state.root = dir
  state.files = nil
  state.tree = nil
  state.expanded = {}
end

---@param state vimfiler.State
---@return table root node
function M.get_tree(state)
  if state.tree then
    return state.tree
  end
  local root = M.get_root(state)
  local cfg = config.get()
  local files = list_files(root, cfg)
  state.files = files
  state.tree = build_tree(root, files, cfg.show_hidden)
  return state.tree
end

--- Expand ancestor folders and mark `file` as the current file.
---@param state vimfiler.State
---@param root string
---@param file string absolute path
function M.reveal(state, root, file)
  if file == "" then
    return
  end
  file = vim.fn.resolve(file)
  local rel
  if file == root then
    rel = ""
  elseif vim.startswith(file, root .. "/") then
    rel = file:sub(#root + 2)
  else
    return
  end
  local parts = {}
  for part in rel:gmatch("[^/]+") do
    table.insert(parts, part)
  end
  local acc = root
  for i = 1, #parts - 1 do
    acc = acc .. "/" .. parts[i]
    state.expanded[acc] = true
  end
  state.current_file = file
end

---@param state vimfiler.State
---@return string[], table, table<string, integer>
function M.render_section(state)
  local cfg = config.get()
  local node = M.get_tree(state)
  local lines, meta, path_to_line = {}, {}, {}
  local function walk(n, depth)
    for _, c in ipairs(n.children) do
      local icon
      if c.type == "dir" then
        icon = state.expanded[c.path] and cfg.icons.folder_open or cfg.icons.folder_closed
      else
        icon = cfg.icons.file
      end
      table.insert(lines, string.rep("  ", depth) .. icon .. " " .. c.name)
      meta[#lines] = { type = c.type, path = c.path }
      path_to_line[c.path] = #lines
      if c.type == "dir" and state.expanded[c.path] then
        walk(c, depth + 1)
      end
    end
  end
  walk(node, 0)
  return lines, meta, path_to_line
end

---@param bufnr integer
---@param ns integer
---@param meta table
---@param active_buf integer?
function M.apply_highlights(bufnr, ns, meta, active_buf)
  vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
  for i, m in ipairs(meta) do
    if m.type == "buf" or m.type == "buf_path" then
      if m.bufnr == active_buf then
        vim.api.nvim_buf_add_highlight(bufnr, ns, "VimfilerActive", i - 1, 0, -1)
      end
      if m.type == "buf_path" then
        vim.api.nvim_buf_add_highlight(bufnr, ns, "VimfilerPath", i - 1, 0, -1)
      end
    elseif m.type == "dir" or m.type == "parent" then
      vim.api.nvim_buf_add_highlight(bufnr, ns, "Directory", i - 1, 0, -1)
    end
  end
end

return M
