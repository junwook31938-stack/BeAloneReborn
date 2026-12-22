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
const DEFAULT_RIVER_CHAIN_LENGTH: int = 5
const SQRT3: float = 1.7320508075688772
const HOSTILE_ENTITY_TYPES: Array[StringName] = [
	&"zombie",
	&"raider",
	&"feral_dog",
	&"scavenger",
	&"infected_brute",
	&"armored_stalker",
	&"pack_alpha",
]

const TERRAIN_PLAIN: StringName = &"plain"
const TERRAIN_FOREST: StringName = &"forest"
const TERRAIN_HILL: StringName = &"hill"
const TERRAIN_MOUNTAIN: StringName = &"mountain"
const TERRAIN_WATER: StringName = &"water"
const TERRAIN_RIVER: StringName = &"river"
const TERRAIN_MARSH: StringName = &"marsh"
const TERRAIN_RUINS: StringName = &"ruins"
const TERRAIN_FARMLAND: StringName = &"farmland"
const TERRAIN_CLIFF: StringName = &"cliff"

const RISK_SAFE: StringName = &"safe"
const RISK_MEDIUM: StringName = &"medium"
const RISK_HIGH: StringName = &"high"

# 타일 이벤트 마커 배치 확률 (신규 생성 타일은 일차별 event_chance_bonus가 더해진다)
const TILE_EVENT_CHANCE: float = 0.22
const RISK_LABELS: Dictionary = {
	RISK_SAFE: "안전",
	RISK_MEDIUM: "보통",
	RISK_HIGH: "위험",
}

