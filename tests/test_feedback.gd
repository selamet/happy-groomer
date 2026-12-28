extends TestCase


func test_pulse_gate_allows_first_pulse() -> void:
	assert_true(PulseGate.new(80).allow(1000), "first pulse goes through")


func test_pulse_gate_blocks_pulses_closer_than_interval() -> void:
	var gate := PulseGate.new(80)
	gate.allow(1000)
	assert_true(not gate.allow(1079), "79 ms later is too soon")
	assert_true(gate.allow(1080), "80 ms later is fine")


func test_no_particles_when_nothing_was_cut() -> void:
	assert_eq(ClipperFeedback.particle_count(0), 0, "no fur, no clumps")


func test_particles_scale_with_cut_and_are_capped() -> void:
	assert_true(ClipperFeedback.particle_count(5) >= 1, "a small cut still drops something")
	assert_true(ClipperFeedback.particle_count(40) > ClipperFeedback.particle_count(5), "more fur, more clumps")
	assert_eq(ClipperFeedback.particle_count(100000), ClipperFeedback.MAX_PARTICLES_PER_CUT, "capped")


func test_level_completes_at_95_percent() -> void:
	assert_true(not LevelRules.is_complete(0.949), "not yet")
	assert_true(LevelRules.is_complete(0.95), "auto-finish threshold")
