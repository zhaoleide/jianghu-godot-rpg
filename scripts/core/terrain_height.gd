class_name TerrainHeight
extends RefCounted

## Deterministic shared heightfield for Xuanbo Town plaza and rolling emerald hills.
## Keeps Xuanbo plaza completely flat (Y = 0) and gently slopes the South Gate road.


static func get_height(x: float, z: float) -> float:
	var ad_x: float = absf(x)
	var ad_z: float = absf(z)
	var plaza_dist: float = maxf(ad_x, ad_z)
	# Completely flat Xuanbo Town plaza inside walls (radius 30m)
	if plaza_dist <= 30.0:
		return 0.0

	var town_blend: float = _smoothstep(30.0, 42.0, plaza_dist)

	# Keep the dirt/stone road corridor leading out of South Gate gentle and smooth
	var road_curve: float = sin((z - 28.0) * 0.08) * 1.6
	var road_dist: float = absf(x - road_curve)
	var road_len: float = _smoothstep(28.0, 34.0, z) * (1.0 - _smoothstep(74.0, 88.0, z))
	var road_flatten: float = (1.0 - _smoothstep(3.2, 8.5, road_dist)) * road_len

	# Rolling Korean-wuxia emerald meadow hills
	var h: float = 0.0
	h += sin(x * 0.068 + 0.5) * cos(z * 0.056 - 0.3) * 2.15
	h += sin(x * 0.125 - z * 0.095) * 0.95
	h += cos((x + z) * 0.042) * 0.85

	# Bias hills slightly upward south of town so the vista frames Xuanbo nicely
	if z > 36.0:
		h += _smoothstep(36.0, 86.0, z) * 1.35

	# Keep monster grinding zones walkable and scenic
	h *= (1.0 - road_flatten * 0.82) * town_blend

	# Gentle perimeter mountain ring framing the horizon (r > 76m)
	var rad: float = sqrt(x * x + z * z)
	if rad > 76.0:
		var ridge: float = _smoothstep(76.0, 112.0, rad)
		var peak_noise: float = 0.72 + 0.28 * sin(atan2(z, x) * 7.0 + rad * 0.05)
		h += ridge * ridge * 18.0 * peak_noise

	return maxf(h, -0.4)


static func get_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.4
	var hl: float = get_height(x - eps, z)
	var hr: float = get_height(x + eps, z)
	var hd: float = get_height(x, z - eps)
	var hu: float = get_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
