class_name EndingSystem
extends RefCounted
## F-1 멀티 엔딩. 진행도는 GameState.ending_progress에 저장하고, 여기서는 조건 판정과 이야기 이벤트 3종을 다룬다.

const ENDING_SURVIVAL: StringName = &"survival"
const ENDING_RESCUE: StringName = &"rescue"
const ENDING_SURVIVORS: StringName = &"survivors"
const ENDING_VACCINE: StringName = &"vaccine"
const ENDING_HULK: StringName = &"hulk"
const ENDING_SETTLEMENT: StringName = &"settlement" # 동료 셋과 함께 버틴다 (CompanionSystem)
const ENDING_IDS: Array[StringName] = [ENDING_SURVIVAL, ENDING_RESCUE, ENDING_SURVIVORS, ENDING_SETTLEMENT, ENDING_VACCINE, ENDING_HULK]
const ENDING_TITLES: Dictionary = {
	ENDING_SURVIVAL: "목표 기간 생존",
	ENDING_RESCUE: "군인 구출",
	ENDING_SURVIVORS: "생존자 팀 합류",
	ENDING_SETTLEMENT: "생존자 그룹 결성",
	ENDING_VACCINE: "백신 개발",
	ENDING_HULK: "헐크화",
}

# 엔딩 단서와 기록 화면에 이름, 개수, 조건을 드러내지 않는 엔딩.
const HIDDEN_ENDINGS: Array[StringName] = [ENDING_HULK]
const HIDDEN_HINT_ITEM: String = "mutation_sample" # 숨은 엔딩의 힌트를 여는 아이템. 여기만 바꾸면 획득 판정과 저장이 함께 바뀐다
const RESCUE_STEPS: Array[String] = ["radio_clue", "flare_sent"] # 대피 지점에 가기 전에 마쳐야 하는 일
const RESCUE_RADIO_GOAL: int = 3 # 군인 구출: 무전 단서 3장 수집 필요
const RESCUE_FLARE_GOAL: int = 2 # 무전 단서 확보 후 조명탄 신호 2회 발사 시 대피 지점 확정

