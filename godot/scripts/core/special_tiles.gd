class_name SpecialTiles
extends RefCounted
## 드문 특수 타일(자연경관·건물·위험 지역)의 종류, 배치, 발견 보너스, 진입 효과, 위험 흔적.
## 특수 타일은 시설(poi_type)로 놓이므로 이름·파밍 횟수·그림·저장은 시설의 것을 그대로 쓴다. 여기에 더해 타일마다
## special_type, special_category, discovered, loot_tier, deep_searched, special_used, special_day를 가진다.

const WONDER: String = "wonder"
const BUILDING: String = "building"
const HAZARD: String = "hazard"
const LAB: StringName = &"research_lab"
const MILITARY: StringName = &"military_base"
const VILLAGE: StringName = &"raider_village"
const CONTAMINATED: StringName = &"contaminated_zone"
const HOT_SPRING: StringName = &"hot_spring"
const WATERFALL: StringName = &"pure_waterfall"
const LOOKOUT: StringName = &"cliff_lookout"
const GROVE: StringName = &"ancient_grove"
const RADIO: StringName = &"radio_tower"
const LAB_POI: StringName = &"lab" # 연구소는 예전부터 있던 시설 이름을 그대로 쓴다

# chance: 놓일 수 있는 빈칸 하나마다의 확률. default_drops -1은 바탕 지형을 그대로 채집한다는 뜻. dc: 심층 수색의 목표값
const TYPES: Dictionary = {
	HOT_SPRING: {"label": "천연 온천", "short": "온", "category": WONDER, "chance": 0.008, "terrains": [&"plain", &"forest", &"hill"], "default_drops": -1, "loot_tier": 0, "risk": &"safe"},
	GROVE: {"label": "고대 거목", "short": "목", "category": WONDER, "chance": 0.013, "terrains": [&"forest"], "default_drops": 4, "loot_tier": 1, "risk": &"safe"},
	LOOKOUT: {"label": "전망대", "short": "망", "category": WONDER, "chance": 0.022, "terrains": [&"hill"], "default_drops": -1, "loot_tier": 0, "risk": &"safe"},
	WATERFALL: {"label": "청정 폭포", "short": "폭", "category": WONDER, "chance": 0.011, "terrains": [&"forest", &"hill"], "default_drops": -1, "loot_tier": 0, "risk": &"safe"},
	&"hospital": {"label": "종합병원", "short": "병", "category": BUILDING, "chance": 0.011, "terrains": [&"plain", &"farmland", &"ruins", &"city"], "default_drops": 3, "loot_tier": 2, "risk": &"high", "dc": 7},
	MILITARY: {"label": "군부대", "short": "군", "category": BUILDING, "chance": 0.011, "terrains": [&"plain", &"hill", &"farmland"], "default_drops": 3, "loot_tier": 3, "risk": &"high", "dc": 8},
	LAB: {"label": "연구소", "short": "연", "category": BUILDING, "chance": 0.004, "terrains": [&"plain", &"forest", &"hill", &"city"], "default_drops": 3, "loot_tier": 3, "risk": &"medium", "dc": 7},
	&"junkyard": {"label": "쓰레기장", "short": "쓰", "category": BUILDING, "chance": 0.019, "terrains": [&"plain", &"farmland", &"ruins", &"city"], "default_drops": 5, "loot_tier": 1, "risk": &"medium", "dc": 6},
	RADIO: {"label": "통신탑", "short": "통", "category": BUILDING, "chance": 0.011, "terrains": [&"plain", &"hill"], "default_drops": 2, "loot_tier": 2, "risk": &"medium", "dc": 7},
	VILLAGE: {"label": "약탈꾼 마을", "short": "약", "category": HAZARD, "chance": 0.011, "terrains": [&"plain", &"forest", &"farmland"], "default_drops": 3, "loot_tier": 3, "risk": &"high", "dc": 8},
	CONTAMINATED: {"label": "완전 오염 지대", "short": "오", "category": HAZARD, "chance": 0.011, "terrains": [&"plain", &"forest", &"farmland", &"ruins"], "default_drops": 2, "loot_tier": 1, "risk": &"high"},
}
const ORDER: Array[StringName] = [HOT_SPRING, GROVE, LOOKOUT, WATERFALL, &"hospital", MILITARY, LAB, &"junkyard", RADIO, VILLAGE, CONTAMINATED]
const CATEGORY_LABELS: Dictionary = {WONDER: "자연경관", BUILDING: "건물", HAZARD: "위험 지역"}
const HOME_DISTANCE: int = 4 # 시작 지점에서 이만큼 떨어진 곳부터 나온다
const MIN_GAP: int = 2 # 특수 타일끼리 이 거리 안에는 하나만
const HOME_LAB_DISTANCE: Vector2i = Vector2i(7, 10) # 맵마다 하나는 꼭 있는 연구소
const HIDDEN_LAB_DISTANCE: Vector2i = Vector2i(6, 10)

