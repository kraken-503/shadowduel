extends SceneTree

const MAIN_SCRIPT_PATH := "res://ui/main.gd"
const MYINSTANTS_CLASH_PATH := "res://assets/audio/myinstants/weapon_clash.mp3"
const FALLBACK_CLASH_PATH := "res://assets/audio/weapon_clash_fallback.ogg"
const OLD_CLASH_PATH := "res://assets/audio/parry.ogg"

func _initialize() -> void:
	var source := FileAccess.get_file_as_string(MAIN_SCRIPT_PATH)
	assert(not source.is_empty(), "Main script must be readable")
	assert(source.contains("assets/audio/myinstants/weapon_clash.mp3"), "Myinstants clash MP3 must be preferred when installed")
	assert(source.contains("assets/audio/weapon_clash_fallback.ogg"), "Original metallic clash fallback must be wired")
	assert(source.contains("clash_player.play()"), "Weapon-clash player must be triggered")
	assert(not source.contains("block_player"), "Legacy block/clash player reference must be removed")
	assert(not source.contains("parry.ogg"), "Legacy parry/clash audio path must be removed")
	assert(FileAccess.file_exists(FALLBACK_CLASH_PATH), "Original weapon-clash fallback asset must exist")
	assert(not FileAccess.file_exists(OLD_CLASH_PATH), "Old parry.ogg clash asset must not remain")

	var main_script := load(MAIN_SCRIPT_PATH) as Script
	assert(main_script != null, "Main script must parse as a GDScript resource")
	var fallback_stream := load(FALLBACK_CLASH_PATH) as AudioStream
	assert(fallback_stream != null, "Weapon-clash fallback must import as an AudioStream")
	if ResourceLoader.exists(MYINSTANTS_CLASH_PATH):
		var myinstants_stream := load(MYINSTANTS_CLASH_PATH) as AudioStream
		assert(myinstants_stream != null, "Installed Myinstants MP3 must import as an AudioStream")
	print("Weapon clash audio smoke test passed. Optional Myinstants MP3 takes priority; original OGG fallback is bundled.")
	quit(0)
