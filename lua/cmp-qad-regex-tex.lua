local M = {}

function M:is_available()
  return vim.bo.filetype == "tex"
end

function M:get_keyword_pattern()
  return [[\\[\w@]+]]
end

M.test_doc = [[
  \documentclass{article}
  \usepackage{amsmath}
  \newcommand{\abc}{xyz}
  \newcommand{\foo}[1]{#1}
  \def\xyz#1#2{#1 + #2}
  \DeclareMathOperator{\opname}{Op}
  \newenvironment{myenv}{\begin{center}}{\end{center}}
  \section{Test}
  \abc
  \foo{bar}
  \xyz{a}{b}
  \opname
  \begin{myenv}
    Content
  \end{myenv}
  % Potential issue: nested commands or complex args may need treesitter for precision
]]

M.expected = {}

function M:find_keywords(codeLines)
  local ts_type = require'cmp-qad-util'.treesitter_type()
  local in_array = ts_type == "array_creation_expression"

  local patterns = {
    ["newcommand"] = "\\newcommand\\{(\\[\\w@]+)\\}",
    ["newcommand_args"] = "\\newcommand\\{(\\[\\w@]+)\\}\\[%d+\\]",
    ["def"] = "\\def\\(\\w@+\\)",
    ["declaremathop"] = "\\DeclareMathOperator\\{(\\w@+)}",
    ["newenvironment"] = "\\newenvironment\\{(\\w+)}",
    ["custom_command"] = "(\\[\\w@]+)", -- Matches any \command in the document
  }
  local result = {}
  local seen = {}

  local function add(i, sub, line)
    if not seen[i] then
      seen[i] = true
      table.insert(result, { qdline = line, textEditText = i, cmp = { kind_text = "latex_command " .. line }, label = string.sub(i, sub, 999)})
    end
  end

  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    for patternDesc, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      if #matches > 0 then
        for _, match in ipairs(matches) do
          for m in string.gmatch(match, "[^ ,]+") do
            if string.sub(m, 1, 1) == '&' then
              m = string.sub(m, 2)
            end

            if string.sub(m, 1, 1) == '\\' then
              add("'" .. string.sub(m, 2) .. "' => " .. m, 0, 1)
            end

            if string.sub(m, 1, 3) == '...' then
              add(string.sub(m, 4), 1, i)
              add(m, 0, 99999)
            else
              add(m, 1, i)
            end
          end
        end
      end
    end
  end
  return result
end

function M:complete(params, callback)
  print(vim.inspect('HEE'))
  local line = params.context.cursor.line
  local lines = vim.api.nvim_buf_get_lines(0, 0, line + 1, 0)
  local found = M:find_keywords(lines)
  callback(found)
end

return M
