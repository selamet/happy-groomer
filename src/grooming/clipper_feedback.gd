class_name ClipperFeedback
extends Node3D
## What the player sees, hears and feels while clipping: falling fur, the clipper
## itself, its buzz and haptic pulses.

const MAX_PARTICLES_PER_CUT := 10
const TEXELS_PER_PARTICLE := 8.0
const HAPTIC_INTERVAL_MS := 80
const HAPTIC_PULSE_MS := 12
const MIX_RATE := 22050.0
const IDLE_HZ := 122.0
const LOADED_HZ := 108.0
const CUT_HOLD_SECONDS := 0.12

@export var fur_color := Color(0.98, 0.86, 0.66)
## Off when the coat itself sheds its cut locks.
@export var drop_clumps := true

var _particles: GPUParticles3D
var _clipper: Node3D
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _haptics := PulseGate.new(HAPTIC_INTERVAL_MS)
var _phase := 0.0
var _load := 0.0
var _cut_hold := 0.0
var _buzzing := false


## How many fur clumps to drop for a cut that shaved this many texels.
static func particle_count(newly_shaved: int) -> int:
	if newly_shaved <= 0:
		return 0
	return clampi(ceili(newly_shaved / TEXELS_PER_PARTICLE), 1, MAX_PARTICLES_PER_CUT)


func _ready() -> void:
	_particles = _build_particles()
	add_child(_particles)
	_clipper = _build_clipper()
	_clipper.visible = false
	add_child(_clipper)
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = 0.1
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -10.0
	add_child(_player)


func on_stroke_started() -> void:
	_buzzing = true
	_clipper.visible = true
	_player.play()
	_playback = _player.get_stream_playback()


func on_stroke_ended() -> void:
	_buzzing = false
	_clipper.visible = false
	_player.stop()
	_playback = null
	_load = 0.0


func on_moved(world_position: Vector3, world_normal: Vector3) -> void:
	var up := Vector3.UP if absf(world_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	_clipper.look_at_from_position(world_position + world_normal * 0.02, world_position - world_normal, up)


func on_shaved(world_position: Vector3, newly_shaved: int) -> void:
	var count := particle_count(newly_shaved)
	if count == 0:
		return
	_cut_hold = CUT_HOLD_SECONDS
	if drop_clumps:
		_drop_fur(world_position, count)
	if _haptics.allow(Time.get_ticks_msec()):
		Input.vibrate_handheld(HAPTIC_PULSE_MS)


## A shower of fur over an area, for the moment the job completes.
func celebrate(center: Vector3, spread: float) -> void:
	for i in 28:
		var offset := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-0.5, 0.5)) * spread
		_drop_fur(center + offset, 3)


func _process(delta: float) -> void:
	_cut_hold = maxf(0.0, _cut_hold - delta)
	_load = move_toward(_load, 1.0 if _cut_hold > 0.0 else 0.0, delta * 9.0)
	if _buzzing and _playback != null:
		_fill_buzz()


func _drop_fur(world_position: Vector3, count: int) -> void:
	for i in count:
		var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.035
		var velocity := Vector3(randf_range(-0.35, 0.35), randf_range(0.1, 0.7), randf_range(-0.35, 0.35))
		_particles.emit_particle(
			Transform3D(Basis.IDENTITY, world_position + jitter), velocity, Color.WHITE, Color.WHITE,
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
		)


## A two-tone electric buzz that drops in pitch and gets rougher while cutting.
func _fill_buzz() -> void:
	var hz := lerpf(IDLE_HZ, LOADED_HZ, _load)
	var step := hz / MIX_RATE
	var grit := lerpf(0.05, 0.22, _load)
	for i in _playback.get_frames_available():
		_phase = fmod(_phase + step, 1.0)
		var saw := _phase * 2.0 - 1.0
		var second := fmod(_phase * 2.0, 1.0) * 2.0 - 1.0
		var sample := saw * 0.45 + second * 0.2 + randf_range(-1.0, 1.0) * grit
		_playback.push_frame(Vector2(sample, sample) * 0.5)


func _build_particles() -> GPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var clump := QuadMesh.new()
	clump.size = Vector2(0.016, 0.011)
	clump.material = material

	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade

	var process := ParticleProcessMaterial.new()
	process.gravity = Vector3(0, -2.4, 0)
	process.damping_min = 0.6
	process.damping_max = 1.2
	process.angular_velocity_min = -220.0
	process.angular_velocity_max = 220.0
	process.color_ramp = ramp
	# Per-particle colours passed to emit_particle are ignored by the process material,
	# so the clumps take the coat colour from here.
	process.color = fur_color
	process.scale_min = 0.6
	process.scale_max = 1.3

	var particles := GPUParticles3D.new()
	particles.name = "FurClumps"
	particles.draw_pass_1 = clump
	particles.process_material = process
	particles.amount = 320
	particles.lifetime = 1.3
	particles.emitting = false
	particles.one_shot = false
	particles.local_coords = false
	# Clumps fall well outside the emitter's own bounds.
	particles.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))
	return particles


func _build_clipper() -> Node3D:
	var root := Node3D.new()
	root.name = "Clipper"
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.93, 0.36, 0.42)
	body_material.roughness = 0.4
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.075, 0.2, 0.05)
	body_mesh.material = body_material
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	# The clipper's -Z looks at the animal; the handle leans back and up from the blade.
	body.position = Vector3(0, 0.07, 0.07)
	body.rotation_degrees = Vector3(-55, 0, 0)
	root.add_child(body)

	var blade_material := StandardMaterial3D.new()
	blade_material.albedo_color = Color(0.82, 0.84, 0.88)
	blade_material.metallic = 0.8
	blade_material.roughness = 0.3
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.085, 0.03, 0.022)
	blade_mesh.material = blade_material
	var blade := MeshInstance3D.new()
	blade.mesh = blade_mesh
	blade.position = Vector3(0, 0, 0.012)
	root.add_child(blade)
	return root
