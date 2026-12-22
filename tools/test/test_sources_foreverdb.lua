-- Sources d'objets reprises de forever-db (18/12/2026) : un objet sans source chez WoWSims prend celle de
-- tools/foreverdb/item_sources.tsv ; une source déjà connue n'est jamais perdue ni remplacée ; les numéros des
-- enchantements ne bougent pas quand les données sont régénérées.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or ""))
  if not ok then fails = fails + 1 end
end
local function src(id) return (ns.ITEMS_DB[id] or ""):match("([^|]*)$") end

local n, bad, kinds = 0, {}, {}
for line in io.lines("tools/foreverdb/item_sources.tsv") do
  local id, s, npc = line:match("^(%d+)\t([^\t]+)\t(%d+)")
  if id then
    id, npc = tonumber(id), tonumber(npc)
    if ns.ITEMS_DB[id] then
      n = n + 1
      kinds[s:sub(1, 1)] = (kinds[s:sub(1, 1)] or 0) + 1
      if src(id) == "" then bad[#bad + 1] = id .. " sans source" end
      if src(id) == s and npc > 0 and not ns.ITEMS_NPC[npc] then bad[#bad + 1] = id .. " : PNJ " .. npc .. " sans nom" end
    end
  end
end
check("chaque objet de la liste a une source, et son PNJ un nom", n > 500 and #bad == 0, n .. " · " .. table.concat(bad, ", ", 1, math.min(5, #bad)))
check("quêtes, vendeurs, butins précis et butin dans le monde", (kinds.q or 0) > 5 and (kinds.v or 0) > 2 and (kinds.d or 0) > 10 and (kinds.w or 0) > 300)
check("Rondache agile : butin de Pusillin", src(18303) == "d:2557:14354:1" and ns.ITEMS_NPC[14354] == "Pusillin", src(18303))
local okT, text = pcall(ns.SourceText, ns, { id = 18303, src = src(18303) })
check("sa source se lit : Butin : Pusillin", okT and tostring(text):find("Pusillin", 1, true) ~= nil, text)
local okW, textW = pcall(ns.SourceText, ns, { id = 0, src = "w" })
check("butin dans le monde", okW and textW == "Butin dans le monde", textW)
-- Une source connue reste : butin du Cœur du Magma (raid fermé, retiré de WoWSims le 14/12/2026)
check("Cœur du Magma : les boss gardent leur butin", src(17073):find("^d:2717:11982:2") ~= nil and ns.NPC_LOOT[11982] ~= nil, src(17073))
check("boss d'un raid ouvert : pas remplacé par « monstres du raid »", src(278443) == "d:16597:250082:2", src(278443))
-- Enchantements : même numéro qu'avant
local found = {}
for _, row in ipairs(ns.ENCHANTS_DB) do
  local item, name = row:match("^%d+|%d+|(%d*)|.*|([^|]*)$")
  found[name] = tonumber(item)
end
check("Gants - Force supérieure garde son numéro", found["Enchant Gloves - Superior Strength"] == 273623, found["Enchant Gloves - Superior Strength"])
check("Torse - Caractéristiques garde le sien", found["Enchant Chest - Stats"] == 273540, found["Enchant Chest - Stats"])
if fails > 0 then error(fails .. " échec(s)") end
