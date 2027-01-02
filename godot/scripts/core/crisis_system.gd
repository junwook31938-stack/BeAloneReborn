class_name CrisisSystem
extends RefCounted
## 10일마다 몰려오는 적(좀비 떼)과 15일마다 오는 한파. 언제 무엇이 오는지는 날짜로, 방향은 월드 시드로 정해지므로 따로 저장하지 않는다. 떼가 한파와 겹치면 한파가 끝난 뒤로 미룬다.
## 떼는 HexGrid의 적 가운데 member의 horde가 true인 적이다. 규칙에 쓰는 난이도별 수치는 모두 여기에 둔다.

const COLD_WAVE: StringName = &"cold_wave"
const HORDE: StringName = &"horde"
const RAID: StringName = &"raid"
const LABELS: Dictionary = {COLD_WAVE: "한파", HORDE: "좀비 떼", RAID: "약탈자 습격"}
const HINTS: Dictionary = {COLD_WAVE: "불을 피우고 자리를 지키면 따뜻합니다", HORDE: "덫을 놓거나 숲에 조용히 숨으세요", RAID: "흔적을 줄이고 숲에 숨거나, 싸울 준비를 하세요"}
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

# 안정기(이완기): 1막·2막 봉우리 직후 4일간 적 스폰 50% 감소 + 수면 회복 +20%
const LULL_DAYS: int = 4
const LULL_SPAWN_PCT: int = 50
const LULL_HEAL_BONUS_PCT: int = 120

