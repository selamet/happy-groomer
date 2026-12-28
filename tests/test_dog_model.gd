extends TestCase

const DOG_PATH := "res://assets/models/poodle.glb"

var _root: Node


## The Body node of a fresh dog instance; the instance is freed with the test case.
func _body() -> MeshInstance3D:
	var scene: PackedScene = load(DOG_PATH)
	if scene == null:
		return null
	_root = scene.instantiate()
	return _root.find_child("Body") as MeshInstance3D


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_root):
		_root.free()


func test_dog_mesh_is_usable() -> void:
	var body := _body()
	assert_true(body != null, "Body object exists")
	if body == null:
		return
	var arrays := body.mesh.surface_get_arrays(0)
	assert_true(arrays[Mesh.ARRAY_TEX_UV] != null, "has UVs")
	assert_true(arrays[Mesh.ARRAY_NORMAL] != null, "has normals")
	assert_true(arrays[Mesh.ARRAY_COLOR] != null, "has the fur length factor in vertex colours")
	var triangles: int = arrays[Mesh.ARRAY_INDEX].size() / 3
	assert_true(triangles > 2000 and triangles < 14000, "triangle budget (got %d)" % triangles)


func test_dog_stands_on_the_origin_facing_plus_x() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	var box := body.mesh.get_aabb()
	assert_true(box.size.x > 0.8 and box.size.x < 1.3, "length along x (got %f)" % box.size.x)
	assert_near(box.position.y, 0.0, 0.03, "feet at the origin")
	assert_eq(body.position, Vector3.ZERO, "the object itself is not offset")
	# The head is the tallest part: the highest vertices must sit toward +x.
	var verts: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top_x := 0.0
	var count := 0
	for v in verts:
		if v.y > box.end.y - 0.08:
			top_x += v.x
			count += 1
	assert_true(top_x / maxi(count, 1) > 0.1, "head toward +x (got %f)" % (top_x / maxi(count, 1)))


func test_dog_has_a_coat_texture() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	var material := body.mesh.surface_get_material(0) as BaseMaterial3D
	assert_true(material != null and material.albedo_texture != null, "trimmed-coat texture is embedded")


func test_dog_uvs_do_not_overlap() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	var map := TexelMap.bake(body.mesh, 128)
	assert_true(map.texel_index.size() > 128 * 128 * 0.3, "unwrap uses the texture (got %d texels)" % map.texel_index.size())
	var overlaps := TexelMap.overlap_count(body.mesh, 128)
	assert_true(overlaps < 128 * 128 * 0.02, "under 2%% of texels claimed by two distant places (got %d)" % overlaps)


func test_dog_is_one_connected_piece() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	assert_eq(_piece_count(body.mesh), 1, "no stray geometry floating beside the dog")


## Number of geometrically connected pieces, treating vertices that share a position as one.
func _piece_count(mesh: ArrayMesh) -> int:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parent := PackedInt32Array()
	parent.resize(verts.size())
	var welded := {}
	for i in verts.size():
		var key := Vector3i((verts[i] * 10000.0).round())
		if welded.has(key):
			parent[i] = welded[key]
		else:
			welded[key] = i
			parent[i] = i
	for t in range(0, indices.size(), 3):
		var a := _root_of(parent, indices[t])
		for k in [1, 2]:
			var b := _root_of(parent, indices[t + k])
			if a != b:
				parent[b] = a
	var roots := {}
	for i in verts.size():
		roots[_root_of(parent, i)] = true
	return roots.size()


func _root_of(parent: PackedInt32Array, index: int) -> int:
	while parent[index] != index:
		parent[index] = parent[parent[index]]
		index = parent[index]
	return index
