class_name CombatGauge
extends Control

## 전투 창의 체력·행동력 막대. 피해를 받으면 색 막대가 바로 줄고, 잃은 만큼이 잠깐 노랗게 남았다가 뒤따라 줄어든다.
## segments가 있으면 행동력처럼 칸으로 나눠 그린다.

const LOSS_HOLD_SEC: float = 0.16
const LOSS_DRAIN_SEC: float = 0.40
const GAIN_SEC: float = 0.35
const LOSS_COLOR: Color = Color(1.0, 0.80, 0.36) # 초록 막대와 적의 붉은 막대 모두에서 눈에 띄는 색
const TRACK_COLOR: Color = Color(0.862745, 0.796078, 0.666667)
const SEGMENT_GAP: float = 3.0

var fill_color: Color = UiThemeB.COLOR_OK
var is_color_by_ratio: bool = false # 절반 아래면 주황, 4분의 1 아래면 빨강
var segments: int = 0

var _ratio: float = 1.0
var _trail: float = 1.0
var _tween: Tween = null


func _init(gauge_size: Vector2, color: Color = UiThemeB.COLOR_OK) -> void:
	custom_minimum_size = gauge_size
	fill_color = color
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_ratio() -> float:
	return _ratio


func set_value(value: int, max_value: int, is_animated: bool = false) -> void:
	var next: float = clampf(float(value) / float(maxi(1, max_value)), 0.0, 1.0)
	if is_equal_approx(next, _ratio) and is_animated: # 이미 줄어드는 중이면 끊지 않는다
		return
	if _tween != null:
		_tween.kill()
		_tween = null
	var before: float = _ratio
	if not is_animated or not is_inside_tree():
		_apply(next, next)
	elif next < before:
		_apply(next, maxf(_trail, before))
		_tween = create_tween()
		_tween.tween_interval(LOSS_HOLD_SEC)
		_tween.tween_method(func(trail: float) -> void: _apply(next, trail), _trail, next, LOSS_DRAIN_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	else:
		_tween = create_tween()
		_tween.tween_method(func(ratio: float) -> void: _apply(ratio, ratio), before, next, GAIN_SEC).set_ease(Tween.EASE_OUT)


func _apply(ratio: float, trail: float) -> void:
	_ratio = ratio
	_trail = trail
	queue_redraw()


func _get_fill_color() -> Color:
	if not is_color_by_ratio or _ratio > 0.5:
		return fill_color
	return UiThemeB.COLOR_CAUTION if _ratio > 0.25 else UiThemeB.COLOR_WARN


func _draw() -> void:
	if segments > 0:
		var cell_width: float = (size.x - SEGMENT_GAP * (segments - 1)) / segments
		var filled: int = roundi(_ratio * segments)
		for i: int in range(segments):
			_draw_bar(Rect2(i * (cell_width + SEGMENT_GAP), 0.0, cell_width, size.y), _get_fill_color() if i < filled else TRACK_COLOR)
		return
	_draw_bar(Rect2(Vector2.ZERO, size), TRACK_COLOR)
	var inner: Rect2 = Rect2(Vector2.ONE * 2.0, size - Vector2.ONE * 4.0)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _trail, inner.size.y)), LOSS_COLOR)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _ratio, inner.size.y)), _get_fill_color())
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _ratio, inner.size.y * 0.35)), Color(1.0, 1.0, 1.0, 0.22))


func _draw_bar(rect: Rect2, color: Color) -> void:
	draw_rect(rect.grow(1.5), UiThemeB.COLOR_CREAM)
	draw_rect(rect, UiThemeB.COLOR_WOOD_DARK)
	draw_rect(rect.grow(-1.5), color)
