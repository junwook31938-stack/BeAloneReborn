class_name HexMapView
extends Node2D
## HexGrid 상태를 2D CanvasItem(Compatibility 렌더러 호환)으로 렌더링하고 클릭 이동을 연결한다.
##
## 설계 원칙:
## - 게임 규칙은 HexGrid와 GameState에 위임하고, 이 스크립트는 렌더링과 포인터 입력만 처리한다.
## - Autoload GameState가 없어도 파싱/씬 실행/테스트에서 크래시 나지 않도록 방어적으로 연결한다.

signal tile_clicked(coord: Vector2i)
signal tile_selected(summary: Dictionary)
signal player_moved(coord: Vector2i)
signal move_rejected(coord: Vector2i, reason: StringName)
signal motion_started
signal motion_finished
signal walk_stopped(reason: StringName) # 여러 칸을 걷다가 목적지 전에 멈춤
signal status_mark_tapped(mark: StringName) # 상태 아이콘을 눌렀다. 이유는 HUD가 알려 준다

const BoardMotion := preload("res://scripts/ui/board_motion.gd")
const GoldenGlint := preload("res://scripts/ui/golden_glint.gd")
const ColdLook := preload("res://scripts/ui/cold_look.gd")
const TileBlend := preload("res://scripts/ui/tile_blend.gd")
const PAN_SEC: float = 0.35
const PLAYER_PIECE_PATH: String = "res://art/enemies/piece_player.png"
const PLAYER_PIECE_HUNGRY_PATH: String = "res://art/enemies/piece_player_hungry.png"
const PLAYER_PIECE_INFECTED_PATH: String = "res://art/enemies/piece_player_infected.png"
const PLAYER_PIECE_COLD_PATH: String = "res://art/enemies/piece_player_cold.png"
const PLAYER_PIECE_HUNGER_THIRST_THRESHOLD: int = 25
const PLAYER_PIECE_INFECTION_THRESHOLD: int = 30
const PLAYER_PIECE_COLD_THRESHOLD: float = 35.0
const PLAYER_PIECE_SCALE: float = 1.76
const COMPANION_PIECE_SCALE: float = 0.95
const COMPANION_PIECES: Dictionary = { # [전용 그림, 그림이 올 때까지 빌려 쓰는 말]
	"dog": ["res://art/enemies/piece_companion_dog.png", "res://art/enemies/piece_hound.png"],
	"stranger": ["res://art/enemies/piece_companion_stranger.png", PLAYER_PIECE_PATH],
	"family": ["res://art/enemies/piece_companion_family.png", PLAYER_PIECE_PATH],
	"sender": ["res://art/enemies/piece_companion_stranger.png", PLAYER_PIECE_PATH],
	"pilot": ["res://art/enemies/piece_companion_pilot.png", PLAYER_PIECE_PATH],
	"scout": ["res://art/enemies/piece_companion_stranger.png", PLAYER_PIECE_PATH],
	"cook": ["res://art/enemies/piece_companion_family.png", PLAYER_PIECE_PATH],
}
const COMPANION_SPOTS: Array[Vector2] = [Vector2(-0.58, 0.16), Vector2(0.58, 0.16), Vector2(-0.46, -0.28), Vector2(0.46, -0.28)] # 칸 크기에 대한 비율
const GROUP_ICON_MAX: int = 4 # 한 칸에 모인 적의 얼굴은 여기까지 그리고 나머지는 +n으로 줄인다
const ENEMY_PIECE_SCALE: float = 1.64
const SIGHTING_ALPHA: float = 0.46 # 마지막으로 본 칸에 남는 적의 흔적. 날이 지날수록 옅어진다
const SWARM_HIDDEN_ALPHA: float = 0.62 # 소음에 몰려오는, 아직 시야 밖인 좀비

const TERRAIN_COLORS: Dictionary = {
	&"plain": Color(0.56, 0.67, 0.43, 1.0),
	&"forest": Color(0.24, 0.44, 0.27, 1.0),
	&"hill": Color(0.67, 0.56, 0.37, 1.0),
	&"mountain": Color(0.45, 0.46, 0.50, 1.0),
	&"water": Color(0.24, 0.45, 0.64, 1.0),
	&"river": Color(0.18, 0.50, 0.74, 1.0),
	&"marsh": Color(0.42, 0.52, 0.40, 1.0),
	&"ruins": Color(0.62, 0.60, 0.55, 1.0),
	&"farmland": Color(0.80, 0.66, 0.34, 1.0),
	&"wasteland": Color(0.80, 0.68, 0.50, 1.0),
	&"city": Color(0.60, 0.57, 0.54, 1.0),
	&"lake": Color(0.42, 0.62, 0.72, 1.0),
}

const TERRAIN_SHORT_LABELS: Dictionary = {
	&"plain": "P",
	&"forest": "F",
	&"hill": "H",
	&"mountain": "M",
	&"water": "R",
	&"river": "R",
	&"marsh": "W",
	&"ruins": "U",
	&"farmland": "A",
	&"wasteland": "D",
	&"city": "T",
	&"lake": "L",
}

const COLOR_UNEXPLORED: Color = Color(0.94, 0.89, 0.79, 1.0)
const COLOR_FOG_OVERLAY: Color = Color(0.82, 0.76, 0.65, 0.34)
const COLOR_BORDER_DEFAULT: Color = Color(0.45, 0.36, 0.26, 0.44)
const COLOR_BORDER_BLENDED: Color = Color(Color("#8A7055"), 0.55)
const COLOR_BORDER_IMPASSABLE: Color = Color(0.36, 0.30, 0.24, 0.60)
const COLOR_IMPASSABLE_HATCH: Color = Color(0.30, 0.24, 0.18, 0.28)
const COLOR_MOVE_COST: Color = Color(1.0, 0.98, 0.92, 0.96)
const COLOR_MOVE_COST_TEXT: Color = Color(0.20, 0.13, 0.08, 1.0)
const COLOR_BORDER_MOVABLE: Color = Color(0.95, 0.54, 0.16, 1.0)
const COLOR_BORDER_MOVABLE_EDGE: Color = Color(0.42, 0.24, 0.10, 0.35)
const COLOR_BORDER_BLOCKED: Color = Color(0.82, 0.34, 0.24, 0.82)
const COLOR_BORDER_SELECTED: Color = Color(1.0, 0.98, 0.90, 1.0)
const COLOR_BORDER_SELECTED_EDGE: Color = Color(0.24, 0.17, 0.10, 0.60)
const COLOR_TEXT_SHADOW: Color = Color(0.16, 0.12, 0.08, 0.72)
const COLOR_PLAYER_HALO: Color = Color(0.28, 0.20, 0.12, 0.42)
const COLOR_PLAYER_OUTER: Color = Color(0.83, 0.68, 0.22, 1.0)
const COLOR_PLAYER_INNER: Color = Color(0.98, 0.96, 0.91, 1.0)

const BACKDROP_TEXTURE_PATH: String = "res://art/combat/combat_hex_bg.png"
const COLOR_BOARD_PARCHMENT: Color = Color("#FAF5E8")
const COLOR_TABLE_WOOD_BASE: Color = Color("#8C6239")
const COLOR_TABLE_WOOD_GRAIN: Color = Color("#7C542F")
const COLOR_TABLE_WOOD_DARK: Color = Color("#5C3E22")
const COLOR_PARCHMENT_SHADE: Color = Color("#EFE5CD")
const COLOR_PARCHMENT_BORDER_BRASS: Color = Color("#B8904D")
const COLOR_PARCHMENT_BORDER_GOLD: Color = Color("#D4AF37")
# 30도 내려다보는 쿼터뷰 보드판 Y축 압축 비율 (하나의 상수로 관리, 클릭 판정·컬링·연출 공용)
const VIEW_Y_SCALE: float = 0.78
const PEDESTAL_GOLD_TOP: Color = Color("#E4C062")
const PEDESTAL_GOLD_HIGHLIGHT: Color = Color("#F7E29C")
const PEDESTAL_GOLD_SIDE: Color = Color("#9E7728")
const PEDESTAL_GOLD_INK: Color = Color("#4B341C")
const PEDESTAL_RED_TOP: Color = Color("#D4554A")
const PEDESTAL_RED_HIGHLIGHT: Color = Color("#EC8479")
const PEDESTAL_RED_SIDE: Color = Color("#8F322B")
const PEDESTAL_RED_INK: Color = Color("#4A211C")
const COLOR_RIVER_SEAM_WATER: Color = Color(0.55, 0.71, 0.78, 0.92)
const COLOR_RIVER_SEAM_BANK: Color = Color(0.85, 0.74, 0.56, 0.85)
const BRIDGE_PLANKS: int = 9
const COLOR_BRIDGE_INK: Color = Color(0.27, 0.18, 0.12)
const COLOR_BRIDGE_RAIL: Color = Color(0.60, 0.42, 0.26)
const COLOR_BRIDGE_PLANKS: Array[Color] = [Color(0.68, 0.54, 0.37), Color(0.61, 0.47, 0.32), Color(0.73, 0.59, 0.42)]
const COLOR_ROAD_SEAM_EDGE: Color = Color(0.68, 0.56, 0.39, 0.82)
const COLOR_ROAD_SEAM_SURFACE: Color = Color(0.91, 0.84, 0.70, 0.92)
const TILE_UV_SCALE: float = 0.416
# V2-14 이벤트 미니어처: token_{이벤트 id}.png
const EVENT_TOKEN_DIRS: Array[String] = ["res://art/tokens/", "res://art/miniatures/"]
const EVENT_TOKEN_AREA: Rect2 = Rect2(0.109375, 0.109375, 0.78125, 0.78125) # 토큰 그림에서 물건이 있는 부분(그림 폭의 비율)
const EVENT_TOKEN_SCALE: float = 1.06 # 그림의 긴 변 (hex_size 배수)
const EVENT_TOKEN_SCALE_LARGE: Dictionary = {&"shrine_camp": 1.27} # 납작한 야영지는 같은 폭이면 작아 보인다
const EVAC_TOKEN: String = "res://art/tokens/token_evac_point.png"
const NEST_ART: StringName = &"nest"
const CAMPFIRE_ART: StringName = &"campfire"
const CAMP_ART: StringName = &"survivor_camp"
# v4 변형이 여러 장인 시설: poi_{시설}_v4_01.png부터 이 수만큼.
# house는 food/tools 힌트만 poi_house_{힌트}_v4_01.png부터 쓰고, 힌트 없음·medicine 및 tent·campfire·windmill·supply_post는 기본 단일 파일(poi_<id>.png)을 쓴다.
const POI_ART_VARIANTS: Dictionary = {
	HexGrid.POI_HOUSE: 8, HexGrid.POI_CAVE: 7, HexGrid.POI_LAB: 5,
	NEST_ART: 10, CAMP_ART: 10,
}
# 물가 없는 호수 그림. 이어진 호수는 이 그림 위에 뭍과 맞닿은 변에만 물가를 얹는다
const LAKE_OPEN_KEY: StringName = &"lake_open"
const OVERLAY_SQUARE_UV_SCALE: float = 0.412

const COLOR_RISK_SAFE: Color = Color(0.45, 0.88, 0.55, 0.95)
const COLOR_RISK_MEDIUM: Color = Color(0.96, 0.76, 0.32, 0.95)
const COLOR_RISK_HIGH: Color = Color(0.96, 0.38, 0.34, 0.95)
const COLOR_EVENT_HINT: Color = Color(1.0, 0.82, 0.32, 0.98)
const HIDDEN_PIECE_ALPHA: float = 0.72 # 은신 중인 말은 살짝 비친다
const STATUS_MARK_RADIUS: float = 0.17 # 상태 아이콘의 반지름 (hex_size에 대한 비율)
const COLOR_STATUS_BACK: Color = Color(0.16, 0.12, 0.08, 0.88)
const COLOR_STATUS_LEAF: Color = Color(0.55, 0.80, 0.42)
const COLOR_STATUS_SHIELD: Color = Color(0.72, 0.82, 0.92)
const COLOR_STATUS_EYE: Color = Color(0.95, 0.36, 0.28)
const COLOR_GRASS: Color = Color(0.30, 0.52, 0.22, 0.95)
const COLOR_ENEMY_TOKEN_BG: Color = Color(0.14, 0.06, 0.08, 0.92)
const COLOR_ENEMY_PATH_CHASE: Color = Color(0.96, 0.30, 0.28, 0.92)
const COLOR_ENEMY_PATH_PATROL: Color = Color(0.95, 0.72, 0.28, 0.86)
const COLOR_FOOTPRINT: Color = Color(0.30, 0.19, 0.10, 0.95)
const COLOR_FOOTPRINT_EDGE: Color = Color(1.0, 0.97, 0.88, 0.95)
const FOOTPRINT_COUNT: int = 3
const ANIMAL_PIECE_SCALE: Dictionary = {&"rabbit": 1.70, &"deer": 2.19} # 그림 한 변의 크기 (hex_size 배수)
const TRADER_PIECE_SCALE: Dictionary = {&"merchant": 1.40, &"camp": 2.05}
const POI_PIECE_SCALE: float = 1.62 # 집·텐트·풍차·보급소·동굴. 그림 둘레에 여백이 있어 보이는 폭은 이것의 약 2/3
const POI_TENT_PIECE_SCALE: float = 1.86 # 텐트 그림은 납작해서 같은 배율이면 작아 보인다
const PIECE_OUTLINE_ALPHA: float = 0.30 # 시설·이벤트 그림의 짙은 테두리. 풀밭이나 강 위에서도 윤곽이 보이게 한다
const SPECIAL_POI_PIECE_SCALE: float = 1.60
const ANIMAL_PIECE_FEET: float = 0.84 # 그림에서 발이 닿는 높이
const COLOR_NOISE_ALERT: Color = Color(0.86, 0.36, 0.14, 1.0)
const COLOR_RIVER_BANK: Color = Color(0.24, 0.33, 0.28, 0.90)
const COLOR_RIVER_FLOW: Color = Color(0.22, 0.46, 0.58, 0.95)
const COLOR_RIVER_HIGHLIGHT: Color = Color(0.62, 0.80, 0.88, 0.42)
const COLOR_ROAD_EDGE: Color = Color(0.32, 0.28, 0.22, 0.78)
const COLOR_ROAD_SURFACE: Color = Color(0.60, 0.54, 0.44, 0.88)
const COLOR_FOG_RIVER_DOT: Color = Color(0.30, 0.55, 0.68, 0.85)
const COLOR_FOG_ROAD_DOT: Color = Color(0.62, 0.45, 0.25, 0.85)
const DEFAULT_DRAG_THRESHOLD_PX: float = 12.0
# 화면 밖 타일은 그리지 않되, 가장자리에서 이음새·안개 점·말이 잘리지 않게 여유를 두고 컬링한다
const VIEW_CULL_MARGIN_IN_HEX_SIZE: float = 1.02
const VIEW_CULL_MARGIN_Y_IN_HEX_SIZE: float = 1.01
const TILE_TEXTURE_DIR: String = "res://art/tiles/"
const OVERLAY_TEXTURE_DIR: String = "res://art/overlays/"
const OVERLAY_SHAPES: Array[StringName] = [
	&"cap",
	&"straight",
	&"curve_wide",
	&"curve_sharp",
	&"hub",
]
# res://art/overlays/ 5종 시트(river_*.png, road_*.png)는 하단(+90°, 6시) 기준으로 제작되어
# 모든 조각은 pointy-top dir 0(동쪽) 기준 -90° + 60°*k 로만 회전한다.
const OVERLAY_BASE_ROTATION_DEG: float = -90.0
# 같은 지형·물길의 그림 여러 장: tile_{지형}_v4_01.png, river_{모양}_v4_01.png부터 번호가 이어지는 만큼 자동으로 쓴다
const HIGHLAND_TERRAINS: Array[StringName] = [HexGrid.TERRAIN_HILL, HexGrid.TERRAIN_MOUNTAIN] # 옆 땅에 맞춘 그림(tile_{지형}_dry_v4_01.png)이 따로 있다
const TILE_VARIANT_FORMAT: String = "%s_v4_%02d"
const TERRAIN_TEXTURE_FALLBACKS: Dictionary = {
	&"water": [&"water", &"lake", &"river"],
	&"hill": [&"hill_v3", &"hill_v2", &"hill"],
	&"mountain": [&"mountain_v3", &"mountain"],
	&"forest": [&"forest_v3", &"forest"],
	&"city": [&"city_v3", &"city"],
	&"ruins": [&"ruins_v3", &"ruins_v2"],
	&"farmland": [&"farmland_v3", &"farmland_v2"],
	&"marsh": [&"marsh_v2"],
}

@export var hex_size: float = 54.0:
	set(value):
		var next_size: float = maxf(8.0, value)
		if not is_equal_approx(next_size, hex_size):
			hex_size = next_size
			_invalidate_render_caches()
			queue_redraw()

@export var map_radius: int = 3
@export var map_seed: int = 2026
@export var auto_generate_demo_map: bool = true
@export var center_on_viewport: bool = true
@export var follow_player: bool = false
@export var drag_threshold_px: float = DEFAULT_DRAG_THRESHOLD_PX
@export var two_step_tap_move: bool = true
@export var show_tile_labels: bool = false
@export var show_legend: bool = false
@export var show_tabletop_backdrop: bool = true
@export var blend_edges: bool = true:
	set(value):
		if value != blend_edges:
			blend_edges = value
			queue_redraw()
var _backdrop_texture: Texture2D = null
var last_draw_usec: int = 0
var horde_warning_dir: int = -1 # 좀비 떼 예고 기간(D-3~D-1) 방향 경고 화살표 (HexGrid.AXIAL_DIRECTIONS 순번, -1이면 숨김)

var grid: HexGrid = null
var _game_state: Node = null
var _has_selected_coord: bool = false
var _selected_coord: Vector2i = Vector2i.ZERO
var _status_hits: Array = [] # 지금 그린 상태 아이콘의 [가운데, 반지름, 상태]
# GDD [UI-01]: 플레이어가 한 번 이상 밟았던 타일 기록 (현재 위치 제외 시 "이미 지나간 타일")
var _visited_coords: Dictionary = {}
var show_risk_markers: bool = false
var _focus_tween: Tween = null
var show_piece_labels: bool = false # 미니어처에 붙는 글자(시설 이름·고갈·방문 횟수). 개발자 모드 전용
var _interaction_locked: bool = false
var _unlocked_frame: int = -1

# 자유 시점 드래그 패닝 및 12px 드래그/탭 구분 상태
var _pan_offset: Vector2 = Vector2.ZERO
var _is_pointer_down: bool = false
var _is_dragging: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_last_pos: Vector2 = Vector2.ZERO
var _active_touch_index: int = -1
# 타일(117)·오버레이(61)·보드 말/아이템(원본+축소) 전체 에셋을 수용해 _draw() 도중 텍스처가 해제되어 하얗게 깨지지 않게 유지한다
const MAX_TILE_TEXTURE_CACHE: int = 256
const MAX_OVERLAY_TEXTURE_CACHE: int = 128
const MAX_BOARD_PIECE_TEXTURE_CACHE: int = 512

var _tile_texture_cache: Dictionary = {}
var _tile_texture_path_cache: Dictionary = {}
var _tile_variant_count_cache: Dictionary = {}
var _overlay_texture_cache: Dictionary = {}
var _overlay_texture_path_cache: Dictionary = {}
var _board_piece_texture_cache: Dictionary = {}
var _pedestal_texture_cache: Dictionary = {}
# 대형 맵 렌더링 최적화 캐시 (코너 오프셋·UV, 타일 스펙, 이동 범위)
var _tile_draw_spec_cache: Dictionary = {}
var _move_range_dirty: bool = true
var _cached_geom_hex_size: float = -1.0
var _cached_fill_offsets: PackedVector2Array = PackedVector2Array()
var _cached_grid_offsets: PackedVector2Array = PackedVector2Array()
var _cached_fill_uvs: PackedVector2Array = PackedVector2Array()
# 화면이 없는 테스트에서는 연출 없이 바로 도착한다. '연출 줄이기'를 켜도 끈다.
var motion_enabled: bool = DisplayServer.get_name() != "headless":
	set(value):
		if value != motion_enabled:
			motion_enabled = value
			queue_redraw()
var _motion: BoardMotion = null
var _golden_glint: GoldenGlint = null # 황금 상자의 빛기둥과 반짝임
var _golden_spots: Array[Vector3] = []
var _cold_look: ColdLook = null # 내리는 눈과 성에
var _cold_phase: ColdLook.Phase = ColdLook.Phase.NONE
var _snow_atlas: Texture2D = null # 눈이 쌓이는 날에만 불러 둔다
var _snow_uvs: PackedVector2Array = PackedVector2Array() # 눈 칸 하나에서 여섯 꼭짓점의 자리(0~1)
var is_freezing: bool = false: # 체온이 위험하게 낮음. HUD가 정한다
	set(value):
		if value != is_freezing:
			is_freezing = value
			queue_redraw()
var walk_guard: Callable = Callable() # 한 칸 걸을 때마다 불러 멈출 이유를 묻는다. 빈 값이면 계속 걷는다
var _is_walking: bool = false # 여러 칸을 한 번에 옮기는 중. 이때의 이동 그림은 한 길로 잇는다
var _move_range: Dictionary = {} # 그리기용. 지도를 끄는 동안에는 다시 계산하지 않는다
var _move_from: Variant = null # 플레이어가 직접 이동할 때만 출발 좌표. 로드·후퇴·재배치는 null


func _ready() -> void:
	# 큰 그림을 작게 줄여 그리므로 밉맵을 쓴다. 밉맵이 없는 텍스처는 엔진이 일반 선형 필터로 처리한다.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bind_game_state(_find_autoload_game_state())

	if grid == null:
		var created_grid: HexGrid = HexGrid.new(_game_state)
		set_grid(created_grid)
		if auto_generate_demo_map:
			grid.generate_demo_map(map_radius, map_seed)

	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(queue_redraw):
		viewport.size_changed.connect(queue_redraw)

	queue_redraw()


func _exit_tree() -> void:
	_unbind_game_state()
	_unbind_grid_signals()