# 최후의 대폭풍(목표일 직전 마지막 4밤): 계단식 극한 한파 + 눈보라 시야 -1 + 야외 AP 체온 하락 1.5배 + 좀비 러시 동시 습격
const FINAL_STORM_NIGHTS: int = 4
const FINAL_STORM_WARN_DAYS: int = 3
const FINAL_STORM_PCT: int = 100
const FINAL_STORM_AP_CHILL_MULT: float = 1.5
const FINAL_STORM_TEMPS: Dictionary = {
	&"easy": [-10.0, -14.0, -18.0, -22.0],
	&"normal": [-12.0, -18.0, -24.0, -30.0],
	&"hardcore": [-14.0, -20.0, -26.0, -34.0],
}
const FINAL_STORM_FROSTBITE: Dictionary = {
	&"easy": [5, 7, 9, 12],
	&"normal": [8, 11, 14, 18],
	&"hardcore": [10, 14, 18, 24],
}
const FINAL_STORM_HORDE_NIGHTS: Array[int] = [0, 2, 3] # D-4 선봉, D-2 중규모, D-1 최후의 밤 총공격
const FINAL_STORM_WAVES: Dictionary = {
	&"easy": [[3, 0, 0], [4, 0, 0], [4, 1, 1]], # [좀비, 약탈자, 정예]
	&"normal": [[4, 0, 0], [5, 1, 0], [5, 1, 2]],
	&"hardcore": [[4, 1, 0], [6, 1, 1], [6, 2, 2]],
}
const FUEL_CARD_IDS: Array[String] = ["branch", "cloth"] # 대폭풍 밤에 모닥불 유지를 위해 투입할 연료 우선순위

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
# 후반 약탈자 습격: 3막 곡선의 후반 빈 구간에 한 번 온다. "day"는 시작하는 날, "raiders"는 인원. 난이도에 없으면 오지 않는다.
# 좀비 떼처럼 HORDE_DAYS일 동안 이어지고, 약탈자라서 흔적이 TRACES_FOLLOW_MIN 이상이면 숨어 있어도 따라온다.
const RAID_RULES: Dictionary = {
	&"normal": {"day": 41, "raiders": 3},
	&"hardcore": {"day": 60, "raiders": 4},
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


static func get_final_storm_start(state: Node) -> int:
	if state == null or bool(state.call("is_endless_mode")):
		return -1
	var target: int = int(state.get("target_survival_days"))
	if target <= FINAL_STORM_NIGHTS + 2:
		return -1
	var start: int = target - FINAL_STORM_NIGHTS
	if start < int(state.get("crisis_from_day")):
		return -1
	return start


static func is_final_storm_active(state: Node, day: int) -> bool:
	var start: int = get_final_storm_start(state)
	return start > 0 and day >= start and day < start + FINAL_STORM_NIGHTS


static func get_final_storm_night_index(state: Node, day: int) -> int:
	var start: int = get_final_storm_start(state)
	if start <= 0 or day < start or day >= start + FINAL_STORM_NIGHTS:
		return -1
	return day - start


static func is_final_storm_warning(state: Node, day: int) -> bool:
	var start: int = get_final_storm_start(state)
	return start > 0 and day >= start - FINAL_STORM_WARN_DAYS and day < start


static func get_final_storm_horde_wave(state: Node, day: int) -> Array:
	var night_idx: int = get_final_storm_night_index(state, day)
	var wave_idx: int = FINAL_STORM_HORDE_NIGHTS.find(night_idx)
	if wave_idx < 0:
		return []
	var diff: StringName = state.get("difficulty")
	var waves: Array = FINAL_STORM_WAVES.get(diff, FINAL_STORM_WAVES[&"normal"])
	return waves[clampi(wave_idx, 0, waves.size() - 1)]


## 대폭풍 밤에 모닥불 유지를 위해 연료(나뭇가지 우선, 없으면 천 조각) 1개를 소모하고 사용한 카드 ID를 돌려준다. 없으면 빈 문자열.
static func consume_storm_campfire_fuel(state: Node) -> String:
	if state == null or not state.has_method("remove_card_by_id"):
		return ""
	for fuel_id: String in FUEL_CARD_IDS:
		if bool(state.call("remove_card_by_id", fuel_id)):
			return fuel_id
	return ""


## 3막 파도형 곡선(1차 봉우리 -> 1차 이완기 -> 2차 높은 봉우리 -> 2차 이완기 -> 최후의 대폭풍)을 쓸지 여부.
## 무한 모드이거나 관리자 화면에서 주기/첫 한파를 직접 바꾼 경우 기존 주기 방식으로 동작한다.
static func uses_three_act_curve(state: Node) -> bool:
	if state == null or bool(state.call("is_endless_mode")):
		return false
	var target: int = int(state.get("target_survival_days"))
	if target < 30:
		return false
	return int(state.call("get_balance", "crisis_interval")) == INTERVAL_DAYS \
		and int(state.call("get_balance", "coldwave_first")) == COLD_FIRST_DAY \
		and int(state.call("get_balance", "coldwave_gap")) == COLD_GAP_DAYS \
		and int(state.call("get_balance", "coldwave_nights")) == COLD_NIGHTS


## 3막 위기 스팬 목록: [kind, index, start, end, is_final_storm]. 봉우리 사이에 8~16일의 확실한 숨고르기 계곡을 확보한다.
static func get_three_act_spans(state: Node) -> Array[Array]:
	var target: int = int(state.get("target_survival_days"))
	var storm_start: int = get_final_storm_start(state)
	var spans: Array[Array] = []
	# 1막 봉우리: 초반 생존 검증 (10일 1차 떼 + 15일 1차 한파)
	spans.append([HORDE, 1, 10, 10 + HORDE_DAYS, false])
	spans.append([COLD_WAVE, 1, 15, 15 + COLD_NIGHTS, false])
	# 2막 봉우리: 1차 이완기(계곡) 이후 급상승하는 중간 보스 구간
	if target <= 40:
		# 쉬움(35일): 19~22 안정기 -> 23~26 2차 떼 -> 27~30 2차 이완기 -> 31~34 대폭풍
		spans.append([HORDE, 2, 23, 23 + HORDE_DAYS, false])
	elif target <= 58:
		# 보통(50일): 19~26 1차 계곡 -> 27~35 2차 대위기(떼+강한 한파) -> 36~45 2차 계곡 -> 46~49 대폭풍
		spans.append([HORDE, 2, 27, 27 + HORDE_DAYS, false])
		spans.append([COLD_WAVE, 2, 32, 32 + COLD_NIGHTS, false])
	else:
		# 하드코어(70일): 19~37 1차 계곡 -> 38~51 2차 대위기(떼+강한 한파+추가 떼) -> 52~65 2차 계곡 -> 66~69 대폭풍
		spans.append([HORDE, 2, 38, 38 + HORDE_DAYS, false])
		spans.append([COLD_WAVE, 2, 43, 43 + COLD_NIGHTS, false])
		spans.append([HORDE, 3, 48, 48 + HORDE_DAYS, false])
	# 후반 약탈자 습격. 대폭풍 전에 끝날 때만 넣는다
	var raid: Dictionary = RAID_RULES.get(state.get("difficulty"), {})
	if not raid.is_empty() and storm_start > 0 and int(raid["day"]) + HORDE_DAYS <= storm_start:
		spans.append([RAID, 1, int(raid["day"]), int(raid["day"]) + HORDE_DAYS, false])
	# 3막 정점: 최후의 대폭풍 (마지막 4밤)
	if storm_start > 0:
		spans.append([COLD_WAVE, 99, storm_start, storm_start + FINAL_STORM_NIGHTS, true])
	return spans


## 1막·2막 봉우리가 끝난 직후 LULL_DAYS일 동안 열리는 안정기(계곡) 시작일 목록
static func get_lull_starts(state: Node) -> Array[int]:
	if not uses_three_act_curve(state):
		return []
	var target: int = int(state.get("target_survival_days"))
	var starts: Array[int] = [19] # 1막 봉우리(15~18) 직후
	if target <= 40:
		starts.append(27) # 쉬움 2막(23~26) 직후
	elif target <= 58:
		starts.append(36) # 보통 2막(32~35) 직후
	else:
		starts.append(52) # 하드코어 2막(48~51) 직후
	return starts


static func get_lull_days_left(state: Node, day: int) -> int:
	if state == null or not uses_three_act_curve(state):
		return 0
	var target: int = int(state.get("target_survival_days"))
	if day >= target or day < int(state.get("crisis_from_day")):
		return 0
	var active_crisis: Dictionary = get_crisis(state, day)
	if not active_crisis.is_empty() and bool(active_crisis["active"]):
		return 0
	for start: int in get_lull_starts(state):
		if day >= start and day < start + LULL_DAYS:
			return start + LULL_DAYS - day
	return 0


static func is_lull_active(state: Node, day: int) -> bool:
	return get_lull_days_left(state, day) > 0


## 앞으로 count일(기본 7일)의 기상·위기 예보 띠를 계산한다 (프로스트펑크식 타임라인 UI용).
static func get_week_forecast(state: Node, from_day: int = -1, count: int = 7) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if state == null:
		return entries
	var cur_day: int = maxi(1, int(state.get("day")))
	var start_day: int = cur_day if from_day < 0 else maxi(1, from_day)
	var is_endless: bool = bool(state.call("is_endless_mode"))
	var target: int = int(state.get("target_survival_days"))
	var daily_drop: float = float(state.call("get_balance", "daily_temp_drop")) * float(state.call("_get_difficulty_int", "outdoor_drop_pct")) / 100.0 if state.has_method("_get_difficulty_int") else 0.5
	var sim_base: float = float(state.get("outdoor_temp"))
	for offset: int in range(count):
		var d: int = start_day + offset
		if not is_endless and target > 0 and d > target:
			break
		if offset > 0:
			var prev_c: Dictionary = get_crisis(state, d - 1)
			var curr_c: Dictionary = get_crisis(state, d)
			var cold_ended: bool = bool(prev_c.get("active", false)) and prev_c.get("kind") == COLD_WAVE and (curr_c.is_empty() or not bool(curr_c.get("active", false)) or curr_c.get("kind") != COLD_WAVE)
			sim_base = clampf(sim_base - daily_drop, -20.0, 40.0)
			if cold_ended:
				sim_base = maxf(sim_base, COLD_RECOVERY_TEMP)
			if not is_endless and target > 0 and d >= target:
				sim_base = maxf(sim_base, 20.0)
		var is_sunrise: bool = not is_endless and target > 0 and d == target
		var temp: float = 20.0 if is_sunrise else get_outdoor_temp(state, sim_base, d)
		var crisis: Dictionary = get_crisis(state, d)
		var kind: StringName = &"calm"
		var has_wave: bool = false
		if is_sunrise:
			kind = &"sunrise"
		elif not crisis.is_empty() and bool(crisis["active"]):
			if bool(crisis.get("final_storm", false)):
				kind = &"final_storm"
				has_wave = not get_final_storm_horde_wave(state, d).is_empty()
			else:
				kind = crisis["kind"]
		elif is_lull_active(state, d):
			kind = &"lull"
		entries.append({
			"day": d,
			"temp": snappedf(temp, 0.5),
			"kind": kind,
			"has_wave": has_wave,
			"is_sunrise": is_sunrise,
		})
	return entries


static func _find_crisis(state: Node, day: int, include_active: bool) -> Dictionary:
	var upcoming: Dictionary = {}
	var spans: Array[Array] = [] # [종류, 순번, 시작, 끝난 다음 날, 대폭풍 여부]
	if uses_three_act_curve(state):
		spans = get_three_act_spans(state)
	else:
		var interval: int = maxi(WARNING_DAYS + HORDE_DAYS, int(state.call("get_balance", "crisis_interval")))
		var cold: Dictionary = get_cold_schedule(state)
		var first: int = cold["first"]
		var gap: int = cold["gap"]
		var nights: int = cold["nights"]
		var storm_start: int = get_final_storm_start(state)
		var nearest_wave: int = maxi(0, floori(float(day - first) / float(gap)))
		for k: int in range(nearest_wave, nearest_wave + 2):
			var wave_start: int = first + k * gap
			if storm_start > 0 and wave_start + nights >= storm_start:
				continue
			spans.append([COLD_WAVE, k + 1, wave_start, wave_start + nights, false])
		if storm_start > 0:
			spans.append([COLD_WAVE, 99, storm_start, storm_start + FINAL_STORM_NIGHTS, true])
		for index: int in range(maxi(1, day / interval - 2), day / interval + 2):
			var start: int = get_horde_start(state, index, interval)
			if storm_start > 0 and start >= storm_start:
				continue
			spans.append([HORDE, index, start, start + HORDE_DAYS, false])
	for span: Array in spans:
		var start: int = span[2]
		var end: int = span[3]
		var is_storm: bool = bool(span[4])
		var warn_days: int = FINAL_STORM_WARN_DAYS if is_storm else WARNING_DAYS
		if day < start - warn_days or day >= end or not _is_scheduled(state, start):
			continue
		var is_active: bool = day >= start
		if is_active and not include_active:
			continue
		var crisis: Dictionary = {
			"kind": span[0],
			"label": "최후의 대폭풍" if is_storm else LABELS[span[0]],
			"index": span[1],
			"start": start,
			"end": end,
			"active": is_active,
			"days": end - day if is_active else start - day,
			"final_storm": is_storm,
		}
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


## day에 진행 중인 한파(또는 최후의 대폭풍)의 {"drop", "floor", "hp_loss"}. 한파가 아니면 빈 Dictionary.
static func get_cold_rules(state: Node, day: int) -> Dictionary:
	if is_final_storm_active(state, day):
		var idx: int = get_final_storm_night_index(state, day)
		var diff: StringName = state.get("difficulty")
		var temps: Array = FINAL_STORM_TEMPS.get(diff, FINAL_STORM_TEMPS[&"normal"])
		var losses: Array = FINAL_STORM_FROSTBITE.get(diff, FINAL_STORM_FROSTBITE[&"normal"])
		var scale: float = float(state.call("get_balance", "final_storm_pct")) / 100.0
		var target_temp: float = snappedf(float(temps[idx]) * scale, 0.5)
		var hp_loss: int = maxi(1, roundi(float(losses[idx]) * scale))
		return {"drop": absf(target_temp), "floor": target_temp, "target_temp": target_temp, "hp_loss": hp_loss, "final_storm": true}
	var crisis: Dictionary = get_crisis(state, day)
	if crisis.is_empty() or not bool(crisis["active"]) or crisis["kind"] != COLD_WAVE:
		return {}
	return _scale_cold_rules(state, int(crisis["start"]))


static func _scale_cold_rules(state: Node, start: int) -> Dictionary:
	var rules: Dictionary = COLD_WAVE_RULES[state.get("difficulty")]
	var scale: float = float(state.call("get_balance", "coldwave_power_pct")) / 100.0
	if uses_three_act_curve(state):
		# 3막 곡선: 1막 한파(15일)는 기본 세기(100%), 2막 한파(32/43일)는 한 단계 더 강한 세기(coldwave_last_pct, 130%)
		if start > COLD_FIRST_DAY:
			scale *= float(state.call("get_balance", "coldwave_last_pct")) / 100.0
	else:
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
	if rules.has("target_temp"):
		return minf(base_temp, float(rules["target_temp"]))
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


static func get_raid_size(difficulty: StringName) -> int:
	return int((RAID_RULES.get(difficulty, {}) as Dictionary).get("raiders", 0))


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
## raiders명은 좀비 대신 약탈자, elites명은 정예(거구·장갑 추적자)다.
static func spawn_horde(grid: HexGrid, size: int, direction: int, day: int, raiders: int = 0, elites: int = 0) -> Array[Vector2i]:
	if grid.dynamic_expansion_enabled:
		grid.expand_around(grid.player_coord, HORDE_DISTANCE.y + 1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, day, direction, "horde"])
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
	var elite_start: int = maxi(0, size - elites)
	var raider_start: int = maxi(0, elite_start - raiders)
	for candidate: Array in candidates.slice(0, size):
		var idx_now: int = placed.size()
		var member: Dictionary
		if idx_now >= elite_start:
			var is_brute: bool = ((idx_now - elite_start) % 2) == 0
			member = {"type": "infected_brute", "label": "감염된 거구", "threat": "높음", "horde": true} if is_brute else {"type": "armored_stalker", "label": "장갑 추적자", "threat": "높음", "horde": true}
		elif idx_now >= raider_start:
			member = {"type": "raider", "label": "약탈꾼", "threat": "보통", "horde": true}
		else:
			member = {"type": "zombie", "label": "좀비", "threat": "낮음", "horde": true}
		grid.set_tile_entity_members(candidate[3], [member] as Array[Dictionary])
		placed.append(candidate[3])
	return placed


