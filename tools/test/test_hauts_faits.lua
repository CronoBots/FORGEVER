-- Hauts faits de FORGEVER (15/12/2026, puis 19/12/2026 : la collection d'origine de WoW) : déjà faits notés sans message
-- la première fois, puis annoncés par un message dessiné comme celui du jeu ; comptés avec les statistiques du serveur ;
-- points partagés dans la fiche de guilde (32e champ) et en groupe (« WFOH ») ; classements.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 58, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local MONEY, HK = 150 * 10000, 120
function GetMoney() return MONEY end
GetPVPLifetimeStats = function() return HK, 0 end
STAT = {}
function GetStatistic(id) return STAT[id] or "--" end
local GROUP = false
function IsInGroup() return GROUP end
function IsInRaid() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local byId = {}
for _, a in ipairs(ns.ACHIEVEMENTS) do byId[a.id] = a end
check("collection d'origine : niveaux, quêtes, exploration, JcJ, donjons, métiers, réputations, tours de force",
  byId[11] and byId[978] and byId[42] and byId[870] and byId[646] and byId[732] and byId[946] and byId[433] and byId.d_lordaeron and byId.r_hyjal, #ns.ACHIEVEMENTS)
check("étapes FORGEVER gardées à part (sans doublon des niveaux ni des victoires)", byId.gold1000 and byId.bg250 and byId.dung20 and byId.keys and byId.att_mc and byId.gold1000.cat == "forgever" and not byId.lvl60 and not byId.hk100)

-- 1) Coupé par défaut : rien n'est noté, rien n'est partagé
check("coupé : rien noté", ns.AchievementCheck() == 0 and ns.ConfortChar().ach == nil)
check("coupé : fiche sans hauts faits", ns.AchievementShare() == "")
ns.db.confort = ns.db.confort or {}
ns:SetConfort("achievements", true)

-- 2) Première fois : ce qui est déjà fait est noté sans message
local got = ns.AchievementCheck()
local alert = ns._AchievementAlert()
check("déjà faits notés : niveaux 10 à 50, 100 po, 100 victoires", got >= 8 and ns.ConfortChar().ach[10] and ns.ConfortChar().ach.gold100 and ns.ConfortChar().ach[513] and not ns.ConfortChar().ach[11], got)
check("sans message la première fois", not (alert and alert:IsShown()))
local p, n = ns.AchievementTotals()
check("points : ceux des hauts faits notés", p >= 10 * n and n >= 8, p .. " / " .. n)

-- 3) Niveau 60 : le message du jeu
PLAYER.level = 60
check("niveau 60 obtenu", ns.AchievementCheck() == 1)
alert = ns._AchievementAlert()
check("message affiché, avec le nom, les points et l'icône", alert and alert:IsShown() and clean(alert.Name._text) == "Niveau 60" and clean(alert.Shield.Points._text) == "10", alert and alert.Name._text)
-- Deux d'un coup : l'un après l'autre
alert:Hide(); RunTimers()
MONEY, HK = 1200 * 10000, 600
check("deux d'un coup", ns.AchievementCheck() == 2)
check("le premier affiché", alert:IsShown() and clean(alert.Name._text) == "Fortune", alert.Name._text)
alert:Hide(); NOW = (NOW or 0) + 1; RunTimers()
check("puis le second", alert:IsShown() and clean(alert.Name._text) == "500 victoires honorables", alert.Name._text)
alert:Hide(); RunTimers()

