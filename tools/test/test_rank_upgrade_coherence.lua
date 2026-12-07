-- Rang et améliorations d'accord : une amélioration proposée n'est jamais moins bien classée que la pièce portée
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local bad, n = 0, 0
local eq = ns:Equipped().links
for _, x in ipairs(ns:AllUpgrades()) do
  local link = "wfo:" .. x.d.id
  local gk = ns:RankGroupKey(link)
  local r = ns:SlotRank(link)
  -- Pire rang porté dans le même groupe (anneaux, bijoux : la moins bonne des deux)
  local worst
  for _, l in pairs(eq) do
    if ns:RankGroupKey(l) == gk then local wr = ns:SlotRank(l); if wr and (not worst or wr > worst) then worst = wr end end
  end
  if r and worst then
    n = n + 1
    if r > worst then bad = bad + 1; if bad <= 5 then print("  ", x.d.id, gk, "rang", r, "porté", worst) end end
  end
end
check(string.format("améliorations mieux classées que la pièce portée (%d vérifiées, %d en désaccord)", n, bad), n > 0 and bad == 0)
if fails > 0 then os.exit(1) end
