extends Node
## Debug helper: plays scripted touches through the real input path and saves a
## screenshot, for visual checks without a phone.
##
## Usage: godot --path . -- --demo-shot=/absolute/path.png [--demo-rotate] [--demo-finish]
##   --demo-rotate  also drags on the background to turn the animal
##   --demo-finish  keeps stroking until the level completes
##   --demo-at=N    takes the screenshot after N scripted input steps (mid-stroke)

const WARMUP_FRAMES := 30
const SETTLE_FRAMES := 12

var _shot_path := ""
var _steps: Array[Callable] = []
var _frame := 0
var _capture_at := -1
var _done_steps := 0


func _ready() -> void:
	var rotate := false
	var finish := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo-shot="):
			_shot_path = arg.trim_prefix("--demo-shot=")
		elif arg == "--demo-rotate":
			rotate = true
		elif arg == "--demo-finish":
			finish = true
		elif arg.begins_with("--demo-at="):
			_capture_at = int(arg.trim_prefix("--demo-at="))
	if _shot_path.is_empty():
		queue_free()
		return
	_add_drag(0, Vector2(0.36, 0.47), Vector2(0.70, 0.56), 30)
	if rotate:
		_add_drag(0, Vector2(0.2, 0.08), Vector2(0.2 + 200.0 / 1080.0, 0.08), 10)
	if finish:
		# Strokes must start on the animal to shave, so sweep outward from its middle,
		# then turn it and repeat.
		for turn in 8:
			for column in 14:
				var x := lerpf(0.26, 0.76, column / 13.0)
				_add_drag(0, Vector2(x, 0.52), Vector2(x, 0.30), 8)
				_add_drag(0, Vector2(x, 0.52), Vector2(x, 0.70), 8)
			_add_drag(0, Vector2(0.5, 0.05), Vector2(0.5 + 112.5 / 1080.0, 0.05), 5)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame < WARMUP_FRAMES:
		return
	if not _steps.is_empty():
		_steps.pop_front().call()
		_done_steps += 1
		if _done_steps == _capture_at:
			_save_and_quit.call_deferred()
		return
	if _frame % SETTLE_FRAMES == 0:
		_save_and_quit()


## Synthetic events are given in window pixels; the engine maps them to the viewport.
func _size() -> Vector2:
	return Vector2(get_window().size)


## Queues a one-finger drag between two points given as fractions of the screen.
func _add_drag(index: int, from: Vector2, to: Vector2, frames: int) -> void:
	_steps.append(func() -> void: _touch(index, from * _size(), true))
	for i in range(1, frames + 1):
		var a := from.lerp(to, float(i - 1) / frames) * _size()
		var b := from.lerp(to, float(i) / frames) * _size()
		_steps.append(func() -> void: _drag(index, b, b - a))
	_steps.append(func() -> void: _touch(index, to * _size(), false))


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	Input.parse_input_event(event)


func _drag(index: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	Input.parse_input_event(event)


func _save_and_quit() -> void:
	get_viewport().get_texture().get_image().save_png(_shot_path)
	var level := get_parent()
	print("DEMO_SHOT saved %s progress=%.3f pivot=%s" % [
		_shot_path, level.fur_body.mask.progress(), str(level.pivot.rotation_degrees.round())
	])
	get_tree().quit()
