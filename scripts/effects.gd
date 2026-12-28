extends RefCounted

const Build = preload("res://scripts/build.gd")
const WATER := -0.4
const RIM := "render_mode unshaded, blend_add;
void fragment() { ALBEDO = vec3(1.0, 0.55, 0.2) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 1.5; }"
const FLAG := "render_mode cull_disabled;
uniform vec3 tint : source_color;
void vertex() { VERTEX.x += sin(VERTEX.z * 4.0 - TIME * 9.0) * 0.2 * (VERTEX.z + 0.9) / 1.8; }
void fragment() { ALBEDO = tint; BACKLIGHT = tint * 1.5; ROUGHNESS = 0.9; }"
const MIRROR := "render_mode unshaded, cull_disabled;
uniform sampler2D mirror : source_color, repeat_disable;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 ripple = vec2(sin(w.x * 1.3 + TIME * 2.0), cos(w.z * 1.7 + TIME * 1.6)) * 0.006;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.03, 0.12, 0.12), texture(mirror, vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + ripple).rgb, 0.4 + 0.6 * f);
	ALPHA = 0.55 + 0.4 * f;
}"
const CAUSTIC := "render_mode unshaded, blend_add, depth_draw_never;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (w.y > -0.4 || w.z > -1060.0 || w.z < -1390.0) discard;
	vec2 p = w.xz * 1.4;
	float a = sin(p.x + sin(p.y * 1.3 + TIME * 1.7)) + sin(p.y + sin(p.x * 1.1 - TIME * 1.3));
	ALBEDO = vec3(0.6, 0.9, 0.8) * pow(1.0 - abs(a) * 0.5, 8.0);
}"

static func shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\n" + code
	return m

static func noise_tex(frequency: float, low: Color, high: Color, from := 0.0, to := 1.0, type := FastNoiseLite.TYPE_SIMPLEX) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.frequency = frequency
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([from, to])
	ramp.colors = PackedColorArray([low, high])
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.color_ramp = ramp
	return tex

# Spikes, a ram bar and a flag. One noise drives both colour and roughness: chrome against rust.
static func dress(car: Node3D, tint: Color):
	var metal := StandardMaterial3D.new()
	metal.metallic = 0.9
	metal.albedo_texture = noise_tex(0.02, Color(0.3, 0.11, 0.04), Color(0.85, 0.87, 0.9), 0.45, 0.55)
	metal.roughness_texture = noise_tex(0.02, Color.WHITE, Color(0.12, 0.12, 0.12), 0.45, 0.55)
	metal.uv1_triplanar = true
	var rim := shader(RIM)
	var parts: Array[MeshInstance3D] = [Build.box(car, Vector3(3.0, 0.4, 0.3), Vector3(0, 0.8, -2.5), Color.GRAY)]
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.18
	cone.height = 0.9
	var spots := []
	for x in [-1.2, -0.4, 0.4, 1.2]:
		spots.append([Vector3(x, 0.8, -3.0), Vector3(-PI / 2, 0, 0)])
	for side in [-1.0, 1.0]:
		for z in [-0.8, 0.8]:
			spots.append([Vector3(side * 1.5, 0.9, z), Vector3(0, 0, -side * PI / 2)])
	for spot in spots:
		var spike := MeshInstance3D.new()
		spike.mesh = cone
		spike.position = spot[0]
		spike.rotation = spot[1]
		car.add_child(spike)
		parts.append(spike)
	for part in parts:
		part.material_override = metal
		part.material_overlay = rim
	Build.box(car, Vector3(0.08, 2.4, 0.08), Vector3(0, 2.6, 1.6), Color(0.1, 0.1, 0.1))
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.8, 1.0)
	plane.orientation = PlaneMesh.FACE_X
	plane.subdivide_width = 16
	var flag := MeshInstance3D.new()
	flag.mesh = plane
	flag.position = Vector3(0, 3.3, 2.5)
	var cloth := shader(FLAG)
	cloth.set_shader_parameter("tint", tint)
	flag.material_override = cloth
	car.add_child(flag)

static func puff(parent: Node, color: Color, additive: bool) -> CPUParticles3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	var soft := GradientTexture2D.new()
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = soft
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.material = m
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = 80
	p.lifetime = 1.4
	p.local_coords = false
	p.spread = 35.0
	p.gravity = Vector3(0, 1, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.0
	parent.add_child(p)
	return p

# Colours above 1 are what make the glow pass bloom.
static func fire(parent: Node, pos: Vector3, seconds := 0.0):
	var p := puff(parent, Color(5.0, 1.5, 0.2, 0.7), true)
	p.position = pos + Vector3(0, 1, 0)
	p.direction = Vector3.UP
	p.gravity = Vector3(0, 4, 0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.1)
	light.light_energy = 5.0
	light.omni_range = 14.0
	p.add_child(light)
	if seconds > 0:
		parent.get_tree().create_timer(seconds).timeout.connect(p.queue_free)

# Planar reflection: a second camera mirrored under the water.
class Water extends Node3D:
	var material: ShaderMaterial
	var view := SubViewport.new()
	var eye := Camera3D.new()

	func _ready():
		add_child(view)
		view.add_child(eye)
		eye.cull_mask = 1
		eye.far = 700.0
		var plane := PlaneMesh.new()
		plane.size = Vector2(340, 330)
		var node := MeshInstance3D.new()
		node.mesh = plane
		node.layers = 2
		node.position = Vector3(0, WATER, -1225)
		material.set_shader_parameter("mirror", view.get_texture())
		node.material_override = material
		add_child(node)

	func _process(_delta):
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var close := absf(cam.global_position.z + 1225.0) < 500.0
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if close else SubViewport.UPDATE_DISABLED
		view.size = get_window().size / 2
		var p := cam.global_position
		p.y = 2.0 * WATER - p.y
		var f := -cam.global_basis.z
		var u := cam.global_basis.y
		f.y = -f.y
		u.y = -u.y
		eye.look_at_from_position(p, p + f, u)
		eye.fov = cam.fov
