extends Node2D
## 지도 위 황금 상자의 빛기둥과 반짝임. HexMapView가 그릴 때마다 자리를 넘겨받아 그 위에 겹쳐 그린다.
## 지도 전체를 다시 그리지 않도록 이 노드만 매 프레임 그리고, 보이는 상자가 없으면 멈춘다.

const STRENGTH: float = 0.3 # 처음 만든 세기에 대한 비율. 게임 분위기에 맞게 은은하게 둔다
const RAY_COUNT: int = 10
const STAR_COUNT: int = 3
const PHONE_FRAME_SEC: float = 1.0 / 15.0 # 휴대폰에서 다시 그리는 간격. PC는 매 프레임
const GOLD: Color = Color(1.0, 0.74, 0.20)
const LIGHT: Color = Color(1.0, 0.94, 0.66)

var _spots: Array[Vector3] = [] # x, y, 밝기
var _hex_size: float = 54.0
var _time: float = 0.0
var _drawn_time: float = 0.0 # 마지막으로 그린 때


func _init() -> void:
	name = "GoldenGlint"
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = blend
	set_process(false)


func set_spots(spots: Array[Vector3], hex_size: float) -> void:
	if spots.is_empty() and _spots.is_empty():
		return
	_spots = spots
	_hex_size = hex_size
	set_process(not spots.is_empty())
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if DeviceKind.is_phone() and _time - _drawn_time < PHONE_FRAME_SEC:
		return
	_drawn_time = _time
	queue_redraw()


func _draw() -> void:
	for spot: Vector3 in _spots:
		_draw_spot(Vector2(spot.x, spot.y), spot.z * STRENGTH)


func _draw_spot(center: Vector2, alpha: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
	var clear: Color = Color(GOLD, 0.0)
	# 멀리서도 보이는 빛기둥. 위로 갈수록, 옆으로 갈수록 옅어진다
	var foot: Vector2 = center - Vector2(0.0, _hex_size * 0.22)
	var top: Vector2 = foot - Vector2(0.0, _hex_size * 2.4)
	for width: float in [0.40, 0.20]:
		var side: Vector2 = Vector2(_hex_size * width * (0.9 + 0.1 * pulse), 0.0)
		var core: Color = Color(GOLD, (0.30 + 0.14 * pulse) * alpha)
		draw_polygon(PackedVector2Array([foot - side, foot, top]), PackedColorArray([clear, core, clear]))
		draw_polygon(PackedVector2Array([foot, foot + side, top]), PackedColorArray([core, clear, clear]))
	for i: int in range(RAY_COUNT):
		var angle: float = TAU * float(i) / float(RAY_COUNT) + _time * 0.45
		var root: Vector2 = center + Vector2.from_angle(angle) * _hex_size * 0.34 # 상자 그림을 가리지 않게 바깥에서 시작한다
		var tip: Vector2 = center + Vector2.from_angle(angle) * _hex_size * (1.02 if i % 2 == 0 else 0.74) * (0.92 + 0.08 * pulse)
		var side: Vector2 = Vector2.from_angle(angle + PI * 0.5) * _hex_size * 0.085
		draw_polygon(PackedVector2Array([root - side, root + side, tip]), PackedColorArray([Color(GOLD, 0.55 * alpha), Color(GOLD, 0.55 * alpha), clear]))
	for i: int in range(STAR_COUNT): # 자리를 옮겨 가며 떠오르는 반짝임
		var beat: float = _time * 0.75 + float(i) / float(STAR_COUNT)
		var life: float = fposmod(beat, 1.0)
		var seed_id: int = i + STAR_COUNT * (int(beat) % 50)
		var pos: Vector2 = center + Vector2((_pick(seed_id, 1.0) - 0.5) * 1.25, (_pick(seed_id, 2.0) - 0.5) * 0.8 - 0.35 * life) * _hex_size
		draw_colored_polygon(_get_star_points(pos, _hex_size * 0.17 * sin(life * PI) + 0.5), Color(LIGHT, sin(life * PI) * alpha))


## 번호마다 늘 같은 0~1 값. 프레임이 바뀌어도 반짝임의 자리가 흔들리지 않는다
static func _pick(index: int, salt: float) -> float:
	return fposmod(sin(float(index) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## 네 갈래 반짝임 모양
static func _get_star_points(pos: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		points.append(pos + Vector2.from_angle(TAU * float(i) / 8.0) * radius * (1.0 if i % 2 == 0 else 0.24))
	return points
