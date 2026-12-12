local nnoremap = require("utils/nnoremap")

local custom_attach = function(_,bufnr)

    -- Neovide Productive Keybindings
    if vim.fn.has('macunix') == 1 and vim.fn.exists('neovide') == 1 or vim.fn.has('gui_running') == 1 then
        nnoremap([[<C-'>]], [[:lua vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())<CR>]], true)
        nnoremap("<C-x>", [[:lua require'dap'.toggle_breakpoint()<CR>]], true)
        nnoremap([[<C-\>]], [[:RustLsp parentModule<CR>]], true)
        nnoremap([[<C-[>]], [[:RustLsp moveItem down<CR>]], true)
        nnoremap([[<C-]>]], [[:RustLsp moveItem up<CR>]], true)
        nnoremap([[<C-F1>]], [[:lua require'dap'.continue()<CR>]], true)
        nnoremap([[<C-F2>]], [[:lua require'dap'.step_over()<CR>]], true)
        nnoremap([[<C-F3>]], [[:lua require'dap'.step_into()<CR>]], true)
        nnoremap([[<C-F4>]], [[:lua require'dap'.step_out()<CR>]], true)
        nnoremap([[<C-F5>]], [[:lua require'dap'.close()<CR>]], true)
        vim.keymap.set("n", "<Leader>a", function() vim.cmd.RustLsp('codeAction') end, { buffer = bufnr })
        vim.keymap.set("n", "<Leader>v", function() vim.cmd.RustLsp({ 'hover', 'actions' }) end, { buffer = bufnr })
        nnoremap([[<C-`>]], [[:lua require'dapui'.toggle()<CR>]], true)
        nnoremap([[<C-F8>]], [[:lua require'dap'.repl.close()<CR>]], true)
        nnoremap([[<C-c>]], [[:RustPlay<CR>]], true)
    else
        nnoremap([[<leader>']], [[:lua vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())<CR>]], true)
        nnoremap("<leader>x", [[:lua require'dap'.toggle_breakpoint()<CR>]], true)
        nnoremap([[<leader>\]], [[:RustLsp parentModule<CR>]], true)
        nnoremap("<leader>[", [[:RustLsp moveItem down<CR>]], true)
        nnoremap("<leader>]", [[:RustLsp moveItem up<CR>]], true)
        nnoremap([[<leader><F1>]], [[:lua require'dap'.continue()<CR>]], true)
        nnoremap([[<leader><F2>]], [[:lua require'dap'.step_over()<CR>]], true)
        nnoremap([[<leader><F3>]], [[:lua require'dap'.step_into()<CR>]], true)
        nnoremap([[<leader><F4>]], [[:lua require'dap'.step_out()<CR>]], true)
        nnoremap([[<leader><F5>]], [[:lua require'dap'.close()<CR>]], true)
        nnoremap([[<leader>`]], [[:lua require'dapui'.toggle()<CR>]], true)
        nnoremap([[<leader><F8>]], [[:lua require'dap'.repl.close()<CR>]], true)
        nnoremap([[<leader>c]], [[:RustPlay<CR>]], true)
    end
    -- Available CMD keys as of now
    --   '
    -- F9, F10, F11, F12

    -- Productive Rust Bindings Run and Test Under Cursor (:RustRun and :RustTest come from rust.vim)
    nnoremap([[<F1>]], [[:RustRun<CR>]], true)
    nnoremap([[<F2>]], [[:RustTest<CR>]], true)
    -- works only with rust analyzer , we can choose what test to run
    nnoremap([[<F3>]], [[:RustLsp runnables<CR>]], true)
    nnoremap([[<F5>]], [[:RustLsp debuggables<CR>]], true)
    -- Reload Workspace (rust-analyzer also reloads by itself when Cargo.toml is saved)
    nnoremap([[<F7>]], [[:RustAnalyzer restart<CR>]], true)
    nnoremap([[<F8>]], [[:lua require'dap'.repl.toggle()<CR>]], true)
    nnoremap([[<F9>]], [[:!cargo test -- --ignored<CR>]], true)
    nnoremap([[,rt]], [[:RustLsp runnables<CR>]], true)
    nnoremap([[,rd]], [[:RustLsp debuggables<CR>]], true)
    nnoremap([[,em]], [[:RustLsp expandMacro float<CR>]], true)

    -- Rust File Only
    -- A standalone .rs file gets its own rust-analyzer automatically, so the old
    -- RustStartStandaloneServerForBuffer binding is no longer needed.
end

return custom_attach
