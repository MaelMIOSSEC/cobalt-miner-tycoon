# Règles du projet Godot 4.7.2 (GDScript)

- **Moteur & Syntaxe** : Toujours écrire du GDScript strictement typé (`var speed: float = 5.0`) compatible **Godot 4.7.2** (jamais de syntaxe Godot 3 comme `KinematicBody`, `Spatial`, `move_and_slide(vel)`).
- **Zéro asset externe** : Ne jamais référencer de fichiers `.glb`, `.obj`, `.png`, `.ogg` ou `.wav`. Tous les visuels utilisent des meshes générés par code (`ArrayMesh`, primitives) et des `StandardMaterial3D` (ou shaders simples) avec couleurs de sommets / matériaux procéduraux.
- **Performance Terrain (Marching Cubes)** :
  - Construire les meshes de chunks via `ArrayMesh` avec des `PackedVector3Array` / `PackedColorArray` (éviter `SurfaceTool` en boucle serrée pour garder de bons FPS).
  - Ne recalculer que les chunks modifiés (`dirty`) et les chunks voisins si la sphère de minage touche une bordure.
  - Utiliser des chunks de taille modérée (`12x12x12` ou `16x16x16`) et des tables de lookup Marching Cubes dans un script dédié (`marching_cubes_tables.gd`).
- **Intégrité des scènes** : Toujours vérifier que les chemins de nœuds (`@onready`), les groupes et les signaux existent réellement avant de valider un jalon.
- **Modularité** : Séparer clairement les données (ressources `.tres` / classes de config), la logique terrain, le joueur et l'interface utilisateur.
