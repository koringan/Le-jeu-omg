# Consignes de relecture

Le pire ici est une partie perdue ou abîmée : une sauvegarde qui ne se recharge pas, un achat ou un sommet qui disparaît, une progression bloquée. C'est toujours Important.

- Une affirmation sur le comportement cite un fichier et une ligne.
- Si un défaut se répète ailleurs, le dire, pour que tous les cas soient corrigés.
- Quand `save_io.gd`, `save_migration.gd` ou une clé sauvegardée change, vérifier qu'une ancienne sauvegarde sans cette clé, ou avec un mauvais type, se charge encore.
- Quand les touches, le focus ou un panneau changent, vérifier qu'ESPACE n'active aucun bouton : c'est déjà arrivé à mARIUS en jouant, l'arbre s'ouvrait à chaque poussée.
- Quand un test change en même temps que le code qu'il couvre, vérifier qu'il exige toujours autant.
- Un coût ajouté à chaque image (lumière, particules, reconstruction de maillage) est à signaler.
- Ignorer les fichiers `.uid`, les ressources générées et ce que `scripts/check.sh` contrôle déjà.
- Le style et les noms sont des détails : cinq au plus.
