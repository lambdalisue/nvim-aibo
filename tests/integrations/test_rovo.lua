local eq = MiniTest.expect.equality
local helpers = require("tests.helpers")
local integration = require("aibo.internal.integration")

local function complete(line, rest)
  local arglead = line:match("%S*$")
  return require("aibo.command.aibo")._internal.complete(arglead, line .. (rest or ""), #line)
end

local executable = vim.fn.executable
local T = helpers.new_set({
  hooks = {
    post_case = function()
      vim.fn.executable = executable
    end,
  },
})

T["Rovo availability checks the standalone executable"] = function()
  vim.fn.executable = function(cmd)
    return cmd == "rovo" and 1 or 0
  end
  eq(integration.is_available("rovo"), true)

  vim.fn.executable = function(cmd)
    return cmd == "acli" and 1 or 0
  end
  eq(integration.is_available("rovo"), false)
end

T["Aibo completes rovo and the interactive run command"] = function()
  eq(complete("Aibo ro"), { "rovo" })
  eq(complete("Aibo rovo "), { "run" })
  eq(complete("Aibo -stay rovo ru"), { "run" })
  eq(complete("Aibo rovo acp "), {})
end

T["Rovo completes run options up to the cursor"] = function()
  eq(complete("Aibo rovo run "), { "--config-file", "--restore", "--worktree" })
  eq(complete("Aibo rovo run --re", " session-id"), { "--restore" })
  eq(complete("Aibo rovo run --w"), { "--worktree" })
  eq(complete("Aibo rovo run --x"), {})
end

T["Rovo does not suggest flags in option values or instructions"] = function()
  for _, suffix in ipairs({ "--config-file ", "--restore ", "--worktree ", "explain this " }) do
    eq(complete("Aibo rovo run " .. suffix), {})
  end
end

return T
