-- Statistiques (01/01/2027, « les stats de jeu : nombre de monstres tués, de morts, de quêtes terminées, de joueurs tués,
-- d'heures jouées ») : lues dans le jeu, rien d'inventé ; quatre au plus sur l'accueil, choisies par l'étoile ; une seule page.
dofile("tools/test/wowmock.lua")
EN = os.getenv("STATS_EN")
if EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local G, AR = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local STAT = { [107] = "21192", [98] = "1\226\128\175204", [60] = "312", [588] = "3870", [328] = "2\194\160023" .. G .. " 45" .. AR, [193] = "1843", [1197] = "9301 (Humanoïdes)", [318] = "--" }
GetStatistic = function(id) return STAT[id] or "--" end
local CATS = { [130] = { "Personnage", -1 }, [140] = { "Morts", 130 }, [141] = { "Combat", -1 } }
GetStatisticsCategoryList = function() return { 130, 140, 141 } end
GetCategoryInfo = function(id) local c = CATS[id]; if c then return c[1], c[2], 0 end end
local LIST = { [130] = { { 98, "Quêtes achevées" }, { 328, "Argent total obtenu" } }, [140] = { { 60, "Total des morts" }, { 112, "Morts par noyade" } }, [141] = { { 107, "Créatures tuées" }, { 1197, "Total des victimes" }, { 318, "Morts par la faction adverse" } } }
local NAME = {}
for _, l in pairs(LIST) do for _, x in ipairs(l) do NAME[x[1]] = x[2] end end
GetCategoryNumAchievements = function(c) return LIST[c] and #LIST[c] or 0 end
GetAchievementInfo = function(a, b) if b then local x = LIST[a] and LIST[a][b]; if x then return x[1], x[2] end return nil end if NAME[a] then return a, NAME[a] end end
GetPVPLifetimeStats = function() return 3900, 0 end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local function keys() local t = {} for _, o in ipairs(ns.LifeShown()) do t[#t + 1] = o.key end return table.concat(t, " ") end
local BIG = ns.BigNum(21192)

-- 1) Lecture
check("un nombre : la même valeur, écrite par paquets de trois", ns.StatValue(107) == 21192 and ns.StatText(107) == BIG and BIG ~= "21192", ns.StatText(107))
check("espace fine du jeu français", ns.StatValue(98) == 1204)
STAT[95] = "12,5"; check("une moyenne n'est pas lue 125", ns.StatValue(95) == 12.5 and ns.StatText(95) == "12,5", ns.StatValue(95))
check("une seule valeur rendue (elle sert dans des calculs)", select("#", ns.StatValue(107)) == 1)
check("argent : en cuivre, et la plus grande pièce à l'écran", ns.StatValue(328) == 20234500 and ns.StatText(328) == ns.BigNum(2023) .. (EN and " g" or " po"), ns.StatText(328))
check("petites sommes", ns.LifeMoney(4512) == (EN and "45 s" or "45 pa") and ns.LifeMoney(7) == (EN and "7 c" or "7 pc"))
check("le reste du texte du jeu n'est pas touché", ns.StatText(1197) == ns.BigNum(9301) .. " (Humanoïdes)", ns.StatText(1197))
check("rien encore : zéro, jamais inventé", ns.StatText(318) == nil and ns.LifeStat(318).n == 0 and ns.LifeStat(318).value == "0")
check("victoires honorables : le total de ta fiche quand il est plus haut", ns.LifeStat("hk").n == 3900)
check("statistique que le jeu ne connaît pas : rien", ns.LifeStat(999999) == nil and ns.LifeStat("x") == nil and ns.LifeStat(nil) == nil)
check("nom du jeu gardé", ns.LifeStat(107).name == "Créatures tuées")
do -- (le jeu refuse, ou la fonction manque : rien ne casse)
  local keep = GetStatistic
  GetStatistic = function() error("refusé") end
  check("lecture refusée : zéro", ns.StatValue(107) == 0 and ns.StatText(107) == nil)
  GetStatistic = nil
  check("fonction absente : zéro, rien sur l'accueil hors victoires", ns.StatValue(107) == 0 and keys() == "hk", keys())
  GetStatistic = keep
end

-- 2) Celles de l'accueil, et l'étoile
check("au départ : créatures, quêtes, victoires honorables, puis les suivantes ; jamais un zéro", keys() == "107 98 hk 60", keys())
check("les mêmes ont l'étoile", ns.LifeStarred(107) and ns.LifeStarred("hk") and not ns.LifeStarred(193))
local on, why = ns.LifeStar(193)
check("quatre au plus : la cinquième est refusée", on == nil and why == "full" and keys() == "107 98 hk 60")
check("retirée", ns.LifeStar(60) == false and keys() == "107 98 hk", keys())
check("une autre à sa place", ns.LifeStar(193) == true and keys() == "107 98 hk 193", keys())
ns:ShowHub("home"); RunTimers()
local v = WFOHubFrame.homeView
check("l'accueil montre ton choix", v.life[4]:IsShown() and v.life[4].d.key == "193" and v.life[4].value._text == ns.BigNum(1843), v.life[4].value._text)
STAT[193] = nil
check("choisie mais revenue à zéro : pas montrée, le choix reste", keys() == "107 98 hk" and ns.LifeStarred(193))
STAT[193] = "1843"
for _, k in ipairs({ 107, 98, "hk", 193 }) do ns.LifeStar(k) end
check("toutes retirées : un choix aussi, l'accueil n'en montre aucune", keys() == "" and #ns.LifeChosen() == 0 and not ns.LifeStarred(107), keys())
ns.LifeStar(193); STAT[193] = nil
check("choisie mais à zéro : sur sa page, pas sur l'accueil", keys() == "" and #ns.LifeChosen() == 1 and ns.LifeChosen()[1].n == 0)
STAT[193] = "1843"
local me = ns.charKey; ns.charKey = "Autre Test-"
check("un autre personnage : celles de départ, pas le choix du premier", keys() == "107 98 hk 60", keys())
ns.charKey = me; ns.db.homeStars = nil
ns:SetConfort("homeLife", false); ns:ShowHub("home"); RunTimers()
check("réglage coupé : l'accueil ne les montre plus", not v.life[1]:IsShown())
ns:SetConfort("homeLife", true)
-- (01/01/2027, vérification) page ouverte : la réponse du jeu la redessine, elle ne redemande pas le temps de jeu en boucle
do
  local asked = 0
  RequestTimePlayed = function() asked = asked + 1; C_Timer.After(0.1, function() FireEvent("TIME_PLAYED_MSG", 3600, 60) end) end
  ns:ShowHub("stats"); for _ = 1, 12 do RunTimers() end
  check("temps de jeu : une seule demande, page ouverte", asked == 1, asked)
  local m = { played = 3600, playedAt = time() - 7 * 86400 }
  ns.db.homeStars = { ["Vieux-"] = { "107" } }; pcall(ns.ForgetChar, ns, "Vieux-"); check("personnage oublié : son choix aussi", ns.db.homeStars["Vieux-"] == nil); ns.db.homeStars = nil
  check("… réponse reçue : le temps passé depuis compte", ns.PlayedNow({ played = 3600, playedAt = time() - 60 }, true) == 3660)
  check("… autre personnage : jamais", ns.PlayedNow(m, false) == 3600)
  ns._CharMore().played = nil; ns:ShowHub("home"); RunTimers()
end

-- 3) La page
v.life[1]._scripts.OnClick(v.life[1]); ns:ShowHub("home"); RunTimers()
v.life[1]._scripts.OnClick(v.life[1]); RunTimers()
local hub = WFOHubFrame
check("un clic sur l'accueil l'ouvre", hub.page == "stats", hub.page)
local p = ns._EXTRA_VIEWS.stats
local function lines() local t = {} for _, l in ipairs(p.lines) do if l:IsShown() then t[#t + 1] = l.d.name .. "=" .. l.value._text end end return table.concat(t, " | ") end
check("rien en panne", p:IsShown() and not tostring(hub.free._text):find("pas pu", 1, true), hub.free._text)
check("en tête, celles de l'accueil", p.slots[1]:IsShown() and p.slots[1].value._text == BIG and p.slots[4].d.key == "60")
check("quatre sujets, six lignes chacun", #p.groups == 4 and #p.groups[1].lines == ns.LIFE_ROWS and ns.LIFE_ROWS == 6)
check("… les morts parmi elles, et aucune ligne à zéro tant qu'il y a mieux", (function() for _, l in ipairs(p.groups[1].lines) do if l.value._text == ns.BigNum(1204) or l.value._text == ns.BigNum(312) then return true end end end)())
check("toutes celles du jeu, sans les zéros", lines():find("Total des morts=312", 1, true) and not lines():find("noyade", 1, true), lines())
check("… et combien sont à zéro", (function() for _, c in ipairs(p.cards) do if c:IsShown() and c.note._text:find("^1 ") then return true end end end)())
check("sous-catégorie : sous le nom de la sienne", (function() for _, c in ipairs(p.cards) do if c.title._text == "Personnage › Morts" or EN then return true end end end)())
ns._StatsView.zero = true; ns:ShowHub("stats")
check("« Montrer celles à zéro »", lines():find("Morts par noyade=0", 1, true) ~= nil, lines())
ns._StatsView.zero = false; ns:ShowHub("stats")
-- (par son compteur, pas par sa place : une ligne à zéro laisse la sienne)
local function lineOf(k) for _, g in ipairs(p.groups) do for _, x in ipairs(g.lines) do if x.d and x.d.key == k and x:IsShown() then return x end end end end
local l, morts = lineOf("193"), lineOf("60")
check("la ligne du plus gros coup", l.d.key == "193")
morts._scripts.OnClick(morts)
check("un clic retire l'étoile des morts", keys() == "107 98 hk", keys())
l._scripts.OnEnter(l); l._scripts.OnClick(l); l._scripts.OnLeave(l)
check("un clic met celle du plus gros coup, la page suit", keys() == "107 98 hk 193" and p.slots[4].d.key == "193", keys())
local said
local N = ns.Notice; ns.Notice = function(t) said = t end
morts._scripts.OnClick(morts)
check("cinquième : un mot à l'écran, rien ne change", ns.isStr(said) and keys() == "107 98 hk 193", said)
ns.Notice = N
p.slots[4]._scripts.OnEnter(p.slots[4]); p.slots[4]._scripts.OnLeave(p.slots[4]); p.slots[4]._scripts.OnClick(p.slots[4])
check("un clic en haut la retire", keys() == "107 98 hk" and p.slots[4].d == false, keys())
-- La recherche filtre la page
hub.query = "mort"; ns:ShowHub("stats")
check("recherche : seulement ce qui correspond, zéros compris, sans le haut de la page", lines():find("noyade", 1, true) and not lines():find("Créatures", 1, true) and not p.slots[1]:IsShown() and not p.groups[1]:IsShown(), lines())
hub.query = "zzz"; ns:ShowHub("stats")
check("rien trouvé : une phrase le dit", lines() == "" and (p.allSub._text or "") ~= "")
hub.query = nil
-- Les adresses d'avant y mènent
for _, k in ipairs({ "ach:stats", "ach:stats:141", "her:stats" }) do ns:ShowHub("gear"); ns:ShowHub(k); check("ancienne adresse « " .. k .. " »", hub.page == "stats", hub.page) end
-- Le jeu n'en donne aucune
GetStatisticsCategoryList = nil
ns:ShowHub("stats")
check("le jeu n'en donne aucune : la page le dit, sans panne", lines() == "" and (p.allSub._text or "") ~= "" and not tostring(hub.free._text):find("pas pu", 1, true))
-- Son interrupteur
check("la page a son interrupteur", ns.PageOn("stats") == true)
ns.db.hiddenPages = { stats = true }
check("éteinte : plus dans le menu", ns.PageOn("stats") == false)
if EN then
  local t = { hub.pageTitle._text, hub.pageSub._text, p.homeHead._text, p.homeSub._text, p.allHead._text, p.slots[4].none._text }
  for _, k in ipairs(p.groups) do t[#t + 1] = k.title._text; for _, x in ipairs(k.lines) do t[#t + 1] = x.name._text end end
  print(table.concat(t, " | "))
end
if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("STATISTIQUES OK")
