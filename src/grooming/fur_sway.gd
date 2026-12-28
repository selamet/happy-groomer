class_name FurSway
extends RefCounted
## Makes fur lag behind the body's turning and swing back when it stops.
##
## Feed it the body's angular velocity every frame; `value` is the springy version of it
## that the fur shader bends the locks by.

const STIFFNESS := 120.0
const DAMPING := 8.0
const MAX_SWAY := 6.0
const MAX_STEP := 1.0 / 120.0

var value := Vector3.ZERO

var _velocity := Vector3.ZERO


func step(angular_velocity: Vector3, delta: float) -> Vector3:
	var target := angular_velocity.limit_length(MAX_SWAY)
	var remaining := minf(delta, 0.25)
	while remaining > 0.0:
		var dt := minf(remaining, MAX_STEP)
		_velocity += ((target - value) * STIFFNESS - _velocity * DAMPING) * dt
		value += _velocity * dt
		remaining -= dt
	if value.length() > MAX_SWAY:
		value = value.limit_length(MAX_SWAY)
		_velocity = Vector3.ZERO
	return value
