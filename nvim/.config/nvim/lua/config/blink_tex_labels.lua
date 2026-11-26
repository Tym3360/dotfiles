-- blink.cmp source: existing \label{...} names for \label{...} completion.
--
-- texlab completes labels for \ref{...} but intentionally returns nothing for
-- \label{...} (labels are definitions, not references). This source scans the
-- current buffer plus the surrounding TeX project with ripgrep, so \label{
-- offers the labels already used in the project (Overleaf-style consistency).
--
-- The source is only enabled from blink's TeX per-filetype function; it still
-- checks the cursor context defensively.

local source = {}

local CACHE_TTL_MS = 2000
local cache = { root = nil, labels = nil, at = 0 }
local in_flight = false
local waiting = {}

function source.new()
  return setmetatable({}, { __index = source })
end

function source:enabled()
  return vim.tbl_contains({ "tex", "plaintex", "latex" }, vim.bo.filetype)
end

function source:get_trigger_characters()
  return { "{" }
end

local function buffer_labels()
  local labels = {}
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    for label in line:gmatch("\\label%s*{([^}]+)}") do
      labels[label] = true
    end
  end
  return labels
end

local function project_root()
  local root = vim.fs.root(0, { ".git", ".latexmkrc", "latexmkrc", "main.tex", "Makefile" })
  if root then
    return vim.fs.normalize(root)
  end
  local file = vim.api.nvim_buf_get_name(0)
  return file ~= "" and vim.fs.normalize(vim.fs.dirname(file)) or nil
end

---@param root string|?
---@param callback fun(labels: table<string, boolean>)
local function project_labels(root, callback)
  if not root then
    callback({})
    return
  end

  local now = vim.uv.now()
  if cache.root == root and cache.labels and now - cache.at < CACHE_TTL_MS then
    callback(cache.labels)
    return
  end

  -- Typing a label name fires this source on every keystroke. Coalesce those
  -- requests into the one rg process that is already running.
  if in_flight then
    waiting[#waiting + 1] = callback
    return
  end
  in_flight = true
  waiting = { callback }

  -- -o + --no-filename gives one "\label{...}" per line; parsing the labels
  -- themselves avoids output-format assumptions and keeps the scan cheap.
  local argv = {
    "rg",
    "--no-heading",
    "--no-line-number",
    "--no-filename",
    "-o",
    "\\\\label\\{[^}]+\\}",
    "-g",
    "*.tex",
    ".",
  }

  vim.system(argv, { cwd = root, text = true }, function(obj)
    vim.schedule(function()
      local labels = {}
      if obj.code == 0 and obj.stdout then
        for line in obj.stdout:gmatch("[^\r\n]+") do
          local label = line:match("\\label%s*{([^}]+)}")
          if label then
            labels[label] = true
          end
        end
      end
      cache = { root = root, labels = labels, at = vim.uv.now() }

      local callbacks = waiting
      waiting = {}
      in_flight = false
      for _, cb in ipairs(callbacks) do
        cb(labels)
      end
    end)
  end)
end

function source:get_completions(_, callback)
  local bufnr = vim.api.nvim_get_current_buf()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_buf_get_lines(bufnr, row - 1, row, false)[1] or ""
  local before = line:sub(1, col)
  local prefix = before:match("\\label%s*{([^}]*)$")

  if not prefix then
    callback({ items = {}, is_incomplete_forward = false, is_incomplete_backward = false })
    return
  end

  local start_col = col - #prefix
  local in_buffer = buffer_labels()

  project_labels(project_root(), function(project)
    local labels = {}
    for label in pairs(project) do
      labels[label] = true
    end
    -- Current-buffer labels take precedence over the cached project scan.
    for label in pairs(in_buffer) do
      labels[label] = true
    end

    local items = {}
    for label in pairs(labels) do
      items[#items + 1] = {
        label = label,
        kind = vim.lsp.protocol.CompletionItemKind.Reference,
        -- Current-buffer labels first, then alphabetical.
        sortText = (in_buffer[label] and "0" or "1") .. label,
        insertTextFormat = vim.lsp.protocol.InsertTextFormat.PlainText,
        textEdit = {
          newText = label,
          range = {
            start = { line = row - 1, character = start_col },
            ["end"] = { line = row - 1, character = col },
          },
        },
      }
    end

    callback({
      items = items,
      is_incomplete_forward = false,
      is_incomplete_backward = false,
    })
  end)
end

return source
