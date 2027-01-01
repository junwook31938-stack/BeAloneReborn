class_name HexGrid
extends RefCounted
## pointy-top axial(Vector2i(q, r)) 기반 헥스 맵·시야(Fog of War)·이동 로직을 담당한다.
##
## 설계 원칙:
## - 렌더링/UI에 의존하지 않는 순수 코어 로직 모듈(godot/scripts/core/).
## - 확정 지형 테이블(plain/forest/hill/mountain/water)과 기본 시야 반경 2를 따른다.
## - Autoload GameState가 없어도 파싱·단위 테스트에서 크래시 나지 않도록 동적 조회 및 주입을 지원한다.

# ==============================================================================
# 시그널
# ==============================================================================
signal player_moved(coord: Vector2i)
signal move_rejected(coord: Vector2i, reason: StringName)
signal visibility_changed()
signal grid_changed()

# ==============================================================================
# 상수 및 열거형
# ==============================================================================
enum VisibilityState {
	UNEXPLORED,
	EXPLORED,
	VISIBLE,
}

const DEFAULT_VISION_RADIUS: int = 2
# V2-16: 강·도로는 PATH_REGION_SIZE칸 구역마다 한 번 계획하고, 타일은 생성될 때 계획을 따른다.
const PATH_REGION_SIZE: int = 13
const PATH_REGION_HALF: int = 6
const PATH_PLAN_KINDS: Array[String] = ["river", "road", "lake", "city", "bridge", "landing"]
const RIVER_MARGIN: int = 4        # 강은 구역 안쪽 9×9에만 두어 이웃 구역의 강과 닿지 않는다
const MIN_RIVER_LENGTH: int = 5
const MAX_RIVER_LENGTH: int = 15
const RIVER_REGION_CHANCE: float = 0.75
const RIVER_BRANCH_CHANCE: float = 0.6 # 시작 구역이 아닌 강이 세 갈래로 갈라질 확률
const RIVER_BRANCH_MIN: int = 3
const RIVER_BRANCH_MAX: int = 4
const ROAD_GATE_CHANCE: float = 0.65 # 이웃 구역과 도로가 이어질 확률
const MIN_ROAD_COMPONENT: int = 3
const SQRT3: float = 1.7320508075688772
const HOSTILE_ENTITY_TYPES: Array[StringName] = [
	&"zombie",
	&"raider",
	&"feral_dog",
	&"scavenger",
	&"infected_brute",
	&"armored_stalker",
	&"pack_alpha",
]
# 덫을 알아보고 피해 가는 적. 나머지(좀비·들개·거구)는 그대로 밟는다.
const TRAP_AWARE_TYPES: Array[StringName] = [&"raider", &"scavenger", &"armored_stalker"]
# 습지에 들어가면 빠져나오지 못하는 적
const MARSH_STUCK_TYPES: Array[StringName] = [&"zombie"]
const MARSH_SINK_TURNS: int = 2 # 습지에 빠진 뒤 이만큼 턴이 끝나면 가라앉아 사라진다
const TRAP_DAMAGE: int = 8
const TRAP_BREAKER_TYPE: StringName = &"infected_brute" # 밟은 덫을 부순다
const CAMP_SHY_TYPES: Array[StringName] = [&"raider", &"scavenger"] # 생존자 캠프 사람들과는 싸우려 하지 않는다
# 플레이어를 한 번 보면 시야를 벗어나도 끝까지 쫓는 적 (member의 hunting이 true)
const HUNTER_TYPE: StringName = &"armored_stalker"
const HUNT_SEARCH_STEPS: int = 24
# 냄새로 찾는 적: 은엄폐와 가려진 시야를 무시하고, 농지에서는 더 멀리서 맡는다
const SCENT_TYPES: Array[StringName] = [&"feral_dog", &"pack_alpha"]
const DOG_SLOW_TERRAINS: Array[StringName] = [TERRAIN_FOREST, TERRAIN_MARSH] # 들개가 1칸만 움직이는 지형
# 눈앞에서 놓치면 마지막으로 본 곳까지 가서 찾아보는 적 (사람)
const SEARCHER_TYPES: Array[StringName] = [&"raider", &"scavenger"]
# 눈앞의 것만 쫓는 적: 흔적을 읽지 못하고, 은엄폐하는 모습을 봤어도 그 안의 사람은 찾지 못한다
const ZOMBIE_TYPES: Array[StringName] = [&"zombie", &"infected_brute"]
const TRACES_FOLLOW_MIN: int = 3 # 흔적이 이만큼 쌓이면 가까운 약탈자가 따라온다
const TRACES_FOLLOW_RANGE: int = 6
const DESPAWN_DISTANCE: int = 10 # 이보다 멀어진 적은 턴이 끝날 때 지운다. 상한이 멀리 두고 온 적으로 차지 않게 한다
const SWARM_DISTANCE: Vector2i = Vector2i(3, 4) # 소음에 몰려드는 좀비가 나타나는 거리(칸): 최소, 최대
const SWARM_WAKE_DISTANCE_MIN: int = 2 # 숨어 있던 좀비는 더 가까운 곳에서도 깨어난다
const SWARM_WAKE_TERRAINS: Array[StringName] = [TERRAIN_FOREST, TERRAIN_RUINS] # 좀비가 잠들어 있는 곳. 플레이어가 보고 있는 칸에서도 나타날 수 있다
const SWARM_WAKE_CHANCE: float = 0.5 # 근처에 숨은 곳이 있을 때 몰려오는 좀비 하나하나가 그곳에서 깨어날 확률
const FARMLAND_SCENT_BONUS: int = 2
const RUINS_AMBUSH_CHANCE: float = 0.15 # 처음 들어간 폐허에서 숨어 있던 좀비가 나올 확률
const RUINS_AMBUSH_FIRST_DAY: int = 2
const TRACKER_RANGE: int = 4 # 새 적이 나타날 자리가 없을 때 이 거리 안의 적이 흔적을 따라온다
const ENTITY_MEMBER_KEYS: Array[String] = ["type", "label", "threat", "hp_damage", "stuck_turns", "hunting", "horde"]

const TERRAIN_PLAIN: StringName = &"plain"
const TERRAIN_FOREST: StringName = &"forest"
const TERRAIN_HILL: StringName = &"hill"
const TERRAIN_MOUNTAIN: StringName = &"mountain"
const TERRAIN_WATER: StringName = &"water"
const TERRAIN_RIVER: StringName = &"river"
const TERRAIN_MARSH: StringName = &"marsh"
const TERRAIN_RUINS: StringName = &"ruins"
const TERRAIN_FARMLAND: StringName = &"farmland"
const TERRAIN_WASTELAND: StringName = &"wasteland"
const TERRAIN_CITY: StringName = &"city"
const TERRAIN_LAKE: StringName = &"lake"

const RISK_SAFE: StringName = &"safe"
const RISK_MEDIUM: StringName = &"medium"
const RISK_HIGH: StringName = &"high"

# 지도에 보이는 이벤트의 배치 확률(%). 시설과 이벤트는 드문드문 보여야 찾아가는 재미가 있다.
# 새로 생기는 칸에는 일차별 event_chance_bonus의 일부만 더한다.
const TILE_EVENT_PCT: int = 12
const TILE_EVENT_BONUS_SHARE: float = 0.15
const GOLDEN_CHEST_PCT: float = 0.3 # 새 칸에 황금 상자가 놓일 확률(%). 한 판에 한 번 볼까 말까 한 정도
const GOLDEN_CHEST: StringName = &"golden_chest"
const HIDDEN_EVENT_PCT: int = 10 # 지도에 표시가 없는 칸에 처음 들어섰을 때 이벤트를 만날 확률(%). 미니어처를 늘리지 않고 만남을 늘린다
const TERRAIN_PATCH_SPACING: int = 2 # 지형 덩어리 중심 사이 간격(칸). 덩어리 평균 크기는 이 값의 제곱이다
const RISK_LABELS: Dictionary = {
	RISK_SAFE: "안전",
	RISK_MEDIUM: "보통",
	RISK_HIGH: "위험",
}

# V2-16 기존 지형 일부를 신규 지형으로 바꾸는 확률: [신규 지형, 누적 확률]
const TERRAIN_VARIANTS: Dictionary = {
	TERRAIN_PLAIN: [[TERRAIN_FARMLAND, 0.14], [TERRAIN_RUINS, 0.24]],
	TERRAIN_FOREST: [[TERRAIN_MARSH, 0.20]],
	TERRAIN_HILL: [[TERRAIN_RUINS, 0.10]],
	TERRAIN_MOUNTAIN: [[TERRAIN_WASTELAND, 0.40]],
}

const EVENT_FIT_ATTEMPTS: int = 8
const MOVE_RANGE_MAX_STEPS: int = 12 # 도로 보너스를 써도 하루 AP로는 이보다 멀리 걷지 못한다

const POI_NONE: StringName = &""
const POI_HOUSE: StringName = &"house"
const POI_TENT: StringName = &"tent"
const POI_SUPPLY_POST: StringName = &"supply_post"
const POI_WINDMILL: StringName = &"windmill"
const POI_CAVE: StringName = &"cave"
const POI_LAB: StringName = &"lab"

const POI_TABLE: Dictionary = {
	POI_HOUSE: {"label": "폐가", "short": "집", "default_drops": 2},
	POI_TENT: {"label": "야영 텐트", "short": "텐", "default_drops": 2},
	POI_SUPPLY_POST: {"label": "보급 초소", "short": "초", "default_drops": 3},
	POI_WINDMILL: {"label": "풍차", "short": "풍", "default_drops": 2},
	POI_CAVE: {"label": "동굴", "short": "굴", "default_drops": 1},
	POI_LAB: {"label": "연구소", "short": "연", "default_drops": 3},
}

# 시설마다 어울리는 지형. 여기 없는 지형(습지 등)에는 새로 놓지 않는다. 표에 없는 시설은 저마다의 규칙을 따른다.
const POI_TERRAINS: Dictionary = {
	POI_HOUSE: [TERRAIN_PLAIN, TERRAIN_FARMLAND, TERRAIN_RUINS, TERRAIN_CITY, TERRAIN_HILL],
	POI_TENT: [TERRAIN_PLAIN, TERRAIN_FARMLAND, TERRAIN_FOREST, TERRAIN_HILL],
	POI_SUPPLY_POST: [TERRAIN_PLAIN, TERRAIN_FARMLAND, TERRAIN_FOREST, TERRAIN_HILL, TERRAIN_RUINS, TERRAIN_CITY],
	POI_WINDMILL: [TERRAIN_PLAIN, TERRAIN_FARMLAND],
	POI_CAVE: [TERRAIN_HILL, TERRAIN_FOREST, TERRAIN_PLAIN],
}
const POI_SUBSTITUTES: Dictionary = {POI_HOUSE: POI_TENT, POI_TENT: POI_HOUSE} # 숲의 집은 텐트로, 폐허·도시의 텐트는 집으로

# 진입·설치 시 거점(GameState.has_shelter)으로 인정하는 POI
const SHELTER_POI_TYPES: Array[StringName] = [POI_HOUSE, POI_TENT, POI_CAVE]

# 도시·호수는 구역(PATH_REGION_SIZE)마다 한 번 계획하는 3~6칸 덩어리. 첫 화면은 그대로 두려고 시작 지점에서 떨어뜨린다.
const CLUSTER_MIN_SIZE: int = 3
const CLUSTER_MAX_SIZE: int = 6
const CLUSTER_HOME_DISTANCE: int = 4
const CITY_REGION_CHANCE: float = 0.55 # 시작 구역은 항상 있다
const LAKE_REGION_CHANCE: float = 0.60 # 강이 있는 구역에만, 강 끝에 붙여서
const CITY_ENEMY_CHANCE: float = 0.35  # 도시 칸이 처음 드러날 때 적이 있을 확률 (상한은 지킨다)
const WINDMILL_CHANCE: float = 0.02    # 평지·농지
const CAVE_CHANCE: float = 0.06        # 언덕이거나 산에 붙은 칸
const WINDMILL_SCOUT_RADIUS: int = 4

