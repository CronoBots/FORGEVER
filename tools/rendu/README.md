# Rendu virtuel de la fenêtre FORGEVER

Ouvre chaque page de la fenêtre comme en jeu (simulation des tests, positions calculées comme le client, largeurs
des textes mesurées avec les polices de la fenêtre) et l'écrit en page HTML, pour la regarder sans lancer le jeu.

    python tools/test/runlua.py tools/rendu/pages.lua                       (pages principales)
    RENDU_PAGES=home,trainer python tools/test/runlua.py tools/rendu/pages.lua
    RENDU_PAGES=reglages python tools/test/runlua.py tools/rendu/pages.lua   (chaque sujet des Réglages)

Pages écrites dans `tools/rendu/sortie/` (non suivi par git). Sous chaque page, la sortie liste ce qui gênerait un
joueur : texte coupé, textes qui se chevauchent, texte hors de la fenêtre, page en erreur.

Limites : les icônes viennent du site d'images de Wowhead (grises sans réseau), les noms de sorts et d'objets
inconnus de la simulation s'affichent « Sort N » ou « Objet N », les dégradés sont dessinés pleins, et le personnage
en 3D n'est pas dessiné. `largeurs.lua` est produit par `python tools/rendu/largeurs.py` (polices Inter du dossier
FORGEVER/Media/Fonts).
