# Rendu virtuel de la fenêtre FORGEVER

Ouvre chaque page de la fenêtre comme en jeu (simulation des tests, positions calculées comme le client) et l'écrit
en page HTML, pour la regarder sans lancer le jeu.

    python tools/test/runlua.py tools/rendu/pages.lua
    RENDU_PAGES=home,trainer python tools/test/runlua.py tools/rendu/pages.lua

Pages écrites dans `tools/rendu/sortie/` (non suivi par git). Limites : les largeurs de texte sont estimées (police
du jeu absente), les icônes viennent du site d'images de Wowhead (grises sans réseau), les noms de sorts et d'objets
inconnus de la simulation s'affichent « Sort N » ou « Objet N », et le personnage en 3D n'est pas dessiné.
