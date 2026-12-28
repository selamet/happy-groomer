class_name StrokeSampler
extends RefCounted
## Turns sparse touch hits into evenly spaced brush points, so a fast swipe cuts a
## continuous band instead of separate dots.

var _spacing: float
var _has_previous := false
var _previous := Vector3.ZERO


## spacing: maximum distance between two emitted brush points.
func _init(spacing: float) -> void:
	_spacing = spacing


## Brush points to paint for this hit: the hit itself at the start of a stroke,
## otherwise points from the previous hit (exclusive) to this one (inclusive).
func add_hit(position: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	if _has_previous:
		var steps := maxi(1, ceili(_previous.distance_to(position) / _spacing - 0.0001))
		for i in range(1, steps + 1):
			points.append(_previous.lerp(position, float(i) / float(steps)))
	else:
		points.append(position)
	_previous = position
	_has_previous = true
	return points


## The next hit starts a new stroke. Call when the finger lifts or leaves the animal.
func break_stroke() -> void:
	_has_previous = false
