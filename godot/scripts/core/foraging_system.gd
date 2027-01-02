class_name ForagingSystem
extends RefCounted
## 헥스 타일 채집(Foraging) 코어 로직 모듈.
##
## 설계 원칙:
## - 렌더링/UI와 분리된 순수 로직(godot/scripts/core/)으로 HexGrid와 GameState를 연결한다.
## - 타일 지형별 채집 가능 여부, AP 비용, 가중치 드롭 테이블, 흔적과 소음 규칙을 관리한다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.
## - 세부 드롭 확률·아이템 마스터 데이터·추적자 전진 로직은 추후 data/items.json, data/tiles.json 및
##   전용 추적자 모듈로 분리할 수 있도록 placeholder로 유지한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal forage_succeeded(
	coord: Vector2i,
	terrain: StringName,
	card: Dictionary,
	ap_cost: int,
	traces_added: int
)
signal forage_rejected(coord: Vector2i, reason: StringName)
signal traces_changed(traces: int, limit: int)
signal traces_limit_reached(coord: Vector2i, traces: int, limit: int)
signal noise_made(report: Dictionary) # make_noise의 결과
signal card_used(card: Dictionary, effect: Dictionary)
signal map_event_triggered(event_result: Dictionary)

const TRACES_LIMIT: int = 6
const DEFAULT_TRACES_LIMIT: int = TRACES_LIMIT
# 도로 노출 보정: 도로 위 채집과 0AP 연속 도로 이동에 더해지는 흔적
const ROAD_TRACES: int = 1
const TURN_TRACES_DECAY: int = 2 # 턴이 끝날 때마다 옅어지는 양
# 적이 흔적을 따라오는 이벤트: 한도에 닿으면 25~50% 확률로 발동 (일차 단계 + 넘친 흔적 1당 2%p)
const TRACKER_EVENT_ID: StringName = &"tracker_event"
const NOISE_EVENT_ID: StringName = &"noise_event" # 소리를 듣고 새 적이 다가올 때
const TRACKER_EVENT_CHANCE_MIN: float = 0.25
const TRACKER_EVENT_CHANCE_MAX: float = 0.50
const TRACKER_EVENT_CHANCE_BY_TIER: Dictionary = {&"calm": 0.25, &"alert": 0.30, &"crisis": 0.40}
const TRACKER_EVENT_HIDE_CHANCE: float = 0.70
const TRACKER_EVENT_HIDE_COVER_BONUS: float = 0.15
const TRACKER_EVENT_HIDE_FARMLAND_PENALTY: float = 0.15
const TRACKER_EVENT_HIDE_STRESS: int = 10
const TRACKER_EVENT_DEFEND_COMBAT_CHANCE: float = 0.50
const TRACKER_EVENT_DEFEND_STRESS: int = 4
const TRACKER_CHOICE_SMOKE: StringName = &"smoke" # 연막탄을 쓰면 반드시 따돌린다
const TRACKER_EVENT_SMOKE_STRESS: int = 2
const TRACKER_EVENT_DEFEND_ENEMY_HP_RATIO: float = 0.75
const TRACKER_EVENT_DECAY_MAX: float = 0.50 # 숨기 성공
const TRACKER_EVENT_DECAY_MIN: float = 0.35 # 발각 또는 방어 태세
const FLEE_TRACES_DECAY_MIN: int = 2
const DEFAULT_MAP_EVENT_CHANCE: float = 0.25
const REVISIT_CHANCE_PENALTY_PER_VISIT: float = 0.22
const MIN_REVISIT_FORAGE_CHANCE: float = 0.25

const TRACES_LOW: StringName = &"low"
const TRACES_CAUTION: StringName = &"caution"
const TRACES_HIGH: StringName = &"high"

