class_name UiGlyph
extends Control

## 코드로 그리는 작은 단색 기호. 전용 그림이 없는 버튼·경고 카드에서 이모지 글꼴에 기대지 않고 쓴다.

const BRASS: Color = Color(0.722, 0.565, 0.302, 1.0)
const BRASS_LIGHT: Color = Color(0.94, 0.80, 0.47, 1.0)

var kind: StringName = &"" : set = set_kind
var ink: Color = Color(0.243, 0.180, 0.133, 1.0) : set = set_ink


static func make(glyph_kind: StringName, px: float, color: Color) -> UiGlyph:
	var glyph: UiGlyph = UiGlyph.new()
	glyph.custom_minimum_size = Vector2(px, px)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.kind = glyph_kind
	glyph.ink = color
	return glyph


func set_kind(value: StringName) -> void:
	kind = value
	queue_redraw()


func set_ink(value: Color) -> void:
	ink = value
	queue_redraw()


func _draw() -> void:
	if kind == &"divider":
		_draw_divider()
		return
	if kind == &"switch_on" or kind == &"switch_off":
		_draw_switch(kind == &"switch_on")
		return
	# 모든 기호는 24x24 격자에 그리고 실제 크기로 늘린다.
	var side: float = minf(size.x, size.y)
	draw_set_transform((size - Vector2(side, side)) * 0.5, 0.0, Vector2.ONE * side / 24.0)
	match kind:
		&"moon": _draw_moon()
		&"sun":
			draw_circle(Vector2(12, 12), 4.6, ink, true, -1.0, true)
			for i: int in range(8):
				var dir: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				_line([Vector2(12, 12) + dir * 7.2, Vector2(12, 12) + dir * 10.4])
		&"warning":
			draw_colored_polygon(PackedVector2Array([Vector2(12, 2.5), Vector2(22.5, 21), Vector2(1.5, 21)]), ink)
			_line([Vector2(12, 9), Vector2(12, 15)], Color(1, 0.98, 0.92))
			draw_circle(Vector2(12, 18), 1.3, Color(1, 0.98, 0.92))
		&"info":
			draw_arc(Vector2(12, 12), 9.5, 0, TAU, 32, ink, 2.2, true)
			_line([Vector2(12, 11), Vector2(12, 17.5)], ink, 2.8)
			draw_circle(Vector2(12, 7.2), 1.8, ink, true, -1.0, true)
		&"alert":
			draw_circle(Vector2(12, 12), 11, BRASS_LIGHT, true, -1.0, true)
			draw_arc(Vector2(12, 12), 10.2, 0, TAU, 32, ink, 1.8, true)
			_line([Vector2(12, 6), Vector2(12, 13.5)], ink, 3.2)
			draw_circle(Vector2(12, 17.4), 1.9, ink, true, -1.0, true)
		&"gear":
			for i: int in range(8):
				var tooth: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				_line([Vector2(12, 12) + tooth * 7.0, Vector2(12, 12) + tooth * 11.0], ink, 4.2)
			draw_arc(Vector2(12, 12), 6.2, 0, TAU, 32, ink, 4.4, true)
		&"down": _line([Vector2(4, 8), Vector2(12, 16.5), Vector2(20, 8)], ink, 3.4)
		&"steps":
			for foot: Array in [[Vector2(7, 14), -0.15], [Vector2(16.5, 9), 0.15]]:
				_ellipse(foot[0] + Vector2(0, -3), Vector2(3.2, 4.6), foot[1])
				_ellipse(foot[0] + Vector2(0, 5), Vector2(2.3, 2.5), foot[1])
		&"check": _line([Vector2(4, 13), Vector2(9.5, 18.5), Vector2(20, 6)], ink, 2.8)
		&"box_on", &"box_off":
			_box(Rect2(3.5, 3.5, 17, 17))
			if kind == &"box_on":
				_line([Vector2(6.5, 12.5), Vector2(10.5, 16.5), Vector2(18, 7.5)], ink, 2.8)
		&"tune":
			for spec: Array in [[6.0, 15.0], [12.0, 8.0], [18.0, 16.0]]:
				_line([Vector2(3, spec[0]), Vector2(21, spec[0])], ink, 1.8)
				draw_circle(Vector2(spec[1], spec[0]), 2.8, ink)
		&"close":
			_line([Vector2(5.5, 5.5), Vector2(18.5, 18.5)], ink, 2.6)
			_line([Vector2(18.5, 5.5), Vector2(5.5, 18.5)], ink, 2.6)
		&"back":
			_line([Vector2(9, 4), Vector2(4, 9), Vector2(9, 14)])
			_line([Vector2(4, 9), Vector2(15, 9), Vector2(19.5, 12), Vector2(19.5, 16), Vector2(16, 19), Vector2(8, 19)])
		&"arrow":
			_line([Vector2(4, 19), Vector2(5, 13), Vector2(9, 10), Vector2(15, 10)], ink, 3.2)
			draw_colored_polygon(PackedVector2Array([Vector2(14, 4), Vector2(22, 10), Vector2(14, 16)]), ink)
		&"save":
			_box(Rect2(3, 4, 18, 16))
			_box(Rect2(7, 8, 10, 7))
			_line([Vector2(10, 11.5), Vector2(14, 11.5)])
		&"folder":
			_line([Vector2(3, 19), Vector2(3, 6), Vector2(9, 6), Vector2(11, 9), Vector2(20, 9), Vector2(20, 12)], ink, 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(6, 12), Vector2(23, 12), Vector2(19.5, 20), Vector2(3, 20)]), ink)
		&"globe":
			draw_arc(Vector2(12, 12), 9, 0, TAU, 32, ink, 1.8, true)
			_line([Vector2(3, 12), Vector2(21, 12)], ink, 1.5)
			_line([Vector2(12, 3), Vector2(12, 21)], ink, 1.5)
			var meridian: PackedVector2Array = _ellipse_points(Vector2(12, 12), Vector2(4.6, 9), 0.0)
			meridian.append(meridian[0])
			draw_polyline(meridian, ink, 1.5, true)
		&"note":
			_line([Vector2(9, 17), Vector2(9, 5), Vector2(19, 3), Vector2(19, 15)])
			_ellipse(Vector2(6.6, 17.6), Vector2(3.2, 2.4), -0.3)
			_ellipse(Vector2(16.6, 15.6), Vector2(3.2, 2.4), -0.3)
		&"speaker", &"noise":
			draw_colored_polygon(PackedVector2Array([Vector2(3, 9), Vector2(7, 9), Vector2(12, 4), Vector2(12, 20), Vector2(7, 15), Vector2(3, 15)]), ink)
			draw_arc(Vector2(12, 12), 4.5, -0.9, 0.9, 12, ink, 2.0, true)
			draw_arc(Vector2(12, 12), 8.5, -0.9, 0.9, 16, ink, 2.0, true)
		&"skull":
			_ellipse(Vector2(12, 10), Vector2(8.5, 7.8), 0.0)
			draw_rect(Rect2(7.5, 14, 9, 6.5), ink)
			for x: float in [8.6, 15.4]:
				draw_circle(Vector2(x, 10.8), 2.2, Color(1, 0.98, 0.92))
			for x: float in [10.4, 13.6]:
				_line([Vector2(x, 17), Vector2(x, 20.5)], Color(1, 0.98, 0.92), 1.1)
		&"map":
			_line([Vector2(3, 6), Vector2(9, 3.5), Vector2(15, 6), Vector2(21, 3.5), Vector2(21, 18), Vector2(15, 20.5), Vector2(9, 18), Vector2(3, 20.5), Vector2(3, 6)], ink, 1.8)
			_line([Vector2(9, 3.5), Vector2(9, 18)], ink, 1.5)
			_line([Vector2(15, 6), Vector2(15, 20.5)], ink, 1.5)
		&"thermometer":
			_line([Vector2(12, 4), Vector2(12, 16)], ink, 5.2)
			draw_circle(Vector2(12, 4), 2.6, ink)
			draw_circle(Vector2(12, 18), 4.4, ink, true, -1.0, true)
			_line([Vector2(12, 9), Vector2(12, 17)], Color(1, 0.98, 0.92), 1.8)
		&"infection":
			draw_circle(Vector2(12, 12), 5.6, ink, true, -1.0, true)
			for i: int in range(8):
				var dir: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				_line([Vector2(12, 12) + dir * 5.0, Vector2(12, 12) + dir * 9.0], ink, 1.6)
				draw_circle(Vector2(12, 12) + dir * 9.4, 1.5, ink)
			draw_circle(Vector2(10.4, 10.8), 1.5, Color(1, 0.98, 0.92))
		&"shield":
			var shield: PackedVector2Array = PackedVector2Array([Vector2(1, 3), Vector2(12, 0.5), Vector2(23, 3), Vector2(23, 13), Vector2(19, 19), Vector2(12, 23.5), Vector2(5, 19), Vector2(1, 13)])
			draw_colored_polygon(shield, ink)
			shield.append(shield[0])
			draw_polyline(shield, BRASS, 1.6, true)
		&"strength":
			_line([Vector2(6, 12), Vector2(18, 12)], ink, 2.6)
			for x: float in [5.0, 19.0]:
				_line([Vector2(x, 5.5), Vector2(x, 18.5)], ink, 3.4)
			for x: float in [2.0, 22.0]:
				_line([Vector2(x, 9), Vector2(x, 15)], ink, 2.4)
		&"agility":
			_line([Vector2(8, 3), Vector2(8, 14), Vector2(18, 17), Vector2(20, 20), Vector2(5, 20), Vector2(4, 13), Vector2(3, 3), Vector2(8, 3)])
			for y: float in [5.0, 9.0]:
				_line([Vector2(12, y), Vector2(20, y)], ink, 1.8)
		&"investigation":
			draw_arc(Vector2(10, 10), 6.5, 0, TAU, 28, ink, 2.6, true)
			_line([Vector2(15, 15), Vector2(21, 21)], ink, 3.4)
		&"medicine":
			_line([Vector2(12, 3), Vector2(12, 21)], ink, 6.0)
			_line([Vector2(3, 12), Vector2(21, 12)], ink, 6.0)
		&"finesse", &"tool":
			_line([Vector2(10, 14), Vector2(4, 20)], ink, 4.4)
			draw_arc(Vector2(14.5, 9.5), 5.2, -0.35, 4.9, 24, ink, 3.6, true)
		&"willpower":
			draw_colored_polygon(PackedVector2Array([Vector2(12, 1.5), Vector2(15, 7), Vector2(19, 11), Vector2(19.5, 16), Vector2(16, 21), Vector2(12, 22.5), Vector2(8, 21), Vector2(4.5, 16), Vector2(5.5, 11), Vector2(8.5, 9.5), Vector2(9.5, 6)]), ink)
			_ellipse(Vector2(12, 17.5), Vector2(2.6, 3.6), 0.0)
		&"bag":
			_line([Vector2(8, 7), Vector2(8, 4), Vector2(16, 4), Vector2(16, 7)])
			_box(Rect2(5, 7, 14, 14))
			_box(Rect2(8, 13, 8, 5))
		&"craft":
			_line([Vector2(4, 20), Vector2(15, 9)], ink, 3.0)
			_line([Vector2(11, 5), Vector2(19, 13)], ink, 5.0)
			_line([Vector2(4, 4), Vector2(9, 9)], ink, 2.2)
			_line([Vector2(15, 15), Vector2(20, 20)], ink, 3.0)
		&"split":
			_line([Vector2(12, 3), Vector2(12, 9), Vector2(5, 15), Vector2(5, 20)], ink, 2.4)
			_line([Vector2(12, 9), Vector2(19, 15), Vector2(19, 20)], ink, 2.4)
			for at: Vector2 in [Vector2(12, 4), Vector2(5, 19), Vector2(19, 19)]:
				draw_circle(at, 3.0, ink, true, -1.0, true)
		&"relic":
			draw_colored_polygon(PackedVector2Array([Vector2(7, 4), Vector2(17, 4), Vector2(22, 10), Vector2(12, 21.5), Vector2(2, 10)]), ink)
			_line([Vector2(4, 10), Vector2(20, 10)], Color(1, 0.98, 0.92), 1.2)
			_line([Vector2(9, 10), Vector2(12, 19), Vector2(15, 10), Vector2(12, 4.5), Vector2(9, 10)], Color(1, 0.98, 0.92), 1.2)
		&"food":
			draw_colored_polygon(PackedVector2Array([Vector2(3, 11), Vector2(21, 11), Vector2(18.5, 18), Vector2(14, 20.5), Vector2(10, 20.5), Vector2(5.5, 18)]), ink)
			for x: float in [8.0, 12.0, 16.0]:
				_line([Vector2(x, 8.5), Vector2(x + 1, 6), Vector2(x, 3.5)], ink, 1.5)
		&"weapon":
			_line([Vector2(8, 16), Vector2(20, 4)], ink, 3.6)
			_line([Vector2(5, 11.5), Vector2(12.5, 19)], ink, 2.4)
			_line([Vector2(7.5, 16.5), Vector2(3.5, 20.5)], ink, 2.8)
		&"box":
			_box(Rect2(4, 8, 16, 12))
			_line([Vector2(3, 8), Vector2(21, 8)], ink, 3.4)
			_line([Vector2(10, 13), Vector2(14, 13)])
		&"trash":
			_line([Vector2(4, 6), Vector2(20, 6)])
			_line([Vector2(9, 6), Vector2(9, 3), Vector2(15, 3), Vector2(15, 6)], ink, 1.8)
			_line([Vector2(6, 7), Vector2(7, 21), Vector2(17, 21), Vector2(18, 7)])
			for x: float in [10.0, 14.0]:
				_line([Vector2(x, 10), Vector2(x, 18)], ink, 1.6)
		&"flag":
			_line([Vector2(6, 3), Vector2(6, 21)])
			draw_colored_polygon(PackedVector2Array([Vector2(7, 4), Vector2(20, 7.5), Vector2(7, 12)]), ink)
		&"token", &"token_empty":
			draw_circle(Vector2(12, 12), 11, Color(0.45, 0.33, 0.14) if kind == &"token" else Color(0.72, 0.66, 0.56), true, -1.0, true)
			draw_circle(Vector2(12, 12), 9.6, BRASS_LIGHT if kind == &"token" else Color(0.90, 0.86, 0.77), true, -1.0, true)
			draw_arc(Vector2(12, 12), 6.6, 0, TAU, 28, BRASS if kind == &"token" else Color(0.76, 0.70, 0.60), 1.4, true)
			if kind == &"token":
				draw_arc(Vector2(12, 12), 8.4, PI * 1.05, PI * 1.55, 10, Color(1, 0.96, 0.80), 1.6, true)