const DISCOVER_SANITY: Dictionary = {WONDER: 12, BUILDING: 6}
const HOT_SPRING_SANITY: int = 25
const LOOKOUT_RADIUS: int = 5
const CONTAMINATION_HP: int = 8
const CONTAMINATION_INFECTION: int = 10
const VILLAGE_FIRST_FIGHT: float = 0.80
const VILLAGE_NEXT_FIGHT: float = 0.40
const VILLAGE_PAIR_DAY: int = 4 # 이 날부터 마을에서 둘이 함께 덤빈다
const RADIO_AP: int = 1
const RADIO_RADIUS: int = 5
const RADIO_NOISE: int = 3
const RADIO_SEARCH_RADIUS: int = 10

const SEARCH_AP: int = 1
const SEARCH_TRACES: int = 1
const SEARCH_EXTRA_CHANCE: float = 0.35
const DEEP_AP: int = 2
const DEEP_NOISE: int = 3
const DEEP_LOUD_NOISE: int = 6 # 지키는 적이 있는 곳
const DEEP_CARDS: Vector2i = Vector2i(4, 6)
const DEEP_BONUS_ITEMS: Dictionary = {"crowbar": 2, "lockpick": 2} # 둘 다 있으면 앞의 것을 쓴다
const DEEP_WORN_ITEM: String = "lockpick" # 심층 수색에 쓸 때마다 1씩 닳는다
const DEEP_RELIC_PER_TIER: float = 0.10
const GROVE_RELIC_CHANCE: float = 0.10
const GROVE_RELIC: String = "medic_badge" # 약의 효과를 키워 상태 이상을 다스리는 유물
const SEARCH_INFECTION: Dictionary = {&"hospital": 4, &"junkyard": 3}
# 심층 수색을 하면 성공이든 실패든 2~3칸 밖에서 나오는 적
const DEEP_GUARDS: Dictionary = {
	&"hospital": [{"type": &"zombie", "label": "좀비", "threat": "낮음"}, {"type": &"zombie", "label": "좀비", "threat": "낮음"}],
	MILITARY: [{"type": &"raider", "label": "약탈꾼", "threat": "보통"}, {"type": &"zombie", "label": "좀비", "threat": "낮음"}],
	VILLAGE: [{"type": &"raider", "label": "약탈꾼", "threat": "보통"}, {"type": &"scavenger", "label": "방랑 약탈꾼", "threat": "보통"}],
}

