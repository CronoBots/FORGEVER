local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Récompenses de quêtes de donjon que QuestieDB Forever ne connaît pas encore (objets de Forever, quêtes refaites) :
-- « niveau:expérience:faction=points,…:objet,… ». Une quête déjà dans RecompensesData.lua garde ses chiffres et reçoit
-- ces objets en plus ; une quête absente prend la ligne entière. Source : forever.warcraftdb.com (récompenses de chaque
-- quête), relevé le 20/12/2026.
ns.QUEST_REWARDS_PLUS = {
  [17] = "42:3450:47=100:250947", -- Uldaman Reagent Run (Alliance)
  [2202] = "42:3450:530=100:250947", -- Uldaman Reagent Run (Horde)
  [4126] = "55:7050::12003,11964,12000,270123", -- Hurley Blackbreath
  [4132] = "58:7750:76=150:12059,270126", -- Operation: Death to Angerforge
  [4134] = "55:5650::3928,6149,11964,12000,270123", -- Lost Thunderbrew Recipe
  [7201] = "54:5450:68=100:12038,270119", -- The Last Element
  [7441] = "58:7750:809=200:18410,18411,270127", -- Pusillin and the Elder Azj'Tordin
  [8258] = "60:9950:67=200:20133,20134", -- The Darkreaver Menace
  [79970] = "40:2350::277236", -- Aeonas the Vindicated
  [82084] = "45:3900::221344", -- A Lesson in Literacy
  [92069] = "58:6200:576=150:260213,260214,260215", -- Claws That Rend, Tusks that Gore
  [92070] = "55:5650:576=100:279893", -- A Lost Memento
  [93404] = "49:5700::272186,272187", -- Rot and Regret
  [95646] = "31:3150::271664,271667,271670", -- Horrors in the Highland
  [95682] = "31:3150::271745,271732,271740", -- Open the Maw
  [95697] = "31:3150::250077,250185,280766,280805", -- Changing Tastes
  [95795] = "31:3150::271768,271769", -- Fallen in the Fen
  [95809] = "31:3150::2459,280766,1710,3827", -- Heartwoven
  [96395] = "15:1050::279899,279900", -- An Ancient Grudge (salle des Thanes)
  [97169] = "60:9950:67=200:20133,20134", -- The Darkreaver Menace (Forever)
}
