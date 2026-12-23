-- Équipement rangé par ensemble (23/12/2026, « à la banque et dans les sacs, trier les équipements en fonction du set : T0,
-- T0.5, T1… ») : une rubrique par palier juste avant l'équipement, au sac, à la banque et dans la page « Sacs et banque »
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
InCombatLockdown = function() return false end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Pièces lues dans le catalogue
local function set(sub, cls)
  for _, s in ipairs(ns.SET_CATALOG) do if s.sub == sub and (not cls or s.cls == cls) then return s.i end end
end
local T0, T05 = set("Ensemble de donjon 1", "WARRIOR"), set("Ensemble de donjon 2", "WARRIOR") or set("Ensemble de donjon 2")
local T1, CR = set("Palier 1 · Cœur du Magma", "WARRIOR"), set("Couture")
local token
for piece, tk in pairs(ns.TOKEN_ITEMS) do
  for _, s in ipairs(ns.SET_CATALOG) do if s.sub == "Palier 1 de Forever" then for _, id in ipairs(s.i) do if id == piece then token = tk end end end end
end
local ITEMS = { { T0[1], 3, 4, true }, { 13963, 3, 4, true }, { T1[1], 4, 4, true }, { T0[2], 3, 4, false }, { T05[1], 3, 4, true },
  { CR[1], 3, 4, true }, { CR[2], 3, 4, false }, { 858, 1, 0, true }, token and { token, 4, 15, true } or nil }
local CLASS = {}
for _, x in pairs(ITEMS) do CLASS[x[1]] = x[3] end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 10 or 0 end
C_Container.GetContainerItemInfo = function(b, s)
  local x = b == 0 and ITEMS[s]
  return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = 1, hyperlink = LINK(x[1]), isBound = x[4] } or nil
end
C_Container.GetContainerItemQuestInfo = function() return {} end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
local function keys() local t = {} for _, o in ipairs(ns._BagSections()) do t[#t + 1] = o[1] end return " " .. table.concat(t, " ") .. " " end
local function has(cat, id) for _, x in ipairs((ns._BagViewGroups or {})[cat] or {}) do if x.id == id then return true end end return false end

check("tous les paliers du catalogue trouvés", T0 and T05 and T1 and CR and token ~= nil, token)
local row = ns.ConfortRow("bagSets")
check("réglage sous « Sacs rangés par usage », coupé d'office", row and row.parent == "bagView" and not ns:ConfortOn("bagSets"))
ns:SetConfort("bagView", true); RunTimers()
ns.BagViewOpen(); RunTimers()
check("coupé : rien ne change", has("equip", T0[1]) and has("boe", T0[2]) and not keys():find("set-", 1, true), keys())
ns:SetConfort("bagSets", true); RunTimers()
check("T0 : liée ou non, ensemble", has("set-t0", T0[1]) and has("set-t0", T0[2]))
check("T0.5 et T1 chacun leur rubrique", has("set-t05", T05[1]) and has("set-t1", T1[1]))
check("jeton de palier avec son palier", has("set-t1f", token))
check("ensemble sans palier : « Autres ensembles », sauf pas encore lié", has("set-other", CR[1]) and has("boe", CR[2]))
check("équipement hors ensemble et consommables à leur place", has("equip", 13963) and has("cons", 858))
check("rubriques juste avant l'équipement, T0 d'abord", keys():find(" craft set-t0 set-t05 set-t1f set-t1 set-t2 set-t3 ", 1, true) and keys():find(" set-other equip boe ", 1, true), keys())
check("page « Sacs et banque » : pareil", ns.BagSectionOf(T0[1], "x", 3) == "set-t0" and ns.BagSectionOf(13963, "x", 3) == "equip")
-- Avec « Rubriques à ta façon » : déplacée, cachée, objet rangé à la main
ns:SetConfort("bagSectionsEdit", true); RunTimers()
ns._BagSectionMove("set-t1", "hearth")
check("une rubrique d'ensemble se déplace", keys():find("^ set%-t1 hearth") ~= nil, keys())
ns._BagSectionAct("hide", "set-t0")
check("cachée : ses pièces dans « Autres »", has("other", T0[1]) and not has("set-t0", T0[1]))
ns._BagSectionAct("show", "set-t0")
ns.ConfortChar().bagSections.items[T0[1]] = "cons"; ns._BagViewLayout()
check("objet rangé à la main : ton choix passe avant", has("cons", T0[1]))
ns.ConfortChar().bagSections.items[T0[1]] = nil
ns.ConfortChar().bagSections.items[858] = "set-t0"
ns:SetConfort("bagSets", false); RunTimers()
check("recoupé : tout revient, même ce qui était rangé là", has("equip", T0[1]) and has("cons", 858) and not keys():find("set-", 1, true), keys())
-- La même chose à la banque
ns._BagParts.placed("equip", T0[1])
ns:SetConfort("bagSets", true)
check("banque : même rubrique que le sac", ns._BagParts.placed("equip", T0[1]) == "set-t0" and ns._BagParts.placed("junk", T0[1]) == "junk")
print(fails == 0 and "TOUT EST OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
