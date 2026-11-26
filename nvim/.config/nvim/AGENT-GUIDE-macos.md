# Reproducing the Neovim completion + snippet workflow on macOS

A handoff guide for an AI agent. It is self-contained: you do not need the
conversation that produced it. Follow it top to bottom and finish with the
verification checklist in §6.

Target machine: macOS, MacBook Pro. Source machine: Linux, Neovim 0.12.5.

---

## 0. Objective

By the end, Neovim must behave like this:

| Key | Mode | Behaviour |
|---|---|---|
| `<Tab>` | insert / select | Insert indentation at the cursor. **Never** opens completion or expands a snippet. |
| `<Tab>` | normal / visual | Indent the current line / selection. |
| `<S-Tab>` | normal / visual | Outdent the current line / selection. |
| `<CR>` / `<C-y>` | insert | Accept the selected completion. |
| `<C-n>` / `<C-p>` | insert | Open the menu when it is closed, otherwise select the next / previous item. |
| `<C-e>` | insert | Cancel / close the completion menu. |
| `<C-k>` | insert/select | Expand the snippet trigger before the cursor, or jump to the next snippet field. On the last field it exits the snippet. |
| `<C-j>` | insert/select | Jump back to the previous snippet field. |

Canonical flow that must work in a Rust project:

```
type: pri → <C-n> → <C-n> → <CR> → <Right> → type: ;
```

must produce `println!();` with no `<Esc>` anywhere.

Three behavioural rules:

1. **No autosnippets.** Nothing expands while typing. `mk` stays `mk` until
   `<C-k>`.
2. **Tab is indentation only.** Snippets and completion never bind it.
3. **Completion auto-opens only where wanted.** Code filetypes use LSP/buffer/
   path/snippets. TeX opens only for command names, environment names, label
   definitions, citations and references. Obsidian Markdown opens only for
   `[[links]]`, `#tags` and heading/block searches.

---

## 1. Preconditions

Verify each of these before editing anything:

```bash
nvim --version | head -1      # must be >= 0.12 (0.12.5 on the source machine)
git --version
rg --version
node --version                # needed by some LSPs / treesitter
python3 --version
```

Neovim **must be >= 0.12**:
- `rustaceanvim` v9 (`^9`) refuses to load below 0.12.
- `vim.lsp.config('*', ...)` is used for global LSP capabilities.

If `nvim` is older:

```bash
brew upgrade neovim || brew install neovim
nvim --version | head -1
```

Toolchain (install if missing):

```bash
brew install ripgrep fd node python clang-format
rustup component add rust-analyzer rust-src rustfmt clippy
```

Important: **rust-analyzer must come from rustup, not Mason.** A Mason
rust-analyzer that does not match the project's toolchain causes hard-to-debug
failures. The config deliberately does not install it via Mason.

LSP servers are installed by `mason-lspconfig` on first launch:
`lua_ls`, `pylsp`, `texlab`, `arduino_language_server`, `clangd`.

---

## 2. Locate the config

The source machine has `~/.config/nvim` as a symlink into a dotfiles repo:

```bash
ls -l ~/.config/nvim
# -> lrwxrwxrwx ... /home/cart1503/.config/nvim -> ../dotfiles/nvim/.config/nvim
```

On the Mac, find the real directory and export it:

```bash
INIT=$(python3 -c "import os;print(os.path.realpath(os.path.expanduser('~/.config/nvim')))")
echo "$INIT"
CFG=$(dirname "$INIT")          # this is the directory that contains init.lua
echo "CFG=$CFG"
```

Sanity check: `ls "$CFG/init.lua"` must succeed. Everything below uses `$CFG`.
Keep the shell exported (`export CFG`) if you run commands in separate shells.

Then decide which path you are on:

- **Path A — the dotfiles repo is already synced to this Mac.**
  Check whether the fixes are present:

  ```bash
  grep -c '{baud}'  "$CFG/LuaSnip/arduino.lua"          # expect 0  (bug present if 2)
  grep -c 'snippetType' "$CFG/LuaSnip/tex.lua"          # expect 0
  grep -c 'snippets = { preset = "luasnip" }' "$CFG/lua/plugins/blink.lua"  # expect 1
  ```

  If all three already match, skip §3–§5 and go straight to §6.

- **Path B — starting from the pre-fix state.** Apply §3, §4 and §5.

Back up before editing:

```bash
mkdir -p /tmp/nvim-backup
cp "$CFG/LuaSnip/arduino.lua" "$CFG/LuaSnip/tex.lua" \
   "$CFG/lua/plugins/Luasnip.lua" "$CFG/lua/plugins/blink.lua" \
   "$CFG/lua/plugins/lsp-config.lua" /tmp/nvim-backup/
```

---

## 3. Fix the broken snippet library (highest priority)

### 3.1 The bug

`$CFG/LuaSnip/arduino.lua` has two independent defects:

1. **A Lua syntax error** — two `s(...)` calls are missing a closing paren, so
   the file fails to compile.
2. **A runtime error** — two `fmt(...)` templates reference `{baud}` but no
   argument supplies it.

This matters far beyond Arduino. LuaSnip loads `$CFG/LuaSnip/` as **one
collection** via `from_lua.load({ paths = ... })`. One file failing to load
aborts the whole collection, so `tex.lua` and `markdown.lua` never load either.

Symptom to look for in `~/.local/state/nvim/luasnip.log`:

```
ERROR | lua-loader: Failed to load .../LuaSnip/arduino.lua
      | : .../arduino.lua:235: unexpected symbol near '}'
ERROR | lua-loader: Could not create collection at .../LuaSnip: ...
```

That log accumulates one copy of this error **per Neovim startup** and is never
shown on screen. On the source machine it had 1476 copies.

### 3.2 Fix it with exact replacements

Apply these three replacements to `$CFG/LuaSnip/arduino.lua`. Use pattern
matching, not line numbers (they shift).

| Find (exactly) | Replace with |
|---|---|
| `}, { delimiters = "{}" }),` | `}, { delimiters = "{}" })),` |
| `Serial.begin({baud});` | `Serial.begin({});` |

Notes:
- The paren fix applies to **2** occurrences: the `sketch` snippet (~line 35)
  and the `ardsetup` snippet in the `cpp` block (~line 255). All other
  `delimiters` lines already end in `})),` — do not touch them.
- The `{baud}` fix applies to **2** occurrences: one in `sketch`, one in
  `ardsetup`. Fixing only the first makes the file parse but still fail at
  runtime with `Missing key 'baud' in format arguments`.

Reference command (idempotent, safe to re-run). It takes the config path as an
argument, so the quoted heredoc is safe:

```bash
python3 - "$CFG" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1]) / "LuaSnip" / "arduino.lua"
s = p.read_text()
s = s.replace('}, { delimiters = "{}" }),', '}, { delimiters = "{}" })),')
s = s.replace('Serial.begin({baud});', 'Serial.begin({});')
p.write_text(s)
print("patched", p)
PY
```

Verify:

```bash
grep -c '{baud}' "$CFG/LuaSnip/arduino.lua"                      # must be 0
grep -c 'delimiters = "{}" })),' "$CFG/LuaSnip/arduino.lua"      # must be 10
nvim --headless -u NONE \
  -c "lua print(loadfile('$CFG/LuaSnip/arduino.lua') and 'PARSE OK' or 'PARSE FAIL')" \
  -c 'qa!' | tail -1
```

The `PARSE OK` line is the gate. Do not continue until you see it.

### 3.3 Decide: autosnippets on or off

The source machine runs with **no autosnippets**. `$CFG/LuaSnip/tex.lua`
originally marked 24 snippets as `snippetType = "autosnippet"`, which makes them
fire while typing.

**Do not simply set `enable_autosnippets = false`.** That makes those 24
snippets completely unreachable:

- `ls.expandable()` only searches the `snippets` table, never `autosnippets`.
- The completion source does not show autosnippets, so they never appear in the
  menu.
- `snippetType` on the snippet **overrides** which table it is returned in
  (`luasnip/session/snippet_collection/init.lua`), so moving the table alone
  does nothing.

Convert them to ordinary snippets instead:

1. Delete every occurrence of `, snippetType = "autosnippet"` in
   `$CFG/LuaSnip/tex.lua` (24 occurrences).
2. Replace the final `return snippets, autosnippets` with:

   ```lua
   return vim.list_extend(snippets, autosnippets)
   ```

3. In `$CFG/lua/plugins/Luasnip.lua`, set:

   ```lua
   enable_autosnippets = false,
   ```

Verify:

```bash
grep -c 'snippetType' "$CFG/LuaSnip/tex.lua"        # must be 0
grep -n 'return vim.list_extend' "$CFG/LuaSnip/tex.lua"
```

### 3.4 Remove duplicate LaTeX triggers

`$CFG/lua/plugins/Luasnip.lua` defines 38 tex snippets inline, and
`$CFG/LuaSnip/tex.lua` defines more. These 13 triggers exist in both, so the menu
shows two identical rows:

```
ali beg bf cite enum it item lem mat proof ref tab thm
```

Delete those 13 definitions from the **inline** block in
`$CFG/lua/plugins/Luasnip.lua` (the `ls.add_snippets("tex", { ... })` block).
Keep the `tex.lua` versions: they are better (`beg` uses `rep(1)` so `\end{}`
tracks what you type into `\begin{}`, and `ali` uses `\begin{align<>}` so it
handles `align*`).

After deleting, exactly **25** inline triggers remain:

```
mm dm eq frac sec2 ssec2 sssec2 fig2 desc tt alpha beta gamma delta eps theta
lambda mu sigma omega sum int lim pmat eqref
```

### 3.5 Resolve collisions created by §3.3

Converting autosnippets to regular snippets creates **5 new duplicates** with
the inline block. Remove these from `$CFG/LuaSnip/tex.lua` (keep the inline
ones — they have better defaults and are what the user has been using):

```
dm int lim sum tt
```

`tt` is special: the inline `tt` is `\texttt{...}` while the revived one was
`\text{...}` (text in math mode). Rename the `tex.lua` one's trigger to `tx` so
both survive.

Verify no duplicates remain (see §6).

---

## 4. Completion configuration

### 4.1 `$CFG/lua/plugins/blink.lua`

Completion is blink.cmp v1 (`version = "1.*"`). The important invariants:

```lua
keymap = {
  preset = "enter",
  ["<Tab>"] = false,
  ["<S-Tab>"] = false,
  ["<C-k>"] = false, -- LuaSnip owns snippet navigation
},
completion = {
  list = { selection = { preselect = true, auto_insert = false } },
},
snippets = { preset = "luasnip" },
```

- `<CR>` accepts the highlighted item; it falls back to a newline when the menu
  is closed.
- `<Tab>` must stay disabled in blink: Tab is indentation (see `init.lua`).
- `auto_insert = false` means the highlighted suggestion is only a preview — it
  is not written into the buffer until accepted.
- `init.lua` deletes Neovim 0.12's default `<Tab>`/`<S-Tab>` snippet mappings
  before installing the indentation maps.

Per-filetype scoping is the part that keeps the menu predictable:

```lua
completion = {
  menu = { auto_show = auto_show },
},
sources = {
  default = { "lsp", "path", "snippets", "buffer" },
  per_filetype = {
    markdown = markdown_sources,     -- lsp only in [[ / #; snippets otherwise
    quarto = { "lsp", "snippets" },
    tex = tex_sources,               -- commands/envs/labels/cites/refs only
    plaintex = tex_sources,
  },
  providers = {
    lsp = {
      fallbacks = {},                -- do not fall back to buffer words
    },
    tex_labels = {
      name = "TeX labels",
      module = "config.blink_tex_labels",
      fallbacks = {},
    },
  },
},
```

