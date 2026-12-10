-- Banque de tes personnages rangée par type d'objet (demandé le 09/12/2026) : tous les onglets réunis, un même objet
-- dans une seule case (total de ses piles), groupes Équipement, Consommables, Composants… ; vue par défaut de
-- Sacs et banque › Banque, « Comme en jeu » garde le quadrillage des onglets, « Liste » range aussi par type
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Objets de test : classe (Enum.ItemClass), emplacement, nom, qualité
local ITEMS = {
  [13404] = { 4, "INVTYPE_HEAD", "Masque de la Main", 3 },
  [15411] = { 4, "INVTYPE_NECK", "Marque de feu", 3 },
  [13444] = { 0, "", "Potion de mana majeure", 1 },
  [12359] = { 7, "", "Barre de thorium", 1 },
  [14047] = { 7, "", "Étoffe runique", 1 },
  [7005] = { 15, "", "Couteau à dépecer", 1 },
}
C_Item.GetItemInfoInstant = function(id)
  local t = ITEMS[tonumber(id)]
  if not t then return nil end
  return tonumber(id), "Type", "Sous-type " .. t[1], t[2], 134400, t[1], 0
end
GetItemInfoInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfo = function(id)
  local t = ITEMS[tonumber(id)]
  if t then return t[3], "item:" .. id, t[4] end
end
GetItemInfo = C_Item.GetItemInfo

-- Deux onglets : la potion dans les deux (5 + 3), l'onglet 2 sans icône choisie (point d'interrogation du jeu)
local r = ns:MyInventory()
r.bankLayout = {
  { name = "Onglet 1", size = 28, slots = { [1] = "13444:5", [2] = "12359:20", [4] = "13404:1", [9] = "7005:1" } },
  { name = "Onglet 2", icon = 134400, size = 28, slots = { [3] = "13444:3", [5] = "14047:12", [6] = "15411:1" } },
}
r.bankT, r.bankSize, r.bankFree = time(), 56, 49

local groups = ns.BankByType(r.bankLayout, "")
local labels = {}
for i, g in ipairs(groups) do labels[i] = g.label end
check("groupes dans l'ordre : Équipement, Consommables, Composants, Divers",
  table.concat(labels, ", ") == "Équipement, Consommables, Composants, Divers")
local potion = groups[2] and groups[2].items[1]
check("potion des deux onglets réunie : 8 en 2 piles", potion and potion.id == 13444 and potion.n == 8 and potion.stacks == 2)
check("équipement rangé par emplacement (tête avant cou)", groups[1].items[1].id == 13404 and groups[1].items[2].id == 15411)
check("composants par nom (barre avant étoffe)", groups[3].items[1].id == 12359 and groups[3].items[2].id == 14047)
local found = ns.BankByType(r.bankLayout, ns.Fold("thorium"))
check("recherche : seulement les objets trouvés", #found == 1 and found[1].label == "Composants" and #found[1].items == 1)

-- Page Sacs et banque › Banque : « Par type » par défaut
ns:ShowHub("bags")
WFOHubFrame.bagView = "type"
ns:ShowHub("bags")
local tg = rawget(WFOHubFrame, "typeGrid")
local shownHeads, shownCells = {}, 0
if tg then
  for _, h in ipairs(tg.heads) do if h._shown then shownHeads[#shownHeads + 1] = h.label._text end end
  for _, c in ipairs(tg.cells) do if c._shown then shownCells = shownCells + 1 end end
end
check("vue par type : 4 titres de groupe et 6 cases", #shownHeads == 4 and shownHeads[1] == "Équipement" and shownCells == 6)
local names = {}
WFOHubFrame.toolButtons[2]._scripts.OnClick(WFOHubFrame.toolButtons[2])
for _, b in ipairs(WFOChoiceMenu.items) do if b._shown then names[#names + 1] = b.t._text end end
WFOChoiceMenu:Hide()
check("liste « Rangement » : Par type, Comme en jeu, Liste", WFOHubFrame.toolButtons[2].text._text == "Rangement : par type" and table.concat(names, " | ") == "Par type | Comme en jeu | Liste")

-- « Comme en jeu » : le quadrillage des onglets ; l'onglet sans icône montre un sac, pas le point d'interrogation
-- (textures retenues pour voir l'icône des onglets)
rawset(getmetatable(UIParent), "SetTexture", function(self, t) rawset(self, "_tex", t); return self end)
WFOHubFrame.bagView = "grid"
ns:ShowHub("bags")
local tab2 = WFOHubFrame.bankGrid and WFOHubFrame.bankGrid.tabs[2]
check("comme en jeu : vue par type cachée, quadrillage montré", not tg._shown and WFOHubFrame.bankGrid._shown)
check("onglet sans icône : un sac à la place du point d'interrogation", tab2 and tostring(rawget(tab2.icon, "_tex")):find("Bag", 1, true) ~= nil)

-- « Liste » : rangée par type aussi
ns.db.pbLayout = "list"
WFOHubFrame.bagView = "list"
ns:ShowHub("bags")
local heads = {}
for _, row in ipairs(WFOHubFrame.rows) do if row._shown and row.isHead and row.data then heads[#heads + 1] = row.data.header end end
check("liste : titres par type", heads[1] == "Équipement" and heads[2] == "Consommables")
ns.db.pbLayout = nil

-- Autre page : la vue par type disparaît
ns:ShowHub("talents")
check("autre page : vue par type cachée", not tg._shown)

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") else print("OK banque rangée par type") end
