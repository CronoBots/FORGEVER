local ADDON, ns = ...

-- Historique des donjons repris de l'ancien journal des donjons (20/12/2026, relecture avant suppression : « Historique
-- et combats », choisi) : ses passages qui ne sont pas déjà dans FORGEVER rejoignent l'historique, une fois par
-- personnage, tant que cet addon est encore chargé (sa sauvegarde par personnage, clé runLog.runs). Pour chaque
-- passage : donjon, heure, durée, boss vaincus et leur heure, expérience, or, valeur du butin, morts, taille du groupe,
-- jets Besoin et qui a eu quoi. Rien n'est écrit chez lui. Format lu dans ta sauvegarde (WTF), aucune ligne de son code
-- reprise.
local function tbl(v) return type(v) == "table" and v or nil end
local function str(v) return type(v) == "string" and v ~= "" and v or nil end
local function int(v) v = tonumber(v); return v and v == v and math.floor(v) or nil end

-- Nom anglais du donjon chez lui → clé des donjons de FORGEVER (mêmes clés que la reprise de l'autre addon)
local KEY = {
  ["Ragefire Chasm"] = "rfc", ["The Deadmines"] = "deadmines", ["Wailing Caverns"] = "wc", ["Shadowfang Keep"] = "sfk",
  ["Blackfathom Deeps"] = "bfd", ["The Stockade"] = "stockade", ["Gnomeregan"] = "gnomeregan", ["Razorfen Kraul"] = "rfk",
  ["Razorfen Downs"] = "rfd", ["Uldaman"] = "uldaman", ["Zul'Farrak"] = "zf", ["Maraudon"] = "maraudon",
  ["Sunken Temple"] = "st", ["Blackrock Depths"] = "brd", ["Scholomance"] = "scholo",
  ["Scarlet Monastery: Graveyard"] = "smgy", ["Scarlet Monastery: Library"] = "smlib", ["Scarlet Monastery: Armory"] = "smarm",
  ["Scarlet Monastery: Cathedral"] = "smcath", ["Dire Maul: East"] = "dme", ["Dire Maul: West"] = "dmw", ["Dire Maul: North"] = "dmn",
  ["Lower Blackrock Spire"] = "lbrs", ["Upper Blackrock Spire"] = "ubrs", ["Stratholme: Living"] = "stratlive", ["Stratholme: Undead"] = "stratud",
  ["City of Dalaran"] = "dalaran", ["Excavation Site: Wetlands"] = "excavation", ["Krol'dok Stronghold"] = "kroldok",
  ["Alcaz Prison"] = "alcaz", ["Blackmaw Hold"] = "blackmaw", ["Shaper's Terrace"] = "shapers", ["The Drowned City"] = "drowned",
  ["Ruins of Lordaeron"] = "lordaeron", ["Hall of Legends"] = "hall", ["Barrow Deeps"] = "barrow",
}
ns._JOURNAL_KEY = KEY -- (tests)
local QUALITY = { ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }
local function quality(link)
  local q = str(link) and link:match("|cnIQ(%d):")
  if q then return tonumber(q) end
  local c = str(link) and link:match("|c%x%x(%x%x%x%x%x%x)")
  return c and QUALITY[c:lower()] or 0
end
-- Noms de combat qui ne sont pas celui d'un boss de la base (groupe, ou nom français chez lui)
local ALIAS = { ["the lost dwarves"] = 6906, ["Échine-de-pierre"] = 10809, ["hurley blackbreath"] = 9537,
  ["izha'rel and tor'rel"] = 261811 }
-- Noms des boss d'une instance : ceux de la reprise de l'autre addon, plus les boss sans butin propre de ses pages
-- (ordre de passage, boss montrés) ; noms de la base parfois suivis d'une espace
local named = {}
local function namesOf(zid)
  if named[zid] then return named[zid] end
  local out = {}
  for k, v in pairs(ns._RunBossNames(zid) or {}) do out[strtrim(k)] = v end
  for _, list in ipairs({ ns.BOSS_PATH and ns.BOSS_PATH[zid] or {}, ns.BOSS_SHOWN and ns.BOSS_SHOWN[zid] or {} }) do
    for _, npc in ipairs(list) do
      for _, nm in ipairs({ ns.ITEMS_NPC and ns.ITEMS_NPC[npc] or false, ns.ITEMS_NPC_FR and ns.ITEMS_NPC_FR[npc] or false }) do
        if str(nm) then local k = strtrim(nm):lower(); if not out[k] then out[k] = npc end end
      end
    end
  end
  for k, v in pairs(ALIAS) do k = k:lower(); if not out[k] then out[k] = v end end -- (lower : É reste É, comme pour les noms lus)
  named[zid] = out
  return out
end
-- Boss par son nom ; « Morphaz & Hazzas », « Dreamscythe & Weaver » : le premier des deux qu'on connaît
local function bossOf(names, b)
  local n = str(b) and names[strtrim(b):lower()]
  if n then return n end
  for part in (str(b) or ""):gsub(" and ", "&"):gmatch("[^&]+") do
    n = names[strtrim(part):lower()]
    if n then return n end
  end
end
local function runOf(r, me)
  local zid = ns._RunZidOf(KEY[str(r.dungeon) or ""])
  local at = int(r.created) or int(r.firstKill)
  if not (zid and at) or not r.closed then return nil end
  local stop = int(r.finalKill) or int(r.lastBoss) or int(r.lastSeen) or at
  local names = namesOf(zid)
  local kills, drops, xp, nb, seen = {}, nil, int(r.otherXP) or 0, 0, {}
  local items = {}
  for _, k in ipairs(tbl(r.kills) or {}) do
    if type(k) == "table" then
      xp = xp + (int(k.x) or 0)
      local npc = k.b and bossOf(names, k.b)
      -- (un même boss sous deux noms, anglais puis français, ne compte qu'une fois)
      local id = npc or k.b
      if id and not seen[id] then seen[id] = true; nb = nb + 1 end
      if npc and int(k.t) and not kills[npc] then kills[npc] = math.max(0, k.t - at) end
      for _, l in ipairs(tbl(k.loot) or {}) do
        local id = type(l) == "table" and int(l.id)
        if id then
          if quality(l.link) >= 3 then items[id] = true end
          if npc and str(l.w) then
            drops = drops or {}; drops[npc] = drops[npc] or {}
            if #drops[npc] < 6 then table.insert(drops[npc], l.w .. "|" .. id) end
          end
        end
      end
    end
  end
  if nb == 0 and xp == 0 then return nil end
  -- Jets Besoin : gagnés (toi), ou perdus (le gagnant n'est pas noté chez lui)
  local rolls
  for i, n in ipairs(tbl(r.needs) or {}) do
    local link = type(n) == "table" and (str(n.link) or (int(n.id) and "item:" .. int(n.id)))
    if link and (not rolls or #rolls < 30) then
      local won = n.res == "won"
      if won and int(n.id) and quality(n.link) >= 3 then items[int(n.id)] = true end
      rolls = rolls or {}
      rolls[#rolls + 1] = { k = "dj:" .. i, l = link, w = won and me or nil, s = won and 0 or nil, r = int(n.roll),
        all = { { n = me, s = 0, r = int(n.roll) } } }
    end
  end
  local kept = {}
  for id in pairs(items) do kept[#kept + 1] = id end
  table.sort(kept)
  while #kept > 8 do table.remove(kept) end
  local group = 0
  for _ in pairs(tbl(r.party) or {}) do group = group + 1 end
  local loot = int(r.itemValue)
  return { zid = zid, at = at, d = math.max(0, stop - at), full = r.completed == true, boss = nb, xp = xp,
    gold = math.max(0, int(r.money) or 0) + (loot or 0), loot = loot and loot > 0 and loot or nil, deaths = math.max(0, int(r.deaths) or 0),
    kills = next(kills) and kills or nil, items = #kept > 0 and kept or nil, group = math.max(group, 1), drops = drops, rolls = rolls }
end
ns._JournalRun = runOf -- (tests)
ns._JournalBoss = function(zid, b) return bossOf(namesOf(zid), b) end -- (tests)

local MAX_RUNS = 50
function ns.ImportJournal()
  if not (ns.db and ns.charKey and ns._RunZidOf) then return end
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ForeverDungeonJournal")
  local src = loaded and tbl(rawget(_G, "ForeverDungeonJournalCharacterDB"))
  local list = src and tbl(src.runLog) and tbl(src.runLog.runs)
  local c = ns.ConfortChar()
  if c.journalImport or not list then return end
  c.journalImport = true
  c.runs, c.runBest = c.runs or {}, c.runBest or {}
  local runs, add = c.runs, {}
  local me = UnitName and UnitName("player") or "?"
  for _, r in ipairs(list) do
    local ok, x = pcall(runOf, tbl(r) or {}, me)
    if ok and x then
      -- (la même course déjà notée ici : FORGEVER tournait à côté)
      local twin = false
      for _, y in ipairs(runs) do
        if y.zid == x.zid and (y.at or 0) > x.at - 1800 and (y.at or 0) < x.at + x.d + 60 then twin = true break end
      end
      if not twin then add[#add + 1] = x end
    end
  end
  table.sort(add, function(a, b) return a.at > b.at end)
  local n = 0
  for _, x in ipairs(add) do
    if #runs >= MAX_RUNS then break end
    runs[#runs + 1] = x
    n = n + 1
    if x.full and x.d > 0 and (c.runBest[x.zid] == nil or x.d < c.runBest[x.zid]) then
      c.runBest[x.zid] = x.d
      if x.kills then c.runBestKills = c.runBestKills or {}; c.runBestKills[x.zid] = x.kills end
    end
  end
  table.sort(runs, function(a, b) return (a.at or 0) > (b.at or 0) end)
  if n > 0 then
    ns.NoticeAuto("importSay", ns.Tr("Repris de ton ancien addon : ") .. ns.N(n, ns.Tr("course de donjon"), ns.Tr("courses de donjon")))
  end
end
if ns.ConfortAtStart then
  ns.ConfortAtStart(function()
    local ok, err = pcall(ns.ImportJournal)
    if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  end)
end
