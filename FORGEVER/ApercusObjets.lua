local ADDON, ns = ...
local P = ns.Preview
if type(P) ~= "function" then return end

-- Aperçus au survol (Apercus.lua) des réglages Équipement, Métiers, Hôtel des ventes, Butin, Sacs et Infobulles qui n'en
-- avaient pas encore. Chaque aperçu reprend ce que l'aide écrit ou dessine vraiment (texte, couleur, image) ; le fichier
-- et la ligne d'où il vient sont notés au-dessus. Un réglage qui ne montre rien (calcul, automatisme) : la ligne qu'il
-- change ailleurs, ou ce qu'il fait, en quelques lignes.
-- G : une ligne du jeu (grise) ; les lignes de l'addon ont leurs couleurs.

local L = function(fr, en) return ns.FrEn(fr, en) end
local function G(t) return "|cff808080" .. t .. "|r" end
local function col(hex, t) return "|cff" .. hex .. t .. "|r" end
local function green(t) return col("40ff40", t) end
local function gold(t) return col("ffd100", t) end
local function soft(t) return col("9a9a9a", t) end
local RARE, EPIC, UNCO, WHITE_Q, POOR = "|cff0070dd", "|cffa335ee", "|cff1eff00", "|cffffffff", "|cff9d9d9d"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COIN_C = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
local I = "Interface\\Icons\\"
local function tex(path, size) return "|T" .. path .. ":" .. size .. ":" .. size .. "|t" end
-- L'icône que le jeu donne à un objet, d'après son numéro (tiré des données de l'addon) ; si le jeu ne répond pas :
-- une icône déjà utilisée ailleurs dans l'addon.
local function itemIcon(id, fallback)
  local ok, t = pcall(function() return C_Item.GetItemIconByID(id) end)
  return ok and t or (I .. fallback)
end
local function clothIcon() return itemIcon(14047, "INV_Fabric_Linen_01") end   -- Etoffe runique
local function clawIcon() return itemIcon(4097, "INV_Misc_MonsterClaw_04") end -- Croc de gorille ébréché
local function furIcon() return itemIcon(4581, "INV_Misc_Pelt_Wolf_01") end    -- Touffe de fourrure fine
local function bowIcon() return itemIcon(18729, "INV_Weapon_Bow_07") end       -- Arc strident (Stratholme)
local function glovesIcon() return itemIcon(16676, "INV_Gauntlets_29") end     -- Gants de bestiaire
local function oreIcon() return itemIcon(10620, "Trade_Mining") end            -- Minerai de thorium
local function herbIcon() return itemIcon(13463, "Trade_Herbalism") end        -- Feuillerêve
local ENCHANT = I .. "Trade_Engraving"                                         -- (Enchants.lua, ENCHANTING_ICON)
-- (ns.MoneyText : « 3 po 40 pa », les pièces en images)
local function money(g, s, c)
  local t = {}
  if g then t[#t + 1] = g .. COIN_G end
  if s then t[#t + 1] = s .. COIN_S end
  if c then t[#t + 1] = c .. COIN_C end
  return table.concat(t, " ")
end

-- Les mêmes personnages que dans Apercus.lua : Drakotan le chasseur, son autre personnage Jin'sora. Les noms d'objets
-- sont ceux des données (ItemsData.lua, NomsEquipementData.lua, NomsObjetsData.lua).
local function helm() return RARE .. L("Heaume de tyrannie", "Crown of Tyranny") .. "|r" end
local function helmLine() return G(L("Tête · Mailles", "Head · Mail")) end
local function stinger() return EPIC .. L("Aiguillon d'Huhuran", "Huhuran's Stinger") .. "|r" end -- (objet 21616, Temple d'Ahn'Qiraj)
local function cloth() return WHITE_Q .. L("Etoffe runique", "Runecloth") .. "|r" end
local function claw() return POOR .. L("Croc de gorille ébréché", "Chipped Gorilla Tooth") .. "|r" end
local function pelt() return POOR .. L("Touffe de fourrure fine", "Patch of Fine Fur") .. "|r" end
local function specBM() return L("Maîtrise des bêtes", "Beast Mastery") end
local function specMM() return L("Précision", "Marksmanship") end
local function specSV() return L("Survie (distance)", "Survival (ranged)") end
-- Le bloc de l'addon dans une infobulle d'objet (Tooltip.lua) : titre bleu, puis la spé, son score, le gain
local TITLE = ns.TIP_BRAND or "|cff33ccffFORGEVER|r"
local function specLine(name, score, right, mine)
  return { (mine == false and "|cffc8c8c8" or "|cffffffff") .. name .. "|r|cff9d9d9d  " .. score .. "|r", right }
end
-- Flèches des sacs (Overlays.lua : « bags-greenarrow », sinon UI-MicroStream-Green ; la même teintée en jaune pour une armure plus légère)
local ARROW = tex("Interface\\Buttons\\UI-MicroStream-Green", 16)
local ARROW_LIGHT = "|TInterface\\Buttons\\UI-MicroStream-Green:16:16:0:0:16:16:0:16:0:16:255:209:0|t" -- (la même, teintée 1, 0.82, 0)
local STAR = tex("Interface\\Common\\FavoritesIcon", 16)

---------------------------------------------------------------------------
-- Équipement
---------------------------------------------------------------------------
-- Overlays.lua, addArrow (l. 23) et UpdateBagArrows (l. 140) : flèche verte en haut à gauche de la case
P("bagArrows", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tl = ARROW }, { icon = bowIcon(), tl = ARROW },
      { icon = glovesIcon() }, { icon = I .. "INV_Potion_54" } },
    caption = L("Flèche verte : la pièce est meilleure que celle que tu portes.", "Green arrow: the piece beats the one you are wearing.") }
end)
-- Overlays.lua l. 33-37 : la même flèche, jaune, pour un type d'armure plus léger que celui de ta classe
P("arrowTiers", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tl = ARROW }, { icon = itemIcon(13404, "INV_Misc_LeatherScrap_03"), tl = ARROW_LIGHT } },
    caption = L("Vert : des mailles, le meilleur type pour un chasseur. Jaune : elle t'améliore, mais c'est du cuir.",
      "Green: mail, the best type for a hunter. Yellow: an upgrade, but it is leather.") }
