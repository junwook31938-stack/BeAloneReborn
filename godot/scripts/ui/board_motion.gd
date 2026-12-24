extends Node2D
## 지도 위 말의 이동 연출과 소음 링 (V2-12). HexMapView의 자식으로 붙는다.
## 판정이 끝난 뒤의 그림만 담당하며, 움직이는 동안 HexMapView._draw()는 hides()가 참인 말을 그리지 않는다.
## 연출이 없을 때는 _process를 끈다.

signal finished

const PLAYER_MOVE_SEC: float = 0.32
const ENEMY_MOVE_SEC: float = 0.28
const LAND_SEC: float = 0.10
const HOP_HEIGHT: float = 0.55 # hex_size 배수
const HOP_SCALE: float = 1.15
const WALK_HOP_SEC: float = 0.21 # 여러 칸을 갈 때 한 칸 뛰는 시간. 한 칸만 움직일 때보다 빠르다
const WALK_LAND_SEC: float = 0.05 # 여러 칸을 갈 때 칸마다 내려앉는 시간
const TILT_DEG: float = 5.0
const SHAKE_SEC: float = 0.45 # 덫을 밟은 말이 좌우로 흔들리는 시간
const SHAKE_HOLD_SEC: float = 0.45 # 흔들린 뒤 피해 숫자를 읽을 시간
const SHAKE_SWING: float = 0.09 # 말 크기 배수
const SHAKE_COUNT: float = 4.0
const HURT_TINT: Color = Color(1.0, 0.55, 0.48)
const LAND_SQUASH: Vector2 = Vector2(1.10, 0.90)
const SHADOW_ALPHA: float = 0.30
const SHADOW_SPREAD: float = 0.35 # 가장 높이 떴을 때 그림자가 넓어지는 비율
const SHADOW_FADE: float = 0.55 # 가장 높이 떴을 때 그림자가 옅어지는 비율
const MAX_STEP_SEC: float = 0.05 # 첫 그림을 읽느라 한 프레임이 길어져도 연출이 통째로 건너뛰지 않게 한다
const RING_SEC: float = 0.45
const RING_COUNT: int = 2
const NOISE_LABEL_SEC: float = 1.5
const RING_COLOR: Color = Color(0.86, 0.36, 0.14, 1.0)

var _pieces: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _noise_label: Label = null
var _noise_label_coord: Vector2i = Vector2i.ZERO
var _noise_label_t: float = 0.0
static var _shadow_texture: GradientTexture2D = null


func _init() -> void:
	name = "BoardMotion"
	set_process(false)


## coord_to_position: 타일 좌표를 지금 화면 위치로 바꾸는 함수. 연출 중 지도를 끌어도 말이 따라간다.
func add_piece(from: Vector2i, to: Vector2i, piece_tex: Texture2D, ring_tex: Texture2D, piece_size: float, is_player: bool, trap: Dictionary = {}) -> void:
	if piece_tex == null:
		return
	var root: Node2D = Node2D.new()
	root.name = "MovingPiece"
	var shadow: Sprite2D = Sprite2D.new()
	shadow.name = "ShadowSprite"
	shadow.texture = _get_shadow_texture()
	root.add_child(shadow)
	var lift: Node2D = Node2D.new()
	root.add_child(lift)
	if ring_tex != null:
		lift.add_child(_create_sprite("RingSprite", ring_tex, piece_size * 0.72, 0.34))
	lift.add_child(_create_sprite("PieceSprite", piece_tex, piece_size * 0.88, 0.72))
	add_child(root)
	_pieces.append({"root": root, "shadow": shadow, "lift": lift, "from": from, "to": to, "path": [from, to] as Array[Vector2i], "size": piece_size, "is_player": is_player, "sec": 0.01 if from == to else (PLAYER_MOVE_SEC if is_player else ENEMY_MOVE_SEC), "t": 0.0, "trap": trap})
	if not trap.is_empty():
		_pieces[-1]["damage_label"] = _create_damage_label(int(trap["damage"]), root)
	_place_piece(_pieces[-1])
	set_process(true)


## 아직 뜨지 않은 플레이어 말의 길에 한 칸을 더한다. 말은 길을 따라 한 칸씩 뛰어 간다.
func extend_player_move(to: Vector2i) -> bool:
	for piece: Dictionary in _pieces:
		if piece["is_player"] and float(piece["t"]) == 0.0:
			var path: Array[Vector2i] = piece["path"]
			path.append(to)
			piece["to"] = to
			piece["sec"] = (WALK_HOP_SEC + WALK_LAND_SEC) * float(path.size() - 1) - WALK_LAND_SEC
			return true
	return false


