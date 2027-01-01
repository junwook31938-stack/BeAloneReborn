class_name CombatSession
extends RefCounted
## BeAloneReborn 수동 전투 세션 순수 코어 로직 (UI/렌더링 완전 분리).
##
## 설계 원칙:
## - 전투 돌입 시 1회 AP 1 소모 (AP 0 상태에서 돌입 시 HP -20 페널티, 0 하한 클램프, 사망 즉시 defeat).
## - 전투 중 모든 행동(ATTACK / USE ITEM / FLEE)은 추가 AP 소모 없이 주사위 굴림으로 판정한다. DEFEND는 비활성화한다.
## - 다중 적 말 타겟팅, 정확한 2d6 명중률/도주율 산출, 주사위 바 스냅샷, 적 도감 카탈로그(위험도/베이스 링 컬러/행동 패턴/드롭 보상 xN)를 제공한다.

signal action_resolved(report: Dictionary)
signal target_changed(target_index: int)
signal session_ended(result: Dictionary)

const ACTION_ATTACK: StringName = &"attack"
const ACTION_USE_ITEM: StringName = &"use_item"
const ACTION_FLEE: StringName = &"flee"
const ACTION_DEFEND: StringName = &"defend"
const ACTION_FOCUS: StringName = &"focus" # 행동력을 써서 다음 주사위 보정을 올린다. 턴은 지나가지 않는다
const ACTION_REROLL: StringName = &"reroll" # 방금 실패한 공격이나 도주를 행동력을 써서 한 번 더 굴린다. 적은 다시 움직이지 않는다

const OUTCOME_ONGOING: StringName = &"ongoing"
const OUTCOME_VICTORY: StringName = &"victory"
const OUTCOME_FLED: StringName = &"fled"
const OUTCOME_DEFEAT: StringName = &"defeat"

const ENTRY_AP_COST: int = 1
const ACTION_AP_COST: int = 0
const FOCUS_AP_COST: int = 1
const FOCUS_BONUS: int = 2 # 공격이면 명중과 피해에, 도주면 도주 판정에 더한다
const DEFEND_COUNTER_HIT_BONUS: int = 1 # 방어 후 다음 공격 1회 명중 보너스
const DEFEND_COUNTER_DAMAGE_BONUS: int = 2 # 방어 후 다음 공격 1회 피해 보너스
const REROLL_AP_COST: int = 1
const ZERO_AP_HP_PENALTY: int = 20
const DIE_SIDES: int = 6

const FORAGING_SYSTEM_SCRIPT_PATH: String = "res://scripts/core/foraging_system.gd"

const THREAT_RING_SPEC: Dictionary = {
	DiceCombat.THREAT_LOW: {
		"label": "낮음",
		"ring_hex": "#2E7D4F",
		"ring_name": "에메랄드 링",
		"ring_color": Color(0.180392, 0.490196, 0.309804, 1.0),
	},
	DiceCombat.THREAT_MEDIUM: {
		"label": "보통",
		"ring_hex": "#B87314",
		"ring_name": "앰버 링",
		"ring_color": Color(0.721569, 0.45098, 0.078431, 1.0),
	},
	DiceCombat.THREAT_HIGH: {
		"label": "높음",
		"ring_hex": "#B8322A",
		"ring_name": "크림슨 링",
		"ring_color": Color(0.721569, 0.196078, 0.164706, 1.0),
	},
}

const ENEMY_BEHAVIOR_PATTERNS: Dictionary = {
	&"zombie": [
		"할퀴기: 기본 근접 공격 (피해 보통)",
		"물어뜯기: 명중 +1 · 피격 시 정신력 -3 추가",
		"느린 추격: 민첩 1 · 도주 판정 보통",
	],
	&"raider": [
		"무장 타격: 균형 잡힌 근접 공격",
		"강타: 명중 -1 · 피해 +2 강공격",
		"경계 방어: 회피 +1 · 방어 +2 태세 전환",
	],
	&"feral_dog": [
		"재빠른 돌진: 민첩 4 선공 성향",
		"물어뜯기: 명중 +1 · 도주 방해(보정 -1)",
		"저방어 기동: 방어 0으로 치명타에 취약",
	],
	&"infected_brute": [
		"묵직한 강타: 공격 5 · 피해 +2 고위력",
		"공포 유발: 피격 시 정신력 -10 누적",
		"둔중한 추격: 민첩 1 · 도주 보정 +2 유리",
	],
	&"scavenger": [
		"약탈 습격: 중간 위협의 기습 공격",
		"경계 태세: 방어 전환 후 반격 노림",
		"보급 약탈: 처치 시 생수병 드롭",
	],
	&"armored_stalker": [
		"장갑 돌파: 방어 3 · 높은 내구력",
		"집요한 추적: 도주 보정 -1 · 민첩 3",
		"정밀 강타: 피격 시 정신력 -9",
	],
	&"pack_alpha": [
		"무리 지휘 강타: 공격 5 · 민첩 4 선공",
		"포위 추격: 도주 보정 -2 (이탈 매우 어려움)",
		"광포한 물어뜯기: 높은 명중과 정신력 압박",
	],
}

const ENEMY_INTEL_META: Dictionary = {
	&"zombie": {
		"threat_type": "감염체",
		"habitats": "폐가, 평지, 도로",
		"weakness": "둔중한 이동 — 장병기(창)와 원거리 견제에 취약",
		"relic_hint": "처치 시 천 조각·오염수 드롭",
	},
	&"raider": {
		"threat_type": "무장 약탈자",
		"habitats": "도로, 폐가, 보급 초소",
		"weakness": "방어 태세 전환 직후를 피하고 선제 타격 권장",
		"relic_hint": "처치 시 단검·장비 및 희귀 유물 단서 획득",
	},
	&"feral_dog": {
		"threat_type": "야수",
		"habitats": "숲, 언덕, 평지",
		"weakness": "방어력 0 — 화염·근접 일격에 큰 피해",
		"relic_hint": "빠른 선공 주의 · 도주 대신 단기 결전 권장",
	},
	&"infected_brute": {
		"threat_type": "중형 감염체",
		"habitats": "폐가, 폐허 도시, 보급 초소",
		"weakness": "민첩 1 — 도주 보정 +2로 이탈·재정비에 유리",
		"relic_hint": "희귀 재료(변이 샘플) 드롭",
	},
	&"scavenger": {
		"threat_type": "숲 약탈꾼",
		"habitats": "숲, 야영 텐트, 도로",
		"weakness": "낮은 체력 — 초반 집중 타격으로 빠른 제압 가능",
		"relic_hint": "생수병·생존 보급품 수급에 유리",
	},
	&"armored_stalker": {
		"threat_type": "중장 추적자",
		"habitats": "언덕, 폐허 도시, 보급 초소",
		"weakness": "높은 방어(3) — 무기 보너스(+2 이상) 장착 필수",
		"relic_hint": "강력한 방어구·전투 유물 획득 힌트 보유",
	},
	&"pack_alpha": {
		"threat_type": "우두머리 야수",
		"habitats": "깊은 숲, 바위 언덕",
		"weakness": "도주 매우 어려움(-2) — 화염·회복 아이템 사전 준비",
		"relic_hint": "늑대 송곳니 유물(근접 치명타 보너스) 단서",
	},
}

const HIGH_GROUND_ATTACK_BONUS: int = 2
const PACK_ATTACK_BONUS: int = 1
const SURROUND_MAX: int = 1 # GameState가 없을 때의 포위 보정 한도
const RELENTLESS_TYPES: Array[StringName] = [&"zombie", &"infected_brute"] # 방어하지 않고 매 턴 덤비는 적
const PACK_TYPES: Array[StringName] = [&"feral_dog", &"pack_alpha"]
# 이기면 보급품을 더 주고, 도망치면 아이템을 빼앗는 적
const ROBBER_TYPES: Array[StringName] = [&"raider", &"scavenger"]
const PERSON_TYPES: Array[StringName] = [&"raider", &"scavenger"] # 이기면 죄책감이 드는 적. 좀비, 짐승, 갑옷만 남은 듯한 추적자는 아니다
const ROBBER_WEAPON_CHANCE: float = 0.15 # 난이도별 장비 비율(gear_drop_pct)을 곱한다
const ROBBER_WEAPON_WEIGHTS: Dictionary = {"scrap_knife": 40, "knife": 25, "iron_pipe": 15, "axe": 12, "machete": 8}
const ROBBER_LOOT_IDS: Array[String] = ["canned_food", "water_bottle", "bandage", "rope", "cloth"]

# 도감에 적는 적의 특징 (지도와 전투에서 실제로 적용되는 규칙)
const ENEMY_TRAITS: Dictionary = { # [겪은 일의 이름(GameState.discover_trait), 도감 문구]
	&"zombie": [["marsh_stuck", "습지를 피하지 않고, 빠지면 2턴 뒤 가라앉음"], ["trap:zombie", "덫을 알아보지 못하고 밟음"], ["zombie_blind", "흔적을 따라오지 못하고, 숨은 사람을 찾지 못함"], ["horde", "떼로 몰려와도 숲처럼 숨을 수 있는 칸에 있으면 방향을 잃음"]],
	&"raider": [["rob:raider", "이기면 보급품 1개를 더 얻고 가끔 무기도 얻음. 도망치면 아이템 1개를 빼앗김"], ["guilt", "사람이라서, 이기면 죄책감으로 정신력이 떨어짐"], ["search:raider", "놓치면 마지막으로 본 곳까지 와서 찾음"], ["track:raider", "흔적이 3 이상이면 숨어 있어도 흔적을 따라옴"], ["fast:raider", "도로에서는 한 턴에 2칸 이동"], ["trap_aware:raider", "덫을 알아보고 피해 감"]],
	&"feral_dog": [["scent:feral_dog", "숨어 있어도 냄새로 찾아냄"], ["slow:feral_dog", "숲과 습지에서는 한 턴에 1칸만 이동"], ["pack", "둘 이상 모이면 공격 +1"], ["farmland_scent:feral_dog", "농지에 있는 사람을 5칸 떨어진 곳에서도 알아챔"], ["trap:feral_dog", "덫을 알아보지 못하고 밟음"]],
	&"infected_brute": [["trap:infected_brute", "밟은 덫을 부수지만 피해는 입음"]],
	&"scavenger": [["rob:scavenger", "이기면 보급품 1개를 더 얻고 가끔 무기도 얻음. 도망치면 아이템 1개를 빼앗김"], ["guilt", "사람이라서, 이기면 죄책감으로 정신력이 떨어짐"], ["search:scavenger", "놓치면 마지막으로 본 곳까지 와서 찾음"], ["track:scavenger", "흔적이 3 이상이면 숨어 있어도 흔적을 따라옴"], ["fast", "도로와 평지에서는 한 턴에 2칸 이동"], ["trap_aware:scavenger", "덫을 알아보고 피해 감"]],
	&"armored_stalker": [["hunt", "한 턴에 1칸으로 느리지만, 한 번 본 사람을 끝까지 쫓음"], ["trap_aware:armored_stalker", "덫을 알아보고 피해 감"]],
	&"pack_alpha": [["scent:pack_alpha", "숨어 있어도 냄새로 찾아냄"], ["pack_alpha", "곁에 있는 들개의 공격 +1"], ["farmland_scent:pack_alpha", "농지에 있는 사람을 5칸 떨어진 곳에서도 알아챔"], ["trap:pack_alpha", "덫을 알아보지 못하고 밟음"]],
}

