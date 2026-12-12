extends Control
class_name ZekaBoardView

signal stats_changed(score: int, moves_left: int, best_score: int, chains_cleared: int, ice_cleared: int)
signal message_changed(message: String)
signal level_finished(won: bool, final_score: int)

const GameState = preload("res://scripts/core/GameState.gd")
const GemTile = preload("res://scripts/ui/GemTile.gd")
const SYMBOLS: Array[String] = ["◆", "●", "▲", "■", "✦"]
const TILE_COLORS: Array[Color] = [
	Color("#f36b91"),
	Color("#55c9e8"),
	Color("#ffbd59"),
	Color("#8b83f6"),
	Color("#68d6a0")
]

var game = GameState.new()
var grid: Control
var tile_buttons: Array[Button] = []
var selected_index: int = -1
var hint_pair: Array[int] = []
var level_number: int = 1
var target_score: int = 500
var level_moves: int = 24
var level_config: Dictionary = {}
var level_finished_sent: bool = false
var _is_animating: bool = false
var _pending_swap: Array[int] = []
var _previous_cells: Array[int] = []
var _previous_specials: Array[int] = []
var _previous_chains: Array[int] = []
var _previous_ice: Array[int] = []
var _tile_visual_cache: Array[String] = []
var _tile_visual_update_count: int = 0
var _animate_all_tiles: bool = false
var _previous_shuffle_count: int = 0
var _gravity_source_by_destination: Dictionary = {}
var _spawned_cell_lookup: Dictionary = {}
var _drag_start_index: int = -1
var _drag_start_position: Vector2 = Vector2.ZERO
var _suppress_next_pressed: bool = false
var _previous_tile_positions: Array[Vector2] = []
var _special_effect_spawn_count: int = 0
var _special_effect_nodes: Array[Node2D] = []


func configure_level(number: int, config: Dictionary) -> void:
	level_number = number
	level_config = config.duplicate(true)
	target_score = int(config.get("goal", 500))
	level_moves = int(config.get("moves", 24))


func _ready() -> void:
	custom_minimum_size = Vector2(0, 0)
	game.start_new_game(level_moves, level_config)
	_build_board()
	_refresh_board()
	_emit_stats()


func _build_board() -> void:
	grid = Control.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(grid)
	grid.resized.connect(_layout_tiles)
	for i in range(GameState.WIDTH * GameState.HEIGHT):
		var tile := GemTile.new()
		tile.custom_minimum_size = Vector2.ZERO
		tile.add_theme_font_size_override("font_size", 25)
		tile.add_theme_color_override("font_color", Color.WHITE)
		tile.add_theme_color_override("font_hover_color", Color.WHITE)
		tile.add_theme_color_override("font_pressed_color", Color.WHITE)
		tile.focus_mode = Control.FOCUS_NONE
		tile.pressed.connect(_on_tile_pressed.bind(i))
		tile.gui_input.connect(_on_tile_gui_input.bind(i))
		grid.add_child(tile)
		tile_buttons.append(tile)
	call_deferred("_layout_tiles")


func _layout_tiles() -> void:
	if not is_instance_valid(grid) or grid.size.x <= 0.0:
		return
	var gap := 6.0
	var total_gaps := gap * float(GameState.WIDTH - 1)
	var cell_size := (grid.size.x - total_gaps) / float(GameState.WIDTH)
	if grid.size.y > 0.0:
		cell_size = minf(cell_size, (grid.size.y - gap * float(GameState.HEIGHT - 1)) / float(GameState.HEIGHT))
	cell_size = maxf(1.0, cell_size)
	var board_width := cell_size * float(GameState.WIDTH) + total_gaps
	var board_height := cell_size * float(GameState.HEIGHT) + gap * float(GameState.HEIGHT - 1)
	var offset := Vector2((grid.size.x - board_width) * 0.5, (grid.size.y - board_height) * 0.5)
	for i in range(tile_buttons.size()):
		var row := int(i / GameState.WIDTH)
		var column := i % GameState.WIDTH
		var tile := tile_buttons[i]
		tile.position = offset + Vector2(float(column) * (cell_size + gap), float(row) * (cell_size + gap))
		tile.size = Vector2(cell_size, cell_size)


