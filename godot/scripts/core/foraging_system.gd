class_name ForagingSystem
extends RefCounted
## 헥스 타일 채집(Foraging) 코어 로직 모듈.
##
## 설계 원칙:
## - 렌더링/UI와 분리된 순수 로직(godot/scripts/core/)으로 HexGrid와 GameState를 연결한다.
## - 타일 지형별 채집 가능 여부, AP 비용, 가중치 드롭 테이블, 소음 누적 placeholder를 관리한다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.
## - 세부 드롭 확률·아이템 마스터 데이터·소음 추적자 전진 로직은 추후 data/items.json, data/tiles.json 및
##   전용 추적자 모듈로 분리할 수 있도록 placeholder로 유지한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal forage_succeeded(
	coord: Vector2i,
	terrain: StringName,
	card: Dictionary,
	ap_cost: int,
	noise_added: int
)
signal forage_rejected(coord: Vector2i, reason: StringName)
signal noise_accumulated(delta: int, total_noise: int, source_coord: Vector2i)
signal noise_changed(current_noise: int, threshold: int)
signal noise_reset(previous_noise: int)
signal encounter_triggered(coord: Vector2i, total_noise: int, threshold: int)

const NOISE_ENCOUNTER_THRESHOLD: int = 4
const DEFAULT_NOISE_ENCOUNTER_THRESHOLD: int = NOISE_ENCOUNTER_THRESHOLD

# ==============================================================================
# 타일 타입별 채집 규칙 및 드롭 테이블 (MVP placeholder)
# ==============================================================================
# NOTE(placeholder):
# - 추후 data/tiles.json 및 data/items.json 단일 스키마 도입 시 외부 데이터로 치환한다.
# - GDD [T-02] 확정 규칙에 따라 정지 상태 채집 시 40장 초과 적재(allow_overflow = true)를 기본 허용한다.
# - mountain(동굴/주택 POI: GDD [M-04]) 및 water(인접 강/호수 취수·낚시: GDD [M-05])는
#   통행 불가 타일이므로 현재 채집 불가로 두고 추후 별도 상호작용 규칙에서 확장한다.
const FORAGE_TABLE: Dictionary = {
	&"plain": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 1,
		"drops": [
			{"id": "branch", "weight": 40, "tags": ["재료"]},
			{"id": "wild_herb", "weight": 30, "tags": ["식량", "의약품"]},
			{"id": "scrap_cloth", "weight": 20, "tags": ["재료"]},
			{"id": "canned_food", "weight": 10, "tags": ["식량", "일회용"]},
		],
	},
	&"forest": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 2,
		"drops": [
			{"id": "branch", "weight": 35, "tags": ["재료"]},
			{"id": "wild_berry", "weight": 30, "tags": ["식량", "일회용"]},
			{"id": "rope", "weight": 20, "tags": ["재료"]},
			{"id": "wood_log", "weight": 15, "tags": ["재료"]},
		],
	},
	&"hill": {
		"forageable": true,
		"ap_cost": 2,
		"noise": 2,
		"drops": [
			{"id": "stone", "weight": 35, "tags": ["재료"]},
			{"id": "flint", "weight": 25, "tags": ["재료"]},
			{"id": "branch", "weight": 25, "tags": ["재료"]},
			{"id": "bandage", "weight": 15, "tags": ["의약품", "일회용"]},
		],
	},
	&"mountain": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
	&"water": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
}

# ==============================================================================
# 상태 필드
# ==============================================================================
var _hex_grid: HexGrid = null
var _game_state: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# TODO(GDD [T-03] 소음 추적자 placeholder):
# - 소음 임계치 도달 시 encounter_triggered 시그널을 발행해 최소 전투 인카운터를 트리거한다.
# - 추후 추적자 유닛의 주기적 1헥스 전진 및 3헥스 이상 이탈 해제는 전용 모듈에서 확장한다.
var accumulated_noise: int = 0
var noise_encounter_threshold: int = NOISE_ENCOUNTER_THRESHOLD


func _init(hex_grid: HexGrid = null, game_state: Node = null, rng_seed: int = -1) -> void:
	_hex_grid = hex_grid
	_game_state = game_state
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()


# ==============================================================================
# 의존성 설정 및 안전 조회
# ==============================================================================
func set_hex_grid(hex_grid: HexGrid) -> void:
	_hex_grid = hex_grid


func get_hex_grid() -> HexGrid:
	return _hex_grid


func set_game_state(game_state: Node) -> void:
	_game_state = game_state


func get_game_state() -> Node:
	return _resolve_game_state(null)


func set_seed(rng_seed: int) -> void:
	_rng.seed = rng_seed


