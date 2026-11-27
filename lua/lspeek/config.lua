---@class lspeek.Config.Window
---@field width integer
---@field height integer
---@field border string|string[]
---@field win_opts? table<string, any>

---A single key, a list of keys, or `false` to disable the action.
---@alias lspeek.Config.KeymapValue string|string[]|false

---@class lspeek.Config.Keymap
---@field close lspeek.Config.KeymapValue
---@field split lspeek.Config.KeymapValue
---@field vsplit lspeek.Config.KeymapValue
---@field enter lspeek.Config.KeymapValue
---@field tab lspeek.Config.KeymapValue
---@field prev lspeek.Config.KeymapValue
---@field next lspeek.Config.KeymapValue

---@class lspeek.Config
---@field window? lspeek.Config.Window
---@field keymaps? lspeek.Config.Keymap
---@field stack_limit? integer
---@field select_first? boolean

local M = {}

---@type lspeek.Config
M.defaults = {
  window = {
    width = 70,
    height = 15,
    border = "single",
    win_opts = {
      signcolumn = "no",
      winbar = "",
    },
  },

  stack_limit = 10,

  select_first = false,

  keymaps = {
    close = "q",
    split = "<c-s>",
    vsplit = "<c-v>",
    enter = "<CR>",
    tab = "<c-t>",
    prev = "<c-p>",
    next = "<c-n>",
  },
}

---@type lspeek.Config
M.options = vim.deepcopy(M.defaults)

---Set up lspeek with user options. Merges with defaults.
---@param user_opts? lspeek.Config
function M.setup(user_opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), user_opts or {})
end

return M
