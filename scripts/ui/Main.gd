extends Control

const BoardView = preload("res://scripts/ui/BoardView.gd")
const LevelManager = preload("res://scripts/core/LevelManager.gd")

var levels: ZekaLevelManager
var layout: VBoxContainer
var board: ZekaBoardView
var status_label: Label
var score_label: Label
var moves_label: Label
var best_label: Label
var level_label: Label
var wallet_label: Label
var objective_label: Label
var current_level: int = 1


func _ready() -> void:
	levels = LevelManager.new()
	var background := ColorRect.new()
	background.color = Color("#10152d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	_show_map()


func _clear_layout() -> void:
	for child in layout.get_children():
		layout.remove_child(child)
		child.queue_free()


func _make_label(value: String, size: int = 18) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("#f4f1ff"))
	return label


func _make_button(value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	return button


func _wallet_text() -> String:
	return "🪙 سکه: %s       💠 زکا کوین: %s" % [levels.regular_coins, levels.zeka_coins]


func _show_map() -> void:
	_clear_layout()
	layout.add_child(_make_label("ZEKA MATCH", 34))
	layout.add_child(_make_label("مسیر مراحل", 24))
	wallet_label = _make_label(_wallet_text(), 17)
	layout.add_child(wallet_label)
	layout.add_child(_make_label("۶۴ مرحله در ۴ فصل؛ هر ۱۵ مرحله یک مرحله جایزه.", 14))
	layout.add_child(_make_label("آسان ۵  |  متوسط ۴  |  سخت ۳  |  خیلی سخت ۲  |  بینهایت سخت ۱", 13))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var stage_grid := GridContainer.new()
	stage_grid.columns = 4
	stage_grid.add_theme_constant_override("h_separation", 9)
	stage_grid.add_theme_constant_override("v_separation", 9)
	stage_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stage_grid)
	for number in range(1, levels.get_level_count() + 1):
		var stage_button := Button.new()
		var stars := levels.get_stars(number)
		var stage_config: Dictionary = levels.get_level(number)
		var stage_mark := "🎁 جایزه" if bool(stage_config.get("is_bonus", false)) else str(stage_config.get("difficulty", "آسان"))
		stage_button.text = "%s\\n%s%s" % [number, stage_mark, " ★".repeat(stars)]
		stage_button.custom_minimum_size = Vector2(0, 76)
		stage_button.add_theme_font_size_override("font_size", 13)
		stage_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_button.disabled = not levels.is_unlocked(number)
		if levels.is_unlocked(number):
			stage_button.pressed.connect(_start_level.bind(number))
		stage_grid.add_child(stage_button)
	layout.add_child(_make_button("ادامه بازی - مرحله %s" % levels.unlocked_level, _start_level.bind(levels.unlocked_level)))


func _objective_text(config: Dictionary, chains: int = 0, ice: int = 0) -> String:
	var parts: Array[String] = ["هدف امتیاز: %s" % config.get("goal", 0)]
	var chain_target := int(config.get("chain_target", 0))
	var ice_target := int(config.get("ice_target", 0))
	if chain_target > 0:
		parts.append("زنجیر: %s/%s" % [chains, chain_target])
	if ice_target > 0:
		parts.append("یخ: %s/%s" % [ice, ice_target])
	return "   |   ".join(parts)


func _mechanic_tip(config: Dictionary) -> String:
	if bool(config.get("is_bonus", false)):
		return "مرحلهٔ جایزه! این مرحله پاداش سکهٔ بیشتری دارد."
	var mechanic := str(config.get("mechanic", ""))
	if mechanic == "chain":
		return "آموزش زنجیر: مهرهٔ قفل‌شده جابه‌جا نمی‌شود؛ کنار آن ترکیب بساز تا زنجیر باز شود."
	if mechanic == "ice":
		return "آموزش یخ: مهره‌ای را که زیر یخ است در یک ترکیب قرار بده تا یخ پاک شود."
	if mechanic == "chain_ice":
		return "مرحلهٔ ترکیبی: هم زنجیرها را باز کن و هم مهره‌های یخی را پاک کن."
	return "سه مهرهٔ یکسان را ردیف کن و به هدف امتیاز برس."


