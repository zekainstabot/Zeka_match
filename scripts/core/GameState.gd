extends RefCounted
class_name ZekaGameState

const WIDTH: int = 7
const HEIGHT: int = 7
const ResolutionEventQueue = preload("res://scripts/core/ResolutionEventQueue.gd")
const KIND_COUNT: int = 5
const MAX_CASCADE_WAVES: int = 100
const STARTING_MOVES: int = 30
const POINTS_PER_TILE: int = 10
const SPECIAL_NONE: int = 0
const SPECIAL_ROCKET_H: int = 1
const SPECIAL_ROCKET_V: int = 2
const SPECIAL_RAINBOW: int = 3
const SPECIAL_BOMB: int = 4
const SPECIAL_PROPELLER: int = 5
const SPECIAL_ZEKA_GUARDIAN: int = 6
const SAVE_PATH: String = "user://zeka_match.cfg"

var cells: Array[int] = []
var active_cells: Array[bool] = []
var chain_layers: Array[int] = []
var ice_layers: Array[int] = []
var crate_layers: Array[int] = []
var special_types: Array[int] = []
var chains_cleared: int = 0
var ice_cleared: int = 0
var crates_cleared: int = 0
var crate_target: int = 0
var chain_target: int = 0
var ice_target: int = 0
var score: int = 0
var best_score: int = 0
var moves_left: int = STARTING_MOVES
var shuffle_count: int = 0
var goal_color: int = 0
var goal_color_count: int = 0
var cleared_by_color: Array[int] = []
var last_special_activations: Array[Dictionary] = []
var last_special_clear_cells: Array[int] = []
var last_cleared_gems: Array[Dictionary] = []
var last_gravity_movements: Array[Dictionary] = []
var last_spawned_cells: Array[int] = []
var _gravity_origin_by_cell: Array[int] = []


func start_new_game(starting_moves: int = STARTING_MOVES, level_config: Dictionary = {}) -> void:
	randomize()
	score = 0
	goal_color = clampi(int(level_config.get("goal_color", 0)), 0, KIND_COUNT - 1)
	goal_color_count = maxi(1, int(level_config.get("goal_color_count", 8)))
	cleared_by_color.resize(KIND_COUNT)
	cleared_by_color.fill(0)
	last_gravity_movements.clear()
	last_spawned_cells.clear()
	_gravity_origin_by_cell.clear()
	moves_left = maxi(1, starting_moves)
	chains_cleared = 0
	ice_cleared = 0
	crates_cleared = 0
	crate_target = 0
	chain_target = 0
	ice_target = 0
	active_cells.resize(WIDTH * HEIGHT)
	for row in range(HEIGHT):
		for col in range(WIDTH):
			active_cells[row * WIDTH + col] = _shape_cell_is_active(str(level_config.get("board_shape", "square")), row, col)
	chain_layers.resize(WIDTH * HEIGHT)
	ice_layers.resize(WIDTH * HEIGHT)
	crate_layers.resize(WIDTH * HEIGHT)
	chain_layers.fill(0)
	ice_layers.fill(0)
	crate_layers.fill(0)
	special_types.resize(WIDTH * HEIGHT)
	special_types.fill(SPECIAL_NONE)
	for cell_index in level_config.get("chain_cells", []):
		if int(cell_index) >= 0 and int(cell_index) < chain_layers.size() and active_cells[int(cell_index)]:
			chain_layers[int(cell_index)] = 1
			chain_target += 1
	for cell_index in level_config.get("ice_cells", []):
		if int(cell_index) >= 0 and int(cell_index) < ice_layers.size() and active_cells[int(cell_index)]:
			ice_layers[int(cell_index)] = 1
			ice_target += 1
	for cell_index in level_config.get("crate_cells", []):
		var crate_index := int(cell_index)
		if crate_index >= 0 and crate_index < crate_layers.size() and active_cells[crate_index]:
			crate_layers[crate_index] = maxi(1, int(level_config.get("crate_hits", 1)))
			crate_target += 1
	_load_best_score()
	_generate_clean_board()
	# The clean-board generator fills active cells; restore configured crate blockers afterwards.
	for crate_index in range(crate_layers.size()):
		if crate_layers[crate_index] > 0:
			cells[crate_index] = -1
			special_types[crate_index] = SPECIAL_NONE



