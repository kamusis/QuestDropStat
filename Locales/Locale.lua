local addonName, ns = ...

local L = {}
ns.L = setmetatable(L, {
  __index = function(tbl, key)
    return key
  end,
})
