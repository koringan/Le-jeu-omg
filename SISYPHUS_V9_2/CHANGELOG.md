## V10.0 — Rocher physique et montée continue
- Le rocher est désormais un RigidBody3D avec masse, gravité, inertie, collision sphérique et rotation issue du contact avec le sol.
- Le sentier possède une collision statique inclinée ; les forces de poussée et de production passive agissent sur le rocher.
- La distance et la vitesse affichées proviennent du déplacement physique réel du rocher, et non plus d'un compteur qui le déplace artificiellement.
- La sauvegarde repositionne le rocher à la distance restaurée ; le prestige le replace au départ et annule sa vitesse.
- Le décor recycle les repères au fil de l'ascension pour éviter de gravir une pente vide.
- Les paramètres de friction et d'amortissement sont réglés pour conserver une progression passive lente et une poussée active nettement plus efficace.

## V9.9 — Pente et suivi de caméra
- Le sentier est incliné dans le sens de la montée et recalé en hauteur pour rejoindre la position initiale de Sisyphe.
- La progression visuelle suit une pente : Sisyphe, le rocher, les aides, les treuils et le poste du scribe gagnent de l'altitude ensemble.
- La caméra accompagne désormais la montée au lieu de laisser le groupe défiler hors du cadre.
- Le rocher tourne davantage avec la progression pour renforcer la lecture de l'effort.
- Les repères du sentier sont recalés sur la pente.

## V9.7 — Fiabilisation des automatisations
- Déclaration explicite des listes d'aides, treuils et tambours : corrige une erreur de script qui empêchait leur utilisation.
- La poussée active et l'animation de Sisyphe sont suspendues pendant les événements narratifs.

# Journal des modifications

## V9.6 — Treuil de fortune
- Nouvelle amélioration achetable avec les éclats de pierre.
- Chaque niveau construit un treuil en 3D près du chemin, avec un tambour animé.
- Chaque treuil augmente la production passive.
- Les machines sont reconstruites depuis les niveaux sauvegardés et disparaissent au prestige.
- Sisyphe, le rocher, les aides et les treuils avancent désormais ensemble sur le chemin.
- La gestion des entrées évite qu'une poussée reste bloquée lorsqu'un bouton est relâché sur l'interface.

## V9.5 — Le premier retour du rocher
- Prestige disponible à partir de 2 000 mètres.
- Le joueur reçoit de la faveur divine selon la distance atteinte ; la faveur augmente durablement la force et la production passive.
- Le prestige réinitialise les ressources temporaires, les améliorations et les événements de la montée, mais conserve la faveur divine.
- Les aides mécaniques sont retirées proprement au prestige.
- Les valeurs de production et de force sont maintenant sauvegardées pour conserver les bonus des choix narratifs.

## V9.4 — Premières aides mécaniques
- Nouvelle amélioration achetable avec le savoir : Aide mécanique.
- Chaque niveau ajoute un personnage secondaire visible près du rocher.
- Chaque aide augmente la production passive et est restaurée depuis la sauvegarde.
- Ajout de l'affichage du coût en savoir et désactivation du bouton si le coût n'est pas atteint.

## V9.3 — Gains hors ligne
- Le jeu calcule la production passive écoulée depuis la dernière sauvegarde, avec un plafond de 8 heures.
- Les gains hors ligne ajoutent distance, effort et éclats de pierre selon les paliers franchis.
- Le récapitulatif des gains est affiché dans le panneau de statistiques.
- Le timestamp est inclus dans la sauvegarde locale.

## V9.2 — Fiabilisation de la boucle
- La poussée utilise maintenant `_unhandled_input` : cliquer sur un bouton d'amélioration ne déclenche plus simultanément la poussée.
- Les éclats de pierre sont gagnés à chaque palier de 100 mètres et affichés dans les statistiques.
- Les éclats et les événements déjà rencontrés sont sauvegardés.
- Les événements ne se répètent plus après rechargement : leurs identifiants sont persistés sous forme de chaînes, comme dans le JSON.
- La zone correspondant à la distance sauvegardée est réappliquée au chargement.

## V9.1
- Ajout d'une représentation 3D temporaire de Sisyphe et du rocher.
- Ajout d'une interface d'améliorations avec coûts évolutifs.
- Ajout de dialogues interactifs et de choix ayant des effets réels.
- Ajout de sauvegarde locale JSON et restauration de la progression.
- Conservation de l'archive V8 originale dans le dépôt.


## V10.1 — Animation corporelle de Sisyphe
- Remplacement du bras unique par deux bras distincts et ajout de deux jambes visibles.
- Animation procédurale synchronisée avec la poussée : oscillation des membres, léger mouvement vertical et inclinaison du torse.
- Retour à une posture neutre lorsque Sisyphe ne pousse pas ou qu'un événement narratif est ouvert.
- Cette animation reste une étape de prototype ; elle ne remplace pas un véritable rig squelettique ni des animations finales.


## V10.2 — Décor vivant et caméra réglable
- Quatre types de repères remplacent la répétition de stèles identiques : stèles, arbres morts, amas de rochers et brasiers.
- Zoom de caméra à la molette, borné pour éviter de traverser le décor ; touche R pour retrouver le cadrage initial.
- Indications de commandes mises à jour dans l'interface.
- Nom du projet et de la scène principale alignés sur V10.2.
