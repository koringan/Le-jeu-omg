## V15.2 — Numérotation, historique visuel et CI renforcée
- La version suit désormais V15.x ; le CHANGELOG documente le lot visuel publié sous les étiquettes V11.4 → V11.15.
- Test headless de sauvegarde/chargement : `godot --headless --path SISYPHUS_V9_2 -s res://tests/save_roundtrip_test.gd` (exécuté par la CI).

## V15.1 — Limite FPS et moniteur de performances
- Ajoute une limite configurable à 60, 120, 240 FPS ou illimitée.
- Ajoute un moniteur de performances activable avec F3, affichant FPS moyen et temps moyen d’image.
- La limite FPS est sauvegardée ; le moniteur reste désactivé par défaut.

## V10.63 — Épreuves de spécialisation
- Chaque voie possède un objectif de prestige distinct : Champion (120 s de poussée active), Ingénieur (8 niveaux d’infrastructure), Chroniqueur (250 savoir et 2 niveaux de scribe), Oracle (3 bénédictions divines). Tous exigent 3 000 m.
- L’objectif est affiché dans l’arbre de compétences. Sa réussite accorde +2 faveurs divines au prestige ; le prestige reste disponible même si l’épreuve échoue.
- Le résultat et la récompense sont archivés dans le registre des ascensions.

## V10.63 — Registre des ascensions
- Chaque prestige archive la distance, la spécialisation, la maîtrise, la doctrine, les niveaux d’infrastructure et la faveur gagnée.
- Le registre conserve les 12 dernières ascensions dans la sauvegarde et affiche les 5 plus récentes dans l’arbre de compétences.
- Les archives sont conservées entre les prestiges et les anciennes sauvegardes restent compatibles.

# SISYPHUS – An Incremental Myth | V10.63

## V10.63 — Mémoire des ascensions
- Au prestige, la spécialisation de l’ascension achevée gagne un rang d’héritage permanent (maximum 10 par voie).
- Champion : +2,5 % force active et +1,5 % récupération par rang ; Ingénieur : +2,5 % force passive ; Chroniqueur : +2,5 % savoir ; Oracle : +1 % à force active, passive et savoir.
- Héritages sauvegardés, conservés entre les prestiges et affichés dans l’arbre de compétences.

## V10.60 — Récits liés aux infrastructures
- Trois événements à 9 000, 9 500 et 10 000 m adaptent leur texte et leurs choix aux niveaux de l’atelier, à la doctrine et au réseau mécanique.
- Les récompenses de la forge évoluent avec l’atelier ; le conseil divin spécialise la récompense selon la doctrine ; l’héritage tient compte du niveau cumulé des machines.
- Les choix restent facultatifs et utilisent le système de sauvegarde et de chronique existant.

## V10.59 — Infrastructures vivantes
- Atelier de pierre visible dès le premier niveau : établi et blocs, puis échafaudage, marteau animé et foyer émissif selon les niveaux.
- Treuils renforcés visuellement à partir des niveaux 2 et 3 (renforts et engrenages).
- Scribe entouré de livres qui s’accumulent avec ses niveaux.
- Géométrie reconstruite uniquement lors d’un achat/chargement ; animation légère pendant la simulation.

## V10.58 — Doctrines d’automatisation
- À partir de 1 500 m, choix d’une doctrine unique par ascension, selon les infrastructures construites.
- Chaîne de traction : aide + treuil, 12 éclats, +28 % de force passive.
- Cercle des archivistes : aide + scribe, 80 savoir, +30 % de production de savoir.
- Atelier coopératif : atelier Nv.2 + aide Nv.2 + treuil, 18 éclats + 45 savoir, +18 % force passive et +15 % récupération.
- Choix inscrit dans la chronique, sauvegardé et réinitialisé au prestige.

## V10.57 — Quatre nouveaux récits de haute altitude
- Événements 14 à 17 entre 7 000 et 8 500 m : jardins des Hespérides, labyrinthe de Dédale, miroir de Narcisse et porte du firmament.
- Chaque récit propose deux voies de récompense : faveur divine, puissance active/passive, éclats ou production de savoir.
- Les événements utilisent le système de reprise séquentielle : aucun récit franchi hors ligne n’est perdu.

