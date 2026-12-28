extends TestCase


func test_first_hit_returns_itself() -> void:
	var s := StrokeSampler.new(0.05)
	var pts := s.add_hit(Vector3(1, 0, 0))
	assert_eq(pts.size(), 1, "single point")
	assert_eq(pts[0], Vector3(1, 0, 0), "the hit itself")


func test_fast_swipe_is_filled() -> void:
	var s := StrokeSampler.new(0.05)
	s.add_hit(Vector3.ZERO)
	var pts := s.add_hit(Vector3(0.5, 0, 0))
	assert_eq(pts.size(), 10, "0.5 / 0.05")
	assert_near(pts[pts.size() - 1].x, 0.5, 0.0001, "ends at the hit")
	assert_true(pts[0].distance_to(Vector3.ZERO) <= 0.0501, "starts next to the previous hit")
	for i in range(1, pts.size()):
		assert_true(pts[i].distance_to(pts[i - 1]) <= 0.0501, "no gaps")


func test_slow_move_returns_single_point() -> void:
	var s := StrokeSampler.new(0.05)
	s.add_hit(Vector3.ZERO)
	assert_eq(s.add_hit(Vector3(0.01, 0, 0)).size(), 1, "short step needs no filling")


func test_break_prevents_bridging() -> void:
	var s := StrokeSampler.new(0.05)
	s.add_hit(Vector3.ZERO)
	s.break_stroke()
	assert_eq(s.add_hit(Vector3(0.5, 0, 0)).size(), 1, "no line across the gap")


func test_stroke_continues_from_latest_hit() -> void:
	var s := StrokeSampler.new(0.05)
	s.add_hit(Vector3.ZERO)
	s.add_hit(Vector3(0.5, 0, 0))
	var pts := s.add_hit(Vector3(0.5, 0, 0.1))
	assert_eq(pts.size(), 2, "measured from the previous hit, not the stroke start")
