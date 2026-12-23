extends RefCounted
func run(t: SceneTree) -> void:
	var found: PackedStringArray = t._scripts("res://scripts")
	t._expect("res://scripts/main.gd" in found, "harness: finds scripts")
	DirAccess.make_dir_recursive_absolute("user://test_harness/sub")
	FileAccess.open("user://test_harness/sub/a.gd", FileAccess.WRITE).close()
	t._expect(t._scripts("user://test_harness") == PackedStringArray(["user://test_harness/sub/a.gd"]), "harness: looks into subfolders")
	DirAccess.remove_absolute("user://test_harness/sub/a.gd")
	DirAccess.remove_absolute("user://test_harness/sub")
	DirAccess.remove_absolute("user://test_harness")
