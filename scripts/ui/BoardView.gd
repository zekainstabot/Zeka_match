extends Control
class_name ZekaBoardView

signal stats_changed(score: int, moves_left: int, best_score: int, chains_cleared: int, ice_cleared: int)
signal message_changed(message: String)
signal level_finished(won: bool, final_score: int)
signal resolution_phase_changed(phase: String)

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
var _special_blasted_cells: Dictionary = {}
var _gravity_ghosts: Array[Control] = []
var _gravity_hidden_tiles: Array[int] = []
var _idle_hint_elapsed: float = 0.0
var _idle_hint_interval: float = 6.0
var _break_hidden_tiles: Array[int] = []


func configure_level(number: int, config: Dictionary) -> void:
	level_number = number
	level_config = config.duplicate(true)
	target_score = int(config.get("goal", 500))
	level_moves = int(config.get("moves", 24))


func _process(delta: float) -> void:
	if level_finished_sent or _is_animating or game.moves_left <= 0 or not is_inside_tree():
		return
	if selected_index >= 0:
		return
	_idle_hint_elapsed += delta
	if _idle_hint_elapsed >= _idle_hint_interval:
		_idle_hint_elapsed = 0.0
		_show_idle_hint()


func _show_idle_hint() -> void:
	if level_finished_sent or _is_animating or selected_index >= 0:
		return
	var suggested := game.find_hint_move()
	if suggested.is_empty():
		return
	hint_pair = suggested
	message_changed.emit("یه حرکت خوب پیدا کردم؛ این دو مهره رو جابه‌جا کن!")
	_refresh_board()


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
	_idle_hint_elapsed = 0.0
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
	_attempt_animated_swap(first, second)



