extends RefCounted
## GameFiles waits for a file that cannot be read for a moment. The broken file prints errors on purpose.

const ROOT := "user://test_files"
const PICTURE := "[gd_resource type=\"Gradient\" format=3]\n\n[resource]\noffsets = PackedFloat32Array(0, 0.25, 1)\ncolors = PackedColorArray(0, 0, 0, 1, 1, 0, 0, 1, 1, 1, 1, 1)\n"


func run(t: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var path := ROOT.path_join("late.tres")
	var writer := _write_later(path, "", PICTURE)
	var found := GameFiles.fetch(path) as Gradient
	writer.wait_to_finish()
	t._expect(found != null and found.offsets.size() == 3, "files: waits for a resource that cannot be read yet")
	var text_path := ROOT.path_join("late.txt")
	writer = _write_later(text_path, "", "{}")
	t._expect(GameFiles.text(text_path) == "{}", "files: and for a text")
	writer.wait_to_finish()
	var begin := Time.get_ticks_msec()
	var nothing := GameFiles.fetch(ROOT.path_join("none.tres")) == null and GameFiles.text(ROOT.path_join("none.txt")) == ""
	var took := Time.get_ticks_msec() - begin
	t._expect(nothing and took < GameFiles.TRIES * GameFiles.WAIT_MSEC / 2, "files: does not wait for a file that is not there (%d ms)" % took)
	path = ROOT.path_join("never.tres")
	_write(path, "")
	for i in 2:
		begin = Time.get_ticks_msec()
		GameFiles.fetch(path)
		took = Time.get_ticks_msec() - begin
		t._expect((took > 2500) == (i == 0), "files: a file that never comes is waited for once (%d ms)" % took)
	_write(path, PICTURE)
	t._expect(GameFiles.fetch(path) != null, "files: and it is found when it is there after all")
	for name in DirAccess.get_files_at(ROOT):
		DirAccess.remove_absolute(ROOT.path_join(name))
	DirAccess.remove_absolute(ROOT)
	t.done()


func _write_later(path: String, now: String, later: String) -> Thread:
	_write(path, now)
	var thread := Thread.new()
	thread.start(func() -> void:
		OS.delay_msec(250)
		_write(path, later))
	return thread


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