end)
-- Tooltip.lua l. 190-192 : la ligne bleue de l'infobulle ; la flèche bleue des sacs : Overlays.lua l. 37 et l. 125
P("setArrows", function()
  return { kind = "tip", title = helm(), lines = { helmLine(), TITLE,
    specLine(specBM(), "55.2", col("aaaaaa", L("+0.0 (+0 %)", "+0.0 (+0%)"))),
    { col("59b8ff", L("Mieux pour ton ensemble ", "Better for your set ") .. specMM()), col("59b8ff", L("+4 %", "+4%")) } },
    caption = L("Dans tes sacs, la pièce porte une flèche bleue ; verte et bleue si elle améliore aussi ta spé.",
      "In your bags the piece gets a blue arrow; green and blue when it also improves your spec.") }
end)
-- Core.lua, ns.ProcWeight (l. 1749) : les dégâts de l'effet entrent dans le score que l'infobulle affiche (Tooltip.lua l. 179)
P("scoreEffects", function()
  return { kind = "tip", title = EPIC .. L("Arc de Flèche de feu", "Bow of Searing Arrows") .. "|r", lines = {
    G(L("À distance · Arc", "Ranged · Bow")),
    G(L("Touché : flèche de feu, 18 à 26 dégâts", "On hit: fiery arrow, 18 to 26 damage")),
    TITLE, specLine(specBM(), "31.8", col("00ff00", L("+2.6 (+9 %)", "+2.6 (+9%)"))) },
    caption = L("Les dégâts de la flèche de feu comptent dans ce score. Éteint, seules les caractéristiques comptent.",
      "The fiery arrow's damage counts in this score. Off, only the stats count.") }
end)
-- Overlays.lua, slotMarks (l. 205) et UpdateCharacterSheet (l. 411-438) : étoile en haut à droite de la pièce, case
-- d'enchantement à côté ; couleurs : Enchants.lua l. 314 (vert le meilleur, or il existe mieux, rouge il en manque un)
P("charSheet", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tr = STAR },
      { icon = ENCHANT, border = { 0.30, 0.85, 0.40 } },
      { icon = glovesIcon() }, { icon = ENCHANT, border = { 1, 0.78, 0.20 } },
      { icon = itemIcon(16675, "INV_Boots_Plate_04") }, { icon = ENCHANT, grey = true, dim = true, border = { 0.95, 0.30, 0.30 } } },
    caption = L("Étoile : rien de mieux à obtenir. À côté de chaque pièce, son enchantement : vert le meilleur, or il existe mieux, rouge il en manque un.",
      "Star: nothing better to get. Next to each piece, its enchant: green the best, gold a better one exists, red missing.") }
end)
-- Overlays.lua, dressSlot (l. 292-301) : bord fin de la couleur de la qualité, gain possible en bas (« +3% », vert)
P("charSheetLook", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", border = { 0, 0.44, 0.87 }, bl = col("4dff66", "+3%") },
      { icon = bowIcon(), border = { 0.64, 0.21, 0.93 }, tr = STAR },
      { icon = glovesIcon(), border = { 0.12, 1, 0 }, bl = col("4dff66", "+12%") } },
    caption = L("Le bord prend la couleur de la qualité ; en bas, ce que tu peux encore gagner sur la pièce.",
      "The edge takes the quality colour; at the bottom, what you can still gain on the piece.") }
end)
-- GearScore.lua, ns.GearScoreText (l. 81) ; fiche : Overlays.lua l. 462 ; ensembles : Ensembles.lua l. 951 ;
-- joueur inspecté : ConfortInspecter.lua l. 255-256
P("gearScore", function()
  return { kind = "list", title = gold("Gear Score"), rows = {
    { text = L("iLvl moyen 62.4", "Average iLvl 62.4") .. "  ·  GS " .. col("0070dd", "1840") },
    { text = L("Raid", "Raid") .. " (GS " .. col("a335ee", "1962") .. ") : " .. col("4dff66", L("porté", "equipped")) },
    { text = L("Proche du meilleur : ", "Close to the best: ") .. col("40e060", L("87 %", "87%")) .. "    GS " .. col("0070dd", "1840") } },
    caption = L("Sous ton personnage, à côté de tes ensembles, et sur un joueur que tu inspectes.",
      "Under your character, next to your sets, and on a player you inspect.") }
end)
-- Core.lua, levelWeights (l. 1423) : les poids changent, donc le score et le gain que l'infobulle affiche
P("levelWeights", function()
  return { kind = "tip", title = RARE .. L("Poignets de l'arène", "Arena Bands") .. "|r", lines = {
    G(L("Poignets · Mailles", "Wrist · Mail")), TITLE,
    specLine(specBM(), "12.4", col("00ff00", L("+1.9 (+18 %)", "+1.9 (+18%)"))) },
    caption = L("Au niveau 48, l'Endurance et l'Esprit pèsent plus dans ce score qu'au niveau 60.",
      "At level 48, Stamina and Spirit weigh more in this score than at level 60.") }
end)
-- Ensembles.lua, ns:ShowSetPrompt (l. 702-726) : icône, nom de l'ensemble, « Équipement : N pièces à changer », bouton « Mettre »
P("setPrompt", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Chest_Plate06", text = "|cffffffff" .. specMM() .. "|r", right = gold(L("Mettre", "Equip")) },
    { text = soft(L("Équipement : 5 pièces à changer", "Gear: 5 pieces to swap")) } },
    caption = L("En haut de l'écran quand tu changes de spé ; il s'en va tout seul après 25 secondes.",
      "At the top of the screen when you change spec; it goes away by itself after 25 seconds.") }
