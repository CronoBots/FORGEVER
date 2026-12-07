-- Explications des talents : autant de textes que de rangs max pour chaque arbre, et aucune explication
-- quand l'arbre du jeu ne correspond pas exactement (rangs max dans l'ordre)
local ns = {}
local f = assert(loadfile("WowForeverOptimizer/TalentBuildsData.lua"))
f("WowForeverOptimizer", ns)
local ok = true
for cls, trees in pairs(ns.TALENT_WHY) do
  for ti, list in ipairs(trees) do
    local sig = ns.TALENT_WHY_MAX[cls] and ns.TALENT_WHY_MAX[cls][ti]
    if not sig or #sig ~= #list then ok = false; print("ÉCHEC " .. cls .. " arbre " .. ti .. " : " .. #list .. " textes / " .. tostring(sig and #sig)) end
    for _, t in ipairs(list) do if t:find("|", 1, true) or #t < 10 then ok = false; print("ÉCHEC texte " .. cls .. " : " .. t) end end
  end
end
print(ok and "OK  textes et rangs max alignés (9 classes)" or "ÉCHEC talent_why")
if not ok then print("LUA ERROR") end
