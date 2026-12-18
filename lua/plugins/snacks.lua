local cmd_utils = require("config.utils.autocmds")
local key_utils = require("config.utils.keymaps")

local grep_history = {}
local grep_index
local files_history = {}
local other_history = {}
local history_limit = 5
local windows_zindex = 150

local function get_snacks_terminal_wins_by_cwd(target_cwd)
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
local defaultVerticalView = {
  input = {
    keys = {
      ["<C-k>"] = { "do_nothing", mode = { "i", "n" } },
      ["<C-j>"] = { "cycle_win_backward", mode = { "i", "n" } },
    },
  },
  list = {
    keys = {
      ["<C-j>"] = { "cycle_win_backward", mode = { "i", "n" } },
      ["<C-k>"] = { "cycle_win", mode = { "i", "n" } },
    },
  },
  preview = {
    keys = {
      ["<C-k>"] = { "cycle_win", mode = { "i", "n" } },
      ["<C-j>"] = { "do_nothing", mode = { "i", "n" } },
    },
  },
}
local defaultLeftSideBarView = {
  input = {
    keys = {
      [""] = {},
      ["<C-k>"] = { "do_nothing", mode = { "i", "n" } },
      ["<C-j>"] = { "cycle_win", mode = { "i", "n" } },
      ["<C-h>"] = { "leave_to_right", mode = { "i", "n" } },
    },
  },
  list = {
    keys = {
      ["<C-j>"] = { "do_nothing", mode = { "i", "n" } },
      ["<C-k>"] = { "cycle_win", mode = { "i", "n" } },
    },
  },
}

local buffers_max_length = 20
local function update_buffers_width(picker)
  if not picker or picker.closed then
    return
  end

  local max_len = 20
  local len_limit = 45
  for _, item in ipairs(picker:items()) do
    local path = item.file or item.text
    local file = vim.fn.fnamemodify(path, ":t")
    local icon = Snacks.util.icon(item.file, "file")
    local len = vim.fn.strdisplaywidth(file .. icon) + 5
    if len > max_len then
      max_len = len
    end
    if max_len > len_limit then
      max_len = len_limit
    end
  end

  buffers_max_length = max_len

  vim.schedule(function()
    if picker.closed or not picker.list or not picker.list.picker then
      return
    end
    local win = picker.list.win and picker.list.win.win
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_width(win, max_len)
    end
  end)
end
local function focus_current_buffer_item(picker)
  if not picker or picker.closed then
    return
  end

  local current_buf = vim.api.nvim_get_current_buf()
  if vim.bo[current_buf].filetype:match("^snacks_") then
    return
  end

  for i, item in ipairs(picker:items()) do
    local bufnr = item.buf or vim.fn.bufnr(item.file)
    if bufnr == current_buf then
      picker.list:move(i - 1)
      break
    end
  end
end

-- local function has_value(tab, val)
--   for _, value in ipairs(tab) do
--     if value == val then
--       return true
--     end
--   end
--   return false
-- end

local grep_source_cfg = {
  layout = {
    layout = {
      zindex = windows_zindex,
      box = "horizontal",
      fulscreen = true,
      {
        box = "vertical",
        border = "rounded",
        {
          win = "input",
          height = 1,
          border = "bottom",
        },
        { win = "list", border = "none" },
        { win = "preview", height = 0.5, border = "top" },
      },
    },
  },
  on_show = function(picker)
    local picker_name = picker.opts.source
    if picker_name == "grep" then
      grep_index = nil
    elseif picker_name == "files" then
      return
    else
      return
    end
  end,
  confirm = function(picker, _)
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
  end,
  hidden = true,
  ignored = true,
  exclude = {
    "**/.git",
    "**/.Session.vim",
    "**/*.pb.go",
    "**/.venv",
  },
}
local filepath = vim.fn.stdpath("config") .. "/myprojects.txt"

local myprojects = {}
if vim.fn.filereadable(filepath) == 1 then
  myprojects = vim.fn.readfile(filepath)
