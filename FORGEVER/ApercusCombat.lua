local ADDON, ns = ...
local P = ns.Preview

-- Aperçus au survol (Apercus.lua) des réglages de Combat, Ta classe, Cadres, Donjons et raids, JcJ. Chaque aperçu reprend
-- ce que l'option affiche vraiment, avec ses mots et ses couleurs ; le fichier d'où ils viennent est noté au-dessus.
-- G : une ligne du jeu (grise) ; les lignes de l'addon ont leurs couleurs. Les textes sont lus au survol (langue connue).
if type(P) ~= "function" then return end

local L = function(fr, en) return ns.FrEn(fr, en) end
local function G(t) return "|cff808080" .. t .. "|r" end
local function green(t) return "|cff40ff40" .. t .. "|r" end
local function red(t) return "|cffff4040" .. t .. "|r" end
local function gold(t) return "|cffffd100" .. t .. "|r" end
local function soft(t) return "|cff9a9a9a" .. t .. "|r" end
local function white(t) return "|cffffffff" .. t .. "|r" end
local function dark(t) return "|cff141414" .. t .. "|r" end -- (texte posé sur une barre claire)
local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function tint(c, t) return "|cff" .. hex(c) .. t .. "|r" end
-- La couleur d'accent du thème choisi (titres des cartes et des petites fenêtres de l'addon)
local function acc(t)
  local ok, a = pcall(function() return ns.Theme.accent() end)
  if not (ok and type(a) == "table" and type(a[1]) == "number" and type(a[2]) == "number" and type(a[3]) == "number") then a = { 0.98, 0.76, 0.34 } end
  return tint(a, t)
end
local RARE, EPIC, WHITE_Q = "|cff0070dd", "|cffa335ee", "|cffffffff"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local I = "Interface\\Icons\\"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
-- L'icône et le nom que le jeu donne à un sort ou à un objet, d'après son numéro (tiré des données de l'addon) ; si le
-- jeu ne répond pas : une icône déjà utilisée ailleurs dans l'addon, et le nom écrit ici.
local function spellIcon(id, fallback)
  local ok, t = pcall(function() return ns:SpellIcon(id) end)
  return ok and t or (I .. fallback)
end
local function itemIcon(id, fallback)
  local ok, t = pcall(function() return C_Item.GetItemIconByID(id) end)
  return ok and t or (I .. fallback)
end
local function spellName(id, fr, en)
  local ok, n = pcall(function() return ns.SpellNameOf(id) end)
  return ok and type(n) == "string" and n ~= "" and n or L(fr, en)
end
-- Aspect du faucon (13165) et Aura de précision (19506) : les deux buffs du chasseur dans ConfortBuffs.lua
local function hawk() return spellIcon(13165, "Ability_Hunter_AspectOfTheMonkey") end
local function trueshot() return spellIcon(19506, "Ability_Marksmanship") end
-- Flèches multiples (2643) et Morsure de serpent (1978) : TrainerData.lua, chasseur
local function multiShot() return spellIcon(2643, "Ability_Marksmanship") end
local function serpentSting() return spellIcon(1978, "ability_poisonsting") end
-- Le familier de Drakotan : un loup de Féralas (BetesData.lua, n° 5356)
local function pet() return L("Grogneur", "Snarler") end
local CLASS = { WARRIOR = "c79c6e", MAGE = "69ccf0", PRIEST = "ffffff", HUNTER = "abd473", DRUID = "ff7d0a" }
local function who(class, name) return "|cff" .. CLASS[class] .. name .. "|r" end
local function helm() return RARE .. L("Heaume de tyrannie", "Crown of Tyranny") .. "|r" end
local function stinger() return EPIC .. L("Aiguillon d'Huhuran", "Huhuran's Stinger") .. "|r" end -- (objet 21616, Temple d'Ahn'Qiraj)
local SIDE = { Alliance = { 0.35, 0.6, 1 }, Horde = { 1, 0.3, 0.3 } } -- (ChampAide.lua)

---------------------------------------------------------------------------
-- Combat
---------------------------------------------------------------------------
-- ConfortBuffs.lua, drawRanks : la fenêtre « De meilleurs rangs pour tes barres », une ligne par sort
P("lowRank", function()
  return { kind = "list", title = gold(L("De meilleurs rangs pour tes barres", "Better ranks for your bars")), rows = {
    { icon = multiShot(), text = L("Flèches multiples", "Multi-Shot"), right = soft(L("Rang 3 → 4", "Rank 3 → 4")) },
    { icon = serpentSting(), text = L("Morsure de serpent", "Serpent Sting"), right = soft(L("Rang 7 → 8", "Rank 7 → 8")) } },
    caption = L("« Remplacer » met le nouveau rang à la place, dans tes barres.", "\"Replace\" puts the new rank in its place, on your bars.") }
end)
-- ConfortRecharges.lua, rules() : gris clair, doré sous une minute, rouge sous 5 secondes ; l'icône assombrie
P("cdNumbers", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Potion_76", tr = "|cffc8ccd81:35|r", grey = true, dim = true }, { icon = I .. "INV_Jewelry_Talisman_07", tr = "|cffffd24a42|r", grey = true, dim = true },
    { icon = multiShot(), tr = "|cffffd24a8|r", grey = true, dim = true }, { icon = serpentSting(), tr = "|cffff55443|r", grey = true, dim = true }, { icon = I .. "INV_Misc_Eye_01" } },
    caption = L("En jeu, les chiffres sont en grand, au milieu de l'icône.", "In game, the numbers are large, in the middle of the icon.") }
