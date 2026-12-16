extends RefCounted
class_name ZekaResolutionEventQueue

# Stable priority queue: lower priority values run first, preserving enqueue
# order for events with the same priority. A cell is processed once per turn.
var _pending: Array[Dictionary] = []
var _queued: Dictionary = {}
var _processed: Dictionary = {}
var _sequence: int = 0


func enqueue(cell_index: int, priority: int = 100) -> bool:
	if cell_index < 0 or _queued.has(cell_index) or _processed.has(cell_index):
		return false
	_queued[cell_index] = true
	_pending.append({"cell": cell_index, "priority": priority, "sequence": _sequence})
	_sequence += 1
	return true


func has_pending() -> bool:
	return not _pending.is_empty()


func pop_next() -> int:
	if _pending.is_empty():
		return -1
	var best_index := 0
	for i in range(1, _pending.size()):
		var candidate: Dictionary = _pending[i] as Dictionary
		var best: Dictionary = _pending[best_index] as Dictionary
		if int(candidate["priority"]) < int(best["priority"]) or (
			int(candidate["priority"]) == int(best["priority"])
			and int(candidate["sequence"]) < int(best["sequence"])
		):
			best_index = i
	var event: Dictionary = _pending.pop_at(best_index) as Dictionary
	var cell_index := int(event["cell"])
	_processed[cell_index] = true
	return cell_index


func was_processed(cell_index: int) -> bool:
	return _processed.has(cell_index)


func pending_count() -> int:
	return _pending.size()


func clear() -> void:
	_pending.clear()
	_queued.clear()
	_processed.clear()
	_sequence = 0
