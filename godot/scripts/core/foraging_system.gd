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
signal card_used(card: Dictionary, effect: Dictionary)
signal map_event_triggered(event_result: Dictionary)

const NOISE_ENCOUNTER_THRESHOLD: int = 6
const DEFAULT_NOISE_ENCOUNTER_THRESHOLD: int = NOISE_ENCOUNTER_THRESHOLD
const FLEE_NOISE_DECAY_MIN: int = 2
const DEFAULT_MAP_EVENT_CHANCE: float = 0.25

# 카드/아이템 최소 효과 메타 (기존 card Dictionary 구조와 하위 호환 유지)
const ITEM_EFFECTS: Dictionary = {
	"canned_food": {
		"kind": &"consumable",
		"label": "통조림",
		"delta": {"hp": 4, "stress": -2, "hunger": 22, "thirst": 4},
	},
	"wild_berry": {
		"kind": &"consumable",
		"label": "산딸기",
		"delta": {"hp": 0, "stress": -1, "hunger": 10, "thirst": 8},
	},
	"wild_herb": {
		"kind": &"medicine",
		"label": "야생 약초",
		"delta": {"hp": 8, "stress": -4, "hunger": 2, "thirst": 0},
	},
	"bandage": {
		"kind": &"medicine",
		"label": "붕대",
		"delta": {"hp": 18, "stress": -3, "hunger": 0, "thirst": 0},
	},
	"water_bottle": {
		"kind": &"consumable",
		"label": "생수병",
		"delta": {"hp": 0, "stress": -2, "hunger": 0, "thirst": 25},
	},
	"chocolate": {
		"kind": &"luxury",
		"label": "초콜릿",
		"delta": {"hp": 0, "stress": -15, "hunger": 8, "thirst": -2},
	},
	"radio_clue": {
		"kind": &"clue",
		"label": "무전 단서",
		"delta": {"hp": 0, "stress": -8, "hunger": 0, "thirst": 0},
	},
}

# 이동/채집 훅에서 발동 가능한 최소 맵 이벤트 3종
const MAP_EVENTS: Dictionary = {
	&"supply_cache": {
		"id": &"supply_cache",
		"title": "보급품 캐시",
		"weight": 40,
		"reward_pool": ["canned_food", "water_bottle", "chocolate"],
	},
	&"noise_trap": {
		"id": &"noise_trap",
		"title": "소음 함정",
		"weight": 35,
		"noise": 2,
		"stress_delta": 4,
	},
	&"radio_clue": {
		"id": &"radio_clue",
		"title": "무전 단서",
		"weight": 25,
		"stress_delta": -6,
		"reward_card_id": "radio_clue",
	},
}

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
		"noise": 2,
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
		"noise": 3,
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
		"noise": 3,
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

	var card_id: String = str(chosen.get("id", ""))
	var card: Dictionary = {
		"id": card_id,
		"tags": (chosen.get("tags", []) as Array).duplicate(),
		"source_terrain": String(terrain),
	}
	if chosen.has("durability"):
		card["durability"] = maxi(0, int(chosen.get("durability", 0)))
	var effect_meta: Dictionary = get_item_effect_by_id(card_id)
	if not effect_meta.is_empty():
		card["effect"] = effect_meta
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


## 전투 종료 결과에 따라 누적 소음을 정리한다 (승리/패배 시 0 리셋, 도주 시 임계치 절반 감쇠).
func resolve_noise_after_combat(outcome: StringName) -> int:
	if outcome == &"fled":
		var half_threshold: int = noise_encounter_threshold >> 1
		var decay_amount: int = maxi(FLEE_NOISE_DECAY_MIN, half_threshold) if noise_encounter_threshold > 0 else 1
		return decay_noise(decay_amount)
	reset_noise()
	return accumulated_noise


# ==============================================================================
# 카드/아이템 효과 조회 및 사용
# ==============================================================================
static func get_item_effect_by_id(card_id: String) -> Dictionary:
	var normalized: String = card_id.strip_edges().to_lower()
	if normalized.is_empty():
		return {}
	if ITEM_EFFECTS.has(normalized):
		return (ITEM_EFFECTS[normalized] as Dictionary).duplicate(true)
	for base_key: Variant in ITEM_EFFECTS.keys():
		var key_str: String = str(base_key)
		if normalized.begins_with(key_str + "_"):
			return (ITEM_EFFECTS[key_str] as Dictionary).duplicate(true)
	return {}


static func get_card_effect(card: Dictionary) -> Dictionary:
	if card.is_empty():
		return {}
	var embedded: Variant = card.get("effect", null)
	if embedded is Dictionary and (embedded as Dictionary).has("delta"):
		return (embedded as Dictionary).duplicate(true)
	return get_item_effect_by_id(str(card.get("id", "")))


static func is_card_usable(card: Dictionary) -> bool:
	return not get_card_effect(card).is_empty()


func find_first_usable_card_index(game_state_override: Node = null) -> int:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or not state.has_method("get_cards"):
		return -1
	var cards_variant: Variant = state.call("get_cards")
	if not (cards_variant is Array):
		return -1
	var cards: Array = cards_variant as Array
	for i: int in range(cards.size()):
		if cards[i] is Dictionary and is_card_usable(cards[i] as Dictionary):
			return i
	return -1


func use_first_usable_card(game_state_override: Node = null) -> Dictionary:
	var idx: int = find_first_usable_card_index(game_state_override)
	if idx < 0:
		return {"ok": false, "reason": &"no_usable_card", "card": {}, "effect": {}}
	return use_card_at(idx, game_state_override)


