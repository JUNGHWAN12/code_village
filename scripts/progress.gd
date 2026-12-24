class_name Progress
extends RefCounted
## Stars, code and settings on the disk: one file per student, because several share a PC.
##   <folder>/students/s001.cfg  the keys of the old progress.cfg, plus meta/student (the name)
##                               and meta/from_old (this student took the old save)
##   <folder>/students/s001.cfg.bak  the record before the last write
##   <folder>/removed/           files of students taken off the list
##   <folder>/settings.cfg       what belongs to the PC: pc/muted, pc/fullscreen, pc/recent (ids)
##   <folder>/progress.cfg       the save from before the student files; only ever read
## A file that cannot be opened (another program has it) is waited for, see GameFiles. If that does not help,
## it is left alone, and no student can be made until it can be read: it could be the same one.
## A file that cannot be understood is renamed to .broken and never written over; the .tmp of an
## unfinished write or else the .bak takes its place.
## While nobody is open, changes stay in memory and are dropped when a student opens.

## A student's record did not reach the disk. The change stays in memory and every later write tries it
## again, up to the one made when another student opens. If that fails too, the change is lost.
## settings.cfg is only tried again: nothing of the student's work is in it.
signal save_failed

const MAX_NAME: int = 12
const STUDENTS: String = "students"
const REMOVED: String = "removed"
const WRITE_TRIES: int = 20  # 1 s, see GameFiles

## Dev runs open every level.
var open_all: bool = false
## Review builds: levels open without the ones before them.
var always_open: Array[int] = []

var _folder: String
var _read_only: bool
var _id: String = ""
var _data := ConfigFile.new()  # the open student's record
var _changed: Dictionary = {}  # [section, key] not on the disk yet
var _editing: Dictionary = {}  # level -> the code its editor started from, see start_edit()
var _on_disk: bool = false  # the open student has had a file
var _first_name: String = ""  # the name in the last try to write a student who has no file yet
var _restored: Dictionary = {}  # ids whose file was replaced by its .tmp or .bak since a student opened
var _unreadable: Dictionary = {}  # "students/s001": there, but it could not be opened the last time
var _settings := ConfigFile.new()
var _settings_changed: Dictionary = {}


func _init(folder: String = "user://", read_only: bool = false) -> void:
	_folder = folder
	_read_only = read_only
	_load(_settings, _folder.path_join("settings.cfg"))


# --- Students ---------------------------------------------------------------

## [{"id": "s001", "name": "민준", "stars": 12}], last opened first. A student whose file cannot be opened now
## is not among them; name_problem() takes care of that.
func students() -> Array[Dictionary]:
	var found := _records(STUDENTS)
	if _id != "" and (found.has(_id) or not _has(REMOVED, _id)):
		found[_id] = _data
	var ids := _recent().filter(func(id: Variant) -> bool: return found.has(id))
	for id: String in found:
		if not id in ids:
			ids.append(id)
	var out: Array[Dictionary] = []
	for id: String in ids:
		out.append({"id": id, "name": _name_in(found[id]), "stars": _total_in(found[id])})
	return out


## What is wrong with a name for a student, or "" when it can be used.
func name_problem(text: String) -> String:
	var wanted := text.strip_edges()
	if wanted == "":
		return "이름을 적어 주세요."
	if wanted.length() > MAX_NAME:
		return "이름은 %d자까지 적을 수 있어요." % MAX_NAME
	for student in students():
		if student["name"] == wanted:
			return "이미 있는 이름이에요. 목록에서 고르거나 '2반 민준'처럼 적어 주세요."
	for record: String in _unreadable:
		if record.get_base_dir() == STUDENTS and record.get_file() != _id:
			return "지금 열 수 없는 학생 기록이 있어요. 조금 뒤에 다시 해 보세요."
	return ""


## Makes a student and opens it. Returns the id, or "" when the name cannot be used.
## `take_old` copies the old save, if it is still there to take.
func create_student(text: String, take_old: bool = false) -> String:
	if name_problem(text) != "":
		return ""
	var old := _old_record() if take_old else null
	_close()
	_id = _next_id()
	if old != null:
		for section in ["stars", "star_mask", "code", "meta"]:
			if old.has_section(section):
				for key in old.get_section_keys(section):
					if [section, key] != ["meta", "muted"]:  # belongs to the PC now
						_data.set_value(section, key, old.get_value(section, key))
		_data.set_value("meta", "from_old", true)
		_mark_all()
	_put("meta", "student", text.strip_edges())
	if old != null and old.has_section_key("meta", "muted") and not _settings.has_section_key("pc", "muted"):
		set_setting("muted", old.get_value("meta", "muted"))
	_remember()
	return _id


