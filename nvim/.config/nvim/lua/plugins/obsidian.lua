-- Only hand obsidian.nvim workspaces that currently exist. The capture-ss
-- vault lives on /Volumes/LOCUS, which is not always mounted; without this
-- filter obsidian.nvim logs "Skipping workspace ... path does not exist" on
-- every note.
local function build_workspaces()
  local workspaces = {}
  for _, ws in ipairs(require("config.vaults")) do
    if vim.fn.isdirectory(vim.fn.expand(ws.path)) == 1 then
      if ws.name == "capture-ss" then
        ws = vim.tbl_deep_extend("force", ws, {
          overrides = {
            attachments = {
              folder = "40 - Media",
            },
          },
        })
      end
      workspaces[#workspaces + 1] = ws
    end
  end
  return workspaces
end

return {
  "obsidian-nvim/obsidian.nvim",
  version = "3.*",
  lazy = true,
  ft = "markdown",
  config = function(_, opts)
    opts.workspaces = build_workspaces()
    if #opts.workspaces == 0 then
      vim.notify(
        "obsidian.nvim: no vault found (check lua/config/vaults.lua)",
        vim.log.levels.WARN
      )
      return
    end
    require("obsidian").setup(opts)

    -- Obsidian's LSP refuses to complete an empty search, so `[[` shows
    -- nothing until two characters are typed. Allow the empty query: combined
    -- with completion.min_chars = 0 this makes `[[` list the vault's notes
    -- immediately, like the Obsidian app. Only refs/new/footnotes consume this
    -- helper; tags keep their own can_complete.
    local refs = require("obsidian.completion.refs")
    if not refs._blink_allow_empty then
      local original = refs.can_complete
      refs.can_complete = function(request, ref_opts)
        ref_opts = vim.tbl_extend("force", ref_opts or {}, { allow_empty = true })
        return original(request, ref_opts)
      end
      refs._blink_allow_empty = true
    end

    -- TickTick-style pickers, done-date toggle and Home.md helper.
    require("obsidian_tasks").setup()
  end,
  init = function()
    -- obsidian.nvim's default buffer keymap includes <C-a>/<C-x>, which would
    -- shadow the global opencode AI mappings in notes. We install only the
    -- mappings we want in `callbacks.enter_note` below.
    vim.g.obsidian_default_keymap = false

    -- Required for obsidian.nvim UI features; render-markdown also uses it.
    vim.api.nvim_create_autocmd("FileType", {
      pattern = "markdown",
      callback = function()
        vim.opt_local.conceallevel = 1
      end,
    })

    -- Global: works in any buffer while the buffer/cwd is inside a vault.
    -- vault_actions lazy-loads obsidian.nvim and selects the right workspace.
    vim.keymap.set("n", "<leader>on", function()
      require("config.vault_actions").new_from_template()
    end, { desc = "Obsidian: new note from template (vault)" })
  end,
  opts = {
    -- Filled in by build_workspaces() in `config`, so only mounted vaults are
    -- registered (avoids the missing /Volumes/LOCUS warning).
    workspaces = {},

    notes_subdir = "00 - Inbox",
    new_notes_location = "notes_subdir",
    log_level = vim.log.levels.INFO,

    daily_notes = {
      enabled = true,
      folder = "01 - Daily",
      -- strftime formats still work (the new moment-style parser leaves any
      -- string containing '%' to os.date).
      date_format = "%Y-%m-%d",
      alias_format = "%B %-d, %Y",
      default_tags = { "daily-notes" },
      template = "Daily Note",
      -- Old behaviour: a daily note exists for weekends too.
      workdays_only = false,
    },

    -- Completion is served by the built-in obsidian-ls LSP server and
    -- consumed by blink.cmp's `lsp` source.
    completion = {
      -- 0 + the allow_empty shim in `config` above makes [[ list notes
      -- immediately instead of waiting for two typed characters.
      min_chars = 0,
      match_case = false,
      -- [[ suggests existing notes only (like Obsidian's note suggester).
      -- Unresolved links can still be created by following them.
      create_new = false,
    },

    -- Vault convention: plain `[[Note name]]` links (no id|alias prefix).
    link = {
      format = "shortest",
      style = function(opts)
        local anchor = ""
        if opts.anchor then
          anchor = "#" .. opts.anchor.header
        elseif opts.block then
          anchor = "#" .. opts.block.id
        end
        -- obsidian.nvim also calls this for images/unresolved paths where
        -- only `path` is set (e.g. :Obsidian paste_img).
        local label = opts.label
          or (opts.path and vim.fs.basename(tostring(opts.path)))
          or ""
        return string.format("[[%s%s]]", label, anchor)
      end,
    },

    -- Keep the title-based filenames and the hand-written frontmatter.
    note_id_func = function(title)
      if title ~= nil then
        return title
      end
      return tostring(os.date("%Y-%m-%d")) .. "-" .. tostring(math.random(1000, 9999))
    end,

    frontmatter = {
      enabled = true,
      sort = false,
      ---@return table
      func = function(note)
        local out = { tags = note.tags }

        -- Use title as the primary identifier instead of generated ID.
        if note.title then
          out.title = note.title
        end

        -- Only add aliases if there are meaningful ones (not the generated ID).
        if note.aliases and #note.aliases > 0 then
          local meaningful_aliases = {}
          for _, alias in ipairs(note.aliases) do
            if not alias:match("^%d+%-") then
              table.insert(meaningful_aliases, alias)
            end
          end
          if #meaningful_aliases > 0 then
            out.aliases = meaningful_aliases
          end
        end

        -- Preserve manually added frontmatter fields.
        if note.metadata ~= nil and not vim.tbl_isempty(note.metadata) then
          for k, v in pairs(note.metadata) do
            out[k] = v
          end
        end

        return out
      end,
    },

    templates = {
      enabled = true,
      folder = "99 - Templates/nvim",
      date_format = "%Y-%m-%d",
      time_format = "%H:%M",
      substitutions = {
        week = function()
          return os.date("%W")
        end,
        day_name = function()
          return os.date("%A, %B %d")
        end,
      },
    },

    -- Open external URLs/images with the OS handler (vim.ui.open default).
    open = {
      use_advanced_uri = false,
    },

    picker = {
      name = "telescope.nvim",
      note_mappings = {
        new = "<C-x>",
        insert_link = "<C-l>",
      },
      tag_mappings = {
        tag_note = "<C-x>",
        insert_tag = "<C-l>",
      },
    },

    search = {
      sort_by = "modified",
      sort_reversed = true,
      max_lines = 1000,
    },

    open_notes_in = "current",

    -- render-markdown.nvim owns the visual rendering in this setup.
    ui = {
      enable = false,
    },
    -- The Obsidian-style footer adds an extra virtual line; keep the buffer
    -- visually identical to the pre-upgrade setup.
    footer = {
      enabled = false,
    },

    -- Do not create a checkbox from <CR> on ordinary lines (the old plugin
    -- only toggled existing checkboxes).
    checkbox = {
      create_new = false,
    },

    attachments = {
      folder = "40 - Media",
    },

    -- Use the non-legacy command names (:Obsidian today, :Obsidian
    -- new_from_template, ...) — v3.16 warns on every note otherwise.
    legacy_commands = false,

    callbacks = {
      -- Re-add the buffer-local mappings the old config declared under
      -- `mappings` (removed upstream in v3.16). obsidian.nvim's own default
      -- buffer keymap is disabled in `init` above.
      enter_note = function()
        vim.keymap.set("n", "<CR>", function()
          return require("obsidian_tasks").smart_action()
        end, { buffer = true, expr = true, desc = "Obsidian: smart action" })

        local function map(lhs, rhs, desc)
          vim.keymap.set("n", lhs, rhs, { buffer = true, desc = desc })
        end

        -- `includeexpr` alone makes gf unreliable when the cursor is on the
        -- [[ brackets rather than the link text. Resolve the link under the
        -- cursor first, then fall back to built-in gf for ordinary filenames.
        map("gf", function()
          local ok, link = pcall(function()
            return require("obsidian.api").cursor_link()
          end)
          if ok and link then
            require("obsidian.actions").follow_link()
          else
            vim.cmd("normal! gf")
          end
        end, "Follow link / file")

        map("<leader>ch", function()
          require("obsidian_tasks").toggle()
        end, "Checkbox: toggle (+done date)")

        map("<leader>tt", function()
          vim.cmd("ObsidianTasksToday")
        end, "Tasks: today / overdue")
        map("<leader>ta", function()
          vim.cmd("ObsidianTasksAll")
        end, "Tasks: all open")
        map("<leader>ti", function()
          vim.cmd("ObsidianTasksInbox")
        end, "Tasks: inbox (no date)")
        map("<leader>td", function()
          vim.cmd("ObsidianTasksDone")
        end, "Tasks: done (last 30 days)")

        map("<leader>tw", function()
          local dir = rawget(_G, "Obsidian") and _G.Obsidian.dir
          if not dir then
            return
          end
          vim.cmd("edit " .. vim.fn.fnameescape(vim.fs.joinpath(tostring(dir), "Home.md")))
        end, "Open Home.md")

        map("<leader>od", "<cmd>Obsidian today<cr>", "Open today's daily note")
      end,
    },
  },
}
