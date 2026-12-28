extends TestCase

const CENTER := Vector3(0.5, 0, 0.5)


func _mask() -> ShaveMask:
	return ShaveMask.new(TexelMap.bake(MeshFixtures.quad(Vector3.UP), 32))


func test_starts_unshaved() -> void:
	assert_eq(_mask().progress(), 0.0, "nothing shaved")


func test_paint_shaves_inside_radius_only() -> void:
	var mask := _mask()
	var newly := mask.paint(CENTER, 0.2)
	assert_true(newly > 0, "something shaved")
	assert_true(mask.progress() > 0.05 and mask.progress() < 0.2, "about a disc of r=0.2 on a unit quad")
	assert_eq(mask.value_at(0), 255, "far corner untouched")
	assert_eq(mask.value_at(16 * 32 + 16), 0, "centre fully cut")


func test_repainting_same_spot_adds_nothing() -> void:
	var mask := _mask()
	mask.paint(CENTER, 0.2)
	assert_eq(mask.paint(CENTER, 0.2), 0, "idempotent")


func test_soft_edge_never_raises_values() -> void:
	var mask := _mask()
	mask.paint(CENTER, 0.2)
	var before := mask.value_at(16 * 32 + 16)
	mask.paint(Vector3(0.68, 0, 0.5), 0.2)
	assert_true(mask.value_at(16 * 32 + 16) <= before, "only decreases")


func test_edge_of_brush_is_partially_cut() -> void:
	var mask := _mask()
	mask.paint(CENTER, 0.2)
	# Texel (21, 16) sits about 0.17 from the centre: inside the soft rim.
	var rim := mask.value_at(16 * 32 + 21)
	assert_true(rim > 0 and rim < 255, "soft falloff between full cut and untouched")


func test_progress_counts_only_countable_texels() -> void:
	var mask := ShaveMask.new(TexelMap.bake(MeshFixtures.quad(Vector3.UP, 0.5), 16))
	mask.paint(CENTER, 5.0)
	assert_eq(mask.progress(), 1.0, "border padding does not hold progress back")


func test_clear_remaining_completes() -> void:
	var mask := _mask()
	mask.clear_remaining()
	assert_eq(mask.progress(), 1.0, "done")
	assert_eq(mask.value_at(0), 0, "every texel cut")


func test_no_countable_texels_is_complete() -> void:
	assert_eq(ShaveMask.new(TexelMap.bake(MeshFixtures.quad(Vector3.DOWN), 16)).progress(), 1.0, "nothing to do")


func test_texture_matches_map_size() -> void:
	var mask := _mask()
	mask.paint(CENTER, 0.2)
	mask.flush()
	assert_eq(mask.texture.get_width(), 32, "texture width")
	# The headless renderer keeps no texture data, so check the image that gets uploaded.
	assert_eq(mask.to_image().get_pixel(16, 16).r, 0.0, "painted texel in the uploaded image")
	assert_eq(mask.to_image().get_pixel(0, 0).r, 1.0, "untouched texel in the uploaded image")


func test_reset_restores_full_fur() -> void:
	var mask := _mask()
	mask.paint(CENTER, 0.2)
	mask.reset()
	assert_eq(mask.progress(), 0.0, "progress back to zero")
	assert_eq(mask.value_at(16 * 32 + 16), 255, "fur is back")
	assert_true(mask.paint(CENTER, 0.2) > 0, "can be shaved again")
