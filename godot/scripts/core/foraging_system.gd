class_name ForagingSystem
extends RefCounted
## 헥스 타일 채집(Foraging) 코어 로직 모듈.
##
## 설계 원칙:
## - 렌더링/UI와 분리된 순수 로직(godot/scripts/core/)으로 HexGrid와 GameState를 연결한다.
## - 타일 지형별 채집 가능 여부, AP 비용, 가중치 드롭 테이블, 소음 누적 placeholder를 관리한다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.
## - 세부 드롭 확률·아이템 마스터 데이터·소음 추적자 전진 로직은 추후 data/items.json, data/tiles.json 및
##   전용 추적자 모듈로 분리할 수 있도록 placeholder로 유지한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal forage_succeeded(
	coord: Vector2i,
	terrain: StringName,
	card: Dictionary,
	ap_cost: int,
	noise_added: int
)
signal forage_rejected(coord: Vector2i, reason: StringName)
signal noise_accumulated(delta: int, total_noise: int, source_coord: Vector2i)
signal noise_changed(current_noise: int, threshold: int)
signal noise_reset(previous_noise: int)
signal encounter_triggered(coord: Vector2i, total_noise: int, threshold: int)
signal loud_noise_triggered(event_info: Dictionary)
signal card_used(card: Dictionary, effect: Dictionary)
signal map_event_triggered(event_result: Dictionary)

const NOISE_ENCOUNTER_THRESHOLD: int = 6
const DEFAULT_NOISE_ENCOUNTER_THRESHOLD: int = NOISE_ENCOUNTER_THRESHOLD
# 도로 노출 보정: 도로 위 채집과 0AP 연속 도로 이동에 더해지는 소음 (누적되면 기존 소음 조우로 이어진다)
const ROAD_NOISE_BONUS: int = 1
const TURN_NOISE_DECAY: int = 2 # 턴이 끝날 때마다 가라앉는 양
# V2-17 소음 이벤트: 임계치 도달 시 15~30% 확률로 발동 (일차 단계 + 초과 소음 1당 2%p)
const NOISE_EVENT_ID: StringName = &"noise_event"
const NOISE_EVENT_CHANCE_MIN: float = 0.15
const NOISE_EVENT_CHANCE_MAX: float = 0.30
const NOISE_EVENT_CHANCE_BY_TIER: Dictionary = {&"calm": 0.15, &"alert": 0.20, &"crisis": 0.25}
const NOISE_EVENT_HIDE_CHANCE: float = 0.70
const NOISE_EVENT_HIDE_COVER_BONUS: float = 0.15
const NOISE_EVENT_HIDE_FARMLAND_PENALTY: float = 0.15
const NOISE_EVENT_HIDE_STRESS: int = 10
const NOISE_EVENT_DEFEND_COMBAT_CHANCE: float = 0.50
const NOISE_EVENT_DEFEND_STRESS: int = 4
const NOISE_EVENT_DEFEND_ENEMY_HP_RATIO: float = 0.75
const NOISE_EVENT_DECAY_MAX: float = 0.50 # 숨기 성공
const NOISE_EVENT_DECAY_MIN: float = 0.35 # 발각 또는 방어 태세
const FLEE_NOISE_DECAY_MIN: int = 2
const DEFAULT_MAP_EVENT_CHANCE: float = 0.25
const REVISIT_CHANCE_PENALTY_PER_VISIT: float = 0.22
const MIN_REVISIT_FORAGE_CHANCE: float = 0.25

# v0.3.5: 이벤트 기반 확률적 큰 소음 트리거 상수
const NOISE_STATE_QUIET: StringName = &"quiet"
const NOISE_STATE_CAUTION: StringName = &"caution"
const NOISE_STATE_LOUD: StringName = &"loud"
const ACTION_LOUD_NOISE_BASE_CHANCE: Dictionary = {
	&"forage": 0.14,
	&"move": 0.05,
	&"chop": 0.28,
	&"combat": 0.30,
	&"trap": 0.45,
	&"default": 0.10,
}
const TERRAIN_LOUD_NOISE_BONUS: Dictionary = {
	&"plain": 0.0,
	&"forest": 0.05,
	&"hill": 0.08,
	&"mountain": 0.06,
	&"marsh": -0.06,
	&"ruins": 0.08,
	&"farmland": 0.0,
	&"city": 0.12,
}
const LOUD_NOISE_DAY_BONUS_PER_TIER: float = 0.06
const LOUD_NOISE_AGILITY_SUPPRESS_PER_POINT: float = 0.03
const MIN_LOUD_NOISE_CHANCE: float = 0.02
const MAX_LOUD_NOISE_CHANCE: float = 0.75
const LOUD_NOISE_LISTENERS: Array[Dictionary] = [
	{"id": &"zombie", "label": "좀비", "weight": 55},
	{"id": &"survivor", "label": "주변 생존자", "weight": 25},
	{"id": &"zombie_and_survivor", "label": "좀비·주변 생존자", "weight": 20},
]

const EVENT_CHOICE_SAFE: StringName = &"safe"
const EVENT_CHOICE_RISKY: StringName = &"risky"

const SCALING_TIER_CALM: StringName = &"calm"
const SCALING_TIER_ALERT: StringName = &"alert"
const SCALING_TIER_CRISIS: StringName = &"crisis"

const ITEMS_DATA_PATH: String = "res://data/items.json"
const ITEMS_LOCALE_CSV_PATH: String = "res://locale/items.csv"
const ITEM_ICON_DIR: String = "res://art/items/"
const ITEM_CATEGORY_GENERAL: StringName = &"general"
const ITEM_CATEGORY_FOOD: StringName = &"food"
const ITEM_CATEGORY_MEDICINE: StringName = &"medicine"
const ITEM_CATEGORY_TOOL: StringName = &"tool"
const ITEM_CATEGORY_EQUIPMENT: StringName = &"equipment"
const ITEM_CATEGORIES: Array[StringName] = [
	ITEM_CATEGORY_GENERAL,
	ITEM_CATEGORY_FOOD,
	ITEM_CATEGORY_MEDICINE,
	ITEM_CATEGORY_TOOL,
	ITEM_CATEGORY_EQUIPMENT,
]

static var _items_table_cache: Dictionary = {}
static var _items_table_loaded: bool = false
static var _items_loaded_from_file: bool = false
static var _items_loaded_path: String = ""
static var _item_translations_registered: bool = false

# 표면 오염도 상승 경로 (강가 '씻기'로 제거)
const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const WATER_COLLECT_INFECTION: int = 3
const POI_FORAGE_INFECTION: Dictionary = {
	&"house": 4,
	&"supply_post": 3,
	&"tent": 2,
}
# 맵 이벤트 분기별 유물 발견 확률
const EVENT_RELIC_CHANCE: Dictionary = {
	&"supply_cache": {EVENT_CHOICE_RISKY: 0.20},
	&"radio_clue": {EVENT_CHOICE_RISKY: 0.15},
	&"checkpoint": {EVENT_CHOICE_RISKY: 0.15},
	&"shrine_camp": {EVENT_CHOICE_RISKY: 0.10},
	&"signal_flare": {EVENT_CHOICE_RISKY: 0.10},
	&"quarantine_crate": {EVENT_CHOICE_RISKY: 0.15},
}

# GDD v0.3: 확정 조합/분해 레시피 (RNG 완전 배제, 핵심 재료 내구도 상속 유지)
const DETERMINISTIC_CRAFT_RECIPES: Dictionary = {
	&"spear": {
		"id": "spear",
		"label": "창",
		"ap_cost": 1,
		"ingredients": ["branch", "knife", "rope"],
		"inherit_durability_from": "knife",
		"default_durability": 20,
		"tags": ["무기"],
	},
	&"campfire": {
		"id": "campfire",
		"label": "모닥불",
		"ap_cost": 1,
		"ingredients": ["branch", "branch"],
		"default_durability": 3,
		"tags": ["시설", "불"],
	},
	&"torch": {
		"id": "torch",
		"label": "횃불",
		"ap_cost": 1,
		"ingredients": ["branch", "cloth"],
		"default_durability": 4,
		"tags": ["도구", "불"],
	},
	&"purify_water_tablet": {
		"id": "water_bottle",
		"label": "생수 정수 (정수 알약)",
		"ap_cost": 1,
		"ingredients": ["polluted_water", "purification_tablet"],
		"output_charges": 3,
		"tags": ["수분", "용기"],
	},
	&"boil_water_campfire": {
		"id": "water_bottle",
		"label": "생수 정수 (모닥불 가열)",
		"ap_cost": 1,
		"ingredients": ["polluted_water", "campfire"],
		"keep_ingredients": ["campfire"],
		"output_charges": 3,
		"tags": ["수분", "용기"],
	},
	&"raft": {
		"id": "raft",
		"label": "임시 뗏목",
		"ap_cost": 1,
		"ingredients": ["wood_log", "wood_log", "rope"],
		"default_durability": 2,
		"tags": ["도구", "도하"],
	},
	&"raft_branch": {
		"id": "raft",
		"label": "임시 뗏목 (나뭇가지)",
		"ap_cost": 1,
		"ingredients": ["branch", "branch", "branch", "branch", "rope"],
		"default_durability": 1,
		"tags": ["도구", "도하"],
	},
	&"grappling_hook": {
		"id": "grappling_hook",
		"label": "갈고리 밧줄",
		"ap_cost": 1,
		"ingredients": ["rope", "scrap_metal", "scrap_metal"],
		"tags": ["도구", "도하"],
	},
	&"signal_flare": {
		"id": "signal_flare",
		"label": "조명탄",
		"ap_cost": 1,
		"ingredients": ["flint", "duct_tape", "scrap_metal"],
		"tags": ["전투", "신호", "일회용"],
	},
	&"syringe": {
		"id": "syringe",
		"label": "주사기",
		"ap_cost": 1,
		"ingredients": ["painkiller", "disinfectant", "scrap_metal"],
		"tags": ["의약품", "일회용"],
	},
	&"cook_meat": {
		"id": "dried_meat",
		"label": "육포 만들기 (모닥불)",
		"ap_cost": 1,
		"ingredients": ["raw_meat", "campfire"],
		"keep_ingredients": ["campfire"],
		"tags": ["식량", "일회용"],
	},
	&"winter_coat": {
		"id": "winter_coat",
		"label": "방한 외투",
		"ap_cost": 1,
		"ingredients": ["hide", "hide", "hide", "rope"],
		"default_durability": 15,
		"tags": ["장비", "방한"],
	},
	# 카드를 만들지 않고 닳은 무기의 내구도를 되돌린다 (대상은 GameState.get_repair_target)
	&"repair_tape": {
		"id": "duct_tape",
		"label": "무기 수리 (덕트 테이프)",
		"ap_cost": 1,
		"ingredients": ["duct_tape"],
		"repair_amount": 6,
	},
	&"repair_scrap": {
		"id": "scrap_metal",
		"label": "무기 수리 (고철과 돌)",
		"ap_cost": 1,
		"ingredients": ["scrap_metal", "stone"],
		"repair_amount": 10,
	},
	# 카드를 만들지 않고 총의 잔탄을 가득 채운다 (대상은 GameState.get_reload_target)
	&"reload": {
		"id": "ammo_box",
		"label": "총 재장전 (탄약 상자)",
		"ap_cost": 1,
		"ingredients": ["ammo_box"],
		"reload": true,
	},
	# 카드를 만들지 않고 현재 타일에 바로 설치해 거점으로 삼는다.
	&"tent": {
		"id": "tent",
		"label": "야영 텐트 설치",
		"ap_cost": 1,
		"ingredients": ["branch", "branch", "cloth", "cloth", "rope"],
		"install_poi": &"tent",
		"tags": ["시설"],
	},
}
const DETERMINISTIC_DISMANTLE_RECIPES: Dictionary = {
	"spear": {
		"outputs": [
			{"id": "branch", "tags": ["재료"]},
			{"id": "knife", "tags": ["무기"], "inherit_durability": true},
		],
	},
	"campfire": {"outputs": [{"id": "branch", "tags": ["재료"]}]},
	"torch": {"outputs": [{"id": "branch", "tags": ["재료"]}]},
	"winter_coat": {"outputs": [{"id": "cloth", "tags": ["재료"]}, {"id": "cloth", "tags": ["재료"]}]},
	"grappling_hook": {"outputs": [{"id": "rope", "tags": ["재료"]}, {"id": "scrap_metal", "tags": ["재료"]}]},
	"raft": {"outputs": [{"id": "rope", "tags": ["재료"]}]},
	"signal_flare": {"outputs": [{"id": "scrap_metal", "tags": ["재료"]}]},
	"syringe": {"outputs": [{"id": "scrap_metal", "tags": ["재료"]}]},
	"snare": {"outputs": [{"id": "rope", "tags": ["재료"]}]},
}

# 카드/아이템 기본 폴백 테이블 (외부 res://data/items.json 로딩 실패 시 안전 폴백)
const ITEM_EFFECTS: Dictionary = {
	"canned_food": {
		"category": &"food",
		"kind": &"consumable",
		"label": "통조림",
		"delta": {"hp": 4, "stress": -2, "hunger": 22, "thirst": 4},
	},
	"wild_berry": {
		"category": &"food",
		"kind": &"consumable",
		"label": "산딸기",
		"delta": {"hp": 0, "stress": -1, "hunger": 12, "thirst": 8},
	},
	"wild_herb": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "야생 약초",
		"delta": {"hp": 10, "stress": -4, "hunger": 2, "thirst": 0},
	},
	"bandage": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "붕대",
		"delta": {"hp": 20, "stress": -3, "hunger": 0, "thirst": 0},
	},
	"medkit": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "구급상자",
		"delta": {"hp": 45, "stress": -6, "hunger": 0, "thirst": 0},
	},
	"antibiotics": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "항생제",
		"delta": {"hp": 15, "stress": -4, "hunger": 0, "thirst": 0, "infection": -35},
	},
	"dried_meat": {
		"category": &"food",
		"kind": &"consumable",
		"label": "육포",
		"delta": {"hp": 2, "stress": -1, "hunger": 25, "thirst": -4},
	},
	"ration_pack": {
		"category": &"food",
		"kind": &"consumable",
		"label": "전투식량",
		"delta": {"hp": 6, "stress": -6, "hunger": 40, "thirst": 6},
	},
	"water_bottle": {
		"category": &"food",
		"kind": &"consumable",
		"label": "생수병",
		"description": "깨끗한 식수(최대 3회). 다 마시거나 비우면 빈 물병이 남습니다.",
		"max_charges": 3,
		"empty_id": "empty_bottle",
		"delta": {"hp": 0, "stress": -2, "hunger": 0, "thirst": 30},
	},
	"polluted_water": {
		"category": &"food",
		"kind": &"consumable",
		"label": "오염된 물",
		"description": "강가에서 채수한 비정수 물. 모닥불·정수 알약으로 정화할 수 있습니다.",
		"max_charges": 1,
		"empty_id": "empty_bottle",
		"delta": {"hp": -5, "stress": 4, "hunger": 0, "thirst": 18, "infection": 10},
	},
	"empty_bottle": {
		"category": &"tool",
		"kind": &"tool",
		"label": "빈 물병",
		"description": "강가 인접 타일에서 오염된 물을 채수할 때 필요한 빈 용기입니다.",
	},
	"chocolate": {
		"category": &"food",
		"kind": &"luxury",
		"label": "초콜릿",
		"delta": {"hp": 0, "stress": -16, "hunger": 10, "thirst": -2},
	},
	"radio_clue": {
		"category": &"general",
		"kind": &"clue",
		"label": "무전 단서",
		"delta": {"hp": 0, "stress": -8, "hunger": 0, "thirst": 0},
	},
	"raw_meat": {
		"category": &"food",
		"kind": &"consumable",
		"label": "생고기",
		"delta": {"hp": 0, "stress": 3, "hunger": 12, "thirst": 0, "infection": 8},
	},
	"hide": {"category": &"general", "kind": &"material", "label": "가죽"},
	"branch": {"category": &"general", "kind": &"material", "label": "나뭇가지"},
	"rope": {"category": &"general", "kind": &"material", "label": "밧줄"},
	"stone": {"category": &"general", "kind": &"material", "label": "돌멩이"},
	"scrap_metal": {"category": &"general", "kind": &"material", "label": "고철"},
	"cloth": {"category": &"general", "kind": &"material", "label": "천 조각"},
	"wood_log": {"category": &"general", "kind": &"material", "label": "통나무"},
	"matches": {"category": &"tool", "kind": &"tool", "label": "성냥", "durability": 5},
	"flint": {"category": &"tool", "kind": &"tool", "label": "부싯돌"},
	"campfire": {"category": &"tool", "kind": &"tool", "label": "모닥불", "durability": 3},
	"raft": {"category": &"general", "kind": &"facility", "label": "임시 뗏목", "durability": 2},
	"grappling_hook": {"category": &"tool", "kind": &"tool", "label": "갈고리 밧줄"},
	"signal_flare": {"category": &"tool", "kind": &"combat", "label": "조명탄", "delta": {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0}},
	"syringe": {"category": &"medicine", "kind": &"medicine", "label": "주사기", "delta": {"hp": 25, "stress": 0, "hunger": 0, "thirst": 0, "infection": -20}},
	"tent": {"category": &"general", "kind": &"facility", "label": "야영 텐트"},
	"crowbar": {"category": &"tool", "kind": &"tool", "label": "지렛대", "durability": 30},
	"snare": {"category": &"tool", "kind": &"tool", "label": "덫", "durability": 4},
	"lockpick": {"category": &"tool", "kind": &"tool", "label": "자물쇠따개", "durability": 5},
	"torch": {"category": &"tool", "kind": &"tool", "label": "횃불", "durability": 4},
	"knife": {"category": &"equipment", "kind": &"weapon", "label": "단검", "durability": 20},
	"scrap_knife": {"category": &"equipment", "kind": &"weapon", "label": "녹슨 칼", "durability": 12},
	"axe": {"category": &"equipment", "kind": &"weapon", "label": "도끼", "durability": 24},
	"spear": {"category": &"equipment", "kind": &"weapon", "label": "창", "durability": 20},
	"winter_coat": {"category": &"equipment", "kind": &"armor", "label": "방한 외투", "durability": 15},
	"pistol": {"category": &"equipment", "kind": &"weapon", "label": "권총", "is_firearm": true, "durability": 6, "max_durability": 6, "fire_noise": 4},
	"shotgun": {"category": &"equipment", "kind": &"weapon", "label": "산탄총", "is_firearm": true, "durability": 3, "max_durability": 3, "fire_noise": 8},
	"hunting_rifle": {"category": &"equipment", "kind": &"weapon", "label": "사냥용 소총", "is_firearm": true, "durability": 4, "max_durability": 4, "fire_noise": 6},
	"ammo_box": {"category": &"tool", "kind": &"ammo", "label": "탄약 상자"},
	"mutation_sample": {"category": &"general", "kind": &"clue", "label": "변이 샘플"},
	"culture_reagent": {"category": &"general", "kind": &"clue", "label": "배양 시약"},
}

# 타일 이벤트 마커에 배정되는 맵 이벤트 10종 (안전/위험 2지선다)
# - threat: 타일 정보창·마커에 쓰는 예상 위협도(low/medium/high)
# - choices[].outcome: 결과 데이터. hint가 없으면 outcome에서 효과 요약을 자동 생성해 표시와 실제 결과를 일치시킨다.
#   (기존 3종은 resolve_map_event()의 전용 분기와 수기 hint를 유지한다)
# - 위험 분기 판정은 EVENT_CHECKS에 모아 둔다. choices[].outcome은 판정에 성공했을 때의 결과다.
# V2-20 이동 중 스폰과 위험 선택지 접근 스폰
const MOVE_SPAWN_BASE_CHANCE: float = 0.10
const MOVE_SPAWN_ROAD_BONUS: float = 0.05
const MOVE_SPAWN_NOISE_BONUS: float = 0.05 # 누적 소음이 임계치의 절반 이상일 때
const MOVE_SPAWN_FIRST_DAY: int = 2
const EVENT_APPROACH_CHANCE: float = 0.35
const EVENT_APPROACH_HIGH_CHANCE: float = 0.50 # 위협 high 이벤트와 신호탄
const EVENT_THREAT_LABELS: Dictionary = {&"low": "낮음", &"medium": "보통", &"high": "높음"}
const EVENT_APPROACH_FAIL_MULT: float = 2.0 # 판정에 성공하면 적이 오지 않고, 실패하면 확률이 두 배가 된다

