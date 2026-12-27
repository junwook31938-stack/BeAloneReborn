class_name HuntingSystem
extends RefCounted
## 토끼·사슴의 발자국, 추적, 사냥, 덫 사냥. 지도가 어수선해지지 않게 발자국은 한 번에 한 줄기만 둔다.
## 상태는 HexGrid.animal_trail에 있고 타일과 함께 저장된다:
## {"species", "path": 발자국이 지나간 칸(마지막이 동물이 있는 칸), "found": 찾아낸 마지막 순번, "last_day": 남아 있는 마지막 날, "caught": 덫에 걸린 칸 또는 null}

const EVENT_HUNT: StringName = &"hunt"
const TRACK_TERRAINS: Array[StringName] = [HexGrid.TERRAIN_FOREST, HexGrid.TERRAIN_FARMLAND]
const TRACK_CHANCE: float = 0.50 # 숲·농지에 들어갈 때 발자국을 찾을 확률. GameState.BALANCE_PARAMS의 track_pct로 바꿀 수 있다
const DEER_SHARE: Dictionary = {HexGrid.TERRAIN_FOREST: 0.45, HexGrid.TERRAIN_FARMLAND: 0.25}
const TRAIL_DAYS: int = 3 # 찾은 날을 포함해 발자국이 남아 있는 날 수. 덫에 걸린 동물도 같은 기간 남는다
const HUNT_TRACES: int = 1
const HUNT_STAT: String = "agility"
## items: 판정에 더하는 물건. 총은 장착하고 탄약이 있을 때만 돕고, 쏘면 탄약 1발과 총소리가 든다.
const SPECIES: Dictionary = {
	&"rabbit": {"label": "토끼", "steps": Vector2i(2, 3), "dc": 7, "items": {"spear": 2, "knife": 1, "scrap_knife": 1, "machete": 1, "pistol": 3, "hunting_rifle": 5, "shotgun": 6}, "trap_chance": 0.40, "cards": ["raw_meat", "hide"]},
	&"deer": {"label": "사슴", "steps": Vector2i(3, 4), "dc": 10, "items": {"spear": 2, "knife": 1, "scrap_knife": 1, "machete": 1, "pistol": 3, "shotgun": 5, "hunting_rifle": 6}, "trap_chance": 0.20, "cards": ["raw_meat", "raw_meat", "raw_meat", "hide", "hide"]},
}


static func _make_rng(grid: HexGrid, coord: Vector2i, day: int, salt: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, day, coord.x, coord.y, salt])
	return rng


# ==============================================================================
# 발견과 추적
# ==============================================================================
## 플레이어가 칸에 들어설 때 부른다. &"found" 새 발자국, &"step" 다음 발자국, &"near" 바로 앞에 동물, &"arrived" 동물이 있는 칸, &"" 없음
static func enter_tile(grid: HexGrid, coord: Vector2i, day: int, chance: float) -> StringName:
	if grid.animal_trail.is_empty():
		return &"found" if _try_find_trail(grid, coord, day, chance) else &""
	var trail: Dictionary = grid.animal_trail
	if trail["caught"] != null:
		return &""
	var path: Array[Vector2i] = trail["path"]
	var index: int = path.find(coord)
	if index == path.size() - 1:
		trail["found"] = index
		return &"arrived"
	if index <= int(trail["found"]):
		return &""
	trail["found"] = index
	return &"near" if index == path.size() - 2 else &"step"


## 날짜와 좌표로 정해지는 난수라 저장·로드로 다시 굴려도 결과가 같다.
static func _try_find_trail(grid: HexGrid, coord: Vector2i, day: int, chance: float) -> bool:
	if day < grid.next_trail_day or not TRACK_TERRAINS.has(grid.get_terrain(coord)):
		return false
	if not grid.get_active_event_id(coord).is_empty() or not grid.get_tile_entity(coord).is_empty():
		return false
	var rng: RandomNumberGenerator = _make_rng(grid, coord, day, "tracks")
	if rng.randf() >= chance:
		return false
	return start_trail(grid, coord, &"deer" if rng.randf() < float(DEER_SHARE[grid.get_terrain(coord)]) else &"rabbit", day, rng)


static func start_trail(grid: HexGrid, coord: Vector2i, species: StringName, day: int, rng: RandomNumberGenerator) -> bool:
	var steps: Vector2i = SPECIES[species]["steps"]
	if grid.dynamic_expansion_enabled:
		grid.expand_around(coord, steps.y)
	for length: int in range(rng.randi_range(steps.x, steps.y), steps.x - 1, -1):
		var path: Array[Vector2i] = [coord]
		if _grow_path(grid, path, length, rng):
			grid.animal_trail = {"species": species, "path": path, "found": 0, "last_day": day + TRAIL_DAYS - 1, "caught": null}
			return true
	return false