## V10.56 — Épreuves de la montagne
- Quatre objectifs par ascension, déverrouillés à 500, 1 000, 1 500 et 2 000 m.
- Pousser 30 secondes au total ; récupérer 150 points d’endurance ; maintenir un élan d’au moins 75 % pendant 15 secondes ; développer quatre niveaux d’ingénierie.
- Récompenses : 1, 1, 2 et 2 faveurs divines. Progression cumulée sauvegardée, réinitialisée au prestige et affichée dans l’arbre de compétences.
- Les objectifs restent réalisables après leur déblocage, même si la distance a progressé hors ligne.\n\n## V10.55 — Biomes à effets de gameplay\n- Les Bois de l’Oubli accélèrent la récupération de 25 %, mais réduisent la poussée active de 8 %.\n- Les Marches de Cendre renforcent la poussée active de 15 %, au prix de 20 % d’endurance consommée en plus et de 10 % de savoir en moins.\n- Le Seuil des Dieux augmente la force passive de 12 % et le savoir de 25 %, mais réduit la récupération de 10 %.\n- Les modificateurs sont intégrés aux calculs de progression hors ligne et affichés directement sous le nom du biome.

## V10.54 — Correctifs de compatibilité Godot 4.4
- Correction du paramètre de brouillard : `fog_enabled` active déjà le brouillard de profondeur, sans propriété `fog_depth_enabled`.
- Correction du rendu des particules CPU : utilisation de `CPUParticles3D.mesh`.

## V10.54 — Poussée incarnée et fatigue visible
- Transition fluide entre repos et poussée ; l'animation suit la vitesse réelle du rocher.
- Inclinaison, bras et jambes réagissent à l'effort ; une posture distincte signale la faible endurance.
- Au repos, une respiration discrète maintient le personnage vivant sans animation coûteuse.

## V10.54 — Silhouette et détails de Sisyphe
- Refonte légère du personnage procédural : écharpe diagonale, broche, épaulières, brassards, genouillères et rivets en matériaux réutilisés.
- Ajout de détails faciaux lisibles (yeux, sourcils, nez et oreilles) pour mieux identifier son orientation vers le rocher.
- L’écharpe accompagne le cycle de poussée avec une oscillation discrète ; aucune ressource externe ni squelette coûteux ajouté.

## V10.54 — Identité visuelle des biomes et lisibilité de l’arbre
- Renforcement des silhouettes propres à chaque région : obélisques et sigils dans les Marches des Exilés, veines incandescentes dans les Marches de Cendre et arches de colonnes au Seuil des Dieux.
- Ajout d’accents émissifs réutilisant les matériaux partagés du biome pour limiter les allocations et conserver un coût de rendu maîtrisé.
- L’arbre de compétences dispose désormais d’une zone défilante afin d’éviter que ses sections inférieures soient coupées selon la résolution.
- Correction définitive du retour à la ligne des boutons de reliques et clarification de l’objectif de savoir détenu.

## V10.54 — Épreuves divines et héritage des ascensions
- Ajout de trois épreuves permanentes débloquées après le premier prestige et réinitialisées à chaque nouvelle ascension : atteindre 3 000 m, conserver 120 savoir et développer quatre niveaux d’ingénierie.
- Chaque épreuve accomplie accorde automatiquement deux faveurs divines supplémentaires ; la progression et les récompenses sont sauvegardées et les objectifs sont aussi vérifiés après les gains hors ligne.
- Correction de l’affichage des retours à la ligne sur les boutons de reliques éternelles.
- Les trois reliques permanentes de V10.54 restent achetables jusqu’au rang 5 et leurs effets sont conservés entre les ascensions.

## V10.54 — Longue ascension et événements garantis
- Ajout de cinq serments au-delà de 5 000 m, jusqu’à 15 000 m, avec récompenses croissantes en effort, savoir et éclats.
- Ajout de trois événements mythologiques supplémentaires entre 5 500 et 6 500 m, avec choix et récompenses distincts.
- Correction de progression : les événements franchis pendant les gains hors ligne ou par saut de distance sont désormais rejoués dans l’ordre, un par un, au lieu d’être perdus.
- À la reprise d’une sauvegarde située loin dans l’ascension, le premier événement encore inédit est présenté automatiquement.


