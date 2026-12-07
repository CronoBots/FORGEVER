-- Page Équipement : étoile sur les pièces au meilleur, comme la fiche du personnage du jeu
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ShowHub("gear")
local a = WFOHubFrame.armory
local n, same = 0, true
for slot, b in pairs(a.slots) do
  local link = ns:Equipped().links[slot]
  local r = link and ns:SlotRank(link)
  if b.star:IsShown() then n = n + 1 end
  if r == 1 and ns.SLOT_NAMES[slot] and not b.star:IsShown() then same = false; print("  sans étoile", slot) end
end
print("étoiles :", n, a.summary._text)
check("les pièces 1res de leur emplacement ont l'étoile", same)
check("résumé : nombre au meilleur", n == 0 or tostring(a.summary._text):find("au meilleur") ~= nil)
if fails > 0 then os.exit(1) end
