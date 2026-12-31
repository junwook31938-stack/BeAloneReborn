class_name CrisisSystem
extends RefCounted
## 10일마다 몰려오는 적(좀비 떼)과 15일마다 오는 한파. 언제 무엇이 오는지는 날짜로, 방향은 월드 시드로 정해지므로 따로 저장하지 않는다. 떼가 한파와 겹치면 한파가 끝난 뒤로 미룬다.
## 떼는 HexGrid의 적 가운데 member의 horde가 true인 적이다. 규칙에 쓰는 난이도별 수치는 모두 여기에 둔다.

const COLD_WAVE: StringName = &"cold_wave"
const HORDE: StringName = &"horde"
const LABELS: Dictionary = {COLD_WAVE: "한파", HORDE: "좀비 떼"}
const HINTS: Dictionary = {COLD_WAVE: "불을 피우고 자리를 지키면 따뜻합니다", HORDE: "덫을 놓거나 숲에 조용히 숨으세요"}
const INTERVAL_DAYS: int = 10 # 떼가 오는 간격. GameState.BALANCE_PARAMS의 crisis_interval로 바꿀 수 있다
const WARNING_DAYS: int = 3
const HORDE_DAYS: int = 4 # 한 턴에 1칸씩 걸어와 닿을 시간
# 한파 일정. GameState.BALANCE_PARAMS의 coldwave_*로 바꿀 수 있다. 목표일 전의 것만 오므로 쉬움 2번, 보통 3번, 하드코어 4번이다
const COLD_FIRST_DAY: int = 15
const COLD_GAP_DAYS: int = 15
const COLD_NIGHTS: int = 4
const COLD_POWER_PCT: int = 100 # 추위와 동상 피해의 세기
const COLD_LAST_PCT: int = 130  # 목표일 전 마지막 한파는 여기에 이만큼 더 곱한다
const COLD_RECOVERY_TEMP: float = 15.0 # 한파가 끝나고 다음 날 넘어갈 때 회복되는 기준 기온(℃)

# 한파: 외기가 drop만큼 더 내려가되 floor 밑으로는 가지 않는다. 체감 온도가 FROSTBITE_FELT_TEMP보다 낮은 밤마다 체력을 잃는다
const FROSTBITE_FELT_TEMP: float = 4.0
const COLD_WAVE_RULES: Dictionary = {
	&"easy": {"drop": 9.0, "floor": -20.0, "hp_loss": 5},
	&"normal": {"drop": 9.0, "floor": -22.0, "hp_loss": 8},
	&"hardcore": {"drop": 8.0, "floor": -22.0, "hp_loss": 12},
}

# 좀비 떼: 몇 번째 떼인지에 따라 [좀비, 약탈자] 수가 늘고, 마지막 값이 계속 쓰인다. 적 한 체의 세기는 난이도 배율이 따로 올린다.
# 약탈자는 흔적을 읽으므로 숨어 있어도 흔적이 많으면 따라온다.
const HORDE_WAVES: Dictionary = {
	&"easy": [[3, 0], [4, 0], [4, 1]],
	&"normal": [[4, 0], [5, 1], [6, 1], [6, 2]],
	&"hardcore": [[4, 1], [5, 1], [6, 2], [7, 2]],
}
const HORDE_DISTANCE: Vector2i = Vector2i(3, 4) # 나타나는 거리(칸): 최소, 최대


## 그날 예고 중이거나 진행 중인 위기. 없으면 빈 Dictionary.
## 진행 중인 위기가 먼저이고, 없으면 예고가 시작된 가장 가까운 위기다.
## {"kind", "label", "index": 몇 번째 떼(한파면 그 앞의 떼), "start": 시작하는 날, "end": 끝난 다음 날, "active": 진행 중, "days": 시작까지 또는 끝까지 남은 날}
static func get_crisis(state: Node, day: int) -> Dictionary:
	return _find_crisis(state, day, true)