## V10.54 — Héritage éternel des ascensions
- Ajout d’un compteur d’ascensions sauvegardé et affiché lors du prestige.
- Déblocage après le premier prestige de trois reliques permanentes achetables avec la faveur divine : Couronne du conquérant (+2 % force active/rang), Sablier des cycles (+2 % force passive/rang) et Tablette de mémoire (+2 % savoir/rang).
- Chaque relique possède cinq rangs, avec un coût croissant ; les bonus s’appliquent aussi aux gains hors ligne et survivent aux prestiges.

## V10.54 — Tutoriel et paramètres
- Tutoriel de première partie expliquant les commandes, les ressources, les améliorations, l'automatisation et le prestige ; son affichage est mémorisé.
- Panneau de paramètres accessible depuis la pause : ombres, mode fenêtré/plein écran et volume des effets sonores.
- Préférences et état du tutoriel persistés dans la sauvegarde ; garde spécifique pour l'exécution headless.


## V10.54 — Treuils réellement reliés au rocher
- Ajout d'un câble tendu visible entre chaque treuil et le rocher ; sa longueur et son orientation suivent la position réelle du rocher.
- Les tambours tournent en fonction de la vitesse physique mesurée, pour renforcer le lien visuel entre automatisation et progression.

## V10.54 — Automatisations vivantes
- Animation procédurale des bras des aides mécaniques, avec des cycles légèrement décalés pour éviter un mouvement parfaitement synchronisé.
- Ajout d'un bras articulé au scribe, animé en mouvement d'écriture sur son pupitre.
- Les animations restent légères : aucun squelette, AnimationPlayer ou ressource externe supplémentaire.


## V10.54 — Cohérence de l’interface
- Correction de l’indication de l’écran Progression : les quatre branches sont maintenant annoncées, avec les sept compétences et le Panthéon.

Prototype Godot 4.x d'un incremental 3D inspiré du mythe de Sisyphe.

## V10.54 — Dernier acte de l’ascension
- Ajout de deux événements mythologiques aux paliers de 4 500 m et 5 000 m : l’Épreuve du Tartare et le Dernier verrou.
- Les choix offrent des récompenses distinctes en faveur divine, savoir, force ou automatisation.
- Ajout d’un septième serment à 5 000 m, avec 750 effort, 80 savoir et 12 éclats.

## V10.54 — Retour visuel de la poussée héroïque
- Pendant les 5 secondes de capacité, les particules deviennent plus nombreuses et plus lumineuses ; la poussière tire vers l’or pâle.
- L’animation de Sisyphe accélère et son mouvement de poussée est plus marqué pendant le pouvoir.

## V10.54 — Poussée héroïque
- Nouvelle capacité active déclenchée avec MAJ ou le bouton dédié : Sisyphe pousse automatiquement pendant 5 secondes avec +80 % de force active et une charge d’élan accélérée.
- Activation : 25 points d’endurance ; recharge : 35 secondes. La capacité ne peut pas être lancée pendant un événement ou une pause.
- La recharge restante est sauvegardée et diminue également pendant les gains hors ligne ; le prestige réinitialise la capacité.

## Maîtrises de spécialisation V10.54
- Chaque spécialisation dispose d’une maîtrise exclusive, débloquée à 1 000 m et achetée avec sa ressource dédiée.
- Champion : dépense d’endurance réduite de 25 % pendant la poussée.
- Ingénieur : +20 % de force passive supplémentaire lorsque les assistants et les treuils sont tous deux actifs.
- Chroniqueur : +20 % de production de savoir et +10 savoir à chaque choix narratif.
- Élu des dieux : +12 % de force active, passive et production de savoir.
- La maîtrise est sauvegardée, inscrite dans les chroniques et réinitialisée au prestige.

## Arbre de compétences V10.54
- Quatrième branche permanente : Panthéon, avec les bénédictions de Zeus (force active), Athéna (production de savoir) et Héphaïstos (force passive).
- Les bénédictions dépensent la faveur divine sans diminuer le total historique qui renforce déjà les ascensions. Elles survivent aux prestiges et sont sauvegardées.
- Nouvel écran dédié accessible depuis le panneau Progression, organisé en quatre branches visuelles : Force & Endurance, Ingénierie, Savoir & Mémoire.
- Sept nœuds interactifs affichent niveau, effet, coût et état de déblocage. K ouvre l'arbre et Échap le ferme avant de mettre le jeu en pause.
- Les prérequis sont appliqués par le système d'achat ; les anciennes sauvegardes et niveaux sont conservés.
- À partir de 500 m, un choix exclusif par ascension : Champion (+20 % poussée, +15 % récupération), Ingénieur (+20 % automatique), Chroniqueur (+25 % savoir) ou Élu des dieux (+10 % force et savoir). Le choix est sauvegardé et revient à zéro au prestige.
- Six synergies croisées entre branches : Levier parfait, Atelier vivant, Transmission, Oracle d'Athéna, Ferveur électrique et Forge divine. Leurs effets sont appliqués à la poussée, la force passive, la récupération et la production de savoir.
- Les synergies sont affichées dans l'arbre et recalculées automatiquement à chaque achat ; elles s'appliquent aussi aux gains hors ligne.

