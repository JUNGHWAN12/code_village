extends RefCounted
## Progress: one save file per student. Works only inside user://test_progress/.

const ROOT: String = "user://test_progress"


func run(t: SceneTree) -> void:
	_wipe(ROOT)
	test_two_students_stay_apart(t)
	test_names(t)
	test_old_save(t)
	test_old_taken_once(t)
	test_next_level(t)
	test_broken_file(t)
	test_unfinished_write(t)
	test_write_fails(t)
	test_failed_write_keeps_the_record(t)
	test_two_windows(t)
	test_removed_in_another_window(t)
	test_nobody(t)
	test_read_only(t)
	test_remove_rename(t)
	test_remove_keeps_both_files(t)
	test_locks_skin_settings(t)
	test_code_text(t)
	_wipe(ROOT)
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "progress: the test folder is gone")


func _folder(name: String) -> String:
	return ROOT.path_join(name)


func _fresh(name: String) -> Progress:
	_wipe(_folder(name))
	return _reopen(name)


## What a new start of the game sees.
func _reopen(name: String) -> Progress:
	return Progress.new(_folder(name))


## A progress.cfg from before the student files. Returns its path.
func _old_file(name: String) -> String:
	_wipe(_folder(name))
	DirAccess.make_dir_recursive_absolute(_folder(name))
	var old := ConfigFile.new()
	old.set_value("meta", "last_level", 1)
	old.set_value("meta", "muted", true)
	old.set_value("meta", "robot_skin", 1)
	old.set_value("stars", "0", 2)
	old.set_value("stars", "1", 3)
	old.set_value("star_mask", "1", 7)
	old.set_value("code", "0", "move()\n")
	var path := _folder(name).path_join("progress.cfg")
	old.save(path)
	return path


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## Every file below `path` with its bytes.
func _bytes(path: String) -> Dictionary:
	var out := {}
	for sub in DirAccess.get_directories_at(path):
		out.merge(_bytes(path.path_join(sub)))
	for file in DirAccess.get_files_at(path):
		out[path.path_join(file)] = FileAccess.get_file_as_bytes(path.path_join(file))
	return out


## Counts save_failed: the returned array grows by one each time.
func _failures(p: Progress) -> Array:
	var seen: Array = []
	p.save_failed.connect(func() -> void: seen.append(true))
	return seen


func test_two_students_stay_apart(t: SceneTree) -> void:
	var p := _fresh("apart")
	var a := p.create_student("  민준 ")
	p.set_code(0, "move()")
	p.add_stars(0, 7)
	var b := p.create_student("서연")
	t._expect(a == "s001" and b == "s002" and p.student_name() == "서연" and p.student_id() == b, "progress: ids and names")
	t._expect(p.stars(0) == 0 and not p.has_own_code(0) and p.code(0) == Levels.ALL[0]["starter"], "progress: a new student starts empty")
	p = _reopen("apart")
	t._expect(p.student_id() == "", "progress: nobody is open at the start")
	t._expect(p.open_student(a) and p.student_name() == "민준" and p.star_mask(0) == 7 and p.code(0) == "move()", "progress: the first student kept everything")
	t._expect(p.students().map(func(s: Dictionary) -> String: return s["name"]) == ["민준", "서연"], "progress: last opened comes first")
	t._expect(_reopen("apart").students() == [{"id": a, "name": "민준", "stars": 3}, {"id": b, "name": "서연", "stars": 0}], "progress: the order and the stars are on the disk")
	t._expect(not p.open_student("s009") and p.student_id() == a, "progress: an unknown id opens nothing")


func test_names(t: SceneTree) -> void:
	var p := _fresh("names")
	p.create_student("민준")
	t._expect(p.name_problem(" ") == "이름을 적어 주세요.", "progress: empty name")
	t._expect(p.name_problem("가나다라마바사아자차카타파") == "이름은 12자까지 적을 수 있어요.", "progress: 13 letters")
	t._expect(p.name_problem("가나다라마바사아자차카타") == "", "progress: 12 letters")
	t._expect(p.name_problem("민준 ") == "이미 있는 이름이에요. 목록에서 고르거나 '2반 민준'처럼 적어 주세요.", "progress: same name")
	t._expect(p.create_student("민준") == "" and p.students().size() == 1, "progress: a taken name makes nothing")
	for odd: String in ["../a", "CON", "a/b:c*?", "[x]=\"1\"", "김 코딩"]:
		var id := p.create_student(odd)
		p = _reopen("names")
		t._expect(id != "" and p.open_student(id) and p.student_name() == odd, "progress: name %s survives" % odd)