end)
-- ConfortBijoux.lua : deux boutons, tes bijoux portés ; au survol, ceux de tes sacs
P("trinketBar", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Eye_01" }, { icon = I .. "INV_Jewelry_Talisman_07" } },
    caption = L("Clic : utiliser. Survol : les bijoux de tes sacs, un clic pour en changer.", "Click: use. Hover: the trinkets in your bags, one click to swap.") }
end)
-- ConfortBijoux.lua, badge : le numéro d'ordre, doré, en bas à gauche du bijou
P("trinketQueue", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Eye_01", bl = gold("1"), dim = true }, { icon = I .. "INV_Jewelry_Talisman_07", bl = gold("2") } },
    caption = L("Le numéro : sa place dans la rotation. Maj-clic : l'y mettre ou l'en retirer.", "The number: its place in the rotation. Shift-click: add or remove it.") }
end)
-- ConfortRendre.lua, update : titre, qui t'a renforcé (couleur de sa classe), ce qu'il t'a donné, le bouton de ton buff
P("returnBuff", function()
  local ok, _, class = pcall(UnitClass, "player")
  class = ok and class or nil
  -- (numéro du sort dans ConfortRendre.lua, GIFTS : le premier buff que chaque classe rend à un mage ; icône et nom de secours)
  local MINE = { DRUID = { 1126, "Spell_Nature_ResistNature", "Marque du fauve", "Mark of the Wild" }, MAGE = { 1459, "Spell_Holy_MagicalSentry", "Intelligence des arcanes", "Arcane Intellect" },
    PRIEST = { 1243, "Spell_Holy_WordFortitude", "Mot de pouvoir : Robustesse", "Power Word: Fortitude" }, PALADIN = { 19742, "Spell_Holy_SealOfWisdom", "Bénédiction de sagesse", "Blessing of Wisdom" } }
  local mine = MINE[class or ""] or MINE.DRUID
  -- (Kern te donne un autre buff que le tien)
  local got = class == "MAGE" and MINE.PRIEST or MINE.MAGE
  return { kind = "list", title = gold(L("Rendre la pareille", "Return the favor")), rows = {
    { icon = spellIcon(got[1], got[2]), text = who("MAGE", "Kern"), right = "25 s" },
    { text = "|cffbfbfc7" .. L("t'a donné : ", "gave you: ") .. spellName(got[1], got[3], got[4]) .. "|r" },
    { icon = spellIcon(mine[1], mine[2]), text = gold(spellName(mine[1], mine[3], mine[4])), right = soft(L("un clic", "one click")) } } }
end)
-- ConfortBase.lua, thank : l'émote du jeu (« merci » par défaut) vers celui qui t'a renforcé
P("thanksBuff", function()
  return { kind = "tip", lines = {
    G(L("Kern vous lance Intelligence des arcanes.", "Kern casts Arcane Intellect on you.")),
    "|cffff8040" .. L("Vous remerciez Kern.", "You thank Kern.") .. "|r" },
    caption = L("L'émote se choisit à côté du réglage.", "The emote is chosen next to the setting.") }
end)
-- ConfortBase.lua, hideErrors : les messages rouges du jeu coupés, sauf ceux de la liste KEEP (sacs, journal, or)
P("hideErrors", function()
  return { kind = "tip", lines = {
    "|cff606060" .. L("Hors de portée.", "Out of range.") .. "|r  " .. red(L("← caché", "← hidden")),
    "|cff606060" .. L("Pas assez de rage.", "Not enough rage.") .. "|r  " .. red(L("← caché", "← hidden")),
    "|cffff1a1a" .. L("L'inventaire est plein.", "Inventory is full.") .. "|r  " .. soft(L("← reste", "← stays")) } }
end)
-- ConfortBuffs.lua, paint et place : une carte par buff, son nom (couleur d'accent), dessous « Buff manquant » ou le temps
P("buffReminder", function()
  return { kind = "list", rows = {
    { icon = hawk(), text = acc(L("Aspect du faucon", "Aspect of the Hawk")) },
    { text = L("Buff manquant", "Buff missing") },
    { icon = trueshot(), text = acc(L("Aura de précision", "Trueshot Aura")) },
    { text = L("Temps restant : 1:45", "Time left: 1:45") } },
    caption = L("Un clic sur la carte relance le sort.", "A click on the card recasts the spell.") }
end)
-- ConfortBuffs.lua, place (« Icônes seules ») : l'icône et le temps restant, « ! » quand le buff manque
P("buffIconOnly", function()
  return { kind = "icons", icons = { { icon = hawk(), br = "!" }, { icon = trueshot(), br = "1:45" } },
    caption = L("L'icône et le temps restant, sans le nom ; « ! » : le buff manque.", "The icon and the time left, without the name; \"!\": the buff is missing.") }
end)
-- ConfortBuffs.lua, carte : le bouton « Zz » dans le coin
P("buffSnooze", function()
  return { kind = "icons", icons = { { icon = hawk(), tr = gold("Zz") } },
    caption = L("Un clic sur « Zz » : plus de carte pour ce buff, jusqu'à ce que tu le relances.", "A click on \"Zz\": no more card for this buff until you recast it.") }
end)
-- ConfortMenace.lua, paint : pâle sous 50 %, jaune (WARM), orange dès 80 % (HOT), rouge quand le monstre est sur toi (BAD)
P("threatBar", function()
  local WARM, HOT, BAD = { 1, 0.86, 0.35 }, { 1, 0.6, 0.1 }, { 0.95, 0.2, 0.15 }
  return { kind = "bar", bars = {
    { label = L("Tout va bien", "All good"), value = 0.3, color = { 0.47, 0.5, 0.55 } },
    { label = dark(L("Dès 50 %", "From 50%")), value = 0.62, color = WARM, right = tint(WARM, "62%") },
    { label = dark(L("Dès 80 %", "From 80%")), value = 0.86, color = HOT, right = tint(HOT, "86%") },
    { label = L("Le monstre est sur toi", "The monster is on you"), value = 1, color = BAD } },
    caption = L("Une fine barre sous la vie du monstre ; le % sur ta cible seulement.", "A thin bar under the monster's health; the % on your target only.") }
end)
-- ConfortCadres.lua, classColors : les barres de vie des joueurs à la couleur de leur classe
P("classColors", function()
  return { kind = "bar", bars = {
    { label = dark("Drakotan"), value = 1, color = { 0.67, 0.83, 0.45 }, right = dark(L("Chasseur", "Hunter")) },
    { label = dark("Brennos"), value = 0.82, color = { 0.78, 0.61, 0.43 }, right = soft(L("Guerrier", "Warrior")) },
    { label = dark("Kern"), value = 0.6, color = { 0.41, 0.8, 0.94 }, right = soft("Mage") } } }
end)
-- ConfortDrains.lua : la part de vie que tes sorts vont retirer assombrie, un trait où elle s'arrêtera ; mana : barre bleue
P("drainPreview", function()
  return { kind = "bar", bars = {
    { label = L("Sa vie maintenant", "Its health now"), value = 0.7, color = { 0.1, 0.75, 0.1 } },
    { label = L("Après tes sorts en cours", "After your running spells"), value = 0.45, color = { 0.05, 0.4, 0.05 } },
    { label = L("Mana que tu draines", "Mana you drain"), value = 0.3, color = { 0.2, 0.45, 1 } } },
    caption = L("Sur la barre du monstre : la part assombrie, et un trait là où elle s'arrêtera.", "On the monster's bar: the darkened part, and a mark where it will stop.") }
end)
-- ConfortDrains.lua, killOf : le crâne du jeu à gauche de la barre de vie
P("drainKill", function()
  return { kind = "list", rows = { { icon = SKULL, text = G(L("Garde du corps cramoisi", "Crimson Bodyguard")) } },
    caption = L("À gauche de sa barre de vie : tes sorts en cours vont le finir, passe au suivant.", "Left of its health bar: your running spells will finish it, move on.") }
end)
-- ConfortCoupDeGrace.lua : l'icône de ton coup de grâce à gauche de la barre de vie de ta cible (ici Exécution, 5308)
P("executeKill", function()
  return { kind = "list", rows = { { icon = spellIcon(5308, "INV_Sword_39"), text = G("Balnazzar") } },
    caption = L("L'icône de ton coup de grâce, à gauche de sa barre de vie : il la finirait.", "Your finishing move's icon, left of its health bar: it would finish it.") }
end)
-- ConfortCrane.lua : la macro « Crâne » (icône INV_Misc_Bone_HumanSkull_01), qui cible le monstre choisi et pose le signe 8
P("skullMacro", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Bone_HumanSkull_01", text = gold(L("Crâne", "Skull")), right = soft(L("ta barre", "your bar")) },
    { icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", text = G(L("Garde du corps cramoisi", "Crimson Bodyguard")), right = soft(L("ciblé", "targeted")) } },
    caption = L("Un appui cible le monstre choisi pour la zone et lui met un crâne.", "One press targets the monster chosen for the zone and puts a skull on it.") }
end)
-- ConfortAides.lua, RESURRECT_REQUEST : la demande est acceptée sans fenêtre
P("autoRes", function()
  return { kind = "list", rows = {
    { icon = I .. "Spell_Holy_Resurrection", text = G(L("Brennos te ressuscite", "Brennos resurrects you")), right = green(L("accepté", "accepted")) } },
    caption = L("Pas s'il est en combat. Maj maintenu : la fenêtre habituelle.", "Not if they are in combat. Hold Shift: the usual window.") }
end)
-- ConfortAides.lua : le mot écrit par ns.NoticeAuto("resSay", …)
P("resSay", function()
  return { kind = "msg", lines = { white(L("Résurrection de Brennos", "Resurrection from Brennos")), white(L("acceptée", "accepted")) } }
end)
-- ConfortAides.lua, release : en champ de bataille, RepopMe dès la mort (sauf résurrection possible par toi-même)
P("autoRelease", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Bone_HumanSkull_01", text = G(L("Tu meurs en champ de bataille", "You die in a battleground")) },
    { icon = I .. "Spell_Holy_Resurrection", text = L("Ton esprit est libéré aussitôt", "Your spirit is released at once") } },
    caption = L("Maj maintenu : tu le libères toi-même.", "Hold Shift: you release it yourself.") }
