-- Menu, épingles, recherche et commandes (31/12/2026, seconde vérification) : rien ne mène à une page disparue
dofile("tools/test/test_drakotan.lua")
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOTES = {}
ns.Notice = function(m) NOTES[#NOTES + 1] = tostring(m) end
ns:ShowHub("home")
local hub, HX = WFOHubFrame, ns.HubEnv.HX
local function pages(q) local t = {}; for _, x in ipairs((ns:FindAnything(q, nil, 40))) do t[#t + 1] = tostring(x.name) end return "|" .. table.concat(t, "|") .. "|" end
-- 1) La liste BiS se trouve par ses mots, et s'ouvre
for _, q in ipairs({ "bis", "liste bis", "best in slot" }) do check("recherche « " .. q .. " » : la liste BiS", pages(q):find("|Liste BiS|", 1, true) ~= nil, pages(q)) end
for _, x in ipairs((ns:FindAnything("liste bis", nil, 40))) do if x.name == "Liste BiS" then x.open() break end end
check("… un clic l'ouvre", hub.page == "gear" and hub.planTab == "bis", hub.page .. " " .. tostring(hub.planTab))
check("« mes 3 meilleures » : la page Améliorations", pages("mes 3 meilleures"):find("Améliorations", 1, true) ~= nil, pages("mes 3 meilleures"))
-- 2) Améliorations éteinte : la liste BiS reste
ns:SetConfort("page:upgrades", false)
ns:ShowHub("home"); SlashCmdList.WFOPTIMIZER("bis")
local shown = {}
for _, b in ipairs((ns._PlanFrame or {}).tabs or {}) do if b:IsShown() then shown[b.key] = true end end
check("« Améliorations » éteinte : l'onglet « Liste BiS » reste ouvert", hub.page == "gear" and hub.planTab == "bis" and shown.bis == true, hub.planTab)
ns:SetConfort("page:upgrades", true)
-- 3) Épingles et dernière page d'avant la réunion
ns.db.hubPins = { "bis", "talents", "best3", "bags", "gear" }
local p = {}
for _, x in ipairs(HX.pins()) do p[#p + 1] = x.key end
check("anciennes épingles reprises, sans doublon ni fantôme", table.concat(ns.db.hubPins, " ") == "talents upgrades bags gear" and #p == 4, table.concat(ns.db.hubPins, " "))
ns.db.hubPins = { "bis", "talents" }; HX.pins()
check("la page BiS épinglée devient Équipement", ns.db.hubPins[1] == "gear" and #ns.db.hubPins == 2, table.concat(ns.db.hubPins, " "))
ns:SetConfort("hubLastPage", true)
hub.page = false; ns.db.hubLastPage = "bis"
ns:ShowHub()
check("rouvrir sur la dernière page : Équipement, plus l'accueil", hub.page == "gear", hub.page)
ns:SetConfort("hubLastPage", false)
-- 4) /wfo suivi de mots : une recherche, même si le premier est une commande
local asked
local real = ns.SearchFor
ns.SearchFor = function(_, m) asked = m return true end
for _, m in ipairs({ "liste bis", "liste de courses", "sacs et banque" }) do
  asked = nil; SlashCmdList.WFOPTIMIZER(m)
  local any = #(ns:FindAnything(m)) > 0
  check("« /wfo " .. m .. " » : cherché" .. (any and "" or " (rien trouvé : la commande)"), (asked == m) == any, tostring(asked))
end
asked = nil; SlashCmdList.WFOPTIMIZER("sacs"); check("« /wfo sacs » seul : la page", asked == nil and hub.page == "bags", hub.page)
asked = nil; SlashCmdList.WFOPTIMIZER("sacs zzqxw"); check("mots introuvables : la commande, comme avant", asked == nil and hub.page == "bags")
-- (la commande et son nom de donjon, l'effacement des livres, l'aide de « lien » et « ensemble »)
local function run(m) asked = nil; SlashCmdList.WFOPTIMIZER(m); return asked end
check("« /wfo donjon stratholme » : cherché sans le mot « donjon »", run("donjon stratholme") == "stratholme", tostring(asked))
check("« /wfo raid coeur du magma » : pareil", run("raid coeur du magma") == "coeur du magma", tostring(asked))
for _, m in ipairs({ "livres reset", "livres effacer", "books clear", "books reset" }) do
  ns.ConfortChar().booksMarked = { [1] = true }
  check("« /wfo " .. m .. " » : efface les marques", run(m) == nil and ns.ConfortChar().booksMarked == nil, tostring(asked))
end
check("« /wfo lien stratholme » : cherche le nom seul", run("lien stratholme") == "stratholme", tostring(asked))
do
  local said, oP = "", ns.Print
  ns.Print = function(t) said = tostring(t) end
  check("« /wfo lien zzqxw » : l'exemple, pas une recherche vide", run("lien zzqxw") == nil and said:find("/wfo lien 13404", 1, true) ~= nil, said)
  said = ""
  check("« /wfo ensemble zzqxw pvp » : la liste des spés", run("ensemble zzqxw pvp") == nil and said:find("Quelle spé", 1, true) ~= nil, said)
  ns.Print = oP
end
ns.SearchFor = real
-- 5) Menu replié : la recherche le déplie, puis lui rend son choix
ns.db.navCollapsed = true
ns:ShowHub("home"); ns:SearchFor("talents")
check("recherche : le menu se déplie", not ns.db.navCollapsed)
ns:ShowHub("talents")
check("page suivante : le menu est replié comme avant", ns.db.navCollapsed == true)
ns:SearchFor("talents"); hub:Hide()
check("fenêtre fermée pendant la recherche : replié aussi", ns.db.navCollapsed == true)
ns.db.navCollapsed = nil
ns:ShowHub("home"); ns:SearchFor("talents"); ns:ShowHub("talents")
check("menu déplié : il le reste", not ns.db.navCollapsed)
-- 6) Plus aucun texte ne renvoie à un onglet disparu
local bad
ns._EachSetting(function(r) if (r.desc or ""):find("Progression ›", 1, true) or (r.desc or ""):find("l'onglet BiS", 1, true) then bad = r.key end end)
check("réglages : aucun chemin vers « Progression » ni « l'onglet BiS »", bad == nil, bad)
if fails > 0 then error(fails .. " échec(s)") end
print("MENU ET LIENS : OK")
