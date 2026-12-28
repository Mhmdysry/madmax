extends CanvasLayer

signal play_pressed
var title: Label
var start: Button
var again: Button
var box: VBoxContainer
var in_game := false

func _ready():
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	title = label("RUST RUN", 56)
	start = button("Play", resume)
	again = button("Restart level", restart)
	button("Quit", func(): get_tree().quit())
	label("Arrows or WASD: drive\nSpace: boost    F: shoot\nEsc: pause    R: restart", 18)
	show_menu("RUST RUN", "Play")

func label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	box.add_child(l)
	return l

func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 44)
	b.pressed.connect(action)
	box.add_child(b)
	return b

func show_menu(heading: String, action: String):
	title.text = heading
	start.text = action
	again.visible = in_game
	visible = true
	start.grab_focus()

func resume():
	visible = false
	if in_game:
		get_tree().paused = false
	else:
		in_game = true
		play_pressed.emit()

func restart():
	get_tree().paused = false
	get_tree().reload_current_scene()

func _unhandled_input(event):
	if in_game and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if get_tree().paused:
			resume()
		else:
			get_tree().paused = true
			show_menu("PAUSED", "Resume")
