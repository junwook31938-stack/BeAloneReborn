class_name DiceCombat
extends RefCounted
## BeAloneReborn 미니 턴제 주사위 전투(코어 로직 전용) 세션.
##
## 설계 원칙:
## - UI/렌더링과 분리된 순수 코어 모듈(godot/scripts/core/)로 1회 전투 세션을 관리한다.
## - GDD [B-01]~[B-04] 및 [Q-05] 기준으로 공격(맨손/무기)·방어·도주 선택지와 적 다음 행동 예고를 제공한다.
## - 세부 전투 밸런스(스탯 계수·주사위 면수·스트레스/허기/갈증 델타)는 MVP placeholder로 유지한다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal turn_resolved(turn_report: Dictionary)
signal combat_ended(result: Dictionary)
signal result_applied(summary: Dictionary)

# ==============================================================================
# 상수
# ==============================================================================
const ACTION_UNARMED: StringName = &"unarmed_attack"
const ACTION_WEAPON: StringName = &"weapon_attack"
const ACTION_DEFEND: StringName = &"defend"
const ACTION_FLEE: StringName = &"flee"

const INTENT_STRIKE: StringName = &"strike"
const INTENT_HEAVY_STRIKE: StringName = &"heavy_strike"
const INTENT_BITE: StringName = &"bite"
const INTENT_GUARD: StringName = &"guard"

const OUTCOME_ONGOING: StringName = &"ongoing"
const OUTCOME_VICTORY: StringName = &"victory"
const OUTCOME_FLED: StringName = &"fled"
const OUTCOME_DEFEAT: StringName = &"defeat"

const THREAT_LOW: StringName = &"low"
const THREAT_MEDIUM: StringName = &"medium"
const THREAT_HIGH: StringName = &"high"

const THREAT_LABELS: Dictionary = {
	THREAT_LOW: "낮음",
	THREAT_MEDIUM: "보통",
	THREAT_HIGH: "높음",
}

const DEFAULT_DIE_SIDES: int = 6

# GDD [STAT-03]: 독립 판정 프리셋 (문 강제 개방 / 장치 해제 / 정밀 조사 / 응급 처치 / 공황 저항)
const CHECK_PRESETS: Dictionary = {
	&"force_door": {
		"label": "문 강제 개방",
		"stat": "strength",
		"stat_label": "근력",
		"dc": 7,
		"tool_ids": ["crowbar", "axe", "spear", "knife", "scrap_knife"],
		"item_ids": ["rope", "wood_log"],
	},
	&"disarm_device": {
		"label": "장치 해제",
		"stat": "finesse",
		"stat_label": "손재주",
		"dc": 7,
		"tool_ids": ["lockpick", "multitool", "knife", "scrap_knife"],
		"item_ids": ["cloth", "flint"],
	},
	&"search_clues": {
		"label": "정밀 조사",
		"stat": "investigation",
		"stat_label": "조사",
		"dc": 6,
		"tool_ids": ["torch", "flashlight"],
		"item_ids": ["radio_clue"],
	},
	&"first_aid": {
		"label": "응급 처치",
		"stat": "medicine",
		"stat_label": "의술",
		"dc": 6,
		"tool_ids": ["medkit", "bandage"],
		"item_ids": ["wild_herb", "water_bottle"],
	},
	&"resist_panic": {
		"label": "공황 저항",
		"stat": "willpower",
		"stat_label": "의지",
		"dc": 7,
		"tool_ids": ["radio_clue"],
		"item_ids": ["chocolate"],
	},
}

# NOTE(placeholder): 세부 전투 공식/밸런스 확정 후 data/ 테이블로 분리한다. (GDD [B-03])
const DEFAULT_PLAYER_STATS: Dictionary = {
	"hp": 100,
	"max_hp": 100,
	"attack": 3,
	"defense": 1,
	"agility": 2,
	"weapon_bonus": 0,
}

