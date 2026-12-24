# Code Village (Godot 4.7 coding-game prototype)

Players write a subset of Python (plus `repeat N:`) to move a robot through a village painted on paper.
The screen is 2D (`Control` nodes, Compatibility renderer): pictures of small 3D models on a brushed lawn.
The design is `docs/superpowers/specs/2026-12-22-paper-village-design.md`, the plan is in `docs/superpowers/plans/`.
It is built in four stages. Now: stage 2, a review build with levels 1 to 8 and 24 (`REVIEW_LEVELS` in `main.gd`).

## Layout
- `scenes/main.tscn`: only the root `Main`; `scripts/main.gd` makes the rest.
- `scripts/main.gd`: opens levels, runs and judges the code, interpreter host. It draws nothing and
  touches no save file. `progress` can be set before the node enters the tree (tests do).
- `scripts/dev_tools.gd` (`DevTools`): all dev flags (`--level`, `--shot`, `--sheet`, `--measure`, ...). `main.gd`
  only makes one and calls `run()`; it drives the game node, private members included.
- `scripts/progress.gd` (`Progress`): stars, code, locks and settings on the disk, one file per student.
- `scripts/command_cards.gd` (`CommandCards`): the palette of commands (`PALETTE`), which cards a level shows, rows.
- `scripts/ui/`: `level_screen.gd` places everything on the level screen and collects its signals. Its parts:
  `code_panel.gd` (editor, line marks, completion, last log line, how a command card goes in and which part it leaves
  selected), `card_panel.gd` (command cards),
  `request_panel.gd` (the villager's words), `value_strip.gd` (title, buttons and log around the values).
  `value_view.gd` (`ValueView`) fits and draws what the robot remembers, in any width. `level_list.gd` is
  the list behind [지도]. `paper.gd` has colors, fonts, theme, pencil lines and `rich()` (text with code and marker);
  `paper_button.gd` and `paper_sheet.gd` are shared pieces.
- The way out of a block (`CodePanel.way_out_lines()`): under a program that ends indented a line of help is drawn for every
  block around its end, from the inside to the outside, never part of the text. A finished plain click on one (not the
  press, a drag or a double-click) puts the caret into the row it stands at, with that indentation; further down is the
  outermost one. A new press of arrow down on the last line of the program or an empty one under it (not the repeats of a
  held one) is a click on the first line of the help, and without help only an arrow. A run ends a click that is still held.
  Notes in the message line of the editor (`_show_note`) are no log entries and go with the next change of the text, the one
  about a number stands while the number is selected, also after undo and redo, but never over a newer message.
  A value card behind a complete line is not glued on: a condition becomes `if ...:` on a line of its own, others are refused.
- Of all sheets (result, new-command card, book, one kind of cards, all values, level list) only one is open:
  `LevelScreen.share(sheet)` makes a new one take part, `close_sheets()` closes them. The code gets the focus back.
  Also after a mouse click on a button of the screen (`LevelScreen._input`); after a key the button keeps it.
- `press_guard.gd` (`PressGuard`, the last node of `Main`): the second press of a double-click and the repeats of a held
  Enter do nothing to what the first press has opened, closed or started. `test_presses.gd` tests it with real events.
- `scripts/stage/`: `stage.gd` shows a `GridWorld` as a village and changes nothing in it. `stage_layout.gd` works out
  where everything stands (no drawing), `board_parts.gd` (`BoardParts`) has what is drawn on the lawn (things
  standing up, path boards, goal rings, wheel tracks), `map_things.gd` (`MapThings`) what only some levels have (the
  basket beside the goal of levels 1 and 2, "여기가 목표예요" on level 1 until it is solved: `Stage.goal_note`),
  `lawn.gd` paints the ground once per map, `robot_view.gd` and `villager_view.gd` are the figures, `sprites.gd` reads `assets/sprites.json`.
- `scripts/chapter_menu.gd` and `ui/theme.tres` belong to the old look. The game does not use them; they stay until
  the chapter map replaces them (stage 3).
- `scripts/game_files.gd` (`GameFiles`): load pictures, fonts and sounds with `GameFiles.fetch()`, not `load()`. A virus
  scanner locks the exported exe, which holds them all, for half a second a few seconds after the start. `patiently()`
  is the waiting behind it; `progress.gd` uses it for the saves.
- `scripts/grid_world.gd`: pure rules (no visuals), including value sensors (`get_x`, `apples_left`, ...).
- `scripts/code_interpreter.gd`: tokenizer + recursive-descent parser + async tree-walking runner.
  Supports variables, + - * / // % **, lists, strings, def/return/global, for/while/repeat, break/continue,
  `import math` / `import random` (seeded per run), class/__init__/self/inheritance/super(), and robot objects
  from `robots()`, tuples (`{"kind": "tuple"}`), dicts (`{"kind": "dict"}`, keys via `_key()`), sets, slicing
  (also slice assignment/del), f-strings / `format()` / `str.format()` / `"%d" % x` (one formatter, `_format_value`,
  full format-spec mini-language), str/list/dict/set methods, try/except/finally/raise, assert, list/dict/set
  comprehensions with several for/if clauses (own scope via `_scopes`), lambda, `a if c else b`, def defaults /
  `*args` / `**kwargs` / type hints, call-site `*x` / `**d`, `a = b = 0`, `a, *rest = ...`, loop `else:`,
  bit operators, `import math as m` / `from math import sqrt`, `input()` and `print(end=, sep=)`.
  Modules (`MODULES`, constants in `MODULE_CONSTS`): math, random, collections, statistics, itertools, time, string.
  `BLOCKED_MODULES` (os, sys, json, datetime, re, ...) fail with the reason. A Counter is a dict with
  `"counter": true`, a defaultdict a dict with `"factory"`, a deque `{"kind": "deque", "items", "maxlen"}`;
  itertools results are iterators. Floats print like Python (`_float_repr`, shortest round-trip digits).
  A module name is a free variable name until that module is imported (`_module_taken`).
  `parse()` first joins physical lines into logical ones (`_logical_lines`: brackets, triple quotes, trailing
  backslash), then `_add_line` splits `if x: y` and `a; b`; a node's "line" is its first physical line. Runtime errors carry an
  `etype` (`_raise(msg, etype)`); robot commands raise `COMMAND_ERRORS` (`move` -> Blocked, `pick` -> NoItem);
  "Fatal" (endless loop, runaway recursion) cannot be caught.
  The supported subset and the host API are listed at the top of the file. Host values cross over through
  `_from_host` (Vector2i -> tuple, plain Dictionary -> dict) and `_to_host`; commands with a value are in `COMMAND_ARGS`.
- Several robots: map letter `R` adds robots after `S`; `GridWorld` methods take a robot index (default 0),
  `Stage` keeps one `RobotView` per robot (`Stage.ROBOT_COLORS` ↔ `CodeInterpreter.ROBOT_NAMES`). Never free them.
  Keep it real Python apart from `repeat`, and keep error messages in friendly Korean (tests match on them).
  To add a robot function: add it to `COMMANDS` (action, awaited) or `CONDITIONS`/`SENSORS` (value),
  then to `GridWorld` (sensors are read through `host.sense(name)` → `world.call(name)`) and to the palette in `command_cards.gd`.
- `scripts/world_host.gd`: synchronous interpreter host over a GridWorld (tests + hidden-variant checks).
  The host API is listed at the top of `code_interpreter.gd`; `main.gd` and `WorldHost` must both implement it.
  `input()` asks the host (`input_line`): the level's prepared answers (`inputs`, per map `input_lists`). Without one
  the program ends with an EOFError; a place to type an answer comes in stage 2.
- `scripts/levels.gd`: level maps (`#` blocked, `.` path, `S`/`R` robots, `G` goal, items `A` apple, `C` carrot, `K` corn,
  `D` door, `I` signpost, `H` horse, `M` house with a name plate), par, hint, reference solution. Extra keys
  (documented in `grid_world.gd`): `order`, `prices`, `report` (`count`/`price`/`receipt`/`answer`/`distance`/`gcd`/
  `most`/`sample`), `sign`/`password` (a list gives each door its own password), `customer`/`speech` (a template;
  `{in0}` is the first input() answer), `rule` (`one_each`/`nearest_first`/`shortest`: no more steps than the best
  order through all items, failure kind `route` / `nearest_flag`: several G, end on the one nearest by straight line),
  `houses` + `deliver` (`set`/`order`/`sample`: which houses `deliver()` must reach), `horse_dir`, `inputs`.
  `Levels.PER_MAP` keys (`orders`, `signs`, `passwords`, `customers`, `mailbox_lists`, `answers`, `input_lists`,
  `house_lists`) hold one value per map; always load a map with `Levels.for_map(level, i)`.
  Design rule: the value a level teaches to compute must decide what the robot does (which house, which flag,
  which password). Do not add a walk to the goal after a `report()`; the tests run shortcut programs
  (`_shortcut_fails`) that must fail on every map.
- Horses step after every robot command: hosts call `GridWorld.tick()` (WorldHost and `main.run_command` both do).
- Not drawn yet (stage 2): doors, signposts, horses, name plates, parcels, fog, some buildings and villagers.
  The rules for them work.
- Keep things that look collectible (crates, barrels, baskets) away from the path in the village. The one basket
  beside the goal of levels 1 and 2 is Marta's: she speaks of it.

## Villagers (quest givers)
- `scripts/dialogue.gd`: `CAST` (name, speech style; the keys are also picture names) and `LEVELS[i]` (intro, hints,
  success) for `Levels.ALL[i]`; failure lines come from the speaker's style in `FAIL`, lines about a missed star from
  `STAR` (`Dialogue.star_hint`; a level can set its own in `star_hints`). `RequestPanel.play_intro()` plays the
  intro lines when a level opens; it stands still while a sheet is open.
- `success` is said for every solution, also a long one: nothing in it about the number of lines or the way it was solved.
  It is said on every map too: no thing, number, direction or person that differs per map (also in intro and hints).
- All of it appears in one place, `RequestPanel.say(label, text, mood)`: "힌트 1/3", "다시 볼까요", "부탁 해결".
  `[code]` in the text becomes the code font (`Paper.rich()`). The face there and the villager on the lawn follow
  each other: set the mood of one of them. Moods: `VillagerView.MOODS`.
- The hint button, or a click on the villager, walks the villager's hints, then the level's `hint`.

## Game features
- A level unlocks when the previous one has a star (`Progress.unlocked`), or for a student with `meta/unlock_all`.
  Running the code `#unlock` (alone in the editor) sets that, `#lock` clears it (the message about it is that of the
  review build: put the real one back with the other levels). `always_open` keeps the levels of the
  review build open. Dev runs open everything unless `--locks` is given.
- One run at a time: `start_run()` and `open_level()` do nothing while `_running`. Stop and "끝까지" end the movement on
  the screen at once (`_finish_movements`), so after an `await` look at `_stop_requested` or `_leaving`. Wait with
  `_pause()` or `_next_frame`, which also end when the game closes.
- `_process` shows the running line, the values (`CodeInterpreter.visible_values()`) and the robot's face once per drawn
  frame. Conditions and assignments are written to the log only in step mode (`show_step`).
- "빨리" (F7) runs without animation: commands go through `WorldHost._command` on `_world` (`_command_fast`).
- Stars: one per goal in `Levels.star_goals(level, map, ref_steps)`: clear, code lines <= `par`, robot commands <=
  `star_steps` (a level key: one number or one per map; default is what the reference solution needs on that map,
  `WorldHost.reference_steps`). Levels with `seeds` and no `star_steps` have no commands star; their stars are clear,
  lines <= par + 3, lines <= par. `star_ops` (same shape) swaps the commands star for a run-count star: statements
  executed, `CodeInterpreter.steps()`, the count that also stops endless loops. Used on the `report` levels, where the
  walk never changes; targets are the solution's count plus about a quarter. The save keeps a bit mask per level (`star_mask`, stars from different runs add up)
  next to the count in `stars` (unlocking reads the count). The screen and the level list show which star is which (`Levels.star_text`). Tests check that every solution earns all three on every map.
- Robot colors (`Levels.SKINS`) open with total stars and are kept in `meta/robot_skin`; there is no place to
  pick one until stage 3. Only a lone robot wears the skin: with several robots the colors are their names (`ROBOT_NAMES`).
- Export: `scripts/progress_export.gd` writes a CSV with a row per level (name, stars, star targets, saved code; UTF-8
  with BOM for Excel). The first column is the student's name, which is in the file name too
  (`code_village_<name>_<date>_<time>.csv`). Its button comes back in stage 3.
- A failed hidden check opens the map (or seed) where it failed and runs there again by itself.
- Sounds: `scripts/sfx.gd` plays `audio/sfx/*.wav`, synthesized for this project (no third-party audio).
- Tests load every script in `scripts/` (`can_instantiate`); `tests/village/test_game*.gd` play the real main scene.

## Saving (progress.gd)
- One file per student: `user://students/s001.cfg` with the keys of the old `progress.cfg` (`stars`, `star_mask`, `code`,
  `meta`) plus `meta/student`, the name. `.bak` is the record before the last write, `.broken` a file that made no
  sense. Removed students move to `removed/`. `settings.cfg` has what belongs to the PC (sound, last opened students).
- The old `user://progress.cfg` is only read, when one student takes it over (`create_student(name, true)`).
- The review build keeps everything in `user://review/` (`SAVE_FOLDER` in `main.gd`) for one student, "검수".
- A save that stays locked is left alone: no student can be made until it can be read, and the review build then plays
  without saving and says so. `tests/file_lock.gd` locks a file for a test.
- Code is saved with every run, on closing, when the window loses the focus and 3 s after the last letter (`_autosave`).
- Fill the editor with `start_edit(i)`, save with `set_code(i, text)`. `save_failed` means that a write did not reach
  the disk; the game goes on and says so once in the log, and what is waiting is tried again after 3, 6, 12, then every
  24 s, without waiting for a locked file (`Progress.retry`). It is about the
  student's record only: `settings.cfg` is silently written with a later save.
- Tests and scripts that drive the game use a folder of their own (`user://test_*/`) and delete it at the end.

## Assets
- `assets/sprites/*.png` and `assets/sprites.json` (size, foot, box of every picture) are made by the Python code in
  `art/`: `art/README.md` says how. The game does not need `art/` to run.
- `fonts/`: NanumSquareRound (titles, buttons), Pretendard (text), D2Coding (code, values, log), each with its license.
- No licensed pack is used any more. `asset/` and the shaders in `.gitignore` are leftovers of the 3D version: do not
  add them, the repository is public.

## Commands
`godot` stands for the console program of Godot 4.7.2: `<folder of Godot>/Godot_v4.7.2-stable_win64_console.exe`
- Tests (interpreter + every level's solution): `godot --headless --path . --script res://tests/run_tests.gd`
  Only one file of `tests/village/`: add `-- --only=game` for `test_game.gd`. Each file runs alone, so several can run side by
  side (each with an `APPDATA` of its own). A long subject has more files, with their common helpers in `tests/*_kit.gd`:
  `game` (running, judging, book), `game_keys` (keys, result, intro), `game_saves` (saving, dev flags); `screen` (level screen),
  `editor` (code panel and cards); `sheets`, `presses` (double and held presses). A file's `run()` ends with `t.done()`: a file
  that stops before that, or checks nothing, fails. A script error in a function it calls only ends that function,
  so look for `SCRIPT ERROR` in the output too. All checks pass without any extra files.
  The "More Python" section's expected outputs come from real Python: add cases to `tests/gen_python_cases.py`,
  run `python tests/gen_python_cases.py out.gd` and paste the lines into `_run_python_more()`.
- Re-import after adding assets or `class_name` scripts: `godot --headless --path . --import`
- Screenshot / smoke run: `godot --path . -- --level=5 --solve --shot=<abs path>.png`
  Other flags: `--map=K` (hidden variant), `--code=<src with \n>`, `--fast`, `--step=N` (step mode, N presses),
  `--hint=N`, `--menu` (level list), `--complete=W` (completion list), `--wait=S`, `--locks`; see the top of `scripts/dev_tools.gd`.
  `--level` takes the number players see and opens every level. The window opens maximized, so the picture has the size
  of the screen. Any dev flag turns off saving.
  `--sheet=3,6,24` (or `all`) saves pictures of every map and of the solved level to `build/sheet/`. `--level=24 --measure=10`
  runs the solution for 10 s in full screen and prints `DEV fps avg=… worst=…ms open=…ms`; put `--disable-vsync` before
  the `--` to see how much room there is.
- Export: `godot --headless --path . --export-release "Windows review" build/CodeVillage-review2a.exe` (one file, about
  130 MB; needs the official export templates of exactly this Godot version). `export_presets.cfg` is in git: keep
  paths of a PC and signing data out of it. The preset `Windows` is the same without the feature tag `review`, which
  no code reads yet. Never commit the exe. What a teacher should look at is in `docs/review-2a.md`.
- `project.godot` was once overwritten with stale settings (no `run/main_scene`), most likely by a Godot editor
  that had been open since before the settings changed. Close the editor before editing `project.godot` by hand.

## Adding a level
`Levels.ALL` is append-only: progress (stars, code) is saved by index. Add new levels at the END of ALL
(and of `Dialogue.LEVELS`), then put the index where it belongs in `Levels.CHAPTERS`; the number players see
(`Levels.number`/`title`) and Prev/Next/unlock order come from CHAPTERS. Titles carry no number. Append to `Levels.ALL` with a `solution`, then run the tests: they check that the solution solves the level
(and every map in `variants`) within `par` lines. Add `variants` to levels that teach `if`/`while`/variables, so a
hard-coded move list fails on a hidden map. Use `banned` (e.g. `["at_goal"]`) when a level must force counting or
math; banned names fail at parse time and are hidden from the palette. `tools` picks palette groups (`PALETTE` in `command_cards.gd`).
`required` (`random`, `class`, `inherit`) makes the lesson's feature mandatory. Levels using random need `seeds`:
every map is checked with seed 1 (the visible run) plus those seeds, and the tests run the solution on all of them.
Chapters and the levels in them are listed in `Levels.CHAPTERS`; display numbers follow that order, so they shift
when a level is placed into an earlier chapter. `required` also takes `dict`, `try`, `comprehension`, `lambda`, `input`.
When writing level text from a shell heredoc, check that `\n` inside GDScript strings stayed escaped.

## Tooling
- MCP `godot` (@coding-solo/godot-mcp, project scope in `.mcp.json`). It takes the environment variable
  `GODOT_PATH` of the PC (the console program, with forward slashes; backslashes get stripped): never write a path into the file.
  Not local scope: VS Code opens the folder as `d:\...` but local scope is keyed by `D:/...`, so the server never loads there.
- Only `godot-interactive` loads from the skills plugin; the other 4 `SKILL.md` files have no YAML frontmatter.
- Skills plugin `godot-claude-skills` is enabled in `.claude/settings.json`. Its `godot-interactive` / `godot-live-edit`
  skills name tools from a different MCP (alexmeckes/godot-mcp, `godot_editor_*`); with coding-solo use
  `run_project`, `get_debug_output`, `stop_project`, `create_scene`, `add_node`, `save_scene` instead.
