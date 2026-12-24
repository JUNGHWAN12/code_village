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
	await test_silent_files(t)
	t.done()


## A test file that stops before t.done(), or checks nothing, is a failure of its own.
func test_silent_files(t: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute("user://test_harness")
	var cases := {
		"cut": "\tt._expect(true, \"one\")\n\tif true:\n\t\treturn\n\tt.done()\n",
		"empty": "\tt.done()\n",
		"whole": "\tt._expect(true, \"one\")\n\tt.done()\n",
	}
	for name: String in cases:
		var path := "user://test_harness/%s.gd" % name
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("extends RefCounted\nfunc run(t: SceneTree) -> void:\n" + cases[name])
		file.close()
		var checks: int = t._checks
		var failures: int = t._failures
		t._quiet = true  # its FAIL is expected
		await t._run_village(path)
		t._quiet = false
		var added: int = t._failures - failures
		t._checks = checks
		t._failures = failures
		t._expect(added == (0 if name == "whole" else 1), "harness: %s test file, %d failures" % [name, added])
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://test_harness")