const ENEMY_PRESETS: Dictionary = {
	&"zombie": {
		"id": "zombie",
		"name": "좀비",
		"threat_level": THREAT_LOW,
		"hp": 14,
		"max_hp": 14,
		"attack": 3,
		"defense": 1,
		"agility": 1,
		"flee_modifier": 0,
		"stress_on_hit": 6,
		"reward_cards": [
			{"id": "cloth", "tags": ["재료"]},
		],
	},
	&"raider": {
		"id": "raider",
		"name": "약탈자",
		"threat_level": THREAT_MEDIUM,
		"hp": 18,
		"max_hp": 18,
		"attack": 4,
		"defense": 2,
		"agility": 3,
		"flee_modifier": 0,
		"stress_on_hit": 8,
		"reward_cards": [
			{
				"id": "canned_food",
				"tags": ["식량", "일회용"],
				"effect": {
					"kind": &"consumable",
					"label": "통조림",
					"delta": {"hp": 4, "stress": -2, "hunger": 22, "thirst": 4},
				},
			},
			{
				"id": "bandage",
				"tags": ["의약품", "일회용"],
				"effect": {
					"kind": &"medicine",
					"label": "붕대",
					"delta": {"hp": 18, "stress": -3, "hunger": 0, "thirst": 0},
				},
			},
		],
	},
	&"feral_dog": {
		"id": "feral_dog",
		"name": "야생 들개",
		"threat_level": THREAT_LOW,
		"hp": 12,
		"max_hp": 12,
		"attack": 3,
		"defense": 0,
		"agility": 4,
		"flee_modifier": -1,
		"stress_on_hit": 5,
		"reward_cards": [
			{
				"id": "wild_herb",
				"tags": ["식량", "의약품"],
				"effect": {
					"kind": &"medicine",
					"label": "야생 약초",
					"delta": {"hp": 8, "stress": -4, "hunger": 2, "thirst": 0},
				},
			},
		],
	},
	&"infected_brute": {
		"id": "infected_brute",
		"name": "감염된 거구",
		"threat_level": THREAT_HIGH,
		"hp": 24,
		"max_hp": 24,
		"attack": 5,
		"defense": 2,
		"agility": 1,
		"flee_modifier": 2,
		"stress_on_hit": 10,
		"reward_cards": [
			{
				"id": "chocolate",
				"tags": ["식량", "일회용"],
				"effect": {
					"kind": &"luxury",
					"label": "초콜릿",
					"delta": {"hp": 0, "stress": -15, "hunger": 8, "thirst": -2},
				},
			},
			{
				"id": "bandage",
				"tags": ["의약품", "일회용"],
				"effect": {
					"kind": &"medicine",
					"label": "붕대",
					"delta": {"hp": 18, "stress": -3, "hunger": 0, "thirst": 0},
				},
			},
		],
	},
	&"scavenger": {
		"id": "scavenger",
		"name": "방랑 약탈꾼",
		"threat_level": THREAT_MEDIUM,
		"hp": 16,
		"max_hp": 16,
		"attack": 3,
		"defense": 1,
		"agility": 2,
		"flee_modifier": 0,
		"stress_on_hit": 6,
		"reward_cards": [
			{
				"id": "water_bottle",
				"tags": ["수분", "용기"],
			},
		],
	},
	&"armored_stalker": {
		"id": "armored_stalker",
		"name": "장갑 추적자",
		"threat_level": THREAT_HIGH,
		"hp": 22,
		"max_hp": 22,
		"attack": 4,
		"defense": 3,
		"agility": 3,
		"flee_modifier": -1,
		"stress_on_hit": 9,
		"reward_cards": [
			{
				"id": "medkit",
				"tags": ["의약품", "일회용"],
				"effect": {
					"kind": &"medicine",
					"label": "구급상자",
					"delta": {"hp": 30, "stress": -6, "hunger": 0, "thirst": 0},
				},
			},
			{
				"id": "canned_food",
				"tags": ["식량", "일회용"],
				"effect": {
					"kind": &"consumable",
					"label": "통조림",
					"delta": {"hp": 4, "stress": -2, "hunger": 22, "thirst": 4},
				},
			},
		],
	},
	&"pack_alpha": {
		"id": "pack_alpha",
		"name": "무리 우두머리",
		"threat_level": THREAT_HIGH,
		"hp": 20,
		"max_hp": 20,
		"attack": 5,
		"defense": 1,
		"agility": 4,
		"flee_modifier": -2,
		"stress_on_hit": 8,
		"reward_cards": [
			{
				"id": "chocolate",
				"tags": ["식량", "일회용"],
				"effect": {
					"kind": &"luxury",
					"label": "초콜릿",
					"delta": {"hp": 0, "stress": -15, "hunger": 8, "thirst": -2},
				},
			},
			{
				"id": "wild_herb",
				"tags": ["식량", "의약품"],
				"effect": {
					"kind": &"medicine",
					"label": "야생 약초",
					"delta": {"hp": 8, "stress": -4, "hunger": 2, "thirst": 0},
				},
			},
		],
	},
}

const TURN_HUNGER_DELTA: int = -1
const TURN_THIRST_DELTA: int = -1
const FLEE_SUCCESS_STRESS_DELTA: int = 2
const VICTORY_STRESS_DELTA: int = -2
const COMBAT_ENTRY_AP_COST: int = 1
const COMBAT_ZERO_AP_HP_PENALTY: int = 20

# ==============================================================================
# 세션 상태 필드
# ==============================================================================
var outcome: StringName = OUTCOME_ONGOING
var turn_count: int = 0
var enemy_next_intent: StringName = INTENT_STRIKE

var player: Dictionary = {}
var enemy: Dictionary = {}

var _initial_player_hp: int = 100
var _vital_deltas: Dictionary = {
	"hp": 0,
	"stress": 0,
	"hunger": 0,
	"thirst": 0,
}
var _reward_cards: Array[Dictionary] = []
var _consumed_card_ids: Array[String] = []
var _turn_log: Array[Dictionary] = []

var _game_state: Node = null
var _result_applied: bool = false
var _entry_cost_applied: bool = false
var _combat_ap_spent: int = 0
var _combat_hp_penalty: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _forced_rolls: Array[int] = []


func _init(
	player_config: Dictionary = {},
	enemy_config: Dictionary = {},
	game_state: Node = null,
	rng_seed: int = -1
) -> void:
	_game_state = game_state
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()

	_setup_player(player_config)
	_setup_enemy(enemy_config)
	enemy_next_intent = _pick_next_enemy_intent()


static func get_enemy_preset(preset_id: StringName) -> Dictionary:
	if not ENEMY_PRESETS.has(preset_id):
		return {}
	var preset: Dictionary = (Tuning.table("enemy", ENEMY_PRESETS)[preset_id] as Dictionary).duplicate(true)
	preset["hp"] = preset["max_hp"]
	return preset


static func get_enemy_preset_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in ENEMY_PRESETS.keys():
		ids.append(StringName(key))
	return ids


