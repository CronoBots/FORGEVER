dofile("tools/test/test_drakotan.lua")
ns:LogError("Interface/AddOns/FORGEVER/Mana.lua:42: attempt to compare secret number")
ns:LogError("Interface/AddOns/FORGEVER/Mana.lua:42: attempt to compare secret number")
for m, e in pairs(ns.db.errLog) do print(m, e.n) end
local e = ns.db.errLog["Mana.lua:42: attempt to compare secret number"]
assert(e and e.n == 2, "ÉCHEC la même erreur deux fois : une seule ligne, comptée 2")
print("OK journal des erreurs")