end)
-- Ensembles.lua, setBarButton (l. 973) et setBarDraw (l. 1014) : une case par ensemble, coche sur celui porté, puis « + »
P("setBar", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Chest_Plate06", br = tex("Interface\\RaidFrame\\ReadyCheck-Ready", 14) },
      { icon = I .. "INV_Helmet_03" }, { icon = bowIcon() }, { icon = "Interface\\Buttons\\UI-PlusButton-Up" } },
    caption = L("Un clic met l'ensemble ; la coche montre celui que tu portes. « + » enregistre ce que tu portes.",
      "One click equips the set; the tick shows the one you wear. “+” saves what you are wearing.") }
end)
-- Ensembles.lua, ns:WearGearSet (l. 208-211) : mettre l'ensemble d'une autre spé règle les scores sur elle, sans message
P("setSpec", function()
  return { kind = "tip", title = helm(), lines = { helmLine(), TITLE,
    specLine(specMM(), "51.7", col("00ff00", L("+3.1 (+6 %)", "+3.1 (+6%)"))) },
    caption = L("Tu viens de mettre ton ensemble Précision : les scores et les flèches comptent pour Précision.",
      "You just equipped your Marksmanship set: scores and arrows now count for Marksmanship.") }
end)
-- Ensembles.lua, ns:QuickSetAsk (l. 486-509) : le petit menu ouvert par Maj + clic droit
P("setQuick", function()
  return { kind = "list", title = gold(L("Que faire de cette pièce ?", "What to do with this piece?")), rows = {
    { text = col("ff9a40", L("Elle sera liée à toi dès que tu la mets.", "It will be bound to you once you wear it.")) },
    { text = string.format(L("La mettre et la garder dans « %s »", "Wear it and keep it in “%s”"), specMM()) },
    { text = L("Seulement la mettre", "Just wear it") },
    { text = gold(L("La garder, sans la mettre, pour", "Keep it, without wearing it, for")) },
    { icon = I .. "INV_Chest_Plate06", text = specBM() .. "  " .. col("4dff66", L("+4 %", "+4%")) } } }
end)
-- Optimizer.lua l. 555 : le mot à l'écran une fois la pièce mise (ns.N « objet équipé »)
P("autoEquip", function()
  return { kind = "msg", lines = { L("1 objet équipé.", "1 item equipped.") },
    caption = L("Hors combat, dès qu'une pièce déjà liée à toi t'améliore.", "Out of combat, as soon as a piece already bound to you is an upgrade.") }
end)
-- Hub.lua l. 1700-1704 : la ligne grise du détail d'un objet, bloc « Pour ta spé » ; le calcul : Mana.lua, ns:ManaFactor (l. 26)
P("manaAdjust", function()
  return { kind = "list", title = gold(L("Pour ta spé", "For your spec")), rows = {
    { text = green(L("+3 % par rapport à ce que tu portes", "+3% compared to what you wear")) },
    { text = col("9d9d9d", L("Intelligence comptée à 62 %", "Intellect counted at 62%")) },
    { text = col("9d9d9d", L("(20 combats, 25 % finis sous 20 % de mana)", "(20 fights, 25% finished under 20% mana)")) } },
    caption = L("Dans le détail d'un objet. Tu finis rarement à sec : l'Intelligence compte moins pour toi.",
      "In an item's details. You rarely run dry: Intellect counts less for you.") }
end)
-- Comparer.lua, draw (l. 107-178) : deux objets, une ligne par caractéristique (la plus forte en doré), puis le verdict
P("itemCompare", function()
  return { kind = "list", title = gold(L("Comparer", "Compare")), rows = {
    { icon = I .. "INV_Helmet_03", text = helm(), right = soft("iLvl 63") },
    { icon = itemIcon(16677, "INV_Helmet_03"), text = RARE .. L("Coiffe de bestiaire", "Beaststalker's Cap") .. "|r", right = soft(L("porté", "equipped")) },
    { text = soft(L("Score pour ta spé", "Score for your spec")), right = gold("55.2") .. "  ·  49.3" },
    { text = soft(L("Agilité", "Agility")), right = "0  ·  " .. gold("20") },
    { text = soft(L("Endurance", "Stamina")), right = gold("25") .. "  ·  20" },
    { text = gold(L("Pour ta spé :", "For your spec:")) },
    { text = gold(L("Heaume de tyrannie l'emporte (+12 %)", "Crown of Tyranny wins (+12%)")) } } }
end)
-- ConfortBase.lua, durability (l. 918-921) : message rouge au milieu de l'écran, avec le son d'alerte du jeu
P("durability", function()
  return { kind = "msg", lines = { col("ff594d", L("Ton équipement est usé", "Your gear is worn")),
    col("ff594d", L("(durabilité la plus basse : 18 %).", "(lowest durability: 18%).")) } }
end)
-- ConfortInspecter.lua, paint (l. 246-271) : nom, spé, « Proche du meilleur », puis une ligne par pièce
P("inspectGear", function()
  return { kind = "list", title = col("c79c6e", "Brennos"), rows = {
    { text = L("Armes  (d'après son équipement)", "Arms  (from their gear)") },
    { text = L("Proche du meilleur : ", "Close to the best: ") .. col("40e060", L("87 %", "87%")) },
    { text = col("a0a0a0", L("Tête", "Head")) .. "  " .. EPIC .. L("Heaume Coeur-de-lion", "Lionheart Helm") .. "|r", right = gold(L("le meilleur", "the best")) },
    { text = col("a0a0a0", L("Torse", "Chest")) .. "  " .. RARE .. L("Cuirasse de vaillance", "Breastplate of Valor") .. "|r", right = col("40e060", L("91 %", "91%")) },
    { text = col("a0a0a0", L("Mains", "Hands")) .. "  " .. UNCO .. L("Gantelets lourds en mithril", "Heavy Mithril Gauntlet") .. "|r", right = col("ff6b61", L("42 %", "42%")) },
    { text = col("a0a0a0", L("Bijou", "Trinket")), right = G(L("vide", "empty")) } },
    caption = L("À droite de la fenêtre d'inspection du jeu.", "To the right of the game's inspect window.") }
end)