# STAT-03 위험 분기 판정: 주사위(1~6) + 스탯 + 가진 아이템 중 가장 큰 보정 1개 >= dc 이면 풀 보상.
# fail: keep = 실패해도 남는 보상 순번(keep_ids는 outcome이 없는 이벤트의 안내용 이름), hp/stress/infection/noise = 추가로 더해지는 손해, enemy = 바로 전투하는 적
const EVENT_CHECKS: Dictionary = {
	&"supply_cache": {"stat": "investigation", "dc": 6, "items": {"torch": 2, "crowbar": 2}, "fail": {"keep": [1], "keep_ids": ["bandage"], "noise": 1}},
	&"noise_trap": {"stat": "finesse", "dc": 6, "items": {"lockpick": 3, "knife": 2, "scrap_knife": 1}, "fail": {"keep": [], "hp": -3, "noise": 1}},
	&"radio_clue": {"stat": "investigation", "dc": 6, "items": {"scrap_metal": 1, "duct_tape": 2}, "fail": {"keep": [0], "keep_ids": ["radio_clue"], "stress": 8, "noise": 1}},
	&"abandoned_car": {"stat": "strength", "dc": 7, "items": {"crowbar": 3, "axe": 2, "spear": 1, "knife": 1}, "fail": {"keep": [0], "hp": -3, "noise": 1}},
	&"checkpoint": {"stat": "agility", "dc": 6, "items": {}, "fail": {"keep": [1], "enemy": &"raider", "enemy_label": "약탈자"}},
	&"hunting_trail": {"stat": "agility", "dc": 6, "items": {"snare": 3, "spear": 1}, "fail": {"keep": [0], "enemy": &"feral_dog", "enemy_label": "야생 들개"}},
	&"shrine_camp": {"stat": "willpower", "dc": 6, "items": {"torch": 2, "chocolate": 1}, "fail": {"keep": [1], "stress": 6, "infection": 2}},
	&"well_spring": {"stat": "agility", "dc": 7, "items": {"rope": 3}, "fail": {"keep": [0], "hp": -6}},
	&"signal_flare": {"stat": "finesse", "dc": 6, "items": {"flint": 1, "matches": 2}, "fail": {"keep": [0], "hp": -3, "noise": 1}},
	&"quarantine_crate": {"stat": "medicine", "dc": 7, "items": {"medkit": 3, "antibiotics": 2, "bandage": 1}, "fail": {"keep": [1], "hp": -2, "infection": 6}},
}
const EVENT_DELTA_LABELS: Dictionary = {"hp": "체력", "stress": "정신력", "hunger": "허기", "thirst": "갈증", "infection": "감염", "noise": "소음"}
const EVENT_HOOK_BONUS: int = 2 # 갈고리 밧줄은 민첩·손재주 판정 어디에나 도움이 된다
const EVENT_STAT_LABELS: Dictionary = {"strength": "근력", "agility": "민첩", "investigation": "조사", "medicine": "의술", "finesse": "손재주", "willpower": "정신력"}

# 특정 지형에만 어울리는 이벤트. 여기 없는 이벤트는 어디에나 나온다.
const EVENT_TERRAINS: Dictionary = {
	&"abandoned_car": [&"plain", &"farmland", &"ruins", &"city", &"wasteland"],
	&"checkpoint": [&"plain", &"farmland", &"ruins", &"city", &"wasteland"],
	&"hunting_trail": [&"plain", &"farmland", &"forest", &"hill", &"marsh"],
	&"shrine_camp": [&"plain", &"farmland", &"forest", &"hill"],
	&"well_spring": [&"plain", &"farmland", &"forest", &"hill", &"ruins"],
}

const MAP_EVENTS: Dictionary = {
	&"supply_cache": {
		"id": &"supply_cache",
		"title": "보급품 캐시",
		"description": "무너진 창고 틈에 보급 상자가 보입니다.",
		"weight": 40,
		"threat": &"medium",
		"reward_pool": ["canned_food", "water_bottle", "chocolate"],
		"choices": {
			&"safe": {"label": "신중히 수색", "hint": "식량/식수 1장 · 소음 없음"},
			&"risky": {"label": "깊숙이 뒤지기", "hint": "보급 2장 · 체력-4 · 정신력-2 · 허기-2 · 감염+3 · 소음+2 · 유물 가능성", "reward_count": 2},
		},
	},
	&"noise_trap": {
		"id": &"noise_trap",
		"title": "소음 함정",
		"description": "발밑에 녹슨 깡통과 철사 함정이 걸려 있습니다.",
		"weight": 35,
		"threat": &"medium",
		"noise": 2,
		"stress_delta": 4,
		"choices": {
			&"safe": {"label": "조심히 우회", "hint": "정신력-1 · 허기-2 · 갈증-1 · 소음-1"},
			&"risky": {"label": "강행 수거", "hint": "덫 · 체력-6 · 정신력-5 · 감염+2 · 소음+3"},
		},
	},
	&"radio_clue": {
		"id": &"radio_clue",
		"title": "무전 단서",
		"description": "잡음 섞인 비상 무전 신호가 잡힙니다.",
		"weight": 25,
		"threat": &"low",
		"stress_delta": -6,
		"reward_card_id": "radio_clue",
		"choices": {
			&"safe": {"label": "신호만 기록", "hint": "무전 단서 · 정신력+6 · 소음-1"},
			&"risky": {"label": "응답 송신", "hint": "무전 단서, 초콜릿 · 정신력+12 · 갈증-2 · 소음+2 · 유물 가능성", "reward_count": 2},
		},
	},
	&"abandoned_car": {
		"id": &"abandoned_car",
		"title": "방치 차량",
		"description": "문이 반쯤 열린 차량이 길가에 버려져 있습니다.",
		"weight": 20,
		"threat": &"medium",
		"art_path": "res://art/items/card_crowbar.png",
		"choices": {
			&"safe": {"label": "겉만 살피기", "outcome": {"cards": ["scrap_metal"], "hunger": -1}},
			&"risky": {"label": "트렁크 강제 개방", "outcome": {"cards": ["duct_tape"], "pool": ["crowbar", "rope", "matches"], "hp": -4, "noise": 3}},
		},
	},
	&"checkpoint": {
		"id": &"checkpoint",
		"title": "검문소 잔해",
		"description": "바리케이드 너머로 인기척이 납니다.",
		"weight": 12,
		"threat": &"high",
		"art_path": "res://art/pois/card_checkpoint.png",
		"choices": {
			&"safe": {"label": "외곽 초소만 수색", "outcome": {"cards": ["bandage"], "stress": 2}},
			&"risky": {"label": "안쪽 막사 진입", "outcome": {
				"cards": ["medkit", "ration_pack"], "stress": 4, "noise": 1,
			}},
		},
	},
	&"hunting_trail": {
		"id": &"hunting_trail",
		"title": "동물 흔적",
		"description": "진흙 위로 갓 찍힌 발자국이 수풀까지 이어집니다.",
		"weight": 18,
		"threat": &"medium",
		"art_path": "res://art/items/card_snare.png",
		"choices": {
			&"safe": {"label": "주변 열매만 채집", "outcome": {"cards": ["wild_berry"], "stress": -2}},
			&"risky": {"label": "끝까지 추적", "outcome": {
				"cards": ["dried_meat", "dried_meat"], "hunger": -3, "thirst": -3,
			}},
		},
	},
	&"shrine_camp": {
		"id": &"shrine_camp",
		"title": "야영지 흔적",
		"description": "누군가 머물다 떠난 야영지에 온기가 남아 있습니다.",
		"weight": 15,
		"threat": &"low",
		"art_path": "res://art/pois/card_camp_ruin.png",
		"choices": {
			&"safe": {"label": "잠시 숨 고르기", "outcome": {"stress": -8, "hunger": -1}},
			&"risky": {"label": "남은 짐 뒤지기", "outcome": {"cards": ["matches", "cloth"], "stress": 4, "infection": 2}},
		},
	},
	&"well_spring": {
		"id": &"well_spring",
		"title": "오래된 우물",
		"description": "이끼 낀 우물 바닥에서 물소리가 들립니다.",
		"weight": 15,
		"threat": &"low",
		"art_path": "res://art/items/card_water_bottle.png",
		"choices": {
			&"safe": {"label": "천으로 걸러 마시기", "outcome": {"thirst": 15, "infection": 1}},
			&"risky": {"label": "우물 안으로 내려가기", "outcome": {"cards": ["water_bottle", "purification_tablet"], "hp": -5, "infection": 4}},
		},
	},
	&"signal_flare": {
		"id": &"signal_flare",
		"title": "조명탄 상자",
		"description": "구조대 표식이 찍힌 조명탄 상자를 발견했습니다.",
		"weight": 10,
		"threat": &"medium",
		"art_path": "res://assets/events/event_signal.png",
		"choices": {
			&"safe": {"label": "조명탄만 챙기기", "outcome": {"cards": ["signal_flare"]}},
			&"risky": {"label": "쏘아 올려 신호하기", "outcome": {"cards": ["radio_clue", "ration_pack"], "stress": -10, "noise": 4}},
		},
	},
	&"quarantine_crate": {
		"id": &"quarantine_crate",
		"title": "구호품 낙하",
		"description": "격리 표식이 붙은 구호품 상자가 낙하산에 걸려 있습니다.",
		"weight": 10,
		"threat": &"high",
		"art_path": "res://assets/events/event_cache.png",
		"choices": {
			&"safe": {"label": "바깥 포장만 회수", "outcome": {"cards": ["canned_food"], "infection": 2}},
			&"risky": {"label": "봉인 해제", "outcome": {"cards": ["antibiotics", "medkit"], "hp": -4, "infection": 8, "noise": 2}},
		},
	},
}

# ==============================================================================
# 타일 타입별 채집 규칙 및 드롭 테이블 (MVP placeholder)
# ==============================================================================
# NOTE(placeholder):
# - 추후 data/tiles.json 및 data/items.json 단일 스키마 도입 시 외부 데이터로 치환한다.
# - GDD [T-02] 확정 규칙에 따라 정지 상태 채집 시 40장 초과 적재(allow_overflow = true)를 기본 허용한다.
# - mountain(동굴/주택 POI: GDD [M-04]) 및 water(인접 강/호수 취수·낚시: GDD [M-05])는
#   통행 불가 타일이므로 현재 채집 불가로 두고 추후 별도 상호작용 규칙에서 확장한다.
const FORAGE_TABLE: Dictionary = {
	&"plain": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 0,
		"drops": [
			{"id": "branch", "weight": 45, "tags": ["재료"]},
			{"id": "wild_herb", "weight": 30, "tags": ["식량", "의약품"]},
			{"id": "cloth", "weight": 15, "tags": ["재료"]},
			{"id": "wild_berry", "weight": 10, "tags": ["식량", "일회용"]},
		],
	},
	&"forest": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 0,
		"drops": [
			{"id": "branch", "weight": 55, "tags": ["재료"]},
			{"id": "wild_berry", "weight": 20, "tags": ["식량", "일회용"]},
			{"id": "rope", "weight": 15, "tags": ["재료"]},
			{"id": "wood_log", "weight": 10, "tags": ["재료"]},
		],
	},
	&"hill": {
		"forageable": true,
		"ap_cost": 2,
		"noise": 0,
		"drops": [
			{"id": "stone", "weight": 40, "tags": ["재료"]},
			{"id": "flint", "weight": 25, "tags": ["도구", "재료"]},
			{"id": "branch", "weight": 20, "tags": ["재료"]},
			{"id": "wild_herb", "weight": 15, "tags": ["식량", "의약품"]},
		],
	},
	&"marsh": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 0,
		"drops": [
			{"id": "wild_herb", "weight": 45, "tags": ["식량", "의약품"]},
			{"id": "wild_berry", "weight": 20, "tags": ["식량", "일회용"]},
			{"id": "branch", "weight": 20, "tags": ["재료"]},
			{"id": "water_bottle", "weight": 15, "tags": ["식량", "수분"]},
		],
	},
	&"ruins": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 1,
		"drops": [
			{"id": "scrap_metal", "weight": 35, "tags": ["재료"]},
			{"id": "cloth", "weight": 25, "tags": ["재료"]},
			{"id": "rope", "weight": 15, "tags": ["재료"]},
			{"id": "duct_tape", "weight": 10, "tags": ["재료"]},
			{"id": "canned_food", "weight": 8, "tags": ["식량", "일회용"]},
			{"id": "bandage", "weight": 7, "tags": ["의약품", "일회용"]},
			{"id": "axe", "weight": 5, "tags": ["무기", "장비"]},
		],
	},
	&"farmland": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 0,
		"drops": [
			{"id": "wild_berry", "weight": 55, "tags": ["식량", "일회용"]},
			{"id": "wild_herb", "weight": 20, "tags": ["식량", "의약품"]},
			{"id": "branch", "weight": 15, "tags": ["재료"]},
			{"id": "canned_food", "weight": 10, "tags": ["식량", "일회용"]},
		],
	},
	&"city": {
		"forageable": true,
		"ap_cost": 1,
		"noise": 2,
		"drops": [
			{"id": "bandage", "weight": 16, "tags": ["의약품", "일회용"]},
			{"id": "canned_food", "weight": 14, "tags": ["식량", "일회용"]},
			{"id": "syringe", "weight": 12, "tags": ["의약품", "일회용"]},
			{"id": "antibiotics", "weight": 10, "tags": ["의약품", "일회용"]},
			{"id": "medkit", "weight": 8, "tags": ["의약품", "일회용"]},
			{"id": "crowbar", "weight": 10, "tags": ["도구"]},
			{"id": "lockpick", "weight": 8, "tags": ["도구"]},
			{"id": "duct_tape", "weight": 10, "tags": ["재료"]},
			{"id": "signal_flare", "weight": 6, "tags": ["전투", "신호", "일회용"]},
			{"id": "grappling_hook", "weight": 6, "tags": ["도구", "도하"]},
		],
	},
	&"lake": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
	&"wasteland": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
	&"mountain": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
	&"water": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
	&"river": {
		"forageable": false,
		"ap_cost": -1,
		"noise": 0,
		"drops": [],
	},
}

# v0.3.3: POI별 개연성 보급 드롭 테이블 (주택가·폐가=통조림/항생제/의약품, 텐트=야영 보급, 초소=군/의료 보급)
const POI_DROP_TABLES: Dictionary = {
	&"house": [
		{"id": "canned_food", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "bandage", "weight": 20, "tags": ["의약품", "일회용"]},
		{"id": "antibiotics", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "painkiller", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "disinfectant", "weight": 10, "tags": ["의약품", "일회용"]},
		{"id": "water_bottle", "weight": 10, "tags": ["수분", "용기"]},
		{"id": "duct_tape", "weight": 5, "tags": ["재료", "수리"]},
		{"id": "syringe", "weight": 8, "tags": ["의약품", "일회용"]},
		{"id": "scrap_knife", "weight": 8, "tags": ["무기", "장비"]},
	],
	&"tent": [
		{"id": "dried_meat", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "water_bottle", "weight": 25, "tags": ["수분", "용기"]},
		{"id": "bandage", "weight": 20, "tags": ["의약품", "일회용"]},
		{"id": "rope", "weight": 15, "tags": ["재료"]},
		{"id": "knife", "weight": 25, "tags": ["무기", "장비"]},
	],
	&"supply_post": [
		{"id": "canned_food", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "medkit", "weight": 20, "tags": ["의약품", "일회용"]},
		{"id": "purification_tablet", "weight": 20, "tags": ["의약품", "정수", "일회용"]},
		{"id": "water_bottle", "weight": 20, "tags": ["수분", "용기"]},
		{"id": "antibiotics", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "smoke_bomb", "weight": 15, "tags": ["전투", "일회용"]},
		{"id": "signal_flare", "weight": 10, "tags": ["전투", "신호", "일회용"]},
		{"id": "syringe", "weight": 10, "tags": ["의약품", "일회용"]},
	],
	&"windmill": [
		{"id": "canned_food", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "dried_meat", "weight": 15, "tags": ["식량", "일회용"]},
		{"id": "rope", "weight": 20, "tags": ["재료"]},
		{"id": "cloth", "weight": 20, "tags": ["재료"]},
		{"id": "wood_log", "weight": 20, "tags": ["재료"]},
		{"id": "axe", "weight": 12, "tags": ["무기", "장비"]},
	],
	&"lab": [
		{"id": "antibiotics", "weight": 30, "tags": ["의약품", "일회용"]},
		{"id": "syringe", "weight": 30, "tags": ["의약품", "일회용"]},
		{"id": "disinfectant", "weight": 25, "tags": ["의약품", "일회용"]},
		{"id": "painkiller", "weight": 15, "tags": ["의약품", "일회용"]},
	],
	&"cave": [
		{"id": "flint", "weight": 30, "tags": ["도구", "재료"]},
		{"id": "stone", "weight": 25, "tags": ["재료"]},
		{"id": "torch", "weight": 20, "tags": ["도구"]},
		{"id": "rope", "weight": 15, "tags": ["재료"]},
		{"id": "grappling_hook", "weight": 10, "tags": ["도구", "도하"]},
	],
}

# ==============================================================================
# 상태 필드
# ==============================================================================
var _hex_grid: HexGrid = null
var _game_state: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# TODO(GDD [T-03] 소음 추적자 placeholder):
# - v0.3.5: 누적 수치 중심 표기를 이벤트 기반 확률적 큰 소음 트리거로 전환하되,
#   기존 세이브(save_mvp.json) 및 임계치 방어 호환성을 위해 accumulated_noise를 내부 보조 지표로 유지한다.
var accumulated_noise: int = 0
var noise_encounter_threshold: int = NOISE_ENCOUNTER_THRESHOLD
var loud_noise_events_enabled: bool = true
var noise_status_level: StringName = NOISE_STATE_QUIET
var last_loud_noise_event: Dictionary = {}


func _init(hex_grid: HexGrid = null, game_state: Node = null, rng_seed: int = -1) -> void:
	_hex_grid = hex_grid
	_game_state = game_state
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()


# ==============================================================================
# 의존성 설정 및 안전 조회
# ==============================================================================
func set_hex_grid(hex_grid: HexGrid) -> void:
	_hex_grid = hex_grid


func get_hex_grid() -> HexGrid:
	return _hex_grid


func set_game_state(game_state: Node) -> void:
	_game_state = game_state


func get_game_state() -> Node:
	return _resolve_game_state(null)


func set_seed(rng_seed: int) -> void:
	_rng.seed = rng_seed


func _resolve_game_state(override_state: Node) -> Node:
	if override_state != null and is_instance_valid(override_state):
		return override_state
	if _game_state != null and is_instance_valid(_game_state):
		return _game_state
	if _hex_grid != null:
		var grid_state: Node = _hex_grid.get_game_state()
		if grid_state != null and is_instance_valid(grid_state):
			return grid_state
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree: SceneTree = main_loop as SceneTree
		if tree.root != null:
			return tree.root.get_node_or_null("GameState")
	return null


# ==============================================================================
# 드롭 테이블 및 비용 조회
# ==============================================================================
func get_forage_config(terrain: StringName) -> Dictionary:
	if not FORAGE_TABLE.has(terrain):
		return {}
	return (FORAGE_TABLE[terrain] as Dictionary).duplicate(true)


func is_terrain_forageable(terrain: StringName) -> bool:
	if not FORAGE_TABLE.has(terrain):
		return false
	var config: Dictionary = FORAGE_TABLE[terrain] as Dictionary
	if not bool(config.get("forageable", false)):
		return false
	var drops: Variant = config.get("drops", [])
	return (drops is Array) and not (drops as Array).is_empty()


func get_forage_cost(coord: Vector2i) -> int:
	if _hex_grid == null or not _hex_grid.has_tile(coord):
		return -1
	if SpecialTiles.DROPS.has(_hex_grid.get_special_type(coord)) or _hex_grid.get_special_type(coord) == SpecialTiles.LAB:
		return SpecialTiles.SEARCH_AP
	var terrain: StringName = _hex_grid.get_terrain(coord)
	if not FORAGE_TABLE.has(terrain):
		return -1
	return int((FORAGE_TABLE[terrain] as Dictionary).get("ap_cost", -1))


## 야외에서 손으로 하는 채집은 조용하고, 건물을 뒤지는 폐허와 도시만 소음이 난다. 날짜와는 상관없다.
func get_forage_noise(terrain: StringName) -> int:
	return int((FORAGE_TABLE[terrain] as Dictionary)["noise"]) if FORAGE_TABLE.has(terrain) else 0


## 이 칸에서 한 번 채집할 때 실제로 쌓이는 소음 (특수 타일의 조용한 수색, 도로 보너스 포함).
func get_tile_forage_noise(coord: Vector2i) -> int:
	if _hex_grid == null:
		return 0
	var is_quiet_search: bool = not _hex_grid.get_special_type(coord).is_empty() and _hex_grid.get_remaining_drop_count(coord) > 0
	var noise: int = SpecialTiles.SEARCH_NOISE if is_quiet_search else get_forage_noise(_hex_grid.get_terrain(coord))
	return noise + (ROAD_NOISE_BONUS if noise > 0 and _is_connected_road(coord) else 0)


## 일차 진행에 따른 도주 감쇠/맵 이벤트 스케일링 테이블을 반환한다.
static func get_day_scaling(day: int) -> Dictionary:
	var d: int = maxi(1, day)
	if d >= 4:
		return {
			"day": d,
			"tier": SCALING_TIER_CRISIS,
			"tier_label": "위기",
			"flee_decay_penalty": 1,
			"event_chance_bonus": 0.20,
			"noise_trap_weight_bonus": 30,
		}
	if d >= 2:
		return {
			"day": d,
			"tier": SCALING_TIER_ALERT,
			"tier_label": "경계",
			"flee_decay_penalty": 1,
			"event_chance_bonus": 0.10,
			"noise_trap_weight_bonus": 15,
		}
	return {
		"day": d,
		"tier": SCALING_TIER_CALM,
		"tier_label": "평온",
		"flee_decay_penalty": 0,
		"event_chance_bonus": 0.0,
		"noise_trap_weight_bonus": 0,
	}


