# zig fix(261212)

- `zig init` produced no files there (I had its output hidden), so that last run parsed empty buffers and proves nothing. Rerunning it visibly.

Real files parse cleanly, with one exception: the `build.zig.zon` written by Zig 0.17 has one node the pinned grammar (from December 2024) doesn't know. Finding which construct, since that decides how much it matters.

Both are Zig-toolchain facts, not config problems: the parse error is a single missing token at the very end of the `.zon` file (so at worst slightly imperfect colouring there), and the one diagnostic zls reports in the generated project is exactly what the Zig compiler itself reports for it.

Wrapping up: confirming exactly which files changed compared with the snapshot, then cleaning up my scratch files.

Exactly three files changed and the lock file is untouched.

One gap before I close: I switched rust-analyzer and zls to a different position encoding, but my completion check for Zig predates that change, and I haven't regression-tested Rust features on a real Cargo project since. Doing both now, since Rust is your main language and a position bug there would be costly.

My Rust check script failed on one of its own lookups (it didn't find `add(` where it expected). Finding out what the buffer actually looked like at that moment.

Off-by-one in my script: the call is on line 6, not 5. Rewriting it to find lines instead of hardcoding them.

Rust regression is good on a real Cargo project with Chinese text before the targets: hover, references, symbols, code actions, formatting and the type-error diagnostic (at the right column) all work on the new encoding. Two readings from that run need a second look before I accept them: my script read the go-to-definition reply as "no line", and it counted zero inlay hints.

Go-to-definition is correct (the reply is a link pointing at line 1, column 3; my script had read the wrong field). The inlay-hint count needs a proper look: my script also misread Neovim's hint list, so I'll read the hints straight from the buffer's extmarks and look at the server's reply in detail.

rust-analyzer does return hints (10 on code that has any); the "0 placed" was again my headless test, which edits the buffer through the API without firing the events that make Neovim refresh hints. Checking the placement with a forced refresh, and at the same time re-doing the Zig completion check and format-on-save now that the encoding and highlighting have changed.

Two slips in my test scripts (a stray invalid line, and a namespace name that doesn't match in this Neovim). Fixing both and capturing their error output this time.

Zig completion is confirmed on the new encoding (54 real `std.debug` items, 30 snippets, even with Chinese text before the cursor). The format-on-save retest tripped over my own test's file-juggling, and the inlay-hint count again reads 0 in headless mode, where Neovim isn't given the events it normally uses to refresh. Checking hint placement in a real terminal for both languages, and redoing format-on-save with a plain save.

Rust hints are right in a real terminal: 7 hints, and the three on the line with the Chinese identifier (`: u32`, `factor:`, `value:`) sit at the correct columns. That confirms the encoding change is safe for Rust.

The Zig run needs one more pass: I moved the cursor right after the edit, before zls had re-analysed, and Neovim only re-requests hints on movement. Adding a move after the wait, and running the plain-save format check.

Two things to chase, both Zig-specific, and I won't assume either is a test bug until I've checked:

- **Format-on-save now reports `zig fmt returned error`** and left the file unformatted. This worked in my earlier test, before today's changes, so it could be a regression.
- **Hints still show just one.** I suspect my test file again (I used a Chinese identifier, which Zig doesn't allow), but will redo it with valid Zig.

Both explained, neither a regression:

- **Format-on-save:** `zig fmt --stdin --ast-check` (what zig.vim runs on save) refuses the file because of a Zig compiler check, `unused local constant`, in my test content. That's zig.vim's long-standing design: if the file fails Zig's AST checks (an unused variable, for example), it is saved unformatted and you get that message. It has nothing to do with today's changes. The LSP formatter (`,f`) doesn't run that check and did format the same content earlier.
- **Hints:** same Chinese-identifier mistake in my test file.

Redoing both with valid Zig.

Both confirmed with valid Zig: 7 inlay hints at the correct positions (including on lines with Chinese text), and format-on-save formats the file on disk with no messages.

Everything is verified. Cleaning up my scratch files and checking nothing of mine is left running.

Before I write this up: my Rust regression run printed an empty result for rename, which I had only read at the request level. I won't claim rename and code actions are fine until I've seen their edits applied to the buffer, so checking that (plus updating the memory index).

My script hard-coded a line number again (off by one, since I'd added a line). Also one stray `rust-analyzer` is listed; I need to make sure it's my test's and not yours before touching it.

That process had already exited on its own, so nothing to clean up. Rerunning the rename and code-action test with lines found dynamically.

Rust edits land correctly on the new encoding too: rename from the call on the line with the Chinese identifier renamed both the definition and the call, and the "insert explicit type" action produced `let n: u32 = 1;`.

The Zig setup works end to end on zig 0.17.1 / zls 0.17.0, with one real defect, now fixed. Restart Neovim to load the changes.

**Zig, verified after the changes**
- zls attaches in a project folder, in a lone `.zig` file and in `.zon` files.
- Hover, completion with snippets, inlay hints and diagnostics all work, including on lines with Chinese text before the target.
- `,f` formats through zls, and saving runs `zig fmt`.
- `:make` runs `zig build`.
- `:checkhealth` in a Zig file shows only the two items already there: the headless-only "Graphics protocol" line and the optional `tree-sitter` CLI.

**What I changed**
1. **Zig Tree-sitter parser** (`"zig"` added in [lazy_specs.lua](/Users/gy/.config/nvim/lua/lazy_specs.lua), parser installed). CMD+T failed in Zig files with "No parser for the current buffer"; it works now. Zig files are also Tree-sitter highlighted, like your other languages except c and rust, so functions, calls and parameters are coloured. To keep the old look, add `"zig"` to `highlight.disable`.
2. **One position encoding for all language servers** (two lines in [init.lua](/Users/gy/.config/nvim/init.lua)). `:checkhealth vim.lsp` warned "buffers attached to multiple clients with different position encodings" in any file with a language server, because Tabby's client uses UTF-16 and zls, rust-analyzer and clangd used UTF-8. All now use UTF-16. In Rust and C, hover, references, go-to-definition, rename, code actions, inlay hints, diagnostics and formatting still land correctly.
3. **Tabby** ([tabbyai.lua](/Users/gy/.config/nvim/lua/plugins/tabbyai.lua)). Its text-changed handler raised `position_encoding: expected string, got nil` in every file type, because the plugin uses a call Neovim 0.13 changed. It is silent now.

**Found, left for you to decide**
- **Tabby has no server.** Its agent fails a health check every 30 seconds (log only), so it cannot produce suggestions. If you don't use it, removing the `TabbyML/vim-tabby` line drops an `npx` process from every session.
- **Loose `.rs` files.** rustaceanvim prints an info notice and rust-analyzer's "health status is [error]: Failed to discover workspace" warnings; rust-tools was silent. One option turns the warnings off but also hides them inside Cargo projects. Say if you want that.
- **`:w` in Zig can say `zig fmt returned error`.** zig.vim refuses to format files that fail Zig's checks, such as an unused variable, and saves them unformatted. `,f` still formats them.
- **Comments auto-continue in Zig buffers** (Enter inside a `//` comment starts a new one), the same as in Rust, despite your global setting against it.

**Corrections**
During this I reported two Zig defects that were faults in my own probes: that identifiers get no colour, and that the theme's language-server colours were empty. Neither is true. A brief "hang" was my test script's syntax error.

The pre-change config is saved as `nvim-config-before-zig-review.tar.gz` in `~/.config/nvim-backup-2026-12-12/`.
