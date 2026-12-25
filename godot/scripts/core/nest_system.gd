class_name NestSystem
extends RefCounted
## 7일마다 하나씩 생기는 좀비 둥지. 없애기 전까지 2일마다 가까운 칸에 좀비를 한 마리 내보내고, 주변 칸의 위험도를 한 단계 올린다.
## 둥지 위에 서서 횃불 하나와 AP 2를 쓰면 태워 없앤다. 위치와 생긴 날은 HexGrid.nests에 있고 맵과 함께 저장된다.

const INTERVAL_DAYS: int = 7 # GameState.BALANCE_PARAMS의 nest_interval로 바꿀 수 있다
const MAX_NESTS: int = 2
const SPAWN_DAYS: int = 2
const SPAWN_RANGE: int = 2 # 좀비가 나오는 범위이자 위험도가 오르는 범위
const BIRTH_DISTANCE: Vector2i = Vector2i(4, 7) # 플레이어에게서 떨어진 거리(칸): 최소, 최대
const MIN_GAP: int = 4 # 둥지끼리 떨어진 거리
const FORGET_DISTANCE: int = 12 # 이보다 멀면 좀비를 내보내지 않고, 새 둥지가 생길 때 자리를 내준다
const EXTRA_CAP: int = 2 # 맵의 적이 상한보다 이만큼 많아질 때까지 좀비를 내보낸다
const BURN_AP: int = 2
const BURN_ITEM: String = "torch"
const RELIC_PCT: int = 10 # 태운 둥지에서 유물이 함께 나올 확률(%)
const REWARDS: Array[String] = ["medkit", "antibiotics", "signal_flare", "ration_pack"]


## 밤이 지날 때 한 번 부른다. {"born": 새 둥지 칸 또는 null, "spawned": 좀비가 나온 칸들}
static func pass_night(grid: HexGrid, state: Node, day: int) -> Dictionary:
	var spawned: Array[Vector2i] = []
	for nest: Vector2i in get_nests(grid):
		if day > int(grid.nests[nest]) and get_days_to_spawn(grid, nest, day - 1) == 1 and HexGrid.hex_distance(grid.player_coord, nest) <= FORGET_DISTANCE:
			var coord: Variant = _spawn_zombie(grid, nest, day)
			if coord != null:
				spawned.append(coord)
	var born: Variant = null
	if day % maxi(1, int(state.call("get_balance", "nest_interval"))) == 0:
		born = _create_nest(grid, state, day)
	return {"born": born, "spawned": spawned}


static func get_nests(grid: HexGrid) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	coords.assign(grid.nests.keys())
	coords.sort()
	return coords


static func is_near_nest(grid: HexGrid, coord: Vector2i) -> bool:
	for nest: Vector2i in grid.nests:
		if HexGrid.hex_distance(nest, coord) <= SPAWN_RANGE:
			return true
	return false


## 다음 좀비가 나오기까지 남은 날. 둥지가 아니면 -1.
static func get_days_to_spawn(grid: HexGrid, coord: Vector2i, day: int) -> int:
	return SPAWN_DAYS - posmod(day - int(grid.nests[coord]), SPAWN_DAYS) if grid.nests.has(coord) else -1


static func get_burn_block_reason(grid: HexGrid, state: Node) -> StringName:
	if not grid.nests.has(grid.player_coord):
		return &"no_nest"
	if int(state.call("count_cards_by_id", BURN_ITEM)) <= 0:
		return &"missing_torch"
	return &"" if int(state.get("current_ap")) >= BURN_AP else &"insufficient_ap"


## 지금 서 있는 둥지를 태운다. 횃불은 가장 닳은 것부터 쓰고, 둥지에 쌓여 있던 희귀 보급품 id를 reward로 돌려준다.
static func burn(grid: HexGrid, state: Node) -> Dictionary:
	var reason: StringName = get_burn_block_reason(grid, state)
	if reason.is_empty() and not bool(state.call("consume_ap", BURN_AP)):
		reason = &"insufficient_ap"
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var cards: Array = state.call("get_cards") as Array
	var torch: int = -1
	for i: int in range(cards.size()):
		if str(cards[i].get("id", "")) == BURN_ITEM and (torch < 0 or int(cards[i].get("durability", 0)) < int(cards[torch].get("durability", 0))):
			torch = i
	state.call("remove_card_at", torch)
	var coord: Vector2i = grid.player_coord
	var reward: String = REWARDS[posmod(hash([grid.map_seed, coord.x, coord.y, int(grid.nests[coord]), "nest_reward"]), REWARDS.size())]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, coord.x, coord.y, int(grid.nests[coord]), "nest_relic"]) # 다시 불러와도 같은 결과
	var relic: Dictionary = state.call("try_grant_random_relic", float(state.call("get_balance", "nest_relic_pct")) / 100.0, rng)
	grid.nests.erase(coord)
	grid.grid_changed.emit()
	return {"ok": true, "reason": &"", "ap_cost": BURN_AP, "reward": reward, "added_relic": relic}