# 확정 지형 테이블:
# - plain: 1 AP, passable = true
# - forest: 2 AP, passable = true
# - hill: 2 AP, passable = true
# - mountain: passable = false (시야 차단)
# - water: passable = false
const TERRAIN_TABLE: Dictionary = {
	TERRAIN_PLAIN: {"label": "평지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_FOREST: {"label": "숲", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 1},
	TERRAIN_HILL: {"label": "언덕", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_HIGH, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_MOUNTAIN: {"label": "산", "move_cost": -1, "passable": false, "blocks_vision": true, "forageable": false, "risk_level": RISK_HIGH, "provides_cover": true, "vision_penalty": 0},
	TERRAIN_WATER: {"label": "강", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_RIVER: {"label": "강", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0},
	TERRAIN_MARSH: {"label": "습지", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 1, "note": "은엄폐 · 채수 가능 · 시야-1"},
	TERRAIN_RUINS: {"label": "폐허", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": true, "vision_penalty": 0, "note": "은엄폐 · 폐품 파밍"},
	TERRAIN_FARMLAND: {"label": "농지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_MEDIUM, "provides_cover": false, "vision_penalty": 0, "vision_bonus": 1, "note": "시야+1 · 식량 · 은신 불리"},
	TERRAIN_WASTELAND: {"label": "황무지", "move_cost": 1, "passable": true, "blocks_vision": false, "forageable": false, "risk_level": RISK_MEDIUM, "provides_cover": false, "vision_penalty": 0, "note": "채집할 것이 없음 · 은신 불리"},
	TERRAIN_CITY: {"label": "도시", "move_cost": 2, "passable": true, "blocks_vision": false, "forageable": true, "risk_level": RISK_HIGH, "provides_cover": true, "vision_penalty": 0, "note": "적 밀집 · 의약품·도구 · 은엄폐"},
	TERRAIN_LAKE: {"label": "호수", "move_cost": -1, "passable": false, "blocks_vision": false, "forageable": false, "risk_level": RISK_SAFE, "provides_cover": false, "vision_penalty": 0, "note": "옆 칸에서 채수"},
}

# 도감 '타일'에 적는 지형별 특징. 수치는 위 상수와 함께 바꾼다.
const TERRAIN_GUIDE_ORDER: Array[StringName] = [
	TERRAIN_PLAIN, TERRAIN_FOREST, TERRAIN_HILL, TERRAIN_MARSH, TERRAIN_RUINS, TERRAIN_FARMLAND, TERRAIN_CITY,
	TERRAIN_WASTELAND, TERRAIN_RIVER, TERRAIN_LAKE, TERRAIN_MOUNTAIN,
]
const TRACKS_TRAIT: String = "가끔 토끼나 사슴의 발자국이 있습니다. 며칠 안에 따라가면 사냥할 수 있습니다"
const SNARE_TRAIT: String = "발자국 길목에 덫을 놓고 자리를 비우면 밤사이 동물이 걸리기도 합니다"
const TERRAIN_TRAITS: Dictionary = { # [겪은 일의 이름(discover_trait), 도감 문구]
	TERRAIN_PLAIN: [["enter:plain", "걷기 쉬워 AP가 적게 들지만 숨을 곳이 없습니다"], ["fast", "방랑 약탈꾼은 평지에서 한 턴에 2칸 움직입니다"]],
	TERRAIN_FOREST: [["enter:forest", "숨으면 눈으로 찾는 적은 나를 찾지 못합니다"], ["witness", "들어가는 모습을 본 사람과 짐승은 그곳까지 쫓아옵니다. 좀비는 찾지 못합니다"], ["scent", "들개와 무리 우두머리는 숨어도 냄새로 찾아냅니다"], ["tracks", TRACKS_TRAIT], ["snare_catch", SNARE_TRAIT]],
	TERRAIN_HILL: [["hill_first", "언덕에 먼저 서 있다가 싸우면 첫 공격이 +2 됩니다"], ["hill_late", "적이 있는 언덕으로 올라가 싸우면 받지 못합니다"]],
	TERRAIN_MARSH: [["enter:marsh", "숨으면 눈으로 찾는 적은 나를 찾지 못합니다"], ["marsh_stuck", "좀비는 습지를 피하지 않습니다. 빠지면 나오지 못하고 2턴 뒤 가라앉습니다"]],
	TERRAIN_RUINS: [["enter:ruins", "숨으면 눈으로 찾는 적은 나를 찾지 못합니다"], ["ruins_ambush", "2일차부터 처음 들어갈 때 15% 확률로 숨어 있던 좀비가 덤빕니다"]],
	TERRAIN_FARMLAND: [["farmland_scent", "들개와 무리 우두머리가 냄새를 맡아 5칸 떨어진 곳에서도 알아챕니다"], ["farmland_noise", "소음이 났을 때 숨기 어렵습니다"], ["tracks", TRACKS_TRAIT], ["snare_catch", SNARE_TRAIT]],
	TERRAIN_CITY: [["enter:city", "숨으면 눈으로 찾는 적은 나를 찾지 못합니다"], ["city_noise", "소리가 한 칸 더 멀리 퍼집니다"]],
	TERRAIN_RIVER: [["near:river", "옆 칸에서 물을 뜰 수 있습니다"], ["cross:river", "뗏목이나 갈고리 밧줄이 있으면 건널 수 있습니다"], ["bridge:river", "다리가 놓인 칸은 도구 없이 걸어서 건널 수 있습니다"]],
	TERRAIN_LAKE: [["near:lake", "건널 수 없지만 옆 칸에서 물을 뜰 수 있습니다"]],
	TERRAIN_MOUNTAIN: [["near:mountain", "시야를 가립니다"], ["cross:mountain", "갈고리 밧줄이 있으면 넘을 수 있습니다"]],
	TERRAIN_WASTELAND: [["enter:wasteland", "빠르게 지나갈 수 있지만 채집할 것도 숨을 곳도 없습니다"]],
}

const VISIBILITY_NAMES: Dictionary = {
	VisibilityState.UNEXPLORED: &"unexplored",
	VisibilityState.EXPLORED: &"explored",
	VisibilityState.VISIBLE: &"visible",
}

# pointy-top axial 6방향 인접 벡터 (E, NE, NW, W, SW, SE)
const AXIAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

# ==============================================================================
# 상태 필드
# ==============================================================================
var vision_radius: int = DEFAULT_VISION_RADIUS
var player_coord: Vector2i = Vector2i.ZERO
var last_witness_count: int = 0 # 마지막 이동에서 플레이어가 숲으로 들어가는 것을 본 적의 수
var last_approach_trap: Dictionary = {} # 마지막 approach_player에서 덫을 밟은 결과 (_spring_trap 참고)
var last_ruins_ambush: bool = false # 방금 이동에서 폐허에 숨어 있던 좀비가 나왔는지
var last_scout_count: int = 0 # 방금 이동에서 풍차로 새로 드러난 칸 수
var last_river_crossing: Dictionary = {} # 마지막 이동이 도하였으면 {"river", "item_id"}
var last_move_left_fire: bool = false # 마지막 이동으로 떠난 칸의 모닥불이 꺼졌는지
var last_player_coord: Vector2i = Vector2i.ZERO
var animal_trail: Dictionary = {} # 토끼·사슴 발자국 한 줄기 (HuntingSystem 참고)
var next_trail_day: int = 0 # 이 날부터 새 발자국을 찾을 수 있다
const SCOUT_AP_COST: int = 1
const SCOUT_MIN_RADIUS: int = 4
const SCOUT_MAX_RADIUS: int = 12
const SCOUT_PIN_LIMIT: int = 2
var compass_pins: Array[Dictionary] = [] # 원거리 정찰 나침반 단서 (최대 2개): {"coord", "kind", "label", "direction", "distance", "dir_index"}
var forest_scout_coord: Variant = null # 현재 정찰해 시야 페널티가 해제된 숲 타일 좌표 (이동하면 해제)
var nests: Dictionary = {} # 좀비 둥지: 칸 -> 생긴 날 (NestSystem 참고)
var traders: Dictionary = {} # 떠돌이 상인과 생존자 캠프: 칸 -> 상태 (TradeSystem 참고)
var last_special_visit: Dictionary = {} # 마지막 이동에서 특수 타일이 준 효과 (SpecialTiles.enter_tile 참고)
var last_track_step: StringName = &"" # 마지막 이동에서 발자국에 일어난 일 (HuntingSystem.enter_tile 참고)
## 연속 도로 이동 보너스: 도로 1칸(1AP)을 걸으면 이어지는 다음 도로 칸은 0AP로 이동한다.
# 구역(Vector2i) -> {"river": {좌표: true}, "road": {좌표: true}}
var _path_plans: Dictionary = {}
var _new_discoveries: Array[Dictionary] = [] # 아직 화면에 알리지 않은 특수 타일 발견 (take_discoveries로 꺼낸다)
var _home_lab: Dictionary = {} # {"seed": 맵 시드, "coord": 꼭 있는 연구소 자리 또는 null}
var is_terrain_clustered: bool = true # 같은 지형을 뭉쳐서 만드는 맵인지. 이 값이 없는 구버전 세이브는 칸마다 따로 뽑던 방식을 이어 쓴다
var road_bonus_ready: bool = false
## 직전 이동이 0AP 도로 보너스였는지 (소음 보정 판정용)
var last_move_used_road_bonus: bool = false
## 소음 이벤트 표시 정보 {"source": 소리가 난 칸, "enemy": 접근 중인 적의 칸}. 턴이 끝나면 사라지며 저장하지 않는다.
var noise_alert: Dictionary = {}
var tracked_traces: int = 0 # 지금 쌓인 흔적. ForagingSystem이 알려 주며, 약탈자의 예상 경로에 쓴다
var sightings: Dictionary = {} # 시야에서 벗어난 적을 마지막으로 본 칸 (SightingSystem 참고)
var smoke: Dictionary = {} # 연막탄을 쓴 칸과 날 {"coord", "day"}. 그날 그 칸에 있으면 적이 찾지 못한다
var map_seed: int = 2026
var dynamic_expansion_enabled: bool = true

# 적 출현량. 개발자 모드 밸런스 패널에서 바꿀 수 있다 (GameState.BALANCE_PARAMS)
const ENEMY_CAP_MIN: int = 8
const ENEMY_CAP_MAX: int = 20
const ENEMY_SPAWN_PER_TURN: int = 6
const ENEMY_SPAWN_INFO: Dictionary = { # [이름, 위협]
	&"zombie": ["좀비", "낮음"], &"raider": ["약탈꾼", "보통"], &"feral_dog": ["야생 들개", "낮음"], &"scavenger": ["방랑 약탈꾼", "보통"],
	&"infected_brute": ["감염된 거구", "높음"], &"armored_stalker": ["장갑 추적자", "높음"], &"pack_alpha": ["무리 우두머리", "높음"],
}
const ENEMY_POOL_WEIGHTS: Array = [ # [시작하는 날, 종류별 비중]
	[1, {&"zombie": 3, &"raider": 1, &"feral_dog": 1}],
	[2, {&"zombie": 5, &"raider": 1, &"feral_dog": 1, &"scavenger": 1, &"infected_brute": 1}],
	[4, {&"zombie": 7, &"raider": 2, &"feral_dog": 2, &"scavenger": 1, &"infected_brute": 1, &"armored_stalker": 1, &"pack_alpha": 1}],
	[20, {&"zombie": 7, &"raider": 2, &"feral_dog": 2, &"scavenger": 1, &"infected_brute": 2, &"armored_stalker": 2, &"pack_alpha": 1}],
]
const ENEMY_SHARES: Dictionary = {&"zombie": 110, &"raider": 90, &"feral_dog": 100, &"scavenger": 80, &"infected_brute": 30, &"armored_stalker": 50, &"pack_alpha": 50} # 위 비중에 곱하는 비율(%). 관리자 화면에서 바꾼다
const TRACKER_POOL: Array[Dictionary] = [ # 흔적을 따라오는 적
	{"type": &"raider", "label": "약탈꾼", "threat": "보통"},
	{"type": &"raider", "label": "약탈꾼", "threat": "보통"},
	{"type": &"scavenger", "label": "방랑 약탈꾼", "threat": "보통"},
]
const WANDER_SPAWN_CHANCE: float = 0.15 # 새로 밝혀지는 칸에 배회하는 적이 있을 확률
const WANDER_SPAWN_FIRST_DAY: int = 2
const ENEMY_DETECT_RANGE: int = 3
const LAST_SEEN_SEARCH_STEPS: int = 12 # 목격한 숲까지 걸어갈 수 있는지 찾아보는 최대 걸음 수
# 강을 건너는 도구. 앞에 있는 것부터 쓰고, 쓰면 없어진다
const NO_LANDING: Vector2i = Vector2i(999999, 999999)
const RIVER_CROSS_TOOLS: Array[Dictionary] = [
	{"id": "raft", "ap": 1},
	{"id": "grappling_hook", "ap": 2, "climbs": true},
]

# key: Vector2i(q, r) -> value: {"coord", "terrain", "visibility", "visit_count", "poi_type", "drop_count", "depleted", ...}
var _tiles: Dictionary = {}
var _visible_coords: Dictionary = {} # 현재 VISIBLE 상태인 좌표 집합 (update_visibility_from O(R^2) 최적화)
# GDD [UI-01]: 타일별 방문 횟수 기록 (방문 후 이탈 또는 재진입 시 "이미 지나간 타일")
var _visit_counts: Dictionary = {}
var _game_state: Node = null


func _init(game_state: Node = null) -> void:
	_game_state = game_state


# ==============================================================================
# GameState 안전 연결 (Autoload 미존재 방어)
# ==============================================================================
func set_game_state(game_state: Node) -> void:
	_game_state = game_state


func get_game_state() -> Node:
	return _resolve_game_state(null)


func _resolve_game_state(override_state: Node) -> Node:
	if override_state != null and is_instance_valid(override_state):
		return override_state
	if _game_state != null and is_instance_valid(_game_state):
		return _game_state
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var tree: SceneTree = main_loop as SceneTree
		if tree.root != null:
			return tree.root.get_node_or_null("GameState")
	return null


# ==============================================================================
# 타일·맵 구성
# ==============================================================================
func clear() -> void:
	_tiles.clear()
	_visible_coords.clear()
	_visit_counts.clear()
	sightings.clear()
	player_coord = Vector2i.ZERO
	animal_trail = {}
	next_trail_day = 0
	nests.clear()
	traders.clear()
	compass_pins.clear()
	forest_scout_coord = null
	_new_discoveries.clear()
	smoke = {}
	noise_alert.clear()
	road_bonus_ready = false
	grid_changed.emit()


func set_tile(
	coord: Vector2i,
	terrain: StringName,
	visibility: VisibilityState = VisibilityState.UNEXPLORED
) -> bool:
	if not TERRAIN_TABLE.has(terrain):
		push_warning("HexGrid.set_tile: 알 수 없는 지형(%s)입니다." % String(terrain))
		return false

	var prev_visits: int = maxi(0, int(_visit_counts.get(coord, 0)))
	_tiles[coord] = {
		"coord": coord,
		"terrain": terrain,
		"visibility": visibility,
		"visit_count": prev_visits,
		"poi_type": POI_NONE,
		"drop_count": -1,
		"depleted": false,
		"has_road": false,
		"has_bridge": false,
		"has_campfire": false,
		"trap": 0,
		"entity": {},
		"event_id": &"",
		"event_consumed": false,
		"event_threat": &"",
		"special_type": &"",
		"special_category": "",
		"discovered": false,
		"loot_tier": 0,
		"deep_searched": false,
		"special_used": false,
		"special_day": 0,
		"scouted": false,
	}
	if visibility == VisibilityState.VISIBLE:
		_visible_coords[coord] = true
	else:
		_visible_coords.erase(coord)
	return true


func has_tile(coord: Vector2i) -> bool:
	return _tiles.has(coord)


func get_tile(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {}
	return (_tiles[coord] as Dictionary).duplicate()


func get_all_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if key is Vector2i:
			coords.append(key as Vector2i)
	return coords


func get_terrain(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	return StringName(tile.get("terrain", &""))


func get_terrain_info(terrain: StringName) -> Dictionary:
	if not TERRAIN_TABLE.has(terrain):
		return {}
	return (TERRAIN_TABLE[terrain] as Dictionary).duplicate()


func is_passable(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("passable", false)) or is_bridge_tile(coord)


func get_move_cost(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return -1
	if road_bonus_ready and is_road_step(player_coord, coord):
		return 0
	return _get_terrain_move_cost(coord)


## 도로 보너스를 뺀 지형 본래의 이동 비용
func _get_terrain_move_cost(coord: Vector2i) -> int:
	var terrain: StringName = TERRAIN_PLAIN if is_bridge_tile(coord) else get_terrain(coord)
	return int((TERRAIN_TABLE[terrain] as Dictionary).get("move_cost", -1))


## 남은 AP로 갈 수 있는 모든 칸. 좌표마다 {"cost": 드는 AP 합계, "path": 밟을 칸 순서(출발 칸 제외)}.
## 멈춰야 하는 칸(적·이벤트·둥지·위험 지역)은 도착지로만 쓰고 지나가지 않는다. 옆 칸은 예전과 같은 규칙(도하·등반 포함)을 따른다.
func get_move_range(game_state_override: Node = null) -> Dictionary:
	var result: Dictionary = {}
	var state: Node = _resolve_game_state(game_state_override)
	if state == null or state.get("current_ap") == null:
		return result
	var ap: int = int(state.get("current_ap"))
	# 비용이 같으면 적게 걷는 길을 고르도록 (비용, 걸음 수) 순서의 칸에 담아 차례로 꺼낸다. 도로의 0AP 보너스가 남았는지도 구분한다
	var buckets: Array[Array] = []
	for i: int in range((ap + 1) * MOVE_RANGE_MAX_STEPS):
		buckets.append([])
	var settled: Dictionary = {}
	for neighbor: Vector2i in get_neighbors(player_coord):
		if not can_move_to(neighbor, state):
			continue
		var crossing: Dictionary = get_river_crossing(neighbor, state)
		if not crossing.is_empty():
			result[neighbor] = {"cost": int(crossing["cost"]), "path": [neighbor] as Array[Vector2i]}
			continue
		var first_cost: int = get_move_cost(neighbor)
		(buckets[first_cost * MOVE_RANGE_MAX_STEPS] as Array).append([neighbor, first_cost > 0 and is_road_step(player_coord, neighbor), [neighbor] as Array[Vector2i]])
	for index: int in range(buckets.size()):
		var cost: int = index / MOVE_RANGE_MAX_STEPS
		for node: Array in buckets[index]:
			var coord: Vector2i = node[0]
			var has_bonus: bool = node[1]
			var path: Array[Vector2i] = node[2]
			var key: Vector3i = Vector3i(coord.x, coord.y, int(has_bonus))
			if settled.has(key):
				continue
			settled[key] = true
			if not result.has(coord):
				result[coord] = {"cost": cost, "path": path}
			if path.size() >= MOVE_RANGE_MAX_STEPS or not _can_walk_through(coord):
				continue
			for next: Vector2i in get_neighbors(coord):
				if next == player_coord or get_visibility(next) == VisibilityState.UNEXPLORED or not is_passable(next):
					continue
				var is_free: bool = has_bonus and is_road_step(coord, next)
				var next_cost: int = cost + (0 if is_free else _get_terrain_move_cost(next))
				if next_cost > ap:
					continue
				var next_path: Array[Vector2i] = path.duplicate()
				next_path.append(next)
				(buckets[next_cost * MOVE_RANGE_MAX_STEPS + path.size()] as Array).append([next, not is_free and is_road_step(coord, next), next_path])
	return result


## 플레이어가 아는 것만으로 판단한다. 안개 속의 적은 알려 주지 않는다.
func _can_walk_through(coord: Vector2i) -> bool:
	var event_state: StringName = StringName(get_tile_event_info(coord)["state"])
	return (
		event_state != &"active" and event_state != &"unknown"
		and not nests.has(coord)
		and not traders.has(coord)
		and not SpecialTiles.is_hazard(get_special_type(coord))
		and (get_visibility(coord) != VisibilityState.VISIBLE or get_tile_entity(coord).is_empty())
	)


## 두 타일이 맞닿은 도로 구간인지 (인접한 도로 타일은 항상 서로 연결된다).
func is_road_step(from_coord: Vector2i, to_coord: Vector2i) -> bool:
	return hex_distance(from_coord, to_coord) == 1 and is_road_tile(from_coord) and is_road_tile(to_coord)


## 정보창용 도로 요약. 도로가 아니면 빈 Dictionary.
func get_road_info(coord: Vector2i) -> Dictionary:
	if not is_road_tile(coord):
		return {}
	var links: int = get_connected_directions(coord, &"road").size()
	return {"links": links, "connected": links > 0, "free_now": get_move_cost(coord) == 0}


func blocks_vision(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("blocks_vision", false))


## GDD v0.3.6: 숲 타일 은엄폐(적 시야 상실·탐지 차단) 여부 및 시야 패널티 조회
func is_cover_tile(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return false
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("provides_cover", false)) or get_poi_type(coord) == POI_CAVE


func is_player_in_cover() -> bool:
	return is_cover_tile(player_coord)


## 칸 위에 작은 아이콘으로 알리는 상태. 들킴(noticed), 은신(hidden·smoke), 안전(camp·shelter). 평소에는 비어 있다.
## 들킴은 플레이어 칸에만 있고, 눈에 보이는 적만 센다.
func get_status_marks(coord: Vector2i) -> Array[StringName]:
	var marks: Array[StringName] = []
	if not has_tile(coord) or get_visibility(coord) == VisibilityState.UNEXPLORED:
		return marks
	var is_noticed: bool = coord == player_coord and get_hostile_entities().any(func(entry: Dictionary) -> bool:
		return get_visibility(entry["coord"]) == VisibilityState.VISIBLE and not is_ignored_at_camp(entry["entity"]) \
			and (is_hunting(entry["entity"]) or is_player_noticed_by(entry["entity"], entry["coord"])))
	if is_noticed:
		marks.append(&"noticed")
	elif is_in_smoke(coord):
		marks.append(&"smoke")
	elif is_cover_tile(coord):
		marks.append(&"hidden")
	if TradeSystem.get_kind(self, coord) == TradeSystem.CAMP:
		marks.append(&"camp")
	elif is_shelter_tile(coord):
		marks.append(&"shelter")
	return marks


## 플레이어 칸에 연막을 친다. 이번 턴에 이 칸에 있으면 찾지 못하고, 쫓아오던 적은 갈 곳을 잊는다.
func deploy_smoke() -> void:
	smoke = {"coord": player_coord, "day": _get_current_day()}
	noise_alert.clear()
	clear_player_trail(TRACES_FOLLOW_RANGE)
	grid_changed.emit()


func is_in_smoke(coord: Vector2i) -> bool:
	return not smoke.is_empty() and smoke["coord"] == coord and int(smoke["day"]) == _get_current_day()


func get_terrain_vision_penalty(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return 0
	if terrain == TERRAIN_FOREST and forest_scout_coord != null and forest_scout_coord == coord:
		return 0
	return maxi(0, int((TERRAIN_TABLE[terrain] as Dictionary).get("vision_penalty", 0)))


func get_effective_vision_radius(origin: Vector2i = player_coord, base_radius: int = -1) -> int:
	var effective_base: int = vision_radius if base_radius < 0 else maxi(1, base_radius)
	var state: Node = get_game_state()
	var relic_bonus: int = int(state.call("get_relic_effect", "vision_bonus")) if base_radius < 0 and state != null and state.has_method("get_relic_effect") else 0
	var gear_bonus: int = int(state.call("get_equipment_effect", "vision_bonus")) if base_radius < 0 and state != null and state.has_method("get_equipment_effect") else 0
	var storm_penalty: int = 1 if base_radius < 0 and state != null and CrisisSystem.is_final_storm_active(state, int(state.get("day"))) else 0
	return maxi(1, effective_base - get_terrain_vision_penalty(origin) + get_terrain_vision_bonus(origin) + relic_bonus + gear_bonus - storm_penalty)


## 농지처럼 트인 지형이면 시야 +1.
func get_terrain_vision_bonus(coord: Vector2i) -> int:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty():
		return 0
	return int((TERRAIN_TABLE[terrain] as Dictionary).get("vision_bonus", 0))


func _get_variant_roll(coord: Vector2i) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var source: Vector2i = _get_terrain_patch(coord) if is_terrain_clustered else coord # 덩어리째 같은 지형으로 바꾼다
	rng.seed = hash([map_seed, source.x, source.y, "terrain_variant"])
	return rng.randf()


## 농지가 될 수 있는 땅인지. 시드로만 정하므로 아직 만들지 않은 칸도 알 수 있다.
func is_field_ground(coord: Vector2i) -> bool:
	return _get_variant_roll(coord) < float(TERRAIN_VARIANTS[TERRAIN_PLAIN][0][1])


## 도로·이벤트·시설은 그대로 두고 지형만 신규 지형으로 바꾼다.
## 좌표별 별도 난수를 써서 기존 시드의 강·도로·적 배치가 바뀌지 않는다.
func _apply_terrain_variant(coord: Vector2i) -> void:
	var terrain: StringName = get_terrain(coord)
	if coord == Vector2i.ZERO or is_road_tile(coord) or not TERRAIN_VARIANTS.has(terrain):
		return
	var roll: float = _get_variant_roll(coord)
	for option: Array in TERRAIN_VARIANTS[terrain] as Array:
		if roll < float(option[1]):
			(_tiles[coord] as Dictionary)["terrain"] = option[0]
			return


## 적이 target_coord의 대상을 탐지할 수 있는지 판정한다.
## 숲 은엄폐 타일에 숨어 있으면(동일 타일 접촉 제외) 적 시야 상실·탐지 차단으로 false를 반환한다.
func can_enemy_detect_target(
	enemy_coord: Vector2i,
	target_coord: Vector2i,
	detection_range: int = 2
) -> bool:
	if not has_tile(enemy_coord) or not has_tile(target_coord):
		return false
	var dist: int = hex_distance(enemy_coord, target_coord)
	if dist == 0:
		return true
	if dist > maxi(1, detection_range):
		return false
	if is_cover_tile(target_coord) or is_in_smoke(target_coord):
		return false
	return has_line_of_sight(enemy_coord, target_coord)


## 적이 target_coord에 있는 플레이어를 알아채는 거리. 농지에서는 들개가 냄새를 맡아 더 멀리서 안다.
func get_enemy_detect_range(ent: Dictionary, target_coord: Vector2i = player_coord) -> int:
	return ENEMY_DETECT_RANGE + (FARMLAND_SCENT_BONUS if get_terrain(target_coord) == TERRAIN_FARMLAND and _has_member_of(ent, SCENT_TYPES) else 0)


static func _has_member_of(ent: Dictionary, types: Array[StringName]) -> bool:
	return get_entity_members(ent).any(func(member: Dictionary) -> bool: return types.has(StringName(str(member["type"]))))


## coord에 있는 이 적이 target_coord의 플레이어를 찾아낼 수 있는지. 짐승은 냄새로, 나머지는 눈으로 찾는다.
func is_player_noticed_by(ent: Dictionary, coord: Vector2i, target_coord: Vector2i = player_coord) -> bool:
	var detect_range: int = get_enemy_detect_range(ent, target_coord)
	if not is_in_smoke(target_coord) and _has_member_of(ent, SCENT_TYPES) and hex_distance(coord, target_coord) <= detect_range:
		return true
	return can_enemy_detect_target(coord, target_coord, detect_range)


static func is_hunting(ent: Dictionary) -> bool:
	return get_entity_members(ent).any(func(member: Dictionary) -> bool: return bool(member.get("hunting", false)))


## 지금 플레이어를 보고 있는 장갑 추적자에게 추적 표시를 남긴다. 표시는 쓰러질 때까지 지워지지 않는다.
func _mark_hunters() -> void:
	for entry: Dictionary in get_hostile_entities():
		var coord: Vector2i = entry["coord"]
		if not can_enemy_detect_target(coord, player_coord, get_enemy_detect_range(entry["entity"])):
			continue
		var ent: Dictionary = (_tiles[coord] as Dictionary)["entity"]
		for member: Dictionary in [ent] + (ent.get("members", []) as Array):
			if StringName(str(member["type"])) == HUNTER_TYPE:
				member["hunting"] = true


## 플레이어가 직접 겪은 특징을 도감에 연다.
func _discover(trait_id: String) -> void:
	var state: Node = get_game_state()
	if state != null and state.has_method("discover_trait"):
		state.call("discover_trait", trait_id)


## 서 있는 칸과 옆 칸, 눈에 보이는 적에게서 알 수 있는 특징을 도감에 연다.
func _discover_surroundings() -> void:
	_discover("bridge:river" if is_bridge_tile(player_coord) else "enter:%s" % get_terrain(player_coord))
	for neighbor: Vector2i in get_neighbors(player_coord):
		if has_tile(neighbor) and not is_passable(neighbor):
			_discover("near:%s" % (TERRAIN_RIVER if get_terrain(neighbor) == TERRAIN_WATER else get_terrain(neighbor)))
	for entry: Dictionary in get_hostile_entities():
		var coord: Vector2i = entry["coord"]
		if get_visibility(coord) != VisibilityState.VISIBLE or coord == player_coord:
			continue
		var dist: int = hex_distance(coord, player_coord)
		for member: Dictionary in get_entity_members(entry["entity"]):
			var type: StringName = StringName(str(member["type"]))
			if SCENT_TYPES.has(type) and is_player_noticed_by(member, coord):
				if is_cover_tile(player_coord):
					_discover("scent")
					_discover("scent:%s" % type)
				if dist > ENEMY_DETECT_RANGE:
					_discover("farmland_scent")
					_discover("farmland_scent:%s" % type)
			if ZOMBIE_TYPES.has(type) and is_cover_tile(player_coord) and dist <= ENEMY_DETECT_RANGE:
				_discover("zombie_blind")
			if bool(member.get("hunting", false)) and not can_enemy_detect_target(coord, player_coord, ENEMY_DETECT_RANGE):
				_discover("hunt")
			if is_stuck_in_marsh(coord, member):
				_discover("marsh_stuck")


func get_visibility(coord: Vector2i) -> VisibilityState:
	if not _tiles.has(coord):
		return VisibilityState.UNEXPLORED
	return int((_tiles[coord] as Dictionary).get("visibility", VisibilityState.UNEXPLORED)) as VisibilityState


func get_visibility_name(coord: Vector2i) -> StringName:
	var state: VisibilityState = get_visibility(coord)
	return StringName(VISIBILITY_NAMES.get(state, &"unexplored"))


func get_terrain_label(coord: Vector2i) -> String:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return "알 수 없음"
	if is_bridge_tile(coord):
		return "나무다리"
	return str((TERRAIN_TABLE[terrain] as Dictionary).get("label", String(terrain)))


func is_forageable(coord: Vector2i) -> bool:
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return false
	if is_tile_depleted(coord):
		return false
	if get_remaining_drop_count(coord) > 0 and not get_special_type(coord).is_empty():
		return true # 건물 안은 바깥 지형과 상관없이 뒤질 수 있다
	return bool((TERRAIN_TABLE[terrain] as Dictionary).get("forageable", false))


func get_risk_level(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	if tile.has("risk_level"):
		var custom_risk: StringName = StringName(tile["risk_level"])
		if RISK_LABELS.has(custom_risk):
			return custom_risk
	var terrain: StringName = get_terrain(coord)
	if terrain.is_empty() or not TERRAIN_TABLE.has(terrain):
		return RISK_SAFE
	var level: StringName = StringName((TERRAIN_TABLE[terrain] as Dictionary).get("risk_level", RISK_SAFE))
	var special: StringName = get_special_type(coord)
	if not special.is_empty():
		level = SpecialTiles.TYPES[special]["risk"]
	if NestSystem.is_near_nest(self, coord) and is_passable(coord): # 둥지 근처는 한 단계 더 위험하다
		return RISK_MEDIUM if level == RISK_SAFE else RISK_HIGH
	return level


func get_risk_label(coord: Vector2i) -> String:
	var level: StringName = get_risk_level(coord)
	return str(RISK_LABELS.get(level, "보통"))


func has_event_hint(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	return not get_active_event_id(coord).is_empty()


func set_tile_event_hint(coord: Vector2i, enabled: bool) -> bool:
	if not _tiles.has(coord):
		return false
	if not enabled:
		return set_tile_event(coord, &"")
	if has_event_hint(coord):
		return true
	return set_tile_event(coord, _pick_tile_event_id(coord))


# ==============================================================================
# 타일 이벤트 (마커 = 실제 발생 이벤트). 이벤트 정의·가중치는 ForagingSystem.get_map_events()가 단일 기준이다.
# ==============================================================================
## event_id가 비어 있으면 이벤트를 제거한다. threat가 비어 있으면 이벤트 기본 위협도를 쓴다.
func set_tile_event(coord: Vector2i, event_id: StringName, threat: StringName = &"", consumed: bool = false) -> bool:
	if not _tiles.has(coord) or (not event_id.is_empty() and not ForagingSystem.has_map_event(event_id)):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	tile["event_id"] = event_id
	tile["event_consumed"] = consumed and not event_id.is_empty()
	if event_id.is_empty():
		tile["event_threat"] = &""
	else:
		tile["event_threat"] = threat if ForagingSystem.EVENT_THREAT_LABELS.has(threat) else ForagingSystem.get_map_event_threat(event_id)
	return true


## 이 칸에 놓인 이벤트 ID. 끝난 이벤트도 돌려준다.
func get_tile_event_id(coord: Vector2i) -> StringName:
	return StringName((_tiles[coord] as Dictionary).get("event_id", &"")) if _tiles.has(coord) else &""


## 아직 소진되지 않은 이벤트 ID (없으면 빈 값).
func get_active_event_id(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return &""
	var tile: Dictionary = _tiles[coord] as Dictionary
	return &"" if bool(tile.get("event_consumed", false)) else StringName(tile.get("event_id", &""))


## 우물이 있는 칸. 이벤트를 끝낸 뒤에도 우물은 남아 물을 길을 수 있다.
func has_well(coord: Vector2i) -> bool:
	return _tiles.has(coord) and StringName((_tiles[coord] as Dictionary).get("event_id", &"")) == &"well_spring"


func consume_tile_event(coord: Vector2i) -> bool:
	if get_active_event_id(coord).is_empty():
		return false
	(_tiles[coord] as Dictionary)["event_consumed"] = true
	grid_changed.emit()
	return true


## 시야 상태에 맞춰 공개 가능한 이벤트 정보만 반환한다.
## state: "" 없음/미탐사, "unknown" 안개 속 미확인(?), "active" 활성, "consumed" 소진
func get_tile_event_info(coord: Vector2i) -> Dictionary:
	var info: Dictionary = {"state": &"", "id": &"", "label": "", "threat": &"", "threat_label": "", "remaining": 0}
	if not _tiles.has(coord):
		return info
	var tile: Dictionary = _tiles[coord] as Dictionary
	var event_id: StringName = StringName(tile.get("event_id", &""))
	var vis: VisibilityState = get_visibility(coord)
	if event_id.is_empty() or vis == VisibilityState.UNEXPLORED:
		return info
	var consumed: bool = bool(tile.get("event_consumed", false))
	if vis != VisibilityState.VISIBLE and not consumed:
		info["state"] = &"unknown"
		return info
	info["state"] = &"consumed" if consumed else &"active"
	info["id"] = event_id
	info["label"] = ForagingSystem.get_map_event_title(event_id)
	info["threat"] = StringName(tile.get("event_threat", &""))
	info["threat_label"] = str(ForagingSystem.EVENT_THREAT_LABELS.get(info["threat"], "보통"))
	info["remaining"] = 0 if consumed else 1
	return info


func _get_current_day() -> int:
	var state: Node = get_game_state()
	return maxi(1, int(state.get("day"))) if state != null and state.get("day") != null else 1


## 시드와 좌표로 고정 배정한다 (맵 생성 난수열을 소비하지 않아 기존 시드의 지형이 바뀌지 않는다).
func _pick_tile_event_id(coord: Vector2i) -> StringName:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "tile_event"])
	var terrain: StringName = get_terrain(coord)
	for attempt: int in range(EVENT_FIT_ATTEMPTS):
		var event_id: StringName = ForagingSystem.pick_map_event_id(rng.randf(), _get_current_day())
		if ForagingSystem.is_event_fit_for_terrain(event_id, terrain):
			return event_id
	return &"supply_cache"


## 이벤트를 새로 놓아도 되는 빈 칸인지. 시설, 상인, 둥지, 모닥불, 다른 이벤트가 있던 칸에는 놓지 않는다.
func can_host_event(coord: Vector2i) -> bool:
	return _tiles.has(coord) and coord != Vector2i.ZERO and get_tile_event_id(coord).is_empty() and get_poi_type(coord) == POI_NONE and not traders.has(coord) and not nests.has(coord) and not has_tile_campfire(coord)


## 표시 없는 칸에 처음 들어섰을 때 숨은 이벤트를 만나는지 정한다. 만나면 그 칸에 이벤트를 놓고 true.
## 지도와 칸으로 정해지는 난수라 저장·로드로 다시 굴릴 수 없다.
func try_reveal_hidden_event(coord: Vector2i) -> bool:
	if not _tiles.has(coord) or coord == Vector2i.ZERO or get_visit_count(coord) > 1 or not StringName((_tiles[coord] as Dictionary).get("event_id", &"")).is_empty():
		return false
	if not animal_trail.is_empty() and (animal_trail["path"] as Array).has(coord): # 사냥감을 쫓는 길은 끊지 않는다
		return false
	if not can_host_event(coord):
		return false
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "hidden_event"])
	return rng.randf() < _get_balance("hidden_event_pct", HIDDEN_EVENT_PCT) / 100.0 and set_tile_event(coord, _pick_tile_event_id(coord))


## GDD v0.3.4~v0.3.6: 타일 위 적·좀비·약탈자·생존자 엔티티 및 예상 이동경로 설정/조회
static func is_hostile_entity_type(entity_type: StringName) -> bool:
	return HOSTILE_ENTITY_TYPES.has(entity_type)


func set_tile_entity(
	coord: Vector2i,
	entity_type: StringName,
	entity_label: String = "",
	threat_label: String = "",
	planned_path: Array = []
) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if entity_type.is_empty():
		tile["entity"] = {}
		grid_changed.emit()
		return true
	var fallback_label: String = entity_label.strip_edges()
	if fallback_label.is_empty():
		match entity_type:
			&"zombie":
				fallback_label = "좀비"
			&"raider":
				fallback_label = "약탈꾼"
			&"feral_dog":
				fallback_label = "들개"
			&"survivor":
				fallback_label = "생존자"
			_:
				fallback_label = String(entity_type)
	var normalized_path: Array[Vector2i] = []
	for step_v: Variant in planned_path:
		if step_v is Vector2i:
			normalized_path.append(step_v as Vector2i)
		elif step_v is Array and (step_v as Array).size() >= 2:
			normalized_path.append(Vector2i(int((step_v as Array)[0]), int((step_v as Array)[1])))
	tile["entity"] = {
		"type": String(entity_type),
		"label": fallback_label,
		"threat": threat_label.strip_edges(),
		"planned_path": normalized_path,
	}
	grid_changed.emit()
	return true


func set_tile_entity_path(coord: Vector2i, planned_path: Array[Vector2i]) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	var ent_v: Variant = tile.get("entity", {})
	if not (ent_v is Dictionary) or (ent_v as Dictionary).is_empty():
		return false
	var ent: Dictionary = ent_v as Dictionary
	var copied: Array[Vector2i] = []
	for pt: Vector2i in planned_path:
		copied.append(pt)
	ent["planned_path"] = copied
	tile["entity"] = ent
	grid_changed.emit()
	return true


func clear_tile_entity(coord: Vector2i) -> bool:
	return set_tile_entity(coord, &"")


func get_tile_entity(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {}
	var ent_v: Variant = (_tiles[coord] as Dictionary).get("entity", {})
	return (ent_v as Dictionary).duplicate(true) if ent_v is Dictionary else {}


func get_hostile_entity_at(coord: Vector2i) -> Dictionary:
	var ent: Dictionary = get_tile_entity(coord)
	if ent.is_empty():
		return {}
	var ent_type: StringName = StringName(str(ent.get("type", "")))
	if not is_hostile_entity_type(ent_type):
		return {}
	return ent


## 한 칸에 모인 적을 한 명씩 나눈 목록. 말은 하나지만 entity의 members에 나머지 적이 들어 있다.
static func get_entity_members(ent: Dictionary) -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	if ent.is_empty():
		return members
	for source: Variant in [ent] + (ent.get("members", []) as Array):
		var member: Dictionary = {}
		for key: String in ENTITY_MEMBER_KEYS:
			if (source as Dictionary).has(key):
				member[key] = source[key]
		members.append(member)
	return members


## 적 목록을 말 하나로 묶는다. 첫 번째 적이 말의 모습이 되고, 경로 같은 나머지 값은 base에서 가져온다.
static func build_entity_group(members: Array[Dictionary], base: Dictionary = {}) -> Dictionary:
	if members.is_empty():
		return {}
	var ent: Dictionary = base.duplicate(true)
	for key: String in ENTITY_MEMBER_KEYS + (["members", "count"] as Array[String]):
		ent.erase(key)
	ent.merge(members[0], true)
	if not ent.has("planned_path"):
		ent["planned_path"] = [] as Array[Vector2i]
	if members.size() > 1:
		ent["members"] = members.slice(1).duplicate(true)
		ent["count"] = members.size()
	return ent


## 칸에 있는 적을 이 목록으로 바꾼다. 비어 있으면 적을 치운다.
func set_tile_entity_members(coord: Vector2i, members: Array[Dictionary]) -> void:
	if not _tiles.has(coord):
		return
	(_tiles[coord] as Dictionary)["entity"] = build_entity_group(members, get_hostile_entity_at(coord))
	grid_changed.emit()


## 칸에 있는 적이 찾아갈 곳을 정한다. null이면 찾아가던 곳을 잊는다.
## is_horde_led는 떼라서 알게 된 방향이라는 표시다(entity의 horde_led). 직접 보거나 들으면 지워진다.
func set_entity_target(coord: Vector2i, target: Variant, is_horde_led: bool = false) -> void:
	if get_hostile_entity_at(coord).is_empty():
		return
	var ent: Dictionary = (_tiles[coord] as Dictionary)["entity"]
	ent["planned_path"] = [] as Array[Vector2i]
	if target is Vector2i:
		ent["last_seen_coord"] = target
	else:
		ent.erase("last_seen_coord")
	if is_horde_led:
		ent["horde_led"] = true
	else:
		ent.erase("horde_led")
	grid_changed.emit()


## 플레이어의 흔적을 지운다: radius칸 안에서 마지막으로 본 칸을 찾아오던 적이 그곳을 잊는다. 끝까지 쫓는 적과 지금 플레이어를 보고 있는 적은 그대로다.
func clear_player_trail(radius: int) -> int:
	var cleared: int = 0
	for entry: Dictionary in get_hostile_entities():
		var coord: Vector2i = entry["coord"]
		if hex_distance(coord, player_coord) <= radius and (entry["entity"] as Dictionary).has("last_seen_coord"):
			set_entity_target(coord, null)
			cleared += 1
	return cleared


## 이미 적이 있는 칸이면 같은 말에 합치고, 빈 칸이면 그대로 놓는다.
func _join_tile_entity(coord: Vector2i, ent: Dictionary) -> void:
	var present: Dictionary = get_hostile_entity_at(coord)
	if not present.is_empty():
		SightingSystem.forget(self, ent)
	(_tiles[coord] as Dictionary)["entity"] = ent if present.is_empty() else build_entity_group(get_entity_members(present) + get_entity_members(ent), present)


## 맵 위 적의 머릿수 (한 칸에 모인 적도 각각 센다)
func get_hostile_count() -> int:
	var total: int = 0
	for entry: Dictionary in get_hostile_entities():
		total += maxi(1, int((entry["entity"] as Dictionary).get("count", 1)))
	return total


func get_hostile_entities() -> Array[Dictionary]:
	var coords: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if not get_hostile_entity_at(c).is_empty():
			coords.append(c)
	coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var out: Array[Dictionary] = []
	for c: Vector2i in coords:
		out.append({
			"coord": c,
			"entity": get_hostile_entity_at(c),
		})
	return out


static func get_enemy_turn_steps(entity_type: StringName) -> int:
	match entity_type:
		&"feral_dog", &"pack_alpha":
			return 2
		_:
			return 1


## 실제 턴당 이동력. 사람은 길이 좋으면 2칸 움직인다: 약탈자는 도로에서 출발할 때, 방랑 약탈꾼은 첫 칸까지 평지로 이어질 때도.
## 들개는 숲과 습지에서 느려져, 그 칸에서 출발하거나 첫 칸이 그런 칸이면 1칸만 움직인다.
func get_enemy_steps_for_move(entity_type: StringName, from_coord: Vector2i, first_dest: Vector2i) -> int:
	if entity_type == &"feral_dog":
		return 1 if DOG_SLOW_TERRAINS.has(get_terrain(from_coord)) or DOG_SLOW_TERRAINS.has(get_terrain(first_dest)) else 2
	if entity_type == &"raider":
		return 2 if is_road_tile(from_coord) else 1
	if entity_type == &"scavenger":
		var on_open_ground: bool = get_terrain(from_coord) == TERRAIN_PLAIN and get_terrain(first_dest) == TERRAIN_PLAIN
		return 2 if is_road_tile(from_coord) or on_open_ground else 1
	return get_enemy_turn_steps(entity_type)


## 턴 종료(END TURN)마다 맵 위 적대 엔티티를 예상 이동경로에 따라 실제 이동시키고,
## 플레이어 타일과 겹친 경우 encounters 배열로 반환한다.
## ambush_avoid_chance(0.0~1.0): 플레이어 타일로 파고드는 적을 야간 경계로 막아 인접 칸에 멈추게 할 확률.
func advance_enemies_turn(steps_override: int = -1, ambush_avoid_chance: float = 0.0) -> Dictionary:
	var moved_list: Array[Dictionary] = []
	var encounter_list: Array[Dictionary] = []
	var avoided_list: Array[Dictionary] = []
	noise_alert.clear()
	road_bonus_ready = false # 하루가 지나면 연속 도로 이동이 끊긴다
	_mark_hunters()
	var snapshot: Array[Dictionary] = get_hostile_entities()
	var sunk_list: Array[Dictionary] = []
	if snapshot.is_empty():
		return {"moved": moved_list, "encounters": encounter_list, "avoided": avoided_list, "sunk": sunk_list}

	var occupied: Dictionary = {}
	for entry: Dictionary in snapshot:
		occupied[entry["coord"] as Vector2i] = true

	var any_changed: bool = false
	var arrived: Dictionary = {} # 이번 턴에 적이 들어선 칸
	for entry: Dictionary in snapshot:
		var start_coord: Vector2i = entry["coord"] as Vector2i

		# 이미 플레이어와 같은 칸에 있으면 바로 조우 기록. 이번 턴에 합쳐진 적은 따로 기록되므로 턴 시작 때의 모습을 쓴다
		if start_coord == player_coord:
			encounter_list.append({
				"from": start_coord,
				"coord": player_coord,
				"entity": (entry["entity"] as Dictionary).duplicate(true),
			})
			continue

		var ent: Dictionary = get_hostile_entity_at(start_coord)
		if ent.is_empty():
			continue
		var stuck: Array[Dictionary] = _get_stuck_members(start_coord, ent)
		var cur_coord: Vector2i = start_coord
		var steps_taken: int = 0
		var trap_hit: Dictionary = {}
		# 화살표 표시와 같은 계산을 써서 예상 경로와 실제 이동을 일치시킨다
		var turn_path: Array[Vector2i] = _plan_enemy_turn_path(start_coord, ent, occupied, steps_override)
		for step_i: int in range(1, turn_path.size()):
			var dest: Vector2i = turn_path[step_i]
			if dest == player_coord and ambush_avoid_chance > 0.0 and randf() < ambush_avoid_chance:
				avoided_list.append({"from": start_coord, "coord": cur_coord, "entity": ent.duplicate(true)})
				break

			var moved_ent: Dictionary = ent.duplicate(true)
			if step_i == 1 and not stuck.is_empty(): # 습지에 빠진 좀비는 남고 나머지만 떠난다
				moved_ent = build_entity_group(_get_mobile_members(start_coord, ent), ent)
			moved_ent["planned_path"] = _advance_planned_path(moved_ent.get("planned_path", []), cur_coord, dest)

			var left_behind: Array[Dictionary] = stuck if step_i == 1 else ([] as Array[Dictionary])
			var was_visible: bool = get_visibility(cur_coord) == VisibilityState.VISIBLE
			(_tiles[cur_coord] as Dictionary)["entity"] = build_entity_group(left_behind)
			if left_behind.is_empty():
				occupied.erase(cur_coord)
			trap_hit = _spring_trap(dest, moved_ent)
			moved_ent = trap_hit.get("entity", moved_ent) as Dictionary
			ent = moved_ent
			cur_coord = dest
			steps_taken += 1
			any_changed = true
			if ent.is_empty(): # 덫에 걸려 쓰러졌다
				break
			# 플레이어 칸에 여러 적이 몰리면 말 하나로 합친다
			_join_tile_entity(dest, moved_ent)
			occupied[dest] = true
			_update_last_seen(ent, dest)
			if was_visible and get_visibility(dest) != VisibilityState.VISIBLE: # 시야 밖으로 나가는 모습을 봤다
				SightingSystem.remember(self, dest)
				ent["seen_id"] = get_hostile_entity_at(dest)["seen_id"]

			if cur_coord == player_coord:
				encounter_list.append({
					"from": start_coord,
					"coord": player_coord,
					"entity": moved_ent.duplicate(true),
				})
				break

		if steps_taken == 1 and get_visibility(cur_coord) == VisibilityState.VISIBLE and _has_member_of(ent, [&"feral_dog"]) and (DOG_SLOW_TERRAINS.has(get_terrain(start_coord)) or DOG_SLOW_TERRAINS.has(get_terrain(cur_coord))):
			_discover("slow:feral_dog")
		if steps_taken > 1 and get_visibility(cur_coord) == VisibilityState.VISIBLE:
			if _has_member_of(ent, [&"scavenger"]):
				_discover("fast")
			if _has_member_of(ent, [&"raider"]):
				_discover("fast:raider")
		_discover_trap_avoidance(start_coord, cur_coord, ent)
		if steps_taken > 0:
			arrived[cur_coord] = true
			var moved_entry: Dictionary = {
				"from": start_coord,
				"to": cur_coord,
				"steps": steps_taken,
				"entity": (ent if not ent.is_empty() else trap_hit["victim"] as Dictionary).duplicate(true),
			}
			if not trap_hit.is_empty():
				moved_entry["trap"] = trap_hit
			moved_list.append(moved_entry)

	for entry: Dictionary in snapshot:
		if arrived.has(entry["coord"]): # 방금 들어선 좀비는 다음 턴부터 가라앉는다
			continue
		var sunk: Array[Dictionary] = _sink_stuck_members(entry["coord"] as Vector2i)
		for member: Dictionary in sunk:
			sunk_list.append({"coord": entry["coord"], "entity": member})
			any_changed = true
	for entry: Dictionary in get_hostile_entities():
		if ((_tiles[entry["coord"]] as Dictionary)["entity"] as Dictionary).erase("fresh"):
			any_changed = true
	SightingSystem.refresh(self)
	_mark_hunters()
	_discover_surroundings()
	if any_changed:
		grid_changed.emit()

	return {
		"moved": moved_list,
		"encounters": encounter_list,
		"avoided": avoided_list,
		"sunk": sunk_list,
	}


# ==============================================================================
# 덫과 습지
# ==============================================================================
## 타일에 설치한 덫의 남은 횟수. 0이면 덫이 없다.
func get_tile_trap(coord: Vector2i) -> int:
	return int((_tiles[coord] as Dictionary).get("trap", 0)) if _tiles.has(coord) else 0


func set_tile_trap(coord: Vector2i, uses: int) -> bool:
	if not _tiles.has(coord):
		return false
	(_tiles[coord] as Dictionary)["trap"] = maxi(0, uses)
	grid_changed.emit()
	return true


## 무리에 사람이 하나라도 있으면 덫을 알아보고 피한다.
static func avoids_trap(ent: Dictionary) -> bool:
	return get_entity_members(ent).any(func(member: Dictionary) -> bool: return TRAP_AWARE_TYPES.has(StringName(str(member["type"]))))


## 눈앞에서 덫 옆을 지나면서도 밟지 않은 사람을 보면 도감에 적는다.
func _discover_trap_avoidance(start_coord: Vector2i, coord: Vector2i, ent: Dictionary) -> void:
	if ent.is_empty() or not avoids_trap(ent) or get_visibility(coord) != VisibilityState.VISIBLE:
		return
	if not get_neighbors(start_coord).any(func(neighbor: Vector2i) -> bool: return get_tile_trap(neighbor) > 0):
		return
	for member: Dictionary in get_entity_members(ent):
		if TRAP_AWARE_TYPES.has(StringName(str(member["type"]))):
			_discover("trap_aware:%s" % member["type"])


## 덫이 있는 칸에 들어선 무리의 맨 앞 적이 피해를 입는다. 덫이 없거나 피하는 적이면 빈 Dictionary.
## 결과의 entity는 살아남은 무리(모두 쓰러지면 빈 Dictionary), victim은 밟은 적이다.
func _spring_trap(coord: Vector2i, ent: Dictionary) -> Dictionary:
	var uses: int = get_tile_trap(coord)
	if uses <= 0 or avoids_trap(ent):
		return {}
	var members: Array[Dictionary] = get_entity_members(ent)
	var is_broken: bool = members.any(func(member: Dictionary) -> bool: return StringName(str(member["type"])) == TRAP_BREAKER_TYPE)
	var uses_left: int = 0 # 덫은 한 번 쓰이면 사라진다
	var damage: int = get_trap_damage()
	(_tiles[coord] as Dictionary)["trap"] = uses_left
	var victim: Dictionary = members[0]
	var max_hp: int = DiceCombat.get_enemy_max_hp(StringName(str(victim["type"])), _get_current_day(), _resolve_game_state(null))
	victim["hp_damage"] = int(victim.get("hp_damage", 0)) + damage
	if get_visibility(coord) == VisibilityState.VISIBLE:
		_discover("trap:%s" % (TRAP_BREAKER_TYPE if is_broken else victim["type"]))
	var hp_left: int = maxi(0, max_hp - int(victim["hp_damage"]))
	if hp_left <= 0:
		members.remove_at(0)
		if members.is_empty() and get_visibility(coord) == VisibilityState.VISIBLE:
			SightingSystem.forget(self, ent)
	return {
		"coord": coord, "damage": damage, "hp_left": hp_left, "max_hp": max_hp, "killed": hp_left <= 0,
		"uses_left": uses_left, "broken": is_broken, "victim": victim, "entity": build_entity_group(members, ent),
	}


func _get_stuck_members(coord: Vector2i, ent: Dictionary) -> Array[Dictionary]:
	return get_entity_members(ent).filter(func(member: Dictionary) -> bool: return is_stuck_in_marsh(coord, member))


func _get_mobile_members(coord: Vector2i, ent: Dictionary) -> Array[Dictionary]:
	return get_entity_members(ent).filter(func(member: Dictionary) -> bool: return not is_stuck_in_marsh(coord, member))


func is_stuck_in_marsh(coord: Vector2i, member: Dictionary) -> bool:
	return get_terrain(coord) == TERRAIN_MARSH and MARSH_STUCK_TYPES.has(StringName(str(member.get("type", ""))))


## 턴을 습지에서 시작한 좀비는 조금씩 가라앉고, MARSH_SINK_TURNS가 지나면 사라진다. 플레이어와 맞붙은 칸은 전투가 먼저다.
func _sink_stuck_members(coord: Vector2i) -> Array[Dictionary]:
	var sunk: Array[Dictionary] = []
	var ent: Dictionary = get_hostile_entity_at(coord)
	if ent.is_empty() or coord == player_coord or _get_stuck_members(coord, ent).is_empty():
		return sunk
	var remaining: Array[Dictionary] = []
	for member: Dictionary in get_entity_members(ent):
		if is_stuck_in_marsh(coord, member):
			member["stuck_turns"] = int(member.get("stuck_turns", 0)) + 1
			if int(member["stuck_turns"]) >= MARSH_SINK_TURNS:
				sunk.append(member)
				continue
		remaining.append(member)
	(_tiles[coord] as Dictionary)["entity"] = build_entity_group(remaining, ent)
	return sunk


func find_safe_retreat_coord(from_coord: Vector2i, preferred_coord: Vector2i = Vector2i(999999, 999999)) -> Vector2i:
	if (
		preferred_coord != from_coord
		and has_tile(preferred_coord)
		and is_passable(preferred_coord)
		and get_hostile_entity_at(preferred_coord).is_empty()
		and hex_distance(from_coord, preferred_coord) == 1
	):
		return preferred_coord
	for nb: Vector2i in get_neighbors(from_coord):
		if has_tile(nb) and is_passable(nb) and get_hostile_entity_at(nb).is_empty():
			return nb
	return from_coord


## 타일 모닥불 설치 상태 설정/조회. 불은 그 칸에 머무는 동안 계속 타고, 떠나면 꺼진다.
func set_tile_campfire(coord: Vector2i, enabled: bool = true) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	tile["has_campfire"] = enabled
	if coord == player_coord:
		_sync_fire_state(_resolve_game_state(null))
	grid_changed.emit()
	return true


## 플레이어가 떠난 칸의 불을 끈다. 생존자 캠프의 불은 남는다. 껐으면 true.
func _put_out_left_campfire(coord: Vector2i) -> bool:
	if forest_scout_coord != null and player_coord != forest_scout_coord:
		forest_scout_coord = null
	if coord == player_coord or not has_tile_campfire(coord) or TradeSystem.get_kind(self, coord) == TradeSystem.CAMP:
		return false
	(_tiles[coord] as Dictionary)["has_campfire"] = false
	return true


## 하루가 지나면(수면 후 다음 날 아침) 직접 설치한 모닥불을 끄고 사라지게 한다. 생존자 캠프의 불은 유지된다.
func expire_player_campfires(keep_coord: Variant = null) -> int:
	var gone: int = 0
	for coord: Vector2i in _tiles:
		if keep_coord is Vector2i and coord == (keep_coord as Vector2i):
			continue
		if has_tile_campfire(coord) and TradeSystem.get_kind(self, coord) != TradeSystem.CAMP:
			(_tiles[coord] as Dictionary)["has_campfire"] = false
			gone += 1
	if gone > 0:
		_sync_fire_state(_resolve_game_state(null))
		grid_changed.emit()
	return gone


func has_tile_campfire(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	return bool((_tiles[coord] as Dictionary).get("has_campfire", false))


## 불을 피운 칸과 상인·캠프가 있는 칸에는 적이 나타나지 않는다.
func is_spawn_blocked(coord: Vector2i) -> bool:
	return has_tile_campfire(coord) or traders.has(coord)


## 맵 위 적 상한 (일차·흔적에 따라 8~20체 × 난이도). 모든 스폰이 함께 지킨다.
static func get_enemy_cap(day: int, traces_level: int = 0, density_mult: float = 1.0, cap_min: int = ENEMY_CAP_MIN, cap_max: int = ENEMY_CAP_MAX) -> int:
	var base_cap: int = clampi(cap_min + int((maxi(1, day) - 1) / 2) + (1 if traces_level >= 6 else 0), cap_min, maxi(cap_min, cap_max))
	return maxi(1, roundi(float(base_cap) * density_mult))


## 지금 게임에 적용되는 상한 (난이도 배율과 개발자 모드 조절값 포함)
func get_current_enemy_cap(day: int, traces_level: int = 0) -> int:
	return get_enemy_cap(day, traces_level, _get_enemy_density_mult(), int(_get_balance("enemy_cap_min", ENEMY_CAP_MIN)), int(_get_balance("enemy_cap_max", ENEMY_CAP_MAX)))


func _get_balance(key: String, fallback: float) -> float:
	var state: Node = get_game_state()
	return float(state.call("get_balance", key)) if state != null and state.has_method("get_balance") else fallback


## V2-11: 난이도별 적 밀도 배율 (GameState가 없으면 1.0)
func _get_enemy_density_mult() -> float:
	var state: Node = get_game_state()
	return float(state.call("get_threat_multiplier")) if state != null and state.has_method("get_threat_multiplier") else 1.0


## 새로 나타나는 적의 종류. 어느 때든 좀비가 가장 많고, 날이 갈수록 강한 적이 섞인다.
static func _get_enemy_pool(cur_day: int) -> Array[Dictionary]:
	var weights: Dictionary = ENEMY_POOL_WEIGHTS[0][1]
	for stage: Array in ENEMY_POOL_WEIGHTS:
		if cur_day >= int(stage[0]):
			weights = stage[1]
	var shares: Dictionary = Tuning.table("enemy_share", ENEMY_SHARES)
	if shares.values().any(func(share: float) -> bool: return share != 100.0):
		var scaled: Dictionary = {}
		for type: StringName in weights:
			scaled[type] = roundi(float(weights[type]) * float(shares[type]) / 10.0)
		if scaled.values().max() > 0:
			weights = scaled
	var enemy_pool: Array[Dictionary] = []
	for type: StringName in weights:
		for _i: int in range(int(weights[type])):
			enemy_pool.append({"type": type, "label": ENEMY_SPAWN_INFO[type][0], "threat": ENEMY_SPAWN_INFO[type][1]})
	return enemy_pool


## 소리를 들은 적이 소리가 난 칸으로 오게 한다. 들은 무리 수를 돌려준다.
func attract_enemies(source: Vector2i, radius: int) -> int:
	noise_alert = {"source": source, "is_noise": true}
	var listeners: int = 0
	for entry: Dictionary in get_hostile_entities():
		var c: Vector2i = entry["coord"] as Vector2i
		if c == player_coord or hex_distance(source, c) > radius or _get_mobile_members(c, entry["entity"]).is_empty():
			continue
		_lead_enemy_to(c, source)
		listeners += 1
	if listeners > 0 and get_terrain(source) == TERRAIN_CITY:
		_discover("city_noise")
	if get_terrain(player_coord) == TERRAIN_FARMLAND:
		_discover("farmland_noise")
	grid_changed.emit()
	return listeners


## 소리가 난 칸으로 몰려오는 좀비를 사방에 놓고, 놓은 칸을 가까운 순서로 돌려준다. 적의 상한은 따지지 않는다.
## 시야 밖에서 걸어오거나 숲과 폐허에서 깨어난다. 둘 다 없을 때만 탁 트인 시야 안에 놓는다. 깨어난 수는 noise_alert의 woken에 적는다.
func spawn_noise_swarm(source: Vector2i, day: int, size: int, spawn_seq: int = 0) -> Array[Vector2i]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, source.x, source.y, day, size, spawn_seq, "noise_swarm"])
	var lairs: Array[Vector2i] = []
	var hidden: Array[Vector2i] = []
	var open: Array[Vector2i] = []
	for c: Vector2i in _get_walk_distances(source, SWARM_DISTANCE.y + 3):
		var dist: int = hex_distance(source, c)
		if dist > SWARM_DISTANCE.y or hex_distance(player_coord, c) < 2 or get_terrain(c) == TERRAIN_MARSH or not get_tile_entity(c).is_empty() or is_spawn_blocked(c):
			continue
		if SWARM_WAKE_TERRAINS.has(get_terrain(c)):
			if dist >= SWARM_WAKE_DISTANCE_MIN:
				lairs.append(c)
		elif dist >= SWARM_DISTANCE.x:
			(open if get_visibility(c) == VisibilityState.VISIBLE else hidden).append(c)
	for pool: Array[Vector2i] in [lairs, hidden, open]:
		pool.sort()
	var placed: Array[Vector2i] = []
	var woken: int = 0
	while placed.size() < size:
		var pools: Array = [lairs, hidden, open] if rng.randf() < SWARM_WAKE_CHANCE else [hidden, lairs, open]
		pools = pools.filter(func(pool: Array[Vector2i]) -> bool: return not pool.is_empty())
		if pools.is_empty():
			break
		var candidates: Array[Vector2i] = pools[0]
		# 이미 놓은 좀비에게서 먼 칸을 골라 한쪽이 아니라 사방에서 오게 한다
		var best: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		if not placed.is_empty():
			var best_gap: int = -1
			for c: Vector2i in candidates:
				var gap: int = placed.map(func(p: Vector2i) -> int: return hex_distance(p, c)).min()
				if gap > best_gap:
					best_gap = gap
					best = c
		candidates.erase(best)
		place_fresh_enemy(best, {"type": &"zombie", "label": "좀비", "threat": "낮음"})
		_lead_enemy_to(best, source)
		placed.append(best)
		woken += 1 if SWARM_WAKE_TERRAINS.has(get_terrain(best)) else 0
	placed.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hex_distance(player_coord, a) < hex_distance(player_coord, b))
	if not placed.is_empty():
		noise_alert["enemy"] = placed[0]
		noise_alert["swarm"] = placed.duplicate()
		noise_alert["woken"] = woken
		grid_changed.emit()
	return placed


## coord에 있는 적이 턴이 끝날 때 흔적을 따라올지
func _follows_traces(coord: Vector2i, ent: Dictionary, level: int) -> bool:
	return not is_in_smoke(player_coord) and level >= TRACES_FOLLOW_MIN and coord != player_coord and hex_distance(coord, player_coord) <= TRACES_FOLLOW_RANGE and _has_member_of(ent, SEARCHER_TYPES)


## 흔적이 TRACES_FOLLOW_MIN 이상이면 가까운 약탈자가 플레이어를 따라온다. 숨어 있어도 따라온다. 따라오는 무리 수를 돌려준다.
func lead_trackers(level: int) -> int:
	var followers: int = 0
	for entry: Dictionary in get_hostile_entities():
		var c: Vector2i = entry["coord"]
		if not _follows_traces(c, entry["entity"], level):
			continue
		_lead_enemy_to(c, player_coord)
		followers += 1
		if get_visibility(c) == VisibilityState.VISIBLE:
			for member: Dictionary in get_entity_members(entry["entity"]):
				if SEARCHER_TYPES.has(StringName(str(member["type"]))):
					_discover("track:%s" % member["type"])
	if followers > 0:
		grid_changed.emit()
	return followers


## 플레이어에게서 너무 멀어진 적을 지우고 지운 칸 수를 돌려준다. 좀비 떼와 끝까지 쫓는 적은 남긴다. 둥지는 적이 아니라 그대로다.
func despawn_far_enemies() -> int:
	var gone: int = 0
	for entry: Dictionary in get_hostile_entities():
		var c: Vector2i = entry["coord"]
		if hex_distance(c, player_coord) <= DESPAWN_DISTANCE or is_hunting(entry["entity"]) or get_entity_members(entry["entity"]).any(CrisisSystem.is_horde_member):
			continue
		(_tiles[c] as Dictionary)["entity"] = {}
		gone += 1
	if gone > 0:
		grid_changed.emit()
	return gone


## 흔적을 따라오거나 이벤트에 끌린 적 1체를 정한다. 흔적을 따라오는 적(is_tracker)은 약탈자뿐이고, 새로 나타날 때는 늘 시야 밖에 놓는다.
## 새로 놓을 수 없으면 가까운 기존 적이 대신 온다. 마땅한 적이 없으면 빈 Dictionary.
func spawn_approacher(source: Vector2i, day: int, traces_level: int, spawn_seq: int = 0, allow_new: bool = true, is_tracker: bool = false) -> Dictionary:
	var enemy_coord: Vector2i = _place_near_source(source, day, traces_level, spawn_seq, is_tracker) if allow_new else player_coord
	var is_new: bool = enemy_coord != player_coord
	if not is_new:
		var reachable: Dictionary = _get_walk_distances(player_coord, 6)
		var best: int = TRACKER_RANGE + 1
		for entry: Dictionary in get_hostile_entities():
			var c: Vector2i = entry["coord"] as Vector2i
			if is_tracker and not _has_member_of(entry["entity"], SEARCHER_TYPES):
				continue
			if c != player_coord and reachable.has(c) and hex_distance(source, c) < best:
				best = hex_distance(source, c)
				enemy_coord = c
		if enemy_coord == player_coord:
			return {}
		if not _get_mobile_members(enemy_coord, get_tile_entity(enemy_coord)).is_empty():
			_lead_enemy_to(enemy_coord, source)
	noise_alert = {"source": source, "enemy": enemy_coord}
	grid_changed.emit()
	return {"coord": enemy_coord, "entity": get_tile_entity(enemy_coord), "is_new": is_new}


func _lead_enemy_to(coord: Vector2i, source: Vector2i) -> void:
	var entity: Dictionary = (_tiles[coord] as Dictionary)["entity"]
	entity["last_seen_coord"] = source
	entity.erase("horde_led")
	entity["planned_path"] = [] as Array[Vector2i]


## source에서 2~3칸 떨어진 곳에 source로 향하는 새 적을 놓고 그 칸을 돌려준다. 시야 밖을 먼저 쓰고, 없으면 숲·폐허·도로를 쓴다.
## 흔적을 따라온 약탈자는 시야 밖 2~4칸에만 놓고 상한을 따지지 않는다. 자리가 없거나 상한이면 player_coord를 돌려준다.
func _place_near_source(source: Vector2i, day: int, level: int, spawn_seq: int, is_tracker: bool = false) -> Vector2i:
	if not is_tracker and get_hostile_count() >= get_current_enemy_cap(day, level):
		return player_coord
	var hidden: Array[Vector2i] = []
	var covered: Array[Vector2i] = []
	for c: Vector2i in _get_walk_distances(player_coord, 6):
		var dist: int = hex_distance(source, c)
		if dist < 2 or dist > (4 if is_tracker else 3) or hex_distance(player_coord, c) < 2 or not get_tile_entity(c).is_empty() or is_spawn_blocked(c):
			continue
		if get_visibility(c) != VisibilityState.VISIBLE:
			hidden.append(c)
		elif not is_tracker and (get_terrain(c) == TERRAIN_FOREST or get_terrain(c) == TERRAIN_RUINS or is_road_tile(c)):
			covered.append(c)
	var pool_coords: Array[Vector2i] = hidden if not hidden.is_empty() else covered
	if pool_coords.is_empty():
		return player_coord
	pool_coords.sort()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, source.x, source.y, day, level, spawn_seq, "noise_spawn"])
	var enemy_coord: Vector2i = pool_coords[rng.randi_range(0, pool_coords.size() - 1)]
	var enemy_pool: Array[Dictionary] = TRACKER_POOL if is_tracker else _get_enemy_pool(maxi(1, day))
	place_fresh_enemy(enemy_coord, enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)])
	_lead_enemy_to(enemy_coord, source)
	return enemy_coord


## 이동 중 스폰: 플레이어에게서 2~4칸 떨어지고 걸어서 올 수 있는 시야 밖 칸에 1체를 놓는다.
## 숲·폐허·도로를 먼저 고르고, 시야 밖 칸이 없거나 상한에 닿았으면 놓지 않는다.
func spawn_hidden_enemy(day: int, traces_level: int, rng: RandomNumberGenerator) -> Dictionary:
	if get_hostile_count() >= get_current_enemy_cap(day, traces_level):
		return {}
	var preferred: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	for c: Vector2i in _get_walk_distances(player_coord, 6):
		var dist: int = hex_distance(player_coord, c)
		if dist < 2 or dist > 4 or get_visibility(c) == VisibilityState.VISIBLE or not get_tile_entity(c).is_empty() or is_spawn_blocked(c):
			continue
		if get_terrain(c) == TERRAIN_FOREST or get_terrain(c) == TERRAIN_RUINS or is_road_tile(c):
			preferred.append(c)
		else:
			others.append(c)
	var pool_coords: Array[Vector2i] = preferred if not preferred.is_empty() else others
	if pool_coords.is_empty():
		return {}
	pool_coords.sort()
	var coord: Vector2i = pool_coords[rng.randi_range(0, pool_coords.size() - 1)]
	var enemy_pool: Array[Dictionary] = _get_enemy_pool(maxi(1, day))
	place_fresh_enemy(coord, enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)])
	return {"coord": coord, "entity": get_tile_entity(coord), "is_new": true}


## 좀비를 늪 위에 놓으면 나타나자마자 갇히므로 들개로 바꾼다.
func _fit_spawn_spec(coord: Vector2i, spec: Dictionary) -> Dictionary:
	return {"type": &"feral_dog", "label": "야생 들개", "threat": "낮음"} if is_stuck_in_marsh(coord, spec) else spec


## 플레이어 행동 중에 나타난 적은 그 턴 종료 때 다가오기만 하고 공격하지 않는다(fresh). 다음 턴부터 공격할 수 있다.
func place_fresh_enemy(coord: Vector2i, spec: Dictionary) -> void:
	spec = _fit_spawn_spec(coord, spec)
	set_tile_entity(coord, spec["type"], str(spec["label"]), str(spec["threat"]))
	((_tiles[coord] as Dictionary)["entity"] as Dictionary)["fresh"] = true


## 적을 플레이어 쪽으로 최단 경로를 따라 steps칸 옮기고 도착한 칸을 반환한다 (소리를 들었으므로 은엄폐를 무시한다).
## 가는 길에 덫을 밟거나 늪에 빠지면 거기서 멈춘다. 덫에 걸린 결과는 last_approach_trap에 남긴다.
func approach_player(enemy_coord: Vector2i, steps: int) -> Vector2i:
	last_approach_trap = {}
	var ent: Dictionary = get_hostile_entity_at(enemy_coord)
	var mobile: Array[Dictionary] = _get_mobile_members(enemy_coord, ent)
	if is_ignored_at_camp(build_entity_group(mobile)):
		return enemy_coord
	if mobile.is_empty():
		return enemy_coord
	var stuck: Array[Dictionary] = _get_stuck_members(enemy_coord, ent)
	ent = build_entity_group(mobile, ent)
	var avoid_trap: bool = avoids_trap(ent)
	var distances: Dictionary = _get_walk_distances(player_coord, 99)
	var current: Vector2i = enemy_coord
	for _i: int in range(steps):
		var next: Vector2i = current
		for nb: Vector2i in get_neighbors(current):
			var is_free: bool = nb == player_coord or get_tile_entity(nb).is_empty()
			if is_free and distances.has(nb) and int(distances[nb]) < int(distances.get(next, 9999)) and not _is_trap_blocked(nb, avoid_trap):
				next = nb
		if next == current:
			break
		current = next
		last_approach_trap = _spring_trap(current, ent)
		if current == player_coord or not last_approach_trap.is_empty() or not _get_stuck_members(current, ent).is_empty():
			break
	if current != enemy_coord:
		ent = last_approach_trap.get("entity", ent) as Dictionary
		(_tiles[enemy_coord] as Dictionary)["entity"] = build_entity_group(stuck)
		if not ent.is_empty():
			ent["planned_path"] = [] as Array[Vector2i]
			_join_tile_entity(current, ent)
		if noise_alert.get("enemy", null) == enemy_coord:
			noise_alert["enemy"] = current
		SightingSystem.refresh(self)
		grid_changed.emit()
	return current


## from에서 걸어서 갈 수 있는 칸과 걸음 수. 다른 적이 막은 칸은 도착만 가능하고 지나갈 수 없다.
func _get_walk_distances(from: Vector2i, max_steps: int) -> Dictionary:
	var distances: Dictionary = {from: 0}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if int(distances[cur]) >= max_steps or (cur != from and not get_tile_entity(cur).is_empty()):
			continue
		for nb: Vector2i in get_neighbors(cur):
			if has_tile(nb) and is_passable(nb) and not distances.has(nb):
				distances[nb] = int(distances[cur]) + 1
				queue.append(nb)
	return distances


## from에서 max_steps걸음 안에 걸어갈 수 있는 칸
func get_walkable_within(from: Vector2i, max_steps: int) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	coords.assign(_get_walk_distances(from, max_steps).keys())
	return coords


## 일차·소음 기반 동적 적 스폰 (처치 후 맵이 비지 않고 일차 진행에 맞춰 외곽에 새 위협 출현)
func spawn_dynamic_enemies_for_day(day: int, traces_level: int = 0, spawn_seq: int = 0) -> Array[Dictionary]:
	var spawned: Array[Dictionary] = []
	var cur_day: int = maxi(1, day)
	var target_cap: int = get_current_enemy_cap(cur_day, traces_level)
	var deficit: int = mini(int(_get_balance("enemy_spawn_per_turn", ENEMY_SPAWN_PER_TURN)), maxi(0, target_cap - get_hostile_count()))
	var spawn_state: Node = get_game_state()
	if deficit > 0 and spawn_state != null and CrisisSystem.is_lull_active(spawn_state, cur_day):
		deficit = int(floor(float(deficit) * float(CrisisSystem.LULL_SPAWN_PCT) / 100.0))
	if deficit <= 0:
		return spawned

	var primary_candidates: Array[Vector2i] = []
	var fallback_candidates: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if c == player_coord or not is_passable(c):
			continue
		if not get_tile_entity(c).is_empty() or is_spawn_blocked(c):
			continue
		var dist: int = hex_distance(player_coord, c)
		if dist >= 2 and dist <= 4:
			primary_candidates.append(c)
		elif dist >= 5 and dist <= 7:
			fallback_candidates.append(c)

	primary_candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	fallback_candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var pool_coords: Array[Vector2i] = primary_candidates if not primary_candidates.is_empty() else fallback_candidates
	if pool_coords.is_empty():
		return spawned

	var enemy_pool: Array[Dictionary] = _get_enemy_pool(cur_day)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(map_seed) ^ (cur_day * 9973) ^ (spawn_seq * 131) ^ (traces_level * 37)

	for i: int in range(deficit):
		if pool_coords.is_empty():
			break
		var pick_c_idx: int = rng.randi_range(0, pool_coords.size() - 1)
		var spawn_coord: Vector2i = pool_coords[pick_c_idx]
		pool_coords.remove_at(pick_c_idx)
		var spec: Dictionary = _fit_spawn_spec(spawn_coord, enemy_pool[rng.randi_range(0, enemy_pool.size() - 1)])
		var etype: StringName = spec["type"] as StringName
		var elabel: String = str(spec["label"])
		var ethreat: String = str(spec["threat"])
		if set_tile_entity(spawn_coord, etype, elabel, ethreat):
			spawned.append({
				"coord": spawn_coord,
				"type": String(etype),
				"label": elabel,
				"threat": ethreat,
			})
	return spawned


## 적대 엔티티가 다음 턴에 실제로 지나갈 경로([출발, 1칸, 2칸])를 반환한다.
## steps <= 0이면 유닛별 실제 이동력을 쓴다. 이동 불가·점유 칸을 만나면 도달 가능한 칸까지만 담는다.
func get_enemy_expected_path(coord: Vector2i, steps: int = -1) -> Array[Vector2i]:
	if get_hostile_entity_at(coord).is_empty():
		return [] as Array[Vector2i]
	return _plan_all_enemy_turn_paths(steps)[coord] as Array[Vector2i]


## 턴 종료 시 처리 순서대로 모든 적의 이동을 미리 계산한다 (앞선 적이 비우거나 차지한 칸까지 반영).
func _plan_all_enemy_turn_paths(steps_override: int = -1) -> Dictionary:
	var snapshot: Array[Dictionary] = get_hostile_entities()
	var occupied: Dictionary = {}
	for entry: Dictionary in snapshot:
		occupied[entry["coord"] as Vector2i] = true
	var paths: Dictionary = {}
	for entry: Dictionary in snapshot:
		var coord: Vector2i = entry["coord"] as Vector2i
		var ent: Dictionary = entry["entity"]
		if _follows_traces(coord, ent, tracked_traces): # 턴이 끝날 때 lead_trackers가 정할 목표를 미리 반영한다
			ent = ent.merged({"last_seen_coord": player_coord, "planned_path": []}, true)
		var path: Array[Vector2i] = _plan_enemy_turn_path(coord, ent, occupied, steps_override)
		paths[coord] = path
		if path.size() > 1 and _get_stuck_members(coord, entry["entity"] as Dictionary).is_empty():
			occupied.erase(coord)
		if get_tile_trap(path[-1]) <= 0 or not _would_trap_kill(path[-1], entry["entity"] as Dictionary):
			occupied[path[path.size() - 1]] = true
	return paths


func _plan_enemy_turn_path(coord: Vector2i, ent: Dictionary, occupied: Dictionary, steps_override: int = -1) -> Array[Vector2i]:
	var path: Array[Vector2i] = [coord]
	if coord == player_coord:
		return path
	var mobile: Array[Dictionary] = _get_mobile_members(coord, ent)
	if mobile.is_empty():
		return path # 습지에 빠져 움직이지 못한다
	if is_ignored_at_camp(build_entity_group(mobile)):
		return path
	var avoid_trap: bool = avoids_trap(build_entity_group(mobile))
	var can_get_stuck: bool = mobile.any(func(member: Dictionary) -> bool: return MARSH_STUCK_TYPES.has(StringName(str(member["type"]))))
	var group: Dictionary = build_entity_group(mobile)
	var hunting: bool = is_hunting(group)
	var planned: Variant = [] if hunting else ent.get("planned_path", [])
	var current: Vector2i = coord
	var step_limit: int = maxi(1, steps_override)
	var last_seen: Variant = player_coord if hunting else ent.get("last_seen_coord", null)
	while path.size() <= step_limit:
		if last_seen is Vector2i and (current == last_seen or is_player_noticed_by(group, current)):
			if path.size() > 1 and current == last_seen:
				break # 목격한 숲에 도착하면 그 턴은 둘러보고 끝낸다
			last_seen = null
		var dest: Vector2i = _pick_enemy_next_step(current, planned, path, last_seen, group)
		# 다른 적이 점유한 타일 앞에서 멈춘다(단, 플레이어 타일은 겹침 조우 허용)
		if dest == current or (occupied.has(dest) and dest != player_coord):
			break
		if path.size() == 1 and steps_override <= 0:
			step_limit = 99
			for member: Dictionary in mobile: # 무리는 가장 느린 적에게 맞춘다
				var member_steps: int = get_enemy_steps_for_move(StringName(str(member["type"])), coord, dest)
				step_limit = mini(step_limit, member_steps)
		planned = _advance_planned_path(planned, current, dest)
		if dest == player_coord and bool(ent.get("fresh", false)):
			break
		path.append(dest)
		current = dest
		if current == player_coord or (get_tile_trap(current) > 0 and not avoid_trap) or (can_get_stuck and get_terrain(current) == TERRAIN_MARSH):
			break # 덫을 밟거나 늪에 빠지면 그 턴은 거기서 끝난다
	return path


func get_trap_damage() -> int:
	var state: Node = _resolve_game_state(null)
	return int(state.call("get_balance", "trap_damage")) if state != null and state.has_method("get_balance") else TRAP_DAMAGE


## 생존자 캠프에 있으면 사람 적은 건드리지 않는다. 장갑 추적자와 사람이 아닌 적이 섞인 무리는 다가온다.
func is_ignored_at_camp(ent: Dictionary) -> bool:
	return not ent.is_empty() and TradeSystem.get_kind(self, player_coord) == TradeSystem.CAMP and get_entity_members(ent).all(func(member: Dictionary) -> bool: return CAMP_SHY_TYPES.has(StringName(str(member["type"]))))


func _would_trap_kill(coord: Vector2i, ent: Dictionary) -> bool:
	if avoids_trap(ent) or int(ent.get("count", 1)) > 1:
		return false
	return int(ent.get("hp_damage", 0)) + get_trap_damage() >= DiceCombat.get_enemy_max_hp(StringName(str(ent.get("type", ""))), _get_current_day(), _resolve_game_state(null))


## 덫을 알아보는 적은 그 칸을 막힌 칸으로 본다. 플레이어가 서 있는 칸은 덫을 피해 돌아 들어와 공격한다.
func _is_trap_blocked(coord: Vector2i, avoid_trap: bool) -> bool:
	return coord != player_coord and (traders.has(coord) or (avoid_trap and get_tile_trap(coord) > 0)) # 상인과 캠프는 비켜 간다


## 다음 1칸을 고른다. 갈 곳이 없으면 현재 칸을 반환한다.
## 플레이어가 숲 은엄폐 타일에 있으면 시야 상실·탐지 차단으로 추격 대신 순찰 경로를 선택한다.
## last_seen은 플레이어가 숨어 들어가는 것을 봤거나 마지막으로 본 칸이다. 보이지 않는 동안에는 그 칸을 향해 간다.
func _pick_enemy_next_step(current: Vector2i, planned: Variant, visited: Array[Vector2i], last_seen: Variant = null, group: Dictionary = {}) -> Vector2i:
	var avoid_trap: bool = avoids_trap(group)
	var hunting: bool = is_hunting(group)
	if planned is Array:
		for pt_v: Variant in (planned as Array):
			if pt_v is Vector2i and (pt_v as Vector2i) != current:
				var pt: Vector2i = pt_v as Vector2i
				if hex_distance(current, pt) == 1 and has_tile(pt) and is_passable(pt) and not _is_trap_blocked(pt, avoid_trap):
					return pt
				break # 지정 경로가 막히면 버리고 아래 추격/순찰 판단으로 넘어간다
	var best_next: Vector2i = current
	if is_player_noticed_by(group, current):
		var best_dist: int = 999999
		for nb: Vector2i in get_neighbors(current):
			if visited.has(nb) or not has_tile(nb) or not is_passable(nb) or _is_trap_blocked(nb, avoid_trap):
				continue
			var d: int = hex_distance(nb, player_coord)
			if d < best_dist:
				best_dist = d
				best_next = nb
		return best_next
	if last_seen is Vector2i:
		var distances: Dictionary = _get_walk_distances(last_seen, HUNT_SEARCH_STEPS if hunting else LAST_SEEN_SEARCH_STEPS)
		var best_walk: int = int(distances.get(current, 9999))
		for nb: Vector2i in get_neighbors(current):
			if not visited.has(nb) and not _is_trap_blocked(nb, avoid_trap) and int(distances.get(nb, 9999)) < best_walk:
				best_walk = int(distances[nb])
				best_next = nb
		if best_next == current and hunting: # 길을 찾기에 너무 멀면 방향만 잡고 다가간다
			for nb: Vector2i in get_neighbors(current):
				if not visited.has(nb) and has_tile(nb) and is_passable(nb) and not _is_trap_blocked(nb, avoid_trap) and hex_distance(nb, player_coord) < hex_distance(best_next, player_coord):
					best_next = nb
		if best_next != current:
			return best_next
	# 은엄폐·시야 상실 시 플레이어 위치를 추적하지 않고 결정적 순찰 방향으로 이동
	var start_dir: int = posmod(current.x * 3 + current.y * 5 + map_seed, AXIAL_DIRECTIONS.size())
	for offset: int in range(AXIAL_DIRECTIONS.size()):
		var nb: Vector2i = current + AXIAL_DIRECTIONS[(start_dir + offset) % AXIAL_DIRECTIONS.size()]
		if visited.has(nb) or not has_tile(nb) or not is_passable(nb) or _is_trap_blocked(nb, avoid_trap):
			continue
		if nb == player_coord and (is_cover_tile(player_coord) or is_in_smoke(player_coord)):
			continue
		return nb
	return current


## 플레이어를 보고 있던 적이 이번 이동으로 놓치면 찾아갈 칸을 기억한다.
## 숨는 모습을 봤으면 좀비가 아닌 적은 그 은엄폐 칸으로, 시야 밖으로 벗어났으면 사람만 마지막으로 본 칸으로 간다.
func record_witnesses(from_coord: Vector2i, to_coord: Vector2i) -> void:
	last_witness_count = 0
	var is_hiding: bool = is_cover_tile(to_coord)
	for entry: Dictionary in get_hostile_entities():
		var coord: Vector2i = entry["coord"]
		var seen: Dictionary = entry["entity"]
		if not is_player_noticed_by(seen, coord, from_coord) or is_player_noticed_by(seen, coord, to_coord):
			continue
		if not is_hiding and not _has_member_of(seen, SEARCHER_TYPES):
			continue
		if is_hiding and get_entity_members(seen).all(func(member: Dictionary) -> bool: return ZOMBIE_TYPES.has(StringName(str(member["type"])))):
			if get_visibility(coord) == VisibilityState.VISIBLE:
				_discover("zombie_blind")
			continue
		var ent: Dictionary = (_tiles[coord] as Dictionary)["entity"]
		ent["last_seen_coord"] = to_coord if is_hiding else from_coord
		ent.erase("horde_led") # 직접 봤으므로 떼가 방향을 잃어도 기억한다
		ent["planned_path"] = [] as Array[Vector2i]
		var is_visible: bool = get_visibility(coord) == VisibilityState.VISIBLE
		if is_hiding:
			last_witness_count += 1
			if is_visible:
				_discover("witness")
		for member: Dictionary in get_entity_members(seen):
			if is_visible and SEARCHER_TYPES.has(StringName(str(member["type"]))):
				_discover("search:%s" % member["type"])


## 기억한 칸에 도착했거나 플레이어를 다시 발견하면 기억을 지운다.
func _update_last_seen(ent: Dictionary, coord: Vector2i) -> void:
	if ent.has("last_seen_coord") and (coord == ent["last_seen_coord"] or is_player_noticed_by(ent, coord)):
		ent.erase("last_seen_coord")


## dest로 이동한 뒤 남는 지정 경로. 지정 경로를 벗어났으면 비운다.
func _advance_planned_path(planned: Variant, from_coord: Vector2i, dest: Vector2i) -> Array[Vector2i]:
	var rest: Array[Vector2i] = []
	if planned is Array:
		for pt_v: Variant in (planned as Array):
			if pt_v is Vector2i and (pt_v as Vector2i) != from_coord:
				rest.append(pt_v as Vector2i)
	if rest.is_empty() or rest[0] != dest:
		return [] as Array[Vector2i]
	rest.remove_at(0)
	return rest


func get_all_enemy_expected_paths(visible_only: bool = true, steps: int = -1) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var paths: Dictionary = _plan_all_enemy_turn_paths(steps)
	for coord: Vector2i in paths:
		if visible_only and get_visibility(coord) != VisibilityState.VISIBLE:
			continue
		var ent: Dictionary = get_tile_entity(coord)
		var path: Array[Vector2i] = paths[coord] as Array[Vector2i]
		if path.size() < 2:
			continue
		entries.append({
			"coord": coord,
			"entity": ent,
			"path": path,
			"detects_player": is_player_noticed_by(ent, coord),
			"is_searching": ent.has("last_seen_coord") or is_hunting(ent) or _follows_traces(coord, ent, tracked_traces),
		})
	return entries


# ==============================================================================
# GDD [UI-01] 방문 이력, POI·고갈 추적 및 강물(river/water) 인접 판별 헬퍼
# ==============================================================================
func get_visit_count(coord: Vector2i) -> int:
	if _tiles.has(coord):
		var tile: Dictionary = _tiles[coord] as Dictionary
		if tile.has("visit_count"):
			return maxi(0, int(tile.get("visit_count", 0)))
	return maxi(0, int(_visit_counts.get(coord, 0)))


func set_visit_count(coord: Vector2i, count: int) -> bool:
	if not _tiles.has(coord):
		return false
	var clamped: int = maxi(0, count)
	_visit_counts[coord] = clamped
	(_tiles[coord] as Dictionary)["visit_count"] = clamped
	return true


func increment_visit_count(coord: Vector2i) -> int:
	var next_count: int = get_visit_count(coord) + 1
	_visit_counts[coord] = next_count
	if _tiles.has(coord):
		(_tiles[coord] as Dictionary)["visit_count"] = next_count
	return next_count


func has_visited(coord: Vector2i) -> bool:
	return get_visit_count(coord) > 0


## 이미 지나간 타일 여부:
## - 한 번 이상 방문한 뒤 떠난 타일(visit_count >= 1 && coord != player_coord)
## - 이미 지나갔던 타일에 재진입한 경우(visit_count >= 2)
func is_already_passed(coord: Vector2i) -> bool:
	var count: int = get_visit_count(coord)
	return count >= 2 or (count >= 1 and coord != player_coord)


func reset_visit_history(mark_current: bool = true) -> void:
	_visit_counts.clear()
	for key: Variant in _tiles.keys():
		if _tiles[key] is Dictionary:
			(_tiles[key] as Dictionary)["visit_count"] = 0
	if mark_current and has_tile(player_coord):
		set_visit_count(player_coord, 1)


func set_tile_poi(coord: Vector2i, poi_type: StringName, drop_count: int = -1) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	poi_type = SpecialTiles.to_poi(poi_type)
	var def: Dictionary = get_poi_definition(poi_type)
	var special: StringName = SpecialTiles.from_poi(poi_type)
	if special != tile["special_type"]:
		tile["special_type"] = special
		tile["special_category"] = str(SpecialTiles.TYPES[special]["category"]) if not special.is_empty() else ""
		tile["loot_tier"] = int(SpecialTiles.TYPES[special]["loot_tier"]) if not special.is_empty() else 0
		tile["discovered"] = false
		tile["deep_searched"] = false
		tile["special_used"] = false
		tile["special_day"] = 0
	if def.is_empty():
		tile["poi_type"] = POI_NONE
		tile["drop_count"] = -1
		tile["depleted"] = false
		return true
	var effective_drops: int = drop_count if drop_count >= 0 else int(def.get("default_drops", 1))
	tile["poi_type"] = poi_type
	tile["drop_count"] = effective_drops
	tile["depleted"] = (effective_drops == 0) # -1은 바탕 지형을 그대로 채집하는 특수 타일
	return true


## 시설의 이름과 기본 파밍 횟수. 특수 타일도 시설로 친다. 모르는 이름이면 빈 값.
static func get_poi_definition(poi_type: StringName) -> Dictionary:
	return POI_TABLE.get(poi_type, SpecialTiles.TYPES.get(poi_type, {})) as Dictionary


func get_poi_type(coord: Vector2i) -> StringName:
	if not _tiles.has(coord):
		return POI_NONE
	return StringName((_tiles[coord] as Dictionary).get("poi_type", POI_NONE))


func is_shelter_tile(coord: Vector2i) -> bool:
	return SHELTER_POI_TYPES.has(get_poi_type(coord))


## 플레이어가 서 있는 타일 기준으로 GameState의 거점 플래그를 맞춘다 (진입 시 확보, 이탈 시 해제).
## 불이 타는 칸과 온천에서는 한파 때 행동력을 써도 체온이 내려가지 않으며, 모닥불 칸에서는 체온이 정상 만충으로 즉시 회복된다.
func _sync_fire_state(state: Node) -> void:
	if state == null:
		return
	var on_fire: bool = has_tile_campfire(player_coord)
	state.set("by_fire", on_fire or get_special_type(player_coord) == SpecialTiles.HOT_SPRING)
	if on_fire and state.has_method("warm_body_temp"):
		var target_temp: float = float(state.get("DEFAULT_BODY_TEMP")) if state.get("DEFAULT_BODY_TEMP") != null else 36.5
		var cur_temp: float = float(state.get("body_temp"))
		if cur_temp < target_temp:
			state.call("warm_body_temp", target_temp - cur_temp)


func sync_shelter_state(game_state_override: Node = null) -> bool:
	var sheltered: bool = is_shelter_tile(player_coord)
	var state: Node = _resolve_game_state(game_state_override)
	_sync_fire_state(state)
	if state != null:
		state.set("at_camp", TradeSystem.get_kind(self, player_coord) == TradeSystem.CAMP)
	if state != null and state.has_method("set_has_shelter"):
		state.call("set_has_shelter", sheltered)
	return sheltered


func get_poi_label(coord: Vector2i) -> String:
	var poi: StringName = get_poi_type(coord)
	return str(get_poi_definition(poi).get("label", String(poi))) if poi != POI_NONE else ""


func get_poi_short_label(coord: Vector2i) -> String:
	var poi: StringName = get_poi_type(coord)
	return str(get_poi_definition(poi).get("short", ""))


# ==============================================================================
# 특수 타일 (종류와 규칙은 SpecialTiles 참고)
# ==============================================================================
func get_special_type(coord: Vector2i) -> StringName:
	return (_tiles[coord] as Dictionary)["special_type"] if _tiles.has(coord) else &""


## 특수 타일의 상태를 바꿀 수 있는 원본. 없는 칸이면 빈 값.
func get_special_tile(coord: Vector2i) -> Dictionary:
	return _tiles.get(coord, {}) as Dictionary


func get_special_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for coord: Vector2i in _tiles:
		if not StringName((_tiles[coord] as Dictionary)["special_type"]).is_empty():
			coords.append(coord)
	return coords


## 이 맵에 꼭 있는 연구소 자리 (없으면 null). 시드가 바뀌면 다시 정한다.
func get_home_lab_coord() -> Variant:
	if _home_lab.get("seed") != map_seed:
		_home_lab = {"seed": map_seed, "coord": null} # 자리를 찾는 동안 다시 들어와도 멈추지 않게 먼저 적어 둔다
		_home_lab["coord"] = SpecialTiles.find_home_lab(self)
	return _home_lab["coord"]


## 아직 만들지 않은 칸이 강·호수·도로·도시·산이 아닌 맨땅일지 미리 본다.
func is_plain_ground(coord: Vector2i) -> bool:
	var plan: Dictionary = _get_path_plan(_get_path_region(coord))
	for kind: String in ["river", "lake", "road", "city", "landing"]:
		if (plan[kind] as Dictionary).has(coord):
			return false
	return bool((TERRAIN_TABLE[_get_base_terrain(coord)] as Dictionary)["passable"])


## 가장 가까운 특수 타일까지의 방향과 대략 거리. 지금까지 만들어진 지도에서 찾는다.
## {"found", "special_type", "label", "coord", "direction": 8방향 글자, "distance", "text"}
func get_direction_hint_to(target_special_type: String, undiscovered_only: bool = false) -> Dictionary:
	var type: StringName = StringName(target_special_type)
	var hint: Dictionary = {"found": false, "special_type": type, "label": "", "coord": player_coord, "direction": "", "distance": -1, "text": ""}
	var coords: Array[Vector2i] = get_special_coords()
	coords.sort()
	for coord: Vector2i in coords:
		var distance: int = hex_distance(player_coord, coord)
		if get_special_type(coord) != type or coord == player_coord or (undiscovered_only and bool(get_special_tile(coord)["discovered"])):
			continue
		if not bool(hint["found"]) or distance < int(hint["distance"]):
			hint["found"] = true
			hint["coord"] = coord
			hint["distance"] = distance
	if bool(hint["found"]):
		hint["label"] = get_poi_label(hint["coord"])
		hint["direction"] = get_direction_label(player_coord, hint["coord"])
		hint["text"] = "%s: %s 약 %d칸" % [hint["label"], hint["direction"], hint["distance"]]
	return hint


## 화면 기준 방위 (타일 좌표 대신 플레이어가 바로 알아볼 수 있는 방향)
static func get_direction_label(from_coord: Vector2i, to_coord: Vector2i) -> String:
	var angle: float = axial_to_pixel(to_coord - from_coord, 1.0).angle()
	return ["동쪽", "남동쪽", "남쪽", "남서쪽", "서쪽", "북서쪽", "북쪽", "북동쪽"][posmod(roundi(angle / (PI / 4.0)), 8)]


## 시야에 처음 들어온 특수 타일을 발견 처리하고, 시야에 들어온 나침반 단서를 자동 제거한다. 화면에 알릴 것은 take_discoveries()로 꺼낸다.
func _discover_specials(state: Node) -> void:
	_new_discoveries.append_array(SpecialTiles.discover_visible(self, state))
	prune_visible_compass_pins()


## 언덕(hill), 전망대(cliff_lookout), 또는 숲(forest)인지 판별한다.
func is_scout_tile(coord: Vector2i) -> bool:
	return has_tile(coord) and (get_terrain(coord) == TERRAIN_HILL or get_special_type(coord) == SpecialTiles.LOOKOUT or get_terrain(coord) == TERRAIN_FOREST)


func is_tile_scouted(coord: Vector2i) -> bool:
	return has_tile(coord) and bool((_tiles[coord] as Dictionary).get("scouted", false))


## 현재 타일에서 원거리 정찰을 할 수 없는 이유. 비어 있으면 실행 가능하다.
func get_scout_block_reason(coord: Vector2i, game_state_override: Node = null) -> StringName:
	if not has_tile(coord):
		return &"invalid_tile"
	if coord != player_coord:
		return &"not_on_tile"
	if not is_scout_tile(coord):
		return &"not_scout_terrain"
	if is_tile_scouted(coord):
		return &"already_scouted"
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return &"missing_game_state"
	if not bool(state.call("can_consume_ap", SCOUT_AP_COST)):
		return &"insufficient_ap"
	return &""


## 숲 타일 정찰 (AP 1): 현재 숲 타일에 머무는 동안 시야 페널티를 해제해 2칸(+장비/유물 보정)이 보이도록 한다.
func scout_forest_tile(game_state_override: Node = null) -> Dictionary:
	var coord: Vector2i = player_coord
	if not has_tile(coord):
		return {"ok": false, "reason": &"invalid_tile", "coord": coord}
	if get_terrain(coord) != TERRAIN_FOREST:
		return {"ok": false, "reason": &"not_scout_terrain", "coord": coord}
	if is_tile_scouted(coord) or (forest_scout_coord != null and forest_scout_coord == coord):
		return {"ok": false, "reason": &"already_scouted", "coord": coord}
	var state: Node = _resolve_game_state(game_state_override)
	if state == null:
		return {"ok": false, "reason": &"missing_game_state", "coord": coord}
	if not bool(state.call("consume_ap", SCOUT_AP_COST)):
		return {"ok": false, "reason": &"insufficient_ap", "coord": coord}
	(_tiles[coord] as Dictionary)["scouted"] = true
	forest_scout_coord = coord
	update_visibility()
	grid_changed.emit()
	return {"ok": true, "reason": &"", "coord": coord, "ap_cost": SCOUT_AP_COST, "mode": &"forest", "vision_radius": get_effective_vision_radius(coord)}


## 반경 4~12칸 안의 미발견 주요 지점을 찾아 나침반 단서로 저장한다(최대 2개).
## 우선순위 1: 연구소·생존자 캠프·떠돌이 상인·좀비 둥지 / 우선순위 2: 기타 특수 타일·보급소.
## 목표가 없으면 AP를 소모하지 않고 {"ok": false, "reason": &"no_scout_target"} 반환.
func scout_from_current_tile(game_state_override: Node = null) -> Dictionary:
	if get_terrain(player_coord) == TERRAIN_FOREST and get_special_type(player_coord) != SpecialTiles.LOOKOUT:
		return scout_forest_tile(game_state_override)
	var coord: Vector2i = player_coord
	var reason: StringName = get_scout_block_reason(coord, game_state_override)
	if not reason.is_empty():
		return {"ok": false, "reason": reason, "coord": coord}
	var best_coord: Vector2i = Vector2i.ZERO
	var best_priority: int = 99
	var best_distance: int = 999
	var best_kind: StringName = &""
	var best_label: String = ""
	var found: bool = false
	for candidate: Vector2i in _tiles:
		if candidate == coord:
			continue
		var dist: int = hex_distance(coord, candidate)
		if dist < SCOUT_MIN_RADIUS or dist > SCOUT_MAX_RADIUS:
			continue
		if get_visibility(candidate) == VisibilityState.VISIBLE:
			continue
		var priority: int = 99
		var kind: StringName = &""
		var label: String = ""
		var poi: StringName = get_poi_type(candidate)
		var special: StringName = get_special_type(candidate)
		if poi == SpecialTiles.LAB_POI or special == SpecialTiles.LAB:
			priority = 1
			kind = &"lab"
			label = get_poi_label(candidate) if poi != POI_NONE else str(SpecialTiles.TYPES[SpecialTiles.LAB]["label"])
		elif traders.has(candidate):
			var t_kind: StringName = TradeSystem.get_kind(self, candidate)
			priority = 1
			kind = t_kind if not t_kind.is_empty() else &"trader"
			label = str(TradeSystem.LABELS.get(t_kind, "상인"))
		elif nests.has(candidate):
			priority = 1
			kind = &"nest"
			label = "좀비 둥지"
		elif special != &"" and not bool((_tiles[candidate] as Dictionary).get("discovered", false)):
			priority = 2
			kind = special
			label = str(SpecialTiles.TYPES[special]["label"]) if SpecialTiles.TYPES.has(special) else get_poi_label(candidate)
		elif poi != POI_NONE and not bool((_tiles[candidate] as Dictionary).get("depleted", false)):
			priority = 2
			kind = poi
			label = get_poi_label(candidate)
		if priority >= 99:
			continue
		if not found or priority < best_priority or (priority == best_priority and dist < best_distance):
			found = true
			best_coord = candidate
			best_priority = priority
			best_distance = dist
			best_kind = kind
			best_label = label
	if not found:
		return {"ok": false, "reason": &"no_scout_target", "coord": coord}
	var state: Node = _resolve_game_state(game_state_override)
	if not bool(state.call("consume_ap", SCOUT_AP_COST)):
		return {"ok": false, "reason": &"insufficient_ap", "coord": coord}
	(_tiles[coord] as Dictionary)["scouted"] = true
	var dir_label: String = get_direction_label(coord, best_coord)
	var dir_index: int = _get_hex_dir_index(coord, best_coord)
	var pin: Dictionary = {
		"coord": best_coord,
		"kind": best_kind,
		"label": best_label,
		"direction": dir_label,
		"distance": best_distance,
		"dir_index": dir_index,
	}
	# 동일 좌표 기존 핀은 갱신하고 최대 SCOUT_PIN_LIMIT(2)개만 유지
	compass_pins = compass_pins.filter(func(p: Dictionary) -> bool: return p.get("coord") != best_coord)
	compass_pins.append(pin)
	while compass_pins.size() > SCOUT_PIN_LIMIT:
		compass_pins.remove_at(0)
	grid_changed.emit()
	return {"ok": true, "reason": &"", "coord": coord, "ap_cost": SCOUT_AP_COST, "pin": pin.duplicate(true)}


## 시야에 들어온 나침반 단서를 자동 제거한다.
func prune_visible_compass_pins() -> int:
	if compass_pins.is_empty():
		return 0
	var before: int = compass_pins.size()
	compass_pins = compass_pins.filter(func(p: Dictionary) -> bool:
		var pc: Variant = p.get("coord", null)
		return pc is Vector2i and get_visibility(pc as Vector2i) != VisibilityState.VISIBLE
	)
	return before - compass_pins.size()


func get_compass_pins() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in compass_pins:
		out.append(p.duplicate(true))
	return out


## 시야 밖(안개 속)에서 플레이어 주변으로 다가오거나 근접 잠복 중인 맵 적의 방위별 기척을 돌려준다 (O(R^2)).
## 이미 시야에 보이는 적과 이벤트 전용 적은 제외하며, 같은 6방위의 적은 하나로 합산한다.
func get_approaching_enemy_cues(max_range: int = 4) -> Array[Dictionary]:
	var by_dir: Dictionary = {}
	for dq: int in range(-max_range, max_range + 1):
		var dr_min: int = maxi(-max_range, -dq - max_range)
		var dr_max: int = mini(max_range, -dq + max_range)
		for dr: int in range(dr_min, dr_max + 1):
			if dq == 0 and dr == 0:
				continue
			var coord := Vector2i(player_coord.x + dq, player_coord.y + dr)
			if not _tiles.has(coord) or get_visibility(coord) == VisibilityState.VISIBLE:
				continue
			var ent: Dictionary = get_hostile_entity_at(coord)
			if ent.is_empty():
				continue
			var dist: int = hex_distance(player_coord, coord)
			var members: Array[Dictionary] = get_entity_members(ent)
			var is_chasing: bool = ent.get("last_seen_coord") == player_coord \
				or members.any(func(m: Dictionary) -> bool: return bool(m.get("horde", false)) or bool(m.get("hunting", false)))
			if not is_chasing and dist > 3:
				continue
			var dir_idx: int = _get_hex_dir_index(player_coord, coord)
			if not by_dir.has(dir_idx):
				by_dir[dir_idx] = {
					"dir_index": dir_idx,
					"count": 0,
					"min_dist": dist,
					"is_chasing": false,
					"is_urgent": false,
				}
			var cue: Dictionary = by_dir[dir_idx] as Dictionary
			cue["count"] = int(cue["count"]) + maxi(1, members.size())
			cue["min_dist"] = mini(int(cue["min_dist"]), dist)
			cue["is_chasing"] = bool(cue["is_chasing"]) or is_chasing
			cue["is_urgent"] = bool(cue["is_urgent"]) or dist <= 2 or is_chasing
	var keys: Array = by_dir.keys()
	keys.sort()
	var out: Array[Dictionary] = []
	for k: Variant in keys:
		out.append(by_dir[k] as Dictionary)
	return out


static func _get_hex_dir_index(from_coord: Vector2i, to_coord: Vector2i) -> int:
	var aim: Vector2 = axial_to_pixel(to_coord - from_coord, 1.0)
	var best_idx: int = 0
	var best_angle: float = INF
	for i: int in range(AXIAL_DIRECTIONS.size()):
		var a: float = absf(aim.angle_to(axial_to_pixel(AXIAL_DIRECTIONS[i], 1.0)))
		if a < best_angle:
			best_angle = a
			best_idx = i
	return best_idx


func take_discoveries() -> Array[Dictionary]:
	var found: Array[Dictionary] = _new_discoveries
	_new_discoveries = []
	return found


func get_remaining_drop_count(coord: Vector2i) -> int:
	if not _tiles.has(coord):
		return -1
	return int((_tiles[coord] as Dictionary).get("drop_count", -1))


func is_tile_depleted(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if bool(tile.get("depleted", false)):
		return true
	var poi: StringName = StringName(tile.get("poi_type", POI_NONE))
	var drops: int = int(tile.get("drop_count", -1))
	return poi != POI_NONE and drops == 0


func consume_tile_drop(coord: Vector2i) -> Dictionary:
	if not _tiles.has(coord):
		return {"ok": false, "depleted": false, "remaining_drops": -1}
	var tile: Dictionary = _tiles[coord] as Dictionary
	var poi: StringName = StringName(tile.get("poi_type", POI_NONE))
	var drops: int = int(tile.get("drop_count", -1))
	if poi == POI_NONE or drops < 0:
		return {"ok": true, "depleted": false, "remaining_drops": -1}
	if drops <= 0:
		tile["depleted"] = true
		return {"ok": false, "depleted": true, "remaining_drops": 0}
	var next_drops: int = maxi(0, drops - 1)
	tile["drop_count"] = next_drops
	tile["depleted"] = (next_drops <= 0)
	grid_changed.emit()
	return {"ok": true, "depleted": bool(tile["depleted"]), "remaining_drops": next_drops}


static func is_river_terrain(terrain: StringName) -> bool:
	return terrain == TERRAIN_RIVER or terrain == TERRAIN_WATER


static func is_water_terrain(terrain: StringName) -> bool:
	return is_river_terrain(terrain) or terrain == TERRAIN_LAKE


## 현재 타일 또는 6방향 인접 타일이 강이나 호수인지 판별한다.
func is_near_river(coord: Vector2i) -> bool:
	if has_tile(coord) and is_water_terrain(get_terrain(coord)):
		return true
	for neighbor: Vector2i in get_neighbors(coord):
		if has_tile(neighbor) and is_water_terrain(get_terrain(neighbor)):
			return true
	return false


# ==============================================================================
# GDD v0.3.3: 강물(최소 3타일 연속) 및 평지 도로 자동 타일링 연결 헬퍼
# ==============================================================================
func set_tile_road(coord: Vector2i, enabled: bool) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	if enabled and StringName(tile.get("terrain", &"")) != TERRAIN_PLAIN:
		return false
	tile["has_road"] = enabled
	return true


func set_tile_bridge(coord: Vector2i, enabled: bool) -> bool:
	if not is_river_terrain(get_terrain(coord)):
		return false
	(_tiles[coord] as Dictionary)["has_bridge"] = enabled
	return true


func is_bridge_tile(coord: Vector2i) -> bool:
	return _tiles.has(coord) and bool((_tiles[coord] as Dictionary).get("has_bridge", false)) and is_river_terrain(get_terrain(coord))


## 다리가 놓인 방향(AXIAL_DIRECTIONS 번호). 그 방향과 반대 방향의 칸이 다리 양 끝이다. 다리가 없으면 -1.
func get_bridge_direction(coord: Vector2i) -> int:
	if not is_bridge_tile(coord):
		return -1
	var options: Array[int] = _get_bridge_options(get_river_connection_mask(coord))
	for dir_index: int in options:
		var ends: Array[Vector2i] = [coord + AXIAL_DIRECTIONS[dir_index], coord + AXIAL_DIRECTIONS[(dir_index + 3) % 6]]
		if ends.all(func(c: Vector2i) -> bool: return is_passable(c) and not is_river_terrain(get_terrain(c))):
			return dir_index
	return options[0] if not options.is_empty() else -1


## 곧은 물길이나 완만한 굽이를 가로지르는 방향들. 그 밖의 모양에는 다리를 놓지 않는다.
static func _get_bridge_options(river_mask: int) -> Array[int]:
	var options: Array[int] = []
	for i: int in range(3):
		if river_mask == (1 << i) | (1 << (i + 3)):
			options.assign([(i + 1) % 3, (i + 2) % 3])
	for i: int in range(6):
		if river_mask == (1 << i) | (1 << ((i + 2) % 6)):
			options.assign([(i + 1) % 3])
	return options


func is_road_tile(coord: Vector2i) -> bool:
	if not _tiles.has(coord):
		return false
	var tile: Dictionary = _tiles[coord] as Dictionary
	return StringName(tile.get("terrain", &"")) == TERRAIN_PLAIN and bool(tile.get("has_road", false))


## 6방향 인접 강/물 타일 연결 비트마스크를 반환한다 (AXIAL_DIRECTIONS 인덱스 기준).
func get_river_connection_mask(coord: Vector2i) -> int:
	return _get_path_connection_mask(coord, &"river")


## 6방향 인접 평지 도로 타일 연결 비트마스크를 반환한다 (AXIAL_DIRECTIONS 인덱스 기준).
func get_road_connection_mask(coord: Vector2i) -> int:
	return _get_path_connection_mask(coord, &"road")


## 연결된 방향 중 이웃 칸이 아직 미발견인 방향만 담은 비트마스크 (길이 끝난 것과 안개에 가려진 것을 구분한다).
func get_fog_connection_mask(coord: Vector2i, kind: StringName) -> int:
	var mask: int = _get_path_connection_mask(coord, kind)
	for i: int in range(AXIAL_DIRECTIONS.size()):
		if get_visibility(coord + AXIAL_DIRECTIONS[i]) != VisibilityState.UNEXPLORED:
			mask &= ~(1 << i)
	return mask


func _is_path_tile(coord: Vector2i, kind: StringName) -> bool:
	return has_tile(coord) and (is_river_terrain(get_terrain(coord)) if kind == &"river" else is_road_tile(coord))


## 세 칸이 서로 맞닿은 삼각형에서는 한 변을 빼서 엉킴을 막는다.
## 세 변 중 순서가 가장 뒤인 변만 빼므로 양쪽 칸의 판단이 항상 같고, 전체 연결은 끊기지 않는다.
func _get_path_connection_mask(coord: Vector2i, kind: StringName) -> int:
	if not _is_path_tile(coord, kind):
		return 0
	var mask: int = 0
	for i: int in range(AXIAL_DIRECTIONS.size()):
		var nb: Vector2i = coord + AXIAL_DIRECTIONS[i]
		if not _is_path_tile(nb, kind):
			continue
		var is_redundant: bool = false
		for side: int in [1, 5]:
			var third: Vector2i = coord + AXIAL_DIRECTIONS[(i + side) % 6]
			if _is_path_tile(third, kind) and _is_edge_after(coord, nb, coord, third) and _is_edge_after(coord, nb, nb, third):
				is_redundant = true
		if not is_redundant:
			mask |= (1 << i)
	# 강의 끝 칸은 옆 호수로 흘러들게 잇는다
	if kind == &"river" and mask & (mask - 1) == 0:
		for i: int in range(AXIAL_DIRECTIONS.size()):
			if get_terrain(coord + AXIAL_DIRECTIONS[i]) == TERRAIN_LAKE:
				return mask | (1 << i)
	return mask


static func _is_edge_after(a1: Vector2i, a2: Vector2i, b1: Vector2i, b2: Vector2i) -> bool:
	var a_low: Vector2i = a1 if a1 < a2 else a2
	var b_low: Vector2i = b1 if b1 < b2 else b2
	if a_low != b_low:
		return a_low > b_low
	return (a2 if a1 < a2 else a1) > (b2 if b1 < b2 else b1)


func get_connected_directions(coord: Vector2i, kind: StringName) -> Array[int]:
	var mask: int = get_river_connection_mask(coord) if kind == &"river" else get_road_connection_mask(coord)
	var dirs: Array[int] = []
	for i: int in range(AXIAL_DIRECTIONS.size()):
		if (mask & (1 << i)) != 0:
			dirs.append(i)
	return dirs


## 특정 강/물 타일이 속한 연속 강물 체인의 총 타일 수를 반환한다.
func get_river_chain_length_at(coord: Vector2i) -> int:
	if not has_tile(coord) or not is_river_terrain(get_terrain(coord)):
		return 0
	var visited: Dictionary = {coord: true}
	var queue: Array[Vector2i] = [coord]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for neighbor: Vector2i in get_neighbors(cur):
			if not visited.has(neighbor) and has_tile(neighbor) and is_river_terrain(get_terrain(neighbor)):
				visited[neighbor] = true
				queue.append(neighbor)
	return visited.size()


## 맵 내 레거시 water(WX) 타일 수를 반환한다 (v0.3.6 RX 단일화 검증용: 기본 생성 맵에서는 0이어야 함).
func count_water_tiles() -> int:
	var count: int = 0
	for key: Variant in _tiles.keys():
		if key is Vector2i and get_terrain(key as Vector2i) == TERRAIN_WATER:
			count += 1
	return count


## 맵 내 강물 타일이 삼각형·ㅁ자 등 닫힌 폐곡선(사이클)을 형성하는지 검사한다.
## 모든 연결 컴포넌트가 트리(간선 수 == 정점 수 - 1)이면 false(폐곡선 없음)를 반환한다.
func has_river_closed_loop() -> bool:
	var visited: Dictionary = {}
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var start_c: Vector2i = key as Vector2i
		if visited.has(start_c) or not is_river_terrain(get_terrain(start_c)):
			continue
		var queue: Array[Vector2i] = [start_c]
		visited[start_c] = true
		var head: int = 0
		var degree_sum: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			for nb: Vector2i in get_neighbors(cur):
				if has_tile(nb) and is_river_terrain(get_terrain(nb)):
					degree_sum += 1
					if not visited.has(nb):
						visited[nb] = true
						queue.append(nb)
		var edge_count: int = degree_sum >> 1
		if edge_count >= queue.size():
			return true
	return false


## 맵 내 가장 긴 연속 강물 체인 길이를 반환한다.
func get_longest_river_chain_length() -> int:
	var visited: Dictionary = {}
	var best: int = 0
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if visited.has(c) or not is_river_terrain(get_terrain(c)):
			continue
		var queue: Array[Vector2i] = [c]
		visited[c] = true
		var head: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			for nb: Vector2i in get_neighbors(cur):
				if not visited.has(nb) and has_tile(nb) and is_river_terrain(get_terrain(nb)):
					visited[nb] = true
					queue.append(nb)
		best = maxi(best, queue.size())
	return best


## HUD/렌더러 표시용 타일 요약을 반환한다 (UNEXPLORED 타일은 지형/위험도 정보를 누출하지 않는다).
func get_tile_summary(coord: Vector2i, game_state_override: Node = null) -> Dictionary:
	if not _tiles.has(coord):
		return {"valid": false, "coord": coord}

	var vis: VisibilityState = get_visibility(coord)
	var is_player_tile: bool = (coord == player_coord)
	if vis == VisibilityState.UNEXPLORED:
		return {
			"valid": true,
			"coord": coord,
			"visibility": vis,
			"visibility_name": &"unexplored",
			"terrain": &"",
			"terrain_label": "미탐사",
			"risk_level": &"",
			"risk_label": "미확인",
			"passable": false,
			"move_cost": -1,
			"can_move": false,
			"move_block_reason": &"unexplored",
			"forageable": false,
			"has_event_hint": false,
			"event": get_tile_event_info(coord),
			"is_player_tile": is_player_tile,
			"visit_count": 0,
			"visited": false,
			"already_passed": false,
			"passed_label": "",
			"near_river": false,
			"poi_type": POI_NONE,
			"poi_label": "",
			"poi_short_label": "",
			"drop_count": -1,
			"depleted": false,
			"has_road": false,
			"road": {},
			"has_campfire": false,
			"trap": 0,
			"nest_days": -1,
			"trader": &"",
			"special_type": &"",
			"special_category": "",
			"discovered": false,
			"loot_tier": 0,
			"deep_searched": false,
			"special_used": false,
			"special_day": 0,
			"scouted": false,
			"animal": {},
			"river_mask": 0,
			"road_mask": 0,
			"entity": {},
			"sighting": SightingSystem.get_at(self, coord),
			"provides_cover": false,
			"cover_label": "",
			"vision_penalty": 0,
			"expected_path": ([] as Array[Vector2i]),
			"river_crossing": {},
		}

	var terrain: StringName = get_terrain(coord)
	var tile: Dictionary = _tiles[coord] as Dictionary
	var risk_level: StringName = get_risk_level(coord)
	var block_reason: StringName = get_move_block_reason(coord, game_state_override)
	var move_cost: int = get_move_cost(coord)
	if block_reason == &"not_adjacent":
		var reach: Dictionary = get_move_range(game_state_override).get(coord, {}) as Dictionary
		var move_state: Node = _resolve_game_state(game_state_override)
		if not reach.is_empty():
			block_reason = &""
			move_cost = int(reach["cost"])
		elif move_state != null and move_state.has_method("can_move_with_inventory") and not bool(move_state.call("can_move_with_inventory")):
			block_reason = &"inventory_over_limit"
	var visit_count: int = get_visit_count(coord)
	var already_passed: bool = is_already_passed(coord)
	var provides_cover: bool = is_cover_tile(coord)
	var crossing: Dictionary = get_river_crossing(coord, _resolve_game_state(game_state_override))
	if block_reason == &"not_adjacent": # 걸어서는 못 가도 옆의 강만 건너면 닿는 칸
		var route: Dictionary = find_crossing_to(coord, _resolve_game_state(game_state_override))
		if not route.is_empty() and bool(route["crossing"]["has_route"]):
			crossing = route["crossing"]
			crossing["via"] = route["river"]
			block_reason = get_move_block_reason(route["river"], game_state_override)
	var visible_entity: Dictionary = get_tile_entity(coord) if vis == VisibilityState.VISIBLE else {}
	var expected_path: Array[Vector2i] = []
	if vis == VisibilityState.VISIBLE and not visible_entity.is_empty():
		expected_path = get_enemy_expected_path(coord)
	return {
		"valid": true,
		"coord": coord,
		"visibility": vis,
		"visibility_name": get_visibility_name(coord),
		"terrain": terrain,
		"terrain_label": get_terrain_label(coord),
		"terrain_note": str((TERRAIN_TABLE[terrain] as Dictionary).get("note", "")) if TERRAIN_TABLE.has(terrain) else "",
		"risk_level": risk_level,
		"risk_label": str(RISK_LABELS.get(risk_level, "보통")),
		"passable": is_passable(coord),
		"move_cost": int(crossing["cost"]) if bool(crossing.get("has_route", false)) else move_cost,
		"terrain_move_cost": _get_terrain_move_cost(coord),
		"river_crossing": crossing,
		"can_move": block_reason == &"",
		"move_block_reason": block_reason,
		"forageable": is_forageable(coord),
		"has_event_hint": has_event_hint(coord) if vis == VisibilityState.VISIBLE else false,
		"event": get_tile_event_info(coord),
		"is_player_tile": is_player_tile,
		"visit_count": visit_count,
		"visited": visit_count > 0,
		"already_passed": already_passed,
		"passed_label": "이미 지나간 타일" if already_passed else "",
		"near_river": is_near_river(coord),
		"poi_type": get_poi_type(coord),
		"poi_label": get_poi_label(coord),
		"poi_short_label": get_poi_short_label(coord),
		"drop_count": get_remaining_drop_count(coord),
		"depleted": is_tile_depleted(coord),
		"has_road": is_road_tile(coord),
		"road": get_road_info(coord),
		"has_campfire": has_tile_campfire(coord),
		"trap": get_tile_trap(coord),
		"nest_days": NestSystem.get_days_to_spawn(self, coord, _get_current_day()),
		"trader": TradeSystem.get_kind(self, coord),
		"special_type": tile["special_type"],
		"special_category": tile["special_category"],
		"discovered": tile["discovered"],
		"loot_tier": tile["loot_tier"],
		"deep_searched": tile["deep_searched"],
		"special_used": tile["special_used"],
		"special_day": tile["special_day"],
		"scouted": bool(tile.get("scouted", false)),
		"animal": HuntingSystem.get_tile_info(self, coord, _get_current_day()),
		"river_mask": get_river_connection_mask(coord),
		"road_mask": get_road_connection_mask(coord),
		"entity": visible_entity,
		"sighting": SightingSystem.get_at(self, coord),
		"provides_cover": provides_cover,
		"cover_label": "은엄폐 (적 시야·탐지 차단)" if provides_cover else "",
		"vision_penalty": get_terrain_vision_penalty(coord),
		"expected_path": expected_path,
	}


## 테스트 및 초기 프로토타입용 결정적 헥스 클러스터 맵을 생성한다.
func generate_demo_map(map_radius: int = 3, seed_value: int = 2026) -> void:
	_tiles.clear()
	_visit_counts.clear()
	sightings.clear()
	_path_plans.clear()
	animal_trail = {}
	next_trail_day = 0
	nests.clear()
	traders.clear()
	compass_pins.clear()
	forest_scout_coord = null
	_new_discoveries.clear()
	noise_alert.clear()
	road_bonus_ready = false
	map_seed = seed_value
	is_terrain_clustered = true
	var effective_radius: int = maxi(1, map_radius)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map_seed

	for q: int in range(-effective_radius, effective_radius + 1):
		var r_min: int = maxi(-effective_radius, -q - effective_radius)
		var r_max: int = mini(effective_radius, -q + effective_radius)
		for r: int in range(r_min, r_max + 1):
			var coord: Vector2i = Vector2i(q, r)
			var terrain: StringName = TERRAIN_PLAIN
			if coord != Vector2i.ZERO:
				terrain = _get_base_terrain(coord)
			set_tile(coord, terrain, VisibilityState.UNEXPLORED)
			if coord != Vector2i.ZERO and is_passable(coord) and rng.randf() < _get_balance("tile_event_pct", TILE_EVENT_PCT) / 100.0:
				set_tile_event_hint(coord, true)

	# 시작 지점(0, 0)을 평지로 확보하고, 구역 계획에 따라 강과 도로를 놓는다.
	set_tile(Vector2i.ZERO, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
	_apply_path_plans_to_new_map()
	_seed_demo_patrol_entities(effective_radius, rng)

	# 시작 지점(0, 0)과 최소 1개 인접 타일은 이동 가능하도록 보장한다.
	var has_passable_neighbor: bool = false
	for neighbor: Vector2i in get_neighbors(Vector2i.ZERO):
		if has_tile(neighbor) and is_passable(neighbor):
			has_passable_neighbor = true
			break
	if not has_passable_neighbor and has_tile(Vector2i(1, 0)):
		set_tile(Vector2i(1, 0), TERRAIN_PLAIN, VisibilityState.UNEXPLORED)

	for key: Variant in _tiles.keys():
		_apply_terrain_variant(key as Vector2i)
		_fit_sites_to_terrain(key as Vector2i)
		_try_place_golden_chest(key as Vector2i)

	player_coord = Vector2i.ZERO
	set_visit_count(player_coord, 1)
	update_visibility()
	grid_changed.emit()


# ==============================================================================
# V2-16 강·도로 구역 계획
# ==============================================================================
static func _get_path_region(coord: Vector2i) -> Vector2i:
	return Vector2i(floori(float(coord.x + PATH_REGION_HALF) / PATH_REGION_SIZE), floori(float(coord.y + PATH_REGION_HALF) / PATH_REGION_SIZE))


## 구역 계획을 돌려준다. 처음 쓰는 구역이면 만든다. 이미 놓인 타일은 바꾸지 않고, 비어 있는 칸만 계획에 쓴다.
func _get_path_plan(region: Vector2i) -> Dictionary:
	if not _path_plans.has(region):
		_path_plans[region] = _build_path_plan(region, false)
	return _path_plans[region] as Dictionary


## 새 맵 전용: 방금 뿌린 지형 위에 계획된 강·도로를 덮어쓴다.
func _apply_path_plans_to_new_map() -> void:
	var coords: Array[Vector2i] = get_all_coords()
	for coord: Vector2i in coords:
		var region: Vector2i = _get_path_region(coord)
		if not _path_plans.has(region):
			_path_plans[region] = _build_path_plan(region, true)
	for coord: Vector2i in coords:
		var plan: Dictionary = _path_plans[_get_path_region(coord)] as Dictionary
		if (plan["river"] as Dictionary).has(coord):
			set_tile(coord, TERRAIN_RIVER, VisibilityState.UNEXPLORED)
			set_tile_bridge(coord, (plan["bridge"] as Dictionary).has(coord))
		elif (plan["road"] as Dictionary).has(coord):
			(_tiles[coord] as Dictionary)["terrain"] = TERRAIN_PLAIN
			set_tile_road(coord, true)
		elif (plan["lake"] as Dictionary).has(coord):
			set_tile(coord, TERRAIN_LAKE, VisibilityState.UNEXPLORED)
		elif (plan["city"] as Dictionary).has(coord):
			(_tiles[coord] as Dictionary)["terrain"] = TERRAIN_CITY
		elif (plan["landing"] as Dictionary).has(coord):
			(_tiles[coord] as Dictionary)["terrain"] = TERRAIN_PLAIN


func _build_path_plan(region: Vector2i, is_new_map: bool) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, region.x, region.y, "path_plan"])
	var center: Vector2i = region * PATH_REGION_SIZE
	var river: Dictionary = _plan_river(center, rng, is_new_map)
	var crossing: Dictionary = _plan_river_branch(region, center, river, is_new_map)
	var road: Dictionary = _plan_roads(region, center, river, is_new_map)
	var blocked: Dictionary = river.merged(road)
	blocked.merge(crossing["landing"])
	var lake: Dictionary = _plan_lake(region, center, river, blocked, is_new_map)
	blocked.merge(lake)
	return {"river": river, "road": road, "lake": lake, "city": _plan_city(region, center, blocked, is_new_map), "bridge": crossing["bridge"], "landing": crossing["landing"]}


## 완만하게 굽은 칸에서 물길 하나를 더 뻗어 세 갈래로 만들고, 갈라진 땅이 끊기지 않게 본류와 지류에 다리를 하나씩 놓는다.
## 다리 두 개를 놓을 수 없으면 갈라지지 않는다. river에 지류를 더하고 {"bridge", "landing"}을 돌려준다.
func _plan_river_branch(region: Vector2i, center: Vector2i, river: Dictionary, is_new_map: bool) -> Dictionary:
	var none: Dictionary = {"bridge": {}, "landing": {}}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, region.x, region.y, "river_branch"])
	if river.is_empty() or (region != Vector2i.ZERO and rng.randf() >= RIVER_BRANCH_CHANCE):
		return none
	var main: Array = river.keys()
	var first: int = rng.randi_range(0, main.size() - 1)
	for step: int in range(main.size()):
		var hub: Vector2i = main[(first + step) % main.size()]
		var mask: int = _get_chain_mask(hub, river)
		for i: int in range(6):
			if mask != (1 << i) | (1 << ((i + 2) % 6)):
				continue
			for _attempt: int in range(6):
				var branch: Dictionary = _grow_river_branch(hub, (i + 4) % 6, river, center, rng, is_new_map)
				if branch.is_empty():
					continue
				var merged: Dictionary = river.merged(branch)
				var plan: Dictionary = {"bridge": {}, "landing": {}}
				if _plan_bridge(main, hub, merged, plan, rng, is_new_map) and _plan_bridge(branch.keys(), hub, merged, plan, rng, is_new_map):
					river.merge(branch)
					return plan
	return none


