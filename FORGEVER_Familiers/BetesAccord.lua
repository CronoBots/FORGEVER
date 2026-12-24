local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

-- Une seule vérité sur « quelle bête enseigne quel rang » (24/12/2026).
-- Trois tables le disaient chacune de leur côté : les fiches des bêtes (ns.PET_BEASTS, BetesData.lua), l'alerte « bête
-- qui enseigne une technique » (ns.PET_TEACHERS) et les listes de bêtes de chaque rang (ns.PET_ABILITIES[..].r[..].f).
-- Dix-huit bêtes ne déclenchaient jamais l'alerte, trente et une manquaient dans les listes, et quelques rangs se
-- contredisaient d'une page à l'autre. Les fiches, recoupées par tools/gen_betes.py, font foi : ici, au chargement,
-- les deux autres tables sont alignées dessus. Une bête que les fiches ne connaissent pas n'est pas touchée.
local function run()
  local beasts, abilities = ns.PET_BEASTS, ns.PET_ABILITIES
  if type(beasts) ~= "table" or type(abilities) ~= "table" or type(ns.PET_TEACH) ~= "table" then return end
  ns.PET_TEACHERS = ns.PET_TEACHERS or {}
  local byName = {}
  for _, a in ipairs(abilities) do byName[a[1]] = a end
  -- [bête] = { [technique] = rang }
  local teach = {}
  for id, d in pairs(beasts) do
    local t = {}
    for a, rk in tostring(d[10] or ""):gmatch("(%d+):(%d+)") do t[tonumber(a)] = tonumber(rk) end
    teach[id] = t
    ns.PET_TEACHERS[id] = d[10] ~= "" and d[10] or nil
  end
  local function entry(id, d)
    local lvl = d[3] > 0 and (d[4] > d[3] and (d[3] .. "-" .. d[4]) or tostring(d[3])) or ""
    local rank = tostring(d[5] or "")
    if rank:find("r", 1, true) then lvl = lvl .. " Rare" elseif rank:find("e", 1, true) then lvl = lvl .. " Elite" end
    local map, x, y, zone = 0, 0, 0, 0
    local first = tostring(d[11] or ""):match("^[^|]+") or ""
    local z = first:match("^z(%d+):")
    if z then zone = tonumber(z)
    else
      local m, px, py = first:match("^(%d+):~?([%d.]+),([%d.]+)")
      if m then map, x, y = tonumber(m), tonumber(px), tonumber(py) else map = tonumber(first:match("^(%d+):")) or 0 end
    end
    local fam = ns.PET_FAMILIES and ns.PET_FAMILIES[d[1]]
    return { id, (lvl:gsub("^ ", "")), map, x, y, zone, d[2], fam and fam[1] or "" }
  end
  local function low(e) return tonumber(tostring(e[2]):match("%d+")) or 999 end
  for a, key in ipairs(ns.PET_TEACH) do
    local ab = byName[key[1]]
    if ab and type(ab.r) == "table" then
      for rk, r in ipairs(ab.r) do
        r.f = type(r.f) == "table" and r.f or {}
        local have, kept = {}, {}
        for _, e in ipairs(r.f) do
          local t = teach[e[1]]
          if not t or t[a] == rk then kept[#kept + 1] = e; have[e[1]] = true end
        end
        local added = false
        for id, t in pairs(teach) do
          if t[a] == rk and not have[id] then kept[#kept + 1] = entry(id, beasts[id]); added = true end
        end
        if added then table.sort(kept, function(x, y) local lx, ly = low(x), low(y); if lx ~= ly then return lx < ly end return x[1] < y[1] end) end
        r.f = kept
      end
    end
  end
end
ns._PetTeachAccord = run -- (tests)
run()
