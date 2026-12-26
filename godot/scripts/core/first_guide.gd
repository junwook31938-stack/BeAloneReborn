class_name FirstGuide
extends RefCounted
## 첫 플레이 안내: 첫 며칠 동안 이동, 채집, 물건 쓰기, 흔적, 전투를 상황에 맞춰 하나씩 알려 준다.
## 무엇을 언제 보여 줄지만 정한다. 카드는 survival_hud.gd가 그리고, 끝낸 안내는 GameState.first_guide_done에 남는다.

const MOVE: StringName = &"move"
const FORAGE: StringName = &"forage"
const ITEMS: StringName = &"items" # 위쪽 수치를 눌러 가방 속 물건을 바로 쓰는 법
const TRACES: StringName = &"traces"
const ENEMY: StringName = &"enemy" # 지도에서 적을 대하는 법
const FIGHT: StringName = &"fight" # 전투 창 안에서 싸우는 법

const LAST_DAY: int = 3
const TRACES_DAY: int = 2
const ENEMY_DAY: int = 3
const TRACES_EARLY_RATIO: float = 0.5 # 흔적이 한계의 이 비율을 넘으면 2일차 전이라도 알려 준다
const ENEMY_EARLY_DISTANCE: int = 2 # 보이는 적이 이 거리 안이면 3일차 전이라도 알려 준다


## 안내가 있는 난이도. 새 게임 창의 켜기/끄기도 이 난이도에서만 누를 수 있다.
static func is_offered(difficulty: StringName) -> bool:
	return difficulty == &"easy"


## 안내를 켜는 조건은 여기서만 정한다. 지금은 쉬움 난이도의 첫 3일이고, 새 게임 창에서 끌 수 있다.
static func is_enabled(difficulty: StringName, day: int, is_turned_on: bool) -> bool:
	return is_turned_on and is_offered(difficulty) and day <= LAST_DAY


## 지금 보여 줄 안내. 없으면 빈 값.
## situation: day, ap, can_forage(지금 칸에서 채집할 수 있는지), is_fighting, can_use_item(수치 설명창에 지금 쓸 수 있는 물건이 있는지), traces_ratio, enemy_distance(보이는 적이 없으면 -1)
static func pick(done: Dictionary, situation: Dictionary) -> StringName:
	if bool(situation["is_fighting"]):
		return &"" if done.has(FIGHT) else FIGHT
	if not done.has(MOVE):
		return MOVE if int(situation["ap"]) > 0 else &""
	if not done.has(FORAGE) and bool(situation["can_forage"]):
		return FORAGE
	var day: int = int(situation["day"])
	var enemy_distance: int = int(situation["enemy_distance"])
	if not done.has(ENEMY) and enemy_distance >= 0 and enemy_distance <= ENEMY_EARLY_DISTANCE:
		return ENEMY
	if not done.has(ITEMS) and done.has(FORAGE) and bool(situation["can_use_item"]):
		return ITEMS
	if not done.has(TRACES) and (day >= TRACES_DAY or float(situation["traces_ratio"]) >= TRACES_EARLY_RATIO):
		return TRACES
	if not done.has(ENEMY) and day >= ENEMY_DAY:
		return ENEMY
	return &""
