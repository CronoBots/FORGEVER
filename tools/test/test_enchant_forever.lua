-- Enchantements absents des serveurs de WoW Forever (liste NOT_IN_GAME de Enchants.lua, faite par
-- tools/check_enchants.py) : jamais conseillés, pour aucune spé, aucun emplacement, aucune arme
dofile("tools/test/wowmock.lua")
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end

-- Liste lue dans le fichier : ce que le jeu chargera
local src = io.open("FORGEVER/Enchants.lua"):read("a")
local block = src:match("%-%- DÉBUT NOT_IN_GAME\n(.-)%-%- FIN NOT_IN_GAME\n")
assert(block, "repères NOT_IN_GAME présents")
local absent, n = {}, 0
for id in block:gmatch("%[(%d+)%] = true") do absent[tonumber(id)] = true; n = n + 1 end
-- Jamais trop large. Vide depuis le 18/12/2026 : les enchantements de Season of Discovery retirés (Loi de la nature…)
-- ne sont plus dans les fichiers du jeu, et ceux sans source (Bouclier - Score de critique, Main gauche - Intelligence
-- supérieure) sont arrivés avec les raids (quête « Dust to Dust », WoWSims Forever du 14/12/2026)
assert(n <= 25, "taille de la liste : " .. n)
local inData = {}
for _, row in ipairs((function() local t = {}; for r in io.open("FORGEVER/ItemsData.lua"):read("a"):match("ns.ENCHANTS_DB = {(.-)\n}"):gmatch('"([^"]*)"') do t[#t + 1] = r end; return t end)()) do
  inData[tonumber(row:match("^%d+|%d+|(%d*)|")) or 0] = true
end
for _, id in ipairs({ 273605, 273592, 273597, 273598 }) do assert(absent[id] or not inData[id], "absent du jeu : " .. id) end
for _, id in ipairs({ 274391, 274392, 274395, 274400 }) do assert(inData[id], "arrivé avec les raids : " .. id) end
-- Présents en jeu : SAF-T (objet en vente), Bouclier Esprit supérieur (recette de butin), Main gauche Sagesse
-- (formule vendue, parchemin « PTR Only »), Bracelets Agilité supérieure (recette de butin), renforts d'armure,
-- arcanums ; Gants - Force supérieure et Bottes - Vitesse (formules vendues contre des Faveurs de marchand),
-- Torse - Caractéristiques, Gants - Agilité, Bottes - Vitesse mineure (maître) : reliés à leur recette par le nom
for _, id in ipairs({ 279272, 16222, 273600, 249524, 252487, 252488, 18330, 11645, 273623, 289559, 273540, 273520,
  273530, 273458, 273461 }) do
  assert(not absent[id], "présent en jeu : " .. id)
end

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- Armes témoins : épée une main, bâton deux mains, bouclier, main gauche tenue, arme à distance
local WEAP = { [16] = { 13361, 13937 }, [17] = { 13361, 12602, 19312 }, [18] = { 13023 } }
local best, cases = {}, 0
for _, cls in ipairs(CLASSES) do
  PLAYER = { class = cls, level = 60, faction = "Horde", name = "Test" }
  local ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  for _, e in ipairs(ns.EnchantList()) do
    assert(not absent[e.item or 0], "liste du jeu sans " .. tostring(e.item))
    -- Reliés par le nom : la recette Forever, avec sa source (le sort de l'effet ne la donne pas)
    if cls == "WARRIOR" and e.item == 273623 then
      local r = ns.EnchantRecipe(e)
      assert(r and r.spell == 1248640 and r.src == "v" and r.favor, "Gants - Force supérieure : formule vendue (faveur)")
    elseif cls == "WARRIOR" and e.item == 273540 then
      local r = ns.EnchantRecipe(e)
      assert(r and r.spell == 13941 and r.src == "t", "Torse - Caractéristiques : maître")
    end
  end
  for _, prof in ipairs(ns.CLASSES[cls].tabs) do
    ns:InvalidateCaches("profil")
    ns._detected, ns._detectedByPoints = prof, true
    assert(ns:GetProfileKey() == prof, "spé forcée " .. prof)
    for _, slot in ipairs({ 1, 3, 15, 5, 9, 10, 7, 8, 16, 17, 18 }) do
      local links = WEAP[slot] and {} or { false }
      for _, id in ipairs(WEAP[slot] or {}) do links[#links + 1] = "|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[x]|h|r" end
      for _, link in ipairs(links) do
        local e = ns:BestEnchant(slot, link or nil)
        if e then
          cases = cases + 1
          assert(not absent[e.item or 0], prof .. " emplacement " .. slot .. " : " .. tostring(e.nameEN) .. " absent du jeu")
          best[prof .. ":" .. slot .. ":" .. (link and link:match("item:(%d+)") or "")] = e.item
        end
      end
    end
  end
end
assert(cases >= 250, "cas vérifiés : " .. cases)
-- Remplaçants attendus des enchantements retirés
assert(best["ROGUE_COMBAT:9:"] == 249524, "voleur : bracelets Agilité supérieure (recette de butin)")
assert(best["HUNTER_BM:9:"] == 249524, "chasseur : bracelets Agilité supérieure")
assert(best["WARRIOR_ARMS:10:"] == 273623, "guerrier : gants Force supérieure (formule à faveur)")
assert(best["SHAMAN_ENH:10:"] == 273623, "chaman Amélioration : gants Force supérieure")
assert(best["PRIEST_HOLY:17:12602"] == 16222, "prêtre Sacré : bouclier Esprit supérieur")
-- (formule au choix de la quête d'enchanteur du raid « Dust to Dust », n° 96422 : Wowhead Forever, lu le 18/12/2026)
assert(best["WARRIOR_PROT:17:12602"] == 274400, "guerrier Protection : bouclier Score de critique (quête du raid)")
assert(best["MAGE_FIRE:17:19312"] == 274391, "mage : main gauche Intelligence supérieure (quête du raid)")
print("OK enchantements : " .. n .. " absents de Forever jamais conseillés (" .. cases .. " cas), recettes reliées par le nom")
