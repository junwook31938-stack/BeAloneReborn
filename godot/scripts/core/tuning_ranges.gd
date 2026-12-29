class_name TuningRanges
extends RefCounted
## 관리자 화면에서 바꿀 수 있는 값과 그 범위. 화면의 숫자 칸과 붙여 넣은 코드의 검사가 함께 읽는다.
## 경로의 형식은 Tuning과 같다. 범위는 저장하는 값 기준이다 (확률은 0~1).

const GameStateScript := preload("res://scripts/core/game_state.gd")
const MAX_LIST_ITEMS: int = 30
# [수치, 문구 키, 문구, 최소, 최대]
const ENEMY_STATS: Array = [["max_hp", "ui.dev.enemy_hp", "체력", 1, 200], ["attack", "ui.dev.enemy_attack", "공격력", 0, 40], ["defense", "ui.dev.enemy_defense", "방어력", 0, 40], ["agility", "ui.dev.enemy_agility", "민첩", 0, 20]]
# [수치, 문구 키, 문구, 최소, 최대, 나오는 칸(없으면 모든 칸)]
const GEAR_FIELDS: Array = [
	["weapon_bonus", "ui.dev.enemy_attack", "공격력", 1, 30, "weapon"], ["hit_penalty", "ui.dev.gear_hit", "명중에서 빼는 값", 0, 10, "weapon"],
	["first_shot_bonus", "ui.dev.gear_first_shot", "첫 공격 보너스", 0, 20, "firearm"], ["splash_pct", "ui.dev.gear_splash", "다른 적 피해(%)", 0, 100, "firearm"], ["reload_amount", "ui.dev.gear_reload", "탄약 상자당 발수", 1, 10, "firearm"],
	["defense_bonus", "ui.dev.enemy_defense", "방어력", 1, 20, "armor"], ["warmth", "ui.dev.gear_warmth", "보온(℃)", 0, 30, "armor"],
	["strength_bonus", "ui.stat.strength", "근력", -5, 5], ["agility_bonus", "ui.stat.agility", "민첩", -5, 5], ["investigation_bonus", "ui.stat.investigation", "조사", -5, 5], ["finesse_bonus", "ui.stat.finesse", "손재주", -5, 5],
	["vision_bonus", "ui.dev.gear_vision", "시야(칸)", 0, 5], ["flee_bonus_pct", "ui.derived.flee", "도주 확률", 0, 50],
]
const LOOT_TABLES: Dictionary = {"poi": ForagingSystem.POI_DROP_TABLES, "special": SpecialTiles.DROPS, "deep": SpecialTiles.DEEP_DROPS}
const ITEM_KEYS: Dictionary = {"hp": [-100, 100], "stress": [-100, 100], "hunger": [-100, 100], "thirst": [-100, 100], "infection": [-100, 100], "ap": [0, 10]} # 물건을 쓸 때 행동력은 늘기만 한다

const ROLL_KEYS: Dictionary = {"dc": [1, 15], "success_pct": [-1, 100]} # 판정 하나의 값. success_pct가 -1이면 주사위로 정한다


## 판정에 쓰는 스탯을 고르는 경로에서 쓸 수 있는 이름. 스탯 경로가 아니면 빈 배열. 빈 글은 "이벤트의 스탯을 그대로"라는 뜻이다.
static func get_stat_options(path: String) -> Array:
	var keys: PackedStringArray = path.split("/")
	if keys.size() == 5 and keys[0] == "event" and keys[4] == "grow_stat" and not _get_choice(keys.slice(1)).is_empty():
		return [""] + StatGrowth.STATS
	if keys[-1] != "stat":
		return []
	if keys.size() == 3 and keys[0] == "growth" and StatGrowth.ACTIONS.has(StringName(keys[1])):
		return StatGrowth.STATS
	if keys.size() == 3 and keys[0] == "check" and ForagingSystem.EVENT_CHECKS.has(keys[1]):
		return ForagingSystem.EVENT_STAT_LABELS.keys()
	if keys.size() == 3 and keys[0] == "roll" and EventRolls.get_base().has(keys[1]):
		return EventRolls.get_stats(keys[1])
	if keys.size() == 5 and keys[0] == "event" and _get_choice(keys.slice(1)).has("dc"):
		return [""] + ForagingSystem.EVENT_STAT_LABELS.keys()
	return []


## 화면의 값 = 저장하는 값 × 이 값. 확률은 100, 정신력은 화면에 보이는 부호로 적으려고 -1.
static func get_scale(path: String) -> float:
	var keys: PackedStringArray = path.split("/")
	if keys[0] == "event" and (keys[-1] in ["relic", "approach"] or (keys[-1] == "chance" and keys.size() == 6)):
		return 100.0
	return -1.0 if keys[-1] == "stress" else 1.0