`auto_show` is the prose/code split:

- code filetypes: `true` (VSCode-like automatic menu);
- TeX: `tex_context() ~= nil` — automatic only for commands, environments,
  labels, citations and references;
- Markdown/Quarto: `ctx.trigger.initial_kind == "trigger_character"` — only
  `[[`, `#tag`, `^block` auto-open; ordinary keywords stay quiet;
- text, gitcommit, rst, asciidoc, org, norg, mail: `false` — never auto-open.

Manual `<C-n>`/`<C-p>` bypasses `auto_show` (blink's show command forces the
menu), so prose still has completion on demand. To avoid blink's endless
"Loading..." placeholder, the C-n/C-p wrapper only calls `show()` when
`blink.cmp.sources.lib.get_enabled_provider_ids("default")` is non-empty.

`tex_sources()` returns sources when the text before the cursor is:

- a control sequence being typed (`\fra`, `\section`, ...) → `{ "lsp" }`, or
- inside an environment name (`\begin{...}`, `\end{...}`) → `{ "lsp" }`
  (texlab supplies the environment list), or
- inside a label definition (`\label{...}`) → `{ "tex_labels" }`, or
- inside a citation argument (`\cite{...}`, `\citep[see][p.2]{...}`,
  `\parencite{...}`, `\nocite{...}`, ...) → `{ "lsp" }`, or
- inside a reference argument (`\ref{...}`, `\eqref{...}`, `\autoref{...}`,
  `\cref{...}`, `\Cref{...}`, `\pageref{...}`, ...) → `{ "lsp" }`.

For prose/math it returns `{ "snippets" }`. That source is manual-only because
`auto_show` is false outside `tex_context()`: C-n opens the TeX snippet list,
while typing ordinary words still never pops a menu. `\hyperref` is excluded
because its braces contain link text, not a label. Do not replace this with a
blanket source list for `tex`.

`texlab` returns no completion items for `\label{...}`, so `tex_labels`
(`lua/config/blink_tex_labels.lua`) scans the current buffer and the TeX
project with ripgrep for existing `\label{...}` names. Keep its provider entry
in the blink config (shown above).

The built-in `lsp` provider has a `fallbacks = { "buffer" }` default. It is
cleared above because the buffer source is already in `sources.default`, and
the fallback would leak prose words into Markdown/TeX. Obsidian completion is
served by `obsidian-ls` (built into obsidian.nvim v3.16+) and only exists
inside a vault workspace.

For `[[` to list notes immediately, `obsidian.lua` does two things:

- sets `completion.min_chars = 0`;
- wraps `require("obsidian.completion.refs").can_complete` to pass
  `allow_empty = true` (the server otherwise rejects an empty search).

`completion.create_new = false` keeps the suggester to existing notes only.
Blink's LSP provider filters the bogus `[[]]` item obsidian-ls emits for the
empty query. Do not re-enable create_new or remove that filter without testing
`[[` + Enter: accepting `[[]]` creates a dead link.

### 4.2 `$CFG/lua/plugins/Luasnip.lua` — snippet keys

Replace the whole keymap tail of the plugin config with:

```lua
    -- <C-k>: expand the trigger at the cursor, or advance to the next
    --        placeholder of the current snippet.
    vim.keymap.set({"i", "s"}, "<C-k>", function()
      if ls.expand_or_locally_jumpable() then
        ls.expand_or_jump()
      end
    end, { silent = true, desc = "LuaSnip: Expand or jump forward" })

    -- <C-j>: back to the previous placeholder.
    vim.keymap.set({"i", "s"}, "<C-j>", function()
      if ls.locally_jumpable(-1) then
        ls.jump(-1)
      end
    end, { silent = true, desc = "LuaSnip: Jump backward" })
```

One thing that will bite you:

