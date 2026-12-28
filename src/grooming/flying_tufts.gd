class_name FlyingTufts
extends MultiMeshInstance3D
## Locks of fur that have been cut off: they fly, tumble, land and fade away.
## Works in world space; add it outside any rotating parent or leave top_level on.

const GRAVITY := 3.2
const DRAG := 1.6
const LIFETIME := 2.6
const FADE := 0.4

@export var capacity := 320
## World height of the surface the locks land on.
@export var floor_height := -1000.0

var _transforms: Array[Transform3D] = []
var _velocities := PackedVector3Array()
var _spins := PackedVector3Array()
var _ages := PackedFloat32Array()
var _next := 0


func build() -> void:
	top_level = true
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = TuftCoat.tuft_mesh()
	multimesh.instance_count = capacity
	var material := ShaderMaterial.new()
	material.shader = TuftCoat.TUFT_SHADER
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
	_transforms.resize(capacity)
	_velocities.resize(capacity)
	_spins.resize(capacity)
	_ages.resize(capacity)
	for i in capacity:
		_ages[i] = LIFETIME + 1.0
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


## Sends one lock flying. When the pool is full the oldest lock is reused.
func launch(world_transform: Transform3D, color: Color, velocity: Vector3) -> void:
	var i := _next
	_next = (_next + 1) % capacity
	_transforms[i] = world_transform
	_velocities[i] = velocity
	_spins[i] = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_ages[i] = 0.0
	multimesh.set_instance_color(i, color)
	multimesh.set_instance_transform(i, world_transform)


func advance(delta: float) -> void:
	for i in capacity:
		if _ages[i] >= LIFETIME:
			continue
		_ages[i] += delta
		if _ages[i] >= LIFETIME:
			multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		var velocity := _velocities[i]
		velocity.y -= GRAVITY * delta
		velocity -= velocity * minf(DRAG * delta, 1.0)
		var transform := _transforms[i]
		transform.origin += velocity * delta
		if transform.origin.y <= floor_height:
			# Landed: stay where it fell.
			transform.origin.y = floor_height
			velocity = Vector3.ZERO
			_spins[i] = Vector3.ZERO
		elif _spins[i] != Vector3.ZERO:
			transform.basis = Basis(_spins[i].normalized(), _spins[i].length() * delta) * transform.basis
		_velocities[i] = velocity
		_transforms[i] = transform
		var fade := clampf((LIFETIME - _ages[i]) / FADE, 0.0, 1.0)
		multimesh.set_instance_transform(i, Transform3D(transform.basis.scaled_local(Vector3.ONE * fade), transform.origin))


func active_count() -> int:
	var count := 0
	for age in _ages:
		if age < LIFETIME:
			count += 1
	return count


func position_of(index: int) -> Vector3:
	return _transforms[index].origin


func _process(delta: float) -> void:
	advance(delta)
