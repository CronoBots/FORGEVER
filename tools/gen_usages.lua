-- Génère FORGEVER/UsagesData.lua : objets ordinaires (ni gris, ni « objet de quête ») que des quêtes demandent, et combien.
-- Sources : QuestieDB Forever (GPL-3) pour les quêtes, table Item du client (wago.tools, produit wowf) pour la classe des objets.
-- Usage : QDBLOAD=<script qui charge QuestieDB> ITEMS=<Item.csv> lua tools/gen_usages.lua
local D, ITEMS = dofile(assert(os.getenv("QDBLOAD"), "QDBLOAD")), assert(os.getenv("ITEMS"), "ITEMS=<Item.csv>")
local class, cols = {}, nil
for line in io.lines(ITEMS) do
  local f = {}
  for v in (line:gsub("\r", "") .. ","):gmatch("([^,]*),") do f[#f + 1] = (v:gsub('"', "")) end
  if not cols then cols = {}; for i, c in ipairs(f) do cols[c] = i end else class[tonumber(f[cols.ID])] = tonumber(f[cols.ClassID]) end
end
-- Quêtes que l'addon connaît (celles de ses cartes et de ses donjons) : les autres ne servent à rien ici
local known = {}
for _, file in ipairs({ "FORGEVER_Quetes/ConfortQuetesData.lua", "FORGEVER_Quetes/InstQuestsData.lua" }) do
  for line in io.lines(file) do local q = line:match("^%s*\"?(%d+)|"); if q then known[tonumber(q)] = true end; for q2 in line:gmatch('"(%d+)|') do known[tonumber(q2)] = true end end
end
local QUEST = 12
local out, nq, skipped = {}, 0, 0
for id, q in pairs(D.quests) do
  local o = q[D.QK.objectives]
  local flags = q[D.QK.specialFlags] or 0
  local rep = flags % 2 == 1
  for _, it in ipairs(o and o[3] or {}) do
    local item = type(it) == "table" and it[1] or it
    if class[item] and class[item] ~= QUEST then
      if known[id] then out[item] = out[item] or {}; table.insert(out[item], { id, rep }); nq = nq + 1 else skipped = skipped + 1 end
    end
  end
end
local keys = {}
for k, l in pairs(out) do keys[#keys + 1] = k; table.sort(l, function(a, b) return a[1] < b[1] end) end
table.sort(keys)
local f = assert(io.open(os.getenv("OUT") or "FORGEVER/UsagesData.lua", "wb"))
f:write("-- Fichier généré par tools/gen_usages.lua : ne pas modifier à la main.\n-- Objets ordinaires que des quêtes demandent (r : quête à refaire autant qu'on veut). Source : QuestieDB Forever (GPL-3).\nlocal _, ns = ...\nns.ITEM_QUESTS = {\n")
local line = " "
for _, k in ipairs(keys) do
  local t = {}
  for i, q in ipairs(out[k]) do t[i] = q[1] .. (q[2] and "r" or "") end
  local e = string.format(" [%d]=%q,", k, table.concat(t, ","))
  if #line + #e > 150 then f:write(line, "\n"); line = " " end
  line = line .. e
end
f:write(line, "\n}\n"); f:close()
print(#keys .. " objets, " .. nq .. " demandes, " .. skipped .. " écartées (quête inconnue de l'addon)")
