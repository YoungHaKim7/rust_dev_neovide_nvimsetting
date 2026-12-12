-- Find the installed CodeLLDB VS Code extension instead of pinning a version.
-- VS Code replaces the folder on every update (.../vadimcn.vscode-lldb-<version>/),
-- which silently breaks a hard-coded version.
local function codelldb_paths()
    local extensions = vim.env.HOME .. '/.vscode/extensions/'
    local lib_name = vim.fn.has('macunix') == 1 and 'lldb/lib/liblldb.dylib' or 'lldb/lib/liblldb.so'

    local best_version, best_path
    for _, path in ipairs(vim.fn.glob(extensions .. 'vadimcn.vscode-lldb-*', false, true)) do
        local version = path:gsub('/+$', ''):match('vadimcn%.vscode%-lldb%-(%d+%.%d+%.%d+)$')
        if version and vim.fn.executable(path .. '/adapter/codelldb') == 1 then
            if not best_version or vim.version.cmp(version, best_version) > 0 then
                best_version, best_path = version, path
            end
        end
    end

    if not best_path then
        return
    end
    return best_path .. '/adapter/codelldb', best_path .. '/' .. lib_name
end

local codelldb_path, liblldb_path = codelldb_paths()
if not codelldb_path then
    vim.notify(
        'rust-tools: no CodeLLDB extension found under ~/.vscode/extensions, Rust debugging is disabled',
        vim.log.levels.WARN
    )
end

local custom_attach = require("keymaps/rust_tools")

local opts = {
    tools = { -- rust-tools options
        autoSetHints = true,
        runnables = {
            -- whether to use telescope for selection menu or not
            use_telescope = true
        },
        debuggables = {
            use_telescope = true
        },
        -- executor = require("rust-tools/executors").termopen,
        inlay_hints = {
            -- `auto` turns rust-tools' own hints on when rust-analyzer is ready. They
            -- would sit on top of the built-in vim.lsp.inlay_hint (enabled in
            -- settings.lua) and show every hint twice, so leave them off.
            auto = false,
            only_current_line = false,
            only_current_line_autocmd = "CursorHold",
            show_parameter_hints = true,
            parameter_hints_prefix = " 👈 ",
            show_variable_name = true,
            other_hints_prefix = " 👉 ",
            max_len_align_padding = 1,
            right_align = false,
            right_align_padding = 7,
            highlight = "Comment",
        },
        hover_actions = {
            -- the border that is used for the hover window
            -- see vim.api.nvim_open_win()
            border = {
                {"╭", "FloatBorder"}, {"─", "FloatBorder"},
                {"╮", "FloatBorder"}, {"│", "FloatBorder"},
                {"╯", "FloatBorder"}, {"─", "FloatBorder"},
                {"╰", "FloatBorder"}, {"│", "FloatBorder"}
            },

            -- whether the hover action window gets automatically focused
            auto_focus = false
        },

    },
    -- all the opts to send to nvim-lspconfig
    -- these override the defaults set by rust-tools.nvim
    -- see https://github.com/neovim/nvim-lspconfig/blob/master/doc/server_configurations.md#rust_analyzer
    server = {
        -- on_attach is a callback called when the language server attachs to the buffer
        on_attach = custom_attach,

        -- we assume all project are made by cargo, but just in case pure rust files are used
        -- we make a binding [,rs] comma rs to startstandalone server and kill rust analyzer
        standalone = false,

        settings = {
            -- to enable rust-analyzer settings visit:
            -- https://github.com/rust-analyzer/rust-analyzer/blob/master/docs/user/generated_config.adoc
            ["rust-analyzer"] = {
                -- enable clippy on save
                checkOnSave = true,
                -- enable inlay hints
                inlayHints = {
                    enable = true,
                }
            }
        }
    },
    dap = {
        -- adapter = false tells rust-tools not to register the "rt_lldb" adapter at all
        adapter = codelldb_path
            and require('rust-tools.dap').get_codelldb_adapter(codelldb_path, liblldb_path)
          or false

    }
}

require('rust-tools').setup(opts)
