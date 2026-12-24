extends "res://tests/game_kit.gd"
## The whole game in its real scene: when it saves, and what happens when it cannot. Mostly waiting on the real clock.

const FileLock := preload("res://tests/file_lock.gd")
const NOT_SAVED := "저장하지 못했어요. 선생님께 알려 주세요."


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_closed_in_a_run(t)
	await test_not_saved(t)
	if FileLock.works:
		await test_locked_at_the_start(t)
	await test_saved_while_typing(t)
	await test_saved_again(t)
	await test_run_save_tried_again(t)
	await test_retries_get_rarer(t)
	test_dev_flags(t)
	await _end(t)
	t.done()


func test_closed_in_a_run(t: SceneTree) -> void:
	await _start(t, "closed")
	await _open(t, STEP_3, "move()\n# 끝\n")
	_main.start_run(false)
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("closed", STEP_3) == "move()\n# 끝\n", "game: closed in a run, the code is there")
	await _until_done(t)
	_main.screen.code.text = "turn_left()\n"
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("closed", STEP_3) == "turn_left()\n", "game: also code that never ran")


func _saved(folder: String, index: int) -> String:
	var p := Progress.new(_root.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.code(index)


func test_not_saved(t: SceneTree) -> void:
	await _start(t, "blocked")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	# A folder where the unfinished file goes: nothing can be written.
	var path: String = _root.path_join("blocked/students/%s.cfg.tmp" % _main.progress.student_id())
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	var count := [0]
	_main.progress.save_failed.connect(func() -> void: count[0] += 1)
	await _main.start_run(false)
	t._expect(count[0] >= 2 and _log().count(NOT_SAVED) == 1, "game: %d failed writes, one message" % count[0])
	t._expect(_robot().cell == Vector2(_main._world.goal) and _main.progress.star_mask(STEP_3) == 7, "game: and the run goes on")
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)
	await _main.start_run(false, true)
	t._expect(_log().count(NOT_SAVED) == 1 and _saved("blocked", STEP_3) == Levels.ALL[STEP_3]["solution"], "game: later it is saved after all")


## The record of the student cannot be read when the game starts.
func test_locked_at_the_start(t: SceneTree) -> void:
	await _start(t, "locked")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	await _main.start_run(false, true)
	await _close()
	var before := _bytes(_root.path_join("locked"))
	var path := _root.path_join("locked/students/s001.cfg")
	var lock := FileLock.new(path, 60000)
	await _start(t, "locked")
	t._expect(_main.progress.student_id() == "" and _log().contains("저장된 기록을 지금 열 수 없어요"), "game: a locked record is told -> %s" % _main.screen.code.log_text())
	t._expect(_main.screen.code.log_text().contains("선생님"), "game: and that is the last message")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	await _main.start_run(false, true)
	t._expect(_robot().cell == Vector2(_main._world.goal) and _log().count(NOT_SAVED) == 1, "game: it can be played, and says that it does not save")
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _close()
	lock.free_it(path)
	t._expect(_bytes(_root.path_join("locked")) == before, "game: nothing was written")
	await _start(t, "locked")
	t._expect(_main.progress.students().size() == 1 and _main.progress.star_mask(STEP_3) == 7 and _main.screen.code.text == Levels.ALL[STEP_3]["solution"], "game: the next start has the student with everything")
	lock = FileLock.new(path, 500)
	await _start(t, "locked")
	t._expect(_main.progress.star_mask(STEP_3) == 7, "game: a short lock is not noticed")
	lock.free_it(path)


func test_saved_while_typing(t: SceneTree) -> void:
	await _start(t, "typing")
	await _open(t, STEP_3, "")
	var edit: CodeEdit = _main.screen.code.edit
	edit.insert_text_at_caret("move()")
	await _frames(t, 2)
	t._expect(_saved("typing", STEP_3) == "", "game: not saved with every letter")
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t._expect(_saved("typing", STEP_3) == "move()", "game: saved when the window loses the focus")
	var file: String = _root.path_join("typing/students/s001.cfg.bak")
	var backup := FileAccess.get_file_as_bytes(file)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t._expect(FileAccess.get_file_as_bytes(file) == backup, "game: but not again without a change")
	edit.insert_text_at_caret("\npick()")
	await t.create_timer(1.5).timeout
	edit.insert_text_at_caret("\nmove()")
	await t.create_timer(_main.AUTOSAVE_SECONDS - 1.0).timeout
	t._expect(_saved("typing", STEP_3) == "move()", "game: not while the player types")
	await t.create_timer(1.5).timeout
	t._expect(_saved("typing", STEP_3) == "move()\npick()\nmove()", "game: some seconds after the last letter")
	# On the way to #unlock, which gives the code back afterwards.
	for text: String in ["", "#unl"]:
		edit.select_all()
		edit.insert_text_at_caret(text) if text != "" else edit.delete_selection()
		await _frames(t, 2)
		_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		t._expect(_saved("typing", STEP_3) == "move()\npick()\nmove()", "game: \"%s\" is not saved by itself" % text)
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("typing", STEP_3) == "#unl", "game: but on closing")


