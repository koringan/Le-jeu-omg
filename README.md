## V12.3 — Épreuves déclenchées par les gardiens
- Chaque épreuve commence lorsque le gardien devient accessible, pas depuis le début de l’ascension.
- Atlas demande 90 s de poussée active après sa rencontre ; Cerbère, 30 s d’élan élevé.
- La Sentinelle exige deux niveaux d’infrastructure et un niveau de scribe supplémentaires ; le Tartare, deux bénédictions supplémentaires et un pacte.
- Les points de départ sont sauvegardés pour éviter les progrès rétroactifs et les réinitialisations abusives.

## V10.65 — Résonances divines
- Combinaisons de pactes, spécialisations et doctrines avec bonus supplémentaires et contreparties atténuées.

## V10.65 — Pactes divins\n- Choix exclusif entre Zeus, Athéna et Héphaïstos, avec bonus et contrepartie propres.\n- Débloqués après le premier prestige, coût de 3 faveurs, renouvelables à chaque ascension et consignés dans le registre.\n\n# SISYPHUS — An Incremental Myth

## Version de travail : V11.2

### V10.60 — Récits liés aux infrastructures
- Événements 18–20 à 9 000–10 000 m : choix et récompenses adaptés à l’atelier, à la doctrine et au réseau mécanique.

### V10.59 — Infrastructures vivantes
- Atelier de pierre visible et évolutif, renforts/engrenages sur les treuils, accumulation de livres autour du scribe.
- Construction ponctuelle et animation légère pour limiter le coût par frame.

### V10.58 — Doctrines d’automatisation
- Trois spécialisations exclusives des infrastructures, avec prérequis, coûts et bonus différents.
- Choix unique par ascension, effets sur la production passive et le savoir, sauvegarde et remise à zéro au prestige.

### V10.57 — Récits de haute altitude
- Quatre événements mythologiques supplémentaires jusqu’à 8 500 m, chacun avec deux choix et des récompenses distinctes.
- Le système de rattrapage séquentiel des événements continue de fonctionner après les gains hors ligne.

### V10.56 — Épreuves de la montagne
- Quatre objectifs cumulés par ascension : 30 s de poussée active, 150 points d’endurance récupérés, 15 s d’élan élevé et quatre niveaux d’ingénierie.
- Déblocage progressif, récompenses de faveur divine, sauvegarde et remise à zéro au prestige.\n\n### V10.55 — Biomes à effets de gameplay\n- Chaque région modifie réellement la stratégie : récupération dans les Bois de l’Oubli, puissance risquée dans les Marches de Cendre, automatisation et savoir au Seuil des Dieux.\n- Les bonus/malus sont visibles dans le HUD et pris en compte dans les gains hors ligne.

Prototype incrémental 3D sous Godot 4.x. Le projet actif se trouve dans `SISYPHUS_V9_2/` (nom historique conservé pour les chemins).

### V10.54
- Animation de poussée progressive et synchronisée avec la vitesse réelle du rocher.
- Posture de fatigue à faible endurance et respiration légère au repos.
- Animation procédurale légère, sans squelette ni simulation coûteuse.

### V10.54
- Brume de profondeur adaptée à chacun des quatre biomes.
- Crêtes lointaines teintées selon la palette de la région.
- Réglages d'environnement natifs, sans brouillard volumétrique ni lumière additionnelle.

### Dernier build Windows validé
Le build Windows V10.54 sera publié après validation du démarrage headless et de l'export.

### Lancer le jeu
Ouvrir `SISYPHUS_V9_2/project.godot` avec Godot 4.4.1 ou compatible, puis lancer la scène principale. Clic gauche ou ESPACE pour pousser, MAJ pour la poussée héroïque, K pour l'arbre de compétences, molette pour zoomer, R pour recentrer et Échap pour pause.

### État honnête
Les contrôles CI vérifient l'import/analyse Godot et l'export Windows ; ils ne remplacent pas une session de test en jeu. Le rendu réel, l'équilibrage, l'audio, les performances FPS et la compatibilité matérielle restent à vérifier manuellement. Le projet est un prototype avancé, pas encore une version finale.


## Diagnostic Windows
Si le jeu affiche un écran gris, extrayez entièrement l'archive puis lancez `Launch-Sisyphus-Diagnostic.bat`. Le fichier `sisyphus.log` sera généré à côté de l'exécutable et ouvert automatiquement.
