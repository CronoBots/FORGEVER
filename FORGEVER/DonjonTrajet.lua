local _, ns = ...

-- Donjon étape par étape (30/12/2026) : le trajet d'un donjon, ses boss dans l'ordre de passage (ns.BOSS_PATH) et, entre
-- eux, les passages à connaître : porte qui s'ouvre à la mort d'un boss, objet à ramasser, clé, autel, canon.
-- Dessiné sur le plan du donjon (DonjonCarte.lua), qui montre l'étape en cours et avance quand un boss tombe.
--
-- Rien n'est affiché qui ne soit vérifiable. Trois donjons d'abord, montrés au joueur, puis les autres (plus bas) :
--   place de chaque passage : base cMaNGOS classic-db (GPL-3.0), table « gameobject », numéro de l'objet noté à chaque
--     ligne (liste : tools/donjon/objets_carte.py) ; même repère que les boss du plan (x vers l'est, y vers le sud) ;
--   ce qui ouvre quoi : scripts d'instance de cMaNGOS (mangos-classic, GPL-2.0, ScriptDevAI : instance_deadmines.cpp,
--     instance_zulfarrak.cpp, instance_uldaman.cpp), relevés le 30/12/2026, et warcraft.wiki.gg (pages « Deadmines
--     (Classic) », « Defias Cannon », « Executioner's Key », « Weegli Blastfuse », « Staff of Prehistoria »,
--     « Keystone (Uldaman) »), relevées le même jour. Textes écrits pour FORGEVER.
-- Ce qui a été laissé de côté faute de certitude sur Forever : le nombre de joueurs qu'il faut aux autels d'Uldaman.
--
-- Une étape : before ou after (le boss devant ou derrière lequel elle se place), kind (door, item, key, use, event),
-- x, y, item (objet du jeu à avoir : son icône et son nom viennent du jeu), fr et en (titre), dfr et den (quoi faire)
ns.DUNGEON_STEPS = {
  [1581] = { -- Mortemines
    { after = 644, kind = "door", x = 17524.1, y = 17258.1, fr = "Porte de l'usine", en = "Factory door", -- objet 13965
      dfr = "Elle s'ouvre à la mort de Rhahk'Zor.", den = "It opens when Rhahk'Zor dies." },
    { after = 643, kind = "door", x = 17603.6, y = 17357.0, fr = "Porte de la salle du mât", en = "Mast room door", -- 16400
      dfr = "Elle s'ouvre à la mort de Sneed.", den = "It opens when Sneed dies." },
    { after = 1763, kind = "door", x = 17646.5, y = 17235.2, fr = "Porte de la fonderie", en = "Foundry door", -- 16399
      dfr = "Elle s'ouvre à la mort de Gilnid.", den = "It opens when Gilnid dies." },
    { after = 1763, kind = "item", x = 17684.0, y = 17173.1, item = 5397, fr = "Poudre à canon", en = "Gunpowder", -- 17155
      dfr = "Ramasse-la dans le renfoncement : elle charge le canon.", den = "Pick it up in the alcove: it loads the cannon." },
    { after = 1763, kind = "use", x = 17726.3, y = 17174.2, fr = "Canon", en = "Cannon", -- 16398, devant la porte 16397
      dfr = "Tire avec la poudre : la porte des quais saute. Un voleur peut aussi la crocheter.",
      den = "Fire it with the gunpowder: the door to the docks blows open. A rogue can also pick its lock." },
  },
  [1176] = { -- Zul'Farrak
    { before = 7273, kind = "use", x = 15894.8, y = 15415.8, item = 9240, fr = "Gong du bassin", en = "Gong at the pool", -- 141832
      dfr = "Frappe-le avec le Marteau de Zul'Farrak : Gahz'rilla sort du bassin.", den = "Strike it with the Mallet of Zul'Farrak: Gahz'rilla rises from the pool." },
    { after = 7274, kind = "key", x = 15767.7, y = 15180.0, item = 8444, fr = "Cages des prisonniers", en = "Prisoners' cages", -- 141070 à 141074
      dfr = "La clé du bourreau les ouvre, en haut de la pyramide : le combat des marches commence.",
      den = "The Executioner's Key opens them, on top of the pyramid: the battle on the stairs begins." },
    { before = 7267, kind = "door", x = 15923.8, y = 15212.1, fr = "Porte du chef", en = "The chief's door", -- 146084
      dfr = "Après le combat des marches, demande au gobelin libéré de la faire sauter.",
      den = "After the battle on the stairs, ask the freed goblin to blow it up." },
  },
  [1337] = { -- Uldaman
    { after = 6908, kind = "item", x = 16953.8, y = 17422.7, item = 7733, fr = "Coffre de Baelog", en = "Baelog's chest", -- 123329
      dfr = "Prends-y le médaillon : avec la hampe que laisse Revelosh, il fait le Bâton de la préhistoire.",
      den = "Take the medallion: with the shaft Revelosh drops, it makes the Staff of Prehistoria." },
    { before = 7228, kind = "use", x = 16827.0, y = 17301.4, item = 7733, fr = "Salle des cartes", en = "Map chamber", -- 124371, porte 124372
      dfr = "Pose le Bâton de la préhistoire : la salle d'Ironaya s'ouvre.", den = "Place the Staff of Prehistoria: Ironaya's chamber opens." },
    { before = 4857, kind = "use", x = 16794.2, y = 16961.8, fr = "Autel des Gardiens", en = "Altar of the Keepers", -- 130511
      dfr = "Active-le en groupe : les gardiens de pierre s'éveillent. Eux vaincus, la porte du temple s'ouvre.",
      den = "Activate it as a group: the stone keepers awaken. Once they fall, the temple door opens." },
    { before = 2748, kind = "use", x = 16797.6, y = 16970.2, fr = "Autel d'Archaedas", en = "Altar of Archaedas", -- 133234
      dfr = "Active-le en groupe : Archaedas s'éveille.", den = "Activate it as a group: Archaedas awakens." },
    { after = 2748, kind = "door", x = 16778.5, y = 16929.0, fr = "Chambre forte", en = "The vault", -- 124369
      dfr = "Elle s'ouvre à la mort d'Archaedas : les Disques de Norgannon sont derrière.",
      den = "It opens when Archaedas dies: the Discs of Norgannon are behind it." },
  },
  -- Les autres donjons (30/12/2026, « oui » aux trois premiers) : même méthode. Scripts d'instance de cMaNGOS relevés :
  -- shadowfang_keep, blackfathom_deeps, razorfen_kraul, razorfen_downs, scarlet_monastery, wailing_caverns,
  -- sunken_temple, blackrock_depths, blackrock_spire, dire_maul, scholomance, stratholme ; warcraft.wiki.gg : « Lyceum »,
  -- « Viewing Room Key », « Disciple of Naralex ». Laissés sans passage faute de certitude : Gnomeregan, Maraudon,
  -- la Prison, Gouffre de Ragefeu, Monastère (cimetière, bibliothèque, armurerie), Pic Rochenoire inférieur, Hache-tripes
  -- nord, Stratholme côté vivant, et les donjons propres à Forever (aucune source ne décrit leurs passages).
  [209] = { -- Donjon d'Ombrecroc
    { after = 3914, kind = "door", x = 14907.6, y = 17309.2, fr = "Porte de la cour", en = "Courtyard door", -- 18895
      dfr = "Parle au prisonnier de la cellule : il t'ouvre la porte.", den = "Talk to the prisoner in the cell: he opens the door for you." },
    { after = 4274, kind = "door", x = 14900.5, y = 17195.7, fr = "Porte du sorcier", en = "Sorcerer's gate", -- 18972
      dfr = "À la mort de Fenrus, Arugal appelle des marcheurs du Vide : eux vaincus, elle s'ouvre.",
      den = "When Fenrus dies, Arugal summons voidwalkers: once they fall, it opens." },
    { after = 3927, kind = "door", x = 14904.8, y = 17184.8, fr = "Antre d'Arugal", en = "Arugal's lair", -- 18971
      dfr = "Elle s'ouvre à la mort du maître-loup Nandos.", den = "It opens when Wolf Master Nandos dies." },
  },
  [719] = { -- Profondeurs de Brassenoire
    { after = 4832, kind = "use", x = 17231.1, y = 17885.3, fr = "Feux d'Aku'mai", en = "Fires of Aku'mai", -- 21118 à 21121, portail 21117
      dfr = "Allume les quatre feux et bats ce qui en sort : le portail d'Aku'mai s'ouvre.",
      den = "Light the four fires and defeat what comes out: the portal of Aku'mai opens." },
  },
  [491] = { -- Kraal de Tranchebauge
    { before = 4422, kind = "door", x = 15051.0, y = 15006.3, fr = "Barrière d'Agathelos", en = "Agathelos' ward", -- 21099
      dfr = "Elle tombe quand les gardiens de la barrière sont morts.", den = "It falls once the ward keepers are dead." },
  },
  [722] = { -- Souilles de Tranchebauge
    { before = 7355, kind = "use", x = 16209.7, y = 14514.2, fr = "Gong", en = "Gong", -- 148917
      dfr = "Frappe-le : deux vagues d'araignées, puis Tuten'kash. Il se refrappe après chaque vague.",
      den = "Strike it: two waves of spiders, then Tuten'kash. Strike it again after each wave." },
  },
  [718] = { -- Cavernes des Lamentations
    { before = 3654, kind = "event", x = 16941.3, y = 17201.6, fr = "Disciple de Naralex", en = "Disciple of Naralex", -- PNJ 3678
      dfr = "Les quatre seigneurs crocs tombés, reviens lui parler à l'entrée et escorte-le : Mutanus sort de l'eau à la fin.",
      den = "Once the four fanglords are down, talk to him back at the entrance and escort him: Mutanus rises from the water at the end." },
  },
  [9007964] = { -- Monastère écarlate, cathédrale
    { after = 3976, kind = "door", x = 15667.8, y = 15893.7, fr = "Porte de la grande inquisitrice", en = "High Inquisitor's door", -- 104600
      dfr = "Elle s'ouvre quand Mograine tombe : la grande inquisitrice arrive.", den = "It opens when Mograine falls: the High Inquisitor comes in." },
  },
  [1477] = { -- Temple d'Atal'Hakkar
    { before = 8580, kind = "use", x = 16972.3, y = 17542.9, fr = "Statues atal'ai", en = "Atal'ai statues", -- idole 148838, autel 148836
      dfr = "Active les six statues dans le bon ordre : Atal'alarion apparaît.", den = "Activate the six statues in the right order: Atal'alarion appears." },
    { before = 5710, kind = "door", x = 17151.9, y = 17584.8, fr = "Barrière de Jammal'an", en = "Jammal'an's barrier", -- 149431
      dfr = "Elle tombe quand les six trolls des balcons sont morts.", den = "It falls once the six trolls on the balconies are dead." },
  },
  [1584] = { -- Profondeurs de Rochenoire
    { after = 9034, kind = "door", x = 17360.5, y = 15803.8, fr = "Tombe des Sept", en = "Tomb of the Seven", -- sortie 170577, coffre 169243
      dfr = "Les sept nains vaincus, leur coffre apparaît et la sortie de la tombe s'ouvre.",
      den = "Once the seven dwarves are defeated, their chest appears and the tomb's exit opens." },
    { before = 9938, kind = "use", x = 17409.7, y = 15755.2, fr = "Le Lycée", en = "The Lyceum", -- 170558, portes 170573 et 170574
      dfr = "Prends une torche sur deux gardiens de la flamme et allume les deux braseros : les portes s'ouvrent.",
      den = "Loot a torch from two flame keepers and light the two braziers: the doors open." },
    { after = 9938, kind = "door", x = 17777.1, y = 15686.5, fr = "Portes de la salle du trône", en = "Throne room doors", -- 170575
      dfr = "Elles s'ouvrent à la mort de Magmus.", den = "They open when Magmus dies." },
  },
  [9015832] = { -- Pic Rochenoire supérieur
    { before = 9816, kind = "door", x = 17352.8, y = 16850.2, fr = "Salles des runes", en = "Rune rooms", -- 175244, runes 175194 à 175200
      dfr = "Vide les sept salles : quand toutes les runes sont éteintes, la porte d'Embrevoyant s'ouvre.",
      den = "Clear the seven rooms: when every rune is out, the door to Emberseer opens." },
    { before = 10264, kind = "use", x = 17401.4, y = 16990.7, fr = "Flamme du père", en = "Father Flame", -- 175245
      dfr = "Touche-la dans la salle des œufs : les vagues arrivent, Solakar vient à la fin.",
      den = "Touch it in the Rookery: the waves come, Solakar arrives at the end." },
  },
  [9025571] = { -- Hache-tripes, est
    { after = 11490, kind = "door", x = 17345.6, y = 16935.4, fr = "Porte du jardin", en = "Conservatory door", -- 176907
      dfr = "À la mort de Zevrim, le vieil ancien est libéré : parle-lui, il enfonce la porte.",
      den = "When Zevrim dies, the old ancient is freed: talk to him, he breaks the door down." },
  },
  [9025572] = { -- Hache-tripes, ouest
    { before = 11496, kind = "door", x = 16253.0, y = 17105.6, fr = "Barrière d'Immol'thar", en = "Immol'thar's force field", -- 179503
      dfr = "Elle tombe quand les gardiens des cinq pylônes sont morts.", den = "It falls once the guardians of the five pylons are dead." },
  },
  [2057] = { -- Scholomance
    { after = 11622, kind = "key", x = 16988.7, y = 16892.3, item = 13873, fr = "Porte de la salle d'observation", en = "Viewing room door", -- 175167
      dfr = "Elle s'ouvre avec la clé que laisse Cliquettripes.", den = "It opens with the key Rattlegore drops." },
    { before = 1853, kind = "event", x = 17037.6, y = 16887.5, fr = "Salle de Gandling", en = "Gandling's room", -- grille 177374
      dfr = "Gandling n'apparaît qu'une fois tombés les six boss des salles autour.", den = "Gandling only appears once the six bosses of the rooms around are down." },
  },
  [9020172] = { -- Stratholme, côté des morts
    { before = 10439, kind = "door", x = 20571.0, y = 13026.7, fr = "Herse du parvis", en = "Slaughter Square gate", -- 175374
      dfr = "Chaque ziggourat s'ouvre à la mort de son gardien : tue les acolytes des trois, et la herse s'ouvre.",
      den = "Each ziggurat opens when its guardian dies: kill the acolytes in all three, and the gate opens." },
  },
}
-- Mot et image de chaque sorte de passage (images du jeu)
ns.DUNGEON_STEP_KINDS = {
  door = { "Porte", "Door", "Interface\\Icons\\INV_Misc_Key_03" },
  item = { "À ramasser", "To pick up", "Interface\\Icons\\INV_Misc_Bag_10" },
  key = { "Clé", "Key", "Interface\\Icons\\INV_Misc_Key_03" },
  use = { "À utiliser", "To use", "Interface\\Icons\\INV_Misc_Gear_01" },
  event = { "Événement", "Event", "Interface\\Icons\\INV_Misc_Gear_01" },
}