- **Do not use `ls.expand_or_jumpable()` for `<C-k>`.** It accepts
  `jumpable(1)`, which can jump into an unrelated older snippet. Use
  `expand_or_locally_jumpable()`. Same for `<C-j>`: `locally_jumpable(-1)`.

The snippet workflow is uniform in TeX and Markdown: `<C-k>` expands a trigger,
`<C-j>` goes back, and `<C-n>` opens the snippet list manually. TeX keeps
`{ "snippets" }` in its prose source list for that manual menu, but its
`auto_show` is false outside a TeX completion context, so words never pop.

Normal-mode `<C-k>` in `lsp-config.lua` is guarded with
`client:supports_method("textDocument/signatureHelp")`; otherwise Neovim warns
"method is not supported by any server" in plain text/markdown buffers.

### 4.3 `$CFG/lua/plugins/lsp-config.lua` — global blink capabilities

At the very top of the `nvim-lspconfig` `config = function()`, set:

```lua
      vim.lsp.config('*', {
        capabilities = require('blink.cmp').get_lsp_capabilities(),
      })
```

Then **delete** any per-server `capabilities = ...` lines from the `texlab`,
`arduino_language_server` and `clangd` blocks — they are now redundant.

Why: without `snippetSupport` the server never sends snippet syntax, so
completions it provides arrive as flat text. Only those three servers had it
before; `lua_ls`, `pylsp` and `rust-analyzer` did not. rustaceanvim merges
`vim.lsp.config['*']` into its own server table, so this covers Rust too.

Verify:

```bash
grep -c 'get_lsp_capabilities' "$CFG/lua/plugins/lsp-config.lua"  # expect 1
grep -c 'cmp_nvim_cmp' "$CFG/lua/plugins/lsp-config.lua"        # expect 0
```

---

## 5. Do not touch these

These are already correct; changing them regresses the setup.

- `snippets = { preset = "luasnip" }` and LuaSnip's `<C-k>`/`<C-j>` keys.
- `<Tab>`/`<S-Tab>`/`<C-k>` disabled in blink's keymap (Tab is indentation).
- `completion.list.selection = { preselect = true, auto_insert = false }`.
- `tex = tex_sources` / `plaintex = tex_sources`: do not relax this to a static
  source list, or TeX prose starts popping again.
- `markdown = markdown_sources`: in `[[` / `#` contexts it returns only
  `lsp`, so the menu is notes/tags only. Elsewhere it returns `lsp` +
  `snippets` for the manual `<C-n>` menu. Buffer words are excluded from
  Markdown entirely.
- `lsp.fallbacks = {}`: without it blink falls back to buffer words.
- `menu.auto_show = auto_show`: keep the prose/code split; don't replace it with
  `true` or plain prose starts popping.
- friendly-snippets lazy loading, including `exclude = { "latex", "tex" }`.

---

## 6. Verification

Run all of these. Each has an expected result; a failure means §3 or §4 was not
applied correctly.

### 6.1 Files parse

```bash
for f in LuaSnip/arduino.lua LuaSnip/tex.lua LuaSnip/markdown.lua \
         lua/plugins/Luasnip.lua lua/plugins/blink.lua lua/plugins/lsp-config.lua \
         lua/plugins/obsidian.lua lua/obsidian_tasks.lua \
         lua/config/blink_tex_labels.lua lua/config/picker_root.lua \
         lua/config/vault_actions.lua; do
  timeout 25 nvim --headless -u NONE \
    -c "lua local ok,e=loadfile('$CFG/$f'); io.write((ok and 'OK   ' or 'ERR  ')..'$f'..'\n')" \
    -c 'qa!' 2>&1 | tail -1
done
```

Expect eleven lines of `OK`. Any `ERR` line names the file and the parse error.

### 6.2 Loader produces no errors

```bash
LOG="$HOME/.local/state/nvim/luasnip.log"
before=$(stat -f %m "$LOG" 2>/dev/null || echo 0)
sleep 6 | nvim --headless "$CFG/README.md" -c 'qa!' >/dev/null 2>&1
after=$(stat -f %m "$LOG" 2>/dev/null || echo 0)
[ "$before" = "$after" ] && echo "no new loader errors" || echo "FAIL: check $LOG"
```

