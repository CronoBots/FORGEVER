-- Course en donjon : temps, gains, heure des boss, record, reprise après /reload ou course au cadavre, historique
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 50, faction = "Horde", name = "Test" }
local NOW, XP, MAX, GOLD, GHOST = 1000000, 1000, 50000, 5000, false
time = function(t) return t and os.time(t) or NOW end
local realDate = date or os.date
date = function(f, t) return (realDate)(f, t or NOW) end
UnitXP = function() return XP end; UnitXPMax = function() return MAX end; GetMoney = function() return GOLD end
UnitIsGhost = function() return GHOST end
INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
InCombatLockdown = function() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
SCREEN = {}
ns.Notice = function(t) SCREEN[#SCREEN + 1] = clean(t) end
local function xp(n) XP = XP + n; FireEvent("PLAYER_XP_UPDATE", "player") end
local function enter() INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"; ns:UpdateDungeonWindow() end
local function leave() INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""; FireEvent("PLAYER_LEAVING_WORLD"); ns:UpdateDungeonWindow() end
local BARON, BARTH = 10440, 10435
local function kill(id) ns._DungeonKilledByName(ns.NpcName(id)) end
local UD = 9020172

check("hors donjon : pas de course", ns._Run() == nil)
enter()
local cur = ns._Run()
check("entrée : la course commence", cur and cur.zid == UD and cur.start == NOW)
local f = WFODungeonFrame
check("haut de la fenêtre : temps", f.foot._shown and clean(f.foot._text) == "0:00", f.foot._text)
NOW = NOW + 300; xp(1200); GOLD = GOLD + 250; FireEvent("PLAYER_MONEY"); GOLD = GOLD - 100; FireEvent("PLAYER_MONEY")
ns.PaintRunFoot()
check("temps, expérience et or", clean(f.foot._text) == "5:00" and clean(f.gain._text):find("1 200", 1, true) and cur.gold == 250, clean(f.foot._text) .. " | " .. clean(f.gain._text))
-- Objets ramassés : leur valeur s'ajoute ; vendus au marchand ensuite, ils ne comptent pas deux fois
C_Item.GetItemInfo = function(id) id = tonumber(id); local x = ({ [1] = { "Sceau", 3, 20000, 1 }, [2] = { "Orbe", 2, 0, 0 } })[id]; if x then return x[1], nil, x[2], 1, 1, "", "", 1, "", 1, x[3], 7, 0, x[4] end end
ns.AHValue = function(_, id) return id == 2 and 100000 or nil end
local function loot(id, name, n) FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : |cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" .. (n and "x" .. n or "") .. ".") end
loot(1, "Sceau"); loot(2, "Orbe", 2)
local d, rows = ns.RunDetails()
local T = {}; for _, e in ipairs(d) do if e[2] then T[e[1]] = e[2] end end
check("objets ramassés : comptés dans l'or gagné, au prix du marchand ou de l'hôtel des ventes", T["Or gagné"] == ns.MoneyShort(250 + 20000 + 190000) and T["Pièces ramassées"] == ns.MoneyShort(250)
  and T["Objets, au prix de l'hôtel des ventes"] == ns.MoneyShort(190000) and T["Objets, au prix du marchand"] == ns.MoneyShort(20000), T["Or gagné"])
check("le plus cher d'abord", #rows == 2 and rows[1].x.id == 2 and rows[1].x.n == 2 and rows[1].v == 190000)
ns.PaintRunFoot(); check("total en haut de la fenêtre", f.gain._text:find(ns.MoneyShort(210250), 1, true))
local MF = MerchantFrame; MerchantFrame = { IsShown = function() return true end }
GOLD = GOLD + 20000; FireEvent("PLAYER_MONEY"); MerchantFrame = MF
check("vendus au marchand : pas comptés deux fois", cur.gold == 250, cur.gold)
XP, MAX = 49900, 50000; FireEvent("PLAYER_XP_UPDATE"); local avant = cur.xp
XP, MAX = 300, 52000; FireEvent("PLAYER_XP_UPDATE"); check("niveau gagné : le reste de l'ancienne barre compte", cur.xp - avant == 400, cur.xp - avant)
kill(BARTH)
local seen
for _, h in ipairs(f.heads) do if h._shown and clean(h.state) == "Vaincu · 5:00" then seen = h.npc == BARTH end end
check("boss vaincu : son heure au survol du portrait", seen)
local function detail() local t = {}; for _, e in ipairs(ns.RunDetails() or {}) do t[#t + 1] = e[1] .. (e[2] and " " .. clean(e[2]) or "") end return table.concat(t, " | ") end
check("survol du temps : le détail", detail():find("Temps passé 5:00 | Expérience gagnée +", 1, true) == 1 and detail():find("Or gagné", 1, true), detail())
f.run:GetScript("OnEnter")(f.run); f.run:GetScript("OnLeave")(f.run)
check("pas encore fini", not cur.done)
-- Interface rechargée au milieu : même course, boss gardés
ns.RunLeave(true); ns._DungeonState.killed, ns._DungeonState.zone = {}, nil; NOW = NOW + 5; ns:UpdateDungeonWindow()
check("rechargée : la course continue, boss déjà vaincu gardé", ns._Run() == cur and ns._DungeonState.killed[BARTH])
-- Course au cadavre
GHOST = true; FireEvent("PLAYER_DEAD"); leave(); check("fantôme : la course reste ouverte", cur.open and ns._Run() == nil)
NOW = NOW + 95; GHOST = false; enter(); check("retour du cadavre : même course", ns._Run() == cur and cur.deaths == 1)
kill(BARON)
check("dernier boss : le temps s'arrête", cur.done == 400, cur.done)
NOW = NOW + 60; ns.PaintRunFoot(); check("le temps ne bouge plus", clean(f.foot._text) == "6:40" and detail():find("Terminé en 6:40", 1, true) and detail():find("Morts 1", 1, true), detail())
check("annonce dans la discussion", SCREEN[#SCREEN] and SCREEN[#SCREEN]:find("terminé en 6:40", 1, true), SCREEN[#SCREEN])
leave()
local _, runs, best = ns._Run()
check("sortie : dans l'historique, avec le meilleur temps", #runs == 1 and runs[1].full and runs[1].d == 400 and runs[1].boss == 2 and runs[1].deaths == 1 and best[UD] == 400)
check("historique : l'or compte les objets", runs[1].gold == 210250 and runs[1].loot == 210000 and cur.items == nil, runs[1].gold)
-- Revenu tout de suite : peut-être la même instance, pas de record
NOW = NOW + 60; enter(); cur = ns._Run()
check("revenu aussitôt : nouvelle course, sans record possible", cur and cur.partial and not next(ns._DungeonState.killed))
NOW = NOW + 30; kill(BARON); check("le record n'est pas faussé", best[UD] == 400); leave()
-- Plus tard : un vrai record
NOW = NOW + 7200; enter(); cur = ns._Run(); check("plus tard : course normale", cur and not cur.partial)
ns.PaintRunFoot(); check("ton record rappelé", detail():find("Ton record 6:40", 1, true), detail())
NOW = NOW + 350; kill(BARTH); kill(BARON)
check("nouveau record", best[UD] == 350 and detail():find("nouveau record", 1, true) and SCREEN[#SCREEN]:find("nouveau record", 1, true), SCREEN[#SCREEN])
-- Instance réinitialisée pendant une course au cadavre : on repart de zéro
NOW = NOW + 7200; leave(); enter(); cur = ns._Run(); ns.RunCopy("11"); kill(BARTH)
check("même copie : rien ne change", ns.RunCopy("11") == false and ns._Run() == cur)
check("autre copie : la course repart de zéro", ns.RunCopy("12") == true and ns._Run() ~= cur and not next(ns._Run().killed))
leave()
-- Historique
ns:ShowDungeonRuns(); local w = FORGEVERDungeonRuns
check("historique : une ligne par course", w and w._shown and w.rows[1]._shown and clean(w.rows[1].info._text):find("5:50", 1, true) == nil and w.rows[1].tip:find("Boss vaincus : 1", 1, true), w and clean(w.rows[1].info._text))
local n = #runs; w.rows[1].drop(w.rows[1].x); check("croix : course retirée", #runs == n - 1)
-- Option coupée : la fenêtre redevient comme avant
enter(); ns:SetConfort("dungeonRun", false); check("option coupée : ni temps ni gains, les boss restent", not f.foot._shown and not f.gain._shown and not f.run._shown and clean(f.count._text):find("^Boss"))
local h = f._h or (f.GetHeight and f:GetHeight()); ns:SetConfort("dungeonRun", true); check("remise : de retour", f.foot._shown)
-- Donjon quitté pendant une déconnexion : rangé à la connexion suivante
ns.db.confortChar[ns.charKey].run = { key = "x", zid = UD, start = NOW - 500, last = NOW - 100, open = true, killed = { [BARTH] = 200 }, xp = 0, gold = 0, deaths = 0 }
n = #runs; ns.RunLeave(true); INSIDE = false
for _, fn in ipairs(ns._ConfortAtStart) do pcall(fn) end; RunTimers()
check("déconnecté dedans, revenu dehors : course rangée", #runs == n + 1 and not runs[1].full, #runs - n)

-- Historique détaillé : heure de chaque boss, objets notables, seul ou en groupe, butin des boss pour le groupe, recherche
NOW = NOW + 7200; INSIDE = false; enter(); cur = ns._Run()
local GROUP = 5
GetNumGroupMembers = function() return GROUP end
local loots = ns:InstanceIndex()[UD].bosses[BARON]
local epic, other = loots[1], loots[2]
NOW = NOW + 120; kill(BARTH)
NOW = NOW + 200; kill(BARON)
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : |cffa335ee|Hitem:" .. epic .. "::::::::60:::::|h[Épique]|h|r.", "Test")
FireEvent("CHAT_MSG_LOOT", "Brindille reçoit le butin : |cff0070dd|Hitem:" .. other .. "::::::::60:::::|h[Bleu]|h|r.", "Brindille-Forever")
FireEvent("CHAT_MSG_LOOT", "Brindille reçoit le butin : |cff9d9d9d|Hitem:2934::::::::60:::::|h[Cuir abîmé]|h|r.", "Brindille")
local drops = ns.RunDrops(BARON)
check("butin du boss pendant la course : toi et le groupe (le reste n'en est pas)", #drops == 2 and drops[1].who == "Test" and drops[1].id == epic and drops[2].who == "Brindille" and drops[2].id == other, #drops)
-- Survol du portrait dans la fenêtre du donjon
local head
for _, h in ipairs(f.heads) do if h._shown and h.npc == BARON then head = h end end
local tipLines = {}
local AL, ADL = GameTooltip.AddLine, GameTooltip.AddDoubleLine
GameTooltip.AddLine = function(_, s) tipLines[#tipLines + 1] = clean(s) end
GameTooltip.AddDoubleLine = function(_, a, b) tipLines[#tipLines + 1] = clean(a) .. " = " .. clean(b) end
head:GetScript("OnEnter")(head)
GameTooltip.AddLine, GameTooltip.AddDoubleLine = AL, ADL
local tipAll = table.concat(tipLines, " | ")
check("portrait : ce qu'il a donné, et à qui", tipAll:find("Tombé : ", 1, true) and tipAll:find("= Brindille", 1, true), tipAll)
check("portrait : Alt + clic pour le cibler", tipAll:find("Alt + clic", 1, true), tipAll)
leave()
local last = runs[1]
check("historique : heure de chaque boss", last.kills and last.kills[BARTH] == 120 and last.kills[BARON] == 320, last.kills and last.kills[BARON])
check("historique : objets notables (bleus et violets à toi)", last.items and #last.items == 1 and last.items[1] == epic, last.items and #last.items)
check("historique : en groupe de 5", last.group == 5, last.group)
check("historique : butin des boss gardé", last.drops and last.drops[BARON] and #last.drops[BARON] == 2)
ns:ShowDungeonRuns(); ns:ShowDungeonRuns()
local tip = w.rows[1].tip
check("survol d'une course : groupe, boss et leur heure, butin des boss", tip:find("En groupe (5 joueurs)", 1, true) and tip:find(ns.NpcName(BARON) .. " : 5:20", 1, true) and tip:find("Butin des boss", 1, true) and tip:find("→ Brindille", 1, true), tip)
local nRuns, avg, rec = ns.RunStats(UD)
check("passages : nombre, moyenne et record", nRuns >= 3 and avg and rec == best[UD], nRuns)
check("survol : les passages dans ce donjon", tip:find("Ce donjon : " .. nRuns .. " passages", 1, true), tip)
-- Recherche dans l'historique
local shown = function() local n = 0; for _, r in ipairs(w.rows) do if r._shown then n = n + 1 end end return n end
local all = shown()
w.search:SetText("baron"); w.search:GetScript("OnTextChanged")(w.search, true); RunTimers()
check("recherche : un boss vaincu", shown() >= 1 and shown() <= all and w.q == "baron", shown())
w.search:SetText("zzzz"); w.search:GetScript("OnTextChanged")(w.search, true); RunTimers()
check("recherche : rien ne correspond", shown() == 0 and clean(w.none._text):find("Aucune course", 1, true), w.none._text)
w.search:SetText(""); w.search:GetScript("OnTextChanged")(w.search, true); RunTimers()
check("recherche vidée : tout revient", shown() == all, shown())
GetNumGroupMembers = function() return 0 end

print(fails == 0 and "COURSE EN DONJON OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