func test_old_save(t: SceneTree) -> void:
	var old := _old_file("old")
	var before := FileAccess.get_file_as_bytes(old)
	var p := _reopen("old")
	t._expect(p.students().is_empty(), "progress: an old save is not a student yet")
	t._expect(p.old_save() == {"stars": 5}, "progress: the old save is offered")
	p.create_student("지우")
	t._expect(p.total_stars() == 0 and not p.old_save().is_empty(), "progress: a student may say no")
	p.create_student("민준", true)
	t._expect([p.star_mask(0), p.star_mask(1), p.code(0), p.last_level(), p.setting("muted", false)] == [3, 7, "move()\n", 1, true], "progress: the student who says yes takes it")
	p.create_student("서연", true)
	t._expect(p.total_stars() == 0 and p.old_save().is_empty(), "progress: it is taken only once")
	t._expect(FileAccess.get_file_as_bytes(old) == before, "progress: the old file is untouched")
	p = _reopen("old")
	p.open_student("s002")
	var saved := ConfigFile.new()
	saved.load(_folder("old").path_join("students/s002.cfg"))
	t._expect(p.total_stars() == 5 and saved.get_value("meta", "robot_skin") == 1 and saved.get_value("meta", "from_old") == true, "progress: what was taken is on the disk")


func test_old_taken_once(t: SceneTree) -> void:
	_old_file("once")
	var p := _reopen("once")
	p.create_student("민준", true)
	DirAccess.remove_absolute(_folder("once").path_join("settings.cfg"))
	p = _reopen("once")
	p.create_student("서연", true)
	t._expect(p.old_save().is_empty() and p.total_stars() == 0, "progress: taken once, also without settings.cfg")
	p.open_student("s001")
	p.remove_student()
	p = _reopen("once")
	p.create_student("지우", true)
	t._expect(p.old_save().is_empty() and p.total_stars() == 0, "progress: taken once, also when that student is removed")


func test_next_level(t: SceneTree) -> void:
	var o := Levels.order()
	var p := _fresh("next")
	p.create_student("민준")
	t._expect(p.next_level() == o[0], "turn: a new student")
	p.add_stars(o[0], 1)
	p.set_last_level(o[0])
	t._expect(p.next_level() == o[1], "turn: after the last solved one")
	p.set_unlock_all(true)
	p.set_last_level(o[9])
	t._expect(p.next_level() == o[9], "turn: the last opened, unsolved")
	p.set_unlock_all(false)
	t._expect(p.next_level() == o[1], "turn: the last opened is locked again")
	p.set_unlock_all(true)
	p.add_stars(o[9], 1)
	p.set_unlock_all(false)
	p.set_last_level(o[9])
	t._expect(p.unlocked(o[10]) and p.next_level() == o[10], "turn: skipped ahead, then locked again")
	p.add_stars(o[45], 1)
	p.set_last_level(o[45])
	t._expect(p.next_level() == o[1], "turn: nothing after it, back to the first unsolved")
	for i: int in o:
		p.add_stars(i, 1)
	t._expect(p.next_level() == o[45], "turn: everything solved")


func test_broken_file(t: SceneTree) -> void:
	_wipe(_folder("broken"))
	var path := _folder("broken").path_join("students/s001.cfg")
	_write(path, "[x\n")
	var p := _reopen("broken")
	t._expect(p.students().is_empty() and not FileAccess.file_exists(path), "progress: a broken file is no student")
	t._expect(FileAccess.get_file_as_string(path + ".broken") == "[x\n", "progress: it is kept as .broken")
	_write(path, "")  # what a power cut can leave behind
	t._expect(p.students().is_empty() and FileAccess.get_file_as_string(path + ".broken") == "[x\n" and FileAccess.file_exists(path + ".broken2"), "progress: a second broken file does not replace the first")
	t._expect(p.create_student("민준") == "s002", "progress: a broken file keeps its number")
	p.add_stars(0, 7)
	_write(_folder("broken").path_join("students/s002.cfg"), "[x\n")
	p.set_code(0, "move()")
	p = _reopen("broken")
	t._expect(p.open_student("s002") and p.star_mask(0) == 7 and p.code(0) == "move()", "progress: broken while playing, written again whole")
	t._expect(FileAccess.file_exists(_folder("broken").path_join("students/s002.cfg.broken")), "progress: and that broken file is kept too")


