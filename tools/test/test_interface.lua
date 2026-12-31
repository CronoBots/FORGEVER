-- Interface (22/12/2026) : Précédent et Suivant, pages épinglées, pages vides, taille du texte, signes, comparaison de deux
-- objets, visite du premier lancement, barre d'infos cachée en champ de bataille
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and ("  → " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns.db.usageMode = "all"
local E = ns.HubEnv
local HX = E.HX

-- Visite : une fois, à la première ouverture d'un nouveau joueur
ns:ShowHub("home"); RunTimers()
local bub, st = ns._Tour()
check("nouveau joueur : la visite s'ouvre à la première ouverture", bub and bub:IsShown() and st == 1)
for i = 2, 4 do bub.next._scripts.OnClick(bub.next); check("étape " .. i, select(2, ns._Tour()) == i and bub:IsShown()) end
bub.next._scripts.OnClick(bub.next)
check("terminée", not bub:IsShown() and ns.db.tourDone == true)
ns:ShowHub("gear")
check("… et ne revient pas", not bub:IsShown())
ns.ConfortRow("help:tour").run(); check("à revoir depuis l'Aide", bub:IsShown() and select(2, ns._Tour()) == 1)
bub.skip._scripts.OnClick(bub.skip); check("« Passer » la ferme", not bub:IsShown())

-- Précédent, Suivant
local hub = E.hub
ns:ShowHub("home"); ns:ShowHub("gear"); ns:ShowHub("talents")
local n = HX.nav
check("sur la dernière page : pas de suivante", n.prev.disabled == false and n.next.disabled == true)
n.prev._scripts.OnClick(n.prev); check("précédent : Équipement", hub.page == "gear" and n.next.disabled == false, hub.page)
n.prev._scripts.OnClick(n.prev); check("encore : l'accueil", hub.page == "home", hub.page)
n.next._scripts.OnClick(n.next); check("suivant : Équipement", hub.page == "gear", hub.page)
local h0 = #ns._HubHistory()
ns:ShowHub("gear"); check("même page redessinée : rien de noté", #ns._HubHistory() == h0)
ns:ShowHub("bags"); check("autre page après un retour : la suite est oubliée", n.next.disabled == true and select(1, ns._HubHistory())[#ns._HubHistory()].key == "bags")
ns:ShowHub("settings"); n.prev._scripts.OnClick(n.prev); check("des réglages, retour aux sacs", hub.page == "bags", hub.page)
ns:ShowHub("instances")
local zid = next(ns.INSTANCE_INFO)
hub.instSel = zid; ns:ShowHub("instances")
n.prev._scripts.OnClick(n.prev); check("fiche d'un donjon : retour à la liste", hub.page == "instances" and not hub.instSel)
n.next._scripts.OnClick(n.next); check("… et de nouveau la fiche", hub.instSel == zid)
hub.instSel = false
-- (30/12/2026) boutons latéraux de la souris : prêtés à la fenêtre tant que la souris est dessus, hors combat
do
  local binds, over, fight = {}, true, false
  SetOverrideBindingClick = function(_, _, key, name) binds[key] = name end
  ClearOverrideBindings = function() binds = {} end
  InCombatLockdown = function() return fight end
  hub.IsMouseOver = function() return over end
  local tick = hub.mouseNav._scripts.OnUpdate
  tick(hub.mouseNav, 0.2)
  check("souris sur la fenêtre : boutons latéraux prêtés", binds.BUTTON4 == "FORGEVERNavPrev" and binds.BUTTON5 == "FORGEVERNavNext")
  ns:ShowHub("gear"); ns:ShowHub("bags")
  FORGEVERNavPrev._scripts.OnClick(FORGEVERNavPrev); check("bouton arrière : la page d'avant", hub.page == "gear", hub.page)
  FORGEVERNavNext._scripts.OnClick(FORGEVERNavNext); check("bouton avant : on repart", hub.page == "bags", hub.page)
  over = false; tick(hub.mouseNav, 0.2); check("souris sortie : boutons rendus au jeu", next(binds) == nil)
  over = true; tick(hub.mouseNav, 0.2); FireEvent("PLAYER_REGEN_DISABLED")
  check("combat : rendus tout de suite", next(binds) == nil)
  fight = true; tick(hub.mouseNav, 0.2); check("en combat : jamais prêtés", next(binds) == nil)
  fight = false; ns:SetConfort("hubMouseNav", false); tick(hub.mouseNav, 0.2)
  check("réglage coupé : jamais prêtés", next(binds) == nil)
  ns:SetConfort("hubMouseNav", true); tick(hub.mouseNav, 0.2); hub.mouseNav._scripts.OnHide(hub.mouseNav)
  check("fenêtre fermée : rendus", next(binds) == nil)
  hub.IsMouseOver = nil
end
ns:SetConfort("hubHistory", false); check("coupés : plus de boutons", not n.prev:IsShown()); ns:SetConfort("hubHistory", true)

-- Pages épinglées
ns:ShowHub("talents")
check("étoile à côté du titre", n.star:IsShown() and n.star.key == "talents")
n.star._scripts.OnClick(n.star)
check("épinglée", ns.db.hubPins[1] == "talents")
local cards = ns._HomeCards()
check("en tête de l'accueil, six cartes toujours", cards[1].page == "talents" and #cards == 6, cards[1].page)
HX.togglePin("fullset"); cards = ns._HomeCards()
check("page sans carte à elle : la sienne", cards[2].page == "fullset" and cards[2].title ~= "" and cards[2].hint == "Page épinglée", cards[2].page)
local two = 0; for _, c in ipairs(cards) do if c.page == "talents" then two = two + 1 end end
check("jamais deux fois la même", two == 1)
for _, k in ipairs({ "bags", "chars", "transmog" }) do HX.togglePin(k) end
HX.togglePin("reps"); check("cinq au plus", #ns.db.hubPins == 5)
HX.togglePin("talents"); check("retirée", ns._HomeCards()[1].page == "fullset")
HX.togglePin("home"); check("l'accueil ne s'épingle pas", #ns.db.hubPins == 4)
ns:ShowHub("home"); check("accueil : pas d'étoile", not n.star:IsShown())
ns:SetConfort("hubPins", false); check("coupées : cartes habituelles", ns._HomeCards()[1].page ~= "fullset"); ns:SetConfort("hubPins", true)
ns.db.hubPins = {}
-- (31/12/2026) une épingle posée sur l'ancienne vue « Mes 3 meilleures » suit la page Améliorations, sans doublon
ns.db.hubPins = { "best3", "talents", "upgrades" }; ns._HomeCards()
check("ancienne épingle « best3 » : la page Améliorations, une seule fois", #ns.db.hubPins == 2 and ns.db.hubPins[1] == "talents" and ns.db.hubPins[2] == "upgrades", table.concat(ns.db.hubPins, " "))
ns.db.hubPins = { "best3" }; ns._HomeCards()
check("… seule : remplacée", ns.db.hubPins[1] == "upgrades" and #ns.db.hubPins == 1)
ns.db.hubPins = {}

-- Menu de gauche : icônes aussi quand il est déplié ; accueil rempli par les dernières pages, puis d'autres à voir
ns.db.navCollapsed = nil
local function lines() local t = {}; for _, o in ipairs(hub.topNav.row) do t[#t + 1] = o.b and o.b.key or o.head and "#" or "|" end return table.concat(t, " ") end
ns:ShowHub("gear")
local noIcon = 0
for _, o in ipairs(hub.topNav.row) do if o.b and not (o.b.icon:IsShown() and o.b.label:IsShown()) then noIcon = noIcon + 1 end end
check("déplié : chaque ligne a son icône et son nom", noIcon == 0, noIcon)
ns:ShowHub("talents"); ns:ShowHub("bags"); ns:ShowHub("home")
check("accueil : les dernières pages d'abord", lines():find("^home # bags talents gear") ~= nil, lines())
local nl, seenK, twice = 0, {}, false
for _, o in ipairs(hub.topNav.row) do if o.b then nl = nl + 1; twice = twice or seenK[o.b.key] or false; seenK[o.b.key] = true end end
check("dix lignes au plus après le personnage, aucune deux fois", nl >= 9 and nl <= 11 and not twice, lines())
seenK = hub.topNav.row[3].b; seenK._scripts.OnClick(seenK, "LeftButton"); check("un clic ouvre la page", hub.page == "bags", hub.page)
local headsUp = 0; for _, h in ipairs(hub.topNav.heads) do if h:IsShown() then headsUp = headsUp + 1 end end
check("ailleurs (Sacs, chez le personnage) : seulement les titres de ses groupes", headsUp == 4, headsUp)
ns:ShowHub("gear"); headsUp = 0; for _, h in ipairs(hub.topNav.heads) do if h:IsShown() then headsUp = headsUp + 1 end end
check("un onglet sans groupes titrés : plus de titres", headsUp == 0, headsUp)
ns:SetConfort("hubRecent", false); ns:ShowHub("home"); check("coupé : ton personnage seul", lines() == "home", lines()); ns:SetConfort("hubRecent", true)

-- Pages vides : un bouton mène plus loin
ns.db.wishlist = nil
ns:ShowHub("wish")
check("souhaits vides : un bouton", HX.emptyBtn and HX.emptyBtn:IsShown() and HX.emptyBtn.text:GetText() == ns.Tr("Voir mes améliorations"), HX.emptyBtn and HX.emptyBtn.text:GetText())
if HX.emptyBtn then HX.emptyBtn._scripts.OnClick(HX.emptyBtn) end
check("… qui ouvre les améliorations", hub.page == "upgrades", hub.page)
hub.query = "zzzzqq"; ns:ShowHub("lookup"); hub.query = "zzzzqq"; ns:ShowHub("lookup")
check("recherche sans résultat : l'effacer", HX.emptyBtn:IsShown() and HX.emptyBtn.text:GetText() == ns.Tr("Effacer la recherche"), HX.emptyBtn.text:GetText())
HX.emptyBtn._scripts.OnClick(HX.emptyBtn); check("effacée", (hub.query or "") == "")

-- Tous les messages prévus existent encore, et leurs boutons sont traduits
local src = ""
for _, f in ipairs({ "HubPerso", "HubEnsembles" }) do local h = io.open("FORGEVER/" .. f .. ".lua", "rb"); src = src .. h:read("*a"); h:close() end
local lost = {}
for _, e in ipairs(HX.EMPTY) do
  if not src:find(e[1], 1, true) then lost[#lost + 1] = e[1] end
  if type(e[3]) == "string" and not HX.leftEntry(e[3]) and not HX.leftEntry(HX.leftKey(e[3])) then lost[#lost + 1] = e[3] end
end
check("chaque message et sa page existent", #lost == 0, table.concat(lost, " | "))

-- Taille du texte : ce qui se lit grandit, pas les grands titres
check("tailles", HX.textSize(12) == 12)
ns:SetConfort("hubText", 2)
check("très grande : 12 → 14, 24 inchangé, 7 inchangé", HX.textSize(12) == 14 and HX.textSize(24) == 24 and HX.textSize(7) == 7)
ns:SetConfort("hubText", 0); check("retour à la normale", HX.textSize(12) == 12)

-- Signes en plus des couleurs
check("signes coupés au départ", HX.signed("+3.2") == "+3.2")
ns:SetConfort("colorSigns", true)
check("▲ un gain, ▼ une perte, rien ailleurs", HX.signed("+3.2") == "▲ +3.2" and HX.signed("-1.0") == "▼ -1.0" and HX.signed("12/20") == "12/20" and HX.signed(nil) == nil)
ns:SetConfort("colorSigns", false)

-- Comparer
local up
for _, r in ipairs(ns:BestInGame(3)) do if r.list and r.list[2] then up = r break end end
check("des améliorations à comparer", up ~= nil)
if up then
  local a, b = "wfo:" .. up.list[1].d.id, "wfo:" .. up.list[2].d.id
  E.showDetail({ id = up.list[1].d.id })
  local cb = ns._CompareButton()
  check("bouton dans le détail d'un objet", cb and cb:IsShown())
  cb._scripts.OnClick(cb)
  local w, A, B = ns._CompareWindow()
  check("fenêtre ouverte sur cet objet", w and w:IsShown() and A == a, A)
  ns:CompareItem(b); w, A, B = ns._CompareWindow()
  check("deuxième objet à droite, le premier reste", A == a and B == b, tostring(A) .. " " .. tostring(B))
  check("le gagnant est nommé", w.verdict:GetText():find("%S") ~= nil, w.verdict:GetText()); print("   " .. w.verdict:GetText())
  local gold = 0
  for _, l in ipairs(w.lines) do for c = 1, 2 do if l[c]:IsShown() and (l[c]:GetText() or ""):find("▲", 1, true) then gold = gold + 1 end end end
  check("la plus forte valeur marquée", gold > 0, gold)
  for _, l in ipairs(w.lines) do if l.k:IsShown() then print("   " .. l.k:GetText() .. " | " .. l[1]:GetText() .. " | " .. l[2]:GetText()) end end
  E.setDetail(nil); check("sans objet : pas de bouton", not cb:IsShown())
end
check("un objet qui ne s'équipe pas : rien", ns:CompareItem("wfo:6948") == false)

-- Barre d'infos : cachée en champ de bataille, de retour à la sortie
local kind = "none"
IsInInstance = function() return kind ~= "none", kind end
ns:SetConfort("infoBar", true)
local bar = ns._InfoBar()
check("barre visible dehors", bar and bar:IsShown())
kind = "pvp"; FireEvent("PLAYER_ENTERING_WORLD"); check("cachée en champ de bataille", not bar:IsShown())
ns:SetConfort("infoBarBG", false); check("réglage coupé : visible aussi là", bar:IsShown())
ns:SetConfort("infoBarBG", true); check("rallumé : cachée", not bar:IsShown())
kind = "none"; FireEvent("PLAYER_ENTERING_WORLD"); check("de retour à la sortie", bar:IsShown())
kind = "party"; FireEvent("PLAYER_ENTERING_WORLD"); check("en donjon : elle reste", bar:IsShown())
if fails > 0 then print(fails .. " ÉCHEC(S)") else print("INTERFACE OK") end