---------------------------------------------------------------------------
-- Hôtel des ventes
---------------------------------------------------------------------------
-- FORGEVER_HV/AHTab.lua : l'onglet « FORGEVER » (l. 2282) et ses vues, VIEWS (l. 82)
P("ahTab", function()
  return { kind = "list", title = gold("FORGEVER"), rows = {
    { text = L("Vendre", "Sell") }, { text = L("Acheter", "Buy") }, { text = L("Bonnes affaires", "Good deals") },
    { text = L("Mes enchères", "My auctions") }, { text = L("Mes achats", "My purchases") } },
    caption = L("Un onglet de plus sous la fenêtre de l'hôtel des ventes, avec ces cinq pages.",
      "One more tab under the auction house window, with these five pages.") }
end)
-- FORGEVER_HV/AHTab.lua : le nombre sur l'onglet (l. 2357) et le bouton « Mes courses » (l. 2378)
P("ahShopHint", function()
  return { kind = "list", rows = {
    { text = gold("FORGEVER · 4") },
    { text = L("Mes courses : 4 à acheter", "My shopping list: 4 to buy") .. " · ≈ " .. money(12) } },
    caption = L("Le nombre sur l'onglet, et un bouton sous la fenêtre du jeu.", "The count on the tab, and a button under the game's window.") }
end)
-- Bags.lua, sayOutbid : « Enchère dépassée : <objet> (ta mise : <montant>) »
P("ahOutbid", function()
  return { kind = "msg", lines = { L("Enchère dépassée :", "Outbid:"), L("Cuirasse de diablosaure", "Devilsaur Leggings") .. " (" .. L("ta mise : ", "your bid: ") .. money(45) .. ")" } }
end)
-- Auction.lua, ns._AHSayRecipes (l. 377-384)
P("ahRecipeSay", function()
  return { kind = "msg", lines = { L("3 recettes que tu ne connais pas", "3 recipes you don't know"), L("sont en vente.", "are on sale.") } }
end)
-- FORGEVER_HV/GuildAH.lua (réglage l. 495) : aucun affichage ; l'échange se fait sans rien écrire. Ce qu'il fait, d'après sa description
P("ahShareWorld", function()
  return { kind = "list", title = gold(L("Prix échangés", "Prices exchanged")), rows = {
    { icon = I .. "INV_Misc_Coin_01", text = L("En groupe, en raid, en champ de bataille", "In a group, a raid, a battleground") },
    { text = L("Ton addon et ceux des autres joueurs", "Your addon and the other players'") },
    { text = L("échangent leurs prix les plus récents.", "exchange their most recent prices.") },
    { text = L("Ta guilde les reçoit ensuite.", "Your guild then receives them.") },
    { text = soft(L("Rien dans la discussion.", "Nothing in chat.")) } },
    caption = L("Un prix reçu ne remplace jamais une lecture plus récente, ni un prix très éloigné du tien.",
      "A received price never replaces a more recent reading, nor a price far from yours.") }
end)
-- Auction.lua, readReplicate (l. 937) : l'état écrit quand la lecture complète d'un autre addon a été reprise
P("ahFullScan", function()
  return { kind = "msg", lines = { L("Lecture terminée : 5712 offres", "Reading done: 5712 listings") },
    caption = L("L'état de la page Hôtel des ventes, sans avoir lancé de lecture toi-même.",
      "The status of the Auction House page, without starting a reading yourself.") }
end)

