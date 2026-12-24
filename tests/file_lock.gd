extends RefCounted
## Another program that keeps a file to itself, as a virus scanner does. Windows only: other systems have
## no such locks, so check `works` first.

const LOCK := "$f=[IO.File]::Open($env:LOCK_FILE,'Open',$env:LOCK_ACCESS,$env:LOCK_SHARE);" \
		+ "New-Item -ItemType File $env:LOCK_SIGN | Out-Null;" \
		+ "$end=(Get-Date).AddMilliseconds([int]$env:LOCK_MSEC);" \
		+ "while((Get-Date) -lt $end -and (Test-Path $env:LOCK_SIGN)){Start-Sleep -Milliseconds 20};" \
		+ "$f.Close();Remove-Item $env:LOCK_SIGN -ErrorAction SilentlyContinue"

static var works: bool = OS.get_name() == "Windows"

var _sign: String


## Returns when the file is locked. It is free again after `msec`, or after free_it().
## With `readable` others can still read it, but not write, rename or delete it.
func _init(path: String, msec: int, readable: bool = false) -> void:
	_sign = ProjectSettings.globalize_path("user://test_lock_%d" % Time.get_ticks_usec())
	OS.set_environment("LOCK_FILE", ProjectSettings.globalize_path(path))
	OS.set_environment("LOCK_SIGN", _sign)
	OS.set_environment("LOCK_MSEC", str(msec))
	OS.set_environment("LOCK_ACCESS", "Read" if readable else "ReadWrite")
	OS.set_environment("LOCK_SHARE", "Read" if readable else "None")
	OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", LOCK])
	var limit := Time.get_ticks_msec() + 20000
	while not FileAccess.file_exists(_sign) and Time.get_ticks_msec() < limit:
		OS.delay_msec(5)
	for name: String in ["LOCK_FILE", "LOCK_SIGN", "LOCK_MSEC", "LOCK_ACCESS", "LOCK_SHARE"]:
		OS.unset_environment(name)


## Also after the time is over: waits until the other program has let go.
func free_it(path: String) -> void:
	if FileAccess.file_exists(_sign):
		DirAccess.remove_absolute(_sign)
	var limit := Time.get_ticks_msec() + 5000
	while FileAccess.open(path, FileAccess.READ_WRITE) == null and Time.get_ticks_msec() < limit:
		OS.delay_msec(10)
