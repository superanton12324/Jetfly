extends Node
## Keeps the built game up to date from its GitHub releases: ask, download, check, unpack, and swap the files once the game has closed.
## Nothing about the player is sent. Settings key: auto_update. Shown by ui/menu/main_screen.gd.
## Test: --update-from=http://127.0.0.1:<port>/latest.json [--update-quit], see core/test/update.sh
signal changed
enum { IDLE, ASKING, FOUND, LOADING, CHECKING, UNPACKING, READY, FAILED }
const REPO := "superanton12324/Jetfly"
const API := "https://api.github.com/repos/" + REPO + "/releases/latest"
const FILES := {"macOS": "Jetfly-mac.zip", "Windows": "Jetfly-windows.zip", "Linux": "Jetfly-linux.tar.gz"}
const DIR := "user://update"
## Runs after the game has closed. All paths come in as environment variables; an empty one stops the script.
const SWAP_SH := """#!/bin/sh
: "${JF_HOME:?}" "${JF_NEW:?}" "${JF_DIR:?}" "${JF_NAMES:?}" "${JF_PID:?}"
n=0
while kill -0 "$JF_PID" 2>/dev/null && [ $n -lt 300 ]; do sleep 0.2; n=$((n+1)); done
ok=1
for f in $JF_NAMES; do
	[ -e "$JF_NEW/$f" ] || { ok=0; break; }
	[ -e "$JF_HOME/.$f.old" ] && rm -r "${JF_HOME:?}/.${f:?}.old"
	if [ -e "$JF_HOME/$f" ]; then mv "$JF_HOME/$f" "$JF_HOME/.$f.old" || { ok=0; break; }; fi
	mv "$JF_NEW/$f" "$JF_HOME/$f" || { ok=0; break; }
done
for f in $JF_NAMES; do
	[ -e "$JF_HOME/.$f.old" ] || continue
	if [ $ok = 1 ]; then rm -r "${JF_HOME:?}/.${f:?}.old"
	else
		[ -e "$JF_HOME/$f" ] && mv "$JF_HOME/$f" "$JF_NEW/$f.failed"
		mv "$JF_HOME/.$f.old" "$JF_HOME/$f"
	fi
done
echo "$ok $JF_VERSION" > "$JF_DIR/result.txt"
if [ "$JF_AGAIN" = 1 ]; then
	if [ -d "$JF_HOME/Jetfly.app" ]; then open "$JF_HOME/Jetfly.app"; else "$JF_HOME/Jetfly.x86_64" >/dev/null 2>&1 & fi
fi
"""
const SWAP_CMD := """@echo off
if not defined JF_HOME exit /b 1
if not defined JF_NEW exit /b 1
set n=0
:wait
tasklist /FI "PID eq %JF_PID%" 2>nul | find "%JF_PID%" >nul
if errorlevel 1 goto closed
set /a n+=1
if %n% geq 60 goto closed
ping -n 2 127.0.0.1 >nul
goto wait
:closed
set ok=1
for %%f in (%JF_NAMES%) do (
	if exist "%JF_HOME%\\%%f" move /y "%JF_HOME%\\%%f" "%JF_HOME%\\%%f.old" >nul || set ok=0
	move /y "%JF_NEW%\\%%f" "%JF_HOME%\\%%f" >nul || set ok=0
)
for %%f in (%JF_NAMES%) do if exist "%JF_HOME%\\%%f.old" (
	if "%ok%"=="1" (del /q "%JF_HOME%\\%%f.old") else (move /y "%JF_HOME%\\%%f.old" "%JF_HOME%\\%%f" >nul)
)
(echo %ok% %JF_VERSION%)> "%JF_DIR%\\result.txt"
if "%JF_AGAIN%"=="1" start "" "%JF_HOME%\\Jetfly.exe"
"""
var state := IDLE
var version := ""                 # the newer one that was found
var bytes := 0
var why := ""                     # for the player, when it cannot be done
var _url := ""
var _sum := ""
var _test := ""
var _bad := ""                    # a version that could not be put in; not fetched again and again
var _http := HTTPRequest.new()
var _pid := -1
var _thread: Thread
var _again := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http.use_threads = true
	_http.download_chunk_size = 1 << 18
	add_child(_http)
	_test = Shot.args.get("update-from", "")
	if not _test.begins_with("http://127.0.0.1:"): _test = ""
	if Shot.active or not OS.has_feature("template") or not FILES.has(OS.get_name()): return
	_tidy()
	# The first seconds belong to the loading screen
	await get_tree().create_timer(3.0).timeout
	if Settings.get_value("auto_update"): ask()

