class_name CompanionSystem
extends RefCounted
## 함께 다니는 개와 사람. 이벤트로 만나고, 전투를 자동으로 돕는 대신 식량을 먹고 소리를 낸다.
## 상태는 GameState.companions에 저장한다: {"members": [{"id", "fed", "missed"}], "quarrel_day", "offer_day", "due", "camp_left", "camp_done"}
##   fed: 앞으로 먹지 않아도 되는 밤의 수, missed: 이어서 거른 밤의 수,
##   due: 다음에 띄울 이벤트, camp_left: 생존자 그룹으로 더 버텨야 하는 밤의 수(0이면 시작 전)
##
## 새 동료를 더하는 방법: KINDS에 한 줄, 이벤트 선택지에 "companion": "<id>", GameState 번역 표에 ui.companion.<id>를 더한다.

const DOG: String = "dog"
const KINDS: Dictionary = { # damage: 내 공격 턴마다 주는 피해, meal_nights: 식량 1개로 지내는 밤의 수
	DOG: {"damage": 2, "meal_nights": 4, "is_person": false},
	"stranger": {"damage": 2, "meal_nights": 3, "is_person": true},
	"family": {"damage": 2, "meal_nights": 3, "is_person": true},
	"sender": {"damage": 2, "meal_nights": 3, "is_person": true},
	"pilot": {"damage": 2, "meal_nights": 3, "is_person": true},
	"scout": {"damage": 2, "meal_nights": 3, "is_person": true},
	"cook": {"damage": 2, "meal_nights": 3, "is_person": true},
}
const MAX_PEOPLE: int = 3
const GROUP_MEMBERS: Array[String] = ["scout", "cook"] # 생존자 무리에서 데려올 수 있는 사람
const RECRUIT_TRUST: int = 2 # 데려올 때 쓰는 신뢰도. 생존자 팀 합류 엔딩에서 그만큼 멀어진다
const COMBAT_DAMAGE_MAX: int = 4 # 한 턴에 동료들이 주는 피해의 합
const MISSED_LIMIT: int = 3      # 이어서 이만큼 거르면 떠난다
const ACCIDENT_PER_PERSON: float = 0.01 # 실수로 소리 낼 확률에 더하는 값
const FLEE_LOSS_CHANCE: float = 0.25    # 도주할 때 사람 한 명을 잃을 확률
const HUNT_DOG_DC: int = -1      # 개와 함께 사냥할 때의 판정 목표 변화

const QUARREL_COOLDOWN: int = 4
const QUARREL_CHANCE: float = 0.15
const QUARREL_HUNGRY_CHANCE: float = 0.15 # 굶은 사람이 있으면 더한다
const QUARREL_DC: int = 7

# 생존자 그룹 결성: 사람 셋을 모으고, 식량을 낸 다음, 셋을 지키며 며칠을 버틴다.
# 신뢰도로 보는 생존자 팀 합류보다 빨라지지 않도록 시작할 수 있는 날을 목표 일수의 비율로 막는다.
const CAMP_PEOPLE: int = 3
const CAMP_START_PCT: int = 70
const CAMP_OFFER_COOLDOWN: int = 2
const CAMP_NOISE: int = 2 # 버티는 동안 밤마다 나는 소리
const CAMP_RULES: Dictionary = {&"easy": {"food": 4, "nights": 5}, &"normal": {"food": 6, "nights": 8}, &"hardcore": {"food": 8, "nights": 12}}

const EVENT_QUARREL: StringName = &"companion_quarrel"
const EVENT_CAMP: StringName = &"companion_camp"
const EVENTS: Dictionary = {
	EVENT_QUARREL: {
		"title": "동료들의 다툼", "threat": &"medium",
		"description": "식량을 나누는 일로 목소리가 높아집니다. 한 사람은 벌써 짐을 싸고 있습니다.",
		"check": {"stat": "willpower", "dc": QUARREL_DC, "items": {"chocolate": 2, "ration_pack": 1}},
	},
	EVENT_CAMP: {
		"title": "함께 살 자리", "threat": &"medium",
		"description": "세 사람이 모닥불 앞에서 같은 말을 꺼냅니다. 떠돌지 말고 이 사람들과 함께 버텨 보자고 합니다.",
	},
}


static func make_default() -> Dictionary:
	return {"members": [], "quarrel_day": 0, "offer_day": 0, "due": "", "camp_left": 0, "camp_done": false}


