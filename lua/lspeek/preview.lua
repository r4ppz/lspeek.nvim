local config = require("lspeek.config")
local util = require("lspeek.util")

local M = {}

---@class lspeek.Preview.Pos
---@field line integer
---@field character integer

---@class lspeek.Preview.Target
---@field buf integer
---@field pos lspeek.Preview.Pos
---@field filename string
---@field full_path string
---@field uri string
---@field offset_encoding string

---@class lspeek.Preview
---@field target lspeek.Preview.Target
---@field source_win integer
---@field win? integer
---@field _winclosed_au? integer
---@field _closed? boolean
local Preview = {}
Preview.__index = Preview

---@type lspeek.Preview[]
local stack = {}

---@class lspeek.Preview.SavedBufOpts
---@field modifiable boolean
---@field readonly boolean

---Original buffer options saved while a buffer is previewed.
---@type table<integer, lspeek.Preview.SavedBufOpts>
local saved_buf_opts = {}

-- Private helpers

---Check if a buffer is already open in any preview window.
---@param buf integer
---@return boolean
local function is_buffer_in_previews(buf)
  for _, preview in ipairs(stack) do
    if preview.target.buf == buf then
      return true
    end
  end
  return false
end

---Open the target file in a split/vsplit/tab/edit and position the cursor.
---@param operation "vsplit"|"split"|"tab"|"edit"
---@param preview lspeek.Preview
local function jump_to_target(operation, preview)
  local target = preview.target

  if operation == "vsplit" or operation == "split" then
    vim.cmd(operation .. " " .. vim.fn.fnameescape(target.full_path))
  elseif operation == "tab" then
    vim.cmd("tabedit " .. vim.fn.fnameescape(target.full_path))
  elseif operation == "edit" then
    if vim.api.nvim_buf_get_name(0) ~= target.full_path then
      vim.cmd("edit " .. vim.fn.fnameescape(target.full_path))
    end
  end

  pcall(
    vim.api.nvim_win_set_cursor,
    vim.api.nvim_get_current_win(),
    util.lsp_pos_to_vim_cursor(target.pos, vim.api.nvim_get_current_buf(), target.offset_encoding)
  )
end

---Normalize a configured keymap value into a list of keys.
---@param value lspeek.Config.KeymapValue
---@return string[]
local function keys(value)
  if type(value) == "string" then
    return { value }
  end
  return type(value) == "table" and value or {}
end

-- Public API

-- Construction and stack

---Create a preview instance from a target descriptor (not yet opened).
---@param target lspeek.Preview.Target
---@param source_win integer
---@return lspeek.Preview
function M.new(target, source_win)
  return setmetatable({ target = target, source_win = source_win }, Preview)
end

---Push a preview instance onto the stack.
---@param instance lspeek.Preview
function M.push(instance)
  table.insert(stack, instance)
end

---Number of currently stacked previews.
---@return integer
function M.stack_size()
  return #stack
end

-- Lookup

---Find the preview whose window handle matches.
---@param win integer?
---@return lspeek.Preview?
function M.get_by_win(win)
  for _, preview in ipairs(stack) do
    if preview.win == win then
      return preview
    end
  end
  return nil
end

---Resolve the source window, inheriting it when peeking from a preview.
---@param win integer
---@return integer
function M.resolve_source_win(win)
  local preview = M.get_by_win(win)
  return preview and preview.source_win or win
end

-- Target buffer locking

