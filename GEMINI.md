# Règles du projet — Mine de Cobalt (Godot 4.7.2 / GDScript)

## 1. Contexte & Boucle de Jeu
- **Concept** : Jeu 3D d'extraction, d'automatisation et de gestion économique. Le joueur est enfermé dans une plaine clôturée qu'il exploite et dégrade progressivement pour atteindre **1 000 000 €** et acheter sa liberté.
- **Mécaniques clés** :
  - **Minage & Terrain** : Terrain déformable en *Marching Cubes* (surface herbeuse → carrière rocheuse/polluée) et outils évolutifs (Pelle, Pioche, Marteau-piqueur, Bras foreuse, Gant de Thanos, chacun sur 3 niveaux).
  - **Économie & Raffinage** : Vente directe de minerai brut (rapide, peu rentable) ou traitement en raffinerie pour retirer la gangue/impuretés (plus cher, mais augmente la pollution/dégradation).
  - **Automatisation & Logistique** : Robots humanoïdes, foreuses, baggers, répartiteurs et raffineries reliés par des câbles (`Path3D` + géométrie légère).
  - **Pression économique** : Taxe périodique (loyer, eau, vivres) payable aux geôliers sous peine de sanction (saisie ou malus).

## 2. Moteur, Syntaxe & Travail en Équipe (Git à 3)
- **Godot 4.7.2 uniquement** : Toujours écrire du GDScript strictement typé (`var speed: float = 5.0`, `var items: Array[String] = []`), sans aucune syntaxe Godot 3 (`KinematicBody`, `Spatial`, `move_and_slide(vel)`).
- **Découplage & Modularité** :
  - Séparer strictement les données (`Resource` `.tres` avec `class_name`, ex. `MachineData`, `ToolData`), la logique terrain, les machines, le joueur et l'UI.
  - Utiliser des signaux (ou un Autoload `EventBus` / `GameManager`) pour communiquer entre l'UI et le monde 3D afin d'éviter les conflits de fusion sur les `.tscn`.
  - Arborescence standard : `res://scenes/`, `res://scripts/`, `res://resources/`, `res://assets/models/`, `res://assets/icons/`, `res://assets/audio/`, `res://shaders/`.
- **Workflow Git (Git Flow)** :
  - Branches principales : `main` (production / versions stables) et `develop` (branche d'intégration). Ne jamais développer directement sur `main`.
  - Branches de travail : `feature/<nom>` (créées depuis `develop`, fusionnées dans `develop`), `release/<version>` (préparation de version depuis `develop`, fusionnée dans `main` et `develop`), `hotfix/<nom>` (correctif urgent depuis `main`, fusionné dans `main` et `develop`) et `support/<nom>`.

## 3. Gestion des Assets (Hybride Procédural + Blender)
- **Terrain** : Toujours généré de manière procédurale par code via `ArrayMesh` (Marching Cubes) sans assets externes.
- **Modèles 3D, UI & Audio** : L'importation et le référencement d'assets externes sont autorisés uniquement depuis les dossiers dédiés (`res://assets/models/` en `.glb`, `res://assets/icons/` en `.png`, `res://assets/audio/` en `.ogg` ou `.wav`).
- **Sécurité des chemins** : Ne jamais inventer un chemin d'asset qui n'existe pas encore sur le disque. Si un `.glb` Blender n'est pas encore présent, créer un nœud enfant temporaire nommé `VisualPlaceholder` facile à remplacer.
- **Matériaux** : Privilégier des matériaux légers (`StandardMaterial3D` mats/satinés ou palette de couleurs partagée) sans textures haute résolution lourdes.

## 4. Performance (Marching Cubes & PC Modestes / Intel UHD)
- **Terrain Marching Cubes** :
  - Construire les meshes de chunks via `ArrayMesh` avec des `PackedVector3Array` / `PackedColorArray` (éviter `SurfaceTool` en boucle serrée).
  - Ne recalculer que les chunks modifiés (`dirty`) et les chunks voisins si la sphère de minage touche une bordure.
  - Utiliser des chunks de taille modérée (`12x12x12` ou `16x16x16`) et des tables de lookup dans un script dédié (`marching_cubes_tables.gd`).
- **Rendu & Physique** :
  - Cible matérielle : 60 FPS sur GPU intégré (type Intel UHD Graphics, moteur de rendu `Mobile` ou `Forward+` allégé).
  - Utiliser `MultiMeshInstance3D` pour les éléments répétés en grand nombre (arbres, cailloux, débris, drones).
  - Privilégier des collisions primitives simples (`BoxShape3D`, `CapsuleShape3D`, `SphereShape3D`) sur les machines et décors plutôt que des collisions *trimesh* complexes.

## 5. Direction Artistique & UI (Style *Moon Sweepers*)
- **Palette & Ambiance** : Style maquette industrielle chaleureuse et lisible — gris ardoise mat (`#1E2024`), accents cuivre/ambre chantier (`#F59E0B`), bleu cobalt électrique pour la ressource clé, lumière solaire chaude et ombres douces.
- **HUD en jeu minimaliste et fondu** :
  - **Interdiction d'ajouter de gros panneaux opaques** dans les coins qui masquent l'écran.
  - Les compteurs (argent, profondeur, outil, timer de taxe) doivent flotter directement sur l'image avec une ombre portée / contour net (`outline_size = 2`) et de petites pastilles de touches (`[E]`, `[F]`, `[G]`) compactes.
- **Menus & Popups** : Centraliser les styles dans une ressource `Theme` (`StyleBoxFlat` sans bordures lourdes, transitions fluides via `Tween`).

## 6. Intégrité des Scènes
- Toujours vérifier que les chemins de nœuds (`@onready`), les groupes et les signaux existent réellement avant de valider un jalon.