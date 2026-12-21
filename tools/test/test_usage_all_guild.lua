-- Addon complet : la guilde ouvre son propre menu (sans lien vers « Mon personnage » : deux boutons séparés sur la
-- minimap), barres d'outils sans débordement ni erreur
dofile("tools/test/test_drakotan.lua")
ns:ShowHub("guild")
local f = WFOHubFrame
assert(f.navGuild, "menu de la guilde dans l'addon complet")
-- (21/12/2026 : un seul menu, par sujet ; la guilde est l'un d'eux)
assert(f.navButtons["g:overview"] and f.navButtons.home and f.navButtons.recipes, "menu unique, par sujet")
for _, t in ipairs({ "g:overview", "g:members", "g:classes", "g:me", "g:events", "g:att", "g:gear", "g:crafts", "g:cds", "g:bank" }) do
  ns:ShowHub(t)
  assert(f.page == "guild", t)
  assert(not tostring(f.free._text or ""):find("pas pu s'afficher"), t .. " : erreur " .. tostring(f.free._text))
end
ns:ShowHub("g:classes"); ns:ShowHub("g:bank")
for i, b in pairs(f.toolButtons) do if b._shown then assert(not tostring(b.text._text):find("Rôle"), "bouton Rôle resté sur la banque") end end
ns:ShowHub("home")
assert(not f.navGuild and f.navButtons.upgrades and f.navButtons["g:overview"], "retour côté personnage, le même menu")
print("OK guilde dans l'addon complet")
