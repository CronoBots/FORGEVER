-- Spé : bien en vue (bouton de l'en-tête, ligne du Tableau de bord), menu « Automatique » + spés de la classe,
-- choix manuel qui tient tant que les talents ne changent pas d'arbre, rappel des variantes, Fureur selon l'arme
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Arbre actuel du chasseur dans un C_Traits simulé
local F = dofile("tools/test/fixture_trees_live.lua").HUNTER -- arbre actuel (après la refonte des talents)
local N, list = {}, {}
for _, n in ipairs(F.nodes) do
  local id, max, spell, spec, row, col, name = n[1], n[2], n[3], n[4], n[5], n[6], n[7]
  N[id] = { ID = id, posX = (spec - 1) * 3600 + (col - 1) * 600, posY = (row - 1) * 600, maxRanks = max, activeRank = 0,
    entryIDs = { id }, visibleEdges = {}, conditionIDs = F.gates[id] and { id } or {}, _spell = spell, _name = name }
  list[#list + 1] = id
end
for _, ed in ipairs(F.edges) do table.insert(N[ed[1]].visibleEdges, { targetNode = ed[2] }) end
table.sort(list)
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
  GetConfigInfo = function() return { treeIDs = { 1091 } } end,
  GetTreeNodes = function() return list end,
  GetNodeInfo = function(_, i) return N[i] end,
  GetEntryInfo = function(_, e) return { definitionID = e } end,
  GetDefinitionInfo = function(d) return { spellID = N[d]._spell, overrideName = N[d]._name } end,
  GetConditionInfo = function(_, c) return { spentAmountRequired = F.gates[c] } end,
  GetTreeCurrencyInfo = function() return { { quantity = 0, spent = 51 } } end,
}
local function learn(target) for _, n in pairs(N) do n.activeRank = 0 end; for e, r in pairs(target) do N[e.index].activeRank = r end end
local function find(key) for _, b in ipairs(ns:ClassBuilds()) do if b.key == key then return b end end end
local function talentsChanged() ns:InvalidateCaches("profil") end

-- Talents de Drakotan : Maîtrise des bêtes 31/20/0
local trees = ns:TalentTrees()
learn(ns:BuildTarget(find("bm-group"), trees))
talentsChanged()

-- 1) État de la spé
local st = ns:SpecState()
check("spé détectée d'après les talents : Maîtrise des bêtes (31/20/0), automatique",
  st.key == "HUNTER_BM" and st.auto and st.split == "31/20/0" and st.short == "Maîtrise des bêtes")

-- 2) Plus de spé dans la barre du haut (21/12/2026), ni sur l'accueil (01/01/2027) : elle se change sous ton nom, page Équipement
ns:ShowHub("gear")
local hub = WFOHubFrame
local sb = hub.armory.spec
check("barre du haut : pas de spé ; Équipement : sa ligne se clique", not hub.specButton:IsShown() and sb ~= nil)
check("une petite flèche dit que ça se choisit", sb.text:GetText():find("▼$") ~= nil)
check("premier onglet : le nom du personnage", hub.tabButtons.home.text:GetText() == "DRAKOTAN", hub.tabButtons.home.text:GetText())
GameTooltip._lines = {}
local tipLines = {}
local oldAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t) tipLines[#tipLines + 1] = t end
sb:GetScript("OnEnter")(sb)
GameTooltip.AddLine = oldAdd
local tip = table.concat(tipLines, " | ")
print("  infobulle :", tip)
check("infobulle : d'où vient la spé, à quoi elle sert, comment la changer", tip:find("d'après tes talents (31/20/0)", 1, true) ~= nil
  and tip:find("statistiques, de l'équipement et des talents", 1, true) ~= nil and tip:find("Clic : changer de spé", 1, true) ~= nil)

-- 3) Équipement : la spé sous ton nom ; un clic la change
local function heroSpec() ns:ShowHub("gear"); return WFOHubFrame.armory.spec.text:GetText() or "" end
check("Équipement : « Maîtrise des bêtes »", heroSpec():find("Maîtrise des bêtes", 1, true) ~= nil, heroSpec())
ns:OpenSpecMenu(sb)
local m = ns._specMenu
check("clic : menu des spés ouvert sous le bouton", m and m:IsShown() and m.anchor == sb)

