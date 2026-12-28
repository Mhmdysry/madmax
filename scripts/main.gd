extends Node3D

const HALF := 300.0
const LAPS := 3

const Build = preload("res://scripts/build.gd")
const World = preload("res://scripts/world.gd")
const Track = preload("res://scripts/track.gd")
const Sound = preload("res://scripts/sound.gd")
const Scenery = preload("res://scripts/scenery.gd")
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
var marker: Node3D
var rivals: Array = []
var cans: Array = []
var passed := 0
var speed := 0.0
var health := 100.0
var fuel := 100.0
var shot_wait := 0.0
var over := ""
var won := false

func _ready():
	randomize()
	level = get_tree().root.get_meta("level", 1)
	World.create(self, HALF)
	Track.create(self)
	Scenery.create(self)
	sfx = Sound.new()
	add_child(sfx)
	var yaw := Track.heading(Track.point(0), Track.point(1))
	var grid := Basis(Vector3.UP, yaw)
	player = Build.make_car(self, Color(0.25, 0.3, 0.35), Track.point(0) + grid * Vector3(-3, 0, 8))
	player.rotation.y = yaw
	var slots := [Vector3(3, 0, 8), Vector3(-3, 0, 16), Vector3(3, 0, 16)]
	for i in slots.size():
		add_rival(Track.point(0) + grid * slots[i], yaw, i)
	camera = Camera3D.new()
	camera.near = 0.5
	camera.far = 600.0
	add_child(camera)
	marker = Node3D.new()
	add_child(marker)
	for x in [-1.0, 1.0]:
		Build.box(marker, Vector3(0.8, 14, 0.8), Vector3(x * Track.WIDTH / 2, 7, 0), Color(0.1, 0.8, 0.9))
	Build.box(marker, Vector3(Track.WIDTH, 0.8, 0.8), Vector3(0, 14, 0), Color(0.1, 0.8, 0.9))
	move_marker()
	for i in range(2, Track.COUNT, 3):
		add_can(Track.point(i))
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
	var boss := level == 3 and i == 0
	if boss:
		for part in car.get_children():
			part.scale *= 1.6
			part.position *= 1.6
	var max_hp := 300.0 if boss else 100.0
	rivals.append({"car": car, "hp": max_hp, "max_hp": max_hp, "passed": 0, "speed": 0.0,
		"top": 23.0 + level + i, "lane": (i - 1) * 6.0, "reach": 6.5 if boss else 4.6,
		"power": 2 + level + (3 if boss else 0), "reload": 4.0, "wait": 0.0, "dead": 0.0})

func add_can(pos: Vector3):
	var node := Build.box(self, Vector3(1.2, 1.8, 0.8), pos + Vector3(0, 1.2, 0), Color(0.1, 0.8, 0.2))
	cans.append({"node": node, "wait": 0.0})

func key(a: Key, b: Key = KEY_NONE) -> bool:
	return Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b))

func drive(car: CharacterBody3D, s: float):
	car.velocity = -car.global_transform.basis.z * s
	car.move_and_slide()
	car.position.x = clamp(car.position.x, -HALF + 3, HALF - 3)
	car.position.z = clamp(car.position.z, -HALF + 3, HALF - 3)
	car.position.y = 0

# Gates passed count in order, so shortcuts don't count. Gate 0 is the start line.
func advance(car: Node3D, gates: int) -> int:
	if car.position.distance_to(Track.point(gates + 1)) < Track.WIDTH:
		return gates + 1
	return gates

func progress(car: Node3D, gates: int) -> float:
	return gates + 1.0 - car.position.distance_to(Track.point(gates + 1)) / 100.0

func place() -> int:
	var mine := progress(player, passed)
	return 1 + rivals.filter(func(r): return progress(r.car, r.passed) > mine).size()

func move_marker():
	marker.position = Track.point(passed + 1)
	marker.rotation.y = Track.heading(Track.point(passed), Track.point(passed + 1))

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
	var at := Track.point(r.passed)
	r.car.position = at
	r.car.rotation.y = Track.heading(at, Track.point(r.passed + 1))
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
	var local := player.to_local(Track.point(passed + 1))
	var side := "ahead" if local.z < 0 else "behind you"
	if abs(local.x) > abs(local.z):
		side = "right" if local.x > 0 else "left"
	var note := over
	if countdown > 0:
		note = str(ceili(countdown))
	elif race_time < 1.5:
		note = "GO!"
	var lap := clampi(int(passed / float(Track.COUNT)) + 1, 1, LAPS)
	hud.text = "Level %d/3   Lap %d/%d   Place %d/%d\nHealth %d   Fuel %d\nNext gate: %s\n%s" % [
		level, lap, LAPS, place(), rivals.size() + 1, ceili(health), int(fuel), side, note]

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

	var gates := advance(player, passed)
	if gates != passed:
		passed = gates
		move_marker()
		sfx.fx("pickup")

	if health <= 0:
		explode(player.position)
		over = "WRECKED. Press R to try again."
	elif passed >= LAPS * Track.COUNT:
		finish()
	elif rivals.any(func(r): return r.passed >= LAPS * Track.COUNT):
		over = "A RIVAL FINISHED FIRST. Press R to try again."
	elif fuel <= 0 and abs(speed) < 0.5:
		over = "OUT OF FUEL. Press R to try again."

func finish():
	won = true
	if level < 3:
		over = "YOU WIN LEVEL %d in %d seconds. Press Enter." % [level, int(race_time)]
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
	r.passed = advance(car, r.passed)
	var gate := Track.point(r.passed + 1)
	var lane: Vector3 = (gate - Track.point(r.passed)).normalized().cross(Vector3.UP) * r.lane
	car.rotation.y = rotate_toward(car.rotation.y, Track.heading(car.position, gate + lane), 2.2 * delta)
	# Rubber band: trailing rivals push harder, leaders ease off.
	var gap := clampf((progress(player, passed) - progress(car, r.passed)) * 2.0, -4.0, 5.0)
	r.speed = move_toward(r.speed, r.top + gap, 22.0 * delta)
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
