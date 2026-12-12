# neovim 0.13 fix
- The pasted output is 2498 lines and I've only seen the first third, all of it the same `vim.F.if_nil` warning coming from plugins. Let me check the rest for distinct issues and anything in your own config.

The health output has five distinct findings. One of them is suspicious: the `vim.uri_from_fname` deprecation traces into `/Users/gy/.config/nvim/lua/lspconfig/`, which is a full vendored copy of the lspconfig plugin sitting inside your config. Let me read the config to see how it's wired up.

This explains the `vim.uri_from_fname` warning: `lua/lspconfig.lua` plus `lua/lspconfig/` are a stale vendored copy of the whole nvim-lspconfig plugin living in your config, shadowing the lazy-managed one. Let me verify that and read the rest of the config.

Status so far: the health output contains five distinct findings, and the wall of identical `vim.F.if_nil` traces is a single warning repeated by ~7 plugins' own code, not by your config. I've also found that `lua/lspconfig.lua` and `lua/lspconfig/` are a stale copy of the whole lspconfig plugin dropped into your config, and that my diagnostic headless Neovim launch is hanging, which I'm looking into now.

Three things confirmed since the last update:

- **The hang was my own malformed diagnostic command, not your config.** I've stopped it; nothing of yours was touched.
- **`dap` ❌**: [rusty-tools.lua](/Users/gy/.config/nvim/lua/plugins/rusty-tools.lua) hard-codes CodeLLDB `1.12.1`, but the installed extension is `1.12.3`.
- **`fidget` ⚠️**: your config already has `avoid = {'NvimTree'}`. The check is testing a different, deprecated `enable` option, so it fires regardless of what you set in `avoid`.

I still need to see which lspconfig copy actually loads, so I'm running a cleaner diagnostic and reading the rest of the config.

A new and more serious problem turned up: with your config, Neovim exits startup with an error every launch.

```
remote: Repository not found.
fatal: repository 'https://github.com/phaazon/hop.nvim.git/' not found
Error in /Users/gy/.config/nvim/init.lua:
Too many rounds of missing plugins
Plugin hop.nvim is not installed
```

`hop.nvim` is never installed and lazy.nvim retries the clone on every start. Separately, a check against Neovim 0.13's built-ins shows three functions your keymaps call no longer exist: `vim.lsp.diagnostic.goto_prev`/`goto_next` and `vim.lsp.buf.formatting`. I'm confirming the hop replacement and re-running the diagnostic (my script had a bug of its own).

Root cause found for why the config misbehaves overall: the `hop.nvim` URL in [lazy_specs.lua](/Users/gy/.config/nvim/lua/lazy_specs.lua) points at a repository that no longer exists (`phaazon/hop.nvim`). lazy.nvim errors out, which aborts `init.lua` at line 8, so nothing after it runs: no LSP servers, no colorscheme, no undo/backup setup. The maintained fork is `smoka7/hop.nvim`.

I also confirmed every `lspconfig.*` module loads from the vendored copy in your config, never from the plugin. I'm going to take a backup and start fixing, beginning with those two.

Backup is in place at `/Users/gy/.config/nvim-backup-2026-12-12/` (full config tarball plus the current `lazy-lock.json`), so everything below can be rolled back.

One thing worth flagging before I touch lspconfig: the vendored copy is older than the plugin and it has been masking a deprecation notice. The real plugin warns on Neovim 0.11+ that the `require('lspconfig')` setup API is itself deprecated. Removing the copy will make that notice appear. I'm checking how much of it your config can shed.

Upstream check done, and it changes the plan for the `vim.F.if_nil` wall: it can't be fixed by updating plugins. I fetched each flagged plugin's upstream and grepped the traced files:

| Plugin | Commits behind | Deprecated calls upstream |
|---|---|---|
| telescope.nvim | 30 | fixed (8 → 0) |
| nvim-lspconfig | 453 | still present |
| nvim-web-devicons | 33 | still present |
| toggleterm.nvim | 3 | still present |
| plenary.nvim | 2 | still present |
| nvim-bufferline.lua | 0 | still present |
| telescope-ui-select.nvim | 0 | still present |

Starting the fixes now: the dead hop URL first, then the vendored lspconfig copy.

