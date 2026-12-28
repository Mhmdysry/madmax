extends RefCounted

static var materials := {}

static func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		materials[color] = m
	return materials[color]

static func box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material(color)
	node.position = pos
	parent.add_child(node)
	return node

static func solid(body: Node, size: Vector3, pos: Vector3):
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = pos
	body.add_child(shape)

static func make_car(parent: Node, color: Color, pos: Vector3) -> CharacterBody3D:
	var car := CharacterBody3D.new()
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	car.position = pos
	parent.add_child(car)
	solid(car, Vector3(2.4, 1.4, 4.2), Vector3(0, 0.9, 0))
	var enemy := color.r > color.b
	var path := "res://models/suv.glb" if enemy else "res://models/truck.glb"
	if ResourceLoader.exists(path):
		add_model(car, path, enemy)
	else:
		add_boxes(car, color)
	return car

static func add_model(car: Node, path: String, enemy: bool):
	var model: Node3D = load(path).instantiate()
	model.rotation.y = PI
	model.scale = Vector3.ONE * 1.5
	car.add_child(model)
	if enemy:
		var tint := StandardMaterial3D.new()
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.albedo_color = Color(0.7, 0.05, 0.0, 0.45)
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = tint

static func add_boxes(car: Node, color: Color):
	box(car, Vector3(2.2, 0.8, 4), Vector3(0, 0.9, 0), color)
	box(car, Vector3(1.9, 0.8, 1.5), Vector3(0, 1.7, 0.4), color.darkened(0.3))
	box(car, Vector3(2.6, 0.3, 0.4), Vector3(0, 0.8, -2.2), Color(0.6, 0.6, 0.6))
	for x in [-1.2, 1.2]:
		for z in [-1.4, 1.4]:
			box(car, Vector3(0.5, 1, 1), Vector3(x, 0.5, z), Color(0.08, 0.08, 0.08))