end)
-- ConfortAides.lua, readBreath : le mot à 20 puis à 10 secondes, le bord de l'écran qui rougit, un son
P("breathAlert", function()
  return { kind = "msg", lines = { white(L("Plus que 20 secondes d'air", "Only 20 seconds of air left")), white(L("Plus que 10 secondes d'air", "Only 10 seconds of air left")) },
    caption = L("Le bord de l'écran rougit, et un son te prévient.", "The screen edge turns red, and a sound warns you.") }
end)

---------------------------------------------------------------------------
-- Cadres
---------------------------------------------------------------------------
-- ConfortBase.lua, cameraZoom : la distance maximale de la caméra portée au plus haut que le jeu accepte
P("cameraZoom", function()
  return { kind = "bar", bars = {
    { label = L("Recul du jeu", "The game's zoom-out"), value = 0.55, color = { 0.45, 0.45, 0.5 } },
    { label = dark(L("Avec ce réglage", "With this setting")), value = 1, color = { 1, 0.82, 0 } } },
    caption = L("La molette recule la caméra jusqu'au maximum que le jeu autorise.", "The mouse wheel pulls the camera back to the maximum the game allows.") }
end)
-- ConfortBarre.lua, ITEMS : une case par info (icône et texte), sur une ligne en haut de l'écran
P("infoBar", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Coin_01", text = "152 " .. COIN_G },
    { icon = I .. "INV_Misc_Bag_08", text = "14 / 96" },
    { icon = I .. "Trade_BlackSmithing", text = L("87 %", "87%") },
    { icon = I .. "INV_Misc_Map_01", text = "Orgrimmar" },
    { icon = I .. "INV_Misc_PocketWatch_01", text = "21:37" },
    { icon = I .. "Spell_Nature_TimeStop", text = L("60 i/s · 38 ms", "60 fps · 38 ms") } },
    caption = L("Côte à côte sur une seule ligne ; tu choisis lesquelles montrer.", "Side by side on a single line; you choose which ones to show.") }
