class_name HexGrid
extends RefCounted
## pointy-top axial(Vector2i(q, r)) 기반 헥스 맵·시야(Fog of War)·이동 로직을 담당한다.
##
## 설계 원칙:
## - 렌더링/UI에 의존하지 않는 순수 코어 로직 모듈(godot/scripts/core/).
## - 확정 지형 테이블(plain/forest/hill/mountain/water)과 기본 시야 반경 2를 따른다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal player_moved(coord: Vector2i)
signal move_rejected(coord: Vector2i, reason: StringName)
signal visibility_changed()
signal grid_changed()

# ==============================================================================
# 상수 및 열거형
# ==============================================================================
enum VisibilityState {
	UNEXPLORED,
	EXPLORED,
	VISIBLE,
}

const DEFAULT_VISION_RADIUS: int = 2
const SQRT3: float = 1.7320508075688772

const TERRAIN_PLAIN: StringName = &"plain"
const TERRAIN_FOREST: StringName = &"forest"
const TERRAIN_HILL: StringName = &"hill"
const TERRAIN_MOUNTAIN: StringName = &"mountain"
const TERRAIN_WATER: StringName = &"water"

# 확정 지형 테이블:
# - plain: 1 AP, passable = true
# - forest: 2 AP, passable = true
# - hill: 2 AP, passable = true
# - mountain: passable = false (시야 차단)
# - water: passable = false
const TERRAIN_TABLE: Dictionary = {
	TERRAIN_PLAIN: {"move_cost": 1, "passable": true, "blocks_vision": false},
	TERRAIN_FOREST: {"move_cost": 2, "passable": true, "blocks_vision": false},
	TERRAIN_HILL: {"move_cost": 2, "passable": true, "blocks_vision": false},
	TERRAIN_MOUNTAIN: {"move_cost": -1, "passable": false, "blocks_vision": true},
	TERRAIN_WATER: {"move_cost": -1, "passable": false, "blocks_vision": false},
}

const VISIBILITY_NAMES: Dictionary = {
	VisibilityState.UNEXPLORED: &"unexplored",
	VisibilityState.EXPLORED: &"explored",
	VisibilityState.VISIBLE: &"visible",
}

# pointy-top axial 6방향 인접 벡터 (E, NE, NW, W, SW, SE)
const AXIAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

# ==============================================================================
# 상태 필드
# ==============================================================================
var vision_radius: int = DEFAULT_VISION_RADIUS
var player_coord: Vector2i = Vector2i.ZERO

# key: Vector2i(q, r) -> value: {"coord": Vector2i, "terrain": StringName, "visibility": VisibilityState}
var _tiles: Dictionary = {}
var _game_state: Node = null


func _init(game_state: Node = null) -> void:
	_game_state = game_state


# ==============================================================================
# GameState 안전 연결 (Autoload 미존재 방어)
# ==============================================================================
func set_game_state(game_state: Node) -> void:
	_game_state = game_state


func get_game_state() -> Node:
	return _resolve_game_state(null)


func _resolve_game_state(override_state: Node) -> Node:
	if override_state != null and is_instance_valid(override_state):
		return override_state
	if _game_state != null and is_instance_valid(_game_state):
		return _game_state
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree: SceneTree = main_loop as SceneTree
		if tree.root != null:
			return tree.root.get_node_or_null("GameState")
	return null


# ==============================================================================
# 타일·맵 구성
# ==============================================================================
func clear() -> void:
	_tiles.clear()
	player_coord = Vector2i.ZERO
	grid_changed.emit()


func set_tile(
	coord: Vector2i,
	terrain: StringName,
	visibility: VisibilityState = VisibilityState.UNEXPLORED
) -> bool:
	if not TERRAIN_TABLE.has(terrain):
		push_warning("HexGrid.set_tile: 알 수 없는 지형(%s)입니다." % String(terrain))
		return false

	_tiles[coord] = {
		"coord": coord,
		"terrain": terrain,
		"visibility": visibility,
	}
	return true


func has_tile(coord: Vector2i) -> bool:
	return _tiles.has(coord)


