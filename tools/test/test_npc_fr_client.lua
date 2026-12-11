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
if fails > 0 then os.exit(1) end
