-- Le parcours d'un joueur, pour chaque quête et dans les deux camps (01/01/2027, « pourquoi ne fais-tu pas ces tests
-- toi-même ? ») : quête prise → la flèche et la carte montrent un de ses lieux ; finie → la flèche mène à quelqu'un de ton
-- camp à qui la rendre, et la carte ne montre plus rien. Le jeu ne donne aucune place ici : le pire des cas.
-- Les lieux attendus sont relus ici dans les données brutes, sans passer par le code de l'addon.
dofile("tools/test/wowmock.lua")
local MAPS = dofile("tools/test/cartes_monde.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local HERE, N, W = 1454, 0, 0
local function worldOf(map, x, y) local m = MAPS[map]; return m[4] - (m[4] - m[2]) * y, m[5] - (m[5] - m[3]) * x end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
UnitPosition = function() return N, W, 0, MAPS[HERE][1] end
GetPlayerFacing = function() return 0 end
IsInInstance = function() return false end
UnitOnTaxi = function() return false end
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end, GetBestMapForUnit = function() return HERE end, GetPlayerMapPosition = function() end,
  GetMapInfo = function(id) local m = MAPS[id]; return m and { mapID = id, name = m[8], mapType = m[6], parentMapID = m[7] } or nil end,
  GetMapInfoAtPosition = function() end,
  GetWorldPosFromMapPos = function(map, p) if not MAPS[map] then return nil end local n, w = worldOf(map, p.x, p.y); return MAPS[map][1], CreateVector2D(n, w) end,
  GetUserWaypoint = function() end, ClearUserWaypoint = function() end, SetUserWaypoint = function() end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
local Q, OBJ, DONE
C_SuperTrack = { IsSuperTrackingCorpse = function() return false end, IsSuperTrackingUserWaypoint = function() return false end, GetSuperTrackedQuestID = function() return Q end,
  IsSuperTrackingAnything = function() return true end, SetSuperTrackedUserWaypoint = function() end, ClearAllSuperTracked = function() end }
C_Navigation = { GetNextWaypointForMap = function() end }
C_QuestLog.GetNextWaypoint = function() end
C_QuestLog.GetQuestsOnMap = function() return {} end
C_QuestLog.GetTitleForQuestID = function(q) return "Quête " .. q end
C_QuestLog.ReadyForTurnIn = function() return DONE end
C_QuestLog.IsComplete = function() return DONE end
C_QuestLog.GetNumQuestWatches = function() return 1 end
C_QuestLog.GetQuestIDForQuestWatchIndex = function() return Q end
C_QuestLog.GetDistanceSqToQuest = function() return nil end
C_QuestLog.GetNumQuestLogEntries = function() return 1 end
C_QuestLog.GetInfo = function() return { questID = Q, title = "Quête " .. Q } end
C_QuestLog.GetQuestObjectives = function() return OBJ end
C_QuestLog.GetQuestWatchType = function() return 0 end
GetQuestUiMapID = function() return 0 end

-- Données brutes, lues à part
local ABC, V = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-", {}
for i = 1, 64 do V[ABC:sub(i, i)] = i - 1 end
local function at(map, x, y) return string.format("%d:%.1f:%.1f", map, x, y) end
local TYPE = { m = "monster", i = "item", o = "object", e = "event", x = "log" }

local total, count = 0, { take = 0, back = 0 }
for _, side in ipairs({ "Horde", "Alliance" }) do
  PLAYER = { class = "HUNTER", level = 60, faction = side, name = "Parcours" }
  UnitFactionGroup = function() return side end
  ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  ns:SetConfort("questAreas", true); ns:SetConfort("questAreasTracked", false)
  local A, mine, other = ns._Fleche, side == "Horde" and "H" or "A", side == "Horde" and "A" or "H"
  local CITY = { [1453] = "A", [1455] = "A", [1457] = "A", [1454] = "H", [1456] = "H", [1458] = "H" }
  HERE = side == "Horde" and 1454 or 1453; N, W = worldOf(HERE, 0.5, 0.5)
  local quests = {}
  local function quest(q) q = tonumber(q); quests[q] = quests[q] or { keys = {}, ends = {} }; return quests[q] end
  for map, raw in pairs(ns.QUEST_SPOTS) do
    for q, rest in ("\n" .. raw):gmatch("\n(%d+) ([^\n]+)") do
      for key, code in rest:gmatch("(%a%d)(%S+)") do
        local k = quest(q).keys; k[key] = k[key] or {}
        for a, b, c, d in code:gmatch("(.)(.)(.)(.).") do k[key][at(map, (V[a] * 64 + V[b]) / 40.95, (V[c] * 64 + V[d]) / 40.95)] = map end
      end
    end
  end
  local camp = {}; for s, l in pairs(ns.NPC_CAMP_LIST) do for n in l:gmatch("%d+") do camp[n] = s end end
  for map, raw in pairs(ns.CONFORT_QUEST_PINS) do
    for x, y, who, list in raw:gmatch("%?([%d.]+),([%d.]+),(o?%d+),([%d/]+)") do
      for q in list:gmatch("%d+") do local e = quest(q).ends; e[at(map, x, y)] = { map = map, bad = camp[who] == other or CITY[map] == other } end
    end
  end
  -- Le camp d'une quête, quand le jeu le dit
  local qside = {}; for _, raw in pairs(ns.CONFORT_QUEST_PINS) do for q, s in raw:gmatch("\n(%d+)|[^|\n]*|[^|\n]*|[^|\n]*|([AH]?)|") do qside[tonumber(q)] = s ~= "" and s or nil end end
  local wrong, theirs = {}, 0
  local function bad(q, why) wrong[#wrong + 1] = q .. " " .. why end
  for q, d in pairs(quests) do
    if qside[q] ~= other then
      total = total + 1; Q = q
      -- En cours : un objectif à la fois, les autres finis
      OBJ, DONE = {}, false
      local last = {}; for k in pairs(d.keys) do local s, r = k:sub(1, 1), tonumber(k:sub(2)); last[s] = math.max(last[s] or 0, r) end
      for s, r in pairs(last) do for i = 1, r do OBJ[#OBJ + 1] = { type = TYPE[s], text = s .. i, finished = true } end end
      local first = ns._QuestFirst[q]
      for _, o in ipairs(first and {} or OBJ) do
        local want = d.keys[o.text]
        if want then
          o.finished = false; count.take = count.take + 1
          local ok, t = pcall(A.target)
          if not ok then bad(q, "erreur " .. tostring(t)) elseif not t then bad(q, "pas de flèche " .. o.text)
          elseif not want[at(t.map, t.x * 100, t.y * 100)] then bad(q, "flèche ailleurs " .. o.text) end
          for key, map in pairs(want) do
            local there = false
            for _, a in ipairs(ns.QuestAreas(map)) do if want[at(map, a.x * 100, a.y * 100)] then there = true else there = nil break end end
            if not there then bad(q, "carte " .. map .. " " .. o.text) break end
          end
          o.finished = true
        end
      end
      -- Finie : chez quelqu'un de ton camp, et plus rien sur la carte
      DONE = true
      if next(d.ends) then
        count.back = count.back + 1
        local good, stp = false, ns.QuestStep and ns.QuestStep(q, true)
        for _, e in pairs(d.ends) do if not e.bad then good = true end end
        local ok, t = pcall(A.target); local e = ok and t and d.ends[at(t.map, t.x * 100, t.y * 100)]
        if not ok then bad(q, "à rendre, erreur " .. tostring(t)) elseif not t then bad(q, "à rendre : pas de flèche")
        elseif stp then if t.map ~= stp.map then bad(q, "étape avant de rendre") end -- (un passage à prendre pour y aller)
        elseif not e then bad(q, "à rendre ailleurs " .. t.map) elseif e.bad and good then bad(q, "à rendre chez l'autre camp") elseif e.bad then theirs = theirs + 1 end -- (quête de l'autre camp : sa race demandée n'est pas dans nos données)
      end
      for _, k in pairs(d.keys) do for _, map in pairs(k) do if #ns.QuestAreas(map) > 0 then bad(q, "finie, encore sur la carte") end break end break end
    end
  end
  table.sort(wrong)
  check(side .. " : peu de quêtes dont seul l'autre camp s'occupe", theirs < 320, theirs)
  check(side .. " : chaque quête menée de la prise au rendu", #wrong == 0, #wrong .. " : " .. table.concat(wrong, " ; ", 1, math.min(#wrong, 6)))
  -- La page Réputations, chaque faction ouverte l'une après l'autre
  Q, OBJ, DONE = 1, {}, false
  local n, lost = 0, nil
  for _, f in ipairs(ns:RepCatalog()) do
    ns._RepsView.open, ns._RepsView.kind = f.id, nil
    local ok, e = pcall(ns.ShowHub, ns, "reps"); RunTimers(); n = n + 1
    local row = false; for _, d in ipairs(ok and WFOHubFrame.list or {}) do if d.key == "rep:" .. f.id then row = true end end
    if not (ok and row) then lost = f.id .. " " .. tostring(e) end
  end
  check(side .. " : chaque réputation s'ouvre", n >= 10 and not lost, lost or n)
end
check("assez de quêtes jouées", total > 8500 and count.take > 5000 and count.back > 8400, total .. " " .. count.take .. " " .. count.back)
if fails > 0 then os.exit(1) end
