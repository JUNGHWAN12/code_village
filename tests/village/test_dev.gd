extends RefCounted
## The dev flags --sheet and --measure (the older ones are tested in test_game.gd). Saves nothing.

const MAIN := preload("res://scripts/main.gd")
const ROOT := "user://test_dev"


func run(t: SceneTree) -> void:
	test_levels(t)
	test_measure(t)
	test_no_sheet(t)
	t.done()


func test_levels(t: SceneTree) -> void:
	t._expect(MAIN.dev_levels("3,6,24") == ([2, 5, 23] as Array[int]), "dev: numbers become indexes")
	t._expect(MAIN.dev_levels("17, 45") == ([32, 39] as Array[int]), "dev: also where they are not one apart")
	t._expect(MAIN.dev_levels("all") == Array(Levels.order(), TYPE_INT, "", null), "dev: all levels in play order")
	t._expect(MAIN.dev_levels("99,a").is_empty(), "dev: no level for a wrong number or a word")
	t._expect(MAIN.dev_levels("0,-1,,").is_empty(), "dev: nor below the first one")


func test_measure(t: SceneTree) -> void:
	var said := _play(["--level=3", "--measure=1"])
	var numbers := RegEx.create_from_string("DEV fps avg=[0-9.]+ worst=[0-9.]+ms open=[0-9]+ms")
	t._expect(numbers.search(said) != null, "dev: --measure tells the speed")
	t._expect(not said.contains("SCRIPT ERROR") and not said.contains("ObjectDB instances"), "dev: and closes by itself, with nothing left over")
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "dev: the test folder is gone")


func test_no_sheet(t: SceneTree) -> void:
	for flag: String in ["--sheet=99", "--sheet"]:
		var lines := Array(_play([flag]).split("\n")).filter(func(line: String) -> bool: return line.begins_with("DEV "))
		t._expect(lines.size() == 1 and lines[0].contains("no such level"), "dev: %s says why there are no pictures %s" % [flag, lines])


## Starts the game itself, in a user folder of its own. Returns what it printed.
func _play(flags: PackedStringArray) -> String:
	var folder := ProjectSettings.globalize_path(ROOT)
	var out := []
	var before := {}
	for name: String in ["APPDATA", "XDG_DATA_HOME"]:
		before[name] = OS.get_environment(name)
		OS.set_environment(name, folder)
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--quit-after", "3000", "--"]) + flags, out, true)
	for name: String in before:
		if before[name] == "":
			OS.unset_environment(name)
		else:
			OS.set_environment(name, before[name])
	_wipe(ROOT)
	return out[0].replace("\r", "")


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
