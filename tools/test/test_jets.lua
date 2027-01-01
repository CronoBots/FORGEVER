-- Jets de butin du groupe : qui a pris quoi, le gagnant, ce que l'objet t'apporte ; la fenêtre vient et part toute seule
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local T = 1000; GetTime = function() return T end
RAID_CLASS_COLORS = RAID_CLASS_COLORS or { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, ROGUE = { r = 1, g = 0.96, b = 0.41 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 } }
local D = {}
C_LootHistory = { GetSortedInfoForDrop = function(e, k) return D[e .. ":" .. k] end, GetLootHistoryTime = function() return T end,
  GetSortedDropsForEncounter = function(e) local t = {}; for _, d in pairs(D) do t[#t + 1] = d end return t end }
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
for _, k in ipairs({ "rollWindow", "raidReserve" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local function link(id) return "|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[Objet " .. id .. "]|h|r" end
local function P(n, c, s, r, me) return { playerName = n, playerClass = c, state = s, roll = r, isSelf = me or false, playerGUID = "x" } end
check("rien avant le premier jet", WFOLieux_jets == nil)
D["7:1"] = { lootListKey = 1, itemHyperlink = link(272408), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4), P("Drakotan", "HUNTER", 0, nil, true), P("Ancien", "ROGUE", 3) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1)
local w = WFOLieux_jets
check("la fenêtre s'ouvre au premier jet", w and w:IsShown())
local r = w.rows[1]
check("gain pour ta spé sur l'objet", r.worth._text:find("%+40%.7") ~= nil, r.worth._text)
check("besoin 1, cupidité 1", r.sub._text:find("need") and r.sub._text:find("greed") and true, r.sub._text)
check("encore un à choisir", r.side._text:find("1") ~= nil, r.side._text)
check("barre du temps qui reste", r.bar:IsShown())
-- Les dés
D["7:1"].rollInfos = { P("Ancien", "ROGUE", 3, 99), P("Libre", "MAGE", 0, 42), P("Drakotan", "HUNTER", 0, 87, true) }
D["7:1"].winner = P("Drakotan", "HUNTER", 0, 87, true)
FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1)
check("gagné : il est pour toi, avec le dé", r.sub._text:find("pour toi") and r.side._text:find("87") and r.mine:IsShown(), r.sub._text .. r.side._text)
local live = ns._Rolls.drops()["7:1"].rolls
check("besoin avant cupidité, du plus haut au plus bas", live[1].roll == 87 and live[2].roll == 42 and live[3].roll == 99)
check("résultat gardé une seule fois", #select(3, ns._Rolls.drops()) == 1)
FireEvent("LOOT_HISTORY_UPDATE_DROP", 7, 1)
check("toujours une seule fois", #select(3, ns._Rolls.drops()) == 1)
-- Deux objets, l'un refusé par tous
D["7:2"] = { lootListKey = 2, itemHyperlink = link(19019), startTime = T, duration = 60, allPassed = true, rollInfos = { P("Libre", "MAGE", 5), P("Ancien", "ROGUE", 5) } }
T = T + 1; FireEvent("LOOT_HISTORY_UPDATE_ENCOUNTER", 7)
check("le plus récent en haut, personne n'en veut", w.rows[1].sub._text == "Personne n'en veut", w.rows[1].sub._text)
check("deux lignes", w.rows[2]:IsShown())
-- Le temps avant qu'elle se range : au choix
check("se range après 12 s au départ", ns:Confort("rollDelay") == 12)
ns:SetConfort("rollDelay", 60); T = T + 30; ns._Rolls.draw()
check("60 s choisies : encore là après 30 s", w:IsShown())
ns:SetConfort("rollDelay", 12); T = T - 30
-- Elle se range seule
T = T + 30; ns._Rolls.draw()
check("rangée une fois les jets finis", not w:IsShown())
-- À la demande
SlashCmdList.WFOPTIMIZER("jets")
check("/wfo jets : les derniers résultats", w:IsShown() and w.rows[1]:IsShown())
T = T + 100; ns._Rolls.draw()
check("ouverte à la main, elle reste", w:IsShown())
SlashCmdList.WFOPTIMIZER("jets")
check("une deuxième fois la ferme", not w:IsShown())
-- Fermée pendant un jet : elle ne revient pas pour cet objet, mais pour le suivant
D["8:1"] = { lootListKey = 1, itemHyperlink = link(272414), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 8, 1); check("nouveau jet : elle revient", w:IsShown())
w.close:GetScript("OnClick")(w.close); FireEvent("LOOT_HISTORY_UPDATE_DROP", 8, 1)
check("fermée : elle ne revient pas pour cet objet", not w:IsShown())
D["8:2"] = { lootListKey = 2, itemHyperlink = link(272406), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 8, 2); check("mais pour le suivant, oui", w:IsShown() and not w.rows[2]:IsShown())
-- « Sans les objets verts » : un objet vert ne fait pas venir la fenêtre, un bleu oui
w.close:GetScript("OnClick")(w.close)
ns:SetConfort("rollNoGreen", true); T = T + 1
local function green(id) return "|cff1eff00|Hitem:" .. id .. "::::::::60:::::|h[Vert " .. id .. "]|h|r" end
D["10:1"] = { lootListKey = 1, itemHyperlink = green(999001), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 10, 1)
check("sans les objets verts : un vert ne l'ouvre pas", not w:IsShown())
D["10:2"] = { lootListKey = 2, itemHyperlink = link(272407), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 10, 2)
check("sans les objets verts : un bleu l'ouvre, seul", w:IsShown() and w.rows[1].d and w.rows[1].d.id == "10:2" and not w.rows[2]:IsShown())
ns:SetConfort("rollNoGreen", false) -- (au clic, sans autre redessin)
check("option coupée : le vert revient", w.rows[2]:IsShown())
-- Réglage coupé
ns:SetConfort("rollWindow", false); T = T + 1
D["9:1"] = { lootListKey = 1, itemHyperlink = link(272411), startTime = T, duration = 60, rollInfos = { P("Libre", "MAGE", 4) } }
FireEvent("LOOT_HISTORY_UPDATE_DROP", 9, 1); check("réglage coupé : rien", not w:IsShown())
check("le conseil de jet est dans le même groupe de réglages", ns.ConfortRow("rollAdvice") and ns.ConfortRow("rollWindow") and true)
print(fails == 0 and "OK     jets de butin" or ("ÉCHEC  " .. fails))
