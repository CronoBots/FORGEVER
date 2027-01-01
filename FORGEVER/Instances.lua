local ADDON, ns = ...

-- Donjons et raids : niveaux, butin par boss, quêtes, ouverture ; objets des prochaines mises à jour.
-- Niveaux : guide des donjons de Classic ; nouveaux donjons de Forever : liste officielle de Blizzard
-- (forum EU, après la correction de Krol'dok). Ouvertures : annonce officielle de Blizzard
-- (raids le 10 décembre 2026 à 0 h 01, heure de Paris : news.blizzard.com/fr-fr/article/24320506, voir ns.OPEN_AT).
-- Sommet d'Hyjal et Profondeurs des Saisons : le client n'a pas de nom de zone pour eux ; nom et numéro de carte (map)
-- de sa table Map (wago.tools, build 1.60.1.71346). Leur butin : tools/raids/loot.json.

local LATER = "9999-12-31" -- objets des mises à jour suivantes, sans date annoncée (voir tools/gen_items.py)
ns.LATER_DATE = LATER

-- zone = { niveau min, niveau max, joueurs, nom de secours, map = numéro de carte si la zone n'a pas de nom }
ns.INSTANCE_INFO = {
  [2437] = { 13, 18, 5, "Gouffre de Ragefeu" },
  [16919] = { 13, 18, 5, "La salle des Thanes" },
  [16611] = { 15, 20, 5, "Ruines de Lordaeron" },
  [718] = { 17, 24, 5, "Cavernes des Lamentations" },
  [1581] = { 17, 26, 5, "Les Mortemines" },
  [209] = { 22, 30, 5, "Donjon d'Ombrecroc" },
  [16732] = { 24, 29, 5, "Excavations : les Paluns" },
  [719] = { 24, 32, 5, "Profondeurs de Brassenoire" },
  [717] = { 24, 32, 5, "La Prison" },
  [16544] = { 28, 33, 5, "Cité de Dalaran" },
  [721] = { 29, 38, 5, "Gnomeregan" },
  [491] = { 29, 38, 5, "Kraal de Tranchebauge" },
  [796] = { 26, 45, 5, "Monastère Écarlate" },
  [16550] = { 35, 40, 5, "La cité Submergée" },
  [722] = { 37, 46, 5, "Souilles de Tranchebauge" },
  [16842] = { 40, 45, 5, "Bastion Krol'dok" },
  [1337] = { 41, 51, 5, "Uldaman" },
  [1176] = { 44, 54, 5, "Zul'Farrak" },
  [2100] = { 46, 55, 5, "Maraudon" },
  [16620] = { 48, 53, 5, "Prison d'Alcaz" },
  [1477] = { 50, 56, 5, "Le temple d'Atal'Hakkar" },
  [1584] = { 52, 60, 5, "Profondeurs de Rochenoire" },
  [1583] = { 55, 60, 5, "Pic Rochenoire" },
  [2557] = { 55, 60, 5, "Hache-tripes" },
  [16554] = { 55, 60, 5, "Repaire des Noiregueules" },
  [2017] = { 58, 60, 5, "Stratholme" },
  [2057] = { 58, 60, 5, "Scholomance" },
  [16667] = { 58, 60, 5, "La terrasse du Façonneur" },
  [16871] = { 60, 60, 10, "Les profondeurs des Saisons", map = 3052 },
  [16597] = { 60, 60, 20, "Sommet d'Hyjal", map = 2981 },
  [2159] = { 60, 60, 40, "Repaire d'Onyxia" },
  [2717] = { 60, 60, 40, "Cœur du Magma" },
  [2677] = { 60, 60, 40, "Repaire de l'Aile noire" },
  [1977] = { 60, 60, 20, "Zul'Gurub" },
  [3429] = { 60, 60, 20, "Ruines d'Ahn'Qiraj" },
  [3428] = { 60, 60, 40, "Temple d'Ahn'Qiraj" },
  [3456] = { 60, 60, 40, "Naxxramas" },
}

-- Territoire où se trouve l'entrée (les deux camps peuvent y entrer, mais l'autre camp y est en terre ennemie), et
-- instances ajoutées par Forever (étiquette « Nouveau »). D'après l'addon OneForAll - Forever (DungeonData.lua, champs
-- « territory » et « betaNew », GPL-3.0-or-later) ; les autres instances sont en terre contestée.
ns.INSTANCE_TERRITORY = {
  [16919] = "Alliance", [1581] = "Alliance", [717] = "Alliance", [721] = "Alliance",
  [2437] = "Horde", [16611] = "Horde", [718] = "Horde", [209] = "Horde", [491] = "Horde", [796] = "Horde",
}
ns.FOREVER_NEW = { [16919] = true, [16611] = true, [16732] = true, [16544] = true, [16550] = true, [16842] = true,
  [16620] = true, [16554] = true, [16667] = true, [16871] = true, [16597] = true }
-- (les ailes suivent leur instance : ns.WingParent est défini plus bas, lu seulement à l'appel)
function ns.InstanceTerritory(zid) return ns.INSTANCE_TERRITORY[ns.WingParent and ns.WingParent(zid) or zid] end
-- L'entrée est dans une capitale de l'autre camp (Gouffre de Ragefeu, Prison, et les deux nouvelles) : on peut y aller,
-- mais ce n'est jamais un conseil. Les autres territoires ennemis se traversent, tout le monde y va.
local IN_CITY = { [16919] = true, [717] = true, [2437] = true, [16611] = true }
function ns.EnemyInstance(zid)
  local z = ns.WingParent and ns.WingParent(zid) or zid
  local me = ns.MySide and ns.MySide()
  return IN_CITY[z] == true and me ~= nil and ns.INSTANCE_TERRITORY[z]:sub(1, 1) ~= me
end
function ns.IsForeverNew(zid) return ns.FOREVER_NEW[ns.WingParent and ns.WingParent(zid) or zid] == true end

-- Ailes : instances que le jeu range sous une seule zone mais que les joueurs font séparément
-- (Stratholme vivante / mort-vivante, Pic Rochenoire inférieur / supérieur, Hache-Tripes, Monastère écarlate).
-- Chaque aile a sa propre fiche : boss (par PNJ), butin et quêtes. Un boss ou une quête qui n'est rangé dans
-- aucune aile (monstres de l'instance, quêtes communes) apparaît dans toutes les ailes de la zone.
-- Répartition : Warcraft Wiki (pages des ailes), Warcraft Tavern (guides WoW Forever).
local WING_BASE = 9000000
ns.INSTANCE_WINGS = {
  [2017] = {
    { name = "Stratholme – Vivante", min = 58, max = 60, size = 5,
      npcs = { 10393, 10558, 11143, 10808, 10516, 11032, 10811, 10997, 10812, 11120, 11058, 14684 },
      quests = { 5122, 5125, 5212, 5214, 5243, 5251, 5262, 5282, 5848, 8968, 8991 } },
    { name = "Stratholme – Mort-vivante (UD)", min = 58, max = 60, size = 5,
      npcs = { 10435, 10809, 10436, 10437, 10438, 10439, 10440, 11121 },
      quests = { 5125, 5212, 5213, 5243, 5263, 5282, 5463, 6163, 8945, 84330 } }, -- (84330 : Maleki)
  },
  [1583] = {
    { name = "Pic Rochenoire inférieur (LBRS)", min = 55, max = 60, size = 5,
      npcs = { 10220, 10263, 10268, 10376, 10584, 10596, 16080, 9196, 9217, 9218, 9219, 9236, 9237, 9568, 9596, 9718, 9736 },
      quests = { 4788, 4701, 4724, 4729, 4862, 4981, 4982, 4983, 5001, 5002, 4742, 4743, 4764, 4765, 4766, 4768, 4769,
        4866, 4867, 4903, 5081, 5089, 7761, 8966, 8989 },
      -- Monstres qu'on ne croise que dans cette partie (Hache-sanglante, Marque-de-feu, Ronceardente, Pierre-du-pic,
      -- araignées) : la partie se reconnaît dès le premier (le jeu ne distingue pas les deux parties : même carte, pas
      -- de sous-zone). Liste : warcraft.wiki.gg « Lower Blackrock Spire » ; identifiants vérifiés sur Wowhead Forever.
      -- Bouclier-balafré et scarabées/scorpides exclus : on les croise aussi dans l'entrée commune.
      trash = { 9197, 9198, 9199, 9200, 9201, 9216, 9239, 9240, 9241, 9259, 9260, 9261, 9262, 9263, 9264, 9265, 9266,
        9267, 9268, 9269, 9583, 9692, 9693, 9696, 9716, 9717, 10221, 10374, 10375, 10601 } },
    { name = "Pic Rochenoire supérieur (UBRS)", min = 58, max = 60, size = 10,
      npcs = { 10264, 10339, 10363, 10429, 10430, 10509, 10899, 16042, 9816 },
      quests = { 4734, 4735, 4907, 4974, 5047, 5102, 5127, 5160, 6502, 6569, 6602, 8995 },
      -- Main-Noire, Serres-de-rage, couvoir et chromatiques : seulement en partie supérieure (warcraft.wiki.gg « Upper
      -- Blackrock Spire (Classic) » ; identifiants vérifiés sur Wowhead Forever)
      trash = { 9096, 9817, 9818, 9819, 10083, 10161, 10258, 10316, 10317, 10318, 10319, 10366, 10371, 10372, 10442,
        10447, 10680, 10681, 10683, 10742, 10762, 10814 } },
  },
  [2557] = {
    { name = "Hache-tripes – Est", min = 55, max = 60, size = 5,
      npcs = { 14327, 14349, 13280, 11490, 11492, 16097, 14354 },
      quests = { 7488, 7489, 7492, 7494, 7441, 5526, 8967, 8990, 7581 }, -- (7581 : sang de satyre, quartier de Crochebois)
      -- Monstres de chaque aile : position de leur apparition sur la carte de Hache-tripes (forever-db, table des
      -- apparitions, v2026.12.14), rangés avec le boss le plus proche ; bêtes et ogres de l'extérieur exclus. Le jeu n'a
      -- ni nom d'aile ni sous-zone dedans (tables Map et AreaTable, build 1.60.1.71542) : seuls ses occupants la disent
      -- (18/12/2026 : « mauvaise aile détectée »).
      trash = { 11451, 11452, 11453, 11454, 11455, 11456, 11457, 11461, 11462, 11464, 11465, 11491, 13021, 13022,
        13196, 13197, 13276, 13285, 16045 } },
    { name = "Hache-tripes – Ouest", min = 57, max = 60, size = 5,
      npcs = { 11489, 11488, 11487, 11496, 11486, 11467, 14506 },
      quests = { 7461, 7462, 7463, 7877, 7481, 7482, 7483, 7484, 7485, 7498, 7499, 7500, 7501, 7502, 7503, 7504, 7505,
        7506, 7507, 7508, 8948, 8949, 8950, 5247 }, -- (7463 « Arcane Refreshment » : Lydros, dans l'Athenaeum ; 5247 : eau maudite)
      trash = { 11458, 11459, 11466, 11469, 11470, 11471, 11472, 11473, 11475, 11476, 11477, 11480, 11483, 11484,
        13916, 14303, 14308, 14358, 14361, 14368, 14369, 14371, 14381, 14382, 14383, 14398, 14399, 14400, 14690, 16032 } },
    { name = "Hache-tripes – Nord", min = 57, max = 60, size = 5,
      npcs = { 14326, 14322, 14321, 14323, 14325, 14324, 11501 },
      quests = { 1193, 1318, 7703, 5518, 5519, 5525, 5528, 7429 },
      trash = { 11445, 11446, 11448, 11450, 14338, 14386 } },
  },
  [796] = {
    { name = "Monastère écarlate – Cimetière", min = 26, max = 36, size = 5,
      npcs = { 3983, 4543, 6489, 6490, 6488, 14693 }, quests = { 1051, 1113, 78699 } },
    { name = "Monastère écarlate – Bibliothèque", min = 29, max = 39, size = 5,
      npcs = { 3974, 6487 }, quests = { 1049, 1050, 1160, 1048, 1113, 78699 } },
    { name = "Monastère écarlate – Armurerie", min = 32, max = 42, size = 5,
      npcs = { 3975 }, quests = { 1048, 1053, 1113 } },
    { name = "Monastère écarlate – Cathédrale", min = 35, max = 45, size = 5,
      npcs = { 3976, 3977, 4542, 4303 }, quests = { 1048, 1053, 1113, 79946, 79963 } }, -- (Aeonas, paladin)
  },
}
-- Index des ailes : zone virtuelle -> { parent, n } ; parent -> { npc -> zone virtuelle, quête -> { zones } }
local wingOf, wingMap = {}, {}
for parent, list in pairs(ns.INSTANCE_WINGS) do
  local m = { npc = {}, quest = {}, all = {}, trash = {} }
  for n, w in ipairs(list) do
    local vid = WING_BASE + parent * 10 + n
    w.zid = vid
    wingOf[vid] = { parent = parent, n = n }
    m.all[#m.all + 1] = vid
    ns.INSTANCE_INFO[vid] = { w.min, w.max, w.size, w.name, dungeon = true }
    for _, npc in ipairs(w.npcs) do m.npc[npc] = vid end
    for _, npc in ipairs(w.trash or {}) do m.trash[npc] = vid end
    for _, q in ipairs(w.quests) do m.quest[q] = m.quest[q] or {}; table.insert(m.quest[q], vid) end
  end
  wingMap[parent] = m
end
-- Zone d'origine d'une aile (la zone elle-même sinon)
function ns.WingParent(zid) local w = wingOf[zid]; return w and w.parent or zid end
-- Ailes d'une zone pour un boss (« d ») ou une quête (« q ») : toutes si rien ne le range
local function wingsFor(zid, kind, key)
  local m = wingMap[zid]
  if not m then return nil end
  if kind == "d" then local v = m.npc[key]; if v then return { v } end
  else local v = m.quest[key]; if v then return v end end
  return m.all
end
-- Aile où l'on croise cette créature (boss ou monstre propre à l'aile), sinon nil
function ns.WingOfCreature(zid, npc)
  local m = wingMap[tonumber(zid) or 0]
  npc = tonumber(npc) or 0
  return m and (m.npc[npc] or m.trash[npc]) or nil
end
-- Aile unique d'un boss ou d'une quête (pour nommer la source d'un objet), sinon nil
function ns.WingOf(zid, kind, key)
  local l = wingsFor(tonumber(zid) or 0, kind, tonumber(key) or 0)
  return l and #l == 1 and l[1] or nil
end

-- Ouvertures annoncées (feuille de route officielle) : priment sur les objets (une quête liée peut être déjà ouverte)
ns.INSTANCE_OPEN = { [2159] = "2026-12-09" }

-- Combat fini (ENCOUNTER_END, BOSS_KILL) -> boss de la base : le nom du combat n'est pas toujours celui du boss, et le boss
-- peut être plusieurs. Donjons et raids d'origine : EncounterData.lua. Raids de Forever, ici : BigWigs_Forever (github.com/BigWigsMods/BigWigs_Forever), relevés le 11/12/2026.
ns.ENCOUNTER_BOSS = {
  [3337] = 249790, [3338] = 250070, [3339] = 250081, [3340] = 257638, [3341] = 249787, [3342] = 253861, [3343] = 250074,
  [3344] = 250076, [3345] = 250075, [3346] = 250077, [3347] = 250082, [3348] = 250078, [3349] = 250079,
  [3483] = 259866, [3484] = 259907, [3486] = 259904, [3489] = 259902, [3491] = 259867, [1084] = 10184,
  -- (derniers boss des Profondeurs des Saisons, ouverts le 15/12/2026 ; relevés le 20/12/2026)
  [3485] = 259906, [3487] = 259911, [3488] = 259913, [3490] = 259912,
}
-- Rang de chaque boss dans son instance ; autres boss du même combat (Whitemane et Mograine, Rend et Gyth)
local turn = {}
ns.ENCOUNTER_ALSO = {}
for enc, npc in pairs(ns.ENCOUNTER_BOSS) do turn[npc] = enc end
do
  local n = 0
  for enc, list in (ns.ENCOUNTERS or ""):gmatch("(%d+):([%d,]+)") do
    enc, n = tonumber(enc), n + 1
    for id in list:gmatch("%d+") do
      id = tonumber(id)
      if not turn[id] then turn[id] = n end
      if not ns.ENCOUNTER_BOSS[enc] then ns.ENCOUNTER_BOSS[enc] = id
      elseif ns.ENCOUNTER_BOSS[enc] ~= id then ns.ENCOUNTER_ALSO[enc] = ns.ENCOUNTER_ALSO[enc] or {}; table.insert(ns.ENCOUNTER_ALSO[enc], id) end
    end
  end
end
-- (combats vus en jeu dont le boss n'a pas de butin propre dans la base, donc absents d'EncounterData.lua ; numéros de la
-- table DungeonEncounter du client Forever, wago.tools ; relevés le 20/12/2026) : garde Fengus, dame Illucia Barov, le
-- Voracien, Morphaz (et Hazzas), Tisserand, suzerain Mugg, dresseuse Ashka, Serre-neigeuse, Vitrix
-- (ajoutés après le rang des boss : leur place dans le donjon reste celle de la liste ci-dessus)
for enc, npc in pairs({ [364] = 14321, [2806] = 10502, [2812] = 10507, [3586] = 5719, [3587] = 5720, [3451] = 258968, [3453] = 259281, [3597] = 262297, [3600] = 272561 }) do
  if not ns.ENCOUNTER_BOSS[enc] then ns.ENCOUNTER_BOSS[enc] = npc end
end
ns.ENCOUNTER_ALSO[3586] = ns.ENCOUNTER_ALSO[3586] or { 5722 } -- (Morphaz et Hazzas : un seul combat)
function ns.BossTurn(npc) return turn[npc] end
-- Ribbly Fermevanne n'a pas de butin dans la base, donc pas de nom : celui du jeu (anglais, et français officiel)
if ns.ITEMS_NPC and not ns.ITEMS_NPC[9543] then ns.ITEMS_NPC[9543] = "Ribbly Screwspigot" end
if ns.ITEMS_NPC_FR and not ns.ITEMS_NPC_FR[9543] then ns.ITEMS_NPC_FR[9543] = "Ribbly Fermevanne" end -- nil : pas un combat numéroté par le jeu
-- Les cinq autres trolls du temple d'Atal'Hakkar (avec Zul'Lor, ils gardent l'autel de Jammal'an) : pas de butin propre
-- dans la base, donc pas de nom ; même nom en anglais et en français
for npc, name in pairs({ [5712] = "Zolo", [5713] = "Gasher", [5714] = "Loro", [5715] = "Hukku", [5717] = "Mijan" }) do
  if ns.ITEMS_NPC and not ns.ITEMS_NPC[npc] then ns.ITEMS_NPC[npc] = name end
end
-- Butin d'un autre boss que ce boss laisse aussi tomber : l'ensemble Atal'ai tombe sur les six trolls de l'autel, pas
-- seulement sur Zul'Lor (Wowhead Forever, « Lâché par » des six pièces : les six trolls, 20/12/2026)
ns.BOSS_LOOT_ALSO = { [5712] = 5716, [5713] = 5716, [5714] = 5716, [5715] = 5716, [5717] = 5716 }
-- Deux PNJ pour un même combat : les recettes de l'un vont aussi sur la page de l'autre (le palefroi gangrené devient
-- le destrier de l'ombre à Ombrecroc)
ns.BOSS_TWIN = { [3865] = { 3864 } }
-- Butin d'un boss qui n'est ni équipement noté ni recette (chemises, cartouchière) : montré à la fin de sa page
-- (Wowhead Forever, « Lâché par », 20/12/2026 : Fineous Sombrevire 80 / 5407, docteur Theolen Krastinov 108 / 16459,
-- Ribbly Fermevanne 1058 / 4941)
ns.BOSS_OTHER_LOOT = { [9056] = { 11840 }, [11261] = { 14617 }, [9543] = { 2663 } }

-- Ordre de passage dans le donjon (demandé le 14/12/2026 : « boss dans le sens du donjon ») pour les instances où celui du
-- jeu ne suffit pas : boss rares, invoqués ou sans combat numéroté, ou numéros qui ne suivent pas le chemin. Rares : là où
-- ils apparaissent ; invoqués : là où on les appelle ; PNJ de butin sans place connue : à la fin. Sources, relevées le
-- 14/12/2026 : warcraft.wiki.gg (pages des donjons Classic, plans et parcours), Wowhead Classic (pages des PNJ et guide de
-- Stratholme), et pour les donjons propres à Forever les guides de Warcraft Tavern (warcrafttavern.com/forever/guides) et
-- de method.gg (method.gg/wow-forever/dungeons)
ns.BOSS_PATH = {
  [209] = { 3914, 3865, 3886, 3887, 4278, 4279, 3872, 4274, 3927, 4275 }, -- Ombrecroc
  [491] = { 6168, 4424, 4428, 4420, 4842, 4422, 4425, 4421 }, -- Kraal de Tranchebauge
  [717] = { 1696, 1666, 1717, 1720, 1663, 1716, 1706 }, -- La Prison
  [718] = { 3671, 3653, 3669, 3670, 5912, 3674, 3673, 5775, 5762, 3654 }, -- Cavernes des Lamentations
  [721] = { 7361, 7079, 6235, 6229, 6228, 7800 }, -- Gnomeregan
  [1176] = { 10082, 10080, 7795, 7273, 8127, 7272, 7271, 10081, 7274, 7796, 7275, 7604, 7267, 7797, 7268 }, -- Zul'Farrak
  -- Uldaman (30/12/2026) : les gardiens de pierre passent devant Archaedas, la porte du temple ne s'ouvre qu'après eux
  -- (script d'instance de cMaNGOS, instance_uldaman.cpp : TYPE_ALTAR_EVENT ouvre GO_TEMPLE_DOOR)
  [1337] = { 6910, 6906, 6907, 6908, 7228, 7023, 7206, 7291, 4854, 4857, 2748 },
  [1477] = { 5708, 8580, 5716, 5710, 5711, 5721, 5709, 8443 }, -- Temple d'Atal'Hakkar
  [1581] = { 634, 1729, 644, 3586, 642, 643, 4416, 622, 1763, 636, 646, 657, 645, 647, 639 }, -- Mortemines
  [1584] = { 9018, 9025, 9319, 9027, 9028, 9029, 9030, 9031, 9032, 16059, 9024, 9017, 9041, 9042, 9438, 9056, 9016, 9033,
    8983, 9537, 9502, 9499, 9156, 8923, 9034, 9938, 8929, 9019 }, -- Profondeurs de Rochenoire
  [2057] = { 10506, 10503, 11622, 14516, 10433, 10432, 16118, 10508, 10505, 11261, 10901, 10504, 1853 }, -- Scholomance
  [2100] = { 13282, 12258, 13601, 12236, 12237, 12225, 12203, 13596, 12201 }, -- Maraudon
  [16544] = { 247126, 247032, 246008, 245999, 246003, 246016, 246017, 246020 }, -- Cité de Dalaran
  [16611] = { 250483, 250660, 256035, 250631, 256097, 250657, 250618, 250622 }, -- Ruines de Lordaeron
  [16732] = { 260322, 260800, 260325, 260326 }, -- Site de fouilles des Paluns
  [16919] = { 261306, 261316, 261311, 261319 }, -- Salle des Thanes
  [9007961] = { 3983, 6488, 6490, 6489, 4543, 14693 }, -- Monastère écarlate, cimetière
  [9007964] = { 4542, 3976, 3977, 4303 }, -- Monastère écarlate, cathédrale
  [9015831] = { 9219, 9218, 9196, 9217, 9236, 9237, 16080, 9596, 10376, 10596, 10584, 9736, 10220, 10268, 9718, 9568,
    10263 }, -- Pic Rochenoire inférieur
  [9015832] = { 9816, 10264, 10509, 10899, 10339, 10429, 10430, 16042, 10363 }, -- Pic Rochenoire supérieur
  [9020171] = { 10393, 11058, 14684, 10558, 10516, 10808, 11032, 11120, 10997, 10811, 10812, 11143 }, -- Stratholme, côté vivant
  -- Hache-tripes (18/12/2026, warcraft.wiki.gg « Warpwood Quarter », « Capital Gardens », « Gordok Commons », et la
  -- place de chaque boss sur la carte, forever-db) : est, Pusillin poursuivi dès l'entrée, Lethtendris et Pimgib en
  -- haut, Hydrogénos, Zevrim, puis Alzzin tout en bas, où l'on invoque Isalien ; ouest, Tendris garde l'entrée, Illyanna
  -- dans la cour, Kalendris, Tsu'zee (rare), Immol'thar puis le prince, Hel'nurath invoqué ; nord, les gardes dans
  -- l'ordre du chemin (Mol'dar, Kreeg, Fengus, Slip'kik, Kromcrush), Cho'Rush et le roi Gordok au fond
  [9025571] = { 14354, 14327, 14349, 13280, 11490, 11492, 16097 },
  [9025572] = { 11489, 11488, 11487, 11467, 11496, 11486, 14506 },
  [9025573] = { 14326, 14322, 14321, 14323, 14325, 14324, 11501 },
  [16554] = { 247195, 247206, 247209, 247198, 247207, 247234, 247231 }, -- Repaire des Noiregueules (le Béhémoth garde la descente vers Varrox)
}
-- Hache-tripes nord : le butin rangé sous Cho'Rush est celui du coffre du tribut (objets 18475 à 18500 : warcraft.wiki.gg
-- « Gordok Commons », partie « Tribute run ») ; on le dit dans sa fiche
if ns.BOSS_DESC and not ns.BOSS_DESC[14324] then
  ns.BOSS_DESC[14324] = { "Son butin est celui du coffre du tribut : ne tue que le roi Gordok, chaque garde laissé en vie y ajoute un objet.",
    "His loot is the tribute chest: kill only King Gordok, each guard left alive adds an item." }
end
-- (« Fragment de la Gangrevigne », quête de Hache-tripes ajoutée : module Quêtes, InstQuestsForever.lua)
local pathRank = {}
for zid, list in pairs(ns.BOSS_PATH) do
  local r = {}
  for i, npc in ipairs(list) do r[npc] = i end
  pathRank[zid] = r
end
-- Rang d'un boss dans le sens du donjon : l'ordre de passage relevé, sinon celui du jeu ; nil : inconnu (à la fin)
function ns.BossPathRank(zid, npc)
  local r = pathRank[zid]
  if r and r[npc] then return r[npc] end
  local t = turn[npc]
  return t and (r and 1000 + t or t)
end

-- Boss « sautés » (encore debout alors qu'un boss plus loin est tombé) : pas entre boss qu'on fait dans l'ordre qu'on
-- veut, ni à cause d'un boss qu'on peut tuer à tout moment (14/12/2026 : Maleki « sauté » à Stratholme UD après le
-- forgelame de la Garde noire). Sources, relevées le 15/12/2026 : warcraft.wiki.gg (pages des donjons, des raids et des
-- PNJ), guides Forever de Warcraft Tavern (warcrafttavern.com/forever/guides) et de method.gg ; Profondeurs des Saisons :
-- games.gg et timesaver.gg (« pas d'ordre fixe »)
-- Boss qu'on fait dans l'ordre qu'on veut les uns par rapport aux autres (un boss peut être dans plusieurs groupes ; deux
-- boss d'un même groupe ne se rendent jamais « sautés »)
-- Boss dont le butin est connu (NPC_LOOT) mais rangé sous un autre boss dans la base : montrés quand même sur la page du
-- donjon (20/12/2026, relecture avant suppression : Snowtalon et Vitrix, Data/Dungeons/ShapersTerrace.lua de OneForAll -
-- Forever, GPL-3 ; le Voracien et dame Illucia Barov, Morphaz et Hazzas : warcraft.wiki.gg, pages des donjons Classic)
ns.BOSS_SHOWN = {
  [1584] = { 9543 }, -- Profondeurs de Rochenoire : Ribbly Fermevanne (sa tête, pour la quête de la taverne)
  [16842] = { 262716 }, -- Bastion Krol'dok : Kroog (rare)
  [16667] = { 262297, 272561 }, -- La terrasse du Façonneur
  [2057] = { 10507, 10502 }, -- Scholomance
  [1477] = { 5719, 5722, 5712, 5713, 5714, 5715, 5717 }, -- Temple d'Atal'Hakkar : dragons, et les trolls de l'autel
}
ns.BOSS_FREE = {
  [717] = { { 1663, 1666 }, { 1663, 1717 }, { 1663, 1716 } }, -- La Prison : aile gauche (Dextren) ou aile droite d'abord
  [718] = { { 3671, 3669, 3670, 3673, 3674, 5775 } }, -- Cavernes des Lamentations : seigneurs crocs, Skum, Verdan (branches est et ouest)
  [1176] = { { 7795, 8127, 7272, 7271, 7796, 7275 }, { 7795, 8127, 7272, 7271, 7267, 7797 } }, -- Zul'Farrak : un grand cercle
  [1581] = { { 645, 647 }, { 645, 639 } }, -- Mortemines : Cookie, facultatif
  [1584] = { { 9018, 9025, 9319, 9024, 9017, 9041, 9056, 9016, 9033, 8983, 9502, 9499 }, { 8929, 9019 } }, -- Profondeurs de Rochenoire
  [2057] = { { 10508, 10505, 11261, 10901, 10504 }, { 10508, 1853 } }, -- Scholomance : les salles avant Gandling ; Ras, à côté
  [2100] = { { 13282, 13601, 12225 }, { 13282, 12236, 12225 }, { 12258, 13601, 12225 }, { 12258, 12236, 12225 }, -- Maraudon : ailes orange et violette
    { 12203, 13596, 12201 } },
  [2717] = { { 12118, 11982 } }, -- Cœur du Magma : Lucifron se passe
  [3456] = { { 15956, 15953, 15952, 15954, 15936, 16011, 16061, 16060, 16064, 16028, 15931, 15932, 15928 } }, -- Naxxramas : les quatre quartiers, dans l'ordre qu'on veut (des portes dans chacun)
  [9020172] = { { 10436, 10437, 10438 } }, -- Stratholme UD : les trois ziggourats
  [9025573] = { { 14326, 14322 }, { 14324, 11501 } }, -- Hache-tripes nord : Mol'dar et Kreeg, Cho'Rush et le roi Gordok
  [16544] = { { 246008, 245999, 246003, 246017 } }, -- Cité de Dalaran
  [16550] = { { 258924, 260042 } }, -- La cité Submergée : les deux perles
  [16554] = { { 247195, 247206, 247209, 247198, 247207, 247231 }, { 247195, 247206, 247209, 247198, 247231, 247234 } }, -- Repaire des Noiregueules
  [16597] = { { 250070, 250081, 257638, 249787, 253861, 250074, 250076, 250075, 250077 } }, -- Sommet d'Hyjal : les trois ailes, dans l'ordre qu'on veut
  [16620] = { { 255391, 255997 }, { 255997, 256236, 257016 }, { 255997, 256236, 255702 } }, -- Prison d'Alcaz
  [16667] = { { 253201, 261812, 261813, 262127, 261974, 261993, 262081 } }, -- La terrasse du Façonneur
  [16871] = { { 259866, 259907, 259904, 259902, 259867, 259911, 259906, 259912 } }, -- Les profondeurs des Saisons : l'entrée choisit le premier
}
-- Boss qu'on peut tuer à tout moment de la course (invoqués, facultatifs, qui errent ou qui changent de place)
ns.BOSS_ANYTIME = {
  [259913] = true, -- Profondeurs des Saisons : Umbrinoth, boss caché facultatif (Sonya ramenée à la vie après sa mort)
  [3653] = true, -- Cavernes des Lamentations : Kresh, qui erre dans l'eau
  [7361] = true, -- Gnomeregan : Grubbis (événement d'Emi Courtemèche)
  [7356] = true, -- Souilles de Tranchebauge : Plaiedevase (escorte de Belnistrasz)
  [7273] = true, -- Zul'Farrak : Gahz'rilla (maillet), avant ou après la bataille de la pyramide
  [8580] = true, [8443] = true, -- Temple d'Atal'Hakkar : Atal'alarion (statues), avatar d'Hakkar (événement)
  [16059] = true, [9537] = true, -- Profondeurs de Rochenoire : Theldren (bannière), Hurley Souffle-noir (tonneaux)
  [10506] = true, [16118] = true, [10433] = true, [10432] = true, -- Scholomance : Kirtonos, Kormok, Marduk, Vectus
  [16080] = true, [10584] = true, -- Pic Rochenoire inférieur : Mor Sabot-gris, Urok Hurleruine (invoqués)
  [16042] = true, -- Pic Rochenoire supérieur : seigneur Valthalak
  [11120] = true, [11143] = true, -- Stratholme vivante : marteleur (plans), postier Malown (boîtes aux lettres)
  [11121] = true, -- Stratholme UD : forgelame de la Garde noire (plans)
  [10435] = true, -- Stratholme UD : le magistrat Barthilas, au début, s'enfuit jusqu'à l'abattoir quand il vous voit
  [16097] = true, -- Hache-tripes est : Isalien
  [14506] = true, -- Hache-tripes ouest : seigneur Hel'nurath (rituel du destrier de l'effroi)
  [247032] = true, -- Cité de Dalaran : Lyn l'Ignorée (secrète)
  [263886] = true, -- La cité Submergée : élémentaire primordial (invoqué, facultatif)
  [256035] = true, [250631] = true, -- Ruines de Lordaeron : Viktor l'Infâme (cheminée), l'Abandonné (statue)
}
local freeWith = {}
for zid, sets in pairs(ns.BOSS_FREE) do
  local t = {}
  for _, set in ipairs(sets) do
    for _, a in ipairs(set) do
      t[a] = t[a] or {}
      for _, b in ipairs(set) do if a ~= b then t[a][b] = true end end
    end
  end
  freeWith[zid] = t
end
-- Deux boss d'une instance qu'on fait dans l'ordre qu'on veut l'un par rapport à l'autre
function ns.BossFreeOrder(zid, a, b)
  local t = freeWith[zid]
  return t and t[a] and t[a][b] or false
end
-- Rang qui compte pour « sauté » : nil pour un boss sans combat numéroté ou qu'on tue à tout moment
function ns.BossSkipRank(zid, npc)
  if not turn[npc] or ns.BOSS_ANYTIME[npc] then return nil end
  return ns.BossPathRank(zid, npc)
end

-- Boss rares : ils n'apparaissent pas à chaque passage (« boss rare à différencier », 11/12/2026, capture d'Échine-de-pierre).
-- Le rang « rare » du jeu ne suffit pas : Edwin VanCleef ou Timmy le Cruel le portent et sont toujours là. Source : guides des
-- donjons WoW Forever de Warcraft Tavern (warcrafttavern.com/forever/guides), recoupés avec ce rang, relevés le 11/12/2026.
local RARE = { [3586] = true, [3872] = true, [4425] = true, [4842] = true, [1720] = true, [5912] = true, [6228] = true, [7354] = true, -- Mortemines … Souilles
  [6488] = true, [6489] = true, [6490] = true, [10080] = true, [10081] = true, [10082] = true, [12237] = true, [8923] = true, -- Monastère, Zul'Farrak, Maraudon, Rochenoire
  [9217] = true, [9218] = true, [9219] = true, [9596] = true, [9718] = true, [10263] = true, [10376] = true, [10509] = true, -- Pic Rochenoire
  [10393] = true, [10558] = true, [10809] = true, [11467] = true, -- Stratholme, Hache-tripes
  [261993] = true } -- La terrasse du Façonneur : le roi Op (rare d'après warcraft.wiki.gg « Shaper's Terrace (instance) », 15/12/2026)
function ns.IsRareBoss(npc) return RARE[npc] == true end
-- L'étoile des ennemis rares, celle que le jeu pose sur le portrait de la cible
ns.RARE_ATLAS = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star"
function ns.RareMark(size) return string.format("|A:%s:%d:%d|a", ns.RARE_ATLAS, size or 14, size or 14) end

-- Instance où tu es d'après le numéro de carte du jeu (zones sans nom dans le client), sinon nil
function ns.InstanceByMap()
  if not GetInstanceInfo then return nil end
  local ok, map = pcall(function() return (select(8, GetInstanceInfo())) end)
  if not (ok and ns.isNum(map)) then return nil end
  for id, info in pairs(ns.INSTANCE_INFO) do if info.map == map then return id end end
end

-- « dès le 10/12/2026 » ou « date non annoncée » ; ouverture à heure précise : jour de l'ouverture dans ton fuseau
function ns.OpenDateText(d)
  local dt = type(d) == "table" and d.date or d
  if not dt then return "disponible" end
  if dt == LATER then return "prochaine mise à jour (date non annoncée)" end
  local o = ns.OPEN_AT and ns.OPEN_AT[dt]
  if o then return "dès le " .. ns.Date("%d/%m/%Y", o.at) end
  local y, m, dd = tostring(dt):match("(%d+)-(%d+)-(%d+)")
  if not y then return tostring(dt) end
  return "dès le " .. dd .. "/" .. m .. "/" .. y
end

local function instName(zid)
  local info = ns.INSTANCE_INFO[zid]
  if wingOf[zid] then return info[4] end
  -- (nom écrit par nous quand le jeu n'en donne pas, Sommet d'Hyjal et Profondeurs des Saisons : en anglais dans
  -- l'interface anglaise, comme les noms que donne le jeu)
  return (ns.ZoneName and ns.ZoneName(zid)) or (info and (ns.Tr and ns.Tr(info[4]) or info[4])) or ("Zone " .. zid)
end
ns.InstanceName = instName

-- Index : zone instanciée -> { bosses = { npc -> {ids} }, quests = { qid -> {ids} }, ids = {}, date = plus tôt }
local index
-- Objets que la base range « zone 0 » (boss ou monstre sans instance connue) : leur instance, d'après le donjon où ces
-- PNJ se trouvent (relecture avant suppression de l'ancien journal des donjons, 20/12/2026 ; même donjon dans ses
-- pages et sur Wowhead Forever) : Izha'Rel et Tor'Rel (terrasse du Façonneur), Ashka, Toof et Kroog (bastion
-- Krol'dok), Umbra (cité Submergée), l'âme en peine poudreuse (Zul'Farrak),
-- Pusillin (Hache-tripes ; Wowhead Forever : Babiole d'obsidienne et Spallières de démonrapide, « Lâché par Pusillin »)
local ZONE_FIX = { [14354] = 2557, [261811] = 16667, [259281] = 16842, [264773] = 16842, [262716] = 16842, [264172] = 16550, [10081] = 1176 }
-- Source d'un objet, avec son instance quand la base dit « zone 0 »
function ns.InstanceSource(_, src)
  if type(src) ~= "string" or not src:find("^d:0:") then return src end
  local npc = tonumber(src:match("^d:0:(%d+)")) or 0
  local z = ZONE_FIX[npc]
  return z and ("d:" .. z .. ":" .. npc) or src
end
local function indexAdd(index, id, raw)
  -- Lu sur la ligne brute (deux derniers champs : la date et la source), sans garder une seule fiche d'objet en mémoire
  local date, src = nil, nil
  if type(raw) == "string" then date, src = raw:match("|([^|]*)|([dq]:%d[^|]*)$") end
  if not src then return end
  if ns.CampSource then src = ns.CampSource(id, src) end -- (la quête de ton camp, comme sur la fiche)
  src = ns.InstanceSource(id, src)
  local t, a, b = ns.ParseSource(src)
  local zid = tonumber(a)
  if not (zid and (ns.INSTANCES[zid] or ns.INSTANCE_INFO[zid])) then return end
  local key = tonumber(b) or 0
  -- Zone à ailes : l'objet va dans l'aile de son boss ou de sa quête (toutes si elle n'est pas rangée)
  for _, wz in ipairs(wingsFor(zid, t, key) or { zid }) do
    local z = index[wz]
    if not z then z = { zid = wz, bosses = {}, quests = {}, ids = {}, open = false, date = nil }; index[wz] = z end
    local bucket = t == "d" and z.bosses or z.quests
    -- Monstre nommé qui n'est pas un boss du chemin relevé (Mopes, Matriarche Toiletunnel… placés dans leur donjon par
    -- WoWSims le 18/12/2026) : son butin va avec les monstres de l'instance ; l'infobulle garde son nom
    local k = key
    if t == "d" and k > 0 and pathRank[wz] and not pathRank[wz][k] then k = 0 end
    bucket[k] = bucket[k] or {}
    table.insert(bucket[k], id)
    z.ids[#z.ids + 1] = id
    if date == "" then z.open = true
    elseif not z.date or date < z.date then z.date = date end
  end
end
function ns:InstanceIndex()
  if index then return index end
  local t = {}
  for id, raw in pairs(ns.ITEMS_DB or {}) do indexAdd(t, id, raw) end
  index = t
  return index
end
-- Dressé au fil des images après la connexion (ns:WarmRanks, Items.lua) : rien à attendre en entrant dans un donjon
ns._InstanceWarm = { add = indexAdd, done = function(t) index = index or t end }

-- Raid (et non donjon) : les ailes à 10 joueurs (Pic Rochenoire supérieur) restent avec les donjons
function ns.IsRaidInstance(zid)
  local info = ns.INSTANCE_INFO[zid]
  if info and info.dungeon then return false end
  return (ns.INSTANCES[zid] == 2) or (info and info[3] > 5) or false
end

-- Instance ouverte aujourd'hui ? Renvoie ouverte, date d'ouverture (si fermée) ; nil si l'index ne la connaît pas.
-- Ne dépend que du jour : qui ne veut que l'ouverture n'a pas à calculer les gains (InstanceList)
function ns:InstanceOpen(zid, today)
  local z = self:InstanceIndex()[zid]
  if not z then return nil end
  today = today or ns.ContentToday()
  local announced = ns.INSTANCE_OPEN[ns.WingParent(zid)]
  local open
  if announced then open = announced <= today
  else open = z.open or (z.date ~= nil and z.date <= today) end
  return open, (not open) and (announced or z.date) or nil
end

-- Liste des instances triée par niveau, avec l'état d'ouverture et le nombre d'améliorations pour le joueur
function ns:InstanceList()
  local c = self._instList
  local today = ns.ContentToday()
  if c and c.gen == self.valGen and c.day == today then return c.list end
  local out = {}
  for zid, z in pairs(self:InstanceIndex()) do
    local info = ns.INSTANCE_INFO[zid] or { 60, 60, ns.INSTANCES[zid] == 2 and 40 or 5 }
    local open, when = self:InstanceOpen(zid, today)
    local ups, best, bestPct = 0, 0, 0
    for _, id in ipairs(z.ids) do
      local d = ns.DBItem(id)
      if d and self:CanWear(d, math.max(info[1], self:PlayerInfo().level)) then
        local diff, pct = self:UpgradeGain("wfo:" .. id)
        if diff and diff > 0.05 then ups = ups + 1; if diff > best then best = diff end; bestPct = math.max(bestPct, pct or 0) end
      end
    end
    out[#out + 1] = { zid = zid, name = instName(zid), min = info[1], max = info[2], size = info[3],
      raid = ns.IsRaidInstance(zid), open = open, date = when,
      count = #z.ids, ups = ups, best = best, bestPct = bestPct }
  end
  table.sort(out, function(a, b)
    if a.raid ~= b.raid then return not a.raid end
    if a.min ~= b.min then return a.min < b.min end
    return a.name < b.name
  end)
  self._instList = { gen = self.valGen, day = today, list = out }
  return out
end

-- Contenu d'une instance : boss (et leur butin) puis quêtes, chaque objet avec son gain pour la spé
function ns:InstanceContent(zid)
  -- Mis en cache (molette, portraits et clics redessinent souvent la page ; un raid compte des centaines d'objets)
  local key = self:GetProfileKey()
  local c = self._instContent
  if not c or c.gen ~= self.gen or c.key ~= key then c = { gen = self.gen, key = key, z = {} }; self._instContent = c end
  if c.z[zid] then return c.z[zid] end
  local res = self:_InstanceContent(zid)
  c.z[zid] = res
  return res
end

-- Objets équipables de la base, avec ce qu'ils t'apportent : { d, wear, gain, pct }, le plus utile d'abord
function ns:GearEntries(ids)
  local list = {}
  for _, id in ipairs(ids) do
    local d = ns.DBItem(id)
    if d then
      local wear = self:CanWear(d, 60)
      local diff, pct
      if wear then diff, pct = self:UpgradeGain("wfo:" .. id) end
      -- (29/12/2026, capture : des objets sans chiffre) comparé mais moins bien : son écart se dit aussi ; déjà sur toi : « porté »
      local worn = false
      if wear and diff == nil and not self:IsBlocked(id) then
        local ok, _, _, where = pcall(self.CompareToEquipped, self, "wfo:" .. id)
        worn = ok and where == "porté"
      end
      list[#list + 1] = { d = d, wear = wear, gain = diff or 0, pct = pct or 0, known = diff ~= nil, worn = worn }
    end
  end
  table.sort(list, function(a, b)
    if a.wear ~= b.wear then return a.wear end
    if a.gain ~= b.gain then return a.gain > b.gain end
    if a.d.ilvl ~= b.d.ilvl then return a.d.ilvl > b.d.ilvl end
    return a.d.id < b.d.id
  end)
  return list
end

function ns:_InstanceContent(zid)
  local z = self:InstanceIndex()[zid]
  if not z then return {} end
  local groups = {}
  local function entries(ids) return self:GearEntries(ids) end
  -- Noms des boss dans la langue du jeu, demandés au client (PNJ propres à WoW Forever sans traduction connue)
  if ns.ResolveNpcNames then
    local need = {}
    for npc in pairs(z.bosses) do if ns.ITEMS_NPC and ns.ITEMS_NPC[npc] then need[#need + 1] = npc end end
    pcall(ns.ResolveNpcNames, ns, need)
  end
  -- Butin que ce boss partage avec d'autres (NPC_LOOT : objets rangés sous un autre boss de la salle, comme le butin
  -- commun des professeurs de Scholomance), ajouté à son propre butin, sans doublon
  local function withShared(npc, ids)
    if not npc or npc <= 0 then return ids end
    local out, seen = {}, {}
    for _, id in ipairs(ids) do if not seen[id] then seen[id] = true; out[#out + 1] = id end end
    local more = tostring((ns.NPC_LOOT or {})[npc] or "")
    local also = ns.BOSS_LOOT_ALSO[npc]
    if also then more = more .. "," .. tostring((ns.NPC_LOOT or {})[also] or "") end
    for id in more:gmatch("%d+") do
      id = tonumber(id)
      if not seen[id] and (ns.ITEMS_DB or {})[id] then seen[id] = true; out[#out + 1] = id end
    end
    return out
  end
  for npc, ids in pairs(z.bosses) do
    ids = withShared(npc, ids)
    -- (PNJ -1 : butin d'un boss récent que personne n'a encore relié à son boss, rangé avant les monstres)
    groups[#groups + 1] = { kind = "boss", npc = npc, name = ns.NpcName(npc) or (npc == -1 and "Boss pas encore connu" or "Monstres de l'instance"),
      items = entries(ids) }
  end
  -- Boss du chemin sans butin connu (gardes Fengus et Slip'kik, Pusillin…) : montrés quand même, à leur place (18/12/2026 :
  -- « boss manquants » à Hache-tripes)
  local extra = {}
  for _, npc in ipairs(ns.BOSS_PATH[zid] or {}) do extra[#extra + 1] = npc end
  for _, npc in ipairs(ns.BOSS_SHOWN[zid] or {}) do extra[#extra + 1] = npc end
  for _, npc in ipairs(extra) do
    if not z.bosses[npc] and ns.NpcName(npc) then
      -- (butin partagé avec un autre boss, rangé sous lui dans la base : celui que ce PNJ laisse aussi tomber)
      local ids = withShared(npc, {})
      groups[#groups + 1] = { kind = "boss", npc = npc, name = ns.NpcName(npc), items = entries(ids) }
    end
  end
  -- Boss nommés d'abord (dans le sens du donjon s'il est connu, puis plus gros butin en tête), « Monstres de
  -- l'instance » à la fin
  table.sort(groups, function(a, b)
    local ta, tb = ns.NpcName(a.npc) == nil, ns.NpcName(b.npc) == nil
    if ta ~= tb then return tb end
    if a.npc == -1 or b.npc == -1 then if a.npc ~= b.npc then return a.npc == -1 end end
    local oa, ob = ns.BossPathRank(zid, a.npc), ns.BossPathRank(zid, b.npc)
    if (oa == nil) ~= (ob == nil) then return oa ~= nil end
    if oa and oa ~= ob then return oa < ob end
    if #a.items ~= #b.items then return #a.items > #b.items end
    return a.npc < b.npc -- (à égalité, toujours le même ordre)
  end)
  local quests = {}
  for qid, ids in pairs(z.quests) do
    local title = ns.QuestTitle(qid, nil)
    if title and title:find("^Quête n° ") then title = nil end
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and select(2, pcall(C_QuestLog.IsQuestFlaggedCompleted, qid))
    quests[#quests + 1] = { kind = "quest", qid = qid, name = title or ("Quête n° " .. qid), done = done == true, items = entries(ids) }
  end
  table.sort(quests, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.qid < b.qid end)
  for _, q in ipairs(quests) do groups[#groups + 1] = q end
  return groups
end

-- Objets à date d'ouverture : { [objet] = date }, repérés une fois sur les lignes brutes (14e champ) sans lire les autres
local dated
function ns.DatedItems()
  if dated then return dated end
  dated = {}
  for id, raw in pairs(ns.ITEMS_DB or {}) do
    local dt = type(raw) == "string" and raw:match("|(%d+%-%d+%-%d+)|[^|]*$")
    if dt then dated[id] = dt end
  end
  return dated
end

-- Objets des prochaines mises à jour que la classe pourra porter au niveau 60, avec le gain pour la spé
function ns:UpcomingItems()
  local c = self._upcoming
  local today = ns.ContentToday()
  if c and c.gen == self.valGen and c.day == today then return c.list end
  local list = {}
  for id, dt in pairs(ns.DatedItems()) do
    local d = dt > today and ns.DBItem(id)
    -- (sans aucune source connue : souvent un objet du jeu que personne ne peut obtenir, « Eclat du Souilleur »)
    if d and d.loc and d.src ~= "" and self:CanWear(d, 60) then
      local diff, pct = self:UpgradeGain("wfo:" .. id)
      list[#list + 1] = { d = d, gain = diff or 0, pct = pct or 0 }
    end
  end
  table.sort(list, function(a, b)
    if a.d.date ~= b.d.date then return a.d.date < b.d.date end
    return a.gain > b.gain
  end)
  self._upcoming = { gen = self.valGen, day = today, list = list }
  return list
end

-- Quêtes d'une instance (InstQuestsData.lua, QuestieDB) pour ton camp, avec leur état et leurs récompenses.
-- state : done (rendue), log (dans ton journal), ok (tu peux la prendre), pre (une quête préalable manque),
--         low (niveau trop bas)
-- Quêtes de donjon répétables : le jeu ne les marque jamais faites ; on note leur rendu, par personnage
-- (Repaire des Noiregueules : « À la bouffe ! » 92067, « Bourses noiregueules » 96246)
ns.REPEAT_DUNGEON_QUESTS = { [92067] = true, [96246] = true }
local function questDone(qid)
  if ns.REPEAT_DUNGEON_QUESTS[qid] then
    local r = ns.ConfortChar().repQuests
    if type(r) == "table" and r[qid] then return true end
  end
  if not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return false end
  local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
  return ok and v == true
end
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "QUEST_TURNED_IN")
  f:SetScript("OnEvent", function(_, _, qid)
    if not (ns.isNum(qid) and ns.REPEAT_DUNGEON_QUESTS[qid]) then return end
    local c = ns.ConfortChar()
    c.repQuests = type(c.repQuests) == "table" and c.repQuests or {}
    c.repQuests[qid] = time()
  end)
end
local function questInLog(qid)
  if not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then return false end
  local ok, v = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
  return ok and ns.isNum(v) and v > 0
end
-- Noms anglais officiels des quêtes (interface en anglais) : tirés de la base des quêtes d'instance
local questEN
local function enTitle(qid)
  if not questEN then
    questEN = {}
    for _, list in pairs(ns.INST_QUESTS or {}) do
      for _, raw in ipairs(list) do
        local f = {}
        for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
        local id = tonumber(f[1])
        if id and f[12] and f[12] ~= "" then questEN[id] = f[12] end
        for cid, cn in (f[15] or ""):gmatch("(%d+)~([^;]*)") do
          cid = tonumber(cid)
          if cid and cn ~= "" and not questEN[cid] then questEN[cid] = cn end
        end
      end
    end
  end
  return questEN[qid]
end
ns.QuestTitleEN = enTitle

local titleAsked = {}
function ns.QuestTitle(qid, fallback)
  -- Interface en anglais : le nom anglais du jeu, même si le client est en français
  if ns.LANG == "en" then
    local id = tonumber(qid) or 0
    local en = (ns.QUEST_NAMES_EN and ns.QUEST_NAMES_EN[id]) or enTitle(id)
    if en then return en end
  end
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, v = pcall(C_QuestLog.GetTitleForQuestID, qid)
    if ok and ns.isStr(v) and v ~= "" then return v end
  end
  -- Titre pas encore donné par le jeu : celui de la base
  local known = fallback or (ns.KnownQuestName and ns.KnownQuestName(qid))
  if known then return known end
  -- Ni l'un ni l'autre (quête sans nom français dans la base) : le jeu va le chercher, une fois par quête ; le texte
  -- suivant (flèche, infobulle, liste) porte son vrai nom, dans la langue du jeu
  local id = tonumber(qid)
  if id and not titleAsked[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
    titleAsked[id] = true
    pcall(C_QuestLog.RequestLoadQuestByID, id)
  end
  return "Quête n° " .. qid
end

-- Quêtes de la base pour une zone ou une aile (celles d'une aile : rangées dans cette aile, ou dans aucune)
local function questRows(zid)
  local w = wingOf[zid]
  if not w then return (ns.INST_QUESTS or {})[zid] or {} end
  local out = {}
  for _, raw in ipairs((ns.INST_QUESTS or {})[w.parent] or {}) do
    local qid = tonumber(raw:match("^(%d+)|"))
    local l = qid and wingsFor(w.parent, "q", qid)
    local ok = false
    for _, v in ipairs(l or {}) do if v == zid then ok = true end end
    if ok then out[#out + 1] = raw end
  end
  return out
end
ns._InstQuestRows = questRows

-- Quête de classe (16e champ de la base : « PALADIN », « WARRIOR,PALADIN »…) : montrée à ces classes seulement
-- (relecture avant suppression de l'ancien journal des donjons, 20/12/2026 : les quêtes de classe faites dans un donjon)
local function forMyClass(cls)
  if not cls or cls == "" then return true end
  if not UnitClass then return true end
  local _, mine = UnitClass("player") -- (« UnitClass and UnitClass() » ne garderait que le nom)
  if not mine then return true end
  for c in cls:gmatch("[^,]+") do if c == mine then return true end end
  return false
end
ns._QuestForClass = forMyClass -- (tests)
-- withOther : aussi les quêtes de l'autre camp (other = true), pour les montrer à part
function ns:InstanceQuests(zid, withOther)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local lvl = UnitLevel and UnitLevel("player") or 60
  local rewards = {}
  for _, g in ipairs(self:InstanceContent(zid)) do if g.kind == "quest" then rewards[g.qid] = g end end
  local out, seen = {}, {}
  local byId = {}
  for _, raw in ipairs(questRows(zid)) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    local q = { qid = tonumber(f[1]), level = tonumber(f[2]) or 0, req = tonumber(f[3]) or 0, fac = f[4] ~= "" and f[4] or nil,
      npc = tonumber(f[5]), npcName = f[6] ~= "" and f[6] or nil, npcZone = tonumber(f[7]), pre = {}, obj = f[10] }
    -- Interface en anglais : objectif et donneur sous leur nom anglais officiel
    if ns.LANG == "en" then
      if f[13] and f[13] ~= "" then q.obj = f[13] end
      if f[14] and f[14] ~= "" then q.npcName = f[14] end
    end
    for p in (f[8] or ""):gmatch("%d+") do q.pre[#q.pre + 1] = tonumber(p) end
    -- Suite de quêtes : toutes les étapes dans l'ordre, celle-ci comprise
    if f[11] and f[11] ~= "" then
      q.chain = {}
      for cid, cname in f[11]:gmatch("(%d+)~([^;]*)") do
        cid = tonumber(cid)
        q.chain[#q.chain + 1] = { qid = cid, name = ns.QuestTitle(cid, cname), done = questDone(cid), cur = cid == q.qid }
        if cid == q.qid then q.step = #q.chain end
      end
      if #q.chain < 2 then q.chain = nil end
    end
    if q.qid then seen[q.qid] = true end -- (celle de l'autre camp aussi : ses récompenses ne la ramènent pas sans nom plus bas)
    q.class = f[16] ~= "" and f[16] or nil
    -- Réputation demandée (QuestieDB) : faction et rang (4 neutre … 8 exalté)
    local rf, rp = tostring(ns.QUEST_REP and q.qid and ns.QUEST_REP[q.qid] or ""):match("^(%d+):(%d+)$")
    if rf then
      rp = tonumber(rp)
      q.rep = { id = tonumber(rf), need = rp >= 42000 and 8 or rp >= 21000 and 7 or rp >= 9000 and 6 or rp >= 3000 and 5 or 4 }
    end
    -- Quête d'une autre classe : montrée avec celles de l'autre camp quand le joueur le demande (« Toutes les classes »)
    local mine = forMyClass(f[16])
    if not mine and withOther and ns.db and ns.db.questAllClasses then q.otherClass = true; mine = true end
    if q.qid and (not q.fac or not fac or q.fac == fac or withOther) and mine then
      q.other = q.fac and fac and q.fac ~= fac or nil
      q.name = ns.QuestTitle(q.qid, f[9])
      if q.npc and not (ns.LANG == "en" and f[14] and f[14] ~= "") then q.npcName = ns.NpcName(q.npc) or q.npcName end
      byId[q.qid] = q
      out[#out + 1] = q
    end
  end
  -- Quêtes à récompense connues des objets mais absentes de la base des quêtes
  for qid, g in pairs(rewards) do
    if not seen[qid] then out[#out + 1] = { qid = qid, level = 0, req = 0, pre = {}, name = g.name } end
  end
  for _, q in ipairs(out) do
    local g = rewards[q.qid]
    q.items = g and g.items or {}
    q.done = questDone(q.qid)
    q.inLog = not q.done and questInLog(q.qid)
    -- Préalables : il suffit d'en avoir rendu un (les listes mêlent souvent les versions Alliance et Horde)
    local preOk = #q.pre == 0
    for _, p in ipairs(q.pre) do if questDone(p) then preOk = true end end
    q.preNames = {}
    for _, p in ipairs(q.pre) do
      local other = byId[p]
      local fromChain
      for _, c in ipairs(q.chain or {}) do if c.qid == p then fromChain = c.name end end
      q.preNames[#q.preNames + 1] = { qid = p, name = other and other.name or ns.QuestTitle(p, fromChain), done = questDone(p) }
    end
    q.state = q.done and "done" or (q.inLog and "log") or ((q.req > lvl) and "low") or ((not preOk) and "pre") or "ok"
  end
  local order = { log = 1, ok = 2, pre = 3, low = 4, done = 5 }
  table.sort(out, function(a, b)
    if order[a.state] ~= order[b.state] then return order[a.state] < order[b.state] end
    if a.level ~= b.level then return a.level < b.level end
    return a.name < b.name
  end)
  return out
end

-- Réputation qui manque pour prendre la quête : « Demande honoré avec l'Aube d'argent », nil si elle est atteinte
local REP_NAME = { [4] = "neutre", [5] = "amical", [6] = "honoré", [7] = "révéré", [8] = "exalté" }
function ns.QuestRepText(q)
  local r = q and q.rep
  if not r then return nil end
  local cur = ns.FactionStanding and ns:FactionStanding(r.id)
  if cur and cur >= r.need then return nil end
  return string.format(ns.Tr("Demande %s avec %s"), ns.Tr(REP_NAME[r.need] or "?"), ns.FactionName(r.id) or ("faction " .. r.id))
end
-- Ligne à écrire dans la discussion du groupe (le joueur l'envoie lui-même) : « Quêtes de <donjon> : [nom], [nom]… »,
-- les quêtes que tu as ou peux prendre ; noms en clair entre crochets (un faux lien coloré serait refusé par le jeu)
function ns.QuestsChatLine(zid)
  local head = ((IsInRaid and IsInRaid()) and "/ra " or "/p ") .. string.format(ns.Tr("Quêtes de %s :"), ns.InstanceName(zid))
  local line, n = head, 0
  for _, q in ipairs(ns:InstanceQuests(zid)) do
    if q.state == "log" or q.state == "ok" or q.state == "pre" then
      local add = (n > 0 and ", " or " ") .. "[" .. tostring(q.name) .. "]"
      if #line + #add > 250 then line = line .. "…" break end
      line, n = line .. add, n + 1
    end
  end
  if n == 0 then line = line .. " " .. ns.Tr("aucune à prendre") end
  return line
end
-- Classes d'une quête de classe, en toutes lettres : « Paladin, Chaman »
function ns.QuestClassText(q)
  local t = {}
  for c in tostring(q and q.class or ""):gmatch("[^,]+") do t[#t + 1] = (LOCALIZED_CLASS_NAMES_MALE or {})[c] or c end
  return #t > 0 and table.concat(t, ", ") or nil
end

-- Nombre de quêtes de l'instance pour ton camp, et combien sont rendues (pour les cartes)
function ns:InstanceQuestCount(zid)
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  local n, done = 0, 0
  for _, raw in ipairs(questRows(zid)) do
    local qid, qf = raw:match("^(%d+)|[^|]*|[^|]*|([^|]*)|")
    if qid and (qf == "" or not fac or qf == fac) and forMyClass(raw:match("|([A-Z][A-Z,]*)$")) then
      n = n + 1
      if questDone(tonumber(qid)) then done = done + 1 end
    end
  end
  return n, done
end

---------------------------------------------------------------------------
-- Clés des donjons : ce qu'il faut pour entrer (need : obligatoire) ou ce qui ouvre un raccourci (pratique)
---------------------------------------------------------------------------
-- Objets, quêtes et camps d'après l'addon OneForAll - Forever (Data/DungeonKeys.lua, GPL-3.0-or-later, lui-même
-- d'après QuestieDB Forever) ; textes écrits pour FORGEVER. q : quêtes de la suite, pour les deux camps (all) ou un seul.
local KEY = {
  scarlet = { item = 7146, need = true,
    fr = "Dans le coffre derrière l'Arcaniste Doan, au fond de la Bibliothèque. Un seul membre du groupe qui l'a suffit.",
    en = "In the strongbox behind Arcanist Doan, at the back of the Library. One group member with it is enough." },
  skeleton = { item = 13704, need = true,
    fr = "Ouvre la grille de Scholomance. Une suite de quêtes de ton camp, des Maleterres de l'Ouest jusqu'à Gadgetzan.",
    en = "Opens the Scholomance gate. A quest chain for your faction, from the Western Plaguelands to Gadgetzan.",
    q = { A = { 5066, 5092, 5097, 5533, 5537, 5538, 5801, 5803, 5505 }, H = { 5093, 5096, 5098, 838, 964, 5514, 5802, 5804, 5511 } } },
  seal = { item = 12344, need = true,
    fr = "Ouvre le Pic supérieur. Le sceau et trois gemmes du Pic inférieur pour Vaelan, puis le sceau à forger auprès d'un dragon du marécage d'Âprefange.",
    en = "Opens Upper Blackrock Spire. The seal and three gems from Lower Blackrock Spire for Vaelan, then forge the seal at a dragon in Dustwallow Marsh.",
    q = { all = { 4742, 4743 } } },
  crescent = { item = 18249, need = true,
    fr = "Ouvre Hache-tripes Ouest et Nord. Pusillin la laisse tomber dans Hache-tripes Est : parle-lui et poursuis-le jusqu'à ce qu'il se batte.",
    en = "Opens Dire Maul West and North. Pusillin drops it in Dire Maul East: talk to him and chase him until he fights." },
  shadowforge = { item = 11000,
    fr = "Ouvre les portes d'Ombreforge : un raccourci dans les Profondeurs.",
    en = "Opens the Shadowforge gates: a shortcut in the Depths.", q = { all = { 3801, 3802 } } },
  prison = { item = 11140,
    fr = "Ouvre les cellules du quartier de détention. Sur le Grand Inquisiteur Gerstahn.",
    en = "Opens the cells of the Detention Block. Dropped by High Interrogator Gerstahn." },
  city = { item = 12382,
    fr = "Ouvre les grilles entre les deux moitiés de Stratholme. Sur le magistrat Barthilas.",
    en = "Opens the gates between the two halves of Stratholme. Dropped by Magistrate Barthilas." },
  workshop = { item = 6893,
    fr = "Ouvre l'entrée de l'Atelier et des portes de Gnomeregan. Sur l'Électrocuteur 6000.",
    en = "Opens the Workshop entrance and doors in Gnomeregan. Dropped by Electrocutioner 6000." },
  mallet = { item = 9240,
    fr = "Fait sonner le gong du bassin et appelle Gahz'rilla. Le maillet sacré est sur Qiaga la Gardienne, dans les Hinterlands ; il se consacre à l'autel en haut de Jintha'Alor.",
    en = "Rings the gong at the pool and summons Gahz'rilla. The Sacred Mallet is on Qiaga the Keeper in The Hinterlands; consecrate it at the altar atop Jintha'Alor." },
  scepter = { item = 17191,
    fr = "Ouvre le portail de l'entrée vers la Princesse Theradras.",
    en = "Opens the portal from the entrance to Princess Theradras.", q = { all = { 7044, 7046 } } },
  kroldok = { item = 267089,
    fr = "Pas besoin pour entrer. Tunk laisse tomber le moule ; un forgeron de ton camp en fait la clé.",
    en = "Not needed to enter. Tunk drops the mould; a smith of your faction turns it into the key.",
    q = { A = { 94980, 94981 }, H = { 94973, 94974 } } },
  dalaran = { item = 277507, need = true,
    fr = "Ouvre l'entrée des égouts de Dalaran, au bord du lac Lordamere. Elle vient avec une suite de quêtes de ton camp.",
    en = "Opens the Dalaran sewer entrance by Lordamere Lake. It comes with a quest chain for your faction.",
    q = { A = { 92432, 92458 }, H = { 544, 93680, 545, 92434, 96984 } } },
  -- Profondeurs des Saisons : la Broche des Gardiennes ouvre la prison de Vord'anaar (seconde moitié du raid) ; on
  -- l'obtient avec les 5 éclats corrompus de 5 boss (« Combine all shards found within the Barrow Deeps », infobulles de
  -- Wowhead Forever ; boss des éclats d'après ForeverDungeons 0.24.1, licence MIT), 20/12/2026
  barrow = { item = 277136, need = true, parts = { 277172, 277174, 277175, 277178, 277179 },
    fr = "Ouvre la prison de Vord'anaar, la seconde moitié du raid. Réunis les 5 éclats corrompus que laissent Chillhowl, Khalith la Tisseuse d'effroi, l'Ancien Griffenchevêtre, le Puits du chagrin et Amethrax, puis utilise un éclat pour les combiner.",
    en = "Opens the Vord'anaar Prison, the second half of the raid. Gather the 5 corrupted shards from Chillhowl, Khalith the Dreadspinner, Elder Tangleclaw, the Well of Sorrow and Amethrax, then use a shard to combine them." },
}
ns.DUNGEON_KEYS = {
  [9007963] = { KEY.scarlet }, [9007964] = { KEY.scarlet }, [2057] = { KEY.skeleton }, [9015832] = { KEY.seal },
  [9025572] = { KEY.crescent }, [9025573] = { KEY.crescent }, [1584] = { KEY.shadowforge, KEY.prison },
  [2017] = { KEY.city }, [9020171] = { KEY.city }, [9020172] = { KEY.city }, [721] = { KEY.workshop },
  [1176] = { KEY.mallet }, [2100] = { KEY.scepter }, [16842] = { KEY.kroldok }, [16544] = { KEY.dalaran },
  [16871] = { KEY.barrow },
}
-- Les clés d'une instance, pour toi : { item, need, text, have, qn (quêtes de ton camp), qd (faites), nextQ (la prochaine) }
function ns:DungeonKeys(zid)
  local out = {}
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  fac = fac == "Alliance" and "A" or (fac == "Horde" and "H" or nil)
  for _, k in ipairs(ns.DUNGEON_KEYS[tonumber(zid) or 0] or {}) do
    local e = { item = k.item, need = k.need and true or false, text = ns.FrEn(k.fr, k.en), have = ns:OwnedCount(k.item) > 0, qn = 0, qd = 0 }
    -- (morceaux à réunir : combien tu en as, toi, partout)
    if k.parts then
      e.pn, e.ph = #k.parts, 0
      for _, id in ipairs(k.parts) do if ns:OwnedCount(id) > 0 then e.ph = e.ph + 1 end end
    end
    for _, qid in ipairs(k.q and (k.q.all or (fac and k.q[fac])) or {}) do
      e.qn = e.qn + 1
      if questDone(qid) then e.qd = e.qd + 1 elseif not e.nextQ then e.nextQ = qid end
    end
    out[#out + 1] = e
  end
  return out
end
-- Entrée d'une instance sur la carte du monde (LieuxData.lua) : carte, x, y (de 0 à 100)
function ns.InstanceEntrance(zid)
  zid = tonumber(zid)
  for _, d in ipairs(ns.LIEUX and ns.LIEUX.entrees or {}) do
    for i = 4, #d do if d[i] == zid then return d[1], d[2], d[3] end end
  end
end
-- Les profondeurs des Saisons ont une porte au mont Hyjal et une au Berceau-de-l'Hiver, pour tout le monde : la plus proche
-- de toi (way : la mesure, mètres). Les autres instances à deux portes (porte de service, aile) gardent la première.
local ANY_DOOR = { [16871] = true }
function ns.InstanceDoor(zid, way)
  if not (ANY_DOOR[tonumber(zid)] and way) then return ns.InstanceEntrance(zid) end
  local best, far
  for _, d in ipairs(ns.LIEUX and ns.LIEUX.entrees or {}) do
    for i = 4, #d do
      if d[i] == tonumber(zid) then
        local w = way({ map = d[1], x = d[2], y = d[3] })
        if not far or w < far then best, far = d, w end
      end
    end
  end
  if best then return best[1], best[2], best[3] end
end
-- Nom d'une carte du jeu (gardé : la liste des donjons le relit à chaque lettre tapée dans la recherche)
local mapNames = {}
function ns._MapName(map)
  map = tonumber(map)
  if not map then return nil end
  if mapNames[map] == nil then
    local ok, info = pcall(C_Map.GetMapInfo, map)
    mapNames[map] = ok and type(info) == "table" and ns.isStr(info.name) and info.name ~= "" and info.name or false
  end
  return mapNames[map] or nil
end
-- Les clés d'une instance dans une infobulle (cartes de la page Donjons et raids, bouton « Clé » de sa fiche)
function ns._InstKeyTip(tt, zid)
  for _, k in ipairs(ns:DungeonKeys(zid)) do
    local ok, nm = pcall(C_Item.GetItemNameByID, k.item)
    if not (ok and ns.isStr(nm) and nm ~= "") then nm = ns:ItemLinkOrName(k.item) end
    tt:AddLine(" ")
    tt:AddDoubleLine((k.need and ns.FrEn("Clé obligatoire : ", "Key required: ") or ns.FrEn("Clé pratique : ", "Handy key: ")) .. nm,
      k.have and ns.FrEn("tu l'as", "you have it") or ns.FrEn("pas encore", "not yet"),
      1, 0.82, 0.3, k.have and 0.35 or 1, k.have and 1 or 0.6, k.have and 0.45 or 0.25)
    tt:AddLine(k.text, 0.85, 0.88, 0.92, true)
    if k.pn and not k.have then tt:AddLine(string.format(ns.FrEn("Éclats réunis : %d/%d", "Shards gathered: %d/%d"), k.ph, k.pn), 0.85, 0.88, 0.92) end
    if k.qn > 0 then
      local s = string.format(ns.FrEn("Quêtes de la clé : %d/%d", "Key quests: %d/%d"), k.qd, k.qn)
      if k.nextQ and not k.have then s = s .. ns.FrEn(" · prochaine : ", " · next: ") .. ns.QuestTitle(k.nextQ) end
      tt:AddLine(s, 0.85, 0.88, 0.92, true)
    end
  end
end

-- Sorts d'un boss (BossAbilitiesData.lua : numéros de ForeverDungeons, licence MIT) : { sort, … } dans l'ordre de la source ;
-- nom, icône et texte viennent du jeu
local abilCache = {}
function ns.BossAbilities(npc)
  local c = abilCache[npc or 0]
  if c then return c end
  c = {}
  for id in (ns.BOSS_ABILITIES and ns.BOSS_ABILITIES[npc or 0] or ""):gmatch("%d+") do c[#c + 1] = tonumber(id) end
  abilCache[npc or 0] = c
  return c
end