## 일차 진행에 따른 적 출현 풀 및 위협도/스탯 스케일링 테이블을 반환한다.
static func get_day_combat_scaling(day: int) -> Dictionary:
	var d: int = maxi(1, day)
	if d >= 4:
		var high_pool: Array[StringName] = [&"armored_stalker", &"pack_alpha", &"infected_brute", &"raider"]
		return {
			"day": d,
			"threat_level": THREAT_HIGH,
			"threat_label": str(THREAT_LABELS[THREAT_HIGH]),
			"hp_bonus": 6,
			"attack_bonus": 1,
			"preset_pool": high_pool,
		}
	if d >= 2:
		var mid_pool: Array[StringName] = [&"raider", &"scavenger", &"feral_dog", &"zombie"]
		return {
			"day": d,
			"threat_level": THREAT_MEDIUM,
			"threat_label": str(THREAT_LABELS[THREAT_MEDIUM]),
			"hp_bonus": 3,
			"attack_bonus": 0,
			"preset_pool": mid_pool,
		}
	var low_pool: Array[StringName] = [&"zombie", &"feral_dog", &"scavenger"]
	return {
		"day": d,
		"threat_level": THREAT_LOW,
		"threat_label": str(THREAT_LABELS[THREAT_LOW]),
		"hp_bonus": 0,
		"attack_bonus": 0,
		"preset_pool": low_pool,
	}


## V2-11: 난이도별 체력·공격 배율을 곱한다. config에 직접 지정한 값은 건드리지 않는다. at_day가 0이면 오늘을 기준으로 한다.
static func apply_difficulty_scaling(target_enemy: Dictionary, config: Dictionary, state: Node, at_day: int = 0) -> void:
	if state == null or not is_instance_valid(state) or not state.has_method("get_enemy_stat_multiplier"):
		return
	var hp_mult: float = float(state.call("get_enemy_stat_multiplier", "enemy_hp_pct", at_day))
	var attack_mult: float = float(state.call("get_enemy_stat_multiplier", "enemy_attack_pct", at_day))
	if not config.has("hp") and not config.has("max_hp"):
		target_enemy["max_hp"] = maxi(1, roundi(float(target_enemy.get("max_hp", 14)) * hp_mult))
		target_enemy["hp"] = int(target_enemy["max_hp"])
	if not config.has("attack"):
		target_enemy["attack"] = maxi(1, roundi(float(target_enemy.get("attack", 3)) * attack_mult))


## 다치지 않은 적의 최대 체력 (일차 보너스와 난이도 배율 포함). 지도 위 적의 남은 체력을 셀 때 쓴다.
static func get_enemy_max_hp(preset_id: StringName, day: int, state: Node = null) -> int:
	var enemy: Dictionary = get_enemy_preset(preset_id)
	enemy["max_hp"] = int(enemy.get("max_hp", 14)) + (int(get_day_combat_scaling(day)["hp_bonus"]) if day > 1 else 0)
	apply_difficulty_scaling(enemy, {}, state, day)
	return maxi(1, int(enemy["max_hp"]))


static func get_preset_pool_for_day(day: int) -> Array[StringName]:
	var scaling: Dictionary = get_day_combat_scaling(day)
	var pool_variant: Variant = scaling.get("preset_pool", [])
	var result: Array[StringName] = []
	if pool_variant is Array:
		for item: Variant in (pool_variant as Array):
			var pid: StringName = StringName(item)
			if ENEMY_PRESETS.has(pid):
				result.append(pid)
	if result.is_empty():
		result.append(&"zombie")
	return result


static func pick_enemy_preset_for_day(day: int, seq_index: int = 0) -> StringName:
	var pool: Array[StringName] = get_preset_pool_for_day(day)
	var idx: int = posmod(seq_index, pool.size())
	return pool[idx]


# ==============================================================================
# 설정 및 테스트 헬퍼
# ==============================================================================
## GameState 파생 스탯의 도주 보너스(%)를 조회한다 (민첩 몫은 주사위 판정에 이미 반영되므로 제외된 값).
static func get_flee_bonus_pct(state: Node) -> int:
	if state == null or not state.has_method("get_derived_combat_stats"):
		return 0
	return clampi(int((state.call("get_derived_combat_stats") as Dictionary).get("flee_bonus_pct", 0)), 0, 100)


func set_game_state(game_state: Node) -> void:
	_game_state = game_state


func set_seed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## 단위/스모크 테스트용 고정 주사위 큐를 설정한다 (FIFO 순서로 소진).
func set_forced_rolls(rolls: Array) -> void:
	_forced_rolls.clear()
	for value: Variant in rolls:
		_forced_rolls.append(clampi(int(value), 1, DEFAULT_DIE_SIDES))


func is_finished() -> bool:
	return outcome != OUTCOME_ONGOING


func is_result_applied() -> bool:
	return _result_applied


func _setup_player(player_config: Dictionary) -> void:
	player = DEFAULT_PLAYER_STATS.duplicate(true)

	var state: Node = _resolve_game_state(null)
	if state != null:
		var state_hp: Variant = state.get("hp")
		var state_max_hp: Variant = state.get("max_hp")
		if state_max_hp != null:
			player["max_hp"] = maxi(1, int(state_max_hp))
		if state_hp != null:
			player["hp"] = clampi(int(state_hp), 0, int(player["max_hp"]))
		if state.has_method("get_effective_stat"):
			player["agility"] = maxi(0, int(state.call("get_effective_stat", "agility")))
		player["flee_bonus_pct"] = get_flee_bonus_pct(state)

	for key: Variant in player_config.keys():
		player[key] = player_config[key]

	player["max_hp"] = maxi(1, int(player.get("max_hp", 100)))
	player["hp"] = clampi(int(player.get("hp", player["max_hp"])), 0, int(player["max_hp"]))
	player["attack"] = maxi(0, int(player.get("attack", 3)))
	player["defense"] = maxi(0, int(player.get("defense", 1)))
	player["agility"] = maxi(0, int(player.get("agility", 2)))
	player["weapon_bonus"] = maxi(0, int(player.get("weapon_bonus", 0)))

	_initial_player_hp = int(player["hp"])
	if _initial_player_hp <= 0:
		outcome = OUTCOME_DEFEAT


