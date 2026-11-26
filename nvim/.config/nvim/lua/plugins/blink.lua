-- blink.cmp: LSP / path / snippets / buffer completion.
--
-- Replaces nvim-cmp entirely. Obsidian completion is provided by obsidian-ls
-- (the LSP server built into obsidian.nvim v3.16+), not by nvim-cmp sources.
--
-- TeX is intentionally restricted: the menu only opens while typing a command
-- name (\fra, \section, ...), inside an environment name (\begin{...},
-- \end{...}), inside a label definition (\label{...}), inside a citation
-- argument (\cite{...}, \citep[see][p.2]{...}, ...), or inside a reference
-- argument (\ref{...}, \eqref{...}, \autoref{...}, \cref{...}, ...).
-- Nothing opens in prose or math.

-- Prose filetypes where the menu must never appear while typing ordinary
-- words. Completion is still available on demand with <C-n>/<C-p>; Markdown
-- keeps the automatic link/tag triggers from obsidian-ls.
local PROSE_FILETYPES = {
  markdown = true,
  quarto = true,
  text = true,
  gitcommit = true,
  rst = true,
  asciidoc = true,
  org = true,
  norg = true,
  mail = true,
}

-- Return the TeX completion context at the cursor:
-- "command", "command_trigger", "environment", "label", "citation",
-- "reference", or nil for prose/math.
local function tex_context()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local before = line:sub(1, col)

  -- A control sequence being typed: \fra, \cite, \section, ...
  if before:match("\\[%a@]+$") then
    local command = before:match("\\([%a@]+)$")
    -- Once the command name is complete, keep tex_labels in the list: it
    -- advertises "{" as a trigger character, so the menu opens as soon as
    -- "{" is typed instead of waiting for the first character of the argument.
    if
      command == "begin"
      or command == "end"
      or command == "label"
      or command:match("^%a*[cC]ite%a*$")
      or (command:match("^%a*[rR]ef$") and command ~= "hyperref")
    then
      return "command_trigger"
    end
    return "command"
  end

  -- Environment name: texlab suggests environments here (figure, itemize, ...).
  if before:match("\\begin%s*{[^}]*$") or before:match("\\end%s*{[^}]*$") then
    return "environment"
  end

  -- Label definition: texlab has no items for \label, so use the project's
  -- existing label names (config.blink_tex_labels).
  if before:match("\\label%s*{[^}]*$") then
    return "label"
  end

  -- Inside a citation argument. Handles the optional arguments of biblatex
  -- commands and multiple comma-separated keys.
  local cite = "\\%a*[cC]ite%a*%*?%s*"
  if
    before:match(cite .. "%[[^%]]*%]%s*%[[^%]]*%]%s*{[^}]*$")
    or before:match(cite .. "%[[^%]]*%]%s*{[^}]*$")
    or before:match(cite .. "{[^}]*$")
  then
    return "citation"
  end

  -- Inside a reference argument: \ref{...}, \eqref{...}, \pageref{...},
  -- \autoref{...}, \cref{...}, \Cref{...}, \vref{...}, ...
  -- Every common reference command ends in "ref"; \hyperref is excluded
  -- because its braces contain link text, not a label.
  -- Use the last reference command on the line, so an earlier \ref{...} does
  -- not mask a later \autoref{...} (or vice versa).
  local ref_cmd = before:match(".*\\(%a*[rR]ef)")
  if ref_cmd and ref_cmd ~= "hyperref" then
    local ref = "\\" .. ref_cmd .. "%*?%s*"
    if
      before:match(ref .. "%[[^%]]*%]%s*%[[^%]]*%]%s*{[^}]*$")
      or before:match(ref .. "%[[^%]]*%]%s*{[^}]*$")
      or before:match(ref .. "{[^}]*$")
    then
      return "reference"
    end
  end

  return nil
end

