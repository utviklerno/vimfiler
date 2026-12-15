# vimfiler

A small Neovim plugin that shows your current directory as a collapsible
folder tree, with a flat list of open buffers above it.

Built for Neovim's native `vim.pack.add` plugin system (0.11+).

## Features

- **File tree** of the git project root (or `:pwd`), folders collapsed by
  default.
- **Open buffers** listed flat above the tree — filename on the first line,
  dimmed path on the second, with number shortcuts (`1`–`9`) to jump.
- **Reveal on open** — when you open a file (e.g. from a dashboard), the tree
  expands to and highlights it.
- **Nerd Font icons** — file-type icons (via `nvim-web-devicons`) and folder
  icons. Requires a Nerd Font in your terminal.

## Setup

```lua
vim.pack.add({
  { src = "https://github.com/utviklerno/vimfiler" },
  -- Optional: enables file-type icons (recommended)
  "https://github.com/nvim-tree/nvim-web-devicons",
})

-- Optional configuration (all values shown are the defaults)
require("vimfiler").setup({
  width = 30,
  position = "left",   -- "left" | "right"
  root = "git",        -- "git" | "cwd"
  show_hidden = true,
  respect_gitignore = false,
  max_buffer_jumps = 9,
  buffer_jump_prefix = "<leader>", -- global prefix for buffer jumps
  buffer_focus_key = "<leader>b",  -- focus the buffer list
})

-- Toggle the sidebar
vim.keymap.set("n", "-", function() require("vimfiler").toggle() end, { desc = "Toggle vimfiler" })
```

## Usage

| Key | Action |
|-----|--------|
| `-` | Toggle the sidebar |
| `<Enter>` | Toggle folder / open file / jump to buffer |
| `<S-Enter>` | Make the folder under the cursor the new root (cd into it) |
| `..` (then `<Enter>`) | Navigate up to the parent directory |
| `Up` / `Down` (or `j` / `k`) | Navigate (buffers move 2 lines at a time, both highlighted) |
| `1`–`9` | Jump to buffer N (while the sidebar is focused) |
| `R` | Re-scan the tree |
| `h` / `H` | Toggle hidden (dot) files |
| `q` | Close the sidebar |

Global keymaps (set by `setup()`):

| Key | Action |
|-----|--------|
| `<leader>1`–`<leader>9` | Jump to buffer N from anywhere |
| `<leader>b` | Toggle focus between the sidebar and the editor |
| `<leader><Left>` | Focus the sidebar |
| `<leader><Right>` | Focus the editor |

The active buffer is highlighted in the buffer list with a subtle dark
background (`VimfilerActive` highlight group). Override it to taste:

```lua
vim.api.nvim_set_hl(0, "VimfilerActive", { bg = "#2b2b2b" })
```

## Commands

- `:Vimfiler` — toggle
- `:VimfilerOpen` — open
- `:VimfilerClose` — close

See `:help vimfiler` for details.

## License

MIT
