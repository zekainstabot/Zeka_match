extends Control

const BoardView = preload("res://scripts/ui/BoardView.gd")

var score_label: Label
var moves_label: Label
var status_label: Label
var board: Control


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	var background := ColorRect.new()
	background.color = Color("#10152d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)

	var title := Label.new()
	title.text = "ZEKA MATCH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color("#b7aaff"))
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ترکیب کن، امتیاز بگیر!"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color("#c4cbe5"))
	layout.add_child(subtitle)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	layout.add_child(stats)

	score_label = _make_stat("امتیاز", "۰")
	moves_label = _make_stat("حرکت باقی‌مانده", "۳۰")
	stats.add_child(score_label)
	stats.add_child(moves_label)

	board = BoardView.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.stats_changed.connect(_on_stats_changed)
	board.message_changed.connect(_on_message_changed)
	layout.add_child(board)

	status_label = Label.new()
	status_label.text = "سه شکل یکسان یا بیشتر را ردیف کن."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color("#d0caff"))
	layout.add_child(status_label)

	var restart_button := Button.new()
	restart_button.text = "شروع دوباره"
	restart_button.custom_minimum_size = Vector2(0, 58)
	restart_button.add_theme_font_size_override("font_size", 19)
	restart_button.pressed.connect(_restart_game)
	layout.add_child(restart_button)


func _make_stat(caption: String, initial_value: String) -> Label:
	var label := Label.new()
	label.text = caption + "\n" + initial_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size = Vector2(0, 68)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label


func _on_stats_changed(score: int, moves_left: int) -> void:
	score_label.text = "امتیاز\n%s" % score
	moves_label.text = "حرکت باقی‌مانده\n%s" % moves_left


func _on_message_changed(message: String) -> void:
	status_label.text = message


func _restart_game() -> void:
	board.queue_free()
	board = BoardView.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.stats_changed.connect(_on_stats_changed)
	board.message_changed.connect(_on_message_changed)
	var layout: VBoxContainer = get_child(1).get_child(0)
	layout.add_child(board)
	layout.move_child(board, 3)
	status_label.text = "سه شکل یکسان یا بیشتر را ردیف کن."
