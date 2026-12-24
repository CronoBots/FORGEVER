-- Analyse du 24/12/2026, rares et familiers : nom ciblé dans la langue du jeu, rare compté « tué » seulement quand
-- c'est toi, heure de mort d'un nouveau corps, rares neutres retrouvés, et accord des trois tables de techniques.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOW = 1766400000
GetServerTime = function() return NOW end
UNITS = { player = { level = 60 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
UnitPlayerControlled = function() return false end
UnitClassification = function(u) return UNITS[u] and UNITS[u].class or "normal" end
UnitIsTapDenied = function(u) return UNITS[u] and UNITS[u].tapped or false end
IsInInstance = function() return false end
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
local LOCALE = "frFR"
GetLocale = function() return LOCALE end
WFO_DB = { lang = "fr" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
ns.Notice = function() end
ns:SetConfort("rareAlert", true); RunTimers()
local function guid(id, n) return "Creature-0-4440-1-30-" .. id .. "-00001234" .. (n or "56") end

-- 1) Le nom à cibler : celui du jeu
local soul = ns.RareOf(1531)
check("Ame égarée (1531) connue, avec ses deux noms", soul and soul.en == "Lost Soul" and soul.fr ~= nil and soul.fr ~= soul.en, soul and soul.fr)
check("jeu en français : nom français", ns.RareTargetName(soul) == soul.fr)
LOCALE = "enUS"
check("jeu en anglais, addon en français : le nom anglais est ciblé, le nom français reste affiché", ns.RareTargetName(soul) == "Lost Soul" and soul.name == soul.fr, ns.RareTargetName(soul))
LOCALE = "deDE"
check("jeu dans une autre langue : aucun nom sûr tant qu'il n'est pas vu", ns.RareTargetName(soul) == nil)
UNITS.nameplate1 = { guid = guid(1531), name = "Verlorene Seele", level = 6, class = "rare" }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("vu une fois : son nom dans ton jeu est gardé", ns.RareTargetName(soul) == "Verlorene Seele", ns.RareTargetName(soul))
LOCALE = "frFR"
check("la langue du jeu change : le nom gardé ne sert plus", ns.RareTargetName(soul) == soul.fr)
UNITS.nameplate1 = nil

-- 2) Tué par toi seulement
local r
for _, x in ipairs(ns.RareList()) do if x.back and x.id ~= 1531 and not r then r = x end end
UNITS.target = { guid = guid(r.id), name = r.name, level = r.lo, class = "rare" }
FireEvent("PLAYER_TARGET_CHANGED")
UNITS.target = nil; FireEvent("PLAYER_TARGET_CHANGED")
NOW = NOW + 300
FireEvent("UNIT_DIED", guid(r.id))
check("ciblé puis laissé, tué par un autre cinq minutes après : pas compté", ns.RareKills(r.id) == nil, ns.RareKills(r.id) and ns.RareKills(r.id).n)
UNITS.target = { guid = guid(r.id, "77"), name = r.name, level = r.lo, class = "rare", tapped = true }
FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_DIED", guid(r.id, "77"))
check("ta cible, mais à quelqu'un d'autre : pas compté", ns.RareKills(r.id) == nil)
UNITS.target = { guid = guid(r.id, "78"), name = r.name, level = r.lo, class = "rare" }
FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("UNIT_DIED", guid(r.id, "78")); FireEvent("UNIT_DIED", guid(r.id, "78"))
check("il meurt alors qu'il est ta cible : compté une fois", ns.RareKills(r.id) and ns.RareKills(r.id).n == 1)
UNITS.target = nil
GetNumLootItems = function() return 1 end; GetLootSourceInfo = function() return guid(r.id, "79") end; GetLootSlotLink = function() return "|cff1eff00|Hitem:2589::|h[Lin]|h|r" end
FireEvent("UNIT_DIED", guid(r.id, "79")); FireEvent("LOOT_OPENED"); FireEvent("LOOT_OPENED")
check("mort sans être ta cible, mais tu ouvres son butin : compté une fois", ns.RareKills(r.id).n == 2, ns.RareKills(r.id).n)
GetLootSourceInfo = function() return guid(r.id, "78") end
FireEvent("LOOT_OPENED")
check("le butin d'un rare déjà compté ne le compte pas deux fois", ns.RareKills(r.id).n == 2)
GetNumLootItems = function() return 0 end

-- 3) Un nouveau corps repart de maintenant
local r2
for _, x in ipairs(ns.RareList()) do if x.back and x ~= r and x.id ~= 1531 and not r2 then r2 = x end end
UNITS.mouseover = { guid = guid(r2.id, "01"), name = r2.name, level = r2.lo, class = "rare", dead = true }
FireEvent("UPDATE_MOUSEOVER_UNIT")
local first = ns.RareSeen(r2.id) and ns.RareSeen(r2.id).dead
check("corps vu : heure de la mort notée", first == NOW, first)
NOW = NOW + 120
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("le même corps revu : l'heure de la première fois reste", ns.RareSeen(r2.id).dead == first)
NOW = NOW + 5 * 86400
UNITS.mouseover = { guid = guid(r2.id, "02"), name = r2.name, level = r2.lo, class = "rare", dead = true }
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("cinq jours après, un autre corps : l'heure repart de maintenant", ns.RareSeen(r2.id).dead == NOW, NOW - ns.RareSeen(r2.id).dead)
check("« mort à l'instant » et un retour à attendre, plus « il devrait être revenu »", ns.RareSeenText(ns.RareSeen(r2.id)):find("instant", 1, true) ~= nil
  and not tostring(ns.RareReturnText(r2, ns.RareSeen(r2.id))):find("devrait", 1, true), ns.RareReturnText(r2, ns.RareSeen(r2.id)))