# 조용히 훑을 때 나오는 카드와 가중치. 연구소의 것은 ForagingSystem.POI_DROP_TABLES에 있다.
const DROPS: Dictionary = {
	GROVE: {"wild_herb": 45, "wild_berry": 35, "wood_log": 12, "branch": 8},
	&"hospital": {"bandage": 25, "antibiotics": 20, "painkiller": 20, "disinfectant": 20, "medkit": 15, "syringe": 10},
	MILITARY: {"ration_pack": 30, "ammo_box": 22, "bandage": 15, "smoke_bomb": 12, "signal_flare": 10, "pistol": 8, "energy_drink": 8, "helmet": 6},
	&"junkyard": {"empty_bottle": 28, "scrap_metal": 28, "cloth": 22, "duct_tape": 22, "hand_pump": 6, "iron_pipe": 8},
	RADIO: {"radio_clue": 20, "scrap_metal": 25, "duct_tape": 20, "canned_food": 20, "signal_flare": 15, "flashlight": 10},
	VILLAGE: {"canned_food": 22, "water_bottle": 18, "ammo_box": 18, "rope": 14, "knife": 10, "axe": 10, "machete": 8, "pistol": 8},
	CONTAMINATED: {"mutation_sample": 35, "scrap_metal": 25, "cloth": 20, "disinfectant": 20},
}
const DEEP_DROPS: Dictionary = {
	&"hospital": {"medkit": 24, "antibiotics": 24, "syringe": 18, "painkiller": 12, "disinfectant": 12, "mutation_sample": 12},
	MILITARY: {"ammo_box": 28, "ration_pack": 22, "pistol": 14, "shotgun": 10, "hunting_rifle": 10, "medkit": 10, "signal_flare": 6, "culture_reagent": 18, "bulletproof_vest": 9, "helmet": 8, "binoculars": 8},
	LAB: {"antibiotics": 28, "syringe": 26, "medkit": 20, "purification_tablet": 14, "disinfectant": 12},
	&"junkyard": {"scrap_metal": 26, "duct_tape": 24, "cloth": 18, "empty_bottle": 14, "rope": 10, "crowbar": 8, "iron_pipe": 8, "multitool": 8},
	RADIO: {"radio_clue": 14, "signal_flare": 20, "duct_tape": 20, "scrap_metal": 20, "ration_pack": 14, "compass": 12, "binoculars": 10},
	VILLAGE: {"ammo_box": 24, "shotgun": 12, "pistol": 12, "hunting_rifle": 10, "axe": 12, "ration_pack": 16, "medkit": 14, "culture_reagent": 10, "machete": 8, "bulletproof_vest": 5},
}

const TRACE_RANGE: int = 2
const TRACE_HIGH_RANGE: int = 3 # 언덕과 전망대에서는 한 칸 더 멀리 본다
const TRACE_INVESTIGATION: int = 3
const TRACE_LABELS: Dictionary = {&"footprints": "발자국", &"skull": "해골 표지", &"contamination": "오염 흔적"}

# 도감 문구. 첫 줄은 발견하면, 나머지는 겪으면 열린다. [겪은 일의 이름(GameState.discover_trait), 도감 문구]
const TRAITS: Dictionary = {
	HOT_SPRING: [["special:hot_spring", "들어가거나 자면 하루 한 번 체온이 가득 차고 정신력 +25"]],
	GROVE: [["special:ancient_grove", "약초와 열매를 한 번에 2장씩 얻습니다. 가끔 유물이 나옵니다"]],
	LOOKOUT: [["special:cliff_lookout", "처음 오르면 5칸 안이 모두 보입니다"], ["trace", "높은 곳에서는 3칸 안에 숨은 위험의 흔적이 보입니다"]],
	WATERFALL: [["special:pure_waterfall", "들어가면 갈증이 모두 풀립니다. 빈 물병을 모두 깨끗한 물로 채울 수 있습니다"]],
	&"hospital": [["special:hospital", "의약품이 많습니다. 수색할 때마다 감염이 조금 오릅니다"], ["deep:hospital", "심층 수색을 하면 소리를 듣고 좀비가 모여듭니다"]],
	MILITARY: [["special:military_base", "총과 탄약, 전투식량이 있습니다"], ["deep:military_base", "심층 수색을 하면 배양 시약도 나오지만, 경보가 울려 적이 나타납니다"]],
	LAB: [["special:research_lab", "변이 샘플, 배양 시약, 여러 가지 의약품을 모두 모아 오면 백신을 완성합니다"], ["deep:research_lab", "심층 수색으로 정제된 의약품을 얻습니다"]],
	&"junkyard": [["special:junkyard", "빈 물병, 고철, 천, 덕트 테이프가 많습니다. 수색할 때마다 감염이 조금 오릅니다"]],
	RADIO: [["special:radio_tower", "가동하면 주변 5칸이 보이고 연구소와 군부대의 방향을 알려 줍니다"]],
	VILLAGE: [["special:raider_village", "들어가면 약탈꾼이 덤비기 쉽습니다. 좋은 무기와 탄약이 있습니다"], ["deep:raider_village", "심층 수색을 하면 약탈꾼이 더 나타납니다"]],
	CONTAMINATED: [["special:contaminated_zone", "들어갈 때와 턴이 끝날 때마다 체력 -8, 감염 +10. 변이 샘플을 얻을 수 있습니다"]],
}