## 아직 시작하지 않았고 WARNING_DAYS일 안에 시작하는 가장 가까운 위기. 진행 중인 위기가 있어도 돌려준다. 없으면 빈 Dictionary.
static func get_forecast(state: Node, day: int) -> Dictionary:
	return _find_crisis(state, day, false)


static func _find_crisis(state: Node, day: int, include_active: bool) -> Dictionary:
	var interval: int = maxi(WARNING_DAYS + HORDE_DAYS, int(state.call("get_balance", "crisis_interval")))
	var upcoming: Dictionary = {}
	var cold: Dictionary = get_cold_schedule(state)
	var first: int = cold["first"]
	var gap: int = cold["gap"]
	var nights: int = cold["nights"]
	var spans: Array[Array] = [] # [종류, 순번, 시작, 끝난 다음 날]
	var nearest_wave: int = maxi(0, floori(float(day - first) / float(gap)))
	for k: int in range(nearest_wave, nearest_wave + 2):
		spans.append([COLD_WAVE, k + 1, first + k * gap, first + k * gap + nights])
	for index: int in range(maxi(1, day / interval - 2), day / interval + 2):
		var start: int = get_horde_start(state, index, interval)
		spans.append([HORDE, index, start, start + HORDE_DAYS])
	for span: Array in spans:
		var start: int = span[2]
		var end: int = span[3]
		if day < start - WARNING_DAYS or day >= end or not _is_scheduled(state, start):
			continue
		var is_active: bool = day >= start
		if is_active and not include_active:
			continue
		var crisis: Dictionary = {"kind": span[0], "label": LABELS[span[0]], "index": span[1], "start": start, "end": end, "active": is_active, "days": end - day if is_active else start - day}
		if is_active:
			return crisis # 한파가 먼저 담겨 있어 떼에 가려지지 않는다
		if upcoming.is_empty() or start < int(upcoming["start"]):
			upcoming = crisis
	return upcoming


## 한파의 {"first": 첫날, "gap": 간격, "nights": 길이}. 간격은 떼 하나가 사이에 들어갈 만큼은 벌어진다.
static func get_cold_schedule(state: Node) -> Dictionary:
	var nights: int = maxi(1, int(state.call("get_balance", "coldwave_nights")))
	return {
		"first": maxi(1, int(state.call("get_balance", "coldwave_first"))),
		"gap": maxi(nights + HORDE_DAYS + 1, int(state.call("get_balance", "coldwave_gap"))),
		"nights": nights,
	}


## index번째 떼가 오는 날. 한파와 겹치면 한파가 끝난 다음 날로 미룬다. 그 하루가 있어야 떼를 예고할 수 있다.
static func get_horde_start(state: Node, index: int, interval: int) -> int:
	var cold: Dictionary = get_cold_schedule(state)
	var start: int = index * interval
	var k: int = floori(float(start + HORDE_DAYS - 1 - int(cold["first"])) / float(cold["gap"]))
	if k >= 0:
		var wave: int = int(cold["first"]) + k * int(cold["gap"])
		if start <= wave + int(cold["nights"]) and start + HORDE_DAYS > wave and _is_scheduled(state, wave):
			return wave + int(cold["nights"]) + 1
	return start


## day에 진행 중인 한파의 {"drop", "floor", "hp_loss"}. 한파가 아니면 빈 Dictionary. 세기와 마지막 한파의 가중치를 곱한 값이다.
static func get_cold_rules(state: Node, day: int) -> Dictionary:
	var crisis: Dictionary = get_crisis(state, day)
	if crisis.is_empty() or not bool(crisis["active"]) or crisis["kind"] != COLD_WAVE:
		return {}
	return _scale_cold_rules(state, int(crisis["start"]))


