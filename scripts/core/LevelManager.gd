extends RefCounted
class_name ZekaLevelManager

const SAVE_PATH := "user://zeka_match_progress.cfg"
const CHAIN_SPOTS: Array[int] = [8, 24, 40, 12, 30, 44, 3, 19, 35, 47, 15, 27]
const ICE_SPOTS: Array[int] = [2, 16, 31, 45, 9, 23, 37, 5, 20, 34, 41, 13]
var LEVELS: Array[Dictionary] = []

var unlocked_level: int = 1
var zeka_coins: int = 0
var regular_coins: int = 0
var completed_levels: Dictionary = {}


func _init() -> void:
	_build_levels()
	load_progress()


func _build_levels() -> void:
	LEVELS.clear()
	var goals: Array[int] = [
		350, 500, 650, 800, 1050, 1150, 1300, 1450, 1600, 1900,
		2050, 2250, 2450, 2650, 2950, 3150, 3400, 3650, 3900, 4300,
		4550, 4850, 5150, 5450, 5900, 6200, 6550, 6900, 7300, 7900,
		8300, 8700, 9200, 9700, 10300
	]
	var moves: Array[int] = [
		24, 24, 23, 23, 25, 22, 22, 21, 21, 23,
		20, 20, 19, 19, 21, 18, 18, 17, 17, 19,
		16, 16, 15, 15, 17, 14, 14, 13, 13, 15,
		15, 14, 14, 13, 13
	]
	for i in range(goals.size()):
		var number := i + 1
		var config: Dictionary = {
			"goal": goals[i],
			"moves": moves[i],
			"coins": 80 + number * 5,
			"tier": "آموزشی" if number <= 3 else "آسان" if number <= 10 else "متوسط"
		}
		if number >= 11 and number <= 20:
			var chain_count := number - 10
			config["mechanic"] = "chain"
			config["chain_cells"] = CHAIN_SPOTS.slice(0, chain_count)
			config["chain_target"] = chain_count
			config["tier"] = "آموزش زنجیر" if number <= 13 else "تمرین زنجیر"
		elif number >= 21 and number <= 28:
			var ice_count := number - 20
			config["mechanic"] = "ice"
			config["ice_cells"] = ICE_SPOTS.slice(0, ice_count)
			config["ice_target"] = ice_count
			config["tier"] = "آموزش یخ" if number <= 23 else "تمرین یخ"
		elif number >= 29:
			var mixed_count := number - 28
			var chain_count := mini(2 + mixed_count, 6)
			var ice_count := mini(1 + mixed_count, 5)
			config["mechanic"] = "chain_ice"
			config["chain_cells"] = CHAIN_SPOTS.slice(0, chain_count)
			config["ice_cells"] = ICE_SPOTS.slice(0, ice_count)
			config["chain_target"] = chain_count
			config["ice_target"] = ice_count
			config["tier"] = "ترکیبی"
		LEVELS.append(config)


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
	return {"stars": stars, "coins": coin_reward, "zeka_coins": zeka_reward, "first_completion": first_completion}


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_level", unlocked_level)
	cfg.set_value("wallet", "regular_coins", regular_coins)
	cfg.set_value("wallet", "zeka_coins", zeka_coins)
	cfg.set_value("levels", "completed", completed_levels)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked_level = clampi(int(cfg.get_value("progress", "unlocked_level", 1)), 1, LEVELS.size())
	regular_coins = maxi(0, int(cfg.get_value("wallet", "regular_coins", 0)))
	zeka_coins = maxi(0, int(cfg.get_value("wallet", "zeka_coins", 0)))
	var saved = cfg.get_value("levels", "completed", {})
	if saved is Dictionary:
		completed_levels = saved
