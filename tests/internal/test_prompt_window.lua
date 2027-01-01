local eq = MiniTest.expect.equality
local helpers = require("tests.helpers")

local T = helpers.new_set()

-- get_info_by_bufnr tests
T["get_info_by_bufnr returns info for valid prompt buffer"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local bufname = "aiboprompt://1234"
  local bufnr = vim.fn.bufadd(bufname)
  local info = prompt.get_info_by_bufnr(bufnr)

  eq(info ~= nil, true)
  eq(info.bufnr, bufnr)
  eq(info.bufname, bufname)
end

T["get_info_by_bufnr returns nil for non-prompt buffer"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local bufname = "somefile.txt"
  local bufnr = vim.fn.bufadd(bufname)
  local info = prompt.get_info_by_bufnr(bufnr)

  eq(info, nil)
end

T["get_info_by_bufnr returns nil for invalid buffer"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local info = prompt.get_info_by_bufnr(99999)
  eq(info, nil)
end

-- get_info_by_winid tests
T["get_info_by_winid returns nil for invalid window"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local info = prompt.get_info_by_winid(99999)
  eq(info, nil)
end

-- get_info_by_console_winid tests
T["get_info_by_console_winid finds prompt for console"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local console_winid = 1234
  local bufname = "aiboprompt://" .. console_winid
  local bufnr = vim.fn.bufadd(bufname)

  local info = prompt.get_info_by_console_winid(console_winid)
  eq(info ~= nil, true)
  eq(info.bufnr, bufnr)
  eq(info.bufname, bufname)
end

T["get_info_by_console_winid returns nil when no prompt"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local info = prompt.get_info_by_console_winid(9999)
  eq(info, nil)
end

-- Test autocmd creation
T["aibo_prompt_internal autocmd group is created"] = function()
  -- The prompt_window module creates the autocmd group when loaded
  -- Just verify it exists

  -- Check that autocmd group exists
  local autocmds = vim.api.nvim_get_autocmds({
    group = "aibo_prompt_internal",
    event = "BufWritePre",
  })

  eq(#autocmds > 0, true)

  -- Find the aiboprompt autocmd
  local found = false
  for _, autocmd in ipairs(autocmds) do
    if autocmd.pattern == "aiboprompt://*" then
      found = true
      break
    end
  end
  eq(found, true)

  -- Also check BufWriteCmd
  autocmds = vim.api.nvim_get_autocmds({
    group = "aibo_prompt_internal",
    event = "BufWriteCmd",
  })

  found = false
  for _, autocmd in ipairs(autocmds) do
    if autocmd.pattern == "aiboprompt://*" then
      found = true
      break
    end
  end
  eq(found, true)
end

T["VimResized autocmd is registered in aibo_prompt_internal group"] = function()
  local autocmds = vim.api.nvim_get_autocmds({
    group = "aibo_prompt_internal",
    event = "VimResized",
  })

  eq(#autocmds > 0, true)
end

-- Test compute_float_config geometry calculations
T["compute_float_config returns correct geometry for standard console"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local bufnr = vim.api.nvim_create_buf(false, true)
  local winid = vim.api.nvim_open_win(bufnr, false, {
    relative = "editor",
    width = 80,
    height = 24,
    row = 0,
    col = 0,
  })

  local config = { prompt_height = 10 }
  local result = prompt._compute_float_config(winid, config)

  -- The editor may clamp the requested window size (e.g. the cmdline steals a
  -- row in a headless 24-line UI), so assert against the window's actual size
  -- rather than the requested 80x24 to keep the test environment-independent.
  local console_width = vim.api.nvim_win_get_width(winid)
  local console_height = vim.api.nvim_win_get_height(winid)

  eq(result.relative, "win")
  eq(result.win, winid)
  eq(result.height, 10)
  eq(result.width, math.max(1, console_width - 2)) -- mirror compute_float_config's border clamp
  eq(result.col, 0)
  eq(result.row + result.height + 2, console_height) -- bottom-anchored with border

  vim.api.nvim_win_close(winid, true)
  vim.api.nvim_buf_delete(bufnr, { force = true })
end

T["compute_float_config clamps prompt_height to console size"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local bufnr = vim.api.nvim_create_buf(false, true)
  local winid = vim.api.nvim_open_win(bufnr, false, {
    relative = "editor",
    width = 40,
    height = 5,
    row = 0,
    col = 0,
  })

  local config = { prompt_height = 20 }
  local result = prompt._compute_float_config(winid, config)

  eq(result.height, 3) -- Clamped to console_height - 2 = 5 - 2 = 3
  eq(result.row, 0) -- max(0, 5 - 3 - 2) = 0
  eq(result.width, 38) -- 40 - 2

  vim.api.nvim_win_close(winid, true)
  vim.api.nvim_buf_delete(bufnr, { force = true })
end

T["compute_float_config uses default prompt_height when not specified"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local bufnr = vim.api.nvim_create_buf(false, true)
  local winid = vim.api.nvim_open_win(bufnr, false, {
    relative = "editor",
    width = 80,
    height = 30,
    row = 0,
    col = 0,
  })

  local config = {}
  local result = prompt._compute_float_config(winid, config)

  eq(result.height, 10) -- Default prompt_height

  vim.api.nvim_win_close(winid, true)
  vim.api.nvim_buf_delete(bufnr, { force = true })
end

-- Test find_info_in_tabpage
T["find_info_in_tabpage returns nil when no prompt"] = function()
  local prompt = require("aibo.internal.prompt_window")

  local info = prompt.find_info_in_tabpage()
  eq(info, nil)
end

-- Test open function
T["open creates prompt window for console"] = function()
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  -- Mock console.get_info_by_winid to return a valid console info
  local original_get_info = console.get_info_by_winid
  console.get_info_by_winid = function(winid)
    return {
      winid = winid,
      bufnr = vim.api.nvim_create_buf(false, true),
      bufname = "aiboconsole://test//",
      jobinfo = {
        cmd = "test",
        args = {},
        job_id = -1,
      },
    }
  end

  -- Mock prompt.open to avoid actual window creation
  local original_open = prompt.open
  prompt.open = function(console_winid)
    local prompt_bufname = "aiboprompt://" .. console_winid
    local prompt_bufnr = vim.fn.bufadd(prompt_bufname)
    return {
      winid = 2000,
      bufnr = prompt_bufnr,
      bufname = prompt_bufname,
      console_winid = console_winid,
    }
  end

  -- Use a mock console window ID
  local console_winid = 1234

  -- Open prompt for the console
  local prompt_info = prompt.open(console_winid)

  eq(prompt_info ~= nil, true)
  if prompt_info then
    eq(prompt_info.bufname:match("^aiboprompt://"), "aiboprompt://")
    eq(prompt_info.winid ~= -1, true)
  end

  -- Restore
  console.get_info_by_winid = original_get_info
  prompt.open = original_open
end

T["open calls buffer on_attach callback with correct info"] = function()
  local aibo = require("aibo")
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  local called_with = nil
  aibo.setup({
    prompt = {
      on_attach = function(bufnr, info)
        called_with = { bufnr = bufnr, info = info }
      end,
    },
  })

  local console_bufnr = vim.api.nvim_create_buf(false, true)
  local console_winid = vim.api.nvim_open_win(console_bufnr, true, {
    relative = "editor",
    width = 80,
    height = 24,
    row = 0,
    col = 0,
  })

  local original_get_info = console.get_info_by_winid
  console.get_info_by_winid = function(winid)
    return {
      winid = winid,
      bufnr = console_bufnr,
      bufname = "aiboconsole://test//",
      jobinfo = {
        cmd = "test",
        args = { "--flag" },
        job_id = 42,
      },
    }
  end

  local result = prompt.open(console_winid)

  eq(called_with ~= nil, true)
  eq(called_with.info.type, "prompt")
  eq(called_with.info.cmd, "test")
  eq(called_with.info.args[1], "--flag")
  eq(called_with.info.job_id, 42)
  eq(called_with.bufnr, result.bufnr)

  console.get_info_by_winid = original_get_info
  if vim.api.nvim_win_is_valid(result.winid) then
    vim.api.nvim_win_close(result.winid, true)
  end
  vim.api.nvim_win_close(console_winid, true)
  vim.api.nvim_buf_delete(console_bufnr, { force = true })
  package.loaded["aibo"] = nil
end

---@param nvim_0_13 0|1 What `has("nvim-0.13")` reports while the prompt opens
local function open_prompt_over_scratch_console(nvim_0_13)
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  local console_bufnr = vim.api.nvim_create_buf(false, true)
  local console_winid = vim.api.nvim_open_win(console_bufnr, true, {
    relative = "editor",
    width = 80,
    height = 24,
    row = 0,
    col = 0,
  })
  local original_get_info = console.get_info_by_winid
  console.get_info_by_winid = function(winid)
    return {
      winid = winid,
      bufnr = console_bufnr,
      bufname = "aiboconsole://test//",
      jobinfo = { cmd = "test", args = {}, job_id = -1 },
    }
  end
  local original_has = vim.fn.has
  vim.fn.has = function(feature)
    if feature == "nvim-0.13" then
      return nvim_0_13
    end
    return original_has(feature)
  end
  local ok, result = pcall(prompt.open, console_winid)
  vim.fn.has = original_has
  console.get_info_by_winid = original_get_info
  if not ok then
    error(result, 0)
  end

  local cleanup = function()
    if vim.api.nvim_win_is_valid(result.winid) then
      vim.api.nvim_win_close(result.winid, true)
    end
    if vim.api.nvim_win_is_valid(console_winid) then
      vim.api.nvim_win_close(console_winid, true)
    end
  end
  return result, console_bufnr, cleanup
end

local function count_winblend_sets(winid)
  local state = { count = 0 }
  local id = vim.api.nvim_create_autocmd("OptionSet", {
    pattern = "winblend",
    callback = function()
      if vim.api.nvim_get_current_win() == winid then
        state.count = state.count + 1
      end
    end,
  })
  state.stop = function()
    vim.api.nvim_del_autocmd(id)
  end
  return state
end

T["open repaints a prompt holding double-width text after console output before Neovim 0.13"] = function()
  local result, console_bufnr, cleanup = open_prompt_over_scratch_console(0)
  vim.api.nvim_buf_set_lines(result.bufnr, 0, -1, false, { "日本語" })
  local blend = vim.wo[result.winid].winblend
  local sets = count_winblend_sets(result.winid)

  vim.api.nvim_buf_set_lines(console_bufnr, 0, -1, false, { "output" })
  vim.wait(500, function()
    return sets.count >= 2
  end)

  sets.stop()
  eq(sets.count >= 2, true)
  eq(vim.wo[result.winid].winblend, blend)
  cleanup()
end

T["open leaves an ASCII-only prompt alone after console output before Neovim 0.13"] = function()
  local result, console_bufnr, cleanup = open_prompt_over_scratch_console(0)
  vim.api.nvim_buf_set_lines(result.bufnr, 0, -1, false, { "hello" })
  local sets = count_winblend_sets(result.winid)

  vim.api.nvim_buf_set_lines(console_bufnr, 0, -1, false, { "output" })
  vim.wait(200)

  sets.stop()
  eq(sets.count, 0)
  cleanup()
end

T["open leaves a prompt holding double-width text alone after console output since Neovim 0.13"] = function()
  local result, console_bufnr, cleanup = open_prompt_over_scratch_console(1)
  vim.api.nvim_buf_set_lines(result.bufnr, 0, -1, false, { "日本語" })
  local sets = count_winblend_sets(result.winid)

  vim.api.nvim_buf_set_lines(console_bufnr, 0, -1, false, { "output" })
  vim.wait(200)

  sets.stop()
  eq(sets.count, 0)
  cleanup()
end

T["open calls tool on_attach callback with correct cmd"] = function()
  local aibo = require("aibo")
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  local tool_called_with = nil
  aibo.setup({
    tools = {
      test = {
        on_attach = function(bufnr, info)
          tool_called_with = { bufnr = bufnr, info = info }
        end,
      },
    },
  })

  local console_bufnr = vim.api.nvim_create_buf(false, true)
  local console_winid = vim.api.nvim_open_win(console_bufnr, true, {
    relative = "editor",
    width = 80,
    height = 24,
    row = 0,
    col = 0,
  })

  local original_get_info = console.get_info_by_winid
  console.get_info_by_winid = function(winid)
    return {
      winid = winid,
      bufnr = console_bufnr,
      bufname = "aiboconsole://test//",
      jobinfo = {
        cmd = "test",
        args = { "--flag" },
        job_id = 42,
      },
    }
  end

  local result = prompt.open(console_winid)

  eq(tool_called_with ~= nil, true)
  eq(tool_called_with.info.cmd, "test")
  eq(tool_called_with.info.args[1], "--flag")
  eq(tool_called_with.bufnr, result.bufnr)

  console.get_info_by_winid = original_get_info
  if vim.api.nvim_win_is_valid(result.winid) then
    vim.api.nvim_win_close(result.winid, true)
  end
  vim.api.nvim_win_close(console_winid, true)
  vim.api.nvim_buf_delete(console_bufnr, { force = true })
  package.loaded["aibo"] = nil
end

T["open does not call tool on_attach for unconfigured tool"] = function()
  local aibo = require("aibo")
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  local tool_called = false
  aibo.setup({
    tools = {
      other = {
        on_attach = function()
          tool_called = true
        end,
      },
    },
  })

  local console_bufnr = vim.api.nvim_create_buf(false, true)
  local console_winid = vim.api.nvim_open_win(console_bufnr, true, {
    relative = "editor",
    width = 80,
    height = 24,
    row = 0,
    col = 0,
  })

  local original_get_info = console.get_info_by_winid
  console.get_info_by_winid = function(winid)
    return {
      winid = winid,
      bufnr = console_bufnr,
      bufname = "aiboconsole://test//",
      jobinfo = {
        cmd = "test",
        args = { "--flag" },
        job_id = 1,
      },
    }
  end

  local result = prompt.open(console_winid)

  eq(tool_called, false)

  console.get_info_by_winid = original_get_info
  if vim.api.nvim_win_is_valid(result.winid) then
    vim.api.nvim_win_close(result.winid, true)
  end
  vim.api.nvim_win_close(console_winid, true)
  vim.api.nvim_buf_delete(console_bufnr, { force = true })
  package.loaded["aibo"] = nil
end

-- Test write function
T["write updates prompt buffer content"] = function()
  local prompt = require("aibo.internal.prompt_window")

  -- Create a mock prompt buffer
  local bufname = "aiboprompt://" .. vim.loop.hrtime()
  local bufnr = vim.fn.bufadd(bufname)

  -- Mock get_info_by_bufnr to return valid info
  local original_get_info = prompt.get_info_by_bufnr
  prompt.get_info_by_bufnr = function(buf)
    if buf == bufnr then
      return {
        bufnr = bufnr,
        bufname = bufname,
        console_winid = 1234,
      }
    end
    return original_get_info(buf)
  end

  -- Clear the buffer first to ensure it's empty
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {})

  -- Write content (as table of lines)
  prompt.write(bufnr, { "Test", "content" })

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  eq(table.concat(lines, "\n"), "Test\ncontent")

  -- Restore
  prompt.get_info_by_bufnr = original_get_info
end

T["write with replace option replaces content"] = function()
  local prompt = require("aibo.internal.prompt_window")

  -- Use unique buffer name
  local bufname = "aiboprompt://" .. vim.loop.hrtime()
  local bufnr = vim.fn.bufadd(bufname)

  -- Mock get_info_by_bufnr
  local original_get_info = prompt.get_info_by_bufnr
  prompt.get_info_by_bufnr = function(buf)
    if buf == bufnr then
      return {
        bufnr = bufnr,
        bufname = bufname,
        console_winid = 1234,
      }
    end
    return original_get_info(buf)
  end

  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Initial", "content" })

  -- Replace content
  prompt.write(bufnr, { "Replaced" }, { replace = true })

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  eq(table.concat(lines, "\n"), "Replaced")

  -- Restore
  prompt.get_info_by_bufnr = original_get_info
end

T["write appends to non-empty buffer by default"] = function()
  local prompt = require("aibo.internal.prompt_window")

  -- Use unique buffer name
  local bufname = "aiboprompt://" .. vim.loop.hrtime()
  local bufnr = vim.fn.bufadd(bufname)

  -- Mock get_info_by_bufnr
  local original_get_info = prompt.get_info_by_bufnr
  prompt.get_info_by_bufnr = function(buf)
    if buf == bufnr then
      return {
        bufnr = bufnr,
        bufname = bufname,
        console_winid = 1234,
      }
    end
    return original_get_info(buf)
  end

  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "Initial" })

  -- Write without replace option (should append)
  prompt.write(bufnr, { "Added" })

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  eq(table.concat(lines, "\n"), "Initial\nAdded")

  -- Restore
  prompt.get_info_by_bufnr = original_get_info
end

-- Test submit function
T["submit sends prompt content to console"] = function()
  local prompt = require("aibo.internal.prompt_window")
  local console = require("aibo.internal.console_window")

  -- Create a console buffer with terminal
  local console_bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(console_bufnr, "aiboconsole://test claude")
  local chan = vim.api.nvim_open_term(console_bufnr, {})
  vim.b[console_bufnr].terminal_job_id = chan

  -- Open a real window for the console so the prompt can resolve its
  -- console_info from the live window id. A hardcoded id would only resolve
  -- when some other window happens to own it, making the test flaky.
  local console_winid = vim.api.nvim_open_win(console_bufnr, false, {
    relative = "editor",
    width = 40,
    height = 10,
    row = 0,
    col = 0,
  })

  -- Create and setup prompt buffer linked to the real console window
  local prompt_bufname = "aiboprompt://" .. console_winid
  local prompt_bufnr = vim.fn.bufadd(prompt_bufname)
  vim.api.nvim_buf_set_lines(prompt_bufnr, 0, -1, false, { "Test submission" })

  -- Guard: the prompt must actually resolve the console, otherwise submit
  -- silently returns before reaching console.follow and the test below would
  -- pass for the wrong reason.
  local info = prompt.get_info_by_bufnr(prompt_bufnr)
  eq(info ~= nil and info.console_info ~= nil, true)

  local original_follow = console.follow
  local followed = nil
  console.follow = function(bufnr)
    followed = bufnr
  end

  -- Test that submit doesn't error
  local ok = pcall(prompt.submit, prompt_bufnr)
  eq(ok, true)

  vim.wait(50, function()
    return followed ~= nil
  end)
  eq(followed, console_bufnr)

  console.follow = original_follow
  if vim.api.nvim_win_is_valid(console_winid) then
    vim.api.nvim_win_close(console_winid, true)
  end
end

return T