---------------------------------------------------------------------------
-- Métiers
---------------------------------------------------------------------------
-- ConfortDesenchant.lua : la fenêtre (fill l. 149, update l. 203-243) ; « disBetter » fait entrer ce qui se vend mieux (l. 86)
P("disBetter", function()
  return { kind = "list", title = gold(L("Désenchanter", "Disenchant")), rows = {
    { icon = itemIcon(15093, "INV_Misc_LeatherScrap_03"), text = UNCO .. L("Ceinture runique en cuir", "Runic Leather Belt") .. "|r" },
    { text = "≈ " .. money(1, 20) .. " " .. L("de composants", "of materials") },
    { text = soft(L("Ensuite", "Next step") .. " · 1") },
    { icon = I .. "INV_Helmet_03", text = helm(), right = "≈ " .. money(3, 40) } },
    caption = L("Éteint, la fenêtre dit : « 2 objets laissés de côté : ils se vendent mieux ».",
      "Off, the window says: “2 items left out: they sell for more”.") }
end)
-- ConfortDesenchant.lua l. 83 : qualité épique admise seulement avec ce réglage
P("disEpic", function()
  return { kind = "list", title = gold(L("Désenchanter", "Disenchant")), rows = {
    { icon = itemIcon(21616, "INV_Weapon_Bow_11"), text = stinger() },
    { text = "≈ " .. money(38) .. " " .. L("de composants", "of materials") } },
    caption = L("Éteint, aucun objet épique n'est proposé. Jamais ceux que tu gardes ni ceux qui t'améliorent.",
      "Off, no epic item is offered. Never the ones you keep or the ones that improve you.") }
end)
-- Recoltes.lua : un point par endroit possible, à l'image de ce qu'il donne (icon l. 380, placeSpots l. 420), et la tournée
P("gatherMap", function()
  local ore, herb = oreIcon(), herbIcon()
  return { kind = "map", pins = {
    { x = 0.10, y = 0.22, icon = ore, label = L("Riche filon de thorium", "Rich Thorium Vein") },
    { x = 0.32, y = 0.70, icon = herb, label = L("Feuillerêve", "Dreamfoil") },
    { x = 0.52, y = 0.40, icon = ore }, { x = 0.70, y = 0.14, icon = herb }, { x = 0.84, y = 0.62, icon = ore },
    { x = 0.60, y = 0.88, icon = herb }, { x = 0.18, y = 0.50, icon = herb } },
    caption = L("Chaque point est un endroit possible. Le bouton rond de la carte choisit lesquels et trace une tournée.",
      "Each dot is a possible spot. The round button on the map picks which ones and draws a route.") }
end)
-- Cooldowns.lua, ns:CheckCooldownsReady (l. 347) : « Nom (personnage) : prêt. »
P("cdAlert", function()
  return { kind = "msg", lines = { L("Etoffe lunaire (Drakotan) : ", "Mooncloth (Drakotan): ") .. green(L("prêt", "ready")) .. ".",
    L("Arcanite (Jin'sora) : ", "Arcanite (Jin'sora): ") .. green(L("prêt", "ready")) .. "." } }
end)
-- ConfortCadres.lua, learnButton (l. 360-386) : l'onglet sur le côté et son infobulle
P("profLearnTab", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Book_11", text = "|cffffffff" .. L("Recettes à apprendre", "Recipes to learn") .. "|r" },
    { text = gold(L("Celles de ce métier,", "This profession's recipes,")) },
    { text = gold(L("et où les trouver.", "and where to find them.")) } },
    caption = L("Un onglet sur le côté de la fenêtre de métier ; un clic ouvre la page de FORGEVER sur ce métier.",
      "A tab on the side of the profession window; a click opens FORGEVER's page on that profession.") }
end)
-- ConfortCadres.lua, craftText (l. 431) : le texte posé au-dessus de la barre d'incantation
P("craftTimeLeft", function()
  return { kind = "bar", bars = { { label = L("12 objets restants · 0:36", "12 items left · 0:36"), value = 0, color = { 0, 0, 0 } },
    { label = G(L("Bandage épais en étoffe runique", "Heavy Runecloth Bandage")), value = 0.45, color = { 1, 0.7, 0 } } },
    caption = L("Au-dessus de ta barre d'incantation, quand tu fabriques plusieurs objets à la suite.",
      "Above your cast bar, when you craft several items in a row.") }
end)
-- ConfortCadres.lua, glowBuild (l. 540-566) : un halo doré (1, 0.76, 0.26) et quatre étincelles sur l'objet le plus proche
P("nodeGlow", function()
  return { kind = "icons", icons = { { icon = herbIcon(), border = { 1, 0.76, 0.26 } }, { icon = oreIcon(), dim = true } },
    caption = L("Dans le monde : un halo doré et des étincelles sur la plante ou le filon le plus proche de toi.",
      "In the world: a golden halo and sparks on the herb or vein closest to you.") }
end)
-- ConfortPeche.lua : la fenêtre (build l. 205-215) et ses deux lignes (update l. 269-279)
P("peche", function()
  return { kind = "list", title = gold(L("Pêche", "Fishing")) .. "   |cffffffff300|r " .. col("59d966", "+100"), rows = {
    { icon = I .. "Trade_Fishing", text = gold("F") .. L(" : lancer la ligne", ": cast your line") },
    { text = col("ccccd9", L("Appât : encore 8 min", "Lure: 8 min left")) },
    { text = col("ccccd9", L("Aucun poisson ne t'échappe ici", "No fish gets away here")) },
    { text = gold(L("Ranger la canne", "Put the pole away")), right = gold(L("Touche…", "Key…")) } },
    caption = L("La même touche lance la ligne, puis la ramène.", "The same key casts your line, then reels it in.") }
end)
-- ConfortCourses.lua l. 32-41 : chaque fabrication réussie retire un exemplaire de la liste de courses
P("listCraftDone", function()
  return { kind = "list", title = gold(L("Liste de courses", "Shopping list")), rows = {
    { icon = I .. "INV_Misc_Bag_10", text = L("Sac en étoffe runique", "Runecloth Bag"), right = soft(L("3, puis 2", "3, then 2")) },
    { icon = itemIcon(14530, "Spell_Holy_SealOfSacrifice"), text = L("Bandage épais en étoffe runique", "Heavy Runecloth Bandage"), right = "10" } },
    caption = L("Tu viens de coudre un sac : il en reste deux à faire. À zéro, la recette quitte la liste.",
      "You just sewed a bag: two left to make. At zero, the recipe leaves the list.") }
end)
-- ConfortCourses.lua l. 39
P("listDoneSay", function()
  return { kind = "msg", lines = { L("Liste de courses :", "Shopping list:"), L("Sac en étoffe runique c'est fait", "Runecloth Bag done") } }
end)
-- ConfortCourses.lua l. 54-61 : « Liste de courses » en or, « encore N » en rouge clair, ou « tout est là (N) » en vert
P("listTip", function()
  return { kind = "tip", title = cloth(), lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    { gold(L("Liste de courses", "Shopping list")), col("ff806b", L("encore 12", "12 more")) } },
    caption = L("Quand tout est réuni : « tout est là (20) », en vert.", "Once you have it all: “all there (20)”, in green.") }
end)
-- ConfortCourses.lua l. 45-53 et RecipeBook.lua, ns.ReagentWhere (l. 515-555) : « Marchand », puis nom · zone (position)
P("reagentTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Fil runique", "Rune Thread") .. "|r", lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    gold(L("Marchand", "Vendor")),
    "Banalash · " .. L("Marais des Chagrins", "Swamp of Sorrows") .. " (45, 57)" },
    caption = L("Le marchand de ton camp le plus proche, ou la créature qui donne le composant.",
      "The closest vendor of your faction, or the creature that drops the reagent.") }
