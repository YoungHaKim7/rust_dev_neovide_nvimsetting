--- Add config here. Example config:
vim.g.tabby_inline_completion_keybinding_accept = '<C-b>'

-- vim-tabby 2.0.2 talks to its server with calls that Nvim 0.13 changed:
-- make_position_params() without a position encoding (now an error) and the dot form
-- client.request() / client.notify() / client.cancel_request() (deprecated). Its TextChangedI
-- handler therefore raised "position_encoding: expected string, got nil" on every insert-mode edit.
-- The plugin's own three functions, with those calls in their current form.
local nvim_lsp = require("tabby.lsp.nvim_lsp")

function nvim_lsp.request_inline_completion(params)
  local client = vim.lsp.get_clients({ name = "tabby" })[1]
  if not client then
    return 0
  end
  local inline_completion_params = vim.lsp.util.make_position_params(0, client.offset_encoding)
  inline_completion_params.context = {}
  inline_completion_params.context.triggerKind = params.trigger_kind
  local request_id
  _, request_id = client:request("textDocument/inlineCompletion", inline_completion_params, function(_, result)
    vim.fn["tabby#lsp#nvim_lsp#CallInlineCompletionCallback"](request_id, result)
  end)
  return request_id
end

function nvim_lsp.notify_event(params)
  local client = vim.lsp.get_clients({ name = "tabby" })[1]
  if client then
    client:notify("tabby/telemetry/event", params)
  end
end

function nvim_lsp.cancel_request(id)
  if id > 0 then
    local client = vim.lsp.get_clients({ name = "tabby" })[1]
    if client then
      client:cancel_request(id)
    end
  end
end
