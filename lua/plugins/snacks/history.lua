local M = {}
local history_limit = 20
local files_history = {}
local other_history = {}
local grep_history = {}

local grep_index = nil
function M.on_show(picker)
  local picker_name = picker.opts.source
  if picker_name == "grep" then
    grep_index = nil
  elseif picker_name == "files" then
    return
  else
    return
  end
end
function M.confirm(picker, _)
  local current_input = picker:filter().search or ""

  local history
  local picker_name = picker.opts.source
  if picker_name == "grep" then
    history = grep_history
  elseif picker_name == "files" then
    history = files_history
  else
    history = other_history
  end

  if history[#history] == current_input then
    picker:action("edit")
    return
  end

  table.insert(history, current_input)
  if #history > history_limit then
    local start_index = #history - (history_limit - 1)
    history = table.move(history, start_index, #history, 1)
    for i = (history_limit + 1), #history do
      history[i] = nil
    end
  end

  picker:action("edit")
end
function M.up(picker, _)
  local history
  local index
  local picker_name = picker.opts.source
  if picker_name == "grep" then
    history = grep_history
    if not grep_index then
      grep_index = #history
    elseif grep_index > 1 then
      grep_index = grep_index - 1
    end
    index = grep_index
  elseif picker_name == "files" then
    return
    -- history = files_history
  else
    return
    -- history = other_history
  end

  if not picker.input or not index or not history then
    return
  end

  picker.input:set("", history[index])
end
function M.down(picker, _)
  local history
  local index
  local picker_name = picker.opts.source
  if picker_name == "grep" then
    history = grep_history
    if not grep_index then
      return
    elseif grep_index < #history then
      grep_index = grep_index + 1
    elseif grep_index == #history then
      grep_index = nil
      picker.input:set("", "") -- туду: вовращать оригинальное значение?
    end
    index = grep_index
  elseif picker_name == "files" then
    return
    -- history = files_history
  else
    return
    -- history = other_history
  end

  if not picker.input or not index then
    return
  end

  picker.input:set("", history[index])
end
return M