## 세이브에서 읽은 값을 정리한다. 없어진 동료나 형식이 다른 것은 버린다 (구버전 세이브 포함).
static func normalize(raw: Variant) -> Dictionary:
	var data: Dictionary = make_default()
	if not (raw is Dictionary):
		return data
	var members: Variant = (raw as Dictionary).get("members", [])
	var people: int = 0
	if members is Array:
		for member: Variant in members as Array:
			if not (member is Dictionary):
				continue
			var id: String = str((member as Dictionary).get("id", ""))
			if KINDS.has(id) and not _has_id(data["members"], id) and (id == DOG or people < MAX_PEOPLE):
				people += 0 if id == DOG else 1
				data["members"].append({"id": id, "fed": _read_int(member, "fed"), "missed": _read_int(member, "missed")})
	for key: String in ["quarrel_day", "offer_day", "camp_left"]:
		data[key] = _read_int(raw, key)
	data["camp_done"] = (raw as Dictionary).get("camp_done", false) is bool and bool((raw as Dictionary).get("camp_done", false))
	var due: String = str((raw as Dictionary).get("due", ""))
	data["due"] = due if EVENTS.has(StringName(due)) else ""
	return data


static func _read_int(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	return maxi(0, int(value)) if value is int or value is float else 0


static func _has_id(members: Array, id: String) -> bool:
	return members.any(func(member: Dictionary) -> bool: return member["id"] == id)


## 동료 상태. 동료 규칙이 없는 테스트용 상태면 빈 기본값을 준다.
static func get_data(state: Node) -> Dictionary:
	var data: Variant = state.get("companions") if state != null and is_instance_valid(state) else null
	return data if data is Dictionary else make_default()


static func get_members(state: Node) -> Array:
	return get_data(state)["members"]


static func count_people(state: Node) -> int:
	return get_members(state).filter(func(member: Dictionary) -> bool: return bool(KINDS[member["id"]]["is_person"])).size()


static func has_dog(state: Node) -> bool:
	return _has_id(get_members(state), DOG)


static func can_join(state: Node, id: String) -> bool:
	return KINDS.has(id) and not _has_id(get_members(state), id) and (not bool(KINDS[id]["is_person"]) or count_people(state) < MAX_PEOPLE)


## 생존자 무리에서 지금 데려올 수 있는 사람의 id. 신뢰도가 모자라거나 자리가 없으면 빈 글.
static func get_recruit(state: Node) -> String:
	if int((state.get("ending_progress") as Dictionary)["trust"]) < RECRUIT_TRUST:
		return ""
	for id: String in GROUP_MEMBERS:
		if can_join(state, id):
			return id
	return ""


## 합류한 날은 이미 먹은 것으로 친다.
static func join(state: Node, id: String) -> bool:
	if not can_join(state, id):
		return false
	get_members(state).append({"id": id, "fed": int(KINDS[id]["meal_nights"]) - 1, "missed": 0})
	return true


## 동료가 떠난다. 사람이 모자라지면 버티던 날도 처음으로 돌아간다. 그룹이 깨졌으면 true.
static func leave(state: Node, id: String) -> bool:
	var data: Dictionary = get_data(state)
	data["members"] = (data["members"] as Array).filter(func(member: Dictionary) -> bool: return member["id"] != id)
	if int(data["camp_left"]) <= 0 or count_people(state) >= CAMP_PEOPLE:
		return false
	data["camp_left"] = 0
	return true


# ==============================================================================
# 도움과 위험
# ==============================================================================
## 내 공격 턴마다 동료가 주는 피해 [{"id", "damage"}]. 주사위도 상대의 방어도 보지 않는다.
static func get_combat_hits(state: Node) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var left: int = COMBAT_DAMAGE_MAX
	for member: Dictionary in get_members(state):
		var damage: int = mini(left, int(KINDS[member["id"]]["damage"]))
		if damage > 0:
			hits.append({"id": member["id"], "damage": damage})
			left -= damage
	return hits


static func get_accident_bonus(state: Node) -> float:
	return count_people(state) * ACCIDENT_PER_PERSON


static func get_hunt_dc(state: Node) -> int:
	return HUNT_DOG_DC if has_dog(state) else 0


## 도주하다 사람 한 명을 잃는다. 잃은 동료의 id, 없으면 빈 글. 나중에 만난 사람부터 떨어진다.
static func lose_on_flee(state: Node, roll: float) -> String:
	var people: Array = get_members(state).filter(func(member: Dictionary) -> bool: return bool(KINDS[member["id"]]["is_person"]))
	return "" if people.is_empty() or roll >= FLEE_LOSS_CHANCE else str(people.back()["id"])


## 허기를 채우는 음식의 번호를 배부르지 않은 것부터. 사람은 감염되는 음식을 먹지 않고, 개는 날고기를 먼저 먹는다.
static func find_foods(state: Node, for_dog: bool = false) -> Array[int]:
	var foods: Array[Dictionary] = []
	var cards: Array = state.call("get_cards") as Array
	for i: int in range(cards.size()):
		if ForagingSystem.get_item_category(cards[i]) != ForagingSystem.ITEM_CATEGORY_FOOD:
			continue
		var delta: Dictionary = ForagingSystem.get_card_effect(cards[i]).get("delta", {}) as Dictionary
		var is_dirty: bool = int(delta.get("infection", 0)) > 0 or str(cards[i].get("id", "")) == "raw_meat"
		if int(delta.get("hunger", 0)) <= 0 or (is_dirty and not for_dog): # 물은 먹이가 아니다
			continue
		foods.append({"index": i, "rank": int(delta.get("hunger", 0)) - (1000 if is_dirty else 0)})
	foods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["index"] < b["index"] if a["rank"] == b["rank"] else a["rank"] < b["rank"])
	var indices: Array[int] = []
	indices.assign(foods.map(func(food: Dictionary) -> int: return food["index"]))
	return indices


