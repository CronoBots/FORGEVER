-- FORGEVER — vérifier avec le jeu (22/12/2026, « la donne doit apprendre par elle-même, voir ce qui ne va pas comparé au
-- jeu réel ») : ce que le joueur rencontre (butin, marchand, récompense de quête, niveau d'un objet, bête) est comparé
-- aux données de FORGEVER. Ce qui concorde est noté « vu par toi » ; ce qui diffère est gardé sur l'ordinateur et joint au
-- texte de « Signaler un problème ». Rien n'est envoyé, rien n'est écrit dans la discussion. Option « dataCheck ».
-- Ici aussi : les temps d'ouverture des pages (mémoire seulement), pour le même texte, et la phrase « Pourquoi cet objet ? ».
local _, ns = ...

local MAX_BEASTS, MAX_DIFF = 200, 15

ns.ConfortDefine("general", "Fiabilité des données", {
  { key = "dataCheck", label = "Comparer avec le jeu", def = true, -- (allumée d'office, accord du 22/12/2026)
    desc = "Pendant que tu joues, FORGEVER compare le butin, les marchands, les quêtes, les objets et les bêtes que tu vois avec ses données. Une différence est notée sur ton ordinateur ; rien n'est envoyé." },
}, 60)
local function on() return ns.db ~= nil and ns.ConfortOn ~= nil and ns:ConfortOn("dataCheck") and true or false end

local KINDS = { "loot", "vendor", "quest", "item", "beast" }
local function store()
  if not ns.db then return nil end
  local c = ns.db.checked
  if type(c) ~= "table" then c = {}; ns.db.checked = c end
  for _, k in ipairs(KINDS) do if type(c[k]) ~= "table" then c[k] = {} end end
  return c
end
local function day() return math.floor((time and time() or 0) / 86400) end
local function changed() if ns._SourceChanged then ns._SourceChanged() end end

local function npcOf(guid)
  if (issecretvalue and guid ~= nil and issecretvalue(guid)) or type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end
local function linkId(link)
  if issecretvalue and link ~= nil and issecretvalue(link) then return nil end
  return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

---------------------------------------------------------------------------
-- Ce que le jeu montre
---------------------------------------------------------------------------
-- Niveau d'objet et niveau requis : « objet|requis », gardés seulement s'ils diffèrent des nôtres
local itemSeen = {}
local function noteItem(id)
  local d = ns.DBItem(id)
  if not d or itemSeen[id] then return end
  local ok, name, _, _, ilvl, req = pcall(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
  if not (ok and ns.isStr(name) and ns.isNum(ilvl) and ns.isNum(req)) then return end
  itemSeen[id] = true
  local c = store()
  local same = ilvl == (d.ilvl or 0) and math.max(req, 1) == math.max(d.req or 1, 1)
  c.item[id] = not same and (ilvl .. "|" .. req) or nil
end
ns._CheckItem = noteItem -- (tests)

-- Butin d'un monstre : { [objet] = { npc = le dernier, n = fois, d = jour } } ; un second monstre va dans « also »
local corpses = {}
local function noteLoot(id, npc)
  if not ns.DBItem(id) then return end
  local c, e = store(), nil
  e = c.loot[id]
  if type(e) ~= "table" then e = { npc = npc, n = 0 }; c.loot[id] = e end
  if e.npc ~= npc then
    -- (le nôtre d'abord, s'il est vu un jour)
    local _, _, ours = ns.ParseSource(ns.DBItem(id).src)
    if tonumber(ours) == npc then e.npc, e.also = npc, e.npc else e.also = npc end
  end
  e.n, e.d = e.n + 1, day()
  changed()
end
local function looted()
  for i = 1, GetNumLootItems and GetNumLootItems() or 0 do
    local okL, link = pcall(GetLootSlotLink, i)
    local id = okL and linkId(link)
    local okG, guid = pcall(GetLootSourceInfo or function() end, i)
    local npc = okG and npcOf(guid)
    if id and npc then
      local k = guid .. ":" .. id
      if not corpses[k] then corpses[k] = true; noteLoot(id, npc) end
      noteItem(id)
    end
  end
end

local function merchant()
  local npc = npcOf(ns.SafeGUID("npc"))
  if not npc then return end
  local c, some = store(), false
  for i = 1, GetMerchantNumItems and GetMerchantNumItems() or 0 do
    local ok, link = pcall(GetMerchantItemLink, i)
    local id = ok and linkId(link)
    local d = id and ns.DBItem(id)
    if d then
      local _, _, ours = ns.ParseSource(d.src)
      if c.vendor[id] ~= npc and (not c.vendor[id] or tonumber(ours) == npc) then c.vendor[id] = npc; some = true end
      noteItem(id)
    end
  end
  if some then changed() end
end

local function rewards()
  local ok, quest = pcall(GetQuestID or function() end)
  if not (ok and ns.isNum(quest) and quest > 0) then return end
  local c, some = store(), false
  for _, k in ipairs({ { "choice", GetNumQuestChoices }, { "reward", GetNumQuestRewards } }) do
    local okN, n = pcall(k[2] or function() end)
    for i = 1, okN and ns.isNum(n) and n or 0 do
      local okL, link = pcall(GetQuestItemLink, k[1], i)
      local id = okL and linkId(link)
      if id and ns.DBItem(id) then
        if c.quest[id] ~= quest then c.quest[id] = quest; some = true end
        noteItem(id)
      end
    end
  end
  if some then changed() end
end

-- Bête sauvage survolée ou ciblée : gardée seulement si nous ne la connaissons pas, ou si son niveau sort du nôtre
-- (beastOk : créature déjà regardée à ce niveau pendant la session, rien à relire à chaque survol ; -1 : pas une bête)
local beastSeen, beastOk = {}, {}
local function beastRead(f, ...)
  local ok, v = pcall(f, ...)
  if not ok then return nil, true end
  if issecretvalue and v ~= nil and issecretvalue(v) then return nil, true end
  return v
end
local function beast(unit)
  local npc = npcOf(ns.SafeGUID(unit))
  if not npc or beastSeen[npc] == 2 or beastOk[npc] == -1 or not ns.PET_BEASTS then return end
  local read = beastRead
  local lvl = read(UnitLevel, unit)
  if lvl ~= nil and beastOk[npc] == lvl then return end
  if read(UnitPlayerControlled, unit) ~= false then return end -- (familier d'un joueur)
  local fam, hidden = read(UnitCreatureFamily, unit)
  -- (le jeu a bien répondu « pas de famille » : ni bête ni familier possible, jamais à relire)
  if fam == nil and not hidden then beastOk[npc] = -1 return end
  if type(fam) ~= "string" or fam == "" or not ns.isNum(lvl) or lvl < 1 then return end
  local ours = ns.PET_BEASTS[npc]
  if ours and lvl >= ours[3] and lvl <= ours[4] then beastOk[npc] = lvl return end
  local c = store()
  local e = c.beast[npc]
  if e and lvl >= e.lo and lvl <= e.hi then beastOk[npc] = lvl return end
  if not e then
    local n = 0
    for _ in pairs(c.beast) do n = n + 1 end
    if n >= MAX_BEASTS then beastSeen[npc] = 2 return end
    local name = read(UnitName, unit)
    e = { lo = lvl, hi = lvl, fam = fam, name = type(name) == "string" and name or nil, new = not ours or nil }
    local map = read(C_Map and C_Map.GetBestMapForUnit or function() end, "player")
    local pos = ns.isNum(map) and read(C_Map.GetPlayerMapPosition, map, "player")
    if type(pos) == "table" and ns.isNum(pos.x) then e.map, e.x, e.y = map, math.floor(pos.x * 1000) / 10, math.floor(pos.y * 1000) / 10 end
    c.beast[npc] = e
  end
  e.lo, e.hi = math.min(e.lo, lvl), math.max(e.hi, lvl)
  beastOk[npc] = lvl -- (notée : plus rien à relire à ce niveau)
end
ns._CheckBeast = beast -- (tests)

local function worn()
  for slot = 1, 18 do
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    local id = ok and linkId(link)
    if id then noteItem(id) end
    -- (objet à variante : ses caractéristiques calculées, comparées à celles du jeu)
    if id and ns.VariantCheck then pcall(ns.VariantCheck, link) end
  end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_OPENED", "MERCHANT_SHOW", "QUEST_DETAIL", "QUEST_COMPLETE", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED",
  "PLAYER_EQUIPMENT_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e)
  if not on() then return end
  if e == "LOOT_OPENED" then pcall(looted)
  elseif e == "MERCHANT_SHOW" then pcall(merchant)
  elseif e == "PLAYER_EQUIPMENT_CHANGED" then pcall(worn)
  elseif e == "QUEST_DETAIL" or e == "QUEST_COMPLETE" then pcall(rewards)
  elseif not (InCombatLockdown and InCombatLockdown()) then pcall(beast, e == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or "target") end
end)

---------------------------------------------------------------------------
-- Comparaison
---------------------------------------------------------------------------
-- Pour un objet : « ok » (vu comme nous le disons), « other » (vu ailleurs), nil (pas encore vu) ; puis où, en clair
function ns.CheckOf(id)
  local c = ns.db and ns.db.checked
  local d = id and type(c) == "table" and ns.DBItem(id)
  if not d then return nil end
  local t, _, ours = ns.ParseSource(d.src)
  ours = tonumber(ours)
  local loot, npc, quest = (c.loot or {})[id], (c.vendor or {})[id], (c.quest or {})[id]
  loot = type(loot) == "table" and loot or nil
  if t == "d" then
    if loot and (loot.npc == ours or loot.also == ours or not ours or ours <= 0) then return "ok", nil, loot end
  elseif t == "v" then
    if npc and npc == ours then return "ok" end
  elseif t == "q" then
    if quest and quest == ours then return "ok" end
  elseif (t == "w" or t == "") and loot then return "ok", nil, loot end
  if loot then return "other", "loot", loot.npc end
  if quest then return "other", "quest", quest end
  if npc then return "other", "vendor", npc end
  return nil
end
-- Boss appris en jeu pour un butin que nos données ne relient encore à personne (« boss pas encore connu »)
function ns.LearnedBoss(id)
  local c = ns.db and ns.db.checked
  local e = type(c) == "table" and type(c.loot) == "table" and c.loot[id]
  return type(e) == "table" and e.npc or nil
end
local function whereText(kind, x)
  if kind == "quest" then return ns.FrEn("quête n° ", "quest #") .. x end
  local name = ns.NpcName(x) or ("#" .. x)
  return (kind == "vendor" and ns.FrEn("vendu par ", "sold by ") or ns.FrEn("sur ", "on ")) .. name
end
-- Petit mot après la source d'un objet : « vu par toi », ou « vu aussi sur Untel » ; "" tant qu'on ne l'a pas vu
function ns.CheckText(id)
  if not on() then return "" end
  local st, kind, x = ns.CheckOf(id)
  if st == "ok" then return " · |cff40ff40" .. ns.FrEn("vu par toi", "seen by you") .. "|r" end
  if st == "other" then return " · |cffffd100" .. ns.FrEn("vu aussi ", "also seen ") .. whereText(kind, x) .. "|r" end
  return ""
end
-- Version du jeu dont viennent les données : la plus récente de celles écrites dans les fichiers de données
function ns.DataBuild()
  local best, bestN
  for _, v in ipairs({ ns.ITEM_EFFECTS_BUILD or false, tostring(ns.WEIGHTS_SOURCE):match("build ([%d%.]+)") or false }) do
    local n = ns.isStr(v) and tonumber(v:match("(%d+)$"))
    if n and (not bestN or n > bestN) then best, bestN = v, n end
  end
  return best
end
-- D'où vient ce que FORGEVER dit de cet objet, et ce que tu en as vu (fiche d'un objet)
function ns.ProofText(id)
  local d = ns.DBItem(id)
  if not d then return nil end
  local t, _, b = ns.ParseSource(d.src)
  -- (la version la plus récente relue : celle des objets, pas celle des poids ; 24/12/2026, 71542 affiché pour 71619)
  local out = { ns.FrEn("Fichiers du jeu, version ", "Game files, version ") .. (ns.DataBuild() or "?") }
  if ns.BisReason and ns:BisReason(id) and ns.BIS_SOURCES_READ then
    out[#out + 1] = ns.FrEn("Classement : guides relus le ", "Ranking: guides checked on ") .. ns.ShortDate(ns.BIS_SOURCES_READ)
  end
  local st, kind, x = ns.CheckOf(id)
  if st == "ok" then out[#out + 1] = "|cff40ff40" .. ns.FrEn("Confirmé en jeu par toi", "Confirmed in game by you") .. "|r"
  elseif st == "other" then out[#out + 1] = "|cffffd100" .. ns.FrEn("Tu l'as vu aussi ", "You also saw it ") .. whereText(kind, x) .. "|r"
  elseif t == "" or (t == "d" and b == "-1") then out[#out + 1] = "|cffffd100" .. ns.FrEn("À confirmer en jeu", "To be confirmed in game") .. "|r"
  end
  return table.concat(out, "\n")
end
-- « 2026-12-22 » → « 22/12/2026 » (interface en anglais : inchangé)
function ns.ShortDate(iso)
  local y, m, d = tostring(iso or ""):match("^(%d+)%-(%d+)%-(%d+)$")
  if not y then return tostring(iso or "?") end
  return ns.FrEn(d .. "/" .. m .. "/" .. y, iso)
end

-- Différences à relire, en lignes de texte (rapport à copier) ; puis combien de choses confirmées
function ns.CheckReport()
  local c, out, good = ns.db and ns.db.checked, {}, 0
  if type(c) ~= "table" then return out, 0 end
  local seen, ids = {}, {}
  for _, k in ipairs({ "loot", "vendor", "quest" }) do
    for id in pairs(c[k] or {}) do if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local st, kind, x = ns.CheckOf(id)
    local d = ns.DBItem(id)
    if st == "ok" then
      good = good + 1
      -- (nous ne connaissions pas son boss : à ajouter)
      if d.src:find("^d:%d+:%-1") then out[#out + 1] = string.format("item %d · %s · boss %d %s", id, d.src, x and x.npc or 0, ns.NpcName(x and x.npc) or "") end
    elseif st then out[#out + 1] = string.format("item %d · %s · %s %d %s", id, d.src ~= "" and d.src or "-", kind, x, kind ~= "quest" and ns.NpcName(x) or "") end
  end
  for id, v in pairs(c.item or {}) do
    local d = ns.DBItem(id)
    if d then out[#out + 1] = string.format("item %d · iLvl|req %s|%s · %s", id, tostring(d.ilvl), tostring(d.req or 0), tostring(v)) end
  end
  for k, v in pairs(type(c.variants) == "table" and c.variants.bad or {}) do
    out[#out + 1] = string.format("variant %s · calc/jeu %s", tostring(k), tostring(v))
  end
  for npc, e in pairs(c.beast or {}) do
    out[#out + 1] = string.format("beast %s · %s (%s) %s-%s · %s", tostring(npc), tostring(e.name or "?"), tostring(e.fam), tostring(e.lo), tostring(e.hi),
      e.map and string.format("%d:%.1f,%.1f", e.map, e.x, e.y) or "?")
  end
  return out, good
end

---------------------------------------------------------------------------
-- Mesures : temps d'ouverture des pages (mémoire seulement)
---------------------------------------------------------------------------
local pages = {}
function ns._PageTime(page, ms)
  if not (ns.isNum(ms) and ns.isStr(page)) then return end
  local p = pages[page] or { n = 0, sum = 0, max = 0 }
  pages[page] = p
  p.n, p.sum, p.max = p.n + 1, p.sum + ms, math.max(p.max, ms)
end
-- Une ligne : démarrage, mémoire, pages les plus lentes
function ns.SpeedText()
  local out = {}
  if ns._loadMs then out[1] = string.format(ns.FrEn("chargement %.0f ms", "loading %.0f ms"), ns._loadMs) end
  if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
    pcall(UpdateAddOnMemoryUsage)
    local ok, kb = pcall(GetAddOnMemoryUsage, "FORGEVER")
    if ok and ns.isNum(kb) and kb > 0 then out[#out + 1] = string.format(ns.FrEn("mémoire %.0f Mo", "memory %.0f MB"), kb / 1024) end
  end
  local l = {}
  for k, p in pairs(pages) do l[#l + 1] = { k = k, p = p } end
  table.sort(l, function(a, b) return a.p.max > b.p.max end)
  for i = 1, math.min(5, #l) do out[#out + 1] = string.format("%s %.0f ms (×%d)", l[i].k, l[i].p.max, l[i].p.n) end
  return table.concat(out, " · ")
end

-- Ce que « Signaler un problème » ajoute au rapport
function ns.CheckReportText()
  local out = {}
  local speed = ns.SpeedText()
  if speed ~= "" then out[#out + 1] = ns.FrEn("Vitesse : ", "Speed: ") .. speed end
  local list, good = ns.CheckReport()
  if on() or #list > 0 then
    out[#out + 1] = string.format(ns.FrEn("Comparé au jeu : %d confirmés, %d à relire", "Checked against the game: %d confirmed, %d to review"), good, #list)
    for i = 1, math.min(MAX_DIFF, #list) do out[#out + 1] = "   " .. list[i] end
  end
  return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- « Pourquoi cet objet ? » : une phrase, d'après les stats qui comptent le plus pour la spé
---------------------------------------------------------------------------
-- Points de score par stat : ce que l'objet apporte de plus que la pièce qu'il remplace
local function statGains(id)
  local link = "wfo:" .. id
  local new = ns:GetItemStatTable(link)
  local _, _, where = ns:CompareToEquipped(link)
  if not (type(new) == "table" and ns.isStr(where)) then return nil end
  local old = {}
  for slot, name in pairs(ns.SLOT_NAMES) do
    if name == where or (where == "deux mains" and (slot == 16 or slot == 17)) then
      for k, v in pairs(ns:GetItemStatTable(ns:Equipped().links[slot]) or {}) do if ns.isNum(v) then old[k] = (old[k] or 0) + v end end
    end
  end
  local w, _, key = nil, ns:GetProfile()
  w = ns:GetWeights(key)
  local out = {}
  for k, v in pairs(new) do
    local weight, more = w[k] or 0, ns.isNum(v) and v - (old[k] or 0) or 0
    if weight > 0 and more > 0 and k ~= "SPEED" then
      if ns.PERCENT_STATS[k] then weight = weight / ns:RatingPerPercent(k) end
      out[#out + 1] = { k = k, v = more, s = more * weight }
    end
  end
  table.sort(out, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.k < b.k end)
  return out
end
local function statText(x)
  local label = ns.Tr(ns.STAT_LABELS[x.k] or x.k)
  if ns.PERCENT_STATS[x.k] then
    label = label:gsub("%s*%(.-%)", "")
    return ns.Dec(string.format("+%.1f %% %s", x.v / ns:RatingPerPercent(x.k), label))
  end
  return ns.Dec(string.format(x.v % 1 == 0 and "+%d %s" or "+%.1f %s", x.v, label))
end
function ns.WhyText(id)
  local d = ns.DBItem(id)
  if not (d and ns:CanWear(d)) then return nil end
  local okD, diff = pcall(ns.UpgradeGain, ns, "wfo:" .. id)
  if not (okD and ns.isNum(diff) and diff > 0.05) then return nil end
  local why = ns:BisReason(id)
  local ok, list = pcall(statGains, id)
  local parts = {}
  for i = 1, ok and list and math.min(3, #list) or 0 do parts[i] = statText(list[i]) end
  if #parts > 0 then
    local last = table.remove(parts)
    local s = #parts > 0 and (table.concat(parts, ", ") .. ns.FrEn(" et ", " and ") .. last) or last
    s = ns.FrEn("Il t'apporte surtout ", "It mainly brings you ") .. s .. "."
    return why and (s .. "\n" .. ns.FrEn("Conseillé : ", "Recommended: ") .. ns.Tr(why) .. ".") or s
  end
  return why and (ns.FrEn("Conseillé : ", "Recommended: ") .. ns.Tr(why) .. ".") or nil
end
