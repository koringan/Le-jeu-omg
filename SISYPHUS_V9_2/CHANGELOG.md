# Journal des modifications

## V10.3 — Recyclage des décors fiabilisé
- Correction du recyclage simultané des repères : plusieurs éléments replacés pendant la même image ne se retrouvent plus tous à la même coordonnée.
- Chaque repère reçoit un emplacement distinct en conservant l'espacement de la file de décor.
- Documentation et métadonnées du projet alignées sur la version V10.3.

## V10.2 — Décor vivant et caméra réglable
- Quatre types de repères remplacent la répétition de stèles identiques : stèles, arbres morts, amas de rochers et brasiers.
- Zoom de caméra à la molette, borné pour éviter de traverser le décor ; touche R pour retrouver le cadrage initial.
- Indications de commandes mises à jour dans l'interface.
- Nom du projet et de la scène principale alignés sur V10.2.

## V10.1 — Animation corporelle de Sisyphe
- Remplacement du bras unique par deux bras distincts et ajout de deux jambes visibles.
- Animation procédurale synchronisée avec la poussée : oscillation des membres, léger mouvement vertical et inclinaison du torse.
- Retour à une posture neutre lorsque Sisyphe ne pousse pas ou qu'un événement narratif est ouvert.
- Cette animation reste une étape de prototype ; elle ne remplace pas un véritable rig squelettique ni des animations finales.

## V10.0 — Rocher physique et montée continue
- Le rocher est désormais un RigidBody3D avec masse, gravité, inertie, collision sphérique et rotation issue du contact avec le sol.
- Le sentier possède une collision statique inclinée ; les forces de poussée et de production passive agissent sur le rocher.
- La distance et la vitesse affichées proviennent du déplacement physique réel du rocher, et non plus d'un compteur qui le déplace artificiellement.
- La sauvegarde repositionne le rocher à la distance restaurée ; le prestige le replace au départ et annule sa vitesse.
- Le décor recycle les repères au fil de l'ascension pour éviter de gravir une pente vide.

## V9.9 — Pente et suivi de caméra
- Le sentier est incliné dans le sens de la montée et recalé en hauteur pour rejoindre la position initiale de Sisyphe.
- La progression visuelle suit une pente : Sisyphe, le rocher, les aides, les treuils et le poste du scribe gagnent de l'altitude ensemble.
- La caméra accompagne désormais la montée au lieu de laisser le groupe défiler hors du cadre.

## V9.8 — Scribe et chroniques
- Nouvelle amélioration qui génère du savoir en continu.
- Poste de scribe visible, reconstruit au chargement.
- Production de savoir prise en compte dans les gains hors ligne et la sauvegarde.

## V9.7 — Fiabilisation des automatisations
- Déclaration explicite des listes d'aides, treuils et tambours.
- La poussée active et l'animation de Sisyphe sont suspendues pendant les événements narratifs.

## V9.6 — Treuil de fortune
- Nouvelle amélioration achetable avec les éclats de pierre.
- Chaque niveau construit un treuil en 3D près du chemin, avec un tambour animé.
- Chaque treuil augmente la production passive.

## V9.5 — Le premier retour du rocher
- Prestige disponible à partir de 2 000 mètres.
- La faveur divine augmente durablement la force et la production passive.
- Le prestige réinitialise les ressources temporaires, les améliorations et les événements de la montée, mais conserve la faveur divine.

## V9.4 — Premières aides mécaniques
- Nouvelle amélioration achetable avec le savoir.
- Chaque niveau ajoute un personnage secondaire visible près du rocher et augmente la production passive.

## V9.3 — Gains hors ligne
- Production passive hors ligne plafonnée à 8 heures.
- Gains de distance, effort, savoir et éclats selon les paliers franchis.

## V9.2 — Fiabilisation de la boucle
- La poussée utilise `_unhandled_input` pour éviter les activations involontaires depuis l'interface.
- Les éclats de pierre et les événements déjà rencontrés sont sauvegardés.

## V9.1
- Première représentation 3D temporaire de Sisyphe et du rocher.
- Améliorations, dialogues interactifs et sauvegarde locale JSON.
- Conservation de l'archive V8 originale dans le dépôt.
