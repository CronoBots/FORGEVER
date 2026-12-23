-- Donnees de la guilde : recharges annoncees une fois, file d'envoi (chat verrouille, reponse commune decidee au bon
-- moment), fiches des rerolls, messages longs, apparence hors combat, journal et partage de la banque, recettes d'une
-- fenetre de metier ouverte par un lien (noms fictifs)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Garrosh-Hurlesang", "Officier", 1, 60, "", "", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Kaldorei-Hurlesang", "Reroll", 4, 30, "", "", "", "", false, 0, "DRUID" })
-- Une seule horloge (virtuelle) pour GetTime et time
local T0 = os.time()
function GetTime() return NOW end
time = function(t) if t then return os.time(t) end return T0 + math.floor(NOW) end
local fight = false
function InCombatLockdown() return fight end
ns = LoadAddon("FORGEVER")
-- Avance l'horloge de s secondes en executant les minuteries arrivees a echeance (pas plus loin)
local function advance(s)
  local stop = NOW + s
  while true do
    local best
    for i = 1, #TIMERS do
      local a, b = TIMERS[i], best and TIMERS[best]
      if a.t <= stop and (not b or a.t < b.t or (a.t == b.t and a.s < b.s)) then best = i end
    end
    if not best then break end
    local tm = table.remove(TIMERS, best)
    if tm.t > NOW then NOW = tm.t end
    tm.fn()
  end
  NOW = stop