var outcome: StringName = OUTCOME_ONGOING
var turn_count: int = 0
var selected_target_index: int = 0
var player: Dictionary = {}
var enemies: Array[Dictionary] = []
var source_label: String = "조우 전투"
var triggered_by_noise: bool = false
var last_dice_snapshot: Dictionary = {}

var _initial_player_hp: int = 100
var _vital_deltas: Dictionary = {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0}
var _guilt: Dictionary = {} # 이겼을 때 쓰러뜨린 사람 수와 그 죄책감 {"people", "sanity"}. 사람이 없었으면 빈 값
var _reward_cards: Array[Dictionary] = []
var first_strike: bool = false # 첫 반격을 받지 않는다
var loot_extra: int = 0        # 이기면 더 얻는 전리품 수
var _consumed_card_ids: Array[String] = []
var gear_wear: Array[Dictionary] = [] # 이번 전투에서 닳은 무기와 방어구: [{"card", "used", "left", "max", "broken"}]
var gun_shots: Array[int] = [] # 이번 전투에서 쏜 총소리의 소음 단계 (한 발에 하나)
var _turn_log: Array[Dictionary] = []
var _failed_roll: Dictionary = {} # 방금 실패해 다시 굴릴 수 있는 판정: {"action", "target_index", "spec"}
var _total_ap_spent: int = 0
var _reroll_count: int = 0
var _growth_exp: Dictionary = {"strength": 0, "agility": 0} # 전투가 끝나면 GameState에 넘기는 성장 경험 (StatGrowth)
var _total_hp_penalty: int = 0
var _entry_cost_applied: bool = false
var _entry_cost_info: Dictionary = {}
var _result_applied: bool = false
var _game_state: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _forced_rolls: Array[int] = []


func _init(
	player_config: Dictionary = {},
	enemy_configs: Array = [],
	game_state: Node = null,
	rng_seed: int = -1
) -> void:
	_game_state = game_state
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()

	_setup_player(player_config)
	_setup_enemies(enemy_configs)
	selected_target_index = _find_first_alive_enemy_index()
	if int(player.get("first_attack_bonus", 0)) > 0:
		_discover("hill_first")
	for enemy: Dictionary in enemies:
		if get_enemy_attack(enemy) > int(enemy["attack"]):
			_discover("pack")
			if enemies.any(func(e: Dictionary) -> bool: return str(e["id"]) == "pack_alpha"):
				_discover("pack_alpha")
	if bool(player_config.get("apply_entry_cost", true)):
		apply_combat_entry_cost()


static func get_ring_spec_for_threat(threat_level: StringName) -> Dictionary:
	var norm: StringName = StringName(String(threat_level).strip_edges().to_lower())
	if THREAT_RING_SPEC.has(norm):
		return (THREAT_RING_SPEC[norm] as Dictionary).duplicate(true)
	return (THREAT_RING_SPEC[DiceCombat.THREAT_LOW] as Dictionary).duplicate(true)


static func format_enemy_drop_rewards(raw_rewards: Array) -> Array[Dictionary]:
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	var counts: Dictionary = {}
	var order: Array[String] = []
	var labels: Dictionary = {}
	for raw_item: Variant in raw_rewards:
		if not (raw_item is Dictionary):
			continue
		var d: Dictionary = raw_item as Dictionary
		var item_id: String = str(d.get("id", "")).strip_edges()
		if item_id.is_empty():
			continue
		var qty: int = maxi(1, int(d.get("count", d.get("quantity", 1))))
		if not counts.has(item_id):
			order.append(item_id)
			counts[item_id] = 0
			var lbl: String = str(d.get("korean_name", d.get("label", ""))).strip_edges()
			if lbl.is_empty() and d.get("effect", null) is Dictionary:
				lbl = str((d["effect"] as Dictionary).get("label", "")).strip_edges()
			if lbl.is_empty() and foraging_script != null and foraging_script.has_method("get_item_label"):
				lbl = str(foraging_script.call("get_item_label", d, false)).strip_edges()
			labels[item_id] = lbl if not lbl.is_empty() else item_id
		counts[item_id] = int(counts[item_id]) + qty

	var formatted: Array[Dictionary] = []
	for item_id: String in order:
		var qty: int = int(counts[item_id])
		var lbl: String = str(labels[item_id])
		formatted.append({
			"id": item_id,
			"label": lbl,
			"count": qty,
			"display": "%s x%d" % [lbl, qty],
		})
	return formatted


static func get_enemy_intel_catalog(encountered_map: Dictionary = {}) -> Array[Dictionary]:
	var catalog: Array[Dictionary] = []
	var preset_ids: Array[StringName] = DiceCombat.get_enemy_preset_ids()
	for pid: StringName in preset_ids:
		var preset: Dictionary = DiceCombat.get_enemy_preset(pid)
		if preset.is_empty():
			continue
		var eid: String = str(preset.get("id", String(pid)))
		var threat: StringName = StringName(preset.get("threat_level", DiceCombat.THREAT_LOW))
		var ring_spec: Dictionary = get_ring_spec_for_threat(threat)
		var enc_info: Dictionary = {}
		if encountered_map.has(eid) and encountered_map[eid] is Dictionary:
			enc_info = encountered_map[eid] as Dictionary
		var enc_count: int = maxi(0, int(enc_info.get("count", 0)))
		var def_count: int = maxi(0, int(enc_info.get("defeated", 0)))
		var patterns: Array = ENEMY_BEHAVIOR_PATTERNS.get(pid, ["기본 근접 공격"]) as Array
		var drops: Array[Dictionary] = format_enemy_drop_rewards(preset.get("reward_cards", []) as Array)
		var intel_meta: Dictionary = ENEMY_INTEL_META.get(pid, {}) as Dictionary
		var star_rating: String = "★★★" if threat == DiceCombat.THREAT_HIGH else ("★★☆" if threat == DiceCombat.THREAT_MEDIUM else "★☆☆")
		catalog.append({
			"id": eid,
			"preset_id": pid,
			"name": str(preset.get("name", eid)),
			"threat_level": threat,
			"threat_label": str(ring_spec.get("label", "낮음")),
			"danger_stars": star_rating,
			"threat_type": str(intel_meta.get("threat_type", "위협체")),
			"habitats": str(intel_meta.get("habitats", "야외 전역")),
			"weakness": str(intel_meta.get("weakness", "정면 장기전 주의")),
			"relic_hint": str(intel_meta.get("relic_hint", "생존 보급품 드롭")),
			"movement_hexes": HexGrid.get_enemy_turn_steps(pid),
			"ring_hex": str(ring_spec.get("ring_hex", "#2E7D4F")),
			"ring_name": str(ring_spec.get("ring_name", "에메랄드 링")),
			"ring_color": ring_spec.get("ring_color", Color(0.18, 0.49, 0.31, 1.0)),
			"hp": int(preset.get("hp", 14)),
			"max_hp": int(preset.get("max_hp", 14)),
			"attack": int(preset.get("attack", 3)),
			"defense": int(preset.get("defense", 1)),
			"agility": int(preset.get("agility", 1)),
			"flee_modifier": int(preset.get("flee_modifier", 0)),
			"stress_on_hit": int(preset.get("stress_on_hit", 5)),
			"patterns": patterns.duplicate(),
			"traits": (ENEMY_TRAITS.get(pid, []) as Array).duplicate(),
			"drops": drops,
			"encountered": enc_count > 0,
			"encounter_count": enc_count,
			"defeated_count": def_count,
		})
	return catalog


static func get_available_actions() -> Array[StringName]:
	return [ACTION_ATTACK, ACTION_DEFEND, ACTION_USE_ITEM, ACTION_FLEE]


func set_forced_rolls(rolls: Array) -> void:
	_forced_rolls.clear()
	for v: Variant in rolls:
		_forced_rolls.append(clampi(int(v), 1, DIE_SIDES))


func is_finished() -> bool:
	return outcome != OUTCOME_ONGOING


func is_result_applied() -> bool:
	return _result_applied


func get_alive_enemy_count() -> int:
	var count: int = 0
	for e: Dictionary in enemies:
		if bool(e.get("alive", false)) and int(e.get("hp", 0)) > 0:
			count += 1
	return count


func _find_first_alive_enemy_index() -> int:
	for i: int in range(enemies.size()):
		if bool(enemies[i].get("alive", false)) and int(enemies[i].get("hp", 0)) > 0:
			return i
	return -1


func select_target(index: int) -> bool:
	if index < 0 or index >= enemies.size():
		return false
	if not bool(enemies[index].get("alive", false)) or int(enemies[index].get("hp", 0)) <= 0:
		return false
	if selected_target_index != index:
		selected_target_index = index
		target_changed.emit(selected_target_index)
	return true


func get_selected_target() -> Dictionary:
	if selected_target_index < 0 or selected_target_index >= enemies.size():
		selected_target_index = _find_first_alive_enemy_index()
	if selected_target_index < 0 or selected_target_index >= enemies.size():
		return {}
	return enemies[selected_target_index]


## 주사위 하나씩 굴려 내 합이 상대 합보다 같거나 높을 확률 (0~1)
static func _get_win_rate(my_bonus: int, foe_bonus: int) -> float:
	var wins: int = 0
	for my_die: int in range(1, DIE_SIDES + 1):
		for foe_die: int in range(1, DIE_SIDES + 1):
			if my_die + my_bonus >= foe_die + foe_bonus:
				wins += 1
	return float(wins) / float(DIE_SIDES * DIE_SIDES)


func get_focus_bonus() -> int:
	return int(player.get("focus_bonus", 0))