## 하룻밤이 지났다. 먹이고, 거른 동료를 보내고, 버틴 날을 센다. 동료가 없으면 아무 일도 없다.
## 돌려주는 값: [{"type": ate, hungry, left, broken, held, "id", "item"}]
static func pass_night(state: Node, quarrel_roll: float) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var data: Dictionary = get_data(state)
	var is_hungry: bool = false
	for member: Dictionary in (data["members"] as Array).duplicate():
		if int(member["fed"]) > 0:
			member["fed"] = int(member["fed"]) - 1
			continue
		var id: String = member["id"]
		var foods: Array[int] = find_foods(state, id == DOG)
		if not foods.is_empty():
			var eaten: Dictionary = state.call("remove_card_at", foods[0])
			member["fed"] = int(KINDS[id]["meal_nights"]) - 1
			member["missed"] = 0
			notes.append({"type": &"ate", "id": id, "item": str(eaten.get("id", ""))})
			continue
		member["missed"] = int(member["missed"]) + 1
		if int(member["missed"]) < MISSED_LIMIT:
			is_hungry = is_hungry or bool(KINDS[id]["is_person"])
			notes.append({"type": &"hungry", "id": id, "missed": int(member["missed"])})
			continue
		notes.append({"type": &"left", "id": id})
		if leave(state, id):
			notes.append({"type": &"broken"})
	if int(data["camp_left"]) > 0:
		data["camp_left"] = int(data["camp_left"]) - 1
		data["camp_done"] = int(data["camp_left"]) == 0
		notes.append({"type": &"held"})
	_pick_due(state, data, quarrel_roll, is_hungry)
	return notes


static func _pick_due(state: Node, data: Dictionary, quarrel_roll: float, is_hungry: bool) -> void:
	data["due"] = ""
	var day: int = int(state.get("day"))
	if bool(data["camp_done"]):
		return
	if int(data["camp_left"]) == 0 and can_offer_camp(state) and day - int(data["offer_day"]) >= CAMP_OFFER_COOLDOWN:
		data["due"] = String(EVENT_CAMP)
	elif count_people(state) >= 2 and day - int(data["quarrel_day"]) >= QUARREL_COOLDOWN and quarrel_roll < QUARREL_CHANCE + (QUARREL_HUNGRY_CHANCE if is_hungry else 0.0):
		data["due"] = String(EVENT_QUARREL)


# ==============================================================================
# 생존자 그룹 결성
# ==============================================================================
static func get_camp_rule(state: Node, key: String) -> int:
	return int((CAMP_RULES.get(state.get("difficulty"), CAMP_RULES[&"normal"]) as Dictionary)[key])


static func get_camp_start_day(state: Node) -> int:
	return ceili(int(state.get("target_survival_days")) * CAMP_START_PCT / 100.0)


static func can_offer_camp(state: Node) -> bool:
	return count_people(state) >= CAMP_PEOPLE and int(state.get("day")) >= get_camp_start_day(state)


static func is_camp_done(state: Node) -> bool:
	return bool(get_data(state)["camp_done"])


# ==============================================================================
# 동료 이벤트. 화면과 판정은 맵 이벤트의 것을 그대로 쓴다
# ==============================================================================
static func is_event(event_id: StringName) -> bool:
	return EVENTS.has(event_id)


## 지금 띄울 이벤트. 그사이 사람이 떠나 조건이 맞지 않으면 빈 값.
static func get_due_event(state: Node) -> StringName:
	var due: StringName = StringName(str(get_data(state)["due"]))
	if due == EVENT_QUARREL:
		return due if count_people(state) >= 2 else &""
	return due if due == EVENT_CAMP and can_offer_camp(state) else &""