## A save that failed while nobody types is tried again by itself.
func test_saved_again(t: SceneTree) -> void:
	await _start(t, "again")
	await _open(t, STEP_3, "")
	var path: String = _root.path_join("again/students/%s.cfg.tmp" % _main.progress.student_id())
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	var count := [0]
	_main.progress.save_failed.connect(func() -> void: count[0] += 1)
	_main.screen.code.edit.insert_text_at_caret("move()")
	await t.create_timer(_main.AUTOSAVE_SECONDS * 2.0 + 0.5).timeout
	t._expect(count[0] >= 2 and _log().count(NOT_SAVED) == 1, "game: tried %d times, one message" % count[0])
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)
	await t.create_timer(_main.RETRY_SECONDS[1] + 0.5).timeout
	t._expect(_saved("again", STEP_3) == "move()", "game: saved without another letter")


## Every failed write of the record is tried again, not only the autosave's.
func test_run_save_tried_again(t: SceneTree) -> void:
	await _start(t, "rerun")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	var path := _block_saves("rerun")
	await _main.start_run(false, true)
	_unblock_saves(path)
	_main.screen.code.text = ""  # what is waiting is written, not what the editor shows now
	await t.create_timer(_main.RETRY_SECONDS[0] + 0.5).timeout
	t._expect(_saved("rerun", STEP_3) == Levels.ALL[STEP_3]["solution"], "game: the code of a run is saved later")
	t._expect(_stars("rerun", STEP_3) == 7, "game: and its stars")
	# Only the stars fail: the code is on the disk already.
	await _start(t, "stars")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main._save_code()
	path = _block_saves("stars")
	await _main.start_run(false, true)
	_unblock_saves(path)
	t._expect(_stars("stars", STEP_3) == 0, "game: the stars are not on the disk")
	await t.create_timer(_main.RETRY_SECONDS[0] + 0.5).timeout
	t._expect(_stars("stars", STEP_3) == 7, "game: the stars are saved later")


func test_retries_get_rarer(t: SceneTree) -> void:
	await _start(t, "rarer")
	await _open(t, STEP_3, "")
	var path := _block_saves("rarer")
	_main.screen.code.text = "move()"
	_main._save_code()
	await _frames(t, 2)
	var waits: Array = []
	for i in 5:
		waits.append(roundi((_main._retry_at - Time.get_ticks_msec()) / 1000.0))
		_main._retry_at = 1  # now
		await _frames(t, 2)
	t._expect(waits == [3, 6, 12, 24, 24], "game: retries after %s s" % [waits])
	_unblock_saves(path)
	_main._retry_at = 1
	await _frames(t, 3)
	t._expect(_saved("rarer", STEP_3) == "move()" and _main._retry_at == 0, "game: written, and nothing more to try")
	path = _block_saves("rarer")
	_main.screen.code.text = "pick()"
	_main._save_code()
	await _frames(t, 2)
	t._expect(roundi((_main._retry_at - Time.get_ticks_msec()) / 1000.0) == 3, "game: the next failure starts with 3 s again")
	_unblock_saves(path)


## A folder where the unfinished file goes: nothing can be written. Returns its path.
func _block_saves(folder: String) -> String:
	var path: String = _root.path_join("%s/students/%s.cfg.tmp" % [folder, _main.progress.student_id()])
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	return path


func _unblock_saves(path: String) -> void:
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)


## Starts the game itself with dev flags, in a user folder of its own.
func test_dev_flags(t: SceneTree) -> void:
	var folder := ProjectSettings.globalize_path(_root.path_join("dev"))
	var out := []
	var before := {}
	for name: String in ["APPDATA", "XDG_DATA_HOME"]:
		before[name] = OS.get_environment(name)
		OS.set_environment(name, folder)
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit-after", "400", "--",
			"--level=3", "--solve", "--fast"], out, true)
	for name: String in before:
		if before[name] == "":
			OS.unset_environment(name)
		else:
			OS.set_environment(name, before[name])
	t._expect(out[0].contains("DEV solved=true"), "game: runs with dev flags")
	var saved := _bytes(folder).keys().filter(func(path: String) -> bool: return path.get_extension() in ["cfg", "bak", "tmp", "broken"])
	t._expect(saved.is_empty(), "game: and writes no save %s" % [saved])
	t._expect(not out[0].contains("ObjectDB instances"), "game: nothing is left over when it closes")