func _shape_cell_is_active(shape: String, row: int, col: int) -> bool:
	var distance: int = abs(row - 3) + abs(col - 3)
	match shape:
		"diamond":
			return distance <= 5
		"clipped":
			return not ((row <= 1 or row >= 5) and (col <= 1 or col >= 5))
		"hourglass":
			var half_width := 1 if row == 0 or row == 6 else 2 if row == 1 or row == 5 else 3
			return abs(col - 3) <= half_width
		"staircase":
			return not ((row <= 2 and col >= 5) or (row >= 4 and col <= 1))
		"islands":
			return not ((row <= 1 and (col <= 1 or col >= 5)) or (row >= 5 and (col <= 1 or col >= 5)))
		_:
			return true

func is_cell_active(cell_index: int) -> bool:
	return cell_index >= 0 and cell_index < active_cells.size() and active_cells[cell_index]

func is_cell_locked(cell_index: int) -> bool:
	return cell_index >= 0 and cell_index < chain_layers.size() and chain_layers[cell_index] > 0


func is_objective_complete(_target_score: int = 0) -> bool:
	var color_goal_met := goal_color >= 0 and goal_color < cleared_by_color.size() and cleared_by_color[goal_color] >= goal_color_count
	return color_goal_met and chains_cleared >= chain_target and ice_cleared >= ice_target and crates_cleared >= crate_target


func _generate_clean_board() -> void:
	cells.clear()
	cells.resize(WIDTH * HEIGHT)
	special_types.resize(WIDTH * HEIGHT)
	special_types.fill(SPECIAL_NONE)
	for row in range(HEIGHT):
		for col in range(WIDTH):
			var cell_index: int = row * WIDTH + col
			if not active_cells[cell_index]:
				cells[cell_index] = -1
				continue
			cells[cell_index] = randi_range(0, KIND_COUNT - 1)
			# Never let an unlucky board pattern trap generation in an unbounded
			# reroll loop. Try a bounded number of random colours, then inspect
			# every colour once before accepting the least-bad fallback.
			var rerolls := 0
			while _would_match_at(cell_index) and rerolls < KIND_COUNT * 4:
				cells[cell_index] = randi_range(0, KIND_COUNT - 1)
				rerolls += 1
			if _would_match_at(cell_index):
				for candidate_kind in range(KIND_COUNT):
					cells[cell_index] = candidate_kind
					if not _would_match_at(cell_index):
						break
	if not has_possible_moves():
		shuffle_board()


func is_adjacent(first: int, second: int) -> bool:
	if first < 0 or second < 0 or first >= cells.size() or second >= cells.size() or not is_cell_active(first) or not is_cell_active(second):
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
	last_special_activations.clear()
	last_special_clear_cells.clear()
	last_cleared_gems.clear()
	last_gravity_movements.clear()
	last_spawned_cells.clear()
	_reset_gravity_origins()
	var first_special := special_types[first]
	var second_special := special_types[second]
	_swap_cells(first, second)
	_swap_specials(first, second)
	var first_origin := _gravity_origin_by_cell[first]
	_gravity_origin_by_cell[first] = _gravity_origin_by_cell[second]
	_gravity_origin_by_cell[second] = first_origin
	if first_special > SPECIAL_NONE or second_special > SPECIAL_NONE:
		moves_left -= 1
		_resolve_special_swap(first, second, first_special, second_special)
		return true
	if _find_matches().is_empty():
		_swap_cells(first, second)
		_swap_specials(first, second)
		var rejected_origin := _gravity_origin_by_cell[first]
		_gravity_origin_by_cell[first] = _gravity_origin_by_cell[second]
		_gravity_origin_by_cell[second] = rejected_origin
		return false
	moves_left -= 1
	_resolve_one_match_wave(second, 0)
	return true


