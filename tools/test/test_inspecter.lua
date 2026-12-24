-- Inspection d'un joueur (23/12/2026) : à quel point son équipement est proche du meilleur pour sa spé, pièce par pièce ;
-- la spé vient de ses talents, sinon de son équipement ; coupé d'office ; rien sans la fenêtre d'inspection du jeu.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local OTHER = nil -- ce que porte le joueur inspecté
local oLink, oClass, oName, oLevel = GetInventoryItemLink, UnitClass, UnitName, UnitLevel
GetInventoryItemLink = function(u, s) if u == "target" then return OTHER and OTHER.links[s] end return oLink(u, s) end
GetInventoryItemID = function(u, s) if u == "target" and OTHER then local l = OTHER.links[s] or (OTHER.late and OTHER.late[s]); return l and tonumber(l:match("(%d+)")) end end
UnitClass = function(u) if u == "target" and OTHER then return "Guerrier", OTHER.class end return oClass(u) end
UnitName = function(u) if u == "target" and OTHER then return OTHER.name end return oName(u) end
UnitLevel = function(u) if u == "target" and OTHER then return OTHER.level or 60 end return oLevel(u) end
UnitExists = function(u) return u == "player" or (u == "target" and OTHER ~= nil) end
UnitIsPlayer = function(u) return u == "player" or (u == "target" and OTHER ~= nil and not OTHER.npc) end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

