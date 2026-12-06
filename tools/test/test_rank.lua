dofile("tools/test/test_drakotan.lua")
local link = "|cff0070dd|Hitem:13404::::::::60:::::|h[Masque du Condamné]|h|r"
print("rang", pcall(ns.SlotRank, ns, link))
local tt = { lines = {}, AddLine = function(self, l) self.lines[#self.lines+1] = l end }