function ns.DungeonHasRoute(zid) return ns.DUNGEON_STEPS[tonumber(zid) or 0] ~= nil end

-- Le trajet : les boss de la fiche dans leur ordre, les passages devant ou derrière le leur. Un passage dont le boss
-- n'est pas dans la fiche n'a pas de place sûre : il n'est pas montré. nil : donjon sans trajet relevé
-- Rend { { boss = npc, name }, { step = { … } }, … }
function ns.DungeonRoute(zid, bosses)
  local steps = ns.DUNGEON_STEPS[tonumber(zid) or 0]
  if not steps or type(bosses) ~= "table" then return nil end
  local before, after = {}, {}
  for _, s in ipairs(steps) do
    local t, k = s.before and before or after, s.before or s.after
    t[k] = t[k] or {}
    table.insert(t[k], s)
  end
  local out = {}
  for _, g in ipairs(bosses) do
    if type(g) == "table" and ns.isNum(g.npc) and g.npc > 0 then
      for _, s in ipairs(before[g.npc] or {}) do out[#out + 1] = { step = s } end
      out[#out + 1] = { boss = g.npc, name = g.name }
      for _, s in ipairs(after[g.npc] or {}) do out[#out + 1] = { step = s } end
    end
  end
  return out
end
-- L'étape à faire d'après les boss tombés : celle qui suit le boss vaincu le plus loin dans le trajet (1 : rien n'est
-- tombé ; #route + 1 : tout est fait). Rend aussi le nombre de boss du trajet déjà tombés.
function ns.RouteStepAfterKills(route, killed)
  local at, count = 1, 0
  for i, r in ipairs(route or {}) do
    if r.boss and killed and killed(r.boss) then at, count = i + 1, count + 1 end
  end
  return at, count
end
-- L'étape en cours d'un donjon, gardée le temps de la séance : elle avance avec les boss, jamais en arrière toute seule ;
-- une nouvelle course (moins de boss tombés qu'avant) repart du début. move : -1 ou 1 (boutons), ou un rang (clic)
local cur = {}
function ns.RouteStep(zid, route, killed, move, to)
  local auto, count = ns.RouteStepAfterKills(route, killed)
  local c = cur[zid]
  if not c or count < c.count then c = { at = auto, count = count }; cur[zid] = c end
  if count > c.count then c.at = math.max(c.at, auto) end -- (un boss de plus est tombé)
  c.count = count
  if to then c.at = to elseif move then c.at = c.at + move end
  c.at = math.max(1, math.min(#route + 1, c.at))
  return c.at
end