# 생존자 팀 합류의 난이도. 필요한 신뢰도는 GameState.DIFFICULTY_PRESETS의 trust_goal이고, 모두 관리자 화면에서 바꿀 수 있다.
# 보통(50일)에서 만날 때마다 함께 수색하면 40일 무렵, 식량만 나누면 목표 기간이 끝날 무렵에 채워지도록 맞췄다.
const SURVIVOR_FIRST_DAY: int = 5
const SURVIVOR_COOLDOWN_DAYS: int = 3
const SURVIVOR_PCT: int = 10           # 아무 일도 없던 이동 끝에 만날 확률(%)
const SURVIVOR_DC: int = 7             # 함께 수색하기의 판정 목표
const SURVIVOR_FAIL_NOISE: int = 1 # 소음 단계
const EVAC_DISTANCE: Vector2i = Vector2i(6, 8) # 대피 지점까지 걷는 칸 수 (최소, 최대)
const LAB_DISTANCE: Vector2i = Vector2i(5, 8)
const LAB_CLUE_CHANCE: Dictionary = {&"city": 0.20, &"ruins": 0.08} # 채집 1회당
const LAB_NEAR_DISTANCE: int = 12       # 단서가 가리킬, 이미 있는 연구소를 찾는 거리
const LAB_AP: int = 1
const LAB_ITEMS: Array[String] = ["mutation_sample", "culture_reagent"] # 서로 다른 특수 타일에서 나오는 희귀 아이템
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
		"art_path": "res://art/pois/card_camp_tent.png",
		"check": {"stat": "willpower", "dc": SURVIVOR_DC, "items": {"medkit": 2, "radio_clue": 1, "chocolate": 1}},
	},
	EVENT_LAB: {
		"title": "버려진 연구소",
		"description": "비상 전원이 아직 살아 있습니다. 재료를 모두 갖추면 백신을 완성할 수 있습니다.",
		"threat": &"medium",
		"art_path": "res://art/pois/card_supply_post.png",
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
	var progress: Dictionary = {
		"radio_clue": false, "radio_clues": 0, "flare_sent": false, "flares_sent": 0, "evac_coord": [],
		"trust": 0, "survivor_day": 0,
		"lab_clue": false, "lab_coord": [], "vaccine_made": false,
		"mutations": 0,
	}
	progress[HIDDEN_HINT_ITEM] = false # 얻은 적이 있는지
	return progress


## 세이브에서 읽은 값을 기본값 위에 덮는다. 키가 없거나 형식이 다르면 기본값을 쓴다 (구버전 세이브 포함).
static func normalize_progress(raw: Variant) -> Dictionary:
	var progress: Dictionary = make_default_progress()
	if not (raw is Dictionary):
		return progress
	var src: Dictionary = raw as Dictionary
	for key: String in progress:
		var value: Variant = src.get(key, null)
		if progress[key] is bool and value is bool:
			progress[key] = value
		elif progress[key] is int and (value is int or value is float):
			progress[key] = maxi(0, int(value))
		elif progress[key] is Array and value is Array and (value as Array).size() == 2:
			progress[key] = [int(value[0]), int(value[1])]
	# 구버전 세이브 하위 호환: bool만 있던 세이브는 해당 단계 완료로 환산한다
	if not src.has("radio_clues") and bool(progress["radio_clue"]):
		progress["radio_clues"] = RESCUE_RADIO_GOAL
	if not src.has("flares_sent") and bool(progress["flare_sent"]):
		progress["flares_sent"] = RESCUE_FLARE_GOAL
	if int(progress["radio_clues"]) >= RESCUE_RADIO_GOAL:
		progress["radio_clue"] = true
	if int(progress["flares_sent"]) >= RESCUE_FLARE_GOAL:
		progress["flare_sent"] = true
	return progress


## 무전 단서를 얻을 때마다 진행도를 올린다. 3장을 모으면 조명탄 구조 신호 단계가 열린다.
static func record_radio_clue(state: Node) -> int:
	if state == null or not (state.get("ending_progress") is Dictionary):
		return 0
	var progress: Dictionary = state.get("ending_progress")
	progress["radio_clues"] = mini(RESCUE_RADIO_GOAL, int(progress.get("radio_clues", 0)) + 1)
	if int(progress["radio_clues"]) >= RESCUE_RADIO_GOAL:
		progress["radio_clue"] = true
	return int(progress["radio_clues"])


static func has_enough_radio_clues(state: Node) -> bool:
	if state == null or not (state.get("ending_progress") is Dictionary):
		return false
	var progress: Dictionary = state.get("ending_progress")
	return bool(progress.get("radio_clue", false)) or int(progress.get("radio_clues", 0)) >= RESCUE_RADIO_GOAL


static func get_trust_goal(state: Node) -> int:
	return int(state.call("get_balance", "trust_goal"))


## 신뢰도를 올리고 화면에 적을 글을 돌려준다.
static func add_trust(state: Node, amount: int) -> String:
	var progress: Dictionary = state.get("ending_progress")
	progress["trust"] = int(progress["trust"]) + amount
	return "신뢰도 %d/%d" % [int(progress["trust"]), get_trust_goal(state)]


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
	if int(progress["trust"]) >= get_trust_goal(state):
		return ENDING_SURVIVORS
	if CompanionSystem.is_camp_done(state):
		return ENDING_SETTLEMENT
	if int(progress["mutations"]) >= MUTATION_GOAL and int(state.get("infection")) >= int(state.INFECTION_STAGE_SEVERE):
		return ENDING_HULK
	return &""


## 힌트를 여는 아이템을 얻었으면 진행도에 남긴다. 나중에 써 버려도 지워지지 않는다.
static func record_obtained(progress: Dictionary, item_id: String) -> void:
	if item_id == HIDDEN_HINT_ITEM:
		progress[HIDDEN_HINT_ITEM] = true


static func can_show_hidden_hint(state: Node) -> bool:
	return bool((state.get("ending_progress") as Dictionary)[HIDDEN_HINT_ITEM])


## 화면에 보여 줘도 되는 엔딩
static func get_listed_endings() -> Array[StringName]:
	return ENDING_IDS.filter(func(id: StringName) -> bool: return not HIDDEN_ENDINGS.has(id))


## 특수 엔딩의 단서를 모은 정도 (모은 수, 필요한 수). 백신은 연구소의 위치도 단서로 센다.
static func get_clue_progress(state: Node, id: StringName) -> Vector2i:
	var progress: Dictionary = state.get("ending_progress")
	match id:
		ENDING_RESCUE:
			var r_cnt: int = RESCUE_RADIO_GOAL if bool(progress.get("radio_clue", false)) else mini(RESCUE_RADIO_GOAL, int(progress.get("radio_clues", 0)))
			var f_cnt: int = RESCUE_FLARE_GOAL if bool(progress.get("flare_sent", false)) else mini(RESCUE_FLARE_GOAL, int(progress.get("flares_sent", 0)))
			return Vector2i(r_cnt + f_cnt, RESCUE_RADIO_GOAL + RESCUE_FLARE_GOAL)
		ENDING_SURVIVORS:
			var goal: int = get_trust_goal(state)
			return Vector2i(mini(int(progress["trust"]), goal), goal)
		ENDING_SETTLEMENT:
			return Vector2i(CompanionSystem.count_people(state), CompanionSystem.CAMP_PEOPLE)
		ENDING_VACCINE:
			var clues: Vector2i = Vector2i(int(bool(progress["lab_clue"])), 1)
			for need: Dictionary in get_research_needs(state):
				clues += Vector2i(int(need["have"]), int(need["need"]))
			return clues
	return Vector2i.ZERO


## 무전 단서 3장을 모두 모은 뒤 야외에서 조명탄 신호를 2회 보내면 대피 지점이 확정된다.
## 대피 지점이 확정되면 좌표(Vector2i), 아직 1회차 신호이거나 조건 미달이면 null.
static func send_rescue_signal(state: Node, grid: HexGrid) -> Variant:
	var progress: Dictionary = state.get("ending_progress")
	if not has_enough_radio_clues(state) or bool(progress["flare_sent"]):
		return null
	var sent: int = int(progress.get("flares_sent", 0)) + 1
	progress["flares_sent"] = mini(RESCUE_FLARE_GOAL, sent)
	if sent < RESCUE_FLARE_GOAL:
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
	var near: Dictionary = grid.get_direction_hint_to(SpecialTiles.LAB, true)
	var has_near: bool = bool(near["found"]) and int(near["distance"]) <= LAB_NEAR_DISTANCE
	var target: Variant = near["coord"] if has_near else grid.find_walkable_target(grid.player_coord, LAB_DISTANCE.x, LAB_DISTANCE.y, "lab")
	if target is Vector2i:
		if has_near:
			grid.reveal_area(target, 0)
		else:
			grid.set_tile_poi(target, HexGrid.POI_LAB)
		progress["lab_clue"] = true
		progress["lab_coord"] = [target.x, target.y]
	return target


static func should_meet_survivors(state: Node, roll: float) -> bool:
	var day: int = int(state.get("day"))
	var last_day: int = int((state.get("ending_progress") as Dictionary)["survivor_day"])
	return day >= int(state.call("get_balance", "survivor_first_day")) and (last_day == 0 or day - last_day >= int(state.call("get_balance", "survivor_cooldown"))) and roll < float(state.call("get_balance", "survivor_pct")) / 100.0


static func should_mutate(state: Node, roll: float) -> bool:
	return bool(state.call("is_alive")) and int(state.get("infection")) >= int(state.INFECTION_STAGE_SEVERE) and roll < MUTATION_CHANCE


## 백신을 만드는 조건과 지금 가진 수. id가 빈 항목은 서로 다른 의약품의 종류 수다. [{"id", "label", "have", "need"}]
static func get_research_needs(state: Node) -> Array[Dictionary]:
	var needs: Array[Dictionary] = []
	for item_id: String in LAB_ITEMS:
		needs.append({"id": item_id, "label": ForagingSystem.get_item_label(item_id, false), "have": mini(1, int(state.call("count_cards_by_id", item_id))), "need": 1})
	var need_kinds: int = int(state.call("get_vaccine_medicine_kinds"))
	needs.append({"id": "", "label": "서로 다른 의약품", "have": mini(need_kinds, _get_medicine_kinds(state).size()), "need": need_kinds})
	return needs


static func has_research_materials(state: Node) -> bool:
	return get_research_needs(state).all(func(need: Dictionary) -> bool: return int(need["have"]) >= int(need["need"]))


## "변이 샘플 1/1 · 배양 시약 0/1 · 서로 다른 의약품 2/4"
static func format_research_needs(state: Node) -> String:
	return " · ".join(get_research_needs(state).map(func(need: Dictionary) -> String: return "%s %d/%d" % [need["label"], need["have"], need["need"]]))


static func _get_medicine_kinds(state: Node) -> Array[String]:
	var kinds: Array[String] = []
	for card: Dictionary in state.call("get_cards") as Array:
		var card_id: String = str(card.get("id", ""))
		if ForagingSystem.get_item_category(card) == ForagingSystem.ITEM_CATEGORY_MEDICINE and not kinds.has(card_id):
			kinds.append(card_id)
	return kinds


static func _find_card(state: Node, matcher: Callable) -> int:
	return (state.call("get_cards") as Array).find_custom(matcher)


static func _find_food(state: Node) -> int:
	return _find_card(state, func(card: Dictionary) -> bool: return ForagingSystem.get_item_category(card) == ForagingSystem.ITEM_CATEGORY_FOOD)


## 맵 이벤트와 같은 모양의 선택지. 화면과 판정은 맵 이벤트의 것을 그대로 쓴다. 형식은 EventChoices 참고.
static func build_offer(event_id: StringName, state: Node, coord: Vector2i) -> Dictionary:
	var def: Dictionary = STORY_EVENTS[event_id]
	var check_options: Dictionary = {}
	if def.has("check"): # 연구소는 조건만 갖추면 주사위 없이 성공한다
		check_options = EventRolls.build(event_id, state, def["title"])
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
		"choices": EventChoices.prepare(_build_choices(event_id, state), state),
		"check_type": event_id,
		"check_options": check_options,
		"combat_on_fail": false,
	}


