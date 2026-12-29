local cmd_utils = require("config.utils.autocmds")
local key_utils = require("config.utils.keymaps")
local snacks_tables = require("plugins.snacks.tables")
local snacks_functions = require("plugins.snacks.functions")
local snacks_history = require("plugins.snacks.history")
local snacks_history = require("plugins.snacks.history")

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
          win = snacks_tables.vertical_view,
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
      actions = snacks_tables.actions,
      sources = {
        buffers = snacks_tables.buffers_source_cfg,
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
              zindex = 200,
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
        grep = snacks_tables.grep_source_cfg,
        grep_word = snacks_tables.grep_source_cfg,
        files = {
          win = snacks_tables.vertical_view,
          layout = {
            preset = "vertical",
            layout = {
              width = 0.95,
              height = 0.95,
              zindex = 200,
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
              zindex = 200,
              box = "vertical",
              position = "float",
              row = 1,
              col = 0,
              -- col = function()
              --   return vim.o.columns - math.floor(vim.o.columns * 0.45)
              -- end,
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
              zindex = 200,
              width = 0.95,
              height = 0.95,
            },
          },
        },
      },
      win = snacks_tables.global_win,
    },
  },
}
