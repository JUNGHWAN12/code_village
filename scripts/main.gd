extends Control
## Game controller: opens levels, runs and judges the player's code, and is the CodeInterpreter host
## (run_command / show_step / ...). It draws nothing (LevelScreen does) and touches no save file (Progress does).

signal step_advanced
signal _next_frame  # or the game closes

## The review build keeps to its own folder; the players' saves stay as they are.
const SAVE_FOLDER := "user://review/"
const REVIEW_STUDENT := "검수"
const REVIEW_LEVELS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 23]  # indexes: levels 1 to 8 and 24
const WINDOW_TITLE := "코드 빌리지"
const SMALLEST_WINDOW := Vector2i(1280, 720)
const BASE_STEP_TIME: float = 0.5
const REPLAY_PAUSE: float = 1.2
const AUTOSAVE_SECONDS: float = 3.0  # after the last letter
const RETRY_SECONDS: Array[float] = [3.0, 6.0, 12.0, 24.0]  # before each new try to write, then the last one again
## Typed alone in the editor and run: opens every level, or turns the locks back on.
const TEST_COMMANDS: Dictionary = {"#unlock": true, "#lock": false}
const NOT_INDENTED := "':' 다음 줄은"  # how CodeInterpreter begins the error for a missing block

## Can be set before this node enters the tree (tests); dev flags are ignored then.
var progress: Progress
var screen := LevelScreen.new()

var _level_index: int = -1
var _map_index: int = 0  # 0 = the level's main map, 1+ = hidden variants (Levels.maps)
var _dev_args: Dictionary = {}  # command-line dev automation; when set, progress is never saved
var _dev: DevTools  # kept while it runs
var _world := GridWorld.new()
var _interp := CodeInterpreter.new()
var _list := LevelList.new()
var _sfx := Sfx.new()
var _presses := PressGuard.new()

var _running: bool = false  # until the run is judged and celebrated
var _run_id: int = 0  # incremented on every run and level load, so an old celebration never shows its card
var _interpreting: bool = false  # the program itself is running
var _stop_requested: bool = false
var _leaving: bool = false  # out of the tree, so nothing may wait or draw any more
var _step_mode: bool = false
var _step_tokens: int = 0
var _run_seed: int = 1  # random seed for the visible run; switches to a failing seed after a hidden check
var _hint_stage: int = 0
var _fast: bool = false  # this run skips animations (the "빨리" button)
var _fast_host: WorldHost  # applies commands to _world without animation in fast runs
var _fast_count: int = 0
var _replay_pending: bool = false  # re-run on the map/seed where the hidden check failed
var _run_commands: int = 0  # robot commands executed in the current run
var _run_ops: int = 0  # CodeInterpreter.steps() of the current run, as of the last robot command
var _ref_steps: Dictionary = {}  # "level:map" -> commands the reference solution needs (-1: not scored)
var _save_warned: bool = false  # since the last run or level began
var _save_at: int = 0  # when to save what the player typed (msec), 0 = nothing new
var _retry_at: int = 0  # when to try a failed write again (msec), 0 = nothing is waiting
var _retries: int = 0  # tries that failed too
var _code_lines: int = 0  # counting them takes long in a long program

# What the program is doing now. The screen is told once per drawn frame (_process).
var _line: int = -1
var _marked_line: int = -1  # the one the editor shows
var _result: Variant = null  # of the condition on _line
var _new_result: Variant = null  # of the last condition, until the robot's face has shown it
var _numbers: Dictionary = {}  # "scope name" -> the whole number it had last
var _talker: int = 0  # the robot whose face shows them: the one that got the last command
var _face_command: int = 0  # _run_commands when its face got a text


func _ready() -> void:
	get_window().title = WINDOW_TITLE
	get_window().min_size = SMALLEST_WINDOW
	if progress == null:
		_dev_args = DevTools.read_args()
		progress = Progress.new(SAVE_FOLDER, not _dev_args.is_empty())
		progress.open_all = not _dev_args.is_empty() and not _dev_args.has("locks")
	progress.always_open = REVIEW_LEVELS
	progress.save_failed.connect(_on_save_failed)
	for part: Node in [screen, _list, _sfx, _presses]:
		add_child(part)
	_connect_screen()
	_sfx.muted = bool(progress.setting("muted", false))
	screen.set_muted(_sfx.muted)
	_open_review_student()
	var first := progress.last_level() if progress.last_level() in REVIEW_LEVELS else REVIEW_LEVELS[0]
	_load_level(first, _dev_args.is_empty())
	if not _dev_args.is_empty():
		_dev = DevTools.new(self, _dev_args)
		_dev.run()