func get_current_day_scaling(game_state_override: Node = null) -> Dictionary:
	return get_day_scaling(_resolve_current_day(game_state_override))


## 일차 진행 보정을 반영한 맵 이벤트 발생 확률을 반환한다 (0.0~1.0 클램프).
func get_effective_map_event_chance(
	base_chance: float = DEFAULT_MAP_EVENT_CHANCE,
	day_override: int = -1,
	game_state_override: Node = null
) -> float:
	if base_chance <= 0.0:
		return 0.0
	var current_day: int = day_override if day_override > 0 else _resolve_current_day(game_state_override)
	var scaling: Dictionary = get_day_scaling(current_day)
	var bonus: float = float(scaling.get("event_chance_bonus", 0.0))
	return clampf(base_chance + bonus, 0.0, 1.0)


static func get_event_weights_for_day(day: int) -> Dictionary:
	var scaling: Dictionary = get_day_scaling(day)
	var trap_bonus: int = int(scaling.get("noise_trap_weight_bonus", 0))
	var weights: Dictionary = {}
	for key: Variant in MAP_EVENTS.keys():
		var ev_id: StringName = StringName(key)
		var base_w: int = maxi(0, int((MAP_EVENTS[key] as Dictionary).get("weight", 0)))
		if ev_id == &"noise_trap":
			base_w += trap_bonus
		weights[ev_id] = base_w
	return weights


func _resolve_current_day(game_state_override: Node = null) -> int:
	var state: Node = _resolve_game_state(game_state_override)
	if state != null:
		var day_val: Variant = state.get("day")
		if day_val != null:
			return maxi(1, int(day_val))
	return 1


func get_drop_table(terrain: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FORAGE_TABLE.has(terrain):
		return result
	var drops_variant: Variant = (FORAGE_TABLE[terrain] as Dictionary).get("drops", [])
	if not (drops_variant is Array):
		return result
	for entry: Variant in (drops_variant as Array):
		if entry is Dictionary:
			result.append((entry as Dictionary).duplicate(true))
	return result


# ==============================================================================
# 채집 가능 여부 검사 및 실행
# ==============================================================================
func get_forage_block_reason(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null
) -> StringName:
	if _hex_grid == null:
		return &"missing_hex_grid"
	if not _hex_grid.has_tile(coord):
		return &"out_of_bounds"
	if require_player_on_tile and coord != _hex_grid.player_coord:
		return &"not_on_tile"

	var terrain: StringName = _hex_grid.get_terrain(coord)
	if not is_terrain_forageable(terrain) and (_hex_grid.get_special_type(coord).is_empty() or _hex_grid.get_remaining_drop_count(coord) < 0):
		return &"not_forageable"
	if _hex_grid.has_method("is_tile_depleted") and bool(_hex_grid.call("is_tile_depleted", coord)):
		return &"tile_depleted"

	var ap_cost: int = get_forage_cost(coord)
	if ap_cost < 0:
		return &"not_forageable"

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if not state.has_method("consume_ap") or not state.has_method("add_card"):
		return &"invalid_game_state"
	if not allow_overflow and state.has_method("has_card_capacity"):
		if not bool(state.call("has_card_capacity", 1)):
			return &"inventory_full"
	if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", ap_cost)):
		return &"insufficient_ap"

	return &""


func can_forage_at(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null
) -> bool:
	return get_forage_block_reason(
		coord,
		allow_overflow,
		require_player_on_tile,
		game_state_override
	) == &""


## 타일 방문 횟수에 따른 채집 성공 확률을 반환한다 (최초 방문 1.0, 재방문마다 단조 감소, 최소 0.25).
static func get_forage_success_chance_for_visits(visit_count: int) -> float:
	if visit_count <= 1:
		return 1.0
	return clampf(1.0 - REVISIT_CHANCE_PENALTY_PER_VISIT * float(visit_count - 1), MIN_REVISIT_FORAGE_CHANCE, 1.0)


func get_forage_success_chance(coord: Vector2i) -> float:
	if _hex_grid == null or not _hex_grid.has_tile(coord):
		return 0.0
	if _hex_grid.has_method("is_tile_depleted") and bool(_hex_grid.call("is_tile_depleted", coord)):
		return 0.0
	var visits: int = int(_hex_grid.call("get_visit_count", coord)) if _hex_grid.has_method("get_visit_count") else 1
	return _apply_luck_to_success_chance(get_forage_success_chance_for_visits(visits), _get_scavenge_luck_pct())


## 파생 스탯 '채집 행운'(%)을 조회한다 (스탯·유물·활성 효과 합산).
func _get_scavenge_luck_pct(game_state_override: Node = null) -> int:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or not state.has_method("get_derived_combat_stats"):
		return 0
	return int((state.call("get_derived_combat_stats") as Dictionary).get("scavenge_luck_pct", 0))


## 재방문으로 낮아진 성공률에 채집 행운을 더한다 (최초 방문 100%는 그대로).
static func _apply_luck_to_success_chance(base_chance: float, luck_pct: int) -> float:
	if base_chance >= 1.0:
		return 1.0
	return clampf(base_chance + float(luck_pct) / 100.0, MIN_REVISIT_FORAGE_CHANCE, 1.0)


func forage_current_tile(
	allow_overflow: bool = true,
	game_state_override: Node = null,
	defer_card_add: bool = false
) -> Dictionary:
	if _hex_grid == null:
		forage_rejected.emit(Vector2i.ZERO, &"missing_hex_grid")
		return _make_result(false, &"missing_hex_grid", Vector2i.ZERO, &"", -1, {}, 0)
	return forage_at(_hex_grid.player_coord, allow_overflow, true, game_state_override, defer_card_add)


func forage_at(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null,
	defer_card_add: bool = false
) -> Dictionary:
	var terrain: StringName = _hex_grid.get_terrain(coord) if (_hex_grid != null and _hex_grid.has_tile(coord)) else &""
	var ap_cost: int = get_forage_cost(coord)

	var block_reason: StringName = get_forage_block_reason(
		coord,
		allow_overflow,
		require_player_on_tile,
		game_state_override
	)
	if not block_reason.is_empty():
		if block_reason == &"missing_game_state":
			push_warning("ForagingSystem.forage_at: GameState를 찾을 수 없어 채집을 중단합니다.")
		elif block_reason == &"invalid_game_state":
			push_warning("ForagingSystem.forage_at: GameState에 필수 메서드(consume_ap/add_card)가 없습니다.")
		forage_rejected.emit(coord, block_reason)
		return _make_result(false, block_reason, coord, terrain, ap_cost, {}, 0)

	var state: Node = _resolve_game_state(game_state_override)
	var poi_type: StringName = _hex_grid.get_poi_type(coord) if _hex_grid.has_method("get_poi_type") else &""
	var luck_pct: int = _get_scavenge_luck_pct(state)
	var rolled_card: Dictionary = _roll_drop_card(terrain, poi_type, luck_pct)
	if rolled_card.is_empty():
		forage_rejected.emit(coord, &"empty_drop_table")
		return _make_result(false, &"empty_drop_table", coord, terrain, ap_cost, {}, 0)

	if not bool(state.call("consume_ap", ap_cost)):
		forage_rejected.emit(coord, &"insufficient_ap")
		return _make_result(false, &"insufficient_ap", coord, terrain, ap_cost, {}, 0)

	var current_day: int = _resolve_current_day(state)
	var visit_count: int = int(_hex_grid.call("get_visit_count", coord)) if _hex_grid.has_method("get_visit_count") else 1
	var success_chance: float = _apply_luck_to_success_chance(get_forage_success_chance_for_visits(visit_count), luck_pct)
	var special: StringName = _hex_grid.get_special_type(coord)
	var is_quiet_search: bool = not special.is_empty() and _hex_grid.get_remaining_drop_count(coord) > 0
	var noise_gain: int = get_tile_forage_noise(coord)
	var infection_gain: int = int(POI_FORAGE_INFECTION.get(poi_type, SpecialTiles.SEARCH_INFECTION.get(special, 0)))

	# 재방문 타일 채집 확률 판정 실패 시 AP·소음은 소모되지만 드롭 없음
	if success_chance < 1.0 and _rng.randf() > success_chance:
		var triggered_fail_enc: bool = (
			noise_gain > 0
			and noise_encounter_threshold > 0
			and (accumulated_noise + noise_gain) >= noise_encounter_threshold
		)
		_gain_stat_exp(state, "investigation", StatGrowth.EXP_FORAGE)
		_add_infection(state, infection_gain)
		if noise_gain > 0:
			add_noise(noise_gain, coord)
		var miss_loud_event: Dictionary = {}
		if not triggered_fail_enc and noise_gain > 0:
			miss_loud_event = roll_loud_noise_event(coord, &"forage", terrain, state, -1.0, -1.0, false)
		elif triggered_fail_enc:
			miss_loud_event = last_loud_noise_event.duplicate(true)
		var miss_result: Dictionary = _make_result(false, &"nothing_found", coord, terrain, ap_cost, {}, noise_gain)
		miss_result["encounter_triggered"] = triggered_fail_enc
		miss_result["loud_noise_triggered"] = bool(miss_loud_event.get("triggered", false))
		miss_result["loud_noise_event"] = miss_loud_event
		miss_result["noise_status"] = get_noise_status_summary()
		miss_result["card_deferred"] = false
		miss_result["infection_added"] = infection_gain
		miss_result["day"] = current_day
		miss_result["visit_count"] = visit_count
		miss_result["success_chance"] = success_chance
		miss_result["remaining_drops"] = int(_hex_grid.call("get_remaining_drop_count", coord)) if _hex_grid.has_method("get_remaining_drop_count") else -1
		miss_result["depleted"] = false
		forage_rejected.emit(coord, &"nothing_found")
		return miss_result

	if not defer_card_add:
		if not bool(state.call("add_card", rolled_card, allow_overflow)):
			if ap_cost > 0 and state.has_method("restore_ap"):
				state.call("restore_ap", ap_cost)
			forage_rejected.emit(coord, &"add_card_failed")
			return _make_result(false, &"add_card_failed", coord, terrain, ap_cost, {}, 0)

	# 유물(낡은 등산 배낭): 카드 한도를 넘기지 않는 선에서 한 장 더 담는다
	var extra_card: Dictionary = {}
	var extra_pct: int = int(state.call("get_relic_effect", "forage_extra_pct")) if state.has_method("get_relic_effect") else 0
	if extra_pct > 0 and _rng.randi_range(1, 100) <= extra_pct:
		extra_card = _roll_drop_card(terrain, poi_type, luck_pct)
		if extra_card.is_empty() or not bool(state.call("add_card", extra_card, false)):
			extra_card = {}

	# 특수 타일은 한 번 훑을 때 1~2장이 나온다. 고대 거목은 늘 2장이고 가끔 유물도 준다
	var bonus_cards: Array[Dictionary] = []
	var found_relic: Dictionary = {}
	if is_quiet_search and (special == SpecialTiles.GROVE or _rng.randf() < SpecialTiles.SEARCH_EXTRA_CHANCE):
		var second: Dictionary = _roll_drop_card(terrain, poi_type, luck_pct)
		if defer_card_add or bool(state.call("add_card", second, allow_overflow)):
			bonus_cards.append(second)
	if is_quiet_search and special == SpecialTiles.GROVE and _rng.randf() < SpecialTiles.GROVE_RELIC_CHANCE and state.has_method("grant_relic"):
		found_relic = state.call("grant_relic", SpecialTiles.GROVE_RELIC)
		if found_relic.is_empty():
			found_relic = state.call("try_grant_random_relic", 1.0, _rng)

	_gain_stat_exp(state, "investigation", StatGrowth.EXP_FORAGE)
	_add_infection(state, infection_gain)
	var remaining_drops: int = -1
	var tile_depleted: bool = false
	if _hex_grid.has_method("consume_tile_drop"):
		var drop_state: Variant = _hex_grid.call("consume_tile_drop", coord)
		if drop_state is Dictionary:
			remaining_drops = int((drop_state as Dictionary).get("remaining_drops", -1))
			tile_depleted = bool((drop_state as Dictionary).get("depleted", false))

	var triggered_encounter: bool = (
		noise_gain > 0
		and noise_encounter_threshold > 0
		and (accumulated_noise + noise_gain) >= noise_encounter_threshold
	)
	if noise_gain > 0:
		add_noise(noise_gain, coord)
	var loud_event: Dictionary = {}
	if not triggered_encounter and noise_gain > 0:
		loud_event = roll_loud_noise_event(coord, &"forage", terrain, state, -1.0, -1.0, false)
	elif triggered_encounter:
		loud_event = last_loud_noise_event.duplicate(true)

	forage_succeeded.emit(coord, terrain, rolled_card.duplicate(true), ap_cost, noise_gain)
	var result: Dictionary = _make_result(true, &"", coord, terrain, ap_cost, rolled_card, noise_gain)
	result["encounter_triggered"] = triggered_encounter
	result["loud_noise_triggered"] = bool(loud_event.get("triggered", false))
	result["loud_noise_event"] = loud_event
	result["noise_status"] = get_noise_status_summary()
	result["card_deferred"] = defer_card_add
	result["extra_card"] = extra_card
	result["bonus_cards"] = bonus_cards
	result["added_relic"] = found_relic
	result["lab_coord"] = EndingSystem.roll_lab_clue(state, _hex_grid, terrain, _rng.randf()) if EndingSystem.LAB_CLUE_CHANCE.has(terrain) and state.get("ending_progress") != null else null
	result["infection_added"] = infection_gain
	result["day"] = current_day
	result["visit_count"] = visit_count
	result["success_chance"] = success_chance
	result["remaining_drops"] = remaining_drops
	result["depleted"] = tile_depleted
	return result


# ==============================================================================
# 심층 수색: 건물과 약탈꾼 마을을 타일마다 한 번 샅샅이 뒤진다 (수치는 SpecialTiles)
# ==============================================================================
func get_deep_search_block_reason(coord: Vector2i, game_state_override: Node = null) -> StringName:
	if _hex_grid == null:
		return &"missing_hex_grid"
	if coord != _hex_grid.player_coord:
		return &"not_on_tile"
	if not SpecialTiles.can_deep_search(_hex_grid.get_special_type(coord)):
		return &"not_deep_searchable"
	if bool(_hex_grid.get_special_tile(coord)["deep_searched"]):
		return &"deep_searched"
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	return &"" if bool(state.call("can_consume_ap", SpecialTiles.DEEP_AP)) else &"insufficient_ap"


## 심층 수색 판정: 손재주와 조사 가운데 높은 쪽 + 지렛대나 자물쇠따개
func get_deep_search_check_options(coord: Vector2i, game_state_override: Node = null) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	var stat: String = "finesse" if int(state.call("get_effective_stat", "finesse")) > int(state.call("get_effective_stat", "investigation")) else "investigation"
	return {
		"label": "심층 수색", "stat": stat, "stat_label": EVENT_STAT_LABELS[stat],
		"dc": int(SpecialTiles.TYPES[_hex_grid.get_special_type(coord)]["dc"]), "bonus_items": SpecialTiles.DEEP_BONUS_ITEMS,
	}


## 성공하면 희귀 표에서 4~6장과 유물 기회, 실패하면 평소 표에서 1장. 성공이든 실패든 소리가 나고, 병원·군부대·마을에서는 적이 나타난다.
## defer_card_add면 카드를 가방에 넣지 않고 cards로만 돌려준다.
func deep_search_tile(coord: Vector2i, game_state_override: Node = null, forced_die: int = 0, defer_card_add: bool = false) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	var reason: StringName = get_deep_search_block_reason(coord, state)
	if reason.is_empty() and not bool(state.call("consume_ap", SpecialTiles.DEEP_AP)):
		reason = &"insufficient_ap"
	if not reason.is_empty():
		return {"ok": false, "reason": reason, "coord": coord}
	var type: StringName = _hex_grid.get_special_type(coord)
	var terrain: StringName = _hex_grid.get_terrain(coord)
	_hex_grid.get_special_tile(coord)["deep_searched"] = true
	var options: Dictionary = get_deep_search_check_options(coord, state)
	if forced_die > 0:
		options["forced_die"] = forced_die
	var check: Dictionary = roll_check(&"deep_search", options, state)
	var is_success: bool = bool(check["success"])
	_gain_stat_exp(state, str(options["stat"]), StatGrowth.EXP_CHECK_SUCCESS if is_success else StatGrowth.EXP_CHECK_FAIL)

	var luck_pct: int = _get_scavenge_luck_pct(state)
	var cards: Array[Dictionary] = []
	if is_success:
		var table: Array[Dictionary] = SpecialTiles.build_drop_table(SpecialTiles.DEEP_DROPS[type])
		for i: int in range(_rng.randi_range(SpecialTiles.DEEP_CARDS.x, SpecialTiles.DEEP_CARDS.y)):
			cards.append(_roll_drop_card(terrain, SpecialTiles.to_poi(type), luck_pct, table))
	else:
		cards.append(_roll_drop_card(terrain, SpecialTiles.to_poi(type), luck_pct))
	if not defer_card_add:
		for card: Dictionary in cards:
			state.call("add_card", card, true)
	var relic: Dictionary = {}
	if is_success and state.has_method("try_grant_random_relic"):
		relic = state.call("try_grant_random_relic", SpecialTiles.DEEP_RELIC_PER_TIER * int(_hex_grid.get_special_tile(coord)["loot_tier"]), _rng)

	var infection_gain: int = int(SpecialTiles.SEARCH_INFECTION.get(type, 0))
	_add_infection(state, infection_gain)
	var is_loud: bool = SpecialTiles.DEEP_GUARDS.has(type)
	var noise_gain: int = SpecialTiles.DEEP_LOUD_NOISE if is_loud else SpecialTiles.DEEP_NOISE
	add_noise(noise_gain, coord)
	var spawned: Array[Vector2i] = SpecialTiles.spawn_guards(_hex_grid, coord, _resolve_current_day(state))
	if state.has_method("discover_trait"):
		state.call("discover_trait", "deep:%s" % type)
	_hex_grid.grid_changed.emit()
	return {
		"ok": true, "reason": &"", "coord": coord, "special_type": type, "success": is_success, "check": check,
		"cards": cards, "card_deferred": defer_card_add, "added_relic": relic, "ap_cost": SpecialTiles.DEEP_AP,
		"noise": noise_gain, "infection_added": infection_gain, "spawned": spawned,
	}


func _add_infection(state: Node, amount: int) -> void:
	if amount != 0 and state != null and state.has_method("modify_infection"):
		state.call("modify_infection", amount)


func _gain_stat_exp(state: Node, stat_name: String, amount: int) -> void:
	if state != null and state.has_method("gain_stat_exp"):
		state.call("gain_stat_exp", stat_name, amount)


func get_poi_drop_table(poi_type: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = SpecialTiles.build_drop_table(SpecialTiles.DROPS.get(poi_type, {}))
	if not POI_DROP_TABLES.has(poi_type):
		return result
	for entry: Variant in (POI_DROP_TABLES[poi_type] as Array):
		if entry is Dictionary:
			result.append((entry as Dictionary).duplicate(true))
	return result


func get_drop_table_for_coord(coord: Vector2i) -> Array[Dictionary]:
	if _hex_grid == null or not _hex_grid.has_tile(coord):
		return []
	var poi_type: StringName = _hex_grid.get_poi_type(coord) if _hex_grid.has_method("get_poi_type") else &""
	var poi_table: Array[Dictionary] = get_poi_drop_table(poi_type)
	return poi_table if not poi_table.is_empty() else get_drop_table(_hex_grid.get_terrain(coord))


func _pick_weighted_drop(table: Array[Dictionary], total_weight: int) -> Dictionary:
	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	for entry: Dictionary in table:
		cursor += maxi(0, int(entry.get("weight", 0)))
		if roll <= cursor:
			return entry
	return table[0]


## special_table을 주면 시설과 지형의 표 대신 그 표에서 뽑는다 (심층 수색).
func _roll_drop_card(terrain: StringName, poi_type: StringName = &"", luck_pct: int = 0, special_table: Array[Dictionary] = []) -> Dictionary:
	var table: Array[Dictionary] = special_table.duplicate(true) if not special_table.is_empty() else get_poi_drop_table(poi_type)
	if table.is_empty():
		table = get_drop_table(terrain)
	if table.is_empty():
		return {}

	# 무기와 방어구의 가중치에만 난이도별 비율을 곱한다. 반올림으로 비율이 어긋나지 않게 나머지는 100배로 둔다.
	var state: Node = _resolve_game_state(null)
	var gear_pct: int = int(state.call("get_gear_drop_pct")) if state != null and state.has_method("get_gear_drop_pct") else 100
	for entry: Dictionary in table:
		var is_gear: bool = GameStateScript.infer_equipment_slot({"id": entry["id"]}) in ["weapon", "armor"]
		entry["weight"] = int(entry.get("weight", 0)) * (gear_pct if is_gear else 100)

	var total_weight: int = 0
	for entry: Dictionary in table:
		total_weight += maxi(0, int(entry.get("weight", 0)))
	if total_weight <= 0:
		return {}

	var chosen: Dictionary = _pick_weighted_drop(table, total_weight)
	# 채집 행운: |행운|% 확률로 한 번 더 뽑아 양수면 더 희귀한(가중치 낮은) 쪽, 음수면 더 흔한 쪽을 택한다.
	if luck_pct != 0 and _rng.randi_range(1, 100) <= absi(luck_pct):
		var alt: Dictionary = _pick_weighted_drop(table, total_weight)
		var weight_diff: int = int(alt.get("weight", 0)) - int(chosen.get("weight", 0))
		if weight_diff * signi(luck_pct) < 0:
			chosen = alt

	var card_id: String = str(chosen.get("id", ""))
	var def: Dictionary = get_item_definition(card_id)
	var card: Dictionary = {
		"id": card_id,
		"label": get_item_label(card_id, false),
		"description": get_item_description(card_id),
		"category": String(get_item_category(card_id)),
		"tags": (chosen.get("tags", _get_event_card_tags(card_id)) as Array).duplicate(),
		"source_terrain": String(terrain),
	}
	var name_key: String = get_item_name_key(card_id)
	var desc_key: String = get_item_desc_key(card_id)
	if not name_key.is_empty():
		card["name_key"] = name_key
	if not desc_key.is_empty():
		card["desc_key"] = desc_key
	if poi_type != &"":
		card["source_poi"] = String(poi_type)
	var card_path: String = get_item_card_path(card_id)
	if not card_path.is_empty():
		card["card_path"] = card_path
		card["icon_path"] = card_path
	if chosen.has("durability"):
		card["durability"] = maxi(0, int(chosen.get("durability", 0)))
	elif def.has("durability"):
		card["durability"] = maxi(0, int(def.get("durability", 0)))
	if def.has("max_charges"):
		var max_ch: int = maxi(1, int(def.get("max_charges", 1)))
		card["charges"] = max_ch
		card["max_charges"] = max_ch
	var effect_meta: Dictionary = get_item_effect_by_id(card_id)
	if not effect_meta.is_empty():
		card["effect"] = effect_meta
	return card


func _make_result(
	ok: bool,
	reason: StringName,
	coord: Vector2i,
	terrain: StringName,
	ap_cost: int,
	card: Dictionary,
	noise_added: int
) -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
		"coord": coord,
		"terrain": terrain,
		"ap_cost": ap_cost,
		"card": card.duplicate(true),
		"noise_added": noise_added,
		"total_noise": accumulated_noise,
		"noise_threshold": noise_encounter_threshold,
		"encounter_triggered": false,
	}


# ==============================================================================
# 소음 이벤트 트리거 및 레거시 누적 소음 호환 (v0.3.5 이벤트 기반 전환)
# ==============================================================================
func get_accumulated_noise() -> int:
	return accumulated_noise


## 소음 인카운터 임계치를 설정한다. 0 이하를 전달하면 인카운터/큰 소음 이벤트 트리거를 비활성화(0)한다.
func set_noise_encounter_threshold(threshold: int) -> void:
	noise_encounter_threshold = maxi(0, threshold)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


func set_loud_noise_events_enabled(enabled: bool) -> void:
	loud_noise_events_enabled = enabled
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


func is_noise_threshold_reached() -> bool:
	return noise_encounter_threshold > 0 and accumulated_noise >= noise_encounter_threshold


func is_noise_at_or_above(threshold: int) -> bool:
	return threshold > 0 and accumulated_noise >= threshold


## 행동·지형·일차·민첩 보정을 반영한 큰 소음 이벤트 발생 확률을 계산한다.
## 소음 이벤트 비활성화 또는 임계치 0 이하 방어 시 0.0을 반환한다.
func get_loud_noise_chance(
	action_type: StringName = &"forage",
	terrain: StringName = &"",
	day_override: int = -1,
	game_state_override: Node = null
) -> float:
	if not loud_noise_events_enabled or noise_encounter_threshold <= 0:
		return 0.0
	var base: float = float(ACTION_LOUD_NOISE_BASE_CHANCE.get(action_type, ACTION_LOUD_NOISE_BASE_CHANCE[&"default"]))
	var terrain_bonus: float = float(TERRAIN_LOUD_NOISE_BONUS.get(terrain, 0.0))
	var current_day: int = day_override if day_override > 0 else _resolve_current_day(game_state_override)
	var scaling: Dictionary = get_day_scaling(current_day)
	var tier: StringName = StringName(scaling.get("tier", SCALING_TIER_CALM))
	var tier_steps: int = 2 if tier == SCALING_TIER_CRISIS else (1 if tier == SCALING_TIER_ALERT else 0)
	var day_bonus: float = float(tier_steps) * LOUD_NOISE_DAY_BONUS_PER_TIER
	var agi_offset: int = _get_agility_noise_decay_bonus(game_state_override)
	var agi_suppress: float = float(agi_offset) * LOUD_NOISE_AGILITY_SUPPRESS_PER_POINT
	return clampf((base + terrain_bonus + day_bonus - agi_suppress) * _get_threat_multiplier(game_state_override), MIN_LOUD_NOISE_CHANCE, MAX_LOUD_NOISE_CHANCE)


func _pick_loud_noise_listener(forced_listener_id: StringName = &"") -> Dictionary:
	if not forced_listener_id.is_empty():
		for entry: Dictionary in LOUD_NOISE_LISTENERS:
			if StringName(entry.get("id", &"")) == forced_listener_id:
				return entry.duplicate(true)
	var total_weight: int = 0
	for entry: Dictionary in LOUD_NOISE_LISTENERS:
		total_weight += maxi(0, int(entry.get("weight", 0)))
	if total_weight <= 0:
		return {"id": &"zombie", "label": "좀비", "weight": 1}
	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	for entry: Dictionary in LOUD_NOISE_LISTENERS:
		cursor += maxi(0, int(entry.get("weight", 0)))
		if roll <= cursor:
			return entry.duplicate(true)
	return (LOUD_NOISE_LISTENERS[0] as Dictionary).duplicate(true)


## 확률적 큰 소음 이벤트를 판정하고 발생 시 loud_noise_triggered(및 필요 시 encounter_triggered)를 발행한다.
func roll_loud_noise_event(
	coord: Vector2i,
	action_type: StringName = &"forage",
	terrain_override: StringName = &"",
	game_state_override: Node = null,
	forced_chance: float = -1.0,
	forced_roll: float = -1.0,
	emit_encounter: bool = true,
	forced_listener_id: StringName = &""
) -> Dictionary:
	var terrain: StringName = terrain_override
	if terrain.is_empty() and _hex_grid != null and _hex_grid.has_tile(coord):
		terrain = _hex_grid.get_terrain(coord)
	var current_day: int = _resolve_current_day(game_state_override)
	var effective_chance: float = clampf(forced_chance, 0.0, 1.0) if forced_chance >= 0.0 else get_loud_noise_chance(action_type, terrain, current_day, game_state_override)
	if not loud_noise_events_enabled or noise_encounter_threshold <= 0 or effective_chance <= 0.0:
		return {
			"triggered": false,
			"disabled": true,
			"chance": 0.0,
			"roll": 1.0,
			"action": action_type,
			"terrain": terrain,
			"coord": coord,
			"day": current_day,
			"level": noise_status_level,
			"message": "",
		}

	var roll_val: float = clampf(forced_roll, 0.0, 1.0) if forced_roll >= 0.0 else _rng.randf()
	if roll_val >= effective_chance:
		if action_type != &"move" and noise_status_level == NOISE_STATE_QUIET and accumulated_noise > 0:
			noise_status_level = NOISE_STATE_CAUTION
			noise_changed.emit(accumulated_noise, noise_encounter_threshold)
		return {
			"triggered": false,
			"disabled": false,
			"chance": effective_chance,
			"roll": roll_val,
			"action": action_type,
			"terrain": terrain,
			"coord": coord,
			"day": current_day,
			"level": noise_status_level,
			"message": "",
		}

	var listener: Dictionary = _pick_loud_noise_listener(forced_listener_id)
	var listener_id: StringName = StringName(listener.get("id", &"zombie"))
	var listener_label: String = str(listener.get("label", "좀비"))
	var message: String = "큰 소음 발생! %s가 들었습니다" % listener_label
	var event_info: Dictionary = {
		"triggered": true,
		"disabled": false,
		"chance": effective_chance,
		"roll": roll_val,
		"action": action_type,
		"terrain": terrain,
		"coord": coord,
		"day": current_day,
		"listener_id": listener_id,
		"listener_label": listener_label,
		"level": NOISE_STATE_LOUD,
		"message": message,
		"triggers_encounter": emit_encounter,
	}
	noise_status_level = NOISE_STATE_LOUD
	last_loud_noise_event = event_info.duplicate(true)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)
	loud_noise_triggered.emit(event_info.duplicate(true))
	if emit_encounter and noise_encounter_threshold > 0:
		encounter_triggered.emit(coord, accumulated_noise, noise_encounter_threshold)
	return event_info


