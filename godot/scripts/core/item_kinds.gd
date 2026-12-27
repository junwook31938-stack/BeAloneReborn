class_name ItemKinds
extends RefCounted
## 물건의 종류. 이벤트의 판정 보정과 쓰는 물건, 필요한 물건에 물건 id 대신 "@종류"를 적으면 그 종류의 물건은 모두 해당한다.
## 써 버릴 때는 앞에 적힌 물건부터 쓴다. 그래서 흔하고 값싼 것을 앞에 둔다.

const PREFIX: String = "@"
const KINDS: Dictionary = {
	"@weapon": ["scrap_knife", "iron_pipe", "crowbar", "knife", "spear", "machete", "axe", "pistol", "hunting_rifle", "shotgun"],
	"@blade": ["scrap_knife", "knife", "machete", "axe"],
	"@firearm": ["pistol", "hunting_rifle", "shotgun"],
	"@food": ["wild_berry", "dried_meat", "cooked_meat", "canned_food", "ration_pack"], # 생고기는 그대로 먹을 수 없어 뺀다
	"@medicine": ["wild_herb", "bandage", "painkiller", "disinfectant", "syringe", "antibiotics", "medkit"],
	"@luxury": ["playing_cards", "book", "coffee", "chocolate", "music_box"],
	"@fire": ["matches", "flint", "torch"],
	"@light": ["torch", "flashlight"],
	"@tool": ["crowbar", "lockpick", "multitool"],
	"@material": ["branch", "stone", "cloth", "scrap_metal", "rope", "hide", "duct_tape"],
}
const LABELS: Dictionary = {
	"@weapon": "무기", "@blade": "날붙이", "@firearm": "총", "@food": "음식", "@medicine": "약", "@luxury": "사치품", "@fire": "불씨", "@light": "조명", "@tool": "공구", "@material": "재료",
}


static func is_kind(id: String) -> bool:
	return KINDS.has(id)


## 이 이름에 해당하는 물건. 종류가 아니면 자기 자신뿐이다.
static func get_ids(id: String) -> Array:
	return KINDS.get(id, [id])


## 종류로 적은 보정을 물건마다의 보정으로 푼다. 한 물건이 여러 줄에 해당하면 가장 큰 값을 쓴다.
static func expand_bonus(bonus_items: Dictionary) -> Dictionary:
	var expanded: Dictionary = {}
	for key: String in bonus_items:
		for id: String in get_ids(key):
			expanded[id] = maxi(int(bonus_items[key]), int(expanded.get(id, 0)))
	return expanded
