class_name EndingSystem
extends RefCounted
## F-1 멀티 엔딩. 진행도는 GameState.ending_progress에 저장하고, 여기서는 조건 판정과 이야기 이벤트 3종을 다룬다.

const ENDING_SURVIVAL: StringName = &"survival"
const ENDING_RESCUE: StringName = &"rescue"
const ENDING_SURVIVORS: StringName = &"survivors"
const ENDING_VACCINE: StringName = &"vaccine"
const ENDING_HULK: StringName = &"hulk"
const ENDING_IDS: Array[StringName] = [ENDING_SURVIVAL, ENDING_RESCUE, ENDING_SURVIVORS, ENDING_VACCINE, ENDING_HULK]
const ENDING_TITLES: Dictionary = {
	ENDING_SURVIVAL: "목표 기간 생존",
	ENDING_RESCUE: "군인 구출",
	ENDING_SURVIVORS: "생존자 팀 합류",
	ENDING_VACCINE: "백신 개발",
	ENDING_HULK: "헐크화",
}

const TRUST_GOAL: int = 6              # 생존자 팀 합류에 필요한 신뢰도
const SURVIVOR_FIRST_DAY: int = 3
const SURVIVOR_COOLDOWN_DAYS: int = 2
const SURVIVOR_CHANCE: float = 0.12    # 아무 일도 없던 이동 끝에 만날 확률
const EVAC_DISTANCE: Vector2i = Vector2i(6, 8) # 대피 지점까지 걷는 칸 수 (최소, 최대)
const LAB_DISTANCE: Vector2i = Vector2i(5, 8)
const LAB_CLUE_CHANCE: Dictionary = {&"city": 0.20, &"ruins": 0.08} # 채집 1회당
const LAB_MATERIALS: Array[String] = ["antibiotics", "syringe"]
const MUTATION_CHANCE: float = 0.30    # 중증(감염 70 이상)인 채로 맞는 아침마다
const MUTATION_GOAL: int = 2

const EVENT_SURVIVORS: StringName = &"survivor_group"
const EVENT_LAB: StringName = &"lab_research"
const EVENT_MUTATION: StringName = &"mutation"
const STORY_EVENTS: Dictionary = {
	EVENT_SURVIVORS: {
		"title": "생존자 무리",
		"description": "모닥불 연기 너머에서 몇 사람이 손을 흔듭니다. 함께 살아남을 동료가 될지도 모릅니다.",
		"threat": &"low",
		"art_path": "res://assets/pois/card_camp_tent.png",
		"check": {"stat": "willpower", "dc": 6, "items": {"medkit": 2, "radio_clue": 1, "chocolate": 1}},
	},
	EVENT_LAB: {
		"title": "버려진 연구소",
		"description": "비상 전원이 아직 살아 있습니다. 재료만 있으면 백신을 만들어 볼 수 있습니다.",
		"threat": &"medium",
		"art_path": "res://assets/pois/card_supply_post.png",
		"check": {"stat": "medicine", "dc": 7, "items": {"medkit": 2, "disinfectant": 1}},
	},
	EVENT_MUTATION: {
		"title": "변이의 징후",
		"description": "핏줄이 검게 부풀고 근육이 제멋대로 꿈틀거립니다. 몸이 다른 무언가로 바뀌려 합니다.",
		"threat": &"high",
		"art_path": "res://assets/events/event_ambush.png",
		"check": {"stat": "willpower", "dc": 6, "items": {"painkiller": 2}},
	},
}


static func make_default_progress() -> Dictionary:
	return {
		"radio_clue": false, "flare_sent": false, "evac_coord": [],
		"trust": 0, "survivor_day": 0,
		"lab_clue": false, "lab_coord": [], "vaccine_made": false,
		"mutations": 0,
	}


## 세이브에서 읽은 값을 기본값 위에 덮는다. 키가 없거나 형식이 다르면 기본값을 쓴다 (구버전 세이브 포함).
static func normalize_progress(raw: Variant) -> Dictionary:
	var progress: Dictionary = make_default_progress()
	if not (raw is Dictionary):
		return progress
	for key: String in progress:
		var value: Variant = (raw as Dictionary).get(key, null)
		if progress[key] is bool and value is bool:
			progress[key] = value
		elif progress[key] is int and (value is int or value is float):
			progress[key] = maxi(0, int(value))
		elif progress[key] is Array and value is Array and (value as Array).size() == 2:
			progress[key] = [int(value[0]), int(value[1])]
	return progress


static func is_story_event(event_id: StringName) -> bool:
	return STORY_EVENTS.has(event_id)


## 목표 좌표. 아직 정해지지 않았으면 null.
static func get_target_coord(state: Node, key: String) -> Variant:
	var pair: Array = (state.get("ending_progress") as Dictionary)[key]
	return Vector2i(pair[0], pair[1]) if pair.size() == 2 else null


