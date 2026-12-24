class_name GameFiles
extends RefCounted
## Reading and writing files that another program may keep to itself for a moment, as virus scanners do: with
## the exported exe, which holds all pictures, some seconds after the start, and with files just written.
## Without waiting a picture would be missing until the game closes, or a student's record seem to be gone.

const TRIES: int = 60  # 3 s
const WAIT_MSEC: int = 50

static var _in_vain: Dictionary = {}  # paths that were not to be had after all the tries

## One try and no waiting, for work that comes back by itself later.
static var hurried: bool = false


## Calls `attempt` until it returns true: it worked, or waiting makes no sense. The game stands still
## meanwhile, so a path that was waited for in vain gets only one try until it works again.
static func patiently(path: String, attempt: Callable, tries: int = TRIES) -> void:
	var left := 0 if hurried or _in_vain.has(path) else tries
	while not attempt.call():
		if left <= 0:
			if not hurried:  # nothing was waited for
				_in_vain[path] = true
			return
		left -= 1
		OS.delay_msec(WAIT_MSEC)
	_in_vain.erase(path)


## One of the game's own files; load() for pictures, fonts and sounds. Null when it is not there or cannot be read.
static func fetch(path: String) -> Resource:
	var found: Array[Resource] = [null]
	patiently(path, func() -> bool:
		found[0] = load(path)
		return found[0] != null or not ResourceLoader.exists(path))
	return found[0]


## One of the game's own texts. An empty file counts as one that cannot be read yet: for a file inside the
## exe there is no other sign.
static func text(path: String) -> String:
	var found: Array[String] = [""]
	patiently(path, func() -> bool:
		found[0] = FileAccess.get_file_as_string(path)
		return found[0] != "" or not FileAccess.file_exists(path))
	return found[0]