static func is_hazard(type: StringName) -> bool:
	return TYPES.has(type) and str((TYPES[type] as Dictionary)["category"]) == HAZARD


static func from_poi(poi_type: StringName) -> StringName:
	return LAB if poi_type == LAB_POI else (poi_type if TYPES.has(poi_type) else &"")


static func to_poi(special_type: StringName) -> StringName:
	return LAB_POI if special_type == LAB else special_type


## 심층 수색이 내는 소리의 크기. 지키는 적이 있는 곳은 더 시끄럽다.
static func get_deep_noise(special_type: StringName) -> int:
	return DEEP_LOUD_NOISE if DEEP_GUARDS.has(special_type) else DEEP_NOISE


static func can_deep_search(special_type: StringName) -> bool:
	return DEEP_DROPS.has(special_type)


## {아이템 id: 가중치}를 채집 표 모양으로 바꾼다.
static func build_drop_table(weights: Dictionary) -> Array[Dictionary]:
	var table: Array[Dictionary] = []
	for id: String in weights:
		table.append({"id": id, "weight": int(weights[id])})
	return table


# ==============================================================================
# 배치. 좌표마다 정해진 별도 난수를 써서 같은 시드의 지형·도로·적 배치는 바뀌지 않는다
# ==============================================================================
static func _make_rng(grid: HexGrid, coord: Vector2i, salt: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, coord.x, coord.y, salt])
	return rng


## 새로 만든 칸에 특수 타일을 놓는다. 도로·물·시설·이벤트가 있는 칸은 비켜 간다.
static func try_place(grid: HexGrid, coord: Vector2i) -> void:
	if not grid.is_passable(coord) or grid.is_road_tile(coord) or grid.is_bridge_tile(coord):
		return
	if coord == grid.get_home_lab_coord():
		_put(grid, coord, LAB)
		return
	if HexGrid.hex_distance(Vector2i.ZERO, coord) < HOME_DISTANCE or not grid.get_poi_type(coord).is_empty() or grid.has_event_hint(coord):
		return
	var rng: RandomNumberGenerator = _make_rng(grid, coord, "special")
	var roll: float = rng.randf()
	var terrain: StringName = grid.get_terrain(coord)
	for type: StringName in ORDER:
		var spec: Dictionary = TYPES[type]
		if not (spec["terrains"] as Array).has(terrain):
			continue
		roll -= float(spec["chance"])
		if roll < 0.0:
			if not _has_special_near(grid, coord):
				_put(grid, coord, type)
			return


static func _has_special_near(grid: HexGrid, coord: Vector2i) -> bool:
	for dq: int in range(-MIN_GAP, MIN_GAP + 1):
		for dr: int in range(-MIN_GAP, MIN_GAP + 1):
			var near: Vector2i = coord + Vector2i(dq, dr)
			if HexGrid.hex_distance(coord, near) <= MIN_GAP and not grid.get_special_type(near).is_empty():
				return true
	return false


static func _put(grid: HexGrid, coord: Vector2i, type: StringName) -> void:
	grid.set_tile_event_hint(coord, false)
	grid.set_tile_poi(coord, to_poi(type))