NOW = NOW + 60
UNITS.mouseover = { guid = guid(r2.id, "03"), name = r2.name, level = r2.lo, class = "rare", dead = true }
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("un autre corps une minute après (autre numéro) : son heure à lui", ns.RareSeen(r2.id).dead == NOW)
UNITS.mouseover = nil

-- 4) Rares neutres : ils étaient écartés à tort
local missing = {}
for _, id in ipairs({ 2172, 5827, 5831, 8213, 14223, 14224, 14343, 14492 }) do if not ns.RareOf(id) then missing[#missing + 1] = id end end
check("Brontus, Vif-crins, Dos-de-fer, Olm la Sage… sont dans la liste", #missing == 0, table.concat(missing, ","))
check("le Copiste de Dalaran : pour la Horde seulement", ns.RareOf(1920) ~= nil and ns.RARES[1920][5]:find("A", 1, true) ~= nil)
local friends = 0
for _, d in pairs(ns.RARES) do if d[5]:find("A", 1, true) and d[5]:find("H", 1, true) then friends = friends + 1 end end
check("aucun ami des deux camps dans les données", friends == 0, friends)

-- 5) Les trois tables de techniques disent la même chose
local byName, idx = {}, {}
for _, a in ipairs(ns.PET_ABILITIES) do byName[a[1]] = a end
for i, k in ipairs(ns.PET_TEACH) do idx[k[1]] = i end
local bad, n = nil, 0
for id, d in pairs(ns.PET_BEASTS) do
  local t = {}
  for a, rk in d[10]:gmatch("(%d+):(%d+)") do t[tonumber(a)] = tonumber(rk); n = n + 1 end
  if (ns.PET_TEACHERS[id] or "") ~= d[10] then bad = bad or (id .. " alerte") end
  for a, rk in pairs(t) do
    local key = ns.PET_TEACH[a]
    local ab = byName[key[1]]
    local found = false
    for _, e in ipairs(ab and ab.r[rk] and ab.r[rk].f or {}) do if e[1] == id then found = true end end
    if ab and not found then bad = bad or (id .. " absent de la liste " .. key[1] .. " " .. rk) end
    -- (famille)
    local fam = ns.PET_FAMILIES[d[1]][1]
    if key[3] ~= "*" and not ("," .. key[3] .. ","):find("," .. fam .. ",", 1, true) then bad = bad or (id .. " famille " .. key[1]) end
  end
end
for name, ab in pairs(byName) do
  for rk, r in ipairs(ab.r) do
    for _, e in ipairs(r.f or {}) do
      local d = ns.PET_BEASTS[e[1]]
      if d and idx[name] then
        local has = false
        for a, k in d[10]:gmatch("(%d+):(%d+)") do if tonumber(a) == idx[name] and tonumber(k) == rk then has = true end end
        if not has then bad = bad or (e[1] .. " cité à tort dans " .. name .. " " .. rk) end
      end
    end
  end
end
check("fiches, alerte et listes par rang : d'accord pour chaque bête (" .. n .. " techniques)", bad == nil and n > 500, bad)
check("Dent enragée (7446) déclenche maintenant l'alerte", ns.PET_TEACHERS[7446] ~= nil)
local function rankOf(id, key) for a, k in ns.PET_BEASTS[id][10]:gmatch("(%d+):(%d+)") do if tonumber(a) == idx[key] then return tonumber(k) end end end
check("Patriarche de la savane (niveau 15-16) : Dérobade 2, pas 4", rankOf(3241, "Cower") == 2, rankOf(3241, "Cower"))
check("Barnabus (38) : Morsure 5, pas 6", rankOf(2753, "Bite") == 5)
check("Claquemâchoire des Tourbières : pas de Griffe (un crocilisque ne l'apprend pas)", rankOf(4343, "Claw") == nil and rankOf(4343, "Bite") == 5)
check("Hurleur sombre : pas de Cri démoralisant (une chauve-souris ne l'apprend pas)", rankOf(8927, "Demoralizing Screech") == nil and rankOf(8927, "Dive") == 3)
-- une entrée ajoutée a la forme des autres
local e
for _, x in ipairs(byName.Bite.r[8].f) do if x[1] == 7446 then e = x end end
check("entrée ajoutée : niveau, carte, point, nom, famille", e and e[2] ~= "" and e[3] > 0 and e[4] > 0 and e[7] == "Rabid Shardtooth" and e[8] == "Bear", e and e[2])

-- 6) Niveaux : mêmes sur les deux pages
check("Panthère : 32-33 (faute de frappe 32-43 corrigée)", ns.PET_BEASTS[736][3] == 32 and ns.PET_BEASTS[736][4] == 33)
check("Vieux Hurlerouille : niveau et rang repris", ns.PET_BEASTS[263935][3] == 57 and ns.PET_BEASTS[263935][5] == "re")
local diff
for id, d in pairs(ns.PET_BEASTS) do
  local x = ns.RARES[id]
  if x and (x[3] ~= d[3] or x[4] ~= d[4] or (x[5]:find("e", 1, true) ~= nil) ~= (d[5]:find("e", 1, true) ~= nil)) then diff = diff or id end
end
check("une bête rare : même niveau et même rang sur la page Rares et la page Familiers", diff == nil, diff)
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("RARES ET FAMILIERS (ANALYSE) OK")