---Lock a target buffer read-only for previewing.
---@param buf integer
function M.lock_target_buf(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if saved_buf_opts[buf] == nil then
    saved_buf_opts[buf] = {
      modifiable = vim.bo[buf].modifiable,
      readonly = vim.bo[buf].readonly,
    }
  end
  vim.bo[buf].modifiable = false
end

---Unlock a target buffer, restoring the options it had before previewing.
---@param buf integer
---@return boolean true when no other live previews use the buffer
function M.unlock_target_buf(buf)
  if is_buffer_in_previews(buf) then
    return false
  end
  local orig = saved_buf_opts[buf]
  saved_buf_opts[buf] = nil
  if orig == nil or not vim.api.nvim_buf_is_valid(buf) then
    return true
  end
  vim.bo[buf].modifiable = orig.modifiable
  vim.bo[buf].readonly = orig.readonly
  return true
end

-- Keymaps

---Set keymaps on the preview buffer for close/split/vsplit/tab/enter/prev/next.
---@param buf integer
function M.set_keymaps(buf)
  local map_opts = { buffer = buf, silent = true, nowait = true }

  local actions = {
    close = function(preview)
      preview:close()
    end,
    vsplit = function(preview)
      preview:open_target("vsplit")
    end,
    split = function(preview)
      preview:open_target("split")
    end,
    tab = function(preview)
      preview:open_target("tab")
    end,
    enter = function(preview)
      preview:open_target("edit")
    end,
    prev = function(preview)
      preview:navigate(-1)
    end,
    next = function(preview)
      preview:navigate(1)
    end,
  }

  local configured = config.options.keymaps or {}

  for action, fn in pairs(actions) do
    for _, key in ipairs(keys(configured[action])) do
      vim.keymap.set("n", key, function()
        local preview = M.get_by_win(vim.api.nvim_get_current_win())
        if preview then
          fn(preview)
        end
      end, map_opts)
    end
  end
end

---Remove all configured preview keymaps from a buffer.
---@param buf integer
function M.delete_keymaps(buf)
  for _, value in pairs(config.options.keymaps or {}) do
    for _, key in ipairs(keys(value)) do
      pcall(vim.keymap.del, "n", key, { buffer = buf })
    end
  end
end

---Close all stacked previews, suppressing WinClosed events to avoid recursion.
function M.close_all()
  local saved_eventignore = vim.go.eventignore
  vim.opt.eventignore:append("WinClosed")

  local ok, err = pcall(function()
    while #stack > 0 do
      pcall(stack[#stack].close, stack[#stack])
    end
  end)

  -- Restore the user's exact original value.
  vim.go.eventignore = saved_eventignore

  if not ok then
    error(err, 0)
  end
end

-- Instance methods

---Focus the source window if it is still valid.
---@return boolean
function Preview:focus_source_win()
  if not self.source_win or not vim.api.nvim_win_is_valid(self.source_win) then
    return false
  end
  vim.api.nvim_set_current_win(self.source_win)
  return true
end

---Register a WinClosed autocmd to auto-close the preview when the window is closed.
function Preview:register_autocmd()
  local win = self.win
  self._winclosed_au = vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(win),
    once = true,
    callback = function()
      local preview = M.get_by_win(win)
      if preview then
        preview:close()
      end
    end,
  })
end

---Close this preview, cleanups and restore focus.
function Preview:close()
  if self._closed then
    return
  end
  self._closed = true

  local closed_current = self.win ~= nil and vim.api.nvim_get_current_win() == self.win

  if self.win and vim.api.nvim_win_is_valid(self.win) then
    local win = self.win
    self.win = nil
    pcall(vim.api.nvim_win_close, win, true)
  end

  for i, preview in ipairs(stack) do
    if preview == self then
      table.remove(stack, i)
      break
    end
  end

  if self._winclosed_au then
    pcall(vim.api.nvim_del_autocmd, self._winclosed_au)
    self._winclosed_au = nil
  end

  local last = M.unlock_target_buf(self.target.buf)

  if last and vim.api.nvim_buf_is_valid(self.target.buf) then
    M.delete_keymaps(self.target.buf)
  end

  if not closed_current then
    return
  end

  if #stack > 0 then
    local top = stack[#stack]
    if top.win and vim.api.nvim_win_is_valid(top.win) then
      vim.api.nvim_set_current_win(top.win)
    end
  else
    self:focus_source_win()
  end
end

---Navigate between stacked previews.
---@param direction integer  -1 for previous, 1 for next
function Preview:navigate(direction)
  local cur_win = vim.api.nvim_get_current_win()

  for i, preview in ipairs(stack) do
    if preview.win == cur_win then
      local next_idx = ((i - 1 + direction) % #stack) + 1
      local target = stack[next_idx]

      if target and target.win and vim.api.nvim_win_is_valid(target.win) then
        vim.api.nvim_set_current_win(target.win)
      end
      return
    end
  end
end

---Close previews and jump to the target from the source window.
---@param operation "vsplit"|"split"|"tab"|"edit"
function Preview:open_target(operation)
  M.close_all()
  -- Focus explicitly.
  -- This might be redundant, but eh whatever.
  self:focus_source_win()
  jump_to_target(operation, self)
end

return M