func _attempt_animated_swap(first: int, second: int) -> void:
	if first < 0 or second < 0 or first >= tile_buttons.size() or second >= tile_buttons.size():
		return
	if _is_animating or not game.is_adjacent(first, second):
		return
	_is_animating = true
	var first_tile: Button = tile_buttons[first]
	var second_tile: Button = tile_buttons[second]
	var first_ghost := GemTile.new()
	var second_ghost := GemTile.new()
	for ghost in [first_ghost, second_ghost]:
		ghost.custom_minimum_size = Vector2.ZERO
		ghost.size = first_tile.size
		ghost.focus_mode = Control.FOCUS_NONE
		ghost.disabled = true
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.text = ""
		ghost.z_index = 30
		add_child(ghost)
	first_ghost.set_gem_visual(game.cells[first], TILE_COLORS[game.cells[first]], true, game.special_types[first], game.chain_layers[first], game.ice_layers[first], game.crate_layers[first])
	second_ghost.set_gem_visual(game.cells[second], TILE_COLORS[game.cells[second]], true, game.special_types[second], game.chain_layers[second], game.ice_layers[second], game.crate_layers[second])
	first_ghost.global_position = first_tile.global_position
	second_ghost.global_position = second_tile.global_position
	first_tile.modulate = Color(1, 1, 1, 0)
	second_tile.modulate = Color(1, 1, 1, 0)

	var outward := create_tween().set_parallel(true)
	outward.tween_property(first_ghost, "global_position", second_tile.global_position, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	outward.tween_property(second_ghost, "global_position", first_tile.global_position, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await outward.finished

	var move_succeeded := game.try_swap(first, second)
	if move_succeeded:
		_pending_swap = [first, second]
		message_changed.emit("ترکیب موفق! زنجیر و یخ پاک‌شده: %s / %s" % [game.chains_cleared, game.ice_cleared])
		_emit_stats()
		_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
		# Commit the resolved cell visuals immediately after the swap tween.
		# This keeps the non-matched swapped gem visible while matched cells
		# are hidden for their break effect. Gravity still animates afterward
		# from the movement metadata captured by GameState.
		first_ghost.queue_free()
		second_ghost.queue_free()
		_refresh_board()
		for cleared in game.last_cleared_gems:
			var cleared_cell := int(cleared.get("cell", -1))
			if cleared_cell >= 0 and cleared_cell < tile_buttons.size():
				tile_buttons[cleared_cell].visible = false
				if not _break_hidden_tiles.has(cleared_cell):
					_break_hidden_tiles.append(cleared_cell)
		_run_resolution_sequence(_pending_swap)
		return

	message_changed.emit("ترکیبی ساخته نشد؛ مهره‌ها برگشتند.")
	var returning := create_tween().set_parallel(true)
	returning.tween_property(first_ghost, "global_position", first_tile.global_position, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	returning.tween_property(second_ghost, "global_position", second_tile.global_position, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await returning.finished
	first_tile.modulate = Color.WHITE
	second_tile.modulate = Color.WHITE
	first_ghost.queue_free()
	second_ghost.queue_free()
	_is_animating = false
	_refresh_board()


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
	_idle_hint_elapsed = 0.0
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
		_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
		if action_succeeded:
			_run_resolution_sequence()
		else:
			_refresh_board(_animate_all_tiles)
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
	_attempt_animated_swap(first, index)


func show_hint() -> void:
	_idle_hint_elapsed = 0.0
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
	_idle_hint_elapsed = 0.0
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
	# Cleared cells stay hidden throughout the break effect. Reveal their
	# replacement gems only when the gravity/refill phase is ready to begin.
	_break_hidden_tiles.clear()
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
	# GameState already composes each survivor's original identity across
	# cascade waves. Treat these records as final source->destination pairs:
	# erasing a source that is also another gem's destination loses valid ghosts.
	for movement in game.last_gravity_movements:
		var from_index := int(movement.get("from", -1))
		var to_index := int(movement.get("to", -1))
		if from_index >= 0 and to_index >= 0 and from_index != to_index:
			_gravity_source_by_destination[to_index] = from_index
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
		# A previous swap/break/fall animation may have left a tile visually hidden.
		# Restore the base Control state before the visual-cache early return; otherwise
		# an unchanged gem can remain invisible even though its logical cell is valid.
		if not _gravity_hidden_tiles.has(i):
			tile.visible = true
			tile.modulate = Color.WHITE
		var active: bool = game.is_cell_active(i)
		var disabled_now: bool = not active
		if tile.disabled != disabled_now:
			tile.disabled = disabled_now
		var visual_key := "inactive"
		if active:
			visual_key = "%s|%s|%s|%s|%s|%s|%s" % [
				game.cells[i], game.special_types[i], game.chain_layers[i],
				game.ice_layers[i], game.crate_layers[i], int(i == selected_index), int(hint_pair.has(i))
			]
		if _tile_visual_cache[i] == visual_key:
			continue
		_tile_visual_cache[i] = visual_key
		_tile_visual_update_count += 1
		if not active or game.cells[i] < 0:
			tile.text = ""
			if active and game.crate_layers[i] > 0:
				tile.set_gem_visual(0, Color.TRANSPARENT, false, 0, 0, 0, game.crate_layers[i])
				tile.disabled = true
				var crate_style := StyleBoxFlat.new()
				crate_style.bg_color = Color("#d28a3c")
				crate_style.set_corner_radius_all(8)
				tile.add_theme_stylebox_override("normal", crate_style)
				tile.add_theme_stylebox_override("hover", crate_style)
				tile.add_theme_stylebox_override("pressed", crate_style)
				continue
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
		tile.set_gem_visual(kind, TILE_COLORS[kind], true, special, game.chain_layers[i], game.ice_layers[i])
		tile.add_theme_color_override("font_color", TILE_COLORS[kind].lightened(0.30))
		tile.add_theme_color_override("font_hover_color", Color.WHITE)
		tile.add_theme_color_override("font_pressed_color", Color.WHITE)
		tile.add_theme_font_size_override("font_size", 34)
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
		_clear_gravity_ghosts()
		var tween := create_tween().set_parallel(true)
		var animated_count := 0
		for i in range(tile_buttons.size()):
			if not game.is_cell_active(i) or game.cells[i] < 0:
				continue
			if not _tile_needs_movement_animation(i):
				continue
			var destination_tile: Button = tile_buttons[i]
			var ghost := GemTile.new()
			ghost.custom_minimum_size = Vector2.ZERO
			ghost.size = destination_tile.size
			ghost.focus_mode = Control.FOCUS_NONE
			ghost.disabled = true
			ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ghost.text = ""
			ghost.z_index = 20
			# GemTile creates its custom painter in _ready(); attach it before
			# applying the visual so the falling copy is coloured from frame one.
			# Grid is a manually positioned board; never parent animated Controls
			# to its layout container or it will reposition them as extra cells.
			add_child(ghost)
			ghost.set_gem_visual(game.cells[i], TILE_COLORS[game.cells[i]], true, game.special_types[i], game.chain_layers[i], game.ice_layers[i])
			var origin_index := int(_gravity_source_by_destination.get(i, -1))
			if origin_index >= 0 and origin_index < tile_buttons.size():
				ghost.global_position = tile_buttons[origin_index].global_position
				if not _gravity_hidden_tiles.has(origin_index):
					tile_buttons[origin_index].modulate = Color(1, 1, 1, 0)
					_gravity_hidden_tiles.append(origin_index)
			else:
				var col := i % GameState.WIDTH
				var row := int(i / GameState.WIDTH)
				var segment_top := row
				while segment_top > 0 and game.is_cell_active((segment_top - 1) * GameState.WIDTH + col):
					segment_top -= 1
				ghost.global_position = tile_buttons[segment_top * GameState.WIDTH + col].global_position - Vector2(0.0, destination_tile.size.y * 1.15)
			destination_tile.modulate = Color(1, 1, 1, 0)
			_gravity_hidden_tiles.append(i)
			_gravity_ghosts.append(ghost)
			var row_delay := _gravity_start_delay_for_cell(i)
			var distance := absf(destination_tile.global_position.y - ghost.global_position.y)
			var duration := clampf(0.20 + distance / maxf(1.0, destination_tile.size.y) * 0.045, 0.22, 0.52)
			tween.tween_property(ghost, "global_position", destination_tile.global_position, duration).set_delay(row_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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



func _gravity_start_delay_for_cell(index: int) -> float:
	if index < 0 or index >= GameState.WIDTH * GameState.HEIGHT:
		return 0.0
	# Start the bottom-most gems first; upper gems follow as the lower gaps open.
	var row := int(index / GameState.WIDTH)
	return float(GameState.HEIGHT - 1 - row) * 0.040


func _tile_needs_movement_animation(index: int) -> bool:
	if index < 0 or index >= tile_buttons.size():
		return false
	if _animate_all_tiles or _gravity_source_by_destination.has(index) or _spawned_cell_lookup.has(index):
		return true
	# The two swapped cells have already completed their dedicated swap
	# tween. A surviving swapped gem must not be faked as a new falling gem.
	if _pending_swap.has(index):
		return false
	return (
		_previous_cells.size() == tile_buttons.size()
		and _previous_specials.size() == tile_buttons.size()
		and (
			_previous_cells[index] != game.cells[index]
			or _previous_specials[index] != game.special_types[index]
		)
	)


func _clear_gravity_ghosts() -> void:
	for ghost in _gravity_ghosts:
		if is_instance_valid(ghost):
			ghost.queue_free()
	_gravity_ghosts.clear()
	for index in _gravity_hidden_tiles:
		if index >= 0 and index < tile_buttons.size():
			tile_buttons[index].modulate = Color.WHITE
	_gravity_hidden_tiles.clear()


func _finish_board_animation() -> void:
	_clear_gravity_ghosts()
	_is_animating = false
	for i in range(tile_buttons.size()):
		var tile: Button = tile_buttons[i]
		# Final safety net: no completed animation may leave a real tile hidden.
		tile.visible = true
		tile.modulate = Color.WHITE
		tile.disabled = not game.is_cell_active(i) or game.cells[i] < 0


func _wait_for_special_effects() -> void:
	# Special projectiles, impact blasts and source/target pulses share one
	# lifecycle list. Do not start gem shattering or gravity while any are live.
	while not _special_effect_nodes.is_empty():
		await get_tree().process_frame


func _run_resolution_sequence(swap_pair: Array[int] = []) -> void:
	# Keep input locked for the full turn. Each cascade is now resolved only
	# after the previous wave's clear and gravity animations have completed.
	_is_animating = true
	var wave_index := 0
	while not game.last_cleared_gems.is_empty():
		resolution_phase_changed.emit("special_effects")
		_play_special_activation_effects()
		if not game.last_special_activations.is_empty():
			await _wait_for_special_effects()

		resolution_phase_changed.emit("clear_effects")
		await _play_match_break_effects()

		resolution_phase_changed.emit("gravity")
		_animate_all_tiles = game.shuffle_count > _previous_shuffle_count
		if wave_index == 0:
			_refresh_board(true, swap_pair)
		else:
			_refresh_board(true)
		while _is_animating:
			await get_tree().process_frame

		wave_index += 1
		# Only now inspect the settled board for the next automatic match.
		# This ensures every fall/refill is visible before a cascade is removed.
		if not game.resolve_next_cascade():
			break

	# The swap origin is only meaningful for this completed turn. Clear it
	# so later propeller/manual activations are not sorted around an old move.
	_pending_swap.clear()
	resolution_phase_changed.emit("ready")
	if game.is_objective_complete(target_score):
		_finish_level(true)
	elif game.moves_left <= 0:
		_finish_level(false)


func _finish_level(won: bool) -> void:
	if level_finished_sent:
		return
	level_finished_sent = true
	message_changed.emit("مرحله %s با موفقیت تمام شد!" % level_number if won else "حرکت‌ها تمام شد؛ دوباره تلاش کن.")
	level_finished.emit(won, game.score)



func _play_match_break_effects() -> void:
	# Each automatic cascade gets its own readable break beat. The board's
	# gravity tween completes before the next wave begins.
	if game.last_cleared_gems.is_empty():
		return
	var cascade_ids: Array[int] = []
	for cleared in game.last_cleared_gems:
		var cascade_index := int(cleared.get("cascade", 0))
		if not cascade_ids.has(cascade_index):
			cascade_ids.append(cascade_index)
	cascade_ids.sort()
	for cascade_position in range(cascade_ids.size()):
		if cascade_position > 0:
			await get_tree().create_timer(0.50).timeout
		_play_cascade_break_effects(cascade_ids[cascade_position])
		# Let the complete break animation finish before revealing the next wave
		# or allowing the gravity phase to begin.
		await get_tree().create_timer(0.40).timeout
	# Keep replacement tiles hidden after the break beat. _refresh_board()
	# restores them in the same frame that it creates falling ghosts, avoiding
	# a one-frame flash of the final board before gravity starts.


func _play_cascade_break_effects(cascade_index: int) -> void:
	var ordered_gems: Array[Dictionary] = []
	var seen_cells: Dictionary = {}
	for cleared in game.last_cleared_gems:
		var cell := int(cleared.get("cell", -1))
		if int(cleared.get("cascade", 0)) == cascade_index and not seen_cells.has(cell):
			seen_cells[cell] = true
			ordered_gems.append(cleared)
	ordered_gems.sort_custom(func(a: Dictionary, other: Dictionary) -> bool:
		var distance_a := _distance_from_pending_swap(int(a.get("cell", -1)))
		var distance_b := _distance_from_pending_swap(int(other.get("cell", -1)))
		if distance_a != distance_b:
			return distance_a < distance_b
		return int(a.get("cell", -1)) < int(other.get("cell", -1))
	)
	for cleared in ordered_gems:
		var cell := int(cleared.get("cell", -1))
		var kind := int(cleared.get("kind", 0))
		if cell < 0 or cell >= tile_buttons.size() or kind < 0 or kind >= TILE_COLORS.size():
			continue
		var source_tile: Button = tile_buttons[cell]
		var center: Vector2 = source_tile.position + source_tile.size * 0.5
		var base_color: Color = TILE_COLORS[kind]
		# The resolved board may already contain a replacement gem in this
		# cell. Hide that replacement briefly so a same-colour refill cannot
		# visually merge with the shattered gem and look like it never cleared.
		# Track hidden cells centrally for the whole cascade beat. Per-cell
		# reveal tweens can capture "false" when the same cell is hit twice,
		# leaving a real gem permanently invisible after overlapping effects.
		source_tile.visible = false
		if not _break_hidden_tiles.has(cell):
			_break_hidden_tiles.append(cell)
		var cell_size := minf(source_tile.size.x, source_tile.size.y)
		var gem_radius := cell_size * 0.34

		# Preserve the original gem artwork while the model already contains
		# its replacement. This makes the actual cleared gem visible in the burst.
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
		burst_gem.z_index = 33
		grid.add_child(burst_gem)
		var burst_tween := create_tween()
		burst_tween.set_parallel(true)
		burst_tween.tween_property(burst_gem, "scale", Vector2(1.42, 1.42), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		burst_tween.tween_property(burst_gem, "rotation", 0.28, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		burst_tween.tween_property(burst_gem, "modulate:a", 0.0, 0.30).set_delay(0.06)
		burst_tween.chain().tween_callback(burst_gem.queue_free)

		# Recreate the gem briefly so the player sees what is being shattered.
		var gem := Polygon2D.new()
		gem.polygon = PackedVector2Array([
			Vector2(0.0, -gem_radius),
			Vector2(gem_radius * 0.78, -gem_radius * 0.28),
			Vector2(gem_radius * 0.78, gem_radius * 0.28),
			Vector2(0.0, gem_radius),
			Vector2(-gem_radius * 0.78, gem_radius * 0.28),
			Vector2(-gem_radius * 0.78, -gem_radius * 0.28)
		])
		gem.color = base_color.lightened(0.22)
		gem.position = center
		gem.z_index = 32
		grid.add_child(gem)
		var gem_tween := create_tween()
		gem_tween.tween_property(gem, "scale", Vector2(1.16, 1.16), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gem_tween.tween_property(gem, "scale", Vector2(0.82, 0.82), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		gem_tween.tween_callback(gem.queue_free)

		# A bright impact ring marks the exact cell without flashing the board.
		var ring := Line2D.new()
		var ring_points := PackedVector2Array()
		for point_index in range(33):
			var angle := TAU * float(point_index) / 32.0
			ring_points.append(Vector2(cos(angle), sin(angle)) * gem_radius * 0.72)
		ring.points = ring_points
		ring.position = center
		ring.width = maxf(2.5, cell_size * 0.055)
		ring.default_color = base_color.lightened(0.58)
		ring.z_index = 34
		grid.add_child(ring)
		var ring_tween := create_tween()
		ring_tween.set_parallel(true)
		ring_tween.tween_property(ring, "scale", Vector2(2.25, 2.25), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ring_tween.tween_property(ring, "modulate:a", 0.0, 0.28)
		ring_tween.chain().tween_callback(ring.queue_free)

		# Eight substantial crystal shards burst from the gem in a radial pattern.
		for shard_index in range(8):
			var angle := TAU * float(shard_index) / 8.0 - PI * 0.5
			var direction := Vector2(cos(angle), sin(angle))
			var tangent := Vector2(-direction.y, direction.x)
			var inner := gem_radius * 0.10
			var outer := gem_radius * (0.72 if shard_index % 2 == 0 else 0.58)
			var half_width := gem_radius * (0.30 if shard_index % 2 == 0 else 0.24)
			var shard := Polygon2D.new()
			shard.polygon = PackedVector2Array([
				direction * inner - tangent * half_width * 0.35,
				direction * outer - tangent * half_width,
				direction * (outer * 0.92) + tangent * half_width * 0.72,
				direction * inner + tangent * half_width * 0.30
			])
			shard.color = base_color.lightened(0.12 if shard_index % 2 == 0 else 0.38)
			shard.position = center
			shard.z_index = 35
			grid.add_child(shard)
			var travel := cell_size * (0.48 if shard_index % 2 == 0 else 0.38)
			var shard_tween := create_tween()
			shard_tween.set_parallel(true)
			shard_tween.tween_property(shard, "position", center + direction * travel, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			shard_tween.tween_property(shard, "rotation", (0.7 if shard_index % 2 == 0 else -0.85), 0.34)
			shard_tween.tween_property(shard, "scale", Vector2(0.12, 0.12), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			shard_tween.tween_property(shard, "modulate:a", 0.0, 0.34)
			shard_tween.chain().tween_callback(shard.queue_free)

		# Tiny glints add a crisp crystal-like finish to the break.
		for glint_index in range(4):
			var glint_angle := TAU * float(glint_index) / 4.0 + PI * 0.25
			var glint_direction := Vector2(cos(glint_angle), sin(glint_angle))
			var glint := Polygon2D.new()
			glint.polygon = PackedVector2Array([
				Vector2(0.0, -cell_size * 0.075),
				Vector2(cell_size * 0.035, 0.0),
				Vector2(0.0, cell_size * 0.075),
				Vector2(-cell_size * 0.035, 0.0)
			])
			glint.color = Color.WHITE
			glint.position = center
			glint.z_index = 36
			grid.add_child(glint)
			var glint_tween := create_tween()
			glint_tween.set_parallel(true)
			glint_tween.tween_property(glint, "position", center + glint_direction * cell_size * 0.52, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			glint_tween.tween_property(glint, "scale", Vector2(0.25, 0.25), 0.26)
			glint_tween.tween_property(glint, "modulate:a", 0.0, 0.26)
			glint_tween.chain().tween_callback(glint.queue_free)


func _distance_from_pending_swap(cell: int) -> int:
	if _pending_swap.size() != 2 or cell < 0:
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
	var travel := finish - start
	var direction := travel.normalized() if travel.length() > 0.1 else Vector2.RIGHT
	projectile.rotation = direction.angle()
	grid.add_child(projectile)

	# A bright core, soft halo and tapered streak make every special feel like
	# an actual moving power-up instead of a floating text symbol.
	var trail := Line2D.new()
	trail.points = PackedVector2Array([Vector2(-42.0, 0.0), Vector2(-25.0, 0.0), Vector2(-10.0, 0.0)])
	trail.width = 9.0
	trail.default_color = effect_color.lightened(0.25)
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	projectile.add_child(trail)
	var halo := Polygon2D.new()
	var halo_points := PackedVector2Array()
	for point_index in range(25):
		var angle := TAU * float(point_index) / 24.0
		halo_points.append(Vector2(cos(angle), sin(angle)) * 17.0)
	halo.polygon = halo_points
	halo.color = Color(effect_color.r, effect_color.g, effect_color.b, 0.28)
	projectile.add_child(halo)
	# Draw the moving arrow as geometry centred on the projectile origin.
	# Font glyphs have platform-dependent bearings and baselines, which made
	# the arrow appear detached from its trail on some Android devices.
	var arrow_points := PackedVector2Array([
		Vector2(-13.0, -8.0), Vector2(1.0, -8.0),
		Vector2(1.0, -16.0), Vector2(17.0, 0.0),
		Vector2(1.0, 16.0), Vector2(1.0, 8.0),
		Vector2(-13.0, 8.0)
	])
	var arrow := Polygon2D.new()
	arrow.polygon = arrow_points
	arrow.color = Color.WHITE
	projectile.add_child(arrow)
	var arrow_outline := Line2D.new()
	var closed_arrow := arrow_points.duplicate()
	closed_arrow.append(arrow_points[0])
	arrow_outline.points = closed_arrow
	arrow_outline.width = 2.4
	arrow_outline.default_color = effect_color.darkened(0.48)
	arrow_outline.joint_mode = Line2D.LINE_JOINT_ROUND
	projectile.add_child(arrow_outline)
	_special_effect_nodes.append(projectile)
	_special_effect_spawn_count += 1

	var tween := create_tween()
	tween.tween_property(projectile, "scale", Vector2(1.22, 1.22), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(projectile, "position", finish, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(projectile, "rotation", direction.angle() + TAU * 1.25, duration)
	tween.parallel().tween_property(projectile, "scale", Vector2(0.62, 0.62), duration).set_delay(duration * 0.72)
	tween.parallel().tween_property(projectile, "modulate:a", 0.0, duration * 0.24).set_delay(duration * 0.76)
	var impact_cell := _special_cell_index_at_position(finish)
	tween.chain().tween_callback(_finish_special_projectile.bind(projectile, finish, effect_color, impact_cell))
	return projectile


func _finish_special_projectile(projectile: Node2D, impact: Vector2, effect_color: Color, impact_cell: int = -1) -> void:
	_spawn_special_blast_once(impact, effect_color, impact_cell)
	_release_special_effect(projectile)


func _spawn_special_blast_once(center: Vector2, effect_color: Color, target_cell: int) -> Node2D:
	if target_cell >= 0 and _special_blasted_cells.has(target_cell):
		return null
	if target_cell >= 0:
		_special_blasted_cells[target_cell] = true
	return _spawn_special_blast(center, effect_color)


func _spawn_special_blast(center: Vector2, effect_color: Color) -> Node2D:
	var blast := Node2D.new()
	blast.position = center
	blast.z_index = 51
	grid.add_child(blast)
	for ring_index in range(3):
		var ring := Line2D.new()
		var points := PackedVector2Array()
		var radius := 10.0 + float(ring_index) * 8.0
		for point_index in range(33):
			var angle := TAU * float(point_index) / 32.0
			points.append(Vector2(cos(angle), sin(angle)) * radius)
		ring.points = points
		ring.width = 6.0 - float(ring_index) * 1.3
		ring.default_color = effect_color.lightened(0.35 - float(ring_index) * 0.08)
		ring.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ring.end_cap_mode = Line2D.LINE_CAP_ROUND
		blast.add_child(ring)
	_special_effect_nodes.append(blast)
	_special_effect_spawn_count += 1
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(blast, "scale", Vector2(3.2, 3.2), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(blast, "modulate:a", 0.0, 0.34)
	tween.chain().tween_callback(_release_special_effect.bind(blast))
	return blast


func _release_special_effect(effect: Node2D) -> void:
	_special_effect_nodes.erase(effect)
	if is_instance_valid(effect):
		effect.queue_free()


func _special_cell_index_at_position(point: Vector2) -> int:
	var best_cell := -1
	var best_distance := INF
	for cell in range(tile_buttons.size()):
		var center := _special_cell_center(cell)
		var distance := center.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell
	if best_cell < 0:
		return -1
	var tile := tile_buttons[best_cell]
	var tolerance := maxf(2.0, minf(tile.size.x, tile.size.y) * 0.12)
	return best_cell if best_distance <= tolerance else -1


func _special_targets(source: int, maximum: int = 3) -> Array[int]:
	var targets: Array[int] = []
	for target in game.last_special_clear_cells:
		if target != source and target >= 0 and target < tile_buttons.size() and not targets.has(target):
			targets.append(target)
			if targets.size() >= maximum:
				break
	return targets


func _special_line_endpoints(source: int, horizontal: bool) -> Array[Vector2]:
	var endpoints: Array[Vector2] = []
	if source < 0 or source >= tile_buttons.size():
		return endpoints
	var source_row := int(source / GameState.WIDTH)
	var source_col := source % GameState.WIDTH
	var line_cells: Array[int] = []
	if horizontal:
		for col in range(GameState.WIDTH):
			var cell := source_row * GameState.WIDTH + col
			if game.is_cell_active(cell):
				line_cells.append(cell)
	else:
		for row in range(GameState.HEIGHT):
			var cell := row * GameState.WIDTH + source_col
			if game.is_cell_active(cell):
				line_cells.append(cell)
	if line_cells.size() < 2:
		return endpoints
	endpoints.append(_special_cell_center(line_cells[0]))
	endpoints.append(_special_cell_center(line_cells[line_cells.size() - 1]))
	return endpoints


func _play_special_activation_effects() -> void:
	if game.last_special_activations.is_empty():
		return
	_special_blasted_cells.clear()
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
				var horizontal_ends := _special_line_endpoints(source, true)
				if horizontal_ends.size() == 2:
					_spawn_special_projectile(horizontal_ends[0], horizontal_ends[1], effect_color, "➤", 0.42)
					_spawn_special_projectile(horizontal_ends[1], horizontal_ends[0], effect_color, "➤", 0.42)
			GameState.SPECIAL_ROCKET_V:
				effect_color = Color("#62d9ff")
				description = "موشک عمودی؛ پاک‌سازی یک ستون"
				var vertical_ends := _special_line_endpoints(source, false)
				if vertical_ends.size() == 2:
					_spawn_special_projectile(vertical_ends[0], vertical_ends[1], effect_color, "⬇", 0.46)
					_spawn_special_projectile(vertical_ends[1], vertical_ends[0], effect_color, "⬆", 0.46)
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
				_spawn_special_blast_once(source_center, effect_color, source)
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
	var pulse := Node2D.new()
	pulse.position = at + dimensions * 0.5
	pulse.z_index = 24
	grid.add_child(pulse)
	_special_effect_nodes.append(pulse)
	var ring_count := 3 if is_source else 1
	for ring_index in range(ring_count):
		var ring := Line2D.new()
		var points := PackedVector2Array()
		var radius := minf(dimensions.x, dimensions.y) * (0.18 + float(ring_index) * 0.10)
		for point_index in range(33):
			var angle := TAU * float(point_index) / 32.0
			points.append(Vector2(cos(angle), sin(angle)) * radius)
		ring.points = points
		ring.width = maxf(2.0, dimensions.x * (0.045 if is_source else 0.035))
		ring.default_color = flash_color.lightened(0.28 if ring_index == 0 else 0.08)
		ring.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ring.end_cap_mode = Line2D.LINE_CAP_ROUND
		pulse.add_child(ring)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(pulse, "scale", Vector2(2.15, 2.15) if is_source else Vector2(1.65, 1.65), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(pulse, "modulate:a", 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_release_special_effect.bind(pulse))