func set_grid(new_grid: HexGrid) -> void:
	finish_motion()
	_unbind_grid_signals()
	grid = new_grid
	if grid == null:
		queue_redraw()
		return

	if _game_state != null and is_instance_valid(_game_state):
		grid.set_game_state(_game_state)

	if not grid.player_moved.is_connected(_on_grid_player_moved):
		grid.player_moved.connect(_on_grid_player_moved)
	if not grid.move_rejected.is_connected(_on_grid_move_rejected):
		grid.move_rejected.connect(_on_grid_move_rejected)
	if not grid.visibility_changed.is_connected(_on_grid_state_changed):
		grid.visibility_changed.connect(_on_grid_state_changed)
	if not grid.grid_changed.is_connected(_on_grid_state_changed):
		grid.grid_changed.connect(_on_grid_state_changed)
	_invalidate_render_caches()

	_has_selected_coord = grid.has_tile(grid.player_coord)
	_selected_coord = grid.player_coord
	_visited_coords.clear()
	center_on_player()
	if _has_selected_coord:
		_visited_coords[grid.player_coord] = true
		tile_selected.emit(get_tile_summary(_selected_coord))

	queue_redraw()


func is_tile_visited(coord: Vector2i) -> bool:
	if grid != null and grid.has_method("has_visited") and bool(grid.call("has_visited", coord)):
		return true
	return _visited_coords.has(coord)


func is_tile_passed(coord: Vector2i) -> bool:
	if grid != null and grid.has_method("is_already_passed"):
		return bool(grid.call("is_already_passed", coord))
	return grid != null and _visited_coords.has(coord) and coord != grid.player_coord


func is_near_river(coord: Vector2i) -> bool:
	if grid == null:
		return false
	if grid.has_method("is_near_river"):
		return bool(grid.call("is_near_river", coord))
	return false


## 창이 열려 있는 동안 지도의 탭·드래그·이동을 막는다. 창을 닫은 손짓이 지도로 이어지지 않게 풀린 프레임도 기억한다.
func set_interaction_locked(locked: bool) -> void:
	if _interaction_locked and not locked:
		_unlocked_frame = Engine.get_process_frames()
	_interaction_locked = locked
	if locked:
		_cancel_pointer()


func _stop_focus_tween() -> void:
	if _focus_tween != null:
		_focus_tween.kill()
		_focus_tween = null


func _cancel_pointer() -> void:
	_stop_focus_tween()
	_is_pointer_down = false
	_is_dragging = false
	_active_touch_index = -1


func is_interaction_locked() -> bool:
	return _interaction_locked


func reset_visited_tiles() -> void:
	finish_motion()
	_visited_coords.clear()
	if grid != null:
		if grid.has_method("reset_visit_history"):
			grid.call("reset_visit_history", true)
		if grid.has_tile(grid.player_coord):
			_visited_coords[grid.player_coord] = true
	queue_redraw()


func get_tile_summary(coord: Vector2i) -> Dictionary:
	if grid == null:
		return {"valid": false, "coord": coord}
	var summary: Dictionary = grid.get_tile_summary(coord, _game_state)
	var visited: bool = is_tile_visited(coord)
	var passed: bool = is_tile_passed(coord)
	summary["visited"] = visited
	summary["already_passed"] = passed
	summary["passed_label"] = "이미 지나간 타일" if passed else ""
	summary["near_river"] = is_near_river(coord)
	return summary


## 지도를 그릴 때 쓰는 값. 다시 그릴 때마다 칸마다 부르므로, 그리지 않는 값은 get_tile_visual_spec에 둔다.
func _get_tile_draw_spec(coord: Vector2i) -> Dictionary:
	var visibility: HexGrid.VisibilityState = grid.get_visibility(coord)
	var is_unexplored: bool = visibility == HexGrid.VisibilityState.UNEXPLORED
	var passable: bool = grid.is_passable(coord)
	var block_reason: StringName = grid.get_move_block_reason(coord, _game_state)
	var border_role: StringName = &"default"
	var border_color: Color = COLOR_BORDER_DEFAULT
	var border_width: float = 1.5
	if not is_unexplored and not passable:
		border_role = &"impassable"
		border_color = COLOR_BORDER_IMPASSABLE
	elif block_reason == &"":
		border_role = &"movable"
		border_color = COLOR_BORDER_MOVABLE
		border_width = maxf(3.2, hex_size * 0.065)
	elif not is_unexplored and (block_reason == &"insufficient_ap" or block_reason == &"inventory_over_limit"):
		border_role = &"blocked"
		border_color = COLOR_BORDER_BLOCKED
		border_width = 2.1

	var river_mask: int = 0 if is_unexplored else grid.get_river_connection_mask(coord)
	var road_mask: int = 0 if is_unexplored else grid.get_road_connection_mask(coord)
	var hidden_mask: int = 0 # 이웃 칸이 아직 미발견인 방향
	if river_mask | road_mask != 0:
		for i: int in HexGrid.AXIAL_DIRECTIONS.size():
			if grid.get_visibility(coord + HexGrid.AXIAL_DIRECTIONS[i]) == HexGrid.VisibilityState.UNEXPLORED:
				hidden_mask |= 1 << i
	return {
		"visibility": visibility,
		"fill_color": _get_tile_fill_color(coord, visibility),
		"border_role": border_role,
		"border_color": border_color,
		"border_width": border_width,
		# GDD v0.3.4: 강/호수 위 검은 사선 해치를 제거해 물줄기 시인성 확보 (산 등 육상 장애물에만 해치 유지)
		"show_impassable_hatch": not is_unexplored and not passable and not HexGrid.is_water_terrain(grid.get_terrain(coord)),
		"is_player_tile": coord == grid.player_coord,
		"has_road": false if is_unexplored else grid.is_road_tile(coord),
		"river_mask": river_mask,
		"road_mask": road_mask,
		"river_fog_mask": river_mask & hidden_mask,
		"road_fog_mask": road_mask & hidden_mask,
	}


func _get_tile_label_text(coord: Vector2i) -> String:
	var short_code: String = str(TERRAIN_SHORT_LABELS.get(grid.get_terrain(coord), "?"))
	var cost: int = grid.get_move_cost(coord)
	return "%s %d" % [short_code, cost] if cost >= 0 else "%s X" % short_code


func get_tile_visual_spec(coord: Vector2i) -> Dictionary:
	if grid == null or not grid.has_tile(coord):
		return {"valid": false, "coord": coord}

	var spec: Dictionary = _get_tile_draw_spec(coord)
	var is_unexplored: bool = spec["visibility"] == HexGrid.VisibilityState.UNEXPLORED
	var is_visible: bool = spec["visibility"] == HexGrid.VisibilityState.VISIBLE
	var risk_level: StringName = &"" if is_unexplored else grid.get_risk_level(coord)
	var terrain: StringName = grid.get_terrain(coord)
	spec.merge({
		"valid": true,
		"coord": coord,
		"visibility_name": grid.get_visibility_name(coord),
		"has_texture": not is_unexplored and get_tile_texture(terrain) != null,
		"texture_path": "" if is_unexplored else get_tile_texture_path(get_tile_variant_key(terrain, coord)),
		"risk_level": risk_level,
		"risk_color": _get_risk_color(risk_level),
		"show_event_marker": is_visible and grid.has_event_hint(coord),
		"event_state": grid.get_tile_event_info(coord)["state"],
		"label_text": "?" if is_unexplored else _get_tile_label_text(coord),
		"already_passed": is_tile_passed(coord),
		"is_selected": _has_selected_coord and coord == _selected_coord,
		"visit_count": 0 if is_unexplored else grid.get_visit_count(coord),
		"poi_type": HexGrid.POI_NONE if is_unexplored else grid.get_poi_type(coord),
		"poi_label": "" if is_unexplored else grid.get_poi_label(coord),
		"drop_count": -1 if is_unexplored else grid.get_remaining_drop_count(coord),
		"depleted": false if is_unexplored else grid.is_tile_depleted(coord),
		"entity": grid.get_tile_entity(coord) if is_visible else {},
		"provides_cover": false if is_unexplored else grid.is_cover_tile(coord),
		"expected_path": grid.get_enemy_expected_path(coord) if is_visible else [],
	})
	return spec


## 정보창에 보일 칸: 고른 칸, 없으면 내가 선 칸. 마우스가 어디 있는지는 보지 않는다.
func get_focused_tile_summary() -> Dictionary:
	if grid == null:
		return {"valid": false}
	if _has_selected_coord and grid.has_tile(_selected_coord):
		return get_tile_summary(_selected_coord)
	if grid.has_tile(grid.player_coord):
		return get_tile_summary(grid.player_coord)
	return {"valid": false}


func _invalidate_render_caches() -> void:
	_tile_draw_spec_cache.clear()
	_move_range_dirty = true


func _get_cached_tile_draw_spec(coord: Vector2i) -> Dictionary:
	if _tile_draw_spec_cache.has(coord):
		return _tile_draw_spec_cache[coord] as Dictionary
	var spec: Dictionary = _get_tile_draw_spec(coord)
	_tile_draw_spec_cache[coord] = spec
	return spec


func _ensure_hex_geom_cache() -> void:
	if is_equal_approx(_cached_geom_hex_size, hex_size) and _cached_fill_offsets.size() == 6:
		return
	_cached_geom_hex_size = hex_size
	var fill_radius: float = hex_size + 0.75
	_cached_fill_offsets = get_view_hex_corners(Vector2.ZERO, fill_radius)
	_cached_grid_offsets = get_view_hex_corners(Vector2.ZERO, hex_size)
	_cached_fill_uvs = _build_hex_uvs(_cached_fill_offsets, Vector2.ZERO, fill_radius)


static func _translate_offsets(center: Vector2, offsets: PackedVector2Array) -> PackedVector2Array:
	var n: int = offsets.size()
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		out[i] = center + offsets[i]
	return out


func set_game_state(game_state: Node) -> void:
	_bind_game_state(game_state)
	if grid != null:
		grid.set_game_state(_game_state)
	_invalidate_render_caches()
	queue_redraw()


func get_pan_offset() -> Vector2:
	return _pan_offset


func set_pan_offset(offset: Vector2) -> void:
	_pan_offset = offset
	queue_redraw()


func pan_by(delta: Vector2) -> Vector2:
	_pan_offset += delta
	queue_redraw()
	return _pan_offset


## 플레이어 현재 위치가 뷰포트 중앙에 오도록 패닝 오프셋을 재정렬한다.
func center_on_player() -> Vector2:
	_stop_focus_tween()
	if grid == null:
		_pan_offset = Vector2.ZERO
	elif follow_player:
		_pan_offset = Vector2.ZERO
	else:
		_pan_offset = -axial_to_view_pixel(grid.player_coord, hex_size)
	queue_redraw()
	return _pan_offset


## 로드 직후 이전 화면의 드래그·호버·선택을 비우고 플레이어 칸을 선택해 화면 중앙에 둔다 (트윈 없음).
## 방금 끝난 적 이동(advance_enemies_turn의 moved 목록)을 동시에 보여 준다. 보이지 않는 적은 제외한다.
func animate_enemy_moves(moved: Array) -> void:
	if not motion_enabled or grid == null:
		return
	finish_motion()
	for entry: Dictionary in moved:
		var from: Vector2i = entry["from"]
		var to: Vector2i = entry["to"]
		var trap: Dictionary = entry.get("trap", {}) as Dictionary
		if grid.get_visibility(to) != HexGrid.VisibilityState.VISIBLE:
			continue
		if grid.get_visibility(from) != HexGrid.VisibilityState.VISIBLE:
			if trap.is_empty():
				continue
			from = to # 시야 밖에서 들어와 덫을 밟은 적은 그 칸에서 흔들리는 모습만 보인다
		var entity: Dictionary = entry["entity"]
		var enemy_type: String = str(entity.get("type", "zombie"))
		_get_motion().add_piece(from, to, _load_board_piece_texture(_resolve_enemy_board_piece_path(enemy_type)), null, hex_size * ENEMY_PIECE_SCALE, false, trap)
	_announce_motion()


## 소리가 난 칸에서 링을 두 번 넓히고 소리의 크기를 잠깐 띄운다.
func pulse_noise(coord: Vector2i, text: String) -> void:
	if motion_enabled and grid != null:
		_get_motion().pulse_noise(coord, text)


func is_motion_playing() -> bool:
	return _motion != null and _motion.is_moving()


func finish_motion() -> void:
	if _motion != null and is_instance_valid(_motion):
		_motion.finish()
	_move_range_dirty = true


## 이번에 그린 황금 상자 자리에 빛기둥을 세운다. 연출을 줄이면 은은한 금빛 원만 남는다.
func _update_golden_glint() -> void:
	if _golden_glint == null:
		if _golden_spots.is_empty() or not motion_enabled:
			return
		_golden_glint = GoldenGlint.new()
		add_child(_golden_glint)
		move_child(_golden_glint, 0) # 움직이는 말보다 아래에 둔다
	_golden_glint.set_spots(_golden_spots if motion_enabled else [] as Array[Vector3], hex_size)


## 한파의 푸른빛, 눈발, 성에를 지금 날짜와 체온에 맞춘다. 쓸 일이 생길 때까지 노드를 만들지 않는다.
func _update_cold_look() -> void:
	_cold_phase = ColdLook.get_phase(_game_state)
	modulate = ColdLook.get_map_tint(_cold_phase)
	if not ColdLook.SNOW_ALPHAS.has(_cold_phase):
		_snow_atlas = null
	elif _snow_atlas == null:
		_snow_atlas = load(ColdLook.SNOW_ATLAS_PATH)
		_snow_uvs = _build_hex_uvs(get_view_hex_corners(Vector2.ZERO, 1.0), Vector2.ZERO, 1.0)
	if not is_inside_tree() or (_cold_look == null and _cold_phase == ColdLook.Phase.NONE and not is_freezing):
		return
	if _cold_look == null:
		_cold_look = ColdLook.new()
		add_child(_cold_look)
	_cold_look.show_look(_cold_phase, is_freezing, motion_enabled, get_viewport_rect().size)


## 지형 위, 강과 길 아래에 쌓인 눈을 얹는다. 눈 그림이 한 장이라 모든 칸을 한 번의 그리기로 묶는다.
func _draw_snow_cover(tiles: Array[Dictionary]) -> void:
	if _snow_atlas == null:
		return
	var color: Color = Color(1, 1, 1, float(ColdLook.SNOW_ALPHAS[_cold_phase]))
	var clear: Color = Color(color, 0.0)
	var cell_size: Vector2 = Vector2.ONE / Vector2(ColdLook.SNOW_ATLAS_GRID)
	var points: PackedVector2Array = PackedVector2Array()
	var all_uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	for tile: Dictionary in tiles:
		if tile["visibility"] == HexGrid.VisibilityState.UNEXPLORED:
			continue
		var coord: Vector2i = tile["coord"]
		var is_lake: bool = grid.get_terrain(coord) == HexGrid.TERRAIN_LAKE
		var cell: int = _get_snow_cell(coord, tile["texture_key"])
		if cell < 0:
			continue
		var center: Vector2 = tile["center"]
		var corners: PackedVector2Array = tile["fill_corners"]
		var cell_origin: Vector2 = Vector2(cell % ColdLook.SNOW_ATLAS_GRID.x, cell / ColdLook.SNOW_ATLAS_GRID.x)
		var first: int = points.size()
		if not is_lake:
			points.append_array(corners)
			for i: int in range(6):
				all_uvs.append((cell_origin + _snow_uvs[i]) * cell_size)
				colors.append(color)
			for i: int in range(1, 5):
				indices.append_array([first, first + i, first + i + 1])
			continue
		# 물이 이어지는 변에는 물가가 없다. 그 옆 변의 눈은 물가 그림처럼 끝을 옅게 풀어 준다
		var lake_mask: int = _get_lake_neighbor_mask(coord)
		var is_open: Array[bool] = []
		for i: int in range(6):
			is_open.append(lake_mask & (1 << _get_edge_direction(corners, center, i)) != 0)
		for i: int in range(6):
			if is_open[i]:
				continue
			var next: int = (i + 1) % 6
			first = points.size()
			points.append(center)
			all_uvs.append((cell_origin + Vector2(0.5, 0.5)) * cell_size)
			colors.append(clear) # 눈은 변 가까이에만 있어 가운데는 비어 있다
			for stop: float in [0.0, 0.3, 0.7, 1.0]:
				points.append(corners[i].lerp(corners[next], stop))
				all_uvs.append((cell_origin + _snow_uvs[i].lerp(_snow_uvs[next], stop)) * cell_size)
				colors.append(clear if (stop == 0.0 and is_open[(i + 5) % 6]) or (stop == 1.0 and is_open[next]) else color)
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3, first, first + 3, first + 4])
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors, all_uvs, PackedInt32Array(), PackedFloat32Array(), _snow_atlas.get_rid())


## 농지는 한 밭이 같은 그림을 쓰므로 평지 눈 다섯 가지를 돌려 쓴다. 맞닿은 칸끼리는 겹치지 않는다.
func _get_snow_cell(coord: Vector2i, texture_key: StringName) -> int:
	match grid.get_terrain(coord):
		HexGrid.TERRAIN_FARMLAND:
			return ColdLook.FIELD_SNOW_CELLS[posmod(coord.x + 2 * coord.y, 5)]
		HexGrid.TERRAIN_LAKE:
			return ColdLook.SHORE_SNOW_CELLS[posmod(coord.x + coord.y, 2)]
	return ColdLook.get_snow_cell(texture_key)


func _get_motion() -> BoardMotion:
	if _motion == null:
		_motion = BoardMotion.new()
		_motion.finished.connect(func() -> void:
			queue_redraw()
			motion_finished.emit()
		)
		add_child(_motion)
	return _motion


## 생존 수치(저체온증 → 오염/감염 → 배고픔/갈증)에 따라 생존자 말 스프라이트 경로를 고른다.
static func get_player_piece_path(state: Node) -> String:
	if state == null or not is_instance_valid(state):
		return PLAYER_PIECE_PATH
	var body_temp_v: Variant = state.get("body_temp")
	if body_temp_v != null and float(body_temp_v) <= PLAYER_PIECE_COLD_THRESHOLD:
		return PLAYER_PIECE_COLD_PATH
	var infection_v: Variant = state.get("infection")
	if infection_v != null and int(infection_v) >= PLAYER_PIECE_INFECTION_THRESHOLD:
		return PLAYER_PIECE_INFECTED_PATH
	var hunger_v: Variant = state.get("hunger")
	var thirst_v: Variant = state.get("thirst")
	if (hunger_v != null and int(hunger_v) <= PLAYER_PIECE_HUNGER_THIRST_THRESHOLD) or (thirst_v != null and int(thirst_v) <= PLAYER_PIECE_HUNGER_THIRST_THRESHOLD):
		return PLAYER_PIECE_HUNGRY_PATH
	return PLAYER_PIECE_PATH


func _animate_player_move(from: Vector2i, to: Vector2i) -> void:
	if not motion_enabled:
		return
	if _is_walking and _motion != null and _motion.extend_player_move(to):
		return
	finish_motion()
	_get_motion().add_piece(from, to, _load_board_piece_texture(get_player_piece_path(_game_state)), null, hex_size * PLAYER_PIECE_SCALE, true)
	_announce_motion()


func _announce_motion() -> void:
	if is_motion_playing():
		queue_redraw()
		motion_started.emit()


func _try_player_move(target: Vector2i, wanted_landing: Vector2i = HexGrid.NO_LANDING) -> bool:
	_move_from = grid.player_coord
	var moved: bool = grid.try_move_to(target, _game_state, wanted_landing)
	_move_from = null
	return moved


## 갈 수 있는 칸이면 경로를 따라 간다. 판정을 먼저 끝내고, 말은 멈춘 칸까지 한 칸씩 뛰어 간다.
## 새 적, 이벤트, 큰 소음, 발자국을 만나면 그 칸에서 멈추고 남은 AP는 그대로 둔다.
func _start_walk(target: Vector2i) -> bool:
	var entry: Dictionary = grid.get_move_range(_game_state).get(target, {}) as Dictionary
	if entry.is_empty():
		var route: Dictionary = grid.find_crossing_to(target, _game_state)
		if not route.is_empty() and bool(route["crossing"]["has_route"]):
			return _try_player_move(route["river"], target)
		return _try_player_move(target) # 갈 수 없는 이유를 알린다
	finish_motion()
	var path: Array = entry["path"] as Array
	var steps: int = 0
	var reason: StringName = &""
	_is_walking = true
	for i: int in range(path.size()):
		var seen: Array[Vector2i] = _get_seen_enemy_coords()
		if not _try_player_move(path[i]):
			break
		steps += 1
		if grid.player_coord != path[i]: # 도중에 후퇴나 불러오기가 끼어들었다
			break
		if i + 1 < path.size():
			reason = _get_walk_stop_reason(seen, path[i + 1])
			if not reason.is_empty():
				break
	_is_walking = false
	if steps > 1 and not follow_player:
		_stop_focus_tween()
		_pan_smoothly_to(-axial_to_view_pixel(grid.player_coord, hex_size), maxf(PAN_SEC, _motion.get_player_move_sec() if _motion != null else 0.0))
	if not reason.is_empty():
		walk_stopped.emit(reason)
	return steps > 0


func _get_walk_stop_reason(seen: Array[Vector2i], next: Vector2i) -> StringName:
	if _get_seen_enemy_coords().any(func(coord: Vector2i) -> bool: return not seen.has(coord)):
		return &"enemy"
	if walk_guard.is_valid():
		var reason: StringName = walk_guard.call()
		if not reason.is_empty():
			return reason
	return &"blocked" if _interaction_locked or not grid.can_move_to(next, _game_state) else &""


func _get_seen_enemy_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for entry: Dictionary in grid.get_hostile_entities():
		if grid.get_visibility(entry["coord"]) == HexGrid.VisibilityState.VISIBLE:
			coords.append(entry["coord"])
	return coords


func _pan_smoothly_to(target: Vector2, sec: float = PAN_SEC) -> void:
	if motion_enabled and is_inside_tree():
		_focus_tween = create_tween()
		_focus_tween.tween_method(set_pan_offset, _pan_offset, target, sec).set_trans(Tween.TRANS_SINE)
	else:
		set_pan_offset(target)


