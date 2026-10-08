class_name Util
extends RefCounted


## Rotate a horizontal unit vector toward another by a smoothing factor (safe for opposite vectors).
static func turn_toward(from: Vector3, to: Vector3, k: float) -> Vector3:
	var a := atan2(from.x, from.z)
	var b := atan2(to.x, to.z)
	var r := lerp_angle(a, b, clampf(k, 0.0, 1.0))
	return Vector3(sin(r), 0, cos(r))
