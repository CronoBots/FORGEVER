-- Noms des boss propres à WoW Forever : demandés au client dans sa langue, appris et réutilisés
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
GetLocale = function() return "frFR" end
local answers = { [247207] = "Béhémoth gueule-noire" }
local asked = 0
C_TooltipInfo = { GetHyperlink = function(link)
  asked = asked + 1
  local id = tonumber(link:match("Creature%-0%-0%-0%-0%-(%d+)%-"))
  return answers[id] and { lines = { { leftText = answers[id] } } } or { lines = {} }
end }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ResolveNpcNames({ 247207, 247231 })
check("nom français appris du client", ns.NpcName(247207) == "Béhémoth gueule-noire")
check("sans réponse : nom anglais en attendant", ns.NpcName(247231) == "Unbound Spirit")
answers[247231] = "Esprit délivré"
RunTimers()
check("réponse tardive : réessai", ns.NpcName(247231) == "Esprit délivré")
local n = asked
ns:ResolveNpcNames({ 247207, 247231 })
check("pas de nouvelle demande pour un nom connu", asked == n)
if fails > 0 then os.exit(1) end
