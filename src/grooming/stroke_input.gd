class_name StrokeInput
extends Node
## Turns touches into grooming strokes or rotation.
##
## A drag that starts on the animal shaves; a drag that starts anywhere else turns the
## animal. Only the finger that started a gesture controls it.

signal stroke_started
signal stroke_ended
## Emitted for every touch move that lands on the animal, cut or not.
signal moved(world_position: Vector3, world_normal: Vector3)
signal shaved(world_position: Vector3, newly_shaved: int)

enum Mode { NONE, SHAVE, ROTATE }

const NO_TOUCH := -1
const RAY_LENGTH := 20.0

@export var brush_radius := 0.07
## Degrees of rotation per pixel dragged.
@export var rotate_speed := 0.4
@export var pitch_limit := 25.0

var mode := Mode.NONE

var _active_touch := NO_TOUCH
var _camera: Camera3D
var _fur_body: FurBody
var _pivot: Node3D
var _sampler: StrokeSampler


func setup(camera: Camera3D, fur_body: FurBody, pivot: Node3D) -> void:
	_camera = camera
	_fur_body = fur_body
	_pivot = pivot
	_sampler = StrokeSampler.new(brush_radius * 0.4)


func decide_mode(started_on_body: bool) -> Mode:
	return Mode.SHAVE if started_on_body else Mode.ROTATE


func accepts_touch(index: int) -> bool:
	return _active_touch == NO_TOUCH or _active_touch == index


func begin_gesture(index: int, started_on_body: bool) -> void:
	_active_touch = index
	mode = decide_mode(started_on_body)


func end_gesture(index: int) -> void:
	if index != _active_touch:
		return
	_active_touch = NO_TOUCH
	mode = Mode.NONE


## Rotation (degrees) after dragging by drag_pixels: free yaw, clamped pitch.
func rotated(rotation_degrees: Vector3, drag_pixels: Vector2) -> Vector3:
	return Vector3(
		clampf(rotation_degrees.x + drag_pixels.y * rotate_speed, -pitch_limit, pitch_limit),
		rotation_degrees.y + drag_pixels.x * rotate_speed,
		rotation_degrees.z
	)


## Ends whatever gesture is running, e.g. when the app loses focus.
func cancel() -> void:
	if _active_touch != NO_TOUCH:
		_finish(_active_touch)


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_finish(event.index)
	elif event is InputEventScreenDrag and event.index == _active_touch:
		if mode == Mode.SHAVE:
			_shave(event.position)
		elif mode == Mode.ROTATE:
			_pivot.rotation_degrees = rotated(_pivot.rotation_degrees, event.relative)


func _on_press(index: int, screen_position: Vector2) -> void:
	if _active_touch != NO_TOUCH:
		return
	var hit := _raycast(screen_position)
	begin_gesture(index, not hit.is_empty())
	if mode == Mode.SHAVE:
		_sampler.break_stroke()
		stroke_started.emit()
		_shave(screen_position)


func _finish(index: int) -> void:
	if index != _active_touch:
		return
	var was_shaving := mode == Mode.SHAVE
	end_gesture(index)
	if was_shaving:
		_sampler.break_stroke()
		stroke_ended.emit()


func _shave(screen_position: Vector2) -> void:
	var hit := _raycast(screen_position)
	if hit.is_empty():
		_sampler.break_stroke()
		return
	var skin := _fur_body.skin_point(hit.position, hit.normal)
	var newly := 0
	for point in _sampler.add_hit(skin):
		newly += _fur_body.shave_at(point, brush_radius)
	moved.emit(hit.position, hit.normal)
	shaved.emit(hit.position, newly)


func _raycast(screen_position: Vector2) -> Dictionary:
	var origin := _camera.project_ray_origin(screen_position)
	var target := origin + _camera.project_ray_normal(screen_position) * RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(origin, target, FurBody.BODY_COLLISION_LAYER)
	return _camera.get_world_3d().direct_space_state.intersect_ray(query)
