extends RefCounted
class_name ZekaGameState

const WIDTH: int = 7
const HEIGHT: int = 7
const KIND_COUNT: int = 5
const STARTING_MOVES: int = 30
const POINTS_PER_TILE: int = 10
const SPECIAL_NONE: int = 0
const SPECIAL_ROCKET_H: int = 1
const SPECIAL_ROCKET_V: int = 2
const SPECIAL_RAINBOW: int = 3
const SPECIAL_BOMB: int = 4
const SAVE_PATH: String = "user://zeka_match.cfg"

var cells: Array[int] = []
var chain_layers: Array[int] = []
var ice_layers: Array[int] = []
var special_types: Array[int] = []
var chains_cleared: int = 0
var ice_cleared: int = 0
var chain_target: int = 0
var ice_target: int = 0
var score: int = 0
var best_score: int = 0
var moves_left: int = STARTING_MOVES


func start_new_game(starting_moves: int = STARTING_MOVES, level_config: Dictionary = {}) -> void:
	randomize()
	score = 0
	moves_left = maxi(1, starting_moves)
	chains_cleared = 0
	ice_cleared = 0
	chain_target = int(level_config.get("chain_target", 0))
	ice_target = int(level_config.get("ice_target", 0))
	chain_layers.resize(WIDTH * HEIGHT)
	ice_layers.resize(WIDTH * HEIGHT)
	chain_layers.fill(0)
	ice_layers.fill(0)
	special_types.resize(WIDTH * HEIGHT)
	special_types.fill(SPECIAL_NONE)
	for cell_index in level_config.get("chain_cells", []):
		if int(cell_index) >= 0 and int(cell_index) < chain_layers.size():
			chain_layers[int(cell_index)] = 1
	for cell_index in level_config.get("ice_cells", []):
		if int(cell_index) >= 0 and int(cell_index) < ice_layers.size():
			ice_layers[int(cell_index)] = 1
	_load_best_score()
	_generate_clean_board()


func is_cell_locked(cell_index: int) -> bool:
	return cell_index >= 0 and cell_index < chain_layers.size() and chain_layers[cell_index] > 0


func is_objective_complete(target_score: int) -> bool:
	return score >= target_score and chains_cleared >= chain_target and ice_cleared >= ice_target


func _generate_clean_board() -> void:
	cells.clear()
	cells.resize(WIDTH * HEIGHT)
	special_types.resize(WIDTH * HEIGHT)
	special_types.fill(SPECIAL_NONE)
	for row in range(HEIGHT):
		for col in range(WIDTH):
			var cell_index: int = row * WIDTH + col
			cells[cell_index] = randi_range(0, KIND_COUNT - 1)
			while _would_match_at(cell_index):
				cells[cell_index] = randi_range(0, KIND_COUNT - 1)
	if not has_possible_moves():
		shuffle_board()


func is_adjacent(first: int, second: int) -> bool:
	if first < 0 or second < 0 or first >= cells.size() or second >= cells.size():
		return false
	var first_row: int = int(first / WIDTH)
	var second_row: int = int(second / WIDTH)
	var first_col: int = first % WIDTH
	var second_col: int = second % WIDTH
	return abs(first_row - second_row) + abs(first_col - second_col) == 1


func try_swap(first: int, second: int) -> bool:
	if moves_left <= 0 or not is_adjacent(first, second):
		return false
	if is_cell_locked(first) or is_cell_locked(second):
		return false
	var first_special := special_types[first]
	var second_special := special_types[second]
	_swap_cells(first, second)
	_swap_specials(first, second)
	if first_special > SPECIAL_NONE or second_special > SPECIAL_NONE:
		moves_left -= 1
		var clear_lookup: Dictionary = {}
		var rainbow_target_kind := -1
		if first_special == SPECIAL_RAINBOW or second_special == SPECIAL_RAINBOW:
			rainbow_target_kind = cells[second] if second_special == SPECIAL_RAINBOW else cells[first]
			if first_special == SPECIAL_RAINBOW and second_special == SPECIAL_RAINBOW:
				for index in range(cells.size()):
					clear_lookup[index] = true
			else:
				for index in range(cells.size()):
					if cells[index] == rainbow_target_kind:
						clear_lookup[index] = true
			clear_lookup[first] = true
			clear_lookup[second] = true
		else:
			clear_lookup[first] = true
			clear_lookup[second] = true
		_expand_special_effects(clear_lookup, rainbow_target_kind)
		_clear_cells_and_apply_gravity(clear_lookup, [])
		_resolve_all_matches()
		return true
	if _find_matches().is_empty():
		_swap_cells(first, second)
		_swap_specials(first, second)
		return false
	moves_left -= 1
	_resolve_all_matches(second)
	return true


func find_hint_move() -> Array[int]:
	for index in range(cells.size()):
		var right: int = index + 1
		if index % WIDTH < WIDTH - 1 and _is_valid_match_swap(index, right):
			return [index, right]
		var below: int = index + WIDTH
		if below < cells.size() and _is_valid_match_swap(index, below):
			return [index, below]
	return []


