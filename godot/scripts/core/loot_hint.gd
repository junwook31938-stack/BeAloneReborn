class_name LootHint
extends RefCounted
## 시설의 색 힌트: 지붕 색과 소품으로 그 집에서 더 잘 나오는 물건을 알려 준다. 폐가부터 쓴다.
## 맵 시드와 칸으로만 정하므로 저장하지 않으며, 이어해도 같다.

const MEDICINE: StringName = &"medicine" # 붉은 지붕
const FOOD: StringName = &"food" # 초록 지붕
const TOOLS: StringName = &"tools" # 파란 지붕
const NONE: StringName = &""

const NOTES: Dictionary = {
	MEDICINE: "붉은 지붕: 약이 잘 나옵니다",
	FOOD: "초록 지붕: 먹거리가 잘 나옵니다",
	TOOLS: "파란 지붕: 도구가 잘 나옵니다",
}
## 시설마다 힌트가 붙는 비율(%). 나머지는 힌트가 없다.
## 비율을 원래 표에서 그 물건들이 차지하는 비중에 맞춰, 모든 집을 합치면 나오는 물건의 비율이 힌트가 없을 때와 같다.
const SHARES: Dictionary = {
	&"house": {MEDICINE: 17, FOOD: 35, TOOLS: 22},
}


static func get_hint(poi_type: StringName, map_seed: int, coord: Vector2i) -> StringName:
	var roll: int = posmod(hash([map_seed, coord.x, coord.y, "loot_hint"]), 100)
	var shares: Dictionary = SHARES.get(poi_type, {})
	for kind: StringName in shares:
		roll -= int(shares[kind])
		if roll < 0:
			return kind
	return NONE


static func get_kind(entry: Dictionary) -> StringName:
	var tags: Array = entry.get("tags", [])
	if "의약품" in tags:
		return MEDICINE
	return FOOD if "식량" in tags or "수분" in tags else TOOLS


## 힌트가 가리키는 물건의 가중치를 올린 표. 절반은 원래 표에서, 절반은 그 물건들 안에서 뽑는 것과 같다.
static func apply(table: Array[Dictionary], hint: StringName) -> Array[Dictionary]:
	var total: int = 0
	var hinted: int = 0
	for entry: Dictionary in table:
		total += int(entry["weight"])
		hinted += int(entry["weight"]) if get_kind(entry) == hint else 0
	if hint == NONE or hinted == 0:
		return table
	for entry: Dictionary in table:
		if get_kind(entry) == hint:
			entry["base_weight"] = int(entry["weight"]) # 행운은 원래 가중치로 희귀한지 본다
			entry["weight"] = roundi(int(entry["weight"]) * (1.0 + float(total) / hinted))
	return table
