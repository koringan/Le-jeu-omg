---
name: verify
description: Vérifier un changement de SISYPHUS en jouant au vrai jeu (touches, photos, vieille sauvegarde). À suivre avant de pousser un changement que le joueur voit ou sent.
---

# Vérifier en jouant

Tout marche depuis un clone neuf, sans écran. Le jeu reçoit un dossier de données vide : la vraie partie n'est pas touchée.

1. `scripts/check.sh` télécharge Godot si besoin, importe le projet et lance les contrôles rapides.
2. Jouer la partie du jeu qui a changé :

   ```bash
   tools/verify/joue.sh /tmp/photos attendre:1 clic:800,670 tenir:Z:5 photo:montee touche:K attendre:1 photo:tablette
   ```

   `clic:800,670` ferme le panneau « Premiers pas », qui bloque les touches au début d'une partie neuve. Les étapes sont décrites en tête de `tools/verify/joue.gd`. Chaque étape affiche la distance, l'endurance et la phase.
3. Partir d'une vraie progression quand le changement arrive plus tard dans le jeu, ou touche aux sauvegardes :

   ```bash
   tools/verify/joue.sh /tmp/photos --save SISYPHUS_V9_2/tests/fixtures/save_v15_75.json attendre:2 photo:reprise
   ```

4. Essayer ce qui doit échouer : un achat sans assez de Foi, la touche pendant une pause ou un panneau ouvert, un appui répété.
5. Regarder les photos soi-même (outil Read) : texte coupé, panneaux superposés, objet noir ou flottant, Sisyphe caché.
6. Dans le compte rendu, joindre la sortie de `check.sh` et une photo utile, et dire ce qui n'a pas été vérifié.

Compter environ une minute par partie courte : la 3D n'est dessinée que pour les photos. Pour l'éclairage, la brume ou les ombres, le rendu Vulkan est plus proche du PC : `apt-get update && apt-get install -y mesa-vulkan-drivers`, puis `DRIVER=vulkan` devant la commande.

Le rendu logiciel ne permet de conclure ni sur les FPS, ni sur le ressenti, ni sur le son.
