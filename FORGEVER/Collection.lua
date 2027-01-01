local _, ns = ...
-- FORGEVER — montures et mascottes : la liste du jeu, celles que tu possèdes, et où obtenir les autres.
-- Le jeu dit ce qui existe et ce que tu as (C_MountJournal, C_PetJournal) mais pas d'où ça vient : la provenance est
-- dans CollectionData.lua (marchands, butin, quêtes de Classic et de Forever). Ce que ces tables ne savent pas se
-- complète tout seul : dès qu'un marchand en vend une sous tes yeux, l'addon retient chez qui (ns.db.collSeen).
-- Rien n'est invoqué ni acheté à ta place : la page ne fait qu'informer.
local FrEn = ns.FrEn

---------------------------------------------------------------------------
-- Lecture des données
---------------------------------------------------------------------------
local cache = {}
local function split(s, sep)
  local out = {}
  for part in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
  return out
end
-- Une provenance : « v… » marchand, « d… » butin, « q… » quête, « b… » objet qui s'ouvre
local function source(text)
  local kind, f = text:sub(1, 1), split(text:sub(2), ",")
  if kind == "v" or kind == "d" then
    local map = tonumber(f[2]) or 0
    return { kind = kind, npc = tonumber(f[1]), map = map > 0 and map or nil, inst = map < 0 and -map or nil,
      x = tonumber(f[3]), y = tonumber(f[4]), chance = tonumber(f[5]) }
  elseif kind == "q" then
    return { kind = "q", quest = tonumber(f[1]), side = f[2] ~= "" and f[2] or nil, title = f[3] ~= "" and table.concat(f, ",", 3) or nil }
  elseif kind == "b" then
    return { kind = "b", box = tonumber(f[1]), chance = tonumber(f[2]) }
  end