## 표에 적힌 기본값: 숫자, 물건 목록, 스탯 이름. 표에 없으면 0이나 빈 값. BALANCE_PARAMS의 값은 난이도에 따라 달라져 GameState가 안다.
static func get_default(path: String) -> Variant:
	var parts: PackedStringArray = path.split("/")
	var keys: PackedStringArray = parts.slice(1)
	if parts[0] == "count":
		return ForagingSystem.get_default_count_chance("%s/%s" % [keys[0], keys[1]], keys[2], int(keys[3]))
	var tables: Dictionary = {
		"growth": StatGrowth.ACTIONS, "event": ForagingSystem.MAP_EVENTS, "check": ForagingSystem.EVENT_CHECKS, "roll": EventRolls.get_base(), "forage": ForagingSystem.FORAGE_TABLE, "scaling": ForagingSystem.DAY_SCALING,
		"enemy": DiceCombat.ENEMY_PRESETS, "enemy_share": HexGrid.ENEMY_SHARES, "gear": GameStateScript.GEAR_STATS, "item": ForagingSystem.get_item_deltas(),
	}
	tables.merge(LOOT_TABLES)
	var value: Variant = Tuning.read(tables[parts[0]], keys)
	if is_item_list(path):
		return [] if value == null else (value as Array).map(func(entry: Variant) -> String: return entry["id"] if entry is Dictionary else entry)
	if not get_stat_options(path).is_empty():
		return "" if value == null else value
	if value == null and keys[-1] == "allow_random" and parts[0] == "event":
		return 1 if ForagingSystem.is_event_random_default(StringName(keys[0])) else 0
	if value == null and keys[-1] == "grow_exp":
		return StatGrowth.EXP_CHECK_FAIL
	if value == null and keys[-1] == "success_pct":
		return EventRolls.NO_FIXED_PCT
	if value == null and keys[-1] == "reload_amount":
		return GameStateScript.get_max_durability(keys[0])
	return 0 if value == null else value


## [최소, 최대]. 이 버전에 없는 항목이면 빈 배열.
static func get_limits(path: String) -> Array:
	if GameStateScript.BALANCE_PARAMS.has(path):
		return [GameStateScript.BALANCE_PARAMS[path]["min"], GameStateScript.BALANCE_PARAMS[path]["max"]]
	var parts: PackedStringArray = path.split("/")
	var keys: PackedStringArray = parts.slice(1)
	var last: String = parts[-1]
	match [parts[0], keys.size()]:
		["growth", 2]:
			return [0, 50] if StatGrowth.ACTIONS.has(StringName(keys[0])) and last == "exp" else []
		["event", 2]:
			if ForagingSystem.MAP_EVENTS.has(keys[0]):
				if last == "weight":
					return [0, 200]
				if last == "allow_random":
					return [0, 1]
			return []
		["event", 4], ["event", 5]:
			return _get_choice_limits(keys)
		["check", 2]:
			return ROLL_KEYS.get(last, []) if ForagingSystem.EVENT_CHECKS.has(keys[0]) else []
		["roll", 2]:
			var is_missing_dc: bool = last == "dc" and not (EventRolls.get_base().get(keys[0], {}) as Dictionary).has("dc") # 생존자 무리의 목표는 survivor_dc다
			return ROLL_KEYS.get(last, []) if EventRolls.get_base().has(keys[0]) and not is_missing_dc else []
		["check", 3], ["roll", 3]:
			var rolls: Dictionary = ForagingSystem.EVENT_CHECKS if parts[0] == "check" else EventRolls.get_base()
			return [0, 10] if rolls.has(keys[0]) and keys[1] == "items" and (_is_item(last) or ItemKinds.is_kind(last)) else []
		["forage", 2]:
			return [0, 10] if _is_forageable(keys[0]) and last in ["ap_cost", "traces"] else []
		["forage", 3]:
			return [0, 999] if _is_forageable(keys[0]) and keys[1] == "drops" and _is_item(last) else []
		["poi", 2]:
			return [0, 999] if ForagingSystem.POI_DROP_TABLES.has(keys[0]) and _is_item(last) else []
		["special", 2]:
			return [0, 999] if SpecialTiles.DROPS.has(keys[0]) and _is_item(last) else []
		["deep", 2]:
			return [0, 999] if SpecialTiles.DEEP_DROPS.has(keys[0]) and _is_item(last) else []
		["count", 4]: # count/표/장소/물건/개수 = 한 번에 그만큼 나올 확률(%)
			var is_place: bool = _is_forageable(keys[1]) if keys[0] == "forage" else LOOT_TABLES.has(keys[0]) and (LOOT_TABLES[keys[0]] as Dictionary).has(keys[1])
			return [0, 100] if is_place and _is_item(keys[2]) and ForagingSystem.EXTRA_COUNTS.has(int(last)) and last == str(int(last)) else []
		["scaling", 2]:
			return [1, 100] if keys[0] == "start_day" and last in ["alert", "crisis"] else []
		["enemy", 2]:
			return _find_limits(ENEMY_STATS, last) if HexGrid.ENEMY_SHARES.has(keys[0]) else []
		["enemy_share", 1]:
			return [0, 1000] if HexGrid.ENEMY_SHARES.has(last) else []
		["gear", 2]:
			return _find_limits(get_gear_fields(keys[0]), last) if GameStateScript.GEAR_STATS.has(keys[0]) else []
		["item", 2]:
			return ITEM_KEYS.get(last, []) if ForagingSystem.get_item_deltas().has(keys[0]) else []
	return []


