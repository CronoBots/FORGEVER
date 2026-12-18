-- Sacs rangés par usage (18/12/2026) : une fenêtre pour tous les sacs, une rubrique par usage (Équipement,
-- Consommables, Quêtes, Artisanat, Autres, Inutile, places libres). Coupée au départ ; allumée, elle remplace les
-- fenêtres de sacs du jeu (la banque reste au jeu), avec les cases du jeu (ContainerFrameItemButtonTemplate).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
local combat = false
InCombatLockdown = function() return combat end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 1
-- Contenu : objet, qualité, classe d'objet du jeu ; la case 7 du sac 0 est un objet de quête
local ITEMS = {
  [0] = { { 2589, 1, 7 }, { 13963, 3, 4 }, { 858, 1, 0 }, { 4306, 0, 15 }, { 20000, 1, 15 }, nil, { 5000, 1, 15 } },
  [1] = { { 2592, 1, 7 }, nil, { 12345, 4, 2 } },
}
local CLASS = {}
for _, list in pairs(ITEMS) do for _, x in pairs(list) do CLASS[x[1]] = x[3] end end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 8 or (b == 1 and 4 or 0) end
C_Container.GetContainerItemInfo = function(b, s)
  local x = ITEMS[b] and ITEMS[b][s]
  return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = 1, hyperlink = LINK(x[1]) } or nil
end
C_Container.GetContainerItemQuestInfo = function(b, s) return { isQuestItem = (b == 0 and s == 7) } end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

check("coupé au départ", ns:ConfortOn("bagView") == false)
ns.BagViewOpen()
check("coupé : aucune fenêtre", not ns.BagViewShown())
check("réglage dans Réglages › Cadres", ns.ConfortRow("bagView") ~= nil)

ns:SetConfort("bagView", true); RunTimers()
ns.BagViewOpen(); RunTimers()
check("allumé : la fenêtre s'ouvre à la place des sacs du jeu", ns.BagViewShown())
local G = ns._BagViewGroups or {}
local function ids(cat) local t = {} for _, x in ipairs(G[cat] or {}) do t[#t + 1] = x.id end return table.concat(t, ",") end
check("Équipement : armes et armures, la meilleure qualité d'abord", ids("equip") == "12345,13963", ids("equip"))
check("Consommables", ids("cons") == "858", ids("cons"))
check("Artisanat", ids("craft") == "2589,2592", ids("craft"))
check("Quêtes : objet de quête", ids("quest") == "5000", ids("quest"))
check("Inutile : objet gris", ids("junk") == "4306", ids("junk"))
check("Autres : le reste", ids("other") == "20000", ids("other"))
check("places libres : 8 + 4 - 8 objets = 4", #(G.free or {}) == 4, #(G.free or {}))
-- Marques « à vendre » / « à garder »
ns.ConfortIsJunk = function(id) return id == 20000 end
ns.ConfortIsKept = function(id) return id == 4306 end
ns._BagViewLayout()
G = ns._BagViewGroups
check("marqué « à vendre » : dans Inutile", ids("junk") == "20000", ids("junk"))
check("gris marqué « à garder » : plus dans Inutile", ids("other") == "4306", ids("other"))
-- Cases du jeu, aussi pour les icônes des sacs
local n = 0
ns._BagIconButtons(function() n = n + 1 end)
check("icônes des sacs : posées aussi sur ces cases", n == 12, n)
-- Combat : rubriques gardées, refaites à la fin
ITEMS[0][6] = { 858, 1, 0 }
combat = true
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("combat : rubriques pas refaites", ids("cons") == "858")
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
G = ns._BagViewGroups
check("fin du combat : rubriques refaites", ids("cons") == "858,858", ids("cons"))
-- Coupé : la fenêtre se ferme
ns:SetConfort("bagView", false); RunTimers()
check("coupé : fenêtre fermée", not ns.BagViewShown())
print(fails == 0 and "OK sacs rangés par usage" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
