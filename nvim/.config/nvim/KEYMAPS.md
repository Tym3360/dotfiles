# Neovim Keymap Cheat Sheet

> Leaders: `<leader>` = **Space** · `<localleader>` = **`\`**
> Press `<leader>?` at any time for buffer-local keymaps (which-key)
> Press `<leader>` alone and wait — which-key pops up a menu of all prefix maps

---

## Harpoon — jump to key files
| Key | Action |
|---|---|
| `<leader>ha` | Add current file to harpoon list |
| `<leader>hm` | Toggle quick menu (edit list in-place) |
| `<leader>h1..h4` | Jump to file in slot 1–4 |
| `<leader>hn` / `hp` | Next / previous file in list |

## Telescope — find & search
| Key | Action |
|---|---|
| `<leader>ff` | Find files |
| `<leader>fg` | Live grep (search text) |
| `<leader>fb` | Buffers |
| `<leader>fh` | Help tags |
| `<leader>oh` | Toggle header ↔ source (C/C++) ⚠️ overlaps `<leader>o` opencode group |

File/grep pickers start in `:pwd` when it is a real directory (not `~` or `/`).
If nvim was started in `~`, they fall back to the vault root, the buffer's git
root, or the buffer's directory.

## Snacks — pickers, git, UI
| Key | Action |
|---|---|
| `<leader>sf` / `<leader>sg` | Find files / grep |
| `<leader>sw` | Grep word or visual selection |
| `<leader>sb` / `<leader>sr` | Buffers / recent files |
| `<leader>sl` | Lines in current buffer |
| `<leader>sh` / `<leader>sk` | Help pages / keymaps |
| `<leader>sd` / `<leader>sD` | Diagnostics (workspace / buffer) |
| `<leader>ss` / `<leader>sS` | LSP symbols (document / workspace) |
| `<leader>sc` / `<leader>sC` | Command history / commands |
| `<leader>sm` / `<leader>sq` | Marks / quickfix list |
| `<leader>su` / `<leader>s/` | Undo history / search history |
| `<leader>sR` | Resume last picker |
| `<leader>e` | Snacks file explorer |
| `<leader>gg` / `<leader>gB` | Lazygit / open file in browser |
| `<leader>gS` / `<leader>gL` / `<leader>gD` / `<leader>gF` | Git status / log / diff / log file |
| `<leader>bd` | Delete buffer (keeps window layout) |
| `<leader>cR` | Rename file (LSP-aware) |
| `<C-/>` | Toggle terminal (normal + terminal mode) |
| `<leader>.` / `<leader>S` | Toggle scratch buffer / select scratch buffer |
| `<leader>z` / `<leader>Z` | Zen mode / zoom |
| `<leader>n` / `<leader>un` | Notification history / dismiss notifications |
| `<leader>us` / `<leader>uw` | Toggle spell / wrap |
| `<leader>ud` / `<leader>uT` / `<leader>uh` / `<leader>ug` | Toggle diagnostics / treesitter / inlay hints / indent |
| `<leader>ul` / `<leader>uL` | Toggle line numbers / relative numbers |
| `<leader>uc` / `<leader>ub` | Toggle conceal level / dark background |

> Telescope remains available under `<leader>f*`; Snacks pickers live under `<leader>s*`.

## LSP (buffer-local, when LSP attached)
| Key | Action |
|---|---|
| `gd` | Go to definition |
| `gD` | Go to declaration |
| `gi` | Go to implementation |
| `gR` | Show references |
| `gr`? | — (use `gR` above) |
| `K` | Hover documentation |
| `<Ctrl-k>` | Signature help (only when the buffer's LSP supports it) |
| `<Space>rn` | Rename symbol |
| `<Space>ca` | Code action (normal + visual) |
| `<Space>D` | Go to type definition |
| `<Space>fm` | Format buffer |

> clang-format also runs automatically on save for `.c/.cpp/.h/.hpp/.cxx/.hxx`

## Debugging (nvim-dap)
| Key | Action |
|---|---|
| `<leader>dc` | Start / continue debug session |
| `<leader>db` | Toggle breakpoint |
| `<leader>dB` | Set breakpoint (with condition prompt) |
| `F10` | Step over |
| `F11` | Step into |
| `F12` | Step out |

## Indentation (Tab)

| Key | Mode | Action |
|---|---|---|
| `<Tab>` | insert / select | Insert indentation at the cursor |
| `<Tab>` | normal | Indent the current line |
| `<Tab>` | visual | Indent the selection |
| `<S-Tab>` | normal | Outdent the current line |
| `<S-Tab>` | visual | Outdent the selection |

## Completion (blink.cmp, insert mode)

| Key | Action |
|---|---|
| `<Ctrl-n>` / `<Ctrl-p>` | Open the menu when it is closed, otherwise next / previous item |
| `<CR>` / `<Ctrl-y>` | Accept the selected item (`<CR>` inserts a newline when the menu is closed) |
| `<Ctrl-b>` / `<Ctrl-f>` | Scroll docs up / down |
| `<Ctrl-e>` | Cancel / close the completion menu |

Auto-open is intentionally scoped:

- **Code filetypes:** the menu opens as you type (LSP + snippets + buffer words
  + paths). This is the VSCode-like part.
- **TeX:** automatic only while typing a command name (`\fra`, `\section`, ...),
  inside an environment name (`\begin{...}`, `\end{...}`), inside a label
  definition (`\label{...}`, existing project labels), inside a citation
  argument (`\cite{...}`, `\citep[see][p.2]{...}`, ...), or inside a reference
  argument (`\ref{...}`, `\eqref{...}`, `\autoref{...}`, ...). Nothing opens in
  prose or math; `<C-n>` there opens the TeX snippet menu.
- **Markdown / Quarto:** automatic only when a real trigger started the
  context (`[[links]]`, `#tags`, `[[##headings]]`, `[[^^blocks]]`). `[[` lists
  the vault's existing notes immediately, and only notes/tags are shown in
  those contexts — snippets and buffer words stay out. Ordinary words never
  pop the menu.
