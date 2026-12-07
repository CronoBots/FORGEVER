-- Génère WowForeverOptimizer/TrainersData.lua : maîtres de métier de WoW Forever (nom et titre français, métier,
-- compétence maximale enseignée, spécialisation, camp, zone, carte, position). Source : QuestieDB (GPL-3).
-- Usage : python3 tools/test/runlua.py tools/gen_trainers.lua   (QDB=chemin vers QuestieDB)
local QDB = os.getenv("QDB") or "/home/claude/ext/qdb"
local OUT = os.getenv("OUT") or "WowForeverOptimizer/TrainersData.lua"
loadstring = loadstring or load
local modules = {}
local function module(name) modules[name] = modules[name] or { private = {} } return modules[name] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
function GetLocale() return "frFR" end
local l10n = module("l10n"); l10n.npcNameLookup = {}
for _, f in ipairs({ "/data/Forever/foreverNpcDB.lua", "/l10n/Forever/lookupNpcs/frFR.lua", "/support/Forever/Zones/areaIdToUiMapId.lua" }) do assert(loadfile(QDB .. f))() end
local DB = module("QuestieDB")
local npcs = assert(load(DB.npcData))()
local K = DB.npcKeys
local fr = l10n.npcNameLookup.frFR; if type(fr) == "function" then fr = fr() end
local ZP = module("ZoneDB").private
local toMap = assert(load(ZP.areaIdToUiMapId))()
for k, v in pairs(assert(load(ZP.areaIdToUiMapIdOverride))()) do toMap[k] = v end

-- Métier (clé française du jeu) d'après le titre anglais
local PROFS = {
  { "Leather", "Travail du cuir" }, { "Blacksmith", "Forge" }, { "smith", "Forge" }, { "Engineer", "Ingénierie" },
  { "Tailor", "Couture" }, { "Alchem", "Alchimie" }, { "Enchant", "Enchantement" }, { "Cook", "Cuisine" },
  { "First Aid", "Secourisme" }, { "Fishing", "Pêche" }, { "Fisherman", "Pêche" }, { "Herbalis", "Herboristerie" },
  { "Mining", "Minage" }, { "Miner", "Minage" }, { "Skinn", "Dépeçage" },
}
local SPECS = { Dragonscale = "Écailles de dragon", Elemental = "Élémentaire", Tribal = "Tribal", Armorsmith = "Fabricant d'armures",
  Weaponsmith = "Fabricant d'armes", Swordsmith = "Forgeron d'épées", Hammersmith = "Forgeron de marteaux", Axesmith = "Forgeron de haches",
  Gnome = "Gnome", Goblin = "Gobelin" }
-- Compétence maximale enseignée : le titre du maître est un rang AU-DESSUS de ce qu'il enseigne
-- (un « Compagnon » forme jusqu'à Apprenti 75, un « Expert » jusqu'à Compagnon 150, un « Artisan » jusqu'à Expert 225 ;
-- seul le « Maître » enseigne Artisan 300). Vérifié : wow-professions.com/forever, warcrafttavern.com/forever.
local function rankCap(sub)
  if sub:find("Journeyman") then return 75 end
  if sub:find("Expert") then return 150 end
  if sub:find("Superior") then return 150 end
  if sub:find("Artisan") then return 225 end
  if sub:find("Master") or sub:find("Trainer") then return 300 end
  return nil
end
-- Vrai maître (drapeau « Maître » du PNJ) : écarte les vendeurs de plans qui portent un titre de métier
local function isTrainer(x)
  local f = tonumber(x[K.npcFlags] or 0) or 0
  return math.floor(f / 16) % 2 == 1
end
local out, n = {}, 0
for id, x in pairs(npcs) do
  local sub = x[K.subName]
  if type(sub) == "string" and isTrainer(x) and not sub:find("Supplies") and not sub:find("Merchant") and not sub:find("Collector") and not sub:find("Vendor") then
    local prof
    for _, p in ipairs(PROFS) do if sub:find(p[1], 1, true) then prof = p[2]; break end end
    local cap = prof and rankCap(sub)
    if cap and (sub:find("Trainer") or sub:find("worker") or sub:find("smith") or sub:find("Engineer") or sub:find("Tailor") or sub:find("Alchemist")
      or sub:find("Enchanter") or sub:find("Cook") or sub:find("Leathercrafter") or sub:find("Fisherman") or sub:find("Miner") or sub:find("Skinner") or sub:find("Herbalist")) then
      local spawns = x[K.spawns]
      local zone, pt
      for z, list in pairs(type(spawns) == "table" and spawns or {}) do if list[1] and toMap[z] and toMap[z] ~= 0 then zone, pt = z, list[1] end end
      if zone then
        local spec = ""
        for k, v in pairs(SPECS) do if sub:find(k, 1, true) then spec = v end end
        local t = fr and fr[id]
        local name = (type(t) == "table" and t[1]) or x[K.name]
        local subFr = (type(t) == "table" and t[2]) or sub
        out[#out + 1] = string.format("  [%d] = %q,", id, table.concat({ name, subFr, prof, cap, spec, x[K.friendlyToFaction] or "",
          zone, toMap[zone], string.format("%.1f,%.1f", pt[1], pt[2]) }, "|"))
        n = n + 1
      end
    end
  end
end
table.sort(out)
local f = assert(io.open(OUT, "w"))
f:write("local ADDON, ns = ...\n\n-- Maîtres de métier de WoW Forever : GÉNÉRÉ par tools/gen_trainers.lua, ne pas modifier à la main.\n"
  .. "-- Source : QuestieDB (données WoW Forever, noms français), licence GPL-3. Voir NOTICE.md.\n"
  .. "-- Champs : nom | titre | métier | compétence max enseignée | spécialisation | camp (A, H, AH) | zone | carte | position\n"
  .. "ns.PROF_TRAINERS = {\n" .. table.concat(out, "\n") .. "\n}\n")
f:close()
print(n .. " maîtres de métier")
