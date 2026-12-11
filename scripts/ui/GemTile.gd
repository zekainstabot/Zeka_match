extends Button
class_name ZekaGemTile

class GemPainter extends Control:
	var gem_kind: int = 0
	var gem_color: Color = Color.WHITE
	var show_gem: bool = true

	func set_visual(kind: int, color: Color, visible_gem: bool) -> void:
		gem_kind = kind
		gem_color = color
		show_gem = visible_gem
		queue_redraw()

	func _draw() -> void:
		if not show_gem:
			return
		var center := size * 0.5
		var radius: float = minf(size.x, size.y) * 0.36
		var points := _shape_points(gem_kind, center, radius)
		var shadow := PackedVector2Array()
		for point in points:
			shadow.append(point + Vector2(0, radius * 0.12))
		draw_colored_polygon(shadow, Color(0.04, 0.06, 0.12, 0.38))
		draw_colored_polygon(points, gem_color.darkened(0.42))
		draw_polyline(_closed(points), gem_color.lightened(0.25), maxf(2.0, radius * 0.09), true)
		var inner := _shape_points(gem_kind, center + Vector2(0, -radius * 0.025), radius * 0.84)
		draw_colored_polygon(inner, gem_color)
		var facet := PackedVector2Array([
			center + Vector2(-radius * 0.68, -radius * 0.36),
			center + Vector2(0, -radius * 0.78),
			center + Vector2(radius * 0.62, -radius * 0.36),
			center + Vector2(0, -radius * 0.10)
		])
		draw_colored_polygon(facet, gem_color.lightened(0.52))
		var shine := PackedVector2Array([
			center + Vector2(-radius * 0.48, -radius * 0.34),
			center + Vector2(-radius * 0.13, -radius * 0.62),
			center + Vector2(-radius * 0.02, -radius * 0.46),
			center + Vector2(-radius * 0.32, -radius * 0.19)
		])
		draw_colored_polygon(shine, Color(1, 1, 1, 0.78))
		var lower := PackedVector2Array([
			center + Vector2(-radius * 0.62, radius * 0.22),
			center + Vector2(0, radius * 0.70),
			center + Vector2(radius * 0.62, radius * 0.22),
			center + Vector2(0, radius * 0.42)
		])
		draw_colored_polygon(lower, gem_color.darkened(0.25))

	func _shape_points(kind: int, center: Vector2, radius: float) -> PackedVector2Array:
		var angles: Array[float] = []
		var alternating := false
		match kind:
			0:
				angles = [-90.0, -30.0, 30.0, 90.0, 150.0, 210.0]
			1:
				angles = [-90.0, -45.0, 0.0, 45.0, 90.0, 135.0, 180.0, 225.0]
			2:
				angles = [-90.0, -18.0, 54.0, 126.0, 198.0]
				alternating = true
			3:
				angles = [-90.0, -45.0, 0.0, 45.0, 90.0, 135.0, 180.0, 225.0]
			4:
				for i in range(10):
					angles.append(-90.0 + float(i) * 36.0)
				alternating = true
		var result := PackedVector2Array()
		for i in range(angles.size()):
			var factor := 0.52 if alternating and i % 2 == 1 else 1.0
			var angle := deg_to_rad(angles[i])
			var x_scale := 0.82 if kind == 1 else 0.94
			result.append(center + Vector2(cos(angle) * radius * factor * x_scale, sin(angle) * radius * factor))
		return result

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var result := points.duplicate()
		if not points.is_empty():
			result.append(points[0])
		return result

var painter: GemPainter

func _ready() -> void:
	painter = GemPainter.new()
	painter.name = "GemPainter"
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painter.focus_mode = Control.FOCUS_NONE
	# Add the painter first: anchors are calculated relative to its actual
	# parent. Setting FULL_RECT before add_child can leave viewport-sized
	# offsets, causing the gem drawing to sit outside the tile.
	add_child(painter)
	painter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painter.z_index = 1

func set_gem_visual(kind: int, color: Color, visible_gem: bool) -> void:
	if is_instance_valid(painter):
		painter.set_visual(kind, color, visible_gem)
