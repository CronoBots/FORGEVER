-- Reprise des réglages de l'autre addon corrigée (20/12/2026, relecture avant suppression) : ses valeurs de départ
-- (Gear Score allumé, gain sur tout l'équipement, opacité 100) et ses noms de listes BiS (« t1 » : raid), relue une fois
-- pour un ancien joueur, sans toucher ce qu'il a réglé ici
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
OneForAllDB = { qol = { bisTipList = "t1" } }
OneForAllCharDB = {}
WFO_DB = { optsV = 12, confort = { infoBarAlpha = 50 },
  confortSeen = { gearScore = true, tipMode = true, bisTipList = true, infoBarAlpha = true, lmSkyborne = true } }
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return true end return oldLoaded and oldLoaded(n) end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); for _ = 1, 20 do RunTimers() end
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end
check("Gear Score : allumé comme là-bas", ns:Confort("gearScore") == true)
check("gain : sur tout l'équipement comme là-bas", ns:Confort("tipMode") == "overall", ns:Confort("tipMode"))
check("liste BiS « t1 » : raid", ns:Confort("bisTipList") == "raid", ns:Confort("bisTipList"))
check("opacité réglée ici (50) : gardée", ns:Confort("infoBarAlpha") == 50, ns:Confort("infoBarAlpha"))
check("Célestins : éteint pour une autre race", not ns:Confort("lmSkyborne"))
check("sauvegarde à jour", WFO_DB.optsV == 13)
if fails > 0 then error(fails .. " échec(s)") end
print("CONVERSIONS OK")