## The old save when nobody has taken it yet ({"stars": 12}), else {}.
func old_save() -> Dictionary:
	var old := _old_record()
	return {} if old == null else {"stars": _total_in(old)}


## The id of a removed student with this name (the newest one), or "".
func removed_id(text: String) -> String:
	var found := _records(REMOVED)
	var match_id := ""
	for id: String in found:
		if _name_in(found[id]) == text.strip_edges():
			match_id = id
	return match_id


## Puts a removed student back on the list and opens it.
func restore_student(id: String) -> bool:
	var data := _read_record(REMOVED, id)
	if _read_only or data == null or name_problem(_name_in(data)) != "":
		return false
	if not _move(id, REMOVED, STUDENTS):
		save_failed.emit()
		return false
	return open_student(id)


func open_student(id: String) -> bool:
	if not _save() and id == _id:
		return true  # its unsaved changes are only here
	var data := _read_record(STUDENTS, id)
	if data == null:
		return false
	_close()
	_id = id
	_data = data
	_on_disk = true
	_restored.clear()
	_remember()
	return true


## Returns "" when done, else what is wrong with the name.
func rename_student(text: String) -> String:
	var wanted := text.strip_edges()
	if _id == "" or wanted == student_name():
		return ""
	var problem := name_problem(wanted)
	if problem == "":
		_put("meta", "student", wanted)
	return problem


## Takes the open student off the list. The file is moved, not deleted; if that fails the student stays open.
func remove_student() -> void:
	if _id != "" and not _read_only:
		_read_record(STUDENTS, _id)  # puts the file in order; with none left, _save() writes a new one
		if not _save():
			return
		if _has(STUDENTS, _id) and not _move(_id, STUDENTS, REMOVED):
			save_failed.emit()
			return
	_close()


## The open student, or "".
func student_id() -> String:
	return _id


func student_name() -> String:
	return _name_in(_data)


# --- Stars and code -----------------------------------------------------------

func stars(i: int) -> int:
	return Levels.star_count(star_mask(i))


## Which stars of level i are earned (bit per Levels.star_goals entry).
func star_mask(i: int) -> int:
	return _mask_in(_data, i)


## Adds the stars of one run. Returns true when the level had none before.
func add_stars(i: int, mask: int) -> bool:
	var before := star_mask(i)
	if before | mask != before:
		_set_mask(_data, i, before | mask)
		_changed[["star_mask", str(i)]] = true
		_changed[["stars", str(i)]] = true
		_save()
	return before == 0 and mask != 0


func total_stars() -> int:
	return _total_in(_data)


func seen_card(index: int) -> bool:
	return bool(_data.get_value("seen", "card_%d" % index, false))


func set_seen_card(index: int) -> void:
	_put("seen", "card_%d" % index, true)


## The saved code of level i, else the level's starter.
func code(i: int) -> String:
	return str(_data.get_value("code", str(i), Levels.ALL[i]["starter"]))


## True when the saved code differs from the level's starter.
func has_own_code(i: int) -> bool:
	return code(i) != Levels.ALL[i]["starter"]


## The code to put into the editor. Remembers it, so that set_code() can tell an edit from text that only
## stood there while another window saved newer code.
func start_edit(i: int) -> String:
	_editing[i] = code(i)
	return _editing[i]


## Saves the editor's text, unless it is still what start_edit() gave.
func set_code(i: int, text: String) -> void:
	if text != _editing.get(i, code(i)):
		_editing[i] = text
		_put("code", str(i), text)
	else:
		_save()  # an earlier write may still be waiting


# --- Levels and robot color ---------------------------------------------------

func last_level() -> int:
	return clampi(int(_data.get_value("meta", "last_level", 0)), 0, Levels.ALL.size() - 1)


## Changes of the open student are still waiting for the disk.
func has_unsaved() -> bool:
	return not _read_only and _id != "" and not _changed.is_empty()


## Another try at what is waiting, without waiting for a file in use: the game must not stand still.
func retry() -> bool:
	GameFiles.hurried = true
	var saved := _save()
	GameFiles.hurried = false
	return saved