## HUD 표기용 이벤트 기반 소음 상태 요약을 반환한다 (수치형 X/6 대신 상태·최근 큰 소음 알림 제공).
func get_noise_status_summary() -> Dictionary:
	if not loud_noise_events_enabled or noise_encounter_threshold <= 0:
		return {
			"level": NOISE_STATE_QUIET,
			"short_label": "소음: 조용함 (해제)",
			"message": "소음 이벤트 비활성화",
			"listener_label": "",
			"last_event": {},
		}
	var effective_level: StringName = noise_status_level
	if is_noise_threshold_reached():
		effective_level = NOISE_STATE_LOUD
	elif effective_level == NOISE_STATE_QUIET and accumulated_noise > 0:
		effective_level = NOISE_STATE_CAUTION

	if effective_level == NOISE_STATE_LOUD:
		var ev: Dictionary = last_loud_noise_event.duplicate(true)
		var listener_label: String = str(ev.get("listener_label", "좀비·주변 생존자"))
		var msg: String = str(ev.get("message", "큰 소음 발생! %s가 들었습니다" % listener_label))
		return {
			"level": NOISE_STATE_LOUD,
			"short_label": msg,
			"message": msg,
			"listener_label": listener_label,
			"last_event": ev,
		}
	if effective_level == NOISE_STATE_CAUTION:
		return {
			"level": NOISE_STATE_CAUTION,
			"short_label": "소음: 주의",
			"message": "주변에 작은 소음이 퍼져 있습니다.",
			"listener_label": "",
			"last_event": last_loud_noise_event.duplicate(true),
		}
	return {
		"level": NOISE_STATE_QUIET,
		"short_label": "소음: 조용함",
		"message": "주변이 조용합니다.",
		"listener_label": "",
		"last_event": {},
	}


func export_noise_state() -> Dictionary:
	return {
		"accumulated_noise": accumulated_noise,
		"noise_encounter_threshold": noise_encounter_threshold,
		"loud_noise_events_enabled": loud_noise_events_enabled,
		"noise_status_level": String(noise_status_level),
		"last_loud_noise_event": last_loud_noise_event.duplicate(true),
	}


func import_noise_state(data: Dictionary) -> void:
	if data.has("noise_encounter_threshold"):
		noise_encounter_threshold = maxi(0, int(data.get("noise_encounter_threshold", NOISE_ENCOUNTER_THRESHOLD)))
	if data.has("loud_noise_events_enabled"):
		loud_noise_events_enabled = bool(data.get("loud_noise_events_enabled", true))
	else:
		loud_noise_events_enabled = true
	if data.has("accumulated_noise"):
		accumulated_noise = maxi(0, int(data.get("accumulated_noise", 0)))
	else:
		accumulated_noise = 0

	var raw_level: String = str(data.get("noise_status_level", "")).strip_edges().to_lower()
	match raw_level:
		"loud":
			noise_status_level = NOISE_STATE_LOUD
		"caution":
			noise_status_level = NOISE_STATE_CAUTION
		"quiet":
			noise_status_level = NOISE_STATE_QUIET
		_:
			# 구버전 세이브 폴백: accumulated_noise만 있는 경우 이벤트 상태로 안전 변환
			if is_noise_threshold_reached():
				noise_status_level = NOISE_STATE_LOUD
			elif accumulated_noise > 0:
				noise_status_level = NOISE_STATE_CAUTION
			else:
				noise_status_level = NOISE_STATE_QUIET

	var raw_ev: Variant = data.get("last_loud_noise_event", {})
	if raw_ev is Dictionary and not (raw_ev as Dictionary).is_empty():
		last_loud_noise_event = (raw_ev as Dictionary).duplicate(true)
	else:
		last_loud_noise_event.clear()

	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


func _is_connected_road(coord: Vector2i) -> bool:
	return _hex_grid != null and bool(_hex_grid.get_road_info(coord).get("connected", false))


## 직전 이동이 0AP 도로 보너스였다면 노출 소음을 더한다. 더해진 양을 반환한다.
func apply_road_move_noise() -> int:
	if _hex_grid == null or not _hex_grid.last_move_used_road_bonus:
		return 0
	add_noise(ROAD_NOISE_BONUS, _hex_grid.player_coord)
	return ROAD_NOISE_BONUS


func add_noise(delta: int, source_coord: Vector2i = Vector2i.ZERO) -> int:
	if delta <= 0:
		return accumulated_noise
	accumulated_noise += delta
	var reached: bool = is_noise_threshold_reached()
	if reached:
		noise_status_level = NOISE_STATE_LOUD
		if last_loud_noise_event.is_empty():
			var listener: Dictionary = _pick_loud_noise_listener()
			var listener_label: String = str(listener.get("label", "좀비·주변 생존자"))
			last_loud_noise_event = {
				"triggered": true,
				"action": &"noise_threshold",
				"coord": source_coord,
				"listener_id": StringName(listener.get("id", &"zombie")),
				"listener_label": listener_label,
				"level": NOISE_STATE_LOUD,
				"message": "큰 소음 발생! %s가 들었습니다" % listener_label,
				"triggers_encounter": true,
			}
	elif noise_status_level == NOISE_STATE_QUIET and noise_encounter_threshold > 0:
		noise_status_level = NOISE_STATE_CAUTION
	noise_accumulated.emit(delta, accumulated_noise, source_coord)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)
	if reached:
		loud_noise_triggered.emit(last_loud_noise_event.duplicate(true))
		encounter_triggered.emit(source_coord, accumulated_noise, noise_encounter_threshold)
	return accumulated_noise


func _get_threat_multiplier(game_state_override: Node = null) -> float:
	var state: Node = _resolve_game_state(game_state_override)
	return float(state.call("get_threat_multiplier")) if state != null and state.has_method("get_threat_multiplier") else 1.0


## V2-11: 난이도별 소음 임계치(기준 6)를 맞춘다. 0(소음 조우 끔)은 유지한다.
func sync_noise_threshold_to_difficulty(game_state_override: Node = null) -> void:
	var state: Node = _resolve_game_state(game_state_override)
	if noise_encounter_threshold > 0 and state != null and state.has_method("get_scaled_noise_threshold"):
		set_noise_encounter_threshold(int(state.call("get_scaled_noise_threshold", NOISE_ENCOUNTER_THRESHOLD)))


func get_noise_event_chance(game_state_override: Node = null) -> float:
	var tier: StringName = StringName(get_current_day_scaling(game_state_override).get("tier", SCALING_TIER_CALM))
	var excess: int = maxi(0, accumulated_noise - noise_encounter_threshold)
	return clampf(float(NOISE_EVENT_CHANCE_BY_TIER.get(tier, NOISE_EVENT_CHANCE_MIN)) + 0.02 * float(excess), NOISE_EVENT_CHANCE_MIN, NOISE_EVENT_CHANCE_MAX) * _get_threat_multiplier(game_state_override)


## 임계치에 도달한 상태에서 소음 이벤트가 발동하는지 판정한다. 실패하면 소음은 그대로 남아 다음 소음 때 다시 판정한다.
func roll_noise_event(game_state_override: Node = null, forced_roll: float = -1.0) -> bool:
	if not is_noise_threshold_reached():
		return false
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	return roll < get_noise_event_chance(game_state_override)


func get_noise_hide_chance(coord: Vector2i) -> float:
	var chance: float = NOISE_EVENT_HIDE_CHANCE
	if _hex_grid != null and _hex_grid.has_tile(coord):
		if _hex_grid.is_cover_tile(coord):
			chance += NOISE_EVENT_HIDE_COVER_BONUS
		elif _hex_grid.get_terrain(coord) == HexGrid.TERRAIN_FARMLAND:
			chance -= NOISE_EVENT_HIDE_FARMLAND_PENALTY
	return clampf(chance, 0.05, 0.95)


## 맵 이벤트와 같은 형식의 선택지를 만든다 (safe = 숨기, risky = 방어 태세).
func build_noise_event_offer(coord: Vector2i) -> Dictionary:
	return {
		"triggered": true,
		"reason": &"",
		"source": &"noise",
		"coord": coord,
		"event_id": NOISE_EVENT_ID,
		"title": "큰 소음 감지",
		"description": "가까이서 나뭇가지가 부러집니다. 무언가가 소리를 듣고 다가옵니다.",
		"threat": &"high",
		"art_path": "res://assets/events/event_noise.png",
		"choices": {
			EVENT_CHOICE_SAFE: {
				"label": "불 끄고 숨기",
				"tag": "회피",
				"hint": "%d%% 회피 · 정신력-%d · 실패 시 전투" % [roundi(get_noise_hide_chance(coord) * 100.0), NOISE_EVENT_HIDE_STRESS],
				"chance": get_noise_hide_chance(coord),
				"outcomes": [
					{"kind": &"success", "text": "적을 따돌림 · 정신력-%d" % NOISE_EVENT_HIDE_STRESS},
					{"kind": &"fail", "text": "전투 · 정신력-%d" % NOISE_EVENT_HIDE_STRESS},
				],
			},
			EVENT_CHOICE_RISKY: {
				"label": "방어 태세·대기",
				"tag": "대비",
				"hint": "%d%% 전투(적 체력 -%d%%) · 아니면 적이 1칸 접근 · 정신력-%d" % [roundi(NOISE_EVENT_DEFEND_COMBAT_CHANCE * 100.0), roundi((1.0 - NOISE_EVENT_DEFEND_ENEMY_HP_RATIO) * 100.0), NOISE_EVENT_DEFEND_STRESS],
				"chance": 1.0 - NOISE_EVENT_DEFEND_COMBAT_CHANCE,
				"outcomes": [
					{"kind": &"success", "text": "적이 1칸 접근 · 정신력-%d" % NOISE_EVENT_DEFEND_STRESS},
					{"kind": &"fail", "text": "전투(적 체력 -%d%%) · 정신력-%d" % [roundi((1.0 - NOISE_EVENT_DEFEND_ENEMY_HP_RATIO) * 100.0), NOISE_EVENT_DEFEND_STRESS]},
				],
			},
		},
	}


## 소음 이벤트가 발동한 순간 주변에 접근할 적을 배치한다 (맵이 없거나 자리가 없으면 빈 Dictionary).
func spawn_noise_approacher(source: Vector2i, spawn_seq: int = 0, game_state_override: Node = null, allow_new: bool = true) -> Dictionary:
	if _hex_grid == null or not _hex_grid.has_tile(source):
		return {}
	return _hex_grid.spawn_noise_approacher(source, _resolve_current_day(game_state_override), accumulated_noise, spawn_seq, allow_new)


func get_move_spawn_chance(coord: Vector2i, game_state_override: Node = null) -> float:
	var state: Node = _resolve_game_state(game_state_override)
	var chance: float = float(state.call("get_balance", "move_spawn_pct")) / 100.0 if state != null and state.has_method("get_balance") else MOVE_SPAWN_BASE_CHANCE
	if _hex_grid != null and _hex_grid.is_road_tile(coord):
		chance += MOVE_SPAWN_ROAD_BONUS
	if noise_encounter_threshold > 0 and accumulated_noise * 2 >= noise_encounter_threshold:
		chance += MOVE_SPAWN_NOISE_BONUS
	return chance * (float(state.call("get_threat_multiplier")) if state != null and state.has_method("get_threat_multiplier") else 1.0)


