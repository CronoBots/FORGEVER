-- FORGEVER — Mon personnage : page « Réputations » (Persos › Réputations). Toutes les factions de WoW Forever
-- (ReputationsData.lua), ton rang dans chacune, leurs intendants (un clic pose un repère) et ce qu'ils vendent à chaque
-- rang : équipement, recettes, le reste. Noms des factions, des PNJ et des objets : ceux du jeu.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local RANK = { "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }
ns.REP_RANKS = RANK -- (aussi pour le plan du jour, à l'accueil)
local KINDS = { { false, "Toutes" }, { "g", "Équipement" }, { "r", "Recettes" }, { "o", "Autres" } }
local KIND_LABEL = { g = "équipement", r = "recette", o = "autre" }

local function mapName(map) return ns.MapNameOrNil(map) end -- (Commun.lua)
ns._RepMapName = mapName

-- Ton rang dans une faction (1 haï … 8 exalté), son nom dans le jeu, et la progression dans le rang
function ns:RepStatus(f)
  local st, name, cur, max
  if ns._FactionProgress then st, name, cur, max = ns._FactionProgress(f.id) end
  if not ns.isStr(name) then name = ns.FactionName and ns.FactionName(f.id) end
  return st, ns.isStr(name) and name or f.en, cur, max
end

-- Toutes les factions : celles qui ont un intendant (ReputationsData.lua), puis celles que seul le guide connaît
-- (ReputationsGuideData.lua : les capitales et les autres réputations du jeu, 26/12/2026), sans intendant ni récompense
local merged
local function allFactions()
  if merged then return merged end
  merged = {}
  local seen, ids = {}, {}
  for _, f in ipairs(ns.REP_CATALOG or {}) do merged[#merged + 1] = f; seen[f.id] = true end
  for id in pairs(ns.REP_GUIDE or {}) do if not seen[id] then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do merged[#merged + 1] = { id = id, en = ns.REP_GUIDE[id].en, side = ns.REP_GUIDE[id].side, v = {}, i = {} } end
  return merged
end
ns._RepFactions = allFactions -- (tests)
-- Factions à montrer : ton camp, ce qui est dans Forever (ou aussi ce qui arrive), avec au moins une récompense du genre choisi
function ns:RepCatalog(kind, soon)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local out = {}
  for _, f in ipairs(allFactions()) do
    -- (le camp : celui de l'intendant, sinon celui que dit la table des factions du jeu)
    local side = f.side or (ns.REP_GUIDE and ns.REP_GUIDE[f.id] and ns.REP_GUIDE[f.id].side)
    local ok = (soon or f.st ~= 0) and (not side or not fac or side == fac)
    -- (le jeu a le dernier mot : une faction que tu as déjà montée se montre, quoi qu'en dise la table)
    if not ok and (soon or f.st ~= 0) and ns._FactionProgress then
      local st, _, cur = ns._FactionProgress(f.id)
      ok = ns.isNum(st) and (st ~= 4 or (ns.isNum(cur) and cur > 0)) or false
    end
    if ok and kind then
      ok = false
      for _, it in ipairs(f.i) do if it[3] == kind then ok = true; break end end
    end
    if ok then out[#out + 1] = f end
  end
  return out
end

-- Une icône par faction (images du jeu) : la reconnaître sans lire
local FACTION_ICON = { [529] = "INV_Jewelry_Talisman_07", [2586] = "INV_Misc_Coin_02", [21] = "INV_Drink_04", [609] = "Spell_Nature_ResistNature", [2798] = "Ability_Mount_Raptor",
  [510] = "INV_BannerPVP_01", [509] = "INV_BannerPVP_02", [2587] = "INV_Crate_01", [2787] = "Spell_Nature_EarthShock", [577] = "Spell_Frost_FrostBolt02",
  [729] = "INV_Jewelry_FrostwolfTrinket_05", [730] = "INV_Jewelry_StormPikeTrinket_05", [369] = "INV_Misc_Gear_01", [2765] = "Ability_Racial_BearForm", [2740] = "Spell_Holy_MagicalSentry",
  [2758] = "Ability_Druid_CatForm", [2827] = "INV_Misc_Bomb_05", [470] = "INV_Misc_Coin_17", [890] = "INV_Weapon_Bow_11", [2799] = "INV_Shield_05", [59] = "Trade_BlackSmithing",
  [576] = "INV_Misc_MonsterClaw_04", [889] = "Ability_Warrior_WarCry", [2819] = "INV_Misc_Eye_01", [910] = "INV_Misc_Head_Dragon_Bronze", [749] = "Spell_Frost_SummonWaterElemental", [270] = "INV_Misc_Idol_03",
  -- (capitales : le don de leur peuple)
  [76] = "Racial_Orc_BerserkerStrength", [81] = "Ability_WarStomp", [68] = "Spell_Shadow_RaiseDead", [530] = "Racial_Troll_Berserk",
  [72] = "Spell_Nature_Sleep", [47] = "Spell_Shadow_UnholyStrength", [54] = "Ability_Rogue_Trip", [69] = "Ability_Ambush",
  [87] = "INV_Helmet_66", [909] = "INV_Misc_Ticket_Tarot_Madness", [809] = "INV_Misc_Book_11", [349] = "Ability_Stealth", [471] = "Ability_Mount_Gryphon_01",
  [589] = "Ability_Mount_PinkTiger", [630] = "Ability_Mount_Raptor", [92] = "INV_Misc_Head_Centaur_01", [93] = "INV_Misc_Head_Centaur_01", [169] = "INV_Misc_Coin_02" }
local function factionIcon(id) return "Interface\\Icons\\" .. (FACTION_ICON[id] or "INV_Misc_Note_02") end
ns._FactionIcon = factionIcon -- (tests)

-- Comment monter une réputation (ReputationsGuideData.lua) --------------------------------------------------------
-- Genres de quêtes qui ne sont pas un lieu
local REP_KIND = { Crafting = { "l'artisanat", "crafting" }, Seasonal = { "les fêtes de saison", "seasonal events" }, Legendary = { "les quêtes légendaires", "legendary quests" },
  Blacksmithing = { "la forge", "blacksmithing" }, Leatherworking = { "le travail du cuir", "leatherworking" }, Tailoring = { "la couture", "tailoring" },
  Engineering = { "l'ingénierie", "engineering" }, Alchemy = { "l'alchimie", "alchemy" }, Enchanting = { "l'enchantement", "enchanting" },
  Cooking = { "la cuisine", "cooking" }, Fishing = { "la pêche", "fishing" }, ["First Aid"] = { "le secourisme", "first aid" },
  Herbalism = { "l'herboristerie", "herbalism" }, Mining = { "le minage", "mining" }, Skinning = { "le dépeçage", "skinning" },
  ["Darkmoon Faire"] = { "la foire de Sombrelune", "the Darkmoon Faire" }, ["Nightmare Incursions"] = { "les incursions du Cauchemar", "Nightmare incursions" },
  ["Blackrock Eruption"] = { "l'éruption de Rochenoire", "the Blackrock eruption" } }
ns._REP_KIND = REP_KIND -- (tests : chaque genre du guide a son texte)
-- Où sont les quêtes d'une faction : un numéro de carte, « i:donjon », « c:CLASSE » ou « k:genre »
local function placeName(z)
  if ns.isNum(z) then return mapName(z) end
  local kind, v = tostring(z):match("^(%a):(.+)$")
  if kind == "i" then
    local ok, n = pcall(ns.ZoneName, tonumber(v))
    return ok and ns.isStr(n) and n or nil
  elseif kind == "c" then
    local n = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[v]
    return ns.isStr(n) and string.format(ns.FrEn("les quêtes de %s", "%s quests"), n) or nil
  elseif kind == "k" then
    return REP_KIND[v] and ns.FrEn(REP_KIND[v][1], REP_KIND[v][2]) or nil
  end
end
ns._RepPlace = placeName -- (tests)
-- Jusqu'où des monstres donnent de la réputation : « jusqu'à Révéré » (cap : dernier rang où ils en donnent encore)
local function untilRank(cap)
  return string.format(ns.FrEn("jusqu'à %s", "until %s"), ns.Tr(RANK[math.min(8, cap + 1)] or "?"))
end
local QUEST_ICON, KILL_ICON = "Interface\\Icons\\INV_Misc_Book_08", "Interface\\Icons\\Ability_DualWield"
local DONE_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
-- En un mot, sur la ligne d'une faction sans intendant : par quoi elle se monte
local function guideWord(g)
  local t = {}
  if g.n then t[#t + 1] = ns.N(g.n, ns.FrEn("quête", "quest"), ns.FrEn("quêtes", "quests")) end
  if g.t then t[#t + 1] = ns.FrEn("des objets à apporter", "items to hand in") end
  if g.k then t[#t + 1] = ns.FrEn("des monstres à tuer", "monsters to kill") end
  return table.concat(t, " · ")
end
-- Quête déjà rendue par ce personnage, d'après le jeu (« l'addon doit savoir si c'est déjà fait », 26/12/2026). Une
-- quête « à refaire » n'est jamais marquée par le jeu : elle reste proposée.
local function questDone(id)
  local C = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  if C then local ok, v = pcall(C, id); if ok and v then return true end end
  if IsQuestFlaggedCompleted then local ok, v = pcall(IsQuestFlaggedCompleted, id); if ok and v then return true end end
  return false
end
local GREY = { 0.62, 0.62, 0.62 }

---------------------------------------------------------------------------
-- Suivre une quête de réputation (26/12/2026 : « sélectionner une quête de réputation pour la suivre et montrer la
-- direction et le chemin pour s'y rendre afin de la lancer / valider »). Une seule à la fois, par personnage, choisie
-- d'un clic dans la liste. Le repère du jeu va là où est la prochaine étape — celui qui la donne, puis celui qui la
-- reprend quand ses objectifs sont remplis — et la flèche à l'écran (ConfortFleche.lua), si elle est allumée, y mène
-- par les vols et les chemins. Entre les deux, le journal du jeu montre les objectifs : le repère est retiré.
-- ns.db.repFollow[personnage] = { q = quête, f = faction, way = repère posé par nous }
---------------------------------------------------------------------------
local function followed()
  local all = ns.db and ns.db.repFollow
  local st = type(all) == "table" and all[ns.charKey]
  return type(st) == "table" and ns.isNum(st.q) and st or nil
end
-- Où trouver un PNJ de quête. Certains sont dans plusieurs zones (le technicien des fêtes : six, dont des capitales
-- des deux camps) et nos données n'en gardaient qu'une — « je suis Horde et j'ai une quête Alliance ? », 26/12/2026 :
-- le « ! » était posé à Hurlevent. On garde ses places de ton camp ; à défaut les neutres ; jamais celles d'en face.
local SIDE_MAPS = { -- (capitales et zones de départ)
  [1429] = "Alliance", [1426] = "Alliance", [1438] = "Alliance", [1453] = "Alliance", [1455] = "Alliance", [1457] = "Alliance",
  [1411] = "Horde", [1412] = "Horde", [1420] = "Horde", [1454] = "Horde", [1456] = "Horde", [1458] = "Horde",
}
function ns.RepNpcPlaces(id)
  local okW, w = pcall(function() return ns.RecipeNpc and ns.RecipeNpc(id) end)
  if not (okW and type(w) == "table") then return {}, nil end
  local all = {}
  if ns.isNum(w.map) and ns.isNum(w.x) and ns.isNum(w.y) and w.x > 0 then all[1] = { area = w.area, map = w.map, x = w.x, y = w.y, place = w.place } end
  local more = ns.REP_NPC_ALSO and ns.REP_NPC_ALSO[tonumber(id)]
  if ns.isStr(more) then
    for area, map, x, y in more:gmatch("(%d+),(%d+),([%d.]+),([%d.]+)") do
      all[#all + 1] = { area = tonumber(area), map = tonumber(map), x = tonumber(x), y = tonumber(y) }
    end
  end
  local okF, mine = pcall(function() return UnitFactionGroup and UnitFactionGroup("player") end)
  mine = okF and ns.isStr(mine) and mine or nil
  local okM, here = pcall(function() return C_Map.GetBestMapForUnit("player") end)
  here = okM and here or nil
  local own, neutral = {}, {}
  for _, p in ipairs(all) do
    local side = SIDE_MAPS[p.map]
    if not side or not mine then neutral[#neutral + 1] = p
    elseif side == mine then own[#own + 1] = p end
  end
  local keep = #own > 0 and own or neutral
  -- (la zone où tu es d'abord)
  for i, p in ipairs(keep) do if p.map == here and i > 1 then table.remove(keep, i); table.insert(keep, 1, p) break end end
  for _, p in ipairs(keep) do
    if not p.place then
      local okP, name = pcall(mapName, p.map)
      p.place = okP and ns.isStr(name) and name or nil
    end
  end
  return keep, w
end
-- Le PNJ avec sa meilleure place (aucune de permise : son nom seul, sans place)
function ns.RepNpc(id)
  local places, w = ns.RepNpcPlaces(id)
  if not w then return nil end
  local p = places[1]
  if p and p.map == w.map and p.x == w.x then return w end
  local copy = {}
  for k, v in pairs(w) do copy[k] = v end
  copy.area, copy.map, copy.x, copy.y, copy.place = p and p.area, p and p.map, p and p.x, p and p.y, p and p.place
  return copy
end
local function npcSpot(npc)
  local ok, who = pcall(function() return npc and ns.RepNpc(npc) end)
  return ok and type(who) == "table" and who or nil
end
local function logAsk(name, quest)
  local fn = C_QuestLog and C_QuestLog[name]
  if type(fn) ~= "function" then return false end
  local ok, v = pcall(fn, quest)
  return ok and v and true or false
end
-- Où en est une quête : "done" (rendue), "turn" (objectifs remplis : à rendre), "do" (dans ton journal, en cours),
-- "take" (à prendre) ; et le PNJ de l'étape, quand on sait où il est
local function questStep(quest)
  if questDone(quest) then return "done" end
  if logAsk("IsOnQuest", quest) then
    if logAsk("ReadyForTurnIn", quest) or logAsk("IsComplete", quest) then return "turn", npcSpot(ns.REP_TURN and ns.REP_TURN[quest]) end
    return "do"
  end
  return "take", npcSpot(ns.REP_START and ns.REP_START[quest])
end
ns._RepQuestStep = questStep -- (tests)
local function clearWay(st)
  if st and st.way and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  if st then st.way = nil end
end
-- Met le repère sur l'étape du moment ; rend l'étape et son PNJ. Une quête rendue n'est plus suivie.
function ns.RepFollowStep()
  local st = followed()
  if not st then return nil end
  local step, who = questStep(st.q)
  if step == "done" then
    clearWay(st)
    ns.db.repFollow[ns.charKey] = nil
    return "done"
  end
  if st.step == step and (st.way or step == "do") then return step, who end -- (rien de neuf : le repère reste où il est)
  st.step = step
  if who and ns.isNum(who.x) and who.x > 0 and step ~= "do" then
    st.way = ns.GoTo(who.map, who.x, who.y, who.name) and true or nil
  else clearWay(st) end
  return step, who
end
-- Suit cette quête (ou cesse de la suivre si c'est déjà elle) ; rend l'étape, ou nil quand on ne suit plus rien
function ns.RepFollow(quest, faction)
  quest = tonumber(quest)
  if not (quest and ns.db and ns.charKey) then return nil end
  local st = followed()
  if st then clearWay(st) end
  ns.db.repFollow = type(ns.db.repFollow) == "table" and ns.db.repFollow or {}
  if st and st.q == quest then ns.db.repFollow[ns.charKey] = nil return nil end
  ns.db.repFollow[ns.charKey] = { q = quest, f = faction }
  return ns.RepFollowStep()
end
function ns.RepFollowed() local st = followed(); return st and st.q or nil, st and st.f or nil end
do
  -- Quête prise, avancée, rendue ou abandonnée : le repère passe à l'étape suivante, sans rien dire à l'écran
  local fr = CreateFrame("Frame")
  -- (à l'entrée en jeu : le repère de la dernière fois n'est plus là, il est reposé)
  for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }) do pcall(fr.RegisterEvent, fr, e) end
  fr:SetScript("OnEvent", function(_, event)
    local st = followed()
    if not st then return end
    local before = st.step
    if event == "PLAYER_ENTERING_WORLD" then st.step, st.way = nil, nil end
    local ok, step = pcall(ns.RepFollowStep)
    if ok and step ~= before and ns.RefreshHubSoon then ns:RefreshHubSoon("reps") end
  end)
end

---------------------------------------------------------------------------
-- Cette quête se prend-elle maintenant ? (26/12/2026 : « il faut être sûr que les quêtes sont bien disponibles, dans
-- cette version du jeu, par rapport à l'avancement du joueur, afin de ne pas l'amener là où l'on n'a rien à prendre »)
-- Deux sources, la plus sûre d'abord : les conditions des quêtes de Forever que connaît le module Quêtes (niveau, camp,
-- race, classe, quêtes d'avant, quêtes qui la ferment : celles qui placent les « ! » sur la carte) ; à défaut, celles
-- de Classic dans nos données (niveau demandé, quête d'avant). Ni l'une ni l'autre : « unknown », on n'y envoie pas.
-- Rend "ok", "level" (+ niveau), "before" (+ quête d'avant, si on la connaît), "never", "unknown".
---------------------------------------------------------------------------
local function libQuest(id)
  local L = ns._QuestLib
  return L and L.questInfo and L.questInfo(id)
end
local function questWhen(id, minLevel, prev)
  if logAsk("IsOnQuest", id) then return "ok" end
  local L, info = ns._QuestLib, libQuest(id)
  if info then
    local okA, yes = pcall(L.available, info, true)
    if okA and yes then return "ok" end
    local okW, why = pcall(L.whyNot, info)
    if not okW then return "unknown" end
    if why == "level" then return "level", info.req end
    if why == "before" then
      for _, p in ipairs(info.all or {}) do if not questDone(p) then return "before", p end end
      return "before", info.one and info.one[1] or nil
    end
    return "never"
  end
  minLevel, prev = tonumber(minLevel) or -1, tonumber(prev) or 0
  if minLevel < 0 then return "unknown" end
  if (UnitLevel("player") or 0) < minLevel then return "level", minLevel end
  if prev > 0 and not questDone(prev) then return "before", prev end
  if prev < 0 and not logAsk("IsOnQuest", -prev) and not questDone(-prev) then return "before", -prev end
  return "ok"
end
ns._RepQuestWhen = questWhen -- (tests)
local WHEN_ORDER = { ok = 1, level = 2, before = 2, unknown = 3 }

-- Une quête est-elle pour ton personnage ? (0 : tout le monde ; 1 Alliance, 2 Horde ; + 4 × les classes demandées)
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local function forMe(flag, place)
  flag = tonumber(flag) or 0
  -- (rangée dans « les quêtes de Druide » : pas pour un chasseur, même quand la quête ne dit pas sa classe)
  local own = ns.isStr(place) and place:match("^c:(%u+)$")
  if own then local _, mine = UnitClass("player"); if mine and mine ~= own then return false end end
  local side, classes = flag % 4, math.floor(flag / 4)
  if side ~= 0 then
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if (fac == "Alliance" and side == 2) or (fac == "Horde" and side == 1) then return false end
  end
  if classes > 0 then
    local _, token = UnitClass("player")
    local bit = CLASS_BIT[token]
    if bit and math.floor(classes / bit) % 2 == 0 then return false end
  end
  return true
end
-- Les lignes « Comment la monter » d'une faction ouverte : ses quêtes et où elles sont, ce qu'on peut apporter (un
-- clic place le repère là où on le rend, quand le module Quêtes le sait), les monstres qui en donnent. st : ton rang.
-- Les points qu'il reste jusqu'à Exalté : la fin du rang en cours, puis les rangs entiers suivants (règle du jeu)
local RANK_SIZE = { 36000, 3000, 3000, 3000, 6000, 12000, 21000 }
local function toExalted(st, cur, max)
  if not (ns.isNum(st) and st >= 1 and st < 8 and ns.isNum(cur) and ns.isNum(max) and max > 0) then return nil end
  local left = math.max(0, max - cur)
  for r = st + 1, 7 do left = left + RANK_SIZE[r] end
  return left
end
ns._RepToExalted = toExalted -- (tests)
-- Qui a une quête pour toi dans cette réputation, maintenant (réputation suivie, ReputationSuivie.lua) : les quêtes
-- de la liste « à prendre maintenant » et les apports qu'il te reste. Rend { [pnj] = { { quête, points }… } } et combien.
local function repGivers(fid)
  local g = ns.REP_GUIDE and ns.REP_GUIDE[fid]
  local out, n = {}, 0
  if not g then return out, 0 end
  local L = ns._QuestLib
  if L and L.refresh then pcall(L.refresh) end
  local function add(npc, quest, pts)
    if not npc then return end
    -- (PNJ connu mais seulement en face : pas un donneur pour toi)
    local okP, places, known = pcall(ns.RepNpcPlaces, npc)
    if okP and known and #places == 0 and ns.isNum(known.map) then return end
    if not out[npc] then out[npc] = {}; n = n + 1 end
    table.insert(out[npc], { quest, pts })
  end
  local q, flags, handIn = g.q or {}, {}, {}
  for _, t in ipairs(g.t or {}) do handIn[t[1]] = true end
  for i = 1, #q, 6 do
    local quest = q[i]
    flags[quest] = { q[i + 3], q[i + 2] }
    if not handIn[quest] and forMe(q[i + 3], q[i + 2]) and not questDone(quest) and not logAsk("IsOnQuest", quest) then
      local okT, title = pcall(function() return ns.QuestTitle and ns.QuestTitle(quest) end)
      local named = okT and ns.isStr(title) and title ~= "" and not title:find("^Quête n°") and not title:find("^Quest #")
      local okW, when = pcall(questWhen, quest, q[i + 4], q[i + 5])
      if named and okW and when == "ok" then add(ns.REP_START and ns.REP_START[quest], quest, q[i + 1]) end
    end
  end
  for _, t in ipairs(g.t or {}) do
    local quest, fl = t[1], flags[t[1]]
    -- (un apport ne se propose chez le PNJ que si tu as ce qu'il demande dans tes sacs — « pas de quête chez
    -- Jangdor ? », 26/12/2026 : il était marqué pour la peau de yéti, sans la peau il n'a rien à donner)
    local have = true
    for i = 4, #t, 2 do
      local okC, c = pcall(function() return ns:OwnedCount(t[i], true) end)
      if not (okC and ns.isNum(c) and c >= (tonumber(t[i + 1]) or 1)) then have = false break end
    end
    if have and not questDone(quest) and (not fl or forMe(fl[1], fl[2])) then
      add(ns.REP_TURN and ns.REP_TURN[quest] or ns.REP_START and ns.REP_START[quest], quest, t[2])
    end
  end
  return out, n
end
ns._RepGivers = repGivers

-- La barre de réputation du jeu, à côté de la barre d'expérience (26/12/2026, capture de la fenêtre Réputation du
-- jeu : « il faut pouvoir activer/désactiver ceci de mon addon »). C'est le réglage du jeu lui-même, une faction à la
-- fois : la ligne dit s'il est sur cette faction, un clic l'y met ou l'enlève.
local function watchedBar()
  local fn = C_Reputation and C_Reputation.GetWatchedFactionData
  if type(fn) ~= "function" then return nil end
  local ok, d = pcall(fn)
  return ok and type(d) == "table" and tonumber(d.factionID) or 0
end
ns._RepBar = watchedBar -- (tests)
-- Les meilleures façons de la monter jusqu'au rang suivant, pour l'objectif suivi (ButsSortes.lua) : ce qui se rend
-- autant qu'on veut, le plus avancé d'abord, puis les monstres qui en donnent encore à ton rang. Chaque étape a son lieu :
-- là où trouver l'objet, ou là où le rendre dès que tu as de quoi faire un échange.
local function turnSpot(quest)
  local npc = ns.REP_TURN and ns.REP_TURN[quest]
  local ok, who = pcall(function() return npc and ns.RepNpc(npc) end)
  if ok and type(who) == "table" and ns.isNum(who.map) and ns.isNum(who.x) and who.x > 0 then return { map = who.map, x = who.x, y = who.y, label = who.name } end
  local okQ, q = pcall(function() return ns.QuestTurnIn and ns.QuestTurnIn(quest) end)
  if okQ and type(q) == "table" and ns.isNum(q.x) and q.x > 0 then return { map = q.map, x = q.x, y = q.y, label = ns.isStr(q.name) and q.name or nil } end
end
-- Les objets qui ne se rendent qu'une fois pour cette réputation, pas encore rendus : { item, n, pts, have, at }
function ns.RepTurnIns(fid)
  local g, out, flags = ns.REP_GUIDE and ns.REP_GUIDE[fid], {}, {}
  local q = g and g.q or {}
  for i = 1, #q, 6 do flags[q[i]] = { q[i + 3], q[i + 2] } end
  for _, t in ipairs(g and g.t or {}) do
    local fl = flags[t[1]]
    if t[3] ~= 1 and #t == 5 and not questDone(t[1]) and (not fl or forMe(fl[1], fl[2])) then
      local n = tonumber(t[5]) or 1
      out[#out + 1] = { quest = t[1], pts = t[2], item = t[4], n = n, have = (ns:OwnedCount(t[4]) or 0) >= n, at = turnSpot(t[1]) }
    end
  end
  return out
end
-- Où sont surtout ses quêtes, en mots : « Féralas, Tanaris »
function ns.RepQuestPlaces(fid)
  local g, out = ns.REP_GUIDE and ns.REP_GUIDE[fid], {}
  for i, z in ipairs(g and g.z or {}) do
    local p = i <= 3 and placeName(z[1]) or nil
    if p then out[#out + 1] = p end
  end
  return out[1] and table.concat(out, ", ") or nil
end
-- Une trouvaille rare n'est pas une façon de monter une réputation (01/01/2027, « peau de yéti parfaite : 0/202 ? ») : un
-- tour complet de la meilleure zone en rapporte moins de cinq. Proposée seulement quand tu en as une à rendre.
local function rare(id)
  local ok, z = pcall(function() return ns.FindZones and ns.FindZones(id)[1] end)
  return ok and type(z) == "table" and ns.isNum(z.score) and z.score < 5
end
function ns.RepBest(fid, st, cur, max)
  local g, G, out = ns.REP_GUIDE and ns.REP_GUIDE[fid], ns.Goals, {}
  if not (g and G and G.mat and ns.isNum(st) and st < 8) then return out end
  local left = ns.isNum(cur) and ns.isNum(max) and math.max(1, max - cur) or nil
  local flags, q = {}, g.q or {}
  for i = 1, #q, 6 do flags[q[i]] = { q[i + 3], q[i + 2] } end
  for _, t in ipairs(g.t or {}) do
    local quest, pts, fl = t[1], t[2], flags[t[1]]
    if t[3] == 1 and #t == 5 and not questDone(quest) and (not fl or forMe(fl[1], fl[2])) and ns.isNum(pts) and pts > 0
      and ((ns:OwnedCount(t[4]) or 0) >= (tonumber(t[5]) or 1) or not rare(t[4])) then
      local pack = tonumber(t[5]) or 1
      local times = left and math.ceil(left / pts) or 1
      local have, turn = ns:OwnedCount(t[4]) or 0, turnSpot(quest)
      local s = G.mat(t[4], times * pack, have)
      s.any, s.done = nil, false
      if have >= pack and turn then
        s.at, s.where, s.cost = turn, string.format(ns.FrEn("À rendre à %s, par %d", "Hand in to %s, %d at a time"), turn.label or "?", pack), nil
      end
      s.tip = string.format(ns.FrEn("+%s à chaque échange de %d. Encore %s pour le rang suivant.", "+%s for each hand-in of %d. %s more for the next rank."), ns.BigNum(pts), pack, ns.N(times, ns.FrEn("échange", "hand-in"), ns.FrEn("échanges", "hand-ins")))
        .. (s.tip and ("\n" .. s.tip) or "")
      s._k = (have >= pack and turn and 0 or s.at and 1 or 2) * 1e6 + times * pack
      out[#out + 1] = s
    end
  end
  table.sort(out, function(a, b) if a._k ~= b._k then return a._k < b._k end return (a.item or 0) < (b.item or 0) end)
  for _, k in ipairs(g.k or {}) do
    if st <= k[1] then
      local names, list = {}, {}
      for i = 3, #k do
        local n = ns.RecipeNpc and ns.RecipeNpc(k[i][1])
        if #names < 2 then names[#names + 1] = (ns.NpcName and ns.NpcName(k[i][1])) or type(n) == "table" and n.name or k[i][2] end
        if type(n) == "table" and ns.isNum(n.map) and ns.isNum(n.x) and n.x > 0 then list[#list + 1] = { map = n.map, x = n.x, y = n.y, name = n.name } end
      end
      local p = ns.NearestPlace and #list > 0 and ns.NearestPlace(list) or nil
      out[#out + 1] = { text = ns.FrEn("Tue : ", "Kill: ") .. table.concat(names, ", ") .. (k[2] > #names and "…" or ""), tip = ns.FrEn("Ils en donnent ", "They give some ") .. untilRank(k[1]) .. ".",
        where = p and G.mapName(p.map) or nil, at = p and { map = p.map, x = p.x, y = p.y, label = p.name } or nil }
    end
  end
  return out
end
-- Suivre une réputation (26/12/2026) : son blason marque ses donneurs de quêtes (ReputationSuivie.lua). Une seule à
-- la fois. La barre de réputation du jeu a sa ligne à part, éteinte tant qu'on ne la demande pas : réunies un moment
-- (« un seul clic »), elles sont séparées le jour même (« pourquoi est-ce que ça met 2 barres ? » — le jeu empile
-- sa barre de réputation sous la barre d'honneur ; « oui, sépare »).
local function followRow(rows, f)
  if not ns.RepWatch then return end
  local on = ns.RepWatched() == f.id
  local count = on and select(2, ns.RepWatchGivers()) or 0
  local sub
  if not on then sub = ns.FrEn("Un « ! » vert sur ceux qui ont une quête pour toi : au-dessus d'eux, sur la carte, dans leur infobulle", "A green \"!\" on those who have a quest for you: above them, on the map, in their tooltip")
  elseif count > 0 then
    sub = string.format(ns.FrEn(count > 1 and "%d donneurs de quêtes portent un « ! » vert : au-dessus d'eux, sur la carte, dans leur infobulle" or "%d donneur de quêtes porte un « ! » vert : au-dessus de lui, sur la carte, dans son infobulle",
      count > 1 and "%d quest givers carry a green \"!\": above them, on the map, in their tooltip" or "%d quest giver carries a green \"!\": above them, on the map, in their tooltip"), count)
  else sub = ns.FrEn("Aucun donneur de quêtes à marquer pour l'instant", "No quest giver to mark for now") end
  rows[#rows + 1] = { key = "repw:" .. f.id, indent = 24, quality = 1, rawTitle = true, icon = factionIcon(f.id),
    title = (on and "● " or "") .. ns.FrEn("Suivre cette réputation", "Follow this reputation"), titleColor = on and { 1, 0.82, 0.2 } or nil,
    sub = sub, right = "", right2 = on and ns.FrEn("Suivie", "Followed") or ns.FrEn("Suivre", "Follow"),
    tip = on and "Clic : ne plus suivre cette réputation" or "Clic : suivre cette réputation",
    onClick = function()
      local now, n = ns.RepWatch(f.id)
      local name = (ns.FactionName and ns.FactionName(f.id)) or f.en or "?"
      if now then
        ns.Notice(string.format(ns.FrEn("%s suivie : %s.", "%s followed: %s."), name,
          ns.N(n, ns.FrEn("donneur de quêtes marqué", "quest giver marked"), ns.FrEn("donneurs de quêtes marqués", "quest givers marked"))))
      else ns.Notice(string.format(ns.FrEn("%s n'est plus suivie.", "%s is no longer followed."), name)) end
      ns:ShowHub("reps")
    end }
end
-- La barre de réputation du jeu : la ligne dit si elle est sur cette faction, un clic l'y met ou la retire
local function barRow(rows, f)
  local set = C_Reputation and C_Reputation.SetWatchedFactionByID
  local now = watchedBar()
  if type(set) ~= "function" or not now then return end
  local on = now == f.id
  rows[#rows + 1] = { key = "repb:" .. f.id, indent = 24, quality = 1, rawTitle = true, icon = "Interface\\Icons\\INV_Misc_Note_02",
    title = (on and "● " or "") .. ns.FrEn("Barre de réputation du jeu", "The game's reputation bar"), titleColor = on and { 1, 0.82, 0.2 } or nil,
    sub = on and ns.FrEn("Affichée en bas de l'écran, en plus de ta barre d'expérience ou d'honneur", "Shown at the bottom of the screen, on top of your experience or honor bar")
      or ns.FrEn("Une barre de plus en bas de l'écran, avec ta barre d'expérience ou d'honneur", "One more bar at the bottom of the screen, with your experience or honor bar"),
    right = "", right2 = on and ns.FrEn("Affichée", "Shown") or ns.FrEn("Afficher", "Show"),
    tip = on and "Clic : retirer la barre de réputation" or "Clic : afficher cette réputation dans la barre du jeu",
    onClick = function()
      local ok = pcall(set, on and 0 or f.id)
      local name = (ns.FactionName and ns.FactionName(f.id)) or f.en or "?"
      if not ok then ns.Notice(ns.FrEn("Le jeu a refusé de changer la barre de réputation.", "The game refused to change the reputation bar."))
      elseif on then ns.Notice(ns.FrEn("Barre de réputation retirée.", "Reputation bar removed."))
      else ns.Notice(string.format(ns.FrEn("%s : affichée dans la barre de réputation du jeu.", "%s: shown in the game's reputation bar."), name)) end
      ns:ShowHub("reps")
    end }
end

local function guideRows(rows, f, st, cur, max)
  followRow(rows, f)
  barRow(rows, f)
  local g = ns.REP_GUIDE and ns.REP_GUIDE[f.id]
  if not g then return end
  local left = toExalted(st, cur, max)
  if g.n then
    local places = {}
    for _, z in ipairs(g.z or {}) do
      local n = placeName(z[1])
      if n and #places < 3 then places[#places + 1] = n end
    end
    -- Celles de ton camp et de ta classe (« 220 » comptait aussi celles des autres) ; combien tu en as déjà fait,
    -- d'après le jeu ; celles qu'il te reste, les plus généreuses d'abord (les apports ont leurs lignes plus bas)
    local handIn = {}
    for _, t in ipairs(g.t or {}) do handIn[t[1]] = true end
    local total, nq, todo = 0, 0, {}
    local q = g.q or {}
    for i = 1, #q, 6 do
      if forMe(q[i + 3], q[i + 2]) then
        total = total + 1
        if questDone(q[i]) then nq = nq + 1
        elseif not handIn[q[i]] then todo[#todo + 1] = { q[i], q[i + 1], q[i + 2], min = q[i + 4], prev = q[i + 5] } end
      end
    end
    if #q == 0 then total = g.n end
    local S = ns._RepsView or {}
    local open = S.quests == f.id and #todo > 0
    -- Liste ouverte : ce qui se prend maintenant d'abord, puis ce qui viendra (niveau, quête d'avant), puis ce qu'on n'a
    -- pas pu vérifier ; ce qui ne sera jamais pour toi (autre race, remplacée par une quête faite) sort de la liste
    local nNow, nLater, nUnknown = 0, 0, 0
    if open then
      local L = ns._QuestLib
      if L and L.refresh then pcall(L.refresh) end -- (ton journal et tes quêtes faites, relus une fois)
      local kept = {}
      for i, x in ipairs(todo) do
        local okW, when, more = pcall(questWhen, x[1], x.min, x.prev)
        if not okW then when, more = "unknown", nil end
        -- Le nom : celui du jeu, sinon le nôtre. Ni l'un ni l'autre (« encore des quêtes avec numéro », 26/12/2026) :
        -- le jeu ne la connaît pas, ou pas encore — elle attend parmi les « pas vérifiées » et remonte si le nom arrive
        local okT, title = pcall(function() return ns.QuestTitle and ns.QuestTitle(x[1]) end)
        x.title = okT and ns.isStr(title) and title ~= "" and not title:find("^Quête n°") and not title:find("^Quest #") and title or nil
        if not x.title and when ~= "never" then
          x.nameless = true
          if not logAsk("IsOnQuest", x[1]) then when, more = "unknown", nil end
        end
        if when ~= "never" then
          x.when, x.more, x.i = when, more, i
          kept[#kept + 1] = x
          if when == "ok" then nNow = nNow + 1 elseif when == "unknown" then nUnknown = nUnknown + 1 else nLater = nLater + 1 end
        end
      end
      table.sort(kept, function(a, b)
        if WHEN_ORDER[a.when] ~= WHEN_ORDER[b.when] then return WHEN_ORDER[a.when] < WHEN_ORDER[b.when] end
        return a.i < b.i
      end)
      total = total - (#todo - #kept)
      todo = kept
    end
    local sub = #places > 0 and (ns.FrEn("Surtout : ", "Mostly: ") .. table.concat(places, ", ")) or ""
    if open then
      local t = { string.format(ns.FrEn("%d à prendre maintenant", "%d to take now"), nNow) }
      if nLater > 0 then t[#t + 1] = string.format(ns.FrEn("%d plus tard", "%d later"), nLater) end
      if nUnknown > 0 then t[#t + 1] = string.format(ns.FrEn(nUnknown > 1 and "%d non vérifiées" or "%d non vérifiée", "%d not checked"), nUnknown) end
      sub = table.concat(t, ", ") .. " · " .. ns.FrEn("clic : replier la liste", "click: fold the list")
    elseif #todo > 0 then
      sub = sub .. (sub ~= "" and " · " or "") .. string.format(ns.FrEn(#todo > 1 and "clic : les %d qu'il te reste" or "clic : celle qu'il te reste",
        #todo > 1 and "click: the %d left for you" or "click: the one left for you"), #todo)
    end
    rows[#rows + 1] = { key = "repq:" .. f.id, indent = 24, quality = 1, rawTitle = true, icon = QUEST_ICON,
      title = (#todo > 0 and (open and "▼ " or "► ") or "")
        .. string.format(ns.FrEn(total > 1 and "%d quêtes donnent de la réputation" or "%d quête donne de la réputation", total > 1 and "%d quests give reputation" or "%d quest gives reputation"), total),
      sub = sub, right2 = "",
      right = nq > 0 and string.format(ns.FrEn(nq > 1 and "%d déjà faites" or "%d déjà faite", "%d already done"), nq) or "", rightColor = GREY,
      onClick = #todo > 0 and function() S.quests = (S.quests ~= f.id) and f.id or nil; ns:ShowHub("reps") end or nil }
    -- La liste (« une liste des quêtes qui permettent d'avoir de la réputation, le montant et où », 26/12/2026) : le
    -- nom, qui la donne et où, les points ; un clic pose le repère sur celui qui la donne
    if open then
      -- (noms pas encore donnés par le jeu : ils arrivent tout seuls, la liste se refait deux fois)
      local waiting = false
      for _, x in ipairs(todo) do if x.nameless then waiting = true break end end
      local fq = ns.RepFollowed()
      -- (celle que tu suis en tête de liste)
      for i, x in ipairs(todo) do if x[1] == fq and i > 1 then table.insert(todo, 1, table.remove(todo, i)) break end end
      -- Trois groupes, chacun sous son titre (« moyen de mieux présenter ça ? », 26/12/2026) : ce qui se prend
      -- maintenant, ouvert ; « plus tard » et « pas vérifiées », repliés tant qu'on ne clique pas dessus
      local GROUPS = {
        { "À prendre maintenant", "To take now", QUEST_ICON, "les plus généreuses d'abord", "the most generous first" },
        { "Plus tard", "Later", QUEST_ICON, "un niveau ou une autre quête d'abord", "a level or another quest first" },
        { "Pas vérifiées", "Not checked", QUEST_ICON, "pas sûr qu'elles soient dans cette version du jeu : l'addon n'y envoie pas", "not sure they are in this version of the game: the addon does not send you there" },
      }
      local counts = { nNow, nLater, nUnknown }
      S.groups = S.groupsFor == f.id and S.groups or {}
      S.groupsFor = f.id
      local lastGroup
      for _, x in ipairs(todo) do
        local gi = (x[1] == fq) and 1 or WHEN_ORDER[x.when] or 3
        if gi ~= lastGroup then
          lastGroup = gi
          local G, folded = GROUPS[gi], gi > 1 and not S.groups[gi]
          rows[#rows + 1] = { key = "repg:" .. f.id .. ":" .. gi, indent = 48, quality = 1, rawTitle = true, icon = G[3],
            title = (gi > 1 and (folded and "► " or "▼ ") or "") .. ns.FrEn(G[1], G[2]), sub = ns.FrEn(G[4], G[5]),
            titleColor = gi > 1 and GREY or { 1, 0.82, 0.2 }, right = tostring(counts[gi]), rightColor = gi > 1 and GREY or nil, right2 = "",
            onClick = gi > 1 and function() S.groups[gi] = not S.groups[gi] or nil; ns:ShowHub("reps") end or nil }
        end
        if not (gi > 1 and not S.groups[gi]) then
        local quest, pts = x[1], x[2]
        local title = x.title
        local npc = ns.REP_START and ns.REP_START[quest]
        local okN, who = pcall(function() return npc and ns.RepNpc(npc) end)
        who = okN and type(who) == "table" and who or nil
        -- (où on la prend, puis où elle se passe quand ce n'est pas au même endroit : un donjon, une autre zone)
        local okP, about = pcall(placeName, x[3] ~= 0 and x[3] or nil)
        about = okP and ns.isStr(about) and about ~= "" and about or nil
        local at = who and ns.isStr(who.place) and who.place ~= "" and who.place or nil
        local parts = {}
        if who and ns.isStr(who.name) and who.name ~= "" then
          parts[#parts + 1] = string.format(ns.FrEn("donnée par %s", "given by %s"), who.name) .. (at and (", " .. at) or "")
        elseif at then parts[#parts + 1] = at end
        if about and about ~= at then parts[#parts + 1] = about end
        -- Où elle en est, et si c'est elle que tu suis : un clic la suit (le repère va à l'étape du moment), un autre arrête
        local okS, step, stepWho = pcall(questStep, quest)
        if not okS then step, stepWho = "take", who end
        local mine = fq == quest
        -- (pas encore pour toi, ou pas vérifiée : la ligne dit pourquoi, en gris, et ne se suit pas)
        local wait = x.when ~= "ok" and x.when or nil
        if wait == "level" then
          table.insert(parts, 1, string.format(ns.FrEn("à partir du niveau %d", "from level %d"), tonumber(x.more) or 0))
        elseif wait == "before" then
          local okB, bt = pcall(function() return x.more and ns.QuestTitle and ns.QuestTitle(x.more) end)
          table.insert(parts, 1, okB and ns.isStr(bt) and bt ~= "" and string.format(ns.FrEn("d'abord : « %s »", "first: \"%s\""), bt)
            or ns.FrEn("une autre quête d'abord", "another quest first"))
        end
        if step == "turn" then
          parts = { stepWho and ns.isStr(stepWho.name) and (string.format(ns.FrEn("objectifs remplis : à rendre à %s", "objectives done: hand in to %s"), stepWho.name)
            .. (ns.isStr(stepWho.place) and (", " .. stepWho.place) or "")) or ns.FrEn("objectifs remplis : à rendre", "objectives done: hand it in") }
        elseif step == "do" then
          table.insert(parts, 1, ns.FrEn("dans ton journal, en cours", "in your log, in progress"))
        end
        local can = mine or (not wait and (step == "do" or (stepWho and ns.isNum(stepWho.x) and stepWho.x > 0)))
        rows[#rows + 1] = { key = "repl:" .. f.id .. ":" .. quest, indent = 72, quality = 1, rawTitle = true, followed = mine or nil,
          icon = QUEST_ICON,
          title = (mine and "● " or "") .. (title or string.format(ns.FrEn("Quête n° %d", "Quest #%d"), quest)), sub = table.concat(parts, " · "),
          titleColor = mine and { 1, 0.82, 0.2 } or wait and GREY or nil, when = x.when,
          right = "+" .. ns.BigNum(pts), rightColor = wait and GREY or { 0.35, 1, 0.45 }, right2 = mine and ns.FrEn("Suivie", "Followed") or can and ns.FrEn("Suivre", "Follow") or "",
          tip = mine and "Clic : ne plus la suivre" or can and "Clic : la suivre, avec le repère là où aller" or nil,
          onClick = can and function()
            local now, w = ns.RepFollow(quest, f.id)
            local name = title or ""
            if not now then ns.Notice(string.format(ns.FrEn("Tu ne suis plus « %s ».", "No longer following \"%s\"."), name))
            elseif now == "do" then ns.Notice(string.format(ns.FrEn("« %s » suivie : ses objectifs sont dans ton journal, le repère reviendra pour la rendre.", "Following \"%s\": its objectives are in your log, the pin comes back to hand it in."), name))
            else
              local arrow = ns.ConfortOn and not ns:ConfortOn("arrow")
              ns.Notice(string.format(ns.FrEn("« %s » suivie : repère sur %s.", "Following \"%s\": pin on %s."), name, w and w.name or "?")
                .. (arrow and ns.FrEn(" La flèche à l'écran s'allume dans les réglages.", " The on-screen arrow is in the settings.") or ""))
            end
            ns:ShowHub("reps")
          end or nil }
        end
      end
      S.retry = waiting and (S.retryFor == f.id and S.retry or 0) + 1 or nil
      S.retryFor = f.id
      if waiting and S.retry <= 2 and C_Timer and C_Timer.After then
        C_Timer.After(1.5, function() if hub and hub:IsShown() and hub.page == "reps" and S.quests == f.id then ns:ShowHub("reps") end end)
      end
    end
  end
  -- (ce que tu as déjà rendu ne garde pas sa ligne : une seule, grise, à la fin, dit combien et lesquels — « est-ce
  -- utile de laisser les quêtes déjà faites ? », 26/12/2026)
  local hand, gone = {}, {}
  -- (le jeu ne marque jamais « faite » une quête qui se refait : s'il la marque, elle ne se refait pas dans cette
  -- version, quoi qu'en disent nos données — « j'avais déjà rendu la quête de la peau de yéti », 26/12/2026)
  for _, t in ipairs(g.t or {}) do if questDone(t[1]) then gone[#gone + 1] = t else hand[#hand + 1] = { t } end end
  for _, h in ipairs(hand) do
    local t = h[1]
    local quest, pts, again = t[1], t[2], t[3]
    local parts = { "× " .. t[5] }
    for i = 6, #t, 2 do
      local nm = itemName(t[i])
      parts[#parts + 1] = t[i + 1] .. " × " .. (ns.isStr(nm) and nm or "?")
    end
    local sub = table.concat(parts, ", ")
    -- D'où vient l'objet (« Peau de yéti ? Où et comment ? », 26/12/2026) : butin ou marchand, le plus près d'abord
    -- (pas pour un butin de tout le monde, les étoffes : citer une créature n'aiderait pas)
    local from
    local rawW = ns.REAGENT_WHERE and ns.REAGENT_WHERE[t[4]] or ns.REP_WHERE and ns.REP_WHERE[t[4]]
    local wide = (tonumber(ns.isStr(rawW) and rawW:match("d(%d+):") or nil) or 0) > 40
    if not wide then
      local okW, lines = pcall(function() return ns.ReagentWhere and ns.ReagentWhere(t[4], 1) end)
      local l = okW and type(lines) == "table" and lines[1]
      if l and ns.isStr(l[2]) and l[2] ~= "" and not l.more then
        from = l
        sub = sub .. " · " .. (ns.isStr(l[1]) and l[1] ~= "" and (l[1] .. " : ") or "") .. l[2]
      end
    end
    -- À qui on le rend : nos données (ReputationsOuData.lua), sinon celles du module Quêtes
    local title = ns.QuestTitle and ns.QuestTitle(quest)
    local npc = ns.REP_TURN and ns.REP_TURN[quest]
    local okN, who = pcall(function() return npc and ns.RepNpc(npc) end)
    local spot = okN and type(who) == "table" and { map = who.map, x = who.x, y = who.y, name = who.name, place = who.place } or nil
    if not (spot and ns.isNum(spot.x) and spot.x > 0) then
      local q = ns.QuestTurnIn and ns.QuestTurnIn(quest)
      if q and ns.isNum(q.x) and q.x > 0 then spot = { map = q.map, x = q.x, y = q.y, name = ns.isStr(q.name) and q.name or spot and spot.name, place = spot and spot.place } end
    end
    if spot and ns.isStr(spot.name) and spot.name ~= "" then
      sub = sub .. " · " .. string.format(ns.FrEn("à rendre à %s", "hand in to %s"), spot.name) .. (ns.isStr(spot.place) and (", " .. spot.place) or "")
    elseif ns.isStr(title) and title ~= "" then sub = sub .. " · « " .. title .. " »" end
    if again == 1 then
      -- (« ce qu'il en faudrait pour être réputation maximum », 26/12/2026 : combien de fois, et combien d'objets quand
      -- la quête n'en demande qu'une sorte ; « encore n fois » dit déjà qu'elle se refait)
      if left and left > 0 and ns.isNum(pts) and pts > 0 then
        local times = math.ceil(left / pts)
        sub = sub .. " · " .. string.format(ns.FrEn("Exalté : encore %s fois", "Exalted: %s more times"), ns.BigNum(times))
        if #t == 5 and (tonumber(t[5]) or 1) > 1 then sub = sub .. string.format(ns.FrEn(", soit %s", ", that is %s"), ns.BigNum(times * t[5])) end
        -- Ce que ça coûterait à l'hôtel des ventes, au prix du moment (26/12/2026 : « combien il nous faudrait d'or pour
        -- monter exalté, en sachant qu'on doit les rendre par pack ») : des lots entiers, moins ce que tu as déjà ;
        -- rien si un des objets n'a pas de prix connu (lié, jamais vu en vente)
        local cost, have = 0, 0
        for i = 4, #t, 2 do
          local okP, unit = pcall(function() return ns:AHPrice(t[i]) end)
          local okH, own = pcall(ns.OwnedCount, ns, t[i])
          own = okH and ns.isNum(own) and own or 0
          if not (okP and ns.isNum(unit) and unit > 0) then cost = nil break end
          cost = cost + unit * math.max(0, times * (tonumber(t[i + 1]) or 1) - own)
          have = have + own
        end
        if cost and cost > 0 then
          sub = sub .. " · " .. string.format(ns.FrEn("environ %s à l'hôtel des ventes", "about %s at the auction house"), ns.MoneyShort(cost))
          if have > 0 and #t == 5 then sub = sub .. string.format(ns.FrEn(" (tu en as %s)", " (you have %s)"), ns.BigNum(have)) end
        elseif cost == 0 then
          sub = sub .. " · " .. ns.FrEn("tu as déjà tout", "you already have it all")
        end
      else
        sub = sub .. " · " .. ns.FrEn("à refaire autant que tu veux", "as often as you like")
      end
    elseif again == 0 then sub = sub .. " · " .. ns.FrEn("une seule fois", "only once") end
    -- Un clic : le repère là où on le rend quand tu as ce qu'il faut dans tes sacs, sinon là où trouver l'objet
    local turnGo = spot and ns.isNum(spot.x) and spot.x > 0
    local fromGo = from and from.way
    local have = 0
    if fromGo and turnGo then local okC, c = pcall(ns.OwnedCount, ns, t[4], true); have = okC and ns.isNum(c) and c or 0 end
    local toFrom = fromGo and not (turnGo and have >= (tonumber(t[5]) or 1))
    local go = toFrom or turnGo
    rows[#rows + 1] = { id = t[4], key = "rept:" .. f.id .. ":" .. quest, indent = 24, sub = sub, right = "+" .. ns.BigNum(pts), rightColor = { 0.35, 1, 0.45 },
      right2 = go and ns.Tr("Repère") or "",
      tip = toFrom and "Clic : un repère là où le trouver" or turnGo and "Clic : un repère là où on le rend" or nil,
      onClick = go and function()
        local w = toFrom and from.way or spot
        local label = ns.isStr(w.name) and w.name or (ns.isStr(title) and title or "")
        if ns.GoTo(w.map, w.x, w.y, label) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), label)) end
      end or nil }
  end
  if #gone > 0 then
    local names = {}
    for _, t in ipairs(gone) do local nm = itemName(t[4]); if ns.isStr(nm) and nm ~= "" then names[#names + 1] = nm end end
    rows[#rows + 1] = { key = "reptd:" .. f.id, indent = 24, quality = 1, rawTitle = true, icon = DONE_ICON, titleColor = GREY,
      title = string.format(ns.FrEn(#gone > 1 and "%d apports déjà rendus" or "%d apport déjà rendu", #gone > 1 and "%d hand-ins already done" or "%d hand-in already done"), #gone),
      sub = table.concat(names, ", "), right = "", right2 = "" }
  end
  for _, k in ipairs(g.k or {}) do
    local names = {}
    for i = 3, #k do names[#names + 1] = (ns.NpcName and ns.NpcName(k[i][1])) or k[i][2] end
    -- (déjà au-delà du rang où ils en donnent : la ligne le dit, en gris)
    local over = st and st > k[1]
    rows[#rows + 1] = { key = "repk:" .. f.id .. ":" .. k[1], indent = 24, quality = 1, rawTitle = true, icon = KILL_ICON,
      title = table.concat(names, ", ") .. (k[2] > #names and "…" or ""),
      sub = ns.N(k[2], ns.FrEn("monstre en donne", "monster gives some"), ns.FrEn("monstres en donnent", "monsters give some")) .. " · " .. untilRank(k[1]),
      titleColor = over and { 0.62, 0.62, 0.62 } or nil, right = over and ns.FrEn("plus pour toi", "no longer for you") or untilRank(k[1]),
      rightColor = { 0.62, 0.62, 0.62 }, right2 = "" }
  end
end
ns._RepGuideRows = guideRows -- (tests)

-- Choix de la page (gardés le temps de la session) : genre de récompense, à venir, faction ouverte
local S = {}
ns._RepsView = S -- (tests)
PAGE_FUNCS.reps = function()
  clearToolbar()
  hub.pageTitle:SetText("Réputations")
  hub.pageSub:SetText("Clique sur une faction : comment la monter, ses intendants et ce qu'ils vendent.")
  local kinds = {}
  for _, k in ipairs(KINDS) do kinds[#kinds + 1] = { k[1], k[2] } end
  ns._ToolChoice(1, "Récompenses", kinds, S.kind or false, function(v) S.kind = v; resetScroll(); ns:ShowHub("reps") end)
  ns._ToolCheck(2, "Avec celles à venir", S.soon, function() S.soon = not S.soon; resetScroll(); ns:ShowHub("reps") end)
    .tip = "Factions qui ne sont pas encore dans Forever"
  local q = hub.query and ns.Fold(hub.query) or ""
  local groups = { { "met", "Tes factions" }, { "new", "Pas encore rencontrées" }, { "soon", "Pas encore dans Forever" } }
  local rowsBy = { met = {}, new = {}, soon = {} }
  local entries = {}
  for _, f in ipairs(ns:RepCatalog(S.kind or nil, S.soon)) do
    local st, name, cur, max = ns:RepStatus(f)
    entries[#entries + 1] = { f = f, st = st, name = name, cur = cur, max = max }
  end
  -- Le plus haut rang d'abord, puis la plus avancée dans ce rang ; le nom départage
  table.sort(entries, function(a, b)
    local x, y = a.st or 0, b.st or 0
    if x ~= y then return x > y end
    x, y = (a.max or 0) > 0 and (a.cur or 0) / a.max or 0, (b.max or 0) > 0 and (b.cur or 0) / b.max or 0
    if x ~= y then return x > y end
    return ns.Fold(a.name) < ns.Fold(b.name)
  end)
  for _, e in ipairs(entries) do
    local f = e.f
    local vendorHit = false
    if q ~= "" then
      for _, v in ipairs(f.v) do
        local vn = ns.NpcName and ns.NpcName(v[1]) or v[5]
        if ns.Fold(vn or v[5]):find(q, 1, true) then vendorHit = true; break end
      end
    end
    if q == "" or vendorHit or ns.Fold(e.name):find(q, 1, true) then
      -- Rencontrée : un rang autre que neutre, ou des points dans le rang neutre (le jeu répond « neutre, 0 » pour les autres)
      local met = e.st and (e.st ~= 4 or (e.cur or 0) > 0)
      local g = f.st == 0 and "soon" or (met and "met" or "new")
      local rows = rowsBy[g]
      local open = S.open == f.id
      local n = 0
      for _, it in ipairs(f.i) do if not S.kind or it[3] == S.kind then n = n + 1 end end
      local rankText = e.st and ns.Tr(RANK[e.st] or "?") or ns.Tr("pas encore rencontrée")
      if e.cur and e.max then rankText = rankText .. " · " .. ns.BigNum(e.cur) .. " / " .. ns.BigNum(e.max) end
      local vnames = {}
      for _, v in ipairs(f.v) do vnames[#vnames + 1] = (ns.NpcName and ns.NpcName(v[1])) or v[5] end
      rows[#rows + 1] = { key = "rep:" .. f.id, title = (open and "▼ " or "► ") .. e.name, quality = 1,
        icon = factionIcon(f.id),
        sub = #vnames > 0 and (ns.Tr("Intendant") .. " : " .. table.concat(vnames, ", "))
          or (ns.REP_GUIDE and ns.REP_GUIDE[f.id] and guideWord(ns.REP_GUIDE[f.id])) or ns.Tr("Pas d'intendant connu"),
        right = rankText, rightColor = (e.st and e.st >= 8) and { 0.3, 1, 0.4 } or (e.st and e.st >= 5 and { 1, 0.82, 0.2 } or { 0.62, 0.62, 0.62 }),
        right2 = n > 0 and ns.N(n, ns.FrEn("récompense", "reward"), ns.FrEn("récompenses", "rewards")) or "",
        pct = met and e.cur and (e.max or 0) > 0 and e.cur / e.max * 100 or nil, barColor = (e.st or 0) >= 5 and { 1, 0.82, 0.2 } or { 0.62, 0.62, 0.62 },
        onClick = function() S.open = (S.open ~= f.id) and f.id or nil; ns:ShowHub("reps") end }
      if open then
        guideRows(rows, f, e.st, e.cur, e.max)
        for _, v in ipairs(f.v) do
          local vn = (ns.NpcName and ns.NpcName(v[1])) or v[5]
          local place = mapName(v[2])
          rows[#rows + 1] = { indent = 24, title = vn, quality = 1, icon = "Interface\\Icons\\INV_Misc_Coin_01",
            sub = place and (v[3] > 0 and string.format("%s (%.1f, %.1f)", place, v[3], v[4]) or place) or ns.Tr("Lieu pas encore connu"),
            right = v[3] > 0 and ns.Tr("Repère") or nil,
            onClick = v[3] > 0 and function()
              if ns.GoTo(v[2], v[3], v[4], vn) then ns.Notice(string.format(ns.FrEn("Repère placé : %s.", "Pin placed: %s."), vn)) end
            end or nil }
        end
        for _, it in ipairs(f.i) do
          if not S.kind or it[3] == S.kind then
            local reached = e.st and e.st >= it[2]
            local r = { id = it[1], indent = 24, sub = ns.Tr(KIND_LABEL[it[3]] or "autre"),
              right = ns.Tr(RANK[it[2]] or "?"), rightColor = reached and { 0.3, 1, 0.4 } or { 0.62, 0.62, 0.62 } }
            if it[3] == "g" and ns.UpgradeGain then
              local ok, diff, pct = pcall(ns.UpgradeGain, ns, "wfo:" .. it[1])
              if ok and diff and diff > 0.05 then r.right2 = string.format("|cff00ff00+%.0f %%|r", pct or 0) end
            end
            rows[#rows + 1] = r
          end
        end
      end
    end
  end
  local list = {}
  for _, g in ipairs(groups) do
    local rows = rowsBy[g[1]]
    if #rows > 0 then
      local nf = 0
      for _, r in ipairs(rows) do if r.key then nf = nf + 1 end end
      list[#list + 1] = { header = ns.Tr(g[2]), count = nf }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  -- La fiche : où tu en es, et les factions les plus près du rang suivant
  local met, by, near = 0, { [6] = 0, [7] = 0, [8] = 0 }, {}
  for _, e in ipairs(entries) do
    if e.f.st ~= 0 and e.st and (e.st ~= 4 or (e.cur or 0) > 0) then
      met = met + 1
      if by[e.st] then by[e.st] = by[e.st] + 1 end
      -- (faction haïe ou hostile, comme le Syndicat : « encore 4 000 avant Hostile » n'aide personne)
      if e.st >= 3 and e.st < 8 and e.cur and (e.max or 0) > 0 then near[#near + 1] = e end
    end
  end
  table.sort(near, function(a, b) local x, y = a.cur / a.max, b.cur / b.max; if x ~= y then return x > y end return a.f.id < b.f.id end)
  local rows = {}
  for i = 1, math.min(3, #near) do
    local e = near[i]
    rows[i] = { icon = factionIcon(e.f.id), title = e.name, right = string.format("%d %%", math.floor(e.cur / e.max * 100)),
      sub = string.format(ns.FrEn("encore %s avant %s", "%s to go to %s"), ns.BigNum(e.max - e.cur), ns.Tr(RANK[e.st + 1] or "?")),
      tip = "Clic : comment la monter, et ses récompenses", go = function() S.open = e.f.id; resetScroll(); ns:ShowHub("reps") end }
  end
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Note_02", over = ns.FrEn("Ta renommée", "Your standing"),
    title = by[8] > 0 and ns.N(by[8], ns.FrEn("faction exaltée", "exalted faction"), ns.FrEn("factions exaltées", "exalted factions")) or ns.N(met, ns.FrEn("faction rencontrée", "faction met"), ns.FrEn("factions rencontrées", "factions met")),
    line = string.format(ns.FrEn("%d rencontrées sur %d", "%d met out of %d"), met, #entries), pct = #entries > 0 and met / #entries * 100 or nil,
    stats = { { by[8], ns.Tr("Exalté"), by[8] > 0 and { 0.35, 1, 0.45 } or nil }, { by[7], ns.Tr("Révéré") }, { by[6], ns.Tr("Honoré") } },
    head = ns.FrEn("Au plus près du rang suivant", "Closest to the next rank"), rows = rows,
    none = ns.FrEn("Aucune réputation commencée pour l'instant : elles s'afficheront ici.", "No reputation started yet: they will show up here.") })
  showRows(list, "Aucune faction.")
end
end)
