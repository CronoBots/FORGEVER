-- Génère FORGEVER/DonjonCartesData.lua : plans des donjons (images de la mini-carte du jeu, posées à leur place) et place
-- des boss, d'après l'addon OneForAll - Forever (GPL-3.0-or-later), lui-même d'après Forever Simple World Map 0.30.2 de
-- Tarolg (MIT) ; Sommet d'Hyjal et Profondeurs des Saisons : carrés de la mini-carte du jeu, boss d'après Forever Dungeon
-- Routes de Checkov23 (GPL-3.0).
-- Laissés de côté : les cartes que OneForAll tient des versions suivantes de Tarolg (« tous droits réservés », accord donné à
-- OneForAll seul) : Profondeurs de Brassenoire, Cité engloutie, Bastion de Noiregueule, prison d'Alcaz, Terrasse du
-- Façonneur, forteresse de Krol'dok ; et la hauteur des salles (même origine).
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
-- colonne, 1600/3), m (masque du terrain : fichier, x1, y1, x2, y2), sol (le terrain est le donjon), a (images en plus)]] }
local function put(s) out[#out + 1] = s end
local names, plans, missing = {}, {}, 0
for n, m in pairs(FLT.DUNGEON_MAPS) do
  if not RESERVED[m.map] then
    assert(ZID[n], "donjon inconnu : " .. n)
    names[#names + 1] = n; plans[m.map] = true
  end
end
table.sort(names)
put("ns.DONJON_CARTES = {")
for _, n in ipairs(names) do
  local m, zid = FLT.DUNGEON_MAPS[n], ZID[n]
  local by, has = {}, {}
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc > 0 then by[trim(g.name)] = g.npc; has[g.npc] = true end end
  local boss, seen = {}, {}
  for _, b in ipairs(m.bosses) do
    local npc = by[b[1]] or ALIAS[b[1]]
    if npc and has[npc] then if not seen[npc] then seen[npc] = true; boss[#boss + 1] = npc .. ":" .. num(b[2]) .. ":" .. num(b[3]) end
    else missing = missing + 1; print("sans fiche : " .. n .. " / " .. b[1]) end
  end
  local b = m.bounds
  put(string.format("  [%d] = { p = %d, b = { %s, %s, %s, %s }%s%s, boss = %q }, -- %s", zid, m.map, num(b[1]), num(b[2]), num(b[3]), num(b[4]),
    m.part and ", only = true" or "", m.entrance and string.format(", e = { %s, %s }", num(m.entrance[1]), num(m.entrance[2])) or "", table.concat(boss, " "), n))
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
put("}")
local h = assert(io.open("FORGEVER/DonjonCartesData.lua", "wb")); h:write(table.concat(out, "\n"), "\n"); h:close()
local f = {} for k in pairs(files) do f[#f + 1] = k end table.sort(f)
h = assert(io.open("tools/donjon_cartes_images.txt", "wb")); h:write(table.concat(f, "\n"), "\n"); h:close()
print(#names .. " donjons, " .. #ids .. " plans, " .. #f .. " images, " .. missing .. " boss sans fiche")