func _draw_moon() -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(21): # 바깥 원
		points.append(Vector2.from_angle(lerpf(0.873, TAU - 0.873, i / 20.0)) * 9.5)
	for i: int in range(1, 20): # 안쪽을 파내는 원
		points.append(Vector2(4.5, 0.0) + Vector2.from_angle(lerpf(-1.354, 1.354 - TAU, i / 20.0)) * 7.45)
	for i: int in range(points.size()):
		points[i] = Vector2(12.5, 12.0) + points[i].rotated(-0.5)
	draw_colored_polygon(points, ink)


func _draw_switch(is_on: bool) -> void:
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(0.29, 0.45, 0.33) if is_on else Color(0.137, 0.192, 0.247)
	track.border_color = BRASS
	track.set_border_width_all(2)
	track.set_corner_radius_all(int(size.y * 0.5))
	draw_style_box(track, Rect2(Vector2.ZERO, size))
	var r: float = size.y * 0.5 - 2.0
	var at: Vector2 = Vector2(size.x - r - 3.0 if is_on else r + 3.0, size.y * 0.5)
	draw_circle(at, r, Color(0.45, 0.33, 0.14), true, -1.0, true)
	draw_circle(at, r - 1.4, BRASS_LIGHT, true, -1.0, true)
	if is_on:
		draw_circle(Vector2(r + 3.0, size.y * 0.5), 3.0, Color(0.62, 0.95, 0.45), true, -1.0, true)


