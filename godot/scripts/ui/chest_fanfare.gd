extends Control
## 황금 상자를 여는 연출. 상자가 떨리며 빛이 새다가 터지고, 금화와 반짝임이 쏟아지는 동안 결과창이 나타난다.
## 터지기 전에는 터치를 받아 바로 터뜨리고, 터진 뒤에는 터치를 막지 않는다.

signal burst # 상자가 터질 때, 또는 터지기 전에 연출이 멈췄을 때 한 번만 나온다. 결과창은 이때 보인다

const CHARGE_SEC: float = 1.0
const SHOW_SEC: float = 2.4 # 터진 뒤 금화가 다 떨어질 때까지
const CHEST_PX: float = 230.0
const DIM_ALPHA: float = 0.78
const FLASH_ALPHA: float = 0.6 # 한 번만 번쩍인다
const RAY_COUNT: int = 16
const COIN_COUNT: int = 46
const SPARK_COUNT: int = 34
const GRAVITY: float = 1150.0
const MAX_STEP_SEC: float = 0.05 # 그림을 읽느라 한 프레임이 길어져도 연출이 건너뛰지 않게 한다
const GOLD: Color = Color(1.0, 0.80, 0.26)
const GOLD_DARK: Color = Color(0.72, 0.46, 0.08)
const LIGHT: Color = Color(1.0, 0.95, 0.74)

var _chest: Texture2D = null
var _region: Rect2 = Rect2()
var _time: float = 0.0
var _has_burst: bool = true


func _init() -> void:
	name = "ChestFanfare"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


func play(chest: Texture2D, region: Rect2) -> void:
	stop()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chest = chest
	_region = region
	_time = 0.0
	_has_burst = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	move_to_front()
	set_process(true)
	queue_redraw()


func stop() -> void:
	set_process(false)
	visible = false
	_open()


func is_charging() -> bool:
	return visible and not _has_burst


func _open() -> void:
	if _has_burst:
		return
	_has_burst = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time = maxf(_time, CHARGE_SEC)
	burst.emit()


func _gui_input(event: InputEvent) -> void:
	if is_charging() and event is InputEventMouseButton and event.pressed:
		_open()
		accept_event()


func _process(delta: float) -> void:
	_time += minf(delta, MAX_STEP_SEC)
	if _time >= CHARGE_SEC:
		_open()
	if _time >= CHARGE_SEC + SHOW_SEC:
		stop()
	queue_redraw()


## 번호마다 늘 같은 0~1 값. 프레임이 바뀌어도 조각의 길이 흔들리지 않는다
static func _pick(index: int, salt: float) -> float:
	return fposmod(sin(float(index) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _draw() -> void:
	var center: Vector2 = size * Vector2(0.5, 0.47)
	if not _has_burst:
		_draw_charge(center)
	else:
		_draw_burst(center, _time - CHARGE_SEC)


func _draw_charge(center: Vector2) -> void:
	var power: float = _time / CHARGE_SEC
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.04, 0.01, DIM_ALPHA * minf(power * 5.0, 1.0)))
	_draw_rays(center, lerpf(90.0, 420.0, power * power), 0.15 + 0.55 * power, _time * (0.6 + power))
	_draw_glow(center, lerpf(170.0, 330.0, power), 0.45 + 0.45 * power)
	# 빛 알갱이가 상자로 빨려 든다
	for i: int in range(SPARK_COUNT):
		var life: float = fposmod(_time * (1.0 + _pick(i, 1.0)) + _pick(i, 2.0), 1.0)
		var pos: Vector2 = center + Vector2.from_angle(TAU * _pick(i, 3.0)) * lerpf(330.0, 60.0, life * life)
		_draw_star(pos, 3.0 + 7.0 * life, Color(LIGHT, life * power))
	var pop: float = 1.0 - pow(1.0 - minf(_time / 0.22, 1.0), 3.0)
	var shake: float = power * power * 11.0
	_draw_chest(center + Vector2(sin(_time * 61.0), sin(_time * 47.0) * 0.6) * shake, pop * (1.0 + 0.14 * power * power), sin(_time * 53.0) * 0.07 * power * power, 1.0)