func _grow_river_branch(hub: Vector2i, heading: int, river: Dictionary, center: Vector2i, rng: RandomNumberGenerator, is_new_map: bool) -> Dictionary:
	var target_len: int = rng.randi_range(RIVER_BRANCH_MIN, RIVER_BRANCH_MAX)
	var branch: Dictionary = {}
	var all: Dictionary = river.duplicate()
	var current: Vector2i = hub
	while branch.size() < target_len:
		var turns: Array[int] = [0]
		if not branch.is_empty():
			turns.assign([0, 0, -1, 1])
		var dir_index: int = posmod(heading + turns[rng.randi_range(0, turns.size() - 1)], 6)
		var next: Vector2i = current + AXIAL_DIRECTIONS[dir_index]
		if all.has(next) or not _can_place_river(next, center, is_new_map) or _count_chain_neighbors(next, all) != 1:
			break
		branch[next] = true
		all[next] = true
		current = next
	return branch if branch.size() >= RIVER_BRANCH_MIN else {}


## cells 가운데 한 칸에 다리를 놓고, 양 끝에 내릴 땅을 남긴다. 갈림목과 그 옆 칸은 되도록 피한다.
func _plan_bridge(cells: Array, hub: Vector2i, river: Dictionary, plan: Dictionary, rng: RandomNumberGenerator, is_new_map: bool) -> bool:
	var first: int = rng.randi_range(0, cells.size() - 1)
	for min_distance: int in [2, 1]:
		for step: int in range(cells.size()):
			var cell: Vector2i = cells[(first + step) % cells.size()]
			if hex_distance(cell, hub) < min_distance:
				continue
			for dir_index: int in _get_bridge_options(_get_chain_mask(cell, river)):
				var ends: Array[Vector2i] = [cell + AXIAL_DIRECTIONS[dir_index], cell + AXIAL_DIRECTIONS[dir_index + 3]]
				if ends.any(func(c: Vector2i) -> bool: return river.has(c) or (has_tile(c) and not is_new_map and not is_passable(c))):
					continue
				plan["bridge"][cell] = true
				for c: Vector2i in ends:
					plan["landing"][c] = true
				return true
	return false


