extends TestCase


func test_full_quad_covers_every_texel() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP), 16)
	assert_eq(m.texel_index.size(), 256, "all texels covered")


func test_position_matches_uv() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP), 16)
	var i := m.texel_index.find(8 * 16 + 8)
	assert_true(i >= 0, "texel (8, 8) is covered")
	assert_near(m.positions[i].x, 8.5 / 16.0, 0.04, "x from u")
	assert_near(m.positions[i].z, 8.5 / 16.0, 0.04, "z from v")


func test_query_sphere_returns_only_nearby() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP), 32)
	var hits := m.query_sphere(Vector3(0.5, 0, 0.5), 0.1)
	assert_true(hits.size() > 0, "found some")
	for i in hits:
		assert_true(m.positions[i].distance_to(Vector3(0.5, 0, 0.5)) <= 0.1, "inside radius")


func test_query_sphere_finds_every_texel_in_radius() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP), 32)
	var center := Vector3(0.5, 0, 0.5)
	var expected := 0
	for p in m.positions:
		if p.distance_to(center) <= 0.1:
			expected += 1
	assert_eq(m.query_sphere(center, 0.1).size(), expected, "matches brute force")


func test_downward_faces_not_countable() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.DOWN), 16)
	assert_eq(m.countable.count(1), 0, "belly excluded from progress")


func test_upward_faces_are_countable() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP), 16)
	assert_eq(m.countable.count(1), 256, "top counts toward progress")


func test_half_covered_uv_leaves_rest_uncovered() -> void:
	var m := TexelMap.bake(MeshFixtures.quad(Vector3.UP, 0.5), 16)
	assert_true(m.texel_index.size() >= 64, "the used quarter is covered")
	assert_true(m.texel_index.size() <= 81, "only the used quarter plus a one-texel border")
	assert_eq(m.countable.count(1), 64, "border texels do not count toward progress")


func test_overlap_count_is_zero_for_a_clean_unwrap() -> void:
	assert_eq(TexelMap.overlap_count(MeshFixtures.quad(Vector3.UP), 16), 0, "one quad, no overlap")


func test_overlap_count_finds_shared_uvs() -> void:
	assert_eq(TexelMap.overlap_count(MeshFixtures.stacked_quads_sharing_uvs(), 16), 256, "every texel claimed twice")
