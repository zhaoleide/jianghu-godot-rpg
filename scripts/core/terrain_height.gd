class_name TerrainHeight
extends RefCounted

## Deterministic shared heightfield supporting all 3 Phase 3C regions:
## - "xuanbo": 4x expanded Xuanbo (390m x 390m), flat town plaza, 4 cardinal roads, eastern creek bed
## - "liuzheng": Righteous mountain fortress plateau with emerald ridges & canyon creek
## - "sanxie": Evil crimson canyon fortress with jagged red-rock slopes

static var current_map_id: String = "xuanbo"


static func get_height(x: float, z: float) -> float:
	var ad_x: float = absf(x)
	var ad_z: float = absf(z)
	var plaza_dist: float = maxf(ad_x, ad_z)
	var plaza_r: float = 30.0 if current_map_id == "xuanbo" else 27.0
	if plaza_dist <= plaza_r:
		return 0.0

	var town_blend: float = _smoothstep(plaza_r, plaza_r + 12.0, plaza_dist)

	# Keep all 4 cardinal roads (S/N/E/W) gentle and walkable
	var s_road: float = (1.0 - _smoothstep(3.4, 8.8, absf(x - sin((z - 28.0) * 0.06) * 1.8))) * _smoothstep(26.0, 34.0, z)
	var n_road: float = (1.0 - _smoothstep(3.4, 8.8, absf(x))) * _smoothstep(26.0, 34.0, -z)
	var ew_road: float = (1.0 - _smoothstep(3.4, 8.8, absf(z))) * _smoothstep(26.0, 34.0, ad_x)
	var road_flatten: float = maxf(maxf(s_road, n_road), ew_road)

	var h: float = 0.0
	if current_map_id == "liuzheng":
		h += sin(x * 0.055 + 1.2) * cos(z * 0.050 - 0.5) * 3.1
		h += cos((x - z) * 0.036) * 1.4
		h += _smoothstep(38.0, 125.0, plaza_dist) * 2.8
	elif current_map_id == "sanxie":
		h += sin(x * 0.064 - 0.8) * cos(z * 0.062 + 0.9) * 3.4
		h += absf(sin((x + z) * 0.032)) * 2.2
		h += _smoothstep(36.0, 125.0, plaza_dist) * 2.2
	else:
		# Xuanbo 4x rolling emerald meadow hills
		h += sin(x * 0.052 + 0.5) * cos(z * 0.048 - 0.3) * 2.4
		h += sin(x * 0.105 - z * 0.085) * 0.95
		h += cos((x + z) * 0.038) * 0.90
		if z > 36.0:
			h += _smoothstep(36.0, 120.0, z) * 1.6

	h *= (1.0 - road_flatten * 0.82) * town_blend

	# Eastern sparkling mountain creek bed in Xuanbo & Liuzheng (x ≈ 48, bridge at z ≈ 0)
	if current_map_id == "xuanbo" or current_map_id == "liuzheng":
		var river_x: float = 48.0 + sin(z * 0.045) * 6.0
		var d_river: float = absf(x - river_x)
		if d_river < 8.5 and absf(z) > 4.2:
			var dip: float = (1.0 - _smoothstep(2.8, 8.5, d_river)) * _smoothstep(4.2, 8.0, absf(z))
			h -= dip * 1.45

	# Scenic perimeter mountain ring framing the expanded horizon (r > 148m)
	var rad: float = sqrt(x * x + z * z)
	var rim_start: float = 148.0 if current_map_id == "xuanbo" else 128.0
	if rad > rim_start:
		var ridge: float = _smoothstep(rim_start, rim_start + 46.0, rad)
		var peak_noise: float = 0.72 + 0.28 * sin(atan2(z, x) * 9.0 + rad * 0.04)
		h += ridge * ridge * 26.0 * peak_noise

	return maxf(h, -1.5)


static func get_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.45
	var hl: float = get_height(x - eps, z)
	var hr: float = get_height(x + eps, z)
	var hd: float = get_height(x, z - eps)
	var hu: float = get_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
