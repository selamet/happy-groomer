class_name TuftCoat
extends MultiMeshInstance3D
## A coat made of 3D locks of fur planted on a mesh. Locks can be cut short around a point.

const TUFT_SHADER := preload("res://src/grooming/tuft.gdshader")
const CELL_SIZE := 0.08
## Width a cut lock keeps, as a fraction of its full width.
const CUT_WIDTH := 0.6
const STRANDS_PER_TUFT := 4
const RINGS := 8
const SIDES := 3

@export var tuft_count := 5200
@export var tuft_length := 0.075
@export var tuft_width := 0.04
## Length a cut lock keeps, as a fraction of its full length.
@export var cut_ratio := 0.1
@export var planting_seed := 20261228

var _full: Array[Transform3D] = []
## Indices of the locks the latest cut_at call cut.
var last_cut := PackedInt32Array()

var _roots := PackedVector3Array()
var _colors := PackedColorArray()
var _cut := PackedByteArray()
var _remaining := 0
var _grid := {}


## Plants the coat on the first surface of `mesh`. `albedo` colours each lock; null = white.
func build(mesh: ArrayMesh, albedo: Image) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	var colors = arrays[Mesh.ARRAY_COLOR]
	var triangle_count := indices.size() / 3
	var cumulative := PackedFloat32Array()
	cumulative.resize(triangle_count)
	var total := 0.0
	for t in triangle_count:
		var a := verts[indices[t * 3]]
		total += (verts[indices[t * 3 + 1]] - a).cross(verts[indices[t * 3 + 2]] - a).length() * 0.5
		cumulative[t] = total

	var rng := RandomNumberGenerator.new()
	rng.seed = planting_seed
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = tuft_mesh()
	multimesh.instance_count = tuft_count
	var material := ShaderMaterial.new()
	material.shader = TUFT_SHADER
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_full.resize(tuft_count)
	_roots.resize(tuft_count)
	_colors.resize(tuft_count)
	_cut.resize(tuft_count)
	_grid.clear()
	for i in tuft_count:
		var t := cumulative.bsearch(rng.randf() * total)
		t = mini(t, triangle_count - 1)
		var ia := indices[t * 3]
		var ib := indices[t * 3 + 1]
		var ic := indices[t * 3 + 2]
		var u := rng.randf()
		var v := rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var w := 1.0 - u - v
		var root := verts[ia] * w + verts[ib] * u + verts[ic] * v
		var normal := (normals[ia] * w + normals[ib] * u + normals[ic] * v).normalized()
		var factor := 1.0
		if colors != null:
			factor = colors[ia].r * w + colors[ib].r * u + colors[ic].r * v
		var color := Color.WHITE
		if albedo != null and uvs != null:
			var uv: Vector2 = uvs[ia] * w + uvs[ib] * u + uvs[ic] * v
			color = albedo.get_pixel(
				clampi(int(uv.x * albedo.get_width()), 0, albedo.get_width() - 1),
				clampi(int(uv.y * albedo.get_height()), 0, albedo.get_height() - 1)
			)
		var tone := rng.randf_range(0.86, 1.08)
		_colors[i] = Color(color.r * tone, color.g * tone, color.b * tone)
		multimesh.set_instance_color(i, _colors[i])

		# Lean each lock a little off the normal and spin it, so the coat is not combed flat.
		var lean := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.28
		var up := (normal + lean).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		var basis := Basis(side, up, side.cross(up)).rotated(up, rng.randf() * TAU)
		var length := tuft_length * factor * rng.randf_range(0.8, 1.15)
		var width := tuft_width * lerpf(0.55, 1.0, factor)
		_full[i] = Transform3D(basis.scaled_local(Vector3(width, length, width)), root)
		_roots[i] = root
		var cell := _cell_of(root)
		if not _grid.has(cell):
			_grid[cell] = PackedInt32Array()
		_grid[cell].append(i)
	reset()


## Cuts the locks rooted within `radius` of a point in local space. Returns how many were
## newly cut.
func cut_at(local_position: Vector3, radius: float) -> int:
	var newly := 0
	last_cut.clear()
	var low := _cell_of(local_position - Vector3.ONE * radius)
	var high := _cell_of(local_position + Vector3.ONE * radius)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				var cell := Vector3i(x, y, z)
				if not _grid.has(cell):
					continue
				for i in _grid[cell]:
					if _cut[i] == 0 and _roots[i].distance_to(local_position) <= radius:
						_set_cut(i)
						last_cut.append(i)
						newly += 1
	return newly


func cut_all() -> void:
	for i in _cut.size():
		if _cut[i] == 0:
			_set_cut(i)


## Grows every lock back.
func reset() -> void:
	for i in _full.size():
		_cut[i] = 0
		multimesh.set_instance_transform(i, _full[i])
	_remaining = _full.size()


func remaining() -> int:
	return _remaining


## Current transform of a lock, in local space (shortened once it is cut).
func tuft_transform(index: int) -> Transform3D:
	var full := _full[index]
	if _cut[index] == 0:
		return full
	return Transform3D(full.basis.scaled_local(Vector3(CUT_WIDTH, cut_ratio, CUT_WIDTH)), full.origin)


## Transform of a lock at full length, in local space.
func full_transform(index: int) -> Transform3D:
	return _full[index]


func color_of(index: int) -> Color:
	return _colors[index]


func root_of(index: int) -> Vector3:
	return _roots[index]


func _set_cut(index: int) -> void:
	_cut[index] = 1
	_remaining -= 1
	multimesh.set_instance_transform(index, tuft_transform(index))


func _cell_of(point: Vector3) -> Vector3i:
	return Vector3i((point / CELL_SIZE).floor())


## One lock: a few tapered strands that spiral up from the root. Fits a unit box, y up.
static func tuft_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for strand in STRANDS_PER_TUFT:
		var phase := TAU * strand / STRANDS_PER_TUFT
		var first := verts.size()
		# No two strands of a lock are alike: each has its own height, coil and lean.
		var height: float = [1.0, 0.72, 0.88, 0.6][strand % 4]
		var turns: float = [1.15, 1.7, 0.85, 1.4][strand % 4]
		var lean := Vector3(cos(phase * 1.7 + 0.6), 0, sin(phase * 1.7 + 0.6)) * 0.3
		for ring in RINGS:
			var t := float(ring) / (RINGS - 1)
			var angle := phase + t * TAU * turns
			# A loose curl: it coils around its own axis while drifting away from the root.
			var coil := lerpf(0.1, 0.26, sin(t * PI))
			var centre := lean * t + Vector3(cos(angle) * coil, t * height, sin(angle) * coil)
			var thickness := lerpf(0.085, 0.03, t)
			for s in SIDES:
				var around := TAU * s / SIDES
				var out := Vector3(cos(around), 0, sin(around))
				verts.append(centre + out * thickness)
				normals.append(out)
				uvs.append(Vector2(float(s) / SIDES, t))
		for ring in RINGS - 1:
			for s in SIDES:
				var a := first + ring * SIDES + s
				var b := first + ring * SIDES + (s + 1) % SIDES
				var c := a + SIDES
				var d := b + SIDES
				indices.append_array([a, c, b, b, c, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