func get_tile(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {}
	return (_tiles[coord] as Dictionary).duplicate()


func get_all_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if key is Vector2i:
			coords.append(key as Vector2i)
	return coords


func get_terrain(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	return StringName(tile.get("terrain", &""))


func get_terrain_info(terrain: StringName) -> Dictionary:
	if not TERRAIN_TABLE.has(terrain):
		return {}
	return (TERRAIN_TABLE[terrain] as Dictionary).duplicate()


func is_passable(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("passable", false))


func get_move_cost(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return -1
	return int((TERRAIN_TABLE[terrain] as Dictionary).get("move_cost", -1))


func blocks_vision(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("blocks_vision", false))


func get_visibility(coord: Vector2i) -> VisibilityState:
	if not _tiles.has(coord):
		return VisibilityState.UNEXPLORED
	return int((_tiles[coord] as Dictionary).get("visibility", VisibilityState.UNEXPLORED)) as VisibilityState


func get_visibility_name(coord: Vector2i) -> StringName:
	var state: VisibilityState = get_visibility(coord)
	return StringName(VISIBILITY_NAMES.get(state, &"unexplored"))


## 테스트 및 초기 프로토타입용 결정적 헥스 클러스터 맵을 생성한다.
func generate_demo_map(map_radius: int = 3, map_seed: int = 2026) -> void:
	_tiles.clear()
	var effective_radius: int = maxi(1, map_radius)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map_seed

	for q: int in range(-effective_radius, effective_radius + 1):
		var r_min: int = maxi(-effective_radius, -q - effective_radius)
		var r_max: int = mini(effective_radius, -q + effective_radius)
		for r: int in range(r_min, r_max + 1):
			var coord: Vector2i = Vector2i(q, r)
			var terrain: StringName = TERRAIN_PLAIN
			if coord != Vector2i.ZERO:
				var roll: float = rng.randf()
				if roll < 0.42:
					terrain = TERRAIN_PLAIN
				elif roll < 0.66:
					terrain = TERRAIN_FOREST
				elif roll < 0.82:
					terrain = TERRAIN_HILL
				elif roll < 0.92:
					terrain = TERRAIN_MOUNTAIN
				else:
					terrain = TERRAIN_WATER
			set_tile(coord, terrain, VisibilityState.UNEXPLORED)

	# 시작 지점(0, 0)과 최소 1개 인접 타일은 이동 가능하도록 보장한다.
	set_tile(Vector2i.ZERO, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
	var has_passable_neighbor: bool = false
	for neighbor: Vector2i in get_neighbors(Vector2i.ZERO):
		if has_tile(neighbor) and is_passable(neighbor):
			has_passable_neighbor = true
			break
	if not has_passable_neighbor and has_tile(Vector2i(1, 0)):
		set_tile(Vector2i(1, 0), TERRAIN_PLAIN, VisibilityState.UNEXPLORED)

	player_coord = Vector2i.ZERO
	update_visibility()
	grid_changed.emit()


# ==============================================================================
# 시야(Fog of War: unexplored / explored / visible) 및 시선 판정
# ==============================================================================
func has_line_of_sight(from_coord: Vector2i, to_coord: Vector2i) -> bool:
	if from_coord == to_coord:
		return true
	# 경계선 대칭 오프셋 두 경로 중 하나라도 시야가 열려 있으면 보이는 것으로 판정한다.
	return _is_line_clear(from_coord, to_coord, 1.0) or _is_line_clear(from_coord, to_coord, -1.0)


func _is_line_clear(from_coord: Vector2i, to_coord: Vector2i, epsilon_sign: float) -> bool:
	var line: Array[Vector2i] = hex_line(from_coord, to_coord, epsilon_sign)
	for i: int in range(1, line.size() - 1):
		if blocks_vision(line[i]):
			return false
	return true


func update_visibility(radius: int = -1) -> void:
	update_visibility_from(player_coord, radius)


func update_visibility_from(origin: Vector2i, radius: int = -1) -> void:
	var effective_radius: int = vision_radius if radius < 0 else radius

	# 기존 visible 타일은 explored(Fog 유지)로 전환한다.
	for key: Variant in _tiles.keys():
		var tile: Dictionary = _tiles[key] as Dictionary
		if int(tile.get("visibility", VisibilityState.UNEXPLORED)) == VisibilityState.VISIBLE:
			tile["visibility"] = VisibilityState.EXPLORED

	# 현재 시야 반경 내 시선이 통하는 타일을 visible로 갱신한다.
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var coord: Vector2i = key as Vector2i
		if hex_distance(origin, coord) <= effective_radius and has_line_of_sight(origin, coord):
			var visible_tile: Dictionary = _tiles[coord] as Dictionary
			visible_tile["visibility"] = VisibilityState.VISIBLE

	visibility_changed.emit()


# ==============================================================================
# 이동 규칙 (인벤토리 40장 제한 확인 -> AP 소모 -> 이동 및 시그널 발행)
# ==============================================================================
func set_player_coord(coord: Vector2i, refresh_visibility: bool = true) -> bool:
	if not has_tile(coord):
		return false
	player_coord = coord
	if refresh_visibility:
		update_visibility()
	return true


func get_move_block_reason(target_coord: Vector2i, game_state_override: Node = null) -> StringName:
	if target_coord == player_coord:
		return &"same_tile"
	if not has_tile(target_coord):
		return &"out_of_bounds"
	if hex_distance(player_coord, target_coord) != 1:
		return &"not_adjacent"
	if not is_passable(target_coord):
		return &"impassable"

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if not state.has_method("can_move_with_inventory") or not state.has_method("consume_ap"):
		return &"invalid_game_state"
	if not bool(state.call("can_move_with_inventory")):
		return &"inventory_over_limit"

	var cost: int = get_move_cost(target_coord)
	if cost < 0:
		return &"impassable"
	if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"

	return &""


func can_move_to(target_coord: Vector2i, game_state_override: Node = null) -> bool:
	return get_move_block_reason(target_coord, game_state_override) == &""


func get_movable_neighbors(game_state_override: Node = null) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for neighbor: Vector2i in get_neighbors(player_coord):
		if can_move_to(neighbor, game_state_override):
			result.append(neighbor)
	return result


func try_move_to(target_coord: Vector2i, game_state_override: Node = null) -> bool:
	if target_coord == player_coord:
		move_rejected.emit(target_coord, &"same_tile")
		return false
	if not has_tile(target_coord):
		move_rejected.emit(target_coord, &"out_of_bounds")
		return false
	if hex_distance(player_coord, target_coord) != 1:
		move_rejected.emit(target_coord, &"not_adjacent")
		return false
	if not is_passable(target_coord):
		move_rejected.emit(target_coord, &"impassable")
		return false

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		push_warning("HexGrid.try_move_to: GameState를 찾을 수 없어 이동을 중단합니다.")
		move_rejected.emit(target_coord, &"missing_game_state")
		return false
	if not state.has_method("can_move_with_inventory") or not state.has_method("consume_ap"):
		push_warning("HexGrid.try_move_to: GameState에 필수 이동 메서드가 없습니다.")
		move_rejected.emit(target_coord, &"invalid_game_state")
		return false

	if not bool(state.call("can_move_with_inventory")):
		move_rejected.emit(target_coord, &"inventory_over_limit")
		return false

	var cost: int = get_move_cost(target_coord)
	if cost < 0:
		move_rejected.emit(target_coord, &"impassable")
		return false
	if not bool(state.call("consume_ap", cost)):
		move_rejected.emit(target_coord, &"insufficient_ap")
		return false

	player_coord = target_coord
	update_visibility()
	player_moved.emit(player_coord)
	return true


# ==============================================================================
# Pointy-Top Axial 좌표 기하 유틸리티
# ==============================================================================
static func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dq + dr) + absi(dr)) >> 1


static func get_neighbors(coord: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	for dir: Vector2i in AXIAL_DIRECTIONS:
		neighbors.append(coord + dir)
	return neighbors


static func axial_to_pixel(coord: Vector2i, hex_size: float) -> Vector2:
	var x: float = hex_size * (SQRT3 * float(coord.x) + (SQRT3 * 0.5) * float(coord.y))
	var y: float = hex_size * (1.5 * float(coord.y))
	return Vector2(x, y)


static func pixel_to_axial(pixel: Vector2, hex_size: float) -> Vector2i:
	if is_zero_approx(hex_size):
		return Vector2i.ZERO
	var qf: float = ((SQRT3 / 3.0) * pixel.x - (1.0 / 3.0) * pixel.y) / hex_size
	var rf: float = ((2.0 / 3.0) * pixel.y) / hex_size
	return axial_round(qf, rf)


static func axial_round(qf: float, rf: float) -> Vector2i:
	var sf: float = -qf - rf
	var rq: float = roundf(qf)
	var rr: float = roundf(rf)
	var rs: float = roundf(sf)

	var dq: float = absf(rq - qf)
	var dr: float = absf(rr - rf)
	var ds: float = absf(rs - sf)

	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs

	return Vector2i(int(rq), int(rr))


static func hex_line(
	from_coord: Vector2i,
	to_coord: Vector2i,
	epsilon_sign: float = 1.0
) -> Array[Vector2i]:
	var dist: int = hex_distance(from_coord, to_coord)
	var results: Array[Vector2i] = []
	if dist == 0:
		results.append(from_coord)
		return results

	var sign_val: float = 1.0 if epsilon_sign >= 0.0 else -1.0
	var a_q: float = float(from_coord.x) + (1e-6 * sign_val)
	var a_r: float = float(from_coord.y) + (2e-6 * sign_val)
	var b_q: float = float(to_coord.x) + (1e-6 * sign_val)
	var b_r: float = float(to_coord.y) + (2e-6 * sign_val)

	for i: int in range(dist + 1):
		var t: float = float(i) / float(dist)
		results.append(axial_round(lerpf(a_q, b_q, t), lerpf(a_r, b_r, t)))
	return results


static func get_hex_corners(center: Vector2, hex_size: float) -> PackedVector2Array:
	var corners: PackedVector2Array = PackedVector2Array()
	corners.resize(6)
	for i: int in range(6):
		var angle_rad: float = deg_to_rad(60.0 * float(i) - 30.0)
		corners[i] = center + Vector2(cos(angle_rad), sin(angle_rad)) * hex_size
	return corners