func get_counter_hit_bonus() -> int:
	return int(player.get("counter_hit_bonus", 0))


func get_counter_damage_bonus() -> int:
	return int(player.get("counter_damage_bonus", 0))


## 집중을 쓰면 얻는 보정
func get_focus_value() -> int:
	return FOCUS_BONUS + _get_relic_effect("focus_bonus")


## 유물이 지금 공격에 더하는 값. 전투 중의 체력은 끝난 뒤에야 GameState에 반영되므로 여기 값을 넘긴다.
func get_relic_attack() -> int:
	return int(_game_state.call("get_relic_attack_bonus", int(player["hp"]))) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_relic_attack_bonus") else 0


func _get_relic_effect(key: String) -> int:
	return int(_game_state.call("get_relic_effect", key)) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_relic_effect") else 0


func get_available_ap() -> int:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.get("current_ap") != null:
		return int(_game_state.get("current_ap"))
	return int(player.get("ap", 0))


func can_focus() -> bool:
	return not is_finished() and get_focus_bonus() == 0 and get_available_ap() >= FOCUS_AP_COST


## 다시 굴릴 수 있는 실패한 판정이 있는지. 행동력이 모자란 경우는 따지지 않는다.
func has_failed_roll() -> bool:
	return not is_finished() and not _failed_roll.is_empty()


func can_reroll() -> bool:
	return has_failed_roll() and get_available_ap() >= get_reroll_cost()


func get_reroll_cost() -> int:
	return 0 if _reroll_count < _get_relic_effect("free_rerolls") else REROLL_AP_COST


## 다시 굴렸을 때 성공할 확률(%). 처음 굴릴 때의 보정을 그대로 쓴다.
func compute_reroll_chance() -> int:
	if _failed_roll.is_empty():
		return 0
	var spec: Dictionary = _failed_roll["spec"] as Dictionary
	var rate: float = _get_win_rate(_sum_mods(spec["mods"]), _sum_mods(spec["foe_mods"]))
	return roundi((rate + (1.0 - rate) * float(spec.get("retry_pct", 0)) / 100.0) * 100.0)


## 보정 목록은 [{"key", "value"}] 모양이다. 0인 보정은 넣지 않는다. 무기 보정에는 이름을 적을 수 있게 card가 붙는다.
static func _make_mods(pairs: Array) -> Array[Dictionary]:
	var mods: Array[Dictionary] = []
	for pair: Array in pairs:
		if int(pair[1]) != 0:
			mods.append({"key": pair[0], "value": int(pair[1])})
	return mods


static func _sum_mods(mods: Array) -> int:
	var total: int = 0
	for mod: Dictionary in mods:
		total += int(mod["value"])
	return total


## 내 공격에 붙는 보정과 상대의 회피·방어. 굴리기 전에 정해 두고, 다시 굴릴 때도 같은 값을 쓴다.
func get_attack_spec(target: Dictionary, weapon_bonus: int = -1) -> Dictionary:
	var is_guarding: bool = StringName(target.get("next_intent", DiceCombat.INTENT_STRIKE)) == DiceCombat.INTENT_GUARD
	var weapon_value: int = weapon_bonus if weapon_bonus >= 0 else int(player.get("weapon_bonus", 0))
	var base_attack: int = int(player["attack"])
	var strength: int = clampi(int(_game_state.call("get_effective_stat", "strength")), 0, base_attack) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_effective_stat") else base_attack - 1
	var hit_penalty: int = int(player.get("hit_penalty", 0))
	var counter_hit: int = get_counter_hit_bonus()
	var counter_dmg_extra: int = maxi(0, get_counter_damage_bonus() - counter_hit)
	var mods: Array[Dictionary] = _make_mods([
		[&"base", base_attack - strength], [&"strength", strength], [&"weapon", weapon_value],
		[&"high_ground", int(player.get("first_attack_bonus", 0))], [&"first_shot", int(player.get("first_shot_bonus", 0))],
		[&"focus", get_focus_bonus()], [&"counter", counter_hit], [&"relic", get_relic_attack()], [&"heavy_weapon", -hit_penalty],
	])
	for mod: Dictionary in mods:
		if mod["key"] == &"weapon" and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_combat_weapon"):
			mod["card"] = (_game_state.call("get_combat_weapon") as Dictionary).duplicate(true)
	return {
		"mods": mods,
		"foe_mods": _make_mods([[&"agility", int(target["agility"])], [&"guard", 1 if is_guarding else 0]]),
		"power": _sum_mods(mods) + hit_penalty + counter_dmg_extra, # 무거운 무기는 명중만 깎고 피해는 깎지 않는다
		"defense": int(target["defense"]) + (2 if is_guarding else 0),
		"weapon_bonus": weapon_value,
		"splash_pct": int(player.get("splash_pct", 0)),
		"is_firing": _is_firing(),
	}


func compute_hit_chance(target_index: int = -1) -> Dictionary:
	var idx: int = target_index if target_index >= 0 else selected_target_index
	if idx < 0 or idx >= enemies.size():
		return {"percent": 0, "attack_power": 0, "target_evade": 0, "weapon_bonus": 0, "hit_penalty": 0}
	var target: Dictionary = enemies[idx]
	var weapon_bonus: int = int(player.get("weapon_bonus", 0))
	var attack_power: int = int(player.get("attack", 3)) + int(player.get("first_attack_bonus", 0)) + int(player.get("first_shot_bonus", 0)) + get_focus_bonus() + get_counter_hit_bonus() + get_relic_attack() + weapon_bonus
	var hit_penalty: int = int(player.get("hit_penalty", 0))
	var guarding_bonus: int = 1 if StringName(target.get("next_intent", DiceCombat.INTENT_STRIKE)) == DiceCombat.INTENT_GUARD else 0
	var target_evade: int = int(target.get("agility", 1)) + guarding_bonus

	return {
		"percent": roundi(_get_win_rate(attack_power - hit_penalty, target_evade) * 100.0),
		"attack_power": attack_power,
		"target_evade": target_evade,
		"weapon_bonus": weapon_bonus,
		"hit_penalty": hit_penalty,
		"first_attack_bonus": int(player.get("first_attack_bonus", 0)),
		"first_shot_bonus": int(player.get("first_shot_bonus", 0)),
		"focus_bonus": get_focus_bonus(),
		"counter_hit_bonus": get_counter_hit_bonus(),
		"target_index": idx,
	}


func compute_flee_chance(target_index: int = -1) -> Dictionary:
	var idx: int = target_index if target_index >= 0 else selected_target_index
	if idx < 0 or idx >= enemies.size():
		return {"percent": 0, "flee_power": 0, "pursuit_power": 0}
	var target: Dictionary = enemies[idx]
	var flee_power: int = int(player.get("agility", 2)) + 1 + int(target.get("flee_modifier", 0)) + get_focus_bonus()
	var pursuit_power: int = int(target.get("agility", 1))

	var dice_rate: float = _get_win_rate(flee_power, pursuit_power)
	# 유물 보너스는 주사위 실패 시 재도전 확률, 연막탄은 그 결과에 그대로 더하는 %p
	var bonus_rate: float = float(player.get("flee_bonus_pct", 0)) / 100.0
	var item_rate: float = float(player.get("item_flee_bonus_pct", 0)) / 100.0
	var total_rate: float = minf(1.0, dice_rate + (1.0 - dice_rate) * bonus_rate + item_rate)
	var pct: int = int(roundf(total_rate * 100.0))
	return {
		"retry_pct": roundi((total_rate - dice_rate) / (1.0 - dice_rate) * 100.0) if dice_rate < 1.0 else 0,
		"percent": clampi(pct, 0, 100),
		"flee_power": flee_power,
		"pursuit_power": pursuit_power,
		"target_index": idx,
	}


func compute_expected_damage(target_index: int = -1) -> Dictionary:
	var idx: int = target_index if target_index >= 0 else selected_target_index
	if idx < 0 or idx >= enemies.size():
		return {"min_dmg": 0, "max_dmg": 0, "avg_dmg": 0, "crit_chance_pct": 17, "need_die": 1}
	var target: Dictionary = enemies[idx]
	var guarding: bool = StringName(target.get("next_intent", DiceCombat.INTENT_STRIKE)) == DiceCombat.INTENT_GUARD
	var weapon_bonus: int = int(player.get("weapon_bonus", 0))
	var atk_power: int = int(player.get("attack", 3)) + int(player.get("first_attack_bonus", 0)) + int(player.get("first_shot_bonus", 0)) + get_focus_bonus() + get_relic_attack() + weapon_bonus
	var dmg_power: int = atk_power + get_counter_damage_bonus()
	var hit_power: int = atk_power + get_counter_hit_bonus()
	var t_def: int = int(target.get("defense", 1)) + (2 if guarding else 0)
	var min_dmg: int = maxi(1, 1 + dmg_power - t_def)
	var max_dmg: int = maxi(1, DIE_SIDES + dmg_power - t_def)
	var avg_dmg: int = int(roundf(float(min_dmg + max_dmg) * 0.5))
	var t_eva: int = int(target.get("agility", 1)) + (1 if guarding else 0)
	# 적 평균 주사위(3.5 -> 4) 기준 명중 필요 눈금 힌트
	var need_die: int = clampi(4 + t_eva - hit_power + int(player.get("hit_penalty", 0)), 1, DIE_SIDES)
	return {
		"min_dmg": min_dmg,
		"max_dmg": max_dmg,
		"avg_dmg": avg_dmg,
		"crit_chance_pct": 17,
		"need_die": need_die,
		"target_index": idx,
	}


## 실제 판정 순서: 선택한 적보다 민첩이 같거나 높으면 생존자가 먼저, 아니면 살아 있는 적들이 먼저 차례대로 움직인다.
## 처치된 적은 빠지고, 이름이 같은 적은 번호로 구분한다.
func get_turn_order_names() -> Array[String]:
	var names: Array[String] = []
	for i: int in range(enemies.size()):
		if bool(enemies[i].get("alive", false)) and int(enemies[i].get("hp", 0)) > 0:
			names.append(get_enemy_display_name(i))
	var target: Dictionary = get_selected_target()
	if target.is_empty() or int(player.get("agility", 2)) >= int(target.get("agility", 1)):
		names.push_front("생존자")
	else:
		names.append("생존자")
	return names


