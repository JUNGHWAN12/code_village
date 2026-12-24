class_name DevTools
extends RefCounted
## Dev automation from the command line, for screenshots and smoke tests. It drives the game node (main.gd),
## its members included.
##
## Usage: godot --path . -- --level=3 --solve --shot=<abs path>.png
##   --level=N   open level N (the number players see; also levels that are not in the review build)
##   --map=K     show map K of the level (0 = main, 1+ = hidden variant)
##   --code=S    load code S (use \n for new lines) instead of the reference solution
##   --solve     load the reference solution (or --code) and run it at high speed
##   --step=N    instead of --solve: run in step mode and press "한 단계" N times
##   --hint=N    press the hint button N times
##   --fast      with --solve: run without animations
##   --menu      open the list of levels   --locks  keep level locks (normally all open in dev runs)
##   --complete=W  type W in an empty editor and open the completion list
##   --wait=S    wait S seconds before the screenshot
##   --shot=P    save a screenshot to P after the run (or after load) and quit
##   --card      show this level's new-command card before the screenshot
##   --book      show the command book (--book=LABEL for a particular entry)
##   --help-pages  save each command page at its own size to build/help/ and quit
##   --sheet=3,6,24  save pictures of these levels (or "all") to build/sheet/ and quit: every map as it opens,
##               the solution after its run, and the last level in two smaller windows
##   --measure=S run the solution of --level again and again for S seconds in full screen, print the speed and quit
## Any of these flags turns off saving, so no file of a player is ever touched.

const SHEET_FOLDER := "res://build/sheet"
const HELP_FOLDER := "res://build/help"

var _game: Control
var _args: Dictionary


## The flags after "--" as {"level": "3", "solve": ""}, {} without any.
static func read_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


## "3,6,24", the numbers players see, or "all" -> indexes of Levels.ALL. What is not a level is left out.
static func levels(text: String) -> Array[int]:
	var order := Levels.order()
	var out: Array[int] = []
	if text == "all":
		out.assign(order)
		return out
	for part in text.split(","):
		var number := part.to_int() if part.strip_edges().is_valid_int() else 0
		if number >= 1 and number <= order.size():
			out.append(order[number - 1])
	return out


func _init(game: Control, args: Dictionary) -> void:
	_game = game
	_args = args


func run() -> void:
	if _args.is_empty():
		return
	var order := Levels.order()
	var index: int = order[clampi(int(_args["level"]) - 1, 0, order.size() - 1)] if _args.has("level") else _game._level_index
	if _args.has("help-pages"):
		if OS.has_feature("editor") and DisplayServer.get_name() != "headless":
			await _help_pages()
		else:
			print("DEV help-pages: needs the project and a display")
		_game.get_tree().quit()
		return
	if _args.has("sheet"):
		var wanted := levels(_args["sheet"])
		if not OS.has_feature("editor"):
			print("DEV sheet: only with the project, not in the exported game")
		elif wanted.is_empty():
			print("DEV sheet: no such level: \"%s\"" % _args["sheet"])
		else:
			await _sheet(wanted)
		_game.get_tree().quit()
		return
	if _args.has("measure"):
		await _measure(index, float(_args["measure"]))
		_game.get_tree().quit()
		return
	if _args.has("level"):
		_game._load_level(index, false)
	if _args.has("map"):
		_game._show_map(clampi(int(_args["map"]), 0, Levels.maps(Levels.ALL[_game._level_index]).size() - 1))
	if _args.has("code"):
		_game.screen.code.text = String(_args["code"]).replace("\\n", "\n")
	elif _args.has("solve") or _args.has("step"):
		_game.screen.code.text = Levels.ALL[_game._level_index]["solution"]
	_game._count_lines()
	await _seconds(0.6)
	if _args.has("step"):
		_game.start_run(true)
		for i in int(_args["step"]) - 1:
			await _seconds(0.5)
			_game._on_step_pressed()
		await _seconds(0.8)
	elif _args.has("solve"):
		_game.screen.speed = LevelScreen.FASTEST
		await _game.start_run(false, _args.has("fast"))
		await _seconds(1.5)
		var world: GridWorld = _game._world
		print("DEV solved=%s apples=%d/%d map=%d" % [world.is_solved(), world.collected, world.apple_total, _game._map_index])
	for i in int(_args.get("hint", "0")):
		_game._on_hint_pressed()
	if _args.has("complete"):
		_game.screen.code.text = String(_args["complete"]).replace("\\n", "\n")
		_game.screen.code.edit.grab_focus()
		_game.screen.code.edit.request_code_completion()
	if _args.has("menu"):
		_game._on_list_pressed()
	if _args.has("book"):
		_game.screen.book.open_book(index, _args["book"])
	elif _args.has("card"):
		_game.screen.book.open_card(index)
	if _args.has("wait"):
		await _seconds(float(_args["wait"]))
	if _args.has("shot"):
		await _shot(String(_args["shot"]))
		_game.get_tree().quit()