end
FireEvent("ADDON_LOADED", "FORGEVER"); ns:SetConfort("worldRank", false); --[[ (ses messages : test_classement_joueurs) ]] FireEvent("PLAYER_LOGIN"); advance(200)

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
-- Envoi : CODE est la reponse du jeu (0 = envoye, 11 = chat verrouille)
local CODE, CALLS = 0, 0
C_ChatInfo.SendAddonMessage = function(prefix, msg, chan)
  CALLS = CALLS + 1
  assert(#msg <= 255, "message trop long")
  if CODE == 0 then SENT[#SENT + 1] = { prefix, msg, chan } end
  return CODE
end
local function from(who, kind, payload) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, "GUILD", who) end
-- Messages envoyes, recolles comme chez un membre (numero de message par numero)
local function sent()
  local out, parts = {}, {}
  for _, m in ipairs(SENT) do
    local kind, body = m[2]:match("^%d+~(%a)~(.*)$")
    if kind == "M" then
      local id, i, n, chunk = body:match("^(%d+)~(%d+)~(%d+)~(.*)$")
      i, n = tonumber(i), tonumber(n)
      local p = parts[id] or { got = 0 }; parts[id] = p
      if not p[i] then p[i] = chunk; p.got = p.got + 1 end
      if p.got == n then
        local k, b = table.concat(p, "", 1, n):match("^(%a)~(.*)$")
        out[#out + 1] = { k, b }; parts[id] = nil
      end
    elseif kind then out[#out + 1] = { kind, body } end
  end
  return out
end
local function count(kind) local n = 0; for _, m in ipairs(sent()) do if m[1] == kind then n = n + 1 end end return n end
local me, d = ns.GuildMe(), ns:GuildDB()

---------------------------------------------------------------------------
-- 1) Recharges : « pret » annonce une fois, meme si une relecture passe avant la verification de la minute
---------------------------------------------------------------------------
do
  local said, real = 0, ns.Notice
  ns.Notice = function(m) if tostring(m):find("prêt", 1, true) then said = said + 1 end end
  IsPlayerSpell = function(id) return id == 17187 end
  IsSpellKnown = function() return false end
  local realCount = C_Item.GetItemCount
  C_Item.GetItemCount = function(id) return id == 15846 and 1 or 0 end
  local start, saltEnd = NOW, NOW + 259200
  C_Spell = C_Spell or {}
  C_Spell.GetSpellCooldown = function()
    if NOW < start + 86400 then return { startTime = start, duration = 86400 } end
    return { startTime = 0, duration = 0 }
  end
  C_Container.GetItemCooldown = function() if NOW < saltEnd then return saltEnd - 259200, 259200 end return 0, 0 end
  ns.db.cds = {}
  ns:MyChars()[me].profs = nil
  ns:ReadCooldowns()
  local s = ns.db.cds[ns.charKey]
  check("recharge en cours : rien d'annonce", said == 0 and s.tr.e > time())
  NOW = NOW + 86410; ns:ReadCooldowns()
  check("recharge finie puis relue : annoncee", said == 1)
  ns:ReadCooldowns(); ns:CheckCooldownsReady(); ns:ReadCooldowns()
  check("relectures suivantes : pas d'autre annonce, remise a 0", said == 1 and s.tr.e == 0)
  start = NOW; ns:ReadCooldowns(); s.tr.e = s.tr.e - 5
  NOW = NOW + 86400 - 4; ns:CheckCooldownsReady()
  ns:ReadCooldowns(); NOW = NOW + 10; ns:ReadCooldowns(); ns:CheckCooldownsReady()
  check("echeance notee quelques secondes trop tot : une seule annonce (" .. said .. ")", said == 2)
  start = NOW; ns:ReadCooldowns(); start = -1e6; ns:ReadCooldowns(); ns:CheckCooldownsReady()
  check("recharge remise a zero loin de sa fin : rien d'annonce", said == 2 and s.tr.e == 0)
  NOW = saltEnd + 30; ns:ReadCooldowns(); ns:ReadCooldowns()
  check("tamis a sel : annonce une fois", said == 3)
  -- Autres personnages : annonces une fois, une semaine au plus apres l'echeance
  ns.db.cds["Autre Perso-"] = { tr = { e = time() - 3600, id = 17187 }, cloth = { e = time() - 30 * 86400, id = 18560 } }
  ns:CheckCooldownsReady(); ns:CheckCooldownsReady()
  check("autre personnage : une seule annonce, pas les vieilles", said == 4 and ns.db.cds["Autre Perso-"].cloth.told)
  ns.db.cds["Autre Perso-"] = nil
  -- Les anciens noms du jeu retires : le grimoire du client suffit
  IsPlayerSpell, IsSpellKnown = nil, nil
  C_SpellBook = { IsSpellKnown = function(id) return id == 17187 end }
  ns.db.cds[ns.charKey] = nil; start = NOW; ns:ReadCooldowns()
  check("sort connu d'apres le grimoire du client", ns.db.cds[ns.charKey].tr and ns.db.cds[ns.charKey].tr.id == 17187)
  C_SpellBook = nil
  ns.Notice, C_Item.GetItemCount = real, realCount
  -- Membres sans recharge : rien a comparer
  local asked, realMine = {}, ns.IsMyCharName
  ns.IsMyCharName = function(self, n, ...) asked[n] = true; return realMine(self, n, ...) end
  d.members["Orizine-Hurlesang"] = { class = "MAGE", level = 60, seen = time(), t = 1 }
  d.members["Garrosh-Hurlesang"] = { class = "WARRIOR", level = 60, seen = time(), t = 1, cds = { moon = { e = time() + 50 } } }
  local rows = ns:AllCooldowns()
  local seen
  for _, r in ipairs(rows) do if r.who == ns.ShortName("Garrosh-Hurlesang") and r.key == "moon" then seen = true end end
  check("liste des recharges : seulement les membres qui en ont", seen and asked["Garrosh-Hurlesang"] and not asked["Orizine-Hurlesang"])
  ns.IsMyCharName = realMine
  ns.db.cds = {}
  FireEvent("PLAYER_EQUIPMENT_CHANGED", 1)
end
advance(300)

---------------------------------------------------------------------------
-- 2) Chat des addons verrouille par le jeu : rien n'est perdu
---------------------------------------------------------------------------
SENT = {}
local long = string.rep("i12345,", 300)
ns._guildSend("R", "x^Forge^" .. long)
advance(1) -- 6 morceaux environ sont partis
local before = #SENT
CODE, CALLS = 11, 0
ns._guildSend("S", "sortie^Y")
for i = 1, 40 do ns._guildSend("L", "pos" .. i); advance(5) end
ns._guildSend("L", "0^^^h^")
advance(100)
check("chat verrouille : message deja commence, nouvel essai toutes les 10 s (" .. CALLS .. ")", before > 0 and before < 10 and CALLS <= 35)
CODE = 0; SENT = {}
advance(120)
local l, whole = 0, false
for _, m in ipairs(sent()) do
  if m[1] == "L" then l = l + 1; check("position : seulement la derniere", m[2] == "0^^^h^") end
  if m[1] == "R" and m[2] == "x^Forge^" .. long then whole = true end
end
check("apres le verrouillage : message long renvoye en entier, inscription envoyee, une position", whole and count("S") == 1 and l == 1)
CODE = 11
for i = 1, 60 do ns._guildSend("R", i .. "^Forge^" .. long) end
advance(30)
CODE = 0; SENT = {}
advance(700)
local n, bad = 0, 0
for _, m in ipairs(sent()) do if m[1] == "R" then n = n + 1; if not m[2]:find(long, 1, true) then bad = bad + 1 end end end
check("file trop longue : bornee, messages gardes entiers (" .. #SENT .. " morceaux, " .. n .. " messages)",
  #SENT <= 410 and n * math.ceil((#long + 10) / 220) == #SENT and bad == 0)

---------------------------------------------------------------------------
-- 3) Reponse a un arrivant : decidee quand son tour arrive dans la file
---------------------------------------------------------------------------
do
  local f = { "Orizine-Hurlesang", "MAGE", "Troll", "60", "", "D", "60.0", "0", "", "000000000", "", "", tostring(time()), "3.9.3", "Forge:1:75" }
  d.members["Orizine-Hurlesang"] = nil
  from("Orizine-Hurlesang", "P", table.concat(f, "^")); advance(60)
  local function fill() for i = 1, 60 do ns._guildSend("S", "attente" .. i) end end
  SENT = {}; fill()
  from("Thrallia-Hurlesang", "Q", "2^0^0"); advance(17)
  check("file encore pleine : rien annonce", count("N") == 0)
  from("Garrosh-Hurlesang", "N", "Thrallia-Hurlesang^1^0"); advance(200)
  check("un autre membre a repondu pendant l'attente : rien transmis", count("N") == 0 and count("V") == 0)
  SENT = {}; fill()
  from("Thrallia-Hurlesang", "Q", "2^0^0"); advance(300)
  local at, nextKind
  local list = sent()
  for i, m in ipairs(list) do if m[1] == "N" then at = i; nextKind = list[i + 1] and list[i + 1][1] end end
  check("personne n'a repondu : annonce suivie des fiches", at and nextKind == "V" and count("N") == 1 and count("V") == 1)
end

---------------------------------------------------------------------------
-- 4) Fiches des rerolls : seulement si elles ont change, ou pour un arrivant
---------------------------------------------------------------------------
ns:MyChars()["Kaldorei-Hurlesang"] = { class = "DRUID", race = "Tauren", level = 30, guild = ns:MyChars()[me].guild, t = 5, recipes = {}, profs = {} }
SENT = {}; ns:GuildBroadcastMe(1); advance(60)
check("premiere publication : les deux fiches", count("P") == 2)
SENT = {}; ns:SetMyNote("coucou"); advance(60)
check("note changee : une seule fiche", count("P") == 1)
SENT = {}; ns:ToggleAvail(5); advance(60)
check("disponibilites (communes a tes personnages) : les deux fiches", count("P") == 2)
SENT = {}; ns:GuildBroadcastMe(5); from("Thrallia-Hurlesang", "Q", "2^0"); advance(100)
check("arrivant pendant une publication deja prevue : les deux fiches", count("P") == 2)
ns.opts.recordShare = false; ns:GuildBroadcastMe(1); advance(60)
ns.opts.recordShare = nil; SENT = {}; ns:GuildBroadcastMe(1); advance(60)
check("partage coupe puis remis : les deux fiches", count("P") == 2)
ns:MyChars()["Kaldorei-Hurlesang"] = nil