func _resolve_game_state(override_state: Node) -> Node:
	if override_state != null and is_instance_valid(override_state):
		return override_state
	if _game_state != null and is_instance_valid(_game_state):
		return _game_state
	if _hex_grid != null:
		var grid_state: Node = _hex_grid.get_game_state()
		if grid_state != null and is_instance_valid(grid_state):
			return grid_state
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree: SceneTree = main_loop as SceneTree
		if tree.root != null:
			return tree.root.get_node_or_null("GameState")
	return null


# ==============================================================================
# 드롭 테이블 및 비용 조회
# ==============================================================================
func get_forage_config(terrain: StringName) -> Dictionary:
	if not FORAGE_TABLE.has(terrain):
		return {}
	return (FORAGE_TABLE[terrain] as Dictionary).duplicate(true)


func is_terrain_forageable(terrain: StringName) -> bool:
	if not FORAGE_TABLE.has(terrain):
		return false
	var config: Dictionary = FORAGE_TABLE[terrain] as Dictionary
	if not bool(config.get("forageable", false)):
		return false
	var drops: Variant = config.get("drops", [])
	return (drops is Array) and not (drops as Array).is_empty()


func get_forage_cost(coord: Vector2i) -> int:
	if _hex_grid == null or not _hex_grid.has_tile(coord):
		return -1
	var terrain: StringName = _hex_grid.get_terrain(coord)
	if not FORAGE_TABLE.has(terrain):
		return -1
	return int((FORAGE_TABLE[terrain] as Dictionary).get("ap_cost", -1))


func get_forage_noise(terrain: StringName) -> int:
	if not FORAGE_TABLE.has(terrain):
		return 0
	return maxi(0, int((FORAGE_TABLE[terrain] as Dictionary).get("noise", 0)))


func get_drop_table(terrain: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FORAGE_TABLE.has(terrain):
		return result
	var drops_variant: Variant = (FORAGE_TABLE[terrain] as Dictionary).get("drops", [])
	if not (drops_variant is Array):
		return result
	for entry: Variant in (drops_variant as Array):
		if entry is Dictionary:
			result.append((entry as Dictionary).duplicate(true))
	return result


# ==============================================================================
# 채집 가능 여부 검사 및 실행
# ==============================================================================
func get_forage_block_reason(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null
) -> StringName:
	if _hex_grid == null:
		return &"missing_hex_grid"
	if not _hex_grid.has_tile(coord):
		return &"out_of_bounds"
	if require_player_on_tile and coord != _hex_grid.player_coord:
		return &"not_on_tile"

	var terrain: StringName = _hex_grid.get_terrain(coord)
	if not is_terrain_forageable(terrain):
		return &"not_forageable"

	var ap_cost: int = get_forage_cost(coord)
	if ap_cost < 0:
		return &"not_forageable"

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if not state.has_method("consume_ap") or not state.has_method("add_card"):
		return &"invalid_game_state"
	if not allow_overflow and state.has_method("has_card_capacity"):
		if not bool(state.call("has_card_capacity", 1)):
			return &"inventory_full"
	if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", ap_cost)):
		return &"insufficient_ap"

	return &""


func can_forage_at(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null
) -> bool:
	return get_forage_block_reason(
		coord,
		allow_overflow,
		require_player_on_tile,
		game_state_override
	) == &""


func forage_current_tile(
	allow_overflow: bool = true,
	game_state_override: Node = null
) -> Dictionary:
	if _hex_grid == null:
		forage_rejected.emit(Vector2i.ZERO, &"missing_hex_grid")
		return _make_result(false, &"missing_hex_grid", Vector2i.ZERO, &"", -1, {}, 0)
	return forage_at(_hex_grid.player_coord, allow_overflow, true, game_state_override)


func forage_at(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null
) -> Dictionary:
	var terrain: StringName = _hex_grid.get_terrain(coord) if (_hex_grid != null and _hex_grid.has_tile(coord)) else &""
	var ap_cost: int = get_forage_cost(coord)

	var block_reason: StringName = get_forage_block_reason(
		coord,
		allow_overflow,
		require_player_on_tile,
		game_state_override
	)
	if not block_reason.is_empty():
		if block_reason == &"missing_game_state":
			push_warning("ForagingSystem.forage_at: GameState를 찾을 수 없어 채집을 중단합니다.")
		elif block_reason == &"invalid_game_state":
			push_warning("ForagingSystem.forage_at: GameState에 필수 메서드(consume_ap/add_card)가 없습니다.")
		forage_rejected.emit(coord, block_reason)
		return _make_result(false, block_reason, coord, terrain, ap_cost, {}, 0)

	var state: Node = _resolve_game_state(game_state_override)
	var rolled_card: Dictionary = _roll_drop_card(terrain)
	if rolled_card.is_empty():
		forage_rejected.emit(coord, &"empty_drop_table")
		return _make_result(false, &"empty_drop_table", coord, terrain, ap_cost, {}, 0)

	if not bool(state.call("consume_ap", ap_cost)):
		forage_rejected.emit(coord, &"insufficient_ap")
		return _make_result(false, &"insufficient_ap", coord, terrain, ap_cost, {}, 0)

	if not bool(state.call("add_card", rolled_card, allow_overflow)):
		if ap_cost > 0 and state.has_method("restore_ap"):
			state.call("restore_ap", ap_cost)
		forage_rejected.emit(coord, &"add_card_failed")
		return _make_result(false, &"add_card_failed", coord, terrain, ap_cost, {}, 0)

	var noise_gain: int = get_forage_noise(terrain)
	var triggered_encounter: bool = (
		noise_gain > 0
		and noise_encounter_threshold > 0
		and (accumulated_noise + noise_gain) >= noise_encounter_threshold
	)
	if noise_gain > 0:
		add_noise(noise_gain, coord)

	forage_succeeded.emit(coord, terrain, rolled_card.duplicate(true), ap_cost, noise_gain)
	var result: Dictionary = _make_result(true, &"", coord, terrain, ap_cost, rolled_card, noise_gain)
	result["encounter_triggered"] = triggered_encounter
	return result


func _roll_drop_card(terrain: StringName) -> Dictionary:
	var table: Array[Dictionary] = get_drop_table(terrain)
	if table.is_empty():
		return {}

	var total_weight: int = 0
	for entry: Dictionary in table:
		total_weight += maxi(0, int(entry.get("weight", 0)))
	if total_weight <= 0:
		return {}

	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	var chosen: Dictionary = table[0]
	for entry: Dictionary in table:
		cursor += maxi(0, int(entry.get("weight", 0)))
		if roll <= cursor:
			chosen = entry
			break

	var card: Dictionary = {
		"id": str(chosen.get("id", "")),
		"tags": (chosen.get("tags", []) as Array).duplicate(),
		"source_terrain": String(terrain),
	}
	if chosen.has("durability"):
		card["durability"] = maxi(0, int(chosen.get("durability", 0)))
	return card


func _make_result(
	ok: bool,
	reason: StringName,
	coord: Vector2i,
	terrain: StringName,
	ap_cost: int,
	card: Dictionary,
	noise_added: int
) -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
		"coord": coord,
		"terrain": terrain,
		"ap_cost": ap_cost,
		"card": card.duplicate(true),
		"noise_added": noise_added,
		"total_noise": accumulated_noise,
		"noise_threshold": noise_encounter_threshold,
		"encounter_triggered": false,
	}