Both fixes took: `hop.nvim` is now installed and every `lspconfig.*` module loads from the real plugin. That means the rest of `init.lua` (LSP, colorscheme, undo) is executing for the first time on 0.13, so I'm sifting the startup messages for what breaks next.

A third real bug showed up, only visible now that startup completes: opening any file whose language has no tree-sitter parser installed throws an error every time.

```
.../rainbow-delimiters.nvim/lua/rainbow-delimiters/lib.lua:202:
attempt to index local 'parser' (a nil value)
```

I reproduced it on `.py` and `.zig` files. Reading the plugin code to see whether it's an upstream bug or a config problem.

The rainbow-delimiters crash is an upstream bug that's already fixed upstream: commit `d16a14e fix: check for nil return of vim.treesitter.get_parser`. Your pinned copy is 61 commits behind, so that one is a plugin update rather than a config change.

Also found: `:Telescope lsp_code_actions`, bound to `<leader>a` / `<D-a>` for code actions, no longer exists in the pinned telescope. Checking what replaced it and whether fidget's check was fixed upstream.

Upstream fixed the fidget warning too: newer fidget "got rid of nvim-tree and xcodebuild-nvim integrations", which deletes the faulty check. And telescope's changelog confirms `lsp_code_actions` was deliberately removed in favour of `vim.lsp.buf.code_action`, which your setup already routes through telescope-ui-select.

So the plan is now: fix the config files, then update just the two plugins with confirmed upstream fixes (rainbow-delimiters, fidget). Making the config edits.

Progress: the config edits so far are done — hop URL, LSP keymaps moved off removed functions, `<leader>a`/`<D-a>` code actions, `,f` formatting, and the CodeLLDB path now auto-detects the installed version instead of pinning `1.12.1`.

Next I'm adding a small compatibility block for the `vim.F.if_nil` warning you pasted. Six plugins call it and haven't fixed it upstream, and Neovim's own advised replacement is `vim.nonnil`, so pointing the old name at the new function is a direct swap. I'll verify it actually silences the warning before reporting it as done.

Both plugin updates applied cleanly, and the lock file diff shows exactly three changed entries (rainbow-delimiters, fidget, plus the new hop). One of the rainbow-delimiters commits removed its legacy strategy code, so I'm now running a fresh session to verify nothing regressed: startup, opening files, and a full `:checkhealth` like the one you pasted.

Startup is clean and files open without errors now. (The `E216` in my output is nvim-tree's own `silent!` clearing of a netrw group that no longer exists in 0.13; it never reaches the screen, so I'm leaving it.)

Running the full `:checkhealth` to compare against what you pasted.

My capture script quit before `checkhealth` finished (the health checks run asynchronously). That's a bug in my script, not your config. Fixing it and re-running.

The full `:checkhealth` is now clean on the items from your paste:

- `vim.deprecated`: ✅ "No deprecated functions detected" (was 2 warnings, the whole first 930 lines of your paste)
- `dap`: ✅ finds the CodeLLDB adapter (was ❌)
- `fidget`: ✅ (was ⚠️)
- `hop`, `rainbow-delimiters`: ✅ (new sections, both healthy)

Two remaining items in the output are environment rather than config, which I'll cover in the summary. Before I wrap up, I'm testing the keymaps I rewrote against a live language server, since "no error at startup" doesn't prove they work.

Same mistake in my test script as before (it returned to the quit command before the wait finished). Nothing ran, so nothing was learned from that attempt. Rewriting it to wait synchronously.

The keymaps pass against a live clangd: `,f`, `<C-,>` and `<C-.>` run with no errors. The Rust test exposed one more real break, this time in plugin code rather than yours:

```
.../rust-tools.nvim/lua/rust-tools/inlay_hints.lua:153:
attempt to call field 'get_active_clients' (a nil value)
```

rust-tools calls `vim.lsp.get_active_clients`, which Neovim 0.13 has removed, so it throws in every Rust buffer. Your readme records that this exact line was hand-patched in the old packer install, and that patch was lost in the move to lazy.nvim. Reading the plugin to pick the right fix.

