-- Génère FORGEVER/DonjonCartesData.lua : plans des donjons (images de la mini-carte du jeu, posées à leur place) et place
-- des boss, d'après l'addon OneForAll - Forever (GPL-3.0-or-later), lui-même d'après Forever Simple World Map 0.30.2 de
-- Tarolg (MIT) ; Sommet d'Hyjal et Profondeurs des Saisons : carrés de la mini-carte du jeu, boss d'après Forever Dungeon
-- Routes de Checkov23 (GPL-3.0).
-- Laissés de côté : les cartes que OneForAll tient des versions suivantes de Tarolg (« tous droits réservés », accord donné à
-- OneForAll seul) : Profondeurs de Brassenoire, Cité engloutie, Bastion de Noiregueule, prison d'Alcaz, Terrasse du
-- Façonneur, forteresse de Krol'dok ; et la hauteur des salles (même origine).
-- Boss que ces plans ne placent pas : leur place réelle sur le serveur, d'après cMaNGOS classic-db (GPL-3.0), lue par
-- tools/gen_boss_places.py (tools/donjon/boss_places.tsv). Ce générateur écrit la liste des boss voulus
-- (tools/donjon/boss_ids.txt) : le lancer, puis gen_boss_places.py, puis le relancer.
-- Donjons sans plan dans ces sources (Profondeurs de Brassenoire et les cinq donjons propres à Forever) : plans tirés des
-- fichiers du jeu lui-même par tools/gen_donjon_plans_jeu.py (tools/donjon/plans_jeu.lua), rien des cartes réservées.
-- Lancer depuis la racine : python tools/test/runlua.py tools/gen_donjon_cartes.lua <dossier de OneForAll>
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "X" }
local SRC = (arg and arg[1]) or "C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1"
local ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local FLT = {}
for _, f in ipairs({ "DungeonMaps", "DungeonMapsRaids" }) do assert(loadfile(SRC .. "/Data/" .. f .. ".lua"))("x", FLT) end

local RESERVED = { [48] = true, [2970] = true, [2974] = true, [2994] = true, [3001] = true, [3039] = true }
local ZID = { ["Blackrock Depths"] = 1584, ["City of Dalaran"] = 16544, ["Dire Maul: East"] = 9025571, ["Dire Maul: North"] = 9025573,
  ["Dire Maul: West"] = 9025572, ["Excavation Site: Wetlands"] = 16732, ["Gnomeregan"] = 721, ["Hall of Thanes"] = 16919,
  ["Hyjal Summit"] = 16597, ["Barrow Deeps"] = 16871, ["Lower Blackrock Spire"] = 9015831, ["Upper Blackrock Spire"] = 9015832,
  ["Maraudon"] = 2100, ["Onyxia's Lair"] = 2159, ["Ragefire Chasm"] = 2437, ["Razorfen Downs"] = 722, ["Razorfen Kraul"] = 491,
  ["Ruins of Lordaeron"] = 16611, ["Scarlet Monastery: Armory"] = 9007963, ["Scarlet Monastery: Cathedral"] = 9007964,
  ["Scarlet Monastery: Graveyard"] = 9007961, ["Scarlet Monastery: Library"] = 9007962, ["Scholomance"] = 2057, ["Shadowfang Keep"] = 209,
  ["Stratholme: Living"] = 9020171, ["Stratholme: Undead"] = 9020172, ["The Deadmines"] = 1581, ["The Stockade"] = 717,
  ["The Temple of Atal'Hakkar"] = 1477, ["Uldaman"] = 1337, ["Wailing Caverns"] = 718, ["Zul'Farrak"] = 1176 }
-- Même boss, autre nom dans notre base
local ALIAS = { ["The Lost Dwarves"] = 6906, ["The Seven"] = 9034, ["Morphaz and Hazzas"] = 5719, ["Hurley Blackbreath"] = 9537, ["Bandalar"] = 249790, ["Zul'Lor"] = 5716 }