func activate_propeller(propeller_cell: int, target_cell: int = -1) -> bool:
	if moves_left <= 0 or propeller_cell < 0 or propeller_cell >= cells.size() or not is_cell_active(propeller_cell):
		return false
	if special_types[propeller_cell] != SPECIAL_PROPELLER:
		return false
	last_special_activations.clear()
	last_special_clear_cells.clear()
	last_cleared_gems.clear()
	last_gravity_movements.clear()
	last_spawned_cells.clear()
	_reset_gravity_origins()
	if target_cell < 0 or target_cell >= cells.size() or not is_cell_active(target_cell):
		target_cell = _random_target_cell(propeller_cell)
	moves_left -= 1
	var clear_lookup: Dictionary = {}
	clear_lookup[propeller_cell] = true
	var target_row := int(target_cell / WIDTH)
	var target_col := target_cell % WIDTH
	for row in range(maxi(0, target_row - 1), mini(HEIGHT, target_row + 2)):
		for col in range(maxi(0, target_col - 1), mini(WIDTH, target_col + 2)):
			clear_lookup[row * WIDTH + col] = true
	# Record the propeller before consuming it so the board can animate
	# its launch point and the area it selected.
	last_special_activations.append({"cell": propeller_cell, "type": SPECIAL_PROPELLER, "target": target_cell})
	# Prevent the propeller from choosing a second, random target.
	special_types[propeller_cell] = SPECIAL_NONE
	_expand_special_effects(clear_lookup, -1)
	_clear_cells_and_apply_gravity(clear_lookup, [])
	return true


func _resolve_special_swap(first: int, second: int, first_type: int, second_type: int) -> void:
	var clear_lookup: Dictionary = {}
	var rainbow_cell := second if first_type == SPECIAL_RAINBOW else first
	var other_cell := first if rainbow_cell == second else second
	var other_type := first_type if first_type != SPECIAL_RAINBOW else second_type
	if first_type == SPECIAL_BOMB and second_type == SPECIAL_BOMB:
		var center_row := int((int(first / WIDTH) + int(second / WIDTH)) / 2)
		var center_col := int((first % WIDTH + second % WIDTH) / 2)
		for row in range(maxi(0, center_row - 2), mini(HEIGHT, center_row + 3)):
			for col in range(maxi(0, center_col - 2), mini(WIDTH, center_col + 3)):
				clear_lookup[row * WIDTH + col] = true
	elif first_type in [SPECIAL_ROCKET_H, SPECIAL_ROCKET_V] and second_type in [SPECIAL_ROCKET_H, SPECIAL_ROCKET_V]:
		var row := int(first / WIDTH)
		var col := second % WIDTH
		for c in range(WIDTH):
			clear_lookup[row * WIDTH + c] = true
		for r in range(HEIGHT):
			clear_lookup[r * WIDTH + col] = true
	elif SPECIAL_RAINBOW in [first_type, second_type] and other_type == SPECIAL_NONE:
		# A rainbow gem swapped with a normal gem clears every gem of that
		# normal gem's colour, including the rainbow gem's destination cell.
		var target_kind := cells[other_cell]
		for index in range(cells.size()):
			if is_cell_active(index) and cells[index] == target_kind:
				clear_lookup[index] = true
		clear_lookup[rainbow_cell] = true
	elif SPECIAL_RAINBOW in [first_type, second_type] and other_type in [SPECIAL_ROCKET_H, SPECIAL_ROCKET_V, SPECIAL_BOMB]:
		var target_kind := cells[other_cell]
		for index in range(cells.size()):
			if is_cell_active(index) and cells[index] == target_kind:
				special_types[index] = other_type
				clear_lookup[index] = true
		clear_lookup[rainbow_cell] = true
	elif SPECIAL_RAINBOW in [first_type, second_type] and other_type == SPECIAL_PROPELLER:
		var target_kind := cells[other_cell]
		for index in range(cells.size()):
			if is_cell_active(index) and cells[index] == target_kind:
				clear_lookup[index] = true
				if index % 2 == 0:
					special_types[index] = SPECIAL_PROPELLER
		clear_lookup[rainbow_cell] = true
	elif SPECIAL_PROPELLER in [first_type, second_type]:
		var propeller_cell := second if first_type == SPECIAL_PROPELLER else first
		var partner_cell := first if first_type == SPECIAL_PROPELLER else second
		var partner_type := second_type if first_type == SPECIAL_PROPELLER else first_type
		clear_lookup[propeller_cell] = true
		clear_lookup[partner_cell] = true
		var first_target := _random_target_cell(partner_cell)
		var second_target := _random_target_cell(partner_cell, first_target)
		clear_lookup[first_target] = true
		clear_lookup[second_target] = true
		if partner_type == SPECIAL_ROCKET_H or partner_type == SPECIAL_ROCKET_V:
			for index in range(cells.size()):
				if (partner_type == SPECIAL_ROCKET_H and int(index / WIDTH) == int(partner_cell / WIDTH)) or (partner_type == SPECIAL_ROCKET_V and index % WIDTH == partner_cell % WIDTH):
					clear_lookup[index] = true
		elif partner_type == SPECIAL_BOMB:
			for row in range(maxi(0, int(partner_cell / WIDTH) - 1), mini(HEIGHT, int(partner_cell / WIDTH) + 2)):
				for col in range(maxi(0, partner_cell % WIDTH - 1), mini(WIDTH, partner_cell % WIDTH + 2)):
					clear_lookup[row * WIDTH + col] = true
	elif first_type == SPECIAL_RAINBOW and second_type == SPECIAL_RAINBOW:
		for index in range(cells.size()):
			clear_lookup[index] = true
	else:
		clear_lookup[first] = true
		clear_lookup[second] = true
	_expand_special_effects(clear_lookup, -1)
	_clear_cells_and_apply_gravity(clear_lookup, [])


