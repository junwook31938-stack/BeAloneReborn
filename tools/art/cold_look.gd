extends SceneTree
## 한파 연출 그림(눈 덮임, 녹는 눈, 화면 가장자리의 성에)을 그려 godot/art/weather/에 PNG로 저장한다.
##   godot --headless --path godot --script ../tools/art/cold_look.gd

const OUT_DIR: String = "res://art/weather/"
const TILE_PX: int = 256
const HEX_RADIUS: float = 0.416 # HexMapView.TILE_UV_SCALE. 칸의 꼭짓점이 그림에서 닿는 거리
const RIM_ALPHA: float = 0.42 # 칸의 가장자리는 모두 같은 두께라 어떻게 돌려도 이웃 칸과 이어진다
const FROST_SIZE: Vector2i = Vector2i(1024, 576)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _frost: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_rng.seed = 20261226
	_draw_snow("snow_cover.png", false)
	_draw_snow("snow_melt.png", true)
	_draw_frost()
	quit()


func _draw_snow(file_name: String, is_melting: bool) -> void:
	var drift: FastNoiseLite = _make_noise(0.014, 2)
	var grain: FastNoiseLite = _make_noise(0.11, 2)
	var image: Image = Image.create_empty(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
	for y: int in range(TILE_PX):
		for x: int in range(TILE_PX):
			var local: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / TILE_PX - Vector2(0.5, 0.5)
			var rim: float = _hex_distance(local) / HEX_RADIUS
			var height: float = drift.get_noise_2d(x, y) + grain.get_noise_2d(x, y) * 0.10
			var alpha: float = 0.0
			if is_melting: # 군데군데 남은 눈 더미
				alpha = smoothstep(0.06, 0.40, height) * 0.56 * (1.0 - smoothstep(0.80, 0.98, rim))
			else:
				alpha = lerpf(clampf(0.43 + height * 0.70, 0.16, 0.76), RIM_ALPHA, smoothstep(0.70, 0.98, rim))
			# 오른쪽 아래로 기운 면은 푸른 그늘이 져 쌓인 눈처럼 보인다
			var slope: float = drift.get_noise_2d(x + 5, y + 5) - drift.get_noise_2d(x - 5, y - 5)
			image.set_pixel(x, y, Color(0.97, 0.985, 1.0).lerp(Color(0.82, 0.89, 0.96), clampf(-slope * 2.6, 0.0, 0.75)) * Color(1, 1, 1, alpha))
	image.save_png(OUT_DIR + file_name)


## 뾰족한 꼭짓점이 위아래인 육각형에서 가운데부터 꼭짓점 쪽으로 잰 거리
func _hex_distance(p: Vector2) -> float:
	var q: Vector2 = p.abs()
	return maxf(q.x, q.x * 0.5 + q.y * 0.8660254) / 0.8660254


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
