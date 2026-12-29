local M = {}

local key_utils = require("config.utils.keymaps")
local cmd_utils = require("config.utils.autocmds")
local snacks_functions = require("plugins.snacks.functions")
local snacks_history = require("plugins.snacks.history")

local layoutFullscreenVertical = {
  layout = {
    zindex = 200,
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
}
local layoutBuffers = {
  preset = "vertical",
  -- preview = "main",
  layout = {
    width = 3, -- Minimalka поставилась, ну ладно
    height = 1,
    row = 5,
    col = vim.o.columns,
    zindex = 200,
  },
}

M.vertical_view = {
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
M.grep_source_cfg = {
  layout = layoutFullscreenVertical,
  on_show = snacks_functions.history_on_show,
  confirm = snacks_functions.history_confirm,
  hidden = true,
  ignored = true,
  exclude = {
    "**/.git",
    "**/.Session.vim",
    "**/*.pb.go",
    "**/.venv",
  },
}
M.buffers_source_cfg = {
  format = snacks_functions.format_buffers,
  layout = layoutBuffers,
  win = vim.tbl_deep_extend("force", M.vertical_view, {
    input = {
      keys = {
        ["<Esc>"] = {
          "cancel",
          mode = { "i", "n" },
          desc = "Quit",
        },
      },
    },
  }),
}
M.actions = {
  open_buffers = snacks_functions.close_current_and_call(function()
    Snacks.picker.buffers({
      cwd = key_utils.GetCWD(),
      win = M.vertical_view,
    })
  end),
  history_up = snacks_history.up,
  history_down = snacks_history.down,
  do_nothing = function() end,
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
  restore_cwd_from_session = function(picker)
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
}
M.global_win = {
  preview = {
    keys = {
      ["<C-p>"] = { "cycle_win", mode = { "i", "n" }, desc = "Cycle windows backwards" },
      ["<C-n>"] = { "cycle_win_backward", mode = { "i", "n" }, desc = "Cycle window forward" },
    },
  },
  list = {
    keys = {
      ["w"] = { "cancel", mode = { "i", "n" }, desc = "Quit" },
      ["<C-p>"] = { "cycle_win", mode = { "i", "n" }, desc = "Cycle windows backwards" },
      ["<C-n>"] = { "cycle_win_backward", mode = { "i", "n" }, desc = "Cycle window forward" },
      ["<leader>f"] = { "cd_to_folder", mode = { "n", "i" } },
      ["<C-f>"] = { "open_buffers", mode = { "n", "i" } },
      ["<C-y>"] = { "copy_file_name", mode = { "n", "i" } },
      ["<M-t>"] = { "open_tmux_term_in_folder", mode = { "n", "i" } },
      ["<C-g>"] = { "lazygit", mode = { "n", "i" } },
      ["<leader>ba"] = { "close_buffers", mode = { "n" } },
      ["<C-r>"] = { "restore_cwd_from_session", mode = { "n" } },
      ["<leader><space>"] = { "open_files", mode = { "n" } },
    },
    wo = {
      wrap = true,
    },
  },
  input = {
    keys = {
      ["<Up>"] = { "history_up", mode = { "i", "n" }, desc = "History Up" },
      ["<Down>"] = { "history_down", mode = { "i", "n" }, desc = "History Down" },
      ["w"] = { "cancel", mode = { "i", "n" }, desc = "Quit" },
      ["<C-p>"] = { "cycle_win", mode = { "i", "n" }, desc = "Cycle windows forward" },
      ["<C-n>"] = { "cycle_win_backward", mode = { "i", "n" }, desc = "Cycle window backwards" },
      ["<Tab>"] = { "list_down", mode = { "i", "n" } },
      ["<S-Tab>"] = { "list_up", mode = { "i", "n" } },
      ["<C-\\>"] = { "open_tmux_term_in_folder", mode = { "n", "i" } },
      ["<C-g>"] = { "lazygit", mode = { "n", "i" } },
      ["<leader>ba"] = { "close_buffers", mode = { "n" } },
      ["<leader><space>"] = { "open_files", mode = { "n" } },

      ["<Esc>"] = { "explorer_esc", mode = { "i", "n" }, desc = "Focus file tree with Esc" }, --?
    },
  },
}

return M
