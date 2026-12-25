extends Control
## 소음에 좀비가 몰려올 때 화면 가장자리를 붉게 물들이고 위쪽에 큰 경고 띠를 잠깐 띄운다. 터치를 막지 않고 저절로 사라진다.

const HOLD_SEC: float = 1.9
const FADE_SEC: float = 0.5
const EDGE_PX: float = 110.0
const EDGE_COLOR: Color = Color(0.72, 0.16, 0.10)
const EDGE_ALPHA: float = 0.55
const PULSE_SPEED: float = 7.0
const BAND_TOP: float = 0.20 # 화면 높이에 대한 비율

var _panel: PanelContainer = null
var _tween: Tween = null
var _time: float = 0.0


func _init() -> void:
	name = "SwarmAlert"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


## panel은 부르는 쪽이 만든다. is_animated가 false면 깜빡임 없이 보여 준다.
func play(panel: PanelContainer, is_animated: bool) -> void:
	stop()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = panel
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = BAND_TOP
	_panel.anchor_bottom = BAND_TOP
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	modulate.a = 1.0
	_time = 0.0
	visible = true
	move_to_front()
	queue_redraw()
	if not is_inside_tree():
		return
	set_process(is_animated)
	_tween = create_tween()
	_tween.tween_interval(HOLD_SEC)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SEC)
	_tween.tween_callback(stop)


func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	set_process(false)
	visible = false
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## 네 변에서 안쪽으로 옅어지는 붉은 띠
func _draw() -> void:
	var edge: Color = Color(EDGE_COLOR, EDGE_ALPHA * (0.75 + 0.25 * sin(_time * PULSE_SPEED)))
	var clear: Color = Color(EDGE_COLOR, 0.0)
	var outer: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	var inner: PackedVector2Array = [Vector2.ONE * EDGE_PX, Vector2(size.x - EDGE_PX, EDGE_PX), size - Vector2.ONE * EDGE_PX, Vector2(EDGE_PX, size.y - EDGE_PX)]
	for i: int in range(4):
		var next: int = (i + 1) % 4
		draw_polygon([outer[i], outer[next], inner[next], inner[i]], [edge, edge, clear, clear])
