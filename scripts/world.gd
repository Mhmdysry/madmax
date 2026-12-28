extends RefCounted

const Track = preload("res://scripts/track.gd")
const Effects = preload("res://scripts/effects.gd")
const Scenery = preload("res://scripts/scenery.gd")

static func create(parent: Node):
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.25, 0.35, 0.55)
	sky.sky_horizon_color = Color(0.95, 0.62, 0.35)
	sky.ground_horizon_color = sky.sky_horizon_color
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.05
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 3.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.9, 0.65, 0.45)
	env.volumetric_fog_length = 200.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.58, 0.38)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.2
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 40, 0)
	sun.light_color = Color(1.0, 0.86, 0.65)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.light_angular_distance = 1.5
	sun.directional_shadow_max_distance = 250.0
	parent.add_child(sun)
	var sand := surface(FastNoiseLite.TYPE_SIMPLEX, 0.03, 2.0)
	sand.vertex_color_use_as_albedo = true
	var z := 200.0
	while z > -Track.LENGTH - 300:
		chunk(parent, z, sand)
		z -= 200.0
	for middle in [-700.0, -1750.0]:
		var dust := FogVolume.new()
		dust.size = Vector3(90, 30, 450)
		dust.position = Vector3(0, 10, middle)
		var fog := FogMaterial.new()
		fog.density = 0.03
		fog.albedo = Color(0.85, 0.55, 0.35)
		fog.edge_fade = 0.4
		dust.material = fog
		parent.add_child(dust)
	var water := Effects.Water.new()
	water.material = Effects.shader(Effects.MIRROR)
	parent.add_child(water)
	Scenery.create(parent)

static func surface(type: int, frequency: float, bump: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.frequency = frequency
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = bump
	var m := StandardMaterial3D.new()
	var cracked := type == FastNoiseLite.TYPE_CELLULAR
	m.albedo_texture = Effects.noise_tex(frequency, Color(0.25, 0.2, 0.18) if cracked else Color(0.72, 0.7, 0.68), Color.WHITE, 0.0, 0.25 if cracked else 1.0, type)
	m.normal_enabled = true
	m.normal_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.12
	m.roughness = 0.95
	return m

static func chunk(parent: Node, top: float, material: Material):
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	const NX := 86
	for j in 51:
		for i in NX:
			var x := i * 4.0 - 170.0
			var z := top - j * 4.0
			var h := Track.height(x, z)
			var n := Vector3(h - Track.height(x + 1, z), 1, h - Track.height(x, z + 1)).normalized()
			verts.append(Vector3(x, h, z))
			normals.append(n)
			colors.append(Color(0.45, 0.22, 0.13).lerp(Color(0.8, 0.53, 0.28), smoothstep(0.6, 0.93, n.y)))
			if i < NX - 1 and j < 50:
				var a := j * NX + i
				index.append_array([a, a + NX, a + NX + 1, a, a + NX + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	if top > -1390.0 and top - 200.0 < -1060.0:
		node.material_overlay = Effects.shader(Effects.CAUSTIC)
	parent.add_child(node)