func _to(s: int, text := "") -> void:
	state = s; why = text; changed.emit()
	if _test != "": printerr("UPDATE state %d %s" % [s, text])

static func here() -> String: return ProjectSettings.get_setting("application/config/version", "0")

static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split("."); var y := b.trim_prefix("v").split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q: return p > q
	return false

func ask() -> void:
	if state != IDLE and state != FAILED: return
	_to(ASKING)
	_http.timeout = 20.0; _http.download_file = ""
	if _http.request(_test if _test != "" else API, ["Accept: application/vnd.github+json", "User-Agent: Jetfly"]) != OK: _to(IDLE); return
	var a: Array = await _http.request_completed
	var d: Variant = JSON.parse_string((a[3] as PackedByteArray).get_string_from_utf8()) if a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200 else null
	if not d is Dictionary or not newer(String(d.get("tag_name", "0")), here()): _to(IDLE); return
	version = String(d.tag_name).trim_prefix("v")
	for f: Dictionary in d.get("assets", []):
		if f.name == FILES[OS.get_name()]:
			_url = String(f.browser_download_url); bytes = int(f.size); _sum = String(f.get("digest", "")).trim_prefix("sha256:")
	var from := "http://127.0.0.1:" if _test != "" else "https://github.com/%s/releases/download/" % REPO
	if not _url.begins_with(from) or _sum.length() != 64: _to(IDLE); return
	if version == _bad: _to(FAILED, "Version %s is out. Please fetch it from GitHub yourself." % version); return
	if _home() == "":
		_to(FAILED, "Version %s is out. %s to get updates." % [version, "Move Jetfly to your Applications folder" if OS.get_name() == "macOS" else "Move the game to a folder of your own"])
		return
	_to(FOUND)
	_load()

## Folder that holds the game, or "" when it may not be changed.
func _home() -> String:
	var exe := OS.get_executable_path()
	if "/AppTranslocation/" in exe: return ""
	var dir := exe.get_base_dir()
	if OS.get_name() == "macOS": dir = dir.get_base_dir().get_base_dir().get_base_dir()
	# Only a folder that really holds the released game
	if not Array(names()).all(func(n: String) -> bool: return _there(dir.path_join(n))): return ""
	var probe := dir.path_join(".jetfly_probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null: return ""
	f.close(); DirAccess.remove_absolute(probe)
	return dir

static func _there(p: String) -> bool: return FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p)

func _path(n: String) -> String: return ProjectSettings.globalize_path(DIR.path_join(n))

func _load() -> void:
	DirAccess.make_dir_recursive_absolute(_path("new"))
	var disk := DirAccess.open(_path("new"))
	if disk and disk.get_space_left() < bytes * 5: _to(FAILED, "Version %s needs more free space on the disk." % version); return
	_to(LOADING)
	_http.timeout = 0.0; _http.download_file = _path("load.part")
	if _http.request(_url, ["User-Agent: Jetfly"]) != OK: _to(FAILED, "The update could not be fetched."); return
	var a: Array = await _http.request_completed
	if a[0] != HTTPRequest.RESULT_SUCCESS or a[1] != 200: _to(FAILED, "The update could not be fetched. The game tries again next time."); return
	_to(CHECKING)
	_thread = Thread.new()
	_thread.start(_sha.bind(_path("load.part")), Thread.PRIORITY_LOW)