end
local function parse(kind, id, raw)
  local f = split(raw, "|")
  local e = { kind = kind, id = id, fr = f[1], en = f[2], spell = tonumber(f[3]), item = tonumber(f[4]), side = f[5] ~= "" and f[5] or nil,
    quality = tonumber(f[6]), price = tonumber(f[7]) or 0, level = tonumber(f[9]) or 0, src = {}, creature = tonumber(f[11]) }
  if e.item == 0 then e.item = nil end
  local fac, rank = (f[8] or ""):match("^(%d+),(%d+)$")
  -- (le jeu compte les rangs de 0 à 7, l'addon de 1 à 8 : 5 amical … 8 exalté)
  if fac then e.fac, e.rank = tonumber(fac), tonumber(rank) + 1 end
  for _, s in ipairs(split(f[10] or "", ";")) do
    local one = s ~= "" and source(s)
    if one then e.src[#e.src + 1] = one end
  end
  return e
end
local function tableOf(kind) return kind == "m" and ns.COLLECTION_MOUNTS or ns.COLLECTION_PETS end
-- Une monture (« m ») ou une mascotte (« p ») d'après son numéro du jeu ; rien si les données ne la connaissent pas
function ns.CollectionEntry(kind, id)
  id = tonumber(id)
  local t = tableOf(kind)
  if not (id and t and (kind == "m" or kind == "p")) then return nil end
  local k = kind .. id
  if cache[k] == nil then
    local raw = t[id]
    cache[k] = ns.isStr(raw) and parse(kind, id, raw) or false
  end
  return cache[k] or nil
end

---------------------------------------------------------------------------
-- Ce que dit le jeu
---------------------------------------------------------------------------
local function known(v) return not (issecretvalue and issecretvalue(v)) end
-- Monture : nom, image, possédée (true, false, ou nil si le jeu ne dit rien), cachée pour ce personnage, camp, portrait
local function gameMount(id)
  local M = C_MountJournal
  if not (M and M.GetMountInfoByID) then return nil end
  local r = { pcall(M.GetMountInfoByID, id) }
  if not r[1] or not ns.isStr(r[2]) then return nil end
  for i = 2, 13 do if not known(r[i]) then return nil end end
  local g = { name = r[2], icon = r[4], hide = r[11] == true, owned = r[12] == true }
  if r[9] == true and ns.isNum(r[10]) then g.side = r[10] == 0 and "H" or "A" end
  if M.GetMountInfoExtraByID then
    local x = { pcall(M.GetMountInfoExtraByID, id) }
    if x[1] and known(x[2]) and known(x[4]) then
      if ns.isNum(x[2]) and x[2] > 0 then g.face = x[2] end
      if ns.isStr(x[4]) and x[4] ~= "" then g.source = x[4] end
    end
  end
  return g
end
local function gamePet(id)
  local P = C_PetJournal
  if not (P and P.GetPetInfoBySpeciesID) then return nil end
  local r = { pcall(P.GetPetInfoBySpeciesID, id) }
  if not r[1] or not ns.isStr(r[2]) then return nil end
  for i = 2, 13 do if not known(r[i]) then return nil end end
  local g = { name = r[2], icon = r[3], hide = r[12] == false }
  if ns.isStr(r[6]) and r[6] ~= "" then g.source = r[6] end
  if ns.isNum(r[13]) and r[13] > 0 then g.face = r[13] end
  if P.GetNumCollectedInfo then
    local ok, n = pcall(P.GetNumCollectedInfo, id)
    if ok and ns.isNum(n) then g.owned = n > 0 end
  end
  return g
end
function ns.CollectionGame(kind, id)
  if kind == "m" then return gameMount(id) end
  return gamePet(id)
end
local function mySide()
  local ok, s = pcall(function() return UnitFactionGroup and UnitFactionGroup("player") end)
  return ok and (s == "Horde" and "H" or s == "Alliance" and "A") or nil
end

---------------------------------------------------------------------------
-- La liste
---------------------------------------------------------------------------
-- Toutes les montures (« m ») ou mascottes (« p ») de ce personnage, triées par nom : celles du jeu et celles des
-- données réunies. Chaque ligne : { kind, id, name, icon, face, owned (true, false, nil : le jeu ne le dit pas), e }.
-- Écartées : l'autre camp, et ce que le jeu cache à ce personnage — sauf s'il les possède.
-- (gardée quelques secondes : la recherche de l'en-tête la demande à chaque mot tapé, et chaque ligne interroge le jeu)
local kept = {}
function ns.CollectionForget() kept = {} end
-- Montures d'une seule classe (destriers du paladin, palefrois du démoniste) : une autre classe ne peut pas les avoir,
-- elles ne lui sont donc pas proposées (captures du 31/12/2026 : un chasseur voyait « Cheval de guerre » et « Destrier »)
local CLASS_ONLY = { m17 = "WARLOCK", m83 = "WARLOCK", m41 = "PALADIN", m84 = "PALADIN", m2923 = "PALADIN", m3001 = "PALADIN" }
ns._MountClass = CLASS_ONLY
function ns.CollectionList(kind)
  local now = GetTime and GetTime() or 0
  local k = kept[kind]
  if k and k.lang == ns.LANG and now - k.at < 5 and now >= k.at then return k.list end
  local out, seen, side = {}, {}, mySide()
  local class = UnitClass and select(2, UnitClass("player"))
  local function add(id)
    if seen[id] or not ns.isNum(id) then return end
    seen[id] = true
    local e, g = ns.CollectionEntry(kind, id), ns.CollectionGame(kind, id)
    if not (e or g) then return end
    local owned = g and g.owned
    if not owned then
      if g and g.hide then return end
      local only = CLASS_ONLY[kind .. id]
      if only and ns.isStr(class) and class ~= only then return end
      local s = g and g.side or e and e.side
      if s and side and s ~= side then return end
    end
    local name = g and g.name or e and (ns.LANG == "en" and e.en or e.fr)
    if not ns.isStr(name) or name == "" then return end
    out[#out + 1] = { kind = kind, id = id, name = name, icon = g and g.icon or nil, face = g and g.face or nil, owned = owned, e = e, game = g }
  end
  if kind == "m" and C_MountJournal and C_MountJournal.GetMountIDs then
    local ok, ids = pcall(C_MountJournal.GetMountIDs)
    if ok and type(ids) == "table" then for _, id in ipairs(ids) do add(id) end end
  end
  local ids = {}
  for id in pairs(tableOf(kind) or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do add(id) end
  table.sort(out, function(a, b)
    local fa, fb = ns.Fold(a.name), ns.Fold(b.name)
    if fa ~= fb then return fa < fb end
    return a.id < b.id
  end)
  kept[kind] = { list = out, at = now, lang = ns.LANG }
  return out
end
-- Le jeu dit-il ce que tu possèdes ? (sinon la page le dit, et ne trie pas)
function ns.CollectionKnowsOwned(kind)
  if kind == "m" then return C_MountJournal ~= nil and C_MountJournal.GetMountInfoByID ~= nil end
  return C_PetJournal ~= nil and C_PetJournal.GetNumCollectedInfo ~= nil
end

---------------------------------------------------------------------------
-- D'où elle vient
---------------------------------------------------------------------------
-- Ce que les tables ne disent pas et qui se sait (écrit à la main, d'après Classic). Rien pour ce qui est propre à Forever.
local NOTES = {
  m17 = FrEn("Démoniste : appris auprès de ton maître de classe au niveau 40.", "Warlock: learned from your class trainer at level 40."),
  m41 = FrEn("Paladin : appris auprès de ton maître de classe au niveau 40.", "Paladin: learned from your class trainer at level 40."),
  m83 = FrEn("Démoniste : la suite de quêtes de classe du niveau 60, qui finit à Hache-Tripes.", "Warlock: the level 60 class quest line, which ends in Dire Maul."),
  m84 = FrEn("Paladin : la suite de quêtes de classe du niveau 60, qui finit à Scholomance.", "Paladin: the level 60 class quest line, which ends in Scholomance."),
  p106 = FrEn("Foire de Sombrelune : la quête de Morja donne un œuf, qui éclot au bout d'une semaine.", "Darkmoon Faire: Morja's quest gives an egg, which hatches after a week."),
}
ns._CollectionNotes = NOTES -- (tests)
local function npcName(id)
  local raw = ns.COLLECTION_NPC and ns.COLLECTION_NPC[id]
  if ns.isStr(raw) then
    local fr, en = raw:match("^(.-)|(.*)$")
    return ns.LANG == "en" and en or fr
  end
  return ns.NpcName and ns.NpcName(id) or nil
end
local function boxName(id)
  local raw = ns.COLLECTION_BOX and ns.COLLECTION_BOX[id]
  if ns.isStr(raw) then
    local fr, en = raw:match("^(.-)|(.*)$")
    return ns.LANG == "en" and en or fr
  end
end
-- Nom d'un donjon, d'un raid ou d'une salle d'après son numéro (table Map du client)
local function instName(id)
  local raw = ns.COLLECTION_INST and ns.COLLECTION_INST[id]
  if ns.isStr(raw) then
    local fr, en = raw:match("^(.-)|(.*)$")
    return ns.LANG == "en" and en or fr
  end
  return FrEn("un donjon", "a dungeon")
end
local function pct(v)
  local t = tostring(v)
  if ns.LANG == "en" then return t .. "%" end
  return (t:gsub("%.", ",")) .. " %"
end
ns._CollectionPct = pct
local function placeName(s) return s.map and ns.UiMapName(s.map) or s.inst and instName(s.inst) or nil end
-- Chez qui tu l'as vue en vente (retenu au marchand) : { name, map, x, y, price }
function ns.CollectionSeenAt(item)
  local s = ns.db and type(ns.db.collSeen) == "table" and item and ns.db.collSeen[item]
  if type(s) ~= "table" or not ns.isStr(s.n) then return nil end
  return { name = s.n, map = tonumber(s.m), x = tonumber(s.x), y = tonumber(s.y), price = tonumber(s.p) }
end
-- Toutes les provenances connues d'une ligne de ns.CollectionList, la plus simple d'abord. Chaque provenance :
-- { kind (v marchand, s vu en vente, d butin, q quête, b objet qui s'ouvre, c fabriqué, g texte du jeu, n note),
--   label (« Marchand »…), text, map, x, y (pour y aller), chance, side }
function ns.CollectionSources(row)
  -- (gardées sur la ligne, le temps de la liste : la page les lit deux fois ; un relevé au marchand oublie les listes)
  if row.sources and row.sourcesLang == ns.LANG then return row.sources end
  local out, e, side = {}, row.e, mySide()
  if row.game and row.game.source then
    out[#out + 1] = { kind = "g", label = FrEn("D'après le jeu", "From the game"), text = (row.game.source:gsub("|n", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) }
  end
  local seen = e and ns.CollectionSeenAt(e.item)
  if seen then
    out[#out + 1] = { kind = "s", label = FrEn("Vu en vente", "Seen for sale"), text = seen.name .. (seen.map and " (" .. ns.UiMapName(seen.map) .. ")" or ""),
      map = seen.map, x = seen.x, y = seen.y, name = seen.name, price = seen.price }
  end
  for _, s in ipairs(e and e.src or {}) do
    if s.kind == "v" then
      local n, p = npcName(s.npc) or FrEn("Un marchand", "A merchant"), placeName(s)
      if not (seen and seen.name == n) then
        -- (marchand de l'autre camp : dit, et jamais marqué sur la carte)
        local mine = not ns.NpcTalks or ns.NpcTalks(s.npc)
        out[#out + 1] = { kind = "v", label = FrEn("Marchand", "Merchant"), text = n .. (p and " (" .. p .. ")" or ""), map = mine and s.map or nil, x = mine and s.x or nil, place = p, y = mine and s.y or nil, name = n,
          other = not mine or nil }
      end
    elseif s.kind == "d" then
      local n, p = npcName(s.npc) or FrEn("Un monstre", "A monster"), placeName(s)
      out[#out + 1] = { kind = "d", label = FrEn("Butin", "Loot"), text = n .. (p and " (" .. p .. ")" or ""), chance = s.chance, map = s.map, x = s.x, y = s.y, name = n, place = p }
    elseif s.kind == "q" then
      if not (s.side and side and s.side ~= side) then
        local t = ns.QuestTitle and ns.QuestTitle(s.quest, s.title) or s.title
        out[#out + 1] = { kind = "q", label = FrEn("Quête", "Quest"), text = ns.isStr(t) and t ~= "" and t or (FrEn("quête ", "quest ") .. s.quest), quest = s.quest }
      end
    elseif s.kind == "b" then
      local n = boxName(s.box)
      if n then out[#out + 1] = { kind = "b", label = FrEn("Dans", "Inside"), text = n, chance = s.chance, box = s.box } end
    end
  end
  -- (elle se fabrique : le livre de recettes le sait)
  if e and e.item and ns.RecipeSpellOfItem and ns.RecipeBySpell then
    local ok, r = pcall(function() local sp = ns.RecipeSpellOfItem(e.item); return sp and ns:RecipeBySpell(sp) end)
    if ok and type(r) == "table" and r.line then
      local line = ns.RecipeLineLabel and ns.RecipeLineLabel(r.line) or FrEn("un métier", "a profession")
      out[#out + 1] = { kind = "c", label = FrEn("Se fabrique", "Crafted"), text = line .. (ns.isNum(r.skill) and r.skill > 0 and " " .. r.skill or ""), spell = r.spell }
    end
  end
  local note = NOTES[row.kind .. row.id]
  if note then out[#out + 1] = { kind = "n", label = FrEn("Comment l'obtenir", "How to get it"), text = note } end
  row.sources, row.sourcesLang = out, ns.LANG
  return out
end
-- Réputation demandée pour l'acheter : { name, needText, ok } ou rien
function ns.CollectionRep(row)
  local e = row.e
  if not e then return nil end
  local r = e.item and ns.RepRequirement and ns:RepRequirement(e.item)
  if r then return r end
  if not (e.fac and e.rank) then return nil end
  local cur = ns.FactionStanding and ns:FactionStanding(e.fac)
  local REP = { [5] = FrEn("amical", "friendly"), [6] = FrEn("honoré", "honored"), [7] = FrEn("révéré", "revered"), [8] = FrEn("exalté", "exalted") }
  return { id = e.fac, need = e.rank, cur = cur, ok = cur and cur >= e.rank or false, name = ns.FactionName(e.fac) or FrEn("une faction", "a faction"), needText = REP[e.rank] or "?" }
end
-- En une phrase, pour la liste : la provenance la plus simple, ou rien
function ns.CollectionWhere(row)
  local s = ns.CollectionSources(row)[1]
  if not s then return nil end
  if s.kind == "n" or s.kind == "g" then return s.text end
  return s.label .. FrEn(" : ", ": ") .. s.text .. (s.chance and " · " .. pct(s.chance) or "")
end

---------------------------------------------------------------------------
-- Appris au marchand : chez qui se vend une monture ou une mascotte
---------------------------------------------------------------------------
local byItem
local function itemIndex()
  if byItem then return byItem end
  byItem = {}
  for _, kind in ipairs({ "m", "p" }) do
    for id in pairs(tableOf(kind) or {}) do
      local e = ns.CollectionEntry(kind, id)
      if e and e.item then byItem[e.item] = e end
    end
  end
  return byItem
end
local function myPlace()
  local ok, map = pcall(function() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end)
  if not (ok and ns.isNum(map)) then return nil end
  local okP, p = pcall((C_Map and C_Map.GetPlayerMapPosition) or function() end, map, "player")
  if okP and type(p) == "table" and ns.isNum(p.x) and ns.isNum(p.y) and (p.x > 0 or p.y > 0) then
    return map, math.floor(p.x * 1000 + 0.5) / 10, math.floor(p.y * 1000 + 0.5) / 10
  end
  return map
end
-- Marchand ouvert : note chaque monture ou mascotte qu'il vend (nom du marchand, lieu, prix en or). Rend leur nombre.
function ns.CollectionScanMerchant()
  if not (ns.db and GetMerchantNumItems and GetMerchantItemLink) then return 0 end
  local okN, name = pcall(function() return UnitName and UnitName("npc") end)
  if not (okN and ns.isStr(name) and name ~= "") then return 0 end
  local index, n, map, x, y = itemIndex(), 0, nil, nil, nil
  local okC, count = pcall(GetMerchantNumItems)
  for i = 1, okC and ns.isNum(count) and count or 0 do
    local okL, link = pcall(GetMerchantItemLink, i)
    local id = okL and ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    if id and index[id] then
      if not map then map, x, y = myPlace() end
      local price
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local okI, info = pcall(C_MerchantFrame.GetItemInfo, i)
        if okI and type(info) == "table" and ns.isNum(info.price) then price = info.price end
      end
      ns.db.collSeen = type(ns.db.collSeen) == "table" and ns.db.collSeen or {}
      ns.db.collSeen[id] = { n = name, m = map, x = x, y = y, p = price }
      n = n + 1
      kept = {}
    end
  end
  return n
end
if CreateFrame then
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "MERCHANT_SHOW")
  -- (une monture ou une mascotte apprise : la liste se refait tout de suite)
  for _, ev in ipairs({ "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "COMPANION_LEARNED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event)
    if event ~= "MERCHANT_SHOW" then kept = {} return end
    if not (ns.PageOn and ns.PageOn("collection")) then return end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, function() pcall(ns.CollectionScanMerchant) end) else pcall(ns.CollectionScanMerchant) end
  end)
end
