-- Recettes de la guilde vues par l'ancien addon (20/12/2026, relecture de OneForAll : « Oui ») : reprises à part et
-- comptées seulement pour les membres encore dans la guilde, sans ta propre fiche, 30 jours au plus
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local now = time()
OneForAllDB = { guildRecipes = { ["Les Forever"] = {
  ["Thrallia"] = { t = now - 3600, Alchemy = { [3447] = true, [7181] = true }, FirstAid = { [3275] = true } },
  ["Parti"] = { t = now - 3600, Tailoring = { [3915] = true } },                 -- plus dans la guilde
  ["Sansaddon"] = { t = now - 40 * 86400, Enchanting = { [7418] = true } },       -- trop vieux
  ["Drakotan"] = { t = now, own = true, Leatherworking = { [2149] = true } },     -- ta propre fiche
} } }
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(n) if n == "OneForAll" then return true end return oldLoaded and oldLoaded(n) end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); for _ = 1, 20 do RunTimers() end
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end
local saved = ns.db.ofaGuildRecipes and ns.db.ofaGuildRecipes["Les Forever"]
check("reprises à part, métiers en français", saved and saved.Thrallia and saved.Thrallia.r["Alchimie"] == "s3447,s7181" and saved.Thrallia.r["Secourisme"] == "s3275")
check("ta propre fiche n'est pas reprise", saved and saved.Drakotan == nil)
local function knows(spell) local t = {}; for _, n in ipairs(ns:RecipeKnowers({ spell = spell })) do t[n] = true end; return t end
check("Thrallia (dans la guilde) connaît 3447", knows(3447)["Thrallia-Hurlesang"])
check("… et 3275 (secourisme)", knows(3275)["Thrallia-Hurlesang"])
check("membre parti : pas compté", next(knows(3915)) == nil)
check("liste de plus de 30 jours : pas comptée", next(knows(7418)) == nil)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