## 아무 일도 없던 이동 끝에 시야 밖 적 1체가 나타날지 굴린다. 하루 최대 1체, 1일차에는 없다.
## 날짜·위치·남은 AP로 정해지는 난수라 저장·로드로 다시 굴려도 결과가 같다.
func try_move_spawn(coord: Vector2i, game_state_override: Node = null, forced_roll: float = -1.0) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if _hex_grid == null or state == null or state.get("move_spawn_day") == null:
		return {}
	var day: int = _resolve_current_day(game_state_override)
	if day < MOVE_SPAWN_FIRST_DAY or int(state.get("move_spawn_day")) == day:
		return {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([_hex_grid.map_seed, day, coord.x, coord.y, int(state.get("current_ap")), "move_spawn"])
	var roll: float = forced_roll if forced_roll >= 0.0 else rng.randf()
	if roll >= get_move_spawn_chance(coord, game_state_override):
		return {}
	var spawned: Dictionary = _hex_grid.spawn_hidden_enemy(day, accumulated_noise, rng)
	if not spawned.is_empty():
		state.set("move_spawn_day", day)
	return spawned


## 위험 선택지를 골랐을 때 적이 다가올 확률. 실패하면 바로 전투하는 판정형 이벤트와 위협 low 이벤트는 0이다.
static func get_event_approach_chance(event_id: StringName, choice: StringName) -> float:
	if normalize_event_choice(choice) != EVENT_CHOICE_RISKY or not MAP_EVENTS.has(event_id):
		return 0.0
	var threat: StringName = get_map_event_threat(event_id)
	if threat == &"low" or get_event_check_fail(event_id).has("enemy"):
		return 0.0
	return EVENT_APPROACH_HIGH_CHANCE if threat == &"high" or event_id == &"signal_flare" else EVENT_APPROACH_CHANCE


func roll_event_approach(event_id: StringName, choice: StringName, coord: Vector2i, spawn_seq: int = 0, game_state_override: Node = null, forced_roll: float = -1.0, chance_mult: float = 1.0) -> Dictionary:
	var chance: float = get_event_approach_chance(event_id, choice) * chance_mult
	if chance <= 0.0 or _hex_grid == null:
		return {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([_hex_grid.map_seed, coord.x, coord.y, String(event_id), "event_approach"])
	var roll: float = forced_roll if forced_roll >= 0.0 else rng.randf()
	return spawn_noise_approacher(coord, spawn_seq, game_state_override) if roll < chance else {}


## 소음 이벤트 선택 결과. 소음은 0으로 지우지 않고 35~50%만 줄인다.
func resolve_noise_event(choice: StringName, coord: Vector2i, game_state_override: Node = null, forced_roll: float = -1.0) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "event_id": NOISE_EVENT_ID}
	var is_defend: bool = normalize_event_choice(choice) == EVENT_CHOICE_RISKY
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	var combat: bool = roll < NOISE_EVENT_DEFEND_COMBAT_CHANCE if is_defend else roll >= get_noise_hide_chance(coord)
	var stress_delta: int = NOISE_EVENT_DEFEND_STRESS if is_defend else NOISE_EVENT_HIDE_STRESS
	if state.has_method("apply_vital_deltas"):
		state.call("apply_vital_deltas", 0, stress_delta, 0, 0)
	var noise_before: int = accumulated_noise
	var decay_ratio: float = NOISE_EVENT_DECAY_MIN if is_defend or combat else NOISE_EVENT_DECAY_MAX
	if noise_before > 0:
		decay_noise(maxi(1, roundi(float(noise_before) * decay_ratio)))
	var offer: Dictionary = build_noise_event_offer(coord)
	var choice_key: StringName = EVENT_CHOICE_RISKY if is_defend else EVENT_CHOICE_SAFE
	return {
		"triggered": true,
		"ok": true,
		"reason": &"",
		"source": &"noise",
		"coord": coord,
		"event_id": NOISE_EVENT_ID,
		"choice": choice_key,
		"choice_label": offer["choices"][choice_key]["label"],
		"title": offer["title"],
		"added_cards": [],
		"noise_delta": accumulated_noise - noise_before,
		"vital_deltas": {"hp": 0, "stress": stress_delta, "hunger": 0, "thirst": 0, "infection": 0},
		"combat_triggered": combat,
		"approach_steps": 1 if is_defend and not combat else 0, # 전투면 같은 칸까지 들어오고, 숨기에 성공하면 제자리에 머문다
		"enemy_hp_ratio": NOISE_EVENT_DEFEND_ENEMY_HP_RATIO if is_defend else 1.0,
	}


func decay_noise(amount: int) -> int:
	if amount <= 0 or (accumulated_noise <= 0 and noise_status_level == NOISE_STATE_QUIET):
		return accumulated_noise
	accumulated_noise = maxi(0, accumulated_noise - amount)
	if accumulated_noise <= 0:
		noise_status_level = NOISE_STATE_QUIET
		last_loud_noise_event.clear()
	elif noise_status_level == NOISE_STATE_LOUD and not is_noise_threshold_reached():
		noise_status_level = NOISE_STATE_CAUTION
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)
	return accumulated_noise


func reset_noise() -> void:
	var had_state: bool = (
		accumulated_noise != 0
		or noise_status_level != NOISE_STATE_QUIET
		or not last_loud_noise_event.is_empty()
	)
	if not had_state:
		return
	var previous: int = accumulated_noise
	accumulated_noise = 0
	noise_status_level = NOISE_STATE_QUIET
	last_loud_noise_event.clear()
	noise_reset.emit(previous)
	noise_changed.emit(accumulated_noise, noise_encounter_threshold)


## 전투 종료 결과에 따라 누적 소음을 정리한다 (승리/패배 시 0 리셋, 도주 시 임계치 절반 + 민첩 보정 - 일차 페널티 감쇠).
func resolve_noise_after_combat(
	outcome: StringName,
	game_state_override: Node = null,
	day_override: int = -1
) -> int:
	if outcome == &"fled":
		var half_threshold: int = noise_encounter_threshold >> 1
		var base_decay: int = maxi(FLEE_NOISE_DECAY_MIN, half_threshold) if noise_encounter_threshold > 0 else 1
		var agility_bonus: int = _get_agility_noise_decay_bonus(game_state_override)
		var current_day: int = day_override if day_override > 0 else _resolve_current_day(game_state_override)
		var day_penalty: int = int(get_day_scaling(current_day).get("flee_decay_penalty", 0))
		var decay_amount: int = maxi(1, base_decay + agility_bonus - day_penalty)
		return decay_noise(decay_amount)
	reset_noise()
	return accumulated_noise


func _get_agility_noise_decay_bonus(game_state_override: Node = null) -> int:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return 0
	if state.has_method("get_stat_offset_from_default"):
		var offset: int = int(state.call("get_stat_offset_from_default", "agility"))
		return clampi(offset, -1, 2)
	return 0


## GDD [STAT-03] 독립 판정 헬퍼 (문 강제 개방 / 장치 해제 등).
## (주사위 + 스탯 + 무기/도구 + 관련 아이템 보정) 합산과 구성 요소 분해 내역을 반환한다.
func roll_check(
	check_type: StringName,
	options: Dictionary = {},
	game_state_override: Node = null
) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	var combat_script: Variant = load("res://scripts/core/dice_combat.gd")
	if combat_script != null:
		var temp_combat: Variant = combat_script.new({}, {}, state, -1)
		if temp_combat != null and temp_combat.has_method("roll_check"):
			var opts: Dictionary = options.duplicate(true)
			if not opts.has("forced_die"):
				opts["forced_die"] = _rng.randi_range(1, 6)
			return temp_combat.call("roll_check", check_type, opts, state) as Dictionary
	return {"ok": false, "reason": &"missing_dice_combat", "check_type": check_type}


# ==============================================================================
# 외부 아이템 데이터 테이블(res://data/items.json) 로딩·카테고리·효과 조회 및 사용
# ==============================================================================
static func _normalize_item_category(raw_cat: Variant) -> StringName:
	var cat: StringName = StringName(str(raw_cat).strip_edges().to_lower())
	if ITEM_CATEGORIES.has(cat):
		return cat
	return ITEM_CATEGORY_GENERAL


static func _build_fallback_items_table() -> Dictionary:
	var table: Dictionary = {}
	for key: Variant in ITEM_EFFECTS.keys():
		var cid: String = str(key)
		var src: Dictionary = (ITEM_EFFECTS[key] as Dictionary).duplicate(true)
		src["id"] = cid
		src["category"] = _normalize_item_category(src.get("category", ITEM_CATEGORY_GENERAL))
		src["card_path"] = str(src.get("card_path", "")).strip_edges()
		src["icon_path"] = str(src.get("icon_path", "")).strip_edges()
		var upper_cid: String = cid.to_upper()
		if str(src.get("name_key", "")).strip_edges().is_empty():
			src["name_key"] = "ITEM_%s_NAME" % upper_cid
		if str(src.get("desc_key", "")).strip_edges().is_empty():
			src["desc_key"] = "ITEM_%s_DESC" % upper_cid
		if src.has("kind"):
			src["kind"] = StringName(str(src["kind"]))
		table[cid] = src
	return table


static func load_items_table(path: String = ITEMS_DATA_PATH, force_reload: bool = false) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = ITEMS_DATA_PATH
	if _items_table_loaded and not force_reload and _items_loaded_path == target_path:
		return _items_table_cache

	_items_loaded_path = target_path
	_items_table_loaded = true
	_items_loaded_from_file = false

	if FileAccess.file_exists(target_path):
		var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
		if file != null:
			var raw_text: String = file.get_as_text()
			file.close()
			var parsed: Variant = JSON.parse_string(raw_text)
			if parsed is Dictionary:
				var parsed_dict: Dictionary = parsed as Dictionary
				var items_src: Variant = parsed_dict.get("items", parsed_dict)
				if items_src is Dictionary and not (items_src as Dictionary).is_empty():
					var loaded: Dictionary = {}
					for key: Variant in (items_src as Dictionary).keys():
						var cid: String = str(key).strip_edges().to_lower()
						var entry_v: Variant = (items_src as Dictionary)[key]
						if cid.is_empty() or not (entry_v is Dictionary):
							continue
						var entry: Dictionary = (entry_v as Dictionary).duplicate(true)
						entry["id"] = cid
						entry["category"] = _normalize_item_category(entry.get("category", ITEM_CATEGORY_GENERAL))
						entry["card_path"] = str(entry.get("card_path", "")).strip_edges()
						entry["icon_path"] = str(entry.get("icon_path", "")).strip_edges()
						entry["name_key"] = str(entry.get("name_key", "")).strip_edges()
						entry["desc_key"] = str(entry.get("desc_key", "")).strip_edges()
						if entry.has("kind"):
							entry["kind"] = StringName(str(entry["kind"]).strip_edges().to_lower())
						loaded[cid] = entry
					if not loaded.is_empty():
						_items_table_cache = loaded
						_items_loaded_from_file = true
						return _items_table_cache

	_items_table_cache = _build_fallback_items_table()
	return _items_table_cache


static func is_items_table_loaded_from_file() -> bool:
	if not _items_table_loaded:
		load_items_table()
	return _items_loaded_from_file


static func get_item_definition(card_id: String) -> Dictionary:
	var normalized: String = card_id.strip_edges().to_lower()
	if normalized.is_empty():
		return {}
	var table: Dictionary = load_items_table()
	if table.has(normalized):
		return (table[normalized] as Dictionary).duplicate(true)
	for base_key: Variant in table.keys():
		var key_str: String = str(base_key)
		if normalized.begins_with(key_str + "_"):
			return (table[key_str] as Dictionary).duplicate(true)
	return {}


static func get_item_category(card_or_id: Variant) -> StringName:
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		if card_dict.has("category"):
			var explicit: StringName = StringName(str(card_dict.get("category", "")).strip_edges().to_lower())
			if ITEM_CATEGORIES.has(explicit):
				return explicit
		var cid: String = str(card_dict.get("id", ""))
		var def: Dictionary = get_item_definition(cid)
		if not def.is_empty():
			return _normalize_item_category(def.get("category", ITEM_CATEGORY_GENERAL))
		var eff_v: Variant = card_dict.get("effect", null)
		if eff_v is Dictionary:
			var eff_kind: StringName = StringName(str((eff_v as Dictionary).get("kind", "")).to_lower())
			if eff_kind == &"medicine":
				return ITEM_CATEGORY_MEDICINE
			if eff_kind == &"consumable" or eff_kind == &"luxury":
				return ITEM_CATEGORY_FOOD
		var tags_v: Variant = card_dict.get("tags", [])
		if tags_v is Array:
			var tags_arr: Array = tags_v as Array
			if tags_arr.has("의약품"):
				return ITEM_CATEGORY_MEDICINE
			if tags_arr.has("식량") or tags_arr.has("수분"):
				return ITEM_CATEGORY_FOOD
			if tags_arr.has("무기") or tags_arr.has("장비"):
				return ITEM_CATEGORY_EQUIPMENT
			if tags_arr.has("도구") or tags_arr.has("시설"):
				return ITEM_CATEGORY_TOOL
		return ITEM_CATEGORY_GENERAL

	var def_by_id: Dictionary = get_item_definition(str(card_or_id))
	if not def_by_id.is_empty():
		return _normalize_item_category(def_by_id.get("category", ITEM_CATEGORY_GENERAL))
	return ITEM_CATEGORY_GENERAL


static func get_item_label(card_or_id: Variant, include_charges: bool = true) -> String:
	var base_label: String = ""
	var raw_id: String = ""
	var charges: int = -1
	var max_charges: int = -1
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		raw_id = str(card_dict.get("id", "")).strip_edges()
		base_label = str(card_dict.get("korean_name", "")).strip_edges()
		if base_label.is_empty():
			base_label = str(card_dict.get("label", "")).strip_edges()
		if base_label.is_empty():
			var eff_v: Variant = card_dict.get("effect", null)
			if eff_v is Dictionary:
				base_label = str((eff_v as Dictionary).get("label", "")).strip_edges()
		if card_dict.has("charges"):
			charges = maxi(0, int(card_dict.get("charges", 0)))
			max_charges = maxi(charges, int(card_dict.get("max_charges", charges)))
	else:
		raw_id = str(card_or_id).strip_edges()

	if base_label.is_empty() and not raw_id.is_empty():
		var def: Dictionary = get_item_definition(raw_id)
		if not def.is_empty():
			base_label = str(def.get("korean_name", "")).strip_edges()
			if base_label.is_empty():
				base_label = str(def.get("label", "")).strip_edges()
	if base_label.is_empty():
		base_label = raw_id if not raw_id.is_empty() else "알 수 없는 아이템"

	if include_charges and charges >= 0 and max_charges > 0:
		return "%s (%d/%d)" % [base_label, charges, max_charges]
	return base_label


static func get_item_description(card_or_id: Variant) -> String:
	var desc: String = ""
	var raw_id: String = ""
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		desc = str(card_dict.get("description", "")).strip_edges()
		raw_id = str(card_dict.get("id", "")).strip_edges()
	else:
		raw_id = str(card_or_id).strip_edges()
	if desc.is_empty() and not raw_id.is_empty():
		var def: Dictionary = get_item_definition(raw_id)
		if not def.is_empty():
			desc = str(def.get("description", "")).strip_edges()
	if not desc.is_empty():
		return desc
	if card_or_id is Dictionary:
		var eff: Dictionary = get_card_effect(card_or_id as Dictionary)
		if not eff.is_empty() and eff.get("delta", null) is Dictionary:
			var d: Dictionary = eff["delta"] as Dictionary
			var parts: PackedStringArray = PackedStringArray()
			if int(d.get("hp", 0)) != 0:
				parts.append("체력 %+d" % int(d.get("hp", 0)))
			if int(d.get("hunger", 0)) != 0:
				parts.append("허기 %+d" % int(d.get("hunger", 0)))
			if int(d.get("thirst", 0)) != 0:
				parts.append("갈증 %+d" % int(d.get("thirst", 0)))
			if int(d.get("stress", 0)) != 0:
				parts.append("정신력 %+d" % GameStateScript.to_sanity_delta(int(d.get("stress", 0))))
			if not parts.is_empty():
				return ", ".join(parts)
		if (card_or_id as Dictionary).has("durability"):
			return "내구도 %d 장비/도구" % int((card_or_id as Dictionary).get("durability", 0))
	return "생존 및 조합에 활용하는 아이템입니다."


static func get_item_name_key(card_or_id: Variant) -> String:
	var explicit: String = ""
	var raw_id: String = ""
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		explicit = str(card_dict.get("name_key", "")).strip_edges()
		raw_id = str(card_dict.get("id", "")).strip_edges()
	else:
		raw_id = str(card_or_id).strip_edges()
	if not explicit.is_empty():
		return explicit
	if not raw_id.is_empty():
		var def: Dictionary = get_item_definition(raw_id)
		if not def.is_empty():
			return str(def.get("name_key", "")).strip_edges()
	return ""


static func get_item_desc_key(card_or_id: Variant) -> String:
	var explicit: String = ""
	var raw_id: String = ""
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		explicit = str(card_dict.get("desc_key", "")).strip_edges()
		raw_id = str(card_dict.get("id", "")).strip_edges()
	else:
		raw_id = str(card_or_id).strip_edges()
	if not explicit.is_empty():
		return explicit
	if not raw_id.is_empty():
		var def: Dictionary = get_item_definition(raw_id)
		if not def.is_empty():
			return str(def.get("desc_key", "")).strip_edges()
	return ""


const SUPPORTED_ITEM_LOCALES: Array[String] = ["ko", "en", "ja"]


static func ensure_item_translations_loaded(
	csv_path: String = ITEMS_LOCALE_CSV_PATH,
	force_reload: bool = false
) -> bool:
	if _item_translations_registered and not force_reload:
		return true

	# 1순위: Godot CSV 임포트로 생성된 .translation 리소스(ko/en/ja)를 로드·등록
	var loaded_by_locale: Dictionary = {}
	var base_no_ext: String = csv_path.get_basename()
	for loc_code: String in SUPPORTED_ITEM_LOCALES:
		var tr_path: String = "%s.%s.translation" % [base_no_ext, loc_code]
		if ResourceLoader.exists(tr_path):
			var tr_res: Resource = load(tr_path)
			if tr_res is Translation:
				var tr_inst: Translation = tr_res as Translation
				TranslationServer.add_translation(tr_inst)
				loaded_by_locale[loc_code] = tr_inst

	# 2순위/동기화: 에디터 재임포트 전이나 헤드리스 환경에서도 최신 items.csv(ko/en/ja)가
	# 동일 Translation 인스턴스에 반영되도록 패치(미임포트 언어는 신규 Translation 생성·등록)
	var csv_rows_applied: int = 0
	if FileAccess.file_exists(csv_path):
		var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
		if file != null:
			var header: PackedStringArray = file.get_csv_line()
			if header.size() >= 2:
				var locale_cols: Array[String] = []
				for col_idx: int in range(1, header.size()):
					var loc: String = str(header[col_idx]).strip_edges().to_lower()
					locale_cols.append(loc)
					if not loc.is_empty() and not loaded_by_locale.has(loc):
						var tr_obj: Translation = Translation.new()
						tr_obj.locale = loc
						TranslationServer.add_translation(tr_obj)
						loaded_by_locale[loc] = tr_obj

				while not file.eof_reached():
					var row: PackedStringArray = file.get_csv_line()
					if row.size() < 2:
						continue
					var msg_key: String = str(row[0]).strip_edges()
					if msg_key.is_empty():
						continue
					for col_idx: int in range(1, mini(row.size(), header.size())):
						var loc: String = locale_cols[col_idx - 1]
						if loc.is_empty() or not loaded_by_locale.has(loc):
							continue
						var raw_val: String = str(row[col_idx]).replace("\\n", "\n")
						if not raw_val.is_empty():
							(loaded_by_locale[loc] as Translation).add_message(StringName(msg_key), raw_val)
					csv_rows_applied += 1
			file.close()

	if loaded_by_locale.is_empty() and csv_rows_applied <= 0:
		return false
	_item_translations_registered = true
	return true


static func can_empty_container(card: Dictionary) -> bool:
	if card.is_empty():
		return false
	var cid: String = str(card.get("id", "")).strip_edges().to_lower()
	var def: Dictionary = get_item_definition(cid)
	var empty_id: String = str(def.get("empty_id", "")).strip_edges()
	return not empty_id.is_empty() and cid != empty_id


static func _asset_path_exists(path: String) -> bool:
	if path.is_empty():
		return false
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


static func get_item_card_path(card_or_id: Variant, require_exists: bool = false) -> String:
	var raw_id: String = ""
	var ordered: PackedStringArray = PackedStringArray()
	if card_or_id is Dictionary:
		var card_dict: Dictionary = card_or_id as Dictionary
		raw_id = str(card_dict.get("id", "")).strip_edges()
		var inst_card: String = str(card_dict.get("card_path", "")).strip_edges()
		if not inst_card.is_empty():
			ordered.append(inst_card)
	else:
		raw_id = str(card_or_id).strip_edges()

	var def: Dictionary = get_item_definition(raw_id) if not raw_id.is_empty() else {}
	if not def.is_empty():
		var def_card: String = str(def.get("card_path", "")).strip_edges()
		if not def_card.is_empty() and not ordered.has(def_card):
			ordered.append(def_card)

	if card_or_id is Dictionary:
		var inst_icon: String = str((card_or_id as Dictionary).get("icon_path", "")).strip_edges()
		if not inst_icon.is_empty() and not ordered.has(inst_icon):
			ordered.append(inst_icon)

	if not def.is_empty():
		var def_icon: String = str(def.get("icon_path", "")).strip_edges()
		if not def_icon.is_empty() and not ordered.has(def_icon):
			ordered.append(def_icon)

	if not raw_id.is_empty():
		var normalized_id: String = raw_id.to_lower()
		var card_convention_path: String = "%scard_%s.png" % [ITEM_ICON_DIR, normalized_id]
		if not ordered.has(card_convention_path):
			ordered.append(card_convention_path)
		var icon_convention_path: String = "%sitem_%s.png" % [ITEM_ICON_DIR, normalized_id]
		if not ordered.has(icon_convention_path):
			ordered.append(icon_convention_path)

	for path_candidate: String in ordered:
		if _asset_path_exists(path_candidate):
			return path_candidate

	if require_exists:
		return ""
	# 파일 미존재 시에도 명시된 정의 경로가 있다면 폴백 반환(단, 규약 추측 경로는 반환하지 않음)
	if card_or_id is Dictionary:
		var d_card: String = str((card_or_id as Dictionary).get("card_path", "")).strip_edges()
		if not d_card.is_empty():
			return d_card
		var d_icon: String = str((card_or_id as Dictionary).get("icon_path", "")).strip_edges()
		if not d_icon.is_empty():
			return d_icon
	if not def.is_empty():
		var def_c: String = str(def.get("card_path", "")).strip_edges()
		if not def_c.is_empty():
			return def_c
		var def_i: String = str(def.get("icon_path", "")).strip_edges()
		if not def_i.is_empty():
			return def_i
	return ""