func _setup_enemy(enemy_config: Dictionary) -> void:
	var base: Dictionary = get_enemy_preset(&"zombie")
	if enemy_config.has("preset") and ENEMY_PRESETS.has(StringName(enemy_config["preset"])):
		base = get_enemy_preset(StringName(enemy_config["preset"]))

	var scale_day: int = 1
	if enemy_config.has("day"):
		scale_day = maxi(1, int(enemy_config["day"]))
	else:
		var state: Node = _resolve_game_state(null)
		if state != null:
			var day_val: Variant = state.get("day")
			if day_val != null:
				scale_day = maxi(1, int(day_val))
	var apply_day_scaling: bool = bool(enemy_config.get("apply_day_scaling", true))

	enemy = base
	for key: Variant in enemy_config.keys():
		if key == "preset" or key == "day" or key == "apply_day_scaling":
			continue
		var val: Variant = enemy_config[key]
		if val is Array:
			enemy[key] = (val as Array).duplicate(true)
		elif val is Dictionary:
			enemy[key] = (val as Dictionary).duplicate(true)
		else:
			enemy[key] = val

	if apply_day_scaling and scale_day > 1:
		var scaling: Dictionary = get_day_combat_scaling(scale_day)
		var hp_bonus: int = int(scaling.get("hp_bonus", 0))
		var attack_bonus: int = int(scaling.get("attack_bonus", 0))
		if hp_bonus > 0 and not enemy_config.has("hp") and not enemy_config.has("max_hp"):
			enemy["max_hp"] = int(enemy.get("max_hp", 14)) + hp_bonus
			enemy["hp"] = int(enemy["max_hp"])
		if attack_bonus > 0 and not enemy_config.has("attack"):
			enemy["attack"] = int(enemy.get("attack", 3)) + attack_bonus
		if scale_day >= 4 and not enemy_config.has("threat_level"):
			var cur_threat: StringName = StringName(enemy.get("threat_level", THREAT_LOW))
			if cur_threat == THREAT_LOW:
				enemy["threat_level"] = THREAT_MEDIUM
			elif cur_threat == THREAT_MEDIUM:
				enemy["threat_level"] = THREAT_HIGH
			enemy["threat_label"] = str(THREAT_LABELS.get(enemy["threat_level"], "높음"))

	apply_difficulty_scaling(enemy, enemy_config, _resolve_game_state(null))
	enemy["scaled_day"] = scale_day
	enemy["max_hp"] = maxi(1, int(enemy.get("max_hp", 14)))
	enemy["hp"] = clampi(int(enemy.get("hp", enemy["max_hp"])), 0, int(enemy["max_hp"]))
	enemy["attack"] = maxi(0, int(enemy.get("attack", 3)))
	enemy["defense"] = maxi(0, int(enemy.get("defense", 1)))
	enemy["agility"] = maxi(0, int(enemy.get("agility", 1)))
	enemy["flee_modifier"] = int(enemy.get("flee_modifier", 0))
	enemy["stress_on_hit"] = maxi(0, int(enemy.get("stress_on_hit", 5)))
	var threat_level: StringName = StringName(enemy.get("threat_level", THREAT_LOW))
	if not THREAT_LABELS.has(threat_level):
		threat_level = THREAT_LOW
	enemy["threat_level"] = threat_level
	enemy["threat_label"] = str(enemy.get("threat_label", THREAT_LABELS[threat_level]))


# ==============================================================================
# 턴 진행 및 주사위 판정
# ==============================================================================
## 한 턴을 실행한다.
## action: ACTION_UNARMED / ACTION_WEAPON / ACTION_DEFEND / ACTION_FLEE
## options (선택): {"weapon_bonus": int, "consume_card_id": String}
func execute_turn(action: StringName, options: Dictionary = {}) -> Dictionary:
	if is_finished():
		return {
			"ok": false,
			"reason": &"combat_already_finished",
			"outcome": outcome,
			"turn": turn_count,
		}

	if not _is_valid_action(action):
		return {
			"ok": false,
			"reason": &"invalid_action",
			"outcome": outcome,
			"turn": turn_count,
		}

	turn_count += 1
	_vital_deltas["hunger"] = int(_vital_deltas["hunger"]) + TURN_HUNGER_DELTA
	_vital_deltas["thirst"] = int(_vital_deltas["thirst"]) + TURN_THIRST_DELTA

	var current_intent: StringName = enemy_next_intent
	var events: Array[Dictionary] = []

	var consume_card_id: String = str(options.get("consume_card_id", "")).strip_edges()
	if not consume_card_id.is_empty():
		_consumed_card_ids.append(consume_card_id)

	match action:
		ACTION_FLEE:
			_resolve_flee_turn(current_intent, events)
		ACTION_DEFEND:
			events.append({"actor": &"player", "action": ACTION_DEFEND, "evade_bonus": 2, "damage_reduction": 2})
			_resolve_enemy_action(current_intent, 2, 2, events)
		ACTION_UNARMED, ACTION_WEAPON:
			var weapon_bonus: int = 0
			if action == ACTION_WEAPON:
				weapon_bonus = maxi(0, int(options.get("weapon_bonus", player.get("weapon_bonus", 2))))
			var player_first: bool = _does_player_act_first()
			if player_first:
				_resolve_player_attack(action, weapon_bonus, current_intent == INTENT_GUARD, events)
				if int(enemy["hp"]) > 0:
					_resolve_enemy_action(current_intent, 0, 0, events)
			else:
				_resolve_enemy_action(current_intent, 0, 0, events)
				if int(player["hp"]) > 0:
					_resolve_player_attack(action, weapon_bonus, current_intent == INTENT_GUARD, events)

	_sync_hp_delta()
	_evaluate_combat_end()

	if not is_finished():
		enemy_next_intent = _pick_next_enemy_intent()

	var report: Dictionary = {
		"ok": true,
		"reason": &"",
		"turn": turn_count,
		"player_action": action,
		"enemy_intent": current_intent,
		"next_enemy_intent": enemy_next_intent if not is_finished() else &"",
		"player_hp": int(player["hp"]),
		"enemy_hp": int(enemy["hp"]),
		"outcome": outcome,
		"events": events,
	}
	_turn_log.append(report.duplicate(true))
	turn_resolved.emit(report)

	if is_finished():
		combat_ended.emit(get_result())

	return report


