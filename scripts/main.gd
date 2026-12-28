extends Node3D


const Build = preload("res://scripts/build.gd")
const World = preload("res://scripts/world.gd")
const Track = preload("res://scripts/track.gd")
const Sound = preload("res://scripts/sound.gd")
const Menu = preload("res://scripts/menu.gd")

var menu: CanvasLayer
var state := "menu"
var clock := 0.0
var countdown := 3.0
var race_time := 0.0
var level := 1
var sfx: Node
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var rivals: Array = []
var cans: Array = []
var speed := 0.0
var health := 100.0
var fuel := 100.0
var shot_wait := 0.0
var over := ""
var won := false

func _ready():
	randomize()
	level = get_tree().root.get_meta("level", 1)
	World.create(self)
	sfx = Sound.new()
	add_child(sfx)
	player = Build.make_car(self, Color(0.25, 0.3, 0.35), Vector3.ZERO)
	add_dust(player)
	var slots := [Vector3(-9, 0, 28), Vector3(9, 0, 34), Vector3(0, 0, 50)]
	for i in slots.size():
		add_rival(slots[i], 0.0, i)
	camera = Camera3D.new()
	camera.near = 0.5
	camera.far = 1500.0
	add_child(camera)
	var z := -200.0
	while z > -Track.LENGTH:
		var x := randf_range(-12, 12)
		add_can(Vector3(x, Track.height(x, z), z))
		z -= 220.0
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 20)
	layer.add_child(hud)
	menu = Menu.new()
	add_child(menu)
	menu.play_pressed.connect(func(): state = "intro")
	if get_tree().root.get_meta("skip_menu", false):
		menu.in_game = true
		menu.visible = false
		state = "intro"

func add_rival(pos: Vector3, yaw: float, i: int):
	var car := Build.make_car(self, Color(0.45, 0.12, 0.08), pos)
	car.rotation.y = yaw
	add_dust(car)
	var boss := level == 3 and i == 0
	if boss:
		for part in car.get_children():
			part.scale *= 1.6
			part.position *= 1.6
	var max_hp := 300.0 if boss else 100.0
	rivals.append({"car": car, "hp": max_hp, "max_hp": max_hp, "speed": 0.0,
		"top": 23.0 + level + i, "lane": (i - 1) * 6.0, "reach": 6.5 if boss else 4.6,
		"power": 2 + level + (3 if boss else 0), "reload": 4.0, "wait": 0.0, "dead": 0.0})

func add_can(pos: Vector3):
	var node := Build.box(self, Vector3(1.2, 1.8, 0.8), pos + Vector3(0, 1.2, 0), Color(0.1, 0.8, 0.2))
	cans.append({"node": node, "wait": 0.0})

func key(a: Key, b: Key = KEY_NONE) -> bool:
	return Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b))

func add_dust(car: Node3D):
	var soft := GradientTexture2D.new()
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.material = m
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.mesh = quad
	p.amount = 80
	p.lifetime = 1.6
	p.local_coords = false
	p.position = Vector3(0, 0.4, 2.2)
	p.direction = Vector3(0, 0.4, 1)
	p.spread = 50.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 5.0
	p.color = Color(0.82, 0.6, 0.4, 0.45)
	car.add_child(p)

# Drive flat, then sit the car on the dunes.
func drive(car: CharacterBody3D, s: float):
	var yaw := car.rotation.y
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	car.velocity = forward * s
	car.move_and_slide()
	var p := car.position
	p.z = clampf(p.z, -Track.LENGTH - 20, 120)
	var w := Track.width(p.z)
	p.x = clampf(p.x, -w, w)
	p.y = Track.height(p.x, p.z)
	car.position = p
	var side := Vector3(-forward.z, 0, forward.x) * 1.2
	var front := p + forward * 2
	var back := p - forward * 2
	car.rotation.x = atan((Track.height(front.x, front.z) - Track.height(back.x, back.z)) / 4.0)
	car.rotation.z = atan((Track.height(p.x + side.x, p.z + side.z) - Track.height(p.x - side.x, p.z - side.z)) / 2.4)
	car.get_node("Dust").emitting = absf(s) > 6.0

func explode(pos: Vector3):
	sfx.fx("boom")
	var blast := Build.box(self, Vector3(5, 5, 5), pos + Vector3(0, 2, 0), Color(1, 0.5, 0.05))
	get_tree().create_timer(0.15).timeout.connect(blast.queue_free)

func set_wrecked(r: Dictionary, wrecked: bool):
	r.car.visible = not wrecked
	r.car.process_mode = Node.PROCESS_MODE_DISABLED if wrecked else Node.PROCESS_MODE_INHERIT

# A wrecked rival loses time, then rejoins at its last gate.
func damage(r: Dictionary, amount: float):
	if r.dead > 0:
		return
	r.hp -= amount
	if r.hp <= 0:
		explode(r.car.position)
		r.dead = 6.0
		r.speed = 0.0
		set_wrecked(r, true)

func respawn(r: Dictionary):
	var z := minf(player.position.z + 60.0, 100.0)
	r.car.position = Vector3(0, Track.height(0, z), z)
	r.car.rotation.y = 0.0
	r.hp = r.max_hp
	set_wrecked(r, false)

func _physics_process(delta):
	sfx.engine.stream_paused = state != "play" or over != ""
	if state != "play":
		opening(delta)
		return
	if key(KEY_R):
		restart(level)
		return
	if won and key(KEY_ENTER):
		restart(level % 3 + 1)
		return
	if over == "":
		if countdown > 0:
			countdown -= delta
		else:
			play(delta)
	sfx.engine.pitch_scale = 0.8 + abs(speed) / 30.0
	var back := player.global_transform.basis.z
	camera.position = camera.position.lerp(player.position + back * 12 + Vector3(0, 6, 0), min(1.0, 6 * delta))
	camera.look_at(player.position + Vector3(0, 1.5, 0))
	show_hud()

