class_name TexelMap
extends RefCounted
## Knows where every texel of a mesh's UV layout sits on the mesh surface.
##
## Brushes are defined in 3D (a sphere around the touched point). This map answers
## "which texels lie inside that sphere", so painting never breaks at UV seams.

## Texels facing further down than this (normal.y) cannot be reached and do not count.
const UNREACHABLE_NORMAL_Y := -0.5
const CELL_SIZE := 0.05
## Two triangles writing the same texel from further apart than this overlap in UV space.
const OVERLAP_DISTANCE := 0.1

var size: int
## For each covered texel: y * size + x.
var texel_index: PackedInt32Array = []
## Mesh-local position of each covered texel.
var positions: PackedVector3Array = []
## 1 if the texel counts toward progress.
var countable: PackedByteArray = []

var _grid: Dictionary = {}


static func bake(mesh: ArrayMesh, map_size: int, surface: int = 0) -> TexelMap:
	var map := TexelMap.new()
	map.size = map_size
	var arrays := mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices := _indices_of(arrays)

	var texel_count := map_size * map_size
	var dense_pos := PackedVector3Array()
	dense_pos.resize(texel_count)
	# 0 = empty, 1 = covered and reachable, 2 = covered but unreachable, 3 = border padding
	var state := PackedByteArray()
	state.resize(texel_count)

	for t in range(0, indices.size(), 3):
		var ia := indices[t]
		var ib := indices[t + 1]
		var ic := indices[t + 2]
		_rasterize(
			map_size, dense_pos, state,
			uvs[ia] * map_size, uvs[ib] * map_size, uvs[ic] * map_size,
			verts[ia], verts[ib], verts[ic],
			normals[ia].y, normals[ib].y, normals[ic].y,
			PackedByteArray()
		)

	_pad_border(map_size, dense_pos, state)

	for i in texel_count:
		if state[i] == 0:
			continue
		map.texel_index.append(i)
		map.positions.append(dense_pos[i])
		map.countable.append(1 if state[i] == 1 else 0)
	map._build_grid()
	return map


## Number of texels claimed by two places on the mesh more than OVERLAP_DISTANCE apart.
## A usable unwrap has (almost) none: painting one place must not paint another.
static func overlap_count(mesh: ArrayMesh, map_size: int, surface: int = 0) -> int:
	var arrays := mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices := _indices_of(arrays)
	var dense_pos := PackedVector3Array()
	dense_pos.resize(map_size * map_size)
	var state := PackedByteArray()
	state.resize(map_size * map_size)
	var overlap := PackedByteArray()
	overlap.resize(map_size * map_size)
	for t in range(0, indices.size(), 3):
		var ia := indices[t]
		var ib := indices[t + 1]
		var ic := indices[t + 2]
		_rasterize(
			map_size, dense_pos, state,
			uvs[ia] * map_size, uvs[ib] * map_size, uvs[ic] * map_size,
			verts[ia], verts[ib], verts[ic],
			0.0, 0.0, 0.0,
			overlap
		)
	return overlap.count(1)


static func _indices_of(arrays: Array) -> PackedInt32Array:
	var indices: PackedInt32Array = []
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		indices.resize(count)
		for i in count:
			indices[i] = i
	return indices


## Indices (into texel_index / positions / countable) of texels within radius of center.
func query_sphere(center: Vector3, radius: float) -> PackedInt32Array:
	var result := PackedInt32Array()
	var lo := _cell_of(center - Vector3(radius, radius, radius))
	var hi := _cell_of(center + Vector3(radius, radius, radius))
	var r2 := radius * radius
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			for cz in range(lo.z, hi.z + 1):
				var bucket: PackedInt32Array = _grid.get(Vector3i(cx, cy, cz), PackedInt32Array())
				for i in bucket:
					if positions[i].distance_squared_to(center) <= r2:
						result.append(i)
	return result


func _build_grid() -> void:
	for i in positions.size():
		var cell := _cell_of(positions[i])
		if not _grid.has(cell):
			_grid[cell] = PackedInt32Array()
		_grid[cell].append(i)


func _cell_of(p: Vector3) -> Vector3i:
	return Vector3i((p / CELL_SIZE).floor())


static func _rasterize(
	map_size: int, dense_pos: PackedVector3Array, state: PackedByteArray,
	a: Vector2, b: Vector2, c: Vector2,
	pa: Vector3, pb: Vector3, pc: Vector3,
	nya: float, nyb: float, nyc: float,
	overlap: PackedByteArray
) -> void:
	var area := (b - a).cross(c - a)
	if is_zero_approx(area):
		return
	var min_x := clampi(floori(minf(a.x, minf(b.x, c.x))), 0, map_size - 1)
	var max_x := clampi(ceili(maxf(a.x, maxf(b.x, c.x))), 0, map_size - 1)
	var min_y := clampi(floori(minf(a.y, minf(b.y, c.y))), 0, map_size - 1)
	var max_y := clampi(ceili(maxf(a.y, maxf(b.y, c.y))), 0, map_size - 1)
	const EPS := -0.0001
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var wa := (b - p).cross(c - p) / area
			var wb := (c - p).cross(a - p) / area
			var wc := 1.0 - wa - wb
			if wa < EPS or wb < EPS or wc < EPS:
				continue
			var i := y * map_size + x
			var pos := pa * wa + pb * wb + pc * wc
			if not overlap.is_empty() and state[i] != 0 and dense_pos[i].distance_to(pos) > OVERLAP_DISTANCE:
				overlap[i] = 1
			dense_pos[i] = pos
			var ny := nya * wa + nyb * wb + nyc * wc
			state[i] = 2 if ny < UNREACHABLE_NORMAL_Y else 1


## Gives empty texels next to a covered one that neighbour's position, so linear texture
## filtering at UV island edges reads painted values instead of untouched ones.
static func _pad_border(map_size: int, dense_pos: PackedVector3Array, state: PackedByteArray) -> void:
	var additions := {}
	for y in map_size:
		for x in map_size:
			var i := y * map_size + x
			if state[i] != 0:
				continue
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + offset.x
				var ny := y + offset.y
				if nx < 0 or ny < 0 or nx >= map_size or ny >= map_size:
					continue
				var n := ny * map_size + nx
				if state[n] == 1 or state[n] == 2:
					additions[i] = dense_pos[n]
					break
	for i: int in additions:
		dense_pos[i] = additions[i]
		state[i] = 3
