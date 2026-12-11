-- Génère FORGEVER/ServicesData.lua : où trouver chaque service dans WoW Forever (maîtres de classe, maîtres d'armes, banque,
-- hôtel des ventes, auberge, écurie, munitions, réparation).
-- Sources : QuestieDB (données WoW Forever, GPL-3) et « What's Training? » (classes et maîtres d'armes, licence MIT).
-- Usage : QDB=<dossier QuestieDB> WT=<dossier WhatsTraining> lua tools/gen_services.lua
local QDB = assert(os.getenv("QDB"), "QDB=<dossier QuestieDB>")
local WT = assert(os.getenv("WT"), "WT=<dossier de l'addon WhatsTraining>")
local OUT = os.getenv("OUT") or "FORGEVER/ServicesData.lua"
loadstring, tinsert, sort, wipe = loadstring or load, table.insert, table.sort, function(t) for k in pairs(t) do t[k] = nil end return t end
local modules = {}
local function module(name) modules[name] = modules[name] or { private = {} } return modules[name] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
function GetLocale() return "frFR" end
local l10n = module("l10n"); l10n.npcNameLookup = {}
local DB, ZDB = module("QuestieDB"), module("ZoneDB")
for _, f in ipairs({ "/data/Forever/foreverNpcDB.lua", "/data/Forever/foreverItemDB.lua", "/l10n/Forever/lookupNpcs/frFR.lua", "/support/Forever/Zones/areaIdToUiMapId.lua" }) do assert(loadfile(QDB .. f))() end
local npcs, items = assert(load(DB.npcData))(), assert(load(DB.itemData))()
local K = DB.npcKeys
local fr = l10n.npcNameLookup.frFR; if type(fr) == "function" then fr = fr() end
local toMap = assert(load(ZDB.private.areaIdToUiMapId))()
for k, v in pairs(assert(load(ZDB.private.areaIdToUiMapIdOverride))()) do toMap[k] = v end
-- Personnages propres à Forever (corrections de QuestieDB)
DB.npcRanks = setmetatable({}, { __index = function() return 0 end })
ZDB.zoneIDs = setmetatable({}, { __index = function(_, k) return "zone " .. k end })
DB.factionTemplates, DB.waypointPresets = setmetatable({}, { __index = function() return 0 end }), setmetatable({}, { __index = function() return {} end })
assert(loadfile(QDB .. "/src/corrections/Forever/generated/foreverBaseNpc.lua"))()
setmetatable(K, { __index = function(_, k) return k end }) -- (clés « …_add » : sans intérêt ici)
local fixes, added = module("ForeverBaseNpc"):Load(), 0
for id, x in pairs(fixes) do
  if not npcs[id] then npcs[id] = {}; added = added + 1 end
  for k, v in pairs(x) do if type(k) == "number" then npcs[id][k] = v end end
end

local function bit(f, b) return math.floor((tonumber(f) or 0) / b) % 2 == 1 end
local CLASS = { Warrior = "WARRIOR", Paladin = "PALADIN", Hunter = "HUNTER", Rogue = "ROGUE", Priest = "PRIEST", Shaman = "SHAMAN", Mage = "MAGE", Warlock = "WARLOCK", Druid = "DRUID" }
local SIDE = { A = "A", H = "H", AH = "AH" }
local ammo = {}
for _, i in ipairs({ 2512, 2515, 3030, 11285, 2516, 2519, 3033, 11284 }) do
  for _, v in ipairs(items[i] and items[i][DB.itemKeys.vendors] or {}) do ammo[v] = true end
end

local raw = {}
local function put(kind, id, x, extra)
  local side = SIDE[x[K.friendlyToFaction] or "AH"] or "AH"
  local t = fr and fr[id]
  for zone, pts in pairs(type(x[K.spawns]) == "table" and x[K.spawns] or {}) do
    local map = toMap[zone]
    if map and map ~= 0 and type(pts[1]) == "table" and pts[1][1] > 0 and pts[1][1] <= 100 then
      raw[kind] = raw[kind] or {}
      table.insert(raw[kind], { id = id, map = map, x = pts[1][1], y = pts[1][2], side = side, en = x[K.name], fr = (type(t) == "table" and t[1]) or x[K.name], extra = extra })
    end
  end
end
-- Champs de bataille : leurs marchands ne servent qu'à l'intérieur
local BG = { [1459] = true, [1460] = true, [1461] = true }
for id, x in pairs(npcs) do
  local f, sub, name = x[K.npcFlags], x[K.subName] or "", x[K.name]
  if type(name) == "string" and not name:find("^%[") and not name:find("UNUSED") then
    local cl = sub:match("^(%a+) Trainer$")
    if CLASS[cl or ""] and bit(f, 16) then put("classe", id, x, CLASS[cl])
    elseif sub == "Pet Trainer" and bit(f, 16) then put("classe", id, x, "HUNTER:pet")
    elseif sub == "Demon Trainer" then put("classe", id, x, "WARLOCK:demon")
    elseif sub == "Portal Trainer" and bit(f, 16) then put("classe", id, x, "MAGE:portal") end
    if sub == "Weapon Master" then put("armes", id, x) end
    if bit(f, 4096) and name:find("^Auctioneer") or sub:find("Auctioneer$") then put("hv", id, x) end
    if bit(f, 256) and sub == "Banker" then put("banque", id, x) end
    if bit(f, 8192) and sub == "Stable Master" then put("ecurie", id, x) end
    if bit(f, 128) and sub == "Innkeeper" then put("auberge", id, x) end
    if bit(f, 16384) then put("repare", id, x) end
    if ammo[id] then put("munitions", id, x) end
  end
