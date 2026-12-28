extends TestCase

const CAT_PATH := "res://assets/models/proto_cat.glb"


var _root: Node


## The Body node of a fresh cat instance; the instance is freed with the test case.
func _body() -> MeshInstance3D:
	var scene: PackedScene = load(CAT_PATH)
	if scene == null:
		return null
	_root = scene.instantiate()
	return _root.find_child("Body") as MeshInstance3D


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_root):
		_root.free()


func test_cat_mesh_is_usable() -> void:
	var body := _body()
	assert_true(body != null, "Body object exists")
	if body == null:
		return
	var arrays := body.mesh.surface_get_arrays(0)
	assert_true(arrays[Mesh.ARRAY_TEX_UV] != null, "has UVs")
	assert_true(arrays[Mesh.ARRAY_NORMAL] != null, "has normals")
	assert_true(arrays[Mesh.ARRAY_COLOR] != null, "has the fur length factor in vertex colours")
	var triangles: int = arrays[Mesh.ARRAY_INDEX].size() / 3
	assert_true(triangles > 500 and triangles < 4000, "triangle budget (got %d)" % triangles)


func test_cat_is_about_one_unit_long_and_stands_on_the_origin() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	var box := body.mesh.get_aabb()
	assert_true(box.size.x > 0.8 and box.size.x < 1.3, "length along x (got %f)" % box.size.x)
	assert_near(box.position.y, 0.0, 0.03, "feet at the origin")
	assert_eq(body.position, Vector3.ZERO, "the object itself is not offset")


func test_cat_has_face_details() -> void:
	var scene: PackedScene = load(CAT_PATH)
	if scene == null:
		assert_true(false, "cat scene loads")
		return
	_root = scene.instantiate()
	for part in ["Eye_L", "Eye_R", "Nose"]:
		assert_true(_root.find_child(part) != null, "%s exists" % part)


func test_cat_uvs_do_not_overlap() -> void:
	var body := _body()
	if body == null:
		assert_true(false, "Body object exists")
		return
	var map := TexelMap.bake(body.mesh, 128)
	assert_true(map.texel_index.size() > 128 * 128 * 0.35, "unwrap uses the texture (got %d texels)" % map.texel_index.size())
	var overlaps := TexelMap.overlap_count(body.mesh, 128)
	assert_true(overlaps < 128 * 128 * 0.02, "under 2%% of texels claimed by two distant places (got %d)" % overlaps)