check("coupée d'office", not ns:ConfortOn("inspectGear"))
-- Le meilleur de chaque emplacement pour un guerrier Protection, puis le 2e
local KEY = "WARRIOR_PROT"
local SLOT = { head = 1, neck = 2, shoulder = 3, back = 15, chest = 5, wrist = 9, hands = 10, waist = 6, legs = 7, feet = 8, ranged = 18, mh = 16, oh = 17 }
local best, nextBest = {}, {}
for _, g in ipairs(ns:SlotTop(3, KEY)) do
  if SLOT[g.key] then best[SLOT[g.key]] = "wfo:" .. g.items[1].id; nextBest[SLOT[g.key]] = g.items[#g.items] end
  if g.key == "finger" then best[11], best[12] = "wfo:" .. g.items[1].id, "wfo:" .. g.items[2].id end
  if g.key == "trinket" then best[13], best[14] = "wfo:" .. g.items[1].id, "wfo:" .. g.items[2].id end
end
check("un meilleur objet pour chaque emplacement", best[1] and best[5] and best[11] and best[12] and best[16] ~= nil)
local r = ns.InspectReport(best, KEY)
check("tout au meilleur : 100 %", r.pct == 100, r.pct)
local bad
for _, row in ipairs(r.rows) do if row.pct ~= 100 then bad = row.slot .. "=" .. tostring(row.pct) end end
check("chaque pièce à 100 %, les deux anneaux et les deux bijoux compris", bad == nil, bad)
-- Une pièce moins bonne : sa ligne baisse, le total aussi, et le meilleur de l'emplacement est donné
local worn = {}
for s, l in pairs(best) do worn[s] = l end
worn[1] = "wfo:" .. nextBest[1].id
local r2 = ns.InspectReport(worn, KEY)
local head
for _, row in ipairs(r2.rows) do if row.slot == 1 then head = row end end
check("un casque moins bon : sous 100 %, avec le meilleur de l'emplacement", head.pct < 100 and head.best == tonumber(best[1]:match("%d+")), head.pct)
check("… et le total baisse", r2.pct < 100 and r2.pct > 50, r2.pct)
-- Un emplacement vide compte pour zéro
worn[5] = nil
local r3 = ns.InspectReport(worn, KEY)
local chest
for _, row in ipairs(r3.rows) do if row.slot == 5 then chest = row end end
check("torse vide : une ligne « vide » à 0, le total baisse encore", chest and chest.link == nil and chest.pct == 0 and r3.pct < r2.pct, r3.pct)
-- Sans talents lisibles : la spé que l'équipement sert le mieux
check("spé devinée d'après l'équipement", ns.InspectGuessKey(best, "WARRIOR") == KEY, ns.InspectGuessKey(best, "WARRIOR"))

-- Le résumé d'un joueur
OTHER = { class = "WARRIOR", name = "Brakk", links = best }
local s = ns.InspectSummary("target")
check("résumé : nom, classe, spé devinée, total", s and s.name == "Brakk" and s.class == "WARRIOR" and s.key == KEY and s.guessed == true and s.pct == 100)
OTHER.npc = true; check("un monstre : rien", ns.InspectSummary("target") == nil); OTHER.npc = nil
-- Talents donnés par le jeu : l'arbre où il a le plus de points décide (ici Armes), même si l'équipement dit autre chose
local NODES = {}
for i = 1, 30 do NODES[i] = { ID = i, posX = (i <= 10 and 0 or i <= 20 and 6000 or 12000) + (i % 4) * 600, activeRank = i <= 10 and 3 or i <= 20 and 2 or 0 } end
C_Traits = C_Traits or {}
C_Traits.HasValidInspectData = function() return true end
C_Traits.GetConfigInfo = function(c) if c == -1 then return { treeIDs = { 77 } } end end
C_Traits.GetTreeNodes = function(t) local o = {}; if t == 77 then for i = 1, 30 do o[i] = i end end; return o end
C_Traits.GetNodeInfo = function(c, id) if c == -1 then return NODES[id] end end
local tab, pts = ns.InspectTalentTab("target")
check("talents lus : arbre 1, répartition 30/20/0", tab == 1 and pts == "30/20/0", tostring(tab) .. " " .. tostring(pts))
s = ns.InspectSummary("target")
check("la spé vient des talents, avec la répartition", s and s.key == "WARRIOR_ARMS" and s.split == "30/20/0" and not s.guessed, s and s.key)
-- (24/12/2026) une position avec un zéro de trop (données de Forever) ne crée plus un faux arbre
do
  local keepX = NODES[30].posX
  for i = 21, 30 do NODES[i].activeRank = 1 end
  NODES[30].posX = keepX * 10
  local t2, p2 = ns.InspectTalentTab("target")
  check("position aberrante ramenée : toujours 30/20/10", t2 == 1 and p2 == "30/20/10", tostring(p2))
  NODES[30].posX = keepX
  for i = 21, 30 do NODES[i].activeRank = 0 end
end
C_Traits.HasValidInspectData = function() return false end
check("talents pas donnés : retour à l'équipement", ns.InspectSummary("target").guessed == true)

-- La fenêtre : seulement avec la fenêtre d'inspection du jeu ouverte, et l'option allumée
InspectFrame = CreateFrame("Frame", "InspectFrame"); InspectFrame.unit = "target"; InspectFrame:Show()
FireEvent("INSPECT_READY", "guid"); RunTimers()
check("option coupée : aucune fenêtre", _G.FORGEVERInspect == nil or not _G.FORGEVERInspect:IsShown())
ns:SetConfort("inspectGear", true); FireEvent("INSPECT_READY", "guid"); RunTimers()
local p = _G.FORGEVERInspect
check("option allumée : la fenêtre s'ouvre", p and p:IsShown())
check("… avec le nom, la spé et le total", p and tostring(p.title:GetText()):find("Brakk", 1, true) and tostring(p.sub:GetText()):find("d'après son équipement", 1, true) and tostring(p.total:GetText()):find("100 %", 1, true), p and p.total:GetText())
check("… une ligne par pièce, « le meilleur » à droite", p and p.rows[1]:IsShown() and tostring(p.rows[1].right:GetText()):find("le meilleur", 1, true), p and p.rows[1].right:GetText())
-- Une pièce pas encore chargée : relue plus tard
OTHER = { class = "WARRIOR", name = "Brakk", links = {}, late = best }
for sl, l in pairs(best) do if sl ~= 1 then OTHER.links[sl] = l end end
local _, pending = ns.InspectSummary("target")
check("une pièce pas encore lisible : à relire", pending == true)
FireEvent("INSPECT_READY", "guid"); OTHER.links[1] = best[1]; RunTimers()
check("… relue : le casque est là", tostring(p.rows[1].left:GetText()):find(best[1], 1, true) ~= nil, p.rows[1].left:GetText())
InspectFrame:Hide(); FireEvent("PLAYER_TARGET_CHANGED"); RunTimers()
check("fenêtre du jeu fermée : la nôtre aussi", not p:IsShown())
-- Le jeu donne parfois son signal avant d'ouvrir sa fenêtre : la nôtre arrive quand même
FireEvent("INSPECT_READY", "guid"); check("signal reçu, fenêtre du jeu encore fermée : rien", not p:IsShown())
InspectFrame:Show(); RunTimers()
check("… la fenêtre du jeu s'ouvre juste après : la nôtre aussi", p:IsShown())
InspectFrame:Hide(); FireEvent("PLAYER_TARGET_CHANGED"); RunTimers()
ns:SetConfort("inspectGear", false); InspectFrame:Show(); FireEvent("INSPECT_READY", "guid"); RunTimers()
check("option recoupée : plus rien", not p:IsShown())
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
