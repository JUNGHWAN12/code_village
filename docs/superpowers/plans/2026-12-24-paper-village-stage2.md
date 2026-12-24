# 종이 마을 2단계 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 명령어를 모르는 학생도 1번부터 혼자 풀 수 있게 돕는 기능을 넣고, 46개 레벨 전부를 새 화면에서 끝까지 할 수 있게 만든다.

**Architecture:** 1단계의 부분(`LevelScreen`, `Stage`, `CardPanel`, `CodePanel`)을 그대로 넓힌다. 명령의 예시는 자료 파일 하나(`command_help.gd`)에 두고, 새 명령 카드와 명령 책이 같은 쪽(`CommandPage`)을 보여 준다. 예시는 게임의 해석기가 작은 길판에서 진짜로 실행한다.

**Tech Stack:** Godot 4.7.2 (GDScript, Compatibility 렌더러), 그림 제작용 Python 3.13 + bpy 5.3.1 + Pillow 13 + numpy 2.5

**Spec:** `docs/superpowers/specs/2026-12-22-paper-village-design.md` (아래에서 "설계서 4.2"처럼 가리킨다)

**앞 계획:** `docs/superpowers/plans/2026-12-22-paper-village.md`의 2단계 표(작업 13~19)를 이 문서가 대신한다. 3, 4단계는 그 문서에 남는다.

## 순서

| 부 | 작업 | 끝나면 |
|---|---|---|
| **가. 처음 여덟 레벨과 도움** | 1~10 | **중간 검수에서 멈춘다.** 1~8번과 24번을 명령어를 모르는 사람이 풀어 본다 |
| **나. 나머지 레벨** | 11~17 | **2차 검수에서 멈춘다.** 46개 레벨, 125개 맵 |

중간 검수의 결과로 작업 3~7의 모습이 바뀌면 고친 뒤에 작업 11을 시작한다. 작업 11~15는 도움의 모습과 상관이 없다. 작업 16은 중간 검수에서 정한 모습을 따른다.

## Global Constraints

