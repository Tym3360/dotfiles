# Linux handoff — Neovim completion / Obsidian / TeX / picker rework

Prepared: 2026-11-26  
Source of truth: the macOS working tree in this repository  
Scope: **Neovim config only**. Do not copy vault content, D&D templates, or
`AGENT-GUIDE-macos.md`.

The macOS changes were made against:

- Neovim 0.12.6
- `saghen/blink.cmp` v1.10.2 (`78336bc89ee5365633bcf754d93df01678b5c08f`)
- `obsidian-nvim/obsidian.nvim` v3.16.10 (`15af492b64f4677959fe95008f1d5b782fe1f86a`)
- LuaSnip v2 + friendly-snippets

The changes are committed in this dotfiles repository together with this
guide. On the Linux machine, pull the repository or copy the files listed
below.

## 0. Acceptance criteria

1. **Code filetypes** (Python, Lua, C/C++, Rust, …): blinking auto-completion
   from LSP + snippets + buffer + paths. VSCode-like.
2. **TeX**: automatic menu only for:
   - command names (`\fra`, `\section`, …);
   - environment names (`\begin{...}`, `\end{...}`);
   - label definitions (`\label{...}`, suggesting existing project labels);
   - citation arguments (`\cite{...}`, `\citep[see][p.2]{...}`, …);
   - reference arguments (`\ref{...}`, `\eqref{...}`, `\autoref{...}`, `\cref{...}`, …).
   No popups in prose, math, package arguments, `\label{}`? (label is special,
   see above), `\hyperref` text, etc.
3. **Markdown/Quarto**: auto only for `[[links]]`, `#tags`, `[[##headings]]`,
   `[[^^blocks]]`. `[[` opens immediately with **existing notes only** — no
   snippets, buffer words, “create” items, or the bogus `[[]]` item.
4. **Long-form text** (`text`, `gitcommit`, `rst`, `asciidoc`, `org`, `norg`,
   `mail`): no automatic menu while typing. `<C-n>`/`<C-p>` still opens the
   menu manually where a source exists.
5. **Snippets**: C-k expands/jumps forward, C-j jumps back, C-n opens the
   snippet menu in TeX/Markdown prose. Tab is indentation only. No autosnippets.
6. **`<leader>on`**: new note from template works from any buffer while the
   buffer/cwd is inside a mounted vault, including non-Markdown files; outside
   a vault it warns.
7. **`<leader>ff` / `<leader>sf`**: file pickers start at `:pwd` when it is a
   real working directory (not `$HOME`/`/`); only fall back to vault/git/buffer
   roots when launched from an unscoped directory.

## 1. Preconditions

```bash
nvim --version        # >= 0.11 required by obsidian.nvim; tested 0.12.6
rg --version          # obsidian completion + TeX label source
git --version
curl --version        # blink prebuilt fuzzy binary download
```

Ensure `texlab`, `pylsp`, `clangd`, `lua_ls` are installed through Mason (or
system-wide). `texlab` is required for TeX command/env/citation/reference
completion.

Back up the Linux config or work on a branch. Identify the Linux vault paths
before editing `lua/config/vaults.lua`.

## 2. Files to copy / delete

If the Linux dotfiles repo can receive the macOS nvim package, copy these
**verbatim**:

```
lua/plugins/blink.lua
lua/config/blink_tex_labels.lua
lua/config/vault_actions.lua
lua/plugins/obsidian.lua
lua/obsidian_tasks.lua
lua/config/picker_root.lua
lua/plugins/autopairs.lua
lua/plugins/bullet.lua
lua/plugins/Luasnip.lua
LuaSnip/tex.lua
KEYMAPS.md                 # optional docs
```

Delete:

```
lua/plugins/nvim_cmp.lua
lua/config/snippet_quiet.lua
```

If `Luasnip.lua` or `LuaSnip/tex.lua` differs on Linux, do not overwrite them
blindly: apply only the removed `trigger_path_cmp`/`snippet_quiet` pieces
described below.

**Do not copy from macOS:**

- `lua/config/vaults.lua` — replace with the Linux vault paths.
- `init.lua` — contains macOS CMake/`sysctl` logic and machine-specific Tab
  changes. Preserve the Linux file; only verify the Tab behavior.
- `lua/plugins/lsp-config.lua` — patch the two things in §4.5; keep the Linux
  Arduino path.
