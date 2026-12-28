extends RefCounted

const Build = preload("res://scripts/build.gd")
const COUNT := 24
const WIDTH := 24.0

static func point(i: int) -> Vector3:
	var a := TAU * posmod(i, COUNT) / COUNT
	var r := 195.0 + 35.0 * sin(3.0 * a) + 20.0 * cos(2.0 * a)
	return Vector3(cos(a) * r, 0, sin(a) * r)

static func heading(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)

static func near(p: Vector3, margin: float) -> bool:
	for i in COUNT:
		var closest := Geometry3D.get_closest_point_to_segment(p, point(i), point(i + 1))
		if closest.distance_to(p) < WIDTH / 2 + margin:
			return true
	return false

static func create(parent: Node):
	for i in COUNT:
		var a := point(i)
		var b := point(i + 1)
		var road := Build.box(parent, Vector3(WIDTH, 0.04, a.distance_to(b) + 6), (a + b) / 2 + Vector3(0, 0.05 + 0.01 * (i % 2), 0), Color(0.42, 0.3, 0.2))
		road.rotation.y = heading(a, b)
		var side := (b - a).normalized().cross(Vector3.UP) * (WIDTH / 2 + 1)
		for s in [-1.0, 1.0]:
			Build.box(parent, Vector3(0.6, 2, 0.6), a + side * s + Vector3(0, 1, 0), Color(0.85, 0.82, 0.75))
	var yaw := heading(point(0), point(1))
	var across := Basis(Vector3.UP, yaw)
	for x in 12:
		for z in 2:
			var tile := Color.WHITE if (x + z) % 2 == 0 else Color(0.05, 0.05, 0.05)
			var square := Build.box(parent, Vector3(2, 0.05, 2), point(0) + across * Vector3(x * 2 - 11, 0.09, z * 2 - 1), tile)
			square.rotation.y = yaw