## 지금 충족된 특수 엔딩. 없으면 빈 값. (기간 생존 엔딩은 GameState.advance_day가 처리한다)
static func evaluate(state: Node, player_coord: Vector2i) -> StringName:
	if not bool(state.call("is_alive")) or bool(state.call("is_victory")):
		return &""
	var progress: Dictionary = state.get("ending_progress")
	if bool(progress["vaccine_made"]):
		return ENDING_VACCINE
	if bool(progress["flare_sent"]) and get_target_coord(state, "evac_coord") == player_coord:
		return ENDING_RESCUE
	if int(progress["trust"]) >= TRUST_GOAL:
		return ENDING_SURVIVORS
	if int(progress["mutations"]) >= MUTATION_GOAL and int(state.get("infection")) >= int(state.INFECTION_STAGE_SEVERE):
		return ENDING_HULK
	return &""


## 무전 단서를 얻은 뒤 야외에서 조명탄을 쏘면 대피 지점이 정해진다. 성공하면 좌표, 아니면 null.
static func send_rescue_signal(state: Node, grid: HexGrid) -> Variant:
	var progress: Dictionary = state.get("ending_progress")
	if not bool(progress["radio_clue"]) or bool(progress["flare_sent"]):
		return null
	var target: Variant = grid.find_walkable_target(grid.player_coord, EVAC_DISTANCE.x, EVAC_DISTANCE.y, "evac")
	if target is Vector2i:
		progress["flare_sent"] = true
		progress["evac_coord"] = [target.x, target.y]
	return target


## 도시·폐허 채집 뒤 연구소 단서를 굴린다. 찾으면 지도에 연구소를 놓고 좌표를 돌려준다.
static func roll_lab_clue(state: Node, grid: HexGrid, terrain: StringName, roll: float) -> Variant:
	var progress: Dictionary = state.get("ending_progress")
	if bool(progress["lab_clue"]) or roll >= float(LAB_CLUE_CHANCE.get(terrain, 0.0)):
		return null
	var target: Variant = grid.find_walkable_target(grid.player_coord, LAB_DISTANCE.x, LAB_DISTANCE.y, "lab")
	if target is Vector2i:
		grid.set_tile_poi(target, HexGrid.POI_LAB)
		progress["lab_clue"] = true
		progress["lab_coord"] = [target.x, target.y]
	return target


static func should_meet_survivors(state: Node, roll: float) -> bool:
	var day: int = int(state.get("day"))
	var last_day: int = int((state.get("ending_progress") as Dictionary)["survivor_day"])
	return day >= SURVIVOR_FIRST_DAY and (last_day == 0 or day - last_day >= SURVIVOR_COOLDOWN_DAYS) and roll < SURVIVOR_CHANCE


static func should_mutate(state: Node, roll: float) -> bool:
	return bool(state.call("is_alive")) and int(state.get("infection")) >= int(state.INFECTION_STAGE_SEVERE) and roll < MUTATION_CHANCE


static func get_missing_materials(state: Node) -> Array[String]:
	var missing: Array[String] = []
	for item_id: String in LAB_MATERIALS:
		if _find_card(state, func(card: Dictionary) -> bool: return str(card.get("id", "")) == item_id) < 0:
			missing.append(item_id)
	return missing


static func _find_card(state: Node, matcher: Callable) -> int:
	return (state.call("get_cards") as Array).find_custom(matcher)


static func _find_food(state: Node) -> int:
	return _find_card(state, func(card: Dictionary) -> bool: return ForagingSystem.get_item_category(card) == ForagingSystem.ITEM_CATEGORY_FOOD)