## 이 맵에 꼭 있는 연구소 자리. 시드로만 정해지고, 시작 구역 밖의 걸을 수 있는 땅을 고른다. 없으면 null.
static func find_home_lab(grid: HexGrid) -> Variant:
	var ring: Array[Array] = []
	for q: int in range(-HOME_LAB_DISTANCE.y, HOME_LAB_DISTANCE.y + 1):
		for r: int in range(-HOME_LAB_DISTANCE.y, HOME_LAB_DISTANCE.y + 1):
			var coord: Vector2i = Vector2i(q, r)
			var distance: int = HexGrid.hex_distance(Vector2i.ZERO, coord)
			if distance >= HOME_LAB_DISTANCE.x and distance <= HOME_LAB_DISTANCE.y and HexGrid._get_path_region(coord) != Vector2i.ZERO:
				ring.append([hash([grid.map_seed, q, r, "home_lab"]), coord])
	ring.sort()
	var region: Vector2i = HexGrid._get_path_region(ring[0][1])
	for entry: Array in ring:
		if HexGrid._get_path_region(entry[1]) == region and grid.is_plain_ground(entry[1]):
			return entry[1]
	return null


## 근처에 연구소가 없을 때 아직 못 본 칸 하나를 연구소로 삼는다. 놓은 자리, 자리가 없으면 null.
static func place_hidden_lab(grid: HexGrid) -> Variant:
	var spots: Array[Vector2i] = grid.get_walkable_within(grid.player_coord, HIDDEN_LAB_DISTANCE.y + 4).filter(func(coord: Vector2i) -> bool:
		var distance: int = HexGrid.hex_distance(grid.player_coord, coord)
		return (
			distance >= HIDDEN_LAB_DISTANCE.x and distance <= HIDDEN_LAB_DISTANCE.y and grid.get_visibility(coord) == HexGrid.VisibilityState.UNEXPLORED
			and grid.get_poi_type(coord).is_empty() and not grid.is_road_tile(coord) and not grid.is_bridge_tile(coord)
			and grid.get_tile_entity(coord).is_empty() and not grid.nests.has(coord)
		)
	)
	if spots.is_empty():
		return null
	spots.sort()
	var spot: Vector2i = spots[posmod(hash([grid.map_seed, grid.player_coord.x, grid.player_coord.y, "hidden_lab"]), spots.size())]
	_put(grid, spot, LAB)
	return spot


# ==============================================================================
# 발견과 진입
# ==============================================================================
## 처음 시야에 들어온 특수 타일을 발견한 것으로 바꾸고 정신력을 올린다. [{"coord", "type", "category", "sanity"}]
static func discover_visible(grid: HexGrid, state: Node) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for coord: Vector2i in grid.get_special_coords():
		var tile: Dictionary = grid.get_special_tile(coord)
		if bool(tile["discovered"]) or grid.get_visibility(coord) != HexGrid.VisibilityState.VISIBLE:
			continue
		tile["discovered"] = true
		var type: StringName = tile["special_type"]
		var sanity: int = int(DISCOVER_SANITY.get(tile["special_category"], 0))
		if sanity > 0 and state != null and state.has_method("apply_vital_deltas"):
			state.call("apply_vital_deltas", 0, -sanity, 0, 0)
		if state != null and state.has_method("discover_trait"):
			state.call("discover_trait", "special:%s" % type)
		if type == LAB and state != null and state.get("ending_progress") != null:
			_learn_lab(state, coord)
		found.append({"coord": coord, "type": type, "category": tile["special_category"], "sanity": sanity})
	return found


## 엔딩 창이 직접 찾은 연구소까지의 방향을 보여 주게 한다. 이미 아는 곳이 있으면 그대로 둔다.
static func _learn_lab(state: Node, coord: Vector2i) -> void:
	var progress: Dictionary = state.get("ending_progress")
	if not bool(progress["lab_clue"]):
		progress["lab_clue"] = true
		progress["lab_coord"] = [coord.x, coord.y]


## 특수 타일에 들어섰을 때의 효과. 적용한 것만 담아 돌려준다.
static func enter_tile(grid: HexGrid, state: Node, day: int) -> Dictionary:
	var coord: Vector2i = grid.player_coord
	var type: StringName = grid.get_special_type(coord)
	if type.is_empty() or state == null or not state.has_method("apply_vital_deltas"):
		return {}
	var result: Dictionary = {"type": type}
	result.merge(apply_stay(grid, state, day))
	if type == LOOKOUT and not bool(grid.get_special_tile(coord)["special_used"]):
		grid.get_special_tile(coord)["special_used"] = true
		result["revealed"] = grid.reveal_area(coord, LOOKOUT_RADIUS)
	if type == VILLAGE:
		result["ambush"] = _try_village_fight(grid, coord, day)
	return result


