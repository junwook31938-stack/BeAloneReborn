class_name RestRecovery
extends RefCounted
## 밤잠 체력 회복과 식중독 규칙. 난이도마다 다른 회복량(sleep_hp, sleep_hp_per_ap, sleep_bleed)은 GameState.DIFFICULTY_PRESETS에 있고, 나머지 수치는 모두 여기에 있다.

## 회복량에 곱하는 비율(%). 겹치면 모두 곱한다. 0이면 그날 밤은 회복하지 않는다.
const FACTOR_PCT: Dictionary = {
	&"hunger": 0,         # 허기 0
	&"thirst": 0,         # 갈증 0
	&"hypothermia": 0,    # 체온 35.0℃ 이하
	&"hyperthermia": 0,   # 체온 38.5℃ 이상
	&"frostbite": 0,      # 한파에 언 밤
	&"infected": 75,      # 감염 30 이상
	&"worse": 50,         # 감염 50 이상
	&"severe": 0,         # 감염 70 이상
	&"critical": 0,       # 감염 100
	&"high_stress": 75,   # 정신력 30 이하
	&"food_poisoning": 50,
	&"lull": 120,         # 안정기(이완기): 수면 체력 회복 +20%
}
const FACTOR_LABELS: Dictionary = {
	&"hunger": "허기 부족", &"thirst": "갈증 부족", &"hypothermia": "저체온증", &"hyperthermia": "고열", &"frostbite": "한파",
	&"infected": "감염", &"worse": "감염", &"severe": "감염", &"critical": "감염", &"high_stress": "극심한 불안", &"food_poisoning": "식중독", &"bleeding": "출혈", &"lull": "안정기",
}

## 쓰면 그날 밤 출혈로 체력이 줄지 않는 의약품과 그 활성 효과 ID
const BLEEDING_STOPPERS: Array[String] = ["bandage", "medkit"]
const BLEEDING_STOPPED_ID: String = "bleed_stopped"

const FOOD_POISONING_ID: String = "food_poisoning" # 활성 효과 ID
const FOOD_POISONING_NIGHTS: int = 3
## 먹었을 때 식중독에 걸릴 확률
const FOOD_POISONING_CHANCE: Dictionary = {"raw_meat": 0.5, "polluted_water": 0.35}
const FOOD_POISONING_CURES: Array[String] = ["antibiotics"]
## 식중독일 때 음식의 체력·허기 회복에 곱하는 비율(%). 갈증은 줄지 않는다.
const FOOD_POISONING_FOOD_PCT: int = 50


## 하룻밤의 체력 변화 내역. losses는 이미 정해진 피해 [{"id", "amount"}], factors는 회복을 줄이는 상태의 ID다.
## 출혈은 회복에서 빼는 고정 피해라, 푹 쉬면 조금 낫고 바로 자면 오히려 줄어든다.
static func build_report(ap: int, base_hp: int, hp_per_ap: int, factors: Array[StringName], losses: Array[Dictionary]) -> Dictionary:
	var pct: float = 100.0
	for id: StringName in factors:
		pct *= float(FACTOR_PCT[id]) / 100.0
	var ap_bonus: int = maxi(0, ap) * hp_per_ap
	var total_loss: int = 0
	for loss: Dictionary in losses:
		total_loss += int(loss["amount"])
	return {
		"ap": maxi(0, ap), "base": base_hp, "ap_bonus": ap_bonus, "pct": roundi(pct),
		"heal": roundi(float(base_hp + ap_bonus) * pct / 100.0),
		"factors": factors, "losses": losses, "total_loss": total_loss,
	}


## 내역대로 하룻밤을 지낸 뒤의 체력. 다른 피해로 죽으면 회복하지 않고, 출혈만으로는 자다가 죽지 않는다.
static func get_next_hp(hp: int, max_hp: int, report: Dictionary) -> int:
	var bleeding: int = 0
	for loss: Dictionary in report["losses"]:
		if loss["id"] == &"bleeding":
			bleeding = int(loss["amount"])
	var after_loss: int = hp - (int(report["total_loss"]) - bleeding)
	return clampi(after_loss + int(report["heal"]) - bleeding, 1, max_hp) if after_loss > 0 else 0


## 식중독일 때 음식 한 장의 변화량. 다른 때와 음식이 아닌 카드는 그대로 돌려준다.
static func adjust_food_delta(delta: Dictionary, is_food: bool, is_poisoned: bool) -> Dictionary:
	if not is_food or not is_poisoned:
		return delta
	var out: Dictionary = delta.duplicate()
	for key: String in ["hp", "hunger"]:
		if int(out.get(key, 0)) > 0:
			out[key] = ceili(float(int(out[key]) * FOOD_POISONING_FOOD_PCT) / 100.0)
	return out
