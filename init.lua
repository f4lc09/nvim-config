vim.o.shada = [[!,'5000,<50,s10,h]]

require("config.lazy")
require("config.autocmds")
require("config.utils.jar_definition")

local node_bin_path = "/home/falcon/.nvm/versions/node/v24.15.0/bin/node"
vim.env.PATH = node_bin_path .. ":" .. vim.env.PATH

vim.o.tabstop = 4
vim.opt.listchars = { tab = "  ", trail = "·", nbsp = "␣" }
vim.o.showtabline = 0
vim.o.smartindent = false
vim.o.autoindent = false
vim.o.cindent = true
vim.o.fixendofline = false
vim.o.timeoutlen = 1000
vim.o.wrap = true
vim.o.swapfile = false

vim.lsp.set_log_level("error")
vim.g.root_spec = { { ".git", "lua" }, "cwd", "lsp" }
vim.g.go_debug_log_output = ""
vim.o.conceallevel = 0
vim.g.ale_enabled = 0
vim.opt.guicursor:append("v:hor20-Cursor,t:ver25,c:ver20")
vim.api.nvim_create_autocmd("User", {
  pattern = "SnacksDashboardOpened",
  callback = function(args)
    vim.api.nvim_clear_autocmds({
      event = "WinResized",
      group = "snacks_dashboard",
    })
  end,
})
-- TODO: если регистры слишком быстро вызывать, то не "a -> a игнорируется, слишком рано нажимается, не успевает обработаться
vim.api.nvim_set_hl(0, "MatchParen", { fg = "#ff9e3b", bold = true })

-- local buf_list = require("config.utils.buffer_list")
-- buf_list.setup()
-- vim.keymap.set("n", "<leader>bl", buf_list.toggle_buffer_list, { desc = "Toggle Buffer List" })

for _, key in ipairs({ "h", "j", "k", "l" }) do
  vim.keymap.set({ "n", "x" }, key, function()
    if vim.v.count == 0 then
      return ""
    end
    return key
  end, { expr = true, silent = true })
end
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  callback = function()
    local actions = {
      h = "",
      l = "",
      j = "<C-e>",
      k = "<C-y>",
      gj = "<C-e>",
      gk = "<C-y>",
    }

    for key, fallback in pairs(actions) do
      vim.keymap.set({ "n", "x" }, key, function()
        return vim.v.count == 0 and fallback or key
      end, { expr = true, silent = true })
    end
  end,
})

vim.opt.wrap = true
vim.opt.breakindent = true
vim.opt.showbreak = "↪ " -- или "↳ ", "╰─ ", "│ "
vim.opt.breakindentopt = "shift:2"

local function fix_nontext_links()
  local base_nt = { fg = "#4b5263", bold = false }

  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if hl.link == "NonText" then
      vim.api.nvim_set_hl(0, name, base_nt)
    end
  end

  -- Заранее фиксируем группы отступов snacks, чтобы он не прилинковал их к NonText при ленивом старте
  vim.api.nvim_set_hl(0, "SnacksIndent", base_nt)
  vim.api.nvim_set_hl(0, "SnacksIndentScope", { fg = "#61afef", bold = false })

  vim.api.nvim_set_hl(0, "NonText", { fg = "#FFFFFF", bold = true })
end

vim.api.nvim_create_autocmd({ "ColorScheme", "UIEnter", "BufWinEnter", "FileType" }, {
  callback = fix_nontext_links,
})

fix_nontext_links()

