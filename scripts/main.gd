extends Node3D

const HALF := 300.0
const CAMPS := [Vector3(150, 0, -150), Vector3(-180, 0, -60), Vector3(60, 0, 190)]

const Build = preload("res://scripts/build.gd")
const World = preload("res://scripts/world.gd")

const Sound = preload("res://scripts/sound.gd")
const Scenery = preload("res://scripts/scenery.gd")

const Menu = preload("res://scripts/menu.gd")

var menu: CanvasLayer
var state := "menu"
var clock := 0.0
var level := 1
var sfx: Node
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var enemies: Array = []
var cans: Array = []
var speed := 0.0
var health := 100.0
var fuel := 100.0
var shot_wait := 0.0
var over := ""

func _ready():
	randomize()
	level = get_tree().root.get_meta("level", 1)
	World.create(self, HALF, CAMPS)
	Scenery.create(self, CAMPS)
	sfx = Sound.new()
	add_child(sfx)
	player = Build.make_car(self, Color(0.25, 0.3, 0.35), Vector3.ZERO)
	camera = Camera3D.new()
	camera.far = 600.0
	add_child(camera)
	camera.position = Vector3(0, 6, 12)
	for camp in CAMPS:
		Build.box(self, Vector3(1, 25, 1), camp + Vector3(0, 12, 0), Color(0.8, 0.05, 0.05))
		for i in (2 if level == 1 else 3):
			var car = Build.make_car(self, Color(0.45, 0.12, 0.08), camp + Vector3(i * 8 - 8, 0, 8))
			enemies.append({"car": car, "hp": 100.0, "wait": 0.0, "reload": 2.0, "home": car.position, "reach": 4.6, "power": 2 + level, "speed": 16.0 + level})
	if level == 3:
		add_boss()
	for i in 35:
		add_can(Vector3(randf_range(-270, 270), 0, randf_range(-270, 270)))
	add_can(Vector3(0, 0, -30))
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

func add_can(pos: Vector3):
	cans.append(Build.box(self, Vector3(1.2, 1.8, 0.8), pos + Vector3(0, 1.2, 0), Color(0.1, 0.8, 0.2)))

func key(a: Key, b: Key = KEY_NONE) -> bool:
	return Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b))

func drive(car: CharacterBody3D, s: float):
	car.velocity = -car.global_transform.basis.z * s
	car.move_and_slide()
	car.position.x = clamp(car.position.x, -HALF + 3, HALF - 3)
	car.position.z = clamp(car.position.z, -HALF + 3, HALF - 3)
	car.position.y = 0

func damage(e: Dictionary, amount: float):
	e.hp -= amount
	if e.hp <= 0:
		add_can(e.car.position)
		sfx.fx("boom")
		var blast := Build.box(self, Vector3(5, 5, 5), e.car.position + Vector3(0, 2, 0), Color(1, 0.5, 0.05))
		get_tree().create_timer(0.15).timeout.connect(blast.queue_free)
		e.car.queue_free()
		enemies.erase(e)

func _physics_process(delta):
	sfx.engine.stream_paused = state != "play" or over != ""
	if state != "play":
		opening(delta)
		return
	if key(KEY_R):
		restart(level)
		return
	if over.begins_with("LEVEL") or over.begins_with("THE"):
		if key(KEY_ENTER):
			restart(level % 3 + 1)
			return
	if over == "":
		play(delta)
	sfx.engine.pitch_scale = 0.8 + abs(speed) / 30.0
	var back := player.global_transform.basis.z
	camera.position = camera.position.lerp(player.position + back * 12 + Vector3(0, 6, 0), min(1.0, 6 * delta))
	camera.look_at(player.position + Vector3(0, 1.5, 0))
	var nearest := ""
	var best := INF
	for camp in CAMPS:
		var alive := enemies.any(func(e): return e.home.distance_to(camp) < 20)
		var d: float = player.position.distance_to(camp)
		if alive and d < best:
			best = d
			var local := player.to_local(camp)
			var side := "ahead" if local.z < 0 else "behind"
			if abs(local.x) > abs(local.z):
				side = "right" if local.x > 0 else "left"
			nearest = "Nearest gang: %d m, %s" % [int(d), side]
	hud.text = "Level %d/3   " % level + "Health %d   Fuel %d   Enemies %d\n%s\n%s" % [int(health), int(fuel), enemies.size(), nearest, over]

func play(delta):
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

	for can in cans.duplicate():
		if Vector2(can.position.x - player.position.x, can.position.z - player.position.z).length() < 3.5:
			fuel = min(100.0, fuel + 30)
			cans.erase(can)
			sfx.fx("pickup")
			can.queue_free()

	shot_wait -= delta
	if key(KEY_F) and shot_wait <= 0:
		shot_wait = 0.3
		sfx.fx("shot")
		var forward := -player.global_transform.basis.z
		var flash := Build.box(player, Vector3(0.15, 0.15, 40), Vector3(0, 1.5, -22), Color(1, 0.95, 0.3))
		get_tree().create_timer(0.06).timeout.connect(flash.queue_free)
		for e in enemies.duplicate():
			var to: Vector3 = e.car.position - player.position
			if to.length() < 45 and forward.dot(to.normalized()) > 0.97:
				sfx.fx("hit")
				damage(e, 20)
				break

	for e in enemies.duplicate():
		var car: CharacterBody3D = e.car
		var chasing: bool = car.position.distance_to(player.position) < 80
		var to: Vector3 = (player.position if chasing else e.home) - car.position
		if chasing or to.length() > 5:
			car.rotation.y = rotate_toward(car.rotation.y, atan2(-to.x, -to.z), 1.4 * delta)
			drive(car, e.speed if chasing else 8.0)
		e.reload -= delta
		if chasing and e.reload <= 0 and car.position.distance_to(player.position) < 35:
			e.reload = randf_range(1.5, 2.5)
			enemy_shoot(car, e.power)
		e.wait -= delta
		if car.position.distance_to(player.position) < e.reach and e.wait <= 0:
			e.wait = 1.0
			sfx.fx("hit")
			if abs(speed) > 18:
				health -= 4
				speed *= 0.5
				damage(e, 50)
			else:
				health -= 10

	if health <= 0:
		over = "WRECKED. Press R to try again."
	elif enemies.is_empty():
		over = "LEVEL %d CLEAR. Press Enter." % level if level < 3 else "THE DESERT IS YOURS. Press Enter to play again."
	elif fuel <= 0 and abs(speed) < 0.5:
		over = "OUT OF FUEL. Press R to try again."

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

func add_boss():
	var car := Build.make_car(self, Color(0.45, 0.12, 0.08), CAMPS[0] + Vector3(0, 0, -12))
	for part in car.get_children():
		part.scale *= 1.8
		part.position *= 1.8
	enemies.append({"car": car, "hp": 500.0, "wait": 0.0, "reload": 2.0, "home": car.position, "reach": 8.0, "power": 8, "speed": 15.0})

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
	var angle: float = lerp(PI, 0.0, t)
	var radius: float = lerp(45.0, 12.0, t)
	camera.position = player.position + Vector3(sin(angle) * radius, lerp(25.0, 6.0, t), cos(angle) * radius)
	camera.look_at(player.position + Vector3(0, 1.5, 0))