## 범위 안으로 옮기고, 소수를 쓰지 않는 항목은 반올림한다. 규칙이 정수로 읽는 값에 0.5가 들어가면 화면과 결과가 어긋난다.
static func fit(path: String, value: float) -> float:
	var limits: Array = get_limits(path)
	var is_fraction: bool = limits[1] is float
	if GameStateScript.BALANCE_PARAMS.has(path):
		is_fraction = float(GameStateScript.BALANCE_PARAMS[path]["step"]) < 1.0
	return clampf(value if is_fraction else roundf(value), limits[0], limits[1])


static func is_item_list(path: String) -> bool:
	var keys: PackedStringArray = path.split("/")
	if keys.size() == 3 and keys[0] == "enemy":
		return keys[2] == "reward_cards" and HexGrid.ENEMY_SHARES.has(keys[1])
	return keys.size() == 6 and keys[0] == "event" and keys[4] == "reward" and keys[5] in ["cards", "pool"] and not _get_choice(keys.slice(1)).is_empty()


## 이 장비에서 바꿀 수 있는 수치
static func get_gear_fields(id: String) -> Array:
	var kinds: Array = [GameStateScript.GEAR_STATS[id]["slot"]] + (["firearm"] if GameStateScript.is_firearm(id) else []) + (["armor"] if GameStateScript.is_protective({"id": id}) else [])
	return GEAR_FIELDS.filter(func(spec: Array) -> bool: return spec.size() <= 5 or kinds.has(spec[5]))


## keys = [이벤트, "choices", 선택지, ...]
static func _get_choice(keys: PackedStringArray) -> Dictionary:
	if keys[1] != "choices" or not ForagingSystem.MAP_EVENTS.has(keys[0]):
		return {}
	return (ForagingSystem.MAP_EVENTS[keys[0]]["choices"] as Dictionary).get(keys[2], {})


static func _get_choice_limits(keys: PackedStringArray) -> Array:
	var choice: Dictionary = _get_choice(keys)
	if choice.is_empty():
		return []
	if keys.size() == 4:
		if keys[3] == "grow_exp":
			return [0, 50]
		if keys[3] in ["items_any", "needs_any"]: # 1이면 목록 가운데 하나만 있으면 된다
			return [0, 1]
		if ROLL_KEYS.has(keys[3]): # 목표를 따로 갖지 않는 선택지는 "check/이벤트"의 값을 쓴다
			return ROLL_KEYS[keys[3]] if choice.has("dc") else []
		return [0.0, 1.0] if keys[3] in ["relic", "approach"] else []
	match keys[3]:
		"effect":
			if keys[4] == "noise":
				return [0, EventChoices.NOISE_LEVEL_MAX]
			return [-100, 100] if EventChoices.EFFECT_KEYS.has(keys[4]) else []
		"trap":
			return [0.0, 1.0] if choice.has("trap") and keys[4] == "chance" else []
		"items", "needs":
			return [0, 20] if _is_item(keys[4]) or ItemKinds.is_kind(keys[4]) else []
	return []


static func _find_limits(specs: Array, key: String) -> Array:
	for spec: Array in specs:
		if spec[0] == key:
			return [spec[3], spec[4]]
	return []


static func _is_item(id: String) -> bool:
	return ForagingSystem.load_items_table().has(id)


static func _is_forageable(terrain: String) -> bool:
	return bool((ForagingSystem.FORAGE_TABLE.get(terrain, {}) as Dictionary).get("forageable", false))