func _seconds(seconds: float) -> void:
	await _game.get_tree().create_timer(seconds).timeout


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := _game.get_viewport().get_texture().get_image().save_png(path)
	print("DEV screenshot %s: %s" % ["saved" if error == OK else "NOT saved", ProjectSettings.globalize_path(path)])


## One pixel per design pixel, independent of the game's window and scale.
func _help_pages() -> void:
	DirAccess.make_dir_recursive_absolute(HELP_FOLDER)
	var cards := {}
	for index in Levels.order():
		for card in CommandCards.for_level(Levels.ALL[index]):
			cards[card.label] = card
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_game.add_child(viewport)
	var paper := ColorRect.new()
	paper.color = Paper.PAPER
	viewport.add_child(paper)
	var page := CommandPage.new()
	page.skin = _game.screen.stage.skin
	page.position = Vector2(20, 20)
	paper.add_child(page)
	var speed := Engine.time_scale
	Engine.time_scale = 12.0
	var number := 0
	for label: String in CommandHelp.PAGES:
		number += 1
		# Show the initial path, or the result for programs that teach a value.
		var play: bool = not CommandHelp.page(label).ends.is_empty()
		page.show_command(cards[label], play)
		viewport.size = Vector2i(page.size) + Vector2i(40, 40)
		paper.size = viewport.size
		if play:
			await page._board.finished
		await RenderingServer.frame_post_draw
		var path := HELP_FOLDER.path_join("page_%02d.png" % number)
		var error := viewport.get_texture().get_image().save_png(path)
		print("DEV help-pages %s %s: %s" % [path, label, error_string(error)])
	Engine.time_scale = speed
	viewport.queue_free()


func _sheet(wanted: Array[int]) -> void:
	DirAccess.make_dir_recursive_absolute(SHEET_FOLDER)
	_game._sfx.muted = true
	var window := _game.get_window()
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(LevelScreen.BASE)
	var start := ""
	for index in wanted:
		start = SHEET_FOLDER.path_join("level_%02d_" % Levels.number(index))
		_game._load_level(index, false)
		for map in Levels.maps(Levels.ALL[index]).size():
			_game._show_map(map)
			await _seconds(0.6)
			await _shot(start + "map%d.png" % (map + 1))
		_game._show_map(0)
		_game.screen.code.text = Levels.ALL[index]["solution"]
		_game.screen.speed = LevelScreen.FASTEST
		await _game.start_run(false)
		_game.screen.speed = 1.0
		await _seconds(0.6)
		await _shot(start + "done.png")
	_game.screen.request.back_to_request()  # longer than the words after a run
	for size: Vector2i in [_game.SMALLEST_WINDOW, Vector2i(1280, 1024)]:
		window.size = size
		await _seconds(0.6)
		await _shot(start + "%dx%d.png" % [size.x, size.y])


## Frame times from one drawn frame to the next, the start of every run and the celebration included.
func _measure(index: int, seconds: float) -> void:
	_game._sfx.muted = true
	var window := _game.get_window()
	window.mode = Window.MODE_FULLSCREEN
	await _seconds(1.0)
	var tree := _game.get_tree()
	var begin := Time.get_ticks_usec()
	_game._load_level(index, false)
	for i in 2:  # the next frame begins when this one, with the new lawn, has been drawn
		await tree.process_frame
	var open := (Time.get_ticks_usec() - begin) / 1000.0
	await _seconds(0.5)
	_game.screen.code.text = Levels.ALL[index]["solution"]
	await tree.process_frame
	var frames := 0
	var worst := 0.0
	begin = Time.get_ticks_usec()
	var last := begin
	while last - begin < seconds * 1000000.0:
		if not _game._running and not _game._replay_pending:
			_game.start_run(false)
		await tree.process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	print("DEV fps avg=%.1f worst=%.1fms open=%.0fms window=%s" % [frames * 1000000.0 / (last - begin), worst, open, window.size])
