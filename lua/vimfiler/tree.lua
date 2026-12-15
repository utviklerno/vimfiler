--- File-tree scanning and rendering (lazy: only lists directories on demand).
local M = {}

local config = require("vimfiler.config")

local devicons
do
  local ok, mod = pcall(require, "nvim-web-devicons")
  if ok then
    devicons = mod
  end
end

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

--- List the immediate children of a directory (sorted, directories first).
---@param dir string
---@return { name: string, type: "dir" | "file" }[]
local function list_dir_entries(dir)
  local entries = {}
  local it = vim.fs.dir(dir)
  if it then
    for name, type in it do
      if name ~= "." and name ~= ".." then
        table.insert(entries, { name = name, type = type == "directory" and "dir" or "file" })
      end
    end
  end
  table.sort(entries, function(a, b)
    if a.type ~= b.type then
      return a.type == "dir"
    end
    return a.name:lower() < b.name:lower()
  end)
  return entries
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

--- Build sets of visible files and directories from a flat file list.
---@return { files: table<string, true>, dirs: table<string, true> }
local function build_visible_sets(files)
  local vfiles, vdirs = {}, {}
  for _, rel in ipairs(files) do
    vfiles[rel] = true
    local parts = {}
    for p in rel:gmatch("[^/]+") do
      table.insert(parts, p)
    end
    for i = 1, #parts - 1 do
      vdirs[table.concat(parts, "/", 1, i)] = true
    end
  end
  return { files = vfiles, dirs = vdirs }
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

--- Resolve the set of files/dirs that should be shown (gitignore-aware), or
--- `false` when no filtering applies (non-git, or respect_gitignore = false).
---@param state vimfiler.State
---@return { files: table<string, true>, dirs: table<string, true> } | false
function M.get_visible(state)
  if state.visible ~= nil then
    return state.visible
  end
  local cfg = config.get()
  if cfg.root == "git" and cfg.respect_gitignore then
    local root = M.get_root(state)
    local files = git_list_files(root)
    if files then
      local v = build_visible_sets(files)
      state.visible = v
      return v
    end
  end
  state.visible = false
  return false
end

---@param state vimfiler.State
function M.invalidate(state)
  state.root = nil
  state.visible = nil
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
  state.visible = nil
  state.expanded = {}
  return true
end

--- Change the tree root to the given directory (like `:cd`).
---@param state vimfiler.State
---@param dir string absolute directory path
function M.go_into(state, dir)
  state.root = dir
  state.visible = nil
  state.expanded = {}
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
  local root = M.get_root(state)
  local visible = M.get_visible(state)
  local lines, meta, path_to_line = {}, {}, {}

  local function walk(dir, relprefix, depth)
    for _, e in ipairs(list_dir_entries(dir)) do
      if cfg.show_hidden or e.name:sub(1, 1) ~= "." then
        local rel = relprefix == "" and e.name or relprefix .. "/" .. e.name
        local abspath = root .. "/" .. rel
        if e.type == "dir" then
          if not visible or visible.dirs[rel] then
            local icon = state.expanded[abspath] and cfg.icons.folder_open or cfg.icons.folder_closed
            table.insert(lines, string.rep("  ", depth) .. icon .. " " .. e.name)
            meta[#lines] = { type = "dir", path = abspath }
            path_to_line[abspath] = #lines
            if state.expanded[abspath] then
              walk(abspath, rel, depth + 1)
            end
          end
        else
          if not visible or visible.files[rel] then
            local icon = cfg.icons.file
            local icon_hl = nil
            if devicons then
              local dev_icon, dev_hl = devicons.get_icon(e.name, nil, { default = true })
              if dev_icon and dev_icon ~= "" then
                icon = dev_icon
                icon_hl = dev_hl
              end
            end
            local indent = string.rep("  ", depth)
            table.insert(lines, indent .. icon .. " " .. e.name)
            meta[#lines] = {
              type = "file",
              path = abspath,
              icon_start = #indent,
              icon_end = #indent + #icon,
              icon_hl = icon_hl,
            }
            path_to_line[abspath] = #lines
          end
        end
      end
    end
  end

  walk(root, "", 0)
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
    elseif m.type == "file" and m.icon_hl then
      vim.api.nvim_buf_add_highlight(bufnr, ns, m.icon_hl, i - 1, m.icon_start, m.icon_end)
    end
  end
end

return M
