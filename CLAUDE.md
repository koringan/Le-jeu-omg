# SISYPHUS

Incrémental PC en 3D (Godot 4.8, GDScript), dans `SISYPHUS_V9_2/`. Le dossier garde son vieux nom parce que la CI et l'export en dépendent. On répond à mARIUS en français.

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
- Le jeu vise le PC et le travail physique actif (Quadrillion Carrots, Moon Sweeper), pas l'attente d'un jeu de téléphone. mARIUS a fait retirer la barre de cadence : pas de rythme à tenir.