func set_last_level(i: int) -> void:
	_put("meta", "last_level", i)


## The robot color in use: the saved choice, or the first one if it is not (or no longer) earned.
func skin() -> int:
	var chosen := int(_data.get_value("meta", "robot_skin", 0))
	return chosen if Levels.skin_unlocked(chosen, total_stars()) else 0


func set_skin(i: int) -> void:
	if Levels.skin_unlocked(i, total_stars()):
		_put("meta", "robot_skin", i)


func unlock_all() -> bool:
	return bool(_data.get_value("meta", "unlock_all", false))


func set_unlock_all(on: bool) -> void:
	_put("meta", "unlock_all", on)


## A level opens once the one before it (in play order) has a star. A level already cleared stays
## open even if a new level was inserted before it.
func unlocked(i: int) -> bool:
	var prev := Levels.prev_of(i)
	return prev < 0 or open_all or unlock_all() or i in always_open or stars(prev) > 0 or stars(i) > 0


## The level whose turn it is ("지금 풀 차례"): the last opened one until it is solved, then the first open
## unsolved one after it, then the first one from the start. With everything solved, the last opened one.
func next_level() -> int:
	var last := last_level()
	var order := Levels.order()
	var at := order.find(last)
	for i: int in order.slice(at) + order.slice(0, at):
		if stars(i) == 0 and unlocked(i):
			return i
	return last


# --- Settings of this PC --------------------------------------------------------

func setting(key: String, fallback: Variant) -> Variant:
	return _settings.get_value("pc", key, fallback)


func set_setting(key: String, value: Variant) -> void:
	_settings.set_value("pc", key, value)
	_settings_changed[key] = true
	_save_settings()


func _recent() -> Array:
	var ids: Variant = setting("recent", [])
	return ids if ids is Array else []


## Notes the open student as the last opened one.
func _remember() -> void:
	var ids := _recent().duplicate()
	ids.erase(_id)
	ids.push_front(_id)
	set_setting("recent", ids)


# --- Reading records --------------------------------------------------------------

static func _name_in(data: ConfigFile) -> String:
	return str(data.get_value("meta", "student", ""))


## Saves from before the stars were tracked one by one only have a count: those are the first `count` stars.
static func _mask_in(data: ConfigFile, i: int) -> int:
	var count := int(data.get_value("stars", str(i), 0))
	return int(data.get_value("star_mask", str(i), (1 << count) - 1))


static func _set_mask(data: ConfigFile, i: int, mask: int) -> void:
	data.set_value("star_mask", str(i), mask)
	data.set_value("stars", str(i), Levels.star_count(mask))


static func _total_in(data: ConfigFile) -> int:
	var total := 0
	for i in Levels.ALL.size():
		total += Levels.star_count(_mask_in(data, i))
	return total


func _has(place: String, id: String) -> bool:
	return FileAccess.file_exists(_path(place, id))


func _path(place: String, id: String) -> String:
	return _folder.path_join(place).path_join(id + ".cfg")


## Every number in use in students/ or removed/ counts, also that of a .bak or .broken file.
func _next_id() -> String:
	var top := 0
	for place in [STUDENTS, REMOVED]:
		for found in _find_files(place, "^s(\\d+)\\."):
			top = maxi(top, found.to_int())
	return "s%03d" % (top + 1)


## The first group of `pattern` for each matching file name in a folder, sorted, each once.
func _find_files(place: String, pattern: String) -> PackedStringArray:
	var out := PackedStringArray()
	var folder := _folder.path_join(place)
	if DirAccess.dir_exists_absolute(folder):
		var regex := RegEx.create_from_string(pattern)
		for file in DirAccess.get_files_at(folder):
			var hit := regex.search(file)
			if hit != null and not hit.get_string(1) in out:
				out.append(hit.get_string(1))
	out.sort()
	return out


## id -> record for every readable file in students/ or removed/.
func _records(place: String) -> Dictionary:
	var out := {}
	for id in _find_files(place, "^(s\\d+)\\.cfg(\\.tmp|\\.bak)?$"):
		var data := _read_record(place, id)
		if data != null:
			out[id] = data
	return out