rust-tools turns out to be the plugin most affected by 0.13: it's unmaintained (last commit January 2024) and uses several functions Neovim has since removed. Besides the inlay-hints crash on attach, the same removed function is in `:RustReloadWorkspace` (F7), and the code-action group uses another removed one. I'm checking exactly which calls break, so I fix the real failures and don't patch things that still work.

This is bigger than one crash. rust-tools calls a whole set of Neovim functions that 0.11–0.13 removed or changed, including calling `client.request(` with dot syntax throughout, which the rewritten client no longer supports. I'm checking the full list before deciding how much is sensible to patch versus flag for you.

A useful correction to my own earlier reading: I assumed from the source that rust-tools' old `client.request(...)` call style would fail on 0.13, but a live test against rust-analyzer shows it does not error. So the real, verified breakages are narrower: the removed `get_active_clients` (fires automatically on attach), `tbl_islist`, `get_line_diagnostics`, and `jump_to_location`.

I'm now testing what happens with just those restored, to see whether the author's original inlay hints work again or clash with Neovim's native ones.

Status update: everything from your original `:checkhealth` paste is fixed and verified. The remaining work is one thing my live Rust test turned up, which the paste couldn't show: rust-tools throws in every Rust buffer on Neovim 0.13. I'm working out whether the author's original inlay hints can be kept alongside Neovim's native ones or whether they clash, so I pick the right fix rather than guessing.

That settles the inlay hints question with evidence rather than guesswork:

- **As configured now**: rust-tools crashes on attach, and Neovim's native hints are the only ones showing (1 hint, working).
- **If I just restore the missing function**: rust-tools' hints come back in the author's style (`sum 👉 u32`), but the native hint stays too, so every Rust hint would appear twice. It also triggers another deprecation.

So the right fix is to turn rust-tools' own hints off and keep the native ones your `settings.lua` already enables. Before I write that, I'm confirming which other rust-tools commands fail today, so I only add compat for real failures.

Confirmed a second automatic failure: saving any `Cargo.toml` throws from rust-tools' reload hook.

```
BufWritePost Autocommands for "*/Cargo.toml":
.../rust-tools/workspace_refresh.lua:11: attempt to call field 'get_active_clients' (a nil value)
```

So I'm making three small changes: turn off rust-tools' own inlay hints, repoint the two inlay-toggle keys to Neovim's native toggle, and extend the compat block in `init.lua` with aliases for the removed functions (the same rename-to-replacement pattern as the `vim.F.if_nil` one).

Mixed results, so being precise about it:

- **Fixed and verified**: no error when opening a Rust file, and saving `Cargo.toml` no longer throws. The native inlay toggle works (`true → false → true`).
- **Not fixed**: the code-action group still fails, now one call later. Neovim 0.13 also made an argument mandatory that rust-tools omits.
- **A regression I introduced**: with the function restored, rust-tools' own hints now render again on top of the native ones, so hints are doubled, and the `autoSetHints = false` switch didn't stop them.

I'm finding out how this version of rust-tools actually enables its hints, so I can turn them off properly or back the change out.

