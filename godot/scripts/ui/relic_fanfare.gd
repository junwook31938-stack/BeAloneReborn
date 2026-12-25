extends Control
## 유물을 얻었을 때 화면 가운데에 잠깐 뜨는 축하 연출. 터치를 막지 않고 확인 버튼 없이 저절로 사라진다.

signal finished

const HOLD_SEC: float = 2.6
const FADE_SEC: float = 0.45
const ICON_PX: float = 96.0
const ICON_CENTER: Vector2 = Vector2(0.0, -58.0) # 화면 가운데 기준
const RAY_COUNT: int = 12
## 등급마다 빛의 색, 크기, 반짝임 수가 다르다
const TIER_LOOKS: Dictionary = {
	&"common": {"glow": Color(1.0, 0.97, 0.85), "spark": Color(1.0, 0.86, 0.42), "scale": 1.0, "sparks": 18},
	&"rare": {"glow": Color(0.62, 0.86, 1.0), "spark": Color(0.36, 0.68, 0.95), "scale": 1.15, "sparks": 28},
	&"legendary": {"glow": Color(1.0, 0.76, 0.3), "spark": Color(1.0, 0.5, 0.14), "scale": 1.4, "sparks": 44},
}

var is_animated: bool = true
var _panel: PanelContainer = null
var _tween: Tween = null
var _time: float = 0.0
var _look: Dictionary = TIER_LOOKS[&"common"]


func _init() -> void:
	name = "RelicFanfare"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


## panel은 부르는 쪽이 만든다. 그림이 놓일 자리(ICON_PX)를 위에 비워 둔 글 상자다.
func play(panel: PanelContainer, icon: Control, animated: bool, tier: StringName = &"common") -> void:
	stop()
	_look = TIER_LOOKS[tier]
	is_animated = animated
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = panel
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0
	_panel.offset_top = ICON_CENTER.y + ICON_PX * 0.5 - 14.0
	_panel.offset_bottom = _panel.offset_top
	add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -ICON_PX * 0.5
	icon.offset_right = ICON_PX * 0.5
	icon.offset_top = ICON_CENTER.y - ICON_PX * 0.5
	icon.offset_bottom = ICON_CENTER.y + ICON_PX * 0.5
	icon.pivot_offset = Vector2.ONE * ICON_PX * 0.5
	_time = 0.0
	modulate.a = 1.0
	visible = true
	move_to_front()
	queue_redraw()
	if not is_inside_tree():
		return
	_tween = create_tween()
	if is_animated:
		set_process(true)
		icon.scale = Vector2.ONE * 0.2
		_panel.modulate.a = 0.0
		_tween.tween_property(icon, "scale", Vector2.ONE * 1.25, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(_panel, "modulate:a", 1.0, 0.3)
		_tween.tween_property(icon, "scale", Vector2.ONE, 0.18)
	_tween.tween_interval(HOLD_SEC)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SEC)
	_tween.tween_callback(func() -> void:
		stop()
		finished.emit()
	)


func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	set_process(false)
	visible = false
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func get_elapsed() -> float:
	return _tween.get_total_elapsed_time() if _tween != null else 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5 + ICON_CENTER
	var glow: Color = _look["glow"]
	var reach: float = _look["scale"]
	var spark_count: int = _look["sparks"]
	var grow: float = clampf(_time / 0.35, 0.0, 1.0) if is_animated else 1.0
	for i: int in range(RAY_COUNT):
		var angle: float = TAU * float(i) / float(RAY_COUNT) + _time * 0.35
		var length: float = (190.0 if i % 2 == 0 else 140.0) * grow * reach
		var side: Vector2 = Vector2.from_angle(angle + PI * 0.5) * 15.0 * grow * reach
		var tip: Vector2 = center + Vector2.from_angle(angle) * length
		draw_polygon(PackedVector2Array([center, tip - side, tip + side]), PackedColorArray([Color(glow, 0.75), Color(glow, 0.0), Color(glow, 0.0)]))
	for ring: int in range(5):
		draw_circle(center, (88.0 - float(ring) * 11.0) * grow * reach, Color(glow, 0.16))
	if not is_animated:
		return
	# 한 번 터져 나가는 반짝임. 자리는 번호로 정해 프레임마다 같다
	for i: int in range(spark_count):
		var life: float = _time / (0.9 + 0.5 * fposmod(float(i) * 0.37, 1.0))
		if life >= 1.0:
			continue
		var angle: float = float(i) * 2.399
		var spark: Vector2 = center + Vector2.from_angle(angle) * (50.0 + (120.0 + 70.0 * fposmod(float(i) * 0.61, 1.0)) * reach * ease(life, 0.35)) + Vector2(0.0, 40.0 * life * life)
		var radius: float = 7.0 * (1.0 - life) + 1.5
		var color: Color = Color(_look["spark"] as Color, 1.0 - life) if i % 3 == 0 else Color(1.0, 1.0, 0.95, 1.0 - life)
		draw_colored_polygon(PackedVector2Array([
			spark + Vector2(0.0, -radius * 1.6), spark + Vector2(radius * 0.45, 0.0), spark + Vector2(0.0, radius * 1.6), spark + Vector2(-radius * 0.45, 0.0),
		]), color)
		draw_colored_polygon(PackedVector2Array([
			spark + Vector2(-radius * 1.6, 0.0), spark + Vector2(0.0, -radius * 0.45), spark + Vector2(radius * 1.6, 0.0), spark + Vector2(0.0, radius * 0.45),
		]), color)
