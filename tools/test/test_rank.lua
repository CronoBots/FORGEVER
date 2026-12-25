dofile("tools/test/test_drakotan.lua")
local link = "|cff0070dd|Hitem:13404::::::::60:::::|h[Masque du Condamné]|h|r"
print("rang", pcall(ns.SlotRank, ns, link))
local tt = { lines = {}, AddLine = function(self, l) self.lines[#self.lines+1] = l end }
local rk, total, slot = ns:SlotRank(link)
assert(type(rk) == "number" and type(total) == "number" and rk >= 1 and rk <= total, "ÉCHEC rang de l'objet porté : " .. tostring(rk) .. " / " .. tostring(total))
assert(slot == "Tête", "ÉCHEC emplacement du rang : " .. tostring(slot))
print("OK rang de l'objet")
