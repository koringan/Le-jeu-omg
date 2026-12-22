# Ateliers des gardiens

Statues des quatre gardiens, façonnées hors ligne puis chargées telles quelles par `scripts/guardian_statues.gd`
(sortie : `SISYPHUS_V9_2/assets/guardians`). Python 3.13 : `pip install bpy numpy scipy scikit-image pillow`.

| Script | Rôle |
|---|---|
| `atlas_corps.py`, `drape.py`, `atlas.py` | corps du kit posé un genou à terre, tête scannée, pagne simulé (30 s) |
| `atlas_fin.py`, `ciel.py` | roche, ceinture, une seule planche de textures ; sphère céleste (étoiles à peu près à leur vraie place) |
| `cerbere.py` | sculpture par champs de distance (`sdf.py`), allégée et cuite (2 min) |
| `athena.py` | marbre repeint, lance et bouclier |
| `tartare.py` | reine enchaînée, lampes |
| `socle.py` | socle, frise de méandres, noms grecs |
| `patine.py` | bronze, basalte, calcaire : couleurs peintes d'après l'ombre, les arêtes et la position |

Ordre pour Atlas : `atlas.py` puis `atlas_fin.py` ; les autres sont indépendants. Variables : `SCANS` = dossier
`Assets/ThreeDScans` de github.com/keijiro/ThreeDScans ; `GOTHIQUE` = dossier contenant `gothic_statue/gothic_statue.gltf`
et les cartes 2K `gothic_Diffuse.jpg`, `gothic_nor_gl.jpg`, `gothic_arm.jpg` (polyhaven.com/a/gothic_statue) ;
`TRAVAIL` = brouillons et planches d'aperçu. Après une régénération, relancer l'import de l'éditeur Godot.