static func _sha(p: String) -> String:
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256)
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null: return ""
	while f.get_position() < f.get_length(): h.update(f.get_buffer(4 << 20))
	return h.finish().hex_encode()

func _process(_dt: float) -> void:
	if state == CHECKING and _thread and not _thread.is_alive():
		var sum: String = _thread.wait_to_finish(); _thread = null
		if sum != _sum: _to(FAILED, "The update was damaged on the way. The game tries again next time."); return
		var part := _path("load.part"); var to := _path("new")
		match OS.get_name():
			"macOS": _pid = OS.create_process("/usr/bin/ditto", ["-x", "-k", part, to])
			"Windows": _pid = OS.create_process(OS.get_environment("SystemRoot") + "\\System32\\tar.exe", ["-xf", part, "-C", to])
			_: _pid = OS.create_process("tar", ["-xzf", part, "-C", to])
		_to(UNPACKING if _pid > 0 else FAILED, "" if _pid > 0 else "The update could not be unpacked.")
	elif state == UNPACKING and not OS.is_process_running(_pid):
		if OS.get_process_exit_code(_pid) == 0 and Array(names()).all(func(n: String) -> bool: return _there(_path("new").path_join(n))):
			DirAccess.remove_absolute(_path("load.part"))
			_to(READY)
			if _test != "" and Shot.args.has("update-quit"): get_tree().quit()
		else: _to(FAILED, "The update could not be unpacked.")

func names() -> PackedStringArray:
	match OS.get_name():
		"macOS": return ["Jetfly.app"]
		"Windows": return ["Jetfly.exe", "Jetfly.pck"]
	return ["Jetfly.x86_64", "Jetfly.pck"]

## How far the download is, 0 to 1.
func share() -> float: return clampf(float(_http.get_downloaded_bytes()) / maxf(bytes, 1.0), 0.0, 1.0) if state == LOADING else 0.0

func restart() -> void:
	if state == READY: _again = true; get_tree().quit()

## Called by main.gd as the very last thing.
func on_quit() -> void:
	if state != READY: return
	state = IDLE
	var home := _home()
	if home == "": return
	var win := OS.get_name() == "Windows"
	var env := {"JF_PID": str(OS.get_process_id()), "JF_NEW": _path("new"), "JF_HOME": home, "JF_DIR": _path("new").get_base_dir(),
		"JF_NAMES": " ".join(names()), "JF_VERSION": version.validate_filename(), "JF_AGAIN": "1" if _again else "0"}
	for k: String in env: OS.set_environment(k, env[k].replace("/", "\\") if win else env[k])
	var script := _path("swap.cmd" if win else "swap.sh")
	var f := FileAccess.open(script, FileAccess.WRITE)
	if f == null: return
	f.store_string(SWAP_CMD.replace("\n", "\r\n") if win else SWAP_SH); f.close()
	if win: OS.create_process("cmd.exe", ["/c", script.replace("/", "\\")])
	else: OS.create_process("/bin/sh", [script])

## Clears what the last update left behind in the game's own update folder.
func _tidy() -> void:
	var dir := _path("new").get_base_dir()
	if not DirAccess.dir_exists_absolute(dir) or dir.get_file() != "update": return
	var r := FileAccess.get_file_as_string(dir.path_join("result.txt")).strip_edges() if FileAccess.file_exists(dir.path_join("result.txt")) else ""
	if r.begins_with("0 "): _bad = r.substr(2)
	_empty(dir)
	if _bad != "":
		var f := FileAccess.open(dir.path_join("result.txt"), FileAccess.WRITE)
		if f: f.store_string(r)

static func _empty(p: String) -> void:
	var here_ := DirAccess.open(p)
	if here_ == null: return
	here_.include_hidden = true
	for f in here_.get_files(): here_.remove(f)
	for d in here_.get_directories():
		if not here_.is_link(d): _empty(p.path_join(d))
		here_.remove(d)