func focus_player_tile() -> void:
	finish_motion()
	_is_pointer_down = false
	_is_dragging = false
	_active_touch_index = -1
	_has_selected_coord = grid != null and grid.has_tile(grid.player_coord)
	if _has_selected_coord:
		_selected_coord = grid.player_coord
	center_on_player()
	if _has_selected_coord:
		tile_selected.emit(get_tile_summary(_selected_coord))


## 캐릭터는 그대로 두고 화면만 그 칸으로 옮겨 선택한다.
func focus_coord(coord: Vector2i) -> bool:
	if grid == null or not grid.has_tile(coord):
		return false
	_cancel_pointer()
	_has_selected_coord = true
	_selected_coord = coord
	tile_selected.emit(get_tile_summary(coord))
	var target: Vector2 = -axial_to_view_pixel(coord - (grid.player_coord if follow_player else Vector2i.ZERO), hex_size)
	_pan_smoothly_to(target)
	return true


func has_selected_coord() -> bool:
	return _has_selected_coord and grid != null and grid.has_tile(_selected_coord)


func get_selected_coord() -> Vector2i:
	if has_selected_coord():
		return _selected_coord
	return grid.player_coord if grid != null else Vector2i.ZERO


## 현재 선택된 타일로 이동을 시도한다 (HUD [이동] 버튼 및 2단계 탭 공용).
func try_move_to_selected() -> bool:
	if grid == null:
		return false
	if _interaction_locked:
		move_rejected.emit(grid.player_coord, &"modal_locked")
		return false
	if not has_selected_coord() or _selected_coord == grid.player_coord:
		return false
	var moved: bool = _start_walk(_selected_coord)
	tile_selected.emit(get_tile_summary(_selected_coord))
	queue_redraw()
	return moved


func get_map_origin() -> Vector2:
	var base_origin: Vector2 = Vector2.ZERO
	if center_on_viewport and is_inside_tree():
		base_origin = get_viewport_rect().size * 0.5
	if follow_player and grid != null:
		return base_origin - axial_to_view_pixel(grid.player_coord, hex_size) + _pan_offset
	return base_origin + _pan_offset


## 30도 쿼터뷰 보드판 투영: pointy-top 축 좌표 논리는 유지하고 화면 Y축만 VIEW_Y_SCALE로 압축한다.
func axial_to_view_pixel(coord: Vector2i, radius: float = hex_size) -> Vector2:
	var p: Vector2 = HexGrid.axial_to_pixel(coord, radius)
	return Vector2(p.x, p.y * VIEW_Y_SCALE)


func view_pixel_to_axial(pixel: Vector2, radius: float = hex_size) -> Vector2i:
	return HexGrid.pixel_to_axial(Vector2(pixel.x, pixel.y / VIEW_Y_SCALE), radius)


func get_view_hex_corners(center: Vector2, radius: float) -> PackedVector2Array:
	var corners: PackedVector2Array = HexGrid.get_hex_corners(Vector2.ZERO, radius)
	for i: int in range(corners.size()):
		corners[i] = center + Vector2(corners[i].x, corners[i].y * VIEW_Y_SCALE)
	return corners


## 화면(여유 1칸 포함)에 걸치는 타일만 Y→X 오름차순으로 반환한다 (O(화면 칸 수)). 씬 트리 밖에서는 전체를 반환한다.
func get_visible_tile_coords() -> Array[Vector2i]:
	if grid == null:
		return []
	if not is_inside_tree():
		return grid.get_all_coords()
	var view_rect: Rect2 = get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var margin_x: float = hex_size * VIEW_CULL_MARGIN_IN_HEX_SIZE
	var margin_y: float = hex_size * VIEW_CULL_MARGIN_Y_IN_HEX_SIZE
	var draw_rect_px: Rect2 = view_rect.grow_individual(margin_x, margin_y, margin_x, margin_y)
	draw_rect_px.position -= get_map_origin()
	var step_y: float = 1.5 * hex_size * VIEW_Y_SCALE
	var step_x: float = hex_size * HexGrid.SQRT3
	if step_y <= 0.001 or step_x <= 0.001:
		return []
	var r_min: int = floori(draw_rect_px.position.y / step_y) - 1
	var r_max: int = ceili(draw_rect_px.end.y / step_y) + 1
	var visible_coords: Array[Vector2i] = []
	for r: int in range(r_min, r_max + 1):
		var half_r: float = 0.5 * float(r)
		var q_min: int = floori(draw_rect_px.position.x / step_x - half_r) - 1
		var q_max: int = ceili(draw_rect_px.end.x / step_x - half_r) + 1
		for q: int in range(q_min, q_max + 1):
			var c := Vector2i(q, r)
			if grid.has_tile(c) and draw_rect_px.has_point(axial_to_view_pixel(c, hex_size)):
				visible_coords.append(c)
	return visible_coords


func _filter_coords_in_view(coords: Array[Vector2i], view_rect: Rect2) -> Array[Vector2i]:
	var margin_x: float = hex_size * VIEW_CULL_MARGIN_IN_HEX_SIZE
	var margin_y: float = hex_size * VIEW_CULL_MARGIN_Y_IN_HEX_SIZE
	var draw_rect_px: Rect2 = view_rect.grow_individual(margin_x, margin_y, margin_x, margin_y)
	draw_rect_px.position -= get_map_origin()
	var visible_coords: Array[Vector2i] = []
	for coord: Vector2i in coords:
		if draw_rect_px.has_point(axial_to_view_pixel(coord, hex_size)):
			visible_coords.append(coord)
	return visible_coords


func pixel_to_coord(local_position: Vector2) -> Vector2i:
	return view_pixel_to_axial(local_position - get_map_origin(), hex_size)


func coord_to_pixel(coord: Vector2i) -> Vector2:
	return get_map_origin() + axial_to_view_pixel(coord, hex_size)


func handle_pointer_press(local_pos: Vector2) -> void:
	if _interaction_locked:
		_cancel_pointer()
		return
	_stop_focus_tween()
	_is_pointer_down = true
	_is_dragging = false
	_drag_start_pos = local_pos
	_drag_last_pos = local_pos


func handle_pointer_move(local_pos: Vector2) -> bool:
	if _interaction_locked:
		return false
	if _is_pointer_down:
		var threshold: float = maxf(1.0, drag_threshold_px)
		if not _is_dragging and local_pos.distance_to(_drag_start_pos) >= threshold:
			_is_dragging = true
		if _is_dragging:
			var delta: Vector2 = local_pos - _drag_last_pos
			_drag_last_pos = local_pos
			if delta != Vector2.ZERO:
				_pan_offset += delta
				queue_redraw()
			return true
		_drag_last_pos = local_pos
	return false


func handle_pointer_release(local_pos: Vector2) -> Dictionary:
	if _interaction_locked:
		_cancel_pointer()
		return {"action": &"locked", "dragged": false, "moved": false}
	if not _is_pointer_down:
		return {"action": &"none", "dragged": false, "moved": false}
	var was_dragging: bool = _is_dragging
	if not was_dragging and local_pos.distance_to(_drag_start_pos) >= maxf(1.0, drag_threshold_px):
		was_dragging = true
	_is_pointer_down = false
	_is_dragging = false
	_active_touch_index = -1
	if was_dragging:
		return {"action": &"drag", "dragged": true, "moved": false, "pan_offset": _pan_offset}
	if grid == null:
		return {"action": &"none", "dragged": false, "moved": false}
	for hit: Array in _status_hits: # [가운데, 반지름, 상태]
		if local_pos.distance_to(hit[0]) <= float(hit[1]) * 1.4:
			status_mark_tapped.emit(hit[2])
			return {"action": &"status", "dragged": false, "moved": false, "mark": hit[2]}
	return handle_tile_tap(pixel_to_coord(local_pos))


## 2단계 탭(two_step_tap_move=true) 처리: 1회 탭=선택+프리뷰, 이미 선택된 갈 수 있는 타일 재탭=경로를 따라 이동.
func handle_tile_tap(clicked_coord: Vector2i) -> Dictionary:
	if grid == null:
		return {"action": &"none", "dragged": false, "moved": false}
	if _interaction_locked:
		move_rejected.emit(grid.player_coord, &"modal_locked")
		return {"action": &"locked", "dragged": false, "moved": false, "coord": clicked_coord}
	if not grid.has_tile(clicked_coord):
		return {"action": &"none", "dragged": false, "moved": false, "coord": clicked_coord}

	var was_already_selected: bool = _has_selected_coord and _selected_coord == clicked_coord
	_has_selected_coord = true
	_selected_coord = clicked_coord
	tile_clicked.emit(clicked_coord)

	if two_step_tap_move:
		if was_already_selected and clicked_coord != grid.player_coord:
			var moved: bool = _start_walk(clicked_coord)
			tile_selected.emit(get_tile_summary(_selected_coord))
			queue_redraw()
			return {"action": &"move", "dragged": false, "moved": moved, "coord": clicked_coord}
		tile_selected.emit(get_tile_summary(_selected_coord))
		queue_redraw()
		return {"action": &"select", "dragged": false, "moved": false, "coord": clicked_coord}

	var moved_direct: bool = _start_walk(clicked_coord)
	tile_selected.emit(get_tile_summary(_selected_coord))
	queue_redraw()
	return {"action": &"move", "dragged": false, "moved": moved_direct, "coord": clicked_coord}


func _unhandled_input(event: InputEvent) -> void:
	if grid == null or not is_inside_tree():
		return
	if _interaction_locked or _unlocked_frame == Engine.get_process_frames():
		return

	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		var local_touch_pos: Vector2 = to_local(touch_event.position)
		if touch_event.pressed:
			if _active_touch_index == -1:
				_active_touch_index = touch_event.index
				handle_pointer_press(local_touch_pos)
		elif touch_event.index == _active_touch_index:
			handle_pointer_release(local_touch_pos)
		return

	if event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag
		if drag_event.index == _active_touch_index:
			handle_pointer_move(to_local(drag_event.position))
		return

	if event is InputEventMouseMotion:
		var motion_event: InputEventMouseMotion = event as InputEventMouseMotion
		if motion_event.device == InputEvent.DEVICE_ID_EMULATION or _active_touch_index != -1:
			return
		handle_pointer_move(to_local(motion_event.position))
		return

	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.device == InputEvent.DEVICE_ID_EMULATION or _active_touch_index != -1:
			return
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				handle_pointer_press(to_local(mouse_event.position))
			else:
				handle_pointer_release(to_local(mouse_event.position))


func _draw_tabletop_board_backdrop() -> void:
	if not show_tabletop_backdrop or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		return

	# 1) 따뜻한 나무 테이블 바탕 + 은은한 가로 나뭇결
	draw_rect(Rect2(Vector2.ZERO, vp), COLOR_TABLE_WOOD_BASE, true)
	var plank_step: float = maxf(36.0, vp.y / 14.0)
	var y_line: float = plank_step
	var plank_idx: int = 0
	while y_line < vp.y:
		var band_col: Color = Color(COLOR_TABLE_WOOD_GRAIN, 0.22 if plank_idx % 2 == 0 else 0.12)
		draw_rect(Rect2(0.0, y_line - plank_step, vp.x, plank_step * 0.48), band_col, true)
		draw_line(Vector2(0.0, y_line), Vector2(vp.x, y_line), Color(COLOR_TABLE_WOOD_DARK, 0.22), 1.2)
		y_line += plank_step
		plank_idx += 1

	# 2) 나무 테이블 위 크림색 양피지 맵 보드 + 이중 황동/우드 테두리
	var wood_margin: float = clampf(minf(vp.x, vp.y) * 0.022, 12.0, 22.0)
	var paper_rect: Rect2 = Rect2(Vector2(wood_margin, wood_margin), vp - Vector2(wood_margin * 2.0, wood_margin * 2.0))
	draw_rect(Rect2(paper_rect.position + Vector2(3.0, 5.0), paper_rect.size), Color(0.14, 0.08, 0.04, 0.34), true)
	draw_rect(paper_rect, COLOR_BOARD_PARCHMENT, true)

	# 양피지 가장자리 따뜻한 음영 띠
	var shade_w: float = clampf(minf(vp.x, vp.y) * 0.028, 12.0, 26.0)
	var shade_col: Color = Color(COLOR_PARCHMENT_SHADE, 0.62)
	draw_rect(Rect2(paper_rect.position, Vector2(paper_rect.size.x, shade_w)), shade_col, true)
	draw_rect(Rect2(Vector2(paper_rect.position.x, paper_rect.end.y - shade_w), Vector2(paper_rect.size.x, shade_w)), shade_col, true)
	draw_rect(Rect2(paper_rect.position, Vector2(shade_w, paper_rect.size.y)), shade_col, true)
	draw_rect(Rect2(Vector2(paper_rect.end.x - shade_w, paper_rect.position.y), Vector2(shade_w, paper_rect.size.y)), shade_col, true)

	# 기존 종이 질감 텍스처가 있으면 은은하게 얹어 크림 양피지 색감을 살린다
	if _backdrop_texture == null and ResourceLoader.exists(BACKDROP_TEXTURE_PATH):
		_backdrop_texture = load(BACKDROP_TEXTURE_PATH) as Texture2D
	if _backdrop_texture != null:
		var tex_size: Vector2 = _backdrop_texture.get_size()
		var source_size: Vector2 = paper_rect.size / maxf(paper_rect.size.x / tex_size.x, paper_rect.size.y / tex_size.y)
		draw_texture_rect_region(_backdrop_texture, paper_rect, Rect2((tex_size - source_size) * 0.5, source_size), Color(1.0, 1.0, 1.0, 0.14))

	# 외곽 우드 테두리 + 안쪽 얇은 황동 테두리 + 네 모서리 장식 + 황동 코너 브래킷
	draw_rect(paper_rect, COLOR_TABLE_WOOD_DARK, false, 3.0)
	var inner_rect: Rect2 = paper_rect.grow(-8.0)
	draw_rect(inner_rect, Color(COLOR_PARCHMENT_BORDER_BRASS, 0.68), false, 1.5)
	_draw_parchment_corner_ornaments(inner_rect)
	var b_len: float = clampf(wood_margin * 2.1, 24.0, 42.0)
	var b_thk: float = clampf(wood_margin * 0.78, 10.0, 16.0)
	for bc: Array in [
		[Vector2(0.0, 0.0), Vector2(1.0, 1.0)],
		[Vector2(vp.x, 0.0), Vector2(-1.0, 1.0)],
		[Vector2(0.0, vp.y), Vector2(1.0, -1.0)],
		[Vector2(vp.x, vp.y), Vector2(-1.0, -1.0)],
	]:
		var bo: Vector2 = bc[0] as Vector2
		var bd: Vector2 = bc[1] as Vector2
		var h_bar: Rect2 = Rect2(bo.x if bd.x > 0.0 else bo.x - b_len, bo.y if bd.y > 0.0 else bo.y - b_thk, b_len, b_thk)
		var v_bar: Rect2 = Rect2(bo.x if bd.x > 0.0 else bo.x - b_thk, bo.y if bd.y > 0.0 else bo.y - b_len, b_thk, b_len)
		draw_rect(h_bar, Color("#B8904D"), true)
		draw_rect(v_bar, Color("#B8904D"), true)
		draw_rect(h_bar, COLOR_TABLE_WOOD_DARK, false, 1.5)
		draw_rect(v_bar, COLOR_TABLE_WOOD_DARK, false, 1.5)
		var rp: Vector2 = bo + Vector2(b_thk * 0.5 * bd.x, b_thk * 0.5 * bd.y)
		draw_circle(rp, 3.0, COLOR_TABLE_WOOD_DARK)
		draw_circle(rp, 2.0, Color("#ECD184"))


