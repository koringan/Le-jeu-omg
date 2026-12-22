# Couture

Vêtements de Sisyphe et des Fidèles, taillés hors ligne sur les corps du kit, puis chargés tels quels par le jeu
(`SISYPHUS_V9_2/assets/characters/vetements`).

1. `drape.py` : deux nappes cousues tombent sur le corps en pose T (simulation de tissu de Blender, 1 à 4 min).
2. `habille.py` : poids, os de jupe (12 colonnes de 2), ceinture, sandales, brassards, pièces de la Forge par palier.
3. `assemble.gd` : maillages et peau Godot (`*_skin.res` porte aussi les repères de la jupe et la peau couverte).
4. `peau.py` : texture de peau de Sisyphe (déjà appliquée ; repart de la version d'avant la V16.04).

`couture.sh` enchaîne 1 à 3. Il faut Python 3.13 avec `bpy`, `scipy` et `pillow`, et Godot 4.8 :
`PYTHON=python3 GODOT=godot tools/couture/couture.sh exomis`. `SANS_SIMULATION=1` réutilise le dernier drapé.
En jeu, `scripts/drape_skirt.gd` anime les os de jupe et `shaders/greek_cloth.gdshader` dessine l'étoffe.

## Visages des Fidèles
`visages.sh` modèle dix têtes à partir des deux corps CC0 (traits, cheveux, barbes, coiffes) d'après la table
`SISYPHUS_V9_2/scripts/follower_looks.gd`, et écrit `assets/characters/visages/`. À relancer après toute modification
des traits ou des coiffes ; les couleurs (peau, cheveux, étoffe) se changent sans rien relancer. 5 secondes.