# 소음은 쌓이지 않고 1~3단계로만 나뉜다. 소리가 난 순간에 한 번만 판정한다. 1단계는 대개 무시해도 되고 3단계는 반드시 좀비를 부른다.
# chance: 좀비가 나타날 확률, radius: 들리는 거리(도시는 +1), swarm: 나타나는 수(난이도의 적 배율을 곱한다), hide: 숨기 확률에 더하는 값
const NOISE_LEVELS: Dictionary = {
	1: {"chance": 0.10, "radius": 3, "swarm": 2, "hide": 0.10},
	2: {"chance": 0.50, "radius": 4, "swarm": 3, "hide": 0.0},
	3: {"chance": 1.0, "radius": 5, "swarm": 4, "hide": -0.10},
}
const MOVE_NOISE_EVENT_ID: StringName = &"move_noise" # 이동 중 소리를 냈지만 새 적은 오지 않았을 때의 알림 창
# 실수로 내는 소리: 이동 중이거나 폐허·도시·특수 장소를 뒤질 때
const ACCIDENT_CHANCE: Dictionary = {&"forage": 0.03, &"move": 0.02}
const ACCIDENT_LEVEL_WEIGHTS: Dictionary = {1: 0.50, 2: 0.35, 3: 0.15} # 실수로 낸 소리가 몇 단계인지. 합은 1이다
const ACCIDENT_TERRAIN_BONUS: Dictionary = {
	&"forest": 0.0, &"hill": 0.01, &"mountain": 0.01, &"marsh": -0.02, &"ruins": 0.01, &"city": 0.03,
}
# 위협 단계가 시작되는 날. 목표가 50일이라 초반에 끝까지 오르지 않게 나눴다
const DAY_SCALING: Dictionary = {"start_day": {"alert": 4, "crisis": 14}}
const ACCIDENT_DAY_BONUS_PER_TIER: float = 0.005
const ACCIDENT_AGILITY_SUPPRESS_PER_POINT: float = 0.01
const ACCIDENT_CHANCE_MIN: float = 0.01
const ACCIDENT_CHANCE_MAX: float = 0.20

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
const CAMPFIRE_MIND_REST_SANITY: int = 6 # 모닥불 '불멍'(하루 한 번)으로 회복하는 정신력
const PUMP_ITEM: String = "hand_pump"
const WATER_COLLECT_INFECTION: int = 3
const POI_FORAGE_INFECTION: Dictionary = {
	&"house": 4,
	&"supply_post": 3,
	&"tent": 2,
}
# GDD v0.3: 확정 조합/분해 레시피 (RNG 완전 배제, 핵심 재료 내구도 상속 유지). 조합과 분해에는 행동력이 들지 않는다.
# needs_campfire: 불이 타는 칸에 서 있어야 한다. install_campfire: 카드로 받지 않고 지금 칸에 바로 불을 피운다
# 모닥불만 예외로 행동력이 든다: 나뭇가지로 피우면 GameState.BALANCE_PARAMS의 campfire_ap, 성냥이 있으면 0
const DETERMINISTIC_CRAFT_RECIPES: Dictionary = {
	&"spear": {
		"id": "spear",
		"label": "창",
		"ingredients": ["branch", "knife", "rope"],
		"inherit_durability_from": "knife",
		"default_durability": 20,
		"tags": ["무기"],
	},
	&"campfire": {
		"id": "campfire",
		"label": "모닥불",
		"ingredients": ["branch", "branch"],
		"install_campfire": true,
		"ap_param": "campfire_ap",
		"tags": ["시설", "불"],
	},
	&"campfire_matches": {
		"id": "campfire",
		"label": "모닥불 (성냥)",
		"ingredients": ["matches", "branch"],
		"install_campfire": true,
		"tags": ["시설", "불"],
	},
	&"torch": {
		"id": "torch",
		"label": "횃불",
		"ingredients": ["branch", "cloth"],
		"default_durability": 4,
		"tags": ["도구", "불"],
	},
	&"purify_water_tablet": {
		"id": "water_bottle",
		"label": "생수 정수 (정수 알약)",
		"ingredients": ["polluted_water", "purification_tablet"],
		"output_charges": 3,
		"tags": ["수분", "용기"],
	},
	&"boil_water_campfire": {
		"id": "water_bottle",
		"label": "생수 정수 (모닥불 가열)",
		"ingredients": ["polluted_water"],
		"needs_campfire": true,
		"output_charges": 3,
		"tags": ["수분", "용기"],
	},
	&"raft": {
		"id": "raft",
		"label": "임시 뗏목",
		"ingredients": ["branch", "branch", "branch", "branch", "rope"],
		"tags": ["도구", "도하"],
	},
	&"grappling_hook": {
		"id": "grappling_hook",
		"label": "갈고리 밧줄",
		"ingredients": ["rope", "scrap_metal", "scrap_metal"],
		"tags": ["도구", "도하"],
	},
	&"signal_flare": {
		"id": "signal_flare",
		"label": "조명탄",
		"ingredients": ["flint", "duct_tape", "scrap_metal"],
		"tags": ["전투", "신호", "일회용"],
	},
	&"syringe": {
		"id": "syringe",
		"label": "주사기",
		"ingredients": ["painkiller", "disinfectant", "scrap_metal"],
		"tags": ["의약품", "일회용"],
	},
	&"cook_meat": {
		"id": "cooked_meat",
		"label": "고기 굽기 (모닥불)",
		"ingredients": ["raw_meat"],
		"needs_campfire": true,
		"ap_cost": 1,
		"batch_all": true,
		"tags": ["식량", "일회용"],
	},
	&"leather_vest": {
		"id": "leather_vest",
		"label": "가죽 재킷",
		"ingredients": ["hide", "hide", "cloth", "rope"],
		"default_durability": 20,
		"tags": ["장비"],
	},
	# 파밍 운이 없을 때 쓰는 기본 장비. 주운 장비보다 약하고 빨리 닳는다
	&"scrap_knife": {
		"id": "scrap_knife",
		"label": "조잡한 고철 칼",
		"ingredients": ["scrap_metal", "duct_tape"],
		"default_durability": 8,
		"tags": ["무기", "장비"],
	},
	&"rag_clothes": {
		"id": "rag_clothes",
		"label": "누더기 옷",
		"ingredients": ["cloth", "cloth", "duct_tape"],
		"default_durability": 8,
		"tags": ["장비"],
	},
	&"iron_pipe": {
		"id": "iron_pipe",
		"label": "쇠파이프",
		"ingredients": ["scrap_metal", "scrap_metal", "duct_tape"],
		"default_durability": 22,
		"tags": ["무기"],
	},
	&"snare": {
		"id": "snare",
		"label": "덫",
		"ingredients": ["rope", "scrap_metal"],
		"default_durability": 1,
		"tags": ["도구"],
	},
	&"bandage": {
		"id": "bandage",
		"label": "붕대",
		"ingredients": ["cloth", "cloth", "cloth"],
		"tags": ["의약품", "일회용"],
	},
	# 카드를 만들지 않고 닳은 무기나 방어구의 내구도를 되돌린다 (대상은 GameState.get_repair_target)
	&"repair_tape": {
		"id": "duct_tape",
		"label": "장비 수리 (덕트 테이프)",
		"ingredients": ["duct_tape"],
		"repair_amount": 6,
	},
	&"repair_scrap": {
		"id": "scrap_metal",
		"label": "장비 수리 (고철과 돌)",
		"ingredients": ["scrap_metal", "stone"],
		"repair_amount": 10,
	},
	# 카드를 만들지 않고 총의 잔탄을 채운다. 산탄총은 상자 1개에 2발 (대상은 GameState.get_reload_target)
	&"reload": {
		"id": "ammo_box",
		"label": "총 재장전 (탄약 상자)",
		"ingredients": ["ammo_box"],
		"reload": true,
	},
	&"tent": {
		"id": "tent",
		"label": "야영 텐트",
		"ingredients": ["branch", "branch", "cloth", "cloth", "rope"],
		"default_durability": 5,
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
	"winter_coat": {"outputs": [{"id": "hide", "tags": ["재료"]}, {"id": "hide", "tags": ["재료"]}]},
	"leather_vest": {"outputs": [{"id": "hide", "tags": ["재료"]}]},
	"scrap_knife": {"outputs": [{"id": "scrap_metal", "tags": ["재료"]}]},
	"rag_clothes": {"outputs": [{"id": "cloth", "tags": ["재료"]}]},
	"iron_pipe": {"outputs": [{"id": "scrap_metal", "tags": ["재료"]}]},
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
		"delta": {"hp": 4, "stress": 0, "hunger": 22, "thirst": 4},
	},
	"wild_berry": {
		"category": &"food",
		"kind": &"consumable",
		"label": "산딸기",
		"delta": {"hp": 0, "stress": 0, "hunger": 12, "thirst": 8},
	},
	"wild_herb": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "야생 약초",
		"delta": {"hp": 10, "stress": 0, "hunger": 2, "thirst": 0},
	},
	"bandage": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "붕대",
		"delta": {"hp": 20, "stress": 0, "hunger": 0, "thirst": 0},
	},
	"medkit": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "구급상자",
		"delta": {"hp": 45, "stress": 0, "hunger": 0, "thirst": 0},
	},
	"antibiotics": {
		"category": &"medicine",
		"kind": &"medicine",
		"label": "항생제",
		"delta": {"hp": 15, "stress": 0, "hunger": 0, "thirst": 0, "infection": -35},
	},
	"dried_meat": {
		"category": &"food",
		"kind": &"consumable",
		"label": "육포",
		"delta": {"hp": 2, "stress": 0, "hunger": 22, "thirst": -4},
	},
	"cooked_meat": {
		"category": &"food",
		"kind": &"consumable",
		"label": "조리된 고기",
		"delta": {"hp": 4, "stress": 0, "hunger": 24, "thirst": 0},
	},
	"ration_pack": {
		"category": &"food",
		"kind": &"consumable",
		"label": "전투식량",
		"delta": {"hp": 6, "stress": 0, "hunger": 40, "thirst": 6},
	},
	"water_bottle": {
		"category": &"food",
		"kind": &"consumable",
		"label": "생수병",
		"description": "깨끗한 식수(최대 3회). 다 마시거나 비우면 빈 물병이 남습니다.",
		"max_charges": 3,
		"empty_id": "empty_bottle",
		"delta": {"hp": 0, "stress": 0, "hunger": 0, "thirst": 30},
	},
	"polluted_water": {
		"category": &"food",
		"kind": &"consumable",
		"label": "오염된 물",
		"description": "강가에서 채수한 비정수 물(최대 3회). 모닥불·정수 알약으로 정화할 수 있습니다.",
		"max_charges": 3,
		"empty_id": "empty_bottle",
		"delta": {"hp": -5, "stress": 4, "hunger": 0, "thirst": 15, "infection": 10},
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
	"coffee": {"category": &"food", "kind": &"luxury", "label": "커피", "delta": {"stress": -10, "thirst": 6}},
	"book": {"category": &"general", "kind": &"luxury", "label": "책", "max_charges": 3, "delta": {"stress": -5}},
	"playing_cards": {"category": &"general", "kind": &"luxury", "label": "카드 한 벌", "max_charges": 5, "delta": {"stress": -10}},
	"music_box": {"category": &"general", "kind": &"luxury", "label": "음악 상자", "max_charges": 4, "delta": {"stress": -10}},
	"radio_clue": {
		"category": &"general",
		"kind": &"clue",
		"label": "무전 단서",
		"delta": {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0},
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
	"stone": {"category": &"general", "kind": &"material", "label": "돌멩이", "max_durability": 4},
	"scrap_metal": {"category": &"general", "kind": &"material", "label": "고철"},
	"cloth": {"category": &"general", "kind": &"material", "label": "천 조각"},
	"matches": {"category": &"tool", "kind": &"tool", "label": "성냥"},
	"hand_pump": {"category": &"tool", "kind": &"tool", "label": "휴대용 펌프", "durability": 3},
	"energy_drink": {"category": &"food", "kind": &"consumable", "label": "에너지 음료", "delta": {"ap": 1, "stress": 3, "thirst": 4}},
	"flint": {"category": &"tool", "kind": &"tool", "label": "부싯돌"},
	"campfire": {"category": &"tool", "kind": &"tool", "label": "모닥불", "durability": 3},
	"raft": {"category": &"general", "kind": &"facility", "label": "임시 뗏목"},
	"grappling_hook": {"category": &"tool", "kind": &"tool", "label": "갈고리 밧줄"},
	"signal_flare": {"category": &"tool", "kind": &"combat", "label": "조명탄", "delta": {"hp": 0, "stress": 0, "hunger": 0, "thirst": 0}},
	"syringe": {"category": &"medicine", "kind": &"medicine", "label": "주사기", "delta": {"hp": 30, "stress": 0, "hunger": 0, "thirst": 0, "infection": -25}},
	"tent": {"category": &"general", "kind": &"facility", "label": "야영 텐트", "durability": 5},
	"crowbar": {"category": &"tool", "kind": &"tool", "label": "지렛대", "durability": 30},
	"snare": {"category": &"tool", "kind": &"tool", "label": "덫", "durability": 1},
	"lockpick": {"category": &"tool", "kind": &"tool", "label": "자물쇠따개", "durability": 5},
	"torch": {"category": &"tool", "kind": &"tool", "label": "횃불", "durability": 4},
	"knife": {"category": &"equipment", "kind": &"weapon", "label": "단검", "durability": 20},
	"scrap_knife": {"category": &"equipment", "kind": &"weapon", "label": "조잡한 고철 칼", "durability": 8},
	"axe": {"category": &"equipment", "kind": &"weapon", "label": "도끼", "durability": 24},
	"spear": {"category": &"equipment", "kind": &"weapon", "label": "창", "durability": 20},
	"winter_coat": {"category": &"equipment", "kind": &"armor", "label": "방한 외투", "durability": 25},
	"rag_clothes": {"category": &"equipment", "kind": &"armor", "label": "누더기 옷", "durability": 8},
	"leather_vest": {"category": &"equipment", "kind": &"armor", "label": "가죽 재킷", "durability": 20},
	"helmet": {"category": &"equipment", "kind": &"armor", "label": "헬멧", "durability": 25},
	"bulletproof_vest": {"category": &"equipment", "kind": &"armor", "label": "방탄조끼", "durability": 30},
	"iron_pipe": {"category": &"equipment", "kind": &"weapon", "label": "쇠파이프", "durability": 22},
	"machete": {"category": &"equipment", "kind": &"weapon", "label": "마체테", "durability": 16},
	"compass": {"category": &"tool", "kind": &"tool", "label": "나침반"},
	"flashlight": {"category": &"tool", "kind": &"tool", "label": "손전등"},
	"binoculars": {"category": &"tool", "kind": &"tool", "label": "쌍안경"},
	"multitool": {"category": &"tool", "kind": &"tool", "label": "만능 공구"},
	"pistol": {"category": &"equipment", "kind": &"weapon", "label": "권총", "is_firearm": true, "durability": 6, "max_durability": 6, "fire_noise": 2},
	"shotgun": {"category": &"equipment", "kind": &"weapon", "label": "산탄총", "is_firearm": true, "durability": 3, "max_durability": 3, "fire_noise": 3},
	"hunting_rifle": {"category": &"equipment", "kind": &"weapon", "label": "사냥용 소총", "is_firearm": true, "durability": 4, "max_durability": 4, "fire_noise": 3},
	"ammo_box": {"category": &"tool", "kind": &"ammo", "label": "탄약 상자"},
	"mutation_sample": {"category": &"general", "kind": &"clue", "label": "변이 샘플"},
	"culture_reagent": {"category": &"general", "kind": &"clue", "label": "배양 시약"},
}

# 타일 이벤트 마커에 배정되는 맵 이벤트 가운데 처음부터 있던 10종. 나머지와 장면·사정은 event_pack.gd에 있고, 새 이벤트도 거기에 더한다. 선택지 형식은 EventChoices에 적혀 있다.
# - threat: 타일 정보창·마커에 쓰는 예상 위협도(low/medium/high)
# - choices: 화면에 나오는 순서. 피할 수 없는 상황은 1개, 보통 2개, 물건으로 다른 길이 열리면 3개 이상이다.
# - 피할 수 있는 이벤트에는 비용이 없는 선택지가 꼭 하나 있다. 가진 것이 하나도 없어도 막히지 않는다.
# - gamble은 큰 도박이다. 판정 목표(dc)와 실패 손해(fail)를 따로 갖고, 비용과 보상이 모두 크다. 실패하면 싸우는 적은 그 이벤트의 EVENT_CHECKS와 같아야 한다.
# - 상자를 여는 선택지에는 아주 드물게 함정(trap)이 있다. 확률은 화면에 적지 않는다.
# V2-20 이동 중 스폰
const MOVE_SPAWN_BASE_CHANCE: float = 0.25
const MOVE_SPAWN_ROAD_BONUS: float = 0.05
const MOVE_SPAWN_TRACES_BONUS: float = 0.05 # 흔적이 한도의 절반 이상일 때
const MOVE_SPAWN_FIRST_DAY: int = 2
const NO_COORD: Vector2i = Vector2i(999999, 999999)
const EVENT_THREAT_LABELS: Dictionary = {&"low": "낮음", &"medium": "보통", &"high": "높음"}
const HARDCORE_TRAP_MULT: float = 2.0 # 하드코어에서만 함정이 잦아진다
const TRAP_CHANCE_MAX: float = 0.15
const EVENT_APPROACH_FAIL_MULT: float = 2.0 # 판정에 성공하면 적이 오지 않고, 실패하면 확률이 두 배가 된다

# STAT-03 판정: 주사위(1~6) + 스탯 + 가진 아이템 중 가장 큰 보정 1개 >= dc 이면 풀 보상. check가 true인 선택지에서 굴린다.
# fail: keep = 실패해도 남는 보상 순번(cards 다음에 pool), hp/stress/infection = 추가로 더해지는 손해, noise = 실패했을 때의 소음 단계(고를 때의 단계보다 클 때만 바뀐다), enemy = 바로 전투하는 적
static var EVENT_CHECKS: Dictionary = EventPack.merge_field(BASE_EVENT_CHECKS, "check")
const BASE_EVENT_CHECKS: Dictionary = {
	&"supply_cache": {"stat": "investigation", "dc": 7, "items": {"crowbar": 2, "lockpick": 2, "multitool": 2}, "fail": {"keep": [0], "noise": 1}},
	&"noise_trap": {"stat": "finesse", "dc": 6, "items": {"lockpick": 3, "knife": 2, "scrap_knife": 1}, "fail": {"keep": [], "hp": -4, "noise": 2}},
	&"radio_clue": {"stat": "investigation", "dc": 8, "items": {"scrap_metal": 1, "duct_tape": 2}, "fail": {"keep": [0], "stress": 8, "noise": 2}},
	&"abandoned_car": {"stat": "strength", "dc": 8, "items": {"crowbar": 3, "axe": 2, "iron_pipe": 2, "rope": 1}, "fail": {"keep": [0], "hp": -3, "noise": 1}},
	&"checkpoint": {"stat": "agility", "dc": 8, "items": {"smoke_bomb": 2, "knife": 1}, "fail": {"keep": [1], "enemy": &"raider", "enemy_label": "약탈자"}},
	&"hunting_trail": {"stat": "agility", "dc": 7, "items": {"snare": 3, "spear": 1}, "fail": {"keep": [0], "enemy": &"feral_dog", "enemy_label": "야생 들개"}},
	&"shrine_camp": {"stat": "willpower", "dc": 6, "items": {"torch": 2, "chocolate": 1, "flashlight": 1}, "fail": {"keep": [1], "stress": 6, "infection": 2}},
	&"well_spring": {"stat": "agility", "dc": 7, "items": {"rope": 3}, "fail": {"keep": [0], "hp": -6}},
	&"signal_flare": {"stat": "finesse", "dc": 6, "items": {"flint": 1, "matches": 2}, "fail": {"keep": [0], "hp": -3, "noise": 1}},
	&"abandoned_bike": {"stat": "agility", "dc": 7, "items": {}, "fail": {"keep": [], "hp": -8, "noise": 2}},
	&"guard_post": {"stat": "investigation", "dc": 6, "items": {"torch": 2, "crowbar": 2}, "fail": {"keep": [0], "hp": -2, "noise": 1}},
	&"quarantine_crate": {"stat": "medicine", "dc": 7, "items": {"medkit": 3, "antibiotics": 2, "bandage": 1}, "fail": {"keep": [1], "hp": -2, "infection": 6}},
}
const EVENT_HOOK_BONUS: int = 2 # 갈고리 밧줄은 민첩·손재주 판정 어디에나 도움이 된다
const EVENT_STAT_LABELS: Dictionary = {"strength": "근력", "agility": "민첩", "investigation": "조사", "medicine": "의술", "finesse": "손재주", "willpower": "정신력"}

# 특정 지형에만 어울리는 이벤트. 여기 없는 이벤트는 어디에나 나온다.
static var EVENT_TERRAINS: Dictionary = EventPack.merge_field(BASE_EVENT_TERRAINS, "terrains")
const BASE_EVENT_TERRAINS: Dictionary = {
	&"abandoned_car": [&"plain", &"farmland", &"ruins", &"city", &"wasteland"],
	&"checkpoint": [&"plain", &"farmland", &"ruins", &"city", &"wasteland"],
	&"abandoned_bike": [&"plain", &"farmland", &"ruins", &"city", &"wasteland"],
	&"hunting_trail": [&"plain", &"farmland", &"forest", &"hill", &"marsh"],
	&"shrine_camp": [&"plain", &"farmland", &"forest", &"hill"],
	&"well_spring": [&"plain", &"farmland", &"forest", &"hill", &"ruins"],
}

const EVENT_TRUNK_TRAP: Dictionary = {"chance": 0.06, "hp": -14, "noise": 1, "text": "트렁크 안쪽에 묶어 둔 쇠 덫이 튀어 올랐습니다."}
const EVENT_GAS_TRAP: Dictionary = {"chance": 0.08, "hp": -10, "infection": 8, "text": "터진 약병에서 독한 증기가 뿜어져 나왔습니다."}

static var MAP_EVENTS: Dictionary = EventPack.merge_events(BASE_MAP_EVENTS)
const BASE_MAP_EVENTS: Dictionary = {
	# 황금 상자는 뽑기에 들지 않고 HexGrid._try_place_golden_chest가 따로 놓는다. 비용도 함정도 없이 늘 좋은 물건과 유물을 준다
	&"golden_chest": {
		"id": &"golden_chest",
		"title": "황금 상자",
		"description": "흙더미 사이에서 금빛 상자가 반짝입니다. 자물쇠도 함정도 없습니다. 운이 아주 좋은 날입니다.",
		"weight": 0,
		"threat": &"low",
		"choices": {
			&"safe": {"label": "황금 상자를 연다", "reward": {"cards": ["medkit", "ammo_box", "energy_drink"], "pool": ["shotgun", "hunting_rifle", "mutation_sample"]}, "relic": 1.0, "relic_tier": &"rare"},
		},
	},
	&"abandoned_bike": {
		"id": &"abandoned_bike",
		"title": "버려진 자전거",
		"description": "바퀴가 휜 자전거가 길가에 쓰러져 있습니다. 잘만 하면 걷는 수고를 덜 수 있습니다.",
		"weight": 14,
		"threat": &"low",
		"art_path": "res://art/items/card_scrap_metal.png",
		"choices": {
			&"repair": {"label": "바퀴를 고쳐 타고 간다", "items": {"duct_tape": 1, "scrap_metal": 1}, "items_any": 1, "effect": {"ap": 2}},
			&"risky": {"label": "휜 채로 타고 달린다", "check": true, "effect": {"ap": 1, "noise": 1}, "reward": {"cards": ["water_bottle"]}},
			&"strip": {"label": "쓸 만한 부품을 떼어 낸다", "effect": {"hp": -2}, "reward": {"cards": ["scrap_metal"], "pool": ["rope", "duct_tape"]}},
			&"safe": {"label": "그냥 지나간다"},
		},
	},
	&"guard_post": {
		"id": &"guard_post",
		"title": "빈 초소",
		"description": "바람이 들지 않는 작은 초소에 담요와 낡은 선반이 남아 있습니다.",
		"weight": 12,
		"threat": &"low",
		"art_path": "res://art/pois/card_checkpoint.png",
		"choices": {
			&"nap": {"label": "문을 걸고 잠깐 눈을 붙인다", "effect": {"ap": 1, "stress": -10}, "approach": 0.20},
			&"risky": {"label": "선반을 샅샅이 뒤진다", "check": true, "effect": {"hp": -2, "noise": 1}, "reward": {"cards": ["matches"], "pool": ["energy_drink", "hand_pump", "torch"]}, "relic": 0.10},
			&"safe": {"label": "그냥 지나간다"},
		},
	},
	&"supply_cache": {
		"id": &"supply_cache",
		"title": "보급품 캐시",
		"description": "무너진 창고 틈에 보급 상자가 보입니다. 잔해를 치워야 열 수 있고, 누가 손댄 흔적도 있습니다.",
		"weight": 30,
		"threat": &"medium",
		"choices": {
			&"risky": {
				"label": "열어본다", "check": true, "effect": {"hp": -5, "noise": 1},
				"reward": {"cards": ["bandage", "canned_food"], "pool": ["water_bottle", "ration_pack", "medkit", "knife"]}, "relic": 0.20, "approach": 0.45,
				"trap": {"chance": 0.05, "hp": -16, "noise": 1, "text": "뚜껑에 걸린 철사가 끊어지며 못이 튀었습니다."},
			},
			&"safe": {"label": "열어보지 않는다"},
		},
	},
	&"noise_trap": {
		"id": &"noise_trap",
		"title": "소음 함정",
		"description": "발목에 철사가 걸렸습니다. 조금만 당겨도 매달린 깡통이 쏟아질 것 같습니다.",
		"weight": 15,
		"threat": &"medium",
		"choices": {
			&"risky": {
				"label": "숨을 죽이고 철사를 푼다", "forced": true, "check": true, "effect": {"stress": 5}, # 피할 수 없으니 체력을 비용으로 두지 않는다. 체력 1이면 성공해도 쓰러진다
				"reward": {"cards": ["snare"]},
			},
		},
	},
	&"radio_clue": {
		"id": &"radio_clue",
		"title": "비상 무전",
		"description": "잡음 섞인 비상 무전 신호가 잡힙니다.",
		"weight": 18,
		"threat": &"low",
		"choices": {
			&"risky": {
				"label": "응답을 보낸다", "check": true, "effect": {"noise": 2},
				"reward": {"cards": ["radio_clue", "chocolate"], "pool": ["signal_flare", "smoke_bomb", "ammo_box"]}, "relic": 0.20,
			},
			&"repair": {
				"label": "안테나를 고쳐 조용히 교신한다", "items": {"duct_tape": 1}, "effect": {"noise": 1},
				"reward": {"cards": ["radio_clue", "chocolate"], "pool": ["signal_flare"]}, "relic": 0.25,
			},
			&"safe": {"label": "듣기만 하고 받아 적는다", "reward": {"cards": ["radio_clue"]}},
		},
	},
	&"abandoned_car": {
		"id": &"abandoned_car",
		"title": "방치 차량",
		"description": "문이 반쯤 열린 차량이 길가에 버려져 있습니다. 잠긴 트렁크에서 무언가 덜그럭거립니다.",
		"weight": 22,
		"threat": &"medium",
		"art_path": "res://art/items/card_crowbar.png",
		"choices": {
			&"risky": {
				"label": "트렁크를 힘으로 연다", "check": true, "effect": {"hp": -5, "noise": 2},
				"reward": {"cards": ["duct_tape", "scrap_metal"], "pool": ["crowbar", "axe", "torch"]}, "relic": 0.10, "trap": EVENT_TRUNK_TRAP, "approach": 0.15},
			&"pry": {
				"label": "지렛대로 조용히 연다", "needs": {"crowbar": 1}, "effect": {"noise": 1, "ap": 1},
				"reward": {"cards": ["duct_tape", "scrap_metal", "flashlight"], "pool": ["rope", "matches", "scrap_metal"]}, "trap": EVENT_TRUNK_TRAP,
			},
			&"gamble": {
				"label": "차를 통째로 뜯어낸다", "check": true, "dc": 11, "effect": {"hp": -20, "ap": -1, "noise": 3},
				"reward": {"cards": ["ammo_box", "duct_tape", "scrap_metal"], "pool": ["pistol", "shotgun", "hunting_rifle", "medkit"]}, "relic": 0.25,
				"fail": {"keep": [2], "hp": -10, "noise": 3}, "approach": 0.30},
			&"safe": {"label": "열지 않고 겉만 살핀다", "reward": {"cards": ["scrap_metal"]}},
		},
	},
	&"checkpoint": {
		"id": &"checkpoint",
		"title": "검문소 잔해",
		"description": "바리케이드 너머로 인기척이 납니다.",
		"weight": 16,
		"threat": &"high",
		"art_path": "res://art/pois/card_checkpoint.png",
		"choices": {
			&"risky": {
				"label": "안쪽 막사로 숨어든다", "check": true, "effect": {"hp": -5, "stress": 6, "noise": 1},
				"reward": {"cards": ["medkit", "ration_pack"]}, "relic": 0.20,
			},
			&"trade": {"label": "먹을 것을 건네고 바꾼다", "items": {"dried_meat": 1, "cooked_meat": 1, "canned_food": 1, "ration_pack": 1}, "items_any": 1, "reward": {"cards": ["medkit"]}},
			&"gamble": {
				"label": "잠긴 무기고를 턴다", "check": true, "dc": 8, "effect": {"hp": -4, "stress": 12, "ap": -1, "noise": 1},
				"reward": {"cards": ["ammo_box", "medkit", "ration_pack"], "pool": ["pistol", "shotgun", "hunting_rifle"]}, "relic": 0.30,
				"fail": {"keep": [], "hp": -12, "noise": 2, "enemy": &"raider", "enemy_label": "약탈자"},
			},
			&"safe": {"label": "바깥 초소만 훑고 돌아간다", "reward": {"cards": ["bandage"]}},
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
			&"risky": {"label": "끝까지 쫓는다", "check": true, "effect": {"hp": -5}, "reward": {"cards": ["dried_meat", "dried_meat"]}},
			&"gamble": {
				"label": "굴속까지 쫓아 들어간다", "check": true, "dc": 10, "effect": {"ap": -1},
				"reward": {"cards": ["dried_meat", "dried_meat", "dried_meat", "hide", "hide"], "pool": ["winter_coat", "hunting_rifle", "axe"]}, "relic": 0.20,
				"fail": {"keep": [], "hp": -12, "enemy": &"feral_dog", "enemy_label": "야생 들개"},
			},
			&"ambush": {"label": "덫을 놓고 기다린다", "needs": {"snare": 1}, "effect": {"ap": -1, "traces": 1}, "reward": {"cards": ["dried_meat", "dried_meat"]}},
			&"safe": {"label": "주변만 가볍게 둘러본다", "reward": {"cards": ["wild_berry"]}},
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
			&"risky": {"label": "남은 짐을 뒤진다", "check": true, "effect": {"stress": 5, "infection": 3}, "reward": {"cards": ["matches", "cloth"], "pool": ["torch", "canned_food", "tent"]}, "relic": 0.15, "approach": 0.10},
			&"fire": {"label": "모닥불을 되살려 쉰다", "items": {"branch": 1, "@fire": 1}, "effect": {"hp": 10, "traces": 1}},
			&"safe": {"label": "잠시 숨을 고른다"},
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
			&"risky": {"label": "우물 안으로 내려간다", "check": true, "effect": {"hp": -5, "infection": 4}, "reward": {"cards": ["water_bottle", "purification_tablet"], "pool": ["water_bottle", "rope", "grappling_hook"]}},
			&"bucket": {"label": "밧줄로 두레박을 내린다", "needs": {"rope": 1}, "effect": {"hp": -2}, "reward": {"cards": ["water_bottle"]}},
			&"safe": {"label": "고인 윗물만 떠 마신다", "effect": {"thirst": 15, "infection": 1}},
		},
	},
	&"signal_flare": {
		"id": &"signal_flare",
		"title": "구조대 상자",
		"description": "구조대 표식이 찍힌 상자 옆에 신호 발사기가 놓여 있습니다.",
		"weight": 14,
		"threat": &"medium",
		"art_path": "res://assets/events/event_signal.png",
		"choices": {
			&"open": {
				"label": "상자를 열어본다", "effect": {"hp": -1}, "reward": {"cards": ["signal_flare"]},
				"trap": {"chance": 0.03, "hp": -10, "stress": 4, "text": "상자 안의 화약이 손 앞에서 터졌습니다."},
			},
			&"risky": {
				"label": "발사기로 신호를 쏜다", "check": true, "effect": {"noise": 2},
				"reward": {"cards": ["radio_clue", "ration_pack"]}, "relic": 0.15,
			},
			&"gamble": {
				"label": "신호탄을 모두 쏘아 보급을 부른다", "check": true, "dc": 8, "effect": {"hp": -4, "stress": 6, "noise": 3},
				"reward": {"cards": ["ration_pack", "medkit", "ammo_box", "antibiotics"], "pool": ["ration_pack", "syringe", "pistol"]}, "relic": 0.25,
				"fail": {"keep": [0], "hp": -8, "noise": 1},
			},
			&"safe": {"label": "열어보지 않는다"},
		},
	},
	&"quarantine_crate": {
		"id": &"quarantine_crate",
		"title": "구호품 낙하",
		"description": "격리 표식이 붙은 구호품 상자가 낙하산에 걸려 있습니다. 봉인 틈에서 시큼한 냄새가 납니다.",
		"weight": 14,
		"threat": &"high",
		"art_path": "res://assets/events/event_cache.png",
		"choices": {
			&"risky": {
				"label": "봉인을 뜯고 열어본다", "check": true, "effect": {"hp": -5, "infection": 8, "noise": 1},
				"reward": {"cards": ["antibiotics", "medkit"]}, "relic": 0.20, "trap": EVENT_GAS_TRAP,
			},
			&"gamble": {
				"label": "맨손으로 냉장함까지 부순다", "check": true, "dc": 8, "effect": {"hp": -8, "infection": 14, "noise": 2},
				"reward": {"cards": ["medkit", "antibiotics", "syringe", "antibiotics"], "pool": ["medkit", "syringe", "ration_pack"]}, "relic": 0.30, "trap": EVENT_GAS_TRAP,
				"fail": {"keep": [1], "hp": -8, "infection": 10},
			},
			&"clean": {
				"label": "소독하고 천천히 연다", "items": {"disinfectant": 1}, "effect": {"hp": -2, "infection": 2, "noise": 1},
				"reward": {"cards": ["antibiotics", "medkit"]}, "trap": EVENT_GAS_TRAP,
			},
			&"safe": {"label": "열어보지 않는다"},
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
const EXTRA_COUNTS: Array[int] = [2, 3] # 관리자 화면에서 확률을 줄 수 있는, 한 번에 나오는 개수
## 한 번에 2개, 3개 나올 확률(%). "표/장소"마다 {물건: {개수: 확률}}. 적지 않은 물건은 늘 1개다
const DROP_COUNTS: Dictionary = {
	"deep/hospital": {"antibiotics": {2: 10}, "medkit": {2: 10}, "painkiller": {2: 10}, "syringe": {2: 10}},
	"deep/junkyard": {"cloth": {2: 10, 3: 10}, "duct_tape": {2: 10, 3: 10}, "empty_bottle": {2: 10}, "scrap_metal": {2: 10, 3: 10}},
	"deep/military_base": {"pistol": {2: 10}, "ration_pack": {2: 10}},
	"forage/city": {"antibiotics": {2: 10}, "canned_food": {2: 10}, "duct_tape": {2: 10}},
	"forage/farmland": {"wild_berry": {2: 15, 3: 5}},
	"forage/forest": {"branch": {2: 20}},
	"forage/hill": {"wild_herb": {2: 20}},
	"poi/lab": {"book": {2: 10}},
	"poi/supply_post": {"smoke_bomb": {2: 10, 3: 5}},
	"poi/tent": {"dried_meat": {2: 5}},
	"poi/windmill": {"rope": {2: 10}},
	"special/ancient_grove": {"wild_berry": {2: 50, 3: 50}},
	"special/contaminated_zone": {"polluted_water": {2: 10}},
	"special/hospital": {"antibiotics": {2: 10}, "bandage": {2: 10}, "disinfectant": {2: 10}, "painkiller": {2: 10}},
	"special/junkyard": {"cloth": {2: 10}, "empty_bottle": {2: 10}, "scrap_metal": {2: 20, 3: 10}},
	"special/military_base": {"pistol": {2: 10}, "playing_cards": {2: 10}, "smoke_bomb": {2: 10}},
	"special/raider_village": {"canned_food": {2: 10}, "knife": {2: 10}},
}
const FORAGE_TABLE: Dictionary = {
	&"plain": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 0,
		"drops": [
			{"id": "branch", "weight": 10, "tags": ["재료"]},
			{"id": "wild_herb", "weight": 30, "tags": ["식량", "의약품"]},
			{"id": "cloth", "weight": 15, "tags": ["재료"]},
			{"id": "wild_berry", "weight": 18, "tags": ["식량", "일회용"]},
		],
	},
	&"forest": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 0,
		"drops": [
			{"id": "branch", "weight": 65, "tags": ["재료"]},
			{"id": "wild_berry", "weight": 30, "tags": ["식량", "일회용"]},
			{"id": "rope", "weight": 15, "tags": ["재료"]},
		],
	},
	&"hill": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 0,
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
		"traces": 0,
		"drops": [
			{"id": "wild_herb", "weight": 45, "tags": ["식량", "의약품"]},
			{"id": "wild_berry", "weight": 20, "tags": ["식량", "일회용"]},
			{"id": "branch", "weight": 20, "tags": ["재료"]},
			{"id": "water_bottle", "weight": 15, "tags": ["식량", "수분"]},
			{"id": "empty_bottle", "weight": 10, "tags": ["재료"]},
		],
	},
	&"ruins": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 1,
		"drops": [
			{"id": "scrap_metal", "weight": 35, "tags": ["재료"]},
			{"id": "cloth", "weight": 25, "tags": ["재료"]},
			{"id": "rope", "weight": 15, "tags": ["재료"]},
			{"id": "duct_tape", "weight": 10, "tags": ["재료"]},
			{"id": "canned_food", "weight": 16, "tags": ["식량", "일회용"]},
			{"id": "bandage", "weight": 7, "tags": ["의약품", "일회용"]},
			{"id": "matches", "weight": 8, "tags": ["도구"]},
			{"id": "axe", "weight": 5, "tags": ["무기", "장비"]},
			{"id": "iron_pipe", "weight": 6, "tags": ["무기", "장비"]},
		],
	},
	&"farmland": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 0,
		"drops": [
			{"id": "wild_berry", "weight": 55, "tags": ["식량", "일회용"]},
			{"id": "wild_herb", "weight": 20, "tags": ["식량", "의약품"]},
			{"id": "canned_food", "weight": 10, "tags": ["식량", "일회용"]},
		],
	},
	&"city": {
		"forageable": true,
		"ap_cost": 1,
		"traces": 2,
		"drops": [
			{"id": "bandage", "weight": 16, "tags": ["의약품", "일회용"]},
			{"id": "canned_food", "weight": 22, "tags": ["식량", "일회용"]},
			{"id": "syringe", "weight": 8, "tags": ["의약품", "일회용"]},
			{"id": "antibiotics", "weight": 7, "tags": ["의약품", "일회용"]},
			{"id": "medkit", "weight": 5, "tags": ["의약품", "일회용"]},
			{"id": "flashlight", "weight": 5, "tags": ["도구"]},
			{"id": "multitool", "weight": 5, "tags": ["도구"]},
			{"id": "crowbar", "weight": 10, "tags": ["도구"]},
			{"id": "lockpick", "weight": 8, "tags": ["도구"]},
			{"id": "duct_tape", "weight": 10, "tags": ["재료"]},
			{"id": "grappling_hook", "weight": 5, "tags": ["도구", "도하"]},
		],
	},
	&"lake": {
		"forageable": false,
		"ap_cost": -1,
		"traces": 0,
		"drops": [],
	},
	&"wasteland": {
		"forageable": false,
		"ap_cost": -1,
		"traces": 0,
		"drops": [],
	},
	&"mountain": {
		"forageable": false,
		"ap_cost": -1,
		"traces": 0,
		"drops": [],
	},
	&"water": {
		"forageable": false,
		"ap_cost": -1,
		"traces": 0,
		"drops": [],
	},
	&"river": {
		"forageable": false,
		"ap_cost": -1,
		"traces": 0,
		"drops": [],
	},
}