---------------------------------------------------------------------------
-- 5) Messages longs : 30 s sans nouveau morceau, et non 30 s en tout ; canal des officiers ignore
---------------------------------------------------------------------------
do
  local ids = {}
  for i = 1, 1200 do ids[i] = "i" .. (10000 + i) end
  local body = "R~Garrosh-Hurlesang^Forge^" .. table.concat(ids, ",")
  d.members["Garrosh-Hurlesang"] = { class = "WARRIOR", level = 60, seen = time(), t = 1, by = "Garrosh-Hurlesang", recipes = {} }
  local N = math.ceil(#body / 220)
  for k = 1, N do from("Garrosh-Hurlesang", "M", "5~" .. k .. "~" .. N .. "~" .. body:sub((k - 1) * 220 + 1, k * 220)); NOW = NOW + 1 end
  check("message de " .. N .. " morceaux, un par seconde : recu", N > 35 and (d.members["Garrosh-Hurlesang"].recipes.Forge or ""):find("i11200", 1, true) ~= nil)
  ns:OnGuildMessage("WFOG", "1~R~Garrosh-Hurlesang^Forge^i1", "OFFICER", "Garrosh-Hurlesang")
  check("canal des officiers : ignore", d.members["Garrosh-Hurlesang"].recipes.Forge ~= "i1")
end

---------------------------------------------------------------------------
-- 6) Apparence portee : jamais relue en combat, une fois a la sortie
---------------------------------------------------------------------------
do
  local reads, real = 0, ns.ReadWornLook
  ns.ReadWornLook = function() reads = reads + 1 end
  fight = true
  for _ = 1, 5 do FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); advance(15) end
  check("armes changees en combat : apparence pas relue", reads == 0)
  fight = false; FireEvent("PLAYER_REGEN_ENABLED"); advance(5)
  check("fin du combat : relue une fois", reads == 1)
  FireEvent("PLAYER_REGEN_ENABLED"); advance(5)
  check("combat suivant sans changement : rien", reads == 1)
  FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); advance(1); fight = true; advance(5); fight = false
  check("combat commence pendant l'attente : pas relue", reads == 1)
  FireEvent("PLAYER_REGEN_ENABLED"); advance(5)
  check("puis relue a la sortie", reads == 2)
  ns.ReadWornLook = real
