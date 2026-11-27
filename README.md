# lspeek.nvim

A small Neovim plugin to preview LSP definitions and type definitions in a stackable read-only floating window.

[preview vid](https://github.com/user-attachments/assets/eff58491-54f3-469c-b918-c52f59c60dd2)

### Plugin spec example

```lua
{
  "r4ppz/lspeek.nvim",
    -- defaults:
  opts = {
    window = {
      width = 70,
      height = 15,
      border = "single", -- double | rounded | solid | shadow

      -- Window-local options applied to the preview window.
      win_opts = {
        signcolumn = "no",
        winbar = "",
        -- More examples:
        -- signcolumn = "yes",
        -- number = true,
        -- relativenumber = true,
      },
    },

    -- Limits the number of stacked preview windows.
    stack_limit = 10,

    -- LSP can return multiple definitions
    -- (e.g., overloaded functions or multiple clients).
    -- false = open vim.ui.select to pick one.
    -- true  = skip the picker and preview the first result.
    select_first = false,

    -- Keymaps available inside the preview window.
    keymaps = {
      close = "q",       -- close preview
      split = "<c-s>",   -- open target in horizontal split
      vsplit = "<c-v>",  -- open target in vertical split
      enter = "<CR>",    -- open target in current window
      tab = "<c-t>",     -- open target in new tab
      prev = "<c-p>",    -- go to previous preview
      next = "<c-n>",    -- go to next preview
      -- can also take an array of keys, e.g.:
      -- enter = { "<CR>", "o" },
      -- to disable:
      -- tab = false,
    },
  },

  keys = {
    {
      "gD",
      function()
        require("lspeek").peek_definition()
      end,
      desc = "Peek Definition (lspeek)",
    },
    {
      "gT",
      function()
        require("lspeek").peek_type_definition()
      end,
      desc = "Peek Type Definition (lspeek)",
    },
  },
}
```

### Features

- Stack multiple preview windows.
- Navigate between stacked previews.
- Preview definitions and type definitions in a _read-only_ floating window.
- Open the target in a split, vsplit, tab, or current window.
- Combines results from all attached LSP clients.
- Won't reopen a preview if you're already at the target location.
- Saves your cursor position (`'`) before jumping.

### API

```lua
require("lspeek").setup(opts)               -- Initialize with options
require("lspeek").peek_definition()         -- Preview definition at cursor
require("lspeek").peek_type_definition()    -- Preview type definition at cursor
require("lspeek").close_all()               -- Close all open previews
```

### User Commands

```
:LSPeekDef
:LSPeekTypeDef
```

---

> Found a bug or have an idea? Open an [issue](https://github.com/r4ppz/lspeek.nvim/issues/new) or [PR](https://github.com/r4ppz/lspeek.nvim/pulls). Contributions welcome!

---

_Inspired by [lspsaga's peek definition](https://nvimdev.github.io/lspsaga/definition/)._

If you're looking for similar functionality with many more features, check out these plugins:

- [goto-preview](https://github.com/rmagatti/goto-preview)
- [overlook.nvim](https://github.com/WilliamHsieh/overlook.nvim)
- [lspsaga](https://github.com/nvimdev/lspsaga.nvim)
- [glance.nvim](https://github.com/DNLHC/glance.nvim)
