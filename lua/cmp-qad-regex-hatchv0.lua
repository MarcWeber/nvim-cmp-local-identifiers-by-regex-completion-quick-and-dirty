-- HATCH v0 Variable and Token Extractor
local M = {}

function M:is_available()
  return vim.bo.filetype == "hatchv0"
end

function M:get_keyword_pattern()
  return [[\k\+]]
end

M.test_doc = [[
export iso8601 = fn(bar0, bar11) {
  js`new Date(e * 1000).toISOString().replace(/\.\d+Z$/, "Z")`

  let bar1 = 7
  bar2 = 20

  bar7, bar8 = [1,2]

  {bar9, bar10} = {bar9: .., bar10: ...}

  case bar5: ..
  {
    bar3 <- 
    catch (bar4)

  }

  print( should find all bar names
}
]]

function M:find_keywords(codeLines)
  local ts_util = require'cmp-qad-util'
--   local ts_type = ts_util.treesitter_type()
--   local in_object = ts_type == "object_literal" or ts_type == "hash_literal"

  local patterns = {
    ["fn_args"]        = "fn%s*[%w_.]*%s*%(([^)]+)%)",      -- Matches everything inside (...)
    ["declaration"]    = "[lvv][ea][trz]y?%s+([%w_]+)",
    ["assignment"]     = "([%w_]+)%s*=[^=]",
    ["tuple_unpack"]   = "([%w_ ,]+)%s*=%s*%[",
    ["destructuring"]  = "{([%w_ ,]+)}%s*=",
    ["switch_case"]    = "case%s+([%w_]+)%s*:",
    ["monad_bind"]     = "[%w_]+%s*[<][-]",
    ["catch_block"]    = "catch%s*%(([%w_]+)%)",
    ["lambda_slash"]   = "\\([%w_ ,]+)\\",
    ["compact_lambda"] = "%(([%w_ ,]+)%)%s*{",
    ["class_decl"]     = "class%s+([%w_]+)",
    ["symbol_decl"]    = "(:[%w_]+)",
  }

  local result = {}
  local seen = {}

  local function add(text, sub_start, line_idx, label_override)
    if not seen[text] then
      seen[text] = true
      table.insert(result, {
        qdline = line_idx,
        textEditText = text,
        cmp = { kind_text = "hatch_local " .. line_idx },
        label = label_override or string.sub(text, sub_start, 999)
      })
    end
  end

  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    for _, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      
      if #matches > 0 then
        for _, match in ipairs(matches) do

          for m in string.gmatch(match, "[^ ,]+") do
            -- Splits matched strings by commas, spaces, brackets, and braces
            for m in string.gmatch(match, "[^ ,{}%[%]]+") do
              
              if string.sub(m, 1, 1) == '$' then
                local var_name = string.sub(m, 2)
--                 if in_object then
--                   add("'" .. var_name .. "': " .. var_name .. ",", 0, i, m .. " -> kv")
--                 end
                m = var_name
              end

              if string.sub(m, 1, 3) == '...' then
                local var_only = string.sub(m, 4)
                add(var_only, 1, i)
                add(m, 1, 9999) 
              else
                if m ~= "" then
                  add(m, 1, i) -- This cleanly adds both 'bar0' and 'zoo' separately
                end
              end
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