# v0.3.3: POI별 개연성 보급 드롭 테이블 (주택가·폐가=통조림/생활용품/기본 의약품, 텐트=야영 보급, 초소=군/의료 보급)
const POI_DROP_TABLES: Dictionary = {
	&"house": [
		{"id": "canned_food", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "bandage", "weight": 10, "tags": ["의약품", "일회용"]},
		{"id": "painkiller", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "water_bottle", "weight": 10, "tags": ["수분", "용기"]},
		{"id": "duct_tape", "weight": 5, "tags": ["재료", "수리"]},
		{"id": "matches", "weight": 12, "tags": ["도구"]},
		{"id": "energy_drink", "weight": 6, "tags": ["식량", "일회용"]},
		{"id": "flashlight", "weight": 6, "tags": ["도구"]},
		{"id": "leather_vest", "weight": 4, "tags": ["장비"]},
		{"id": "chocolate", "weight": 6, "tags": ["식량", "일회용"]},
		{"id": "coffee", "weight": 4, "tags": ["식량", "일회용"]},
		{"id": "book", "weight": 4, "tags": ["기호품"]},
	],
	&"tent": [
		{"id": "matches", "weight": 15, "tags": ["도구"]},
		{"id": "dried_meat", "weight": 20, "tags": ["식량", "일회용"]},
		{"id": "water_bottle", "weight": 20, "tags": ["수분", "용기"]},
		{"id": "bandage", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "rope", "weight": 15, "tags": ["재료"]},
		{"id": "knife", "weight": 25, "tags": ["무기", "장비"]},
		{"id": "compass", "weight": 6, "tags": ["도구"]},
		{"id": "chocolate", "weight": 5, "tags": ["식량", "일회용"]},
		{"id": "playing_cards", "weight": 4, "tags": ["기호품"]},
	],
	&"supply_post": [
		{"id": "canned_food", "weight": 25, "tags": ["식량", "일회용"]},
		{"id": "medkit", "weight": 20, "tags": ["의약품", "일회용"]},
		{"id": "water_bottle", "weight": 20, "tags": ["수분", "용기"]},
		{"id": "antibiotics", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "smoke_bomb", "weight": 15, "tags": ["전투", "일회용"]},
		{"id": "syringe", "weight": 10, "tags": ["의약품", "일회용"]},
		{"id": "energy_drink", "weight": 10, "tags": ["식량", "일회용"]},
		{"id": "helmet", "weight": 5, "tags": ["장비"]},
		{"id": "binoculars", "weight": 5, "tags": ["도구"]},
		{"id": "chocolate", "weight": 6, "tags": ["식량", "일회용"]},
		{"id": "coffee", "weight": 5, "tags": ["식량", "일회용"]},
	],
	&"windmill": [
		{"id": "hand_pump", "weight": 10, "tags": ["도구"]},
		{"id": "rope", "weight": 45, "tags": ["재료"]},
		{"id": "branch", "weight": 20, "tags": ["재료"]},
		{"id": "axe", "weight": 12, "tags": ["무기", "장비"]},
		{"id": "duct_tape", "weight": 10, "tags": ["재료", "수리"]},
		{"id": "scrap_metal", "weight": 10, "tags": ["재료"]},
	],
	&"lab": [
		{"id": "antibiotics", "weight": 30, "tags": ["의약품", "일회용"]},
		{"id": "syringe", "weight": 30, "tags": ["의약품", "일회용"]},
		{"id": "disinfectant", "weight": 25, "tags": ["의약품", "일회용"]},
		{"id": "painkiller", "weight": 15, "tags": ["의약품", "일회용"]},
		{"id": "book", "weight": 30, "tags": ["기호품"]},
		{"id": "culture_reagent", "weight": 5, "tags": ["의약품", "재료"]},
		{"id": "energy_drink", "weight": 20, "tags": ["식량", "일회용"]},
		{"id": "winter_coat", "weight": 2, "tags": ["장비"]},
	],
	&"cave": [
		{"id": "flint", "weight": 30, "tags": ["도구", "재료"]},
		{"id": "stone", "weight": 40, "tags": ["재료"]},
		{"id": "torch", "weight": 20, "tags": ["도구"]},
		{"id": "rope", "weight": 15, "tags": ["재료"]},
		{"id": "grappling_hook", "weight": 10, "tags": ["도구", "도하"]},
		{"id": "matches", "weight": 10, "tags": ["도구"]},
		{"id": "signal_flare", "weight": 10, "tags": ["전투", "신호", "일회용"]},
	],
}

# ==============================================================================
# 상태 필드
# ==============================================================================
var _hex_grid: HexGrid = null
var _game_state: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var traces: int = 0:
	set(value):
		traces = value
		_share_traces()
var traces_limit: int = TRACES_LIMIT


func _init(hex_grid: HexGrid = null, game_state: Node = null, rng_seed: int = -1) -> void:
	set_hex_grid(hex_grid)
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
	_share_traces()


## 지도의 예상 경로가 흔적을 따라올 약탈자까지 보여 주게 한다.
func _share_traces() -> void:
	if _hex_grid != null:
		_hex_grid.tracked_traces = traces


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
## 규칙이 읽는 표. 관리자 화면에서 바꾼 값이 있으면 덮어쓴 표가 나온다.
static func get_map_events() -> Dictionary:
	return Tuning.table("event", MAP_EVENTS)


## 장면마다 정해진 물건 후보를 쓰는지. 관리자 화면에서 이 이벤트의 후보를 바꿨으면 바꾼 후보만 나온다.
static func uses_scene_pools(event_id: StringName) -> bool:
	return Tuning.get_value("event/%s/choices/risky/reward/pool" % event_id, null) == null


static func get_event_checks() -> Dictionary:
	return Tuning.table("check", EVENT_CHECKS)


static func get_default_count_chance(source: String, item_id: String, count: int) -> int:
	return int(((DROP_COUNTS.get(source, {}) as Dictionary).get(item_id, {}) as Dictionary).get(count, 0))