end)
-- Hub.lua, en-tête de la fenêtre : StartMoving dès l'appui (OnMouseDown) au lieu d'attendre le glissement
P("dragInstant", function()
  return { kind = "list", rows = {
    { text = G(L("Sans : elle part après un petit glissement", "Without: it moves after a short drag")) },
    { text = L("Avec : elle suit la souris dès l'appui", "With: it follows the mouse as you press") } } }
end)
-- Hub.lua, _HubPadButton : croix, A (PAD1), X (PAD3), gâchettes hautes et basses
P("hubPad", function()
  return { kind = "list", rows = {
    { text = L("Choisir une ligne", "Pick a row"), right = gold(L("Croix", "D-pad")) },
    { text = L("Ouvrir", "Open"), right = gold("A") },
    { text = L("Clic droit", "Right-click"), right = gold("X") },
    { text = L("Fermer", "Close"), right = gold("B") },
    { text = L("Onglet précédent ou suivant", "Previous or next tab"), right = gold("LB · RB") },
    { text = L("Vue précédente ou suivante", "Previous or next view"), right = gold("LT · RT") } } }
end)
-- ConfortFenetres.lua : les fenêtres du jeu se glissent, leur place est retenue
P("moveWindows", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Bag_08", text = L("Personnage, marchand, carte, sacs…", "Character, vendor, map, bags…") },
    { text = L("Fais-les glisser où tu veux", "Drag them where you like") },
    { text = L("Elles se rouvrent au même endroit", "They reopen in the same place") } } }
end)
-- ConfortFenetres.lua : pendant le geste, l'infobulle sous la souris donne la taille (« 120 % », dorée)
P("resizeWindows", function()
  return { kind = "tip", lines = { gold(L("120 %", "120%")) },
    caption = L("Ctrl + clic droit maintenu : vers la droite elle grandit, vers la gauche elle rétrécit.", "Hold Ctrl + right-click: drag right to grow it, left to shrink it.") }
end)