func _get_chain_mask(coord: Vector2i, chain_set: Dictionary) -> int:
	var mask: int = 0
	for i: int in range(AXIAL_DIRECTIONS.size()):
		if chain_set.has(coord + AXIAL_DIRECTIONS[i]):
			mask |= 1 << i
	return mask


## 강 끝에 맞닿는 3~6칸 호수. 강 끝이 아닌 다른 강 칸에는 붙지 않게 해 물길이 엉키지 않는다.
func _plan_lake(region: Vector2i, center: Vector2i, river: Dictionary, blocked: Dictionary, is_new_map: bool) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, region.x, region.y, "lake_plan"])
	if river.is_empty() or rng.randf() >= LAKE_REGION_CHANCE:
		return {}
	var shore: Dictionary = blocked.duplicate()
	var starts: Array[Vector2i] = []
	for c: Vector2i in river:
		for nb: Vector2i in get_neighbors(c):
			if _count_chain_neighbors(c, river) == 1 and _count_chain_neighbors(nb, river) == 1:
				starts.append(nb)
			else:
				shore[nb] = true
	return _grow_cluster(starts, center, shore, rng, is_new_map)


func _plan_city(region: Vector2i, center: Vector2i, blocked: Dictionary, is_new_map: bool) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, region.x, region.y, "city_plan"])
	if region != Vector2i.ZERO and rng.randf() >= CITY_REGION_CHANCE:
		return {}
	var starts: Array[Vector2i] = []
	for _i: int in range(12):
		starts.append(center + Vector2i(rng.randi_range(-RIVER_MARGIN, RIVER_MARGIN), rng.randi_range(-RIVER_MARGIN, RIVER_MARGIN)))
	return _grow_cluster(starts, center, blocked, rng, is_new_map)


