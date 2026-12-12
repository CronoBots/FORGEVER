-- Données de maître de classe en plus des sorts par niveau (TrainerData.lua) -> FORGEVER/TrainerExtraData.lua :
--   * sorts appris par quête (par classe, race, zone et quête) ;
--   * grimoires du démoniste (niveau, objet, prix, démon, sort appris au démon) et leurs marchands ;
--   * rangs qui remplacent les précédents (guerrier, voleur, druide, paladin : le rang 1 disparaît du grimoire) ;
--   * factions des maîtres par rôle et par camp (réduction de prix à Honoré et avec le grade 3 en JcJ).
-- Données : addon What's Training? (Classes/Camelot, version Forever), licence MIT, Copyright (c) 2019.
-- Usage : lua tools/gen_trainer_extra.lua <dossier Classes/Camelot de WhatsTraining>
local src = assert(arg[1], "dossier Classes/Camelot de WhatsTraining")
local wt = { ClassData = {} }
function wt.forClass(token) wt.ClassData[token] = wt.ClassData[token] or {}; return wt.ClassData[token] end
local function load(name)
  local f = assert(loadfile(src .. "/" .. name, "t", setmetatable({}, { __index = _G })))
  f("WhatsTraining", wt)
end
for _, n in ipairs({ "QuestSpells.lua", "WarlockTomes.lua", "TrainerFactions.lua", "Warrior.lua", "Rogue.lua", "Druid.lua", "Paladin.lua" }) do load(n) end

local out = {}
local function w(s) out[#out + 1] = s end
local function keys(t) local k = {}; for x in pairs(t) do k[#k + 1] = x end; table.sort(k, function(a, b) return tostring(a) < tostring(b) end); return k end
local function nums(l) local s = {}; for _, v in ipairs(l or {}) do s[#s + 1] = tostring(v) end; return table.concat(s, ",") end

w("local ADDON, ns = ...")
w("")
w("-- Maître de classe, en plus des sorts par niveau : sorts appris par quête, grimoires du démoniste, rangs qui remplacent")
w("-- les précédents, factions des maîtres (réduction de prix).")
w("-- Source : addon « What's Training? » (Classes/Camelot), licence MIT, Copyright (c) 2019. Généré par tools/gen_trainer_extra.lua.")
w("-- Ne pas modifier à la main.")
w("")
-- Sorts de quête : [classe][sort] = { « races|niveau|zones|quêtes », ... }
w("-- [classe][sort] = { \"races|niveau|zones|quêtes\", ... } (une ligne par groupe de races)")
w("ns.TRAINER_QUESTS = {")
local nq = 0
for _, cls in ipairs(keys(wt.QuestSpells or {})) do
  w("  " .. cls .. " = {")
  for _, id in ipairs(keys(wt.QuestSpells[cls])) do
    local rows = {}
    for _, e in ipairs(wt.QuestSpells[cls][id]) do
      rows[#rows + 1] = string.format("%q", nums(e.races) .. "|" .. e.level .. "|" .. nums(e.areas or { e.area }) .. "|" .. nums(e.quests))
    end
    w("    [" .. id .. "] = { " .. table.concat(rows, ", ") .. " },")
    nq = nq + 1
  end
  w("  },")
end
w("}")
w("")
-- Grimoires : niveau|objet|prix|démon|sort appris
local wl = wt.ClassData.WARLOCK or {}
w("-- Grimoires du démoniste : \"niveau|objet|prix (pc)|démon|sort appris au démon\" ; marchands de grimoires")
w("ns.WARLOCK_TOMES = {")
local nt = 0
local levels = keys(wl.tomesByLevel or {})
table.sort(levels, function(a, b) return a < b end)
for _, lvl in ipairs(levels) do
  for _, t in ipairs(wl.tomesByLevel[lvl]) do
    w(string.format("  %q,", lvl .. "|" .. t.itemId .. "|" .. t.cost .. "|" .. t.family .. "|" .. tostring((wl.tomeTaughtSpells or {})[t.itemId] or "")))
    nt = nt + 1
  end
end
w("}")
local merch = keys(wt.WarlockTomeMerchantIds or {})
table.sort(merch, function(a, b) return a < b end)
w("ns.WARLOCK_TOME_VENDORS = { " .. nums(merch) .. " }")
w("")
-- Rangs qui remplacent les précédents : listes de rangs dans l'ordre
w("-- Rangs qui remplacent les précédents (le jeu oublie l'ancien rang) : [classe] = { { rang 1, rang 2, ... }, ... }")
w("ns.TRAINER_OVERRIDES = {")
local no = 0
for _, cls in ipairs({ "DRUID", "PALADIN", "ROGUE", "WARRIOR" }) do
  local g = (wt.ClassData[cls] or {}).overriddenGroups
  if g then
    w("  " .. cls .. " = {")
    for _, l in ipairs(g) do w("    { " .. nums(l) .. " },"); no = no + 1 end
    w("  },")
  end
end
w("}")
w("")
-- Factions des maîtres
local tf = wt.TrainerFactions
w("-- Factions des maîtres : side 1 Alliance, 2 Horde, 0 neutre ; rôles (classe, PET) → factions par camp ; PNJ → faction")
w("ns.TRAINER_FACTIONS = {")
w("  factions = {")
for _, k in ipairs(keys(tf.factions)) do
  local f = tf.factions[k]
  w("    [" .. k .. "] = { side = " .. f.side .. (f.city and ", city = true" or "") .. (f.noRep and ", noRep = true" or "") .. (f.area and ", area = " .. f.area or "") .. " },")
end
w("  },")
w("  roles = {")
for _, r in ipairs(keys(tf.roles)) do
  w("    " .. r .. " = { Alliance = { " .. nums(tf.roles[r].Alliance) .. " }, Horde = { " .. nums(tf.roles[r].Horde) .. " } },")
end
w("  },")
w("  npcs = {")
for _, k in ipairs(keys(tf.npcs)) do w("    [" .. k .. "] = " .. tf.npcs[k] .. ",") end
w("  },")
w("}")

local f = assert(io.open("FORGEVER/TrainerExtraData.lua", "wb"))
f:write(table.concat(out, "\n") .. "\n")
f:close()
print(string.format("TrainerExtraData.lua : %d sorts de quête, %d grimoires, %d listes de rangs", nq, nt, no))