func _random_target_cell(exclude_cell: int, second_excluded_cell: int = -1) -> int:
	var candidates: Array[int] = []
	for index in range(cells.size()):
		if index != exclude_cell and index != second_excluded_cell and is_cell_active(index) and not is_cell_locked(index):
			candidates.append(index)
	if candidates.is_empty():
		return exclude_cell
	return candidates[randi_range(0, candidates.size() - 1)]


func find_hint_move() -> Array[int]:
	for index in range(cells.size()):
		if not is_cell_active(index):
			continue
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
	shuffle_count += 1
	var original: Array[int] = cells.duplicate()
	var original_specials: Array[int] = special_types.duplicate()
	for attempt in range(250):
		cells = original.duplicate()
		special_types = original_specials.duplicate()
		var active_indices: Array[int] = []
		for index in range(cells.size()):
			if is_cell_active(index):
				active_indices.append(index)
		var source_order: Array[int] = active_indices.duplicate()
		source_order.shuffle()
		for position in range(active_indices.size()):
			var destination := active_indices[position]
			var source := source_order[position]
			cells[destination] = original[source]
			special_types[destination] = original_specials[source]
		for index in range(cells.size()):
			if not is_cell_active(index):
				cells[index] = -1
				special_types[index] = SPECIAL_NONE
		if _find_matches().is_empty() and has_possible_moves():
			return
	# A pathological board must not recurse forever. Leave the current
	# arrangement in place; the explicit shuffle action remains available.
	return


func _is_valid_match_swap(first: int, second: int) -> bool:
	if not is_adjacent(first, second) or is_cell_locked(first) or is_cell_locked(second):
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
	if value < 0:
		return false

	# Refill runs bottom-up, so a candidate can match gems below or to its
	# right as well as above or to its left. Count in both directions.
	var horizontal := 1
	for direction in [-1, 1]:
		var scan_col: int = col + direction
		while scan_col >= 0 and scan_col < WIDTH and cells[row * WIDTH + scan_col] == value:
			horizontal += 1
			scan_col += direction
	if horizontal >= 3:
		return true

	var vertical := 1
	for direction in [-1, 1]:
		var scan_row: int = row + direction
		while scan_row >= 0 and scan_row < HEIGHT and cells[scan_row * WIDTH + col] == value:
			vertical += 1
			scan_row += direction
	if vertical >= 3:
		return true

	# A same-colour 2x2 square is also a match in this game.
	for top_row in range(maxi(0, row - 1), mini(row, HEIGHT - 2) + 1):
		for left_col in range(maxi(0, col - 1), mini(col, WIDTH - 2) + 1):
			var top_left := top_row * WIDTH + left_col
			var top_right := top_left + 1
			var bottom_left := top_left + WIDTH
			var bottom_right := bottom_left + 1
			if is_cell_active(top_left) and is_cell_active(top_right) and is_cell_active(bottom_left) and is_cell_active(bottom_right):
				if cells[top_left] == value and cells[top_right] == value and cells[bottom_left] == value and cells[bottom_right] == value:
					return true

	# Check every X pattern that could contain this candidate, not only the
	# bottom-right diagonal encountered during row-major initial generation.
	for center_row in range(maxi(1, row - 1), mini(row + 1, HEIGHT - 2) + 1):
		for center_col in range(maxi(1, col - 1), mini(col + 1, WIDTH - 2) + 1):
			var center := center_row * WIDTH + center_col
			var x_cells: Array[int] = [
				center,
				(center_row - 1) * WIDTH + center_col - 1,
				(center_row - 1) * WIDTH + center_col + 1,
				(center_row + 1) * WIDTH + center_col - 1,
				(center_row + 1) * WIDTH + center_col + 1
			]
			var same_x := true
			for x_index in x_cells:
				if not is_cell_active(x_index) or cells[x_index] != value:
					same_x = false
					break
			if same_x:
				return true
	return false