## 폐허와 도시, 아직 못 본 칸을 먼저 고른다. 시드와 날짜로 정해져 다시 불러와도 같은 곳이다.
static func _create_nest(grid: HexGrid, state: Node, day: int) -> Variant:
	if grid.nests.size() >= MAX_NESTS:
		for nest: Vector2i in get_nests(grid):
			if HexGrid.hex_distance(grid.player_coord, nest) > FORGET_DISTANCE:
				grid.nests.erase(nest)
		if grid.nests.size() >= MAX_NESTS:
			return null
	if grid.dynamic_expansion_enabled:
		grid.expand_around(grid.player_coord, BIRTH_DISTANCE.y)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, day, "nest"])
	var evac: Variant = EndingSystem.get_target_coord(state, "evac_coord")
	var walkable: Array[Vector2i] = grid.get_walkable_within(grid.player_coord, BIRTH_DISTANCE.y + 3)
	walkable.sort()
	var candidates: Array[Array] = []
	for coord: Vector2i in walkable:
		var distance: int = HexGrid.hex_distance(grid.player_coord, coord)
		var roll: float = rng.randf()
		if distance < BIRTH_DISTANCE.x or distance > BIRTH_DISTANCE.y or coord == evac or not _is_empty_ground(grid, coord):
			continue
		if get_nests(grid).any(func(nest: Vector2i) -> bool: return HexGrid.hex_distance(nest, coord) < MIN_GAP):
			continue
		var terrain: StringName = grid.get_terrain(coord)
		var is_lair: bool = terrain == HexGrid.TERRAIN_RUINS or terrain == HexGrid.TERRAIN_CITY
		candidates.append([0 if is_lair else 1, 0 if grid.get_visibility(coord) == HexGrid.VisibilityState.UNEXPLORED else 1, roll, coord])
	if candidates.is_empty():
		return null
	candidates.sort()
	var born: Vector2i = candidates[0][3]
	grid.nests[born] = day
	grid.mark_explored(born) # 찾아가거나 피할 수 있게 지도에 보여 준다
	return born


static func _is_empty_ground(grid: HexGrid, coord: Vector2i) -> bool:
	return (
		grid.is_passable(coord) and grid.get_terrain(coord) != HexGrid.TERRAIN_MARSH and grid.get_tile_entity(coord).is_empty()
		and grid.get_poi_type(coord).is_empty() and grid.get_active_event_id(coord).is_empty()
		and not grid.is_spawn_blocked(coord) and grid.get_tile_trap(coord) <= 0
	)


## 둥지와 그 둘레 가운데 플레이어와 붙어 있지 않은 빈칸에 좀비를 놓는다. 적이 너무 많거나 자리가 없으면 null.
static func _spawn_zombie(grid: HexGrid, nest: Vector2i, day: int) -> Variant:
	if grid.get_hostile_count() >= grid.get_current_enemy_cap(day) + EXTRA_CAP:
		return null
	var spots: Array[Vector2i] = grid.get_walkable_within(nest, SPAWN_RANGE).filter(func(coord: Vector2i) -> bool:
		return HexGrid.hex_distance(coord, grid.player_coord) >= 2 and grid.get_tile_entity(coord).is_empty() and not grid.is_spawn_blocked(coord) and grid.get_terrain(coord) != HexGrid.TERRAIN_MARSH
	)
	if spots.is_empty():
		return null
	spots.sort()
	var spot: Vector2i = spots[posmod(hash([grid.map_seed, nest.x, nest.y, day, "nest_spawn"]), spots.size())]
	grid.set_tile_entity(spot, &"zombie", "좀비", "낮음")
	return spot


# ==============================================================================
# 저장
# ==============================================================================
static func export_nests(grid: HexGrid) -> Array:
	return get_nests(grid).map(func(coord: Vector2i) -> Array: return [coord.x, coord.y, int(grid.nests[coord])])


## 둥지가 없던 구버전 세이브는 빈 채로 시작한다.
static func import_nests(grid: HexGrid, raw: Variant) -> void:
	grid.nests.clear()
	if not raw is Array:
		return
	for entry: Variant in raw:
		if entry is Array and (entry as Array).size() >= 3 and grid.nests.size() < MAX_NESTS:
			var coord: Vector2i = Vector2i(int(entry[0]), int(entry[1]))
			if grid.has_tile(coord) and grid.is_passable(coord):
				grid.nests[coord] = int(entry[2])