func _is_valid_action(action: StringName) -> bool:
	return (
		action == ACTION_UNARMED
		or action == ACTION_WEAPON
		or action == ACTION_DEFEND
		or action == ACTION_FLEE
	)


func _does_player_act_first() -> bool:
	# GDD [Q-05] 메모: 민첩 스탯이 높으면 선공 (동률 시 플레이어 선공)
	return int(player["agility"]) >= int(enemy["agility"])


func _resolve_player_attack(
	action: StringName,
	weapon_bonus: int,
	enemy_guarding: bool,
	events: Array[Dictionary]
) -> void:
	var hit_die: int = _roll_die()
	var evade_die: int = _roll_die()
	var attack_total: int = hit_die + int(player["attack"]) + weapon_bonus
	var evade_total: int = evade_die + int(enemy["agility"]) + (1 if enemy_guarding else 0)
	var hit: bool = attack_total >= evade_total

	var damage: int = 0
	var damage_die: int = 0
	if hit:
		damage_die = _roll_die()
		var enemy_def: int = int(enemy["defense"]) + (2 if enemy_guarding else 0)
		damage = maxi(1, damage_die + int(player["attack"]) + weapon_bonus - enemy_def)
		enemy["hp"] = maxi(0, int(enemy["hp"]) - damage)

	events.append({
		"actor": &"player",
		"action": action,
		"hit": hit,
		"hit_die": hit_die,
		"evade_die": evade_die,
		"attack_total": attack_total,
		"evade_total": evade_total,
		"damage_die": damage_die,
		"damage": damage,
		"target_hp": int(enemy["hp"]),
	})


func _resolve_enemy_action(
	intent: StringName,
	player_evade_bonus: int,
	player_damage_reduction: int,
	events: Array[Dictionary]
) -> void:
	if intent == INTENT_GUARD:
		events.append({"actor": &"enemy", "action": INTENT_GUARD, "hit": false, "damage": 0})
		return

	var intent_attack_bonus: int = 0
	var intent_damage_bonus: int = 0
	var intent_stress_bonus: int = 0
	match intent:
		INTENT_HEAVY_STRIKE:
			intent_attack_bonus = -1
			intent_damage_bonus = 2
			intent_stress_bonus = 2
		INTENT_BITE:
			intent_attack_bonus = 1
			intent_damage_bonus = 1
			intent_stress_bonus = 3
		_:
			pass

	var hit_die: int = _roll_die()
	var evade_die: int = _roll_die()
	var attack_total: int = hit_die + int(enemy["attack"]) + intent_attack_bonus
	var evade_total: int = evade_die + int(player["agility"]) + player_evade_bonus
	var hit: bool = attack_total >= evade_total

	var damage: int = 0
	var damage_die: int = 0
	if hit:
		damage_die = _roll_die()
		var total_defense: int = int(player["defense"]) + player_damage_reduction
		damage = maxi(1, damage_die + int(enemy["attack"]) + intent_damage_bonus - total_defense)
		player["hp"] = maxi(0, int(player["hp"]) - damage)
		var stress_gain: int = int(enemy["stress_on_hit"]) + intent_stress_bonus
		_vital_deltas["stress"] = int(_vital_deltas["stress"]) + stress_gain

	events.append({
		"actor": &"enemy",
		"action": intent,
		"hit": hit,
		"hit_die": hit_die,
		"evade_die": evade_die,
		"attack_total": attack_total,
		"evade_total": evade_total,
		"damage_die": damage_die,
		"damage": damage,
		"target_hp": int(player["hp"]),
	})


func _resolve_flee_turn(current_intent: StringName, events: Array[Dictionary]) -> void:
	var flee_die: int = _roll_die()
	var pursuit_die: int = _roll_die()
	var agi_bonus: int = int(player["agility"])
	var flee_modifier: int = int(enemy.get("flee_modifier", 0))
	var flee_total: int = flee_die + agi_bonus + 1 + flee_modifier
	var pursuit_total: int = pursuit_die + int(enemy["agility"])
	var escaped: bool = flee_total >= pursuit_total
	var flee_bonus_pct: int = int(player.get("flee_bonus_pct", 0))
	if not escaped and flee_bonus_pct > 0:
		escaped = _rng.randi_range(1, 100) <= flee_bonus_pct

	events.append({
		"actor": &"player",
		"action": ACTION_FLEE,
		"escaped": escaped,
		"flee_die": flee_die,
		"pursuit_die": pursuit_die,
		"agility_bonus": agi_bonus,
		"flee_modifier": flee_modifier,
		"flee_total": flee_total,
		"pursuit_total": pursuit_total,
		"breakdown": {
			"die": flee_die,
			"stat_name": "agility",
			"stat_bonus": agi_bonus,
			"base_bonus": 1,
			"enemy_flee_modifier": flee_modifier,
		},
		"summary_line": "도망 [%s] %d/%d (d6 %d + 민첩 %d + 기본 1 + 적보정 %d)" % [
			"성공" if escaped else "실패",
			flee_total,
			pursuit_total,
			flee_die,
			agi_bonus,
			flee_modifier,
		],
	})

	if escaped:
		outcome = OUTCOME_FLED
		_vital_deltas["stress"] = int(_vital_deltas["stress"]) + FLEE_SUCCESS_STRESS_DELTA
		return

	# GDD [B-04] 확정: 도망 실패 시 적 반격 (회피 보정 +1)
	var counter_intent: StringName = INTENT_STRIKE if current_intent == INTENT_GUARD else current_intent
	_resolve_enemy_action(counter_intent, 1, 0, events)


