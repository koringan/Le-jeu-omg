# SISYPHUS – An Incremental Myth | V10.3

Prototype Godot 4.x d'un incremental 3D inspiré du mythe de Sisyphe.

## Boucle actuellement implémentée
- Progression automatique lente, même sans interaction.
- Poussée active au clic gauche ou avec ESPACE, limitée par l'endurance.
- Sept améliorations : force, méthode, récupération, atelier de pierre, aides mécaniques, treuils et scribe.
- Ressources : effort disponible, savoir et éclats de pierre (1 palier tous les 100 mètres).
- Quatre événements narratifs déclenchés par les zones, avec choix et conséquences.
- Sauvegarde JSON automatique toutes les 15 secondes, après les choix/achats et à la fermeture, avec restauration des événements déjà vus.
- Gains hors ligne plafonnés à 8 heures, calculés sur la production passive et la génération de savoir.
- Aides mécaniques achetables avec le savoir : chaque aide apparaît physiquement près du rocher et augmente la production passive.
- Premier prestige narratif à partir de 2 000 mètres : le rocher retombe, les ressources temporaires sont réinitialisées et la faveur divine accorde des bonus permanents.
- Treuils visibles avec tambour animé, achetables avec les éclats et augmentant la production passive.
- Scribe et chroniques : poste de travail visible, achetable avec l'effort ; génère du savoir en continu, y compris hors ligne.
- Quatre zones visuelles temporaires qui changent avec la distance.
- Sentier incliné avec collision physique, rocher dynamique, caméra suiveuse et repères recyclés au fil de l’ascension.
- Poussée active et production passive appliquées sous forme de forces au rocher ; la distance est calculée depuis son déplacement réel.
- Animation corporelle procédurale de Sisyphe : deux bras et deux jambes articulés visuellement, inclinaison du torse et mouvement de poussée.
- Décor de montagne enrichi : stèles, arbres morts, amas rocheux et brasiers.
- Caméra réglable à la molette, avec recentrage du zoom par la touche R.
- Recyclage des repères corrigé : chaque élément conserve un espacement distinct, même lorsque plusieurs sont replacés pendant la même image.

## Lancer le jeu
Ouvrir le dossier `SISYPHUS_V9_2` avec Godot 4.4.1 ou une version Godot 4.x compatible, puis lancer `project.godot`. Maintenir clic gauche ou ESPACE pour pousser.

## État honnête du prototype
Les personnages, rochers et décors sont des primitives générées par code. Le rocher utilise un corps rigide et une collision sur la rampe ; ses paramètres physiques sont encore à équilibrer en test de jeu. Les aides mécaniques sont une première automatisation visuelle rudimentaire ; les chaînes de machines et automatisations avancées restent à développer. Le prestige existe sous une première forme fonctionnelle, mais reste à enrichir. Il n'y a pas encore d'assets finaux, d'animation de personnage aboutie, de simulation physique détaillée pour les personnages et les machines, ni de système audio final.

L'archive `SISYPHUS_Godot_Starter_V8.zip` reste intacte à la racine du dépôt. La V10.3 est la version de travail actuelle, rangée dans le dossier stable `SISYPHUS_V9_2` ; la V9.1 reste conservée dans son dossier séparé. Les versions précédentes ont progressivement ajouté gains hors ligne, automatisations, prestige, pente physique, animation corporelle, diversité du décor et zoom caméra.

**Validation :** la V10.2 a passé la validation automatisée headless de Godot 4.4.1 sur GitHub Actions (import, analyse et lancement de la scène). La V10.3 doit encore passer cette même validation ; le comportement physique et l'équilibrage restent à vérifier en session de jeu.