## 시작 후보에서 이웃 칸으로 번져 3~6칸 덩어리를 만든다. 자리가 모자라면 빈 Dictionary.
func _grow_cluster(starts: Array[Vector2i], center: Vector2i, blocked: Dictionary, rng: RandomNumberGenerator, is_new_map: bool) -> Dictionary:
	var target: int = rng.randi_range(CLUSTER_MIN_SIZE, CLUSTER_MAX_SIZE)
	for start: Vector2i in starts:
		var cells: Dictionary = {}
		var open: Array[Vector2i] = [start]
		while not open.is_empty() and cells.size() < target:
			var cell: Vector2i = open.pop_at(rng.randi_range(0, open.size() - 1))
			var offset: Vector2i = cell - center
			if cells.has(cell) or blocked.has(cell) or maxi(absi(offset.x), absi(offset.y)) >= PATH_REGION_HALF:
				continue
			if hex_distance(Vector2i.ZERO, cell) < CLUSTER_HOME_DISTANCE or (has_tile(cell) and not is_new_map):
				continue
			cells[cell] = true
			open.append_array(get_neighbors(cell))
		if cells.size() >= CLUSTER_MIN_SIZE:
			return cells
	return {}


func _count_chain_neighbors(coord: Vector2i, chain_set: Dictionary) -> int:
	var count: int = 0
	for nb: Vector2i in get_neighbors(coord):
		if chain_set.has(nb):
			count += 1
	return count


