local _, ns = ...

-- FORGEVER — Tes statistiques de jeu (01/01/2027 : « les stats de jeu, nombre de monstres tués, de morts, de quêtes
-- terminées, de joueurs tués, d'heures jouées… », « les joueurs aiment bien voir cela »).
-- Le jeu les compte depuis la création du personnage : ce sont les statistiques de sa fenêtre de hauts faits, lues par
-- GetStatistic. Numéros : table Achievement du client Forever (wago.tools, produit wowf, catégorie Statistiques). Le temps
-- de jeu vient de RequestTimePlayed (Persos.lua). Rien n'est compté par l'addon, rien n'est inventé : une statistique que
-- le jeu ne donne pas vaut zéro, et une statistique à zéro n'est pas montrée sur l'accueil.
-- Ici : la lecture. Accueil : HubAccueilVue.lua ; page Statistiques : HubStatistiques.lua.

local FrEn = ns.FrEn
local I = "Interface\\Icons\\"
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if r[1] then return select(2, unpack(r)) end
end

ns.ConfortDefine("carte", "Sur l'accueil", {
  { key = "homeLife", label = "Tes statistiques sur l'accueil", desc = "Sous ton personnage : créatures tuées, quêtes terminées, victoires honorables, temps de jeu… Choisis lesquelles avec l'étoile, sur la page Statistiques.", def = true,
    changed = function() if ns.RefreshHubSoon then ns:RefreshHubSoon("home") end end },
})

---------------------------------------------------------------------------
-- Une statistique du jeu
---------------------------------------------------------------------------
-- Le texte du jeu (« 1 234 », « 12 |T…GoldIcon|t… », « 9301 (Humanoïdes) ») ; nil : rien (« -- »)
function ns.StatRaw(id)
  local v = call(rawget(_G, "GetStatistic"), id)
  if ns.isNum(v) then return tostring(v) end
  if ns.isStr(v) and v ~= "" and v ~= "--" then return v end
end
-- Valeur d'une statistique du serveur : le jeu la donne en texte (« 1 234 », « 12 |T…GoldIcon|t 3 |T…SilverIcon|t… »,
-- « -- » quand rien) ; les sommes d'argent sont rendues en pièces de cuivre (2e valeur : vrai pour de l'argent)
local function read(id)
  local v = call(rawget(_G, "GetStatistic"), id)
  if ns.isNum(v) then return v, false end
  if not ns.isStr(v) then return 0, false end
  local s = v
  if s:find("Icon", 1, true) or s:find("|T", 1, true) then
    local total = 0
    -- (séparateurs de milliers : espace, point, virgule, espace insécable U+00A0 et espace fine U+202F du client
    -- français, retirées en entier : « 1 234 » se lisait 234 avec l'espace fine, 24/12/2026)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\226\128\175", ""):gsub("\194\160", ""):gsub("[%s%.,]", "")
    for n, kind in s:gmatch("(%d+)|T[^|]-(%a+)Icon") do
      n = tonumber(n) or 0
      if kind:find("Gold") then total = total + n * 10000 elseif kind:find("Silver") then total = total + n * 100 else total = total + n end
    end
    return total, true
  end
  -- (une moyenne, « 12,5 » : la virgule n'est pas un séparateur de milliers, suivi de trois chiffres)
  local a, b = s:match("^(%d+)[%.,](%d%d?)$")
  if a then return tonumber(a .. "." .. b) or 0, false end
  return tonumber((s:gsub("[^%d]", ""))) or 0, false
end
-- (une seule valeur : elle sert dans des calculs)
function ns.StatValue(id) return (read(id)) end
-- Comme le jeu l'écrit, les grands nombres par paquets de trois chiffres (capture du 29/12/2026 : « 9301 (Humanoïdes) » ;
-- le reste du texte du jeu n'est pas touché) ; une somme d'argent : « 2 023 po ». nil : rien encore
function ns.StatText(id)
  local raw = ns.StatRaw(id)
  if not raw then return nil end
  local n, money = read(id)
  if money then return n > 0 and ns.LifeMoney(n) or nil end
  -- (des chiffres et des espaces de milliers seulement : réécrit comme partout dans l'addon)
  if raw:gsub("\226\128\175", ""):gsub("\194\160", ""):gsub("%s", ""):find("^%d+$") then return ns.BigNum(n) end
  return (raw:gsub("^(%d%d%d%d+)(%D?)", function(d, nxt)
    if nxt == "/" or nxt == ":" or nxt == "." or nxt == "," then return d .. nxt end
    return ns.BigNum(d) .. nxt
  end, 1))
end
-- « 2 023 po », « 45 pa » ou « 12 pc » : la plus grande pièce seulement
function ns.LifeMoney(c)
  c = math.floor(tonumber(c) or 0)
  if c >= 10000 then return ns.BigNum(math.floor(c / 10000)) .. FrEn(" po", " g") end
  if c >= 100 then return math.floor(c / 100) .. FrEn(" pa", " s") end
  return c .. FrEn(" pc", " c")
end
-- Le nom que le jeu lui donne, dans sa langue
function ns.StatName(id)
  local _, name = call(rawget(_G, "GetAchievementInfo"), id)
  return ns.isStr(name) and name ~= "" and name or nil
end

---------------------------------------------------------------------------
-- Les plus parlantes, rangées : { groupe, { numéro ou clé, nom court, icône } … } ; six par groupe à l'écran, celles que
-- le jeu laisse à zéro (les dégâts infligés…) passent leur place aux suivantes (ns.LifeGroup)
---------------------------------------------------------------------------
ns.LIFE_GROUPES = {
  { name = { "Ton aventure", "Your adventure" },
    { "played", "Temps de jeu", "Time played", "INV_Misc_PocketWatch_01" },
    { 98, "Quêtes terminées", "Quests completed", "INV_Misc_Book_07" },
    { 932, "Donjons visités", "Dungeons entered", "INV_Misc_Key_10" },
    { 60, "Morts", "Deaths", "INV_Misc_Bone_HumanSkull_01" },
    { 349, "Trajets aériens", "Flights taken", "Ability_Mount_Wyvern_01" },
    { 353, "Pierre de foyer", "Hearthstone uses", "INV_Misc_Rune_01" } },
  { name = { "Combat", "Combat" },
    { 107, "Créatures tuées", "Creatures killed", "Ability_DualWield" },
    { 108, "Bestioles tuées", "Critters killed", "Ability_Hunter_Pet_Boar" },
    { 193, "Plus gros coup", "Biggest hit", "Ability_Warrior_SavageBlow" },
    { 189, "Plus gros soin", "Biggest heal", "Spell_Holy_HolyBolt" },
    { 197, "Dégâts infligés", "Damage done", "Spell_Fire_Fire" },
    { 198, "Soins effectués", "Healing done", "Spell_Holy_FlashHeal" },
    { 1337, "Types de créatures tués", "Creature types killed", "Ability_Hunter_BeastTaming" },
    { 345, "Potions de soins bues", "Health potions used", "INV_Potion_54" },
    { 344, "Bandages posés", "Bandages used", "INV_Misc_Bandage_12" },
    { 347, "Repas pris", "Food eaten", "INV_Misc_Food_15" } },
  { name = { "PvP", "PvP" },
    { "hk", "Victoires honorables", "Honorable kills", ns.PVP_ICON },
    { 1491, "Coups fatals en bataille", "Battleground killing blows", "Ability_Rogue_Eviscerate" },
    { 318, "Morts face aux joueurs", "Deaths to players", "Ability_Creature_Cursed_02" },
    { 839, "Champs de bataille joués", "Battlegrounds played", "INV_BannerPVP_01" },
    { 840, "Champs de bataille gagnés", "Battlegrounds won", "INV_Misc_Ribbon_01" },
    { 319, "Duels gagnés", "Duels won", "INV_Sword_04" } },
  { name = { "Richesse et métiers", "Wealth and professions" },
    { 328, "Or gagné", "Gold earned", "INV_Misc_Coin_02" },
    { 334, "Record d'or", "Most gold held", "INV_Misc_Coin_17" },
    { 919, "Or de l'hôtel des ventes", "Auction house gold", "INV_Misc_Coin_01" },
    { 342, "Objets épiques", "Epic items", "INV_Sword_39" },
    { 1518, "Poissons pêchés", "Fish caught", "INV_Misc_Fish_02" },
    { 181, "Objets désenchantés", "Items disenchanted", "INV_Enchant_DustStrange" } },
}
local BY = {}
for _, g in ipairs(ns.LIFE_GROUPES) do for _, x in ipairs(g) do BY[tostring(x[1])] = x end end

-- Victoires honorables : le total que le jeu affiche sur ta fiche, sinon la statistique
local function honorKills()
  local hk = call(rawget(_G, "GetPVPLifetimeStats"))
  return math.max(ns.isNum(hk) and hk or 0, ns.StatValue(588))
end
local function played()
  local more = ns._CharMore and ns._CharMore()
  return more and ns.PlayedNow and ns.PlayedNow(more, true) or nil
end
-- key : le numéro d'une statistique du jeu, « hk » ou « played ». → { key, label, name (celui du jeu), value (texte), n, icon }
-- (n = 0 et value = « 0 » : rien encore ; nil : statistique inconnue du jeu)
function ns.LifeStat(key)
  key = tostring(key or "")
  local x = BY[key]
  local o = { key = key, label = x and FrEn(x[2], x[3]), icon = I .. (x and x[4] or "INV_Misc_Note_01") }
  if key == "played" then
    local s = played()
    o.n, o.value = s and math.floor(s) or 0, s and s >= 60 and ns.SpanText(s) or "0"
  elseif key == "hk" then
    o.n = honorKills(); o.value = ns.BigNum(o.n); o.name = ns.StatName(588)
  else
    local id = tonumber(key)
    if not id then return nil end
    o.name = ns.StatName(id)
    if not (o.label or o.name) then return nil end
    local text = ns.StatText(id)
    o.n, o.value = text and ns.StatValue(id) or 0, text or "0"
  end
  o.label = o.label or o.name
  return o
end

ns.LIFE_ROWS = 6
function ns.LifeGroup(g, zero)
  local out, none = {}, {}
  for _, x in ipairs(g) do
    local d = ns.LifeStat(x[1])
    if d then local t = (d.n or 0) > 0 and out or none; t[#t + 1] = d end
  end
  if zero then for _, d in ipairs(none) do out[#out + 1] = d end end
  for i = #out, ns.LIFE_ROWS + 1, -1 do out[i] = nil end
  return out
end

---------------------------------------------------------------------------
-- Celles de l'accueil : quatre au plus, choisies avec l'étoile ; sans choix, les premières qui ne sont pas à zéro
---------------------------------------------------------------------------
ns.LIFE_MAX = 4
local DEFAULT = { "107", "98", "hk", "played", "60", "328", "108", "349" }
-- (par personnage : ce qui compte pour l'un est à zéro chez l'autre ; une liste vide est un choix aussi)
local function stars()
  local all = ns.db and ns.charKey and ns.db.homeStars
  local l = type(all) == "table" and all[ns.charKey]
  return type(l) == "table" and l or nil
end
local function keep(l)
  if type(ns.db.homeStars) ~= "table" then ns.db.homeStars = {} end
  ns.db.homeStars[ns.charKey] = l
end
-- Les clés montrées sur l'accueil (choix du joueur, sinon celles de départ)
function ns.LifeShown()
  local out = {}
  local mine = stars()
  for _, k in ipairs(mine or DEFAULT) do
    if #out >= ns.LIFE_MAX then break end
    local o = ns.LifeStat(k)
    if o and o.n > 0 then out[#out + 1] = o end
  end
  return out
end
-- Les cases de la page Statistiques : tout ce qui est choisi, même encore à zéro (l'accueil, lui, le tait)
function ns.LifeChosen()
  if not stars() then return ns.LifeShown() end
  local out = {}
  for _, k in ipairs(stars()) do local o = ns.LifeStat(k); if o and #out < ns.LIFE_MAX then out[#out + 1] = o end end
  return out
end
function ns.LifeStarred(key)
  key = tostring(key)
  for _, k in ipairs(stars() or {}) do if k == key then return true end end
  if stars() then return false end
  for _, o in ipairs(ns.LifeShown()) do if o.key == key then return true end end
  return false
end
-- L'étoile : rend true (montrée), false (retirée), ou nil et « full » (déjà quatre)
function ns.LifeStar(key)
  if not (ns.db and ns.charKey) then return nil end
  key = tostring(key)
  local l = {}
  if stars() then for _, k in ipairs(stars()) do l[#l + 1] = k end
  else for _, o in ipairs(ns.LifeShown()) do l[#l + 1] = o.key end end -- (le premier clic part de ce que le joueur voit)
  for i, k in ipairs(l) do
    if k == key then table.remove(l, i); keep(l) return false end
  end
  if #l >= ns.LIFE_MAX then return nil, "full" end
  l[#l + 1] = key
  keep(l)
  return true
end
