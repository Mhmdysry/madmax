extends RefCounted

const Build = preload("res://scripts/build.gd")

static func create(parent: Node, half: float, camps: Array):
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.6, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.65, 0.55)
	env.fog_enabled = true
	env.fog_light_color = Color(0.9, 0.6, 0.4)
	env.fog_density = 0.004
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 40, 0)
	parent.add_child(sun)
	Build.box(parent, Vector3(half * 2, 1, half * 2), Vector3(0, -0.5, 0), Color(0.76, 0.5, 0.27))
	for i in 180:
		var pos := Vector3(randf_range(-290, 290), 0, randf_range(-290, 290))
		var near_camp := camps.any(func(c): return c.distance_to(pos) < 30)
		if pos.length() < 45 or near_camp:
			continue
		var size := Vector3(randf_range(2, 7), randf_range(1, 6), randf_range(2, 7))
		var rock := StaticBody3D.new()
		rock.position = pos
		parent.add_child(rock)
		Build.box(rock, size, Vector3(0, size.y / 2, 0), Color(0.5, 0.3, 0.2))
		Build.solid(rock, size, Vector3(0, size.y / 2, 0))
