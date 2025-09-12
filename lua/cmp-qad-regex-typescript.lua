local M = {}
function M:is_available()
  return vim.bo.filetype == "typescript"
end
function M:get_keyword_pattern()
  return [[\k\+]]
end
M.test = {
  word_before_cursor = "A",
  doc = [[
  const N1 = 7
  const [N3, N2] = [1,2]
  const {N4, N5} = 7
  let N6 = 7
  var N7 = 7
  const N8 = 7
  (N9) => ..
  (N10: Array<Number>) => ..
  function(N17: Array<Number>) => ..
  function(N18){}
  for (let N11 of [2])
  for (let N12 in {"a": 20})
  import {N15,N16} from ..
  import * as N13 from ..
  import * as N14 from ..
  for (let command of dwc.commands) {
  for (let command of A) {

  for (var ixx = 0; ixx < count ; ixx++) {
]]
}

M.expected = { }

function M:find_keywords(codeLines, word_before_cursor)
  local patterns = {
    ["assignment_keyword_const"] = "const%s+([%w_$]+)%s+=",
    ["assignment_keyword_var"] = "var%s+([%w_$]+)%s+=",
    ["assignment_keyword_let"] = "let%s+([%w_$]+)%s+=",
    -- ["assignment_list_const"] = "const%s+%[([^%]]+)%]",
    ["assignment_list_const"] = "const%s+([%w_$]+)",
    -- ["assignment_list_var"] = "var%s+%[([^%]]+)%]",
    ["assignment_list_var"] = "var%s+([%w_$]+)",
    -- ["assignment_list_let"] = "let%s+%[([^%]]+)%]",
    ["assignment_list_let"] = "let%s+([%w_$]+)",
    ["assignment_dict_const"] = "const%s+{([^}]+)}",
    ["assignment_dict_var"] = "var%s+{([^}]+)}",
    ["type"] = "type%s+([%w_$]+)",
    ["assignment_dict_let"] = "let%s+{([^}]+)}",
    ["lambda_args"] = "%([^%)]+%)%s*=>",
    ["function_args"] = "function%(([^%)]+)%)",
    ["for_var"] = "for%s*%(var%s+([^)%]}]+)%)",
    ["for_const"] = "for%s*%(const%s+([^)%]}]+)%)",
    ["for_let"] = "for%s*%(let%s+([^%)%]}]+)%)",
    ["import"] = "import%s+(.*)%sfrom",
  }
  local result = {}
  local seen = {}
  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    for patternDesc, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      if #matches > 0 then
        for _, match in ipairs(matches) do
          for m in string.gmatch(match, "[^ ,]+") do
            m = string.gsub(m, "[({}):]", "")
            if not seen[m] and not (m == "=>" ) and not (m == "as") and not (m == "*") and not (m == "of" and patternDesc == "for_let") and not (i == #codeLines and m == word_before_cursor) then
              seen[m] = true
              table.insert(result, { qdline = i, textEditText = m, cmp = { kind_text = "typescript_local_keyword" .. i }, label = string.sub(m, 1, 999) })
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
  local word_before_cursor = before_cursor:match("%w+$")

  local found = M:find_keywords(lines, word_before_cursor)
  callback(found)
end

return M
