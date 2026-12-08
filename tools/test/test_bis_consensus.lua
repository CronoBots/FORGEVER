-- Classement d'avant raid (3.9.3), une ligne par spé :
-- * spés que WoWSims ne simule pas ou simule mal (BisConsensus.lua) : chaque objet que la majorité des 5 sources de
--   confiance mettent en premier est classé 1er de son emplacement ;
-- * autres spés : la simulation WoWSims reste d'accord avec la majorité des sources sur au moins 3 objets sur 4.
-- Le détail d'un objet dit pourquoi il est en tête (« 1er choix de 4 sources sur 5 », « simulation WoWSims »).
dofile("tools/test/wowmock.lua")
-- Date figée avant l'ouverture des raids : les listes des sources sont celles d'avant raid
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
local MAJ = dofile("tools/test/bis_majority.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function load(cls, fac)
  PLAYER = { class = cls, level = 60, faction = fac, name = "Test" }
  local n = LoadAddon("WowForeverOptimizer")
  FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return n
end

-- 1) Chaque spé face à la majorité des sources (objets que le personnage peut porter et obtenir, dans les deux camps)
local byClass, classes = {}, {}
for _, row in ipairs(MAJ) do
  local c = row[1]:match("^(%u+)_")
  if not byClass[c] then byClass[c] = {}; classes[#classes + 1] = c end
  table.insert(byClass[c], row)
end
table.sort(classes)
local res, order, consensus = {}, {}, nil
for _, cls in ipairs(classes) do
  for _, fac in ipairs({ "Horde", "Alliance" }) do
    local ns = load(cls, fac)
    consensus = ns.BIS_CONSENSUS
    local idx = ns:RankIndex()
    for _, row in ipairs(byClass[cls]) do
      local prof, g, id = row[1], row[2], row[3]
      local d = ns.DBItem(id)
      local listed = false
      for _, x in ipairs(d and idx.byLoc[d.loc] or {}) do if x.id == id then listed = true; break end end
      if listed then
        local ok, r = pcall(ns.SlotRank, ns, "wfo:" .. id, prof)
        local k = prof .. "#" .. g .. "#" .. id
        if res[k] == nil then order[#order + 1] = row; res[k] = true end
        res[k] = res[k] and ok and r == 1
      end
    end
  end
end
local per, profs = {}, {}
for _, row in ipairs(order) do
  local prof = row[1]
  if not per[prof] then per[prof] = { n = 0, ok = 0, miss = {} }; profs[#profs + 1] = prof end
  local p = per[prof]
  p.n = p.n + 1
  if res[row[1] .. "#" .. row[2] .. "#" .. row[3]] then p.ok = p.ok + 1
  else p.miss[#p.miss + 1] = row[2] .. ":" .. row[3] .. " (" .. row[4] .. "/" .. row[5] .. ")" end
end
table.sort(profs)
for _, prof in ipairs(profs) do
  local p, isCons = per[prof], consensus[prof] ~= nil
  local label = string.format("%-17s %2d / %2d objets de la majorité classés 1ers (%s)%s", prof, p.ok, p.n,
    isCons and "classement des sources" or "simulation WoWSims", #p.miss > 0 and ("  écarts : " .. table.concat(p.miss, " ")) or "")
  if isCons then check(label, p.n >= 8 and p.ok == p.n)
  else check(label, p.n >= 8 and p.ok * 4 >= p.n * 3) end
end
check("28 spés contrôlées", #profs == 28)
for _, k in ipairs({ "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO", "PRIEST_HOLY", "PRIEST_DISC", "PALADIN_HOLY" }) do
  check("classée par les sources : " .. k, consensus[k] ~= nil)
end

-- 2) Données : objets connus, profils connus
local ns = load("PRIEST", "Horde")
local unknown, badProf = {}, {}
for prof, t in pairs(ns.BIS_CONSENSUS) do
  if not (ns.PROFILES and ns.PROFILES[prof]) then badProf[#badProf + 1] = prof end
  for id, v in pairs(t) do
    if not ns.ITEMS_DB[id] or type(v) ~= "table" or not (v[1] >= 1 and v[1] <= v[2] and v[2] <= 5) then unknown[#unknown + 1] = id end
  end
end
check("données : profils de l'addon" .. (#badProf > 0 and (" (inconnus : " .. table.concat(badProf, ", ") .. ")") or ""), #badProf == 0)
check("données : objets de la base, votes cohérents" .. (#unknown > 0 and (" (" .. table.concat(unknown, ", ") .. ")") or ""), #unknown == 0)
check("données : date du relevé", type(ns.BIS_CONSENSUS_DATE) == "string" and ns.BIS_CONSENSUS_DATE:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil)

-- 3) Pourquoi en tête
local first, weak
for id, v in pairs(ns.BIS_CONSENSUS.PRIEST_HOLY) do
  if v[2] >= 3 and v[1] * 2 > v[2] then first = first or id elseif v[1] == 1 then weak = weak or id end
end
local v = ns.BIS_CONSENSUS.PRIEST_HOLY[first]
check("raison : « 1er choix de N sources sur M »", ns:BisReason(first, "PRIEST_HOLY") == string.format("1er choix de %d sources sur %d", v[1], v[2]))
check("raison : rien pour un objet choisi par une seule source", weak and ns:BisReason(weak, "PRIEST_HOLY") == nil)
check("en tête : premier choix de la majorité", ns:IsRankBis(first, "PRIEST_HOLY") and not ns:IsRankBis(weak, "PRIEST_HOLY"))
local simHoly
for id in pairs(ns.BIS_SETS.PRIEST_HOLY or {}) do if not ns:IsRankBis(id, "PRIEST_HOLY") then simHoly = id; break end end
check("prêtre Sacré : le set WoWSims n'impose plus son classement", simHoly ~= nil and not ns:IsSimBis(simHoly, "PRIEST_HOLY")
  and ns:BisReason(simHoly, "PRIEST_HOLY") == nil)
local simArcane = next(ns.BIS_SETS.MAGE_ARCANE)
check("mage Arcanes : « simulation WoWSims »", ns:BisReason(simArcane, "MAGE_ARCANE") == "simulation WoWSims"
  and ns:IsSimBis(simArcane, "MAGE_ARCANE") and ns:IsRankBis(simArcane, "MAGE_ARCANE"))
-- Infobulle d'un prêtre Sacré : la raison suit le rang
ns._detected, ns._detectedByPoints = "PRIEST_HOLY", true
ns:InvalidateCaches("profil")
local t = { out = {} }
function t:AddLine(l) self.out[#self.out + 1] = l end
function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
t.GetItem = function() return "x", "|cffa335ee|Hitem:" .. first .. "::::::::60:::::|h[x]|h|r" end
pcall(ns._OnTooltipItem, t)
local txt = table.concat(t.out, "\n")
check("infobulle : « Rang · … · 1er choix de " .. v[1] .. " sources sur " .. v[2] .. " »",
  txt:find("1er choix de " .. v[1] .. " sources sur " .. v[2], 1, true) ~= nil)

-- 4) Anglais
dofile("WowForeverOptimizer_English/Locale.lua")
local en = load("PRIEST", "Horde")
check("anglais : « first choice of 4 sources out of 5 »", en.Tr("1er choix de 4 sources sur 5") == "first choice of 4 sources out of 5")
check("anglais : « Ranked first for your spec: WoWSims simulation »",
  en.Tr("En tête pour ta spé : simulation WoWSims") == "Ranked first for your spec: WoWSims simulation")
WFO_LOCALE = nil

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("CLASSEMENT DES SOURCES OK") end
