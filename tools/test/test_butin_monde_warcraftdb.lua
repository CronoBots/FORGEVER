-- Objets sans source que forever.warcraftdb.com voit tomber de 5 à 8 créatures de donjons différents : butin du monde.
dofile("tools/test/test_drakotan.lua")
local ids = { 10145, 10153, 10226, 10255, 10364, 10391, 15220, 15239, 15256 }
for _, id in ipairs(ids) do
  local row = ns.ITEMS_DB[id]
  assert(row, "objet absent " .. id)
  assert(row:match("|w$"), "butin du monde attendu pour " .. id .. " : " .. row)
end
-- « World Drop » chez WoWSims Forever (22/12/2026) : butin du monde aussi, jamais une source vide « d:0:0:0 »
assert(ns.ITEMS_DB[10152]:match("|w$"), "10152 : butin du monde")
for id, row in pairs(ns.ITEMS_DB) do assert(type(row) ~= "string" or not row:find("|d:0:0:%d+$"), id .. " : source vide") end
print("OK test_butin_monde_warcraftdb")
