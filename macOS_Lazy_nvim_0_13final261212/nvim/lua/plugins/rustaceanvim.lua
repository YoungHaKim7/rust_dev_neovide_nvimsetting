-- rustaceanvim has no setup(): it reads vim.g.rustaceanvim when a Rust file is opened.
-- lazy_specs.lua therefore calls this from the spec's `init`, which runs before the plugin loads.
local custom_attach = require("keymaps/rustaceanvim")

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
        'rustaceanvim: no CodeLLDB extension found under ~/.vscode/extensions, Rust debugging is disabled',
        vim.log.levels.WARN
    )
end

-- A function, so that require('rustaceanvim.config') only runs once the plugin is on the runtimepath.
vim.g.rustaceanvim = function()
    return {
        tools = {
            -- options applied to the hover action and other floating windows
            -- see vim.api.nvim_open_win()
            float_win_config = {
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

        -- all the opts to send to the rust-analyzer language server
        -- see https://github.com/rust-lang/rust-analyzer/blob/master/docs/user/generated_config.adoc
        server = {
            -- on_attach is a callback called when the language server attachs to the buffer
            on_attach = custom_attach,

            default_settings = {
                -- to enable rust-analyzer settings visit:
                -- https://github.com/rust-lang/rust-analyzer/blob/master/docs/user/generated_config.adoc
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
            -- adapter = false tells rustaceanvim not to register a debug adapter at all
            adapter = codelldb_path
                and require('rustaceanvim.config').get_codelldb_adapter(codelldb_path, liblldb_path)
              or false

        }
    }
end
