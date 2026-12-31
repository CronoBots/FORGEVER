-- Recherche unique : page, donjon, boss, objet, recette, quête, réglage, set et membre de la guilde depuis la barre de
-- l'en-tête ; le plus proche d'abord, Entrée l'ouvre, flèches, Échap ; une page qui filtre elle-même continue de filtrer
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
local sb = hub.searchBox
rawset(sb, "SetText", function(self, t) self._text = t; self._scripts.OnTextChanged(self, false) end)
local function typed(t) sb._text = t; sb._scripts.OnTextChanged(sb, true); RunTimers() end
local function panel() return ns._FindPanel end
local function first() return panel() and panel():IsShown() and panel().list[1] or {} end
local function show(list) local t = {}; for i, x in ipairs(list) do t[i] = tostring(x.kind) .. ":" .. tostring(x.name or x.id) end return table.concat(t, " | ") end
local function find(kind, q) local l = ns:FindAnything(q); for _, x in ipairs(l) do if x.kind == kind then return x, l end end return nil, l end

-- Classement
check("exact, début, début de mot, dedans, mots séparés, rien", ns._FindRank("Crown", "crown") == 0 and ns._FindRank("Crown of Fire", "crown") == 1 and ns._FindRank("Fire Crown", "crown") == 2
  and ns._FindRank("Uncrowned", "crown") == 3 and ns._FindRank("Fire of Crown", "crown fire") == 4 and ns._FindRank("Fire", "crown") == nil)
