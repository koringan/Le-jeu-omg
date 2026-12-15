# SISYPHUS – An Incremental Myth | V10.2

Prototype Godot 4.x d'un incremental 3D inspiré du mythe de Sisyphe.

## Boucle actuellement implémentée
- Progression automatique lente, même sans interaction.
- Poussée active au clic gauche ou avec ESPACE, limitée par l'endurance.
- Sept améliorations : force, méthode, récupération, atelier de pierre, aides mécaniques, treuils et scribe.
- Ressources : effort disponible, savoir et éclats de pierre (1 palier tous les 100 mètres).
- Quatre événements narratifs déclenchés par les zones, avec choix et conséquences.
- Sauvegarde JSON automatique toutes les 15 secondes, après les choix/achats et à la fermeture, avec restauration des événements déjà vus.
- Gains hors ligne plafonnés à 8 heures, calculés sur la production passive et la génération de savoir ; le récapitulatif est affiché au retour.
- Aides mécaniques achetables avec le savoir : chaque aide apparaît physiquement près du rocher et augmente la production passive.
- Premier prestige narratif à partir de 2 000 mètres : le rocher retombe, les ressources temporaires sont réinitialisées et la faveur divine accorde des bonus permanents.
- Les bonus issus des choix narratifs sont désormais sauvegardés, même lorsqu'ils ne correspondent pas à une amélioration.
- Les aides acquises sont recréées au chargement de la sauvegarde.
- Treuils de fortune : machines visibles avec tambour animé, achetables avec les éclats et augmentant la production passive.
- Scribe et chroniques : poste de travail visible, achetable avec l'effort ; génère du savoir en continu, y compris hors ligne. Le savoir permet désormais de financer durablement les aides mécaniques.
- Quatre zones visuelles temporaires qui changent avec la distance.
- Sentier incliné avec collision physique, rocher dynamique, caméra suiveuse et repères recyclés au fil de l’ascension.
- Poussée active et production passive appliquées sous forme de forces au rocher ; la distance est calculée depuis son déplacement réel.
- Première animation corporelle procédurale de Sisyphe : deux bras et deux jambes articulés visuellement, inclinaison du torse et mouvement de poussée synchronisé avec l'effort.
- Décor de montagne enrichi avec quatre familles de repères : stèles, arbres morts, amas rocheux et brasiers.
- Caméra suiveuse réglable à la molette, avec recentrage du zoom par la touche R.

## Lancer la V10.1
Ouvrir le dossier `SISYPHUS_V9_2` avec Godot 4.x, puis lancer `project.godot`. Maintenir clic gauche ou ESPACE pour pousser.

## État honnête du prototype
Les personnages, rochers et décors sont des primitives générées par code. Le rocher utilise désormais un corps rigide et une collision sur la rampe ; ses paramètres physiques sont encore à équilibrer en test de jeu. Les éclats peuvent être dépensés dans l’Atelier de pierre pour augmenter la production passive. Les aides mécaniques sont une première automatisation visuelle rudimentaire ; les chaînes de machines et automatisations avancées restent à développer. Le prestige est désormais présent sous une première forme fonctionnelle, mais il reste à enrichir. Il n'y a pas encore d'assets finaux, d'animation de personnage aboutie ni de simulation physique détaillée pour les personnages et les machines.

L'archive `SISYPHUS_Godot_Starter_V8.zip` reste intacte à la racine du dépôt. La V10.1 est la version de travail actuelle, rangée dans le dossier stable `SISYPHUS_V9_2` ; la V9.1 reste conservée dans son dossier séparé. La V9.3 a ajouté les gains hors ligne plafonnés ; la V9.4 ajoute les aides mécaniques visibles ; la V9.5 introduit le premier prestige ; la V9.6 ajoute le treuil mécanique ; la V9.8 ajoute une source durable de savoir avec un poste de scribe visible ; la V9.9 incline le sentier et ajoute le suivi de caméra ; la V10.0 introduit la poussée physique, les collisions et la progression mesurée sur le mouvement du rocher ; la V10.1 ajoute une première animation corporelle de Sisyphe ; la V10.2 diversifie les repères du décor et ajoute le zoom caméra.

**Validation :** les modifications sont publiées sur GitHub. La V9.9 a passé la validation automatisée headless de Godot 4.4.1 sur GitHub Actions. La validation de la V10.2 est en attente ; le comportement physique et l'équilibrage restent à vérifier en session de jeu.
