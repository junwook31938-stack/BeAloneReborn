class_name CrisisSystem
extends RefCounted
## 10일마다 찾아오는 예고된 위기(한파, 좀비 떼). 언제 무엇이 오는지는 월드 시드와 날짜로 정해지므로 따로 저장하지 않는다.
## 좀비 떼는 HexGrid의 적 가운데 member의 horde가 true인 좀비다. 규칙에 쓰는 난이도별 수치는 모두 여기에 둔다.

const COLD_WAVE: StringName = &"cold_wave"
const HORDE: StringName = &"horde"
const LABELS: Dictionary = {COLD_WAVE: "한파", HORDE: "좀비 떼"}
const HINTS: Dictionary = {COLD_WAVE: "모닥불, 방한 외투, 거점으로 대비하세요", HORDE: "덫을 놓거나 숲에 조용히 숨으세요"}
const INTERVAL_DAYS: int = 10 # GameState.BALANCE_PARAMS의 crisis_interval로 바꿀 수 있다
const WARNING_DAYS: int = 3
const HORDE_DAYS: int = 4 # WARNING_DAYS와 더해도 간격보다 짧아야 한다
const SURVIVED_STRESS: int = -10

# 한파: 외기가 drop만큼 더 내려가되 floor 밑으로는 가지 않는다. 체감 온도가 FROSTBITE_FELT_TEMP보다 낮은 밤마다 체력을 잃는다
const FROSTBITE_FELT_TEMP: float = 4.0
const COLD_WAVE_RULES: Dictionary = {
	&"easy": {"nights": 2, "drop": 13.0, "floor": -20.0, "hp_loss": 5},
	&"normal": {"nights": 3, "drop": 15.0, "floor": -22.0, "hp_loss": 8},
	&"hardcore": {"nights": 3, "drop": 18.0, "floor": -22.0, "hp_loss": 12},
}

# 좀비 떼: 60일차부터 한 체 늘어난다. 적 한 체의 세기는 난이도 배율이 따로 올린다.
const HORDE_SIZE: Dictionary = {&"easy": 3, &"normal": 4, &"hardcore": 4}
const HORDE_GROWTH_DAYS: int = 60
const HORDE_MAX_GROWTH: int = 1
const HORDE_DISTANCE: Vector2i = Vector2i(4, 6) # 나타나는 거리(칸): 최소, 최대
const HORDE_STEPS: int = 2 # 떼로 움직이는 좀비가 한 턴에 가는 칸 수
const HIDE_NOISE_LIMIT: int = 3 # 숲에 숨고 누적 소음이 이보다 작으면 떼가 방향을 잃는다


## 그날 예고 중이거나 진행 중인 위기. 없으면 빈 Dictionary.
## {"kind", "label", "index": 몇 번째 위기, "start": 시작하는 날, "end": 끝난 다음 날, "active": 진행 중, "days": 시작까지 또는 끝까지 남은 날}
static func get_crisis(state: Node, day: int) -> Dictionary:
	var interval: int = maxi(WARNING_DAYS + HORDE_DAYS, int(state.call("get_balance", "crisis_interval")))
	var index: int = (day + WARNING_DAYS) / interval
	var start: int = index * interval
	if index < 1 or start < int(state.get("crisis_from_day")):
		return {}
	if not bool(state.call("is_endless_mode")) and start >= int(state.get("target_survival_days")):
		return {}
	var kind: StringName = _pick_kind(int(state.get("world_seed")), index)
	var end: int = start + (HORDE_DAYS if kind == HORDE else int(COLD_WAVE_RULES[state.get("difficulty")]["nights"]))
	if day >= end:
		return {}
	var is_active: bool = day >= start
	return {"kind": kind, "label": LABELS[kind], "index": index, "start": start, "end": end, "active": is_active, "days": end - day if is_active else start - day}


## 두 번마다 한파와 좀비 떼가 한 번씩, 순서는 시드에 따라 섞인다. 같은 위기는 많아야 두 번 이어진다.
static func _pick_kind(seed_value: int, index: int) -> StringName:
	var is_cold_first: bool = posmod(hash([seed_value, (index - 1) / 2, "crisis"]), 2) == 0
	return COLD_WAVE if ((index - 1) % 2 == 0) == is_cold_first else HORDE


# ==============================================================================
# 한파
# ==============================================================================
static func get_outdoor_temp(state: Node, base_temp: float, day: int) -> float:
	var crisis: Dictionary = get_crisis(state, day)
	if crisis.is_empty() or not bool(crisis["active"]) or crisis["kind"] != COLD_WAVE:
		return base_temp
	var rules: Dictionary = COLD_WAVE_RULES[state.get("difficulty")]
	return minf(base_temp, maxf(base_temp - float(rules["drop"]), float(rules["floor"])))


## day의 밤을 felt_temp로 보냈을 때 동상으로 잃는 체력
static func get_frostbite_loss(state: Node, felt_temp: float, day: int) -> int:
	var crisis: Dictionary = get_crisis(state, day)
	if crisis.is_empty() or not bool(crisis["active"]) or crisis["kind"] != COLD_WAVE or felt_temp >= FROSTBITE_FELT_TEMP:
		return 0
	return int(COLD_WAVE_RULES[state.get("difficulty")]["hp_loss"])


