class_name EventRolls
extends RefCounted
## 이벤트 판정의 설정(스탯, 목표, 고정 확률, 도움이 되는 물건)을 만드는 곳. 화면의 확률과 실제 굴림이 같은 설정을 읽는다.
## 맵 이벤트의 판정은 ForagingSystem.EVENT_CHECKS에 있고, 표에 없는 판정(엔딩 이야기, 동료, 사냥, 심층 수색)은 여기 모아 관리자 화면에서 함께 바꾼다.

const STAT_AUTO: String = "auto" # 심층 수색: 손재주와 조사 가운데 높은 쪽
const NO_FIXED_PCT: int = -1 # 고정 확률이 없으면 주사위로 정한다
const DEEP_PREFIX: String = "deep_"
const HUNT_PREFIX: String = "hunt_"
const HOOK_STATS: Array[String] = ["agility", "finesse"]

static var _base: Dictionary = {}


## {판정 id: {"title", "stat", "dc", "items"}}. 생존자 무리의 목표는 BALANCE_PARAMS의 survivor_dc라서 여기에는 없다.
static func get_base() -> Dictionary:
	if _base.is_empty():
		for story: Dictionary in [EndingSystem.STORY_EVENTS, CompanionSystem.EVENTS]:
			for id: StringName in story:
				if (story[id] as Dictionary).has("check"):
					_base[id] = {"title": story[id]["title"], "stat": story[id]["check"]["stat"], "dc": story[id]["check"]["dc"], "items": story[id]["check"]["items"]}
		(_base[EndingSystem.EVENT_SURVIVORS] as Dictionary).erase("dc")
		for species: StringName in HuntingSystem.SPECIES:
			var spec: Dictionary = HuntingSystem.SPECIES[species]
			_base[StringName(HUNT_PREFIX + species)] = {"title": "%s 발견" % spec["label"], "stat": HuntingSystem.HUNT_STAT, "dc": spec["dc"], "items": spec["items"]}
		for type: StringName in SpecialTiles.DEEP_DROPS:
			_base[StringName(DEEP_PREFIX + type)] = {"title": SpecialTiles.TYPES[type]["label"], "stat": STAT_AUTO, "dc": SpecialTiles.TYPES[type]["dc"], "items": SpecialTiles.DEEP_BONUS_ITEMS}
	return _base


## 표에 없는 판정 하나의 지금 값
static func get_roll(id: StringName) -> Dictionary:
	return Tuning.table("roll", get_base())[id]


## 고를 수 있는 스탯. auto는 심층 수색에만 있다.
static func get_stats(id: StringName) -> Array:
	var stats: Array = ForagingSystem.EVENT_STAT_LABELS.keys()
	return [STAT_AUTO] + stats if String(id).begins_with(DEEP_PREFIX) else stats


## 표에 없는 판정의 roll_check() 설정
static func build(id: StringName, state: Node, label: String) -> Dictionary:
	var roll: Dictionary = get_roll(id)
	var stat: String = str(roll["stat"])
	if stat == STAT_AUTO:
		stat = "finesse" if int(state.call("get_effective_stat", "finesse")) > int(state.call("get_effective_stat", "investigation")) else "investigation"
	var options: Dictionary = {
		"label": label, "stat": stat, "stat_label": ForagingSystem.EVENT_STAT_LABELS[stat],
		"dc": int(roll["dc"]) if roll.has("dc") else int(state.call("get_balance", "survivor_dc")),
		"bonus_items": (roll["items"] as Dictionary).duplicate(), "success_pct": int(roll.get("success_pct", NO_FIXED_PCT)),
	}
	if String(id).begins_with(DEEP_PREFIX):
		options["relic_check"] = "deep_search_check"
	elif String(id).begins_with(HUNT_PREFIX):
		HuntingSystem.apply_hunt_bonus(options, state)
	return options


## 맵 이벤트의 판정 스탯을 정한다. 갈고리 밧줄은 민첩과 손재주 판정 어디에나 도움이 된다.
static func apply_stat(options: Dictionary, stat: String) -> void:
	options["stat"] = stat
	options["stat_label"] = ForagingSystem.EVENT_STAT_LABELS[stat]
	var items: Dictionary = options["bonus_items"]
	var own_bonus: int = int(options.get("hook_bonus", items.get("grappling_hook", 0))) # 표나 관리자 화면에서 따로 정한 값
	options["hook_bonus"] = own_bonus
	var bonus: int = maxi(own_bonus, ForagingSystem.EVENT_HOOK_BONUS) if HOOK_STATS.has(stat) else own_bonus
	if bonus > 0:
		items["grappling_hook"] = bonus
	else:
		items.erase("grappling_hook")


static func is_fixed(options: Dictionary) -> bool:
	return int(options.get("success_pct", NO_FIXED_PCT)) >= 0
