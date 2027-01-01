-- FORGEVER — Guilde : les records pour rire (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- Le jeu compte depuis toujours tes chutes, tes noyades, tes pierres de foyer, tes câlins… (ses statistiques, les mêmes
-- que dans Hauts faits › Statistiques). Cette page (accueil de la guilde, choix « Voir ») les compare dans la guilde : pour chaque compteur, le membre qui en
-- a le plus porte un titre pour rire, donné tout seul, et chacun voit sa place.
--   * les compteurs : table Achievement du client Forever (wago.tools, produit wowf, build 1.60.1.71619), lus par
--     GetStatistic ; leur nom à l'écran est celui que le jeu donne, dans sa langue ;
--   * partagés dans ta fiche de guilde (33e champ : les valeurs dans l'ordre de FUN, séparées par un point) ;
--   * coupé au départ : rien n'est lu ni partagé. Rien n'est écrit dans la discussion.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
local KEY, CAP = "funRecords", 9999999
local FrEn = ns.FrEn

ns.ConfortDefine("guilde", "Ce que tu partages avec ta guilde", {
  { key = KEY, parent = "recordShare", label = "Tes records pour rire",
    desc = "Chutes, noyades, pierres de foyer, câlins… comptés par le jeu et comparés avec ta guilde, avec un titre pour le premier.", def = false },
}, 10)

-- L'ordre ne change jamais (c'est celui des valeurs partagées) : un nouveau compteur s'ajoute à la fin.
-- { statistique du jeu, titre du premier, nom de secours (le jeu donne le sien), icône : objet, sort ou image }
local FUN = {
  { id = 114, title = { "Testeur de gravité", "Gravity Tester" }, name = { "Morts des suites d'une chute", "Deaths from falling" }, spell = 130 },
  { id = 112, title = { "Poisson manqué", "Almost a Fish" }, name = { "Morts par noyade", "Deaths from drowning" }, spell = 131 },
  { id = 115, title = { "Bien cuit", "Well Done" }, name = { "Morts par le feu ou la lave", "Deaths from fire and lava" }, icon = "Spell_Fire_Fire" },
  { id = 113, title = { "Nageur du grand large", "Deep-Sea Swimmer" }, name = { "Morts de fatigue", "Deaths from fatigue" }, icon = "Spell_Nature_Sleep" },
  { id = 594, title = { "Chouchou de Lardeur", "Hogger's Favourite" }, name = { "Morts causées par Lardeur", "Deaths from Hogger" }, item = 1931 },
  { id = 60, title = { "Habitué du cimetière", "Graveyard Regular" }, name = { "Nombre total de morts", "Total deaths" }, icon = "INV_Misc_Bone_HumanSkull_01" },
  { id = 353, title = { "Casanier", "Homebody" }, name = { "Utilisations de la pierre de foyer", "Number of times hearthed" }, item = 6948 },
  { id = 349, title = { "Grand voyageur", "Frequent Flyer" }, name = { "Trajets aériens empruntés", "Flight paths taken" }, icon = "Ability_Mount_Wyvern_01" },
  { id = 2277, title = { "Taxi, s'il vous plaît", "Taxi, Please" }, name = { "Invocations acceptées", "Summons accepted" }, spell = 698 },
  { id = 1042, title = { "Gros câlin", "Big Hugger" }, name = { "Nombre de câlins", "Number of hugs" }, icon = "Spell_Holy_HolyBolt" },
  { id = 1066, title = { "Bon public", "Easily Amused" }, name = { "Nombre de MDR", "Total times LOL'd" }, icon = "Ability_Warrior_BattleShout" },
  { id = 1047, title = { "Consterné de service", "Chief Facepalmer" }, name = { "Utilisations de /consternant", "Total facepalms" }, spell = 118 },
  { id = 108, title = { "Terreur des lapins", "Terror of Rabbits" }, name = { "Bestioles tuées", "Critters killed" }, item = 4401 },
  { id = 1456, title = { "Pêcheur du dimanche", "Sunday Angler" }, name = { "Poissons et autres objets pêchés", "Fish and other things caught" }, item = 6256 },
  { id = 347, title = { "Bon appétit", "Big Eater" }, name = { "Denrées consommées", "Food eaten" }, icon = "INV_Misc_Food_15" },
  { id = 346, title = { "Grande soif", "Always Thirsty" }, name = { "Boissons consommées", "Beverages consumed" }, item = 159 },
  { id = 344, title = { "La momie", "The Mummy" }, name = { "Bandages utilisés", "Bandages used" }, item = 14530 },
  { id = 320, title = { "Beau joueur", "Good Loser" }, name = { "Duels perdus", "Duels lost" }, icon = "Ability_Rogue_FeignDeath" },
  { id = 1149, title = { "Indécis", "Undecided" }, name = { "Respécialisations de talents", "Talent tree respecs" }, icon = "INV_Misc_Book_11" },
  { id = 94, title = { "Plus tard, peut-être", "Maybe Later" }, name = { "Quêtes abandonnées", "Quests abandoned" }, icon = "INV_Misc_Note_01" },
}
ns.FUN_RECORDS = FUN

local function on() return ns.ConfortOn and ns:ConfortOn(KEY) end
-- Valeur d'un compteur : le jeu la donne en texte (« 1 234 », « -- » quand rien)
local function value(id)
  local get = rawget(_G, "GetStatistic")
  if type(get) ~= "function" then return 0 end
  local ok, v = pcall(get, id)
  if not ok then return 0 end
  if type(v) == "number" then return math.max(0, math.min(CAP, math.floor(v))) end
  if type(v) ~= "string" then return 0 end
  local n = tonumber((v:gsub("[^%d]", "")))
  return n and math.min(CAP, n) or 0
end
-- Nom du compteur : celui du jeu, dans sa langue ; sinon le nôtre
local function label(f)
  local get = rawget(_G, "GetAchievementInfo")
  if type(get) == "function" then
    local ok, _, name = pcall(get, f.id)
    if ok and ns.isStr(name) and name ~= "" then return name end
  end
  return FrEn(f.name[1], f.name[2])
end

-- Mes valeurs, relues au plus toutes les 30 secondes
local mine, mineAt = nil, -1e9
local function myValues(force)
  local t = GetTime and GetTime() or 0
  if force or not mine or t - mineAt > 30 then
    mine, mineAt = {}, t
    for i, f in ipairs(FUN) do mine[i] = value(f.id) end
  end
  return mine
end
-- Ce qui part dans ta fiche : « 12.0.3… » ; vide quand le réglage est coupé (la fiche chez les autres se vide aussi)
function ns.FunShare()
  if not on() then return "" end
  return table.concat(myValues(), ".")
end
-- Ce qu'on reçoit : des nombres séparés par un point, sinon rien
function ns.ParseFunShare(s)
  if not ns.isStr(s) or s == "" or #s > 400 or s:find("[^%d%.]") then return nil end
  local out = {}
  for n in s:gmatch("[^%.]+") do
    if #n > 7 or #out >= 60 then return nil end
    out[#out + 1] = tonumber(n)
  end
  return #out > 0 and out or nil
end

-- Classement d'un compteur dans la guilde : { name, class, v, me }, le plus haut d'abord ; ceux à zéro n'y sont pas
-- (sheets : les fiches déjà lues par ns.FunSheets, pour les vingt compteurs d'une page)
function ns.FunSheets()
  local out = {}
  local chars = ns.MyChars and ns:MyChars() or {}
  local me = ns.GuildMe and ns.GuildMe()
  for name, rec in pairs(ns.GuildMembersAndMe and ns:GuildMembersAndMe() or {}) do
    rec = chars[name] or rec
    if type(rec) == "table" and name ~= me then
      local vals = ns.ParseFunShare(rec.fun)
      if vals then out[#out + 1] = { name = name, class = rec.class, vals = vals, me = chars[name] ~= nil } end
    end
  end
  return out
end
function ns.FunRanking(i, sheets)
  local out = {}
  if not FUN[i] then return out end
  local me = ns.GuildMe and ns.GuildMe()
  for _, s in ipairs(sheets or ns.FunSheets()) do
    local v = s.vals[i]
    if v and v > 0 then out[#out + 1] = { name = s.name, class = s.class, v = v, me = s.me } end
  end
  if me and on() then
    local v = myValues()[i]
    local class
    if UnitClass then local ok, _, c = pcall(UnitClass, "player"); class = ok and c or nil end
    if v and v > 0 then out[#out + 1] = { name = me, class = class, v = v, me = true, now = true } end
  end
  table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.name < b.name end)
  return out
end
-- Les titres que porte ce membre (premier d'un compteur, seul en tête) : { titre, compteur, valeur }
function ns.FunTitles(name)
  local out, sheets = {}, ns.FunSheets()
  for i, f in ipairs(FUN) do
    local r = ns.FunRanking(i, sheets)
    if r[1] and r[1].name == name and not (r[2] and r[2].v == r[1].v) then out[#out + 1] = { FrEn(f.title[1], f.title[2]), label(f), r[1].v } end
  end
  return out
end

-- Réglage changé : la fiche repart tout de suite (avec les valeurs, ou vide)
ns.ConfortWhen(KEY, function()
  mine = nil
  if ns.UpdateMyRecord then pcall(ns.UpdateMyRecord, ns) end
  if ns.GuildBroadcastMe then pcall(ns.GuildBroadcastMe, ns, 2) end
end)
ns._FunRecords = { value = value, label = label, mine = myValues } -- (tests)

---------------------------------------------------------------------------
-- La page : accueil de la guilde, choix « Voir » › Records pour rire (Hub.lua, HX.VIEWS)
---------------------------------------------------------------------------
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end
local GOLD, GREEN = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local colored, short, big, ordinal = ns.ClassColoredName, ns.ShortName, ns.BigNum, ns.Ordinal

local function iconOf(f)
  if f.item then return itemIcon(f.item) or "Interface\\Icons\\INV_Misc_QuestionMark" end
  if f.spell then return ns:SpellIcon(f.spell) end
  return "Interface\\Icons\\" .. f.icon
end
GUILD_TABS.fun = function()
  if not ns:ConfortOn(KEY) then
    return {}, FrEn("Les records pour rire sont coupés.\n\nAllume « Tes records pour rire » dans Réglages › Guilde : tes compteurs du jeu (chutes, noyades, pierres de foyer…) rejoignent ceux de la guilde.",
      "Fun records are off.\n\nTurn on “Your fun records” in Settings › Guild: your game counters (falls, drownings, hearthstones…) join the guild's.")
  end
  hub.pageSub:SetText(FrEn("Les compteurs du jeu, comparés dans la guilde. Le premier porte le titre. Survol : tout le classement.",
    "The game's counters, compared in the guild. The first one holds the title. Hover: the whole ranking."))
  local me = ns.GuildMe()
  local list, crowns, sharing = {}, {}, {}
  local rows, sheets = {}, ns.FunSheets()
  for i, f in ipairs(FUN) do
    local r = ns.FunRanking(i, sheets)
    for _, x in ipairs(r) do sharing[x.name] = true end
    local top, place, mineV = r[1], nil, nil
    for k, x in ipairs(r) do if x.name == me then place, mineV = k, x.v break end end
    local tie = top and r[2] and r[2].v == top.v
    local title = FrEn(f.title[1], f.title[2])
    if top and top.name == me and not tie then crowns[#crowns + 1] = { icon = iconOf(f), title = title, sub = ns._FunRecords.label(f) .. " : " .. big(top.v) } end
    local tip = { ns._FunRecords.label(f) }
    for k, x in ipairs(r) do if k <= 15 or x.name == me then tip[#tip + 1] = k .. ". " .. short(x.name) .. " · " .. big(x.v) .. (x.name == me and (" (" .. FrEn("toi", "you") .. ")") or "") end end
    if #r == 0 then tip[#tip + 1] = FrEn("Personne n'a encore de point ici.", "Nobody has a point here yet.") end
    local sub
    if not top then sub = ns._FunRecords.label(f) .. " · " .. FrEn("personne pour l'instant", "nobody yet")
    else
      sub = ns._FunRecords.label(f) .. " · " .. (tie and FrEn("à égalité : ", "tied: ") or "") .. colored(top) .. " " .. big(top.v)
      if place and place > 1 then sub = sub .. " · " .. FrEn("toi : ", "you: ") .. big(mineV) .. " (" .. ordinal(place) .. ")" end
    end
    rows[#rows + 1] = { key = "fun:" .. f.id, rawTitle = true, title = title, quality = 1, noWish = true, icon = iconOf(f), sub = sub,
      right = top and (top.name == me and not tie and FrEn("À toi", "Yours") or short(top.name)) or "—",
      rightColor = top and (top.name == me and GOLD or nil) or nil, color = top and top.name == me and not tie and GOLD or nil,
      tipLines = tip, top = top and top.name == me and not tie, v = top and top.v or 0 }
  end
  local n = 0
  for _ in pairs(sharing) do n = n + 1 end
  ns._Hero({ icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", over = FrEn("Records pour rire", "Fun records"),
    title = #crowns > 0 and ns.N(#crowns, FrEn("titre à toi", "title is yours"), FrEn("titres à toi", "titles are yours")) or FrEn("Aucun titre pour l'instant", "No title yet"),
    line = n > 1 and string.format(FrEn("%d membres comparent leurs compteurs.", "%d members compare their counters."), n)
      or FrEn("Tu es le premier de la guilde à les partager.", "You are the first in the guild to share them."),
    stats = { { #FUN, FrEn("compteurs du jeu", "game counters") }, { n, FrEn("membres", "members"), nil, FrEn("membre", "member") },
      { #crowns, FrEn("titres à toi", "titles are yours"), #crowns > 0 and GOLD or nil, FrEn("titre à toi", "title is yours") } },
    head = FrEn("Tes titres", "Your titles"), rows = { crowns[1], crowns[2], crowns[3] },
    none = FrEn("Encore aucun : il suffit d'être le premier d'un compteur.", "None yet: just be first on one counter.") })
  list[#list + 1] = { header = FrEn("Les titres de la guilde", "The guild's titles"), count = #rows }
  for _, r in ipairs(rows) do list[#list + 1] = r end
  return list
end
end)