end

---------------------------------------------------------------------------
-- 7) Journal de la banque : nom inconnu a la premiere lecture, anciens doublons, plafond
---------------------------------------------------------------------------
local BANK = { [1] = { 2589, 20 }, [2] = { 14047, 5 } }
local GOLD = 5000
function GetNumGuildBankTabs() return 1 end
function GetGuildBankTabInfo() return "Tissus", 134400, true end
function GetGuildBankItemLink(_, s) local x = BANK[s]; return x and "|cffffffff|Hitem:" .. x[1] .. "::::::::60:::::|h[x]|h|r" or nil end
function GetGuildBankItemInfo(_, s) local x = BANK[s]; if x then return 133000, x[2] end end
function GetGuildBankMoney() return GOLD end
local TX = {}
function GetNumGuildBankTransactions() return #TX end
function GetGuildBankTransaction(_, i) return unpack(TX[i], 1, 10) end
function GetNumGuildBankMoneyTransactions() return 0 end
local function op(who, h, kind) return { kind or "deposit", who, LINK(2589), 5, 1, nil, 0, 0, 0, h or 2 } end
local b = ns:GBank()
b.log = {}
for _, who in ipairs({ false, "Bob", false, "Bob" }) do TX = { op(who or nil) }; ns:ReadGuildBankLogs() end
check("nom inconnu puis connu : une seule ligne, a son nom", #b.log == 1 and b.log[1].who == "Bob")
b.log = {}
TX = { op("Bob"), op("Bob") }; ns:ReadGuildBankLogs(); ns:ReadGuildBankLogs()
check("deux operations identiques dans la meme heure : deux lignes", #b.log == 2)
b.log = {}
TX = { op("Bob") }; ns:ReadGuildBankLogs()
TX = { op(nil), op("Bob") }; ns:ReadGuildBankLogs()
TX = { op("Lea"), op("Bob") }; ns:ReadGuildBankLogs()
local who = {}
for _, e in ipairs(b.log) do who[#who + 1] = e.who end
table.sort(who)
check("une ligne au nom inconnu ne prend pas celle d'un membre connu", table.concat(who, ",") == "Bob,Lea")
check("plus de champs en double dans la sauvegarde", b.log[1].base == nil and b.log[1].via == nil)
-- Journal enregistre par une version precedente
local H = math.floor(time() / 3600) * 3600
local function old(w, t, via) return { kind = "deposit", who = w, item = 2589, qty = 5, tab = 1, via = via or "jeu", t = t, base = "deposit:" .. w .. ":2589:5:1:0" } end
b.log = { old("?", H - 7200), old("Bob", H - 7200), old("Bob", H - 3600, "courrier"), old("?", H - 90000), old("Lea", H) }
local saved = CreateFrame -- (la reprise de la sauvegarde seulement : pas de second ecouteur)
CreateFrame = function() error("stop") end
pcall(ns.InitGuildBank, ns)
CreateFrame = saved
check("ancien journal : doublon et courrier retires, le reste garde", #b.log == 3 and b.log[1].who == "Bob" and b.log[2].who == "?" and b.log[3].who == "Lea"
  and b.log[1].via == nil and b.log[1].base == nil)
TX = { op("Lea", 0) }; ns:ReadGuildBankLogs()
check("ancien journal relu : pas de nouvelle ligne en double", #b.log == 3)
b.log = {}
for i = 1, 4000 do b.log[i] = { kind = "deposit", who = "Bob", item = i, qty = 1, tab = 1, t = H - 4000 * 3600 + i * 3600 } end
TX = { op("Lea", 0), op("Bob", 1) }; ns:ReadGuildBankLogs()
check("plafond : 4000 lignes, les plus anciennes parties, dans l'ordre", #b.log == 4000 and b.log[1].item == 3 and b.log[4000].t >= b.log[3999].t)
b.log = {}

---------------------------------------------------------------------------
-- 8) Contenu de la banque : envoye seulement s'il a change
---------------------------------------------------------------------------
local KEY = "Banque de guilde"
b.contents[KEY], b.sentSig, b.sentT = nil, nil, nil
local function visit() SENT = {}; ns:ReadGuildBankContents(); advance(1); ns:ReadGuildBankContents(); advance(130) end
visit()
check("premiere visite : un seul envoi", count("K") == 1 and count("G") == 1)
local t1 = ns:GuildBankKnownTime()
advance(7200); visit()
check("meme banque relue : rien n'est renvoye", #SENT == 0)
check("heure de lecture a jour, heure annoncee a la guilde inchangee", b.contents[KEY].t > t1 + 7000 and ns:GuildBankKnownTime() == t1)
SENT = {}; ns:GuildBankResend(0, t1); advance(60)
check("arrivant qui a deja ce contenu : rien", #SENT == 0)
SENT = {}; ns:GuildBankResend(0, t1 - 1); advance(60)
check("arrivant avec une copie plus ancienne : contenu et rangement, meme heure", count("K") == 1 and count("G") == 1 and sent()[1][2]:match("^%d+") == tostring(t1))
BANK[2][2] = 6; advance(60); visit()
check("une case changee : renvoye", count("K") == 1 and sent()[1][2]:find("14047:6", 1, true) ~= nil)
BANK[2][2] = 7; SENT = {}; ns.opts.guildBankShare = false; ns:ReadGuildBankContents(); advance(130)
ns.opts.guildBankShare = nil
check("partage coupe : rien", #SENT == 0)
visit()
check("partage remis : renvoye a la visite suivante", count("K") == 1)
advance(6 * 86400); visit()
check("meme contenu, mais partage il y a plus de 5 jours : rafraichi", count("K") == 1)
-- Copie d'un membre, meme contenu : rien a renvoyer ; contenu plus ancien adopte par la guilde : le notre repart
local t2 = time() + 5; advance(10)
from("Garrosh-Hurlesang", "K", t2 .. "^5000^2589:20,14047:7"); from("Garrosh-Hurlesang", "G", "1^1^" .. t2 .. "^Tissus^134400^1.2589.20,2.14047.7")
check("copie d'un membre recue", b.contents[KEY].who ~= nil)
advance(600); visit()
check("banque identique a la copie recue : rien n'est renvoye", #SENT == 0 and b.contents[KEY].who == nil)
from("Garrosh-Hurlesang", "K", (t2 + 60) .. "^1^2589:1")
SENT = {}; ns:GuildBankResend(0, t2 + 60); advance(60)
check("la guilde a adopte un contenu plus ancien que le notre : le notre repart", count("K") == 1 and b.contents[KEY].items[14047] == 7)

---------------------------------------------------------------------------
-- 9) Fenetre de metier d'un autre joueur : jamais lue ; anciennes listes remplacees une fois
---------------------------------------------------------------------------
do
  local mine, linked, filter = { 101, 102 }, true, nil
  C_TradeSkillUI = {
    IsTradeSkillLinked = function() return linked end,
    GetRecipeItemNameFilter = function() return filter end,
    GetBaseProfessionInfo = function() return { professionName = "Travail du cuir" } end,
    GetFilteredRecipeIDs = function() return mine end,
    GetRecipeInfo = function(id) return { learned = true, name = "Recette " .. id } end,
    GetRecipeSchematic = function(id)
      return { outputItemID = 15000 + id, reagentSlotSchematics = { { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 2318 } } } } }
    end,
  }
  local rec, ck = ns:MyChars()[me], ns.charKey
  local LW = "Travail du cuir"
  rec.recipesOwn = nil
  rec.recipes = { [LW] = "i15101,i15999" } -- i15999 : recette d'un autre, ajoutee par une version precedente
  ns.db.crafts = { [15999] = { p = LW, by = { [ck] = true, autre = true }, r = { [2318] = 1 } }, [777] = { p = "Forge", by = { [ck] = true }, r = { [1] = 1 } } }
  FireEvent("TRADE_SKILL_SHOW"); advance(5)
  check("fenetre ouverte par un lien : rien n'est lu", rec.recipes[LW] == "i15101,i15999" and ns.db.crafts[15101] == nil)
  linked, filter = false, "ceinture"
  FireEvent("TRADE_SKILL_SHOW"); advance(5)
  check("recherche en cours dans ta fenetre : liste completee, rien d'oublie", rec.recipes[LW] == "i15101,i15102,i15999")
  filter = ""
  FireEvent("TRADE_SKILL_SHOW"); advance(5)
  check("premiere liste complete : remplace l'ancienne", rec.recipes[LW] == "i15101,i15102")
  check("couts : ton nom retire des recettes que tu n'as pas, garde sur les autres", not ns.db.crafts[15999].by[ck] and ns.db.crafts[15999].by.autre
    and ns.db.crafts[15101].by[ck] and ns.db.crafts[777].by[ck])
  mine = { 103 }
  FireEvent("TRADE_SKILL_SHOW"); advance(5)
  check("lectures suivantes : fusionnees comme avant", rec.recipes[LW] == "i15101,i15102,i15103")
end

---------------------------------------------------------------------------
-- 10) Recherche d'un artisan : objets sans nom demandes une fois, et signales a la page
---------------------------------------------------------------------------
do
  local asked, names = {}, {}
  C_Item.GetItemInfo = function(id) return names[id] end
  C_Item.RequestLoadItemDataByID = function(id) asked[id] = (asked[id] or 0) + 1 end
  for _ = 1, 4 do ns:GuildCrafters("sac") end
  check("objet sans nom : demande une seule fois", asked[15101] == 1)
  local found
  for _, id in ipairs(ns._craftersMissing or {}) do if id == 15101 then found = true end end
  check("objet sans nom : signale", found)
  for id = 15001, 15200 do names[id] = "Sac " .. id end
  for id = 10000, 12000 do names[id] = "Barre " .. id end
  check("noms arrives : trouves, plus rien a signaler", #ns:GuildCrafters("sac") == 3 and ns._craftersMissing == nil)
end

print(fails == 0 and "Tous les controles sont passes." or (fails .. " echec(s)"))
if fails > 0 then os.exit(1) end
