extends RefCounted
class_name ZekaGameState

const WIDTH: int = 7
const HEIGHT: int = 7
const KIND_COUNT: int = 5
const STARTING_MOVES: int = 30
const POINTS_PER_TILE: int = 10

var cells: Array[int] = []
var score: int = 0
var moves_left: int = STARTING_MOVES


func start_new_game() -> void:
	randomize()
	score = 0
	moves_left = STARTING_MOVES
	cells.clear()
	cells.resize(WIDTH * HEIGHT)

	for i in range(cells.size()):
		cells[i] = randi_range(0, KIND_COUNT - 1)
		while _would_match_at(i):
			cells[i] = randi_range(0, KIND_COUNT - 1)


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

	_swap_cells(first, second)
	var matches: Array = _find_matches()
	if matches.is_empty():
		_swap_cells(first, second)
		return false

	moves_left -= 1
	_resolve_all_matches()
	return true


func _swap_cells(first: int, second: int) -> void:
	var temporary: int = cells[first]
	cells[first] = cells[second]
	cells[second] = temporary


func _would_match_at(cell_index: int) -> bool:
	var row: int = int(cell_index / WIDTH)
	var col: int = cell_index % WIDTH
	var value: int = cells[cell_index]
	var horizontal: int = 1
	var vertical: int = 1

	var x: int = col - 1
	while x >= 0 and cells[row * WIDTH + x] == value:
		horizontal += 1
		x -= 1
	x = col + 1
	while x < WIDTH and cells[row * WIDTH + x] == value:
		horizontal += 1
		x += 1

	var y: int = row - 1
	while y >= 0 and cells[y * WIDTH + col] == value:
		vertical += 1
		y -= 1
	y = row + 1
	while y < HEIGHT and cells[y * WIDTH + col] == value:
		vertical += 1
		y += 1

	return horizontal >= 3 or vertical >= 3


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


func _resolve_all_matches() -> void:
	var matches: Array = _find_matches()
	while not matches.is_empty():
		score += matches.size() * POINTS_PER_TILE
		for cell_index in matches:
			cells[cell_index] = -1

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
