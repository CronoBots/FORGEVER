dofile("tools/test/test_drakotan.lua")
local function tip(link)
  local t = { out = {} }
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  t.GetItem = function() return "x", link end
  ns._OnTooltipItem(t)
  return t.out
end
local function show(link)
  for _, l in ipairs(tip(link)) do print((l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""))) end
  print("----")
end
local e = ns:Equipped()
show(e.links[3])
show("|cff0070dd|Hitem:13404::::::::60:::::|h[Masque du Condamné]|h|r")
show("|cff0070dd|Hitem:14538::::::::60:::::|h[x]|h|r")
-- Cohérence : le rang suit le score affiché
local okA, rA = pcall(ns.SlotRank, ns, e.links[3])
print("rang porté", rA)
assert(okA and type(rA) == "number", "ÉCHEC rang de l'objet porté")
local txt = table.concat(tip(e.links[3]), "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
assert(txt:find("FORGEVER", 1, true) and txt:find(rA .. "e / ", 1, true) and txt:find("porté", 1, true), "ÉCHEC bloc de l'infobulle : rang ou « porté » absent")
print("OK bloc de l'infobulle")
