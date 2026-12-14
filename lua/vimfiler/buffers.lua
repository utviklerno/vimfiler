--- Open-buffer listing (the flat section above the tree).
local M = {}

---@param state vimfiler.State
---@return { bufnr: integer, name: string, path: string }[]
function M.list(state)
  local result = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if state.bufnr ~= info.bufnr then
      local full = info.name
      if full == "" then
        full = "[No Name]"
      end
      local name = vim.fn.fnamemodify(full, ":t")
      if name == "" then
        name = full
      end
      table.insert(result, {
        bufnr = info.bufnr,
        name = name,
        path = vim.fn.fnamemodify(full, ":~:."),
      })
    end
  end
  return result
end

---@param state vimfiler.State
---@param cfg vimfiler.Config
---@return string[], table
function M.render_section(state, cfg)
  local list = M.list(state)
  local lines, meta = {}, {}
  for i, b in ipairs(list) do
    local num = i <= cfg.max_buffer_jumps and tostring(i) or " "
    table.insert(lines, string.format("%2s %s", num, b.name))
    meta[#lines] = { type = "buf", num = i, bufnr = b.bufnr }
    table.insert(lines, "   " .. b.path)
    meta[#lines] = { type = "buf_path", num = i, bufnr = b.bufnr }
  end
  return lines, meta
end

return M
