# V16.36 — Z tenu reste tenu, et une caméra lisible au col
- Test sur PC de mARIUS (« la caméra aux fraises, les contrôles aléatoires ») : après la fenêtre « Le serment brisé », Sisyphe cessait de pousser alors que Z restait enfoncé, et ne repartait qu'en relâchant la touche (essai bloqué à 562 m). La poussée reprend maintenant seule dès que la fenêtre, la pause ou le changement de phase est passé, tant que Z est tenu.
- Au col : la caméra se place droit derrière Sisyphe et plus haut (vue plongeante), centrée sur lui. Z monte le chemin, S le descend, Q et D vont de côté, sans dérive en diagonale ; l'angle de la montée revient ensuite. Les blocs et les rochers ne passent plus entre lui et la caméra.
- Au col, une fenêtre d'événement n'apparaît plus : elle attend la redescente (elle cachait Sisyphe et prenait les clics). L'objectif et l'état disent quoi faire au col au lieu de « Redescends chercher le rocher ».
- Nouveau `held_push_test` : Z gardé enfoncé à travers une fenêtre et une pause. Vérifié en jouant avec de vraies touches (photos du col) ; le ressenti et les FPS restent à juger sur PC.

# V16.35 — « Tout acheter » (B) : la redescente suffit pour dépenser
- Mesure du joueur simulé sur V16.33 (40 min de partie, sans fenêtre) : de 9 à 74 rangs de l'Arbre achetés par montée, et le nœud le moins cher vaut de 0,1 à 1,7 min de revenu. Les achats sont nombreux, comme dans le genre. En revanche, la redescente dure environ 14 s : impossible d'y cliquer 40 rangs un par un.
- **Tout acheter** : touche B, ou bouton « TOUT ACHETER (B) » dans le bilan de la montée. Le jeu achète rang par rang le nœud de Foi le moins cher, tant qu'un achat est payable. Les éclats ne sont pas touchés (ils restent pour la Forge et le chantier), et le mode d'achat ×1/×10/×100/Max de la tablette n'est pas modifié.
- B marche pendant le bilan ou quand l'Arbre est ouvert, jamais en montée tablette fermée. Un bandeau « N RANGS ACHETÉS » apparaît, et la Chronique garde une seule ligne pour la série au lieu d'une par rang.
- Tout est dans `scripts/run_summary.gd`. Aucune clé de sauvegarde, aucune règle d'économie changée.
- `tests/run_summary_test.gd` : B achète, plus rien n'est payable en Foi ensuite, les éclats restent intacts, une seule ligne de Chronique. Le joueur simulé (`tests/playtest_bot.gd`) journalise les rangs achetés par montée (ligne BUYS).

# V16.33 — Le bilan de la chute : ce que la montée a rapporté, et l'Arbre ouvert pour dépenser
- Direction donnée par mARIUS (22/12) : un incrémental PC type Steam (Quadrillion Carrots, Moon Sweeper…), où chaque montée est une « run » suivie d'un moment d'achat. Jusqu'ici, la chute enchaînait sur la redescente sans dire ce que la montée avait rapporté, et l'achat se faisait n'importe quand, sans rendez-vous.
- **Bilan de la montée** (`scripts/run_summary.gd`) : dès que la redescente commence, un cartouche au centre de l'écran donne la hauteur et le temps de la montée, la Foi gagnée et l'écart de Foi/s avec la montée précédente, la Révolte, les éclats et le record gagnés, puis le nombre d'achats de l'Arbre payables tout de suite. Les chiffres se mettent à jour pendant qu'on achète.
- S'il y a des achats prêts, **l'Arbre s'ouvre** pendant la redescente : on dépense en marchant, sans pause, puis on relance. À la reprise, le cartouche disparaît et la tablette revient comme elle était (refermée, ou sur l'onglet d'avant). Sans achat possible, la tablette ne bouge pas et le bilan le dit.
- Le bilan s'appuie sur le Registre (`stats_book.gd`, V16.14) pour le temps et la Foi de la montée. Aucune clé de sauvegarde, aucune règle de jeu changée, rien dans `main.gd`.
- `tests/run_summary_test.gd` (en CI) : le bilan apparaît à la redescente avec ses chiffres, l'Arbre s'ouvre s'il y a des achats prêts, tout se referme à la reprise, et la tablette reste fermée quand rien n'est payable.

# V16.32 — Le coup d'épaule frappé : tenir Z pousse, frapper quand le pied part pousse mieux
- Revue de partie sur le PC (21/12), validée par mARIUS : en tenant Z, 526 pas sur 555 étaient parfaits sans rien faire. L'héroïque à la demande (V15.75) donne une décision ; ce lot rend une adresse au pas lui-même, sans barre ni rythme imposé.
- **Coup d'épaule frappé** (`scripts/shoulder_strike.gd`, règles pures) : en plus de Z tenu, frapper ESPACE (ou clic) à ±0,15 s du départ du pied rend le coup 30 % plus fort, ajoute un cran de série et +2 d'élan. Facultatif : qui tient Z avance comme avant.
- Rater ne coûte rien, sauf le bonus du pas suivant ; deux frappes à moins de 0,3 s comptent comme martèlement (aucun bonus). Retour discret sous la ligne de poussée : « FRAPPÉ ×n » ou « À CONTRETEMPS ».
- Relâcher ESPACE ou le clic ne coupe plus la poussée tenue par Z (avant, elle s'arrêtait jusqu'à un nouvel appui sur Z).
- Signal pour le son : `shoulder_struck(streak)`. Tutoriel et aide des touches : « ESPACE SUR LE PAS : FRAPPER ».
- Mesuré sur le PC sur la base V15.75 (fenêtre réelle, entrées simulées, frappe à 0,02–0,22 s après le pas) : 75 coups frappés sur 131 en 4 min, aucune erreur. Ressenti humain non mesuré.
- Aucune clé de sauvegarde. Nouveau test `tests/shoulder_strike_test.gd` (fenêtre, martèlement, rythme, ESPACE relâché sous Z, série plus rapide en jeu).

# V16.31 — Un seul groupe de Fidèles
- Idée validée par mARIUS (« Ok pour les 3 », 22/12) : les Fidèles qui te suivent en montée sont ceux qui travaillent au chantier, et ce sont ceux de l'arbre.
- Nombre : un Fidèle au 1er rang de Témoins, un de plus tous les 5 rangs, plus un par rang de Procession (10 au plus en montée, 6 au chantier). Dès le col 3, Corinthe en envoie au moins un.
- Cadence : l'Atelier des Fidèles les fait frapper et porter 2 % plus vite par rang, jusqu'à deux fois plus vite.
- Les descriptions des Témoins, de la Procession et de l'Atelier le disent. Aucune clé de sauvegarde nouvelle : une ancienne partie voit simplement ses Fidèles suivre selon ses rangs.
- `fideles_unified_test` vérifie le nombre et la cadence ; `chantier_cols_test` garde ses temps (49 / 71 / 65 / 156 / 265 / 345 s). Rien n'a été regardé à l'écran ici.

# V16.30 — Le muret devient la route
- Idée validée par mARIUS (« Ok pour les 3 », 22/12) : les pierres posées au chantier d'un col pavent la route qui part de ce col vers le suivant, 20 m par pierre.
- Sur le pavé, le raidillon ne garde que 40 % de sa résistance et le rocher roule 1,6 fois plus vite au-delà du record. Mesure headless : les 200 premiers mètres après le col 1 en 29,8 s au lieu de 35,2 s.
- Les dalles se voient au sol autour du rocher (roche scannée du biome) ; un bandeau annonce les mètres pavés au début de la montée.
- Sauvegarde : liste « paved » dans la clé optionnelle « chantier ». Une ancienne partie n'a pas de route et garde tout le reste (cales et marches comprises).
- `pass_site_test` vérifie la route, sa sauvegarde et la relecture d'entrées abîmées. Rien n'a été regardé à l'écran ici.

# V16.29 — Un vrai col éboulé autour du chantier
- Le col n'est plus fait de boîtes : les blocs à casser sont des rochers scannés, serrés en barrière sur le chemin, en rangées de cinq qui s'approfondissent avec les cols. Une coulée de rochers descend du talus côté montagne, l'éboulis et le gravier couvrent le col (en instances).
- Sisyphe marche aussi hors du chemin, sur les talus du col : il contourne les blocs encore debout et les gros éboulis. Les pierres tombent toujours là où l'on peut marcher.
- Les pierres livrées montent en muret de soutènement au bord du chemin, par assises décalées, le long d'un cordeau tendu entre deux piquets, juste avant le dépôt. Le dépôt du chantier (poutres, panier, pierres triées) garde ses deux poteaux pour les torches de nuit et recule avec les cols.
- Pierres à porter et à bâtir en moellons taillés, gros rochers du levier en roche scannée d'un seul bloc.
- Sauvegarde inchangée. Tests : `pass_scenery_test` (cols 1 et 6) ; `pass_site_test`, `chantier_cols_test` et `legacy_saves_test` restent verts, durées des cols inchangées. Captures logicielles seulement : à juger sur PC.

# V16.28 — Le chantier libre : Sisyphe ouvre lui-même les cols
- Demande de mARIUS (« Pousse la modif », 22/12) : la direction « incrémental PC à la Steam » arrive dans le jeu. Chaque sommet est un col éboulé : le rocher y bute, les dieux le font choir, puis Sisyphe reste au col.
- Au col : marche libre (ZQSD, Maj pour courir, caméra au clic droit), coups au clic ou à E (gardés enfoncés, ils s'enchaînent), pierres ramassées en passant et portées au chantier des Fidèles. Mains nues d'abord, la pioche à la 3e pierre posée. Col ouvert : Sisyphe redescend, la montée suivante mène au col d'après.
- Cols 1 à 6 jouables : rangées de blocs plus profondes, gros rochers à basculer au levier, Fidèles casseurs et porteurs à partir du col 3, chaque pierre livrée rapporte un éclat, R forge sur place le prochain outil. Les paliers des outils sont liés aux cols (pioche au col 2, panier au 4, charrette au 6, grue au 9, palier 4 au 15) ; au chantier, seul le col ouvre un outil.
- Gestes de Sisyphe animés (marche, poings, pioche, pierre soulevée et posée), éclats, poussière, fissures et sons des coups, nuit au col (lune, torches du chantier).
- Les gestes 1 à 4 de la V16.12 sont remplacés par ces outils en main (choix de mARIUS) : touches et cases retirées, la poussée héroïque (E) reste.
- Sauvegarde : clé optionnelle « chantier ». Une ancienne partie garde tout : ses cols sont dégagés jusqu'à son record, ses outils restent forgés, les clés tool_cooldowns/tool_auto sont lues puis ignorées. `legacy_saves_test` ajoute une partie à 30 km.
- Tests : `pass_site_test`, `chantier_cols_test`, `sisyphus_worker_test`, `strike_effects_test` ; `tool_gestures_test` vérifie le retrait des gestes. Rien n'a été regardé à l'écran ici : à juger sur PC.

# V16.27 — Plus de disque noir en l'air ni sous le rocher
- Corrigé pour de bon : un disque noir pouvait flotter au-dessus du chemin pendant les premières secondes, et un ovale noir apparaître sous le rocher en poussant. La V16.09 l'attribuait à l'ancien nuage de poussières ; la vraie cause est que Godot dessine en noir, à l'origine de l'émetteur, les particules qui ne sont pas encore nées.
- Les nuages continus démarrent avec une vie d'avance ; les bouffées lâchent tout à la même image.
- La poussière du rocher ne repart plus de zéro à chaque changement d'élan : l'élan joue sur son opacité, et la qualité graphique règle enfin son nombre de volutes.
- `world_effects_test` vérifie chaque émetteur. Aucun effet sur le jeu ni sur la sauvegarde.
- CI : quand le test du coût par image échoue, son relevé s'affiche dans le journal (il restait caché).

# V16.26 — Quatre vraies statues pour les gardiens (DA)
- Demande de mARIUS (« ils sont moches ») : les mannequins posés de la V15.96 laissent la place à de vraies sculptures.
- Atlas : bronze patiné, un genou sur la roche, tête d'un philosophe barbu antique, pagne aux plis simulés. Il porte la sphère céleste aux constellations d'or (Orion, la Grande Ourse, le Scorpion… à peu près à leur place dans le ciel).
- Cerbère : molosse assis en basalte, sculpté pour le jeu. Trois gueules ouvertes, crocs, crinière en mèches, queue de serpent, yeux de braise.
- Sentinelle d'Athéna : une Minerve antique scannée, en marbre, avec une lance et un bouclier de bronze au soleil à seize rais.
- Gardien du Tartare : une reine voilée et enchaînée, en pierre noire, entre deux lampes à flamme bleue.
- Socles de calcaire à degrés, frise de méandres et noms grecs dorés, à la place des tambours gris et des anneaux lumineux.
- Cerbère et le Gardien du Tartare étaient à moitié enfoncés dans les rochers : une clairière est dégagée autour de chaque statue. Les autres rochers ne bougent pas.
- Modèles façonnés hors ligne (`tools/gardiens`), sources et droits dans `assets/CREDITS.md`. Aucun effet sur les épreuves, la progression ni la sauvegarde.
- `tests/guardian_statues_test.gd` vérifie les textures, les socles gravés, les parties animées, la défaite, la reconstruction en moins de 30 ms et la clairière.

# V16.25 — La cinématique de fin : « Le rocher est à lui »
- Demande de mARIUS (« faudra prévoir une cinématique de fin »), scénario validé par lui le 22/12. Au premier sommet sans les dieux, la fin se joue en dix plans, dans le moteur du jeu : Sisyphe se protège du coup des dieux, rien ne vient, et c'est le joueur qui pousse le rocher (Espace, Z ou clic, sans limite de temps). Le rocher dévale devant les Fidèles, Sisyphe redescend au crépuscule entre leurs torches, puis l'aube se lève sur le Chant XVII et le bilan de la partie.
- `scripts/ending_scene.gd` tient la caméra, l'heure, le rocher, les Fidèles, les textes et les bandes noires. main.gd, divine_light.gd, sisyphus_rig.gd et sound_design.gd lui laissent la main par des appels courts. Les plans larges filment le vrai chemin de la partie.
- Musique de fin composée et synthétisée pour la scène (`ending_theme.ogg`, calée sur les rebonds du rocher) et souffle de Sisyphe (`breath.ogg`), par `tools/generate_sound_design.py`.
- Maintenir Échap passe la scène ; le coup du joueur lui reste toujours. Bouton « Revoir la fin » dans le Registre une fois la fin vue : la revoir ne rapporte rien et n'écrit rien dans la sauvegarde.
- Aucun gain ni coût ne change : un seul sommet compté, les éclats de cette redescente sont acquis. Quitter au sommet où le rocher attend fait maintenant revenir au sommet (avant : au pied). Aucune clé de sauvegarde ajoutée ; une partie qui a déjà vu la fin ne la rejoue pas seule.
- `tests/ending_scene_test.gd` (en CI) joue la scène en entier, la quitte et la recharge, la revoit et la passe.

# V16.24 — De grands rochers au premier plan (DA)
- Sur l'image de référence, de grosses masses de calcaire encadrent le bas de l'image, à droite comme à gauche. En jeu, le bas de l'image était souvent un talus nu.
- De nouveaux groupes de rochers scannés (trois blocs serrés, jusqu'à 3,9 fois la taille d'un éboulis, avec buissons et parfois un olivier) sont posés sur le talus côté montagne, à 7-9 m du milieu du chemin, tous les 17 m environ : un groupe se trouve dans le coin bas-droit de l'image environ deux tiers du temps. Côté vallée, des rochers plus bas et une colonne couchée bordent la lèvre du talus, tous les 29 m, sans cacher la vallée.
- Comme les autres ruines mises en scène (`scripts/stage_set.gd`), ces groupes sont recyclés autour du rocher ; ils ne sont posés que jusqu'à 90 m devant lui (réglage « ahead » par emplacement), la brume noie le reste.
- Aucun effet sur le jeu ni sur la sauvegarde : ces rochers sont hors du chemin.
- `tests/foreground_frame_test.gd` (en CI) fait avancer le rocher sur 300 m et vérifie que des grands rochers occupent le coin bas-droit souvent mais pas toujours (66 % mesuré), et qu'aucun groupe n'est posé trop loin devant.
# V16.23 — Test de charge de l'interface PC (stabilisation, réflexion n°3)

- Nouveau test `tests/ui_stress_test.gd`, en CI : partie neuve puis les quatre anciennes sauvegardes (V15.25, V15.32, V15.42, V15.75) ; à chaque fois, touches K F C T I, Tab et outils 1-4 + E enchaînés, achats ×100, ×10, Max et ×1 sur tout l'arbre, clic sur chaque bouton d'achat (arbre, Forge, Fidèles, constructions), fenêtre 1600×900, 3440×1440 et 2560×1080 (21:9) et 1280×720.
- Vérifie que la tablette reste collée au bord droit, que le bandeau couvre toute la largeur, que la barre d'outils reste dans le cadre sans passer sous la tablette, que C ne cale plus le rocher, que le Registre affiche ses statistiques dans les deux formats de nombres et que la clé `stats_book` est écrite puis relue.
- Aucun défaut trouvé ; joueur simulé « humain » avec les outils actifs (`-- 9000 0.5 1 human gestes`) jusqu'à l'Ennui des dieux (7 499 s, 33 sommets) sans aucune erreur de script.

# V16.22 — Le rocher s'écrase, on voit Sisyphe (DA)
- À chaque chute, la caméra suivait le rocher jusqu'en bas et on ne voyait jamais la réaction de Sisyphe. Une fois le rocher écrasé, elle coupe maintenant sur lui, resté au sommet, pour 1,2 seconde.
- Il suit le rocher des yeux, puis se prend la tête quand le bruit du choc lui parvient, et ploie. Si c'est lui qui a poussé le rocher (après l'Ennui des dieux), il le regarde partir, mains sur les hanches.
- La chute ne dure pas plus longtemps : le plan prend la fin du temps d'arrêt qui existait déjà. Le Cri de Révolte est terminé avant la coupe.
- Une lampe sans ombre, allumée pendant ce seul plan, évite l'ombre chinoise sous la lune.
- Aucun effet sur la progression ni sur la sauvegarde. Cadrage dans `scripts/fall_shot.gd` ; `tests/camera_frame_test.gd` vérifie la durée de la chute, le cadre, le geste et la lampe.

