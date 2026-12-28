class_name PulseGate
extends RefCounted
## Lets a pulse through at most once per interval. Used to throttle haptics.

var _interval_ms: int
var _last_ms := -1


func _init(interval_ms: int) -> void:
	_interval_ms = interval_ms


func allow(now_ms: int) -> bool:
	if _last_ms >= 0 and now_ms - _last_ms < _interval_ms:
		return false
	_last_ms = now_ms
	return true
