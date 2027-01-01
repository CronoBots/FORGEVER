-- Accueil (01/01/2027, maquette validée) : ton personnage sans décor, ses caractéristiques et ses statistiques de jeu ; « À faire
-- maintenant » (le plan, trois choses, toute la liste) ; « Tes progrès » ; six raccourcis. En anglais, rien ne reste en français
dofile("tools/test/wowmock.lua")
EN = os.getenv("ACCUEIL_EN")
if EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local function shown(t) local n = {} for _, r in ipairs(t) do if r._shown ~= false and type(rawget(r, "d")) == "table" then n[#n + 1] = r end end return n end
local function hover(b) b._scripts.OnEnter(b); b._scripts.OnLeave(b) end

ns.db.history = { [ns.charKey] = { { d = "2026-12-19", pct = 40, ilvl = 50, lvl = 60 }, { d = "2026-12-20", pct = 44, ilvl = 51.5, lvl = 60 } } }
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
local v = hub.homeView
check("la page s'affiche", v and v:IsShown() and not tostring(hub.free._text):find("pas pu", 1, true), hub.free._text)
check("ni titre, ni boutons, ni bande vide au-dessus", not hub.pageTitle:IsShown() and not hub.toolButtons[1])
check("ton nom complet", (v.hero.name._text or ""):find("Drakotan", 1, true) ~= nil, v.hero.name._text)
do
  local w, h = ns._ArmoryModelSize()
  local m, gw, gh = v.hero.model, nil, nil
  m.SetSize = function(_, x, y) gw, gh = x, y end
  ns:ShowHub("home"); RunTimers()
  check("personnage : les proportions de la page Équipement", gw and gh and gh > 300 and math.abs(gw / gh - w / h) < 0.001, tostring(gw) .. " x " .. tostring(gh) .. " / " .. h)
end
-- Le niveau d'objet : la part du meilleur équipement et les derniers jours sont dans son infobulle
do
  local realP = ns.Progress
  ns.Progress = function() return { pct = 44, best = 100, score = 44, ilvl = 51.5 } end
  local o = ns._CombatStats()[1]
  check("niveau d'objet en tête, à la virgule du jeu", o and o.key == "ilvl" and o.value == (EN and "51.5" or "51,5"), o and o.value)
  check("… la part du meilleur équipement, et les deux derniers jours", o and #o.tip == 3 and o.tip[1][1]:find("^44 %%") ~= nil and o.tip[3][1] == "20/12" and o.tip[3][2]:find("44 %", 1, true) ~= nil, o and #o.tip)
  ns:ShowHub("home"); RunTimers()
  check("… à l'écran, et se survole", v.hero.stats[1]:IsShown() and v.hero.stats[1].value._text == o.value, v.hero.stats[1].value._text)
  hover(v.hero.stats[1])
  ns.Progress = realP
end

-- À faire maintenant : le plan, trois choses, et toute la liste d'un clic
local p = v.plan
check("le plan : une pièce à aller chercher, et ses étapes numérotées", p:IsShown() and type(p.d) == "table" and p.d.item and (p.title._text or "") ~= "" and p.steps[1]:IsShown() and p.steps[1].n._text == "1" and (p.steps[1].text._text or "") ~= "", p.title._text)
check("… pourquoi elle : le gain et d'où elle vient", (p.sub._text or ""):find("%+%d+ ?%%") ~= nil and (p.over._text or "") ~= "", p.sub._text)
check("… pas plus de trois étapes, celles qui restent à faire", #p.d.steps <= 3 and (function() for _, st in ipairs(p.d.steps) do if st.done then return false end end return true end)())
hover(p.item); hover(p.steps[1])
do
  -- « Suivre ce plan » : la pièce devient un objectif à l'écran ; le bouton propose alors d'y aller
  local id = p.d.item
  ns:SetConfort("goals", false)
  check("pas encore suivie", not p.d.followed and p.button.text._text == (EN and "Follow this plan" or "Suivre ce plan"), p.button.text._text)
  p.button._scripts.OnClick(p.button); RunTimers()
  check("« Suivre ce plan » : un objectif de plus, et le suivi allumé", ns.Goals.has("item", id) and ns:ConfortOn("goals"))
  check("… le bouton change", p.d.followed and p.button.text._text ~= (EN and "Follow this plan" or "Suivre ce plan"), p.button.text._text)
  ns.Goals.remove("item", id); ns:ShowHub("home"); RunTimers()
  check("… retirée des objectifs : le plan se propose de nouveau", not p.d.followed)
  -- Une pièce de la liste de souhaits passe devant
  local realW = ns.Wishlist
  ns.Wishlist = function() return { [18832] = true } end
  ns:ShowHub("home"); RunTimers()
  check("liste de souhaits : elle passe devant", type(p.d) == "table" and p.d.item == 18832 and p.over._text == (EN and "From your wishlist" or "De ta liste de souhaits"), p.over._text)
  ns.Wishlist = realW
end
local todo = shown(v.tiles)
check("trois choses à régler au plus, chacune mène quelque part", #todo >= 1 and #todo <= 3, #todo)
for _, r in ipairs(todo) do check("« " .. tostring(r.d.title) .. " »", type(r.d.click) == "function" and (r.title._text or "") ~= "" and (r.sub._text or "") ~= ""); hover(r) end
do
  local all = ns._HomeTodo()
  v.allButton._scripts.OnClick(v.allButton); RunTimers()
  local l = shown(v.list)
  check("« Tout voir » : toute la liste à la place des progrès", #l >= #all and #shown(v.cards) == 0 and #shown(v.tiles) == 0, #l .. " / " .. #all)
  for _, r in ipairs(l) do hover(r) end
end

-- Tes progrès : deux grandes cartes, trois petites au plus
v.allButton._scripts.OnClick(v.allButton); RunTimers()
local stats = shown(v.cards)
local data = ns._HomeStats()
check("tes progrès : deux grandes cartes et trois petites au plus", #stats >= 3 and #stats <= 5 and #shown(v.list) == 0, #stats)
local keys = {}
for _, b in ipairs(stats) do
  local d = b.d
  keys[d.key] = (keys[d.key] or 0) + 1
  check("carte « " .. tostring(d.label) .. " » : un nom, une icône, du contenu, une page", (b.label._text or "") ~= "" and ns.isStr(d.icon) and (d.click ~= nil)
    and (d.value or d.rank or d.text or b.shownItems > 0 or b.shownLines > 0) and true or false)
  for k = 1, b.shownLines do local l = b.lines[k]; check("… ligne " .. k, l.left._shown ~= false and (l.left._text or "") ~= "" and not (l.left._text or ""):find("…", 1, true)) end
  hover(b)
end
check("chaque sujet une seule fois", (function() for _, n in pairs(keys) do if n > 1 then return false end end return true end)())
check("améliorations, rang et réputations", keys.upgrades == 1 and keys.pvp == 1 and keys.reps == 1)
do
  local up
  for _, b in ipairs(stats) do if b.d.key == "upgrades" then up = b end end
  check("améliorations : combien d'emplacements, trois pièces avec leur gain", (up.label._text or ""):find("^%d+ ") ~= nil and up.shownItems >= 1 and up.items[1].right._text:find("^%+%d+ ?%%") ~= nil and up.items[1].id, up.label._text)
  check("… par où commencer, en bas de la carte", up.foot:IsShown() and (up.foot.right._text or ""):find("^%d+ ") ~= nil, up.foot.left._text)
  hover(up.items[1]); hover(up.foot)
  up.foot._scripts.OnClick(up.foot); RunTimers()
  check("… un clic ouvre ce donjon", hub.page == "instances", hub.page)
  ns:ShowHub("home"); RunTimers()
end
-- Entrée animée : page qui vient de s'ouvrir, réglage « Fenêtres animées » allumé — les cartes partent de transparent et finissent pleines
do
  local M = ns.Motion
  local keepOn = M.On
  M.On = function() return true end
  M.Fresh()
  for _, b in ipairs(stats) do rawset(b, "SetAlpha", function(self, a) rawset(self, "_alpha", a) end) end
  ns:ShowHub("home")
  local b1 = stats[#stats]
  local a0 = b1._alpha
  for _ = 1, 40 do M._tick(nil, 0.05) end
  local final = true
  for _, b in ipairs(stats) do if b._alpha ~= 1 then final = false end end
  check("entrée animée : la dernière carte part de transparent, tout finit plein", ns.isNum(a0) and a0 < 1 and final, a0)
  M.On = keepOn
  ns:ShowHub("home"); RunTimers()
end
-- (une lecture du jeu qui échoue n'enlève que sa case)
do
  local real = ns.MissingEnchants
  ns.MissingEnchants = function() error("lecture impossible") end
  local n = 0
  for _, d in ipairs(ns._HomeStats()) do n = n + 1; check("lecture en échec : pas de case « enchantements »", d.key ~= "stat:ench") end
  check("… les autres restent", n == #data - 1, n)
  ns.MissingEnchants = real
end
-- (sujet coupé : sa case part)
ns:SetConfort("page:upgrades", false)
check("page des améliorations coupée : pas de case", (function() for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:upgrades" then return false end end return true end)())
ns:SetConfort("page:upgrades", true)
-- (l'or : le tien, et celui de tes autres personnages)
do
  local realM = GetMoney
  GetMoney = function() return 784412 end
  ns.db.chars = ns.db.chars or {}
  ns.db.chars["Essai Reroll-"] = { inv = { money = 1000000 } }
  local gold
  for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:gold" then gold = d end end
  check("or : 78 po, et le total de tes personnages", gold and gold.value:find("^78") ~= nil and gold.sub:find("178", 1, true) ~= nil and gold.sub:find("2", 1, true) ~= nil, gold and (gold.value .. " / " .. gold.sub))
  ns.db.chars["Essai Reroll-"] = nil
  for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:gold" then gold = d end end
  check("or, un seul personnage : l'argent et le cuivre en plus", gold and gold.sub:find("44", 1, true) ~= nil and gold.sub:find("12", 1, true) ~= nil, gold and gold.sub)
  GetMoney = realM
end
-- (JcJ : les parties du jour, tous champs de bataille)
do
  local realT, realR = ns.BGToday, ns.PvPRank
  ns.BGToday = function() return { n = 4, w = 3 } end
  ns.PvPRank = function() return 6 end
  local pvp
  for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:pvp" then pvp = d end end
  check("JcJ : le rang et les parties du jour", pvp and pvp.value:find("6", 1, true) ~= nil and (pvp.sub:find("3", 1, true) and pvp.sub:find("4", 1, true)) ~= nil, pvp and (pvp.value .. " / " .. pvp.sub))
  ns.BGToday, ns.PvPRank = realT, realR
end
-- (un clic ouvre la page du sujet)
do
  local up
  for _, b in ipairs(shown(v.cards)) do if b.d.key == "upgrades" then up = b end end
  up._scripts.OnClick(up); RunTimers()
  check("clic sur « Améliorations » : sa page", hub.page == "upgrades" and not v:IsShown(), hub.page)
  ns:ShowHub("home"); RunTimers()
end
do
  -- Une chose vue aujourd'hui qui disparaît de la liste est faite : cochée, comptée, gardée pour la journée
  local before = ns._HomeJourney()
  local key = before[1].key
  local st = ns.db.homeDay[ns.charKey]
  check("la journée est retenue pour ce personnage", st and st.d == date("%Y-%m-%d") and st.seen[key] ~= nil and st.seen[key].s == before[1].short)
  st.seen["todo:essai"] = { at = 0, t = "Étape d'essai", s = "Essai", i = "Interface\\Icons\\INV_Misc_Note_01" }
  st.seen["todo:dungeon"] = { at = 0, t = "Ancienne étape sans mot" } -- (retenue par la version d'avant : ignorée)
  local td, dn, ft = ns._HomeJourney()
  check("chose vue aujourd'hui et plus à faire : faite", #dn == 1 and dn[1].done and dn[1].title == "Étape d'essai" and #td == #before and #ft >= 1)
  ns:ShowHub("home"); RunTimers()
  v.all = true; ns:ShowHub("home"); RunTimers()
  local rows = shown(v.list)
  local last = rows[#rows]
  check("… après celles à faire, cochée", last.d.done and last.check:IsShown() and not rows[1].d.done, last.title._text)
  check("… et comptée : « 1 sur n »", (v.progress._text or ""):find(EN and "1 of %d+ done" or "1 sur %d+ faites") ~= nil, v.progress._text)
  v.all = false; ns:ShowHub("home"); RunTimers()
  st.d = "2000-01-01"
  local _, dn2 = ns._HomeJourney()
  check("le lendemain : tout repart de zéro", #dn2 == 0)
  ns:ShowHub("home"); RunTimers()
end
ns:ShowHub("home"); RunTimers()
local cards = ns._HomeCards()
check("raccourcis connus : six, tous avec une valeur", #cards == 6, #cards)
for _, c in ipairs(cards) do
  check("raccourci « " .. c.title .. " » : " .. tostring(c.value), ns._ViewOk(c.page) and (c.value or "") ~= "" and (c.hint or "") ~= "")
end
local function short() local t = {} for _, b in ipairs(v.buttons) do if b:IsShown() then t[#t + 1] = b end end return t end
check("six raccourcis en bas", #short() == 6 and #ns._HomePins() == 0, #short())
for _, b in ipairs(short()) do check("… « " .. tostring(b.title._text) .. " »", (b.title._text or "") ~= "" and ns._ViewOk(b.page)); hover(b) end
ns.HubEnv.HX.togglePin(cards[1].page); ns:ShowHub("home"); RunTimers()
check("page épinglée : en tête des raccourcis, toujours six", #ns._HomePins() == 1 and v.buttons[1].page == cards[1].page and #short() == 6, v.buttons[1].title._text)
do
  local seen, twice = {}, false
  for _, b in ipairs(short()) do twice = twice or seen[b.page]; seen[b.page] = true end
  check("aucune page deux fois", not twice)
end
local first = cards[1].page
ns.db.hiddenPages = { ah = true }
local sans = ns._HomeCards()
local ah = false
for _, c in ipairs(sans) do ah = ah or c.page == "ah" end
check("page masquée dans les réglages : la carte suivante prend la place", not ah and #sans == 6, #sans)
ns.db.hiddenPages = nil
check("la recherche est en grand sur l'accueil", hub.searchBox.slot == v.find)
v.buttons[1]._scripts.OnEnter(v.buttons[1]); v.buttons[1]._scripts.OnLeave(v.buttons[1])
v.buttons[1]._scripts.OnClick(v.buttons[1]); RunTimers()
check("clic sur une carte : sa page, la recherche revient en haut", hub.page == first and hub.searchBox.slot == false, hub.page)
ns:ShowHub("gear"); RunTimers()
check("Équipement : son titre et son onglet", hub.pageTitle:IsShown() and hub.subject[1] == "gear")

if EN then
  ns:ShowHub("home"); RunTimers()
  local t = {}
  local function add(fs) if type(fs) == "table" and type(fs._text) == "string" then t[#t + 1] = fs._text end end
  for _, b in ipairs(shown(v.tiles)) do add(b.title); add(b.sub) end
  for _, c in ipairs(shown(v.cards)) do add(c.label); add(c.value); add(c.tail); add(c.foot.left); add(c.foot.right); for k = 1, c.shownLines or 0 do add(c.lines[k].left); add(c.lines[k].right) end for k = 1, c.shownItems or 0 do add(c.items[k].sub) end end
  add(p.over); add(p.sub); add(p.button.text); for _, b in ipairs(p.steps) do if b:IsShown() then add(b.text) end end
  add(v.ask); add(v.progress); add(v.allButton.text)
  for _, b in ipairs(v.buttons) do if b:IsShown() then add(b.title); add(b.sub) end end
  for _, b in ipairs(v.hero.stats) do if b:IsShown() then add(b.label); add(b.value) end end
  for _, b in ipairs(v.life) do if b:IsShown() then add(b.label); add(b.value) end end
  for _, b in ipairs(v.facts) do if b:IsShown() then add(b.text) end end
  print(table.concat(t, " | "))
end
-- Un nom que le jeu n'a pas encore donné : la carte s'écrit avec celui de la base, et se refait quand le vrai arrive
-- (capture du 26/12 : « Gloomrunner's Ring » sur l'accueil, en français partout ailleurs)
do
  ns:ShowHub("home"); RunTimers()
  local up
  for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:upgrades" then up = d end end
  check("nom en attente : la carte note l'objet", up and next(ns._homeWait) ~= nil)
  local soon, keepSoon, keepInfo = nil, ns.RefreshHubSoon, C_Item.GetItemInfo
  ns.RefreshHubSoon = function(_, page) soon = page end
  ns._HomeRefill()
  check("toujours pas de nom : rien n'est refait", soon == nil)
  C_Item.GetItemInfo = function(id) return "Anneau de tristecourse", "|Hitem:" .. id .. "|h[x]|h", 3 end
  ns:ShowHub("gear"); ns._HomeRefill()
  check("autre page ouverte : l'accueil n'est pas refait", soon == nil)
  hub.page = "home"; ns._HomeRefill()
  check("le nom arrive : l'accueil est refait, une seule fois", soon == "home" and next(ns._homeWait) == nil)
  soon = nil; ns._HomeRefill()
  check("plus rien en attente : rien n'est refait", soon == nil)
  ns.RefreshHubSoon, C_Item.GetItemInfo = keepSoon, keepInfo
end
if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("ACCUEIL OK")
