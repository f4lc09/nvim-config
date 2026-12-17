return {
  {
    "rcarriga/nvim-dap-ui",
    lazy = true,
    dependencies = {
      "mfussenegger/nvim-dap",
      "nvim-neotest/nvim-nio",
      "leoluz/nvim-dap-go",
    },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      ---@diagnostic disable-next-line: missing-fields
      dapui.setup({
        layouts = {
          {
            elements = {
              { id = "scopes", size = 0.8 },
              { id = "breakpoints", size = 0.2 },
            },
            size = 40,
            position = "left",
          },
          {
            elements = {
              { id = "repl", size = 1 },
            },
            size = 15,
            position = "bottom",
          },
        },
        opened = false,
      })
      require("dap-go").setup({
        delve = {
          path = vim.fn.expand("$HOME/.local/share/nvim/mason/bin/dlv"), -- Явный путь к свежему билду
        },
      })
    end,
  },
}