## 방향을 유지하며 조금씩 꺾는 랜덤 워크로 강을 만든다.
## 새 칸은 항상 현재 끝점 1칸에만 맞닿고, 처음 방향에서 180° 넘게 돌지 않아 ㄱ/ㄴ/ㄷ자는 되지만 폐곡선은 생기지 않는다.
func _plan_river(center: Vector2i, rng: RandomNumberGenerator, is_new_map: bool) -> Dictionary:
	var is_home: bool = center == Vector2i.ZERO
	if not is_home and rng.randf() >= RIVER_REGION_CHANCE:
		return {}
	var target_len: int = rng.randi_range(MIN_RIVER_LENGTH + 2, MAX_RIVER_LENGTH)
	var best: Dictionary = {}
	var best_score: int = 0
	for _attempt: int in range(24):
		var start_range: int = 2 if is_home else 3
		var start: Vector2i = center + Vector2i(rng.randi_range(-start_range, start_range), rng.randi_range(-start_range, start_range))
		if not _can_place_river(start, center, is_new_map):
			continue
		var chain: Dictionary = {start: true}
		var main_dir: int = rng.randi_range(0, 5)
		var tail_len: int = target_len / 2 if is_home else 0
		for heading: int in [main_dir, main_dir + 3]: # 시작 칸에서 양쪽으로 뻗는다
			var current: Vector2i = start
			var turn_sum: int = 0
			var limit: int = target_len - tail_len if heading == main_dir else target_len
			while chain.size() < limit:
				var options: Array[int] = []
				for turn: int in [0, 0, 0, -1, -1, 1, 1]:
					var nb: Vector2i = current + AXIAL_DIRECTIONS[posmod(heading + turn_sum + turn, 6)]
					if absi(turn_sum + turn) <= 3 and not chain.has(nb) and _can_place_river(nb, center, is_new_map) and _count_chain_neighbors(nb, chain) == 1:
						options.append(turn)
				if options.is_empty():
					break
				turn_sum += options[rng.randi_range(0, options.size() - 1)]
				current += AXIAL_DIRECTIONS[posmod(heading + turn_sum, 6)]
				chain[current] = true
		var score: int = chain.size()
		if is_home: # 시작 화면(반경 3) 안에 강이 충분히 보이는 쪽을 고른다
			for c: Vector2i in chain:
				score += 3 if hex_distance(Vector2i.ZERO, c) <= 3 else 0
		if chain.size() >= MIN_RIVER_LENGTH and score > best_score:
			best = chain
			best_score = score
		if not is_home and best.size() >= target_len:
			break
	return best


