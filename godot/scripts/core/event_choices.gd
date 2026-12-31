class_name EventChoices
extends RefCounted
## 이벤트 선택지의 공통 규칙. 맵 이벤트, 이야기 이벤트, 사냥, 다가오는 적이 모두 같은 형식을 쓴다.
## 화면에 보이는 값과 실제로 적용되는 값이 갈라지지 않도록, 둘 다 선택지 하나의 같은 데이터를 읽는다.
##
## 선택지 = {
##   "label": 버튼 글,
##   "effect": 고르면 언제나 바뀌는 값 {EFFECT_KEYS}. stress는 내부 값이라 +가 정신력 감소다. noise는 소음 단계(1~3),
##   "items": 써 버리는 물건 {id: 수}, "needs": 가지고만 있으면 되는 물건 {id: 수}. id 대신 "@종류"(ItemKinds)를 적으면 그 종류 아무거나,
##   "items_any" / "needs_any": 1이면 위 목록에서 하나만 있으면 된다(OR). 없거나 0이면 모두 있어야 한다(AND),
##   "forced": true면 비용이 모자라도 고를 수 있다 (피할 수 없는 상황),
##   "check": true면 offer의 check_options로 주사위를 굴린다. "dc"나 "stat"이 있으면 그것만 바꾼다. "success_pct"가 0 이상이면 주사위 대신 그 확률(%)로 정한다. "chance"는 주사위가 없는 확률(0~1),
##   "reward": {"cards", "pool"(하나만)} 고르기 전에는 화면에 내지 않는다, "relic": 유물 확률,
##   "trap": {"chance", "text", 손해...}, "approach": 적이 다가올 확률(소리로 이미 몰려왔으면 굴리지 않는다),
##   "notes" / "success" / "fail": 화면에 적는 글. fail은 {손해..., "texts"}
## }

const EFFECT_KEYS: Array[String] = ["hp", "stress", "hunger", "thirst", "infection", "ap", "traces", "noise"]
const EFFECT_LABELS: Dictionary = {"hp": "체력", "stress": "정신력", "hunger": "허기", "thirst": "갈증", "infection": "감염", "ap": "행동력", "traces": "흔적", "noise": "소음"}
const BAD_WHEN_POSITIVE: Array[String] = ["infection", "traces", "noise"] # 나머지는 줄어들 때 손해다
const NOISE_LEVEL_MAX: int = 3 # 소음은 1단계(작은 소리)부터 3단계(아주 큰 소리)까지다
const ALIASES: Dictionary = {&"choice_a": &"safe", &"choice_b": &"risky"} # 예전 이름
const GREAT_DIE: int = 6 # 이 눈으로 성공하면 대성공이다
const GREAT_RELIC_MULT: float = 2.0
const EVENT_FOCUS_AP_COST: int = 1
const EVENT_FOCUS_BONUS: int = 2
const SENSE_STAT: String = "investigation"
const SENSE_MIN: int = 3 # 조사가 이 값 이상이면 무엇이 들어 있을지 종류를 짐작한다


## 고를 때의 소음과 실패나 함정의 소음 가운데 큰 쪽. 소리는 한 번만 나므로 더하지 않는다. 예전 관리자 설정에 남은 큰 값도 3단계로 읽는다.
static func get_noise_level(effect: Dictionary, extra: Dictionary = {}) -> int:
	return clampi(maxi(int(effect.get("noise", 0)), int(extra.get("noise", 0))), 0, NOISE_LEVEL_MAX)


## 선택지 목록에 있는 이름으로 바꾼다. 없는 이름이면 가장 덜 위험한 쪽(safe, 없으면 마지막)을 고른다.
static func normalize(choices: Dictionary, choice: StringName) -> StringName:
	var key: StringName = ALIASES.get(choice, choice)
	if choices.has(key):
		return key
	return &"safe" if choices.has(&"safe") else StringName(choices.keys().back())


