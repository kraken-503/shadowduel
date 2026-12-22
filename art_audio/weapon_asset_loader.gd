extends Node

## Local weapon art from the user-provided Sengoku Pixel Pack.
## Textures are loaded from res:// once and are used for the loadout previews.

const WEAPON_FAMILIES := {
	"uchigatana": [
		"res://assets/sengoku/weapons/uchigatana_00.png",
		"res://assets/sengoku/weapons/uchigatana_01.png",
		"res://assets/sengoku/weapons/uchigatana_02.png",
		"res://assets/sengoku/weapons/uchigatana_03.png"
	],
	"naginata": [
		"res://assets/sengoku/weapons/naginata_00.png",
		"res://assets/sengoku/weapons/naginata_01.png",
		"res://assets/sengoku/weapons/naginata_02.png",
		"res://assets/sengoku/weapons/naginata_03.png"
	],
	"nodachi": [
		"res://assets/sengoku/weapons/nodachi_00.png",
		"res://assets/sengoku/weapons/nodachi_01.png",
		"res://assets/sengoku/weapons/nodachi_02.png",
		"res://assets/sengoku/weapons/nodachi_03.png"
	],
	"jitte": [
		"res://assets/sengoku/weapons/jitte_00.png",
		"res://assets/sengoku/weapons/jitte_01.png",
		"res://assets/sengoku/weapons/jitte_02.png",
		"res://assets/sengoku/weapons/jitte_03.png"
	]
}

const MANIFEST_PATH := "res://assets/sengoku/atlas_manifest.json"

var _textures: Dictionary = {}
var _weapon_metadata: Dictionary = {}

func _ready() -> void:
	_load_weapon_metadata()
	for family_key in WEAPON_FAMILIES.keys():
		var family := String(family_key)
		var texture_list: Array[Texture2D] = []
		for path_value in WEAPON_FAMILIES[family]:
			var texture := load(String(path_value)) as Texture2D
			if texture == null:
				push_error("Missing local Sengoku weapon texture: %s" % String(path_value))
			else:
				texture_list.append(texture)
		_textures[family] = texture_list

func get_texture(family: String, evolution_stage: int = 0) -> Texture2D:
	var texture_list: Array = _textures.get(family, [])
	if texture_list.is_empty():
		return null
	return texture_list[clampi(evolution_stage, 0, texture_list.size() - 1)] as Texture2D

func get_texture_for_style(style: int, evolution_stage: int = 0) -> Texture2D:
	match style:
		0:
			return get_texture("uchigatana", evolution_stage)
		1:
			return get_texture("naginata", evolution_stage)
		2:
			return get_texture("jitte", evolution_stage)
		4:
			return get_texture("nodachi", evolution_stage)
	return null

func get_family_for_style(style: int) -> String:
	match style:
		0:
			return "uchigatana"
		1:
			return "naginata"
		2:
			return "jitte"
		4:
			return "nodachi"
	return ""

func _load_weapon_metadata() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_error("Weapon metadata manifest is missing: %s" % MANIFEST_PATH)
		return
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open weapon metadata manifest.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Weapon metadata manifest is invalid JSON.")
		return
	var parsed_dictionary: Dictionary = parsed
	var weapons_value: Variant = parsed_dictionary.get("weapons", {})
	if typeof(weapons_value) == TYPE_DICTIONARY:
		_weapon_metadata = weapons_value

func _get_family_metadata(style: int) -> Dictionary:
	var family := get_family_for_style(style)
	var entries_value: Variant = _weapon_metadata.get(family, [])
	if typeof(entries_value) != TYPE_ARRAY:
		return {}
	var entries: Array = entries_value
	if entries.is_empty():
		return {}
	var first_value: Variant = entries[0]
	return first_value if typeof(first_value) == TYPE_DICTIONARY else {}

func get_grip_for_style(style: int) -> Vector2:
	var metadata := _get_family_metadata(style)
	var grip_value: Variant = metadata.get("grip", [])
	if typeof(grip_value) != TYPE_ARRAY:
		return Vector2.ZERO
	var grip: Array = grip_value
	if grip.size() < 2:
		return Vector2.ZERO
	return Vector2(float(grip[0]), float(grip[1]))

func get_target_length_for_style(style: int) -> float:
	return float(_get_family_metadata(style).get("target_length", 0.0))