## 카드 그림(card_*.png)이 아닌 원본 아이템 그림. 가방·조합·분해 카드가 쓴다. 없으면 빈 문자열.
static func get_item_original_icon_path(card_or_id: Variant) -> String:
	var card_id: String = str((card_or_id as Dictionary).get("id", "")) if card_or_id is Dictionary else str(card_or_id)
	for candidate: String in [str(get_item_definition(card_id).get("icon_path", "")), "%s%s.png" % [ITEM_ICON_DIR, card_id.strip_edges().to_lower()]]:
		if not candidate.is_empty() and _asset_path_exists(candidate):
			return candidate
	return ""


static func get_item_icon_path(card_or_id: Variant, require_exists: bool = false) -> String:
	return get_item_card_path(card_or_id, require_exists)


static func get_item_effect_by_id(card_id: String) -> Dictionary:
	var def: Dictionary = get_item_definition(card_id)
	if def.is_empty() or not (def.get("delta", null) is Dictionary):
		return {}
	return {
		"category": _normalize_item_category(def.get("category", ITEM_CATEGORY_GENERAL)),
		"kind": StringName(str(def.get("kind", &"consumable"))),
		"label": str(def.get("label", card_id)),
		"delta": (def["delta"] as Dictionary).duplicate(true),
	}


static func get_card_effect(card: Dictionary) -> Dictionary:
	if card.is_empty():
		return {}
	var embedded: Variant = card.get("effect", null)
	if embedded is Dictionary and (embedded as Dictionary).has("delta"):
		return (embedded as Dictionary).duplicate(true)
	return get_item_effect_by_id(str(card.get("id", "")))


## 전투에서만 쓰는 효과 (예: {"flee_pct": 40}). 없으면 빈 Dictionary.
static func get_combat_effect(card: Dictionary) -> Dictionary:
	var combat_v: Variant = get_item_definition(str(card.get("id", ""))).get("combat", {})
	return (combat_v as Dictionary).duplicate() if combat_v is Dictionary else {}


## 지도에서 쓸 때의 효과 (예: {"reveal_radius": 4, "noise": 3}). 없으면 빈 Dictionary.
static func get_field_effect(card: Dictionary) -> Dictionary:
	var field_v: Variant = get_item_definition(str(card.get("id", ""))).get("field", {})
	return (field_v as Dictionary).duplicate() if field_v is Dictionary else {}


## 지금 상태(식중독)를 반영한 변화량. effect는 get_card_effect()의 결과다.
static func get_adjusted_delta(card: Dictionary, effect: Dictionary, state: Node) -> Dictionary:
	var is_poisoned: bool = state != null and state.has_method("has_food_poisoning") and bool(state.call("has_food_poisoning"))
	return RestRecovery.adjust_food_delta(effect.get("delta", {}) as Dictionary, get_item_category(card) == ITEM_CATEGORY_FOOD, is_poisoned)


static func is_card_usable(card: Dictionary) -> bool:
	return not get_card_effect(card).is_empty()


func find_first_usable_card_index(game_state_override: Node = null) -> int:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or not state.has_method("get_cards"):
		return -1
	var cards_variant: Variant = state.call("get_cards")
	if not (cards_variant is Array):
		return -1
	var cards: Array = cards_variant as Array
	for i: int in range(cards.size()):
		if cards[i] is Dictionary and is_card_usable(cards[i] as Dictionary) and get_field_effect(cards[i] as Dictionary).is_empty():
			return i
	return -1


func use_first_usable_card(game_state_override: Node = null) -> Dictionary:
	var idx: int = find_first_usable_card_index(game_state_override)
	if idx < 0:
		return {"ok": false, "reason": &"no_usable_card", "card": {}, "effect": {}}
	return use_card_at(idx, game_state_override)


func use_card_at(index: int, game_state_override: Node = null) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "card": {}, "effect": {}}
	if not state.has_method("get_cards") or not state.has_method("remove_card_at") or not state.has_method("apply_vital_deltas"):
		return {"ok": false, "reason": &"invalid_game_state", "card": {}, "effect": {}}

	var cards_variant: Variant = state.call("get_cards")
	if not (cards_variant is Array):
		return {"ok": false, "reason": &"invalid_cards", "card": {}, "effect": {}}
	var cards: Array = cards_variant as Array
	if index < 0 or index >= cards.size() or not (cards[index] is Dictionary):
		return {"ok": false, "reason": &"invalid_index", "card": {}, "effect": {}}

	var target_card: Dictionary = (cards[index] as Dictionary).duplicate(true)
	var effect: Dictionary = get_card_effect(target_card)
	if effect.is_empty():
		return {"ok": false, "reason": &"not_usable", "card": target_card, "effect": {}}

	effect["delta"] = get_adjusted_delta(target_card, effect, state)
	var delta: Dictionary = effect["delta"] as Dictionary
	if int(delta.get("hp", 0)) > 0 and get_item_category(target_card) == ITEM_CATEGORY_MEDICINE and state.has_method("get_relic_effect"):
		delta["hp"] = int(delta["hp"]) + int(state.call("get_relic_effect", "medicine_heal")) # 유물(구급대원 배지)
	state.call(
		"apply_vital_deltas",
		int(delta.get("hp", 0)),
		int(delta.get("stress", 0)),
		int(delta.get("hunger", 0)),
		int(delta.get("thirst", 0))
	)
	var infection_before: int = int(state.get("infection")) if state.get("infection") != null else 0
	var infection_delta: int = GameStateScript.get_infection_delta(delta)
	var is_treatment: bool = infection_delta < 0 and state.has_method("treat_infection")
	if is_treatment:
		state.call("treat_infection", -infection_delta)
	else:
		_add_infection(state, infection_delta)
	var card_id: String = str(target_card.get("id", ""))
	if state.has_method("contract_food_poisoning"):
		if RestRecovery.FOOD_POISONING_CURES.has(card_id):
			state.call("remove_active_effect", RestRecovery.FOOD_POISONING_ID)
		elif _rng.randf() < float(RestRecovery.FOOD_POISONING_CHANCE.get(card_id, 0.0)):
			state.call("contract_food_poisoning")
		if RestRecovery.BLEEDING_STOPPERS.has(card_id):
			state.call("stop_bleeding")

	var remaining_charges: int = 0
	var replaced_with_empty: bool = false
	if target_card.has("charges") and state.has_method("update_card_at"):
		var cur_ch: int = maxi(1, int(target_card.get("charges", 1)))
		var max_ch: int = maxi(cur_ch, int(target_card.get("max_charges", cur_ch)))
		if cur_ch > 1:
			remaining_charges = cur_ch - 1
			var updated: Dictionary = target_card.duplicate(true)
			updated["charges"] = remaining_charges
			updated["max_charges"] = max_ch
			state.call("update_card_at", index, updated)
		else:
			var def: Dictionary = get_item_definition(str(target_card.get("id", "")))
			var empty_id: String = str(def.get("empty_id", "")).strip_edges()
			if not empty_id.is_empty():
				var empty_card: Dictionary = _build_item_card(empty_id, ["용기", "도구"])
				state.call("update_card_at", index, empty_card)
				replaced_with_empty = true
			else:
				state.call("remove_card_at", index)
	else:
		state.call("remove_card_at", index)

	var field: Dictionary = get_field_effect(target_card)
	var revealed: int = 0
	if not field.is_empty() and _hex_grid != null:
		revealed = _hex_grid.reveal_area(_hex_grid.player_coord, int(field.get("reveal_radius", 0)))
		add_noise(int(field.get("noise", 0)), _hex_grid.player_coord)
	var evac_coord: Variant = null
	if str(target_card.get("id", "")) == "signal_flare" and _hex_grid != null and state.get("ending_progress") != null:
		evac_coord = EndingSystem.send_rescue_signal(state, _hex_grid)
	var hints: Array[Dictionary] = []
	if str(target_card.get("id", "")) == "radio_clue" and _hex_grid != null:
		hints = SpecialTiles.get_facility_hints(_hex_grid)
	if get_item_category(target_card) == ITEM_CATEGORY_MEDICINE:
		_gain_stat_exp(state, "medicine", StatGrowth.EXP_MEDICINE)
	card_used.emit(target_card.duplicate(true), effect.duplicate(true))
	return {
		"ok": true,
		"reason": &"",
		"card": target_card,
		"effect": effect,
		"field": field,
		"revealed_tiles": revealed,
		"evac_coord": evac_coord,
		"hints": hints,
		"remaining_charges": remaining_charges,
		"replaced_with_empty": replaced_with_empty,
		"became_empty": replaced_with_empty,
		"infection_treated": is_treatment,
		"infection_before": infection_before,
		"infection_after": int(state.get("infection")) if state.get("infection") != null else 0,
	}


## 생수병/오염된 물 등 액체 용기를 비워 빈 물통(empty_bottle)으로 전환한다.
func empty_container_at(index: int, game_state_override: Node = null) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state"}
	if not state.has_method("get_cards") or not state.has_method("update_card_at"):
		return {"ok": false, "reason": &"invalid_game_state"}
	var cards: Array = state.call("get_cards") as Array
	if index < 0 or index >= cards.size() or not (cards[index] is Dictionary):
		return {"ok": false, "reason": &"invalid_index"}
	var target_card: Dictionary = (cards[index] as Dictionary).duplicate(true)
	if not can_empty_container(target_card):
		return {"ok": false, "reason": &"not_emptiable", "card": target_card}
	var def: Dictionary = get_item_definition(str(target_card.get("id", "")))
	var empty_id: String = str(def.get("empty_id", "empty_bottle"))
	var empty_card: Dictionary = _build_item_card(empty_id, ["용기", "도구"])
	if not bool(state.call("update_card_at", index, empty_card)):
		return {"ok": false, "reason": &"update_failed"}
	return {
		"ok": true,
		"reason": &"",
		"previous_card": target_card,
		"card": empty_card,
		"new_card": empty_card,
	}


func has_empty_bottle(game_state_override: Node = null) -> bool:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or not state.has_method("get_cards"):
		return false
	var cards_v: Variant = state.call("get_cards")
	if not (cards_v is Array):
		return false
	for raw_card: Variant in (cards_v as Array):
		if raw_card is Dictionary and str((raw_card as Dictionary).get("id", "")) == "empty_bottle":
			return true
	return false


func get_collect_water_block_reason(
	coord: Vector2i,
	game_state_override: Node = null,
	ap_cost: int = 1,
	require_empty_bottle: bool = true
) -> StringName:
	if _hex_grid == null:
		return &"missing_hex_grid"
	if not _hex_grid.has_tile(coord):
		return &"out_of_bounds"
	if not is_near_river(coord) and _hex_grid.get_terrain(coord) != HexGrid.TERRAIN_MARSH and not _hex_grid.has_well(coord) and not is_clean_water_tile(coord):
		return &"not_near_water"
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
	var cost: int = maxi(0, ap_cost)
	if cost > 0 and state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"
	if require_empty_bottle and not has_empty_bottle(state):
		return &"missing_empty_bottle"
	return &""


## 그대로 마실 수 있는 물이 나오는 칸 (청정 폭포)
func is_clean_water_tile(coord: Vector2i) -> bool:
	return _hex_grid != null and _hex_grid.get_special_type(coord) == SpecialTiles.WATERFALL


func can_collect_water_at(
	coord: Vector2i,
	game_state_override: Node = null,
	ap_cost: int = 1,
	require_empty_bottle: bool = true
) -> bool:
	return get_collect_water_block_reason(coord, game_state_override, ap_cost, require_empty_bottle) == &""


## GDD v0.3.6: 강/물가 인접 타일·습지·우물에서 오염된 물을 채수한다 (빈 물병 empty_bottle 보유 필수, 미보유 시 안내 후 AP 미소모).
func collect_polluted_water(coord: Vector2i, game_state_override: Node = null, ap_cost: int = 1) -> Dictionary:
	var reason: StringName = get_collect_water_block_reason(coord, game_state_override, ap_cost, true)
	if not reason.is_empty():
		var msg: String = "채수하려면 빈 물병이 필요합니다." if reason == &"missing_empty_bottle" else ""
		return {"ok": false, "reason": reason, "message": msg, "coord": coord}
	var state: Node = _resolve_game_state(game_state_override)
	var cost: int = maxi(0, ap_cost)
	if cost > 0:
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "coord": coord}
	var is_clean: bool = is_clean_water_tile(coord)
	var dirty_card: Dictionary = _build_item_card("water_bottle", ["수분", "용기"]) if is_clean else _build_item_card("polluted_water", ["수분", "오염", "용기"])
	var used_empty_bottle: bool = false
	var filled: int = 0
	if state.has_method("get_cards") and state.has_method("update_card_at"):
		var cards: Array = state.call("get_cards") as Array
		for i: int in range(cards.size()):
			if cards[i] is Dictionary and str((cards[i] as Dictionary).get("id", "")) == "empty_bottle":
				if bool(state.call("update_card_at", i, dirty_card)):
					used_empty_bottle = true
					filled += 1
					if not is_clean: # 폭포에서는 가진 빈 물병을 한 번에 모두 채운다
						break
	if not used_empty_bottle:
		if cost > 0 and state.has_method("restore_ap"):
			state.call("restore_ap", cost)
		return {"ok": false, "reason": &"missing_empty_bottle", "message": "채수하려면 빈 물병이 필요합니다.", "coord": coord}
	var infection_gain: int = 0 if is_clean else WATER_COLLECT_INFECTION
	_add_infection(state, infection_gain)
	return {
		"ok": true,
		"reason": &"",
		"coord": coord,
		"ap_cost": cost,
		"used_empty_bottle": used_empty_bottle,
		"infection_added": infection_gain,
		"filled": filled,
		"card": dirty_card,
	}


# ==============================================================================
# 맵 이벤트 훅 (타일 이벤트 마커 10종 + 2지선다 분기)
# ==============================================================================
static func get_map_event_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in MAP_EVENTS.keys():
		ids.append(StringName(key))
	return ids


static func has_map_event(event_id: StringName) -> bool:
	return MAP_EVENTS.has(event_id)


static func get_map_event_title(event_id: StringName) -> String:
	return str((MAP_EVENTS.get(event_id, {}) as Dictionary).get("title", String(event_id)))


static func get_map_event_threat(event_id: StringName) -> StringName:
	return StringName((MAP_EVENTS.get(event_id, {}) as Dictionary).get("threat", &"medium"))


## 0.0~1.0 값과 일차 가중치로 이벤트 ID를 고른다 (타일 생성 시 시드 고정 배정용).
static func pick_map_event_id(unit_roll: float, day: int) -> StringName:
	var weights: Dictionary = get_event_weights_for_day(day)
	var total: int = 0
	for key: Variant in weights.keys():
		total += maxi(0, int(weights[key]))
	var cursor: float = clampf(unit_roll, 0.0, 0.999999) * float(total)
	for key: Variant in weights.keys():
		cursor -= float(maxi(0, int(weights[key])))
		if cursor < 0.0:
			return StringName(key)
	return &"supply_cache"


static func is_event_fit_for_terrain(event_id: StringName, terrain: StringName) -> bool:
	return not EVENT_TERRAINS.has(event_id) or (EVENT_TERRAINS[event_id] as Array).has(terrain)


static func get_event_check_fail(event_id: StringName) -> Dictionary:
	return (EVENT_CHECKS.get(event_id, {}) as Dictionary).get("fail", {}) as Dictionary


## roll_check()에 넘길 판정 설정. 판정이 없는 이벤트는 빈 Dictionary.
static func get_event_check_options(event_id: StringName) -> Dictionary:
	var check: Dictionary = EVENT_CHECKS.get(event_id, {}) as Dictionary
	if check.is_empty():
		return {}
	var stat: String = str(check["stat"])
	var items: Dictionary = (check["items"] as Dictionary).duplicate()
	if stat == "agility" or stat == "finesse":
		items["grappling_hook"] = EVENT_HOOK_BONUS
	return {"label": get_map_event_title(event_id), "stat": stat, "stat_label": EVENT_STAT_LABELS[stat], "dc": int(check["dc"]), "bonus_items": items}


static func _build_event_fail_hint(event_id: StringName, reward_count: int) -> String:
	var fail: Dictionary = get_event_check_fail(event_id)
	var parts: PackedStringArray = PackedStringArray()
	var kept: int = (fail.get("keep", []) as Array).size()
	parts.append("보상 없음" if kept == 0 else "보상 %d장 중 %d장" % [reward_count, kept])
	for spec: Array in [["hp", "체력"], ["stress", "정신력"], ["infection", "감염"], ["noise", "소음"]]:
		var amount: int = int(fail.get(spec[0], 0))
		if amount != 0:
			parts.append("%s%+d" % [spec[1], GameStateScript.to_sanity_delta(amount) if spec[0] == "stress" else amount])
	if fail.has("enemy"):
		parts.append("%s 전투" % fail["enemy_label"])
	return "실패 시 " + ", ".join(parts)


## 선택지 하나의 효과 요약. 수기 hint가 없으면 outcome 데이터에서 만든다.
static func build_event_choice_hint(event_id: StringName, choice: StringName) -> String:
	var choices: Dictionary = (MAP_EVENTS.get(event_id, {}) as Dictionary).get("choices", {}) as Dictionary
	var meta: Dictionary = choices.get(choice, {}) as Dictionary
	var text: String = _build_event_base_hint(event_id, choice)
	if choice == EVENT_CHOICE_RISKY and EVENT_CHECKS.has(event_id):
		var outcome: Dictionary = meta.get("outcome", {}) as Dictionary
		text += " · " + _build_event_fail_hint(event_id, int(meta.get("reward_count", 1)) if meta.has("hint") else (outcome.get("cards", []) as Array).size() + (1 if outcome.has("pool") else 0))
	return text + (", 적 접근 가능" if get_event_approach_chance(event_id, choice) > 0.0 else "")


## 이벤트 창에 성공과 실패를 나눠 보여 줄 목록 [{"kind": result/success/fail, "text"}].
## 실패 줄의 수치는 기본 효과에 실패 손해를 더한 합계라서, 실제로 적용되는 값과 같다.
static func build_event_outcomes(event_id: StringName, choice: StringName) -> Array[Dictionary]:
	var base: String = _build_event_base_hint(event_id, choice)
	if choice != EVENT_CHOICE_RISKY or not EVENT_CHECKS.has(event_id):
		return [{"kind": &"result", "text": base}]
	var totals: Dictionary = {}
	for part: String in base.split(" · "):
		for label: String in EVENT_DELTA_LABELS.values():
			if part.begins_with(label) and part.trim_prefix(label).is_valid_int():
				totals[label] = int(part.trim_prefix(label))
	var fail: Dictionary = get_event_check_fail(event_id)
	for key: String in EVENT_DELTA_LABELS:
		var extra: int = int(fail.get(key, 0))
		totals[EVENT_DELTA_LABELS[key]] = int(totals.get(EVENT_DELTA_LABELS[key], 0)) + (GameStateScript.to_sanity_delta(extra) if key == "stress" else extra)
	var cards: Array = (((MAP_EVENTS[event_id]["choices"] as Dictionary)[choice] as Dictionary).get("outcome", {}) as Dictionary).get("cards", []) as Array
	var kept: PackedStringArray = PackedStringArray()
	var kept_ids: Array = fail["keep_ids"] if fail.has("keep_ids") else (fail["keep"] as Array).map(func(index: int) -> String: return cards[index])
	for card_id: Variant in kept_ids:
		kept.append(get_item_label(str(card_id), false))
	var parts: PackedStringArray = PackedStringArray([", ".join(kept) if not kept.is_empty() else "보상 없음"])
	for label: String in totals:
		if int(totals[label]) != 0:
			parts.append("%s%+d" % [label, totals[label]])
	if fail.has("enemy"):
		parts.append("%s 전투" % fail["enemy_label"])
	if get_event_approach_chance(event_id, choice) > 0.0: # 판정에 성공하면 적이 오지 않는다
		parts.append("적 접근 가능")
	return [{"kind": &"success", "text": base}, {"kind": &"fail", "text": " · ".join(parts)}]


