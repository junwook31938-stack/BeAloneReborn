extends Node2D
## 지도 위의 한파 연출: 내리는 눈과 화면 가장자리의 성에. HexMapView가 지도를 그릴 때마다 상태를 넘겨받는다.
## 눈 덮임과 푸른빛은 지도 쪽(HexMapView)이 이 파일의 값으로 직접 그린다. HUD보다 아래라 글자색과 터치에 영향이 없다.

enum Phase { NONE, EVE, ACTIVE, THAW } ## 평소 / 한파 전날 / 한파 중 / 끝난 다음 날

const FROST_TEXTURE: Texture2D = preload("res://art/weather/frost_edge.png")
const SNOW_TEXTURES: Dictionary = {Phase.ACTIVE: preload("res://art/weather/snow_cover.png"), Phase.THAW: preload("res://art/weather/snow_melt.png")}
const MAP_TINTS: Dictionary = {Phase.ACTIVE: Color(0.87, 0.95, 1.14)} # 없으면 흰색(그대로)
const FLAKE_COUNTS: Dictionary = {Phase.EVE: 30, Phase.ACTIVE: 80} # 없으면 눈이 내리지 않는다
const FLAKE_SECONDS: float = 10.0 # 화면 위에서 아래까지 내려오는 시간
const FROST_FADE_SEC: float = 0.8

var _phase: Phase = Phase.NONE
var _has_frost: bool = false
var _view_size: Vector2 = Vector2.ZERO
var _flakes: CPUParticles2D = null
var _frost_tween: Tween = null


## 저장하지 않고 날짜와 위기 일정으로만 정한다. 그래서 불러온 직후에도 같은 모습이다.
static func get_phase(state: Node) -> Phase:
	if state == null or not is_instance_valid(state) or not state.has_method("get_crisis"):
		return Phase.NONE
	var day: int = int(state.get("day"))
	if _is_cold_day(state, day):
		return Phase.ACTIVE
	if _is_cold_day(state, day + 1):
		return Phase.EVE
	return Phase.THAW if _is_cold_day(state, day - 1) else Phase.NONE


static func _is_cold_day(state: Node, day: int) -> bool:
	var crisis: Dictionary = CrisisSystem.get_crisis(state, day)
	return not crisis.is_empty() and bool(crisis["active"]) and crisis["kind"] == CrisisSystem.COLD_WAVE


static func get_map_tint(phase: Phase) -> Color:
	return MAP_TINTS.get(phase, Color.WHITE)


func _init() -> void:
	name = "ColdLook"
	z_index = 1 # 움직이는 말보다 위
	self_modulate.a = 0.0


## is_animated가 false면(연출 줄이기) 눈은 내리지 않고 성에는 바로 나타난다.
func show_look(phase: Phase, has_frost: bool, is_animated: bool, view_size: Vector2) -> void:
	var is_resized: bool = view_size != _view_size
	_view_size = view_size
	var flake_count: int = int(FLAKE_COUNTS.get(phase, 0)) if is_animated else 0
	if is_resized or flake_count != get_flake_count():
		_reset_flakes(flake_count)
	_phase = phase
	if has_frost != _has_frost:
		_has_frost = has_frost
		if _frost_tween != null:
			_frost_tween.kill()
			_frost_tween = null
		if is_animated and is_inside_tree():
			_frost_tween = create_tween()
			_frost_tween.tween_property(self, "self_modulate:a", 1.0 if has_frost else 0.0, FROST_FADE_SEC)
			_frost_tween.tween_callback(queue_redraw)
		else:
			self_modulate.a = 1.0 if has_frost else 0.0
		queue_redraw()
	elif is_resized:
		queue_redraw()


func get_flake_count() -> int:
	return _flakes.amount if _flakes != null else 0


func has_frost() -> bool:
	return _has_frost


## 눈이 내리지 않을 때는 노드를 없애 매 프레임 계산이 남지 않게 한다.
func _reset_flakes(count: int) -> void:
	if _flakes != null:
		_flakes.free()
		_flakes = null
	if count <= 0:
		return
	_flakes = CPUParticles2D.new()
	_flakes.amount = count
	_flakes.lifetime = FLAKE_SECONDS
	_flakes.preprocess = FLAKE_SECONDS # 켜자마자 화면 전체에 흩어져 있게 한다
	_flakes.texture = _make_flake_texture()
	_flakes.position = Vector2(_view_size.x * 0.46, -16.0)
	_flakes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_flakes.emission_rect_extents = Vector2(_view_size.x * 0.54, 1.0)
	_flakes.direction = Vector2(0.09, 1.0)
	_flakes.spread = 5.0
	_flakes.gravity = Vector2.ZERO
	var speed: float = (_view_size.y + 32.0) / FLAKE_SECONDS
	_flakes.initial_velocity_min = speed
	_flakes.initial_velocity_max = speed * 1.5
	_flakes.scale_amount_min = 0.20
	_flakes.scale_amount_max = 0.46
	add_child(_flakes)


## 밝은 양피지 위에서도 보이도록 흰 점 둘레에 옅은 푸른 테를 두른다.
static func _make_flake_texture() -> GradientTexture2D:
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.40, 0.66, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.95), Color(0.50, 0.66, 0.84, 0.34), Color(0.50, 0.66, 0.84, 0.0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _draw() -> void:
	if _has_frost or self_modulate.a > 0.0:
		draw_texture_rect(FROST_TEXTURE, Rect2(Vector2.ZERO, _view_size), false)