func _can_place_river(coord: Vector2i, center: Vector2i, is_new_map: bool) -> bool:
	var offset: Vector2i = coord - center
	if coord == Vector2i.ZERO or maxi(absi(offset.x), absi(offset.y)) > RIVER_MARGIN:
		return false
	if is_new_map:
		return true
	if has_tile(coord):
		return false
	for nb: Vector2i in get_neighbors(coord):
		if has_tile(nb) and is_river_terrain(get_terrain(nb)):
			return false
	return true


## 주요 시설·시작 지점·이웃 구역 관문을 최소 신장 트리(MST)로 잇고, 각 간선은 최단 비용 경로로 놓는다.
func _plan_roads(region: Vector2i, center: Vector2i, river: Dictionary, is_new_map: bool) -> Dictionary:
	var nodes: Array[Vector2i] = _pick_road_nodes(region, center, river, is_new_map)
	var roads: Dictionary = {}
	if nodes.size() < 2:
		return roads
	var linked: Array[Vector2i] = [nodes[0]]
	var pending: Array[Vector2i] = nodes.slice(1)
	while not pending.is_empty():
		var from: Vector2i = linked[0]
		var to: Vector2i = pending[0]
		for a: Vector2i in linked:
			for b: Vector2i in pending:
				if hex_distance(a, b) < hex_distance(from, to):
					from = a
					to = b
		for c: Vector2i in _find_road_path(from, to, center, river, roads, is_new_map):
			roads[c] = true
		pending.erase(to)
		linked.append(to)
	_clean_road_plan(roads, nodes)
	return roads


func _pick_road_nodes(region: Vector2i, center: Vector2i, river: Dictionary, is_new_map: bool) -> Array[Vector2i]:
	var nodes: Array[Vector2i] = []
	if is_new_map and region == Vector2i.ZERO:
		nodes.append(Vector2i.ZERO)
	var pois: Array[Dictionary] = []
	var frontier: Array[Vector2i] = []
	for dq: int in range(-PATH_REGION_HALF + 1, PATH_REGION_HALF):
		for dr: int in range(-PATH_REGION_HALF + 1, PATH_REGION_HALF):
			var c: Vector2i = center + Vector2i(dq, dr)
			if has_tile(c):
				# 구버전 맵: 미생성 칸과 맞닿은 기존 도로 끝을 이어 붙인다
				if not is_new_map and is_road_tile(c) and get_neighbors(c).any(func(nb: Vector2i) -> bool: return not has_tile(nb)):
					frontier.append(c)
				continue
			if river.has(c):
				continue
			var rng: RandomNumberGenerator = _make_tile_rng(c)
			rng.randf() # 지형 판정 몫
			if _get_base_terrain(c) == TERRAIN_MOUNTAIN:
				continue
			rng.randf() # 이벤트 판정 몫
			var rank: int = [POI_SUPPLY_POST, POI_HOUSE, POI_TENT].find(_pick_poi(rng.randf()))
			if rank >= 0:
				pois.append({"coord": c, "order": rank * 1000 + posmod(hash([map_seed, c.x, c.y]), 1000)})
	if not frontier.is_empty():
		nodes.append(frontier[0])
		if hex_distance(frontier[0], frontier[-1]) >= 3:
			nodes.append(frontier[-1])
	pois.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	var poi_count: int = 0
	for poi: Dictionary in pois:
		var pc: Vector2i = poi["coord"] as Vector2i
		if poi_count < 3 and nodes.all(func(n: Vector2i) -> bool: return hex_distance(n, pc) >= 4):
			nodes.append(pc)
			poi_count += 1
	for side: int in range(4):
		var gate: Vector2i = _get_road_gate(region, side)
		if gate != center and not has_tile(gate):
			nodes.append(gate)
	# 이을 곳이 하나뿐이면 구역 안쪽까지 연장해 1~2칸짜리 조각을 만들지 않는다
	if nodes.size() == 1:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(5, -1), Vector2i(-5, 1), Vector2i(1, 5), Vector2i(-1, -5)]:
			var c: Vector2i = center + offset
			if not has_tile(c) and not river.has(c) and hex_distance(nodes[0], c) >= MIN_ROAD_COMPONENT:
				nodes.append(c)
				break
	return nodes


## 이웃 구역과 맞닿는 도로 관문 (side 0:+q, 1:-q, 2:+r, 3:-r). 경계별 난수라 양쪽 구역이 같은 자리를 고른다. 없으면 구역 중심.
func _get_road_gate(region: Vector2i, side: int) -> Vector2i:
	var center: Vector2i = region * PATH_REGION_SIZE
	var is_q: bool = side < 2
	var is_far_side: bool = side % 2 == 0
	var owner_region: Vector2i = region if is_far_side else region - (Vector2i(1, 0) if is_q else Vector2i(0, 1))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, owner_region.x, owner_region.y, is_q, "road_gate"])
	if rng.randf() >= ROAD_GATE_CHANCE:
		return center
	var along: int = rng.randi_range(-3, 3)
	var across: int = PATH_REGION_HALF if is_far_side else -PATH_REGION_HALF
	return center + (Vector2i(across, along) if is_q else Vector2i(along, across))


## 다익스트라 최소 비용 경로. 강은 건너지 못하고, 기존 도로는 싸게 재사용하며, 나란히 붙는 길은 피한다.
func _find_road_path(from: Vector2i, to: Vector2i, center: Vector2i, river: Dictionary, roads: Dictionary, is_new_map: bool) -> Array[Vector2i]:
	var costs: Dictionary = {from: 0.0}
	var came_from: Dictionary = {}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var current: Vector2i = open[0]
		for c: Vector2i in open:
			if float(costs[c]) < float(costs[current]):
				current = c
		if current == to:
			break
		open.erase(current)
		for nb: Vector2i in get_neighbors(current):
			var offset: Vector2i = nb - center
			if river.has(nb) or (nb != to and maxi(absi(offset.x), absi(offset.y)) >= PATH_REGION_HALF):
				continue
			var is_old_road: bool = roads.has(nb) or (not is_new_map and is_road_tile(nb))
			if has_tile(nb) and not is_new_map and not is_old_road:
				continue
			var step: float = 0.2
			if not is_old_road:
				var terrain: StringName = get_terrain(nb) if has_tile(nb) else _get_base_terrain(nb)
				step = 1.0 if terrain == TERRAIN_PLAIN else (3.5 if terrain == TERRAIN_MOUNTAIN else 1.5)
				for side: Vector2i in get_neighbors(nb):
					if side != current and (roads.has(side) or is_road_tile(side)):
						step += 1.2
			var next_cost: float = float(costs[current]) + step
			if not costs.has(nb) or next_cost < float(costs[nb]):
				costs[nb] = next_cost
				came_from[nb] = current
				if not open.has(nb):
					open.append(nb)
	var path: Array[Vector2i] = []
	if not costs.has(to):
		return path
	var cursor: Vector2i = to
	while cursor != from:
		path.append(cursor)
		cursor = came_from[cursor] as Vector2i
	path.append(from)
	return path


## 지름길이 있는 삼각형 모서리와 목적지 없는 끝단을 지우고, 이어지지 못한 1~2칸 조각을 정리한다.
func _clean_road_plan(roads: Dictionary, nodes: Array[Vector2i]) -> void:
	var is_changed: bool = true
	while is_changed:
		is_changed = false
		for c: Vector2i in roads.keys():
			if nodes.has(c) or has_tile(c) and is_road_tile(c):
				continue
			var links: Array[Vector2i] = _get_road_links(c, roads)
			if links.size() <= 1 or (links.size() == 2 and hex_distance(links[0], links[1]) == 1):
				roads.erase(c)
				is_changed = true
	var checked: Dictionary = {}
	for start: Vector2i in roads.keys():
		if checked.has(start):
			continue
		var group: Array[Vector2i] = [start]
		checked[start] = true
		var head: int = 0
		while head < group.size():
			for nb: Vector2i in _get_road_links(group[head], roads):
				if not checked.has(nb):
					checked[nb] = true
					group.append(nb)
			head += 1
		if group.size() < MIN_ROAD_COMPONENT:
			for c: Vector2i in group:
				roads.erase(c)


func _get_road_links(coord: Vector2i, roads: Dictionary) -> Array[Vector2i]:
	var links: Array[Vector2i] = []
	for nb: Vector2i in get_neighbors(coord):
		if roads.has(nb) or is_road_tile(nb):
			links.append(nb)
	return links


func _export_path_plans() -> Dictionary:
	var payload: Dictionary = {}
	for region: Vector2i in _path_plans:
		var entry: Dictionary = {}
		for kind: String in PATH_PLAN_KINDS:
			var list: Array = []
			for c: Vector2i in (_path_plans[region] as Dictionary)[kind] as Dictionary:
				list.append([c.x, c.y])
			entry[kind] = list
		payload["%d,%d" % [region.x, region.y]] = entry
	return payload


func _import_path_plans(raw: Variant) -> void:
	_path_plans.clear()
	if not (raw is Dictionary):
		return
	for key: Variant in raw as Dictionary:
		var parts: PackedStringArray = str(key).split(",")
		var entry_v: Variant = (raw as Dictionary)[key]
		if parts.size() != 2 or not (entry_v is Dictionary):
			continue
		var plan: Dictionary = {"river": {}, "road": {}, "lake": {}, "city": {}, "bridge": {}, "landing": {}}
		for kind: String in PATH_PLAN_KINDS: # 구버전 세이브의 구역에는 호수·도시·다리가 없다
			var list_v: Variant = (entry_v as Dictionary).get(kind, [])
			if list_v is Array:
				for pair: Variant in list_v as Array:
					if pair is Array and (pair as Array).size() >= 2:
						(plan[kind] as Dictionary)[Vector2i(int(pair[0]), int(pair[1]))] = true
		_path_plans[Vector2i(int(parts[0]), int(parts[1]))] = plan


## GDD v0.3.6: 데모 맵에 좀비·약탈꾼 순찰 개체를 배치해 예상 이동경로 화살표를 즉시 확인할 수 있게 한다.
func _seed_demo_patrol_entities(effective_radius: int, rng: RandomNumberGenerator) -> void:
	if effective_radius < 2:
		return
	var dist2_tiles: Array[Vector2i] = []
	var dist3_tiles: Array[Vector2i] = []
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var c: Vector2i = key as Vector2i
		if c == Vector2i.ZERO or c == Vector2i(1, 0) or not is_passable(c):
			continue
		var d: int = hex_distance(Vector2i.ZERO, c)
		if d == 2:
			dist2_tiles.append(c)
		elif d >= 3:
			dist3_tiles.append(c)
	if not dist2_tiles.is_empty():
		var z_coord: Vector2i = dist2_tiles[rng.randi_range(0, dist2_tiles.size() - 1)]
		var z_spec: Dictionary = _fit_spawn_spec(z_coord, {"type": &"zombie", "label": "좀비", "threat": "보통"})
		set_tile_entity(z_coord, z_spec["type"], z_spec["label"], z_spec["threat"])
	if not dist3_tiles.is_empty():
		var r_coord: Vector2i = dist3_tiles[rng.randi_range(0, dist3_tiles.size() - 1)]
		set_tile_entity(r_coord, &"raider", "약탈꾼", "위험")


## 시야 경계 도달/이동 시 center 주변 반경(기본 vision_radius + 1)의 미생성 타일을 동적으로 확장한다.
func expand_around(center: Vector2i, expand_radius: int = -1) -> int:
	var effective_radius: int = (vision_radius + 1) if expand_radius < 0 else maxi(1, expand_radius)
	var created_count: int = 0
	for dq: int in range(-effective_radius, effective_radius + 1):
		var r_min: int = maxi(-effective_radius, -dq - effective_radius)
		var r_max: int = mini(effective_radius, -dq + effective_radius)
		for dr: int in range(r_min, r_max + 1):
			var coord: Vector2i = Vector2i(center.x + dq, center.y + dr)
			if not _tiles.has(coord):
				_generate_tile_at(coord)
				created_count += 1
				_try_seed_wanderer(coord)
	if created_count > 0:
		grid_changed.emit()
	return created_count


## 새로 생긴 칸에 배회하는 적을 놓는다. 좌표마다 정해진 난수를 써서 다시 불러와도 결과가 같다.
func _try_seed_wanderer(coord: Vector2i) -> void:
	var day: int = _get_current_day()
	var is_city: bool = get_terrain(coord) == TERRAIN_CITY
	if (day < WANDER_SPAWN_FIRST_DAY and not is_city) or not is_passable(coord) or hex_distance(player_coord, coord) < 2 or not get_poi_type(coord).is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "wander"])
	var chance: float = CITY_ENEMY_CHANCE if is_city else _get_balance("wander_spawn_pct", WANDER_SPAWN_CHANCE * 100.0) / 100.0
	if rng.randf() >= chance * _get_enemy_density_mult():
		return
	if get_hostile_count() >= get_current_enemy_cap(day):
		return
	var pool: Array[Dictionary] = _get_enemy_pool(day)
	var spec: Dictionary = _fit_spawn_spec(coord, pool[rng.randi_range(0, pool.size() - 1)])
	set_tile_entity(coord, spec["type"], str(spec["label"]), str(spec["threat"]))


func _make_tile_rng(coord: Vector2i) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi((map_seed * 73856093) ^ (coord.x * 19349663) ^ (coord.y * 83492791)) + 1
	return rng


## 강·도로·도시를 덮기 전의 바탕 지형. 뭉친 맵은 덩어리마다 한 번만 뽑으므로 지형 비율은 그대로다.
func _get_base_terrain(coord: Vector2i) -> StringName:
	if not is_terrain_clustered:
		return _pick_base_terrain(_make_tile_rng(coord).randf())
	var patch: Vector2i = _get_terrain_patch(coord)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, patch.x, patch.y, "terrain_patch"])
	return _pick_base_terrain(rng.randf())


## 좌표가 속한 지형 덩어리의 중심 칸. 구획마다 중심을 하나씩 흩어 놓고 가장 가까운 중심에 붙여 평균 4칸짜리 덩어리를 만든다.
func _get_terrain_patch(coord: Vector2i) -> Vector2i:
	var block: Vector2i = Vector2i(floori(float(coord.x) / TERRAIN_PATCH_SPACING), floori(float(coord.y) / TERRAIN_PATCH_SPACING))
	var best: Vector2i = coord
	var best_score: float = INF
	for dq: int in range(-1, 2):
		for dr: int in range(-1, 2):
			var near: Vector2i = block + Vector2i(dq, dr)
			var roll: int = hash([map_seed, near.x, near.y, "patch_center"])
			var patch: Vector2i = near * TERRAIN_PATCH_SPACING + Vector2i(roll % TERRAIN_PATCH_SPACING, (roll >> 8) % TERRAIN_PATCH_SPACING)
			var score: float = float(hex_distance(coord, patch)) + float((roll >> 16) % 1000) / 1001.0 # 거리가 같으면 구획별 순서로 고른다
			if score < best_score:
				best_score = score
				best = patch
	return best


static func _pick_base_terrain(roll: float) -> StringName:
	if roll < 0.46:
		return TERRAIN_PLAIN
	if roll < 0.72:
		return TERRAIN_FOREST
	return TERRAIN_HILL if roll < 0.88 else TERRAIN_MOUNTAIN


static func _pick_poi(roll: float) -> StringName:
	if roll < 0.032:
		return POI_HOUSE
	if roll < 0.056:
		return POI_TENT
	return POI_SUPPLY_POST if roll < 0.072 else POI_NONE


func _generate_tile_at(coord: Vector2i) -> void:
	if _tiles.has(coord):
		return
	if coord == Vector2i.ZERO:
		set_tile(coord, TERRAIN_PLAIN, VisibilityState.UNEXPLORED)
		return

	var plan: Dictionary = _get_path_plan(_get_path_region(coord))
	if (plan["river"] as Dictionary).has(coord):
		set_tile(coord, TERRAIN_RIVER, VisibilityState.UNEXPLORED)
		set_tile_bridge(coord, (plan["bridge"] as Dictionary).has(coord))
		return
	if (plan["lake"] as Dictionary).has(coord):
		set_tile(coord, TERRAIN_LAKE, VisibilityState.UNEXPLORED)
		return
	var is_road: bool = (plan["road"] as Dictionary).has(coord)
	var rng: RandomNumberGenerator = _make_tile_rng(coord)
	rng.randf() # 지형 판정 몫
	var terrain: StringName = _get_base_terrain(coord)
	if (plan["city"] as Dictionary).has(coord):
		terrain = TERRAIN_CITY
	elif (plan["landing"] as Dictionary).has(coord):
		terrain = TERRAIN_PLAIN # 다리 끝은 늘 걸어 나올 수 있는 땅이어야 한다
	set_tile(coord, TERRAIN_PLAIN if is_road else terrain, VisibilityState.UNEXPLORED)
	if is_road:
		set_tile_road(coord, true)
	if is_passable(coord):
		var event_bonus: float = float(ForagingSystem.get_day_scaling(_get_current_day()).get("event_chance_bonus", 0.0))
		if rng.randf() < _get_balance("tile_event_pct", TILE_EVENT_PCT) / 100.0 + event_bonus * TILE_EVENT_BONUS_SHARE:
			set_tile_event_hint(coord, true)
		var poi: StringName = _pick_poi(rng.randf())
		if poi != POI_NONE:
			set_tile_poi(coord, poi)
		elif not is_road:
			_try_place_landmark(coord, terrain)
	_apply_terrain_variant(coord)
	_fit_sites_to_terrain(coord)
	SpecialTiles.try_place(self, coord)
	_try_place_golden_chest(coord)


## 아주 드물게 황금 상자를 놓는다. 별도 난수라 다른 배치는 바뀌지 않는다. 시설, 이벤트, 특수 타일이 있는 칸은 비켜 간다.
func _try_place_golden_chest(coord: Vector2i) -> void:
	if coord == Vector2i.ZERO or not is_passable(coord) or is_bridge_tile(coord) or has_event_hint(coord) or get_poi_type(coord) != POI_NONE:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "golden_chest"])
	if rng.randf() * 100.0 < _get_balance("golden_chest_pct", GOLDEN_CHEST_PCT):
		set_tile_event(coord, GOLDEN_CHEST)


## 지형이 정해진 뒤, 어울리지 않는 시설과 이벤트를 바꾸거나 치운다. 위치 난수를 따로 써서 다른 칸의 배치는 바뀌지 않는다.
func _fit_sites_to_terrain(coord: Vector2i) -> void:
	var terrain: StringName = get_terrain(coord)
	var poi: StringName = get_poi_type(coord)
	if POI_TERRAINS.has(poi) and not (POI_TERRAINS[poi] as Array).has(terrain):
		var substitute: StringName = POI_SUBSTITUTES.get(poi, POI_NONE)
		set_tile_poi(coord, substitute if substitute != POI_NONE and (POI_TERRAINS[substitute] as Array).has(terrain) else POI_NONE)
	var event_id: StringName = get_active_event_id(coord)
	if not event_id.is_empty() and not ForagingSystem.is_event_fit_for_terrain(event_id, terrain):
		set_tile_event(coord, _pick_tile_event_id(coord))


## 풍차(평지)와 동굴(언덕이거나 산에 붙은 칸)을 드물게 놓는다. 별도 난수라 기존 배치는 바뀌지 않는다.
func _try_place_landmark(coord: Vector2i, terrain: StringName) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "landmark"])
	var roll: float = rng.randf()
	var is_rocky: bool = terrain == TERRAIN_HILL or terrain != TERRAIN_CITY and get_neighbors(coord).any(func(nb: Vector2i) -> bool: return (get_terrain(nb) if has_tile(nb) else _get_base_terrain(nb)) == TERRAIN_MOUNTAIN)
	if is_rocky and roll < CAVE_CHANCE:
		set_tile_poi(coord, POI_CAVE)
	elif terrain == TERRAIN_PLAIN and roll >= 1.0 - WINDMILL_CHANCE:
		set_tile_poi(coord, POI_WINDMILL)


## 직선으로 min_steps칸 이상 떨어져 있고 걸어서 max_steps칸 안에 닿는 빈 칸 하나를 고르고 지도에 드러낸다. 같은 맵·출발점이면 결과가 같다. 없으면 null.
func find_walkable_target(from: Vector2i, min_steps: int, max_steps: int, salt: String, should_reveal: bool = true) -> Variant:
	if dynamic_expansion_enabled:
		expand_around(from, max_steps)
	var steps: Dictionary = {from: 0}
	var queue: Array[Vector2i] = [from]
	var candidates: Array[Vector2i] = []
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		if hex_distance(from, current) >= min_steps and get_poi_type(current).is_empty() and get_active_event_id(current).is_empty():
			candidates.append(current)
		if int(steps[current]) >= max_steps:
			continue
		for nb: Vector2i in get_neighbors(current):
			if has_tile(nb) and is_passable(nb) and not steps.has(nb):
				steps[nb] = int(steps[current]) + 1
				queue.append(nb)
	if candidates.is_empty():
		return null
	var target: Vector2i = candidates[posmod(hash([map_seed, from.x, from.y, salt]), candidates.size())]
	if should_reveal:
		mark_explored(target)
	return target


## 가 보지 않은 칸을 지도에 드러낸다.
func mark_explored(coord: Vector2i) -> void:
	if get_visibility(coord) == VisibilityState.UNEXPLORED:
		(_tiles[coord] as Dictionary)["visibility"] = VisibilityState.EXPLORED
	visibility_changed.emit()


## 주변 radius칸을 한 번 훑어보게 한다. 다음에 시야가 갱신되면 '탐험함'으로 남는다. 새로 드러난 칸 수를 돌려준다.
func reveal_area(center: Vector2i, radius: int) -> int:
	if dynamic_expansion_enabled:
		expand_around(center, radius)
	var revealed: int = 0
	for dq: int in range(-radius, radius + 1):
		var dr_min: int = maxi(-radius, -dq - radius)
		var dr_max: int = mini(radius, -dq + radius)
		for dr: int in range(dr_min, dr_max + 1):
			var coord := Vector2i(center.x + dq, center.y + dr)
			if not _tiles.has(coord):
				continue
			var tile: Dictionary = _tiles[coord] as Dictionary
			if int(tile.get("visibility", VisibilityState.UNEXPLORED)) == VisibilityState.UNEXPLORED:
				revealed += 1
			tile["visibility"] = VisibilityState.VISIBLE
			_visible_coords[coord] = true
	SightingSystem.refresh(self)
	_discover_specials(get_game_state())
	visibility_changed.emit()
	return revealed


func export_tile_progress() -> Dictionary:
	var tiles_payload: Dictionary = {}
	for key: Variant in _tiles.keys():
		if not (key is Vector2i):
			continue
		var coord: Vector2i = key as Vector2i
		var tile: Dictionary = _tiles[coord] as Dictionary
		var coord_key: String = "%d,%d" % [coord.x, coord.y]
		var ent_export: Dictionary = get_tile_entity(coord)
		if ent_export.has("planned_path") and ent_export["planned_path"] is Array:
			var serialized_path: Array = []
			for pt_v: Variant in (ent_export["planned_path"] as Array):
				if pt_v is Vector2i:
					var pv: Vector2i = pt_v as Vector2i
					serialized_path.append([pv.x, pv.y])
			ent_export["planned_path"] = serialized_path
		if ent_export.get("last_seen_coord", null) is Vector2i:
			ent_export["last_seen_coord"] = [ent_export["last_seen_coord"].x, ent_export["last_seen_coord"].y]
		tiles_payload[coord_key] = {
			"terrain": String(tile.get("terrain", TERRAIN_PLAIN)),
			"visibility": int(tile.get("visibility", VisibilityState.UNEXPLORED)),
			"visit_count": get_visit_count(coord),
			"poi_type": String(tile.get("poi_type", POI_NONE)),
			"drop_count": int(tile.get("drop_count", -1)),
			"depleted": bool(tile.get("depleted", false)),
			"has_event_hint": has_event_hint(coord),
			"event_id": String(tile.get("event_id", &"")),
			"event_consumed": bool(tile.get("event_consumed", false)),
			"event_threat": String(tile.get("event_threat", &"")),
			"has_road": bool(tile.get("has_road", false)),
			"has_bridge": bool(tile.get("has_bridge", false)),
			"has_campfire": bool(tile.get("has_campfire", false)),
			"trap": int(tile.get("trap", 0)),
			"scouted": bool(tile.get("scouted", false)),
			"entity": ent_export,
		}
		(tiles_payload[coord_key] as Dictionary).merge(SpecialTiles.export_tile(tile))
	return {
		"map_seed": map_seed,
		"player_coord": [player_coord.x, player_coord.y],
		"road_bonus_ready": road_bonus_ready,
		"smoke": [smoke["coord"].x, smoke["coord"].y, smoke["day"]] if not smoke.is_empty() else [],
		"path_plans": _export_path_plans(),
		"terrain_clustered": is_terrain_clustered,
		"animal_trail": HuntingSystem.export_trail(self),
		"next_trail_day": next_trail_day,
		"nests": NestSystem.export_nests(self),
		"traders": TradeSystem.export_traders(self),
		"sightings": SightingSystem.export_sightings(self),
		"compass_pins": _export_compass_pins(),
		"forest_scout_coord": [forest_scout_coord.x, forest_scout_coord.y] if forest_scout_coord is Vector2i else [],
		"tiles": tiles_payload,
	}


