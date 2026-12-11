extends Control
class_name ZekaLevelRoadMap

signal level_selected(level_number: int)

const LEVEL_COUNT := 64
const MAP_HEIGHT := 1840.0
const NODE_SIZE := Vector2(58.0, 58.0)

var level_manager
var node_buttons: Array[Button] = []


func configure(manager) -> void:
	level_manager = manager
	custom_minimum_size = Vector2(300.0, MAP_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_nodes()
	resized.connect(_layout_nodes)
	call_deferred("_layout_nodes")
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _path_x(progress: float) -> float:
	var usable_width := maxf(size.x, custom_minimum_size.x)
	return usable_width * 0.5 + sin(progress * TAU * 2.15) * usable_width * 0.29


func _path_y(level_number: int) -> float:
	return MAP_HEIGHT - 82.0 - float(level_number - 1) * 26.4


func _node_position(level_number: int) -> Vector2:
	var progress := float(level_number - 1) / float(LEVEL_COUNT - 1)
	return Vector2(_path_x(progress), _path_y(level_number))


func _build_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	node_buttons.clear()
	for number in range(1, LEVEL_COUNT + 1):
		var button := Button.new()
		button.text = str(number)
		button.custom_minimum_size = NODE_SIZE
		button.size = NODE_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 15)
		var stars := level_manager.get_stars(number)
		var unlocked := level_manager.is_unlocked(number)
		var fill := Color("#35415f")
		var border := Color("#65708e")
		if stars > 0:
			fill = Color("#d99b37")
			border = Color("#ffe39a")
			button.text = "%s\n★%s" % [number, stars]
		elif unlocked:
			fill = Color("#28a887")
			border = Color("#a0ffe0")
		else:
			button.text = "🔒"
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(3)
		style.set_corner_radius_all(29)
		style.shadow_color = Color(0, 0, 0, 0.32)
		style.shadow_size = 5
		button.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate()
		hover.bg_color = fill.lightened(0.16)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.disabled = not unlocked
		if unlocked:
			button.pressed.connect(_on_node_pressed.bind(number))
		add_child(button)
		node_buttons.append(button)


func _on_node_pressed(number: int) -> void:
	level_selected.emit(number)


func _layout_nodes() -> void:
	if node_buttons.is_empty():
		return
	for i in range(node_buttons.size()):
		var point := _node_position(i + 1)
		node_buttons[i].position = point - NODE_SIZE * 0.5


func _draw() -> void:
	var width := maxf(size.x, custom_minimum_size.x)
	var points := PackedVector2Array()
	for sample in range(301):
		var progress := float(sample) / 300.0
		points.append(Vector2(width * 0.5 + sin(progress * TAU * 2.15) * width * 0.29, MAP_HEIGHT - 82.0 - progress * float(LEVEL_COUNT - 1) * 26.4))
	if points.size() > 1:
		draw_polyline(points, Color("#202b43"), 48.0, true)
		draw_polyline(points, Color("#a97845"), 39.0, true)
		draw_polyline(points, Color("#d9b77b"), 29.0, true)
		for sample in range(0, points.size() - 1, 12):
			draw_line(points[sample], points[mini(sample + 5, points.size() - 1)], Color("#fff0c8"), 2.2, true)
	var chapter_names: Array[String] = ["جنگل زمردی", "دره یخی", "کوهستان زنجیرها", "قله زکا"]
	for chapter in range(4):
		var level := chapter * 16 + 1
		var label_y := _path_y(level) - 48.0
		var label_x := width * 0.5 + (width * 0.34 if chapter % 2 == 0 else -width * 0.34)
		draw_string(ThemeDB.fallback_font, Vector2(label_x - 62.0, label_y), chapter_names[chapter], HORIZONTAL_ALIGNMENT_CENTER, 124.0, 14, Color("#f4d99a"))