## 같은 이름이 여럿이면 "좀비 2"처럼 번호를 붙인다.
func get_enemy_display_name(index: int) -> String:
	if index < 0 or index >= enemies.size():
		return ""
	var base_name: String = str(enemies[index].get("name", "적"))
	var order: int = 0
	var total: int = 0
	for i: int in range(enemies.size()):
		if str(enemies[i].get("name", "적")) == base_name:
			total += 1
			if i <= index:
				order += 1
	return "%s %d" % [base_name, order] if total > 1 else base_name


func _get_zero_ap_hp_penalty() -> int:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_zero_ap_hp_penalty"):
		return int(_game_state.call("get_zero_ap_hp_penalty"))
	return ZERO_AP_HP_PENALTY


func apply_combat_entry_cost() -> Dictionary:
	if _entry_cost_applied:
		return {
			"ok": false,
			"reason": &"already_applied",
			"ap_spent": _total_ap_spent,
			"hp_penalty": _total_hp_penalty,
		}
	var ap_spent: int = 0
	var hp_penalty: int = 0
	if _game_state != null and is_instance_valid(_game_state):
		var cur_ap: int = int(_game_state.get("current_ap")) if _game_state.get("current_ap") != null else 0
		if cur_ap >= ENTRY_AP_COST and _game_state.has_method("consume_ap") and bool(_game_state.call("consume_ap", ENTRY_AP_COST)):
			ap_spent = ENTRY_AP_COST
			player["ap"] = maxi(0, cur_ap - ENTRY_AP_COST)
		else:
			var before_hp: int = int(player["hp"])
			var after_hp: int = maxi(0, before_hp - _get_zero_ap_hp_penalty())
			hp_penalty = maxi(0, before_hp - after_hp)
			player["hp"] = after_hp
			if _game_state.has_method("apply_vital_deltas"):
				_game_state.call("apply_vital_deltas", -_get_zero_ap_hp_penalty(), 0, 0, 0)
			# 이미 GameState HP에 즉시 차감되었으므로 _initial_player_hp도 동기화해 apply 시 이중 차감 방지
			_initial_player_hp = maxi(0, _initial_player_hp - hp_penalty)
	else:
		var local_ap: int = int(player.get("ap", 4))
		if local_ap >= ENTRY_AP_COST:
			player["ap"] = local_ap - ENTRY_AP_COST
			ap_spent = ENTRY_AP_COST
		else:
			var before_local: int = int(player["hp"])
			player["hp"] = maxi(0, before_local - _get_zero_ap_hp_penalty())
			hp_penalty = maxi(0, before_local - int(player["hp"]))
			_initial_player_hp = maxi(0, _initial_player_hp - hp_penalty)

	_entry_cost_applied = true
	_total_ap_spent += ap_spent
	_total_hp_penalty += hp_penalty
	if int(player["hp"]) <= 0:
		outcome = OUTCOME_DEFEAT
		_sync_hp_delta()
	_entry_cost_info = {
		"ok": true,
		"reason": &"",
		"ap_spent": ap_spent,
		"hp_penalty": hp_penalty,
		"player_hp": int(player["hp"]),
		"outcome": outcome,
	}
	return _entry_cost_info.duplicate(true)


## 지금까지의 행동 보고를 순서대로 담은 기록 (execute_action()의 반환값과 같은 모양)
func get_turn_log() -> Array[Dictionary]:
	return _turn_log.duplicate(true)


func get_entry_cost_info() -> Dictionary:
	return _entry_cost_info.duplicate(true)


## 순수 전투 액션 실행 진입점 (ATTACK / USE ITEM / FLEE; DEFEND 제외).
## - 전투 돌입 시 AP 1을 이미 소모했으므로, 전투 중 공격/도주/아이템 사용은 AP 소모 없이 주사위 굴림으로 판정한다.
func execute_action(action: StringName, options: Dictionary = {}) -> Dictionary:
	var norm_action: StringName = StringName(String(action).strip_edges().to_lower())
	if norm_action == &"unarmed_attack" or norm_action == &"weapon_attack":
		norm_action = ACTION_ATTACK

	if is_finished():
		return {
			"ok": false,
			"reason": &"combat_already_finished",
			"outcome": outcome,
			"turn": turn_count,
		}

	if norm_action == ACTION_FOCUS:
		return _execute_focus_action()
	if norm_action == ACTION_REROLL:
		return _execute_reroll_action()

	if norm_action != ACTION_ATTACK and norm_action != ACTION_DEFEND and norm_action != ACTION_USE_ITEM and norm_action != ACTION_FLEE:
		return {
			"ok": false,
			"reason": &"invalid_action",
			"outcome": outcome,
			"turn": turn_count,
		}

	if norm_action == ACTION_USE_ITEM:
		return _execute_use_item_action(options)

	if options.has("target_index"):
		select_target(int(options["target_index"]))

	var target: Dictionary = get_selected_target()
	if target.is_empty():
		outcome = OUTCOME_VICTORY
		return {
			"ok": false,
			"reason": &"no_alive_target",
			"outcome": outcome,
			"turn": turn_count,
		}

	# 전투 중 행동은 AP를 추가 소모하지 않고 주사위 굴림으로 판정한다.
	var ap_spent: int = 0
	var hp_penalty: int = 0

	turn_count += 1
	_failed_roll.clear()
	_vital_deltas["hunger"] = int(_vital_deltas["hunger"]) + DiceCombat.TURN_HUNGER_DELTA
	_vital_deltas["thirst"] = int(_vital_deltas["thirst"]) + DiceCombat.TURN_THIRST_DELTA

	var events: Array[Dictionary] = []
	var dice_snap: Dictionary = {}

	if norm_action == ACTION_FLEE:
		dice_snap = _resolve_flee(target, events)
	elif norm_action == ACTION_DEFEND:
		dice_snap = _resolve_defend_turn(events)
	else:
		var weapon_bonus: int = maxi(0, int(options.get("weapon_bonus", player.get("weapon_bonus", 0))))
		dice_snap = _resolve_attack_turn(target, weapon_bonus, events)

	_sync_hp_delta()
	_evaluate_end_state()

	if not is_finished():
		for e: Dictionary in enemies:
			if bool(e.get("alive", false)):
				e["next_intent"] = _pick_enemy_intent(StringName(e.get("id", "")))
				e.erase("interrupted")
		_retarget_if_dead()

	last_dice_snapshot = dice_snap.duplicate(true)
	var report: Dictionary = {
		"ok": true,
		"reason": &"",
		"turn": turn_count,
		"action": norm_action,
		"ap_spent": ap_spent,
		"hp_penalty": hp_penalty,
		"target_index": selected_target_index,
		"player_hp": int(player["hp"]),
		"alive_enemies": get_alive_enemy_count(),
		"outcome": outcome,
		"events": events,
		"dice": dice_snap,
	}
	_turn_log.append(report.duplicate(true))
	action_resolved.emit(report)
	if is_finished():
		session_ended.emit(get_result())
	return report


func _retarget_if_dead() -> void:
	if selected_target_index >= 0 and selected_target_index < enemies.size() and bool(enemies[selected_target_index].get("alive", false)):
		return
	var next_idx: int = _find_first_alive_enemy_index()
	if next_idx >= 0:
		selected_target_index = next_idx
		target_changed.emit(selected_target_index)


func _spend_ap(cost: int) -> bool:
	if get_available_ap() < cost:
		return false
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("consume_ap"):
		if not bool(_game_state.call("consume_ap", cost)):
			return false
	player["ap"] = maxi(0, int(player.get("ap", 0)) - cost)
	_total_ap_spent += cost
	return true


## 숨을 고르고 겨눈다: 다음에 굴리는 공격이나 도주 한 번의 보정이 오른다.
func _execute_focus_action() -> Dictionary:
	if get_focus_bonus() > 0:
		return {"ok": false, "reason": &"already_active", "outcome": outcome, "turn": turn_count}
	if not _spend_ap(FOCUS_AP_COST):
		return {"ok": false, "reason": &"not_enough_ap", "outcome": outcome, "turn": turn_count}
	player["focus_bonus"] = get_focus_value()
	return _log_report({
		"ok": true, "reason": &"", "turn": turn_count, "action": ACTION_FOCUS, "ap_spent": FOCUS_AP_COST, "hp_penalty": 0,
		"target_index": selected_target_index, "player_hp": int(player["hp"]), "alive_enemies": get_alive_enemy_count(),
		"outcome": outcome, "events": [], "dice": {},
	})


## 실패한 판정만 같은 보정으로 다시 굴린다. 보고서의 action은 원래 행동이고 is_reroll이 붙는다.
func _execute_reroll_action() -> Dictionary:
	if _failed_roll.is_empty():
		return {"ok": false, "reason": &"nothing_to_reroll", "outcome": outcome, "turn": turn_count}
	var cost: int = get_reroll_cost()
	if not _spend_ap(cost):
		return {"ok": false, "reason": &"not_enough_ap", "outcome": outcome, "turn": turn_count}
	_reroll_count += 1
	var failed: Dictionary = _failed_roll.duplicate(true)
	_failed_roll.clear()
	var target_index: int = int(failed["target_index"])
	var target: Dictionary = enemies[target_index]
	var events: Array[Dictionary] = []
	var dice_snap: Dictionary = {}
	if failed["action"] == ACTION_FLEE:
		dice_snap = _roll_flee(target_index, failed["spec"], events)
	else:
		dice_snap = _roll_player_attack(target, target_index, failed["spec"], events, true, false) # 적이 이미 움직였으므로 다음 예고는 저지하지 않는다
	events[0]["is_reroll"] = true
	_evaluate_end_state()
	if not is_finished():
		_retarget_if_dead()
	last_dice_snapshot = dice_snap.duplicate(true)
	var report: Dictionary = _log_report({
		"ok": true, "reason": &"", "turn": turn_count, "action": failed["action"], "is_reroll": true, "ap_spent": cost, "hp_penalty": 0,
		"target_index": target_index, "player_hp": int(player["hp"]), "alive_enemies": get_alive_enemy_count(),
		"outcome": outcome, "events": events, "dice": dice_snap,
	})
	if is_finished():
		session_ended.emit(get_result())
	return report


func _log_report(report: Dictionary) -> Dictionary:
	_turn_log.append(report.duplicate(true))
	action_resolved.emit(report)
	return report


