-- Noms français de l'équipement (24/12/2026, « les noms en anglais dans mon addon français ? ») : tant que le jeu n'a
-- pas chargé un objet, la fenêtre montre son nom français (NomsEquipementData.lua), plus le nom anglais de la base.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Les données : une ligne par objet, tous dans la base, aucun nom vide ni égal au nom anglais
local n, bad = 0, nil
for id, name in ns.ITEMS_NAME_FR:gmatch("(%d+)=([^\n]+)") do
  n = n + 1
  id = tonumber(id)
  if not ns.ITEMS_NAME[id] or name == "" or name == ns.ITEMS_NAME[id] then bad = id end
end
check("données : plus de 6 000 noms, tous d'objets de la base, tous traduits", n > 6000 and not bad, bad or n)
check("Étreinte d'Alanna, Robe de la liche glaciale", ns.ItemNameFr(13314) == "Etreinte d'Alanna" and ns.ItemNameFr(14340) == "Robe de la liche glaciale", ns.ItemNameFr(13314))
check("objet inconnu ou sans traduction sûre : rien", ns.ItemNameFr(1) == nil and ns.ItemNameFr(nil) == nil and ns.ItemNameFr("x") == nil)

-- Le jeu ne connaît pas encore l'objet : le nom d'attente est français
check("jeu en français : le nom d'attente est français", ns.LANG ~= "en" and ns.KeptItemName(13314) == "Etreinte d'Alanna", ns.KeptItemName(13314))
-- Un nom déjà vu en jeu passe devant
ns.db.itemNames = ns.db.itemNames or {}
ns.db.itemNames[14340] = "Nom vu en jeu"
check("nom déjà vu en jeu : c'est lui", ns.KeptItemName(14340) == "Nom vu en jeu")
ns.db.itemNames[14340] = nil
-- Sans traduction sûre : le nom anglais, comme avant (jamais vide)
local noFr
for id in pairs(ns.ITEMS_NAME) do if not ns.ItemNameFr(id) and not (ns.OBJETS_NOMS or ""):find("\n" .. id .. "=", 1, true) then noFr = id break end end
check("sans traduction sûre : le nom anglais de la base", noFr and ns.KeptItemName(noFr) == ns.ITEMS_NAME[noFr], noFr)
-- Jeu en anglais : le nom anglais
local lang = ns.LANG
ns.LANG = "en"
check("jeu en anglais : le nom anglais", ns.KeptItemName(13314) == "Alanna's Embrace", ns.KeptItemName(13314))
ns.LANG = lang
-- La fiche d'un objet pas encore chargé
local info = ns._HubItemDetail({ id = 13314 })
check("fiche de l'objet : son nom français", info.name == "Etreinte d'Alanna", info.name)
-- Recherche : par le nom français, sans accent, même pas chargé
check("recherche : nom replié", ns.ItemNameFrFolded(14340) == "robe de la liche glaciale", ns.ItemNameFrFolded(14340))
local found, shown = false, nil
for _, x in ipairs(ns:FindAnything("liche glaciale")) do if x.kind == "Objet" then shown = shown or tostring(x.name or x.id); if tostring(x.name):find("liche glaciale", 1, true) or x.id == 14340 then found = true end end end
check("recherche de la fenêtre : « liche glaciale » trouve la robe", found, shown)
-- Butin d'un boss : nom français d'attente, puis le nom du jeu dès qu'il arrive, sans changer de boss
ns:ShowHub("instances"); RunTimers()
local hub = WFOHubFrame
hub.instSel = ns.INSTANCE_WINGS[2017][2].zid; hub.instTab = "boss"; hub.instBoss = false; hub.instMine = false; ns:ShowHub("instances"); RunTimers()
local v = hub.instView
local cell
if v then
  for _, r in ipairs(v.bossRows or {}) do
    if r._shown then
      r._scripts.OnClick(r, "LeftButton"); RunTimers()
      for _, c in ipairs(v.loot) do if c._shown and c.data and ns.ItemNameFr(c.data.id) then cell = c break end end
      if cell then break end
    end
  end
end
check("butin d'un boss : une pièce affichée avec son nom français d'attente", cell ~= nil and cell.name._text == ns.ItemNameFr(cell.data.id), cell and cell.name._text)
if cell then
  local id, real = cell.data.id, C_Item.GetItemInfo
  C_Item.GetItemInfo = function(x) if x == id then return "Nom donné par le jeu", nil, 3 end return nil end
  FireEvent("GET_ITEM_INFO_RECEIVED", id, true); RunTimers()
  check("le jeu répond : la case reprend son nom, sans rien toucher", cell.name._text == "Nom donné par le jeu", cell.name._text)
  C_Item.GetItemInfo = real
end
-- « Tous les objets » : les objets sont proposés pendant la frappe (avant : seulement le reste de l'addon)
ns:ShowHub("lookup"); RunTimers()
ns._FindShow("incand")
local P = ns._FindPanel
local prop
for _, x in ipairs(P and P._shown and P.list or {}) do if x.id == 1263 then prop = x end end
check("page des objets : « incand » propose Incandescente", prop ~= nil and prop.name == "Incandescente", prop and prop.name)
check("page des objets : titre « Propositions », pas de ligne « Voir les N objets »", P.head._text == ns.Tr("Propositions") and not tostring(P.list[#P.list].name):find("Voir les", 1, true), P.head._text)
if prop then
  prop.open(); RunTimers()
  check("clic sur la proposition : le nom entier est cherché", ns.Fold(tostring(hub.query)) == "incandescente", hub.query)
end
print(fails == 0 and "NOMS FRANÇAIS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
