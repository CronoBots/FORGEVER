-- Noms des boss propres à WoW Forever : demandés au client dans sa langue, appris et réutilisés (raids de Forever : leur nom français manque encore dans la base)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
GetLocale = function() return "frFR" end
local answers = { [250070] = "Vieux rôdeur des ténèbres" }
local asked = 0
C_TooltipInfo = { GetHyperlink = function(link)
  asked = asked + 1
  local id = tonumber(link:match("Creature%-0%-0%-0%-0%-(%d+)%-"))
  return answers[id] and { lines = { { leftText = answers[id] } } } or { lines = {} }
end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ResolveNpcNames({ 250070, 250081 })
check("nom français appris du client", ns.NpcName(250070) == "Vieux rôdeur des ténèbres")
check("sans réponse : nom anglais en attendant", ns.NpcName(250081) == "Time-Lost Battalion")
answers[250081] = "Bataillon perdu"
RunTimers()
check("réponse tardive : réessai", ns.NpcName(250081) == "Bataillon perdu")
local n = asked
ns:ResolveNpcNames({ 250070, 250081 })
check("pas de nouvelle demande pour un nom connu", asked == n)
-- Donjons : le nom officiel du combat, dans la table du jeu (EncounterData.lua)
check("noms officiels des boss de donjon", ns.NpcName(10558) == "Chanteloge Forrestin" and ns.NpcName(247207) == "Béhémoth noiregueule" and ns.NpcName(10440) == "Baron Vaillefendre")
-- Noms appris en croisant un PNJ : sur un client français seulement. Une session en anglais (captures, autre langue) ne laisse
-- pas de noms anglais derrière elle
local unit = { id = 10558, name = "Chanteloge Forrestin" }
UnitExists = function() return true end
UnitGUID = function() return "Creature-0-0-0-0-" .. unit.id .. "-0" end
UnitName = function() return unit.name end
ns.db.npcNames[10558] = nil
ns:LearnNpcName("target")
check("client français : nom croisé, gardé", ns.db.npcNames[10558] == "Chanteloge Forrestin")
GetLocale = function() return "enUS" end
unit.name = "Hearthsinger Forresten"
ns:LearnNpcName("target")
check("client anglais : le nom français reste", ns.db.npcNames[10558] == "Chanteloge Forrestin")
ns.db.npcNames[10558] = nil
ns:LearnNpcName("target")
check("client anglais : rien de gardé", ns.db.npcNames[10558] == nil)
if fails > 0 then os.exit(1) end