## 시작 칸에서 한 걸음마다 멀어지는 길을 찾는다. 방금 지나온 칸으로는 이어지지 않는다.
static func _grow_path(grid: HexGrid, path: Array[Vector2i], length: int, rng: RandomNumberGenerator) -> bool:
	if path.size() > length:
		return true
	var options: Array[Vector2i] = []
	for neighbor: Vector2i in HexGrid.get_neighbors(path[-1]):
		if HexGrid.hex_distance(path[0], neighbor) == path.size() and neighbor != grid.last_player_coord and _can_animal_enter(grid, neighbor, path.size() == length):
			options.append(neighbor)
	while not options.is_empty():
		path.append(options.pop_at(rng.randi_range(0, options.size() - 1)))
		if _grow_path(grid, path, length, rng):
			return true
		path.pop_back()
	return false


static func _can_animal_enter(grid: HexGrid, coord: Vector2i, is_last: bool) -> bool:
	if not grid.has_tile(coord) or not grid.is_passable(coord) or grid.get_terrain(coord) == HexGrid.TERRAIN_CITY or not grid.get_tile_entity(coord).is_empty():
		return false
	return not is_last or grid.get_poi_type(coord).is_empty() and grid.get_active_event_id(coord).is_empty()


## 칸에 그리고 적을 내용. state: &"tracks" 가장 최근에 찾은 발자국(next로 이어짐), &"animal" 동물이 보임, &"caught" 덫에 걸림
static func get_tile_info(grid: HexGrid, coord: Vector2i, day: int) -> Dictionary:
	var trail: Dictionary = grid.animal_trail
	if trail.is_empty():
		return {}
	var path: Array[Vector2i] = trail["path"]
	var found: int = int(trail["found"])
	var info: Dictionary = {"species": trail["species"], "label": SPECIES[trail["species"]]["label"], "days_left": maxi(1, int(trail["last_day"]) - day + 1)}
	if trail["caught"] != null:
		info["state"] = &"caught"
		return info if coord == trail["caught"] else {}
	if coord == path[-1] and found >= path.size() - 2:
		info["state"] = &"animal"
		return info
	if coord == path[found]:
		info["state"] = &"tracks"
		info["next"] = path[found + 1]
		return info
	return {}


static func end_trail(grid: HexGrid, day: int) -> void:
	grid.animal_trail = {}
	grid.next_trail_day = day + 1


# ==============================================================================
# 덫과 하룻밤
# ==============================================================================
static func is_on_trail(grid: HexGrid, coord: Vector2i) -> bool:
	return not grid.animal_trail.is_empty() and grid.animal_trail["caught"] == null and (grid.animal_trail["path"] as Array).has(coord)


## 날이 바뀔 때 한 번 부른다. 길목의 덫에 걸리는지 보고, 오래된 발자국을 지운다. 일어난 일이 없으면 빈 Dictionary.
## event: &"caught" 덫에 걸림, &"faded" 발자국이 사라짐, &"stolen" 거두지 않은 사냥감이 사라짐
static func pass_night(grid: HexGrid, day: int) -> Dictionary:
	var trail: Dictionary = grid.animal_trail
	if trail.is_empty():
		return {}
	var spec: Dictionary = SPECIES[trail["species"]]
	var result: Dictionary = {"species": trail["species"], "label": spec["label"]}
	if trail["caught"] == null:
		for coord: Vector2i in trail["path"]:
			if grid.get_tile_trap(coord) <= 0 or coord == grid.player_coord or not grid.get_tile_entity(coord).is_empty():
				continue
			if _make_rng(grid, coord, day, "snare").randf() < float(spec["trap_chance"]): # 덫을 여러 개 놓으면 칸마다 따로 굴린다
				trail["caught"] = coord
				trail["last_day"] = day + TRAIL_DAYS - 1
				grid.set_tile_trap(coord, grid.get_tile_trap(coord) - 1)
				result["event"] = &"caught"
				result["coord"] = coord
				return result
	if day <= int(trail["last_day"]):
		return {}
	result["event"] = &"faded" if trail["caught"] == null else &"stolen"
	end_trail(grid, day)
	return result