# V16.21 — Un cycle jour-nuit complet : on pousse aussi la nuit
- Demande de mARIUS : jours et nuits s'enchaînent maintenant aussi pendant la montée, et même à l'arrêt. Un jour complet dure 5 minutes à l'allure normale : 3 min 20 s de jour, 1 min 40 s de nuit. Avant, le soleil s'arrêtait avant la nuit tant que le sommet n'était pas atteint.
- L'allure du temps s'ajuste à la vitesse de Sisyphe (entre 0,5 et 2,6 fois l'allure normale) : une montée régulière d'au moins trois minutes environ traverse une nuit et arrive au sommet dans l'or du soir. Si Sisyphe change de rythme, il peut arriver de nuit : la lumière d'or du sommet se lève alors quand même.
- La nuit en montée reste lisible : un large rai de lune éclaire le chemin devant le rocher, pour voir à temps les éboulis, les offrandes et les rigoles du Dévers.
- La chute mène toujours à minuit et la redescente à l'aube. Un sommet atteint en pleine nuit ne fait pas défiler une journée entière pendant la chute.
- Budget GPU par qualité : 2, 3 ou 4 lumières de flammes au plus (Faible, Équilibrée, Élevée), jamais d'ombre ; nuages calculés plus simplement en Faible et Équilibrée ; ciel et lumière recalculés moins souvent en Faible.
- Aucun effet sur la progression ni sur la sauvegarde.
- `tests/day_cycle_test.gd` vérifie des montées de 200 s à 30 min (au moins une nuit, arrivée le soir), dix minutes à l'arrêt (deux nuits), et l'absence de bond du temps.

# V16.20 — Budget graphique de la végétation et des effets par qualité
- Qualité Équilibrée : trois touffes d'herbe sur dix en moins, herbe rase éclaircie, herbes visibles jusqu'à 62 m au lieu d'environ 110. Un rayon de soleil sur deux, une seule nappe de brume dans la vallée, impacts moins chargés en poussière. Faible descend encore ; Élevée garde toute l'herbe et tous les effets.
- En Faible et en Équilibrée, les herbes rapetissent en arrivant à leur portée au lieu de disparaître par blocs. Les buissons font de même dans les trois qualités.
- Corrigé : les buissons proches pouvaient s'éteindre tous ensemble en passant d'un tronçon de 400 m au suivant. Les arbres apparaissent aussi d'un peu plus loin en Élevée.
- Réglages dans `scripts/plant_budget.gd` (plantes) et `LEVELS` de `scripts/world_effects.gd` (effets). Aucun effet sur le jeu ni sur la sauvegarde.
- `tests/gpu_budget_probe.gd` : sonde à lancer dans une fenêtre sur un vrai PC (temps GPU par zone, de jour et de nuit, dans les trois qualités). Hors CI ; aucun temps GPU réel n'est encore mesuré. `vegetation_test` et `world_effects_test` vérifient que chaque qualité dessine moins que la suivante.
- L'ancien nuage de grains de `main.gd`, masqué depuis la V16.09, est supprimé : une seule source de grains dans l'air (`world_effects.gd`).

# V16.19 — L'interface apparaît quand elle sert
- Audit des 30 premières minutes (réflexion n°3 du superviseur, mode « soustraire ») : à 10 de Foi, le débutant voyait déjà toute la tablette avec ses onglets Forge, Fidèles et Fatalités, qui ne servent qu'entre 4 et 17 minutes plus tard. Le bandeau montrait la Révolte dès 100 m (elle se gagne au sommet) et le prochain gardien dès 15 m (Atlas est au 6e sommet). La barre d'outils montrait 4 cases grisées.
- Bandeau : la Foi seule pendant la première montée. Record, sommet, éclats et Révolte apparaissent au 1er sommet. Le prochain gardien apparaît deux sommets avant sa porte.
- Tablette : un onglet n'apparaît que lorsqu'il a quelque chose à faire. Arbre dès la tablette ; Forge au 1er sommet ; Fatalités à la première Révolte ; Fidèles au premier rang de Témoins ou à la première construction possible ; Registre au 2e sommet. Un onglet apparu en jouant est doré jusqu'à sa première ouverture. La touche d'un onglet caché ne fait rien.
- Achats ×10 / ×100 / Max : cachés avant le 3e sommet.
- Barre d'outils : seulement les cases utilisables (outils forgés, E dès la première charge héroïque), centrées ; plus de case vide ni grisée.
- Une partie avancée voit tout, comme avant. Règles d'affichage seulement : aucune clé de sauvegarde, rien dans main.gd.
- Tests : `tests/ui_reveal_test.gd` (en CI : partie neuve à 10 de Foi = un onglet, la Foi seule, aucune case ; puis chaque apparition), cas « vétéran : tout visible » dans `legacy_saves_test`. `hud_presence_test` et `hud_reveal_test` adaptés.

# V16.16 — Le bord du chemin ne trace plus une ligne droite (DA)
- Côté montagne, le bord du terrain dessinait une ligne droite franche tout le long du sentier : terre sombre et gravier d'un côté, talus clair et lisse de l'autre, avec une coupure nette (signalé par le fil végétation et effets).
- La terre du chemin déborde maintenant sur le talus en langues irrégulières, de 0,2 à 2,6 m, à deux échelles le long du chemin et effrangées par le grain du sol (`shaders/mountain_terrain.gdshader`, réglages `path_spill` et `path_spill_color`).
- Le bord du sentier prend la même teinte que ces langues de terre au lieu d'un liseré clair, et le relief du gravier s'efface avec lui (`shaders/path_ground.gdshader`, `spill_color`, `NORMAL_MAP_DEPTH`). Les deux shaders calculent la même portée, pour que les bords se raccordent. La teinte est partagée par `MountainZone.path_spill_color()`.
- Les étincelles des braseros n'avaient pas de matériau et sortaient en points noirs dans la flamme : elles sont maintenant non éclairées, à la couleur des particules.
- Aucun effet sur le jeu ni sur la sauvegarde.
- `tests/path_edge_test.gd` (en CI) vérifie les réglages du terrain et du sentier, la même teinte et la même portée dans les deux shaders, et le matériau des étincelles.

# V16.15 — Dix Fidèles, dix visages (DA)
- La procession n'avait que deux visages, répétés dix fois. Chaque Fidèle est maintenant une personne : traits (nez, mâchoire, joues, menton, arcade), âge, teint, cheveux et barbe. On y croise un vieux sage chauve à barbe blanche, un berger sous son chapeau de paille, une femme âgée sous son voile, un jeune homme sans barbe, des femmes au bandeau de laine.
- Les macarons et les mèches de dessin animé disparaissent au profit d'un chignon sur la nuque.
- Les jambes et les épaules ne percent plus les robes : la peau toujours cachée par le chiton est retirée du corps.
- Têtes modelées hors ligne à partir des corps CC0 (`tools/couture/visages.gd`, table dans `scripts/follower_looks.gd`) : aucun calcul de plus en jeu. Les statues des gardiens en profitent aussi.
- Aucun effet sur la progression ni sur la sauvegarde. `tests/follower_figure_test.gd` vérifie que les dix visages sont différents, qu'ils vont avec leur corps et qu'aucune cuisse ne reste sous la robe.

# V16.12 — Les outils actifs : un geste par outil, sur les touches 1 à 4
- Demande de mARIUS (« ça fait plus jeu mobile que vrai incrémental PC, on n'utilise pas différents outils ») : chaque outil de la Forge gagne un geste à lancer quand on veut, avec une longue recharge. Pas de fenêtre de timing ni de pénalité : un geste prêt attend. Les passifs et variantes de la Forge ne changent pas, et un outil au palier 0 n'a pas de geste.
- 1 MAINS « Briser » : les éboulis des 50 à 80 m devant volent en éclats et rapportent des éclats de pierre (recharge 90 s).
- 2 PIEDS « Prendre appui » : de 8 à 14 s sans recul du rocher ni prise du Dévers (recharge 2 min).
- 3 LEVIER « Pesée » : le rocher bondit, l'élan est au maximum, et face à un gardien son épreuve avance d'un coup, sans victoire offerte (recharge 3 min).
- 4 HARNAIS « Atteler les Fidèles » : de 20 à 35 s de force automatique ×1,5 à ×3, et Sisyphe reprend son souffle en poussant (recharge 4 min).
- Au palier 4, une case « Confier aux Fidèles » apparaît sous l'outil, dans l'onglet Forge : le geste part alors seul dès qu'il est prêt, sur son terrain (éboulis devant, raidillon ou Athéna, gardien, pente).
- Barre d'outils en bas, au centre : cinq cases (1 à 4 et E pour la poussée héroïque). Le voile de recharge descend et la case s'éclaire quand le geste est prêt ; un clic vaut la touche. Elle n'apparaît qu'en montée, une fois un outil forgé ou une charge héroïque gagnée.
- Logique dans `scripts/tool_gestures.gd`, barre dans `scripts/tool_bar.gd`. Sauvegarde : clés optionnelles `tool_cooldowns` et `tool_auto` ; une ancienne partie a ses gestes prêts et manuels.
- Joueur simulé « humain » qui se sert des gestes (5e argument `gestes`) : Ennui des dieux à 7 499 s contre 7 819 s sans gestes (−4 %).
- Tests : `tests/tool_gestures_test.gd` (en CI : effets, recharge, automate au palier 4, barre, cases, rechargement), cas ajouté à `legacy_saves_test`.

# V16.14 — Le Registre (I) devient une vraie page de statistiques
- Nouveau `scripts/stats_book.gd`, porté par la tablette. En tête du Registre :
  - la Foi par seconde détaillée par source, sur les 10 dernières secondes (estimation) : poussée et ascension, reprise du chemin sous le record (sillon), bonus du bord du ravin, Fidèles, Prière muette, autres revenus passifs, et sommets, chutes et dons ; puis les multiplicateurs (Obstination, paliers de rang, Forge, Ferveur) ;
  - le dernier sommet (temps, Foi gagnée, Foi/s), le sommet en cours, et les 10 derniers ;
  - les totaux de la partie : Foi gagnée, sommets, chutes, temps joué ;
  - un bouton d'affichage des nombres, 1.17 M ou 1.17e6 (`Progression.scientific_numbers`, utilisé par `format_amount`).
- L'ancien détail (Foi par mètre, force, endurance, Révolte, ascension) suit, et la Chronique reste en bas.
- Sauvegarde : nouvelle clé OPTIONNELLE `stats_book`. Absente sur une ancienne partie, les compteurs partent de zéro. Aucune conversion.
- Correctif (stèles des vœux, V15.93) : si la redescente commençait sans que les stèles aient été taillées pendant la chute (chute et redescente dans la même image), un tableau non typé levait une erreur de script. vow_steles_test couvre maintenant ce cas.
- Nouveau test `tests/stats_book_test.gd`, en CI : sources, historique plafonné à 10, aller-retour de la clé, format des nombres, Chronique en bas.

# V16.11 — La nuit, les flammes éclairent vraiment
- Pendant la chute et la redescente, les braseros, l'autel et les torches des Fidèles jettent une vraie lumière chaude et vacillante sur le chemin, les rochers et les marcheurs. Avant, les flammes brillaient presque sans rien éclairer.
- Quatre lumières au plus (deux en qualité faible) se posent sur les flammes les plus proches (`scripts/night_lamps.gd`). Le coût ne dépend donc pas du nombre de flammes. Une lumière s'éteint avant de changer de flamme : rien ne saute à l'écran. De jour, elles sont toutes éteintes.
- Les rayons de soleil s'éteignent la nuit et la brume de vallée suit l'heure.
- Les lampes votives des stèles des vœux portent un peu plus loin.
- L'aube de la reprise dure plus longtemps ; le sommet arrive toujours dans l'or du soir.
- Aucun effet sur la progression ni sur la sauvegarde.
- `tests/night_lamps_test.gd` (en CI) vérifie le nombre de lumières, le jour sans lumière, l'absence de saut, et les flammes retirées de la scène.

# V16.10 — Les gestes de Sisyphe au sommet et pendant la chute (DA)
- **Le rocher ne lui roule plus au travers.** Au sommet, Sisyphe restait planté, bras ballants, pendant que le rocher traversait son corps. Il le retient maintenant des deux mains, cède, s'écarte d'un pas, bras en garde, se tourne quand la pierre passe, tend le bras derrière elle, puis se prend la tête et reste là, les épaules basses.
- **L'attente au sommet.** Une fois les dieux partis, il disparaissait à l'intérieur du rocher. Il marche désormais jusqu'à son flanc, souffle, mains sur les genoux, se redresse, pose une main sur la pierre et regarde la vallée ; de temps en temps il s'essuie le front.
- **Le coup qui reste.** Il s'arc-boute contre le rocher, le lance dans la pente et le regarde partir, mains sur les hanches. Poussé avant d'avoir fait le tour, il s'écarte seulement.
- **Redescente.** Le corps se tourne et se penche dans les écarts, bras ouverts, et se rejette en arrière pour s'arrêter devant le rocher.
- **Fidèles.** Le rocher leur roulait dessus : ils s'écartent des deux côtés du chemin et le suivent des yeux.
- **Jupe.** Vue de face, la cuisse levée passait à travers l'étoffe à chaque foulée. L'étoffe repose maintenant sur les cuisses et reste tendue de l'une à l'autre.
- Partitions dans `scripts/sisyphus_gestures.gd`, jouées par `sisyphus_rig.gd` : pieds posés pas à pas, aucun changement dans `main.gd`, ni dans la progression ou la sauvegarde.
- `tests/sisyphus_gestures_test.gd` (en CI) vérifie que le rocher ne traverse jamais Sisyphe, qu'il ne saute pas d'un endroit à l'autre, et que mains et pieds sont où il faut ; `follower_figure_test` vérifie que les Fidèles laissent le passage.

# V16.09 — Poussière, golfe de Corinthe, brume et rayons de soleil (DA)
- La poussière du rocher et des pas était faite de disques pâles coupés net par le sol. Ce sont maintenant des volutes éclairées par le soleil, qui gonflent, tournent et se fondent au contact du chemin. De petits éclats de pierre sautent sous le rocher.
- Chaque rebond de la chute, et l'écrasement au pied de la montagne, lève une couronne de poussière et des éclats.
- Derrière la vallée, l'aplat brun sous l'horizon devient le golfe de Corinthe : mer voilée au loin, reflets du soleil, côte découpée (`shaders/hellade_sky.gdshader`, avec les couleurs de l'heure).
- Des nappes de brume dérivent au fond de la vallée. Elles restent toujours au moins 24 m sous le chemin : rien ne voile la montée.
- Des rayons de soleil rasants traversent le chemin, dans l'axe et la couleur du soleil ; ils s'éteignent avec lui.
- Feuilles d'olivier au vent, cendres dans la zone brûlée, pétales au Seuil des Dieux. Flammes redessinées, en langues qui se détachent.
- Corrigé : un disque noir pouvait flotter en l'air au-dessus du chemin (grain figé de l'ancien nuage de poussières).
- Qualité Faible : pas de rayons, de feuilles ni de grains, une seule nappe de brume. Aucun effet sur le jeu ni sur la sauvegarde.
- Vérifié sur captures logicielles (Forward+ et repli Compatibility) ; les FPS ne sont pas mesurés. `tests/world_effects_test.gd` (en CI) : poussière, impacts, brume sous le chemin, rayons éteints sans soleil, qualité Faible.

# V16.08 — Interface PC : un seul cartouche à la fois, tablette plus lisible, achats ×10 et ×100
- Bandeaux : un seul cartouche à la fois, centré sous le bandeau des ressources (police 21, une ou deux lignes, 720 px). Le bandeau des dieux a la priorité ; les bandeaux du HUD (paliers, records…) attendent dans une file (hud_reveal). Les Chants passent sous le cartouche.
- Tablette : « Tab : replier la tablette » a sa propre ligne sous le titre, qui peut passer à la ligne. Les onglets passent en police 13 (78 px de large), avec la touche entre crochets.
- Bloc du bas : la jauge d'éclats tient sur une ligne avec sa légende, et le biome comme son effet passent en police 11.
- Bandeau des ressources : « SISYPHUS » sans frise, pour que le bandeau garde ses 44 px.
- Achats ×1, ×10, ×100 et Max dans la tablette (main._buy_upgrade). ×5 reste reconnu pour les anciennes sauvegardes, et save_io accepte les nouveaux modes. progression_test vérifie l'achat ×10.
- Point d'accroche pour les outils actifs (fil idées) : `hud_reveal.tablet.pages["forge"]`, un VBoxContainer qui accueille la case « confier aux Fidèles ». Le bas de l'écran, au centre, reste libre.

# V16.07 — Le cycle jour-nuit : le temps coule en continu
- Le monde a maintenant une horloge (`scripts/day_cycle.gd`). Le soleil, la lune, les ombres, les nuages et les étoiles avancent sans arrêt, même quand Sisyphe ne pousse pas. Avant, l'heure ne changeait qu'avec l'altitude.
- Une montée est une journée : lever du soleil au départ, matin, midi, après-midi, or du soir au sommet. L'allure du temps se règle sur la vitesse de Sisyphe pour arriver au sommet vers 18 h 20. Tant que le sommet n'est pas atteint, le soleil ralentit sans dépasser 18 h 30.
- À la chute, le soleil se couche et la lune se lève pendant que le rocher roule, jusqu'à minuit. La redescente mène à l'aube. La chute poussée par Sisyphe reste dans l'or de 18 h, et sa reprise se fait au matin.
- Deux nouvelles lumières : le matin et midi. 16 h ne change pas : une partie s'ouvre toujours dans la lumière de l'image de référence.
- La lune a un disque et une course dans le ciel ; les étoiles tournent autour du pôle ; le soleil passe derrière les montagnes en se couchant. La nuit est plus claire, pour que le chemin reste lisible.
- L'heure bleue ne se voit plus en fin de montée : elle passe pendant la chute.
- Les cigales, les grillons, la chouette et la musique suivent la même horloge.
- Aucun effet sur la progression ni sur la sauvegarde.
- `tests/day_cycle_test.gd` (en CI) vérifie que des montées de 90 s à 30 min finissent dans l'or, que le temps coule à l'arrêt sans tomber dans la nuit, que la chute et la redescente mènent à minuit puis à l'aube, et que la lumière n'a aucun saut sur 24 h.

# V16.06 — Interface PC, étape 1 : bandeau des ressources et tablette à droite
- Maquette validée par mARIUS (« c'est déjà mieux »). Nouveau `scripts/tablet.gd`, construit par ui_builder.gd.
- En haut, un bandeau fin : Foi et Foi/s, éclats, Révolte, record, sommet, prochain gardien, PAUSE. Chaque chiffre apparaît quand le HUD le dévoile. Le panneau des gardiens en haut à droite et le bouton REGISTRE disparaissent.
- À droite, une tablette fixe (26 % de la largeur, au bon ratio en 21:9) remplace la colonne PROGRESSION et la fenêtre plein écran de l'arbre. Onglets : Arbre (K), Forge (F), Fidèles et constructions (C), Fatalités (T), Registre (I). Tab la replie ; une touche d'onglet la rouvre ; la même touche, sur l'onglet ouvert, la replie. Elle est ouverte par défaut. Les boutons existants y sont déplacés tels quels, avec leurs infobulles ; les rangées trop larges passent en grilles.
- Le HUD de montée passe en bas à gauche, avec le but en dernière ligne. Les bandeaux centrés se placent au centre de la scène visible.
- C ne cale plus le rocher (S le fait depuis la V15.63) : C ouvre l'onglet Fidèles. Achats ×1, ×5 et Max pour l'instant ; ×10 et ×100 viendront avec la version suivante. Aucun texte de jeu ni aucune sauvegarde ne change.
- hud_presence_test réécrit pour la tablette (ouverte au départ, touches, Tab, contenus déplacés, bandeau).

# V16.05 — Un sentier antique : trace de pas, gravier, restes de dallage (DA)
- Le chemin était une bande de terre uniforme. Sur l'image de référence, c'est un vieux sentier : une trace claire tassée par les pas, du gravier sur les côtés, et par endroits des dalles antiques à moitié enterrées.
- Le shader du chemin (`shaders/path_ground.gdshader`) dessine maintenant une trace de pas plus claire qui serpente doucement au milieu, du gravier plus grossier vers les bords, de grandes taches de terre plus ou moins sombres, et des plaques de dallage en opus incertum (dalles irrégulières, joints sombres, terre tassée sur leurs bords), qui couvrent environ un quart du sentier et apparaissent dès le pied de la montagne.
- Trois réglages ajoutés au shader : `worn_strength`, `paving_strength`, `paving_color`.
- Aucun effet sur le jeu ni sur la sauvegarde : c'est du dessin sur le sol, le rocher roule comme avant.
- `tests/path_paving_test.gd` (en CI) vérifie que le chemin en jeu utilise ce shader avec ses réglages, et recalcule la part du sentier couverte de dalles (entre 8 et 40 %).

# V16.04 — Sisyphe habillé pour de vrai, les pieds sur le chemin et les mains sur le rocher (DA)
- **Il flottait.** Pendant la poussée, tout le corps était à environ 40 cm au-dessus du chemin (10 cm à la redescente), et les mains s'arrêtaient devant la pierre. Les pieds se posent maintenant sur la pente et en prennent l'inclinaison ; les paumes touchent la roche visible, bosses comprises, et glissent un peu à chaque foulée ; le corps se rapproche ou recule selon la longueur des bras, sans que la tête entre dans la pierre. Fatigué, il plie les coudes et s'écrase contre le rocher.
- **Vêtements.** L'ancienne tunique était une copie du corps gonflée d'un centimètre : on voyait les abdominaux au travers. L'exomis est maintenant une étoffe simulée hors ligne sur son corps (`tools/couture`), avec de vrais plis, un galon tissé et la trame visible de près. La ceinture nouée dans le dos remplace le cerceau, la boule et la boîte rouges ; les sandales lacées et les brassards de cuir remplacent des taches peintes sur la peau.
- **La jupe vit** (`scripts/drape_skirt.gd`) : elle tombe sous son poids, suit les cuisses, traîne derrière la course.
- **Peau et cheveux** : hâle, grain, mains poudrées de calcaire, barbe grisonnante. La sueur monte avec la fatigue : la peau luit, l'étoffe fonce, puis tout sèche.
- **Redescente** : en courant dans la pente, le buste se retient en arrière.
- **Forge** : gantelets et cnémides à bords roulés, harnais en deux sangles croisées par-dessus l'étoffe (avant : des morceaux de coque crénelés). Levier plus fin.
- **Fidèles et gardiens** : chitons longs simulés sur le corps de chacun, cordelière, sandales, galon assorti. Les statues des gardiens portent les mêmes drapés.
- Coût mesuré sans rendu, sur la machine de test : 0,5 ms par image pour Sisyphe, 0,4 ms pour dix Fidèles. Images par seconde réelles non mesurées.
- Aucun effet sur le jeu ni sur la sauvegarde ; main.gd n'est pas modifié.
- `tests/sisyphus_rig_test.gd` vérifie le pied d'appui sur le chemin visible, les paumes sur la roche, la tête hors de la pierre et la jupe autour du bassin.

# V16.03 — Les Jalons : du neuf jusqu'à la fin de la partie
- Constat au joueur simulé « humain » : les quatre gardiens tombaient entre 10 et 19 % de la partie, les derniers nœuds scellés au 18e sommet (58 %). Les 13 sommets suivants (42 % de la partie) n'apportaient plus rien de neuf.
- Les gardiens sont étalés sur toute la montagne : Atlas à 6 km (vers le 6e sommet), Cerbère à 25 km (10e), la Sentinelle d'Athéna à 56 km (14e), le Gardien du Tartare à 104 km (20e). Chacun rapporte la même Révolte qu'avant (celle de son ancienne porte, `revolt_height`) : aucune récompense nouvelle. Les statues suivent les portes.
- Les nœuds scellés s'ouvrent plus tard : Foulée de titan au 12e sommet, la Procession au 15e, Colère de Prométhée au 18e, Hymne de défi au 21e. Défi éternel (+10 % de Révolte) s'ouvre au 18e sommet au lieu du 15e : plus tard, il repoussait la fin de partie de 14 %. Un nœud déjà acheté reste acheté.
- Une porte non prise n'est jamais perdue : la fenêtre de 50 m au-delà de la porte est retirée. Une montée reprise au-dessus d'une porte non prise déclenche la rencontre une seule fois, sur place.
- La victoire est enregistrée par gardien : une ancienne partie qui a battu Atlas, Cerbère et Athéna ne refait aucun combat ; seul le Gardien du Tartare reste à prendre.
- Joueur simulé « humain » (8 000 s, V16.00 → Jalons) : Ennui des dieux à 7 819 s avant comme après. Gardiens vaincus à 984 / 1 719 / 2 967 / 4 646 s (avant : 765 à 1 400 s), dernier nœud scellé à 5 020 s (avant : 4 180 s).
- Sauvegarde inchangée (aucune clé). Tests : `guardians_test` (portes, reprise à 30 km au-dessus de Cerbère, rencontre unique), `legacy_saves_test` (partie à 10 km avec trois gardiens vaincus).

# V16.02 — Oliviers, cyprès, fleurs et herbe rase (DA)
- Les buissons étaient des galettes vertes (cartes à plat), l'herbe un semis de pixels orangés, les cyprès des silhouettes ajourées. Toute la végétation est refaite, sans image tierce :
  - des planches de rameaux dessinées feuille à feuille (`tools/generate_foliage_textures.py`) : olivier au revers argenté, cyprès, lentisque, herbes sèches, folle avoine ;
  - des feuillages en volume : les rameaux enveloppent la couronne, les normales suivent sa forme (ombrage rond, plus de facettes) et le cœur est plus sombre que les pointes ; troncs d'olivier vrillés et évasés au pied, moignons calcinés dans la zone brûlée ;
  - des fleurs sauvages en nappes d'une seule espèce : coquelicots, thym, asphodèles, camomille (aucune dans la zone brûlée) ;
  - un tapis d'herbe rase autour de la caméra (`scripts/meadow.gd`) qui habille la terre nue des talus : neuf bandes de 12 m recyclées, semées par tranches de 0,7 ms, identiques à l'aller et au retour ; 35 % des touffes en qualité Faible, 75 % en Équilibrée.
- Le vent passe en rafales sur tout le versant. Les planches ont des mipmaps qui gardent leur densité : l'herbe ne grésille plus au loin.
- Aucun effet sur le jeu ni sur la sauvegarde.
- Vérifié sur captures logicielles (Forward+, zones 0, 1 et 3) ; les FPS ne sont pas mesurés. `tests/vegetation_test.gd` (en CI) vérifie les volumes, le poids des maillages, les mipmaps et le tapis (posé au sol, jamais sur le chemin, borné, stable).

# V16.01 — Les ruines en pierre taillée claire (DA)
- Les ruines mises en scène au bord du chemin (colonnes, tambours, murets, stèles, escaliers, temples de vallée) prenaient la pierre des falaises (« ridge_light »), brun-gris, presque noire à contre-jour. Sur l'image de référence, la pierre taillée est un calcaire presque blanc.
- Elles ont maintenant leur propre pierre taillée claire (même photo de calcaire), avec un ton par zone : calcaire crème au pied, plus chaud dans les Bois, cendré dans les Marches de Cendre, marbre au Seuil des Dieux. Les socles sont un ton plus sombres.
- Le temple de vallée construit par mountain_zone reçoit la même pierre.
- Aucun effet sur le jeu ni sur la sauvegarde.
- `tests/worked_stone_test.gd` (en CI) vérifie que les ruines n'utilisent plus la pierre des falaises, que la pierre taillée est claire au pied de la montagne, et que chaque zone a son ton.

# V16.00 — Plus de « papier froissé » au bord du chemin (DA)
- Après V15.99, la version suivante prend le numéro V16.00.
- Les éboulis posés sur le chemin mêlaient un scan de paroi rocheuse (rock_face_01) à des blocs. Ce scan est une coque mince, faite pour habiller une falaise : posé seul sur le chemin, il se lisait comme un papier froissé blanc. Les crêtes à moitié enterrées au bord du chemin, côté montagne, avaient le même défaut. Ce sont maintenant des blocs scannés pleins (namaqualand_boulder_02/04). Les éclats brûlés de la zone 3 aussi.
- Les parois des falaises gardent les scans de paroi, où ils sont à leur place.
- Aucun effet sur le jeu ni sur la sauvegarde : les éboulis gênent le rocher comme avant.
- `tests/rock_shapes_test.gd` (en CI) vérifie qu'aucun éboulis et aucune crête du bord du chemin n'utilise un scan de paroi, et que les falaises en gardent.

# V15.99 — Des couleurs plus sourdes, comme l'image de référence (DA)
- Mesure sur des captures logicielles : saturation moyenne de l'image de référence 0,20 (chemin 0,25), en jeu 0,34 (chemin 0,47). Le soleil chaud, multiplié par les photos de terre, poussait le sol vers l'orange.
- Chaque heure de la journée porte maintenant sa saturation : 0,70 à 16 h, 0,76 à 18 h, 0,84 au couchant, 0,80 à l'heure bleue, 0,80 la nuit de la chute, 0,84 à l'aube. Le couchant et l'aube gardent leurs couleurs ; le plein jour devient plus calme et plus « peint ». La saturation suit les fondus entre heures comme le reste de la lumière (`TimeOfDay.apply`).
- Après réglage : saturation moyenne de la capture 0,24 (chemin 0,33).
- Aucun effet sur le jeu ni sur la sauvegarde.
- `tests/color_grade_test.gd` (en CI) vérifie que chaque heure donne une saturation sourde, que le mélange des heures l'interpole, et qu'en jeu l'environnement est bien réglé.

# V15.98 — La vallée s'ouvre à gauche du chemin (DA)
- À gauche du chemin, le terrain descendait en pente douce sur près de 80 m et le fond de la vallée montait avec le chemin. Vu de la caméra, il formait une grande colline rousse qui bouchait la vue, et le versant d'en face remontait presque au niveau du chemin. Sur l'image de référence, au contraire, le chemin longe le flanc et la vallée s'ouvre en contrebas.
- Le flanc est maintenant en trois temps : le talus au bord du chemin (inchangé), puis un ressaut jusqu'à une terrasse 12 m plus bas, où se dressent les temples de vallée et des oliviers, puis une falaise jusqu'au fond (46 m sous le chemin au départ).
- Le fond de la vallée ne monte qu'à 30 % de la pente du chemin : plus on grimpe, plus la vallée est profonde (environ 140 m sous le chemin à 12 km). Le versant d'en face est plus bas et plus découpé, et laisse voir la brume et les chaînes lointaines.
- Les temples de vallée sont posés sur la terrasse (x de -25 à -29). Les oliveraies poussent sur la terrasse et au fond, plus dans la falaise.
- Aucun effet sur le jeu ni sur la sauvegarde : la rampe du rocher et le chemin ne changent pas.
- `tests/valley_shape_test.gd` (en CI) vérifie le contact avec le chemin, la terrasse, la profondeur du fond (qui croît avec l'altitude), le versant d'en face bas et les temples sur la terrasse.
# V15.97 — Le Dévers à l'échelle de la montée, le sillon rail à moitié, l'héroïque qui tient la ligne
Réflexion n°2 du superviseur : sans barre de cadence, l'intérêt de chaque seconde repose sur Q/D, E et le Sillon, et en fin de partie le Dévers s'effaçait. Mesure au joueur simulé « humain » (V15.95) : un tronçon de pente dure 21 s au 1er sommet, moins de 1 s dès le 8e, 0,25 s du 14e au 22e (250 m/s) ; la montée se passe à 80 % dans le sillon, qui annulait le dévers. Trois réglages de l'existant, sans rythme, jauge, ressource ni clé de sauvegarde :
- **Bascules à l'échelle de la montée** (`slope_devers.gd`) : le côté du dévers ne change plus à chaque tronçon. Il change par tranche de « hauteur du sommet / `BASCULES_PER_CLIMB` (12) », jamais moins de 100 m. Une bascule ne revient jamais avant 12 s (`MIN_SWITCH_SECONDS`), et la dérive remonte en douceur sur 1,5 s après chaque bascule. La force reste celle du tronçon (rien sur les replats, rien avant le 1er sommet).
- **Le sillon, rail à moitié** (`FURROW_HOLD_MAX` = 0,5) : dans l'ornière, le dévers est divisé par deux au lieu d'être annulé ; Q/D servent à rester dans le sillon, où la mémoire paie ×3.
- **L'héroïque tient la ligne** (`path_hazards.gd`) : pendant la poussée héroïque, ni dérive ni dérapage, et le bord du ravin paie son ×1,5 même juste après un dérapage.
- Les rigoles du Dévers au sol (`devers_marks.gd`) suivent les mêmes bascules.
- Joueur simulé humain (9 000 s), Ennui des dieux : 7 219 s avant, 7 219 s après en corrigeant, 7 319 s sans corriger (+1,4 %). Dérapages sur 20 sommets : 5 avant, 4 en corrigeant, 109 sans corriger. Dérive active du 12e au 20e sommet : environ 50 % du temps de montée avant, environ 70 % après. Le joueur simulé humain n'utilise E que face aux gardiens : la part de E (0 % après le 9e sommet, avant comme après) ne mesure pas le réglage 3.
- `tests/devers_test.gd` : bascules sur une montée de 120 km, tranche minimale, 12 s sans bascule puis bascule avec montée douce, sillon à moitié, héroïque sans dérapage et bord payé. `devers_marks_test` lit la dérive réelle. Aucun changement de main.gd ni de sauvegarde.

# V15.96 — Les gardiens deviennent des statues (DA)
- Les quatre gardiens de la montagne (portes de 3, 6, 9 et 12 km) étaient des capsules, des sphères et des cylindres colorés posés sur un tore. Ce sont maintenant de vraies statues, deux fois grandeur humaine, sur un socle de pierre cerclé de leur couleur, tournées vers le chemin et vers ceux qui montent :
  - Atlas, en bronze, campé jambes écartées, porte à bout de bras la sphère céleste, un globe d'or cerclé de bandes de bronze (équateur, méridien, écliptique) ;
  - Cerbère, en basalte, chien de garde à trois têtes aux oreilles pointues, mâchoires entrouvertes, yeux de braise et queue de serpent ;
  - la Sentinelle d'Athéna, en marbre, casque à cimier, lance de bronze plantée au sol, main posée sur un bouclier rond ;
  - le Gardien du Tartare, une porteuse de torche en basalte (Hécate), cheveux longs, flamme bleue.
- Les figures humaines sont les corps des Fidèles (chiton compris), mis en pose puis figés une fois pour toutes (`scripts/guardian_statues.gd`, calcul de la pose sur le processeur) ; Cerbère est sculpté en tubes lissés. Le vêtement a un ton à lui, distinct de la peau.
- Les mouvements d'avant sont gardés : le globe d'Atlas pulse, les têtes de Cerbère grondent, la lance d'Athéna oscille, la flamme d'Hécate vacille. Une statue vaincue se ternit comme avant ; l'éclat tombé à ses pieds est une pierre taillée et plus une sphère.
- Coût : environ 10 ms par statue au chargement, une seule fois ; la reconstruction à l'Ascension réutilise la géométrie (3 ms pour les quatre).
- `scripts/follower_figure.gd` accepte un Fidèle sans animation (`FollowerFigure.new(index, false)`).
- Aucun effet sur le jeu ni sur la sauvegarde : seul l'aspect change.
- `tests/guardian_statues_test.gd` (en CI) vérifie l'absence de primitive, la taille, le volume sculpté, les parties animées, l'orientation vers le chemin, le globe au-dessus d'Atlas, la flamme d'Hécate, la statue vaincue ternie, et la reconstruction rapide et intacte.

# V15.95 — Les outils de la Forge moulés sur le corps (DA)
- Sur le corps du kit (V15.74), les outils forgés se voyaient encore comme des cylindres posés sur les pivots des bras et des jambes, et le harnais comme des boîtes. Ils sont maintenant moulés sur le corps, comme l'exomis : des coques skinnées qui suivent la poussée sans flotter.
- Gantelets : sur les deux avant-bras, du poignet vers le coude, plus longs à chaque palier. Jambières : sur les tibias, de la cheville vers le genou. Harnais : deux sangles de cuir sombre croisées sur la poitrine et le dos, plus larges à chaque palier. Couleurs et métal du palier inchangés.
- Le levier est un bâton tourné aux bouts adoucis (`RuinsKit.drum`), plus fin, porté en bandoulière par l'os du haut du dos (`BoneAttachment3D` sur spine_03) au lieu d'un cylindre fixé au buste.
- Les coques sont calculées une fois par pièce et par palier (cache). L'ancien modèle articulé garde ses pièces d'avant.
- Aucun effet sur le jeu ni sur la sauvegarde : seul l'aspect change.
- `tests/forge_visuals_test.gd` (en CI) vérifie que chaque pièce est moulée et skinnée, à sa place (avant-bras, tibia, buste), qu'elle grandit avec le palier, qu'une forge répétée ne la double pas, que le levier est porté par le dos, qu'aucune primitive nue ne reste sur Sisyphe et que tout disparaît sans outil. `progression_test` cherche le gantelet sur tout Sisyphe et plus sur le pivot du bras.

# V15.94 — Les Fidèles de la procession prennent corps (DA)
- Les Fidèles qui suivent Sisyphe (nœud « procession ») étaient un cylindre, une sphère et une boule de feu. Ce sont maintenant de vrais corps : le même kit CC0 que Sisyphe (Quaternius, « Universal Base Characters »), une femme sur deux, mêlés des deux côtés du chemin, de tailles un peu différentes.
- Chacun porte un chiton long, du buste au mollet, dans une des cinq couleurs de la procession (lin, ocre, garance, safran, laine brune), avec une coiffure du kit (cheveux longs ou chignon, cheveux ras ou raie sur le côté, parfois une barbe) et une torche de bois tenue droite, à la flamme animée.
- Ils marchent quand la procession avance et restent debout quand elle s'arrête, chacun à son pas.
- `scripts/follower_figure.gd` construit le Fidèle ; dans main.gd, `_build_follower()` tient en une ligne. Le chiton est calculé une fois par corps et teint par matériau. Les animations sont recalées sur chaque corps (`SisyphusRig.retarget_for`).
- Aucun effet sur le jeu ni sur la sauvegarde : seul l'aspect change.
- `tests/follower_figure_test.gd` (en CI) vérifie le corps, le chiton, la coiffure, la torche droite dans la main, l'absence de primitive, le mélange des deux côtés, la marche ou le repos selon le mouvement, le pied d'appui au niveau du chemin, et qu'en jeu main.gd construit bien ces Fidèles.

# V15.93 — Passage de la chute à la redescente sans à-coup (perf)
- Le pic restant (35 ms au pire, dans frame_cost_test) venait des stèles des vœux. Elles étaient dressées d'un coup au début de la redescente, et leurs gravures en Label3D (police 96 px) coûtaient cher au moteur. Sans les stèles, la transition prenait 1 ms.
- Les stèles se taillent désormais pendant la chute : cachées, une par image (`vow_steles.prepare` / `prepare_step`, appelés par `main._prepare_descent_steles`). `begin()` les montre si elles correspondent exactement à la redescente ; sinon il les reconstruit comme avant. Mêmes vœux, mêmes positions, même rendu.
- Mesure locale : passage chute → redescente de 35 ms à 4-6 ms. La première stèle taillée en chute coûte environ 13 ms, une seule fois dans la partie (première utilisation de la police).
- frame_cost_test : nouveau seuil de 15 ms pour ce passage. vow_steles_test vérifie que les stèles sont taillées cachées pendant la chute, puis réutilisées sans doublon.

# V15.92 — Interface façon vase attique (DA)
- L'interface (encre et liseré bronze) restait générique. Elle reprend maintenant le langage d'un vase à figures noires, sans aucun élément ajouté et sans toucher aux trois lignes de montée :
  - les panneaux ont le cadre d'un panneau réservé de céramique : filet de vernis noir, bande de terre cuite, filet noir, ligne incisée et petits points de terre cuite dans les angles ;
  - les titres sont en lettres de terre cuite au-dessus d'une frise de méandres noirs sur fond de terre cuite, comme l'épaule d'une amphore ;
  - les bandeaux des dieux et des gardiens sont des cartouches de terre cuite écrits au vernis noir ;
  - un bouton (ou une carte de l'arbre) survolé se « réserve » en terre cuite, texte noir ; l'onglet PROGRESSION, le Registre et l'arbre suivent ;
  - les plaques (objectif) ont des montants de terre cuite, et les jauges une bordure de terre cuite et un remplissage terre cuite chaud.
- Tout passe par `scripts/hellade_ui.gd` (thème et habillage), rien dans main.gd. Les polices restent Cinzel (titres) et Source Sans 3 (texte).
- `tests/hellade_ui_test.gd` (en CI) vérifie le cadre (bande de terre cuite, filet noir, 9 tranches), la frise des titres, la lisibilité (contraste ≥ 4,5 pour les titres, ≥ 3 pour les cartouches et les boutons survolés, ≥ 7 pour le texte des boutons) et qu'en jeu la grande fenêtre prend le cadre.

# V15.91 — Changement de zone sans à-coup (perf)
- Le changement de zone en pleine montée coûtait une image de 280 à 550 ms de calcul (mesure de `tests/frame_cost_test.gd`) : c'était sans doute le creux à 13 FPS vu sur le PC à l'entrée de la zone 3.
- Le terrain (70 000 sommets bruités et leurs normales), les jupes rocheuses et, à la première visite d'une zone, ses textures de biome sont maintenant calculés sur un fil de travail. Rochers scannés et habillage (végétation, ruines, temples, foyers) se construisent dans une racine cachée, par tranches de 4 ms au plus par image. L'ancien décor reste affiché jusqu'à l'échange, qui se fait d'un coup.
- Le résultat est identique : mêmes graines, même ordre de tirage, mêmes maillages. `tests/zone_spread_test.gd` attend la fin de la reconstruction et compare au décor construit d'un bloc : sommets et emprise du terrain et des jupes, nombre de maillages et de plantes.
- `tests/frame_cost_test.gd` juge toute la reconstruction (`zone.rebuilding`) sous 40 ms par image au lieu de 600 ms. En headless, la pire image de reconstruction est passée à environ 10-25 ms. Le rendu n'est pas mesuré.
- Sans effet sur la sauvegarde.

# V15.90 — Le Dévers se lit sur le chemin et sur Sisyphe (DA)
- Depuis le Dévers, pentes et raidillons penchent d'un côté, mais rien ne le montrait : on découvrait la dérive en la subissant. Comme sur un vrai sentier de montagne, des rigoles d'orage traversent maintenant le chemin en biais et descendent vers le côté bas ; la terre y est lavée et le gravier s'amasse le long de ce bord. Le côté haut est un peu plus clair.
- On voit à l'avance de quel côté penche le tronçon suivant, et de combien (un raidillon est plus marqué qu'une pente). Rien sur les replats, rien avant le premier sommet, et la marque grandit avec le dévers sur les quatre premiers sommets.
- `scripts/devers_marks.gd` construit une texture d'une ligne (une tranche de 5 m par texel, fenêtre de 1 280 m refaite seulement au besoin) lue par `shaders/path_ground.gdshader`. Les rigoles s'effacent au loin pour ne pas fourmiller.
- Sisyphe penche le buste et déplace son appui du côté où le rocher dérive (jusqu'à 8° environ), un peu plus pendant un dérapage. Discret, sans aucun élément d'interface.
- Purement visuel : la dérive, les dérapages et la sauvegarde sont identiques.
- `tests/devers_marks_test.gd` (en CI) vérifie que les marques suivent `slope_devers.gd` (replats, côté, force, rampage), que la fenêtre n'est refaite qu'au besoin que le chemin reçoit la texture en jeu et que Sisyphe penche du côté de la dérive sur un raidillon.

# V15.89 — Test du coût des scripts par image (headless, sans rendu)
- Nouveau `tests/frame_cost_test.gd`, lancé en CI (environ 50 s) : le joueur simulé fait 10 sommets. Chaque image est chronométrée de bout en bout, sans le rendu et sans le temps du joueur simulé. Le test donne la médiane, le p99 et la pire image, par contexte (montée, chute, redescente, transitions, reconstruction de zone).
- Il échoue si plus de 0,3 % des images dépassent 8 ms, ou si une image dépasse 60 ms. Les 12 images de reconstruction du décor après un changement de zone sont jugées à part, avec un garde-fou à 600 ms.
- Il chronomètre aussi une à une les 9 étapes de `mountain_zone.set_zone`. Mesure locale : médiane 0,7 ms, p99 4 ms, 0,03 % des images au-delà de 8 ms hors changement de zone. Les à-coups viennent tous de la reconstruction de zone : `_rebuild_cliff_faces` prend environ 280 ms, `_step_dressing` environ 130 ms. Aucun code de jeu n'a changé.

# V15.88 — main.gd allégé (3) : toute la construction de l'interface vit dans ui_builder.gd
- Partie 2 sur 2 : `_build_ui` (467 lignes : HUD, panneaux, onglets, branchement des modules d'interface) passe dans `scripts/ui_builder.gd`. main.gd garde un relais au même nom. main.gd : 4 385 → 3921 lignes.
- Aucun changement d'interface : textes, tailles, couleurs identiques. Arbre complet des nœuds d'interface (2 767 nœuds) comparé avant/après : identique.
- legacy_saves_test : l'Obstination de la fixture V15.75 peut désormais monter au chargement (les Fidèles, V15.72, la rachètent avec la Foi gagnée hors ligne depuis la création de la fixture ; le test échouait selon la date). Elle ne doit jamais baisser.

# V15.87 — main.gd allégé (2) : l'arbre de compétences se construit dans ui_builder.gd
- Suite du chantier main.gd (partie 1 sur 2 pour l'interface) : `_build_skill_tree`, `_make_tree_node_button`, `_add_revolt_branch` et `_add_skill_branch` passent dans `scripts/ui_builder.gd` (369 lignes). main.gd garde des relais aux mêmes noms. main.gd : 4 720 → 4385 lignes.
- Aucun changement d'interface : textes, tailles, couleurs identiques. Vérifié en comparant l'arbre complet des nœuds d'interface (2 767 nœuds : type, visibilité, taille minimale, textes) avant et après : identique. Tous les tests verts.

# V15.86 — main.gd allégé : la sauvegarde vit dans save_io.gd
- Chantier du superviseur technique (main.gd, source principale des conflits entre fils) : la sauvegarde, le chargement, les lectures tolérantes, la fonte du savoir et la conversion de l'ancien arbre passent dans `scripts/save_io.gd` (334 lignes). main.gd garde des fonctions relais aux mêmes noms (`_save_game`, `_load_game`, `_migrate_legacy_nodes`, `_melt_knowledge`, `_save_bool`, `_save_dict`) : appels, clés et ordre d'écriture inchangés. main.gd : 5 009 → 4720 lignes.
- Aucun changement de comportement : legacy_saves_test, corrupt_save_test et tous les tests verts ; joueur simulé identique au mètre près sur 10 sommets (journal SUMMIT identique à V15.85).

# V15.85 — Une sauvegarde abîmée ne plante plus le jeu
- Seize clés de sauvegarde provoquaient une erreur de script au chargement quand leur type était faux (édition à la main, fichier abîmé) : réglages (tutoriel, ombres, plein écran), spécialisation, Apothéose, panthéon, reliques, héritage, bénédictions, épreuves des gardiens, arbre, outils, Fatalités, Ennui des dieux, événements vus.
- `_load_game` lit ces clés par `_save_bool` et `_save_dict` : une valeur au mauvais type retombe sur sa valeur par défaut, le reste de la partie est gardé. Une sauvegarde saine se lit exactement comme avant (legacy_saves_test vert, fixtures V15.25 à V15.75).
- `tests/corrupt_save_test.gd` en CI : chacune des 60 clés de la sauvegarde V15.75 est abîmée tour à tour, aucune ligne d'erreur tolérée.
# V15.84 — Amphores d'offrande peintes à figures noires (DA)
- Retour du PC : les amphores d'offrande avaient « l'air en plastique orange uni » (terre cuite unie et lumineuse). Elles sont maintenant tournées (pied, panse ovoïde, épaule, col, lèvre évasée, deux anses au vernis) et peintes comme une céramique attique : terre cuite mate, vernis noir, rayons au pied, frise de méandres, languettes sur l'épaule et, deux fois sur la panse, Sisyphe qui pousse son rocher.
- Le décor est calculé dans `shaders/pottery.gdshader` (contours lissés à toute distance, méandre adouci au loin), donc net de près comme de loin, sans texture à charger. `scripts/amphora.gd` construit le maillage une fois pour toutes les offrandes ; la coupe de bronze reste au pied.
- Seul l'aspect change : ramassage, Foi et sauvegarde sont identiques.
- `tests/amphora_test.gd` (en CI) vérifie le maillage (panse peinte par le shader, anses de part et d'autre, un u par colonne, normales sortantes) et qu'une offrande posée sur le chemin utilise cette amphore.

# V15.83 — Joueur simulé « humain » et sauvegarde V15.75 figée
- Le joueur simulé a deux profils : expert (achète tout dès que possible, cales, héroïque sur les raidillons) et `human` (4e argument) qui tient Z jusqu'à l'épuisement, achète 2 fois toutes les 20 s, Cri à 50 %, ne pose pas de cales, ne lâche l'héroïque que face aux gardiens. Journaux ECON (attente avant le nœud de Foi le moins cher, et lequel) et CYCLE.
- Mesures (main V15.78) — expert : sommets 1/3/6/10/20 à 109/251/460/756/1972 s, Ennui des dieux à 54 min ; humain : 195/466/987/1706/4464 s, Ennui au-delà de 1 h 55.
- `tests/fixtures/save_v15_75.json` (2 452 m, 3 sommets, arbre, Forge, charge héroïque, Fatalité) produite par la V15.75 elle-même ; legacy_saves_test vérifie qu'elle se charge sans conversion, rangs, variantes et charges gardés.
- Aucun changement de règle.
# V15.82 — Le chemin et les falaises ne scintillent plus au loin (DA)
- Les photos du décor (terre du chemin, roches scannées, faces de falaise, écorce : 23 textures) étaient importées sans mipmaps ni compression, alors que leurs shaders les lisent en `filter_linear_mipmap(_anisotropic)`. Au loin, le chemin et les falaises scintillaient, et chaque texture prenait sa taille pleine en mémoire vidéo.
- Elles sont maintenant importées compressées (S3TC, environ 2,5 fois plus légères), avec mipmaps. Les cartes de relief sont en compression de normales. Les shaders ne lisent que les canaux xy : rien à changer.
- Les cartes découpées du feuillage (herbes, olivier) gardent leur import : avec mipmaps, elles s'amincissent au loin.
- `tests/mountain_look_test.gd` vérifie l'import (mipmaps et compression) de chaque photo du décor et du personnage.
- Testé en headless et en capture logicielle (lavapipe), pas sur une vraie carte graphique.

# V15.81 — Un HUD de montée en 3 lignes
Suite de l'audit de surcharge (fil « Une idée », validé par le superviseur ; mARIUS : interface « moins présente »). Affichage seulement : aucune règle ni sauvegarde ne change.
- **En montée**, le bloc de stats tient en deux lignes, position/record et Foi + Foi/s (plus l'invite de poussée héroïque quand elle est prête), et la ligne OBJECTIF donne le but stable. Vitesse, éclats et Révolte sortent de l'écran pendant la montée ; éclats et Révolte reviennent à la chute, à la redescente et au pied.
- **Plus de jauge d'élan ni de barre de biome.** L'élan se lit sur Sisyphe (V15.73) et au Registre.
- **La ligne d'état de poussée** (« POUSSÉE ACTIVE — élan croissant… », qui changeait sans cesse) ne s'affiche plus qu'à bout de forces ou épuisé, 4 s à l'entrée d'un raidillon (elle porte le terrain), et hors montée, où elle donne la consigne de phase.
- **Biome** : son nom et son effet forment un cartouche de 8 s à l'entrée de la zone.
- **Vœu** : rappelé 6 s au début de la remontée, puis seulement au Registre. Le chronomètre de remontée n'est plus affiché en continu (le résultat « Record retrouvé en … » reste).
- **Stèles** : l'annonce en bandeau (« LES DIEUX PROPOSENT : … ») ne s'affiche plus qu'aux 3 premières redescentes (et après l'Ennui des dieux, où le texte change) ; les libellés restent gravés sur les stèles.
- **Le Registre (I) garde tout** : vitesse, élan, éclats, Révolte, biome et son effet, état de poussée et terrain.
- Tests : `hud_reveal_test` (3 lignes en montée, jauges cachées, état de poussée à bout de forces, éclats hors montée, stats complètes au Registre), `vow_steles_test` (annonce limitée aux 3 premières redescentes).

# V15.80 — Un ciel avec de vrais nuages, une caméra qui coupe net, un changement de zone sans gel (DA)
- **Nuages** (`shaders/hellade_sky.gdshader`) : le voile plat est remplacé par des cumulus peints, plus nombreux vers l'horizon. Leur face au soleil est dorée, leur ventre chaud et voilé, avec un liseré clair en contre-jour. Ils masquent le disque du soleil quand ils passent devant. Un voile de cirrus étirés reste en altitude. La couverture suit `cloud_amount` (heure, colère des dieux). Toujours sans TIME : la radiance n'est recalculée que quand l'heure change.
- **Caméra** (retour PC : « pic énorme » au passage chute → redescente) : au début de la redescente, le rocher est en bas et Sisyphe repart du sommet. La caméra coupe net sur lui au lieu de traverser la montagne en une seconde (`camera_cut_pending` dans main.gd).
- **Changement de zone** (retour PC : 13 FPS pendant 1 s à l'entrée de la zone 3) : en pleine montée, `MountainZone.set_zone(index, true)` reconstruit le décor en 9 étapes, une par image (textures du biome, repères, crêtes, terrain, talus, rochers, végétation, détails du chemin, ruines). Mesuré en headless : 0 ms dans l'image du changement au lieu de 726 ms ; l'étape la plus lourde (le terrain) prend environ 260 ms ici. Le chargement, la remise à zéro et les tests gardent la reconstruction immédiate. Le décor final est identique.
- **Brume volumétrique** : seulement en qualité Élevée. Elle coûtait du GPU pour un voile presque invisible depuis la V15.66. La brume de distance reste.
- Tunique de Sisyphe un peu plus brune, plus proche de l'image de référence.
- Tests : `tests/zone_spread_test.gd` (nouveau, en CI) ; `camera_frame_test` vérifie la coupe de la redescente (pas plus de 0,6 m par image ensuite) ; `mountain_look_test` vérifie que la brume volumétrique est coupée sous la qualité Élevée. Testé en headless et en captures logicielles (lavapipe), pas sur une vraie carte graphique.
# V15.79 — Alléger l'écran : plus de Serments, exploits muets, offrandes simples
Audit de surcharge des 30 premières minutes (fil « Une idée », décisions du superviseur, réflexion de fond n°1 : le jeu empile trop de systèmes). Relevé au joueur simulé : 22 bandeaux d'exploits, 28 bandeaux d'offrandes avec minuteur, 17 serments sur une ligne permanente, trois sources de « +x % de Foi ». Rien n'est retiré de la sauvegarde ni de ce qui est acquis.
- **Serments** : la ligne SERMENT disparaît de l'écran (le panneau ne garde que l'état des gardiens). Leurs récompenses de distance tombent toujours, en silence. Les serments tenus restent lus et gardés (`milestones_claimed`).
- **Exploits muets** : plus de bandeau ni de son. Ils s'inscrivent à la Chronique et gardent leur +3 % de Foi.
- **La Chronique passe dans le Registre (I)** : section CHRONIQUE (les 14 dernières lignes, les plus récentes d'abord). Le bouton CHRONIQUES disparaît.
- **Offrandes** : elles rendent du souffle (40 % de l'endurance) et un peu de Foi (4 s de Foi de poussée à l'allure du moment) plus quelques éclats. Il n'y a plus de bienfait nommé ni de minuteur (Foudre de Zeus, Regard d'Athéna, Souffle d'Hermès, Graines de Perséphone). Le dieu qui reçoit l'offrande reste nommé dans la Chronique, la lumière et le son.
- **Biome** : son effet chiffré ne s'affiche plus que 8 s à l'entrée de la zone ; ses effets ne changent pas.
- Joueur simulé, 10e sommet : 743 s contre 756 s en V15.77 ; Foi gagnée au total 58,0 M contre 56,1 M (+3,3 %). Le joueur simulé compte désormais la Foi gagnée (achats exclus).
- Restent pour l'instant, sur décision du superviseur : les 4 panneaux d'événement (presque les seuls choix du joueur), en attendant l'avis de mARIUS en partie réelle.
- Tests : `legacy_saves_test` vérifie que les serments tenus, les exploits et leur bonus survivent à chaque ancienne sauvegarde, que les Serments et le bouton de Chronique ne s'affichent plus et que la Chronique est dans le Registre. `steering_test` vérifie l'offrande sans bienfait. Aucun changement de main.gd.

# V15.78 — Des 30 premières minutes plus calmes : un seul but, des menus qui attendent
- Audit des 30 premières minutes : l'objectif changeait ~60 fois et la Forge comme les constructions s'affichaient bien avant d'être utilisables.
- **Un seul « prochain but », stable** (hud_reveal.gd) : il alterne entre un achat de l'arbre (le moins cher au moment du choix) et le prochain sommet, et ne change de cible qu'une fois atteint. Plus de palier d'Obstination ni de serment dans la ligne. Pendant la chute et la redescente, une consigne de phase s'affiche à la place, sans changer le but. Joueur simulé (qui achète vite) : 38 changements en 30 min.
- **La Forge et les constructions attendent** : chaque bouton (outil, cale, marches, autel, réserve, raccourcis du panneau) reste caché jusqu'à ce qu'il soit utilisable une première fois, ou déjà possédé ; un titre de section paraît avec son premier bouton. Rien ne disparaît ensuite.
- Aucun changement de règle ni de sauvegarde. hud_reveal_test : but stable, passage au sommet après l'achat, constructions cachées.

# V15.77 — Une redescente plus courte, un Cri qui ne punit plus
- Mesure au joueur simulé (V15.75) : la chute et la redescente prenaient 29 % du temps au 5e sommet et jusqu'à 36-48 % entre les sommets 9 et 11 (redescente fixe de 20 s). Le pas de la redescente passe de 7,5 à 11 : 14 s au plus. Chute inchangée. Après la mesure : 26 % au 5e sommet, 29-36 % vers le 10e.
- Cri de Révolte facultatif : l'aide dit « Si tu veux : ESPACE à un rebond = bonus de Révolte », le compteur n'affiche que les cris réussis (« CRIS : 3 », rien sinon). Marteler Espace ne marche toujours pas, mais sans échec affiché.
- Chant de Corinthe en redescente : seuil de 1,8 s restante (au lieu de 2,5) pour la redescente plus vive.
- Joueur simulé : journal CYCLE (temps de montée, chute et redescente par sommet).

# V15.76 — Les dons de l'aval ; le dérapage se voit et se paie
Idée n°10 du fil « Une idée », validée par le superviseur : donner au Dévers (V15.71) un vrai choix de ligne.
- Sur un tronçon qui penche (pas sur les replats, ni avant le 1er sommet), les offrandes tombent à 70 % du côté aval, là où le rocher glisse, mais jamais contre le bord : on peut les prendre sans déraper. Les éboulis tombent à 70 % du côté amont et l'esquive pousse vers l'aval. Le nombre et la part des offrandes ne changent pas. `PathHazards.SIDE_BIAS` (0,5 coupe l'effet).
- Mesure sur PC de la V15.71 : avec Z tenu, le dérapage ne faisait reculer le rocher de rien du tout (l'impulsion était compensée). Le recul se joue désormais en glissade vers l'aval de 0,6 s, que la poussée ne compense pas : environ 1,5 à 3 m de recul visible, plafonné à 3 m. Le record n'est jamais perdu.
- Un dérapage coûte plus cher : élan ×0,4 au lieu de ×0,6, et le bord du ravin ne rapporte plus son bonus de Foi pendant 6 s.
- Joueur simulé, 20e sommet : 2 489 s en V15.73 ; 2 471 s en corrigeant le Dévers, offrandes prises 82/85 ; 2 394 s sans corriger, mais en allant chercher les offrandes et en esquivant (104/107). Un joueur qui ne touche jamais Q/D (nouveau mode du joueur simulé, 3e argument -1) atteint le 10e sommet à 1 184 s contre 943 s (+25 %), surtout à cause des éboulis non esquivés (76 heurtés) et des offrandes manquées (14/103). Il ne dérape que 7 fois : en fin de partie, le rocher traverse les tronçons trop vite pour que le dévers pèse.
- `tests/devers_test.gd` vérifie aussi le recul avec Z tenu, la perte de la Foi du bord, un sillon à moitié creusé, et `SIDE_BIAS`. Aucun changement de main.gd ni de sauvegarde.

# V15.75 — La poussée héroïque se garde, les gardiens se lisent
- Revue de partie sur le PC (21/12) : tenir Z donnait 526 pas parfaits sur 555, et un joueur scripté est resté 1 min 40 bloqué devant Athéna, la consigne n'étant lisible que dans le panneau de droite.
- **Poussée héroïque à la demande** (scripts/heroic_charges.gd) : la série ×10 ne la déclenche plus ; elle remplit une charge. On en garde 1, 2 au rang 3 de Rage, 3 au rang 6, et on la lâche avec **E** (ou Maj) : devant un raidillon, un éboulis, un gardien. Une charge de plus toutes les 35 s tenues à série pleine (Rage et Levier raccourcissent ce temps). Charges affichées dans le panneau ; clé de sauvegarde optionnelle "heroic_charges".
- **Gardiens lisibles** : une grosse consigne au centre de l'écran pendant toute l'épreuve (« LANCE LEVÉE — LÂCHE Z, RETIENS (S) ! », orange quand il faut agir). Après 3 coups de lance, Athéna aide : la lance se lève plus tôt et lâcher Z suffit à parer.
- Aide des touches et tutoriel mis à jour (E : HÉROÏQUE). Joueur simulé : il lâche ses charges sur les raidillons et face aux gardiens ; 4 gardiens passés, Ennui des dieux à 56 min (65 min en V15.72, l'héroïque placée au bon moment pousse plus loin).
- Test `tests/heroic_guardians_test.gd` en CI.

# V15.74 — Un vrai Sisyphe : corps humain continu, visage, barbe, et le corps qui parle (DA)
Demande de mARIUS (21/12) : « retravaille bien le personnage ». Le mannequin articulé de la V15.65 (membres séparés, rotules visibles, tête en œuf) est remplacé.
- **Corps** : « Superhero_Male » des Universal Base Characters de Quaternius (CC0, `assets/characters/ubc`) : un seul corps continu, musclé, texturé (relief, rugosité), avec visage, yeux, sourcils, cheveux « SimpleParted » et barbe du kit. Peau passée de l'orange du kit à un bronze hâlé moins saturé (`T_Sisyphus_Skin.png`), diffusion sous la peau en Forward+, liseré doré. Textures réduites en 1024 px.
- **Animations** : `UAL1_Standard.glb` (même squelette, 43 animations, CC0) remplace l'ancienne copie glTF. Les rotations sont recalées une fois au chargement sur les os au repos du corps (`SisyphusRig.retargeted_library`, partagée par toutes les instances) ; seul le bassin garde ses translations, mises à sa hauteur.
- **Habits** : exomis à bord net (triangles découpés sur la diagonale au lieu de bords crénelés), lin plus brun et poussiéreux vers l'ourlet, vraie ceinture de cuir tressée, sandales et brassards peints sur la peau.
- **Poussée** : bras ramenés vers la poitrine, dos plus courbé, épaule dans le rocher (les mains ne passent plus au-dessus de la tête vue de dos). Les retouches de pose repartent de la pose animée à chaque image (elles s'accumulaient sur les pistes constantes).
- **Le corps parle** (branchement de `stamina_pose.gd`, V15.73) : fatigué, Sisyphe penche le buste, plie les genoux (le bassin descend, les pieds restent au sol) et sa poitrine se soulève au rythme du souffle.
- Les anciens pivots (bras, jambes, buste, tête) suivent toujours les os : pièces de la Forge et écharpe inchangées. Aucun changement de main.gd ni de sauvegarde.
- `tests/sisyphus_rig_test.gd` : corps d'un seul tenant avec texture et relief, cheveux, barbe, yeux et sourcils, bassin à hauteur de hanche, tête penchée et stable pendant la poussée, plus penchée quand il est fatigué, pieds au sol.
- Testé en headless (suite complète) et en captures logicielles Forward+ (lavapipe), pas sur une vraie carte graphique.

# V15.73 — Le corps parle : la fatigue se lit sur Sisyphe
Idée du fil « Une idée », validée par le superviseur (demande de mARIUS : améliorer le personnage, moins d'interface).
- Nouveau `scripts/stamina_pose.gd` (fonctions pures) : l'endurance donne une pose cible. Frais (≥ 60 %) : pose de poussée ordinaire. Fatigué : buste penché (jusqu'à +0,22 rad à 30 %), foulée raccourcie (×0,72), genoux un peu pliés, souffle audible. Épuisé : arc-bouté (+0,38 rad), foulée ×0,45, genoux pliés (+0,42 rad), souffle rapide. Les transitions sont continues.
- La barre d'endurance s'estompe (opacité 0,18) tant que Sisyphe est au-dessus de 70 % d'endurance, et revient en entier sous 60 % ou pendant l'épuisement (`hud_reveal.gd`).
- Le branchement de la pose dans le corps animé (`sisyphus_rig.gd`) et la boucle de souffle viennent ensuite, par les fils graphismes et son. Ce lot ne change ni main.gd, ni règle, ni sauvegarde.
- Nouveau test `tests/stamina_pose_test.gd` en CI.

# V15.72 — Un vrai incrémental : des achats qui se méritent, un arbre qui s'ouvre
- Demande de mARIUS (21/12) : « une vraie incrémental ». Constat au joueur simulé (V15.71) : pendant 25 min, chaque achat se payait en quelques secondes (revenu ×13 000 en 7 min), et l'Ennui des dieux tombait à 43 min.
- **Frein à l'inflation** : les nœuds payés en Foi coûtent ×3 (Progression.FOI_COST_SCALE), l'Obstination croît en ×1,17 par rang (au lieu de ×1,14). Fin de partie : le prochain achat vaut ~1 min de revenu du joueur simulé. Les rangs déjà achetés sont gardés tels quels.
- **L'arbre s'ouvre par sommet** : le Corps (et l'Obstination) d'emblée, la Forge au 1er sommet, la Volonté au 2e, l'Ingéniosité au 3e (Progression.BRANCH_SUMMITS, Forge.FORGE_SUMMIT). Une branche fermée reste scellée ; les rangs déjà achetés sont gardés.
- **Des chiffres qui montent** : « FOI : X   +Y/s » (revenu mesuré sur 10 s) en tête du panneau ; Prière muette et Témoins doublent aux rangs 10, 25 et 50 (bandeau, « prochain ×2 » sur le nœud) ; dès Témoins rang 5, les Fidèles rachètent l'Obstination eux-mêmes quand un rang coûte moins de 10 % de la Foi en réserve.
- **Rythme de fin** : la Révolte de sommet passe en racine cubique au-delà de 20 km, raccordée sans saut (28 à 20 km, 51 à 120 km au lieu de 69). BREAK_COSTS inchangés.
- Joueur simulé (Cri 80 %) : 1er sommet 73 → 134 s, 6e 345 → 629 s, 10e 653 → 990 s, Ennui des dieux 43 → 65 min. Mesure humaine sur PC à refaire.
- La ligne « Savoir » ne s'affiche plus quand il n'y a plus de savoir. Joueur simulé : journal ECON (revenu, prix, attente).
- Aucune clé de sauvegarde ajoutée. Tests : progression_test (branches scellées, paliers, Fidèles, Révolte cubique).

# V15.71 — Le Dévers : Q/D tiennent le rocher sur sa ligne
Idée du fil « Une idée », validée par le superviseur, pour rendre la montée plus vivante. Depuis le contrôle direct (V15.63), monter revenait à tenir Z : Q/D ne servaient qu'aux éboulis.
- Pentes et raidillons penchent d'un côté (gauche ou droite selon le tronçon, toujours le même) et le rocher glisse vers l'aval, d'autant plus vite qu'il va vite : pente 0,28 m/s, raidillon 0,5 m/s à 1,5 m/s de montée (moitié à l'arrêt, ×1,6 au plus). De petites corrections Q/D suffisent à le garder sur sa ligne.
- Aucun dévers sur les replats ni avant le premier sommet ; il s'installe en douceur sur les 4 sommets suivants, et sur les 6 premiers mètres de chaque tronçon.
- Laissé filer jusqu'au bord, le rocher dérape : bandeau « LE ROCHER DÉRAPE AU BORD », recul de 1,2 à 3 m au plus (jamais de perte du record), élan ×0,6, puis Sisyphe le recale vers l'intérieur (au plus un dérapage toutes les 4 s). Tirer déjà vers l'intérieur ou caler (S) l'évite.
- Dans le sillon, sous le record, l'ornière annule le dévers à proportion de sa profondeur : le sillon devient un rail.
- Tout est dans `scripts/slope_devers.gd` (`DEVERS_SCALE` règle l'ensemble, 0 = coupé) et `scripts/path_hazards.gd` (`devers_now()` pour un futur repère au sol). Aucun changement de main.gd ni de sauvegarde.
- Joueur simulé (3 000 s) : premier sommet inchangé (73 s) ; Ennui des dieux 2 571 s en corrigeant, 2 617 s sans corriger, contre 2 593 s avant (±1 %). Le ressenti reste à régler sur une vraie partie (`DEVERS_SCALE`).
- Nouveau test `tests/devers_test.gd` en CI ; le joueur simulé prend un 3e argument (0 = ne corrige pas le dévers).

# V15.70 — Texte de fin définitif, tutoriel relu (lore)
- Fil lore, feuille de route n°2 et n°3 : texte de fin définitif. Bandeau de l'Ennui : « l'Olympe regarde ailleurs. Personne ne fera plus choir le rocher. Monte. » Première attente au sommet : « AU SOMMET, LE ROCHER ATTEND — PERSONNE NE LE POUSSERA PLUS ». Jauge des chutes suivantes : « Z / ESPACE — laisse-le rouler ».
- Tutoriel relu pour les commandes actuelles (sans barre de cadence) : le Cri se frappe avec Z ou ESPACE, on traverse une stèle pour prononcer un vœu, et le Registre garde les Chants de Corinthe.
- Uniquement des chaînes dans `main.gd`, sans changer la logique. `tests/lore_test.gd` vérifie que le tutoriel ne parle plus de la barre de cadence.

# V15.69 — Les dieux parlent quand ils donnent (offrandes), relecture des vœux (lore)
- Fil lore, feuille de route n°2 (partie sans main.gd) : chaque offrande laisse dans la Chronique une ligne du dieu qui donne (Zeus, Athéna, Hermès, Perséphone), dans le ton de la bible : ils donnent, mais de haut. Textes dans `scripts/lore.gd` (OFFERING_LINES), bandeaux inchangés.
- Relecture : le dernier vœu s'appelle « Vœu d'orgueil » comme les autres ; sa ligne de stèle devient « Plus de force, faux pas coûteux ».
- `tests/lore_test.gd` vérifie que chaque dieu des offrandes a sa ligne.

# V15.68 — La caméra ne coupe plus Sisyphe
- Retour de la partie réelle (17/12) : « la caméra coupe Sisyphe au-delà de 4 m/s ». Mesuré en headless : les pieds de Sisyphe étaient à 86-92 % de la hauteur de l'image, au ras du bord bas, et la poussée avance encore la caméra.
- La visée est ramenée sur le rocher (1 m devant lui au lieu de 5 m) : pieds à 74-78 % de la hauteur, tête vers le milieu de l'image, à toutes les vitesses et contre les deux bords du chemin. La caméra garde son orbite, sa distance et la collision lissée de la V15.63.
- Test `tests/camera_frame_test.gd` en CI (poussée normale, puis 0,4 et 2,5 m/s imposés, au milieu et contre chaque bord).

# V15.67 — Perf des zones hautes : moins d'appels de dessin pendant la chute (DA)
- Mesure en partie réelle (17/12) : zones 3 à 5 à 76-95 FPS, creux à 19-36 pendant la chute ; zones 0 à 2 vers 115.
- Mesuré ici en rendu logiciel (lavapipe, 640×360, chute depuis 2 600 m) : 887 appels de dessin et 2 067 objets au départ de la chute, dont 500 appels pour les seules ruines du décor (ombres comprises). Après ce lot : 703 appels et 1 742 objets. Aucune mesure de FPS ici : à refaire sur le PC.
- Ruines du décor (stage_set.gd) : les petites pièces (moins de 1,3 m : tambours, blocs, pierres, braseros) ne portent plus d'ombre et ne se dessinent plus au-delà de 70 m ; les moyennes (moins de 3,2 m) au-delà de 120 m ; colonnes, temples, arbres et flammes ne changent pas.
- Rochers et falaises scannés : un MultiMesh dessine toutes ses instances au même niveau de détail ; les tronçons de 400 m sont coupés en lots de 100 m (MountainZone._emit_rock_bins), pour que portée de visibilité, cadrage et niveaux de détail agissent lot par lot.
- Aucun changement de règle ni de sauvegarde. `tests/mountain_look_test.gd` vérifie aussi les lots de 100 m et les petites pièces sans ombre ni dessin au loin.

# V15.66 — Vraies falaises, beaucoup moins de brume, sillon lisible (DA)
- Retours de mARIUS en partie réelle (17/12) : « pas de falaises », « trop de brume », « creux sombre sous le rocher », « sillon invisible ».
- Falaises : les deux ressauts du versant (x ≈ 10 m et x ≈ 24 m, 10 à 12 m de haut) sont couverts d'une paroi continue de grandes faces rocheuses scannées qui se chevauchent (10 à 18 m de haut, une tous les 11 à 19 m) ; au-dessus, des aiguilles calcaires de 15 à 25 m (MountainZone.cliff_transforms, MultiMesh par tronçon ; aiguilles sans ombre portée).
- Brume : densité de la brume de distance ×0,42 et de la brume volumétrique ×0,25 (TimeOfDay.HAZE_SCALE, VOLUMETRIC_SCALE), en gardant les rapports entre zones et heures ; les chaînes peintes dans le ciel gardent leur couleur de roche et la bande claire au bout de la vallée devient une plaine lointaine.
- Creux sombre : occlusion ambiante adoucie (intensité 2,2 → 1,1, rayon 1,6 → 1,0), et le sillon frais juste derrière le rocher n'est plus un trou noir.
- Sillon : sa présence compte plus que sa profondeur ; même érodé à 40 %, il se lit en avant du rocher (fond tassé plus sombre, bourrelets de terre claire, traces de roulement, parois en pente).
- Sisyphe : exomis en laine écrue plus chaude (comme la tunique de la référence), cheveux et barbe châtains.
- Aucun changement de règle ni de sauvegarde. Test `tests/mountain_look_test.gd` en CI (parois sur les ressauts, hauteur, continuité, aiguilles, brume et occlusion réduites).

# V15.65 — Un nouveau Sisyphe : vrai corps animé, habillé en exomis (DA)
- Retour de mARIUS en partie réelle (17/12) : « le personnage est moche ». Refonte complète, pas des retouches : Sisyphe est désormais le mannequin CC0 de l'Universal Animation Library de Quaternius (assets/characters/ual, 4 Mo, 46 animations, crédits dans CREDITS.md), proportions humaines réelles et squelette de 53 os.
- Il est habillé à l'exécution à partir de ses propres sommets (scripts/sisyphus_rig.gd) : peau hâlée et poussiéreuse aux mollets, exomis de lin qui laisse l'épaule droite nue, jupe plissée ajustée au bassin et portée par les cuisses, ceinture et brassards de cuir, sandales à lanières, cheveux bouclés, barbe, nez et arcades. Aucune primitive.
- Animations choisies d'après la phase, sans toucher à main.gd : poussée (cadence calée sur la foulée), pose de poussée presque figée quand il retient le rocher, marche, course puis sprint à la redescente selon sa vitesse, attente au sommet.
- Les anciens pivots (bras, jambes, bassin, tête) restent invisibles et sont recalés sur les os : gantelets et jambières de la Forge et écharpe suivent le corps ; le mouvement de tête de push_feedback.gd passe sur l'os du cou ; le pan de l'écharpe pend sous son poids.
- Aucun changement de règle ni de sauvegarde. Test `tests/sisyphus_rig_test.gd` en CI (pièces du corps sans primitive, poussée en montée, marche à 1,2 m/s et course à 6 m/s, pivots sur les os, pieds au sol).

# V15.64 — HUD plus discret : la colonne PROGRESSION se replie, l'aide des touches s'efface
- Retour de mARIUS en partie réelle (17/12) : les panneaux sont « trop génériques et trop présents ». La grande colonne PROGRESSION de droite est repliée par défaut : un petit onglet « ◂ PROGRESSION · Tab » la remplace, marqué d'un ● quand un achat rapide est possible. Tab (ou l'onglet) l'ouvre et la replie ; l'arbre reste sur K.
- La barre d'aide des touches en bas de l'écran s'efface après 90 s de jeu (les touches restent dans le tutoriel).
- Aucun changement de règle ni de sauvegarde (l'état replié n'est pas sauvegardé). Test `tests/hud_presence_test.gd` en CI.

# V15.63 — Contrôle direct en ZQSD, caméra stable
- Retours de la partie réelle du 17/12 : la barre de cadence était « pas fun, trop répétitive », la caméra partait avec ZQSD, et l'humain s'épuisait trop vite au début.
- **Z tenu pousse** (touche physique : Z en AZERTY, W en QWERTY, ou ↑, Espace, clic). Les pas d'épaule partent seuls à chaque temps tant que Z est tenu ; la série monte et la poussée héroïque part toujours à ×10. **S (ou ↓) retient** le rocher (comme C). **Q/D (ou ←/→)** dirigent, eux aussi lus par position physique.
- Barre de cadence retirée pendant la montée (la plaque ne reste qu'au sommet final) ; Souffle de la pente retiré (tempo fixe). Le Cri de Révolte (Espace à chaque rebond de la chute) ne change pas.
- Caméra : Z/S ne la déplacent plus (l'ancien décalage montait à 12 m sans retour) ; contre le talus, elle rentre vite et ressort lentement au lieu de sauter. Redescente : plus de « presser le pas » sur Z, pas ordinaire 7,5 au lieu de 6.
- Endurance : tenir Z use moitié moins que les anciens coups en cadence. Joueur sans aucun achat simulé : 1er sommet vers 6 min 20 (89 m en 3 min avant, mesuré sur PC).
- Poussée héroïque : la recharge commence à la fin de la poussée (avec Rage, elles s'enchaînaient en rafale). Justesse du pas : le pas revient 1,5 % plus vite par rang (la fenêtre n'existe plus).
- Bugs : l'événement d'Athéna passe au-dessus du panneau Pause ; la pause au focus perdu n'arrive plus au lancement (seulement après un vrai focus et 2,5 s).
- Écran « Pendant ton absence » (absence_panel.gd, branche V15.61 du fil gameplay) fondu dans ce lot, test `absence_test.gd` en CI.
- Aucune clé de sauvegarde ajoutée ni modifiée. Tests mis à jour : cadence (touche physique W), slope_tempo, own_fall ; joueur simulé : Ennui des dieux à ~43 min.

# V15.62 — Espace n'ouvre plus l'arbre (focus des boutons)
- Bug vu en partie réelle sur PC (17/12) : après un clic sur un bouton du HUD, Espace (pousser) réactivait ce bouton et ouvrait l'arbre. Plus aucun bouton ne prend le focus clavier (`focus_mode = FOCUS_NONE`), y compris ceux créés plus tard (`node_added`).
- Aucun changement de règle ni de sauvegarde. Test `tests/space_focus_test.gd` en CI.

# V15.61 — Le Registre raconte les rancunes des dieux et les gardiens (lore)
- Fil lore, feuille de route n°1 : le Registre (I) explique enfin pourquoi chaque dieu s'acharne. Section « LES DIEUX ET LEURS RANCUNES » : les cinq Fatalités avec leur rang et la faute de Sisyphe qui les a provoquées (dénonciation, Mérope, mensonge à Hadès, retour forcé par Hermès, Thanatos enchaîné).
- Section « LES GARDIENS DU CHEMIN » : Atlas, Cerbère, la Sentinelle d'Athéna et le Gardien du Tartare, vaincus ou à quelle altitude ils attendent, avec une ligne chacun.
- Textes dans `scripts/lore.gd` (FATE_GRUDGES, GUARDIAN_LINES) ; aucun changement de règle ni de sauvegarde. `tests/lore_test.gd` vérifie qu'aucun dieu ni gardien n'est sans ligne.

# V15.60 — La chute de Sisyphe se joue de jour, ciel moins laiteux (finitions DA)
- Demande du fil « Une idée » (après V15.59) : quand les dieux sont partis, la chute que Sisyphe pousse lui-même ne tombe plus dans la nuit. Le rocher qui attend au sommet (`summit_wait`), cette chute et sa redescente baignent dans l'or de 18 h (`divine_light.day_w`, fondu en 2 s), sans nuit ni aube ; la montée suivante repart de 16 h. La nuit et l'aube restent celles des chutes voulues par les dieux.
- Ciel moins laiteux à 16 h et 18 h : la brume ne recouvre plus le ciel qu'à 20 % (`fog_sky_affect`, au lieu de 35 %), le ciel est un peu moins lumineux (énergie 0,8 et 0,86) et le halo du soleil plus serré, la brume plus légère ; le bleu monte plus bas dans le dégradé et les chaînes lointaines s'étagent plus franchement. À contre-jour, la vallée et ses chaînes ne disparaissent plus dans un aplat crème.
- Essai écarté : mettre le soleil à droite comme sur la référence plongeait le chemin dans l'ombre du flanc ; le soleil reste à gauche.
- Test : `tests/divine_light_test.gd` vérifie la chute de jour, l'or du sommet et le remplacement de l'heure bleue.

# V15.59 — La dernière chute est la sienne : la fin se joue
Idée du fil « Une idée », validée par le superviseur design. Jusqu'ici, la fin du jeu n'était qu'un bandeau au moment où l'on brisait le dernier rang dans le menu ; ensuite, rien ne changeait, et le sommet suivant disait encore « LES DIEUX FONT CHOIR LE ROCHER ».
- Briser la dernière Fatalité ne termine plus rien d'un coup : « Les dieux se détournent. Personne ne fera plus choir le rocher. Monte. »
- Au sommet suivant, le rocher vacille et **reste** : personne ne le pousse. Rien ne bouge pendant l'attente (pas d'endurance dépensée, pas d'éboulis, pas de sommet compté), et l'absence ne le fait jamais tomber à la place du joueur. La jauge de cadence n'a plus qu'une fenêtre dorée : « ESPACE — pousse-le toi-même ». Au bout de 20 s, un rappel discret.
- Un coup d'Espace : Sisyphe pousse lui-même le rocher dans la pente. Bandeau « LE ROCHER EST À LUI », le chœur de la chute parfaite monte, une ligne de Chronique. Le Chant XVII « Le rocher est à lui » n'est plus gravé par les 25 rangs brisés mais par cette chute, et vient donc après elle.
- Partie libre ensuite : à chaque sommet, le rocher attend le coup du joueur (« SOMMET N°n — SISYPHE LAISSE ROULER LE ROCHER »). La Foi, l'arbre et la Forge continuent normalement. La Révolte n'est plus annoncée comme une monnaie (Chronique, bandeau de chute parfaite, panneau des Fatalités) ; elle reste comptée. Les stèles annoncent « TU TE PROMETS » au lieu de « LES DIEUX PROPOSENT ».
- Variable `player_fall` (vraie de la chute poussée par Sisyphe jusqu'à la fin de la redescente) pour une chute de jour côté lumière.
- Sauvegarde : clé optionnelle `own_fall`. Une partie déjà terminée (gods_bored) sans cette clé voit la scène à son prochain sommet.
- Joueur simulé (Godot 4.8, rythme parfait) : Ennui des dieux à 2 734 s (inchangé), chute poussée par Sisyphe au sommet suivant (+1 sommet), puis 3 sommets en partie libre sans blocage.
- Nouveau test `tests/own_fall_test.gd` en CI ; `legacy_saves_test` charge aussi une partie terminée sans `own_fall` ; `lore_test` vérifie que le dernier Chant attend la dernière chute.

# V15.58 — Rocher arrondi, bord du chemin irrégulier, pierres et feux des zones hautes (finitions DA)
- Le rocher de Sisyphe n'est plus un icosaèdre de 320 facettes (boule à facettes, texture étirée sur les grands pans) : nouveau `scripts/boulder_mesh.gd`, sphère géodésique de 5 120 triangles bosselée par un bruit à trois échelles (masses, bosses, fissures) et taillée par quelques pans usés, normales lissées. Photo en triplanaire objet à grain plus fin (×0,5). Collision inchangée.
- Bord du chemin : pierres à demi enterrées à cheval sur le bord, tous les 2,5 à 6 m, et touffes d'herbe qui débordent un peu sur la terre battue. Dans `shaders/path_ground.gdshader`, la terre se fond dans la poussière du talus selon un bruit le long du chemin (`edge_color` = poussière de la zone) : plus de ligne droite nette. Le rocher dirigé (|x| ≤ 2,5 m) ne touche pas ces pierres.
- Pierres et feux des zones hautes : murets, temples et blocs n'ont plus de teintes verte, violette ou bleue, mais un calcaire brun, cendré ou marbre selon la zone. Les flammes des braseros restent chaudes partout (elles étaient vertes dans les Bois de l'Oubli et bleues au Seuil des Dieux).
- La poussière des pas est éclairée comme le chemin : non éclairée, elle faisait une boule blanche au pied de Sisyphe.

# V15.57 — Premiers pas : le tutoriel des trois verbes
- Le tutoriel ne liste plus tous les systèmes d'un coup : il présente trois verbes. POUSSER : ESPACE en rythme, le tempo suit la pente (Souffle de la pente), série et poussée héroïque. DIRIGER : Q/D, éboulis, offrandes, ornière qui porte le rocher. RÉPONDRE : Cri de Révolte à chaque rebond, stèles des vœux en redescendant, le centre valant aucun vœu.
- Le reste (caler, Foi, arbre et Forge, Révolte, Registre) est présenté comme « se dévoile en jouant », avec des rappels en contexte : objectif de la chute et de la redescente (V15.53), bandeau des stèles, aide du Cri au premier sommet.
- L'ancien texte parlait encore de prononcer un vœu « au pied » : ce n'est plus le cas depuis les stèles.

# V15.56 — Le Souffle de la pente : la cadence suit le terrain
Idée du fil « Une idée », validée par le superviseur design (le « tempo selon la pente » prévu en V15.35 n'avait jamais été livré). Jusqu'ici, la fenêtre du coup parfait restait la même (0,5 à 0,95 s) sur toute la montagne ; replats, pentes et raidillons ne se sentaient que par une force invisible.
- Le centre du temps parfait suit le tronçon du rocher : **replat** = pas vifs (fenêtre 0,35 à 0,75 s), **pente** = le rythme d'origine (0,5 à 0,95 s), **raidillon** = coups lents et lourds (0,8 à 1,3 s). La fenêtre dorée ne descend jamais sous 0,4 s de large ; Justesse du pas l'élargit toujours de chaque côté.
- Le coup d'épaule s'étire avec le pas (0,32 s sur un replat, 0,61 s sur un raidillon) : la force moyenne et la dépense d'endurance par seconde restent celles d'aujourd'hui sur chaque tronçon (écart < 1 %, vérifié par le test).
- En rythme, le tempo glisse vers celui du nouveau tronçon en deux coups, sans casser la série ; le premier coup après le changement compte aussi s'il tombe dans l'ancienne fenêtre. Sans série, il s'applique tout de suite.
- Repère sur la jauge au changement de tronçon : « ▲ RAIDILLON — coups lents et lourds », « ▬ REPLAT — pas vifs », « ◢ PENTE ». La jauge élargit ou resserre sa fenêtre dorée, et le tambour du sound design, calé sur `cadence_window_opened`, change de tempo avec elle.
- Caler (C) sur un raidillon reste possible entre deux coups lents.
- Joueur simulé (rythme parfait, partie neuve, Godot 4.8) : Ennui des dieux à 2 734 s contre 2 684 s avant (+2 %), 5e sommet à 422 s contre 392 s, 20e à 2 219 s contre 2 166 s ; Révolte finale 2 102 contre 2 119. Le début est un peu plus lent (les raidillons laissent plus de temps entre deux coups).
- Nouveau test `tests/slope_tempo_test.gd`, lancé en CI. Sauvegardes inchangées (aucune clé ajoutée).

# V15.55 — Chants de Corinthe (lore)
- Demande de mARIUS : un agent lore, en accord avec les superviseurs. Bible : https://claude.ai/artifact/EtigFBSSBrjM7KvpD6YNbr
- Nouveau `scripts/lore.gd` : 17 Chants courts qui racontent le mythe (la dénonciation de Zeus, Thanatos enchaîné, Mérope, Hadès dupé, le retour par Hermès), débloqués par des mesures existantes (record, sommets, rangs de Fatalité brisés, gardiens, Cris, vœux tenus). Aucun bonus, aucune ressource.
- Affichage aux moments calmes (superviseur design) : après la dernière paire de stèles de la redescente s'il reste ≥ 3 s, sinon à l'aube avant le premier coup ; un Chant par cycle ; jamais pendant la chute ni la poussée. Avant le premier sommet : pendant une pause de poussée ou l'épuisement, hors tutoriel et événement. Cartouche dédié dans `hud_reveal.gd` (`show_chant`), `show_banner` inchangé.
- Registre : section « CHANTS DE CORINTHE » avec tous les Chants gravés.
- Sauvegarde : clés optionnelles `chants` et `chants_pending` dans `rites` ; une partie ancienne reçoit en silence les Chants déjà mérités (une ligne de Chronique).
- Lignes de zone de la Chronique et descriptions des zones alignées sur les vraies zones (Sentier des Exilés, Bois de l'Oubli, Marches de Cendre, Seuil des Dieux).
- Test `tests/lore_test.gd` en CI.

# V15.54 — L'heure suit la montée en cours (DA « Une journée d'Hellade »)
- La DA dit : « après-midi doré en bas, crépuscule au sommet, nuit pendant la chute, aube au recommencement ». Jusqu'ici l'heure suivait le record (500 m par heure) : dès le premier sommet (600 m), chaque nouvelle montée partait déjà à 18 h, et après le troisième (1 600 m) tout le reste de la partie se jouait à l'heure bleue.
- Désormais chaque montée traverse la journée : 16 h au pied, 18 h, coucher, heure bleue sur le dernier quart avant le sommet (`TimeOfDay.position_for_climb`, fondu sur 8 % de la montée entre deux heures). Pendant la chute et la redescente l'heure reste figée sous la nuit puis l'aube, et la reprise repart de 16 h.
- Exception notée à la table de la DA : le décor (biome, palette, végétation) suit toujours le record, et son coût de reconstruction ne tombe donc pas trois fois par montée. On monte dans le Bois de l'Oubli à 16 h, puis au coucher, au fil des montées. Les effets de biome et les événements de zone ne changent pas.
- L'ambiance sonore, qui lit la même heure, suit la montée elle aussi. Test : `tests/divine_light_test.gd` vérifie l'heure bleue près du sommet, le retour à 16 h à la reprise malgré le record, et la courbe de l'heure.

# V15.53 — Robustesse des anciennes sauvegardes, objectifs des trois verbes
- Nouveau test `tests/legacy_saves_test.gd` (lancé en CI) : trois vraies sauvegardes écrites par V15.25, V15.32 et V15.42 (`tests/fixtures/`) se chargent sur la version actuelle, passent toutes les migrations (savoir fondu en Foi, nœuds fusionnés remboursés et rachetés, mains → Coup juste, variantes d'outils, clés optionnelles absentes), jouent 3 s, puis se resauvegardent et se rechargent à l'identique (aucune seconde conversion).
- Ligne d'objectif : « Pousse le rocher : ESPACE en rythme… » au départ, « ESPACE à chaque rebond (Cri de Révolte) » pendant la chute, « touche une stèle (Q/D) pour un vœu, le centre pour aucun » pendant la redescente.
- Parole donnée : texte mis à jour (deuxième paire de stèles).
- Joueur simulé (80 % de cris) sur V15.51 : aucun mur de progression (sommets toutes les 50 à 200 s, gardiens tous battus avant 11 min), plafond de 120 km au 22e sommet (40 min), Ennui des dieux à 45 min.

# V15.52 — Les zones hautes dans la palette (finitions DA « Une journée d'Hellade »)
- Captures des quatre zones : au-delà de 500 m le chemin devenait vert-gris (teinte tirée de l'ancienne couleur de biome), l'écran du coucher était noyé d'orange et l'heure bleue sous un voile laiteux. Les règles de la DA (terre du chemin #8A6A4A, saturation sous 45 %, aucune dominante plein écran) valent maintenant à toutes les altitudes.
- Chemin : une teinte par zone (`MountainZone.PATH_TINTS`) : terre ocre, terre brune des bois, cendre sur la terre, poussière de marbre.
- Bois de l'Oubli : herbes olive-or au lieu de vert. Marches de Cendre : calcaire brûlé et cendre au lieu du basalte noir, braises discrètes dans les fissures au lieu de veines de lave. Seuil des Dieux : marbre et calcaire pâles, un peu de givre au lieu de la neige, herbes sèches.
- Lumière : brume du coucher gris-violet plus légère (l'orange reste au soleil et au ciel bas), heure bleue avec un zénith plus profond et moins de brume.

# V15.51 — Stèles des vœux en calcaire gravé (finitions DA « Une journée d'Hellade »)
- Demande du superviseur design : les stèles n'étaient que des prismes blancs lisses, sans trace du dieu. Elles prennent la pierre calcaire photo des marches antiques (texture et relief en triplanaire, même teinte f5ecdf).
- Sur la face tournée vers le joueur qui redescend, le signe du dieu et son nom grec sont gravés et dorés : ϟ ΖΕΥΣ (Fardeau), ☾ ΑΙΔΗΣ (Silence), ⚖ ΗΡΑ (Sueur), ☀ ΑΠΟΛΛΩΝ (Augure), ◆ ΓΑΙΑ (Pierre), ☿ ΕΡΜΗΣ (Hâte), ⚔ ΑΡΗΣ (Orgueil). On reconnaît le vœu de loin, avant de lire son libellé.

# V15.50 — Stèles lisibles
- Au-dessus de chaque stèle des vœux : seulement le nom du vœu et une ligne courte (4 à 6 mots). Le détail reste dans le bandeau d'annonce et le Registre.
- Les libellés de la deuxième paire de stèles (Parole donnée) restent cachés tant que la première paire n'est pas dépassée : plus de superposition.

# V15.49 — Nuit lisible et crêtes au bord du chemin (finitions DA « Une journée d'Hellade »)
- Demande du superviseur design : ce qui se joue reste lisible sous la lune et dans la brume de l'aube. Les éclats de la redescente gardent un halo doré (plus fort pour les éclats du Cri, `shaders/night_halo.gdshader`, sans brume). Chaque Stèle des vœux reçoit une lampe votive dorée la nuit : la pierre et son nom se voient de loin. L'anneau du Cri était déjà additif et sans ombrage.
- Côté montagne, le premier ressaut de falaise se rapproche du chemin (x ≈ 10 m au lieu de 13 m) et une rangée d'affleurements calcaires à demi enterrés (x 6 à 8 m) casse la grande pente herbeuse, comme les rochers qui bordent le sentier sur l'image de référence.
# V15.48 — Flammes vivantes (finitions DA « Une journée d'Hellade »)
- Nouveau `shaders/flame.gdshader` et `RuinsKit.flame()` : carte additive tournée vers la caméra autour de l'axe vertical, découpée en goutte par un bruit qui monte. Cœur or pâle, bord orangé, la flamme ondule et ne se répète pas d'un feu à l'autre.
- L'autel des fidèles perd sa goutte pleine (un cône jaune opaque) pour une vraie flamme ; `main.gd` en règle toujours la taille par le nœud « Flame ».
- Les braseros du chemin reçoivent la même flamme ; leurs particules deviennent de fines étincelles.
# V15.47 — Langage des dieux, nuit de la chute, aube de la reprise (DA « Une journée d'Hellade », lot 9)
Nouveau `scripts/divine_light.gd`, nœud enfant de main. Les dieux parlent par la lumière ; chaque intervention se reconnaît sans lire de texte.
- La chute tombe dans la nuit : plus de soleil, une lune froide et basse, des étoiles. Le rocher reçoit seul un rai de lune (projecteur froid qui le suit). La redescente avance vers l'aube ; la reprise part d'une aube rose et or (soleil à 5°, #FFB98A, brume basse) qui rend la main à l'heure de la zone entre 6 et 110 m. Nouvelles clés `TimeOfDay.NIGHT`, `TimeOfDay.DAWN` et `TimeOfDay.blend()`.
- Éclair froid (#C9D4FF) quand les dieux font choir le rocher au sommet : éclair tracé par déplacement du point milieu, ciel et ambiance qui blanchissent, voile froid à l'écran. Briser une Fatalité fait tomber un éclair dans la vallée (nouveau signal `fate_broken(god, rank)` de main).
- Rayon d'or (#F2C14E) quand une offrande est prise : cône de lumière additif (`shaders/divine_ray.gdshader`), soleil qui appuie un instant.
- Nuage sur le soleil tant qu'un événement divin est ouvert ou qu'un gardien barre la route.
- Le ciel se calme à mesure que les Fatalités tombent (moins de voiles, halo plus doux). Quand les dieux se sont lassés, plus d'éclair au sommet : la nuit vient seule.
- Signal `divine_sign(kind)` (« lightning », « sky_lightning », « ray ») pour le son.
- Rocher : les triangles tournaient dans le mauvais sens pour Godot. On voyait l'intérieur de la moitié arrière, éclairée à contre-jour, d'où un rocher sombre sous toute lumière venue de la caméra (rai de lune, rayon d'or). Corrigé. La face vue est maintenant à l'ombre du soleil de la vallée : une lumière propre légère (émission 0,14 prise sur la texture, baissée la nuit) et un reflet chaud du chemin (`RockBounce`) gardent le calcaire clair de la référence, en Forward+ comme en Compatibility.
- Ciel : la nuit, le liseré de lune des chaînes lointaines reste discret (il dessinait un trait clair sur toutes les crêtes).
- Nouveau test `tests/divine_light_test.gd`, lancé en CI. Aucune donnée de sauvegarde touchée.
# V15.46 — Les Stèles des vœux, et rien de perdu pour les anciennes parties
- Stèles des vœux (`scripts/vow_steles.gd`) : à la redescente, les vœux offerts se dressent au bord du chemin, par paires (la première vers 50 % de la redescente, la seconde vers 70 % avec Parole donnée). Toucher une stèle (Q/D, zone d'environ 0,8 m) prononce son vœu ; le centre reste libre et vaut « aucun vœu » (c'est là que tombent les éclats du Cri). Bandeau d'annonce au début de la redescente, stèle choisie qui s'illumine. Le panneau au pied reste en repli si la redescente est trop courte ou si la partie est chargée en pleine redescente.
- Poussée active des sauvegardes d'avant V15.45 : mesurée sur une fin de partie simulée V15.42 (20 s de poussée parfaite au pied), elle perdait 21 % avec la Forge par verbes (+12 %/palier des mains, levier plus fort). Les mains forgées deviennent deux rangs gratuits de Coup juste par palier, et le Pieu de Prométhée rend sa force à la poussée héroïque (+0,25 par palier, recharge −8 %). Même mesure après correction : 7 812 m contre 7 650 m en V15.42.
- Colère des damnés ramenée à +5 % par rang (×1,3 → ×1,45).
- Joueur simulé (`playtest_bot.gd`) : journalise l'Ennui des dieux (`GODS_BORED`) et touche la première stèle à chaque redescente.
- Nouveau test `tests/vow_steles_test.gd`, lancé en CI.

# V15.45 — Trois verbes : l'arbre et la Forge changent des gestes
L'arbre se lit désormais par verbe, et la Forge ne donne plus de pourcentages : chaque outil se forge dans l'une de deux variantes qui changent un geste.
- I — Le Corps = la cadence. Nouveaux nœuds : Justesse du pas (fenêtre du coup parfait +0,03 s par rang), Coup juste (+6 % de poussée par coup parfait et par rang), Souffle du rythme (série jusqu'à ×11 puis ×12).
- II — La Volonté = la Foi et la Révolte. Nouveaux : Clameur (fenêtre du Cri de Révolte +0,02 s), Colère des damnés (part de Révolte du Cri : ×1,3 → ×1,6), Parole donnée (un 4e vœu proposé au pied).
- III — L'Ingéniosité = le chemin. Les six nœuds de « force automatique » (Méthode, Taille de pierre, Aides mécaniques, Ruse, Treuil de fortune, Contrepoids) sont fusionnés en deux : Atelier des Fidèles (Foi, +0,3 force automatique et +4 %) et Treuil et contrepoids (éclats, +0,6). Nouveaux : Ornière large (le sillon porte 0,2 m plus loin), Guetteur du chemin (éboulis 8 % moins fréquents).
- Forge, deux variantes par outil : Mains — Gantelets de bronze (un coup parfait juste avant un éboulis le brise) ou Gants lestés (série plus haute) ; Pieds — Grèves d'appui (pas de recul juste après un coup) ou Sandales ailées (éclats ramassés de plus loin) ; Levier — Pieu de Prométhée (héroïque plus longue) ou Levier de chêne (héroïque dès ×9 puis ×8) ; Harnais — Joug d'épaule (poussée tenue plus forte) ou Corde de halage (+0,25 force automatique). La variante du dernier palier forgé vaut pour tout l'outil.
- Sauvegardes : `upgrade_levels` et `tools` restent lues. Les rangs des six nœuds fusionnés sont remboursés intégralement (Foi et éclats payés) ; ce remboursement rachète aussitôt les deux nœuds fusionnés, le reste est rendu, avec un bandeau unique « L'ARBRE A CHANGÉ ». Un outil existant garde son palier et reçoit la variante la plus proche (mains → Gants lestés, pieds → Grèves, levier → Pieu, harnais → Corde de halage). Nouvelle clé optionnelle `tool_variants`.
- Joueur simulé : une sauvegarde de fin de partie V15.42 (40 min) convertie garde 93 % de sa force automatique (51,1 contre 54,9). Partie neuve de 40 min : 19 sommets comme avant, Révolte 1 514 contre 1 144 (Colère des damnés), Héra brisée en entier plus tôt.
- Ce qui ne revient pas : les anciens +12 % de force active des mains, −15 % de recul des pieds et −5/−6 % d'endurance par palier.
- Nouveau test `tests/tree_verbs_test.gd` (conversion d'une sauvegarde ancienne), lancé en CI.

# V15.44 — Repli Compatibility recalé sur Forward+ en Godot 4.8
- Depuis le passage à Godot 4.8, le rendu Compatibility (repli OpenGL, cartes sans Vulkan) sortait nettement plus clair et délavé que Forward+ : en zone 0, luminance moyenne 200 contre 169 et saturation 0,38 contre 0,48 (rendus logiciels comparés à réglages égaux).
- `TimeOfDay.renderer_exposure_scale()` : exposition ×0,62 en Compatibility, ×1 en Forward+. Zone 0 après correction : 165 et 0,52, proche de Forward+. La zone 2 reste un peu plus sombre en Compatibility, qui n'a pas de brume volumétrique.
# V15.43 — Interface à figures noires (DA « Une journée d'Hellade », lot 8)
Nouveau `scripts/hellade_ui.gd` : tout le thème du HUD, comme un vase attique. `main.gd` n'appelle plus que `HelladeUI.build_theme()`, `HelladeUI.button_style()` et `HelladeUI.skin()`.
- Panneaux en encre chaude translucide (#1E1712 à 80 %), liseré bronze de 1 px, angles presque vifs. Plus d'ombre portée ni de fond bleuté. Les grandes fenêtres (tutoriel, arbre, Registre, Chroniques, événements) passent en encre dense, pour qu'on ne lise plus le HUD au travers.
- Polices OFL : Cinzel pour les titres, Source Sans 3 pour le texte (`assets/fonts/`, licences jointes et créditées). Texte couleur lin, accents terre cuite et or divin.
- Titres de panneau en Cinzel doré, posés sur une frise de méandres générée (clé grecque de 11 × 10 px, répétée sur la largeur). Séparateur `HSeparator` à la même frise. Le panneau de gauche reçoit son titre « SISYPHE » ; `stats_text()` commence donc à la ligne Distance.
- Messages des dieux sur un bandeau : bandeau du HUD (`show_banner`), bandeau des gardiens et « CHUTE PARFAITE » en Cinzel or, sur une bande d'encre bordée d'or. Objectif sur une plaque d'encre. La jauge de cadence repose sur une plaque (fond encre, aiguille lin). Plus de texte nu sur la 3D, sauf les chiffres de Foi.
- Chiffres de Foi : plus petits (15/18 px), or #F2C14E avec un liseré d'encre, partis en 0,9 s au lieu de 1,2 s.
- Les nœuds ajoutés plus tard (arbre, achats reconstruits, événements) sont habillés à leur arrivée. Aucune donnée de sauvegarde touchée.
# V15.42 — Le Cri de Révolte : la chute devient un moment joué
Nouveau `scripts/revolt_cry.gd`, nœud enfant de main. Pendant la dégringolade, chaque rebond est un temps : ESPACE (ou clic) à l'impact, fenêtre ±0,12 s.
- Rebonds espacés en distance (z ∝ r²) : les temps se resserrent en bas de pente ; au plus 8 temps, jamais moins de 0,35 s entre deux. Le dernier temps est l'impact au pied. La chute garde exactement sa durée.
- Chaque cri réussi : anneau doré au sol au point d'impact, part de la Révolte du sommet (série parfaite ×1,3 au plus, +1 minimum). Un cri manqué ne coûte rien ; un appui dans les 0,2 s avant une fenêtre compte comme manqué (marteler ne marche pas).
- Chaque cri réussi laisse un éclat de Révolte doré (valeur ×2) à la redescente, au même x et dans le même ordre, projeté sur le segment redescendu ; il remplace l'éclat ordinaire le plus proche. Le total d'éclats ne baisse jamais.
- Au premier sommet, ligne d'aide « Réponds aux dieux : ESPACE à chaque rebond » ; compteur « CRIS : n / N » pendant la chute ; bandeau « CHUTE PARFAITE ».
- Signal `revolt_cry(index, success)` pour le son. Exploits « Chute parfaite » et « La montagne t'entend » (50 cris). Ligne au Registre.
- Sauvegarde : clé optionnelle `cry` (cris, chutes parfaites, meilleur cri). Une sauvegarde sans clé repart à zéro sans rien perdre.
- Joueur simulé 40 min (`playtest_bot.gd -- 2400 <taux>`) : Révolte totale 964 sans cri, 1 144 à 80 % de réussite (+19 %), 1 348 à 100 % ; 19-20 sommets dans les trois cas.
- Nouveau test `tests/revolt_cry_test.gd`, lancé en CI.
# V15.41 — Sound design : le Cri de révolte
- Branché sur le signal `revolt_cry(index, success)` du Cri (le son reste muet tant que le jeu n'émet pas ce signal).
- Chaque cri réussi : un « HA ! » de quelques hommes, un peu plus aigu et plus fort à chaque temps, avec un coup de tambour. Un cri manqué n'ajoute rien : le rebond sourd de la chute suffit.
- Chute parfaite (au moins un cri, aucun manqué) : un chœur tenu (ré-la-ré-fa♯) monte à la fin de la chute.
- Deux échantillons de voix synthétisés (formants, `tools/generate_sound_design.py`) : `revolt_cry.ogg`, `chorus_swell.ogg` (49 Ko).
- Sauvegardes inchangées.

# V15.40 — Passage à Godot 4.8, sauvegarde qui ne se perd plus d'une version à l'autre
Demande de mARIUS : le jeu passe de Godot 4.4.1 à Godot 4.8 (la version installée sur son PC).
- `project.godot` déclare Godot 4.8 (Forward+). Aucun script ni shader n'a eu besoin de changer : import, scène principale et les 14 tests passent en 4.8 sans erreur.
- Textures réimportées : Godot 4.8 ajoute des réglages par défaut dans les fichiers `.import` (aucun changement de rendu voulu).
- CI : les deux workflows téléchargent le binaire officiel Godot 4.8 (et ses modèles d'export Windows) depuis godotengine/godot-builds, au lieu de l'image Docker godot-ci 4.4.1 (fini aussi les échecs 429 de Docker Hub).
- **Correctif important des sauvegardes** : jusqu'ici, le dossier de sauvegarde portait le numéro de version (`%APPDATA%\Godot\app_userdata\Sisyphus - An Incremental Myth (V15.xx)\`), donc chaque nouvelle version repartait d'une partie vide. La sauvegarde vit désormais dans un dossier fixe, `%APPDATA%\Sisyphus\`. Au premier lancement sans sauvegarde, le jeu reprend automatiquement la plus récente trouvée dans les anciens dossiers versionnés (`scripts/save_migration.gd`). C'est une copie : les anciens dossiers ne sont ni modifiés ni effacés. Nouveau test `tests/save_migration_test.gd` en CI.
- Format de sauvegarde inchangé (même JSON) ; le test d'aller-retour passe en 4.8.
- Pour ouvrir le projet : Godot 4.8. Ne plus l'ouvrir dans 4.4.1 (l'éditeur réécrirait les `.import`).

# V15.39 — Sound design : la journée d'Hellade s'entend
Nouveau `scripts/sound_design.gd`, nœud enfant de main (une seule ligne ajoutée dans main.gd). Il lit l'état du jeu sans rien modifier, et écoute les signaux de la V15.36 et de la V15.37.
- Bus audio créés au lancement : SFX (les sons de poussée et d'interface existants y passent, volume inchangé), Ambiance, Musique (réverbe, et passe-bas en pause).
- Ambiance qui suit l'heure de la DA : cigales et oiseaux à 16 h, brise du soir, grillons au coucher, vent froid des cimes à l'heure bleue. La chute et la redescente sont la nuit (vent, grillons, chouette). Au pied, l'aube revient : oiseaux et motif de lyre qui monte.
- Musique générative par zone (lyre pincée, bourdon d'aulos à deux tuyaux), un mode grec par heure : ré dorien, la éolien, mi phrygien, ré lydien. Phrases de 8 temps avec silences. Elle se tait pendant la chute et revient doucement à la redescente.
- Métronome de la cadence : le tambour sur cadre frappe SUR le prochain temps parfait (planifié par `cadence_window_opened`), la lyre se cale dessus. À partir de ×5 le tambour double, à ×10 l'aulos chante.
- Événements : éboulis heurté (choc de pierre et accord qui trébuche), offrandes (un geste par dieu : Zeus frappe, Athéna chante, Hermès file, Perséphone descend), sommet atteint (accord, tambour, aulos), rebonds de la chute (coups sourds de plus en plus forts).
- Sillon (V15.37, signal `furrow_depth`) : dans l'ornière, le bourdon se pose et s'épaissit (jusqu'à +80 %), une quinte marque l'entrée, une note plus sombre la sortie.
- Le réglage de volume existant (4 crans) règle aussi l'ambiance et la musique ; le cran 0 coupe tout.
- 20 échantillons OGG (1,3 Mo) synthétisés par `tools/generate_sound_design.py` (graine fixe, aucun son tiers, donc CC0). Ambiances en boucles sans raccord.
- Nouveau test `tests/sound_design_test.gd`, lancé en CI. Sans affichage (CI), aucun son n'est lancé, la logique reste testée.
- Sauvegardes inchangées (aucune nouvelle clé).
# V15.38 — Bois et bronze (DA « Une journée d'Hellade », lot 6)
- Constructions refaites sans aucune primitive : cale en coin de chêne taillé, frettée de bronze, entre deux piquets à bagues de bronze reliés par une corde ; marches en dalles de calcaire tenues par des bordures de bois ; autel des Fidèles à degrés avec vasque de bronze et flamme qui grandit avec le remplissage ; treuil de réserve à cabestan (chevalets en A sur semelles, tambour de bois cerclé de bronze, corde enroulée qui descend vers un anneau scellé, manivelle de bronze) et tas d'éclats de pierre quand la réserve est pleine.
- Matériaux partagés : chêne grisé (fil étiré le long des pièces), bronze métallique, chanvre, calcaire.
- Effets de jeu et sauvegardes inchangés.

# V15.37 — Le Sillon : la mémoire du chemin devient une trace à suivre
- Nouveau `scripts/furrow.gd`. Chaque montée creuse une ornière, par tranches de 10 m. Sous le record, la remontée accélère seulement dans le sillon : multiplicateur = 1 + 2 × profondeur × proximité. La proximité vaut 1 jusqu'à 0,75 m d'écart latéral, puis tombe à 0 à 1,5 m. Hors du sillon, ×1. Dans le sillon, un recentrage doux guide le rocher. Si tu diriges, tu en sors : vers le bord du ravin ou vers une offrande.
- Creusement : sous le record, chaque passage approfondit la tranche de 0,2 (jusqu'à 1) et la rapproche de la trajectoire du rocher. Au-delà du record, le rocher trace une ornière neuve (profondeur 0,8).
- Hermès (L'Oubli) : à chaque chute, le sillon perd 0,25 de profondeur, jamais sous 40 %. Chaque rang brisé réduit cet effacement d'un cinquième. Brisée, le sillon ne s'efface plus. Cela remplace la mémoire ×2 de la V15.35. La Rampe des Titans garde 8 % de fond en plus par rang.
- Rendu : texture RG8 de 256 tranches (fenêtre glissante) transmise au terrain par `MountainZone.set_rut_map`, rafraîchie au plus 4 fois par seconde.
- Signal pour le son : `furrow_depth(depth)` à chaque tranche franchie sous le record.
- Sauvegarde : clé optionnelle `furrow` (deux tableaux d'octets en base64, plafonnés au record et à 12 000 tranches). Sans cette clé, le sillon est centré, à pleine profondeur jusqu'au record : une ancienne partie garde sa mémoire ×3.
- Nouveau test `tests/furrow_test.gd`, lancé en CI : creusement, proximité, effacement, aller-retour avec et sans clé, borne de taille. Joueur simulé, 40 min : 19 sommets ; meilleure allure de remontée 622 m/s (825 m/s avant le Sillon, car le sillon s'efface tant qu'Hermès n'est pas brisé).

# V15.36 — Deux verbes : pousser et diriger. Savoir fondu, dons des dieux sur le chemin, héroïque à la série ×10
Suite de la review d'ensemble : moins de systèmes, plus de jeu.
- **Savoir fondu dans la Foi.** Le savoir d'une ancienne sauvegarde devient de la Foi au chargement (×5 ; la clé `knowledge` reste lue). Tout savoir reçu ensuite (événements, serments) devient aussitôt de la Foi, et sa production (Chroniqueur, événements) s'ajoute à la Foi sans pousser. Les échanges « Foi → savoir » et « savoir → éclats » disparaissent. Les Aides mécaniques se paient en Foi. Les textes des événements, des serments et du résumé hors ligne ne parlent plus de savoir.
- **Les offrandes portent les dons des dieux.** Les défis abstraits des présages sont retirés. Chaque amphore ramassée sur le chemin donne le don d'un dieu tiré au sort : Zeus (force ×1,6, 20 s), Athéna (Foi ×3, 25 s), Hermès (endurance inépuisable, 20 s) ou Perséphone (éclats), plus 20 % d'endurance. Le Vœu d'augure double les offrandes. Les exploits « présages » comptent les dons reçus.
- **Poussée héroïque à la série ×10.** Elle n'a plus de touche (MAJ) ni de bouton : atteindre la série ×10 la déclenche, gratuitement, et le rocher traverse alors les éboulis. Rage contre les dieux, Colère de Prométhée et le Levier gardent leurs effets sur cette poussée (textes mis à jour).
- **Bord du ravin.** Côté vallée (à gauche), au-delà de x = −0,8, chaque mètre rapporte jusqu'à ×1,5 de Foi, mais les objets tombent jusqu'à 45 % plus souvent. Le centre est sûr. Affiché sous la jauge.
- **Signaux pour le son** (aucune logique audio dans main.gd) : `cadence_beat(grade, streak)`, `cadence_window_opened(seconds_until_center)`, `hazard_hit`, `offering_taken(god)`, `summit_reached(summit_index, height_m)`, `fall_bounce(index, time)`.
- Tutoriel réécrit autour des deux verbes. Tests mis à jour (sauvegarde : savoir fondu ; HUD : plus de bouton héroïque ; direction : don des dieux).
- Joueur simulé, 40 min : 20 sommets, 136 offrandes, 170 esquives. Sauvegardes : aucune clé retirée.

# V15.35 — Cohérence : un seul recommencement, la Révolte partout, Hermès et Thanatos qui comptent
Review d'ensemble (avec les fils de supervision), correctifs sans risque :
- Le bouton « Offrande — tout recommencer » n'est plus proposé. Il effaçait l'arbre, les outils, les constructions et la Foi pour une Faveur divine qui ne s'achetait plus nulle part. Le cycle sommet / chute est la seule remise à zéro. La fonction et les clés de sauvegarde restent en place.
- Les gardiens vaincus rapportent de la Révolte, autant qu'un sommet à leur hauteur (10, 15, 18, 21), au lieu de Faveurs divines. Les épreuves de la montagne rapportent 2 Révolte par ancienne faveur. Les choix d'événements qui donnaient des faveurs donnent autant de Révolte (textes corrigés). Le panneau de l'arbre affiche « Révolte disponible ».
- Hermès (L'Oubli) avait un effet seulement au prestige retiré. Sa malédiction voile désormais la mémoire du chemin : la remontée sous le record va ×2 au lieu de ×3, et chaque rang brisé rend +0,2. La Mémoire du rocher (arbre) et l'Obole de Charon (amulette) augmentent la Foi des mètres regagnés (de 50 % jusqu'à 90 %).
- Thanatos (La Chute) : le rocher s'arrête 6 % du record plus haut par rang, au lieu de 150 m fixes, soit 30 % du record quand elle est brisée.
- Joueur simulé, 40 min : 20 sommets (19 avant), Révolte totale 1 064 (821 avant).
- Sauvegardes inchangées (divine_favor et les anciennes clés sont toujours lues).
# V15.34 — Prairie sèche, sentier jouable, Sillon prêt (DA « Une journée d'Hellade », lot 5)
- L'herbe pousse en touffes groupées et évasées (lisibles vue de haut), serrées le long du sentier ; une touffe sur trois est vert olive, les autres dorées. Les talus jusqu'à 45° restent couverts de terre et d'herbe sèche : la roche nue ne commence qu'au-dessus (avant : dès 35°, d'où des talus « sable »).
- Oliviers gris-vert argenté, buissons (lentisques) vert sombre en bosquets de 2 à 4.
- Sentier visible élargi à 7,8 m (PATH_EDGE 3,9) pour diriger le rocher à Q/D ; stage_set.gd lit la constante de MountainZone. Plus de dalles plates sur la terre battue.
- Éboulis et offrandes (V15.33) plus lisibles : ombre de contact sous chacun, liseré chaud sur les pierres d'éboulis, bord clair sur l'amphore.
- Nouveau shader du sentier `shaders/path_ground.gdshader` avec le « Sillon » : MountainZone.set_rut_map(texture RG8 256×1, origin_m, lane_max) assombrit et polit une bande d'environ 1,5 m, avec un léger creux visuel. Neutre tant que le gameplay ne fournit pas la texture.
- Roches scannées : même luminosité en Forward+ et en Compatibility (elles sortaient blanches en Compatibility).
- Sauvegardes inchangées.

# V15.33 — Diriger le rocher : éboulis à éviter, offrandes à ramasser
Idée de mARIUS : pouvoir diriger Sisyphe rendrait la poussée plus active. On joue désormais à deux mains : le rythme (ESPACE) et la trajectoire (Q/D).
- Pendant la montée, Q/D (ou A, ←/→) déplacent le rocher sur le sentier ; Sisyphe suit et se tourne. La bande est dérivée de `MountainZone.PATH_EDGE` (le rocher reste entier sur la terre si le sentier s'élargit). Q/D ne déplacent plus la caméra en montée (Z/S oui) ; à la redescente, rien ne change.
- Nouveau `scripts/path_hazards.gd` : toutes les 3 à 6 s de montée, un objet apparaît à environ 2,6 s devant le rocher, quelle que soit sa vitesse.
  - Éboulis (roches scannées) sur la trajectoire : heurté, il remet la série à zéro, casse l'élan (×0,35) et fait reculer le rocher. Esquivé de près : +4 d'élan. Une poussée héroïque le pulvérise (+8 d'élan). À partir du 4e sommet, deux éboulis peuvent ne laisser qu'un passage.
  - Offrandes (amphore de terre cuite) posées loin du rocher : +35 % d'endurance, fin de l'épuisement et une poignée de Foi.
- 5 nouveaux exploits : esquiver 10 et 100 éboulis, ramasser 10 offrandes, en pulvériser 10, atteindre un sommet sans aucun heurt.
- Joueur simulé : il évite les éboulis et va chercher les offrandes (même pilote automatique que `cadence_autoplay`). 40 min : 19 sommets, 132 esquives, 105 offrandes.
- Nouveau test `tests/steering_test.gd`, lancé en CI. Sauvegardes : nouvelle clé optionnelle `path` (compteurs) ; anciennes sauvegardes inchangées.

# V15.32 — Rites de l'ascension : présages, vœux, exploits, course contre l'ombre
Retour de mARIUS : c'est un incrémental actif, il faut sentir qu'on recommence. Quatre mécaniques reprises des meilleurs incrémentaux (sans copier aucun jeu), regroupées dans `scripts/ascent_rites.gd` :
- **Présages** (`scripts/omens.gd`) : à partir de 150 m, toutes les 45 à 85 s de montée, un dieu lance un défi bref, affiché au-dessus de la jauge de cadence. L'aigle de Zeus (6 coups en cadence en 9 s → force ×1,6 pendant 20 s), la chouette d'Athéna (5 coups sans faute en 8 s → Foi ×3 pendant 25 s), la sandale d'Hermès (4 coups en 6 s → endurance pleine et inépuisable 20 s), la grenade de Perséphone (8 coups sans faute en 12 s → éclats). Raté, rien n'est perdu.
- **Vœux** (`scripts/vows.gd`) : au pied, après chaque chute, trois vœux tirés au sort et « Aucun vœu ». Chacun est un pari jusqu'au prochain sommet : Fardeau de Zeus (force ×0,8, Révolte ×1,6), Vœu de silence (pas de Foi sans pousser, Foi par mètre ×1,6), Vœu de sueur (endurance ×0,7, Foi ×1,4), Vœu d'augure (présages deux fois plus fréquents), Vœu de pierre (éclats au sommet), Vœu de hâte (mémoire du chemin ×1,5, Foi du sommet ×0,5), Orgueil (force ×1,25, un coup trop tôt coûte 15 d'endurance).
- **Exploits** (`scripts/feats.gd`) : 29 objectifs permanents (sommets, altitude, série ×10 tenue, présages, vœux tenus, remontées rapides, sommet sans s'épuiser, gardiens, Fatalités, Forge, Obstination), chacun +3 % de toute la Foi. Une partie existante reçoit ses exploits déjà mérités en une seule ligne de Chronique au chargement.
- **Course contre l'ombre** : après chaque chute, la remontée jusqu'au record est chronométrée sous la jauge. Battre sa meilleure allure (m/s) rapporte de la Révolte.
- Le Registre (I) détaille exploits, présages, vœux, allure et série la plus longue. Tutoriel complété.
- Nouveau test `tests/rites_test.gd`, lancé en CI. Joueur simulé 40 min (rythme parfait, premier vœu proposé) : 18 sommets, 21 présages, 17 vœux tenus.
- Sauvegardes : nouvelle clé optionnelle `rites` ; les anciennes sauvegardes se chargent telles quelles.

# V15.31 — Ruines mises en scène, caméra plongeante (DA « Une journée d'Hellade », lots 7 et 4)
- Nouveau `scripts/stage_set.gd` : les pièces qui font l'image de référence sont posées près du rocher, à des emplacements fixes le long de la montagne (même décor à l'aller, pendant la chute et à la redescente). Bord gauche : colonne brisée et tambours tombés, muret de pierres sèches, blocs calcaires, stèle. Bord droit : gros blocs au premier plan, olivier, affleurement, brasero sur socle. Escalier taillé qui monte en biais vers deux colonnes, avec son brasero. Temple en contrebas dans la vallée, sur un soubassement, entouré de cyprès et d'oliviers.
- Retirés : portique à sceau lumineux, stèles à relique, obélisques, piliers génériques, bordures continues du chemin.
- Caméra plus haute, qui plonge sur le chemin (10,6 m, 23°), de trois quarts arrière droit : la vallée et le temple à gauche, la paroi à droite.
- Le terrain recouvre le bord de la rampe : le sentier paraît large de 6,6 m au lieu de 9 (la physique ne change pas), et la bande claire qui longeait le chemin (le dessous du terrain vu par une fente) disparaît.
- Paroi calcaire en deux ressauts, le premier à 12 m du chemin ; affleurements scannés plus grands à leur pied.
- Soleil de 16 h plus à gauche, côté vallée, en lumière rasante : la scène n'est plus en contre-jour. Le soleil revient devant le joueur en montant vers le coucher.
- Roches scannées éclaircies (elles étaient deux à trois fois trop sombres), calcaire et rocher de Sisyphe plus clairs, terre du chemin ocre au lieu de gravier gris, dalles rares et repoussées vers les bords.
- Sauvegardes inchangées.

# V15.30 — Kit de pierre taillée, plus aucune primitive nue (DA « Une journée d'Hellade », lot 3)
- Nouveau `scripts/ruins_kit.gd` : blocs aux arêtes arrondies et usées, fûts de colonnes cannelés avec entasis (intacts ou brisés), tambours, piliers et obélisques à arêtes adoucies, stèles à sommet arrondi, vasques de brasero. Les maillages sont partagés par dimensions.
- Tout le décor de la montagne passe par ce kit à chaque zone : murets, dalles, marches, bordures, portes monumentales, repères, colonnes, ruines dispersées, braseros. Chaque pièce garde ses dimensions : la mise en scène ne bouge pas, seules les formes changent.
- Les fûts coniques des « stèles de colline » deviennent des colonnes brisées. Les sphères lumineuses posées comme flammes ou reliques sont retirées ; la coulée de lave devient une nappe basse.
- Nouveau test `tests/primitive_audit_test.gd`, lancé en CI : il échoue si une boîte, un cylindre, une sphère ou une capsule Godot nue est visible à moins de 50 m du rocher.
- Sauvegardes inchangées.

# V15.29 — La vallée s'ouvre, le rocher domine (DA « Une journée d'Hellade », lots 2 et 4)
- Côté gauche, le chemin longe désormais le flanc de la montagne : après un petit talus, le terrain plonge de 46 m vers une vallée d'oliviers en terrasses, puis remonte au loin. Les chaînes peintes dans le ciel apparaissent derrière, comme sur l'image de référence. Côté droit, la paroi calcaire est plus haute (≈ 11 m) et plus franche.
- Terrain deux fois plus fin le long du chemin (un rang de sommets tous les 12 m au lieu de 24) : fini les grands pans lisses.
- Oliveraies : 36 arbres de plus par tronçon de 400 m sur les terrasses et au fond de la vallée. Le sanctuaire en ruine du côté gauche se dresse en contrebas, dans la vallée.
- Les pitons rocheux qui flottaient au-dessus de la vallée et les parois scannées posées sur la pente sont retirés.
- Rocher de Sisyphe 1,35 fois plus grand à l'écran (rayon visuel 1,28 m), teinte pierre chaude plus sombre ; la sphère physique et donc la progression ne changent pas. Sisyphe recule d'un pas pour garder les mains sur la pierre.
- Caméra par défaut de trois quarts arrière droit, plus proche (8,6 m), visée décalée vers la vallée : le cadrage de l'image de référence.
- Test `push_camera_test` : le seuil de distance suit la nouvelle distance nominale (80 %).
- Sauvegardes inchangées.

# V15.28 — Lumière et heure par zone (DA « Une journée d'Hellade », lot 1)
- Direction artistique retenue : style A, « Une journée d'Hellade ». L'heure avance avec l'altitude : 16 h au Sentier des Exilés, 18 h au Bois de l'Oubli, coucher aux Marches de Cendre, heure bleue au Seuil des Dieux. Le document de DA fixe la palette, la lumière, les matériaux et l'échelle pour toute la suite.
- Nouveau `scripts/time_of_day.gd` : une seule table pilote le soleil (hauteur, direction, couleur, intensité), le contre-jour, l'ambiance, la brume et l'exposition. Sur les 50 derniers mètres d'une zone, la lumière glisse vers celle de la zone suivante au lieu de sauter.
- Nouveau ciel peint `shaders/hellade_sky.gdshader` : dégradé zénith/horizon, halo du soleil, chaînes de montagnes lointaines étagées dans la brume, voile de nuages fins, étoiles à l'heure bleue. Il remplace le ciel HDRI (retiré, 6 Mo de moins), qui ne pouvait pas changer d'heure.
- Tonemapper ACES au lieu d'AgX, brume nettement allégée, ombres plus franches : la scène n'est plus voilée ni délavée. Plus aucune dominante verte ou rouge plein écran.
- Le préréglage graphique module seulement la densité de la brume (×0,8 / ×1 / ×1,15).
- Sauvegardes inchangées.

# V15.27 — Pousser en cadence, une vraie chute
Retours de la première partie de mARIUS : maintenir Espace ne suffit pas, il manque une vraie chute et l'impression de recommencer.
- Poussée en cadence (`scripts/push_cadence.gd`) : chaque appui sur ESPACE ou clic est un coup d'épaule. Dans la fenêtre du pas (0,5 à 0,95 s après le précédent), la série monte de ×1 à ×10 (+9 % de force par cran) et nourrit l'élan. Trop tôt, le coup est raté, la série tombe et l'élan perd 10. Maintenir la touche ne donne plus qu'un appui faible (40 % de force, 50 % de dépense).
- Jauge de cadence au centre bas de l'écran : aiguille, fenêtre dorée, série en cours. Chaque coup fait un à-coup du rocher, un choc sourd et un léger élan de caméra. La Méthode de poussée élargit un peu la fenêtre (+0,004 s par niveau, jusqu'à 0,15 s).
- Chute en trois temps : le rocher vacille au sommet (1,1 s), puis dévale toute la pente en accélérant, avec rebonds et rotation (3 à 7,5 s selon la hauteur). La caméra le poursuit et la position redescend à vue. Enfin, il s'écrase au pied (secousse, poussière, « TOUT EST À REFAIRE ») et la caméra se retourne vers la montagne. Thanatos brisé arrête toujours le rocher plus haut.
- Le panneau principal affiche « Position · record » dès le premier sommet.
- Nouveau test `tests/cadence_test.gd`, lancé en CI : en 8 s, le rythme fait plus de 1,6 fois la distance du maintien. Le joueur simulé frappe en rythme parfait (`cadence_autoplay`) : 13 sommets et 4 gardiens en 24 min, sans blocage. C'est une borne haute, car un joueur réel manque des coups.

# V15.26 — Corrections d'après la première partie filmée (build Windows)
- Caméra : elle ne glisse plus jusqu'à 5 m du rocher pendant la poussée. La secousse de poussée s'ajoutait à la position lissée et s'accumulait à chaque image ; elle est maintenant appliquée à part. Elle ne revient donc plus d'un coup en place à l'épuisement.
- Épuisement réel : à 0 % d'endurance, la poussée s'arrête jusqu'à ce que Sisyphe ait repris 35 % de son souffle. Avant, l'endurance remontait d'un poil et la poussée repartait à pleine force : on poussait sans fin à 0 % avec « À BOUT DE FORCES » affiché en permanence. Le Sursaut héroïque est indisponible pendant l'épuisement.
- Statut : « ÉPUISÉ — Sisyphe reprend son souffle (x %) » ; au repos sans progression automatique, « le rocher tient » au lieu de « progression automatique » à 0 m/s.
- Rocher : normales adoucies (moitié facette, moitié sphère). Les facettes à l'ombre ressortaient en pans noirs déchiquetés, surtout en gros plan ; la silhouette taillée est conservée.
- Particules : poussière du rocher, poussière des pas, gouttes de sueur et poussière d'ambiance en billboards doux sans ombre portée (avant : disques sombres sous le rocher, facettes noires sur la pierre, perles blanches flottantes).
- Le décor en boîtes et capsules qui suivait le rocher (treuil, atelier de taille, scribe, assistants) n'est plus affiché ; ces améliorations gardent tous leurs effets.
- Bois de l'Oubli : soleil de fin d'après-midi, brume légère et chaude, herbes sèches et sol plus clair au lieu de la brume verte délavée.
- Interface : mise à l'échelle selon la résolution (base 1600×900, mode canvas_items/expand). En 3440×1440 l'interface est 1,6× plus grande et la vue s'élargit sur les écrans 21:9. Objectif du haut sur bandeau sombre, lisible sur le ciel.
- Nouveau test `tests/push_camera_test.gd` (caméra pendant la poussée, épuisement), lancé en CI.
- Sauvegardes inchangées (aucune clé ajoutée ni retirée).

# V15.25 — Repères du chemin sans formes primitives (lot visuel 7)
- Sentier des Exilés : les cônes sombres surmontés d'une sphère lumineuse deviennent des obélisques taillés (fût carré effilé, pyramidion, socle à degrés) en calcaire.
- Bois de l'Oubli : le « pin » en cônes empilés est remplacé par des cyprès (même maillage que la végétation).
- Marches de Cendre : les éclats coniques deviennent des blocs de roche scannés.
- Partout : les croix de bois (tronc et deux branches) sont retirées, l'olivier du repère suffit ; les éboulis de sphères aplaties deviennent des roches scannées ; les lampes « cylindre + sphère » deviennent des braseros de bronze à flammes vivantes.

# V15.24 — Nouvelle silhouette de Sisyphe (lot visuel 6)
- Nouveau module `scripts/sisyphus_model.gd` : corps articulé en volumes lissés (lofts) au lieu des capsules et cylindres empilés. Exomis à épaule droite nue, jupe plissée, ceinture et écharpe au vent, bras et jambes galbés, genoux, pieds, sandales, tête avec cheveux courts, barbe et couronne de laurier.
- Vraie pose de poussée : buste penché vers le rocher, mains posées dessus, jambe d'appui tendue en arrière et genou fléchi ; Sisyphe se place de trois quarts contre la pierre. Pendant la redescente, bras ballants et pas de marche.
- Les pièces de la Forge (brassards, jambières, levier, harnais) suivent les membres et le buste du nouveau modèle.
- La poussière soulevée par le rocher est faite de bouffées translucides qui s'estompent (avant : sphères sans matériau, bleutées à l'image).

# V15.23 — Pierre photo pour le chemin et l'architecture (lot visuel 5)
- Dalles, murets, bordures et marches monumentales : calcaire photo (ambientCG Rock051) projeté en coordonnées monde, avec les variations de teinte de chaque bloc. Murets plus irréguliers et qui projettent leur ombre.
- Temples, stèles, colonnes et repères (matériaux partagés « stone », « curb », « ridge », « dark », « paving ») : même calcaire photo teinté par biome ; le bois prend l'écorce photo.
- Les ornières sombres (boîtes plates sur le chemin) sont retirées : la texture du chemin porte déjà l'usure.
- Chemin moins brillant en contre-jour (spéculaire réduit).

# V15.22 — Végétation : oliviers, cyprès, arbustes et herbes sèches (lot visuel 4)
- Nouveau module `scripts/vegetation.gd` : oliviers noueux (tronc penché, 3–4 charpentières, bouquets de feuilles en cartes découpées), cyprès en colonne aux Bois de l'Oubli, arbres brûlés sans feuilles aux Marches de Cendre, oliviers clairsemés et argentés au Seuil des Dieux. Écorce photo ambientCG Bark015 (CC0).
- Nouveau `shaders/foliage.gdshader` : alpha découpé (compatible Compatibility), balancement au vent, translucidité en contre-jour, teinte par biome.
- Herbes sèches en touffes (3 cartes croisées) : 320 par tronçon de 80 m au Sentier, moins denses en altitude et dans les cendres ; dessinées jusqu'à 110 m.
- Arbres (12 par tronçon de 400 m, 3 variantes) et arbustes (30) remplacent les sphères de feuillage et les cylindres ; les oliviers des repères utilisent le même maillage.
- Textures de feuilles et d'herbes générées par `tools/generate_foliage_textures.py` (reproductibles).

# V15.21 — Tutoriel lisible en entier
- Vérification à l'image après V15.19 : le rocher de Sisyphe est bien opaque. Le joueur simulé fait 10 sommets et bat les 4 gardiens en 22 minutes, sans blocage.
- Le panneau « Premiers pas » débordait sous l'écran en 1600×900 : le bouton « Compris » était invisible. Le panneau est maintenant centré selon sa hauteur réelle, plus large, et son texte est resserré.
- Texte mis à jour : Révolte, Fatalités, Foi, arbre et Forge (touche K) au lieu des anciens ateliers, assistants et faveur à 2 000 m.

# V15.20 — L'arbre se dévoile jusqu'à la fin : 7 nœuds ouverts par les sommets
- Constat (joueur simulé, jeu parfait) : les 19 nœuds étaient tous ouverts au 5e sommet (12 min) ; ensuite seuls les outils et les Fatalités évoluaient.
- 7 nouveaux nœuds (26 au total), chacun scellé jusqu'à un sommet donné de l'ascension en cours, chacun avec une mécanique ou un visuel neuf :
  - Corps : **Foulée de titan** (sommet 5) : au-delà de 90 % d'élan, +10 %/rang de poussée et le rocher ne recule plus. **Colère de Prométhée** (sommet 10) : le Sursaut héroïque projette le rocher vers le haut.
  - Volonté : **La Procession** (sommet 6) : des Fidèles à torche suivent Sisyphe dans la montée (un par rang), +10 % de toute la Foi par rang. **Hymne de défi** (sommet 12) : la foudre de Zeus remplit l'élan et rapporte 60 s de Foi passive par rang au lieu de couper l'élan.
  - Ingéniosité : **Bâtisseurs** (sommet 5) : une cale gratuite plantée à l'entrée de chaque raidillon, +4 cales max par rang. **Rampe des Titans** (sommet 9) : cales et marches survivent à l'Offrande, marches plus douces, +2 marches max par rang.
  - Tronc : **Défi éternel** (sommet 15, à côté d'Obstination) : +10 % de Révolte par sommet et par rang.
- Tant que le sommet requis n'est pas atteint, ces nœuds restent en silhouette avec « Prérequis : Sommet n°N ».
- Calendrier mesuré (jeu parfait, 70 min) : un nouveau nœud aux sommets 5, 6, 8, 10, 12, 15 et 19 ; un vrai joueur sera 2 à 3 fois plus lent.
- Joueur simulé : journalise chaque premier rang de nœud et chaque palier d'outil.

# V15.19 — Rochers scannés et rocher opaque (lot visuel 3)
- Rochers et affleurements scannés Poly Haven (CC0) : namaqualand_boulder_02/04 et rock_face_01/02, allégés à 3 500–6 000 triangles (pymeshlab). Textures 1K couleur, normales et ARM (occlusion + rugosité).
- Nouveau `shaders/scanned_rock.gdshader` : les scans sont recolorés vers la roche du biome (calcaire au Sentier, basalte aux Marches de Cendre…).
- Répartition par tronçons de 400 m (MultiMesh séparés, distance de visibilité 230 m) : seuls les tronçons proches sont dessinés. 70 blocs par tronçon, plus denses près du chemin ; affleurements sur le talus intérieur, tournés vers le chemin. Remplace les 520 icosphères déformées.
- Rocher de Sisyphe : matériau standard opaque, calcaire photo en triplanaire objet. Corrige l'aspect translucide (« verre ») signalé en Compatibility avec la version shader de V15.16.
- Brume volumétrique allégée (densité 0,012 → 0,006) : la vallée reste lisible au loin.

# V15.18 — Vérification à l'image : bandeau, redescente
- Premières captures d'écran réelles du jeu (rendu Compatibility, Mesa llvmpipe sous Xvfb) : elles ont révélé les défauts corrigés ici.
- Le bandeau des gardiens et des sommets reste entre les colonnes latérales et passe sur deux lignes au lieu de déborder sur le panneau des serments.
- Redescente : la caméra se place en amont de Sisyphe et regarde vers la vallée, pour voir arriver les éclats (elle regardait vers le sommet, éclats hors champ).
- Éclats de la redescente dorés plutôt que blancs.

# V15.17 — Vérification de la progression : forge du joueur simulé, nœuds plus profonds, cales replantées, panneau déplacé
- Joueur simulé (`tests/playtest_bot.gd`) : il n'utilisait jamais la Forge (noms d'emplacements erronés). Il forge maintenant, porte une amulette, bâtit l'autel et le treuil de réserve, et pose des cales sur les raidillons. Journal des sommets enrichi (Révolte disponible/totale, Fatalités, outils, cales).
- Arbre : les nœuds limités plafonnaient tous vers 10 min de jeu parfait, et la Foi n'avait plus d'usage. Rangs maximaux relevés : Souffle long 25, Élan du damné 20, Appui ferme 7, Rage 6, Prière muette 100, Ferveur 25, Martyr 20, Témoins 60, Ruse de Sisyphe 30, Contrepoids 40.
- Cales : une fois les 12 posées, en poser une nouvelle plus haut arrache la plus basse (auparavant, plus aucune cale utile après le 7e sommet).
- Interface : le panneau Progression passe dans la colonne de droite, sous les serments. Le panneau de statistiques, qui grandit avec le HUD de V15.15, le recouvrait.
- Joueur simulé, 40 min de jeu parfait : 14 sommets, 317 Révolte gagnée, aucun blocage.

# V15.16 — Ciel HDRI et textures photo (lot visuel 2)
- Ciel réel : HDRI Poly Haven « Kiara 7 Late-Afternoon » (CC0) via `shaders/hdri_sky.gdshader`. Le panorama tourne pour que son soleil reste aligné sur la lumière du jeu, puis il est teinté et désaturé par biome. L'éclairage ambiant et les reflets viennent désormais du ciel (60 %), mêlés à la couleur du biome.
- Soleil bas devant le joueur (20°) : contre-jour doré et ombres longues, comme sur l'image de référence.
- Textures photo CC0 (ambientCG) : sol Ground102, chemin Ground081 (projection monde, rugosité incluse), falaises et blocs Rock051 en triplanaire, recolorées vers la palette des biomes (le Sentier garde la photo d'origine).
- Rocher de Sisyphe : roche photo en espace objet (elle roule avec lui) ; les sphères, capsules et cristaux collés dessus sont retirés.
- Montagnes lointaines : pitons rocheux irréguliers à la place des cônes.
- Crédits et licences : `assets/CREDITS.md`. Aucune donnée de sauvegarde ni mécanique modifiée.
# V15.15 — Leçons des bons jeux incrémentaux : un HUD qui se dévoile, des chiffres qui se sentent
- Nouveau module `scripts/hud_reveal.gd` (main.gd ne fait que l'instancier et lui demander le texte du panneau principal).
- HUD qui se dévoile : au départ, seuls la distance, la vitesse, la Foi et l'endurance sont affichés. L'élan, la poussée héroïque, les éclats, le biome, les serments, le panneau Progression, le savoir, la Révolte, l'autel d'échange (2 500 m), les Chroniques et le Registre apparaissent quand ils deviennent utiles. Rien n'est ajouté à la sauvegarde : tout se déduit de l'état sauvegardé, et un joueur qui a déjà fait une Offrande voit tout.
- Ligne d'objectif en haut de l'écran : distance au sommet (ou « Redescends chercher le rocher »), prochain nœud abordable de l'arbre et prochain palier ×2 d'Obstination.
- Chiffres de Foi qui montent du rocher pendant l'ascension, compteur de Foi qui roule au lieu de sauter, bannière « OBSTINATION n — LA FOI DOUBLE » avec son à chaque palier.
- Registre (touche I ou bouton REGISTRE) : Foi par mètre avec chaque multiplicateur (Obstination, poussée active, Ferveur, amulette), Foi sans pousser (Prière, Fidèles), Foi mesurée sur 10 s, force de poussée et automatique, recul, endurance, Révolte du prochain sommet, serments et rangs acquis.
- Chronique : une ligne à chaque nouveau biome, à chaque serment tenu (avec une réplique des dieux de plus en plus lassés), à chaque palier d'Obstination et à chaque millier de mètres.
- Nouveau test `tests/hud_reveal_test.gd`, lancé en CI.
# V15.14 — Les gardiens barrent le chemin
- Nouveau module `scripts/guardians.gd` : Atlas (3 000 m), Cerbère (6 000 m), la Sentinelle d'Athéna (9 000 m) et le Gardien du Tartare (12 000 m) ne sont plus des compteurs. Chacun arrête le rocher à sa porte jusqu'à ce que l'épreuve soit gagnée, avec les gestes du jeu :
  - Atlas, bras de fer : la jauge monte quand tu pousses (plus vite avec l'élan) et baisse si tu relâches sans caler. À zéro, le rocher recule de 40 m. Endurance ×1,5.
  - Cerbère : garder l'élan au-dessus de 75 remplit la jauge ; plus de 4 s sans pousser, il mord (recul de 25 m).
  - Sentinelle d'Athéna : toutes les 5 s, elle lève sa lance (avertissement), puis frappe qui pousse encore 0,6 s plus tard (recul de 20 m). Caler pendant la lance levée pare le coup ; 4 parades gagnent.
  - Gardien du Tartare : 20 s de poussée cumulée ; caler ne fait que retenir, l'inaction laisse les ombres tirer le rocher (recul de 10 m toutes les 2 s).
- Un gardien posté au sommet doit être vaincu avant que les dieux ne fassent choir le rocher. Récompenses inchangées (3 à 6 faveurs), statue vaincue, bandeau et Chronique.
- Hors ligne : la progression s'arrête aussi devant la porte d'un gardien invaincu. Une ancienne sauvegarde déjà au-delà d'une porte n'est pas bloquée : la rencontre aura lieu à la remontée suivante.
- Test `tests/guardians_test.gd` ajouté à la CI ; le joueur simulé sait parer la Sentinelle et a vaincu les quatre gardiens en 20 min de jeu.

# V15.13 — Équilibrage : la fin n'arrive plus en une heure
- Fatalités : chaque rang coûte 5, 15, 40, 100 puis 250 Révolte (2 050 au total au lieu de 465). Avec le joueur simulé de V15.12 (jeu parfait), l'Ennui des dieux arrivait vers 57 min ; après 1 h on est désormais à 14 sommets et 317 Révolte, ce qui place la fin à plusieurs heures de jeu parfait.
- Témoins : la production des Fidèles croît avec l'altitude 5 fois moins vite (+100 % tous les 10 km au lieu de tous les 2 km).
- Textes des Fatalités inchangés ; les coûts affichés suivent.

# V15.12 — Stabilité du cycle sur de longues parties
- Joueur simulé `tests/playtest_bot.gd` (hors CI) : 2 h de jeu headless sans erreur, 29 sommets. Il a révélé deux problèmes, corrigés ici.
- Monde fini : la rampe physique s'arrête vers 138 km et le rocher tombait dans le vide au-delà. Les sommets sont désormais plafonnés à 120 km.
- Vitesse : le rocher est limité à environ 250 m/s ; au-delà, la caméra décrochait de plusieurs mètres. La caméra colle davantage au rocher quand il va vite.

# V15.11 — La montagne aménagée (lot 4/4 de la refonte progression)
- Nouveau module `scripts/constructions.gd`. Ce que tu bâtis reste en place d'une chute à l'autre :
  - **Cales** (6 éclats + 150 Foi, 12 au plus) : posées à l'endroit où se trouve le rocher. Quand il recule, il s'arrête contre la cale. Visibles sur la pente, côté aval.
  - **Marches taillées** (12 éclats + 400 Foi, 8 au plus) : la résistance de la pente tombe à 35 % sur ±18 m autour d'elles. Visibles comme un escalier de pierre.
  - **Autel des Fidèles** (20 éclats + 800 Foi) : horloge de 20 min. Plein, il rend 20 min de Foi passive (au moins 300). La flamme grandit à mesure qu'il se remplit.
  - **Treuil de réserve** (30 éclats + 2 500 Foi, après Treuil de fortune 1) : horloge de 2 h. Plein, il remonte 10 + 4 × niveau de treuil + record / 250 éclats.
- Les horloges tournent aussi hors ligne (jusqu'à 24 h), sans pénalité d'absence : une réserve pleine attend simplement d'être recueillie.
- À l'Offrande, les cales et les marches sont retirées ; l'autel et le treuil de réserve restent.
- Section « La montagne aménagée » dans le panneau (touche K) et deux boutons rapides dans la barre latérale (poser une cale, autel).
- `tests/progression_test.gd` couvre les horloges, la collecte, cales et marches, la visibilité, la sauvegarde et l'Offrande.

# V15.10 — Les Fatalités et la Révolte (lot 3/4 de la refonte progression)
- Nouveau module `scripts/fates.gd` : les dieux ne donnent plus, ils imposent. Cinq Fatalités actives dès le départ, chacune brisable en 5 rangs avec la **Révolte** (coûts 3, 6, 12, 24, 48 ; relevés en V15.13) :
  - Zeus, *Le Jugement* : la foudre frappe pendant la poussée (toutes les 40 s au départ), fait reculer le rocher et coupe l'élan de moitié. Chaque rang l'espace et l'affaiblit.
  - Héra, *Le Poids* : le rocher pèse 6 % de plus par zone franchie.
  - Hadès, *La Lassitude* : endurance maximale −25 %.
  - Hermès, *L'Oubli* : chaque rang garde 4 % de Foi à l'Offrande.
  - Thanatos, *La Chute* : chaque rang fait repartir le rocher 150 m plus haut après la redescente.
- La Révolte se gagne quand les dieux font choir le rocher au sommet (V15.9) : floor(√(hauteur / 25)), soit 4 au premier sommet et 10 à 2 500 m. Le HUD et le panneau montrent ce que rapportera le prochain sommet.
- Quand les 25 rangs sont brisés, les dieux se lassent : bandeau et Chronique « L'Ennui des dieux ».
- Panthéon, spécialisations, pactes, reliques et doctrines ne sont plus proposés : leurs effets déjà acquis restent actifs. Migration : chaque ascension passée donne 5 Révolte.
- Section « Les Fatalités » dans le panneau de l'arbre (touche K). Le bouton de prestige s'appelle maintenant « Offrande ».
- `tests/progression_test.gd` couvre la Révolte au sommet, les rangs brisés, leurs effets et la sauvegarde.

# V15.9 — Le sommet, la chute, la redescente (lot 2 de la refonte « Ennui des dieux »)
- Nouveau module `scripts/ascent_cycle.gd` : chaque montagne a un sommet (600, 1 000, 1 600, 2 500, 4 000, 6 000, 9 000, 13 000, 18 000, 25 000, 32 000 m, puis +8 000 m).
- Au sommet : bandeau « les dieux font choir le rocher », +25 % de la Foi de la montée, ligne de Chronique. Le rocher dévale en 4,5 s pendant que Sisyphe regarde du sommet.
- Redescente jouable (8 à 25 s) : Sisyphe fait demi-tour et descend le haut de la montagne, la caméra le suit. Q/D pour se déplacer, Z pour presser le pas. Des éclats dorés jalonnent le chemin : chacun ramassé donne 1 éclat (+1 tous les deux sommets).
- Mémoire du chemin : sous l'ancien record, la force de montée est triplée (record retrouvé en environ un tiers du temps) et chaque mètre regagné rapporte la moitié de sa Foi. Le record (distance, jalons, événements) ne baisse jamais.
- Hors ligne : moitié du rythme mesuré en jeu pour la distance, la Foi passive et le savoir ; la progression s'arrête sous le sommet du cycle. Plafond de 8 h inchangé.
- Sauvegarde : nouveaux champs `summit_count` et `climb_position_m`. Une ancienne sauvegarde reprend au record, avec les sommets déjà dépassés comptés : aucune chute forcée au chargement.
- L'Offrande (prestige) remet le cycle au premier sommet. HUD : sommet courant, progression et mémoire du chemin sous l'état de poussée ; tutoriel mis à jour.
- Test `tests/ascent_cycle_test.gd` ajouté à la CI.

# V15.8 — Lumière et caméra : passage en Forward+ (lot visuel 1)
- Renderer **Forward+** ; repli automatique en Compatibility sur les machines sans Vulkan/D3D12 (`rendering_device/fallback_to_opengl3`).
- Tonemapper AgX (exposition 1,3), soleil plus chaud et plus fort (2,1), contraste et saturation légèrement relevés.
- Selon le preset : Faible = aucun effet coûteux ; Équilibrée = occlusion ambiante (SSAO), halo et brume volumétrique teintée par biome ; Élevée = ombres portées jusqu'à 90 m. Ombres douces (taille angulaire du soleil) hors preset Faible.
- Caméra basse juste derrière Sisyphe (distance 10,5 au lieu de 17,45, visée en avant du rocher) : le chemin monte dans le cadre comme sur l'image de référence. R recentre sur ce nouveau cadrage.
- Numéro V15.7 laissé au lot arbre/outils en cours.
# V15.7 — La Forge : les outils de Sisyphe (lot 2/4 de la refonte progression, publié après V15.8)
- Nouveau module `scripts/forge.gd` : quatre emplacements forgés palier par palier (4 paliers chacun), payés en éclats + Foi. Chaque outil change le geste :
  - **Mains** (Bandelettes de lin → Gants de cuir → Gantelets de bronze → Poings d'airain) : +12 % de force active et −5 % d'endurance dépensée par palier.
  - **Pieds** (Sandales cloutées → Bottes lacées → Grèves de bronze → Talons de Talos) : −15 % de recul sur les raidillons et à l'épuisement, +10 % de récupération en calant.
  - **Levier** (Bâton d'olivier → … → Pieu de Prométhée), après Taille de pierre 1 : Sursaut héroïque plus fort, recharge plus courte.
  - **Harnais** (Corde de chanvre → … → Chaînes brisées), après Aides mécaniques 1 : +0,25 de force automatique, −6 % d'endurance dépensée par palier.
- **Amulette** (après Prière muette 3, une seule portée) : Rameau d'olivier (+25 % de Foi), Obole de Charon (+10 % de Foi gardée à l'Offrande), Plume d'Icare (élan +25 % plus rapide).
- Les outils se voient sur Sisyphe : gantelets, jambières, levier porté dans le dos (incandescent au palier 4), sangles du harnais, couleur et métal selon le palier.
- Section « La Forge » dans le panneau de l'arbre (touche K). Chaque forge écrit une ligne de défi dans la Chronique.
- Outils et amulette sont sauvegardés, puis remis à zéro à l'Offrande comme l'arbre.
- `tests/progression_test.gd` couvre la Forge (verrous, effets, amulette, sauvegarde, remise à zéro).

# V15.6 — La Foi et l'arbre de la Révolte (lot 1/4 de la refonte progression)
- La **Foi** remplace l'effort comme monnaie centrale (même variable de sauvegarde : rien n'est perdu). Chaque mètre gagné en rapporte, ×1,5 en poussée active ; HUD « Foi : X (+Y/s) ».
- Nouveau module `scripts/progression.gd` : arbre de 19 nœuds (contre 7), un tronc et trois branches. Les 7 anciennes améliorations y sont reprises sous leurs clés d'origine.
  - Tronc : *Obstination* (500 rangs, +6 % de Foi, ×2 aux rangs 10/25/50/100/200).
  - Corps (pousser plus fort) : Épaules de titan, Second souffle, Souffle long (endurance max), Élan du damné, Appui ferme (moins de recul sur les raidillons de V15.5), Rage contre les dieux (Sursaut héroïque plus long).
  - Volonté (générer la Foi) : Prière muette (Foi passive), Chroniqueur, Ferveur (Foi ×, élan > 60 %), Martyr (Foi quand le rocher te reprend du terrain), Témoins (Fidèles qui produisent de la Foi, plus en altitude), Mémoire du rocher (Foi gardée à l'Offrande).
  - Ingéniosité (pousser plus loin) : Méthode, Taille de pierre, Aides mécaniques, Ruse de Sisyphe, Treuil, Contrepoids.
- Coûts moins raides (×1,14 pour Obstination, ×1,35 à ×1,6 pour les nœuds limités, ×1,5 pour les anciens nœuds Foi au lieu de ×1,65–1,9). Le premier achat se fait en quelques secondes.
- Arbre affiché en premier dans le panneau (touche K), avec nœuds reliés par paliers ; les nœuds dont aucun prérequis n'est entamé restent « scellés » en silhouette. Barre latérale : 6 achats rapides.
- Chronique : chaque achat ajoute une ligne de défi (« Zeus a ri. »).
- Hors ligne : la Foi suit le multiplicateur d'Obstination et la Foi passive.
- Le Panthéon, les pactes, les reliques et les spécialisations restent en place pour l'instant : ils deviendront les Fatalités au lot V15.8.
- Test `tests/progression_test.gd` (règles, achats en scène, sauvegarde, Mémoire du rocher) ajouté à la CI.

# V15.5 — La pente se bat contre toi (lot 1 de la refonte « Ennui des dieux »)
- Nouveau module `scripts/slope_profile.gd` : chaque zone de 500 m enchaîne replats, pentes et raidillons. Les raidillons durcissent de 15 % par zone (plafond ×3).
- Recul réel : sur un raidillon, si la force (passive + poussée) ne suffit pas, le rocher redescend. La distance reste le record atteint : le terrain perdu doit être regagné avant de rapporter à nouveau de l'effort.
- Nouveau geste « caler » (maintenir C) : le rocher ne recule plus, l'endurance remonte à 60 % de sa vitesse normale. Les replats aident légèrement.
- HUD : terrain courant affiché sous l'état de poussée ; nouveaux états « le rocher recule », « rocher calé », « la fatalité pèse plus que tes bras ». Aide et tutoriel mis à jour.
- Hors ligne : la distance suit désormais la vitesse mesurée en jeu (≈ 0,69 m/s par unité de force passive au lieu de 1 m/s) et s'arrête au pied du premier raidillon que la force passive ne peut pas vaincre.
- Test `tests/slope_test.gd` (recul, calage, poussée, hors ligne) ajouté à la CI. Le terrain visuel n'est pas encore modelé selon ce profil.

# V15.4 — Textures du terrain et des falaises (publié après V15.5)
- Nouveau shader `shaders/mountain_terrain.gdshader` (compatible renderer Compatibility) partagé par le terrain, les parois, la masse rocheuse et les blocs : projection triplanaire en coordonnées monde (plus d'étirement sur les pentes), mélange sol/roche selon la pente avec un bord irrégulier, strates calculées depuis l'élévation, normales de détail sans tangentes.
- Nouveau module `scripts/terrain_surface.gd` : textures procédurales 256 px **raccordables** (fin des coutures de l'ancienne texture 128 px), mises en cache par biome, et palettes de surface par biome (terre battue et herbes sèches, humus et mousse, basalte et braises dans les fissures, marbre et neige légère).
- Relief : ressaut rocheux au-delà des terrasses (x ≈ 22–27 m) qui forme de vraies parois de falaise ; les terrasses proches du chemin, les temples et repères restent posés sur le terrain.
- Lumière : exposition 1,08 → 0,94 et lumière ambiante 0,75 → 0,45 (0,36 et soleil 1,3 au Seuil des Dieux), la scène était délavée.
- Les blocs de pente reprennent la roche de leur biome ; les matériaux de pierre gardent leur texture grise, désormais raccordable.
- Aucune donnée de sauvegarde ni mécanique modifiée.

# V15.3 — Sensation de poussée
- Nouveau module `scripts/push_feedback.gd` : retours sonores et visuels de la poussée, sans toucher à l'économie.
- Son (synthétisé, provisoire) : roulement continu du rocher selon la vitesse, pas synchronisés avec la foulée, grognement au démarrage, souffle haletant au repos, glissade, Sursaut héroïque. Suit le réglage de volume.
- Rocher : roulis visuel proportionnel à la distance (rotation physique verrouillée), frémissement de résistance au démarrage.
- Épuisement : quand l'endurance tombe à 0 en poussant, le rocher recule d'environ 1 m (une fois, réarmé à 30 d'endurance). La distance ne compte qu'au-delà du point le plus haut atteint, donc aucun double comptage.
- Sisyphe : tête qui plonge dans l'effort, bras qui tremblent quand l'endurance baisse, respiration visible, affaissement à l'épuisement, gouttes de sueur, poussière à chaque pas.
- Caméra : vibration et avancée selon l'élan, champ de vision élargi pendant le Sursaut, secousse lors d'une glissade.
- Libellé d'état : « la pierre résiste », « élan croissant », « plein élan », « à bout de forces », « Sursaut héroïque ».

# V15.2 — Numérotation, historique visuel et CI renforcée
- Numérotation : la version suit désormais V15.x. Les commits visuels publiés après V15.1 sous les noms « V11.4 » à « V11.15 » n’ont aucun rapport avec les entrées V11.x plus bas ; ils sont regroupés dans le « Lot visuel post-V15.1 » ci-dessous.
- Test automatique de sauvegarde : `tests/save_roundtrip_test.gd` sauvegarde une progression, la recharge dans une nouvelle instance, puis vérifie la restauration depuis le backup après corruption du fichier principal. Une sauvegarde joueur existante est mise de côté puis restaurée.
- CI : toute ligne `ERROR:` du moteur fait échouer l’import et le lancement ; étape d’inspection du starter V8 retirée ; `actions/checkout@v5`.
- Export Windows : le dossier `tests/` est exclu du paquet.

# Lot visuel post-V15.1 (commits étiquetés V11.4 → V11.15)
- Terrain de montagne reconstruit : relief organique, UV, raccord à la rampe, chemin sinueux, dessous rocheux continu.
- Falaises stratifiées et rochers facettés sur les pentes.
- Décor de biome instancié (MultiMesh) avec silhouette d’arbre propre à chaque biome.
- Lumière méditerranéenne d’heure dorée.
- Sanctuaires grecs en ruine, puis reconstruits en architecture dorique monumentale (plateforme, marches, colonnes, fronton, débris).
- Rocher héroïque sculpté avec variations minérales ; anatomie et vêtements de Sisyphe affinés.
- Volées d’escaliers antiques le long de l’ascension.
- Oliviers à troncs irréguliers et feuillage étroit ; végétation sphérique remplacée par des massifs méditerranéens asymétriques.
- Caméra d’exploration (ZQSD/WASD, inspection latérale), tutoriel et HUD alignés sur ces contrôles.

# V15.1 — Contrôle des performances
- Limite FPS : 60 / 120 / 240 / illimitée, persistée dans les paramètres.
- Overlay F3 : FPS moyen et temps d’image moyen, sans activation par défaut.

# V15.0 — Qualité graphique et sauvegarde
- Trois préréglages de qualité : faible (particules réduites, ombres désactivées), équilibrée et élevée.
- Sauvegarde atomique via fichier temporaire et backup `.bak`.
- Restauration automatique du backup si le fichier principal est illisible.
- Paramètres de qualité persistés.

# V14.1 — Apothéose finale
- Condition : atteindre 15 000 m et obtenir 5 rangs de dévotion pour Zeus, Athéna et Héphaïstos.
- Récompense unique : +10 faveurs divines et +5 % permanent à toutes les voies de production.
- Sauvegarde permanente, non réinitialisée au prestige.

# V14.0 — Dévotion permanente au Panthéon
- Zeus : +1 rang par ascension avec au moins 300 secondes de poussée active.
- Athéna : +1 rang avec 1 500 savoir générés sur l’ascension.
- Héphaïstos : +1 rang avec 8 niveaux d’infrastructure.
- Chaque rang donne +0,5 % à sa voie, maximum 20 par dieu ; sauvegarde permanente.

# V13.2 — Modes d’achat x1 / x5 / MAX
- Achat groupé pour les améliorations : le coût est recalculé niveau par niveau et respecte les verrous.
- Reconstruction des stations effectuée une seule fois après la transaction.
- Le mode d’achat est persisté dans la sauvegarde.

# V13.1 — Synergies de conversion
- Spécialisations : Champion +10 % savoir, Ingénieur +15 % effort, Chroniqueur +15 % éclats, Oracle +5 % sur tout.
- Doctrines et pactes divins ajoutent des bonus ciblés selon leur identité.
- Les boutons affichent les rendements effectifs ; aucune boucle de conversion ne génère de valeur nette.

# V13.0 — Économie et conversion
- Autel d’échange débloqué à 3 000 m.
- 300 effort → 20 savoir ; 60 savoir → 15 éclats ; 30 éclats → 250 effort.
- Les taux évitent les boucles bénéficiaires ; chaque conversion est sauvegardée et ajoutée à la chronique.

# V12.6 — Historique des gardiens
- Archive le nombre et la liste des gardiens vaincus dans chaque enregistrement d’ascension.
- Affiche le nombre de gardiens dans le registre des cinq dernières ascensions.
- Compatibilité ascendante : les anciennes archives sans cette donnée restent lisibles.

# V12.5 — Feedback de victoire des gardiens
- Bannière centrée lors de la défaite d’un gardien, avec le nom et les faveurs gagnées.
- Micro-secousse de caméra courte et amortie.
- Disparition automatique de la bannière après quatre secondes.

# V12.4 — Animation procédurale des gardiens
- Pulsation de l’orbe d’Atlas, mouvements de têtes de Cerbère, oscillation de la lance d’Athéna et flottement de la flamme du Tartare.
- Animations locales sans squelette, physique ou ombres supplémentaires.
- Les animations se figent à la défaite et sont réinitialisées au prestige.

# V12.3 — Défis propres à chaque rencontre
- Les compteurs de chaque épreuve démarrent au déblocage du gardien.
- Atlas : 90 secondes de poussée active ; Cerbère : 30 secondes d’élan élevé.
- Athéna : +2 niveaux d’infrastructure et +1 scribe ; Tartare : +2 bénédictions et un pacte divin.
- Les baselines sont persistées dans la sauvegarde et réinitialisées au prestige.

# V12.2 — État persistant des gardiens
- Les statues reflètent leur défaite par une aura affaiblie, un nom grisé et des débris.
- La sauvegarde restaure les gardiens déjà vaincus.
- Chaque prestige reconstruit les statues et réinitialise leurs états.

# V12.1 — Identité visuelle des gardiens
- Noms flottants en Label3D, sceaux au sol et auras ponctuelles colorées.
- Palette propre à chaque gardien pour rendre les rencontres reconnaissables à distance.
- Lumières limitées, sans ombres, avec pulsation douce.

# V12.0 — Gardiens et épreuves de la montagne
- Quatre statues monumentales : Atlas, Cerbère, Sentinelle d’Athéna et Gardien du Tartare.
- Épreuves d’ascension cumulatives et récompenses : poussée active, élan, infrastructures et pactes divins.
- Suivi de progression intégré au panneau de serments ; récompenses archivées dans les chroniques.

# V11.12 — Effets atmosphériques animés
- Flicker doux des sources lumineuses locales et des matériaux émissifs.
- Vent et convection différenciés pour les particules des quatre biomes.
- Aucune ombre locale ni émission de particules supplémentaire.

# V11.11 — Horizons et silhouettes de biome
- Ajoute des repères distants propres à chaque région : obélisques, pins géants, aiguilles volcaniques et portiques de marbre.
- Géométrie légère, sans collisions ni ombres, reconstruite uniquement lors du changement de zone.

# V11.10 — Caméra et composition
- Caméra plus proche et plus basse pour augmenter la lisibilité du personnage et du rocher.
- Point de visée rééquilibré et suivi toujours interpolé.
- Zoom molette conservé.

# V11.9 — Éclairage local et palette atmosphérique
- Lumières ponctuelles à portée limitée sur les monuments et les sources de chaleur.
- Lumière de remplissage adaptée aux palettes forestière, volcanique et marbrée.
- Aucune ombre locale pour préserver les performances du renderer Compatibility.

# V11.8 — Relief minéral procédural
- Génère une normal map à partir du bruit albedo du biome.
- Applique un relief discret aux surfaces principales et aux pierres, avec intensité réduite pour les petits éléments.
- Corrige les répétitions UV et génère les mipmaps des textures.

# V11.7 — Textures procédurales minérales
- Texture de bruit multi-octave 128×128 générée une fois par biome.
- Réutilisation de la texture sur les surfaces de la route, la montagne et les matériaux de pierre.
- Palette colorée conservée par biome, sans téléchargement d’assets ni coût de génération par image.

# V11.6 — Atmosphère dynamique par biome
- Ajoute un voile de particules légères autour de Sisyphe, repositionné avec le rocher.
- Palette atmosphérique spécifique : poussière ocre, spores vert pâle, braises volcaniques et poussière glacée.
- Budget fixé à 58 particules CPU, sans ombres ni génération de géométrie en continu.

# V11.4 — Correctifs UI et éclairage multi-renderer
- Corrige l’application du thème : le thème est désormais porté par un Control racine, pas par CanvasLayer.
- Retire les options SSAO non prises en charge par le renderer Compatibility.
- Ajoute une lumière de remplissage sans ombres pour mieux détacher les silhouettes.
- Conserve le rocher low-poly facetté introduit en V11.3.

# V11.3 — Rocher low-poly sculpté
- Remplace le rocher sphérique par un maillage icosaédrique subdivisé, irrégulier et à normales plates.
- Conserve la collision physique sphérique pour la stabilité de la simulation.
- Corrige l’en-tête du README de la branche active pour refléter le chantier visuel.

# V11.2 — Identité visuelle de l’interface et monuments
- Thème UI complet : panneaux sombres translucides, bordures bronze, boutons avec états, barres de progression assorties.
- Ajoute des portes monumentales brisées et des stèles votives aux abords du chemin.
- Introduit une variation de teinte par instance sur les pavés et les rochers pour casser l’aspect uniforme.

# V11.1 — Relief, route usée, caméra et lumière
- Chaussée de pierres irrégulières et deux traces de roulement, instanciées pour limiter les appels de rendu.
- Bordures de pierre continues au chemin.
- Relief des falaises et rochers de pente en MultiMesh.
- Cadrage de caméra resserré et tunique de Sisyphe plus organique.
- Tone mapping filmique, occlusion ambiante et bloom léger.

## V10.66 — Pactes incarnés et dernier acte de l’ascension
- Quatre événements supplémentaires entre 10 500 et 12 000 m, avec récompenses qui s’adaptent au pacte divin.
- Les résonances de pacte actives accordent +2 faveurs supplémentaires au prestige à partir de 5 000 m ; bonus archivé dans le registre et les chroniques.
- Quatre nouveaux serments prolongent la progression jusqu’à 30 000 m.

## V10.65 — Résonances des pactes divins
- Zeus + Champion ou Traction : +8 % force active supplémentaire et coût d’endurance du pacte réduit de 10 %.
- Athéna + Chroniqueur ou Archivistes : +15 % multiplicateur de savoir supplémentaire.
- Héphaïstos + Ingénieur ou Coopérative : +12 % force passive supplémentaire et pénalité de récupération réduite (−5 % au lieu de −10 %).
- Résonances affichées dans les synergies et le statut du pacte ; aucun choix supplémentaire requis.

## V10.64 — Pactes divins à contrepartie\n- Après le premier prestige, choix d’un pacte unique par ascension : Zeus renforce la poussée au prix de l’endurance, Athéna accélère le savoir au prix de la force active, Héphaïstos renforce l’automatisation au prix de la récupération.\n- Chaque pacte coûte 3 faveurs, est sauvegardé, apparaît dans le registre d’ascension et peut être renouvelé après le prestige suivant.\n\n## V10.63 — Épreuves de spécialisation
- Quatre objectifs de prestige adaptés à la spécialisation active.
- Indicateur de progression dans l’arbre de compétences et bonus de +2 faveurs divines en cas de réussite.
- Le registre mémorise si l’épreuve a été réussie et la faveur totale obtenue.

## V10.63 — Registre des ascensions
- Archivage persistant des 12 dernières ascensions : distance, voie, maîtrise, doctrine, infrastructures et faveur gagnée.
- Affichage des 5 dernières traces dans l’arbre de compétences.
- Chargement rétrocompatible des sauvegardes antérieures.

## V10.61 — Mémoire des ascensions
- La spécialisation de l’ascension terminée gagne un rang permanent au prestige, jusqu’à 10 rangs par voie.
- Chaque voie renforce durablement son domaine ; les rangs sont sauvegardés et visibles dans l’arbre.

## V10.60 — Récits liés aux infrastructures
- Trois événements à 9 000, 9 500 et 10 000 m réagissent à l’atelier, à la doctrine d’automatisation et au réseau mécanique.
- Récompenses conditionnelles : forge renforcée selon son niveau, bonus spécialisé selon la doctrine, héritage adapté au développement des machines.

## V10.59 — Infrastructures vivantes
- Ajout d’un atelier de pierre évolutif et visible dans le monde, avec établi, blocs, échafaudage, marteau animé et foyer émissif.
- Les treuils gagnent des renforts et engrenages selon leur niveau.
- Les livres s’accumulent autour du scribe selon son niveau.
- Les éléments sont reconstruits lors des achats/chargements, puis simplement animés ou déplacés pendant la simulation.

## V10.58 — Doctrines d’automatisation
- Ajout de trois configurations exclusives qui spécialisent les infrastructures : traction, archivage du savoir ou coopération des ateliers.
- Chaque doctrine exige des bâtiments précis, un seuil de 1 500 m et un investissement de ressources.
- Les effets influencent aussi les gains hors ligne via les multiplicateurs de production existants.
- Choix conservé dans la sauvegarde et réinitialisé au prestige.

## V10.57 — Récits au-delà du seuil
- Ajout des événements 14 à 17 entre 7 000 et 8 500 m, avec quatre scènes mythologiques et huit choix de progression.
- Récompenses diversifiées pour soutenir les spécialisations active, automatique et savoir.
- Les événements restent garantis après les gains hors ligne et sont présentés dans l’ordre.

## V10.56 — Épreuves de la montagne
- Ajout de quatre défis cumulés par ascension, débloqués progressivement à 500, 1 000, 1 500 et 2 000 m.
- Les défis valorisent les quatre styles de jeu : poussée active, récupération, maîtrise de l’élan et investissements d’ingénierie.
- Récompenses de 1 à 2 faveurs divines ; progression sauvegardée, visible dans l’arbre et réinitialisée à chaque prestige.

## V10.55 — Biomes à effets de gameplay\n- Les Bois de l’Oubli : récupération +25 %, force active −8 %.\n- Les Marches de Cendre : force active +15 %, coût d’endurance +20 %, production de savoir −10 %.\n- Le Seuil des Dieux : force passive +12 %, production de savoir +25 %, récupération −10 %.\n- Les effets sont appliqués aux multiplicateurs de progression, y compris les gains hors ligne, et affichés dans le HUD.\n\n## V10.54 — orientation caméra sans dépendance à look_at()
- Utilise `look_at_from_position()` pour l'orientation initiale et le suivi caméra.
- Le suivi vérifie que la caméra est dans l'arbre de scène avant de modifier sa transformation globale.

## V10.54 — fix caméra de démarrage Windows
- Ajout de la caméra à l'arbre de scène avant son orientation avec `look_at()`.
- Corrige l'avertissement `Node not inside tree` et garantit que la caméra regarde la zone de jeu au lancement.

# V10.54 — Correctifs runtime Godot 4.4
- Suppression de la propriété inexistante `Environment.fog_depth_enabled` ; le brouillard de profondeur est activé par `fog_enabled`.
- Affectation du mesh de poussière via `CPUParticles3D.mesh` (et non `draw_pass_1`, réservé à `GPUParticles3D`).
- Validation headless stricte conservée pour empêcher la publication d'un build avec erreurs runtime.

## V10.54 — Réparation du démarrage Godot
- Correction de trois erreurs GDScript bloquantes : comparaison de couleurs, orientation quaternion des câbles et code d'interface d'améliorations replacé dans des fonctions valides.
- Restauration des sept boutons d'amélioration dans le panneau de progression.
- La CI échoue maintenant explicitement si Godot signale une erreur GDScript pendant l'import ou le lancement réel de la scène.

## V10.54 — Correction du terrain de départ et test de lancement
- Correction d'un défaut géométrique : la rampe et sa collision s'arrêtaient avant la position initiale du rocher. Leur longueur passe à 12 000 unités, en conservant le même plan incliné et le même point de référence.
- Le test CI lance désormais réellement la scène pendant 120 images au lieu de s'arrêter après cinq.
- Cette correction cible le rocher qui tombait hors de la piste ; le rendu sur la machine Windows doit encore être confirmé en jeu.

## V10.54 — Poussée incarnée et fatigue visible
- Animation de Sisyphe désormais progressive : il entre et sort de l'effort avec une transition fluide au lieu de basculer instantanément entre deux poses.
- Inclinaison du corps, cadence des jambes et mouvement des bras réagissent à la vitesse physique réelle du rocher.
- Une endurance basse modifie sa posture pour rendre l'épuisement lisible ; au repos, une respiration discrète évite une silhouette figée.
- Animation procédurale légère, sans squelette, simulation de tissu ni calcul physique supplémentaire.

## V10.54
- Réglage de la brume de profondeur par biome pour mieux séparer premier plan, crêtes et horizon.
- Couleurs des reliefs lointains adaptées aux palettes des quatre régions.
- Aucun brouillard volumétrique ni lumière supplémentaire ; paramètres natifs de l'environnement Godot.

## V10.54
- Ajout de six formations montagneuses lointaines à silhouettes low-poly, recyclées au fil de l'ascension.
- Reliefs différenciés par biome avec matériaux partagés ; ombres désactivées sur ces meshes de fond.
- Nombre de formations et de meshes fixe : pas de génération continue pendant la partie.

# V10.54 — Minéraux et fractures du rocher
- Ajout de veines de fracture et de petits éclats de quartz fixés au rocher physique.
- Matériaux réutilisés pour les détails, sans éclairage dynamique supplémentaire ni coût de simulation.

# V10.54 — Tissu vivant et finition du personnage
- Ajout d’un pan d’écharpe arrière animé par le vent et le mouvement de poussée, avec une réaction renforcée pendant la poussée héroïque.
- Animation procédurale à faible coût : un seul mesh supplémentaire, sans squelette, simulation de tissu ni shader dédié.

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

## V10.54 — Héritage éternel des ascensions
- Ajout d’un compteur d’ascensions sauvegardé et affiché lors du prestige.
- Déblocage après le premier prestige de trois reliques permanentes achetables avec la faveur divine : Couronne du conquérant (+2 % force active/rang), Sablier des cycles (+2 % force passive/rang) et Tablette de mémoire (+2 % savoir/rang).
- Chaque relique possède cinq rangs, avec un coût croissant ; les bonus s’appliquent aussi aux gains hors ligne et survivent aux prestiges.
- Les anciennes sauvegardes restent compatibles : elles commencent avec zéro ascension comptabilisée et aucune relique.

## V10.54 — Longue ascension et événements garantis
- Cinq nouveaux serments de progression : 6 000, 7 500, 10 000, 12 500 et 15 000 mètres, avec récompenses croissantes.
- Trois événements supplémentaires : Les chaînes d’Atlas, La bibliothèque engloutie et Le jugement des immortels.
- Le gestionnaire d’événements parcourt désormais les événements non vus jusqu’à la zone atteinte et n’en déclenche qu’un à la fois. Les événements sautés pendant une progression hors ligne ne sont plus perdus ; ils se présentent successivement après chaque choix.
- La reprise d’une sauvegarde avancée déclenche le premier événement manquant.

## V10.54 — Tutoriel et paramètres
- Ajout d'un tutoriel de première partie avec commandes, ressources, améliorations, automatisation et prestige ; son affichage est mémorisé.
- Ajout de paramètres accessibles depuis la pause : ombres, mode fenêtré/plein écran et volume des effets sonores.
- Sauvegarde des préférences et garde de compatibilité pour l'exécution headless.

## V10.54 — Automatisations vivantes
- Animation procédurale des bras des aides mécaniques, avec des phases décalées.
- Ajout d'un bras animé pour le scribe afin de matérialiser sa production de savoir.
- Animations réalisées par transformées légères, sans squelette ni ressource externe.

## V10.54 — Cohérence de l’interface
- Correction du texte d’aide de l’arbre de compétences : quatre branches sont désormais annoncées, avec les sept compétences et le Panthéon.

## V10.54 — Dernier acte de l’ascension
- Ajout de deux événements mythologiques aux paliers de 4 500 m et 5 000 m.
- Récompenses alternatives en faveur divine, savoir, force ou automatisation.
- Ajout du serment final à 5 000 m avec récompenses dédiées.

## V10.54 — Feedback visuel de la capacité héroïque
- Intensification temporaire de la poussière et de sa couleur pendant la capacité.
- Animation corporelle accélérée et accentuée durant la poussée héroïque.

## V10.54 — Poussée héroïque
- Capacité active de 5 secondes : +80 % de force active et charge d’élan accélérée.
- Coût de 25 endurance, recharge de 35 secondes, déclenchement par MAJ ou bouton HUD.
- Recharge sauvegardée, décomptée hors ligne et réinitialisée au prestige.

## V10.54 — Maîtrises de spécialisation
- Ajout d’une maîtrise propre à chaque spécialisation, accessible à 1 000 m et achetable avec une ressource dédiée.
- Les effets modifient réellement la consommation d’endurance, la synergie des machines, les gains narratifs ou les bonus divins.
- La maîtrise est persistante dans la sauvegarde et réinitialisée lors du prestige.

# SISYPHUS – Journal des modifications

## V10.54 — Synergies et spécialisations
- Ajout de quatre spécialisations exclusives par ascension, disponibles à partir de 500 m : Champion, Ingénieur, Chroniqueur et Élu des dieux.
- Le choix est conservé dans la sauvegarde et réinitialisé lors d'un prestige, ce qui encourage à tester une autre orientation au cycle suivant.
- Ajout de six synergies croisées entre Force, Ingénierie, Savoir et Panthéon, avec bonus multiplicatifs réels.
- Les synergies sont affichées dans l'arbre et se débloquent automatiquement lorsque leurs prérequis de niveaux sont atteints.
- Les multiplicateurs s'appliquent à la simulation active, à la récupération, au savoir passif et aux gains hors ligne.
- Interface de l'arbre agrandie pour accueillir les choix de spécialisation et le récapitulatif des synergies.
- Compatibilité des anciennes sauvegardes conservée : toute sauvegarde sans spécialisation démarre avec un choix disponible dès 500 m.


## V10.54 — Première passe performance et rendu
- Rafraîchissement HUD limité à 10 Hz ; simulation, progression et physique restent indépendantes de cette fréquence.
- Mise à jour des propriétés de particules limitée à 10 Hz et conditionnée aux changements de valeur.
- Matériaux de décor partagés au sein de chaque biome, au lieu de créer des copies pour chaque repère.
- Ombres directionnelles activées et bornées à 85 unités ; caméra limitée à 300 unités de profondeur.
- Renderer Compatibility conservé pour éviter d'imposer un GPU plus récent avant d'avoir des benchmarks comparatifs.


## V10.54 — Branche permanente du Panthéon
- Ajout de trois bénédictions achetables avec la faveur divine : Zeus (+0,45 force active/niveau), Athéna (+0,05 savoir/s), Héphaïstos (+0,20 force passive/niveau).
- La faveur dépensée est suivie séparément de la faveur totale : les bonus globaux de prestige ne diminuent pas lorsqu'une bénédiction est achetée.
- Les bénédictions sont sauvegardées et persistent après chaque prestige ; leurs bonus sont réappliqués lors d'une nouvelle ascension.
- Les anciennes sauvegardes restent compatibles.


## V10.54 — Raccourcis de navigation
- La touche K ouvre ou ferme directement l'arbre de compétences.
- Échap ferme d'abord l'arbre ou les chroniques ouverts ; sinon, la touche conserve son rôle de pause.
- L'aide de commandes en jeu est actualisée.


## V10.54 — Écran dédié de l'arbre de compétences
- Remplacement de la liste d'améliorations par un bouton Progression qui ouvre un écran d'arbre dédié.
- Présentation en trois colonnes thématiques avec nœuds interactifs, connecteurs de prérequis, niveaux, effets, coûts et état de disponibilité.
- Les achats utilisent le système de compétences existant et conservent les sauvegardes précédentes.


## V10.54 — Premier véritable arbre de compétences
- Réorganisation des sept améliorations en trois branches : Force & Endurance, Ingénierie & Automatisation, Savoir & Mémoire.
- Ajout de prérequis entre les nœuds : la Méthode demande Bras niveau 2, la Récupération Bras niveau 1, les Assistants Atelier niveau 1, et les Treuils Atelier niveau 2 + Assistant niveau 1.
- Les achats verrouillés sont bloqués côté logique, pas seulement visuellement ; les infobulles expliquent les prérequis.
- Les niveaux déjà sauvegardés sont conservés et les anciennes sauvegardes restent compatibles.


## V10.54 — Journal des chroniques
- Ajout d'un panneau Chroniques accessible depuis l'interface.
- Historique des choix faits lors des huit événements narratifs et des prestiges.
- Conservation des 40 entrées les plus récentes, sauvegardées dans la sauvegarde JSON existante.
- Les anciennes sauvegardes restent compatibles : le journal démarre vide si aucune entrée n'existe.


## V10.54 — Événements mythologiques étendus
- Ajout de quatre événements narratifs entre 2 500 et 4 000 mètres : le Fleuve des ombres, la Forge sous la montagne, le Jugement d’Athéna et le Dernier banquet.
- Chaque choix apporte une conséquence durable ou immédiate : endurance, récupération, automatisation, force, savoir ou faveur divine.
- Les événements utilisent le système de sauvegarde existant afin de ne pas se répéter après rechargement.
- Agrandissement du panneau narratif pour accueillir les textes plus développés.


## V10.54 — Retour visuel de l'élan
- La poussière produite pendant la poussée devient progressivement plus dense avec l'élan.
- Sa teinte évolue du beige minéral vers un doré chaud, donnant un retour visuel immédiat sur la montée en puissance.


## V10.54 — Élan de poussée
- Ajout d'une jauge d'élan qui se charge progressivement pendant une poussée active.
- L'élan augmente la force de poussée jusqu'à un bonus maximal de 35 %, puis retombe progressivement au repos, à l'épuisement ou pendant les événements.
- La valeur est sauvegardée et restaurée ; elle revient à zéro lors d'un prestige.
- Ajout d'un indicateur HUD dédié et ajustement vertical des panneaux pour conserver la lisibilité.


## V10.54 — Pause physique fiable
- Le rocher rigide est désormais explicitement gelé pendant la pause : la gravité ne peut plus le faire dériver hors écran.
- La perte de focus de la fenêtre déclenche une pause automatique et coupe la poussée.
- La reprise réactive la simulation et sauvegarde l'état.


## V10.54 — Pause et sauvegarde manuelle
- Ajout d'une pause accessible avec Échap ou le bouton dédié.
- La simulation physique, la progression passive et la consommation/récupération d'endurance sont suspendues pendant la pause.
- Ajout d'une sauvegarde manuelle depuis le panneau de pause, avec confirmation visuelle.
- Reprise automatique de la sauvegarde lors de la fermeture du panneau.


## V10.54 — Interface adaptée aux petits écrans
- Le panneau de statistiques dispose maintenant de son propre espace vertical.
- Les commandes ne chevauchent plus les statistiques.
- Les améliorations sont placées dans une zone défilable pour rester accessibles sur les résolutions modestes.


## V10.54 — Préparation du build Windows
- Ajout d'un preset d'export Godot « Windows Desktop » en 64 bits.
- Ajout d'un workflow GitHub Actions manuel et déclenchable sur les changements du projet pour produire un exécutable et publier une archive en artefact.
- Le paquet Windows n'est pas déclaré prêt tant que le workflow d'export n'a pas été exécuté avec succès.


## V10.54 — Lisibilité des biomes
- Affichage permanent du nom de la zone traversée.
- Barre de progression vers le biome suivant, basée sur les seuils réels de 500 mètres.
- Le Seuil des Dieux est explicitement identifié comme dernière étape.
- Le nom et le descriptif du biome sont accessibles depuis le script de zone.


## V10.54 — Premiers retours sonores
- Génération procédurale de trois sons courts et originaux : achat, choix narratif et prestige.
- Les effets sont intégrés directement au projet, sans dépendance à des fichiers audio externes.
- Volume des effets volontairement modéré.


## V10.54 — Atmosphères évolutives
- Le ciel, l'horizon et les couleurs du sol lointain changent selon le biome.
- Brouillard, lumière ambiante et teinte/intensité du soleil sont adaptés aux quatre zones.
- L'atmosphère est restaurée correctement au chargement d'une sauvegarde et après un prestige.


## V10.54 — Silhouettes propres aux biomes
- Les Bois de l'Oubli disposent de conifères à plusieurs étages.
- Les Marches de Cendre reçoivent des aiguilles et éclats de basalte.
- Le Seuil des Dieux présente des colonnes et chapiteaux monumentaux.
- Le décor n'est plus reconstruit à chaque palier de 500 m si le biome n'a pas changé.


## V10.54 — Biomes visuellement différenciés
- Les stèles, arbres, rochers et brasiers adoptent une palette propre à chacune des quatre zones.
- Le sentier volcanique reçoit une légère émission lumineuse et une rugosité spécifique.
- Les repères sont reconstruits au changement de biome pour appliquer immédiatement la nouvelle palette.


## V10.54 — Lisibilité de la boucle incrémentale
- Ajout d'un indicateur clair de l'état de Sisyphe : poussée active, repos automatique ou épuisement.
- Ajout d'une barre montrant la progression vers le prochain éclat de pierre, obtenu tous les 100 mètres.
- Ces indicateurs sont actualisés avec les valeurs réelles de la progression.

## V10.54 — Correction des éclats hors ligne
- Après l'attribution des gains hors ligne, le prochain seuil d'éclats est recalculé à partir de la distance mise à jour.
- Évite que le premier cycle de jeu attribue une seconde fois les mêmes éclats.

## V10.54 — Alignement des personnages et machines sur la pente
- Recalage vertical de Sisyphe, des aides mécaniques, des treuils et du poste du scribe sur la surface inclinée.

## V10.54 — Recyclage des décors fiabilisé
- Les repères replacés simultanément reçoivent des positions distinctes.

## V10.54 — Décor vivant et caméra réglable
- Stèles, arbres morts, amas rocheux, brasiers et zoom caméra.

## V10.54 — Animation corporelle de Sisyphe
- Deux bras, deux jambes et animation procédurale de poussée.

## V10.54 — Rocher physique et montée continue
- Rocher RigidBody3D, collision sphérique, sentier incliné et progression mesurée sur le mouvement physique.

## V9.9 — Pente et suivi de caméra
- Sentier incliné, groupe suivi par la caméra et repères recalés sur la pente.

## V9.8 — Scribe et chroniques
- Production continue de savoir et poste de scribe visible, y compris hors ligne.

## V9.7 — Fiabilisation des automatisations
- Listes typées et poussée suspendue pendant les événements.

## V9.6 — Treuil de fortune
- Treuil visible avec tambour animé, achetable avec les éclats.

## V9.5 — Le premier retour du rocher
- Prestige à partir de 2 000 mètres ; faveur divine permanente.

## V9.4 — Premières aides mécaniques
- Aides visibles achetables avec le savoir, augmentant la production passive.

## V9.3 — Gains hors ligne
- Production passive hors ligne plafonnée à 8 heures.

## V9.2 — Fiabilisation de la boucle
- Entrée de poussée séparée de l'interface ; éclats et événements sauvegardés.

## V9.1
- Première représentation 3D, améliorations, événements et sauvegarde JSON.
- Archive V8 conservée.


## V10.54
- Ajout d'infobulles détaillées aux sept améliorations : effet exact du prochain niveau, niveau actuel/suivant et coût dans la ressource correspondante.
- Boutons d'amélioration élargis et extensibles dans le panneau défilant pour améliorer la lisibilité.


## V10.54
- Ajout de six serments d'ascension à 250, 750, 1 250, 1 750, 2 500 et 4 000 mètres.
- Chaque serment accorde une récompense en effort, savoir et/ou éclats de pierre ; la progression est visible dans le HUD.
- Les serments accomplis sont sauvegardés, les seuils franchis hors ligne sont attribués au chargement, et le prestige réinitialise les serments pour le cycle suivant.


## V10.54
- Enrichissement du modèle procédural de Sisyphe : tunique évasée, ceinture, boucle, ourlet, barbe, couronne de laurier et sandales.
- Conservation de l'animation de poussée existante et des points d'ancrage des bras/jambes.


## V10.54
- Déplacement du suivi des serments dans un panneau indépendant en haut à droite pour éviter la surcharge du panneau de statistiques.
- Affichage de la récompense exacte du prochain serment directement dans le panneau.
- Documentation et numéros de version synchronisés.


## V10.54
- Ajout d'un effet de poussière CPU au contact du rocher pendant les poussées actives.
- Les particules sont coupées lorsque Sisyphe cesse de pousser ou lorsque le jeu est en pause.


## V10.54
- Câbles dynamiques reliant les treuils au rocher ; rotation des tambours synchronisée avec la vitesse d'ascension.
