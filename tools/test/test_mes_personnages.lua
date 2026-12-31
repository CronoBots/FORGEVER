-- Page « Mes personnages » (23/12/2026) : une carte par personnage avec sa prochaine chose à faire, puis sa fiche en tuiles
-- (à faire, raids, métiers et recharges, état, réputations, équipement). Rien d'inventé : pas lu, « ? ».
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function GetNumSavedInstances() return 0 end
function IsResting() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); FireEvent("UPDATE_INSTANCE_INFO"); RunTimers()
local hub
local function find(key) for _, d in ipairs(hub.list) do if d.key == key then return d end end end
local function head(t) for _, d in ipairs(hub.list) do if d.header == t then return d end end end
local function errs() local n = 0; for k in pairs(ns.db.errLog or {}) do n = n + 1; print("  erreur : " .. k) end return n end

-- Une mage de niveau 60 et une guerrière de niveau 12
local T, MAGE, LOW = time(), "Alba Lune-", "Brune Croc-"
ns.db.chars[MAGE] = { class = "MAGE", level = 60, spec = "Mage – Givre", ilvl = 63, pct = 71, t = T - 3 * 86400 }
ns.db.chars[LOW] = { class = "WARRIOR", level = 12, spec = "Guerrier – Fureur", ilvl = 14, pct = 9, t = T - 5 * 3600 }
ns:MyChars()["Alba Lune"] = { class = "MAGE", race = "Troll", sex = 3, level = 60, profs = { { n = "Couture", r = 300, m = 300 }, { n = "Enchantement", r = 210, m = 225 } }, attAuto = { ony = true } }
ns.db.inv = ns.db.inv or {}
ns.db.inv[MAGE] = { bags = {}, bank = {}, mail = { [2589] = 20, [4306] = 3 }, money = 1234567, free = 3, size = 80, bankFree = 12, t = T - 3 * 86400,
  sales = { { id = 1, name = "Étoffe", n = 1, amount = 50000, eta = T - 60 }, { id = 2, name = "Soie", n = 1, amount = 30000, eta = T + 3000 } } }