## 판정에 성공했을 때(판정이 없으면 언제나) 적용되는 효과
static func _build_event_base_hint(event_id: StringName, choice: StringName) -> String:
	var meta: Dictionary = ((MAP_EVENTS.get(event_id, {}) as Dictionary).get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	if meta.has("hint"):
		return str(meta["hint"])
	var outcome: Dictionary = meta.get("outcome", {}) as Dictionary
	var parts: PackedStringArray = PackedStringArray()
	var names: PackedStringArray = PackedStringArray()
	for cid: Variant in outcome.get("cards", []) as Array:
		names.append(get_item_label(str(cid), false))
	var pool_names: PackedStringArray = PackedStringArray()
	for cid: Variant in outcome.get("pool", []) as Array:
		pool_names.append(get_item_label(str(cid), false))
	if not pool_names.is_empty():
		pool_names = PackedStringArray(["%s 중 1장" % "/".join(pool_names)])
	if not names.is_empty():
		parts.append(", ".join(names))
	parts.append_array(pool_names) # 고정 보상과 나눠 적어야 "중 1장"이 고정 보상까지 묶지 않는다
	for spec: Array in [["hp", "체력"], ["stress", "정신력"], ["hunger", "허기"], ["thirst", "갈증"], ["infection", "감염"], ["noise", "소음"]]:
		var amount: int = int(outcome.get(spec[0], 0))
		if spec[0] == "stress":
			amount = GameStateScript.to_sanity_delta(amount)
		if amount != 0:
			parts.append("%s%+d" % [spec[1], amount])
	if float((EVENT_RELIC_CHANCE.get(event_id, {}) as Dictionary).get(choice, 0.0)) > 0.0:
		parts.append("유물 가능성")
	return " · ".join(parts) if not parts.is_empty() else "변화 없음"


static func normalize_event_choice(choice: StringName) -> StringName:
	match choice:
		&"safe", &"choice_a":
			return EVENT_CHOICE_SAFE
		&"risky", &"choice_b":
			return EVENT_CHOICE_RISKY
		_:
			return &""


## 이동/채집 후 상태를 변경하지 않고 2지선다 맵 이벤트 발생 여부만 추첨한다.
func roll_map_event_offer(
	coord: Vector2i,
	trigger_source: StringName = &"move",
	forced_event_id: StringName = &"",
	chance: float = DEFAULT_MAP_EVENT_CHANCE
) -> Dictionary:
	var current_day: int = _resolve_current_day(null)
	var chosen_id: StringName = forced_event_id
	if chosen_id.is_empty():
		var clamped_chance: float = get_effective_map_event_chance(chance, current_day)
		if clamped_chance <= 0.0 or _rng.randf() > clamped_chance:
			return {"triggered": false, "reason": &"not_rolled", "event_id": &""}
		chosen_id = _roll_map_event_id(current_day)

	if not MAP_EVENTS.has(chosen_id):
		return {"triggered": false, "reason": &"unknown_event", "event_id": chosen_id}

	var def: Dictionary = MAP_EVENTS[chosen_id] as Dictionary
	var offer_choices: Dictionary = (def.get("choices", {}) as Dictionary).duplicate(true)
	for choice_key: Variant in offer_choices.keys():
		(offer_choices[choice_key] as Dictionary)["hint"] = build_event_choice_hint(chosen_id, StringName(choice_key))
		(offer_choices[choice_key] as Dictionary)["outcomes"] = build_event_outcomes(chosen_id, StringName(choice_key))
	var offer: Dictionary = {
		"triggered": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": chosen_id,
		"title": str(def.get("title", String(chosen_id))),
		"description": str(def.get("description", "")),
		"threat": get_map_event_threat(chosen_id),
		"art_path": str(def.get("art_path", "")),
		"choices": offer_choices,
	}
	if EVENT_CHECKS.has(chosen_id):
		offer["check_type"] = chosen_id
		offer["check_options"] = get_event_check_options(chosen_id)
		offer["combat_on_fail"] = get_event_check_fail(chosen_id).has("enemy")
		offer["fail_enemy_preset"] = StringName(get_event_check_fail(chosen_id).get("enemy", &""))
	return offer


## 해당 타일에 남아 있는 이벤트 마커의 선택지를 만든다. 마커가 없거나 소진됐으면 발생하지 않는다.
func get_tile_event_offer(coord: Vector2i, trigger_source: StringName = &"move") -> Dictionary:
	var event_id: StringName = _hex_grid.get_active_event_id(coord) if _hex_grid != null else &""
	if event_id.is_empty():
		return {"triggered": false, "reason": &"no_tile_event", "event_id": &""}
	return roll_map_event_offer(coord, trigger_source, event_id)


## 선택된 분기(safe/risky 또는 choice_a/choice_b)에 따라 맵 이벤트 결과를 적용한다.
## check_success가 false면 EVENT_CHECKS의 fail대로 보상을 줄이고 손해를 더한다.
func resolve_map_event(
	event_id: StringName,
	choice: StringName,
	coord: Vector2i,
	trigger_source: StringName = &"move",
	game_state_override: Node = null,
	allow_overflow: bool = true,
	check_success: bool = true
) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"triggered": false, "ok": false, "reason": &"missing_game_state", "event_id": event_id}
	if not MAP_EVENTS.has(event_id):
		return {"triggered": false, "ok": false, "reason": &"unknown_event", "event_id": event_id}

	var normalized_choice: StringName = normalize_event_choice(choice)
	if normalized_choice.is_empty():
		normalized_choice = EVENT_CHOICE_SAFE

	var def: Dictionary = MAP_EVENTS[event_id] as Dictionary
	var title: String = str(def.get("title", String(event_id)))
	var choices_dict: Dictionary = def.get("choices", {}) as Dictionary
	var choice_meta: Dictionary = choices_dict.get(normalized_choice, {}) as Dictionary
	var choice_label: String = str(choice_meta.get("label", String(normalized_choice)))

	var planned_cards: Array[Dictionary] = []
	var noise_delta: int = 0
	var hp_delta: int = 0
	var stress_delta: int = 0
	var hunger_delta: int = 0
	var thirst_delta: int = 0
	var infection_delta: int = 0
	var triggered_encounter: bool = false

	match event_id:
		&"supply_cache":
			var pool: Array = def.get("reward_pool", ["canned_food"]) as Array
			var pick_one: String = str(pool[_rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else "canned_food"
			planned_cards.append(_build_item_card(pick_one, ["식량", "일회용"]))
			if normalized_choice == EVENT_CHOICE_RISKY:
				var pick_two: String = "bandage" if pick_one != "bandage" else "water_bottle"
				planned_cards.append(_build_item_card(pick_two, ["의약품", "일회용"]))
				hp_delta = -4
				noise_delta = 2
				stress_delta = 2
				hunger_delta = -2
				infection_delta = 3
		&"noise_trap":
			if normalized_choice == EVENT_CHOICE_SAFE:
				noise_delta = -1
				stress_delta = 1
				hunger_delta = -2
				thirst_delta = -1
			else:
				hp_delta = -6
				noise_delta = 3
				stress_delta = 5
				infection_delta = 2
				planned_cards.append(_build_item_card("snare", ["도구", "사냥"])) # 걷은 함정은 다시 설치할 수 있다
		&"radio_clue":
			var clue_id: String = str(def.get("reward_card_id", "radio_clue"))
			planned_cards.append(_build_item_card(clue_id, ["단서", "일회용"]))
			if normalized_choice == EVENT_CHOICE_SAFE:
				stress_delta = int(def.get("stress_delta", -6))
				noise_delta = -1
			else:
				stress_delta = -12
				thirst_delta = -2
				noise_delta = 2
				planned_cards.append(_build_item_card("chocolate", ["식량", "일회용"]))
		_:
			var outcome: Dictionary = choice_meta.get("outcome", {}) as Dictionary
			hp_delta = int(outcome.get("hp", 0))
			stress_delta = int(outcome.get("stress", 0))
			hunger_delta = int(outcome.get("hunger", 0))
			thirst_delta = int(outcome.get("thirst", 0))
			noise_delta = int(outcome.get("noise", 0))
			infection_delta = int(outcome.get("infection", 0))
			var card_ids: Array = (outcome.get("cards", []) as Array).duplicate()
			var outcome_pool: Array = outcome.get("pool", []) as Array
			if not outcome_pool.is_empty():
				card_ids.append(outcome_pool[_rng.randi_range(0, outcome_pool.size() - 1)])
			for cid: Variant in card_ids:
				planned_cards.append(_build_item_card(str(cid), _get_event_card_tags(str(cid))))

	var is_failed: bool = normalized_choice == EVENT_CHOICE_RISKY and not check_success and EVENT_CHECKS.has(event_id)
	if is_failed:
		var fail: Dictionary = get_event_check_fail(event_id)
		var kept_cards: Array[Dictionary] = []
		for index: int in fail.get("keep", []) as Array:
			if index < planned_cards.size():
				kept_cards.append(planned_cards[index])
		planned_cards = kept_cards
		hp_delta += int(fail.get("hp", 0))
		stress_delta += int(fail.get("stress", 0))
		infection_delta += int(fail.get("infection", 0))
		noise_delta += int(fail.get("noise", 0))

	if (hp_delta != 0 or stress_delta != 0 or hunger_delta != 0 or thirst_delta != 0) and state.has_method("apply_vital_deltas"):
		state.call("apply_vital_deltas", hp_delta, stress_delta, hunger_delta, thirst_delta)
	_add_infection(state, infection_delta)

	var added_relic: Dictionary = {}
	var relic_chance: float = float((EVENT_RELIC_CHANCE.get(event_id, {}) as Dictionary).get(normalized_choice, 0.0))
	var survived: bool = not state.has_method("is_alive") or bool(state.call("is_alive"))
	if relic_chance > 0.0 and survived and not is_failed and state.has_method("try_grant_random_relic"):
		added_relic = state.call("try_grant_random_relic", relic_chance, _rng) as Dictionary

	var added_cards: Array[Dictionary] = []
	var skipped_cards: Array[Dictionary] = []
	if state.has_method("add_card"):
		for card_item: Dictionary in planned_cards:
			if bool(state.call("add_card", card_item, allow_overflow)):
				added_cards.append(card_item.duplicate(true))
			else:
				skipped_cards.append(card_item.duplicate(true))

	var noise_before: int = accumulated_noise
	if noise_delta > 0:
		triggered_encounter = noise_encounter_threshold > 0 and (accumulated_noise + noise_delta) >= noise_encounter_threshold
		add_noise(noise_delta, coord)
	elif noise_delta < 0:
		decay_noise(-noise_delta)
	var actual_noise_delta: int = accumulated_noise - noise_before

	var over_card_limit: bool = false
	if state.has_method("is_over_card_limit"):
		over_card_limit = bool(state.call("is_over_card_limit"))

	var first_card: Dictionary = added_cards[0].duplicate(true) if not added_cards.is_empty() else {}
	var event_result: Dictionary = {
		"triggered": true,
		"ok": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": event_id,
		"choice": normalized_choice,
		"choice_label": choice_label,
		"title": title,
		"added_card": first_card,
		"added_cards": added_cards.duplicate(true),
		"skipped_cards": skipped_cards.duplicate(true),
		"added_relic": added_relic,
		"is_over_card_limit": over_card_limit,
		"noise_added": maxi(0, noise_delta),
		"noise_delta": actual_noise_delta,
		"stress_delta": stress_delta,
		"vital_deltas": {
			"hp": hp_delta,
			"stress": stress_delta,
			"hunger": hunger_delta,
			"thirst": thirst_delta,
			"infection": infection_delta,
		},
		"encounter_triggered": triggered_encounter,
	}
	if _hex_grid != null and _hex_grid.get_active_event_id(coord) == event_id:
		_hex_grid.consume_tile_event(coord)
	map_event_triggered.emit(event_result.duplicate(true))
	return event_result


## 이야기 이벤트용 난수 (시드 고정 테스트를 위해 이 시스템의 난수기를 함께 쓴다)
func roll_unit() -> float:
	return _rng.randf()


func build_reward_card(card_id: String) -> Dictionary:
	return _build_item_card(card_id, _get_event_card_tags(card_id))


func _get_event_card_tags(card_id: String) -> Array:
	match get_item_category(card_id):
		ITEM_CATEGORY_FOOD:
			return ["식량", "일회용"]
		ITEM_CATEGORY_MEDICINE:
			return ["의약품", "일회용"]
		ITEM_CATEGORY_TOOL:
			return ["도구"]
		ITEM_CATEGORY_EQUIPMENT:
			return ["장비"]
	return ["단서", "일회용"] if card_id == "radio_clue" else ["재료"]


## 이동/채집 후 확률 또는 강제 ID로 맵 이벤트를 1회 발동한다.
## choice가 비어 있으면 기존 호출 경로와 동일한 기본 결과를 유지하고,
## safe/risky(또는 choice_a/choice_b)를 넘기면 해당 분기 결과를 적용한다.
func try_trigger_map_event(
	coord: Vector2i,
	trigger_source: StringName = &"move",
	forced_event_id: StringName = &"",
	game_state_override: Node = null,
	chance: float = DEFAULT_MAP_EVENT_CHANCE,
	choice: StringName = &""
) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"triggered": false, "reason": &"missing_game_state", "event_id": &""}

	var current_day: int = _resolve_current_day(state)
	var chosen_id: StringName = forced_event_id
	if chosen_id.is_empty():
		var clamped_chance: float = get_effective_map_event_chance(chance, current_day, state)
		if clamped_chance <= 0.0 or _rng.randf() > clamped_chance:
			return {"triggered": false, "reason": &"not_rolled", "event_id": &""}
		chosen_id = _roll_map_event_id(current_day)

	if not MAP_EVENTS.has(chosen_id):
		return {"triggered": false, "reason": &"unknown_event", "event_id": chosen_id}

	var normalized_choice: StringName = normalize_event_choice(choice)
	if normalized_choice.is_empty() and not [&"supply_cache", &"noise_trap", &"radio_clue"].has(chosen_id):
		normalized_choice = EVENT_CHOICE_SAFE # 신규 이벤트는 선택 없이 호출되면 안전 분기를 기본 결과로 쓴다
	if not normalized_choice.is_empty():
		return resolve_map_event(chosen_id, normalized_choice, coord, trigger_source, state)

	var def: Dictionary = MAP_EVENTS[chosen_id] as Dictionary
	var title: String = str(def.get("title", String(chosen_id)))
	var added_card: Dictionary = {}
	var noise_added: int = 0
	var stress_delta: int = 0
	var triggered_encounter: bool = false

	match chosen_id:
		&"supply_cache":
			var pool: Array = def.get("reward_pool", ["canned_food"]) as Array
			var pick_id: String = str(pool[_rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else "canned_food"
			added_card = _build_item_card(pick_id, ["식량", "일회용"])
			if state.has_method("add_card"):
				state.call("add_card", added_card, true)
		&"noise_trap":
			noise_added = maxi(0, int(def.get("noise", 2)))
			stress_delta = int(def.get("stress_delta", 4))
			if stress_delta != 0 and state.has_method("apply_vital_deltas"):
				state.call("apply_vital_deltas", 0, stress_delta, 0, 0)
			if noise_added > 0:
				triggered_encounter = noise_encounter_threshold > 0 and (accumulated_noise + noise_added) >= noise_encounter_threshold
				add_noise(noise_added, coord)
		&"radio_clue":
			stress_delta = int(def.get("stress_delta", -6))
			if stress_delta != 0 and state.has_method("apply_vital_deltas"):
				state.call("apply_vital_deltas", 0, stress_delta, 0, 0)
			var clue_id: String = str(def.get("reward_card_id", "radio_clue"))
			added_card = _build_item_card(clue_id, ["단서", "일회용"])
			if state.has_method("add_card"):
				state.call("add_card", added_card, true)
		_:
			pass

	var event_result: Dictionary = {
		"triggered": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": chosen_id,
		"title": title,
		"added_card": added_card,
		"added_cards": [added_card] if not added_card.is_empty() else [],
		"noise_added": noise_added,
		"stress_delta": stress_delta,
		"vital_deltas": {
			"hp": 0,
			"stress": stress_delta,
			"hunger": 0,
			"thirst": 0,
		},
		"encounter_triggered": triggered_encounter,
	}
	map_event_triggered.emit(event_result.duplicate(true))
	return event_result


func _roll_map_event_id(day_override: int = -1) -> StringName:
	var current_day: int = day_override if day_override > 0 else _resolve_current_day(null)
	var weights: Dictionary = get_event_weights_for_day(current_day)
	var total_weight: int = 0
	for key: Variant in weights.keys():
		total_weight += maxi(0, int(weights[key]))
	if total_weight <= 0:
		return &"supply_cache"

	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	for key: Variant in weights.keys():
		cursor += maxi(0, int(weights[key]))
		if roll <= cursor:
			return StringName(key)
	return &"supply_cache"


func _build_item_card(card_id: String, tags: Array) -> Dictionary:
	var def: Dictionary = get_item_definition(card_id)
	var card: Dictionary = {
		"id": card_id,
		"label": get_item_label(card_id, false),
		"description": get_item_description(card_id),
		"category": String(get_item_category(card_id)),
		"tags": tags.duplicate(),
	}
	var name_key: String = get_item_name_key(card_id)
	var desc_key: String = get_item_desc_key(card_id)
	if not name_key.is_empty():
		card["name_key"] = name_key
	if not desc_key.is_empty():
		card["desc_key"] = desc_key
	var card_path: String = get_item_card_path(card_id)
	if not card_path.is_empty():
		card["card_path"] = card_path
		card["icon_path"] = card_path
	if def.has("durability"):
		card["durability"] = maxi(0, int(def.get("durability", 0)))
	if def.has("max_charges"):
		var max_ch: int = maxi(1, int(def.get("max_charges", 1)))
		card["charges"] = max_ch
		card["max_charges"] = max_ch
	var effect_meta: Dictionary = get_item_effect_by_id(card_id)
	if not effect_meta.is_empty():
		card["effect"] = effect_meta
	return card


# ==============================================================================
# GDD v0.3: 강물 근처 씻기(오염 전용 감소) 및 확정 조합/분해(RNG 배제)
# ==============================================================================
func is_near_river(coord: Vector2i) -> bool:
	if _hex_grid == null:
		return false
	if _hex_grid.has_method("is_near_river"):
		return bool(_hex_grid.call("is_near_river", coord))
	if _hex_grid.has_tile(coord):
		var t: StringName = _hex_grid.get_terrain(coord)
		if t == &"river" or t == &"water":
			return true
	for dir: Vector2i in HexGrid.AXIAL_DIRECTIONS:
		var neighbor: Vector2i = coord + dir
		if _hex_grid.has_tile(neighbor):
			var nt: StringName = _hex_grid.get_terrain(neighbor)
			if nt == &"river" or nt == &"water":
				return true
	return false


func is_near_water(coord: Vector2i) -> bool:
	return is_near_river(coord)


func get_wash_block_reason(
	coord: Vector2i,
	game_state_override: Node = null,
	ap_cost: int = 1
) -> StringName:
	if _hex_grid == null:
		return &"missing_hex_grid"
	if not _hex_grid.has_tile(coord):
		return &"out_of_bounds"
	if not is_near_river(coord):
		return &"not_near_water"
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
	if not state.has_method("wash_infection"):
		return &"invalid_game_state"
	if not bool(state.call("can_wash_infection")):
		return &"needs_medicine"
	var cost: int = maxi(0, ap_cost)
	if cost > 0 and state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"
	return &""


func can_wash_at(coord: Vector2i, game_state_override: Node = null, ap_cost: int = 1) -> bool:
	return get_wash_block_reason(coord, game_state_override, ap_cost) == &""


## 강물(water) 인접 타일에서 '씻기'를 실행한다.
## 감염 30 미만일 때만 감염을 낮춘다.
func wash_near_water(
	coord: Vector2i,
	game_state_override: Node = null,
	ap_cost: int = 1,
	reduction: int = 10
) -> Dictionary:
	if _hex_grid == null:
		return {"ok": false, "reason": &"missing_hex_grid", "coord": coord}
	if not _hex_grid.has_tile(coord):
		return {"ok": false, "reason": &"out_of_bounds", "coord": coord}
	if not is_near_water(coord):
		return {"ok": false, "reason": &"not_near_water", "coord": coord}

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "coord": coord}
	if not state.has_method("wash_infection"):
		return {"ok": false, "reason": &"invalid_game_state", "coord": coord}
	if not bool(state.call("can_wash_infection")):
		return {"ok": false, "reason": &"needs_medicine", "coord": coord}

	var cost: int = maxi(0, ap_cost)
	if cost > 0:
		if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "coord": coord}
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "coord": coord}

	var wash_res: Dictionary = state.call("wash_infection", maxi(0, reduction)) as Dictionary
	return {
		"ok": bool(wash_res.get("ok", false)),
		"reason": &"",
		"coord": coord,
		"ap_cost": cost,
		"infection_reduced": int(wash_res.get("infection_reduced", 0)),
		"infection_before": int(wash_res.get("infection_before", 0)),
		"infection_after": int(wash_res.get("infection_after", 0)),
	}


# ==============================================================================
# 확정 조합/분해 조회·미리보기·실행 (RNG 완전 배제, 핵심 재료 내구도 상속 유지)
# ==============================================================================
static func get_craft_recipe_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in DETERMINISTIC_CRAFT_RECIPES.keys():
		ids.append(StringName(key))
	return ids


static func get_craft_recipe(recipe_id: StringName) -> Dictionary:
	if not DETERMINISTIC_CRAFT_RECIPES.has(recipe_id):
		return {}
	return (DETERMINISTIC_CRAFT_RECIPES[recipe_id] as Dictionary).duplicate(true)


## 설치형 레시피(텐트)를 현재 타일에 놓을 수 없는 사유. 일반 레시피는 항상 빈 값을 반환한다.
func _get_install_block_reason(recipe: Dictionary) -> StringName:
	if not recipe.has("install_poi"):
		return &""
	if _hex_grid == null or not _hex_grid.has_tile(_hex_grid.player_coord):
		return &"missing_hex_grid"
	if _hex_grid.get_poi_type(_hex_grid.player_coord) != HexGrid.POI_NONE:
		return &"tile_occupied"
	if not _hex_grid.get_hostile_entity_at(_hex_grid.player_coord).is_empty():
		return &"hostile_present"
	return &""


