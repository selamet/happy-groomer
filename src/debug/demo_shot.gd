extends Node
## Debug helper: scripted strokes and screenshots, for visual checks without a phone.
##
## Usage: godot --path . -- --demo-shot=/absolute/path.png

const WARMUP_FRAMES := 30
const SETTLE_FRAMES := 10

var _shot_path := ""
var _frame := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo-shot="):
			_shot_path = arg.trim_prefix("--demo-shot=")
	if _shot_path.is_empty():
		queue_free()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == WARMUP_FRAMES:
		_shave_diagonal()
	elif _frame == WARMUP_FRAMES + SETTLE_FRAMES:
		_save_and_quit()


func _shave_diagonal() -> void:
	var level := get_parent()
	var camera: Camera3D = level.camera
	var fur_body: FurBody = level.fur_body
	var size := get_viewport().get_visible_rect().size
	var sampler := StrokeSampler.new(0.02)
	var space := camera.get_world_3d().direct_space_state
	for i in 61:
		var t := i / 60.0
		var screen := Vector2(lerpf(0.12, 0.88, t), lerpf(0.36, 0.62, t)) * size
		var origin := camera.project_ray_origin(screen)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen) * 20.0, FurBody.BODY_COLLISION_LAYER)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			sampler.break_stroke()
			continue
		for point in sampler.add_hit(fur_body.skin_point(hit.position, hit.normal)):
			fur_body.shave_at(point, 0.07)


func _save_and_quit() -> void:
	get_viewport().get_texture().get_image().save_png(_shot_path)
	print("DEMO_SHOT saved %s progress=%.3f" % [_shot_path, get_parent().fur_body.mask.progress()])
	get_tree().quit()
