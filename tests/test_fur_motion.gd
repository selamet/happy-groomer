extends TestCase

var _node: Node


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_node):
		_node.free()


func test_sway_is_zero_at_rest() -> void:
	var sway := FurSway.new()
	for i in 30:
		sway.step(Vector3.ZERO, 1.0 / 60.0)
	assert_near(sway.value.length(), 0.0, 0.0001, "no motion, no sway")


func test_sway_follows_a_turn_then_settles() -> void:
	var sway := FurSway.new()
	for i in 20:
		sway.step(Vector3(0, 3, 0), 1.0 / 60.0)
	assert_true(sway.value.y > 0.5, "fur lags behind while the body turns (got %f)" % sway.value.y)
	var swung_back := false
	for i in 240:
		sway.step(Vector3.ZERO, 1.0 / 60.0)
		if sway.value.y < -0.01:
			swung_back = true
	assert_true(swung_back, "fur swings past rest after the body stops")
	assert_near(sway.value.length(), 0.0, 0.02, "and settles")


func test_sway_survives_a_long_frame() -> void:
	var sway := FurSway.new()
	sway.step(Vector3(0, 50, 0), 2.0)
	assert_true(sway.value.length() <= FurSway.MAX_SWAY + 0.0001, "a hitch cannot fling the fur")


func test_cut_reports_which_locks_were_cut() -> void:
	var coat := TuftCoat.new()
	_node = coat
	coat.tuft_count = 300
	coat.build(MeshFixtures.quad(Vector3.UP), null)
	var count := coat.cut_at(Vector3(0.5, 0, 0.5), 0.2)
	assert_eq(coat.last_cut.size(), count, "last_cut lists the newly cut locks")
	coat.cut_at(Vector3(0.5, 0, 0.5), 0.2)
	assert_eq(coat.last_cut.size(), 0, "and is empty when nothing new was cut")


func test_flying_locks_fall_and_expire() -> void:
	var flying := FlyingTufts.new()
	_node = flying
	flying.build()
	flying.launch(Transform3D(Basis(), Vector3(0, 1, 0)), Color.WHITE, Vector3(0.2, 0.5, 0))
	flying.launch(Transform3D(Basis(), Vector3(0, 1, 0)), Color.WHITE, Vector3(-0.2, 0.5, 0))
	assert_eq(flying.active_count(), 2, "launched locks are flying")
	for i in 30:
		flying.advance(1.0 / 60.0)
	assert_true(flying.position_of(0).y < 1.0, "gravity pulls a lock down")
	for i in 600:
		flying.advance(1.0 / 60.0)
	assert_eq(flying.active_count(), 0, "locks disappear after their lifetime")


func test_flying_locks_rest_on_the_floor() -> void:
	var flying := FlyingTufts.new()
	_node = flying
	flying.floor_height = 0.0
	flying.build()
	flying.launch(Transform3D(Basis(), Vector3(0, 0.3, 0)), Color.WHITE, Vector3.ZERO)
	for i in 120:
		flying.advance(1.0 / 60.0)
	assert_true(flying.position_of(0).y >= -0.0001, "a lock never sinks through the table")


func test_flying_pool_reuses_the_oldest_lock() -> void:
	var flying := FlyingTufts.new()
	_node = flying
	flying.capacity = 4
	flying.build()
	for i in 6:
		flying.launch(Transform3D(Basis(), Vector3(i, 1, 0)), Color.WHITE, Vector3.ZERO)
	assert_eq(flying.active_count(), 4, "never more than the pool holds")
