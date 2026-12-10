-- Page Équipement : une seule vue (la vue armurerie large est retirée) : personnage en entier dans le cadre,
-- panneau de détail à droite aligné en haut sur le cadre, sous le filet du titre ; sans pièce choisie, le
-- panneau résume l'équipement (enchantements qui manquent, plus grosses améliorations)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns.db.armoryView = true -- ancien réglage : sans effet
ns:ShowHub("gear")
local hub = WFOHubFrame
local a = hub.armory
check("cadre sur toute la largeur à gauche du panneau (562 px, fenêtre de 1120 px) : pièces écartées, personnage dans 342 px (entier)",
  ns._ARMORY_W == 562 and ns._ARMORY_MODEL_W == 342)
check("panneau de détail affiché", hub.detail:IsShown())
-- Ancrages du panneau de détail et du cadre
local pts = {}
rawset(hub.detail, "ClearAllPoints", function(self) pts.detail = {} return self end)
rawset(hub.detail, "SetPoint", function(self, p, rel, rp, x, y) pts.detail[p] = y return self end)
rawset(a, "ClearAllPoints", function(self) pts.armory = {} return self end)
rawset(a, "SetPoint", function(self, p, rel, rp, x, y) pts.armory[p] = y return self end)
ns:ShowHub("gear")
print("  haut du cadre :", pts.armory.TOPLEFT, " haut du panneau :", pts.detail.TOPRIGHT)
check("haut du panneau de détail aligné sur le haut du cadre", pts.detail.TOPRIGHT ~= nil and pts.detail.TOPRIGHT == pts.armory.TOPLEFT)
check("filet sous le titre, au-dessus du cadre", hub.toolLine:IsShown() and pts.armory.TOPLEFT < -53)
-- Sans pièce choisie : résumé de l'équipement
local function lineKeys()
  local t = {}
  for _, l in ipairs(hub.detail.lines) do if l.k:IsShown() then t[#t + 1] = l.k:GetText() end end
  return table.concat(t, " / ")
end
print("  résumé :", hub.detail.name:GetText(), "·", lineKeys())
check("sans pièce choisie : résumé « Ton équipement » au lieu d'un panneau vide", type(hub.selKey) ~= "string"
  and hub.detail.name:GetText() == "Ton équipement" and not hub.detail.empty:IsShown())
check("résumé : « À enchanter », « Tes ensembles » puis « Plus grosses améliorations »", lineKeys() == "À enchanter / Tes ensembles / Plus grosses améliorations")
check("boutons du résumé : « Voir les BiS » et « Équiper le meilleur »",
  hub.detail.primary:IsShown() and hub.detail.primary.text:GetText() == "Voir les BiS"
  and hub.detail.secondary.text:GetText() == "Équiper le meilleur")
-- Améliorations : une ligne par objet (deux bagues visées par le même objet : une seule ligne)
local realBest = ns.BestInGame
ns.BestInGame = function() return {
  { group = { key = "ring", slots = { 11, 12 } }, list = { { d = { id = 19325 }, pct = 4, gain = 4 } } },
  { group = { key = "head", slots = { 1 } }, list = { { d = { id = 16866 }, pct = 9, gain = 9 } } },
} end
ns:ShowHub("gear")
local ups
for _, l in ipairs(hub.detail.lines) do if l.k:GetText() == "Plus grosses améliorations" then ups = l.v:GetText() end end
print("  améliorations :", ups)
local _, nLines = (ups or ""):gsub("\n", "")
check("améliorations triées (la plus grosse d'abord), une ligne par objet", ups and ups:find("^|cff4dff66%+9 %%") ~= nil and nLines == 1)
ns.BestInGame = realBest
-- Autre page : panneau et filet remis à leur place
ns:ShowHub("upgrades")
check("autre page : panneau de détail et listes à la même hauteur que le cadre",
  pts.detail.TOPRIGHT == pts.armory.TOPLEFT and hub.toolLine:IsShown())
ns:ShowHub("gear")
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