- `AGENT-GUIDE-macos.md`
- any file under the Obsidian vault (including D&D templates).

## 3. Plugins and lockfile

Remove `nvim-cmp` and all `cmp-*` dependencies from the specs. Add:

```lua
{
  "saghen/blink.cmp",
  version = "1.*",
  dependencies = {
    "L3MON4D3/LuaSnip",
    "rafamadriz/friendly-snippets",
  },
  opts = { ... }, -- copy lua/plugins/blink.lua
}
```

Change the Obsidian spec to:

```lua
{
  "obsidian-nvim/obsidian.nvim",
  version = "3.*",
  lazy = true,
  ft = "markdown",
  ...
}
```

In `lazy-lock.json`, remove the cmp entries and add/update only:

```json
"blink.cmp": { "branch": "main", "commit": "78336bc89ee5365633bcf754d93df01678b5c08f" },
"obsidian.nvim": { "branch": "main", "commit": "15af492b64f4677959fe95008f1d5b782fe1f86a" }
```

Do **not** replace the entire Linux lockfile if its unrelated plugin versions
differ. After editing, `:Lazy restore` installs the pinned versions; if you use
`:Lazy sync`, check that it does not unexpectedly update unrelated plugins.

Blink's Rust fuzzy matcher is downloaded from the release. On Linux
`version = "1.*"` provides a prebuilt `libblink_cmp_fuzzy.so` for x86_64/aarch64
(glibc/musl). If downloads are unavailable, set
`fuzzy = { implementation = "lua" }` as a fallback.

## 4. Required configuration invariants

### 4.1 `lua/plugins/blink.lua`

Copy the file. The important pieces are:

- `keymap.preset = "enter"`, with Tab/S-Tab/C-k/C-j **disabled**;
- `<C-Space>` disabled to mirror macOS input-source switching (on Linux you
  may re-enable `{"<C-Space>", "show", "show_documentation", "hide_documentation"}`
  if desired);
- `<C-n>`/`<C-p>` open the menu when closed, then select next/prev;
- `completion.list.selection = { preselect = true, auto_insert = false }`;
- `completion.menu.auto_show = auto_show` (see §4.2);
- `snippets = { preset = "luasnip" }`;
- `fuzzy.implementation = "prefer_rust"`;
- `signature.enabled = false`, `cmdline.enabled = false`.

Providers:

```lua
providers = {
  lsp = {
    fallbacks = {}, -- do not fall back to buffer words in Markdown/TeX
    transform_items = function(_, items)
      -- drop obsidian-ls's invalid empty "[[]]" item for an empty [[ query
      return vim.tbl_filter(function(item)
        local label = item.label or ""
        local new_text = (item.textEdit and item.textEdit.newText) or item.insertText or ""
        return label ~= "[[]]" and new_text ~= "[[]]"
      end, items)
    end,
  },
  tex_labels = {
    name = "TeX labels",
    module = "config.blink_tex_labels",
    fallbacks = {},
  },
},
```

### 4.2 Auto-show policy

`auto_show` must remain a function:

- TeX: true only when `tex_context() ~= nil`;
- Markdown/Quarto: true only when
  `ctx.trigger.initial_kind == "trigger_character"` (so only `[[`, `#`, `^`
  triggers auto-open; prose words stay quiet);
- `text`, `gitcommit`, `rst`, `asciidoc`, `org`, `norg`, `mail`: false;
- everything else: true.

The C-n/C-p keymap must call `has_completion_sources()` before `cmp.show()` to
avoid blink's endless “Loading…” placeholder when the per-filetype source list
is empty.

### 4.3 TeX context

`tex_context()` returns one of:

```
"command", "command_trigger", "environment", "label", "citation", "reference", nil
```

- `command_trigger` is returned once a command name is complete enough to be
  followed by `{`; it returns `{ "lsp", "tex_labels" }` so `tex_labels`
  advertises `{` as a trigger;
- `label` returns `{ "tex_labels" }`;
- environment/citation/reference return `{ "lsp" }`;
- prose/math returns `{ "snippets" }` for manual C-n only, while `auto_show`
  remains false.

Do not replace this with a blanket source list for TeX.

### 4.4 Markdown / Obsidian

`markdown_sources()`:

```lua
if before:match("%[%[[^%]]*$") or before:match("#[%w_/-]*$") then
  return { "lsp" }          -- notes/tags only
end
return { "lsp", "snippets" } -- manual C-n in prose
```

`lua/plugins/obsidian.lua` must include:

- `build_workspaces()` filtering to directories that currently exist, so a
  missing `/Volumes/LOCUS` vault does not warn on every note; capture-ss gets
  its attachment override when present;
- `completion.min_chars = 0` and the `allow_empty` shim around
  `obsidian.completion.refs.can_complete` so `[[` lists notes immediately;
- `completion.create_new = false`;
- custom `link.style` that supports `opts.label`, and falls back to
  `vim.fs.basename(opts.path)` for images/unresolved paths;
- `legacy_commands = false`;
- `callbacks.enter_note`: `<CR>` smart action, `gf` link follow, task mappings,
  `<leader>od`, `<leader>tw`, etc.;
- `vim.g.obsidian_default_keymap = false` so obsidian's default `<C-a>/<C-x>`
  do not shadow opencode mappings;
- global `<leader>on` mapping that calls `config.vault_actions`.

Keep the `[[]]` filter in blink's LSP provider. Accepting `[[]]` creates a dead
link.

### 4.5 `lua/plugins/lsp-config.lua` (patch only)

Set capabilities:

```lua
vim.lsp.config("*", {
  capabilities = require("blink.cmp").get_lsp_capabilities(),
})
```

Replace the normal-mode `<C-k>` mapping with a guard:

```lua
vim.keymap.set("n", "<C-k>", function()
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
    if client:supports_method("textDocument/signatureHelp") then
      vim.lsp.buf.signature_help()
      return
    end
  end
end, { desc = "LSP: Signature Help" })
```

Keep the Linux Arduino CLI config path; do not copy the macOS path.

### 4.6 Snippets

- `LuaSnip` still owns expansion/navigation.
- Remove `cmp_luasnip`; blink uses `snippets.preset = "luasnip"`.
- Remove the old `trigger_path_cmp` helpers and `snippet_quiet` calls from
  `lua/plugins/Luasnip.lua` and `LuaSnip/tex.lua`; remove callbacks that used
  them.
- Keep C-k/C-j mappings.
- Keep `enable_autosnippets = false`.
- Markdown/TeX prose use `{ "snippets" }` for manual `<C-n>`; code uses the
  automatic snippets source.

### 4.7 Picker root

Copy `lua/config/picker_root.lua`. It must:

- return `:pwd` when it is meaningful (not `$HOME`/`/`);
- only fall back to vault root, git root, buffer/alternate/recent file dir, or
  HOME;
- never silently widen a project subdirectory to its git root.

`<leader>ff`/`<leader>fg` (Telescope) and `<leader>sf`/`<leader>sg`
(Snacks) all pass `cwd = require("config.picker_root").root()`.

### 4.8 `<leader>on` vault-wide

Copy `lua/config/vault_actions.lua`. In `obsidian.lua` `init`:

```lua
vim.keymap.set("n", "<leader>on", function()
  require("config.vault_actions").new_from_template()
end, { desc = "Obsidian: new note from template (vault)" })
```

`vault_actions` finds the current buffer/cwd vault, lazy-loads
`obsidian.nvim`, selects the matching workspace, and runs
`:Obsidian new_from_template`. Remove any old buffer-local `<leader>on` mapping.

### 4.9 Other cleanup

- `lua/plugins/autopairs.lua`: remove the `nvim-cmp` dependency and the
  `nvim-autopairs.completion.cmp` integration; blink handles auto-brackets.
- `lua/plugins/bullet.lua`: add the buffer-local insert-mode `<CR>` override
  that accepts an open blink menu, otherwise feeds
  `<Plug>(bullets-newline)`.
- Delete `lua/plugins/nvim_cmp.lua`, `lua/config/snippet_quiet.lua`.
- `init.lua` only needs the Tab behavior: delete Neovim 0.12's default
  Tab/S-Tab snippet maps and install indentation maps. Do not copy the macOS
  `init.lua`.

## 5. Linux-specific adjustments

1. **Vault paths** — edit `lua/config/vaults.lua` for Linux. Keep the names
   `personal`/`capture-ss` if the rest of the config relies on them. Missing
   directories are filtered by `build_workspaces`, but at least one mounted
   vault must exist.
