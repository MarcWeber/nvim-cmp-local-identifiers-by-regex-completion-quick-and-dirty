local M = {}

function M:is_available()
  local ft = vim.bo.filetype
  return ft == "typescript" or ft == "typescriptreact"
end

function M:get_keyword_pattern()
  return [[\k\+]]
end

--- @param codeLines table List of lines in the buffer
--- @param word_before_cursor string The word currently being typed
function M:find_keywords(codeLines, word_before_cursor)
  -- Patterns now focus on capturing the "block" of text containing variable names
  local patterns = {
    ["const_let_var"] = "[const|let|var]%s+([^=;]+)",
    ["type_decl"]     = "type%s+([%w_$]+)",
    ["lambda_args"]   = "%(([^%)]+)%).*=>",
    ["function_args"] = "function%s*[%w_$]*%(([^%)]+)%)",
    ["for_loop"]      = "for%s*%(%s*[const|let|var]%s+([^%)%]}]+)%)",
    ["import_stmt"]   = "import%s+(.*)%sfrom",
  }

  -- Keywords/syntax to ignore when tokenizing the captured blocks
  local ignore_list = {
    ["const"] = true, ["let"] = true, ["var"] = true, 
    ["of"] = true, ["in"] = true, ["as"] = true, 
    ["import"] = true, ["from"] = true, 
    -- ["type"] = true,
    ["any"] = true, ["number"] = true, ["string"] = true, ["boolean"] = true,
    ["Array"] = true, ["default"] = true, ["*"] = true
  }

  local result = {}
  local seen = {}

  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    
    for _, pattern in pairs(patterns) do
      local match = line:match(pattern)
      
      if match then
        -- Extract only valid JS identifiers [%w_$]+ from the matched block
        for m in string.gmatch(match, "[%w_$]+") do
          local is_not_ignored = not ignore_list[m]
          local is_not_current_word = not (i == #codeLines and m == word_before_cursor)
          
          if is_not_ignored and is_not_current_word and not seen[m] then
            seen[m] = true
            table.insert(result, {
              qdline = i,
              textEditText = m,
              cmp = { kind_text = "typescript_local_keyword" },
              label = m
            })
          end
        end
      end
    end
  end
  return result
end

function M:complete(params, callback)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local line_idx = cursor[1]
  local col = cursor[2]
  
  -- Get lines from start of buffer to current cursor line
  local lines = vim.api.nvim_buf_get_lines(0, 0, line_idx, false)
  if #lines == 0 then return callback({}) end

  local current_line = lines[#lines]
  local before_cursor = string.sub(current_line, 1, col)
  local word_before_cursor = before_cursor:match("[%w_$]+$") or ""

  local found = M:find_keywords(lines, word_before_cursor)
  callback(found)
end

return M
