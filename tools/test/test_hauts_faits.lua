-- Hauts faits de FORGEVER (demandés le 15/12/2026) : étapes notées sans message la première fois, puis annoncées par un
-- message dessiné comme celui du jeu ; points partagés dans la fiche de guilde (32e champ) et en groupe (« WFOH ») ;
-- classements de la guilde et des joueurs de l'addon croisés.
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
local GROUP = false
function IsInGroup() return GROUP end
function IsInRaid() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local byId = {}
for _, a in ipairs(ns.ACHIEVEMENTS) do byId[a.id] = a end
check("liste : niveaux, métiers, or, JcJ, donjons, accès aux raids", byId.lvl60 and byId.prof300 and byId.gold1000 and byId.hk10000 and byId.rank14 and byId.bg250 and byId.dung20 and byId.keys and byId.att_mc)

-- 1) Coupé par défaut : rien n'est noté, rien n'est partagé
check("coupé : rien noté", ns.AchievementCheck() == 0 and ns.ConfortChar().ach == nil)
check("coupé : fiche sans hauts faits", ns.AchievementShare() == "")
ns.db.confort = ns.db.confort or {}
ns:SetConfort("achievements", true)

-- 2) Première fois : ce qui est déjà fait est noté sans message
local got = ns.AchievementCheck()
local alert = ns._AchievementAlert()
check("déjà faits notés : niveaux 10/20/40, 100 po, 100 victoires", got >= 5 and ns.ConfortChar().ach.lvl40 and ns.ConfortChar().ach.gold100 and ns.ConfortChar().ach.hk100 and not ns.ConfortChar().ach.lvl60, got)
check("sans message la première fois", not (alert and alert:IsShown()))
local p, n = ns.AchievementTotals()
check("points : ceux des hauts faits notés", p == 10 * n and n >= 5, p .. " / " .. n)

-- 3) Niveau 60 : le message du jeu
PLAYER.level = 60
check("niveau 60 obtenu", ns.AchievementCheck() == 1)
alert = ns._AchievementAlert()
check("message affiché, avec le nom, les points et l'icône", alert and alert:IsShown() and clean(alert.Name._text) == "Niveau 60" and clean(alert.Shield.Points._text) == "25", alert and alert.Name._text)
-- Deux d'un coup : l'un après l'autre
alert:Hide(); RunTimers()
MONEY, HK = 1200 * 10000, 1500
check("deux d'un coup", ns.AchievementCheck() == 2)
check("le premier affiché", alert:IsShown() and clean(alert.Name._text) == "Fortune", alert.Name._text)
alert:Hide(); NOW = (NOW or 0) + 1; RunTimers()
check("puis le second", alert:IsShown() and clean(alert.Name._text) == "1000 victoires honorables", alert.Name._text)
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
check("page : classements puis tes hauts faits", txt:find("1. Orizine | 300 pts", 1, true) and txt:find("Niveau 60 | 25 pts", 1, true) ~= nil, txt)
check("page : ta place dans le sous-titre", clean(hub.pageSub._text):find("2e dans ta guilde", 1, true) ~= nil, hub.pageSub._text)
check("menu : titre Hauts faits", clean(hub.pageTitle._text):find("Hauts faits", 1, true) ~= nil, hub.pageTitle._text)

-- 6) Section « Hauts faits » : ceux du jeu (Forever : « Défis hérités », table Achievement du client), lus par les
-- fonctions classiques du jeu (19/12/2026 : « ce ne sont pas tous ceux qui existaient ») ; étapes FORGEVER en plus
local CATS = { [10] = { "Aventure", -1 }, [11] = { "Exploration", 10 }, [20] = { "Artisanat", -1 }, [30] = { "Do Not Display", -1 }, [1] = { "Statistiques", -1 }, [2] = { "Combat", 1 } }
local ACH = {
  [10] = { { 62054, "Seigneur Valthalak tué", "Terminer la suite de quêtes…", false } },
  [11] = { { 776, "Exploration de la forêt d'Elwynn", "Explorer la forêt d'Elwynn…", true, 12, 11, 26 }, { 62355, "Exploration de Kalimdor", "Découvrir les cartes de Kalimdor…", false } },
  [20] = { { 62015, "Forgeron (compagnon)", "Atteindre 150 points en forge…", false } },
  [2] = { { 9001, "Morts totales" } },
}
local BYID = {}
for c, l in pairs(ACH) do for _, a in ipairs(l) do BYID[a[1]] = a end end
local CRIT = { [62355] = { { "Durotar", true }, { "Mulgore", false }, { "Les Tarides", true } }, [62015] = { { "Forge", false, 120, 150, 1 } } }
function GetCategoryList() return { 10, 11, 20, 30 } end
function GetStatisticsCategoryList() return { 2 } end
function GetCategoryInfo(id) local c = CATS[id]; if c then return c[1], c[2], 0 end end
function GetCategoryNumAchievements(id) local l = ACH[id] or {}; local d = 0; for _, a in ipairs(l) do if a[4] then d = d + 1 end end return #l, d, #l - d end
function GetAchievementInfo(a, b)
  local x = b and (ACH[a] or {})[b] or (not b and BYID[a])
  if not x then return nil end
  return x[1], x[2], 0, x[4] or false, x[6], x[5], x[7], x[3], 0, 136243, "", false, x[4] and true or false
