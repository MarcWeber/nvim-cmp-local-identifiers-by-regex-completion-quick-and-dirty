local M = {}

function M:is_available()
  return vim.bo.filetype == "dosbatch"
end

function M:get_keyword_pattern()
  return [[\k\+]]
end

M.test_doc = [[
SET A=
]]

function M:find_keywords(codeLines, word_before_cursor)
  local patterns = {
    -- Case-insensitive SET variable definitions (e.g., SET var=value)
    ["set"] = "SET%s+([%w_]+)" .. "[^%w_]*",
    -- Case-insensitive labels (e.g., :label)
    ["label"] = ":[%s]*([%w_]+)",
    -- Case-insensitive environment variables (e.g., %VAR%)
    ["env_var"] = "%%([%w_]+)%%",
    -- Case-insensitive CALL targets (e.g., CALL :subroutine)
    ["call"] = "CALL%s+:[%s]*([%w_]+)",
    -- Case-insensitive FOR variables (e.g., FOR %%i IN ...)
    ["for_var"] = "FOR%s+%%%%([%w_]+)",
  }
  
  local result = {}
  local seen = {}
  
  for i = #codeLines, 1, -1 do
    local line = string.upper(codeLines[i]) -- Convert to uppercase for case-insensitive matching
    for key, pattern in pairs(patterns) do
      for match in line:gmatch(pattern) do
        for m in match:gmatch("[^ ,]+") do
          if not seen[m] and not (i == #codeLines and m == string.upper(word_before_cursor)) then
            seen[m] = true
            -- Add plain variable/label first
            table.insert(result, {
              qdline = i,
              textEditText = m,  -- Complete as plain VARIABLE or LABEL
              cmp = { kind_text = key == "label" and "batch_label" or "batch_variable" },
              label = m
            })
            -- Add %VARIABLE% for variables (skip for labels)
            if key ~= "label" and key ~= "call" then
              table.insert(result, {
                qdline = i,
                textEditText = "%" .. m .. "%",  -- Complete as %VARIABLE%
                cmp = { kind_text = "batch_variable" },
                label = "%" .. m .. "%"
              })
            end
          end
        end
      end
    end
  end
  return result
end

function M:complete(params, callback)
  local line = params.context.cursor.line
  local lines = vim.api.nvim_buf_get_lines(0, 0, line + 1, 0)

  local cursor = vim.api.nvim_win_get_cursor(0)
  local line = cursor[1] - 1
  local col = cursor[2]
  local before_cursor = string.sub(lines[#lines], 1, col)
  local word_before_cursor = before_cursor:match("%w+$") or ""

  local found = M:find_keywords(lines, word_before_cursor)
  callback(found)
end

return M