- **Plain text, gitcommit, rst, asciidoc, org, norg, mail:** never auto-open.
  Long-form prose stays quiet.

Manual completion still works where a source exists: `<C-n>`/`<C-p>` opens
TeX/Markdown snippets, Markdown links, buffer words in plain text, and so on.
The first item is highlighted, but nothing is inserted until you accept it.

Matching is fuzzy (typo resistant) with prefix matches ranked first.

## Autopairs
| Key | Action |
|---|---|
| `(` `[` `{` `"` `'` | insert the closing pair with the cursor in the middle |
| `<Right>` | step past the closing character |
| `<leader>ap` | toggle autopairs on/off |

No pairing in `markdown`, `tex`, `plaintex`, `bib` (their own bracket handling),
and no `'` pairing in Rust (lifetimes). `<CR>` stays owned by blink.cmp; in
Markdown list filetypes it accepts an open completion menu first and otherwise
falls back to bullets.vim's new-bullet behaviour.

## Snippets (LuaSnip)
| Key | Action |
|---|---|
| `<Ctrl-k>` | Expand the snippet trigger before the cursor, or jump forward |
| `<Ctrl-j>` | Jump back to the previous placeholder |
| `<Ctrl-n>` / `<Ctrl-p>` | In TeX/Markdown prose: open the snippet menu manually |

There are **no autosnippets**: nothing expands while you type, so `mk` stays
`mk` until you expand it. The workflow is the same in TeX and Markdown:

- `<Ctrl-k>` expands the trigger; `<Ctrl-j>` goes back;
- `<Ctrl-n>` opens the snippet list on demand (no automatic popups in prose).

In code filetypes snippet suggestions also appear in the automatic menu.
LaTeX / Markdown / Arduino snippets live in `LuaSnip/*.lua`; every other
language comes from friendly-snippets.

## AI helpers
| Key | Mode | Action |
|---|---|---|
| `<leader>ai` | normal | Ask pi |
| `<leader>ai` | visual | Ask pi about selection |
| `<Ctrl-a>` | n/x | Ask opencode about file ("@this") |
| `<Ctrl-x>` | n/x | Execute opencode action… |
| `ga` | n/x | Send file/sel to opencode prompt |
| `<leader>ot` | normal | Toggle opencode terminal |
| `<S-C-u>` / `<S-C-d>` | normal | opencode half page up / down |

## File explorer (snacks.nvim — neo-tree was removed)
| Key | Action |
|---|---|
| `<Ctrl-n>` | Toggle file tree (snacks explorer) |
| `<leader>e` | Toggle file tree (snacks explorer) |