func _evaluate_combat_end() -> void:
	if outcome != OUTCOME_ONGOING:
		return

	if int(player["hp"]) <= 0:
		outcome = OUTCOME_DEFEAT
	elif int(enemy["hp"]) <= 0:
		outcome = OUTCOME_VICTORY
		_vital_deltas["stress"] = int(_vital_deltas["stress"]) + VICTORY_STRESS_DELTA
		_reward_cards = _extract_enemy_rewards()


func _extract_enemy_rewards() -> Array[Dictionary]:
	var rewards: Array[Dictionary] = []
	var raw: Variant = enemy.get("reward_cards", [])
	if not (raw is Array):
		return rewards
	for item: Variant in (raw as Array):
		if item is Dictionary and not (item as Dictionary).is_empty():
			rewards.append((item as Dictionary).duplicate(true))
	return rewards


func _sync_hp_delta() -> void:
	_vital_deltas["hp"] = int(player["hp"]) - _initial_player_hp


func _pick_next_enemy_intent() -> StringName:
	# NOTE(placeholder): 단순 패턴/확률 예고. 추후 적 AI 테이블로 확장.
	var intents: Array[StringName] = [INTENT_STRIKE, INTENT_HEAVY_STRIKE, INTENT_BITE, INTENT_GUARD]
	var index: int = _rng.randi_range(0, intents.size() - 1)
	return intents[index]


func _roll_die(sides: int = DEFAULT_DIE_SIDES) -> int:
	if not _forced_rolls.is_empty():
		var forced: int = int(_forced_rolls[0])
		_forced_rolls.remove_at(0)
		return clampi(forced, 1, maxi(1, sides))
	return _rng.randi_range(1, maxi(1, sides))


## GDD [STAT-03] 독립 판정 헬퍼: (주사위 + 스탯 + 무기/도구 + 관련 아이템 보정)과 분해 내역을 반환한다.
func roll_check(
	check_type: StringName,
	options: Dictionary = {},
	game_state_override: Node = null
) -> Dictionary:
	var preset: Dictionary = CHECK_PRESETS.get(check_type, {
		"label": String(check_type),
		"stat": str(options.get("stat", "strength")),
		"stat_label": str(options.get("stat_label", options.get("stat", "스탯"))),
		"dc": int(options.get("dc", 7)),
		"tool_ids": [],
		"item_ids": [],
	}) as Dictionary

	var label: String = str(options.get("label", preset.get("label", String(check_type))))
	var stat_name: String = str(options.get("stat", preset.get("stat", "strength"))).strip_edges().to_lower()
	var stat_label: String = str(options.get("stat_label", preset.get("stat_label", stat_name)))
	var dc: int = maxi(1, int(options.get("dc", preset.get("dc", 7))))

	var die_val: int = (
		clampi(int(options["forced_die"]), 1, DEFAULT_DIE_SIDES)
		if options.has("forced_die")
		else _roll_die(DEFAULT_DIE_SIDES)
	)

	var state: Node = _resolve_game_state(game_state_override, false)
	var stat_bonus: int = 2
	if options.has("stat_override"):
		stat_bonus = int(options["stat_override"])
	elif state != null and state.has_method("get_effective_stat"):
		stat_bonus = int(state.call("get_effective_stat", stat_name))
	elif stat_name == "agility" and player.has("agility"):
		stat_bonus = int(player["agility"])

	var tool_bonus: int = 0
	var tool_source: String = ""
	if options.has("tool_bonus"):
		tool_bonus = int(options["tool_bonus"])
		tool_source = str(options.get("tool_source", "도구"))
	elif options.has("bonus_items"):
		var best: Dictionary = _find_best_bonus_item(state, options["bonus_items"] as Dictionary)
		tool_bonus = int(best.get("bonus", 0))
		tool_source = str(best.get("id", ""))
	elif state != null and state.has_method("get_cards"):
		var detected_tool: Dictionary = _detect_matching_card(state.call("get_cards"), preset.get("tool_ids", []) as Array)
		if not detected_tool.is_empty():
			tool_bonus = 2
			tool_source = str(detected_tool.get("id", "도구"))

	var item_bonus: int = 0
	var item_source: String = ""
	if options.has("item_bonus"):
		item_bonus = int(options["item_bonus"])
		item_source = str(options.get("item_source", "아이템"))
	elif state != null and state.has_method("get_cards"):
		var detected_item: Dictionary = _detect_matching_card(state.call("get_cards"), preset.get("item_ids", []) as Array)
		if not detected_item.is_empty():
			item_bonus = 1
			item_source = str(detected_item.get("id", "아이템"))

	var infection_penalty: int = 0
	if state != null and state.has_method("get_infection_penalty"):
		infection_penalty = int(state.call("get_infection_penalty"))

	var relic_bonus: int = int(state.call("get_relic_check_bonus", str(options.get("relic_check", "")))) if state != null and state.has_method("get_relic_check_bonus") else 0

	var total: int = die_val + stat_bonus + tool_bonus + item_bonus + infection_penalty + relic_bonus
	var success: bool = total >= dc
	var summary_line: String = "%s [%s] %d/%d (주사위 %d + %s %d + 도구 %d + 아이템 %d%s%s)" % [
		label,
		"성공" if success else "실패",
		total,
		dc,
		die_val,
		stat_label,
		stat_bonus,
		tool_bonus,
		item_bonus,
		(" + 감염 %d" % infection_penalty) if infection_penalty != 0 else "",
		(" + 유물 %d" % relic_bonus) if relic_bonus != 0 else "",
	]

	return {
		"ok": true,
		"check_type": check_type,
		"label": label,
		"stat": stat_name,
		"stat_label": stat_label,
		"dc": dc,
		"die": die_val,
		"stat_bonus": stat_bonus,
		"tool_bonus": tool_bonus,
		"item_bonus": item_bonus,
		"infection_penalty": infection_penalty,
		"relic_bonus": relic_bonus,
		"total": total,
		"success": success,
		"breakdown": {
			"die": die_val,
			"stat_name": stat_name,
			"stat_label": stat_label,
			"stat_bonus": stat_bonus,
			"tool_bonus": tool_bonus,
			"tool_source": tool_source,
			"item_bonus": item_bonus,
			"item_source": item_source,
			"infection_penalty": infection_penalty,
			"relic_bonus": relic_bonus,
		},
		"summary_line": summary_line,
	}