static func _scale_cold_rules(state: Node, start: int) -> Dictionary:
	var rules: Dictionary = COLD_WAVE_RULES[state.get("difficulty")]
	var scale: float = float(state.call("get_balance", "coldwave_power_pct")) / 100.0
	var next_start: int = start + int(get_cold_schedule(state)["gap"])
	if not bool(state.call("is_endless_mode")) and next_start >= int(state.get("target_survival_days")):
		scale *= float(state.call("get_balance", "coldwave_last_pct")) / 100.0
	return {"drop": float(rules["drop"]) * scale, "floor": float(rules["floor"]), "hp_loss": roundi(float(rules["hp_loss"]) * scale)}


## 목표일과 그 뒤에는 오지 않는다. 위기가 없던 세이브는 crisis_from_day 전의 위기를 건너뛴다.
static func _is_scheduled(state: Node, start: int) -> bool:
	return start >= int(state.get("crisis_from_day")) and (bool(state.call("is_endless_mode")) or start < int(state.get("target_survival_days")))


# ==============================================================================
# 한파
# ==============================================================================
static func get_outdoor_temp(state: Node, base_temp: float, day: int) -> float:
	var rules: Dictionary = get_cold_rules(state, day)
	if rules.is_empty():
		return base_temp
	return minf(base_temp, maxf(base_temp - float(rules["drop"]), float(rules["floor"])))


## day의 밤을 felt_temp로 보냈을 때 동상으로 잃는 체력
static func get_frostbite_loss(state: Node, felt_temp: float, day: int) -> int:
	var rules: Dictionary = get_cold_rules(state, day)
	if rules.is_empty() or felt_temp >= FROSTBITE_FELT_TEMP:
		return 0
	return int(rules["hp_loss"])


# ==============================================================================
# 좀비 떼
# ==============================================================================
## index번째 떼의 [좀비 수, 약탈자 수]
static func get_horde_wave(difficulty: StringName, index: int) -> Array:
	var waves: Array = HORDE_WAVES[difficulty]
	return waves[clampi(index, 1, waves.size()) - 1]


static func get_horde_size(difficulty: StringName, index: int) -> int:
	var wave: Array = get_horde_wave(difficulty, index)
	return int(wave[0]) + int(wave[1])


## 떼가 오는 방향(HexGrid.AXIAL_DIRECTIONS의 순번). 예고 시점에 정한 next_horde_dir이 있으면 그대로 쓰고, 없으면 월드 시드로 정한다.
static func get_horde_direction(state: Node, index: int) -> int:
	if state != null:
		var saved: Variant = state.get("next_horde_dir")
		if saved != null and int(saved) >= 0 and int(saved) < HexGrid.AXIAL_DIRECTIONS.size():
			return int(saved)
	return posmod(hash([int(state.get("world_seed")), index, "horde_dir"]), HexGrid.AXIAL_DIRECTIONS.size())


## 예고 시점에 next_horde_dir가 아직 정해지지 않았으면 월드 시드로 결정해 state에 보관한다.
static func ensure_horde_direction(state: Node, index: int) -> int:
	var dir: int = get_horde_direction(state, index)
	if state != null and state.get("next_horde_dir") != null and int(state.get("next_horde_dir")) != dir:
		state.set("next_horde_dir", dir)
	return dir


static func is_horde_member(member: Dictionary) -> bool:
	return bool(member.get("horde", false))


static func count_horde(grid: HexGrid) -> int:
	var count: int = 0
	for entry: Dictionary in grid.get_hostile_entities():
		count += HexGrid.get_entity_members(entry["entity"]).filter(is_horde_member).size()
	return count


