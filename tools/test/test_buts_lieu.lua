-- 01/01/2027, quatre remarques du joueur : « indiquer la zone, donjon, raid avant le titre », « pas de guide ? le suivi
-- n'indique rien » (chevalière des Guetteurs), « rien ne me dit que je dois collecter des cristaux et le nombre », « j'ai dû
-- le placer moi-même dans la partie quête du sac ». Et la flèche : « le temps estimé est le temps à pied ? »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G, S = ns.Goals, ns._GoalsScreen
ns:SetConfort("goals", true)
local function clear() for i = #G.list(), 1, -1 do table.remove(G.list(), i) end; G.changed() end
clear()
MockFrame.GetStringHeight = function() return 12 end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m, mapID = m } end
local BAG, DONE, FACTION, MAP, X, Y, ST = {}, {}, "Horde", 1449, 0.45, 0.45, 4
ns.OwnedCount = function(_, id) return BAG[id] or 0 end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return { x = X, y = Y } end
UnitFactionGroup = function() return FACTION end
UnitLevel = function() return 60 end
local SIZE = { 36000, 3000, 3000, 3000, 6000, 12000, 21000, 999 }
ns._FactionProgress = function(f) return ST, "Faction " .. f, 120, SIZE[ST] end
ns.FactionStanding = function() return ST end
for i, n in ipairs({ "Haï", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }) do _G["FACTION_STANDING_LABEL" .. i] = n end
local function steps(g) G.forget(); return G.steps(g) end
local function find(o, text) for i, s in ipairs(o.steps) do if (s.text .. " " .. (s.where or "")):find(text, 1, true) then return s, i end end end

-- 1) La chevalière des Guetteurs, du début à l'achat
for _, side in ipairs({ "Horde", "Alliance" }) do
  FACTION, ST, BAG = side, 4, {}
  local g = { kind = "item", id = 275981 }
  local o = steps(g)
  check(side .. " : où tu en es jusqu'à Exalté, en points", o.steps[1].cur == 120 and o.steps[1].need == 42000 and o.steps[1].quiet)
  check(side .. " : l'étape en cours est à faire, pas un constat", o.now and o.now > 1 and o.steps[o.now].group == 16871, o.now)
  check(side .. " : la flèche a où aller, l'entrée du raid", o.at and (o.at.map == 2482 or o.at.map == 1452), o.at and o.at.map)
  check(side .. " : monstres puis boss", find(o, "monstres en donnent jusqu'à Amical"))
  check(side .. " : la statuette et ses points", find(o, "+1 500") ~= nil)
  check(side .. " : chez qui l'acheter, sans y mener avant l'heure", find(o, "Nelanna Keeneye") and not find(o, "Nelanna Keeneye").at)
  check(side .. " : « Raid · … » avant le titre", G.place(g) == "Raid · Les profondeurs des Saisons", G.place(g))
  MAP = 1452; o = steps(g); check(side .. " : au Berceau-de-l'Hiver, sa porte à lui", o.at.map == 1452 and o.at.y > 45, o.at.y)
  MAP = 2482; o = steps(g); check(side .. " : au mont Hyjal, l'autre porte", o.at.map == 2482)
  ST = 5; o = steps(g); check(side .. " : Amical : seuls les boss", find(o, "seuls les boss") ~= nil and o.steps[1].cur == 3120, o.steps[1].cur)
  ST, BAG = 4, { [275985] = 1 }
  o = steps(g); check(side .. " : statuette dans le sac : la rendre d'abord", o.steps[o.now].text:find("^Rends : ") ~= nil and o.at and o.at.map == 1452, o.steps[o.now].text)
  ST, BAG = 8, {}
  o = steps(g); check(side .. " : Exalté : droit chez l'intendante", o.at and o.at.map == 1452 and o.at.x == 52.9 and G.place(g) == "Carte 1452", G.place(g))
  ST = 5; o = steps({ kind = "item", id = 275968 })
  check(side .. " : l'anneau d'initiation : huit barres et un diamant", find(o, "") and o.steps[2].need == 8 and o.steps[2].item == 12655 and o.steps[3].item == 12800)
end