func _draw_parchment_corner_ornaments(rect: Rect2) -> void:
	var arm: float = 28.0
	var line_col: Color = Color(COLOR_PARCHMENT_BORDER_BRASS, 0.58)
	var leaf_col: Color = Color(COLOR_PARCHMENT_BORDER_BRASS, 0.44)
	var corners: Array[Array] = [
		[rect.position, Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
		[Vector2(rect.end.x, rect.position.y), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
		[Vector2(rect.position.x, rect.end.y), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
		[rect.end, Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
	]
	for c: Array in corners:
		var pt: Vector2 = c[0] as Vector2
		var dx: Vector2 = c[1] as Vector2
		var dy: Vector2 = c[2] as Vector2
		var inset_pt: Vector2 = pt + (dx + dy) * 5.0
		draw_line(inset_pt, inset_pt + dx * arm, line_col, 1.4, true)
		draw_line(inset_pt, inset_pt + dy * arm, line_col, 1.4, true)
		var diag: Vector2 = (dx + dy).normalized()
		draw_circle(inset_pt + diag * 6.0, 2.5, leaf_col)
		draw_circle(inset_pt + dx * (arm * 0.65) + dy * 4.5, 2.2, leaf_col)
		draw_circle(inset_pt + dy * (arm * 0.65) + dx * 4.5, 2.2, leaf_col)


func _draw() -> void:
	var draw_start_usec: int = Time.get_ticks_usec()
	_golden_spots = []
	_update_cold_look()
	_draw_tabletop_board_backdrop()
	if grid == null:
		last_draw_usec = Time.get_ticks_usec() - draw_start_usec
		return

	var origin: Vector2 = get_map_origin()
	_ensure_hex_geom_cache()
	var coords: Array[Vector2i] = get_visible_tile_coords()
	# 씬 트리 안에서는 get_visible_tile_coords()가 r→q 순(화면 Y→X 오름차순)으로 반환하므로 정렬을 생략한다.
	if not is_inside_tree():
		coords = coords.duplicate()
		coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var pa: Vector2 = axial_to_view_pixel(a, hex_size)
			var pb: Vector2 = axial_to_view_pixel(b, hex_size)
			if not is_equal_approx(pa.y, pb.y):
				return pa.y < pb.y
			return pa.x < pb.x
		)

	var font: Font = ThemeDB.fallback_font
	var font_size: int = maxi(10, int(roundf(hex_size * 0.24)))
	var tile_cache: Array[Dictionary] = []

	# Pass 1: 빈틈없이 맞닿는 지형 베이스 타일 + 은은한 공용 헥스 경계선 (Y-Sort 오름차순)
	var fill_radius: float = hex_size + 0.75
	for coord: Vector2i in coords:
		var spec: Dictionary = _get_cached_tile_draw_spec(coord)
		var center: Vector2 = origin + axial_to_view_pixel(coord, hex_size)
		var fill_corners: PackedVector2Array = _translate_offsets(center, _cached_fill_offsets)
		var grid_corners: PackedVector2Array = _translate_offsets(center, _cached_grid_offsets)
		var visibility: HexGrid.VisibilityState = int(spec.get("visibility", HexGrid.VisibilityState.UNEXPLORED)) as HexGrid.VisibilityState
		var fill_color: Color = Color(spec.get("fill_color", COLOR_UNEXPLORED))

		var texture_key: StringName = &""
		draw_colored_polygon(fill_corners, fill_color)
		if visibility != HexGrid.VisibilityState.UNEXPLORED:
			var tile_terrain: StringName = grid.get_terrain(coord)
			# 연결된 강 타일(river_mask != 0)은 기존 S자 그림이 그려진 tile_river.png와 겹치지 않도록 평지 바탕 위에 연결 물줄기를 합성한다.
			var base_tex_terrain: StringName = HexGrid.TERRAIN_PLAIN if (tile_terrain == HexGrid.TERRAIN_RIVER and int(spec.get("river_mask", 0)) != 0) else tile_terrain
			texture_key = get_tile_variant_key(base_tex_terrain, coord)
			var tile_tex: Texture2D = get_tile_texture(texture_key)
			var lake_mask: int = _get_lake_neighbor_mask(coord) if tile_terrain == HexGrid.TERRAIN_LAKE else 0
			if lake_mask != 0 and tile_tex != null and get_tile_texture(LAKE_OPEN_KEY) != null:
				_draw_connected_lake(coord, center, fill_radius, lake_mask, visibility == HexGrid.VisibilityState.VISIBLE)
			elif tile_tex != null:
				var tex_tint: Color = Color.WHITE if visibility == HexGrid.VisibilityState.VISIBLE else Color(0.84, 0.80, 0.73, 1.0)
				draw_polygon(fill_corners, PackedColorArray([tex_tint]), _cached_fill_uvs, tile_tex)

		# 기본 헥스 선을 강/도로 아래에 먼저 가볍게 그려 강·도로가 타일 경계를 자연스럽게 통과하도록 한다.
		if not blend_edges:
			draw_polyline(_close_polygon(grid_corners), COLOR_BORDER_DEFAULT, 1.1, true)
		tile_cache.append({
			"coord": coord,
			"spec": spec,
			"center": center,
			"fill_corners": fill_corners,
			"grid_corners": grid_corners,
			"visibility": visibility,
			"texture_key": texture_key,
		})

	if blend_edges:
		TileBlend.draw(self, tile_cache, origin, fill_radius, VIEW_Y_SCALE, TILE_UV_SCALE)
		for item: Dictionary in tile_cache:
			draw_polyline(_close_polygon(item["grid_corners"] as PackedVector2Array), COLOR_BORDER_BLENDED, 1.1, true)

	_draw_snow_cover(tile_cache)

	# Pass 2: 연속 강물 및 평지 도로·다리 오버레이 (이미 Y 오름차순)
	for item: Dictionary in tile_cache:
		var seam_spec: Dictionary = item["spec"] as Dictionary
		var seam_visible: bool = int(item["visibility"]) == HexGrid.VisibilityState.VISIBLE
		for kind: StringName in [&"river", &"road"]:
			var known_mask: int = int(seam_spec["%s_mask" % kind]) & ~int(seam_spec["%s_fog_mask" % kind])
			_draw_edge_seams(item["center"] as Vector2, known_mask, kind, seam_visible)
	for item: Dictionary in tile_cache:
		var visibility: HexGrid.VisibilityState = int(item["visibility"]) as HexGrid.VisibilityState
		if visibility == HexGrid.VisibilityState.UNEXPLORED:
			continue
		var coord: Vector2i = item["coord"] as Vector2i
		var spec: Dictionary = item["spec"] as Dictionary
		var center: Vector2 = item["center"] as Vector2
		var fill_corners: PackedVector2Array = item["fill_corners"] as PackedVector2Array
		var is_vis_tile: bool = (visibility == HexGrid.VisibilityState.VISIBLE)
		var river_mask: int = int(spec.get("river_mask", 0))
		if river_mask != 0:
			_draw_connected_river(coord, center, fill_corners, origin, river_mask, is_vis_tile)
		if grid.is_bridge_tile(coord):
			_draw_bridge(center, fill_corners, grid.get_bridge_direction(coord), is_vis_tile)
		var road_mask: int = int(spec.get("road_mask", 0))
		if bool(spec.get("has_road", false)) and road_mask != 0:
			_draw_connected_road(coord, center, fill_corners, origin, road_mask, is_vis_tile)
		_draw_fog_continuation(center, int(spec["river_fog_mask"]), &"river")
		_draw_fog_continuation(center, int(spec["road_fog_mask"]), &"road")

	if is_motion_playing():
		_move_range = {}
		_move_range_dirty = true
	elif _move_range_dirty and not _is_dragging and (_focus_tween == null or not _focus_tween.is_running()):
		_move_range = grid.get_move_range(_game_state)
		_move_range_dirty = false

	# Pass 3: Fog of War · 통행 불가 해치 · 특수 테두리 · 지면 경로/흔적/화살표
	var y_sort_items: Array[Dictionary] = []
	for item: Dictionary in tile_cache:
		var coord: Vector2i = item["coord"] as Vector2i
		var spec: Dictionary = item["spec"] as Dictionary
		var center: Vector2 = item["center"] as Vector2
		var fill_corners: PackedVector2Array = item["fill_corners"] as PackedVector2Array
		var grid_corners: PackedVector2Array = item["grid_corners"] as PackedVector2Array
		var visibility: HexGrid.VisibilityState = int(item["visibility"]) as HexGrid.VisibilityState

		if visibility == HexGrid.VisibilityState.EXPLORED:
			draw_colored_polygon(fill_corners, COLOR_FOG_OVERLAY)
		elif visibility == HexGrid.VisibilityState.UNEXPLORED:
			draw_circle(center, maxf(1.8, hex_size * 0.04), Color(0.58, 0.50, 0.39, 0.22))

		# 통행 불가 지형 사선 해치 표시 (탐사/가시 상태에서만)
		if bool(spec.get("show_impassable_hatch", false)):
			_draw_impassable_hatch(center, visibility == HexGrid.VisibilityState.VISIBLE)

		var border_role: StringName = StringName(spec.get("border_role", &"default"))
		if border_role != &"default" and border_role != &"movable":
			var border_color: Color = Color(spec.get("border_color", COLOR_BORDER_DEFAULT))
			var border_width: float = float(spec.get("border_width", 1.5))
			draw_polyline(_close_polygon(grid_corners), border_color, border_width, true)

		# POI 미니어처·이벤트 토큰·마커는 Pass 4 Y-Sort 큐에 등록한다
		if visibility != HexGrid.VisibilityState.UNEXPLORED:
			var marker_alpha: float = 1.0 if visibility == HexGrid.VisibilityState.VISIBLE else 0.52
			y_sort_items.append({
				"y": center.y,
				"order": 10,
				"draw": _draw_tile_markers.bind(coord, center, visibility, marker_alpha, font, font_size),
			})

		if show_tile_labels and font != null and visibility != HexGrid.VisibilityState.UNEXPLORED:
			var label: String = _get_tile_label_text(coord)
			var text_color: Color = (
				Color(0.24, 0.17, 0.10, 0.94)
				if visibility == HexGrid.VisibilityState.VISIBLE
				else Color(0.36, 0.29, 0.20, 0.65)
			)
			var is_player_tile: bool = bool(spec.get("is_player_tile", false))
			var label_y_offset: float = hex_size * 0.48 if is_player_tile else font_size * 0.35
			draw_string(
				font,
				center + Vector2(-hex_size * 0.45, label_y_offset),
				tr(label),
				HORIZONTAL_ALIGNMENT_CENTER,
				hex_size * 0.9,
				maxi(9, font_size - (1 if is_player_tile else 0)),
				text_color
			)

	_draw_move_range(origin)

	# 선택한 칸은 주황 테두리 안쪽에 흰 링으로 표시한다. 캐릭터가 선 칸은 말이 있어 따로 두르지 않는다
	if _has_selected_coord and _selected_coord != grid.player_coord and grid.has_tile(_selected_coord):
		var sel_center: Vector2 = origin + axial_to_view_pixel(_selected_coord, hex_size)
		var sel_corners: PackedVector2Array = get_view_hex_corners(sel_center, hex_size * 0.86)
		draw_polyline(_close_polygon(sel_corners), COLOR_BORDER_SELECTED_EDGE, 5.0, true)
		draw_polyline(_close_polygon(sel_corners), COLOR_BORDER_SELECTED, 3.0, true)

	_draw_move_path(origin)
	_draw_danger_traces(origin)
	_collect_animal_trail(origin, y_sort_items)
	_collect_sightings(origin, y_sort_items)

	# GDD v0.3.6: 좀비·약탈꾼 예상 이동경로 화살표는 바닥 레이어에, 적 미니어처 말은 Y-Sort 큐에 등록한다
	_draw_enemy_expected_paths(origin, font, font_size, y_sort_items)
	_draw_noise_alert(origin, y_sort_items)

	# 플레이어 미니어처 말 및 동료 말도 Y-Sort 큐에 등록한다
	_status_hits.clear()
	if grid.has_tile(grid.player_coord) and not (is_motion_playing() and _motion.hides_player()):
		var player_pos: Vector2 = origin + axial_to_view_pixel(grid.player_coord, hex_size)
		var marks: Array[StringName] = grid.get_status_marks(grid.player_coord)
		var is_hidden: bool = marks.has(&"hidden") or marks.has(&"smoke")
		_collect_companions(player_pos, y_sort_items)
		y_sort_items.append({
			"y": player_pos.y,
			"order": 35,
			"draw": func() -> void:
				var p_piece_tex: Texture2D = _load_board_piece_texture(get_player_piece_path(_game_state))
				if p_piece_tex != null:
					_draw_board_miniature_piece(player_pos, p_piece_tex, null, hex_size * PLAYER_PIECE_SCALE, HIDDEN_PIECE_ALPHA if is_hidden else 1.0, true, true)
				else:
					_draw_piece_ground_shadow(player_pos, hex_size * 0.34, HIDDEN_PIECE_ALPHA if is_hidden else 1.0)
					_draw_piece_pedestal(player_pos, hex_size * 0.32, true, HIDDEN_PIECE_ALPHA if is_hidden else 1.0)
					draw_circle(player_pos + Vector2(0.0, -hex_size * 0.08), hex_size * 0.15, COLOR_PLAYER_INNER)
					draw_arc(player_pos + Vector2(0.0, -hex_size * 0.08), hex_size * 0.15, 0.0, TAU, 20, Color(0.38, 0.26, 0.14, 0.85), 1.4, true)
				if is_hidden:
					_draw_foot_grass(player_pos)
				_draw_status_marks(player_pos, marks)
		})

	# Pass 4: POI 미니어처·이벤트 토큰·유닛 말을 화면 Y 오름차순(Y-Sort)으로 그린다
	y_sort_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ay: float = float(a["y"])
		var by: float = float(b["y"])
		if not is_equal_approx(ay, by):
			return ay < by
		return int(a["order"]) < int(b["order"])
	)
	for sort_item: Dictionary in y_sort_items:
		(sort_item["draw"] as Callable).call()

	_update_golden_glint()

	# 이동하려고 고른 칸에도 같은 아이콘을 보여 준다
	if _has_selected_coord and _selected_coord != grid.player_coord and grid.has_tile(_selected_coord):
		_draw_status_marks(origin + axial_to_view_pixel(_selected_coord, hex_size), grid.get_status_marks(_selected_coord))

	if show_legend and font != null and is_inside_tree():
		_draw_compact_legend(font)
	_draw_approaching_enemy_cues(origin)
	_draw_horde_warning_arrow(origin)
	_draw_compass_pins(origin)
	_draw_quest_markers(origin, font)
	last_draw_usec = Time.get_ticks_usec() - draw_start_usec


## 시야 밖(안개 속) 타일에서 플레이어 쪽으로 울려 퍼지는 적의 소리 파동(((을 그린다. 숫자·배지는 표시하지 않는다.
func _draw_approaching_enemy_cues(origin: Vector2) -> void:
	if grid == null or not grid.has_method("get_approaching_enemy_cues"):
		return
	var cues: Array = grid.get_approaching_enemy_cues(4)
	if cues.is_empty():
		return
	var p_center: Vector2 = origin + axial_to_view_pixel(grid.player_coord, hex_size)
	for cue_v: Variant in cues:
		if not (cue_v is Dictionary):
			continue
		var cue: Dictionary = cue_v as Dictionary
		var coord_v: Variant = cue.get("coord", null)
		if not (coord_v is Vector2i):
			continue
		var tile_center: Vector2 = origin + axial_to_view_pixel(coord_v as Vector2i, hex_size)
		var to_player: Vector2 = p_center - tile_center
		if to_player.length_squared() < 0.001:
			continue
		var dir_vec: Vector2 = to_player.normalized()
		var ang: float = dir_vec.angle()
		var is_urgent: bool = bool(cue.get("is_urgent", false))
		var src: Vector2 = tile_center - dir_vec * (hex_size * 0.22)
		var base_col: Color = Color(0.88, 0.16, 0.12, 1.0) if is_urgent else Color(0.84, 0.24, 0.16, 1.0)
		var waves: Array = [
			[hex_size * 0.14, 0.62, 2.4, 0.92 if is_urgent else 0.78],
			[hex_size * 0.29, 0.68, 2.2, 0.80 if is_urgent else 0.66],
			[hex_size * 0.44, 0.72, 2.0, 0.64 if is_urgent else 0.50],
		]
		for w: Array in waves:
			var r: float = float(w[0])
			var half_span: float = float(w[1])
			var width: float = float(w[2])
			var alpha: float = float(w[3])
			draw_arc(src, r, ang - half_span, ang + half_span, 14, Color(0.98, 0.93, 0.84, alpha * 0.55), width + 1.8, true)
			draw_arc(src, r, ang - half_span, ang + half_span, 14, Color(base_col.r, base_col.g, base_col.b, alpha), width, true)


## 좀비 떼 예고 기간(D-3 ~ D-1) 동안 플레이어 기준 해당 방위 외곽에 은은한 경고 화살표를 그린다.
func _draw_horde_warning_arrow(origin: Vector2) -> void:
	if grid == null or horde_warning_dir < 0 or horde_warning_dir >= HexGrid.AXIAL_DIRECTIONS.size():
		return
	var p_center: Vector2 = origin + axial_to_view_pixel(grid.player_coord, hex_size)
	var dir_vec: Vector2 = axial_to_view_pixel(HexGrid.AXIAL_DIRECTIONS[horde_warning_dir], 1.0).normalized()
	var dist: float = hex_size * 2.65
	var tip: Vector2 = p_center + dir_vec * (dist + 16.0)
	var base: Vector2 = p_center + dir_vec * (dist - 10.0)
	var side: Vector2 = Vector2(-dir_vec.y, dir_vec.x)
	var col: Color = Color(0.84, 0.24, 0.16, 0.62)
	var edge: Color = Color(0.98, 0.86, 0.72, 0.72)
	var poly: PackedVector2Array = PackedVector2Array([tip, base + side * 12.0, base + dir_vec * 5.0, base - side * 12.0])
	draw_colored_polygon(poly, col)
	draw_polyline(_close_polygon(poly), edge, 1.5, true)


## 원거리 정찰로 얻은 나침반 단서(최대 2개)를 시야 외곽 방향에 작은 황동 화살표 핀으로 표시한다.
func _draw_compass_pins(origin: Vector2) -> void:
	if grid == null or not grid.has_method("get_compass_pins"):
		return
	var pins: Array = grid.get_compass_pins()
	if pins.is_empty():
		return
	var p_center: Vector2 = origin + axial_to_view_pixel(grid.player_coord, hex_size)
	var dist: float = hex_size * 2.25
	var brass_fill: Color = Color(0.82, 0.65, 0.28, 0.86)
	var brass_edge: Color = Color(0.28, 0.19, 0.08, 0.92)
	for pin_v: Variant in pins:
		if not (pin_v is Dictionary):
			continue
		var pin: Dictionary = pin_v as Dictionary
		var target_v: Variant = pin.get("coord", null)
		if not (target_v is Vector2i):
			continue
		var target_vec: Vector2 = axial_to_view_pixel((target_v as Vector2i) - grid.player_coord, 1.0)
		if target_vec.length_squared() < 0.001:
			continue
		var dir_vec: Vector2 = target_vec.normalized()
		var tip: Vector2 = p_center + dir_vec * (dist + 11.0)
		var base: Vector2 = p_center + dir_vec * (dist - 7.0)
		var side: Vector2 = Vector2(-dir_vec.y, dir_vec.x)
		var poly: PackedVector2Array = PackedVector2Array([tip, base + side * 7.5, base - side * 7.5])
		draw_colored_polygon(poly, brass_fill)
		draw_polyline(_close_polygon(poly), brass_edge, 1.4, true)
		draw_circle(base - dir_vec * 2.0, 3.0, brass_fill)


## 퀘스트(이어지는 이야기·엔딩 단서·정찰 나침반 핀)로 알려준 목표 타일 좌표를 중복 없이 돌려준다.
func get_quest_marker_coords() -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	if grid == null:
		return coords
	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.get("event_story") is Dictionary:
			for thread: Dictionary in EventStory.get_threads(_game_state):
				var tc: Variant = EventStory.get_thread_coord(thread)
				if tc is Vector2i and not grid.get_active_event_id(tc as Vector2i).is_empty() and not coords.has(tc):
					coords.append(tc as Vector2i)
		var evac: Variant = EndingSystem.get_target_coord(_game_state, "evac_coord")
		if evac is Vector2i and not coords.has(evac):
			coords.append(evac as Vector2i)
		var lab: Variant = EndingSystem.get_target_coord(_game_state, "lab_coord")
		if lab is Vector2i and not coords.has(lab):
			var lab_c: Vector2i = lab as Vector2i
			if not grid.has_tile(lab_c) or grid.get_visit_count(lab_c) <= 0:
				coords.append(lab_c)
	if grid.has_method("get_compass_pins"):
		for pin_v: Variant in grid.get_compass_pins():
			if pin_v is Dictionary and (pin_v as Dictionary).get("coord", null) is Vector2i:
				var pc: Vector2i = (pin_v as Dictionary)["coord"] as Vector2i
				if not coords.has(pc):
					coords.append(pc)
	return coords


## 퀘스트로 알려준 위치 위에 다가갈 때도 헷갈리지 않도록 황금 '?' 마커를 지속적으로 그린다.
func _draw_quest_markers(origin: Vector2, font: Font) -> void:
	var coords: Array[Vector2i] = get_quest_marker_coords()
	if coords.is_empty():
		return
	var ring_col: Color = Color(0.96, 0.78, 0.24, 0.78)
	var badge_bg: Color = Color(0.95, 0.74, 0.22, 0.96)
	var badge_edge: Color = Color(0.24, 0.14, 0.06, 0.96)
	var q_color: Color = Color(0.18, 0.10, 0.04, 1.0)
	var badge_r: float = clampf(hex_size * 0.24, 11.0, 18.0)
	var q_size: int = maxi(14, int(roundf(badge_r * 1.45)))
	for coord: Vector2i in coords:
		var center: Vector2 = origin + axial_to_view_pixel(coord, hex_size)
		# 타일 위 은은한 황금 원형 강조 링
		draw_arc(center, hex_size * 0.42, 0.0, TAU, 24, ring_col, 2.2, true)
		# 타일 상단에 떠 있는 황금 '?' 핀 배지
		var pin_center: Vector2 = center + Vector2(0.0, -hex_size * 0.48)
		var tail: PackedVector2Array = PackedVector2Array([
			pin_center + Vector2(-badge_r * 0.42, badge_r * 0.65),
			pin_center + Vector2(badge_r * 0.42, badge_r * 0.65),
			pin_center + Vector2(0.0, badge_r * 1.35),
		])
		draw_colored_polygon(tail, badge_bg)
		draw_polyline(_close_polygon(tail), badge_edge, 1.5, true)
		draw_circle(pin_center, badge_r, badge_bg)
		draw_arc(pin_center, badge_r, 0.0, TAU, 24, badge_edge, 2.0, true)
		if font != null:
			var t_size: Vector2 = font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1.0, q_size)
			var baseline: Vector2 = pin_center + Vector2(-t_size.x * 0.5, font.get_ascent(q_size) * 0.36)
			draw_string(font, baseline, "?", HORIZONTAL_ALIGNMENT_LEFT, -1.0, q_size, q_color)


## 발치를 가리는 풀잎 몇 가닥
func _draw_foot_grass(center: Vector2) -> void:
	for i: int in range(7):
		var x: float = (float(i) - 3.0) * hex_size * 0.09
		var base: Vector2 = center + Vector2(x, hex_size * (0.34 - 0.012 * absf(float(i) - 3.0)))
		var lean: float = hex_size * (0.05 if i % 2 == 0 else -0.04)
		draw_line(base, base + Vector2(lean, -hex_size * (0.20 if i % 3 == 0 else 0.14)), COLOR_GRASS, maxf(1.5, hex_size * 0.035), true)


## 칸의 오른쪽 위에 작은 동그라미 아이콘을 왼쪽으로 늘어놓는다.
func _draw_status_marks(center: Vector2, marks: Array[StringName]) -> void:
	var r: float = hex_size * STATUS_MARK_RADIUS
	for i: int in range(marks.size()):
		var at: Vector2 = center + Vector2(hex_size * 0.46 - float(i) * r * 2.1, -hex_size * 0.52)
		_status_hits.append([at, r, marks[i]])
		draw_circle(at, r, COLOR_STATUS_BACK)
		match marks[i]:
			&"noticed": # 눈
				var lid: PackedVector2Array = PackedVector2Array()
				for step: int in range(17):
					var t: float = TAU * float(step) / 16.0
					lid.append(at + Vector2(cos(t) * r * 0.72, sin(t) * r * 0.42))
				draw_polyline(lid, COLOR_STATUS_EYE, maxf(1.2, r * 0.16), true)
				draw_circle(at, r * 0.22, COLOR_STATUS_EYE)
			&"hidden", &"smoke": # 나뭇잎
				var tip: Vector2 = at + Vector2(r * 0.55, -r * 0.55)
				var stem: Vector2 = at + Vector2(-r * 0.55, r * 0.55)
				draw_colored_polygon(PackedVector2Array([stem, at + Vector2(-r * 0.38, -r * 0.22), at + Vector2(-r * 0.02, -r * 0.52), tip, at + Vector2(r * 0.52, r * 0.02), at + Vector2(r * 0.22, r * 0.38)]), COLOR_STATUS_LEAF)
				draw_line(stem, tip, COLOR_STATUS_BACK, maxf(1.0, r * 0.12), true)
			_: # 방패
				draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.55, -r * 0.55), at + Vector2(r * 0.55, -r * 0.55), at + Vector2(r * 0.5, r * 0.1), at + Vector2(0.0, r * 0.66), at + Vector2(-r * 0.5, r * 0.1)]), COLOR_STATUS_SHIELD)


## GDD v0.3.6: 맵에 표시될 가시 적(좀비·약탈꾼) 예상 이동경로 스펙을 반환한다.
func get_rendered_enemy_path_specs() -> Array[Dictionary]:
	if grid == null or not grid.has_method("get_all_enemy_expected_paths"):
		return []
	var origin: Vector2 = get_map_origin()
	var raw_entries: Array = grid.call("get_all_enemy_expected_paths", true) as Array
	var specs: Array[Dictionary] = []
	for item: Variant in raw_entries:
		if not (item is Dictionary):
			continue
		var entry: Dictionary = item as Dictionary
		var path_coords: Array = entry.get("path", []) as Array
		if path_coords.size() < 2:
			continue
		var points: PackedVector2Array = PackedVector2Array()
		for c_v: Variant in path_coords:
			if c_v is Vector2i:
				points.append(origin + axial_to_view_pixel(c_v as Vector2i, hex_size))
		if points.size() < 2:
			continue
		specs.append({
			"coord": entry.get("coord", Vector2i.ZERO),
			"entity": (entry.get("entity", {}) as Dictionary).duplicate(true),
			"path": path_coords.duplicate(),
			"points": points,
			"steps": points.size() - 1,
			"detects_player": bool(entry.get("detects_player", false)) or bool(entry.get("is_searching", false)),
		})
	return specs


## 소리가 난 칸의 물결 링(흔적을 따라온 적이면 없음) + 적이 있는 방향 화살표. 흔적을 따라온 적의 정확한 위치는 드러내지 않지만, 몰려오는 좀비는 시야 밖이어도 옅게 보여 준다.
func _draw_noise_alert(origin: Vector2, y_sort_items: Array[Dictionary]) -> void:
	if grid == null or not grid.noise_alert.has("source"):
		return
	var center: Vector2 = origin + axial_to_view_pixel(grid.noise_alert["source"] as Vector2i, hex_size)
	for ring_i: int in range(3 if bool(grid.noise_alert.get("is_noise", false)) else 0):
		var radius: float = hex_size * (0.72 + 0.26 * float(ring_i))
		var fade: float = 0.85 - 0.24 * float(ring_i)
		draw_set_transform(center, 0.0, Vector2(1.0, VIEW_Y_SCALE))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.97, 0.86, fade * 0.8), 4.5, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(COLOR_NOISE_ALERT, fade), 2.2, true)
		draw_set_transform(Vector2.ZERO)
	if grid.noise_alert.has("swarm"):
		for coord: Vector2i in grid.noise_alert["swarm"]:
			var ent: Dictionary = grid.get_hostile_entity_at(coord)
			if ent.is_empty():
				continue
			var enemy_pos: Vector2 = origin + axial_to_view_pixel(coord, hex_size)
			if grid.get_visibility(coord) != HexGrid.VisibilityState.VISIBLE and not (is_motion_playing() and _motion.hides_enemy(coord)):
				var type: String = str(ent.get("type", "zombie"))
				y_sort_items.append({
					"y": enemy_pos.y,
					"order": 24,
					"draw": _draw_board_miniature_piece.bind(enemy_pos, _load_board_piece_texture(_resolve_enemy_board_piece_path(type)), null, hex_size * ENEMY_PIECE_SCALE, SWARM_HIDDEN_ALPHA, false, true),
				})
			_draw_approach_arrow(center, enemy_pos - center)
	elif grid.noise_alert.has("enemy") and not grid.get_hostile_entity_at(grid.noise_alert["enemy"] as Vector2i).is_empty():
		_draw_approach_arrow(center, origin + axial_to_view_pixel(grid.noise_alert["enemy"] as Vector2i, hex_size) - center)