## 소리가 난 칸에서 링이 퍼지고, 그 위에 text가 떠올랐다 사라진다.
func pulse_noise(coord: Vector2i, text: String) -> void:
	_clear_rings()
	for i: int in range(RING_COUNT):
		var ring: Line2D = Line2D.new()
		ring.name = "NoiseRing"
		ring.closed = true
		ring.antialiased = true
		ring.default_color = RING_COLOR
		for step_i: int in range(40):
			ring.add_point(Vector2.from_angle(TAU * float(step_i) / 40.0) * _get_hex_size())
		ring.visible = false
		add_child(ring)
		_rings.append({"node": ring, "coord": coord, "t": -RING_SEC * float(i)})
	_noise_label = _create_label("NoiseLabel", text)
	add_child(_noise_label)
	_noise_label_coord = coord
	_noise_label_t = 0.0
	set_process(true)


func is_moving() -> bool:
	return not _pieces.is_empty()


## 플레이어 말이 다 움직일 때까지 걸리는 시간. 움직이지 않으면 0이다.
func get_player_move_sec() -> float:
	for piece: Dictionary in _pieces:
		if piece["is_player"]:
			return float(piece["sec"])
	return 0.0


func hides_player() -> bool:
	return _pieces.any(func(piece: Dictionary) -> bool: return piece["is_player"])


func hides_enemy(coord: Vector2i) -> bool:
	return _pieces.any(func(piece: Dictionary) -> bool: return not piece["is_player"] and piece["to"] == coord)


## 건너뛰기·로드·리셋: 남은 연출을 치우고 말을 도착한 상태로 둔다.
func finish() -> void:
	_clear_rings()
	if _pieces.is_empty():
		set_process(false)
		return
	for piece: Dictionary in _pieces:
		(piece["root"] as Node2D).free()
	_pieces.clear()
	set_process(false)
	finished.emit()


func _process(delta: float) -> void:
	advance(minf(delta, MAX_STEP_SEC))


func advance(delta: float) -> void:
	_advance_rings(delta)
	if _pieces.is_empty():
		set_process(_has_noise())
		return
	var is_done: bool = true
	for piece: Dictionary in _pieces:
		piece["t"] = float(piece["t"]) + delta
		_place_piece(piece)
		is_done = is_done and float(piece["t"]) >= float(piece["sec"]) + LAND_SEC + (0.0 if (piece["trap"] as Dictionary).is_empty() else SHAKE_SEC + SHAKE_HOLD_SEC)
	if is_done:
		var rings: Array[Dictionary] = _rings
		var noise_label: Label = _noise_label
		_rings = []
		_noise_label = null
		finish()
		_rings = rings
		_noise_label = noise_label
		set_process(_has_noise())


func _place_piece(piece: Dictionary) -> void:
	var elapsed: float = float(piece["t"])
	var path: Array[Vector2i] = piece["path"]
	var is_walk: bool = path.size() > 2
	var hop_sec: float = WALK_HOP_SEC if is_walk else float(piece["sec"])
	var hop: int = clampi(floori(elapsed / (WALK_HOP_SEC + WALK_LAND_SEC)), 0, path.size() - 2) if is_walk else 0
	var hop_elapsed: float = elapsed - float(hop) * (WALK_HOP_SEC + WALK_LAND_SEC)
	var t: float = clampf(hop_elapsed / hop_sec, 0.0, 1.0)
	var height: float = sin(t * PI)
	var from_pos: Vector2 = _to_position(path[hop])
	var to_pos: Vector2 = _to_position(path[hop + 1])
	var piece_size: float = float(piece["size"])
	(piece["root"] as Node2D).position = from_pos.lerp(to_pos, smoothstep(0.0, 1.0, t))

	var shadow: Sprite2D = piece["shadow"] as Sprite2D
	var shadow_width: float = piece_size * 0.62 * (1.0 + SHADOW_SPREAD * height)
	shadow.position = Vector2(0.0, piece_size * 0.14)
	shadow.scale = Vector2(shadow_width, shadow_width * 0.62) / shadow.texture.get_size()
	shadow.modulate.a = 1.0 - SHADOW_FADE * height

	var lift: Node2D = piece["lift"] as Node2D
	lift.position = Vector2(0.0, -_get_hex_size() * HOP_HEIGHT * height)
	lift.rotation_degrees = signf(to_pos.x - from_pos.x) * TILT_DEG * height
	lift.scale = Vector2.ONE * lerpf(1.0, HOP_SCALE, height)
	if hop_elapsed > hop_sec:
		var land_sec: float = WALK_LAND_SEC if hop + 2 < path.size() else LAND_SEC
		lift.scale = LAND_SQUASH.lerp(Vector2.ONE, clampf((hop_elapsed - hop_sec) / land_sec, 0.0, 1.0))
	if not (piece["trap"] as Dictionary).is_empty():
		_place_hurt_piece(piece, elapsed - float(piece["sec"]) - LAND_SEC)