## 이 물건이 한 번에 몇 개 나오는지 정한다. 기본 확률은 DROP_COUNTS이고 관리자 화면에서 바꾼다. 둘의 합이 100을 넘으면 많은 쪽이 먼저다.
## source = "표/장소". 확률이 없는 물건은 난수를 쓰지 않는다.
func roll_drop_count(source: String, item_id: String) -> int:
	var chances: Array = EXTRA_COUNTS.map(func(count: int) -> int: return int(Tuning.get_value("count/%s/%s/%d" % [source, item_id, count], get_default_count_chance(source, item_id, count))))
	if chances.max() <= 0:
		return 1
	var roll: int = _rng.randi_range(1, 100)
	for i: int in range(EXTRA_COUNTS.size() - 1, -1, -1):
		if roll <= chances[i]:
			return EXTRA_COUNTS[i]
		roll -= chances[i]
	return 1


## 뽑은 물건과 같은 물건을 개수 확률만큼 늘려 돌려준다. 첫 장은 뽑은 카드 그대로다.
func _expand_drop(card: Dictionary, source: String) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if card.is_empty(): # 모든 비중이 0인 표
		return cards
	for i: int in range(roll_drop_count(source, str(card.get("id", "")))):
		cards.append(card if i == 0 else card.duplicate(true))
	return cards


static func _get_loot_source(terrain: StringName, poi_type: StringName) -> String:
	if SpecialTiles.DROPS.has(poi_type):
		return "special/%s" % poi_type
	return "poi/%s" % poi_type if POI_DROP_TABLES.has(poi_type) else "forage/%s" % terrain


static func get_forage_table() -> Dictionary:
	return Tuning.table("forage", FORAGE_TABLE)


static func get_poi_table() -> Dictionary:
	return Tuning.table("poi", POI_DROP_TABLES)


static func get_special_drops() -> Dictionary:
	return Tuning.table("special", SpecialTiles.DROPS)


func get_forage_config(terrain: StringName) -> Dictionary:
	if not get_forage_table().has(terrain):
		return {}
	return (get_forage_table()[terrain] as Dictionary).duplicate(true)


func is_terrain_forageable(terrain: StringName) -> bool:
	if not get_forage_table().has(terrain):
		return false
	var config: Dictionary = get_forage_table()[terrain] as Dictionary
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
	if not get_forage_table().has(terrain):
		return -1
	return int((get_forage_table()[terrain] as Dictionary).get("ap_cost", -1))


## 야외에서 손으로 하는 채집은 흔적이 남지 않고, 건물을 뒤지는 폐허와 도시만 남는다. 날짜와는 상관없다.
func get_forage_traces(terrain: StringName) -> int:
	return int((get_forage_table()[terrain] as Dictionary)["traces"]) if get_forage_table().has(terrain) else 0


## 이 칸에서 한 번 채집할 때 실제로 쌓이는 흔적 (특수 타일의 조용한 수색, 도로 보너스 포함).
func get_tile_forage_traces(coord: Vector2i) -> int:
	if _hex_grid == null:
		return 0
	var is_quiet_search: bool = not _hex_grid.get_special_type(coord).is_empty() and _hex_grid.get_remaining_drop_count(coord) > 0
	var gain: int = SpecialTiles.SEARCH_TRACES if is_quiet_search else get_forage_traces(_hex_grid.get_terrain(coord))
	return gain + (ROAD_TRACES if gain > 0 and _is_connected_road(coord) else 0)


## 일차에 따른 위협 단계와 그 단계의 규칙, 이벤트 확률 보너스를 돌려준다.
## 이벤트 보너스는 단계와 따로 2일차와 4일차에 오른다. 단계를 늦춰도 이벤트가 줄지 않게 하려는 것이다.
static func get_day_scaling(day: int) -> Dictionary:
	var d: int = maxi(1, day)
	var start_days: Dictionary = Tuning.table("scaling", DAY_SCALING)["start_day"]
	var scaling: Dictionary = {
		"day": d,
		"tier": SCALING_TIER_CALM,
		"tier_label": "평온",
		"flee_decay_penalty": 0,
		"event_chance_bonus": 0.20 if d >= 4 else (0.10 if d >= 2 else 0.0),
		"noise_trap_weight_bonus": 0,
	}
	if d >= int(start_days["crisis"]):
		scaling.merge({"tier": SCALING_TIER_CRISIS, "tier_label": "위기", "flee_decay_penalty": 1, "noise_trap_weight_bonus": 30}, true)
	elif d >= int(start_days["alert"]):
		scaling.merge({"tier": SCALING_TIER_ALERT, "tier_label": "경계", "flee_decay_penalty": 1, "noise_trap_weight_bonus": 15}, true)
	return scaling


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


## 지도에 마커로 보이지 않아도 이동·채집 중 랜덤으로 마주칠 수 있는 이벤트 기본 목록.
## 건물·고정 시설 성격의 이벤트는 지도 마커 전용(allow_random=0)으로 분리하며, 관리자 화면에서 이벤트별로 바꿀 수 있다.
const RANDOM_EVENT_IDS: Array[StringName] = [
	&"supply_cache", &"noise_trap", &"radio_clue", &"hunting_trail",
	&"signal_flare", &"quarantine_crate", &"wounded_stranger", &"lost_backpack",
	&"raider_stash", &"stray_dog", &"minefield", &"cry_for_help", &"abandoned_bike",
]

## 이벤트별 기본 개연성 성장 스탯 (선택지에 직접 grow_stat이 없을 때 사용)
const EVENT_DEFAULT_GROWTH_STAT: Dictionary = {
	&"wounded_stranger": "medicine", &"ruined_pharmacy": "medicine", &"quarantine_crate": "medicine",
	&"noise_trap": "finesse", &"minefield": "finesse", &"locked_safe": "finesse",
	&"vending_machine": "finesse", &"abandoned_bike": "finesse", &"crashed_helicopter": "finesse", &"radio_clue": "finesse",
	&"old_mine": "strength",
	&"old_chapel": "willpower", &"shrine_camp": "willpower", &"well_spring": "willpower",
	&"signal_flare": "willpower", &"cry_for_help": "willpower",
	&"stray_dog": "agility",
	&"supply_cache": "investigation", &"lost_backpack": "investigation", &"raider_stash": "investigation",
	&"abandoned_car": "investigation", &"checkpoint": "investigation", &"guard_post": "investigation",
	&"hunting_trail": "investigation", &"greenhouse": "investigation", &"sunken_boat": "investigation",
	&"hunter_stand": "investigation", &"rain_barrel": "investigation", &"golden_chest": "investigation",
}


static func is_event_random_default(event_id: StringName) -> bool:
	return RANDOM_EVENT_IDS.has(event_id)


static func is_event_random_allowed(event_id: StringName) -> bool:
	var ev: Dictionary = get_map_events().get(event_id, {}) as Dictionary
	if ev.has("allow_random"):
		return int(ev["allow_random"]) != 0
	return is_event_random_default(event_id)


static func get_event_weights_for_day(day: int, random_only: bool = false) -> Dictionary:
	var scaling: Dictionary = get_day_scaling(day)
	var trap_bonus: int = int(scaling.get("noise_trap_weight_bonus", 0))
	var weights: Dictionary = {}
	for key: Variant in get_map_events().keys():
		var ev_id: StringName = StringName(key)
		if random_only and not is_event_random_allowed(ev_id):
			continue
		var base_w: int = maxi(0, int((get_map_events()[key] as Dictionary).get("weight", 0)))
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
	if not get_forage_table().has(terrain):
		return result
	var drops_variant: Variant = (get_forage_table()[terrain] as Dictionary).get("drops", [])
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

	if TradeSystem.get_kind(_hex_grid, coord) == TradeSystem.CAMP:
		return &"camp_tile" # 생존자 캠프 칸에서는 물물교환만 한다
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
	defer_card_add: bool = false,
	defer_relic_draft: bool = false
) -> Dictionary:
	if _hex_grid == null:
		forage_rejected.emit(Vector2i.ZERO, &"missing_hex_grid")
		return _make_result(false, &"missing_hex_grid", Vector2i.ZERO, &"", -1, {}, 0)
	return forage_at(_hex_grid.player_coord, allow_overflow, true, game_state_override, defer_card_add, defer_relic_draft)


