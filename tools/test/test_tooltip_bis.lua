-- Infobulle : pour quelles classes et spés l'objet est BiS d'avant raid (demandé le 10/12/2026, présentation en deux
-- colonnes : la spé dans la couleur de sa classe, le rang dans la couleur de qualité). Classement des 5 sources de
-- FORGEVER (BisConsensus.lua), cohérent avec le rang affiché pour ta spé.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local fac = ns:PlayerInfo().faction
local PAIR = { finger = true, trinket = true }
local function reachable(id) local d = ns.DBItem(id); return d and d.src ~= "" and (d.fac == 0 or d.fac == fac) and ns:IsOpen(d) end

-- Chaque ligne suit le classement des sources : rangs de 1 à 5, au plus une ligne par spé, ta classe d'abord
local items, rowsN, longest, bad = 0, 0, 0, {}
local seen = {}
for key, groups in pairs(ns.BIS_CONSENSUS) do
  for g, list in pairs(groups) do
    for _, v in ipairs(list) do
      local id = v[1]
      if not seen[id] then
        seen[id] = true
        local rows = ns:BisSpecs(id)
        if rows then
          items, rowsN = items + 1, rowsN + #rows
          if #rows > longest then longest = #rows end
          local other, dup = false, {}
          for _, x in ipairs(rows) do
            if x.rank < 1 or x.rank > 5 or not ns.PROFILES then bad[#bad + 1] = id end
            if x.class ~= "HUNTER" then other = true elseif other then bad[#bad + 1] = id end
            local k = x.class .. (x.spec or "*")
            if dup[k] then bad[#bad + 1] = id end
            dup[k] = true
          end
        elseif reachable(id) and v[5] <= 1 then bad[#bad + 1] = id end
      end
    end
  end
end
print(string.format("  %d objets, %d lignes, au plus %d lignes", items, rowsN, longest))
check("classement : rangs de 1 à 5, sans doublon, ta classe en premier" .. (#bad > 0 and (" — " .. table.concat(bad, " ", 1, math.min(5, #bad))) or ""), items > 400 and #bad == 0)

-- Le premier objet accessible d'un emplacement est BiS pour la spé ; les deux premiers pour les anneaux et les bijoux
local wrong = {}
for key, groups in pairs(ns.BIS_CONSENSUS) do
  local class = ns.PROFILES[key].class
  for g, list in pairs(groups) do
    local ok = {}
    for _, v in ipairs(list) do if reachable(v[1]) then ok[#ok + 1] = v[1] end end
    for i = 1, math.min(#ok, PAIR[g] and 2 or 1) do
      local hit = false
      for _, x in ipairs(ns:BisSpecs(ok[i]) or {}) do if x.class == class and x.rank == 1 then hit = true end end
      if not hit then wrong[#wrong + 1] = key .. ":" .. g .. ":" .. ok[i] end
    end
  end
end
check("têtes des 28 spés : BiS" .. (#wrong > 0 and (" — " .. table.concat(wrong, " ", 1, math.min(5, #wrong))) or ""), #wrong == 0)

-- Même avis que le rang affiché pour ta spé, dans la même infobulle : une pièce en tête y est BiS
local mism = {}
for _, key in ipairs({ "HUNTER_BM", "HUNTER_MM", "HUNTER_SV_WEAVE" }) do
  for g, list in pairs(ns.BIS_CONSENSUS[key]) do
    for _, v in ipairs(list) do
      if ns:IsRankBis(v[1], key) then
        local hit = false
        for _, x in ipairs(ns:BisSpecs(v[1]) or {}) do if x.class == "HUNTER" and x.rank == 1 then hit = true end end
        if not hit then mism[#mism + 1] = key .. ":" .. v[1] end
      end
    end
  end
end
check("en tête pour ta spé = BiS dans la liste" .. (#mism > 0 and (" — " .. table.concat(mism, " ")) or ""), #mism == 0)

-- Classe entière au même rang : une seule ligne ; noms de spés courts, précision seulement quand il le faut
local fold, names = false, {}
for id in pairs(seen) do
  for _, x in ipairs(ns:BisSpecs(id) or {}) do
    if not x.spec then fold = true else names[x.class .. " " .. x.spec] = true end
  end
end
check("toutes les spés d'une classe au même rang : une ligne", fold)
check("noms courts : Précision, Survie, Farouche (chat) et (ours)", names["HUNTER Précision"] and names["HUNTER Survie"]
  and names["DRUID Farouche (chat)"] and names["DRUID Farouche (ours)"] and names["WARRIOR Protection"])
local long = {}
for n in pairs(names) do if n:find("%(") and not n:find("Farouche") then long[#long + 1] = n end end
check("pas de précision inutile" .. (#long > 0 and (" — " .. table.concat(long, ", ")) or ""), #long == 0)

-- Infobulle : titre, deux colonnes, couleurs de classe et de rang ; un objet que tu ne peux pas porter aussi
RAID_CLASS_COLORS = { HUNTER = { r = 0.67, g = 0.83, b = 0.45 }, ROGUE = { r = 1, g = 0.96, b = 0.41 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
local function tip(id, name)
  local out = {}
  local tt = { AddLine = function(_, t) out[#out + 1] = { t } end, AddDoubleLine = function(_, a, b) out[#out + 1] = { a, b } end,
    GetItem = function() return "x", "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[x]|h|r" end, GetName = function() return name or "WFOTestTip" end }
  if name then _G[name] = tt end
  ns._OnTooltipItem(tt)
  local at
  for i, l in ipairs(out) do if clean(l[1]) == "BiS · Pré-raid" then at = i end end
  return out, at
end
local bmHead
for _, v in ipairs(ns.BIS_CONSENSUS.HUNTER_BM.wrist) do if ns:IsRankBis(v[1], "HUNTER_BM") then bmHead = v[1] end end
local out, at = tip(bmHead)
check("infobulle : bloc « BiS · Pré-raid »", at ~= nil and out[at - 1][1] == " " and clean(out[at][2]) == "5 sources")
for i = at or 1, #out do print("  " .. clean(out[i][1]) .. "  |  " .. clean(out[i][2])) end
local first = at and out[at + 1]
check("classe puis spés, dans la couleur de la classe", first and first[1]:find("^|cffabd473") ~= nil and clean(first[1]):find("^Chasseur · ") ~= nil)
local cols = { ["BiS"] = "ff8000", ["2e BiS"] = "a335ee", ["3e BiS"] = "0070dd", ["4e BiS"] = "1eff00", ["5e BiS"] = "ffffff" }
local okCol, used, groupBad, alone = true, {}, 0, nil
for id in pairs(seen) do
  -- Au plus une ligne par classe et par rang ; une ligne seule rejoint le titre
  local bl, dup = ns._BisLines(id) or {}, {}
  if #bl == 2 then groupBad = groupBad + 1 end
  if #bl == 1 then alone = alone or bl[1] end
  for i, l in ipairs(bl) do
    if i > 1 then
      local k = clean(l[1]):match("^(.-) · ") .. clean(l[2])
      if dup[k] then groupBad = groupBad + 1 end
      dup[k] = true
      local r = clean(l[2]); used[r] = true
      if not cols[r] or l[2] ~= "|cff" .. cols[r] .. r .. "|r" then okCol = false end
    end
  end
end
check("rangs en couleurs : orange, violet, bleu, vert, blanc", okCol and used["BiS"] and used["5e BiS"])
check("une classe au même rang : une ligne, ses spés à la suite", groupBad == 0)
check("une seule ligne : à côté du titre", alone and clean(alone[1]) == "BiS · Pré-raid" and clean(alone[2]):find(" · ", 1, true) ~= nil)
-- Objet déjà lié : plus rien à partager, seule ta classe
local other, boundBad = 0, 0
for id in pairs(seen) do
  local all, mine = ns._BisLines(id), ns._BisLines(id, true)
  local hunter = false
  for _, x in ipairs(ns:BisSpecs(id) or {}) do if x.class == "HUNTER" then hunter = true else other = other + 1 end end
  if (mine ~= nil) ~= hunter then boundBad = boundBad + 1 end
  for _, l in ipairs(mine or {}) do if (l[1] .. l[2]):find("Voleur", 1, true) or (l[1] .. l[2]):find("Guerrier", 1, true) then boundBad = boundBad + 1 end end
end
check("objet lié : seulement ta classe", other > 0 and boundBad == 0)
local plate
for _, v in ipairs(ns.BIS_CONSENSUS.WARRIOR_PROT.chest) do if reachable(v[1]) and not plate then plate = v[1] end end
local _, atP = tip(plate)
check("plaques survolées par un chasseur : la liste aussi (partage du butin)", atP ~= nil)
check("objet hors classement : rien", select(2, tip(2589)) == nil)
check("infobulle de comparaison : pas de liste", select(2, tip(bmHead, "ShoppingTooltip1")) == nil)
ns.opts.tooltipBis = false
check("réglage coupé : pas de liste", select(2, tip(bmHead)) == nil)
ns.opts.tooltipBis = true

-- Spé que les guides ne traitent pas (Survie en mêlée) : BiS d'après la simulation, quand c'est la tienne
ns.db.profile, ns.db.profileKey = nil, nil
local get = ns.GetProfileKey
ns.GetProfileKey = function() return "HUNTER_SV_MELEE" end
local simId = next(ns.BIS_SETS.HUNTER_SV_MELEE)
local simHit = false
for _, x in ipairs(ns:BisSpecs(simId) or {}) do if x.spec == "Survie (mêlée)" and x.rank == 1 then simHit = true end end
check("ta variante simulée : « Survie (mêlée) »", simHit)
ns.GetProfileKey = get

-- Liste JcJ (26/12/2026, « ajouter le pvp ») : mêmes lignes, sous le titre « BiS · JcJ »
do
  local id
  for _, v in ipairs(ns.BIS_PVP.HUNTER_MM.shoulder) do id = id or (ns._BisLines(v[1], false, "pvp") and v[1]) end
  local l = id and ns._BisLines(id, false, "pvp")
  check("objet de la liste JcJ : lignes « BiS · JcJ »", l ~= nil and l[1][1]:find("BiS · JcJ", 1, true) ~= nil, id)
  check("… sans le nombre de sources des guides", l ~= nil and not tostring(l[1][2]):find("sources", 1, true))
  local row = ns.ConfortRow("bisTipList")
  local has = {}
  for _, o in ipairs(row.options) do has[o[1]] = true end
  check("réglage « Quelle liste » : JcJ et les trois au choix, avant raid au départ", has.pvp and has.all and has.both and row.def == "pre")
  local lines = {}
  local tip = { AddLine = function(_, t) lines[#lines + 1] = tostring(t) end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = tostring(a) .. " " .. tostring(b) end,
    GetItem = function() return "x", "item:" .. id end, NumLines = function() return 0 end, GetName = function() return "T" end, Show = function() end }
  ns:SetConfort("bisTipList", "all")
  local okT = pcall(ns._OnTooltipItem, tip)
  local seen = false
  for _, t in ipairs(lines) do if t:find("BiS · JcJ", 1, true) or t:find("BiS · PvP", 1, true) then seen = true end end
  check("choix « Les trois » : la ligne JcJ dans l'infobulle", okT and seen, table.concat(lines, " / "))
  ns:SetConfort("bisTipList", "pre")
end

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK BiS par spé dans l'infobulle") end
