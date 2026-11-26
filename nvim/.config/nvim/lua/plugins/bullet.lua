return {
  "dkarter/bullets.vim",
  ft = { "markdown", "text", "gitcommit" },
  config = function()
    -- Enable for markdown and text files
    vim.g.bullets_enabled_file_types = { "markdown", "text", "gitcommit" }

    -- Customize bullet types
    vim.g.bullets_outline_levels = { "ROM", "ABC", "num", "abc", "rom", "std-" }

    -- Enable auto-wrapping
    vim.g.bullets_set_mappings = 1

    -- Renumber on insert/delete
    vim.g.bullets_renumber_on_change = 1

    -- Custom key mappings (checkbox toggle removed - obsidian.nvim handles it)
    vim.g.bullets_custom_mappings = {
      {"imap", "<cr>", "<Plug>(bullets-newline)"},
      {"nmap", "o", "<Plug>(bullets-newline)"},
      {"vmap", "gN", "<Plug>(bullets-renumber)"},
      {"nmap", "gN", "<Plug>(bullets-renumber)"},
      {"imap", "<C-t>", "<Plug>(bullets-demote)"},
      {"nmap", ">>", "<Plug>(bullets-demote)"},
      {"imap", "<C-d>", "<Plug>(bullets-promote)"},
      {"nmap", "<<", "<Plug>(bullets-promote)"},
    }

    -- bullets.vim installs a buffer-local insert-mode <CR> in list filetypes.
    -- Without this override it would swallow the completion menu's Enter:
    -- accept the selected blink item when the menu is open, otherwise run
    -- bullets' usual new-bullet behaviour.
    vim.api.nvim_create_autocmd("BufWinEnter", {
      callback = function(ev)
        local enabled = vim.g.bullets_enabled_file_types or {}
        if not vim.tbl_contains(enabled, vim.bo[ev.buf].filetype) then
          return
        end
        vim.keymap.set("i", "<CR>", function()
          local blink = require("blink.cmp")
          if blink.is_menu_visible() then
            blink.select_and_accept()
            return
          end
          local keys = vim.api.nvim_replace_termcodes("<Plug>(bullets-newline)", true, false, true)
          vim.api.nvim_feedkeys(keys, "m", false)
        end, { buffer = ev.buf, desc = "Accept completion / new bullet" })
      end,
    })
  end,
}