end

-- Un seul repère pour des personnages côte à côte (les trois banquiers d'une ville)
local NEAR = { classe = 2.5, armes = 2.5, hv = 5, banque = 3, ecurie = 1, auberge = 1, repare = 2.5, munitions = 2.5 }
local order = { "classe", "armes", "hv", "banque", "auberge", "ecurie", "munitions", "repare" }
local out, total = {}, 0
for _, kind in ipairs(order) do
  local l = raw[kind] or {}
  table.sort(l, function(a, b) if a.map ~= b.map then return a.map < b.map end if a.id ~= b.id then return a.id < b.id end return a.x < b.x end)
  local groups = {}
  for _, p in ipairs(l) do
    if not BG[p.map] then
      local g
      for _, o in ipairs(groups) do
        if o.map == p.map and o.side == p.side and o.extra == p.extra and math.abs(o.x - p.x) <= NEAR[kind] and math.abs(o.y - p.y) <= NEAR[kind] then g = o break end
      end
      if not g then g = { map = p.map, side = p.side, extra = p.extra, x = p.x, y = p.y, n = 0, sx = 0, sy = 0, fr = {}, en = {}, ids = {} }; groups[#groups + 1] = g end
      g.n, g.sx, g.sy = g.n + 1, g.sx + p.x, g.sy + p.y
      g.x, g.y = g.sx / g.n, g.sy / g.n
      if #g.fr < 4 then g.fr[#g.fr + 1], g.en[#g.en + 1] = p.fr, p.en end
      g.ids[#g.ids + 1] = p.id
    end
  end
  out[#out + 1] = "  " .. kind .. " = {"
  for _, g in ipairs(groups) do
    local frN, enN = table.concat(g.fr, ", "), table.concat(g.en, ", ")
    out[#out + 1] = string.format("    %q,", table.concat({ g.map, string.format("%.1f", g.x), string.format("%.1f", g.y), g.side, frN, enN ~= frN and enN or "", g.extra or (kind == "armes" and table.concat(g.ids, ",")) or "" }, "|"))
    total = total + 1
  end
  out[#out + 1] = "  },"
  print(kind, #l, "->", #groups)
end

-- Armes : qui peut l'apprendre, et quels maîtres l'enseignent (à partir de quel niveau, à quel prix)
local wt = { isForever = function() return true end, gameVersion = "era" }
assert(loadfile(WT .. "/Classes/WeaponSkills.lua"))("WhatsTraining", wt)
assert(loadfile(WT .. "/Classes/Camelot/WeaponSkills.lua"))("WhatsTraining", wt)
local ids = {}
for id in pairs(wt.WeaponSkills) do ids[#ids + 1] = id end
table.sort(ids)
local arms = {}
for _, id in ipairs(ids) do
  local w = wt.WeaponSkills[id]
  local cl, who = {}, {}
  for c, on in pairs(w.classes or {}) do if on then cl[#cl + 1] = c end end
  for _, list in pairs(w.trainers or {}) do for _, t in ipairs(list) do if npcs[t.npc] then who[t.npc] = true end end end
  local wl = {}
  for n in pairs(who) do wl[#wl + 1] = n end
  table.sort(cl); table.sort(wl)
  arms[#arms + 1] = string.format("  [%d] = %q,", id, table.concat({ table.concat(cl, ","), table.concat(wl, ","), w.level or 0, w.cost or 1000 }, "|"))
end
local f = assert(io.open(OUT, "wb"))
f:write("local ADDON, ns = ...\n\n-- Services de WoW Forever : GÉNÉRÉ par tools/gen_services.lua, ne pas modifier à la main.\n"
  .. "-- Sources : QuestieDB (GPL-3) ; armes par classe et par maître : « What's Training? » (licence MIT). Voir NOTICE.md.\n"
  .. "-- Champs : carte | x | y | camp (A, H, AH) | noms français | noms anglais (s'ils diffèrent) | classe ou numéros des maîtres d'armes\n"
  .. "ns.SERVICES = {\n" .. table.concat(out, "\n") .. "\n}\n"
  .. "-- Maîtrises d'armes (numéro du sort) : classes | maîtres | niveau | prix de base\n"
  .. "ns.WEAPON_SKILLS = {\n" .. table.concat(arms, "\n") .. "\n}\n")
f:close()
print(total .. " repères, " .. #arms .. " armes, " .. added .. " personnages propres à Forever")