-- 4) Partage : fiche de guilde et groupe
p, n = ns.AchievementTotals()
check("fiche : « points.nombre »", ns.AchievementShare() == p .. "." .. n, ns.AchievementShare())
check("lecture : refus des valeurs absurdes", ns.ParseAchievementShare("120.9") == 120 and ns.ParseAchievementShare("99999.1") == nil and ns.ParseAchievementShare("x") == nil)
for k in pairs(SENT) do SENT[k] = nil end
GROUP = true
check("en groupe : tes points envoyés", ns.AchievementSendGroup() and SENT[#SENT][1] == "WFOH" and SENT[#SENT][2] == "1~P~" .. p .. "~" .. n .. "~HUNTER" and SENT[#SENT][3] == "PARTY", SENT[#SENT] and SENT[#SENT][2])
check("pas deux fois en 2 minutes", not ns.AchievementSendGroup())
check("reçu d'un joueur croisé", ns.AchievementGroupMessage("1~P~240~14~MAGE", "INSTANCE_CHAT", "Zorg-Ashbringer") == "Zorg-Ashbringer")
check("refusé : canal de guilde ou texte faux", ns.AchievementGroupMessage("1~P~240~14~MAGE", "GUILD", "X-Y") == nil and ns.AchievementGroupMessage("1~P~99999~14~MAGE", "PARTY", "X-Y") == nil)
-- Guilde : un membre avec ses points
local f = { "Orizine-Hurlesang", "MAGE", "Troll", 60, "Spé", "D", "60.0", "80", "", "000000000", string.rep("0", 21), "", time(), "3.10.4", "", "", "",
  "", "", "", "", "", "", "2", "", "", "", "", "", "", "", "300.20" }
table.insert(GUILD_ROSTER, { f[1], "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
ns:OnGuildMessage("WFOG", "1~P~" .. table.concat(f, "^"), "GUILD", f[1]); CLOCK = CLOCK + 30
ns:UpdateMyRecord()
local G = ns:AchievementRanking(true)
local function names(L) local t = {}; for _, x in ipairs(L) do t[#t + 1] = ns.FirstName(x.name) .. "=" .. x.p end return table.concat(t, " ") end
check("classement de la guilde : Orizine puis toi", names(G) == "Orizine=300 Drakotan=" .. p, names(G))
check("joueurs de l'addon : le joueur croisé aussi", names(ns:AchievementRanking(false)) == "Orizine=300 Zorg=240 Drakotan=" .. p, names(ns:AchievementRanking(false)))

-- 5) La page
ns:ShowHub("g:ach"); RunTimers()
local hub = WFOHubFrame
local rows = {}
for _, r in ipairs(hub.rows) do if r._shown then rows[#rows + 1] = clean(r.name._text) .. " | " .. clean(r.right and r.right._text or "") end end
local txt = table.concat(rows, "\n")
check("page : classements puis tes hauts faits", txt:find("1. Orizine | 300 pts", 1, true) and txt:find("Niveau 60 | 10 pts", 1, true) ~= nil, txt)
check("page : ta place dans le sous-titre", clean(hub.pageSub._text):find("2e dans ta guilde", 1, true) ~= nil, hub.pageSub._text)
check("menu : titre Hauts faits", clean(hub.pageTitle._text):find("Hauts faits", 1, true) ~= nil, hub.pageTitle._text)

-- 6) Statistiques du serveur : ce qui est déjà fait compte (quêtes, argent ramassé, boss), même avant le module
check("statistique en texte : « 1 234 » = 1234", (function() STAT[98] = "1 234"; return ns.StatValue(98) == 1234 end)())
STAT[333] = "123|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 45|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
check("argent : pièces d'or et d'argent lues", ns.StatValue(333) == 1234500, ns.StatValue(333))
STAT[63571] = "2"
local before = ns.AchievementCheck()
local ach = ns.ConfortChar().ach
check("1 234 quêtes : 50 à 1 000 obtenus, pas 1 500", ach[503] and ach[507] and not ach[508], before)
check("123 po ramassées : « Le fric, c'est chic » (100)", ach[1176] and not ach[1177])
check("boss d'un donjon de Forever tué : son haut fait", ach.d_lordaeron ~= nil)
alert = ns._AchievementAlert(); alert:Hide(); RunTimers(); while alert:IsShown() do alert:Hide(); RunTimers() end
-- Camp : la Horde ne voit pas ceux de l'Alliance
check("camp : Horde voit Loup-de-givre, pas Foudrepique", ns.AchForMe(byId[708]) and not ns.AchForMe(byId[709]))
-- Raid que le serveur ne compte pas : fin de rencontre réussie notée
FireEvent("ENCOUNTER_END", 672, "Ragnaros", 9, 40, 1); RunTimers()
check("Ragnaros vaincu : Cœur du Magma", ns.ConfortChar().ach[686] ~= nil)
while alert:IsShown() do alert:Hide(); RunTimers() end

-- 7) Section « Hauts faits » dans le menu du personnage
local secs = {}
for _, s in ipairs(ns._HubSections()) do secs[#secs + 1] = s.label end
check("pas de section Hauts faits en haut de la fenêtre", table.concat(secs, " | "):find("Hauts faits", 1, true) == nil, table.concat(secs, " | "))
ns:ShowHub("achievements")
local function navKeys() local t = {}; for _, v in ipairs(hub.titleViews.entry and hub.titleViews.entry.views or {}) do t[#t + 1] = v[1] end return table.concat(t, " ") end
check("titre : résumé, catégories d'origine, étapes, classements", navKeys() == "ach:summary ach:cat:general ach:cat:quetes ach:cat:exploration ach:cat:jcj ach:cat:donjons ach:cat:metiers ach:cat:reputation ach:cat:exploits ach:forgever ach:rank", navKeys())
check("ouverte sur le résumé, dans le menu du personnage", hub.page == "achievements" and hub.secView == "ach:summary" and hub.navButtons.achievements ~= nil and hub.side == "perso")
local function shownRows()
  local out = {}
  for _, r in ipairs(hub.rows) do if r._shown then out[#out + 1] = clean(r.isHead and r.head._text or r.name._text) .. " | " .. clean(r.isHead and (r.headCount._text or "") or (r.right2 and r.right2._text or "")) end end
  return table.concat(out, "\n")
end
local sum = shownRows()
check("résumé : obtenus sur le total, catégories, derniers obtenus", sum:find("hauts faits obtenus sur", 1, true) and sum:find("Quêtes | ", 1, true) and sum:find("Derniers obtenus", 1, true), sum)
ns:ShowHub("ach:cat:jcj")
local pvp = shownRows()
check("JcJ : victoires, puis chaque champ de bataille", pvp:find("Vallée d'Alterac", 1, true) and pvp:find("Îles des Sombrelances", 1, true) and pvp:find("500 victoires honorables | Obtenu le", 1, true), pvp)
check("à faire : avancement compté", pvp:find("1 000 victoires honorables | 600 / 1 000", 1, true) ~= nil, pvp)
ns:ShowHub("ach:cat:donjons")
check("donjons : boss de fin de Forever", shownRows():find("Ruines de Lordaeron | Obtenu le", 1, true) ~= nil, shownRows())
ns:ShowHub("ach:forgever")
check("étapes FORGEVER à part", shownRows():find("Fortune | Obtenu le", 1, true) ~= nil, shownRows())
-- Coupés : la page le dit, un bouton les allume
local was = ns:Confort("achievements")
ns:SetConfort("achievements", false)
ns:ShowHub("ach:summary")
check("coupés : message et bouton pour allumer", clean(hub.free._text):find("coupés", 1, true) ~= nil and clean(hub.toolButtons[1].text._text) == "Allumer les hauts faits", hub.free._text)
hub.toolButtons[1]._scripts.OnClick(hub.toolButtons[1], "LeftButton")
check("un clic : allumés", ns:Confort("achievements") == true)
ns:SetConfort("achievements", was)
ns:ShowHub("home")
check("retour à l'accueil : entrée éteinte", hub.navButtons.home.bar:IsShown() and not hub.navButtons.achievements.bar:IsShown() and hub.side == "perso")
-- Pas encore sur Forever : faction « pas encore dans Forever » (Hydraxiens) à venir, hors du total ; une ouverte compte
check("Hydraxiens : à venir, hors du total", ns.AchSoon(byId[955]) and not ns.AchSoon(byId[946]))
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