func show_hud():
	var note := over
	if countdown > 0:
		note = str(ceili(countdown))
	elif race_time < 2.5:
		note = "RUN FOR THE FORTRESS!"
	hud.text = "Level %d/3   Fortress %d m\nHealth %d   Fuel %d\n%s" % [
		level, maxi(0, int(Track.LENGTH + player.position.z)), ceili(health), int(fuel), note]

func play(delta):
	race_time += delta
	var gas := int(key(KEY_UP, KEY_W)) - int(key(KEY_DOWN, KEY_S))
	var steer := int(key(KEY_LEFT, KEY_A)) - int(key(KEY_RIGHT, KEY_D))
	var boost := key(KEY_SPACE) and gas > 0
	var top := 42.0 if boost else 28.0
	if fuel <= 0:
		gas = 0
	speed = move_toward(speed, gas * (top if gas > 0 else 12.0), (30.0 if gas != 0 else 12.0) * delta)
	player.rotation.y += steer * 1.8 * clamp(speed / 12.0, -1.0, 1.0) * delta
	drive(player, speed)
	if player.get_slide_collision_count() > 0:
		speed = move_toward(speed, 0, 40 * delta)
	fuel = max(0.0, fuel - abs(gas) * (3.0 if boost else 1.1) * delta)

	for can in cans:
		can.wait -= delta
		can.node.visible = can.wait <= 0
		if can.node.visible and Vector2(can.node.position.x - player.position.x, can.node.position.z - player.position.z).length() < 4.0:
			can.wait = 10.0
			fuel = min(100.0, fuel + 30)
			health = min(100.0, health + 8)
			sfx.fx("pickup")

	shot_wait -= delta
	if key(KEY_F) and shot_wait <= 0:
		shoot()

	for r in rivals:
		race(r, delta)

	if health <= 0:
		explode(player.position)
		over = "WRECKED. Press R to try again."
	elif player.position.z <= -Track.LENGTH:
		finish()
	elif fuel <= 0 and abs(speed) < 0.5:
		over = "OUT OF FUEL. Press R to try again."

func finish():
	won = true
	if level < 3:
		over = "YOU REACHED THE FORTRESS. Level %d in %d seconds. Press Enter." % [level, int(race_time)]
	else:
		over = "THE DESERT IS YOURS. Press Enter to play again."

func shoot():
	shot_wait = 0.3
	sfx.fx("shot")
	var forward := -player.global_transform.basis.z
	var flash := Build.box(player, Vector3(0.15, 0.15, 40), Vector3(0, 1.5, -22), Color(1, 0.95, 0.3))
	get_tree().create_timer(0.06).timeout.connect(flash.queue_free)
	for r in rivals:
		var to: Vector3 = r.car.position - player.position
		if r.dead <= 0 and to.length() < 45 and forward.dot(to.normalized()) > 0.97:
			sfx.fx("hit")
			damage(r, 20)
			break

func race(r: Dictionary, delta: float):
	if r.dead > 0:
		r.dead -= delta
		if r.dead <= 0:
			respawn(r)
		return
	var car: CharacterBody3D = r.car
	# Hunt a point just ahead of the player to cut them off.
	var target := player.position + Vector3(r.lane, 0, -12)
	car.rotation.y = rotate_toward(car.rotation.y, atan2(car.position.x - target.x, car.position.z - target.z), 2.2 * delta)
	var behind := car.position.z - player.position.z
	if behind > 130.0:
		respawn(r)
	r.speed = move_toward(r.speed, r.top + clampf(behind * 0.2, -6.0, 8.0), 22.0 * delta)
	drive(car, r.speed)

	var to := player.position - car.position
	r.reload -= delta
	if r.reload <= 0 and to.length() < 35 and (-car.global_transform.basis.z).dot(to.normalized()) > 0.8:
		r.reload = randf_range(2.0, 3.5)
		enemy_shoot(car, r.power)

	r.wait -= delta
	if to.length() < r.reach and r.wait <= 0 and (player.velocity - car.velocity).length() > 8.0:
		r.wait = 1.0
		sfx.fx("hit")
		health -= 5
		speed *= 0.7
		damage(r, 40)

func enemy_shoot(car: CharacterBody3D, power: int):
	var from := car.position + Vector3(0, 1.5, 0)
	var to := player.position + Vector3(0, 1.0, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider != player:
		return
	sfx.fx("enemy")
	if randf() < 0.6:
		health -= power
	else:
		to += Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	var tracer := Build.box(self, Vector3(0.12, 0.12, from.distance_to(to)), (from + to) / 2, Color(1, 0.3, 0.1))
	tracer.look_at(to)
	get_tree().create_timer(0.08).timeout.connect(tracer.queue_free)

func restart(next: int):
	get_tree().root.set_meta("level", next)
	get_tree().root.set_meta("skip_menu", true)
	get_tree().reload_current_scene()

func opening(delta):
	if state == "intro":
		clock += delta
		hud.text = "LEVEL %d" % level + ("  -  BOSS" if level == 3 else "") + "\nPress Enter to skip"
		if clock > 5.0 or (clock > 0.6 and key(KEY_ENTER)):
			state = "play"
	else:
		hud.text = ""
	var t: float = smoothstep(0.0, 5.0, clock)
	var angle: float = player.rotation.y + lerp(PI, 0.0, t)
	var radius: float = lerp(45.0, 12.0, t)
	camera.position = player.position + Vector3(sin(angle) * radius, lerp(25.0, 6.0, t), cos(angle) * radius)
	camera.look_at(player.position + Vector3(0, 1.5, 0))
