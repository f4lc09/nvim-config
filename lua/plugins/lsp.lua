return {
  {
    "neovim/nvim-lspconfig",
    dependencies = { "b0o/SchemaStore.nvim" },
    opts = {
      on_attach = function(client, bufnr)
        pcall(vim.api.nvim_del_augroup_by_name, "DiagnosticInsertLeave:" .. bufnr .. ":ale")
        pcall(vim.api.nvim_del_augroup_by_name, "DiagnosticInsertLeave:" .. bufnr .. ":" .. client.name .. ".10.nil")
        pcall(vim.api.nvim_clear_autocmds, { buffer = bufnr, event = { "CursorHoldI", "InsertLeave" } })
        vim.lsp.log.set_level("error")
      end,
      servers = {
        jsonls = {
          before_init = function(_, new_config)
            new_config.settings.json.schemas = new_config.settings.json.schemas or {}
            vim.list_extend(new_config.settings.json.schemas, require("schemastore").json.schemas())
          end,
          settings = {
            json = {
              validate = { enable = true },
            },
          },
        },
        lua_ls = {
          settings = {
            Lua = {
              completion = {
                callSnippet = "Disable",
              },
            },
          },
        },
        ["*"] = {
          keys = {
            { "K", false },
          },
        },
        protols = {
          enabled = false,
        },
        gopls = {
          settings = {
            gopls = {
              semanticTokens = true,
              usePlaceholders = false,
              analyses = {
                efaceany = false,
                unusedparams = false,
                -- staticcheck = false,
                unsafeptr = false,
                modernize = false,
                nilness = false,
              },
              ui = {
                diagnostic = {
                  efaceany = false,
                },
              },
              staticcheck = false,
              gofumpt = false,
              hints = {
                compositeLiteralFields = false,
                parameterNames = false,
                variableTypes = false,
                rangeVariableTypes = false,
                compositeLiteralTypes = false,
                assignVariableTypes = false,
                functionTypeParameters = false,
                constantValues = false,
              },
            },
          },
        },
      },
    },
  },
}
