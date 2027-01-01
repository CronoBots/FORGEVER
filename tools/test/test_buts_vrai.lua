-- Objectifs d'enchantement avec les vraies fonctions de l'addon (aucune remplacée) : un chasseur 60 équipé. Les autres
-- tests remplacent ns:EnchantAdvice et ses voisines ; ici, si la forme qu'elles rendent change, on le voit.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
local CALLS = 0
do local real = ns.EnchantAdvice; ns.EnchantAdvice = function(...) CALLS = CALLS + 1; return real(...) end end

local todo = G.enchTodo()
check("des enchantements restent à poser sur ce personnage", #todo >= 3, #todo)
local n, full = G.followMany("ench", todo, true)
check("tous suivis", n == #todo and full == 0 and G.hasAll("ench", todo), n)
local bad, arcanum, counted
for _, g in ipairs(G.list()) do
  local o = G.steps(g)
  if not (ns.isStr(o.title) and o.title:find(" · ", 1, true) and ns.isStr(o.icon) or ns.isNum(o.icon)) then bad = "titre ou icône : " .. tostring(o.title) end
  if #o.steps < 1 or o.done then bad = "étapes : " .. tostring(o.title) end
  for i, s in ipairs(o.steps) do
    if not (ns.isStr(s.text) and s.text ~= "") then bad = "texte vide : " .. tostring(o.title) end
    if s.need then counted = true; if not (ns.isNum(s.cur) and s.cur <= s.need and s.need >= 1) then bad = "compte : " .. tostring(s.text) end end
    if s.text:find("dans la liste", 1, true) then arcanum = s.text end
    if s.text:find("|c", 1, true) then bad = "code de couleur dans : " .. s.text end
  end
  if not o.now then bad = "pas d'étape en cours : " .. tostring(o.title) end
end
check("chaque objectif a un titre, une icône, des étapes lisibles et une étape en cours", bad == nil, bad)
check("les matières sont comptées", counted == true)
check("arcanum : plus de « listé ci-dessous » (les matières sont au-dessus)", arcanum == nil, arcanum)
-- Une relecture : le conseil complet n'est calculé qu'une fois pour tous les objectifs
G.refresh() -- (la première redessine le bloc)
CALLS = 0
G.refresh()
check("relecture : le conseil d'enchantement est calculé une seule fois pour " .. #todo .. " objectifs", CALLS == 1, CALLS)
check("tout retirer", G.followMany("ench", todo, false) == #todo)

if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS, VRAIES FONCTIONS : OK")