func _find_matches() -> Array:
	var found: Dictionary = {}
	for row in range(HEIGHT):
		var col: int = 0
		while col < WIDTH:
			var value: int = cells[row * WIDTH + col]
			if value < 0:
				col += 1
				continue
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
			if value < 0:
				row += 1
				continue
			var end_row: int = row + 1
			while end_row < HEIGHT and cells[end_row * WIDTH + col] == value:
				end_row += 1
			if end_row - row >= 3:
				for match_row in range(row, end_row):
					found[match_row * WIDTH + col] = true
			row = end_row
	# A five-gem diagonal X is the Zeka Guardian pattern.
	for row in range(1, HEIGHT - 1):
		for col in range(1, WIDTH - 1):
			var center := row * WIDTH + col
			var kind := cells[center]
			if kind < 0:
				continue
			var x_cells: Array[int] = [center, (row - 1) * WIDTH + col - 1, (row - 1) * WIDTH + col + 1, (row + 1) * WIDTH + col - 1, (row + 1) * WIDTH + col + 1]
			var valid_x := true
			for x_index in x_cells:
				if not is_cell_active(x_index) or cells[x_index] != kind:
					valid_x = false
					break
			if valid_x:
				for x_index in x_cells:
					found[x_index] = true

	# A same-colour 2x2 square is a valid four-tile match.
	for row in range(HEIGHT - 1):
		for col in range(WIDTH - 1):
			var top_left := row * WIDTH + col
			var top_right := top_left + 1
			var bottom_left := top_left + WIDTH
			var bottom_right := bottom_left + 1
			if not is_cell_active(top_left) or not is_cell_active(top_right) or not is_cell_active(bottom_left) or not is_cell_active(bottom_right):
				continue
			var square_kind := cells[top_left]
			if cells[top_right] == square_kind and cells[bottom_left] == square_kind and cells[bottom_right] == square_kind:
				found[top_left] = true
				found[top_right] = true
				found[bottom_left] = true
				found[bottom_right] = true
	return found.keys()


func _hit_chain(cell_index: int, hit_this_cascade: Dictionary) -> void:
	if cell_index < 0 or cell_index >= chain_layers.size() or not is_cell_active(cell_index):
		return
	if chain_layers[cell_index] <= 0 or hit_this_cascade.has(cell_index):
		return
	hit_this_cascade[cell_index] = true
	chain_layers[cell_index] -= 1
	chains_cleared += 1


func _resolve_one_match_wave(preferred_special_cell: int = -1, cascade_index: int = 0) -> bool:
	var matches: Array = _find_matches()
	if matches.is_empty():
		return false

	var clear_lookup: Dictionary = {}
	for cell_index in matches:
		clear_lookup[int(cell_index)] = true

	var creation := _find_special_creation(matches, preferred_special_cell)
	if not creation.is_empty():
		var created_at := int(creation.cell)
		special_types[created_at] = int(creation.type)
		clear_lookup.erase(created_at)

	_expand_special_effects(clear_lookup, -1)
	var matched_cells: Array[int] = []
	for cell_index in matches:
		matched_cells.append(int(cell_index))
	_clear_cells_and_apply_gravity(clear_lookup, matched_cells, cascade_index)
	return true


# Gameplay resolves one wave at a time so the board can animate its fall
# before the next automatic match is calculated.
func resolve_next_cascade() -> bool:
	last_special_activations.clear()
	last_special_clear_cells.clear()
	last_cleared_gems.clear()
	last_gravity_movements.clear()
	last_spawned_cells.clear()
	# Each visible wave animates from the board's currently settled positions.
	_reset_gravity_origins()
	return _resolve_one_match_wave(-1, 0)