## 예고한 방향의 걸어올 수 있는 칸에 떼를 흩어 놓는다. 그쪽에 자리가 모자라면 가까운 방향부터 채운다. 놓은 칸을 돌려준다.
## raiders명은 좀비 대신 약탈자다.
static func spawn_horde(grid: HexGrid, size: int, direction: int, day: int, raiders: int = 0) -> Array[Vector2i]:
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
		if not grid.get_tile_entity(coord).is_empty() or grid.is_spawn_blocked(coord):
			continue
		var angle: float = absf(aim.angle_to(HexGrid.axial_to_pixel(coord - grid.player_coord, 1.0)))
		var sector: int = floori(angle / (PI / 6.0)) # 0=정방위, 1=인접 ±1 방위
		var out_of_sight: bool = grid.get_visibility(coord) != HexGrid.VisibilityState.VISIBLE
		var bucket: int = 0 if (sector <= 1 and out_of_sight) else (1 if sector <= 1 else 2)
		candidates.append([bucket, sector, rng.randf(), coord])
	candidates.sort() # 부채꼴·시야 밖 우선, 모자라면 같은 부채꼴 시야 안 → 다른 방위 순으로 폴백
	var placed: Array[Vector2i] = []
	for candidate: Array in candidates.slice(0, size):
		var is_raider: bool = placed.size() >= size - raiders
		var member: Dictionary = {"type": "raider", "label": "약탈꾼", "threat": "보통", "horde": true} if is_raider else {"type": "zombie", "label": "좀비", "threat": "낮음", "horde": true}
		grid.set_tile_entity_members(candidate[3], [member] as Array[Dictionary])
		placed.append(candidate[3])
	return placed


## 밤마다 적이 움직이기 전에 부른다. 은엄폐하지 않았으면 떼가 플레이어가 있는 곳으로 방향을 잡는다.
## 좀비는 흔적을 읽지 못하고, 떼에 섞인 약탈자만 흔적이 많으면 숨어 있어도 따라온다.
## 숨으면 떼라서 알던 방향만 잃고, 직접 보거나 들은 곳은 잊지 않는다. 떼가 하나라도 방향을 잡았으면 true.
static func guide_horde(grid: HexGrid, traces: int) -> bool:
	var is_hidden: bool = grid.is_player_in_cover() or grid.is_in_smoke(grid.player_coord)
	var is_chasing: bool = false
	for entry: Dictionary in grid.get_hostile_entities():
		if HexGrid.get_entity_members(entry["entity"]).any(is_horde_member):
			var is_led: bool = not is_hidden or (traces >= HexGrid.TRACES_FOLLOW_MIN and not grid.is_in_smoke(grid.player_coord) and HexGrid._has_member_of(entry["entity"], HexGrid.SEARCHER_TYPES))
			if is_led:
				grid.set_entity_target(entry["coord"], grid.player_coord, true)
			elif bool(entry["entity"].get("horde_led", false)):
				grid.set_entity_target(entry["coord"], null)
			is_chasing = is_chasing or is_led or grid.get_hostile_entity_at(entry["coord"]).get("last_seen_coord") == grid.player_coord
	return is_chasing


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
		var rules: Dictionary = _scale_cold_rules(state, int(crisis["start"]))
		return "한파 동안 외기가 최대 %d℃ 더 내려가고, 체감 온도 %d℃ 미만으로 자면 체력 -%d. 모닥불, 따뜻한 옷, 거점이 추위를 막아 줍니다." % [int(rules["drop"]), int(FROSTBITE_FELT_TEMP), int(rules["hp_loss"])] + "\n" + "밖에서 행동력 1을 쓸 때마다 체온 -%.1f℃. 불 곁에서는 떨어지지 않고, 거점은 절반으로, 옷은 따뜻할수록 더 줄여 줍니다." % float(state.call("get_balance", "cold_ap_drop"))
	var wave: Array = get_horde_wave(state.get("difficulty"), int(crisis["index"]))
	var text: String = "좀비 %d체가 %d일 동안 몰려옵니다. 길목에 덫을 놓거나 숲, 폐허, 도시처럼 숨을 수 있는 칸에 있으면 피할 수 있습니다." % [int(wave[0]), HORDE_DAYS]
	if int(wave[1]) > 0:
		text += "\n" + "약탈자 %d명도 섞여 있습니다. 약탈자는 흔적이 %d 이상이면 숨어 있어도 찾아옵니다." % [int(wave[1]), HexGrid.TRACES_FOLLOW_MIN]
	return text