Found it: this version of rust-tools has no `autoSetHints` option at all (it's a leftover in the config and was being ignored). The real switch is `tools.inlay_hints.auto`. I'm correcting that and adding a default for the argument 0.13 made mandatory, then re-testing the Rust commands.

Second pass is good:

- Opening a Rust file: no error, rust-tools' own hints gone (0), native hints showing (1), toggle works.
- Saving `Cargo.toml`: no error.
- `:RustParentModule`: now jumps from `sub.rs` to `lib.rs`.
- Code action group: no error, but no popup either, so that one is unproven. It may just be that there were no actions to offer at that cursor position. Testing it on a position that definitely has actions.

The code action popup works: rust-tools opens its window with "Convert to tuple struct / Add `#[derive]` / Generate impl for `Point`". So code actions, parent module and the Cargo.toml reload are all restored.

Since `init.lua` changed again after my earlier check, I'm running the complete verification pass one final time before reporting.

Final verification passed, and I've diffed the whole config against the backup to confirm only the intended files changed. Cleaning up my scratch files and saving one note for future sessions.

The config was not starting at all, and that was behind most of what you pasted. It now starts cleanly, and a fresh `:checkhealth` is clean of everything in your paste. Restart Neovim (including the ZCode editor sessions) to pick up the changes.

## Your `:checkhealth`, before and after

| Section | Before | After |
|---|---|---|
| `vim.deprecated` | 2 warnings, about 930 lines of traces | ✅ none |
| `dap` | ❌ adapter not executable | ✅ |
| `fidget` | ⚠️ nvim-tree integration | ✅ |
| `vim.health` | ⚠️ `ulimit -n` low | depends on the terminal, see below |
| `nvim-treesitter` | ⚠️ `tree-sitter` not found | unchanged, optional |

## What was broken

- **Startup aborted.** `hop.nvim` pointed at `phaazon/hop.nvim`, which no longer exists. lazy.nvim errored out and `init.lua` stopped at line 8, so LSP servers, colorscheme and undo setup never ran. I switched to the maintained fork `smoka7/hop.nvim`.
- **A stale copy of the whole lspconfig plugin sat in your config.** `lua/lspconfig.lua` and `lua/lspconfig/` (368 files) were an older copy that shadowed the real plugin. I moved them out.
- **Opening files errored.** Any file without a tree-sitter parser (reproduced on `.py` and `.zig`) threw from rainbow-delimiters. I updated that plugin, which has the fix upstream.
- **Keymaps called functions 0.13 removed.** `<C-,>`, `<C-.>`, `[d`, `]d`, `,f` and `<leader>a`/`<D-a>` now use the current equivalents.
- **The debugger path was pinned** to CodeLLDB 1.12.1; 1.12.3 is installed. It now detects the installed version.
- **rust-tools errored in every Rust buffer** and on every `Cargo.toml` save. Code actions and parent-module jump were also broken.

## Things that behave differently now

- **Rust inlay hints use Neovim's native style**, without the 👈/👉 prefixes. Restoring rust-tools' own hints showed every hint twice, so I turned them off. `<C-'>` and `<leader>'` now toggle the native hints.
- **One deprecation message now appears at startup**: `The require('lspconfig') "framework" is deprecated`. The stale copy was hiding it. It comes from rust-tools, so it stays until rust-tools is replaced.

I extended the compat block at the top of `init.lua` to alias the removed functions older plugins still call. `vim.F.if_nil` cannot be fixed by updating: I checked upstream for all six plugins and only telescope has fixed it.

## Verified and not verified

Verified headless against live clangd and rust-analyzer:
- startup;
- opening files;
- the keymaps above;
- a full `:checkhealth`;
- Rust code actions, parent-module jump and `Cargo.toml` save.

Not tested:
- the Neovide `<D-…>` keymaps;
- telescope pickers interactively;
- an actual debug session;
- other rust-tools commands (runnables, hover actions, move item).

## Left for you

- **File limit:** your terminal reported 256. Add `ulimit -n 8192` to `~/.zshrc`.
- **Tree-sitter CLI:** only needed for `:TSInstallFromGrammar`; `brew install tree-sitter` if you want it.
- **Language servers not installed:** `pyright-langserver`, `zls`, `asm-lsp` and `jdtls` are configured in `init.lua` but missing, so Python, Zig, asm and Java will have no LSP.
- **rust-tools is unmaintained** (last commit January 2024) and incompatible with 0.13 without the compat block. The lasting fix is migrating to rustaceanvim, which changes keymaps, so I left that as your call.
- **Headless artifact:** my run shows `vim.health ❌ Graphics protocol` only because there is no terminal. Your paste shows it as OK.

I noticed but did not change three things:
- nvim-dap-ui v4 ignores the `sidebar`/`tray`/`mappings` options in `plugins/dap-ui.lua`.
- `<leader>s` is mapped twice in `keymaps/telescope.lua`.
- gitsigns has `debug_mode = true`.

## Rollback

The config is not under git, so I backed it up first to `~/.config/nvim-backup-2026-12-12/`. It holds the original tarball, the old `lazy-lock.json` and the lspconfig copy. Only rainbow-delimiters and fidget were updated, plus hop added. Delete the folder once you are satisfied.

I also saved a short note for future sessions on testing this config headless and where the backup is.

Sources:
- [smoka7/hop.nvim](https://github.com/smoka7/hop.nvim)
