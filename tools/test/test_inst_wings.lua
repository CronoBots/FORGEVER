-- Ailes : Stratholme vivante / mort-vivante, Pic Rochenoire inférieur / supérieur, Hache-Tripes, Monastère écarlate
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local byName, parents = {}, {}
for _, x in ipairs(ns:InstanceList()) do byName[x.name] = x; parents[x.zid] = true end
check("Stratholme : deux ailes, plus de fiche unique", byName["Stratholme – Vivante"] and byName["Stratholme – Mort-vivante (UD)"] and not parents[2017])
check("Pic Rochenoire : inférieur et supérieur", byName["Pic Rochenoire inférieur (LBRS)"] and byName["Pic Rochenoire supérieur (UBRS)"] and not parents[1583])
check("Hache-Tripes : Est, Ouest, Nord", byName["Hache-Tripes – Est"] and byName["Hache-Tripes – Ouest"] and byName["Hache-Tripes – Nord"])
check("Monastère : 4 ailes", byName["Monastère écarlate – Cimetière"] and byName["Monastère écarlate – Bibliothèque"] and byName["Monastère écarlate – Armurerie"] and byName["Monastère écarlate – Cathédrale"])
check("UBRS (10 joueurs) reste avec les donjons", byName["Pic Rochenoire supérieur (UBRS)"] and not byName["Pic Rochenoire supérieur (UBRS)"].raid)
local function bosses(name)
  local t = {}
  for _, g in ipairs(ns:InstanceContent(byName[name].zid)) do if g.kind == "boss" then t[g.npc] = true end end
  return t
end
local ud, live = bosses("Stratholme – Mort-vivante (UD)"), bosses("Stratholme – Vivante")
check("Baron Rivendare côté mort-vivant seulement", ud[10440] and not live[10440])
check("Balnazzar (Grand croisé Dathrohan) côté vivant seulement", live[10812] and not ud[10812])
check("monstres de l'instance dans les deux ailes", ud[0] and live[0])
local lb, ub = bosses("Pic Rochenoire inférieur (LBRS)"), bosses("Pic Rochenoire supérieur (UBRS)")
check("Drakkisath en UBRS, Wyrmthalak en LBRS", ub[10363] and not lb[10363] and lb[9568] and not ub[9568])
-- Quêtes par aile
local function qset(name) local t = {}; for _, q in ipairs(ns:InstanceQuests(byName[name].zid)) do t[q.qid] = true end; return t end
local qud, qlive = qset("Stratholme – Mort-vivante (UD)"), qset("Stratholme – Vivante")
check("quête Ramstein (Horde) côté mort-vivant", qud[6163] and not qlive[6163])
check("quête de l'archiviste côté vivant", qlive[5251] and not qud[5251])
local qub, qlb = qset("Pic Rochenoire supérieur (UBRS)"), qset("Pic Rochenoire inférieur (LBRS)")
check("Pour la Horde ! (Rend) en UBRS", qub[4974] and not qlb[4974])
check("Ordre du chef de guerre en LBRS", qlb[4903] and not qub[4903])
-- Source d'un objet : nom de l'aile
local src
for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); if d and d.src:match("^d:2017:10440") then src = ns:SourceText(d); break end end
print("source :", src)
check("source d'un objet du baron : aile mort-vivante", src and src:find("Mort%-vivante") ~= nil)
-- Aucune quête de la base ne disparaît (chaque quête est dans au moins une aile)
local total, seen = 0, {}
for _, parent in ipairs({ 2017, 1583, 2557, 796 }) do
  for _, raw in ipairs(ns.INST_QUESTS[parent] or {}) do total = total + 1; seen[parent .. ":" .. raw:match("^(%d+)")] = false end
  for _, w in ipairs(ns.INSTANCE_WINGS[parent]) do
    for _, raw in ipairs(ns._InstQuestRows(w.zid)) do seen[parent .. ":" .. raw:match("^(%d+)")] = true end
  end
end
local lost = 0
for k, v in pairs(seen) do if not v then lost = lost + 1; print("  perdue", k) end end
check("toutes les quêtes restent visibles (" .. total .. ")", lost == 0)
ns:ShowHub("instances")
if fails > 0 then os.exit(1) end
