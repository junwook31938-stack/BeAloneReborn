extends RefCounted
## 가방에서 같은 물건을 한 카드(xN)에 겹쳐 담는 한도. 넘으면 새 카드로 나뉜다.
## 겹치기는 화면에서 묶어 보여 주는 규칙이다. 저장에는 물건이 한 개씩 따로 들어 있어 수량은 바뀌지 않는다.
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
