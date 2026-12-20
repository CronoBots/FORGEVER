-- Objets sans source que forever.warcraftdb.com voit tomber de 5 à 8 créatures de donjons différents : butin du monde.
dofile("tools/test/test_drakotan.lua")
local ids = { 10145, 10153, 10226, 10255, 10364, 10391, 15220, 15239, 15256 }
for _, id in ipairs(ids) do
  local row = ns.ITEMS_DB[id]
  assert(row, "objet absent " .. id)
  assert(row:match("|w$"), "butin du monde attendu pour " .. id .. " : " .. row)
end
-- Un objet vu une seule fois sur un boss reste sans source
assert(ns.ITEMS_DB[10152]:match("|$"), "10152 doit rester sans source")
print("OK test_butin_monde_warcraftdb")
