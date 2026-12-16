extends Button
class_name ZekaGemTile

class GemPainter extends Control:
	var gem_kind: int = 0
	var gem_color: Color = Color.WHITE
	var show_gem: bool = true
	var special_type: int = 0
	var chain_layer: int = 0
	var ice_layer: int = 0
	var crate_layer: int = 0

	func set_visual(kind: int, color: Color, visible_gem: bool, special: int = 0, chain: int = 0, ice: int = 0, crate: int = 0) -> void:
		gem_kind = kind
		gem_color = color
		show_gem = visible_gem
		special_type = special
		chain_layer = maxi(0, chain)
		ice_layer = maxi(0, ice)
		crate_layer = maxi(0, crate)
		queue_redraw()

	func _draw() -> void:
		if crate_layer > 0:
			_draw_wooden_crate()
			return
		if not show_gem:
			return
		var center := size * 0.5
		var radius: float = minf(size.x, size.y) * (0.30 if special_type > 0 else 0.36)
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

		if special_type > 0:
			_draw_special_icon(center, radius * 1.28)
		if ice_layer > 0:
			_draw_ice_overlay()
		if chain_layer > 0:
			_draw_chain_overlay(center, radius)

	func _draw_wooden_crate() -> void:
		var margin := size.x * 0.07
		var rect := Rect2(Vector2(margin, margin), size - Vector2(margin * 2.0, margin * 2.0))
		draw_rect(rect, Color("#874015"), true)
		draw_rect(rect, Color("#f4b64c"), false, maxf(2.0, size.x * 0.045), true)
		var inner := rect.grow(-size.x * 0.09)
		draw_rect(inner, Color("#b96b2c"), true)
		draw_rect(inner, Color("#6e3518"), false, maxf(1.5, size.x * 0.025), true)
		var center := size * 0.5
		var crown := PackedVector2Array([center + Vector2(-size.x * 0.19, -size.y * 0.10), center + Vector2(0, -size.y * 0.23), center + Vector2(size.x * 0.19, -size.y * 0.10), center + Vector2(size.x * 0.14, size.y * 0.12), center + Vector2(0, size.y * 0.20), center + Vector2(-size.x * 0.14, size.y * 0.12)])
		draw_colored_polygon(crown, Color("#854017"))
		draw_polyline(PackedVector2Array([crown[0], crown[1], crown[2], crown[3], crown[4], crown[5], crown[0]]), Color("#d58a43"), maxf(1.5, size.x * 0.025), true)
		if crate_layer > 1:
			draw_line(Vector2(size.x * 0.30, size.y * 0.22), Vector2(size.x * 0.42, size.y * 0.52), Color("#4d2819"), maxf(2.0, size.x * 0.035), true)
			draw_line(Vector2(size.x * 0.42, size.y * 0.52), Vector2(size.x * 0.35, size.y * 0.75), Color("#4d2819"), maxf(2.0, size.x * 0.035), true)

	func _draw_ice_overlay() -> void:
		# Frost covers the whole tile, not just a tiny snowflake badge.
		var inset := maxf(2.0, minf(size.x, size.y) * 0.045)
		var frozen_rect := Rect2(Vector2(inset, inset), size - Vector2(inset * 2.0, inset * 2.0))
		draw_rect(frozen_rect, Color(0.64, 0.88, 1.0, 0.34), true)
		draw_rect(frozen_rect, Color("#dff8ff"), false, maxf(2.0, size.x * 0.035), true)
		var crack_color := Color(0.91, 0.99, 1.0, 0.96)
		var crack_width := maxf(1.5, size.x * 0.025)
		var p1 := Vector2(size.x * 0.24, size.y * 0.20)
		var p2 := Vector2(size.x * 0.42, size.y * 0.43)
		var p3 := Vector2(size.x * 0.34, size.y * 0.61)
		var p4 := Vector2(size.x * 0.55, size.y * 0.79)
		draw_line(p1, p2, crack_color, crack_width, true)
		draw_line(p2, p3, crack_color, crack_width, true)
		draw_line(p2, Vector2(size.x * 0.65, size.y * 0.34), crack_color, crack_width, true)
		draw_line(p3, Vector2(size.x * 0.18, size.y * 0.76), crack_color, crack_width, true)
		draw_line(p3, p4, crack_color, crack_width, true)
		var glint := Vector2(size.x * 0.76, size.y * 0.22)
		draw_line(glint + Vector2(-4, 0), glint + Vector2(4, 0), Color.WHITE, 2.0, true)
		draw_line(glint + Vector2(0, -4), glint + Vector2(0, 4), Color.WHITE, 2.0, true)

	func _draw_chain_overlay(center: Vector2, radius: float) -> void:
		# The chain runs diagonally from the tile's upper-right edge to its lower-left edge.
		var link_radius := radius * 0.30
		var chain_axis := Vector2(-1.0, 1.0).normalized()
		var link_offset := chain_axis * link_radius * 0.62
		var upper_right_link := center - link_offset
		var lower_left_link := center + link_offset
		var line_width := maxf(3.0, radius * 0.17)
		for link_center in [upper_right_link, lower_left_link]:
			draw_arc(link_center, link_radius, 0.0, TAU, 32, Color("#26354d"), line_width + 2.0, true)
			draw_arc(link_center, link_radius, 0.0, TAU, 32, Color("#e8f1ff"), line_width * 0.58, true)
		var connector_start := upper_right_link + chain_axis * link_radius * 0.55
		var connector_end := lower_left_link - chain_axis * link_radius * 0.55
		draw_line(connector_start, connector_end, Color("#26354d"), line_width, true)
		draw_line(connector_start + Vector2(0.8, -0.8), connector_end + Vector2(0.8, -0.8), Color("#e8f1ff"), line_width * 0.42, true)

	func _draw_special_icon(center: Vector2, radius: float) -> void:
		match special_type:
			1:
				_draw_rocket(center, radius, false)
			2:
				_draw_rocket(center, radius, true)
			3:
				_draw_rainbow(center, radius)
			4:
				_draw_bomb(center, radius)
			5:
				_draw_propeller(center, radius)
			6:
				_draw_guardian(center, radius)

	func _draw_rocket(center: Vector2, radius: float, vertical: bool) -> void:
		var direction := Vector2.DOWN if vertical else Vector2.RIGHT
		var side := Vector2(-direction.y, direction.x)
		var body := PackedVector2Array([
			center - direction * radius * 0.82 - side * radius * 0.24,
			center + direction * radius * 0.38 - side * radius * 0.24,
			center + direction * radius * 0.38 + side * radius * 0.24,
			center - direction * radius * 0.82 + side * radius * 0.24
		])
		draw_colored_polygon(body, Color("#fff5dc"))
		draw_polyline(_closed(body), Color("#29334f"), maxf(1.5, radius * 0.09), true)
		var nose := PackedVector2Array([center + direction * radius * 0.88, center - direction * radius * 0.22 - side * radius * 0.28, center - direction * radius * 0.22 + side * radius * 0.28])
		draw_colored_polygon(nose, Color("#ff5b62"))
		draw_colored_polygon(PackedVector2Array([center - direction * radius * 0.62 - side * radius * 0.24, center - direction * radius * 0.98 - side * radius * 0.48, center - direction * radius * 0.28 - side * radius * 0.24]), Color("#ffbd59"))
		draw_colored_polygon(PackedVector2Array([center - direction * radius * 0.62 + side * radius * 0.24, center - direction * radius * 0.98 + side * radius * 0.48, center - direction * radius * 0.28 + side * radius * 0.24]), Color("#ffbd59"))
		draw_circle(center + direction * radius * 0.12, radius * 0.12, Color("#55c9e8"))
		draw_arc(center + direction * radius * 0.12, radius * 0.12, 0.0, TAU, 20, Color("#29334f"), 1.5, true)

	func _draw_rainbow(center: Vector2, radius: float) -> void:
		draw_circle(center, radius * 0.78, Color("#fff7e8"))
		var ring_colors: Array[Color] = [Color("#f36b91"), Color("#ffbd59"), Color("#ffe66d"), Color("#68d6a0"), Color("#55c9e8"), Color("#8b83f6")]
		for ring in range(ring_colors.size()):
			draw_arc(center, radius * (0.72 - float(ring) * 0.105), 0.0, TAU, 40, ring_colors[ring], maxf(2.0, radius * 0.12), true)
		draw_circle(center, radius * 0.12, Color.WHITE)

	func _draw_bomb(center: Vector2, radius: float) -> void:
		draw_circle(center + Vector2(0, radius * 0.12), radius * 0.60, Color("#27334d"))
		draw_arc(center + Vector2(0, radius * 0.12), radius * 0.60, 0.0, TAU, 32, Color("#fff0c8"), maxf(1.5, radius * 0.08), true)
		draw_line(center + Vector2(radius * 0.30, -radius * 0.42), center + Vector2(radius * 0.56, -radius * 0.78), Color("#fff0c8"), maxf(2.0, radius * 0.12), true)
		draw_circle(center + Vector2(radius * 0.60, -radius * 0.83), radius * 0.13, Color("#ffbd59"))
		draw_line(center + Vector2(radius * 0.60, -radius * 0.83), center + Vector2(radius * 0.78, -radius * 0.98), Color.WHITE, maxf(1.5, radius * 0.08), true)
		draw_circle(center - Vector2(radius * 0.20, radius * 0.05), radius * 0.10, Color("#ffbd59"))

	func _draw_propeller(center: Vector2, radius: float) -> void:
		for blade in range(4):
			var angle := deg_to_rad(float(blade) * 90.0 + 25.0)
			var direction := Vector2(cos(angle), sin(angle))
			var side := Vector2(-direction.y, direction.x)
			var points := PackedVector2Array([
				center + direction * radius * 0.12 - side * radius * 0.16,
				center + direction * radius * 0.92 - side * radius * 0.25,
				center + direction * radius * 0.78 + side * radius * 0.22,
				center + direction * radius * 0.12 + side * radius * 0.16
			])
			draw_colored_polygon(points, Color("#fff3d4") if blade % 2 == 0 else Color("#55c9e8"))
			draw_polyline(_closed(points), Color("#29334f"), maxf(1.2, radius * 0.07), true)
		draw_circle(center, radius * 0.22, Color("#ffbd59"))
		draw_arc(center, radius * 0.22, 0.0, TAU, 24, Color("#29334f"), 1.5, true)

	func _draw_guardian(center: Vector2, radius: float) -> void:
		var shield := PackedVector2Array([
			center + Vector2(0, -radius * 0.94),
			center + Vector2(radius * 0.72, -radius * 0.56),
			center + Vector2(radius * 0.58, radius * 0.34),
			center + Vector2(0, radius * 0.94),
			center + Vector2(-radius * 0.58, radius * 0.34),
			center + Vector2(-radius * 0.72, -radius * 0.56)
		])
		draw_colored_polygon(shield, Color("#27334d"))
		draw_polyline(_closed(shield), Color("#ffe08a"), maxf(2.0, radius * 0.10), true)
		draw_line(center + Vector2(-radius * 0.34, -radius * 0.28), center + Vector2(radius * 0.34, -radius * 0.28), Color("#68d6a0"), maxf(2.5, radius * 0.13), true)
		draw_line(center + Vector2(radius * 0.34, -radius * 0.28), center + Vector2(-radius * 0.26, radius * 0.12), Color("#68d6a0"), maxf(2.5, radius * 0.13), true)
		draw_line(center + Vector2(-radius * 0.26, radius * 0.12), center + Vector2(radius * 0.30, radius * 0.12), Color("#68d6a0"), maxf(2.5, radius * 0.13), true)
		draw_circle(center, radius * 0.07, Color.WHITE)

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

func set_gem_visual(kind: int, color: Color, visible_gem: bool, special: int = 0, chain: int = 0, ice: int = 0, crate: int = 0) -> void:
	if is_instance_valid(painter):
		painter.set_visual(kind, color, visible_gem, special, chain, ice, crate)