func _execute_use_item_action(options: Dictionary) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		return {"ok": false, "reason": &"missing_game_state", "outcome": outcome, "turn": turn_count}
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script == null:
		return {"ok": false, "reason": &"missing_foraging_system", "outcome": outcome, "turn": turn_count}
	var f_inst: RefCounted = foraging_script.new(null, _game_state, -1) as RefCounted
	if f_inst == null:
		return {"ok": false, "reason": &"missing_foraging_system", "outcome": outcome, "turn": turn_count}

	var card_index: int = int(options.get("card_index", -1))
	var cards: Array = _game_state.call("get_cards") as Array
	if card_index < 0: # 고르지 않았으면 싸우면서 쓸 수 있는 첫 물건
		card_index = cards.find_custom(func(c: Dictionary) -> bool: return foraging_script.is_card_usable(c) and foraging_script.get_field_effect(c).is_empty() and not foraging_script.is_pastime(c))
		if card_index < 0:
			return {"ok": false, "reason": &"no_usable_item", "outcome": outcome, "turn": turn_count}
	if card_index < cards.size():
		var flee_pct: int = int((foraging_script.call("get_combat_effect", cards[card_index]) as Dictionary).get("flee_pct", 0))
		if bool(foraging_script.call("is_pastime", cards[card_index])):
			return {"ok": false, "reason": &"no_usable_item", "outcome": outcome, "turn": turn_count}
		if flee_pct > 0:
			return _use_flee_item(card_index, cards[card_index] as Dictionary, flee_pct, foraging_script)
	var res_v: Variant = f_inst.call("use_card_at", card_index, _game_state)
	if not (res_v is Dictionary) or not bool((res_v as Dictionary).get("ok", false)):
		return {"ok": false, "reason": &"no_usable_item", "outcome": outcome, "turn": turn_count}

	var use_res: Dictionary = res_v as Dictionary
	var card_dict: Dictionary = use_res.get("card", {}) as Dictionary
	var effect_dict: Dictionary = use_res.get("effect", {}) as Dictionary
	var delta_dict: Dictionary = effect_dict.get("delta", {}) as Dictionary
	var hp_gain: int = int(delta_dict.get("hp", 0))
	if hp_gain != 0:
		player["hp"] = clampi(int(player["hp"]) + hp_gain, 0, int(player["max_hp"]))
		_initial_player_hp = clampi(_initial_player_hp + hp_gain, 0, int(player["max_hp"]))
	if _game_state.has_method("record_consumable_use"):
		_game_state.call("record_consumable_use", card_dict, effect_dict)

	var item_label: String = str(foraging_script.call("get_item_label", card_dict, false)) if foraging_script.has_method("get_item_label") else str(card_dict.get("id", "아이템"))
	var dice_snap: Dictionary = {
		"action": ACTION_USE_ITEM,
		"item_id": str(card_dict.get("id", "")),
		"item_label": item_label,
		"delta": delta_dict.duplicate(true),
		"player_die": 0,
		"enemy_die": 0,
		"damage_die": 0,
		"hit": true,
		"summary": "아이템 사용: %s (AP 0)" % item_label,
	}
	last_dice_snapshot = dice_snap.duplicate(true)
	var report: Dictionary = {
		"ok": true,
		"reason": &"",
		"turn": turn_count,
		"action": ACTION_USE_ITEM,
		"ap_spent": 0,
		"hp_penalty": 0,
		"item_card": card_dict,
		"item_label": item_label,
		"player_hp": int(player["hp"]),
		"outcome": outcome,
		"events": [{"actor": &"player", "action": ACTION_USE_ITEM, "item_label": item_label, "delta": delta_dict}],
		"dice": dice_snap,
	}
	_turn_log.append(report.duplicate(true))
	action_resolved.emit(report)
	return report


## 연막탄류: 1장을 쓰고 이번 전투 동안 도주율을 올린다. 효과가 이미 있으면 소모하지 않는다.
func _use_flee_item(card_index: int, card: Dictionary, flee_pct: int, foraging_script: Variant) -> Dictionary:
	if int(player.get("item_flee_bonus_pct", 0)) >= flee_pct:
		return {"ok": false, "reason": &"already_active", "outcome": outcome, "turn": turn_count}
	if not bool((foraging_script.call("get_combat_effect", card) as Dictionary).get("reusable", false)):
		_game_state.call("remove_card_at", card_index)
	player["item_flee_bonus_pct"] = flee_pct
	var item_label: String = str(foraging_script.call("get_item_label", card, false))
	last_dice_snapshot = {
		"action": ACTION_USE_ITEM,
		"item_id": str(card.get("id", "")),
		"item_label": item_label,
		"player_die": 0,
		"enemy_die": 0,
		"damage_die": 0,
		"hit": true,
		"summary": "%s 사용: 이번 전투 동안 도주율 +%d%%p (AP 0)" % [item_label, flee_pct],
	}
	var report: Dictionary = {
		"ok": true,
		"reason": &"",
		"turn": turn_count,
		"action": ACTION_USE_ITEM,
		"ap_spent": 0,
		"hp_penalty": 0,
		"item_card": card,
		"item_label": item_label,
		"flee_bonus_pct": flee_pct,
		"player_hp": int(player["hp"]),
		"outcome": outcome,
		"events": [{"actor": &"player", "action": ACTION_USE_ITEM, "item_label": item_label, "flee_pct": flee_pct}],
		"dice": last_dice_snapshot.duplicate(true),
	}
	_turn_log.append(report.duplicate(true))
	action_resolved.emit(report)
	return report


func _consume_action_ap_or_hp() -> Dictionary:
	var ap_spent: int = 0
	var hp_penalty: int = 0
	if _game_state != null and is_instance_valid(_game_state):
		var cur_ap: int = int(_game_state.get("current_ap")) if _game_state.get("current_ap") != null else 0
		if cur_ap >= ACTION_AP_COST and _game_state.has_method("consume_ap") and bool(_game_state.call("consume_ap", ACTION_AP_COST)):
			ap_spent = ACTION_AP_COST
		else:
			var before_hp: int = int(player["hp"])
			var after_hp: int = maxi(0, before_hp - _get_zero_ap_hp_penalty())
			hp_penalty = maxi(0, before_hp - after_hp)
			player["hp"] = after_hp
			if _game_state.has_method("apply_vital_deltas"):
				_game_state.call("apply_vital_deltas", -_get_zero_ap_hp_penalty(), 0, 0, 0)
			# 이미 GameState HP에 즉시 차감되었으므로 _initial_player_hp도 동기화해 apply 시 이중 차감 방지
			_initial_player_hp = maxi(0, _initial_player_hp - hp_penalty)
	else:
		# GameState 없는 순수 단위 테스트 시 player["ap"]로 시뮬레이션
		var local_ap: int = int(player.get("ap", 4))
		if local_ap >= ACTION_AP_COST:
			player["ap"] = local_ap - ACTION_AP_COST
			ap_spent = ACTION_AP_COST
		else:
			var before_local: int = int(player["hp"])
			player["hp"] = maxi(0, before_local - _get_zero_ap_hp_penalty())
			hp_penalty = maxi(0, before_local - int(player["hp"]))
	_total_ap_spent += ap_spent
	_total_hp_penalty += hp_penalty
	return {"ap_spent": ap_spent, "hp_penalty": hp_penalty}


func _resolve_defend_turn(events: Array[Dictionary]) -> Dictionary:
	player["guarding"] = true
	events.append({
		"actor": &"player",
		"action": ACTION_DEFEND,
		"damage_cut_pct": 50,
		"counter_hit": DEFEND_COUNTER_HIT_BONUS,
		"counter_damage": DEFEND_COUNTER_DAMAGE_BONUS,
	})
	_resolve_alive_enemies_counter(events)
	player["guarding"] = false
	if int(player["hp"]) > 0:
		player["counter_hit_bonus"] = DEFEND_COUNTER_HIT_BONUS
		player["counter_damage_bonus"] = DEFEND_COUNTER_DAMAGE_BONUS
	return {
		"action": ACTION_DEFEND,
		"hit": true,
		"player_die": 0,
		"enemy_die": 0,
		"damage_die": 0,
		"damage": 0,
		"summary": "방어 태세: 이번 턴 피해 -50%%, 다음 공격 명중+%d·피해+%d" % [DEFEND_COUNTER_HIT_BONUS, DEFEND_COUNTER_DAMAGE_BONUS],
	}


func _resolve_attack_turn(target: Dictionary, weapon_bonus: int, events: Array[Dictionary]) -> Dictionary:
	var player_first: bool = int(player.get("agility", 2)) >= int(target.get("agility", 1))
	var p_snap: Dictionary = {}
	if player_first:
		p_snap = _do_player_attack(target, weapon_bonus, events, true)
		_resolve_alive_enemies_counter(events)
	else:
		_resolve_alive_enemies_counter(events)
		if int(player["hp"]) > 0:
			p_snap = _do_player_attack(target, weapon_bonus, events, false)
		else:
			p_snap = {
				"action": ACTION_ATTACK,
				"hit": false,
				"player_die": 0,
				"enemy_die": 0,
				"damage_die": 0,
				"damage": 0,
				"summary": "적 선공에 쓰러짐",
			}
	return p_snap


func _do_player_attack(target: Dictionary, weapon_bonus: int, events: Array[Dictionary], can_interrupt: bool = true) -> Dictionary:
	var spec: Dictionary = get_attack_spec(target, weapon_bonus)
	player["first_shot_bonus"] = 0
	player["first_attack_bonus"] = 0 # 언덕을 먼저 차지한 이점은 첫 공격 한 번뿐이다
	player["focus_bonus"] = 0
	player["counter_hit_bonus"] = 0
	player["counter_damage_bonus"] = 0
	var target_index: int = selected_target_index
	var snap: Dictionary = _roll_player_attack(target, target_index, spec, events, false, can_interrupt)
	_resolve_companions(target_index, events)
	if not bool(snap["hit"]) and int(target["hp"]) > 0: # 동료가 쓰러뜨렸으면 다시 굴릴 것이 없다
		_failed_roll = {"action": ACTION_ATTACK, "target_index": target_index, "spec": spec}
	return snap


## 동료들이 내가 노린 적을 돕는다. 주사위 없이 정해진 피해를 주고, 그 적이 쓰러지면 다음 적을 노린다.
func _resolve_companions(target_index: int, events: Array[Dictionary]) -> void:
	for hit: Dictionary in CompanionSystem.get_combat_hits(_game_state):
		var index: int = target_index if int(enemies[target_index]["hp"]) > 0 else _find_first_alive_enemy_index()
		if index < 0:
			return
		var target: Dictionary = enemies[index]
		target["hp"] = maxi(0, int(target["hp"]) - int(hit["damage"]))
		if int(target["hp"]) <= 0:
			target["alive"] = false
		events.append({"actor": &"companion", "action": &"assist", "companion": hit["id"], "target_index": index, "target_name": str(target.get("name", "적")), "hit": true, "damage": int(hit["damage"]), "target_hp": int(target["hp"])})


