-- Aides des quêtes coupées pour tout le monde (demandé le 13/12/2026 : elles proposaient des quêtes inutiles ou
-- fausses) : quêtes sur la carte et chez les PNJ, tournée de la flèche, étoile « vaut le détour ». Elles ne travaillent
-- plus, même chez qui les avait allumées ; leurs lignes quittent les Réglages ; le choix enregistré ne bouge pas.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

local PAUSED = { "mapQuests", "npcQuestTip", "questTour", "questValue" }
local CHILDREN = { "mapQuestGivers", "mapQuestTurnins", "mapQuestsContinent", "mapQuestsGrey", "mapQuestNoRoutes", "questTourLow" }
-- Un joueur qui avait tout allumé
local c = ns.db.confort
for _, k in ipairs(PAUSED) do c[k] = true end
for _, k in ipairs(CHILDREN) do c[k] = true end
c.arrow, c.questReward, c.autoAccept = true, true, true

local on = {}
for _, k in ipairs(PAUSED) do if ns:ConfortOn(k) then on[#on + 1] = k end end
for _, k in ipairs(CHILDREN) do if ns:ConfortOn(k) then on[#on + 1] = k end end
check("les quatre aides et leurs sous-options ne travaillent plus", #on == 0, table.concat(on, " "))
check("le reste des quêtes et la flèche marchent toujours", ns:ConfortOn("arrow") and ns:ConfortOn("autoAccept") and ns:ConfortOn("questReward"))
check("le choix enregistré du joueur ne bouge pas", c.mapQuests == true and c.questTour == true and c.questValue == true and c.npcQuestTip == true)
check("rien ne les rallume (ni ne les efface)", ns:SetConfort("questTour", true) == false and ns:SetConfort("mapQuests", false) == false
  and c.mapQuests == true and not ns:ConfortOn("questTour"))
check("ns.ConfortIsPaused : l'aide et ses sous-options", ns.ConfortIsPaused("mapQuests") and ns.ConfortIsPaused("mapQuestsGrey")
  and ns.ConfortIsPaused("questTourLow") and not ns.ConfortIsPaused("arrow") and not ns.ConfortIsPaused("questReward"))

-- Réglages : leurs lignes ne sont plus proposées, ni dans leur sujet ni dans la recherche
local function keysOf(cat, q)
  local out = {}
  for _, r in ipairs((ns._ConfortRows(cat, q))) do if r.key then out[r.key] = true end end
  return out
end
local hidden = {}
for _, cat in ipairs({ "quetes", "carte" }) do
  local k = keysOf(cat)
  for _, x in ipairs(PAUSED) do if k[x] then hidden[#hidden + 1] = x end end
  for _, x in ipairs(CHILDREN) do if k[x] then hidden[#hidden + 1] = x end end
end
check("Réglages : plus de ligne pour elles", #hidden == 0, table.concat(hidden, " "))
local carte = keysOf("carte")
check("Réglages : la flèche et ses autres options restent", carte.arrow and carte.arrowTravel)
local found = keysOf(nil, "carte du monde")
check("recherche dans les Réglages : pas trouvées", not found.mapQuests, "mapQuests")
found = keysOf(nil, "meilleur ordre")
check("recherche : la tournée non plus", not found.questTour)

-- « Tout allumer » : elles ne sont ni allumées ni comptées
c.questTour, c.questValue = false, false
local n = ns.ConfortAllOn({ "questTour", "questValue", "questLeftTip" })
check("« Tout allumer » : elles restent coupées et ne comptent pas", n == 1 and c.questTour == false and c.questValue == false
  and ns:ConfortOn("questLeftTip"), n)

-- Le jour où elles reviennent : le choix du joueur est là
for _, k in ipairs(PAUSED) do ns.CONFORT_PAUSED[k] = nil end
check("aides rallumées plus tard : le choix d'avant revient", ns:ConfortOn("mapQuests") and ns:ConfortOn("npcQuestTip"))
check("… et leurs lignes reviennent dans les Réglages", keysOf("carte").mapQuests == true and keysOf("quetes").npcQuestTip == true)

if fails > 0 then print("AIDES DES QUÊTES COUPÉES : " .. fails .. " ÉCHEC(S)"); os.exit(1) end
print("AIDES DES QUÊTES COUPÉES OK")