end)

---------------------------------------------------------------------------
-- Butin et marchands
---------------------------------------------------------------------------
-- ConfortBase.lua l. 209-223 : tout le butin est demandé d'un coup ; rien n'est écrit
P("quickLoot", function()
  return { kind = "icons", icons = { { icon = clothIcon(), br = "4" }, { icon = clawIcon() }, { icon = I .. "INV_Helmet_03" },
      { icon = I .. "INV_Misc_Coin_01" } },
    caption = L("Tout le butin arrive d'un coup dans tes sacs, sans attendre chaque objet.",
      "All the loot lands in your bags at once, without waiting for each item.") }
end)
-- Main.lua, OnMerchant (l. 103-122) : ce que fait l'aide à l'ouverture d'un marchand qui répare
P("autoRepair", function()
  return { kind = "list", title = gold(L("Chez un marchand qui répare", "At a vendor who repairs")), rows = {
    { icon = I .. "Trade_BlackSmithing", text = L("Tout ton équipement est réparé", "All your gear is repaired") },
    { text = L("Avec les fonds de la guilde d'abord,", "With the guild's funds first,") },
    { text = L("si ton rang le permet ; sinon ton or.", "if your rank allows it; otherwise your gold.") },
    { text = soft(L("Maj maintenu : pas cette fois.", "Shift held: not this time.")) } } }
end)
-- Main.lua l. 33 et l. 118
P("repairSay", function()
  return { kind = "msg", lines = { L("Réparation : ", "Repair: ") .. money(1, 24) },
    caption = L("Ou « Réparation payée par la guilde », quand c'est elle qui règle.", "Or “Repair paid by the guild”, when the guild pays.") }
end)
-- Main.lua, SellJunk (l. 49-98) : les objets gris et ceux de ta liste « À vendre » partent ; ceux d'une quête restent (l. 60)
P("sellJunk", function()
  return { kind = "list", title = gold(L("Vendus à l'ouverture du marchand", "Sold when the vendor opens")), rows = {
    { icon = clawIcon(), text = claw() .. " ×4", right = money(nil, 16) },
    { icon = furIcon(), text = pelt(), right = money(nil, 5, 40) },
    { icon = itemIcon(12938, "INV_Misc_Gem_Variety_01"), text = WHITE_Q .. L("Sang des héros", "Blood of Heroes") .. "|r", right = soft(L("gardé", "kept")) } },
    caption = L("Jamais un objet dont une quête a besoin. Maj maintenu : rien n'est vendu.",
      "Never an item a quest needs. Shift held: nothing is sold.") }
end)
-- Main.lua l. 85
P("sellSay", function()
  return { kind = "msg", lines = { L("5 objets gris vendus : ", "5 gray items sold: ") .. money(nil, 21, 40) } }
end)
-- ConfortBase.lua, restock (l. 328-362) : ce qui manque est racheté jusqu'à la quantité à garder
P("restock", function()
  return { kind = "list", title = gold(L("Rachetés chez le marchand", "Bought back at the vendor")), rows = {
    { icon = I .. "INV_Ammo_Arrow_02", text = WHITE_Q .. L("Flèche pointue", "Sharp Arrow") .. "|r", right = green("+160") },
    { icon = itemIcon(8766, "INV_Drink_04"), text = WHITE_Q .. L("Soupe de rosée matinale", "Morning Glory Dew") .. "|r", right = green("+12") } },
    caption = L("Tu choisis la quantité à garder par objet ; il ne rachète que ce qui manque.",
      "You pick how many to keep per item; it only buys what is missing.") }
end)
-- ConfortBase.lua l. 357-360 : « Réapprovisionnement : N× objet (prix) »
P("restockSay", function()
  return { kind = "msg", lines = { L("Réapprovisionnement :", "Restocked:"),
    "160× " .. WHITE_Q .. L("[Flèche pointue]", "[Sharp Arrow]") .. "|r (" .. money(nil, 16) .. ")" } }
end)

