extends RefCounted

const Build = preload("res://scripts/build.gd")
const Effects = preload("res://scripts/effects.gd")
const Track = preload("res://scripts/track.gd")

static func create(parent: Node):
	var World = load("res://scripts/world.gd")
	var stone: StandardMaterial3D = World.surface(FastNoiseLite.TYPE_CELLULAR, 0.04, 12.0)
	stone.albedo_color = Color(0.48, 0.26, 0.17)
	var mesh := SphereMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 4
	for i in 320:
		var z := randf_range(-Track.LENGTH, -50.0)
		var w := Track.width(z)
		var x := randf_range(w * 0.45, w) * (1.0 if randf() < 0.5 else -1.0)
		var size := Vector3(randf_range(2, 8), randf_range(2, 9), randf_range(2, 8))
		var rock := StaticBody3D.new()
		rock.position = Vector3(x, Track.height(x, z), z)
		parent.add_child(rock)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.scale = size
		node.rotation.y = randf() * TAU
		node.material_override = stone
		if z < -1060.0 and z > -1390.0:
			node.material_overlay = Effects.shader(Effects.CAUSTIC)
		rock.add_child(node)
		Build.solid(rock, size * 0.7, Vector3.ZERO)
	for i in 60:
		var sunk := MeshInstance3D.new()
		sunk.mesh = mesh
		sunk.scale = Vector3(randf_range(2, 4), 1.3, randf_range(2, 4))
		sunk.position = Vector3(randf_range(-40, 40), -1.2, randf_range(-1340, -1110))
		sunk.material_override = stone
		sunk.material_overlay = Effects.shader(Effects.CAUSTIC)
		parent.add_child(sunk)
	for i in 8:
		var z := -250.0 - i * 290.0
		var x := Track.width(z) * (0.45 if i % 2 == 0 else -0.45)
		var at := Vector3(x, Track.height(x, z), z)
		Build.box(parent, Vector3(2.2, 1.2, 4), at + Vector3(0, 0.5, 0), Color(0.12, 0.08, 0.06))
		Effects.fire(parent, at)
	var end := -Track.LENGTH - 30.0
	var iron := Color(0.2, 0.14, 0.11)
	for side in [-1.0, 1.0]:
		Build.box(parent, Vector3(100, 22, 8), Vector3(side * 62, 9, end), iron)
		Build.box(parent, Vector3(9, 42, 12), Vector3(side * 14, 19, end), iron)
		var fire := Build.box(parent, Vector3(3, 3, 3), Vector3(side * 14, 42, end), Color(1, 0.4, 0.05))
		var glow := StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = Color(1, 0.4, 0.05)
		glow.emission_energy_multiplier = 6.0
		fire.material_override = glow
	Build.box(parent, Vector3(20, 6, 6), Vector3(0, 32, end), iron)
