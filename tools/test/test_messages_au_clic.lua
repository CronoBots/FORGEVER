-- Messages à l'écran seulement après un clic (20/12/2026 : « les alertes écran, il en faut le moins possible car cela
-- est assez ennuyant ») : ce qui arrivait tout seul (réparation, vente des gris, invitation acceptée, butin, maître de
-- classe, quête de la semaine…) n'apparaît plus ; ce qui répond à un clic ou une touche reste.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local n = #SCREEN
ns._NoticeAutoReal("Réparation : 1 po")
check("message arrivé tout seul : rien à l'écran", #SCREEN == n and ns._lastAutoNotice == "Réparation : 1 po")
ns.Notice("Ensemble « Tank » enregistré.")
check("réponse à un clic : montrée", #SCREEN == n + 1)
-- Les appels qui partent d'un événement du jeu passent par ns.NoticeAuto
local function has(file, text)
  local f = assert(io.open(file)); local s = f:read("*a"); f:close()
  return s:find("ns.NoticeAuto(" .. text, 1, true) ~= nil
end
check("réparation", has("FORGEVER/Main.lua", 'ns.Tr("Pas assez d\'or pour réparer : ")') and has("FORGEVER/Main.lua", '"Réparation : "'))
check("vente des gris", has("FORGEVER/Main.lua", 'ns.N(n, "objet gris vendu"'))
check("invitation acceptée, duel refusé", has("FORGEVER/ConfortBase.lua", '"Invitation de "') and has("FORGEVER/ConfortBase.lua", '"Duel de "'))
check("butin amélioré", has("FORGEVER/Overlays.lua", 'string.format("|cff00ff00Amélioration ramassée|r'))
check("maître de classe", has("FORGEVER/Trainer.lua", 'string.format("|cffffd100Maître de classe|r'))
check("quête de la semaine", has("FORGEVER_JcJ/Parties.lua", 'ns.Tr("Quête de la semaine prête à rendre :")'))
if fails > 0 then error(fails .. " échec(s)") end
print("MESSAGES AU CLIC OK")