static func _build_choices(event_id: StringName, state: Node) -> Dictionary:
	var progress: Dictionary = state.get("ending_progress")
	match event_id:
		EVENT_SURVIVORS:
			var trust_note: String = "신뢰도 %d/%d" % [int(progress["trust"]), get_trust_goal(state)]
			var share: Dictionary = {"label": "식량 나누기", "notes": ["신뢰도+1", trust_note]}
			var food_index: int = _find_food(state)
			if food_index >= 0:
				share["items"] = {str((state.call("get_cards") as Array)[food_index]["id"]): 1}
			else:
				share["item_costs"] = [{"id": "", "icon": "icon_food", "label": "아무 식량", "have": 0, "need": 1, "consumed": true}]
			var choices: Dictionary = {
				&"risky": {
					"label": "함께 수색하기", "check": true, "effect": {"hp": -4}, "reward": {"cards": ["bandage"]},
					"notes": [trust_note], "success": ["신뢰도+2"], "fail": {"stress": 6, "noise": SURVIVOR_FAIL_NOISE, "texts": ["신뢰도 그대로"]},
				},
				&"share": share,
				&"safe": {"label": "인사만 나누기"},
			}
			if not CompanionSystem.get_recruit(state).is_empty():
				var recruit: Dictionary = {"label": "한 사람에게 함께 가자고 하기", "effect": {"ap": -1}, "notes": ["동료 합류", "사흘마다 식량 1개", "신뢰도-%d" % CompanionSystem.RECRUIT_TRUST]}
				recruit.merge({"items": share["items"]} if share.has("items") else {"item_costs": share["item_costs"]})
				choices.erase(&"safe") # 물러나는 선택지는 언제나 맨 아래에 둔다
				choices.merge({&"recruit": recruit, &"safe": {"label": "인사만 나누기"}})
			return choices
		EVENT_LAB:
			var costs: Array = []
			for need: Dictionary in get_research_needs(state):
				costs.append({"id": need["id"], "icon": "medkit", "label": need["label"], "have": need["have"], "need": need["need"], "consumed": true})
			return {
				&"risky": {"label": "백신 만들기", "success": ["백신 완성"], "effect": {"ap": -LAB_AP}, "item_costs": costs},
				&"safe": {"label": "물러나기", "notes": ["재료를 모아 다시 올 수 있음"]},
			}
	# 변이: 몸 안에서 일어나는 일이라 물러날 수 없다. 숨은 엔딩의 진행도는 화면에 적지 않는다
	return {
		&"risky": {
			"label": "받아들이기", "forced": true, "check": true, "effect": {"hp": -10},
			"fail": {"hp": -20, "infection": 10},
		},
		&"medicine": {"label": "진통제로 버티기", "items": {"painkiller": 1}, "effect": {"hp": -4, "stress": 2, "infection": -15}},
		&"safe": {"label": "억누르기", "forced": true, "effect": {"hp": -10, "stress": 5, "infection": -15}},
	}