end
function GetAchievementNumCriteria(id) return #(CRIT[id] or {}) end
function GetAchievementCriteriaInfo(id, i) local c = CRIT[id][i]; return c[1], 0, c[2], c[3] or 0, c[4] or 1, "", c[5] or 0 end
function GetLatestCompletedAchievements() return 776 end
function GetStatistic(id) return id == 9001 and "42" or "--" end
local secs = {}
for _, s in ipairs(ns._HubSections()) do secs[#secs + 1] = s.label end
-- (19/12/2026 : « les hauts faits doivent être intégrés au personnage ») : pas de section à part, une entrée du menu
check("pas de section Hauts faits en haut de la fenêtre", table.concat(secs, " | "):find("Hauts faits", 1, true) == nil, table.concat(secs, " | "))
ns:ShowHub("achievements")
local function navKeys() local t = {}; for _, v in ipairs(hub.titleViews.entry and hub.titleViews.entry.views or {}) do t[#t + 1] = v[1] end return table.concat(t, " ") end
check("titre de la page : résumé, catégories du jeu qui ont des hauts faits, statistiques, étapes, classements", navKeys() == "ach:summary ach:cat:10 ach:cat:20 ach:stats ach:forgever ach:rank", navKeys())
check("ouverte sur le résumé, dans le menu du personnage", hub.page == "achievements" and hub.secView == "ach:summary" and hub.navButtons.home ~= nil and hub.navButtons.achievements ~= nil and not hub.navGuild and hub.side == "perso")
check("entrée Hauts faits du menu allumée", hub.navButtons.achievements.bar:IsShown() and not hub.navButtons.home.bar:IsShown())
local function shownRows()
  local out = {}
  for _, r in ipairs(hub.rows) do if r._shown then out[#out + 1] = clean(r.isHead and r.head._text or r.name._text) .. " | " .. clean(r.isHead and (r.headCount._text or "") or (r.right2 and r.right2._text or "")) end end
  return table.concat(out, "\n")
end
local sum = shownRows()
check("résumé : obtenus sur le total, catégories, derniers obtenus", sum:find("1 hauts faits obtenus sur 4", 1, true) and sum:find("Aventure | ", 1, true) and sum:find("Derniers obtenus", 1, true) and sum:find("Obtenu le 12/11/2026", 1, true), sum)
ns:ShowHub("ach:cat:10")
local av = shownRows()
check("catégorie Aventure : la sienne puis sa sous-catégorie Exploration", clean(hub.pageTitle._text) == "Aventure" and av:find("Seigneur Valthalak tué", 1, true) and av:find("Exploration | 1 / 2", 1, true), av)
check("obtenu : en or avec sa date", av:find("Exploration de la forêt d'Elwynn | Obtenu le 12/11/2026", 1, true) ~= nil, av)
check("à faire : critères faits sur le total", av:find("Exploration de Kalimdor | 2 / 3", 1, true) ~= nil, av)
check("entrée du menu toujours allumée, titre avec ses autres pages", hub.navButtons.achievements.bar:IsShown() and hub.titleViews:IsShown())
-- Clic : ses critères
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.title == "Exploration de Kalimdor" then r.data.onClick() end end
av = shownRows()
check("déplié : ses critères, cochés ou non", av:find("✓ Durotar", 1, true) and av:find("Mulgore", 1, true), av)
ns:ShowHub("ach:cat:20")
check("barre d'avancement d'un seul critère : 120 / 150", shownRows():find("Forgeron (compagnon) | 120 / 150", 1, true) ~= nil, shownRows())
check("filtre Tous / Obtenus / À faire", hub.toolButtons[1]:IsShown())
ns:ShowHub("ach:stats")
check("statistiques du jeu", shownRows():find("Morts totales", 1, true) ~= nil, shownRows())
ns:ShowHub("ach:forgever")
check("étapes FORGEVER à part, avec leurs points", shownRows():find("Niveau 40 | Obtenu le", 1, true) ~= nil, shownRows())
-- Étapes coupées : la page le dit, un bouton les allume
local was = ns:Confort("achievements")
ns:SetConfort("achievements", false)
ns:ShowHub("ach:forgever")
check("coupées : message et bouton pour allumer", clean(hub.free._text):find("coupées", 1, true) ~= nil and clean(hub.toolButtons[1].text._text) == "Allumer les étapes", hub.free._text)
hub.toolButtons[1]._scripts.OnClick(hub.toolButtons[1], "LeftButton")
check("un clic : allumées", ns:Confort("achievements") == true)
ns:SetConfort("achievements", was)
-- Retour au personnage : son menu revient
ns:ShowHub("home")
check("retour à l'accueil : entrée éteinte", hub.navButtons.home.bar:IsShown() and not hub.navButtons.achievements.bar:IsShown() and hub.side == "perso")
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
