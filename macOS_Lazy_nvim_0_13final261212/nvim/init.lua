-- Compat: built-ins that were renamed or removed in Nvim 0.11-0.13 but are still called by
-- older plugins (nvim-bufferline, nvim-web-devicons, telescope-ui-select, toggleterm, ...),
-- which floods startup and :checkhealth vim.deprecated with warnings.
-- Point the old names at their replacements so those plugins keep working and stay quiet.
vim.F.if_nil = vim.nonnil
if vim.uri and vim.uri.from_fname then
  vim.uri_from_fname = vim.uri.from_fname
end
-- Compat: Nvim 0.13 hands a Tree-sitter query handler a list of nodes per capture, where it used to
-- hand one node. The archived master branch of nvim-treesitter indexes the single node in its own
-- handlers, so parsing Markdown with a code fence or Bash with a heredoc raised "attempt to call
-- method 'range' (a nil value)" (rust-analyzer hover popups, READMEs). Hand them the first node.
local ts_handlers = {
  ["nth?"] = true,
  ["is?"] = true,
  ["kind-eq?"] = true,
  ["set-lang-from-mimetype!"] = true,
  ["set-lang-from-info-string!"] = true,
  ["downcase!"] = true,
}
local ts_query = require("vim.treesitter.query")
for _, register in ipairs({ "add_directive", "add_predicate" }) do
  local register_handler = ts_query[register]
  ts_query[register] = function(name, handler, opts)
    if ts_handlers[name] then
      local single_node = handler
      handler = function(match, pattern, source, pred, metadata)
        return single_node(setmetatable({}, { __index = function(_, id)
          local nodes = match[id]
          return type(nodes) == "table" and nodes[1] or nodes
        end }), pattern, source, pred, metadata)
      end
    end
    return register_handler(name, handler, opts)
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
-- Nvim 0.11+ API; the server definitions come from the nvim-lspconfig plugin on the runtimepath.
-- rust-analyzer is set up by rustaceanvim (see lua/plugins/rustaceanvim.lua).
-- vim-tabby's client speaks UTF-16 positions and attaches to every buffer. Ask the servers enabled
-- below for UTF-16 as well; when clients in one buffer disagree, :checkhealth vim.lsp warns.
vim.lsp.config("*", { capabilities = { general = { positionEncodings = { "utf-16" } } } })
-- clangd's own definition sends a legacy offsetEncoding list with UTF-8 first, which wins over the above.
vim.lsp.config("clangd", { capabilities = { offsetEncoding = { "utf-16" } } })
vim.lsp.config("jdtls", { cmd = { "jdtls" } })
-- Only enable a server whose binary is installed; :checkhealth vim.lsp warns about the rest.
local servers = {
  clangd = "clangd",
  pyright = "pyright-langserver",
  asm_lsp = "asm-lsp",
  jdtls = "jdtls",
  zls = "zls",
}
local installed = {}
for name, binary in pairs(servers) do
  if vim.fn.executable(binary) == 1 then
    table.insert(installed, name)
  end
end
vim.lsp.enable(installed)

-- Theme
require("theme")
require("theme/tokyonight")
require("theme/dracula")

-- inlayhints
require("inlayhints/clangd_extensions")

-- backup & undo
require("undo_swap")

-- vim.opt.guifont = "Hack Nerd Font Mono:30"