func forage_at(
	coord: Vector2i,
	allow_overflow: bool = true,
	require_player_on_tile: bool = true,
	game_state_override: Node = null,
	defer_card_add: bool = false,
	defer_relic_draft: bool = false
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
	var terrain_table: Array[Dictionary] = get_drop_table(terrain)
	var poi_table: Array[Dictionary] = get_site_drop_table(coord)
	var has_both_tables: bool = not terrain_table.is_empty() and not poi_table.is_empty()
	var site_table: Array[Dictionary] = poi_table if has_both_tables else get_drop_table_for_coord(coord)
	var rolled_card: Dictionary = _roll_drop_card(terrain, poi_type, luck_pct, site_table)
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
	var traces_gain: int = get_tile_forage_traces(coord)
	var infection_gain: int = int(POI_FORAGE_INFECTION.get(poi_type, SpecialTiles.SEARCH_INFECTION.get(special, 0)))

	# 재방문 타일 채집 확률 판정 실패 시 AP와 흔적은 그대로 들지만 드롭 없음. 그 칸은 비어 다시 뒤질 수 없다
	if success_chance < 1.0 and _rng.randf() > success_chance:
		_gain_action_exp(state, &"forage")
		infection_gain = _add_infection(state, infection_gain)
		var miss_marks: Dictionary = _leave_search_marks(coord, traces_gain, state)
		if _hex_grid.has_method("empty_tile"):
			_hex_grid.call("empty_tile", coord)
		var miss_result: Dictionary = _make_result(false, &"nothing_found", coord, terrain, ap_cost, {}, traces_gain)
		miss_result.merge(miss_marks, true)
		miss_result["card_deferred"] = false
		miss_result["infection_added"] = infection_gain
		miss_result["day"] = current_day
		miss_result["visit_count"] = visit_count
		miss_result["success_chance"] = success_chance
		miss_result["remaining_drops"] = int(_hex_grid.call("get_remaining_drop_count", coord)) if _hex_grid.has_method("get_remaining_drop_count") else -1
		miss_result["depleted"] = true
		forage_rejected.emit(coord, &"nothing_found")
		return miss_result

	if not defer_card_add:
		if not bool(state.call("add_card", rolled_card, allow_overflow)):
			if ap_cost > 0 and state.has_method("restore_ap"):
				state.call("restore_ap", ap_cost, true)
			forage_rejected.emit(coord, &"add_card_failed")
			return _make_result(false, &"add_card_failed", coord, terrain, ap_cost, {}, 0)

	# 유물(낡은 등산 배낭): 한 장 더 담는다. 한도를 넘으면 이동만 막힌다
	var extra_card: Dictionary = {}
	var extra_pct: int = int(state.call("get_relic_effect", "forage_extra_pct")) if state.has_method("get_relic_effect") else 0
	if extra_pct > 0 and _rng.randi_range(1, 100) <= extra_pct:
		extra_card = _roll_drop_card(terrain, poi_type, luck_pct, site_table)
		if extra_card.is_empty() or not bool(state.call("add_card", extra_card, allow_overflow)):
			extra_card = {}

	# 특수 타일은 한 번 훑을 때 1~2번 뽑는다(개수 확률로 더 늘 수 있다). 고대 거목은 늘 2번이고 가끔 유물도 준다
	var bonus_cards: Array[Dictionary] = []
	var found_relic: Dictionary = {}
	var loot_source: String = _get_loot_source(terrain, poi_type)
	for copy: Dictionary in _expand_drop(rolled_card, loot_source).slice(1):
		if defer_card_add or bool(state.call("add_card", copy, allow_overflow)):
			bonus_cards.append(copy)
	# 지형과 미니어처(POI/시설)가 둘 다 있으면 각각 따로 뽑아 합쳐서 준다 (예: 평지 + 오두막)
	if has_both_tables:
		var terrain_card: Dictionary = _roll_drop_card(terrain, &"", luck_pct, terrain_table)
		if not terrain_card.is_empty():
			for copy: Dictionary in _expand_drop(terrain_card, _get_loot_source(terrain, &"")):
				if defer_card_add or bool(state.call("add_card", copy, allow_overflow)):
					bonus_cards.append(copy)
	if is_quiet_search and (special == SpecialTiles.GROVE or _rng.randf() < SpecialTiles.SEARCH_EXTRA_CHANCE):
		var second: Dictionary = _roll_drop_card(terrain, poi_type, luck_pct, site_table)
		for copy: Dictionary in _expand_drop(second, loot_source):
			if defer_card_add or bool(state.call("add_card", copy, allow_overflow)):
				bonus_cards.append(copy)
	var relic_draft: Array = []
	if is_quiet_search and special == SpecialTiles.GROVE and _rng.randf() < SpecialTiles.GROVE_RELIC_CHANCE and state.has_method("grant_relic"):
		found_relic = state.call("grant_relic", SpecialTiles.GROVE_RELIC)
		if found_relic.is_empty():
			if defer_relic_draft and state.has_method("roll_relic_draft"):
				relic_draft = state.call("roll_relic_draft", 3, "", _rng) as Array
			else:
				found_relic = state.call("try_grant_random_relic", 1.0, _rng)

	_gain_action_exp(state, &"forage")
	infection_gain = _add_infection(state, infection_gain)
	var remaining_drops: int = -1
	var tile_depleted: bool = false
	if _hex_grid.has_method("consume_tile_drop"):
		var drop_state: Variant = _hex_grid.call("consume_tile_drop", coord)
		if drop_state is Dictionary:
			remaining_drops = int((drop_state as Dictionary).get("remaining_drops", -1))
			tile_depleted = bool((drop_state as Dictionary).get("depleted", false))
	# 일반 타일(POI·특수 타일 없음)에서 같은 칸에 머물러 연속 채집하면 방문 횟수를 늘려 성공률을 감쇠시킨다
	if poi_type == HexGrid.POI_NONE and special.is_empty() and _hex_grid.has_method("increment_visit_count"):
		_hex_grid.call("increment_visit_count", coord)

	var marks: Dictionary = _leave_search_marks(coord, traces_gain, state)

	forage_succeeded.emit(coord, terrain, rolled_card.duplicate(true), ap_cost, traces_gain)
	var result: Dictionary = _make_result(true, &"", coord, terrain, ap_cost, rolled_card, traces_gain)
	result.merge(marks, true)
	result["card_deferred"] = defer_card_add
	result["extra_card"] = extra_card
	result["bonus_cards"] = bonus_cards
	result["added_relic"] = found_relic
	result["relic_draft"] = relic_draft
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
	return EventRolls.build(StringName(EventRolls.DEEP_PREFIX + _hex_grid.get_special_type(coord)), _resolve_game_state(game_state_override), "심층 수색")


## 성공하면 희귀 표에서 4~6장과 유물 기회, 실패하면 평소 표에서 1장. 성공이든 실패든 소리가 나고, 병원·군부대·마을에서는 적이 나타난다.
## defer_card_add면 카드를 가방에 넣지 않고 cards로만 돌려준다.
func deep_search_tile(coord: Vector2i, game_state_override: Node = null, forced_die: int = 0, defer_card_add: bool = false, defer_relic_draft: bool = false) -> Dictionary:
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

	var worn_tool: Dictionary = {}
	if (check["breakdown"] as Dictionary)["tool_source"] == SpecialTiles.DEEP_WORN_ITEM and state.has_method("wear_tool"):
		worn_tool = state.call("wear_tool", SpecialTiles.DEEP_WORN_ITEM)

	var luck_pct: int = _get_scavenge_luck_pct(state)
	var cards: Array[Dictionary] = []
	if is_success:
		var table: Array[Dictionary] = SpecialTiles.build_drop_table(Tuning.table("deep", SpecialTiles.DEEP_DROPS)[type])
		for i: int in range(_rng.randi_range(SpecialTiles.DEEP_CARDS.x, SpecialTiles.DEEP_CARDS.y)):
			cards.append_array(_expand_drop(_roll_drop_card(terrain, SpecialTiles.to_poi(type), luck_pct, table), "deep/%s" % type))
	else:
		cards.append_array(_expand_drop(_roll_drop_card(terrain, SpecialTiles.to_poi(type), luck_pct), _get_loot_source(terrain, SpecialTiles.to_poi(type))))
	if not defer_card_add:
		for card: Dictionary in cards:
			state.call("add_card", card, true)
	var relic: Dictionary = {}
	var relic_draft: Array = []
	if is_success:
		var deep_relic_chance: float = SpecialTiles.DEEP_RELIC_PER_TIER * int(_hex_grid.get_special_tile(coord)["loot_tier"])
		if defer_relic_draft and state.has_method("roll_relic_draft"):
			if deep_relic_chance > 0.0 and _rng.randf() < deep_relic_chance:
				relic_draft = state.call("roll_relic_draft", 3, "", _rng) as Array
		elif state.has_method("try_grant_random_relic"):
			relic = state.call("try_grant_random_relic", deep_relic_chance, _rng)

	var infection_gain: int = int(SpecialTiles.SEARCH_INFECTION.get(type, 0))
	infection_gain = _add_infection(state, infection_gain)
	add_traces(SpecialTiles.SEARCH_TRACES, coord)
	var spawned: Array[Vector2i] = SpecialTiles.spawn_guards(_hex_grid, coord, _resolve_current_day(state))
	# 지키던 적이 나타나는 곳에서는 소리로 적을 더 부르지 않는다
	var noise: Dictionary = make_noise(SpecialTiles.get_deep_noise(type), coord, &"deep_search", spawned.is_empty(), state)
	if state.has_method("discover_trait"):
		state.call("discover_trait", "deep:%s" % type)
	_hex_grid.grid_changed.emit()
	return {
		"ok": true, "reason": &"", "coord": coord, "special_type": type, "success": is_success, "check": check,
		"cards": cards, "card_deferred": defer_card_add, "added_relic": relic, "relic_draft": relic_draft, "ap_cost": SpecialTiles.DEEP_AP,
		"noise": noise, "traces_added": SpecialTiles.SEARCH_TRACES, "infection_added": infection_gain, "spawned": spawned, "worn_tool": worn_tool,
	}


## 유물까지 따져 실제로 더한 양을 돌려준다.
func _add_infection(state: Node, amount: int) -> int:
	if amount == 0 or state == null or not state.has_method("modify_infection"):
		return amount
	state.call("modify_infection", amount)
	return int(state.call("get_infection_gain", amount)) if state.has_method("get_infection_gain") else amount


func _gain_action_exp(state: Node, action: StringName) -> void:
	var spec: Dictionary = StatGrowth.get_action(action)
	_gain_stat_exp(state, str(spec["stat"]), int(spec["exp"]))


func _gain_stat_exp(state: Node, stat_name: String, amount: int) -> int:
	if state != null and state.has_method("gain_stat_exp"):
		return int(state.call("gain_stat_exp", stat_name, amount))
	return 0


static func _infer_event_choice_growth(event_id: StringName, choice_key: StringName, meta: Dictionary) -> Dictionary:
	var ck: String = String(choice_key).to_lower()
	# 우회·회피·지나가기 선택지는 민첩 경험치 +1
	if ck in ["avoid", "leave", "pass", "ignore", "retreat", "sneak", "quiet", "flee"]:
		return {"stat": "agility", "exp": 1}
	# 힘으로 밀거나 부수는 선택지는 근력 경험치 +2
	if ck.contains("force") or ck.contains("break") or ck.contains("smash") or ck.contains("fight"):
		return {"stat": "strength", "exp": 2}
	# 치료·응급처치 선택지는 의술 경험치 +2
	if ck.contains("heal") or ck.contains("treat") or ck.contains("bandage") or ck.contains("aid"):
		return {"stat": "medicine", "exp": 2}
	# 해제·수리·분해 선택지는 손재주 경험치 +2
	if ck.contains("disarm") or ck.contains("repair") or ck.contains("pick") or ck.contains("dismantle") or ck.contains("hack"):
		return {"stat": "finesse", "exp": 2}
	# 휴식·기도·위로 선택지는 의지 경험치 +2
	if ck.contains("pray") or ck.contains("rest") or ck.contains("calm") or ck.contains("help") or ck.contains("comfort"):
		return {"stat": "willpower", "exp": 2}
	# 그 외는 이벤트 자체의 개연성 스탯 사용
	var default_stat: String = str(EVENT_DEFAULT_GROWTH_STAT.get(event_id, "investigation"))
	if not default_stat.is_empty():
		return {"stat": default_stat, "exp": 2}
	return {}


func get_poi_drop_table(poi_type: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = SpecialTiles.build_drop_table(get_special_drops().get(poi_type, {}))
	if not get_poi_table().has(poi_type):
		return result
	for entry: Variant in (get_poi_table()[poi_type] as Array):
		if entry is Dictionary:
			result.append((entry as Dictionary).duplicate(true))
	return result


## 이 칸의 시설에서 나오는 물건 표. 색 힌트가 있는 집은 그 물건의 가중치가 높다. 시설이 없으면 빈 표.
func get_site_drop_table(coord: Vector2i) -> Array[Dictionary]:
	if _hex_grid == null or not _hex_grid.has_method("get_poi_type"):
		return []
	var poi_type: StringName = _hex_grid.get_poi_type(coord)
	return LootHint.apply(get_poi_drop_table(poi_type), LootHint.get_hint(poi_type, _hex_grid.map_seed, coord))


static func merge_drop_tables(primary: Array[Dictionary], secondary: Array[Dictionary]) -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	var index_by_id: Dictionary = {}
	for source_table: Array[Dictionary] in [primary, secondary]:
		for entry: Dictionary in source_table:
			var item_id: String = str(entry.get("id", ""))
			if item_id.is_empty():
				continue
			if index_by_id.has(item_id):
				var dst: Dictionary = merged[int(index_by_id[item_id])]
				dst["weight"] = int(dst.get("weight", 0)) + maxi(0, int(entry.get("weight", 0)))
				if dst.has("base_weight") or entry.has("base_weight"):
					dst["base_weight"] = int(dst.get("base_weight", dst.get("weight", 0))) + maxi(0, int(entry.get("base_weight", entry.get("weight", 0))))
			else:
				index_by_id[item_id] = merged.size()
				merged.append(entry.duplicate(true))
	return merged


func get_drop_table_for_coord(coord: Vector2i) -> Array[Dictionary]:
	if _hex_grid == null or not _hex_grid.has_tile(coord):
		return []
	var terrain_table: Array[Dictionary] = get_drop_table(_hex_grid.get_terrain(coord))
	var poi_table: Array[Dictionary] = get_site_drop_table(coord)
	if poi_table.is_empty():
		return terrain_table
	return merge_drop_tables(poi_table, terrain_table)


func _pick_weighted_drop(table: Array[Dictionary], total_weight: int) -> Dictionary:
	var roll: int = _rng.randi_range(1, total_weight)
	var cursor: int = 0
	for entry: Dictionary in table:
		cursor += maxi(0, int(entry.get("weight", 0)))
		if roll <= cursor:
			return entry
	return table[0]


## special_table을 주면 시설과 지형의 표 대신 그 표에서 뽑는다 (심층 수색, 색 힌트가 있는 집).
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
		var is_gear: bool = (GameStateScript.infer_equipment_slot({"id": entry["id"]}) == "weapon" or GameStateScript.is_protective({"id": entry["id"]})) and not GameStateScript.is_makeshift(entry["id"])
		var scale: int = gear_pct if is_gear else 100
		entry["base_weight"] = int(entry.get("base_weight", entry.get("weight", 0))) * scale
		entry["weight"] = int(entry.get("weight", 0)) * scale

	var total_weight: int = 0
	for entry: Dictionary in table:
		total_weight += maxi(0, int(entry.get("weight", 0)))
	if total_weight <= 0:
		return {}

	var chosen: Dictionary = _pick_weighted_drop(table, total_weight)
	# 채집 행운: |행운|% 확률로 한 번 더 뽑아 양수면 더 희귀한(가중치 낮은) 쪽, 음수면 더 흔한 쪽을 택한다.
	if luck_pct != 0 and _rng.randi_range(1, 100) <= absi(luck_pct):
		var alt: Dictionary = _pick_weighted_drop(table, total_weight)
		var weight_diff: int = int(alt.get("base_weight", 0)) - int(chosen.get("base_weight", 0))
		if weight_diff * signi(luck_pct) < 0:
			chosen = alt

	var card_id: String = str(chosen.get("id", ""))
	var def: Dictionary = get_item_definition(card_id)
	var card: Dictionary = {
		"id": card_id,
		"label": get_item_label(card_id, false),
		"description": get_item_description(card_id),
		"category": String(get_item_category(card_id)),
		"tags": (chosen.get("tags", get_event_card_tags(card_id)) as Array).duplicate(),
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
	traces_added: int
) -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
		"coord": coord,
		"terrain": terrain,
		"ap_cost": ap_cost,
		"card": card.duplicate(true),
		"traces_added": traces_added,
		"traces_limit_reached": false,
	}


## 뒤진 자리에 흔적을 남기고, 가끔 실수로 소리를 낸다. 흔적이 한도에 닿았으면 그쪽만 판정해 한 번에 적이 둘 나타나지 않게 한다.
func _leave_search_marks(coord: Vector2i, traces_gain: int, state: Node) -> Dictionary:
	if traces_gain <= 0:
		return {"traces_limit_reached": false, "noise": {}}
	add_traces(traces_gain, coord)
	var reached: bool = is_traces_limit_reached()
	return {"traces_limit_reached": reached, "noise": {} if reached else roll_accident(coord, &"forage", state)}


# ==============================================================================
# 흔적: 머물고 뒤질수록 쌓이고 턴이 끝날 때마다 옅어진다. 한도에 닿으면 적이 흔적을 따라올 수 있다.
# ==============================================================================
func get_traces() -> int:
	return traces


## 흔적의 한도를 정한다. 0 이하면 흔적과 소음이 적을 부르지 않는다 (시험용).
func set_traces_limit(limit: int) -> void:
	traces_limit = maxi(0, limit)
	traces_changed.emit(traces, traces_limit)


func is_traces_limit_reached() -> bool:
	return traces_limit > 0 and traces >= traces_limit


func get_traces_level() -> StringName:
	if traces <= 0 or traces_limit <= 0:
		return TRACES_LOW
	return TRACES_HIGH if is_traces_limit_reached() else TRACES_CAUTION


func get_traces_summary() -> Dictionary:
	return {"level": get_traces_level(), "traces": traces, "limit": traces_limit}


func export_traces_state() -> Dictionary:
	return {"traces": traces, "traces_limit": traces_limit}


## 흔적과 소음이 나뉘기 전의 저장은 쌓여 있던 소음을 흔적으로 읽는다.
func import_traces_state(data: Dictionary) -> void:
	traces_limit = maxi(0, int(data.get("traces_limit", data.get("noise_encounter_threshold", traces_limit))))
	traces = maxi(0, int(data.get("traces", data.get("accumulated_noise", 0))))
	traces_changed.emit(traces, traces_limit)


func _is_connected_road(coord: Vector2i) -> bool:
	return _hex_grid != null and bool(_hex_grid.get_road_info(coord).get("connected", false))


## 직전 이동이 0AP 도로 보너스였다면 흔적을 더한다. 더해진 양을 반환한다.
func apply_road_move_traces() -> int:
	if _hex_grid == null or not _hex_grid.last_move_used_road_bonus:
		return 0
	add_traces(ROAD_TRACES, _hex_grid.player_coord)
	return ROAD_TRACES


func add_traces(delta: int, source_coord: Vector2i = Vector2i.ZERO) -> int:
	if delta <= 0:
		return traces
	traces += delta
	traces_changed.emit(traces, traces_limit)
	if is_traces_limit_reached():
		traces_limit_reached.emit(source_coord, traces, traces_limit)
	return traces


func _get_threat_multiplier(game_state_override: Node = null) -> float:
	var state: Node = _resolve_game_state(game_state_override)
	return float(state.call("get_threat_multiplier")) if state != null and state.has_method("get_threat_multiplier") else 1.0


## V2-11: 난이도별 흔적 한도(기준 6)를 맞춘다. 0(끔)은 유지한다.
func sync_traces_limit_to_difficulty(game_state_override: Node = null) -> void:
	var state: Node = _resolve_game_state(game_state_override)
	if traces_limit > 0 and state != null and state.has_method("get_scaled_traces_limit"):
		set_traces_limit(int(state.call("get_scaled_traces_limit", TRACES_LIMIT)))


func get_tracker_event_chance(game_state_override: Node = null) -> float:
	var tier: StringName = StringName(get_current_day_scaling(game_state_override).get("tier", SCALING_TIER_CALM))
	var excess: int = maxi(0, traces - traces_limit)
	return clampf(float(TRACKER_EVENT_CHANCE_BY_TIER.get(tier, TRACKER_EVENT_CHANCE_MIN)) + 0.02 * float(excess), TRACKER_EVENT_CHANCE_MIN, TRACKER_EVENT_CHANCE_MAX) * _get_threat_multiplier(game_state_override)


## 흔적이 한도에 닿은 상태에서 적이 따라오는지 판정한다. 실패하면 흔적은 그대로 남아 다음에 흔적이 늘 때 다시 판정한다.
func roll_tracker_event(game_state_override: Node = null, forced_roll: float = -1.0) -> bool:
	if not is_traces_limit_reached():
		return false
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	return roll < get_tracker_event_chance(game_state_override)


# ==============================================================================
# 소음: 소리가 난 그 칸에서 한 번 일어나고 끝난다. 단계를 저장하거나 더하지 않는다.
# ==============================================================================
## 소리가 들리는 거리. 도시에서는 한 칸 더 멀리 퍼진다.
func get_noise_radius(level: int, coord: Vector2i) -> int:
	var is_city: bool = _hex_grid != null and _hex_grid.has_tile(coord) and _hex_grid.get_terrain(coord) == HexGrid.TERRAIN_CITY
	return int(NOISE_LEVELS[level]["radius"]) + (1 if is_city else 0)


## 그 단계의 소리에 몰려오는 좀비 수
func get_noise_swarm_size(level: int, game_state_override: Node = null) -> int:
	return maxi(2, roundi(float(NOISE_LEVELS[level]["swarm"]) * _get_threat_multiplier(game_state_override)))


## 소리를 듣고 좀비가 몰려올 확률
func get_noise_enemy_chance(level: int) -> float:
	return float(NOISE_LEVELS[level]["chance"])


## coord에서 level단계(1~3)의 소리를 낸다. 들리는 거리 안의 적은 그 칸으로 오고, 단계에 따른 확률로 좀비가 사방에서 몰려온다.
## 결과의 swarm은 몰려온 좀비의 칸(가까운 순서), enemy는 그중 가장 가까운 좀비, woken은 숲이나 폐허에서 깨어난 수다.
## allow_new가 false면 이미 있는 적만 듣는다 (같은 행동에서 적이 이미 나타나는 경우).
func make_noise(level: int, coord: Vector2i, cause: StringName, allow_new: bool = true, game_state_override: Node = null, forced_roll: float = -1.0) -> Dictionary:
	if level <= 0:
		return {}
	level = mini(level, EventChoices.NOISE_LEVEL_MAX)
	var report: Dictionary = {"level": level, "coord": coord, "cause": cause, "radius": get_noise_radius(level, coord), "listeners": 0, "enemy": {}, "swarm": [], "woken": 0}
	if traces_limit > 0 and _hex_grid != null and _hex_grid.has_tile(coord):
		report["listeners"] = _hex_grid.attract_enemies(coord, int(report["radius"]))
		var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
		if allow_new and roll < get_noise_enemy_chance(level):
			var swarm: Array[Vector2i] = _hex_grid.spawn_noise_swarm(coord, _resolve_current_day(game_state_override), get_noise_swarm_size(level, game_state_override), _rng.randi())
			report["swarm"] = swarm
			report["woken"] = int(_hex_grid.noise_alert.get("woken", 0))
			if not swarm.is_empty():
				report["enemy"] = {"coord": swarm[0], "entity": _hex_grid.get_tile_entity(swarm[0]), "is_new": true}
	noise_made.emit(report)
	return report


## 이동하거나 건물을 뒤지다가 실수로 소리를 낼 확률 (행동·지형·일차·민첩 보정)
func get_accident_chance(action: StringName, terrain: StringName = &"", day_override: int = -1, game_state_override: Node = null) -> float:
	if traces_limit <= 0:
		return 0.0
	var day: int = day_override if day_override > 0 else _resolve_current_day(game_state_override)
	var tier: StringName = StringName(get_day_scaling(day).get("tier", SCALING_TIER_CALM))
	var tier_steps: int = 2 if tier == SCALING_TIER_CRISIS else (1 if tier == SCALING_TIER_ALERT else 0)
	var chance: float = float(ACCIDENT_CHANCE[action]) + float(ACCIDENT_TERRAIN_BONUS.get(terrain, 0.0)) + float(tier_steps) * ACCIDENT_DAY_BONUS_PER_TIER
	chance -= float(_get_agility_trace_bonus(game_state_override)) * ACCIDENT_AGILITY_SUPPRESS_PER_POINT
	return clampf(clampf(chance * _get_threat_multiplier(game_state_override), ACCIDENT_CHANCE_MIN, ACCIDENT_CHANCE_MAX) + CompanionSystem.get_accident_bonus(_resolve_game_state(game_state_override)), 0.0, ACCIDENT_CHANCE_MAX)


## 실수로 낸 소리의 단계. roll은 0 이상 1 미만이다.
static func pick_accident_level(roll: float) -> int:
	for level: int in ACCIDENT_LEVEL_WEIGHTS:
		roll -= float(ACCIDENT_LEVEL_WEIGHTS[level])
		if roll < 0.0:
			return level
	return 1


## 실수로 소리를 냈으면 소음 결과를, 아니면 빈 Dictionary를 돌려준다.
func roll_accident(coord: Vector2i, action: StringName, game_state_override: Node = null, forced_roll: float = -1.0) -> Dictionary:
	var terrain: StringName = _hex_grid.get_terrain(coord) if _hex_grid != null and _hex_grid.has_tile(coord) else &""
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	if roll >= get_accident_chance(action, terrain, -1, game_state_override):
		return {}
	return make_noise(pick_accident_level(_rng.randf()), coord, action, true, game_state_override)


# ==============================================================================
# 적이 다가오는 이벤트 (흔적을 따라왔거나 소리를 듣고 왔을 때)
# ==============================================================================
## 숨기에 성공할 확률. 소리를 듣고 온 적이면 소리가 클수록 숨기 어렵다.
func get_hide_chance(coord: Vector2i, noise_level: int = 0) -> float:
	var chance: float = _get_horde_value("horde_hide_pct", TRACKER_EVENT_HIDE_CHANCE * 100.0) / 100.0 + (float(NOISE_LEVELS[noise_level]["hide"]) if noise_level > 0 else 0.0)
	chance -= float(traces) * _get_horde_value("horde_trace_pct", 0.0) / 100.0 # 흔적이 많을수록 숨기 어렵다
	if _hex_grid != null and _hex_grid.has_tile(coord):
		if _hex_grid.is_cover_tile(coord):
			chance += TRACKER_EVENT_HIDE_COVER_BONUS
		elif _hex_grid.get_terrain(coord) == HexGrid.TERRAIN_FARMLAND:
			chance -= TRACKER_EVENT_HIDE_FARMLAND_PENALTY
	return clampf(chance, 0.05, 0.95)


func _get_horde_value(key: String, fallback: float) -> float:
	var state: Node = _resolve_game_state(null)
	return float(state.call("get_balance", key)) if state != null and state.has_method("get_balance") else fallback


## 맵 이벤트와 같은 형식의 선택지를 만든다 (safe = 숨기, risky = 방어 태세, smoke = 연막탄). event_id로 흔적을 따라온 적과 소리를 듣고 온 적을 나눈다.
## 적이 이미 다가오고 있으므로 숨기와 방어는 정신력이 모자라도 고를 수 있다.
func build_tracker_event_offer(coord: Vector2i, event_id: StringName = TRACKER_EVENT_ID, game_state_override: Node = null, noise_level: int = 0) -> Dictionary:
	var is_noise: bool = event_id == NOISE_EVENT_ID
	var weakened_pct: int = 100 - int(_get_horde_value("horde_defend_hp_pct", TRACKER_EVENT_DEFEND_ENEMY_HP_RATIO * 100.0))
	return {
		"triggered": true,
		"reason": &"",
		"source": &"noise" if is_noise else &"traces",
		"noise_level": noise_level,
		"coord": coord,
		"event_id": event_id,
		"title": "좀비들이 몰려온다" if is_noise else "흔적을 따라온 약탈자",
		"description": "방금 난 소리에 좀비들이 사방에서 몰려옵니다. 머뭇거리면 둘러싸입니다." if is_noise else "남긴 흔적을 따라 약탈자가 다가옵니다.",
		"threat": &"high",
		"art_path": "res://assets/events/event_noise.png",
		"choices": EventChoices.prepare({
			EVENT_CHOICE_RISKY: {
				"label": "방어 태세·대기",
				"forced": true,
				"effect": {"stress": TRACKER_EVENT_DEFEND_STRESS},
				"chance": 1.0 - _get_horde_value("horde_defend_combat_pct", TRACKER_EVENT_DEFEND_COMBAT_CHANCE * 100.0) / 100.0,
				"success": ["적이 1칸 접근"],
				"fail": {"texts": ["전투(적 체력 -%d%%)" % weakened_pct, "선제 공격과 추가 전리품"]},
			},
			TRACKER_CHOICE_SMOKE: {
				"label": "연막을 치고 빠져나간다",
				"items": {"smoke_bomb": 1},
				"effect": {"stress": TRACKER_EVENT_SMOKE_STRESS},
				"notes": ["적을 따돌림"],
			},
			EVENT_CHOICE_SAFE: {
				"label": "불 끄고 숨기",
				"forced": true,
				"effect": {"stress": TRACKER_EVENT_HIDE_STRESS},
				"chance": get_hide_chance(coord, noise_level),
				"success": ["지금은 들키지 않음"] if is_noise else ["적을 따돌림"],
				"fail": {"texts": ["기습당해 전투"]},
			},
		}, _resolve_game_state(game_state_override)),
	}


## 이동 중 소리를 냈지만 새 적은 오지 않았을 때의 창. 소리는 이미 판정했으므로 고를 것은 하나뿐이다. 글은 화면 쪽에서 번역해 채운다.
func build_move_noise_offer(report: Dictionary, game_state_override: Node = null) -> Dictionary:
	return {
		"triggered": true,
		"reason": &"",
		"source": &"noise",
		"noise_level": int(report["level"]),
		"coord": report["coord"],
		"event_id": MOVE_NOISE_EVENT_ID,
		"title": "이동 중 소음",
		"description": "",
		"threat": &"low",
		"art_path": "res://assets/events/event_noise.png",
		"choices": EventChoices.prepare({EVENT_CHOICE_SAFE: {"label": "주위를 살피고 다시 움직인다", "forced": true, "is_notice": true}}, _resolve_game_state(game_state_override)),
	}


## 흔적을 따라오거나 이벤트에 끌린 적을 주변에 배치한다 (맵이 없거나 자리가 없으면 빈 Dictionary).
func spawn_approacher(source: Vector2i, spawn_seq: int = 0, game_state_override: Node = null, allow_new: bool = true, is_tracker: bool = false) -> Dictionary:
	if _hex_grid == null or not _hex_grid.has_tile(source):
		return {}
	return _hex_grid.spawn_approacher(source, _resolve_current_day(game_state_override), traces, spawn_seq, allow_new, is_tracker)


func get_move_spawn_chance(coord: Vector2i, game_state_override: Node = null) -> float:
	var state: Node = _resolve_game_state(game_state_override)
	var chance: float = float(state.call("get_balance", "move_spawn_pct")) / 100.0 if state != null and state.has_method("get_balance") else MOVE_SPAWN_BASE_CHANCE
	if _hex_grid != null and _hex_grid.is_road_tile(coord):
		chance += MOVE_SPAWN_ROAD_BONUS
	if traces_limit > 0 and traces * 2 >= traces_limit:
		chance += MOVE_SPAWN_TRACES_BONUS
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
	var spawned: Dictionary = _hex_grid.spawn_hidden_enemy(day, traces, rng)
	if not spawned.is_empty():
		state.set("move_spawn_day", day)
	return spawned


## 이 선택지를 골랐을 때 적이 다가올 확률. 실패하면 바로 전투하는 이벤트와 조용한 선택지는 0이다.
static func get_event_approach_chance(event_id: StringName, choice: StringName) -> float:
	return float(get_event_choice(event_id, choice).get("approach", 0.0))


func roll_event_approach(event_id: StringName, choice: StringName, coord: Vector2i, spawn_seq: int = 0, game_state_override: Node = null, forced_roll: float = -1.0, chance_mult: float = 1.0) -> Dictionary:
	var chance: float = float(_get_choice_at(event_id, choice, coord).get("approach", 0.0)) * chance_mult
	if chance <= 0.0 or _hex_grid == null:
		return {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([_hex_grid.map_seed, coord.x, coord.y, String(event_id), "event_approach"])
	var roll: float = forced_roll if forced_roll >= 0.0 else rng.randf()
	return spawn_approacher(coord, spawn_seq, game_state_override) if roll < chance else {}


## 숨기·방어·연막 선택 결과. 흔적을 따라온 적일 때만 흔적이 35~50% 줄어든다.
func resolve_tracker_event(choice: StringName, coord: Vector2i, game_state_override: Node = null, forced_roll: float = -1.0, event_id: StringName = TRACKER_EVENT_ID, noise_level: int = 0) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "event_id": event_id}
	var offer: Dictionary = build_tracker_event_offer(coord, event_id, state, noise_level)
	var choice_key: StringName = EventChoices.normalize(offer["choices"], choice)
	var meta: Dictionary = offer["choices"][choice_key]
	if bool(meta["disabled"]):
		return {"ok": false, "reason": &"missing_materials", "event_id": event_id}
	var is_defend: bool = choice_key == EVENT_CHOICE_RISKY
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	var combat: bool = roll < _get_horde_value("horde_defend_combat_pct", TRACKER_EVENT_DEFEND_COMBAT_CHANCE * 100.0) / 100.0 if is_defend else roll >= get_hide_chance(coord, noise_level)
	if choice_key == TRACKER_CHOICE_SMOKE:
		combat = false
	var used_items: Array[String] = EventChoices.pay(meta, state)
	var traces_before: int = traces
	var decay_ratio: float = TRACKER_EVENT_DECAY_MIN if is_defend or combat else TRACKER_EVENT_DECAY_MAX
	if event_id == TRACKER_EVENT_ID and traces_before > 0:
		decay_traces(maxi(1, roundi(float(traces_before) * decay_ratio)))
	return {
		"triggered": true,
		"ok": true,
		"reason": &"",
		"source": offer["source"],
		"coord": coord,
		"event_id": event_id,
		"choice": choice_key,
		"choice_label": meta["label"],
		"title": offer["title"],
		"added_cards": [],
		"used_items": used_items,
		"traces_delta": traces - traces_before,
		"vital_deltas": {"hp": 0, "stress": int(meta["effect"]["stress"]), "hunger": 0, "thirst": 0, "infection": 0},
		"combat_triggered": combat,
		"approach_steps": 1 if is_defend and not combat else 0, # 전투면 같은 칸까지 들어오고, 숨기에 성공하면 제자리에 머문다
		"enemy_hp_ratio": _get_horde_value("horde_defend_hp_pct", TRACKER_EVENT_DEFEND_ENEMY_HP_RATIO * 100.0) / 100.0 if is_defend else 1.0,
		"first_strike": combat and is_defend,
		"ambush": combat and not is_defend,
		"loot_extra": int(_get_horde_value("horde_loot_extra", 1.0)) if combat and is_defend else 0,
	}


func decay_traces(amount: int) -> int:
	if amount <= 0 or traces <= 0:
		return traces
	traces = maxi(0, traces - amount)
	traces_changed.emit(traces, traces_limit)
	return traces


func reset_traces() -> void:
	decay_traces(traces)


## 전투 종료 결과에 따라 흔적을 정리한다 (승리/패배 시 0, 도주 시 한도 절반 + 민첩 보정 - 일차 페널티 감쇠).
func resolve_traces_after_combat(
	outcome: StringName,
	game_state_override: Node = null,
	day_override: int = -1
) -> int:
	if outcome == &"fled":
		var half_threshold: int = traces_limit >> 1
		var base_decay: int = maxi(FLEE_TRACES_DECAY_MIN, half_threshold) if traces_limit > 0 else 1
		var agility_bonus: int = _get_agility_trace_bonus(game_state_override)
		var current_day: int = day_override if day_override > 0 else _resolve_current_day(game_state_override)
		var day_penalty: int = int(get_day_scaling(current_day).get("flee_decay_penalty", 0))
		var decay_amount: int = maxi(1, base_decay + agility_bonus - day_penalty)
		return decay_traces(decay_amount)
	reset_traces()
	return traces


func _get_agility_trace_bonus(game_state_override: Node = null) -> int:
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
			if EventRolls.is_fixed(opts) and not opts.has("forced_pct"):
				opts["forced_pct"] = _rng.randi_range(1, 100)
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


## 쓰면 수치가 바뀌는 물건 {id: {"hp", "stress", ...}}. 관리자 화면과 규칙이 같은 표를 읽는다.
static func get_item_deltas() -> Dictionary:
	var deltas: Dictionary = {}
	var items: Dictionary = load_items_table()
	for id: String in items:
		if items[id].get("delta") is Dictionary:
			deltas[id] = items[id]["delta"]
	return deltas


static func get_item_effect_by_id(card_id: String) -> Dictionary:
	var def: Dictionary = get_item_definition(card_id)
	if def.is_empty() or not (def.get("delta", null) is Dictionary):
		return {}
	var tuned: Dictionary = Tuning.table("item", get_item_deltas())
	def["delta"] = tuned.get(str(def.get("id", card_id)), def["delta"])
	return {
		"category": _normalize_item_category(def.get("category", ITEM_CATEGORY_GENERAL)),
		"kind": StringName(str(def.get("kind", &"consumable"))),
		"label": str(def.get("label", card_id)),
		"delta": (def["delta"] as Dictionary).duplicate(true),
	}


## 카드에 함께 저장된 효과는 얻은 때의 값이라, 물건 표에 있으면 언제나 표의 값을 쓴다. 그래야 옛 저장의 물건에도 바뀐 수치가 적용된다.
static func get_card_effect(card: Dictionary) -> Dictionary:
	if card.is_empty():
		return {}
	var effect: Dictionary = get_item_effect_by_id(str(card.get("id", "")))
	if not effect.is_empty():
		return effect
	var embedded: Variant = card.get("effect", null)
	return (embedded as Dictionary).duplicate(true) if embedded is Dictionary and (embedded as Dictionary).has("delta") else {}


## 책, 카드, 음악 상자처럼 시간을 들여 즐기는 기호품. 싸우는 중에는 쓸 수 없다.
static func is_pastime(card: Dictionary) -> bool:
	return str(get_item_definition(str(card.get("id", ""))).get("kind", "")) == "luxury" and get_item_category(card) != ITEM_CATEGORY_FOOD


## 전투에서만 쓰는 효과 (예: {"flee_pct": 40}). 없으면 빈 Dictionary.
static func get_combat_effect(card: Dictionary) -> Dictionary:
	var combat_v: Variant = get_item_definition(str(card.get("id", ""))).get("combat", {})
	return (combat_v as Dictionary).duplicate() if combat_v is Dictionary else {}


## 지도에서 쓸 때의 효과 (예: {"reveal_radius": 4, "noise": 2}). 없으면 빈 Dictionary.
static func get_field_effect(card: Dictionary) -> Dictionary:
	var field_v: Variant = get_item_definition(str(card.get("id", ""))).get("field", {})
	return (field_v as Dictionary).duplicate() if field_v is Dictionary else {}


## 지금 상태(식중독)를 반영한 변화량. effect는 get_card_effect()의 결과다.
static func get_adjusted_delta(card: Dictionary, effect: Dictionary, state: Node) -> Dictionary:
	var is_poisoned: bool = state != null and state.has_method("has_food_poisoning") and bool(state.call("has_food_poisoning"))
	var is_food: bool = get_item_category(card) == ITEM_CATEGORY_FOOD
	var delta: Dictionary = RestRecovery.adjust_food_delta(effect.get("delta", {}) as Dictionary, is_food, is_poisoned)
	if state == null or not state.has_method("get_relic_effect"):
		return delta
	var food_hunger: int = int(state.call("get_relic_effect", "food_hunger"))
	if is_food and food_hunger > 0 and int(delta.get("hunger", 0)) > 0:
		delta = delta.duplicate()
		delta["hunger"] = int(delta["hunger"]) + food_hunger
	var luxury_sanity: int = int(state.call("get_relic_effect", "luxury_sanity"))
	if luxury_sanity != 0 and str(effect.get("kind", "")) == "luxury" and int(delta.get("stress", 0)) < 0:
		delta = delta.duplicate()
		delta["stress"] = mini(-1, int(delta["stress"]) - luxury_sanity) # 약탈자 가면이 있어도 조금은 회복한다
	if _is_safe_water(card, state):
		delta = delta.duplicate()
		delta.merge({"hp": maxi(0, int(delta.get("hp", 0))), "stress": mini(0, int(delta.get("stress", 0))), "infection": 0}, true)
	return delta


## 유물(정수 빨대)이 있으면 오염된 물도 탈 없이 마신다.
static func _is_safe_water(card: Dictionary, state: Node) -> bool:
	return str(card.get("id", "")) == "polluted_water" and state.has_method("get_relic_effect") and int(state.call("get_relic_effect", "safe_water")) > 0


## 턴이 끝날 때 옅어지는 흔적. 유물에 따라 늘거나 준다.
static func get_turn_traces_decay(state: Node) -> int:
	return maxi(0, TURN_TRACES_DECAY + int(state.call("get_relic_effect", "traces_decay")))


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
	if int(delta.get("ap", 0)) > 0:
		state.call("restore_ap", int(delta["ap"]), true) # AP가 가득 차 있어도 초과 회복 허용 (예: 4/4 -> 5/4)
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
		elif not _is_safe_water(target_card, state) and _rng.randf() < float(RestRecovery.FOOD_POISONING_CHANCE.get(card_id, 0.0)):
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
		if field.has("reveal_radius"):
			revealed = _hex_grid.reveal_area(_hex_grid.player_coord, int(field["reveal_radius"]))
		make_noise(int(field.get("noise", 0)), _hex_grid.player_coord, &"flare" if field.has("reveal_radius") else &"item", true, state)
	var evac_coord: Variant = null
	if str(target_card.get("id", "")) == "signal_flare" and _hex_grid != null and state.get("ending_progress") != null:
		evac_coord = EndingSystem.send_rescue_signal(state, _hex_grid)
	var hints: Array[Dictionary] = []
	if str(target_card.get("id", "")) == "radio_clue" and _hex_grid != null:
		hints = SpecialTiles.get_facility_hints(_hex_grid)
	if get_item_category(target_card) == ITEM_CATEGORY_MEDICINE:
		_gain_action_exp(state, &"medicine")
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
	var cost: int = get_collect_water_cost(state, ap_cost)
	if cost > 0 and state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"
	if require_empty_bottle and not has_empty_bottle(state):
		return &"missing_empty_bottle"
	return &""


## 채수는 기본 AP 1로 가방의 모든 빈 물병을 3/3까지 한 번에 채운다.
## 휴대용 펌프가 있으면 AP 0으로 깨끗한 생수를 얻고 펌프가 1회 닳는다.
static func get_collect_water_cost(state: Node, base_cost: int = 1) -> int:
	if state != null and state.has_method("count_cards_by_id") and int(state.call("count_cards_by_id", PUMP_ITEM)) > 0:
		return 0
	return maxi(0, base_cost)


## 가진 것 가운데 가장 닳은 하나를 한 번 쓴다. 다 닳으면 없어진다.
static func wear_card(state: Node, card_id: String) -> void:
	var cards: Array = state.call("get_cards") as Array
	var index: int = -1
	for i: int in range(cards.size()):
		if str(cards[i].get("id", "")) == card_id and (index < 0 or int(cards[i].get("durability", 1)) < int(cards[index].get("durability", 1))):
			index = i
	if index < 0:
		return
	var card: Dictionary = (cards[index] as Dictionary).duplicate(true)
	card["durability"] = int(card.get("durability", 1)) - 1
	if int(card["durability"]) <= 0:
		state.call("remove_card_at", index)
	else:
		state.call("update_card_at", index, card)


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


## 강/물가 인접 타일·습지·우물에서 물을 채수한다 (기본 AP 1, 빈 물병 전부 한 번에 3/3 충전).
## 휴대용 펌프 보유 시 오염수 대신 깨끗한 생수를 얻고 펌프 내구도가 1 차감된다.
func collect_polluted_water(coord: Vector2i, game_state_override: Node = null, ap_cost: int = 1) -> Dictionary:
	var reason: StringName = get_collect_water_block_reason(coord, game_state_override, ap_cost, true)
	if not reason.is_empty():
		var msg: String = "채수하려면 빈 물병이 필요합니다." if reason == &"missing_empty_bottle" else ""
		return {"ok": false, "reason": reason, "message": msg, "coord": coord}
	var state: Node = _resolve_game_state(game_state_override)
	var cost: int = get_collect_water_cost(state, ap_cost)
	var is_clean: bool = is_clean_water_tile(coord)
	var has_pump: bool = state.has_method("count_cards_by_id") and int(state.call("count_cards_by_id", PUMP_ITEM)) > 0
	var uses_pump: bool = has_pump and not is_clean
	var get_clean: bool = is_clean or uses_pump
	if cost > 0:
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "coord": coord}
	var water_card: Dictionary = _build_item_card("water_bottle", ["수분", "용기"]) if get_clean else _build_item_card("polluted_water", ["수분", "오염", "용기"])
	water_card["charges"] = 3
	water_card["max_charges"] = 3
	var used_empty_bottle: bool = false
	var filled: int = 0
	if state.has_method("get_cards") and state.has_method("update_card_at"):
		var cards: Array = state.call("get_cards") as Array
		for i: int in range(cards.size()):
			if cards[i] is Dictionary and str((cards[i] as Dictionary).get("id", "")) == "empty_bottle":
				if bool(state.call("update_card_at", i, water_card.duplicate(true))):
					used_empty_bottle = true
					filled += 1
	if not used_empty_bottle:
		if cost > 0 and state.has_method("restore_ap"):
			state.call("restore_ap", cost, true)
		return {"ok": false, "reason": &"missing_empty_bottle", "message": "채수하려면 빈 물병이 필요합니다.", "coord": coord}
	if uses_pump:
		wear_card(state, PUMP_ITEM)
	var infection_gain: int = 0 if get_clean else WATER_COLLECT_INFECTION
	infection_gain = _add_infection(state, infection_gain)
	return {
		"ok": true,
		"reason": &"",
		"coord": coord,
		"ap_cost": cost,
		"used_empty_bottle": used_empty_bottle,
		"used_pump": uses_pump,
		"infection_added": infection_gain,
		"filled": filled,
		"card": water_card,
	}