(On Linux use `stat -c %Y`. The `stat -f %m` form is the macOS one.)

### 6.3 Snippet counts and no duplicates

Create `/tmp/snipcheck.lua`:

```lua
local ls = require('luasnip')
local out = {}
for _, ft in ipairs({'tex','markdown','arduino','cpp'}) do
  local r = ls.get_snippets(ft, {type='snippets'})
  local a = ls.get_snippets(ft, {type='autosnippets'})
  local seen, dup = {}, {}
  for _, s in ipairs(r) do
    local t = tostring(s.trigger)
    if seen[t] then dup[#dup+1] = t else seen[t] = true end
  end
  out[#out+1] = string.format("%-9s regular=%-3d auto=%-3d dups=%s",
    ft, #r, #a, #dup == 0 and "none" or table.concat(dup, ","))
end
vim.fn.writefile(out, '/tmp/snipcheck.txt')
```

Then open a `.tex` file in that config and run it:

```bash
printf '\\documentclass{article}\n\\begin{document}\nx\n\\end{document}\n' > /tmp/t.tex
sleep 8 | nvim --headless /tmp/t.tex -c "luafile /tmp/snipcheck.lua" >/dev/null 2>&1
cat /tmp/snipcheck.txt
```

Expected:

```
tex       regular=73  auto=0    dups=none
markdown  regular=1   auto=0    dups=none
arduino   regular=21  auto=0    dups=none
cpp       regular=1   auto=0    dups=none
```

(`arduino` counts may differ by ±0 if the Mac has extra snippets; `dups` must be
`none` and `auto` must be `0` on every line.)

### 6.4 Interactive: Rust flow

Needs a real cargo project and **~20 seconds** for rust-analyzer to attach.

```bash
cargo new /tmp/rustprobe && cd /tmp/rustprobe
```

In Neovim on `src/main.rs`, inside `fn main() { ... }` on an empty line:

1. type `pri`
2. wait        → the menu opens automatically; `print!(…)`, `println!(…)`, `print`, `println` are at the top (blink is fuzzy, but prefix matches rank first)
3. `<C-n>`     → moves to the next item
4. `<CR>`      → inserts `println!()` with the cursor inside the parentheses
5. `<Right>`   → cursor moves past `)`
6. type `;`    → line is now `println!();`

Assertions:
- Step 2 must not show fuzzy junk.
- Step 5 must move the cursor exactly one character right.
- Nothing in this flow may require `<Esc>`.

### 6.5 Interactive: snippet fields

In a `.tex` file:

1. type `beg`
2. `<C-k>` → expands to `\begin{environment}` with `environment` selected
3. type `env`
4. `<C-k>` → moves to the next field
5. type `body`
6. `<C-k>` → exits the snippet, cursor after `\end{env}`

Also: type `mk`, `<C-k>` → `$$` with the cursor in the middle, and **nothing may
happen when you type `mk` without `<C-k>`** (no autosnippets).

---

## 7. macOS-specific adjustments

These differ from the Linux source machine. Apply as needed.

### 7.1 Arduino CLI config path

`$CFG/lua/plugins/lsp-config.lua` currently points at the Linux path:

```lua
"-cli-config", vim.fn.expand("~/.arduino15/arduino-cli.yaml"),
```

On macOS arduino-cli stores its config at `~/Library/Arduino15/arduino-cli.yaml`.
Verify the file exists, then use a platform-aware path:

```lua
"-cli-config", vim.fn.expand(
  vim.fn.has("mac") == 1 and "~/Library/Arduino15/arduino-cli.yaml"
                         or  "~/.arduino15/arduino-cli.yaml"),
```

If arduino-cli is not installed at all, either install it
(`brew install arduino-cli`) or leave the block alone — the LSP simply will not
attach to `.ino` files.

