local M = {}

local RUN_OPTIONS = { "--config-file", "--restore", "--worktree" }

---Check if the standalone Rovo CLI is available
---@return boolean
function M.is_available()
  return vim.fn.executable("rovo") == 1
end

---Complete the interactive Rovo command and its first option
---@param arglead string Current argument being typed
---@param cmdline string Command line starting at rovo
---@param cursorpos integer Cursor position
---@return string[] Completion candidates
function M.get_command_completions(arglead, cmdline, cursorpos)
  local before = cmdline:sub(1, cursorpos - #arglead)
  if before:match("^rovo%s+$") then
    return vim.startswith("run", arglead) and { "run" } or {}
  end

  -- Later arguments may be option values or a free-form instruction.
  if not before:match("^rovo%s+run%s+$") then
    return {}
  end
  return vim.tbl_filter(function(option)
    return vim.startswith(option, arglead)
  end, RUN_OPTIONS)
end

return M