---------------------------------------------------------------------------
-- Donjons et raids
---------------------------------------------------------------------------
-- ConfortGroupe.lua, drawRow : le chef (couleur de classe) et la taille du groupe, dessous le donjon ; guilde, ami, améliorations
P("groupFinder", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_GroupLooking", text = who("WARRIOR", "Brennos") .. "  " .. white("3/5"), right = green(L("guilde", "guild")) },
    { text = "|cffbfbfcc" .. "Stratholme" .. "|r   " .. gold(L("2 améliorations", "2 upgrades")) },
    { icon = I .. "INV_Misc_GroupLooking", text = who("MAGE", "Kern") .. "  " .. white("60"), right = "|cff4db3ff" .. L("ami", "friend") .. "|r" },
    { text = "|cffbfbfcc" .. L("Hache-tripes", "Dire Maul") .. "|r" } },
    caption = L("En haut de la liste : des filtres par rôle, classe et niveau.", "Above the list: filters by role, class and level.") }
end)
-- DungeonWindow.lua, update : le temps et les boss, « Pour toi » (ta spé), l'objet, son gain, le boss et sa chance, « Quêtes »
P("dungeonWindow", function()
  return { kind = "list", title = gold("Stratholme"), rows = {
    { text = white("12:40") .. "    " .. soft("Boss") .. " 3 / 7", right = "3 " .. COIN_G .. " 40 " .. COIN_S },
    { text = acc(L("Pour toi", "For you")), right = soft(L("Précision", "Marksmanship")) },
    { icon = I .. "INV_Helmet_03", text = helm(), right = "|cff1eff00+16.4|r" },
    { text = soft("Balnazzar"), right = soft(L("17 %", "17%")) },
    { text = acc(L("Quêtes", "Quests")) },
    { icon = "Interface\\GossipFrame\\ActiveQuestIcon", text = L("La chair ne ment pas", "The Flesh Does Not Lie"), right = "|cff1eff00" .. L("à rendre", "to turn in") .. "|r" } },
    caption = L("Au-dessus, les portraits des boss : un boss vaincu se coche.", "Above, the boss portraits: a defeated boss gets a check mark.") }
end)
-- ConfortCourse.lua, RunDetails : l'infobulle de la ligne du temps
P("dungeonRun", function()
  return { kind = "tip", title = gold("Stratholme"), lines = {
    { L("Temps passé", "Time spent"), "12:40" },
    { L("Ton record", "Your best"), "36:40" },
    { L("Écart avec ton record", "Gap to your best"), "|cff4dff66-0:45|r" },
    { L("Or gagné", "Gold earned"), "3 " .. COIN_G .. " 40 " .. COIN_S } } }
end)
-- ConfortCourse.lua : « <donjon> : terminé en <temps>. C'est ton nouveau record ! »
P("runSay", function()
  return { kind = "msg", lines = { white(L("Stratholme : terminé en 38:12.", "Stratholme: finished in 38:12.")), white(L("C'est ton nouveau record !", "That's your new best!")) } }
end)
-- DungeonWindow.lua, OpenHereDungeon : /wfo ouvre la fiche de l'instance où tu es, sur ses boss
P("wfoDungeon", function()
  return { kind = "list", rows = {
    { text = G(L("Dans Stratholme, tu tapes /wfo", "In Stratholme, you type /wfo")) },
    { icon = I .. "INV_Misc_Book_09", text = L("La fiche de Stratholme s'ouvre", "Stratholme's page opens") },
    { text = soft(L("Boss, butin et quêtes", "Bosses, loot and quests")) } } }
end)
-- DungeonWindow.lua, showAlert : le boss, le nombre d'améliorations (accent), dessous la meilleure, son gain et sa chance
P("bossAlert", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Helmet_03", text = white("Balnazzar") .. "    " .. acc(L("2 améliorations", "2 upgrades")) },
    { text = helm() .. "   |cff1eff00+16.4|r  " .. soft(L("17 % de chance", "17% chance")) } },
    caption = L("Un bandeau et un son en ciblant le boss, une seule fois.", "A banner and a sound when you target the boss, only once.") }
end)
-- Extras.lua, AdviseRoll : « Jet : [objet] — amélioration +16.4 (+42 %) : Besoin conseillé. »
P("rollAdvice", function()
  return { kind = "msg", lines = {
    white(L("Jet : ", "Roll: ")) .. helm(),
    "|cff00ff00" .. L("amélioration +16.4 (+42 %)", "upgrade +16.4 (+42%)") .. "|r",
    white(L("Besoin conseillé.", "Suggested roll: Need.")) } }
end)
-- ConfortJets.lua, makeMarks : l'étoile en haut à gauche de l'icône (souhait), la flèche verte en bas à droite (amélioration)
P("rollMarks", function()
  local star, arrow = "|TInterface\\Common\\FavoritesIcon:16:16|t", "|TInterface\\Buttons\\UI-MicroStream-Green:16:16|t"
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tl = star, br = arrow }, { icon = I .. "INV_Sword_39", tl = star }, { icon = I .. "INV_Chest_Plate16", br = arrow } },
    caption = L("Étoile : dans ta liste de souhaits. Flèche : une amélioration.", "Star: on your wishlist. Arrow: an upgrade.") }