func test_unfinished_write(t: SceneTree) -> void:
	var p := _fresh("tmp")
	p.create_student("민준")
	p.add_stars(0, 7)
	var path := _folder("tmp").path_join("students/s001.cfg")
	DirAccess.rename_absolute(path, path + ".tmp")
	p = _reopen("tmp")
	t._expect(p.open_student("s001") and p.star_mask(0) == 7 and FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"), "progress: a finished .tmp alone is used")
	_write(path + ".tmp", "[meta]\n\nstudent=\"다른 이름\"\n")
	p = _reopen("tmp")
	t._expect(p.students().size() == 1 and p.students()[0]["name"] == "민준" and not FileAccess.file_exists(path + ".tmp"), "progress: next to a good file the .tmp goes away")


func test_write_fails(t: SceneTree) -> void:
	_wipe(_folder("fails"))
	_write(_folder("fails"), "in the way")
	var p := _reopen("fails")
	var failed := _failures(p)
	t._expect(p.create_student("민준") != "" and not failed.is_empty(), "progress: a failed write is reported")
	failed.clear()
	p.add_stars(0, 7)
	p.set_code(0, "move()")
	t._expect(failed.size() == 2 and p.code(0) == "move()" and p.stars(0) == 3, "progress: the game goes on without the disk")
	t._expect(p.students().size() == 1 and p.name_problem("민준") != "", "progress: the student is still in the list")
	DirAccess.remove_absolute(_folder("fails"))
	failed.clear()
	p.set_code(1, "turn_left()")
	p = _reopen("fails")
	t._expect(failed.is_empty() and p.open_student("s001") and p.star_mask(0) == 7 and p.code(0) == "move()" and p.code(1) == "turn_left()", "progress: the next write brings everything along")


func test_failed_write_keeps_the_record(t: SceneTree) -> void:
	var p := _fresh("keep")
	p.create_student("민준")
	p.add_stars(0, 7)
	var path := _folder("keep").path_join("students/s001.cfg")
	var before := FileAccess.get_file_as_bytes(path)
	DirAccess.make_dir_absolute(path + ".tmp")  # a folder where the .tmp belongs
	var failed := _failures(p)
	p.add_stars(1, 1)
	t._expect(failed.size() == 1 and FileAccess.get_file_as_bytes(path) == before, "progress: a failed write leaves the record alone")
	p.remove_student()
	t._expect(failed.size() == 2 and p.student_name() == "민준" and FileAccess.file_exists(path), "progress: unsaved stars are not removed with the student")
	DirAccess.remove_absolute(path + ".tmp")
	p.create_student("서연")
	p.open_student("s001")
	t._expect(p.star_mask(1) == 1, "progress: changing students tries the write again")


func test_two_windows(t: SceneTree) -> void:
	var one := _fresh("two")
	one.create_student("민준")
	one.set_code(0, "first")
	var two := _reopen("two")
	two.open_student("s001")
	var shown := two.code(0)
	one.add_stars(0, 7)
	two.add_stars(1, 1)
	one.set_code(0, "second")
	two.set_code(1, "other")
	two.set_code(0, shown)  # still in its editor, not edited there
	var p := _reopen("two")
	p.open_student("s001")
	t._expect(p.star_mask(0) == 7 and p.star_mask(1) == 1, "progress: two windows, both stars")
	t._expect(p.code(0) == "second" and p.code(1) == "other", "progress: two windows, each keeps the code it edited")


func test_removed_in_another_window(t: SceneTree) -> void:
	var one := _fresh("gone")
	one.create_student("민준")
	var two := _reopen("gone")
	two.open_student("s001")
	one.remove_student()
	two.add_stars(0, 7)
	var p := _reopen("gone")
	t._expect(p.students().is_empty() and p.restore_student("s001") and p.star_mask(0) == 7, "progress: removed in one window, the other still saves into it")


func test_nobody(t: SceneTree) -> void:
	var p := _fresh("nobody")
	p.set_code(0, "x")
	p.add_stars(0, 7)
	p.remove_student()
	t._expect(not DirAccess.dir_exists_absolute(_folder("nobody").path_join("students")), "progress: nobody open, nothing saved")
	p.set_code(0, "x")
	p.create_student("민준")
	t._expect(p.total_stars() == 0 and not p.has_own_code(0), "progress: a new student does not get what nobody did")


func test_read_only(t: SceneTree) -> void:
	var p := _fresh("read")
	p.create_student("민준")
	p.create_student("서연")
	_write(_folder("read").path_join("students/s007.cfg"), "[x\n")
	var before := _bytes(_folder("read"))
	p = Progress.new(_folder("read"), true)
	var failed := _failures(p)
	p.open_student("s001")
	p.add_stars(0, 7)
	p.set_code(0, "x")
	p.set_setting("muted", true)
	p.rename_student("지우")
	t._expect(p.stars(0) == 3 and p.code(0) == "x" and p.students().size() == 2, "progress: read only still plays")
	p.remove_student()
	p.create_student("하늘")
	t._expect(_bytes(_folder("read")) == before and failed.is_empty(), "progress: read only leaves every byte")


func test_remove_rename(t: SceneTree) -> void:
	var p := _fresh("remove")
	p.create_student("민준")
	t._expect(p.rename_student("서연") == "" and p.student_name() == "서연", "progress: rename")
	t._expect(p.rename_student("서연") == "" and p.rename_student("") == "이름을 적어 주세요.", "progress: rename to the same name, to nothing")
	p.create_student("지우")
	p.add_stars(0, 5)
	p.set_code(0, "move()")
	t._expect(p.rename_student("서연") != "" and p.student_name() == "지우", "progress: rename to a taken name")
	p.remove_student()
	t._expect(p.student_id() == "" and p.stars(0) == 0 and FileAccess.file_exists(_folder("remove").path_join("removed/s002.cfg")), "progress: a removed file is only moved")
	p = _reopen("remove")
	t._expect(p.students().map(func(s: Dictionary) -> String: return s["name"]) == ["서연"], "progress: the list after rename and remove")
	t._expect(p.create_student("하늘") == "s003", "progress: numbers are not used twice")
	t._expect(p.removed_id(" 지우") == "s002" and p.removed_id("서연") == "", "progress: a removed name is found")
	t._expect(p.restore_student("s002") and p.student_name() == "지우" and p.star_mask(0) == 5 and p.code(0) == "move()", "progress: a removed student comes back")
	t._expect(p.removed_id("지우") == "" and p.students()[0]["id"] == "s002" and not p.restore_student("s002"), "progress: and is in the list again")
	p.remove_student()
	p.create_student("지우")
	t._expect(not p.restore_student("s002") and p.removed_id("지우") == "s002", "progress: not while the name is taken")


func test_remove_keeps_both_files(t: SceneTree) -> void:
	var p := _fresh("both")
	p.create_student("민준")
	var there := _folder("both").path_join("removed/s001.cfg")
	_write(there, "[meta]\n\nstudent=\"다른\"\n")
	var before := _bytes(_folder("both"))
	var failed := _failures(p)
	p.remove_student()
	t._expect(failed.size() == 1 and p.student_id() == "s001" and _bytes(_folder("both")) == before, "progress: removing does not replace a removed file")
	t._expect(not p.restore_student("s001") and _bytes(_folder("both")) == before, "progress: restoring does not replace a student")


func test_locks_skin_settings(t: SceneTree) -> void:
	var o := Levels.order()
	var p := _fresh("locks")
	p.create_student("민준")
	t._expect(p.unlocked(o[0]) and not p.unlocked(o[1]), "progress: only the first level is open")
	p.always_open = [o[5]]
	t._expect(p.unlocked(o[5]) and not p.unlocked(o[6]), "progress: always_open")
	p.open_all = true
	t._expect(p.unlocked(o[45]) and not p.unlock_all(), "progress: open_all is not the student's setting")
	p.open_all = false
	t._expect(p.add_stars(o[0], 1) and not p.add_stars(o[0], 4) and p.star_mask(o[0]) == 5 and p.unlocked(o[1]), "progress: stars add up, the first one opens the next level")
	p.set_skin(1)
	t._expect(p.skin() == 0, "progress: a color that is not earned")
	for i in range(1, 6):
		p.add_stars(o[i], 7)
	p.set_skin(1)
	p.set_setting("fullscreen", true)
	p.set_unlock_all(true)
	p = _reopen("locks")
	p.open_student("s001")
	t._expect(p.skin() == 1 and p.unlock_all() and p.unlocked(o[45]), "progress: color and open levels are saved")
	p.create_student("서연")
	t._expect(p.skin() == 0 and not p.unlock_all() and p.setting("fullscreen", false) == true and p.setting("muted", false) == false, "progress: settings are per PC, the rest per student")
	var other := _reopen("locks")
	p.set_setting("muted", true)
	other.set_setting("fullscreen", false)
	p = _reopen("locks")
	t._expect(p.setting("muted", false) == true and p.setting("fullscreen", true) == false, "progress: two windows, both settings")
	_write(_folder("locks").path_join("settings.cfg"), "[x\n")
	p = _reopen("locks")
	p.open_student("s001")
	p = _reopen("locks")
	t._expect(p.students()[0]["id"] == "s001" and FileAccess.file_exists(_folder("locks").path_join("settings.cfg.broken")), "progress: broken settings are set aside")


func test_code_text(t: SceneTree) -> void:
	var text := "s = \"a\\n\" + 'b'\n\tprint(f\"{s}\")  # 한글 🍎 [x]=1 ; \\\n\n"
	var p := _fresh("text")
	var failed := _failures(p)
	p.create_student("민준")
	p.set_code(1, text)
	p.set_code(3, "")
	p = _reopen("text")
	p.open_student("s001")
	t._expect(p.code(1) == text and failed.is_empty(), "progress: code comes back letter by letter")
	t._expect(p.code(3) == "" and p.has_own_code(3), "progress: an emptied editor stays empty")
