-- Génère FORGEVER/ArbreAccesData.lua : pour les quêtes des accès (FORGEVER/Guild.lua), ce qu'il faut tuer ou rapporter, et
-- les quêtes à finir avant les autres quand l'ordre est libre. La page « Accès aux raids » en dessine l'arbre.
-- Sources : QuestieDB (données WoW Forever, GPL-3.0) pour les quêtes et les PNJ ; ItemSparse du client (wago.tools) pour les
-- noms d'objets. Usage : QDB=<dossier QuestieDB> CSV=<dossier wago_csv> lua tools/gen_arbre_acces.lua
local QDB, CSV = assert(os.getenv("QDB"), "QDB"), assert(os.getenv("CSV"), "CSV")
loadstring, tinsert = loadstring or load, table.insert
local modules = {}
local function module(n) modules[n] = modules[n] or { private = {} } return modules[n] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
function GetLocale() return "frFR" end
function UnitFactionGroup() return "Alliance" end
local l10n = module("l10n"); l10n.npcNameLookup = {}
local DB = module("QuestieDB")
local function run(f) assert(loadfile(QDB .. f))() end
run("/data/Forever/foreverQuestDB.lua"); run("/data/Forever/foreverNpcDB.lua")
local quests, npcs = assert(load(DB.questData))(), assert(load(DB.npcData))()
local QK, NK = DB.questKeys, DB.npcKeys
local NF = {}
for _, d in ipairs({ "/l10n/Forever/", "/l10n/Forever/traces/" }) do
  l10n.npcNameLookup.frFR = nil; run(d .. "lookupNpcs/frFR.lua")
  local t = l10n.npcNameLookup.frFR
  if type(t) == "function" then t = t() end
  for k, v in pairs(t or {}) do NF[k] = type(v) == "table" and v[1] or v end
end
-- Une colonne d'un CSV avec guillemets
local function cells(l)
  local out, i = {}, 1
  while i <= #l + 1 do
    if l:sub(i, i) == '"' then
      local j, s = i + 1, ""
      while true do
        local q = l:find('"', j, true); if not q then s = s .. l:sub(j); j = #l; break end
        s = s .. l:sub(j, q - 1)
        if l:sub(q + 1, q + 1) == '"' then s = s .. '"'; j = q + 2 else j = q; break end
      end
      out[#out + 1] = s; i = j + 2
    else
      local c = l:find(",", i, true) or #l + 1
      out[#out + 1] = l:sub(i, c - 1); i = c + 1
    end
  end
  return out
end
-- Les quêtes des accès, chaîne par chaîne ; « par » : celles dont l'ordre est libre
local src = assert(io.open("FORGEVER/Guild.lua", "rb")):read("a")
src = src:sub(src:find("local function scholoChain", 1, true), src:find("for i, a in ipairs(ns.ATTUNEMENTS)", 1, true))
local ids, par, items = {}, {}, {}
for line in src:gmatch("[^\n]+") do
  for list in line:gmatch("q = (%b{})") do for id in list:gmatch("%d+") do id = tonumber(id); ids[#ids + 1] = id; if line:find("par = true", 1, true) then par[id] = true end end end
end
local seen, list = {}, {}
for _, id in ipairs(ids) do if not seen[id] and quests[id] then seen[id] = true; list[#list + 1] = id end end
table.sort(list)
local goals = {}
for _, id in ipairs(list) do
  local o, g = quests[id][QK.objectives], {}
  for _, e in pairs(o and o[1] or {}) do g[#g + 1] = { "c", e[1] } end
  for _, e in pairs(o and o[3] or {}) do g[#g + 1] = { "i", e[1] }; items[e[1]] = {} end
  if #g > 0 then goals[id] = g end
end
-- Quêtes propres à Forever, absentes de la base : objets demandés lus sur Wowhead Forever (02/01/2027)
for id, item in pairs({ [93680] = 279469 }) do
  if not seen[id] then seen[id] = true; list[#list + 1] = id end
  goals[id] = { { "i", item } }; items[item] = {}
end
table.sort(list)
for k, f in ipairs({ "ItemSparse.frFR.csv", "ItemSparse.csv" }) do
  local col
  for l in io.lines(CSV .. "/" .. f) do
    if not col then for i, h in ipairs(cells((l:gsub("\r", "")))) do if h == "Display_lang" then col = i end end
    else local id = tonumber(l:match("^(%d+)")); if items[id] then items[id][k] = cells(l)[col] end end
  end
end
local function esc(s) return (tostring(s):gsub("[|\"\\]", "")) end
local out = { "local _, ns = ...", "", "-- Arbre des accès (page « Accès aux raids ») : ce que demande chaque quête, { \"i\" objet ou \"c\" créature, numéro, nom français,",
  "-- nom anglais }, et les quêtes à finir avant une autre quand l'ordre est libre.",
  "-- Sources : QuestieDB (WoW Forever, GPL-3.0), ItemSparse du client. Généré par tools/gen_arbre_acces.lua : ne pas modifier.", "ns.ATTUNE_GOALS = {" }
for _, id in ipairs(list) do
  if goals[id] then
    local t = {}
    for _, g in ipairs(goals[id]) do
      local fr, en
      if g[1] == "i" then fr, en = items[g[2]][1], items[g[2]][2] else local n = npcs[g[2]]; en = n and n[NK.name]; fr = NF[g[2]] or en end
      assert(fr and en, "nom inconnu : " .. g[1] .. g[2])
      t[#t + 1] = string.format('{ "%s", %d, "%s", "%s" }', g[1], g[2], esc(fr), esc(en))
    end
    out[#out + 1] = "  [" .. id .. "] = { " .. table.concat(t, ", ") .. " },"
  end
end
out[#out + 1] = "}"; out[#out + 1] = "ns.ATTUNE_PRE = {"
for _, id in ipairs(list) do
  if par[id] and quests[id] then
    local t = {}
    for _, k in ipairs({ "preQuestSingle", "preQuestGroup" }) do for _, p in ipairs(quests[id][QK[k]] or {}) do if par[p] then t[#t + 1] = p end end end
    if #t > 0 then out[#out + 1] = "  [" .. id .. "] = { " .. table.concat(t, ", ") .. " }," end
  end
end
out[#out + 1] = "}"
local f = assert(io.open("FORGEVER/ArbreAccesData.lua", "wb")); f:write(table.concat(out, "\n") .. "\n"); f:close()