func _draw_divider() -> void:
	var mid: Vector2 = size * 0.5
	var half: float = size.x * 0.5 - 6.0
	draw_line(mid - Vector2(half, 0), mid + Vector2(half, 0), Color(BRASS, 0.75), 1.0)
	draw_line(mid - Vector2(half * 0.32, 0), mid + Vector2(half * 0.32, 0), BRASS, 3.0)
	for spec: Array in [[mid, 5.0], [mid - Vector2(half, 0), 3.0], [mid + Vector2(half, 0), 3.0]]:
		var at: Vector2 = spec[0]
		var r: float = spec[1]
		draw_colored_polygon(PackedVector2Array([at - Vector2(0, r), at + Vector2(r, 0), at + Vector2(0, r), at - Vector2(r, 0)]), BRASS)


func _line(points: Array, color: Color = ink, width: float = 2.2) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)


func _box(rect: Rect2) -> void:
	draw_rect(rect, ink, false, 1.8, true)


func _ellipse_points(center: Vector2, radius: Vector2, angle: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(20):
		points.append(center + (Vector2.from_angle(TAU * i / 20.0) * radius).rotated(angle))
	return points


func _ellipse(center: Vector2, radius: Vector2, angle: float) -> void:
	draw_colored_polygon(_ellipse_points(center, radius, angle), ink)
