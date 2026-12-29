local M = {}

local key_utils = require("config.utils.keymaps")

function M.get_snacks_terminal_wins_by_cwd(target_cwd)
  local terminal_wins = {}
  local target_path = vim.fs.normalize(target_cwd)
  for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local bufnr = vim.api.nvim_win_get_buf(winid)
    if vim.bo[bufnr].filetype == "snacks_terminal" then
      local buf_name = vim.api.nvim_buf_get_name(bufnr)
      local term_cwd = buf_name:match("^term://(.*)//")
      if term_cwd then
        local normalized_term_cwd = vim.fs.normalize(term_cwd)
        if normalized_term_cwd == target_path then
          table.insert(terminal_wins, winid)
        end
      end
    end
  end

  return terminal_wins
end
function M.format_buffers(item, picker)
  local icon, hl = Snacks.util.icon(item.file, "file")
  local path = item.file or item.text
  local file = vim.fn.fnamemodify(path, ":t")
  local display_path = ""

  local diff_cwds = false
  local same_file_name = false
  local cwd = key_utils.GetCWD(path)
  local dir_name = cwd:match("^.*/([^/]+)$")

  for _, other in ipairs(picker:items()) do
    local other_path = other.file or other.text
    if path ~= other_path then
      local other_cwd = key_utils.GetCWD(other_path)
      local other_dir_name = other_cwd:match("^.*/([^/]+)$")
      if other_dir_name ~= dir_name then
        diff_cwds = true
      end

      if vim.fn.fnamemodify(other_path, ":t") == vim.fn.fnamemodify(path, ":t") then
        same_file_name = true
        break
      end
    end
  end

  if diff_cwds then
    display_path = dir_name
  end
  if same_file_name then
    display_path = vim.fn.fnamemodify(path, ":.:h")
  end

  local file_hl = "Normal"
  local is_modified = false

  local bufnr = vim.fn.bufnr(item.file)
  if bufnr ~= -1 then
    local main_buf = vim.api.nvim_win_is_valid(picker.main) and vim.api.nvim_win_get_buf(picker.main) or nil
    is_modified = vim.api.nvim_get_option_value("modified", { buf = bufnr })
    if bufnr == main_buf then
      file_hl = "SnacksPickerTitle"
    elseif vim.api.nvim_buf_is_loaded(bufnr) then
      file_hl = "SnacksDashboardKey"
    end
  end
  local ret = {}
  if is_modified then
    ret[#ret + 1] = { "● ", "DiagnosticError" }
  end
  ret[#ret + 1] = { icon .. " ", hl }
  ret[#ret + 1] = { file .. " ", file_hl }
  ret[#ret + 1] = { display_path, "SnacksPickerDir" }

  return ret
end

function M.close_current_and_call(callback)
  local func = function(picker)
    if picker then
      picker:close()
    end
    callback()
  end
  return func
end

return M
