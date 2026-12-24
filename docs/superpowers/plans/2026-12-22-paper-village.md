# 종이 마을 화면 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 코드 빌리지의 해석기, 레벨, 채점을 그대로 두고 화면을 "도화지 위의 마을"로 바꾸며, 기록을 학생별로 저장한다.

**Architecture:** 3D 모형을 미리 찍은 2D 그림을 Godot의 `Control` 화면에 놓는다. `main.gd`는 실행과 채점만 맡고 저장, 명령 조각, 마을, 화면 부분을 각각 다른 파일로 나눈다. 그림 자리와 저장 규칙은 그리지 않는 계산으로 떼어 자동 검사한다.

**Tech Stack:** Godot 4.7.2 (GDScript, Compatibility 렌더러), 그림 제작용 Python 3.13 + bpy 5.3.1 + Pillow 13 + numpy 2.5

**Spec:** `docs/superpowers/specs/2026-12-22-paper-village-design.md` (아래에서 "설계서 4.2"처럼 가리킨다)

## 이 문서의 범위

설계서는 네 단계이고 단계마다 제작자가 실행 파일을 검수한다. **1단계(3번, 6번, 24번 레벨)는 바로 만들 수 있게 자세히 적고, 2~4단계는 할 일과 검사까지만 적는다.** 1차 검수에서 로봇의 도는 느낌, 글자 크기, 속도가 바뀌면 뒤 단계의 세부가 함께 바뀌기 때문이다. 각 검수가 끝나면 그 단계의 자세한 계획을 같은 폴더에 새 파일로 쓴다.

## Global Constraints

