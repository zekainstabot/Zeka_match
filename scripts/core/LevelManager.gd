extends RefCounted
class_name ZekaLevelManager

const SAVE_PATH := "user://zeka_match_progress.cfg"

# Authored progression: gentle introduction, steady growth, then challenge milestones.
const LEVELS: Array[Dictionary] = [
	{"goal": 350, "moves": 24, "coins": 80, "tier": "آموزشی"},
	{"goal": 500, "moves": 24, "coins": 85, "tier": "آسان"},
	{"goal": 650, "moves": 23, "coins": 90, "tier": "آسان"},
	{"goal": 800, "moves": 23, "coins": 95, "tier": "آسان"},
	{"goal": 1050, "moves": 25, "coins": 110, "tier": "جایزه‌ای"},
	{"goal": 1150, "moves": 22, "coins": 100, "tier": "متوسط"},
	{"goal": 1300, "moves": 22, "coins": 105, "tier": "متوسط"},
	{"goal": 1450, "moves": 21, "coins": 110, "tier": "متوسط"},
	{"goal": 1600, "moves": 21, "coins": 115, "tier": "متوسط"},
	{"goal": 1900, "moves": 23, "coins": 130, "tier": "جایزه‌ای"},
	{"goal": 2050, "moves": 20, "coins": 120, "tier": "متوسط"},
	{"goal": 2250, "moves": 20, "coins": 125, "tier": "متوسط"},
	{"goal": 2450, "moves": 19, "coins": 130, "tier": "سخت"},
	{"goal": 2650, "moves": 19, "coins": 135, "tier": "سخت"},
	{"goal": 2950, "moves": 21, "coins": 150, "tier": "جایزه‌ای"},
	{"goal": 3150, "moves": 18, "coins": 140, "tier": "سخت"},
	{"goal": 3400, "moves": 18, "coins": 145, "tier": "سخت"},
	{"goal": 3650, "moves": 17, "coins": 150, "tier": "سخت"},
	{"goal": 3900, "moves": 17, "coins": 155, "tier": "سخت"},
	{"goal": 4300, "moves": 19, "coins": 175, "tier": "جایزه‌ای"},
	{"goal": 4550, "moves": 16, "coins": 165, "tier": "خیلی سخت"},
	{"goal": 4850, "moves": 16, "coins": 170, "tier": "خیلی سخت"},
	{"goal": 5150, "moves": 15, "coins": 175, "tier": "خیلی سخت"},
	{"goal": 5450, "moves": 15, "coins": 180, "tier": "خیلی سخت"},
	{"goal": 5900, "moves": 17, "coins": 200, "tier": "جایزه‌ای"},
	{"goal": 6200, "moves": 14, "coins": 190, "tier": "خیلی سخت"},
	{"goal": 6550, "moves": 14, "coins": 195, "tier": "خیلی سخت"},
	{"goal": 6900, "moves": 13, "coins": 200, "tier": "خیلی سخت"},
	{"goal": 7300, "moves": 13, "coins": 210, "tier": "خیلی سخت"},
	{"goal": 7900, "moves": 15, "coins": 240, "tier": "جایزه‌ای"}
]

var unlocked_level: int = 1
var zeka_coins: int = 0
var regular_coins: int = 0
var completed_levels: Dictionary = {}


func _init() -> void:
	load_progress()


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
