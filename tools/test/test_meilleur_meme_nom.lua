-- Infobulle, ligne « Meilleur : » : quand le meilleur objet porte le même nom que l'objet survolé (pièce d'artisanat et
-- pièce du palier de raid, capture du 25/12/2026), sa provenance est dite pour les distinguer.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
check("les deux objets ont le même nom dans les données", ns.ITEMS_NAME[273902] ~= nil and ns.ITEMS_NAME[273902] == ns.ITEMS_NAME[280897])
local src = io.open("FORGEVER/Tooltip.lua"):read("a")
check("la ligne « Meilleur » compare les noms et ajoute la provenance", src:find("mine == theirs", 1, true) ~= nil and src:find("ns.SourceText, ns, ns.DBItem(best.id)", 1, true) ~= nil)
local okS, s = pcall(ns.SourceText, ns, ns.DBItem(280897))
check("la provenance de la pièce de raid se lit", okS and ns.isStr(s) and s ~= "", s)
print("  provenance :", s)
if fails > 0 then error(fails .. " échec(s)") end