# ==============================================================================
# 소음 누적 및 임계치 인카운터 트리거 (향후 추적자 모듈 확장 지점)
# ==============================================================================
func get_accumulated_noise() -> int:
	return accumulated_noise


## 소음 인카운터 임계치를 설정한다. 0 이하를 전달하면 인카운터 트리거를 비활성화(0)한다.
func set_noise_encounter_threshold(threshold: int) -> void:
	noise_encounter_threshold = maxi(0, threshold)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


func is_noise_threshold_reached() -> bool:
	return noise_encounter_threshold > 0 and accumulated_noise >= noise_encounter_threshold


func is_noise_at_or_above(threshold: int) -> bool:
	return threshold > 0 and accumulated_noise >= threshold


func add_noise(delta: int, source_coord: Vector2i = Vector2i.ZERO) -> int:
	if delta <= 0:
		return accumulated_noise
	accumulated_noise += delta
	noise_accumulated.emit(delta, accumulated_noise, source_coord)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)
	if is_noise_threshold_reached():
		encounter_triggered.emit(source_coord, accumulated_noise, noise_encounter_threshold)
	return accumulated_noise


func decay_noise(amount: int) -> int:
	if amount <= 0 or accumulated_noise <= 0:
		return accumulated_noise
	accumulated_noise = maxi(0, accumulated_noise - amount)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)
	return accumulated_noise


func reset_noise() -> void:
	if accumulated_noise == 0:
		return
	var previous: int = accumulated_noise
	accumulated_noise = 0
	noise_reset.emit(previous)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


## 전투 종료 결과에 따라 누적 소음을 정리한다 (승리/패배 시 리셋, 도주 시 절반 감쇠).
func resolve_noise_after_combat(outcome: StringName) -> int:
	if outcome == &"fled":
		var decay_amount: int = maxi(1, noise_encounter_threshold >> 1)
		return decay_noise(decay_amount)
	reset_noise()
	return accumulated_noise
