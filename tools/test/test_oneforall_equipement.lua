-- OneForAll en entier (12/12/2026), deuxième lot : BiS et sorts d'une autre classe (pour un autre personnage), catalogue
-- de tous les ensembles (pièces que tu as, bonus portés).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function rows()
  local out = {}
  for _, d in ipairs(WFOHubFrame.list or {}) do out[#out + 1] = d end
  return out
end
local function find(pred) for _, d in ipairs(rows()) do if pred(d) then return d end end end

-- BiS d'une autre classe
local keys = ns._ClassBisKeys("MAGE")
check("mage : des spés avec une liste", #keys >= 3, #keys)
local l = ns:OtherClassBis("MAGE_FIRE")
check("mage feu : liste par emplacement", l[1] and l[1].key == "head" and l[1].items[1].id and l[1].items[1].why, l[1] and l[1].key)
local variant -- (spé que les guides ne traitent pas : set simulé)
for _, k in ipairs(ns._ClassBisKeys("HUNTER")) do if not ns.BIS_CONSENSUS[k] then variant = k end end
if variant then
  local v = ns:OtherClassBis(variant)
  check("variante : set simulé rangé par emplacement", v[1] and v[1].items[1].why:find("WoWSims", 1, true), variant)
end
ns:ShowHub("bislist"); RunTimers()
local hub = WFOHubFrame
-- (31/12/2026 : la liste d'une autre classe se lit dans l'onglet « Liste BiS » de la page Équipement)
hub.topClass = "MAGE"; ns:ShowHub("bislist")
local who = ns._PlanFrame.who
check("liste BiS : une autre classe", hub.page == "gear" and tostring(who.name:GetText()):upper():find("MAGE", 1, true) ~= nil, who.name:GetText())
local mageHead = ns:OtherClassBis(who.specs[1].pick:match(":(.+)$"))[1].items[1].id
check("liste BiS : ses objets, dans l'ordre de ses sources", find(function(d) return d.id == mageHead and tostring(d.right):find("^BiS") end) ~= nil, mageHead)
hub.topClass = nil; hub.topSpec = nil; ns:ShowHub("bislist")
check("retour à ta classe", not tostring(who.name:GetText()):upper():find("MAGE", 1, true) and find(function(d) return d.id == mageHead end) == nil)

-- Sorts d'une autre classe
local e = ns.TrainerEntries("PRIEST")
check("prêtre : sorts du maître", #e > 50, #e)
hub.trainerClass = "PRIEST"; ns:ShowHub("trainer")
check("page Sorts : une autre classe, niveau par niveau", find(function(d) return d.header and d.header:find("Niveau 4", 1, true) end) ~= nil)
check("page Sorts : chaque sort a son prix", find(function(d) return d.spellID and d.right end) ~= nil)
-- Sort d'une seule faction : pas celui de l'autre camp
local other
for _, x in ipairs(e) do if x.fac == "A" then other = x.id end end
if other then check("sort de l'autre camp : caché", find(function(d) return d.spellID == other end) == nil) end
hub.trainerClass = nil; ns:ShowHub("trainer")
check("retour à tes sorts", not (hub.pageSub:GetText() or ""):find("Prêtre", 1, true))

-- Ensembles
check("catalogue : plus de 200 ensembles", #ns.SET_CATALOG > 200, #ns.SET_CATALOG)
local mine = ns:SetCatalog("HUNTER")
local all = ns:SetCatalog(nil, nil, true)
check("ta classe : moins que toutes", #mine > 10 and #mine < #all, #mine .. " / " .. #all)
local alliance
for _, s in ipairs(all) do if s.side == "A" then alliance = s end end
check("ensemble de l'autre camp : caché", alliance == nil)
local soon = 0
for _, s in ipairs(ns:SetCatalog(nil, nil, false)) do if s.st == 0 then soon = soon + 1 end end
check("pas encore dans Forever : caché par défaut", soon == 0)
-- Pièces : une portée, une dans les sacs
local s
for _, x in ipairs(mine) do if #x.i >= 3 and x.bt and x.bt[1] == 2 then s = x; break end end
check("un ensemble de chasseur à bonus", s ~= nil)
local p1, p2, p3 = s.i[1], s.i[2], s.i[3]
local realEq = ns.Equipped
ns.Equipped = function() return { links = { [1] = "item:" .. p1, [3] = "item:" .. p2 } } end
local realOwned = ns.OwnedEverywhere
ns.OwnedEverywhere = function(_, id) if id == p3 then return 1, 0 end return 0, 0 end
ns.gen = ns.gen + 1
local pieces, have, on, lit = ns:SetPieces(s)
check("pièces : 3 que tu as, 2 portées", have == 3 and on == 2, have .. "/" .. on)
check("pièces : où elles sont", pieces[1].st == "worn" and pieces[3].st == "bags" and pieces[4] and pieces[4].st == nil)
check("bonus : le premier palier est porté", lit == 1, lit)
ns:ShowHub("sets"); RunTimers()
check("page Ensembles : ouverte, ta classe", hub.page == "sets" and ns._SetsView.class == "HUNTER")
local row = find(function(d) return d.key == "set:" .. s.id end)
check("page Ensembles : l'ensemble et ses pièces (3 / N)", row and row.right == "3 / " .. #s.i, row and row.right)
check("page Ensembles : bonus portés", row and row.right2 and row.right2:find("1", 1, true), row and row.right2)
row.onClick()
check("clic : ses pièces dessous", find(function(d) return d.id == p3 and d.indent end) ~= nil)
ns._SetsView.started = true; ns:ShowHub("sets")
check("« Commencés » : seulement ceux dont tu as une pièce", #rows() > 0 and find(function(d) return d.key and d.key ~= "set:" .. s.id and d.right and d.right:match("^0 /") end) == nil)
ns._SetsView.started = nil; ns._SetsView.class = false; ns:ShowHub("sets")
check("toutes les classes : plus d'ensembles", #rows() > 0)
ns.Equipped, ns.OwnedEverywhere = realEq, realOwned
-- Nom : celui du jeu, sinon le nôtre
local named = ns.SetCatalogName({ id = 90001, name = "Armes de Grand seigneur de guerre", i = {} })
check("nom d'un groupe sans numéro du jeu", named == "Armes de Grand seigneur de guerre")

-- Tous les enchantements d'un emplacement
local chestLink
for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); if d and d.loc == "INVTYPE_CHEST" then chestLink = "item:" .. id .. ":0:0:0:0:0:0:0"; break end end
local el = ns:SlotEnchants(5, chestLink)
check("enchantements du torse : plusieurs", #el >= 5, #el)
local sorted = true
for i = 2, #el do if el[i].ok == el[i - 1].ok and el[i].score > el[i - 1].score + 1e-9 then sorted = false end end
check("du plus utile au moins utile", sorted)
check("pas d'enchantement d'arme sur le torse", (function() for _, x in ipairs(el) do if x.e.type == 13 then return false end end return true end)())
local realLink = ns.EquippedLink
ns.EquippedLink = function(_, slot) return slot == 5 and chestLink or nil end
ns:ShowEnchantList(5)
check("fenêtre des enchantements ouverte", FORGEVEREnchants and FORGEVEREnchants:IsShown())
ns:ShowEnchantList(5)
check("même emplacement : refermée", not FORGEVEREnchants:IsShown())
ns.EquippedLink = realLink

-- Tous les objets : emplacement, niveau, source
local L = ns._LookFilters
hub.query = ""
L.slot = "chest"; ns:ShowHub("lookup")
local nChest = #rows()
check("tous les objets : un emplacement sans recherche", nChest > 0, nChest)
local onlyChest = true
for _, d in ipairs(rows()) do local x = d.id and ns.DBItem(d.id); if x and x.loc ~= "INVTYPE_CHEST" and x.loc ~= "INVTYPE_ROBE" then onlyChest = false end end
check("seulement des torses", onlyChest)
L.src = "craft"; ns:ShowHub("lookup")
local onlyCraft = true
for _, d in ipairs(rows()) do local x = d.id and ns.DBItem(d.id); if x and not tostring(x.src or ""):find("^c") then onlyCraft = false end end
check("source : seulement les fabrications", onlyCraft and #rows() <= nChest)
L.slot, L.src = false, false; ns:ShowHub("lookup")
check("sans emplacement ni recherche : les emplacements à choisir", #rows() > 5 and rows()[2].key:find("^slot:") ~= nil, #rows())
-- Niveau à venir : un personnage niveau 30 voit plus loin
PLAYER.level = 30; ns:InvalidateCaches("level")
L.slot = "chest"; ns:ShowHub("lookup")
local now30 = #rows()
L.lvl = 40; ns:ShowHub("lookup")
check("jusqu'au niveau 40 : plus d'objets qu'au niveau 30", #rows() > now30, now30 .. " → " .. #rows())
L.slot, L.lvl = false, false
PLAYER.level = 60; ns:InvalidateCaches("level")
hub.query = nil

-- Ensemble à ton nom
ns.gen = ns.gen + 1
ns.Equipped = function() return { links = { [1] = "item:" .. p1, [3] = "item:" .. p2 } } end
check("ensemble à ton nom : enregistré", ns:SaveGearSet("n:Résistance au feu"))
local found
for _, x in ipairs(ns:GearSets()) do if x.key == "n:Résistance au feu" then found = x end end
check("listé après les spés, avec son nom", found and found.free and found.name == "Résistance au feu")
check("son nom partout", ns.SpecShortName("n:Résistance au feu") == "Résistance au feu")
check("pas de spé choisie en le mettant", (function()
  local before = ns:GetProfileKey(); ns:SetConfort("setSpec", true)
  pcall(ns.WearGearSet, ns, "n:Résistance au feu")
  ns:SetConfort("setSpec", false)
  return ns:GetProfileKey() == before end)())
check("jamais une « autre spé » pour les flèches", ns:OtherSetGain("item:" .. p3) == nil or select(1, ns:OtherSetGain("item:" .. p3)) ~= "n:Résistance au feu")
ns.Equipped = realEq

-- Poids gardés sous un nom
check("poids gardés", ns:KeepWeights("Mes poids", { AGI = 2, AP = 1 }))
check("rien à garder sans poids", not ns:KeepWeights("Vide", {}) and not ns:KeepWeights("", { AP = 1 }))
check("poids repris pour ta spé", ns:UseWeightProfile("Mes poids") and ns:GetWeights().AGI == 2)
ns:ResetWeights(ns:GetProfileKey())
check("poids par défaut rétablis", ns:GetWeights().AGI ~= 2)

print(fails == 0 and "ONEFORALL EQUIPEMENT OK" or ("LUA ERROR " .. fails .. " échec(s)"))
