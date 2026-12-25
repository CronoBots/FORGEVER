-- Relecture du 25/12/2026, métiers et talents : client anglais (métiers rangés par nom français), fenêtre du maître lue
-- comme le jeu la donne, filtre du maître, composants déjà fabriqués comptés une fois, maître d'un seul camp, atelier de
-- campement du plan suivi, build JcJ du guerrier Protection, dates et phrases anglaises, chance de Classic signalée
dofile("tools/test/wowmock.lua")
if WFO_EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function has(s, x) return tostring(s):find(x, 1, true) ~= nil end
local hub

---------------------------------------------------------------------------
-- Métiers en anglais
---------------------------------------------------------------------------
local KNOWN = { [10660] = true } -- (cuir tribal)
IsPlayerSpell = function(id) return KNOWN[id] == true end
ns.db.trainerOffers = {}
for _, c in ipairs({ { 165, "Travail du cuir", "Leatherworking" }, { 197, "Couture", "Tailoring" }, { 202, "Ingénierie", "Engineering" } }) do
  local a = ns:ProfessionPlan({ name = c[2], rank = 250, max = 300, skillLine = c[1] }, 25)
  local na, sa, la = #a.now, a.spec, #a.locked
  local b = ns:ProfessionPlan({ name = c[3], rank = 250, max = 300, skillLine = c[1] }, 25)
  check(c[3] .. " : mêmes recettes à apprendre qu'en français", na > 0 and #b.now == na and b.spec == sa and #b.locked == la, na .. " / " .. #b.now)
end
-- Coûts et bénéfices, liste de courses : recette de Couture lue, métier au nom anglais
local item, spell
for _, e in ipairs(ns:RecipeBook(197)) do if e.item and #e.reag > 0 and (e.skill or 0) > 1 then item, spell = e.item, e.spell break end end
ns.db.crafts = { [item] = { n = "Objet d'essai", p = "Couture", m = 1, by = { [ns.charKey] = true }, r = { [2589] = 2 } } }
local realProfs = ns.MyProfessions
ns.MyProfessions = function() return { { name = "Tailoring", rank = 250, max = 300, skillLine = 197, icon = 1 } } end
ns:ShowHub("profs"); hub = WFOHubFrame
hub.profTab = "cost"; ns:ShowHub("profs")
local function row(key) for _, d in ipairs(hub.list or {}) do if d.key == key then return d end end end
check("Coûts et bénéfices : la recette lue apparaît", row("craft:" .. item) ~= nil, hub.profTab .. " " .. #(hub.list or {}))
local realCost, realMin = ns.RecipeCost, ns.ProfitMin
ns.RecipeCost = function(self, key, ...) if key == item then return { missing = 0, margin = 5000, total = 100, unit = 100, lines = {}, sale = 6000 } end return realCost(self, key, ...) end
ns.ProfitMin = function() return 1 end
hub.profTab = "list"; ns:ShowHub("profs")
local pay; for _, d in ipairs(hub.list or {}) do if has(d.key, "shop:pay") then pay = d end end
check("liste de courses vide : « À fabriquer pour revendre »", pay ~= nil, #(hub.list or {}))
ns.RecipeCost, ns.ProfitMin, ns.MyProfessions = realCost, realMin, realProfs
ns.db.crafts = {}

---------------------------------------------------------------------------
-- Fenêtre du maître : nom, état, icône, niveau, sous-texte ; filtre
---------------------------------------------------------------------------
local realGUID = UnitGUID
UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-3007-0000" end return realGUID and realGUID(u) end
local FILTER = { available = true, unavailable = true, used = true }
GetTrainerServiceTypeFilter = function(k) return FILTER[k] end
GetNumTrainerServices = function() return 1 end
GetTrainerServiceInfo = function() return "Une recette", "unavailable", 136247, 0, "" end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetTrainerService = function() return { id = 999001, lines = { { leftText = "Requiert une chose", leftColor = { r = 1, g = 0.1, b = 0.1 } } } } end
ns.db.trainerOffers = {}
ns:ReadProfessionTrainer()
check("maître : le refus est noté", ns:TrainerBlocked()[999001] == "Requiert une chose", ns:TrainerBlocked()[999001])
check("maître : l'état de la recette, pas son icône", ns.db.trainerOffers[3007].s[999001] == "unavailable")
check("rien de masqué : visite complète", ns.db.trainerOffers[3007].full == true)
FILTER.available = false; ns:ReadProfessionTrainer()
check("visite suivante filtrée : reste complète", ns.db.trainerOffers[3007].full == true)

-- Visite où tout est masqué sauf une ligne : les recettes ordinaires restent chez les maîtres ordinaires
KNOWN = {}
local LW = { name = "Travail du cuir", rank = 150, max = 225, skillLine = 165 }
local function special() local n = 0; local p = ns:ProfessionPlan(LW, 25); for _, r in ipairs(p.now) do if r._why then n = n + 1 end end return n, #p.now end
ns.db.trainerOffers = {}
local _, n0 = special()
FILTER = { available = true, unavailable = false, used = false }; ns:ReadProfessionTrainer()
local n1, n2 = special()
check("visite filtrée : aucune recette renvoyée vers une spécialisation", n0 > 0 and n1 == 0 and n2 == n0, n1 .. " / " .. n2)
FILTER.unavailable = true; ns.db.trainerOffers = {}; ns:ReadProfessionTrainer()
n1 = special()
check("seules « déjà connues » masquées : l'absence compte pour ce personnage", n1 > 0, n1)
local key = ns.charKey; ns.charKey = "Autre-"
n1 = special()
check("… mais pas pour un autre", n1 == 0, n1)
ns.charKey = key; ns.db.trainerOffers = {}; UnitGUID = realGUID

---------------------------------------------------------------------------
-- Plan : composants déjà fabriqués, camp du maître, atelier de campement
---------------------------------------------------------------------------
local HAVE = {}
local realOwned, realAH = ns.OwnedCount, ns.AHPrice
function ns:OwnedCount(id) return HAVE[id] or 0 end
function ns:AHPrice(id) return id == 14047 and 500 or nil end
local E = { spell = 1, item = 14048, made = 1, reag = { 14047, 5 } }
local plan = { steps = {}, src = { [14048] = "made", [14047] = "ah" }, unit = { [14048] = { 2500, 2500 }, [14047] = { 500, 500 } }, makes = { [14048] = E } }
for i, n in ipairs({ 90, 175, 95 }) do plan.steps[i] = { kind = "craft", n = n, mats = { { id = 14048, n = n, own = 0 } } } end
local function cloth() local l, c, s = ns:PlanShopping(plan); return l[1] and l[1].need or 0, s end
check("sans rouleau : 1800 étoffes", cloth() == 1800, cloth())
HAVE[14048] = 90
local need, saved = cloth()
check("90 rouleaux déjà faits : déduits une seule fois", need == 1350, need)
check("… et leur valeur est rendue pour le coût du plan", saved == 90 * 2500, saved)
HAVE[14048] = 1000
need, saved = cloth()
check("plus de rouleaux qu'il n'en faut : seulement ce qui sert", need == 0 and saved == 360 * 2500, need .. " " .. tostring(saved))
HAVE = {}
ns.OwnedCount, ns.AHPrice = realOwned, realAH

-- Ailes de busard (4094) : un maître de la Horde seulement
local P = 1
function ns:AHPrice(id) return P end
local function how(side)
  PLAYER.faction = side; UnitFactionGroup = function() return side, side end
  local found
  for r = 150, 185, 5 do
    for _, st in ipairs(ns:SkillPlan(185, r, 225, 225).steps) do if st.kind == "craft" and st.e.spell == 4094 then found = st.how or "?" end end
  end
  return found
end
for _, e in ipairs(ns:RecipeBook(185)) do if e.spell ~= 4094 and e.r and (e.skill or 0) > 150 then ns.PlanIgnore(e.spell, true) end end
local a, h = how("Alliance"), how("Horde")
check("ailes de busard : jamais chez un maître pour l'Alliance", a ~= "t", a)
check("ailes de busard : la Horde garde l'étape", h ~= nil, h)
for s in pairs(ns.PlanIgnored()) do ns.PlanIgnore(s, false) end
ns.AHPrice = realAH

-- Plan suivi : l'atelier de campement reste écrit
local S = ns.PLAN_STATIONS[1]
local sp = tonumber(S[5]:match("%d+"))
local e = ns:RecipeBySpell(sp)
local kept = ns.PlanThaw(ns.PlanFreeze({ line = e.line, from = 1, cost = 0, src = {}, unit = {}, makes = {}, steps = {
  { kind = "tool", id = S[2], from = 1, cost = 0, camp = true },
  { kind = "craft", e = e, from = 1, to = 2, n = 1, cost = 0, learn = 0, at = "rare", camp = S, mats = {} } } }, 2, "buy"))
check("plan suivi : atelier de campement gardé (achat et fabrication)", kept.steps[1].camp == true and kept.steps[2].camp == S)
local raw = ns.PlanFreeze({ line = e.line, from = 1, cost = 0, src = {}, unit = {}, makes = {}, steps = { { kind = "craft", e = e, from = 1, to = 2, n = 1, at = "rare", camp = S, mats = {} } } }, 2, "buy")
check("plan suivi : la table des données n'est pas sauvegardée", raw.steps[1].camp == nil)

---------------------------------------------------------------------------
-- Talents : point impossible à une étape, posé à la suivante
---------------------------------------------------------------------------
do
  local T = {}
  for i = 1, 3 do T[i] = { spell = i, index = i, tab = 1, tier = i, column = 1, max = 5, name = "T" .. i, rank = 0, prereqs = {} } end
  local tree = { { tab = 1, name = "A", talents = T, spent = 0 } }
  local realGate, realBelow = ns.TalentGate, ns.TalentPlannedBelow
  ns.TalentGate = function(x) return (x.tier - 1) * 5 end
  ns.TalentPlannedBelow = function(t, gate, rankOf) local n = 0; for _, x in ipairs(t.talents) do if (x.tier - 1) * 5 < gate then n = n + rankOf(t, x) end end return n end
  local function P2(i, r) return { e = T[i], t = tree[1], rank = r } end
  local seq, miss = ns:BuildSequence({ steps = { [20] = { P2(1, 3), P2(2, 1) }, [60] = { P2(1, 5), P2(2, 1) } } }, tree)
  check("point posé à l'étape suivante : rien ne manque", #seq == 6 and next(miss) == nil, #seq .. " " .. tostring(next(miss)))
  seq, miss = ns:BuildSequence({ steps = { [60] = { P2(1, 3), P2(2, 1) } } }, tree)
  check("point jamais posable : toujours signalé", #seq == 3 and next(miss) ~= nil)
  ns.TalentGate, ns.TalentPlannedBelow = realGate, realBelow
end

---------------------------------------------------------------------------
-- Infobulle d'un monstre : chance de Classic signalée
---------------------------------------------------------------------------
do
  local f = io.open("FORGEVER/Guide.lua"); local src = f:read("*a"); f:close()
  check("infobulle d'un monstre : « (Classic) » suit la 3e valeur de ns.DropChance", has(src, 'est == "classic" and " (Classic)"'))
end

---------------------------------------------------------------------------
-- Textes anglais
---------------------------------------------------------------------------
if WFO_EN then
  check("interface en anglais", ns.LANG == "en")
  for _, s in ipairs({ "cooldown ready", "cooldown over", "They share a one-hour cooldown.", "Also keep location and gear", "2. Place the button", "Exact place", "points to gain", "place to go", "an artisan trainer", "Real profit: ", ": the picks of trusted sources, slot by slot." }) do
    check("inchangé à l'affichage : " .. s, ns.Tr(s) == s, ns.Tr(s))
  end
  check("chance de butin : phrase entière traduite", not has(string.format(ns.Tr("Chance de butin : %s (celle de Classic, Forever peut différer)"), "0.6 %"), "celle de"))
  local t = time({ year = 2026, month = 12, day = 9, hour = 23, min = 27 })
  check("date : mois/jour", has(ns.Tr("Vue le " .. date(ns.FrEn("%d/%m à %H:%M", "%m/%d at %H:%M"), t)), "12/09 at 23:27"))
  local f = io.open("FORGEVER/HubPerso.lua"); local src = f:read("*a"); f:close()
  check("pages du personnage : plus de jour/mois en anglais", not has(src, "%d/%m at") and not has(src, 'date("%d/%m'))
else
  WFO_EN = true
  dofile("tools/test/test_audit_1225_metiers.lua")
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MÉTIERS ET TALENTS OK") end
