-- Sources d'objets que WoWSims ne donne pas, reprises de forever-db (GPL-3.0, github.com/foreverfraddons/forever-db).
-- Usage : lua tools/foreverdb/gen_item_sources.lua <dossier de forever-db> <ItemsData.lua sans ces sources>
-- Écrit tools/foreverdb/item_sources.tsv : objet, source (format d'ItemsData), numéro et nom du PNJ. gen_items.py le lit
-- pour les objets sans source. Règles, pour ne rien inventer :
--   quête : la récompense d'une quête que le jeu a encore ;
--   vendeur : le premier vendeur connu ;
--   butin : seulement s'il a été vu par des joueurs sur Forever (enregistrements de forever-db) ; trois monstres au
--   plus : celui où il a été vu le plus ; davantage : butin dans le monde (« w »).
-- Les butins connus seulement des bases de serveurs Classic (jamais vus sur Forever) sont laissés sans source.
local D = dofile("tools/foreverdb/load.lua")(arg[1])
local f = assert(io.open(arg[2], "rb")); local src = f:read("a"); f:close()
src = src:sub(src:find("ns.ITEMS_DB", 1, true), src:find("ns.ITEMS_NPC", 1, true))
-- carte du jeu -> zone
local area = {}
for _, r in pairs(D.umaa or {}) do if r[1] and r[3] and r[3] > 0 and not area[r[1]] then area[r[1]] = r[3] end end
local function zoneOf(npc)
  local best, n
  for ui, pts in pairs(D.spm["c" .. npc] or {}) do if area[ui] and (not n or #pts > n) then best, n = area[ui], #pts end end
  return best or 0
end
-- Objets déjà repris lors d'un passage précédent : ils restent candidats (leur source est dans ItemsData.lua)
local before = {}
local fb = io.open("tools/foreverdb/item_sources.tsv", "rb")
if fb then for line in fb:lines() do local id = line:match("^(%d+)\t") if id then before[tonumber(id)] = true end end fb:close() end
local rows, count = {}, {}
for id, row in src:gmatch('%[(%d+)%] = "([^"]*)"') do
  id = tonumber(id)
  if row:sub(-1) == "|" or row:sub(-2) == "|w" or before[id] then
    local s, npc, kind
    local q = D.rew[id] and D.rew[id][1]
    if q and D.quest[q] and not D.qgone[q] and not D.qnoclient[q] then s, kind = "q:0:" .. q, "quête"
    elseif D.vend[id] and D.npc[D.vend[id][1]] then npc = D.vend[id][1]; s, kind = "v:" .. zoneOf(npc) .. ":" .. npc, "vendeur"
    elseif D.drop[id] then
      local d, bn, bs = D.drop[id], nil, 0
      for i = 1, #d - 1, 2 do
        local sn = D.seen["c" .. d[i]]
        local c = sn and sn[id] and sn[id][1] or 0
        if c > bs then bn, bs = d[i], c end
      end
      if bn and #d / 2 <= 3 and D.npc[bn] then npc = bn; s, kind = "d:" .. zoneOf(bn) .. ":" .. bn .. ":0", "butin"
      elseif bn then s, kind = "w", "monde" end
    end
    if s then
      count[kind] = (count[kind] or 0) + 1
      rows[#rows + 1] = { id, s, npc or 0, npc and D.npc[npc][1] or "" }
    end
  end
end
table.sort(rows, function(a, b) return a[1] < b[1] end)
local out = assert(io.open("tools/foreverdb/item_sources.tsv", "wb"))
out:write("# forever-db " .. tostring(D.meta.build) .. " (GPL-3.0) : objet, source, PNJ, nom du PNJ. Généré par gen_item_sources.lua.\n")
for _, r in ipairs(rows) do out:write(table.concat(r, "\t"), "\n") end
out:close()
for k, v in pairs(count) do print(k, v) end
print("total", #rows)