check("accents et majuscules ignorés", ns._FindRank("Équipement", "equip") == 1 and ns._FindRank("L'Épée", "epee") == 2)
-- (30/12/2026) une faute de frappe pardonnée, seulement quand rien ne correspond
do
  local N = ns._FindNear1
  check("presque pareil : lettre changée, en trop, en moins, inversées", N("talents", "talants") and N("talents", "talentss") and N("talents", "talnts") and N("talents", "tlaents") and N("talents", "talents"))
  check("deux fautes, ou un autre mot : non", not N("talents", "tolants") and not N("talents", "tal") and not N("donjons", "talents"))
  check("recherche normale : la faute ne trouve rien", ns._FindRank("Talents", "talants") == nil)
  check("faute pardonnée : rang 5, aussi sur le début d'un mot", ns._FindRank("Talents", "talants", nil, true) == 5 and ns._FindRank("Réputations", "reputaton", nil, true) == 5 and ns._FindRank("Hôtel des ventes", "hotl vente", nil, true) == 5)
  check("… mot trop court, ou mot sans rapport : rien", ns._FindRank("Talents", "tol", nil, true) == nil and ns._FindRank("Talents", "talants zzzz", nil, true) == nil)
  check("… un mot au moins doit être dans le nom lui-même", ns._FindRank("Sacs", "talants", "talents arbre", true) == nil)
  local exact = select(4, ns:FindAnything("talents"))
  local l, n, _, near = ns:FindAnything("talants")
  local page
  for _, x in ipairs(l) do if x.kind == "Page" and tostring(x.name):find("Talents", 1, true) then page = x end end
  check("« talants » : la page Talents est proposée, dite proche", page ~= nil and near == true and exact == false, n)
  ns:SetConfort("findNear", false)
  local l2, _, _, near2 = ns:FindAnything("talants")
  check("réglage coupé : rien de proposé", #l2 == 0 and near2 == false, #l2)
  ns:SetConfort("findNear", true)
  check("réglage : allumé au départ", ns.ConfortRow("findNear").def == true)
end

-- Chaque sorte se trouve, et s'ouvre au bon endroit
local function kindTest(kind, q, after)
  local x, l = find(kind, q)
  check(kind .. " : « " .. q .. " »", x ~= nil, show(l))
  if x then x.open(); RunTimers(); local ok, info = after(x); check(kind .. " : ouvert au bon endroit", ok, info) end
end
kindTest("Page", "transmog", function() return hub.page == "transmog", hub.page end)
kindTest("Page", "craft", function() return hub.page == "profs", hub.page end)
kindTest("Page", "lockout", function() return hub.page == "saves", hub.page end)
kindTest("Guilde", "vitrine", function() return hub.page == "guild" and hub.gtab == "showcase", hub.gtab end)
local zid, npc, bossName
for z, v in pairs(ns:InstanceIndex()) do if ns:InstanceOpen(z) then for n in pairs(v.bosses) do local nm = ns.NpcName(n); if nm and #nm > 8 and (not bossName or nm < bossName) then zid, npc, bossName = z, n, nm end end end end
kindTest("Boss", bossName, function() return hub.page == "instances" and hub.instBoss == npc and hub.instTab == "boss", tostring(hub.instBoss) .. " " .. tostring(npc) end)
kindTest(ns.IsRaidInstance(zid) and "Raid" or "Donjon", ns.InstanceName(zid), function() return hub.page == "instances" and hub.instSel == zid, hub.instSel end)
local qz, quest
for z in pairs(ns:InstanceIndex()) do for _, x in ipairs(ns:InstanceQuests(z)) do if #x.name > 12 and (not quest or x.name < quest.name) then qz, quest = z, x end end end
kindTest("Quête", quest.name, function(x) return hub.page == "instances" and hub.instTab == "quests" and x.name == quest.name and tonumber(hub.instQuest) ~= nil, hub.instQuest end)
kindTest("Réglage", "réparer", function(x) return hub.page == "settings" and hub.side == "perso" and ns._ConfortPage.focus ~= false and x.name:find("épar") ~= nil, tostring(hub.page) .. " " .. tostring(ns._ConfortPage.focus) end)
kindTest("Réglage", "butin rapide", function() return hub.page == "settings" and ns._ConfortPage.cat == "butin", ns._ConfortPage.cat end)
kindTest("Transmo", "ensemble corrompu en cuir", function() return hub.page == "transmog" and hub.tmogSel == "name:Wicked Leather:2", tostring(hub.tmogSel) end)
ns:ShowHub("home")
local crown; for id, en in pairs(ns.ITEMS_NAME) do if en:find("Crown") and ns.DBItem(id) and ns:CanWear(ns.DBItem(id)) and (not crown or en < crown) then crown = en end end
kindTest("Objet", crown, function(x) return hub.page == "lookup" and hub.selKey == "i" .. x.id and hub.detailShown, tostring(hub.selKey) end)
local rec; for _, e in ipairs(ns:RecipeBook(164)) do if ns:RecipeOpen(e.r) and #ns:RecipeTitle(e) > 8 then rec = e break end end
ns:ShowHub("home")
kindTest("Recette", ns:RecipeTitle(rec), function() return hub.page == "profs" and hub.profTab == "book", hub.profTab end)
kindTest("Membre", "thrallia", function() return hub.page == "guild" and hub.gtab == "members" and tostring(hub.gMember):find("Thrallia", 1, true), hub.gMember end)

-- La liste sous la barre
ns:ShowHub("home"); RunTimers()
check("une lettre : pas de liste", (function() typed("c") return not (panel() and panel():IsShown()) end)())
typed("crown")
check("la page affichée ne change pas", hub.page == "home" and hub.query == nil and sb._text == "crown", hub.page)
check("liste ouverte, 8 lignes au plus, plus « Voir les … objets »", panel():IsShown() and #panel().list >= 2 and #panel().list <= 9 and panel().list[#panel().list].name:find("^Voir les %d+ objets") ~= nil, show(panel().list))
ns:RefreshHub(); RunTimers()
check("page rafraîchie : le mot tapé reste", sb._text == "crown" and panel():IsShown())
local second = panel().list[2]
sb._scripts.OnArrowPressed(sb, "DOWN"); check("flèche bas : deuxième ligne", panel().sel == 2)
sb._scripts.OnArrowPressed(sb, "UP"); sb._scripts.OnArrowPressed(sb, "UP"); check("flèche haut depuis la première : la dernière", panel().sel == #panel().list)
sb._scripts.OnEnterPressed(sb); RunTimers()
check("Entrée : tous les objets, recherche reprise", hub.page == "lookup" and hub.query == "crown" and not panel():IsShown(), hub.page)
ns:ShowHub("home"); typed("crown"); sb._scripts.OnEscapePressed(sb); RunTimers()
check("Échap : tout s'efface, la page reste", sb._text == "" and not panel():IsShown() and hub.page == "home" and hub.find == false)
typed("transmo"); sb._scripts.OnEnterPressed(sb); check("Entrée : la première ligne s'ouvre", hub.page == "transmog", hub.page)
ns:ShowHub("home"); sb._text = "transmo"; sb._scripts.OnTextChanged(sb, true); sb._scripts.OnEnterPressed(sb); RunTimers()
check("Entrée sans attendre : pareil", hub.page == "transmog" and not panel():IsShown(), hub.page)
ns:ShowHub("home"); typed("zzqqxx"); check("rien trouvé : dit", panel():IsShown() and panel().head._text:find("Rien trouvé", 1, true) ~= nil, panel().head._text)
ns:ShowHub("gear"); check("autre page : liste refermée, barre vide", not panel():IsShown() and sb._text == "" and hub.find == false)

-- Une page qui filtre elle-même
ns:ShowHub("lookup"); typed("crown")
-- (24/12/2026, demande : les objets doivent aussi être proposés pendant la frappe ; avant, seulement le reste de l'addon)
check("page « Tous les objets » : elle filtre, et les objets sont proposés pendant la frappe", hub.page == "lookup" and hub.query == "crown" and panel():IsShown()
  and show(panel().list):find("Objet:", 1, true) ~= nil and not show(panel().list):find("Voir les", 1, true), show(panel().list))
sb._scripts.OnEnterPressed(sb); check("Entrée y garde la recherche", hub.page == "lookup" and hub.query == "crown")
ns:ShowHub("settings:perso"); typed("transmo"); check("réglages : ailleurs dans l'addon", panel():IsShown() and panel().own and panel().list[1].kind == "Page", panel().head._text)
panel().rows[1]._scripts.OnClick(panel().rows[1]); check("clic : ouvre la page", hub.page == "transmog")
-- Pages réunies sous une même ligne du menu (22/12/2026) : toutes trouvées, avec leur place dans le menu
for _, v in ipairs({ { "campement", "camp", "Métiers › À apprendre" }, { "maîtres et rangs", "masters", "Métiers › À apprendre" }, { "faveur", "favor", "Métiers › À apprendre" },
  { "ensemble complet", "fullset", "Équipement › Améliorations" }, { "objets à venir", "upcoming", "Équipement › Améliorations" }, { "réputations", "reps", "Personnage › Réputations" },
  { "aperçu 3d", "g:showcase", "Guilde › Membres" }, { "disponibilités", "g:avail", "Guilde › Prochains raids" } }) do
  ns:ShowHub("home"); typed(v[1])
  local x; for _, l in ipairs(panel().list or {}) do if not x and l.sub and l.sub:find(v[3], 1, true) == 1 then x = l end end
  if x then x.open() end
  check("« " .. v[1] .. " » : trouvée, sa place dite, la page s'ouvre", x and ns.HubEnv.HX.curKey() == v[2], (x and x.sub or show(panel().list)) .. " · " .. tostring(ns.HubEnv.HX.curKey()))
end
-- (30/12/2026) « /wfo quelques mots » : ce n'est pas une commande, la recherche part avec ces mots
do
  local said = {}
  local oldPrint = ns.Print
  ns.Print = function(t) said[#said + 1] = tostring(t) end
  ns:ShowHub("home"); WFOHubFrame:Hide()
  SlashCmdList.WFOPTIMIZER("hauts faits")
  check("/wfo hauts faits : la fenêtre s'ouvre, les mots dans la recherche", WFOHubFrame:IsShown() and WFOHubFrame.searchBox:GetText() == "hauts faits" and #said == 0, WFOHubFrame.searchBox:GetText())
  local got = false
  for _, l in ipairs(panel().list or {}) do if tostring(l.name):find("Hauts faits", 1, true) then got = true end end
  check("… et ses résultats dessous", panel():IsShown() and got)
  SlashCmdList.WFOPTIMIZER("zz")
  check("/wfo zz : trop court pour une recherche, la commande est dite inconnue", #said == 1 and said[1]:find("inconnue", 1, true) ~= nil, said[1])
  check("ns:SearchFor : rien sans mots", ns:SearchFor("") == false and ns:SearchFor(nil) == false)
  ns.Print = oldPrint
end
-- Anglais : un réglage se trouve par son nom anglais
ns.db.lang = "en"; ns.LANG = "en"
check("réglages en anglais", ns.Matches("Réglages", "settings") or ns.Tr("Réglages") == "Réglages")
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
