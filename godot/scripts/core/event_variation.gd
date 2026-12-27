class_name EventVariation
extends RefCounted
## 같은 이벤트라도 칸마다 장면, 사정, 비용, 위험, 보상을 조금씩 다르게 만든다. 표는 event_pack.gd에 있다.
## 지도와 칸으로 정한 시드만 쓰므로 저장할 것이 없고, 저장을 다시 불러와도 같은 이벤트가 나온다.
## 바뀐 값은 화면과 규칙이 함께 읽는 이벤트 데이터에 들어간다. 그래서 보이는 값과 적용되는 값이 갈라지지 않는다.

const AMOUNT_KEYS: Array[String] = ["hp", "stress", "hunger", "thirst", "infection"] # 행동력, 흔적, 소음 단계는 그대로 둔다
const COST_KEYS: Array[String] = ["hp", "stress", "hunger", "thirst"]
const DEFAULT_PCT: int = 30 # 수치가 위아래로 달라지는 폭(%). 0이면 변화를 모두 끈다
const TRAIT_CHANCE: float = 0.6
const SWAP_CHANCE: float = 0.35
const DC_MIN: int = 4
const DC_MAX: int = 8 # 기본 스탯(2)으로도 성공할 수 있는 눈이 하나는 남는다
const TRAP_MAX: float = 0.12
const APPROACH_MAX: float = 0.8


## def는 바꾸지 않고 사본을 돌려준다. check는 이 이벤트의 판정 설정이다.
static func vary(def: Dictionary, check: Dictionary, seed_value: int, pct: int = DEFAULT_PCT) -> Dictionary:
	if pct <= 0 or bool(def.get("fixed", false)):
		return def
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Dictionary = def.duplicate(true)
	var scene: Dictionary = _pick_scene(def, rng)
	var fact: Dictionary = _pick_trait(def, rng)
	var texts: PackedStringArray = [str(scene.get("text", def["description"]))]
	if not fact.is_empty():
		texts.append(str(fact["text"]))
	out["description"] = "\n".join(texts)
	for choice: StringName in out["choices"]:
		var meta: Dictionary = out["choices"][choice]
		var is_check: bool = bool(meta.get("check", false))
		if is_check:
			var base_dc: int = int(meta.get("dc", check["dc"])) # 관리자 화면에서 범위 밖으로 정한 값은 깎지 않는다
			meta["dc"] = clampi(base_dc + int(scene.get("dc", 0)) + int(fact.get("dc", 0)), mini(DC_MIN, base_dc), maxi(DC_MAX, base_dc))
			if not meta.has("fail"):
				meta["fail"] = (check["fail"] as Dictionary).duplicate(true)
		for group: String in ["effect", "fail", "trap"]:
			if meta.has(group):
				_jitter(meta[group], pct, rng)
		for key: String in ["relic", "approach"]:
			if meta.has(key):
				meta[key] = _scale(float(meta[key]), pct, rng)
		if choice == &"risky" and scene.has("pool") and (meta["reward"] as Dictionary).has("pool"):
			meta["reward"]["pool"] = (scene["pool"] as Array).duplicate()
		if bool(def.get("swap", false)) and meta.has("reward"):
			for list: String in ["cards", "pool"]:
				if (meta["reward"] as Dictionary).has(list):
					meta["reward"][list] = (meta["reward"][list] as Array).map(func(id: String) -> String: return _swap(id, rng))
		if meta.has("items") and (bool(meta.get("swap_cost", false)) or (def.get("cost_choices", []) as Array).has(choice)):
			var items: Dictionary = {}
			for id: String in meta["items"]:
				items[_swap(id, rng)] = meta["items"][id]
			meta["items"] = items
		if is_check and not fact.is_empty():
			_apply_trait(meta, fact, rng)
		if meta.has("approach"):
			meta["approach"] = minf(float(meta["approach"]), maxf(APPROACH_MAX, float((def["choices"][choice] as Dictionary).get("approach", 0.0))))
		if meta.has("trap"):
			meta["trap"]["chance"] = minf(float(meta["trap"]["chance"]), maxf(TRAP_MAX, float(def["choices"][choice]["trap"]["chance"])))
	return out


