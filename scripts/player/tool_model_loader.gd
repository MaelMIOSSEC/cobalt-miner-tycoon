class_name ToolModelLoader
extends RefCounted

## Chargeur centralisé et mis en cache des modèles .glb d'outils (3 niveaux par outil)
## et d'armes, avec résolution automatique des sous-nœuds animés ("Chisel", "Rotor",
## "Muzzle") et repli sécurisé si un asset venait à manquer.

static var _scene_cache: Dictionary = {}


static func instantiate_weapon(
	parent: Node3D,
	weapon: WeaponData,
	disable_shadows: bool = false
) -> Dictionary:
	if weapon == null:
		return {
			"root": null,
			"is_glb": false,
			"muzzle": null,
		}

	var packed: PackedScene = _load_cached_scene(weapon.model_path)
	if packed != null:
		var instance: Node = packed.instantiate()
		if instance is Node3D:
			var root: Node3D = instance as Node3D
			root.name = "WeaponSkin_%s" % weapon.weapon_id
			parent.add_child(root)
			if disable_shadows:
				_disable_shadows_recursive(root)
			var muzzle_node: Node3D = root.find_child("Muzzle", true, false) as Node3D
			return {
				"root": root,
				"is_glb": true,
				"muzzle": muzzle_node,
			}
		if is_instance_valid(instance):
			instance.queue_free()

	return {
		"root": null,
		"is_glb": false,
		"muzzle": null,
	}


static func instantiate_tool(
	parent: Node3D,
	tier: int,
	level: int,
	disable_shadows: bool = false
) -> Dictionary:
	var clamped_tier: int = clampi(tier, 1, ToolTierData.MAX_TIER)
	var clamped_level: int = clampi(level, 1, ToolTierData.MAX_TOOL_LEVEL)
	var model_path: String = ToolTierData.get_model_path(clamped_tier, clamped_level)

	var packed: PackedScene = _load_cached_scene(model_path)
	if packed != null:
		var instance: Node = packed.instantiate()
		if instance is Node3D:
			var root: Node3D = instance as Node3D
			root.name = "ToolSkin_T%d_L%d" % [clamped_tier, clamped_level]
			parent.add_child(root)
			if disable_shadows:
				_disable_shadows_recursive(root)
			var chisel_node: Node3D = root.find_child("Chisel", true, false) as Node3D
			var rotor_node: Node3D = root.find_child("Rotor", true, false) as Node3D
			var muzzle_node: Node3D = root.find_child("Muzzle", true, false) as Node3D
			return {
				"root": root,
				"is_glb": true,
				"chisel": chisel_node,
				"spinner": rotor_node,
				"muzzle": muzzle_node,
			}
		if is_instance_valid(instance):
			instance.queue_free()

	return _instantiate_procedural_fallback(parent, clamped_tier)


static func _load_cached_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is PackedScene:
		var scene: PackedScene = res as PackedScene
		_scene_cache[path] = scene
		return scene
	return null


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_disable_shadows_recursive(child)


static func _instantiate_procedural_fallback(parent: Node3D, tier: int) -> Dictionary:
	match tier:
		1:
			var shovel: Node3D = ShovelMeshBuilder.build_shovel(parent)
			return {
				"root": shovel,
				"is_glb": false,
				"chisel": null,
				"spinner": null,
				"muzzle": null,
			}
		2:
			var pickaxe: Node3D = PickaxeMeshBuilder.build_pickaxe(parent)
			return {
				"root": pickaxe,
				"is_glb": false,
				"chisel": null,
				"spinner": null,
				"muzzle": null,
			}
		3:
			var jh_parts: Dictionary = JackhammerMeshBuilder.build_jackhammer(parent)
			return {
				"root": jh_parts["root"] as Node3D,
				"is_glb": false,
				"chisel": jh_parts["chisel"] as Node3D,
				"spinner": null,
				"muzzle": null,
			}
		_:
			var drill_parts: Dictionary = DrillArmMeshBuilder.build_drill_arm(parent)
			return {
				"root": drill_parts["root"] as Node3D,
				"is_glb": false,
				"chisel": null,
				"spinner": drill_parts["spinner"] as Node3D,
				"muzzle": drill_parts["muzzle"] as Node3D,
			}
