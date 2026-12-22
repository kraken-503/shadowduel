extends SceneTree

const MAIN_SCRIPT_PATH := "res://ui/main.gd"
const ROUND_AUDIO_DIR := "res://assets/audio/myinstants/"

func _initialize() -> void:
	var source := FileAccess.get_file_as_string(MAIN_SCRIPT_PATH)
	assert(not source.is_empty(), "Main script must be readable")
	assert(not source.contains("combo_voice_player"), "Combo voice player must be removed")
	assert(not source.contains("special_combo_voice_player"), "Special-combo voice player must be removed")
	assert(not source.contains("_play_combo_announcement"), "Combo voice announcement function must be removed")
	assert(source.contains("assets/audio/myinstants/round_%d.mp3"), "Round MP3 paths must be wired into round announcements")
	assert(source.contains("current_round_uses_myinstants_audio"), "Myinstants clips must suppress duplicate FIGHT fallback audio")

	var main_script := load(MAIN_SCRIPT_PATH) as Script
	assert(main_script != null, "Main script must parse as a GDScript resource")

	for round_index in range(1, 4):
		var audio_path := ROUND_AUDIO_DIR + "round_%d.mp3" % round_index
		if ResourceLoader.exists(audio_path):
			var audio_stream := load(audio_path)
			assert(audio_stream is AudioStreamMP3, "Installed round audio must import as AudioStreamMP3: %s" % audio_path)

	print("Round audio smoke test passed. Myinstants MP3s are optional local files; absent files use the OGG fallback.")
	quit(0)