end)
-- ConfortJets.lua, whoText : « Toi +16.4   Brennos +9.2 », du plus gros gain au plus petit
P("rollWho", function()
  return { kind = "tip", lines = {
    gold(L("Toi", "You")) .. " |cff33dd55+16.4|r   " .. who("WARRIOR", "Brennos") .. " |cff33dd55+9.2|r" },
    caption = L("Une bande au-dessus de la fenêtre du jet.", "A strip above the roll window.") }
end)
-- ConfortJets.lua, fill : l'objet et ce qu'il t'apporte, dessous le gagnant et son dé, ou les choix en cours
P("rollWindow", function()
  local need, greed = "|A:lootroll-icon-need:14:14|a", "|A:lootroll-icon-greed:14:14|a"
  return { kind = "list", title = gold(L("Jets de butin", "Loot rolls")), rows = {
    { icon = I .. "INV_Helmet_03", text = helm(), right = "|cff1eff00+16.4|r" },
    { text = "|cff1eff00" .. L("Il est pour toi", "It's yours") .. "|r", right = need .. " 87" },
    { icon = itemIcon(13348, "INV_Sword_39"), text = RARE .. L("Fléau démoniaque", "Demonshear") .. "|r" },
    { text = need .. " 1   " .. greed .. " 3", right = soft(L("encore 1", "1 to go")) } } }
end)
-- Reservations.lua (module Guilde), infobulle de l'objet : « Réservé par … », et pendant le raid « Sert le plus à … »
P("raidReserve", function()
  return { kind = "tip", title = stinger(), lines = { G(L("À distance · Arc", "Ranged · Bow")),
    gold(L("Réservé par", "Reserved by")) .. " " .. who("HUNTER", L("toi", "you")) .. ", " .. who("WARRIOR", "Brennos"),
    gold(L("Sert le plus à", "Best for")) .. " " .. who("HUNTER", L("toi", "you")) .. " |cff1eff00+21.3|r, " .. who("WARRIOR", "Brennos") .. " |cff1eff00+12.0|r" } }
end)
-- Reservations.lua : « [objet] : réservé par … » quand il tombe
P("reserveSay", function()
  return { kind = "msg", lines = { stinger(), white(L("réservé par ", "reserved by ")) .. who("WARRIOR", "Brennos") } }
end)
-- PrepWindow.lua (module Quêtes), refresh : titre, compte, puis une quête par ligne avec où la prendre et la distance
P("prepWindow", function()
  return { kind = "list", title = gold(L("Préparation : Stratholme", "Preparation: Stratholme")), rows = {
    { text = soft(L("2 dans ton journal · 3 à prendre", "2 in your log · 3 to pick up")) },
    { icon = "Interface\\GossipFrame\\AvailableQuestIcon", text = L("La chair ne ment pas", "The Flesh Does Not Lie"), right = soft("320 m") },
    { text = soft(L("chez Betina Bigglezink · Maleterres de l'Est", "at Betina Bigglezink · Eastern Plaguelands")) } },
    caption = L("Clic sur une ligne : un repère vers la quête.", "Click a row: a waypoint to the quest.") }
end)

---------------------------------------------------------------------------
-- Ta classe
---------------------------------------------------------------------------
-- Trainer.lua, TrainerLevelUp : « Maître de classe : 3 sorts à apprendre (prix). Détail : /wfo maitre »
P("trainerAlert", function()
  return { kind = "msg", lines = {
    gold(L("Maître de classe", "Class trainer")) .. white(L(" :", ":")),
    white(L("3 sorts à apprendre", "3 spells to learn") .. " (4 " .. COIN_G .. " 20 " .. COIN_S .. ")"),
    white(L("Détail : /wfo maitre", "Details: /wfo trainer")) } }
end)
-- ConfortGuichet.lua, refresh : le bouton « Tout apprendre » à côté de celui du jeu, et son infobulle (le prix de chacun)
P("trainAll", function()
  return { kind = "tip", title = gold(L("Tout apprendre", "Learn all") .. " · 4 " .. COIN_G .. " 20 " .. COIN_S), lines = {
    { white(L("Flèches multiples", "Multi-Shot")), white("1 " .. COIN_G .. " 80 " .. COIN_S) },
    { white(L("Morsure de serpent", "Serpent Sting")), white("1 " .. COIN_G .. " 40 " .. COIN_S) },
    { white(L("Salve", "Volley")), white("1 " .. COIN_G) } },
    caption = L("Le bouton est à côté d'« Entraîner » ; il te montre le prix avant d'apprendre.", "The button sits next to \"Train\"; it shows you the price before learning.") }
end)
-- ConfortCadres.lua, trainerButton : un bouton cerclé d'or à droite des onglets du grimoire
P("spellbookTrainer", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Book_09", border = { 0.85, 0.7, 0.35 } } },
    caption = L("À droite des onglets du grimoire : tes prochains sorts, leur prix et le maître le plus proche.", "Right of the spellbook tabs: your next spells, their price and the nearest trainer.") }