## 구버전 세이브(event_id 없음)는 has_event_hint만 있으므로 시드로 이벤트를 배정한다.
## 단, 이미 밟은 타일은 이벤트 기회가 지난 것으로 보고 마커를 지운다.
func _import_tile_event(coord: Vector2i, t_dict: Dictionary) -> void:
	var has_hint: bool = bool(t_dict.get("has_event_hint", false))
	if t_dict.has("event_id"):
		var saved_id: StringName = StringName(str(t_dict.get("event_id", "")))
		if saved_id.is_empty():
			return
		if set_tile_event(coord, saved_id, StringName(str(t_dict.get("event_threat", ""))), bool(t_dict.get("event_consumed", false))):
			return
	elif get_visit_count(coord) > 0:
		return
	if has_hint:
		set_tile_event_hint(coord, true)


func import_tile_progress(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	noise_alert.clear()
	if data.has("map_seed"):
		map_seed = int(data.get("map_seed", map_seed))
	is_terrain_clustered = bool(data.get("terrain_clustered", false)) # 구버전 세이브의 새 칸은 예전 방식대로 이어 만든다
	_import_path_plans(data.get("path_plans", null)) # 구버전 세이브는 비워 두고, 기존 타일을 건드리지 않게 새로 계획한다
	var tiles_variant: Variant = data.get("tiles", null)
	var saved_player: Variant = data.get("player_coord", null)
	if tiles_variant is Dictionary and saved_player is Array and (saved_player as Array).size() >= 2 and (tiles_variant as Dictionary).has("%d,%d" % [int(saved_player[0]), int(saved_player[1])]):
		# 불러오기 직전 맵의 타일이 섞이면 강·도로가 어긋나므로 온전한 세이브는 비우고 채운다
		_tiles.clear()
		_visible_coords.clear()
		_visit_counts.clear()
	if tiles_variant is Dictionary:
		for raw_key: Variant in (tiles_variant as Dictionary).keys():
			var parts: PackedStringArray = str(raw_key).split(",")
			if parts.size() != 2:
				continue
			var coord: Vector2i = Vector2i(int(parts[0]), int(parts[1]))
			var raw_tile: Variant = (tiles_variant as Dictionary)[raw_key]
			if not (raw_tile is Dictionary):
				continue
			var t_dict: Dictionary = raw_tile as Dictionary
			var terrain: StringName = StringName(str(t_dict.get("terrain", "plain")))
			if terrain == &"cliff":
				terrain = TERRAIN_WASTELAND # 절벽은 황무지로 바뀌었다. 예전 저장도 새 지형으로 이어 간다
			if not TERRAIN_TABLE.has(terrain):
				terrain = TERRAIN_PLAIN
			var vis_int: int = clampi(int(t_dict.get("visibility", VisibilityState.UNEXPLORED)), 0, 2)
			set_tile(coord, terrain, vis_int as VisibilityState)
			set_visit_count(coord, int(t_dict.get("visit_count", 0)))
			var poi_name: StringName = StringName(str(t_dict.get("poi_type", "")))
			var drop_val: int = int(t_dict.get("drop_count", -1))
			var poi_def: Dictionary = get_poi_definition(poi_name)
			if not poi_def.is_empty():
				set_tile_poi(coord, poi_name, maxi(0, drop_val) if int(poi_def["default_drops"]) >= 0 else -1)
				SpecialTiles.import_tile(_tiles[coord], t_dict)
			if bool(t_dict.get("depleted", false)):
				(_tiles[coord] as Dictionary)["depleted"] = true
				if poi_name != POI_NONE:
					(_tiles[coord] as Dictionary)["drop_count"] = 0
			_import_tile_event(coord, t_dict)
			if bool(t_dict.get("has_road", false)):
				set_tile_road(coord, true)
			if bool(t_dict.get("has_bridge", false)):
				set_tile_bridge(coord, true)
			if vis_int == VisibilityState.UNEXPLORED: # 이미 본 칸은 그대로 두고, 아직 못 본 칸만 새 배치 규칙에 맞춘다
				_fit_sites_to_terrain(coord)
			if bool(t_dict.get("has_campfire", false)):
				set_tile_campfire(coord, true)
			(_tiles[coord] as Dictionary)["trap"] = maxi(0, int(t_dict.get("trap", 0))) # 구버전 세이브에는 없다
			(_tiles[coord] as Dictionary)["scouted"] = bool(t_dict.get("scouted", false)) # 구버전 세이브에는 없다
			var ent_v: Variant = t_dict.get("entity", null)
			if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
				var ed: Dictionary = ent_v as Dictionary
				var raw_path: Array = ed.get("planned_path", []) as Array if ed.get("planned_path", null) is Array else []
				set_tile_entity(
					coord,
					StringName(str(ed.get("type", ""))),
					str(ed.get("label", "")),
					str(ed.get("threat", "")),
					raw_path
				)
				var saved_members: Array[Dictionary] = []
				for raw_member: Variant in [ed] + (ed.get("members", []) as Array if ed.get("members", null) is Array else []):
					if raw_member is Dictionary and is_hostile_entity_type(StringName(str(raw_member.get("type", "")))):
						var member: Dictionary = {"type": str(raw_member["type"]), "label": str(raw_member.get("label", "")), "threat": str(raw_member.get("threat", ""))}
						for number_key: String in ["hp_damage", "stuck_turns"]:
							if raw_member.has(number_key):
								member[number_key] = maxi(0, int(raw_member[number_key]))
						for flag_key: String in ["hunting", "horde"]:
							if bool(raw_member.get(flag_key, false)):
								member[flag_key] = true
						saved_members.append(member)
				if not saved_members.is_empty():
					set_tile_entity_members(coord, saved_members)
				if bool(ed.get("fresh", false)):
					((_tiles[coord] as Dictionary)["entity"] as Dictionary)["fresh"] = true
				if ed.has("seen_id") and not get_hostile_entity_at(coord).is_empty():
					((_tiles[coord] as Dictionary)["entity"] as Dictionary)["seen_id"] = int(ed["seen_id"])
				var raw_seen: Variant = ed.get("last_seen_coord", null)
				if raw_seen is Array and (raw_seen as Array).size() >= 2:
					((_tiles[coord] as Dictionary)["entity"] as Dictionary)["last_seen_coord"] = Vector2i(int(raw_seen[0]), int(raw_seen[1]))
					if bool(ed.get("horde_led", false)):
						((_tiles[coord] as Dictionary)["entity"] as Dictionary)["horde_led"] = true

	var p_variant: Variant = data.get("player_coord", null)
	if p_variant is Array and (p_variant as Array).size() >= 2:
		var loaded_coord: Vector2i = Vector2i(int((p_variant as Array)[0]), int((p_variant as Array)[1]))
		if has_tile(loaded_coord):
			player_coord = loaded_coord
	road_bonus_ready = bool(data.get("road_bonus_ready", false)) # 구버전 세이브는 보너스 없음
	var raw_smoke: Variant = data.get("smoke", null)
	smoke = {"coord": Vector2i(int(raw_smoke[0]), int(raw_smoke[1])), "day": int(raw_smoke[2])} if raw_smoke is Array and (raw_smoke as Array).size() >= 3 else {}
	HuntingSystem.import_trail(self, data.get("animal_trail", null))
	next_trail_day = int(data.get("next_trail_day", 0))
	NestSystem.import_nests(self, data.get("nests", null))
	TradeSystem.import_traders(self, data.get("traders", null))
	for coord: Vector2i in _tiles: # 구버전 세이브에는 떠난 칸에도 불이 남아 있다
		_put_out_left_campfire(coord)
	SightingSystem.import_sightings(self, data.get("sightings", null))
	_import_compass_pins(data.get("compass_pins", null))
	var raw_fs: Variant = data.get("forest_scout_coord", null)
	forest_scout_coord = Vector2i(int((raw_fs as Array)[0]), int((raw_fs as Array)[1])) if raw_fs is Array and (raw_fs as Array).size() >= 2 else null
	if forest_scout_coord != null and forest_scout_coord != player_coord:
		forest_scout_coord = null
	update_visibility()
	grid_changed.emit()
	return true


func _export_compass_pins() -> Array:
	var out: Array = []
	for p: Dictionary in compass_pins:
		var pc: Variant = p.get("coord", null)
		if not (pc is Vector2i):
			continue
		var c: Vector2i = pc as Vector2i
		out.append({
			"coord": [c.x, c.y],
			"kind": String(p.get("kind", &"")),
			"label": str(p.get("label", "")),
			"direction": str(p.get("direction", "")),
			"distance": int(p.get("distance", 0)),
			"dir_index": int(p.get("dir_index", 0)),
		})
	return out


func _import_compass_pins(raw: Variant) -> void:
	compass_pins.clear()
	forest_scout_coord = null
	if not (raw is Array):
		return
	for entry: Variant in (raw as Array):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var rc: Variant = d.get("coord", null)
		if not (rc is Array) or (rc as Array).size() < 2:
			continue
		compass_pins.append({
			"coord": Vector2i(int((rc as Array)[0]), int((rc as Array)[1])),
			"kind": StringName(str(d.get("kind", ""))),
			"label": str(d.get("label", "")),
			"direction": str(d.get("direction", "")),
			"distance": int(d.get("distance", 0)),
			"dir_index": posmod(int(d.get("dir_index", 0)), AXIAL_DIRECTIONS.size()),
		})
	while compass_pins.size() > SCOUT_PIN_LIMIT:
		compass_pins.remove_at(0)


# ==============================================================================
# 시야(Fog of War: unexplored / explored / visible) 및 시선 판정
# ==============================================================================
func has_line_of_sight(from_coord: Vector2i, to_coord: Vector2i) -> bool:
	if from_coord == to_coord:
		return true
	# 경계선 대칭 오프셋 두 경로 중 하나라도 시야가 열려 있으면 보이는 것으로 판정한다.
	return _is_line_clear(from_coord, to_coord, 1.0) or _is_line_clear(from_coord, to_coord, -1.0)


func _is_line_clear(from_coord: Vector2i, to_coord: Vector2i, epsilon_sign: float) -> bool:
	var line: Array[Vector2i] = hex_line(from_coord, to_coord, epsilon_sign)
	for i: int in range(1, line.size() - 1):
		if blocks_vision(line[i]):
			return false
	return true


func update_visibility(radius: int = -1) -> void:
	update_visibility_from(player_coord, radius)


func update_visibility_from(origin: Vector2i, radius: int = -1) -> void:
	var effective_radius: int = get_effective_vision_radius(origin, radius)
	var seen_enemies: Array[Vector2i] = SightingSystem.get_visible_enemy_coords(self)

	# 기존 visible 타일만 explored(Fog 유지)로 전환한다 (O(이전 시야 칸 수)).
	for prev_coord: Vector2i in _visible_coords.keys():
		if _tiles.has(prev_coord):
			var prev_tile: Dictionary = _tiles[prev_coord] as Dictionary
			if int(prev_tile.get("visibility", VisibilityState.UNEXPLORED)) == VisibilityState.VISIBLE:
				prev_tile["visibility"] = VisibilityState.EXPLORED
	_visible_coords.clear()

	# 현재 시야 반경 내 시선이 통하는 타일만 axial 범위로 순회해 visible로 갱신한다 (O(R^2)).
	for dq: int in range(-effective_radius, effective_radius + 1):
		var dr_min: int = maxi(-effective_radius, -dq - effective_radius)
		var dr_max: int = mini(effective_radius, -dq + effective_radius)
		for dr: int in range(dr_min, dr_max + 1):
			var coord := Vector2i(origin.x + dq, origin.y + dr)
			if not _tiles.has(coord):
				continue
			if has_line_of_sight(origin, coord):
				var visible_tile: Dictionary = _tiles[coord] as Dictionary
				visible_tile["visibility"] = VisibilityState.VISIBLE
				_visible_coords[coord] = true

	for coord: Vector2i in seen_enemies:
		if get_visibility(coord) != VisibilityState.VISIBLE:
			SightingSystem.remember(self, coord)
	SightingSystem.refresh(self)
	visibility_changed.emit()


# ==============================================================================
# 이동 규칙 (인벤토리 40장 제한 확인 -> AP 소모 -> 이동 및 시그널 발행)
# ==============================================================================
func set_player_coord(coord: Vector2i, refresh_visibility: bool = true) -> bool:
	if not has_tile(coord):
		return false
	if coord != player_coord:
		road_bonus_ready = false
	var left_coord: Vector2i = player_coord
	player_coord = coord
	_put_out_left_campfire(left_coord)
	increment_visit_count(player_coord)
	if refresh_visibility:
		update_visibility()
	return true


func get_move_block_reason(target_coord: Vector2i, game_state_override: Node = null) -> StringName:
	if target_coord == player_coord:
		return &"same_tile"
	if not has_tile(target_coord):
		return &"out_of_bounds"
	if hex_distance(player_coord, target_coord) != 1:
		return &"not_adjacent"
	var state: Node = _resolve_game_state(game_state_override)
	var crossing: Dictionary = get_river_crossing(target_coord, state)
	if not is_passable(target_coord) and not bool(crossing.get("has_route", false)):
		return &"impassable"

	if state == null:
		return &"missing_game_state"
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		return &"player_dead"
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		return &"already_victory"
	if not state.has_method("can_move_with_inventory") or not state.has_method("consume_ap"):
		return &"invalid_game_state"
	if not bool(state.call("can_move_with_inventory")):
		return &"inventory_over_limit"

	var cost: int = int(crossing["cost"]) if not crossing.is_empty() else get_move_cost(target_coord)
	if cost < 0:
		return &"impassable"
	if state.has_method("can_consume_ap") and not bool(state.call("can_consume_ap", cost)):
		return &"insufficient_ap"

	return &""


func can_move_to(target_coord: Vector2i, game_state_override: Node = null) -> bool:
	return get_move_block_reason(target_coord, game_state_override) == &""


func get_movable_neighbors(game_state_override: Node = null) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for neighbor: Vector2i in get_neighbors(player_coord):
		if can_move_to(neighbor, game_state_override):
			result.append(neighbor)
	return result


## wanted_landing: 강을 건널 때 내리고 싶은 건너편 칸. 그 강 칸에서 내릴 수 없는 곳이면 무시한다.
func try_move_to(target_coord: Vector2i, game_state_override: Node = null, wanted_landing: Vector2i = NO_LANDING) -> bool:
	if target_coord == player_coord:
		move_rejected.emit(target_coord, &"same_tile")
		return false
	if not has_tile(target_coord):
		move_rejected.emit(target_coord, &"out_of_bounds")
		return false
	if hex_distance(player_coord, target_coord) != 1:
		move_rejected.emit(target_coord, &"not_adjacent")
		return false
	var state: Node = _resolve_game_state(game_state_override)
	var crossing: Dictionary = get_river_crossing(target_coord, state, wanted_landing)
	if not is_passable(target_coord) and not bool(crossing.get("has_route", false)):
		move_rejected.emit(target_coord, &"impassable")
		return false

	if state == null:
		push_warning("HexGrid.try_move_to: GameState를 찾을 수 없어 이동을 중단합니다.")
		move_rejected.emit(target_coord, &"missing_game_state")
		return false
	if state.has_method("is_alive") and not bool(state.call("is_alive")):
		move_rejected.emit(target_coord, &"player_dead")
		return false
	if state.has_method("is_victory") and bool(state.call("is_victory")):
		move_rejected.emit(target_coord, &"already_victory")
		return false
	if not state.has_method("can_move_with_inventory") or not state.has_method("consume_ap"):
		push_warning("HexGrid.try_move_to: GameState에 필수 이동 메서드가 없습니다.")
		move_rejected.emit(target_coord, &"invalid_game_state")
		return false

	if not bool(state.call("can_move_with_inventory")):
		move_rejected.emit(target_coord, &"inventory_over_limit")
		return false

	var cost: int = int(crossing["cost"]) if not crossing.is_empty() else get_move_cost(target_coord)
	if cost < 0:
		move_rejected.emit(target_coord, &"impassable")
		return false
	state.set("by_fire", false) # 불 곁을 떠나는 걸음은 춥다
	if not bool(state.call("consume_ap", cost)):
		_sync_fire_state(state)
		move_rejected.emit(target_coord, &"insufficient_ap")
		return false
	if cost > 0 and state.has_method("refund_light_move"):
		state.call("refund_light_move")

	last_river_crossing = {}
	var arrival: Vector2i = target_coord
	if not crossing.is_empty():
		arrival = crossing["landing"]
		last_river_crossing = {"river": target_coord, "item_id": crossing["item_id"]}
		_use_up_river_tool(crossing, state)
	last_move_used_road_bonus = cost == 0
	road_bonus_ready = cost > 0 and is_road_step(player_coord, arrival)
	record_witnesses(player_coord, arrival)
	last_player_coord = player_coord
	player_coord = arrival
	last_move_left_fire = _put_out_left_campfire(last_player_coord)
	increment_visit_count(player_coord)
	if dynamic_expansion_enabled:
		expand_around(player_coord, maxi(vision_radius, get_effective_vision_radius()) + 1)
	update_visibility()
	_discover_specials(state)
	last_scout_count = reveal_area(player_coord, WINDMILL_SCOUT_RADIUS) if get_poi_type(player_coord) == POI_WINDMILL else 0
	last_special_visit = SpecialTiles.enter_tile(self, state, _get_current_day())
	sync_shelter_state(state)
	last_ruins_ambush = _try_ruins_ambush(player_coord)
	_mark_hunters()
	if last_ruins_ambush:
		_discover("ruins_ambush")
	last_track_step = HuntingSystem.enter_tile(self, player_coord, _get_current_day(), _get_balance("track_pct", HuntingSystem.TRACK_CHANCE * 100.0) / 100.0)
	if last_track_step == &"found":
		_discover("tracks")
	if not crossing.is_empty():
		_discover("cross:%s" % (TERRAIN_RIVER if is_river_terrain(get_terrain(target_coord)) else get_terrain(target_coord)))
	_discover_surroundings()
	player_moved.emit(player_coord)
	return true


## 처음 들어간 폐허에 숨어 있던 좀비를 플레이어 칸에 꺼내 놓는다. 이벤트가 있는 칸은 이벤트가 우선이다.
## 시드와 좌표로 정해져 저장·로드로 다시 굴려도 결과가 같다.
func _try_ruins_ambush(coord: Vector2i) -> bool:
	if get_terrain(coord) != TERRAIN_RUINS or get_visit_count(coord) != 1 or _get_current_day() < RUINS_AMBUSH_FIRST_DAY:
		return false
	if not get_tile_entity(coord).is_empty() or not get_active_event_id(coord).is_empty() or not get_poi_type(coord).is_empty():
		return false
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([map_seed, coord.x, coord.y, "ruins_ambush"])
	return rng.randf() < RUINS_AMBUSH_CHANCE and set_tile_entity(coord, &"zombie", "좀비", "낮음")


# ==============================================================================
# 도하: 옆에 있는 강 칸을 고르면 도구를 써서 맞은편 칸으로 건너간다 (강 위에 멈춰 서지 않는다). 갈고리 밧줄은 산도 넘는다
# ==============================================================================
## 강 칸(갈고리가 있으면 산 포함)이 아니거나 플레이어 옆이 아니면 빈 Dictionary. has_route: 도구와 내릴 곳이 모두 있다.
func get_river_crossing(river_coord: Vector2i, state: Node, wanted_landing: Vector2i = NO_LANDING) -> Dictionary:
	if not has_tile(river_coord) or hex_distance(player_coord, river_coord) != 1:
		return {}
	var is_climb: bool = get_terrain(river_coord) == TERRAIN_MOUNTAIN
	if not is_climb and (not is_river_terrain(get_terrain(river_coord)) or is_bridge_tile(river_coord)):
		return {}
	var landings: Array[Vector2i] = _get_river_landings(river_coord)
	var landing: Vector2i = NO_LANDING if landings.is_empty() else (wanted_landing if landings.has(wanted_landing) else landings[0])
	var tool: Dictionary = _find_river_tool(state, is_climb)
	if is_climb and tool.is_empty():
		return {}
	return {
		"is_climb": is_climb,
		"has_route": not landings.is_empty() and not tool.is_empty(),
		"has_landing": not landings.is_empty(),
		"has_tool": not tool.is_empty(),
		"landing": landing if not landings.is_empty() else river_coord,
		"cost": int(tool.get("ap", -1)),
		"item_id": str(tool.get("id", "")),
		"card_index": int(tool.get("card_index", -1)),
	}


## 고른 칸이 옆의 강을 건너 내릴 수 있는 칸이면 {"river": 건널 강 칸, "crossing"}, 아니면 빈 Dictionary.
func find_crossing_to(landing: Vector2i, state: Node) -> Dictionary:
	if hex_distance(player_coord, landing) != 2:
		return {}
	for river_coord: Vector2i in get_neighbors(player_coord):
		var crossing: Dictionary = get_river_crossing(river_coord, state, landing)
		if not crossing.is_empty() and not bool(crossing["is_climb"]) and bool(crossing["has_landing"]) and crossing["landing"] == landing:
			return {"river": river_coord, "crossing": crossing}
	return {}


## 내릴 수 있는 칸. 곧장 맞은편이 맨 앞이고 그 양옆이 뒤따른다.
func _get_river_landings(river_coord: Vector2i) -> Array[Vector2i]:
	var landings: Array[Vector2i] = []
	var dir_index: int = AXIAL_DIRECTIONS.find(river_coord - player_coord)
	for offset: int in [0, 1, -1]:
		var landing: Vector2i = river_coord + AXIAL_DIRECTIONS[posmod(dir_index + offset, AXIAL_DIRECTIONS.size())]
		if has_tile(landing) and is_passable(landing):
			landings.append(landing)
	return landings


func _find_river_tool(state: Node, is_climb: bool = false) -> Dictionary:
	if state == null or not state.has_method("get_cards"):
		return {}
	var cards: Array = state.call("get_cards")
	var equipped: Dictionary = state.call("get_equipped_item", "accessory") if state.has_method("get_equipped_item") else {}
	var ap: int = int(state.get("current_ap")) if state.get("current_ap") != null else 0
	var fallback: Dictionary = {}
	for spec: Dictionary in RIVER_CROSS_TOOLS:
		if is_climb and not bool(spec.get("climbs", false)):
			continue
		var found: Dictionary = {}
		if str(equipped.get("id", "")) == spec["id"]:
			found = spec.duplicate()
		for i: int in range(cards.size()):
			if found.is_empty() and str((cards[i] as Dictionary).get("id", "")) == spec["id"]:
				found = spec.duplicate()
				found["card_index"] = i
		if not found.is_empty() and ap >= int(spec["ap"]):
			return found
		if fallback.is_empty():
			fallback = found
	return fallback


## 건널 때 쓴 도구를 없앤다. 도구 칸에 낀 것이면 빼서 없앤다.
func _use_up_river_tool(crossing: Dictionary, state: Node) -> void:
	var index: int = int(crossing["card_index"])
	if index < 0:
		state.call("unequip_slot", "accessory") # 뺀 장비는 가방 맨 뒤로 간다
		index = (state.call("get_cards") as Array).size() - 1
	state.call("remove_card_at", index)


# ==============================================================================
# Pointy-Top Axial 좌표 기하 유틸리티
# ==============================================================================
static func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dq + dr) + absi(dr)) >> 1


static func get_neighbors(coord: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	for dir: Vector2i in AXIAL_DIRECTIONS:
		neighbors.append(coord + dir)
	return neighbors


static func axial_to_pixel(coord: Vector2i, hex_size: float) -> Vector2:
	var x: float = hex_size * (SQRT3 * float(coord.x) + (SQRT3 * 0.5) * float(coord.y))
	var y: float = hex_size * (1.5 * float(coord.y))
	return Vector2(x, y)


static func pixel_to_axial(pixel: Vector2, hex_size: float) -> Vector2i:
	if is_zero_approx(hex_size):
		return Vector2i.ZERO
	var qf: float = ((SQRT3 / 3.0) * pixel.x - (1.0 / 3.0) * pixel.y) / hex_size
	var rf: float = ((2.0 / 3.0) * pixel.y) / hex_size
	return axial_round(qf, rf)


static func axial_round(qf: float, rf: float) -> Vector2i:
	var sf: float = -qf - rf
	var rq: float = roundf(qf)
	var rr: float = roundf(rf)
	var rs: float = roundf(sf)

	var dq: float = absf(rq - qf)
	var dr: float = absf(rr - rf)
	var ds: float = absf(rs - sf)

	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs

	return Vector2i(int(rq), int(rr))


static func hex_line(
	from_coord: Vector2i,
	to_coord: Vector2i,
	epsilon_sign: float = 1.0
) -> Array[Vector2i]:
	var dist: int = hex_distance(from_coord, to_coord)
	var results: Array[Vector2i] = []
	if dist == 0:
		results.append(from_coord)
		return results

	var sign_val: float = 1.0 if epsilon_sign >= 0.0 else -1.0
	var a_q: float = float(from_coord.x) + (1e-6 * sign_val)
	var a_r: float = float(from_coord.y) + (2e-6 * sign_val)
	var b_q: float = float(to_coord.x) + (1e-6 * sign_val)
	var b_r: float = float(to_coord.y) + (2e-6 * sign_val)

	for i: int in range(dist + 1):
		var t: float = float(i) / float(dist)
		results.append(axial_round(lerpf(a_q, b_q, t), lerpf(a_r, b_r, t)))
	return results


static func get_hex_corners(center: Vector2, hex_size: float) -> PackedVector2Array:
	var corners: PackedVector2Array = PackedVector2Array()
	corners.resize(6)
	for i: int in range(6):
		var angle_rad: float = deg_to_rad(60.0 * float(i) - 30.0)
		corners[i] = center + Vector2(cos(angle_rad), sin(angle_rad)) * hex_size
	return corners
