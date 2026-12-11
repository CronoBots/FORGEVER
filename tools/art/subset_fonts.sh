#!/bin/sh
# Polices Inter de l'addon allégées (FORGEVER/Media/Fonts) : seulement les alphabets utiles en jeu, deux fois plus légères.
# Gardé : latin complet (français, anglais, accents des noms de personnages européens, vietnamien), grec, cyrillique,
# ponctuation, monnaies, flèches, symboles et formes géométriques (▲ ★ ✓ ✗ …). Retiré : variantes stylistiques et
# alphabets phonétiques, que le jeu n'affiche pas. Le crénage et les indications d'affichage (hinting) sont gardés.
#
# À relancer seulement avec les polices d'origine (https://github.com/rsms/inter, fichiers .ttf « Inter-Regular »,
# « Inter-Medium », « Inter-SemiBold ») : SRC=dossier/des/polices sh tools/art/subset_fonts.sh
# Il faut fonttools (pip install fonttools).
set -e
cd "$(dirname "$0")/../.."
SRC=${SRC:?SRC = dossier des polices Inter d\'origine}
for f in Inter-Regular Inter-Medium Inter-SemiBold; do
  pyftsubset "$SRC/$f.ttf" --output-file="FORGEVER/Media/Fonts/$f.ttf" \
    --unicodes="U+0020-007E,U+00A0-024F,U+0259,U+02BB-02BC,U+02C6-02DD,U+0300-036F,U+0370-03FF,U+0400-052F,U+1E00-1EFF,U+2000-206F,U+20A0-20CF,U+2100-214F,U+2190-21FF,U+2200-22FF,U+2300-23FF,U+2460-24FF,U+25A0-25FF,U+2600-26FF,U+2700-27BF,U+FB01-FB02,U+FFFD" \
    --layout-features='kern,ccmp,locl,mark,mkmk' --name-IDs='*' --name-languages='*' --notdef-outline --glyph-names --legacy-kern
done
