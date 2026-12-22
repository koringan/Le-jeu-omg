# SISYPHUS

Incrémental PC en 3D (Godot 4.8, GDScript), dans `SISYPHUS_V9_2/`. Le dossier garde son vieux nom parce que la CI et l'export en dépendent. On répond à mARIUS en français.

## Direction du jeu (décidée par mARIUS le 22/12/2026, s'impose à tous les fils)

SISYPHUS est un **incrémental PC de type jeu Steam**, dans la famille de Quadrillion Carrots, Moon Sweeper, No Asteroids et Project P.I.T.T. Ce n'est pas un idle de téléphone ni un jeu de rythme. Chaque lot doit rapprocher le jeu de ces repères :

- **Des montées courtes et actives.** Une montée est une « run » : le joueur agit tout le temps (pousser, diriger, esquiver, ramasser), et elle se termine vite (chute au sommet ou à bout de forces).
- **Entre deux montées, on dépense.** La chute mène à un moment d'achat clair et rapide, puis on relance aussitôt.
- **Un grand arbre de petits achats.** Beaucoup de nœuds bon marché, puis des paliers qui changent la façon de jouer. Chaque montée doit aller visiblement plus loin que la précédente.
- **Des chiffres qui grimpent et un retour fort.** Gains visibles à l'écran, impacts, sons. Le joueur sent sa puissance augmenter.
- **L'automatisation se gagne.** Ce que le joueur fait à la main au début (ramasser, pousser) s'automatise par des achats.
- **Une fin qu'on atteint en quelques heures** (les Fatalités, puis l'Ennui des dieux), sans mur où l'on attend sans rien faire.
- **Pour le PC :** clavier et souris, pas de temps d'attente imposé.

Avant de proposer ou de coder une fonction, se demander si elle rend la montée plus active, l'achat plus satisfaisant ou la progression plus visible. Sinon, elle passe après.

## Vérifier

- `scripts/check.sh` : import, démarrage, sauvegardes, et les tests modifiés sur la branche. À lancer avant de dire qu'un travail est fini.
- `scripts/check.sh --all` : tout, exactement comme la CI. `scripts/check.sh lore rites` : ces tests seulement.
- Pour un changement que le joueur voit ou sent, suivre aussi la skill `verify` : elle joue au vrai jeu et prend des photos.
- Un nouveau test est un fichier `tests/<nom>_test.gd` qui affiche `<NOM>_TEST_OK`. Il est pris tout seul, sans toucher à la CI.

## Ce que le code ne dit pas

- Les sauvegardes de mARIUS doivent toujours se recharger, car sa vraie partie dure depuis la V15.25. Une clé nouvelle est donc facultative, une clé existante garde son sens, et `custom_user_dir_name` ne change pas (sinon le jeu ne retrouve plus la partie).
- Quand le format change, ajouter dans `tests/fixtures/` une sauvegarde de la version précédente et la couvrir dans `legacy_saves_test`, plutôt que retoucher les anciennes.
- `user://` est le dossier de la vraie partie, et plusieurs tests y écrivent. Les lancer par `scripts/check.sh`, qui leur donne un dossier vide. Un Godot lancé à la main sur le PC de mARIUS écrit dans sa partie.
- Si un test semble faux, le dire et expliquer pourquoi, plutôt que l'assouplir pour qu'il passe : la CI est le seul contrôle avant `main`.
- Le rendu d'ici est logiciel. Une photo montre ce qui s'affiche, pas les FPS ni le ressenti : ceux-là se jugent sur le PC de mARIUS, et le compte rendu dit ce qui n'a pas été vérifié.
- `main` reçoit directement les lots (pas de pull request), une fois la CI verte sur la branche. Chaque lot de jeu prend le numéro V16.xx libre suivant dans `project.godot` et `CHANGELOG.md`. Un changement d'outillage n'en prend pas.
- Voir « Direction du jeu » plus haut. mARIUS a fait retirer la barre de cadence : pas de rythme à tenir (le coup frappé de la V16.32 reste facultatif).
