extends RefCounted
class_name ZekaLevelManager

const SAVE_PATH := "user://zeka_match_progress.cfg"
const CAMPAIGN_VERSION := 2
const CHAIN_SPOTS: Array[int] = [8, 24, 40, 12, 30, 44, 3, 19, 35, 47, 15, 27, 6, 21, 33]
const ICE_SPOTS: Array[int] = [2, 16, 31, 45, 9, 23, 37, 5, 20, 34, 41, 13, 28, 42, 7]
const DIFFICULTY_NAMES: Array[String] = ["آسان", "متوسط", "سخت", "خیلی سخت", "بینهایت سخت"]
const DIFFICULTY_COUNTS: Array[int] = [5, 4, 3, 2, 1]
const BONUS_AFTER_CHAPTER: int = 15
const CHAPTER_SIZE: int = 16
const CHAPTER_COUNT: int = 4

var LEVELS: Array[Dictionary] = []
var unlocked_level: int = 1
var zeka_coins: int = 0
var regular_coins: int = 0
var completed_levels: Dictionary = {}


func _init() -> void:
	_build_levels()
	load_progress()


func _difficulty_for_rank(rank: int) -> String:
	if rank <= 5:
		return DIFFICULTY_NAMES[0]
	if rank <= 9:
		return DIFFICULTY_NAMES[1]
	if rank <= 12:
		return DIFFICULTY_NAMES[2]
	if rank <= 14:
		return DIFFICULTY_NAMES[3]
	return DIFFICULTY_NAMES[4]


func _build_levels() -> void:
	LEVELS.clear()
	var easy_goals: Array[int] = [350, 430, 520, 620, 740]
	var medium_goals: Array[int] = [850, 980, 1120, 1280]
	var hard_goals: Array[int] = [1450, 1650, 1880]
	var very_hard_goals: Array[int] = [2150, 2450]
	var extreme_goals: Array[int] = [2850]
	var easy_moves: Array[int] = [25, 25, 24, 24, 23]
	var medium_moves: Array[int] = [22, 22, 21, 21]
	var hard_moves: Array[int] = [20, 19, 19]
	var very_hard_moves: Array[int] = [18, 17]
	var extreme_moves: Array[int] = [16]
	var goals_by_rank: Array[int] = easy_goals + medium_goals + hard_goals + very_hard_goals + extreme_goals
	var moves_by_rank: Array[int] = easy_moves + medium_moves + hard_moves + very_hard_moves + extreme_moves

	for chapter in range(CHAPTER_COUNT):
		for rank in range(1, 16):
			var number: int = chapter * CHAPTER_SIZE + rank
			var difficulty := _difficulty_for_rank(rank)
			var chapter_multiplier: float = 1.0 + float(chapter) * 0.28
			var config: Dictionary = {
				"goal": int(round(float(goals_by_rank[rank - 1]) * chapter_multiplier)),
				"moves": maxi(10, moves_by_rank[rank - 1] - chapter),
				"coins": 80 + number * 5,
				"difficulty": difficulty,
				"tier": difficulty,
				"chapter": chapter + 1,
				"chapter_rank": rank,
				"is_bonus": false,
				"mechanic": "basic",
				"board_shape": _shape_for_level(chapter, rank)
			}

			if chapter == 1 and rank <= 15:
				config["mechanic"] = "chain"
				var chain_count: int = 1 + int(ceil(float(rank) * 0.65))
				config["chain_cells"] = CHAIN_SPOTS.slice(0, mini(chain_count, CHAIN_SPOTS.size()))
				config["chain_target"] = mini(chain_count, CHAIN_SPOTS.size())
				if rank <= 3:
					config["lesson"] = "آموزش زنجیر"
			elif chapter == 2:
				config["mechanic"] = "ice"
				var ice_count: int = 1 + int(ceil(float(rank) * 0.65))
				config["ice_cells"] = ICE_SPOTS.slice(0, mini(ice_count, ICE_SPOTS.size()))
				config["ice_target"] = mini(ice_count, ICE_SPOTS.size())
				if rank <= 3:
					config["lesson"] = "آموزش یخ"
			elif chapter == 3:
				config["mechanic"] = "chain_ice"
				var mixed_count: int = 1 + int(ceil(float(rank) * 0.45))
				var chain_count: int = mini(mixed_count, CHAIN_SPOTS.size())
				var ice_count: int = mini(mixed_count, ICE_SPOTS.size())
				config["chain_cells"] = CHAIN_SPOTS.slice(0, chain_count)
				config["ice_cells"] = ICE_SPOTS.slice(0, ice_count)
				config["chain_target"] = chain_count
				config["ice_target"] = ice_count
				if rank <= 3:
					config["lesson"] = "مرور ترکیبی زنجیر و یخ"

			LEVELS.append(config)

		var bonus_number: int = (chapter + 1) * CHAPTER_SIZE
		var bonus_config: Dictionary = {
			"goal": int(round(1800.0 * (1.0 + float(chapter) * 0.35))),
			"moves": 24 - chapter,
			"coins": 500 + chapter * 150,
			"difficulty": "جایزه",
			"tier": "مرحله جایزه",
			"chapter": chapter + 1,
			"chapter_rank": 16,
			"is_bonus": true,
			"mechanic": "basic" if chapter == 0 else "chain" if chapter == 1 else "ice" if chapter == 2 else "chain_ice",
			"board_shape": _shape_for_level(chapter, 16)
		}
		if chapter == 1:
			bonus_config["chain_cells"] = CHAIN_SPOTS.slice(0, 4)
			bonus_config["chain_target"] = 4
		elif chapter == 2:
			bonus_config["ice_cells"] = ICE_SPOTS.slice(0, 4)
			bonus_config["ice_target"] = 4
		elif chapter == 3:
			bonus_config["chain_cells"] = CHAIN_SPOTS.slice(0, 4)
			bonus_config["ice_cells"] = ICE_SPOTS.slice(0, 4)
			bonus_config["chain_target"] = 4
			bonus_config["ice_target"] = 4
		LEVELS.append(bonus_config)