func _roll_player_attack(target: Dictionary, target_index: int, spec: Dictionary, events: Array[Dictionary], is_reroll: bool = false, can_interrupt: bool = true) -> Dictionary:
	var hit_die: int = _roll_die()
	var evade_die: int = _roll_die()
	var hit_power: int = _sum_mods(spec["mods"])
	var evade_power: int = _sum_mods(spec["foe_mods"])
	var atk_total: int = hit_die + hit_power
	var eva_total: int = evade_die + evade_power
	var hit: bool = atk_total >= eva_total
	var dmg_die: int = 0
	var dmg: int = 0
	var interrupted: bool = false
	var interrupted_intent: StringName = &""
	if hit:
		dmg_die = _roll_die()
		dmg = maxi(1, dmg_die + int(spec["power"]) - int(spec["defense"]))
		target["hp"] = maxi(0, int(target["hp"]) - dmg)
		if int(target["hp"]) <= 0:
			target["alive"] = false
		elif can_interrupt:
			var prev_intent: StringName = StringName(target.get("next_intent", DiceCombat.INTENT_STRIKE))
			if prev_intent == DiceCombat.INTENT_HEAVY_STRIKE or prev_intent == DiceCombat.INTENT_BITE:
				target["next_intent"] = DiceCombat.INTENT_STRIKE
				target["interrupted"] = true
				interrupted = true
				interrupted_intent = prev_intent

	var ev: Dictionary = {
		"actor": &"player",
		"action": DiceCombat.ACTION_WEAPON if int(spec["weapon_bonus"]) > 0 else DiceCombat.ACTION_UNARMED,
		"target_index": target_index,
		"target_name": str(target.get("name", "적")),
		"hit": hit,
		"hit_die": hit_die,
		"evade_die": evade_die,
		"attack_total": atk_total,
		"evade_total": eva_total,
		"damage_die": dmg_die,
		"damage": dmg,
		"target_hp": int(target["hp"]),
		"mods": spec["mods"],
		"foe_mods": spec["foe_mods"],
		"power": int(spec["power"]),
		"defense": int(spec["defense"]),
		"interrupted": interrupted,
		"interrupted_intent": interrupted_intent,
	}
	events.append(ev)

	var summary: String = (
		"명중! d6(%d)+%d vs d6(%d)+%d → 피해 %d" % [
			hit_die, hit_power,
			evade_die, evade_power,
			dmg,
		]
		if hit
		else "빗나감 · d6(%d)+%d vs d6(%d)+%d" % [
			hit_die, hit_power,
			evade_die, evade_power,
		]
	)
	if bool(spec["is_firing"]):
		if hit:
			_splash_damage(target, dmg, int(spec["splash_pct"]), events)
		if not is_reroll: # 다시 굴리는 것은 같은 한 발이라 탄약과 소음이 더 들지 않는다
			var gun: Dictionary = _game_state.call("get_combat_weapon") as Dictionary
			gun_shots.append(int(_game_state.call("get_shot_noise", str(gun["id"]))))
			_wear_gear(&"wear_combat_weapon", 1) # 총은 빗나가도 탄약을 쓴다. 근력 경험은 주지 않는다
	elif hit:
		_add_growth(&"melee_hit")
		var save_pct: int = _get_relic_effect("wear_save_pct")
		if save_pct <= 0 or _rng.randi_range(1, 100) > save_pct:
			_wear_gear(&"wear_combat_weapon", 1 + _get_relic_effect("extra_wear"))
	return {
		"action": ACTION_ATTACK,
		"hit": hit,
		"player_die": hit_die,
		"enemy_die": evade_die,
		"attack_total": atk_total,
		"evade_total": eva_total,
		"damage_die": dmg_die,
		"damage": dmg,
		"mods": spec["mods"],
		"foe_mods": spec["foe_mods"],
		"target_name": str(target.get("name", "적")),
		"summary": summary,
	}


func _is_firing() -> bool:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_combat_weapon"):
		return false
	var weapon: Dictionary = _game_state.call("get_combat_weapon") as Dictionary
	return bool(_game_state.call("is_firearm", str(weapon.get("id", "")))) and not bool(_game_state.call("is_empty_firearm", weapon))


## 산탄총은 겨눈 적 말고도 살아 있는 적 모두에게 피해의 일부를 준다.
func _splash_damage(target: Dictionary, damage: int, splash_pct: int, events: Array[Dictionary]) -> void:
	if splash_pct <= 0:
		return
	for i: int in range(enemies.size()):
		var enemy: Dictionary = enemies[i]
		if is_same(enemy, target) or not bool(enemy.get("alive", false)):
			continue
		var splash: int = maxi(1, damage * splash_pct / 100)
		enemy["hp"] = maxi(0, int(enemy["hp"]) - splash)
		enemy["alive"] = int(enemy["hp"]) > 0
		events.append({"actor": &"player", "action": &"splash", "target_index": i, "target_name": str(enemy.get("name", "적")), "hit": true, "damage": splash, "target_hp": int(enemy["hp"])})


## 무기는 맞힐 때마다("wear_combat_weapon"), 방어구와 헬멧은 맞을 때마다("wear_armor", "wear_helmet") amount만큼 닳는다. 무기가 부러지면 가방의 다음 무기나 맨손으로 이어서 싸운다.
func _wear_gear(method: StringName, amount: int = 1) -> void:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method(method):
		return
	var worn: Dictionary = _game_state.call(method, amount) as Dictionary
	if worn.is_empty():
		return
	worn["used"] = amount
	var index: int = gear_wear.rfind_custom(func(last: Dictionary) -> bool: return not bool(last["broken"]) and last["card"]["id"] == worn["card"]["id"] and maxi(0, int(last["left"]) - amount) == int(worn["left"]))
	if index >= 0:
		worn["used"] = int(gear_wear[index]["used"]) + mini(amount, int(gear_wear[index]["left"]))
		gear_wear[index] = worn
	else: # 처음 닳았거나 전투 중에 장비를 바꿨다
		gear_wear.append(worn)
	if bool(worn["broken"]) or int(worn["left"]) <= 0:
		sync_from_game_state()


## 전투에서 쓰는 무기의 공격력과 명중 보정을 맞춘다. 가방에 든 무기도 전투에서는 꺼내 쓴다.
func _sync_weapon() -> void:
	var weapon: Dictionary = _game_state.call("get_combat_weapon") as Dictionary if _game_state.has_method("get_combat_weapon") else {}
	player["hit_penalty"] = int(_game_state.call("get_weapon_hit_penalty", weapon)) if not weapon.is_empty() else 0
	player["weapon_bonus"] = 0
	var stats: Dictionary = _game_state.call("get_gear_stats", str(weapon.get("id", ""))) if _is_firing() else {}
	player["splash_pct"] = int(stats.get("splash_pct", 0))
	player["first_shot_bonus"] = int(stats.get("first_shot_bonus", 0)) if turn_count <= 0 else 0
	if weapon.is_empty():
		return
	var equipment: Dictionary = _game_state.call("get_equipment_bonuses") as Dictionary
	player["weapon_bonus"] = int(equipment.get("weapon_bonus", 0))
	if bool(_game_state.call("is_using_bag_weapon")):
		player["weapon_bonus"] += int(_game_state.call("get_gear_bonus", weapon, "weapon_bonus"))


func _discover(trait_id: String) -> void:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("discover_trait"):
		_game_state.call("discover_trait", trait_id)


## 들개는 살아 있는 들개나 무리 우두머리가 곁에 있으면 더 세게 문다.
func get_enemy_attack(enemy: Dictionary) -> int:
	var attack: int = int(enemy["attack"])
	if StringName(enemy.get("id", "")) == &"zombie":
		return maxi(mini(1, attack), attack - _get_relic_effect("zombie_attack_cut"))
	if StringName(enemy.get("id", "")) != &"feral_dog":
		return attack
	var pack_size: int = 0
	for other: Dictionary in enemies:
		if PACK_TYPES.has(StringName(other.get("id", ""))) and bool(other.get("alive", false)):
			pack_size += 1
	return attack + (PACK_ATTACK_BONUS if pack_size >= 2 else 0)


## 포위: 살아 있는 적이 둘 이상이면 한 체 늘 때마다 모든 적의 공격이 1 오른다. 한도는 난이도마다 다르다.
func get_surround_bonus() -> int:
	var limit: int = int(_game_state.call("get_surround_max")) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_surround_max") else SURROUND_MAX
	return clampi(get_alive_enemy_count() - 1, 0, limit)


## 살아 있는 약탈자가 있는 전투에서 도망쳤는지
func is_robbed_on_flee() -> bool:
	return outcome == OUTCOME_FLED and has_robber()


func has_robber() -> bool:
	return enemies.any(func(e: Dictionary) -> bool: return bool(e.get("alive", false)) and ROBBER_TYPES.has(StringName(e.get("id", ""))))


