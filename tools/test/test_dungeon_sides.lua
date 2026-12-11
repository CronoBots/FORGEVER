-- Stratholme enchaîné : partie vivante puis partie morte (demandé le 11/12/2026, capture à l'appui : arrivé au Défi, la
-- fenêtre montrait toujours la partie vivante). Le lieu sous la mini-carte dit l'aile ; chaque partie a son temps, son or
-- et ses boss ; on peut revenir en arrière, recharger l'interface et regarder l'autre partie avec les flèches.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local NOW, GOLD = 1000000, 5000
time = function(t) return t and os.time(t) or NOW end
local realDate = date or os.date
date = function(f, t) return (realDate)(f, t or NOW) end
GetMoney = function() return GOLD end
INSIDE, ZONE, INAME, SUB, UNITS = false, "Maleterres de l'est", "", "", {}
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return SUB end
InCombatLockdown = function() return false end
UnitGUID = function(u) return UNITS[u] and ("Creature-0-0-0-0-" .. UNITS[u] .. "-0000") or nil end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
ns.Notice = function() end
local st = ns._DungeonState
local LIVE, DEAD = 9020171, 9020172
local function go(sub) SUB = sub; FireEvent("ZONE_CHANGED") end
local function gold(n) GOLD = GOLD + n; FireEvent("PLAYER_MONEY") end
local function title() return clean(WFODungeonFrame.title._text) end
local function count() return clean(WFODungeonFrame.count._text) end
local function foot() ns.PaintRunFoot(); return clean(WFODungeonFrame.foot._text) end
local function detail() local t = {}; for _, e in ipairs(ns.RunDetails() or {}) do t[#t + 1] = e[1] .. (e[2] and " " .. clean(e[2]) or "") end return table.concat(t, " | ") end

INSIDE, ZONE, INAME, SUB = true, "Stratholme", "Stratholme", "Place du Roi"
ns:UpdateDungeonWindow()
check("Place du Roi : partie vivante", title():find("Vivante", 1, true) and ns._Run().zid == LIVE)
NOW = NOW + 600; gold(300); ns._DungeonKilledByName(ns.NpcName(10808))
NOW = NOW + 100; FireEvent("ENCOUNTER_END", 478, "Balnazzar", 1, 5, 1)
check("Balnazzar : partie vivante terminée", ns._Run().done == 700 and foot() == "11:40", foot())
-- L'allée qui relie les deux moitiés ne dit rien ; Le Défi, si
NOW = NOW + 50; go("Allée du festival"); check("Allée du festival : rien ne change", title():find("Vivante", 1, true))
NOW = NOW + 50; go("Le Défi")
check("Le Défi : partie morte", title():find("Mort", 1, true) and st.zid == DEAD, title())
check("ses boss, aucun vaincu", count():find("^Boss 0 / ") ~= nil, count())
check("son temps part de zéro, il tourne", foot() == "0:00" and ns._Run().partial)
check("l'autre partie reste visible au survol", detail():find("Stratholme – Vivante 11:40 · 3", 1, true), detail())
NOW = NOW + 90; gold(1000); check("temps et or de cette partie", foot() == "1:30" and ns._Run().gold == 1000)
-- Retour pour un boss oublié, puis de nouveau la partie morte : rien n'est perdu
go("Place des croisés")
check("retour côté vivant : ses boss et son temps", title():find("Vivante", 1, true) and count():find("^Boss 2 / ") and foot() == "11:40" and ns._Run().gold == 300, count())
NOW = NOW + 500; go("Place des Anciens")
check("de nouveau côté mort : le temps passé ailleurs ne compte pas", foot() == "1:30", foot())
-- Corps d'un boss vivant croisé depuis la partie morte : coché de son côté
ns._DungeonKilledByName(ns.NpcName(10516))
check("boss de l'autre partie : la course ne change pas", ns._Run().zid == DEAD and not ns._Run().killed[10516] and st.killed[10516])
-- Boss de l'autre côté aperçu à travers un mur : le lieu fait foi
UNITS.nameplate1 = 10811; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("barre de vie d'un boss vivant : le lieu fait foi", st.wing == 2)
-- Flèches : regarder l'autre partie
local prev = WFODungeonFrame.prev; prev:GetScript("OnClick")(prev)
check("flèche : partie vivante regardée, la course reste", title():find("Vivante", 1, true) and ns._Run().zid == DEAD)
go("Le Défi"); check("toujours du même côté : choix gardé", title():find("Vivante", 1, true))
go("Place des croisés"); go("Place du massacre"); check("entrée dans l'autre partie : la fenêtre suit de nouveau", title():find("Mort", 1, true) and not st.manual)
-- Interface rechargée dans un lieu sans nom : on reprend où on en était
NOW = NOW + 30; local before = foot()
ns.RunLeave(true); st.killed, st.zone, st.parent = {}, nil, nil; SUB = ""
ns:UpdateDungeonWindow()
check("rechargée : même partie, même temps, boss des deux parties", title():find("Mort", 1, true) and foot() == before and st.killed[10808] and st.killed[10812] and st.killed[10516], title() .. " " .. foot())
go("L'Abattoir"); NOW = NOW + 60; FireEvent("ENCOUNTER_END", 484, "Baron Vaillefendre", 1, 5, 1)
check("Baron : partie morte terminée, sans record (commencée en route)", ns._Run().done == 180 and not select(3, ns._Run())[DEAD] and select(3, ns._Run())[LIVE] == 700, ns._Run().done)
-- Sortie : une ligne par partie
INSIDE, ZONE, INAME, SUB = false, "Maleterres de l'est", "", ""; FireEvent("PLAYER_LEAVING_WORLD"); ns:UpdateDungeonWindow()
local cur, runs = ns._Run()
check("historique : une ligne par partie", cur == nil and #runs == 2 and runs[1].zid == DEAD and runs[1].full and runs[1].gold == 1000 and runs[2].zid == LIVE and runs[2].d == 700 and runs[2].gold == 300, #runs)
check("plus rien en attente", ns.db.confortChar[ns.charKey].runParts == nil)
-- Mal devinée à l'entrée (aucun boss vaincu) : le temps continue
NOW = NOW + 7200; INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme"; ns:UpdateDungeonWindow()
NOW = NOW + 40; go("Chapelle d’Alonsus")
check("partie mal devinée : corrigée, le temps continue, record possible", title():find("Mort", 1, true) and foot() == "0:40" and not ns._Run().partial, foot())
-- Client en anglais, Monastère écarlate
INSIDE = false; ns:UpdateDungeonWindow(); INSIDE, ZONE, INAME, SUB = true, "Monastère Écarlate", "Monastère Écarlate", "Footman's Armory"; ns:UpdateDungeonWindow()
check("Monastère : l'aile d'après le lieu", title():find("Armurerie", 1, true), title())

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK les deux parties d'un donjon") end
