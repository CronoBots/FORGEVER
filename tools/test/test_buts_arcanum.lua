-- Arcanum conseillé sur le casque (01/01/2027, « pas de suivi/guide pour ceci ? ») : bouton « Suivre à l'écran » sur la
-- fiche, puis chaque étape de la quête du libram, avec le lieu le plus proche.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local BEST = { item = 11647, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" }
ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = BEST } } end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantMakers = function() return {} end
ns.AHPrice = function(_, id) return id == 11737 and 500000 or nil end
local BAG, DONE, MAP, X, Y, FACTION, T = { [11754] = 1 }, {}, 1454, 0.5, 0.5, "Horde", 1000
ns.OwnedCount = function(_, id) return BAG[id] or 0 end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return { x = X, y = Y } end
UnitFactionGroup = function() return FACTION end
GetTime = function() return T end
ns:ShowHub("gear")
local hub = WFOHubFrame
local function panel() hub.selKey, hub.planTab = "slot:1", "detail"; ns:ShowHub("gear"); return hub.detail end
local p = panel()
check("fiche du casque : « Suivre à l'écran »", p.primary:IsShown() and p.primary.text:GetText() == "Suivre à l'écran", p.primary.text:GetText())
p.primary:GetScript("OnClick")(p.primary)
check("un clic : suivi", G.has("ench", 1))
local g = G.list()[1]
local function read() G.forget(); local o = G.steps(g); local t = {}; for i, s in ipairs(o.steps) do t[i] = (o.now == i and "> " or "") .. s.text .. (s.need and (" " .. s.cur .. "/" .. s.need) or "") end; return o, table.concat(t, " | ") end
local function now(o) return o.steps[o.now] end
local function byItem(o, id) for _, s in ipairs(o.steps) do if s.item == id then return s end end end
local o, s = read(); print("  " .. s)
check("les quatre matières, le diamant déjà là", byItem(o, 11737) and byItem(o, 11754).done and byItem(o, 11951).need == 4 and byItem(o, 11563).need == 4)
check("libram : son prix dans l'infobulle", byItem(o, 11737).tip:find("Hôtel des ventes", 1, true) ~= nil)
check("Horde : d'abord Maybess Riverbreeze, à Gangrebois", now(o).text:find("Maybess", 1, true) and o.at.map == 1448 and o.at.x == 46.75, s)
check("fin : Mathredis, 30 po, et la caractéristique à choisir", o.steps[#o.steps].text:find("Mathredis Firestar, avec 30 po", 1, true) and o.steps[#o.steps].text:find("Agilité", 1, true) and o.steps[#o.steps].at.map == 1428, o.steps[#o.steps].text)
check("bloc court : les pylônes ne sont pas détaillés tant qu'on est aux plantes", not s:find("Collie", 1, true) and #o.steps <= 8, #o.steps)
FACTION = "Alliance"; o = read(); check("Alliance : Arathandris Silversky", now(o).text:find("Arathandris", 1, true) ~= nil and o.at.x == 54.15); FACTION = "Horde"
DONE[4102] = true; o = read(); check("quête faite : 6 fragments d'âme", now(o).item == 11515 and now(o).need == 6 and o.at.x == 46.75)
BAG[11515] = 6; o = read(); check("fragments réunis : les échanger", now(o).text:find("baumes", 1, true) ~= nil)
-- Avec un baume, à Gangrebois : la plante la plus proche ; une fois dessus, la suivante
BAG[11516], MAP, X, Y = 2, 1448, 0.41, 0.25
o = read(); check("baume en poche : la navetille la plus proche", now(o).item == 11951 and o.at.x == 40.56, o.at.x)
X, Y = 0.4056, 0.2035; o = read(); check("arrivé dessus : la suivante", o.at.x ~= 40.56, o.at.x)
X, Y = 0.41, 0.25; o = read(); check("… sans revenir aussitôt à la première", o.at.x ~= 40.56)
T = T + 400; o = read(); check("cinq minutes après : de nouveau proposée", o.at.x == 40.56)
-- À Un'Goro : les cristaux, même si les tubercules manquent encore
MAP, X, Y = 1449, 0.45, 0.45
o, s = read(); check("à Un'Goro : d'abord les quêtes de J.D. Collie", now(o).text:find("Collie", 1, true) ~= nil and o.at.map == 1449, s)
DONE[4321] = true; o = read(); check("faites : 10 cristaux verts, sur la carte", now(o).item == 11185 and now(o).need == 10 and o.at.map == 1449)
BAG[11185], BAG[11184] = 10, 10
o = read(); check("cristaux réunis : le pylône est", now(o).item == 11563 and o.at.x == 77.16 and o.at.y == 49.98, o.at.x)
BAG[11951], BAG[11563] = 4, 4
o = read(); check("reste le libram à acheter : la flèche connaît déjà Mathredis", now(o).item == 11737 and o.at.map == 1428)
BAG[11737] = 1; o = read(); check("tout réuni : chez Mathredis", o.now == #o.steps and o.at.label == "Mathredis Firestar")
BAG[11647] = 1; o, s = read(); check("arcanum obtenu : l'utiliser sur la pièce", now(o).text:find("Utilise-le", 1, true) ~= nil and #o.steps == 2, s); BAG[11647] = nil
-- Tous les autres arcanums : des étapes lisibles, un lieu, et la fin de la quête
BAG, DONE, MAP = {}, {}, 1454
local bad
for _, id in ipairs({ 11642, 11622, 11643, 11644, 11645, 11646, 11648, 11649, 18329, 18330, 18331 }) do
  BEST = { item = id, spell = 0, effect = 2543, stats = {}, name = "x" }
  local oo, ss = read(); print("  " .. id .. " : " .. ss)
  if not (oo.at and oo.now and #oo.steps >= 5) then bad = id end
  for _, st in ipairs(oo.steps) do if not ns.isStr(st.text) or st.text == "" or st.text:find("|c", 1, true) then bad = id end end
end
check("chaque arcanum : étapes, étape en cours et lieu", bad == nil, bad)
-- La fiche une fois suivi
BEST = { item = 11647, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" }; G.changed()
p = panel()
check("suivi : « M'y emmener », et « Ne plus suivre »", p.primary.text:GetText() == "M'y emmener" and p.third:IsShown() and p.third.text:GetText() == "Ne plus suivre à l'écran", p.primary.text:GetText())
check("verrouiller reste là", p.secondary:IsShown() and p.secondary.text:GetText():find("errouiller", 1, true) ~= nil)
p.third:GetScript("OnClick")(p.third)
check("plus suivi", not G.has("ench", 1) and hub.detail.primary.text:GetText() == "Suivre à l'écran")
ns:SetConfort("goals", false); p = panel()
check("réglage des objectifs coupé : le bouton d'avant", p.primary.text:GetText() == "Voir les BiS")
if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS, ARCANUMS : OK")