## 덫에 걸린 동물이 있는 칸이면 사냥감 카드를 돌려주고 흔적을 끝낸다.
static func collect_catch(grid: HexGrid, coord: Vector2i, foraging: ForagingSystem, day: int) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if grid.animal_trail.is_empty() or grid.animal_trail["caught"] != coord:
		return cards
	for card_id: String in SPECIES[grid.animal_trail["species"]]["cards"]:
		cards.append(foraging.build_reward_card(card_id))
	end_trail(grid, day)
	return cards


# ==============================================================================
# 사냥 판정: 화면과 판정은 맵 이벤트의 것을 그대로 쓴다
# ==============================================================================
static func can_hunt_at(grid: HexGrid, coord: Vector2i) -> bool:
	return is_on_trail(grid, coord) and coord == (grid.animal_trail["path"] as Array)[-1]


## "생고기 3장 · 가죽 2장"처럼 같은 카드를 묶어 적는다.
static func describe_cards(card_ids: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card_id: String in ["raw_meat", "hide"]:
		if card_ids.has(card_id):
			parts.append("%s %d장" % [ForagingSystem.get_item_label(card_id, false), card_ids.count(card_id)])
	return " · ".join(parts)


## 장착하고 탄약이 남은 총의 id. 없으면 빈 글.
static func _get_loaded_gun(state: Node) -> String:
	if state == null or not state.has_method("get_equipped_item"):
		return ""
	var weapon: Dictionary = state.call("get_equipped_item", "weapon") as Dictionary
	var id: String = str(weapon.get("id", ""))
	return id if ItemKinds.KINDS["@firearm"].has(id) and not bool(state.call("is_empty_firearm", weapon)) else ""


## 이번 사냥에서 쏠 총. 가진 물건 가운데 총의 보정이 가장 클 때만 쏜다. 아니면 빈 글.
static func _get_hunt_gun(species: StringName, state: Node) -> String:
	var bonuses: Dictionary = _filter_guns(EventRolls.get_roll(StringName(EventRolls.HUNT_PREFIX + species))["items"], state)
	var gun: String = _get_loaded_gun(state)
	return gun if bonuses.has(gun) else ""


## 가방에 있거나 탄약이 없는 총은 사냥을 돕지 못한다. 다른 물건이 총만큼 도우면 탄약을 아낀다.
static func _filter_guns(bonus_items: Dictionary, state: Node) -> Dictionary:
	var bonuses: Dictionary = ItemKinds.expand_bonus(bonus_items)
	var gun: String = _get_loaded_gun(state)
	for id: String in ItemKinds.KINDS["@firearm"]:
		if id != gun:
			bonuses.erase(id)
	var others: Dictionary = bonuses.duplicate()
	others.erase(gun)
	if int(DiceCombat.find_best_bonus_item(state, others).get("bonus", 0)) >= int(bonuses.get(gun, 0)):
		return others
	return bonuses


## 개는 목표를 낮추고, 장전한 총은 판정을 돕는다.
static func apply_hunt_bonus(options: Dictionary, state: Node) -> void:
	options["dc"] = int(options["dc"]) + CompanionSystem.get_hunt_dc(state)
	options["bonus_items"] = _filter_guns(options["bonus_items"], state)


static func build_offer(grid: HexGrid, coord: Vector2i, state: Node = null) -> Dictionary:
	var species: StringName = grid.animal_trail["species"]
	var spec: Dictionary = SPECIES[species]
	var title: String = "%s 발견" % spec["label"]
	return {
		"triggered": true,
		"reason": &"",
		"source": &"hunt",
		"coord": coord,
		"event_id": EVENT_HUNT,
		"title": title,
		"description": "발자국 끝에서 토끼가 풀을 뜯고 있습니다. 아직 이쪽을 보지 못했습니다." if species == &"rabbit" else "발자국 끝에 사슴이 서 있습니다. 귀를 세우고 주위를 살핍니다.",
		"threat": &"low",
		"art_path": "res://art/items/card_snare.png",
		"choices": EventChoices.prepare(_build_choices(species, state), state),
		"check_type": EVENT_HUNT,
		"check_options": EventRolls.build(StringName(EventRolls.HUNT_PREFIX + species), state, title),
		"combat_on_fail": false,
	}


## 총을 들고 있으면 흔적 대신 총소리가 나고 탄약을 한 발 쓴다.
static func _build_choices(species: StringName, state: Node) -> Dictionary:
	var spec: Dictionary = SPECIES[species]
	var gun: String = _get_hunt_gun(species, state)
	return {
		&"risky": {
			"label": "사냥하기", "check": true,
			"effect": {"noise": int(state.call("get_shot_noise", gun))} if not gun.is_empty() else {"traces": HUNT_TRACES},
			"reward": {"cards": spec["cards"]}, "notes": (["탄약 1발"] if not gun.is_empty() else []) + (["개가 냄새를 쫓음"] if CompanionSystem.has_dog(state) else []), "fail": {"texts": ["동물이 달아남"]},
		},
		&"safe": {"label": "그냥 보내 주기"},
	}


## 선택 결과를 적용한다. 반환 형식은 EndingSystem.resolve와 같다. 어떤 결과든 동물은 이 자리를 떠난다.
static func resolve(choice: StringName, is_success: bool, state: Node, foraging: ForagingSystem, coord: Vector2i, is_great: bool = false) -> Dictionary:
	var grid: HexGrid = foraging.get_hex_grid()
	if grid == null or not can_hunt_at(grid, coord):
		return {"ok": false, "reason": &"no_animal"}
	var spec: Dictionary = SPECIES[grid.animal_trail["species"]]
	var is_hunt: bool = choice == ForagingSystem.EVENT_CHOICE_RISKY
	var added: Array[Dictionary] = []
	var deltas: Dictionary = {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0, "infection": 0}
	var note: String = "%s 놓침" % spec["label"]
	var noise: Dictionary = {}
	var traces_delta: int = 0
	var gun: String = _get_hunt_gun(grid.animal_trail["species"], state) if is_hunt else ""
	if not gun.is_empty():
		noise = foraging.make_noise(int(state.call("get_shot_noise", gun)), coord, &"hunt", true, state)
		state.call("wear_combat_weapon", 1)
	elif is_hunt:
		traces_delta = HUNT_TRACES
		foraging.add_traces(HUNT_TRACES, coord)
	if not is_hunt:
		note = "%s 보내 줌" % spec["label"]
	elif is_success:
		note = "%s 사냥 성공" % spec["label"]
		var card_ids: Array = (spec["cards"] as Array).duplicate()
		if is_great:
			card_ids.append(EventChoices.pick_great_item({"reward": {"cards": spec["cards"]}}, foraging.roll_unit()))
		for card_id: String in card_ids:
			var card: Dictionary = foraging.build_reward_card(card_id)
			if bool(state.call("add_card", card, true)):
				added.append(card)
	end_trail(grid, int(state.get("day")))
	return {
		"triggered": true, "ok": true, "reason": &"", "coord": coord,
		"event_id": EVENT_HUNT, "choice": choice, "title": "%s 발견" % spec["label"],
		"added_cards": added, "skipped_cards": [], "noise": noise, "traces_delta": traces_delta, "vital_deltas": deltas, "story_note": note,
	}


# ==============================================================================
# 저장
# ==============================================================================
static func export_trail(grid: HexGrid) -> Dictionary:
	var trail: Dictionary = grid.animal_trail
	if trail.is_empty():
		return {}
	return {
		"species": String(trail["species"]),
		"path": (trail["path"] as Array).map(func(coord: Vector2i) -> Array: return [coord.x, coord.y]),
		"found": int(trail["found"]),
		"last_day": int(trail["last_day"]),
		"caught": [trail["caught"].x, trail["caught"].y] if trail["caught"] != null else [],
	}


## 구버전 세이브나 잘못된 값이면 발자국이 없는 상태가 된다. 타일을 모두 불러온 뒤에 부른다.
static func import_trail(grid: HexGrid, raw: Variant) -> void:
	grid.animal_trail = {}
	if not (raw is Dictionary) or not SPECIES.has(StringName(str(raw.get("species", "")))) or not (raw.get("path", null) is Array):
		return
	var path: Array[Vector2i] = []
	for pair: Variant in raw["path"]:
		if not (pair is Array) or (pair as Array).size() < 2 or not grid.has_tile(Vector2i(int(pair[0]), int(pair[1]))):
			return
		path.append(Vector2i(int(pair[0]), int(pair[1])))
	if path.size() < 2:
		return
	var caught: Variant = raw.get("caught", [])
	grid.animal_trail = {
		"species": StringName(str(raw["species"])),
		"path": path,
		"found": clampi(int(raw.get("found", 0)), 0, path.size() - 1),
		"last_day": int(raw.get("last_day", 0)),
		"caught": Vector2i(int(caught[0]), int(caught[1])) if caught is Array and (caught as Array).size() >= 2 else null,
	}