func _connect_screen() -> void:
	screen.run_pressed.connect(_on_run_pressed)
	screen.step_pressed.connect(_on_step_pressed)
	screen.fast_pressed.connect(_on_fast_pressed)
	screen.reset_pressed.connect(_on_reset_pressed)
	screen.hint_pressed.connect(_on_hint_pressed)
	screen.list_pressed.connect(_on_list_pressed)
	screen.mute_pressed.connect(_on_mute_pressed)
	screen.code_changed.connect(_on_code_changed)
	screen.result.again_pressed.connect(_on_result_again)
	screen.result.list_pressed.connect(_on_list_pressed)
	screen.result.next_pressed.connect(_on_result_next)
	screen.book_pressed.connect(_toggle_book)
	screen.book.card_closed.connect(progress.set_seen_card)
	screen.request.example_pressed.connect(_open_example)
	screen.share(_list.sheet())
	screen.sheet_opened.connect(_presses.on_opened)
	screen.sheet_closed.connect(_presses.on_closed)
	screen.cards.folded_changed.connect(_presses.on_opened)
	screen.request.intro_finished.connect(_show_new_card)
	_list.level_chosen.connect(open_level)


## The review build has one student and asks for no name. When the record cannot be read, nobody is open: the
## game can be played but saves nothing, so that the record stays as it is for the next start.
func _open_review_student() -> void:
	for student in progress.students():
		if student["name"] == REVIEW_STUDENT and progress.open_student(student["id"]):
			return
	if progress.create_student(REVIEW_STUDENT) == "":
		_save_warned = true
		_log.call_deferred("저장된 기록을 지금 열 수 없어요. 게임을 닫고 조금 뒤에 다시 열어 주세요. 또 그러면 선생님께 알려 주세요.", "warn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_code()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_autosave()
	elif what == NOTIFICATION_EXIT_TREE:
		_leaving = true
		_stop_requested = true
		step_advanced.emit()
		_next_frame.emit()


# --- Command help ---------------------------------------------------------

var _started_on_level: bool = false
var _run_outcome: String = ""  # "", "short" (finished short of goal), or "other" (error/stopped)
var _run_code: String = ""
var _last_error: Array = []
var _example: String = ""


## Called when the level's introduction ends. Running even a short program skips the card this time.
func _show_new_card() -> void:
	if not _started_on_level and not _running and not screen.sheet_open() \
			and progress.stars(_level_index) == 0 and not progress.seen_card(_level_index):
		screen.book.open_card(_level_index)


func _toggle_book() -> void:
	if screen.book.showing() == "book":
		screen.book.close()
	else:
		screen.book.open_book(_level_index)


func _open_example() -> void:
	screen.book.open_book(_level_index, _example)


func _check_example(line: int, message: String) -> void:
	var text := screen.code.edit.get_line(line) if line >= 0 and line < screen.code.edit.get_line_count() else ""
	var error := [text, message]
	_example = CommandHelp.label_in(text, _level_index) if error == _last_error else ""
	_last_error = error


# --- Levels ---------------------------------------------------------------

## Opens Levels.ALL[index], unless a program is running or the level is locked.
func open_level(index: int) -> void:
	if not _running and index >= 0 and index < Levels.ALL.size() and progress.unlocked(index):
		_save_warned = false
		_load_level(index)


func _load_level(index: int, show_card: bool = true) -> void:
	_run_id += 1
	screen.close_sheets()
	_started_on_level = false
	_run_outcome = ""
	_run_code = ""
	_last_error.clear()
	_save_code()
	_replay_pending = false
	_hint_stage = 0
	_level_index = index
	_map_index = 0
	screen.show_level(index, _star_goals(), progress.star_mask(index))
	screen.stage.skin = Levels.SKINS[progress.skin()]["color"]
	screen.stage.goal_note = progress.star_mask(index) == 0
	_show_map(0)
	_fill_editor()
	_log("코드를 적고 [실행]을 눌러요. 막히면 [힌트]!")
	progress.set_last_level(index)
	screen.code.edit.grab_focus()
	if show_card:
		screen.request.play_intro(index)


## Loads one of the current level's maps (0 = main, 1+ = hidden variant).
func _show_map(map_index: int) -> void:
	_map_index = map_index
	_world.load_level(Levels.for_map(Levels.ALL[_level_index], map_index))
	screen.stage.show_map(_world, _level_index, map_index)
	screen.values.clear()
	screen.set_stars(_star_goals(), progress.star_mask(_level_index))
	_clear_run()


## The saved code of the level. The editor sends no code_changed for it.
func _fill_editor() -> void:
	screen.code.text = progress.start_edit(_level_index)
	_save_at = 0
	_count_lines()
	_update_first_step()


## Puts the robots and things back.
func _reset_board() -> void:
	_world.reset()
	screen.stage.reset(_world)
	_clear_run()


func _clear_run() -> void:
	_talker = 0
	_run_commands = 0
	_run_ops = 0
	_update_counts()


func _on_code_changed() -> void:
	_save_at = Time.get_ticks_msec() + int(AUTOSAVE_SECONDS * 1000.0)
	if screen.code.text != _run_code:
		_run_outcome = ""
	_count_lines()
	_update_first_step()


func _update_first_step() -> void:
	if _level_index < 0:
		return
	var starter := screen.code.text == String(Levels.ALL[_level_index]["starter"])
	var outcome := _run_outcome if screen.code.text == _run_code else ""
	screen.set_first_step(progress.stars(_level_index) > 0, starter, outcome)


## After every change of the text.
func _count_lines() -> void:
	_code_lines = CodeInterpreter.count_code_lines(screen.code.text)
	_update_counts()


func _update_counts() -> void:
	var level: Dictionary = Levels.ALL[_level_index]
	var count := _run_ops if String(_star_goals()[2]["kind"]) == "ops" else _run_commands
	var picked: Array[String] = []
	for kind: String in _world.picked:
		for i in int(_world.picked[kind]):
			picked.append(kind)
	screen.set_counts(_code_lines, count, _map_index,
			Levels.maps(level).size(), picked, _world.apple_total)


func _save_code() -> void:
	_save_at = 0
	if _level_index >= 0 and not _typed_command() in TEST_COMMANDS:
		progress.set_code(_level_index, screen.code.text)
		if progress.student_id() == "":
			_on_save_failed()


## Saves what was typed since the last time, for a PC that is switched off. Not an empty editor or the first
## letters of a test command: the code of before must still come back after the command.
func _autosave() -> void:
	var typed := _typed_command()
	var saves := _save_at > 0 and _dev_args.is_empty()
	_save_at = 0
	if saves and not TEST_COMMANDS.keys().any(func(command: String) -> bool: return command.begins_with(typed)):
		_save_code()


## Whatever write of the record failed (code, stars, last level), it is tried until it is on the disk.
func _retry_saving() -> void:
	if not progress.has_unsaved():
		_retry_at = 0
		_retries = 0
		return
	var now := Time.get_ticks_msec()
	if _retry_at != 0:
		if now < _retry_at or progress.retry():
			return
		_retries += 1
	_retry_at = now + int(RETRY_SECONDS[mini(_retries, RETRY_SECONDS.size() - 1)] * 1000.0)


func _typed_command() -> String:
	return screen.code.text.strip_edges()


## The level's code comes back afterwards and the command itself is never saved.
func _run_test_command(command: String) -> void:
	var on: bool = TEST_COMMANDS[command]
	_fill_editor()
	progress.set_unlock_all(on)
	# The review build locks none of its levels, whatever the setting says.
	_log("이 시험판에는 레벨 %d개만 있고, 처음부터 모두 열려 있어요." % REVIEW_LEVELS.size())


## Several failures in one run, or while a level opens, are one message. It comes last, so that it stays.
func _on_save_failed() -> void:
	if not _save_warned:
		_save_warned = true
		_log.call_deferred("저장하지 못했어요. 선생님께 알려 주세요.", "warn")


# --- Running --------------------------------------------------------------

## Runs the code in the editor, on the map that is shown. Returns when all is over, also the second run on
## the map where a hidden check failed. Does nothing while a program is running.
func start_run(step: bool, fast: bool = false) -> void:
	if _running:
		return
	_save_warned = false  # before the book closes, which saves too
	screen.close_sheets()
	if not step:  # two quick presses are two steps, but never two runs
		_presses.on_opened()
	_started_on_level = true
	_example = ""
	if _typed_command() in TEST_COMMANDS:
		_last_error.clear()
		_run_test_command(_typed_command())
		return
	_run_code = screen.code.text
	_run_outcome = "other"
	screen.code.clear_marks()
	screen.code.leave_slot()
	_count_lines()
	screen.values.clear()
	if not _replay_pending:  # the replay keeps what the villager said about it
		screen.request.back_to_request()
	_replay_pending = false
	_reset_board()
	_save_code()
	var level: Dictionary = Levels.ALL[_level_index]
	var parsed := _interp.parse(screen.code.text, PackedStringArray(level.get("banned", [])),
			PackedStringArray(level.get("required", [])))
	if not parsed["ok"]:
		_update_first_step()
		_show_error(parsed)
		screen.stage.robot(0).shrug(0.6)
		return

	_running = true
	_run_id += 1
	_stop_requested = false
	_fast = fast
	_fast_count = 0
	_fast_host = WorldHost.new(_world)
	_step_mode = step
	_step_tokens = 1 if step else 0
	_line = -1
	_marked_line = -1
	_result = null
	_new_result = null
	_numbers.clear()
	_face_command = 0
	screen.set_running(true, step)
	_log("한 단계씩 실행해요. [한 단계]를 계속 눌러요." if step else "실행!")
	if level.has("seeds"):
		_log("주사위 시드: %d (같은 시드면 random 결과도 같아요)" % _run_seed)

	_interpreting = true
	var result: Dictionary = await _interp.run(parsed["program"], self, _run_seed)
	_interpreting = false
	if _leaving:
		_running = false
		return
	_run_ops = _interp.steps()
	if result["ok"] or _stop_requested:
		_last_error.clear()
	screen.code.mark_running(-1)
	screen.values.show_values(_interp.visible_values())
	if _fast:
		_sync_visuals()
	else:
		_update_counts()
	var card: Dictionary = {}
	if result["ok"]:
		# Stay in the running state until the celebration is done, so the player cannot start
		# another run or switch levels in between. There is nothing left to go on with.
		screen.set_running(true, false)
		card = await _evaluate_finish(parsed["program"])
	_running = false
	if _leaving:
		return
	screen.set_running(false, false)
	if _stop_requested:
		_run_outcome = "other"
		_replay_pending = false
		screen.values.clear()
		_reset_board()
		_log("멈췄어요. 처음 상태로 돌아갔어요.")
	elif not result["ok"]:
		_show_error(result)
	elif not card.is_empty():
		screen.result.open_result(card)
	elif _replay_pending:
		# Show the failing map/seed right away instead of leaving the player to press Run again.
		_log("그 경우로 다시 실행해 볼게요.")
		await _pause(REPLAY_PAUSE)
		if _replay_pending and not _running and not _leaving:
			await start_run(false)
	_update_first_step()


## After a fast run: everything where the world says it is.
func _sync_visuals() -> void:
	screen.stage.sync(_world)
	_update_counts()


## Ends the movements on the screen at once, where they were going. The program goes on from there.
func _finish_movements() -> void:
	for i in _world.robot_count():
		var robot := screen.stage.robot(i)
		robot.place(robot.cell, robot.direction)


func _evaluate_finish(program: Array) -> Dictionary:
	var run_id := _run_id
	if _world.is_solved():
		var failed := await _check_other_maps(program)
		if not failed.is_empty():
			var other_map := int(failed["map"]) != _map_index
			if other_map:
				_log("이 길에서는 성공! 하지만 다른 길에서는 실패했어요: %s" % failed["reason"], "warn")
				_log("그 길을 보여줄게요. 어느 길에서나 통하는 코드를 만들어 보세요.", "warn")
			else:
				_log("이번엔 성공! 하지만 주사위 시드 %d 에서는 실패했어요: %s" % [failed["seed"], failed["reason"]], "warn")
				_log("다음 실행은 그 시드로 해요. 운이 나빠도 통하는 코드를 만들어 보세요.", "warn")
			_villager_fails("other")
			_sfx.play("fail")
			await screen.stage.robot(0).shrug(0.6)
			if _leaving:
				return {}
			_run_seed = int(failed["seed"])
			_replay_pending = true
			if other_map:
				_show_map(int(failed["map"]))
			return {}
		var lines := _code_lines
		var par := int(Levels.ALL[_level_index]["par"])
		var steps := _run_commands
		var goals := _star_goals()
		# One star per goal met (Levels.star_goals); stars earned in earlier runs are kept.
		var ops := _run_ops
		var mask := Levels.star_mask(goals, lines, steps, ops)
		if String(goals[2]["kind"]) == "steps":
			_log("성공! 코드 %d줄 (목표 %d줄) · 명령 %d번 (목표 %d번)" % [lines, par, steps, int(goals[2]["max"])], "ok")
		elif String(goals[2]["kind"]) == "ops":
			_log("성공! 코드 %d줄 (목표 %d줄) · 실행 %d번 (목표 %d번)" % [lines, par, ops, int(goals[2]["max"])], "ok")
		else:
			_log("성공! 코드 %d줄 (목표 %d줄)" % [lines, par], "ok")
		_sfx.play("success")
		var first_clear := progress.add_stars(_level_index, mask)
		_update_first_step()
		screen.stage.goal_note = false
		var kept := progress.star_mask(_level_index)
		screen.set_stars(goals, kept)
		var words := String(Dialogue.for_level(_level_index).get("success", ""))
		screen.request.say("부탁 해결", words, "happy")
		if not _fast:
			await screen.stage.robot(0).celebrate()
		if _leaving or _stop_requested or _run_id != run_id:
			return {}
		if _fast:
			screen.stage.robot(0).show_face("happy")
		var tips := _star_tips(goals, kept)
		if not tips.is_empty():
			screen.request.say("다시 볼까요", " ".join([words] + tips), "happy")
		var next := ResultCard.next_in(_level_index, REVIEW_LEVELS)
		if next >= 0 and not progress.unlocked(next):
			next = -1
		var count := ops if String(goals[2]["kind"]) == "ops" else steps
		return {
			"index": _level_index,
			"goals": goals,
			"mask": mask,
			"kept": kept,
			"lines": lines,
			"count": count,
			"tips": tips,
			"next": next,
			"all_done": first_clear and _all_cleared(),
		}
	else:
		if not _stop_requested:
			_run_outcome = "short"
		var f := _world.failure()
		_log(_failure_text(_world, f), "warn")
		_villager_fails(f["kind"], {"left": f.get("left", 0), "what": _left_items(_world)})
		_sfx.play("fail")
		screen.stage.robot(0).shrug(0.6)
		return {}


func _all_cleared() -> bool:
	for i in Levels.ALL.size():
		if progress.stars(i) == 0:
			return false
	return true


## The villager's words about each star this run missed.
func _star_tips(goals: Array[Dictionary], mask: int) -> Array[String]:
	var tips: Array[String] = []
	for i in goals.size():
		var tip := "" if mask & (1 << i) else Dialogue.star_hint(_level_index, goals[i]["kind"])
		if tip != "" and not tip in tips:
			tips.append(tip)
	return tips


func _villager_fails(kind: String, values: Dictionary = {}) -> void:
	screen.request.say("다시 볼까요", Dialogue.fail_line(_level_index, kind, values), "worry", _example != "")


func _show_error(err: Dictionary) -> void:
	var line := int(err.get("line", 0))
	_check_example(line, err.get("message", ""))
	screen.code.mark_error(line)
	if not screen.book.visible:
		screen.code.edit.grab_focus()
	screen.stage.robot(_talker).show_face("error")
	var message := String(err.get("message", ""))
	if message.begins_with(NOT_INDENTED) and screen.code.has_empty_body(line):
		message = "들여쓴 줄에 실행할 명령을 넣어 주세요."
	_log("%d번째 줄: %s" % [line + 1, message], "error")
	_sfx.play("fail")
	# A wrong report() stops the run too; the villager should say what was wrong, not just the line.
	if _world.reported != null and _world.failure().get("kind") == "report":
		_villager_fails("report")
	else:
		_villager_fails("error", {"line": line + 1})


## Robot commands the reference solution needs on this map (cached), or -1 for levels whose
## result depends on random seeds.
func _reference_steps(level_index: int, map_index: int) -> int:
	var key := "%d:%d" % [level_index, map_index]
	if not _ref_steps.has(key):
		_ref_steps[key] = WorldHost.reference_steps(Levels.ALL[level_index], map_index)
	return _ref_steps[key]


## The three stars of the current level on the map being shown.
func _star_goals() -> Array[Dictionary]:
	return Levels.star_goals(Levels.ALL[_level_index], _map_index, _reference_steps(_level_index, _map_index))


## Subject with particle for whatever unpicked items remain on the map.
static func _left_items(w: GridWorld) -> String:
	if not w.apples.is_empty() and w.apples.values().all(func(k: String) -> bool: return k == "apple"):
		return "사과가"
	return "물건이"


## Log text for GridWorld.failure().
static func _failure_text(w: GridWorld, f: Dictionary) -> String:
	match String(f.get("kind", "")):
		"goal":
			if w.robot_count() > 1:
				return "코드가 끝났지만 아직 목표에 도착하지 않은 로봇이 있어요."
			return "코드가 끝났지만 아직 목표에 도착하지 않았어요."
		"apples":
			return "목표에 도착했지만 %s %d개 남았어요." % [_left_items(w), int(f["left"])]
		"order":
			return "주문과 배달이 달라요. 주문: %s / 배달: %s" % [GridWorld._show(w.wanted), GridWorld._show(w.delivered)]
		"report":
			if w.reported == null:
				return "아직 report() 로 보고하지 않았어요."
			return "보고한 값이 실제와 달라요. 실제 값: %s" % GridWorld._show(w.expected_report())
		"rule":
			return "종류마다 딱 하나씩만 주워야 해요. 주운 것: %s" % GridWorld._show(w.picked)
		"route":
			return "목표에 도착했지만 더 짧은 순서가 있어요. 걸은 칸: %d / 가장 짧으면: %d" % [int(f["steps"]), int(f["best"])]
		"delivery":
			return "배달이 맞지 않아요. %s" % String(f["text"])
		"flag":
			return "이 깃발이 아니에요. 곧게 잰 거리가 가장 가까운 깃발로 가야 해요."
		"speech":
			return "손님에게 아직 제대로 인사하지 않았어요. 들어야 할 말: \"%s\"" % w.expected_speech()
	return ""


## Runs the program on every other map and random seed of the level (hidden variants, and
## the main map when a variant is shown). Returns {} when all are solved,
## else {"map": int, "seed": int, "reason": String}.
func _check_other_maps(program: Array) -> Dictionary:
	var level: Dictionary = Levels.ALL[_level_index]
	for check in WorldHost.checks(level):
		var i := int(check["map"])
		var s := int(check["seed"])
		if i == _map_index and s == _run_seed:
			continue
		var run: Dictionary = await WorldHost.run_on_map(level, i, program, s)
		var result: Dictionary = run["result"]
		var w: GridWorld = run["world"]
		var reason := ""
		if not result["ok"]:
			reason = "%d번째 줄에서 %s" % [int(result["line"]) + 1, result["message"]]
		elif not w.is_solved():
			reason = _failure_text(w, w.failure())
		if reason != "":
			return {"map": i, "seed": s, "reason": reason}
	return {}


func _step_time() -> float:
	return BASE_STEP_TIME / screen.speed


## Ends early when the game closes, so that no run is left waiting.
func _pause(seconds: float) -> void:
	var over := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not _leaving and Time.get_ticks_msec() < over:
		await _next_frame


# --- What the program is doing ----------------------------------------------

## Loops can run through thousands of lines between two frames, so only the state at this moment is shown.
func _process(_delta: float) -> void:
	_next_frame.emit()
	if _save_at > 0 and Time.get_ticks_msec() >= _save_at:
		_autosave()
	_retry_saving()
	if not _interpreting:
		return
	screen.values.show_values(_interp.visible_values())
	if _marked_line != _line:  # not in every frame, so that the player can scroll
		_marked_line = _line
		screen.code.mark_running(_line)
	if _result != null:
		screen.code.mark_result(_line, _result)
	_show_on_face()


## The robot's face shows the newest number or condition, until the command after it is over.
func _show_on_face() -> void:
	var text := "" if _new_result == null else RobotView.face_text(_new_result)
	_new_result = null
	var state := _interp.visible_values()
	for one: Dictionary in state["values"]:
		var key := "%s %s" % [state["scope"], one["name"]]
		if one["value"] is int and _numbers.get(key) != one["value"]:
			_numbers[key] = one["value"]
			text = RobotView.face_text(one["value"])
	var robot := screen.stage.robot(_talker)
	if text != "":
		robot.show_face("text", text)
		_face_command = _run_commands
	elif robot.face_kind == "text" and _run_commands > _face_command:
		robot.show_face("idle")


# --- Interpreter host API -------------------------------------------------

func is_stop_requested() -> bool:
	return _stop_requested


func highlight_line(line: int) -> void:
	if line != _line:
		_result = null
	_line = line


func sense(name: String, robot: int = 0) -> Variant:
	return _world.call(name, robot)


func robot_count() -> int:
	return _world.robot_count()


func print_line(text: String) -> void:
	_log(text, "value")


## input(): the level's next prepared answer, or null when there is none (then the interpreter says so).
func input_line(prompt: String) -> Variant:
	await _wait_step()
	if _stop_requested:
		return null
	var answer: Variant = _world.next_input()
	if answer != null:
		_log(prompt + str(answer), "value")
		if not _fast:
			await _pause(maxf(0.4, _step_time() * 2.5))
	return answer


## The interpreter writes the text for show_step() only when this is true.
func wants_steps() -> bool:
	return _step_mode


## Every condition check and assignment. `value` is the bool result of a condition, or null for an
## assignment. In step mode each is its own step, and is written to the log.
func show_step(line: int, text: String, value: Variant) -> void:
	highlight_line(line)
	if value != null:
		_result = value
		_new_result = value
	if not _step_mode:
		return
	if value == null:
		_log("%d번째 줄: %s" % [line + 1, text], "value")
	elif value:
		_log("%d번째 줄: %s → 참" % [line + 1, text], "true")
	else:
		_log("%d번째 줄: %s → 거짓" % [line + 1, text], "false")
	await _wait_step()


## In step mode, waits until the player presses "한 단계" (or switches to continuous run).
func _wait_step() -> void:
	while _step_mode and _step_tokens <= 0 and not _stop_requested:
		await step_advanced
	_step_tokens = maxi(0, _step_tokens - 1)


func run_command(name: String, line: int, robot: int = 0, args: Array = []) -> String:
	highlight_line(line)
	await _wait_step()
	if _stop_requested:
		return ""
	_run_commands += 1
	_run_ops = _interp.steps()
	_update_counts()
	if robot != _talker and screen.stage.robot(_talker).face_kind == "text":
		screen.stage.robot(_talker).show_face("idle")
	_talker = robot
	if _fast:
		var fast_message := _command_fast(name, robot, args)
		_world.tick()
		_fast_count += 1
		if _fast_count % 25 == 0:
			_sync_visuals()
			await _next_frame  # keep the window responsive during long runs
		return fast_message
	_show_on_face()
	var message: String = await _command(name, robot, args)
	if _stop_requested:
		return ""
	# Horses take their step after every robot command, like in WorldHost.
	if _world.tick() > 0:
		_sfx.play("hoof", 0.1)
	return message


## The same rules as _command, applied through WorldHost with no animation; _sync_visuals() shows the result.
func _command_fast(name: String, robot: int, args: Array) -> String:
	var message := _fast_host._command(name, robot, args)
	match name:
		"drop":
			if message == "":
				_log("배달: %s" % GridWorld.ITEM_NAMES[args[0]], "value")
		"report":
			_log("보고: %s" % GridWorld._show(args[0]), "value")
		"say":
			_log("로봇: \"%s\"" % str(args[0]), "value")
		"deliver":
			if message == "":
				_log("배달: %s 집" % GridWorld._show(_world.deliveries.back()), "value")
	if message == "":
		return ""
	var who := "" if _world.robot_count() == 1 else "%s 로봇: " % CodeInterpreter.ROBOT_NAMES[robot]
	return who + message


func _command(name: String, robot: int, args: Array) -> String:
	var t := _step_time()
	var node := screen.stage.robot(robot)
	var who := "" if _world.robot_count() == 1 else "%s 로봇: " % CodeInterpreter.ROBOT_NAMES[robot]
	match name:
		"move":
			if _world.is_blocked(robot):
				var horse := _world.horse_ahead(robot)
				_sfx.play("bump")
				await node.bump(t * 1.2)
				return who + (WorldHost.BLOCKED_HORSE if horse else WorldHost.BLOCKED)
			var from := _world.robots[robot]
			_world.move(robot)
			_sfx.play("move", 0.12)
			screen.stage.trail(from, _world.robots[robot])
			await node.move_to(_world.robots[robot], t)
		"turn_left":
			_world.turn_left(robot)
			_sfx.play("turn", 0.1)
			await node.turn(-1, t * 0.7)
		"turn_right":
			_world.turn_right(robot)
			_sfx.play("turn", 0.1)
			await node.turn(1, t * 0.7)
		"pick":
			if _world.item_here(robot) == null:
				_sfx.play("bump")
				await node.shrug(t * 1.2)
				return who + ("여기에는 사과가 없어요." if _world.item_kinds() == ["apple"] else "여기에는 주울 것이 없어요.")
			var cell := _world.robots[robot]
			if not _world.pick(robot):
				_sfx.play("bump")
				await node.shrug(t * 1.2)
				return who + _world.last_pick_error
			_sfx.play("pick", 0.05)
			screen.stage.collect(cell)
			_update_counts()
			await node.pick_up(t)
		"face":
			var turns := _world.face(robot, args[0])
			if turns < 0:
				await node.shrug(t * 1.2)
				return who + WorldHost.FACE_ERROR % str(args[0])
			if turns > 0:
				_sfx.play("turn", 0.1)
			if turns == 3:
				await node.turn(-1, t * 0.7)
			for i in (turns if turns < 3 else 0):
				if not _stop_requested and not _fast:
					await node.turn(1, t * 0.7)
		"drop":
			var err := _world.drop(robot, args[0])
			if err != "":
				await node.shrug(t * 1.2)
				return who + err
			_sfx.play("drop", 0.05)
			_log("배달: %s" % GridWorld.ITEM_NAMES[args[0]], "value")
			await node.pick_up(t)
		"deliver":
			var err := _world.deliver(robot)
			if err != "":
				_sfx.play("bump")
				await node.shrug(t * 1.2)
				return who + err
			_sfx.play("drop", 0.05)
			_log("배달: %s 집" % GridWorld._show(_world.deliveries.back()), "value")
			await node.pick_up(t)
		"report":
			var err := _world.report(args[0])
			_log("보고: %s" % GridWorld._show(args[0]), "value")
			if err != "":
				await node.shrug(t * 1.2)
				return who + err
		"say":
			var door := _world.front(robot)
			var had_door := _world.doors.has(door)
			var err := _world.say(robot, args[0])
			_sfx.play("say", 0.05)
			_log("로봇: \"%s\"" % str(args[0]), "value")
			await _pause(maxf(0.3, t * 1.5))
			if _leaving:
				return ""
			if err != "":
				await node.shrug(t * 1.2)
				return who + err
			if had_door and not _world.doors.has(door):
				_sfx.play("door")
				await _pause(t)
		"wait":
			_sfx.play("click")
			await node.blink(t * 0.8)
	return ""


# --- Buttons and keys ---------------------------------------------------------

func _on_run_pressed() -> void:
	if not _running:
		_replay_pending = false
		start_run(false)  # closes the book itself
		return
	screen.book.close()
	if _interpreting and _step_mode:
		_step_mode = false
		screen.set_running(true, false)
		_log("이어서 실행해요.")
		step_advanced.emit()


func _on_step_pressed() -> void:
	if not _running:
		_replay_pending = false
		start_run(true)
		return
	screen.book.close()
	if _interpreting:
		if _fast:  # else the robot would be drawn only now and then
			_fast = false
			_sync_visuals()
		_step_mode = true
		_step_tokens += 1
		screen.set_running(true, true)
		step_advanced.emit()


## Runs without animations, or finishes the current run without them.
func _on_fast_pressed() -> void:
	if not _running:
		_replay_pending = false
		start_run(false, true)
		return
	screen.book.close()
	_fast = true
	_step_mode = false
	screen.set_running(true, false)
	_finish_movements()
	step_advanced.emit()


func _on_reset_pressed() -> void:
	_replay_pending = false
	if _running:
		_stop_requested = true
		_finish_movements()
		step_advanced.emit()
		return
	screen.code.clear_marks()
	screen.values.clear()
	_reset_board()
	_log("처음 상태로 돌아왔어요.")


## Each press gives the next hint: the villager's nudges first, then the level's own hint.
func _on_hint_pressed() -> void:
	var hints: Array = Dialogue.for_level(_level_index).get("hints", []).duplicate()
	hints.append(Levels.ALL[_level_index]["hint"])
	var i := mini(_hint_stage, hints.size() - 1)
	_hint_stage = i + 1
	screen.request.say("힌트 %d/%d" % [i + 1, hints.size()], hints[i], "talk")


func _on_list_pressed() -> void:
	if not _running:
		_replay_pending = false
		_list.open(REVIEW_LEVELS, progress)


func _on_result_again() -> void:
	if _running:
		return
	screen.code.clear_marks()
	screen.values.clear()
	_reset_board()
	screen.code.edit.grab_focus()


func _on_result_next() -> void:
	if screen.result.next_index >= 0:
		open_level(screen.result.next_index)
		screen.code.edit.grab_focus()


func _on_mute_pressed() -> void:
	_sfx.muted = not _sfx.muted
	screen.set_muted(_sfx.muted)
	progress.set_setting("muted", _sfx.muted)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or _list.visible:
		return
	var key := event as InputEventKey
	var is_run := key.keycode in [KEY_F5, KEY_F6, KEY_F7] or (key.keycode in [KEY_ENTER, KEY_KP_ENTER] and key.ctrl_pressed)
	if screen.result.visible:
		if not is_run:
			return
		if screen.result.guarding():
			get_viewport().set_input_as_handled()
			return
		screen.code.edit.grab_focus()
	if key.keycode == KEY_F7:
		_on_fast_pressed()
	elif key.keycode == KEY_F5 or (key.keycode in [KEY_ENTER, KEY_KP_ENTER] and key.ctrl_pressed):
		_on_run_pressed()
	elif key.keycode == KEY_F6:
		_on_step_pressed()
	elif key.keycode != KEY_ESCAPE or not _on_escape():
		return
	get_viewport().set_input_as_handled()


## Stops the run, or else closes the hint or message, or else puts the village back. Returns false when the
## editor should get the key: for its completion list, and because Esc while typing must not reset the village.
func _on_escape() -> bool:
	if _running:
		_on_reset_pressed()
		return true
	if screen.code.completing():
		return false
	if _replay_pending:  # the pause before the second run
		_replay_pending = false
		_log("멈췄어요.")
	if screen.request.tag_text() != "":
		screen.request.back_to_request()
	elif screen.code.edit.has_focus():
		return false
	else:
		_on_reset_pressed()
	return true


func _log(text: String, kind: String = "info") -> void:
	screen.log_line(text, kind)
