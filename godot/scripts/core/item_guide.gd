class_name ItemGuide
extends RefCounted
## 도감의 아이템 쪽이 쓰는 정보. 얻는 곳은 실제로 쓰는 표에서 찾으므로, 표를 고치면 도감도 함께 바뀐다.

const CATEGORY_ORDER: Array[StringName] = [
	ForagingSystem.ITEM_CATEGORY_EQUIPMENT, ForagingSystem.ITEM_CATEGORY_TOOL, ForagingSystem.ITEM_CATEGORY_FOOD,
	ForagingSystem.ITEM_CATEGORY_MEDICINE, ForagingSystem.ITEM_CATEGORY_GENERAL,
]
const WATER_ITEM: String = "polluted_water"
const GameStateScript := preload("res://scripts/core/game_state.gd")


## 도감에 싣는 모든 아이템. 분류별로 모으고, 분류 안에서는 items.json의 순서를 따른다.
static func get_ids() -> Array[String]:
	var ids: Array[String] = []
	var table: Dictionary = ForagingSystem.load_items_table()
	for category: StringName in CATEGORY_ORDER:
		for id: String in table:
			if ForagingSystem.get_item_category(id) == category:
				ids.append(id)
	return ids


## 얻는 곳. {방법: [장소나 상대의 id]}이고, 장소를 따로 적지 않는 방법은 빈 배열이다. 얻을 수 없는 방법은 넣지 않는다.
static func get_sources(item_id: String) -> Dictionary:
	var sources: Dictionary = {}
	if GameStateScript.DEFAULT_STARTING_ITEMS.any(func(card: Dictionary) -> bool: return card["id"] == item_id):
		sources[&"start"] = []
	var forage: Dictionary = ForagingSystem.get_forage_table()
	_add(sources, &"forage", forage.keys().filter(func(terrain: StringName) -> bool: return _has_drop(forage[terrain].get("drops", []), item_id)))
	var sites: Dictionary = ForagingSystem.get_poi_table()
	_add(sources, &"site", sites.keys().filter(func(poi: StringName) -> bool: return _has_drop(sites[poi], item_id)))
	for table: Array in [[&"special", ForagingSystem.get_special_drops()], [&"deep", Tuning.table("deep", SpecialTiles.DEEP_DROPS)]]:
		_add(sources, table[0], table[1].keys().filter(func(type: StringName) -> bool: return int(table[1][type].get(item_id, 0)) > 0))
	if item_id == WATER_ITEM:
		sources[&"water"] = []
	_add(sources, &"hunt", HuntingSystem.SPECIES.keys().filter(func(species: StringName) -> bool: return item_id in HuntingSystem.SPECIES[species]["cards"]))
	_add(sources, &"enemy", CombatSession.get_enemy_intel_catalog({}).filter(func(entry: Dictionary) -> bool: return _has_id(entry["drops"], item_id)).map(func(entry: Dictionary) -> StringName: return StringName(entry["id"])))
	if _has_event_reward(item_id):
		sources[&"event"] = []
	_add(sources, &"trade", TradeSystem.GIVES.keys().filter(func(kind: StringName) -> bool: return TradeSystem.GIVES[kind].any(func(give: Array) -> bool: return give[0] == item_id)))
	if item_id in NestSystem.REWARDS:
		sources[&"nest"] = []
	_add(sources, &"dismantle", ForagingSystem.DETERMINISTIC_DISMANTLE_RECIPES.keys().filter(func(id: String) -> bool: return _has_id(ForagingSystem.DETERMINISTIC_DISMANTLE_RECIPES[id]["outputs"], item_id)))
	return sources


## 이 물건을 만드는 조합법들. 수리와 재장전은 물건이 생기지 않으므로 뺀다.
static func get_recipes(item_id: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for recipe: Dictionary in ForagingSystem.DETERMINISTIC_CRAFT_RECIPES.values():
		if recipe["id"] == item_id and not recipe.has("repair_amount") and not recipe.has("reload"):
			found.append(recipe)
	return found


## 이 물건을 재료로 쓰는 조합의 결과물 (겹치지 않게)
static func get_uses(item_id: String) -> Array[String]:
	var uses: Array[String] = []
	for recipe: Dictionary in ForagingSystem.DETERMINISTIC_CRAFT_RECIPES.values():
		if item_id in recipe["ingredients"] and recipe["id"] != item_id and not recipe["id"] in uses and not recipe.has("repair_amount"):
			uses.append(recipe["id"])
	return uses


static func _add(sources: Dictionary, way: StringName, places: Array) -> void:
	if not places.is_empty():
		sources[way] = places


static func _has_drop(drops: Array, item_id: String) -> bool:
	return drops.any(func(drop: Dictionary) -> bool: return drop["id"] == item_id and int(drop.get("weight", 1)) > 0)


static func _has_id(cards: Array, item_id: String) -> bool:
	return cards.any(func(card: Dictionary) -> bool: return card["id"] == item_id)


## 관리자 화면에서 비중을 0으로 바꾼 이벤트는 나오지 않는다. 황금 상자처럼 원래 0인 이벤트는 다른 규칙으로 나온다.
static func _has_event_reward(item_id: String) -> bool:
	var events: Dictionary = ForagingSystem.get_map_events()
	return events.keys().any(func(id: StringName) -> bool:
		var def: Dictionary = events[id]
		if int(def.get("weight", 0)) <= 0 and int(ForagingSystem.MAP_EVENTS[id].get("weight", 0)) > 0:
			return false
		return _has_reward(def["choices"], item_id) or (ForagingSystem.uses_scene_pools(id) and _has_reward(def.get("scenes", []), item_id))
	)


## 이벤트 자료 안의 보상 목록(cards, pool)에 이 물건이 있는지. 비용(items)은 세지 않는다.
static func _has_reward(node: Variant, item_id: String) -> bool:
	if node is Array:
		return (node as Array).any(func(child: Variant) -> bool: return _has_reward(child, item_id))
	if not node is Dictionary:
		return false
	for key: Variant in node:
		if str(key) in ["cards", "pool"] and (node[key] as Array).any(func(card: Variant) -> bool: return (card["id"] if card is Dictionary else card) == item_id):
			return true
		if _has_reward(node[key], item_id):
			return true
	return false