## A student's record, or null. When the file is missing or bad, the .tmp takes its place (a write that
## stopped just before the swap), else the .bak.
func _read_record(place: String, id: String) -> ConfigFile:
	var path := _path(place, id)
	var record := place.path_join(id)
	_unreadable.erase(record)
	var data := _load_record(path)
	if data != null:
		if not _read_only and FileAccess.file_exists(path + ".tmp"):
			DirAccess.remove_absolute(path + ".tmp")
		return data
	if FileAccess.file_exists(path) and not _read_only:
		_unreadable[record] = true
		return null
	if _has(REMOVED if place == STUDENTS else STUDENTS, id):
		return null  # moved there; a .tmp or .bak here is a leftover
	for spare: String in [".tmp", ".bak"]:
		data = _load_record(path + spare)
		if data != null:
			_restored[id] = true
			if not _read_only:
				_rename(path + spare, path)
			return data
		if FileAccess.file_exists(path + spare) and not _read_only:
			_unreadable[record] = true  # and it is newer than what comes next
			return null
	if id == _id:
		_mark_all()  # the open record is the only copy now
	return null


## Sets a file aside when it makes no sense (a record always has a name). One that only cannot be
## opened right now stays where it is.
func _load_record(path: String) -> ConfigFile:
	var data := ConfigFile.new()
	var err := _load(data, path)
	if err == OK and _name_in(data) != "":
		return data
	if err == OK or err == ERR_PARSE_ERROR:
		_set_aside(path)
	return null


static func _load(data: ConfigFile, path: String) -> Error:
	var err: Array[Error] = [OK]
	GameFiles.patiently(path, func() -> bool:
		err[0] = data.load(path)
		return err[0] in [OK, ERR_PARSE_ERROR] or not FileAccess.file_exists(path))
	return err[0]


func _set_aside(path: String) -> void:
	if _read_only:
		return
	var aside := path.trim_suffix(".tmp").trim_suffix(".bak") + ".broken"
	var free := aside
	var n := 1
	while FileAccess.file_exists(free):
		n += 1
		free = aside + str(n)
	DirAccess.rename_absolute(path, free)


## The old progress.cfg, or null when there is none or a student (also a removed one) has taken it, or may
## have: one whose file cannot be read now.
func _old_record() -> ConfigFile:
	var old := ConfigFile.new()
	if _load(old, _folder.path_join("progress.cfg")) != OK or old.get_sections().is_empty():
		return null
	var takers := _records(STUDENTS).values() + _records(REMOVED).values() + [_data]
	for data: ConfigFile in takers:
		if data.get_value("meta", "from_old", false):
			return null
	return old if _unreadable.is_empty() else null


# --- Writing ------------------------------------------------------------------------

func _put(section: String, key: String, value: Variant) -> void:
	_data.set_value(section, key, value)
	_changed[[section, key]] = true
	_save()


## The whole record goes on top in the next write.
func _mark_all() -> void:
	for section in _data.get_sections():
		for key in _data.get_section_keys(section):
			_changed[[section, key]] = true


func _close() -> void:
	_save()
	_id = ""
	_data = ConfigFile.new()
	_changed.clear()
	_editing.clear()
	_on_disk = false
	_first_name = ""


## Writes what changed since the last write. Returns false when changes are still waiting. The file is
## read again first, since another game window may have the same student open.
func _save() -> bool:
	if not _settings_changed.is_empty():
		# A locked settings.cfg must not hold up the record.
		var hurried := GameFiles.hurried
		GameFiles.hurried = true
		_save_settings()
		GameFiles.hurried = hurried
	if _read_only or _id == "" or _changed.is_empty():
		return true
	var place := STUDENTS
	var disk := _read_record(STUDENTS, _id)
	if disk == null and not _has(STUDENTS, _id):
		var removed := _read_record(REMOVED, _id)
		if _has(REMOVED, _id):  # by another window: the record is kept up to date where it is now
			place = REMOVED
			disk = removed
	if disk != null and not _on_disk:
		if _name_in(disk) == _first_name:
			_on_disk = true  # an earlier try of this window that got into place after all
		else:
			_id = _next_id()  # another window's student took the number
			place = STUDENTS
			disk = null
	if disk != null:
		if _restored.has(_id):
			_mark_all()  # that file is older than what this window knows
		_merge_into(disk)
	if not _on_disk:
		_first_name = student_name()
	# A file that is there but could not be read must not be written over.
	if (disk == null and _has(place, _id)) or not _write_record(_data, _path(place, _id)):
		save_failed.emit()
		return false
	_on_disk = true
	_changed.clear()
	_restored.erase(_id)
	return true