---------------------------------------------------------------------------
-- Sacs
---------------------------------------------------------------------------
-- FORGEVER_Sacs/SacsRubriques.lua : titres des rubriques en or, nombre de cases en gris, prix de revente (l. 689) ;
-- noms et ordre : RubriquesObjets.lua, ORDER (l. 9-14)
P("bagView", function()
  local function head(name, n, price) return gold(name) .. " " .. col("8c8c8c", n) .. (price and ("  " .. col("d0d0d0", price)) or "") end
  return { kind = "list", title = gold(L("Sacs", "Bags")) .. "   |cffffffff" .. L("9 places libres", "9 free slots") .. "|r", rows = {
    { text = head(L("PdF", "HS"), 1) }, { text = head(L("Consommables", "Consumables"), 6) }, { text = head(L("Métiers", "Professions"), 3) },
    { text = head(L("Quêtes", "Quests"), 4) }, { text = head(L("Vendre au marchand", "Sell to vendor"), 5, money(nil, 21, 40)) },
    { text = head(L("Artisanat", "Crafting"), 8, money(3, 40)) }, { text = head(L("Équipement lié", "Bound gear"), 7) },
    { text = head(L("Munitions", "Ammunition"), 2) } },
    caption = L("Une seule fenêtre : chaque rubrique a son titre, et ses objets dessous.",
      "A single window: each section has its heading, with its items below.") }
end)
-- FORGEVER_Sacs/SacsRubriques.lua, layout (l. 584) : les piles d'un même objet tiennent en une case
P("bagStack", function()
  return { kind = "icons", icons = { { icon = clothIcon(), br = "60" }, { icon = I .. "INV_Ammo_Arrow_02", br = "3200" } },
    caption = L("Trois piles de 20 étoffes : une seule case, avec le total.", "Three stacks of 20 cloth: one slot, with the total.") }
end)
P("bagFreeOne", function()
  return { kind = "icons", icons = { { icon = clothIcon(), br = "20" }, { icon = "Interface\\Buttons\\WHITE8X8", dim = true, br = "9" } },
    caption = L("Toutes les places libres en une case ; tu peux y lâcher un objet.", "All the free slots in one; you can drop an item on it.") }
end)
-- FORGEVER_Sacs/ConfortSacsIcones.lua : lueur dorée qui bat (l. 155-162) sur les cases du même objet (l. 196)
P("bagAltSame", function()
  local glow = { 1, 0.85, 0.25 }
  return { kind = "icons", icons = { { icon = clothIcon(), br = "20", border = glow }, { icon = I .. "INV_Potion_54" },
      { icon = clothIcon(), br = "20", border = glow }, { icon = clawIcon() }, { icon = clothIcon(), br = "7", border = glow } },
    caption = L("Alt enfoncé sur une étoffe : toutes ses piles clignotent en doré.", "Alt held over a cloth: all its stacks blink gold.") }
end)
-- FORGEVER_Sacs/ConfortSacsIcones.lua, paint (l. 187) : les repères des sacs aussi sur les cases de la banque
P("bagBankToo", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", bl = "|cffffffff63|r", border = { 0.3, 0.7, 1 } }, { icon = clawIcon(), grey = true },
      { icon = itemIcon(16730, "INV_Chest_Plate16"), red = true }, { icon = bowIcon(), tr = col("8cd9ff", L("LqE", "BoE")) } },
    caption = L("À la banque : niveau d'objet, camelote, rouge, cadre bleu, « LqE »… selon ce que tu as allumé.",
      "At the bank: item level, junk, red, blue frame, “BoE”… whichever ones you turned on.") }
end)
-- ConfortCadres.lua, paintBackpack (l. 157-165) : le nombre du sac à dos en rouge (1, 0.3, 0.3) à 2 places ou moins
P("bagSlots", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Bag_08", br = col("ff4d4d", "2") }, { icon = I .. "INV_Misc_Bag_08", br = "|cffffffff14|r" } },
    caption = L("Sur le sac à dos : rouge à 2 places libres ou moins, la couleur du jeu sinon.",
      "On the backpack: red at 2 free slots or fewer, the game's colour otherwise.") }
end)
-- ConfortRepas.lua : une ligne par repas (build l. 143-151, what l. 162, ns.FoodMenu l. 180-186)
P("foodMenu", function()
  local function row(key, icon, name, sub, n) return { icon = icon, text = G(key) .. " " .. name .. " " .. n, right = sub } end
  return { kind = "list", rows = {
    row("1", itemIcon(13935, "INV_Misc_Food_15"), L("Pain de saumon", "Baked Salmon"), col("40e060", L("2148 PV", "2148 HP")), "×12"),
    row("2", itemIcon(8766, "INV_Drink_04"), L("Soupe de rosée matinale", "Morning Glory Dew"), col("5fa8ff", "2934 mana"), "×20"),
    row("3", itemIcon(12210, "INV_Misc_Food_15"), L("Rôti de raptor", "Roast Raptor"), col("40e060", L("1392 PV", "1392 HP")), "×5") },
    caption = L("Sous ta souris, le plus fort d'abord. Un clic, ou les touches 1 à 9.", "At your mouse, strongest first. A click, or keys 1 to 9.") }
end)
-- FORGEVER_Sacs/ConfortSacs.lua : la liste à côté du marchand (titre l. 835, lignes l. 670-673)
P("roomShop", function()
  return { kind = "list", title = gold(L("Faire de la place", "Make room")), rows = {
    { icon = furIcon(), text = pelt(), right = gold(L("Vendre", "Sell")) },
    { text = money(nil, 5, 40) .. " · " .. gold(L("objet gris", "grey item")) },
    { icon = clawIcon(), text = claw() .. " x4", right = gold(L("Vendre", "Sell")) },
    { text = money(nil, 16) .. " · " .. gold(L("objet gris", "grey item")) },
    { icon = I .. "INV_Potion_54", text = WHITE_Q .. L("Potion de soins mineure", "Minor Healing Potion") .. "|r x3", right = gold(L("Vendre", "Sell")) },
    { text = money(nil, nil, 75) } },
    caption = L("À côté du marchand quand la place manque, le moins cher d'abord. Tout reste rachetable.",
      "Next to the vendor when room is short, cheapest first. Everything can still be bought back.") }
end)
-- FORGEVER_Sacs/ConfortSacs.lua, shopButton (l. 855-876)
P("roomShopBtn", function()
  return { kind = "msg", lines = { gold(L("Places : 2", "Free slots: 2")) },
    caption = L("Un bouton en haut de la fenêtre du marchand ; un clic ouvre la liste.", "A button at the top of the vendor window; a click opens the list.") }
end)
-- FORGEVER_Sacs/ConfortSacs.lua, firstWhy (l. 100-107) : la raison écrite en or sur la ligne, et l'objet passe devant
P("planNoUse", function()
  return { kind = "list", title = gold(L("Faire de la place", "Make room")), rows = {
    { icon = itemIcon(5635, "inv_misc_monsterclaw_03"), text = WHITE_Q .. L("Griffe aiguisée", "Sharp Claw") .. "|r", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, 4) .. " · " .. gold(L("aucun usage trouvé", "no use found")) },
    { icon = I .. "INV_Potion_54", text = WHITE_Q .. L("Potion de soins mineure", "Minor Healing Potion") .. "|r x3", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, nil, 75) .. " · " .. gold(L("dépassé pour toi", "outgrown")) } },
    caption = L("Ces objets passent devant, avec les objets gris et ceux que tu as marqués « à vendre ».",
      "These items go first, with grey items and the ones you marked “sell”.") }
