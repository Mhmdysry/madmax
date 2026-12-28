extends RefCounted

const LENGTH := 2600.0

# Half-width of the drivable ground: open desert with two canyons.
static func width(z: float) -> float:
	var canyon := 0.0
	for c in [Vector2(500, 900), Vector2(1500, 2000)]:
		canyon = maxf(canyon, smoothstep(c.x - 120, c.x, -z) * (1.0 - smoothstep(c.y, c.y + 120, -z)))
	return lerpf(110.0, 22.0, canyon)

static func height(x: float, z: float) -> float:
	var dunes := sin(x * 0.045 + sin(z * 0.013) * 2.0) * sin(z * 0.031) * 3.0 + sin((x + z) * 0.018) * 2.0
	var calm := smoothstep(22.0, 70.0, width(z))
	var wall := smoothstep(0.0, 14.0, absf(x) - width(z) - 2.0)
	var lake := smoothstep(1060.0, 1100.0, -z) * (1.0 - smoothstep(1350.0, 1390.0, -z))
	return lerpf(dunes * (0.15 + 0.85 * calm), -1.2, lake) + wall * (1.0 - calm) * 38.0
