class_name SanityEffects
extends RefCounted
## 정신력에 따른 스탯 보정. 단계의 경계와 수치는 모두 여기에 있고, GameState가 다른 보정과 합쳐 한도(-2 ~ +3) 안에서 적용한다.

## 정신력이 min 이상이면 그 단계다. 높은 단계부터 적는다.
## 새 게임은 정신력 100에서 시작하므로, 전투 결과를 바로 바꾸는 근력과 민첩은 높은 단계에서 올려 주지 않는다.
const TIERS: Array[Dictionary] = [
	{"id": &"clear", "min": 90, "label": "맑은 정신", "mods": {"willpower": 1, "investigation": 1, "finesse": 1}},
	{"id": &"calm", "min": 70, "label": "안정", "mods": {"willpower": 1}},
	{"id": &"normal", "min": 51, "label": "보통", "mods": {}},
	{"id": &"uneasy", "min": 31, "label": "불안", "mods": {"willpower": -1, "investigation": -1}},
	{"id": &"anxious", "min": 11, "label": "극심한 불안", "mods": {"willpower": -2, "investigation": -1, "agility": -1}},
	{"id": &"panic", "min": 0, "label": "공황", "mods": {"willpower": -2, "investigation": -2, "agility": -1, "strength": -1, "finesse": -1}},
]
const EFFECT_ID_PREFIX: String = "cond_sanity_"


static func get_tier_index(sanity: int) -> int:
	for i: int in range(TIERS.size()):
		if sanity >= int(TIERS[i]["min"]):
			return i
	return TIERS.size() - 1


static func get_tier(sanity: int) -> Dictionary:
	return TIERS[get_tier_index(sanity)]


## 이로운 단계는 1, 해로운 단계는 -1, 보통은 0
static func get_tier_sign(tier: Dictionary) -> int:
	var total: int = 0
	for amount: int in (tier["mods"] as Dictionary).values():
		total += amount
	return signi(total)


## 단계의 정신력 범위: "90~100"
static func format_range(index: int) -> String:
	return "%d~%d" % [int(TIERS[index]["min"]), 100 if index == 0 else int(TIERS[index - 1]["min"]) - 1]