# Retained as a synchronous helper for model-level tests and simulations.
# The live board uses resolve_next_cascade() between visible animation phases.
func _resolve_all_matches(preferred_special_cell: int = -1) -> void:
	var cascade_index := 0
	while cascade_index < MAX_CASCADE_WAVES:
		if not _resolve_one_match_wave(preferred_special_cell, cascade_index):
			break
		preferred_special_cell = -1
		cascade_index += 1
	if cascade_index >= MAX_CASCADE_WAVES and not _find_matches().is_empty():
		push_warning("Cascade resolution stopped after %d waves to prevent an endless chain." % MAX_CASCADE_WAVES)

	# Do not auto-shuffle the whole board after a clear: untouched columns
	# must remain exactly as they were. The player can use the shuffle action
	# explicitly if no moves remain.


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
		var col: int = index % WIDTH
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

		# Five same-colour gems in an X create the Zeka Guardian.
		if _is_part_of_same_colour_x(index, kind):
			return {"cell": index, "type": SPECIAL_ZEKA_GUARDIAN}
		# A 2x2 square creates the flying propeller booster.
		if _is_part_of_same_colour_square(index, kind):
			return {"cell": index, "type": SPECIAL_PROPELLER}
		if horizontal >= 5 or vertical >= 5:
			return {"cell": index, "type": SPECIAL_RAINBOW}
		if (horizontal >= 3 and vertical >= 2) or (vertical >= 3 and horizontal >= 2):
			if matches.size() >= 5:
				return {"cell": index, "type": SPECIAL_BOMB}
		if horizontal >= 4:
			return {"cell": index, "type": SPECIAL_ROCKET_H}
		if vertical >= 4:
			return {"cell": index, "type": SPECIAL_ROCKET_V}
	return {}


func _is_part_of_same_colour_x(index: int, kind: int) -> bool:
	var row := int(index / WIDTH)
	var col := index % WIDTH
	if row <= 0 or row >= HEIGHT - 1 or col <= 0 or col >= WIDTH - 1:
		return false
	var positions: Array[int] = [index, (row - 1) * WIDTH + col - 1, (row - 1) * WIDTH + col + 1, (row + 1) * WIDTH + col - 1, (row + 1) * WIDTH + col + 1]
	for position in positions:
		if not is_cell_active(position) or cells[position] != kind:
			return false
	return true


func _is_part_of_same_colour_square(index: int, kind: int) -> bool:
	var row := int(index / WIDTH)
	var col := index % WIDTH
	for top_row in range(maxi(0, row - 1), mini(row + 1, HEIGHT - 2) + 1):
		for left_col in range(maxi(0, col - 1), mini(col + 1, WIDTH - 2) + 1):
			var a := top_row * WIDTH + left_col
			if cells[a] == kind and cells[a + 1] == kind and cells[a + WIDTH] == kind and cells[a + WIDTH + 1] == kind:
				return true
	return false