-- 4) Menu : « Automatique » coché en tête, puis les spés de la classe, variantes comprises
local entries = ns:SpecChoices()
local labels = {}
for _, e in ipairs(entries) do labels[#labels + 1] = e.label end
print("  menu :", table.concat(labels, " / "))
check("« Automatique » en tête, coché", entries[1].key == "AUTO" and entries[1].checked)
check("spés et variantes de la classe : 5 choix après « Automatique »", #entries == 6 and labels[2] == "Maîtrise des bêtes" and labels[6] == "Survie (mêlée)")
local mine = {}
for _, e in ipairs(entries) do if e.mine then mine[#mine + 1] = e.key end end
check("« tes talents » : seulement l'arbre où sont tes points", table.concat(mine, ",") == "HUNTER_BM")
check("séparation entre les arbres", entries[3].gap and entries[4].gap and not entries[5].gap and not entries[6].gap)
local row1 = m.rows[1]
print("  ligne Automatique :", row1.sub:GetText())
check("ligne « Automatique » : « D'après tes talents (31/20/0) : Maîtrise des bêtes »", row1.sub:GetText() == "D'après tes talents (31/20/0) : Maîtrise des bêtes")
check("coche sur « Automatique » seulement", row1.check:GetText() == "✓" and m.rows[2].check:GetText() == "")

-- Page Équipement : l'objectif est déjà en haut de la page, le menu ne montre que les spés
local function shownRows() local n = 0; for _, r in ipairs(m.rows) do if r:IsShown() then n = n + 1 end end return n end
check("en-tête : spés et objectif", shownRows() == 9, shownRows())
m:Hide(); ns:ShowHub("gear"); local gs = WFOHubFrame.armory.spec; gs:GetScript("OnClick")(gs)
check("page Équipement : les spés seules", m:IsShown() and shownRows() == 6 and m.title:GetText() == "Ta spécialisation", shownRows())
m:Hide(); ns:ShowHub("home"); sb:GetScript("OnClick")(sb)

-- 5) Choix d'une spé d'un autre arbre : elle tient (avant : retirée aussitôt)
SCREEN = {}
m.rows[6]:GetScript("OnClick")(m.rows[6])
check("menu refermé après le choix", not m:IsShown())
st = ns:SpecState()
check("spé choisie : Survie (mêlée), plus automatique", st.key == "HUNTER_SV_MELEE" and not st.auto)
check("message dans la discussion", SCREEN[1] and SCREEN[1]:find("Spé choisie : Chasseur – Survie (mêlée)", 1, true) ~= nil)
check("Équipement : « Survie (mêlée) »", heroSpec():find("Survie (mêlée)", 1, true) ~= nil, heroSpec())
talentsChanged()
check("le choix tient après une mise à jour des talents (mêmes points)", ns:GetProfileKey() == "HUNTER_SV_MELEE")
check("Équipement : la spé choisie", heroSpec():find("Survie (mêlée)", 1, true) ~= nil, heroSpec())

-- 6) Talents passés dans un autre arbre depuis le choix : retour à l'automatique, avec un message
SCREEN = {}
learn(ns:BuildTarget(find("mm-group"), ns:TalentTrees()))
talentsChanged()
check("talents en Précision : choix retiré, spé automatique « Précision »", ns:GetProfileKey() == "HUNTER_MM" and not ns:HasOverride())
check("message : talents changés d'arbre", SCREEN[1] and SCREEN[1]:find("Tes talents ont changé d'arbre", 1, true) ~= nil)

-- 7) Retour à « Automatique » depuis le menu
learn(ns:BuildTarget(find("bm-group"), ns:TalentTrees()))
talentsChanged()
ns:PickSpec("HUNTER_SV")
ns:PickSpec("AUTO")
check("« Automatique » : spé de nouveau d'après les talents", ns:GetProfileKey() == "HUNTER_BM" and not ns:HasOverride())

-- 8) Arbre qui se joue de plusieurs façons : rappel une fois
local sv
for _, b in ipairs(ns:ClassBuilds()) do if b.key:match("^sv%-") then sv = b; break end end
learn(ns:BuildTarget(sv, ns:TalentTrees()))
talentsChanged()
SCREEN = {}
ns:SpecVariantHint()
print("  rappel :", SCREEN[1])
check("Survie : rappel des autres façons de la jouer", ns:GetProfileKey() == "HUNTER_SV" and SCREEN[1]
  and SCREEN[1]:find("« Survie (alternance mêlée / distance) » ou « Survie (mêlée) »", 1, true) ~= nil)
SCREEN = {}
ns:SpecVariantHint()
check("rappel une seule fois", #SCREEN == 0)
learn(ns:BuildTarget(find("bm-group"), ns:TalentTrees()))
talentsChanged()
SCREEN = {}
ns:SpecVariantHint()
check("Maîtrise des bêtes (une seule façon) : pas de rappel", #SCREEN == 0)

-- 9) Guerrier Fureur : deux mains ou deux armes d'après l'arme portée
PLAYER.class = "WARRIOR"
ns.TraitTrees = function() return { { tab = 1, spent = 5 }, { tab = 2, spent = 31 }, { tab = 3, spent = 0 } } end
EQUIPPED[16] = LINK(19364); INSTANT[19364] = "INVTYPE_2HWEAPON"
talentsChanged()
check("Fureur + arme à deux mains : « Fureur (deux mains) »", ns:GetProfileKey() == "WARRIOR_FURY_2H")
st = ns:SpecState()
check("spé automatique, d'après l'arme", st.auto and st.byWeapon)
EQUIPPED[16] = LINK(19019); INSTANT[19019] = "INVTYPE_WEAPON"
check("arme changée : détectée", ns:WeaponStyleChanged() == true)
FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); RunTimers()
check("Fureur + arme à une main : « Fureur (2 armes) »", ns:GetProfileKey() == "WARRIOR_FURY")
ns:ShowHub("home")
check("Accueil : « Fureur (2 armes) »", heroSpec():find("Fureur (2 armes)", 1, true) ~= nil, heroSpec())
ns:PickSpec("WARRIOR_FURY_2H")
EQUIPPED[16] = LINK(19019)
check("choix manuel : l'arme ne change plus la spé", not ns:WeaponStyleChanged() or ns:GetProfileKey() == "WARRIOR_FURY_2H")
FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); RunTimers()
check("choix manuel gardé après un changement d'arme", ns:GetProfileKey() == "WARRIOR_FURY_2H")
ns:PickSpec("AUTO")
ns.TraitTrees = function() return { { tab = 1, spent = 31 }, { tab = 2, spent = 20 }, { tab = 3, spent = 0 } } end
talentsChanged()
check("Armes : l'arme ne change rien", ns:GetProfileKey() == "WARRIOR_ARMS" and not ns:WeaponStyleChanged())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("SPÉ OK") end
