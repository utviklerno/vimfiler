if vim.g.loaded_vimfiler then
  return
end
vim.g.loaded_vimfiler = 1

local augroup = vim.api.nvim_create_augroup("vimfiler", { clear = true })

--- Define (or re-apply after a colorscheme change) the plugin highlights.
local function define_highlights()
  -- Faint highlight used for the buffer path (second line of each entry).
  vim.api.nvim_set_hl(0, "VimfilerPath", { link = "Comment", default = true })
  -- Subtle background for the active buffer entry. Override to taste.
  vim.api.nvim_set_hl(0, "VimfilerActive", { bg = "#2b2b2b", default = true })
  -- Background for the entry under the cursor (spans both lines of a buffer).
  vim.api.nvim_set_hl(0, "VimfilerSelect", { bg = "#3d3d3d", default = true })
end

define_highlights()

vim.api.nvim_create_autocmd("ColorScheme", {
  group = augroup,
  callback = define_highlights,
})

vim.api.nvim_create_user_command("Vimfiler", function()
  require("vimfiler").toggle()
end, { desc = "Toggle vimfiler" })

vim.api.nvim_create_user_command("VimfilerOpen", function()
  require("vimfiler").open()
end, { desc = "Open vimfiler" })

vim.api.nvim_create_user_command("VimfilerClose", function()
  require("vimfiler").close()
end, { desc = "Close vimfiler" })

-- Track the active buffer and reveal the current file whenever the active
-- buffer changes (covers files opened from a dashboard such as alpha.nvim).
vim.api.nvim_create_autocmd("BufEnter", {
  group = augroup,
  callback = function()
    require("vimfiler").on_buf_enter()
  end,
})

-- Re-scan when the working directory changes.
vim.api.nvim_create_autocmd("DirChanged", {
  group = augroup,
  callback = function()
    require("vimfiler").invalidate()
  end,
})
