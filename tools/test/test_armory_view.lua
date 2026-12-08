-- Page Équipement : une seule vue (la vue armurerie large est retirée) : personnage en entier dans le cadre de
-- 350 px, panneau de détail de la pièce choisie à droite
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns.db.armoryView = true -- ancien réglage : sans effet
ns:ShowHub("gear")
local hub = WFOHubFrame
local a = hub.armory
check("cadre de 420 px : pièces écartées du personnage, qui garde une zone de 342 px (entier dans le cadre)",
  ns._ARMORY_W == 420 and ns._ARMORY_MODEL_W == 342)
check("panneau de détail affiché", hub.detail:IsShown())
local noLabels = true
for _, b in pairs(a.slots) do if rawget(b, "lbl") or rawget(b, "lbl2") then noLabels = false end end
check("plus de noms de pièces autour du personnage (vue large retirée)", noLabels)
check("texte de la page sans « vue armurerie »", not hub.pageSub:GetText():find("armurerie", 1, true))
-- Clic sur une pièce : son détail ; nouveau clic : la pièce reste affichée
a.slots[1]._scripts.OnClick(a.slots[1], "LeftButton")
check("clic : détail de la pièce", hub.selKey == "slot:1" and hub.detail:IsShown())
a.slots[1]._scripts.OnClick(a.slots[1], "LeftButton")
check("nouveau clic sur la même pièce : toujours son détail (pas d'autre vue)", hub.selKey == "slot:1" and hub.detail:IsShown())
-- Détail d'une pièce sans enchantement et sans rien d'utile à y poser : pas de « bonus »
local function detailText()
  local t = {}
  for _, l in ipairs(hub.detail.lines) do if l.v:IsShown() then t[#t + 1] = (l.k:GetText() or "") .. " = " .. (l.v:GetText() or "") end end
  return table.concat(t, " | ")
end
local realAdvice = ns.EnchantAdvice
local link3 = GetInventoryItemLink("player", 3)
ns.EnchantAdvice = function() return { { slot = 3, link = link3, status = "none", curId = 0 } } end
a.slots[3]._scripts.OnClick(a.slots[3], "LeftButton")
local d = detailText()
print("  épaules sans enchantement :", d)
check("pièce sans enchantement : pas de « Bonus appliqué » ni de « meilleur que tu puisses avoir »",
  hub.selKey == "slot:3" and not d:find("Bonus appliqué", 1, true) and not d:find("puisses avoir", 1, true))
ns.EnchantAdvice = function() return { { slot = 3, link = link3, status = "ok", curId = 999 } } end
ns:ShowHub("gear")
check("bonus réellement posé (inconnu de la base) : « Bonus appliqué »", detailText():find("Bonus appliqué", 1, true) ~= nil)
ns.EnchantAdvice = realAdvice
FireEvent("PLAYER_LOGIN"); RunTimers()
check("ancien réglage de la vue large effacé à la connexion", ns.db.armoryView == nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("ÉQUIPEMENT OK") end
