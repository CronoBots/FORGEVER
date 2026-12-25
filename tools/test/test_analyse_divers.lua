-- Analyse du 24/12/2026, petits constats : paliers des ensembles lus dans la table du jeu, ensemble à six pièces,
-- fiches de hauts faits sous le nom complet, texte « 1 vente », option sans réglage retirée.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS

-- 1) Paliers des bonus d'ensemble : ceux d'ItemSetSpell (build 1.60.1.71619)
local byId = {}
for _, s in ipairs(ns.SET_CATALOG) do byId[s.id] = s end
local function bt(id) return byId[id] and table.concat(byId[id].bt or {}, ",") end
check("Cuir de Chromatique (261) : bonus à 2, 3 et 4 pièces", bt(261) == "2,3,4", bt(261))
check("261 : un ensemble de raid pour cinq classes, sans type d'armure imposé", byId[261].st == 1 and byId[261].arm == nil and byId[261].cls == "WARRIOR,ROGUE,HUNTER,SHAMAN,DRUID")
check("Atours cadavériques (121) : bonus à 3, 4 et 5 pièces", bt(121) == "3,4,5", bt(121))
check("Parure d'Ombretissage (520) : bonus de 2 à 6 pièces", bt(520) == "2,3,4,5,6", bt(520))
for _, id in ipairs({ 2113, 2114, 2115 }) do check("palier 1 de Forever (" .. id .. ") : bonus de 2 à 5 pièces", bt(id) == "2,3,4,5", bt(id)) end
check("522 : rangé avec les ensembles JcJ, rangs 7 à 10", byId[522] and byId[522].g == "pvp" and byId[522].sub:find("Rangs 7 à 10", 1, true) ~= nil)
local badTier
for _, s in ipairs(ns.SET_CATALOG) do
  for _, n in ipairs(s.bt or {}) do if n > #s.i then badTier = s.id .. " : bonus à " .. n .. " pour " .. #s.i .. " pièces" end end
end
check("aucun bonus ne demande plus de pièces que l'ensemble n'en a", badTier == nil, badTier)

-- 2) Ensemble 221 : ses six pièces, le bonus à 6 est atteignable
local s221 = ns.SETS[221]
check("ensemble 221 : six pièces (7948 à 7953)", s221 and #s221.items == 6 and s221.items[1] == 7948 and s221.items[6] == 7953, s221 and #s221.items)
local reach = true
for id, s in pairs(ns.SETS) do
  for _, b in ipairs(s.b or {}) do if type(b[1]) == "number" and b[1] > #s.items then reach = false; print("   " .. id .. " : bonus à " .. b[1] .. " pour " .. #s.items .. " pièces") end end
end
check("ns.SETS : chaque bonus est atteignable avec les pièces connues", reach)

-- 3) Hauts faits vus en groupe : les fiches gardées sous « Prénom Nom- » passent au nom complet, la plus récente reste
if ns.AchievementGroupMessage and ns._AchSeenRenameAgain and ns.GuildFullName then
  local full = ns.GuildFullName("Ami Test-")
  check("nom complet connu", type(full) == "string" and full ~= "" and full ~= "Ami Test-", full)
  local T = time()
  ns.db.achSeen = { ["Ami Test-"] = { t = T - 50, p = 120, n = 12 }, [full] = { t = T - 200, p = 80, n = 8 }, ["Vieux Nom-"] = { t = T - 500, p = 10, n = 1 } }
  local fullOld = ns.GuildFullName("Vieux Nom-")
  ns.db.achSeen[fullOld] = { t = T - 90, p = 300, n = 30 }
  ns:SetConfort("achievements", true); ns:SetConfort("achShare", true)
  ns._AchSeenRenameAgain()
  check("message d'un joueur du groupe pris", ns.AchievementGroupMessage("1~P~40~4~MAGE", "PARTY", "Autre Joueur-") ~= nil or ns.db.achSeen[ns.GuildFullName("Autre Joueur-")] ~= nil)
  local s = ns.db.achSeen
  check("plus aucune fiche sous l'ancienne clé", s["Ami Test-"] == nil and s["Vieux Nom-"] == nil)
  check("la fiche la plus récente est gardée (ancienne clé plus récente)", s[full] and s[full].p == 120, s[full] and s[full].p)
  check("la fiche la plus récente est gardée (nom complet plus récent)", s[fullOld] and s[fullOld].p == 300, s[fullOld] and s[fullOld].p)