static func is_card_dismantlable(card_id: String) -> bool:
	return DETERMINISTIC_DISMANTLE_RECIPES.has(card_id.strip_edges())


## 확정 조합 미리보기(RNG 배제): 소모 재료, AP 비용, 결과 카드, 내구도 상속 및 한도 예상치를 반환한다.
func preview_craft_deterministic(recipe_id: StringName, game_state_override: Node = null) -> Dictionary:
	if not DETERMINISTIC_CRAFT_RECIPES.has(recipe_id):
		return {
			"ok": false,
			"can_craft": false,
			"deterministic": true,
			"reason": &"unknown_recipe",
			"recipe_id": recipe_id,
		}

	var recipe: Dictionary = DETERMINISTIC_CRAFT_RECIPES[recipe_id] as Dictionary
	var ingredients: Array = (recipe.get("ingredients", []) as Array).duplicate()
	var keep_ingredients: Array = (recipe.get("keep_ingredients", []) as Array).duplicate()
	var consumed_count: int = 0
	for raw_ing: Variant in ingredients:
		if not keep_ingredients.has(str(raw_ing)):
			consumed_count += 1
	var output_count: int = 0 if recipe.has("install_poi") or recipe.has("repair_amount") or recipe.has("reload") else 1
	var ap_cost: int = maxi(0, int(recipe.get("ap_cost", 1)))
	var inherit_from: String = str(recipe.get("inherit_durability_from", ""))
	var inherited_durability: int = int(recipe.get("default_durability", 10))
	var has_inherited_source: bool = false
	var label: String = str(recipe.get("label", String(recipe_id)))
	var out_id: String = str(recipe.get("id", String(recipe_id)))
	var preview_out: Dictionary = {
		"id": out_id,
		"label": get_item_label(out_id, false),
		"tags": (recipe.get("tags", []) as Array).duplicate(),
	}
	if recipe.has("default_durability") or not inherit_from.is_empty():
		preview_out["durability"] = inherited_durability
	if recipe.has("output_charges"):
		var out_ch: int = maxi(1, int(recipe.get("output_charges", 1)))
		preview_out["charges"] = out_ch
		preview_out["max_charges"] = out_ch

	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {
			"ok": true,
			"can_craft": false,
			"deterministic": true,
			"reason": &"missing_game_state",
			"recipe_id": recipe_id,
			"label": label,
			"ap_cost": ap_cost,
			"ingredients": ingredients,
			"keep_ingredients": keep_ingredients,
			"missing_ids": ingredients.duplicate(),
			"output_card": preview_out,
			"inherits_durability": not inherit_from.is_empty(),
			"inherited_durability": inherited_durability,
			"net_card_delta": output_count - consumed_count,
			"predicted_card_count": 0,
			"card_limit": 40,
			"would_exceed_limit": false,
		}

	var cards: Array = state.call("get_cards") as Array if state.has_method("get_cards") else []
	var missing_ids: Array[String] = []
	if state.has_method("has_required_cards"):
		var req_res: Dictionary = state.call("has_required_cards", ingredients) as Dictionary
		for m_id: Variant in (req_res.get("missing", []) as Array):
			missing_ids.append(str(m_id))
	else:
		var needed_counts: Dictionary = {}
		for raw_id: Variant in ingredients:
			var cid: String = str(raw_id)
			needed_counts[cid] = int(needed_counts.get(cid, 0)) + 1
		var available_counts: Dictionary = {}
		for raw_card: Variant in cards:
			if raw_card is Dictionary:
				var cid: String = str((raw_card as Dictionary).get("id", ""))
				available_counts[cid] = int(available_counts.get(cid, 0)) + 1
		for req_key: Variant in needed_counts.keys():
			var need_n: int = int(needed_counts[req_key])
			var have_n: int = int(available_counts.get(req_key, 0))
			if have_n < need_n:
				for _i: int in range(need_n - have_n):
					missing_ids.append(str(req_key))

	if not inherit_from.is_empty():
		for raw_card: Variant in cards:
			if not (raw_card is Dictionary):
				continue
			var c: Dictionary = raw_card as Dictionary
			if str(c.get("id", "")) == inherit_from and c.has("durability"):
				inherited_durability = maxi(0, int(c.get("durability", inherited_durability)))
				has_inherited_source = true
				break

	var block_reason: StringName = &""
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		block_reason = &"player_dead"
	elif state.has_method("is_victory") and bool(state.call("is_victory")):
		block_reason = &"already_victory"
	elif not missing_ids.is_empty():
		block_reason = &"missing_ingredients"
	elif ap_cost > 0 and state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", ap_cost)):
		block_reason = &"insufficient_ap"
	else:
		block_reason = _get_install_block_reason(recipe)
	var repair_target: Dictionary = state.call("get_repair_target") as Dictionary if recipe.has("repair_amount") and state.has_method("get_repair_target") else {}
	if recipe.has("repair_amount") and repair_target.is_empty() and [&"", &"missing_ingredients", &"insufficient_ap"].has(block_reason):
		block_reason = &"nothing_to_repair"
	var reload_target: Dictionary = state.call("get_reload_target") as Dictionary if recipe.has("reload") and state.has_method("get_reload_target") else {}
	if recipe.has("reload") and reload_target.is_empty() and [&"", &"missing_ingredients", &"insufficient_ap"].has(block_reason):
		block_reason = &"nothing_to_reload"

	var net_delta: int = output_count - consumed_count
	var card_count: int = int(state.call("get_card_count")) if state.has_method("get_card_count") else cards.size()
	var card_limit: int = int(state.call("get_card_limit")) if state.has_method("get_card_limit") else 40
	var predicted_count: int = maxi(0, card_count + net_delta)
	if state.has_method("can_apply_card_delta"):
		var delta_info: Dictionary = state.call("can_apply_card_delta", net_delta) as Dictionary
		predicted_count = int(delta_info.get("predicted_count", predicted_count))
		card_limit = int(delta_info.get("card_limit", card_limit))

	var output_card: Dictionary = preview_out.duplicate(true)
	if recipe.has("default_durability") or not inherit_from.is_empty():
		output_card["durability"] = inherited_durability
	if not repair_target.is_empty():
		output_card = (repair_target["card"] as Dictionary).duplicate(true)
		output_card["durability"] = mini(int(repair_target["max"]), int(repair_target["left"]) + int(recipe["repair_amount"]))
	if not reload_target.is_empty():
		output_card = (reload_target["card"] as Dictionary).duplicate(true)
		output_card["durability"] = int(reload_target["max"])
	return {
		"ok": true,
		"can_craft": block_reason.is_empty(),
		"deterministic": true,
		"reason": block_reason,
		"recipe_id": recipe_id,
		"label": label,
		"ap_cost": ap_cost,
		"ingredients": ingredients,
		"keep_ingredients": keep_ingredients,
		"missing_ids": missing_ids,
		"output_card": output_card,
		"inherits_durability": (not inherit_from.is_empty()) and has_inherited_source,
		"inherit_source_id": inherit_from,
		"inherited_durability": inherited_durability,
		"net_card_delta": net_delta,
		"predicted_card_count": predicted_count,
		"card_limit": card_limit,
		"would_exceed_limit": predicted_count > card_limit,
	}


## 확정 분해 미리보기(RNG 배제): 카드 인덱스 또는 ID를 받아 결과 카드 및 핵심 재료 내구도 상속값을 반환한다.
func preview_dismantle_deterministic(card_index_or_id: Variant, game_state_override: Node = null) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "can_dismantle": false, "deterministic": true, "reason": &"missing_game_state"}
	if not state.has_method("get_cards"):
		return {"ok": false, "can_dismantle": false, "deterministic": true, "reason": &"invalid_game_state"}

	var cards: Array = state.call("get_cards") as Array
	var target_index: int = -1
	var target_card: Dictionary = {}
	if card_index_or_id is int:
		var idx: int = int(card_index_or_id)
		if idx >= 0 and idx < cards.size() and cards[idx] is Dictionary:
			target_index = idx
			target_card = (cards[idx] as Dictionary).duplicate(true)
	else:
		var wanted_id: String = str(card_index_or_id).strip_edges()
		for i: int in range(cards.size()):
			if cards[i] is Dictionary and str((cards[i] as Dictionary).get("id", "")) == wanted_id:
				target_index = i
				target_card = (cards[i] as Dictionary).duplicate(true)
				break

	if target_card.is_empty():
		return {"ok": false, "can_dismantle": false, "deterministic": true, "reason": &"card_not_found"}

	var key: String = str(target_card.get("id", "")).strip_edges()
	if not DETERMINISTIC_DISMANTLE_RECIPES.has(key):
		return {
			"ok": true,
			"can_dismantle": false,
			"deterministic": true,
			"reason": &"unknown_dismantle_recipe",
			"card_index": target_index,
			"card_id": key,
			"consumed_card": target_card,
			"ap_cost": 0,
			"outputs": [],
			"inherits_durability": false,
			"inherited_durability": -1,
			"net_card_delta": 0,
			"predicted_card_count": cards.size(),
			"card_limit": int(state.call("get_card_limit")) if state.has_method("get_card_limit") else 40,
			"would_exceed_limit": false,
		}

	var recipe: Dictionary = DETERMINISTIC_DISMANTLE_RECIPES[key] as Dictionary
	var outputs_spec: Array = recipe.get("outputs", []) as Array
	var preview_outputs: Array[Dictionary] = []
	var inherits_durability: bool = false
	var inherited_durability: int = -1
	for raw_out: Variant in outputs_spec:
		if not (raw_out is Dictionary):
			continue
		var spec: Dictionary = raw_out as Dictionary
		var out_card: Dictionary = {
			"id": str(spec.get("id", "")),
			"tags": (spec.get("tags", []) as Array).duplicate(),
		}
		if bool(spec.get("inherit_durability", false)) and target_card.has("durability"):
			var dur: int = maxi(0, int(target_card.get("durability", 0)))
			out_card["durability"] = dur
			inherits_durability = true
			inherited_durability = dur
		preview_outputs.append(out_card)

	var block_reason: StringName = &""
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		block_reason = &"player_dead"
	elif state.has_method("is_victory") and bool(state.call("is_victory")):
		block_reason = &"already_victory"

	var net_delta: int = preview_outputs.size() - 1
	var card_count: int = int(state.call("get_card_count")) if state.has_method("get_card_count") else cards.size()
	var card_limit: int = int(state.call("get_card_limit")) if state.has_method("get_card_limit") else 40
	var predicted_count: int = maxi(0, card_count + net_delta)
	if state.has_method("can_apply_card_delta"):
		var delta_info: Dictionary = state.call("can_apply_card_delta", net_delta) as Dictionary
		predicted_count = int(delta_info.get("predicted_count", predicted_count))
		card_limit = int(delta_info.get("card_limit", card_limit))

	if block_reason.is_empty() and net_delta > 0 and predicted_count > card_limit:
		block_reason = &"exceeds_card_limit"

	return {
		"ok": true,
		"can_dismantle": block_reason.is_empty(),
		"deterministic": true,
		"reason": block_reason,
		"card_index": target_index,
		"card_id": key,
		"consumed_card": target_card,
		"ap_cost": 0,
		"outputs": preview_outputs,
		"inherits_durability": inherits_durability,
		"inherited_durability": inherited_durability,
		"net_card_delta": net_delta,
		"predicted_card_count": predicted_count,
		"card_limit": card_limit,
		"would_exceed_limit": predicted_count > card_limit,
	}


## 확정 조합(RNG 완전 배제): 재료 보유 및 AP 소모 후 결과 카드를 확정 생성한다.
func craft_deterministic(recipe_id: StringName, game_state_override: Node = null) -> Dictionary:
	if not DETERMINISTIC_CRAFT_RECIPES.has(recipe_id):
		return {"ok": false, "reason": &"unknown_recipe", "recipe_id": recipe_id}
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "recipe_id": recipe_id}
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return {"ok": false, "reason": &"player_dead", "recipe_id": recipe_id}
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return {"ok": false, "reason": &"already_victory", "recipe_id": recipe_id}
	if not state.has_method("get_cards") or not state.has_method("remove_card_by_id") or not state.has_method("add_card"):
		return {"ok": false, "reason": &"invalid_game_state", "recipe_id": recipe_id}

	var recipe: Dictionary = DETERMINISTIC_CRAFT_RECIPES[recipe_id] as Dictionary
	var ingredients: Array = recipe.get("ingredients", []) as Array
	var cards: Array = state.call("get_cards") as Array

	# 재료 수량 검증 및 핵심 재료 내구도 사전 조회 (RNG 없음)
	var needed_counts: Dictionary = {}
	for raw_id: Variant in ingredients:
		var cid: String = str(raw_id)
		needed_counts[cid] = int(needed_counts.get(cid, 0)) + 1

	var available_counts: Dictionary = {}
	var inherit_from: String = str(recipe.get("inherit_durability_from", ""))
	var inherited_durability: int = int(recipe.get("default_durability", 10))
	var found_inherit: bool = false
	for raw_card: Variant in cards:
		if not (raw_card is Dictionary):
			continue
		var c: Dictionary = raw_card as Dictionary
		var cid: String = str(c.get("id", ""))
		available_counts[cid] = int(available_counts.get(cid, 0)) + 1
		if not found_inherit and not inherit_from.is_empty() and cid == inherit_from and c.has("durability"):
			inherited_durability = maxi(0, int(c.get("durability", inherited_durability)))
			found_inherit = true

	for req_id: Variant in needed_counts.keys():
		if int(available_counts.get(req_id, 0)) < int(needed_counts[req_id]):
			return {"ok": false, "reason": &"missing_ingredients", "recipe_id": recipe_id, "missing_id": str(req_id)}

	var is_repair: bool = recipe.has("repair_amount")
	if is_repair and (not state.has_method("get_repair_target") or (state.call("get_repair_target") as Dictionary).is_empty()):
		return {"ok": false, "reason": &"nothing_to_repair", "recipe_id": recipe_id}

	var is_reload: bool = recipe.has("reload")
	if is_reload and (not state.has_method("get_reload_target") or (state.call("get_reload_target") as Dictionary).is_empty()):
		return {"ok": false, "reason": &"nothing_to_reload", "recipe_id": recipe_id}

	var install_block: StringName = _get_install_block_reason(recipe)
	if not install_block.is_empty():
		return {"ok": false, "reason": install_block, "recipe_id": recipe_id}

	var cost: int = maxi(0, int(recipe.get("ap_cost", 1)))
	if cost > 0:
		if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "recipe_id": recipe_id}
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "recipe_id": recipe_id}

	var backup: Array = state.call("get_cards") as Array
	var keep_ingredients: Array = recipe.get("keep_ingredients", []) as Array
	for raw_id: Variant in ingredients:
		var req_str: String = str(raw_id)
		if keep_ingredients.has(req_str):
			continue
		state.call("remove_card_by_id", req_str)

	var out_id: String = str(recipe.get("id", String(recipe_id)))
	var output_card: Dictionary = _build_item_card(out_id, (recipe.get("tags", []) as Array).duplicate())
	if recipe.has("default_durability") or not inherit_from.is_empty():
		output_card["durability"] = inherited_durability
	if recipe.has("output_charges"):
		var out_ch: int = maxi(1, int(recipe.get("output_charges", 1)))
		output_card["charges"] = out_ch
		output_card["max_charges"] = out_ch
	var installs_poi: bool = recipe.has("install_poi")
	if installs_poi:
		_hex_grid.set_tile_poi(_hex_grid.player_coord, StringName(recipe["install_poi"]), 0)
		_hex_grid.sync_shelter_state(state)
		_hex_grid.grid_changed.emit()
	elif is_repair:
		output_card = state.call("repair_weapon", int(recipe["repair_amount"])) as Dictionary
	elif is_reload:
		output_card = state.call("reload_firearm") as Dictionary
	elif not bool(state.call("add_card", output_card, true)):
		state.call("restore_cards", backup)
		if cost > 0:
			state.call("restore_ap", cost)
		return {"ok": false, "reason": &"add_card_failed", "recipe_id": recipe_id}
	_gain_stat_exp(state, "finesse", StatGrowth.EXP_CRAFT)
	return {
		"ok": true,
		"reason": &"",
		"deterministic": true,
		"recipe_id": recipe_id,
		"installed": installs_poi,
		"repaired": is_repair,
		"reloaded": is_reload,
		"ap_cost": cost,
		"output_card": output_card.duplicate(true),
	}


## 확정 분해(RNG 완전 배제, 인덱스 지정): 선택 슬롯 카드를 분해하고 핵심 재료 내구도를 상속한다.
func dismantle_deterministic_at(card_index: int, game_state_override: Node = null) -> Dictionary:
	var preview: Dictionary = preview_dismantle_deterministic(card_index, game_state_override)
	if not bool(preview.get("can_dismantle", false)):
		return {
			"ok": false,
			"reason": StringName(preview.get("reason", &"cannot_dismantle")),
			"deterministic": true,
			"card_index": card_index,
		}
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or not state.has_method("remove_card_at") or not state.has_method("add_card"):
		return {"ok": false, "reason": &"invalid_game_state", "deterministic": true, "card_index": card_index}

	var backup: Array = state.call("get_cards") as Array
	var removed: Variant = state.call("remove_card_at", int(preview.get("card_index", card_index)))
	if not (removed is Dictionary) or (removed as Dictionary).is_empty():
		return {"ok": false, "reason": &"remove_failed", "deterministic": true, "card_index": card_index}

	var added_outputs: Array[Dictionary] = []
	for out_item: Variant in (preview.get("outputs", []) as Array):
		if out_item is Dictionary:
			var out_copy: Dictionary = (out_item as Dictionary).duplicate(true)
			if not bool(state.call("add_card", out_copy, true)):
				state.call("restore_cards", backup)
				return {"ok": false, "reason": &"add_card_failed", "deterministic": true, "card_index": card_index}
			added_outputs.append(out_copy)

	_gain_stat_exp(state, "finesse", StatGrowth.EXP_DISMANTLE)
	return {
		"ok": true,
		"reason": &"",
		"deterministic": true,
		"card_index": int(preview.get("card_index", card_index)),
		"card_id": str(preview.get("card_id", "")),
		"outputs": added_outputs,
		"inherits_durability": bool(preview.get("inherits_durability", false)),
		"inherited_durability": int(preview.get("inherited_durability", -1)),
	}


func dismantle_deterministic(card_id: String, game_state_override: Node = null) -> Dictionary:
	var key: String = card_id.strip_edges()
	if not DETERMINISTIC_DISMANTLE_RECIPES.has(key):
		return {"ok": false, "reason": &"unknown_dismantle_recipe", "card_id": key}
	var preview: Dictionary = preview_dismantle_deterministic(key, game_state_override)
	if not preview.has("card_index"):
		return {"ok": false, "reason": StringName(preview.get("reason", &"card_not_found")), "card_id": key}
	return dismantle_deterministic_at(int(preview["card_index"]), game_state_override)


# ==============================================================================
# GDD v0.3: 거점 미보유 시 모닥불(AP 1) 체온 회복 액션
# ==============================================================================
func get_campfire_block_reason(game_state_override: Node = null, ap_cost: int = 1) -> StringName:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
	var is_cold_outside: bool = state.has_method("get_outdoor_temp") and float(state.call("get_outdoor_temp")) < CrisisSystem.FROSTBITE_FELT_TEMP
	if state.has_method("has_active_shelter") and bool(state.call("has_active_shelter")) and not is_cold_outside: # 추운 날에는 거점 안에서도 불을 피운다
		return &"has_shelter"
	if not state.has_method("get_cards") or not state.has_method("warm_body_temp"):
		return &"invalid_game_state"

	var has_campfire: bool = false
	for raw_card: Variant in (state.call("get_cards") as Array):
		if raw_card is Dictionary and str((raw_card as Dictionary).get("id", "")) == "campfire":
			has_campfire = true
			break
	if not has_campfire:
		return &"missing_campfire"

	var cost: int = maxi(0, ap_cost)
	if cost > 0 and state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"
	return &""


func can_use_campfire(game_state_override: Node = null, ap_cost: int = 1) -> bool:
	return get_campfire_block_reason(game_state_override, ap_cost) == &""


## 거점(주택/텐트)이 없을 때 나뭇가지 조합으로 만든 모닥불을 이용해 AP 1을 소모하고 body_temp를 회복한다.
func use_campfire(
	game_state_override: Node = null,
	ap_cost: int = 1,
	temp_gain: float = 1.5
) -> Dictionary:
	var block_reason: StringName = get_campfire_block_reason(game_state_override, ap_cost)
	if not block_reason.is_empty():
		return {"ok": false, "reason": block_reason}

	var state: Node = _resolve_game_state(game_state_override)
	var cost: int = maxi(0, ap_cost)
	if cost > 0:
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap"}

	var warm_res: Dictionary = state.call("warm_body_temp", maxf(0.0, temp_gain)) as Dictionary
	return {
		"ok": bool(warm_res.get("ok", false)),
		"reason": &"",
		"ap_cost": cost,
		"body_temp_before": float(warm_res.get("body_temp_before", 36.5)),
		"body_temp_after": float(warm_res.get("body_temp_after", 36.5)),
		"temp_gained": float(warm_res.get("temp_gained", 0.0)),
	}
