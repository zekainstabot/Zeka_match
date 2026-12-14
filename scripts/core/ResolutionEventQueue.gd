extends RefCounted
class_name ZekaResolutionEventQueue

# FIFO work queue for special activations. A cell can be queued and processed
# only once per resolution, preventing loops when blast footprints overlap.
var _pending: Array[int] = []
var _queued: Dictionary = {}
var _processed: Dictionary = {}


func enqueue(cell_index: int) -> bool:
	if cell_index < 0 or _queued.has(cell_index) or _processed.has(cell_index):
		return false
	_queued[cell_index] = true
	_pending.append(cell_index)
	return true


func has_pending() -> bool:
	return not _pending.is_empty()


func pop_next() -> int:
	if _pending.is_empty():
		return -1
	var cell_index := _pending.pop_front()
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