## 덫을 밟은 말: 좌우로 흔들리며 붉어지고 피해 숫자가 떠오른다. 쓰러졌으면 끝에서 사라진다.
func _place_hurt_piece(piece: Dictionary, elapsed: float) -> void:
	var label: Label = piece["damage_label"] as Label
	label.visible = elapsed > 0.0
	if elapsed <= 0.0:
		return
	var lift: Node2D = piece["lift"] as Node2D
	var t: float = clampf(elapsed / SHAKE_SEC, 0.0, 1.0)
	lift.position.x = sin(t * TAU * SHAKE_COUNT) * float(piece["size"]) * SHAKE_SWING * (1.0 - t)
	lift.modulate = HURT_TINT.lerp(Color.WHITE, t * t)
	label.position = Vector2(-label.size.x * 0.5, -float(piece["size"]) * lerpf(0.72, 0.98, smoothstep(0.0, 1.0, t)) - label.size.y * 0.5)
	if bool((piece["trap"] as Dictionary).get("killed", false)):
		(piece["root"] as Node2D).modulate.a = 1.0 - clampf((elapsed - SHAKE_SEC) / SHAKE_HOLD_SEC, 0.0, 1.0)


func _create_damage_label(damage: int, root: Node2D) -> Label:
	var label: Label = _create_label("TrapDamageLabel", "-%d" % damage)
	label.visible = false
	root.add_child(label)
	return label


func _create_label(node_name: String, text: String) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text
	label.add_theme_font_size_override("font_size", maxi(18, int(_get_hex_size() * 0.42)))
	label.add_theme_color_override("font_color", RING_COLOR.darkened(0.12))
	label.add_theme_color_override("font_outline_color", Color(1.0, 0.98, 0.92))
	label.add_theme_constant_override("outline_size", 8)
	label.size = label.get_combined_minimum_size()
	return label


func _has_noise() -> bool:
	return not _rings.is_empty() or _noise_label != null


func _advance_rings(delta: float) -> void:
	if _noise_label != null:
		_noise_label_t += delta
		var progress: float = minf(_noise_label_t / NOISE_LABEL_SEC, 1.0)
		_noise_label.position = _to_position(_noise_label_coord) - _noise_label.size * 0.5 - Vector2(0.0, _get_hex_size() * lerpf(0.9, 1.25, progress))
		_noise_label.modulate.a = minf(1.0, (1.0 - progress) * 3.0)
		if progress >= 1.0:
			_noise_label.free()
			_noise_label = null
	for i: int in range(_rings.size() - 1, -1, -1):
		var ring: Dictionary = _rings[i]
		ring["t"] = float(ring["t"]) + delta
		var node: Line2D = ring["node"] as Line2D
		var t: float = float(ring["t"]) / RING_SEC
		if t >= 1.0:
			node.free()
			_rings.remove_at(i)
			continue
		node.visible = t >= 0.0
		node.position = _to_position(ring["coord"])
		node.scale = Vector2.ONE * lerpf(0.45, 1.05, maxf(0.0, t))
		node.width = 4.0 / node.scale.x
		node.modulate.a = 1.0 - maxf(0.0, t)


func _clear_rings() -> void:
	for ring: Dictionary in _rings:
		(ring["node"] as Node).free()
	_rings.clear()
	if _noise_label != null:
		_noise_label.free()
		_noise_label = null


func _to_position(coord: Vector2i) -> Vector2:
	return get_parent().call("coord_to_pixel", coord) as Vector2


func _get_hex_size() -> float:
	return float(get_parent().get("hex_size"))


## HexMapView._draw_board_miniature_piece와 같은 자리·크기가 되도록 발밑을 원점으로 둔다.
func _create_sprite(node_name: String, tex: Texture2D, width: float, anchor_y: float) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = node_name
	sprite.texture = tex
	sprite.centered = false
	sprite.offset = -tex.get_size() * Vector2(0.5, anchor_y)
	sprite.scale = Vector2(width, width) / tex.get_size()
	return sprite


static func _get_shadow_texture() -> Texture2D:
	if _shadow_texture == null:
		var gradient: Gradient = Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(0.10, 0.07, 0.04, SHADOW_ALPHA), Color(0.10, 0.07, 0.04, SHADOW_ALPHA * 0.8), Color(0.10, 0.07, 0.04, 0.0)])
		_shadow_texture = GradientTexture2D.new()
		_shadow_texture.gradient = gradient
		_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
		_shadow_texture.fill_from = Vector2(0.5, 0.5)
		_shadow_texture.fill_to = Vector2(1.0, 0.5)
	return _shadow_texture