## 배낭과 장착 칸에서 보정이 가장 큰 아이템 하나를 고른다 (여러 개를 가져도 겹치지 않는다).
static func _find_best_bonus_item(state: Node, bonus_items: Dictionary) -> Dictionary:
	if state == null or not state.has_method("get_cards"):
		return {}
	var owned: Array = (state.call("get_cards") as Array).duplicate()
	if state.has_method("get_equipped_items"):
		owned.append_array((state.call("get_equipped_items") as Dictionary).values())
	var best: Dictionary = {}
	for item_id: String in bonus_items:
		if int(bonus_items[item_id]) > int(best.get("bonus", 0)) and not _detect_matching_card(owned, [item_id]).is_empty():
			best = {"id": item_id, "bonus": int(bonus_items[item_id])}
	return best


static func _detect_matching_card(cards_variant: Variant, candidate_ids: Array) -> Dictionary:
	if not (cards_variant is Array) or candidate_ids.is_empty():
		return {}
	for raw: Variant in (cards_variant as Array):
		if not (raw is Dictionary):
			continue
		var card_id: String = str((raw as Dictionary).get("id", "")).strip_edges().to_lower()
		for cand: Variant in candidate_ids:
			var c_str: String = str(cand).strip_edges().to_lower()
			if card_id == c_str or card_id.begins_with(c_str + "_"):
				return (raw as Dictionary).duplicate(true)
	return {}


# ==============================================================================
# 결과 조회 및 GameState 반영
# ==============================================================================
func get_result() -> Dictionary:
	var rewards_copy: Array[Dictionary] = []
	for card: Dictionary in _reward_cards:
		rewards_copy.append(card.duplicate(true))

	var consumed_copy: Array[String] = []
	for card_id: String in _consumed_card_ids:
		consumed_copy.append(card_id)

	var log_copy: Array[Dictionary] = []
	for entry: Dictionary in _turn_log:
		log_copy.append(entry.duplicate(true))

	return {
		"finished": is_finished(),
		"outcome": outcome,
		"turns": turn_count,
		"enemy_id": str(enemy.get("id", "")),
		"enemy_name": str(enemy.get("name", "적")),
		"enemy_threat_level": StringName(enemy.get("threat_level", THREAT_LOW)),
		"enemy_threat_label": str(enemy.get("threat_label", THREAT_LABELS[THREAT_LOW])),
		"player_hp": int(player["hp"]),
		"enemy_hp": int(enemy["hp"]),
		"vital_deltas": _vital_deltas.duplicate(),
		"reward_cards": rewards_copy,
		"consumed_card_ids": consumed_copy,
		"log": log_copy,
	}


## 전투 진입/반영 시 AP 1 강제 소모(AP <= 0이면 HP 20 차감)를 1회만 적용한다.
func apply_combat_entry_cost(
	game_state: Node = null,
	use_autoload_fallback: bool = true
) -> Dictionary:
	if _entry_cost_applied:
		return {
			"ok": false,
			"reason": &"already_applied",
			"ap_spent": _combat_ap_spent,
			"hp_penalty": _combat_hp_penalty,
		}
	var state: Node = _resolve_game_state(game_state, use_autoload_fallback)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "ap_spent": 0, "hp_penalty": 0}
	if not state.has_method("apply_vital_deltas"):
		return {"ok": false, "reason": &"invalid_game_state", "ap_spent": 0, "hp_penalty": 0}

	var ap_spent: int = 0
	var hp_penalty: int = 0
	if state.has_method("consume_combat_entry_cost"):
		var cost_variant: Variant = state.call("consume_combat_entry_cost")
		if cost_variant is Dictionary:
			ap_spent = maxi(0, int((cost_variant as Dictionary).get("ap_spent", 0)))
			hp_penalty = maxi(0, int((cost_variant as Dictionary).get("hp_penalty", 0)))
	else:
		var cur_ap: int = int(state.get("current_ap")) if state.get("current_ap") != null else 0
		if cur_ap >= COMBAT_ENTRY_AP_COST and state.has_method("consume_ap") and bool(state.call("consume_ap", COMBAT_ENTRY_AP_COST)):
			ap_spent = COMBAT_ENTRY_AP_COST
		else:
			var before_hp: int = maxi(0, int(state.get("hp"))) if state.get("hp") != null else 0
			state.call("apply_vital_deltas", -COMBAT_ZERO_AP_HP_PENALTY, 0, 0, 0)
			var after_hp: int = maxi(0, int(state.get("hp"))) if state.get("hp") != null else 0
			hp_penalty = maxi(0, before_hp - after_hp)

	_entry_cost_applied = true
	_combat_ap_spent = ap_spent
	_combat_hp_penalty = hp_penalty
	return {
		"ok": true,
		"reason": &"",
		"ap_spent": _combat_ap_spent,
		"hp_penalty": _combat_hp_penalty,
		"is_alive": bool(state.call("is_alive")) if state.has_method("is_alive") else (int(state.get("hp")) > 0),
	}