func _on_tile_gui_input(event: InputEvent, index: int) -> void:
	if level_finished_sent or game.moves_left <= 0 or _is_animating:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_start_index = index
			_drag_start_position = event.position
		elif _drag_start_index == index:
			var delta: Vector2 = event.position - _drag_start_position
			_finish_drag_input(index, delta)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_drag_start_index = index
			_drag_start_position = event.position
		elif _drag_start_index == index:
			var delta: Vector2 = event.position - _drag_start_position
			_finish_drag_input(index, delta)
	elif event is InputEventScreenDrag and _drag_start_index == index:
		var delta: Vector2 = event.position - _drag_start_position
		if delta.length() >= 24.0:
			_finish_drag_input(index, delta)


func _finish_drag_input(released_index: int, delta: Vector2) -> void:
	var start_index := _drag_start_index
	_drag_start_index = -1
	if start_index < 0 or delta.length() < 24.0:
		return
	var target_index := _get_swipe_target(start_index, delta)
	if target_index < 0 or not game.is_adjacent(start_index, target_index):
		return
	_suppress_next_pressed = true
	_perform_drag_swap(start_index, target_index)


func _get_swipe_target(start_index: int, delta: Vector2) -> int:
	if start_index < 0 or start_index >= GameState.WIDTH * GameState.HEIGHT:
		return -1
	if absf(delta.x) >= absf(delta.y):
		if absf(delta.x) < 24.0:
			return -1
		return start_index + (1 if delta.x > 0.0 else -1)
	if absf(delta.y) < 24.0:
		return -1
	return start_index + (GameState.WIDTH if delta.y > 0.0 else -GameState.WIDTH)


func _perform_drag_swap(first: int, second: int) -> void:
	if level_finished_sent or game.moves_left <= 0 or _is_animating:
		return
	if not game.is_adjacent(first, second) or game.is_cell_locked(first) or game.is_cell_locked(second):
		return
	selected_index = -1
	hint_pair.clear()
	_capture_board_state()
	var move_succeeded := game.try_swap(first, second)
	if move_succeeded:
		message_changed.emit("ترکیب موفق! زنجیر و یخ پاک‌شده: %s / %s" % [game.chains_cleared, game.ice_cleared])
		_pending_swap = [first, second]
		_emit_stats()
		if game.is_objective_complete(target_score):
			_finish_level(true)
	else:
		message_changed.emit("ترکیبی ساخته نشد؛ مهره‌ها به جای قبلی برگشتند.")
	_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
	if move_succeeded:
		_refresh_board(true, _pending_swap)
		_play_match_break_effects()
		_play_special_activation_effects()
	else:
		_refresh_board(false)
		_animate_rejected_swap(first, second)
	if game.moves_left == 0 and not level_finished_sent:
		_finish_level(game.is_objective_complete(target_score))


