-- Search-root resolution for the file finders (snacks picker, telescope).
--
-- The pickers scan from the Neovim working directory by default. That is fine
-- while cwd is a project, but balloons badly when nvim was launched from
-- $HOME: "Find Files" would scan the whole computer.
--
-- Root precedence:
--   1. the directory nvim was started in (cwd), whenever it is a real working
--      directory — do not silently widen a project subdirectory to its git
--      root, and do not switch scopes just because the current buffer lives
--      somewhere else
--   2. obsidian vault root, if the buffer lives in one (only when cwd is
--      $HOME or /)
--   3. git repo root containing the buffer (only when cwd is $HOME or /)
--   4. the buffer's directory (or the alternate/recent file's directory when
--      the current buffer has no file name)
--   5. cwd / $HOME fallback

local M = {}

---@param path string|?
---@return string|?
local function normalize(path)
  if not path or path == "" then
    return nil
  end
  return vim.fs.normalize(path)
end

---@param path string|?
---@param root string|?
---@return boolean
local function is_inside(path, root)
  path, root = normalize(path), normalize(root)
  if not path or not root then
    return false
  end
  return path == root or path:sub(1, #root + 1) == root .. "/"
end

---@param dir string|?
---@param home string
---@return boolean
local function is_meaningful(dir, home)
  return dir ~= nil and dir ~= "" and dir ~= "/" and dir ~= home
end

---@param dir string|?
---@return string|?
local function obsidian_vault_root(dir)
  local ok_vaults, vaults = pcall(require, "config.vaults")
  if not ok_vaults then
    return nil
  end

  for _, vault in ipairs(vaults) do
    local root = normalize(vim.fn.expand(vault.path))
    if is_inside(dir, root) then
      return root
    end
  end
end

---@param dir string|?
---@return string|?
local function git_root(dir)
  if not dir then
    return nil
  end
  local ok_root, root = pcall(vim.fs.root, dir, { ".git", ".hg", ".svn" })
  if ok_root and root then
    return normalize(root)
  end
end

---@return string|?
local function unnamed_buffer_dir(home)
  -- Dashboard/empty buffer: use the alternate file, then the most recent
  -- readable file, instead of falling back to an unscoped $HOME scan.
  local alt = vim.fn.expand("#:p:h")
  if alt ~= "" and vim.fn.isdirectory(alt) == 1 then
    local dir = normalize(alt)
    if is_meaningful(dir, home) then
      return dir
    end
  end

  for _, file in ipairs(vim.v.oldfiles or {}) do
    if vim.fn.filereadable(file) == 1 then
      local dir = normalize(vim.fs.dirname(file))
      if is_meaningful(dir, home) then
        return dir
      end
    end
  end
end

---@return string
function M.root()
  local home = normalize(vim.env.HOME or "~") or "~"
  local cwd = normalize(vim.uv.cwd())
  local buf = vim.api.nvim_buf_get_name(0)
  local has_file = buf ~= ""
  local buf_dir = has_file and normalize(vim.fs.dirname(buf)) or nil

  if not has_file then
    buf_dir = unnamed_buffer_dir(home)
  end

  -- 1. The directory nvim was started in, whenever it is a real working
  --    directory. This keeps a project subdirectory scoped to itself and
  --    matches what `:pwd` shows. Only $HOME / / fall through to the smart
  --    buffer-based roots below.
  if is_meaningful(cwd, home) then
    return cwd
  end

  -- 2. Obsidian vault containing the buffer.
  local vault = obsidian_vault_root(buf_dir)
  if vault then
    return vault
  end

  -- 3. Git repository containing the buffer.
  local root = git_root(buf_dir)
  if root then
    return root
  end

  -- 4. The buffer's own directory.
  if is_meaningful(buf_dir, home) then
    return buf_dir
  end

  -- 5. Last resort. A dead cwd is repaired to $HOME in init.lua, so this is
  --    only reached when there is genuinely nothing better to scan.
  return cwd or home
end

return M