# ==============================================================================
# 맵 이벤트 (타일 이벤트 마커)
# ==============================================================================
static func get_map_event_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in get_map_events().keys():
		ids.append(StringName(key))
	return ids


static func has_map_event(event_id: StringName) -> bool:
	return get_map_events().has(event_id)


static func get_map_event_title(event_id: StringName) -> String:
	return str((get_map_events().get(event_id, {}) as Dictionary).get("title", String(event_id)))


static func get_map_event_threat(event_id: StringName) -> StringName:
	return StringName((get_map_events().get(event_id, {}) as Dictionary).get("threat", &"medium"))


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


## 판정에 실패했을 때의 손해. 선택지가 따로 정해 두었으면(큰 도박) 그것을 쓴다.
static func get_event_check_fail(event_id: StringName, choice: StringName = &"") -> Dictionary:
	var own: Dictionary = get_event_choice(event_id, choice)
	return own["fail"] if own.has("fail") else (get_event_checks().get(event_id, {}) as Dictionary).get("fail", {}) as Dictionary


## roll_check()에 넘길 판정 설정. 판정이 없는 이벤트는 빈 Dictionary.
static func get_event_check_options(event_id: StringName) -> Dictionary:
	var check: Dictionary = get_event_checks().get(event_id, {}) as Dictionary
	if check.is_empty():
		return {}
	var options: Dictionary = {"label": get_map_event_title(event_id), "dc": int(check["dc"]), "bonus_items": (check["items"] as Dictionary).duplicate(), "success_pct": int(check.get("success_pct", EventRolls.NO_FIXED_PCT))}
	EventRolls.apply_stat(options, str(check["stat"]))
	return options