## 들어설 때와 그 자리에서 밤을 보낸 뒤에 받는 효과. 온천은 하루에 한 번만 듣는다.
static func apply_stay(grid: HexGrid, state: Node, day: int) -> Dictionary:
	var type: StringName = grid.get_special_type(grid.player_coord)
	if type.is_empty():
		return {}
	var tile: Dictionary = grid.get_special_tile(grid.player_coord)
	match type:
		HOT_SPRING:
			if int(tile["special_day"]) == day:
				return {}
			tile["special_day"] = day
			state.call("warm_body_temp", 99.0)
			state.call("apply_vital_deltas", 0, -HOT_SPRING_SANITY, 0, 0)
			return {"sanity": HOT_SPRING_SANITY}
		WATERFALL:
			var before: int = int(state.get("thirst"))
			state.call("apply_vital_deltas", 0, 0, 0, int(state.get("max_thirst")))
			return {"thirst": int(state.get("thirst")) - before}
		CONTAMINATED:
			state.call("modify_infection", CONTAMINATION_INFECTION)
			state.call("apply_vital_deltas", -CONTAMINATION_HP, 0, 0, 0)
			return {"hp": -CONTAMINATION_HP, "infection": int(state.call("get_infection_gain", CONTAMINATION_INFECTION))}
	return {}


## 마을에 들어서면 약탈꾼을 플레이어 칸에 놓는다. 그러면 맵에서 적과 겹쳤을 때처럼 전투가 시작된다.
static func _try_village_fight(grid: HexGrid, coord: Vector2i, day: int) -> bool:
	if not grid.get_tile_entity(coord).is_empty():
		return false
	var visits: int = grid.get_visit_count(coord)
	if _make_rng(grid, coord, "village%d" % visits).randf() >= (VILLAGE_FIRST_FIGHT if visits <= 1 else VILLAGE_NEXT_FIGHT):
		return false
	var fighters: Array[Dictionary] = [{"type": "raider", "label": "약탈꾼", "threat": "보통"}]
	if day >= VILLAGE_PAIR_DAY and visits <= 1:
		fighters.append({"type": "scavenger", "label": "방랑 약탈꾼", "threat": "보통"})
	grid.set_tile_entity_members(coord, fighters)
	return true


## 심층 수색 소리를 듣고 2~3칸 밖에서 나오는 적. 둘째부터는 적 상한을 지킨다. 나온 칸들을 돌려준다.
static func spawn_guards(grid: HexGrid, coord: Vector2i, day: int) -> Array[Vector2i]:
	var spawned: Array[Vector2i] = []
	var spots: Array[Vector2i] = grid.get_walkable_within(coord, 5).filter(func(spot: Vector2i) -> bool:
		var distance: int = HexGrid.hex_distance(coord, spot)
		return (distance == 2 or distance == 3) and grid.get_tile_entity(spot).is_empty() and not grid.is_spawn_blocked(spot)
	)
	spots.sort()
	var rng: RandomNumberGenerator = _make_rng(grid, coord, "guards")
	for guard: Dictionary in DEEP_GUARDS.get(grid.get_special_type(coord), []):
		if spots.is_empty() or (not spawned.is_empty() and grid.get_hostile_count() >= grid.get_current_enemy_cap(day)):
			break
		var spot: Vector2i = spots.pop_at(rng.randi_range(0, spots.size() - 1))
		grid.place_fresh_enemy(spot, guard)
		spawned.append(spot)
	return spawned


# ==============================================================================
# 통신탑
# ==============================================================================
static func get_radio_block_reason(grid: HexGrid, state: Node) -> StringName:
	if grid.get_special_type(grid.player_coord) != RADIO:
		return &"no_radio_tower"
	if bool(grid.get_special_tile(grid.player_coord)["special_used"]):
		return &"radio_used"
	return &"" if int(state.get("current_ap")) >= RADIO_AP else &"insufficient_ap"


