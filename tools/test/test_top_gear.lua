-- Top équipement : 5 meilleurs objets par emplacement, rangs identiques à l'infobulle, page affichée sans erreur
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local key = ns:GetProfileKey()
local top = ns:SlotTop(5, key)
check("des emplacements classés", #top >= 12)
local maxN, coherent, sorted, ring = 0, true, true, nil
for _, g in ipairs(top) do
  if #g.items > maxN then maxN = #g.items end
  for i, x in ipairs(g.items) do
    local r = ns:SlotRank("wfo:" .. x.id, key)
    if r ~= x.rank then coherent = false; print("  écart", g.key, x.id, r, x.rank) end
    if i > 1 and x.score > g.items[i - 1].score + 1e-6 then sorted = false end
  end
  if g.key == "finger" then ring = g end
end
check("5 objets au plus par emplacement", maxN == 5)
check("rang = rang de l'infobulle", coherent)
check("du meilleur au moins bon", sorted)
check("anneaux : les deux premiers sont 1ers (paire)", ring and ring.items[1].rank == 1 and ring.items[2].rank == 1 and ring.items[2].pair)
local other = ns:ClassProfileKeys()[1] ~= key and ns:ClassProfileKeys()[1] or ns:ClassProfileKeys()[2]
check("autre spé de la classe", other and #ns:SlotTop(5, other) > 0)
ns:ShowHub("upgrades"); WFOHubFrame.upView = "top"; ns:ShowHub("upgrades")
local n, heads = 0, 0
for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown then if r.isHead then heads = heads + 1 else n = n + 1 end end end
print("page top : titre=" .. tostring(WFOHubFrame.pageTitle._text) .. ", lignes=" .. n .. ", sections=" .. heads)
check("page « Top équipement » : titre, sections et 5 objets par section", WFOHubFrame.pageTitle._text == "BiS par emplacement" and heads >= 12 and n >= heads * 4)
if fails > 0 then os.exit(1) end