- 기준 화면은 1600×900이고 이 문서의 px는 모두 이 크기에서 잰 것이다. 창은 최대화로 열리고 1280×720보다 작아지지 않는다. 늘이기 방식은 `canvas_items` / `expand`.
- `config/name`은 `"Code Village"` 그대로 둔다(저장 위치가 이 이름으로 정해진다). 창 제목만 `코드 빌리지`.
- 렌더러는 `gl_compatibility`. 1920×1080 전체 화면에서 초당 60장(Intel UHD 770), 레벨은 1초 안에 열린다. 실행 파일은 하나이고 200MB 이하.
- **번호와 순번.** 함수에 넘기는 `level`, `index`, `i`는 `Levels.ALL`의 순번(0~45), `chapter`는 0~14다. 화면과 이 문서의 글에 나오는 "24번", 개발용 옵션, 그림 이름 `ch10`은 1부터 센 번호다. 번호 → 순번은 `Levels.order()[번호 - 1]`, 순번 → 번호는 `Levels.number(순번)`. 3, 6, 24번의 순번은 2, 5, 23이고, 순번과 번호의 차이가 늘 1인 것은 아니다.
- 레벨, 채점, 해석기의 실행 방식은 바꾸지 않는다. 해석기, 레벨, 대사에서 고치는 것은 설계서 7.2에 적힌 것뿐이다.
- 모든 글자는 16px 이상, 본문 글자와 바탕의 명암비는 4.5 이상.
- 글꼴: 제목·단추·이름표는 나눔스퀘어라운드(정해진 문구에만), 부탁 글·로봇 얼굴은 프리텐다드, 코드·값·기록은 D2Coding.
- 연필 테두리는 누를 수 있는 것에만 두른다. 입체는 마을, 사람, 로봇, 물건, 시작 단추 하나뿐이다.
- 모든 그림은 정투영, 50° 내려다봄, 북쪽이 위, 한 칸 192px. AI가 생성한 이미지는 쓰지 않는다.
- 저장소는 공개다. 유료 에셋, 컴퓨터 계정 이름이 든 경로, 학생 이름을 올리지 않는다.
- 자동 검사는 학생의 저장 파일(`user://` 바로 아래)을 읽거나 쓰지 않는다. `user://test_*/` 폴더만 쓰고 지운다.
- 화면 글과 오류 메시지는 쉬운 한국어 해요체. 코드 주석은 지금처럼 영어.
- 커밋 끝에 `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. `main`에는 커밋하지 않고, push는 제작자가 요청할 때만 한다.

## Review Focus

설계서에 적혀 있지 않지만 학생이 실제로 부딪힐 만한 것. 각각 맡은 작업에 검사를 넣었다.

1. **아주 큰 값.** `a = list(range(9999))`를 열 번 담은 목록은 지금 `_repr()`로 적는 데 53ms가 걸린다. 값을 매 순간 읽으면 화면이 멈춘다. 5ms 안에 줄여 적어야 한다. → 작업 4
2. **자기 자신을 담은 값.** `a = []` 다음 `a.append(a)`는 지금 `_repr()`에서 스택이 넘친다. 이제는 `print()` 없이도 값 칸이 이것을 읽는다. 파이썬처럼 `[[...]]`로 적어야 한다. → 작업 4
3. **저장할 수 없는 PC.** 용량이 없거나 폴더가 막혀도 게임은 계속되고, 학생에게 저장하지 못했다고 알려야 한다. → 작업 2, 11
4. **실행 중에 단추를 마구 누르기.** [실행]을 두 번 누르거나, 실행 중에 레벨을 바꾸거나 창을 닫아도 두 실행이 겹치지 않고 코드가 남아야 한다. → 작업 11
5. **5:4, 4:3 모니터.** 학교에는 1280×1024 모니터가 있다. 세로로 남는 자리가 생겨도 마을과 편집기가 겹치거나 잘리지 않아야 한다. → 작업 6, 10

---

## 시작 전에

- **실행 파일을 만드는 Godot 내보내기 틀**(공식 4.7.2 export templates, 약 1GB)이 이 PC에 없다. 작업 12에서 godotengine.org의 공식 파일을 내려받는다.
- 명령에서 쓰는 줄임말:

```bash
GODOT="$HOME/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
PY=../demo-work/.venv/Scripts/python.exe          # 그림 제작용. 저장소 밖에 있다
one(){ "$GODOT" --headless --path . --script res://tests/run_tests.gd -- --only=$1; }   # 새 검사 파일 하나
all(){ "$GODOT" --headless --path . --script res://tests/run_tests.gd; }                # 전체, 약 1분
```

- 새 `class_name`이나 그림을 더한 뒤에는 `"$GODOT" --headless --path . --import`를 한 번 실행한다.

## 파일 지도 (1단계가 끝났을 때)

| 파일 | 맡은 일 |
|---|---|
| `scripts/main.gd` | 레벨 열기, 실행, 채점, 해석기의 host. 그리지 않고 저장 파일을 직접 만지지 않는다 |
| `scripts/progress.gd` | 학생별 저장, 잠금, '지금 풀 차례' |
| `scripts/command_cards.gd` | 명령 조각 표, 레벨별 고르기, 줄 나누기 |
| `scripts/stage/stage_layout.gd` | 맵 → 칸 크기와 그림 자리(계산만) |
| `scripts/stage/lawn.gd` | 잔디, 흙길, 연못을 붓 자국으로 한 번 칠한 그림 |
| `scripts/stage/stage.gd` | 마을 한 장면. 물건, 바퀴 자국, 사람, 로봇을 품는다 |
| `scripts/stage/robot_view.gd`, `villager_view.gd` | 로봇과 마을 사람의 그림과 움직임 |
| `scripts/stage/sprites.gd` | `assets/sprites.json`을 읽어 그림과 발 자리를 준다 |
| `scripts/ui/paper.gd` | 색, 글꼴, 연필 선, 형광펜, 글 바꾸기 |
| `scripts/ui/code_panel.gd` | 편집기, 줄 표시, 자동 완성, 한 줄 기록 |
| `scripts/ui/card_panel.gd`, `request_panel.gd`, `value_strip.gd` | 명령 조각, 부탁 칸, 기억하는 값 |
| `scripts/ui/level_screen.gd` | 레벨 화면. 위의 부분들을 놓고 신호를 모은다 |
| `scripts/ui/level_list.gd` | 1, 2단계에만 쓰는 간단한 레벨 목록 |
| `art/` | 그림을 만드는 Python. 게임 실행에는 필요 없다 |
| `assets/`, `fonts/` | 뽑은 그림과 `sprites.json`, 글꼴과 라이선스 글 |
| `tests/village/test_*.gd` | 새 검사. 부분마다 파일 하나 |

지우는 것: `board.gd`, `robot.gd`, `villager.gd`, `camera_rig.gd`, `speech_bubble.gd`, `shaders/`, `tools/convert_unity_anims.py`. 설계서는 4단계에 지운다고 했으나 유료 에셋이 없으면 실패하는 13개 검사가 이 파일들에 묶여 있다. 쓰는 곳이 없어지는 작업 11에서 지우면 그때부터 전체 검사가 모두 통과한다. `chapter_menu.gd`와 `ui/theme.tres`는 3단계까지 둔다.

---

# 1단계. 움직이는 세 레벨

### Task 1: 브랜치와 검사 틀

**Files:**
- Modify: `tests/run_tests.gd`
- Create: `tests/village/test_harness.gd`, `tests/baseline_ok.txt`

**Interfaces:**
- Produces: `tests/village/test_<이름>.gd`는 `extends RefCounted`이고 `func run(t: SceneTree) -> void`(await 가능)를 가진다. 검사는 `t._expect(cond: bool, label: String)`, 코드 실행은 `t._run_source(level, source)`, `t._run_print(source, seed)`로 한다.

- [ ] **Step 1:** 지금 브랜치에 있는 14장 옮기기와 설계 문서를 먼저 커밋하고 새 브랜치를 만든다.

```bash
git add scripts/levels.gd tests/run_tests.gd && git commit -m "move the class chapter to 14"
git add docs/superpowers && git commit -m "add the paper village design and plan"
git switch -c feature/paper-village
```

- [ ] **Step 2:** 지금 통과하는 검사 이름을 남긴다. `all | tr -d '\r' | grep '^  ok ' | LC_ALL=C sort > tests/baseline_ok.txt` → 1,386줄. (두 번 돌려도 결과가 같은 것을 확인했다.)
- [ ] **Step 3: 실패하는 검사를 쓴다** — `tests/village/test_harness.gd`

```gdscript
extends RefCounted
func run(t: SceneTree) -> void:
	var found: PackedStringArray = t._scripts("res://scripts")
	t._expect("res://scripts/main.gd" in found, "harness: finds scripts")
	DirAccess.make_dir_recursive_absolute("user://test_harness/sub")
	FileAccess.open("user://test_harness/sub/a.gd", FileAccess.WRITE).close()
	t._expect(t._scripts("user://test_harness") == PackedStringArray(["user://test_harness/sub/a.gd"]), "harness: looks into subfolders")
```

- [ ] **Step 4:** `one harness` → `--only`를 모르므로 옛 검사가 전부 돌고 `harness:` 줄이 없다.
- [ ] **Step 5:** `run_tests.gd`에 `func _scripts(folder: String) -> PackedStringArray`(하위 폴더까지, 정렬)를 넣고 "Every script compiles"가 이것을 쓰게 한다. 검사 이름은 지금처럼 `파일이름.gd compiles`. `_run_all()`은 끝에 `tests/village/*.gd`를 차례로 부르고, `--only=이름`이 있으면 그 파일 하나만 부른다.
- [ ] **Step 6:** `one harness` → `2 checks, 0 failures`. `all` → `1401 checks, 13 failures`.
- [ ] **Step 7:** 커밋 `test: village test files and subfolder scripts`

---

### Task 2: 학생별 저장

**Files:**
- Create: `scripts/progress.gd`
- Test: `tests/village/test_progress.gd`

**Interfaces:**
- Consumes: `Levels.order()`, `Levels.prev_of(i)`, `Levels.star_count(mask)`, `Levels.skin_unlocked(i, total)`
- Produces: `class_name Progress extends RefCounted`

```gdscript
const MAX_NAME := 12
var open_all: bool = false            # dev runs open every level
signal save_failed                    # a write did not reach the disk
func _init(folder: String = "user://", read_only: bool = false) -> void
func students() -> Array[Dictionary]  # [{"id": "s001", "name": "민준", "stars": 12}], last opened first
func name_problem(text: String) -> String      # "" = usable
func create_student(text: String, take_old: bool = false) -> String   # new id (now open), or "" when name_problem() is not ""
func old_save() -> Dictionary                  # {} = none left to take, else {"stars": 12}
func removed_id(text: String) -> String        # a removed student with this name, or ""
func restore_student(id: String) -> bool       # back from removed/ and open
func open_student(id: String) -> bool
func rename_student(text: String) -> String    # "" = done, else the problem
func remove_student() -> void                  # moves the open student's file to removed/ and closes it
func student_id() -> String                    # "" = nobody
func student_name() -> String
func stars(i: int) -> int
func star_mask(i: int) -> int
func add_stars(i: int, mask: int) -> bool      # true when the level had no star before
func total_stars() -> int
func code(i: int) -> String                    # the saved code, else the level's starter
func has_own_code(i: int) -> bool              # saved and different from the starter
func set_code(i: int, text: String) -> void
func last_level() -> int
func set_last_level(i: int) -> void
func skin() -> int                             # 0 when the chosen one is not earned
func set_skin(i: int) -> void
func unlock_all() -> bool
func set_unlock_all(on: bool) -> void
func unlocked(i: int) -> bool                  # also true for `always_open`
var always_open: Array[int] = []               # review builds: levels open without the ones before them
func next_level() -> int                       # '지금 풀 차례'
func setting(key: String, fallback: Variant) -> Variant   # per PC: "muted", "fullscreen"
func set_setting(key: String, value: Variant) -> void
```

파일은 `<folder>/students/s001.cfg`(칸은 지금 `progress.cfg`와 같고 `meta/student`에 이름), `<folder>/settings.cfg`(`pc/muted`, `pc/fullscreen`, `pc/recent` = id 목록). 옛 기록을 이어받은 학생은 자기 파일의 `meta/from_old=true`로 표시한다. 이 표시는 별, 코드와 한 번에 저장되므로 중간에 꺼져도 두 학생이 이어받지 않는다. `removed/`에 있는 파일의 표시도 센다. 옛 파일에 `star_mask`가 없으면 지금 규칙대로 별 `n`개를 `(1 << n) - 1`로 읽는다.

- [ ] **Step 1: 실패하는 검사를 쓴다.** 폴더는 검사마다 `user://test_progress/<이름>/`을 새로 만든다.

```gdscript
func test_two_students_stay_apart(t):
	var p := _fresh("apart")
	var a := p.create_student("  민준 "); p.set_code(0, "move()"); p.add_stars(0, 7)
	var b := p.create_student("서연")
	t._expect(a == "s001" and b == "s002" and p.student_name() == "서연", "progress: ids and names")
	t._expect(p.stars(0) == 0 and not p.has_own_code(0) and p.code(0) == Levels.ALL[0]["starter"], "progress: a new student starts empty")
	p = _reopen("apart"); p.open_student(a)
	t._expect(p.student_name() == "민준" and p.star_mask(0) == 7 and p.code(0) == "move()", "progress: the first student kept everything")
	t._expect(p.students().map(func(s): return s["name"]) == ["민준", "서연"], "progress: last opened comes first")

func test_names(t):
	var p := _fresh("names"); p.create_student("민준")
	t._expect(p.name_problem(" ") == "이름을 적어 주세요.", "progress: empty name")
	t._expect(p.name_problem("가나다라마바사아자차카타파") == "이름은 12자까지 적을 수 있어요.", "progress: 13 letters")
	t._expect(p.name_problem("민준 ") == "이미 있는 이름이에요. 목록에서 고르거나 '2반 민준'처럼 적어 주세요.", "progress: same name")
	t._expect(p.create_student("민준") == "" and p.students().size() == 1, "progress: a taken name makes nothing")
	for odd in ["../a", "CON", "a/b:c*?", "[x]=\"1\"", "김 코딩"]:
		var id := p.create_student(odd); p = _reopen("names")
		t._expect(id != "" and p.open_student(id) and p.student_name() == odd, "progress: name %s survives" % odd)

func test_old_save(t):      # an old progress.cfg: stars without a mask, code, skin, muted
	var old := _old_file("old")   # stars/0=2, stars/1=3, star_mask/1=7, code/0="move()\n", meta/last_level=1, meta/muted=true
	var before := FileAccess.get_file_as_bytes(old)
	var p := _reopen("old"); t._expect(p.students().is_empty(), "progress: an old save is not a student yet")
	t._expect(p.old_save() == {"stars": 5}, "progress: the old save is offered")
	p.create_student("지우"); t._expect(p.total_stars() == 0 and not p.old_save().is_empty(), "progress: a student may say no")
	p.create_student("민준", true)
	t._expect([p.star_mask(0), p.star_mask(1), p.code(0), p.last_level(), p.setting("muted", false)] == [3, 7, "move()\n", 1, true], "progress: the student who says yes takes it")
	p.create_student("서연", true); t._expect(p.total_stars() == 0 and p.old_save().is_empty(), "progress: it is taken only once")
	t._expect(FileAccess.get_file_as_bytes(old) == before, "progress: the old file is untouched")

func test_next_level(t):
	var o := Levels.order(); var p := _fresh("next"); p.create_student("민준")
	t._expect(p.next_level() == o[0], "turn: a new student")
	p.add_stars(o[0], 1); p.set_last_level(o[0]); t._expect(p.next_level() == o[1], "turn: after the last solved one")
	p.set_unlock_all(true); p.set_last_level(o[9]); t._expect(p.next_level() == o[9], "turn: the last opened, unsolved")
	p.add_stars(o[9], 1); p.set_unlock_all(false); p.set_last_level(o[9])
	t._expect(p.unlocked(o[10]) and p.next_level() == o[10], "turn: skipped ahead, then locked again")
	p.add_stars(o[45], 1); p.set_last_level(o[45]); t._expect(p.next_level() == o[1], "turn: nothing after it, back to the first unsolved")
	for i in o: p.add_stars(i, 1)
	t._expect(p.next_level() == o[45], "turn: everything solved")
```

같은 파일에 깨진 파일과 실패를 넣는다.

| 검사 | 준비 | 확인 |
|---|---|---|
| `test_broken_file` | `s001.cfg`에 `[x\n` | `students()`가 비고, `s001.cfg.broken`이 생기며, 다음 `create_student`는 `s002` |
| `test_unfinished_write` | `s001.cfg` 없이 완전한 `s001.cfg.tmp`만 있음 / 둘 다 있음 | 앞은 tmp의 기록이 살아나고, 뒤는 `s001.cfg`가 남고 tmp가 지워진다 |
| `test_write_fails` | 저장 폴더 자리에 같은 이름의 파일을 둠 | `save_failed`가 나오고, `set_code` 뒤 `code()`는 새 글을 돌려준다. 막은 파일을 치우고 다음 `set_code`를 부르면 앞에서 못 쓴 별까지 함께 저장된다 |
| `test_old_taken_once` | 첫 학생이 이어받은 뒤 `settings.cfg`를 지움(그 사이에 PC가 꺼진 경우) / 첫 학생을 목록에서 뺌 | 둘째 학생은 두 경우 모두 빈 기록 |
| `test_two_windows` | 같은 폴더를 여는 `Progress` 둘이 같은 학생을 열고, 하나는 0번 레벨에 7, 다른 하나는 1번에 1을 더함 | 다시 읽으면 두 별이 모두 있다 |
| `test_nobody` | 학생을 열지 않고 `set_code(0,"x")` | `students/`에 파일이 생기지 않는다 |
| `test_read_only` | `Progress.new(폴더, true)`에서 `add_stars` | 폴더의 파일 바이트가 그대로 |
| `test_remove_rename` | 둘을 만들고 하나를 고치고 하나를 뺌 | 이름이 바뀌고, `removed/s002.cfg`가 있고, 다음 id는 `s003`. `removed_id(뺀 이름) == "s002"`이고 `restore_student("s002")` 뒤 별과 코드가 그대로다 |

- [ ] **Step 2:** `one progress` → `Progress`가 없어 실패한다.
- [ ] **Step 3:** `scripts/progress.gd`를 만든다. 쓰기는 `<파일>.tmp`에 `ConfigFile.save()`한 뒤 `DirAccess.rename_absolute()`로 바꿔치기한다(이미 있는 파일 위로 옮겨지는 것을 이 PC에서 확인했다). 깨진 파일의 `load()`는 `ERR_PARSE_ERROR`(43), 없는 파일은 `ERR_FILE_NOT_FOUND`(7)이다. 쓰기 전에 파일을 다시 읽어 별은 합치고(OR), 코드는 이 창에서 고친 레벨만 덮어쓴다. 게임 창을 두 개 띄워도 별이 사라지지 않게 하려는 것이다. 새 번호는 `students/`와 `removed/`에 있는 모든 `s###`(`.broken` 포함) 중 가장 큰 번호 + 1.
- [ ] **Step 4:** `one progress` → 0 failures.
- [ ] **Step 5:** 커밋 `feat: a save file per student`

---

### Task 3: 명령 조각 표와 레벨 데이터

**Files:**
- Create: `scripts/command_cards.gd`, `tests/village/cards_before.json`
- Modify: `scripts/main.gd`(표를 옮긴다), `scripts/levels.gd:1190-1220`, `scripts/dialogue.gd`(3번 레벨 힌트 한 줄), `scripts/progress_export.gd`, `tests/run_tests.gd`(내보내기와 별 글 검사)
- Test: `tests/village/test_cards.gd`

**Interfaces:**
- Produces: `class_name CommandCards`
  - `static func for_level(level: Dictionary) -> Array[Dictionary]` — `{"label","snippet","tip": String, "kind": "command"|"check"|"flow"|"value", "inline": bool}`. 순서, 중복과 금지 명령을 빼는 규칙은 지금 `_build_palette`와 같다.
  - `static func rows(cards: Array[Dictionary], measure: Callable, width: float = 590, first: float = 390) -> Array` — 명령, 확인, 흐름, 값 순서로 모으되 줄을 바꾸지 않고 이어 놓는다. 조각 폭 = `measure.call(label) + 22`, 사이 7. 첫 줄이 390인 것은 오른쪽에 [명령 책]과 [접기]가 있기 때문이다.
  - `static func banned_text(level: Dictionary, measure: Callable, width: float) -> String` — `못 쓰는 것: at_goal(), is_blocked()`, 넘치면 `… 외 6개`, 없으면 `""`

- [ ] **Step 1:** 옮기기 전에 지금 표에서 46개 레벨의 `[label, snippet, inline, kind]`를 뽑아 `cards_before.json`에 저장한다. 종류는 `COLOR_CMD`→command, `COLOR_COND`→check, `COLOR_FLOW`→flow, `COLOR_VAR`→value.
- [ ] **Step 2: 실패하는 검사를 쓴다**
  - 46개 레벨에서 `for_level()`이 `cards_before.json`과 같다.
  - `print()`의 설명은 `값을 실행 기록에 보여 줘요`, `get_x()`는 `로봇의 가로 위치 (판 위에 적힌 숫자)`, `get_y()`는 `로봇의 세로 위치 (판 왼쪽에 적힌 숫자)`.
  - `Levels.SKINS`는 7개이고 0번 `청록 #12B5AE`, 2번 `솔잎 #1E6B4F`, 4번 `자두 #8E3B6E`. 나머지 네 개와 모든 `stars`는 그대로.
  - `Levels.star_text({"kind": "clear"}) == "부탁 해결"`, `ProgressExport.HEADER[5] == "클리어"`, `HEADER[0] == "이름"`.
  - `ProgressExport.file_name("김/코딩", "2026-12-22_101500") == "code_village_김_코딩_2026-12-22_101500.csv"`
  - 24, 25, 27번의 부탁 글에 `{'apple': `가 있고 `{"apple"`이 없다.
  - 3번 레벨의 힌트(`Dialogue.LEVELS[2]["hints"][0]`)에 `로봇 머리 위의 화살표`가 있고 `발밑`이 없다.
- [ ] **Step 3:** `one cards` → 실패.
- [ ] **Step 4:** 표를 `command_cards.gd`로 옮기고 `main.gd`의 팔레트와 자동 완성이 이것을 쓰게 한다. `git checkout origin/feature/student-name -- scripts/progress_export.gd`로 PR #16의 파일을 가져오고(파일 이름에 쓸 수 없는 글자를 `_`로 바꾸는 일도 이 파일이 한다), `main.gd`는 이름을 빈 글로 넘긴다. `run_tests.gd`의 내보내기 묶음도 같은 브랜치의 것으로 바꾸고(검사 3개가 늘어난다), 별 도움말 검사의 `클리어`를 `부탁 해결`로 바꾼다.
- [ ] **Step 5:** `one cards` → 0 failures. `all` → 실패는 처음과 같은 13개뿐이다.
- [ ] **Step 6:** 커밋 `refactor: command cards in their own file; new skins and texts`

---

### Task 4: 로봇이 기억하는 값

**Files:**
- Modify: `scripts/code_interpreter.gd` (`_repr` 5265줄 근처, 새 함수 두 개)
- Test: `tests/village/test_values.gd`

**Interfaces:**
- Produces:
  - `func visible_values() -> Dictionary` — `{"scope": "" | "walk", "values": [{"name": "n", "value": Variant}]}`. 읽기만 한다. 함수 안이면 `_frames.back()`의 값, 메서드 안이면 `self` 대신 그 객체의 `fields`를 `self.steps` 같은 이름으로 넣는다. `kind`가 `func`, `lambda`, `class`, `module`, `modfn`, `builtin`, `method`, `bound`, `robotfn`인 값은 뺀다.
  - `static func short_repr(v: Variant, max_items: int = 12, max_text: int = 60) -> String` — 파이썬 표기. `max_items`개를 넘으면 앞의 `max_items`개 뒤에 `… 10개`(전체 개수)를 적고, 60자를 넘는 글자 값은 `…`으로 줄인다. 줄인 뒤에 표기를 만들므로 큰 값도 빠르다.

- [ ] **Step 1: 실패하는 검사를 쓴다.** 오른쪽 값은 진짜 파이썬의 출력이다.

```gdscript
const PYTHON := [      # [code, printed]
	["print([\"I'm\"])", "[\"I'm\"]"],
	["print(['a\"b\\'c'])", "['a\"b\\'c']"],
	["print(['x\\\\y'])", "['x\\\\y']"],
	["print(['l\\nm'])", "['l\\nm']"],
	["a = []\na.append(a)\nprint(a)", "[[...]]"],
	["d = {}\nd['x'] = d\nprint(d)", "{'x': {...}}"],
	["a = [1]\nprint([a, a])", "[[1], [1]]"],     # the same list twice is not a loop
]
```

| 실행한 코드 | 확인 |
|---|---|
| `count = {'apple': 1}`<br>`def f():`<br>`    pass`<br>`import math` | 값은 `count` 하나, `scope == ""` |
| `def walk(n):`<br>`    k = n + 1`<br>`    move()`<br>`walk(2)` 에서 `move()`가 불린 때 | `scope == "walk"`, 이름은 `n`, `k` |
| `class W:`<br>`    def __init__(self):`<br>`        self.steps = 2`<br>`        move()`<br>`W()` 에서 `move()`가 불린 때 | `scope == "__init__"`, 이름은 `self.steps`만 |
| `a = list(range(9999))`<br>`b = [a] * 10` | `visible_values()`와 두 값의 `short_repr`를 합해 5ms 미만 |
| `['apple', 'corn'] * 5` | `short_repr(v, 2) == "['apple', 'corn', … 10개]"` |
| `a = list(range(9999))`<br>`b = [a] * 10`<br>`repeat 50:`<br>`    c = b` 를 끝까지 실행 | 전체 500ms 미만(지금은 대입할 때마다 53ms) |
| 아직 실행하지 않은 해석기 | `{"scope": "", "values": []}` |

- [ ] **Step 2:** `one values` → 실패. 자기 자신을 담은 값에서는 `Stack overflow`가 나온다.
- [ ] **Step 3:** `_repr(v, seen: Array = [])`로 바꿔 지금 적고 있는 목록, 튜플, 딕셔너리, 집합을 `is_same()`으로 찾는다. 따옴표는 파이썬 규칙을 따른다(작은따옴표만 들었으면 큰따옴표로 감싼다). 이어서 `short_repr`과 `visible_values`를 넣고, 대입할 때마다 값 전체를 적는 `code_interpreter.gd:1954`의 `_repr(v)`를 `short_repr(v)`로 바꾼다.
- [ ] **Step 4:** `one values` → 0 failures. `all` → 새 실패 없음(해석기 검사가 모두 그대로 통과해야 한다).
- [ ] **Step 5:** 커밋 `feat: read the visible values; repr quotes and loops like Python`

---

### Task 5: 그림 만드는 과정과 1단계 그림

**Files:**
- Create: `art/make.py`, `art/README.md`, `art/kit/`(`toy.py`, `models.py`, `buildings.py`, `scenery.py`), `art/ink.py`(연필 선, 겹치기, 그림자), `art/brushes.py`, `art/requirements.txt`, `assets/sprites/*.png`, `assets/sprites.json`, `scripts/stage/sprites.gd`
- Modify: `project.godot`(`[importer_defaults]`의 `texture`에 `"mipmaps/generate": true`)
- Test: `tests/village/test_assets.gd`

**Interfaces:**
- Produces:
  - `python art/make.py [--only 이름,이름*] [--samples 48]` → `assets/sprites/`와 `assets/sprites.json`. 경로는 모두 파일 위치에서 계산한다.
  - `sprites.json`: `{"robot_090": {"w": 365, "h": 326, "foot": [182.5, 214.5], "box": [x, y, w, h], "cell": 192}}`. `foot`은 모형의 원점이 찍힌 점이고 `foot.y = h/2 + cy*0.766*192`. `box`는 그림자를 뺀 그림의 실제 네모로, 가림 검사에 쓴다.
  - 틀의 크기: 로봇은 1.9×1.7칸에 `cy = 0.35`(`demo-work/sprites.py`), 나머지는 모형이 화면에서 차지하는 네모에 0.15칸 여백. 그래서 시안에 틀이 없는 집, 나무, 가로등, 울타리도 손으로 재지 않는다.
  - `class_name Sprites`: `static func texture(name: String) -> Texture2D`, `static func info(name: String) -> Dictionary`, `static func rect(name: String, foot: Vector2, cell: float, size: float = 1.0) -> Rect2`

그림 이름(1단계):

| 묶음 | 이름 |
|---|---|
| 로봇 | `robot_000`…`robot_345`(15도씩 24장. 북쪽이 000이고 시계 방향. 모형의 회전값은 `180 − 각도`), `robot_head`, `robot_screen`(얼굴 화면 자리만 흰 그림), `arrow_000`…`arrow_345`. 몸통과 머리는 칠하는 자리를 흰색으로 뽑고 같은 크기의 `_m`(칠할 자리만 흰 그림)을 함께 낸다. 화살표는 노란색 그대로. **몸통, 머리, 화살표는 로봇 전체를 같은 틀, 같은 기울기(`lean=8`)로 놓고 다른 부분을 숨겨 찍는다.** 같은 `foot`에 겹치면 자리가 저절로 맞는다 |
| 물건 | `tile_0`…`tile_3`, `apple`, `carrot`, `corn`, `flag`, `icon_apple`, `icon_carrot`, `icon_corn`, `box_apple`, `box_carrot`, `box_corn` |
| 사람 | `granny`(모형 이름은 `marta`), `ivan`, `olga`와 얼굴 `granny_idle`, `granny_talk`, `granny_happy`, `granny_worry`(셋 모두) |
| 배경 | `ch01`, `ch03`, `ch10`, `house_0`…`house_3`, `tree_0`…`tree_4`, `lamp`, `bench`, `fence`, `duck` |
| 붓과 풀 | `brush_big`, `brush_mid`, `brush_small`, `brush_sand`, `brush_wet`(한 장에 획 24개를 세로로), `tuft_0`…`tuft_3` |
| 새로 만들 코드 | `_m`, 화살표 따로 찍기, `tile_*`의 네 무늬, `button_run`은 시안에 없다. 앞의 둘은 재질을 바꿔 다시 찍고, `tile_*`는 `models.tile()`의 `seed` 네 개, `button_run`은 `ui.py`의 시작 단추 판을 쓴다 |
| UI | `button_run`(시작 단추의 입체 판) |

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - 위 이름이 모두 `sprites.json`과 파일에 있고, 크기가 적힌 값과 같으며, `foot`이 그림 안에 있다.
  - `cell`이 모두 192다(`icon_`, `box_`, `brush_`, `button_`, 얼굴은 빼고).
  - 네 모서리의 알파가 0이다. `_m`은 짝과 크기가 같고 흰 칸이 5%보다 많다.
  - `robot_090`의 흰 칸 무게중심이 `robot_270`보다 오른쪽에 있다(방향이 뒤집히지 않았다).
  - `art/`의 글 파일과 `sprites.json`에 `Users/`, `Users\`, `C:`, `D:`가 없다.
  - `Sprites.rect("robot_090", Vector2(800, 450), 96)`의 폭이 `182.5`다(0.5 안에서).
- [ ] **Step 2:** `one assets` → 실패.
- [ ] **Step 3:** `demo-work`의 `toy.py`, `models.py`, `buildings.py`, `map2.py`(나무, 상자), `scene1.py`(가로등, 벤치, 오리), `lineart.py`, `pencil.py`, `overlay.py`, `soften.py`, `ground.py`(붓)에서 쓰는 함수만 옮긴다. `web/`과 글꼴 경로가 든 파일은 가져오지 않는다. 순서는 뽑기 → 연필 선 → 절반 진하기로 겹치기 → 그림자의 푸른 기 빼기.
- [ ] **Step 4:** 먼저 `$PY art/make.py --only robot_090,arrow_090,robot_head,tile_0`로 네 장을 뽑아 승인한 그림의 로봇과 나란히 본다. 색과 선이 맞으면 나머지를 뽑는다(한 장에 4초쯤).
- [ ] **Step 5:** 마을 사람의 얼굴 네 장을 만든다. 말하기는 입을 연 것, 기쁨은 웃는 눈과 큰 입, 걱정은 모인 눈썹과 작은 입. `models.py`의 `face()`에 `mood` 값을 더한다.
- [ ] **Step 6:** `one assets` → 0 failures.
- [ ] **Step 7:** 커밋 `feat: picture pipeline and the first set of pictures`

---

### Task 6: 마을의 자리 계산

**Files:**
- Create: `scripts/stage/stage_layout.gd`
- Test: `tests/village/test_layout.gd`

**Interfaces:**
- Consumes: `GridWorld`의 맵 글자(`Levels.for_map(level, m)["map"]` 줄들), `Levels.chapter_of(i)`
- Produces: `class_name StageLayout`

```gdscript
const TILT := 0.766044          # screen height of one cell of ground
const LIFT := 0.642788          # screen height of one cell of height
const TILE_TOP := 0.145
static func plan(map_rows: Array, chapter: int, level: int, map: int, area: Rect2) -> Dictionary
# {"cell": float, "origin": Vector2, "follow": bool, "box": Rect2i, "path": Array[Vector2i],
#  "props": [{"sprite": String, "at": Vector2, "size": float}],   back to front; "at" in cells
#  "villager": Vector2, "roads": Array[PackedVector2Array], "numbers": bool, "fog": Array[Vector2i],
#  "coast": PackedVector2Array (screen), "pond": Rect2 (screen, empty = none)}
static func point(plan: Dictionary, cell: Vector2, height: float = TILE_TOP) -> Vector2   # the middle of a cell, on screen
```

`box`는 `#`이 아닌 칸을 모두 담는 가장 작은 네모, `w`, `h`는 그 크기다. `cell = min(104, area.w/(w+0.9), area.h/((h+0.45)*0.766+1.3))`. 56보다 작으면 `follow = true`이고 `cell = 64`.

- [ ] **Step 1: 실패하는 검사를 쓴다.** `area = Rect2(672, 206, 905, 560)`

| 검사 | 확인 |
|---|---|
| 칸 크기 | 3번 `104.0`, 6번 `91.4`, 24번 첫 길 `83.0`, 셋째 길 `101.7`(0.1 안에서) |
| 125개 맵 | 41번의 둘째, 셋째 길만 `follow`. 나머지는 `cell >= 56`이고 가장 작은 값은 `56.9` |
| 길이 화면 안에 있다 | `follow`가 아닌 맵에서 모든 `path` 칸의 네 모서리가 `area` 안에 있다 |
| 배경이 길을 가리지 않는다 | 모든 `props`와 `villager`의 그림 네모(`size_of()`의 `box`에 `size`를 곱한 것)가 어떤 길 칸의 윗면과도 겹치지 않는다. 길보다 앞(아래)에 서는 것도 본다 |
| 배치가 비어 있지 않다 | 125개 맵 모두 그 챕터의 건물 하나, 집이나 나무 셋 이상, 마을 사람이 놓인다 |
| 같은 맵은 같은 모습 | 두 번 불러 `==` |
| 다른 레벨은 다른 모습 | 6번과 24번의 `props`가 다르다 |
| 숫자와 안개 | `numbers`는 13, 21, 22, 23, 43, 45, 46번에서만, `fog`는 9, 31, 39번에서만 있다 |
| 5:4 화면 | `area = Rect2(672, 206, 905, 940)`에서도 위의 길, 가림 검사가 통과한다 |

- [ ] **Step 2:** `one layout` → 실패.
- [ ] **Step 3:** `plan()`을 만든다. 무작위는 `RandomNumberGenerator`의 seed를 `chapter * 10000 + level * 10 + map`으로 정해 쓴다. 챕터 건물을 길 위쪽 왼편에 먼저 놓고, 마을 사람을 목표 바로 뒤 옆 칸에, 그다음 집, 나무, 작은 것을 겹치지 않는 자리에만 놓는다. 자리가 좁으면 `size`를 0.6까지 줄여 보고, 그래도 없으면 놓지 않는다. 그림 크기는 `static func size_of(name: String) -> Dictionary`(`foot`, `box`)로만 읽는다. `sprites.json`에 있으면 그것을, 아직 없는 건물 12채와 사람 9명(작업 13)은 이 파일의 표 `PLANNED`를 쓴다. `PLANNED`의 건물은 만들어진 세 건물 가운데 가장 큰 `box`, 사람은 세 사람 가운데 가장 큰 `box`다. `coast`는 `area`를 따라 100px마다 점을 놓고 ±10px 흔든 닫힌 선이다. `pond`는 길과 배경에서 떨어진 자리가 있을 때만 놓는다.
- [ ] **Step 4:** `one layout` → 0 failures. 커밋 `feat: work out where everything stands`

---

### Task 7: 종이 화면의 도구

**Files:**
- Create: `scripts/ui/paper.gd`, `fonts/`(NanumSquareRound B, EB / Pretendard Medium, Bold, ExtraBold / D2Coding Regular, Bold와 각각의 라이선스 글)
- Test: `tests/village/test_paper.gd`

**Interfaces:**
- Produces: `class_name Paper`
  - 색 상수는 설계서 5.1의 표 그대로: `PAPER #FBFCFA`, `INK #22304A`, `SOFT #4E586E`, `PENCIL #4A5268`, `TEAL #0B7F7B`, `CODE_BG #132747`, `CODE_TEXT #E8EEFB`, `LINE_NO #9AA6C1`, `VALUE #7E5200`, `MARKER #FBDF86`, `RUN_LINE #4A4A3E`, `RUN_EDGE #FFC83D`, `CODE_KIND`와 `CARD_KIND`(command, check, flow, value)
  - `static func font(role: String) -> Font` — `"title"`, `"body"`, `"bold"`, `"face"`, `"code"`, `"code_bold"`
  - `static func theme() -> Theme`
  - `static func sketch(on: CanvasItem, rect: Rect2, fill: Color, thin: bool, seed_value: int) -> void` — 살짝 흔들리는 연필 테두리 두 번(`demo-work/web/paper.js`의 `sketch`와 같은 굵기 1.7과 0.9, 얇은 것은 1.25와 0.6)
  - `static func rich(text: String) -> String` — `[code]` 안은 코드 글꼴, 여러 강조색은 형광펜 바탕(`[bgcolor=#FBDF86]`) 하나로, 코드 속 `[`는 `[lb]`
  - `static func line_count(text: String, width: float, size: int) -> int`
  - `static func contrast(a: Color, b: Color) -> float`

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - `rich("a [code]s[0][/code] b")`에 `s[lb]0]`이 있다. `rich("[color=#e6b8e0]딕셔너리[/color]")`에 `#e6b8e0`이 없고 `#FBDF86`이 있다.
  - 46개 레벨의 부탁 글과 못 쓰는 명령 줄을 합쳐 폭 540, 18px에서 6줄 이하다. 5줄 이상인 레벨은 `[43]`다. 모든 힌트는 4줄 이하다.
  - 글자색과 바탕 13쌍의 명암비가 4.5 이상이다(글자 3색과 종이, 코드 글자 5색과 줄 번호의 코드 바탕, 명령 조각 4색 위의 `INK`).
  - `title` 글꼴이 챕터 이름, 레벨 제목, 단추 글에 나오는 글자를 모두 가진다(`Font.has_char`).
  - 글꼴 파일 7개와 라이선스 글 3개가 `fonts/`에 있다.
  - `CommandCards.rows()`를 실제 `code` 글꼴 16px로 계산하면 네 줄을 넘는 레벨이 `[20, 23, 39, 41, 42, 43, 45, 46]`이다.
- [ ] **Step 2:** `one paper` → 실패.
- [ ] **Step 3:** 글꼴을 각 배포처의 공식 파일로 `fonts/`에 넣는다(세 글꼴 모두 OFL). 이어서 `paper.gd`를 만든다.
- [ ] **Step 4:** `one paper` → 0 failures. 줄 수나 접힘 목록이 다르면 글꼴이나 폭이 설계서와 다른 것이므로 목록을 고치지 말고 원인을 찾는다.
- [ ] **Step 5:** 커밋 `feat: paper look, fonts and text rules`

---

### Task 8: 로봇과 마을 사람

**Files:**
- Create: `scripts/stage/robot_view.gd`, `scripts/stage/villager_view.gd`, `scripts/stage/tint.gdshader`
- Test: `tests/village/test_actors.gd`

**Interfaces:**
- Produces:
  - `class_name RobotView extends Node2D`: `place(cell: Vector2, dir: int)`, `move_to(cell: Vector2, seconds: float)`, `turn(quarters: int, seconds: float)`(`+1` = 오른쪽), `bump(seconds)`, `pick_up(seconds)`, `shrug(seconds)`, `celebrate()`, `set_color(color: Color)`, `set_name_tag(text: String)`, `show_face(kind: String, text: String = "")`, `blink(seconds)`(`wait()`에 쓴다), `signal face_changed(kind: String, text: String)`. 움직이는 것은 모두 `await`할 수 있다. 맵의 칸을 받고, 화면 자리는 `var to_screen: Callable`(칸 → `Vector2`)과 `var cell_size: float`로 구한다. 둘은 `Stage`가 정해 주고 창 크기가 바뀌면 다시 정한 뒤 `refresh()`를 부른다.
  - `static func frame_for(degrees: float) -> String`, `static func face_text(value: Variant) -> String`
  - `class_name VillagerView extends Node2D`: `setup(who: String)`, `mood(kind: String)`, `talk(on: bool)`, `signal mood_changed(kind: String)`. 종류는 `idle`, `talk`, `happy`, `worry`.

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - `frame_for(0) == "000"`, `frame_for(97) == "090"`, `frame_for(98) == "105"`, `frame_for(-90) == "270"`, `frame_for(359) == "000"`
  - 북쪽(0)에서 `turn(-1, 0.05)` → 방향 3, 그림 `robot_270`. 오른쪽으로 네 번 돌면 처음 그림.
  - 서쪽(3)에서 `turn(1, …)` 도중의 각도가 270 → 360으로 늘어난다(270도를 거꾸로 돌지 않는다).
  - `move_to(Vector2(3, 1), 0.05)`, `bump(0.05)`, `pick_up(0.05)`, `shrug(0.05)`가 끝나면 자리와 기울기가 딱 맞게 돌아온다.
  - `place()`를 움직이는 도중에 불러도 그 자리에 남는다. `to_screen`을 바꾸고 `refresh()`를 부르면 같은 칸의 새 자리로 옮겨 간다.
  - `face_text(true) == "참"`, `face_text(7) == "7"`, `face_text(1234) == ""`, `face_text("a") == ""`
- [ ] **Step 2:** `one actors` → 실패.
- [ ] **Step 3:** 만든다. 시간은 1배속에서 한 칸 0.5초(가운데서 칸의 7%만큼 튀어 오름), 돌기 0.35초(머리가 도는 쪽으로 6도), 부딪힘과 고개 젓기 0.6초, 성공 1.2초(두 번 뛰고 화살표가 한 바퀴). 색칠 셰이더는 `mix(base, base * tint, mask)`. 얼굴의 눈과 입은 `demo-work/web/common.js`의 `face()` 모양을 그린다. 글자는 프리텐다드 ExtraBold, 색 `#A6FFE9`.
- [ ] **Step 4:** `one actors` → 0 failures.
- [ ] **Step 5:** 커밋 `feat: robot and villager views`

---

### Task 9: 잔디와 마을 그리기

**Files:**
- Create: `scripts/stage/lawn.gd`, `scripts/stage/stage.gd`
- Test: `tests/village/test_stage.gd`

**Interfaces:**
- Consumes: `StageLayout.plan()`, `StageLayout.point()`, `Sprites`, `RobotView`, `VillagerView`
- Produces:
  - `class_name Lawn extends SubViewport`: `func paint(plan: Dictionary, area: Rect2, scale: float) -> void`. 한 번만 칠하고 멈춘다(`UPDATE_ONCE`).
  - `class_name Stage extends Control`: `area: Rect2`, `func show_map(world: GridWorld, level: int, map: int) -> void`, `reset(world)`, `sync(world)`, `collect(cell: Vector2i)`, `trail(from: Vector2i, to: Vector2i)`, `clear_trail()`, `robot(i: int) -> RobotView`, `var villager: VillagerView`. 1단계에 나오지 않는 `open_door`, `move_horses`, `put_parcel`, `put_item`은 2단계에 만든다.
  - 바퀴 자국은 `func trails() -> Array` → `[{"from": Vector2i, "to": Vector2i, "alpha": float}]`, 오래된 것부터.

- [ ] **Step 1: 실패하는 검사를 쓴다**(그리지 않고 상태만 본다)
  - 24번 첫 길: 물건 그림이 6개다(`A` 2, `C` 2, `K` 2). `collect(Vector2i(2, 1))` 뒤 5개, `reset()` 뒤 다시 6개.
  - `world`에서 물건 둘을 줍고 `sync(world)` → 4개.
  - `trail()`을 네 번 부르면 자국은 최근 3개이고 진하기는 `[0.38, 0.58, 0.8]`. `reset()` 뒤에는 0개.
  - `show_map()`을 두 번 불러도 자식 노드 수가 같다.
  - `reset()`은 잔디를 다시 칠하지 않는다(`Lawn.paint_count`가 그대로).
- [ ] **Step 2:** `one stage` → 실패.
- [ ] **Step 3:** `lawn.gd`를 만든다. `demo-work/ground1.py`의 `build1()`에서 획을 놓는 차례와 색만 따르고, 고정된 해안선과 연못 대신 `plan.coast`와 `plan.pond`를 쓴다. 안쪽인지는 `Geometry2D.is_point_in_polygon()`, 가장자리의 획 방향은 가장 가까운 해안선의 방향으로 정한다: 가장자리가 고르지 않은 잔디 바탕 → 큰 획 1,100 → 중간 획 1,250 → 덧칠 650 → 짧은 풀 700 → 흙길(`plan.roads`를 따라 점마다 네 획) → 꽃. 색 목록과 획의 크기, 투명도도 그 파일의 값을 쓴다. 무작위 seed는 `StageLayout`과 같다. 창 크기가 바뀌면 다시 칠한다.
- [ ] **Step 4:** `stage.gd`를 만든다. 뒤에서 앞으로: 종이 → 잔디 → 배경 → 나무 판 → 목표 고리 → 바퀴 자국(두 줄의 점선, `#7A4B1C`) → 물건과 깃발 → 사람과 로봇 → 앞쪽 나무. 발치마다 `tuft_*`를 덧댄다. `follow`인 맵은 마을 전체를 담은 노드를 옮겨 로봇이 화면 가운데 오게 하고 양 끝에서 멈춘다. 로봇의 자리 계산은 그대로다. 목표 고리는 은은하게 밝아졌다 어두워지고, 주운 물건은 0.5초 동안 튀어 올라 로봇에게 간다.
- [ ] **Step 5:** `one stage` → 0 failures.
- [ ] **Step 6: 눈으로 확인한다.** 24번을 찍어 `docs/superpowers/specs/img/level-v3.jpg`와 나란히 놓고 본다. 잔디의 붓 자국, 판의 색, 물건 크기, 그림자가 땅에 붙어 보이는지를 확인하고 다르면 고친다. 비교 그림은 `build/compare/`(저장소에 올리지 않음)에 둔다.
- [ ] **Step 7:** 3번 레벨에서 로봇이 도는 동안 여덟 장을 이어 찍는다. 몸통과 화살표가 같은 쪽을 가리키고 머리가 몸통에서 떨어지지 않아야 한다.
- [ ] **Step 8:** 커밋 `feat: painted village stage`

---

### Task 10: 레벨 화면

**Files:**
- Create: `scripts/ui/code_panel.gd`, `card_panel.gd`, `request_panel.gd`, `value_strip.gd`, `level_screen.gd`, `level_list.gd`
- Test: `tests/village/test_screen.gd`

**Interfaces:**
- Consumes: `CommandCards`, `Paper`, `Stage`, `CodeInterpreter.short_repr`
- Produces:

```gdscript
class_name LevelScreen extends Control
signal run_pressed; signal step_pressed; signal fast_pressed; signal reset_pressed
signal list_pressed; signal mute_pressed; signal speed_changed(value: float); signal code_changed
var code: CodePanel; var cards: CardPanel; var request: RequestPanel; var values: ValueStrip; var stage: Stage
func show_level(index: int, goals: Array[Dictionary], mask: int) -> void
func set_running(running: bool, stepping: bool) -> void
func set_counts(lines: int, count: int, map: int, maps: int, picked: Array, total: int) -> void   # count: commands or executed steps
func log_line(text: String, kind: String) -> void     # "info", "value", "true", "false", "warn", "error", "ok"
func set_muted(on: bool) -> void

class_name CodePanel extends Control
var text: String
func insert(snippet: String, inline: bool) -> void
func mark_running(line: int) -> void                  # -1 = none
func mark_result(line: int, value: bool) -> void      # 참/거짓 at the end of the line
func mark_error(line: int) -> void
func clear_marks() -> void
func set_level(level: Dictionary) -> void             # completion offers and bans
func set_folded(folded: bool) -> void                 # 11 or 15 lines

class_name CardPanel extends Control     # signal picked(snippet, inline); func show_cards(level); var folded: bool
class_name RequestPanel extends Control  # func show_request(index: int); func say(label: String, text: String, mood: String); func back_to_request()
class_name ValueStrip extends Control    # func show_values(state: Dictionary); func clear(); func add_log(text, kind); func fitted() -> Array[String]
class_name LevelList extends Control     # signal level_chosen(index: int); func open(numbers: Array, progress: Progress)
```

자리(px, 1600×900): 왼쪽 칸 x 28 폭 592. 단추 줄 y 34, 별 y 94, 편집기 y 152 높이 414(한 줄 기록 40 포함, 줄 높이 32, 19px), 명령 조각 y 584(조각 33, 사이 9), 실행 단추 y 776 높이 64. 접는 선 x 643. 얼굴 (664, 28) 116×122, 이름 (790, 32), 부탁 글 (790, 58) 폭 540. 길과 주운 물건 x 1336. 마을 `Rect2(672, 206 + extra, 905, 560 - extra)`, `extra = max(0, 줄 수 - 4) * 28`. 값 칸 x 668~1572, y 776~860. 접으면 편집기 높이 542, 조각 y 712. 화면이 더 높으면 남는 높이를 편집기와 마을에 주고, 실행 단추와 값 칸을 아래에 붙인다.

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - 1600×900에서 3, 6, 24번을 열면 위의 자리와 같고, 보이는 `Control` 가운데 서로 겹치는 단추가 없으며, 단추 글이 잘리지 않는다. 1600×1280(5:4)과 1707×900에서도 겹치거나 화면 밖으로 나가지 않는다.
  - `insert("if is_blocked():\n    ", false)`를 들여쓴 줄에서 부르면 지금 `_insert_snippet`과 같은 글이 된다(4칸 안에서 부르면 둘째 줄이 8칸).
  - `mark_running(3)` 뒤 `mark_running(5)`: 3번 줄의 바탕은 투명, 5번 줄은 `RUN_LINE`. `mark_error(2)`는 `mark_running(-1)` 뒤에도 남고 코드를 고치면 사라진다.
  - 자동 완성: 24번에서 `it`까지 치면 `item_here()`가 있고, 금지된 명령은 나오지 않는다.
  - 값 칸: `{"scope": "", "values": [item='corn', count={...}]}` → `fitted()`가 `["item = 'corn'", "count = {'apple': 1, 'carrot': 1, 'corn': 1}"]`. 20개짜리 목록 세 개를 넣어도 세 줄 안이고 마지막이 `외 N개`다. `scope == "walk"`면 제목이 `walk() 안의 값`.
  - 값이 바뀐 이름만 형광펜 상태이고, `item='corn'`은 상자 없이 물건 그림 하나, `count`는 상자 세 개이고 상자마다 키와 값이 적혀 있다. 물건이 일곱 개면 그림이 없다.
  - `set_running(true, false)` 뒤 단추 글이 `계속`, `한 단계`, `끝까지`, `처음으로`이고 `계속`이 눌리지 않는다. `set_running(true, true)`면 눌린다.
  - `log_line`에 넣은 `[b]`는 글자 그대로 보인다.
- [ ] **Step 2:** `one screen` → 실패.
- [ ] **Step 3:** 여섯 파일을 만든다. 자동 완성은 `main.gd`의 `_on_completion_requested`, `_in_code`, `_on_code_changed`를 옮긴다. 코드 색은 `CodeHighlighter`에 `Paper.CODE_KIND`로 넣는다. 한 줄 기록은 평소 한 줄, 오류면 세 줄까지 늘어난다.
- [ ] **Step 4:** `one screen` → 0 failures. 커밋 `feat: level screen`

---

### Task 11: 게임에 연결하기

**Files:**
- Modify: `scripts/main.gd`(화면과 저장 부분을 걷어 낸다), `scenes/main.tscn`(뿌리 `Main` 하나만 남긴다), `project.godot`, `scripts/dialogue.gd`(`look`을 지운다), `tests/run_tests.gd`(지운 파일의 검사), `CLAUDE.md`(구조 설명)
- Delete: 파일 지도의 "지우는 것"
- Test: `tests/village/test_game.gd`

**Interfaces:**
- Consumes: 작업 2~10의 모든 부분
- Produces: `main.gd`의 `var progress: Progress`(노드를 넣기 전에 바꿔 끼울 수 있다), `var screen: LevelScreen`, `func open_level(index: int) -> void`, `func start_run(step: bool, fast: bool = false) -> void`(끝날 때까지 `await`), `const SAVE_FOLDER := "user://review/"`(3단계에서 `user://`로 바꾼다). 해석기의 host 함수 이름은 그대로.

| 지금 부르는 것 | 새로 부르는 것 |
|---|---|
| `_board.build(w)` / `reset_items(w)` | `stage.show_map(w, level, map)` / `stage.reset(w)` |
| `_board.collect_apple(c)` | `stage.collect(c)` |
| `node.move_to(_board.surface(…), t)` | `stage.robot(i).move_to(…, t)`, `stage.trail(떠난 칸, 간 칸)`(빨리 실행할 때는 하지 않는다) |
| `node.turn(±PI/2, t * 0.7)` | `stage.robot(i).turn(∓1, t * 0.7)` |
| `wait`의 타이머 | `stage.robot(i).blink(t * 0.8)` |
| `_sync_visuals()` | `stage.sync(w)` |
| `_npc_say(…, HAPPY / SAD)` | `request.say(이름표, 글, "happy" / "worry")` |
| `_log(글, 색)` | `screen.log_line(글, 종류)` |
| `_progress.set_value(…)`, `_codes` | `progress.…` |

- [ ] **Step 1: 실패하는 검사를 쓴다.** `main.tscn`을 만들고 `progress = Progress.new("user://test_game/")`를 끼운 뒤 넣는다. 속도는 10배.

| 검사 | 확인 |
|---|---|
| 정답 실행 | 3, 6, 24번에서 정답을 넣고 `await start_run(false)` → `progress.star_mask(i) == 7`, 로봇의 칸이 목표와 같다 |
| 빨리 실행 | 같은 세 레벨에서 `start_run(false, true)` → 같은 결과, 바퀴 자국 0개 |
| 숨은 길 | 6번에서 첫 길에서만 통하는 코드 → 별이 생기지 않고 다른 길이 열린다 |
| 문법 오류 | `move(` → 1번 줄에 오류 표시, 로봇은 제자리 |
| 값 | 24번을 한 단계씩 넘기면 값 칸에 `count`가 보인다 |
| 참/거짓 | 6번을 2배속으로 이어서 실행하는 동안 로봇의 `face_changed`에 `참`과 `거짓`이 모두 나온다(정답은 결과를 변수에 넣지 않는다). 기록에는 조건 줄이 남지 않는다 |
| 단축키 | F5와 Ctrl+Enter 실행, F6 한 단계, F7 빨리, 실행 중 Esc는 멈춤, 편집기에 글을 쓰는 중의 Esc는 판을 되돌리지 않는다 |
| `#unlock`, `#lock` | 잠금이 바뀌고, 편집기에는 원래 코드가 돌아오며, 명령은 저장되지 않는다 |
| 검수판 처음 켜기 | 저장 파일이 없어도 3, 6, 24번이 열린다. 다시 켜면 `검수` 학생이 하나뿐이고 별이 남아 있다 |
| 두 번 누르기 | `start_run()`이 도는 동안 다시 부르면 두 번째 호출은 아무 일도 하지 않고 바로 돌아온다. 첫 실행이 끝났을 때 로봇이 목표에 있고 명령 수가 정답의 수와 같다 |
| 실행 중 레벨 바꾸기 | `open_level()`이 아무 일도 하지 않는다 |
| 실행 중 창 닫기 | `NOTIFICATION_WM_CLOSE_REQUEST` 뒤 새 `Progress`로 읽은 코드가 편집기의 글과 같다 |
| 저장 실패 | `save_failed`가 나오면 기록에 `저장하지 못했어요. 선생님께 알려 주세요.`가 한 번 나오고 실행은 계속된다 |
| 진짜 저장 파일 | 검사 앞뒤로 `user://progress.cfg`와 `user://students/`가 같다 |

- [ ] **Step 2:** `one game` → 실패.
- [ ] **Step 3:** `main.gd`를 고친다. 실행, 채점, 숨은 길, 시드 규칙은 줄을 옮기기만 하고 바꾸지 않는다. 실행 중에는 `_process`에서 `visible_values()`를 한 번 읽어 값 칸에 준다. 정수가 바뀌면 얼굴에도 보여 준다. 조건의 참/거짓은 변수에 없으므로 `show_step()`이 한 단계 실행인지 따지기 **전에** 마지막 조건의 줄과 결과를 적어 두고, `_process`가 그것을 얼굴과 줄 끝에 보여 준다. 줄 끝의 표시는 다음 줄로 넘어가면 사라진다. 1단계에는 학생 `검수`가 없으면 만들고 있으면 연다. `always_open`과 레벨 목록에는 3, 6, 24번의 순번 `[2, 5, 23]`만 둔다. 레벨을 깨면 부탁 칸에 성공의 말, 기록에 줄 수와 횟수가 나오고 별이 칠해진다(성공 카드는 작업 15). 이 세 레벨에는 `say()`가 나오지 않으므로 로봇 말풍선도 작업 14로 미룬다.
- [ ] **Step 4:** `project.godot`: `rendering_method="gl_compatibility"`(모바일 값도), 3D용 `msaa_3d`와 `Jolt` 줄 삭제, `theme/custom` 삭제(`Paper.theme()`을 화면에 붙인다), `window/size/mode=2`(최대화). 최소 크기 1280×720(`get_window().min_size`)과 창 제목 `코드 빌리지`는 `main.gd`가 정한다.
- [ ] **Step 5:** 옛 파일과 `run_tests.gd`의 마을 사람 모형, 동작 파일, 말풍선 검사를 지운다. `chapter_menu.gd`가 지운 파일을 부르지 않는지 확인한다.
- [ ] **Step 6:** `all` → **0 failures**. 이어서 사라진 검사를 센다.

```bash
all | tr -d '\r' | grep '^  ok ' | LC_ALL=C sort > build/now.txt; LC_ALL=C comm -23 tests/baseline_ok.txt build/now.txt
```

Expected: 정확히 23줄. `robot`, `villager`, `camera_rig`, `speech_bubble`의 `compiles` 4, `stands about 1.75 m tall` 12, `bubble formats…` 1, `clips:…` 1, `stars: chapter menu tooltip…` 1, 내보내기 2(머리줄과 첫 줄에 이름 칸), `skins: 풀빛…`과 `skins: 보라…` 2(새 이름으로 바뀜). 다른 줄이 있으면 무언가를 망가뜨린 것이다.

- [ ] **Step 7:** 커밋 `feat: play three levels on the paper stage`

---

### Task 12: 1차 검수용 실행 파일

**Files:**
- Modify: `scripts/main.gd`(개발용 옵션), `.gitignore`(`export_presets.cfg`를 뺀다)
- Create: `export_presets.cfg`, `docs/review-1.md`
- Test: `tests/village/test_dev.gd`

**Interfaces:**
- Produces: `--sheet=3,6,24`(레벨마다 처음 화면과 정답을 실행한 화면을 `build/sheet/`에 저장), `--measure=10`(10초 동안 정답을 되풀이해 실행하고 `DEV fps avg=… worst=…ms open=…ms`를 출력). 지금 있는 개발용 옵션은 모두 남기되 `--click-villager`와 `--hint`는 2단계에 다시 잇는다.

- [ ] **Step 1:** 개발용 옵션을 풀어 읽는 `static func dev_levels(text: String) -> Array[int]`(번호를 받아 순번을 돌려준다)의 검사를 쓴다: `"3,6,24"` → `[2, 5, 23]`, `"all"` → `Levels.order()`, `"99,a"` → `[]`. 실패를 본 뒤 만들고 통과시킨다.
- [ ] **Step 2:** `"$GODOT" --path . -- --sheet=3,6,24` → 그림 12장(길마다 한 장씩 7장, 정답 실행 뒤 3장, 1280×720과 5:4에서 24번 한 장씩). 모두 열어 본다. 승인한 그림과 비교하고 글자가 잘리거나 겹친 곳을 고친다.
- [ ] **Step 3:** 1920×1080 전체 화면에서 `--level=24 --measure=10` → 평균 60 이상, 레벨 열기 1,000ms 이하. 안 되면 잔디 칠하기와 그림 크기부터 잰다.
- [ ] **Step 4:** 공식 내보내기 틀을 내려받아 배포처의 SHA-512와 맞는지 보고 설치한다. 프리셋은 Windows x86_64, `embed_pck=true`, 포함 필터 `*.json, *.txt`, 제외 `art/*, tests/*, docs/*`. 프리셋은 둘이다: `Windows review`(사용자 기능 표시 `review`)와 `Windows`(표시 없음). 프리셋에 이 PC의 경로나 서명 정보가 없는지 확인하고 커밋한다.
- [ ] **Step 5:** `"$GODOT" --headless --path . --export-release "Windows review" build/CodeVillage-review1.exe` → 200MB 이하. 저장소 밖의 빈 폴더로 옮겨 실행하고 세 레벨을 직접 풀어 본다. `user://progress.cfg`가 그대로인지 확인한다.
- [ ] **Step 6:** `docs/review-1.md`에 제작자가 볼 것을 적는다: 학교 PC에서 끊기지 않는지, 글자가 읽히는지, 도는 느낌이 나는지, 윈도우 경고가 뜰 때 여는 방법.
- [ ] **Step 7:** `all` → 0 failures. 커밋 `feat: review build 1`. **여기서 멈추고 1차 검수를 받는다.**

---

# 2단계. 46개 레벨 전부 (1차 검수 뒤 자세히 쓴다)

**자세한 계획은 `2026-12-24-paper-village-stage2.md`에 있고, 아래 표를 대신한다.**

| 할 일 | 파일 | 끝났다고 볼 검사 |
|---|---|---|
| 13. 나머지 그림: 마을 사람 9명(새 모형 5명: 베라, 나타샤, 미하일, 이고르, 블라드), 문, 표지판, 이름표 집, 말, 배달 상자, 안개, 바구니, 챕터 건물 12채 | `art/`, `assets/` | `test_assets`가 12명 × 5장과 건물 15채를 모두 찾는다. `PLANNED`를 지우고 실제 크기로 125개 맵의 가림 검사가 다시 통과한다 |
| 14. 마을의 나머지 물건: `open_door`, `move_horses`, `put_parcel`, `put_item`, 1·2번 목표의 바구니, 1번의 "여기가 목표예요"(처음 깨면 사라짐), 마을 사람의 쉬는 움직임, 표지판 글자, 좌표 숫자, 안개, 여러 로봇의 색과 이름표, 로봇 말풍선, 41번 따라가기 | `stage.gd`, `robot_view.gd` | 46개 레벨의 정답을 화면에서 실행해 `WorldHost`와 같은 상태가 된다. 좌표 숫자가 `get_x()`, `get_y()`와 같다 |
| 15. 성공 카드(색칠 자리는 비워 둔다)와 소리, 붓 소리 하나 | `ui/result_card.gd`, `sfx.gd` | 별 8가지 조합의 글, 46번의 제목, 챕터의 마지막 남은 레벨에서 [마을 보기] |
| 16. 힌트, 소개 두 줄, 실패의 말, 사람을 눌러 힌트 | `request_panel.gd`, `main.gd` | 힌트 1/3 → 3/3에서 멈춤, 실행하면 부탁으로 돌아옴 |
| 17. `input()` 자리, 실행 기록 전체, 값이 없으면 기록 먼저 | `code_panel.gd`, `value_strip.gd` | 준비된 대답과 직접 쓰는 대답, 멈춤, 5,000줄 기록에서도 끊기지 않음 |
| 18. 접는 명령 조각과 명령 책 | `card_panel.gd`, `ui/sheets.gd` | 8개 레벨이 접힌 채 시작, 17개 레벨에 못 쓰는 명령 |
| 19. 125개 맵 모음 그림과 2차 검수용 실행 파일 | `--sheet=all` | 125장을 모두 눈으로 확인. **2차 검수에서 멈춘다** |

# 3단계. 이름 고르기와 챕터 지도 (2차 검수 뒤 자세히 쓴다)

| 할 일 | 파일 | 끝났다고 볼 검사 |
|---|---|---|
| 20. 이름 고르기, 옛 기록과 뺀 기록을 이어받을지 묻기, 이름 고치기, 목록에서 빼기, 레벨 화면 위의 이름표, 10분 동안 쉬면 이름 확인. `SAVE_FOLDER`를 `user://`로 바꾸고 검수판만 `user://review/`를 쓴다(`OS.has_feature("review")`) | `ui/name_screen.gd`, `main.gd` | A가 코드를 고치고 실행하지 않은 채 지도에서 B를 고르면 A에게만 저장되고 B의 편집기는 B의 코드다. A의 저장이 실패했으면 바꾸기 전에 알린다. 모의 학생 파일이 있어도 검수판은 `review/`에만 쓴다. 이름 40개에서 스크롤, 한글을 조합하는 중에 Enter, 이름을 고르기 전에는 저장하지 않음, 옛 기록 이어받기 |
| 21. 새 순서로 그린 지도(연필, 색칠, 칠하는 순서)와 색칠 셰이더 | `art/`, `ui/chapter_map.gd` | 진행 0, 1/3, 1에서 칠해진 넓이, 건너뛰어 푼 경우. 이름표 네 상태, 카드를 연 챕터의 형광펜, 지금 칠하는 곳에 놓이고 단추 줄과 겹치지 않는 붓, 겨자색 천막, 위쪽의 이름과 다음 로봇 색까지 남은 별 |
| 22. 챕터 카드 15장과 레벨 줄, 시작 단추 | `chapter_cards.gd`, `ui/chapter_map.gd`, `art/` | 카드의 코드 15개가 실행되고 값이 그림과 같다. 설계서 4.1의 두 표를 그대로 검사. 레벨 줄에 마우스를 올리면 세 별 조건이 모두 나온다 |
| 23. 로봇 꾸미기, 내보내기, 설정, F11 | `ui/sheets.gd` | 학생 이름이 든 파일 이름, 소리는 PC마다, 모든 레벨 열기는 학생마다 |
| 24. 성공 카드에서 색칠, 챕터를 마치면 지도로 | `ui/result_card.gd`, `main.gd` | 처음 깼을 때만 칠한다. `run_tests.gd`의 `ChapterMenu.star_tip` 검사 2개를 새 레벨 줄의 도움말 검사로 옮긴 뒤 `level_list.gd`, `chapter_menu.gd`, `theme.tres`를 지운다. **3차 검수에서 멈춘다** |

# 4단계. 마무리 (3차 검수 뒤 자세히 쓴다)

| 할 일 | 끝났다고 볼 검사 |
|---|---|
| 25. 앱 아이콘과 로고, 만든 사람과 글꼴 화면, 라이선스 글 | 실행 파일 안에서 라이선스 글이 열린다 |
| 26. `CLAUDE.md`와 안내 문서를 새 구조로 고친다 | 문서에 적힌 파일과 옵션이 모두 있다 |
| 27. 저장소를 새 폴더에 받아 바로 실행하고 검사한다 | 유료 에셋 없이 0 failures |
| 28. 배포용 실행 파일, 예전 저장 파일이 있는 PC에서 시험 | 옛 `progress.cfg`가 바이트까지 그대로이고 이어받겠다고 한 학생 한 명에게만 옮겨진다 |

## 설계서의 어디를 어느 작업이 맡는가

| 설계서 | 작업 |
|---|---|
| 4.1 챕터 지도 | 2(지금 풀 차례), 21, 22 |
| 4.2 레벨 화면 | 6~11, 14, 16~18 |
| 4.3 성공 카드 | 15, 24 |
| 4.4 이름 고르기와 종이창 | 2, 20, 23 |
| 5 화면 규칙 | 3(로봇 색), 7, 8 |
| 6 그림 | 5, 13, 21, 22 |
| 7 코드 구조, 데이터, 엔진 | 2, 3, 4, 11 |
| 8 검사 | 1과 각 작업, 12(속도, 모음 그림), 19 |
| 9 검수 | 12, 19, 24, 28 |
| 10 위험 | 5와 9(땅에 붙어 보이기), 8과 9(도는 느낌), 12(학교 PC, 윈도우 경고) |
| 부록 | 22 |