local function auto_show(ctx)
  local ft = vim.bo.filetype

  -- TeX: automatic only in real command/env/label/cite/ref contexts. The
  -- snippets source stays available in prose for a manual <C-n>, but must
  -- never auto-open there.
  if ft == "tex" or ft == "plaintex" or ft == "latex" then
    return tex_context() ~= nil
  end

  -- Markdown/Quarto: only auto-open when the context was started by a real
  -- trigger character ([[, #tag, ^block). Ordinary keywords stay quiet.
  if ft == "markdown" or ft == "quarto" then
    return ctx.trigger.initial_kind == "trigger_character"
  end

  -- Long-form text: never auto-open. <C-n>/<C-p> still force the menu.
  if PROSE_FILETYPES[ft] then
    return false
  end

  return true
end

local function tex_sources()
  local kind = tex_context()
  if kind == "label" then
    return { "tex_labels" }
  end
  if kind == "command_trigger" then
    return { "lsp", "tex_labels" }
  end
  if kind then
    return { "lsp" }
  end

  -- Prose/math: no automatic menu, but keep snippets available for the
  -- manual <C-n> menu (same as Markdown).
  return { "snippets" }
end

-- Markdown/Quarto: inside an Obsidian link/tag trigger, only obsidian-ls
-- should contribute (notes for [[, tags for #). Elsewhere snippets stay
-- available for the manual C-n menu, but never auto-open.
local function markdown_sources()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local before = line:sub(1, col)

  if before:match("%[%[[^%]]*$") or before:match("#[%w_/-]*$") then
    return { "lsp" }
  end
  return { "lsp", "snippets" }
end

local function has_completion_sources()
  local ok, sources = pcall(require, "blink.cmp.sources.lib")
  if not ok then
    return true
  end
  local ok_ids, ids = pcall(sources.get_enabled_provider_ids, "default")
  return ok_ids and #ids > 0
end

return {
  "saghen/blink.cmp",
  version = "1.*", -- v1 is the stable line; v2 is still under active development

  dependencies = {
    "L3MON4D3/LuaSnip",
    "rafamadriz/friendly-snippets",
  },

  opts = {
    keymap = {
      -- Enter accepts the selected item; otherwise it falls back to a newline.
      preset = "enter",

      -- Tab stays indentation (see init.lua); snippets stay on <C-k>/<C-j>.
      ["<Tab>"] = false,
      ["<S-Tab>"] = false,
      ["<C-k>"] = false,
      ["<C-j>"] = false,
      -- Left to macOS (input-source switching), as in the old config. Use
      -- <C-n>/<C-p> to open the menu manually.
      ["<C-Space>"] = false,

      ["<C-e>"] = { "cancel" },
      ["<C-y>"] = { "select_and_accept" },
      -- Keep the old nvim-cmp muscle memory: C-n/C-p open the menu when it is
      -- closed, otherwise they move through it.
      ["<C-n>"] = {
        function(cmp)
          if not cmp.is_menu_visible() then
            -- Avoid blink's "Loading..." placeholder in contexts where the
            -- per-filetype source list is empty (e.g. old TeX prose bug).
            if has_completion_sources() then
              cmp.show()
            end
            return true
          end
        end,
        "select_next",
        "fallback_to_mappings",
      },
      ["<C-p>"] = {
        function(cmp)
          if not cmp.is_menu_visible() then
            if has_completion_sources() then
              cmp.show()
            end
            return true
          end
        end,
        "select_prev",
        "fallback_to_mappings",
      },
    },

    completion = {
      -- VSCode-like: first item is highlighted, but nothing is inserted into
      -- the buffer until you accept it.
      list = { selection = { preselect = true, auto_insert = false } },
      documentation = { auto_show = true, auto_show_delay_ms = 500 },
      -- Code and TeX contexts auto-open; prose types stay quiet. Manual
      -- <C-n>/<C-p> always works because blink's show command bypasses this.
      menu = { auto_show = auto_show },
      trigger = {
        show_on_keyword = true,
        show_on_trigger_character = true,
        show_in_snippet = true,
      },
    },

    sources = {
      default = { "lsp", "path", "snippets", "buffer" },

      per_filetype = {
        -- Obsidian: obsidian-ls owns link/tag completion. In a [[/# context
        -- only the LSP contributes (notes/tags, no snippet noise); elsewhere
        -- snippets are available on demand but never auto-open in prose.
        -- Buffer words are intentionally excluded from Markdown.
        markdown = markdown_sources,
        quarto = markdown_sources,

        -- TeX: command names and citation keys only.
        tex = tex_sources,
        plaintex = tex_sources,
        latex = tex_sources,
      },

      providers = {
        -- The default lsp fallback is buffer words. The buffer source is
        -- already in `sources.default`, and the fallback would leak prose
        -- words into Markdown/TeX, so disable the fallback explicitly.
        lsp = {
          fallbacks = {},
          -- obsidian-ls emits an empty "[[]]" item for an empty [[ search
          -- (a note with no usable title). It is not a real link target, and
          -- accepting it produces a dead link.
          transform_items = function(_, items)
            return vim.tbl_filter(function(item)
              local label = item.label or ""
              local new_text = (item.textEdit and item.textEdit.newText) or item.insertText or ""
              return label ~= "[[]]" and new_text ~= "[[]]"
            end, items)
          end,
        },
        -- Existing \label{...} names from the current buffer/project.
        tex_labels = {
          name = "TeX labels",
          module = "config.blink_tex_labels",
          fallbacks = {},
        },
      },
    },

    snippets = { preset = "luasnip" },
    fuzzy = {
      implementation = "prefer_rust",
      sorts = {
        -- obsidian-ls marks "create new note" candidates with a "(create)"
        -- suffix. Keep existing notes first even when the fuzzy score of the
        -- shorter create candidate is higher.
        function(a, b)
          local a_create = a.label:match("%(create%)$") ~= nil
          local b_create = b.label:match("%(create%)$") ~= nil
          if a_create ~= b_create then
            return b_create
          end
        end,
        "score",
        "sort_text",
      },
    },
    signature = { enabled = false }, -- normal-mode <C-k> keeps LSP signature help
    cmdline = { enabled = false }, -- leave command-line completion unchanged
  },

  opts_extend = { "sources.default" },
}
