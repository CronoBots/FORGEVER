-- Audit du 25/12/2026, données : assemblages (l'objet utilisé se consomme), monnaies de marchands, listes d'équipement que
-- la classe peut porter, quêtes de classe, noms d'objets retirés, références entre fichiers, textes trop longs
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and got ~= nil) and (" -> " .. tostring(got)) or "")); if not ok then fails = fails + 1 end end
local function need(id) local s = ns.ItemCombine(id); if not s then return nil end for _, p in ipairs(s.parts) do if p[1] == id then return p[2] end end end

-- Assemblages
for id, n in pairs({ [10938] = 3, [10998] = 3, [11134] = 3, [11174] = 3, [16202] = 3, [22726] = 40, [11148] = 5, [22176] = 5 }) do
  check("assemblage de " .. id .. " : " .. n, need(id) == n, need(id))
end
check("fleurs de prairie (pas de charge) : 3, inchangé", need(206469) == 3, need(206469))
check("carte de Sombrelune : une de chaque", need(19227) == 1, need(19227))

-- Monnaies : jetons et marques oui, objets ordinaires non
for _, id in ipairs({ 6948, 4541, 8529, 7080, 12359, 12360, 14048, 14342, 20725, 12800, 13325, 14156, 18042 }) do
  check("pas une monnaie : " .. id, not ns.ItemIsCurrency(id))
end
for _, id in ipairs({ 20558, 20559, 20560, 21100, 12844, 22484, 191249, 255663 }) do check("monnaie : " .. id, ns.ItemIsCurrency(id)) end

-- Listes des guides : tout ce qu'elles citent, la classe peut le porter (rangs sans trou)
local bad, holes = nil, nil
for _, src in ipairs({ "BIS_CONSENSUS", "BIS_RAID", "BIS_PVP" }) do
  for key, groups in pairs(ns[src]) do
    local class = key:match("^[A-Z]+")
    for g, list in pairs(groups) do
      for i, v in ipairs(list) do
        local d = ns.DBItem(v[1])
        if d and not ns.ClassCanWear(d, class, 60) then bad = src .. " " .. key .. " " .. g .. " " .. v[1] end
        if v[5] ~= i and not (list[i - 1] and v[5] == list[i - 1][5]) then holes = src .. " " .. key .. " " .. g end
      end
    end
  end
end
check("listes d'équipement : rien que la classe ne puisse porter", bad == nil, bad)
check("listes d'équipement : rangs sans trou", holes == nil, holes)

-- Quêtes de classe (zone négative dans la source)
local missing
for id, line in pairs(ns.ITEMS_DB) do
  local q = type(line) == "string" and tonumber(line:match("|q:%-%d+:(%d+)$"))
  if q == 1952 or q == 7583 or q == 8232 then if not ns.QUEST_ITEM_LEVELS[q] then missing = q end end
end
check("niveau des quêtes de classe connu", missing == nil and ns.QUEST_ITEM_LEVELS[1952] == 30, missing or ns.QUEST_ITEM_LEVELS[1952])

-- Noms : aucun objet retiré du jeu, et les objets cités par les métiers gardent le leur
check("aucun nom d'objet retiré du jeu", not ns.OBJETS_NOMS:find("Deprecated", 1, true) and not ns.OBJETS_NOMS:find("PÉRIMÉ", 1, true)
  and not ns.OBJETS_NOMS:find("=OLD", 1, true) and not ns.OBJETS_NOMS:find("[Tt]est Gear"))
check("« Vieille Blanchy » n'est pas un objet retiré", ns.OBJETS_NOMS:find("Old Blanchy", 1, true) ~= nil)
local lost
for _, list in pairs(ns.RECIPE_DETAILS) do for _, r in ipairs(list) do
  for id in (r:match("|([%d:,]*)$") or ""):gmatch("(%d+):%d+") do
    if not ({ ["238737"] = 1, ["238786"] = 1, ["238787"] = 1, ["238788"] = 1, ["252948"] = 1 })[id] --[[ (sans nom dans le client) ]] and not ("\n" .. ns.OBJETS_NOMS):find("\n" .. id .. "=", 1, true) and not ns.ITEMS_NAME[tonumber(id)] then lost = id end
  end
end end
check("composants des recettes : tous nommés", lost == nil, lost)

-- Boisson pétillante : le même gain pour toi et pour ta cible, écrit une fois
check("ConsoData : pas deux fois la même caractéristique", ns.CONSO:find(" 23164Se10,30 ", 1, true) ~= nil)
local twice; for t in ns.CONSO:gmatch("%d+[SW](%S+),") do local seen = {}; for p in t:gmatch("[^+]+") do if seen[p] then twice = t end seen[p] = true end end
check("ConsoData : aucun doublon", twice == nil, twice)

-- Références entre fichiers : chaque PNJ d'une source a un nom, chaque combat un boss
local noName
for id, line in pairs(ns.ITEMS_DB) do
  local n = type(line) == "string" and tonumber(line:match("|[dv]:%-?%d+:(%d+)[^|]*$"))
  if n and n > 0 and not ns.ITEMS_NPC[n] then noName = n end
end
check("PNJ des sources : tous nommés", noName == nil, noName)
check("Cœur du Magma : Ragnaros", ns.ITEMS_NPC[11502] == "Ragnaros" and ns.ENCOUNTERS:find("672:11502", 1, true) ~= nil)

-- Familiers : une technique que beaucoup de familles apprennent dit leur nombre, la liste est au survol
local many; for _, a in ipairs(ns.PET_ABILITIES) do if a[4] ~= "*" and select(2, a[4]:gsub("[^,]+", "")) > 3 then many = a end end
ns:ShowHub("pets"); ns._PetsView.view = "abi"; ns:ShowHub("pets"); RunTimers()
local row; for _, d in ipairs(WFOHubFrame.list or {}) do if many and d.key == "pa:" .. many[1] then row = d end end
check("technique : « N familles », la liste au survol", row and row.sub:find("%d+ familles$") ~= nil and type(row.tip) == "string" and row.tip:find(", ", 1, true) ~= nil, row and row.sub)

print(fails == 0 and "TOUT EST BON" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