func has_possible_moves() -> bool:
	return not find_hint_move().is_empty()


func shuffle_board() -> void:
	var original: Array[int] = cells.duplicate()
	var original_specials: Array[int] = special_types.duplicate()
	for attempt in range(250):
		cells = original.duplicate()
		special_types = original_specials.duplicate()
		var order: Array[int] = []
		for index in range(cells.size()):
			order.append(index)
		order.shuffle()
		var shuffled_cells: Array[int] = []
		var shuffled_specials: Array[int] = []
		for index in order:
			shuffled_cells.append(original[index])
			shuffled_specials.append(original_specials[index])
		cells = shuffled_cells
		special_types = shuffled_specials
		if _find_matches().is_empty() and has_possible_moves():
			return
	_generate_clean_board()


func _is_valid_match_swap(first: int, second: int) -> bool:
	if is_cell_locked(first) or is_cell_locked(second):
		return false
	if special_types[first] > SPECIAL_NONE or special_types[second] > SPECIAL_NONE:
		return true
	_swap_cells(first, second)
	var creates_match: bool = not _find_matches().is_empty()
	_swap_cells(first, second)
	return creates_match


func _swap_cells(first: int, second: int) -> void:
	var temporary: int = cells[first]
	cells[first] = cells[second]
	cells[second] = temporary


func _would_match_at(cell_index: int) -> bool:
	var row: int = int(cell_index / WIDTH)
	var col: int = cell_index % WIDTH
	var value: int = cells[cell_index]
	if col >= 2 and cells[cell_index - 1] == value and cells[cell_index - 2] == value:
		return true
	if row >= 2 and cells[cell_index - WIDTH] == value and cells[cell_index - 2 * WIDTH] == value:
		return true
	return false


func _find_matches() -> Array:
	var found: Dictionary = {}
	for row in range(HEIGHT):
		var col: int = 0
		while col < WIDTH:
			var value: int = cells[row * WIDTH + col]
			var end_col: int = col + 1
			while end_col < WIDTH and cells[row * WIDTH + end_col] == value:
				end_col += 1
			if end_col - col >= 3:
				for match_col in range(col, end_col):
					found[row * WIDTH + match_col] = true
			col = end_col
	for col in range(WIDTH):
		var row: int = 0
		while row < HEIGHT:
			var value: int = cells[row * WIDTH + col]
			var end_row: int = row + 1
			while end_row < HEIGHT and cells[end_row * WIDTH + col] == value:
				end_row += 1
			if end_row - row >= 3:
				for match_row in range(row, end_row):
					found[match_row * WIDTH + col] = true
			row = end_row
	return found.keys()


func _hit_chain(cell_index: int, hit_this_cascade: Dictionary) -> void:
	if cell_index < 0 or cell_index >= chain_layers.size():
		return
	if chain_layers[cell_index] <= 0 or hit_this_cascade.has(cell_index):
		return
	hit_this_cascade[cell_index] = true
	chain_layers[cell_index] -= 1
	chains_cleared += 1


func _resolve_all_matches(preferred_special_cell: int = -1) -> void:
	var matches: Array = _find_matches()
	while not matches.is_empty():
		var clear_lookup: Dictionary = {}
		for cell_index in matches:
			clear_lookup[int(cell_index)] = true

		var creation := _find_special_creation(matches, preferred_special_cell)
		preferred_special_cell = -1
		if not creation.is_empty():
			var created_at := int(creation.cell)
			special_types[created_at] = int(creation.type)
			clear_lookup.erase(created_at)

		_expand_special_effects(clear_lookup, -1)
		var matched_cells: Array[int] = []
		for cell_index in matches:
			matched_cells.append(int(cell_index))
		_clear_cells_and_apply_gravity(clear_lookup, matched_cells)
		matches = _find_matches()


func _find_special_creation(matches: Array, preferred_cell: int) -> Dictionary:
	var lookup: Dictionary = {}
	for value in matches:
		lookup[int(value)] = true
	var candidates: Array[int] = []
	if preferred_cell >= 0 and lookup.has(preferred_cell):
		candidates.append(preferred_cell)
	for value in matches:
		var index := int(value)
		if index != preferred_cell:
			candidates.append(index)

	for index in candidates:
		if special_types[index] > SPECIAL_NONE:
			continue
		var kind := cells[index]
		var row := int(index / WIDTH)
		var col := index % WIDTH
		var horizontal := 1
		var vertical := 1
		var c := col - 1
		while c >= 0 and cells[row * WIDTH + c] == kind and lookup.has(row * WIDTH + c):
			horizontal += 1
			c -= 1
		c = col + 1
		while c < WIDTH and cells[row * WIDTH + c] == kind and lookup.has(row * WIDTH + c):
			horizontal += 1
			c += 1
		var r := row - 1
		while r >= 0 and cells[r * WIDTH + col] == kind and lookup.has(r * WIDTH + col):
			vertical += 1
			r -= 1
		r = row + 1
		while r < HEIGHT and cells[r * WIDTH + col] == kind and lookup.has(r * WIDTH + col):
			vertical += 1
			r += 1

		if horizontal >= 5 or vertical >= 5:
			return {"cell": index, "type": SPECIAL_RAINBOW}
		if horizontal >= 3 and vertical >= 3:
			return {"cell": index, "type": SPECIAL_BOMB}
		if horizontal >= 4:
			return {"cell": index, "type": SPECIAL_ROCKET_H}
		if vertical >= 4:
			return {"cell": index, "type": SPECIAL_ROCKET_V}
	return {}