## 최후의 대폭풍 웨이브 스폰. 최후의 밤(D-1)에는 양쪽 방위에서 협공한다.
static func spawn_final_storm_horde(grid: HexGrid, state: Node, day: int) -> Array[Vector2i]:
	var wave: Array = get_final_storm_horde_wave(state, day)
	if wave.is_empty():
		return []
	var night_idx: int = get_final_storm_night_index(state, day)
	var base_dir: int = posmod(hash([int(state.get("world_seed")), day, "storm_dir"]), HexGrid.AXIAL_DIRECTIONS.size())
	var zombies: int = int(wave[0])
	var raiders: int = int(wave[1])
	var elites: int = int(wave[2])
	if night_idx == FINAL_STORM_NIGHTS - 1:
		var half_z: int = zombies / 2
		var half_e: int = elites / 2
		var placed_a: Array[Vector2i] = spawn_horde(grid, half_z + raiders + half_e, base_dir, day, raiders, half_e)
		var opp_dir: int = (base_dir + 3) % HexGrid.AXIAL_DIRECTIONS.size()
		var rem_z: int = zombies - half_z
		var rem_e: int = elites - half_e
		var placed_b: Array[Vector2i] = spawn_horde(grid, rem_z + rem_e, opp_dir, day + 100, 0, rem_e)
		placed_a.append_array(placed_b)
		return placed_a
	return spawn_horde(grid, zombies + raiders + elites, base_dir, day, raiders, elites)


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
	if bool(crisis.get("final_storm", false)):
		var diff: StringName = state.get("difficulty")
		var scale: float = float(state.call("get_balance", "final_storm_pct")) / 100.0
		var temps: Array = FINAL_STORM_TEMPS.get(diff, FINAL_STORM_TEMPS[&"normal"])
		var min_t: int = roundi(float(temps[temps.size() - 1]) * scale)
		return "목표일까지 마지막 %d밤 동안 기온이 최대 %d℃까지 급락하고 눈보라로 시야가 1칸 줄어듭니다. 사방에서 좀비 떼와 정예가 함께 몰려옵니다.\n야외 체온 하락이 1.5배가 되며, 밤에 모닥불을 유지하려면 연료(나뭇가지·천 조각) 1개가 소모됩니다." % [FINAL_STORM_NIGHTS, min_t]
	if crisis["kind"] == COLD_WAVE:
		var rules: Dictionary = _scale_cold_rules(state, int(crisis["start"]))
		return "한파 동안 외기가 최대 %d℃ 더 내려가고, 체감 온도 %d℃ 미만으로 자면 체력 -%d. 모닥불, 따뜻한 옷, 거점이 추위를 막아 줍니다." % [int(rules["drop"]), int(FROSTBITE_FELT_TEMP), int(rules["hp_loss"])] + "\n" + "밖에서 행동력 1을 쓸 때마다 체온 -%.1f℃. 불 곁에서는 떨어지지 않고, 거점은 절반으로, 옷은 따뜻할수록 더 줄여 줍니다." % float(state.call("get_balance", "cold_ap_drop"))
	if crisis["kind"] == RAID:
		return "약탈자 %d명이 %d일 동안 쫓아옵니다. 숨을 수 있는 칸에서 흔적을 %d 미만으로 두면 따돌릴 수 있습니다. 싸워서 이기면 보급품을 얻고, 도망치면 물건 1개를 빼앗깁니다." % [get_raid_size(state.get("difficulty")), HORDE_DAYS, HexGrid.TRACES_FOLLOW_MIN]
	var wave: Array = get_horde_wave(state.get("difficulty"), int(crisis["index"]))
	var text: String = "좀비 %d체가 %d일 동안 몰려옵니다. 길목에 덫을 놓거나 숲, 폐허, 도시처럼 숨을 수 있는 칸에 있으면 피할 수 있습니다." % [int(wave[0]), HORDE_DAYS]
	if int(wave[1]) > 0:
		text += "\n" + "약탈자 %d명도 섞여 있습니다. 약탈자는 흔적이 %d 이상이면 숨어 있어도 찾아옵니다." % [int(wave[1]), HexGrid.TRACES_FOLLOW_MIN]
	return text