static func build_offer(event_id: StringName, state: Node, coord: Vector2i) -> Dictionary:
	var def: Dictionary = EVENTS[event_id]
	var check_options: Dictionary = {}
	if def.has("check"):
		var check: Dictionary = def["check"]
		check_options = {"label": def["title"], "stat": check["stat"], "stat_label": ForagingSystem.EVENT_STAT_LABELS[check["stat"]], "dc": check["dc"], "bonus_items": check["items"]}
	return {
		"triggered": true, "reason": &"", "source": &"companion", "coord": coord, "event_id": event_id,
		"title": def["title"], "description": def["description"], "threat": def["threat"], "art_path": "res://art/pois/card_camp_tent.png",
		"choices": EventChoices.prepare(_build_choices(event_id, state), state),
		"check_type": event_id, "check_options": check_options, "combat_on_fail": false,
	}


static func _build_choices(event_id: StringName, state: Node) -> Dictionary:
	var have: int = find_foods(state).size()
	if event_id == EVENT_CAMP:
		return {
			&"found": {
				"label": "식량을 모아 함께 버틴다", "effect": {"ap": -1}, "food": get_camp_rule(state, "food"),
				"item_costs": [_make_food_cost(have, get_camp_rule(state, "food"))],
				"notes": ["세 사람과 %d일을 버티면 엔딩" % get_camp_rule(state, "nights"), "밤마다 소음 %d" % CAMP_NOISE],
			},
			&"safe": {"label": "아직은 떠돌아다닌다"},
		}
	return {
		&"risky": {"label": "사이에 서서 말린다", "check": true, "success": ["다툼이 가라앉음"], "fail": {"stress": 8, "noise": 2, "texts": ["한 사람이 떠남"]}},
		&"share": {"label": "먹을 것을 더 나눠 준다", "food": 1, "item_costs": [_make_food_cost(have, 1)], "notes": ["다툼이 가라앉음"]},
		&"safe": {"label": "지칠 때까지 내버려 둔다", "effect": {"stress": 10, "noise": 3}},
	}


static func _make_food_cost(have: int, need: int) -> Dictionary:
	return {"id": "", "icon": "icon_food", "label": "아무 식량", "have": have, "need": need, "consumed": true}


## 선택 결과를 적용한다. 반환 형식은 EndingSystem.resolve와 같다.
static func resolve(event_id: StringName, choice: StringName, is_success: bool, state: Node, foraging: ForagingSystem, coord: Vector2i) -> Dictionary:
	var choices: Dictionary = EventChoices.prepare(_build_choices(event_id, state), state)
	var choice_key: StringName = EventChoices.normalize(choices, choice)
	var meta: Dictionary = choices[choice_key]
	if bool(meta["disabled"]):
		return {"ok": false, "reason": &"missing_materials"}
	var data: Dictionary = get_data(state)
	var is_failed: bool = bool(meta.get("check", false)) and not is_success
	var fail: Dictionary = meta["fail"] if is_failed else {}
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	EventChoices.pay(meta, state)
	var used_items: Array[String] = []
	for i: int in range(int(meta.get("food", 0))):
		used_items.append(str((state.call("remove_card_at", find_foods(state)[0]) as Dictionary).get("id", "")))
	if is_failed:
		EventChoices.apply_vitals(fail, state)
	var deltas: Dictionary = {}
	for key: String in ["hp", "stress", "hunger", "thirst", "infection"]:
		deltas[key] = int(effect.get(key, 0)) + int(fail.get(key, 0))
	if int(effect.get("ap", 0)) != 0:
		deltas["ap"] = int(effect["ap"])

	var note: String = ""
	var left_id: String = ""
	data["due"] = ""
	if event_id == EVENT_CAMP:
		data["offer_day"] = int(state.get("day"))
		if choice_key == &"found":
			data["camp_left"] = get_camp_rule(state, "nights")
			note = "생존자 그룹 결성까지 %d일" % int(data["camp_left"])
	else:
		data["quarrel_day"] = int(state.get("day"))
		if is_failed:
			left_id = str(get_members(state).filter(func(member: Dictionary) -> bool: return bool(KINDS[member["id"]]["is_person"])).back()["id"])
			note = "한 사람이 떠났습니다. 함께 버티던 날도 끝났습니다" if leave(state, left_id) else "한 사람이 떠났습니다"
	var noise: Dictionary = foraging.make_noise(int(effect.get("noise", 0)) + int(fail.get("noise", 0)), coord, &"event", true, state)
	return {
		"triggered": true, "ok": true, "reason": &"", "coord": coord, "event_id": event_id, "choice": choice_key, "title": EVENTS[event_id]["title"],
		"added_cards": [], "skipped_cards": [], "used_items": used_items, "noise": noise, "vital_deltas": deltas, "story_note": note, "left_companion": left_id,
	}
