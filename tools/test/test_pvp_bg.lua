-- Champs de bataille (demandé le 18/12/2026) : chaque partie notée (durée, victoire, honneur, points de rang) quand
-- l'option est allumée, rien sinon ; la page JcJ dit lequel rapporte le plus à l'heure.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NOW = NOW or 0
GetTime = function() return NOW end
local INST = { "Orgrimmar", "none", 0, "", 5, 0, false, 1 }
GetInstanceInfo = function() return unpack(INST) end
local HONOR, PTS, WINNER = 1000, 360, nil
GetPVPSessionStats = function() return 3, HONOR end
GetBattlefieldWinner = function() return WINNER end
C_MajorFactions = C_MajorFactions or {}
C_MajorFactions.GetMajorFactionProgressionInfo = function() return { renownLevel = 2, renownReputationEarned = PTS, renownLevelThreshold = 1050 } end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or ""))
  if not ok then fails = fails + 1 end
end
local function enter(name, map) INST = { name, "pvp", 0, "", 40, 0, false, map }; FireEvent("PLAYER_ENTERING_WORLD", false, false) end
local function leave() INST = { "Orgrimmar", "none", 0, "", 5, 0, false, 1 }; FireEvent("PLAYER_ENTERING_WORLD", false, false) end
local function play(name, map, min, honor, pts, won)
  enter(name, map)
  NOW = NOW + min * 60
  HONOR, PTS = HONOR + honor, PTS + pts
  WINNER = won and 0 or 1
  FireEvent("UPDATE_BATTLEFIELD_STATUS", 1)
  NOW = NOW + 90 -- (attente avant de sortir : pas comptée)
  leave()
  WINNER = nil
end

check("option éteinte au départ", not ns:ConfortOn("bgStats"))
play("Goulet des Chanteguerres", 489, 20, 400, 200, true)
check("éteinte : rien n'est noté", #ns:BGStats() == 0)

ns:SetConfort("bgStats", true)
play("Goulet des Chanteguerres", 489, 20, 400, 200, true)
play("Goulet des Chanteguerres", 489, 30, 500, 250, false)
play("Bassin Arathi", 529, 15, 600, 300, true)
-- Entré puis ressorti aussitôt : pas une partie
enter("Bassin Arathi", 529); NOW = NOW + 20; leave()
local list, last = ns:BGStats()
local by = {}
for _, x in ipairs(list) do by[x.map] = x end
local wsg, ab = by[489], by[529]
check("deux champs de bataille notés", #list == 2 and wsg and ab)
check("Goulet : 2 parties, 1 victoire, 25 min en moyenne", wsg.n == 2 and wsg.w == 1 and math.abs(wsg.min - 25) < 0.01, wsg and (wsg.n .. " " .. wsg.w .. " " .. wsg.min))
check("Goulet : 900 honneur en 50 min = 1 080 à l'heure", math.abs(wsg.honorH - 1080) < 0.5, wsg.honorH)
check("Bassin : 2 400 honneur et 1 200 points à l'heure", math.abs(ab.honorH - 2400) < 0.5 and math.abs(ab.ptsH - 1200) < 0.5)
check("le plus rentable en tête, marqué", list[1] == ab and ab.bestHonor and ab.bestPts and not wsg.bestHonor)
check("sortie aussitôt entré : pas comptée", ab.n == 1)
check("dernières parties gardées, la plus récente d'abord", #last == 3 and last[1].map == 529 and last[1].won == true and last[1].honor == 600)
-- Honneur du jour remis à zéro pendant la partie : gain non compté, la partie si
enter("Bassin Arathi", 529); NOW = NOW + 600; HONOR = 50; leave()
list = ns:BGStats(); for _, x in ipairs(list) do by[x.map] = x end
check("honneur remis à zéro : partie comptée, gain pas inventé", by[529].n == 2 and math.abs(by[529].honorH - 2400) < 0.5, by[529].honorH)

-- Page JcJ : la section, le plus rentable marqué
local function clean(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rows()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows) do
    if r._shown then t[#t + 1] = { head = r.isHead and clean(r.head._text) or nil, name = not r.isHead and clean(r.name._text) or nil,
      sub = r.sub and clean(r.sub._text), right = r.right and clean(r.right._text), right2 = r.right2 and clean(r.right2._text) } end
  end
  return t
end
local function findRow(list, key, text) for _, r in ipairs(list) do if r[key] and r[key]:find(text, 1, true) then return r end end end
ns:ShowHub("pvp"); RunTimers()
local L = rows()
local r = findRow(L, "name", "Bassin Arathi")
check("page JcJ : section des champs de bataille", findRow(L, "head", "Champs de bataille") ~= nil)
check("Bassin Arathi : à l'heure (la partie sans points en compte aussi), le plus rentable", r and r.right == "2 400 honneur/h" and r.right2 == "720 points/h" and r.sub:find("le plus rentable", 1, true), r and (tostring(r.right) .. " | " .. tostring(r.right2) .. " | " .. tostring(r.sub)))
ns:SetConfort("bgStats", false); ns:ShowHub("home"); ns:ShowHub("pvp"); RunTimers()
check("option éteinte : une ligne pour l'allumer", findRow(rows(), "name", "Savoir lequel rapporte le plus") ~= nil)
-- Grade avec le pseudo dans les listes JcJ (demandé le 18/12/2026)
check("grade devant le pseudo : Garde de pierre Drakotan", ns:PvPRankedName("Drakotan-Hurlesang", 6, true) == "Garde de pierre Drakotan", ns:PvPRankedName("Drakotan-Hurlesang", 6, true))
check("sans rang : le pseudo seul", ns:PvPRankedName("Drakotan-Hurlesang", 0, true) == "Drakotan")
check("Alliance : Chevalier Zoé", ns:PvPRankedName("Zoé", 6, false) == "Chevalier Zoé", ns:PvPRankedName("Zoé", 6, false))
check("aucun message dans la discussion", #(CHAT or {}) == 0)
if fails > 0 then error(fails .. " échec(s)") end
