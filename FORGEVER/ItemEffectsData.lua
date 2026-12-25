local ADDON, ns = ...
-- Fichier généré par tools/gen_item_effects.py (base de WoWSims Forever + tables du jeu Forever, wago.tools) :
-- ne pas modifier à la main. Effets d'objets chiffrés : PROC = dégâts par seconde de l'effet (compté comme du DPS
-- d'arme), HASTE = hâte moyenne (10 par %). Hypothèses : tools/gen_item_effects.py.
ns.ITEM_EFFECTS_BUILD = "1.60.1.71619"
ns.ITEM_EFFECTS = {
  [754] = "PROC=0.5", -- Shortsword of Vengeance
  [809] = "PROC=1.8", -- Bloodrazor
  [810] = "PROC=3.9", -- Hammer of the Northern Wind
  [811] = "PROC=4", -- Axe of the Deep Woods
  [867] = "PROC=5.6", -- Gloves of Holy Might
  [870] = "PROC=5.1", -- Fiery War Axe
  [871] = "PROC=2.5", -- Flurry Axe
  [899] = "PROC=0.2", -- Venom Web Fang
  [937] = "PROC=2.2", -- Black Duskwood Staff
  [1263] = "PROC=3.2", -- Brain Hacker
  [1265] = "PROC=0.8", -- Scorpion Sting
  [1318] = "PROC=2.7", -- Night Reaver
  [1481] = "PROC=1.4", -- Grimclaw
  [1482] = "PROC=1.4", -- Shadowfang
  [1726] = "PROC=1.7", -- Poison-tipped Bone Spear
  [1728] = "PROC=4.5", -- Teebu's Blazing Longsword
  [1982] = "PROC=7.5", -- Nightblade
  [2099] = "PROC=3.3", -- Dwarven Hand Cannon
  [2163] = "PROC=2.1", -- Shadowblade
  [2164] = "PROC=2.1", -- Gut Ripper
  [2205] = "PROC=3.1", -- Duskbringer
  [2256] = "PROC=0.5", -- Skeletal Club
  [2291] = "PROC=5.9", -- Kang the Decapitator
  [2299] = "PROC=1.8", -- Burning War Axe
  [2825] = "PROC=2.3", -- Bow of Searing Arrows
  [2912] = "PROC=0.6", -- Claw of the Shadowmancer
  [2915] = "PROC=6.6", -- Taran Icebreaker
  [2942] = "PROC=0.7", -- Iron Knuckles
  [3078] = "PROC=1.2", -- Naga Heartpiercer
  [3194] = "PROC=2.3", -- Black Malice
  [3336] = "PROC=0.3", -- Flesh Piercer
  [3822] = "PROC=1.1", -- Runic Darkblade
  [4446] = "PROC=1", -- Blackvenom Blade
  [4449] = "PROC=0.8", -- Naraxis' Fang
  [5243] = "PROC=1.9", -- Firebelcher
  [5616] = "PROC=1.9", -- Gutwrencher
  [5752] = "PROC=0.8", -- Wyvern Tailspike
  [5756] = "PROC=2.1", -- Sliverblade
  [6220] = "PROC=1.1", -- Meteor Shard
  [6469] = "PROC=0.9", -- Venomstrike
  [6472] = "PROC=0.7", -- Stinging Viper
  [6681] = "PROC=1.2", -- Thornspike
  [6831] = "PROC=2.6", -- Black Menace
  [6904] = "PROC=0.9", -- Bite of Serra'kis
  [6909] = "PROC=0.8", -- Strike of the Hydra
  [6953] = "PROC=1.8", -- Verigan's Fist
  [7284] = "PROC=2", -- Red Whelp Gloves
  [7710] = "PROC=2.4", -- Loksey's Training Stick
  [7730] = "PROC=4.4", -- Cobalt Crusher
  [7753] = "PROC=2.8", -- Bloodspiller
  [7959] = "PROC=5.5", -- Blight
  [8006] = "PROC=0.9", -- The Ziggler
  [8190] = "PROC=0.9", -- Hanzo Sword
  [8225] = "PROC=2", -- Tainted Pierce
  [8708] = "PROC=2.9", -- Hammer of Expertise
  [9372] = "PROC=3.8", -- Sul'thraze the Lasher
  [9386] = "PROC=2.1", -- Excavator's Brand
  [9412] = "PROC=1.9", -- Galgann's Fireblaster
  [9418] = "PROC=5.1", -- Stoneslayer
  [9425] = "PROC=4.1", -- Pendulum of Doom
  [9446] = "PROC=1.8", -- Electrocutioner Leg
  [9453] = "PROC=1.4", -- Toxic Revenger
  [9467] = "PROC=2.9", -- Gahz'rilla Fang
  [9475] = "PROC=4.3", -- Diabolic Skiver
  [9477] = "PROC=3.9", -- The Chief's Enforcer
  [9478] = "PROC=1.9", -- Ripsaw
  [9486] = "PROC=3.7", -- Supercharger Battle Axe
  [9639] = "PROC=1.4", -- The Hand of Antu'sul
  [9651] = "PROC=2.9", -- Gryphon Rider's Stormhammer
  [10567] = "PROC=1.6", -- Quillshooter
  [10623] = "PROC=2.5", -- Winter's Bite
  [10627] = "PROC=5", -- Bludgeon of the Grinning Dog
  [10628] = "PROC=4.1", -- Deathblow
  [10758] = "PROC=1.4", -- X'caliboar
  [10761] = "PROC=2.1", -- Coldrage Dagger
  [10772] = "PROC=1.7", -- Glutton's Cleaver
  [10797] = "PROC=3.1", -- Firebreather
  [10803] = "PROC=2.9", -- Blade of the Wretched
  [10804] = "PROC=2.8", -- Fist of the Damned
  [10805] = "PROC=0.6", -- Eater of the Dead
  [11121] = "PROC=1.4", -- Darkwater Talwar
  [11635] = "PROC=2.4", -- Hookfang Shanker
  [11684] = "PROC=9.6", -- Ironfoe
  [11744] = "PROC=1.5", -- Bloodfist
  [11803] = "PROC=6.1", -- Force of Magma
  [11809] = "PROC=4.9", -- Flame Wrath
  [11815] = "PROC=2.8", -- Hand of Justice
  [11816] = "PROC=2.9", -- Angerforge's Battle Axe
  [11902] = "PROC=3.2", -- Linken's Sword of Mastery
  [11920] = "PROC=3.1", -- Wraith Scythe
  [12243] = "PROC=5.6", -- Smoldering Claw
  [12463] = "PROC=3", -- Drakefang Butcher
  [12531] = "PROC=2.8", -- Searing Needle
  [12582] = "PROC=2.5", -- Keris of Zul'Serak
  [12583] = "PROC=6", -- Blackhand Doomsaw
  [12777] = "PROC=2.6", -- Blazing Rapier
  [12791] = "PROC=2.3", -- Barman Shanker
  [12792] = "PROC=2.2", -- Volcanic Hammer
  [12794] = "PROC=2.1", -- Masterwork Stormhammer
  [12795] = "PROC=1", -- Blood Talon
  [12805] = "PROC=0.3", -- Orb of Fire
  [12969] = "PROC=7.5", -- Seeping Willow
  [12974] = "PROC=0.4", -- The Black Knight
  [12992] = "PROC=3.2", -- Searing Blade
  [13016] = "PROC=1", -- Killmaim
  [13032] = "PROC=0.5", -- Sword of Corruption
  [13035] = "PROC=1.1", -- Serpent Slicer
  [13040] = "PROC=0.7", -- Heartseeking Crossbow
  [13051] = "PROC=2.5", -- Witchfury
  [13053] = "PROC=3.7", -- Doombringer
  [13054] = "PROC=1.7", -- Grim Reaper
  [13057] = "PROC=1.2", -- Bloodpike
  [13060] = "PROC=2.6", -- The Needler
  [13146] = "PROC=2.5", -- Shell Launcher Shotgun
  [13183] = "PROC=2.4", -- Venomspitter
  [13285] = "PROC=5.5", -- The Blackrock Slicer
  [13348] = "PROC=4.5", -- Demonshear
  [13361] = "PROC=6", -- Skullforge Reaver
  [13399] = "PROC=3", -- Gargoyle Shredder Talons
  [13401] = "PROC=2.9", -- The Cruel Hand of Timmy
  [13408] = "PROC=2.8", -- Soul Breaker
  [13952] = "PROC=3.5", -- Iceblade Hacker
  [13983] = "PROC=4.4", -- Gravestone War Axe
  [13984] = "PROC=3.5", -- Darrowspike
  [14487] = "PROC=3.4", -- Bonechill Hammer
  [14531] = "PROC=3.8", -- Frightskull Shaft
  [14541] = "PROC=7.2", -- Barovian Family Sword
  [14555] = "PROC=3.4", -- Alcor's Sunrazor
  [14576] = "PROC=2.4", -- Ebon Hilt of Marduk
  [15418] = "PROC=8.4", -- Shimmering Platinum Warhammer
  [15814] = "PROC=0.8", -- Hameya's Slayer
  [15853] = "PROC=3", -- Windreaper
  [16004] = "PROC=2.1", -- Dark Iron Rifle
  [17002] = "PROC=1.2", -- Ichor Spitter
  [17068] = "PROC=4.7", -- Deathbringer
  [17075] = "PROC=3", -- Vis'kag the Bloodletter
  [17182] = "PROC=4.4", -- Sulfuras, Hand of Ragnaros
  [17193] = "PROC=1.8", -- Sulfuron Hammer
  [17223] = "PROC=5", -- Thunderstrike
  [17705] = "PROC=2.5", -- Thrash Blade
  [17730] = "PROC=3.1", -- Gatorbite Axe
  [17738] = "PROC=2.7", -- Claw of Celebras
  [17752] = "PROC=2.3", -- Satyr's Lash
  [17753] = "PROC=1.6", -- Verdant Keeper's Aim
  [17766] = "PROC=4", -- Princess Theradras' Scepter
  [18202] = "PROC=2.6", -- Eskhandar's Left Claw
  [18203] = "HASTE=13.9", -- Eskhandar's Right Claw
  [18324] = "PROC=2.3", -- Waveslicer
  [18388] = "PROC=1.1", -- Stoneshatter
  [18498] = "PROC=1.4", -- Hedgecutter
  [18538] = "PROC=6", -- Treant's Bane
  [18755] = "PROC=1.3", -- Xorothian Firestick
  [19019] = "PROC=30", -- Thunderfury, Blessed Blade of the Windseeker
  [19099] = "PROC=1", -- Glacial Blade
  [19100] = "PROC=1", -- Electrified Dagger
  [19170] = "PROC=1.5", -- Ebon Hand
  [19324] = "PROC=2.1", -- The Lobotomizer
  [19343] = "HASTE=16.7", -- Scrolls of Blinding Light
  [22954] = "HASTE=25", -- Kiss of the Spider
  [267369] = "PROC=1.8", -- Wolfsbane
  [272999] = "PROC=0.6", -- Barbaric Crossbow
  [273819] = "PROC=2.8", -- Boneslicer
  [273841] = "PROC=2.2", -- Twilight Maul
  [274265] = "PROC=2.2", -- Brush Cutter
  [274270] = "PROC=2.3", -- Weed Whacker
  [274271] = "PROC=2.1", -- Deadhead Blade
  [274293] = "PROC=0.5", -- Spellsever Crossbow
  [274484] = "PROC=4.7", -- Axe of Inevitable Ruin
  [274952] = "PROC=2.5", -- Jom-jom's Gabbar
  [274963] = "PROC=3.7", -- Rot-Covered Harpoon
  [275439] = "PROC=1.8", -- Blunderflame Bone Bow
  [275441] = "PROC=2.1", -- Cremation Longbow
  [276419] = "PROC=6.3", -- Lightcrest Hammer
  [278217] = "PROC=4.2", -- Wyr'raendor, the Rotcleaver
  [278219] = "PROC=3.6", -- Featherstorm Longbow
  [278224] = "PROC=2.8", -- Yjn'raathma, Sword of the Still Wind
  [278461] = "PROC=2.9", -- Secare'alas, Edge of Shattering Skies
  [278665] = "PROC=4.9", -- Riftbite
  [278957] = "PROC=2.7", -- Buriza-Do Kyanon
  [279480] = "PROC=2.2", -- Bigger Rock on Bigger Stick
  [279852] = "PROC=1.3", -- Rock on Stick
  [279895] = "PROC=2.1", -- Ironforge Greathammer
  [280206] = "PROC=4.2", -- Abysswalker Greathammer
  [280207] = "PROC=2.4", -- Amalgamation Splitter
  [281665] = "PROC=2.5", -- Twilight Forgehammer
  [282561] = "PROC=1.3", -- Siegebreaker's Blaster
  [282703] = "PROC=1.1", -- Needletooth's Needletooth
  [284050] = "PROC=1.4", -- High Elf's Recurve
  [284386] = "PROC=1.4", -- Whipfang's Skinsearer
  [285102] = "PROC=1.2", -- Darkmist Dirk
  [285332] = "PROC=2.9", -- Puncturing Spear
  [286430] = "PROC=1.1", -- Toofbreaker
  [286650] = "PROC=2.5", -- Pyromancer's Baton
  [287005] = "PROC=5.4", -- Sword of Dismemberment
}
