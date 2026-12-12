local ADDON, ns = ...

-- Fichier généré par tools/gen_camping.lua : ne pas modifier à la main.
-- Objets de campement de chaque métier et leur effet, d'après l'addon OneForAll - Forever (GPL-3.0-or-later), textes
-- français compris. Composants et noms : lus en jeu.

-- Métier → { « objet|objet de l'Alliance|compétence|sort|effet français|effet anglais » }, dans l'ordre des rangs
ns.CAMPING = {
  [171] = {
    "279956||20|1230564|Régénération de mana pour les joueurs au repos ; exclusive avec Bénédiction de sagesse.|Mana regeneration for resting players; exclusive with Blessing of Wisdom.",
    "279970||140|1263005|Crée certains composants et inclut l'avantage du Puits de mana.|Creates certain reagents and includes the Mana Well benefit.",
    "279990||300|1263078|Permet les recettes nécessitant un laboratoire d'alchimie et inclut l'avantage du Puits de mana.|Enables recipes requiring an Alchemy Laboratory and includes the Mana Well benefit.",
  },
  [164] = {
    "279944||20|1230171|Amélioration de Force pour les joueurs au repos ; exclusive avec Totem de Force de la Terre.|Strength buff for resting players; exclusive with Strength of Earth Totem.",
    "279988||140|1263041|Enclume de campement utilisable plus l'avantage de la Meule à aiguiser.|Usable campsite anvil plus the Sharpening Wheel benefit.",
    "279955||300|1263073|Permet les recettes nécessitant une forge et inclut l'avantage de la Meule à aiguiser.|Enables recipes requiring a Forge and includes the Sharpening Wheel benefit.",
  },
  [333] = {
    "279976||20|1230643|Amélioration de campement d'armure, de toutes les caractéristiques et de résistance ; exclusive avec Marque du fauve.|Armor, all-stats and resistance style camping buff; exclusive with Mark of the Wild.",
    "279985||140|1263056|Outil de désenchantement plus efficace plus l'avantage du Luth enchanté.|More efficient disenchanting utility plus the Enchanted Lute benefit.",
    "279987||300|1263082|Permet les recettes nécessitant une forge arcanique plus l'avantage du Luth enchanté.|Enables recipes requiring an Arcane Forge plus the Enchanted Lute benefit.",
  },
  [202] = {
    "279950||20|1230656|Permet aux joueurs proches d'acheter des composants courants.|Lets nearby players purchase common reagents.",
    "279949||140|1263034|Vendeur de composants et réparations d'équipement ; améliore le Robot à composants.|Reagent vendor and gear repairs; upgrades the Reagent Bot.",
    "279989||300|1263083|Permet les recettes nécessitant un établi d'anarchiste.|Enables recipes requiring an Anarchist's Workbench.",
  },
  [182] = {
    "279962||20|1229705|Amélioration d'Intelligence pour les joueurs au repos.|Intellect buff for resting players.",
    "279964||140|1262980|Fait pousser des herbes à partir de graines plantées et inclut l'avantage de la Bougie d'encens.|Grows herbs from planted seeds and includes the Incense Candle benefit.",
    "279947||300|1263070|Multiplie/combine des graines en paliers plus rares et inclut l'avantage d'Intelligence.|Multiplies/combines seeds into rarer tiers and includes the Intellect benefit.",
  },
  [165] = {
    "279978||20|1229432|Augmente l'expérience de repos jusqu'à 5 % d'un niveau pour les joueurs au repos.|Increases rested experience up to 5% of a level for resting players.",
    "279941||140|1263031|Crée certains composants et inclut l'avantage de la Tente de campement.|Creates certain reagents and includes the Camp Tent benefit.",
    "279945||300|1263079|Permet les recettes nécessitant une machine à coudre et inclut l'avantage de la Tente de campement.|Enables recipes requiring a Sewing Machine and includes the Camp Tent benefit.",
  },
  [186] = {
    "279960||20|1230161|Amélioration de puissance d'attaque en mêlée pour les joueurs au repos ; exclusive avec Bénédiction de puissance.|Melee Attack Power buff for resting players; exclusive with Blessing of Might.",
    "279948||140|1262975|Fait apparaître un filon commun avec le temps et inclut l'avantage de la Magnétite.|Spawns a common mining node over time and includes the Lodestone benefit.",
    "279952||300|1263071|Permet les recettes nécessitant une fonderie et inclut l'avantage de la Magnétite.|Enables recipes requiring a Foundry and includes the Lodestone benefit.",
  },
  [393] = {
    "279979||20|1229517|2 % de chances de coup critique supplémentaires avec les attaques et les sorts ; exclusive avec Aura de sélénien.|2% increased critical strike chance with attacks and spells; exclusive with Moonkin Aura.",
    "279969||140|1262985|Permet aux joueurs d'obtenir Pistage des bêtes et inclut l'avantage critique de la Chaise de camp.|Lets players gain Track Beasts and includes the Camp Chair crit benefit.",
    "279938||300|1262982|Contient un piège et inclut l'avantage critique de la Chaise de camp.|Contains a trap and includes the Camp Chair crit benefit.",
  },
  [197] = {
    "279972|279973|20|1229504|Amélioration d'Esprit pour les joueurs au repos de même faction ; exclusive avec Esprit divin. La valeur exacte dépend du niveau dans les infobulles bêta actuelles.|Spirit buff for same-faction resting players; exclusive with Divine Spirit. The exact amount scales by level in current beta tooltips.",
    "279943||140|1263032|Crée certains composants et inclut l'avantage de la Bannière de faction.|Creates certain reagents and includes the Faction Banner benefit.",
    "279959||300|1263080|Permet les recettes nécessitant un métier à tisser et inclut l'avantage de la Bannière de faction.|Enables recipes requiring a Loom and includes the Faction Banner benefit.",
  },
  [185] = {
    "279981||1|1229737|Permet de cuisiner et jusqu'à 3 éléments de camp supplémentaires ; les joueurs proches obtiennent les avantages du camp après 1 minute de repos/fabrication.|Allows cooking and up to 3 additional camp features; nearby players gain camp benefits after resting/crafting for 1 minute.",
    "279961||90|1283400|Permet de cuisiner et jusqu'à 5 éléments de camp supplémentaires.|Allows cooking and up to 5 additional camp features.",
    "279957||140|1262978|Fournit au campement de la nourriture qui augmente l'Endurance.|Provides Stamina-boosting food at the campsite.",
    "279974||200|1291341|Permet de cuisiner et jusqu'à 10 éléments de camp supplémentaires.|Allows cooking and up to 10 additional camp features.",
    "279982||300|1263067|Nécessaire pour les recettes de cuisine les plus avancées.|Required for the most advanced Cooking recipes.",
  },
  [129] = {
    "279968||20|1230117|Fournit une amélioration de camp de type Endurance.|Provides a Stamina-style camp buff.",
    "279940||140|1262996|Outil de campement pour potions de soins et antivenin ; le comportement exact en bêta est encore en cours de documentation.|Camping utility for healing potions and antivenom; exact beta behavior is still being documented.",
    "279951||300|1263001|Outil de campement avancé de soins/cataplasmes ; le comportement exact en bêta est encore en cours de documentation.|Advanced campsite healing/poultice utility; exact beta behavior is still being documented.",
  },
  [356] = {
    "279967||20|1229745|Caractéristiques augmentées de 8 % pour les joueurs au repos ; exclusive avec Bénédiction des rois.|8% increased stats for resting players; exclusive with Blessing of Kings.",
    "279965||140|1262990|Pêchez des poissons inhabituels pendant 1 heure, fournit des appâts de compétence de pêche et inclut l'avantage du Bocal à poisson.|Catch uncommon fish for 1 hour, provides Fishing Skill lures, and includes the Fish Bowl benefit.",
    "279966||300|1262998|Pêchez des poissons rares pendant 1 heure, fournit des appâts de compétence de pêche et inclut l'avantage du Bocal à poisson.|Catch rare fish for 1 hour, provides Fishing Skill lures, and includes the Fish Bowl benefit.",
  },
}