# V2-16 기존 지형 일부를 신규 지형으로 바꾸는 확률: [신규 지형, 누적 확률]
const TERRAIN_VARIANTS: Dictionary = {
	TERRAIN_PLAIN: [[TERRAIN_FARMLAND, 0.14], [TERRAIN_RUINS, 0.24]],
	TERRAIN_FOREST: [[TERRAIN_MARSH, 0.20]],
	TERRAIN_HILL: [[TERRAIN_RUINS, 0.10]],
	TERRAIN_MOUNTAIN: [[TERRAIN_CLIFF, 0.40]],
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

# 진입·설치 시 거점(GameState.has_shelter)으로 인정하는 POI
const SHELTER_POI_TYPES: Array[StringName] = [POI_HOUSE, POI_TENT]

# 확정 지형 테이블:
# - plain: 1 AP, passable = true
# - forest: 2 AP, passable = true
# - hill: 2 AP, passable = true
# - mountain: passable = false (시야 차단)
# - water: passable = false
const TERRAIN_TABLE: Dictionary = {
	TERRAIN_PLAIN: {"label": "평지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_FOREST: {"label": "숲", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 1},
	TERRAIN_HILL: {"label": "언덕", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_HIGH, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_MOUNTAIN: {"label": "산", "move_cost": -1, "passable": false, "blocks_vision": true, "forageable": false, "risk_level": RISK_HIGH, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_WATER: {"label": "강", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_RIVER: {"label": "강", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_MARSH: {"label": "습지", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 1, "note": "은엄폐 · 채수 가능 · 시야-1"},
	TERRAIN_RUINS: {"label": "폐허", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 0, "note": "은엄폐 · 폐품 파밍"},
	TERRAIN_FARMLAND: {"label": "농지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": false, "vision_penalty": 0, "vision_bonus": 1, "note": "시야+1 · 식량 · 은신 불리"},
	TERRAIN_CLIFF: {"label": "절벽", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_HIGH, "provides_cover": false, "vision_penalty": 0, "note": "인접한 칸에서 시야+1"},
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
var last_player_coord: Vector2i = Vector2i.ZERO
## 연속 도로 이동 보너스: 도로 1칸(1AP)을 걸으면 이어지는 다음 도로 칸은 0AP로 이동한다.
var road_bonus_ready: bool = false
## 직전 이동이 0AP 도로 보너스였는지 (소음 보정 판정용)
var last_move_used_road_bonus: bool = false
## 소음 이벤트 표시 정보 {"source": 소리가 난 칸, "enemy": 접근 중인 적의 칸}. 턴이 끝나면 사라지며 저장하지 않는다.
var noise_alert: Dictionary = {}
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
	noise_alert.clear()
	road_bonus_ready = false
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
		"has_campfire": false,
		"entity": {},
		"event_id": &"",
		"event_consumed": false,
		"event_threat": &"",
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
	if road_bonus_ready and is_road_step(player_coord, coord):
		return 0
	return int((TERRAIN_TABLE[terrain] as Dictionary).get("move_cost", -1))


## 두 타일이 맞닿은 도로 구간인지 (인접한 도로 타일은 항상 서로 연결된다).
func is_road_step(from_coord: Vector2i, to_coord: Vector2i) -> bool:
	return hex_distance(from_coord, to_coord) == 1 and is_road_tile(from_coord) and is_road_tile(to_coord)


## 정보창용 도로 요약. 도로가 아니면 빈 Dictionary.
func get_road_info(coord: Vector2i) -> Dictionary:
	if not is_road_tile(coord):
		return {}
	var links: int = get_connected_directions(coord, &"road").size()
	return {"links": links, "connected": links > 0, "free_now": get_move_cost(coord) == 0}


func blocks_vision(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("blocks_vision", false))


## GDD v0.3.6: 숲 타일 은엄폐(적 시야 상실·탐지 차단) 여부 및 시야 패널티 조회
func is_cover_tile(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("provides_cover", false))


func is_player_in_cover() -> bool:
	return is_cover_tile(player_coord)


func get_terrain_vision_penalty(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return 0
	return maxi(0, int((TERRAIN_TABLE[terrain] as Dictionary).get("vision_penalty", 0)))


func get_effective_vision_radius(origin: Vector2i = player_coord, base_radius: int = -1) -> int:
	var effective_base: int = vision_radius if base_radius < 0 else maxi(1, base_radius)
	return maxi(1, effective_base - get_terrain_vision_penalty(origin) + get_terrain_vision_bonus(origin))


## 농지처럼 트인 지형이거나 절벽과 맞닿은 칸이면 시야 +1 (중첩되지 않음).
func get_terrain_vision_bonus(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return 0
	if int((TERRAIN_TABLE[terrain] as Dictionary).get("vision_bonus", 0)) > 0:
		return 1
	for nb: Vector2i in get_neighbors(coord):
		if get_terrain(nb) == TERRAIN_CLIFF:
			return 1
	return 0


## 도로·이벤트·시설은 그대로 두고 지형만 신규 지형으로 바꾼다.
## 좌표별 별도 난수를 써서 기존 시드의 강·도로·적 배치가 바뀌지 않는다.
func _apply_terrain_variant(coord: Vector2i) -> void:
	var terrain: StringName = get_terrain(coord)
	if coord == Vector2i.ZERO or is_road_tile(coord) or not TERRAIN_VARIANTS.has(terrain):
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "terrain_variant"])
	var roll: float = rng.randf()
	for option: Array in TERRAIN_VARIANTS[terrain] as Array:
		if roll < float(option[1]):
			(_tiles[coord] as Dictionary)["terrain"] = option[0]
			return


## 적이 target_coord의 대상을 탐지할 수 있는지 판정한다.
## 숲 은엄폐 타일에 숨어 있으면(동일 타일 접촉 제외) 적 시야 상실·탐지 차단으로 false를 반환한다.
func can_enemy_detect_target(
	enemy_coord: Vector2i,
	target_coord: Vector2i,
	detection_range: int = 2
) -> bool:
	if not has_tile(enemy_coord) or not has_tile(target_coord):
		return false
	var dist: int = hex_distance(enemy_coord, target_coord)
	if dist == 0:
		return true
	if dist > maxi(1, detection_range):
		return false
	if is_cover_tile(target_coord):
		return false
	return has_line_of_sight(enemy_coord, target_coord)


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
	return not get_active_event_id(coord).is_empty()


func set_tile_event_hint(coord: Vector2i, enabled: bool) -> bool:
	if not _tiles.has(coord):
		return false
	if not enabled:
		return set_tile_event(coord, &"")
	if has_event_hint(coord):
		return true
	return set_tile_event(coord, _pick_tile_event_id(coord))


# ==============================================================================
# 타일 이벤트 (마커 = 실제 발생 이벤트). 이벤트 정의·가중치는 ForagingSystem.MAP_EVENTS가 단일 기준이다.
# ==============================================================================
## event_id가 비어 있으면 이벤트를 제거한다. threat가 비어 있으면 이벤트 기본 위협도를 쓴다.
func set_tile_event(coord: Vector2i, event_id: StringName, threat: StringName = &"", consumed: bool = false) -> bool:
	if not _tiles.has(coord) or (not event_id.is_empty() and not ForagingSystem.has_map_event(event_id)):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	tile["event_id"] = event_id
	tile["event_consumed"] = consumed and not event_id.is_empty()
	if event_id.is_empty():
		tile["event_threat"] = &""
	else:
		tile["event_threat"] = threat if ForagingSystem.EVENT_THREAT_LABELS.has(threat) else ForagingSystem.get_map_event_threat(event_id)
	return true


## 아직 소진되지 않은 이벤트 ID (없으면 빈 값).
func get_active_event_id(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	return &"" if bool(tile.get("event_consumed", false)) else StringName(tile.get("event_id", &""))


func consume_tile_event(coord: Vector2i) -> bool:
	if get_active_event_id(coord).is_empty():
		return false
	(_tiles[coord] as Dictionary)["event_consumed"] = true
	grid_changed.emit()
	return true


## 시야 상태에 맞춰 공개 가능한 이벤트 정보만 반환한다.
## state: "" 없음/미탐사, "unknown" 안개 속 미확인(?), "active" 활성, "consumed" 소진
func get_tile_event_info(coord: Vector2i) -> Dictionary:
	var info: Dictionary = {"state": &"", "id": &"", "label": "", "threat": &"", "threat_label": "", "remaining": 0}
	if not _tiles.has(coord):
		return info
	var tile: Dictionary = _tiles[coord] as Dictionary
	var event_id: StringName = StringName(tile.get("event_id", &""))
	var vis: VisibilityState = get_visibility(coord)
	if event_id.is_empty() or vis == VisibilityState.UNEXPLORED:
		return info
	var consumed: bool = bool(tile.get("event_consumed", false))
	if vis != VisibilityState.VISIBLE and not consumed:
		info["state"] = &"unknown"
		return info
	info["state"] = &"consumed" if consumed else &"active"
	info["id"] = event_id
	info["label"] = ForagingSystem.get_map_event_title(event_id)
	info["threat"] = StringName(tile.get("event_threat", &""))
	info["threat_label"] = str(ForagingSystem.EVENT_THREAT_LABELS.get(info["threat"], "보통"))
	info["remaining"] = 0 if consumed else 1
	return info


func _get_current_day() -> int:
	var state: Node = get_game_state()
	return maxi(1, int(state.get("day"))) if state != null and state.get("day") != null else 1


## 시드와 좌표로 고정 배정한다 (맵 생성 난수열을 소비하지 않아 기존 시드의 지형이 바뀌지 않는다).
func _pick_tile_event_id(coord: Vector2i) -> StringName:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "tile_event"])
	return ForagingSystem.pick_map_event_id(rng.randf(), _get_current_day())


## GDD v0.3.4~v0.3.6: 타일 위 적·좀비·약탈자·생존자 엔티티 및 예상 이동경로 설정/조회
static func is_hostile_entity_type(entity_type: StringName) -> bool:
	return HOSTILE_ENTITY_TYPES.has(entity_type)


func set_tile_entity(
	coord: Vector2i,
	entity_type: StringName,
	entity_label: String = "",
	threat_label: String = "",
	planned_path: Array = []
) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if entity_type.is_empty():
		tile["entity"] = {}
		grid_changed.emit()
		return true
	var fallback_label: String = entity_label.strip_edges()
	if fallback_label.is_empty():
		match entity_type:
			&"zombie":
				fallback_label = "좀비"
			&"raider":
				fallback_label = "약탈꾼"
			&"feral_dog":
				fallback_label = "들개"
			&"survivor":
				fallback_label = "생존자"
			_:
				fallback_label = String(entity_type)
	var normalized_path: Array[Vector2i] = []
	for step_v: Variant in planned_path:
		if step_v is Vector2i:
			normalized_path.append(step_v as Vector2i)
		elif step_v is Array and (step_v as Array).size() >= 2:
			normalized_path.append(Vector2i(int((step_v as Array)[0]), int((step_v as Array)[1])))
	tile["entity"] = {
		"type": String(entity_type),
		"label": fallback_label,
		"threat": threat_label.strip_edges(),
		"planned_path": normalized_path,
	}
	grid_changed.emit()
	return true


func set_tile_entity_path(coord: Vector2i, planned_path: Array[Vector2i]) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	var ent_v: Variant = tile.get("entity", {})
	if not (ent_v is Dictionary) or (ent_v as Dictionary).is_empty():
		return false
	var ent: Dictionary = ent_v as Dictionary
	var copied: Array[Vector2i] = []
	for pt: Vector2i in planned_path:
		copied.append(pt)
	ent["planned_path"] = copied
	tile["entity"] = ent
	grid_changed.emit()
	return true


func clear_tile_entity(coord: Vector2i) -> bool:
	return set_tile_entity(coord, &"")


func get_tile_entity(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {}
	var ent_v: Variant = (_tiles[coord] as Dictionary).get("entity", {})
	return (ent_v as Dictionary).duplicate(true) if ent_v is Dictionary else {}


func get_hostile_entity_at(coord: Vector2i) -> Dictionary:
	var ent: Dictionary = get_tile_entity(coord)
	if ent.is_empty():
		return {}
	var ent_type: StringName = StringName(str(ent.get("type", "")))
	if not is_hostile_entity_type(ent_type):
		return {}
	return ent


func get_hostile_entities() -> Array[Dictionary]:
	var coords: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if not get_hostile_entity_at(c).is_empty():
			coords.append(c)
	coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var out: Array[Dictionary] = []
	for c: Vector2i in coords:
		out.append({
			"coord": c,
			"entity": get_hostile_entity_at(c),
		})
	return out


static func get_enemy_turn_steps(entity_type: StringName) -> int:
	match entity_type:
		&"feral_dog", &"pack_alpha":
			return 2
		_:
			return 1


## 실제 턴당 이동력. 방랑 약탈꾼은 도로에서 출발하거나 첫 칸까지 평지로 이어질 때만 2칸 움직인다.
func get_enemy_steps_for_move(entity_type: StringName, from_coord: Vector2i, first_dest: Vector2i) -> int:
	if entity_type == &"scavenger":
		var on_open_ground: bool = get_terrain(from_coord) == TERRAIN_PLAIN and get_terrain(first_dest) == TERRAIN_PLAIN
		return 2 if is_road_tile(from_coord) or on_open_ground else 1
	return get_enemy_turn_steps(entity_type)


## 턴 종료(END TURN)마다 맵 위 적대 엔티티를 예상 이동경로에 따라 실제 이동시키고,
## 플레이어 타일과 겹친 경우 encounters 배열로 반환한다.
## ambush_avoid_chance(0.0~1.0): 플레이어 타일로 파고드는 적을 야간 경계로 막아 인접 칸에 멈추게 할 확률.
func advance_enemies_turn(steps_override: int = -1, ambush_avoid_chance: float = 0.0) -> Dictionary:
	var moved_list: Array[Dictionary] = []
	var encounter_list: Array[Dictionary] = []
	var avoided_list: Array[Dictionary] = []
	noise_alert.clear()
	road_bonus_ready = false # 하루가 지나면 연속 도로 이동이 끊긴다
	var snapshot: Array[Dictionary] = get_hostile_entities()
	if snapshot.is_empty():
		return {"moved": moved_list, "encounters": encounter_list, "avoided": avoided_list}

	var occupied: Dictionary = {}
	for entry: Dictionary in snapshot:
		occupied[entry["coord"] as Vector2i] = true

	var any_changed: bool = false
	for entry: Dictionary in snapshot:
		var start_coord: Vector2i = entry["coord"] as Vector2i
		var ent: Dictionary = get_hostile_entity_at(start_coord)
		if ent.is_empty():
			continue

		# 이미 플레이어와 같은 칸에 있으면 바로 조우 기록
		if start_coord == player_coord:
			encounter_list.append({
				"from": start_coord,
				"coord": player_coord,
				"entity": ent.duplicate(true),
			})
			continue

		var cur_coord: Vector2i = start_coord
		var steps_taken: int = 0
		# 화살표 표시와 같은 계산을 써서 예상 경로와 실제 이동을 일치시킨다
		var turn_path: Array[Vector2i] = _plan_enemy_turn_path(start_coord, ent, occupied, steps_override)
		for step_i: int in range(1, turn_path.size()):
			var dest: Vector2i = turn_path[step_i]
			if dest == player_coord and ambush_avoid_chance > 0.0 and randf() < ambush_avoid_chance:
				avoided_list.append({"from": start_coord, "coord": cur_coord, "entity": ent.duplicate(true)})
				break

			var moved_ent: Dictionary = ent.duplicate(true)
			moved_ent["planned_path"] = _advance_planned_path(moved_ent.get("planned_path", []), cur_coord, dest)

			(_tiles[cur_coord] as Dictionary)["entity"] = {}
			# 플레이어 칸에 여러 적이 몰리면 먼저 도착한 적을 맵에 남기고, 나머지는 조우 목록으로 함께 전투에 참가한다
			if get_hostile_entity_at(dest).is_empty():
				(_tiles[dest] as Dictionary)["entity"] = moved_ent
			occupied.erase(cur_coord)
			occupied[dest] = true
			ent = moved_ent
			cur_coord = dest
			steps_taken += 1
			any_changed = true

			if cur_coord == player_coord:
				encounter_list.append({
					"from": start_coord,
					"coord": player_coord,
					"entity": moved_ent.duplicate(true),
				})
				break

		if steps_taken > 0:
			moved_list.append({
				"from": start_coord,
				"to": cur_coord,
				"steps": steps_taken,
				"entity": ent.duplicate(true),
			})

	if any_changed:
		grid_changed.emit()

	return {
		"moved": moved_list,
		"encounters": encounter_list,
		"avoided": avoided_list,
	}


func find_safe_retreat_coord(from_coord: Vector2i, preferred_coord: Vector2i = Vector2i(999999, 999999)) -> Vector2i:
	if (
		preferred_coord != from_coord
		and has_tile(preferred_coord)
		and is_passable(preferred_coord)
		and get_hostile_entity_at(preferred_coord).is_empty()
		and hex_distance(from_coord, preferred_coord) == 1
	):
		return preferred_coord
	for nb: Vector2i in get_neighbors(from_coord):
		if has_tile(nb) and is_passable(nb) and get_hostile_entity_at(nb).is_empty():
			return nb
	return from_coord


## 타일 캠프파이어 설치 상태 설정/조회
func set_tile_campfire(coord: Vector2i, enabled: bool = true) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	tile["has_campfire"] = enabled
	grid_changed.emit()
	return true


func has_tile_campfire(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	return bool((_tiles[coord] as Dictionary).get("has_campfire", false))


## 맵 위 적 상한 (일차·소음에 따라 2~5체). 턴 종료 스폰과 소음 접근 스폰이 함께 지킨다.
static func get_enemy_cap(day: int, noise_level: int = 0) -> int:
	return clampi(2 + int((maxi(1, day) - 1) / 2) + (1 if noise_level >= 6 else 0), 2, 5)


static func _get_enemy_pool(cur_day: int) -> Array[Dictionary]:
	var enemy_pool: Array[Dictionary] = []
	if cur_day <= 1:
		enemy_pool = [
			{"type": &"zombie", "label": "좀비", "threat": "낮음"},
			{"type": &"raider", "label": "약탈꾼", "threat": "보통"},
			{"type": &"feral_dog", "label": "야생 들개", "threat": "낮음"},
		]
	elif cur_day <= 3:
		enemy_pool = [
			{"type": &"zombie", "label": "좀비", "threat": "낮음"},
			{"type": &"raider", "label": "약탈꾼", "threat": "보통"},
			{"type": &"feral_dog", "label": "야생 들개", "threat": "낮음"},
			{"type": &"scavenger", "label": "방랑 약탈꾼", "threat": "보통"},
			{"type": &"infected_brute", "label": "감염된 거구", "threat": "높음"},
		]
	else:
		enemy_pool = [
			{"type": &"raider", "label": "약탈꾼", "threat": "보통"},
			{"type": &"feral_dog", "label": "야생 들개", "threat": "낮음"},
			{"type": &"infected_brute", "label": "감염된 거구", "threat": "높음"},
			{"type": &"armored_stalker", "label": "장갑 추적자", "threat": "높음"},
			{"type": &"pack_alpha", "label": "무리 우두머리", "threat": "높음"},
		]
	return enemy_pool


## V2-17: 소리가 난 칸에서 2~3칸 떨어진 곳에 접근할 적 1체를 정한다. 시야 밖을 먼저 쓰고, 없으면 숲·폐허·도로를 쓴다.
## 상한에 도달했으면 새로 만들지 않고 가까운 기존 적이 소리를 듣는다. 마땅한 적이 없으면 빈 Dictionary.
func spawn_noise_approacher(source: Vector2i, day: int, noise_level: int, spawn_seq: int = 0) -> Dictionary:
	noise_alert = {"source": source}
	var reachable: Dictionary = _get_walk_distances(player_coord, 6)
	var hostiles: Array[Dictionary] = get_hostile_entities()
	var enemy_coord: Vector2i = player_coord
	var is_new: bool = hostiles.size() < get_enemy_cap(day, noise_level)
	if is_new:
		var hidden: Array[Vector2i] = []
		var covered: Array[Vector2i] = []
		for c: Vector2i in reachable:
			var dist: int = hex_distance(source, c)
			if dist < 2 or dist > 3 or hex_distance(player_coord, c) < 2 or not get_tile_entity(c).is_empty() or has_tile_campfire(c):
				continue
			if get_visibility(c) != VisibilityState.VISIBLE:
				hidden.append(c)
			elif get_terrain(c) == TERRAIN_FOREST or get_terrain(c) == TERRAIN_RUINS or is_road_tile(c):
				covered.append(c)
		var pool_coords: Array[Vector2i] = hidden if not hidden.is_empty() else covered
		if pool_coords.is_empty():
			is_new = false
		else:
			pool_coords.sort()
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = hash([map_seed, source.x, source.y, day, noise_level, spawn_seq, "noise_spawn"])
			enemy_coord = pool_coords[rng.randi_range(0, pool_coords.size() - 1)]
			var enemy_pool: Array[Dictionary] = _get_enemy_pool(maxi(1, day))
			var spec: Dictionary = enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)]
			set_tile_entity(enemy_coord, spec["type"], str(spec["label"]), str(spec["threat"]))
	if not is_new:
		var best: int = 5
		for entry: Dictionary in hostiles:
			var c: Vector2i = entry["coord"] as Vector2i
			if c != player_coord and reachable.has(c) and hex_distance(source, c) < best:
				best = hex_distance(source, c)
				enemy_coord = c
	if enemy_coord == player_coord:
		grid_changed.emit()
		return {}
	noise_alert["enemy"] = enemy_coord
	grid_changed.emit()
	return {"coord": enemy_coord, "entity": get_tile_entity(enemy_coord), "is_new": is_new}


## 적을 플레이어 쪽으로 최단 경로를 따라 steps칸 옮기고 도착한 칸을 반환한다 (소리를 들었으므로 은엄폐를 무시한다).
func approach_player(enemy_coord: Vector2i, steps: int) -> Vector2i:
	var ent: Dictionary = get_hostile_entity_at(enemy_coord)
	if ent.is_empty():
		return enemy_coord
	var distances: Dictionary = _get_walk_distances(player_coord, 99)
	var current: Vector2i = enemy_coord
	for _i: int in range(steps):
		var next: Vector2i = current
		for nb: Vector2i in get_neighbors(current):
			var is_free: bool = nb == player_coord or get_tile_entity(nb).is_empty()
			if is_free and distances.has(nb) and int(distances[nb]) < int(distances.get(next, 9999)):
				next = nb
		if next == current:
			break
		current = next
		if current == player_coord:
			break
	if current != enemy_coord:
		ent["planned_path"] = [] as Array[Vector2i]
		(_tiles[enemy_coord] as Dictionary)["entity"] = {}
		if get_tile_entity(current).is_empty():
			(_tiles[current] as Dictionary)["entity"] = ent
		if noise_alert.get("enemy", null) == enemy_coord:
			noise_alert["enemy"] = current
		grid_changed.emit()
	return current


## from에서 걸어서 갈 수 있는 칸과 걸음 수. 다른 적이 막은 칸은 도착만 가능하고 지나갈 수 없다.
func _get_walk_distances(from: Vector2i, max_steps: int) -> Dictionary:
	var distances: Dictionary = {from: 0}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if int(distances[cur]) >= max_steps or (cur != from and not get_tile_entity(cur).is_empty()):
			continue
		for nb: Vector2i in get_neighbors(cur):
			if has_tile(nb) and is_passable(nb) and not distances.has(nb):
				distances[nb] = int(distances[cur]) + 1
				queue.append(nb)
	return distances


## 일차·소음 기반 동적 적 스폰 (처치 후 맵이 비지 않고 일차 진행에 맞춰 외곽에 새 위협 출현)
func spawn_dynamic_enemies_for_day(day: int, noise_level: int = 0, spawn_seq: int = 0) -> Array[Dictionary]:
	var spawned: Array[Dictionary] = []
	var cur_day: int = maxi(1, day)
	var target_cap: int = get_enemy_cap(cur_day, noise_level)
	var existing_hostiles: Array[Dictionary] = get_hostile_entities()
	var deficit: int = mini(2, maxi(0, target_cap - existing_hostiles.size()))
	if deficit <= 0:
		return spawned

	var primary_candidates: Array[Vector2i] = []
	var fallback_candidates: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if c == player_coord or not is_passable(c):
			continue
		if not get_tile_entity(c).is_empty() or has_tile_campfire(c):
			continue
		var dist: int = hex_distance(player_coord, c)
		if dist >= 2 and dist <= 4:
			primary_candidates.append(c)
		elif dist >= 5 and dist <= 7:
			fallback_candidates.append(c)

	primary_candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	fallback_candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var pool_coords: Array[Vector2i] = primary_candidates if not primary_candidates.is_empty() else fallback_candidates
	if pool_coords.is_empty():
		return spawned

	var enemy_pool: Array[Dictionary] = _get_enemy_pool(cur_day)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(map_seed) ^ (cur_day * 9973) ^ (spawn_seq * 131) ^ (noise_level * 37)

	for i: int in range(deficit):
		if pool_coords.is_empty():
			break
		var pick_c_idx: int = rng.randi_range(0, pool_coords.size() - 1)
		var spawn_coord: Vector2i = pool_coords[pick_c_idx]
		pool_coords.remove_at(pick_c_idx)
		var spec: Dictionary = enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)]
		var etype: StringName = spec["type"] as StringName
		var elabel: String = str(spec["label"])
		var ethreat: String = str(spec["threat"])
		if set_tile_entity(spawn_coord, etype, elabel, ethreat):
			spawned.append({
				"coord": spawn_coord,
				"type": String(etype),
				"label": elabel,
				"threat": ethreat,
			})
	return spawned


## 적대 엔티티가 다음 턴에 실제로 지나갈 경로([출발, 1칸, 2칸])를 반환한다.
## steps <= 0이면 유닛별 실제 이동력을 쓴다. 이동 불가·점유 칸을 만나면 도달 가능한 칸까지만 담는다.
func get_enemy_expected_path(coord: Vector2i, steps: int = -1) -> Array[Vector2i]:
	if get_hostile_entity_at(coord).is_empty():
		return [] as Array[Vector2i]
	return _plan_all_enemy_turn_paths(steps)[coord] as Array[Vector2i]


## 턴 종료 시 처리 순서대로 모든 적의 이동을 미리 계산한다 (앞선 적이 비우거나 차지한 칸까지 반영).
func _plan_all_enemy_turn_paths(steps_override: int = -1) -> Dictionary:
	var snapshot: Array[Dictionary] = get_hostile_entities()
	var occupied: Dictionary = {}
	for entry: Dictionary in snapshot:
		occupied[entry["coord"] as Vector2i] = true
	var paths: Dictionary = {}
	for entry: Dictionary in snapshot:
		var coord: Vector2i = entry["coord"] as Vector2i
		var path: Array[Vector2i] = _plan_enemy_turn_path(coord, entry["entity"] as Dictionary, occupied, steps_override)
		paths[coord] = path
		occupied.erase(coord)
		occupied[path[path.size() - 1]] = true
	return paths


func _plan_enemy_turn_path(coord: Vector2i, ent: Dictionary, occupied: Dictionary, steps_override: int = -1) -> Array[Vector2i]:
	var path: Array[Vector2i] = [coord]
	if coord == player_coord:
		return path
	var ent_type: StringName = StringName(str(ent.get("type", "")))
	var planned: Variant = ent.get("planned_path", [])
	var current: Vector2i = coord
	var step_limit: int = maxi(1, steps_override)
	while path.size() <= step_limit:
		var dest: Vector2i = _pick_enemy_next_step(current, planned, path)
		# 다른 적이 점유한 타일 앞에서 멈춘다(단, 플레이어 타일은 겹침 조우 허용)
		if dest == current or (occupied.has(dest) and dest != player_coord):
			break
		if path.size() == 1 and steps_override <= 0:
			step_limit = get_enemy_steps_for_move(ent_type, coord, dest)
		planned = _advance_planned_path(planned, current, dest)
		path.append(dest)
		current = dest
		if current == player_coord:
			break
	return path


## 다음 1칸을 고른다. 갈 곳이 없으면 현재 칸을 반환한다.
## 플레이어가 숲 은엄폐 타일에 있으면 시야 상실·탐지 차단으로 추격 대신 순찰 경로를 선택한다.
func _pick_enemy_next_step(current: Vector2i, planned: Variant, visited: Array[Vector2i]) -> Vector2i:
	if planned is Array:
		for pt_v: Variant in (planned as Array):
			if pt_v is Vector2i and (pt_v as Vector2i) != current:
				var pt: Vector2i = pt_v as Vector2i
				if hex_distance(current, pt) == 1 and has_tile(pt) and is_passable(pt):
					return pt
				break # 지정 경로가 막히면 버리고 아래 추격/순찰 판단으로 넘어간다
	var best_next: Vector2i = current
	if can_enemy_detect_target(current, player_coord, 3):
		var best_dist: int = 999999
		for nb: Vector2i in get_neighbors(current):
			if visited.has(nb) or not has_tile(nb) or not is_passable(nb):
				continue
			var d: int = hex_distance(nb, player_coord)
			if d < best_dist:
				best_dist = d
				best_next = nb
		return best_next
	# 은엄폐·시야 상실 시 플레이어 위치를 추적하지 않고 결정적 순찰 방향으로 이동
	var start_dir: int = posmod(current.x * 3 + current.y * 5 + map_seed, AXIAL_DIRECTIONS.size())
	for offset: int in range(AXIAL_DIRECTIONS.size()):
		var nb: Vector2i = current + AXIAL_DIRECTIONS[(start_dir + offset) % AXIAL_DIRECTIONS.size()]
		if visited.has(nb) or not has_tile(nb) or not is_passable(nb):
			continue
		if nb == player_coord and is_cover_tile(player_coord):
			continue
		return nb
	return current


## dest로 이동한 뒤 남는 지정 경로. 지정 경로를 벗어났으면 비운다.
func _advance_planned_path(planned: Variant, from_coord: Vector2i, dest: Vector2i) -> Array[Vector2i]:
	var rest: Array[Vector2i] = []
	if planned is Array:
		for pt_v: Variant in (planned as Array):
			if pt_v is Vector2i and (pt_v as Vector2i) != from_coord:
				rest.append(pt_v as Vector2i)
	if rest.is_empty() or rest[0] != dest:
		return [] as Array[Vector2i]
	rest.remove_at(0)
	return rest


func get_all_enemy_expected_paths(visible_only: bool = true, steps: int = -1) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var paths: Dictionary = _plan_all_enemy_turn_paths(steps)
	for coord: Vector2i in paths:
		if visible_only and get_visibility(coord) != VisibilityState.VISIBLE:
			continue
		var ent: Dictionary = get_tile_entity(coord)
		var path: Array[Vector2i] = paths[coord] as Array[Vector2i]
		if path.size() < 2:
			continue
		entries.append({
			"coord": coord,
			"entity": ent,
			"path": path,
			"detects_player": can_enemy_detect_target(coord, player_coord, 3),
		})
	return entries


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


func is_shelter_tile(coord: Vector2i) -> bool:
	return SHELTER_POI_TYPES.has(get_poi_type(coord))


## 플레이어가 서 있는 타일 기준으로 GameState의 거점 플래그를 맞춘다 (진입 시 확보, 이탈 시 해제).
func sync_shelter_state(game_state_override: Node = null) -> bool:
	var sheltered: bool = is_shelter_tile(player_coord)
	var state: Node = _resolve_game_state(game_state_override)
	if state != null and state.has_method("set_has_shelter"):
		state.call("set_has_shelter", sheltered)
	return sheltered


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


## 맵 내 레거시 water(WX) 타일 수를 반환한다 (v0.3.6 RX 단일화 검증용: 기본 생성 맵에서는 0이어야 함).
func count_water_tiles() -> int:
	var count: int = 0
	for key: Variant in _tiles.keys():
		if key is Vector2i and get_terrain(key as Vector2i) == TERRAIN_WATER:
			count += 1
	return count


## 맵 내 강물 타일이 삼각형·ㅁ자 등 닫힌 폐곡선(사이클)을 형성하는지 검사한다.
## 모든 연결 컴포넌트가 트리(간선 수 == 정점 수 - 1)이면 false(폐곡선 없음)를 반환한다.
func has_river_closed_loop() -> bool:
	var visited: Dictionary = {}
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var start_c: Vector2i = key as Vector2i
		if visited.has(start_c) or not is_river_terrain(get_terrain(start_c)):
			continue
		var queue: Array[Vector2i] = [start_c]
		visited[start_c] = true
		var head: int = 0
		var degree_sum: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			for nb: Vector2i in get_neighbors(cur):
				if has_tile(nb) and is_river_terrain(get_terrain(nb)):
					degree_sum += 1
					if not visited.has(nb):
						visited[nb] = true
						queue.append(nb)
		var edge_count: int = degree_sum >> 1
		if edge_count >= queue.size():
			return true
	return false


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
			"event": get_tile_event_info(coord),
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
			"road": {},
			"has_campfire": false,
			"river_mask": 0,
			"road_mask": 0,
			"entity": {},
			"provides_cover": false,
			"cover_label": "",
			"vision_penalty": 0,
			"expected_path": ([] as Array[Vector2i]),
		}

	var terrain: StringName = get_terrain(coord)
	var risk_level: StringName = get_risk_level(coord)
	var block_reason: StringName = get_move_block_reason(coord, game_state_override)
	var visit_count: int = get_visit_count(coord)
	var already_passed: bool = is_already_passed(coord)
	var provides_cover: bool = is_cover_tile(coord)
	var visible_entity: Dictionary = get_tile_entity(coord) if vis == VisibilityState.VISIBLE else {}
	var expected_path: Array[Vector2i] = []
	if vis == VisibilityState.VISIBLE and not visible_entity.is_empty():
		expected_path = get_enemy_expected_path(coord)
	return {
		"valid": true,
		"coord": coord,
		"visibility": vis,
		"visibility_name": get_visibility_name(coord),
		"terrain": terrain,
		"terrain_label": get_terrain_label(coord),
		"terrain_note": str((TERRAIN_TABLE[terrain] as Dictionary).get("note", "")) if TERRAIN_TABLE.has(terrain) else "",
		"risk_level": risk_level,
		"risk_label": str(RISK_LABELS.get(risk_level, "보통")),
		"passable": is_passable(coord),
		"move_cost": get_move_cost(coord),
		"can_move": block_reason == &"",
		"move_block_reason": block_reason,
		"forageable": is_forageable(coord),
		"has_event_hint": has_event_hint(coord) if vis == VisibilityState.VISIBLE else false,
		"event": get_tile_event_info(coord),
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
		"road": get_road_info(coord),
		"has_campfire": has_tile_campfire(coord),
		"river_mask": get_river_connection_mask(coord),
		"road_mask": get_road_connection_mask(coord),
		"entity": visible_entity,
		"provides_cover": provides_cover,
		"cover_label": "은엄폐 (적 시야·탐지 차단)" if provides_cover else "",
		"vision_penalty": get_terrain_vision_penalty(coord),
		"expected_path": expected_path,
	}


## 테스트 및 초기 프로토타입용 결정적 헥스 클러스터 맵을 생성한다.
func generate_demo_map(map_radius: int = 3, seed_value: int = 2026) -> void:
	_tiles.clear()
	_visit_counts.clear()
	noise_alert.clear()
	road_bonus_ready = false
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
				if roll < 0.46:
					terrain = TERRAIN_PLAIN
				elif roll < 0.72:
					terrain = TERRAIN_FOREST
				elif roll < 0.88:
					terrain = TERRAIN_HILL
				else:
					terrain = TERRAIN_MOUNTAIN
			set_tile(coord, terrain, VisibilityState.UNEXPLORED)
			if coord != Vector2i.ZERO and is_passable(coord) and rng.randf() < TILE_EVENT_CHANCE:
				set_tile_event_hint(coord, true)

	# 시작 지점(0, 0)을 평지로 확보하고, WX 제거/RX 단일화된 약 5타일 펼침 강 체인(폐곡선 금지)과 평지 도로를 연결한다.
	set_tile(Vector2i.ZERO, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
	_carve_river_chain(effective_radius, rng)
	_carve_plain_roads(rng)
	_seed_demo_patrol_entities(effective_radius, rng)

	# 시작 지점(0, 0)과 최소 1개 인접 타일은 이동 가능하도록 보장한다.
	set_tile(Vector2i.ZERO, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
	var has_passable_neighbor: bool = false
	for neighbor: Vector2i in get_neighbors(Vector2i.ZERO):
		if has_tile(neighbor) and is_passable(neighbor):
			has_passable_neighbor = true
			break
	if not has_passable_neighbor and has_tile(Vector2i(1, 0)):
		set_tile(Vector2i(1, 0), TERRAIN_PLAIN, VisibilityState.UNEXPLORED)

	for key: Variant in _tiles.keys():
		_apply_terrain_variant(key as Vector2i)

	player_coord = Vector2i.ZERO
	set_visit_count(player_coord, 1)
	update_visibility()
	grid_changed.emit()


## GDD v0.3.6: WX 제거 및 RX 단일화 + 약 5타일 길이의 펼쳐진 강(ㄱ/ㄴ/ㄷ자 허용, ㅁ자/삼각형 등 폐곡선 금지) 생성.
## 모든 신규 강 타일은 기존 체인 타일 중 정확히 1개(현재 끝점)에만 인접하도록 유도 경로(induced simple path) 불변식을 유지한다.
func _count_chain_neighbors(coord: Vector2i, chain_set: Dictionary) -> int:
	var count: int = 0
	for nb: Vector2i in get_neighbors(coord):
		if chain_set.has(nb):
			count += 1
	return count


func _carve_river_chain(effective_radius: int, rng: RandomNumberGenerator) -> void:
	var target_len: int = DEFAULT_RIVER_CHAIN_LENGTH if effective_radius >= 2 else 3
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

	# 시작점 근처(거리 1~2)를 우선 후보로 삼되, 실패 시 전체 후보를 시도해 펼쳐진 5타일 경로를 보장한다.
	var near_candidates: Array[Vector2i] = []
	var far_candidates: Array[Vector2i] = []
	for c: Vector2i in start_candidates:
		if hex_distance(Vector2i.ZERO, c) <= mini(2, effective_radius):
			near_candidates.append(c)
		else:
			far_candidates.append(c)
	var ordered_starts: Array[Vector2i] = []
	if not near_candidates.is_empty():
		var start_offset: int = rng.randi_range(0, near_candidates.size() - 1)
		for idx: int in range(near_candidates.size()):
			ordered_starts.append(near_candidates[(start_offset + idx) % near_candidates.size()])
	for fc: Vector2i in far_candidates:
		ordered_starts.append(fc)

	var best_chain: Array[Vector2i] = []
	for start_coord: Vector2i in ordered_starts:
		var chain: Array[Vector2i] = [start_coord]
		var chain_set: Dictionary = {start_coord: true}
		var current: Vector2i = start_coord
		var prev_dir_idx: int = rng.randi_range(0, AXIAL_DIRECTIONS.size() - 1)

		for _step: int in range(target_len - 1):
			var candidates: Array[Dictionary] = []
			for i: int in range(AXIAL_DIRECTIONS.size()):
				var nb: Vector2i = current + AXIAL_DIRECTIONS[i]
				if nb == Vector2i.ZERO or not has_tile(nb) or chain_set.has(nb):
					continue
				# 폐곡선(삼각형·ㅁ자·덩어리) 완전 차단: 기존 체인 타일 중 현재 끝점 1개에만 인접해야 함
				if _count_chain_neighbors(nb, chain_set) != 1:
					continue
				var turn_diff: int = mini(absi(i - prev_dir_idx), 6 - absi(i - prev_dir_idx))
				# turn_diff 0(직진) 또는 1(120도 완만 굽이 -> ㄱ/ㄴ/ㄷ자)을 우선 선택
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
			chain_set[current] = true
			chain.append(current)

		# 끝단 막힘 시 반대쪽 끝(chain[0])에서도 동일 불변식으로 확장해 목표 길이를 채운다.
		while chain.size() < target_len:
			var head_cur: Vector2i = chain[0]
			var added_head: bool = false
			for i: int in range(AXIAL_DIRECTIONS.size()):
				var nb: Vector2i = head_cur + AXIAL_DIRECTIONS[i]
				if nb == Vector2i.ZERO or not has_tile(nb) or chain_set.has(nb):
					continue
				if _count_chain_neighbors(nb, chain_set) != 1:
					continue
				chain_set[nb] = true
				chain.insert(0, nb)
				added_head = true
				break
			if not added_head:
				break

		if chain.size() > best_chain.size():
			best_chain = chain
		if best_chain.size() >= target_len:
			break

	for c: Vector2i in best_chain:
		set_tile(c, TERRAIN_RIVER, VisibilityState.UNEXPLORED)


## GDD v0.3.6: 데모 맵에 좀비·약탈꾼 순찰 개체를 배치해 예상 이동경로 화살표를 즉시 확인할 수 있게 한다.
func _seed_demo_patrol_entities(effective_radius: int, rng: RandomNumberGenerator) -> void:
	if effective_radius < 2:
		return
	var dist2_tiles: Array[Vector2i] = []
	var dist3_tiles: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if c == Vector2i.ZERO or c == Vector2i(1, 0) or not is_passable(c):
			continue
		var d: int = hex_distance(Vector2i.ZERO, c)
		if d == 2:
			dist2_tiles.append(c)
		elif d >= 3:
			dist3_tiles.append(c)
	if not dist2_tiles.is_empty():
		var z_coord: Vector2i = dist2_tiles[rng.randi_range(0, dist2_tiles.size() - 1)]
		set_tile_entity(z_coord, &"zombie", "좀비", "보통")
	if not dist3_tiles.is_empty():
		var r_coord: Vector2i = dist3_tiles[rng.randi_range(0, dist3_tiles.size() - 1)]
		set_tile_entity(r_coord, &"raider", "약탈꾼", "위험")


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
	var adj_river_coord: Vector2i = Vector2i.ZERO
	var adj_road_count: int = 0
	for nb: Vector2i in get_neighbors(coord):
		if has_tile(nb):
			if is_river_terrain(get_terrain(nb)):
				adj_river_count += 1
				adj_river_coord = nb
			if is_road_tile(nb):
				adj_road_count += 1

	# GDD v0.3.6: WX 제거·RX 단일화. 인접 강물이 정확히 1칸(폐곡선 불가)이고 길이가 5 미만일 때만 강을 연장한다.
	if adj_river_count == 1 and get_river_chain_length_at(adj_river_coord) < DEFAULT_RIVER_CHAIN_LENGTH and roll < 0.35:
		terrain = TERRAIN_RIVER
	elif roll < 0.46:
		terrain = TERRAIN_PLAIN
	elif roll < 0.72:
		terrain = TERRAIN_FOREST
	elif roll < 0.88:
		terrain = TERRAIN_HILL
	else:
		terrain = TERRAIN_MOUNTAIN

	set_tile(coord, terrain, VisibilityState.UNEXPLORED)
	if terrain == TERRAIN_PLAIN and adj_road_count >= 1 and rng.randf() < 0.55:
		set_tile_road(coord, true)
	if is_passable(coord):
		var event_bonus: float = float(ForagingSystem.get_day_scaling(_get_current_day()).get("event_chance_bonus", 0.0))
		if rng.randf() < TILE_EVENT_CHANCE + event_bonus:
			set_tile_event_hint(coord, true)
		var poi_roll: float = rng.randf()
		if poi_roll < 0.08:
			set_tile_poi(coord, POI_HOUSE)
		elif poi_roll < 0.14:
			set_tile_poi(coord, POI_TENT)
		elif poi_roll < 0.17:
			set_tile_poi(coord, POI_SUPPLY_POST)
	_apply_terrain_variant(coord)


func export_tile_progress() -> Dictionary:
	var tiles_payload: Dictionary = {}
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var coord: Vector2i = key as Vector2i
		var tile: Dictionary = _tiles[coord] as Dictionary
		var coord_key: String = "%d,%d" % [coord.x, coord.y]
		var ent_export: Dictionary = get_tile_entity(coord)
		if ent_export.has("planned_path") and ent_export["planned_path"] is Array:
			var serialized_path: Array = []
			for pt_v: Variant in (ent_export["planned_path"] as Array):
				if pt_v is Vector2i:
					var pv: Vector2i = pt_v as Vector2i
					serialized_path.append([pv.x, pv.y])
			ent_export["planned_path"] = serialized_path
		tiles_payload[coord_key] = {
			"terrain": String(tile.get("terrain", TERRAIN_PLAIN)),
			"visibility": int(tile.get("visibility", VisibilityState.UNEXPLORED)),
			"visit_count": get_visit_count(coord),
			"poi_type": String(tile.get("poi_type", POI_NONE)),
			"drop_count": int(tile.get("drop_count", -1)),
			"depleted": bool(tile.get("depleted", false)),
			"has_event_hint": has_event_hint(coord),
			"event_id": String(tile.get("event_id", &"")),
			"event_consumed": bool(tile.get("event_consumed", false)),
			"event_threat": String(tile.get("event_threat", &"")),
			"has_road": bool(tile.get("has_road", false)),
			"has_campfire": bool(tile.get("has_campfire", false)),
			"entity": ent_export,
		}
	return {
		"map_seed": map_seed,
		"player_coord": [player_coord.x, player_coord.y],
		"road_bonus_ready": road_bonus_ready,
		"tiles": tiles_payload,
	}


## 구버전 세이브(event_id 없음)는 has_event_hint만 있으므로 시드로 이벤트를 배정한다.
## 단, 이미 밟은 타일은 이벤트 기회가 지난 것으로 보고 마커를 지운다.
func _import_tile_event(coord: Vector2i, t_dict: Dictionary) -> void:
	var has_hint: bool = bool(t_dict.get("has_event_hint", false))
	if t_dict.has("event_id"):
		var saved_id: StringName = StringName(str(t_dict.get("event_id", "")))
		if saved_id.is_empty():
			return
		if set_tile_event(coord, saved_id, StringName(str(t_dict.get("event_threat", ""))), bool(t_dict.get("event_consumed", false))):
			return
	elif get_visit_count(coord) > 0:
		return
	if has_hint:
		set_tile_event_hint(coord, true)


func import_tile_progress(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	noise_alert.clear()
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
			_import_tile_event(coord, t_dict)
			if bool(t_dict.get("has_road", false)):
				set_tile_road(coord, true)
			if bool(t_dict.get("has_campfire", false)):
				set_tile_campfire(coord, true)
			var ent_v: Variant = t_dict.get("entity", null)
			if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
				var ed: Dictionary = ent_v as Dictionary
				var raw_path: Array = ed.get("planned_path", []) as Array if ed.get("planned_path", null) is Array else []
				set_tile_entity(
					coord,
					StringName(str(ed.get("type", ""))),
					str(ed.get("label", "")),
					str(ed.get("threat", "")),
					raw_path
				)

	var p_variant: Variant = data.get("player_coord", null)
	if p_variant is Array and (p_variant as Array).size() >= 2:
		var loaded_coord: Vector2i = Vector2i(int((p_variant as Array)[0]), int((p_variant as Array)[1]))
		if has_tile(loaded_coord):
			player_coord = loaded_coord
	road_bonus_ready = bool(data.get("road_bonus_ready", false)) # 구버전 세이브는 보너스 없음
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
	var effective_radius: int = get_effective_vision_radius(origin, radius)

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
	if coord != player_coord:
		road_bonus_ready = false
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

	last_move_used_road_bonus = cost == 0
	road_bonus_ready = cost > 0 and is_road_step(player_coord, target_coord)
	last_player_coord = player_coord
	player_coord = target_coord
	increment_visit_count(player_coord)
	if dynamic_expansion_enabled:
		expand_around(player_coord, maxi(vision_radius, get_effective_vision_radius()) + 1)
	update_visibility()
	sync_shelter_state(state)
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