## 이 칸에 놓인 이벤트의 실제 내용. 칸마다 장면, 비용, 위험, 보상이 조금씩 다르다. 칸에 놓이지 않은 이벤트는 기본 표 그대로다.
func get_event_at(event_id: StringName, coord: Vector2i) -> Dictionary:
	var def: Dictionary = get_map_events()[event_id]
	if _hex_grid == null or _hex_grid.get_tile_event_id(coord) != event_id: # 끝난 이벤트도 적이 다가오는지 볼 때 같은 내용을 읽는다
		return def
	if not uses_scene_pools(event_id):
		def = def.duplicate(true)
		for scene: Dictionary in def.get("scenes", []):
			scene.erase("pool")
	var state: Node = _resolve_game_state(null)
	var pct: int = int(state.call("get_balance", "event_vary_pct")) if state != null and state.has_method("get_balance") else EventVariation.DEFAULT_PCT
	return EventVariation.vary(def, get_event_checks().get(event_id, {}), hash([_hex_grid.map_seed, coord.x, coord.y, String(event_id), "event_variation"]), pct)


func _get_choice_at(event_id: StringName, choice: StringName, coord: Vector2i) -> Dictionary:
	if not get_map_events().has(event_id):
		return {}
	return (get_event_at(event_id, coord)["choices"] as Dictionary).get(EventChoices.ALIASES.get(choice, choice), {}) as Dictionary


## 선택지 하나의 기본 데이터. 없으면 빈 Dictionary.
static func get_event_choice(event_id: StringName, choice: StringName) -> Dictionary:
	if not get_map_events().has(event_id):
		return {}
	return (get_map_events()[event_id]["choices"] as Dictionary).get(EventChoices.ALIASES.get(choice, choice), {}) as Dictionary


## 판정에 실패했을 때 화면에 적는 글. 무엇을 놓치는지는 적지 않는다.
static func _build_event_fail(event_id: StringName, choice: StringName, varied: Dictionary = {}) -> Dictionary:
	var meta: Dictionary = varied if not varied.is_empty() else get_event_choice(event_id, choice)
	var fail: Dictionary = (meta.get("fail", get_event_check_fail(event_id, choice)) as Dictionary).duplicate(true)
	var texts: Array[String] = ["얻는 것 없음" if (fail["keep"] as Array).is_empty() else "일부만 얻음"]
	if fail.has("enemy"):
		texts.append("%s 전투" % fail["enemy_label"])
	if float(meta.get("approach", 0.0)) > 0.0: # 판정에 성공하면 적이 오지 않는다
		texts.append("적 접근 가능")
	fail["texts"] = texts
	return fail


## 이동/채집 후 상태를 변경하지 않고 맵 이벤트 발생 여부만 추첨한다.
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

	if not get_map_events().has(chosen_id):
		return {"triggered": false, "reason": &"unknown_event", "event_id": chosen_id}

	var def: Dictionary = get_event_at(chosen_id, coord)
	var offer_choices: Dictionary = (def["choices"] as Dictionary).duplicate(true)
	for choice: StringName in offer_choices.keys(): # 함께 갈 수 없는 동료는 권하지 않는다
		if (offer_choices[choice] as Dictionary).has("companion") and not CompanionSystem.can_join(_resolve_game_state(null), str(offer_choices[choice]["companion"])):
			offer_choices.erase(choice)
	for choice: StringName in offer_choices:
		if bool((offer_choices[choice] as Dictionary).get("check", false)):
			offer_choices[choice]["fail"] = _build_event_fail(chosen_id, choice, offer_choices[choice])
	return {
		"triggered": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": chosen_id,
		"title": str(def.get("title", String(chosen_id))),
		"description": str(def.get("description", "")),
		"threat": get_map_event_threat(chosen_id),
		"art_path": str(def.get("art_path", "")),
		"choices": EventChoices.prepare(offer_choices, _resolve_game_state(null)),
		"check_type": chosen_id,
		"check_options": get_event_check_options(chosen_id),
		"combat_on_fail": get_event_check_fail(chosen_id).has("enemy"),
		"fail_enemy_preset": StringName(get_event_check_fail(chosen_id).get("enemy", &"")),
	}


## 해당 타일에 남아 있는 이벤트 마커의 선택지를 만든다. 마커가 없거나 소진됐으면 발생하지 않는다.
func get_tile_event_offer(coord: Vector2i, trigger_source: StringName = &"move") -> Dictionary:
	var event_id: StringName = _hex_grid.get_active_event_id(coord) if _hex_grid != null else &""
	if event_id.is_empty():
		return {"triggered": false, "reason": &"no_tile_event", "event_id": &""}
	return roll_map_event_offer(coord, trigger_source, event_id)


## 함정일 확률. 하드코어에서는 두 배쯤 잦다. 화면에는 적지 않는다.
func get_trap_chance(event_id: StringName, choice: StringName, game_state_override: Node = null, coord: Vector2i = NO_COORD) -> float:
	var chance: float = float((_get_choice_at(event_id, choice, coord).get("trap", {}) as Dictionary).get("chance", 0.0))
	var state: Node = _resolve_game_state(game_state_override)
	return minf(TRAP_CHANCE_MAX, chance * HARDCORE_TRAP_MULT) if state != null and state.get("difficulty") == &"hardcore" else chance


## 이 상자가 함정인지. 지도와 칸으로 정해지는 난수라 저장·로드로 다시 열어도 결과가 같다.
func is_event_trapped(event_id: StringName, choice: StringName, coord: Vector2i, forced_roll: float = -1.0) -> bool:
	var trap: Dictionary = _get_choice_at(event_id, choice, coord).get("trap", {}) as Dictionary
	if trap.is_empty():
		return false
	var roll: float = forced_roll
	if roll < 0.0:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([_hex_grid.map_seed if _hex_grid != null else 0, coord.x, coord.y, String(event_id), "event_trap"])
		roll = rng.randf()
	return roll < get_trap_chance(event_id, choice, null, coord)


## 고른 선택지의 결과를 적용한다. 화면에 적힌 값(effect, items)과 같은 데이터를 쓴다.
## check_success가 false면 EVENT_CHECKS의 fail대로 보상을 줄이고 손해를 더한다. is_trapped면 비용은 그대로 들고 보상 대신 함정 피해를 입는다.
func resolve_map_event(
	event_id: StringName,
	choice: StringName,
	coord: Vector2i,
	trigger_source: StringName = &"move",
	game_state_override: Node = null,
	allow_overflow: bool = true,
	check_success: bool = true,
	is_trapped: bool = false,
	is_great: bool = false,
	defer_relic_draft: bool = false
) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"triggered": false, "ok": false, "reason": &"missing_game_state", "event_id": event_id}
	if not get_map_events().has(event_id):
		return {"triggered": false, "ok": false, "reason": &"unknown_event", "event_id": event_id}

	var def: Dictionary = get_event_at(event_id, coord)
	var choice_key: StringName = EventChoices.normalize(def["choices"], choice)
	var meta: Dictionary = def["choices"][choice_key]
	if not EventChoices.find_lacks(meta, state).is_empty():
		return {"triggered": false, "ok": false, "reason": &"missing_materials", "event_id": event_id}
	var trap: Dictionary = meta.get("trap", {}) as Dictionary if is_trapped else {}
	var is_failed: bool = trap.is_empty() and bool(meta.get("check", false)) and not check_success
	var fail: Dictionary = meta.get("fail", get_event_check_fail(event_id, choice_key)) if is_failed else {}

	var reward: Dictionary = meta.get("reward", {}) as Dictionary
	var card_ids: Array = (reward.get("cards", []) as Array).duplicate()
	var pool: Array = reward.get("pool", []) as Array
	if not pool.is_empty():
		card_ids.append(pool[EventChoices.pick_index(pool, _rng.randf())])
	card_ids.append_array(reward.get("bonus", [])) # 사정에 따라 더 얻는 것
	if is_failed:
		var all_ids: Array = card_ids
		card_ids = (fail["keep"] as Array).filter(func(index: int) -> bool: return index < all_ids.size()).map(func(index: int) -> String: return all_ids[index])
	elif not trap.is_empty():
		card_ids = []
	elif is_great and EventChoices.has_great_item(meta):
		card_ids.append(EventChoices.pick_great_item(meta, _rng.randf()))

	# 언제나 드는 비용을 먼저 치르고, 실패나 함정의 손해를 더한다
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	var used_items: Array[String] = EventChoices.pay(meta, state)
	var extra: Dictionary = trap if not trap.is_empty() else fail
	if not extra.is_empty():
		EventChoices.apply_vitals(extra, state)
	var vital_deltas: Dictionary = {}
	for key: String in ["hp", "stress", "hunger", "thirst", "infection"]:
		vital_deltas[key] = int(effect.get(key, 0)) + int(extra.get(key, 0))
	if state.has_method("get_infection_gain"): # 비용과 손해는 따로 치르므로 따로 계산한다
		vital_deltas["infection"] = int(state.call("get_infection_gain", int(effect.get("infection", 0)))) + int(state.call("get_infection_gain", int(extra.get("infection", 0))))
	if int(effect.get("ap", 0)) != 0:
		vital_deltas["ap"] = int(effect["ap"])

	var added_relic: Dictionary = {}
	var relic_draft: Array = []
	var relic_chance: float = minf(1.0, float(meta.get("relic", 0.0)) * (EventChoices.GREAT_RELIC_MULT if is_great else 1.0))
	var survived: bool = not state.has_method("is_alive") or bool(state.call("is_alive"))
	if relic_chance > 0.0 and survived and extra.is_empty():
		var min_tier_sn: StringName = StringName(meta.get("relic_tier", &"common"))
		if defer_relic_draft and state.has_method("roll_relic_draft"):
			if _rng.randf() < relic_chance:
				relic_draft = state.call("roll_relic_draft", 3, String(min_tier_sn), _rng) as Array
		elif state.has_method("try_grant_random_relic"):
			added_relic = state.call("try_grant_random_relic", relic_chance, _rng, min_tier_sn) as Dictionary

	var added_cards: Array[Dictionary] = []
	var skipped_cards: Array[Dictionary] = []
	if state.has_method("add_card"):
		for card_id: String in card_ids:
			var card_item: Dictionary = build_reward_card(card_id)
			if bool(state.call("add_card", card_item, allow_overflow)):
				added_cards.append(card_item.duplicate(true))
			else:
				skipped_cards.append(card_item.duplicate(true))

	var noise: Dictionary = make_noise(EventChoices.get_noise_level(effect, extra), coord, &"event", not extra.has("enemy"), state) # 실패해서 바로 싸우게 되면 좀비까지 부르지는 않는다
	var traces_before: int = traces
	add_traces(int(effect.get("traces", 0)), coord)

	var growth_stat: String = str(meta.get("grow_stat", ""))
	var growth_exp: int = int(meta.get("grow_exp", StatGrowth.EXP_CHECK_FAIL))
	if growth_stat.is_empty() and not bool(meta.get("check", false)):
		var inferred: Dictionary = _infer_event_choice_growth(event_id, choice_key, meta)
		growth_stat = str(inferred.get("stat", ""))
		growth_exp = int(inferred.get("exp", 0))
	var growth_leveled: int = 0
	if not growth_stat.is_empty() and growth_exp > 0:
		growth_leveled = _gain_stat_exp(state, growth_stat, growth_exp)
	var event_result: Dictionary = {
		"triggered": true,
		"ok": true,
		"reason": &"",
		"source": trigger_source,
		"coord": coord,
		"event_id": event_id,
		"choice": choice_key,
		"choice_label": str(meta["label"]),
		"title": str(def.get("title", String(event_id))),
		"added_card": added_cards[0].duplicate(true) if not added_cards.is_empty() else {},
		"added_cards": added_cards.duplicate(true),
		"skipped_cards": skipped_cards.duplicate(true),
		"added_relic": added_relic,
		"relic_draft": relic_draft,
		"used_items": used_items,
		"trap_text": str(trap.get("text", "")),
		"is_over_card_limit": state.has_method("is_over_card_limit") and bool(state.call("is_over_card_limit")),
		"noise": noise,
		"traces_delta": traces - traces_before,
		"stress_delta": int(vital_deltas["stress"]),
		"vital_deltas": vital_deltas,
		"stat_growth": {"stat": growth_stat, "exp": growth_exp, "leveled_up": growth_leveled > 0} if not growth_stat.is_empty() and growth_exp > 0 else {},
	}
	if _hex_grid != null and _hex_grid.get_active_event_id(coord) == event_id:
		_hex_grid.consume_tile_event(coord)
	if state.get("event_story") is Dictionary:
		var next_id: StringName = EventStory.record(state, event_id, choice_key, not is_failed, is_trapped, hash([_hex_grid.map_seed if _hex_grid != null else 0, coord.x, coord.y]))
		event_result["story_next"] = next_id
		if int(meta.get("trust", 0)) > 0 and not is_failed and not is_trapped:
			event_result["story_note"] = EndingSystem.add_trust(state, int(meta["trust"]))
		if meta.has("companion") and not is_failed and not is_trapped and CompanionSystem.join(state, str(meta["companion"])):
			event_result["story_note"] = "이제 함께 다닙니다"
	map_event_triggered.emit(event_result.duplicate(true))
	return event_result