else
  print("Файл не найден: " .. filepath)
end
local items = {}
for _, line in ipairs(myprojects) do
  if line ~= "" and not string.match(line, "^%s*#") then
    local args = vim.split(line, "%s+", { trimempty = true })
    if #args >= 1 then
      local path = args[1]
      local priority = #args >= 2 and tonumber(args[2]) or 100
      local name = #args >= 3 and args[3] or string.match(path, "[^/]+$")

      table.insert(items, {
        -- СЕКРЕТ ЗДЕСЬ: ставим имя В НАЧАЛО строки поиска.
        -- Теперь точное совпадение по имени всегда побеждает путь!
        text = name .. " " .. path,
        file = path,
        name = name,
        project_priority = priority,
      })
    end
  end
end

vim.api.nvim_create_user_command("Projects", function(args)
  if #args > 1 then
    return
  end
  vim.cmd("edit /home/falcon/.config/nvim/myprojects.txt")
end, {
  nargs = "*",
  desc = "Редактирование проектов",
})

return {
  "folke/snacks.nvim",
  keys = {
    {
      "<leader>fp",
      function()
        Snacks.picker({
          source = "myprojects",
          items = items,
          win = defaultVerticalView,
          sort = {
            fields = { "project_priority:desc", "score:desc", "#text" },
          },
        })
        vim.wait(100)
      end,
      desc = "Projects",
    },
    { "<leader>sR", false },
    {
      "<leader>sr",
      function()
        Snacks.picker.resume({ source = "files" })
      end,
    },
  },
  ---@type snacks.Config
  opts = {
    dashboard = {
      preset = {
        keys = {
          { icon = " ", key = "x", desc = "Lazy Extras", action = ":LazyExtras" },
          { icon = "󰒲 ", key = "l", desc = "Lazy", action = ":Lazy" },
          { icon = " ", key = "q", desc = "Quit", action = ":qa" },
        },
      },
    },
    terminal = {
      auto_insert = false,
      start_insert = true,
    },
    explorer = {
      diagnostics = false,
      replace_netrw = true,
    },
    scroll = {
      enabled = false,
    },
    notifier = {
      enabled = true,
      style = "compact",
      top_down = false,
    },
    picker = {
      formatters = {
        file = {
          filename_first = true,
        },
      },
      actions = {
        open_buffers = function(picker)
          if picker then
            picker:close()
          end

          local newpicker = Snacks.picker.buffers({
            cwd = key_utils.GetCWD(),
            win = defaultVerticalView,
          })
          newpicker:action("list_down")
        end,
        history_up = function(picker, _)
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
        end,
        history_down = function(picker, _)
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
        end,
        do_nothing = function() end,
        leave_to_right = function()
          vim.cmd("wincmd l")
        end,
        cycle_win_backward = function(picker)
          local wins = { picker.input.win.win, picker.preview.win.win, picker.list.win.win }
          if type(vim.g.snacks_picker_cycle_win) == "number" then
            table.insert(wins, 3, vim.g.snacks_picker_cycle_win)
          end
          wins = vim.tbl_filter(function(w)
            return vim.api.nvim_win_is_valid(w)
          end, wins)
          local win = vim.api.nvim_get_current_win()
          local idx = 1
          for i, w in ipairs(wins) do
            if w == win then
              idx = i
              break
            end
          end
          win = wins[(idx - 2) % #wins + 1]
          vim.api.nvim_set_current_win(win)
        end,
        restore_session_cwd = function(picker)
          cmd_utils.RestoreCWDFromSessionForce()
          picker:close()

          vim.schedule(function()
            Snacks.explorer()
          end)
        end,
        explorer_paste = function(picker, _) --[[Override]]
          local Tree = require("snacks.explorer.tree")
          local files = vim.split(vim.fn.getreg(vim.v.register or "+") or "", "\n", { plain = true })
          files = vim.tbl_filter(function(file)
            return file ~= "" and vim.uv.fs_stat(file) ~= nil
          end, files)
          if #files == 0 then
            return Snacks.notify.warn(("The `%s` register does not contain any files"):format(vim.v.register or "+"))
          end
          local dir = picker:dir()

          local first_pasted_dst = nil
          for _, file in ipairs(files) do
            if file == dir then
              Snacks.notify.warn(string.format("Skip recursive copy: %s", file))
            else
              local dst = vim.fs.joinpath(dir, vim.fn.fnamemodify(file, ":t"))
              local dst_unique = dst
              local count = 0
              while vim.uv.fs_stat(dst_unique) do
                count = count + 1
                dst_unique = string.format("%s (copy %d)", dst, count)
              end
              Snacks.picker.util.copy_path(file, dst_unique)
              if not first_pasted_dst then
                first_pasted_dst = dst_unique
              end
            end
          end

          Tree:refresh(dir)
          Tree:open(dir)

          local Actions = require("snacks.explorer.actions")
          Actions.update(picker, { refresh = true })

          if first_pasted_dst then
            Actions.update(picker, { target = first_pasted_dst, refresh = true })
          end
        end,
        explorer_esc = function(picker)
          local is_explorer = picker.opts.source == "explorer"
          local mode_info = vim.api.nvim_get_mode()
          if is_explorer then
            vim.cmd("wincmd p")
            return
          end
          if mode_info.mode == "n" then
            picker:close()
            return
          end
          vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
        end,
        explorer_up = function(picker)
          -- local item = picker:current()
          local current_root = picker:cwd()

          if not current_root then
            return
          end

          local path = vim.fn.fnamemodify(current_root, ":h")

          picker:close()

          vim.schedule(function()
            if path ~= vim.fn.getcwd() then
              local old_eventignore = vim.opt.eventignore:get()
              vim.opt.eventignore:append("all")
              vim.api.nvim_set_current_dir(path)
              vim.opt.eventignore = old_eventignore
            end
            local exp = Snacks.explorer({ cwd = path, follow_file = false })

            vim.defer_fn(function()
              local Actions = require("snacks.explorer.actions")
              Actions.update(exp, { target = current_root, refresh = true })
            end, 10)
          end)
        end,
        cd_to_folder = function(picker)
          local item = picker:current()
          if not item then
            return
          end

          local path = item.file
          path = tostring(path)
          if vim.fn.isdirectory(path) == 0 then
            path = vim.fn.fnamemodify(path, ":p:h")
          end

          cmd_utils.SaveSessionAtGitRoot()
          picker:close()

          vim.schedule(function()
            if path ~= vim.fn.getcwd() then
              local old_eventignore = vim.opt.eventignore:get()
              vim.opt.eventignore:append("all")
              vim.api.nvim_set_current_dir(tostring(path))
              vim.opt.eventignore = old_eventignore
            end
            Snacks.explorer()
          end)
        end,
        copy_file_name = function(_, item)
          local target = item.file or item.path
          if not target then
            print("no target")
            return
          end

          local name = vim.fn.fnamemodify(target, ":t")
          vim.fn.setreg("+", name)
          Snacks.notify.info("Copied name: " .. name)
        end,
        terminal = function(picker)
          local item = picker:current()
          if not item then
            return
          end

          local path = item.file
          path = tostring(path)
          if vim.fn.isdirectory(path) == 0 then
            path = vim.fn.fnamemodify(path, ":h")
          end

          picker:close()
          local winids = get_snacks_terminal_wins_by_cwd(path)
          if #winids > 0 then
            vim.api.nvim_set_current_win(winids[1])
            return
          end

          Snacks.terminal.toggle(nil, {
            cwd = path,
          })
        end,
        open_tmux_term_in_folder = function(picker)
          local item = picker:current()
          if not item then
            return
          end

          local path = item.file
          path = tostring(path)
          if vim.fn.isdirectory(path) == 0 then
            path = vim.fn.fnamemodify(path, ":h")
          end

          picker:close()

          os.execute("tmux split-window -v -c " .. path)
        end,
        close_buffers = function(_)
          vim.api.nvim_input(vim.g.mapleader .. "bo")
        end,
        open_files = function(picker)
          local cwd = key_utils.GetCWD()
          if picker then
            cwd = picker.opts.cwd
            picker:close()
          end
          Snacks.picker.files({ cwd = cwd })
          vim.wait(10)
        end,
        close_current_open_explorer = function(picker)
          local pickers = Snacks.picker.get({ source = "explorer" })

          if #pickers > 0 then
            local picker = pickers[1]
            local item = picker:current()

            if item then
              last_explorer_file = item.file
            end

            picker:close()
            return
          end

          Snacks.explorer({
            focus = "list",
            follow_file = false,
            diagnostics_open = false,
            cwd = key_utils.GetCWD(),
            win = {
              list = {
                keys = { [""] = { "focus_current" } },
                wo = { wrap = false },
              },
            },
            actions = {
              confirm = function(picker, item)
                item = item or picker:current()
                if item then
                  last_explorer_file = item.file
                end
                picker:action("confirm")
              end,
              focus_current = function(picker)
                local buf = vim.api.nvim_win_get_buf(picker.main)
                local file = vim.api.nvim_buf_get_name(buf)
                if file == "" then
                  return
                end
                for i, item in ipairs(picker:items()) do
                  if item.file == file then
                    picker.list:_move(i, true, true)
                    return
                  end
                end
              end,
            },
            on_close = function(picker)
              local item = picker:current()

              if item then
                last_explorer_file = item.file
              end
            end,
            on_show = function(picker)
              if not last_explorer_file then
                return
              end

              vim.schedule(function()
                if picker.closed then
                  return
                end

                for i, item in ipairs(picker:items()) do
                  if item.file == last_explorer_file then
                    picker.list:_move(i, true, true)
                    break
                  end
                end
              end)
            end,
          })
          vim.wait(10)
        end,
      },

      sources = {
        buffers = {
          show_empty = true,
          focus = "list",
          transform = function(item)
            -- Оставляем для поиска только имя файла
            item.text = vim.fn.fnamemodify(item.file, ":t")
            return item
          end,
          unique = false,
          format = function(item, picker)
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
            -- if same_file_name then
            --   display_path = vim.fn.fnamemodify(path, ":.:h")
            -- end

            local max_dir_len = (buffers_max_length or 30) + 4
            if vim.api.nvim_strwidth(display_path) > max_dir_len then
              display_path = vim.fn.strcharpart(display_path, 0, max_dir_len - 10) .. "…"
            end

            local file_hl = "Normal"
            local is_modified = false

            local bufnr = vim.fn.bufnr(item.file)
            if bufnr ~= -1 then
              is_modified = vim.api.nvim_get_option_value("modified", { buf = bufnr })
              if vim.fn.bufwinid(bufnr) ~= -1 then
                file_hl = "SnacksDashboardKey"
              elseif vim.api.nvim_buf_is_loaded(bufnr) then
                file_hl = "Normal"
              end
            end

            local ret = {}
            local icon_str = icon .. "\u{00A0}"
            local mod_str = is_modified and "●\u{00A0}" or "\u{00A0}\u{00A0}"

            ret[#ret + 1] = { mod_str, is_modified and "DiagnosticError" or "Normal" }
            ret[#ret + 1] = { icon_str, hl }
            ret[#ret + 1] = { file, file_hl }

            local win = picker.list and picker.list.win and picker.list.win.win
            local win_width = (win and vim.api.nvim_win_is_valid(win)) and vim.api.nvim_win_get_width(win) or 40
            local used_width = vim.api.nvim_strwidth(icon_str .. file) + 1
            local pad = math.max(1, win_width - used_width - 3)

            display_path = ""
            ret[#ret + 1] = { string.rep("\u{00A0}", pad), "Normal" }
            ret[#ret + 1] = { display_path, "SnacksPickerDir" }

            return ret
          end,
          confirm = function(picker, item)
            if not item then
              return
            end

            if picker.input then
              picker.input:set("", "")
            end

            local win = vim.api.nvim_win_is_valid(picker.main) and picker.main or nil
            if win then
              vim.api.nvim_set_current_win(win)
              if item.buf and vim.api.nvim_buf_is_valid(item.buf) then
                vim.api.nvim_win_set_buf(win, item.buf)
              elseif item.file then
                vim.cmd("edit " .. vim.fn.fnameescape(item.file))
              end
            end
          end,
          on_show = function(picker)
            vim.opt.breakat = " -_./"
            vim.defer_fn(function()
              if not picker.closed then
                update_buffers_width(picker)
                focus_current_buffer_item(picker)
              end
            end, 50)
          end,
          auto_close = false,
          sort_lastused = false,
          sort = {
            fields = { "idx" },
          },
          layout = {
            preset = "sidebar",
            preview = "main",
            hidden = {},
            layout = {
              position = "left",
              width = function()
                return buffers_max_length
              end,
              height = 1,
              row = 5,
              col = vim.o.columns,
              zindex = windows_zindex,
            },
          },
          win = defaultLeftSideBarView,
        },
        myprojects = {
          on_show = function(picker)
            local bufnr = picker.input.win.buf
            vim.keymap.set({ "i", "n", "v" }, "<C-w>", function()
              if vim.api.nvim_get_mode().mode ~= "i" then
                return
              end
              local col = vim.fn.col(".")
              local line = vim.fn.getline(".")
              local last_col = #line
              if col >= last_col - 1 then
                vim.cmd('normal! vb"_d')
                local keycode = vim.api.nvim_replace_termcodes("<Right>", true, false, true)
                vim.api.nvim_feedkeys(keycode, "n", false)
                return
              end
              vim.cmd('normal! vb"_d')
            end, { buffer = bufnr, nowait = true, desc = "Кастомный Ctrl+W в проектах" })
            vim.keymap.set({ "i", "n", "v" }, "<M-d>", function()
              if vim.api.nvim_get_mode().mode ~= "i" then
                return
              end
              vim.cmd('normal! vw"_d')
            end, { buffer = bufnr, nowait = true, desc = "Кастомный Ctrl+W в проектах" })
          end,
          layout = {
            layout = {
              box = "horizontal",
              fulscreen = true,
              {
                box = "vertical",
                border = "rounded",
                { win = "input", height = 1, border = "bottom" },
                { win = "list", border = "none" },
                { win = "preview", height = 0.5, border = "top" },
              },
              zindex = windows_zindex,
            },
          },
          confirm = function(picker, item)
            cmd_utils.SaveSessionAtGitRoot()
            picker:close()

            vim.g.tmux_window_name = nil

            Snacks.bufdelete.all()
            vim.schedule(function()
              if item then
                vim.fn.chdir(item.file)
              end
            end)
          end,
          format = function(item)
            local path = item.file or item.text
            local home_path = vim.fn.fnamemodify(path, ":~")

            local ret = {}
            ret[#ret + 1] = { item.name or vim.fn.fnamemodify(path, ":t"), "Normal" }
            ret[#ret + 1] = { " " } -- Separator
            ret[#ret + 1] = { home_path, "Directory" }
            return ret
          end,
        },
        grep = grep_source_cfg,
        grep_word = grep_source_cfg,
        files = {
          win = defaultVerticalView,
          layout = {
            preset = "vertical",
            layout = {
              width = 0.95,
              height = 0.95,
              zindex = windows_zindex,
            },
          },
          hidden = true,
          ignored = true,
          exclude = {
            "**/.git",
            "**/.Session.vim",
            "**/*.pb.go",
            "**/.venv",
          },
        },
        explorer = {
          -- focus = "input",
          hidden = true,
          ignored = true,
          include = {
            "**/.env",
            ".gitignore",
            ".gitlab-ci.yaml",
          },
          exclude = {
            "**/.git",
            "**/.Session.vim",
          },
          auto_close = true,
          layout = {
            preset = "default",
            layout = {
              zindex = windows_zindex,
              box = "vertical",
              position = "float",
              row = 0.1,
              col = function()
                return vim.o.columns - math.floor(vim.o.columns * 0.45)
              end,
              height = function()
                return vim.o.lines - 4
              end,
              width = 0.45,
              border = "rounded",
              { win = "input", height = 1, border = "bottom" },
              { win = "list", border = "none" },
            },
          },
        },
        diagnostics = {
          layout = {
            preset = "vertical",
            layout = {
              zindex = windows_zindex,
              width = 0.95,
              height = 0.95,
            },
          },
        },
      },
      win = {
        preview = {
          keys = {
            ["<C-p>"] = {
              "cycle_win",
              mode = { "i", "n" },
              desc = "Cycle windows backwards",
            },
            ["<C-n>"] = {
              "cycle_win_backward",
              mode = { "i", "n" },
              desc = "Cycle window forward",
            },
          },
        },
        list = {
          wo = {
            wrap = true,
          },
          keys = {
            ["w"] = {
              "cancel",
              mode = { "i", "n" },
              desc = "Quit",
            },
            ["<C-p>"] = {
              "cycle_win",
              mode = { "i", "n" },
              desc = "Cycle windows backwards",
            },
            ["<C-n>"] = {
              "cycle_win_backward",
              mode = { "i", "n" },
              desc = "Cycle window forward",
            },
            ["<leader>f"] = { "cd_to_folder", mode = { "n", "i" } },
            ["<C-f>"] = { "open_buffers", mode = { "n", "i" } },
            ["<C-y>"] = { "copy_file_name", mode = { "n", "i" } },
            ["<M-t>"] = { "open_tmux_term_in_folder", mode = { "n", "i" } },
            -- ["<C-_>"] = { "open_term_in_folder", mode = { "n", "i" } },
            -- ["<C-t>"] = { "open_term_in_folder", mode = { "n", "i" } },
            ["<C-g>"] = { "lazygit", mode = { "n", "i" } },
            ["<leader>ba"] = { "close_buffers", mode = { "n" } },
            ["<C-r>"] = { "restore_session_cwd", mode = { "n" } },
            ["<leader><space>"] = { "open_files", mode = { "n" } },
            [""] = {
              "close_current_open_explorer",
              mode = { "n", "i" },
            },
          },
        },
        input = {
          keys = {
            [""] = {
              "close_current_open_explorer",
              mode = { "n", "i" },
            },
            ["w"] = {
              "cancel",
              mode = { "i", "n" },
              desc = "Quit",
            },
            ["<Up>"] = {
              "history_up",
              mode = { "i", "n" },
              desc = "History Up",
            },
            ["<Down>"] = {
              "history_down",
              mode = { "i", "n" },
              desc = "History Down",
            },
            ["<C-p>"] = {
              "cycle_win",
              mode = { "i", "n" },
              desc = "Cycle windows forward",
            },
            ["<C-n>"] = {
              "cycle_win_backward",
              mode = { "i", "n" },
              desc = "Cycle window backwards",
            },
            ["<Tab>"] = { "list_down", mode = { "i", "n" } },
            ["<S-Tab>"] = { "list_up", mode = { "i", "n" } },
            ["<Esc>"] = {
              "explorer_esc",
              mode = { "i", "n" },
              desc = "Focus file tree with",
            },
            ["<C-\\>"] = { "open_tmux_term_in_folder", mode = { "n", "i" } },
            -- ["<C-_>"] = { "open_term_in_folder", mode = { "n", "i" } },
            -- ["<C-t>"] = { "open_term_in_folder", mode = { "n", "i" } },
            ["<C-g>"] = { "lazygit", mode = { "n", "i" } },
            ["<leader>ba"] = { "close_buffers", mode = { "n" } },
            ["<leader><space>"] = { "open_files", mode = { "n" } },
          },
        },
      },
    },
  },
}
