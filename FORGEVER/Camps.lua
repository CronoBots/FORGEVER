local _, ns = ...

-- FORGEVER — Ton camp et ta race (01/01/2027, demande du joueur : « réfléchis bien aux différentes races, factions
-- surtout… il faut que l'addon soit adapté à 100 % »). Une seule réponse, lue par tout ce qui envoie quelque part :
--   · un PNJ amical envers l'autre camp seulement ne te vend rien, ne te donne pas de quête (ns.NpcTalks) ;
--   · un PNJ amical envers le tien ne se tue pas (ns.NpcKillable) ;
--   · une pièce dont la fiche ne garde que la quête ou le marchand d'un camp prend celle du tien (ns.CampSource) ;
--   · la race de Forever, dans les masques de races des quêtes (ns.RaceBit).
-- Données : CampsData.lua (tools/gen_camps.py). Camp pas encore connu du jeu (personnage neutre) : rien n'est écarté.

function ns.MySide()
  local ok, f = pcall(UnitFactionGroup or function() end, "player")
  if not ok or not ns.isStr(f) then return nil end
  return f == "Horde" and "H" or f == "Alliance" and "A" or nil
end

local camp -- [PNJ] = « A » ou « H », lu à la première demande
function ns.NpcCamp(id)
  if not camp then
    camp = {}
    for side, list in pairs(ns.NPC_CAMP_LIST or {}) do for n in list:gmatch("%d+") do camp[tonumber(n)] = side end end
  end
  return camp[tonumber(id) or 0]
end
function ns.NpcTalks(id)
  local c, me = ns.NpcCamp(id), ns.MySide()
  return not (c and me and c ~= me)
end
function ns.NpcKillable(id)
  local c = ns.NpcCamp(id)
  return not (c and c == ns.MySide())
end

-- Capitales, par carte : aller chez l'autre camp n'est jamais un conseil
local CITY = { [1453] = "A", [1455] = "A", [1457] = "A", [1454] = "H", [1456] = "H", [1458] = "H" }
function ns.EnemyCity(map)
  local c, me = CITY[tonumber(map) or 0], ns.MySide()
  return c ~= nil and me ~= nil and c ~= me
end
-- Le meilleur d'une liste de lieux { map, x, y, who } : celui dont le PNJ te parle, hors d'une capitale ennemie, puis le
-- plus proche. nil si aucun ne te parle.
function ns.BestPlace(list)
  local ok = {}
  for _, p in ipairs(list or {}) do
    local npc = tostring(p.who or ""):match("^%d+$")
    if (not npc or ns.NpcTalks(npc)) and not ns.EnemyCity(p.map) then ok[#ok + 1] = p end
  end
  if #ok < 2 then return ok[1] end
  return ns.NearestPlace and ns.NearestPlace(ok) or ok[1]
end

-- La source d'une pièce pour ton camp ; 2e valeur : le camp qui seul peut l'avoir (1 Alliance, 2 Horde), nil sinon ;
-- 3e : true tant que ton camp n'est pas connu (la fiche ne doit pas être gardée)
function ns.CampSource(id, src)
  local one = ns.SRC_ONE_CAMP and ns.SRC_ONE_CAMP[id]
  local S = ns.SRC_CAMP
  if not (S and (S.A[id] or S.H[id])) then return src, one end
  local me = ns.MySide()
  if not me then return src, nil, true end
  return S[me][id] or src
end

-- Races de Forever dans les masques de races des quêtes : les deux Skyborne (95 Alliance, 96 Horde — ChrRaces de
-- wago.tools) y ont les places 33 et 34 (QuestieDB : 12884901888 = 2^32 + 2^33)
local BIT = { [95] = 33, [96] = 34 }
function ns.RaceBit(race)
  race = tonumber(race)
  return race and (BIT[race] or race) or nil
end
