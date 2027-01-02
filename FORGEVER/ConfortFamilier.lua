local ADDON, ns = ...

-- Confort, « Alertes et suivis » : lignes vers les rappels que l'addon avait déjà (Options.lua), réglages des donjons. Comportement étudié dans OneForAll (GPL-3), écrit pour FORGEVER.
-- Bêtes, rangs et sorts : ConfortFamilierData.lua.

-- (réglages du familier, sujet « Ta classe » : module FORGEVER_Familiers, FamilierAlertes.lua)
ns.ConfortDefine("classe", "Maître de classe", {
  { key = "trainerAlert", opt = "trainerAlert", label = "Rappel des sorts à apprendre", desc = "En gagnant un niveau, la liste de ce que ton maître peut t'enseigner." },
  { key = "trainerProf", parent = "trainerAlert", label = "Aussi pour tes métiers", desc = "Un mot à l'écran quand ton métier monte et que son maître a de nouvelles recettes pour toi.", def = true },
  { key = "trainerCity", label = "Réduction chez les maîtres", desc = "La ville comptée dans les prix : la meilleure pour ta réputation, aucune, ou celle où tu vas apprendre.", kind = "choice", def = "auto",
    options = { { "auto", "La meilleure (automatique)" }, { "none", "Aucune réduction" },
      { 72, "Hurlevent" }, { 47, "Forgefer" }, { 69, "Darnassus" }, { 54, "Gnomeregan" },
      { 76, "Orgrimmar" }, { 81, "Les Pitons-du-Tonnerre" }, { 68, "Fossoyeuse" }, { 530, "Trolls Sombrelance" } } },
  { key = "trainAll", label = "Bouton « Tout apprendre »", desc = "Chez un maître de classe ou de métier : tout ce que tu peux apprendre d'un coup, après avoir vu le prix.", def = false },
})
ns.ConfortDefine("metiers", "Temps de recharge", {
  { key = "cdAlert", opt = "cdAlert", label = "Annonce des temps de recharge", desc = "Un message quand l'arcanite, l'étoffe lunaire ou le tamis à sel est prêt, aussi sur tes autres personnages.",
    more = { { key = "cdChoice", kind = "action", button = "Choisir…", run = function() ns:ShowCooldownChoice() end } } },
})
-- Fenêtre du donjon (DungeonWindow.lua) : sa taille, son opacité, verrouillée ou non ; ce que montre la ligne de la course
local function look() if ns.DungeonWindowLook then ns.DungeonWindowLook() end end
local function foot() if ns.RefreshDungeonWindow then ns:RefreshDungeonWindow() end end
-- Tailles proposées (125 : gardée pour ceux qui l'avaient choisie) ; un réglage repris de OneForAll va à la plus proche
local SCALES = { 60, 70, 80, 90, 100, 110, 120, 125, 130, 140, 150, 160, 170, 180, 190, 200 }
local scaleOpts = {}
for _, v in ipairs(SCALES) do scaleOpts[#scaleOpts + 1] = { v, v .. " %" } end
local function nearest(list, v)
  if not ns.isNum(v) then return nil end
  local best
  for _, x in ipairs(list) do if not best or math.abs(x - v) < math.abs(best - v) then best = x end end
  return best
end
ns.DW_SCALES = SCALES
local BOSS_MAX = { 3, 5, 8, 10, 15, 20 }
-- Réglage « caché » de OneForAll (hideTime…) : ici, « montré »
local function shownInOfa(v) if v == nil then return nil end return not v end
local function bossMaxOpts() local o = { { 0, "Tous" } }; for _, v in ipairs(BOSS_MAX) do o[#o + 1] = { v, tostring(v) } end return o end
-- (module FORGEVER_JcJ décoché : ses réglages sont cachés, rien ne les lirait)
local function noJcJ() return ns.BGStats == nil end
ns.ConfortDefine("jcj", "Suivi des parties", {
  { key = "bgStats", hide = noJcJ, label = "Noter chaque champ de bataille", desc = "Durée, victoire, honneur, points de rang, marques, réputation et attente de chaque partie. La page PvP montre lequel rapporte le plus.", def = false },
  { key = "bgLive", hide = noJcJ, parent = "bgStats", label = "Compteur pendant la file et la partie", desc = "Une petite fenêtre : en file, le temps d'attente en français ; en partie, la durée et ce que tu as déjà gagné.", def = false },
  { key = "bgReadyDialog", hide = noJcJ, parent = "bgLive", label = "Place prête : dans la fenêtre du jeu", desc = "Le temps qu'il te reste pour entrer et tes chiffres pour ce champ de bataille, sous la fenêtre « Champ de bataille prêt » du jeu, au lieu d'une fenêtre à part.", def = true },
  { key = "pvpRankIcon", hide = noJcJ, label = "Ton rang PvP au bord de la minicarte", desc = "Un bouton rond avec l'insigne de ton rang, que tu places où tu veux en le glissant. Au survol : tes points vers le rang suivant, et combien de victoires ou de défaites il te faut encore, avec et sans l'appel aux armes.", def = true },
  { key = "groupRank", hide = noJcJ, label = "Rang moyen de ton groupe", desc = "En groupe ou en raid, au-dessus des cadres de groupe : le rang PvP moyen. Au survol, le rang de chacun.", def = false,
    tip = "Le rang est celui que le jeu montre quand tu inspectes un joueur : il se lit hors combat, près de toi, un joueur à la fois. Tant qu'il en manque, la ligne dit sur combien de joueurs elle est calculée.",
    search = "rang rank moyen groupe raid pvp jcj inspecter average" },
  { key = "bgWeekly", hide = noJcJ, label = "Quêtes de la semaine", desc = "L'appel aux armes, compté dans le champ de bataille le plus rentable et rappelé, et les quêtes du Champ d'honneur de Gadgetzan.", def = false },
  { key = "honorCap", hide = noJcJ, label = "Honneur près du plafond", desc = "Un avertissement à l'écran quand ton honneur approche du plafond : au-delà, ce que tu gagnes est perdu.", def = false },
})
ns.ConfortDefine("jcj", "Pendant la partie", {
  { key = "bgHelper", hide = noJcJ, label = "Aide pendant la partie", desc = "Une petite fenêtre : bases attaquées et le temps avant leur prise, drapeaux et score avec la fin estimée.", def = false },
  { key = "bgHelperOverlay", hide = noJcJ, parent = "bgHelper", label = "Aperçu sous le score du jeu", desc = "En haut de l'écran, comme les indications du jeu : fin estimée, bases attaquées, drapeaux et tes gains. Le reste dans la fenêtre.", def = true },
  { key = "bgHelperOne", hide = noJcJ, parent = "bgHelperOverlay", label = "Tout sous le score", desc = "Le rang moyen à côté du logo de chaque camp, et le détail des équipes quand tu passes la souris dessus. Coupé : tout reste dans une petite fenêtre à part.", def = true },
  { key = "bgHelperMore", hide = noJcJ, parent = "bgHelperOne", label = "Ta partie toujours affichée", desc = "La durée, tes coups fatals et tes gains sous le score. Coupé : ils apparaissent quand tu passes la souris sur le rang moyen.", def = false },
  { key = "bgHelperBases", hide = noJcJ, parent = "bgHelper", label = "Bases et tours attaquées", desc = "Le temps qui reste avant la prise, si personne ne la défend (Arathi, Alterac).", def = true },
  { key = "bgHelperMap", hide = noJcJ, parent = "bgHelperBases", label = "Temps sous les points sur la carte", desc = "Sur la carte du monde et la carte de zone (Maj + M), le temps avant la prise sous chaque point attaqué.", def = true },
  { key = "bgHelperFlags", hide = noJcJ, parent = "bgHelper", label = "Drapeaux", desc = "Hors de leur base depuis combien de temps, et qui les porte quand le jeu l'annonce (Goulet des Chanteguerres).", def = true },
  { key = "bgHelperScore", hide = noJcJ, parent = "bgHelper", label = "Score et fin estimée", desc = "Les points de chaque camp, et le temps avant la fin quand il devient sûr : dans la dernière minute et demie.", def = true },
  { key = "bgHelperAllies", hide = noJcJ, parent = "bgHelperBases", label = "Alliés sur place", desc = "Sous chaque temps, combien des tiens sont près de la base. En orange quand l'adversaire la prend et que personne n'y est.", def = true },
  { key = "bgHelperTeams", hide = noJcJ, parent = "bgHelper", label = "Équipes", desc = "Joueurs, soigneurs, classes, rang moyen, totaux et objectifs de chaque camp, d'après le tableau des scores.", def = true },
  { key = "bgHelperThreat", hide = noJcJ, parent = "bgHelper", label = "Joueurs à surveiller", desc = "Le soigneur adverse qui soigne le plus et l'adversaire qui a le plus de coups fatals.", def = true },
  { key = "bgHelperMe", hide = noJcJ, parent = "bgHelper", label = "Ta partie", desc = "Tes coups fatals, victoires, morts, honneur, dégâts et soins, et ta place dans ton camp.", def = true },
})
ns.ConfortDefine("donjons", "Dans l'instance", {
  { key = "instanceLimit", label = "Limite d'entrées dans une instance", desc = "Un mot à l'écran à la cinquième entrée en une heure, le maximum du jeu, avec l'heure de la suivante.", def = true },
  { key = "bossShare", label = "Boss vaincus dits au groupe", desc = "Un membre du groupe qui a l'addon arrive en route : sa fenêtre coche les boss déjà tombés, et la tienne aussi. Rien dans la discussion.", def = true },
  { key = "accessShare", label = "Accès dits au groupe", desc = "Un membre du groupe qui a l'addon peut voir où tu en es de tes accès, et toi des siens : Accès aux raids › Mon groupe. Rien dans la discussion.", def = true },
  { key = "dungeonWindow", opt = "dungeonWindow", label = "Ouvrir la fenêtre du donjon en entrant", desc = "Une petite fenêtre avec les boss et le butin qui t'améliore." },
  { key = "dwLock", parent = "dungeonWindow", label = "Fenêtre du donjon verrouillée", desc = "Elle ne bouge plus quand tu la glisses, et sa taille non plus.", def = false, changed = look, ofa = "runTracker.locked" },
  { key = "dwScale", parent = "dungeonWindow", kind = "choice", label = "Taille de la fenêtre du donjon", desc = "Aussi en tirant son coin en bas à droite.", def = 100, changed = look,
    options = scaleOpts, ofa = "runTracker.scale", fromOfa = function(v) return ns.isNum(v) and nearest(SCALES, v * 100) or nil end },
  { key = "dwAlpha", parent = "dungeonWindow", kind = "choice", label = "Opacité de la fenêtre du donjon", def = 100, changed = look,
    options = { { 100, "100 %" }, { 90, "90 %" }, { 80, "80 %" }, { 70, "70 %" }, { 60, "60 %" } } },
  { key = "dwPicture", parent = "dungeonWindow", label = "Image du donjon en fond", desc = "Son illustration, assombrie, derrière le titre et le temps.", def = false, changed = foot,
    ofa = "runTracker.picture", ofaDef = true },
  { key = "dwBossList", parent = "dungeonWindow", label = "Boss en liste", desc = "Une ligne par boss avec son nom et l'heure où il est tombé, au lieu des portraits.", def = false, changed = foot,
    ofa = "runTracker.grid", fromOfa = function(v) if v == nil then return nil end return v == false end },
  { key = "dwBossPerRow", parent = "dungeonWindow", kind = "choice", label = "Portraits des boss par rangée", desc = "Moins par rangée : des portraits plus grands.", def = 9, changed = foot,
    options = { { 4, "4" }, { 5, "5" }, { 6, "6" }, { 7, "7" }, { 8, "8" }, { 9, "9" } }, ofa = "runTracker.gridPer", fromOfa = function(v) return ns.isNum(v) and nearest({ 4, 5, 6, 7, 8, 9 }, v) or nil end },
  { key = "dwBossMax", parent = "dungeonWindow", kind = "choice", label = "Boss montrés", desc = "Ceux qui restent d'abord ; les autres derrière un « + ».", def = 0, changed = foot,
    options = bossMaxOpts(), ofa = "runTracker.maxVisible", fromOfa = function(v) return ns.isNum(v) and nearest(BOSS_MAX, v) or nil end },
  { key = "dwGroupLoot", parent = "dungeonWindow", label = "Le butin pour le groupe", def = true, changed = foot,
    desc = "Ce qui sert aux autres membres du groupe qui ont l'addon, sur les boss et sur les monstres." },
  { key = "dwAllQuests", parent = "dungeonWindow", label = "Toutes les quêtes du donjon", desc = "Pas seulement celles de ton journal ou qui t'améliorent, avec le compte de celles prises ou rendues.", def = false, changed = foot,
    ofa = "runTracker.questsFolded", fromOfa = function(v) if v == nil then return nil end return v == false end },
  { key = "dungeonRun", parent = "dungeonWindow", label = "Temps, expérience et or du donjon", desc = "En haut de la fenêtre du donjon. Survole la ligne pour voir ton record, clique pour tes derniers donjons, clic droit pour une nouvelle course.", def = true, ofa = "runTracker",
    more = { { key = "dungeonRuns", kind = "action", button = "Historique…", run = function() ns:ShowDungeonRuns() end } } },
  { key = "runTime", parent = "dungeonRun", label = "Le temps", def = true, changed = foot, ofa = "runTracker.hideTime", fromOfa = shownInOfa },
  { key = "runDelta", parent = "runTime", label = "Écart avec ton record", desc = "En direct pendant la course : en vert ton avance, en rouge ton retard.", def = true, changed = foot },
  { key = "runStart", parent = "runTime", kind = "choice", label = "Le temps part", desc = "Pour la prochaine course. Chaque façon de compter a son record.", def = "entry", changed = foot,
    options = { { "entry", "En entrant" }, { "kill", "Au premier ennemi vaincu" }, { "boss", "Au premier boss" } } },
  { key = "runXP", parent = "dungeonRun", label = "L'expérience gagnée", def = true, changed = foot, ofa = "runTracker.hideXP", fromOfa = shownInOfa },
  { key = "runGold", parent = "dungeonRun", label = "L'or et le butin", def = true, changed = foot, ofa = "runTracker.hideGold", fromOfa = shownInOfa },
  { key = "wfoDungeon", label = "Dans un donjon, /wfo ouvre sa fiche", desc = "La commande /wfo et la touche de FORGEVER ouvrent directement la fiche du donjon où tu es : boss, butin et quêtes.", def = false },
  { key = "bossAlert", opt = "bossAlert", label = "Alerte avant un boss", desc = "Un bandeau et un son en ciblant un boss qui peut te donner une amélioration." },
  -- Signe que pose « Cibler » (Commun.lua) : celui d'avant, le crâne, au départ
  { key = "targetMark", kind = "choice", label = "Signe posé par « Cibler »", def = 8,
    desc = "Sur un boss ou un donneur de quête qui n'a pas encore de signe, en cliquant « Cibler ». Jamais en combat.",
    options = { { 8, "Crâne" }, { 7, "Croix" }, { 6, "Carré" }, { 5, "Lune" }, { 4, "Triangle" }, { 3, "Losange" }, { 2, "Cercle" }, { 1, "Étoile" }, { 0, "Aucun signe" } } },
})
ns.ConfortDefine("combat", "Menace", { -- (jauge sous les monstres : ConfortMenace.lua)
  { key = "threatBar", label = "Jauge de menace sous les monstres", desc = "Une fine barre sous la barre de vie des monstres que tu combats : ta part de leur menace, avec le % sur ta cible. Pâle : tout va bien ; jaune dès 50 %, orange dès 80 % ; rouge : le monstre est sur toi (l'inverse pour un tank). En groupe ou avec un familier.", def = false },
})

-- (techniques de familier à apprendre, écurie : module FORGEVER_Familiers, FamilierAlertes.lua)
-- (aide pendant un champ de bataille : module FORGEVER_JcJ, ChampAide.lua)
