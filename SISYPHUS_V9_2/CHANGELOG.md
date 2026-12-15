# Journal des modifications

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
