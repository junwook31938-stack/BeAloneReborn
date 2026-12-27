extends SceneTree
## 한파에 화면 가장자리에 끼는 성에를 그려 godot/art/weather/에 PNG로 저장한다. 타일에 쌓인 눈은 snow_import.py가 만든다.
##   godot --headless --path godot --script ../tools/art/cold_look.gd

const OUT_DIR: String = "res://art/weather/"
const FROST_SIZE: Vector2i = Vector2i(1024, 576)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _frost: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_rng.seed = 20261226
	_draw_frost()
	quit()


func _make_noise(frequency: float, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


func _draw_frost() -> void:
	_frost.resize(FROST_SIZE.x * FROST_SIZE.y)
	var haze: FastNoiseLite = _make_noise(0.012, 3)
	var size: Vector2 = Vector2(FROST_SIZE)
	for y: int in range(FROST_SIZE.y): # 가장자리의 뿌연 김
		for x: int in range(FROST_SIZE.x):
			var edge: float = minf(minf(x, size.x - x) / 80.0, minf(y, size.y - y) / 165.0) + haze.get_noise_2d(x, y) * 0.35
			_frost[y * FROST_SIZE.x + x] = 0.42 * pow(clampf(1.0 - edge, 0.0, 1.0), 1.6)
	for side: int in range(4): # 네 변에서 안쪽으로 자라는 깃털 모양 결정
		var is_flat: bool = side < 2
		var along: float = 0.0
		while along < (size.x if is_flat else size.y):
			var root: Vector2 = [Vector2(along, 0), Vector2(along, size.y), Vector2(0, along), Vector2(size.x, along)][side]
			var inward: float = [PI * 0.5, -PI * 0.5, 0.0, PI][side]
			_grow(root, inward + _rng.randf_range(-0.6, 0.6), _rng.randf_range(70.0, 142.0) if is_flat else _rng.randf_range(30.0, 84.0), 1.5, 0)
			along += _rng.randf_range(9.0, 22.0)
	var image: Image = Image.create_empty(FROST_SIZE.x, FROST_SIZE.y, false, Image.FORMAT_RGBA8)
	for y: int in range(FROST_SIZE.y):
		for x: int in range(FROST_SIZE.x):
			image.set_pixel(x, y, Color(0.93, 0.97, 1.0, minf(_frost[y * FROST_SIZE.x + x], 0.92)))
	image.save_png(OUT_DIR + "frost_edge.png")


func _grow(from: Vector2, angle: float, length: float, width: float, depth: int) -> void:
	var pos: Vector2 = from
	var bend: float = _rng.randf_range(-0.006, 0.006)
	var step: float = 6.0
	var gone: float = 0.0
	while gone < length:
		var next: Vector2 = pos + Vector2.from_angle(angle) * step
		var life: float = 1.0 - gone / length
		_stroke(pos, next, width * (0.45 + 0.55 * life), (0.80 if depth == 0 else 0.62) * (0.25 + 0.75 * life))
		if depth < 2 and gone > 4.0:
			for turn: float in [-1.0, 1.0]:
				_grow(next, angle + turn * 1.02, (length - gone) * _rng.randf_range(0.18, 0.36), width * 0.7, depth + 1 if length > 30.0 else 2)
		pos = next
		angle += bend * step
		gone += step


func _stroke(a: Vector2, b: Vector2, width: float, alpha: float) -> void:
	var box: Rect2i = Rect2i(Rect2(a, Vector2.ZERO).expand(b).grow(width + 1.0))
	for y: int in range(maxi(0, box.position.y), mini(FROST_SIZE.y, box.end.y + 1)):
		for x: int in range(maxi(0, box.position.x), mini(FROST_SIZE.x, box.end.x + 1)):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var cover: float = clampf(width * 0.5 + 0.6 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)), 0.0, 1.0)
			var i: int = y * FROST_SIZE.x + x
			_frost[i] = maxf(_frost[i], cover * alpha)
