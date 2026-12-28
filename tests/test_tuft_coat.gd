extends TestCase

var _coat: TuftCoat


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_coat):
		_coat.free()


## A coat of 400 tufts on a unit quad that faces up.
func _quad_coat() -> TuftCoat:
	_coat = TuftCoat.new()
	_coat.tuft_count = 400
	_coat.build(MeshFixtures.quad(Vector3.UP), null)
	return _coat


func test_tufts_are_planted_on_the_surface() -> void:
	var coat := _quad_coat()
	assert_eq(coat.multimesh.instance_count, 400, "one instance per tuft")
	assert_eq(coat.remaining(), 400, "all tufts start uncut")
	var inside := true
	for i in 400:
		var root := coat.root_of(i)
		if root.x < 0.0 or root.x > 1.0 or root.z < 0.0 or root.z > 1.0 or absf(root.y) > 0.0001:
			inside = false
	assert_true(inside, "every tuft root lies on the quad")
	var up := coat.tuft_transform(0).basis.y.normalized()
	assert_true(up.dot(Vector3.UP) > 0.8, "tufts grow along the surface normal")


func test_cutting_only_affects_tufts_inside_the_brush() -> void:
	var coat := _quad_coat()
	var center := Vector3(0.5, 0, 0.5)
	var expected := 0
	for i in 400:
		if coat.root_of(i).distance_to(center) <= 0.2:
			expected += 1
	assert_true(expected > 10, "fixture has tufts under the brush (got %d)" % expected)
	assert_eq(coat.cut_at(center, 0.2), expected, "cuts exactly the tufts under the brush")
	assert_eq(coat.remaining(), 400 - expected, "remaining count drops")
	assert_eq(coat.cut_at(center, 0.2), 0, "cutting the same place again cuts nothing new")


func test_cut_tufts_become_short() -> void:
	var coat := _quad_coat()
	var before := coat.tuft_transform(0).basis.y.length()
	coat.cut_at(coat.root_of(0), 0.01)
	var after := coat.tuft_transform(0).basis.y.length()
	assert_near(after, before * coat.cut_ratio, 0.0001, "a cut tuft keeps only the trimmed length")


func test_cut_all_and_reset() -> void:
	var coat := _quad_coat()
	coat.cut_all()
	assert_eq(coat.remaining(), 0, "cut_all cuts everything")
	coat.reset()
	assert_eq(coat.remaining(), 400, "reset grows the coat back")


func test_same_seed_plants_the_same_coat() -> void:
	var first := _quad_coat().root_of(7)
	_coat.free()
	assert_eq(_quad_coat().root_of(7), first, "planting is deterministic")
