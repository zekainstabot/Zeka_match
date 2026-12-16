extends SceneTree

const GameState = preload("res://scripts/core/GameState.gd")
const ResolutionEventQueue = preload("res://scripts/core/ResolutionEventQueue.gd")
const LevelManager = preload("res://scripts/core/LevelManager.gd")
const GemTile = preload("res://scripts/ui/GemTile.gd")
const BoardView = preload("res://scripts/ui/BoardView.gd")

var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run_all")

func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		push_error("FAIL: " + label)

func _run_all() -> void:
	_test_campaign()
	_test_game_state()
	_test_rainbow_normal_combo()
	_test_cascade_resolution()
	_test_match_patterns()
	_test_move_boundaries()
	_test_gravity_metadata()
	_test_advanced_invariants()
	_test_deep_regressions()
	await _test_gem_rendering()
	await _test_board_view()
	print("\nTEST SUMMARY: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _test_campaign() -> void:
	var manager = LevelManager.new()
	_check(manager.get_level_count() == 64, "campaign contains 64 stages")
	_check(manager.get_level(1).get("board_shape", "") == "square", "first stage uses beginner square board")
	_check(manager.get_level(1).has("goal_color") and manager.get_level(1).has("goal_color_count"), "each stage defines a fixed colour-clear objective")
	_check(int(manager.get_level(1).goal_color_count) < int(manager.get_level(15).goal_color_count), "later difficulty tiers require a larger but reachable colour target")
	_check(manager.get_level(1).goal_color != manager.get_level(2).goal_color or manager.get_level(1).goal_color_count != manager.get_level(2).goal_color_count, "adjacent stages can have distinct fixed objectives")
	_check(bool(manager.get_level(16).get("is_bonus", false)), "stage 16 is a bonus stage")
	_check(bool(manager.get_level(32).get("is_bonus", false)), "stage 32 is a bonus stage")
	_check(bool(manager.get_level(48).get("is_bonus", false)), "stage 48 is a bonus stage")
	_check(bool(manager.get_level(64).get("is_bonus", false)), "stage 64 is a bonus stage")
	_check(manager.get_level(65).is_empty(), "out-of-range stage returns empty config")

	var completion_manager = LevelManager.new()
	completion_manager.completed_levels = {}
	completion_manager.unlocked_level = 1
	completion_manager.regular_coins = 0
	completion_manager.zeka_coins = 0
	_check(completion_manager.can_play_level(1), "only the current unlocked stage can be started")
	var first_finish: Dictionary = completion_manager.complete_level(1, 999999)
	_check(completion_manager.is_completed(1), "finishing a stage records it as completed")
	_check(completion_manager.unlocked_level == 2, "finishing a stage unlocks the next stage")
	_check(not completion_manager.can_play_level(1), "a completed stage cannot be played again")
	_check(completion_manager.can_play_level(2), "the player can move forward to the newly unlocked stage")
	_check(not completion_manager.can_play_level(3), "future stages remain unavailable until the current stage is passed")
	_check(int(first_finish.get("zeka_coins", 0)) == 1, "first stage completion grants one Zeka coin")
	var repeat_finish: Dictionary = completion_manager.complete_level(1, 1)
	_check(not bool(repeat_finish.get("first_completion", true)), "duplicate completion calls do not count as a first completion")
	_check(int(repeat_finish.get("zeka_coins", 0)) == 0, "duplicate completion calls do not grant another Zeka coin")

func _test_game_state() -> void:
	var game = GameState.new()
	game.start_new_game(20, {"board_shape": "square"})
	_check(game.cells.size() == GameState.WIDTH * GameState.HEIGHT, "board has 49 cells")
	_check(game._find_matches().is_empty(), "new board starts without automatic matches")

	# Refill may run bottom-up, so candidate validation must inspect the
	# already occupied cells below and to the right as well.
	var refill_probe = GameState.new()
	refill_probe.start_new_game(20, {"board_shape": "square"})
	refill_probe.cells.fill(-1)
	var refill_candidate := 3 * GameState.WIDTH + 3
	refill_probe.cells[refill_candidate] = 2
	refill_probe.cells[4 * GameState.WIDTH + 3] = 2
	refill_probe.cells[5 * GameState.WIDTH + 3] = 2
	_check(refill_probe._would_match_at(refill_candidate), "initial board generator detects a vertical triple below its candidate")
	refill_probe.cells.fill(-1)
	refill_probe.cells[refill_candidate] = 3
	refill_probe.cells[refill_candidate + 1] = 3
	refill_probe.cells[refill_candidate + 2] = 3
	_check(refill_probe._would_match_at(refill_candidate), "initial board generator detects a horizontal triple to the right")
	_check(game.goal_color_count == 8 and game.cleared_by_color.size() == GameState.KIND_COUNT, "game state loads its fixed colour objective")
	_check(not game.is_objective_complete(0), "stage cannot finish before its colour objective is met")
	_check(game.has_possible_moves(), "new board has at least one valid move")
	_check(game.is_adjacent(0, 1), "horizontal neighbours are adjacent")
	_check(game.is_adjacent(0, 7), "vertical neighbours are adjacent")
	_check(not game.is_adjacent(0, 8), "diagonal cells are not adjacent")
	_check(not game.is_adjacent(-1, 0), "negative cell index is rejected")

	# Swipe direction maps to exactly one orthogonal neighbour.
	var swipe_view = BoardView.new()
	_check(swipe_view._get_swipe_target(10, Vector2(80, 4)) == 11, "right swipe targets the right neighbour")
	_check(swipe_view._get_swipe_target(10, Vector2(-80, 3)) == 9, "left swipe targets the left neighbour")
	_check(swipe_view._get_swipe_target(10, Vector2(2, 80)) == 17, "down swipe targets the lower neighbour")
	_check(swipe_view._get_swipe_target(10, Vector2(1, -80)) == 3, "up swipe targets the upper neighbour")
	_check(swipe_view._get_swipe_target(10, Vector2(8, 6)) == -1, "short swipe is ignored")
	swipe_view.free()

	# An invalid swap must leave the logical board and move count unchanged.
	var invalid_swap_game = GameState.new()
	invalid_swap_game.start_new_game(20, {"board_shape": "square"})
	var invalid_pair: Array[int] = []
	for first in range(GameState.WIDTH * GameState.HEIGHT):
		for second in range(GameState.WIDTH * GameState.HEIGHT):
			if invalid_swap_game.is_adjacent(first, second) and not invalid_swap_game.is_cell_locked(first) and not invalid_swap_game.is_cell_locked(second):
				var snapshot: Array[int] = invalid_swap_game.cells.duplicate()
				var moves_before_attempt: int = invalid_swap_game.moves_left
				if not invalid_swap_game.try_swap(first, second):
					invalid_pair = [first, second]
					_check(invalid_swap_game.cells == snapshot, "unsuccessful swap restores both gems to their original cells")
					_check(invalid_swap_game.moves_left == moves_before_attempt, "unsuccessful swap does not consume a move")
					break
		if not invalid_pair.is_empty():
			break
	_check(not invalid_pair.is_empty(), "test board provides at least one rejected adjacent swap")

	# A five-gem diagonal X must resolve as the dedicated Zeka Guardian.
	var x_game = GameState.new()
	x_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			x_game.cells[row * GameState.WIDTH + col] = (row + col) % GameState.KIND_COUNT
	var x_center := 3 * GameState.WIDTH + 3
	for x_index in [x_center, 2 * GameState.WIDTH + 2, 2 * GameState.WIDTH + 4, 4 * GameState.WIDTH + 2, 4 * GameState.WIDTH + 4]:
		x_game.cells[x_index] = 1
	var x_matches: Array = x_game._find_matches()
	var x_creation: Dictionary = x_game._find_special_creation(x_matches, -1)
	_check(x_matches.size() == 5, "five same-colour gems in an X are detected as one pattern")
	_check(int(x_creation.get("type", 0)) == GameState.SPECIAL_ZEKA_GUARDIAN, "X pattern creates the unique Zeka Guardian")
	_check(int(x_creation.get("cell", -1)) == x_center, "Zeka Guardian is created at the X centre")

	var hint: Array[int] = game.find_hint_move()
	var moves_before: int = game.moves_left
	var accepted: bool = game.try_swap(hint[0], hint[1])
	_check(accepted, "hinted legal swap is accepted")
	_check(game.moves_left == moves_before - 1, "legal swap consumes exactly one move")
	_check(game.cells.size() == 49, "board keeps its fixed cell array after a match")

	# Regression: after swapping into a horizontal triple, the non-matching
	# gem must keep its original colour in the cell the player moved it to.
	var survivor_game = GameState.new()
	survivor_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			survivor_game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	survivor_game.cells[3 * GameState.WIDTH + 0] = 0
	survivor_game.cells[3 * GameState.WIDTH + 1] = 0
	survivor_game.cells[3 * GameState.WIDTH + 2] = 1
	survivor_game.cells[3 * GameState.WIDTH + 3] = 0
	var survivor_swap_ok := survivor_game.try_swap(3 * GameState.WIDTH + 2, 3 * GameState.WIDTH + 3)
	_check(survivor_swap_ok, "swap that creates a three-gem match is accepted")
	_check(survivor_game.cells[3 * GameState.WIDTH + 3] == 1, "the swapped-out non-matching gem keeps its original colour")
	# Every special booster must report its source and activation type.
	var special_event_types: Array[int] = [
		GameState.SPECIAL_ROCKET_H, GameState.SPECIAL_ROCKET_V,
		GameState.SPECIAL_RAINBOW, GameState.SPECIAL_BOMB,
		GameState.SPECIAL_PROPELLER, GameState.SPECIAL_ZEKA_GUARDIAN
	]
	var special_events_recorded := true
	for special_type in special_event_types:
		var event_game = GameState.new()
		event_game.start_new_game(20, {"board_shape": "square"})
		event_game.special_types[24] = special_type
		event_game._expand_special_effects({24: true}, -1)
		if event_game.last_special_activations.is_empty() or int(event_game.last_special_activations[0].get("type", 0)) != special_type:
			special_events_recorded = false
	_check(special_events_recorded, "all six special booster types record their activation source and type")

	var propeller_event_game = GameState.new()
	propeller_event_game.start_new_game(20, {"board_shape": "square"})
	propeller_event_game.special_types[10] = GameState.SPECIAL_PROPELLER
	_check(propeller_event_game.activate_propeller(10, 24), "propeller can be activated on a selected target")
	_check(not propeller_event_game.last_special_activations.is_empty() and int(propeller_event_game.last_special_activations[0].get("target", -1)) == 24, "propeller activation records the selected destination")

	var objective_game = GameState.new()
	objective_game.start_new_game(20, {"goal_color": 2, "goal_color_count": 3})
	for objective_index in range(3):
		objective_game.cells[objective_index] = 2
	objective_game._clear_cells_and_apply_gravity({0: true, 1: true, 2: true}, [])
	_check(objective_game.cleared_by_color[2] == 3, "clearing gems increments only the matching colour objective")
	_check(objective_game.last_cleared_gems.size() == 3, "match resolver records every gem removed for its break animation")
	_check(int(objective_game.last_cleared_gems[0].get("kind", -1)) == 2, "break animation metadata preserves the cleared gem colour")

	# Gems cleared by later cascades must be included in the same break-animation
	# event list, including matches formed after a refill.
	var cascade_effect_game := GameState.new()
	cascade_effect_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			cascade_effect_game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	cascade_effect_game.cells[6 * GameState.WIDTH + 0] = 4
	cascade_effect_game.cells[6 * GameState.WIDTH + 1] = 4
	cascade_effect_game.cells[6 * GameState.WIDTH + 2] = 4
	cascade_effect_game._resolve_all_matches()
	var cascade_cleared_count := cascade_effect_game.last_cleared_gems.size()
	_check(cascade_cleared_count >= 3, "initial match records every gem for the break effect")
	# A second match found by the cascade resolver appends its gems rather than
	# replacing the first batch of visual events.
	cascade_effect_game.cells[5 * GameState.WIDTH + 0] = 1
	cascade_effect_game.cells[5 * GameState.WIDTH + 1] = 1
	cascade_effect_game.cells[5 * GameState.WIDTH + 2] = 1
	cascade_effect_game._resolve_all_matches()
	_check(cascade_effect_game.last_cleared_gems.size() > cascade_cleared_count, "later cascade matches are also recorded for the same break animation")
	_check(objective_game.is_objective_complete(999999), "matching the colour target completes the objective regardless of score")

	# Regression: clearing one column must never alter unrelated columns.
	var gravity_game = GameState.new()
	gravity_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			gravity_game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	gravity_game.special_types.fill(GameState.SPECIAL_NONE)
	var untouched_columns: Array = []
	for col in range(GameState.WIDTH - 1):
		var column_values: Array[int] = []
		for row in range(GameState.HEIGHT):
			column_values.append(gravity_game.cells[row * GameState.WIDTH + col])
		untouched_columns.append(column_values)
	var local_clear: Dictionary = {3 * GameState.WIDTH + 6: true}
	gravity_game._clear_cells_and_apply_gravity(local_clear, [])
	var unrelated_columns_unchanged := true
	for col in range(GameState.WIDTH - 1):
		for row in range(GameState.HEIGHT):
			if gravity_game.cells[row * GameState.WIDTH + col] != untouched_columns[col][row]:
				unrelated_columns_unchanged = false
	_check(unrelated_columns_unchanged, "clearing rightmost column never changes gems in unrelated columns")
	var expected_right_column: Array[int] = [1, 3, 0, 4, 1, 3]
	var existing_gems_fell_in_order := true
	for row in range(1, GameState.HEIGHT):
		if gravity_game.cells[row * GameState.WIDTH + 6] != expected_right_column[row - 1]:
			existing_gems_fell_in_order = false
	_check(existing_gems_fell_in_order, "existing gems fall down in their original order within the cleared column")
	_check(gravity_game.cells[6] >= 0 and gravity_game.cells[6] < GameState.KIND_COUNT, "a new gem enters only at the top of the cleared column")
	# Refill may intentionally create a match; the cascade resolver owns it.
	var refill_match_game := GameState.new()
	refill_match_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			refill_match_game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	refill_match_game.cells[0 * GameState.WIDTH + 6] = 2
	refill_match_game.cells[1 * GameState.WIDTH + 6] = 2
	seed(12345)
	var expected_refill_kind := randi_range(0, GameState.KIND_COUNT - 1)
	seed(12345)
	refill_match_game.cells[6 * GameState.WIDTH + 6] = -1
	refill_match_game._clear_cells_and_apply_gravity({6 * GameState.WIDTH + 6: true}, [])
	if expected_refill_kind == 2:
		_check(refill_match_game._find_matches().size() >= 3, "random refill is allowed to create a match")
	else:
		_check(refill_match_game.cells[0 * GameState.WIDTH + 6] == expected_refill_kind, "refill uses the single random gem without rerolling")

	# Two removals in one column must pull every surviving gem down in order.
	var multi_game = GameState.new()
	multi_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			multi_game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	multi_game.special_types.fill(GameState.SPECIAL_NONE)
	var untouched_before: Array[int] = []
	for row in range(GameState.HEIGHT):
		untouched_before.append(multi_game.cells[row * GameState.WIDTH + 4])
	multi_game.special_types[6 * GameState.WIDTH + 5] = GameState.SPECIAL_BOMB
	multi_game._clear_cells_and_apply_gravity({1 * GameState.WIDTH + 5: true, 4 * GameState.WIDTH + 5: true}, [])
	var expected_survivors: Array[int] = [0, 4, 1, 0, 2]
	var multi_fall_order_ok := true
	for offset in range(expected_survivors.size()):
		var row := offset + 2
		if multi_game.cells[row * GameState.WIDTH + 5] != expected_survivors[offset]:
			multi_fall_order_ok = false
	_check(multi_fall_order_ok, "multiple cleared spaces pull all remaining gems down in order")
	_check(multi_game.special_types[6 * GameState.WIDTH + 5] == GameState.SPECIAL_BOMB, "falling special gems keep their special type")
	var untouched_multi_ok := true
	for row in range(GameState.HEIGHT):
		if multi_game.cells[row * GameState.WIDTH + 4] != untouched_before[row]:
			untouched_multi_ok = false
	_check(untouched_multi_ok, "a column with no cleared gems remains byte-for-byte unchanged")


	var shaped = GameState.new()
	shaped.start_new_game(20, {"board_shape": "diamond"})
	var inactive_count := 0
	for i in range(shaped.active_cells.size()):
		if not shaped.is_cell_active(i):
			inactive_count += 1
			_check(shaped.cells[i] == -1, "inactive diamond cell stays empty")
	_check(inactive_count > 0, "non-square board silhouette removes cells")
	_check(shaped._find_matches().is_empty(), "shaped board starts without automatic matches")



func _test_rainbow_normal_combo() -> void:
	var rainbow_game := GameState.new()
	rainbow_game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			var index := row * GameState.WIDTH + col
			rainbow_game.cells[index] = (row * 2 + col) % GameState.KIND_COUNT
			rainbow_game.special_types[index] = GameState.SPECIAL_NONE
	var rainbow_cell := 3 * GameState.WIDTH + 3
	var normal_cell := rainbow_cell + 1
	rainbow_game.cells[normal_cell] = 4
	rainbow_game.special_types[rainbow_cell] = GameState.SPECIAL_RAINBOW
	var expected_colour_count := 0
	for kind in rainbow_game.cells:
		if kind == 4:
			expected_colour_count += 1
	var moves_before := rainbow_game.moves_left
	_check(rainbow_game.try_swap(rainbow_cell, normal_cell), "rainbow gem accepts a swap with a normal gem")
	_check(rainbow_game.moves_left == moves_before - 1, "rainbow and normal combo consumes exactly one move")
	_check(rainbow_game.cleared_by_color[4] >= expected_colour_count, "rainbow and normal combo clears every gem of the selected colour")

	# Propeller combinations must choose two distinct active targets.
	var propeller_game := GameState.new()
	propeller_game.start_new_game(20, {"board_shape": "square"})
	var propeller_cell := 3 * GameState.WIDTH + 3
	var first_target := propeller_game._random_target_cell(propeller_cell)
	var second_target := propeller_game._random_target_cell(propeller_cell, first_target)
	_check(first_target != second_target, "propeller combo selects two distinct target cells")
	_check(propeller_game.is_cell_active(first_target) and propeller_game.is_cell_active(second_target), "propeller combo targets are active board cells")


func _test_cascade_resolution() -> void:
	# A falling gem completes a match after the first clear; the resolver
	# must detect and remove that second wave without compacting other columns.
	var cascade := GameState.new()
	cascade.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			var index := row * GameState.WIDTH + col
			cascade.cells[index] = (row * 2 + col * 2) % GameState.KIND_COUNT
			cascade.special_types[index] = GameState.SPECIAL_NONE
	var falling_source := 3 * GameState.WIDTH + 3
	var first_clear := 4 * GameState.WIDTH + 3
	cascade.cells[4 * GameState.WIDTH + 2] = 2
	cascade.cells[4 * GameState.WIDTH + 3] = 0
	cascade.cells[4 * GameState.WIDTH + 4] = 2
	cascade.cells[falling_source] = 2
	var unaffected_before: Array[int] = []
	for row in range(GameState.HEIGHT):
		for col in [0, 1, 5, 6]:
			unaffected_before.append(cascade.cells[row * GameState.WIDTH + col])
	cascade._clear_cells_and_apply_gravity({first_clear: true}, [])
	_check(cascade.cells[4 * GameState.WIDTH + 3] == 2, "first gravity pass drops the intended gem into the cascade row")
	_check(cascade._find_matches().has(4 * GameState.WIDTH + 2), "gravity-created horizontal match is detected")
	var unaffected_after: Array[int] = []
	for row in range(GameState.HEIGHT):
		for col in [0, 1, 5, 6]:
			unaffected_after.append(cascade.cells[row * GameState.WIDTH + col])
	_check(unaffected_after == unaffected_before, "first cascade gravity pass leaves unrelated columns unchanged")
	cascade._resolve_all_matches()
	_check(cascade._find_matches().is_empty(), "cascade resolver continues until no automatic matches remain")

	# Provenance follows the same surviving gem through a second fall.
	var provenance := GameState.new()
	provenance.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			var index := row * GameState.WIDTH + col
			provenance.cells[index] = (row * 2 + col * 2) % GameState.KIND_COUNT
			provenance.special_types[index] = GameState.SPECIAL_NONE
	var original_source := 4 * GameState.WIDTH + 3
	var first_destination := 5 * GameState.WIDTH + 3
	var final_destination := 6 * GameState.WIDTH + 3
	var tracked_kind := provenance.cells[original_source]
	provenance._clear_cells_and_apply_gravity({first_destination: true}, [])
	_check(provenance.cells[first_destination] == tracked_kind, "first cascade pass moves the tracked gem into the intermediate cell")
	provenance._clear_cells_and_apply_gravity({final_destination: true}, [])
	_check(provenance.cells[final_destination] == tracked_kind, "second cascade pass moves the same survivor to its final cell")
	var has_original_to_final := false
	var has_stale_intermediate := false
	for movement in provenance.last_gravity_movements:
		if int(movement.get("from", -1)) == original_source and int(movement.get("to", -1)) == final_destination:
			has_original_to_final = true
		if int(movement.get("from", -1)) == original_source and int(movement.get("to", -1)) == first_destination:
			has_stale_intermediate = true
	_check(has_original_to_final, "cascade movement metadata maps the original source directly to the final destination")
	_check(not has_stale_intermediate, "cascade movement metadata contains no stale intermediate destination")


func _test_match_patterns() -> void:
	var horizontal := GameState.new()
	horizontal.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			horizontal.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	var horizontal_cells: Array[int] = [3 * GameState.WIDTH + 1, 3 * GameState.WIDTH + 2, 3 * GameState.WIDTH + 3]
	for index in horizontal_cells:
		horizontal.cells[index] = 4
	var horizontal_matches: Array = horizontal._find_matches()
	_check(horizontal_matches.size() == 3 and horizontal_matches.has(horizontal_cells[0]) and horizontal_matches.has(horizontal_cells[2]), "horizontal three-gem match detects exactly its three cells")

	var vertical := GameState.new()
	vertical.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			vertical.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	var vertical_cells: Array[int] = []
	for row in range(1, 5):
		var index := row * GameState.WIDTH + 5
		vertical.cells[index] = 3
		vertical_cells.append(index)
	var vertical_matches: Array = vertical._find_matches()
	_check(vertical_matches.size() == 4, "vertical four-gem match detects all four cells")

	var five_run := GameState.new()
	five_run.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			five_run.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	var five_cells: Array[int] = []
	for col in range(1, 6):
		var index := 2 * GameState.WIDTH + col
		five_run.cells[index] = 1
		five_cells.append(index)
	_check(five_run._find_matches().size() == 5, "horizontal five-gem run detects all five cells")

	var square := GameState.new()
	square.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			square.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	var square_cells: Array[int] = [2 * GameState.WIDTH + 2, 2 * GameState.WIDTH + 3, 3 * GameState.WIDTH + 2, 3 * GameState.WIDTH + 3]
	for index in square_cells:
		square.cells[index] = 4
	var square_matches: Array = square._find_matches()
	var square_detected := true
	for index in square_cells:
		if not square_matches.has(index):
			square_detected = false
	_check(square_detected, "same-colour two-by-two square detects all four cells")


func _test_move_boundaries() -> void:
	var game := GameState.new()
	game.start_new_game(5, {"board_shape": "square"})
	var original: Array[int] = game.cells.duplicate()
	_check(not game.try_swap(-1, 0), "swap rejects a negative cell index")
	_check(not game.try_swap(0, GameState.WIDTH * GameState.HEIGHT), "swap rejects an index beyond the board")
	_check(not game.try_swap(0, 8), "swap rejects diagonal non-neighbour cells")
	_check(not game.try_swap(0, 0), "swap rejects a cell swapped with itself")
	_check(game.cells == original and game.moves_left == 5, "invalid swap attempts never alter the board or consume moves")

	game.chain_layers[0] = 1
	var locked_snapshot: Array[int] = game.cells.duplicate()
	_check(not game.try_swap(0, 1), "swap rejects a chain-locked gem")
	_check(game.cells == locked_snapshot and game.moves_left == 5, "locked swap preserves board state and move count")

	game.chain_layers[0] = 0
	game.moves_left = 0
	_check(not game.try_swap(0, 1), "swap rejects input after moves are exhausted")
	_check(game.cells == locked_snapshot and game.moves_left == 0, "exhausted-move rejection leaves the board unchanged")


func _test_gravity_metadata() -> void:
	var game := GameState.new()
	game.start_new_game(20, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			game.cells[row * GameState.WIDTH + col] = (row * 2 + col) % GameState.KIND_COUNT
	game.special_types.fill(GameState.SPECIAL_NONE)
	var special_source := 2 * GameState.WIDTH + 6
	var special_destination := 3 * GameState.WIDTH + 6
	game.special_types[special_source] = GameState.SPECIAL_BOMB
	var source_kind := game.cells[special_source]
	game._clear_cells_and_apply_gravity({special_destination: true}, [])
	var found_exact_move := false
	for movement in game.last_gravity_movements:
		if int(movement.get("from", -1)) == special_source and int(movement.get("to", -1)) == special_destination:
			found_exact_move = int(movement.get("kind", -1)) == source_kind and int(movement.get("special", -1)) == GameState.SPECIAL_BOMB
	_check(found_exact_move, "gravity records the exact source, destination, colour and special type of a falling gem")
	_check(game.last_spawned_cells.size() == 1 and int(game.last_spawned_cells[0]) == 6, "gravity records the newly spawned gem at the top of the affected column")
	_check(game.special_types[special_destination] == GameState.SPECIAL_BOMB, "falling special gem retains its booster identity")

func _test_gem_rendering() -> void:
	var tile = GemTile.new()
	tile.size = Vector2(100, 100)
	root.add_child(tile)
	await process_frame
	await process_frame
	_check(is_instance_valid(tile.painter), "gem painter is created when tile enters the tree")
	_check(tile.painter.size.x > 0.0 and tile.painter.size.y > 0.0, "gem painter receives a non-zero tile rectangle")
	_check(tile.painter.size == tile.size, "gem painter fills the tile rectangle")

	var palette: Array[Color] = [
		Color("#f36b91"),
		Color("#55c9e8"),
		Color("#ffbd59"),
		Color("#8b83f6"),
		Color("#68d6a0")
	]
	for kind in range(5):
		tile.set_gem_visual(kind, palette[kind], true)
		_check(tile.painter.show_gem, "gem type %d is enabled for drawing" % kind)
		_check(tile.painter.gem_kind == kind, "gem type %d reaches painter" % kind)
		_check(tile.painter.gem_color == palette[kind], "gem type %d keeps its assigned colour" % kind)
		_check(tile.painter._shape_points(kind, Vector2(50, 50), 30.0).size() >= 5, "gem type %d has a drawable shape" % kind)
	for special in range(1, 7):
		tile.set_gem_visual(2, palette[2], true, special)
		_check(tile.painter.special_type == special, "special gem type %d reaches its dedicated painter" % special)
	tile.set_gem_visual(0, palette[0], false)
	_check(not tile.painter.show_gem, "hidden-gem state is respected")
	tile.queue_free()
	await process_frame

func _test_board_view() -> void:
	var board = BoardView.new()
	board.size = Vector2(350, 420)
	root.add_child(board)
	await process_frame
	await process_frame
	_check(board.tile_buttons.size() == 49, "board view creates 49 tile controls")
	var visible_count := 0
	var coloured_count := 0
	for tile in board.tile_buttons:
		if is_instance_valid(tile.painter) and tile.painter.show_gem:
			visible_count += 1
			if tile.painter.gem_color != Color.WHITE and tile.painter.gem_color.a > 0.0:
				coloured_count += 1
			if tile.painter.size.x <= 0.0 or tile.painter.size.y <= 0.0:
				_check(false, "each board gem painter has a visible rectangle")
	_check(visible_count == 49, "all active square-board gems are marked visible")
	_check(coloured_count == 49, "all board gems receive non-white colours")

	# Rocket projectiles must stop at the first and last playable cells,
	# not travel through inactive holes in shaped boards.
	board.game.start_new_game(20, {"board_shape": "diamond"})
	var horizontal_ends: Array[Vector2] = board._special_line_endpoints(3, true)
	var vertical_ends: Array[Vector2] = board._special_line_endpoints(21, false)
	_check(horizontal_ends.size() == 2, "horizontal rocket finds both active ends on a shaped board")
	if horizontal_ends.size() == 2:
		_check(horizontal_ends[0].distance_to(board._special_cell_center(1)) < 0.1 and horizontal_ends[1].distance_to(board._special_cell_center(5)) < 0.1, "horizontal rocket endpoints skip inactive edge cells")
	_check(vertical_ends.size() == 2, "vertical rocket finds both active ends on a shaped board")
	if vertical_ends.size() == 2:
		_check(vertical_ends[0].distance_to(board._special_cell_center(7)) < 0.1 and vertical_ends[1].distance_to(board._special_cell_center(35)) < 0.1, "vertical rocket endpoints skip inactive edge cells")
	board.game.start_new_game(20, {"board_shape": "square"})

	# A provenance movement or refill must animate even if the final tile
	# happens to display the same colour/special state as before.
	board._previous_cells = board.game.cells.duplicate()
	board._previous_specials = board.game.special_types.duplicate()
	board._gravity_source_by_destination[0] = 1
	_check(board._tile_needs_movement_animation(0), "a provenance-tracked gem animates even when its displayed colour is unchanged")
	board._gravity_source_by_destination.clear()
	board._spawned_cell_lookup[0] = true
	_check(board._tile_needs_movement_animation(0), "a newly spawned gem animates even when its displayed colour is unchanged")
	board._spawned_cell_lookup.clear()
	board._pending_swap.assign([0, 1])
	board._previous_cells[0] = (board.game.cells[0] + 1) % GameState.KIND_COUNT
	_check(not board._tile_needs_movement_animation(0), "a surviving swapped gem does not receive a false falling animation")
	board._pending_swap.clear()

	# Every special type must create a visible animated projectile or blast,
	# and its transform must change while the effect is playing.
	var special_animation_types: Array[int] = [
		GameState.SPECIAL_ROCKET_H, GameState.SPECIAL_ROCKET_V,
		GameState.SPECIAL_RAINBOW, GameState.SPECIAL_BOMB,
		GameState.SPECIAL_PROPELLER, GameState.SPECIAL_ZEKA_GUARDIAN
	]
	# Projectile direction markers use centred polygon geometry, not font glyphs.
	var arrow_probe := board._spawn_special_projectile(Vector2(100, 100), Vector2(180, 100), Color("#ff765f"), "➤", 0.08)
	var arrow_geometry_found := false
	for child in arrow_probe.get_children():
		if child is Polygon2D and child.polygon.size() == 7:
			arrow_geometry_found = true
	_check(arrow_geometry_found, "special projectile arrow is centred geometry attached to its moving core")
	await create_timer(0.18).timeout

	for special_type in special_animation_types:
		board.game.last_special_activations.clear()
		board.game.last_special_activations.append({"cell": 24, "type": special_type, "target": 31})
		board.game.last_special_clear_cells.assign([17, 24, 31, 38])
		board._capture_board_state()
		var effects_before: int = board._special_effect_spawn_count
		board._play_special_activation_effects()
		_check(board._special_effect_spawn_count > effects_before, "special type %d creates a visible animated effect" % special_type)
		if not board._special_effect_nodes.is_empty():
			var animated_effect: Node2D = board._special_effect_nodes[board._special_effect_nodes.size() - 1]
			var initial_position := animated_effect.position
			var initial_scale := animated_effect.scale
			await create_timer(0.10).timeout
			_check(is_instance_valid(animated_effect) and (animated_effect.position.distance_to(initial_position) > 0.5 or animated_effect.scale.distance_to(initial_scale) > 0.01), "special type %d visibly changes position or size during animation" % special_type)
	board.game.last_special_activations.clear()
	board.game.last_special_clear_cells.clear()

	# Cleared replacement tiles must remain hidden between the break beat
	# and gravity setup; revealing them early creates a visible reappearance.
	var break_cell := 10
	var break_tile: Button = board.tile_buttons[break_cell]
	board._break_hidden_tiles.clear()
	board._break_hidden_tiles.append(break_cell)
	break_tile.visible = false
	board.game.last_cleared_gems = [
		{"cell": break_cell, "kind": board.game.cells[break_cell], "special": GameState.SPECIAL_NONE, "cascade": 0}
	]
	await board._play_match_break_effects()
	_check(not break_tile.visible, "replacement gem stays hidden after break effects until gravity setup")
	board.game.last_cleared_gems.clear()
	board._refresh_board(true)
	_check(break_tile.visible, "gravity setup restores the real destination tile in the same frame as ghost creation")
	_check(is_equal_approx(break_tile.modulate.a, 0.0) or board._gravity_ghosts.is_empty(), "gravity destination is hidden behind its falling ghost")
	while board._is_animating:
		await process_frame
	board._break_hidden_tiles.clear()

	# A special's source/target pulses and impact blast must all finish
	# before the break phase is allowed to begin.
	board.game.last_special_activations = [
		{"cell": 24, "type": GameState.SPECIAL_BOMB}
	]
	board.game.last_special_clear_cells = [24, 25, 31]
	board._play_special_activation_effects()
	_check(not board._special_effect_nodes.is_empty(), "special activation registers every live projectile, blast and flash")
	await board._wait_for_special_effects()
	_check(board._special_effect_nodes.is_empty(), "special effects fully finish before break animation can start")
	board.game.last_special_activations.clear()
	board.game.last_special_clear_cells.clear()

	# Multiple boosters may send projectiles to one shared target. Keep both
	# travelling projectiles, but render only one impact blast for that cell.
	board._special_blasted_cells.clear()
	var shared_target := 31
	var shared_center: Vector2 = board._special_cell_center(shared_target)
	var blast_count_before: int = board._special_effect_spawn_count
	board._spawn_special_projectile(Vector2(80, 80), shared_center, Color("#ff765f"), "➤", 0.06)
	board._spawn_special_projectile(Vector2(120, 80), shared_center, Color("#62d9ff"), "➤", 0.06)
	await create_timer(0.24).timeout
	_check(board._special_effect_spawn_count - blast_count_before == 3, "overlapping special projectiles keep both launches but create one shared impact blast")
	_check(board._special_blasted_cells.has(shared_target), "shared impact cell is registered once for the current special wave")

	# A move's visual phases must be serialized: booster, clear, gravity, input.
	var phase_order: Array[String] = []
	var input_lock_samples: Array[bool] = []
	var phase_callback := func(phase: String) -> void:
		phase_order.append(phase)
		input_lock_samples.append(board._is_animating)
	board.resolution_phase_changed.connect(phase_callback)
	board.game.last_special_activations.assign([
		{"cell": 24, "type": GameState.SPECIAL_ROCKET_H}
	])
	board.game.last_special_clear_cells.assign([21, 22, 23, 24, 25, 26, 27])
	board.game.last_cleared_gems = [
		{"cell": 24, "kind": 2, "special": GameState.SPECIAL_NONE, "cascade": 0}
	]
	board._capture_board_state()
	board._run_resolution_sequence()
	await create_timer(1.15).timeout
	board.resolution_phase_changed.disconnect(phase_callback)
	var input_locked_through_phases := input_lock_samples.size() == 4
	for was_locked in input_lock_samples:
		input_locked_through_phases = input_locked_through_phases and was_locked
	_check(phase_order == ["special_effects", "clear_effects", "gravity", "ready"], "turn phases run in booster-clear-gravity order")
	_check(input_locked_through_phases and not board._is_animating, "player input stays locked until all visual phases finish")
	board.game.last_special_activations.clear()
	board.game.last_special_clear_cells.clear()
	board.game.last_cleared_gems.clear()

	# A simple selection change must repaint only the selected tile.
	var updates_before: int = board._tile_visual_update_count
	board.selected_index = 3
	board._refresh_board()
	_check(board._tile_visual_update_count - updates_before == 1, "selecting one gem updates only that tile")
	updates_before = board._tile_visual_update_count
	board.selected_index = -1
	board._refresh_board()
	_check(board._tile_visual_update_count - updates_before == 1, "clearing selection updates only the previous tile")

	# Changing only a chain/ice overlay must not animate the gem itself.
	var overlay_tile: Button = board.tile_buttons[1]
	var overlay_position: Vector2 = overlay_tile.position
	board._capture_board_state()
	board.game.chain_layers[1] += 1
	board._refresh_board(true)
	_check(overlay_tile.position == overlay_position, "changing a chain overlay never moves its unchanged gem")
	_check(not board._is_animating, "overlay-only update does not start a gem movement animation")
	_check(overlay_tile.painter.chain_layer == 1, "board passes the chain layer to the gem painter")
	_check(overlay_tile.text.is_empty(), "chain appearance is drawn as links instead of a text symbol")
	_check(overlay_tile.painter.show_gem, "a chained tile still displays its original coloured gem")

	# Ice must visibly cover the entire gem tile with a frosted casing and
	# cracks, while preserving the underlying gem colour and shape.
	var frozen_tile: Button = board.tile_buttons[2]
	var frozen_position: Vector2 = frozen_tile.position
	var frozen_gem_color: Color = frozen_tile.painter.gem_color
	board._capture_board_state()
	board.game.ice_layers[2] = 1
	board._refresh_board(true)
	_check(frozen_tile.painter.ice_layer == 1, "board passes the ice layer to the gem painter")
	_check(frozen_tile.position == frozen_position and not board._is_animating, "adding ice never moves the frozen gem")
	_check(frozen_tile.painter.show_gem and frozen_tile.painter.gem_color == frozen_gem_color, "frozen casing preserves the gem underneath")
	_check(frozen_tile.text.is_empty(), "ice casing is drawn over the tile instead of using a tiny text badge")

	# Regression test: a refill must not flash/fade the whole board.
	var changed_tile: Button = board.tile_buttons[0]
	var steady_tile: Button = board.tile_buttons[1]
	var changed_destination: Vector2 = changed_tile.global_position
	var steady_position: Vector2 = steady_tile.position
	var previous_kind: int = board.game.cells[0]
	board._capture_board_state()
	board.game.cells[0] = (previous_kind + 1) % GameState.KIND_COUNT
	board._refresh_board(true)
	var falling_ghost = board._gravity_ghosts.back() if not board._gravity_ghosts.is_empty() else null
	_check(falling_ghost != null and falling_ghost.global_position.y < changed_destination.y, "refilled gem ghost starts above its destination for falling animation")
	_check(not changed_tile.disabled, "active falling gem remains enabled to preserve its normal visual state")
	var falling_colour: Color = changed_tile.painter.gem_color
	_check(falling_colour != Color.WHITE and falling_colour.a > 0.99, "falling gem keeps a visible assigned colour during animation")
	_check(changed_tile.painter.show_gem, "falling gem retains its visual while the ghost animates")
	_check(is_equal_approx(changed_tile.modulate.a, 0.0), "destination placeholder stays hidden while the falling ghost is visible")
	_check(falling_ghost != null and is_equal_approx(falling_ghost.modulate.a, 1.0), "falling ghost stays fully opaque; no blink fade")
	_check(board._gravity_start_delay_for_cell(6 * GameState.WIDTH + 2) < board._gravity_start_delay_for_cell(1 * GameState.WIDTH + 2), "lower gems begin falling before upper gems to close bottom gaps first")
	_check(steady_tile.position == steady_position, "unaffected gem never moves during refill")
	_check(is_equal_approx(steady_tile.modulate.a, 1.0), "unaffected gem stays fully opaque during refill")
	await create_timer(0.85).timeout
	_check(board._gravity_ghosts.is_empty() and changed_tile.visible and is_equal_approx(changed_tile.modulate.a, 1.0), "falling ghost settles and the real tile is restored")
	_check(changed_tile.painter.show_gem and changed_tile.painter.gem_color == falling_colour, "falling gem keeps the same colour after animation")
	_check(steady_tile.position == steady_position, "unaffected gem remains stationary after animation")

	# A local gravity move in one column must not animate neighbouring or
	# distant gems whose logical cell and special type did not change.
	var local_unaffected_index := 6 * GameState.WIDTH + 4
	var local_unaffected_tile: Button = board.tile_buttons[local_unaffected_index]
	var local_unaffected_position: Vector2 = local_unaffected_tile.position
	var remote_unaffected_index := 2 * GameState.WIDTH + 1
	var remote_unaffected_tile: Button = board.tile_buttons[remote_unaffected_index]
	var remote_unaffected_position: Vector2 = remote_unaffected_tile.position
	board._capture_board_state()
	var fall_from := 5 * GameState.WIDTH + 6
	var fall_to := 6 * GameState.WIDTH + 6
	board.game.cells[fall_to] = board.game.cells[fall_from]
	board.game.cells[fall_from] = (board.game.cells[fall_from] + 1) % GameState.KIND_COUNT
	board.game.last_gravity_movements.clear()
	board.game.last_gravity_movements.append({"from": fall_from, "to": fall_to, "kind": board.game.cells[fall_to], "special": GameState.SPECIAL_NONE})
	board.game.last_spawned_cells.clear()
	board._refresh_board(true)
	_check(local_unaffected_tile.position == local_unaffected_position, "gem beside the affected column never starts moving during a local fall")
	_check(remote_unaffected_tile.position == remote_unaffected_position, "distant gem never starts moving during a local fall")
	await create_timer(0.45).timeout
	_check(local_unaffected_tile.position == local_unaffected_position and remote_unaffected_tile.position == remote_unaffected_position, "unaffected neighbouring and distant gems stay fixed for the full fall animation")

	# A cleared replacement remains hidden after its break effect; gravity
	# setup owns the reveal/hide handoff so no final-board flash can occur.
	var break_cell := 3 * GameState.WIDTH + 3
	board.game.last_cleared_gems = [
		{"cell": break_cell, "kind": 2, "special": GameState.SPECIAL_NONE, "cascade": 0}
	]
	board.tile_buttons[break_cell].visible = true
	board._play_match_break_effects()
	await create_timer(0.10).timeout
	_check(not board.tile_buttons[break_cell].visible, "replacement gem stays hidden while its match-break animation is playing")
	await create_timer(0.38).timeout
	_check(not board.tile_buttons[break_cell].visible, "replacement gem stays hidden until gravity setup starts")
	board.game.last_cleared_gems.clear()
	board._refresh_board(true)
	_check(board.tile_buttons[break_cell].visible, "gravity setup reveals the destination control as its falling ghost takes over")
	while board._is_animating:
		await process_frame

	# Final movement metadata may contain a source cell that is also another
	# gem's destination. Both original positions must survive provenance mapping.
	var chain_source_a := 4 * GameState.WIDTH + 6
	var chain_source_b := 5 * GameState.WIDTH + 6
	var chain_destination := 6 * GameState.WIDTH + 6
	var chain_source_a_pos: Vector2 = board.tile_buttons[chain_source_a].global_position
	var chain_source_b_pos: Vector2 = board.tile_buttons[chain_source_b].global_position
	board._capture_board_state()
	board.game.last_gravity_movements = [
		{"from": chain_source_a, "to": chain_source_b, "kind": board.game.cells[chain_source_b], "special": board.game.special_types[chain_source_b]},
		{"from": chain_source_b, "to": chain_destination, "kind": board.game.cells[chain_destination], "special": board.game.special_types[chain_destination]}
	]
	board.game.last_spawned_cells.clear()
	board._refresh_board(true)
	var source_a_ghost_found := false
	var source_b_ghost_found := false
	for ghost in board._gravity_ghosts:
		source_a_ghost_found = source_a_ghost_found or ghost.global_position.distance_to(chain_source_a_pos) < 1.0
		source_b_ghost_found = source_b_ghost_found or ghost.global_position.distance_to(chain_source_b_pos) < 1.0
	_check(source_a_ghost_found and source_b_ghost_found, "adjacent gravity movements preserve both original ghost sources")
	_check(_gravity_start_delay_for_cell(chain_source_a) - _gravity_start_delay_for_cell(chain_destination) >= 0.079, "bottom-up gravity stagger gives lower rows time to settle")
	while board._is_animating:
		await process_frame
	board.game.last_gravity_movements.clear()

	# Movement provenance must animate a gem even when its colour and special
	# type happen to equal the values previously displayed at the destination.
	var same_colour_source := 4 * GameState.WIDTH + 2
	var same_colour_destination := 5 * GameState.WIDTH + 2
	var same_colour_tile: Button = board.tile_buttons[same_colour_destination]
	var same_colour_source_position: Vector2 = board.tile_buttons[same_colour_source].global_position
	board._capture_board_state()
	board.game.last_gravity_movements.clear()
	board.game.last_gravity_movements.append({
		"from": same_colour_source,
		"to": same_colour_destination,
		"kind": board.game.cells[same_colour_destination],
		"special": board.game.special_types[same_colour_destination]
	})
	board.game.last_spawned_cells.clear()
	board._refresh_board(true)
	var provenance_ghost_found := false
	for ghost in board._gravity_ghosts:
		if ghost.global_position.distance_to(same_colour_source_position) < 1.0:
			provenance_ghost_found = true
	_check(provenance_ghost_found, "gravity provenance starts the falling ghost at the exact source even when colour and special type are unchanged")
	await create_timer(0.45).timeout
	board.game.cells[0] = -1
	board._refresh_board()
	_check(not board.tile_buttons[0].painter.show_gem, "empty gravity cell is rendered without a replacement gem")
	_check(board.tile_buttons[0].disabled, "empty gravity cell cannot be selected")
	board.queue_free()
	await process_frame



func _test_advanced_invariants() -> void:
	# Campaign-wide integration audit: every configured stage must produce a
	# valid playable board, preserve its silhouette, and expose a legal hint.
	var campaign := LevelManager.new()
	var valid_shapes: Array[String] = ["square", "diamond", "clipped", "hourglass", "staircase", "islands"]
	for level_number in range(1, campaign.get_level_count() + 1):
		var config: Dictionary = campaign.get_level(level_number)
		var stage := GameState.new()
		stage.start_new_game(int(config.get("moves", 0)), config)
		var stage_label := "stage %d" % level_number
		_check(config.get("board_shape", "") in valid_shapes, "%s uses a supported board silhouette" % stage_label)
		_check(stage.moves_left > 0 and stage.goal_color >= 0 and stage.goal_color < GameState.KIND_COUNT and stage.goal_color_count > 0, "%s has valid move and objective settings" % stage_label)
		_check(stage.cells.size() == GameState.WIDTH * GameState.HEIGHT and stage.special_types.size() == stage.cells.size(), "%s has complete board arrays" % stage_label)
		var board_values_valid := true
		for cell_index in range(stage.cells.size()):
			if stage.is_cell_active(cell_index):
				if stage.crate_layers[cell_index] > 0:
					if stage.cells[cell_index] != -1:
						board_values_valid = false
				elif stage.cells[cell_index] < 0 or stage.cells[cell_index] >= GameState.KIND_COUNT:
					board_values_valid = false
			elif stage.cells[cell_index] != -1 or stage.special_types[cell_index] != GameState.SPECIAL_NONE:
				board_values_valid = false
		_check(board_values_valid, "%s keeps all active and inactive cells valid" % stage_label)
		_check(stage._find_matches().is_empty(), "%s starts without a free automatic match" % stage_label)
		var stage_hint: Array[int] = stage.find_hint_move()
		_check(stage_hint.size() == 2 and stage.is_adjacent(stage_hint[0], stage_hint[1]), "%s always provides an adjacent legal hint" % stage_label)
		if stage_hint.size() == 2:
			var before_hint_cells: Array[int] = stage.cells.duplicate()
			var before_hint_specials: Array[int] = stage.special_types.duplicate()
			_check(stage._is_valid_match_swap(stage_hint[0], stage_hint[1]), "%s hint is independently validated by swap rules" % stage_label)
			_check(stage.cells == before_hint_cells and stage.special_types == before_hint_specials, "%s hint evaluation never mutates the board" % stage_label)

	# Locked cells and exhausted turns must reject input without side effects.
	var guarded := GameState.new()
	var guarded_config: Dictionary = campaign.get_level(17)
	guarded.start_new_game(guarded_config.moves, guarded_config)
	var locked_index := -1
	for cell_index in range(guarded.cells.size()):
		if guarded.is_cell_active(cell_index) and guarded.is_cell_locked(cell_index):
			locked_index = cell_index
			break
	if locked_index >= 0:
		var neighbour := -1
		for candidate in range(guarded.cells.size()):
			if guarded.is_adjacent(locked_index, candidate):
				neighbour = candidate
				break
		if neighbour >= 0:
			var locked_snapshot: Array[int] = guarded.cells.duplicate()
			var locked_moves: int = guarded.moves_left
			_check(not guarded.try_swap(locked_index, neighbour), "swap involving a locked cell is rejected")
			_check(guarded.cells == locked_snapshot and guarded.moves_left == locked_moves, "rejected locked swap preserves board and move count")
	else:
		_check(false, "advanced guard fixture contains at least one active locked cell")
	var exhausted := GameState.new()
	exhausted.start_new_game(1, {"board_shape": "square"})
	var exhausted_hint: Array[int] = exhausted.find_hint_move()
	if exhausted_hint.size() == 2:
		exhausted.moves_left = 0
		var exhausted_snapshot: Array[int] = exhausted.cells.duplicate()
		_check(not exhausted.try_swap(exhausted_hint[0], exhausted_hint[1]), "zero remaining moves rejects an otherwise legal swap")
		_check(exhausted.cells == exhausted_snapshot and exhausted.moves_left == 0, "exhausted move rejection is fully side-effect free")

	# Deterministic property test: repeated multi-hole gravity compaction keeps
	# every survivor's colour and special type in its original relative order.
	for trial in range(16):
		var gravity := GameState.new()
		gravity.start_new_game(20, {"board_shape": "square"})
		for row in range(GameState.HEIGHT):
			for col in range(GameState.WIDTH):
				var index := row * GameState.WIDTH + col
				gravity.cells[index] = (row * 2 + col + trial) % GameState.KIND_COUNT
				gravity.special_types[index] = GameState.SPECIAL_NONE
		var test_column := (trial * 3) % GameState.WIDTH
		var cleared_rows: Array[int] = [1 + (trial % 2), 4 + (trial % 2)]
		var expected_kinds: Array[int] = []
		var expected_specials: Array[int] = []
		for row in range(GameState.HEIGHT - 1, -1, -1):
			if not cleared_rows.has(row):
				var source_index := row * GameState.WIDTH + test_column
				expected_kinds.append(gravity.cells[source_index])
				expected_specials.append(gravity.special_types[source_index])
		var clear_set: Dictionary = {}
		for clear_row in cleared_rows:
			clear_set[clear_row * GameState.WIDTH + test_column] = true
		gravity._clear_cells_and_apply_gravity(clear_set, [])
		var order_preserved := true
		for survivor in range(expected_kinds.size()):
			var destination_row := GameState.HEIGHT - 1 - survivor
			var destination_index := destination_row * GameState.WIDTH + test_column
			if gravity.cells[destination_index] != expected_kinds[survivor] or gravity.special_types[destination_index] != expected_specials[survivor]:
				order_preserved = false
		_check(order_preserved, "gravity property trial %d preserves every survivor in order" % trial)
		var outside_column_unchanged := true
		for row in range(GameState.HEIGHT):
			for col in range(GameState.WIDTH):
				if col == test_column:
					continue
				var index := row * GameState.WIDTH + col
				var expected_kind := (row * 2 + col + trial) % GameState.KIND_COUNT
				if gravity.cells[index] != expected_kind or gravity.special_types[index] != GameState.SPECIAL_NONE:
					outside_column_unchanged = false
		_check(outside_column_unchanged, "gravity property trial %d leaves all unrelated columns unchanged" % trial)


func _test_deep_regressions() -> void:
	# The event queue guarantees FIFO order and exactly-once activation even
	# when overlapping boosters try to enqueue the same cell repeatedly.
	var event_queue = ResolutionEventQueue.new()
	_check(event_queue.pending_count() == 0 and not event_queue.has_pending(), "resolution queue starts empty")
	_check(not event_queue.enqueue(-1), "resolution queue rejects negative cell indices")
	_check(event_queue.enqueue(12), "resolution queue accepts its first activation")
	_check(not event_queue.enqueue(12), "resolution queue deduplicates a repeated pending activation")
	_check(event_queue.enqueue(5), "resolution queue accepts a second distinct activation")
	_check(event_queue.enqueue(19), "resolution queue accepts a third distinct activation")
	_check(event_queue.pending_count() == 3, "overlapping effects leave only unique pending activations")
	_check(event_queue.pop_next() == 12, "resolution queue preserves first-in first-out order")
	_check(event_queue.was_processed(12), "dequeued activation is marked processed")
	_check(not event_queue.enqueue(12), "processed activation cannot be scheduled again")
	_check(event_queue.pop_next() == 5, "second activation follows the first")
	_check(event_queue.pop_next() == 19, "third activation follows the second")
	_check(not event_queue.has_pending() and event_queue.pop_next() == -1, "empty queue safely returns its sentinel")
	event_queue.clear()
	_check(not event_queue.was_processed(12) and event_queue.pending_count() == 0, "queue clear resets pending and processed state")
	_check(event_queue.enqueue(12) and event_queue.pop_next() == 12, "cleared queue can be reused for a new turn")

	# Priority order is deterministic, and equal-priority events remain FIFO.
	var priority_queue = ResolutionEventQueue.new()
	_check(priority_queue.enqueue(40, 3), "priority queue accepts propeller activation")
	_check(priority_queue.enqueue(41, 0), "priority queue accepts rocket activation")
	_check(priority_queue.enqueue(42, 2), "priority queue accepts rainbow activation")
	_check(priority_queue.enqueue(43, 1), "priority queue accepts bomb activation")
	_check(priority_queue.enqueue(44, 0), "priority queue accepts second rocket activation")
	_check(priority_queue.pop_next() == 41, "rockets run before lower-priority boosters")
	_check(priority_queue.pop_next() == 44, "same-priority rockets preserve their enqueue order")
	_check(priority_queue.pop_next() == 43, "bomb runs after rockets and before rainbow")
	_check(priority_queue.pop_next() == 42, "rainbow runs after bomb")
	_check(priority_queue.pop_next() == 40, "propeller runs after rainbow")
	_check(priority_queue.enqueue(45, 0), "new resolution accepts a fresh rocket activation")
	_check(priority_queue.pop_next() == 45, "fresh activation is processed after prior queue was drained")
	priority_queue.clear()
	_check(priority_queue.enqueue(40, 0) and priority_queue.pop_next() == 40, "processed cells can activate again after resolution reset")

	# Geometry and input invariants across non-rectangular boards.
	var shaped := GameState.new()
	shaped.start_new_game(12, {"board_shape": "diamond"})
	var inactive_corner := 0
	var center_cell := 3 * GameState.WIDTH + 3
	_check(not shaped.is_cell_active(inactive_corner), "diamond board excludes its far corner")
	_check(not shaped.is_adjacent(inactive_corner, 1), "inactive cells cannot participate in adjacency")
	var shape_snapshot: Array[int] = shaped.cells.duplicate()
	_check(not shaped.try_swap(inactive_corner, center_cell), "swap from an inactive shape cell is rejected")
	_check(shaped.cells == shape_snapshot and shaped.moves_left == 12, "inactive-cell swap rejection has no side effects")

	# Objective completion must satisfy all configured dimensions together.
	var objective := GameState.new()
	objective.start_new_game(10, {"goal_color": 2, "goal_color_count": 2, "chain_cells": [23], "ice_cells": [24]})
	objective.cleared_by_color[2] = 2
	objective.chains_cleared = 1
	_check(not objective.is_objective_complete(), "colour and chain progress cannot bypass an unfinished ice objective")
	objective.ice_cleared = 1
	_check(objective.is_objective_complete(), "objective completes only after colour, chain, and ice targets are all met")

	# A chain touched by multiple adjacent matched gems is counted once per clear.
	var chain_game := GameState.new()
	chain_game.start_new_game(10, {"board_shape": "square"})
	chain_game.cells.fill(1)
	chain_game.chain_layers[23] = 1
	chain_game.cells[24] = 2
	chain_game.cells[25] = 2
	chain_game.cells[26] = 2
	chain_game._clear_cells_and_apply_gravity({24: true, 25: true, 26: true}, [24, 25, 26])
	_check(chain_game.chains_cleared == 1 and chain_game.chain_layers[23] == 0, "one chain adjacent to several matched gems loses exactly one layer")
	_check(chain_game.cells[23] == 1, "chipping an adjacent chain preserves the gem beneath it")

	# Wooden crates take one hit per adjacent valid match and open into refillable cells.
	var crate_game := GameState.new()
	crate_game.start_new_game(10, {"board_shape": "square", "crate_cells": [23], "crate_hits": 1})
	crate_game.cells.fill(1)
	crate_game.cells[23] = -1
	for match_cell in [24, 25, 26]:
		crate_game.cells[match_cell] = 2
	crate_game._clear_cells_and_apply_gravity({24: true, 25: true, 26: true}, [24, 25, 26])
	_check(crate_game.crate_layers[23] == 0 and crate_game.crates_cleared == 1, "one adjacent match destroys a wooden crate completely")
	_check(crate_game.cells[23] >= 0, "destroyed crate space is refilled by gravity on the first adjacent match")
	_check(crate_game.is_objective_complete() == false, "crate destruction alone cannot bypass the colour objective")

	# Ice is chipped by a clear and its progress is recorded independently.
	var ice_game := GameState.new()
	ice_game.start_new_game(10, {"board_shape": "square"})
	ice_game.cells.fill(3)
	ice_game.ice_layers[24] = 1
	ice_game._clear_cells_and_apply_gravity({24: true}, [])
	_check(ice_game.ice_cleared == 1 and ice_game.ice_layers[24] == 0, "clearing an iced cell records exactly one ice layer")
	_check(ice_game.score >= GameState.POINTS_PER_TILE, "a real gem clear awards its base score")

	# Special effect footprints are clipped to the board edges.
	var bomb_game := GameState.new()
	bomb_game.start_new_game(10, {"board_shape": "square"})
	bomb_game.cells.fill(0)
	bomb_game.special_types[0] = GameState.SPECIAL_BOMB
	var bomb_clear: Dictionary = {0: true}
	bomb_game._expand_special_effects(bomb_clear, -1)
	_check(bomb_clear.has(0) and bomb_clear.has(1) and bomb_clear.has(7) and bomb_clear.has(8), "corner bomb includes its valid two-by-two footprint")
	_check(not bomb_clear.has(2) and not bomb_clear.has(14), "corner bomb never spills beyond its clipped footprint")

	var rocket_game := GameState.new()
	rocket_game.start_new_game(10, {"board_shape": "square"})
	rocket_game.cells.fill(0)
	var rocket_center := 3 * GameState.WIDTH + 3
	rocket_game.special_types[rocket_center] = GameState.SPECIAL_ROCKET_H
	var rocket_clear: Dictionary = {rocket_center: true}
	rocket_game._expand_special_effects(rocket_clear, -1)
	var rocket_row_complete := true
	for col in range(GameState.WIDTH):
		if not rocket_clear.has(3 * GameState.WIDTH + col):
			rocket_row_complete = false
	_check(rocket_row_complete, "horizontal rocket clears every cell in its row")
	_check(not rocket_clear.has(2 * GameState.WIDTH + 3), "horizontal rocket leaves the adjacent row untouched")

	# Rainbow + normal clears only the selected normal colour, plus the rainbow.
	var rainbow_game := GameState.new()
	rainbow_game.start_new_game(10, {"board_shape": "square"})
	for index in range(rainbow_game.cells.size()):
		rainbow_game.cells[index] = index % GameState.KIND_COUNT
	rainbow_game.cells[24] = 4
	rainbow_game.special_types[24] = GameState.SPECIAL_RAINBOW
	var rainbow_clear: Dictionary = {24: true}
	rainbow_game._expand_special_effects(rainbow_clear, 2)
	var rainbow_targets_valid := rainbow_clear.has(24)
	for index in range(rainbow_game.cells.size()):
		if rainbow_game.cells[index] == 2 and not rainbow_clear.has(index):
			rainbow_targets_valid = false
		if rainbow_game.cells[index] != 2 and index != 24 and rainbow_clear.has(index):
			rainbow_targets_valid = false
	_check(rainbow_targets_valid, "rainbow colour targeting clears all and only gems of the chosen colour")

	# Gravity movement metadata must retain exact source and destination cells.
	var provenance := GameState.new()
	provenance.start_new_game(10, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			var cell := row * GameState.WIDTH + col
			provenance.cells[cell] = (row + col) % GameState.KIND_COUNT
			provenance.special_types[cell] = GameState.SPECIAL_NONE
	provenance.special_types[3 * GameState.WIDTH + 3] = GameState.SPECIAL_BOMB
	provenance._clear_cells_and_apply_gravity({2 * GameState.WIDTH + 3: true, 4 * GameState.WIDTH + 3: true}, [])
	var movement_records_valid := not provenance.last_gravity_movements.is_empty()
	for movement in provenance.last_gravity_movements:
		var source := int(movement.get("from", -1))
		var destination := int(movement.get("to", -1))
		if source < 0 or destination < 0 or source == destination or int(movement.get("kind", -1)) < 0:
			movement_records_valid = false
	_check(movement_records_valid, "gravity emits complete source-to-destination provenance for every moved gem")
	_check(provenance.special_types[4 * GameState.WIDTH + 3] == GameState.SPECIAL_BOMB, "gravity preserves a falling special gem's type")

	# A hole between active segments must stop gravity from crossing the gap.
	var segmented := GameState.new()
	segmented.start_new_game(10, {"board_shape": "square"})
	for row in range(GameState.HEIGHT):
		for col in range(GameState.WIDTH):
			segmented.cells[row * GameState.WIDTH + col] = (row + col) % GameState.KIND_COUNT
	var upper_segment_before: Array[int] = []
	for row in range(3):
		upper_segment_before.append(segmented.cells[row * GameState.WIDTH + 3])
	segmented.active_cells[3 * GameState.WIDTH + 3] = false
	segmented.cells[3 * GameState.WIDTH + 3] = -1
	segmented.special_types[3 * GameState.WIDTH + 3] = GameState.SPECIAL_NONE
	segmented._clear_cells_and_apply_gravity({5 * GameState.WIDTH + 3: true}, [])
	var upper_segment_unchanged := true
	for row in range(3):
		if segmented.cells[row * GameState.WIDTH + 3] != upper_segment_before[row]:
			upper_segment_unchanged = false
	_check(upper_segment_unchanged, "gravity never pulls gems across an inactive gap in a column")

	# Hint search is observational: it cannot consume a move or alter tile data.
	var hint_game := GameState.new()
	hint_game.start_new_game(9, {"board_shape": "square"})
	var hint_cells: Array[int] = hint_game.cells.duplicate()
	var hint_specials: Array[int] = hint_game.special_types.duplicate()
	var hint_moves := hint_game.moves_left
	var repeated_hint_a: Array[int] = hint_game.find_hint_move()
	var repeated_hint_b: Array[int] = hint_game.find_hint_move()
	_check(repeated_hint_a.size() == 2 and hint_game.is_adjacent(repeated_hint_a[0], repeated_hint_a[1]), "hint search returns one legal adjacent move")
	_check(repeated_hint_a == repeated_hint_b, "unchanged board produces a stable hint")
	_check(hint_game.cells == hint_cells and hint_game.special_types == hint_specials and hint_game.moves_left == hint_moves, "repeated hint searches never mutate game state")

	# Invalid special activation must be rejected without spending a turn.
	var invalid_propeller := GameState.new()
	invalid_propeller.start_new_game(7, {"board_shape": "square"})
	var propeller_moves := invalid_propeller.moves_left
	_check(not invalid_propeller.activate_propeller(24, 25), "normal gem cannot be activated as a propeller")
	_check(invalid_propeller.moves_left == propeller_moves, "rejected propeller activation does not consume a move")

	# Clearing cells records their original colour and cascade wave consistently.
	var event_game := GameState.new()
	event_game.start_new_game(10, {"board_shape": "square"})
	event_game.cells.fill(0)
	event_game.cells[24] = 3
	event_game._clear_cells_and_apply_gravity({24: true}, [24], 4)
	var event_found := false
	for event in event_game.last_cleared_gems:
		if int(event.get("cell", -1)) == 24:
			event_found = int(event.get("kind", -1)) == 3 and int(event.get("cascade", -1)) == 4
	_check(event_found, "clear-animation event preserves the removed gem colour and exact cascade index")
