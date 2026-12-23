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
check("à faire : quelque chose, huit lignes au plus", #todo >= 1 and #todo <= 8, #todo)
for _, r in ipairs(todo) do check("« " .. tostring(r.data.title) .. " » mène quelque part", type(r.data.onClick) == "function") end
local gains, ids, twice = shown(v.gain.rows), {}, false
for _, r in ipairs(gains) do twice = twice or ids[r.data.id]; ids[r.data.id] = true end
check("plus gros gains : des objets, chacun une fois", #gains >= 3 and not twice, #gains)
gains[1].data.onClick(); RunTimers()
check("clic sur un gain : les améliorations", hub.page == "upgrades" and not v:IsShown(), hub.page)

ns:ShowHub("home"); RunTimers()
local cards = ns._HomeCards()
check("« Que veux-tu faire ? » : six cartes, toutes avec une valeur", #cards == 6, #cards)
for i, c in ipairs(cards) do
  check("carte « " .. c.title .. " » : " .. tostring(c.value), ns._ViewOk(c.page) and v.want[i]:IsShown() and (c.value or "") ~= "" and (c.hint or "") ~= "")
end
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
  local function add(fs) if fs and fs._text then t[#t + 1] = fs._text end end
  for _, c in ipairs({ v.todo, v.gain }) do add(c.title); add(c.empty); for _, r in ipairs(shown(c.rows)) do add(r.name); if c == v.todo then add(r.sub); add(r.right) end end end
  add(v.ask)
  for _, b in ipairs(v.want) do if b:IsShown() then add(b.title); add(b.value); add(b.hint) end end
  add(v.hero.sub); add(v.hero.pctSub); add(v.hero.act.text); add(v.gain.all.text)
  print(table.concat(t, " | "))
end
if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("ACCUEIL OK")