-- 2) Toutes les pièces vendues contre de la réputation, à chaque rang, pour les deux camps : toujours quelque chose à faire
do
  local dead, bad, n, wrong, t0 = {}, {}, 0, {}, os.clock()
  for _, side in ipairs({ "Horde", "Alliance" }) do
    FACTION = side
    local ids = {}; for id in pairs(ns.REP_REQS) do ids[#ids + 1] = id end; table.sort(ids)
    for _, st in ipairs({ 4, 6, 8 }) do
      ST = st
      for k, id in ipairs(ids) do
        local rq = ns:RepRequirement(id)
        if rq and (k % 3 == st % 3 or st == 8) then
          n = n + 1
          local list = {}
          local ok, err = pcall(function() local done = G.repSteps(list, rq.id, rq.need); G.repBuy(list, id, rq.id, done) end)
          if not ok then bad[#bad + 1] = id .. ":" .. tostring(err)
          else
            if rq.cur < rq.need and #list < 3 then dead[rq.id .. side] = true end
            for _, s in ipairs(list) do
              if s.seller then local c = ns.REP_SELLERS[s.seller.npc][2]; if c ~= "" and c ~= side:sub(1, 1) then wrong[#wrong + 1] = id end end
              if s.at and not (s.at.x > 0 and s.at.x < 100 and s.at.y > 0 and s.at.y < 100) then wrong[#wrong + 1] = id end
            end
          end
        end
      end
    end
  end
  local l = {}; for k in pairs(dead) do l[#l + 1] = k end; table.sort(l)
  print("  factions sans façon connue de les monter : " .. table.concat(l, " "))
  check(n .. " cas lus sans erreur", #bad == 0, bad[1])
  check("jamais un intendant du camp d'en face, jamais un lieu hors de la carte", #wrong == 0, wrong[1])
  check("moins de 6 ms par objectif", (os.clock() - t0) / n < 0.006, (os.clock() - t0) / n)
end

-- 3) Les cristaux : l'échange et ses nombres ; chaque matière des huit arcanums dit d'où elle vient
ns.EnchantMakers = function() return {} end
ns.EnchantPick = function(_, x) return x.best end
ns.AHPrice = function() return nil end
for _, side in ipairs({ "Horde", "Alliance" }) do
  FACTION, DONE, MAP = side, {}, 1449
  for _, q in ipairs({ 4284, 4285, 4287, 4288, 4321, 4101, 4102 }) do DONE[q] = true end
  for _, it in ipairs({ 11645, 11642, 11622, 11643, 11644, 18329, 18330, 18331 }) do
    ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = { item = it, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" } } } end
    for _, full in ipairs({ false, true }) do
      BAG = full and { [11184] = 40, [11185] = 40, [11186] = 40, [11188] = 40 } or {}
      local o = steps({ kind = "ench", id = 1 })
      local mute = nil
      for _, s in ipairs(G.allSteps(o)) do if s.item and not s.done and not (s.at or s.where or s.tip and s.tip ~= "") then mute = s.item end end
      check(side .. " " .. it .. (full and " (cristaux en poche)" or "") .. " : chaque matière dit d'où elle vient", #o.steps >= 4 and mute == nil, mute)
      for _, c in ipairs({ { 11563, 11185, 11184 }, { 11564, 11186, 11185 }, { 11567, 11184, 11188 } }) do
        local s; for _, x in ipairs(o.steps) do if x.item == c[1] then s = x end end
        if s then
          check(side .. " " .. it .. " : « Échange 10 … et 10 … »", s.where:find("^Échange 10 × ") ~= nil and s.where:find("et 10 × ", 1, true) ~= nil and s.at.map == 1449, s.where)
          local seen = 0
          for _, x in ipairs(o.steps) do if x.item == c[2] or x.item == c[3] then seen = seen + (x.need == 10 and 1 or 0) end end
          if o.steps[o.now].item == c[1] or not full then check("  … les deux sortes de cristaux sont montrées, avec leur nombre", seen == 2 or o.steps[o.now].item ~= c[1] and o.steps[o.now].item ~= c[2] and o.steps[o.now].item ~= c[3], seen) end
        end
      end
    end
  end
end

-- 4) Le sac : ce que l'objectif réclame va dans « Quêtes »
do
  ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = { item = 11645, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" } } } end
  BAG = {}; clear()
  local CL = { [11951] = 0, [2589] = 7, [858] = 0, [11184] = 12 }
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CL[id] or 15 end
  local function cat(id) return (ns.BagCategory({ itemID = id, quality = 1, itemName = "o" .. id }, {})) end
  ns:SetConfort("bagView", true)
  check("sans objectif : la navetille est un consommable", cat(11951) == "cons", cat(11951))
  G.add("ench", 1)
  check("arcanum suivi : elle va avec les quêtes", cat(11951) == "quest", cat(11951))
  check("le diamant noir aussi", cat(11754) == "quest", cat(11754))
  check("une autre potion n'a pas bougé, ni le tissu", cat(858) == "cons" and cat(2589) == "craft", cat(858) .. cat(2589))
  ns:SetConfort("bagGoals", false); check("réglage coupé : comme avant", cat(11951) == "cons"); ns:SetConfort("bagGoals", true)
  local c0 = os.clock(); for _ = 1, 20000 do cat(11951) end
  check("le sac n'est pas ralenti", os.clock() - c0 < 0.6, os.clock() - c0)
  clear(); check("objectif retiré : elle redevient un consommable", cat(11951) == "cons")
end

-- 5) Le lieu avant le titre, à l'écran
do
  FACTION, ST, MAP, BAG = "Horde", 4, 1411, {}
  clear(); ns.EnchantAdvice = nil
  G.add("item", 275981); G.add("inst", 2057); RunTimers(); S.redraw()
  local b, c = S.blocks[1], S.blocks[2]
  check("écran : « Raid · … » au-dessus du titre", b.place and b.place:IsShown() and b.place:GetText() == "Raid · Les profondeurs des Saisons", b.place and b.place:GetText())
  check("l'objectif est le donjon lui-même : juste « Donjon »", c.place and c.place:GetText() == "Donjon", c.place and c.place:GetText())
  ns:SetConfort("goalsPlace", false); S.redraw()
  check("réglage coupé : plus rien au-dessus", not b.place:IsShown() and not c.place:IsShown())
  ns:SetConfort("goalsPlace", true)
  -- (une exploration : la zone, pas le nom du lieu à découvrir)
  local real = G.steps
  G.steps = function() return { title = "Exploration de Mulgore", now = 1, steps = { { text = "Découvre Camp Narache", place = "Camp Narache", at = { map = 1412, x = 44, y = 77 } } } } end
  check("exploration : sa zone", G.place({ kind = "her", id = 736 }) == "Carte 1412"); G.steps = real
  local odd = {}
  for _, k in ipairs({ { "item", 18832 }, { "item", 647 }, { "prof", 197 }, { "cls", "class" }, { "arme", 200 }, { "craft", 16741 }, { "inst", 1584 }, { "inst", 2717 }, { "att", "brd" }, { "att", "mc" }, { "coll", "mount" }, { "rank", 4 }, { "books", "all" }, { "cq", 8151 }, { "pet", 7434 }, { "her", 736 } }) do
    local g = { kind = k[1], id = k[2] }
    local ok, p = pcall(G.place, g)
    if not ok or p ~= nil and (type(p) ~= "string" or p == "" or p:find("nil", 1, true)) then odd[#odd + 1] = k[1] .. " " .. tostring(p) end
    print("  " .. k[1] .. " " .. tostring(k[2]) .. " : " .. tostring(p))
    if p == nil then local o = G.steps(g); local s = o.steps[o.now or 1]; print("      ", o.title, s and s.text, s and s.where, o.at and o.at.map) end
  end
  check("toutes les sortes d'objectifs : un lieu ou rien, jamais une erreur", #odd == 0, odd[1])
end

-- 5 bis) Un objectif terminé s'en va tout seul
do
  local real, late = C_Timer.After, {}
  C_Timer.After = function(s, f) if s >= 10 then late[#late + 1] = f else real(s, f) end end
  local function later() local l = late; late = {}; for _, f in ipairs(l) do f() end; RunTimers() end
  local done = false
  G.kinds.essai = function() return { title = "Essai", done = done, steps = { { text = "Va", done = done } } } end
  clear(); G.add("essai", 1); G.refresh()
  check("pas fini : il reste", #late == 0 and #G.list() == 1)
  done = true; G.refresh(); G.refresh()
  check("fini : encore coché quelques secondes, un seul minuteur", #G.list() == 1 and G.list()[1].done and #late == 1, #late)
  later(); check("puis retiré tout seul", #G.list() == 0)
  done = false; G.add("essai", 2); G.refresh(); done = true; G.refresh(); done = false
  later(); check("plus fini entre-temps (pièce vendue) : il reste", #G.list() == 1)
  done = true; G.refresh(); G.reading = G.list()[1]; later(); check("sa page est ouverte : il attend", #G.list() == 1)
  G.reading = nil; later(); check("… page fermée : retiré", #G.list() == 0)
  ns:SetConfort("goalsTidy", false); done = false; G.add("essai", 3); G.refresh(); done = true; G.refresh(); later()
  check("réglage coupé : il reste coché", #G.list() == 1 and G.list()[1].done); ns:SetConfort("goalsTidy", true)
  clear(); G.kinds.essai = nil; C_Timer.After = real
end

-- 6) La flèche : ta vraie vitesse, monture comprise
do
  local run = 7
  GetUnitSpeed = function() return 0, run, 7, 4.7 end
  UnitOnTaxi = function() return false end
  check("à pied : 7 m/s", ns._FlechePace() == 7)
  run = 11.2; check("monture à 60 % : tout de suite, même à l'arrêt", ns._FlechePace() == 11.2)
  run = 14; check("monture à 100 %", ns._FlechePace() == 14)
  IsSwimming = function() return true end; check("à la nage", ns._FlechePace() == 4.7); IsSwimming = nil
  UnitOnTaxi = function() return true end; check("en vol : sur la vitesse d'approche", ns._FlechePace() == nil)
  UnitOnTaxi = function() return false end; GetUnitSpeed = function() error("x") end; check("le jeu ne répond pas : rien d'inventé", ns._FlechePace() == nil)
end
print(fails == 0 and "TOUT EST BON" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
