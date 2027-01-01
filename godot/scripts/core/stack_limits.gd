extends RefCounted
## 가방에서 같은 물건을 한 칸(xN)에 겹쳐 담는 한도. 넘으면 새 칸을 쓴다.
## 가방 한도는 칸 수로 센다. 저장에는 물건이 한 개씩 따로 들어 있어 수량은 바뀌지 않는다.
## 작고 가벼운 것은 많이, 부피가 크거나 손에 드는 장비는 적게 겹친다.

const DEFAULT_LIMIT: int = 5
const LIMITS: Dictionary = {
	# 음식과 물
	"canned_food": 3, "dried_meat": 5, "ration_pack": 3, "chocolate": 5, "coffee": 5, "wild_berry": 5, "raw_meat": 3, "cooked_meat": 3,
	"water_bottle": 3, "polluted_water": 3, "empty_bottle": 5,
	# 기호품
	"book": 2, "playing_cards": 2, "music_box": 1,
	# 의약품
	"purification_tablet": 10, "painkiller": 5, "antibiotics": 5, "bandage": 5, "wild_herb": 5, "syringe": 5, "disinfectant": 3, "medkit": 2,
	# 전투와 신호
	"ammo_box": 3, "smoke_bomb": 3, "signal_flare": 3, "energy_drink": 3,
	# 재료
	"branch": 5, "stone": 5, "cloth": 5, "scrap_metal": 5, "matches": 5, "flint": 5, "hide": 3, "rope": 3, "duct_tape": 3,
	# 엔딩 단서와 연구 재료
	"radio_clue": 5, "mutation_sample": 3, "culture_reagent": 3,
	# 작은 도구
	"lockpick": 3, "torch": 3, "snare": 2,
	# 큰 도구, 무기, 방어구
	"hand_pump": 1, "campfire": 1, "tent": 1, "raft": 1, "grappling_hook": 1, "crowbar": 1, "knife": 1, "scrap_knife": 1, "axe": 1, "spear": 1, "iron_pipe": 1, "machete": 1,
	"compass": 1, "flashlight": 1, "binoculars": 1, "multitool": 1, "rag_clothes": 1, "leather_vest": 1, "helmet": 1, "bulletproof_vest": 1,
	"pistol": 1, "shotgun": 1, "hunting_rifle": 1, "winter_coat": 1,
}


static func get_limit(item_id: String) -> int:
	return int(LIMITS.get(item_id.strip_edges().to_lower(), DEFAULT_LIMIT))


## 같은 키인 카드끼리만 겹친다. 남은 내구도가 다르면 따로 둔다.
static func stack_key(card: Dictionary) -> String:
	var key: String = str(card.get("id", "?")).strip_edges()
	if card.has("durability"):
		key += "|d:%d" % int(card.get("durability", 0))
	return key


## 이 카드들이 차지하는 가방 칸 수
static func count_slots(cards: Array) -> int:
	return cards.size() - _find_stacked(cards).size()


## 한도를 넘는 칸에 들어 있는 카드의 위치(먼저 얻은 것부터 칸을 채운다). 위치를 키로 돌려준다.
static func over_limit_indices(cards: Array, slot_limit: int) -> Dictionary:
	var over: Dictionary = {}
	var slot_of: Dictionary = {} # 키 -> [채우는 중인 칸 번호, 담은 수]
	var used: int = 0
	for i: int in range(cards.size()):
		var key: String = stack_key(cards[i])
		var slot: Array = slot_of.get(key, [])
		if slot.is_empty() or int(slot[1]) >= get_limit(str(cards[i].get("id", ""))):
			slot = [used, 0]
			slot_of[key] = slot
			used += 1
		slot[1] = int(slot[1]) + 1
		if int(slot[0]) >= slot_limit:
			over[i] = true
	return over


## 이미 있는 칸에 겹쳐 들어가 칸을 새로 쓰지 않는 카드의 위치
static func _find_stacked(cards: Array) -> Array[int]:
	var stacked: Array[int] = []
	var filled: Dictionary = {} # 키 -> 마지막 칸에 담은 수
	for i: int in range(cards.size()):
		var key: String = stack_key(cards[i])
		var count: int = int(filled.get(key, 0))
		if count > 0 and count < get_limit(str(cards[i].get("id", ""))):
			stacked.append(i)
			filled[key] = count + 1
		else:
			filled[key] = 1
	return stacked