## Optimisation et rendu V10.54
- Rafraîchissement de l'interface limité à 10 Hz au lieu de chaque image ; la simulation et la physique conservent leur cadence native.
- Paramètres visuels des particules actualisés à 10 Hz et uniquement lorsqu'ils changent.
- Matériaux des décorations partagés par biome pour réduire les allocations et les changements d'état.
- Ombres directionnelles activées avec distance maximale contrôlée ; caméra réglée pour éviter le rendu d'objets extrêmement lointains.
- Le renderer Compatibility est conservé pour maintenir une large compatibilité matérielle. Aucun FPS cible n'est annoncé sans benchmark sur plusieurs configurations.

## Boucle actuellement implémentée
- Progression automatique lente, même sans interaction.
- Poussée active au clic gauche ou avec ESPACE, limitée par l'endurance.
- Indicateur d'état : poussée active, repos automatique ou épuisement.
- Nouveau système d'élan : maintenir une poussée active charge progressivement une jauge jusqu'à 100 %, donnant jusqu'à +35 % de force active ; l'élan retombe progressivement au repos, à l'épuisement ou pendant un événement. La jauge est sauvegardée et réinitialisée au prestige.
- La poussière au pied du rocher réagit à l'élan : elle devient plus dense et passe progressivement d'une teinte minérale à une teinte dorée pendant une poussée soutenue.
- Barre de progression vers le prochain éclat de pierre, tous les 100 mètres.
- Nom du biome courant et progression vers la prochaine zone, avec indication de la dernière étape.
- Arbre de compétences organisé en quatre branches : Force & Endurance, Ingénierie & Automatisation, Savoir & Mémoire et Panthéon. Les nœuds Méthode, Récupération, Aide mécanique et Treuil ont des prérequis réels ; les boutons et infobulles indiquent les verrous.
- Sept améliorations : force, méthode, récupération, atelier de pierre, aides mécaniques, treuils et scribe. Chaque bouton affiche son effet, son niveau et le coût du prochain achat.
- Sept serments de progression entre 250 et 5 000 mètres, avec récompenses en effort, savoir et éclats ; panneau dédié en haut à droite affichant la progression et les gains du prochain serment. Les serments sont sauvegardés, calculés aussi après les gains hors ligne et réinitialisés au prestige.
- Ressources : effort disponible, savoir et éclats de pierre.
- Journal des chroniques : conserve les choix narratifs et les prestiges, jusqu'aux 40 événements les plus récents, avec sauvegarde persistante.
- Dix événements narratifs déclenchés au fil des zones, avec choix et conséquences distinctes : endurance, automatisation, force, savoir et faveur divine permanente.
- Sauvegarde JSON automatique toutes les 15 secondes, après les choix/achats et à la fermeture.
- Gains hors ligne plafonnés à 8 heures ; le palier d'éclats suivant est recalculé après leur attribution pour éviter les doublons.
- Aides mécaniques, treuils et poste de scribe visibles dans le monde et liés à leurs améliorations.
- Prestige narratif à partir de 2 000 mètres, avec faveur divine permanente, compteur d'ascensions et trois reliques éternelles achetables (force active, force passive, savoir), jusqu'à cinq rangs chacune.
- Sentier incliné avec collision physique, rocher dynamique, caméra suiveuse et repères recyclés.
- Distance et vitesse calculées depuis le déplacement réel du rocher.
- Animation corporelle procédurale de Sisyphe : bras, jambes, inclinaison du torse et mouvement de poussée.
- Silhouette du héros enrichie : tunique évasée, ceinture et boucle, bordure de vêtement, barbe, couronne de laurier et sandales.
- Poussière générée au pied du rocher pendant les poussées actives ; les particules s'arrêtent au repos, en cas d'épuisement, pendant les événements et à la pause.
- Décor de montagne : stèles, arbres morts, amas rocheux et brasiers, recolorés selon le biome.
- Quatre biomes différenciés par leurs palettes et leurs silhouettes : sentier ocre, conifères des bois froids, aiguilles de basalte volcanique et colonnes monumentales du seuil marbré.
- Ambiance atmosphérique propre à chaque biome : ciel, horizon, brouillard, lumière ambiante et couleur/intensité du soleil évoluent avec l'ascension.
- Effets sonores synthétiques originaux pour les achats, les choix narratifs et le prestige ; aucun fichier audio externe requis.
- Les changements de zone ne reconstruisent plus inutilement le décor lorsque le joueur reste dans le même biome.
- Caméra réglable à la molette, touche R pour recentrer.
- Pause via Échap ou le bouton dédié ; la simulation et le rocher sont immobilisés. La fenêtre mise en arrière-plan déclenche aussi une pause automatique.
- Sauvegarde manuelle accessible depuis le menu pause.
- Pieds de Sisyphe et bases des installations recalés sur la surface inclinée.

