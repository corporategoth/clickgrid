-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- Assertions with messages that say what was found.
local E = {}

local function show(value, seen, depth)
  if type(value) == "string" then return string.format("%q", value) end
  if type(value) ~= "table" then return tostring(value) end
  -- A widget is named, not printed: its parent links make it huge.
  if rawget(value, "_kind") and rawget(value, "_scripts") then
    return "<" .. value._kind .. (value._name and (" " .. value._name) or "") .. ">"
  end
  seen = seen or {}
  if seen[value] or (depth or 0) > 5 then return "{...}" end
  seen[value] = true
  local keys = {}
  for k in pairs(value) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for i, k in ipairs(keys) do
    if i > 30 then parts[#parts + 1] = "..." break end
    local name = type(k) == "number" and ("[" .. k .. "]") or tostring(k)
    parts[#parts + 1] = name .. "=" .. show(value[k], seen, (depth or 0) + 1)
  end
  seen[value] = nil
  return "{" .. table.concat(parts, ", ") .. "}"
end
E.show = show

local function same(a, b, seen)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  seen = seen or {}
  if seen[a] == b then return true end
  seen[a] = b
  for k, v in pairs(a) do
    if not same(v, b[k], seen) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

local checks = {
  to_be = { function(a, b) return a == b end, "to be" },
  to_equal = { function(a, b) return same(a, b) end, "to equal" },
  to_be_nil = { function(a) return a == nil end, "to be nil" },
  to_be_true = { function(a) return a == true end, "to be true" },
  to_be_false = { function(a) return a == false end, "to be false" },
  to_be_truthy = { function(a) return a ~= nil and a ~= false end, "to be truthy" },
  to_contain = { function(a, b)
    if type(a) == "string" then return a:find(b, 1, true) ~= nil end
    for _, item in pairs(a) do
      if same(item, b) then return true end
    end
    return false
  end, "to contain" },
  to_match = { function(a, b) return type(a) == "string" and a:match(b) ~= nil end, "to match" },
  to_have_length = { function(a, b) return #a == b end, "to have length" },
}

function E.expect(actual)
  local out = {}
  for name, check in pairs(checks) do
    for _, negated in ipairs({ false, true }) do
      out[(negated and "not_" or "") .. name] = function(_, expected)
        if check[1](actual, expected) == negated then
          local wants = (negated and "not " or "") .. check[2]
          local tail = (name == "to_be_nil" or name:match("to_be_t") or name == "to_be_false") and ""
            or " " .. show(expected)
          error("expected " .. show(actual) .. " " .. wants .. tail, 2)
        end
      end
    end
  end
  -- expect(fn):to_error("part of the message")
  function out:to_error(part)
    local ok, problem = pcall(actual)
    if ok then error("expected an error" .. (part and (" containing " .. show(part)) or ""), 2) end
    if part and not tostring(problem):find(part, 1, true) then
      error("expected an error containing " .. show(part) .. ", got " .. show(tostring(problem)), 2)
    end
  end
  return out
end

return E