func _start_level(number: int) -> void:
	if not levels.is_unlocked(number):
		return
	current_level = number
	var config: Dictionary = levels.get_level(number)
	_clear_layout()
	layout.add_child(_make_label("ZEKA MATCH", 30))
	var stage_title := "مرحله جایزه" if bool(config.get("is_bonus", false)) else str(config.get("difficulty", "آسان"))
	level_label = _make_label("مرحله %s  |  %s  |  %s حرکت" % [number, stage_title, config.moves], 17)
	layout.add_child(level_label)
	wallet_label = _make_label(_wallet_text(), 15)
	layout.add_child(wallet_label)
	objective_label = _make_label(_objective_text(config), 15)
	layout.add_child(objective_label)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	layout.add_child(stats)
	score_label = _make_stat("امتیاز", "۰")
	moves_label = _make_stat("حرکت", str(config.moves))
	best_label = _make_stat("رکورد", "۰")
	stats.add_child(score_label)
	stats.add_child(moves_label)
	stats.add_child(best_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	layout.add_child(actions)
	var hint_button := Button.new()
	hint_button.text = "راهنمای حرکت"
	hint_button.custom_minimum_size = Vector2(0, 44)
	hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_button.pressed.connect(_on_hint_pressed)
	actions.add_child(hint_button)
	var shuffle_button := Button.new()
	shuffle_button.text = "چیدمان دوباره"
	shuffle_button.custom_minimum_size = Vector2(0, 44)
	shuffle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shuffle_button.pressed.connect(_on_shuffle_pressed)
	actions.add_child(shuffle_button)
	board = BoardView.new()
	board.configure_level(number, config)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.stats_changed.connect(_on_stats_changed)
	board.message_changed.connect(_on_message_changed)
	board.level_finished.connect(_on_level_finished)
	layout.add_child(board)
	status_label = _make_label(_mechanic_tip(config), 14)
	layout.add_child(status_label)
	layout.add_child(_make_button("بازگشت به نقشه مراحل", _show_map))


func _make_stat(caption: String, initial_value: String) -> Label:
	var label := Label.new()
	label.text = caption + "\n" + initial_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size = Vector2(0, 54)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label


func _on_stats_changed(score: int, moves_left: int, best_score: int, chains_cleared: int, ice_cleared: int) -> void:
	score_label.text = "امتیاز\n%s" % score
	moves_label.text = "حرکت\n%s" % moves_left
	best_label.text = "رکورد\n%s" % best_score
	objective_label.text = _objective_text(levels.get_level(current_level), chains_cleared, ice_cleared)


func _on_message_changed(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message


func _on_hint_pressed() -> void:
	if is_instance_valid(board):
		board.show_hint()


func _on_shuffle_pressed() -> void:
	if is_instance_valid(board):
		board.shuffle_board()


func _on_level_finished(won: bool, final_score: int) -> void:
	_clear_layout()
	layout.add_child(_make_label("ZEKA MATCH", 30))
	wallet_label = _make_label(_wallet_text(), 16)
	layout.add_child(wallet_label)
	if won:
		var reward: Dictionary = levels.complete_level(current_level, final_score)
		layout.add_child(_make_label("مرحله با موفقیت تمام شد!", 23))
		layout.add_child(_make_label("امتیاز نهایی: %s" % final_score, 17))
		var reward_text := "+%s سکه" % reward.coins
		if int(reward.zeka_coins) > 0:
			reward_text += "   |   +۱ زکا کوین"
		else:
			reward_text += "   |   بدون جایزهٔ تکراری"
		layout.add_child(_make_label("⭐ %s ستاره\n%s" % [reward.stars, reward_text], 19))
		if current_level < levels.get_level_count():
			var next_config: Dictionary = levels.get_level(current_level + 1)
			var next_title := "مرحله جایزه" if bool(next_config.get("is_bonus", false)) else str(next_config.get("difficulty", "آسان"))
			layout.add_child(_make_button("ادامه - %s" % next_title, _start_level.bind(current_level + 1)))
	else:
		layout.add_child(_make_label("حرکت‌ها تمام شد!", 23))
		layout.add_child(_make_label("امتیاز این تلاش: %s" % final_score, 17))
		layout.add_child(_make_button("تلاش دوباره", _start_level.bind(current_level)))
	layout.add_child(_make_button("نقشه مراحل", _show_map))
