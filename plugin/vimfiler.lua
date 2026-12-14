if vim.g.loaded_vimfiler then
  return
end
vim.g.loaded_vimfiler = 1

-- Faint highlight used for the buffer path (second line of each entry).
vim.api.nvim_set_hl(0, "VimfilerPath", { link = "Comment", default = true })

local augroup = vim.api.nvim_create_augroup("vimfiler", { clear = true })

vim.api.nvim_create_user_command("Vimfiler", function()
  require("vimfiler").toggle()
end, { desc = "Toggle vimfiler" })

vim.api.nvim_create_user_command("VimfilerOpen", function()
  require("vimfiler").open()
end, { desc = "Open vimfiler" })

vim.api.nvim_create_user_command("VimfilerClose", function()
  require("vimfiler").close()
end, { desc = "Close vimfiler" })

-- Reveal the current file whenever the active buffer changes (covers files
-- opened from a dashboard such as alpha.nvim).
vim.api.nvim_create_autocmd("BufEnter", {
  group = augroup,
  callback = function()
    require("vimfiler").reveal_current()
  end,
})

-- Re-scan when the working directory changes.
vim.api.nvim_create_autocmd("DirChanged", {
  group = augroup,
  callback = function()
    require("vimfiler").invalidate()
  end,
})