## 이야기 이벤트용 난수 (시드 고정 테스트를 위해 이 시스템의 난수기를 함께 쓴다)
func roll_unit() -> float:
	return _rng.randf()


func build_reward_card(card_id: String) -> Dictionary:
	return _build_item_card(card_id, get_event_card_tags(card_id))


static func get_event_card_tags(card_id: String) -> Array:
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


func _roll_map_event_id(day_override: int = -1) -> StringName:
	var current_day: int = day_override if day_override > 0 else _resolve_current_day(null)
	var weights: Dictionary = get_event_weights_for_day(current_day, true)
	var total_weight: int = 0
	for key: Variant in weights.keys():
		total_weight += maxi(0, int(weights[key]))
	if total_weight <= 0:
		weights = get_event_weights_for_day(current_day, false)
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


func is_on_campfire() -> bool:
	return _hex_grid != null and _hex_grid.has_tile_campfire(_hex_grid.player_coord)


## 지금 칸에서 할 수 없는 사유: 불이 필요한 요리, 모닥불 설치. 일반 레시피는 항상 빈 값을 반환한다.
func _get_place_block_reason(recipe: Dictionary) -> StringName:
	if bool(recipe.get("needs_campfire", false)) and not is_on_campfire():
		return &"needs_campfire"
	if recipe.has("install_campfire"):
		if _hex_grid == null or not _hex_grid.has_tile(_hex_grid.player_coord):
			return &"missing_hex_grid"
		return &"fire_present" if is_on_campfire() else &""
	return &""


static func _get_recipe_ap_cost(recipe: Dictionary, state: Node) -> int:
	if recipe.has("ap_param") and state != null and state.has_method("get_balance"):
		return int(state.call("get_balance", recipe["ap_param"]))
	return maxi(0, int(recipe.get("ap_cost", 0)))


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
	var needs_campfire: bool = bool(recipe.get("needs_campfire", false))
	var output_count: int = 0 if recipe.has("install_campfire") or recipe.has("repair_amount") or recipe.has("reload") else 1
	var ap_cost: int = _get_recipe_ap_cost(recipe, _resolve_game_state(game_state_override))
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
			"needs_campfire": needs_campfire,
			"missing_ids": ingredients.duplicate(),
			"output_card": preview_out,
			"inherits_durability": not inherit_from.is_empty(),
			"inherited_durability": inherited_durability,
			"net_card_delta": output_count - ingredients.size(),
			"predicted_card_count": 0,
			"card_limit": GameStateScript.MAX_CARDS,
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
		block_reason = _get_place_block_reason(recipe)
	var repair_target: Dictionary = state.call("get_repair_target") as Dictionary if recipe.has("repair_amount") and state.has_method("get_repair_target") else {}
	if recipe.has("repair_amount") and repair_target.is_empty() and [&"", &"missing_ingredients", &"insufficient_ap"].has(block_reason):
		block_reason = &"nothing_to_repair"
	var reload_target: Dictionary = state.call("get_reload_target") as Dictionary if recipe.has("reload") and state.has_method("get_reload_target") else {}
	if recipe.has("reload") and reload_target.is_empty() and [&"", &"missing_ingredients", &"insufficient_ap"].has(block_reason):
		block_reason = &"nothing_to_reload"

	var net_delta: int = output_count - ingredients.size()
	var output_card: Dictionary = preview_out.duplicate(true)
	if recipe.has("default_durability") or not inherit_from.is_empty():
		output_card["durability"] = inherited_durability
	if not repair_target.is_empty():
		output_card = (repair_target["card"] as Dictionary).duplicate(true)
		output_card["durability"] = mini(int(repair_target["max"]), int(repair_target["left"]) + int(recipe["repair_amount"]))
	if not reload_target.is_empty():
		output_card = (reload_target["card"] as Dictionary).duplicate(true)
		output_card["durability"] = int(reload_target["loaded"])
	# 예상 칸 수: 실제 조합처럼 재료는 앞에 있는 카드부터 뺀다
	var used: Array[int] = []
	var batch_all: bool = bool(recipe.get("batch_all", false)) and ingredients.size() == 1
	var batches: int = 0
	for raw_id: Variant in ingredients:
		for i: int in range(cards.size()):
			if not used.has(i) and str((cards[i] as Dictionary).get("id", "")) == str(raw_id):
				used.append(i)
				batches += 1
				if not batch_all:
					break
	var added: Array = []
	if not (recipe.has("install_campfire") or recipe.has("repair_amount") or recipe.has("reload")):
		for _b: int in range(maxi(1, batches if batch_all else 1)):
			added.append(output_card)
	var predicted_count: int = int(state.call("get_slot_count_after", used, added)) if state.has_method("get_slot_count_after") else cards.size()
	var card_limit: int = int(state.call("get_card_limit")) if state.has_method("get_card_limit") else GameStateScript.MAX_CARDS
	return {
		"ok": true,
		"can_craft": block_reason.is_empty(),
		"deterministic": true,
		"reason": block_reason,
		"recipe_id": recipe_id,
		"label": label,
		"ap_cost": ap_cost,
		"ingredients": ingredients,
		"needs_campfire": needs_campfire,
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
			"predicted_card_count": int(state.call("get_slot_count")) if state.has_method("get_slot_count") else cards.size(),
			"card_limit": int(state.call("get_card_limit")) if state.has_method("get_card_limit") else GameStateScript.MAX_CARDS,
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
	var predicted_count: int = int(state.call("get_slot_count_after", [target_index], preview_outputs)) if state.has_method("get_slot_count_after") else cards.size() + net_delta
	var card_limit: int = int(state.call("get_card_limit")) if state.has_method("get_card_limit") else GameStateScript.MAX_CARDS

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

	var place_block: StringName = _get_place_block_reason(recipe)
	if not place_block.is_empty():
		return {"ok": false, "reason": place_block, "recipe_id": recipe_id}

	var lights_fire: bool = recipe.has("install_campfire")
	var warmth: Dictionary = {}
	var cost: int = _get_recipe_ap_cost(recipe, state)
	if cost > 0:
		if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "recipe_id": recipe_id}
		if lights_fire:
			state.set("by_fire", true) # 불을 피우는 동안에는 한파에도 체온이 내려가지 않는다
		if not state.has_method("consume_ap") or not bool(state.call("consume_ap", cost)):
			return {"ok": false, "reason": &"insufficient_ap", "recipe_id": recipe_id}

	var backup: Array = state.call("get_cards") as Array
	var is_batch_all: bool = bool(recipe.get("batch_all", false)) and ingredients.size() == 1
	var batch_count: int = 1
	if is_batch_all:
		var batch_ing: String = str(ingredients[0])
		batch_count = 0
		while bool(state.call("remove_card_by_id", batch_ing)):
			batch_count += 1
	else:
		for raw_id: Variant in ingredients:
			state.call("remove_card_by_id", str(raw_id))

	var out_id: String = str(recipe.get("id", String(recipe_id)))
	var output_card: Dictionary = _build_item_card(out_id, (recipe.get("tags", []) as Array).duplicate())
	if recipe.has("default_durability") or not inherit_from.is_empty():
		output_card["durability"] = inherited_durability
	if recipe.has("output_charges"):
		var out_ch: int = maxi(1, int(recipe.get("output_charges", 1)))
		output_card["charges"] = out_ch
		output_card["max_charges"] = out_ch
	if lights_fire:
		warmth = _light_campfire(state, GameStateScript.DEFAULT_CAMPFIRE_TEMP_GAIN)
	elif is_repair:
		output_card = state.call("repair_gear", int(recipe["repair_amount"])) as Dictionary
	elif is_reload:
		output_card = state.call("reload_firearm") as Dictionary
	else:
		for _b: int in range(maxi(1, batch_count)):
			if not bool(state.call("add_card", output_card.duplicate(true), true)):
				state.call("restore_cards", backup)
				if cost > 0:
					state.call("restore_ap", cost, true)
				return {"ok": false, "reason": &"add_card_failed", "recipe_id": recipe_id}
	_gain_action_exp(state, &"craft")
	return {
		"ok": true,
		"reason": &"",
		"deterministic": true,
		"recipe_id": recipe_id,
		"lit_campfire": lights_fire,
		"warmth": warmth,
		"repaired": is_repair,
		"reloaded": is_reload,
		"ap_cost": cost,
		"output_count": maxi(1, batch_count),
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

	_gain_action_exp(state, &"dismantle")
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
# 모닥불: 불이 없는 칸이면 재료로 바로 피우고, 불이 타는 칸이면 하루 한 번 AP 1로 불멍을 한다. 피울 때와 불멍 때 체온이 조금 오른다.
# ==============================================================================
## 지금 칸에서 모닥불 행동을 하면 무엇을 쓰는지. source: "warm"(이미 있는 불) / "matches" / "card"(예전 저장의 모닥불 카드) / "branches" / ""(재료 없음)
## 행동력이 덜 드는 쪽을 먼저 쓴다.
func get_campfire_plan(game_state_override: Node = null, warm_ap_cost: int = 1) -> Dictionary:
	var state: Node = _resolve_game_state(game_state_override)
	if is_on_campfire():
		return {"source": "warm", "recipe": &"", "ap_cost": maxi(0, warm_ap_cost)}
	var branch_ap: int = _get_recipe_ap_cost(DETERMINISTIC_CRAFT_RECIPES[&"campfire"], state)
	if state != null and state.has_method("count_cards_by_id"):
		var branches: int = int(state.call("count_cards_by_id", "branch"))
		if branches >= 1 and int(state.call("count_cards_by_id", "matches")) >= 1:
			return {"source": "matches", "recipe": &"campfire_matches", "ap_cost": 0}
		if int(state.call("count_cards_by_id", "campfire")) >= 1:
			return {"source": "card", "recipe": &"", "ap_cost": branch_ap}
		if branches >= 2:
			return {"source": "branches", "recipe": &"campfire", "ap_cost": branch_ap}
	return {"source": "", "recipe": &"", "ap_cost": branch_ap}


func get_campfire_block_reason(game_state_override: Node = null, warm_ap_cost: int = 1) -> StringName:
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
	if not state.has_method("count_cards_by_id") or not state.has_method("warm_body_temp"):
		return &"invalid_game_state"
	if _hex_grid == null or not _hex_grid.has_tile(_hex_grid.player_coord):
		return &"missing_hex_grid"

	var plan: Dictionary = get_campfire_plan(state, warm_ap_cost)
	if str(plan["source"]).is_empty():
		return &"missing_campfire"
	if plan["source"] == "warm":
		if int(state.get("fire_rest_day")) == int(state.get("day")):
			return &"fire_rested"
		if int(state.call("get_sanity")) >= 100 and float(state.get("body_temp")) >= GameStateScript.DEFAULT_BODY_TEMP:
			return &"sanity_full"
	return &"" if bool(state.call("can_consume_ap", int(plan["ap_cost"]))) else &"insufficient_ap"


func can_use_campfire(game_state_override: Node = null, warm_ap_cost: int = 1) -> bool:
	return get_campfire_block_reason(game_state_override, warm_ap_cost) == &""


func _light_campfire(state: Node, temp_gain: float) -> Dictionary:
	_hex_grid.set_tile_campfire(_hex_grid.player_coord, true)
	state.set("by_fire", true)
	return _warm_by_fire(state, temp_gain)


## 정상 체온을 넘지 않게 데운다
func _warm_by_fire(state: Node, temp_gain: float) -> Dictionary:
	var missing_temp: float = maxf(0.0, GameStateScript.DEFAULT_BODY_TEMP - float(state.get("body_temp")))
	return state.call("warm_body_temp", minf(temp_gain, missing_temp)) as Dictionary


## 결과의 placed가 true면 이번에 불을 새로 피운 것이고, source는 무엇을 썼는지다 (get_campfire_plan).
func use_campfire(
	game_state_override: Node = null,
	warm_ap_cost: int = 1,
	temp_gain: float = GameStateScript.DEFAULT_CAMPFIRE_TEMP_GAIN
) -> Dictionary:
	var block_reason: StringName = get_campfire_block_reason(game_state_override, warm_ap_cost)
	if not block_reason.is_empty():
		return {"ok": false, "reason": block_reason}

	var state: Node = _resolve_game_state(game_state_override)
	var plan: Dictionary = get_campfire_plan(state, warm_ap_cost)
	var is_placing: bool = plan["source"] != "warm"
	var warm_res: Dictionary = {}
	var sanity_before: int = int(state.call("get_sanity")) if state.has_method("get_sanity") else 100
	if not StringName(plan["recipe"]).is_empty():
		var lit: Dictionary = craft_deterministic(plan["recipe"], state)
		if not bool(lit["ok"]):
			return {"ok": false, "reason": lit["reason"]}
		warm_res = lit["warmth"]
	else:
		state.set("by_fire", true)
		state.call("consume_ap", int(plan["ap_cost"]))
		if is_placing:
			state.call("remove_card_by_id", "campfire")
			warm_res = _light_campfire(state, temp_gain)
		else:
			# 모닥불 '불멍': 체온과 정신력 회복, 하루 한 번
			state.set("fire_rest_day", int(state.get("day")))
			warm_res = _warm_by_fire(state, temp_gain)
			if state.has_method("apply_vital_deltas"):
				state.call("apply_vital_deltas", 0, -CAMPFIRE_MIND_REST_SANITY, 0, 0)
	var sanity_after: int = int(state.call("get_sanity")) if state.has_method("get_sanity") else sanity_before
	return {
		"placed": is_placing,
		"source": plan["source"],
		"ok": bool(warm_res.get("ok", false)) or not is_placing,
		"reason": &"",
		"ap_cost": int(plan["ap_cost"]),
		"body_temp_before": float(warm_res.get("body_temp_before", 36.5)),
		"body_temp_after": float(warm_res.get("body_temp_after", 36.5)),
		"temp_gained": float(warm_res.get("temp_gained", 0.0)),
		"sanity_before": sanity_before,
		"sanity_after": sanity_after,
		"sanity_gained": maxi(0, sanity_after - sanity_before),
	}