func use_card_at(index: int, game_state_override: Node = null) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "card": {}, "effect": {}}
	if not state.has_method("get_cards") or not state.has_method("remove_card_at") or not state.has_method("apply_vital_deltas"):
		return {"ok": false, "reason": &"invalid_game_state", "card": {}, "effect": {}}

	var cards_variant: Variant = state.call("get_cards")
	if not (cards_variant is Array):
		return {"ok": false, "reason": &"invalid_cards", "card": {}, "effect": {}}
	var cards: Array = cards_variant as Array
	if index < 0 or index >= cards.size() or not (cards[index] is Dictionary):
		return {"ok": false, "reason": &"invalid_index", "card": {}, "effect": {}}

	var target_card: Dictionary = (cards[index] as Dictionary).duplicate(true)
	var effect: Dictionary = get_card_effect(target_card)
	if effect.is_empty():
		return {"ok": false, "reason": &"not_usable", "card": target_card, "effect": {}}

	var delta: Dictionary = effect.get("delta", {}) as Dictionary
	state.call(
		"apply_vital_deltas",
		int(delta.get("hp", 0)),
		int(delta.get("stress", 0)),
		int(delta.get("hunger", 0)),
		int(delta.get("thirst", 0))
	)
	state.call("remove_card_at", index)

	card_used.emit(target_card.duplicate(true), effect.duplicate(true))
	return {
		"ok": true,
		"reason": &"",
		"card": target_card,
		"effect": effect,
	}


# ==============================================================================
# 최소 맵 이벤트 훅 (보급품 캐시 / 소음 함정 / 무전 단서)
# ==============================================================================
static func get_map_event_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in MAP_EVENTS.keys():
		ids.append(StringName(key))
	return ids


## 이동/채집 후 확률 또는 강제 ID로 맵 이벤트를 1회 발동한다.
func try_trigger_map_event(
	coord: Vector2i,
	trigger_source: StringName = &"move",
	forced_event_id: StringName = &"",
	game_state_override: Node = null,
	chance: float = DEFAULT_MAP_EVENT_CHANCE
) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"triggered": false, "reason": &"missing_game_state", "event_id": &""}

	var chosen_id: StringName = forced_event_id
	if chosen_id.is_empty():
		var clamped_chance: float = clampf(chance, 0.0, 1.0)
		if clamped_chance <= 0.0 or _rng.randf() > clamped_chance:
			return {"triggered": false, "reason": &"not_rolled", "event_id": &""}
		chosen_id = _roll_map_event_id()

	if not MAP_EVENTS.has(chosen_id):
		return {"triggered": false, "reason": &"unknown_event", "event_id": chosen_id}

	var def: Dictionary = MAP_EVENTS[chosen_id] as Dictionary
	var title: String = str(def.get("title", String(chosen_id)))
	var added_card: Dictionary = {}
	var noise_added: int = 0
	var stress_delta: int = 0
	var triggered_encounter: bool = false

	match chosen_id:
		&"supply_cache":
			var pool: Array = def.get("reward_pool", ["canned_food"]) as Array
			var pick_id: String = str(pool[_rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else "canned_food"
			added_card = _build_item_card(pick_id, ["식량", "일회용"])
			if state.has_method("add_card"):
				state.call("add_card", added_card, true)
		&"noise_trap":
			noise_added = maxi(0, int(def.get("noise", 2)))
			stress_delta = int(def.get("stress_delta", 4))
			if stress_delta != 0 and state.has_method("apply_vital_deltas"):
				state.call("apply_vital_deltas", 0, stress_delta, 0, 0)
			if noise_added > 0:
				triggered_encounter = noise_encounter_threshold > 0 and (accumulated_noise + noise_added) >= noise_encounter_threshold
				add_noise(noise_added, coord)
		&"radio_clue":
			stress_delta = int(def.get("stress_delta", -6))
			if stress_delta != 0 and state.has_method("apply_vital_deltas"):
				state.call("apply_vital_deltas", 0, stress_delta, 0, 0)
			var clue_id: String = str(def.get("reward_card_id", "radio_clue"))
			added_card = _build_item_card(clue_id, ["단서", "일회용"])
			if state.has_method("add_card"):
				state.call("add_card", added_card, true)
		_:
			pass

	var event_result: Dictionary = {
		"triggered": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": chosen_id,
		"title": title,
		"added_card": added_card,
		"noise_added": noise_added,
		"stress_delta": stress_delta,
		"encounter_triggered": triggered_encounter,
	}
	map_event_triggered.emit(event_result.duplicate(true))
	return event_result


func _roll_map_event_id() -> StringName:
	var total_weight: int = 0
	for key: Variant in MAP_EVENTS.keys():
		total_weight += maxi(0, int((MAP_EVENTS[key] as Dictionary).get("weight", 0)))
	if total_weight <= 0:
		return &"supply_cache"

	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	for key: Variant in MAP_EVENTS.keys():
		cursor += maxi(0, int((MAP_EVENTS[key] as Dictionary).get("weight", 0)))
		if roll <= cursor:
			return StringName(key)
	return &"supply_cache"


func _build_item_card(card_id: String, tags: Array) -> Dictionary:
	var card: Dictionary = {
		"id": card_id,
		"tags": tags.duplicate(),
	}
	var effect_meta: Dictionary = get_item_effect_by_id(card_id)
	if not effect_meta.is_empty():
		card["effect"] = effect_meta
	return card
