-- Maître de classe : sorts à apprendre (chasseur niveau 12, Tir des arcanes rang 1 déjà connu)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 12, faction = "Horde", name = "Test" }
local KNOWN = { [1494] = true, [13163] = true, [1978] = true, [3044] = true, [1130] = true, [5116] = true }
function IsPlayerSpell(id) return KNOWN[id] or false end
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return "Sort" .. id end
C_Spell.GetSpellSubtext = function() return "Rang 1" end
C_Spell.GetSpellTexture = function() return "x" end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now, soon, cost = ns:TrainerList(4)
print("à apprendre :", #now, "coût", cost, "bientôt :", #soon)
local ids = {}
for _, e in ipairs(now) do ids[e.id] = true end
-- 14281 (Tir des arcanes rang 2, niv. 12) exige 3044, connu : proposé ; 1513 (niv. 14) : pas encore
print("Tir des arcanes rang 2 proposé :", ids[14281] and "oui" or "NON", " · sort du niveau 14 proposé :", ids[1513] and "OUI (erreur)" or "non")
ns:ShowHub("trainer")
local n = 0 for _, d in ipairs(WFOHubFrame.list) do if d.spellID and not (d.key or ""):find("^arme:") then n = n + 1 end end -- (sans les maîtrises d'armes, en dessous)
print("lignes de la page :", n)
local P = ns:TrainerPlan(6)
local want = #P.now + #P.soon + #P.blocked + #P.quests + #P.pet + #P.petLater
print("attendu :", want)
print((#now > 0 and ids[14281] and not ids[1513] and n == want) and "MAÎTRE OK" or "ÉCHEC")