## 통신탑을 한 번 가동한다. 주변을 보여 주고 아직 못 찾은 연구소와 군부대의 방향을 hints에 담는다.
static func activate_radio(grid: HexGrid, state: Node) -> Dictionary:
	var reason: StringName = get_radio_block_reason(grid, state)
	if reason.is_empty() and not bool(state.call("consume_ap", RADIO_AP)):
		reason = &"insufficient_ap"
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	grid.get_special_tile(grid.player_coord)["special_used"] = true
	var revealed: int = grid.reveal_area(grid.player_coord, RADIO_RADIUS)
	return {"ok": true, "reason": &"", "ap_cost": RADIO_AP, "revealed": revealed, "hints": get_facility_hints(grid)}


## 아직 못 찾은 연구소와 군부대 가운데 가장 가까운 곳들의 방향. 연구소는 없으면 새로 숨겨 둔다.
static func get_facility_hints(grid: HexGrid) -> Array[Dictionary]:
	if grid.dynamic_expansion_enabled:
		grid.expand_around(grid.player_coord, RADIO_SEARCH_RADIUS)
	if not bool(grid.get_direction_hint_to(LAB)["found"]):
		place_hidden_lab(grid)
	var hints: Array[Dictionary] = []
	for type: StringName in [LAB, MILITARY]:
		var hint: Dictionary = grid.get_direction_hint_to(type, true)
		if bool(hint["found"]):
			hints.append(hint)
	return hints


# ==============================================================================
# 위험 흔적
# ==============================================================================
## 눈에 직접 보이지 않는 가까운 위험의 흔적: 칸 -> &"footprints" 떠도는 적 / &"skull" 약탈꾼 마을 / &"contamination" 오염 지대
## 조사가 높거나 언덕·전망대에 서 있을 때만 알아본다.
static func get_danger_traces(grid: HexGrid, state: Node) -> Dictionary:
	var here: Vector2i = grid.player_coord
	var is_high: bool = grid.get_terrain(here) == HexGrid.TERRAIN_HILL or grid.get_special_type(here) == LOOKOUT
	if not is_high and (state == null or not state.has_method("get_effective_stat") or int(state.call("get_effective_stat", "investigation")) < TRACE_INVESTIGATION):
		return {}
	var reach: int = TRACE_HIGH_RANGE if is_high else TRACE_RANGE
	var traces: Dictionary = {}
	for dq: int in range(-reach, reach + 1):
		for dr: int in range(-reach, reach + 1):
			var coord: Vector2i = here + Vector2i(dq, dr)
			if HexGrid.hex_distance(here, coord) > reach or not grid.has_tile(coord) or grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE:
				continue
			match grid.get_special_type(coord):
				VILLAGE:
					traces[coord] = &"skull"
				CONTAMINATED:
					traces[coord] = &"contamination"
				_:
					if not grid.get_hostile_entity_at(coord).is_empty():
						traces[coord] = &"footprints"
	return traces


# ==============================================================================
# 저장
# ==============================================================================
static func export_tile(tile: Dictionary) -> Dictionary:
	if StringName(tile["special_type"]).is_empty():
		return {}
	var data: Dictionary = {}
	for key: String in ["special_type", "special_category"]:
		data[key] = String(tile[key])
	for key: String in ["discovered", "loot_tier", "deep_searched", "special_used", "special_day"]:
		data[key] = tile[key]
	return data


## 특수 타일이 없던 세이브의 연구소는 이미 본 칸이면 발견한 것으로 친다. 불러올 때 보너스를 다시 주지 않게 하려는 것이다.
static func import_tile(tile: Dictionary, data: Dictionary) -> void:
	if StringName(tile["special_type"]).is_empty():
		return
	tile["discovered"] = bool(data.get("discovered", int(tile["visibility"]) != HexGrid.VisibilityState.UNEXPLORED))
	tile["deep_searched"] = bool(data.get("deep_searched", false))
	tile["special_used"] = bool(data.get("special_used", false))
	tile["special_day"] = maxi(0, int(data.get("special_day", 0)))
