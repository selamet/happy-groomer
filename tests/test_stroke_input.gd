extends TestCase

var _input: StrokeInput


func _make() -> StrokeInput:
	_input = StrokeInput.new()
	return _input


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_input):
		_input.free()


func test_mode_from_start_point() -> void:
	var s := _make()
	assert_eq(s.decide_mode(true), StrokeInput.Mode.SHAVE, "on body")
	assert_eq(s.decide_mode(false), StrokeInput.Mode.ROTATE, "off body")


func test_second_finger_is_ignored() -> void:
	var s := _make()
	assert_true(s.accepts_touch(0), "first finger starts")
	s.begin_gesture(0, true)
	assert_true(s.accepts_touch(0), "owning finger keeps control")
	assert_true(not s.accepts_touch(1), "second finger ignored")
	s.end_gesture(1)
	assert_true(not s.accepts_touch(1), "lifting the second finger does not end the gesture")
	s.end_gesture(0)
	assert_true(s.accepts_touch(1), "free again")


func test_gesture_mode_is_tracked() -> void:
	var s := _make()
	assert_eq(s.mode, StrokeInput.Mode.NONE, "idle")
	s.begin_gesture(0, false)
	assert_eq(s.mode, StrokeInput.Mode.ROTATE, "started off the body")
	s.end_gesture(0)
	assert_eq(s.mode, StrokeInput.Mode.NONE, "idle again")


func test_pitch_is_clamped() -> void:
	var s := _make()
	s.pitch_limit = 25.0
	assert_eq(s.rotated(Vector3(0, 10, 0), Vector2(0, 1000)).x, 25.0, "pitch stops at the limit")
	assert_eq(s.rotated(Vector3(0, 10, 0), Vector2(0, -1000)).x, -25.0, "and at the lower limit")
	assert_near(s.rotated(Vector3(0, 10, 0), Vector2(100, 0)).y, 10.0 + 100 * s.rotate_speed, 0.001, "yaw is free")


func test_cancel_ends_a_running_stroke() -> void:
	var s := _make()
	var ended := [0]
	s.stroke_ended.connect(func() -> void: ended[0] += 1)
	s.setup(null, null, null)
	s.begin_gesture(0, true)
	s.cancel()
	assert_eq(s.mode, StrokeInput.Mode.NONE, "gesture is over")
	assert_eq(ended[0], 1, "listeners are told, so the buzz can stop")
	s.cancel()
	assert_eq(ended[0], 1, "cancelling with nothing running does nothing")