Explorer basics: `a` new file, `d` delete, `r` rename, `y` copy-path, `<c-q>` open in quickfix/fuzzy, follow-file follows the current buffer by default.

## Obsidian (vault buffers + markdown notes)
| Key | Action |
|---|---|
| `gf` | Follow the Obsidian link under the cursor; falls back to normal `gf` for files |
| `<leader>ch` | Toggle checkbox on line |
| `<CR>` | Normal-mode smart action: follow link / toggle checkbox — task toggles append the ✅ done date like the Obsidian Tasks plugin |
| `<leader>on` | New note from template (`:Obsidian new_from_template`) — also works globally when the cwd or buffer is inside a vault |
| `<leader>od` | Create/open today's daily note (`:Obsidian today`) |
| `<leader>tt` | Tasks: today / overdue (TickTick-style Telescope picker) |
| `<leader>ta` | Tasks: all open, grouped by note |
| `<leader>ti` | Tasks: inbox — open tasks with no due date |
| `<leader>td` | Tasks: completed in the last 30 days |
| `<leader>tw` | Open `Home.md` (the vault homepage) |

`<leader>on` is global and vault-aware: it works from **any buffer** while the
buffer or `:pwd` is inside a configured vault (including non-Markdown files),
and from a vault folder with no file open. It lazy-loads obsidian.nvim and
selects the matching workspace before opening the template picker. Outside a
mounted vault it shows a warning and does nothing.

Commands also work outside markdown buffers: `:ObsidianTasksToday/All/Inbox/Done`, `:ObsidianTaskToggle`. Your regular nvim dashboard owns startup — open the vault homepage deliberately with `<leader>tw`. The checkbox toggles (`<CR>` on a task line and `<leader>ch`) append a done `✅` date, matching what the Obsidian Tasks plugin writes. |

## Markdown (markdown.nvim; only in `markdown` files)
| Key | Action |
|---|---|
| `gs` + `b/i/c/s` | Toggle bold *(`gsb`)*, italic (`gsi`), code (`gsc`), strikethrough (`gss→line`) |
| `gss` | Toggle inline formatting on whole line |
| `ds` + key | Delete surrounding formatting |
| `cs` + from + to | Change surrounding formatting |
| `gl` | Add link |
| `gx` | Follow link (open in browser) |
| `]c` / `]p` | Go to current / parent heading |
| `]]` / `[[` | Next / previous heading |
| `<leader>mt` | Insert table of contents |
| `<leader>ml` / `<leader>mL` | Add list item below / above |
| `<leader>mr` | Reset list numbering |
| `<leader>mT` | Toggle task |
| `<leader>mb` / `mi` / `mc` / `ms` (visual) | Bold / italic / code / strikethrough |

## Godot projects (buffer/command-local)
| Key | Action |
|---|---|
| `<leader>gb` | Insert C# breakpoint |
| `<leader>gd` | Delete all breakpoints in buffer |
| `<leader>gf` | Find all breakpoints in project (quickfix) |

## Language: Python
| Key | Action |
|---|---|
| `F5` (python buffers) | Save + run with `uv run python` |

> Debugging: `<leader>dc` starts debugpy via `uv run --with debugpy`; the script runs in your project's `.venv` automatically.

## Language: C / C++
| Key | Action |
|---|---|
| `F5` | Save + build (cmake via `:make` when CMakeLists.txt exists) |
| `F6` | Pick & run an executable (prompts for args) |
| `F7` | Save + `make test` |
| `F8` | Compile current single file with `clang++ -std=c++20 -g` |
| `<leader>cm` | Configure CMake build dir with compile_commands.json |

## Language: Rust (rust-analyzer via rustaceanvim)
| Key | Mode | Action |
|---|---|---|
| `F5` | rust | Pick & run a target (`:RustLsp runnables`) |
| `F6` | rust | Pick & run a test (`:RustLsp testables`, background runner) |
| `F7` | rust | Run `cargo clippy` in the background, as flycheck diagnostics |
| `F8` | rust | Format buffer (rust-analyzer, falls back to `rustfmt`) |
| `<leader>rd` | rust | Debug a target (codelldb via DAP, prompt to pick target) |
| `<leader>rc` | rust | Open `Cargo.toml` for the current crate |
| `<leader>rh` | rust | Hover actions (run the hover command a second time) |
| `<leader>re` | rust | Explain the error code under the cursor |
| `<leader>rx` | rust | Expand macro under cursor (floating window) |
| `<leader>rt` | rust | Open this symbol's page on docs.rs |
| `<leader>rp` | rust | Jump to the parent module |
| `<leader>rD` | rust | Render the full diagnostic (borrowck/generics explanations) |