ns.db.saves[MAGE] = { t = T - 3 * 86400, l = { { m = 2981, n = "Sommet d'Hyjal", at = T + 2 * 86400, raid = true, d = 13, k = 13 }, { m = 3052, n = "Saisons", at = T + 2 * 86400, raid = true, d = 2, k = 8 } } }
ns.db.charMore = ns.db.charMore or {}
ns.db.charMore[MAGE] = { level = 60, resting = true, zone = "Orgrimmar", t = T - 3 * 86400, reps = { [529] = 7, [576] = 5, [59] = 3 }, gear = { [1] = "|cffa335ee|Hitem:16914::::|h[Couronne]|h|r" } }
ns.db.charMore[LOW] = { level = 12, xp = 2000, xpMax = 8000, rested = 1000, resting = true, zone = "Mulgore", t = T, reps = {}, gear = {} }
ns.AllCooldowns = function() return { { who = "Alba Lune", mine = true, key = "moon", e = T - 10, label = "[Étoffe lunaire]" }, { who = "Autre Joueur", mine = false, key = "moon", e = T - 10, label = "[Étoffe lunaire]" } } end
ns:ShowHub("chars"); RunTimers(); hub = WFOHubFrame
-- Tuiles de la fiche (captures du 31/12/2026 : un bandeau blanc couvrait leur moitié basse) : sur une ligne qui n'a
-- encore jamais servi de carte, le bandeau, le repère de tâche et les repères de la carte d'un personnage, tout juste
-- créés, restent cachés (une texture neuve est visible tant qu'on ne la cache pas)
do
  local fresh
  for _, r in ipairs(hub.rows) do if not rawget(r, "cardF") then fresh = r break end end
  check("une ligne encore jamais dessinée en carte", fresh ~= nil)
  if fresh then
    ns._Card(fresh, { cell = 3, cellH = 50, draw = ns._DrawTile, title = "Dépeçage", sub = "au maximum", icon = "i", tileRight = "300 / 300", part = 1 })
    local x = rawget(fresh.cardF, "charP")
    local up = {}
    for k, t in pairs({ strip = x.strip, icon = x.icon, task = x.task, right = x.right, small = x.small }) do if rawget(t, "_shown") ~= false then up[#up + 1] = k end end
    table.sort(up)
    check("tuile neuve : rien de la carte d'un personnage n'y est montré", #up == 0, table.concat(up, " "))
    check("tuile neuve : sa barre, elle, est montrée", rawget(x.track, "_shown") == true and rawget(x.fill, "_shown") == true)
    ns._Card(fresh, {})
  end
end
check("page ouverte sans erreur", hub.page == "chars" and errs() == 0)
local me, a, b = find("char:" .. ns.charKey), find("char:" .. MAGE), find("char:" .. LOW)
check("trois cartes, toi en tête", hub.list[1] == me and hub.list[2] == a and hub.list[3] == b)
check("ta fiche ouverte au départ", hub.selKey == "char:" .. ns.charKey and head("À faire maintenant"))

-- La mage : or au courrier d'abord, le reste derrière
check("prochaine chose : l'or au courrier", a.ch.task.kind == "gold" and tostring(a.ch.task.right):find("5", 1, true), a.ch.task.kind)
check("raids : un fait sur trois", a.ch.facts[1][2] == "1 fait sur 3", a.ch.facts[1][2])
check("portrait de sa race, dernière connexion", a.ch.race == "Troll" and a.ch.foot:find("Orgrimmar", 1, true) and a.ch.foot:find("il y a 3 jours", 1, true), a.ch.foot)
a.onClick(); RunTimers()
check("clic : sa fiche", hub.selKey == "char:" .. MAGE and head("À faire avec Alba Lune") and errs() == 0)
local order = {}
for _, d in ipairs(hub.list) do local k = tostring(d.key):match("^task:(.+)"); if k then order[#order + 1] = k end end
check("l'ordre : or, recharge, raids, courrier, équipement", table.concat(order, ",") == "gold,cd,raid,mail,gear", table.concat(order, ","))
check("raids : fait, commencé, libre", find("craid:2981").tileRight == "Fait" and find("craid:3052").tileRight == "Commencé" and find("craid:249").tileRight == "Libre", find("craid:249").tileRight)
check("métiers : au maximum, et ce qui manque", find("cprof:Couture").sub == "au maximum" and find("cprof:Enchantement").sub == "encore 90 points" and find("cprof:Enchantement").part == 0.7, find("cprof:Enchantement").sub)
check("icône du métier", tostring(find("cprof:Couture").icon):find("Tailoring", 1, true), find("cprof:Couture").icon)
check("recharge prête", find("ccd:moon").tileRight == "Prêt")
check("or, et ventes en route", find("cgold").sub:find("en route", 1, true), find("cgold").sub)
check("sacs presque pleins : en rouge", find("cbags").titleColor and find("cbags").sub == "12 à la banque")
check("réputations : les bonnes seulement, la plus haute d'abord", head("Réputations").count == 2 and find("crep:529") and not find("crep:59"))
check("équipement porté", find("cgear:1") and find("cgear:1").id == 16914 and find("cgear:1").sub == "Tête")
check("préparer pour lui, d'un clic", find("task:gear").onClick ~= nil and find("task:raid").onClick == nil)
find("task:gear").onClick(); check("la liste BiS de sa classe (page Équipement), pour lui", hub.page == "gear" and hub.planTab == "bis" and hub.topClass == "MAGE" and ns:PlanForKey() == MAGE, tostring(hub.page) .. " " .. tostring(hub.topClass))
ns.PlanAs(nil, "chars"); RunTimers()

-- Bas niveau : expérience et repos, pas de raids ; jamais « Prêt » d'un autre joueur
b = find("char:" .. LOW)
check("bas niveau : son expérience", b.ch.facts[1][2] == "25 %" and b.ch.part == 0.25 and b.ch.task.kind == "level", b.ch.facts[1][2])
b.onClick(); RunTimers()
check("bas niveau : pas de raids", not head("Raids de la semaine") and find("cxp").part == 0.25)
check("les recharges des autres joueurs n'y sont pas", ns._HeroFrame.stats[3].value._text == "1", ns._HeroFrame.stats[3].value._text)

-- Un raid jamais lu ne se dit pas libre
ns.db.saves[MAGE] = nil; ns:ShowHub("chars")
check("raids pas encore lus : dit en clair, pas « ? »", find("char:" .. MAGE).ch.facts[1][2] == "pas encore lus")

-- Détail coupé et rien de gardé : la page le propose
ns:SetConfort("charDetail", false); ns.db.charMore[ns.charKey] = nil
find("char:" .. ns.charKey).onClick(); RunTimers()
check("détail pas gardé : proposé", find("cmore") and find("cmore").onClick)
find("cmore").onClick(); RunTimers()
check("un clic l'active", ns:ConfortOn("charDetail") and not find("cmore") and find("cplace"))
check("depuis", ns.AgoText(T - 90 * 60) == "il y a 1 h" and ns.AgoText(T - 30 * 3600) == "hier" and ns.AgoText(0) == "jamais lu")
-- Une autre page après celle-ci : les lignes redeviennent des lignes
ns:ShowHub("reps"); RunTimers(); ns:ShowHub("guild"); RunTimers(); ns:ShowHub("chars"); RunTimers()
check("aucune erreur en changeant de page", errs() == 0)
print(fails == 0 and "TOUT OK" or (fails .. " échec(s)")); if fails > 0 then os.exit(1) end