end)
-- FamilierAlertes.lua (module Familiers), look : « <bête> enseigne <technique> (rang n) », dessous ton rang et pour qui
P("petTeach", function()
  return { kind = "list", rows = {
    { icon = I .. "Ability_Druid_FerociousBite", text = acc(L("Lupos enseigne Morsure (rang 3)", "Lupos teaches Bite (rank 3)")) },
    { text = L("Ton rang : 2 · Pour : Grogneur", "Your rank: 2 · For: Snarler") } } }
end)
-- FamilierTraque.lua : « <bête> est près de toi », dessous son niveau et le temps entre deux attaques
P("petTrack", function()
  return { kind = "list", rows = {
    { icon = I .. "Ability_Hunter_Pet_Wolf", text = acc(L("Lupos est près de toi", "Lupos is near you")) },
    { text = L("Niveau 23 · attaque 2.0 s", "Level 23 · attacks every 2.0 s") } } }
end)
-- FamilierTraque.lua, MapDots : bleu, une bête rare ; doré, une bête que tu suis ; vert, là où tu l'as vue en dernier
P("petDots", function()
  local RARE_DOT, MINE, SEEN = { 0.45, 0.72, 1 }, { 1, 0.82, 0.2 }, { 0.35, 1, 0.45 }
  return { kind = "map", pins = {
    { x = 0.16, y = 0.3, color = RARE_DOT, label = "Lupos" },
    { x = 0.4, y = 0.2, color = RARE_DOT },
    { x = 0.3, y = 0.72, color = RARE_DOT },
    { x = 0.74, y = 0.34, color = MINE, label = L("Brèchedent", "Broken Tooth") },
    { x = 0.82, y = 0.7, color = SEEN, label = L("vue ici", "seen here") } },
    caption = L("Bleu : une bête rare. Doré : une bête que tu suis. Vert : là où tu l'as vue.", "Blue: a rare beast. Gold: a beast you follow. Green: where you saw it.") }
end)
-- HubBetes.lua, beastTip : « À apprivoiser · attaque toutes les … », puis chaque technique et « connu » ou « à apprendre »
P("petTip", function()
  return { kind = "tip", title = WHITE_Q .. "Lupos|r", lines = { G(L("Niveau 23 · Bête (Rare)", "Level 23 · Beast (Rare)")),
    gold(L("À apprivoiser · attaque toutes les 2.0 s", "Tameable · attacks every 2.0 s")),
    { "  " .. L("Morsure 3", "Bite 3"), "|cff4dff66" .. L("à apprendre", "to learn") .. "|r" } } }
end)
-- PetFood.lua, tip : l'infobulle de la petite icône (« <familier> a faim », ses dégâts, son repas)
P("petAlert", function()
  return { kind = "tip", title = gold(L("Grogneur a faim", "Snarler is hungry")), lines = {
    white(L("Satisfait : il inflige 100 % de ses dégâts.", "Happy: deals 100% of its damage.")),
    "|cff73e673" .. L("Content, il en inflige 125 %.", "When happy, it deals 125%.") .. "|r",
    "|cffcccccc" .. L("Son repas", "Its meal") .. "|r   " .. white(L("Rôti de raptor (12)", "Roast Raptor (12)")),
    "|cffbfbfbf" .. L("Hors combat, un clic le nourrit.", "Out of combat, a click feeds it.") .. "|r" },
    caption = L("Une petite icône à l'écran quand il a faim ; voici son infobulle.", "A small icon on screen when it is hungry; this is its tooltip.") }
end)
-- Core.lua : « Spé détectée d'après tes talents : « … ». »
P("specMessages", function()
  return { kind = "msg", lines = {
    white(L("Spé détectée", "Spec detected")),
    white(L("d'après tes talents :", "from your talents:")),
    white(L("« Précision »", "\"Marksmanship\"")) },
    caption = L("Avec la façon d'en choisir une autre, si tu joues cet arbre autrement.", "With how to pick another one, if you play this tree another way.") }
end)
-- HubConfort.lua : « Talent à prendre : <talent> (<arbre>). » (« Ton plan de talents : … » si tu as un plan)
P("talentPlanNext", function()
  return { kind = "msg", lines = { white(L("Talent à prendre :", "Talent to take:")), white(L("Visée (Précision).", "Aimed Shot (Marksmanship).")) } }
end)
-- HubAccueil.lua, classCells : quatre cases au plus (titre, valeur) ; ici celles d'un chasseur
P("homeClass", function()
  return { kind = "list", rows = {
    { icon = I .. "Ability_Hunter_BeastCall", text = soft(pet()), right = green(L("Heureux", "Happy")) },
    { icon = I .. "INV_Ammo_Arrow_02", text = soft(L("Munitions", "Ammunition")), right = white("1840") },
    { icon = multiShot(), text = soft(L("Sort à apprendre", "Spell to learn")) },
    { text = green(L("Flèches multiples", "Multi-Shot")) } },
    caption = L("Les cases changent selon ta classe : poisons, fragments d'âme, composants…", "The boxes change with your class: poisons, soul shards, reagents…") }
end)