end

-- 4) Texte des ventes en route : « 1 vente », « 2 ventes »
check("une vente au singulier", ns.N(1, ns.FrEn("vente", "sale"), ns.FrEn("ventes", "sales")) == "1 vente")
check("deux ventes au pluriel", ns.N(2, ns.FrEn("vente", "sale"), ns.FrEn("ventes", "sales")) == "2 ventes")
local src = io.open("FORGEVER_Sacs/SacsRubriques.lua"):read("a")
check("le bas des sacs n'écrit plus « vente(s) »", not src:find("vente(s)", 1, true) and not src:find("sale(s)", 1, true))

-- 5) Aide de champ de bataille : chaque option suivie existe dans les Réglages
local keys = {}
local function walk(t, depth)
  if type(t) ~= "table" or depth > 6 then return end
  if type(t.key) == "string" then keys[t.key] = true end
  for _, v in pairs(t) do if type(v) == "table" then walk(v, depth + 1) end end
end
walk(ns.CONFORT_ROWS, 0)
local jcj = io.open("FORGEVER_JcJ/ChampAide.lua"):read("a")
local list = jcj:match('ns%.ConfortWhen%(%{([^}]*)%}')
local missing = {}
for k in tostring(list):gmatch('"([%w_]+)"') do if not keys[k] then missing[#missing + 1] = k end end
check("options suivies par l'aide de champ de bataille : toutes existent", list ~= nil and #missing == 0, table.concat(missing, " "))
check("« bgHelperInc » (jamais proposée) n'est plus attendue", not jcj:find('"bgHelperInc"', 1, true))
-- 6) Or ramassé : les milliers séparés par l'espace fine du client français sont lus en entier
do
  local old = GetStatistic
  local G, S2 = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
  for label, sep in pairs({ ["espace fine"] = "\226\128\175", ["espace insécable"] = "\194\160", ["espace"] = " ", ["virgule"] = ",", ["rien"] = "" }) do
    GetStatistic = function() return "1" .. sep .. "234" .. G .. " 56" .. S2 end
    check("or ramassé, milliers séparés par : " .. label, ns.StatValue(333) == 12345600, ns.StatValue(333))
  end
  GetStatistic = old
end
-- 7) « Cibler » : jamais un mort
check("Cibler sans signe : la cible morte est lâchée", ns.TargetMacro("Arugal", 0) == "/targetexact Arugal\n/cleartarget [dead]")
check("Cibler avec signe : la cible morte est lâchée avant le signe", ns.TargetMacro("Arugal", 8):find("/targetexact Arugal\n/cleartarget [dead]\n", 1, true) ~= nil)
-- 8) Désenchantement : rien pour un objet sans prix chez le marchand
do
  local f = C_Item.GetItemInfo
  local price = 0
  C_Item.GetItemInfo = function(l) if l == "item:18608" or l == 18608 then return "Bénédiction", "item:18608", 4, 75, 60, "Arme", "Bâton", 1, "INVTYPE_2HWEAPON", 1, price, 2, 10 end return f(l) end
  check("sans prix marchand : pas de valeur de désenchantement", ns._ItemDisenchantParts("item:18608") == nil)
  price = 250000
  check("avec un prix : une valeur", ns._ItemDisenchantParts("item:18608") ~= nil)
  C_Item.GetItemInfo = f
end
-- 9) Relevés pour le jeu : rang JcJ et toucher, notés pour trancher une fois
do
  ns.db.checked = nil
  local oldP, oldU, oldH = ns.PvPProgression, UnitPVPRank, GetHitModifier
  ns.PvPProgression = function() return { renownLevel = 7 } end
  UnitPVPRank = function() return 11 end
  check("rang lu", ns:PvPRank() == 7)
  check("relevé du rang : ce que rend le jeu à côté du vrai rang", ns.db.checked and ns.db.checked.rank and ns.db.checked.rank.game == 11 and ns.db.checked.rank.rank == 7)
  GetHitModifier = function() return 3 end
  ns:HitBreakdown("melee")
  local h = ns.db.checked and ns.db.checked.hit and ns.db.checked.hit.melee
  check("relevé du toucher : nombre du jeu et toucher de l'équipement", h and h.mod == 3 and type(h.gear) == "number")
  ns.PvPProgression, UnitPVPRank, GetHitModifier = oldP, oldU, oldH
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("PETITS CONSTATS (ANALYSE) OK")