func _resolve_alive_enemies_counter(events: Array[Dictionary], extra_evade: int = 0) -> void:
	if first_strike: # 방어 태세로 기다렸다가 먼저 친다. 첫 반격이 없다
		first_strike = false
		return
	var enemy_index: int = -1
	for e: Dictionary in enemies:
		enemy_index += 1
		if int(player["hp"]) <= 0:
			break
		if not bool(e.get("alive", false)) or int(e.get("hp", 0)) <= 0:
			continue
		var intent: StringName = StringName(e.get("next_intent", DiceCombat.INTENT_STRIKE))
		if intent == DiceCombat.INTENT_GUARD:
			events.append({"actor": &"enemy", "enemy_index": enemy_index, "enemy_name": str(e.get("name", "적")), "action": intent, "hit": false, "damage": 0})
			continue
		var atk_bonus: int = -1 if intent == DiceCombat.INTENT_HEAVY_STRIKE else (1 if intent == DiceCombat.INTENT_BITE else 0)
		var dmg_bonus: int = 2 if intent == DiceCombat.INTENT_HEAVY_STRIKE else (1 if intent == DiceCombat.INTENT_BITE else 0)
		var str_bonus: int = 2 if intent == DiceCombat.INTENT_HEAVY_STRIKE else (3 if intent == DiceCombat.INTENT_BITE else 0)
		var hit_die: int = _roll_die()
		var eva_die: int = _roll_die()
		var surround: int = get_surround_bonus()
		var foe_attack: int = get_enemy_attack(e) + surround
		var extra: int = foe_attack - surround - int(e["attack"]) # 들개는 무리를 지으면 오르고, 좀비는 유물이 있으면 내린다
		var mods: Array[Dictionary] = _make_mods([[&"attack", int(e["attack"])], [&"pack" if extra > 0 else &"disguise", extra], [&"surround", surround], [intent, atk_bonus]])
		var my_mods: Array[Dictionary] = _make_mods([[&"agility", int(player["agility"])], [&"retreat", extra_evade]])
		var atk_total: int = hit_die + foe_attack + atk_bonus
		var eva_total: int = eva_die + int(player["agility"]) + extra_evade
		var hit: bool = atk_total >= eva_total
		var dmg_die: int = 0
		var dmg: int = 0
		var is_guarded: bool = bool(player.get("guarding", false))
		if hit:
			dmg_die = _roll_die()
			dmg = maxi(1, dmg_die + foe_attack + dmg_bonus - int(player["defense"]))
			if is_guarded:
				dmg = maxi(1, dmg / 2)
			player["hp"] = maxi(0, int(player["hp"]) - dmg)
			_vital_deltas["stress"] = int(_vital_deltas["stress"]) + int(e.get("stress_on_hit", 5)) + str_bonus
			_wear_gear(&"wear_armor")
			_wear_gear(&"wear_helmet")
		else:
			_add_growth(&"dodge")
		events.append({
			"actor": &"enemy",
			"enemy_index": enemy_index,
			"enemy_name": str(e.get("name", "적")),
			"action": intent,
			"hit": hit,
			"guarded": is_guarded,
			"hit_die": hit_die,
			"evade_die": eva_die,
			"attack_total": atk_total,
			"evade_total": eva_total,
			"damage_die": dmg_die,
			"damage": dmg,
			"target_hp": int(player["hp"]),
			"mods": mods,
			"foe_mods": my_mods,
			"power": foe_attack + dmg_bonus,
			"defense": int(player["defense"]),
		})


func _resolve_flee(target: Dictionary, events: Array[Dictionary]) -> Dictionary:
	var target_index: int = selected_target_index
	var spec: Dictionary = {
		"mods": _make_mods([[&"base", 1], [&"agility", int(player["agility"])], [&"foe_speed", int(target.get("flee_modifier", 0))], [&"focus", get_focus_bonus()]]),
		"foe_mods": _make_mods([[&"agility", int(target["agility"])]]),
		# 유물·연막탄 보너스: 주사위 도주가 실패하면 한 번 더 기회를 줘 표시된 도주율과 실제 확률을 맞춘다.
		"retry_pct": int(compute_flee_chance(target_index).get("retry_pct", 0)),
	}
	player["focus_bonus"] = 0
	var snap: Dictionary = _roll_flee(target_index, spec, events)
	if not bool(snap["escaped"]):
		_failed_roll = {"action": ACTION_FLEE, "target_index": target_index, "spec": spec}
		_resolve_alive_enemies_counter(events, 1)
	return snap


func _roll_flee(target_index: int, spec: Dictionary, events: Array[Dictionary]) -> Dictionary:
	var flee_die: int = _roll_die()
	var pursuit_die: int = _roll_die()
	var flee_power: int = _sum_mods(spec["mods"])
	var pursuit_power: int = _sum_mods(spec["foe_mods"])
	var flee_total: int = flee_die + flee_power
	var pursuit_total: int = pursuit_die + pursuit_power
	var escaped: bool = flee_total >= pursuit_total
	var retry_pct: int = int(spec["retry_pct"])
	if not escaped and retry_pct > 0:
		escaped = _rng.randi_range(1, 100) <= retry_pct
	events.append({
		"actor": &"player",
		"action": ACTION_FLEE,
		"target_index": target_index,
		"escaped": escaped,
		"flee_die": flee_die,
		"pursuit_die": pursuit_die,
		"flee_total": flee_total,
		"pursuit_total": pursuit_total,
		"mods": spec["mods"],
		"foe_mods": spec["foe_mods"],
	})
	if escaped:
		outcome = OUTCOME_FLED
		_add_growth(&"flee")
		_vital_deltas["stress"] = int(_vital_deltas["stress"]) + DiceCombat.FLEE_SUCCESS_STRESS_DELTA

	return {
		"action": ACTION_FLEE,
		"hit": escaped,
		"escaped": escaped,
		"player_die": flee_die,
		"enemy_die": pursuit_die,
		"attack_total": flee_total,
		"evade_total": pursuit_total,
		"mods": spec["mods"],
		"foe_mods": spec["foe_mods"],
		"damage_die": 0,
		"damage": 0,
		"summary": "도주 %s! d6(%d)+%d vs d6(%d)+%d" % [
			"성공" if escaped else "실패(반격!)",
			flee_die, flee_power,
			pursuit_die, pursuit_power,
		],
	}


func _evaluate_end_state() -> void:
	if outcome != OUTCOME_ONGOING:
		return
	if int(player["hp"]) <= 0:
		outcome = OUTCOME_DEFEAT
	elif get_alive_enemy_count() <= 0:
		outcome = OUTCOME_VICTORY
		_reward_cards.clear()
		_feel_guilt()
		for e: Dictionary in enemies:
			var raw_r: Variant = e.get("reward_cards", [])
			if raw_r is Array:
				for item: Variant in (raw_r as Array):
					if item is Dictionary and not (item as Dictionary).is_empty():
						_reward_cards.append((item as Dictionary).duplicate(true))
			if ROBBER_TYPES.has(StringName(e.get("id", ""))):
				var loot_maker: RefCounted = load(FORAGING_SYSTEM_SCRIPT_PATH).new(null, _game_state, -1)
				_reward_cards.append(loot_maker.build_reward_card(ROBBER_LOOT_IDS[_rng.randi_range(0, ROBBER_LOOT_IDS.size() - 1)]))
				var weapon_id: String = _roll_robber_weapon()
				if not weapon_id.is_empty():
					_reward_cards.append(loot_maker.build_reward_card(weapon_id))
		for _i: int in range(loot_extra):
			var extra_maker: RefCounted = load(FORAGING_SYSTEM_SCRIPT_PATH).new(null, _game_state, -1)
			_reward_cards.append(extra_maker.build_reward_card(ROBBER_LOOT_IDS[_rng.randi_range(0, ROBBER_LOOT_IDS.size() - 1)]))


## 사람을 쓰러뜨리고 이기면 정신력이 떨어진다. 도망치면 죄책감은 없다.
func _feel_guilt() -> void:
	var people: int = enemies.filter(func(e: Dictionary) -> bool: return PERSON_TYPES.has(StringName(e.get("id", "")))).size()
	if people <= 0 or _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_guilt") or int(_game_state.call("get_balance", "guilt_sanity")) <= 0:
		return
	_guilt = {"people": people, "sanity": int(_game_state.call("get_guilt", people))}
	_vital_deltas["stress"] = int(_vital_deltas["stress"]) + int(_guilt["sanity"])


## 약탈자가 떨어뜨리는 무기. 없으면 빈 문자열.
func _roll_robber_weapon() -> String:
	var gear_pct: int = int(_game_state.call("get_gear_drop_pct")) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_gear_drop_pct") else 100
	if _rng.randf() >= ROBBER_WEAPON_CHANCE * float(gear_pct) / 100.0:
		return ""
	return ROBBER_WEAPON_WEIGHTS.keys()[_rng.rand_weighted(PackedFloat32Array(ROBBER_WEAPON_WEIGHTS.values()))]


func _sync_hp_delta() -> void:
	_vital_deltas["hp"] = int(player["hp"]) - _initial_player_hp


func get_result() -> Dictionary:
	var primary_enemy: Dictionary = enemies[0] if not enemies.is_empty() else {}
	var rewards_copy: Array[Dictionary] = []
	for c: Dictionary in _reward_cards:
		rewards_copy.append(c.duplicate(true))
	return {
		"finished": is_finished(),
		"outcome": outcome,
		"turns": turn_count,
		"enemy_id": str(primary_enemy.get("id", "zombie")),
		"enemy_name": str(primary_enemy.get("name", "적")),
		"enemy_threat_level": primary_enemy.get("threat_level", DiceCombat.THREAT_LOW),
		"enemy_threat_label": str(primary_enemy.get("threat_label", "낮음")),
		"enemies": enemies.duplicate(true),
		"player_hp": int(player["hp"]),
		"guilt": _guilt.duplicate(),
		"vital_deltas": _vital_deltas.duplicate(true),
		"reward_cards": rewards_copy,
		"consumed_card_ids": _consumed_card_ids.duplicate(),
		"gear_wear": gear_wear.duplicate(true),
		"gun_shots": gun_shots.duplicate(),
		"ap_spent": _total_ap_spent,
		"hp_penalty": _total_hp_penalty,
		"log": _turn_log.duplicate(true),
	}