- 기준 화면은 1600×900이고 이 문서의 px는 모두 이 크기에서 잰 것이다. 1280×720, 1600×1280(5:4)에서도 겹치거나 잘리지 않는다.
- `config/name`은 `"Code Village"` 그대로. 렌더러는 `gl_compatibility`. 1920×1080에서 초당 60장, 레벨은 1초 안에 열린다. 실행 파일은 하나이고 200MB 이하.
- **번호와 순번.** 함수에 넘기는 `level`, `index`는 `Levels.ALL`의 순번(0~45). 화면과 이 문서의 "24번", 개발용 옵션, 그림 이름 `ch10`은 1부터 센 번호다. 번호 → 순번은 `Levels.order()[번호 - 1]`, 순번 → 번호는 `Levels.number(순번)`. 1~8번의 순번은 0~7, 24번은 23이다.
- 레벨, 채점, 해석기의 실행 방식은 바꾸지 않는다. 조각의 이름과 뜻(`PALETTE`의 label, tip)도 바꾸지 않는다.
- 모든 글자는 16px 이상, 본문 글자와 바탕의 명암비는 4.5 이상.
- 글꼴: 제목·단추·이름표는 나눔스퀘어라운드(정해진 문구에만), 부탁 글·설명·로봇 얼굴은 프리텐다드, 코드·값·기록은 D2Coding.
- 연필 테두리는 누를 수 있는 것에만 두른다. 청록은 지금 할 것, 노란 형광펜은 강조.
- 모든 그림은 정투영, 50° 내려다봄, 북쪽이 위, 한 칸 192px. 그림 안에 글자를 넣지 않는다. AI가 생성한 이미지는 쓰지 않는다.
- 저장소는 공개다. 유료 에셋, 컴퓨터 계정 이름이 든 경로, 학생 이름을 올리지 않는다.
- 자동 검사는 `user://test_*/` 폴더만 쓰고 지운다. `user://progress.cfg`, `user://students/`, `user://review/`는 읽지도 쓰지도 않는다. **`user://review/`에는 제작자가 검수하며 만든 기록이 있다. 지우지 않는다.**
- 이 PC의 다른 Godot 창은 제작자의 것이다. 프로그램 이름으로 끄지 않고 자기가 켠 프로세스 번호만 끈다. 검사는 `timeout`을 붙여 돌린다.
- 화면 글은 쉬운 한국어 해요체. 코드 주석은 영어.
- 커밋 끝에 `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. 브랜치는 `feature/paper-village`. `main`에는 커밋하지 않고, push는 제작자가 요청할 때만 한다.

## Review Focus

설계서에 적혀 있지 않지만 학생이 실제로 부딪힐 만한 것. 각각 맡은 작업에 검사를 넣었다.

1. **고른 자리를 두고 딴 일 하기.** `if …:`를 누른 뒤 Enter, 되돌리기(Ctrl+Z), 다른 줄 누르기, 레벨 바꾸기를 해도 코드가 지워지거나 다음 조각이 엉뚱한 줄에 들어가지 않아야 한다. → 작업 3
2. **카드를 보며 코드를 치다가 실행하기.** 카드가 편집기의 커서를 빼앗지 않고, F5를 누르면 카드가 닫히고 친 코드가 그대로 실행되어야 한다. → 작업 6
3. **시연 도중에 떠나기.** 연습용 길에서 로봇이 움직이는 동안 카드를 닫거나 레벨을 바꾸거나 게임을 꺼도 오류나 남은 움직임이 없어야 한다. → 작업 5
4. **1단계 시험판의 기록.** '본 카드' 칸이 없는 저장 파일도 열리고, 이미 깬 레벨에서는 카드가 저절로 나오지 않아야 한다. → 작업 6
5. **`input()`에 한글로 대답하기.** 한글을 조합하는 중에 Enter를 눌러도 마지막 글자가 빠지지 않고, 빈 대답도 받으며, 기다리는 중에 [처음으로]를 누르면 멈춰야 한다. → 작업 15

---

## 명령에서 쓰는 줄임말

```bash
GODOT="$HOME/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
PY=../demo-work/.venv/Scripts/python.exe          # 그림 제작용. 저장소 밖에 있다
one(){ timeout 300 "$GODOT" --headless --path . --script res://tests/run_tests.gd -- --only=$1; }
all(){ timeout 600 "$GODOT" --headless --path . --script res://tests/run_tests.gd; }
```

새 `class_name`이나 그림을 더한 뒤에는 `"$GODOT" --headless --path . --import`를 한 번 실행한다.
각 작업은 검사를 먼저 쓰고 실패를 본 뒤 만든다. 커밋 전에 `all`이 **0 failures**여야 한다.

## 파일 지도 (새로 생기거나 크게 바뀌는 것)

| 파일 | 맡은 일 |
|---|---|
| `scripts/dev_tools.gd` | 개발용 옵션 전부(`--sheet`, `--measure`, `--shot` …). `main.gd`에서 떼어 낸다 |
| `scripts/command_help.gd` | 조각마다의 예시, 새 명령 카드가 나오는 레벨 |
| `scripts/ui/value_view.gd` | 기억하는 값을 줄에 맞추고 그리기. `value_strip.gd`에서 떼어 낸다 |
| `scripts/ui/demo_board.gd` | 예시를 해석기로 실행하는 연습용 길 |
| `scripts/ui/command_page.gd` | 명령 하나의 쪽: 이름, 뜻, 예시, 연습용 길이나 값 |
| `scripts/ui/command_book.gd` | 새 명령 카드(쪽 하나)와 명령 책(목록과 쪽) |
| `scripts/ui/result_card.gd` | 성공 카드 |
| `scripts/stage/board_parts.gd` | `Stage`의 `Toy`, `Boards`, `Ring`, `Tracks` |
| `scripts/stage/map_things.gd` | 문, 표지판, 이름표 집, 말, 배달 상자, 안개, 바구니, 좌표 숫자 |
| `scripts/stage/speech.gd` | 로봇 말풍선 |

---

# 가. 처음 여덟 레벨과 도움

### Task 1: 미뤄 둔 오류

**Files:**
- Modify: `tests/run_tests.gd`, `scripts/code_interpreter.gd`, `scripts/grid_world.gd`, `scripts/progress.gd`, `scripts/main.gd`
- Test: `tests/village/test_harness.gd`, `test_values.gd`, `test_progress.gd`, `test_game.gd`

**Interfaces:**
- Produces: `run_tests.gd`의 `_run_village(path)`는 검사 파일이 확인을 하나도 하지 않고 끝나거나 `run()`이 도중에 끊기면 실패로 센다. 검사 파일의 `run()`은 마지막 줄에서 `t.done()`을 부른다.

- [ ] **Step 1: 실패하는 검사를 쓴다**

| 검사 | 확인 |
|---|---|
| 끊긴 검사 | `done()`을 부르지 않는 임시 검사 파일을 `_run_village`로 돌리면 실패가 하나 는다. 이 검사는 세는 수를 원래대로 돌려놓는다 |
| 자기를 담은 목록 | `a = []`, `a.append(a)` 다음 `say(a)`, `report(a)`(24번), `a == a`가 스택을 넘치지 않고 1초 안에 끝난다. `a == a`는 `True`, `say(a)`의 글은 `[[...]]` |
| 깊은 목록 | `a = []` 다음 `repeat 2000:` 안에서 `a = [a]`를 이어서 실행하면 1초 안에 끝난다(지금 6초) |
| 저장 다시 하기 | 3초 저장이 실패하면 코드를 고치지 않아도 다음 3초 뒤에 다시 저장한다. 안내는 한 번만 나온다 |
| 설정만 잠겼을 때 | `settings.cfg`만 잠그고 `set_last_level()`을 부르면 `save_failed`가 나오지 않고, 풀린 뒤 다음 저장에서 써진다 |
| `.bak` | `s001.cfg`를 읽을 수는 있고 이름은 바꿀 수 없을 때 저장이 실패해도 `s001.cfg.bak`이 그대로 있다 |

- [ ] **Step 2:** `one harness`, `one values`, `one progress`, `one game` → 새 검사가 실패한다.
- [ ] **Step 3:** 고친다. 깊은 목록: `code_interpreter.gd`의 대입에서 한 단계 실행이 아니면 `show_step()`에 넘길 글을 만들지 않는다. host에 `func wants_steps() -> bool`이 있으면 물어보고, 없으면(`WorldHost`) 만들지 않는다. `main.gd`는 `_step_mode`를 돌려준다. 조건의 `show_step`은 얼굴과 줄 끝에 쓰이므로 결과값은 늘 넘기고 글만 비운다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `fix: silent tests, self-containing lists, saving again`

---

### Task 2: 커진 파일 나누기

모습과 하는 일은 하나도 바꾸지 않는다.

**Files:**
- Create: `scripts/dev_tools.gd`, `scripts/stage/board_parts.gd`, `scripts/ui/value_view.gd`
- Modify: `scripts/main.gd`, `scripts/stage/stage.gd`, `scripts/ui/value_strip.gd`, `tests/village/test_dev.gd`

**Interfaces:**
- Produces:

```gdscript
class_name DevTools extends RefCounted
static func read_args() -> Dictionary                  # {} without flags
static func levels(text: String) -> Array[int]         # was main.dev_levels
func _init(game: Control, args: Dictionary) -> void
func run() -> void                                     # awaits; was _run_dev_automation

class_name ValueView extends Control                   # the values without title, buttons and log
signal hidden_changed(count: int)                      # values that did not fit
func show_values(state: Dictionary) -> void
func clear() -> void
func fitted() -> Array[String]; func marked() -> Array[String]; func pictures() -> Array
func text_of_all() -> String
```

`board_parts.gd`는 `class_name BoardParts`이고 안에 `Toy`, `Boards`, `Ring`, `Tracks`가 지금 모습 그대로 들어간다(`BoardParts.Toy.new(...)`).

- [ ] **Step 1:** 바꾸기 전의 화면을 찍어 둔다: `"$GODOT" --path . -- --sheet=3,6,24`, 결과를 `build/before/`로 옮긴다.
- [ ] **Step 2:** 파일을 나눈다. `ValueStrip`의 밖에서 보이는 함수는 그대로 두고 안에서 `ValueView`에 넘긴다. `main.gd`에 남는 개발용 코드는 `DevTools`를 만들고 `run()`을 부르는 줄뿐이다.
- [ ] **Step 3:** `test_dev.gd`의 `main.dev_levels`를 `DevTools.levels`로 바꾼다. `all` → 0 failures, 검사 수가 줄지 않았다.
- [ ] **Step 4:** `--sheet=3,6,24`를 다시 찍어 `build/before/`와 픽셀을 비교한다. 달라진 픽셀이 0.1%보다 적다(깜빡이는 커서와 흔들리는 사람만 다르다).
- [ ] **Step 5:** 커밋 `refactor: dev tools, board parts and value view in their own files`

---

### Task 3: 조각만 눌러도 맞는 코드

**Files:**
- Modify: `scripts/ui/code_panel.gd`, `scripts/command_cards.gd`, `scripts/ui/level_screen.gd`
- Test: `tests/village/test_screen.gd`

**Interfaces:**
- Produces:

```gdscript
# CommandCards: the part of a snippet that is selected after it went in. Labels that are not here have none.
const SLOTS: Dictionary = {
	"if ...:": "is_blocked()", "elif ...:": "is_blocked()", "while ...:": "not at_goal()",
	"repeat N:": "3", "for i in range(3):": "3", "for x in 목록:": "route()", "for tx, ty in 목록:": "treasure_map()",
}
# for_level() adds "slot": String to every card, "" without one.
# CardPanel: signal picked(snippet: String, inline: bool, slot: String)
# CodePanel:
func insert(snippet: String, inline: bool, slot: String = "") -> void
func slot_text() -> String           # the selected part that waits for a card, "" = none
func flashed_line() -> int           # the line that lights up now, -1 = none
```

**규칙**

1. 자리(slot)가 있는 조각이 들어가면 그 부분이 고른 상태이고, 다음 줄(몸통)의 자리를 기억한다.
2. 고른 자리가 있을 때 한 줄 안에 들어가는 조각(inline)을 누르면 그 자리를 바꾸고, 커서는 몸통 줄 끝으로 간다. 자리가 없어진다.
3. 고른 자리가 있을 때 `not`을 누르면 앞에 `not `을 붙이고 조건은 고른 채로 둔다. 이미 `not `으로 시작하면 그대로 둔다.
4. 고른 자리가 있을 때 줄로 들어가는 조각이나 Enter를 누르면 자리는 적힌 그대로 두고 커서를 몸통 줄 끝으로 옮긴다. 조각이면 거기에 넣는다.
5. 글자를 치면 고른 부분이 바뀐다(편집기의 원래 동작). 그때부터 자리는 없다. 되돌리기, 커서 옮기기, `text` 바꾸기, 레벨 바꾸기도 자리를 없앤다.
6. 줄로 들어가는 조각은, 커서가 있는 줄이 `:`로 끝나면(뒤의 빈칸과 주석은 빼고) 한 단계 더 들여써서 다음 줄에 넣는다. 다음 줄이 비어 있고 그만큼 들여쓴 줄이면 새 줄을 만들지 않고 거기에 넣는다.
7. 레벨을 열면 커서는 글이 있는 마지막 줄의 끝에 있다.
8. 조각이 넣은 첫 줄은 0.8초 동안 형광펜 색(`Paper.MARKER`, 불투명도 0.35에서 0으로)으로 밝다.

- [ ] **Step 1: 실패하는 검사를 쓴다**

| 누른 것 | 편집기의 글 |
|---|---|
| 빈 편집기에서 `if …:`, `on_apple()`, `pick()` | `if on_apple():\n    pick()` |
| `if …:`, `not`, `is_blocked()`, `move()` | `if not is_blocked():\n    move()` |
| `while …:`, `not` | `while not at_goal():\n    `, 고른 글은 `not at_goal()` |
| `while …:`, `is_blocked()` | `while is_blocked():\n    ` |
| `repeat N:`, 글자 `7`, `move()` | `repeat 7:\n    move()` |
| `if …:`, `pick()` | `if is_blocked():\n    pick()` |
| `if …:`, Enter, 글자 `move()` | `if is_blocked():\n    move()` |
| 4번의 시작 코드를 열고 바로 `pick()` | `repeat 7:\n    move()\n    pick()\n` |
| `repeat 7:` 줄 끝에 커서, `pick()` | `repeat 7:\n    pick()\n    move()\n` |
| `repeat N:`, `if …:`, `on_apple()`, `pick()` | `repeat 3:\n    if on_apple():\n        pick()` |
| 1번의 시작 코드를 열고 `move()` | `# 한 줄에 명령 하나씩 적어요.\nmove()\nmove()\n` |

  그리고 `if …:` 뒤에 `edit.undo()`를 부르거나 다른 줄을 누르면 `slot_text() == ""`이고, 다음 `on_apple()`이 커서 자리에 들어간다. `flashed_line()`은 조각을 누른 직후 그 줄이고 1초 뒤 -1이다.
- [ ] **Step 2:** `one screen` → 실패. 지금 있는 `test_insert`의 기대 가운데 규칙 6과 다른 것은 새 규칙대로 고친다.
- [ ] **Step 3:** 만든다. 조각으로 바뀐 글과 학생이 친 글은 `insert()` 안에서 켜 두는 표시로 나눈다. 한 번 누른 것은 한 번의 되돌리기로 돌아간다(`begin_complex_operation`).
- [ ] **Step 4:** `one screen`, `all` → 0 failures. 커밋 `feat: pressing cards one after another makes working code`

---

### Task 4: 조각 옆의 뜻

**Files:**
- Modify: `scripts/ui/card_panel.gd`, `scripts/command_cards.gd`
- Test: `tests/village/test_screen.gd`, `test_cards.gd`

**Interfaces:**
- Produces:

```gdscript
# CommandCards
static func new_labels(index: int) -> PackedStringArray   # cards no earlier level (in play order) has, in the order of for_level()
# CardPanel
const HINT := "조각을 누르면 코드에 들어가요."
enum Meaning { BESIDE, LINE, ABOVE }
func meaning_place() -> Meaning
func meaning_text() -> String        # what is on show now; for BESIDE all of them joined by "|"
var note: String                     # free line under the cards, only with BESIDE; for task 7
func show_cards(index: int) -> void  # was level: Dictionary; needs new_labels
```

| 자리 | 언제 | 모습 |
|---|---|---|
| `BESIDE` | 조각 4개 이하(1~4번) | 한 줄에 조각 하나(줄 간격 42), 뜻은 조각 오른쪽 16px, 프리텐다드 17px `Paper.INK`. 네 레벨의 뜻은 조각마다 같은 x에서 시작한다(가장 긴 조각에 맞춘다) |
| `LINE` | 펼친 조각이 세 줄 이하 | 넷째 줄 자리에 한 줄. 평소에는 `HINT`(`Paper.SOFT`), 조각을 가리키면 "`on_apple()` 조건: 발밑에 사과가 있나요?" |
| `ABOVE` | 네 줄이거나 접힘 | 가리킨 조각 위 6px에 종이 한 장(`PaperSheet`와 같은 그림자, 누를 수 없으므로 테두리 없음). 기다림 없이 나온다. 조각 칸 밖으로 나가지 않게 옆으로 밀고, 펼친 묶음에서도 같다 |

줄 나누기는 바뀐다: 묶음마다 새 줄로 세 줄 이하면 그것, 아니면 이어 붙여 세 줄 이하면 그것, 아니면 묶음마다 네 줄 이하, 아니면 이어 붙이기. 조각의 `tooltip_text`는 지운다(같은 글이 두 번 나온다). 조각이 꺼진 실행 중에도 뜻은 나온다. 새로 나온 조각은 오른쪽 위에 지름 8px 청록 점(`Paper.TEAL`)이 있다.

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - `new_labels`: 1번 `["move()"]`, 5번 `[]`, 6번 `["if ...:", "is_blocked()", "on_apple()", "at_goal()", "not"]`(순서는 상관없이 비교), 46개를 모두 더하면 129개이고 겹치지 않는다.
  - `meaning_place()`: 1~4번 `BESIDE`; 5~13, 15, 17, 18, 21, 26, 28~33, 37, 38번 `LINE`; 나머지 20개 `ABOVE`.
  - 46개 모두에서 네 줄 안이거나 접혀 있고, 1~4번의 뜻이 모두 590px 안이며 두 단추([명령 책], [접기])와 겹치지 않는다.
  - 6번에서 `on_apple()`을 가리키면 `meaning_text()`에 `발밑에 사과가 있나요?`가 있고, 벗어나면 `HINT`. 실행 중에도 같다. 한 줄 기록의 글은 바뀌지 않는다.
  - 24번에서 첫 줄의 조각을 가리켜도 뜻이 편집기의 한 줄 기록(높이 40)을 덮지 않거나, 덮으면 벗어났을 때 바로 사라진다. 오류가 나 있으면 기록이 있는 쪽 대신 조각 아래에 놓는다.
- [ ] **Step 2:** `one screen`, `one cards` → 실패.
- [ ] **Step 3:** 만든다. `--sheet=1,2,3,4,6,24`로 찍어 눈으로 본다(개발용 옵션에서는 모든 레벨이 열린다).
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: meanings beside the command cards`

---

### Task 5: 명령의 예시와 연습용 길

**Files:**
- Create: `scripts/command_help.gd`, `scripts/ui/demo_board.gd`, `scripts/ui/command_page.gd`
- Test: `tests/village/test_help.gd`

**Interfaces:**
- Consumes: `ValueView`(작업 2), `RobotView`, `Sprites`, `WorldHost`, `CodeInterpreter`
- Produces:

```gdscript
class_name CommandHelp extends RefCounted
## label -> {"code": String, "maps": Array (of maps, played one after another; missing = no board),
##  "facing": String = "E", "level": Dictionary = {} (more keys for GridWorld: "inputs", "report"),
##  "note": String (one sentence), "ends": Dictionary (name -> the value as Python writes it; {} = shows no values),
##  "prints": PackedStringArray = []}
const PAGES: Dictionary
## index in Levels.ALL -> the label its new-command card teaches
const LEVEL_CARD: Dictionary = {2: "turn_right()", 3: "repeat N:", 5: "if ...:", 6: "while ...:", 23: "d[키]"}
static func page(label: String) -> Dictionary                  # {} = not written yet
static func world(label: String, map: int) -> GridWorld
static func label_in(line: String, index: int) -> String       # the first card of the level that this line of code uses and that has a page, "" = none

class_name DemoBoard extends Control        # tiles, things, one robot (or several) in a small box, "연습용 길" above
signal line_changed(line: int)              # -1 at the end
signal values_changed(state: Dictionary)    # CodeInterpreter.visible_values()
signal finished
func show_example(label: String) -> void    # the first map, at rest
func play() -> void                         # awaits all maps, 0.7 s a command, 0.9 s between two maps, then rests
func stop() -> void                         # at once, no signal afterwards

class_name CommandPage extends Control      # 640 wide, as high as it needs (at most 400)
func show_command(card: Dictionary, playing: bool) -> void     # a card of CommandCards.for_level()
func stop() -> void
func label() -> String
func height() -> float
```

**`CommandPage`의 모습(폭 640, 높이는 내용만큼):** 이름(D2Coding 굵게 24px, 조각 색 바탕)과 뜻(18px)이 한 줄, y 0 높이 36. 이름이 길어 한 줄에 안 들어가면 뜻이 다음 줄로 간다. 그 아래 14px에 왼쪽 예시 코드(폭 330, 남색 바탕, 19px, 줄 높이 32, 높이는 줄 수 × 32 + 32이고 128 이상), 오른쪽 연습용 길(x 350, 폭 290, 코드와 같은 높이). 지금 줄은 `RUN_LINE` 띠. `maps`가 없으면 코드가 640px을 다 쓴다. `ends`가 있으면 그 아래에 `ValueView`(높이 104), `prints`가 있으면 "기록: apple" 한 줄. 마지막 줄에 `note`(18px, 폭 520, 두 줄까지)와 오른쪽 [다시 보기]. 시연 중에는 [다시 보기]가 눌리지 않는다.

**예시 23개** (`#S..#`처럼 가운데 줄만 적은 것은 위아래가 `#`인 세 줄 길판이다)

| 조각 | 코드 | 길판 | 한 문장 |
|---|---|---|---|
| `move()` | `move()`<br>`move()` | `#S..#` | 적은 줄마다 한 칸씩 가요. |
| `pick()` | `move()`<br>`pick()` | `#SA.#` | 사과가 있는 칸에 선 다음에 주워요. |
| `turn_left()` | `turn_left()`<br>`move()` | `####` `#.##` `#S.#` `####` | 돌아도 제자리예요. move()를 해야 그쪽으로 가요. |
| `turn_right()` | `turn_right()`<br>`move()` | `####` `#S.#` `#.##` `####` | 돌아도 제자리예요. move()를 해야 그쪽으로 가요. |
| `repeat N:` | `repeat 3:`<br>`    move()`<br>`pick()` | `#S..A#` | 들여쓴 줄만 되풀이해요. pick()은 되풀이가 끝나고 한 번만 해요. |
| `if ...:` | `move()`<br>`if on_apple():`<br>`    pick()` | `#SA#`, `#S.#` | 사과가 있으면 줍고, 없으면 들여쓴 줄을 건너뛰어요. |
| `is_blocked()` | `if is_blocked():`<br>`    turn_right()` | `###` `#S#` `#.#` `###` | 앞이 막혔을 때만 돌아요. |
| `on_apple()` | `repeat 2:`<br>`    move()`<br>`if on_apple():`<br>`    pick()` | `#S.A#` | 로봇이 서 있는 칸에 사과가 있는지 확인해요. |
| `at_goal()` | `move()`<br>`if not at_goal():`<br>`    move()` | `#S.G#` | 아직 목표가 아니면 한 칸 더 가요. |
| `not` | `if not is_blocked():`<br>`    move()` | `#S..#` | 앞이 막히지 않았을 때만 가요. |
| `while ...:` | `while not is_blocked():`<br>`    move()` | `#S...#` | 한 칸 갈 때마다 조건을 다시 확인하고, 앞이 막히면 끝나요. |
| `else:` | `move()`<br>`if on_apple():`<br>`    pick()`<br>`else:`<br>`    turn_left()` | `#SA#`, `#S.#` | 둘 가운데 하나만 실행해요. |
| `n = 0` | `n = 0` | 없음, `n = 0` | n이라는 이름으로 0을 기억해요. |
| `n += 1` | `n = 0`<br>`repeat 3:`<br>`    move()`<br>`    n += 1` | `#S...#`, `n = 3` | 한 칸 갈 때마다 n이 1씩 커져요. |
| `n` | `n = 2`<br>`repeat n:`<br>`    move()` | `#S..#`, `n = 2` | n이라고 적은 자리에 기억한 값이 들어가요. |
| `print()` | `n = 2`<br>`print(n)` | 없음, `n = 2`, 기록 `2` | 실행 기록에서 값을 볼 수 있어요. |
| `item_here()` | `move()`<br>`item = item_here()` | `#SK#`, `item = 'corn'` | 발밑에 있는 물건의 이름을 알려 줘요. |
| `is not None` | `move()`<br>`if item_here() is not None:`<br>`    pick()` | `#SC#`, `#S.#` | 물건이 있을 때만 주워요. |
| `{}` | `count = {}`<br>`count['corn'] = 1` | 없음, `count = {'corn': 1}` | 빈 딕셔너리를 만든 다음 하나씩 담아요. |
| `d[키]` | `count = {}`<br>`count['apple'] = 1`<br>`count['apple'] += 1`<br>`count['corn'] = 1` | 없음, `count = {'apple': 2, 'corn': 1}` | 이름표(키)마다 값을 하나씩 따로 기억해요. |
| `.get(키, 0)` | `count = {'apple': 1}`<br>`a = count.get('apple', 0)`<br>`b = count.get('corn', 0)` | 없음, `count = {'apple': 1}`, `a = 1`, `b = 0` | 아직 없는 키를 물으면 0을 줘요. |
| `.items()` | `count = {'apple': 2}`<br>`for name, n in count.items():`<br>`    print(name, n)` | 없음, `count = {'apple': 2}`, `name = 'apple'`, `n = 2`, 기록 `apple 2` | 키와 값을 한 쌍씩 꺼내요. |
| `report()` | `move()`<br>`pick()`<br>`report({'apple': 1})` | `#SA#`, `level = {"report": "count"}` | 센 값을 괄호 안에 넣어 알려 줘요. |

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - 1~8번과 24번에 나오는 조각마다 쪽이 있다.
  - 쪽마다: 코드가 다섯 줄 이하이고, 모든 `maps`에서 오류 없이 끝나며, 끝난 뒤 `visible_values()`가 `ends`와 이름, 순서, 값까지 같고, 찍은 글이 `prints`와 같다. 코드에 그 조각의 말이 들어 있다. 길판은 다섯 칸 × 세 칸 이하(`#`은 빼고).
  - `LEVEL_CARD`마다: 그 조각이 그 레벨의 `new_labels()`에 있고, 쪽의 코드를 그 레벨의 모든 맵에서 답으로 실행하면 하나도 풀리지 않는다.
  - 코드에 쓰인 명령과 조건이 모두 그 조각이 처음 나오는 레벨까지 배운 것이다.
  - 글: 이름, 뜻, `note`가 640px에서 두 줄 이하이고 코드가 330px(길판이 없으면 640px)을 넘지 않는다.
  - `DemoBoard.play()`: `if ...:`에서 `line_changed`가 첫 길은 `0, 1, 2`, 둘째 길은 `0, 1`, 끝에 `-1`. 로봇의 칸이 `world()`의 결과와 같다.
  - 시연 중 `stop()`, `show_example()`, `queue_free()`: 뒤에 신호가 나오지 않고 오류 줄이 없다. `play()`를 두 번 부르면 하나만 돈다.
  - `label_in("    if on_aple():", 5)` → `"if ...:"`, `label_in("move(", 0)` → `"move()"`, `label_in("abc", 0)` → `""`.
- [ ] **Step 2:** `one help` → 실패.
- [ ] **Step 3:** 만든다. `DemoBoard`의 host는 `WorldHost`를 이어받아 규칙은 그대로 쓰고 움직임만 더한다. 잔디는 칠하지 않고 종이 위에 판(`tile_*`), 물건, 깃발, `RobotView`만 놓는다. 칸은 `min(64, 틀에 맞는 크기)`. 소리는 내지 않는다. 로봇 색은 지금 학생의 색이다.
- [ ] **Step 4:** `one help`, `all` → 0 failures. 쪽 23개를 `build/help/`에 찍어 모두 눈으로 본다(`--help-pages`, `DevTools`). 커밋 `feat: examples for the commands, played on a small board`

---

### Task 6: 새 명령 카드와 명령 책

**Files:**
- Create: `scripts/ui/command_book.gd`
- Modify: `scripts/ui/paper_sheet.gd`, `scripts/ui/level_screen.gd`, `scripts/ui/request_panel.gd`, `scripts/progress.gd`, `scripts/main.gd`
- Test: `tests/village/test_help.gd`, `test_progress.gd`, `test_game.gd`

**Interfaces:**
- Consumes: `CommandHelp`, `CommandPage`(작업 5), `CommandCards.new_labels`(작업 4)
- Produces:

```gdscript
class_name CommandBook extends PaperSheet
signal card_closed(index: int)
func open_card(index: int) -> void                       # the new-command card of the level; nothing without one
func open_book(index: int, label: String = "") -> void   # "" = the level's new card, else the first card
func showing() -> String                                 # "", "card" or "book"
func label() -> String
# PaperSheet
var beside: Control                                      # only a press on this, outside the sheet, closes it; null = a press anywhere
# Progress, in the student's file: section "seen", key "card_<index>"
func seen_card(index: int) -> bool
func set_seen_card(index: int) -> void
# RequestPanel
signal example_pressed
func say(label: String, text: String, mood: String, example: bool = false) -> void   # true shows [예시 보기]
```

**모습.** 카드는 폭 688(쪽 640과 둘레 24)이고 높이는 쪽의 높이와 위 이름표 줄 44를 더한 만큼이다. 마을 자리(`VILLAGE`)의 위쪽 끝(14px 위, 1600×900에서 y 192)과 아래쪽 끝 가운데 길 칸을 적게 가리는 쪽에 놓고, 같으면 위에 놓는다. 6번에서는 길을 하나도 가리지 않는다. 위 왼쪽에 형광펜 이름표 "새 명령", 위 오른쪽에 [닫기]. 책은 마을 자리를 다 쓴다(905×560): 왼쪽 200px에 조각 목록(묶음 이름 네 개, 조각은 `CardPanel`과 같은 색, 넘치면 스크롤), 오른쪽에 쪽, 목록 아래에 못 쓰는 명령("못 쓰는 것: `at_goal()`", 있을 때만). 쪽이 아직 없는 조각은 이름과 뜻만 나온다.

**여닫기**

1. 카드는 레벨을 열고 소개 두 줄이 끝난 뒤에 나온다(소개는 작업 7. 그 전까지는 바로). 그 레벨에 별이 하나라도 있거나 `seen_card()`면 나오지 않는다. 소개 중에 실행을 시작했으면 그때는 나오지 않고, 본 것으로도 치지 않는다.
2. 카드가 열려도 커서는 편집기에 남는다. 코드를 쳐도 닫히지 않는다.
3. [닫기], Esc, 마을 누르기, [실행]/[한 단계]/[빨리]와 그 단축키가 닫는다. 실행은 한 번 누른 것으로 닫히고 시작한다. 닫을 때 `set_seen_card()`.
4. [명령 책]은 켜고 끄는 단추다. 실행 중에도 열 수 있고, 실행을 시작하면 닫힌다. "못 쓰는 것" 줄을 눌러도 열린다.
5. 같은 줄의 글에서 같은 오류 메시지가 두 번 이어지면 부탁 칸에 [부탁 보기] 옆 [예시 보기]가 나온다. `CommandHelp.label_in()`이 찾은 조각의 쪽을 연다. 찾지 못하면 단추가 없다.
6. 카드가 열리면 한 번 시연한다. 책은 [다시 보기]를 눌러야 시연한다.

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - `test_progress`: `set_seen_card(2)` 뒤 새 `Progress`로 읽으면 `true`, 다른 학생은 `false`. `seen` 칸이 없는 파일은 `false`. 창 두 개에서 저마다 다른 카드를 닫으면 둘 다 남는다.
  - `test_game`(3번 레벨): 처음 열면 `showing() == "card"`, `label() == "turn_right()"`, 편집기에 커서가 있고 글자 `m`이 편집기에 들어간다. F5 → 닫히고 실행된다. 다시 열면 나오지 않는다. 별이 있는 학생에게는 처음부터 나오지 않는다. 5번은 나오지 않는다.
  - Esc는 카드만 닫고 판을 되돌리지 않는다. 자동 완성이 열려 있으면 자동 완성부터 닫는다.
  - 카드가 6번의 길 칸을 가리지 않는다. 왼쪽 칸을 누르면 닫히지 않고, 마을을 누르면 닫히며 그 누르기로 힌트가 나오지 않는다.
  - 책: 6번에서 목록에 8개, `at_goal()`을 고르면 그 쪽. 9번에서 못 쓰는 것 `at_goal()`이 보인다. 실행 중에 열리고 시연과 실행이 함께 돌아도 로봇의 칸과 별이 바뀌지 않는다.
  - 오류: `mvoe()`를 두 번 실행하면 두 번째에 [예시 보기]가 없고(찾을 조각이 없다), `if on_apple()`(콜론 빠짐)을 두 번 실행하면 있고 누르면 `if ...:`의 쪽이다. 한 번이면 없다. 줄을 고친 뒤의 오류는 다시 한 번부터 센다.
  - 1280×720, 1600×1280에서 카드와 책이 화면 안에 있고 편집기와 겹치지 않는다. 마을 자리가 카드보다 작으면 쪽을 스크롤한다.
- [ ] **Step 2:** `one help`, `one progress`, `one game` → 실패.
- [ ] **Step 3:** 만든다. `screen.cards.has_book = false`를 지운다.
- [ ] **Step 4:** `all` → 0 failures. 3, 4, 6, 7, 24번의 카드와 6번의 책을 찍어 눈으로 본다. 커밋 `feat: new-command card and command book`

---

### Task 7: 소개, 힌트, 첫걸음

**Files:**
- Modify: `scripts/ui/request_panel.gd`, `scripts/ui/card_panel.gd`, `scripts/ui/level_screen.gd`, `scripts/main.gd`
- Test: `tests/village/test_screen.gd`, `test_game.gd`

**Interfaces:**
- Produces:

```gdscript
# RequestPanel
signal intro_finished                       # also when it was skipped
func play_intro(index: int) -> void         # both lines, then the request
func skip_intro() -> void
func in_intro() -> bool
static func reading_time(text: String) -> float   # clampf(letters * 0.09, 1.8, 4.5)
# LevelScreen
static func first_step(changed: bool, runs: int, solved: bool) -> String
```

- 소개는 레벨을 열 때마다 지나간다. 부탁 칸을 누르거나 Space(편집기에 커서가 없을 때)로 한 줄씩 건너뛴다. 코드를 치는 것은 소개를 끊지 않는다. 실행, 힌트, 레벨 바꾸기는 소개를 끝낸다. 말하는 동안 얼굴은 `talk`, 끝나면 `idle`. 이름표 자리에는 아무것도 적지 않고 [부탁 보기]도 없다.
- `first_step`(1번 레벨에서만 `cards.note`에 적는다. 프리텐다드 17px `Paper.TEAL`, 조각 아래 둘째 줄):
  - 풀었으면 `""`
  - 한 번이라도 실행했으면 `다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?`
  - 코드가 시작 코드와 다르면 `이제 [실행]을 눌러요.`
  - 아니면 `눌러서 한 줄 더 넣어요.`
- `이제 [실행]을 눌러요.`가 나와 있는 동안 [실행] 단추 둘레에 청록 고리가 1.2초마다 한 번 커지며 옅어진다.
- 힌트와 실패의 말은 1단계에 이미 있다. 여기서는 남은 것만 한다: 힌트가 끝(3/3)이면 다시 눌러도 끝 힌트가 남는다. 실행하면 부탁으로 돌아온다. 마을 사람을 누르면 다음 힌트.

- [ ] **Step 1: 실패하는 검사를 쓴다**
  - `first_step`의 네 경우. 이미 깬 학생이 1번을 열면 글이 없다. 2번에는 없다.
  - 46개 레벨의 소개 줄마다 부탁 칸 네 줄 안에 들어간다.
  - 3번을 열면 `in_intro()`, 첫 줄, 둘째 줄, 부탁, 그다음 카드의 차례로 나온다. 소개 중 F5 → 소개가 끝나고 실행되며 카드는 나오지 않는다. 다시 열면 카드가 나온다.
  - 소개 중 레벨을 바꾸면 앞 레벨의 줄이나 카드가 나오지 않는다.
  - 힌트: 3번에서 네 번 누르면 `힌트 1/3`, `2/3`, `3/3`, `3/3`. 실행하면 이름표가 없다.
- [ ] **Step 2:** `one screen`, `one game` → 실패.
- [ ] **Step 3:** 만든다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: intro lines and first steps`

---

### Task 8: 1~8번의 마을

**Files:**
- Modify: `art/kit/buildings.py`, `art/kit/models.py`, `art/make.py`, `scripts/stage/stage_layout.gd`, `scripts/stage/stage.gd`, `scripts/main.gd`
- Create: `scripts/stage/map_things.gd`, `assets/sprites/ch02.png`, `basket.png`
- Test: `tests/village/test_assets.gd`, `test_layout.gd`, `test_stage.gd`

**Interfaces:**
- Consumes: `BoardParts.Toy`(작업 2)
- Produces:

```gdscript
class_name MapThings extends RefCounted
func _init(stage: Stage) -> void
func show_level(world: GridWorld, level: int) -> void
func lay_out() -> void                                  # after every new plan
# Stage
var goal_note: bool                                     # "여기가 목표예요" beside the flag of level 1
# main.gd
const REVIEW_LEVELS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 23]
```

- `ch02`: 똑같은 사과나무 세 그루가 나란히 있다(시안 `demo-work/buildings.py`의 `b2`). `DOORS`에 없으므로 흙길이 없다.
- `basket`: 할머니의 바구니. 버들 바구니, 폭 0.42칸. 1번과 2번의 목표 칸에서 깃발 오른쪽 앞에 놓는다. 로봇이 목표 칸에 서면 깃발과 함께 비켜선다.
- "여기가 목표예요"는 1번 레벨에서만, 목표 칸 위의 잔디에 연필색(`Paper.PENCIL`) 프리텐다드 17px과 짧은 화살표로 적는다. 1번에 별이 있으면 없다. 처음 깨는 순간 사라진다.

- [ ] **Step 1: 실패하는 검사를 쓴다.** `test_assets`: `ch02`, `basket`이 있다. `test_layout`: `PLANNED`에서 `ch02`를 빼고 4, 5번의 가림 검사가 통과한다. 마을 사람이 길에서 2.5칸 안에 있고, 문이 있는 건물에서 길까지 흙길이 이어진다(125개 맵 가운데 자리가 없어 못 놓는 맵은 이름을 적어 둔 목록과 같다). `test_stage`: 바구니가 1, 2번에만 있고, 글이 1번에만 있으며 화면과 길을 벗어나지 않는다.
- [ ] **Step 2:** 실패를 본다.
- [ ] **Step 3:** 모형을 `art/`로 옮겨 정리하고 뽑는다: `$PY -X utf8 art/make.py --only ch02,basket`. 1단계 그림과 나란히 놓고 빛, 연필 선, 크기를 비교한다.
- [ ] **Step 4:** 화면에 놓는다. 1~8번의 길마다와 정답 뒤를 찍어(`--sheet=1,2,3,4,5,6,7,8`) 모두 눈으로 본다.
- [ ] **Step 5:** `all` → 0 failures. 커밋 `feat: the village of levels 1 to 8`

---

### Task 9: 성공 카드와 소리

**Files:**
- Create: `scripts/ui/result_card.gd`
- Modify: `scripts/main.gd`, `scripts/ui/level_screen.gd`, `scripts/sfx.gd`
- Test: `tests/village/test_result.gd`, `test_game.gd`

**Interfaces:**
- Produces:

```gdscript
class_name ResultCard extends PaperSheet
signal again_pressed; signal list_pressed; signal next_pressed
## {"index": int, "goals": Array[Dictionary], "mask": int (this run), "lines": int, "count": int,
##  "tips": Array[String], "next": int (-1 = none), "all_done": bool}
func open_result(result: Dictionary) -> void
func star_rows() -> Array      # [[text, number now, earned], ...]
```

설계서 4.3의 모습에서 색칠 그림의 자리만 뺀다(3단계). 마을 자리 가운데 560×400. 제목 "레벨 클리어!", 46개를 모두 깨는 순간에는 "모든 레벨 완료!". 별 줄은 `Levels.star_text()`와 "지금 8줄". 마을 사람의 얼굴(`_happy`)과 성공의 말, 모자란 별의 말. 단추는 [다시 하기] [지도] [▶ 다음 레벨]. 다음 레벨은 시작 단추와 같은 모양이고 처음부터 골라져 있어 Enter로 간다(0.6초 동안은 받지 않는다. 실행하던 Enter가 이어지지 않게 하려는 것이다).

- 축하 동작(1.2초)이 끝난 뒤 나온다. [빨리]면 바로.
- [다시 하기], Esc, 마을 누르기는 카드를 닫고 판을 처음으로 되돌린다. 코드는 그대로다.
- "다음"은 목록에 있는 레벨 가운데 번호 순서로 다음 것이다. 없으면 단추가 없다. 챕터의 마지막 남은 레벨에서 나오는 [마을 보기]는 지도가 생기는 3단계에서 넣는다.
- 부탁 칸에는 지금처럼 성공의 말이 남는다. 소리는 `success` 그대로이고 붓 소리는 색칠과 함께 3단계에서 넣는다.

- [ ] **Step 1: 실패하는 검사를 쓴다.** 별 8가지 조합의 `star_rows()`와 말. `par` 줄 목표가 없는 별 종류(`steps`, `ops`)의 글. 24번 다음은 없음, 3번 다음은 4번, 8번 다음은 24번. 숨은 길에서 실패하면 카드가 나오지 않는다. Enter를 누른 채로 실행이 끝나도 다음 레벨로 넘어가지 않는다. 1280×720에서 화면 안에 있다.
- [ ] **Step 2:** `one result` → 실패.
- [ ] **Step 3:** 만든다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: result card`

---

### Task 10: 중간 검수용 실행 파일

**Files:**
- Modify: `scripts/dev_tools.gd`, `CLAUDE.md`
- Create: `docs/review-2a.md`
- Test: `tests/village/test_game.gd`

- [ ] **Step 1: 처음 앉은 학생의 길을 검사로 쓴다.** 새 학생으로 1번부터 시작해, 조각과 단추만 눌러(글자를 치지 않고, `repeat`의 숫자만 친다) 1~4번과 6번을 푼다. 6번: `repeat N:` `8` `move()` `if …:` `on_apple()` `pick()` → 별 셋. 이 검사가 통과하지 않으면 작업 3~7로 돌아간다.
- [ ] **Step 2:** `all` → 0 failures. `--sheet=1,2,3,4,5,6,7,8,24`를 모두 눈으로 본다.
- [ ] **Step 3:** `--level=8 --measure=10` → 평균 60 이상, 레벨 열기 1,000ms 이하.
- [ ] **Step 4:** `"$GODOT" --headless --path . --export-release "Windows review" build/CodeVillage-review2a.exe` → 200MB 이하. 저장소 밖의 빈 폴더로 옮겨 실행하고 1, 3, 6번을 직접 풀어 본다. 시험판의 기록 `user://review/`는 먼저 다른 이름의 폴더로 복사해 두고 끝난 뒤 그대로 되돌린다.
- [ ] **Step 5:** `docs/review-2a.md`에 검수 방법을 적는다. 진행하는 사람은 손을 대거나 설명하지 않는다. 보는 것:

| 레벨 | 스스로 하는지 |
|---|---|
| 1 | 조각을 눌러 줄을 늘리고 [실행]을 누른다 |
| 3 | 돌기만 하면 제자리라는 것을 안다 |
| 4 | `pick()`을 반복 안에 넣고 마지막 `move()`를 밖에 둔다 |
| 6 | `if`와 `on_apple()`을 이어 조건을 만든다 |
| 8 | 새 카드 없이 앞에서 배운 것을 다시 쓴다 |

  막히면 처음 멈춘 곳, 카드를 읽었는지, 명령 책을 열었는지, 책만 보고 다시 나아갔는지를 적는다.
- [ ] **Step 6:** `CLAUDE.md`의 구조 설명을 고친다. 커밋 `feat: review build 2a`. **여기서 멈추고 중간 검수를 받는다.**

---

# 나. 나머지 레벨

### Task 11: 마을 사람 아홉 명

**Files:**
- Modify: `art/kit/models.py`, `art/make.py`, `scripts/stage/stage_layout.gd`
- Create: `assets/sprites/<이름>.png`, `<이름>_{idle,talk,happy,worry}.png` 45장
- Test: `tests/village/test_assets.gd`, `test_layout.gd`

보리스, 토마, 페트라, 안나는 시안의 모형(`demo-work/models.py`의 `villager`)을 옮긴다. 다섯은 새로 만든다. 몸과 머리의 크기, 얼굴의 자리는 지금 있는 세 명과 같고 옷과 머리로 구별한다. 피부, 머리색, 나이는 고루 섞는다.

| 이름 | 알아보게 하는 것 | 옷 색 |
|---|---|---|
| `vera` 측량사 | 둥근 안경, 짧은 단발, 어깨에 멘 줄자 | 솔잎색 |
| `natasha` 축제 준비위원 | 종이꽃 머리띠, 삼각 깃발 목걸이 | 산호색 |
| `mikhail` 탐험가 | 챙 넓은 모자, 목에 건 망원경 | 모래색 |
| `igor` 마구간지기 | 납작한 모자, 콧수염, 멜빵 | 밤색 |
| `vlad` 촌장 | 흰 수염, 높은 모자, 가슴의 놋쇠 메달 | 남색 |

- [ ] **Step 1:** `test_assets`: `Dialogue.CAST`의 열두 이름마다 다섯 장이 있고 얼굴 그림의 크기와 `foot`이 `olga_idle`과 같다. `test_layout`: `PLANNED`의 마을 사람을 지우고 125개 맵의 가림 검사가 통과한다. → 실패.
- [ ] **Step 2:** 모형을 만들고 뽑는다. 열두 명을 한 장에 모아(`build/cast.png`) 서로 헷갈리지 않는지, 보라색을 쓰지 않았는지 눈으로 본다.
- [ ] **Step 3:** `all` → 0 failures. 커밋 `feat: all twelve villagers`

---

### Task 12: 챕터 건물 열한 채

**Files:**
- Modify: `art/kit/buildings.py`, `art/make.py`, `scripts/stage/stage_layout.gd`
- Create: `assets/sprites/ch04.png` … `ch15.png`(ch10은 있다)
- Test: `tests/village/test_assets.gd`, `test_layout.gd`

시안의 번호는 옛 챕터 순서다. 새 번호로 옮긴다:

| 그림 | 장소 | 시안 |
|---|---|---|
| `ch04` | 대장간 | `b4` |
| `ch05` | 풍차 | `b5` |
| `ch06` | 측량 탑 | `b6` |
| `ch07` | 우체국 | `b7` |
| `ch08` | 축제 천막(겨자색) | `b8` |
| `ch09` | 열기구 | `b10` |
| `ch11` | 도서관 | `b12` |
| `ch12` | 빵집 | `b13` |
| `ch13` | 천문대 | `b14` |
| `ch14` | 마을회관(작은 로봇은 뺀다. 진짜 로봇과 헷갈린다) | `b9` |
| `ch15` | 등대 | `b15` |

- [ ] **Step 1:** `test_assets`: `ch01`~`ch15`가 모두 있고 크기가 `PLANNED_BUILDING`의 상자를 1.15배 넘게 벗어나지 않는다. 문이 있는 건물은 `DOORS`에 자리가 있다. `test_layout`: `PLANNED`, `PLANNED_BUILDING`, `PLANNED_VILLAGER`를 지우고 125개 맵의 가림, 거리, 흙길 검사가 통과한다. → 실패.
- [ ] **Step 2:** 옮기고 뽑는다. 열다섯 채를 한 장에 모아 화풍을 비교한다.
- [ ] **Step 3:** 챕터마다 한 레벨씩 `--sheet`로 찍어 본다. 21~23, 46번에서 잔디 밖으로 나간 사람의 그림자가 건물 그림자처럼 옅어지는지 본다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: all fifteen chapter buildings`

---

### Task 13: 길 위의 나머지 물건

**Files:**
- Modify: `art/kit/models.py`, `art/make.py`, `scripts/stage/map_things.gd`, `scripts/stage/stage.gd`, `scripts/main.gd`
- Create: `assets/sprites/door.png`, `door_open.png`, `sign.png`, `home_0.png`~`home_2.png`, `horse_000.png`·`_090`·`_180`·`_270`, `parcel.png`, `fog_0.png`~`fog_2.png`
- Test: `tests/village/test_assets.gd`, `test_stage.gd`

**Interfaces:**
- Produces:

```gdscript
# Stage
func open_door(cell: Vector2i) -> void
func move_horses(world: GridWorld, seconds: float) -> void
func put_parcel(cell: Vector2i) -> void
func put_item(cell: Vector2i, kind: String) -> void      # dropped at the goal
func things_state() -> Dictionary   # {"doors": closed cells, "horses": cells, "parcels": cells, "dropped": {cell: [kinds]}, "items": {cell: kind}}
```

| 글자 | 모습 |
|---|---|
| `D` 문 | 나무 판 위의 문틀과 문짝. 열리면 문짝이 옆으로 젖혀진 그림으로 바뀐다(0.3초) |
| `I` 표지판 | 잔디 위. `read_sign()`의 글자를 판에 D2Coding 굵게, 판보다 길면 16px까지 줄이고 그래도 길면 판을 넓힌다 |
| `M` 이름표 집 | 칸의 뒤쪽 가장자리에 높이 0.7칸의 작은 집. 로봇은 그 앞에 선다. 이름표는 나무 판 앞쪽에 적어 로봇이 서도 보인다. 세 모양을 차례로 쓴다 |
| `H` 말 | 네 방향. 로봇이 명령 하나를 할 때마다 한 칸. 몸이 돌고 다리는 움직이지 않는다 |
| 배달 | `deliver()`한 집 앞에 배달 상자. `drop()`한 물건은 깃발 둘레에 놓고, 다섯 개부터는 겹쳐 쌓는다 |
| 안개 | 9, 39번은 목표, 31번은 길. 그림 세 장을 겹쳐 불투명도 0.55, 천천히 흔들린다. 아래의 물건과 로봇이 보인다 |
| 좌표 숫자 | 13, 21, 22, 23, 43, 45, 46번. 길판 위와 왼쪽에 연필색 16px. `get_x()`, `get_y()`와 같은 수 |

- [ ] **Step 1: 실패하는 검사를 쓴다.** 그림이 모두 있다. 좌표를 쓰는 7개 레벨의 모든 맵에서 화면의 숫자가 그 칸에 로봇을 놓았을 때의 `get_x()`, `get_y()`와 같다. 표지판의 글이 `read_sign()`과 같다. 이름표가 `house_here()`와 같다. `reset()` 뒤 문이 닫히고 상자가 사라지며 말이 처음 칸으로 간다. 안개 아래 물건의 색 차이(CIEDE2000)가 잔디와 10 이상이다. 이름표, 숫자, 표지판이 서로 겹치지 않고 화면 안에 있다(125개 맵).
- [ ] **Step 2:** `one stage`, `one assets` → 실패.
- [ ] **Step 3:** 그림을 뽑고 놓는다. `main.gd`의 `_command`가 문, 말, 배달에서 새 함수를 부른다. `sync()`도 같은 상태를 만든다.
- [ ] **Step 4:** 17, 20, 25, 28, 32, 36, 39, 43, 44번을 찍어 본다. `all` → 0 failures. 커밋 `feat: doors, signs, houses, horses, parcels, fog and numbers`

---

### Task 14: 46개 레벨을 화면에서 끝까지

**Files:**
- Create: `scripts/stage/speech.gd`
- Modify: `scripts/stage/stage.gd`, `scripts/stage/robot_view.gd`, `scripts/main.gd`
- Test: `tests/village/test_stage.gd`, `test_game.gd`

**Interfaces:**
- Consumes: `Stage.things_state()`(작업 13)
- Produces: `class_name Speech extends Node2D`, `func say(text: String, seconds: float) -> void`, `func quiet() -> void`; `Stage.say(robot: int, text: String, seconds: float)`

- 말풍선: 로봇 위, 종이색, 프리텐다드 18px, 폭 300px에 세 줄까지이고 넘치면 `…`. 글은 적힌 그대로 보인다(`[b]`도). 화면 밖으로 나가면 안쪽으로 민다. 다음 명령이 시작되면 사라진다.
- [끝까지]와 [처음으로]는 `say()`와 `input()`의 쉬는 시간을 바로 끝낸다.
- 여러 로봇(38~40번): 색과 이름표는 1단계에 있다. 이름표가 옆 로봇의 화살표를, 위아래로 붙은 깃발이 로봇을 가리는 것을 고친다. 이름표는 다른 로봇과 겹치면 발밑 대신 머리 위로 간다.
- 41번의 넓은 맵에서 화면이 말하거나 움직이는 로봇을 따라간다.

- [ ] **Step 1: 실패하는 검사를 쓴다.** 46개 레벨의 모든 맵에서 정답을 [빨리]로 실행하면 별 세 개이고, 화면의 로봇 칸과 `things_state()`가 `WorldHost.run_on_map()`이 끝난 세계와 같다. 이어서 실행하는 움직임은 새 명령이 있는 13, 17, 21, 25, 28, 32, 34, 38, 43번의 첫 맵을 10배속으로 실행해 같은 것을 확인한다. `say()` 도중 [끝까지]를 누르면 0.1초 안에 넘어간다. 38~40번에서 이름표가 어느 로봇의 화살표와도 겹치지 않는다. `say("[b]" + "가" * 200)`이 세 줄이고 오류가 없다.
- [ ] **Step 2:** 실패를 본다.
- [ ] **Step 3:** 만든다. 전체 검사가 3분을 넘으면 움직이는 실행의 수를 줄이지 말고 `Engine.time_scale`을 올린다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: every level plays on the stage`

---

### Task 15: `input()`의 자리

**Files:**
- Modify: `scripts/ui/code_panel.gd`, `scripts/main.gd`, `scripts/dev_tools.gd`
- Test: `tests/village/test_screen.gd`, `test_game.gd`

**Interfaces:**
- Produces: `CodePanel.ask(prompt: String) -> Variant`(대답을 `await`, 멈추면 `null`), `CodePanel.stop_asking() -> void`, `CodePanel.asking() -> bool`; `--answer=A`가 다시 된다

- 준비된 대답(`input_lists`)이 있으면 1단계처럼 기록에 질문과 대답이 나오고, 부탁 칸에 이름표 "대답"과 함께 마을 사람이 그 말을 한다. 더 물으면 지금처럼 해석기의 오류가 나온다.
- 준비된 대답이 없는 레벨에서는 한 줄 기록의 자리가 질문(왼쪽)과 입력 칸으로 바뀐다. 흐린 글 "대답을 적고 Enter". 질문이 길면 자르고 입력 칸은 260px 이상을 지킨다. 대답한 뒤 커서는 편집기로 돌아간다.
- 숨은 길을 확인할 때는 지금 규칙 그대로다(직접 쓴 대답은 다시 묻지 않는다).

- [ ] **Step 1: 실패하는 검사를 쓴다.** 33번의 정답이 준비된 대답으로 풀린다. 1번에서 `name = input("이름? ")` → `asking()`, "토마"를 넣으면 값 칸에 `name = '토마'`. 빈 대답은 `''`. 한글 조합 중의 Enter(입력기가 처리한 Enter)는 대답을 보내지 않고, 다음 Enter에 `민준`이 온전히 간다. 기다리는 중 [처음으로]와 Esc가 멈추고, [끝까지]를 눌러도 묻는 칸은 남는다. 기다리는 중 창을 닫아도 코드가 저장된다. 물음 안의 `[b]`는 글자 그대로다. 5,000줄을 찍는 코드에서 한 장면이 100ms를 넘지 않는다.
- [ ] **Step 2:** 실패를 본다.
- [ ] **Step 3:** 만든다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: answers to input() in the editor`

---

### Task 16: 나머지 명령의 예시

**중간 검수에서 바뀐 모습을 먼저 이 작업에 적용한다.**

**Files:**
- Modify: `scripts/command_help.gd`, `scripts/ui/demo_board.gd`(문, 이름표 집, 로봇 두 대)
- Test: `tests/village/test_help.gd`

새 명령 카드가 될 15장은 아래 그대로 쓴다. 모두 게임의 해석기에서 실행해 확인했다.

| 레벨 | 조각 | 코드 | 끝난 뒤 |
|---|---|---|---|
| 9 | `n += 1` | 작업 5와 같다 | `n = 3` |
| 11 | `def walk(n):` | `def step_and_pick():`<br>`    move()`<br>`    pick()`<br>`step_and_pick()`<br>`step_and_pick()` | 길판 `#SAA#`, 사과 둘을 줍는다 |
| 15 | `for x in 목록:` | `for name in ['apple', 'corn']:`<br>`    print(name)` | 기록 `apple`, `corn` |
| 16 | `s[i]` | `s = [3, 1, 2]`<br>`first = s[0]`<br>`last = s[2]` | `first = 3`, `last = 2` |
| 17 | `[x for x in 목록]` | `nums = [1, 5, 2, 7]`<br>`big = [n for n in nums if n > 3]` | `big = [5, 7]` |
| 18 | `random.randint(1, 3)` | `import random`<br>`n = random.randint(1, 3)` | `n`은 1, 2, 3 가운데 하나. [다시 보기]마다 시드를 바꾼다 |
| 20 | `name = input(...)` | `name = input('이름이 뭐예요? ')`<br>`print(name)` | 대답 `토마`, `name = '토마'` |
| 21 | `x, y = get_pos()` | `x, y = get_pos()`<br>`move()`<br>`x, y = get_pos()` | 길판 `#S..#`, `x = 2`, `y = 1` |
| 23 | `sorted(목록, key=...)` | `words = ['corn', 'pie', 'apple']`<br>`words = sorted(words, key=lambda w: len(w))` | `words = ['pie', 'corn', 'apple']` |
| 28 | `[::-1]` | `word = 'ELPPA'`<br>`word = word[::-1]` | `word = 'APPLE'` |
| 30 | `set()` | `seen = set()`<br>`seen.add('apple')`<br>`seen.add('apple')` | `seen = {'apple'}` |
| 31 | `try / except` | `try:`<br>`    pick()`<br>`except NoItem:`<br>`    move()` | 길판 `#S..#`, 한 칸 간다 |
| 37 | `map(함수, 목록)` | `texts = ['1', '2']`<br>`nums = list(map(int, texts))`<br>`total = sum(nums)` | `nums = [1, 2]`, `total = 3` |
| 38 | `for r in robots():` | `for r in robots():`<br>`    r.move()` | 길판 `#S..#` `#R..#`, 둘 다 한 칸 |
| 39 | `class 이름:` | `class Dog:`<br>`    def __init__(self, name):`<br>`        self.name = name`<br>`d = Dog('바둑이')`<br>`print(d.name)` | 기록 `바둑이` |

나머지 92개는 작업 5의 표와 같은 방식으로 쓴다: 다섯 줄 이하, 그 조각의 쓰임 하나만, 이미 배운 명령만, 값이 남거나 로봇이 움직이거나 기록이 찍힌다. `note`는 뜻을 되풀이하지 않고 초보자가 틀리기 쉬운 점을 한 문장으로 적는다(예: `//` "소수가 아니라 몫만 남아요.").

- [ ] **Step 1:** `test_help`의 "1~8번과 24번"을 46개 레벨 전부로, `LEVEL_CARD`를 20장으로 넓힌다. 129개 조각마다 쪽이 있고, `note`가 `tip`과 같지 않으며, `LEVEL_CARD`의 레벨 번호가 설계서 4.2의 목록과 같다. → 실패.
- [ ] **Step 2:** 쓴다. 작업 5의 검사(실행, 결과, 배운 명령만, 답이 아님)가 모두 통과한다.
- [ ] **Step 3:** `--help-pages`로 129쪽을 찍어 모두 눈으로 본다.
- [ ] **Step 4:** `all` → 0 failures. 커밋 `feat: examples for every command`

---

### Task 17: 2차 검수용 실행 파일

**Files:**
- Modify: `scripts/main.gd`(`REVIEW_LEVELS`를 `Levels.order()`로), `CLAUDE.md`
- Create: `docs/review-2.md`

- [ ] **Step 1:** 검수판의 잠금: 모든 레벨이 처음부터 열려 있다. `#unlock`의 안내 글을 "이 시험판에는 레벨이 모두 열려 있어요."로 바꾼다. 목록이 46줄이어도 스크롤되고 지금 레벨이 보인다. 검사로 확인한다.
- [ ] **Step 2:** `--sheet=all` → 맵 125장과 정답 뒤 46장. **모두 눈으로 본다.** 고친 것은 다시 찍는다. 챕터마다 한 장으로 모은 그림(`build/sheet/chapter_NN.png`)을 만든다.
- [ ] **Step 3:** 가장 무거운 41번과 로봇 네 대인 38번에서 `--measure=10` → 평균 60 이상, 열기 1,000ms 이하.
- [ ] **Step 4:** `all` → 0 failures. `build/CodeVillage-review2.exe`를 내보내 200MB 이하인지 보고, 저장소 밖에서 실행해 9, 25, 28, 33, 38, 46번을 직접 풀어 본다. 창 아이콘은 4단계에서 바꾼다.
- [ ] **Step 5:** `docs/review-2.md`에 볼 것을 적고 `CLAUDE.md`를 고친다. 커밋 `feat: review build 2`. **여기서 멈추고 2차 검수를 받는다.**

---

## 설계서의 어디를 어느 작업이 맡는가

| 설계서 | 작업 |
|---|---|
| 4.2 명령 조각, 처음 배우는 학생을 돕는 것 | 3, 4, 5, 6, 7, 16 |
| 4.2 부탁 칸, 힌트, 소개 | 7 |
| 4.2 한 줄 기록의 `input()`, 실행 기록 | 15 |
| 4.2 마을(좌표, 안개, 표지판, 바구니), 여러 로봇, 말풍선 | 8, 13, 14 |
| 4.3 성공 카드(색칠은 3단계) | 9 |
| 5.3 "여기가 목표예요" | 8 |
| 6.1 마을 사람, 길 위의 물건, 챕터 건물 | 8, 11, 12, 13 |
| 7.1 `Stage`의 나머지 말 | 13, 14 |
| 8 검사(125개 맵, 예시 129개, 모음 그림) | 4, 5, 12, 14, 16, 17 |
| 9 검수 | 10(중간), 17(2차) |