func _expand_special_effects(clear_lookup: Dictionary, rainbow_kind: int) -> void:
	var queue = ResolutionEventQueue.new()
	for key in clear_lookup.keys():
		var index := int(key)
		if index >= 0 and index < special_types.size() and special_types[index] > SPECIAL_NONE:
			queue.enqueue(index, _special_activation_priority(special_types[index]))
	while queue.has_pending():
		var index: int = queue.pop_next()
		var special_type := special_types[index]
		var activation_exists := false
		for recorded in last_special_activations:
			if int(recorded.get("cell", -1)) == index:
				activation_exists = true
				break
		if not activation_exists:
			last_special_activations.append({"cell": index, "type": special_type})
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
			var center_col: int = index % WIDTH
			for row in range(maxi(0, center_row - 1), mini(HEIGHT, center_row + 2)):
				for col in range(maxi(0, center_col - 1), mini(WIDTH, center_col + 2)):
					_add_clear_cell(clear_lookup, queue, row * WIDTH + col)
		elif special_type == SPECIAL_RAINBOW:
			var target := rainbow_kind if rainbow_kind >= 0 else cells[index]
			for cell_index in range(cells.size()):
				if cells[cell_index] == target:
					_add_clear_cell(clear_lookup, queue, cell_index)
		elif special_type == SPECIAL_PROPELLER:
			var target_cell := _random_target_cell(index)
			for activation_index in range(last_special_activations.size()):
				if int(last_special_activations[activation_index].get("cell", -1)) == index:
					var activation_event: Dictionary = last_special_activations[activation_index]
					activation_event["target"] = target_cell
					last_special_activations[activation_index] = activation_event
					break
			_add_clear_cell(clear_lookup, queue, target_cell)
			var target_row := int(target_cell / WIDTH)
			var target_col := target_cell % WIDTH
			# The propeller also chips nearby ice and chains when its target is hit.
			for row in range(maxi(0, target_row - 1), mini(HEIGHT, target_row + 2)):
				for col in range(maxi(0, target_col - 1), mini(WIDTH, target_col + 2)):
					_add_clear_cell(clear_lookup, queue, row * WIDTH + col)
		elif special_type == SPECIAL_ZEKA_GUARDIAN:
			var obstacle_targets: Array[int] = []
			for cell_index in range(cells.size()):
				if is_cell_active(cell_index) and (chain_layers[cell_index] > 0 or ice_layers[cell_index] > 0):
					obstacle_targets.append(cell_index)
					if obstacle_targets.size() == 3:
						break
			if not obstacle_targets.is_empty():
				for target_index in obstacle_targets:
					_add_clear_cell(clear_lookup, queue, target_index)
			else:
				var targets: Array[int] = []
				for cell_index in range(cells.size()):
					if is_cell_active(cell_index) and cell_index != index:
						targets.append(cell_index)
				targets.shuffle()
				for target_number in range(mini(3, targets.size())):
					_add_clear_cell(clear_lookup, queue, targets[target_number])


func _add_clear_cell(clear_lookup: Dictionary, queue, index: int) -> void:
	if not is_cell_active(index):
		return
	if not clear_lookup.has(index):
		clear_lookup[index] = true
	if special_types[index] > SPECIAL_NONE:
		queue.enqueue(index, _special_activation_priority(special_types[index]))


func _special_activation_priority(special_type: int) -> int:
	match special_type:
		SPECIAL_ROCKET_H, SPECIAL_ROCKET_V:
			return 0
		SPECIAL_BOMB:
			return 1
		SPECIAL_RAINBOW:
			return 2
		SPECIAL_PROPELLER:
			return 3
		SPECIAL_ZEKA_GUARDIAN:
			return 4
		_:
			return 100