## 선택 결과를 적용한다. 반환 형식은 맵 이벤트 결과창이 읽는 것과 같다.
static func resolve(event_id: StringName, choice: StringName, is_success: bool, state: Node, foraging: ForagingSystem, coord: Vector2i, is_great: bool = false) -> Dictionary:
	var progress: Dictionary = state.get("ending_progress")
	var choices: Dictionary = EventChoices.prepare(_build_choices(event_id, state), state)
	var choice_key: StringName = EventChoices.normalize(choices, choice)
	var meta: Dictionary = choices[choice_key]
	if bool(meta["disabled"]):
		var is_ap: bool = (meta["lacks"] as Array).all(func(lack: Dictionary) -> bool: return lack.get("key", "") == "ap")
		return {"ok": false, "reason": &"insufficient_ap" if is_ap else &"missing_materials"}
	var is_failed: bool = bool(meta.get("check", false)) and not is_success
	var fail: Dictionary = meta["fail"] if is_failed else {}
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	var research_items: Array = LAB_ITEMS + _get_medicine_kinds(state).slice(0, int(state.call("get_vaccine_medicine_kinds"))) if event_id == EVENT_LAB else []

	var used_items: Array[String] = EventChoices.pay(meta, state)
	if is_failed:
		EventChoices.apply_vitals(fail, state)
	var deltas: Dictionary = {}
	for key: String in ["hp", "stress", "hunger", "thirst", "infection"]:
		deltas[key] = int(effect.get(key, 0)) + int(fail.get(key, 0))
	var added: Array[Dictionary] = []
	if not is_failed:
		var card_ids: Array = ((meta.get("reward", {}) as Dictionary).get("cards", []) as Array).duplicate()
		if is_great and EventChoices.has_great_item(meta):
			card_ids.append(EventChoices.pick_great_item(meta, foraging.roll_unit()))
		for card_id: String in card_ids:
			var card: Dictionary = foraging.build_reward_card(card_id)
			if bool(state.call("add_card", card, true)):
				added.append(card)
	var noise: Dictionary = foraging.make_noise(int(fail.get("noise", 0)), coord, &"event", true, state)

	var note: String = ""
	match event_id:
		EVENT_SURVIVORS:
			progress["survivor_day"] = int(state.get("day"))
			state.call("increment_run_record", "survivors_met", 1)
			if choice_key == &"share":
				progress["trust"] = int(progress["trust"]) + 1
			elif choice_key == &"risky" and is_success:
				progress["trust"] = int(progress["trust"]) + 2
			elif choice_key == &"recruit" and CompanionSystem.join(state, CompanionSystem.get_recruit(state)):
				progress["trust"] = int(progress["trust"]) - CompanionSystem.RECRUIT_TRUST
			note = "신뢰도 %d/%d" % [int(progress["trust"]), get_trust_goal(state)]
		EVENT_LAB:
			if choice_key == &"risky":
				for item_id: String in research_items:
					if bool(state.call("remove_card_by_id", item_id)):
						used_items.append(item_id)
				progress["vaccine_made"] = true
				note = "백신 완성"
		EVENT_MUTATION:
			if choice_key == &"risky" and is_success:
				progress["mutations"] = int(progress["mutations"]) + 1
	return {
		"triggered": true, "ok": true, "reason": &"", "coord": coord,
		"event_id": event_id, "choice": choice_key, "title": STORY_EVENTS[event_id]["title"],
		"added_cards": added, "skipped_cards": [], "used_items": used_items, "noise": noise, "vital_deltas": deltas, "story_note": note,
	}
