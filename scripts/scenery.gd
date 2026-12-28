extends RefCounted

const Build = preload("res://scripts/build.gd")
const Track = preload("res://scripts/track.gd")
const GREEN := Color(0.2, 0.42, 0.18)
const RUST := Color(0.42, 0.2, 0.1)

static func create(parent: Node):
	for i in 70:
		var p := spot()
		Build.box(parent, Vector3(0.6, 3.5, 0.6), p + Vector3(0, 1.75, 0), GREEN)
		Build.box(parent, Vector3(1.8, 0.4, 0.4), p + Vector3(0, 1.8, 0), GREEN)
		Build.box(parent, Vector3(0.4, 1.3, 0.4), p + Vector3(0.75, 2.4, 0), GREEN)
	for i in 20:
		var wreck := StaticBody3D.new()
		wreck.position = spot()
		wreck.rotation.y = randf() * TAU
		parent.add_child(wreck)
		Build.box(wreck, Vector3(2.2, 0.9, 4), Vector3(0, 0.45, 0), RUST)
		var roof := Build.box(wreck, Vector3(1.9, 0.7, 1.6), Vector3(0, 1.2, 0.3), RUST.darkened(0.3))
		roof.rotation.z = 0.25
		Build.solid(wreck, Vector3(2.2, 1.4, 4), Vector3(0, 0.7, 0))
static func spot() -> Vector3:
	var p := Vector3.ZERO
	while Track.near(p, 6) or p == Vector3.ZERO:
		p = Vector3(randf_range(-280, 280), 0, randf_range(-280, 280))
	return p