### 7.2 rust-analyzer

Do **not** install rust-analyzer through Mason. Use:

```bash
rustup component add rust-analyzer
rust-analyzer --version
```

If a stale Mason copy exists, remove it, otherwise PATH order decides which one
runs:

```bash
ls ~/.local/share/nvim/mason/packages/ | grep -i rust
```

`$CFG/init.lua` prepends `~/.cargo/bin` to `PATH` at startup, which is what makes
the rustup proxy win.

### 7.3 vimtex / texlab forward search

The config already expects `skim`:

```lua
forwardSearch = { executable = "skim", ... }
```

Install it (`brew install --cask skim`) or change it to `open -a Skim` style /
your PDF viewer. Only affects `\lv`-style forward search, not completion.

### 7.4 Other references to check

```bash
grep -rn "sysctl\|skim\|arduino15\|osascript\|pbcopy" "$CFG" --include=*.lua
```

- `init.lua` uses `cmake --build build -j$(sysctl -n hw.ncpu)` — correct on
  macOS, keep.
- Clipboard: Neovim picks up `pbcopy` automatically; nothing to do.
- `clang-format` on save is guarded by `vim.fn.executable("clang-format")`, so a
  missing binary is harmless.

### 7.5 First launch

On first start Mason installs `lua_ls`, `pylsp`, `texlab`,
`arduino_language_server`, `clangd`. Expect several minutes of network activity.
Confirm with:

```
:Mason
:LspInfo
```

---

## 8. Rollback

```bash
cp /tmp/nvim-backup/arduino.lua       "$CFG/LuaSnip/arduino.lua"
cp /tmp/nvim-backup/tex.lua           "$CFG/LuaSnip/tex.lua"
cp /tmp/nvim-backup/Luasnip.lua       "$CFG/lua/plugins/Luasnip.lua"
cp /tmp/nvim-backup/blink.lua         "$CFG/lua/plugins/blink.lua"
cp /tmp/nvim-backup/lsp-config.lua    "$CFG/lua/plugins/lsp-config.lua"
```

If the repo is under git, `git checkout -- nvim/.config/nvim` is equivalent.

---

## 9. Known limitations (do not try to "fix" these)

1. **Blink's matcher is fuzzy.** Typing `pri` can still show unrelated
   subsequence matches lower in the list; prefix matches rank first. Typing one
   or two more characters is the fastest disambiguation.

2. **rust-analyzer needs ~15–20s to attach on a cold start.** During that window
   completion only finds friendly-snippets entries, or nothing. This is not a bug.

3. **TeX completion is intentionally narrow.** Package arguments, prose and
   math do not open the menu; only command names, environment names, label
   definitions, citation arguments and reference arguments do. Snippets there
   expand with `<C-k>`.

---

## 10. Definition of done

- [ ] `nvim --version` is >= 0.12
- [ ] All eleven config files report `OK` from `loadfile`
- [ ] `luasnip.log` gains no new errors on startup
- [ ] tex has 0 autosnippets and 0 duplicate triggers
- [ ] typing `pri` automatically opens the menu with `print`/`println` at the top
- [ ] `pri`/`<C-n>`/`<C-n>`/`<CR>`/`<Right>`/`;` yields `println!();`
- [ ] `<Tab>` only inserts indentation and never expands a snippet
- [ ] `<C-k>` walks snippet fields and exits on the last one
- [ ] typing `mk` in a `.tex` file does nothing until `<C-k>`
- [ ] TeX: `\fra` opens command completion, `\begin{fig` opens environment completion, `\label{fig` opens existing-label completion, `\cite{smi` opens citation completion, `\ref{fig` opens reference completion, `hello` does not
- [ ] Obsidian: typing `[[` immediately lists existing notes only; accepting inserts a complete `[[Note]]` (no `[[]]`); `gf`/Enter follows it; `#` opens tags; prose does not pop
- [ ] `grep -c get_lsp_capabilities` on `lsp-config.lua` returns 1