end)
-- FORGEVER_Sacs/ConfortSacs.lua, gearIdle (l. 88-99)
P("planGear", function()
  return { kind = "list", title = gold(L("Faire de la place", "Make room")), rows = {
    { icon = itemIcon(16730, "INV_Chest_Plate16"), text = RARE .. L("Cuirasse de vaillance", "Breastplate of Valor") .. "|r", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, 62) .. " · " .. gold(L("tu ne peux pas le porter", "you cannot wear it")) },
    { icon = glovesIcon(), text = RARE .. L("Gants de bestiaire", "Beaststalker's Gloves") .. "|r", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, 38) .. " · " .. gold(L("ne t'améliore pas", "no upgrade for you")) } },
    caption = L("Seulement des pièces liées, vertes ou bleues. Jamais une pièce de tes ensembles, ni une épique.",
      "Only bound pieces, green or blue. Never a piece from your sets, nor an epic.") }
end)
-- FORGEVER_Sacs/ConfortSacs.lua l. 119 et l. 672 : tout à la fin, l'usage écrit en orange (ConfortUsages.lua l. 453)
P("planLast", function()
  return { kind = "list", title = gold(L("Faire de la place", "Make room")), rows = {
    { icon = clawIcon(), text = claw() .. " x4", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, 16) .. " · " .. gold(L("objet gris", "grey item")) },
    { icon = clothIcon(), text = cloth() .. " x20", right = gold(L("Jeter", "Throw away")) },
    { text = money(nil, 80) .. " · " .. col("ff9933", L("Sert à ton métier : Couture", "Used by your profession: Tailoring")) } },
    caption = L("Tout en bas de la liste, quand il ne reste rien d'autre. Jamais un objet de quête.",
      "At the very bottom of the list, when nothing else is left. Never a quest item.") }
end)

---------------------------------------------------------------------------
-- Infobulles
---------------------------------------------------------------------------
-- Tooltip.lua, rankText (l. 102) et specLine (l. 179) : le rang devant le gain, coloré selon la place
P("tooltipRank", function()
  return { kind = "tip", title = helm(), lines = { helmLine(), TITLE,
    { "|cffffffff" .. specBM() .. "|r|cff9d9d9d  55.2|r", col("0070dd", L("12e", "12th")) .. col("9d9d9d", " / 240") },
    { "", col("00ff00", L("+16.4 (+42 %)", "+16.4 (+42%)")) } },
    caption = L("Sa place parmi tous les objets du jeu pour cet emplacement : 12e sur 240.",
      "Its place among all the game's items for this slot: 12th out of 240.") }
end)
-- Tooltip.lua l. 183-188 : une ligne par autre spé de ta classe, en gris clair, avec son pourcentage (l. 175-176)
P("tooltipSpecs", function()
  return { kind = "tip", title = helm(), lines = { helmLine(), TITLE,
    specLine(specBM(), "55.2", col("00ff00", L("+16.4 (+42 %)", "+16.4 (+42%)"))),
    specLine(specMM(), "51.7", col("00ff00", L("+2 %", "+2%")), false),
    specLine(specSV(), "44.9", col("ff4040", L("-3 %", "-3%")), false) } }
end)
-- ConfortUsages.lua, profLine (l. 348-357) : une ligne par métier, son icône, le nombre de recettes
P("useProfFull", function()
  local function prof(icon, hex, name, n)
    return { tex(I .. icon, 14) .. " " .. col(hex, name), col(hex, n .. L(n > 1 and " recettes" or " recette", n > 1 and " recipes" or " recipe")) }
  end
  return { kind = "tip", title = cloth(), lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    prof("Trade_Tailoring", "59ff73", L("Couture", "Tailoring"), 14),
    prof("INV_Misc_ArmorKit_17", "ffffff", L("Travail du cuir (Jin'sora)", "Leatherworking (Jin'sora)"), 4),
    prof("Spell_Holy_SealOfSacrifice", "9a9a9a", L("Secourisme", "First Aid"), 2) },
    caption = L("En vert ton métier, en blanc celui d'un autre de tes personnages.", "In green your profession, in white another character's.") }
end)
-- ConfortInfobulles.lua l. 353-365 et ns.DisenchantNoteText (l. 312-319) : les chances, puis d'où elles viennent
P("deLearn", function()
  return { kind = "tip", title = helm(), lines = { helmLine(), "|cffffffff" .. L("Désenchantement", "Disenchanting") .. "|r",
    { col("bfbfbf", "  " .. L("Grand éclat brillant", "Large Brilliant Shard") .. " ×1"), col("bfbfbf", L("97 %", "97%")) },
    { col("bfbfbf", "  " .. L("Cristal de nexus", "Nexus Crystal") .. " ×1"), col("bfbfbf", L("3 %", "3%")) },
    col("8c8c8c", "  " .. L("D'après tes 42 désenchantements", "From your 42 disenchants")) },
    caption = L("Les chances et la valeur suivent ce que tu obtiens vraiment. Rien n'est envoyé nulle part.",
      "The chances and the value follow what you really get. Nothing is sent anywhere.") }
end)
-- ConfortInfobulles.lua, mouseStart (l. 564-584) : l'infobulle du jeu, accrochée à la souris ; son contenu ne change pas
P("tipMouse", function()
  return { kind = "tip", title = G(L("Heaume de tyrannie", "Crown of Tyranny")), lines = { helmLine(), G(L("+25 Endurance", "+25 Stamina")) },
    caption = L("La même infobulle, mais elle s'ouvre à côté de ta souris au lieu du coin de l'écran.",
      "The same tooltip, but it opens next to your mouse instead of the corner of the screen.") }
end)
