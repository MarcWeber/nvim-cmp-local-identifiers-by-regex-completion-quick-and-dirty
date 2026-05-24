local M = {}

function M:is_available()
  return vim.bo.filetype == "typst"
end

function M:get_keyword_pattern()
  -- Typst identifiers can contain dashes
  return [[\k\+]]
end

M.test_doc = [[
  #let my-var = 10
  #let add(a, b) = a + b
  #import "@preview/touying:0.6.1": *
  #import "utils.typ": helper-func
  #let (x, y) = (1, 2)
  #show heading: it => it
  #let template(title: "", body) = { .. }
]]

function M:find_keywords(codeLines)
  print(vim.inspect("A<"))
  local patterns = {
    -- Matches #let var = ... or #let var(args) = ...
    ["let_def"] = "#let%s+([%w%-]+)",
    -- Matches function parameters in #let f(arg1, arg2)
    ["func_args"] = "#let%s+[%w%-]+%(([^)]+)%)",
    -- Matches destructuring #let (x, y) = ...
    ["destructure"] = "#let%s*%(([^)]+)%)",
    -- Matches imports: #import "..." : name
    ["import_name"] = "#import%s+.-:%s*([%w%-]+)",
    -- Matches closure arguments: it => ...
    ["closure"] = "([%w%-]+)%s*=>",
  }
  
  local result = {}
  local seen = {}

  local function add(word, line_idx)
    if not seen[word] then
      seen[word] = true
      table.insert(result, {
        qdline = line_idx,
        textEditText = word,
        cmp = { kind_text = "typst_local" },
        label = word
      })
    end
  end

  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    for _, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      if #matches > 0 then
        for _, match in ipairs(matches) do
          -- Split multiple arguments or destructured vars by comma
          for m in string.gmatch(match, "[^,%s:]+") do
            -- Clean up parameter defaults (e.g., "title: \"\"" -> "title")
            local clean_m = m:match("^([%w%-]+)")
            if clean_m then
              -- Personal preference: Add # prefix for vars if they are likely used as commands
              add(clean_m, i)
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
  local lines = vim.api.nvim_buf_get_lines(0, 0, line + 1, false)
  local found = M:find_keywords(lines)
  callback(found)
end

return M
