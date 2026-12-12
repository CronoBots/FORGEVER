-- Jets de butin accrochés à la fenêtre du donjon (lot D2, comme OneForAll où ils pendent sous le suivi de ses donjons) :
-- côté choisi, côté opposé sans la place, place libre sans fenêtre du donjon, accrochés en les glissant près d'un bord,
-- et le réglage repris de OneForAll.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- Cadres avec des points et des bords
local F = MockFrame
function F:SetPoint(p, rel, rp, x, y) local pts = rawget(self, "_pts") or {}; rawset(self, "_pts", pts); pts[#pts + 1] = { p, rel, rp, x, y } end
function F:ClearAllPoints() rawset(self, "_pts", {}) end
function F:GetPoint(i) local p = (rawget(self, "_pts") or {})[i or 1]; if p then return p[1], p[2], p[3], p[4], p[5] end end
function F:GetNumPoints() return #(rawget(self, "_pts") or {}) end
local function box(f, l, r, t, b)
  rawset(f, "GetLeft", function() return l end); rawset(f, "GetRight", function() return r end)
  rawset(f, "GetTop", function() return t end); rawset(f, "GetBottom", function() return b end)
  rawset(f, "GetCenter", function() return (l + r) / 2, (t + b) / 2 end)
  rawset(f, "GetWidth", function() return r - l end); rawset(f, "GetHeight", function() return t - b end)
  rawset(f, "GetEffectiveScale", function() return 1 end)
end
box(UIParent, 0, 1600, 900, 0)
C_LootHistory = { GetSortedInfoForDrop = function() return nil end, GetLootHistoryTime = function() return 0 end, GetSortedDropsForEncounter = function() return {} end }

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
ns:SetConfort("rollWindow", true)
local function anchor(w) local p, rel, rp = w:GetPoint(1); return p, rel, rp end

-- Libre au départ
check("au départ : libre, rien ne bouge pour qui l'avait placée", ns:Confort("rollDock") == "free")
ns:ShowRolls()
local w = WFOLieux_jets
box(w, 1000, 1318, 500, 300)
local p, rel = anchor(w)
check("sans fenêtre du donjon : sa place", w:IsShown() and rel == UIParent, p)

-- Fenêtre du donjon ouverte, accrochée dessous
local dw = CreateFrame("Frame", "WFODungeonFrame", UIParent); box(dw, 1200, 1500, 700, 500); dw:Show()
ns:SetConfort("rollDock", "bottom")
local a1, a2, a3 = anchor(w)
check("dessous : son haut au bas de la fenêtre du donjon", a1 == "TOP" and a2 == dw and a3 == "BOTTOM", tostring(a1) .. " " .. tostring(a3))
-- Plus de place en bas de l'écran : au-dessus
box(dw, 1200, 1500, 300, 100); ns._Rolls.draw()
a1, a2, a3 = anchor(w)
check("pas la place dessous : au-dessus", a1 == "BOTTOM" and a2 == dw and a3 == "TOP", a1)
box(dw, 1200, 1500, 700, 500)
ns:SetConfort("rollDock", "right")
a1, a2, a3 = anchor(w)
check("pas la place à droite : à gauche", a1 == "TOPRIGHT" and a3 == "TOPLEFT", a1)
box(dw, 300, 600, 700, 500); ns._Rolls.draw()
a1, a2, a3 = anchor(w)
check("de la place à droite : à droite", a1 == "TOPLEFT" and a3 == "TOPRIGHT", a1)
-- Fenêtre du donjon fermée : sa place libre
dw:Hide(); ns._Rolls.draw()
p, rel = anchor(w)
check("fenêtre du donjon fermée : sa place libre", rel == UIParent, p)
dw:Show(); ns._Rolls.draw()
check("rouverte : de nouveau accrochée", select(2, anchor(w)) == dw)

-- Glissée près du bord bas de la fenêtre du donjon : accrochée dessous ; glissée loin : libre là où elle est posée
local function drag()
  w._scripts.OnDragStop(w)
  for _, h in ipairs(w._hooks.OnDragStop or {}) do h(w) end
end
box(w, 320, 638, 488, 300); drag()
check("lâchée sous la fenêtre du donjon : accrochée dessous", ns:Confort("rollDock") == "bottom" and select(3, anchor(w)) == "BOTTOM")
box(w, 900, 1218, 400, 200); drag()
p, rel = anchor(w)
check("lâchée loin : libre, à cet endroit", ns:Confort("rollDock") == "free" and rel == UIParent and ns.db.confortPos.jets ~= nil)

-- Reprise de OneForAll (OneForAllDB.runTracker.dock.rolls)
local fromOfa = ns.ConfortRow("rollDock").fromOfa
check("OneForAll : accrochée à son suivi, à droite", fromOfa({ to = "tracker", side = "R" }) == "right")
check("OneForAll : accrochée à ses quêtes, dessous", fromOfa({ to = "quests", side = "B" }) == "bottom")
check("OneForAll : libre", fromOfa({ x = 10, y = 20 }) == "free")
check("OneForAll : rien de noté, rien de repris", fromOfa(nil) == nil)
check("aucun message dans la discussion", #CHAT == 0, CHAT[1])

print(fails == 0 and "TOUT VA BIEN" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
