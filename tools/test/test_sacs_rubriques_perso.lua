-- Rubriques du sac à ta façon (20/12/2026 : « il faut pouvoir déplacer et configurer comme on veut les groupes
-- d'objets ») : ordre changé en glissant un titre, rubrique cachée (ses objets vont dans « Autres »), objet lâché sur un
-- titre rangé là pour de bon, rubriques à toi ; retenu pour chaque personnage
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
InCombatLockdown = function() return false end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0
local ITEMS = { { 2589, 1, 7 }, { 13963, 3, 4 }, { 858, 1, 0 }, { 20000, 1, 15 }, nil }
local CLASS = {}
for _, x in pairs(ITEMS) do CLASS[x[1]] = x[3] end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 5 or 0 end
C_Container.GetContainerItemInfo = function(b, s)
  local x = b == 0 and ITEMS[s]
  return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = 1, hyperlink = LINK(x[1]), isBound = true } or nil
end
C_Container.GetContainerItemQuestInfo = function() return {} end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function keys() local t = {} for _, o in ipairs(ns._BagSections()) do t[#t + 1] = o[1] end return table.concat(t, " ") end
local function ids(cat) local t = {} for _, x in ipairs(ns._BagViewGroups[cat] or {}) do t[#t + 1] = x.id end return table.concat(t, ",") end

ns:SetConfort("bagView", true); RunTimers()
check("réglage sous « Sacs rangés par usage », coupé d'office", ns.ConfortRow("bagSectionsEdit").parent == "bagView" and not ns:ConfortOn("bagSectionsEdit"))
ns:SetConfort("bagSectionsEdit", true)
ns.BagViewOpen(); RunTimers()
check("ordre d'origine", keys() == "hearth cons prof quest marks other junk sellah trash craft equip boe free ammo", keys())
-- Glisser « Artisanat » sur « PdF » : remonté en tête
ns._BagSectionMove("craft", "hearth")
check("glissé vers le haut : posé avant", keys():find("^craft hearth cons") ~= nil, keys())
ns._BagSectionMove("craft", "cons")
check("glissé vers le bas : posé après", keys():find("^hearth cons craft prof") ~= nil, keys())
check("ordre retenu pour ce personnage", ns.ConfortChar().bagSections.order[3] == "craft")
-- Cacher « Consommables » : ses objets vont dans « Autres »
ns._BagSectionAct("hide", "cons"); ns._BagViewLayout()
check("rubrique cachée : ses objets dans « Autres »", ids("cons") == "" and ids("other"):find("858", 1, true) ~= nil, ids("other"))
ns._BagSectionAct("hide", "other")
check("« Autres » ne se cache pas", not ns.ConfortChar().bagSections.hidden.other)
ns._BagSectionAct("show", "cons"); ns._BagViewLayout()
check("remontrée : ses objets reviennent", ids("cons") == "858", ids("cons"))
-- Ta rubrique, puis un objet lâché sur son titre
ns._BagSectionAct("new", "hearth", "  Raid  ")
local key
for k, n in pairs(ns.ConfortChar().bagSections.custom) do if n == "Raid" then key = k end end
check("nouvelle rubrique « Raid », juste après celle cliquée", key ~= nil and keys():find("^hearth " .. key) ~= nil, keys())
ns._BagViewLayout()
local function title(k) for _, f in ipairs(ns._BagSectionHits) do if f:IsShown() and f.key == k then return f end end end
check("rubrique tout juste créée : montrée", title(key) ~= nil)
local cursor = { "item", 858 }
local cleared = false
GetCursorInfo = function() return cursor[1], cursor[2] end
ClearCursor = function() cleared = true; cursor = {} end
check("objet lâché sur le titre : pris", ns._BagSectionDrop(key) == true and cleared)
check("rangé dans « Raid » pour de bon", ids(key) == "858" and ids("cons") == "" and ns.ConfortChar().bagSections.items[858] == key, ids(key))
check("rien dans la main : rien ne change", ns._BagSectionDrop("cons") == false)
cursor = { "item", 858 }; ns._BagSectionDrop("cons")
check("relâché sur sa rubrique d'origine : plus de rangement à la main", ns.ConfortChar().bagSections.items[858] == nil and ids("cons") == "858")
-- (22/12/2026) Rubrique vide : cachée à la réouverture du sac, montrée quand on tient un objet
local win = ns._BagWindow
win:Hide(); for _, f in ipairs(win._hooks.OnHide or {}) do f(win) end -- (le simulateur ne joue pas OnHide)
win:Show(); RunTimers(); ns._BagViewLayout()
check("ta rubrique vide n'est plus montrée", title(key) == nil)
cursor = { "item", 858 }; FireEvent("CURSOR_CHANGED"); RunTimers()
check("un objet dans la main : elle se montre pour l'y lâcher", title(key) ~= nil)
cursor = {}; FireEvent("CURSOR_CHANGED"); RunTimers()
check("rien dans la main : cachée de nouveau", title(key) == nil)
-- Objet lâché sur un objet d'une autre rubrique : retenu
local function drag(a, b) cursor = { "item", ITEMS[a][1] }; ns._BagSectionPicked(0, a); cursor = {}; ns._BagSectionPicked(0, b) end
drag(3, 1)
check("lâché sur un objet d'« Artisanat » : rangé là pour de bon", ns.ConfortChar().bagSections.items[858] == "craft" and ids("craft"):find("858", 1, true) ~= nil, ids("craft"))
local saved = ITEMS[3]; ITEMS[3] = nil; ns._BagViewLayout(); ITEMS[3] = saved; ns._BagViewLayout()
check("sorti du sac puis revenu : même rubrique", ids("craft"):find("858", 1, true) ~= nil, ids("craft"))
drag(3, 5)
check("lâché sur une place libre : rien ne change", ns.ConfortChar().bagSections.items[858] == "craft")
cursor = {}; ns._BagSectionPicked(0, 4)
check("clic sans objet tenu : rien ne change", ns.ConfortChar().bagSections.items[20000] == nil and ns.ConfortChar().bagSections.items[858] == "craft")
cursor = { "item", 858 }; ns._BagSectionDrop("cons")
check("remis chez lui", ns.ConfortChar().bagSections.items[858] == nil)
cursor = { "item", 20000 }; ns._BagSectionDrop(key)
-- « Mettre » sur le titre d'une rubrique à toi qui contient de l'équipement (21/12/2026)
do
  local real, worn = ns.SectionGear, nil
  local what = "wear"
  ns.SectionGear = function(_, k) return k == key and what or nil end
  local realW = ns.WearSection
  ns.WearSection = function(_, k, name) worn = k .. "|" .. name end
  ns._BagViewLayout()
  local hb
  local function find() hb = nil; for _, f in ipairs(ns._BagSectionHits) do if f:IsShown() and f.key == key then hb = f end end end
  find()
  check("titre : « Mettre »", hb and hb.wear == "wear")
  cursor = {}
  hb:GetScript("OnClick")(hb, "LeftButton")
  check("clic sur le titre : la rubrique est mise", worn == key .. "|Raid", worn)
  what = nil; ns._BagViewLayout(); find(); worn = nil
  hb:GetScript("OnClick")(hb, "LeftButton")
  check("sans équipement : le clic ne fait rien", not hb.wear and worn == nil)
  ns.SectionGear, ns.WearSection = real, realW
end
ns._BagSectionAct("ren", key, "Raid MC")
check("renommée", ns.ConfortChar().bagSections.custom[key] == "Raid MC")
ns._BagSectionAct("del", key); ns._BagViewLayout()
check("supprimée : ses objets reprennent leur place", ns.ConfortChar().bagSections.items[20000] == nil and ids("other") == "20000" and not keys():find(key, 1, true), ids("other"))
ns._BagSectionAct("reset")
check("ordre d'origine remis", keys() == "hearth cons prof quest marks other junk sellah trash craft equip boe free ammo", keys())
-- Option coupée : sacs comme à l'origine, rien de tes réglages appliqué
ns._BagSectionAct("hide", "cons"); ns:SetConfort("bagSectionsEdit", false); ns._BagViewLayout()
check("coupée : rubriques d'origine", ids("cons") == "858", ids("cons"))
if fails > 0 then error(fails .. " échec(s)") end
print("RUBRIQUES À TA FAÇON OK")