func _draw_burst(center: Vector2, t: float) -> void:
	var fade: float = 1.0 - smoothstep(0.0, 0.5, t)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.04, 0.01, DIM_ALPHA * fade))
	var ray_alpha: float = 0.8 * (1.0 - smoothstep(0.1, 1.1, t))
	if ray_alpha > 0.0:
		_draw_rays(center, 420.0 + 620.0 * ease(minf(t / 0.6, 1.0), 0.4), ray_alpha, CHARGE_SEC * 1.6 + t * 0.7)
	for ring: int in range(2): # 퍼져 나가는 금빛 고리
		var spread: float = (t - 0.10 * ring) / 0.65
		if spread > 0.0 and spread < 1.0:
			draw_arc(center, 90.0 + 620.0 * ease(spread, 0.45), 0.0, TAU, 72, Color(GOLD, 0.8 * (1.0 - spread)), lerpf(22.0, 3.0, spread), true)
	if t < 0.3:
		_draw_chest(center, 1.14 + 1.3 * t, 0.0, 1.0 - t / 0.3)
	draw_rect(Rect2(Vector2.ZERO, size), Color(LIGHT, FLASH_ALPHA * (1.0 - smoothstep(0.0, 0.4, t))))
	var unit: float = size.y / 720.0
	for i: int in range(SPARK_COUNT):
		var life: float = t / (0.7 + 0.8 * _pick(i, 4.0))
		if life < 1.0:
			var reach: float = (180.0 + 460.0 * _pick(i, 5.0)) * ease(life, 0.35) * unit
			_draw_star(center + Vector2.from_angle(TAU * _pick(i, 6.0)) * reach, 16.0 * (1.0 - life) + 2.0, Color(LIGHT, 1.0 - life))
	for i: int in range(COIN_COUNT): # 위로 솟았다가 떨어지며 빙글 도는 금화
		var age: float = t - 0.25 * _pick(i, 7.0)
		if age <= 0.0:
			continue
		var speed: Vector2 = Vector2((_pick(i, 8.0) - 0.5) * 1150.0, -330.0 - 520.0 * _pick(i, 9.0)) * unit
		var pos: Vector2 = center + speed * age + Vector2(0.0, 0.5 * GRAVITY * unit * age * age)
		if pos.y < size.y + 30.0:
			_draw_coin(pos, (8.0 + 7.0 * _pick(i, 10.0)) * unit, age * (7.0 + 7.0 * _pick(i, 11.0)), 1.0 - smoothstep(SHOW_SEC - 0.6, SHOW_SEC - 0.1, t))


func _draw_rays(center: Vector2, length: float, alpha: float, turn: float) -> void:
	for i: int in range(RAY_COUNT):
		var angle: float = TAU * float(i) / float(RAY_COUNT) + turn
		var reach: float = length * (1.0 if i % 2 == 0 else 0.68)
		var tip: Vector2 = center + Vector2.from_angle(angle) * reach
		var side: Vector2 = Vector2.from_angle(angle + PI * 0.5) * reach * 0.11
		var clear: Color = Color(GOLD, 0.0)
		draw_polygon(PackedVector2Array([center, tip - side, tip + side]), PackedColorArray([Color(LIGHT, alpha), clear, clear]))


func _draw_glow(center: Vector2, radius: float, alpha: float) -> void:
	var clear: Color = Color(GOLD, 0.0)
	for i: int in range(32): # 가운데가 밝고 가장자리로 갈수록 옅은 원
		draw_polygon(PackedVector2Array([center, center + Vector2.from_angle(TAU * i / 32.0) * radius, center + Vector2.from_angle(TAU * (i + 1) / 32.0) * radius]), PackedColorArray([Color(LIGHT, alpha), clear, clear]))


func _draw_chest(center: Vector2, chest_scale: float, turn: float, alpha: float) -> void:
	if _chest == null or chest_scale <= 0.0:
		return
	var chest_size: Vector2 = _region.size * CHEST_PX / maxf(_region.size.x, _region.size.y)
	draw_set_transform(center, turn, Vector2.ONE * chest_scale)
	draw_texture_rect_region(_chest, Rect2(-chest_size * 0.5, chest_size), _region, Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_coin(pos: Vector2, radius: float, turn: float, alpha: float) -> void:
	var face: float = cos(turn)
	draw_set_transform(pos, 0.35 * sin(turn * 0.4), Vector2(maxf(absf(face), 0.14), 1.0))
	draw_circle(Vector2.ZERO, radius, Color(GOLD_DARK, alpha))
	draw_circle(Vector2.ZERO, radius * 0.82, Color(GOLD.lerp(LIGHT, 0.7 * maxf(face, 0.0)), alpha))
	draw_circle(Vector2.ZERO, radius * 0.45, Color(GOLD_DARK, 0.45 * alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_star(pos: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(get_star_points(pos, radius), color)


## 네 갈래 반짝임 모양. 지도 위 반짝임도 같이 쓴다
static func get_star_points(pos: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		points.append(pos + Vector2.from_angle(TAU * float(i) / 8.0) * radius * (1.0 if i % 2 == 0 else 0.24))
	return points
