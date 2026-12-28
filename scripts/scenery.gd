extends RefCounted

const Build = preload("res://scripts/build.gd")
const GREEN := Color(0.2, 0.42, 0.18)
const RUST := Color(0.42, 0.2, 0.1)

static func create(parent: Node, camps: Array):
	for i in 70:
		var p := spot(camps)
		Build.box(parent, Vector3(0.6, 3.5, 0.6), p + Vector3(0, 1.75, 0), GREEN)
		Build.box(parent, Vector3(1.8, 0.4, 0.4), p + Vector3(0, 1.8, 0), GREEN)
		Build.box(parent, Vector3(0.4, 1.3, 0.4), p + Vector3(0.75, 2.4, 0), GREEN)
	for i in 20:
		var wreck := StaticBody3D.new()
		wreck.position = spot(camps)
		wreck.rotation.y = randf() * TAU
		parent.add_child(wreck)
		Build.box(wreck, Vector3(2.2, 0.9, 4), Vector3(0, 0.45, 0), RUST)
		var roof := Build.box(wreck, Vector3(1.9, 0.7, 1.6), Vector3(0, 1.2, 0.3), RUST.darkened(0.3))
		roof.rotation.z = 0.25
		Build.solid(wreck, Vector3(2.2, 1.4, 4), Vector3(0, 0.7, 0))
	for camp in camps:
		var tent := Build.box(parent, Vector3(6, 6, 7), camp + Vector3(-14, 0, -8), Color(0.3, 0.25, 0.18))
		tent.rotation.z = PI / 4
		for i in 6:
			Build.box(parent, Vector3(1, 1.5, 1), camp + Vector3(12 + (i % 3) * 1.5, 0.75, -6 + int(i / 3.0) * 1.5), RUST)

static func spot(camps: Array) -> Vector3:
	var p := Vector3.ZERO
	while p.length() < 30 or camps.any(func(c): return c.distance_to(p) < 30):
		p = Vector3(randf_range(-280, 280), 0, randf_range(-280, 280))
	return p
