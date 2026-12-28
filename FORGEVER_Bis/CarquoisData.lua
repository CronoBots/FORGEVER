local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module BiS : la table partagée de FORGEVER, Data.lua)

-- Carquois, gibernes et munitions du chasseur. Généré par tools/gen_carquois.py : ne pas modifier à la main.
-- Source : tables du client de WoW Forever (wago.tools, produit wowf, version 1.60.1.71619).
-- { objet, sorte (1 carquois, 2 giberne), cases, vitesse d'attaque à distance en %, niveau requis, qualité, nom anglais, nom français }
ns.BIS_QUIVERS = {
  { 18714, 1, 18, 15, 60, 4, "Ancient Sinew Wrapped Lamina", "Feuille d'Ancien cousue de tendons" },
  { 19319, 1, 16, 15, 55, 3, "Harpy Hide Quiver", "Carquois en cuir de harpie" },
  { 19320, 2, 16, 15, 55, 3, "Gnoll Skin Bandolier", "Cartouchière en peau de gnoll" },
  { 8217, 1, 16, 13, 40, 2, "Quickdraw Quiver", "Carquois de tir rapide" },
  { 8218, 2, 16, 13, 40, 2, "Thick Leather Ammo Pouch", "Giberne en cuir épais" },
  { 274926, 1, 14, 13, 35, 2, "Matriarch Quiver", "Carquois de matriarche" },
  { 7371, 1, 14, 12, 30, 2, "Heavy Quiver", "Carquois lourd" },
  { 7372, 2, 14, 12, 30, 2, "Heavy Leather Ammo Pouch", "Giberne en cuir lourd" },
  { 3605, 1, 12, 11, 0, 2, "Quiver of the Night Watch", "Carquois des Veilleurs" },
  { 3604, 2, 12, 11, 0, 2, "Bandolier of the Night Watch", "Besace des Veilleurs" },
  { 3573, 1, 10, 10, 0, 1, "Hunting Quiver", "Carquois de chasse" },
  { 11362, 1, 10, 10, 10, 1, "Medium Quiver", "Carquois moyen" },
  { 3574, 2, 10, 10, 0, 1, "Hunting Ammo Sack", "Giberne de chasse" },
  { 11363, 2, 10, 10, 10, 1, "Medium Shot Pouch", "Sacoche moyenne de poudre" },
  { 5439, 1, 8, 10, 1, 1, "Small Quiver", "Petit carquois" },
  { 7278, 1, 8, 10, 1, 1, "Light Leather Quiver", "Carquois en cuir léger" },
  { 5441, 2, 8, 10, 1, 1, "Small Shot Pouch", "Petite sacoche de poudre" },
  { 7279, 2, 8, 10, 1, 1, "Small Leather Ammo Pouch", "Petite giberne en cuir" },
  { 2101, 1, 6, 10, 1, 1, "Light Quiver", "Carquois léger" },
  { 2102, 2, 6, 10, 1, 1, "Small Ammo Pouch", "Petite giberne" },
}
-- { objet, sorte (1 flèche, 2 balle), dégâts par seconde × 10, niveau requis, qualité, nom anglais, nom français }
ns.BIS_AMMO = {
  { 274387, 1, 246, 60, 4, "Swiftfeather Arrow", "Flèche plumevive" },
  { 274388, 2, 246, 60, 4, "Swiftstrike Shot", "Munitions de frappe rapide" },
  { 18042, 1, 177, 52, 2, "Thorium Headed Arrow", "Flèches à pointe de thorium" },
  { 15997, 2, 177, 52, 2, "Thorium Shells", "Obus en thorium" },
  { 19316, 1, 168, 51, 2, "Ice Threaded Arrow", "Flèche de glace" },
  { 19317, 2, 168, 51, 2, "Ice Threaded Bullet", "Balle de glace" },
  { 10513, 2, 152, 44, 2, "Mithril Gyro-Shot", "Balle gyroscopique en mithril" },
  { 10579, 1, 149, 37, 3, "Explosive Arrow", "Flèche explosive" },
  { 11285, 1, 130, 40, 1, "Jagged Arrow", "Flèche barbelée" },
  { 11284, 2, 130, 40, 1, "Accurate Slugs", "Balles de précision" },
  { 10512, 2, 125, 37, 2, "Hi-Impact Mithril Slugs", "Balles perçantes en mithril" },
  { 3465, 2, 99, 0, 2, "Exploding Shot", "Balle explosive" },
  { 3464, 1, 95, 0, 2, "Feathered Arrow", "Flèche à plumes" },
  { 8069, 2, 90, 30, 1, "Crafted Solid Shot", "Balle dure fabriquée" },
  { 3030, 1, 76, 25, 1, "Razor Arrow", "Flèche rasoir" },
  { 3033, 2, 76, 25, 1, "Solid Shot", "Balle dure" },
  { 8068, 2, 48, 15, 1, "Crafted Heavy Shot", "Balle lourde fabriquée" },
  { 5568, 2, 43, 13, 1, "Smooth Pebble", "Caillou lisse" },
  { 2515, 1, 36, 10, 1, "Sharp Arrow", "Flèche pointue" },
  { 2519, 2, 36, 10, 1, "Heavy Shot", "Balle lourde" },
  { 8067, 2, 23, 5, 1, "Crafted Light Shot", "Balle légère fabriquée" },
  { 4960, 2, 21, 0, 1, "Flash Pellet", "Bille d'éclair" },
  { 2512, 1, 18, 1, 1, "Rough Arrow", "Flèche grossière" },
  { 2516, 2, 18, 1, 1, "Light Shot", "Balle légère" },
}
