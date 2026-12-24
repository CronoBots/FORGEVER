local _, ns = ...

-- Ce à quoi servent les clés et objets d'accès les plus connus (24/12/2026). Écrit à la main, à partir de ce que le
-- jeu fait de ces objets ; chaque numéro est vérifié contre le nom de l'objet (tools/test/test_objets_connus.lua).
-- Rien n'est repris d'un autre addon. N'y mettre que ce dont on est sûr : un objet absent garde la ligne générale
-- des clés (ns.ITEM_KEYS).
--   k : ouvre une porte, un coffre, une cage · a : donne accès à un lieu ou le rend praticable · s : fait venir un boss
-- { sorte, français, anglais, nom anglais de l'objet (pour la vérification) }
ns.ITEM_KNOWN = {
  [5396] = { "k", "Ouvre la porte entre le Loch Modan et la gorge des Vents brûlants", "Opens the gate between Loch Modan and the Searing Gorge", "Key to Searing Gorge" },
  [6893] = { "k", "Ouvre la porte de l'atelier, l'entrée de derrière de Gnomeregan", "Opens the workshop door, the back way into Gnomeregan", "Workshop Key" },
  [7146] = { "k", "Ouvre l'Armurerie et la Cathédrale du Monastère écarlate", "Opens the Armory and the Cathedral of the Scarlet Monastery", "The Scarlet Key" },
  [8444] = { "k", "Ouvre les cages des prisonniers en haut de la pyramide de Zul'Farrak", "Opens the prisoners' cages on top of the Zul'Farrak pyramid", "Executioner's Key" },
  [9240] = { "s", "Frappe le gong de Zul'Farrak : Gahz'rilla sort du bassin", "Strikes the gong in Zul'Farrak: Gahz'rilla rises from the pool", "Mallet of Zul'Farrak" },
  [11000] = { "k", "Ouvre les portes des Profondeurs de Rochenoire", "Opens the doors of Blackrock Depths", "Shadowforge Key" },
  [11078] = { "k", "Ouvre un coffret à reliques de la Chambre forte, aux Profondeurs de Rochenoire", "Opens a relic coffer in the Vault, Blackrock Depths", "Relic Coffer Key" },
  [11140] = { "k", "Ouvre les cellules de la prison des Profondeurs de Rochenoire", "Opens the prison cells of Blackrock Depths", "Prison Cell Key" },
  [11197] = { "k", "Ouvre le coffre noir de la Chambre forte, aux Profondeurs de Rochenoire", "Opens the dark coffer of the Vault, Blackrock Depths", "Dark Keeper Key" },
  [11602] = { "k", "Ouvre la porte du Sinistre dévoreur, la taverne des Profondeurs de Rochenoire", "Opens the door of the Grim Guzzler, the tavern of Blackrock Depths", "Grim Guzzler Key" },
  [12344] = { "a", "À porter pour ouvrir le Pic Rochenoire supérieur", "Wear it to open Upper Blackrock Spire", "Seal of Ascension" },
  [12382] = { "k", "Ouvre les portes de Stratholme, dont l'entrée de service", "Opens the gates of Stratholme, including the service entrance", "Key to the City" },
  [12846] = { "a", "Porté, il te fait trouver des pierres du Fléau sur les morts-vivants", "While worn, undead drop Scourgestones for you", "Argent Dawn Commission" },
  [13302] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "Market Row Postbox Key" },
  [13303] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "Crusaders' Square Postbox Key" },
  [13304] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "Festival Lane Postbox Key" },
  [13305] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "Elders' Square Postbox Key" },
  [13306] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "King's Square Postbox Key" },
  [13307] = { "k", "Ouvre une boîte à lettres de Stratholme ; trois boîtes ouvertes font venir le maître de poste", "Opens a postbox in Stratholme; three opened postboxes bring out the postmaster", "Ezra Grimm's Postbox Key" },
  [13523] = { "s", "Versé dans le brasero de Scholomance, il fait venir Kirtonos le Héraut", "Poured into the brazier in Scholomance, it brings Kirtonos the Herald", "Blood of Innocents" },
  [13704] = { "k", "Ouvre la porte de Scholomance", "Opens the door of Scholomance", "Skeleton Key" },
  [13873] = { "k", "Ouvre la Chambre des visions de Scholomance", "Opens the Viewing Room in Scholomance", "Viewing Room Key" },
  [15138] = { "a", "Protège de la Flamme d'ombre, au Repaire de l'Aile noire", "Protects from Shadow Flame in Blackwing Lair", "Onyxia Scale Cloak" },
  [16309] = { "a", "À avoir sur toi pour entrer dans le Repaire d'Onyxia", "Carry it to enter Onyxia's Lair", "Drakefire Amulet" },
  [17191] = { "a", "Ouvre le portail qui mène au cœur de Maraudon", "Opens the portal to the inner part of Maraudon", "Scepter of Celebras" },
  [17333] = { "s", "Éteint une rune du Cœur du Magma ; toutes éteintes, le chambellan Executus vient", "Douses a rune in Molten Core; with all of them out, Majordomo Executus comes", "Aqual Quintessence" },
  [18249] = { "k", "Ouvre les ailes nord et ouest de Hache-tripes", "Opens the north and west wings of Dire Maul", "Crescent Key" },
  [18266] = { "k", "Ouvre la cour des Gordok, à Hache-tripes nord", "Opens the Gordok courtyard in Dire Maul North", "Gordok Courtyard Key" },
  [18268] = { "k", "Ouvre la porte intérieure des Gordok, à Hache-tripes nord", "Opens the Gordok inner door in Dire Maul North", "Gordok Inner Door Key" },
  [19931] = { "s", "À Zul'Gurub, fait venir l'un des quatre champions cachés", "At the Edge of Madness in Zul'Gurub, it brings one of the four champions", "Gurubashi Mojo Madness" },
  [21175] = { "a", "Frappe le gong du Scarabée pour ouvrir les portes d'Ahn'Qiraj", "Rings the Scarab Gong to open the gates of Ahn'Qiraj", "The Scepter of the Shifting Sands" },
  [21761] = { "k", "Ouvre un coffre de scarabées, à Ahn'Qiraj", "Opens a scarab coffer in Ahn'Qiraj", "Scarab Coffer Key" },
  [21762] = { "k", "Ouvre un grand coffre de scarabées, au temple d'Ahn'Qiraj", "Opens a large scarab coffer in the Temple of Ahn'Qiraj", "Greater Scarab Coffer Key" },
  [22754] = { "s", "Éteint les runes du Cœur du Magma sans s'user ; toutes éteintes, le chambellan Executus vient", "Douses the runes in Molten Core and is never used up; with all of them out, Majordomo Executus comes", "Eternal Quintessence" },
}
