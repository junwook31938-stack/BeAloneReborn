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
const TERRAIN_RIVER: StringName = &"river"

const RISK_SAFE: StringName = &"safe"
const RISK_MEDIUM: StringName = &"medium"
const RISK_HIGH: StringName = &"high"

const RISK_LABELS: Dictionary = {
	RISK_SAFE: "안전",
	RISK_MEDIUM: "보통",
	RISK_HIGH: "위험",
}

const POI_NONE: StringName = &""
const POI_HOUSE: StringName = &"house"
const POI_TENT: StringName = &"tent"
const POI_SUPPLY_POST: StringName = &"supply_post"

const POI_TABLE: Dictionary = {
	POI_HOUSE: {"label": "폐가", "short": "집", "default_drops": 1},
	POI_TENT: {"label": "야영 텐트", "short": "텐", "default_drops": 1},
	POI_SUPPLY_POST: {"label": "보급 초소", "short": "초", "default_drops": 2},
}

# 확정 지형 테이블:
# - plain: 1 AP, passable = true
# - forest: 2 AP, passable = true
# - hill: 2 AP, passable = true
# - mountain: passable = false (시야 차단)
# - water: passable = false
const TERRAIN_TABLE: Dictionary = {
	TERRAIN_PLAIN: {"label": "평지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_SAFE},
	TERRAIN_FOREST: {"label": "숲", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM},
	TERRAIN_HILL: {"label": "언덕", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_HIGH},
	TERRAIN_MOUNTAIN: {"label": "산", "move_cost": -1, "passable": false, "blocks_vision": true, "forageable": false, "risk_level": RISK_HIGH},
	TERRAIN_WATER: {"label": "물", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE},
	TERRAIN_RIVER: {"label": "강", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE},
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
var map_seed: int = 2026
var dynamic_expansion_enabled: bool = true

# key: Vector2i(q, r) -> value: {"coord", "terrain", "visibility", "visit_count", "poi_type", "drop_count", "depleted", ...}
var _tiles: Dictionary = {}
# GDD [UI-01]: 타일별 방문 횟수 기록 (방문 후 이탈 또는 재진입 시 "이미 지나간 타일")
var _visit_counts: Dictionary = {}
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
	_visit_counts.clear()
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

	var prev_visits: int = maxi(0, int(_visit_counts.get(coord, 0)))
	_tiles[coord] = {
		"coord": coord,
		"terrain": terrain,
		"visibility": visibility,
		"visit_count": prev_visits,
		"poi_type": POI_NONE,
		"drop_count": -1,
		"depleted": false,
		"has_road": false,
		"entity": {},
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


func get_terrain_label(coord: Vector2i) -> String:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return "알 수 없음"
	return str((TERRAIN_TABLE[terrain] as Dictionary).get("label", String(terrain)))


func is_forageable(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return false
	if is_tile_depleted(coord):
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("forageable", false))


func get_risk_level(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	if tile.has("risk_level"):
		var custom_risk: StringName = StringName(tile["risk_level"])
		if RISK_LABELS.has(custom_risk):
			return custom_risk
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return RISK_SAFE
	return StringName((TERRAIN_TABLE[terrain] as Dictionary).get("risk_level", RISK_SAFE))


func get_risk_label(coord: Vector2i) -> String:
	var level: StringName = get_risk_level(coord)
	return str(RISK_LABELS.get(level, "보통"))


func has_event_hint(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	return bool((_tiles[coord] as Dictionary).get("has_event_hint", false))


func set_tile_event_hint(coord: Vector2i, enabled: bool) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	tile["has_event_hint"] = enabled
	return true


## GDD v0.3.4: 타일 위 적·좀비·약탈자·생존자 등 엔티티 정보 설정/조회 (컨텍스트 타일 인스펙터 연동)
func set_tile_entity(
	coord: Vector2i,
	entity_type: StringName,
	entity_label: String = "",
	threat_label: String = ""
) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if entity_type.is_empty():
		tile["entity"] = {}
		return true
	var fallback_label: String = entity_label.strip_edges()
	if fallback_label.is_empty():
		match entity_type:
			&"zombie":
				fallback_label = "좀비"
			&"raider":
				fallback_label = "약탈자"
			&"feral_dog":
				fallback_label = "들개"
			&"survivor":
				fallback_label = "생존자"
			_:
				fallback_label = String(entity_type)
	tile["entity"] = {
		"type": String(entity_type),
		"label": fallback_label,
		"threat": threat_label.strip_edges(),
	}
	grid_changed.emit()
	return true


func clear_tile_entity(coord: Vector2i) -> bool:
	return set_tile_entity(coord, &"")


func get_tile_entity(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {}
	var ent_v: Variant = (_tiles[coord] as Dictionary).get("entity", {})
	return (ent_v as Dictionary).duplicate(true) if ent_v is Dictionary else {}


# ==============================================================================
# GDD [UI-01] 방문 이력, POI·고갈 추적 및 강물(river/water) 인접 판별 헬퍼
# ==============================================================================
func get_visit_count(coord: Vector2i) -> int:
	if _tiles.has(coord):
		var tile: Dictionary = _tiles[coord] as Dictionary
		if tile.has("visit_count"):
			return maxi(0, int(tile.get("visit_count", 0)))
	return maxi(0, int(_visit_counts.get(coord, 0)))


func set_visit_count(coord: Vector2i, count: int) -> bool:
	if not _tiles.has(coord):
		return false
	var clamped: int = maxi(0, count)
	_visit_counts[coord] = clamped
	(_tiles[coord] as Dictionary)["visit_count"] = clamped
	return true


func increment_visit_count(coord: Vector2i) -> int:
	var next_count: int = get_visit_count(coord) + 1
	_visit_counts[coord] = next_count
	if _tiles.has(coord):
		(_tiles[coord] as Dictionary)["visit_count"] = next_count
	return next_count


func has_visited(coord: Vector2i) -> bool:
	return get_visit_count(coord) > 0


## 이미 지나간 타일 여부:
## - 한 번 이상 방문한 뒤 떠난 타일(visit_count >= 1 && coord != player_coord)
## - 이미 지나갔던 타일에 재진입한 경우(visit_count >= 2)
func is_already_passed(coord: Vector2i) -> bool:
	var count: int = get_visit_count(coord)
	return count >= 2 or (count >= 1 and coord != player_coord)


func reset_visit_history(mark_current: bool = true) -> void:
	_visit_counts.clear()
	for key: Variant in _tiles.keys():
		if _tiles[key] is Dictionary:
			(_tiles[key] as Dictionary)["visit_count"] = 0
	if mark_current and has_tile(player_coord):
		set_visit_count(player_coord, 1)


func set_tile_poi(coord: Vector2i, poi_type: StringName, drop_count: int = -1) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if poi_type == POI_NONE or not POI_TABLE.has(poi_type):
		tile["poi_type"] = POI_NONE
		tile["drop_count"] = -1
		tile["depleted"] = false
		return true
	var def: Dictionary = POI_TABLE[poi_type] as Dictionary
	var effective_drops: int = drop_count if drop_count >= 0 else int(def.get("default_drops", 1))
	tile["poi_type"] = poi_type
	tile["drop_count"] = effective_drops
	tile["depleted"] = (effective_drops <= 0)
	return true


func get_poi_type(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return POI_NONE
	return StringName((_tiles[coord] as Dictionary).get("poi_type", POI_NONE))


func get_poi_label(coord: Vector2i) -> String:
	var poi: StringName = get_poi_type(coord)
	if poi == POI_NONE or not POI_TABLE.has(poi):
		return ""
	return str((POI_TABLE[poi] as Dictionary).get("label", String(poi)))


func get_poi_short_label(coord: Vector2i) -> String:
	var poi: StringName = get_poi_type(coord)
	if poi == POI_NONE or not POI_TABLE.has(poi):
		return ""
	return str((POI_TABLE[poi] as Dictionary).get("short", ""))


func get_remaining_drop_count(coord: Vector2i) -> int:
	if not _tiles.has(coord):
		return -1
	return int((_tiles[coord] as Dictionary).get("drop_count", -1))


func is_tile_depleted(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if bool(tile.get("depleted", false)):
		return true
	var poi: StringName = StringName(tile.get("poi_type", POI_NONE))
	var drops: int = int(tile.get("drop_count", -1))
	return poi != POI_NONE and drops == 0


func consume_tile_drop(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {"ok": false, "depleted": false, "remaining_drops": -1}
	var tile: Dictionary = _tiles[coord] as Dictionary
	var poi: StringName = StringName(tile.get("poi_type", POI_NONE))
	var drops: int = int(tile.get("drop_count", -1))
	if poi == POI_NONE or drops < 0:
		return {"ok": true, "depleted": false, "remaining_drops": -1}
	if drops <= 0:
		tile["depleted"] = true
		return {"ok": false, "depleted": true, "remaining_drops": 0}
	var next_drops: int = maxi(0, drops - 1)
	tile["drop_count"] = next_drops
	tile["depleted"] = (next_drops <= 0)
	grid_changed.emit()
	return {"ok": true, "depleted": bool(tile["depleted"]), "remaining_drops": next_drops}


static func is_river_terrain(terrain: StringName) -> bool:
	return terrain == TERRAIN_RIVER or terrain == TERRAIN_WATER


## 현재 타일 또는 6방향 인접 타일이 강물(river/water)인지 판별한다.
func is_near_river(coord: Vector2i) -> bool:
	if has_tile(coord) and is_river_terrain(get_terrain(coord)):
		return true
	for neighbor: Vector2i in get_neighbors(coord):
		if has_tile(neighbor) and is_river_terrain(get_terrain(neighbor)):
			return true
	return false


# ==============================================================================
# GDD v0.3.3: 강물(최소 3타일 연속) 및 평지 도로 자동 타일링 연결 헬퍼
# ==============================================================================
func set_tile_road(coord: Vector2i, enabled: bool) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if enabled and StringName(tile.get("terrain", &"")) != TERRAIN_PLAIN:
		return false
	tile["has_road"] = enabled
	return true


func is_road_tile(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	return StringName(tile.get("terrain", &"")) == TERRAIN_PLAIN and bool(tile.get("has_road", false))


## 6방향 인접 강/물 타일 연결 비트마스크를 반환한다 (AXIAL_DIRECTIONS 인덱스 기준).
func get_river_connection_mask(coord: Vector2i) -> int:
	if not _tiles.has(coord) or not is_river_terrain(get_terrain(coord)):
		return 0
	var mask: int = 0
	for i: int in range(AXIAL_DIRECTIONS.size()):
		var neighbor: Vector2i = coord + AXIAL_DIRECTIONS[i]
		if has_tile(neighbor) and is_river_terrain(get_terrain(neighbor)):
			mask |= (1 << i)
	return mask


## 6방향 인접 평지 도로 타일 연결 비트마스크를 반환한다 (AXIAL_DIRECTIONS 인덱스 기준).
func get_road_connection_mask(coord: Vector2i) -> int:
	if not is_road_tile(coord):
		return 0
	var mask: int = 0
	for i: int in range(AXIAL_DIRECTIONS.size()):
		var neighbor: Vector2i = coord + AXIAL_DIRECTIONS[i]
		if is_road_tile(neighbor):
			mask |= (1 << i)
	return mask


func get_connected_directions(coord: Vector2i, kind: StringName) -> Array[int]:
	var mask: int = get_river_connection_mask(coord) if kind == &"river" else get_road_connection_mask(coord)
	var dirs: Array[int] = []
	for i: int in range(AXIAL_DIRECTIONS.size()):
		if (mask & (1 << i)) != 0:
			dirs.append(i)
	return dirs


## 특정 강/물 타일이 속한 연속 강물 체인의 총 타일 수를 반환한다.
func get_river_chain_length_at(coord: Vector2i) -> int:
	if not has_tile(coord) or not is_river_terrain(get_terrain(coord)):
		return 0
	var visited: Dictionary = {coord: true}
	var queue: Array[Vector2i] = [coord]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for neighbor: Vector2i in get_neighbors(cur):
			if not visited.has(neighbor) and has_tile(neighbor) and is_river_terrain(get_terrain(neighbor)):
				visited[neighbor] = true
				queue.append(neighbor)
	return visited.size()


## 맵 내 가장 긴 연속 강물 체인 길이를 반환한다.
func get_longest_river_chain_length() -> int:
	var visited: Dictionary = {}
	var best: int = 0
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if visited.has(c) or not is_river_terrain(get_terrain(c)):
			continue
		var queue: Array[Vector2i] = [c]
		visited[c] = true
		var head: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			for nb: Vector2i in get_neighbors(cur):
				if not visited.has(nb) and has_tile(nb) and is_river_terrain(get_terrain(nb)):
					visited[nb] = true
					queue.append(nb)
		best = maxi(best, queue.size())
	return best


## HUD/렌더러 표시용 타일 요약을 반환한다 (UNEXPLORED 타일은 지형/위험도 정보를 누출하지 않는다).
func get_tile_summary(coord: Vector2i, game_state_override: Node = null) -> Dictionary:
	if not _tiles.has(coord):
		return {"valid": false, "coord": coord}

	var vis: VisibilityState = get_visibility(coord)
	var is_player_tile: bool = (coord == player_coord)
	if vis == VisibilityState.UNEXPLORED:
		return {
			"valid": true,
			"coord": coord,
			"visibility": vis,
			"visibility_name": &"unexplored",
			"terrain": &"",
			"terrain_label": "미탐사",
			"risk_level": &"",
			"risk_label": "미확인",
			"passable": false,
			"move_cost": -1,
			"can_move": false,
			"move_block_reason": &"unexplored",
			"forageable": false,
			"has_event_hint": false,
			"is_player_tile": is_player_tile,
			"visit_count": 0,
			"visited": false,
			"already_passed": false,
			"passed_label": "",
			"near_river": false,
			"poi_type": POI_NONE,
			"poi_label": "",
			"poi_short_label": "",
			"drop_count": -1,
			"depleted": false,
			"has_road": false,
			"river_mask": 0,
			"road_mask": 0,
			"entity": {},
		}

	var terrain: StringName = get_terrain(coord)
	var risk_level: StringName = get_risk_level(coord)
	var block_reason: StringName = get_move_block_reason(coord, game_state_override)
	var visit_count: int = get_visit_count(coord)
	var already_passed: bool = is_already_passed(coord)
	return {
		"valid": true,
		"coord": coord,
		"visibility": vis,
		"visibility_name": get_visibility_name(coord),
		"terrain": terrain,
		"terrain_label": get_terrain_label(coord),
		"risk_level": risk_level,
		"risk_label": str(RISK_LABELS.get(risk_level, "보통")),
		"passable": is_passable(coord),
		"move_cost": get_move_cost(coord),
		"can_move": block_reason == &"",
		"move_block_reason": block_reason,
		"forageable": is_forageable(coord),
		"has_event_hint": has_event_hint(coord) if vis == VisibilityState.VISIBLE else false,
		"is_player_tile": is_player_tile,
		"visit_count": visit_count,
		"visited": visit_count > 0,
		"already_passed": already_passed,
		"passed_label": "이미 지나간 타일" if already_passed else "",
		"near_river": is_near_river(coord),
		"poi_type": get_poi_type(coord),
		"poi_label": get_poi_label(coord),
		"poi_short_label": get_poi_short_label(coord),
		"drop_count": get_remaining_drop_count(coord),
		"depleted": is_tile_depleted(coord),
		"has_road": is_road_tile(coord),
		"river_mask": get_river_connection_mask(coord),
		"road_mask": get_road_connection_mask(coord),
		"entity": get_tile_entity(coord) if vis == VisibilityState.VISIBLE else {},
	}


## 테스트 및 초기 프로토타입용 결정적 헥스 클러스터 맵을 생성한다.
func generate_demo_map(map_radius: int = 3, seed_value: int = 2026) -> void:
	_tiles.clear()
	_visit_counts.clear()
	map_seed = seed_value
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
			if coord != Vector2i.ZERO and is_passable(coord) and rng.randf() < 0.22:
				set_tile_event_hint(coord, true)

	# 시작 지점(0, 0)을 평지로 확보하고, 최소 3타일 이상 연속되는 강물 체인과 평지 도로를 연결한다.
	set_tile(Vector2i.ZERO, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
	_carve_river_chain(effective_radius, rng)
	_carve_plain_roads(rng)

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
	set_visit_count(player_coord, 1)
	update_visibility()
	grid_changed.emit()


## 최소 3타일 이상 이어지는 연속 강물(TERRAIN_RIVER) 체인을 결정적으로 생성한다.
func _carve_river_chain(effective_radius: int, rng: RandomNumberGenerator) -> void:
	var target_len: int = maxi(3, mini(effective_radius + 2, 5))
	var start_candidates: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if c == Vector2i.ZERO:
			continue
		var dist: int = hex_distance(Vector2i.ZERO, c)
		if dist >= 1 and dist <= effective_radius:
			start_candidates.append(c)
	if start_candidates.is_empty():
		return

	# 시작점 근처(거리 1~2)를 우선 선택해 플레이어가 초반에 강물을 발견·채수/씻기 테스트 가능하게 유도한다.
	var near_candidates: Array[Vector2i] = []
	for c: Vector2i in start_candidates:
		if hex_distance(Vector2i.ZERO, c) <= mini(2, effective_radius):
			near_candidates.append(c)
	var pool: Array[Vector2i] = near_candidates if not near_candidates.is_empty() else start_candidates
	var start_coord: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]

	var chain: Array[Vector2i] = [start_coord]
	var used: Dictionary = {Vector2i.ZERO: true, start_coord: true}
	var current: Vector2i = start_coord
	var prev_dir_idx: int = rng.randi_range(0, AXIAL_DIRECTIONS.size() - 1)

	for _step: int in range(target_len - 1):
		var candidates: Array[Dictionary] = []
		for i: int in range(AXIAL_DIRECTIONS.size()):
			var nb: Vector2i = current + AXIAL_DIRECTIONS[i]
			if not has_tile(nb) or used.has(nb):
				continue
			# 자연스러운 완만한 굽이를 위해 직전 방향과 ±1 방향에 높은 우선순위를 준다.
			var turn_diff: int = mini(absi(i - prev_dir_idx), 6 - absi(i - prev_dir_idx))
			candidates.append({"coord": nb, "dir": i, "turn": turn_diff})
		if candidates.is_empty():
			break
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["turn"]) < int(b["turn"])
		)
		var pick_limit: int = mini(2, candidates.size())
		var chosen: Dictionary = candidates[rng.randi_range(0, pick_limit - 1)]
		current = chosen["coord"] as Vector2i
		prev_dir_idx = int(chosen["dir"])
		used[current] = true
		chain.append(current)

	# 3타일 미만이면 반대 끝(chain[0])에서 추가 확장해 최소 3타일 연속을 보장한다.
	if chain.size() < 3:
		var head_cur: Vector2i = chain[0]
		while chain.size() < 3:
			var added: bool = false
			for i: int in range(AXIAL_DIRECTIONS.size()):
				var nb: Vector2i = head_cur + AXIAL_DIRECTIONS[i]
				if has_tile(nb) and not used.has(nb):
					used[nb] = true
					chain.insert(0, nb)
					head_cur = nb
					added = true
					break
			if not added:
				break

	for c: Vector2i in chain:
		set_tile(c, TERRAIN_RIVER, VisibilityState.UNEXPLORED)


## 인접한 평지(TERRAIN_PLAIN) 타일끼리 도로(has_road)로 연결한다.
func _carve_plain_roads(rng: RandomNumberGenerator) -> void:
	var plain_coords: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if get_terrain(c) == TERRAIN_PLAIN:
			plain_coords.append(c)
	if plain_coords.size() < 2:
		return

	# 시작점 (0,0)과 연결되는 평지 도로 체인 우선 형성
	var current: Vector2i = Vector2i.ZERO
	var visited: Dictionary = {current: true}
	var road_chain: Array[Vector2i] = [current]
	var max_steps: int = mini(6, plain_coords.size())
	for _i: int in range(max_steps):
		var next_plains: Array[Vector2i] = []
		for nb: Vector2i in get_neighbors(current):
			if has_tile(nb) and not visited.has(nb) and get_terrain(nb) == TERRAIN_PLAIN:
				next_plains.append(nb)
		if next_plains.is_empty():
			break
		current = next_plains[rng.randi_range(0, next_plains.size() - 1)]
		visited[current] = true
		road_chain.append(current)

	if road_chain.size() >= 2:
		for c: Vector2i in road_chain:
			set_tile_road(c, true)
	else:
		# (0,0) 주변에 인접 평지가 없으면 임의의 인접 평지 쌍을 도로로 연결한다.
		for c: Vector2i in plain_coords:
			for nb: Vector2i in get_neighbors(c):
				if has_tile(nb) and get_terrain(nb) == TERRAIN_PLAIN:
					set_tile_road(c, true)
					set_tile_road(nb, true)
					return


## 시야 경계 도달/이동 시 center 주변 반경(기본 vision_radius + 1)의 미생성 타일을 동적으로 확장한다.
func expand_around(center: Vector2i, expand_radius: int = -1) -> int:
	var effective_radius: int = (vision_radius + 1) if expand_radius < 0 else maxi(1, expand_radius)
	var created_count: int = 0
	for dq: int in range(-effective_radius, effective_radius + 1):
		var r_min: int = maxi(-effective_radius, -dq - effective_radius)
		var r_max: int = mini(effective_radius, -dq + effective_radius)
		for dr: int in range(r_min, r_max + 1):
			var coord: Vector2i = Vector2i(center.x + dq, center.y + dr)
			if not _tiles.has(coord):
				_generate_tile_at(coord)
				created_count += 1
	if created_count > 0:
		grid_changed.emit()
	return created_count


func _generate_tile_at(coord: Vector2i) -> void:
	if _tiles.has(coord):
		return
	if coord == Vector2i.ZERO:
		set_tile(coord, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var coord_hash: int = (map_seed * 73856093) ^ (coord.x * 19349663) ^ (coord.y * 83492791)
	rng.seed = absi(coord_hash) + 1

	var roll: float = rng.randf()
	var terrain: StringName = TERRAIN_PLAIN
	var adj_river_count: int = 0
	var adj_road_count: int = 0
	for nb: Vector2i in get_neighbors(coord):
		if has_tile(nb):
			if is_river_terrain(get_terrain(nb)):
				adj_river_count += 1
			if is_road_tile(nb):
				adj_road_count += 1

	# 인접 강물이 1칸(끝단)이면 일정 확률로 강줄기를 이어 연장한다.
	if adj_river_count == 1 and roll < 0.32:
		terrain = TERRAIN_RIVER
	elif roll < 0.42:
		terrain = TERRAIN_PLAIN
	elif roll < 0.66:
		terrain = TERRAIN_FOREST
	elif roll < 0.82:
		terrain = TERRAIN_HILL
	elif roll < 0.92:
		terrain = TERRAIN_MOUNTAIN
	elif roll < 0.96:
		terrain = TERRAIN_RIVER
	else:
		terrain = TERRAIN_WATER

	set_tile(coord, terrain, VisibilityState.UNEXPLORED)
	if terrain == TERRAIN_PLAIN and adj_road_count >= 1 and rng.randf() < 0.55:
		set_tile_road(coord, true)
	if is_passable(coord):
		if rng.randf() < 0.22:
			set_tile_event_hint(coord, true)
		var poi_roll: float = rng.randf()
		if poi_roll < 0.08:
			set_tile_poi(coord, POI_HOUSE)
		elif poi_roll < 0.14:
			set_tile_poi(coord, POI_TENT)
		elif poi_roll < 0.17:
			set_tile_poi(coord, POI_SUPPLY_POST)


func export_tile_progress() -> Dictionary:
	var tiles_payload: Dictionary = {}
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var coord: Vector2i = key as Vector2i
		var tile: Dictionary = _tiles[coord] as Dictionary
		var coord_key: String = "%d,%d" % [coord.x, coord.y]
		tiles_payload[coord_key] = {
			"terrain": String(tile.get("terrain", TERRAIN_PLAIN)),
			"visibility": int(tile.get("visibility", VisibilityState.UNEXPLORED)),
			"visit_count": get_visit_count(coord),
			"poi_type": String(tile.get("poi_type", POI_NONE)),
			"drop_count": int(tile.get("drop_count", -1)),
			"depleted": bool(tile.get("depleted", false)),
			"has_event_hint": bool(tile.get("has_event_hint", false)),
			"has_road": bool(tile.get("has_road", false)),
			"entity": get_tile_entity(coord),
		}
	return {
		"map_seed": map_seed,
		"player_coord": [player_coord.x, player_coord.y],
		"tiles": tiles_payload,
	}


func import_tile_progress(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if data.has("map_seed"):
		map_seed = int(data.get("map_seed", map_seed))
	var tiles_variant: Variant = data.get("tiles", null)
	if tiles_variant is Dictionary:
		for raw_key: Variant in (tiles_variant as Dictionary).keys():
			var parts: PackedStringArray = str(raw_key).split(",")
			if parts.size() != 2:
				continue
			var coord: Vector2i = Vector2i(int(parts[0]), int(parts[1]))
			var raw_tile: Variant = (tiles_variant as Dictionary)[raw_key]
			if not (raw_tile is Dictionary):
				continue
			var t_dict: Dictionary = raw_tile as Dictionary
			var terrain: StringName = StringName(str(t_dict.get("terrain", "plain")))
			if not TERRAIN_TABLE.has(terrain):
				terrain = TERRAIN_PLAIN
			var vis_int: int = clampi(int(t_dict.get("visibility", VisibilityState.UNEXPLORED)), 0, 2)
			set_tile(coord, terrain, vis_int as VisibilityState)
			set_visit_count(coord, int(t_dict.get("visit_count", 0)))
			var poi_name: StringName = StringName(str(t_dict.get("poi_type", "")))
			var drop_val: int = int(t_dict.get("drop_count", -1))
			if poi_name != POI_NONE and POI_TABLE.has(poi_name):
				set_tile_poi(coord, poi_name, maxi(0, drop_val))
			if bool(t_dict.get("depleted", false)):
				(_tiles[coord] as Dictionary)["depleted"] = true
				if poi_name != POI_NONE:
					(_tiles[coord] as Dictionary)["drop_count"] = 0
			set_tile_event_hint(coord, bool(t_dict.get("has_event_hint", false)))
			if bool(t_dict.get("has_road", false)):
				set_tile_road(coord, true)
			var ent_v: Variant = t_dict.get("entity", null)
			if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
				var ed: Dictionary = ent_v as Dictionary
				set_tile_entity(
					coord,
					StringName(str(ed.get("type", ""))),
					str(ed.get("label", "")),
					str(ed.get("threat", ""))
				)

	var p_variant: Variant = data.get("player_coord", null)
	if p_variant is Array and (p_variant as Array).size() >= 2:
		var loaded_coord: Vector2i = Vector2i(int((p_variant as Array)[0]), int((p_variant as Array)[1]))
		if has_tile(loaded_coord):
			player_coord = loaded_coord
	update_visibility()
	grid_changed.emit()
	return true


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
	increment_visit_count(player_coord)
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
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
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
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		move_rejected.emit(target_coord, &"player_dead")
		return false
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		move_rejected.emit(target_coord, &"already_victory")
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
	increment_visit_count(player_coord)
	if dynamic_expansion_enabled:
		expand_around(player_coord, vision_radius + 1)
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