---------------------------------------------------------------------------
-- JcJ
---------------------------------------------------------------------------
-- HubPvp.lua (module JcJ), bgRows : une ligne par champ de bataille, le plus rentable en haut
P("bgStats", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_BannerPVP_01", text = white(L("Bassin d'Arathi", "Arathi Basin")) .. "  " .. green(L("le plus rentable", "best overall")) },
    { text = soft(L("62 % gagnées (8/13) · file 4 min", "62% won (8/13) · queue 4 min")) },
    { text = white("2400 " .. L("honneur/h", "honor/h") .. " · 310 " .. L("points/h", "points/h")) },
    { icon = I .. "INV_BannerPVP_01", text = white(L("Goulet des Chanteguerres", "Warsong Gulch")) },
    { text = soft(L("45 % gagnées (5/11) · file 2 min", "45% won (5/11) · queue 2 min")) },
    { text = white("1650 " .. L("honneur/h", "honor/h") .. " · 240 " .. L("points/h", "points/h")) } },
    caption = L("Sur la page PvP, d'après tes parties notées.", "On the PvP page, from the games it noted.") }
end)
-- Parties.lua, drawLive : en file, « En file : <champ> », temps passé / attente estimée, et la fine barre qui se remplit
P("bgLive", function()
  return { kind = "bar", bars = {
    { label = L("En file : Bassin d'Arathi", "In queue: Arathi Basin"), value = 0.54, color = { 1, 0.82, 0 }, right = "2:10  " .. soft("/ 4 min") } },
    caption = L("En partie : la durée, et ce que tu as déjà gagné.", "During the game: its length, and what you have already earned.") }
end)
-- InsigneRang.lua : l'infobulle du bouton de rang, au bord de la minicarte
P("pvpRankIcon", function()
  return { kind = "tip", lines = {
    G(L("Rang 12 · Général", "Rank 12 · General")),
    L("Points de rang : 1300 / 2650", "Rank points: 1300 / 2650"),
    "|cff66ff66" .. L("Encore 1350 points pour le rang 13.", "1350 points to go for rank 13.") .. "|r",
    L("14 victoires, ou 9 pendant l'appel aux armes", "14 wins, or 9 during the call to arms") },
    caption = L("Au survol du bouton, au bord de la minicarte.", "On hovering the button, on the minimap edge.") }
end)
-- InsigneRang.lua : la ligne au-dessus des cadres de groupe, et son détail au survol
P("groupRank", function()
  return { kind = "tip", lines = {
    gold(L("Rang moyen ", "Average rank ")) .. white("7.0") .. "  " .. soft("3/5"),
    L("Centurion  9", "Centurion  9"),
    L("Légionnaire  8", "Legionnaire  8"),
    L("Sergent-chef  4", "Senior Sergeant  4") },
    caption = L("Au-dessus des cadres de groupe ; le rang de chacun au survol.", "Above the group frames; everyone's rank on hover.") }
end)
-- Parties.lua, honorCapCheck : « Honneur presque au plafond : x / y. Dépense-le, sinon ce que tu gagnes sera perdu. »
P("honorCap", function()
  return { kind = "msg", lines = {
    white(L("Honneur presque au plafond :", "Honor almost capped:")),
    white(L("67 500 / 75 000.", "67,500 / 75,000.")),
    white(L("Dépense-le, sinon ce que", "Spend it, or what")),
    white(L("tu gagnes sera perdu.", "you earn will be lost.")) } }
end)
-- ChampAide.lua, lines : bases attaquées et temps avant la prise (couleur du camp), score, fin estimée, équipes
P("bgHelper", function()
  local A, H = SIDE.Alliance, SIDE.Horde
  return { kind = "list", title = gold(L("Bassin d'Arathi", "Arathi Basin")), rows = {
    { text = tint(A, L("Ferme attaquée · Alliance", "Farm under attack · Alliance")), right = tint(A, "0:42") },
    { text = tint(H, L("Forge attaquée · Horde", "Blacksmith under attack · Horde")), right = tint(H, "0:15") },
    { text = white("Alliance 1240/2000  ·  Horde 1480/2000") },
    { text = tint(H, L("À ce rythme : la Horde gagne", "At this pace: the Horde wins")), right = tint(H, "1:05") },
    { text = tint(A, "Alliance : 15/15 " .. L("joueurs", "players")), right = tint(A, L("rang 7.2", "rank 7.2")) },
    { text = tint(H, "Horde : 15/15 " .. L("joueurs", "players")), right = tint(H, L("rang 8.4", "rank 8.4")) } } }
end)