-- local ns = vim.api.nvim_create_namespace("zebra_lines")
-- local last_line = {}
-- local attached = {}
--
-- local function set_zebra_hl()
--   local line_nr = vim.api.nvim_get_hl(0, { name = "LineNr", link = false })
--   vim.api.nvim_set_hl(0, "ZebraEven", { bg = "#2c313c" })
--   vim.api.nvim_set_hl(0, "ZebraEvenNr", { bg = "#2c313c", fg = line_nr.fg })
-- end
--
-- local function is_target_buf(buf)
--   if not vim.api.nvim_buf_is_valid(buf) then
--     return false
--   end
--   local bt = vim.bo[buf].buftype
--   local ft = vim.bo[buf].filetype
--   if ft == "snacks_dashboard" or ft == "dashboard" or ft == "snacks_picker_input" then
--     return false
--   end
--   return bt == "" or ft:match("^snacks_") ~= nil
-- end
--
-- local function get_cur_line(buf)
--   local win = vim.fn.bufwinid(buf)
--   if win ~= -1 then
--     return vim.api.nvim_win_get_cursor(win)[1] - 1
--   end
--   return -1
-- end
--
-- local function set_mark(buf, lnum)
--   vim.api.nvim_buf_set_extmark(buf, ns, lnum, 0, {
--     line_hl_group = "ZebraEven",
--     number_hl_group = "ZebraEvenNr",
--     sign_hl_group = "ZebraEvenNr",
--     priority = 50,
--   })
-- end
--
-- local function apply_line(buf, lnum, cur_line)
--   vim.api.nvim_buf_clear_namespace(buf, ns, lnum, lnum + 1)
--   if lnum % 2 == 1 and lnum ~= cur_line then
--     set_mark(buf, lnum)
--   end
-- end
--
-- local function update_zebra(buf)
--   if not vim.api.nvim_buf_is_valid(buf) then
--     return
--   end
--   vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
--   if not is_target_buf(buf) then
--     return
--   end
--
--   if not attached[buf] then
--     attached[buf] = true
--     vim.api.nvim_buf_attach(buf, false, {
--       on_lines = function(_, b)
--         vim.schedule(function()
--           update_zebra(b)
--         end)
--       end,
--       on_detach = function(_, b)
--         attached[b] = nil
--         last_line[b] = nil
--       end,
--     })
--   end
--
--   local cur_line = get_cur_line(buf)
--   local line_count = vim.api.nvim_buf_line_count(buf)
--   for i = 1, line_count - 1, 2 do
--     if i ~= cur_line then
--       set_mark(buf, i)
--     end
--   end
--   last_line[buf] = cur_line
-- end
--
-- local function refresh_all()
--   set_zebra_hl()
--   for _, buf in ipairs(vim.api.nvim_list_bufs()) do
--     update_zebra(buf)
--   end
-- end
--
-- vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, { callback = refresh_all })
--
-- vim.api.nvim_create_autocmd({ "BufWinEnter", "BufReadPost", "FileType" }, {
--   callback = function(ev)
--     update_zebra(ev.buf)
--   end,
-- })
--
-- vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
--   callback = function(ev)
--     local buf = ev.buf
--     if not is_target_buf(buf) then
--       return
--     end
--     local cur_line = get_cur_line(buf)
--     local prev = last_line[buf]
--     if prev == cur_line then
--       return
--     end
--     local line_count = vim.api.nvim_buf_line_count(buf)
--     if prev and prev >= 0 and prev < line_count then
--       apply_line(buf, prev, cur_line)
--     end
--     apply_line(buf, cur_line, cur_line)
--     last_line[buf] = cur_line
--   end,
-- })
--
-- refresh_all()
local sb_width = 40
local function update_left_margin()
  local has_sb = #Snacks.picker.get({ source = "buffers" }) > 0
  local pad = string.rep(" ", sb_width + 1)

  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(win).relative == "" then
      local buf = vim.api.nvim_win_get_buf(win)
      local pos = vim.api.nvim_win_get_position(win)

      if has_sb and pos[2] == 0 and vim.bo[buf].buftype == "" then
        if vim.w[win]._orig_sc == nil then
          vim.w[win]._orig_sc = vim.wo[win].statuscolumn
        end
        local orig = vim.w[win]._orig_sc or "%s%l "
        if orig:sub(1, 2) == "%!" then
          -- Вырезаем ведущий '%!' и оборачиваем в общее Lua-выражение
          local expr = orig:sub(3)
          vim.wo[win].statuscolumn = string.format("%%!%q .. (%s)", pad, expr)
        else
          vim.wo[win].statuscolumn = pad .. orig
        end
      elseif vim.w[win]._orig_sc ~= nil then
        vim.wo[win].statuscolumn = vim.w[win]._orig_sc
        vim.w[win]._orig_sc = nil
      end
    end
  end
end
local function set_picker_focusable(picker, state)
  for _, w in ipairs({ picker.list and picker.list.win, picker.input and picker.input.win }) do
    if w and w.win and vim.api.nvim_win_is_valid(w.win) then
      vim.api.nvim_win_set_config(w.win, { focusable = state })
    end
  end
  if picker.list and picker.list.win and vim.api.nvim_win_is_valid(picker.list.win.win) then
    local lwin = picker.list.win.win
    vim.wo[lwin].cursorline = state
    vim.wo[lwin].winhighlight = state and ""
      or "CursorLine:SnacksPickerList,SnacksPickerListCursorLine:SnacksPickerList"
  end
end

local function sync_buffers_sidebar()
  local cur_buf = vim.api.nvim_get_current_buf()
  local picker = Snacks.picker.get({ source = "buffers" })[1]

  -- Открываем сайдбар автоматически при заходе в обычный буфер, если его ещё нет
  if not picker and vim.bo[cur_buf].buftype == "" then
    local main_win = vim.api.nvim_get_current_win()
    Snacks.picker.buffers({
      cwd = require("config.utils.keymaps").GetCWD(),
      on_show = function(p)
        vim.schedule(function()
          if vim.api.nvim_win_is_valid(main_win) then
            vim.api.nvim_set_current_win(main_win)
          end
          set_picker_focusable(p, false)
          update_left_margin()
        end)
      end,
      on_close = function()
        vim.schedule(update_left_margin)
      end,
    })
    return
  end

  if picker then
    update_left_margin()
    if vim.bo[cur_buf].buftype == "" then
      picker:find()
      vim.defer_fn(function()
        if picker.closed then
          return
        end
        for idx, item in ipairs(picker:items()) do
          if item.buf == cur_buf then
            picker.list:move(idx)
            break
          end
        end
      end, 20)
    end
  end
end

vim.api.nvim_create_autocmd({ "BufEnter", "BufDelete", "BufWipeout", "BufUnload", "WinNew", "WinClosed" }, {
  callback = function()
    vim.schedule(sync_buffers_sidebar)
  end,
})

vim.api.nvim_create_autocmd("OptionSet", {
  pattern = "buflisted",
  callback = function()
    vim.schedule(sync_buffers_sidebar)
  end,
})

-- При уходе из окон пикера снова отключаем focusable и подсветку строки
vim.api.nvim_create_autocmd("WinLeave", {
  callback = function()
    if vim.bo.filetype == "snacks_picker_list" or vim.bo.filetype == "snacks_picker_input" then
      local picker = Snacks.picker.get({ source = "buffers" })[1]
      if picker then
        vim.schedule(function()
          if not picker:is_focused() then
            set_picker_focusable(picker, false)
          end
        end)
      end
    end
  end,
})

-- Переход в сайдбар по <C-f>
vim.keymap.set("n", "<C-f>", function()
  local picker = Snacks.picker.get({ source = "buffers" })[1]
  if picker then
    set_picker_focusable(picker, true)
    picker:focus("list")
  else
    Snacks.picker.buffers({ cwd = require("config.utils.keymaps").GetCWD() })
  end
end, { desc = "Focus Buffers Sidebar" })