## 화살표 2개를 겹쳐 toward 쪽의 적이 center로 다가오는 방향을 나타낸다.
func _draw_approach_arrow(center: Vector2, toward: Vector2) -> void:
	if toward.length() < 1.0:
		return
	var dir: Vector2 = toward.normalized()
	var side: Vector2 = dir.orthogonal()
	for arrow_i: int in range(2):
		var tip: Vector2 = center + dir * hex_size * (1.36 + 0.26 * float(arrow_i))
		var tail: Vector2 = tip + dir * hex_size * 0.26
		var arrow: PackedVector2Array = PackedVector2Array([tip, tail + side * hex_size * 0.22, tail - dir * hex_size * 0.08, tail - side * hex_size * 0.22])
		draw_colored_polygon(arrow, Color(COLOR_NOISE_ALERT, 0.95 - 0.3 * float(arrow_i)))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(1.0, 0.97, 0.86, 0.9), 1.4, true)


## 유닛의 2칸 이동 경로를 붉은 점선 곡선 화살표로 그리는 헬퍼 (축 좌표 버전).
func draw_two_step_curved_arrow(
	from_coord: Vector2i,
	mid_coord: Vector2i,
	to_coord: Vector2i,
	color: Color = COLOR_ENEMY_PATH_CHASE
) -> void:
	var origin: Vector2 = get_map_origin()
	var pts: PackedVector2Array = PackedVector2Array([
		origin + axial_to_view_pixel(from_coord, hex_size),
		origin + axial_to_view_pixel(mid_coord, hex_size),
		origin + axial_to_view_pixel(to_coord, hex_size),
	])
	draw_unit_curved_dashed_path(pts, color)


## 유닛의 이동 경로(1칸·2칸 이상)를 아치형 점선 곡선 화살표로 그린다.
func draw_unit_curved_dashed_path(
	points: PackedVector2Array,
	color: Color = COLOR_ENEMY_PATH_CHASE,
	width: float = -1.0
) -> void:
	if points.size() < 2:
		return
	var shaft_w: float = width if width > 0.0 else maxf(2.6, hex_size * 0.068)
	var head_len: float = maxf(9.5, hex_size * 0.23)
	var head_half_w: float = maxf(5.2, hex_size * 0.135)
	var shadow_col: Color = Color(0.16, 0.08, 0.05, 0.55)
	var p_start: Vector2 = points[0]
	var p_end: Vector2 = points[points.size() - 1]
	var chord: Vector2 = p_end - p_start
	var chord_len: float = chord.length()
	if chord_len < 6.0:
		return

	# 제어점: 2칸 경로면 중간 칸을 자연스럽게 경유하며 살짝 아치형으로 띄우고, 1칸이면 위로 아치를 만든다.
	var ctrl: Vector2
	if points.size() >= 3:
		var mid: Vector2 = points[points.size() / 2]
		ctrl = mid * 1.4 - (p_start + p_end) * 0.2 + Vector2(0.0, -hex_size * 0.28)
	else:
		ctrl = (p_start + p_end) * 0.5 + Vector2(0.0, -maxf(hex_size * 0.26, chord_len * 0.18))

	var curve: PackedVector2Array = _sample_quad_bezier(p_start, ctrl, p_end, 28)
	# 출발·도착 말과 겹치지 않도록 양 끝을 소폭 트림한다.
	var trimmed: PackedVector2Array = _trim_polyline(curve, hex_size * 0.24, hex_size * 0.22)
	if trimmed.size() < 2:
		return

	var tip_pt: Vector2 = trimmed[trimmed.size() - 1]
	var prev_pt: Vector2 = trimmed[trimmed.size() - 2]
	var tip_dir: Vector2 = (tip_pt - prev_pt).normalized()
	if tip_dir.length_squared() < 0.001:
		tip_dir = chord / chord_len
	var dash_curve: PackedVector2Array = _trim_polyline(trimmed, 0.0, head_len * 0.60)
	if dash_curve.size() >= 2:
		_draw_dashed_polyline(dash_curve, shadow_col, shaft_w + 1.6, hex_size * 0.18, hex_size * 0.12, Vector2(1.0, 1.5))
		_draw_dashed_polyline(dash_curve, color, shaft_w, hex_size * 0.18, hex_size * 0.12, Vector2.ZERO)

	# 끝점 화살촉
	var perp: Vector2 = Vector2(-tip_dir.y, tip_dir.x)
	var base_center: Vector2 = tip_pt - tip_dir * head_len
	var tri_shadow: PackedVector2Array = PackedVector2Array([
		tip_pt + Vector2(1.0, 1.5),
		base_center + perp * head_half_w + Vector2(1.0, 1.5),
		base_center - perp * head_half_w + Vector2(1.0, 1.5),
	])
	var tri: PackedVector2Array = PackedVector2Array([
		tip_pt,
		base_center + perp * head_half_w,
		base_center - perp * head_half_w,
	])
	draw_colored_polygon(tri_shadow, shadow_col)
	draw_colored_polygon(tri, color)


func _trim_polyline(pts: PackedVector2Array, trim_start: float, trim_end: float) -> PackedVector2Array:
	if pts.size() < 2:
		return PackedVector2Array()
	var cum: PackedFloat32Array = PackedFloat32Array([0.0])
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
		cum.append(total)
	var d_from: float = trim_start
	var d_to: float = total - trim_end
	if d_to <= d_from + 2.0:
		return PackedVector2Array()
	var out: PackedVector2Array = PackedVector2Array()
	out.append(_sample_polyline_at_distance(pts, cum, d_from))
	for i: int in range(1, pts.size() - 1):
		if cum[i] > d_from and cum[i] < d_to:
			out.append(pts[i])
	out.append(_sample_polyline_at_distance(pts, cum, d_to))
	return out


func _sample_polyline_at_distance(pts: PackedVector2Array, cum: PackedFloat32Array, dist: float) -> Vector2:
	if dist <= 0.0:
		return pts[0]
	for i: int in range(1, pts.size()):
		if cum[i] >= dist:
			var seg: float = maxf(0.0001, cum[i] - cum[i - 1])
			return pts[i - 1].lerp(pts[i], (dist - cum[i - 1]) / seg)
	return pts[pts.size() - 1]


func _draw_dashed_polyline(
	pts: PackedVector2Array,
	color: Color,
	width: float,
	dash_len: float,
	gap_len: float,
	offset: Vector2 = Vector2.ZERO
) -> void:
	if pts.size() < 2:
		return
	var cum: PackedFloat32Array = PackedFloat32Array([0.0])
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
		cum.append(total)
	var period: float = maxf(4.0, dash_len + gap_len)
	var d: float = 0.0
	while d < total:
		var seg_end: float = minf(total, d + dash_len)
		if seg_end - d > 1.5:
			var seg_pts: PackedVector2Array = PackedVector2Array()
			seg_pts.append(_sample_polyline_at_distance(pts, cum, d) + offset)
			for i: int in range(1, pts.size() - 1):
				if cum[i] > d and cum[i] < seg_end:
					seg_pts.append(pts[i] + offset)
			seg_pts.append(_sample_polyline_at_distance(pts, cum, seg_end) + offset)
			draw_polyline(seg_pts, color, width, true)
		d += period


func _draw_enemy_expected_paths(origin: Vector2, font: Font, font_size: int, y_sort_items: Array[Dictionary]) -> void:
	if grid == null:
		return
	var specs: Array[Dictionary] = get_rendered_enemy_path_specs()
	for spec: Dictionary in specs:
		var points: PackedVector2Array = spec.get("points", PackedVector2Array()) as PackedVector2Array
		if points.size() < 2 or (is_motion_playing() and _motion.hides_enemy(spec["coord"])):
			continue
		var detects: bool = bool(spec.get("detects_player", false))
		var arrow_col: Color = COLOR_ENEMY_PATH_CHASE if detects else COLOR_ENEMY_PATH_PATROL
		var shadow_col: Color = Color(0.04, 0.05, 0.07, 0.80)

		_draw_enemy_destination_marker(points[points.size() - 1], arrow_col)
		# 2칸 이상(및 1칸) 이동 경로를 부드러운 점선 곡선 화살표로 그린다
		draw_unit_curved_dashed_path(points, arrow_col)
		for mid_i: int in range(1, points.size() - 1):
			draw_circle(points[mid_i], hex_size * 0.11, shadow_col)
			draw_circle(points[mid_i], hex_size * 0.08, arrow_col)

		# 출발 타일 적대 개체 미니어처 + 붉은 원형 받침대를 Y-Sort 큐에 등록한다
		var ent: Dictionary = spec.get("entity", {}) as Dictionary
		var start_coord: Vector2i = spec.get("coord", Vector2i.ZERO) as Vector2i
		var start_pos: Vector2 = origin + axial_to_view_pixel(start_coord, hex_size)
		var is_stuck: bool = grid.is_stuck_in_marsh(start_coord, ent)
		y_sort_items.append({
			"y": start_pos.y,
			"order": 30,
			"draw": _draw_board_enemy_token.bind(start_pos, ent, arrow_col, font, font_size, is_stuck),
		})

	# 경로가 막혀 예상 경로 화살표가 없는 가시 적대 개체도 누락 없이 Y-Sort 큐에 등록한다
	if grid.has_method("get_hostile_entities"):
		var drawn_coords: Dictionary = {}
		for spec_d: Dictionary in specs:
			drawn_coords[spec_d.get("coord", Vector2i.ZERO) as Vector2i] = true
		for h_entry: Dictionary in (grid.call("get_hostile_entities") as Array):
			var hc: Vector2i = h_entry.get("coord", Vector2i.ZERO) as Vector2i
			if drawn_coords.has(hc) or (is_motion_playing() and _motion.hides_enemy(hc)) or grid.get_visibility(hc) != HexGrid.VisibilityState.VISIBLE:
				continue
			var h_ent: Dictionary = h_entry.get("entity", {}) as Dictionary
			var h_pos: Vector2 = origin + axial_to_view_pixel(hc, hex_size)
			var h_stuck: bool = grid.is_stuck_in_marsh(hc, h_ent)
			y_sort_items.append({
				"y": h_pos.y,
				"order": 30,
				"draw": _draw_board_enemy_token.bind(h_pos, h_ent, COLOR_ENEMY_PATH_PATROL, font, font_size, h_stuck),
			})


## 이번 턴에 적이 멈추는 칸을 옅은 육각형과 테두리로 강조한다.
func _draw_enemy_destination_marker(center: Vector2, color: Color) -> void:
	var corners: PackedVector2Array = get_view_hex_corners(center, hex_size * 0.86)
	draw_colored_polygon(corners, Color(color, 0.16))
	draw_polyline(_close_polygon(corners), Color(color, 0.85), maxf(1.6, hex_size * 0.04), true)


## 구조 신호를 보낸 뒤 정해진 대피 지점인지 (엔딩: 군인 구출)
func _is_evac_coord(coord: Vector2i) -> bool:
	if _game_state == null or _game_state.get("ending_progress") == null:
		return false
	return EndingSystem.get_target_coord(_game_state, "evac_coord") == coord


func _get_evac_label() -> String:
	return str(_game_state.call("t", "ui.ending.evac", "대피", []))


## 시설 그림의 경로. 지도와 타일 정보창이 함께 쓴다.
## house는 힌트 없음/medicine에 기본 단일 파일(poi_house.png, poi_house_medicine.png)을 쓰고,
## food/tools 힌트 집과 cave·lab·nest·survivor_camp는 맵 시드와 칸으로 v4 변형을 골라 이어해도 같은 그림이 나온다.
static func get_poi_art_path(poi_type: StringName, map_seed: int, coord: Vector2i) -> String:
	var path: String = "res://art/miniatures/poi_%s" % poi_type
	if poi_type == HexGrid.POI_HOUSE:
		var house_hint: StringName = LootHint.get_hint(poi_type, map_seed, coord)
		if house_hint == LootHint.NONE:
			return path + ".png"
		if house_hint == LootHint.MEDICINE:
			return "%s_%s.png" % [path, house_hint]
		path += "_%s" % house_hint
	elif POI_ART_VARIANTS.has(poi_type):
		var hint: StringName = LootHint.get_hint(poi_type, map_seed, coord)
		if hint != LootHint.NONE:
			path += "_%s" % hint
	if POI_ART_VARIANTS.has(poi_type):
		var roll: int = hash([map_seed, coord.x, coord.y, "poi_variant"])
		path = TILE_VARIANT_FORMAT % [path, posmod(roll, int(POI_ART_VARIANTS[poi_type])) + 1]
	return path + ".png"


static func get_trader_art_path(trader: StringName, map_seed: int, coord: Vector2i) -> String:
	return get_poi_art_path(CAMP_ART, map_seed, coord) if trader == TradeSystem.CAMP else str(TradeSystem.ART_PATHS[trader])


## 이 칸에서 대표로 보여 줄 시설의 그림 경로. 시설이 없으면 빈 글자. 고르는 순서는 SiteInfo.describe와 같다.
static func get_site_art_path(hex_grid: HexGrid, coord: Vector2i, state: Node) -> String:
	var trader: StringName = TradeSystem.get_kind(hex_grid, coord)
	if hex_grid.get_poi_type(coord) != HexGrid.POI_NONE:
		return get_poi_art_path(hex_grid.get_poi_type(coord), hex_grid.map_seed, coord)
	if not trader.is_empty():
		return get_trader_art_path(trader, hex_grid.map_seed, coord)
	if hex_grid.nests.has(coord):
		return get_poi_art_path(NEST_ART, hex_grid.map_seed, coord)
	if EndingSystem.get_target_coord(state, "evac_coord") == coord:
		return EVAC_TOKEN
	return get_poi_art_path(CAMPFIRE_ART, hex_grid.map_seed, coord) if hex_grid.has_tile_campfire(coord) else ""


func _put_bounded_cache(cache: Dictionary, key: Variant, value: Variant, max_size: int) -> void:
	if max_size > 0 and cache.size() >= max_size and not cache.has(key):
		cache.erase(cache.keys()[0])
	cache[key] = value


func _load_board_piece_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _board_piece_texture_cache.has(path):
		return _board_piece_texture_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path)) # 아직 가져오기 전인 이미지
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_put_bounded_cache(_board_piece_texture_cache, path, tex, MAX_BOARD_PIECE_TEXTURE_CACHE)
	return tex


func _resolve_enemy_board_piece_path(ent_type: String) -> String:
	var key: String = ent_type.strip_edges().to_lower()
	if key == "raider" or key == "scavenger":
		return "res://art/enemies/piece_raider.png"
	if key == "pack_alpha":
		return "res://art/enemies/piece_alpha.png"
	if key == "feral_dog":
		return "res://art/enemies/piece_hound.png"
	if key == "infected_brute":
		return "res://art/enemies/piece_horde.png"
	if key == "armored_stalker":
		return "res://art/enemies/piece_seeker.png"
	return "res://art/enemies/piece_zombie.png"


## 함께 다니는 동료를 플레이어 말 옆에 작게 세운다. 전용 그림 파일이 없으면 다른 말을 빌려 쓴다.
func _collect_companions(player_pos: Vector2, y_sort_items: Array[Dictionary]) -> void:
	var members: Array = CompanionSystem.get_members(_game_state)
	for i: int in range(members.size()):
		var paths: Array = COMPANION_PIECES[members[i]["id"]]
		var tex: Texture2D = _load_board_piece_texture(paths[0])
		if tex == null:
			tex = _load_board_piece_texture(paths[1])
		var spot: Vector2 = COMPANION_SPOTS[i]
		var comp_pos: Vector2 = player_pos + Vector2(spot.x, spot.y * VIEW_Y_SCALE) * hex_size
		y_sort_items.append({
			"y": comp_pos.y,
			"order": 28,
			"draw": _draw_board_miniature_piece.bind(comp_pos, tex, null, hex_size * COMPANION_PIECE_SCALE, 1.0, true, true),
		})


## 말 바닥 그림자만 별도로 그린다 (받침대·말 본체와 분리).
func _draw_piece_ground_shadow(pos: Vector2, radius_x: float, alpha: float = 1.0) -> void:
	var shadow_center: Vector2 = pos + Vector2(0.0, radius_x * 0.44)
	draw_set_transform(shadow_center, 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, radius_x * 1.18, Color(0.10, 0.06, 0.03, 0.16 * alpha))
	draw_circle(Vector2.ZERO, radius_x * 0.96, Color(0.10, 0.06, 0.03, 0.24 * alpha))
	draw_set_transform(Vector2.ZERO)


## 시안 스타일 30도 쿼터뷰 입체 원형 받침대 (플레이어: 금색, 적·동물: 붉은색).
func _draw_piece_pedestal(pos: Vector2, radius_x: float, is_player: bool, alpha: float = 1.0) -> void:
	var top_col: Color = Color(PEDESTAL_GOLD_TOP if is_player else PEDESTAL_RED_TOP, alpha)
	var hi_col: Color = Color(PEDESTAL_GOLD_HIGHLIGHT if is_player else PEDESTAL_RED_HIGHLIGHT, 0.85 * alpha)
	var side_col: Color = Color(PEDESTAL_GOLD_SIDE if is_player else PEDESTAL_RED_SIDE, alpha)
	var ink_col: Color = Color(PEDESTAL_GOLD_INK if is_player else PEDESTAL_RED_INK, 0.92 * alpha)
	var thickness: float = maxf(3.0, radius_x * 0.22)
	var y_ratio: float = 0.44
	var top_center: Vector2 = pos + Vector2(0.0, radius_x * 0.16)
	var base_center: Vector2 = top_center + Vector2(0.0, thickness)

	# 원판 측면(두께)
	draw_set_transform(base_center, 0.0, Vector2(1.0, y_ratio))
	draw_circle(Vector2.ZERO, radius_x, side_col)
	draw_arc(Vector2.ZERO, radius_x, 0.0, PI, 24, ink_col, maxf(1.4, radius_x * 0.08), true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(top_center.x - radius_x, top_center.y, radius_x * 2.0, thickness), side_col, true)
	draw_line(top_center + Vector2(-radius_x, 0.0), base_center + Vector2(-radius_x, 0.0), ink_col, 1.3, true)
	draw_line(top_center + Vector2(radius_x, 0.0), base_center + Vector2(radius_x, 0.0), ink_col, 1.3, true)

	# 원판 윗면 + 내측 하이라이트 + 외곽 잉크선
	draw_set_transform(top_center, 0.0, Vector2(1.0, y_ratio))
	draw_circle(Vector2.ZERO, radius_x, top_col)
	draw_arc(Vector2.ZERO, radius_x * 0.84, 0.0, TAU, 28, hi_col, maxf(1.2, radius_x * 0.06), true)
	draw_arc(Vector2.ZERO, radius_x, 0.0, TAU, 32, ink_col, maxf(1.4, radius_x * 0.07), true)
	draw_set_transform(Vector2.ZERO)


