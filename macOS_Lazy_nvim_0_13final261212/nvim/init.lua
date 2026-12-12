-- Compat: built-ins that were renamed or removed in Nvim 0.11-0.13 but are still called by
-- older plugins (nvim-bufferline, nvim-web-devicons, lspconfig, rust-tools, ...), which
-- floods startup and :checkhealth vim.deprecated with warnings, or breaks the plugin.
-- Point the old names at their replacements so those plugins keep working and stay quiet.
vim.F.if_nil = vim.nonnil
if vim.uri and vim.uri.from_fname then
  vim.uri_from_fname = vim.uri.from_fname
end
if not vim.tbl_islist then
  vim.tbl_islist = vim.islist
end
if not vim.lsp.get_active_clients then
  vim.lsp.get_active_clients = vim.lsp.get_clients
end
if not vim.lsp.diagnostic.get_line_diagnostics then
  ---@param bufnr? integer
  ---@param line? integer 0-based line number
  vim.lsp.diagnostic.get_line_diagnostics = function(bufnr, line)
    return vim.diagnostic.get(bufnr or 0, { lnum = line or vim.fn.line(".") - 1 })
  end
end
if not vim.lsp.util.jump_to_location then
  ---@param location lsp.Location|lsp.LocationLink
  vim.lsp.util.jump_to_location = function(location, offset_encoding, reuse_win)
    return vim.lsp.util.show_document({
      uri = location.targetUri or location.uri,
      range = location.targetSelectionRange or location.range,
    }, offset_encoding, { reuse_win = reuse_win }) ~= nil
  end
end
-- Nvim 0.13 requires offset_encoding here; older callers (rust-tools) leave it out
for _, name in ipairs({ "make_position_params", "make_range_params" }) do
  local original = vim.lsp.util[name]
  vim.lsp.util[name] = function(arg, offset_encoding)
    return original(arg, offset_encoding or "utf-16")
  end
end

require("globals")
require("vim_g")
require("settings")
require("mappings")
require("autocmd")

-- Install Plugins (lazy.nvim)
require("lazy_specs")

-- LSP config
require("lspconfig")
require'lspconfig'.pyright.setup{}
require'lspconfig'.clangd.setup{}
require'lspconfig'.asm_lsp.setup{}
require'lspconfig'.jdtls.setup{ cmd = { 'jdtls' } }
require'lspconfig'.zls.setup{}
-- require'lspconfig'.rust_analyzer.setup{
--   settings = {
--     ['rust-analyzer'] = {
--       diagnostics = {
--         enable = true;
--       }
--     }
--   }
-- }

-- Theme
require("theme")
require("theme/tokyonight")
require("theme/dracula")

-- inlayhints
require("inlayhints/clangd_extensions")

-- backup & undo
require("undo_swap")

-- vim.opt.guifont = "Hack Nerd Font Mono:30"
