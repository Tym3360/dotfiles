-- Commands that should work whenever the editor is inside a vault folder, not
-- only in Markdown note buffers. The obsidian.nvim plugin is lazy-loaded on
-- Markdown; these helpers force-load it and select the workspace that matches
-- the current buffer/cwd before invoking a command.

local M = {}

---@param path string|obsidian.Path
---@return string
local function normalize(path)
  return vim.fs.normalize(vim.fn.expand(tostring(path)))
end

---@param path string
---@param root string
---@return boolean
local function is_inside(path, root)
  path, root = normalize(path), normalize(root)
  return path == root or path:sub(1, #root + 1) == root .. "/"
end

--- Return the root/name of the mounted vault containing the current buffer or
--- cwd, preferring the buffer. Returns nil outside a vault.
---@return string|?
---@return table|?
function M.current_vault()
  local candidates = {}

  local buf = vim.api.nvim_buf_get_name(0)
  if buf ~= "" and not buf:match("^%a[%w+.-]*://") then
    local dir = vim.fs.dirname(buf)
    if dir and dir ~= "" then
      candidates[#candidates + 1] = dir
    end
  end

  -- The window's cwd, not the process cwd, so :lcd into a vault works too.
  local ok_cwd, cwd = pcall(vim.fn.getcwd)
  if not ok_cwd or cwd == "" then
    cwd = vim.uv.cwd()
  end
  if cwd then
    candidates[#candidates + 1] = cwd
  end

  for _, dir in ipairs(candidates) do
    for _, vault in ipairs(require("config.vaults")) do
      local root = normalize(vault.path)
      if vim.fn.isdirectory(root) == 1 and is_inside(dir, root) then
        return root, vault
      end
    end
  end
end

---@param root string
---@return boolean
local function ensure_obsidian(root)
  local ok_lazy, lazy = pcall(require, "lazy")
  if ok_lazy then
    pcall(lazy.load, { plugins = { "obsidian.nvim" } })
    -- lazy.load is normally synchronous; tolerate a queued load.
    vim.wait(1000, function()
      return rawget(_G, "Obsidian") ~= nil
    end, 10)
  end

  local state = rawget(_G, "Obsidian")
  if not state then
    return false
  end

  local matched = false
  local ok_workspace, workspace = pcall(require, "obsidian.workspace")
  if ok_workspace and state.workspaces then
    for _, ws in ipairs(state.workspaces) do
      -- Prefer the resolved vault root; fall back to the configured path.
      local ws_root = tostring(ws.root or ws.path)
      if is_inside(root, ws_root) or is_inside(ws_root, root) then
        local current = state.workspace and tostring(state.workspace.root)
        matched = current == ws_root or pcall(workspace.set, ws)
        break
      end
    end
  end

  if not matched then
    vim.notify(
      "obsidian.nvim: vault is not registered (reload obsidian.nvim): " .. root,
      vim.log.levels.WARN
    )
    return false
  end

  return vim.fn.exists(":Obsidian") == 2
end

--- Create a note from a template, regardless of the current buffer's filetype.
function M.new_from_template()
  local root = M.current_vault()
  if not root then
    vim.notify(
      "obsidian.nvim: <leader>on only works inside a configured vault",
      vim.log.levels.WARN
    )
    return
  end

  if not ensure_obsidian(root) then
    vim.notify("obsidian.nvim: failed to load or select the vault workspace", vim.log.levels.ERROR)
    return
  end

  vim.cmd("Obsidian new_from_template")
end

return M