## 원래 설명도 후보 가운데 하나다.
static func _pick_scene(def: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var scenes: Array = def.get("scenes", []) as Array
	var index: int = rng.randi_range(0, scenes.size())
	return {} if index == 0 else scenes[index - 1]


static func _pick_trait(def: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var roll: float = rng.randf()
	var pick: float = rng.randf()
	if roll >= TRAIT_CHANCE:
		return {}
	var fits: Array = EventPack.TRAITS.values().filter(func(fact: Dictionary) -> bool: return is_trait_fit(def, fact))
	var total: float = fits.reduce(func(sum: float, fact: Dictionary) -> float: return sum + float(fact["weight"]), 0.0)
	pick *= total
	for fact: Dictionary in fits:
		pick -= float(fact["weight"])
		if pick < 0.0:
			return fact
	return {}


## 설명에 적은 내용이 실제로 달라지는 이벤트에만 붙인다.
static func is_trait_fit(def: Dictionary, fact: Dictionary) -> bool:
	if not (fact["kinds"] as Array).has(def.get("kind", &"")):
		return false
	var risky: Dictionary = (def["choices"] as Dictionary).get(&"risky", {}) as Dictionary
	if (fact.has("bonus") or fact.has("thin")) and ((risky.get("reward", {}) as Dictionary).get("pool", []) as Array).is_empty():
		return false
	if fact.has("thin") and (risky["reward"]["cards"] as Array).is_empty():
		return false
	if fact.has("approach") and not risky.has("approach") and int((risky.get("effect", {}) as Dictionary).get("noise", 0)) < 2:
		return false
	return not fact.has("cost") or COST_KEYS.any(func(key: String) -> bool: return EventChoices.is_loss(key, int((risky.get("effect", {}) as Dictionary).get(key, 0))))


static func _apply_trait(meta: Dictionary, fact: Dictionary, rng: RandomNumberGenerator) -> void:
	var effect: Dictionary = meta.get_or_add("effect", {})
	if fact.has("cost"):
		for key: String in COST_KEYS:
			if EventChoices.is_loss(key, int(effect.get(key, 0))):
				effect[key] = _round_away(float(effect[key]) * float(fact["cost"]))
	if fact.has("infection"):
		effect["infection"] = int(effect.get("infection", 0)) + int(fact["infection"])
	if fact.has("noise") and int(effect.get("noise", 0)) > 0:
		effect["noise"] = clampi(int(effect["noise"]) + int(fact["noise"]), 1, EventChoices.NOISE_LEVEL_MAX)
	if meta.has("relic"):
		meta["relic"] = float(meta["relic"]) * float(fact.get("relic", 1.0))
	if meta.has("approach"):
		meta["approach"] = float(meta["approach"]) * float(fact.get("approach", 1.0))
	if meta.has("trap") and fact.has("trap"):
		meta["trap"]["chance"] = float(meta["trap"]["chance"]) * float(fact["trap"])
		if is_zero_approx(meta["trap"]["chance"]):
			meta.erase("trap")
	var reward: Dictionary = meta.get("reward", {}) as Dictionary
	var pool: Array = reward.get("pool", []) as Array
	if pool.is_empty():
		return
	if fact.has("bonus"):
		reward["bonus"] = [pool[EventChoices.pick_index(pool, rng.randf())]] # 실패해도 남는 보상의 순번이 밀리지 않게 따로 둔다
	elif fact.has("thin"):
		reward.erase("pool")


static func _jitter(values: Dictionary, pct: int, rng: RandomNumberGenerator) -> void:
	for key: String in AMOUNT_KEYS:
		if int(values.get(key, 0)) != 0:
			values[key] = _round_away(_scale(float(values[key]), pct, rng))


static func _scale(value: float, pct: int, rng: RandomNumberGenerator) -> float:
	return value * (1.0 + rng.randf_range(-pct, pct) / 100.0)


## 반올림하되 0이 되지는 않게 한다. 있던 비용이나 효과가 사라지면 안 된다.
static func _round_away(value: float) -> int:
	return int(signf(value)) * maxi(1, roundi(absf(value)))


static func _swap(item_id: String, rng: RandomNumberGenerator) -> String:
	if rng.randf() >= SWAP_CHANCE:
		return item_id
	for group: Array in EventPack.SWAP_GROUPS:
		if group.has(item_id):
			return group[rng.randi_range(0, group.size() - 1)]
	return item_id