func _clear_cells_and_apply_gravity(clear_lookup: Dictionary, matched_cells: Array[int], cascade_index: int = 0) -> void:
	if _gravity_origin_by_cell.size() != cells.size():
		_reset_gravity_origins()
	if not last_special_activations.is_empty():
		for key in clear_lookup.keys():
			var effect_cell := int(key)
			if is_cell_active(effect_cell) and not last_special_clear_cells.has(effect_cell):
				last_special_clear_cells.append(effect_cell)
	var chain_hits: Dictionary = {}
	var crate_hits: Dictionary = {}
	for index in matched_cells:
		_hit_chain(index, chain_hits)
		var matched_row := int(index / WIDTH)
		var matched_col := index % WIDTH
		if matched_row > 0:
			_hit_chain(index - WIDTH, chain_hits)
		if matched_row < HEIGHT - 1:
			_hit_chain(index + WIDTH, chain_hits)
		if matched_col > 0:
			_hit_chain(index - 1, chain_hits)
		if matched_col < WIDTH - 1:
			_hit_chain(index + 1, chain_hits)
		for neighbour in [index - WIDTH, index + WIDTH, index - 1, index + 1]:
			if neighbour < 0 or neighbour >= cells.size():
				continue
			if (neighbour == index - WIDTH and matched_row == 0) or (neighbour == index + WIDTH and matched_row == HEIGHT - 1):
				continue
			if (neighbour == index - 1 and matched_col == 0) or (neighbour == index + 1 and matched_col == WIDTH - 1):
				continue
			if is_cell_active(neighbour) and crate_layers[neighbour] > 0 and not crate_hits.has(neighbour):
				crate_hits[neighbour] = true
	for crate_key in crate_hits.keys():
		var crate_index := int(crate_key)
		crate_layers[crate_index] -= 1
		if crate_layers[crate_index] <= 0:
			crate_layers[crate_index] = 0
			crates_cleared += 1
			clear_lookup[crate_index] = true

	for key in clear_lookup.keys():
		var index := int(key)
		if not is_cell_active(index):
			continue
		if ice_layers[index] > 0:
			ice_layers[index] -= 1
			ice_cleared += 1
		_hit_chain(index, chain_hits)

	var cleared_count := 0
	for key in clear_lookup.keys():
		var clear_index := int(key)
		if is_cell_active(clear_index) and cells[clear_index] >= 0:
			cleared_count += 1
			var cleared_kind := cells[clear_index]
			if cleared_kind < cleared_by_color.size():
				cleared_by_color[cleared_kind] += 1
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
		if is_cell_active(index):
			if cells[index] >= 0:
				last_cleared_gems.append({
					"cell": index,
					"kind": cells[index],
					"special": special_types[index],
					"chain": chain_layers[index],
					"ice": ice_layers[index],
					"cascade": cascade_index,
					"wave": cascade_index
				})
			cells[index] = -1
			special_types[index] = SPECIAL_NONE
			_gravity_origin_by_cell[index] = -1

	# Only columns touched by this clear are allowed to run gravity.
	# This prevents unrelated columns from being compacted or refilled.
	var affected_columns: Dictionary = {}
	for key in clear_lookup.keys():
		var cleared_index := int(key)
		if is_cell_active(cleared_index):
			affected_columns[cleared_index % WIDTH] = true

	# Resolve gravity only in columns containing at least one cleared cell.
	# In each active segment, collect survivors from bottom to top, then
	# write them back bottom-up. This preserves their exact vertical order.
	for col in range(WIDTH):
		if not affected_columns.has(col):
			continue
		var row := HEIGHT - 1
		while row >= 0:
			var segment_bottom := row
			if not is_cell_active(row * WIDTH + col):
				row -= 1
				continue
			while row >= 0 and is_cell_active(row * WIDTH + col):
				row -= 1
			var segment_top := row + 1
			var falling_cells: Array[int] = []
			var falling_specials: Array[int] = []
			var falling_origins: Array[int] = []
			for read_row in range(segment_bottom, segment_top - 1, -1):
				var source_index := read_row * WIDTH + col
				if cells[source_index] >= 0:
					falling_cells.append(cells[source_index])
					falling_specials.append(special_types[source_index])
					falling_origins.append(_gravity_origin_by_cell[source_index])
			for clear_row in range(segment_top, segment_bottom + 1):
				_gravity_origin_by_cell[clear_row * WIDTH + col] = -1
			var write_row := segment_bottom
			for piece_index in range(falling_cells.size()):
				var target_index := write_row * WIDTH + col
				cells[target_index] = falling_cells[piece_index]
				special_types[target_index] = falling_specials[piece_index]
				_gravity_origin_by_cell[target_index] = falling_origins[piece_index]
				write_row -= 1
			# Only the newly exposed spaces at the top receive new gems.
			while write_row >= segment_top:
				var refill_index := write_row * WIDTH + col
				# Refill is genuinely random. If it creates a match, the normal
				# cascade resolver detects and clears it; never reroll to avoid it.
				cells[refill_index] = randi_range(0, KIND_COUNT - 1)
				special_types[refill_index] = SPECIAL_NONE
				_gravity_origin_by_cell[refill_index] = -1
				write_row -= 1
	# Rebuild movement metadata from the surviving gems' original cell identities.
	last_gravity_movements.clear()
	last_spawned_cells.clear()
	for destination in range(cells.size()):
		if not is_cell_active(destination) or cells[destination] < 0:
			continue
		var origin := _gravity_origin_by_cell[destination]
		if origin >= 0 and origin != destination:
			last_gravity_movements.append({
				"from": origin,
				"to": destination,
				"kind": cells[destination],
				"special": special_types[destination]
			})
		elif origin < 0:
			last_spawned_cells.append(destination)
	for index in range(cells.size()):
		if not is_cell_active(index):
			cells[index] = -1
			special_types[index] = SPECIAL_NONE
			_gravity_origin_by_cell[index] = -1


func _reset_gravity_origins() -> void:
	_gravity_origin_by_cell.resize(cells.size())
	for index in range(cells.size()):
		_gravity_origin_by_cell[index] = index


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