2. **Obsidian open/paste** — the plugin now uses `vim.ui.open` according to the
   OS handler; on Linux ensure `xdg-open` is available. `pngpaste` is only for
   macOS image paste; optional.
3. **Blink binary** — Linux prebuilt `.so` is downloaded by the tag. If it
   fails, use the Lua fuzzy fallback as above.
4. **LSP tools** — `texlab` and `pylsp` must be on PATH (Mason's bin dir is
   normally added by the existing config). The TeX label source also requires
   `rg`.
5. **`sysctl`/CMake** — preserve the Linux equivalents in `init.lua`; the macOS
   `sysctl` is not portable.
6. **C-Space** — disabled in blink to match macOS input-source switching. On
   Linux this is optional; re-enable if wanted.

## 6. Verification

### 6.1 Parse/startup

```bash
cd ~/.config/nvim
for f in lua/plugins/blink.lua lua/plugins/obsidian.lua \
         lua/plugins/lsp-config.lua lua/obsidian_tasks.lua \
         lua/config/blink_tex_labels.lua lua/config/vault_actions.lua \
         lua/config/picker_root.lua; do
  luac -p "$f" || echo "ERR $f"
done
nvim --headless "+lua print('startup ok')" +qa
```

### 6.2 Obsidian

Open a vault note and run:

```
:checkhealth obsidian
```

Expect:

- config validation OK;
- no compatibility warning about blink per-filetype;
- no legacy-command warning when opening notes;
- only mounted workspaces listed.

In the TUI:

- `[[` opens immediately with notes only; no snippets/buffer/“create”/`[[]]`;
- accepting inserts e.g. `[[Home]]`; `gf` on the link text opens Home.md;
- `#` opens tags;
- prose typing does not open anything;
- `<C-n>` in prose opens the manual snippet list.

### 6.3 TeX

- `\fra` → command menu;
- `\begin{` → figure/itemize/etc.;
- `\label{` → existing labels (current buffer/project);
- `\cite{smi` → citation keys;
- `\ref{fig` → labels;
- `hello`, `\ref{fig` without a matching label? (the menu is driven by texlab),
  `\label{` still works; prose/math produce no auto menu;
- `<C-n>` in TeX prose shows snippets, not “Loading…”;
- `<C-k>` expands TeX snippets; `<C-j>` goes back.

### 6.4 Text/prose

- Type words in a `.txt` buffer: no menu.
- `<C-n>` shows buffer/snippets.
- Normal-mode `<C-k>` does nothing; no
  `textDocument/signatureHelp is not supported` warning.
- Insert-mode `<C-k>` expands snippets or does nothing; no warning.

### 6.5 Picker and `<leader>on`

- Start nvim in a project subdirectory; `<leader>ff` files are from that
  subdirectory (not the git root).
- Start nvim in `~`, open a project file; picker falls back to that file's
  git/buffer root.
- From a `.txt` file inside a vault, `<leader>on` opens the template picker;
  creating a note places it under the vault's `notes_subdir`.
- Outside a vault, `<leader>on` warns and does nothing.

## 7. Do not regress

- Do not map Tab/S-Tab to completion or snippets.
- Do not add snippets/buffer sources to the `[[`/`#` context.
- Do not set `completion.create_new = true` without also filtering “(create)”
  items; the requested behavior is existing notes only.
- Do not remove the `[[]]` item filter or the `allow_empty`/`min_chars = 0`
  pair; otherwise `[[` is empty until two characters or accepts a dead link.
- Do not restore `lsp.fallbacks = { "buffer" }`; it leaks prose words into
  Markdown/TeX.
- Do not replace `tex_context()` with a blanket source list.
- Keep `legacy_commands = false` and the new `:Obsidian ...` command names.
- Keep the missing-workspace filter; do not re-enable the warning.
- Keep normal `<C-k>` signature-help guarded.
- Keep `<leader>on` global with vault/workspace validation.

## 8. Rollback

```bash
git checkout -- nvim/.config/nvim
# or restore the backup created in §1
```

If only the completion stack needs reverting: restore `nvim_cmp.lua`, delete
`blink.lua`/`blink_tex_labels.lua`/`vault_actions.lua`, restore the older
`obsidian.nvim` lock entry, and remove the new snippet/obsolete files.