# ==============================================================================
# 좀비 떼
# ==============================================================================
static func get_horde_size(difficulty: StringName, day: int) -> int:
	return int(HORDE_SIZE[difficulty]) + mini(HORDE_MAX_GROWTH, day / HORDE_GROWTH_DAYS)


## 떼가 오는 방향(HexGrid.AXIAL_DIRECTIONS의 순번). 예고와 실제가 같다.
static func get_horde_direction(state: Node, index: int) -> int:
	return posmod(hash([int(state.get("world_seed")), index, "horde_dir"]), HexGrid.AXIAL_DIRECTIONS.size())


static func is_horde_member(member: Dictionary) -> bool:
	return bool(member.get("horde", false))


static func count_horde(grid: HexGrid) -> int:
	var count: int = 0
	for entry: Dictionary in grid.get_hostile_entities():
		count += HexGrid.get_entity_members(entry["entity"]).filter(is_horde_member).size()
	return count


## 예고한 방향의 걸어올 수 있는 칸에 떼를 흩어 놓는다. 그쪽에 자리가 모자라면 가까운 방향부터 채운다. 놓은 칸을 돌려준다.
static func spawn_horde(grid: HexGrid, size: int, direction: int, day: int) -> Array[Vector2i]:
	if grid.dynamic_expansion_enabled:
		grid.expand_around(grid.player_coord, HORDE_DISTANCE.y + 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, day, "horde"])
	var aim: Vector2 = HexGrid.axial_to_pixel(HexGrid.AXIAL_DIRECTIONS[direction], 1.0)
	var candidates: Array[Array] = []
	for coord: Vector2i in grid.get_walkable_within(grid.player_coord, HORDE_DISTANCE.y + 2):
		var distance: int = HexGrid.hex_distance(grid.player_coord, coord)
		if distance < HORDE_DISTANCE.x or distance > HORDE_DISTANCE.y or grid.get_terrain(coord) == HexGrid.TERRAIN_MARSH:
			continue
		if not grid.get_tile_entity(coord).is_empty() or grid.has_tile_campfire(coord):
			continue
		var angle: float = absf(aim.angle_to(HexGrid.axial_to_pixel(coord - grid.player_coord, 1.0)))
		candidates.append([floori(angle / (PI / 6.0)), rng.randf(), coord])
	candidates.sort() # 각도가 가까운 묶음부터, 묶음 안에서는 무작위
	var placed: Array[Vector2i] = []
	for candidate: Array in candidates.slice(0, size):
		grid.set_tile_entity_members(candidate[2], [{"type": "zombie", "label": "좀비", "threat": "낮음", "horde": true}] as Array[Dictionary])
		placed.append(candidate[2])
	return placed


## 밤마다 적이 움직이기 전에 부른다. 숨지 않았으면 떼가 플레이어가 있는 곳으로 방향을 잡는다. 방향을 잡았으면 true.
static func guide_horde(grid: HexGrid, noise: int) -> bool:
	var is_hidden: bool = grid.is_player_in_cover() and noise < HIDE_NOISE_LIMIT
	for entry: Dictionary in grid.get_hostile_entities():
		if HexGrid.get_entity_members(entry["entity"]).any(is_horde_member):
			grid.set_entity_target(entry["coord"], null if is_hidden else grid.player_coord)
	return not is_hidden


## 위기가 끝나면 남은 떼가 흩어져 사라진다. 떼에 섞인 다른 적은 남는다. 사라진 좀비 수를 돌려준다.
static func disperse_horde(grid: HexGrid) -> int:
	var gone: int = 0
	for entry: Dictionary in grid.get_hostile_entities():
		var members: Array[Dictionary] = HexGrid.get_entity_members(entry["entity"])
		var rest: Array[Dictionary] = members.filter(func(member: Dictionary) -> bool: return not is_horde_member(member))
		if rest.size() < members.size():
			gone += members.size() - rest.size()
			grid.set_tile_entity_members(entry["coord"], rest)
	return gone


# ==============================================================================
# 화면 문구
# ==============================================================================
## 효과 칩에서 보여 줄 규칙과 대비 방법
static func describe(state: Node, crisis: Dictionary) -> String:
	if crisis["kind"] == COLD_WAVE:
		var rules: Dictionary = COLD_WAVE_RULES[state.get("difficulty")]
		return "한파 동안 외기가 최대 %d℃ 더 내려가고, 체감 온도 %d℃ 미만으로 자면 체력 -%d. 모닥불, 방한 외투, 거점이 추위를 막아 줍니다." % [int(rules["drop"]), int(FROSTBITE_FELT_TEMP), int(rules["hp_loss"])]
	return "좀비 %d체가 %d일 동안 쫓아옵니다. 길목에 덫을 놓거나, 소음을 %d 미만으로 줄이고 숲에 숨으면 피할 수 있습니다." % [get_horde_size(state.get("difficulty"), int(crisis["start"])), HORDE_DAYS, HIDE_NOISE_LIMIT]