## BoardMotion 점프 연출에서 말과 함께 들려 올라갈 금색/붉은 원형 받침대 텍스처를 생성·캐시한다.
func _get_pedestal_texture(is_player: bool) -> Texture2D:
	var key: StringName = &"player" if is_player else &"enemy"
	if _pedestal_texture_cache.has(key):
		return _pedestal_texture_cache[key] as Texture2D
	var size_px: int = 128
	var img: Image = Image.create_empty(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var top_col: Color = PEDESTAL_GOLD_TOP if is_player else PEDESTAL_RED_TOP
	var hi_col: Color = PEDESTAL_GOLD_HIGHLIGHT if is_player else PEDESTAL_RED_HIGHLIGHT
	var side_col: Color = PEDESTAL_GOLD_SIDE if is_player else PEDESTAL_RED_SIDE
	var ink_col: Color = PEDESTAL_GOLD_INK if is_player else PEDESTAL_RED_INK
	var cx: float = 64.0
	var cy_top: float = 52.0
	var rx: float = 48.0
	var ry: float = 21.0
	var thick: float = 10.0
	var cy_bot: float = cy_top + thick
	for y: int in range(size_px):
		for x: int in range(size_px):
			var dx: float = (float(x) - cx) / rx
			var dy_top: float = (float(y) - cy_top) / ry
			var dy_bot: float = (float(y) - cy_bot) / ry
			var d_top: float = dx * dx + dy_top * dy_top
			var d_bot: float = dx * dx + dy_bot * dy_bot
			var in_side_band: bool = absf(dx) <= 1.0 and float(y) >= cy_top and float(y) <= cy_bot
			if d_top <= 1.0:
				var col: Color = top_col
				if d_top >= 0.85:
					col = ink_col
				elif d_top >= 0.68 and d_top <= 0.78:
					col = top_col.lerp(hi_col, 0.75)
				img.set_pixel(x, y, col)
			elif d_bot <= 1.0 or in_side_band:
				var is_edge: bool = (absf(dx) >= 0.93 and in_side_band) or (d_bot >= 0.86 and float(y) >= cy_bot)
				img.set_pixel(x, y, ink_col if is_edge else side_col)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_pedestal_texture_cache[key] = tex
	return tex


func _draw_board_miniature_piece(
	pos: Vector2,
	piece_tex: Texture2D,
	ring_tex: Texture2D,
	piece_size: float,
	alpha: float = 1.0,
	is_player_piece: bool = false,
	use_pedestal: bool = true
) -> void:
	var tint: Color = Color(1.0, 1.0, 1.0, alpha)
	var ped_r: float = piece_size * 0.27
	# 1) 바닥 그림자 분리 렌더링
	_draw_piece_ground_shadow(pos, ped_r, alpha)
	# 2) 플레이어 금색 / 적·동물 붉은 원형 받침대 (ring_tex가 명시 지정되면 폴백 보조)
	# 말 그림에 받침대가 그려져 있으므로, 그림이 없을 때만 받침대를 그린다
	if use_pedestal and piece_tex == null:
		_draw_piece_pedestal(pos, ped_r, is_player_piece, alpha)
	elif ring_tex != null:
		var ring_w: float = piece_size * 0.72
		var ring_h: float = piece_size * 0.72
		var ring_rect: Rect2 = Rect2(pos.x - ring_w * 0.5, pos.y - ring_h * 0.34, ring_w, ring_h)
		draw_texture_rect(ring_tex, ring_rect, false, tint)
	# 3) 말 본체 피규어
	if piece_tex != null:
		var pw: float = piece_size * 0.88
		var ph: float = piece_size * 0.88
		var piece_rect: Rect2 = Rect2(pos.x - pw * 0.5, pos.y - ph * 0.72, pw, ph)
		draw_texture_rect(piece_tex, piece_rect, false, tint)


func _draw_board_enemy_token(
	pos: Vector2,
	ent: Dictionary,
	accent_col: Color,
	font: Font,
	font_size: int,
	is_stuck: bool = false
) -> void:
	var ent_type: String = str(ent.get("type", "zombie"))
	var e_piece_tex: Texture2D = _load_board_piece_texture(_resolve_enemy_board_piece_path(ent_type))
	if e_piece_tex != null and is_stuck:
		_draw_sinking_piece(pos, e_piece_tex)
	elif e_piece_tex != null:
		_draw_board_miniature_piece(pos, e_piece_tex, null, hex_size * ENEMY_PIECE_SCALE, 1.0, false, true)
	else:
		_draw_piece_ground_shadow(pos, hex_size * 0.30, 1.0)
		_draw_piece_pedestal(pos, hex_size * 0.28, false, 1.0)
		var badge_pos: Vector2 = pos + Vector2(0.0, -hex_size * 0.24)
		draw_circle(badge_pos, maxf(7.5, hex_size * 0.17), COLOR_ENEMY_TOKEN_BG)
		draw_arc(badge_pos, maxf(7.5, hex_size * 0.17), 0.0, TAU, 16, accent_col, 1.6, true)
		if font != null:
			var ent_label: String = str(ent.get("label", "적"))
			var short_mark: String = ent_label.substr(0, 1) if not ent_label.is_empty() else "적"
			_draw_shadowed_string(
				font,
				badge_pos + Vector2(-hex_size * 0.22, float(maxi(9, font_size - 2)) * 0.35),
				short_mark,
				HORIZONTAL_ALIGNMENT_CENTER,
				hex_size * 0.44,
				maxi(9, font_size - 2),
				accent_col
			)
	_draw_enemy_group_icons(pos, ent, font)


## 늪에 빠진 좀비: 말을 낮게 내리고 하반신을 진흙으로 덮는다.
func _draw_sinking_piece(pos: Vector2, piece_tex: Texture2D) -> void:
	var side: float = hex_size * ENEMY_PIECE_SCALE * 0.88
	var shown: float = 0.74 # 위에서부터 이만큼만 보인다
	draw_texture_rect_region(piece_tex, Rect2(pos.x - side * 0.5, pos.y - side * 0.48, side, side * shown), Rect2(Vector2.ZERO, piece_tex.get_size() * Vector2(1.0, shown)), Color(0.90, 0.92, 0.82))
	var mud_center: Vector2 = pos + Vector2(0.0, side * (shown - 0.50))
	for layer: Array in [[0.40, Color(0.30, 0.31, 0.19, 0.95)], [0.30, Color(0.42, 0.43, 0.27, 0.95)]]:
		var mud: PackedVector2Array = PackedVector2Array()
		for i: int in range(24):
			mud.append(mud_center + Vector2.from_angle(TAU * float(i) / 24.0) * Vector2(side, side * 0.36) * float(layer[0]))
		draw_colored_polygon(mud, layer[1])


## 한 칸에 적이 둘 이상이면 말 아래에 얼굴 아이콘을 늘어놓는다. 넷이 넘으면 4개와 +n으로 줄인다.
func _draw_enemy_group_icons(pos: Vector2, ent: Dictionary, font: Font) -> void:
	var members: Array[Dictionary] = HexGrid.get_entity_members(ent)
	if members.size() < 2:
		return
	var shown: int = mini(members.size(), GROUP_ICON_MAX)
	var radius: float = hex_size * 0.225
	var step: float = radius * 1.55
	var slots: int = shown + (1 if members.size() > shown else 0)
	var row_center: Vector2 = pos + Vector2(0.0, hex_size * 0.44)
	for i: int in range(slots):
		var center: Vector2 = row_center + Vector2((float(i) - float(slots - 1) * 0.5) * step, 0.0)
		draw_circle(center, radius * 1.14, Color(0.55, 0.36, 0.22))
		draw_circle(center, radius, Color(0.98, 0.95, 0.88))
		if i == shown:
			_draw_shadowed_string(font, center + Vector2(-radius, radius * 0.42), "+%d" % (members.size() - shown), HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, maxi(10, int(radius * 1.15)), Color(0.62, 0.16, 0.12))
			continue
		var portrait: Texture2D = _get_enemy_portrait(str(members[i].get("type", "")))
		if portrait != null:
			draw_texture_rect(portrait, Rect2(center - Vector2.ONE * radius * 0.92, Vector2.ONE * radius * 1.84), false)


## 말 그림과 같은 종류의 얼굴 (piece_zombie → portrait_zombie). 원본이 커서 밉맵이 있는 작은 그림으로 줄여 둔다.
func _get_enemy_portrait(ent_type: String) -> Texture2D:
	var path: String = _resolve_enemy_board_piece_path(ent_type).replace("piece_", "portrait_")
	var cache_key: String = path + "#small"
	if not _board_piece_texture_cache.has(cache_key):
		var source: Texture2D = _load_board_piece_texture(path)
		var image: Image = source.get_image() if source != null else null
		if image != null and image.is_compressed():
			image.decompress()
		if image != null and not image.is_empty():
			image.resize(96, 96, Image.INTERPOLATE_LANCZOS)
			image.generate_mipmaps()
		_put_bounded_cache(_board_piece_texture_cache, cache_key, ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null, MAX_BOARD_PIECE_TEXTURE_CACHE)
	return _board_piece_texture_cache[cache_key] as Texture2D


## GDD v0.3.5: 6방향 연결 비트마스크를 5종 모듈형 회전 오버레이 조각(cap/straight/curve_wide/curve_sharp/hub)과
## 60° 회전 단계(k = 0..5, deg_to_rad(60 * k + base_offset))로 분류한다.
static func get_modular_overlay_spec(mask: int, kind: StringName = &"river") -> Dictionary:
	var dirs: Array[int] = []
	for i: int in range(6):
		if (mask & (1 << i)) != 0:
			dirs.append(i)
	if dirs.is_empty():
		return {
			"shape": &"none",
			"rotation_step": 0,
			"step_rotation_deg": 0.0,
			"base_offset_deg": 0.0,
			"rotation_deg": 0.0,
			"rotation_rad": 0.0,
			"is_symmetric_hub": false,
			"dirs": dirs,
			"kind": kind,
		}

	var shape: StringName = &"hub"
	var step_k: int = 0
	var is_symmetric_hub: bool = false

	if dirs.size() == 1:
		shape = &"cap"
		step_k = _dir_to_rotation_step(dirs[0])
	elif dirs.size() == 2:
		var a: int = dirs[0]
		var b: int = dirs[1]
		var diff: int = (b - a + 6) % 6
		if diff == 3:
			shape = &"straight"
			step_k = _dir_to_rotation_step(a)
		elif diff == 1 or diff == 5:
			shape = &"curve_sharp"
			var sharp_base: int = a if diff == 1 else b
			step_k = _dir_to_rotation_step(sharp_base)
		else:
			shape = &"curve_wide"
			var wide_base: int = a if diff == 2 else b
			step_k = _dir_to_rotation_step(wide_base)
	else:
		shape = &"hub"
		var y_mask_even: int = (1 << 0) | (1 << 2) | (1 << 4)
		var y_mask_odd: int = (1 << 1) | (1 << 3) | (1 << 5)
		if mask == y_mask_even:
			step_k = 0
			is_symmetric_hub = true
		elif mask == y_mask_odd:
			step_k = 5
			is_symmetric_hub = true
		else:
			step_k = _dir_to_rotation_step(dirs[0])

	var base_offset_deg: float = OVERLAY_BASE_ROTATION_DEG
	var step_deg: float = 60.0 * float(step_k)
	var final_deg: float = step_deg + base_offset_deg
	return {
		"shape": shape,
		"rotation_step": step_k,
		"step_rotation_deg": step_deg,
		"base_offset_deg": base_offset_deg,
		"rotation_deg": final_deg,
		"rotation_rad": deg_to_rad(final_deg),
		"is_symmetric_hub": is_symmetric_hub,
		"dirs": dirs,
		"kind": kind,
	}


## 한 타일에 그릴 조각 목록 [{shape, rotation_deg}]. 연결된 방향마다 정확히 한 조각만 담당해 겹쳐 그리지 않는다.
## 중앙 매듭(hub)은 120° 간격 3방향일 때 쓰고, 그 밖의 3방향 이상은 끝단 조각 위에 직선·곡선 하나를 얹는다.
static func get_overlay_pieces(mask: int) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var spec: Dictionary = get_modular_overlay_spec(mask)
	var dirs: Array[int] = []
	dirs.assign(spec["dirs"] as Array)
	if dirs.is_empty():
		return pieces
	if dirs.size() <= 2 or bool(spec["is_symmetric_hub"]):
		pieces.append({"shape": spec["shape"], "rotation_deg": spec["rotation_deg"]})
		return pieces
	# 가장 곧게 이어지는 두 방향을 본선으로 삼는다
	var main_mask: int = 0
	var main_gap: int = 0
	for a: int in dirs:
		for b: int in dirs:
			var gap: int = mini(posmod(a - b, 6), posmod(b - a, 6))
			if gap > main_gap:
				main_gap = gap
				main_mask = (1 << a) | (1 << b)
	for d: int in dirs:
		if (main_mask & (1 << d)) == 0:
			pieces.append({"shape": &"cap", "rotation_deg": 60.0 * float(_dir_to_rotation_step(d)) + OVERLAY_BASE_ROTATION_DEG})
	pieces.append_array(get_overlay_pieces(main_mask))
	return pieces


static func _dir_to_rotation_step(dir_idx: int) -> int:
	# AXIAL_DIRECTIONS: 0=E(0°), 1=NE(300°=-60°), 2=NW(240°=-120°), 3=W(180°), 4=SW(120°), 5=SE(60°)
	return posmod(-dir_idx, 6)


static func _dir_to_angle_deg(dir_idx: int) -> float:
	# AXIAL_DIRECTIONS: 0=E(0°), 1=NE(-60°), 2=NW(-120°), 3=W(180°), 4=SW(120°), 5=SE(60°)
	const DIR_ANGLES: Array[float] = [0.0, -60.0, -120.0, 180.0, 120.0, 60.0]
	return DIR_ANGLES[posmod(dir_idx, 6)]


static func get_tile_draw_layer_order() -> Array[StringName]:
	return [&"base_fill", &"base_terrain", &"modular_overlay", &"fog_overlay", &"impassable_hatch", &"border", &"markers", &"labels"]


func get_overlay_texture_path(kind: StringName, shape: StringName) -> String:
	var kind_str: String = String(kind).strip_edges().to_lower()
	var shape_str: String = String(shape).strip_edges().to_lower()
	if kind_str.is_empty() or shape_str.is_empty():
		return ""
	var key: String = "%s_%s" % [kind_str, shape_str]
	if _overlay_texture_path_cache.has(key):
		return str(_overlay_texture_path_cache[key])
	var candidates: Array[String] = [
		"%s%s.png" % [OVERLAY_TEXTURE_DIR, TILE_VARIANT_FORMAT % [key, 1]],
		"%s%s.png" % [OVERLAY_TEXTURE_DIR, key],
		"%soverlay_%s.png" % [TILE_TEXTURE_DIR, key],
	]
	for path: String in candidates:
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			_overlay_texture_path_cache[key] = path
			return path
	_overlay_texture_path_cache[key] = ""
	return ""


func get_overlay_texture(kind: StringName, shape: StringName) -> Texture2D:
	var kind_str: String = String(kind).strip_edges().to_lower()
	var shape_str: String = String(shape).strip_edges().to_lower()
	if kind_str.is_empty() or shape_str.is_empty():
		return null
	var key: String = "%s_%s" % [kind_str, shape_str]
	if _overlay_texture_cache.has(key):
		return _overlay_texture_cache[key] as Texture2D
	var path: String = get_overlay_texture_path(kind, shape)
	var loaded: Texture2D = null
	if not path.is_empty():
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				loaded = res as Texture2D
		if loaded == null and FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_put_bounded_cache(_overlay_texture_cache, key, loaded, MAX_OVERLAY_TEXTURE_CACHE)
	return loaded


func _build_rotated_overlay_uvs(
	corners: PackedVector2Array,
	center: Vector2,
	radius: float,
	tex_size: Vector2,
	rotation_rad: float,
	kind: StringName = &"river"
) -> PackedVector2Array:
	var uvs: PackedVector2Array = PackedVector2Array()
	var safe_radius: float = maxf(1.0, radius)
	var tex_w: float = maxf(1.0, tex_size.x)
	var tex_h: float = maxf(1.0, tex_size.y)
	var is_cropped_sheet: bool = (tex_h > tex_w * 1.15)
	var uv_center: Vector2 = Vector2(0.5, 0.5)
	var sample_r_px: float = minf(tex_w, tex_h) * OVERLAY_SQUARE_UV_SCALE
	if is_cropped_sheet:
		# res://art/overlays/ 크롭 시트(494x604) 내부 헥스 중심과 외곽선 안쪽 안전 반경으로 클리핑해
		# 검은 헥스 프레임·하단 라벨 잔여물을 제거하고 종횡비를 유지한다.
		uv_center = Vector2(0.502, 0.528 if kind == &"river" else 0.516)
		sample_r_px = tex_w * 0.40
	var u_scale: float = sample_r_px / tex_w
	var v_scale: float = sample_r_px / tex_h
	for pt: Vector2 in corners:
		var local_norm: Vector2 = Vector2(pt.x - center.x, (pt.y - center.y) / VIEW_Y_SCALE) / safe_radius
		var rotated: Vector2 = local_norm.rotated(-rotation_rad)
		uvs.append(Vector2(
			clampf(uv_center.x + rotated.x * u_scale, 0.0, 1.0),
			clampf(uv_center.y + rotated.y * v_scale, 0.0, 1.0)
		))
	return uvs


func _draw_overlay_polygon(
	corners: PackedVector2Array,
	center: Vector2,
	tex: Texture2D,
	rotation_rad: float,
	tint: Color,
	kind: StringName
) -> void:
	var radius: float = hex_size + 0.75
	var uvs: PackedVector2Array = _build_rotated_overlay_uvs(corners, center, radius, tex.get_size(), rotation_rad, kind)
	draw_polygon(corners, PackedColorArray([tint]), uvs, tex)


func _try_draw_modular_overlay(
	center: Vector2,
	corners: PackedVector2Array,
	mask: int,
	kind: StringName,
	is_visible_tile: bool,
	coord: Vector2i
) -> bool:
	var pieces: Array[Dictionary] = get_overlay_pieces(mask)
	for piece: Dictionary in pieces:
		piece["shape"] = get_overlay_variant_key(kind, StringName(piece["shape"]), coord)
	for piece: Dictionary in pieces:
		if get_overlay_texture(kind, StringName(piece["shape"])) == null:
			return false
	var tint: Color = Color.WHITE if is_visible_tile else Color(0.68, 0.72, 0.78, 0.94)
	for piece: Dictionary in pieces:
		_draw_overlay_polygon(corners, center, get_overlay_texture(kind, StringName(piece["shape"])), deg_to_rad(float(piece["rotation_deg"])), tint, kind)
	return not pieces.is_empty()


## 강을 가로지르는 나무다리. overlays/bridge_wood.png(위아래로 놓인 그림)가 있으면 그것을, 없으면 널빤지를 직접 그린다.
func _draw_bridge(center: Vector2, corners: PackedVector2Array, dir_index: int, is_visible_tile: bool) -> void:
	if dir_index < 0:
		return
	var tint: Color = Color.WHITE if is_visible_tile else Color(0.68, 0.72, 0.78, 0.94)
	var tex: Texture2D = get_overlay_texture(&"bridge", &"wood")
	if tex != null:
		# 강 양안을 자연스럽게 잇는 크기(0.54배)로 축소하되 UV 반경도 함께 줄여 그림이 잘리지 않게 한다
		var bridge_scale: float = 0.54
		var bridge_corners: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in corners:
			bridge_corners.append(center + (pt - center) * bridge_scale)
		var rot_rad: float = deg_to_rad(60.0 * float(_dir_to_rotation_step(dir_index)) + OVERLAY_BASE_ROTATION_DEG)
		var uvs: PackedVector2Array = _build_rotated_overlay_uvs(bridge_corners, center, (hex_size + 0.75) * bridge_scale, tex.get_size(), rot_rad, &"bridge")
		draw_polygon(bridge_corners, PackedColorArray([tint]), uvs, tex)
		return
	var along_raw: Vector2 = Vector2.from_angle(deg_to_rad(_dir_to_angle_deg(dir_index))) * hex_size
	var side_raw: Vector2 = along_raw.orthogonal() * 0.21
	var along: Vector2 = Vector2(along_raw.x, along_raw.y * VIEW_Y_SCALE)
	var side: Vector2 = Vector2(side_raw.x, side_raw.y * VIEW_Y_SCALE)
	var ink: Color = COLOR_BRIDGE_INK * tint
	var line: float = maxf(1.0, hex_size * 0.018)
	draw_colored_polygon(PackedVector2Array([center - along * 0.52 - side, center + along * 0.52 - side, center + along * 0.52 + side, center - along * 0.52 + side]), Color(ink, 0.85))
	for i: int in range(BRIDGE_PLANKS):
		var from: Vector2 = center + along * lerpf(-0.52, 0.52, float(i) / BRIDGE_PLANKS)
		var to: Vector2 = center + along * lerpf(-0.52, 0.52, float(i + 1) / BRIDGE_PLANKS)
		var wide: Vector2 = side * (1.0 + 0.10 * float(posmod(i * 7, 3) - 1))
		var plank: PackedVector2Array = PackedVector2Array([from - wide, to - wide, to + wide, from + wide])
		draw_colored_polygon(plank, COLOR_BRIDGE_PLANKS[posmod(i * 5, COLOR_BRIDGE_PLANKS.size())] * tint)
		draw_polyline(_close_polygon(plank), ink, line, true)
	for rail: Vector2 in [side * 0.94, -side * 0.94]:
		draw_line(center - along * 0.56 + rail, center + along * 0.56 + rail, ink, line * 3.2, true)
		draw_line(center - along * 0.55 + rail, center + along * 0.55 + rail, COLOR_BRIDGE_RAIL * tint, line * 1.4, true)


func _sample_quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, steps: int = 10) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = maxi(2, steps)
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		var inv: float = 1.0 - t
		pts.append(p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t))
	return pts


