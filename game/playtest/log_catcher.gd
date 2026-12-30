extends Logger
## Collects every error and warning the engine or a script reports. May be called from any thread.
var _lock := Mutex.new()
var _seen := {}          # text -> count

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
	var at := "%s:%d %s" % [file, line, function]
	for t in traces:
		if t and t.get_frame_count() > 0:
			at = "%s:%d %s" % [t.get_frame_file(0), t.get_frame_line(0), t.get_frame_function(0)]
			break
	var text := "%s %s (%s)" % ["WARN" if type == ERROR_TYPE_WARNING else "ERROR", rationale if rationale != "" else code, at]
	_lock.lock()
	_seen[text] = _seen.get(text, 0) + 1
	_lock.unlock()

## Everything since the last call.
func take() -> Dictionary:
	_lock.lock()
	var s := _seen
	_seen = {}
	_lock.unlock()
	return s
