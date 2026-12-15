# SISYPHUS – An Incremental Myth

Jeu incremental 3D inspiré du mythe de Sisyphe, développé avec Godot 4.x.

## Version de travail

**V10.43** — tutoriel de première partie, paramètres accessibles depuis la pause, progression active et passive, rocher physique, quatre biomes aux silhouettes différenciées, quatre branches de compétences, spécialisations et maîtrises, synergies, automatisations visibles, événements mythologiques, prestige, sauvegarde et gains hors ligne.

Le projet Godot est dans [SISYPHUS_V9_2/](SISYPHUS_V9_2/). Le nom historique du dossier est conservé pour ne pas casser les chemins et les workflows.

## Lancer le jeu

1. Cloner ou télécharger le dépôt.
2. Ouvrir SISYPHUS_V9_2/project.godot avec Godot 4.4.1 (ou version 4.x compatible).
3. Lancer la scène principale.
4. Utiliser clic gauche ou ESPACE pour pousser ; MAJ pour la poussée héroïque ; K pour l'arbre de compétences ; molette pour zoomer ; R pour recentrer ; Échap pour pause.

## Build Windows

Le workflow GitHub Actions produit une archive Windows 64 bits. [Télécharger le build V10.43](https://github.com/koringan/Le-jeu-omg/actions/runs/49597667991). Artefact d'environ 33,1 Mo, disponible jusqu'au 14 janvier 2027.

## État honnête

La validation automatisée V10.42 a réussi : import/analyse Godot, lancement headless, export Windows et empaquetage. Cela confirme que le projet se charge et que l'export se produit, mais ne remplace pas un test manuel en jeu. Le rendu, l'équilibrage physique, l'audio, les performances réelles et le comportement sur différentes configurations restent à tester.

Les personnages et une partie du décor sont construits procéduralement avec des primitives ; Sisyphe reçoit progressivement davantage de détails et d'animation. Le jeu est un prototype avancé, pas encore une version finale.