func apply_to_game_state(
	game_state_override: Node = null,
	allow_overflow: bool = true,
	defer_rewards: bool = true
) -> Dictionary:
	if not is_finished():
		return {"ok": false, "reason": &"combat_not_finished", "outcome": outcome}
	if _result_applied:
		return {"ok": false, "reason": &"already_applied", "outcome": outcome}
	var state: Node = game_state_override if (game_state_override != null and is_instance_valid(game_state_override)) else _game_state
	if state == null or not is_instance_valid(state) or not state.has_method("apply_vital_deltas"):
		return {"ok": false, "reason": &"missing_game_state", "outcome": outcome}

	state.call(
		"apply_vital_deltas",
		int(_vital_deltas.get("hp", 0)),
		int(_vital_deltas.get("stress", 0)),
		int(_vital_deltas.get("hunger", 0)),
		int(_vital_deltas.get("thirst", 0))
	)

	if state.has_method("gain_stat_exp"):
		for stat_name: String in _growth_exp:
			state.call("gain_stat_exp", stat_name, int(_growth_exp[stat_name]))

	var added_cards: Array[Dictionary] = []
	var skipped_cards: Array[Dictionary] = []
	var deferred_rewards: Array[Dictionary] = []
	if outcome == OUTCOME_VICTORY:
		if defer_rewards:
			for c: Dictionary in _reward_cards:
				deferred_rewards.append(c.duplicate(true))
		elif state.has_method("add_card"):
			for c: Dictionary in _reward_cards:
				if bool(state.call("add_card", c, allow_overflow)):
					added_cards.append(c.duplicate(true))
				else:
					skipped_cards.append(c.duplicate(true))

	var added_relic: Dictionary = {}
	if outcome == OUTCOME_VICTORY and state.has_method("try_grant_combat_relic"):
		for e: Dictionary in enemies:
			added_relic = state.call("try_grant_combat_relic", StringName(e.get("threat_level", DiceCombat.THREAT_LOW)), _rng) as Dictionary
			if not added_relic.is_empty():
				break

	# 적 도감 조우/처치 기록 연동
	if state.has_method("record_enemy_intel"):
		for e: Dictionary in enemies:
			var defeated_flag: bool = (not bool(e.get("alive", true))) or outcome == OUTCOME_VICTORY
			state.call("record_enemy_intel", str(e.get("id", "")), defeated_flag)

	for e: Dictionary in enemies:
		if ROBBER_TYPES.has(StringName(e.get("id", ""))) and (outcome == OUTCOME_VICTORY or is_robbed_on_flee()):
			_discover("rob:%s" % e["id"])
	if not _guilt.is_empty():
		_discover("guilt")

	_result_applied = true
	var primary_enemy: Dictionary = enemies[0] if not enemies.is_empty() else {}
	return {
		"ok": true,
		"reason": &"",
		"outcome": outcome,
		"is_alive": bool(state.call("is_alive")) if state.has_method("is_alive") else (int(state.get("hp")) > 0),
		"enemy_name": str(primary_enemy.get("name", "적")),
		"enemy_threat_level": primary_enemy.get("threat_level", DiceCombat.THREAT_LOW),
		"enemy_threat_label": str(primary_enemy.get("threat_label", "낮음")),
		"vital_deltas": _vital_deltas.duplicate(true),
		"added_cards": added_cards,
		"skipped_cards": skipped_cards,
		"deferred_reward_cards": deferred_rewards,
		"added_relic": added_relic,
		"consumed_card_ids": _consumed_card_ids.duplicate(),
		"ap_spent": _total_ap_spent,
		"hp_penalty": _total_hp_penalty,
	}


func _setup_player(player_config: Dictionary) -> void:
	player = DiceCombat.DEFAULT_PLAYER_STATS.duplicate(true)
	player["ap"] = 4
	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.get("max_hp") != null:
			player["max_hp"] = maxi(1, int(_game_state.get("max_hp")))
		if _game_state.get("hp") != null:
			player["hp"] = clampi(int(_game_state.get("hp")), 0, int(player["max_hp"]))
		if _game_state.get("current_ap") != null:
			player["ap"] = maxi(0, int(_game_state.get("current_ap")))
		if _game_state.has_method("get_effective_stat"):
			player["agility"] = maxi(0, int(_game_state.call("get_effective_stat", "agility")))
			var str_eff: int = int(_game_state.call("get_effective_stat", "strength"))
			player["attack"] = maxi(1, 1 + str_eff + _get_camp_attack())
		if _game_state.has_method("get_equipment_bonuses"):
			var eq_b: Dictionary = _game_state.call("get_equipment_bonuses") as Dictionary
			_sync_weapon()
			player["defense"] = int(player.get("defense", 1)) + int(eq_b.get("defense_bonus", 0)) + _get_relic_defense() + _get_shelter_defense()
			# 장비 민첩은 get_effective_stat("agility")에 이미 포함된다.
		player["flee_bonus_pct"] = DiceCombat.get_flee_bonus_pct(_game_state)
	for k: Variant in player_config.keys():
		if k == "weapon_bonus":
			player[k] = maxi(int(player.get("weapon_bonus", 0)), int(player_config[k]))
		else:
			player[k] = player_config[k]
	player["max_hp"] = maxi(1, int(player.get("max_hp", 100)))
	player["hp"] = clampi(int(player.get("hp", player["max_hp"])), 0, int(player["max_hp"]))
	_initial_player_hp = int(player["hp"])
	if _initial_player_hp <= 0:
		outcome = OUTCOME_DEFEAT


## 숨다가 들키면 적이 먼저 친다
func resolve_ambush() -> void:
	if outcome != OUTCOME_ONGOING:
		return
	var events: Array[Dictionary] = []
	_resolve_alive_enemies_counter(events)
	_sync_hp_delta()
	_evaluate_end_state()


func _add_growth(action: StringName) -> void:
	var spec: Dictionary = StatGrowth.get_action(action)
	var stat_name: String = spec["stat"]
	_growth_exp[stat_name] = int(_growth_exp.get(stat_name, 0)) + int(spec["exp"])


func _get_camp_attack() -> int:
	return int(_game_state.call("get_camp_attack")) if _game_state.has_method("get_camp_attack") else 0


func _get_relic_defense() -> int:
	return int(_game_state.call("get_relic_effect", "defense_bonus")) if _game_state.has_method("get_relic_effect") else 0


## 거점 안에서 싸우면 방어가 오른다.
func _get_shelter_defense() -> int:
	return int(_game_state.call("get_shelter_defense")) if _game_state.has_method("get_shelter_defense") else 0


## 전투 중 공유 인벤토리(배낭)에서 아이템 사용/장비 변경 시 세션 전투 수치를 즉시 동기화한다.
func sync_from_game_state(hp_delta_applied: int = 0) -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		return
	if hp_delta_applied != 0:
		player["hp"] = clampi(int(player.get("hp", 0)) + hp_delta_applied, 0, int(player.get("max_hp", 100)))
		_initial_player_hp = clampi(_initial_player_hp + hp_delta_applied, 0, int(player.get("max_hp", 100)))
		_sync_hp_delta()
	var base_def: int = int(DiceCombat.DEFAULT_PLAYER_STATS.get("defense", 1))
	var base_agi: int = int(DiceCombat.DEFAULT_PLAYER_STATS.get("agility", 2))
	if _game_state.has_method("get_effective_stat"):
		base_agi = maxi(0, int(_game_state.call("get_effective_stat", "agility")))
		var str_eff: int = int(_game_state.call("get_effective_stat", "strength"))
		player["attack"] = maxi(1, 1 + str_eff + _get_camp_attack())
	if _game_state.has_method("get_equipment_bonuses"):
		var eq_b: Dictionary = _game_state.call("get_equipment_bonuses") as Dictionary
		_sync_weapon()
		player["defense"] = base_def + int(eq_b.get("defense_bonus", 0)) + _get_relic_defense() + _get_shelter_defense()
	player["agility"] = base_agi
	player["flee_bonus_pct"] = DiceCombat.get_flee_bonus_pct(_game_state)


func _setup_enemies(enemy_configs: Array) -> void:
	enemies.clear()
	var configs: Array = enemy_configs if not enemy_configs.is_empty() else [{"preset": &"zombie"}]
	var scale_day: int = 1
	if _game_state != null and is_instance_valid(_game_state) and _game_state.get("day") != null:
		scale_day = maxi(1, int(_game_state.get("day")))

	for idx: int in range(configs.size()):
		var cfg: Dictionary = configs[idx] as Dictionary if configs[idx] is Dictionary else {"preset": StringName(str(configs[idx]))}
		var preset_id: StringName = StringName(cfg.get("preset", cfg.get("id", &"zombie")))
		var base: Dictionary = DiceCombat.get_enemy_preset(preset_id)
		if base.is_empty():
			base = DiceCombat.get_enemy_preset(&"zombie")
			preset_id = &"zombie"
		var eff_day: int = maxi(1, int(cfg.get("day", scale_day)))
		var apply_scaling: bool = bool(cfg.get("apply_day_scaling", true))
		var e: Dictionary = base.duplicate(true)
		for k: Variant in cfg.keys():
			if k == "preset" or k == "day" or k == "apply_day_scaling":
				continue
			e[k] = cfg[k]
		if apply_scaling and eff_day > 1:
			var sc: Dictionary = DiceCombat.get_day_combat_scaling(eff_day)
			if not cfg.has("hp") and not cfg.has("max_hp"):
				e["max_hp"] = int(e.get("max_hp", 14)) + int(sc.get("hp_bonus", 0))
				e["hp"] = int(e["max_hp"])
			if not cfg.has("attack"):
				e["attack"] = int(e.get("attack", 3)) + int(sc.get("attack_bonus", 0))
		DiceCombat.apply_difficulty_scaling(e, cfg, _game_state, eff_day)
		var threat: StringName = StringName(e.get("threat_level", DiceCombat.THREAT_LOW))
		var ring_spec: Dictionary = get_ring_spec_for_threat(threat)
		e["index"] = idx
		e["preset_id"] = preset_id
		e["id"] = str(e.get("id", String(preset_id)))
		e["max_hp"] = maxi(1, int(e.get("max_hp", 14)))
		e["hp"] = clampi(int(e.get("hp", e["max_hp"])), 0, int(e["max_hp"]))
		if int(cfg.get("hp_damage", 0)) > 0: # 덫이나 앞선 전투에서 다친 채로 만난 적
			e["hp"] = maxi(1, int(e["max_hp"]) - int(cfg["hp_damage"]))
		e["alive"] = int(e["hp"]) > 0
		e["threat_level"] = threat
		e["threat_label"] = str(ring_spec.get("label", "낮음"))
		e["ring_hex"] = str(ring_spec.get("ring_hex", "#2E7D4F"))
		e["ring_name"] = str(ring_spec.get("ring_name", "에메랄드 링"))
		e["ring_color"] = ring_spec.get("ring_color", Color(0.18, 0.49, 0.31, 1.0))
		e["next_intent"] = _pick_enemy_intent(StringName(e["id"]))
		enemies.append(e)


## 좀비와 거구는 몸을 사리지 않는다. 나머지는 네 번에 한 번꼴로 방어 태세를 잡는다. 물지 않는 적은 물어뜯기 대신 보통 공격을 한다.
func _pick_enemy_intent(enemy_id: StringName) -> StringName:
	var third: StringName = DiceCombat.INTENT_BITE if DiceCombat.BITER_TYPES.has(enemy_id) else DiceCombat.INTENT_STRIKE
	var intents: Array[StringName] = [DiceCombat.INTENT_STRIKE, DiceCombat.INTENT_HEAVY_STRIKE, third]
	if not RELENTLESS_TYPES.has(enemy_id):
		intents.append(DiceCombat.INTENT_GUARD)
	return intents[_rng.randi_range(0, intents.size() - 1)]


func _roll_die() -> int:
	if not _forced_rolls.is_empty():
		var val: int = int(_forced_rolls[0])
		_forced_rolls.remove_at(0)
		return clampi(val, 1, DIE_SIDES)
	return _rng.randi_range(1, DIE_SIDES)