func _expand_special_effects(clear_lookup: Dictionary, rainbow_kind: int) -> void:
	var queue: Array[int] = []
	for key in clear_lookup.keys():
		var index := int(key)
		if index >= 0 and index < special_types.size() and special_types[index] > SPECIAL_NONE:
			queue.append(index)
	var processed: Dictionary = {}
	while not queue.is_empty():
		var index := queue.pop_front()
		if processed.has(index):
			continue
		processed[index] = true
		var special_type := special_types[index]
		if special_type == SPECIAL_ROCKET_H:
			var row := int(index / WIDTH)
			for col in range(WIDTH):
				_add_clear_cell(clear_lookup, queue, row * WIDTH + col)
		elif special_type == SPECIAL_ROCKET_V:
			var col := index % WIDTH
			for row in range(HEIGHT):
				_add_clear_cell(clear_lookup, queue, row * WIDTH + col)
		elif special_type == SPECIAL_BOMB:
			var center_row := int(index / WIDTH)
			var center_col := index % WIDTH
			for row in range(maxi(0, center_row - 1), mini(HEIGHT, center_row + 2)):
				for col in range(maxi(0, center_col - 1), mini(WIDTH, center_col + 2)):
					_add_clear_cell(clear_lookup, queue, row * WIDTH + col)
		elif special_type == SPECIAL_RAINBOW:
			var target := rainbow_kind if rainbow_kind >= 0 else cells[index]
			for cell_index in range(cells.size()):
				if cells[cell_index] == target:
					_add_clear_cell(clear_lookup, queue, cell_index)


func _add_clear_cell(clear_lookup: Dictionary, queue: Array[int], index: int) -> void:
	if not clear_lookup.has(index):
		clear_lookup[index] = true
	if special_types[index] > SPECIAL_NONE and not queue.has(index):
		queue.append(index)


func _clear_cells_and_apply_gravity(clear_lookup: Dictionary, matched_cells: Array[int]) -> void:
	var chain_hits: Dictionary = {}
	for index in matched_cells:
		_hit_chain(index, chain_hits)
		var row := int(index / WIDTH)
		var col := index % WIDTH
		if row > 0:
			_hit_chain(index - WIDTH, chain_hits)
		if row < HEIGHT - 1:
			_hit_chain(index + WIDTH, chain_hits)
		if col > 0:
			_hit_chain(index - 1, chain_hits)
		if col < WIDTH - 1:
			_hit_chain(index + 1, chain_hits)

	for key in clear_lookup.keys():
		var index := int(key)
		if ice_layers[index] > 0:
			ice_layers[index] -= 1
			ice_cleared += 1
		_hit_chain(index, chain_hits)

	var cleared_count := clear_lookup.size()
	score += cleared_count * POINTS_PER_TILE
	if cleared_count >= 6:
		score += 180
	elif cleared_count == 5:
		score += 100
	elif cleared_count == 4:
		score += 40
	if score > best_score:
		best_score = score
		_save_best_score()

	for key in clear_lookup.keys():
		var index := int(key)
		cells[index] = -1
		special_types[index] = SPECIAL_NONE

	for col in range(WIDTH):
		var write_row: int = HEIGHT - 1
		for read_row in range(HEIGHT - 1, -1, -1):
			var current_index: int = read_row * WIDTH + col
			if cells[current_index] != -1:
				var target_index: int = write_row * WIDTH + col
				cells[target_index] = cells[current_index]
				special_types[target_index] = special_types[current_index]
				if target_index != current_index:
					special_types[current_index] = SPECIAL_NONE
				write_row -= 1
		while write_row >= 0:
			var new_index: int = write_row * WIDTH + col
			cells[new_index] = randi_range(0, KIND_COUNT - 1)
			special_types[new_index] = SPECIAL_NONE
			write_row -= 1

	if not has_possible_moves():
		shuffle_board()


func _swap_specials(first: int, second: int) -> void:
	var temporary := special_types[first]
	special_types[first] = special_types[second]
	special_types[second] = temporary

func _load_best_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best_score = int(config.get_value("scores", "best", 0))


func _save_best_score() -> void:
	var config := ConfigFile.new()
	config.set_value("scores", "best", best_score)
	config.save(SAVE_PATH)