## 이 선택지에서 굴릴 판정 설정. 선택지에 목표값이 따로 있으면 그것을 쓴다.
## focus_bonus > 0이면 고정 확률 판정이 아닌 주사위 판정에만 집중 보정을 더한다.
static func get_check_options(offer: Dictionary, choice: StringName, focus_bonus: int = 0) -> Dictionary:
	var options: Dictionary = (offer.get("check_options", {}) as Dictionary).duplicate(true) # 선택지마다 스탯과 물건 보정이 다를 수 있다
	var meta: Dictionary = (offer.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	if meta.has("dc"):
		options["dc"] = int(meta["dc"])
	if not str(meta.get("stat", "")).is_empty():
		EventRolls.apply_stat(options, str(meta["stat"]))
	if choice == &"gamble": # 판정 목표를 따로 갖는 선택지라 고정 확률도 따로 갖는다
		options["relic_check"] = "gamble_check"
		options["success_pct"] = int(meta.get("success_pct", EventRolls.NO_FIXED_PCT))
	if focus_bonus > 0 and not EventRolls.is_fixed(options):
		options["focus_bonus"] = focus_bonus
	return options


## 주사위를 굴려 성패를 정하는 선택지인지 (고정 확률이나 판정 없음 제외).
static func is_dice_check(offer: Dictionary, choice: StringName) -> bool:
	var meta: Dictionary = (offer.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	if not bool(meta.get("check", false)):
		return false
	var options: Dictionary = get_check_options(offer, choice)
	return not options.is_empty() and not EventRolls.is_fixed(options)


## 이벤트 안에 주사위 판정 선택지가 하나 이상 있는지.
static func has_dice_check(offer: Dictionary) -> bool:
	var choices: Dictionary = offer.get("choices", {}) as Dictionary
	for choice: StringName in choices:
		if is_dice_check(offer, choice):
			return true
	return false


## 대성공이 있는 선택지인지. 주사위로 정하고, 더 얻을 물건이나 유물이 있어야 한다.
static func has_great(meta: Dictionary) -> bool:
	return bool(meta.get("check", false)) and (has_great_item(meta) or float(meta.get("relic", 0.0)) > 0.0)


static func has_great_item(meta: Dictionary) -> bool:
	return not _get_great_pool(meta).is_empty()


static func is_great(meta: Dictionary, check: Dictionary) -> bool:
	return has_great(meta) and bool(check.get("success", false)) and int(check.get("die", 0)) == GREAT_DIE


## 여러 물건 중 하나를 고를 때의 비중. 여기 없는 물건은 1이다. 이벤트 보상과 떠돌이 상인의 물건에 함께 쓴다.
const RARE_WEIGHTS: Dictionary = {"winter_coat": 0.25}


## 비중에 따라 고른 순번. roll은 0 이상 1 미만
static func pick_index(ids: Array, roll: float) -> int:
	var total: float = 0.0
	for id: String in ids:
		total += float(RARE_WEIGHTS.get(id, 1.0))
	var left: float = roll * total
	for i: int in range(ids.size()):
		left -= float(RARE_WEIGHTS.get(ids[i], 1.0))
		if left < 0.0:
			return i
	return ids.size() - 1


## 대성공으로 하나 더 얻는 물건. 하나만 고르는 보상이 있으면 거기서, 없으면 언제나 주는 물건에서 고른다. 없으면 빈 글.
static func pick_great_item(meta: Dictionary, roll: float) -> String:
	var pool: Array = _get_great_pool(meta)
	return "" if pool.is_empty() else str(pool[pick_index(pool, roll)])


static func _get_great_pool(meta: Dictionary) -> Array:
	var reward: Dictionary = meta.get("reward", {}) as Dictionary
	var pool: Array = reward.get("pool", []) as Array
	return pool if not pool.is_empty() else reward.get("cards", []) as Array


## 화면에 적는 부호로 바꾼 값. 정신력만 내부 값과 부호가 반대다.
static func get_shown_amount(key: String, amount: int) -> int:
	return -amount if key == "stress" else amount


static func is_loss(key: String, amount: int) -> bool:
	return get_shown_amount(key, amount) > 0 if BAD_WHEN_POSITIVE.has(key) else get_shown_amount(key, amount) < 0


## 가방과 장착 칸에 있는 수. 써 버리는 물건은 가방에 있는 것만 센다.
static func count_item(state: Node, item_id: String, include_equipped: bool) -> int:
	var count: int = int(state.call("count_cards_by_id", item_id))
	if include_equipped:
		for item: Dictionary in (state.call("get_equipped_items") as Dictionary).values():
			count += 1 if str(item.get("id", "")) == item_id else 0
	return count


## 화면용 물건 비용 [{"id", "have", "need", "consumed", "options"}]. 이미 채워져 있으면(연구소) 그대로 쓴다.
## 종류나 OR 조건이면 id는 실제로 쓰거나 보여 줄 물건이고, options는 고를 수 있는 것 전부 [[id 또는 "@종류", 수]]다. 하나도 없으면 id가 조건에 적힌 이름 그대로다.
static func get_item_costs(meta: Dictionary, state: Node) -> Array:
	if meta.has("item_costs"):
		return meta["item_costs"]
	var costs: Array = []
	for group: String in ["items", "needs"]:
		costs.append_array(_plan_group(meta, group, state))
	return costs


## 물건 목록 하나에서 무엇을 몇 개 쓸지 정한다. 화면의 비용과 실제로 치르는 물건이 같은 계획을 읽는다.
static func _plan_group(meta: Dictionary, group: String, state: Node) -> Array:
	var wanted: Dictionary = meta.get(group, {}) as Dictionary
	var is_consumed: bool = group == "items"
	if wanted.size() > 1 and bool(meta.get(group + "_any", 0)): # OR: 앞에 적힌 것부터 보고, 하나도 없으면 가장 덜 모자란 것을 알린다
		var options: Array = wanted.keys().map(func(key: String) -> Array: return [key, int(wanted[key])])
		var closest: Array = []
		for key: String in wanted:
			var costs: Array = _plan_entry(key, int(wanted[key]), is_consumed, {}, state)
			if closest.is_empty() or _get_gap(costs) < _get_gap(closest):
				closest = costs
		closest[0]["options"] = options
		return closest
	var keys: Array = wanted.keys().filter(func(key: String) -> bool: return not ItemKinds.is_kind(key)) + wanted.keys().filter(ItemKinds.is_kind)
	var left: Dictionary = {} # 콕 집어 적은 물건을 먼저 빼 두어 종류 조건이 같은 물건을 두 번 세지 않는다
	var plan: Array = []
	for i: int in range(keys.size()):
		var shared: Array = [] # 뒤의 종류도 쓸 수 있는 물건은 남겨 두었다가 마지막에 쓴다
		for key: String in keys.slice(i + 1):
			shared.append_array(ItemKinds.get_ids(key))
		plan.append_array(_plan_entry(keys[i], int(wanted[keys[i]]), is_consumed, left, state, shared))
	return plan


## 조건 한 줄. left = {id: 아직 배정하지 않은 수}
static func _plan_entry(key: String, need: int, is_consumed: bool, left: Dictionary, state: Node, shared: Array = []) -> Array:
	var ids: Array = ItemKinds.get_ids(key).filter(func(id: String) -> bool: return not shared.has(id)) + ItemKinds.get_ids(key).filter(func(id: String) -> bool: return shared.has(id))
	var have: int = 0
	for id: String in ids:
		if not left.has(id):
			left[id] = count_item(state, id, not is_consumed)
		have += int(left[id])
	var plan: Array = []
	if have >= need:
		var rest: int = need
		for id: String in ids:
			var taken: int = mini(rest, int(left[id]))
			if taken > 0:
				plan.append({"id": id, "have": int(left[id]), "need": taken, "consumed": is_consumed})
				left[id] = int(left[id]) - taken
				rest -= taken
	if plan.is_empty():
		plan.append({"id": key, "have": have, "need": need, "consumed": is_consumed})
		for id: String in ids: # 모자라도 센 물건은 다른 조건에 다시 세지 않는다
			left[id] = 0
	if ItemKinds.is_kind(key):
		plan[0]["options"] = [[key, need]]
	return plan


static func _get_gap(costs: Array) -> int:
	return maxi(0, int(costs[0]["need"]) - int(costs[0]["have"]))


## 모자란 것 [{"key" 또는 "id", "label", "have", "need"}]. 비어 있으면 고를 수 있다.
## extra_ap_cost가 있으면 (기본 AP 비용 + extra_ap_cost) 기준으로 행동력 부족을 검사한다.
static func find_lacks(meta: Dictionary, state: Node, extra_ap_cost: int = 0) -> Array[Dictionary]:
	var lacks: Array[Dictionary] = []
	if bool(meta.get("forced", false)) or state == null:
		return lacks
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	var pools: Dictionary = {
		"hp": int(state.get("hp")) - 1, # 비용만으로 쓰러지게 하지 않는다
		"stress": int(state.call("get_sanity")),
		"hunger": int(state.get("hunger")), "thirst": int(state.get("thirst")), "ap": int(state.get("current_ap")),
	}
	for key: String in pools:
		var need: int = -get_shown_amount(key, int(effect.get(key, 0)))
		if key == "ap" and extra_ap_cost > 0:
			need += extra_ap_cost
		if need > maxi(0, int(pools[key])):
			var margin: int = 1 if key == "hp" else 0
			lacks.append({"key": key, "label": EFFECT_LABELS[key], "have": int(pools[key]) + margin, "need": need + margin})
	for cost: Dictionary in get_item_costs(meta, state):
		if int(cost["have"]) < int(cost["need"]):
			lacks.append({"id": cost["id"], "label": str(cost.get("label", "")), "have": cost["have"], "need": cost["need"], "options": cost.get("options", [])})
	return lacks


## 선택지마다 화면이 읽을 물건 비용과 모자란 것을 채운다.
static func prepare(choices: Dictionary, state: Node) -> Dictionary:
	for key: Variant in choices:
		var meta: Dictionary = choices[key]
		if state != null:
			meta["item_costs"] = get_item_costs(meta, state)
		meta["lacks"] = find_lacks(meta, state)
		meta["disabled"] = not (meta["lacks"] as Array).is_empty()
	return choices


## 물건, 행동력, 생존 수치, 감염을 한 번에 치른다. 흔적과 소음은 부르는 쪽이 자기 규칙으로 처리한다. 써 버린 물건의 id를 돌려준다.
static func pay(meta: Dictionary, state: Node) -> Array[String]:
	var used: Array[String] = []
	for cost: Dictionary in _plan_group(meta, "items", state):
		var rest: int = int(cost["need"])
		for item_id: String in ItemKinds.get_ids(cost["id"]): # 피할 수 없는 선택지는 모자라도 있는 만큼 쓴다
			while rest > 0 and bool(state.call("remove_card_by_id", item_id)):
				used.append(item_id)
				rest -= 1
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	if int(effect.get("ap", 0)) < 0:
		state.call("consume_ap", -int(effect["ap"]), false) # 화면에 적은 값만 든다. 허기와 갈증은 따로 줄지 않는다
	elif int(effect.get("ap", 0)) > 0:
		state.call("restore_ap", int(effect["ap"]))
	apply_vitals(effect, state)
	return used


static func apply_vitals(deltas: Dictionary, state: Node) -> void:
	state.call("apply_vital_deltas", int(deltas.get("hp", 0)), int(deltas.get("stress", 0)), int(deltas.get("hunger", 0)), int(deltas.get("thirst", 0)))
	if int(deltas.get("infection", 0)) != 0:
		state.call("modify_infection", int(deltas["infection"]))


static func has_trap(choices: Dictionary) -> bool:
	return choices.values().any(func(meta: Dictionary) -> bool: return meta.has("trap"))


## 이 이벤트의 선택지에서 나올 수 있는 물건의 종류. 이름은 내지 않는다. 보상 데이터에서 바로 뽑으므로 실제 보상과 어긋나지 않는다.
static func get_reward_types(choices: Dictionary) -> Array[StringName]:
	var types: Array[StringName] = []
	for meta: Dictionary in choices.values():
		var reward: Dictionary = meta.get("reward", {}) as Dictionary
		for item_id: String in (reward.get("cards", []) as Array) + (reward.get("pool", []) as Array): # bonus는 pool에 있던 물건이다
			var type: StringName = ForagingSystem.get_item_category(item_id)
			if type == ForagingSystem.ITEM_CATEGORY_GENERAL:
				type = &"clue" if str(ForagingSystem.get_item_definition(item_id).get("kind", "")) == "clue" else &"material"
			if not types.has(type):
				types.append(type)
	return types


static func can_sense(state: Node) -> bool:
	return state != null and int(state.call("get_effective_stat", SENSE_STAT)) >= SENSE_MIN
