-- Accueil « Ton héros » (21/12/2026) : le personnage et sa progression, ce qu'il y a à faire, les plus gros gains (un
-- par objet), « Que veux-tu faire ? » selon les modules, chaque ligne mène quelque part ; en anglais, rien ne reste en français
dofile("tools/test/wowmock.lua")
EN = os.getenv("ACCUEIL_EN")
if EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local function shown(t) local n = {} for _, r in ipairs(t) do if r._shown ~= false and r.data then n[#n + 1] = r end end return n end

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
check("la part du meilleur équipement", (v.hero.pct._text or ""):find("^%d+ ?%%$") ~= nil, v.hero.pct._text)
check("les derniers jours : deux barres, la plus récente à droite", v.hero.days[14]:IsShown() and v.hero.days[13]:IsShown() and not v.hero.days[12]:IsShown() and v.hero.days[14].e.pct == 44)

local todo = shown(v.todo.rows)
check("à régler : des cases, huit au plus", #todo >= 1 and #todo <= 8, #todo)
for _, r in ipairs(todo) do
  check("« " .. tostring(r.data.title) .. " » mène quelque part, avec un mot et un nombre", type(r.data.onClick) == "function" and (r.name._text or "") ~= "" and (r.n._text or "") ~= "", r.n._text)
end
todo[1]._scripts.OnEnter(todo[1]); todo[1]._scripts.OnLeave(todo[1])
check("rien de fait encore : « 0 sur n »", (v.todo.note._text or ""):find("^0 sur %d+ faite") ~= nil or EN ~= nil, v.todo.note._text)
-- Le tableau de bord (26/12/2026 : « sobre, sans images », « des chiffres clairs sur ton personnage ») : une case par sujet
check("plus de grandes cartes illustrées ni de rangée de gains", rawget(v, "cards") == nil and rawget(v, "gain") == nil)
local stats = {}
for _, b in ipairs(v.stats) do if b._shown ~= false and type(rawget(b, "d")) == "table" then stats[#stats + 1] = b end end
local data = ns._HomeStats()
check("tableau de bord : des cases, neuf au plus, toutes affichées", #stats >= 3 and #stats <= 9 and #stats == #data, #stats .. " / " .. #data)
local keys = {}
for i, b in ipairs(stats) do
  local d = rawget(b, "d")
  keys[d.key] = (keys[d.key] or 0) + 1
  check("case « " .. tostring(d.label) .. " » : un nom, un chiffre, une icône, une page", (b.label._text or "") ~= "" and (b.value._text or "") ~= "" and ns.isStr(d.icon)
    and (d.go ~= nil or ns._ViewOk(d.page)), tostring(b.value._text))
  check("… son texte entier, jamais coupé d'un « … »", not (b.value._text or ""):find("…", 1, true) and not (b.sub._text or ""):find("…$"), b.sub._text)
  check("… la jauge seulement quand il y a un but", b.track:IsShown() == (d.pct ~= nil))
  b._scripts.OnEnter(b); b._scripts.OnLeave(b)
end
check("chaque sujet une seule fois", (function() for _, n in pairs(keys) do if n > 1 then return false end end return true end)())
check("les améliorations : combien d'emplacements, et jusqu'à combien", keys["stat:upgrades"] == 1 and (function()
  for _, d in ipairs(data) do if d.key == "stat:upgrades" then return tonumber(d.value) and tonumber(d.value) >= 1 and d.sub:find("%+%d+ ?%%") ~= nil end end end)())
check("les enchantements et la réputation la plus proche", keys["stat:ench"] == 1 and keys["stat:rep"] == 1)
-- 26/12/2026, « pas encore trop satisfait » (trop de vide, pas assez utile, le style) → « étonne-moi » : chaque case
-- porte jusqu'à trois lignes de détail, « Ta prochaine étape » est en grand au-dessus, un mot d'accueil, une entrée animée
do
  local withLines, tidy = 0, true
  for _, b in ipairs(stats) do
    local d = rawget(b, "d")
    local n = b.shownLines or 0
    if n > 0 then withLines = withLines + 1 end
    if n > 3 or n > #(d.lines or {}) then tidy = false end
    -- (des lignes : la phrase d'avant leur laisse la place ; aucune : elle reste)
    if (n > 0) == (b.sub._shown ~= false) then tidy = false end
    for k = 1, 3 do
      local l = b.lines[k]
      if (k <= n) ~= (l.left._shown ~= false) or (k <= n) ~= (l.right._shown ~= false) then tidy = false end
      if k <= n and ((l.left._text or "") == "" or (l.left._text or ""):find("…", 1, true)) then tidy = false end
    end
  end
  check("cases remplies : des lignes de détail sous le chiffre, trois au plus", withLines >= 2 and tidy, withLines)
  local up
  for _, d in ipairs(data) do if d.key == "stat:upgrades" then up = d end end
  check("améliorations : les objets par leur nom, avec leur gain", up and #up.lines >= 1 and ns.isStr(up.lines[1][1]) and up.lines[1][2]:find("^%+%d+ ?%%") ~= nil, up and up.lines[1] and up.lines[1][2])
  local en
  for _, d in ipairs(data) do if d.key == "stat:ench" then en = d end end
  check("enchantements : les pièces sans bonus, une par ligne", en and #en.lines == math.min(3, tonumber(en.value)), en and #en.lines)
  -- Ta prochaine étape
  local nx = v.next
  local all = ns._HomeTodo()
  check("« Ta prochaine étape » : la première chose à faire, cliquable", nx._shown ~= false and type(rawget(nx, "d")) == "table" and rawget(nx, "d").key == all[1].key
    and (nx.title._text or "") ~= "" and (nx.over._text or "") ~= "", nx.title._text)
  check("… elle dit combien d'autres suivent", #all < 2 or (nx.sub._text or ""):find(tostring(#all - 1), 1, true) ~= nil, nx.sub._text)
  nx._scripts.OnEnter(nx); nx._scripts.OnLeave(nx)
  local went
  local d0 = rawget(nx, "d")
  local keep = d0.onClick
  d0.onClick = function() went = true end
  nx._scripts.OnClick(nx)
  d0.onClick = keep
  check("… un clic y mène", went == true)
  check("mot d'accueil avec ton prénom", (v.ask._text or ""):find("Drakotan", 1, true) ~= nil, v.ask._text)
  -- Entrée animée : page qui vient de s'ouvrir, réglage « Fenêtres animées » allumé — les cases partent de transparent
  -- et finissent pleines, les chiffres finissent sur leur vraie valeur
  local M = ns.Motion
  local keepOn = M.On
  M.On = function() return true end
  M.Fresh()
  -- (le jeu d'essai ne retient pas l'opacité d'un cadre : relevée ici)
  for _, b in ipairs(stats) do rawset(b, "SetAlpha", function(self, a) rawset(self, "_alpha", a) end) end
  ns:ShowHub("home")
  local b1 = stats[#stats]
  local a0 = b1._alpha
  for _ = 1, 40 do M._tick(nil, 0.05) end
  local final = true
  for _, b in ipairs(stats) do if b._alpha ~= 1 or (not EN and b.value._text ~= rawget(b, "d").value) or (b.value._text or "") == "" then final = false end end
  check("entrée animée : la dernière case part de transparent", ns.isNum(a0) and a0 < 1, a0)
  check("… et tout finit plein, chaque chiffre sur sa vraie valeur", final)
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
  for _, b in ipairs(stats) do if rawget(b, "d").key == "stat:upgrades" then up = b end end
  up._scripts.OnClick(up); RunTimers()
  check("clic sur « Améliorations » : sa page", hub.page == "upgrades" and not v:IsShown(), hub.page)
  ns:ShowHub("home"); RunTimers()
end
check("« À régler » sous le personnage, pas dans le tableau", v.todo:IsShown() and (function() for _, r in ipairs(todo) do if r.data.kind then return false end end return true end)())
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
  local rows = shown(v.todo.rows)
  local last = rows[#rows]
  check("… après celles à faire, cochée, sans nombre", last.data.done and last.check:IsShown() and not last.n:IsShown() and not rows[1].data.done and last.name._text == "Essai", last.name._text)
  check("… et comptée : « 1 sur n »", EN ~= nil or (v.todo.note._text or ""):find("^1 sur %d+ faite") ~= nil, v.todo.note._text)
  st.d = "2000-01-01"
  local _, dn2 = ns._HomeJourney()
  check("le lendemain : tout repart de zéro", #dn2 == 0)
  ns:ShowHub("home"); RunTimers()
end
todo = shown(v.todo.rows)
ns:ShowHub("home"); RunTimers()
local cards = ns._HomeCards()
check("raccourcis connus : six, tous avec une valeur", #cards == 6, #cards)
for _, c in ipairs(cards) do
  check("raccourci « " .. c.title .. " » : " .. tostring(c.value), ns._ViewOk(c.page) and (c.value or "") ~= "" and (c.hint or "") ~= "")
end
check("sans page épinglée : aucun raccourci sur l'accueil (le menu du haut y mène)", #ns._HomePins() == 0 and not v.want[1]:IsShown())
ns.HubEnv.HX.togglePin(cards[1].page); ns:ShowHub("home"); RunTimers()
check("page épinglée : son raccourci au-dessus du parcours", #ns._HomePins() == 1 and v.want[1]:IsShown() and not v.want[2]:IsShown() and (v.want[1].title._text == cards[1].title or EN ~= nil and (v.want[1].title._text or "") ~= ""), v.want[1].title._text)
local first = cards[1].page
ns.db.hiddenPages = { ah = true }
local sans = ns._HomeCards()
local ah = false
for _, c in ipairs(sans) do ah = ah or c.page == "ah" end
check("page masquée dans les réglages : la carte suivante prend la place", not ah and #sans == 6, #sans)
ns.db.hiddenPages = nil
check("la recherche est en grand sur l'accueil", hub.searchBox.slot == v.find)
v.want[1]._scripts.OnEnter(v.want[1]); v.want[1]._scripts.OnLeave(v.want[1])
v.want[1]._scripts.OnClick(v.want[1]); RunTimers()
check("clic sur une carte : sa page, la recherche revient en haut", hub.page == first and hub.searchBox.slot == false, hub.page)
ns:ShowHub("gear"); RunTimers()
check("Équipement : son titre et son onglet", hub.pageTitle:IsShown() and hub.subject[1] == "gear")

if EN then
  ns:ShowHub("home"); RunTimers()
  local t = {}
  local function add(fs) if type(fs) == "table" and type(fs._text) == "string" then t[#t + 1] = fs._text end end
  for _, c in ipairs({ v.todo }) do add(c.title); add(c.empty); for _, r in ipairs(shown(c.rows)) do add(r.name) end end
  for _, c in ipairs(v.stats) do if c:IsShown() then add(c.label); add(c.value); add(c.sub); for k = 1, c.shownLines or 0 do add(c.lines[k].left); add(c.lines[k].right) end end end
  add(v.next.over); add(v.next.title); add(v.next.sub); add(v.next.go)
  add(v.idea.label or v.idea.text)
  add(v.ask)
  add(v.todo.note)
  for _, b in ipairs(v.want) do if b:IsShown() then add(b.title) end end
  add(v.hero.sub); add(v.hero.pctSub); add(v.hero.act.text)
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
