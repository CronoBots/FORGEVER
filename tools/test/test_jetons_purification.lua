-- Jetons de palier 1 : la quête de purification chez Loren Ravenlock (mont Hyjal), avec les deux objets de boss à
-- apporter, dans l'infobulle du jeton et de ses pièces (Wowhead Forever, 20/12/2026).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local n, quests = 0, {}
for token, t in pairs(ns.TOKEN_QUESTS) do
  n = n + 1
  if t[1] then quests[t[1]] = true end
  check("jeton " .. token .. " connu de la table des pièces", ns.IsTierToken(token))
end
check("18 jetons, 18 quêtes", n == 18 and (function() local c = 0 for _ in pairs(quests) do c = c + 1 end return c end)() == 18)

local lines = {}
local tip = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " " .. b end }
ns.QuestTitle = function(q, fb) return fb end
ns._TokenQuestLines(tip, 279031)
local all = table.concat(lines, "\n")
check("nom de la quête", all:find("The Eyes of the Spire", 1, true) ~= nil)
check("Loren Ravenlock et sa place", all:find("Loren Ravenlock", 1, true) and all:find("68.6", 1, true))
check("boss des objets : Drakkisath", all:find("Drakkisath", 1, true) ~= nil)
lines = {}
ns._TokenQuestLines(tip, 279039)
check("tribut des Gordok : le coffre", table.concat(lines, "\n"):find("Gordok", 1, true) ~= nil)
print(fails == 0 and "TOUT VA BIEN" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