## Lancer le jeu
Ouvrir le dossier `SISYPHUS_V9_2` avec Godot 4.4.1 ou une version 4.x compatible, puis lancer `project.godot`. Maintenir clic gauche ou ESPACE pour pousser. Molette pour zoomer, R pour réinitialiser le cadrage, Échap pour mettre en pause.

## Export Windows
Le preset Windows Desktop et le workflow GitHub Actions produisent une archive Windows 64 bits. La validation V10.54 a réussi : [artefact Windows V10.54](https://github.com/koringan/Le-jeu-omg/actions/runs/49586322623), environ 33,1 Mo, disponible jusqu'au 14 janvier 2027.

## État honnête du prototype
Les personnages, rochers et décors sont des primitives générées par code. Le rocher utilise un corps rigide et une collision sur la rampe ; ses paramètres physiques sont encore à équilibrer en test de jeu. Les aides mécaniques sont une première automatisation visuelle rudimentaire ; les chaînes de machines et automatisations avancées restent à développer. Le prestige existe sous une première forme fonctionnelle. Il n'y a pas encore d'assets finaux, de rig/animations aboutis, de simulation physique des personnages et machines, ni de système audio final.

L'archive `SISYPHUS_Godot_Starter_V8.zip` reste intacte à la racine du dépôt. La V10.54 est la version de travail actuelle dans `SISYPHUS_V9_2` ; la V9.1 et l'archive V8 sont conservées séparément.

**Dernière validation complète : V10.54** — import, analyse du projet, lancement de la scène en mode headless, export Windows 64 bits et publication de l'artefact réussis. Le comportement physique, l'équilibrage, le rendu, l'audio, le tutoriel et le placement des modèles restent à vérifier en session de jeu réelle. Aucun benchmark FPS ni test sur plusieurs configurations matérielles n'a encore été effectué.


## V10.54 — Brume et profondeur atmosphérique
La brume de profondeur varie selon le biome et les crêtes lointaines reprennent les palettes régionales.

## V10.54 — Reliefs lointains
Les crêtes montagneuses latérales ajoutent de la profondeur au paysage. Six formations low-poly sont recyclées derrière le joueur, leurs matériaux changent avec le biome et elles ne projettent pas d'ombres. Le nombre de meshes reste constant.


## Diagnostic Windows
Si le jeu affiche un écran gris, extrayez entièrement l'archive puis lancez `Launch-Sisyphus-Diagnostic.bat`. Le fichier `sisyphus.log` sera généré à côté de l'exécutable et ouvert automatiquement.
\n\n## V10.65 — Pactes divins\nTrois pactes exclusifs créent des styles de jeu distincts avec des contreparties mesurables. Le pacte actif est visible dans l’arbre, conservé dans la sauvegarde et archivé à chaque prestige.\n

## V10.65 — Résonances des pactes divins
Chaque pacte peut entrer en résonance avec une spécialisation ou une doctrine correspondante : Zeus avec Champion/Traction, Athéna avec Chroniqueur/Archivistes, Héphaïstos avec Ingénieur/Coopérative. La résonance renforce le bonus et atténue une partie de la contrepartie. Les effets apparaissent dans les synergies actives.