func _shape_for_level(chapter: int, rank: int) -> String:
	# Five connected silhouettes rotate through the campaign, with a gentler
	# introduction in chapter one and more varied combinations later.
	var shapes: Array[String] = ["square", "diamond", "clipped", "hourglass", "staircase", "islands"]
	if chapter == 0 and rank <= 2:
		return "square"
	var offset := (chapter * 2 + int((rank - 1) / 3)) % shapes.size()
	return shapes[offset]


func get_level(level_number: int) -> Dictionary:
	if level_number < 1 or level_number > LEVELS.size():
		return {}
	return LEVELS[level_number - 1].duplicate(true)


func get_level_count() -> int:
	return LEVELS.size()


func is_unlocked(level_number: int) -> bool:
	return level_number >= 1 and level_number <= unlocked_level


func get_stars(level_number: int) -> int:
	return int(completed_levels.get(str(level_number), 0))


func complete_level(level_number: int, score: int) -> Dictionary:
	if level_number < 1 or level_number > LEVELS.size():
		return {}
	var config: Dictionary = get_level(level_number)
	var stars := 1
	if score >= int(config.goal) * 1.5:
		stars = 3
	elif score >= int(config.goal) * 1.2:
		stars = 2
	var key := str(level_number)
	var first_completion: bool = not completed_levels.has(key)
	completed_levels[key] = maxi(stars, get_stars(level_number))
	var coin_reward: int = 0
	var zeka_reward: int = 0
	if first_completion:
		coin_reward = int(config.coins)
		zeka_reward = 1
		regular_coins += coin_reward
		zeka_coins += zeka_reward
	if level_number == unlocked_level and unlocked_level < LEVELS.size():
		unlocked_level += 1
	save_progress()
	return {"stars": stars, "coins": coin_reward, "zeka_coins": zeka_reward, "first_completion": first_completion, "is_bonus": bool(config.get("is_bonus", false))}


func _migrate_old_progress(cfg: ConfigFile) -> void:
	var old_unlocked: int = int(cfg.get_value("progress", "unlocked_level", 1))
	var migrated_unlocked: int = old_unlocked
	if old_unlocked > 28:
		migrated_unlocked = old_unlocked + 20
	elif old_unlocked > 20:
		migrated_unlocked = old_unlocked + 12
	elif old_unlocked > 10:
		migrated_unlocked = old_unlocked + 6
	unlocked_level = clampi(migrated_unlocked, 1, LEVELS.size())
	var old_completed = cfg.get_value("levels", "completed", {})
	completed_levels = {}
	if old_completed is Dictionary:
		for old_key in old_completed:
			var old_number := int(old_key)
			var new_number := old_number
			if old_number >= 29:
				new_number = old_number + 20
			elif old_number >= 21:
				new_number = old_number + 12
			elif old_number >= 11:
				new_number = old_number + 6
			completed_levels[str(new_number)] = int(old_completed[old_key])
	cfg.set_value("progress", "campaign_version", CAMPAIGN_VERSION)
	cfg.set_value("progress", "unlocked_level", unlocked_level)
	cfg.set_value("levels", "completed", completed_levels)
	cfg.save(SAVE_PATH)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "campaign_version", CAMPAIGN_VERSION)
	cfg.set_value("progress", "unlocked_level", unlocked_level)
	cfg.set_value("wallet", "regular_coins", regular_coins)
	cfg.set_value("wallet", "zeka_coins", zeka_coins)
	cfg.set_value("levels", "completed", completed_levels)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	regular_coins = maxi(0, int(cfg.get_value("wallet", "regular_coins", 0)))
	zeka_coins = maxi(0, int(cfg.get_value("wallet", "zeka_coins", 0)))
	var version := int(cfg.get_value("progress", "campaign_version", 1))
	if version < CAMPAIGN_VERSION:
		_migrate_old_progress(cfg)
	else:
		unlocked_level = clampi(int(cfg.get_value("progress", "unlocked_level", 1)), 1, LEVELS.size())
		var saved = cfg.get_value("levels", "completed", {})
		if saved is Dictionary:
			completed_levels = saved
