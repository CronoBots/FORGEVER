-- Lot D (revue OneForAll) : clés des donjons sur les cartes et dans la fiche, clic droit vers l'entrée,
-- recherche par zone, livre de la carte du monde vers la page Livres
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

C_Map.GetMapInfo = function(m) return { name = m == 1420 and "Clairières de Tirisfal" or ("Carte" .. m) } end
local OWN, DONE = {}, {}
GetItemCount = function(id) return OWN[id] or 0 end
C_Item = C_Item or {}; C_Item.GetItemCount = function(id) return OWN[id] or 0 end
C_Item.GetItemNameByID = function(id) return id == 7146 and "Clé écarlate" or ("Objet" .. id) end
C_QuestLog = C_QuestLog or {}; C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
UnitFactionGroup = function() return "Horde", "Horde" end

-- Données
local k = ns:DungeonKeys(9007963)
check("Armurerie écarlate : la clé écarlate, obligatoire, pas encore", #k == 1 and k[1].item == 7146 and k[1].need and not k[1].have)
OWN[7146] = 1
check("… dans tes sacs : tu l'as", ns:DungeonKeys(9007964)[1].have == true)
local s = ns:DungeonKeys(2057)[1]
check("Scholomance : les quêtes de la Horde, la première à faire", s.qn == 9 and s.qd == 0 and s.nextQ == 5093, s.qn)
DONE[5093] = true
s = ns:DungeonKeys(2057)[1]
check("… une faite : la suivante", s.qd == 1 and s.nextQ == 5096)
check("Profondeurs : deux clés pratiques", #ns:DungeonKeys(1584) == 2 and not ns:DungeonKeys(1584)[1].need)
check("pas de clé ailleurs", #ns:DungeonKeys(209) == 0)
local m, x, y = ns.InstanceEntrance(9007963)
check("entrée du Monastère : Tirisfal", m == 1420 and x == 82.6 and y == 33.8)

-- Page : icône sur la carte du donjon, infobulle, clic droit
local LINES = {}
GameTooltip.AddLine = function(self, t) LINES[#LINES + 1] = clean(t) end
GameTooltip.AddDoubleLine = function(self, a, b) LINES[#LINES + 1] = clean(a) .. " | " .. clean(b) end
local went
local realGo = ns.GoTo
ns.GoTo = function(map, gx, gy, label, open) went = { map, gx, gy, label, open } end
ns:ShowHub("home")
WFOHubFrame.instFilter = "all"; WFOHubFrame.instOff = 0; WFOHubFrame.query = nil
local v
local function cardOf(zid)
  ns:ShowHub("instances"); v = WFOHubFrame.instView
  for _ = 1, 30 do
    for _, c in ipairs(v.cards) do if c._shown and c.zid == zid then return c end end
    WFOHubFrame.instOff = (WFOHubFrame.instOff or 0) + 1; ns:ShowHub("instances")
  end
end
local c = cardOf(9007963)
check("carte de l'Armurerie : icône de clé", c and c.key._shown)
LINES = {}
c._scripts.OnEnter(c)
local tip = table.concat(LINES, "\n")
check("infobulle : la clé, si tu l'as, comment l'avoir", tip:find("Clé obligatoire : Clé écarlate | tu l'as", 1, true) and tip:find("Arcaniste Doan", 1, true), tip)
check("infobulle : zone de l'entrée, clic droit", tip:find("Entrée : Clairières de Tirisfal", 1, true) and tip:find("Clic droit : l'entrée sur la carte, masquer ce donjon", 1, true))
local menu
local realMenu = ns._OpenChoiceMenu
ns._OpenChoiceMenu = function(_, list, pick) menu = list; pick("map") end
c._scripts.OnClick(c, "RightButton")
ns._OpenChoiceMenu = realMenu
check("clic droit : un menu (carte, masquer)", menu and menu[1][1] == "map" and menu[2][1] == "hide")
check("clic droit : repère à l'entrée et carte ouverte", went and went[1] == 1420 and went[2] == 82.6 and went[5] == true)
check("clic droit : la fiche ne s'ouvre pas", not WFOHubFrame.instSel)
WFOHubFrame.instOff = 0
local none = cardOf(209)
check("donjon sans clé : pas d'icône", none and not none.key._shown)

-- Recherche par la zone de l'entrée
WFOHubFrame.instOff = 0; WFOHubFrame.query = "tirisfal"; ns:ShowHub("instances")
local found, other = 0, 0
for _, cc in ipairs(v.cards) do if cc._shown then if tostring(cc.zid):sub(1, 6) == "900796" then found = found + 1 else other = other + 1 end end end
check("« tirisfal » : les ailes du Monastère, rien d'autre", found == 4 and other == 0, found .. "/" .. other)
WFOHubFrame.query = nil

-- Fiche : bouton « Clé obligatoire », son infobulle
WFOHubFrame.instSel = 2057; WFOHubFrame.instTab = "boss"; ns:ShowHub("instances")
local kb
for _, b in ipairs(WFOHubFrame.toolButtons) do if b._shown and clean(b.text._text) == "Clé obligatoire" then kb = b end end
check("fiche de Scholomance : bouton « Clé obligatoire »", kb and type(kb.tip) == "function")
if kb then
  LINES = {}; kb._scripts.OnEnter(kb)
  tip = table.concat(LINES, "\n")
  check("… son infobulle : quêtes de la clé et la prochaine", tip:find("Quêtes de la clé : 1/9", 1, true) and tip:find("prochaine", 1, true), tip)
end
WFOHubFrame.instSel = false

-- Livre de bibliothèque sur la carte du monde : clic vers la page Livres
local opened
local realShow = ns.ShowHub
ns.ShowHub = function(self, page) opened = page; return realShow(self, page) end
ns._LieuxPinClick({ entry = { kind = "livre", d = {} } })
check("clic sur un livre : page Livres", opened == "books")
ns.ShowHub, ns.GoTo = realShow, realGo

if fails > 0 then print(fails .. " ÉCHEC(S)") else print("CLÉS ET ENTRÉES OK") end
