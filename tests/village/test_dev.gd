extends RefCounted
## The dev flags --sheet and --measure (the older ones are tested in test_game.gd). Saves nothing.

const MAIN := preload("res://scripts/main.gd")
const ROOT := "user://test_dev"


func run(t: SceneTree) -> void:
	test_levels(t)
	test_measure(t)


func test_levels(t: SceneTree) -> void:
	t._expect(MAIN.dev_levels("3,6,24") == ([2, 5, 23] as Array[int]), "dev: numbers become indexes")
	t._expect(MAIN.dev_levels("17, 45") == ([32, 39] as Array[int]), "dev: also where they are not one apart")
	t._expect(MAIN.dev_levels("all") == Array(Levels.order(), TYPE_INT, "", null), "dev: all levels in play order")
	t._expect(MAIN.dev_levels("99,a").is_empty(), "dev: no level for a wrong number or a word")
	t._expect(MAIN.dev_levels("0,-1,,").is_empty(), "dev: nor below the first one")


## Starts the game itself, in a user folder of its own.
func test_measure(t: SceneTree) -> void:
	var folder := ProjectSettings.globalize_path(ROOT)
	var out := []
	var before := {}
	for name: String in ["APPDATA", "XDG_DATA_HOME"]:
		before[name] = OS.get_environment(name)
		OS.set_environment(name, folder)
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit-after", "3000", "--",
			"--level=3", "--measure=1"], out, true)
	for name: String in before:
		if before[name] == "":
			OS.unset_environment(name)
		else:
			OS.set_environment(name, before[name])
	var numbers := RegEx.create_from_string("DEV fps avg=[0-9.]+ worst=[0-9.]+ms open=[0-9]+ms")
	t._expect(numbers.search(out[0]) != null, "dev: --measure tells the speed")
	t._expect(not out[0].contains("SCRIPT ERROR") and not out[0].contains("ObjectDB instances"), "dev: and closes by itself, with nothing left over")
	_wipe(ROOT)
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "dev: the test folder is gone")


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
