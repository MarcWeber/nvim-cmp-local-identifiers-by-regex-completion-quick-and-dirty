local M = {}

function M:is_available()
  return vim.bo.filetype == "python"
end

function M:get_keyword_pattern()
  return [[\k\+]]
end

M.test_doc = [[
  def foobar(folder):
  abc = "abc"
  ccc, ddd = zooor
  for aaa, bbb in zoo:
  class SimpleKeyValueStoragePickle:

  def gui(app_state: AppState):
      for w in app_state.windows:
]]

M.expected = {}

function M:find_keywords(codeLines)
  local ts = vim.treesitter
  local ts_type = require'cmp-qad-util'.treesitter_type()
  local in_dictionary = ts_type == "dictionary" or ts_type == "set"
  local in_arguments  = ts_type == "argument_list"
  local in_parameters = ts_type == "parameters"
  local in_init_body = false
  local init_args = {}

  -- Use Tree-sitter to check if cursor is in __init__ body and get parameters
  local bufnr = vim.api.nvim_get_current_buf()
  local lang = ts.language.get_lang(vim.bo.filetype)
  local parser = ts.get_parser(bufnr, lang)
  local tree = parser:parse()[1]
  local root = tree:root()


  -- Your query is perfect. It finds all __init__ functions.
  local query = ts.query.parse(vim.bo.filetype, [[
    (function_definition
      name: (identifier) @func_name
      parameters: (parameters) @params
      body: (block) @body
      (#eq? @func_name "__init__")
    )
  ]])

  -- A small helper to find the actual parameter name inside wrappers
  local function find_identifier_node(node)
    if not node then return nil end
    if node:type() == 'identifier' then return node end
    -- Recursively look for the first named child
    return find_identifier_node(node:named_child(0))
  end

  for _, match in query:iter_matches(root, bufnr) do
    params_node = match[2][1]
    for _, param_node in ipairs(params_node:named_children()) do
      local identifier = find_identifier_node(param_node)
      if identifier then
        local param_text = ts.get_node_text(identifier, bufnr)
        if param_text ~= "self" then
          table.insert(init_args, param_text)
        end
      end
    end
  end

 --  local patterns = {
 --    ["for_x_in"] = "for%s+([%w_,%s]+)%s+in",
 --    ["assignment"] = "([%w_,%s]+)[%w_,%s%[%]:]+=%s*",
 --    ["def"] = "def%s+([%w_]+)%(([%w_,:%s]+)%)",
 --    ["class"] = "class%s+([%w_]+)",
 --  }
  local patterns = {
    -- Matches: for var1, var2 in ...
    ["for_x_in"] = "for%s+([^in]+)%s+in",
    -- Matches: var = ..., var: type = ...
    ["assignment"] = "([^=:]+)[%s%w%[%]:]*=%s*",
    -- Matches: def func(arg1: list[int], arg2):
    ["def"] = "def%s+([%w_]+)%(([^%)]+)%)",
    ["class"] = "class%s+([%w_]+)",
    ["as"] = "as%s+([%w_]+)",
  }
  local result = {}
  local seen = {}
  for i = #codeLines, 1, -1 do
    local line = codeLines[i]

    local function add(s, kind_text)
      table.insert(result, {
        qdline = i,
        textEditText = s,
        cmp = { kind_text = kind_text or ("python_local_keyword " .. i) },
        label = s
      })
    end

    for patternDesc, pattern in pairs(patterns) do
      local matches = { line:match(pattern) }
      if #matches > 0 then
        for _, match in ipairs(matches) do
          for m in string.gmatch(match, "[^ ,]+") do
            m = string.gsub(m, "[:].*", "") -- Remove type hints
            if not seen[m] then
              seen[m] = true
              add(m)
              if in_dictionary then
                add("'" .. m .. "' : " .. m .. ',', "python_dict_key")
              end
              if in_arguments then
                add(m .. " = " .. m .. ',', "python_arg_assignment")
              end
              if (patternDesc == "assignment" or patternDesc == "def") and in_parameters then
                add(m .. " = " .. m .. ',', "python_arg_assignment")
              end
            end
          end
        end
      end
    end

    if not in_arguments then
      for _, arg in ipairs(init_args) do
        if not seen[arg] then
          seen[arg] = true
          add("self." .. arg .. " = " .. arg, "python_init_assignment")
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