## Takes over the record on the disk, with this window's changes. Stars from both add up.
func _merge_into(disk: ConfigFile) -> void:
	for i in Levels.ALL.size():
		var mask := _mask_in(_data, i) | _mask_in(disk, i)
		if mask != 0:
			_set_mask(_data, i, mask)
			_set_mask(disk, i, mask)
	for place: Array in _changed:
		disk.set_value(place[0], place[1], _data.get_value(place[0], place[1]))
	_data = disk


func _save_settings() -> void:
	if _read_only:
		return
	var path := _folder.path_join("settings.cfg")
	var disk := ConfigFile.new()
	var err := _load(disk, path)
	if err == ERR_PARSE_ERROR:
		_set_aside(path)
		disk.clear()
	if err != OK and FileAccess.file_exists(path):
		return
	for key: String in _settings_changed:
		disk.set_value("pc", key, _settings.get_value("pc", key))
	if _write(disk, path):
		_settings = disk
		_settings_changed.clear()


## Moves a student's file between students/ and removed/, never over another file. The backup follows; if
## it stays behind, _read_record() knows it for a leftover.
func _move(id: String, from: String, to: String) -> bool:
	var source := _path(from, id)
	var target := _path(to, id)
	if (
		FileAccess.file_exists(target)
		or DirAccess.make_dir_recursive_absolute(target.get_base_dir()) != OK
		or not _rename(source, target)
	):
		return false
	if FileAccess.file_exists(source + ".bak"):
		_rename(source + ".bak", target + ".bak")
	if FileAccess.file_exists(source + ".tmp"):
		DirAccess.remove_absolute(source + ".tmp")
	return true


## Writes a student's record and keeps the one before it as .bak.
static func _write_record(data: ConfigFile, path: String) -> bool:
	# A .tmp that could not be put in place is the newest copy, so it must not be the one written over.
	if FileAccess.file_exists(path + ".tmp") and not FileAccess.file_exists(path):
		if not _rename(path + ".tmp", path + ".bak"):
			return false
	# The name goes to the very end: a file that was cut off has none and is not taken for a whole one.
	var meta := {}
	for key in data.get_section_keys("meta"):
		meta[key] = data.get_value("meta", key)
	data.erase_section("meta")
	for key: String in meta:
		if key != "student":
			data.set_value("meta", key, meta[key])
	data.set_value("meta", "student", meta["student"])
	return _write(data, path, true)


## Writes a .tmp first and swaps it in, so there is a whole file at every moment.
static func _write(data: ConfigFile, path: String, backup: bool = false) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var tmp := path + ".tmp"
	# save() does not notice a full disk, so the file is read back.
	var whole := data.save(tmp) == OK and _text_in(tmp) == data.encode_to_text()
	var ready := whole
	if whole and backup and FileAccess.file_exists(path):
		ready = _back_up(path)
	if ready and _rename(tmp, path):
		return true
	# After a failed swap the .tmp may be the only copy left.
	if FileAccess.file_exists(tmp) and (not whole or FileAccess.file_exists(path)):
		DirAccess.remove_absolute(tmp)
	return false


## Renames the record to .bak. A rename removes what is in its way first, so a record that another
## program does not let go of would cost the .bak: it moves to a free name before the old .bak is touched.
static func _back_up(path: String) -> bool:
	var old := path + ".old"
	if not _rename(path, old):
		return false
	if _rename(old, path + ".bak"):
		return true
	_rename(old, path)
	return false


static func _text_in(path: String) -> String:
	var found: Array[String] = [""]
	GameFiles.patiently(path, func() -> bool:
		found[0] = FileAccess.get_file_as_string(path)
		return FileAccess.get_open_error() == OK or not FileAccess.file_exists(path), WRITE_TRIES)
	return found[0]


## Waits while one of the two files is in use. A folder in the way will not go by itself.
static func _rename(from: String, to: String) -> bool:
	var done: Array[bool] = [false]
	GameFiles.patiently(to, func() -> bool:
		done[0] = DirAccess.rename_absolute(from, to) == OK
		return done[0] or not FileAccess.file_exists(from) or DirAccess.dir_exists_absolute(to), WRITE_TRIES)
	return done[0]
