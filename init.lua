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

local buf_list = require("config.utils.buffer_list")
buf_list.setup()
vim.keymap.set("n", "<leader>bl", buf_list.toggle_buffer_list, { desc = "Toggle Buffer List" })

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
local dap = require("dap")

-- Helper to find the module root (where go.mod lives)
local function find_module_root()
  local root = vim.fs.root(0, "go.mod")
  return root or "${workspaceFolder}"
end

table.insert(dap.configurations.go, 1, {
  type = "go",
  name = "Debug Module (go.mod)",
  request = "launch",
  program = find_module_root,
  outputMode = "remote",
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
