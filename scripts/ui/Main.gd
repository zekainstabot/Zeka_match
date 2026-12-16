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
	var sky_gradient := Gradient.new()
	sky_gradient.colors = PackedColorArray([Color("#63cce2"), Color("#2486c5"), Color("#1760a2")])
	var sky_texture := GradientTexture2D.new()
	sky_texture.gradient = sky_gradient
	sky_texture.fill_from = Vector2(0, 0)
	sky_texture.fill_to = Vector2(0, 1)
	var background := TextureRect.new()
	background.texture = sky_texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var grass := ColorRect.new()
	grass.color = Color("#579d3b")
	grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grass.anchor_top = 0.84
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grass)
	var garden_path := ColorRect.new()
	garden_path.color = Color("#c9b99a")
	garden_path.anchor_left = 0.43
	garden_path.anchor_right = 0.57
	garden_path.anchor_top = 0.84
	garden_path.anchor_bottom = 1.0
	garden_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(garden_path)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(layout)
	_show_home()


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
	button.custom_minimum_size = Vector2(0, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color("#10152d"))
	button.add_theme_color_override("font_hover_color", Color("#10152d"))
	button.add_theme_color_override("font_pressed_color", Color("#10152d"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#ffd45e")
	normal.set_corner_radius_all(18)
	normal.set_content_margin_all(12)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#ffe28a")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#e8b83f")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(callback)
	return button


func _wallet_text() -> String:
	return "🪙 سکه: %s       💠 زکا کوین: %s" % [levels.regular_coins, levels.zeka_coins]


func _show_home() -> void:
	_clear_layout()
	var top_space := Control.new()
	top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(top_space)

	var hero := PanelContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.custom_minimum_size = Vector2(0, 410)
	var hero_style := StyleBoxFlat.new()
	hero_style.bg_color = Color("#1b2344")
	hero_style.border_color = Color("#39466f")
	hero_style.set_border_width_all(2)
	hero_style.set_corner_radius_all(28)
	hero_style.set_content_margin(SIDE_LEFT, 22)
	hero_style.set_content_margin(SIDE_RIGHT, 22)
	hero_style.set_content_margin(SIDE_TOP, 28)
	hero_style.set_content_margin(SIDE_BOTTOM, 26)
	hero.add_theme_stylebox_override("panel", hero_style)
	layout.add_child(hero)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 16)
	hero.add_child(content)

	var logo := _make_label("ZEKA MATCH", 36)
	logo.add_theme_color_override("font_color", Color("#ffffff"))
	content.add_child(logo)
	var tagline := _make_label("MATCH • COMBO • WIN", 13)
	tagline.add_theme_color_override("font_color", Color("#9eadd8"))
	content.add_child(tagline)

	var divider := ColorRect.new()
	divider.color = Color("#56699f")
	divider.custom_minimum_size = Vector2(72, 3)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(divider)

	var current_stage := levels.unlocked_level
	var stage_caption := _make_label("مرحله", 17)
	stage_caption.add_theme_color_override("font_color", Color("#b9c5e8"))
	content.add_child(stage_caption)
	var stage_number := _make_label("%s" % current_stage, 64)
	stage_number.add_theme_color_override("font_color", Color("#ffd45e"))
	content.add_child(stage_number)
	var campaign_finished := levels.is_completed(levels.get_level_count())
	var stage_hint := _make_label(
		"تبریک! تمام مراحل کمپین را پشت سر گذاشتی." if campaign_finished else "مرحله بعدی در انتظارت است؛ رو به جلو حرکت کن!",
		16
	)
	content.add_child(stage_hint)

	var wallet_panel := PanelContainer.new()
	var wallet_style := StyleBoxFlat.new()
	wallet_style.bg_color = Color("#111a35")
	wallet_style.set_corner_radius_all(14)
	wallet_style.set_content_margin_all(12)
	wallet_panel.add_theme_stylebox_override("panel", wallet_style)
	content.add_child(wallet_panel)
	wallet_label = _make_label(_wallet_text(), 16)
	wallet_panel.add_child(wallet_label)

	if not campaign_finished:
		var play_button := _make_button("ادامه از مرحله %s  ▶" % current_stage, _start_current_level)
		content.add_child(play_button)

	var bottom_space := Control.new()
	bottom_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(bottom_space)


func _start_current_level() -> void:
	_start_level(levels.unlocked_level)


func _objective_text(config: Dictionary, chains: int = 0, ice: int = 0) -> String:
	var color_kind := clampi(int(config.get("goal_color", 0)), 0, 4)
	var color_symbols: Array[String] = ["◆", "●", "▲", "■", "✦"]
	var color_count := int(config.get("goal_color_count", 8))
	var current_color_count := 0
	if is_instance_valid(board) and board.game.cleared_by_color.size() > color_kind:
		current_color_count = board.game.cleared_by_color[color_kind]
	var parts: Array[String] = ["حذف مهره %s: %s/%s" % [color_symbols[color_kind], current_color_count, color_count]]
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
	return "مهره‌های مشخص‌شده را به تعداد هدف حذف کن و مرحله را تمام کن."


func _start_level(number: int) -> void:
	if not levels.can_play_level(number):
		return
	current_level = number
	var config: Dictionary = levels.get_level(number)
	_clear_layout()

	# Bright, toy-like level HUD inspired by the reference layout.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	header.custom_minimum_size = Vector2(0, 94)
	layout.add_child(header)

	var target_card := _make_hud_card("هدف", "◆ %s" % int(config.get("goal_color_count", 8)), Color("#fff1bd"))
	target_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(target_card)

	var level_badge := _make_hud_card("ZEKA", "مرحله %s" % number, Color("#ffe28a"))
	level_badge.custom_minimum_size = Vector2(104, 0)
	header.add_child(level_badge)

	var moves_card := _make_hud_card("حرکت‌ها", str(config.moves), Color("#fff1bd"))
	moves_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(moves_card)
	moves_label = moves_card.get_node("Content/Value") as Label

	var objective_strip := PanelContainer.new()
	objective_strip.custom_minimum_size = Vector2(0, 42)
	var objective_style := StyleBoxFlat.new()
	objective_style.bg_color = Color("#164d83")
	objective_style.border_color = Color("#f6bd35")
	objective_style.set_border_width_all(2)
	objective_style.set_corner_radius_all(12)
	objective_style.set_content_margin_all(7)
	objective_strip.add_theme_stylebox_override("panel", objective_style)
	layout.add_child(objective_strip)
	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override("separation", 6)
	objective_strip.add_child(objective_row)
	objective_label = _make_label(_objective_text(config), 13)
	objective_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	objective_row.add_child(objective_label)
	score_label = _make_label("امتیاز: ۰", 13)
	score_label.custom_minimum_size = Vector2(90, 0)
	objective_row.add_child(score_label)

	var board_frame := PanelContainer.new()
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_frame.custom_minimum_size = Vector2(0, 220)
	var board_style := StyleBoxFlat.new()
	board_style.bg_color = Color("#174b86")
	board_style.border_color = Color("#ffca3a")
	board_style.set_border_width_all(5)
	board_style.set_corner_radius_all(17)
	board_style.set_content_margin_all(7)
	board_frame.add_theme_stylebox_override("panel", board_style)
	layout.add_child(board_frame)

	board = BoardView.new()
	board.configure_level(number, config)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.stats_changed.connect(_on_stats_changed)
	board.message_changed.connect(_on_message_changed)
	board.level_finished.connect(_on_level_finished)
	board_frame.add_child(board)

	status_label = _make_label(_mechanic_tip(config), 13)
	status_label.custom_minimum_size = Vector2(0, 34)
	layout.add_child(status_label)

	var action_tray := PanelContainer.new()
	action_tray.custom_minimum_size = Vector2(0, 72)
	var tray_style := StyleBoxFlat.new()
	tray_style.bg_color = Color("#07539a")
	tray_style.border_color = Color("#f6b92e")
	tray_style.set_border_width_all(3)
	tray_style.set_corner_radius_all(24)
	tray_style.set_content_margin(SIDE_LEFT, 8)
	tray_style.set_content_margin(SIDE_RIGHT, 8)
	tray_style.set_content_margin(SIDE_TOP, 6)
	tray_style.set_content_margin(SIDE_BOTTOM, 6)
	action_tray.add_theme_stylebox_override("panel", tray_style)
	layout.add_child(action_tray)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	action_tray.add_child(actions)
	_add_round_action(actions, "؟", "راهنما", _on_hint_pressed)
	_add_round_action(actions, "⟳", "چیدمان", _on_shuffle_pressed)
	_add_round_action(actions, "⌂", "خانه", _show_home)


func _make_hud_card(caption: String, value: String, paper: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = Color("#f4b52d")
	style.set_border_width_all(3)
	style.set_corner_radius_all(15)
	style.set_content_margin_all(5)
	card.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 1)
	card.add_child(content)
	var title := _make_label(caption, 13)
	title.add_theme_color_override("font_color", Color("#17466f"))
	content.add_child(title)
	var number := _make_label(value, 24)
	number.name = "Value"
	number.add_theme_color_override("font_color", Color("#153d65"))
	content.add_child(number)
	return card


func _add_round_action(parent: HBoxContainer, symbol: String, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(62, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = symbol + "\n" + caption
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("#fff4d0"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#e88b18")
	normal.border_color = Color("#ffe16a")
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(28)
	normal.set_content_margin_all(3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#f6ad2c")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#bd6414")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(callback)
	parent.add_child(button)

func _make_stat(caption: String, initial_value: String) -> Label:
	var label := Label.new()
	label.text = caption + "\n" + initial_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size = Vector2(0, 68)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#f4f1ff"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#1b2344")
	panel.border_color = Color("#303e68")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(14)
	panel.set_content_margin_all(8)
	label.add_theme_stylebox_override("normal", panel)
	return label


func _on_stats_changed(score: int, moves_left: int, best_score: int, chains_cleared: int, ice_cleared: int) -> void:
	if is_instance_valid(score_label):
		score_label.text = "امتیاز: %s" % score
	if is_instance_valid(moves_label):
		moves_label.text = str(moves_left)
	if is_instance_valid(best_label):
		best_label.text = "رکورد\n%s" % best_score
	if is_instance_valid(objective_label):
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
	var reward: Dictionary = {}
	if won:
		reward = levels.complete_level(current_level, final_score)
	await _show_finish_banner(won)
	_show_level_result(won, final_score, reward)


func _show_finish_banner(won: bool) -> void:
	# A CanvasLayer is required here: ordinary Control z-order can place this
	# banner underneath the board's nested gem controls on some layouts.
	var finish_layer := CanvasLayer.new()
	finish_layer.name = "LevelFinishCanvasLayer"
	finish_layer.layer = 100
	add_child(finish_layer)

	var overlay := Control.new()
	overlay.name = "LevelFinishOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	finish_layer.add_child(overlay)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.025, 0.07, 0.0)
	overlay.add_child(shade)

	var banner := Label.new()
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.text = "WIN!" if won else "LOSE!"
	banner.add_theme_font_size_override("font_size", 82)
	banner.add_theme_color_override("font_color", Color("#ffe36e") if won else Color("#ff526b"))
	banner.add_theme_color_override("font_outline_color", Color("#633f12") if won else Color("#650d28"))
	banner.add_theme_constant_override("outline_size", 9)
	banner.add_theme_constant_override("shadow_offset_x", 3)
	banner.add_theme_constant_override("shadow_offset_y", 5)
	banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	banner.scale = Vector2(0.25, 0.25)
	banner.modulate.a = 0.0
	overlay.add_child(banner)

	await get_tree().process_frame
	banner.pivot_offset = banner.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(shade, "color:a", 0.58, 0.22)
	tween.tween_property(banner, "modulate:a", 1.0, 0.18)
	tween.tween_property(banner, "scale", Vector2(1.12, 1.12), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(banner, "scale", Vector2(1.0, 1.0), 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(banner, "rotation_degrees", -7.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(banner, "rotation_degrees", 7.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_property(banner, "rotation_degrees", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished
	await get_tree().create_timer(1.25).timeout
	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(banner, "modulate:a", 0.0, 0.3)
	fade.tween_property(shade, "color:a", 0.0, 0.3)
	await fade.finished
	finish_layer.queue_free()


func _show_level_result(won: bool, final_score: int, reward: Dictionary) -> void:
	_clear_layout()
	layout.add_child(_make_label("ZEKA MATCH", 30))
	wallet_label = _make_label(_wallet_text(), 16)
	layout.add_child(wallet_label)
	if won:
		layout.add_child(_make_label("مرحله با موفقیت تمام شد!", 23))
		layout.add_child(_make_label("امتیاز نهایی: %s" % final_score, 17))
		var reward_text := "+%s سکه" % reward.coins
		if int(reward.zeka_coins) > 0:
			reward_text += "   |   +۱ زکا کوین"
		else:
			reward_text += "   |   بدون جایزهٔ تکراری"
		layout.add_child(_make_label("مرحله تکمیل شد!\n%s" % reward_text, 19))
		if current_level < levels.get_level_count():
			layout.add_child(_make_button("مرحله بعدی", _start_level.bind(current_level + 1)))
		else:
			layout.add_child(_make_label("تبریک! تمام مراحل کمپین را کامل کردی.", 20))
	else:
		layout.add_child(_make_label("حرکت‌ها تمام شد!", 23))
		layout.add_child(_make_label("امتیاز این تلاش: %s" % final_score, 17))
		layout.add_child(_make_button("تلاش دوباره", _start_level.bind(current_level)))
	layout.add_child(_make_button("صفحه اصلی", _show_home))