> - **Formatting:** rustfmt runs on save (`vim.g.rust_format_on_save = false` opts out). Neovim's bundled `:RustFmt` from rust.vim is broken with modern rustfmt (`--write-mode` was removed), so `<F8>` and format-on-save use rust-analyzer instead.
> - **Diagnostics:** `rust-analyzer` runs `cargo clippy` after each save, so rustc/clippy lints (unused variables, clippy style) appear as diagnostics. Do **not** add `--all-targets`/`--all-features` to `check.extraArgs`: rust-analyzer already passes them, and cargo aborts on duplicates (silently killing all clippy diagnostics).
> - **Inlay hints** (inferred types, parameter names) are enabled per Rust buffer; toggle with `:lua vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({bufnr=0}), {bufnr=0})`.
> - **Cargo.toml:** crates.nvim completes versions and features, shows outdated-crate diagnostics/hover, and offers code actions to bump versions.

## Misc
| Key | Mode | Action |
|---|---|---|
| `<Ctrl-z>` | n/i/v | **Disabled** (prevents terminal suspend) |
| `+` / `-` | normal | Increment / decrement number (alias for `Ctrl-a`/`Ctrl-x`) |

---

### Notes & known conflicts
- `<leader>o` is registered as an **opencode group** by which-key, but telescope also binds `<leader>oh` (header toggle). Pressing `<leader>o` may wait for the group menu; if that annoys you, move the C/C++ header toggle to e.g. `<leader>sh`.
- which-key preset is "helix" mode with delay 0, so popups appear instantly.

---

## LazyVim look & feel (added)

### Buffers (bufferline.nvim)
| Key | Mode | Action |
|---|---|---|
| `<S-l>` / `<S-h>` | normal | Next / previous buffer (tabs in top bar) |
| `<leader><tab>l` | normal | Cycle to last buffer |
| `<leader><tab>p` | normal | Pin buffer |
| `<leader><tab>d` | normal | Pick buffers to close |
| `<leader><tab>f` | normal | Fuzzy-pick a buffer |

### Git in the gutter (gitsigns.nvim)
| Key | Mode | Action |
|---|---|---|
| `]h` / `[h` | normal | Next / previous hunk (`]H`/`[H` = last/first) |
| `<leader>hs` | n/v | Stage hunk |
| `<leader>hr` | n/v | Reset hunk |
| `<leader>hS` / `<leader>hR` | normal | Stage / reset whole buffer |
| `<leader>hu` | normal | Undo stage |
| `<leader>hP` | normal | Preview hunk |
| `<leader>hb` / `<leader>hB` | normal | Blame line / full blame panel |
| `<leader>hd` / `<leader>hD` | normal | Diff this file / vs ~HEAD |
| `ih` | o/x (textobject) | Select hunk |

> ⚠️ `<leader>hp/hm/hn/h1..h4` remain harpoon — gitsigns avoids them on purpose (`hP` not `hp`).

### Diagnostics & symbols (trouble.nvim)
| Key | Mode | Action |
|---|---|---|
| `<leader>xx` | normal | Toggle diagnostics panel |
| `<leader>xX` | normal | Buffer-only diagnostics panel |
| `<leader>xL` / `<leader>xQ` | normal | Location list / quickfix panel |
| `[x` / `]x` | normal | Prev / next trouble item |
| `<leader>cs` | normal | Document symbols panel (LSP outline) |

### Navigation (flash.nvim)
| Key | Mode | Action |
|---|---|---|
| `s` | n/x/o | 2-char jump anywhere on screen |
| `S` | n/x/o | Treesitter-aware structural select/jump |
| `r` | operator | Remote flash (act on a distant target, e.g. `yr` to yank) |
| `R` | o/x | Treesitter search |
| `<c-s>` | cmdline | Toggle flash scaling inside /search |

### UI (noice.nvim)
- Floating, centered `:` command box; LSP progress as a small popup; messages/errors rendered in popups. Search stays at the bottom (`bottom_search`), toasts remain snacks notifications.
- `<Tab>` inside the floating cmdline is not bound (blink.cmp command-line completion is disabled in this config).
