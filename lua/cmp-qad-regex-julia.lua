local M = {}

function M:is_available()
  return vim.bo.filetype == "julia"
end

function M:get_keyword_pattern()
  return [[\k\+]]
end

function M:find_keywords(codeLines)
  local patterns = {
    ["func_def"]      = "function%s+([%w_!]+)%s*%(([^)]*)%)",
    ["func_short"]    = "([%w_!]+)%s*%(([^)]*)%)%s*=",
    ["macro_def"]     = "macro%s+([%w_!]+)%s*%(([^)]*)%)",
    ["struct_def"]    = "struct%s+([%w_!]+)",
    ["mut_struct"]    = "mutable%s+struct%s+([%w_!]+)",
    ["abstract_type"] = "abstract%s+type%s+([%w_!]+)",
    ["module_def"]    = "module%s+([%w_!]+)",
    ["assignment"]    = "([%w_!,%s()]+)%s*=[^=>]",
    ["for_loop_in"]   = "for%s+([%w_!,%s]+)%s+in",
    ["for_loop_eq"]   = "for%s+([%w_!,%s]+)%s*=",
    ["let_block"]     = "let%s+([^;\n]+)",
    ["local_scope"]   = "local%s+([^;\n]+)",
    ["global_scope"]  = "global%s+([^;\n]+)",
    ["const_scope"]   = "const%s+([^;\n]+)",
  }

  local result = {}
  local seen = {}
  
  local ignored = {
    ["in"]=true, ["end"]=true, ["local"]=true, ["global"]=true, ["const"]=true,
    ["let"]=true, ["for"]=true, ["function"]=true, ["struct"]=true, ["macro"]=true,
    ["mutable"]=true, ["abstract"]=true, ["type"]=true, ["module"]=true,
    ["where"]=true, ["if"]=true, ["else"]=true, ["elseif"]=true, ["while"]=true,
    ["try"]=true, ["catch"]=true, ["finally"]=true, ["using"]=true, ["import"]=true,
    ["return"]=true, ["break"]=true, ["continue"]=true, ["true"]=true, ["false"]=true
  }

  local function add(i, sub, line)
    if not seen[i] then
      seen[i] = true
      table.insert(result, {
        qdline = line,
        textEditText = i,
        cmp = { kind_text = "julia_local " .. line },
        label = string.sub(i, sub, 999)
      })
    end
  end

  for i = #codeLines, 1, -1 do
    local line = codeLines[i]
    for _, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      for _, match in ipairs(matches) do
        if type(match) == "string" then
          local clean = string.gsub(match, "::[%w_!%.{}]+", "")
          clean = string.gsub(clean, "=[^,)]+", "")
          clean = string.gsub(clean, "%.%.%.", "")

          for m in string.gmatch(clean, "[%w_!]+") do
            if not ignored[m] and not string.match(m, "^%d") then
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
  local line = params.context.cursor.line
  local lines = vim.api.nvim_buf_get_lines(0, 0, line + 1, 0)
  local found = M:find_keywords(lines)
  callback(found)
end

return M
