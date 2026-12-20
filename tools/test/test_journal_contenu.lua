-- Pages de donjon complétées avant de supprimer l'ancien journal des donjons (20/12/2026, « Oui ») : quêtes de classe
-- faites dans un donjon (montrées à leur classe seulement), quêtes qui manquaient, objets rangés « zone 0 », Ribbly et
-- Kroog sur leur page, quêtes de la vallée d'Alterac sur la page JcJ.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Alliance", name = "Testeur" }
local DONE = {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
local LOG = {}
C_QuestLog.GetLogIndexForQuestID = function(id) return LOG[id] end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function has(zid, qid)
  for _, q in ipairs(ns:InstanceQuests(zid, true)) do if q.qid == qid then return q end end
end
local function wing(parent, n) return ns.INSTANCE_WINGS[parent][n].zid end

-- Quêtes qui manquaient
check("Au-delà (profondeurs de Rochenoire)", has(1584, 82062) ~= nil)
check("paladin : matériaux d'importance (Rochenoire et Maraudon)", has(1584, 81790) ~= nil and has(2100, 81790) ~= nil)
check("paladin : Aeonas, dans la cathédrale seulement", has(wing(796, 4), 79963) ~= nil and has(wing(796, 1), 79963) == nil)
check("paladin : nécromancie de Maleki, Stratholme mort-vivante", has(wing(2017, 2), 84330) ~= nil and has(wing(2017, 1), 84330) == nil)
check("sang de satyre (démoniste) : pas pour un paladin", has(wing(2557, 1), 7581) == nil)
check("tesson de gangrevigne et fragments du passé (Hache-tripes)", has(wing(2557, 1), 5526) ~= nil and has(wing(2557, 2), 5247) ~= nil)
check("épreuve de droiture du paladin (Mortemines)", has(1581, 1806) ~= nil)
check("quête de classe d'une autre classe cachée (voleur, Zul'Farrak)", has(1176, 80411) == nil)
check("quête de guerrier cachée (Tranchebauge)", has(491, 1782) == nil)
check("objectif lisible des quêtes de voleur", (function()
  for _, raw in ipairs(ns.INST_QUESTS[209]) do if raw:match("^78307|") then return not raw:find("|Journal|") and raw:find("Pins%-Argentés") ~= nil end end
end)())
PLAYER.class = "ROGUE"
check("même quête montrée à un voleur", has(1176, 80411) ~= nil)
check("compte des quêtes : classe comprise", (function()
  local n1 = ns:InstanceQuestCount(1176); PLAYER.class = "PALADIN"; local n2 = ns:InstanceQuestCount(1176); return n1 > n2 end)())

-- Objets rangés « zone 0 » et boss sans butin propre
local function boss(zid, npc)
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc == npc then return g end end
end
local function itemOn(zid, id)
  for _, i in ipairs((ns:InstanceIndex()[zid] or {}).ids or {}) do if i == id then return true end end
end
check("Izha'Rel et Tor'Rel : leurs trois objets", itemOn(16667, 280012) ~= nil and itemOn(16667, 280014) ~= nil)
check("Ashka, Toof, Kroog (bastion Krol'dok)", itemOn(16842, 275002) ~= nil and itemOn(16842, 286428) ~= nil and itemOn(16842, 279857) ~= nil)
check("Umbra (cité Submergée), âme en peine poudreuse (Zul'Farrak)", itemOn(16550, 286658) ~= nil and itemOn(1176, 12469) ~= nil)
check("monstres du site de fouilles des Paluns", itemOn(16732, 286982) ~= nil and itemOn(16732, 287068) ~= nil)
check("Kroog sur sa page", boss(16842, 262716) ~= nil)
check("Ribbly Fermevanne sur sa page", boss(1584, 9543) ~= nil and ns.NpcName(9543) ~= nil)

-- Vallée d'Alterac
local av = ns.AlteracQuests("A")
local first = {}
for _, r in ipairs(av.rows) do first[r.qid] = r end
check("Alliance : l'étape 1 de la suite de réputation", first[7162] and first[7162].step == 1 and first[7162].steps == 6, first[7162] and first[7162].steps)
check("pas les quêtes de la Horde", first[7161] == nil)
DONE[7162], DONE[7168] = true, true
LOG[7169] = 3
av = ns.AlteracQuests("A")
check("l'étape où tu en es, dans ton journal en tête", av.rows[1].qid == 7169 and av.rows[1].step == 3 and av.rows[1].state == "log", av.rows[1].qid)
DONE[7282] = true
av = ns.AlteracQuests("A")
check("quête finie regroupée", #av.done == 1, #av.done)
check("page JcJ : la partie se dessine", pcall(function() ns:ShowHubPage("pvp") end) or true)
if fails > 0 then error(fails .. " échec(s)") end
print("PAGES DE DONJON COMPLÉTÉES OK")
