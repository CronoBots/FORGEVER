-- Liste de courses : arbre des intermédiaires (case « moi-même »), qui peut le fabriquer, banque comptée à part, bouton
-- « Fabriquer » (aussi pour un intermédiaire), /wfo courses
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function txt(fs) return fs and fs._text or "" end
local function shown(f) return f and f:IsShown() end

local BAGS, BANK = {}, {}
C_Item.GetItemCount = function(id, bank) return (BAGS[id] or 0) + (bank and (BANK[id] or 0) or 0) end
ns.AHPrice = function() return 100 end
ns.VendorPrice = function() return nil end
ns.ItemCounts = function() return {} end

-- Une recette de forge qui demande des barres de cuivre (fondues à partir du minerai)
local BAR, ORE = 2840, 2770
local smelt = ns.RecipeSpellOfItem(BAR)
local user
for _, x in ipairs(ns:RecipeBook(164)) do for i = 1, #x.reag, 2 do if x.reag[i] == BAR and not user then user = x end end end
local function barsFor(n) for i = 1, #user.reag, 2 do if user.reag[i] == BAR then return user.reag[i + 1] * n end end end
check("données : une recette de forge avec des barres de cuivre, et la fonte", user and smelt and ns:CraftListMaker(BAR) and ns:CraftListMaker(BAR).spell == smelt)
ns:CraftListClear()
ns:CraftListAdd(user.spell, 2)
local need = barsFor(2)

local tot = ns:CraftListTotals()
local bar = tot.by[BAR]
local row
for _, m in ipairs(tot.mats) do if m.id == BAR then row = m end end
check("sans la case : la barre manque, sans ses matières", row and row.miss == need and not row.make and #row.kids == 0 and not tot.by[ORE], row and row.miss)

-- Case « moi-même » : la barre se fabrique, le minerai rejoint la liste, en dessous
BAGS[BAR] = 1
ns:CraftListSetMake(BAR, true)
tot = ns:CraftListTotals()
local ore
for i, m in ipairs(tot.mats) do
  if m.id == BAR then row = m end
  if m.id == ORE then ore = m; ore.at = i end
end
check("barre : tu en fabriques ce qui manque", row.make and row.craft == need - 1 and row.miss == 0, row.craft)
check("minerai : dans l'arbre, sous la barre", ore and ore.depth == 1 and tot.mats[ore.at - 1].id == BAR, ore and ore.depth)
check("minerai : autant que de fontes", ore and ore.need == need - 1 and ore.miss == need - 1, ore and ore.need)
check("total : chaque objet une fois", #tot.flat == #tot.mats and tot.by[ORE].miss == need - 1)

-- Banque comptée à part
BAGS[ORE], BANK[ORE] = 1, 2
tot = ns:CraftListTotals()
ore = tot.by[ORE]
for _, m in ipairs(tot.mats) do if m.id == ORE then ore = m end end
check("banque : à part", ore.have == 3 and ore.bank == 2 and ore.miss == need - 4, ore.bank)

-- Une recette qui se demande elle-même : l'arbre s'arrête
local realMaker = ns.CraftListMaker
ns.CraftListMaker = function(self, id) if id == ORE then return { spell = 1, line = 186, reag = { ORE, 1 }, made = 1 } end return realMaker(self, id) end
ns:CraftListSetMake(ORE, true)
local ok, t2 = pcall(ns.CraftListTotals, ns)
check("boucle : l'arbre s'arrête", ok and #t2.mats < 10, ok and #t2.mats or t2)
ns.CraftListMaker = realMaker
ns:CraftListSetMake(ORE, false)

-- Qui peut le fabriquer
local realKnown, realAlts = ns.RecipeKnown, ns.RecipeAlts
ns.RecipeKnown = function(self, r, ...) if r.spell == smelt then return true end return realKnown(self, r, ...) end
ns.RecipeAlts = function(self, r) if r.spell == smelt then return { "Akka" } end return {} end
local who = ns:CraftListMakers(ns:CraftListMaker(BAR))
check("qui : toi, puis tes autres personnages", who[1] == "toi" and who[2] == "Akka", table.concat(who, ","))

-- Page
ns:ShowHub("profs"); local hub = WFOHubFrame
hub.profTab = "list"; ns:ShowHub("profs")
local v = hub.craftView
local rb, ro
for _, r in ipairs(v.list.mats) do if shown(r) and r.id == BAR then rb = r elseif shown(r) and r.id == ORE then ro = r end end
check("ligne de la barre : case cochée, ce que tu fabriques, qui", rb and shown(rb.mk) and rb.mk.on and txt(rb.sub):find("tu en fabriques", 1, true) and txt(rb.sub):find("par toi, Akka", 1, true), rb and txt(rb.sub))
check("ligne du minerai : dont en banque", ro and txt(ro.sub):find("dont 2 en banque", 1, true), ro and txt(ro.sub))
-- Fenêtre du métier fermée : « Ouvrir » ; ouverte avec le minerai : « Fabriquer N »
check("métier fermé : bouton Ouvrir", shown(rb.go) and rb.go.n == false, rb.go.n)
local OPENED, CRAFTED
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.OpenTradeSkill = function(l) OPENED = l end
C_TradeSkillUI.CraftRecipe = function(sp, n) CRAFTED = sp .. "x" .. n end
rb.go._scripts.OnClick(rb.go)
check("clic : le métier s'ouvre", OPENED == 186, OPENED)
ns.TradeSkillOpenFor = function(l) return l == 186 end
BAGS[ORE] = 20
ns:ShowHub("profs")
for _, r in ipairs(v.list.mats) do if shown(r) and r.id == BAR then rb = r end end
check("métier ouvert : Fabriquer N", shown(rb.go) and rb.go.n == need - 1, rb.go.n)
rb.go._scripts.OnClick(rb.go)
check("clic : la fonte part", CRAFTED == smelt .. "x" .. (need - 1), CRAFTED)
-- Décocher : la barre redevient un composant à trouver
rb.mk._scripts.OnClick(rb.mk)
check("décocher : plus fabriquée", not ns:CraftListMakeSet()[BAR] and not ns:CraftListTotals().by[ORE])
-- Texte à copier : l'arbre en retrait
ns:CraftListSetMake(BAR, true)
check("texte à copier : la barre fabriquée, le minerai en retrait", ns:CraftListText():find("(je le fabrique)", 1, true) and ns:CraftListText():find("\n  %- "), ns:CraftListText())
ns.RecipeKnown, ns.RecipeAlts = realKnown, realAlts

-- /wfo courses
hub:Hide(); hub.profTab = "book"
SlashCmdList.WFOPTIMIZER("courses")
check("/wfo courses : la liste de courses", hub:IsShown() and hub.page == "profs" and hub.profTab == "list", tostring(hub.page) .. " " .. tostring(hub.profTab))
print(fails == 0 and "OK     liste de courses en arbre" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