## 맵 이벤트와 같은 모양의 선택지. 화면과 판정은 맵 이벤트의 것을 그대로 쓴다.
static func build_offer(event_id: StringName, state: Node, coord: Vector2i) -> Dictionary:
	var def: Dictionary = STORY_EVENTS[event_id]
	var check: Dictionary = def["check"]
	var stat: String = str(check["stat"])
	if event_id == EVENT_LAB and int(state.call("get_effective_stat", "investigation")) > int(state.call("get_effective_stat", "medicine")):
		stat = "investigation" # 의술과 조사 중 높은 쪽으로 도전한다
	var progress: Dictionary = state.get("ending_progress")
	var safe: Dictionary = {}
	var risky: Dictionary = {}
	match event_id:
		EVENT_SURVIVORS:
			var trust_note: String = "신뢰도 %d/%d" % [int(progress["trust"]), TRUST_GOAL]
			var food_index: int = _find_food(state)
			if food_index >= 0:
				safe = {"label": "식량 나누기", "hint": "%s 1장 소모 · 신뢰도+1 · 정신력+4 (%s)" % [ForagingSystem.get_item_label((state.call("get_cards") as Array)[food_index], false), trust_note]}
			else:
				safe = {"label": "인사만 나누기", "hint": "나눌 식량이 없음 · 정신력+2 (%s)" % trust_note}
			risky = {"label": "함께 수색하기", "hint": "신뢰도+2 · 붕대 · 실패 시 신뢰도 그대로, 정신력-6, 소음+2"}
		EVENT_LAB:
			var missing: Array[String] = get_missing_materials(state)
			safe = {"label": "물러나기", "hint": "변화 없음 · 다시 들어와 도전할 수 있음"}
			risky = {"label": "백신 합성", "hint": "항생제·주사기 소모 · 성공하면 백신 완성 · 실패 시 주사기만 잃고 감염+8"}
			if not missing.is_empty():
				risky["disabled"] = true
				risky["hint"] = "재료 부족: %s" % ", ".join(missing.map(func(id: String) -> String: return ForagingSystem.get_item_label(id, false)))
		EVENT_MUTATION:
			safe = {"label": "억누르기", "hint": "감염-15 · 체력-10 · 정신력-5"}
			risky = {"label": "받아들이기", "hint": "변이 단계+1 (%d/%d) · 체력-10 · 실패 시 체력-30, 감염+10" % [int(progress["mutations"]), MUTATION_GOAL]}
	return {
		"triggered": true,
		"reason": &"",
		"source": &"story",
		"coord": coord,
		"event_id": event_id,
		"title": def["title"],
		"description": def["description"],
		"threat": def["threat"],
		"art_path": def["art_path"],
		"choices": {&"safe": safe, &"risky": risky},
		"check_type": event_id,
		"check_options": {"label": def["title"], "stat": stat, "stat_label": ForagingSystem.EVENT_STAT_LABELS[stat], "dc": int(check["dc"]), "bonus_items": check["items"]},
		"combat_on_fail": false,
	}


## 선택 결과를 적용한다. 반환 형식은 맵 이벤트 결과창이 읽는 것과 같다.
static func resolve(event_id: StringName, choice: StringName, is_success: bool, state: Node, foraging: ForagingSystem, coord: Vector2i) -> Dictionary:
	var progress: Dictionary = state.get("ending_progress")
	var is_risky: bool = choice == ForagingSystem.EVENT_CHOICE_RISKY
	var deltas: Dictionary = {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0, "infection": 0}
	var added: Array[Dictionary] = []
	var noise: int = 0
	var note: String = ""
	match event_id:
		EVENT_SURVIVORS:
			progress["survivor_day"] = int(state.get("day"))
			state.call("increment_run_record", "survivors_met", 1)
			var food_index: int = _find_food(state)
			if is_risky and is_success:
				progress["trust"] = int(progress["trust"]) + 2
				var card: Dictionary = foraging.build_reward_card("bandage")
				if bool(state.call("add_card", card, true)):
					added.append(card)
			elif is_risky:
				deltas["stress"] = 6
				noise = 2
			elif food_index >= 0:
				state.call("remove_card_at", food_index)
				progress["trust"] = int(progress["trust"]) + 1
				deltas["stress"] = -4
			else:
				deltas["stress"] = -2
			note = "신뢰도 %d/%d" % [int(progress["trust"]), TRUST_GOAL]
		EVENT_LAB:
			if is_risky:
				if not get_missing_materials(state).is_empty():
					return {"ok": false, "reason": &"missing_materials"}
				for item_id: String in LAB_MATERIALS:
					if is_success or item_id == "syringe":
						state.call("remove_card_at", _find_card(state, func(card: Dictionary) -> bool: return str(card.get("id", "")) == item_id))
				progress["vaccine_made"] = is_success
				deltas["infection"] = 0 if is_success else 8
				note = "백신 완성" if is_success else "합성 실패"
		EVENT_MUTATION:
			deltas["hp"] = -10
			if not is_risky:
				deltas["infection"] = -15
				deltas["stress"] = 5
			elif is_success:
				progress["mutations"] = int(progress["mutations"]) + 1
			else:
				deltas["hp"] = -30
				deltas["infection"] = 10
			note = "변이 단계 %d/%d" % [int(progress["mutations"]), MUTATION_GOAL]
	state.call("apply_vital_deltas", deltas["hp"], deltas["stress"], 0, 0)
	if deltas["infection"] != 0:
		state.call("modify_infection", deltas["infection"])
	if noise > 0:
		foraging.add_noise(noise, coord)
	return {
		"triggered": true, "ok": true, "reason": &"", "coord": coord,
		"event_id": event_id, "choice": choice, "title": STORY_EVENTS[event_id]["title"],
		"added_cards": added, "skipped_cards": [], "noise_delta": noise, "vital_deltas": deltas, "story_note": note,
	}
