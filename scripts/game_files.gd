class_name GameFiles
extends RefCounted
## Loads the game's own files. In the exported game they are all inside the exe, and a virus scanner may keep
## that to itself for a moment some seconds after the start. A picture asked for just then would be missing
## until the game closes, so wait instead.

const TRIES: int = 60
const WAIT_MSEC: int = 50


## Null only for a file that is not there or stays unreadable for 3 s.
static func fetch(path: String) -> Resource:
	var found := load(path)
	for i in TRIES:
		if found != null or not ResourceLoader.exists(path):
			break
		OS.delay_msec(WAIT_MSEC)
		found = load(path)
	return found


static func text(path: String) -> String:
	var found := FileAccess.get_file_as_string(path)
	for i in TRIES:
		if found != "" or not FileAccess.file_exists(path):
			break
		OS.delay_msec(WAIT_MSEC)
		found = FileAccess.get_file_as_string(path)
	return found