## 전투 종료 결과를 GameState에 1회 반영한다.
## - AP 1 강제 소모(AP <= 0이면 HP 20 차감) 적용 (미선차감 시)
## - apply_vital_deltas(hp, stress, hunger, thirst) 호출 (hp <= 0 시 is_alive() == false 확인 가능)
## - 소모 카드 제거(remove_card_by_id) 및 승리 보상 카드 추가(add_card)
func apply_to_game_state(
	game_state: Node = null,
	allow_overflow: bool = true,
	use_autoload_fallback: bool = true,
	defer_rewards: bool = false
) -> Dictionary:
	if not is_finished():
		return _make_apply_summary(false, &"combat_not_finished", true, [], [])
	if _result_applied:
		return _make_apply_summary(false, &"already_applied", true, [], [])

	var state: Node = _resolve_game_state(game_state, use_autoload_fallback)
	if state == null:
		push_warning("DiceCombat.apply_to_game_state: GameState를 찾을 수 없어 전투 결과를 반영하지 못했습니다.")
		return _make_apply_summary(false, &"missing_game_state", true, [], [])
	if not state.has_method("apply_vital_deltas"):
		push_warning("DiceCombat.apply_to_game_state: GameState에 apply_vital_deltas 메서드가 없습니다.")
		return _make_apply_summary(false, &"invalid_game_state", true, [], [])

	if not _entry_cost_applied:
		apply_combat_entry_cost(state, use_autoload_fallback)

	state.call(
		"apply_vital_deltas",
		int(_vital_deltas.get("hp", 0)),
		int(_vital_deltas.get("stress", 0)),
		int(_vital_deltas.get("hunger", 0)),
		int(_vital_deltas.get("thirst", 0))
	)

	var actually_consumed: Array[String] = []
	if state.has_method("remove_card_by_id"):
		for card_id: String in _consumed_card_ids:
			if bool(state.call("remove_card_by_id", card_id)):
				actually_consumed.append(card_id)

	var added_cards: Array[Dictionary] = []
	var skipped_cards: Array[Dictionary] = []
	var deferred_rewards: Array[Dictionary] = []
	if outcome == OUTCOME_VICTORY:
		if defer_rewards:
			for card: Dictionary in _reward_cards:
				deferred_rewards.append(card.duplicate(true))
		elif state.has_method("add_card"):
			for card: Dictionary in _reward_cards:
				if bool(state.call("add_card", card, allow_overflow)):
					added_cards.append(card.duplicate(true))
				else:
					skipped_cards.append(card.duplicate(true))

	var added_relic: Dictionary = {}
	if outcome == OUTCOME_VICTORY and state.has_method("try_grant_combat_relic"):
		added_relic = state.call("try_grant_combat_relic", StringName(enemy.get("threat_level", THREAT_LOW)), _rng) as Dictionary

	var alive: bool = true
	if state.has_method("is_alive"):
		alive = bool(state.call("is_alive"))

	var over_card_limit: bool = false
	if state.has_method("is_over_card_limit"):
		over_card_limit = bool(state.call("is_over_card_limit"))

	_result_applied = true
	var summary: Dictionary = _make_apply_summary(
		true,
		&"",
		alive,
		added_cards,
		actually_consumed,
		skipped_cards,
		over_card_limit
	)
	summary["deferred_reward_cards"] = deferred_rewards
	summary["added_relic"] = added_relic
	result_applied.emit(summary)
	return summary


func _make_apply_summary(
	ok: bool,
	reason: StringName,
	alive: bool,
	added_cards: Array,
	consumed_ids: Array,
	skipped_cards: Array = [],
	is_over_card_limit: bool = false
) -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
		"outcome": outcome,
		"is_alive": alive,
		"enemy_name": str(enemy.get("name", "적")),
		"enemy_threat_level": StringName(enemy.get("threat_level", THREAT_LOW)),
		"enemy_threat_label": str(enemy.get("threat_label", THREAT_LABELS[THREAT_LOW])),
		"vital_deltas": _vital_deltas.duplicate(),
		"added_cards": added_cards,
		"skipped_cards": skipped_cards,
		"is_over_card_limit": is_over_card_limit,
		"consumed_card_ids": consumed_ids,
		"ap_spent": _combat_ap_spent,
		"hp_penalty": _combat_hp_penalty,
	}


func _resolve_game_state(override_state: Node, use_autoload_fallback: bool = true) -> Node:
	if override_state != null and is_instance_valid(override_state):
		return override_state
	if _game_state != null and is_instance_valid(_game_state):
		return _game_state
	if not use_autoload_fallback:
		return null
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree: SceneTree = main_loop as SceneTree
		if tree.root != null:
			return tree.root.get_node_or_null("GameState")
	return null