func _animate_rejected_swap(first: int, second: int) -> void:
	if first < 0 or second < 0 or first >= tile_buttons.size() or second >= tile_buttons.size():
		return
	_is_animating = true
	var first_tile := tile_buttons[first]
	var second_tile := tile_buttons[second]
	var first_home := first_tile.position
	var second_home := second_tile.position
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(first_tile, "position", second_home, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(second_tile, "position", first_home, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().set_parallel(true)
	tween.tween_property(first_tile, "position", first_home, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(second_tile, "position", second_home, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.finished.connect(_finish_board_animation)


func _on_tile_pressed(index: int) -> void:
	if _suppress_next_pressed:
		_suppress_next_pressed = false
		return
	if level_finished_sent or game.moves_left <= 0 or _is_animating:
		return
	if game.is_cell_locked(index):
		selected_index = -1
		message_changed.emit("این مهره با زنجیر قفل شده؛ کنار آن ترکیب بساز.")
		_refresh_board()
		return
	hint_pair.clear()
	if selected_index == -1:
		selected_index = index
		if game.special_types[index] == GameState.SPECIAL_PROPELLER:
			message_changed.emit("هدف فرفره را انتخاب کن؛ روی خانهٔ دلخواه بزن.")
		else:
			message_changed.emit("یک مهرهٔ کناری را انتخاب کن.")
		_refresh_board()
		return
	if game.special_types[selected_index] == GameState.SPECIAL_PROPELLER and selected_index != index:
		var propeller_index := selected_index
		selected_index = -1
		_capture_board_state()
		var action_succeeded := false
		if game.is_adjacent(propeller_index, index) and game.special_types[index] > GameState.SPECIAL_NONE:
			if game.try_swap(propeller_index, index):
				action_succeeded = true
				message_changed.emit("ترکیب ویژه فعال شد!")
				_emit_stats()
		elif game.activate_propeller(propeller_index, index):
			action_succeeded = true
			message_changed.emit("فرفره به هدف پرواز کرد!")
			_emit_stats()
		else:
			message_changed.emit("این هدف قابل انتخاب نیست.")
		if game.is_objective_complete(target_score):
			_finish_level(true)
		_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
		_refresh_board(action_succeeded or _animate_all_tiles)
		if action_succeeded:
			_play_match_break_effects()
			_play_special_activation_effects()
		if game.moves_left == 0 and not level_finished_sent:
			_finish_level(game.is_objective_complete(target_score))
		return
	if selected_index == index:
		selected_index = -1
		_refresh_board()
		return
	if not game.is_adjacent(selected_index, index):
		selected_index = index
		_refresh_board()
		return
	var first: int = selected_index
	selected_index = -1
	_capture_board_state()
	var move_succeeded := game.try_swap(first, index)
	if move_succeeded:
		message_changed.emit("ترکیب موفق! زنجیر و یخ پاک‌شده: %s / %s" % [game.chains_cleared, game.ice_cleared])
		_pending_swap = [first, index]
		_emit_stats()
		if game.is_objective_complete(target_score):
			_finish_level(true)
	else:
		message_changed.emit("این جابه‌جایی ترکیبی نمی‌سازد یا یکی از مهره‌ها قفل است.")
	_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
	_refresh_board(move_succeeded or _animate_all_tiles, _pending_swap)
	if move_succeeded:
		_play_match_break_effects()
		_play_special_activation_effects()
	if game.moves_left == 0 and not level_finished_sent:
		_finish_level(game.is_objective_complete(target_score))


func show_hint() -> void:
	if level_finished_sent or game.moves_left <= 0:
		return
	selected_index = -1
	hint_pair = game.find_hint_move()
	if hint_pair.is_empty():
		_capture_board_state()
		game.shuffle_board()
		_animate_all_tiles = true
		message_changed.emit("صفحه دوباره چیده شد؛ حرکت تازه پیدا کن.")
		_refresh_board(true)
	else:
		message_changed.emit("این دو مهره را جابه‌جا کن.")
		_refresh_board()


func shuffle_board() -> void:
	if level_finished_sent or game.moves_left <= 0:
		return
	selected_index = -1
	hint_pair.clear()
	_capture_board_state()
	game.shuffle_board()
	_animate_all_tiles = true
	message_changed.emit("مهره‌ها دوباره چیده شدند.")
	_refresh_board(true)


func _emit_stats() -> void:
	stats_changed.emit(game.score, game.moves_left, game.best_score, game.chains_cleared, game.ice_cleared)


func _capture_board_state() -> void:
	_previous_cells = game.cells.duplicate()
	_previous_specials = game.special_types.duplicate()
	_previous_chains = game.chain_layers.duplicate()
	_previous_ice = game.ice_layers.duplicate()
	_previous_tile_positions.clear()
	for tile in tile_buttons:
		_previous_tile_positions.append(tile.position)
	_previous_shuffle_count = game.shuffle_count


func _refresh_board(animated: bool = false, swap_pair: Array[int] = []) -> void:
	# Only animate a visual cross-swap when both original gems actually survive
	# at the opposite cells. After a match, one swapped gem is removed and the
	# other may fall; crossing the final visuals makes the survivor look recoloured.
	var animate_swap_pair := false
	if swap_pair.size() == 2 and _previous_cells.size() == tile_buttons.size() and _previous_specials.size() == tile_buttons.size():
		var first := swap_pair[0]
		var second := swap_pair[1]
		if first >= 0 and second >= 0 and first < game.cells.size() and second < game.cells.size():
			animate_swap_pair = (
				_previous_cells[first] >= 0
				and _previous_cells[second] >= 0
				and _previous_cells[first] == game.cells[second]
				and _previous_cells[second] == game.cells[first]
				and _previous_specials[first] == game.special_types[second]
				and _previous_specials[second] == game.special_types[first]
			)
	if not animate_swap_pair:
		swap_pair.clear()
	_gravity_source_by_destination.clear()
	for movement in game.last_gravity_movements:
		_gravity_source_by_destination[int(movement.get("to", -1))] = int(movement.get("from", -1))
	_spawned_cell_lookup.clear()
	for spawned_index in game.last_spawned_cells:
		_spawned_cell_lookup[int(spawned_index)] = true
	if animated:
		_is_animating = true
	if _tile_visual_cache.size() != tile_buttons.size():
		_tile_visual_cache.resize(tile_buttons.size())
		_tile_visual_cache.fill("")
	for i in range(tile_buttons.size()):
		var tile: Button = tile_buttons[i]
		var active: bool = game.is_cell_active(i)
		# Input is already blocked by _on_tile_pressed while animating.
		# Keep active buttons enabled so Godot does not apply the disabled
		# theme state to their gem visuals during the fall animation.
		var disabled_now: bool = not active
		if tile.disabled != disabled_now:
			tile.disabled = disabled_now
		var visual_key := "inactive"
		if active:
			visual_key = "%s|%s|%s|%s|%s|%s" % [
				game.cells[i], game.special_types[i], game.chain_layers[i],
				game.ice_layers[i], int(i == selected_index), int(hint_pair.has(i))
			]
		if _tile_visual_cache[i] == visual_key:
			continue
		_tile_visual_cache[i] = visual_key
		_tile_visual_update_count += 1
		if not active or game.cells[i] < 0:
			tile.text = ""
			tile.set_gem_visual(0, Color.TRANSPARENT, false)
			var empty_style := StyleBoxFlat.new()
			empty_style.bg_color = Color(0, 0, 0, 0)
			tile.add_theme_stylebox_override("normal", empty_style)
			tile.add_theme_stylebox_override("hover", empty_style)
			tile.add_theme_stylebox_override("pressed", empty_style)
			tile.disabled = true
			continue
		var kind: int = game.cells[i]
		var special: int = game.special_types[i]
		var symbol := ""
		# Draw the actual coloured gem with GemTile.GemPainter.
		# Passing false here hid every gem, leaving only unreliable font glyphs.
		tile.set_gem_visual(kind, TILE_COLORS[kind], true, special, game.chain_layers[i], game.ice_layers[i])
		var gem_text_color := TILE_COLORS[kind].lightened(0.30)
		tile.add_theme_color_override("font_color", gem_text_color)
		tile.add_theme_color_override("font_hover_color", Color.WHITE)
		tile.add_theme_color_override("font_pressed_color", Color.WHITE)
		tile.add_theme_font_size_override("font_size", 34)
		# Special gems are drawn as unique vector emblems by GemPainter.

		# Chain links and the frozen casing are drawn by GemPainter as
		# full vector overlays; text glyphs obscured the actual gem art.
		tile.text = ""
		var style := StyleBoxFlat.new()
		style.bg_color = TILE_COLORS[kind].darkened(0.12)
		style.corner_radius_top_left = 13
		style.corner_radius_top_right = 13
		style.corner_radius_bottom_left = 13
		style.corner_radius_bottom_right = 13
		if game.is_cell_locked(i):
			style.bg_color = style.bg_color.darkened(0.35)
		if game.ice_layers[i] > 0:
			style.bg_color = Color("#a9e5ff").darkened(0.12)
			style.border_width_left = 2
			style.border_width_top = 2
			style.border_width_right = 2
			style.border_width_bottom = 2
			style.border_color = Color("#d8f6ff")
		if i == selected_index or hint_pair.has(i):
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
			style.border_color = Color("#fff2a6") if hint_pair.has(i) else Color.WHITE
		tile.add_theme_stylebox_override("normal", style)
		var hover_style := style.duplicate()
		hover_style.bg_color = TILE_COLORS[kind]
		tile.add_theme_stylebox_override("hover", hover_style)
		tile.add_theme_stylebox_override("pressed", hover_style)
	if animated:
		var tween := create_tween().set_parallel(true)
		var animated_count := 0
		# Let clear/special effects read before the surviving gems begin to fall.
		var effect_lead_in := 0.0
		if not game.last_special_activations.is_empty():
			effect_lead_in = 0.55
		elif not game.last_cleared_gems.is_empty():
			effect_lead_in = 0.38
		for i in range(tile_buttons.size()):
			if not game.is_cell_active(i):
				continue
			# Animate only when the gem itself changed position/type. Changes to
			# chain or ice overlays must never make an otherwise stationary gem move.
			if not _tile_needs_movement_animation(i):
				continue
			var tile: Button = tile_buttons[i]
			var destination: Vector2 = tile.position
			# Keep every gem fully opaque; fading the whole board looked like a screen flash.
			# Only changed gems fall in from just above their destination.
			tile.modulate = Color.WHITE
			tile.scale = Vector2.ONE
			var row: int = int(i / GameState.WIDTH)
			var column: int = i % GameState.WIDTH
			var delay: float = effect_lead_in + float(column) * 0.025 + float(row) * 0.004
			var duration: float = 0.30 if swap_pair.has(i) else 0.34
			if swap_pair.has(i):
				var other_index: int = swap_pair[1] if i == swap_pair[0] else swap_pair[0]
				tile.position = _previous_tile_positions[other_index] if _previous_tile_positions.size() == tile_buttons.size() else tile_buttons[other_index].position
			elif _gravity_source_by_destination.has(i):
				var source_index := int(_gravity_source_by_destination[i])
				tile.position = _previous_tile_positions[source_index] if _previous_tile_positions.size() == tile_buttons.size() else tile_buttons[source_index].position
			elif _spawned_cell_lookup.has(i):
				var row_for_spawn := int(i / GameState.WIDTH)
				var col_for_spawn := i % GameState.WIDTH
				var segment_top := row_for_spawn
				while segment_top > 0 and game.is_cell_active((segment_top - 1) * GameState.WIDTH + col_for_spawn):
					segment_top -= 1
				var spawn_origin := tile_buttons[segment_top * GameState.WIDTH + col_for_spawn].position
				tile.position = spawn_origin + Vector2(0.0, -tile.size.y * 1.05)
			else:
				tile.position = destination + Vector2(0.0, -tile.size.y * 0.85)
			tween.tween_property(tile, "position", destination, duration).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			animated_count += 1
		_previous_cells.clear()
		_previous_specials.clear()
		_previous_chains.clear()
		_previous_ice.clear()
		_animate_all_tiles = false
		if animated_count > 0:
			tween.finished.connect(_finish_board_animation)
		else:
			tween.kill()
			_finish_board_animation()


func _tile_needs_movement_animation(index: int) -> bool:
	if index < 0 or index >= tile_buttons.size():
		return false
	if _animate_all_tiles or _gravity_source_by_destination.has(index) or _spawned_cell_lookup.has(index):
		return true
	return (
		_previous_cells.size() == tile_buttons.size()
		and _previous_specials.size() == tile_buttons.size()
		and (
			_previous_cells[index] != game.cells[index]
			or _previous_specials[index] != game.special_types[index]
		)
	)


func _finish_board_animation() -> void:
	_is_animating = false
	for i in range(tile_buttons.size()):
		tile_buttons[i].disabled = not game.is_cell_active(i) or game.cells[i] < 0


func _finish_level(won: bool) -> void:
	if level_finished_sent:
		return
	level_finished_sent = true
	message_changed.emit("مرحله %s با موفقیت تمام شد!" % level_number if won else "حرکت‌ها تمام شد؛ دوباره تلاش کن.")
	level_finished.emit(won, game.score)



func _play_match_break_effects() -> void:
	# Play each resolver wave separately: the player's direct match first,
	# then gravity-created cascades. Within a wave, nearby cells start first.
	if game.last_cleared_gems.is_empty():
		return
	var ordered_gems: Array[Dictionary] = []
	for cleared in game.last_cleared_gems:
		ordered_gems.append(cleared)
	ordered_gems.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var wave_a := int(a.get("wave", 0))
		var wave_b := int(b.get("wave", 0))
		if wave_a != wave_b:
			return wave_a < wave_b
		var cell_a := int(a.get("cell", 0))
		var cell_b := int(b.get("cell", 0))
		var distance_a := _distance_from_pending_swap(cell_a)
		var distance_b := _distance_from_pending_swap(cell_b)
		if distance_a != distance_b:
			return distance_a < distance_b
		return cell_a < cell_b
	)
	var previous_wave := -1
	var within_wave_index := 0
	for cleared in ordered_gems:
		var wave := int(cleared.get("wave", 0))
		if wave != previous_wave:
			previous_wave = wave
			within_wave_index = 0
		var delay := float(wave) * 0.46 + float(within_wave_index) * 0.035
		within_wave_index += 1
		var sequence := create_tween()
		sequence.tween_interval(delay)
		sequence.tween_callback(_spawn_match_break_effect.bind(cleared))

func _distance_from_pending_swap(cell: int) -> int:
	if _pending_swap.size() != 2:
		return 0
	var row := int(cell / GameState.WIDTH)
	var col := cell % GameState.WIDTH
	var first_row := int(_pending_swap[0] / GameState.WIDTH)
	var first_col := _pending_swap[0] % GameState.WIDTH
	var second_row := int(_pending_swap[1] / GameState.WIDTH)
	var second_col := _pending_swap[1] % GameState.WIDTH
	var first_distance := absi(row - first_row) + absi(col - first_col)
	var second_distance := absi(row - second_row) + absi(col - second_col)
	return mini(first_distance, second_distance)


func _spawn_match_break_effect(cleared: Dictionary) -> void:
	var cell := int(cleared.get("cell", -1))
	var kind := int(cleared.get("kind", 0))
	if cell < 0 or cell >= tile_buttons.size() or kind < 0 or kind >= TILE_COLORS.size():
		return
	var source_tile: Button = tile_buttons[cell]
	var center: Vector2 = source_tile.position + source_tile.size * 0.5
	var base_color: Color = TILE_COLORS[kind]
	var radius: float = minf(source_tile.size.x, source_tile.size.y) * 0.12

	# Preserve a visual copy of the exact gem that was cleared. The board
	# model has already refilled this cell, so this overlay lets the player
	# see the original gem itself burst instead of only seeing particles.
	var burst_gem: GemTile.GemPainter = source_tile.painter.duplicate() as GemTile.GemPainter
	burst_gem.set_visual(
		kind,
		base_color,
		true,
		int(cleared.get("special", GameState.SPECIAL_NONE)),
		int(cleared.get("chain", 0)),
		int(cleared.get("ice", 0))
	)
	burst_gem.position = source_tile.position
	burst_gem.size = source_tile.size
	burst_gem.pivot_offset = source_tile.size * 0.5
	burst_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst_gem.z_index = 27
	grid.add_child(burst_gem)
	var burst_tween := create_tween()
	burst_tween.set_parallel(true)
	burst_tween.tween_property(burst_gem, "scale", Vector2(1.48, 1.48), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst_tween.tween_property(burst_gem, "rotation", 0.32, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst_tween.tween_property(burst_gem, "modulate:a", 0.0, 0.30).set_delay(0.06)
	burst_tween.chain().tween_callback(burst_gem.queue_free)

	# Expanding outline gives a clear impact cue without flashing the screen.
	var ring := Line2D.new()
	var ring_points := PackedVector2Array()
	for point_index in range(25):
		var angle := TAU * float(point_index) / 24.0
		ring_points.append(Vector2(cos(angle), sin(angle)) * radius)
	ring.points = ring_points
	ring.position = center
	ring.width = maxf(2.0, source_tile.size.x * 0.045)
	ring.default_color = base_color.lightened(0.48)
	ring.z_index = 24
	grid.add_child(ring)
	ring.scale = Vector2(0.45, 0.45)
	var ring_tween := create_tween()
	ring_tween.set_parallel(true)
	ring_tween.tween_property(ring, "scale", Vector2(2.7, 2.7), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring, "modulate:a", 0.0, 0.34)
	ring_tween.chain().tween_callback(ring.queue_free)

	# Six coloured crystal shards burst outward from the cleared gem.
	for shard_index in range(6):
		var angle := TAU * float(shard_index) / 6.0 - PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([
			Vector2(0.0, -radius * 0.55),
			Vector2(radius * 0.28, radius * 0.18),
			Vector2(-radius * 0.24, radius * 0.22)
		])
		shard.color = base_color.lightened(0.18 if shard_index % 2 == 0 else 0.42)
		shard.position = center
		shard.z_index = 25
		grid.add_child(shard)
		var shard_tween := create_tween()
		shard_tween.set_parallel(true)
		shard_tween.tween_property(shard, "position", center + direction * source_tile.size.x * 0.40, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		shard_tween.tween_property(shard, "rotation", direction.angle() + 1.8, 0.38)
		shard_tween.tween_property(shard, "scale", Vector2(0.18, 0.18), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		shard_tween.tween_property(shard, "modulate:a", 0.0, 0.38)
		shard_tween.chain().tween_callback(shard.queue_free)

	# A brief central sparkle marks the exact cell that was cleared.
	var sparkle := ColorRect.new()
	sparkle.color = base_color.lightened(0.65)
	sparkle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sparkle.position = center - Vector2.ONE * radius * 0.28
	sparkle.size = Vector2.ONE * radius * 0.56
	sparkle.z_index = 26
	grid.add_child(sparkle)
	var sparkle_tween := create_tween()
	sparkle_tween.set_parallel(true)
	sparkle_tween.tween_property(sparkle, "scale", Vector2(2.8, 2.8), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sparkle_tween.tween_property(sparkle, "modulate:a", 0.0, 0.22)
	sparkle_tween.chain().tween_callback(sparkle.queue_free)



func _special_cell_center(index: int) -> Vector2:
	if index < 0 or index >= tile_buttons.size():
		return Vector2.ZERO
	var tile: Button = tile_buttons[index]
	var tile_position := _previous_tile_positions[index] if _previous_tile_positions.size() == tile_buttons.size() else tile.position
	return tile_position + tile.size * 0.5


func _spawn_special_projectile(start: Vector2, finish: Vector2, effect_color: Color, glyph: String, duration: float = 0.48) -> Node2D:
	var projectile := Node2D.new()
	projectile.position = start
	projectile.z_index = 50
	grid.add_child(projectile)
	var icon := Label.new()
	icon.text = glyph
	icon.position = Vector2(-24.0, -24.0)
	icon.size = Vector2(48.0, 48.0)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 34)
	icon.add_theme_color_override("font_color", effect_color.lightened(0.35))
	icon.add_theme_color_override("font_outline_color", Color("#263047"))
	icon.add_theme_constant_override("outline_size", 5)
	projectile.add_child(icon)
	_special_effect_nodes.append(projectile)
	_special_effect_spawn_count += 1
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(projectile, "position", finish, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(projectile, "rotation", TAU * 0.75, duration)
	tween.tween_property(projectile, "scale", Vector2(0.45, 0.45), duration)
	tween.tween_property(projectile, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(_release_special_effect.bind(projectile))
	return projectile


func _spawn_special_blast(center: Vector2, effect_color: Color) -> Node2D:
	var blast := Line2D.new()
	var points := PackedVector2Array()
	for point_index in range(33):
		var angle := TAU * float(point_index) / 32.0
		points.append(Vector2(cos(angle), sin(angle)) * 18.0)
	blast.points = points
	blast.position = center
	blast.width = 7.0
	blast.default_color = effect_color.lightened(0.35)
	blast.z_index = 51
	grid.add_child(blast)
	_special_effect_nodes.append(blast)
	_special_effect_spawn_count += 1
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(blast, "scale", Vector2(4.0, 4.0), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(blast, "modulate:a", 0.0, 0.42)
	tween.chain().tween_callback(_release_special_effect.bind(blast))
	return blast


func _release_special_effect(effect: Node2D) -> void:
	_special_effect_nodes.erase(effect)
	if is_instance_valid(effect):
		effect.queue_free()


func _special_targets(source: int, maximum: int = 3) -> Array[int]:
	var targets: Array[int] = []
	for target in game.last_special_clear_cells:
		if target != source and target >= 0 and target < tile_buttons.size() and not targets.has(target):
			targets.append(target)
			if targets.size() >= maximum:
				break
	return targets


func _play_special_activation_effects() -> void:
	if game.last_special_activations.is_empty():
		return
	var summaries: Array[String] = []
	for event in game.last_special_activations:
		var source := int(event.get("cell", -1))
		var special_type := int(event.get("type", GameState.SPECIAL_NONE))
		if source < 0 or source >= tile_buttons.size():
			continue
		var row := int(source / GameState.WIDTH) + 1
		var col := source % GameState.WIDTH + 1
		var source_center := _special_cell_center(source)
		var effect_color := Color("#fff0a8")
		var description := "تقویت‌کننده"
		match special_type:
			GameState.SPECIAL_ROCKET_H:
				effect_color = Color("#ff765f")
				description = "موشک افقی؛ پاک‌سازی یک ردیف"
				var row_start := _special_cell_center(int(source / GameState.WIDTH) * GameState.WIDTH)
				var row_end := _special_cell_center(int(source / GameState.WIDTH) * GameState.WIDTH + GameState.WIDTH - 1)
				_spawn_special_projectile(row_start, row_end, effect_color, "➤", 0.42)
				_spawn_special_projectile(row_end, row_start, effect_color, "➤", 0.42)
			GameState.SPECIAL_ROCKET_V:
				effect_color = Color("#62d9ff")
				description = "موشک عمودی؛ پاک‌سازی یک ستون"
				var col_index := source % GameState.WIDTH
				var column_start := _special_cell_center(col_index)
				var column_end := _special_cell_center((GameState.HEIGHT - 1) * GameState.WIDTH + col_index)
				_spawn_special_projectile(column_start, column_end, effect_color, "⬇", 0.46)
				_spawn_special_projectile(column_end, column_start, effect_color, "⬆", 0.46)
			GameState.SPECIAL_RAINBOW:
				effect_color = Color("#d6a5ff")
				description = "گوی رنگین‌کمانی؛ پاک‌سازی مهره‌های هم‌رنگ"
				var rainbow_targets := _special_targets(source, 6)
				if rainbow_targets.is_empty():
					rainbow_targets.append((source + 1) % tile_buttons.size())
				for target in rainbow_targets:
					_spawn_special_projectile(source_center, _special_cell_center(target), effect_color, "✦", 0.38)
			GameState.SPECIAL_BOMB:
				effect_color = Color("#ffbd59")
				description = "بمب؛ انفجار محدوده اطراف"
				_spawn_special_projectile(source_center + Vector2(0.0, 14.0), source_center, effect_color, "✹", 0.20)
				_spawn_special_blast(source_center, effect_color)
			GameState.SPECIAL_PROPELLER:
				effect_color = Color("#75e8d0")
				description = "فرفره؛ پرواز به سمت هدف و پاک‌سازی اطراف آن"
				var propeller_target := int(event.get("target", -1))
				if propeller_target < 0 or propeller_target >= tile_buttons.size():
					var propeller_targets := _special_targets(source, 1)
					propeller_target = propeller_targets[0] if not propeller_targets.is_empty() else (source + 1) % tile_buttons.size()
				_spawn_special_projectile(source_center, _special_cell_center(propeller_target), effect_color, "✦", 0.52)
			GameState.SPECIAL_ZEKA_GUARDIAN:
				effect_color = Color("#ffe08a")
				description = "نگهبان زکا؛ ضربه به حداکثر سه مانع یا خانه"
				var guardian_targets := _special_targets(source, 3)
				if guardian_targets.is_empty():
					guardian_targets.append((source + 1) % tile_buttons.size())
				for target in guardian_targets:
					_spawn_special_projectile(source_center, _special_cell_center(target), effect_color, "🛡", 0.44)
		var source_tile: Button = tile_buttons[source]
		var source_position := _previous_tile_positions[source] if _previous_tile_positions.size() == tile_buttons.size() else source_tile.position
		_add_special_flash(source_position, source_tile.size, effect_color, true)
		summaries.append("%s از خانه %s,%s" % [description, row, col])

	for target in game.last_special_clear_cells:
		if target < 0 or target >= tile_buttons.size():
			continue
		var target_tile: Button = tile_buttons[target]
		var target_position := _previous_tile_positions[target] if _previous_tile_positions.size() == tile_buttons.size() else target_tile.position
		var color := Color("#fff0a8")
		for event in game.last_special_activations:
			match int(event.get("type", 0)):
				GameState.SPECIAL_ROCKET_H: color = Color("#ff765f")
				GameState.SPECIAL_ROCKET_V: color = Color("#62d9ff")
				GameState.SPECIAL_RAINBOW: color = Color("#d6a5ff")
				GameState.SPECIAL_BOMB: color = Color("#ffbd59")
				GameState.SPECIAL_PROPELLER: color = Color("#75e8d0")
				GameState.SPECIAL_ZEKA_GUARDIAN: color = Color("#ffe08a")
		_add_special_flash(target_position, target_tile.size, color, false)
	if not summaries.is_empty():
		message_changed.emit(" | ".join(summaries))


func _add_special_flash(at: Vector2, dimensions: Vector2, flash_color: Color, is_source: bool) -> void:
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.position = at + dimensions * (0.08 if is_source else 0.16)
	flash.size = dimensions * (0.84 if is_source else 0.68)
	flash.color = flash_color
	flash.color.a = 0.72 if is_source else 0.48
	flash.z_index = 20
	grid.add_child(flash)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "modulate:a", 0.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_source:
		tween.tween_property(flash, "scale", Vector2(1.35, 1.35), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(flash.queue_free)