local function num(x) return (string.format("%.1f", x):gsub("%.0$", "")) end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local out = { [[
local _, ns = ...

-- Plans des donjons et place de leurs boss. Images : la mini-carte du jeu (numéros de fichiers du client), posées à leur
-- place ; « w… » et masques : FORGEVER/Media/Cartes. D'après OneForAll - Forever (GPL-3.0-or-later) et Forever Simple World
-- Map 0.30.2 de Tarolg (MIT) ; voir NOTICE.md. Généré par tools/gen_donjon_cartes.lua. Ne pas modifier à la main.
-- Unités : mètres du jeu, x vers l'est, y vers le sud.
-- DONJON_CARTES[zid] : p (plan), b (cadre : x1, y1, x2, y2), only (rien hors du cadre), e (entrée), boss « npc:x:y … »
-- DONJON_PLANS[plan] : t (salles « image,x,y,largeur,hauteur,angle,étage »), s (terrain « case:image », case = ligne × 64 +
-- colonne, 1600/3), m (masque du terrain : fichier, x1, y1, x2, y2), sol (le terrain est le donjon), a (images en plus)
-- Boss que ces plans ne placent pas : place réelle sur le serveur, d'après cMaNGOS classic-db (GPL-3.0). Profondeurs de
-- Brassenoire et donjons propres à Forever : plans tirés des fichiers du jeu (tools/gen_donjon_plans_jeu.py).]] }
local function put(s) out[#out + 1] = s end
local names, plans, missing = {}, {}, 0
for n, m in pairs(FLT.DUNGEON_MAPS) do
  if not RESERVED[m.map] then
    assert(ZID[n], "donjon inconnu : " .. n)
    names[#names + 1] = n; plans[m.map] = true
  end
end
table.sort(names)
-- Places du serveur : x vers le nord, y vers l'ouest, depuis le centre du monde ; plans : x vers l'est, y vers le sud,
-- depuis son coin (32 carrés de 1600/3). Vérifié sur 170 boss connus des deux côtés : même place au mètre près.
local PLACES, C = {}, 32 * 1600 / 3
do
  local h = io.open("tools/donjon/boss_places.tsv", "r")
  if h then
    for l in h:lines() do
      local npc, map, x, y, z, kind = l:match("^(%d+)\t(%-?%d+)\t(%-?[%d.]+)\t(%-?[%d.]+)\t(%-?[%d.]+)\t(%a+)")
      if npc then
        npc = tonumber(npc)
        PLACES[npc] = PLACES[npc] or {}
        table.insert(PLACES[npc], { map = tonumber(map), x = C - tonumber(y), y = C - tonumber(x), kind = kind })
      end
    end
    h:close()
  end
end
local wanted, added, off = {}, 0, {}
put("ns.DONJON_CARTES = {")
for _, n in ipairs(names) do
  local m, zid = FLT.DUNGEON_MAPS[n], ZID[n]
  local by, has = {}, {}
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc > 0 then by[trim(g.name)] = g.npc; has[g.npc] = true
    -- (le nom anglais de la base aussi : la fiche peut porter le nom officiel du jeu, différent)
    local en = ns.ITEMS_NPC and ns.ITEMS_NPC[g.npc]
    if en and not by[trim(en)] then by[trim(en)] = g.npc end
  end end
  local boss, seen = {}, {}
  for _, b in ipairs(m.bosses) do
    local npc = by[b[1]] or ALIAS[b[1]]
    if npc and has[npc] then if not seen[npc] then seen[npc] = true; boss[#boss + 1] = npc .. ":" .. num(b[2]) .. ":" .. num(b[3]) end
    else missing = missing + 1; print("sans fiche : " .. n .. " / " .. b[1]) end
  end
  local b = m.bounds
  -- Les boss de la fiche que le plan ne place pas : leur place du serveur, si elle tombe dans ce plan (plusieurs places
  -- possibles : celle du milieu) ; une place fixe avant celle d'un script
  for _, g in ipairs(ns:InstanceContent(zid)) do
    if g.kind == "boss" and g.npc > 0 then
      wanted[g.npc] = true
      if not seen[g.npc] then
        local inside
        for _, kind in ipairs({ "spawn", "script" }) do
          if not inside then
            local l = {}
            for _, p in ipairs(PLACES[g.npc] or {}) do
              if p.kind == kind and (p.map == m.map or p.map == -1) and p.x >= b[1] and p.x <= b[3] and p.y >= b[2] and p.y <= b[4] then l[#l + 1] = p end
            end
            if #l > 0 then
              local sx, sy = 0, 0
              for _, p in ipairs(l) do sx, sy = sx + p.x, sy + p.y end
              sx, sy = sx / #l, sy / #l
              table.sort(l, function(a, c) return (a.x - sx) ^ 2 + (a.y - sy) ^ 2 < (c.x - sx) ^ 2 + (c.y - sy) ^ 2 end)
              inside = l[1]
            end
          end
        end
        if inside then seen[g.npc] = true; added = added + 1; boss[#boss + 1] = g.npc .. ":" .. num(inside.x) .. ":" .. num(inside.y)
        elseif PLACES[g.npc] then off[#off + 1] = n .. " / " .. trim(g.name) end
      end
    end
  end
  put(string.format("  [%d] = { p = %d, b = { %s, %s, %s, %s }%s%s, boss = %q }, -- %s", zid, m.map, num(b[1]), num(b[2]), num(b[3]), num(b[4]),
    m.part and ", only = true" or "", m.entrance and string.format(", e = { %s, %s }", num(m.entrance[1]), num(m.entrance[2])) or "", table.concat(boss, " "), n))
end
-- Plans tirés des fichiers du jeu : leurs boss, d'après le serveur quand il les connaît
local OWN = dofile("tools/donjon/plans_jeu.lua")
for _, o in ipairs(OWN) do
  assert(not plans[o.p], "plan en double : " .. o.p)
  local boss = {}
  for _, g in ipairs(ns:InstanceContent(o.zid)) do
    if g.kind == "boss" and g.npc > 0 then
      for _, kind in ipairs({ "spawn", "script" }) do
        if not boss[g.npc] then
          local l = {}
          for _, p in ipairs(PLACES[g.npc] or {}) do
            if p.kind == kind and (p.map == o.p or p.map == -1) and p.x >= o.b[1] and p.x <= o.b[3] and p.y >= o.b[2] and p.y <= o.b[4] then l[#l + 1] = p end
          end
          if #l > 0 then
            local sx, sy = 0, 0
            for _, p in ipairs(l) do sx, sy = sx + p.x, sy + p.y end
            sx, sy = sx / #l, sy / #l
            table.sort(l, function(a, c) return (a.x - sx) ^ 2 + (a.y - sy) ^ 2 < (c.x - sx) ^ 2 + (c.y - sy) ^ 2 end)
            boss[g.npc] = true; added = added + 1; boss[#boss + 1] = g.npc .. ":" .. num(l[1].x) .. ":" .. num(l[1].y)
          end
        end
      end
    end
  end
  put(string.format("  [%d] = { p = %d, b = { %s, %s, %s, %s }%s, boss = %q }, -- %s (fichiers du jeu)", o.zid, o.p, num(o.b[1]), num(o.b[2]), num(o.b[3]), num(o.b[4]),
    o.e and string.format(", e = { %s, %s }", num(o.e[1]), num(o.e[2])) or "", table.concat(boss, " "), o.name))
end
put("}")
put("ns.DONJON_PLANS = {")
local ids, files = {}, {}
for id in pairs(plans) do ids[#ids + 1] = id end table.sort(ids)
for _, id in ipairs(ids) do
  local d = FLT.DUNGEON_MAP_DATA[id]
  local t, s, a = {}, {}, {}
  for _, x in ipairs(d.tiles or {}) do
    if type(x[1]) == "string" then files[x[1]] = true end
    t[#t + 1] = table.concat({ x[1], num(x[2]), num(x[3]), num(x[4]), num(x[5]), (string.format("%.4f", x[6] or 0):gsub("0+$", ""):gsub("%.$", "")), x[7] or 0 }, ",")
  end
  local cells = {}
  for c in pairs(d.terrain or {}) do cells[#cells + 1] = c end table.sort(cells)
  for _, c in ipairs(cells) do s[#s + 1] = c .. ":" .. d.terrain[c] end
  for _, x in ipairs(d.art or {}) do files[x[1]] = true; a[#a + 1] = string.format("%s,%s,%s,%s,%s", x[1], num(x[2]), num(x[3]), num(x[4]), num(x[5])) end
  local r = d.mask
  if r then files[id .. "_mask"] = true end
  put(string.format("  [%d] = {%s%s%s%s%s },", id, r and string.format(' m = { "%d_mask", %s, %s, %s, %s },', id, num(r[1]), num(r[2]), num(r[3]), num(r[4])) or "",
    d.ground and " sol = true," or "", #s > 0 and (' s = "' .. table.concat(s, " ") .. '",') or "", #a > 0 and (' a = "' .. table.concat(a, " ") .. '",') or "",
    #t > 0 and (' t = "' .. table.concat(t, " ") .. '",') or ""))
end
for _, o in ipairs(OWN) do
  put(string.format("  [%d] = {%s%s%s },", o.p, o.sol and " sol = true," or "", o.s and (' s = "' .. o.s .. '",') or "", o.t and (' t = "' .. o.t .. '",') or ""))
end
put("}")
local h = assert(io.open("FORGEVER/DonjonCartesData.lua", "wb")); h:write(table.concat(out, "\n"), "\n"); h:close()
local f = {} for k in pairs(files) do f[#f + 1] = k end table.sort(f)
h = assert(io.open("tools/donjon_cartes_images.txt", "wb")); h:write(table.concat(f, "\n"), "\n"); h:close()
-- (les boss des donjons sans plan aussi : leur place servira le jour où ils en auront un)
for _, x in ipairs(ns:InstanceList()) do for _, g in ipairs(ns:InstanceContent(x.zid)) do if g.kind == "boss" and g.npc > 0 then wanted[g.npc] = true end end end
local w = {} for id in pairs(wanted) do w[#w + 1] = id end table.sort(w)
h = assert(io.open("tools/donjon/boss_ids.txt", "wb")); h:write(table.concat(w, "\n"), "\n"); h:close()
print(added .. " boss placés d'après le serveur ; place hors du plan : " .. table.concat(off, " ; "))
print(#names .. " donjons, " .. #ids .. " plans, " .. #f .. " images, " .. missing .. " boss sans fiche")
