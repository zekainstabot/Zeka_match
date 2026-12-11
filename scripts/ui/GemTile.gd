extends Button
class_name ZekaGemTile

var gem_kind: int = 0
var gem_color: Color = Color.WHITE
var show_gem: bool = true

func set_gem_visual(kind: int, color: Color, visible_gem: bool) -> void:
	gem_kind = kind
	gem_color = color
	show_gem = visible_gem
	queue_redraw()

func _draw() -> void:
	if not show_gem:
		return
	var center := size * 0.5
	var radius: float = minf(size.x, size.y) * 0.34
	var points := _shape_points(gem_kind, center, radius, 1.0)
	var shadow := PackedVector2Array()
	for point in points:
		shadow.append(point + Vector2(0, radius * 0.12))
	draw_colored_polygon(shadow, Color(0.05, 0.08, 0.16, 0.32))
	draw_colored_polygon(points, gem_color.darkened(0.38))
	draw_polyline(_closed(points), gem_color.lightened(0.12), maxf(1.5, radius * 0.07), true)
	var inner := _shape_points(gem_kind, center + Vector2(0, -radius * 0.035), radius * 0.83, 1.0)
	draw_colored_polygon(inner, gem_color)
	var facet := PackedVector2Array([
		center + Vector2(-radius * 0.66, -radius * 0.38),
		center + Vector2(0, -radius * 0.76),
		center + Vector2(radius * 0.63, -radius * 0.38),
		center + Vector2(0, -radius * 0.12)
	])
	draw_colored_polygon(facet, gem_color.lightened(0.48))
	var shine := PackedVector2Array([
		center + Vector2(-radius * 0.47, -radius * 0.35),
		center + Vector2(-radius * 0.12, -radius * 0.62),
		center + Vector2(-radius * 0.02, -radius * 0.47),
		center + Vector2(-radius * 0.32, -radius * 0.20)
	])
	draw_colored_polygon(shine, Color(1, 1, 1, 0.72))
	var lower_facet := PackedVector2Array([
		center + Vector2(-radius * 0.62, radius * 0.22),
		center + Vector2(0, radius * 0.70),
		center + Vector2(radius * 0.62, radius * 0.22),
		center + Vector2(0, radius * 0.42)
	])
	draw_colored_polygon(lower_facet, gem_color.darkened(0.22))

func _shape_points(kind: int, center: Vector2, radius: float, _unused: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var angles: Array[float] = []
	match kind:
		0:
			angles = [ -90.0, -30.0, 30.0, 90.0, 150.0, 210.0 ]
		1:
			angles = [ -90.0, -35.0, 0.0, 35.0, 90.0, 145.0, 180.0, 215.0 ]
		2:
			angles = [ -90.0, -18.0, 54.0, 126.0, 198.0 ]
		3:
			angles = [ -90.0, -45.0, 0.0, 45.0, 90.0, 135.0, 180.0, 225.0 ]
		_:
			for i in range(10):
				angles.append(-90.0 + float(i) * 36.0)
	for i in range(angles.size()):
		var factor: float = 1.0
		if kind == 2 and i % 2 == 1:
			factor = 0.48
		elif kind == 4 and i % 2 == 1:
			factor = 0.55
		var angle: float = deg_to_rad(angles[i])
		var x_scale: float = 0.82 if kind == 1 else 0.94
		result.append(center + Vector2(cos(angle) * radius * factor * x_scale, sin(angle) * radius * factor))
	return result

func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	if not points.is_empty():
		result.append(points[0])
	return result
