vim.o.shada = [[!,'5000,<50,s10,h]]

require("config.lazy")
require("config.autocmds")
require("config.utils.jar_definition")

local node_bin_path = "/home/falcon/.nvm/versions/node/v24.15.0/bin/node"
vim.env.PATH = node_bin_path .. ":" .. vim.env.PATH

vim.o.tabstop = 4
vim.o.showtabline = 0
vim.o.smartindent = false
vim.o.autoindent = false
vim.o.cindent = true
vim.o.fixendofline = false
vim.o.timeoutlen = 1000
vim.o.swapfile = false
vim.o.conceallevel = 0

vim.g.root_spec = { { ".git", "lua" }, "cwd", "lsp" }
vim.g.go_debug_log_output = ""
vim.g.ale_enabled = 0

vim.opt.listchars = { tab = "  ", trail = "·", nbsp = "␣" }
vim.opt.guicursor:append("v:hor20-Cursor,t:ver25,c:ver20") ---@diagnostic disable-line: undefined-field
vim.opt.wrap = true
vim.opt.breakindent = true
vim.opt.showbreak = "↪ " -- или "↳ ", "╰─ ", "│ "
vim.opt.breakindentopt = "shift:2"
vim.opt.inccommand = "nosplit"
vim.lsp.log.set_level("error")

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
