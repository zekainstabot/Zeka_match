extends RefCounted
class_name ZekaGameState

const WIDTH: int = 7
const HEIGHT: int = 7
const KIND_COUNT: int = 5
const STARTING_MOVES: int = 30
const POINTS_PER_TILE: int = 10
const SAVE_PATH: String = "user://zeka_match.cfg"

var cells: Array[int] = []
var chain_layers: Array[int] = []
var ice_layers: Array[int] = []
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
	_swap_cells(first, second)
	if _find_matches().is_empty():
		_swap_cells(first, second)
		return false
	moves_left -= 1
	_resolve_all_matches()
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
	for attempt in range(250):
		cells = original.duplicate()
		cells.shuffle()
		if _find_matches().is_empty() and has_possible_moves():
			return
	_generate_clean_board()


func _is_valid_match_swap(first: int, second: int) -> bool:
	if is_cell_locked(first) or is_cell_locked(second):
		return false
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


func _resolve_all_matches() -> void:
	var matches: Array = _find_matches()
	while not matches.is_empty():
		var match_lookup: Dictionary = {}
		var chain_hits: Dictionary = {}
		for cell_index in matches:
			match_lookup[int(cell_index)] = true
		for cell_index in matches:
			var index := int(cell_index)
			if ice_layers[index] > 0:
				ice_layers[index] -= 1
				ice_cleared += 1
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

		var match_size: int = matches.size()
		var bonus: int = 0
		if match_size >= 6:
			bonus = 180
		elif match_size == 5:
			bonus = 100
		elif match_size == 4:
			bonus = 40
		score += match_size * POINTS_PER_TILE + bonus
		if score > best_score:
			best_score = score
			_save_best_score()
		for cell_index in matches:
			cells[int(cell_index)] = -1
		for col in range(WIDTH):
			var write_row: int = HEIGHT - 1
			for read_row in range(HEIGHT - 1, -1, -1):
				var current_index: int = read_row * WIDTH + col
				if cells[current_index] != -1:
					cells[write_row * WIDTH + col] = cells[current_index]
					write_row -= 1
			while write_row >= 0:
				cells[write_row * WIDTH + col] = randi_range(0, KIND_COUNT - 1)
				write_row -= 1
		matches = _find_matches()
	if not has_possible_moves():
		shuffle_board()


func _load_best_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best_score = int(config.get_value("scores", "best", 0))


func _save_best_score() -> void:
	var config := ConfigFile.new()
	config.set_value("scores", "best", best_score)
	config.save(SAVE_PATH)