## 이웃 타일과 맞닿는 변 중점에 짧은 이음새를 깐다. 변마다 한 번만(방향 0~2) 그리고, 조각은 그 위에 덮인다.
func _draw_edge_seams(center: Vector2, mask: int, kind: StringName, is_visible_tile: bool) -> void:
	var is_river: bool = kind == &"river"
	var c_out: Color = COLOR_RIVER_SEAM_BANK if is_river else COLOR_ROAD_SEAM_EDGE
	var c_in: Color = COLOR_RIVER_SEAM_WATER if is_river else COLOR_ROAD_SEAM_SURFACE
	var alpha: float = 1.0 if is_visible_tile else 0.70
	c_out.a *= alpha
	c_in.a *= alpha
	for i: int in range(3):
		if (mask & (1 << i)) == 0:
			continue
		var step: Vector2 = axial_to_view_pixel(HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		draw_line(center + step * 0.46, center + step * 0.54, c_out, hex_size * (0.36 if is_river else 0.24), true)
		draw_line(center + step * 0.46, center + step * 0.54, c_in, hex_size * (0.24 if is_river else 0.16), true)


## 길이 미발견 칸으로 이어질 때 그 칸 안쪽에 점점 옅어지는 점 3개를 찍는다. 실제로 끝난 길은 둥근 끝단만 보인다.
func _draw_fog_continuation(center: Vector2, fog_mask: int, kind: StringName) -> void:
	for i: int in range(6):
		if (fog_mask & (1 << i)) == 0:
			continue
		var step: Vector2 = axial_to_view_pixel(HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		for k: int in range(3):
			var col: Color = COLOR_FOG_RIVER_DOT if kind == &"river" else COLOR_FOG_ROAD_DOT
			col.a *= 1.0 - 0.28 * float(k)
			draw_circle(center + step * (0.56 + 0.085 * float(k)), hex_size * (0.075 - 0.012 * float(k)), col)


func _get_lake_neighbor_mask(coord: Vector2i) -> int:
	var mask: int = 0
	for i: int in range(HexGrid.AXIAL_DIRECTIONS.size()):
		if grid.get_terrain(coord + HexGrid.AXIAL_DIRECTIONS[i]) == HexGrid.TERRAIN_LAKE:
			mask |= 1 << i
	return mask


## 이어진 호수 칸: 물만 있는 그림을 깔고, 뭍과 맞닿은 변에만 기존 호수 그림의 물가를 안쪽으로 옅어지게 얹는다.
func _draw_connected_lake(coord: Vector2i, center: Vector2, radius: float, lake_mask: int, is_visible_tile: bool) -> void:
	var tint: Color = Color.WHITE if is_visible_tile else Color(0.84, 0.80, 0.73, 1.0)
	var clear: Color = Color(tint, 0.0)
	var corners: PackedVector2Array = get_view_hex_corners(center, radius)
	draw_polygon(corners, PackedColorArray([tint]), _build_hex_uvs(corners, center, radius), get_tile_texture(get_tile_variant_key(LAKE_OPEN_KEY, coord)))
	var shore_tex: Texture2D = get_tile_texture(get_tile_variant_key(HexGrid.TERRAIN_LAKE, coord))
	for i: int in range(corners.size()):
		if lake_mask & (1 << _get_edge_direction(corners, center, i)) != 0:
			continue
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 6]
		var fades_from: bool = lake_mask & (1 << _get_edge_direction(corners, center, (i + 5) % 6)) != 0
		var fades_to: bool = lake_mask & (1 << _get_edge_direction(corners, center, (i + 1) % 6)) != 0
		# 변을 따라 세 조각으로 나눠, 옆이 호수인 쪽 끝만 투명하게 풀어 준다
		var stops: Array[float] = [0.0, 0.3, 0.7, 1.0]
		var alphas: Array[Color] = [clear if fades_from else tint, tint, tint, clear if fades_to else tint]
		for k: int in range(3):
			var a: Vector2 = from.lerp(to, stops[k])
			var b: Vector2 = from.lerp(to, stops[k + 1])
			for ring: Array in [[1.0, 0.62, false], [0.62, 0.42, true]]:
				var quad: PackedVector2Array = PackedVector2Array([center.lerp(a, ring[0]), center.lerp(b, ring[0]), center.lerp(b, ring[1]), center.lerp(a, ring[1])])
				var inner_a: Color = clear if ring[2] else alphas[k]
				var inner_b: Color = clear if ring[2] else alphas[k + 1]
				draw_polygon(quad, PackedColorArray([alphas[k], alphas[k + 1], inner_b, inner_a]), _build_hex_uvs(quad, center, radius), shore_tex)


## 꼭짓점 i와 i+1 사이 변이 맞닿은 이웃의 AXIAL_DIRECTIONS 번호
func _get_edge_direction(corners: PackedVector2Array, center: Vector2, i: int) -> int:
	var mid: Vector2 = (corners[i] + corners[(i + 1) % 6]) * 0.5 - center
	var outward: Vector2 = Vector2(mid.x, mid.y / VIEW_Y_SCALE)
	var best: int = 0
	for d: int in range(1, 6):
		if outward.dot(HexGrid.axial_to_pixel(HexGrid.AXIAL_DIRECTIONS[d], 1.0)) > outward.dot(HexGrid.axial_to_pixel(HexGrid.AXIAL_DIRECTIONS[best], 1.0)):
			best = d
	return best


func _draw_connected_river(
	coord: Vector2i,
	center: Vector2,
	corners: PackedVector2Array,
	origin: Vector2,
	river_mask: int,
	is_visible_tile: bool
) -> void:
	var alpha: float = 1.0 if is_visible_tile else 0.72
	if _try_draw_modular_overlay(center, corners, river_mask, &"river", is_visible_tile, coord):
		return
	var bank_col: Color = COLOR_RIVER_BANK
	var flow_col: Color = COLOR_RIVER_FLOW
	var hi_col: Color = COLOR_RIVER_HIGHLIGHT
	bank_col.a *= alpha
	flow_col.a *= alpha
	hi_col.a *= alpha
	var bank_w: float = maxf(9.0, hex_size * 0.34)
	var flow_w: float = maxf(6.0, hex_size * 0.23)
	var hi_w: float = maxf(1.4, hex_size * 0.048)

	var mids: Array[Vector2] = []
	for i: int in range(HexGrid.AXIAL_DIRECTIONS.size()):
		if (river_mask & (1 << i)) == 0:
			continue
		var nb_center: Vector2 = origin + axial_to_view_pixel(coord + HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		mids.append(center.lerp(nb_center, 0.50))

	if mids.size() == 2:
		# 2방향 연결은 중심 제어점을 지나는 부드러운 2차 베지어 곡선으로 꺾임 없이 자연스럽게 잇는다.
		var curve: PackedVector2Array = _sample_quad_bezier(mids[0], center, mids[1], 12)
		draw_polyline(curve, bank_col, bank_w, true)
		draw_polyline(curve, flow_col, flow_w, true)
		draw_polyline(curve, hi_col, hi_w, true)
		return

	if mids.size() == 1:
		var pond_center: Vector2 = center.lerp(mids[0], 0.12)
		draw_circle(pond_center, bank_w * 0.62, bank_col)
		var cap_curve: PackedVector2Array = _sample_quad_bezier(pond_center, pond_center.lerp(mids[0], 0.5), mids[0], 8)
		draw_polyline(cap_curve, bank_col, bank_w, true)
		draw_circle(pond_center, flow_w * 0.58, flow_col)
		draw_polyline(cap_curve, flow_col, flow_w, true)
		draw_polyline(cap_curve, hi_col, hi_w, true)
		return

	# 3방향 이상 합류점: 중앙에서 각 변 중점까지 한 번씩만 잇는다
	for pass_spec: Array in [[bank_w, bank_col], [flow_w, flow_col]]:
		draw_circle(center, float(pass_spec[0]) * 0.55, pass_spec[1])
		for mid: Vector2 in mids:
			draw_line(center, mid, pass_spec[1], float(pass_spec[0]), true)


func _draw_connected_road(
	coord: Vector2i,
	center: Vector2,
	corners: PackedVector2Array,
	origin: Vector2,
	road_mask: int,
	is_visible_tile: bool
) -> void:
	var alpha: float = 1.0 if is_visible_tile else 0.68
	if _try_draw_modular_overlay(center, corners, road_mask, &"road", is_visible_tile, coord):
		return
	var edge_col: Color = COLOR_ROAD_EDGE
	var surf_col: Color = COLOR_ROAD_SURFACE
	edge_col.a *= alpha
	surf_col.a *= alpha
	var edge_w: float = maxf(5.0, hex_size * 0.16)
	var surf_w: float = maxf(2.8, hex_size * 0.095)

	var mids: Array[Vector2] = []
	for i: int in range(HexGrid.AXIAL_DIRECTIONS.size()):
		if (road_mask & (1 << i)) == 0:
			continue
		var nb_center: Vector2 = origin + axial_to_view_pixel(coord + HexGrid.AXIAL_DIRECTIONS[i], hex_size)
		mids.append(center.lerp(nb_center, 0.50))

	if mids.size() == 2:
		var curve: PackedVector2Array = _sample_quad_bezier(mids[0], center, mids[1], 10)
		draw_polyline(curve, edge_col, edge_w, true)
		draw_polyline(curve, surf_col, surf_w, true)
		return

	if mids.size() == 1:
		var end_curve: PackedVector2Array = _sample_quad_bezier(center, center.lerp(mids[0], 0.5), mids[0], 8)
		draw_circle(center, edge_w * 0.52, edge_col)
		draw_polyline(end_curve, edge_col, edge_w, true)
		draw_circle(center, surf_w * 0.50, surf_col)
		draw_polyline(end_curve, surf_col, surf_w, true)
		return

	for pass_spec: Array in [[edge_w, edge_col], [surf_w, surf_col]]:
		draw_circle(center, float(pass_spec[0]) * 0.52, pass_spec[1])
		for mid: Vector2 in mids:
			draw_line(center, mid, pass_spec[1], float(pass_spec[0]), true)


func _draw_impassable_hatch(center: Vector2, is_visible_tile: bool) -> void:
	var hatch_color: Color = COLOR_IMPASSABLE_HATCH if is_visible_tile else Color(0.06, 0.07, 0.10, 0.30)
	var span: float = hex_size * 0.36
	var offsets: Array[float] = [-hex_size * 0.18, 0.0, hex_size * 0.18]
	for off: float in offsets:
		draw_line(
			center + Vector2(-span + off * 0.5, span * 0.6 + off * 0.4),
			center + Vector2(span + off * 0.5, -span * 0.6 + off * 0.4),
			hatch_color,
			1.4,
			true
		)


## 캐릭터가 선 칸과 갈 수 있는 칸을 합친 영역의 바깥 변. 지도 원점 기준 두 점씩 돌려준다.
func get_move_range_edges(move_range: Dictionary = {}) -> Array[PackedVector2Array]:
	var edges: Array[PackedVector2Array] = []
	var region: Dictionary = (move_range if not move_range.is_empty() else grid.get_move_range(_game_state)).duplicate()
	if region.is_empty():
		return edges
	region[grid.player_coord] = true
	for coord: Vector2i in region:
		var center: Vector2 = axial_to_view_pixel(coord, hex_size)
		var corners: PackedVector2Array = get_view_hex_corners(center, hex_size)
		var flat_center: Vector2 = HexGrid.axial_to_pixel(coord, hex_size)
		for dir: Vector2i in HexGrid.AXIAL_DIRECTIONS:
			if region.has(coord + dir):
				continue
			var toward: Vector2 = HexGrid.axial_to_pixel(coord + dir, hex_size) - flat_center
			var side: int = posmod(roundi(rad_to_deg(toward.angle()) / 60.0), 6) # i번 변은 i번과 i+1번 꼭짓점 사이, 방향은 60도 * i
			edges.append(PackedVector2Array([corners[side], corners[(side + 1) % 6]]))
	return edges


## 갈 수 있는 범위는 바깥 테두리만 주황색으로 두른다. 옆 칸의 안개·그림에 덮이지 않게 모든 타일을 그린 뒤에 부른다.
func _draw_move_range(origin: Vector2) -> void:
	if _move_range.is_empty():
		return
	var edges: Array[PackedVector2Array] = get_move_range_edges(_move_range)
	var width: float = maxf(3.5, hex_size * 0.06)
	for pass_i: int in range(2):
		var line_color: Color = COLOR_BORDER_MOVABLE_EDGE if pass_i == 0 else COLOR_BORDER_MOVABLE
		var line_width: float = width + (2.0 if pass_i == 0 else 0.0)
		for edge: PackedVector2Array in edges:
			draw_line(origin + edge[0], origin + edge[1], line_color, line_width, true)
			if pass_i == 1:
				draw_circle(origin + edge[0], line_width * 0.5, line_color)
				draw_circle(origin + edge[1], line_width * 0.5, line_color)


## 고른 칸까지 밟을 길을 선으로 잇고, 끝에 드는 AP를 적는다.
func _draw_move_path(origin: Vector2) -> void:
	if not _has_selected_coord or not _move_range.has(_selected_coord):
		return
	var foot: Vector2 = origin + Vector2(0.0, hex_size * 0.22 * VIEW_Y_SCALE)
	var points: PackedVector2Array = PackedVector2Array([foot + axial_to_view_pixel(grid.player_coord, hex_size)])
	for coord: Vector2i in _move_range[_selected_coord]["path"]:
		points.append(foot + axial_to_view_pixel(coord, hex_size))
	var crossing: Dictionary = grid.get_river_crossing(_selected_coord, _game_state)
	if not crossing.is_empty() and bool(crossing.get("has_route", false)):
		var landing: Vector2i = crossing["landing"] as Vector2i
		if landing != _selected_coord:
			points.append(foot + axial_to_view_pixel(landing, hex_size))
	draw_polyline(points, Color.WHITE, maxf(6.0, hex_size * 0.13), true)
	draw_polyline(points, COLOR_BORDER_MOVABLE, maxf(3.5, hex_size * 0.07), true)
	draw_circle(points[-1], hex_size * 0.14, Color.WHITE)
	draw_circle(points[-1], hex_size * 0.09, COLOR_BORDER_MOVABLE)
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text: String = "%dAP" % int(_move_range[_selected_coord]["cost"])
	var text_size: int = maxi(18, int(hex_size * 0.30))
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var rect: Rect2 = Rect2(points[-1] + Vector2(-text_width * 0.5 - 7.0, hex_size * 0.20), Vector2(text_width + 14.0, float(text_size) * 1.25))
	draw_rect(rect, COLOR_MOVE_COST)
	draw_rect(rect, COLOR_BORDER_MOVABLE, false, 2.0)
	draw_string(font, rect.position + Vector2(7.0, float(text_size) * 0.98), text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, COLOR_MOVE_COST_TEXT)


func _draw_tile_markers(
	coord: Vector2i,
	center: Vector2,
	visibility: HexGrid.VisibilityState,
	alpha: float,
	font: Font,
	font_size: int
) -> void:
	# 이벤트 마커·미니어처 (시설·말이 있는 칸에서는 왼쪽 위로 비켜 그린다). 위험도 표시를 가리지 않게 먼저 그린다
	_draw_tile_event(coord, center, alpha, font)

	# 우상단 위험도 배지 (개발자 모드 전용. 안전 초록 / 보통 노랑 / 위험 빨강 + 고위험 경고 링)
	if show_risk_markers:
		var risk: StringName = grid.get_risk_level(coord)
		var risk_color: Color = _get_risk_color(risk)
		risk_color.a *= alpha
		var risk_pos: Vector2 = center + Vector2(hex_size * 0.36, -hex_size * 0.34)
		var badge_r: float = maxf(3.6, hex_size * 0.11)
		draw_circle(risk_pos, badge_r, Color(0.05, 0.06, 0.08, 0.90 * alpha))
		draw_circle(risk_pos, maxf(2.4, hex_size * 0.078), risk_color)
		if risk == HexGrid.RISK_HIGH:
			draw_arc(risk_pos, badge_r + 1.4, 0.0, TAU, 16, risk_color, 1.3, true)

	# POI 시설 미니어처 & 고갈 배지 + 캠프파이어 미니어처
	var poi_type: StringName = grid.get_poi_type(coord)
	var poi_short: String = grid.get_poi_short_label(coord)
	var is_depleted: bool = grid.is_tile_depleted(coord)
	var has_camp: bool = grid.has_method("has_tile_campfire") and bool(grid.call("has_tile_campfire", coord))
	if poi_type != HexGrid.POI_NONE:
		var poi_tex: Texture2D = _load_board_piece_texture(get_poi_art_path(poi_type, grid.map_seed, coord))
		if poi_tex != null:
			var is_small_poi: bool = grid.get_special_type(coord).is_empty()
			var p_sz: float = hex_size * (POI_TENT_PIECE_SCALE if poi_type == HexGrid.POI_TENT else POI_PIECE_SCALE if is_small_poi else SPECIAL_POI_PIECE_SCALE)
			var p_rect: Rect2 = Rect2(center.x - p_sz * 0.5, center.y - p_sz * 0.62, p_sz, p_sz)
			var p_alpha: float = alpha * (0.48 if is_depleted else 0.98)
			if not is_depleted:
				_draw_piece_outline(poi_tex, p_rect, Rect2(Vector2.ZERO, poi_tex.get_size()), alpha)
			draw_texture_rect(poi_tex, p_rect, false, Color(1.0, 1.0, 1.0, p_alpha))
	var trader: StringName = TradeSystem.get_kind(grid, coord)
	if has_camp and trader != TradeSystem.CAMP: # 캠프 그림에는 불이 들어 있다
		var camp_tex: Texture2D = _load_board_piece_texture(get_poi_art_path(CAMPFIRE_ART, grid.map_seed, coord))
		if camp_tex != null:
			var c_sz: float = hex_size * 0.86
			var c_offset: Vector2 = Vector2(hex_size * 0.34, hex_size * 0.16) if (coord == grid.player_coord or poi_type != HexGrid.POI_NONE) else Vector2.ZERO
			var c_rect: Rect2 = Rect2(center.x + c_offset.x - c_sz * 0.5, center.y + c_offset.y - c_sz * 0.58, c_sz, c_sz)
			draw_texture_rect(camp_tex, c_rect, false, Color(1.0, 1.0, 1.0, alpha))
	if not trader.is_empty():
		var trader_tex: Texture2D = _load_board_piece_texture(get_trader_art_path(trader, grid.map_seed, coord))
		if trader_tex != null:
			var t_sz: float = hex_size * TRADER_PIECE_SCALE[trader]
			var t_shift: Vector2 = Vector2.ZERO # 플레이어가 서 있으면 상인은 옆으로, 캠프는 뒤로 비켜 그린다
			if coord == grid.player_coord:
				t_shift = Vector2(0.50, 0.0) if trader == TradeSystem.MERCHANT else Vector2(0.0, -0.30)
			var t_rect: Rect2 = Rect2(center + t_shift * hex_size - Vector2(t_sz * 0.5, t_sz * 0.62), Vector2(t_sz, t_sz))
			_draw_piece_outline(trader_tex, t_rect, Rect2(Vector2.ZERO, trader_tex.get_size()), alpha)
			draw_texture_rect(trader_tex, t_rect, false, Color(1.0, 1.0, 1.0, alpha))
	if grid.nests.has(coord):
		var nest_tex: Texture2D = _load_board_piece_texture(get_poi_art_path(NEST_ART, grid.map_seed, coord))
		if nest_tex != null:
			var n_sz: float = hex_size * 1.30
			draw_texture_rect(nest_tex, Rect2(center.x - n_sz * 0.5, center.y - n_sz * 0.60, n_sz, n_sz), false, Color(1.0, 1.0, 1.0, alpha))
	if grid.get_tile_trap(coord) > 0:
		_draw_tile_trap(coord, center, alpha)
	if _is_evac_coord(coord):
		var evac_tex: Texture2D = _load_board_piece_texture(EVAC_TOKEN)
		if evac_tex == null:
			draw_arc(center, hex_size * 0.62, 0.0, TAU, 40, COLOR_PLAYER_OUTER, maxf(2.5, hex_size * 0.07), true)
		else:
			var evac_size: Vector2 = Vector2.ONE * hex_size * 1.30
			draw_texture_rect_region(evac_tex, Rect2(center - evac_size * Vector2(0.5, 0.58), evac_size), get_event_token_region(evac_tex))
		if font != null and show_piece_labels:
			_draw_shadowed_string(font, center + Vector2(-hex_size * 0.5, hex_size * 0.78), _get_evac_label(), HORIZONTAL_ALIGNMENT_CENTER, hex_size, maxi(12, font_size), COLOR_PLAYER_OUTER)
	if not grid.get_special_type(coord).is_empty(): # 그림이 커서 글자가 겹친다. 이름은 타일 정보에 나온다
		poi_short = ""
	if show_piece_labels and (not poi_short.is_empty() or is_depleted) and font != null:
		var badge_text: String = "고갈" if is_depleted else poi_short
		var badge_color: Color = Color(0.68, 0.70, 0.74, 0.85 * alpha) if is_depleted else Color(0.98, 0.93, 0.74, 0.96 * alpha)
		_draw_shadowed_string(
			font,
			center + Vector2(-hex_size * 0.30, -hex_size * 0.42),
			badge_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			hex_size * 0.60,
			maxi(9, font_size - 2),
			badge_color
		)

	# 우하단 재방문 카운터 (2회 이상 방문 타일)
	var visits: int = grid.get_visit_count(coord)
	if show_piece_labels and visits >= 2 and font != null:
		var visit_color: Color = Color(0.84, 0.86, 0.90, 0.82 * alpha)
		_draw_shadowed_string(
			font,
			center + Vector2(hex_size * 0.14, hex_size * 0.44),
			"v%d" % visits,
			HORIZONTAL_ALIGNMENT_RIGHT,
			hex_size * 0.34,
			maxi(8, font_size - 3),
			visit_color
		)


## 플레이어가 설치한 덫. 빈 칸이면 가운데에, 말이나 시설이 있으면 앞쪽에 작게 그린다.
func _draw_tile_trap(coord: Vector2i, center: Vector2, alpha: float) -> void:
	var token: Texture2D = get_event_token_texture(&"noise_trap")
	if token == null:
		draw_arc(center + Vector2(0.0, hex_size * 0.30), hex_size * 0.18, 0.0, TAU, 20, Color(0.36, 0.28, 0.20, alpha), maxf(2.0, hex_size * 0.05), true)
		return
	var is_shared: bool = coord == grid.player_coord or grid.get_poi_type(coord) != HexGrid.POI_NONE or grid.has_tile_campfire(coord) or not grid.get_tile_entity(coord).is_empty()
	var size: Vector2 = Vector2.ONE * hex_size * (0.56 if is_shared else 0.86)
	var trap_center: Vector2 = center + (Vector2(-hex_size * 0.36, hex_size * 0.36) if is_shared else Vector2.ZERO)
	draw_texture_rect_region(token, Rect2(trap_center - size * 0.5, size), get_event_token_region(token), Color(1.0, 1.0, 1.0, alpha))


## 토끼·사슴 발자국은 가장 최근에 찾은 칸에서 다음 칸 쪽으로만 그리고, 바로 앞까지 따라갔거나 덫에 걸리면 동물을 그린다.
## 보이지 않는 가까운 위험의 흔적 (발자국·해골 표지·오염 흔적)
func _draw_danger_traces(origin: Vector2) -> void:
	var traces: Dictionary = SpecialTiles.get_danger_traces(grid, grid.get_game_state())
	for coord: Vector2i in traces:
		var texture: Texture2D = _load_board_piece_texture("res://art/miniatures/trace_%s.png" % traces[coord])
		if texture == null:
			continue
		var center: Vector2 = origin + axial_to_view_pixel(coord, hex_size)
		var side: float = hex_size * 0.92
		draw_texture_rect(texture, Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), false)


## 시야에서 벗어난 적을 마지막으로 본 칸에 흐린 말로 남긴다. 지금 그 칸에 있다는 뜻이 아니므로 위협 고리와 이동 화살표는 그리지 않는다.
func _collect_sightings(origin: Vector2, y_sort_items: Array[Dictionary]) -> void:
	for coord: Vector2i in grid.sightings:
		var seen: Dictionary = SightingSystem.get_at(grid, coord)
		if seen.is_empty() or coord in (grid.noise_alert.get("swarm", []) as Array):
			continue
		var alpha: float = SIGHTING_ALPHA * (1.0 - 0.28 * float(seen["age"]))
		var pos: Vector2 = origin + axial_to_view_pixel(coord, hex_size)
		var tex: Texture2D = _load_board_piece_texture(_resolve_enemy_board_piece_path(str(seen["type"])))
		y_sort_items.append({
			"y": pos.y,
			"order": 22,
			"draw": _draw_board_miniature_piece.bind(pos, tex, null, hex_size * ENEMY_PIECE_SCALE, alpha, false, false),
		})


func _collect_animal_trail(origin: Vector2, y_sort_items: Array[Dictionary]) -> void:
	var trail: Dictionary = grid.animal_trail
	if trail.is_empty():
		return
	var path: Array[Vector2i] = trail["path"]
	var animal_coord: Vector2i = trail["caught"] if trail["caught"] != null else path[-1]
	if trail["caught"] == null and int(trail["found"]) < path.size() - 1:
		var from: Vector2 = origin + axial_to_view_pixel(path[int(trail["found"])], hex_size)
		var to: Vector2 = origin + axial_to_view_pixel(path[int(trail["found"]) + 1], hex_size)
		_draw_footprints(from, to, trail["species"])
	if trail["caught"] == null and int(trail["found"]) < path.size() - 2 or grid.get_visibility(animal_coord) == HexGrid.VisibilityState.UNEXPLORED:
		return
	var center: Vector2 = origin + axial_to_view_pixel(animal_coord, hex_size)
	var species: StringName = trail["species"]
	y_sort_items.append({
		"y": center.y,
		"order": 20,
		"draw": func() -> void:
			var piece: Texture2D = _load_board_piece_texture("res://art/enemies/piece_%s.png" % species)
			if piece != null:
				var side: float = hex_size * float(ANIMAL_PIECE_SCALE[species])
				var ped_r: float = hex_size * 0.36
				_draw_piece_ground_shadow(center, ped_r, 1.0)
				var feet: Vector2 = center + Vector2(0.0, hex_size * 0.14)
				draw_texture_rect(piece, Rect2(feet - Vector2(side * 0.5, side * ANIMAL_PIECE_FEET), Vector2(side, side)), false)
				return
			var token: Texture2D = get_event_token_texture(&"hunting_trail") # 동물 그림이 없을 때의 대체
			if token != null:
				var size: Vector2 = Vector2.ONE * hex_size * EVENT_TOKEN_SCALE
				draw_texture_rect_region(token, Rect2(center - size * 0.5, size), get_event_token_region(token))
	})


func _draw_footprints(from: Vector2, to: Vector2, species: StringName) -> void:
	var forward: Vector2 = (to - from).normalized()
	var side: Vector2 = forward.orthogonal()
	var prints: Array[Array] = [] # [위치, 방향, 길이, 폭]
	for i: int in range(FOOTPRINT_COUNT):
		var pos: Vector2 = from.lerp(to, lerpf(0.32, 0.72, float(i) / (FOOTPRINT_COUNT - 1)))
		# 토끼는 나란한 긴 뒷발과 그 뒤에 앞뒤로 놓인 작은 앞발, 사슴은 좌우로 엇갈리는 갈라진 발굽
		if species == &"rabbit":
			for foot: float in [-1.0, 1.0]:
				prints.append([pos + side * foot * hex_size * 0.06 + forward * hex_size * 0.05, forward, hex_size * 0.085, hex_size * 0.034])
				prints.append([pos + side * foot * hex_size * 0.018 - forward * hex_size * (0.115 + foot * 0.035), forward, hex_size * 0.03, hex_size * 0.026])
		else:
			var hoof: Vector2 = pos + side * hex_size * (0.07 if i % 2 == 0 else -0.07)
			for half: float in [-1.0, 1.0]:
				prints.append([hoof + side * half * hex_size * 0.038, forward.rotated(-half * 0.16), hex_size * 0.1, hex_size * 0.03])
	for mark: Array in prints: # 숲 위에서도 묻히지 않게 밝은 테두리를 먼저 깐다
		_draw_print(mark[0], mark[1], mark[2] + hex_size * 0.024, mark[3] + hex_size * 0.024, COLOR_FOOTPRINT_EDGE)
	for mark: Array in prints:
		_draw_print(mark[0], mark[1], mark[2], mark[3], COLOR_FOOTPRINT)


func _draw_print(pos: Vector2, forward: Vector2, half_length: float, half_width: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(10):
		var angle: float = TAU * float(i) / 10.0
		points.append(pos + forward * cos(angle) * half_length + forward.orthogonal() * sin(angle) * half_width)
	draw_colored_polygon(points, color)


## 새 이벤트는 token_<id>.png를 넣으면 나온다. 그림이 없으면 느낌표 마커로 그린다.
func get_event_token_texture(event_id: StringName) -> Texture2D:
	if event_id.is_empty():
		return null
	for dir_path: String in EVENT_TOKEN_DIRS:
		var tex: Texture2D = _load_board_piece_texture(dir_path + "token_%s.png" % event_id)
		if tex != null:
			return tex
	return null


## 토큰 그림에서 실제 물건이 있는 부분(픽셀)
func get_event_token_region(token: Texture2D) -> Rect2:
	return Rect2(EVENT_TOKEN_AREA.position * token.get_width(), EVENT_TOKEN_AREA.size * token.get_width())


## 이어지는 이벤트에 전용 미니어처가 없으면 앞선 이벤트의 것을 쓴다.
func _get_drawn_event_id(event_id: StringName) -> StringName:
	return event_id if get_event_token_texture(event_id) != null or EventStory.get_art_source(event_id).is_empty() else EventStory.get_art_source(event_id)


## 토큰 이미지가 있으면 활성은 미니어처 + 위협도 배지, 소진은 반투명 잔해로 그린다. 없거나 안개 속이면 기존 마커를 쓴다.
func _draw_tile_event(coord: Vector2i, center: Vector2, alpha: float, font: Font) -> void:
	var info: Dictionary = grid.get_tile_event_info(coord)
	var state: StringName = StringName(info["state"])
	var badge_pos: Vector2 = center + Vector2(-hex_size * 0.48, -hex_size * 0.28)
	var drawn_id: StringName = _get_drawn_event_id(StringName(info["id"]))
	var token: Texture2D = get_event_token_texture(drawn_id) if state == &"active" or state == &"consumed" else null
	if token == null:
		_draw_event_marker(info, badge_pos, alpha, font)
		return
	var is_shared: bool = coord == grid.player_coord or grid.get_poi_type(coord) != HexGrid.POI_NONE or not grid.get_tile_entity(coord).is_empty()
	var draw_size: Vector2 = Vector2.ONE * hex_size * (0.66 if is_shared else float(EVENT_TOKEN_SCALE_LARGE.get(drawn_id, EVENT_TOKEN_SCALE)))
	var token_center: Vector2 = center + (Vector2(-hex_size * 0.42, -hex_size * 0.12) if is_shared else Vector2.ZERO)
	var tint: Color = Color(0.62, 0.58, 0.52, 0.42 * alpha) if state == &"consumed" and not grid.has_well(coord) else Color(1.0, 1.0, 1.0, alpha)
	var token_rect: Rect2 = Rect2(token_center - draw_size * 0.5, draw_size)
	var token_region: Rect2 = get_event_token_region(token)
	if state == &"active":
		if info["id"] == HexGrid.GOLDEN_CHEST: # 멀리서도 눈에 띄는 금빛
			for ring: int in range(4):
				draw_circle(token_center, hex_size * (0.72 - 0.12 * ring), Color(1.0, 0.82, 0.28, 0.13 * alpha))
			_golden_spots.append(Vector3(token_center.x, token_center.y, alpha))
		_draw_piece_outline(token, token_rect, token_region, alpha)
	draw_texture_rect_region(token, token_rect, token_region, tint)
	if state == &"active":
		_draw_event_marker(info, badge_pos + (Vector2(0.0, -hex_size * 0.16) if is_shared else Vector2.ZERO), alpha, font, 0.72)


## 그림을 짙은 색으로 조금씩 밀어 그려 윤곽선을 만든다. 본 그림보다 먼저 부른다.
func _draw_piece_outline(texture: Texture2D, rect: Rect2, region: Rect2, alpha: float) -> void:
	var offset: float = maxf(1.2, hex_size * 0.028)
	for direction: Vector2 in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
		draw_texture_rect_region(texture, Rect2(rect.position + direction * offset, rect.size), region, Color(0.0, 0.0, 0.0, PIECE_OUTLINE_ALPHA * alpha))


## 타일 이벤트 마커: 활성(위협도 색 테두리 + !) / 안개 속 미확인(?) / 소진(반투명 잔해)
func _draw_event_marker(info: Dictionary, pos: Vector2, alpha: float, font: Font, size_ratio: float = 1.0) -> void:
	var state: StringName = StringName(info.get("state", &""))
	if state.is_empty():
		return
	var radius: float = maxf(6.5, hex_size * 0.19) * size_ratio
	if state == &"consumed":
		var debris: Color = Color(0.32, 0.27, 0.22, 0.50 * alpha)
		draw_circle(pos, radius * 0.86, Color(0.62, 0.57, 0.49, 0.28 * alpha))
		for seg: Array in [[-0.55, -0.45, 0.50, 0.50], [0.50, -0.50, -0.45, 0.55], [-0.65, 0.60, 0.65, 0.60]]:
			draw_line(pos + Vector2(seg[0], seg[1]) * radius, pos + Vector2(seg[2], seg[3]) * radius, debris, maxf(1.4, radius * 0.20), true)
		return
	var is_active: bool = state == &"active"
	var ring: Color = Color(0.50, 0.44, 0.36, 0.80 * alpha)
	var fill: Color = Color(0.86, 0.81, 0.71, 0.75 * alpha)
	if is_active:
		ring = _get_event_threat_color(StringName(info.get("threat", &"")))
		fill = COLOR_EVENT_HINT
		draw_circle(pos, radius * 1.55, Color(fill, 0.26))
		draw_circle(pos, radius * 1.22, Color(0.16, 0.11, 0.07, 0.92))
	draw_circle(pos, radius * (1.08 if is_active else 1.0), ring)
	draw_circle(pos, radius * 0.78, fill)
	if font != null:
		var mark_size: int = maxi(10, int(radius * 1.45))
		var mark_w: float = radius * 2.0
		draw_string(font, pos + Vector2(-radius, float(mark_size) * 0.36), "!" if is_active else "?", HORIZONTAL_ALIGNMENT_CENTER, mark_w, mark_size, Color(0.16, 0.10, 0.05, 1.0 if is_active else 0.75 * alpha))


func _get_event_threat_color(threat: StringName) -> Color:
	match threat:
		&"high":
			return COLOR_RISK_HIGH
		&"low":
			return COLOR_RISK_SAFE
	return COLOR_RISK_MEDIUM


func _get_risk_color(risk_level: StringName) -> Color:
	if risk_level == HexGrid.RISK_MEDIUM:
		return COLOR_RISK_MEDIUM
	if risk_level == HexGrid.RISK_HIGH:
		return COLOR_RISK_HIGH
	return COLOR_RISK_SAFE


func _draw_shadowed_string(
	font: Font,
	pos: Vector2,
	text: String,
	alignment: HorizontalAlignment,
	width: float,
	font_size: int,
	color: Color
) -> void:
	text = tr(text) # 직접 그리는 글자는 자동 번역이 걸리지 않는다
	var shadow_color: Color = COLOR_TEXT_SHADOW
	shadow_color.a *= color.a
	draw_string(font, pos + Vector2(1.0, 1.0), text, alignment, width, font_size, shadow_color)
	draw_string(font, pos, text, alignment, width, font_size, color)


func _draw_compact_legend(font: Font) -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	# v0.3.4: 좌하단 상태창·스탯창 및 우하단 액션창과 절대 겹치지 않도록 와이드 화면 하단 중앙 빈 여백에만 콤팩트 배치한다.
	if vp_size.x < 1120.0 or vp_size.y < 540.0:
		return
	var legend_w: float = minf(420.0, vp_size.x - 780.0)
	if legend_w < 240.0:
		return
	var legend_x: float = (vp_size.x - legend_w) * 0.5
	var legend_rect: Rect2 = Rect2(legend_x, vp_size.y - 30.0, legend_w, 20.0)
	draw_rect(legend_rect, Color(0.07, 0.08, 0.11, 0.72), true)
	draw_rect(legend_rect, Color(0.28, 0.32, 0.40, 0.75), false, 1.0)
	_draw_shadowed_string(
		font,
		legend_rect.position + Vector2(6.0, 14.0),
		"[주황테]이동 [빨간테]차단 [●]위험 [!]이벤트 [?]미확인 [×]소진",
		HORIZONTAL_ALIGNMENT_CENTER,
		legend_rect.size.x - 12.0,
		10,
		Color(0.84, 0.87, 0.92, 0.88)
	)


func get_tile_variant_count(terrain: StringName) -> int:
	return _count_variants("%stile_%s" % [TILE_TEXTURE_DIR, terrain])


func _count_variants(base_path: String) -> int:
	if not _tile_variant_count_cache.has(base_path):
		var count: int = 0
		while ResourceLoader.exists(TILE_VARIANT_FORMAT % [base_path, count + 1] + ".png"):
			count += 1
		_tile_variant_count_cache[base_path] = count
	return int(_tile_variant_count_cache[base_path])


# 칸 좌표와 맵 시드로만 고르므로 저장하고 이어해도 같은 그림이 나온다.
# 맞닿은 칸은 (q - r)을 3으로 나눈 나머지가 항상 달라서, 그림을 세 묶음으로 나누면 이웃끼리 겹치지 않는다.
func get_tile_variant_key(terrain: StringName, coord: Vector2i) -> StringName:
	var toned: StringName = StringName("%s_dry" % terrain) if _is_dry_highland(terrain, coord) else terrain
	var count: int = get_tile_variant_count(toned)
	if terrain == HexGrid.TERRAIN_FARMLAND and grid != null and count > 0:
		return StringName(TILE_VARIANT_FORMAT % [toned, _get_field_index(coord, count) + 1])
	return _pick_variant(toned, count, coord)


var _field_firsts: Dictionary = {} # 농지 칸 → 그 밭의 가장 앞 칸
var _field_firsts_key: Array = []


## 이어진 농지는 한 밭으로 보고 같은 작물을 그린다. 밭의 가장 앞 칸으로 작물을 고른다.
## 아직 만들지 않은 칸까지 시드로 따지므로, 지도가 넓어지거나 이어해도 작물이 바뀌지 않는다.
func _get_field_index(coord: Vector2i, count: int) -> int:
	var map_key: Array = [grid.map_seed, grid.is_terrain_clustered]
	if _field_firsts_key != map_key:
		_field_firsts_key = map_key
		_field_firsts.clear()
	if not _field_firsts.has(coord):
		var first: Vector2i = coord
		var field: Dictionary = {coord: true}
		var open: Array[Vector2i] = []
		if grid.is_field_ground(coord):
			open.append(coord)
		while not open.is_empty():
			for near: Vector2i in HexGrid.get_neighbors(open.pop_back()):
				if not field.has(near) and grid.is_field_ground(near):
					field[near] = true
					open.append(near)
					first = near if near < first else first
		for part: Vector2i in field:
			_field_firsts[part] = first
	var start: Vector2i = _field_firsts[coord]
	return posmod(hash([grid.map_seed, start.x, start.y, "field"]), count)


## 언덕과 산은 옆에 있는 땅과 비슷한 색으로 그린다. 황무지에 닿아 있거나, 황무지에 닿은 언덕·산과 이어져 있으면 흙빛이고 나머지는 풀빛이다.
func _is_dry_highland(terrain: StringName, coord: Vector2i) -> bool:
	if grid == null or not terrain in HIGHLAND_TERRAINS:
		return false
	for near: Vector2i in HexGrid.get_neighbors(coord):
		var near_terrain: StringName = grid.get_terrain(near)
		if near_terrain == HexGrid.TERRAIN_WASTELAND:
			return true
		if near_terrain in HIGHLAND_TERRAINS and HexGrid.get_neighbors(near).any(func(next: Vector2i) -> bool: return grid.get_terrain(next) == HexGrid.TERRAIN_WASTELAND):
			return true
	return false


func get_overlay_variant_key(kind: StringName, shape: StringName, coord: Vector2i) -> StringName:
	return _pick_variant(shape, _count_variants("%s%s_%s" % [OVERLAY_TEXTURE_DIR, kind, shape]), coord)


func _pick_variant(key: StringName, count: int, coord: Vector2i) -> StringName:
	if count == 0:
		return key
	var roll: int = hash([grid.map_seed if grid != null else 0, coord.x, coord.y, "tile_variant"])
	var index: int = posmod(roll, count)
	if count >= 3:
		var group: int = posmod(coord.x - coord.y, 3)
		index = group + 3 * posmod(roll, ceili(float(count - group) / 3.0))
	return StringName(TILE_VARIANT_FORMAT % [key, index + 1])


func get_tile_texture_path(terrain: StringName) -> String:
	if _tile_texture_path_cache.has(terrain):
		return str(_tile_texture_path_cache[terrain])
	var candidates: Array = [TILE_VARIANT_FORMAT % [terrain, 1]]
	candidates.append_array(TERRAIN_TEXTURE_FALLBACKS.get(terrain, [terrain]) as Array)
	for item: Variant in candidates:
		var key_str: String = String(item).strip_edges().to_lower()
		if key_str.is_empty():
			continue
		var path: String = "%stile_%s.png" % [TILE_TEXTURE_DIR, key_str]
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			_tile_texture_path_cache[terrain] = path
			return path
	_tile_texture_path_cache[terrain] = ""
	return ""


func get_tile_texture(terrain: StringName) -> Texture2D:
	if _tile_texture_cache.has(terrain):
		return _tile_texture_cache[terrain] as Texture2D
	var path: String = get_tile_texture_path(terrain)
	var loaded: Texture2D = null
	if not path.is_empty():
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				loaded = res as Texture2D
		if loaded == null and FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_put_bounded_cache(_tile_texture_cache, terrain, loaded, MAX_TILE_TEXTURE_CACHE)
	return loaded


func _build_hex_uvs(corners: PackedVector2Array, center: Vector2, radius: float, uv_scale: float = TILE_UV_SCALE) -> PackedVector2Array:
	var uvs: PackedVector2Array = PackedVector2Array()
	var safe_radius: float = maxf(1.0, radius)
	for pt: Vector2 in corners:
		var local: Vector2 = Vector2(pt.x - center.x, (pt.y - center.y) / VIEW_Y_SCALE) / safe_radius
		uvs.append(Vector2(
			clampf(0.5 + local.x * uv_scale, 0.0, 1.0),
			clampf(0.5 + local.y * uv_scale, 0.0, 1.0)
		))
	return uvs


func _get_tile_fill_color(coord: Vector2i, visibility: HexGrid.VisibilityState) -> Color:
	if visibility == HexGrid.VisibilityState.UNEXPLORED:
		return COLOR_UNEXPLORED

	var terrain: StringName = grid.get_terrain(coord)
	var base_color: Color = Color(TERRAIN_COLORS.get(terrain, Color(0.4, 0.4, 0.4, 1.0)))
	if visibility == HexGrid.VisibilityState.EXPLORED:
		return base_color.darkened(0.55)
	return base_color


func _close_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = points.duplicate()
	if not closed.is_empty():
		closed.append(closed[0])
	return closed


func _find_autoload_game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _bind_game_state(state: Node) -> void:
	_unbind_game_state()
	_game_state = state if (state != null and is_instance_valid(state)) else null
	if _game_state == null:
		return

	if _game_state.has_signal("ap_changed") and not _game_state.is_connected("ap_changed", _on_game_state_changed):
		_game_state.connect("ap_changed", _on_game_state_changed)
	if _game_state.has_signal("inventory_changed") and not _game_state.is_connected("inventory_changed", _on_game_state_changed):
		_game_state.connect("inventory_changed", _on_game_state_changed)
	if _game_state.has_signal("day_advanced") and not _game_state.is_connected("day_advanced", _on_game_state_changed):
		_game_state.connect("day_advanced", _on_game_state_changed)
	if _game_state.has_signal("vitals_changed") and not _game_state.is_connected("vitals_changed", _on_game_state_changed):
		_game_state.connect("vitals_changed", _on_game_state_changed)
	if _game_state.has_signal("victory_achieved") and not _game_state.is_connected("victory_achieved", _on_game_state_changed):
		_game_state.connect("victory_achieved", _on_game_state_changed)


func _unbind_game_state() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		_game_state = null
		return

	if _game_state.has_signal("ap_changed") and _game_state.is_connected("ap_changed", _on_game_state_changed):
		_game_state.disconnect("ap_changed", _on_game_state_changed)
	if _game_state.has_signal("inventory_changed") and _game_state.is_connected("inventory_changed", _on_game_state_changed):
		_game_state.disconnect("inventory_changed", _on_game_state_changed)
	if _game_state.has_signal("day_advanced") and _game_state.is_connected("day_advanced", _on_game_state_changed):
		_game_state.disconnect("day_advanced", _on_game_state_changed)
	if _game_state.has_signal("vitals_changed") and _game_state.is_connected("vitals_changed", _on_game_state_changed):
		_game_state.disconnect("vitals_changed", _on_game_state_changed)
	if _game_state.has_signal("victory_achieved") and _game_state.is_connected("victory_achieved", _on_game_state_changed):
		_game_state.disconnect("victory_achieved", _on_game_state_changed)
	_game_state = null


func _unbind_grid_signals() -> void:
	if grid == null:
		return
	if grid.player_moved.is_connected(_on_grid_player_moved):
		grid.player_moved.disconnect(_on_grid_player_moved)
	if grid.move_rejected.is_connected(_on_grid_move_rejected):
		grid.move_rejected.disconnect(_on_grid_move_rejected)
	if grid.visibility_changed.is_connected(_on_grid_state_changed):
		grid.visibility_changed.disconnect(_on_grid_state_changed)
	if grid.grid_changed.is_connected(_on_grid_state_changed):
		grid.grid_changed.disconnect(_on_grid_state_changed)


func _on_grid_state_changed() -> void:
	_invalidate_render_caches()
	queue_redraw()


func _on_grid_player_moved(coord: Vector2i) -> void:
	_has_selected_coord = true
	_selected_coord = coord
	_visited_coords[coord] = true
	_invalidate_render_caches()
	if _move_from != null:
		_animate_player_move(_move_from as Vector2i, coord)
	player_moved.emit(coord)
	tile_selected.emit(get_tile_summary(coord))
	queue_redraw()


func _on_grid_move_rejected(coord: Vector2i, reason: StringName) -> void:
	move_rejected.emit(coord, reason)
	queue_redraw()


func _on_game_state_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	_invalidate_render_caches()
	queue_redraw()
