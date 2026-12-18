-- Boss dans le sens du donjon (demandé le 14/12/2026) : l'ordre de passage relevé range les boss rares, invoqués ou sans
-- combat numéroté à leur place, et chaque instance relevée a tous ses boss, une seule fois.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données : chaque PNJ relevé est un boss de son instance, une fois ; chaque boss de l'instance est relevé
local idx = ns:InstanceIndex()
local bad = {}
for zid, list in pairs(ns.BOSS_PATH) do
  local z, seen = idx[zid], {}
  if not z then bad[#bad + 1] = zid .. " inconnue" else
    for _, npc in ipairs(list) do
      if seen[npc] then bad[#bad + 1] = zid .. ":" .. npc .. " deux fois" end
      -- (boss sans butin à lui, montré quand même : il doit être un occupant connu de l'aile, avec un nom)
      local wingNpc = ns.WingOfCreature(ns.WingParent(zid), npc) == zid and ns.NpcName(npc)
      if not z.bosses[npc] and not wingNpc then bad[#bad + 1] = zid .. ":" .. npc .. " pas un boss de l'instance" end
      seen[npc] = true
    end
    for npc in pairs(z.bosses) do if npc ~= 0 and not seen[npc] then -- (0 : les monstres de l'instance)
       bad[#bad + 1] = zid .. ":" .. npc .. " oublié" end end
  end
end
check("ordre relevé complet : tous les boss, une fois, de la bonne instance", #bad == 0, table.concat(bad, ", "))

-- Ordre affiché (InstanceContent) : celui du chemin
local function order(zid)
  local out = {}
  for _, g in ipairs(ns:_InstanceContent(zid)) do if g.kind == "boss" and ns.NpcName(g.npc) then out[#out + 1] = g.npc end end
  return out
end
local function pos(list, npc) for i, n in ipairs(list) do if n == npc then return i end end end
local ubrs = order(9015832)
-- Pyrogarde, Solakar (rare : Jed), Goraluk, Rend et Gyth, la Bête, Drakkisath ; Valthalak invoqué avant lui
local seq = { 9816, 10264, 10509, 10899, 10339, 10429, 10430, 16042, 10363 }
local good = true
for i = 2, #seq do good = good and pos(ubrs, seq[i - 1]) and pos(ubrs, seq[i]) and pos(ubrs, seq[i - 1]) < pos(ubrs, seq[i]) end
check("Pic Rochenoire supérieur : Solakar, Jed et Goraluk à leur place, plus à la fin", good, table.concat(ubrs, ","))
local dm = order(1581)
check("Mortemines : Smite, Cookie, Vertepeau puis VanCleef", pos(dm, 646) < pos(dm, 645) and pos(dm, 645) < pos(dm, 647) and pos(dm, 647) < pos(dm, 639))
check("rang dans le sens du donjon", ns.BossPathRank(9015832, 10264) == 2 and ns.BossPathRank(9015832, 10363) == 9)
-- Instance sans relevé : l'ordre du jeu, inchangé
local t = ns.BossTurn(10184)
check("sans relevé : l'ordre du jeu", ns.BossPathRank(-1, 10184) == t and t ~= nil)
check("PNJ hors relevé d'une instance relevée : après le chemin", (ns.BossPathRank(9015832, 10184) or 0) > 1000)
check("Repaire des Noiregueules : le Béhémoth avant Varrox", ns.BossPathRank(16554, 247207) < ns.BossPathRank(16554, 247234))

-- Boss « sautés » : groupes de boss dans l'ordre qu'on veut et boss qu'on tue à tout moment (15/12/2026), tous des boss de
-- leur instance
local badF = {}
for zid, sets in pairs(ns.BOSS_FREE) do
  local z = idx[zid]
  for _, set in ipairs(sets) do
    for _, n in ipairs(set) do if not (z and z.bosses[n]) then badF[#badF + 1] = zid .. ":" .. n end end
  end
end
check("groupes dans l'ordre qu'on veut : des boss de leur instance", #badF == 0, table.concat(badF, ", "))
local anyBoss = {}
for _, z in pairs(idx) do for n in pairs(z.bosses) do anyBoss[n] = true end end
local badA = {}
for n in pairs(ns.BOSS_ANYTIME) do if not anyBoss[n] then badA[#badA + 1] = n end end
check("boss à tout moment : tous connus", #badA == 0, table.concat(badA, ", "))
check("Naxxramas : Anub'Rekhan et Noth, deux quartiers, dans l'ordre qu'on veut", ns.BossFreeOrder(3456, 15956, 15954))
check("… mais Sapphiron après tous", not ns.BossFreeOrder(3456, 15956, 15989))
check("Zul'Farrak : Nekrum avant le chef Ukorz (l'escalier d'abord)", not ns.BossFreeOrder(1176, 7796, 7267) and ns.BossFreeOrder(1176, 7271, 7267))
check("forgelame et Valthalak : tués à tout moment, ne comptent pas", ns.BossSkipRank(9020172, 11121) == nil and ns.BossSkipRank(9015832, 16042) == nil)
check("le roi Op, rare", ns.IsRareBoss(261993))
print(fails == 0 and "ORDRE DES BOSS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
