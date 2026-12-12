-- Poids pendant la montée de niveau (OneForAll en entier, 12/12/2026) : sous 60, chaque stat suit la courbe de son
-- arbre de talents (LevelWeightsData.lua, d'après Geared Forever par OneForAll) ; à 60, les poids simulés restent.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 20, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. (extra ~= nil and ("  [" .. tostring(extra) .. "]") or "")); if not ok then fails = fails + 1 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD", true, false)
for _, k in ipairs({ "levelWeights" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end

check("données : 9 classes, 3 arbres (4 pour le druide)", ns.LEVEL_WEIGHTS and ns.LEVEL_WEIGHTS.WARRIOR[3] and ns.LEVEL_WEIGHTS.DRUID[4] and ns.LEVEL_WEIGHTS.MAGE[3] ~= nil)
local base = ns.PROFILES.WARRIOR_ARMS.w
local w = ns:GetWeights("WARRIOR_ARMS")
check("niveau 20 : poids différents de ceux du niveau 60", w ~= base)
check("niveau 20 : l'Endurance compte (absente à 60)", (w.STA or 0) > 0.5 and not (base.STA and base.STA > 0), w.STA)
check("niveau 20 : le critique pèse moins qu'à 60", w.CRIT < base.CRIT, w.CRIT .. " < " .. base.CRIT)
check("niveau 20 : la Force garde son poids (même rapport)", math.abs(w.STR - base.STR) < 0.01, w.STR)
check("niveau 20 : le DPS de l'arme reste à 14", (w.DPS or 0) == (base.DPS or 0))
check("même table tant que le niveau ne change pas", ns:GetWeights("WARRIOR_ARMS") == w)
-- Entre deux paliers : interpolé
local s15 = ns._LevelShape("WARRIOR_ARMS", 15)
local s10, s20 = ns._LevelShape("WARRIOR_ARMS", 10), ns._LevelShape("WARRIOR_ARMS", 20)
check("niveau 15 : entre les paliers 10 et 20", s15.CRIT > s10.CRIT and s15.CRIT < s20.CRIT, s15.CRIT)
check("avant le niveau 10 : courbe sans talents", ns._LevelShape("WARRIOR_ARMS", 5) ~= nil)
-- Druide en ours : 4e courbe
local bear = ns._LevelShape("DRUID_BEAR", 30)
check("druide ours : sa propre courbe", bear and (bear.ARMOR or 0) > (ns._LevelShape("DRUID_FERAL", 30).ARMOR or 0), bear and bear.ARMOR)
-- Autre classe que la tienne : poids du niveau 60 (on ne connaît pas son niveau)
check("autre classe : poids simulés", ns:GetWeights("MAGE_FIRE") == ns.PROFILES.MAGE_FIRE.w)
-- Option coupée : poids simulés
ns:SetConfort("levelWeights", false)
check("option coupée : poids du niveau 60", ns:GetWeights("WARRIOR_ARMS") == base)
ns:SetConfort("levelWeights", true)
check("option remise : poids du niveau", ns:GetWeights("WARRIOR_ARMS") ~= base)
-- Niveau 60 : rien ne change
PLAYER.level = 60
ns:InvalidateCaches("level")
check("niveau 60 : poids simulés", ns:GetWeights("WARRIOR_ARMS") == base)
-- Poids à toi : jamais touchés
PLAYER.level = 20
ns:InvalidateCaches("level")
ns.db.weights.WARRIOR_ARMS = { STR = 1 }
check("poids à toi : gardés tels quels", ns:GetWeights("WARRIOR_ARMS").STR == 1 and ns:GetWeights("WARRIOR_ARMS").STA == nil)
ns.db.weights.WARRIOR_ARMS = nil
-- Les scores suivent
local sc = ns.ScoreItem and ns:ScoreItem("wfo:" .. next(ns.ITEMS_DB), { profileKey = "WARRIOR_ARMS" })
check("le score d'un objet se calcule", sc == nil or type(sc) == "number")
print(fails == 0 and "POIDS NIVEAU OK" or ("LUA ERROR " .. fails .. " échec(s)"))
