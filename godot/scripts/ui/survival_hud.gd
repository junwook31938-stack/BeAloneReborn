class_name SurvivalHud
extends CanvasLayer
## BeAloneReborn 생존 HUD 오버레이 (좌상단 상태 패널 + 우상단 인벤토리/조작/로그 패널).
##
## 설계 원칙:
## - 좌상단·우상단에만 컴팩트 패널을 배치하고 중앙 영역은 MOUSE_FILTER_IGNORE로 비워
##   아래 HexMapView의 헥스 타일 클릭·호버를 가리지 않는다.
## - 최근 로그는 MAX_LOG_LINES(6줄)로 고정해 패널 크기가 커지지 않도록 유지한다.
## - GameState 시그널은 존재하는 것만 안전하게 연결하며, Autoload GameState가 없어도 크래시 나지 않는다.

const GameStateScript := preload("res://scripts/core/game_state.gd")
const PhraseTranslation = preload("res://scripts/core/phrase_translation.gd")
const CombatFx := preload("res://scripts/ui/combat_fx.gd")
const UserSettings := preload("res://scripts/ui/user_settings.gd")
const AudioManager := preload("res://scripts/ui/audio_manager.gd")
const StackLimits := preload("res://scripts/core/stack_limits.gd")
const RelicFanfare := preload("res://scripts/ui/relic_fanfare.gd")
const SwarmAlert := preload("res://scripts/ui/swarm_alert.gd")
const SILENT_LAYERS: Array[String] = ["MainMenuOverlayLayer", "InfoPopoverLayer"] # 열고 닫을 때 창 소리를 내지 않는 층
const PANEL_MARGIN: float = 14.0
const GAME_TITLE: String = "WildCamp"
const DIALOG_DIM_COLOR: Color = Color(0.24, 0.16, 0.08, 0.30) # 창 뒤에 까는 갈색 반투명 바탕
const COMBAT_ART_DIRS: Array[String] = ["res://art/ui/combat/", "res://art/combat/"] # 앞쪽 폴더를 먼저 찾는다
# 아이템 id -> 퀵 아이콘 (tools/slice_combat_kit.gd 가 만든다). 없는 아이템은 기존 아이콘을 쓴다.
const COMBAT_QUICK_ICONS: Dictionary = {
	"bandage": "bandage", "smoke_bomb": "smoke_bomb", "antibiotics": "pill_bottle", "painkiller": "pill_bottle",
	"medkit": "syringe", "canned_food": "canned_food", "ration_pack": "canned_food",
	"knife": "knife", "flare": "flare", "signal_flare": "flare", "syringe": "syringe", "grappling_hook": "rope_hook",
}
const COMBAT_CENTER_WIDTH: float = 360.0 # 전투 화면 가운데 판정판
const COMBAT_SIDE_WIDTH: float = 280.0 # 생존자 칸과 창 테두리, 칸 사이 여백
const COMBAT_PIECE_PX: float = 168.0 # 생존자 말의 기본 크기
const COMBAT_FIXED_HEIGHT: float = 440.0 # 전투 화면에서 말을 뺀 나머지(머리줄, 이름과 막대, 행동 창)의 높이
const COMBAT_UNIT_GROW: float = 1.35
const COMBAT_COMPANION_SCALE: float = 0.54 # 생존자 말에 대한 동료 말의 크기
const COMBAT_COMPANION_SPOTS: Dictionary = {"dog": [Vector2(-0.27, 0.20)], "person": [Vector2(-0.34, -0.12), Vector2(0.36, -0.04), Vector2(0.22, -0.24)]} # 생존자 말의 가운데에서 떨어진 거리(말 크기에 대한 비율)
const COMBAT_SLOT_MIN_WIDTH: float = 138.0 # 한 줄로 세울 때 적 한 명에게 필요한 폭
const COMBAT_CHIP_LIMIT: int = 3
const COMBAT_ACTION_HEIGHT: float = 88.0 # 이름 아래에 내용 한 줄이 들어가는 행동 버튼
const COMBAT_DEFENSE_ROW_LIMIT: int = 3 # 가운데 결과판에 따로 적는 적의 공격 수
# V2-19 발열: 턴제 화면이라 모바일은 30fps로 충분하다. 데스크톱의 Engine.max_fps는 건드리지 않는다.
const MOBILE_MAX_FPS: int = 30
const MOBILE_BACKGROUND_MAX_FPS: int = 5
# 시험용. 일부 Android 기기에서 화면이 깜빡인 사례가 있어 실기기 확인 전에는 켜지 않는다.
const MOBILE_LOW_PROCESSOR_MODE: bool = false
const MENU_SLICE_DIR: String = "res://art/ui/slices/" # 버튼, 기록판, 아이콘, 로고는 tools/art/menu_kit.py 가 만든다
const MENU_SUB_MIN_FONT_SIZE: int = 14 # 메뉴 버튼의 긴 설명이 아이콘과 겹칠 때만 여기까지 줄인다
const MENU_ICON_COLOR: Color = Color(0.25, 0.15, 0.08) # 흰 모양 아이콘에 입히는 색
const TITLE_FONT_DIR: String = "res://art/ui/fonts/" # tools/art/title_font.py 가 만든다
const TITLE_BADGE_PATH: String = MENU_SLICE_DIR + "logo_badge.png"
const TITLE_LOGO_PATH: String = "res://assets/ui/WildCamp_Title_Logo_Silhouette.png"
# 로고 원본(1344x756)에서 장식 테두리를 뺀 엠블럼 영역 (비율)
const TITLE_LOGO_REGION: Rect2 = Rect2(0.115, 0.125, 0.765, 0.75)
## 양피지 지도 위에 사각형 배경 없이 얹히도록 종이색을 투명하게 뺀다. 육각 엠블럼 안쪽은 불투명하게 유지한다.
const TITLE_LOGO_SHADER: String = """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float paper = distance(c.rgb, vec3(0.975, 0.945, 0.86));
	float ink = smoothstep(0.05, 0.22, paper);
	vec2 p = abs(UV - vec2(0.5, 0.5));
	float hex_y = mix(0.355, 0.185, clamp(p.x / 0.168, 0.0, 1.0));
	float inside = step(p.x, 0.168) * step(p.y, hex_y);
	float corner = step(0.19, p.x) * step(UV.y, 0.205); // 우상단 모서리의 육각 장식선 제외
	COLOR = vec4(c.rgb, c.a * max(ink * (1.0 - corner), inside));
}
"""
# 이벤트 그림(16:9). 가장자리까지 채운 그림이라 자르지 않고 그대로 쓴다
const EVENT_VIGNETTE_DIR: String = "res://assets/events/"
const EVENT_VIGNETTES: Dictionary = {
	&"supply_cache": "vignette_supply_cache_chest.png",
	&"noise_trap": "vignette_bear_trap_snare.png",
	&"radio_clue": "vignette_field_radio_map.png",
	&"abandoned_car": "vignette_abandoned_car_wreck.png",
	&"checkpoint": "vignette_roadblock_barricade.png",
	&"hunting_trail": "vignette_animal_hunting_trail.png",
	&"hunt": "vignette_animal_hunting_trail.png",
	&"tracker_event": "vignette_tracker_event.png", # 장화 자국을 쫓는 두 사람. 소리를 듣고 온 적은 종 그림을 쓴다
	&"shrine_camp": "vignette_abandoned_campsite.png",
	&"well_spring": "vignette_old_stone_well.png",
	&"signal_flare": "vignette_signal_flare_box.png",
	&"survivor_group": "vignette_survivor_group.png",
	&"lab_research": "vignette_lab_research.png",
	&"mutation": "vignette_mutation.png",
	&"companion_quarrel": "vignette_survivor_group.png",
	&"companion_camp": "vignette_abandoned_campsite.png",
	&"quarantine_crate": "vignette_airdrop_relief_crate.png",
}
const RELIC_TIER_COLORS: Dictionary = {&"common": UiThemeB.COLOR_GOLD_DARK, &"rare": Color("2f6690"), &"legendary": Color("b5480f")}
const RELIC_ICON_DIR: String = "res://art/relics/" # 그림이 없으면 별표로 보여 준다
const AMMO_ITEM_ID: String = "ammo_box"
const TRAP_ITEM_ID: String = "snare"
const TRAP_DEFAULT_USES: int = 4
const NO_COORD: Vector2i = Vector2i(999999, 999999)
const NO_TRADE: Vector2i = Vector2i(-1, -1)
const LEFT_PANEL_WIDTH: float = 392.0
const RIGHT_PANEL_WIDTH: float = 310.0
const COMBAT_POPUP_WIDTH: float = 360.0
const RESULT_POPUP_WIDTH: float = 960.0 # 게임 오버·승리·전투 결과 창: 가로로 넓혀 버튼이 화면 밖으로 밀리지 않게 한다
const RESULT_COLUMN_MAX_LINES: int = 10
const END_WINDOW_WIDTH: float = 1060.0 # 게임 오버·승리 요약 창: 왼쪽 40% 그림, 오른쪽 60% 기록
const END_ART_WIDTH_RATIO: float = 0.4
const END_BADGE_ICON_SIZE: float = 34.0
## 전투 후 정비 3택: 가방 칸과 AP를 쓰지 않고 바로 적용된다.
const MAINTENANCE_COVER_TRACKS: StringName = &"cover_tracks"
const MAINTENANCE_FIRST_AID: StringName = &"first_aid"
const MAINTENANCE_SALVAGE: StringName = &"salvage"
const MAINTENANCE_IDS: Array[StringName] = [MAINTENANCE_COVER_TRACKS, MAINTENANCE_FIRST_AID, MAINTENANCE_SALVAGE]
const MAINTENANCE_TRACES: int = 2
const LIST_DRAG_DEADZONE: int = 8 # 이보다 많이 움직이면 누른 것이 아니라 끈 것으로 본다
const TRACES_POPOVER_WIDTH: float = 640.0
const DAY_POPOVER_WIDE_WIDTH: float = 1040.0 # 동료가 있을 때 두 단으로 나눈 날짜 창
const SLEEP_POPOVER_WIDTH: float = 470.0
const SITE_POPOVER_WIDTH: float = 420.0
const TILE_SITE_MIN_HEIGHT: float = 52.0 # 설명 두 줄
const SANITY_POPOVER_WIDTH: float = 520.0
const MAINTENANCE_TRAIL_RADIUS: int = 3
const MAINTENANCE_HP: int = 6
const MAINTENANCE_DURABILITY: int = 1
const MAINTENANCE_MATERIAL_ID: String = "scrap_metal"
const STORY_LINES: int = 4 # 날짜 창에 적는 이야기 수. 더 많으면 창이 화면을 넘는다
const EVENT_ART_WIDTH_RATIO: float = 0.5 # 이벤트 창 그림의 화면 대비 최대 폭과 높이
const EVENT_ART_HEIGHT_RATIO: float = 0.5
const EVENT_ART_LONG_TEXT_CUT: float = 0.06 # 설명에 사정이 한 줄 더 붙으면 그림을 조금 줄여 자리를 낸다
const EVENT_ART_MANY_RATIO: float = 0.33 # 선택지가 넷 이상이면 그림을 줄여 선택지 칸을 넓힌다
const EVENT_CHOICE_MIN_HEIGHT: float = 50.0
const EVENT_DISABLED_ALPHA: float = 0.45
const EVENT_RESULT_ITEM_ICON: float = 56.0
const BACKPACK_POPUP_WIDTH: float = 620.0
const DEATH_WARNING_POPUP_WIDTH: float = 520.0
const DEATH_WARNING_SECONDS: float = 4.0 # 생명 위협 알림이 떠 있는 시간
const NOISE_AMBUSH_COUNT: int = 2 # 소음 이벤트에서 들켰을 때 한꺼번에 덮치는 좀비 수
const DISCOVERY_NOTICE_SECONDS: float = 7.0 # 발견 알림은 버튼을 누를 시간을 더 준다
const FIRST_GUIDE_SECONDS: float = 14.0 # 따라 할 행동이 없는 안내(물건, 흔적, 적)는 이만큼 보인 뒤 사라진다
const FIRST_GUIDE_WIDTH: float = 440.0
const FIRST_GUIDE_COMBAT_WIDTH: float = 560.0
const NOTICE_READ_SECONDS: float = 2.5 # 이보다 짧게 보이고 다른 창에 가려진 알림은 창이 닫힌 뒤 다시 띄운다
# 생명 위협 알림의 [바탕색, 테두리색]
const DANGER_COLORS: Dictionary = {
	"hp": [Color(0.99, 0.80, 0.76), Color(0.76, 0.24, 0.20)],
	"hunger": [Color(1.0, 0.87, 0.64), Color(0.78, 0.45, 0.12)],
	"thirst": [Color(0.77, 0.90, 0.99), Color(0.18, 0.46, 0.70)],
	"stress": [Color(0.90, 0.84, 0.98), Color(0.47, 0.33, 0.68)],
	"body_temp": [Color(0.78, 0.94, 0.92), Color(0.14, 0.50, 0.52)],
}
const REFERENCE_VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const MIN_FONT_SIZE: int = 18
const MOBILE_MIN_FONT_SIZE: int = 18
const MIN_TOUCH_TARGET_HEIGHT: float = 56.0
const DESKTOP_MIN_BUTTON_HEIGHT: float = 46.0
const MAX_LOG_LINES: int = 4
const MAX_COLLAPSED_LOG_LINES: int = 1
const MAX_LOG_HISTORY: int = 150
const COLLAPSED_LOG_SCROLL_HEIGHT: float = 76.0
const EXPANDED_LOG_SCROLL_HEIGHT: float = 250.0
const LOG_COLLAPSED_BG_ALPHA: float = 0.78
const LOG_EXPANDED_BG_ALPHA: float = 0.78
const CLEAN_RIBBON_HEIGHT: float = 90.0
const COMPACT_RIBBON_HEIGHT: float = 186.0 # 세로 화면 2줄 리본 (폭 1152 기준, 폭에 비례)
const RIBBON_MODAL_HEIGHT: float = 58.0
const BACKPACK_RAIL_WIDTH: float = 112.0
const BACKPACK_BODY_MAX_HEIGHT: float = 860.0
const BACKPACK_LEFT_WIDTH: float = 296.0
const BACKPACK_DETAIL_WIDTH: float = 262.0
const BACKPACK_MATERIAL_WIDTH: float = 116.0
const RIBBON_NUMBER_SAMPLE: String = "100!" # 칸 폭은 항상 3자리 숫자 + 위험 표시 기준으로 고정한다
const RIBBON_DELTA_SAMPLE: String = "▼100"
# 상단 리본에 보일 항목. 순서·아이콘·방향을 바꾸려면 여기만 고친다. 이름과 설명은 ui.vital.<key>.name / .desc
# inverse: 높을수록 나쁨, show_change: 최근 변화량(▲▼)을 잠시 표시
const RIBBON_VITALS: Array[Dictionary] = [
	{"key": "hp", "icon": "icon_hp", "symbol": "♥", "inverse": false, "show_change": false},
	{"key": "hunger", "icon": "icon_food", "symbol": "◆", "inverse": false, "show_change": false},
	{"key": "thirst", "icon": "icon_water", "symbol": "●", "inverse": false, "show_change": false},
	{"key": "stress", "icon": "icon_stress", "symbol": "◈", "inverse": false, "show_change": false},
	{"key": "infection", "icon": "res://art/ui/icons/icon_debuff_infection.png", "symbol": "☣", "inverse": true, "show_change": true},
	{"key": "body_temp", "icon": "res://art/ui/icons/icon_body_temp.png", "symbol": "℃", "inverse": false, "show_change": true},
]
const RIBBON_BAR_COLORS: Dictionary = {
	"hp": Color(0.80, 0.22, 0.18), "hunger": Color(0.88, 0.52, 0.14), "thirst": Color(0.20, 0.52, 0.80),
	"stress": Color(0.52, 0.34, 0.70), "infection": Color(0.45, 0.58, 0.16), "body_temp": Color(0.14, 0.58, 0.55),
}
const RIBBON_BAR_HEIGHT: float = 8.0
const RIBBON_BODY_TEMP_RANGE: Vector2 = Vector2(30.0, 42.0) # 체온 막대의 양 끝
const TENT_ON_TINT: Color = Color(1.0, 0.84, 0.42)
const AP_SPENT_TINT: Color = Color(1.0, 0.62, 0.45)
const TILE_ENEMY_ICON_MAX: int = 4
const TILE_ENEMY_ICON_SIZE: Vector2 = Vector2(42.0, 42.0)
const ACTION_CARD_SIZE: Vector2 = Vector2(112.0, 82.0) # 하단 행동 카드 (가로 화면)
const ACTION_CARD_GAP: int = 8
const ACTION_TOKEN_OVERHANG: float = 13.0 # 행동력 토큰이 카드 위로 올라오는 높이
const ACTION_TOKEN_BLUE: Color = Color(0.18, 0.40, 0.60)
const ACTION_TOKEN_RED: Color = Color(0.70, 0.20, 0.16)
const ACTION_RESULT_SECONDS: float = 5.0
const DOCK_PAD: Vector2 = Vector2(14.0, 9.0)
const VITAL_PULSE_SECONDS: float = 0.7 # 위험한 수치의 아이콘이 커지는 데 걸리는 시간. 작아질 때도 같다
const VITAL_PULSE_SCALE: float = 1.12
const VITAL_LOW_COLOR: Color = Color(0.60, 0.20, 0.17) # 주의: 양피지에 어울리는 적갈색
const VITAL_DANGER_COLOR: Color = Color(0.80, 0.10, 0.08)
const VITAL_LOW_RATIO: float = 0.30
const VITAL_DANGER_RATIO: float = 0.15
const UI_SCALE_MIN: int = 50
const UI_SCALE_MAX: int = 200 # 처음 크기. 설정의 UI 크기는 이 값에 대한 비율로 줄인다
const SETTINGS_MIN_SCALE: float = 0.5 # 설정 창은 되돌릴 수 있도록 처음 크기의 절반보다 작아지지 않는다
# 가방·조합·분해 공용 카드. 테두리 그림에서 실제 카드가 있는 영역(비율)만 잘라 쓴다.
const CARD_FRAME_STANDARD: Array = ["res://art/cards/frame_card_standard.png", Rect2(0.055, 0.045, 0.89, 0.91)]
const CARD_FRAME_GOLD: Array = ["res://art/cards/frame_card_gold.png", Rect2(0.095, 0.062, 0.81, 0.876)]
const ITEM_ART_REGION: Rect2 = Rect2(0.10, 0.10, 0.80, 0.80) # 원본 그림의 빈 가장자리를 뺀 영역
const ITEM_CARD_ASPECT: float = 1.20 # 높이 / 폭
const BACKPACK_CARD_COLUMNS_WIDE: int = 4
const BACKPACK_CARD_COLUMNS_COMPACT: int = 5
const POPOVER_ITEM_HEIGHT: float = 58.0
const POPOVER_ITEM_WIDTH: float = 290.0
const SANITY_POPOVER_ITEM_ROWS: float = 1.6 # 단계표가 길어 화면 아래로 넘치지 않게 줄인다
const POPOVER_ITEM_ROWS: float = 3.5 # 이보다 많으면 반쯤 보이는 줄로 더 있음을 알리고 스크롤한다
const USE_TAB_RECIPES: Dictionary = {AMMO_ITEM_ID: &"reload", "purification_tablet": &"purify_water_tablet", "matches": &"campfire_matches"} # 사용 탭에서 바로 하는 조합
const CAMPFIRE_ACTIONS: Dictionary = {"cook_meat": &"cook_meat", "boil_water": &"boil_water_campfire"} # 불이 타는 칸에서만 나오는 행동과 그 레시피
const BAG_OVER_NOTICE_SECONDS: float = 2.4
const DOUBLE_TAP_MSEC: int = 400
const ACTION_REPEAT_LOCK_MSEC: int = 350 # 연속 터치 한 번으로 행동이 두 번 실행되지 않게 막는 시간
const CLEAN_LOG_BAR_WIDTH: float = 600.0
const CLEAN_LOG_BAR_HEIGHT: float = 38.0
const RIBBON_INLINE_CHIPS: int = 2
const HUD_SLICE_DIR: String = "res://art/ui/hud/slices/" # tools/slice_hud_kit.gd 가 만든다
const COLOR_NAVY: Color = Color(0.953, 0.906, 0.796, 1.0) # 예전 네이비 틀 자리. 지금은 양피지색이다
const COLOR_BRASS: Color = Color(0.722, 0.565, 0.302, 1.0)
const COLOR_LEATHER: Color = Color(0.58, 0.36, 0.21, 1.0) # 가방 버튼의 갈색 가죽
const COLOR_NAVY_TEXT: Color = Color(0.22, 0.16, 0.12, 1.0)
# 게이지 고유색 (위험 단계는 숫자 색으로 따로 알린다)
const VITAL_TINTS: Dictionary = {
	"hp": Color(0.93, 0.36, 0.34), "hunger": Color(0.96, 0.68, 0.28), "thirst": Color(0.36, 0.70, 0.95),
	"stress": Color(0.72, 0.52, 0.88), "infection": Color(0.60, 0.74, 0.36),
}
const POLLUTION_DELTA_SHOW_SECONDS: float = 6.0
# GDD [UI-04] 생존 막대 색 임계치: 정방향 초록 ≥60% / 노랑 30~59% / 빨강 <30%, 역방향 초록 <30% / 노랑 30~69% / 빨강 ≥70%
const VITAL_OK_RATIO: float = 0.60
const VITAL_WARN_RATIO: float = 0.30
const INVERSE_VITAL_CAUTION_RATIO: float = 0.30
const INVERSE_VITAL_WARN_RATIO: float = 0.70
const COLOR_KIT_SCRIM: Color = Color(0.93, 0.87, 0.77, 0.62) # 새 창 뒤를 덮는 밝은 양피지색
const BODY_TEMP_BAR_RANGE: Vector2 = Vector2(30.0, 42.0) # 체온 막대 양 끝(℃)
const PRE_COMBAT_DICE_SEC: float = 2.0 # 판정에 실패해 바로 전투할 때 주사위를 보여 주는 시간 (굴림 0.8초 포함)
const COMBAT_END_HOLD_SEC: float = 0.8 # 마지막 타격 뒤 보상·결과 창이 열리기까지
const KIT_ICON_SIZE: float = 34.0 # 버튼 아이콘 공통 크기 (V2-04)
const CORNER_CLOSE_BUTTON_SIZE: Vector2 = Vector2(32.0, 30.0)
const RIGHT_PARCHMENT_PANEL_WIDTH: float = 436.0
const MAX_POPUP_ROLL_LINES: int = 4
const POPUP_FADE_DURATION: float = 0.16
const BACKPACK_TAB_USE: StringName = &"use"
const BACKPACK_TAB_CRAFT: StringName = &"craft"
const BACKPACK_TAB_DISMANTLE: StringName = &"dismantle"
const BACKPACK_TAB_RELIQUARY: StringName = &"reliquary"
const BACKPACK_FILTER_ALL: StringName = &"all"
const BACKPACK_CATEGORY_FILTERS: Array[Dictionary] = [
	{"id": &"all", "label": "전체"},
	{"id": &"general", "label": "일반"},
	{"id": &"food", "label": "음식"},
	{"id": &"medicine", "label": "의약품"},
	{"id": &"tool", "label": "도구"},
	{"id": &"equipment", "label": "장비"},
]

# GDD [UI-05] 목숨이 위험한 체온
const CRITICAL_BODY_TEMP_LOW: float = 34.5
const CRITICAL_BODY_TEMP_HIGH: float = 39.0

const FORAGING_SYSTEM_SCRIPT_PATH: String = "res://scripts/core/foraging_system.gd"
const DICE_COMBAT_SCRIPT_PATH: String = "res://scripts/core/dice_combat.gd"
const COMBAT_SESSION_SCRIPT_PATH: String = "res://scripts/core/combat_session.gd"
const DEFAULT_SAVE_PATH: String = "user://save_mvp.json"
const MAX_AUTO_COMBAT_TURNS: int = 20
const TEST_ENEMY_PRESETS: Array[StringName] = [
	&"zombie",
	&"raider",
	&"feral_dog",
	&"infected_brute",
	&"scavenger",
	&"armored_stalker",
	&"pack_alpha",
]
const TEST_CARD_POOL: Array[String] = [
	"branch",
	"water_bottle",
	"canned_food",
	"bandage",
	"scrap_knife",
]

const COLOR_CREAM: Color = UiThemeB.COLOR_CREAM
const COLOR_SAND: Color = UiThemeB.COLOR_SAND
const COLOR_GOLD: Color = UiThemeB.COLOR_GOLD
const COLOR_TEXT: Color = Color(0.172549, 0.141176, 0.117647, 1.0)       # #2C241E
const COLOR_OK: Color = Color(0.180392, 0.490196, 0.309804, 1.0)         # #2E7D4F
const COLOR_CAUTION: Color = Color(0.721569, 0.45098, 0.078431, 1.0)     # #B87314
const COLOR_WARN: Color = Color(0.721569, 0.196078, 0.164706, 1.0)       # #B8322A
const COLOR_COLD_WAVE: Color = Color(0.13, 0.38, 0.66, 1.0) # 한파 동안의 외기
const COLOR_MUTED: Color = Color(0.431373, 0.384314, 0.337255, 1.0)      # #6E6256
const COLOR_PREVIEW_GAIN: Color = Color(0.18, 0.68, 0.62, 0.58)
const COLOR_PREVIEW_LOSS: Color = Color(0.84, 0.24, 0.20, 0.64)
const MOBILE_MAX_VISIBLE_EFFECTS: int = 3
const DESKTOP_MAX_VISIBLE_EFFECTS: int = 8

const STAT_DISPLAY_ORDER: Array[Dictionary] = [
	{"key": "strength", "label": "근력(STR)"},
	{"key": "agility", "label": "민첩(AGI)"},
	{"key": "investigation", "label": "조사(INV)"},
	{"key": "medicine", "label": "의술(MED)"},
	{"key": "finesse", "label": "손재주(FIN)"},
	{"key": "willpower", "label": "의지(WIL)"},
]

@export var auto_bind_sibling_map_view: bool = true
@export var use_loot_confirm_dialog: bool = true
@export var auto_save_enabled: bool = false
@export var auto_open_main_menu_on_ready: bool = true

var _game_state: Node = null
var _hex_map_view: Node = null
var _foraging_system: RefCounted = null
var _ui_built: bool = false
var _next_test_card_seq: int = 1
var _next_encounter_seq: int = 0
var _encounter_queued: bool = false # 발동했지만 전리품·전투 처리 뒤로 미뤄진, 적이 다가오는 이벤트
var _encounter_source: Vector2i = NO_COORD
var _encounter_noise: Dictionary = {} # 적을 부른 소음의 결과(make_noise). 흔적을 따라온 적이면 비어 있다
var _move_noise: Dictionary = {} # 이동 중 소리를 냈지만 새 적은 오지 않은 결과. 창으로 알리고 비운다
var _encounter_enemy: Vector2i = NO_COORD # 소리를 듣고 나타난 적. NO_COORD면 흔적을 따라온 적이라 띄울 때 정한다
var _last_move_was_loud: bool = false
var _encounter_deferred: bool = false # 채집·이동·이벤트 처리 중에는 끝난 뒤 한 번에 띄운다

# 런 종료/승리 요약용 누적 집계
var _run_forage_count: int = 0
var _run_combat_count: int = 0
var _run_combat_wins: int = 0
var _run_event_count: int = 0
var _last_combat_summary: String = "없음"
var _last_event_summary: String = "없음"

# 최근 로그 링 버퍼 (기본 6줄 표시, 펼치기/스크롤로 최대 MAX_LOG_HISTORY=150줄 보관): [{"text": String, "color": Color}]
var _log_entries: Array[Dictionary] = []
var _log_expanded: bool = false

var _root_control: Control = null
var _top_bar_panel: PanelContainer = null
var _top_unified_status_box: PanelContainer = null
var _top_log_bar_box: PanelContainer = null
var _top_log_title_label: Label = null
var _top_log_line_label: Label = null
var _ribbon_effects_col: VBoxContainer = null
var _ribbon_chip_row: HBoxContainer = null

var _tile_terrain_icon: Control = null
var _tile_poi_row: Control = null
var _tile_threat_row: Control = null
var _traces_detail_text: String = "주변이 조용합니다."
var _traces_box: HBoxContainer = null
# 클릭 설명 팝오버: key -> {"control", "provider"}
var _popover_targets: Dictionary = {}
var _popover_layer: Control = null
var _popover_panel: PanelContainer = null
var _popover_pointer: Control = null
var _popover_icon: TextureRect = null
var _popover_title_label: Label = null
var _popover_value_label: Label = null
var _popover_desc_label: Label = null
var _popover_sections_box: VBoxContainer = null # 소제목이 딸린 긴 설명 (흔적, 정신력)
var _last_sanity_tier: int = -1 # 단계가 바뀐 것을 알아차리는 용도. 회차를 새로 열면 -1로 되돌린다
var _last_tapped_card_index: int = -1
var _last_card_tap_msec: int = 0
var _popover_items_box: VBoxContainer = null # 가방에서 바로 쓸 아이템 목록 (제목 + 스크롤 + 안내)
var _popover_items_scroll: ScrollContainer = null
var _popover_items_list: VBoxContainer = null
var _popover_items_note: Label = null
var _popover_key: String = ""
var _top_log_extra_notice_row: HBoxContainer = null
var _top_log_preview_vbox: VBoxContainer = null
var _top_log_preview_labels: Array[Label] = []
var _top_log_single_label: Label = null
var _top_system_corner_box: PanelContainer = null
var _console_menu_panel: PanelContainer = null
var _console_menu_button: Button = null
var _console_menu_progress_label: Label = null
var _console_menu_reset_button: Button = null
var _console_settings_button: Button = null
var _console_main_menu_button: Button = null
var _console_menu_modal_layer: ColorRect = null
var _console_menu_modal_panel: PanelContainer = null
var _console_menu_close_button: Button = null
var _console_menu_title_label: Label = null
var _console_menu_to_main_button: Button = null
var _left_panel: PanelContainer = null
var _right_panel: PanelContainer = null
var _left_bottom_dock: PanelContainer = null
var _left_bottom_vbox: VBoxContainer = null
var _bottom_action_panel: PanelContainer = null
var _bottom_dock_columns: BoxContainer = null
var _bottom_stats_panel: PanelContainer = null
var _bottom_vitals_panel: PanelContainer = null
var _bottom_actions_panel: PanelContainer = null
var _panel_style_normal: StyleBoxFlat = null
var _panel_style_gameover: StyleBoxFlat = null
var _panel_style_victory: StyleBoxFlat = null
var _panel_style_log_collapsed: StyleBoxFlat = null
var _panel_style_log_expanded: StyleBoxFlat = null
var _panel_style_top_transparent: StyleBoxFlat = null
var _responsive_labels: Array[Dictionary] = []
var _responsive_buttons: Array[Button] = []
var _vital_bar_holders: Array[Control] = []
var _vital_bar_entries: Dictionary = {}
var _base_vital_texts: Dictionary = {}
var _active_vital_preview: Dictionary = {}
var _active_stat_preview: Dictionary = {}
var _last_responsive_metrics: Dictionary = {}
var _left_content_vbox: VBoxContainer = null

var _day_label: Label = null
var _ap_label: Label = null
var _top_temp_label: Label = null
var _top_snow_icon: TextureRect = null # 한파 동안 외기 앞에 붙는 눈송이
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _stress_bar: ProgressBar = null
var _stress_label: Label = null
var _hunger_bar: ProgressBar = null
var _hunger_label: Label = null
var _thirst_bar: ProgressBar = null
var _thirst_label: Label = null
var _infection_bar: ProgressBar = null
var _infection_label: Label = null
var _last_infection_stage: StringName = &"" # 단계가 바뀔 때만 로그를 남긴다
var _food_poisoning_state: int = -1 # 직전 상태(0 정상, 1 식중독, -1 모름). 걸리거나 나을 때만 로그를 남긴다
var _body_temp_bar: ProgressBar = null
var _body_temp_label: Label = null
var _outdoor_temp_label: Label = null
var _stat_labels: Dictionary = {}
var _traces_label: Label = null
var _threat_box: PanelContainer = null
var _threat_level_label: Label = null
var _threat_forecast_label: Label = null
var _tile_info_box: PanelContainer = null
var _tile_title_label: Label = null
var _tile_status_label: Label = null
var _tile_poi_label: Label = null
var _tile_site_label: Label = null
var _tile_site_scroll: ScrollContainer = null
var _focused_site: Dictionary = {} # 고른 칸의 시설 설명 (SiteInfo.describe)
var _site_icon_cache: Dictionary = {} # {그림 경로: 빈 곳을 잘라 낸 AtlasTexture 또는 null}
var _tile_entity_label: Label = null
var _tile_event_label: Label = null
var _tile_road_label: Label = null
var _tile_poi_separator: HSeparator = null
var _panel_style_tile_info: StyleBox = null
var _tile_entity_separator: HSeparator = null
var _tile_move_button: Button = null
var _center_player_button: Button = null
var _tile_enemy_icon_row: HBoxContainer = null
var _focused_tile_summary: Dictionary = {}
var _end_modal_layer: ColorRect = null
var _game_over_box: PanelContainer = null
var _game_over_label: Label = null
var _game_over_art_frame: PanelContainer = null
var _game_over_last_combat_label: Label = null
var _game_over_badge_labels: Dictionary = {} # 기록 이름 -> Label
var _game_over_columns: BoxContainer = null
var _retry_button: Button = null
var _end_main_menu_button: Button = null

var _cards_label: Label = null
var _move_warning_box: PanelContainer = null
var _move_warning_label: Label = null
var _recent_cards_label: Label = null
var _usable_card_selector: OptionButton = null
var _usable_card_hint_label: Label = null
var _usable_card_entries: Array[Dictionary] = []
var _selected_usable_inventory_index: int = -1
var _pending_map_event: Dictionary = {}
var _mutation_due: bool = false # 오늘 아침 변이 이벤트가 남아 있다
var _lab_visit_done: bool = false # 이번에 들어온 연구소에서 이미 선택했다
var _ending_panel_layer: ColorRect = null
var _event_modal_layer: ColorRect = null
var _event_choice_box: PanelContainer = null
var _event_title_label: Label = null
var _event_desc_label: Label = null
var _event_desc_text: String = "" # 줄을 나누기 전의 설명과 힌트
var _event_hint_text: String = ""
var _event_art_frame: PanelContainer = null
var _event_body: BoxContainer = null
var _event_text_column: VBoxContainer = null
var _popup_body: BoxContainer = null
var _popup_art_frame: PanelContainer = null
var _popup_text_column: VBoxContainer = null
var _combat_arena_row: HBoxContainer = null
var _event_hint_row: HBoxContainer = null # 조사로 짐작한 물건의 종류
var _event_hint_icon: TextureRect = null
var _event_hint_label: Label = null
var _event_trap_label: Label = null # 함정이 있을 수 있다는 귀띔
var _event_choice_list: VBoxContainer = null
var _event_choice_views: Dictionary = {} # 선택지 이름 -> {root, button, costs, detail, chance(확률로 갈릴 때만)}

# GDD v0.3: 전리품 [획득] / [취소] 다이얼로그 (40장 + 근력 보정 한도 제어) + 시안 B 루팅/보상 드래프트
var _pending_loot_offer: Dictionary = {}
var _loot_modal_layer: CenterContainer = null
var _trade_layer: CenterContainer = null # 상인·캠프와 물건을 바꾸는 창
var _trade_title_label: Label = null
var _trade_art_rect: TextureRect = null
var _trade_talk_label: Label = null
var _trade_offer_list: VBoxContainer = null
var _trade_status_label: Label = null
var _trade_accept_button: Button = null
var _trade_want_buttons: Dictionary = {} # Vector2i(제안, 줄 물건) -> Button
var _trade_selected: Vector2i = NO_TRADE # 고른 (제안, 줄 물건)
var _trade_message: Dictionary = {} # 방금 한 교환 결과
var _loot_popup_panel: PanelContainer = null
var _loot_title_label: Label = null
var _loot_weight_label: Label = null
var _loot_weight_bar: ProgressBar = null
var _loot_items_row: HFlowContainer = null
var _loot_items_scroll: ScrollContainer = null
var _loot_columns: BoxContainer = null
var _loot_item_toggle_buttons: Dictionary = {}
var _loot_selected_item_ids: Dictionary = {}
var _loot_body_label: Label = null
var _loot_note_label: Label = null # 전투에서 닳은 무기 안내
var _maintenance_box: PanelContainer = null # 전투 보상일 때만 보인다
var _maintenance_row: HBoxContainer = null
var _maintenance_buttons: Array[Button] = []
var _selected_maintenance_index: int = -1
var _loot_capacity_label: Label = null
var _loot_accept_button: Button = null
var _loot_cancel_button: Button = null
var _combat_box: PanelContainer = null
var _combat_title_label: Label = null
var _combat_source_label: Label = null
var _combat_deltas_label: Label = null
var _combat_loot_label: Label = null
var _log_header_label: Label = null
var _log_expand_button: Button = null
var _log_scroll: ScrollContainer = null
var _log_list_vbox: VBoxContainer = null
var _log_line_labels: Array[Label] = []

var _combat_popup_layer: CenterContainer = null
var _combat_popup_panel: PanelContainer = null
var _popup_outcome_label: Label = null
var _popup_source_label: Label = null
var _popup_subtitle_label: Label = null
var _popup_rolls_label: Label = null
var _popup_rolls_title_label: Label = null
var _popup_recent_label: Label = null
var _popup_rolls_columns: BoxContainer = null
var _popup_deltas_label: Label = null
var _popup_loot_label: Label = null
var _popup_item_row: HFlowContainer = null # 이벤트에서 얻은 물건의 그림과 이름
var _popup_gameover_hint_label: Label = null
var _popup_close_button: Button = null
var _popup_tween: Tween = null

# GDD [UI-03] 배낭 행렬 인벤토리 모달 ([사용] / [조합] / [분해] 탭 + 확정 미리보기)
var _backpack_button: Button = null
var _backpack_modal_layer: CenterContainer = null
var _backpack_popup_panel: PanelContainer = null
var _backpack_title_label: Label = null
var _backpack_body: BoxContainer = null
var _backpack_rail: BoxContainer = null
var _backpack_warning_box: PanelContainer = null
var _backpack_warning_label: Label = null
var _backpack_tab_use_button: Button = null
var _backpack_tab_craft_button: Button = null
var _backpack_tab_dismantle_button: Button = null
var _backpack_tab_reliquary_button: Button = null
var _backpack_reliquary_box: PanelContainer = null
var _backpack_reliquary_list_vbox: VBoxContainer = null
var _backpack_detail_effect_label: Label = null
var _backpack_derived_chips: Dictionary = {}
var _backpack_stat_badges: Dictionary = {}
var _backpack_detail_name_label: Label = null
var _backpack_detail_cat_label: Label = null
var _backpack_item_atlas_cache: Dictionary = {}
var _backpack_filter_buttons: Dictionary = {}
var _backpack_category_filter: StringName = BACKPACK_FILTER_ALL
var _backpack_filter_row: HBoxContainer = null
var _backpack_recipe_row: HBoxContainer = null
var _backpack_recipe_selector: OptionButton = null
var _settings_path: String = UserSettings.PATH
var _user_settings: Dictionary = UserSettings.DEFAULTS.duplicate()
var _motion_buttons: Array[Button] = []
var _audio: AudioManager = null # 화면 트리 안에서만 만든다
var _sound_controls: Array[Dictionary] = []
# V2-12·13 연출: 판정은 이미 끝난 상태이고, 연출이 끝날 때까지 입력막을 덮고 새로 열린 창을 가려 둔다
var motion_enabled: bool = DisplayServer.get_name() != "headless"
var _combat_fx: CombatFx = CombatFx.new()
var _dice_card: DiceRollCard = null
var _popup_dice: DiceRollCard = null # 이벤트 결과 창의 그림 위에 계속 남는 판정 주사위
var _popup_dice_spec: Dictionary = {}
var _last_check_spec: Dictionary = {}
var _is_pre_combat_dice: bool = false # 전투는 이미 시작됐고, 화면만 주사위 결과를 먼저 보여 주는 중
var _popup_left_column: VBoxContainer = null
var _popup_rolls_box: PanelContainer = null
var _is_combat_motion: bool = false # 전투 연출 중. 끝날 때까지 전투 창을 행동 전 모습으로 붙잡고 결과 창을 가린다
var _bound_texts: Array[Dictionary] = []
var _trimmed_icons: Dictionary = {} # 경로 -> 투명 여백을 잘라 낸 아이콘
var _combat_fx_timer: Tween = null
var _motion_shield: Control = null
var _veiled_layers: Array[CanvasItem] = []
var _combat_player_mini: Control = null
var _combat_companion_minis: Dictionary = {} # 동료 id -> 생존자 뒤에 선 말
var _combat_action_deck: PanelContainer = null
var _backpack_materials_box: VBoxContainer = null
var _backpack_materials_label: Label = null
var _backpack_materials_flow: HFlowContainer = null
var _backpack_two_col: BoxContainer = null
var _backpack_card_width: float = 92.0
var _card_region_cache: Dictionary = {}
var _backpack_scroll: ScrollContainer = null
var _backpack_grid: GridContainer = null
var _backpack_preview_box: PanelContainer = null
var _backpack_preview_title_label: Label = null
var _backpack_preview_body_label: Label = null
var _backpack_action_button: Button = null
var _backpack_discard_button: Button = null
var _backpack_empty_button: Button = null
var _backpack_close_button: Button = null
var _backpack_ap_guide_label: Label = null
var _backpack_weight_label: Label = null
var _backpack_equip_slot_buttons: Dictionary = {}
var _backpack_active_tab: StringName = BACKPACK_TAB_USE
var _backpack_selected_card_index: int = -1
var _backpack_selected_recipe_id: StringName = &"spear"
var _backpack_recipe_ids: Array[StringName] = []
var _item_icon_cache: Dictionary = {}

# GDD v0.3.4 로드 확인 모달 ("최근 저장한 기록으로 로드하시겠습니까?")
var _load_confirm_layer: ColorRect = null
var _load_confirm_panel: PanelContainer = null
var _load_confirm_title_label: Label = null
var _load_confirm_body_label: Label = null
var _load_confirm_ok_button: Button = null
var _load_confirm_cancel_button: Button = null
var _pending_load_path: String = ""

# GDD v0.3.6 턴 종료 잔여 AP 확인 모달 ("[예 / 아니오]")
var _end_turn_confirm_layer: Control = null # 행동 팝업처럼 지도를 막지 않는다
var _end_turn_confirm_panel: PanelContainer = null
var _end_turn_confirm_title_label: Label = null
var _end_turn_confirm_body_label: Label = null
var _end_turn_yes_button: Button = null
var _end_turn_token_row: HBoxContainer = null

# GDD v0.3.6 메인 메뉴 오버레이 ("NEW GAME / CONTINUE / RECORDS / SETTINGS / QUIT" + 최신 기록 요약 카드)
var _main_menu_layer: ColorRect = null
var _main_menu_panel: PanelContainer = null
var _main_menu_title_anchor: VBoxContainer = null
var _main_menu_logo_rect: TextureRect = null
var _new_game_confirm_layer: ColorRect = null
var _new_game_confirm_panel: PanelContainer = null
var _new_game_confirm_title_label: Label = null
var _new_game_confirm_close_button: Button = null
var _new_game_confirm_body_label: Label = null
var _new_game_confirm_yes_button: Button = null
var _new_game_confirm_no_button: Button = null
var _new_game_difficulty: StringName = &"normal"
var _new_game_difficulty_buttons: Dictionary = {}
var _new_game_difficulty_desc_label: Label = null
var _new_game_guide_button: Button = null # 첫 플레이 안내 켜기/끄기
var _main_menu_status_label: Label = null
var _menu_latest_record_card: PanelContainer = null
var _menu_latest_record_title_label: Label = null
var _menu_latest_record_body_label: RichTextLabel = null
var _menu_latest_record_version_label: Label = null
var _main_menu_status_badge: PanelContainer = null
var _main_menu_status_icon: TextureRect = null
var _main_menu_copy_strip: PanelContainer = null
var _main_menu_has_badge_logo: bool = false
var _menu_button_parts: Dictionary = {} # Button -> {"title", "sub", "icon"}
var _menu_slice_cache: Dictionary = {}
var _menu_title_font: Font = null
var _menu_new_game_button: Button = null
var _menu_continue_button: Button = null
var _menu_history_button: Button = null
var _menu_settings_button: Button = null
var _menu_quit_button: Button = null
var _menu_history_box: PanelContainer = null
var _menu_history_label: Label = null
var _menu_settings_box: PanelContainer = null
var _menu_settings_save_mode_button: Button = null
var _menu_settings_game_mode_button: Button = null
var _menu_settings_locale_button: Button = null
var _main_menu_save_path: String = DEFAULT_SAVE_PATH
var _run_history_path: String = "user://run_history_mvp.json"
var _run_end_recorded: bool = false

# 시안 B 실화면 클린 보드 레이아웃 모드 (구형 HUD 소스는 삭제하지 않고 화면에서만 숨김)
@export var style_b_clean_board_layout: bool = true
# 실제 플레이 시작 시 로그 바·타일 정보창을 켠 상태로 시작할지 여부 (MENU에서 언제든 끌 수 있음)
@export var show_log_bar_on_start: bool = true
@export var show_tile_inspector_on_start: bool = true
var _legacy_log_bar_user_visible: bool = false
var _legacy_inspector_user_visible: bool = false
var _bottom_legacy_info_row: HBoxContainer = null
var _console_menu_toggle_log_button: Button = null
var _console_menu_toggle_inspector_button: Button = null

# 시안 B: 상단 중앙 5대 수치 바이탈 리본 바 + 접이식 ACTIVE EFFECTS ▼ 탭 + 좌하단 DAY-PHASE 배지
var _top_vitals_ribbon_panel: PanelContainer = null
var _ribbon_cells: Dictionary = {} # 항목 key -> {holder, icon, label, delta, value, max, inverse, show_change}
var _ribbon_last_shown: Dictionary = {} # show_change 항목의 직전 값
var _ribbon_change_text: Dictionary = {} # 항목 key -> [문구, 색]
var _ribbon_vbox: VBoxContainer = null
var _ribbon_top_row: HBoxContainer = null
var _ribbon_second_row: HBoxContainer = null
var _ribbon_gauge_row: HBoxContainer = null
var _ribbon_ap_box: PanelContainer = null
var _top_ribbon_divider: VSeparator = null
var _ribbon_change_tween: Tween = null
var _day_badge_stats_row: HBoxContainer = null
var _top_dock_box: BoxContainer = null
var _top_status_row: BoxContainer = null
var _ribbon_ap_label: Label = null
var _dev_panel_layer: ColorRect = null
var _day_phase_badge_panel: PanelContainer = null
var _day_phase_label: Label = null
var _active_effects_container: VBoxContainer = null
var _active_effects_toggle_button: Button = null
var _active_effects_tray_panel: PanelContainer = null
var _active_effects_chips_flow: HFlowContainer = null
var _active_effects_overflow_button: Button = null
var _active_effects_expanded: bool = false
var _active_effects_show_all: bool = false
var _last_active_effects: Array[Dictionary] = []
var _last_active_effects_overflow: int = 0

# 하단 독: 가방 / 행동 카드 배열 / 더 보기 / 턴 종료
var _dock_margin: MarginContainer = null
var _dock_row: HBoxContainer = null
var _dock_divider: Control = null
var _bag_count_label: Label = null
var _bag_name_label: Label = null
var _bag_close_button: Button = null # 가방 창에서 독의 가방 버튼 자리에 겹쳐 놓는 닫기 버튼
var _bag_close_labels: Array[Label] = []
var _backpack_action_token: PanelContainer = null
var _vital_aura: GradientTexture2D = null # 위험한 수치의 아이콘 뒤에 까는 둥근 붉은 빛
var _action_bar: HBoxContainer = null
var _action_page_button: Button = null
var _action_page_label: Label = null
var _action_page: int = 0
var _action_page_coord: Vector2i = Vector2i.ZERO # 칸을 옮기면 첫 쪽으로 돌아간다
var _action_info_id: String = "" # 정보창에서 설명 중인 행동
var _action_info_box: VBoxContainer = null
var _action_info_icon: TextureRect = null
var _action_info_labels: Dictionary = {} # "name" / "cost" / "state" / "desc" -> Label
var _cross_button: Button = null
var _action_rows: Dictionary = {} # 행동 id -> {button, icon, name, token, ap, shown(지금 칸에서 나올 행동인지), reason(못 하는 이유나 남는 흔적)}
var _action_result_timer: Timer = null
var _action_repeat_locked_until: int = 0
var _action_result_banner: PanelContainer = null
var _action_result_label: Label = null

var _popup_is_event: bool = false

# 시안 B + 리디자인 4단계: 수면/휴식 결과 2열 모달 (장소 일러스트, STAT CHANGES + NIGHT EVENTS, GAME AUTO-SAVED 리본, 새벽 목표)
var _sleep_modal_layer: ColorRect = null
var _sleep_modal_panel: PanelContainer = null
var _sleep_title_label: Label = null
var _sleep_autosave_badge_label: Label = null
var _sleep_zone_label: Label = null
var _sleep_zone_reason_label: Label = null
var _sleep_ap_label: Label = null
var _sleep_night_event_label: Label = null
var _sleep_effect_label: Label = null
var _sleep_rest_label: Label = null # 자는 동안의 체력 변화와 이유
var _sleep_objective_label: Label = null
var _sleep_confirm_button: Button = null
var _last_sleep_summary: Dictionary = {}
@export var show_sleep_summary_on_rest: bool = true

# 시안 B Phase 2 + 리디자인 3단계: 수동 전투 UI (좌측 생존자 vs 우측 다중 적 아레나, DEFEND 제외 3버튼, 퀵 아이템 팝오버, 턴 순서 바)
var _active_combat_session: RefCounted = null
var _combat_session_layer: ColorRect = null
var _combat_session_panel: PanelContainer = null
var _combat_header_label: Label = null
var _combat_player_piece_label: Label = null
var _combat_expected_dmg_label: Label = null # 공격 버튼 안의 예상 피해
var _combat_targets_row: GridContainer = null
var _combat_target_buttons: Array[Button] = []
var _combat_hit_chance_label: Label = null
var _combat_result_box: VBoxContainer = null # 방금 굴린 주사위와 공격·방어 결과
var _combat_item_sub_label: Label = null
var _combat_hp_value_label: Label = null
var _combat_ap_value_label: Label = null
var _combat_hp_gauge: CombatGauge = null
var _combat_ap_gauge: CombatGauge = null
var _combat_hurt_flash: TextureRect = null
var _combat_dice_summary_label: Label = null
var _event_art_rect: TextureRect = null
var _sleep_night_art_rect: TextureRect = null
var _sleep_night_header_label: Label = null
var _sleep_stat_header_label: Label = null
var _sleep_stat_rows: Dictionary = {}
var _sleep_alert_cards: Dictionary = {}
var _combat_quick_item_panel: PanelContainer = null
var _combat_quick_item_flow: HFlowContainer = null
var _combat_quick_item_open: bool = false
var _combat_action_buttons_row: HBoxContainer = null
var _combat_attack_button: Button = null
var _combat_use_item_button: Button = null
var _combat_chip_box: HBoxContainer = null
var _combat_focus_button: Button = null
var _combat_reroll_button: Button = null
var _combat_ap_box: HBoxContainer = null
var _combat_guide_layer: ColorRect = null # "전투 방법" 창. 내용은 열 때마다 지금 수치로 다시 만든다
var _combat_modifier_label: Label = null
var _combat_dice_panel: PanelContainer = null
var _combat_log_panel: PanelContainer = null
var _combat_log_scroll: ScrollContainer = null
var _combat_log_lines_box: VBoxContainer = null
var _combat_log_button: Button = null
var _combat_log_open: bool = false
var _combat_turn_prompt_label: Label = null

var _combat_flee_button: Button = null
var _combat_flee_sub_label: Label = null
var _combat_turn_order_label: Label = null
var _combat_session_close_button: Button = null
var _combat_corner_close_button: Button = null
var _combat_intel_shortcut_button: Button = null
var _combat_bag_shortcut_button: Button = null
var _active_combat_from_map_overlap: bool = false
var _active_combat_map_enemy_coord: Vector2i = Vector2i(999999, 999999)
var _active_combat_retreat_coord: Vector2i = Vector2i(999999, 999999)
var _is_turn_ending: bool = false # 적 턴에 시작된 전투와 전리품을 마치면 이어서 날을 넘긴다
var _turn_encounter: Dictionary = {} # 이번 적 턴의 조우 {"coord", "encounters", "outcome"}
var _resume_event_after_sleep: bool = false
var _action_spawned_enemy: bool = false # 행동 1번에 새 적은 최대 1체
var _last_enemy_turn_report: Dictionary = {}

# 시안 B Phase 2 + 리디자인 3단계: 적 상세정보(도감) 창 (검색창, 위험도 별점, 약점·서식지·유물 힌트, 베이스 링 컬러, 행동 패턴, 드롭 보상 xN)
var _enemy_intel_layer: ColorRect = null
var _guide_mode: StringName = &"all" # 도감 왼쪽 탭: all / enemy / tile
var _guide_subject: StringName = &"enemy" # 오른쪽에 설명을 펼친 쪽: enemy 또는 tile
var _guide_all_button: Button = null
var _guide_enemy_button: Button = null
var _guide_tile_button: Button = null
var _guide_terrain: StringName = HexGrid.TERRAIN_PLAIN
var _enemy_intel_detail_panel: PanelContainer = null
var _tile_guide_panel: PanelContainer = null
var _tile_guide_art: TextureRect = null
var _tile_guide_name_label: Label = null
var _tile_guide_facts_grid: GridContainer = null
var _tile_guide_traits_label: Label = null
var _tile_guide_drops_row: HBoxContainer = null
var _enemy_intel_panel: PanelContainer = null
var _enemy_intel_list_header_label: Label = null
var _enemy_intel_search_input: LineEdit = null
var _enemy_intel_search_query: String = ""
var _enemy_intel_list_vbox: VBoxContainer = null
var _enemy_intel_filter_encountered_only: bool = false
var _enemy_intel_filter_all_button: Button = null
var _enemy_intel_filter_met_button: Button = null
var _enemy_intel_selected_id: String = "zombie"
var _enemy_intel_name_label: Label = null
var _enemy_intel_threat_badge: PanelContainer = null
var _enemy_intel_threat_label: Label = null
var _enemy_intel_ring_swatch: ColorRect = null
var _enemy_intel_ring_label: Label = null
var _enemy_intel_stats_label: Label = null
var _enemy_intel_stat_cells: Dictionary = {}
var _enemy_intel_weakness_label: Label = null
var _enemy_intel_habitat_label: Label = null
var _enemy_intel_relic_hint_label: Label = null
var _enemy_intel_patterns_label: Label = null
var _enemy_intel_drops_label: Label = null
var _enemy_intel_drops_cards_row: HBoxContainer = null
var _enemy_intel_card_slot: CenterContainer = null
var _enemy_intel_close_button: Button = null
var _console_menu_ending_button: Button = null
var _console_menu_intel_button: Button = null
var _console_menu_save_load_button: Button = null

# 시안 B Phase 3: 세이브/로드 통합 모달 (단일 화면/탭 없음, 최상단 AUTO-SAVE + 수동 슬롯 3칸 + WORLD SEED + RANDOM)
var _save_load_modal_layer: ColorRect = null
var _save_load_modal_panel: PanelContainer = null
var _save_load_auto_meta_label: Label = null
var _save_load_auto_load_button: Button = null
var _save_load_slot_meta_labels: Array[Label] = []
var _save_load_slot_load_buttons: Array[Button] = []
var _save_load_slot_overwrite_buttons: Array[Button] = []
var _save_load_slot_delete_buttons: Array[Button] = []
var _world_seed_input: LineEdit = null
var _world_seed_code_label: Label = null
var _world_seed_random_button: Button = null
var _world_seed_user_locked: bool = false
var _save_load_close_button: Button = null
var _save_load_cancel_button: Button = null
var _save_load_auto_title_label: Label = null
var _save_load_slot_title_labels: Array[Label] = []
var _save_load_slot_cards: Array[PanelContainer] = []
var _save_load_slot_thumbs: Array[TextureRect] = []
var _save_load_autosave_path: String = DEFAULT_SAVE_PATH
var _save_load_manual_paths: Array[String] = [
	"user://save_slot_1.json",
	"user://save_slot_2.json",
	"user://save_slot_3.json",
]

# GDD [UI-05] 생명 위협 알림: 잠깐 떴다가 저절로 사라진다. 누를 것도, 지도를 막는 것도 없다
var _death_warning_panel: PanelContainer = null
var _death_warning_list: VBoxContainer = null
var _death_warning_tween: Tween = null
var _swarm_alert: SwarmAlert = null # 소음에 좀비가 몰려올 때 화면을 붉게 물들이는 경고
var _relic_fanfare: RelicFanfare = null # 유물을 얻으면 가운데에 잠깐 뜨는 연출
var _pending_relics: Array[Dictionary] = [] # 다른 창이나 움직임이 끝나면 보여 줄 유물
var _shown_relic: Dictionary = {}
var _relic_glow_tween: Tween = null
var _bag_blink_tween: Tween = null
var _bag_over_notice: PanelContainer = null # 가방이 넘쳐 이동하지 못할 때 잠깐 뜨는 이유
var _bag_over_notice_label: Label = null
var _bag_over_notice_tween: Tween = null
var _selected_equip_slot: String = "" # 가방에서 능력치를 보려고 고른 장비 칸
var _last_tapped_equip_slot: String = ""
var _last_equip_tap_msec: int = 0
var _growth_notice_panel: PanelContainer = null # 행동으로 스탯이 오른 것을 알리는, 저절로 사라지는 알림
var _growth_notice_list: VBoxContainer = null
var _growth_notice_tween: Tween = null
var _shown_growth: Dictionary = {} # 지금 떠 있는 알림의 내용. 가려지면 다시 대기열로 돌린다
var _shown_discoveries: Array[Dictionary] = []
var _first_guide_panel: PanelContainer = null # 첫 플레이 안내 카드. 알려 준 행동을 하면 저절로 사라진다
var _first_guide_title: Label = null
var _first_guide_text: Label = null
var _first_guide_step: StringName = &""
var _first_guide_tween: Tween = null
var _first_guide_hold: Array = [] # 안내를 눌러 닫은 순간의 상황. 이 상황이 바뀔 때까지 다음 안내를 미룬다
var _pending_discoveries: Array[Dictionary] = [] # 아직 알리지 못한 특수 타일 발견
var _gun_shots: Array[Dictionary] = [] # 이번 전투에서 쏜 총소리 {"level", "coord"}. 적은 전투가 끝난 뒤에 듣는다
var _pending_growth: Dictionary = {} # 아직 알리지 못한 성장 {스탯: 오르기 전 기본값}
var _death_warning_acks: Dictionary = {} # 수치마다 마지막으로 알린 [날, 단계]

var _add_one_button: Button = null
var _remove_one_button: Button = null
var _add_five_button: Button = null
var _fill_over_limit_button: Button = null
var _clear_cards_button: Button = null
var _use_item_button: Button = null
var _forage_button: Button = null

var _wash_button: Button = null
var _collect_water_button: Button = null
var _campfire_button: Button = null
var _overtime_button: Button = null
var _burn_nest_button: Button = null
var _trade_button: Button = null
var _deep_search_button: Button = null
var _radio_button: Button = null
var _research_button: Button = null
var _cook_meat_button: Button = null # 물 끓이기와 함께 불이 타는 칸에서만 나온다
var _boil_water_button: Button = null
var _trap_button: Button = null
var _survival_action_hint_label: Label = null
var _dock_tent_button: Button = null # 텐트가 있고, 치면 더 안전한 칸에서만 나온다
var _dock_tent_label: Label = null
var _tent_night: Array = [] # 텐트를 켠 칸과 날짜. 저장하지 않는다
var _dock_end_turn_button: Button = null # 행동력 표시 겸 턴 종료
var _dock_ap_label: Label = null
var _dock_end_turn_label: Label = null
var _dock_ap_tween: Tween = null
var _test_combat_button: Button = null
var _save_button: Button = null
var _load_button: Button = null
var _save_mode_button: Button = null
var _game_mode_button: Button = null
var _save_meta_label: Label = null
const SUPPORTED_LOCALES: Array[String] = ["ko", "en", "ja"]
const CARD_ASPECT_RATIO: float = 504.0 / 710.0
const COLOR_CARD_INK_TITLE: Color = Color(0.95, 0.90, 0.78, 0.96)
const COLOR_CARD_INK_DESC: Color = Color(0.84, 0.80, 0.70, 0.92)
const ENEMIES_DATA_PATH: String = "res://data/enemies.json"
const CONDITIONS_DATA_PATH: String = "res://data/conditions.json"
const POIS_DATA_PATH: String = "res://data/pois.json"
const CARDS_LOCALE_CSV_PATH: String = "res://locale/cards.csv"

static var _card_translations_registered: bool = false
static var _card_catalog_cache: Dictionary = {}

var _last_save_meta: Dictionary = {}
var _auto_save_path: String = DEFAULT_SAVE_PATH
var _hud_locale: String = "ko"
var _locale_button: Button = null
var _printed_ink_shader: Shader = null
var _printed_ink_material: ShaderMaterial = null
var _printed_ink_grain_tex: Texture2D = null
var _card_text_rect_cache: Dictionary = {}
var _popup_enemy_card_slot: CenterContainer = null
var _last_combat_popup_enemy_id: String = ""
var _last_combat_popup_enemy_name: String = ""
var _condition_cards_row: HBoxContainer = null
var _tile_card_preview_row: HBoxContainer = null


func _ready() -> void:
	_apply_mobile_frame_limit(false)
	if not DisplayServer.is_touchscreen_available(): # 마우스로 끌어도 터치처럼 목록이 움직이게 한다
		Input.emulate_touch_from_mouse = true
	_user_settings = UserSettings.load_all(_settings_path)
	_setup_audio()
	_ensure_item_translations_loaded()
	PhraseTranslation.install()
	_legacy_log_bar_user_visible = show_log_bar_on_start
	_legacy_inspector_user_visible = show_tile_inspector_on_start
	_build_ui()
	_root_control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # 하위 컨트롤이 물려받는다
	get_window().title = GAME_TITLE
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	apply_responsive_layout()
	if _game_state == null:
		_bind_game_state(_find_autoload_game_state())
	_sync_translation_server_locale()
	if auto_bind_sibling_map_view and _hex_map_view == null:
		_bind_hex_map_view(_find_sibling_hex_map_view())
	call_deferred("_ensure_foraging_system")
	_append_log("안내", "주황 테두리 안의 칸을 두 번 눌러 이동", COLOR_MUTED)
	refresh_from_state()
	if auto_open_main_menu_on_ready and is_inside_tree():
		auto_save_enabled = true
		call_deferred("open_main_menu", _main_menu_save_path)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_apply_mobile_frame_limit(true)
			if _audio != null:
				_audio.set_paused(true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_apply_mobile_frame_limit(false)
			if _audio != null:
				_audio.set_paused(false)


static func get_mobile_frame_limit(in_background: bool) -> int:
	return MOBILE_BACKGROUND_MAX_FPS if in_background else MOBILE_MAX_FPS


func _apply_mobile_frame_limit(in_background: bool, is_mobile: bool = OS.has_feature("mobile")) -> void:
	if not is_mobile:
		return
	Engine.max_fps = get_mobile_frame_limit(in_background)
	if MOBILE_LOW_PROCESSOR_MODE:
		OS.low_processor_usage_mode = true


func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null
	skip_motion()
	if get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)
	_unbind_foraging_system()
	_unbind_game_state()
	_unbind_hex_map_view()


# ==============================================================================
# 외부 연동 / 주입 API (테스트 및 씬 연결용)
# ==============================================================================
func set_game_state(game_state: Node) -> void:
	_bind_game_state(game_state)
	_ensure_item_translations_loaded()
	_sync_translation_server_locale()
	if _foraging_system != null and _foraging_system.has_method("set_game_state"):
		_foraging_system.call("set_game_state", _game_state)
	refresh_from_state()


func get_game_state() -> Node:
	return _game_state


func bind_hex_map_view(map_view: Node) -> void:
	_bind_hex_map_view(map_view)
	_ensure_foraging_system()
	_sync_tile_info_from_map_view()


func set_foraging_system(foraging_system: RefCounted) -> void:
	_bind_foraging_system(foraging_system)
	refresh_from_state()


func get_foraging_system() -> RefCounted:
	return _foraging_system


func refresh_from_state() -> void:
	if not _ui_built:
		return

	if _game_state == null or not is_instance_valid(_game_state):
		_day_label.text = "- / -"
		_ap_label.text = "행동력 - / -"
		if _top_temp_label != null:
			_top_temp_label.text = "외기 -.-℃"
		_hp_label.text = "체력 -/-"
		_stress_label.text = "정신력 -/-"
		_hunger_label.text = "허기 -/-"
		_thirst_label.text = "갈증 -/-"
		if _infection_label != null:
			_infection_label.text = "감염 -/-"
		if _body_temp_label != null:
			_body_temp_label.text = "체온 -.-℃"
		if _outdoor_temp_label != null:
			_outdoor_temp_label.text = "외기 -.-℃"
		_cards_label.text = "배낭 - / 40"
		_move_warning_label.text = "[!] 상태 미연결"
		_move_warning_label.add_theme_color_override("font_color", COLOR_WARN)
		_move_warning_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_WARN))
		if _recent_cards_label != null:
			_recent_cards_label.text = "최근 카드: 없음"
		_refresh_usable_cards_ui()
		_update_stats_display()
		_update_traces_display()
		_update_threat_forecast_display(-1, false)
		_update_game_mode_display()
		_refresh_active_effects_ui()
		_update_alive_display(true, false)
		_set_controls_enabled(false, 0, false)
		return

	var current_day: int = int(_game_state.get("day"))
	var current_ap: int = int(_game_state.get("current_ap"))
	var max_ap: int = int(_game_state.get("max_ap"))
	_update_day_display(current_day)
	_update_ap_display(current_ap, max_ap)

	if _game_state.has_method("get_vitals"):
		var vitals: Variant = _game_state.call("get_vitals")
		if vitals is Dictionary:
			_update_vitals_display(vitals as Dictionary)

	var card_count: int = 0
	var max_cards: int = 40
	var is_over_limit: bool = false
	if _game_state.has_method("get_card_count"):
		card_count = int(_game_state.call("get_card_count"))
	if _game_state.has_method("get_card_limit"):
		max_cards = int(_game_state.call("get_card_limit"))
	if _game_state.has_method("can_move_with_inventory"):
		is_over_limit = not bool(_game_state.call("can_move_with_inventory"))
	else:
		is_over_limit = card_count > max_cards
	_update_inventory_display(card_count, max_cards, is_over_limit)
	_update_stats_display()
	_update_traces_display()
	_update_threat_forecast_display(current_day, true)
	_update_save_mode_display()
	_update_game_mode_display()
	_update_save_meta_display()
	_sync_tile_info_from_map_view()
	_refresh_active_effects_ui()
	_update_alive_display(_is_player_alive(), true)
	_update_bgm()


# ==============================================================================
# 조작 메서드 (카드 테스트, 채집, 일차 전환, 테스트 전투, 리셋)
# ==============================================================================
func add_test_card(allow_overflow: bool = true, write_log: bool = true) -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		if write_log:
			_append_log("카드", "GameState 없음", COLOR_WARN)
		return false
	if not _game_state.has_method("add_card"):
		return false

	var base_id: String = TEST_CARD_POOL[(_next_test_card_seq - 1) % TEST_CARD_POOL.size()]
	var card: Dictionary = {
		"id": "%s_%d" % [base_id, _next_test_card_seq],
	}
	var added: bool = bool(_game_state.call("add_card", card, allow_overflow))
	if added:
		_next_test_card_seq += 1
		if write_log:
			_append_log("카드", "+%s" % str(card["id"]), COLOR_MUTED)
	return added


func add_test_cards(count: int, allow_overflow: bool = true, write_log: bool = true) -> int:
	if count <= 0:
		return 0
	var added_count: int = 0
	for _i: int in range(count):
		if add_test_card(allow_overflow, false):
			added_count += 1
		else:
			break
	if added_count > 0 and write_log:
		_append_log("카드", "테스트 카드 +%d장" % added_count, COLOR_MUTED)
	return added_count


func fill_to_over_limit() -> int:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("카드", "GameState 없음", COLOR_WARN)
		return 0

	var current_count: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
	var card_limit: int = int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40
	var needed: int = (card_limit + 1) - current_count
	if needed <= 0:
		_append_log("카드", "이미 %d/%d 초과 상태" % [current_count, card_limit], COLOR_WARN)
		return 0

	var added_count: int = add_test_cards(needed, true, false)
	if added_count > 0:
		_append_log("카드", "%d/%d 초과 테스트 (이동 차단)" % [current_count + added_count, card_limit], COLOR_WARN)
	return added_count


func remove_last_card() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("카드", "GameState 없음", COLOR_WARN)
		return false
	if not _game_state.has_method("get_card_count") or not _game_state.has_method("remove_card_at"):
		return false

	var count: int = int(_game_state.call("get_card_count"))
	if count <= 0:
		return false

	var removed: Variant = _game_state.call("remove_card_at", count - 1)
	if removed is Dictionary and not (removed as Dictionary).is_empty():
		var removed_id: String = str((removed as Dictionary).get("id", "card"))
		_append_log("카드", "-%s" % removed_id, COLOR_MUTED)
		return true
	return false


func clear_cards() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		return
	if _game_state.has_method("clear_cards"):
		_game_state.call("clear_cards")
		_append_log("카드", "인벤토리 전체 비움", COLOR_MUTED)


## 내 턴을 끝낸다. 적 턴 → (조우하면 전투) → 하루 마무리 순서이며, 새 날짜를 돌려준다.
## 전투가 시작되면 0을 돌려주고, 전투와 전리품을 마친 뒤 _continue_turn_end()가 나머지를 처리한다. 진행할 수 없으면 -1.
func trigger_next_day() -> int:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("일차", "GameState 없음", COLOR_WARN)
		return -1
	if not _is_player_alive():
		_append_log("일차", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return -1
	if _is_player_victory():
		_append_log("일차", "이미 클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return -1
	if has_pending_map_event():
		_append_log("일차", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return -1
	if not _game_state.has_method("advance_day") or is_manual_combat_active():
		return -1

	_turn_encounter = {}
	_guide_horde()
	_lead_trackers()
	_last_enemy_turn_report = _advance_map_enemies_on_turn_end()
	var encounters: Array = _last_enemy_turn_report.get("encounters", []) as Array
	if not encounters.is_empty():
		var coord: Vector2i = _get_current_player_coord()
		_is_turn_ending = true
		_turn_encounter = {"coord": coord, "encounters": encounters.duplicate(true), "outcome": &""}
		if _trigger_map_enemy_overlap_combat(coord, &"enemy_turn", encounters):
			return 0
		_turn_encounter = {}
	return _finish_turn()


## 적 턴의 전투와 전리품이 모두 끝났으면 미뤄 둔 하루 마무리를 한다. 처리했으면 true.
func _continue_turn_end() -> bool:
	if not _is_turn_ending or is_manual_combat_active() or has_pending_loot_offer():
		return false
	_finish_turn()
	return true


## 체온 계산에 쓰는 잠자리 정보
func _get_camp_context(tile_summary: Dictionary) -> Dictionary:
	var poi_type: StringName = StringName(tile_summary.get("poi_type", &""))
	return {"campfire": bool(tile_summary.get("has_campfire", false)) or poi_type == SpecialTiles.HOT_SPRING, "cave": poi_type == &"cave", "tent": bool(tile_summary.get("tent", false))}


func _find_tent() -> int:
	var best: int = -1
	var cards: Array = _game_state.call("get_cards")
	for i: int in range(cards.size()): # 여러 개면 가장 낡은 것부터 쓴다
		if cards[i]["id"] == "tent" and (best < 0 or _get_tent_uses(cards[i]) < _get_tent_uses(cards[best])):
			best = i
	return best


func _get_tent_uses(card: Dictionary) -> int:
	return int(card.get("durability", GameStateScript.get_max_durability("tent"))) # 횟수가 없던 때의 텐트는 새것으로 본다


## 텐트를 치면 이 칸의 잠자리가 더 안전해지는지. 이미 안전하거나, 적과 흔적 때문에 텐트가 소용없으면 false.
func _can_tent_help(tile: Dictionary) -> bool:
	if _find_tent() < 0:
		return false
	var marks: Dictionary = _get_current_traces_summary_for_sleep()
	return not bool(_game_state.call("evaluate_sleep_zone", tile.merged({"tent": false}, true), marks)["is_safe"]) and bool(_game_state.call("evaluate_sleep_zone", tile.merged({"tent": true}, true), marks)["is_safe"])


func is_tent_on() -> bool:
	return _tent_night == [_get_current_player_coord(), int(_game_state.get("day"))]


## 오늘 밤 텐트에서 잘지 켜고 끈다. 칸을 옮기거나 하루가 지나면 저절로 꺼진다.
func toggle_tent() -> void:
	_tent_night = [] if is_tent_on() else [_get_current_player_coord(), int(_game_state.get("day"))]
	_refresh_tent_button(true)
	if is_end_turn_confirm_visible():
		_refresh_end_turn_confirm(_get_current_ap())


func _refresh_tent_button(interactive: bool) -> void:
	var index: int = _find_tent()
	_dock_tent_button.visible = index >= 0 and _can_tent_help(_get_known_sleep_summary())
	if not _dock_tent_button.visible:
		return
	_dock_tent_button.disabled = not interactive
	_dock_tent_button.self_modulate = TENT_ON_TINT if is_tent_on() else Color.WHITE
	_dock_tent_label.text = _tr("ui.tent.on" if is_tent_on() else "ui.tent.off", "", [_get_tent_uses(_game_state.call("get_card_at", index)), GameStateScript.get_max_durability("tent")])


## 켜 둔 텐트를 한 번 쓴다. 밤사이 적이 다가와 소용없게 됐으면 아끼고 false를 돌려준다.
func _spend_tent(tile: Dictionary) -> bool:
	if not is_tent_on() or not _can_tent_help(tile):
		return false
	var index: int = _find_tent()
	var card: Dictionary = _game_state.call("get_card_at", index)
	var left: int = _get_tent_uses(card) - 1
	if left <= 0:
		_game_state.call("remove_card_at", index)
		_append_log("텐트", "텐트에서 잤습니다. 낡은 텐트가 찢어져 버렸습니다", COLOR_CAUTION)
		return true
	card["durability"] = left
	_game_state.call("update_card_at", index, card)
	_append_log("텐트", "텐트에서 잤습니다 (남은 횟수 %d)" % left, COLOR_OK)
	return true


## 하루 마무리: 밤사이 상태 변화와 휴식, 자동 저장, 새로운 적 출현, 아침 결과 창.
func _finish_turn() -> int:
	_is_turn_ending = false
	if not _is_player_alive() or _is_player_victory():
		return -1
	_resume_event_after_sleep = not _turn_encounter.is_empty() # 전투로 미뤄졌거나 후퇴한 칸의 이벤트를 아침에 띄운다
	var before_vitals: Dictionary = _game_state.call("get_vitals") as Dictionary if _game_state.has_method("get_vitals") else {}
	var sleep_tile_summary: Dictionary = _get_current_tile_summary_for_sleep()
	var sleep_traces_summary: Dictionary = _get_current_traces_summary_for_sleep()
	sleep_tile_summary["tent"] = _spend_tent(sleep_tile_summary)
	var zone_info: Dictionary = {
		"zone": &"safe",
		"is_safe": true,
		"zone_label": "안전 구역",
		"zone_badge": "SAFE ZONE",
		"reason": "평온한 지형",
		"stress_relief": 4,
	}
	if _game_state.has_method("evaluate_sleep_zone"):
		var eval_v: Variant = _game_state.call("evaluate_sleep_zone", sleep_tile_summary, sleep_traces_summary)
		if eval_v is Dictionary:
			zone_info = eval_v as Dictionary

	if "camp_context" in _game_state:
		_game_state.set("camp_context", _get_camp_context(sleep_tile_summary))
	var next_day: int = int(_game_state.call("advance_day"))
	_pass_hunting_night(next_day) # 자동 저장보다 먼저 처리해 불러와도 결과가 남게 한다
	_pass_crisis_night(next_day)
	if _is_player_alive() and bool(_game_state.call("is_thaw_eve")):
		_append_log("날씨", "따뜻한 바람이 불어옵니다. 하루만 더 버티면 됩니다", COLOR_OK)
	_pass_nest_night(next_day)
	_pass_trader_night(next_day)
	var companion_lines: PackedStringArray = _pass_companion_night()
	if _foraging_system != null: # 잠자리의 위험은 옅어지기 전의 흔적으로 이미 정했다
		_foraging_system.call("decay_traces", ForagingSystem.get_turn_traces_decay(_game_state))
	var rest_res: Dictionary = {}
	if _is_player_alive() and _game_state.has_method("apply_sleep_rest_recovery"):
		var rest_v: Variant = _game_state.call("apply_sleep_rest_recovery", zone_info)
		if rest_v is Dictionary:
			rest_res = rest_v as Dictionary
	var night_grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if night_grid != null and _is_player_alive():
		_log_special_effect(SpecialTiles.apply_stay(night_grid, _game_state, next_day))

	var after_vitals: Dictionary = _game_state.call("get_vitals") as Dictionary if _game_state.has_method("get_vitals") else {}

	var spawned_enemies: Array[Dictionary] = []
	if _is_player_alive() and not _is_player_victory():
		if night_grid != null:
			night_grid.despawn_far_enemies()
		spawned_enemies = _spawn_dynamic_map_enemies_on_turn_end(next_day)
	_last_enemy_turn_report["spawned"] = spawned_enemies
	var autosave_res: Dictionary = _handle_sleep_autosave() # 먼 적을 지우고 새 적을 놓은 뒤에 저장해야 이어해도 같다

	_last_sleep_summary = {
		"day": next_day,
		"zone": rest_res.get("zone", zone_info.get("zone", &"safe")),
		"is_safe": bool(rest_res.get("is_safe", zone_info.get("is_safe", true))),
		"zone_label": str(rest_res.get("zone_label", zone_info.get("zone_label", "안전 구역"))),
		"zone_badge": str(rest_res.get("zone_badge", zone_info.get("zone_badge", "SAFE ZONE"))),
		"reason": str(rest_res.get("reason", zone_info.get("reason", ""))),
		"stress_before": int(rest_res.get("stress_before", before_vitals.get("stress", 0))),
		"stress_after": int(rest_res.get("stress_after", after_vitals.get("stress", 0))),
		"stress_delta": int(rest_res.get("stress_delta", int(after_vitals.get("stress", 0)) - int(before_vitals.get("stress", 0)))),
		"requested_stress_relief": int(rest_res.get("requested_stress_relief", zone_info.get("stress_relief", 0))),
		"applied_effect_label": str(rest_res.get("applied_effect_label", "")),
		"companion_text": "\n".join(companion_lines),
		"hp_delta": int(after_vitals.get("hp", 0)) - int(before_vitals.get("hp", 0)),
		"rest_report": (_game_state.get("last_rest_report") as Dictionary).duplicate(true) if _game_state.get("last_rest_report") is Dictionary else {},
		"hunger_delta": int(after_vitals.get("hunger", 0)) - int(before_vitals.get("hunger", 0)),
		"thirst_delta": int(after_vitals.get("thirst", 0)) - int(before_vitals.get("thirst", 0)),
		"body_temp": float(after_vitals.get("body_temp", 36.5)),
		"body_temp_delta": float(after_vitals.get("body_temp", 36.5)) - float(before_vitals.get("body_temp", 36.5)),
		"outdoor_temp": float(after_vitals.get("outdoor_temp", 20.0)),
		"outdoor_temp_delta": float(after_vitals.get("outdoor_temp", 20.0)) - float(before_vitals.get("outdoor_temp", 20.0)),
		"autosaved": bool(autosave_res.get("saved", false)),
		"save_coord": autosave_res.get("coord", _get_current_player_coord()),
		"save_mode": String(autosave_res.get("mode", _get_current_save_mode())),
		"saved_at": str((autosave_res.get("meta", {}) as Dictionary).get("saved_at", "")) if autosave_res.get("meta", null) is Dictionary else "",
		"enemy_encounter": _turn_encounter.duplicate(true),
		"enemies_moved_count": (_last_enemy_turn_report.get("moved", []) as Array).size(),
		"enemies_spawned_count": spawned_enemies.size(),
	}

	refresh_from_state()
	if not _is_player_alive():
		_resume_event_after_sleep = false
		close_sleep_summary_modal()
		_record_run_history_once(&"game_over")
	elif _is_player_victory():
		_resume_event_after_sleep = false
		close_sleep_summary_modal()
		_record_run_history_once(&"victory")
		var target_days: int = _get_target_survival_days()
		_append_log("클리어", "%d/%d일 생존 달성!" % [next_day, target_days], COLOR_OK)
		_show_victory_popup(next_day, target_days)
	else:
		var fc: Dictionary = get_current_threat_forecast(next_day)
		var tier_label: String = str(fc.get("tier_label", "평온"))
		var zone_tag: String = str(_last_sleep_summary.get("zone_label", "안전 구역"))
		var stress_d: int = int(_last_sleep_summary.get("stress_delta", 0))
		var rest_report: Dictionary = _last_sleep_summary["rest_report"]
		if not rest_report.is_empty():
			_append_log("휴식", _format_rest_report(rest_report), COLOR_OK if int(rest_report["hp_delta"]) >= 0 else COLOR_WARN)
		_place_due_stories()
		_mutation_due = _foraging_system != null and EndingSystem.should_mutate(_game_state, float(_foraging_system.call("roll_unit")))
		_append_log("일차", "%d일차 시작 (%s · 정신력%s · 위협:%s)" % [next_day, zone_tag, _format_signed(GameStateScript.to_sanity_delta(stress_d)), tier_label], COLOR_OK)
		if show_sleep_summary_on_rest and _ui_built:
			show_sleep_summary_modal(_last_sleep_summary)
		else:
			_run_morning_event()
	return next_day


## 자는 동안의 체력 변화와 이유를 한 줄로 적는다. 예: 수면 체력 +5: 기본 +3 · 남은 행동력 3 +6 · 식중독 50%
func _format_rest_report(report: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if int(report["heal"]) > 0:
		parts.append("기본 +%d" % int(report["base"]))
		if int(report["ap_bonus"]) > 0:
			parts.append("남은 행동력 %d개 +%d" % [int(report["ap"]), int(report["ap_bonus"])])
	var lost_ids: Dictionary = {}
	for loss: Dictionary in report["losses"]:
		lost_ids[loss["id"]] = true
	var is_blocked: bool = int(report["pct"]) <= 0
	for id: StringName in report["factors"]:
		var pct: int = RestRecovery.FACTOR_PCT[id]
		if is_blocked and (pct > 0 or lost_ids.has(id)): # 회복이 없는 밤에는 줄이는 비율이 뜻이 없고, 피해는 아래에 따로 적는다
			continue
		parts.append("%s: 회복 %d%%" % [RestRecovery.FACTOR_LABELS[id], pct])
	for loss: Dictionary in report["losses"]:
		parts.append("%s -%d" % [RestRecovery.FACTOR_LABELS[loss["id"]], int(loss["amount"])])
	if is_blocked:
		parts.append("회복 없음")
	elif int(report["hp_delta"]) < int(report["heal"]) - int(report["total_loss"]):
		parts.append("체력 가득")
	return "수면 체력 %s: %s" % [_format_signed(int(report["hp_delta"])), " · ".join(parts)]


## 아침 결과 창을 닫은 뒤 띄울 이벤트. 적 턴에 전투가 있었으면 지금 칸의 이벤트까지 이어서 확인한다.
func _run_morning_event() -> void:
	if _resume_event_after_sleep:
		_resume_event_after_sleep = false
		_resume_tile_event()
	elif _mutation_due or CompanionSystem.is_camp_done(_game_state) or not CompanionSystem.get_due_event(_game_state).is_empty():
		_try_story_event(_get_current_player_coord(), false)


func trigger_forage() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("채집", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("채집", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("채집", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("채집", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}

	var foraging: RefCounted = _ensure_foraging_system()
	if foraging == null or not foraging.has_method("forage_current_tile"):
		_append_log("채집", "HexMapView 미연결", COLOR_WARN)
		return {"ok": false, "reason": &"missing_foraging_system"}

	_action_spawned_enemy = false
	_encounter_deferred = true
	var res_variant: Variant = foraging.call("forage_current_tile", true, _game_state, use_loot_confirm_dialog)
	_encounter_deferred = false
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_forage_result"}

	var res: Dictionary = res_variant as Dictionary
	if bool(res.get("ok", false)) or StringName(res.get("reason", &"")) == &"nothing_found":
		_finish_first_guide(FirstGuide.FORAGE)
	if bool(res.get("ok", false)):
		_run_forage_count += 1
		_play_sfx(&"sfx_forage")
	refresh_from_state()

	if not bool(res.get("ok", false)):
		var reason: StringName = StringName(res.get("reason", &""))
		match reason:
			&"insufficient_ap":
				_append_log("채집", "실패: AP 부족 (턴 종료 필요)", COLOR_WARN)
			&"not_forageable":
				_append_log("채집", "실패: 채집 불가 지형", COLOR_WARN)
			&"tile_depleted":
				_append_log("채집", "고갈된 시설 — 추가 파밍 불가", COLOR_WARN)
			&"nothing_found":
				_append_log("채집", "재방문 수색: 소득 없음 (AP-%d)" % int(res.get("ap_cost", 0)), COLOR_CAUTION)
				_flush_encounter()
				_handle_ironman_autosave(&"forage")
			_:
				_append_log("채집", "거절: %s" % String(reason), COLOR_MUTED)
		return res

	if int(res.get("infection_added", 0)) > 0:
		_append_log("감염", "시설 수색으로 감염 +%d" % int(res["infection_added"]), COLOR_CAUTION)
	if not (res.get("extra_card", {}) as Dictionary).is_empty():
		_append_log("유물", _tr("ui.log.relic_extra", "낡은 등산 배낭: %s 1장 추가", [_get_item_display_name(res["extra_card"], false)]), COLOR_OK)
	if res.get("lab_coord", null) is Vector2i:
		_append_log("단서", _tr("ui.log.lab_clue", "연구소 위치를 알아냈습니다: %s", [_format_target_direction("lab_coord")]), COLOR_OK)
		if _hex_map_view != null:
			_hex_map_view.queue_redraw()
	var card_dict: Dictionary = res.get("card", {}) as Dictionary
	var card_display: String = _get_item_display_name(card_dict, true)
	var ap_cost: int = int(res.get("ap_cost", 0))
	var bonus_cards: Array = res.get("bonus_cards", []) as Array
	if bool(res.get("card_deferred", false)) and not card_dict.is_empty():
		present_loot_offer([card_dict] + bonus_cards, "채집 전리품")
	if not bonus_cards.is_empty():
		card_display = _format_found_cards([card_dict] + bonus_cards)
	_append_relic_log(res.get("added_relic", {}))
	_append_log(
		"채집",
		"%s%s (AP-%d%s)" % [
			"발견:" if bool(res.get("card_deferred", false)) else "+",
			card_display,
			ap_cost,
			" · 흔적+%d" % int(res["traces_added"]) if int(res["traces_added"]) > 0 else "",
		],
		COLOR_OK
	)
	if not _flush_encounter():
		var coord_val: Vector2i = res.get("coord", Vector2i.ZERO) as Vector2i
		_try_run_map_event(coord_val, &"forage")
	_handle_ironman_autosave(&"forage")
	return res


## 찾은 물건의 이름을 나열한다. 같은 물건은 ×개수로 묶는다.
func _format_found_cards(cards: Array) -> String:
	var counts: Dictionary = {} # 이름 -> 개수
	for card: Dictionary in cards:
		var item_name: String = _get_item_display_name(card, true)
		counts[item_name] = int(counts.get(item_name, 0)) + 1
	return ", ".join(counts.keys().map(func(item_name: String) -> String: return item_name if counts[item_name] == 1 else "%s ×%d" % [item_name, counts[item_name]]))


## 대기 중인, 적이 다가오는 이벤트나 이동 중 소음을 알리는 창을 띄운다. 띄웠거나 아직 대기 중이면 true.
func _flush_encounter() -> bool:
	if not _encounter_queued:
		return _present_move_noise()
	var is_noise: bool = _encounter_enemy != NO_COORD
	var map_grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var is_gone: bool = map_grid == null or map_grid.get_hostile_entity_at(_encounter_enemy).is_empty() if is_noise else _foraging_system == null or int(_foraging_system.get("traces")) <= 0
	if not _is_player_alive() or _is_player_victory() or is_gone:
		_clear_encounter() # 그사이 싸워 물리쳤거나 흔적이 사라졌다
		return _is_player_alive() and not _is_player_victory() and _present_move_noise()
	if has_pending_map_event() or is_manual_combat_active() or has_pending_loot_offer():
		return true
	var here: Vector2i = _get_current_player_coord()
	var source: Vector2i = _encounter_source if _encounter_source != NO_COORD else here
	var enemy_coord: Vector2i = _encounter_enemy
	var noise: Dictionary = _encounter_noise
	_clear_encounter()
	var event_key: String = "ui.noise_event" if is_noise else "ui.traces_event"
	var offer: Dictionary = _foraging_system.call("build_tracker_event_offer", here, ForagingSystem.NOISE_EVENT_ID if is_noise else ForagingSystem.TRACKER_EVENT_ID, _game_state, int(noise.get("level", 0))) as Dictionary
	offer["title"] = _tr(event_key + ".title", str(offer["title"]))
	offer["description"] = _tr(event_key + ".desc", str(offer["description"]))
	for key: StringName in [&"safe", &"risky"]:
		offer["choices"][key]["label"] = _tr("ui.noise_event.%s" % key, str(offer["choices"][key]["label"]))
	if is_noise:
		offer["approacher"] = enemy_coord # 나타난 것은 소리가 났을 때 이미 알렸다
		if noise.get("cause", &"") == &"move":
			offer["description"] = "%s\n%s" % [_tr("ui.move_noise.%d" % int(noise["level"])), offer["description"]]
		if int(noise.get("woken", 0)) > 0:
			offer["description"] += "\n" + _tr("ui.noise.woken", "", [int(noise["woken"])])
	else:
		var approacher: Dictionary = _foraging_system.call("spawn_approacher", source, _next_encounter_seq, _game_state, not _action_spawned_enemy, true) as Dictionary
		if not approacher.is_empty():
			_next_encounter_seq += 1
			offer["approacher"] = approacher["coord"]
			_append_log("흔적", _tr("ui.traces.log.followed", "흔적을 따라 %s %d칸 거리에서 적이 다가옵니다", [tr(_get_direction_label(source, approacher["coord"])), HexGrid.hex_distance(source, approacher["coord"])]), COLOR_WARN)
	return present_map_event(offer)


## 이동 중 소리를 냈지만 새 적은 오지 않았을 때, 무슨 소리였고 누가 들었는지 창으로 알린다.
func _present_move_noise() -> bool:
	if _move_noise.is_empty():
		return false
	if has_pending_map_event() or is_manual_combat_active() or has_pending_loot_offer():
		return true
	var report: Dictionary = _move_noise
	_move_noise = {}
	var level: int = int(report["level"])
	var offer: Dictionary = _foraging_system.call("build_move_noise_offer", report, _game_state) as Dictionary
	var heard: String = _tr("ui.move_noise.heard", "", [int(report["radius"]), int(report["listeners"])]) if int(report["listeners"]) > 0 else _tr("ui.move_noise.quiet")
	offer["title"] = _tr("ui.move_noise.title", "", [level])
	offer["description"] = "%s\n%s" % [_tr("ui.move_noise.%d" % level), heard]
	offer["choices"][&"safe"]["label"] = _tr("ui.move_noise.go")
	return present_map_event(offer)


func _clear_encounter() -> void:
	_encounter_noise = {}
	_encounter_queued = false
	_encounter_source = NO_COORD
	_encounter_enemy = NO_COORD


## 화면 기준 방위 (타일 좌표 대신 플레이어가 바로 알아볼 수 있는 방향)
func _get_direction_label(from_coord: Vector2i, to_coord: Vector2i) -> String:
	return HexGrid.get_direction_label(from_coord, to_coord)


func _resolve_pending_encounter(choice: StringName, pending: Dictionary, foraging: RefCounted) -> Dictionary:
	var ev: Dictionary = foraging.call("resolve_tracker_event", choice, pending.get("coord", Vector2i.ZERO), _game_state, -1.0, pending["event_id"], int(pending.get("noise_level", 0))) as Dictionary
	if not bool(ev.get("ok", false)):
		return ev
	ev["title"] = pending["title"]
	ev["choice_label"] = pending["choices"][ev["choice"]]["label"]
	_run_event_count += 1
	var deltas_text: String = _format_event_deltas(ev["vital_deltas"] as Dictionary)
	var is_combat: bool = bool(ev["combat_triggered"])
	var map_grid: Variant = _resolve_active_hex_grid()
	var enemy_coord: Vector2i = pending.get("approacher", NO_COORD) as Vector2i
	var has_map_enemy: bool = map_grid != null and enemy_coord != NO_COORD
	var outcome_text: String = "발각되어 전투" if is_combat else ("아직 들키지 않음, 소리 난 곳을 벗어나야 함" if ev["source"] == &"noise" else "추적을 따돌림")
	if ev["choice"] == ForagingSystem.TRACKER_CHOICE_SMOKE:
		outcome_text = "적을 따돌림, 이번 턴에는 이 칸에 있으면 들키지 않음"
		if map_grid != null:
			map_grid.call("deploy_smoke")
	if has_map_enemy and not is_combat and int(ev["approach_steps"]) > 0:
		var moved_to: Vector2i = map_grid.call("approach_player", enemy_coord, int(ev["approach_steps"])) as Vector2i
		_show_approach_trap(map_grid)
		outcome_text = "적이 1칸 다가옴" if moved_to != enemy_coord else "적이 다가오지 못함"
	elif not is_combat and int(ev["approach_steps"]) > 0:
		outcome_text = "위협이 지나감"
	_last_event_summary = "%s(%s): %s" % [ev["title"], ev["choice_label"], outcome_text]
	refresh_from_state()
	var is_noise: bool = ev["source"] == &"noise"
	var traces_text: String = " · 흔적%s" % _format_signed(int(ev["traces_delta"])) if int(ev["traces_delta"]) != 0 else ""
	_append_log("소음" if is_noise else "흔적", "%s · %s%s · %s" % [ev["choice_label"], outcome_text, traces_text, deltas_text], COLOR_WARN if bool(ev["combat_triggered"]) else COLOR_OK)
	ev["combat_transitioned"] = false
	if bool(ev["combat_triggered"]):
		# 맵에 배치된 적이 플레이어 칸까지 들어와 싸운다. 배치된 적이 없거나 길이 막혔으면 맵과 무관한 조우로 대신한다.
		if has_map_enemy:
			if is_noise: # 몰려온 좀비 가운데 가까운 둘이 함께 덮친다
				for other: Vector2i in (map_grid.get("noise_alert").get("swarm", []) as Array).slice(1, NOISE_AMBUSH_COUNT):
					map_grid.call("approach_player", other, 99)
					_show_approach_trap(map_grid)
			map_grid.call("approach_player", enemy_coord, 99)
			_show_approach_trap(map_grid)
			var player_coord: Vector2i = _get_current_player_coord()
			if not (map_grid.call("get_hostile_entity_at", player_coord) as Dictionary).is_empty():
				ev["combat_transitioned"] = _trigger_map_enemy_overlap_combat(player_coord, ev["source"])
		if not bool(ev["combat_transitioned"]):
			ev["combat_transitioned"] = start_manual_combat([{"preset": &"zombie"}] if is_noise else [{"preset": &"raider"}], is_noise, "소음 조우" if is_noise else "흔적 조우")
		if _active_combat_session != null and is_manual_combat_active():
			_active_combat_session.set_meta("keep_traces", true) # 흔적은 이미 정리했으므로 전투 후 0으로 지우지 않는다
			for enemy: Dictionary in _active_combat_session.get("enemies") as Array:
				enemy["hp"] = maxi(1, ceili(float(enemy["hp"]) * float(ev["enemy_hp_ratio"])))
			_refresh_manual_combat_ui()
		if map_grid != null:
			map_grid.get("noise_alert").clear()
	else:
		_show_event_result_popup(ev, PackedStringArray(), "%s · %s" % [outcome_text, deltas_text], COLOR_OK)
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"map_event")
	return ev


func _ensure_item_translations_loaded() -> bool:
	var items_ok: bool = false
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script != null and foraging_script.has_method("ensure_item_translations_loaded"):
		items_ok = bool(foraging_script.call("ensure_item_translations_loaded"))
	var cards_ok: bool = _ensure_card_translations_loaded()
	return items_ok or cards_ok


static func _ensure_card_translations_loaded(
	csv_path: String = CARDS_LOCALE_CSV_PATH,
	force_reload: bool = false
) -> bool:
	if _card_translations_registered and not force_reload:
		return true

	var loaded_by_locale: Dictionary = {}
	var base_no_ext: String = csv_path.get_basename()
	for loc_code: String in SUPPORTED_LOCALES:
		var tr_path: String = "%s.%s.translation" % [base_no_ext, loc_code]
		if ResourceLoader.exists(tr_path):
			var tr_res: Resource = load(tr_path)
			if tr_res is Translation:
				var tr_inst: Translation = tr_res as Translation
				TranslationServer.add_translation(tr_inst)
				loaded_by_locale[loc_code] = tr_inst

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
	_card_translations_registered = true
	return true


static func load_category_card_catalog(category: StringName, force_reload: bool = false) -> Dictionary:
	var cat_key: StringName = StringName(String(category).strip_edges().to_lower())
	if _card_catalog_cache.has(cat_key) and not force_reload:
		return _card_catalog_cache[cat_key] as Dictionary

	var data_path: String = ""
	var section_key: String = ""
	match cat_key:
		&"enemy":
			data_path = ENEMIES_DATA_PATH
			section_key = "enemies"
		&"condition":
			data_path = CONDITIONS_DATA_PATH
			section_key = "conditions"
		&"poi":
			data_path = POIS_DATA_PATH
			section_key = "pois"
		_:
			return {}

	var entries: Dictionary = {}
	var aliases: Dictionary = {}
	if not data_path.is_empty() and FileAccess.file_exists(data_path):
		var file: FileAccess = FileAccess.open(data_path, FileAccess.READ)
		if file != null:
			var raw_text: String = file.get_as_text()
			file.close()
			var parsed: Variant = JSON.parse_string(raw_text)
			if parsed is Dictionary:
				var parsed_dict: Dictionary = parsed as Dictionary
				var raw_aliases: Variant = parsed_dict.get("aliases", {})
				if raw_aliases is Dictionary:
					for ak: Variant in (raw_aliases as Dictionary).keys():
						aliases[str(ak).strip_edges().to_lower()] = str((raw_aliases as Dictionary)[ak]).strip_edges().to_lower()
				var src: Variant = parsed_dict.get(section_key, parsed_dict)
				if src is Dictionary:
					for key: Variant in (src as Dictionary).keys():
						var cid: String = str(key).strip_edges().to_lower()
						var ev: Variant = (src as Dictionary)[key]
						if cid.is_empty() or not (ev is Dictionary):
							continue
						var entry: Dictionary = (ev as Dictionary).duplicate(true)
						entry["id"] = cid
						entry["card_path"] = str(entry.get("card_path", "")).strip_edges()
						entry["name_key"] = str(entry.get("name_key", "")).strip_edges()
						entry["desc_key"] = str(entry.get("desc_key", "")).strip_edges()
						entries[cid] = entry

	var catalog: Dictionary = {"entries": entries, "aliases": aliases}
	_card_catalog_cache[cat_key] = catalog
	return catalog


static func resolve_enemy_card_id(enemy_id: String, enemy_name: String = "") -> String:
	var catalog: Dictionary = load_category_card_catalog(&"enemy")
	var entries: Dictionary = catalog.get("entries", {}) as Dictionary
	var aliases: Dictionary = catalog.get("aliases", {}) as Dictionary
	var norm_id: String = enemy_id.strip_edges().to_lower()
	if not norm_id.is_empty():
		if entries.has(norm_id):
			return norm_id
		if aliases.has(norm_id):
			var mapped: String = str(aliases[norm_id])
			if entries.has(mapped):
				return mapped

	var norm_name: String = enemy_name.strip_edges().to_lower()
	if not norm_name.is_empty():
		if norm_name.contains("무리") or norm_name.contains("거구") or norm_name.contains("우두머리") or norm_name.contains("horde"):
			return "horde"
		if norm_name.contains("추적") or norm_name.contains("seeker") or norm_name.contains("stalker"):
			return "seeker"
		if norm_name.contains("들개") or norm_name.contains("hound") or norm_name.contains("dog"):
			return "hound"
		if norm_name.contains("약탈") or norm_name.contains("raider") or norm_name.contains("scavenger"):
			return "raider"
		if norm_name.contains("좀비") or norm_name.contains("zombie"):
			return "zombie"
	return norm_id


static func get_category_card_definition(category: StringName, entry_id: String) -> Dictionary:
	var cat_key: StringName = StringName(String(category).strip_edges().to_lower())
	var catalog: Dictionary = load_category_card_catalog(cat_key)
	var entries: Dictionary = catalog.get("entries", {}) as Dictionary
	var aliases: Dictionary = catalog.get("aliases", {}) as Dictionary
	var norm_id: String = entry_id.strip_edges().to_lower()
	if norm_id.is_empty():
		return {}
	if entries.has(norm_id):
		return (entries[norm_id] as Dictionary).duplicate(true)
	if aliases.has(norm_id):
		var mapped: String = str(aliases[norm_id])
		if entries.has(mapped):
			return (entries[mapped] as Dictionary).duplicate(true)
	return {}


static func get_category_card_path(category: StringName, entry_id: String, require_exists: bool = false) -> String:
	var def: Dictionary = get_category_card_definition(category, entry_id)
	var candidate: String = str(def.get("card_path", "")).strip_edges()
	if candidate.is_empty():
		return ""
	if require_exists and not (ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate)):
		return ""
	return candidate


func get_locale_code() -> String:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_locale"):
		var state_loc: String = str(_game_state.call("get_locale")).strip_edges().to_lower()
		if not state_loc.is_empty():
			return state_loc
	return _hud_locale if not _hud_locale.is_empty() else "ko"


func _sync_translation_server_locale() -> String:
	var code: String = get_locale_code()
	_hud_locale = code
	if TranslationServer.get_locale().strip_edges().to_lower() != code:
		TranslationServer.set_locale(code)
	return code


func set_locale_code(next_locale: String) -> String:
	var code: String = next_locale.strip_edges().to_lower()
	if code.is_empty():
		code = "ko"
	_hud_locale = code
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_locale"):
		_game_state.call("set_locale", code)
	TranslationServer.set_locale(code)
	refresh_localization()
	_apply_motion_setting()
	_refresh_sound_controls()
	_refresh_console_menu_texts()
	return code


func _format_locale_button_text(locale_code: String) -> String:
	match locale_code.strip_edges().to_lower():
		"en":
			return "Lang: EN"
		"ja":
			return "言語: 日本語"
		_:
			return "언어: 한국어"


func _update_locale_buttons() -> void:
	var btn_text: String = _format_locale_button_text(get_locale_code())
	if _locale_button != null and is_instance_valid(_locale_button):
		_locale_button.text = btn_text


func cycle_locale() -> String:
	var cur: String = get_locale_code()
	var idx: int = SUPPORTED_LOCALES.find(cur)
	var next_code: String = SUPPORTED_LOCALES[(idx + 1) % SUPPORTED_LOCALES.size()] if idx >= 0 else SUPPORTED_LOCALES[0]
	return set_locale_code(next_code)


func _on_locale_button_pressed() -> void:
	cycle_locale()


func refresh_localization() -> void:
	_ensure_item_translations_loaded()
	_sync_translation_server_locale()
	if not _ui_built:
		return
	_update_locale_buttons()
	_refresh_bound_texts()
	refresh_from_state()
	_render_log_lines()
	_refresh_manual_combat_ui()
	if _backpack_popup_panel != null and is_instance_valid(_backpack_popup_panel):
		_refresh_backpack_modal()
	if _loot_popup_panel != null and is_instance_valid(_loot_popup_panel) and not _pending_loot_offer.is_empty():
		_refresh_loot_dialog()
	if is_trade_open():
		_refresh_trade_window()
	if _main_menu_layer != null and is_instance_valid(_main_menu_layer) and _main_menu_layer.visible:
		open_main_menu(_main_menu_save_path)
	if _combat_popup_layer != null and is_instance_valid(_combat_popup_layer) and _combat_popup_layer.visible and not _last_combat_popup_enemy_id.is_empty():
		_refresh_combat_popup_enemy_card(_last_combat_popup_enemy_id, _last_combat_popup_enemy_name)
	_sync_tile_info_from_map_view()
	if not _focused_tile_summary.is_empty():
		update_tile_info(_focused_tile_summary)


func _translate_item_key(key: String, fallback: String) -> String:
	var clean_key: String = key.strip_edges()
	if clean_key.is_empty():
		return fallback
	_ensure_item_translations_loaded()
	_sync_translation_server_locale()
	var translated: String = tr(clean_key)
	if translated.is_empty() or translated == clean_key:
		return fallback
	return translated.replace("\\n", "\n")


func _get_item_display_name(card_or_id: Variant, include_charges: bool = true) -> String:
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	var name_key: String = ""
	var fallback_name: String = ""
	var charges: int = -1
	var max_charges: int = -1

	if card_or_id is Dictionary:
		var d: Dictionary = card_or_id as Dictionary
		name_key = str(d.get("name_key", "")).strip_edges()
		fallback_name = str(d.get("korean_name", "")).strip_edges()
		if fallback_name.is_empty():
			fallback_name = str(d.get("label", "")).strip_edges()
		if d.has("charges"):
			charges = maxi(0, int(d.get("charges", 0)))
			max_charges = maxi(charges, int(d.get("max_charges", charges)))
	if name_key.is_empty() and foraging_script != null and foraging_script.has_method("get_item_name_key"):
		name_key = str(foraging_script.call("get_item_name_key", card_or_id)).strip_edges()
	if fallback_name.is_empty() and foraging_script != null and foraging_script.has_method("get_item_label"):
		fallback_name = str(foraging_script.call("get_item_label", card_or_id, false)).strip_edges()
	if fallback_name.is_empty():
		if card_or_id is Dictionary:
			fallback_name = str((card_or_id as Dictionary).get("id", "아이템"))
		else:
			fallback_name = str(card_or_id)

	var base_name: String = _translate_item_key(name_key, fallback_name)
	if include_charges and charges >= 0 and max_charges > 0:
		return "%s (%d/%d)" % [base_name, charges, max_charges]
	return base_name


func _get_item_display_description(card_or_id: Variant) -> String:
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	var desc_key: String = ""
	var fallback_desc: String = ""
	if card_or_id is Dictionary:
		var d: Dictionary = card_or_id as Dictionary
		desc_key = str(d.get("desc_key", "")).strip_edges()
		fallback_desc = str(d.get("description", "")).strip_edges()
	if desc_key.is_empty() and foraging_script != null and foraging_script.has_method("get_item_desc_key"):
		desc_key = str(foraging_script.call("get_item_desc_key", card_or_id)).strip_edges()
	if fallback_desc.is_empty() and foraging_script != null and foraging_script.has_method("get_item_description"):
		fallback_desc = str(foraging_script.call("get_item_description", card_or_id)).strip_edges()
	return _translate_item_key(desc_key, fallback_desc)


func trigger_collect_water() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("채수", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("채수", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("채수", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("채수", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}

	var foraging: RefCounted = _ensure_foraging_system()
	if foraging == null or not foraging.has_method("collect_polluted_water"):
		_append_log("채수", "맵 미연결", COLOR_WARN)
		return {"ok": false, "reason": &"missing_foraging_system"}

	var coord: Vector2i = _get_current_player_coord()
	var res_variant: Variant = foraging.call("collect_polluted_water", coord, _game_state, 1)
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_collect_water_result"}
	var res: Dictionary = res_variant as Dictionary
	refresh_from_state()
	if not bool(res.get("ok", false)):
		var reason: StringName = StringName(res.get("reason", &""))
		if reason == &"missing_empty_bottle":
			_append_log("채수", "불가: 빈 물병 필요 (생수병 비우기 또는 다 마신 뒤 사용)", COLOR_CAUTION)
		else:
			_append_log("채수", "불가: %s" % _format_survival_block_reason(reason), COLOR_WARN)
		return res

	var card_d: Dictionary = res.get("card", {}) as Dictionary
	if int(res.get("filled", 0)) > 1:
		_append_log("채수", "빈 물병 %d개를 모두 채웠습니다" % int(res["filled"]), COLOR_OK)
	var filled_note: String = "빈 물병에 채움" if bool(res.get("used_empty_bottle", false)) else "신규 획득"
	_append_log(
		"채수",
		"%s (%s, AP-%d · 감염 +%d)" % [_get_item_display_name(card_d, true), filled_note, int(res.get("ap_cost", 1)), int(res.get("infection_added", 0))],
		COLOR_OK
	)
	_handle_ironman_autosave(&"collect_water")
	return res


func trigger_wash() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("씻기", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("씻기", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("씻기", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("씻기", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}

	var foraging: RefCounted = _ensure_foraging_system()
	if foraging == null or not foraging.has_method("wash_near_water"):
		_append_log("씻기", "맵 미연결", COLOR_WARN)
		return {"ok": false, "reason": &"missing_foraging_system"}

	var coord: Vector2i = _get_current_player_coord()
	var res_variant: Variant = foraging.call("wash_near_water", coord, _game_state, 1)
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_wash_result"}
	var res: Dictionary = res_variant as Dictionary
	refresh_from_state()
	if not bool(res.get("ok", false)):
		var reason: StringName = StringName(res.get("reason", &""))
		_append_log("씻기", "불가: %s" % _format_survival_block_reason(reason), COLOR_WARN)
		return res

	_append_log(
		"씻기",
		"감염 %d→%d (AP-%d)" % [
			int(res.get("infection_before", 0)),
			int(res.get("infection_after", 0)),
			int(res.get("ap_cost", 1)),
		],
		COLOR_OK
	)
	_handle_ironman_autosave(&"wash")
	return res


func trigger_use_campfire() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("모닥불", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("모닥불", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("모닥불", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("모닥불", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}
	if is_manual_combat_active():
		return {"ok": false, "reason": &"in_combat"}

	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			foraging = foraging_script.new(null, _game_state, -1) as RefCounted
	if foraging == null or not foraging.has_method("use_campfire"):
		_append_log("모닥불", "생존 시스템 미연결", COLOR_WARN)
		return {"ok": false, "reason": &"missing_foraging_system"}

	var res_variant: Variant = foraging.call("use_campfire", _game_state, 1)
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_campfire_result"}
	var res: Dictionary = res_variant as Dictionary
	refresh_from_state()
	if not bool(res.get("ok", false)):
		var reason: StringName = StringName(res.get("reason", &""))
		_append_log("모닥불", "불가: %s" % _format_survival_block_reason(reason), COLOR_WARN)
		return res

	if bool(res["placed"]):
		_show_campfire_lit(res, int(res["ap_cost"]))
	else:
		_play_sfx(&"sfx_campfire_ignite")
		_append_log("모닥불", "몸을 데웠습니다 (체온 %.1f→%.1f℃ · AP-%d)" % [float(res["body_temp_before"]), float(res["body_temp_after"]), int(res["ap_cost"])], COLOR_OK)
	_handle_ironman_autosave(&"campfire")
	return res


## 불을 새로 피운 뒤의 소리, 지도, 기록. warmth는 GameState.warm_body_temp의 결과다.
func _show_campfire_lit(warmth: Dictionary, ap_cost: int) -> void:
	_play_sfx(&"sfx_campfire_ignite")
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")
	_sync_tile_info_from_map_view()
	_append_log("모닥불", "불을 피웠습니다. 이 칸을 떠나면 꺼집니다 (체온 %.1f→%.1f℃ · AP-%d)" % [float(warmth["body_temp_before"]), float(warmth["body_temp_after"]), ap_cost], COLOR_OK)


func _get_campfire_plan() -> Dictionary:
	var foraging: Variant = _resolve_backpack_foraging()
	return foraging.call("get_campfire_plan", _game_state) if foraging != null and _game_state != null and is_instance_valid(_game_state) else {"source": "", "recipe": &"", "ap_cost": 1}


## 무리하기: 체력을 내고 행동력 1을 더 얻는다. 행동력이 남아 있어도 된다 (GameState.use_overtime)
func trigger_overtime() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or has_pending_map_event() or is_manual_combat_active():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = _game_state.call("use_overtime") as Dictionary
	refresh_from_state()
	if bool(res["ok"]):
		_play_sfx(&"sfx_card_use")
		_append_log("무리하기", "지친 몸을 일으켜 행동력 1을 짜냈습니다 (체력 -%d)" % int(res["hp_cost"]), COLOR_CAUTION)
		_handle_ironman_autosave(&"overtime")
	return res


func _on_overtime_pressed() -> void:
	var res: Dictionary = trigger_overtime()
	_show_action_result_feedback(_get_action_name("overtime"), bool(res["ok"]), _tr("ui.action.overtime_done", "행동력 +1 (체력 -%d)", [int(res["hp_cost"])]) if bool(res["ok"]) else _format_survival_block_reason(res["reason"]))


func _is_on_campfire() -> bool:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return grid != null and grid.has_tile_campfire(grid.player_coord)


## 불이 타는 칸의 행동(고기 굽기, 물 끓이기). 조합 탭의 같은 레시피를 그대로 실행한다.
func trigger_campfire_recipe(recipe_id: StringName) -> Dictionary:
	if _game_state == null or not _is_player_alive() or _is_player_victory() or has_pending_map_event() or is_manual_combat_active():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = _resolve_backpack_foraging().call("craft_deterministic", recipe_id, _game_state) as Dictionary
	refresh_from_state()
	if bool(res["ok"]):
		_play_sfx(&"sfx_craft_ok")
		_append_log("모닥불", "%s 확정 제작" % _get_item_display_name(res["output_card"], true), COLOR_OK)
		_handle_ironman_autosave(&"craft")
	return res


func _get_campfire_recipe_block_reason(action_id: String) -> StringName:
	var preview: Dictionary = _resolve_backpack_foraging().call("preview_craft_deterministic", CAMPFIRE_ACTIONS[action_id], _game_state)
	return StringName("missing_%s" % preview["missing_ids"][0]) if preview["reason"] == &"missing_ingredients" else preview["reason"]


func _on_campfire_recipe_pressed(action_id: String) -> void:
	var res: Dictionary = trigger_campfire_recipe(CAMPFIRE_ACTIONS[action_id])
	var is_ok: bool = bool(res["ok"])
	_show_action_result_feedback(_get_action_name(action_id), is_ok, _tr("ui.action.made", "%s 완성", [_get_item_display_name(res["output_card"], true)]) if is_ok else _format_survival_block_reason(res["reason"]))


func get_place_trap_block_reason() -> StringName:
	var grid: Variant = _resolve_active_hex_grid()
	if grid == null or not grid.has_method("get_tile_trap"):
		return &"missing_hex_grid"
	if is_manual_combat_active():
		return &"in_combat"
	if int(_game_state.call("count_cards_by_id", TRAP_ITEM_ID)) <= 0:
		return &"no_trap"
	if int(grid.call("get_tile_trap", _get_current_player_coord())) > 0:
		return &"trap_present"
	return &"insufficient_ap" if _get_current_ap() < 1 else &""


## 지금 서 있는 칸에 덫을 놓는다. 남은 내구도가 덫이 버티는 횟수가 된다.
func trigger_place_trap(card_index: int = -1) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return {"ok": false, "reason": &"action_blocked"}
	var reason: StringName = get_place_trap_block_reason()
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var cards: Array = _game_state.call("get_cards") as Array
	if card_index < 0 or card_index >= cards.size() or str(cards[card_index].get("id", "")) != TRAP_ITEM_ID:
		card_index = cards.find_custom(func(card: Dictionary) -> bool: return str(card.get("id", "")) == TRAP_ITEM_ID)
	if not bool(_game_state.call("consume_ap", 1)):
		return {"ok": false, "reason": &"insufficient_ap"}
	var uses: int = maxi(1, int(cards[card_index].get("durability", TRAP_DEFAULT_USES)))
	_game_state.call("remove_card_at", card_index)
	_resolve_active_hex_grid().call("set_tile_trap", _get_current_player_coord(), uses)
	if HuntingSystem.is_on_trail(_resolve_active_hex_grid(), _get_current_player_coord()):
		_append_log("덫", _tr("ui.log.trap_on_trail", "발자국 길목에 덫을 놓았습니다 (남은 횟수 %d). 자리를 비우고 하루를 보내면 걸릴 수 있습니다", [uses]), COLOR_OK)
	else:
		_append_log("덫", _tr("ui.log.trap_placed", "덫을 놓았습니다 (남은 횟수 %d). 좀비나 들개를 이쪽으로 끌어들이세요", [uses]), COLOR_OK)
	_finish_trap_action()
	return {"ok": true, "reason": &"", "uses": uses}


## 놓아둔 덫을 AP 없이 다시 챙긴다. 쓴 만큼 닳은 채로 돌아온다.
func trigger_pick_up_trap() -> Dictionary:
	var grid: Variant = _resolve_active_hex_grid()
	if grid == null or not _is_player_alive() or has_pending_map_event() or is_manual_combat_active():
		return {"ok": false, "reason": &"action_blocked"}
	var uses: int = int(grid.call("get_tile_trap", _get_current_player_coord()))
	if uses <= 0:
		return {"ok": false, "reason": &"no_trap"}
	_game_state.call("add_card", {"id": TRAP_ITEM_ID, "durability": uses})
	grid.call("set_tile_trap", _get_current_player_coord(), 0)
	_append_log("덫", _tr("ui.log.trap_picked", "덫을 거두었습니다 (남은 횟수 %d)", [uses]), COLOR_OK)
	_finish_trap_action()
	return {"ok": true, "reason": &"", "uses": uses}


func _finish_trap_action() -> void:
	_play_sfx(&"sfx_card_use")
	refresh_from_state()
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")
	_sync_tile_info_from_map_view()
	_handle_ironman_autosave(&"trap")


func _is_on_own_trap() -> bool:
	var grid: Variant = _resolve_active_hex_grid()
	return grid != null and grid.has_method("get_tile_trap") and int(grid.call("get_tile_trap", _get_current_player_coord())) > 0


func _on_trap_pressed() -> void:
	var is_pick_up: bool = _is_on_own_trap()
	var action_name: String = _get_action_name("trap")
	var res: Dictionary = trigger_pick_up_trap() if is_pick_up else trigger_place_trap()
	var is_ok: bool = bool(res["ok"])
	_show_action_result_feedback(action_name, is_ok, _tr("ui.action.trap_done", "남은 횟수 %d", [int(res["uses"])]) if is_ok else _format_survival_block_reason(res["reason"]))


## 적이 덫을 밟은 결과를 활동 로그에 남긴다. 보이지 않는 곳에서 걸렸으면 소리만 들린다.
func _log_trap_hit(hit: Dictionary) -> void:
	if hit.is_empty():
		return
	var victim: String = str((hit["victim"] as Dictionary).get("label", "적"))
	var grid: Variant = _resolve_active_hex_grid()
	if int(grid.call("get_visibility", hit["coord"])) != HexGrid.VisibilityState.VISIBLE:
		_append_log("덫", _tr("ui.log.trap_far", "멀리서 덫이 닫히는 소리가 들립니다"), COLOR_CAUTION)
	elif bool(hit["killed"]):
		_append_log("덫", _tr("ui.log.trap_killed", "%s이(가) 덫에 걸려 쓰러졌습니다", [victim]), COLOR_OK)
	else:
		_append_log("덫", _tr("ui.log.trap_hit", "%s이(가) 덫을 밟아 %d 피해 (체력 %d/%d)", [victim, int(hit["damage"]), int(hit["hp_left"]), int(hit["max_hp"])]), COLOR_OK)
	if bool(hit.get("broken", false)) and int(grid.call("get_visibility", hit["coord"])) == HexGrid.VisibilityState.VISIBLE:
		_append_log("덫", _tr("ui.log.trap_smashed", "감염된 거구가 덫을 부쉈습니다"), COLOR_WARN)
	elif int(hit["uses_left"]) <= 0:
		_append_log("덫", _tr("ui.log.trap_broke", "덫이 망가졌습니다"), COLOR_CAUTION)
	_play_sfx(&"sfx_hit_light")


func get_usable_card_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		return entries
	var cards_variant: Variant = _game_state.call("get_cards")
	if not (cards_variant is Array):
		return entries
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script == null:
		return entries

	var cards: Array = cards_variant as Array
	for i: int in range(cards.size()):
		if not (cards[i] is Dictionary):
			continue
		var card_dict: Dictionary = cards[i] as Dictionary
		if is_manual_combat_active() and ForagingSystem.is_pastime(card_dict): # 싸우는 중에는 읽거나 놀 수 없다
			continue
		var effect_variant: Variant = foraging_script.get_card_effect(card_dict)
		if effect_variant is Dictionary and not (effect_variant as Dictionary).is_empty():
			effect_variant["delta"] = ForagingSystem.get_adjusted_delta(card_dict, effect_variant, _game_state)
			entries.append({
				"index": i,
				"card": card_dict,
				"effect": effect_variant as Dictionary,
			})
	return entries


func select_usable_card_by_inventory_index(inv_index: int) -> bool:
	var entries: Array[Dictionary] = get_usable_card_entries()
	for pos: int in range(entries.size()):
		if int(entries[pos].get("index", -1)) == inv_index:
			_selected_usable_inventory_index = inv_index
			if _ui_built and _usable_card_selector != null and pos < _usable_card_selector.item_count:
				_usable_card_selector.select(pos)
				_update_usable_card_hint()
			return true
	return false


func trigger_use_card(card_index: int = -1) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("사용", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("사용", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("사용", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("사용", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}

	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			foraging = foraging_script.new(null, _game_state, -1) as RefCounted
	if foraging == null or not foraging.has_method("use_card_at"):
		_append_log("사용", "카드 효과 모듈 미연결", COLOR_WARN)
		return {"ok": false, "reason": &"missing_foraging_system"}

	var target_index: int = card_index
	if target_index < 0:
		if _ui_built and _usable_card_selector != null and not _usable_card_entries.is_empty():
			var sel: int = _usable_card_selector.selected
			if sel >= 0 and sel < _usable_card_entries.size():
				target_index = int(_usable_card_entries[sel].get("index", -1))
		elif _selected_usable_inventory_index >= 0:
			target_index = _selected_usable_inventory_index

	if target_index >= 0 and is_manual_combat_active() and ForagingSystem.is_pastime(_game_state.call("get_card_at", target_index)):
		return {"ok": false, "reason": &"in_combat"}
	var hp_before_use: int = int(_game_state.get("hp")) if _game_state.get("hp") != null else 0
	var res_variant: Variant = null
	_action_spawned_enemy = false
	_encounter_deferred = true
	if target_index >= 0:
		res_variant = foraging.call("use_card_at", target_index, _game_state)
	elif foraging.has_method("use_first_usable_card"):
		res_variant = foraging.call("use_first_usable_card", _game_state)
	_encounter_deferred = false
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_use_result"}

	var res: Dictionary = res_variant as Dictionary
	_selected_usable_inventory_index = -1
	clear_vital_preview()
	if bool(res.get("ok", false)) and _active_combat_session != null and _active_combat_session.has_method("sync_from_game_state"):
		var hp_after_use: int = int(_game_state.get("hp")) if _game_state.get("hp") != null else hp_before_use
		_active_combat_session.call("sync_from_game_state", hp_after_use - hp_before_use)
		_refresh_manual_combat_ui()
	refresh_from_state()
	if not bool(res.get("ok", false)):
		_append_log("사용", _format_survival_block_reason(&"ap_full") if res.get("reason") == &"ap_full" else "사용 가능한 소비/의약품 카드 없음", COLOR_MUTED)
		return res

	var card_dict: Dictionary = res.get("card", {}) as Dictionary
	var effect_dict: Dictionary = res.get("effect", {}) as Dictionary
	var delta_dict: Dictionary = effect_dict.get("delta", {}) as Dictionary
	var item_label: String = _get_item_display_name(card_dict, false)
	var delta_summary: String = _format_effect_deltas(delta_dict)
	if _game_state.has_method("record_consumable_use"):
		_game_state.call("record_consumable_use", card_dict, effect_dict)

	var charge_note: String = ""
	if bool(res.get("became_empty", false)):
		charge_note = " · 빈 물통 전환"
	elif int(res.get("remaining_charges", 0)) > 0:
		charge_note = " · 잔여 %d회" % int(res.get("remaining_charges", 0))
	var field: Dictionary = res.get("field", {}) as Dictionary
	if field.has("noise") and not field.has("reveal_radius"):
		delta_summary += " · " + _tr("ui.log.item_noise", "소음 %d단계", [int(field["noise"])])
	elif not field.is_empty():
		delta_summary = _tr("ui.log.flare", "주변 %d칸 정찰 · 새로 드러난 칸 %d · 소음 %d단계", [int(field["reveal_radius"]), int(res["revealed_tiles"]), int(field["noise"])])
	_append_log("사용", "%s (%s%s)" % [item_label, delta_summary, charge_note], COLOR_OK)
	if res.get("evac_coord", null) is Vector2i:
		_append_log("구조", _tr("ui.log.evac", "구조대가 응답했습니다. 대피 지점: %s", [_format_target_direction("evac_coord")]), COLOR_OK)
	if RestRecovery.BLEEDING_STOPPERS.has(str(card_dict.get("id", ""))) and bool(_game_state.call("is_bleeding")):
		_append_log("지혈", "오늘 밤은 출혈로 체력이 줄지 않습니다", COLOR_OK)
	_play_sfx(&"sfx_card_use")
	if bool(res.get("infection_treated", false)):
		_append_log("감염", _tr("ui.infection.treated", "감염 %d → %d · 진행 억제 %d일", [int(res["infection_before"]), int(res["infection_after"]), int(_game_state.get("infection_suppressed_days"))]), COLOR_OK)
	_flush_encounter()
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"use_card")
	return res


func has_pending_map_event() -> bool:
	return not _pending_map_event.is_empty()


func present_map_event(event_offer: Dictionary) -> bool:
	if not bool(event_offer.get("triggered", false)):
		return false
	if not _is_player_alive() or _is_player_victory():
		return false

	_pending_map_event = event_offer.duplicate(true)
	_refresh_event_choice_ui()
	refresh_from_state()
	var title: String = str(_pending_map_event.get("title", "맵 이벤트"))
	_append_log("이벤트", "%s 발생 — 선택 대기" % title, COLOR_CAUTION)
	return true


func trigger_resolve_map_event(choice: StringName) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("이벤트", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("이벤트", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("이벤트", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if _pending_map_event.is_empty():
		return {"ok": false, "reason": &"no_pending_event"}

	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			foraging = foraging_script.new(null, _game_state, -1) as RefCounted
	if foraging == null or not foraging.has_method("resolve_map_event"):
		return {"ok": false, "reason": &"missing_foraging_system"}

	var pending: Dictionary = _pending_map_event.duplicate(true)
	choice = EventChoices.normalize(pending["choices"], choice)
	if bool((pending["choices"][choice] as Dictionary).get("disabled", false)):
		return {"ok": false, "reason": &"missing_materials"}
	_clear_pending_map_event()
	if StringName(pending.get("event_id", &"")) in [ForagingSystem.TRACKER_EVENT_ID, ForagingSystem.NOISE_EVENT_ID]:
		return _resolve_pending_encounter(choice, pending, foraging)
	if StringName(pending.get("event_id", &"")) == ForagingSystem.MOVE_NOISE_EVENT_ID: # 알리기만 하는 창이라 결과 창 없이 하던 일을 잇는다
		refresh_from_state()
		_resume_tile_event()
		return {"ok": true, "event_id": ForagingSystem.MOVE_NOISE_EVENT_ID, "choice": choice, "combat_triggered": false}
	if EndingSystem.is_story_event(StringName(pending.get("event_id", &""))) or CompanionSystem.is_event(StringName(pending.get("event_id", &""))) or StringName(pending.get("event_id", &"")) == HuntingSystem.EVENT_HUNT:
		return _resolve_pending_story_event(choice, pending, foraging)

	var event_id: StringName = StringName(pending.get("event_id", &""))
	var coord: Vector2i = pending.get("coord", Vector2i.ZERO) as Vector2i
	var source: StringName = StringName(pending.get("source", &"move"))
	var is_trapped: bool = bool(foraging.call("is_event_trapped", event_id, choice, coord))

	# 판정이 있는 선택지만 주사위를 굴린다. 함정이면 판정까지 가지 않는다. combat_on_fail이면 실패 시 전투로 넘어간다
	var check_failed: bool = false
	var check_res: Dictionary = {}
	var pending_check_type: StringName = StringName(pending.get("check_type", &""))
	if bool((pending["choices"][choice] as Dictionary).get("check", false)) and not is_trapped:
		var check_opts: Dictionary = EventChoices.get_check_options(pending, choice)
		var chk_v: Variant = foraging.call("roll_check", pending_check_type, check_opts, _game_state)
		if chk_v is Dictionary:
			check_res = chk_v as Dictionary
			check_res["is_great"] = EventChoices.is_great(pending["choices"][choice], check_res)
			if check_opts.has("bonus_items"):
				check_res["summary_line"] = _format_event_check_result(check_res)
			log_check_result(check_res)
			_gain_check_exp(check_res)
			_play_check_dice(check_res)
			check_failed = not bool(check_res.get("success", true))

	_action_spawned_enemy = false
	_encounter_deferred = true
	var res_variant: Variant = foraging.call("resolve_map_event", event_id, choice, coord, source, _game_state, true, not check_failed, is_trapped, bool(check_res.get("is_great", false)))
	_encounter_deferred = false
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_event_result"}

	var ev: Dictionary = res_variant as Dictionary
	if not bool(ev.get("ok", false)):
		refresh_from_state()
		return ev

	if not check_res.is_empty():
		ev["check_result"] = check_res
		ev["check_failed"] = check_failed
	var combat_on_fail: bool = bool(pending.get("combat_on_fail", true))
	var should_start_combat: bool = bool(ev.get("combat_triggered", false)) or (check_failed and combat_on_fail)
	ev["combat_triggered"] = should_start_combat
	ev["combat_transitioned"] = false

	var title: String = str(ev.get("title", "맵 이벤트"))
	var choice_label: String = str(ev.get("choice_label", String(choice)))
	var deltas: Dictionary = ev.get("vital_deltas", {}) as Dictionary
	var parts: PackedStringArray = PackedStringArray()

	var card_labels: PackedStringArray = PackedStringArray()
	var card_detail_labels: PackedStringArray = PackedStringArray()
	var added_cards_variant: Variant = ev.get("added_cards", [])
	if added_cards_variant is Array:
		for item: Variant in (added_cards_variant as Array):
			if item is Dictionary:
				var card_dict: Dictionary = item as Dictionary
				card_labels.append(_format_card_reward_label(card_dict, false))
				card_detail_labels.append(_format_event_card_label(card_dict))
	if not card_labels.is_empty():
		parts.append("+%s" % ",".join(card_labels))
	var added_relic: Dictionary = ev.get("added_relic", {}) as Dictionary
	if not added_relic.is_empty():
		var relic_label: String = "유물 %s" % str(added_relic.get("name", added_relic.get("id", "")))
		parts.append("+%s" % relic_label)
		card_detail_labels.append(relic_label)

	var noise: Dictionary = ev["noise"]
	if is_trapped:
		parts.append("함정!")
	if not noise.is_empty():
		parts.append("소음 %d단계" % int(noise["level"]))
	if int(ev["traces_delta"]) != 0:
		parts.append("흔적%s" % _format_signed(int(ev["traces_delta"])))

	var delta_summary: String = _format_effect_deltas(deltas)
	if delta_summary != "효과 없음":
		parts.append(delta_summary)

	# 위험 선택지: 바로 전투하지 않고 2~3칸 밖에서 적이 다가온다. 방금 난 소리에 이미 몰려왔으면 더 부르지 않는다
	if (noise.get("swarm", []) as Array).is_empty() and _is_player_alive() and not is_trapped and (check_res.is_empty() or check_failed) and foraging.has_method("roll_event_approach"):
		var approacher: Dictionary = foraging.call("roll_event_approach", event_id, choice, coord, _next_encounter_seq, _game_state, -1.0, ForagingSystem.EVENT_APPROACH_FAIL_MULT if check_failed else 1.0) as Dictionary
		if not approacher.is_empty():
			_next_encounter_seq += 1
			_action_spawned_enemy = bool(approacher.get("is_new", false))
			ev["approacher"] = approacher["coord"]
			parts.append("%s %d칸 거리에서 적 접근" % [_get_direction_label(coord, approacher["coord"]), HexGrid.hex_distance(coord, approacher["coord"])])

	if not str(ev.get("story_note", "")).is_empty():
		parts.append(str(ev["story_note"]))
	_place_due_stories()

	_run_event_count += 1
	var detail_text: String = " · ".join(parts) if not parts.is_empty() else "변화 없음"
	_last_event_summary = "%s(%s): %s" % [title, choice_label, detail_text]
	refresh_from_state()
	_sync_tile_info_from_map_view() # 소진된 마커를 정보창에 반영

	var ev_color: Color = COLOR_WARN if should_start_combat or not noise.is_empty() or int(deltas.get("hp", 0)) < 0 else COLOR_OK
	_append_log("이벤트", "%s(%s): %s%s" % [title, choice_label, detail_text, " → 전투 돌입!" if should_start_combat else ""], ev_color)

	if should_start_combat and _is_player_alive() and not _is_player_victory():
		var fail_presets_v: Variant = pending.get("fail_enemy_presets", [])
		var enemy_list: Array = []
		if fail_presets_v is Array and not (fail_presets_v as Array).is_empty():
			enemy_list = (fail_presets_v as Array).duplicate(true)
		else:
			var single_preset: StringName = StringName(pending.get("fail_enemy_preset", &""))
			if not single_preset.is_empty():
				enemy_list = [{"preset": single_preset}]
		var show_dice: bool = motion_enabled and is_inside_tree() and _ui_built and int(check_res.get("die", 0)) > 0 and not EventRolls.is_fixed(check_res)
		if show_dice:
			_hold_motion_lock(DiceRollCard.ROLL_SEC) # '연출 줄이기'에서도 전투 창을 먼저 가린다
		var started: bool = start_manual_combat(enemy_list, false, "이벤트 실패 조우: %s" % title)
		ev["combat_transitioned"] = started
		if show_dice and started and is_manual_combat_active():
			_show_pre_combat_dice(ev, card_detail_labels, _format_event_deltas(deltas))
	else:
		# 적이 다가오는 이벤트가 함께 발동했으면 결과창을 닫은 뒤 _resume_tile_event()가 이어서 띄운다
		_show_event_result_popup(ev, card_detail_labels, _format_event_deltas(deltas) + ("\n[!] %s" % parts[parts.size() - 1] if ev.has("approacher") else ""), COLOR_WARN if ev.has("approacher") else ev_color)
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"map_event")
	return ev


func _try_run_map_event(coord: Vector2i, source: StringName) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		return {"triggered": false}
	if not _is_player_alive() or _is_player_victory():
		return {"triggered": false}
	if has_pending_map_event():
		return {"triggered": false, "reason": &"event_already_pending"}
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null or not foraging.has_method("get_tile_event_offer"):
		return {"triggered": false}
	# 전투·전리품 처리 중이면 마커를 남겨 두고, 끝난 뒤 _resume_tile_event()가 이어서 띄운다.
	if is_manual_combat_active() or has_pending_loot_offer():
		return {"triggered": false, "reason": &"busy"}

	var offer_variant: Variant = foraging.call("get_tile_event_offer", coord, source)
	if not (offer_variant is Dictionary):
		return {"triggered": false}

	var offer: Dictionary = offer_variant as Dictionary
	if not bool(offer.get("triggered", false)):
		return offer

	present_map_event(offer)
	return offer


## 전투·전리품·로드로 미뤄진 현재 타일의 이벤트를 이어서 띄운다 (마커가 없거나 소진됐으면 아무 일도 없다).
func _resume_tile_event() -> void:
	if _continue_turn_end():
		return
	if _flush_encounter():
		return
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid != null:
		var here: Vector2i = map_grid.get("player_coord") as Vector2i
		if _try_finish_special_ending(here):
			return
		if not bool(_try_run_map_event(here, &"resume").get("triggered", false)) and not _try_story_event(here, false):
			if not _try_hunting(here):
				_try_meet_trader()


# ==============================================================================
# F-1 멀티 엔딩: 이야기 이벤트, 엔딩 판정과 결과, 진행 상황 창
# ==============================================================================
## 특수 엔딩 도착 여부를 먼저 보고, 변이·연구소·생존자 이벤트를 차례로 확인한다.
func _try_story_event(coord: Vector2i, just_moved: bool) -> bool:
	if _game_state == null or _foraging_system == null or not _is_player_alive() or _is_player_victory():
		return false
	if has_pending_map_event() or is_manual_combat_active() or has_pending_loot_offer():
		return false
	if _try_finish_special_ending(coord):
		return true
	var grid: Variant = _resolve_active_hex_grid()
	var event_id: StringName = &""
	if _mutation_due:
		_mutation_due = false
		event_id = EndingSystem.EVENT_MUTATION
	elif not _lab_visit_done and grid != null and grid.get_poi_type(coord) == HexGrid.POI_LAB:
		event_id = EndingSystem.EVENT_LAB
	elif just_moved and EndingSystem.should_meet_survivors(_game_state, float(_foraging_system.call("roll_unit"))):
		event_id = EndingSystem.EVENT_SURVIVORS
	elif not CompanionSystem.get_due_event(_game_state).is_empty():
		return present_map_event(CompanionSystem.build_offer(CompanionSystem.get_due_event(_game_state), _game_state, coord))
	return not event_id.is_empty() and present_map_event(EndingSystem.build_offer(event_id, _game_state, coord))


func _resolve_pending_story_event(choice: StringName, pending: Dictionary, foraging: RefCounted) -> Dictionary:
	var event_id: StringName = pending["event_id"]
	var coord: Vector2i = pending["coord"]
	var check_res: Dictionary = {}
	if bool((pending["choices"][choice] as Dictionary).get("check", false)):
		check_res = foraging.call("roll_check", event_id, pending["check_options"], _game_state)
		check_res["is_great"] = EventChoices.is_great(pending["choices"][choice], check_res)
		check_res["summary_line"] = _format_event_check_result(check_res)
		log_check_result(check_res)
		_gain_check_exp(check_res)
		_play_check_dice(check_res)
	if event_id == EndingSystem.EVENT_LAB:
		_lab_visit_done = true
	_action_spawned_enemy = false
	_encounter_deferred = true
	var is_hunt: bool = event_id == HuntingSystem.EVENT_HUNT
	var is_success: bool = bool(check_res.get("success", true))
	var is_great: bool = bool(check_res.get("is_great", false))
	var ev: Dictionary = {}
	if CompanionSystem.is_event(event_id):
		ev = CompanionSystem.resolve(event_id, choice, is_success, _game_state, foraging, coord)
	else:
		ev = HuntingSystem.resolve(choice, is_success, _game_state, foraging, coord, is_great) if is_hunt else EndingSystem.resolve(event_id, choice, is_success, _game_state, foraging, coord, is_great)
	_encounter_deferred = false
	if not bool(ev.get("ok", false)):
		return ev
	ev["choice_label"] = pending["choices"][choice]["label"]
	if not check_res.is_empty():
		ev["check_result"] = check_res
		ev["check_failed"] = not bool(check_res["success"])
	_run_event_count += 1
	refresh_from_state()
	var deltas_text: String = _format_event_deltas(ev["vital_deltas"] as Dictionary)
	if not str(ev["story_note"]).is_empty():
		deltas_text = str(ev["story_note"]) if is_hunt and deltas_text == "효과 없음" else "%s\n%s" % [deltas_text, ev["story_note"]]
	var color: Color = COLOR_WARN if bool(ev.get("check_failed", false)) else COLOR_OK
	_append_log("사냥" if is_hunt else "이야기", "%s(%s): %s" % [ev["title"], ev["choice_label"], deltas_text.replace("\n", " · ")], color)
	if not _try_finish_special_ending(coord) and event_id != EndingSystem.EVENT_LAB: # 연구소에서 물러날 때는 알릴 결과가 없다
		var card_labels: PackedStringArray = PackedStringArray()
		for card: Dictionary in ev["added_cards"]:
			card_labels.append(_format_event_card_label(card))
		if is_hunt and not card_labels.is_empty():
			card_labels = PackedStringArray([HuntingSystem.describe_cards(ev["added_cards"].map(func(card: Dictionary) -> String: return card["id"]))])
		_show_event_result_popup(ev, card_labels, deltas_text, color)
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"map_event")
	return ev


# ==============================================================================
# 토끼·사슴 발자국과 사냥 (규칙은 HuntingSystem)
# ==============================================================================
func _get_animal_name(species: StringName) -> String:
	return _tr("ui.animal.%s" % species, str(HuntingSystem.SPECIES[species]["label"]))


## 방금 이동에서 발자국을 찾았거나 따라잡았으면 어느 쪽으로 이어지는지 알려 준다.
func _log_track_step(grid: HexGrid) -> void:
	var step: StringName = grid.last_track_step
	if not [&"found", &"step", &"near"].has(step):
		return
	var trail: Dictionary = grid.animal_trail
	var here: Vector2i = grid.player_coord
	var animal: String = _get_animal_name(trail["species"])
	var direction: String = tr(_get_direction_label(here, (trail["path"] as Array)[int(trail["found"]) + 1]))
	match step:
		&"found":
			_append_log("발자국", _tr("ui.log.tracks_found", "%s 발자국 발견. %s으로 이어집니다 (%d일 뒤 사라짐)", [animal, direction, HuntingSystem.TRAIL_DAYS]), COLOR_OK)
		&"step":
			_append_log("발자국", _tr("ui.log.tracks_step", "%s 발자국이 %s으로 이어집니다", [animal, direction]), COLOR_OK)
		&"near":
			_append_log("발자국", _tr("ui.log.tracks_near", "%s 발견! 바로 옆 %s에 있습니다", [animal, direction]), COLOR_OK)


func _pass_hunting_night(day: int) -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _is_player_alive():
		return
	var night: Dictionary = HuntingSystem.pass_night(grid, day)
	if night.is_empty():
		return
	var animal: String = _get_animal_name(night["species"])
	match night["event"]:
		&"caught":
			_game_state.call("discover_trait", "snare_catch")
			_append_log("사냥", _tr("ui.log.trap_caught", "덫에 %s 걸림! %s에 있습니다", [animal, tr(_get_direction_label(grid.player_coord, night["coord"]))]), COLOR_OK)
		&"faded":
			_append_log("발자국", _tr("ui.log.tracks_faded", "%s 발자국이 사라졌습니다", [animal]), COLOR_MUTED)
		&"stolen":
			_append_log("사냥", _tr("ui.log.catch_lost", "덫에 걸린 %s: 다른 짐승이 먼저 가져갔습니다", [animal]), COLOR_CAUTION)
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")


# ==============================================================================
# 10일마다 오는 한파와 좀비 떼 (규칙은 CrisisSystem)
# ==============================================================================
## 날이 바뀔 때 한 번 부른다. 위기를 예고·시작·종료하고, 진행 중인 좀비 떼의 방향을 잡는다.
func _pass_crisis_night(day: int) -> void:
	if not _is_player_alive():
		return
	var frostbite: int = int(_game_state.get("last_frostbite_loss"))
	if frostbite > 0:
		_append_log("한파", "추위에 떨며 잤습니다. 체력 -%d" % frostbite, COLOR_WARN)
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var before: Dictionary = CrisisSystem.get_crisis(_game_state, day - 1)
	var crisis: Dictionary = CrisisSystem.get_crisis(_game_state, day)
	var is_same: bool = not crisis.is_empty() and before.get("start", -1) == crisis["start"]
	if bool(before.get("active", false)) and not is_same:
		_finish_crisis(before, grid) # 떼가 물러가는 날 바로 한파 예고가 이어질 수 있다
	if not crisis.is_empty() and bool(crisis["active"]):
		var is_horde: bool = crisis["kind"] == CrisisSystem.HORDE
		if not is_same or not bool(before.get("active", false)):
			if is_horde and grid != null:
				var wave: Array = CrisisSystem.get_horde_wave(_game_state.get("difficulty"), crisis["index"])
				CrisisSystem.spawn_horde(grid, int(wave[0]) + int(wave[1]), CrisisSystem.get_horde_direction(_game_state, crisis["index"]), day, int(wave[1]))
				_game_state.call("discover_trait", "horde")
			_append_log("위기", _format_crisis_line(crisis), COLOR_WARN)
		if is_horde:
			_guide_horde(false) # 낮 동안 예상 경로를 보여 준다. 실제 방향은 적 턴 직전에 다시 정한다
		if _hex_map_view != null and is_instance_valid(_hex_map_view):
			_hex_map_view.call("queue_redraw")
	var forecast: Dictionary = CrisisSystem.get_forecast(_game_state, day)
	var before_forecast: Dictionary = CrisisSystem.get_forecast(_game_state, day - 1)
	if not forecast.is_empty() and before_forecast.get("start", -1) != forecast["start"]:
		_append_log("위기 예고", _format_crisis_line(forecast), COLOR_CAUTION)


## 적 턴 직전에 좀비 떼의 방향을 정한다. 이때 숨어 있으면 떼가 방향을 잃는다.
func _guide_horde(is_logged: bool = true) -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or CrisisSystem.count_horde(grid) <= 0:
		return
	var is_chasing: bool = CrisisSystem.guide_horde(grid, int(_foraging_system.call("get_traces")) if _foraging_system != null else 0)
	if not is_logged:
		return
	if is_chasing:
		_append_log("좀비 떼", "좀비 떼가 이쪽으로 다가옵니다", COLOR_WARN)
	else:
		_append_log("좀비 떼", "숨어 있어서 좀비 떼가 방향을 잃었습니다", COLOR_OK)


## 적 턴 직전에 가까운 약탈자가 흔적을 따라오게 한다.
func _lead_trackers() -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or _foraging_system == null:
		return
	if grid.lead_trackers(int(_foraging_system.call("get_traces"))) > 0:
		_append_log("흔적", "약탈자가 흔적을 따라오고 있습니다", COLOR_WARN)


func _finish_crisis(crisis: Dictionary, grid: HexGrid) -> void:
	if crisis["kind"] == CrisisSystem.COLD_WAVE:
		_append_log("위기", "한파가 물러갔습니다", COLOR_OK)
		return
	var gone: int = CrisisSystem.disperse_horde(grid) if grid != null else 0
	if gone > 0:
		_append_log("위기", "남은 적 %d체가 흩어졌습니다" % gone, COLOR_OK)
	else:
		_append_log("위기", "좀비 떼를 모두 물리쳤습니다", COLOR_OK)
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")


# ==============================================================================
# 좀비 둥지 (규칙은 NestSystem)
# ==============================================================================
func _pass_nest_night(day: int) -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _is_player_alive() or _is_player_victory():
		return
	var night: Dictionary = NestSystem.pass_night(grid, _game_state, day)
	for coord: Vector2i in night["spawned"]:
		_append_log("둥지", "%s 둥지에서 좀비가 나왔습니다" % _get_direction_label(grid.player_coord, coord), COLOR_CAUTION)
	if night["born"] != null:
		_append_log("둥지", "%s %d칸에 좀비 둥지가 생겼습니다. 놔두면 %d일마다 좀비가 나옵니다" % [_get_direction_label(grid.player_coord, night["born"]), HexGrid.hex_distance(grid.player_coord, night["born"]), NestSystem.SPAWN_DAYS], COLOR_WARN)
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")


func _is_on_nest() -> bool:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return grid != null and grid.nests.has(grid.player_coord)


## 서 있는 둥지를 횃불로 태우고, 안에 쌓여 있던 희귀 보급품을 전리품 창으로 보여 준다.
func trigger_burn_nest() -> Dictionary:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _is_player_alive() or _is_player_victory() or has_pending_map_event() or has_pending_loot_offer() or is_manual_combat_active():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = NestSystem.burn(grid, _game_state)
	if not bool(res["ok"]):
		return res
	_play_sfx(&"sfx_campfire_ignite")
	_append_log("둥지", "둥지를 태웠습니다. 주변이 한결 안전해졌습니다", COLOR_OK)
	refresh_from_state()
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")
	_sync_tile_info_from_map_view()
	_append_relic_log(res["added_relic"])
	present_loot_offer([{"id": res["reward"]}], "둥지 보급품")
	_handle_ironman_autosave(&"burn_nest")
	return res


func _on_burn_nest_pressed() -> void:
	var action_name: String = _get_action_name("burn_nest")
	var res: Dictionary = trigger_burn_nest()
	var is_ok: bool = bool(res["ok"])
	_show_action_result_feedback(action_name, is_ok, _tr("ui.action.burn_nest_done", "둥지 제거 (AP-%d)", [int(res["ap_cost"])]) if is_ok else _format_survival_block_reason(res["reason"]))


# ==============================================================================
# 떠돌이 상인과 생존자 캠프 (규칙은 TradeSystem)
# ==============================================================================
func _pass_trader_night(day: int) -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _is_player_alive() or _is_player_victory():
		return
	var night: Dictionary = TradeSystem.pass_night(grid, day)
	for _coord: Vector2i in night["left"]:
		_append_log("상인", "떠돌이 상인이 길을 떠났습니다", COLOR_MUTED)
	for arrival: Dictionary in night["born"]:
		var found: Dictionary = {"type": arrival["kind"], "category": "trader", "coord": arrival["coord"]}
		_append_log("상인" if arrival["kind"] == TradeSystem.MERCHANT else "캠프", _format_discovery(found), COLOR_OK)
		_pending_discoveries.append(found) # 아침 창이 닫힌 뒤에 뜬다
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")


## 동료가 밤사이 먹고, 떠나고, 함께 버틴 일을 기록한다. 아침 창에 적을 글을 돌려준다(먹은 일은 기록에만 남긴다).
func _pass_companion_night() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if _foraging_system == null or not _is_player_alive() or _is_player_victory() or CompanionSystem.get_members(_game_state).is_empty():
		return lines
	for note: Dictionary in CompanionSystem.pass_night(_game_state, float(_foraging_system.call("roll_unit"))):
		var args: Array = [_get_companion_name(note["id"])] if note.has("id") else []
		if note.has("item"):
			args.append(_get_item_display_name(note["item"], false))
		elif note.has("missed"):
			args.append_array([int(note["missed"]), CompanionSystem.MISSED_LIMIT])
		elif note["type"] == &"held":
			args.append(int(CompanionSystem.get_data(_game_state)["camp_left"]))
		var line: String = _tr("ui.companion.%s" % note["type"], "", args)
		_append_log("동료", line, COLOR_OK if note["type"] in [&"ate", &"held"] else COLOR_WARN)
		if note["type"] != &"ate":
			lines.append(line)
	if int(CompanionSystem.get_data(_game_state)["camp_left"]) > 0: # 여럿이 모여 지내는 밤에는 소리가 난다. 몰려온 적은 아침에 맞는다
		_encounter_deferred = true
		_foraging_system.call("make_noise", CompanionSystem.CAMP_NOISE, _get_current_player_coord(), &"companions", true, _game_state)
		_encounter_deferred = false
		_resume_event_after_sleep = _resume_event_after_sleep or _encounter_queued
	return lines


func _get_companion_name(id: String) -> String:
	return _tr("ui.companion.%s" % id, id)


## 날짜 창에 적는 동료의 끼니와 위험. 동료가 없으면 빈 글.
func _format_companions() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for member: Dictionary in CompanionSystem.get_members(_game_state):
		var companion_name: String = _get_companion_name(member["id"])
		if int(member["missed"]) > 0:
			lines.append(_tr("ui.companion.line_hungry", "", [companion_name, int(member["missed"]), CompanionSystem.MISSED_LIMIT]))
		else:
			lines.append(_tr("ui.companion.line_fed", "", [companion_name, int(member["fed"])]) if int(member["fed"]) > 0 else _tr("ui.companion.line_tonight", "", [companion_name]))
	var people: int = CompanionSystem.count_people(_game_state)
	if people > 0:
		lines.append(_tr("ui.companion.risk", "", [people, roundi(CompanionSystem.get_accident_bonus(_game_state) * 100.0), roundi(CompanionSystem.FLEE_LOSS_CHANCE * 100.0)]))
	return "\n".join(lines)


## 도망치다 동료를 잃는다.
func _lose_companion_on_flee() -> void:
	if _foraging_system == null or CompanionSystem.count_people(_game_state) == 0:
		return
	var lost: String = CompanionSystem.lose_on_flee(_game_state, float(_foraging_system.call("roll_unit")))
	if lost.is_empty():
		return
	_append_log("동료", _tr("ui.companion.lost", "", [_get_companion_name(lost)]), COLOR_WARN)
	if CompanionSystem.leave(_game_state, lost):
		_append_log("동료", _tr("ui.companion.broken"), COLOR_WARN)


func _get_current_trader() -> StringName:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return TradeSystem.get_kind(grid, grid.player_coord) if grid != null else &""


## 상인이나 캠프가 있는 칸에 들어서면 교환 창을 연다.
func _try_meet_trader() -> bool:
	return not _get_current_trader().is_empty() and open_trade()


func is_trade_open() -> bool:
	return _trade_layer != null and is_instance_valid(_trade_layer) and _trade_layer.visible


func open_trade() -> bool:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _can_start_special_action() or is_trade_open():
		return false
	var met: Dictionary = TradeSystem.meet(grid, _game_state, int(_game_state.get("day")))
	if met.is_empty():
		return false
	if bool(met["first"]):
		if met["kind"] == TradeSystem.CAMP:
			_append_log("캠프", "생존자들이 불가에 자리를 내주었습니다", COLOR_OK)
		else:
			_append_log("상인", "떠돌이 상인을 만났습니다", COLOR_OK)
		refresh_from_state()
		_handle_ironman_autosave(&"trade")
	_trade_selected = NO_TRADE
	_trade_message = {}
	if not _ui_built:
		return true
	_ensure_trade_window()
	_trade_layer.move_to_front()
	_trade_layer.visible = true
	_sync_board_chrome_for_modals()
	_refresh_trade_window()
	return true


func close_trade() -> void:
	if not is_trade_open():
		return
	_trade_layer.visible = false
	_sync_board_chrome_for_modals()


## 줄 물건을 고른다. 고른 것을 다시 누르면 취소한다.
func select_trade_want(offer_index: int, want_index: int) -> void:
	var picked: Vector2i = Vector2i(offer_index, want_index)
	_trade_selected = NO_TRADE if _trade_selected == picked else picked
	_trade_message = {}
	_refresh_trade_window()


func trigger_trade() -> Dictionary:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _can_start_special_action():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = TradeSystem.trade(grid, _game_state, _trade_selected.x, _trade_selected.y)
	if not bool(res["ok"]):
		return res
	_trade_selected = NO_TRADE
	_trade_message = res
	_play_sfx(&"sfx_card_draw")
	_append_log("교환", "%s 주고 %s 받음" % [_format_trade_item(res["paid"], res["paid_count"]), _format_trade_item(res["give"], res["count"], bool(res["relic"]))], COLOR_OK)
	refresh_from_state()
	_refresh_trade_window()
	_handle_ironman_autosave(&"trade")
	return res


func _on_trade_pressed() -> void:
	open_trade()


func _on_trade_accept_pressed() -> void:
	trigger_trade()


func _format_trade_item(item_id: String, count: int, is_relic: bool = false) -> String:
	var item_name: String = _get_trade_item_name(item_id, is_relic)
	return "%s ×%d" % [item_name, count] if count > 1 else item_name


func _get_trade_item_name(item_id: String, is_relic: bool) -> String:
	if not is_relic:
		return _get_item_display_name({"id": item_id}, false)
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		if str(relic["id"]) == item_id:
			return str(relic["name"])
	return item_id


func _get_relic_tier_text(relic_id: String) -> String:
	var tier: StringName = GameStateScript.get_relic_tier(relic_id)
	return _tr("ui.relic.tier.%s" % tier, str(GameStateScript.RELIC_TIERS[tier]["label"]))


func _get_relic_tier_color(relic_id: String) -> Color:
	return RELIC_TIER_COLORS[GameStateScript.get_relic_tier(relic_id)]


func _get_trade_item_description(item_id: String, is_relic: bool) -> String:
	if not is_relic:
		return _get_item_short_description(item_id)
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		if str(relic["id"]) == item_id:
			return str(relic["desc"])
	return ""


func _get_trade_item_texture(item_id: String, is_relic: bool) -> Texture2D:
	return _load_cached_item_texture("%s%s.png" % [RELIC_ICON_DIR, item_id]) if is_relic else _get_item_art_texture({"id": item_id})


func _ensure_trade_window() -> void:
	if _trade_layer != null or _root_control == null:
		return
	_trade_layer = CenterContainer.new()
	_trade_layer.name = "TradeLayer"
	_trade_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trade_layer.offset_top = 64.0
	_trade_layer.offset_bottom = -8.0
	_trade_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_trade_layer.visible = false
	_root_control.add_child(_trade_layer)
	_trade_layer.add_child(_create_dialog_backdrop())

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TradePanel"
	panel.custom_minimum_size = Vector2(1080.0, 0.0)
	panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(22.0, 14.0, 22.0, 16.0)))
	_trade_layer.add_child(panel)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	panel.add_child(page)

	var header: HBoxContainer = HBoxContainer.new()
	page.add_child(header)
	_trade_title_label = _create_kit_label("", 23, UiThemeB.COLOR_WOOD_DARK)
	_trade_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_trade_title_label)
	_add_corner_close_button(header, close_trade)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	page.add_child(columns)
	var host: VBoxContainer = VBoxContainer.new()
	host.custom_minimum_size.x = 210.0
	host.add_theme_constant_override("separation", 8)
	columns.add_child(host)
	_trade_art_rect = _create_icon_rect(null, 200.0)
	host.add_child(_trade_art_rect)
	_trade_talk_label = _create_kit_label("", 18, COLOR_TEXT)
	_trade_talk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_talk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.add_child(_trade_talk_label)
	_trade_offer_list = VBoxContainer.new()
	_trade_offer_list.name = "TradeOfferList"
	_trade_offer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_offer_list.add_theme_constant_override("separation", 8)
	columns.add_child(_trade_offer_list)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	page.add_child(footer)
	_trade_status_label = _create_kit_label("", 18, COLOR_TEXT)
	_trade_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_status_label.custom_minimum_size.y = 52.0
	_trade_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_trade_status_label)
	_trade_accept_button = _create_button("", _on_trade_accept_pressed)
	_trade_accept_button.name = "TradeAcceptButton"
	_bind_tr(_trade_accept_button, "ui.trade.accept", "교환하기")
	_trade_accept_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_trade_accept_button.custom_minimum_size = Vector2(240.0, 50.0)
	UiThemeB.apply_button_theme(_trade_accept_button, &"menu_gold")
	footer.add_child(_trade_accept_button)
	apply_responsive_layout()


func _refresh_trade_window() -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var kind: StringName = _get_current_trader()
	if _trade_layer == null or grid == null or kind.is_empty():
		return
	var day: int = int(_game_state.get("day"))
	var days_left: int = TradeSystem.get_days_left(grid, grid.player_coord, day)
	var is_merchant: bool = kind == TradeSystem.MERCHANT
	_trade_title_label.text = str(TradeSystem.LABELS[kind])
	_trade_art_rect.texture = _get_trimmed_icon(HexMapView.get_trader_art_path(kind, grid.map_seed, grid.player_coord))
	_trade_talk_label.text = "%s\n%s" % [
		_tr("ui.trade.talk.%s" % kind, ""),
		_tr("ui.trade.leaves" if is_merchant else "ui.trade.restock", "", [days_left]),
	]
	_clear_container_children(_trade_offer_list)
	_trade_want_buttons.clear()
	var offers: Array = grid.traders[grid.player_coord]["offers"]
	for i: int in range(offers.size()):
		_add_trade_offer_row(i, offers[i])
	_refresh_trade_status(grid, offers)


## 한 줄: [받는 물건과 설명] ← [줄 수 있는 물건 세 가지]. 모자란 물건은 눌리지 않고 가진 수만 보여 준다.
func _add_trade_offer_row(offer_index: int, offer: Dictionary) -> void:
	var is_done: bool = bool(offer["done"])
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND.lightened(0.03), UiThemeB.COLOR_GOLD_DARK if _trade_selected.x == offer_index else UiThemeB.COLOR_SAND_DEEP.darkened(0.14), 2 if _trade_selected.x == offer_index else 1, 10, 12.0, 6.0))
	card.modulate.a = 0.55 if is_done else 1.0
	_trade_offer_list.add_child(card)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var icon_box: VBoxContainer = VBoxContainer.new()
	icon_box.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_box.add_theme_constant_override("separation", 0)
	icon_box.add_child(_create_icon_rect(_get_trade_item_texture(offer["give"], bool(offer["relic"])), 72.0))
	if bool(offer["relic"]): # 등급은 그림 아래에 적어 설명 자리를 줄이지 않는다
		var tier_label: Label = _create_kit_label(_get_relic_tier_text(offer["give"]), 18, _get_relic_tier_color(offer["give"]))
		tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_box.add_child(tier_label)
	row.add_child(icon_box)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var name_label: Label = _create_kit_label(_format_trade_item(offer["give"], int(offer["count"]), bool(offer["relic"])), 20, _get_relic_tier_color(offer["give"]) if bool(offer["relic"]) else UiThemeB.COLOR_WOOD_DARK)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var note: Label = _create_kit_label(_get_trade_item_description(offer["give"], bool(offer["relic"])), 18, COLOR_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.max_lines_visible = 3
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.custom_minimum_size.y = 72.0
	texts.add_child(note)

	if is_done:
		var done_label: Label = _create_kit_label(_tr("ui.reason.trade_done", "교환 완료"), 20, COLOR_OK)
		done_label.custom_minimum_size.x = 150.0
		done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(done_label)
		return
	var wants: Array = offer["wants"]
	for i: int in range(wants.size()):
		row.add_child(_create_trade_want_button(Vector2i(offer_index, i), wants[i]))


func _create_trade_want_button(key: Vector2i, want: Dictionary) -> Button:
	var have: int = TradeSystem.get_payable_indices(_game_state, want["id"]).size()
	var is_enough: bool = have >= int(want["count"])
	var is_selected: bool = _trade_selected == key
	var button: Button = Button.new()
	button.name = "TradeWant_%d_%d" % [key.x, key.y]
	button.custom_minimum_size = Vector2(148.0, 116.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = not is_enough
	button.toggle_mode = false
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, UiThemeB.create_panel_style(
			UiThemeB.COLOR_GOLD_SOFT if is_selected else (UiThemeB.COLOR_CREAM if is_enough else UiThemeB.COLOR_SAND),
			UiThemeB.COLOR_GOLD_DARK if is_selected or state == "hover" else UiThemeB.COLOR_SAND_DEEP.darkened(0.14),
			3 if is_selected else 1, 8, 6.0, 4.0
		))
	button.pressed.connect(select_trade_want.bind(key.x, key.y))
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)
	var icon: TextureRect = _create_icon_rect(_get_trade_item_texture(want["id"], false), 48.0)
	icon.modulate.a = 1.0 if is_enough else 0.5
	var top: HBoxContainer = HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(icon)
	var count_label: Label = _create_kit_label("×%d" % int(want["count"]), 22, COLOR_TEXT if is_enough else COLOR_MUTED) # 이름이 길어 잘려도 개수는 보인다
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(count_label)
	box.add_child(top)
	for spec: Array in [
		[_get_trade_item_name(want["id"], false), COLOR_TEXT if is_enough else COLOR_MUTED],
		[_tr("ui.trade.have", "보유 %d", [have]), COLOR_OK if is_enough else COLOR_WARN],
	]:
		var label: Label = _create_kit_label(spec[0], 18, spec[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
	_trade_want_buttons[key] = button
	return button


func _refresh_trade_status(grid: HexGrid, offers: Array) -> void:
	_trade_accept_button.disabled = true
	var color: Color = COLOR_MUTED
	if _trade_selected == NO_TRADE:
		if not _trade_message.is_empty():
			_trade_status_label.text = _tr("ui.trade.got", "%s을(를) 받았습니다", [tr(_format_trade_item(_trade_message["give"], _trade_message["count"], bool(_trade_message["relic"])))])
			color = COLOR_OK
		elif offers.all(func(offer: Dictionary) -> bool: return bool(offer["done"])):
			_trade_status_label.text = _tr("ui.trade.sold_out", "준비한 물건을 모두 바꿨습니다")
		else:
			_trade_status_label.text = _tr("ui.trade.pick", "오른쪽에서 내줄 물건을 하나 고르세요")
	else:
		var offer: Dictionary = offers[_trade_selected.x]
		var want: Dictionary = offer["wants"][_trade_selected.y]
		var reason: StringName = TradeSystem.get_block_reason(grid, _game_state, _trade_selected.x, _trade_selected.y)
		_trade_accept_button.disabled = not reason.is_empty()
		if reason.is_empty():
			var count: int = int(_game_state.call("get_card_count"))
			_trade_status_label.text = "%s → %s\n%s" % [
				tr(_format_trade_item(want["id"], int(want["count"]))), tr(_format_trade_item(offer["give"], int(offer["count"]), bool(offer["relic"]))),
				_tr("ui.loot.after", "가방: %d → %d / %d장", [count, count + TradeSystem.get_card_delta(offer, want), int(_game_state.call("get_card_limit"))]),
			]
			color = COLOR_TEXT if count + TradeSystem.get_card_delta(offer, want) <= int(_game_state.call("get_card_limit")) else COLOR_WARN
		else:
			_trade_status_label.text = _format_survival_block_reason(reason)
			color = COLOR_WARN
	_trade_status_label.add_theme_color_override("font_color", color)


# ==============================================================================
# 특수 타일: 발견과 진입 효과 기록, 심층 수색, 통신탑, 연구소 (규칙은 SpecialTiles와 ForagingSystem)
# ==============================================================================
func _get_current_special() -> StringName:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return grid.get_special_type(grid.player_coord) if grid != null else &""


func _format_discovery(found: Dictionary) -> String:
	if str(found["category"]) == "story":
		var spot: Vector2i = _get_current_player_coord()
		return "%s\n%s" % [EventStory.get_memo(found["type"]), _tr("ui.ending.dist", "%s %d칸", [_get_direction_label(spot, found["coord"]), HexGrid.hex_distance(spot, found["coord"])])]
	if str(found["category"]) == "trader":
		var here: Vector2i = _get_current_player_coord()
		var place: Array = [_get_direction_label(here, found["coord"]), HexGrid.hex_distance(here, found["coord"])]
		if found["type"] == TradeSystem.MERCHANT:
			return "%s %d칸에 떠돌이 상인이 왔습니다. %d일 동안 머뭅니다" % (place + [TradeSystem.MERCHANT_STAY_DAYS])
		return "%s %d칸에서 생존자 캠프의 연기가 보입니다" % place
	var label: String = str(SpecialTiles.TYPES[found["type"]]["label"])
	match str(found["category"]):
		SpecialTiles.WONDER:
			return "새로운 자연경관 발견: %s!" % label
		SpecialTiles.BUILDING:
			return "새로운 건물 발견: %s!" % label
	return "위험 지역 발견: %s" % label


## 새로 찾은 특수 타일을 기록에 남긴다. 화면 알림은 다른 창이 모두 닫힌 뒤에 뜬다.
func _announce_discoveries(grid: HexGrid) -> void:
	for found: Dictionary in grid.take_discoveries():
		_append_log("발견", _format_discovery(found), COLOR_WARN if str(found["category"]) == SpecialTiles.HAZARD else COLOR_OK)
		_pending_discoveries.append(found)
	if not _pending_discoveries.is_empty():
		_show_growth_notice.call_deferred()


## 날이 된 이야기를 근처 칸에 놓고 알린다.
func _place_due_stories() -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or _game_state == null or not _is_player_alive() or _is_player_victory():
		return
	for placed: Dictionary in EventStory.place_due(_game_state, grid):
		var found: Dictionary = {"category": "story", "type": placed["id"], "coord": placed["coord"]}
		_append_log("이야기", _format_discovery(found).replace("\n", " · "), COLOR_CAUTION)
		_pending_discoveries.append(found)
	if not _pending_discoveries.is_empty():
		_show_growth_notice.call_deferred()


func _log_special_effect(effect: Dictionary) -> void:
	if bool(effect.get("warmed", false)):
		_append_log("온천", "따뜻한 물에 몸을 녹였습니다. 체온 회복", COLOR_OK)
	if int(effect.get("thirst", 0)) > 0:
		_append_log("폭포", "맑은 물을 마음껏 마셨습니다. 갈증 +%d" % int(effect["thirst"]), COLOR_OK)
	if int(effect.get("hp", 0)) < 0:
		_append_log("오염", "오염된 공기를 마셨습니다. 체력 %d, 감염 +%d" % [int(effect["hp"]), int(effect["infection"])], COLOR_WARN)
	if effect.has("revealed"):
		_append_log("정찰", "전망대에 올라 새로운 칸 %d곳을 찾았습니다" % int(effect["revealed"]), COLOR_OK)
	if bool(effect.get("ambush", false)):
		_append_log("위협 출현", "마을을 지키던 약탈꾼이 덤벼듭니다", COLOR_WARN)


func _can_start_special_action() -> bool:
	return _is_player_alive() and not _is_player_victory() and not has_pending_map_event() and not has_pending_loot_offer() and not is_manual_combat_active()


## 지금 있는 건물이나 마을을 샅샅이 뒤진다. 찾은 것은 전리품 창으로 보여 준다.
func trigger_deep_search(forced_die: int = 0) -> Dictionary:
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null or not _can_start_special_action():
		return {"ok": false, "reason": &"action_blocked"}
	_action_spawned_enemy = false
	_encounter_deferred = true
	var res: Dictionary = foraging.call("deep_search_tile", _get_current_player_coord(), _game_state, forced_die, use_loot_confirm_dialog)
	_encounter_deferred = false
	if not bool(res["ok"]):
		return res
	_play_sfx(&"sfx_forage")
	var is_success: bool = bool(res["success"])
	var check: Dictionary = res["check"]
	check["summary_line"] = _format_event_check_result(check)
	log_check_result(check)
	_play_check_dice(check)
	_append_log("심층 수색", ("성공: 카드 %d장 (AP-%d · 흔적+%d)" if is_success else "실패: 카드 %d장만 찾음 (AP-%d · 흔적+%d)") % [(res["cards"] as Array).size(), int(res["ap_cost"]), int(res["traces_added"])], COLOR_OK if is_success else COLOR_CAUTION)
	var worn_tool: Dictionary = res["worn_tool"]
	if not worn_tool.is_empty():
		var tool_name: String = _get_item_display_name(worn_tool["card"], false)
		_append_log("장비", "%s 내구도 -1 (남은 내구도 %d)" % [tool_name, int(worn_tool["left"])] if int(worn_tool["left"]) > 0 else "%s 망가짐" % tool_name, COLOR_CAUTION)
	if int(res["infection_added"]) > 0:
		_append_log("감염", "시설 수색으로 감염 +%d" % int(res["infection_added"]), COLOR_CAUTION)
	if not (res["spawned"] as Array).is_empty():
		_append_log("위협 출현", "소리를 듣고 적 %d무리가 2~3칸 밖에 나타났습니다" % (res["spawned"] as Array).size(), COLOR_WARN)
	_append_relic_log(res["added_relic"])
	refresh_from_state()
	_sync_tile_info_from_map_view()
	if bool(res["card_deferred"]):
		present_loot_offer(res["cards"], "심층 수색 전리품")
	_flush_encounter()
	_handle_ironman_autosave(&"deep_search")
	return res


func _on_deep_search_pressed() -> void:
	var res: Dictionary = trigger_deep_search()
	var is_ok: bool = bool(res["ok"])
	_show_action_result_feedback(_get_action_name("deep_search"), is_ok, _tr("ui.action.deep_search_done", "카드 %d장 발견 (AP-%d)", [(res["cards"] as Array).size(), int(res["ap_cost"])]) if is_ok else _format_survival_block_reason(res["reason"]))


## 통신탑을 가동해 주변을 보고, 연구소와 군부대의 방향을 듣는다.
func trigger_radio() -> Dictionary:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or not _can_start_special_action():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = SpecialTiles.activate_radio(grid, _game_state)
	if not bool(res["ok"]):
		return res
	_append_log("통신탑", "통신탑을 가동했습니다. 새로운 칸 %d곳이 보입니다" % int(res["revealed"]), COLOR_OK)
	_log_direction_hints(res["hints"])
	_announce_discoveries(grid)
	if _foraging_system != null:
		_action_spawned_enemy = false
		_encounter_deferred = true
		_foraging_system.call("make_noise", SpecialTiles.RADIO_NOISE, grid.player_coord, &"radio", true, _game_state)
		_encounter_deferred = false
	refresh_from_state()
	_sync_tile_info_from_map_view()
	_flush_encounter()
	_handle_ironman_autosave(&"radio")
	return res


func _log_direction_hints(hints: Array) -> void:
	for hint: Dictionary in hints:
		_append_log("단서", "%s: %s 약 %d칸" % [hint["label"], hint["direction"], int(hint["distance"])], COLOR_OK)


func _on_radio_pressed() -> void:
	var res: Dictionary = trigger_radio()
	var message: String = _format_survival_block_reason(res["reason"])
	if bool(res["ok"]):
		var parts: PackedStringArray = PackedStringArray()
		for hint: Dictionary in res["hints"]:
			parts.append("%s: %s 약 %d칸" % [tr(hint["label"]), tr(hint["direction"]), int(hint["distance"])])
		message = "\n".join(parts) if not parts.is_empty() else _tr("ui.action.radio_done", "주변이 보입니다 (AP-%d)", [int(res["ap_cost"])])
	_show_action_result_feedback(_get_action_name("radio"), bool(res["ok"]), message)


## 연구소 선택 창을 연다. 재료가 모자라면 무엇이 얼마나 모자란지 보여 준다.
func trigger_research() -> Dictionary:
	if _get_current_special() != SpecialTiles.LAB:
		return {"ok": false, "reason": &"no_lab"}
	if not _can_start_special_action():
		return {"ok": false, "reason": &"action_blocked"}
	return {"ok": present_map_event(EndingSystem.build_offer(EndingSystem.EVENT_LAB, _game_state, _get_current_player_coord())), "reason": &""}


func _on_research_pressed() -> void:
	trigger_research()


## 위기를 한 줄로 알린다: "3일 뒤 북쪽에서 좀비 떼가 옵니다", "한파가 왔습니다 (3일 남음)"
## 포위 규칙 설명. 포위 보정이 없는 난이도에서는 빈 글이다.
func _describe_surround() -> String:
	var limit: int = int(_game_state.call("get_surround_max"))
	return "\n" + _tr("ui.combat.guide_surround", "", [limit]) if limit > 0 else ""


func _format_crisis_line(crisis: Dictionary) -> String:
	var is_horde: bool = crisis["kind"] == CrisisSystem.HORDE
	if bool(crisis["active"]):
		return ("좀비 떼가 나타났습니다 (%d일 남음)" if is_horde else "한파가 닥쳤습니다 (%d일 남음)") % int(crisis["days"])
	if not is_horde:
		return "%d일 뒤 한파가 옵니다" % int(crisis["days"])
	var direction: Vector2i = HexGrid.AXIAL_DIRECTIONS[CrisisSystem.get_horde_direction(_game_state, crisis["index"])]
	return "%d일 뒤 %s에서 좀비 떼가 옵니다" % [int(crisis["days"]), _get_direction_label(Vector2i.ZERO, direction)]


## 동물이 있는 칸이면 사냥 창을 열고, 덫에 걸린 동물이 있으면 거둔다.
func _try_hunting(coord: Vector2i) -> bool:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid == null or _game_state == null or _foraging_system == null or not _is_player_alive() or _is_player_victory():
		return false
	if has_pending_map_event() or is_manual_combat_active() or has_pending_loot_offer():
		return false
	if HuntingSystem.can_hunt_at(grid, coord):
		return present_map_event(HuntingSystem.build_offer(grid, coord, _game_state))
	if grid.animal_trail.is_empty() or grid.animal_trail["caught"] != coord:
		return false
	var title: String = "덫에 걸린 %s" % HuntingSystem.SPECIES[grid.animal_trail["species"]]["label"]
	var ids: Array[String] = []
	for card: Dictionary in HuntingSystem.collect_catch(grid, coord, _foraging_system as ForagingSystem, int(_game_state.get("day"))):
		if bool(_game_state.call("add_card", card, true)):
			ids.append(str(card["id"]))
	var labels: PackedStringArray = PackedStringArray([HuntingSystem.describe_cards(ids)])
	_append_log("사냥", "%s · %s" % [title, labels[0]], COLOR_OK)
	refresh_from_state()
	_sync_tile_info_from_map_view()
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("queue_redraw")
	if _ui_built:
		_event_art_rect.texture = _get_event_vignette(HuntingSystem.EVENT_HUNT) # 결과창이 이 그림을 이어 쓴다
	_show_event_result_popup({"title": title, "choice": &"safe", "choice_label": _tr("ui.hunt.collect", "덫 거두기")}, labels, _format_event_deltas({}), COLOR_OK)
	_handle_ironman_autosave(&"hunt")
	return true


func _try_finish_special_ending(coord: Vector2i) -> bool:
	var id: StringName = EndingSystem.evaluate(_game_state, coord)
	if id.is_empty() or not bool(_game_state.call("trigger_special_ending", id)):
		return false
	refresh_from_state()
	_record_run_history_once(&"victory")
	_append_log("엔딩", _get_ending_title(id), COLOR_OK)
	_show_victory_popup(int(_game_state.get("day")), _get_target_survival_days())
	_handle_ironman_autosave(&"ending")
	return true


func _get_ending_title(id: StringName) -> String:
	return _tr("ui.ending.%s.title" % id, str(EndingSystem.ENDING_TITLES.get(id, id)))


func is_ending_panel_open() -> bool:
	return _ending_panel_layer != null and _ending_panel_layer.visible


func close_ending_panel() -> void:
	if _ending_panel_layer != null:
		_ending_panel_layer.visible = false


## 메뉴의 [엔딩 단서]: 엔딩별 진행 상황. 아직 단서가 없는 길은 힌트만 보여 준다.
func open_ending_panel() -> bool:
	if not _ui_built or _game_state == null:
		return false
	if _ending_panel_layer != null:
		_ending_panel_layer.free()
	_ending_panel_layer = ColorRect.new()
	_ending_panel_layer.name = "EndingPanelLayer"
	_ending_panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_panel_layer.color = DIALOG_DIM_COLOR
	_root_control.add_child(_ending_panel_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_panel_layer.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(float(_last_responsive_metrics.get("popup_width", COMBAT_POPUP_WIDTH)), 0.0)
	panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(20.0, 16.0, 20.0, 16.0)))
	center.add_child(panel)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var title: Label = _create_dev_label(_tr("ui.ending.panel", "엔딩 단서"), 17)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	for id: StringName in EndingSystem.get_listed_endings():
		vbox.add_child(_create_label(_format_ending_clue_title(id), 14, UiThemeB.COLOR_GOLD_DARK))
		var line: Label = _create_label(_format_ending_progress(id), 13, COLOR_TEXT)
		line.name = "Ending_%s" % id
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(line)
	vbox.add_child(_create_button(_tr("ui.common.close", "닫기"), close_ending_panel))
	return true


func _format_ending_progress(id: StringName) -> String:
	var progress: Dictionary = _game_state.get("ending_progress")
	match id:
		EndingSystem.ENDING_RESCUE:
			if bool(progress["flare_sent"]):
				return _tr("ui.ending.rescue.go", "대피 지점으로 이동: %s", [_format_target_direction("evac_coord")])
			if bool(progress["radio_clue"]):
				return _tr("ui.ending.rescue.flare", "무전 단서 확보. 야외에서 조명탄을 쏘아 신호를 보내세요")
			return _tr("ui.ending.rescue.hint", "비상 무전 신호를 찾아보세요")
		EndingSystem.ENDING_SURVIVORS:
			return _tr("ui.ending.survivors.progress", "생존자 무리와의 신뢰도 %d/%d", [int(progress["trust"]), EndingSystem.get_trust_goal(_game_state)])
		EndingSystem.ENDING_SETTLEMENT:
			var camp_left: int = int(CompanionSystem.get_data(_game_state)["camp_left"])
			if camp_left > 0:
				return _tr("ui.ending.settlement.hold", "", [camp_left])
			return _tr("ui.ending.settlement.gather", "", [CompanionSystem.count_people(_game_state), CompanionSystem.CAMP_PEOPLE, CompanionSystem.get_camp_start_day(_game_state), CompanionSystem.get_camp_rule(_game_state, "food")])
		EndingSystem.ENDING_VACCINE:
			if bool(progress["lab_clue"]):
				return _tr("ui.ending.vaccine.go", "연구소: %s · %s", [_format_target_direction("lab_coord"), tr(EndingSystem.format_research_needs(_game_state))])
			return _tr("ui.ending.vaccine.hint", "연구소를 찾으세요. 필요한 것: %s", [tr(EndingSystem.format_research_needs(_game_state))])
	return _tr("ui.ending.survival.progress", "%d / %d일 생존", [int(_game_state.get("day")), _get_target_survival_days()])


## "군인 구출 · 단서 1/2". 기간 생존은 날짜가 곧 진행도라 이름만 쓴다.
func _format_ending_clue_title(id: StringName) -> String:
	if id == EndingSystem.ENDING_SURVIVAL:
		return _get_ending_title(id)
	var clues: Vector2i = EndingSystem.get_clue_progress(_game_state, id)
	return _tr("ui.ending.clues", "%s · 단서 %d/%d", [_get_ending_title(id), clues.x, clues.y])


## 날짜를 누르면 나오는 설명창: 지금까지 생존한 날, 목표까지 남은 날, 엔딩별로 모은 단서
func _build_day_popover() -> Dictionary:
	var day: int = int(_game_state.get("day"))
	var target: int = _get_target_survival_days()
	var is_endless: bool = _is_endless_game_mode()
	var sections: Array = []
	for id: StringName in EndingSystem.get_listed_endings():
		if id != EndingSystem.ENDING_SURVIVAL:
			sections.append([_format_ending_clue_title(id), _format_ending_progress(id)])
	if EndingSystem.can_show_hidden_hint(_game_state): # 어떤 엔딩의 힌트인지 드러나지 않게 힌트 글만 색을 달리해 쓴다
		sections.append([_tr("ui.ending.hidden_hint"), ""])
	var stories: PackedStringArray = _format_story_threads()
	if not stories.is_empty():
		sections.push_front([_tr("ui.story.title", "이어지는 이야기"), "\n".join(stories)])
	var split: int = 0 # 동료까지 있으면 한 줄로는 화면을 넘으므로 동료와 이야기를 왼쪽, 엔딩을 오른쪽에 둔다
	if not CompanionSystem.get_members(_game_state).is_empty():
		sections.push_front([_tr("ui.companion.title"), _format_companions()])
		split = 1 if stories.is_empty() else 2
	return {
		"icon": _get_hud_icon("icon_menu"), "title": _tr("ui.day.survived", "지금까지 %d일 생존", [day]),
		"value": "%s · %s · 난이도 %s" % [_tr("ui.day.no_target", "목표 일수 없음") if is_endless else _tr("ui.day.left", "목표 %d일까지 %d일 남음", [target, maxi(0, target - day)]), _day_phase_label.text, _get_difficulty_label()],
		"desc": _tr("ui.day.endless", "%d일째부터는 거점에서 밤을 보내면 엔딩을 봅니다.", [target]) if is_endless else "목표 일수까지 살아남으면 엔딩을 봅니다. 시간대는 남은 행동력에 따라 바뀝니다.",
		"width": TRACES_POPOVER_WIDTH if split == 0 else DAY_POPOVER_WIDE_WIDTH, "sections": sections, "split": split,
	}


## 아직 끝나지 않은 이야기. 찾아갈 곳이 정해졌으면 방향과 거리를 붙인다.
func _format_story_threads() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var here: Vector2i = _get_current_player_coord()
	for thread: Dictionary in EventStory.get_threads(_game_state):
		var line: String = EventStory.get_memo(StringName(thread["next"]))
		var target: Variant = EventStory.get_thread_coord(thread)
		if target != null and target != here:
			line = "%s · %s" % [line, _tr("ui.ending.dist", "%s %d칸", [_get_direction_label(here, target), HexGrid.hex_distance(here, target)])]
		lines.append(line)
	return lines.slice(-STORY_LINES)


func _format_target_direction(key: String) -> String:
	var target: Variant = EndingSystem.get_target_coord(_game_state, key)
	if target == null:
		return "-"
	var here: Vector2i = _get_current_player_coord()
	return _tr("ui.ending.dist", "%s %d칸", [_get_direction_label(here, target), HexGrid.hex_distance(here, target)]) if here != target else _tr("ui.ending.here", "현재 위치")


func _on_combat_close_pressed() -> void:
	close_manual_combat(true)
	_resume_tile_event()


func trigger_test_combat(triggered_by_noise: bool = false) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("전투", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("전투", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("전투", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}
	if not triggered_by_noise and has_pending_map_event():
		_append_log("전투", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "reason": &"pending_map_event"}

	var combat_script: Variant = load(DICE_COMBAT_SCRIPT_PATH)
	if combat_script == null:
		_append_log("전투", "dice_combat.gd 로드 실패", COLOR_WARN)
		return {"ok": false, "reason": &"missing_combat_script"}

	var cur_day: int = maxi(1, int(_game_state.get("day"))) if _game_state.get("day") != null else 1
	var preset_id: StringName = &"zombie"
	if combat_script.has_method("pick_enemy_preset_for_day"):
		preset_id = StringName(combat_script.call("pick_enemy_preset_for_day", cur_day, _next_encounter_seq))
	else:
		var preset_pool: Array[StringName] = TEST_ENEMY_PRESETS
		var presets_dict: Variant = combat_script.get("ENEMY_PRESETS")
		if presets_dict is Dictionary and not (presets_dict as Dictionary).is_empty():
			preset_pool = []
			for pid: Variant in (presets_dict as Dictionary).keys():
				preset_pool.append(StringName(pid))
		preset_id = preset_pool[_next_encounter_seq % preset_pool.size()]
	_next_encounter_seq += 1

	var weapon_bonus: int = _get_held_weapon_bonus()
	var combat: Variant = combat_script.new(
		{"weapon_bonus": weapon_bonus},
		{"preset": preset_id, "day": cur_day},
		_game_state,
		-1
	)
	if combat == null:
		_append_log("전투", "DiceCombat 생성 실패", COLOR_WARN)
		return {"ok": false, "reason": &"combat_init_failed"}

	var turns_run: int = 0
	while not bool(combat.call("is_finished")) and turns_run < MAX_AUTO_COMBAT_TURNS:
		turns_run += 1
		var player_dict: Dictionary = combat.get("player") as Dictionary
		var p_hp: int = int(player_dict.get("hp", 0))
		var p_max_hp: int = maxi(1, int(player_dict.get("max_hp", 100)))
		var intent: StringName = StringName(combat.get("enemy_next_intent"))

		var chosen_action: StringName = &"weapon_attack" if weapon_bonus > 0 else &"unarmed_attack"
		if p_hp * 4 <= p_max_hp:
			chosen_action = &"flee"
		elif intent == &"heavy_strike" and p_hp * 2 <= p_max_hp:
			chosen_action = &"defend"

		combat.call("execute_turn", chosen_action)

	if not bool(combat.call("is_finished")):
		_append_log("전투", "%d턴 교착 미종료" % MAX_AUTO_COMBAT_TURNS, COLOR_MUTED)
		return {"ok": false, "reason": &"combat_not_finished"}

	var result: Dictionary = combat.call("get_result") as Dictionary
	var summary: Dictionary = combat.call("apply_to_game_state", _game_state, true, true, use_loot_confirm_dialog) as Dictionary
	var deferred_rewards: Variant = summary.get("deferred_reward_cards", [])
	if use_loot_confirm_dialog and deferred_rewards is Array and not (deferred_rewards as Array).is_empty():
		present_loot_offer(deferred_rewards as Array, "전투 보상", true)

	var traces_before: int = -1
	var traces_after: int = -1
	if _foraging_system != null and _foraging_system.has_method("resolve_traces_after_combat"):
		traces_before = int(_foraging_system.get("traces"))
		if triggered_by_noise or traces_before > 0:
			var outcome_val: StringName = StringName(result.get("outcome", &"ongoing"))
			traces_after = int(_foraging_system.call("resolve_traces_after_combat", outcome_val))

	var enemy_dict: Dictionary = combat.get("enemy") as Dictionary
	var enemy_name: String = str(enemy_dict.get("name", String(preset_id)))
	_record_combat_run_stat(result, summary, enemy_name, String(preset_id))

	refresh_from_state()
	_display_combat_summary(result, summary, enemy_name, triggered_by_noise, traces_before, traces_after)
	_append_relic_log(summary.get("added_relic", {}))
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"combat")
	return summary


func trigger_reset_retry(grant_starter_kit: bool = false, randomize_seed: bool = false) -> bool:
	_finish_pre_combat_dice()
	if _game_state == null or not is_instance_valid(_game_state):
		return false

	var did_reset: bool = false
	_ribbon_last_shown.clear()
	_food_poisoning_state = -1
	_last_sanity_tier = -1
	_pending_growth.clear()
	_pending_discoveries.clear()
	_clear_relic_fanfare()
	_dismiss_growth_notice()
	_clear_encounter()
	_move_noise = {}
	if grant_starter_kit and _game_state.has_method("start_new_run"):
		_game_state.call("start_new_run", true, true)
		did_reset = true
	elif _game_state.has_method("reset_state"):
		_game_state.call("reset_state", true)
		did_reset = true
	elif _game_state.has_method("reset"):
		_game_state.call("reset")
		did_reset = true

	var active_seed: int = 2026
	if did_reset:
		var should_roll_random: bool = randomize_seed and not _world_seed_user_locked
		if should_roll_random and _game_state.has_method("randomize_world_seed"):
			active_seed = int(_game_state.call("randomize_world_seed"))
		elif _game_state.has_method("get_world_seed"):
			active_seed = int(_game_state.call("get_world_seed"))
		elif _hex_map_view != null and is_instance_valid(_hex_map_view):
			active_seed = int(_hex_map_view.get("map_seed"))
		if randomize_seed:
			_world_seed_user_locked = false

	if did_reset and _hex_map_view != null and is_instance_valid(_hex_map_view):
		if _hex_map_view.get("map_seed") != null:
			_hex_map_view.set("map_seed", active_seed)
		var grid_variant: Variant = _hex_map_view.get("grid")
		if grid_variant != null:
			if bool(_hex_map_view.get("auto_generate_demo_map")) and grid_variant.has_method("generate_demo_map"):
				var radius_val: int = int(_hex_map_view.get("map_radius"))
				grid_variant.call("generate_demo_map", radius_val, active_seed)
			elif grid_variant.has_method("set_player_coord"):
				grid_variant.call("set_player_coord", Vector2i.ZERO, true)
		if _hex_map_view.has_method("reset_visited_tiles"):
			_hex_map_view.call("reset_visited_tiles")
		if _hex_map_view.has_method("center_on_player"):
			_hex_map_view.call("center_on_player")
		_hex_map_view.call("queue_redraw")

	if did_reset and _foraging_system != null:
		if _foraging_system.has_method("set_seed"):
			_foraging_system.call("set_seed", active_seed)
		if _foraging_system.has_method("reset_traces"):
			_foraging_system.call("reset_traces")
		if _foraging_system.has_method("sync_traces_limit_to_difficulty"):
			_foraging_system.call("sync_traces_limit_to_difficulty", _game_state)

	if did_reset:
		_tent_night = []
		_sync_shelter_from_player_tile()
		_next_test_card_seq = 1
		_next_encounter_seq = 0
		_run_end_recorded = false
		_selected_usable_inventory_index = -1
		_backpack_selected_card_index = -1
		_backpack_active_tab = BACKPACK_TAB_USE
		_backpack_category_filter = BACKPACK_FILTER_ALL
		_log_expanded = false
		_active_effects_expanded = false
		_active_effects_show_all = false
		_death_warning_acks.clear()
		_last_sleep_summary.clear()
		_is_turn_ending = false
		_turn_encounter = {}
		_resume_event_after_sleep = false
		_mutation_due = false
		_last_enemy_turn_report.clear()
		_reset_run_stats()
		_clear_pending_map_event()
		_clear_pending_loot_offer()
		close_trade()
		_hide_combat_popup()
		close_backpack_modal()
		close_action_info()
		_clear_action_result_feedback()
		close_sleep_summary_modal()
		close_manual_combat(true)
		close_enemy_intel_modal()
		close_save_load_modal()
		cancel_load_dialog()
		cancel_end_turn_dialog()
		close_console_menu_modal()
		clear_vital_preview()
		dismiss_death_warning()
		_first_guide_hold = []
		_clear_combat_summary()
		_log_entries.clear()
		var seed_tag: String = str(_game_state.call("get_world_seed_code")) if _game_state.has_method("get_world_seed_code") else str(active_seed)
		_append_log("초기화", "1일차 생존 시작 (난이도: %s · 목표 %d일 · 시드: %s)" % [_get_difficulty_label(), _get_target_survival_days(), seed_tag], COLOR_OK)
		refresh_from_state()
	return did_reset


func enable_auto_save(enabled: bool, path: String = "") -> void:
	auto_save_enabled = enabled
	var cleaned: String = path.strip_edges()
	if not cleaned.is_empty():
		_auto_save_path = cleaned


func set_save_mode(mode: StringName) -> bool:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("set_save_mode"):
		return false
	var ok: bool = bool(_game_state.call("set_save_mode", mode))
	if ok:
		_update_save_mode_display()
	return ok


func trigger_toggle_save_mode() -> StringName:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("set_save_mode"):
		return &"normal"
	if not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return _get_current_save_mode()
	var next_mode: StringName = &"ironman" if _get_current_save_mode() == &"normal" else &"normal"
	if bool(_game_state.call("set_save_mode", next_mode)):
		_update_save_mode_display()
		var mode_label: String = _tr("ui.mode.ironman", "모드: 철인") if next_mode == &"ironman" else _tr("ui.mode.normal", "모드: 일반")
		var mode_desc: String = _tr("ui.mode.ironman_desc", "행동·이벤트 완료마다 자동 저장") if next_mode == &"ironman" else _tr("ui.mode.normal_desc", "수면 시 자동 저장 · 로드 시 수면 좌표 복귀")
		_append_log("모드", _tr("ui.mode.switched", "저장 모드 전환: %s (%s)", [mode_label, mode_desc]), COLOR_CAUTION if next_mode == &"ironman" else COLOR_OK)
	return _get_current_save_mode()


func _get_current_save_mode() -> StringName:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_mode"):
		return StringName(_game_state.call("get_save_mode"))
	return &"normal"


func _tr(key: String, fallback: String = "", args: Array = []) -> String:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("t"):
		return str(_game_state.call("t", key, fallback, args))
	var template: String = fallback if not fallback.is_empty() else key
	if args.is_empty():
		return template
	return template % args


## 만들 때 한 번만 쓰는 글자를 번역 키에 묶는다. 언어를 바꾸면 _refresh_bound_texts()가 다시 채운다.
func _bind_tr(node: Control, key: String, fallback: String) -> void:
	node.set("text", _tr(key, fallback))
	_bound_texts.append({"node": node, "key": key, "fallback": fallback})


func _refresh_bound_texts() -> void:
	for bound: Dictionary in _bound_texts:
		if is_instance_valid(bound["node"]):
			(bound["node"] as Control).set("text", _tr(bound["key"], bound["fallback"]))


func _resolve_active_hex_grid() -> Variant:
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		var view_grid: Variant = _hex_map_view.get("grid")
		if view_grid != null:
			return view_grid
	if _foraging_system != null and _foraging_system.has_method("get_hex_grid"):
		return _foraging_system.call("get_hex_grid")
	return null


func _sync_tile_progress_after_load(extra: Dictionary) -> void:
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid == null or not map_grid.has_method("import_tile_progress"):
		return
	var tile_prog: Dictionary = {}
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_tile_progress"):
		var state_prog: Variant = _game_state.call("get_tile_progress")
		if state_prog is Dictionary and not (state_prog as Dictionary).is_empty():
			tile_prog = state_prog as Dictionary
	if tile_prog.is_empty() and extra.has("tile_progress") and extra["tile_progress"] is Dictionary:
		tile_prog = extra["tile_progress"] as Dictionary
	if not tile_prog.is_empty():
		map_grid.call("import_tile_progress", tile_prog)
		if _hex_map_view != null and is_instance_valid(_hex_map_view):
			_hex_map_view.call("queue_redraw")


func _build_save_extra() -> Dictionary:
	var extra: Dictionary = {
		# 적 턴의 전투를 끝냈지만 아직 하루를 넘기지 않은 저장. 전투 도중이면 불러온 뒤 내 턴에서 다시 시작한다
		"is_turn_ending": _is_turn_ending and (_active_combat_session == null or bool(_active_combat_session.call("is_finished"))),
		"run_stats": {
			"forage_count": _run_forage_count,
			"combat_count": _run_combat_count,
			"combat_wins": _run_combat_wins,
			"event_count": _run_event_count,
			"last_combat_summary": _last_combat_summary,
			"last_event_summary": _last_event_summary,
		},
	}
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging != null:
		extra["traces_state"] = foraging.call("export_traces_state")
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid != null and map_grid.has_method("export_tile_progress"):
		var exported: Variant = map_grid.call("export_tile_progress")
		if exported is Dictionary and not (exported as Dictionary).is_empty():
			extra["tile_progress"] = (exported as Dictionary).duplicate(true)
			if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_tile_progress"):
				_game_state.call("set_tile_progress", exported as Dictionary)
	return extra


func _handle_sleep_autosave() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("record_sleep_checkpoint"):
		return {"ok": false, "saved": false, "coord": _get_current_player_coord(), "mode": _get_current_save_mode()}
	var coord: Vector2i = _get_current_player_coord()
	var save_path: String = _auto_save_path if auto_save_enabled else ""
	var res: Dictionary = _game_state.call("record_sleep_checkpoint", coord, save_path, _build_save_extra()) as Dictionary
	if bool(res.get("saved", false)):
		var meta_v: Variant = res.get("meta", {})
		if meta_v is Dictionary and not (meta_v as Dictionary).is_empty():
			_last_save_meta = (meta_v as Dictionary).duplicate(true)
			_last_save_meta["recovered_from_backup"] = false
			_last_save_meta["backup_created"] = bool(res.get("backup_created", false))
		_update_save_meta_display()
		_append_log("자동저장", _tr("ui.autosave.sleep", "수면 자동 저장 완료 (%d,%d)", [coord.x, coord.y]), COLOR_OK)
	return res


func _handle_ironman_autosave(action_name: StringName) -> void:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("record_action_checkpoint"):
		return
	var coord: Vector2i = _get_current_player_coord()
	var save_path: String = _auto_save_path if auto_save_enabled else ""
	var res: Dictionary = _game_state.call("record_action_checkpoint", action_name, coord, save_path, _build_save_extra()) as Dictionary
	if bool(res.get("saved", false)):
		_append_log("철인저장", _tr("ui.autosave.ironman", "철인 자동 저장 (%s · %d,%d)", [String(action_name), coord.x, coord.y]), COLOR_CAUTION)


func _restore_saved_coord_to_map() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if not bool(_game_state.get("has_saved_coord")):
		return false
	var target_coord: Vector2i = _game_state.call("get_saved_coord") if _game_state.has_method("get_saved_coord") else Vector2i.ZERO
	var grid_obj: Variant = _resolve_active_hex_grid()
	if grid_obj != null and grid_obj.has_method("set_player_coord") and bool(grid_obj.call("has_tile", target_coord)):
		var cur_p: Variant = grid_obj.get("player_coord")
		if not (cur_p is Vector2i) or (cur_p as Vector2i) != target_coord:
			# 위치 복원은 새 방문이 아니다. set_player_coord()가 올린 방문 횟수를 저장 당시 값으로 되돌린다.
			var saved_visits: int = int(grid_obj.call("get_visit_count", target_coord))
			grid_obj.call("set_player_coord", target_coord, true)
			grid_obj.call("set_visit_count", target_coord, maxi(1, saved_visits))
		return true
	return false


func _sync_shelter_from_player_tile() -> void:
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid != null and map_grid.has_method("sync_shelter_state"):
		map_grid.call("sync_shelter_state", _game_state)


func trigger_save(path: String = "") -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("저장", "실패: GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _game_state.has_method("save_to_file"):
		_append_log("저장", "실패: save_to_file 미지원", COLOR_WARN)
		return {"ok": false, "reason": &"unsupported_game_state"}

	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH

	# 철인 모드거나 일반 모드에서 수면 좌표가 아직 없을 때만 현재 좌표를 기록해
	# 일반 모드의 수면 당시 좌표 복귀 규칙을 보존한다.
	if _game_state.has_method("set_saved_coord"):
		var is_iron: bool = _game_state.has_method("is_ironman_mode") and bool(_game_state.call("is_ironman_mode"))
		var already_has_coord: bool = bool(_game_state.get("has_saved_coord"))
		if is_iron or not already_has_coord:
			_game_state.call("set_saved_coord", _get_current_player_coord())

	var extra: Dictionary = _build_save_extra()
	var res_variant: Variant = _game_state.call("save_to_file", target_path, extra)
	if not (res_variant is Dictionary):
		_append_log("저장", "실패: 잘못된 반환값", COLOR_WARN)
		return {"ok": false, "reason": &"invalid_save_result"}

	var res: Dictionary = res_variant as Dictionary
	if bool(res.get("ok", false)):
		var meta_v: Variant = res.get("meta", {})
		if meta_v is Dictionary and not (meta_v as Dictionary).is_empty():
			_last_save_meta = (meta_v as Dictionary).duplicate(true)
			_last_save_meta["recovered_from_backup"] = false
			_last_save_meta["backup_created"] = bool(res.get("backup_created", false))
		_update_save_meta_display()
		var cur_day: int = int(_game_state.get("day"))
		var cur_cards: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
		var bak_suffix: String = " · 백업 생성" if bool(res.get("backup_created", false)) else ""
		_append_log("저장", "완료 (%d일차, 카드 %d장%s)" % [cur_day, cur_cards, bak_suffix], COLOR_OK)
	else:
		_append_log("저장", "실패 (%s)" % String(res.get("reason", &"unknown")), COLOR_WARN)
	return res


func trigger_load(path: String = "") -> Dictionary:
	_finish_pre_combat_dice()
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("로드", "실패: GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _game_state.has_method("load_from_file"):
		_append_log("로드", "실패: load_from_file 미지원", COLOR_WARN)
		return {"ok": false, "reason": &"unsupported_game_state"}

	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH

	_last_infection_stage = &""
	_food_poisoning_state = -1
	_last_sanity_tier = -1
	_pending_growth.clear()
	_tent_night = []
	_ribbon_last_shown.clear() # 로드로 바뀐 감염은 '최근 변화량'으로 표시하지 않는다
	var res_variant: Variant = _game_state.call("load_from_file", target_path, true)
	if not (res_variant is Dictionary):
		_append_log("로드", "실패: 잘못된 반환값", COLOR_WARN)
		return {"ok": false, "reason": &"invalid_load_result"}

	var res: Dictionary = res_variant as Dictionary
	if not bool(res.get("ok", false)):
		var reason: StringName = StringName(res.get("reason", &""))
		match reason:
			&"file_not_found":
				_append_log("로드", "저장 파일 없음", COLOR_CAUTION)
			&"parse_failed", &"invalid_save_data":
				_append_log("로드", "실패: 저장 파일 손상", COLOR_WARN)
			_:
				_append_log("로드", "실패 (%s)" % String(reason), COLOR_WARN)
		return res

	var recovered_from_backup: bool = bool(res.get("recovered_from_backup", false))
	var load_meta_v: Variant = res.get("meta", {})
	if load_meta_v is Dictionary and not (load_meta_v as Dictionary).is_empty():
		_last_save_meta = (load_meta_v as Dictionary).duplicate(true)
		_last_save_meta["recovered_from_backup"] = recovered_from_backup

	var extra: Dictionary = res.get("extra", {}) as Dictionary
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _game_state.has_method("get_world_seed"):
		_hex_map_view.set("map_seed", int(_game_state.call("get_world_seed")))
	_world_seed_user_locked = false
	_sync_traces_from_extra(extra)
	_sync_run_stats_from_extra(extra)
	_sync_tile_progress_after_load(extra)
	var coord_restored: bool = _restore_saved_coord_to_map()
	_sync_shelter_from_player_tile()
	# CONTINUE·자동 저장·수동 슬롯·백업 복구가 모두 이 함수를 거치므로 시점 복원은 여기 한 곳에서 한다.
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.has_method("focus_player_tile"):
		_hex_map_view.call("focus_player_tile")
	# 이미 끝난 런의 세이브면 재기록을 막고, 진행 중인 세이브면 이어 하는 런의 종료를 다시 기록할 수 있게 한다.
	_run_end_recorded = not _is_player_alive() or _is_player_victory()
	_clear_encounter()
	_move_noise = {}
	_is_turn_ending = false
	_turn_encounter = {}
	_resume_event_after_sleep = false
	_clear_pending_map_event()
	_clear_pending_loot_offer()
	close_trade()
	_hide_combat_popup()
	close_backpack_modal()
	close_action_info()
	_clear_action_result_feedback()
	close_sleep_summary_modal()
	close_manual_combat(false)
	close_enemy_intel_modal()
	close_save_load_modal()
	clear_vital_preview()
	_death_warning_acks.clear()
	dismiss_death_warning()
	_pending_growth.clear()
	_pending_discoveries.clear()
	_clear_relic_fanfare()
	_dismiss_growth_notice()
	_clear_combat_summary()
	refresh_from_state()

	var loaded_day: int = int(_game_state.get("day"))
	var loaded_hp: int = int(_game_state.get("hp"))
	var loaded_cards: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
	var coord_msg: String = ""
	if coord_restored:
		var restored_c: Vector2i = _game_state.call("get_saved_coord") if _game_state.has_method("get_saved_coord") else Vector2i.ZERO
		coord_msg = ", %s" % _tr("ui.load.coord_restored", "좌표 복귀 (%d,%d)", [restored_c.x, restored_c.y])
	var bak_msg: String = " [백업복구]" if recovered_from_backup else ""
	_append_log(
		"로드",
		"복원%s (%d일차, HP %d, 카드 %d장%s)" % [bak_msg, loaded_day, loaded_hp, loaded_cards, coord_msg],
		COLOR_CAUTION if recovered_from_backup else COLOR_OK
	)
	_is_turn_ending = bool(extra.get("is_turn_ending", false))
	_resume_tile_event()
	return res


func _sync_traces_from_extra(extra: Dictionary) -> void:
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		return

	if foraging.has_method("sync_traces_limit_to_difficulty"):
		foraging.call("sync_traces_limit_to_difficulty", _game_state)
	# 흔적과 소음이 나뉘기 전의 저장은 noise_state에, 더 오래된 저장은 바깥에 소음이 적혀 있다
	var saved: Variant = extra.get("traces_state", extra.get("noise_state", null))
	foraging.call("import_traces_state", saved if saved is Dictionary and not (saved as Dictionary).is_empty() else extra)
	_update_traces_display()


func get_run_summary() -> Dictionary:
	var state_name: StringName = &"ongoing"
	var end_reason: String = "진행 중"
	var current_day: int = 1
	var target_days: int = _get_target_survival_days()
	var card_count: int = 0
	var card_limit: int = 40

	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.has_method("get_run_status_snapshot"):
			var snap_variant: Variant = _game_state.call("get_run_status_snapshot")
			if snap_variant is Dictionary:
				var snap: Dictionary = snap_variant as Dictionary
				state_name = StringName(snap.get("state", &"ongoing"))
				end_reason = str(snap.get("end_reason", "진행 중"))
				current_day = int(snap.get("day", 1))
				target_days = int(snap.get("target_survival_days", target_days))
				card_count = int(snap.get("card_count", 0))
				card_limit = int(snap.get("card_limit", 40))
		else:
			current_day = int(_game_state.get("day"))
			if _game_state.has_method("get_card_count"):
				card_count = int(_game_state.call("get_card_count"))
			if _game_state.has_method("get_card_limit"):
				card_limit = int(_game_state.call("get_card_limit"))
			if not _is_player_alive():
				state_name = &"game_over"
				end_reason = "HP 소진"
			elif _is_player_victory():
				state_name = &"victory"
				end_reason = "%d일 생존 달성" % target_days

	var run_records_dict: Dictionary = {}
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_run_records"):
		var rec_v: Variant = _game_state.call("get_run_records")
		if rec_v is Dictionary:
			run_records_dict = (rec_v as Dictionary).duplicate(true)

	return {
		"state": state_name,
		"end_reason": end_reason,
		"day": current_day,
		"target_days": target_days,
		"save_mode": _get_current_save_mode(),
		"run_records": run_records_dict,
		"forage_count": _run_forage_count,
		"combat_count": _run_combat_count,
		"combat_wins": _run_combat_wins,
		"event_count": _run_event_count,
		"card_count": card_count,
		"card_limit": card_limit,
		"last_combat_summary": _last_combat_summary,
		"last_event_summary": _last_event_summary,
	}


func _reset_run_stats() -> void:
	_run_forage_count = 0
	_run_combat_count = 0
	_run_combat_wins = 0
	_run_event_count = 0
	_last_combat_summary = "없음"
	_last_event_summary = "없음"


func _sync_run_stats_from_extra(extra: Dictionary) -> void:
	var raw_stats: Variant = extra.get("run_stats", null)
	if not (raw_stats is Dictionary):
		_reset_run_stats()
		return
	var stats: Dictionary = raw_stats as Dictionary
	_run_forage_count = maxi(0, int(stats.get("forage_count", 0)))
	_run_combat_count = maxi(0, int(stats.get("combat_count", 0)))
	_run_combat_wins = clampi(int(stats.get("combat_wins", 0)), 0, _run_combat_count)
	_run_event_count = maxi(0, int(stats.get("event_count", 0)))
	var saved_combat: String = str(stats.get("last_combat_summary", "")).strip_edges()
	var saved_event: String = str(stats.get("last_event_summary", "")).strip_edges()
	_last_combat_summary = saved_combat if not saved_combat.is_empty() else "없음"
	_last_event_summary = saved_event if not saved_event.is_empty() else "없음"


func _record_combat_run_stat(
	result: Dictionary,
	summary: Dictionary,
	enemy_name: String,
	enemy_preset_id: String = ""
) -> void:
	var outcome: StringName = StringName(result.get("outcome", &"ongoing"))
	var outcome_text: String = "종료"
	match outcome:
		&"victory":
			outcome_text = "승리"
			_run_combat_wins += 1
		&"fled":
			outcome_text = "도주"
		&"defeat":
			outcome_text = "패배"
		_:
			pass
	_run_combat_count += 1
	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.has_method("record_encounter_by_preset"):
			var encounter_key: String = enemy_preset_id if not enemy_preset_id.is_empty() else enemy_name
			_game_state.call("record_encounter_by_preset", encounter_key)
		if _game_state.has_method("increment_run_record"):
			var log_v: Variant = result.get("log", [])
			if log_v is Array:
				for turn_item: Variant in (log_v as Array):
					if not (turn_item is Dictionary):
						continue
					var evs: Variant = (turn_item as Dictionary).get("events", [])
					if not (evs is Array):
						continue
					for ev_item: Variant in (evs as Array):
						if not (ev_item is Dictionary):
							continue
						var evd: Dictionary = ev_item as Dictionary
						if StringName(evd.get("actor", &"")) != &"player":
							continue
						var act: StringName = StringName(evd.get("action", &""))
						if act == &"flee":
							_game_state.call("increment_run_record", "flees_count", 1)
						elif act == &"weapon_attack" or act == &"unarmed_attack" or evd.has("hit_die"):
							_game_state.call("increment_run_record", "attacks_count", 1)
	var turns: int = int(result.get("turns", 0))
	var deltas: Dictionary = summary.get("vital_deltas", result.get("vital_deltas", {})) as Dictionary
	var hp_d: int = int(deltas.get("hp", 0))
	_last_combat_summary = "[%s] %s (%d턴, HP%s)" % [outcome_text, enemy_name, turns, _format_signed(hp_d)]


## 회차 기록의 수치 항목: 이름 -> 글. 종료 창은 항목마다 배지로, 승리 팝업은 여러 줄로 보여 준다.
func _get_run_summary_items(summary: Dictionary) -> Dictionary:
	var rec_v: Variant = summary.get("run_records", {})
	var rec: Dictionary = rec_v as Dictionary if rec_v is Dictionary else {}
	var mode_name: StringName = StringName(summary.get("save_mode", &"normal"))
	var mode_label: String = _tr("ui.mode.ironman", "모드: 철인") if mode_name == &"ironman" else _tr("ui.mode.normal", "모드: 일반")
	return {
		"mode": _tr("ui.summary.mode", "저장 모드: %s", [mode_label.split(": ")[-1]]),
		"days": _tr("ui.summary.days", "생존 일수: %d / %d일", [int(summary.get("day", 1)), int(summary.get("target_days", 5))]),
		"counts": "채집 %d회 · 전투 %d회(처치 %d) · 이벤트 %d회" % [
			int(summary.get("forage_count", 0)),
			int(summary.get("combat_count", 0)),
			int(summary.get("combat_wins", 0)),
			int(summary.get("event_count", 0)),
		],
		"encounters": _tr("ui.summary.encounters", "조우 기록: 생존자 %d · 좀비 %d · 약탈자 %d", [
			int(rec.get("survivors_met", 0)),
			int(rec.get("zombies_met", 0)),
			int(rec.get("raiders_met", 0)),
		]),
		"actions": _tr("ui.summary.actions", "행동 기록: 공격 %d회 · 도망 %d회 · 식량 %d · 수분 %d", [
			int(rec.get("attacks_count", 0)),
			int(rec.get("flees_count", 0)),
			int(rec.get("food_consumed", 0)),
			int(rec.get("water_consumed", 0)),
		]),
		"cards": "남은 카드: %d / %d장" % [int(summary.get("card_count", 0)), int(summary.get("card_limit", 40))],
	}


func _format_run_summary_lines(summary: Dictionary) -> String:
	return "\n".join(_get_run_summary_items(summary).values())


func _format_run_recent_lines(summary: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray([
		"마지막 전투: %s" % str(summary.get("last_combat_summary", "없음")),
		"마지막 이벤트: %s" % str(summary.get("last_event_summary", "없음")),
	])
	var save_brief: String = _format_save_meta_brief()
	if not save_brief.is_empty():
		lines.append(save_brief)
	return "\n".join(lines)


func get_last_save_meta() -> Dictionary:
	return _last_save_meta.duplicate(true)


func _format_save_meta_brief() -> String:
	var meta: Dictionary = _last_save_meta
	if meta.is_empty() and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_metadata"):
		var disk_meta: Variant = _game_state.call("get_save_metadata", DEFAULT_SAVE_PATH)
		if disk_meta is Dictionary and bool((disk_meta as Dictionary).get("valid", false)):
			meta = disk_meta as Dictionary
	if meta.is_empty() or int(meta.get("day", 0)) <= 0:
		return ""
	var saved_at: String = str(meta.get("saved_at", "")).strip_edges()
	var time_part: String = saved_at.substr(11, 8) if saved_at.length() >= 19 else (saved_at if not saved_at.is_empty() else "시각 미기록")
	var bak_tag: String = " [백업복구]" if bool(meta.get("recovered_from_backup", meta.get("from_backup", false))) else ""
	return "최근 저장: %d일차 · %d장 · %s%s" % [
		int(meta.get("day", 1)),
		int(meta.get("card_count", 0)),
		time_part,
		bak_tag,
	]


func _update_save_meta_display() -> void:
	if not _ui_built or _save_meta_label == null:
		return
	var brief: String = _format_save_meta_brief()
	if brief.is_empty():
		_save_meta_label.text = "저장 기록: 없음"
		_save_meta_label.add_theme_color_override("font_color", COLOR_MUTED)
		return
	_save_meta_label.text = brief
	var is_backup: bool = bool(_last_save_meta.get("recovered_from_backup", false))
	_save_meta_label.add_theme_color_override("font_color", COLOR_CAUTION if is_backup else COLOR_MUTED)


# ==============================================================================
# UI 구성 (좌상단 상태 패널 + 우상단 인벤토리/조작/최근 로그 패널)
# ==============================================================================
func _build_ui() -> void:
	if _ui_built:
		return

	_panel_style_normal = UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_GOLD, 1, 8, 12.0, 10.0)
	_panel_style_gameover = UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM.lerp(UiThemeB.COLOR_WARN, 0.09), UiThemeB.COLOR_WARN, 2, 8, 12.0, 10.0)
	_panel_style_victory = UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM.lerp(UiThemeB.COLOR_OK, 0.09), UiThemeB.COLOR_OK, 2, 8, 12.0, 10.0)
	_panel_style_log_collapsed = _create_navy_log_style(LOG_COLLAPSED_BG_ALPHA)
	_panel_style_log_expanded = _create_navy_log_style(LOG_EXPANDED_BG_ALPHA)
	_panel_style_top_transparent = StyleBoxFlat.new()
	_panel_style_top_transparent.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_panel_style_top_transparent.set_border_width_all(0)
	_panel_style_top_transparent.content_margin_left = 0.0
	_panel_style_top_transparent.content_margin_top = 0.0
	_panel_style_top_transparent.content_margin_right = 0.0
	_panel_style_top_transparent.content_margin_bottom = 0.0

	_root_control = Control.new()
	var base_theme: Theme = Theme.new()
	base_theme.default_font_size = MIN_FONT_SIZE
	_root_control.theme = base_theme
	_root_control.name = "HudRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_control)

	_build_top_dock_bar()
	_build_active_effects_tab()
	_build_left_status_panel()
	_build_right_control_panel()
	_build_bottom_action_panel()
	_compose_top_status_ribbon()
	_build_info_popover()
	_register_status_popovers()
	_build_end_modal()

	_ui_built = true
	_apply_style_b_board_visibility()
	apply_responsive_layout()


func _apply_style_b_board_visibility() -> void:
	if not _ui_built:
		return
	var clean: bool = style_b_clean_board_layout
	_update_board_side_panels_visibility()
	if _left_bottom_dock != null and is_instance_valid(_left_bottom_dock):
		_left_bottom_dock.visible = not clean
	if _bottom_legacy_info_row != null and is_instance_valid(_bottom_legacy_info_row):
		_bottom_legacy_info_row.visible = not clean
	if _survival_action_hint_label != null and is_instance_valid(_survival_action_hint_label):
		_survival_action_hint_label.visible = not clean
	if _bottom_actions_panel != null and is_instance_valid(_bottom_actions_panel):
		_bottom_actions_panel.add_theme_stylebox_override("panel", _panel_style_top_transparent if clean else _create_inset_style())
	if _day_phase_badge_panel != null and is_instance_valid(_day_phase_badge_panel):
		_day_phase_badge_panel.visible = true
	_refresh_console_menu_texts()


## 로그 바·타일 정보창 표시: 클린 보드에서는 사용자 설정이 켜져 있고 책 모달·메인 메뉴가 닫혀 있을 때만 노출한다.
func _update_board_side_panels_visibility() -> void:
	if not _ui_built:
		return
	var clean: bool = style_b_clean_board_layout
	var chrome_visible: bool = not is_main_menu_open() and not _is_any_book_modal_open()
	var event_active: bool = has_pending_map_event()
	var is_result_open: bool = _is_event_result_visible()
	if _action_result_banner != null and (not chrome_visible or event_active or is_result_open):
		_clear_action_result_feedback()
	if _top_bar_panel != null and is_instance_valid(_top_bar_panel):
		_top_bar_panel.visible = (not clean) or (_legacy_log_bar_user_visible and chrome_visible and not _active_effects_expanded) # 효과 트레이가 같은 자리를 쓴다
	if _left_panel != null and is_instance_valid(_left_panel):
		var has_tile: bool = bool(_focused_tile_summary.get("valid", false))
		# 세로 화면에서 로그를 펼치면 같은 자리를 쓰므로 정보창을 잠시 접는다.
		var log_covers: bool = _log_expanded and _legacy_log_bar_user_visible and bool(_last_responsive_metrics.get("is_compact", false))
		_left_panel.visible = (not clean) or (chrome_visible and not log_covers and (is_action_info_open() or (_legacy_inspector_user_visible and has_tile)))
	if _bottom_action_panel != null and is_instance_valid(_bottom_action_panel) and chrome_visible:
		_bottom_action_panel.visible = not _is_event_window_open() # 이벤트 창이 행동 버튼 자리까지 쓴다
	_layout_clean_log_bar()
	_refresh_end_turn_prompt()


func _is_event_window_open() -> bool:
	return has_pending_map_event() or _is_event_result_visible()


## 하단 독은 짙은 나무판이다. 상태를 보여 주는 위쪽 양피지 띠와 달리 누르는 곳임을 색으로 구분한다.
static func _create_dock_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = UiThemeB.create_panel_style(Color(0.27, 0.19, 0.13, 0.97), COLOR_BRASS, 3, 12, DOCK_PAD.x, DOCK_PAD.y)
	style.shadow_color = Color(0.12, 0.08, 0.04, 0.45)
	style.shadow_size = 6
	return style


## 나무판 위에 놓는 양피지 카드 (행동, 더 보기)
func _apply_dock_card_theme(button: Button) -> void:
	for state: Array in [
		["normal", UiThemeB.COLOR_PARCHMENT_BRIGHT, COLOR_BRASS], ["hover", UiThemeB.COLOR_GOLD_SOFT, UiThemeB.COLOR_HONEY_GOLD],
		["pressed", UiThemeB.COLOR_SAND_DEEP, UiThemeB.COLOR_GOLD_DARK], ["disabled", Color(0.70, 0.63, 0.53), Color(0.47, 0.38, 0.28)],
	]:
		button.add_theme_stylebox_override(state[0], UiThemeB.create_panel_style(state[1], state[2], 2, 9, 4.0, 4.0))
	for color_key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_key, UiThemeB.COLOR_INK)
	button.add_theme_color_override("font_disabled_color", Color(UiThemeB.COLOR_INK, 0.6))


## 세로 화면은 화면 전체가 축소되어 보이므로 카드를 그만큼 키운다.
func _get_dock_scale() -> float:
	return maxf(1.0, 1.5 * _get_ribbon_width_scale()) if _is_compact_layout() else 1.0


func _get_dock_height() -> float:
	return (ACTION_CARD_SIZE.y + ACTION_TOKEN_OVERHANG) * _get_dock_scale() + DOCK_PAD.y * 2.0


## 리본 바로 아래 한 줄 로그 바. 가로 화면은 좌측 정보창과 우측 패널 사이의 빈 폭 안에서 가운데에 둔다.
func _layout_clean_log_bar() -> void:
	if not style_b_clean_board_layout or _top_bar_panel == null or _top_dock_box == null or _last_responsive_metrics.is_empty():
		return
	var is_compact: bool = bool(_last_responsive_metrics["is_compact"])
	var margin: float = float(_last_responsive_metrics["margin"])
	var vp_size: Vector2 = _last_responsive_metrics["viewport_size"]
	var top: float = _get_clean_side_panel_top()
	var left_edge: float = margin
	var right_edge: float = vp_size.x - margin
	if not is_compact:
		if _left_panel != null and _left_panel.visible:
			left_edge += float(_last_responsive_metrics["left_panel_width"]) + 8.0

	var width: float = minf(right_edge - left_edge, vp_size.x if is_compact else CLEAN_LOG_BAR_WIDTH * float(_last_responsive_metrics["scale_factor"]))
	var center: float = clampf(vp_size.x * 0.5, left_edge + width * 0.5, right_edge - width * 0.5)
	_top_bar_panel.anchor_left = 0.0
	_top_bar_panel.anchor_right = 0.0
	_top_bar_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_top_bar_panel.offset_left = center - width * 0.5
	_top_bar_panel.offset_right = center + width * 0.5
	_top_bar_panel.offset_top = top
	_top_bar_panel.offset_bottom = top
	_log_expand_button.custom_minimum_size = Vector2(0.0, 26.0)
	_log_expand_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _log_expanded:
		# 펼침 높이는 하단 독을 덮지 않는 범위로 제한한다 (나머지는 스크롤).
		var max_h: float = clampf(vp_size.y - top - _get_dock_height() - 100.0, COLLAPSED_LOG_SCROLL_HEIGHT, EXPANDED_LOG_SCROLL_HEIGHT)
		_log_scroll.custom_minimum_size.y = clampf(float(_log_entries.size()) * 25.0, COLLAPSED_LOG_SCROLL_HEIGHT, max_h)


## 턴 종료 확인 창이 쓰는 우측 영역의 폭과 하단 독 위 여백
func _get_right_parchment_width() -> float:
	var vp_w: float = (_last_responsive_metrics["viewport_size"] as Vector2).x
	var margin: float = float(_last_responsive_metrics["margin"])
	if _is_compact_layout():
		return minf(vp_w - margin * 2.0, maxf(340.0, vp_w * 0.62))
	return minf(vp_w - margin * 2.0, maxf(340.0, RIGHT_PARCHMENT_PANEL_WIDTH * float(_last_responsive_metrics["scale_factor"])))


func _get_right_parchment_bottom() -> float:
	return -(_get_dock_height() + float(_last_responsive_metrics["margin"]) + 8.0)


## 하단 독 바로 위 우측에 고정하고 내용에 따라 위로 늘어나게 배치한다.
func _layout_right_parchment_panel(panel: PanelContainer) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var margin: float = float(_last_responsive_metrics["margin"])
	var width: float = _get_right_parchment_width()
	panel.anchor_left = 1.0
	panel.anchor_top = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -(width + margin)
	panel.offset_right = -margin
	panel.offset_top = _get_right_parchment_bottom()
	panel.offset_bottom = _get_right_parchment_bottom()
	panel.custom_minimum_size = Vector2(width, 0.0)


## 결과 팝업 위치: 화면 가운데. 맵 이벤트 결과는 이벤트 창과 같은 크기로, 그림을 옆에 둔 채 이어서 보여 준다.
func _place_combat_popup(is_event: bool) -> void:
	_popup_is_event = is_event
	if _combat_popup_layer == null or not is_instance_valid(_combat_popup_layer) or _last_responsive_metrics.is_empty():
		return
	_popup_left_column.visible = is_event
	_popup_art_frame.visible = is_event
	_popup_item_row.visible = is_event and _popup_item_row.get_child_count() > 0
	var rolls_parent: Node = _popup_left_column if is_event else _popup_text_column
	if _popup_rolls_box.get_parent() != rolls_parent: # 이벤트 결과에서는 판정 내역을 그림 바로 아래에 둔다
		_popup_rolls_box.get_parent().remove_child(_popup_rolls_box)
		rolls_parent.add_child(_popup_rolls_box)
		if not is_event:
			rolls_parent.move_child(_popup_rolls_box, _popup_deltas_label.get_index())
	_popup_rolls_box.modulate.a = 1.0
	var backdrop: ColorRect = _combat_popup_layer.get_node("DialogBackdrop") as ColorRect
	backdrop.color = _event_modal_layer.color if is_event else DIALOG_DIM_COLOR
	# 이벤트 창은 상단 바 아래로 내려오므로, 가림막은 그만큼 더 커야 화면을 다 덮는다
	backdrop.custom_minimum_size = _last_responsive_metrics["viewport_size"] + Vector2(0.0, _get_clean_side_panel_top() * 2.0) if is_event else Vector2.ZERO
	_popup_text_column.modulate.a = 1.0
	_sync_map_interaction_lock()
	if is_event:
		_layout_event_window(_combat_popup_panel, _popup_body, _popup_art_frame, _popup_text_column)
		return
	_combat_popup_layer.offset_top = 0.0
	_combat_popup_layer.offset_bottom = 0.0
	_popup_text_column.custom_minimum_size = Vector2.ZERO
	_popup_body.vertical = _is_compact_layout()
	_popup_rolls_columns.vertical = _popup_body.vertical
	_combat_popup_panel.custom_minimum_size = Vector2(_get_result_popup_width(), 0.0)


## 이벤트 창과 그 결과 창의 공통 배치: 왼쪽에 큰 16:9 그림, 오른쪽에 글. 세로 화면에서는 위아래로 쌓는다.
## 상단 바 아래부터 행동 버튼 자리까지 세로를 모두 쓴다.
func _layout_event_window(panel: PanelContainer, body: BoxContainer, art_frame: Control, text_column: Control, art_height_ratio: float = EVENT_ART_HEIGHT_RATIO) -> void:
	var vp: Vector2 = _get_window_basis()
	var margin: float = float(_last_responsive_metrics["margin"])
	body.vertical = _is_compact_layout()
	var art_w: float = vp.x - margin * 2.0 - 40.0 if body.vertical else minf(vp.x * EVENT_ART_WIDTH_RATIO, vp.y * art_height_ratio * 16.0 / 9.0)
	art_frame.custom_minimum_size = Vector2(roundf(art_w), roundf(art_w * 9.0 / 16.0))
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	text_column.custom_minimum_size = Vector2(0.0 if body.vertical else roundf(clampf(vp.x - margin * 2.0 - 66.0 - art_w, 320.0, 660.0 if art_height_ratio >= EVENT_ART_HEIGHT_RATIO else 820.0)), 0.0)
	var top: float = _get_clean_side_panel_top()
	var area: Control = panel.get_parent() as Control
	area.offset_top = top
	area.offset_bottom = -margin
	panel.custom_minimum_size = Vector2(0.0, 0.0 if body.vertical else vp.y - top - margin)


## 화면에 맞춰 커지는 창의 기준 크기. UI를 줄이면 창도 같은 비율로 줄어, 넓어진 화면을 빈 종이로 채우지 않는다.
func _get_window_basis() -> Vector2:
	return (_last_responsive_metrics["viewport_size"] as Vector2) * get_ui_scale()


func _is_event_result_visible() -> bool:
	return _popup_is_event and _combat_popup_layer != null and is_instance_valid(_combat_popup_layer) and _combat_popup_layer.visible


func _get_clean_side_panel_top() -> float:
	var margin: float = float(_last_responsive_metrics.get("margin", PANEL_MARGIN))
	return margin + _get_ribbon_height() + 6.0


func set_legacy_log_bar_visible(visible_flag: bool) -> void:
	_legacy_log_bar_user_visible = visible_flag
	_apply_style_b_board_visibility()
	apply_responsive_layout()


func set_legacy_inspector_visible(visible_flag: bool) -> void:
	_legacy_inspector_user_visible = visible_flag
	_apply_style_b_board_visibility()
	apply_responsive_layout()


# ==============================================================================
# GDD [UI-02] 동적 해상도 스케일링 (모바일 세로/소형 화면 하한선 및 상/하 영역 분리)
# ==============================================================================
## ui_scale: 설정에서 UI를 줄인 비율. 넓어진 자리만큼 창이 다시 커지지 않게 줄이기 전의 화면으로 배율을 정한다.
static func compute_responsive_metrics(viewport_size: Vector2, ui_scale: float = 1.0) -> Dictionary:
	var w: float = maxf(320.0, viewport_size.x)
	var h: float = maxf(240.0, viewport_size.y)
	var scale_factor: float = clampf(minf(w / REFERENCE_VIEWPORT_SIZE.x, h / REFERENCE_VIEWPORT_SIZE.y) * ui_scale, 0.72, 1.35)
	var is_compact: bool = (w <= 720.0) or (h > w)
	var layout_mode: StringName = &"compact" if is_compact else &"wide"
	var margin: float = maxf(6.0, roundf(PANEL_MARGIN * scale_factor))
	var full_compact_w: float = maxf(260.0, w - margin * 2.0)
	var left_w: float = full_compact_w if is_compact else roundf(LEFT_PANEL_WIDTH * scale_factor)
	var right_w: float = full_compact_w if is_compact else maxf(360.0, w - left_w - margin * 3.0)
	var left_bottom_w: float = full_compact_w if is_compact else clampf(roundf(320.0 * scale_factor), 260.0, 360.0)
	var right_action_w: float = full_compact_w if is_compact else clampf(roundf(460.0 * scale_factor), 360.0, 540.0)
	var popup_w: float = clampf(COMBAT_POPUP_WIDTH * scale_factor, 260.0, maxf(260.0, w - margin * 2.0))
	var backpack_w: float = clampf(BACKPACK_POPUP_WIDTH * scale_factor, 300.0, maxf(300.0, w - margin * 2.0))
	var death_w: float = clampf(DEATH_WARNING_POPUP_WIDTH * scale_factor, 260.0, maxf(260.0, w - margin * 2.0))
	var min_btn_h: float = maxf(MIN_TOUCH_TARGET_HEIGHT, roundf(MIN_TOUCH_TARGET_HEIGHT * maxf(0.95, scale_factor))) if is_compact else maxf(DESKTOP_MIN_BUTTON_HEIGHT, roundf(48.0 * scale_factor))
	var min_font: int = maxi(MOBILE_MIN_FONT_SIZE, int(roundf(float(MOBILE_MIN_FONT_SIZE) * maxf(1.0, scale_factor)))) if is_compact else maxi(MIN_FONT_SIZE, int(roundf(float(MIN_FONT_SIZE) * maxf(1.0, scale_factor))))
	var vital_bar_h: float = maxf(30.0, float(min_font + 12)) if is_compact else maxf(26.0, roundf(26.0 * scale_factor))
	var grid_cols: int = 2 if is_compact else 3
	return {
		"viewport_size": Vector2(w, h),
		"scale_factor": scale_factor,
		"is_compact": is_compact,
		"layout_mode": layout_mode,
		"panels_separated_vertically": is_compact,
		"top_single_line_log": true,
		"top_collapsed_log_lines": MAX_COLLAPSED_LOG_LINES,
		"vitals_above_stats_left": not is_compact,
		"wide_log_bar": not is_compact,
		"three_column_bottom_dock": false,
		"margin": margin,
		"left_panel_width": left_w,
		"right_panel_width": right_w,
		"left_bottom_width": left_bottom_w,
		"right_action_width": right_action_w,
		"popup_width": popup_w,
		"backpack_width": backpack_w,
		"death_warning_width": death_w,
		"min_button_height": min_btn_h,
		"min_font_size": min_font,
		"vital_bar_height": vital_bar_h,
		"grid_columns": grid_cols,
	}


func get_responsive_metrics() -> Dictionary:
	return _last_responsive_metrics.duplicate(true)


## 설정에서 고른 UI 크기. 처음 크기(200%)가 1.0이다. 지도에는 쓰지 않는다.
func get_ui_scale() -> float:
	return clampf(float(_user_settings["ui_scale"]), UI_SCALE_MIN, UI_SCALE_MAX) / float(UI_SCALE_MAX)


func set_ui_scale(percent: int) -> void:
	_user_settings["ui_scale"] = clampi(percent, UI_SCALE_MIN, UI_SCALE_MAX)
	UserSettings.save_all(_user_settings, _settings_path)
	close_info_popover()
	apply_responsive_layout()
	refresh_from_state()
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	_refresh_manual_combat_ui()
	_refresh_sound_controls()


## UI 층만 줄이고, 그만큼 넓어진 자리를 배치에 쓴다. 지도는 다른 층이라 그대로다.
func _apply_ui_scale(screen_size: Vector2) -> Vector2:
	var k: float = get_ui_scale()
	scale = Vector2(k, k)
	if _root_control != null:
		_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT if k == 1.0 else Control.PRESET_TOP_LEFT)
		if k != 1.0:
			_root_control.size = screen_size / k
	var settings_k: float = maxf(1.0, SETTINGS_MIN_SCALE / k)
	if _console_menu_modal_layer != null:
		_console_menu_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_console_menu_modal_layer.scale = Vector2(settings_k, settings_k)
		_console_menu_modal_layer.size = screen_size / k / settings_k
	if _menu_settings_box != null:
		_menu_settings_box.scale = Vector2(settings_k, settings_k)
		_menu_settings_box.pivot_offset = Vector2(0.0, _menu_settings_box.size.y * 0.5)
	return screen_size / k


func apply_responsive_layout(viewport_size_override: Vector2 = Vector2.ZERO) -> Dictionary:
	var vp_size: Vector2 = viewport_size_override
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		var vp: Viewport = get_viewport() if is_inside_tree() else null
		if vp != null:
			vp_size = vp.get_visible_rect().size
		if vp_size.x <= 0.0 or vp_size.y <= 0.0:
			vp_size = REFERENCE_VIEWPORT_SIZE
		vp_size = _apply_ui_scale(vp_size)

	var m: Dictionary = compute_responsive_metrics(vp_size, get_ui_scale())
	_last_responsive_metrics = m
	if not _ui_built:
		return m

	var is_compact: bool = bool(m["is_compact"])
	var margin: float = float(m["margin"])
	var left_w: float = float(m["left_panel_width"])
	var right_w: float = float(m["right_panel_width"])
	var left_bottom_w: float = float(m["left_bottom_width"])
	var right_action_w: float = float(m["right_action_width"])
	var scale_factor: float = float(m["scale_factor"])
	var min_btn_h: float = float(m["min_button_height"])
	var min_font: int = int(m["min_font_size"])
	var vital_bar_h: float = float(m["vital_bar_height"])

	var log_scroll_h: float = EXPANDED_LOG_SCROLL_HEIGHT if _log_expanded else COLLAPSED_LOG_SCROLL_HEIGHT
	var extra_notice_h: float = 22.0 if _log_expanded else 0.0
	var top_bar_h: float = maxf(110.0, min_btn_h + log_scroll_h + extra_notice_h + 24.0)
	var collapsed_top_bar_h: float = maxf(110.0, min_btn_h + COLLAPSED_LOG_SCROLL_HEIGHT + 24.0)
	if _top_bar_panel != null and is_instance_valid(_top_bar_panel):
		_top_bar_panel.anchor_left = 0.0
		_top_bar_panel.anchor_top = 0.0
		_top_bar_panel.anchor_right = 1.0
		_top_bar_panel.anchor_bottom = 0.0
		_top_bar_panel.offset_left = margin
		_top_bar_panel.offset_top = margin
		_top_bar_panel.offset_right = -margin
		_top_bar_panel.offset_bottom = margin + top_bar_h

	var side_top: float = margin * 2.0 + collapsed_top_bar_h
	var show_legacy_top: bool = not style_b_clean_board_layout
	_layout_clean_log_bar()
	# 시안 B: 상단 중앙 5대 바이탈 리본 바 + 바로 아래 접이식 'ACTIVE EFFECTS ▼' 탭 배치
	var effects_top: float = side_top if show_legacy_top else margin
	if _active_effects_container != null and is_instance_valid(_active_effects_container):
		_active_effects_container.anchor_left = 0.0
		_active_effects_container.anchor_top = 0.0
		_active_effects_container.anchor_right = 1.0
		_active_effects_container.anchor_bottom = 0.0
		_active_effects_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_active_effects_container.grow_vertical = Control.GROW_DIRECTION_END
		if style_b_clean_board_layout and not show_legacy_top:
			_active_effects_container.offset_left = margin
			_active_effects_container.offset_top = effects_top
			_active_effects_container.offset_right = -margin
			_active_effects_container.offset_bottom = effects_top
		elif is_compact:
			_active_effects_container.offset_left = margin
			_active_effects_container.offset_top = effects_top
			_active_effects_container.offset_right = -margin
			_active_effects_container.offset_bottom = effects_top
		else:
			_active_effects_container.offset_left = margin * 2.0 + left_w
			_active_effects_container.offset_top = effects_top
			_active_effects_container.offset_right = -margin
			_active_effects_container.offset_bottom = effects_top

	var inspector_top: float = (effects_top + min_btn_h + 6.0) if is_compact else side_top
	if style_b_clean_board_layout:
		inspector_top = _get_clean_side_panel_top()
		if is_compact and _legacy_log_bar_user_visible:
			inspector_top += CLEAN_LOG_BAR_HEIGHT + 8.0
	# 좌상단: 선택 타일 컨텍스트 인스펙터
	if _left_panel != null and is_instance_valid(_left_panel):
		if is_compact:
			_left_panel.anchor_left = 0.0
			_left_panel.anchor_top = 0.0
			_left_panel.anchor_right = 1.0
			_left_panel.anchor_bottom = 0.0
			_left_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_left_panel.grow_vertical = Control.GROW_DIRECTION_END
			_left_panel.offset_left = margin
			_left_panel.offset_top = inspector_top
			_left_panel.offset_right = -margin
			_left_panel.offset_bottom = inspector_top
			_left_panel.custom_minimum_size = Vector2(left_w, 0.0)
		else:
			_left_panel.anchor_left = 0.0
			_left_panel.anchor_top = 0.0
			_left_panel.anchor_right = 0.0
			_left_panel.anchor_bottom = 0.0
			_left_panel.grow_horizontal = Control.GROW_DIRECTION_END
			_left_panel.grow_vertical = Control.GROW_DIRECTION_END
			_left_panel.offset_left = margin
			_left_panel.offset_top = inspector_top
			_left_panel.offset_right = margin + left_w
			_left_panel.offset_bottom = inspector_top
			_left_panel.custom_minimum_size = Vector2(left_w, 0.0)

	# 펼침 로그 이력 드롭다운 (평소에는 1줄 상단 바만 보이고 _right_panel은 접힘 숨김)
	if _right_panel != null and is_instance_valid(_right_panel):
		if is_compact:
			_right_panel.anchor_left = 0.0
			_right_panel.anchor_top = 1.0
			_right_panel.anchor_right = 1.0
			_right_panel.anchor_bottom = 1.0
			_right_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_right_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_right_panel.offset_left = margin
			_right_panel.offset_right = -margin
			_right_panel.offset_top = -(margin + min_btn_h * 4.2)
			_right_panel.offset_bottom = -(margin + min_btn_h * 4.2)
			_right_panel.custom_minimum_size = Vector2(right_w, 0.0)
		else:
			_right_panel.anchor_left = 0.0
			_right_panel.anchor_top = 0.0
			_right_panel.anchor_right = 1.0
			_right_panel.anchor_bottom = 0.0
			_right_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_right_panel.grow_vertical = Control.GROW_DIRECTION_END
			_right_panel.offset_left = margin * 2.0 + left_w
			_right_panel.offset_top = side_top
			_right_panel.offset_right = -margin
			_right_panel.offset_bottom = side_top
			_right_panel.custom_minimum_size = Vector2(right_w, 0.0)

	# v0.3.4 좌하단: 상태창(위) + 스탯창(아래) 수직 스택
	if _left_bottom_dock != null and is_instance_valid(_left_bottom_dock):
		if is_compact:
			_left_bottom_dock.anchor_left = 0.0
			_left_bottom_dock.anchor_top = 1.0
			_left_bottom_dock.anchor_right = 1.0
			_left_bottom_dock.anchor_bottom = 1.0
			_left_bottom_dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_left_bottom_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_left_bottom_dock.offset_left = margin
			_left_bottom_dock.offset_right = -margin
			_left_bottom_dock.offset_top = -(margin + min_btn_h * 3.4)
			_left_bottom_dock.offset_bottom = -(margin + min_btn_h * 3.4)
			_left_bottom_dock.custom_minimum_size = Vector2(left_bottom_w, 0.0)
		else:
			_left_bottom_dock.anchor_left = 0.0
			_left_bottom_dock.anchor_top = 1.0
			_left_bottom_dock.anchor_right = 0.0
			_left_bottom_dock.anchor_bottom = 1.0
			_left_bottom_dock.grow_horizontal = Control.GROW_DIRECTION_END
			_left_bottom_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_left_bottom_dock.offset_left = margin
			_left_bottom_dock.offset_right = margin + left_bottom_w
			_left_bottom_dock.offset_top = -margin
			_left_bottom_dock.offset_bottom = -margin
			_left_bottom_dock.custom_minimum_size = Vector2(left_bottom_w, 0.0)

	# 하단 나무 독: 와이드에서는 상단 바와 같은 폭으로 가운데에 둔다 (anchor_left=1.0, anchor_right=1.0 계약 유지)
	var vp_w: float = float(m["viewport_size"].x)
	var clean_dock_w: float = minf(vp_w - margin * 2.0, 1500.0)
	var dock_h_est: float = _get_dock_height()
	if _bottom_action_panel != null and is_instance_valid(_bottom_action_panel):
		if is_compact:
			_bottom_action_panel.anchor_left = 0.0
			_bottom_action_panel.anchor_top = 1.0
			_bottom_action_panel.anchor_right = 1.0
			_bottom_action_panel.anchor_bottom = 1.0
			_bottom_action_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_bottom_action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_bottom_action_panel.offset_left = margin
			_bottom_action_panel.offset_right = -margin
			_bottom_action_panel.offset_top = -margin
			_bottom_action_panel.offset_bottom = -margin
			_bottom_action_panel.custom_minimum_size = Vector2(right_action_w, 0.0)
		elif style_b_clean_board_layout:
			var side_pad: float = maxf(margin, (vp_w - clean_dock_w) * 0.5)
			_bottom_action_panel.anchor_left = 1.0
			_bottom_action_panel.anchor_top = 1.0
			_bottom_action_panel.anchor_right = 1.0
			_bottom_action_panel.anchor_bottom = 1.0
			_bottom_action_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			_bottom_action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_bottom_action_panel.offset_left = -(vp_w - side_pad)
			_bottom_action_panel.offset_right = -side_pad
			_bottom_action_panel.offset_top = -margin
			_bottom_action_panel.offset_bottom = -margin
			_bottom_action_panel.custom_minimum_size = Vector2(clean_dock_w, 0.0)
		else:
			_bottom_action_panel.anchor_left = 1.0
			_bottom_action_panel.anchor_top = 1.0
			_bottom_action_panel.anchor_right = 1.0
			_bottom_action_panel.anchor_bottom = 1.0
			_bottom_action_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			_bottom_action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_bottom_action_panel.offset_left = -(right_action_w + margin)
			_bottom_action_panel.offset_right = -margin
			_bottom_action_panel.offset_top = -margin
			_bottom_action_panel.offset_bottom = -margin
			_bottom_action_panel.custom_minimum_size = Vector2(right_action_w, 0.0)

	# 시안 B 좌하단 독립 DAY N — MORNING 배지 (큰 폰트에 맞춰 자동 확장)
	if not style_b_clean_board_layout and _day_phase_badge_panel != null and is_instance_valid(_day_phase_badge_panel):
		_day_phase_badge_panel.anchor_left = 0.0
		_day_phase_badge_panel.anchor_top = 1.0
		_day_phase_badge_panel.anchor_right = 0.0
		_day_phase_badge_panel.anchor_bottom = 1.0
		_day_phase_badge_panel.grow_horizontal = Control.GROW_DIRECTION_END
		_day_phase_badge_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		var badge_bottom: float = -(dock_h_est + margin + 10.0)
		_day_phase_badge_panel.offset_left = margin + 12.0
		_day_phase_badge_panel.offset_right = margin + 12.0
		_day_phase_badge_panel.offset_top = badge_bottom
		_day_phase_badge_panel.offset_bottom = badge_bottom

	_layout_action_result_banner()
	if has_pending_map_event():
		_layout_event_choice_box.call_deferred() # 공용 글자 크기 조정이 끝난 뒤 다시 맞춘다

	# 시안 B 보드 책 모달 와이드 반응형 폭 (모바일 친화 확대 UI에 맞춘 넉넉한 폭)
	var book_mid_w: float = (vp_w - margin * 2.0) if is_compact else clampf(vp_w * 0.92, 680.0, 1200.0)
	if _load_confirm_panel != null and is_instance_valid(_load_confirm_panel):
		_load_confirm_panel.custom_minimum_size = Vector2(float(m["popup_width"]), 0.0)
	if _end_turn_confirm_panel != null and is_instance_valid(_end_turn_confirm_panel):
		_layout_right_parchment_panel(_end_turn_confirm_panel)
	if _sleep_modal_panel != null and is_instance_valid(_sleep_modal_panel):
		_sleep_modal_panel.custom_minimum_size = Vector2(book_mid_w, 0.0)
	if is_manual_combat_active():
		_refresh_manual_combat_ui.call_deferred() # 적 칸의 폭과 줄 수를 새 화면 크기에 맞춘다
	if _enemy_intel_panel != null and is_instance_valid(_enemy_intel_panel):
		_enemy_intel_panel.custom_minimum_size = Vector2(minf(vp_w - margin * 2.0, 1300.0), 0.0) # 영어·일본어는 글이 길어 좁은 화면에서 폭을 다 쓴다
	if _save_load_modal_panel != null and is_instance_valid(_save_load_modal_panel):
		_save_load_modal_panel.custom_minimum_size = Vector2(book_mid_w, 0.0)
	if _console_menu_modal_panel != null and is_instance_valid(_console_menu_modal_panel):
		_console_menu_modal_panel.custom_minimum_size = Vector2(minf(vp_w - margin * 2.0, 800.0 * maxf(1.0, scale_factor)), 0.0)
	_layout_main_menu(vp_size, is_compact)

	for holder: Control in _vital_bar_holders:
		if holder != null and is_instance_valid(holder):
			holder.custom_minimum_size = Vector2(holder.custom_minimum_size.x, vital_bar_h)

	if _game_over_box != null and is_instance_valid(_game_over_box):
		_layout_end_window()
	if _combat_popup_panel != null and is_instance_valid(_combat_popup_panel):
		_place_combat_popup(_popup_is_event)
	if _backpack_popup_panel != null and is_instance_valid(_backpack_popup_panel):
		var bp_wide_w: float = (vp_w - margin * 2.0) if is_compact else clean_dock_w # 하단 독과 같은 폭이라 가방 버튼 자리까지 덮는다
		_backpack_popup_panel.custom_minimum_size = Vector2(bp_wide_w, 0.0)
	if _backpack_grid != null and is_instance_valid(_backpack_grid):
		_layout_backpack()
	if _death_warning_panel != null and is_instance_valid(_death_warning_panel):
		_layout_death_warning()
	if _growth_notice_panel != null:
		_layout_growth_notice()
	if is_first_guide_visible():
		_layout_first_guide.call_deferred() # 하단 버튼과 정보창의 자리가 정해진 뒤에 맞춘다
	if _loot_popup_panel != null and is_instance_valid(_loot_popup_panel):
		_loot_popup_panel.custom_minimum_size = Vector2(book_mid_w, 0.0)
		_loot_columns.vertical = is_compact
		_loot_items_scroll.custom_minimum_size.y = 220.0

	for entry: Dictionary in _responsive_labels:
		if is_instance_valid(entry["label"]): # 창을 다시 그리며 지운 글자는 건너뛴다
			var lbl: Label = entry["label"] as Label
			var base_sz: int = int(entry.get("base_size", 12))
			# 기본 크기가 이미 최소 18이므로 가로 화면에서는 더 키우지 않는다. 더 키우면 창이 화면보다 커져 버튼이 밀려난다.
			var scaled_sz: int = clampi(int(roundf(float(base_sz) * scale_factor * 1.48)), min_font, 36) if is_compact else base_sz
			lbl.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, scaled_sz))

	if style_b_clean_board_layout and not is_compact:
		var side_labels: Array[Label] = [_tile_title_label, _threat_level_label, _top_log_title_label, _threat_forecast_label, _save_meta_label]
		side_labels.append_array(_log_line_labels)
		for side_lbl: Label in side_labels:
			if side_lbl != null and is_instance_valid(side_lbl):
				side_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		_tile_title_label.add_theme_font_size_override("font_size", 18)
		for detail_lbl: Label in [_tile_status_label, _tile_poi_label, _tile_site_label, _tile_entity_label, _tile_event_label, _tile_road_label]:
			detail_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)

	var btn_font: int = maxi(min_font, int(roundf(float(min_font) * 1.08)))
	for btn: Button in _responsive_buttons:
		if btn != null and is_instance_valid(btn):
			var kit: Vector2 = btn.get_meta("kit_size", Vector2(min_btn_h, btn_font))
			btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, kit.x)
			btn.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(kit.y)))

	# 정보창 버튼: [이동][내 위치] 한 줄
	for tile_btn: Button in [_tile_move_button, _center_player_button]:
		tile_btn.custom_minimum_size.x = 0.0 if is_compact else roundf(120.0 * scale_factor)

	var dock_k: float = _get_dock_scale()
	var card_size: Vector2 = (ACTION_CARD_SIZE * dock_k).round()
	_dock_row.add_theme_constant_override("separation", int(ACTION_CARD_GAP * dock_k))
	_dock_margin.add_theme_constant_override("margin_top", roundi(ACTION_TOKEN_OVERHANG * dock_k))
	_action_bar.add_theme_constant_override("separation", int(ACTION_CARD_GAP * dock_k))
	_backpack_button.custom_minimum_size = Vector2(roundf(84.0 * dock_k), card_size.y)
	_dock_divider.custom_minimum_size.x = roundf(16.0 * dock_k)
	_action_page_button.custom_minimum_size = Vector2(roundf(50.0 * dock_k), card_size.y)
	_dock_tent_button.custom_minimum_size = Vector2(roundf(124.0 * dock_k), card_size.y)
	_dock_tent_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(MIN_FONT_SIZE * dock_k)))
	_dock_end_turn_button.custom_minimum_size.x = roundf(132.0 * dock_k)
	_layout_dock_end_turn_button(card_size.y, roundi(btn_font * (1.2 if is_compact else 1.0)))
	_action_page_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(20.0 * dock_k)))
	for bag_label: Label in [_bag_count_label, _bag_name_label]:
		bag_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(MIN_FONT_SIZE * dock_k)))

	if style_b_clean_board_layout:
		_threat_level_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)

	if _active_effects_toggle_button != null and is_instance_valid(_active_effects_toggle_button):
		_active_effects_toggle_button.custom_minimum_size = Vector2(0.0, 26.0)
		_active_effects_overflow_button.custom_minimum_size = Vector2(74.0, 26.0)
		_active_effects_overflow_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)

	if _active_effects_tray_panel != null and is_instance_valid(_active_effects_tray_panel):
		# 와이드 클린 보드에서는 좌우 정보창과 겹치지 않도록 트레이를 중앙 폭으로 제한한다.
		var limit_tray: bool = style_b_clean_board_layout and not is_compact
		_active_effects_tray_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if limit_tray else Control.SIZE_FILL
		_active_effects_tray_panel.custom_minimum_size = Vector2(maxf(320.0, vp_w - (left_w + margin * 2.0) * 2.0) if limit_tray else 0.0, 0.0)

	for row: Dictionary in _action_rows.values():
		(row["button"] as Button).custom_minimum_size = card_size
		(row["icon"] as Control).custom_minimum_size = Vector2(44.0, 44.0) * dock_k
		for card_label: Label in [row["name"], row["ap"]]:
			card_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(MIN_FONT_SIZE * dock_k)))
		(row["token"] as Control).position = Vector2(-3.0, -ACTION_TOKEN_OVERHANG * dock_k)
	_layout_action_bar()
	_layout_action_bar.call_deferred() # 독의 폭이 정해진 뒤 한 번 더 나눈다

	if _day_phase_label != null and is_instance_valid(_day_phase_label):
		_day_phase_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, 15 if style_b_clean_board_layout else maxi(17, min_font + 1)))
	_layout_status_ribbon()

	# 메인 타이틀 우상단 상태 배지는 2줄 콤팩트 크기로 유지해 중앙 타이틀과 겹치지 않게 한다

	# 배낭 상단 탭·필터·장비 슬롯 버튼은 시안 B 책 비율에 맞춰 720p 세로 안에 완벽 수납되도록 콤팩트 높이 유지
	var sub_btn_h: float = 32.0
	for sub_btn: Button in [_backpack_tab_use_button, _backpack_tab_craft_button, _backpack_tab_dismantle_button, _backpack_tab_reliquary_button]:
		if sub_btn != null and is_instance_valid(sub_btn):
			sub_btn.custom_minimum_size = Vector2(sub_btn.custom_minimum_size.x, sub_btn_h)
			sub_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for f_btn_v: Variant in _backpack_filter_buttons.values():
		var f_btn: Button = f_btn_v as Button
		if f_btn != null and is_instance_valid(f_btn):
			f_btn.custom_minimum_size = Vector2(f_btn.custom_minimum_size.x, 28.0)
			f_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for eq_btn_v: Variant in _backpack_equip_slot_buttons.values():
		var eq_btn: Button = eq_btn_v as Button
		if eq_btn != null and is_instance_valid(eq_btn):
			eq_btn.custom_minimum_size = Vector2(eq_btn.custom_minimum_size.x, 64.0)
			eq_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _backpack_discard_button != null and is_instance_valid(_backpack_discard_button):
		_backpack_discard_button.custom_minimum_size.y = 34.0
		_backpack_discard_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)

	# 전투 · 적 도감 모달 버튼들은 720p 책 프레임 비율에 맞춰 정돈된 크기로 유지
	for c_btn: Button in [_combat_attack_button, _combat_use_item_button, _combat_flee_button]:
		if c_btn != null and is_instance_valid(c_btn):
			c_btn.custom_minimum_size = Vector2(1.0, COMBAT_ACTION_HEIGHT)
			c_btn.add_theme_font_size_override("font_size", 23)
	for c_pill: Button in [_combat_bag_shortcut_button, _combat_intel_shortcut_button, _enemy_intel_filter_all_button, _enemy_intel_filter_met_button]:
		if c_pill != null and is_instance_valid(c_pill):
			c_pill.custom_minimum_size = Vector2(maxf(84.0, c_pill.custom_minimum_size.x), 44.0)
			c_pill.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _combat_session_close_button != null and is_instance_valid(_combat_session_close_button):
		_combat_session_close_button.custom_minimum_size = Vector2(260.0, 56.0)
		_combat_session_close_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _enemy_intel_close_button != null and is_instance_valid(_enemy_intel_close_button):
		_enemy_intel_close_button.custom_minimum_size = Vector2(250.0, 44.0)
		_enemy_intel_close_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _save_load_auto_load_button != null and is_instance_valid(_save_load_auto_load_button):
		_save_load_auto_load_button.custom_minimum_size = Vector2(114.0, 38.0)
		_save_load_auto_load_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for sl_btn: Button in _save_load_slot_load_buttons:
		if sl_btn != null and is_instance_valid(sl_btn):
			sl_btn.custom_minimum_size = Vector2(78.0, 34.0)
			sl_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for ow_btn: Button in _save_load_slot_overwrite_buttons:
		if ow_btn != null and is_instance_valid(ow_btn):
			ow_btn.custom_minimum_size = Vector2(106.0, 34.0)
			ow_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for dl_btn: Button in _save_load_slot_delete_buttons:
		if dl_btn != null and is_instance_valid(dl_btn):
			dl_btn.custom_minimum_size = Vector2(88.0, 34.0)
			dl_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _world_seed_random_button != null and is_instance_valid(_world_seed_random_button):
		_world_seed_random_button.custom_minimum_size = Vector2(108.0, 34.0)
		_world_seed_random_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _save_load_cancel_button != null and is_instance_valid(_save_load_cancel_button):
		_save_load_cancel_button.custom_minimum_size = Vector2(108.0, 36.0)
		_save_load_cancel_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _save_load_close_button != null and is_instance_valid(_save_load_close_button):
		_save_load_close_button.custom_minimum_size = Vector2(108.0, 36.0)
		_save_load_close_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _sleep_confirm_button != null and is_instance_valid(_sleep_confirm_button):
		_sleep_confirm_button.custom_minimum_size = Vector2(320.0, 46.0)
		_sleep_confirm_button.add_theme_font_size_override("font_size", 20)
	if _loot_cancel_button != null and is_instance_valid(_loot_cancel_button):
		_loot_cancel_button.custom_minimum_size = Vector2(240.0, 50.0)
		_loot_cancel_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	if _loot_accept_button != null and is_instance_valid(_loot_accept_button):
		_loot_accept_button.custom_minimum_size = Vector2(320.0, 50.0)
		_loot_accept_button.add_theme_font_size_override("font_size", 21)

	_style_main_menu_buttons(vp_size)
	_style_new_game_dialog()
	_refresh_active_effects_ui()
	return m


## V2-11 시안 비율(1152x648 기준): 로고 → 5버튼 세로 스택, 우하단 LATEST RECORD
func _get_main_menu_scale(vp_size: Vector2) -> float:
	if vp_size.y > vp_size.x: # 세로 화면은 옆에 기록 패널이 없으므로 터치하기 좋게 키운다
		return clampf(minf(vp_size.x / 640.0, vp_size.y / 900.0), 0.60, 1.80)
	return clampf(minf(vp_size.x / 1152.0, vp_size.y / 648.0), 0.60, maxf(1.60, 0.80 / get_ui_scale()))


func _layout_main_menu(vp_size: Vector2, is_compact: bool) -> void:
	if _main_menu_panel == null or not is_instance_valid(_main_menu_panel):
		return
	var k: float = _get_main_menu_scale(vp_size)
	var top: float = maxf(0.0, (vp_size.y - 648.0 * k) * 0.5)
	var buttons_top: float = top + (314.0 if _main_menu_has_badge_logo else 286.0) * k
	_main_menu_title_anchor.offset_top = top + (22.0 if _main_menu_has_badge_logo else 8.0) * k
	if _main_menu_logo_rect != null:
		_main_menu_logo_rect.custom_minimum_size = (Vector2(270.0, 288.0) if _main_menu_has_badge_logo else Vector2(498.0, 275.0)) * k
	_main_menu_panel.anchor_top = 0.0
	_main_menu_panel.anchor_bottom = 0.0
	_main_menu_panel.grow_vertical = Control.GROW_DIRECTION_END
	_main_menu_panel.offset_top = buttons_top
	_main_menu_panel.offset_bottom = buttons_top
	_main_menu_panel.custom_minimum_size = Vector2(minf(296.0 * k, vp_size.x - 24.0), 0.0)
	# 넓은 화면에서는 배경 그림의 양피지 테두리 안쪽에, 좁은 화면에서는 모서리에 붙인다
	var inset: Vector2 = Vector2(18.0, 14.0) if is_compact else Vector2(54.0, 46.0) * k
	var side: float = inset.x if is_compact else 82.0 * k
	_main_menu_status_badge.offset_top = inset.y
	var badge_side: float = inset.x if is_compact else 60.0 * k # 글이 길어도 로고에 닿지 않게 테두리 가까이 붙인다
	_main_menu_status_badge.offset_left = -badge_side
	_main_menu_status_badge.offset_right = -badge_side
	_main_menu_copy_strip.offset_left = side
	# 저작권 문구는 배경 그림 속 풀밭과 아래쪽 장식 선 사이에 둔다
	var copy_bottom: float = inset.y if is_compact else 33.0 * k
	_main_menu_copy_strip.offset_top = -copy_bottom
	_main_menu_copy_strip.offset_bottom = -copy_bottom
	if _menu_latest_record_card != null and is_instance_valid(_menu_latest_record_card):
		_menu_latest_record_card.visible = not is_compact
		_menu_latest_record_card.custom_minimum_size = Vector2(268.0, 324.0) * k
		_menu_latest_record_card.offset_right = -46.0 * k
		_menu_latest_record_card.offset_left = -46.0 * k
		_menu_latest_record_card.offset_bottom = -38.0 * k
		_menu_latest_record_card.offset_top = -38.0 * k


## 화면 배율에 맞춰 메뉴 키트 그림·글자 크기를 다시 입힌다 (공용 버튼 크기 조정 뒤에 적용).
func _style_main_menu_buttons(vp_size: Vector2) -> void:
	if _menu_new_game_button == null or not is_instance_valid(_menu_new_game_button):
		return
	var k: float = _get_main_menu_scale(vp_size)
	for mm_btn: Button in _menu_button_parts:
		mm_btn.custom_minimum_size = Vector2(0.0, 53.0 * k)
		var parts: Dictionary = _menu_button_parts[mm_btn] as Dictionary
		var icon: TextureRect = parts["icon"] as TextureRect
		icon.offset_left = -45.0 * k
		icon.offset_right = -17.0 * k
		icon.offset_top = -14.0 * k
		icon.offset_bottom = 14.0 * k
		for state: Array in [["normal", "button_normal"], ["hover", "button_hover"], ["pressed", "button_pressed"], ["disabled", "button_normal"]]:
			var style: StyleBoxTexture = _create_menu_slice_style(String(state[1]), 0.235 * k, 66.0, 66.0, Vector4(12.0, 2.0, 12.0, 2.0) * k)
			if style != null:
				if state[0] == "disabled":
					style.modulate_color = Color(0.80, 0.78, 0.74, 0.96)
				mm_btn.add_theme_stylebox_override(String(state[0]), style)
			else:
				var box: StyleBox = mm_btn.get_theme_stylebox(String(state[0]))
				box.content_margin_top = 3.0
				box.content_margin_bottom = 3.0
	_fit_main_menu_text(k)
	var body_size: int = maxi(MIN_FONT_SIZE, roundi(16.0 * k))
	_menu_latest_record_title_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(17.0 * k)))
	for size_key: String in ["normal_font_size", "bold_font_size"]:
		_menu_latest_record_body_label.add_theme_font_size_override(size_key, body_size)
	_menu_latest_record_version_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(10.0 * k)))
	var card_style: StyleBoxTexture = _create_menu_slice_style("panel_record", 0.38 * k, 90.0, 90.0, Vector4(35.0, 28.0, 32.0, 34.0) * k)
	if card_style != null:
		_menu_latest_record_card.add_theme_stylebox_override("panel", card_style)
	for drawer: PanelContainer in [_menu_history_box, _menu_settings_box]:
		var drawer_style: StyleBoxTexture = _create_menu_slice_style("panel_record", 0.38 * k, 90.0, 90.0, Vector4(28.0, 26.0, 28.0, 24.0) * k)
		if drawer_style != null:
			drawer.add_theme_stylebox_override("panel", drawer_style)
	_main_menu_status_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(12.5 * k)))
	if _main_menu_status_icon != null:
		_main_menu_status_icon.custom_minimum_size = Vector2(40.0, 34.0) * k
	var ribbon_style: StyleBoxTexture = _create_menu_slice_style("ribbon_badge", 0.38 * k, 130.0, 50.0, Vector4(38.0, 3.0, 38.0, 17.0) * k)
	if ribbon_style != null:
		_main_menu_status_badge.add_theme_stylebox_override("panel", ribbon_style)
		_main_menu_status_badge.custom_minimum_size = Vector2(320.0, 78.0) * k


## 제목과 설명이 오른쪽 아이콘과 겹치지 않을 때까지 글자를 줄인다. 언어나 저장 기록이 바뀌면 다시 부른다.
func _fit_main_menu_text(k: float) -> void:
	var room: float = _main_menu_panel.custom_minimum_size.x - 92.0 * k
	for parts: Dictionary in _menu_button_parts.values():
		for part: Array in [["title", roundi(21.0 * k), MIN_FONT_SIZE], ["sub", roundi(11.5 * k), MENU_SUB_MIN_FONT_SIZE]]:
			var label: Label = parts[part[0]] as Label
			var text: String = label.text.to_upper() if label.uppercase else label.text
			var font_size: int = maxi(MIN_FONT_SIZE, int(part[1]))
			while font_size > int(part[2]) and label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
				font_size -= 1
			label.add_theme_font_size_override("font_size", font_size)


## 키트 조각을 화면 크기에 맞게 줄인 텍스처. 조각 파일이 없으면 null (호출부는 기존 StyleBox를 그대로 쓴다).
func _get_menu_slice_texture(slice_name: String, slice_scale: float) -> Texture2D:
	var key: String = "%s@%.3f" % [slice_name, slice_scale]
	if _menu_slice_cache.has(key):
		return _menu_slice_cache[key] as Texture2D
	var scaled: Texture2D = null
	var source_path: String = HUD_SLICE_DIR + slice_name.trim_prefix("hud/") if slice_name.begins_with("hud/") else MENU_SLICE_DIR + slice_name
	var source: Texture2D = _load_cached_item_texture(source_path + ".png")
	var img: Image = source.get_image() if source != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		img.resize(maxi(1, roundi(img.get_width() * slice_scale)), maxi(1, roundi(img.get_height() * slice_scale)), Image.INTERPOLATE_LANCZOS)
		scaled = ImageTexture.create_from_image(img)
	_menu_slice_cache[key] = scaled
	return scaled


## 9-slice 스타일. margin_x/y는 원본 조각의 모서리 크기(px), content는 안쪽 여백(왼·위·오른·아래).
func _create_menu_slice_style(slice_name: String, slice_scale: float, margin_x: float, margin_y: float, content: Vector4) -> StyleBoxTexture:
	var tex: Texture2D = _get_menu_slice_texture(slice_name, slice_scale)
	if tex == null:
		return null
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = tex
	style.texture_margin_left = margin_x * slice_scale
	style.texture_margin_right = margin_x * slice_scale
	style.texture_margin_top = margin_y * slice_scale
	style.texture_margin_bottom = margin_y * slice_scale
	style.content_margin_left = content.x
	style.content_margin_top = content.y
	style.content_margin_right = content.z
	style.content_margin_bottom = content.w
	return style


## 글자가 하나뿐인 일반 버튼에 메뉴 키트 그림을 입힌다. 강조 버튼은 평소에도 금색 조각을 쓴다.
func _apply_menu_slice_button(button: Button, is_highlighted: bool, fixed_scale: float = 0.0) -> void:
	var k: float = fixed_scale if fixed_scale > 0.0 else _get_main_menu_scale(_last_responsive_metrics["viewport_size"] as Vector2)
	for state: Array in [["normal", "button_hover" if is_highlighted else "button_normal"], ["hover", "button_hover"], ["pressed", "button_pressed"], ["disabled", "button_normal"]]:
		var style: StyleBoxTexture = _create_menu_slice_style(String(state[1]), 0.235 * k, 66.0, 66.0, Vector4(14.0, 6.0, 14.0, 6.0) * k)
		if style == null:
			return # 조각이 없으면 기존 StyleBox 유지
		if state[0] == "disabled":
			style.modulate_color = Color(0.80, 0.78, 0.74, 0.72)
		button.add_theme_stylebox_override(String(state[0]), style)
	button.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	button.add_theme_color_override("font_hover_color", UiThemeB.COLOR_INK)
	button.add_theme_color_override("font_pressed_color", UiThemeB.COLOR_CREAM)


## 난이도 선택 창도 메인 메뉴와 같은 배율·테두리·버튼을 쓴다.
func _style_new_game_dialog() -> void:
	if _new_game_confirm_panel == null or not is_instance_valid(_new_game_confirm_panel):
		return
	var vp_size: Vector2 = _last_responsive_metrics["viewport_size"] as Vector2
	var k: float = _get_main_menu_scale(vp_size)
	_new_game_confirm_panel.custom_minimum_size = Vector2(minf(500.0 * k, vp_size.x - 24.0), 0.0)
	var frame: StyleBoxTexture = _create_menu_slice_style("panel_record", 0.42 * k, 90.0, 90.0, Vector4(44.0, 38.0, 44.0, 38.0) * k)
	if frame != null:
		_new_game_confirm_panel.add_theme_stylebox_override("panel", frame)
	_new_game_confirm_title_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(20.0 * k)))
	for label: Label in [_new_game_difficulty_desc_label, _new_game_confirm_body_label]:
		label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(15.0 * k)))
	for id: StringName in _new_game_difficulty_buttons:
		_apply_menu_slice_button(_new_game_difficulty_buttons[id] as Button, id == _new_game_difficulty)
	_new_game_confirm_close_button.custom_minimum_size = CORNER_CLOSE_BUTTON_SIZE * maxf(1.0, k)
	_new_game_confirm_close_button.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(14.0 * maxf(1.0, k))))
	_apply_menu_slice_button(_new_game_confirm_yes_button, false)
	_apply_menu_slice_button(_new_game_confirm_no_button, true)
	_apply_menu_slice_button(_new_game_guide_button, false)
	for button: Button in _new_game_difficulty_buttons.values() + [_new_game_guide_button, _new_game_confirm_yes_button, _new_game_confirm_no_button]:
		button.custom_minimum_size = Vector2(0.0, 44.0 * k)
		button.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(16.0 * k)))


func _get_menu_title_font() -> Font:
	if _menu_title_font == null:
		# 게임에 넣은 글씨체라 기기가 달라도 같게 보인다. 없는 글자만 기본 글씨체로 나온다
		var serif: FontVariation = FontVariation.new()
		serif.base_font = load(TITLE_FONT_DIR + "menu_title_ko.ttf") as Font
		serif.fallbacks = [load(TITLE_FONT_DIR + "menu_title_ja.ttf") as Font, ThemeDB.fallback_font]
		_menu_title_font = serif
	return _menu_title_font


## 메인 메뉴 버튼: 가운데 제목·설명 2줄 + 오른쪽 아이콘. 상태별 글자색은 버튼을 그릴 때 함께 바꾼다.
func _create_main_menu_button(id: String, title: String, sub: String, icon_name: String, fallback_theme: StringName, handler: Callable) -> Button:
	var button: Button = _create_button("", handler)
	button.accessibility_name = title
	UiThemeB.apply_button_theme(button, fallback_theme)
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	text_box.add_theme_constant_override("separation", -4)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(text_box)
	var title_label: Label = Label.new()
	_bind_tr(title_label, "ui.title.%s" % id, title)
	title_label.add_theme_font_override("font", _get_menu_title_font())
	title_label.uppercase = true
	var sub_label: Label = Label.new()
	_bind_tr(sub_label, "ui.title.%s_sub" % id, sub)
	for label: Label in [title_label, sub_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_box.add_child(label)
	var icon: TextureRect = TextureRect.new()
	icon.texture = _get_menu_slice_texture(icon_name, 0.4)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 1.0
	icon.anchor_right = 1.0
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	button.add_child(icon)
	_menu_button_parts[button] = {"title": title_label, "sub": sub_label, "icon": icon}
	button.draw.connect(func() -> void:
		var mode: BaseButton.DrawMode = button.get_draw_mode()
		var ink: Color = UiThemeB.COLOR_INK
		if mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED:
			ink = UiThemeB.COLOR_CREAM
		elif mode == BaseButton.DRAW_DISABLED:
			ink = Color(UiThemeB.COLOR_INK_MUTED, 0.80)
		title_label.add_theme_color_override("font_color", ink)
		sub_label.add_theme_color_override("font_color", ink)
		icon.modulate = Color(MENU_ICON_COLOR, 0.45) if mode == BaseButton.DRAW_DISABLED else (UiThemeB.COLOR_CREAM if ink == UiThemeB.COLOR_CREAM else MENU_ICON_COLOR)
	)
	return button


func _on_viewport_size_changed() -> void:
	apply_responsive_layout()
	_refresh_manual_combat_ui()


func _build_top_dock_bar() -> void:
	# v0.3.6 최상단 통합 바: [일차·체온·흔적 상태] | [반투명 인플레이스 확장 알림 로그창 (스크롤바 기본 표시)]
	# 메뉴(설정·저장·로드·메인화면 복귀) 버튼은 알림창 우측에서 하단 콘솔 창 우측으로 이동했다.
	_top_bar_panel = PanelContainer.new()
	_top_bar_panel.name = "TopDockBar"
	_top_bar_panel.anchor_left = 0.0
	_top_bar_panel.anchor_top = 0.0
	_top_bar_panel.anchor_right = 1.0
	_top_bar_panel.anchor_bottom = 0.0
	_top_bar_panel.offset_left = PANEL_MARGIN
	_top_bar_panel.offset_top = PANEL_MARGIN
	_top_bar_panel.offset_right = -PANEL_MARGIN
	_top_bar_panel.offset_bottom = PANEL_MARGIN + 116.0
	_top_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_panel.add_theme_stylebox_override("panel", _panel_style_top_transparent)
	_root_control.add_child(_top_bar_panel)

	var top_hbox: BoxContainer = BoxContainer.new()
	_top_dock_box = top_hbox
	top_hbox.add_theme_constant_override("separation", 8)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_panel.add_child(top_hbox)

	# 1) 좌측 통합 상태 그룹: 일차 + 체온(외기) + 흔적 상태
	_top_unified_status_box = PanelContainer.new()
	_top_unified_status_box.name = "UnifiedTopStatusGroup"
	_top_unified_status_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_top_unified_status_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top_unified_status_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_unified_status_box.add_theme_stylebox_override("panel", _panel_style_normal)
	top_hbox.add_child(_top_unified_status_box)

	var status_vbox: VBoxContainer = VBoxContainer.new()
	status_vbox.add_theme_constant_override("separation", 3)
	status_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_unified_status_box.add_child(status_vbox)

	var status_row: BoxContainer = BoxContainer.new()
	_top_status_row = status_row
	status_row.add_theme_constant_override("separation", 8)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_vbox.add_child(status_row)

	_day_label = _create_label("1 / 100", 13, COLOR_TEXT)
	_day_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(_day_label)

	_top_temp_label = _create_label("외기 20.0℃", 12, COLOR_OK)
	_top_temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(_top_temp_label)

	_traces_label = _create_label(_format_traces_value(0, ForagingSystem.TRACES_LIMIT, ForagingSystem.TRACES_LOW), 12, COLOR_MUTED)
	_traces_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_traces_label.clip_text = true
	_traces_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_vbox.add_child(_traces_label)

	# 2) 반투명 인플레이스 확장 알림 로그창 (기본 4줄 + 스크롤바 항상 표시, [펼치기] 시 세로 인플레이스 확장)
	_top_log_bar_box = PanelContainer.new()
	_top_log_bar_box.name = "TopActivityLogBar"
	_top_log_bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_log_bar_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top_log_bar_box.mouse_filter = Control.MOUSE_FILTER_STOP # 로그를 끌 때 뒤의 지도가 움직이지 않게 한다
	_top_log_bar_box.add_theme_stylebox_override("panel", _panel_style_log_collapsed)
	top_hbox.add_child(_top_log_bar_box)

	var log_bar_vbox: VBoxContainer = VBoxContainer.new()
	log_bar_vbox.add_theme_constant_override("separation", 3)
	log_bar_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_log_bar_box.add_child(log_bar_vbox)

	var log_hdr_row: HBoxContainer = HBoxContainer.new()
	log_hdr_row.add_theme_constant_override("separation", 6)
	log_hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bar_vbox.add_child(log_hdr_row)

	_threat_box = PanelContainer.new()
	_threat_box.name = "ThreatNoticeBanner"
	_threat_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_threat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_OK))
	log_hdr_row.add_child(_threat_box)

	_threat_level_label = _create_label("위협: 평온", 11, COLOR_OK)
	_threat_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_box.add_child(_threat_level_label)

	_top_log_title_label = _create_label("활동 로그 (0 / %d)" % MAX_LOG_HISTORY, 11, COLOR_MUTED)
	_top_log_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_log_title_label.clip_text = true
	_top_log_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_top_log_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_hdr_row.add_child(_top_log_title_label)
	_log_header_label = _top_log_title_label

	_top_log_line_label = Label.new() # 접힘 상태의 최신 로그 1줄
	_top_log_line_label.name = "TopLogSingleLine"
	_top_log_line_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_log_line_label.clip_text = true
	_top_log_line_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_top_log_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_log_line_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	log_hdr_row.add_child(_top_log_line_label)

	_log_expand_button = _create_button("", _on_log_expand_pressed)
	_apply_navy_text_button(_log_expand_button)
	_log_expand_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_log_expand_button.custom_minimum_size = Vector2(58.0, 0.0)
	log_hdr_row.add_child(_log_expand_button)

	# 펼침 시 상단 로그창 내부에 함께 노출되는 위협 예고 상세 + 저장 메타 요약 행
	_top_log_extra_notice_row = HBoxContainer.new()
	_top_log_extra_notice_row.name = "TopLogExpandedNoticeRow"
	_top_log_extra_notice_row.add_theme_constant_override("separation", 8)
	_top_log_extra_notice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_log_extra_notice_row.visible = false
	log_bar_vbox.add_child(_top_log_extra_notice_row)

	_threat_forecast_label = _create_label("이벤트 25% · 적 기본", 11, COLOR_CAUTION)
	_threat_forecast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_threat_forecast_label.clip_text = true
	_threat_forecast_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_threat_forecast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_log_extra_notice_row.add_child(_threat_forecast_label)

	_save_meta_label = _create_label("저장 기록: 없음", 11, COLOR_MUTED)
	_save_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_meta_label.clip_text = true
	_save_meta_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_save_meta_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_log_extra_notice_row.add_child(_save_meta_label)

	# 인플레이스 스크롤 컨테이너 (스크롤바 기본 표시: SCROLL_MODE_SHOW_ALWAYS)
	_log_scroll = _create_scroll()
	_log_scroll.name = "LogScrollContainer"
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_log_scroll.custom_minimum_size = Vector2(0.0, COLLAPSED_LOG_SCROLL_HEIGHT)
	_log_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	log_bar_vbox.add_child(_log_scroll)

	_log_list_vbox = VBoxContainer.new()
	_log_list_vbox.name = "TopLogPreviewLines"
	_log_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_list_vbox.add_theme_constant_override("separation", 1)
	_log_list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_scroll.add_child(_log_list_vbox)
	_top_log_preview_vbox = _log_list_vbox

	_log_line_labels.clear()
	_top_log_preview_labels.clear()
	for line_idx: int in range(MAX_COLLAPSED_LOG_LINES):
		var preview_lbl: Label = _create_label(
			"[안내] 주황 테두리 안의 칸을 두 번 눌러 이동" if line_idx == 0 else "",
			11,
			COLOR_TEXT if line_idx == 0 else COLOR_MUTED
		)
		preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview_lbl.clip_text = true
		preview_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		preview_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_log_list_vbox.add_child(preview_lbl)
		_log_line_labels.append(preview_lbl)
		_top_log_preview_labels.append(preview_lbl)
	_top_log_single_label = _log_line_labels[0]
	_top_system_corner_box = null


func _build_active_effects_tab() -> void:
	# 시안 B: 상단 중앙 5대 수치 바이탈 리본 바 + 바로 아래 접이식 'ACTIVE EFFECTS ▼' 탭 + 칩 트레이 + 모바일 +N 더보기
	_active_effects_container = VBoxContainer.new()
	_active_effects_container.name = "ActiveEffectsContainer"
	_active_effects_container.anchor_left = 0.0
	_active_effects_container.anchor_top = 0.0
	_active_effects_container.anchor_right = 1.0
	_active_effects_container.anchor_bottom = 0.0
	_active_effects_container.offset_left = PANEL_MARGIN * 2.0 + LEFT_PANEL_WIDTH
	_active_effects_container.offset_top = PANEL_MARGIN * 2.0 + 116.0
	_active_effects_container.offset_right = -PANEL_MARGIN
	_active_effects_container.add_theme_constant_override("separation", 3)
	_active_effects_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(_active_effects_container)

	# 상단 중앙 5대 수치 리본 바 (HP / Food / Water / Stress / AP)
	var ribbon_center_row: HBoxContainer = HBoxContainer.new()
	ribbon_center_row.name = "TopVitalsRibbonRow"
	ribbon_center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ribbon_center_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_effects_container.add_child(ribbon_center_row)

	_top_vitals_ribbon_panel = PanelContainer.new()
	_top_vitals_ribbon_panel.name = "TopVitalsRibbonPanel"
	_top_vitals_ribbon_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_vitals_ribbon_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_vitals_ribbon_panel.custom_minimum_size = Vector2(0.0, CLEAN_RIBBON_HEIGHT)
	_top_vitals_ribbon_panel.add_theme_stylebox_override("panel", _create_navy_frame_style(Vector4(18.0, 6.0, 14.0, 6.0)))
	ribbon_center_row.add_child(_top_vitals_ribbon_panel)

	# V2-08: [DAY·온도·흔적] | [가로 게이지 5종 + 아래 콤팩트 버프 배지] | [AP]
	var ribbon_hbox: HBoxContainer = HBoxContainer.new()
	ribbon_hbox.name = "TopRibbonContent"
	ribbon_hbox.add_theme_constant_override("separation", 6)
	_console_menu_button = _create_button("", _on_console_menu_pressed)
	_responsive_buttons.erase(_console_menu_button)
	_console_menu_button.name = "MenuButton"
	_console_menu_button.custom_minimum_size = Vector2(48.0, 48.0)
	_console_menu_button.size_flags_horizontal = Control.SIZE_FILL
	_console_menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_dock_card_theme(_console_menu_button)
	var gear: UiGlyph = UiGlyph.make(&"gear", 36.0, UiThemeB.COLOR_WOOD_DARK)
	gear.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_console_menu_button.add_child(gear)
	ribbon_hbox.add_child(_console_menu_button)
	_ribbon_vbox = VBoxContainer.new()
	_ribbon_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_ribbon_vbox.add_theme_constant_override("separation", 4)
	_top_vitals_ribbon_panel.add_child(_ribbon_vbox)
	_ribbon_vbox.add_child(ribbon_hbox)
	_ribbon_top_row = ribbon_hbox
	_ribbon_top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ribbon_second_row = HBoxContainer.new() # 세로 화면에서만 수치와 AP가 옮겨 오는 둘째 줄
	_ribbon_second_row.name = "TopRibbonSecondRow"
	_ribbon_second_row.visible = false
	_ribbon_second_row.add_theme_constant_override("separation", 10)
	_ribbon_vbox.add_child(_ribbon_second_row)

	# [ACTIVE EFFECTS 제목 · 스탯 보정 배지] + [효과 칩 최대 2개]
	_ribbon_effects_col = VBoxContainer.new()
	_ribbon_effects_col.name = "RibbonEffectsColumn"
	_ribbon_effects_col.custom_minimum_size = Vector2(136.0, 0.0)
	_ribbon_effects_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_ribbon_effects_col.add_theme_constant_override("separation", 4)
	ribbon_hbox.add_child(_ribbon_effects_col)
	var toggle_row: HBoxContainer = HBoxContainer.new()
	toggle_row.name = "ActiveEffectsToggleRow"
	toggle_row.add_theme_constant_override("separation", 6)
	toggle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_effects_col.add_child(toggle_row)
	_active_effects_toggle_button = _create_button("상태 효과 ▼ (0)", _on_active_effects_toggle_pressed)
	_active_effects_toggle_button.name = "ActiveEffectsToggleButton"
	_active_effects_toggle_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_apply_navy_text_button(_active_effects_toggle_button)
	toggle_row.add_child(_active_effects_toggle_button)
	_ribbon_chip_row = HBoxContainer.new()
	_ribbon_chip_row.name = "RibbonEffectChips"
	_ribbon_chip_row.custom_minimum_size = Vector2(0.0, 28.0)
	_ribbon_chip_row.add_theme_constant_override("separation", 6)
	_ribbon_effects_col.add_child(_ribbon_chip_row)

	# 수치 칸은 고정 폭으로 오른쪽에 붙인다. 왼쪽 상태·효과 문구가 길어져도 칸 위치가 움직이지 않는다.
	_ribbon_effects_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ribbon_effects_col.clip_contents = true
	_active_effects_toggle_button.clip_text = true
	_active_effects_toggle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_effects_toggle_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ribbon_gauge_row = HBoxContainer.new()
	_ribbon_gauge_row.name = "RibbonGaugeRow"
	_ribbon_gauge_row.add_theme_constant_override("separation", 4)
	ribbon_hbox.add_child(_ribbon_gauge_row)
	for spec: Dictionary in RIBBON_VITALS:
		_add_ribbon_cell(spec)

	var ap_box: PanelContainer = PanelContainer.new()
	ap_box.name = "RibbonApBadge"
	ap_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ap_style: StyleBox = _create_menu_slice_style("hud/button_hover", 0.22, 72.0, 72.0, Vector4(12.0, 10.0, 12.0, 10.0))
	ap_box.add_theme_stylebox_override("panel", ap_style if ap_style != null else UiThemeB.create_panel_style(UiThemeB.COLOR_GOLD_SOFT, UiThemeB.COLOR_GOLD_DARK, 2, 8, 10.0, 8.0))
	ribbon_hbox.add_child(ap_box)
	_ribbon_ap_box = ap_box
	_ribbon_ap_label = _create_label("4/4 AP", 14, COLOR_TEXT)
	_ribbon_ap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ap_box.add_child(_ribbon_ap_label)

	_active_effects_tray_panel = PanelContainer.new()
	_active_effects_tray_panel.name = "ActiveEffectsTrayPanel"
	_active_effects_tray_panel.visible = false
	_active_effects_tray_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_active_effects_tray_panel.add_theme_stylebox_override("panel", _create_navy_log_style(0.92))
	_active_effects_container.add_child(_active_effects_tray_panel)

	var tray_hbox: HBoxContainer = HBoxContainer.new()
	tray_hbox.add_theme_constant_override("separation", 6)
	_active_effects_tray_panel.add_child(tray_hbox)

	_active_effects_chips_flow = HFlowContainer.new()
	_active_effects_chips_flow.name = "ActiveEffectsChipsFlow"
	_active_effects_chips_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_effects_chips_flow.add_theme_constant_override("h_separation", 6)
	_active_effects_chips_flow.add_theme_constant_override("v_separation", 4)
	tray_hbox.add_child(_active_effects_chips_flow)

	_active_effects_overflow_button = _create_button("+0 더보기", _on_active_effects_overflow_pressed)
	_active_effects_overflow_button.name = "ActiveEffectsOverflowButton"
	_active_effects_overflow_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_active_effects_overflow_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_active_effects_overflow_button.custom_minimum_size = Vector2(74.0, 26.0)
	_active_effects_overflow_button.visible = false
	UiThemeB.apply_button_theme(_active_effects_overflow_button, &"pill")
	tray_hbox.add_child(_active_effects_overflow_button)


## 아이콘 + 숫자 + 변화량 1칸. 세 부분 모두 고정 폭이라 값이나 이웃 칸이 바뀌어도 움직이지 않는다.
func _add_ribbon_cell(spec: Dictionary) -> void:
	var key: String = str(spec["key"])
	var holder: HBoxContainer = HBoxContainer.new()
	holder.name = "RibbonCell_%s" % key
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_theme_constant_override("separation", 3)
	_ribbon_gauge_row.add_child(holder)
	var icon_name: String = str(spec["icon"])
	var icon_tex: Texture2D = _get_trimmed_icon(icon_name) if icon_name.begins_with("res://") else _get_hud_icon(icon_name)
	var icon: Control = _create_icon_rect(icon_tex, 34.0) if icon_tex != null else _create_label(str(spec["symbol"]), 18, COLOR_NAVY_TEXT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	var labels: Array[Label] = []
	for font_size: int in [20, 12]:
		var label: Label = Label.new()
		label.clip_text = true
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
		label.add_theme_color_override("font_color", COLOR_NAVY_TEXT)
		labels.append(label)
	holder.add_child(labels[0])
	# 변화량은 숫자 바로 아래에 겹쳐 둔다. 옆 칸을 차지하지 않는 만큼 아이콘과 숫자를 키운다.
	labels[0].clip_text = false
	labels[0].add_child(labels[1])
	labels[1].set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	labels[0].size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var bar: Panel = Panel.new() # 숫자 아래의 에너지 바
	bar.name = "RibbonBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(0.30, 0.22, 0.15), Color(0.30, 0.22, 0.15), 0, 4, 0.0, 0.0))
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	labels[0].add_child(bar)
	var fill: Panel = Panel.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(RIBBON_BAR_COLORS[key], RIBBON_BAR_COLORS[key], 0, 3, 0.0, 0.0))
	fill.anchor_bottom = 1.0
	fill.offset_left = 1.0
	fill.offset_top = 1.0
	fill.offset_bottom = -1.0
	bar.add_child(fill)
	holder.draw.connect(_draw_vital_aura.bind(key))
	_ribbon_cells[key] = {
		"holder": holder, "icon": icon, "label": labels[0], "delta": labels[1], "bar": bar, "fill": fill, "blink": null, "danger": 0, "pulse": 0.0,
		"value": 0, "max": 100, "inverse": bool(spec["inverse"]), "show_change": bool(spec["show_change"]),
	}


## 체온은 소수 한 자리로 보여 준다.
func _set_ribbon_body_temp(value: float) -> void:
	var cell: Dictionary = _ribbon_cells["body_temp"]
	cell["value"] = value
	(cell["label"] as Label).text = "%.1f" % value
	_note_ribbon_change("body_temp", roundi(value * 10.0))
	_refresh_ribbon_delta("body_temp")
	_set_ribbon_gauge("body_temp", inverse_lerp(RIBBON_BODY_TEMP_RANGE.x, RIBBON_BODY_TEMP_RANGE.y, value))


func _set_ribbon_gauge(key: String, ratio: float) -> void:
	var fill: Panel = _ribbon_cells[key]["fill"]
	fill.anchor_right = clampf(ratio, 0.0, 1.0)
	fill.visible = ratio > 0.0
	_refresh_vital_alarm(key)


## 0 안전 / 1 주의 / 2 위험. 체력·허기·수분·정신력은 30%와 15%, 감염과 체온은 규칙이 바뀌는 값으로 나눈다.
func get_vital_danger(key: String) -> int:
	return _rate_vital(key, float(_ribbon_cells[key]["value"]), float(_ribbon_cells[key]["max"]))


static func _rate_vital(key: String, value: float, max_value: float) -> int:
	if key == "infection":
		return 2 if value >= GameStateScript.INFECTION_STAGE_SEVERE else (1 if value >= GameStateScript.INFECTION_STAGE_INFECTED else 0)
	if key == "body_temp":
		return 2 if value <= CRITICAL_BODY_TEMP_LOW or value >= CRITICAL_BODY_TEMP_HIGH else (1 if get_body_temp_color(value) != COLOR_OK else 0)
	var ratio: float = value / maxf(1.0, max_value)
	return 2 if ratio <= VITAL_DANGER_RATIO else (1 if ratio <= VITAL_LOW_RATIO else 0)


## 주의부터 숫자와 막대가 적갈색이 되고, 아이콘 뒤에 둥근 빛이 깔리며 아이콘이 천천히 맥동한다. 위험이면 숫자가 더 붉다.
## 움직임을 꺼 두면 색과 빛만 가만히 보인다.
func _refresh_vital_alarm(key: String) -> void:
	var cell: Dictionary = _ribbon_cells[key]
	var danger: int = get_vital_danger(key)
	(cell["label"] as Label).add_theme_color_override("font_color", [COLOR_NAVY_TEXT, VITAL_LOW_COLOR, VITAL_DANGER_COLOR][danger])
	var should_pulse: bool = danger > 0 and _is_player_alive() and is_inside_tree() and _can_play_motion()
	if danger == int(cell["danger"]) and should_pulse == is_vital_blinking(key):
		return
	cell["danger"] = danger
	var bar_color: Color = RIBBON_BAR_COLORS[key] if danger == 0 else VITAL_LOW_COLOR
	(cell["fill"] as Panel).add_theme_stylebox_override("panel", UiThemeB.create_panel_style(bar_color, bar_color, 0, 3, 0.0, 0.0))
	if cell["blink"] != null:
		(cell["blink"] as Tween).kill()
		cell["blink"] = null
	_set_vital_pulse(0.0, key)
	if not should_pulse:
		return
	var tween: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_method(_set_vital_pulse.bind(key), 0.0, 1.0, VITAL_PULSE_SECONDS)
	tween.tween_method(_set_vital_pulse.bind(key), 1.0, 0.0, VITAL_PULSE_SECONDS)
	cell["blink"] = tween


func _set_vital_pulse(value: float, key: String) -> void:
	var cell: Dictionary = _ribbon_cells[key]
	cell["pulse"] = value
	var icon: Control = cell["icon"]
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2.ONE * lerpf(1.0, VITAL_PULSE_SCALE, value)
	(cell["holder"] as Control).queue_redraw()


func _draw_vital_aura(key: String) -> void:
	var cell: Dictionary = _ribbon_cells[key]
	if int(cell["danger"]) == 0:
		return
	if _vital_aura == null:
		var fade: Gradient = Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		fade.colors = PackedColorArray([Color(VITAL_DANGER_COLOR, 0.75), Color(VITAL_DANGER_COLOR, 0.50), Color(VITAL_DANGER_COLOR, 0.0)])
		_vital_aura = GradientTexture2D.new()
		_vital_aura.gradient = fade
		_vital_aura.width = 128
		_vital_aura.height = 128
		_vital_aura.fill = GradientTexture2D.FILL_RADIAL
		_vital_aura.fill_from = Vector2(0.5, 0.5)
		_vital_aura.fill_to = Vector2(1.0, 0.5)
	var icon: Control = cell["icon"]
	var px: Vector2 = Vector2.ONE * icon.size.x * 1.5
	(cell["holder"] as Control).draw_texture_rect(_vital_aura, Rect2(icon.position + icon.size * 0.5 - px * 0.5, px), false, Color(1.0, 1.0, 1.0, lerpf(0.65, 1.0, float(cell["pulse"]))))


func is_vital_blinking(key: String) -> bool:
	return _ribbon_cells[key]["blink"] != null


func get_ribbon_text(key: String) -> String:
	return (_ribbon_cells[key]["label"] as Label).text if _ribbon_cells.has(key) else ""


func _get_vital_name(key: String) -> String:
	return _tr("ui.vital.%s.name" % key, key)


## 감염은 60/30% 비율이 아니라 단계 시작값(30/70)으로 색을 정한다.
static func get_infection_color(value: int) -> Color:
	if value >= GameStateScript.INFECTION_STAGE_SEVERE:
		return COLOR_WARN
	return COLOR_CAUTION if value >= GameStateScript.INFECTION_STAGE_INFECTED else COLOR_OK


## 화면에 보일 미리보기 변화량. stress는 정신력으로 부호를 뒤집고, 구버전 카드의 오염은 감염으로 합친다.
static func _get_display_delta(deltas: Dictionary, key: String) -> float:
	if key == "stress":
		return float(GameStateScript.to_sanity_delta(int(deltas.get("stress", 0))))
	if key == "infection":
		return float(GameStateScript.get_infection_delta(deltas))
	return float(deltas.get(key, 0.0))


func _log_infection_stage_change(value: int) -> void:
	var stage: StringName = GameStateScript.get_infection_stage(value)
	if not _last_infection_stage.is_empty() and stage != _last_infection_stage:
		var text: String = _tr("ui.infection.stage_changed", "감염 단계: %s → %s", [_tr("ui.infection.%s" % _last_infection_stage), _tr("ui.infection.%s" % stage)])
		_append_log("감염", text, get_infection_color(value))
	_last_infection_stage = stage


func _log_food_poisoning_change() -> void:
	var state: int = 1 if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("has_food_poisoning") and bool(_game_state.call("has_food_poisoning")) else 0
	if state == 1 and _food_poisoning_state == 0:
		_append_log("식중독", "식중독에 걸렸습니다. %d일 동안 음식과 잠의 회복이 줄어듭니다" % RestRecovery.FOOD_POISONING_NIGHTS, COLOR_WARN)
	elif state == 0 and _food_poisoning_state == 1:
		_append_log("식중독", "식중독이 나았습니다", COLOR_OK)
	_food_poisoning_state = state


func _set_ribbon_value(key: String, value: int, max_value: int) -> void:
	if not _ribbon_cells.has(key):
		return
	var cell: Dictionary = _ribbon_cells[key]
	cell["value"] = value
	cell["max"] = max_value
	(cell["label"] as Label).text = str(value)
	if bool(cell["show_change"]):
		_note_ribbon_change(key, value)
	_refresh_ribbon_delta(key)
	_set_ribbon_gauge(key, float(value) / float(maxi(1, max_value)))


func _note_ribbon_change(key: String, value: int) -> void:
	var had_previous: bool = _ribbon_last_shown.has(key)
	var delta: int = value - int(_ribbon_last_shown.get(key, value))
	_ribbon_last_shown[key] = value
	if not had_previous:
		_ribbon_change_text.erase(key)
	elif delta != 0:
		var is_worse: bool = (delta > 0) == bool(_ribbon_cells[key]["inverse"])
		var amount: String = "%.1f" % (absf(delta) / 10.0) if key == "body_temp" else str(absi(delta))
		_ribbon_change_text[key] = ["%s%s" % ["▲" if delta > 0 else "▼", amount], COLOR_WARN if is_worse else COLOR_OK]
		if _ribbon_change_tween != null and _ribbon_change_tween.is_valid():
			_ribbon_change_tween.kill()
		if is_inside_tree():
			_ribbon_change_tween = create_tween()
			_ribbon_change_tween.tween_interval(POLLUTION_DELTA_SHOW_SECONDS)
			_ribbon_change_tween.tween_callback(_clear_ribbon_changes)


func _clear_ribbon_changes() -> void:
	_ribbon_change_text.clear()
	for key: String in _ribbon_cells:
		_refresh_ribbon_delta(key)


## 숫자 옆 고정 칸: 적용 전 미리보기(+10)가 있으면 그것을, 없으면 최근 변화량(▲10)을 보인다.
func _refresh_ribbon_delta(key: String) -> void:
	var cell: Dictionary = _ribbon_cells[key]
	var label: Label = cell["delta"] as Label
	var preview: int = int(_get_display_delta(_active_vital_preview, key))
	if preview != 0:
		label.text = _format_signed(preview)
		label.add_theme_color_override("font_color", _navy_ink(COLOR_WARN if (preview > 0) == bool(cell["inverse"]) else COLOR_OK))
	elif _ribbon_change_text.has(key):
		label.text = str(_ribbon_change_text[key][0])
		label.add_theme_color_override("font_color", _navy_ink(_ribbon_change_text[key][1]))
	else:
		label.text = ""


func _is_compact_layout() -> bool:
	return bool(_last_responsive_metrics.get("is_compact", false))


func _get_ribbon_width_scale() -> float:
	var vp_size: Vector2 = _last_responsive_metrics.get("viewport_size", REFERENCE_VIEWPORT_SIZE)
	return clampf(vp_size.x / 1152.0, 0.5, 1.3)


func _get_ribbon_height() -> float:
	return roundf(COMPACT_RIBBON_HEIGHT * _get_ribbon_width_scale()) if _is_compact_layout() else CLEAN_RIBBON_HEIGHT


## 가로 화면은 한 줄, 세로 화면은 [상태·효과] / [수치·AP] 두 줄로 나누고 글자를 키운다.
func _layout_status_ribbon() -> void:
	if not style_b_clean_board_layout or _ribbon_gauge_row == null:
		return
	var is_compact: bool = _is_compact_layout()
	var k: float = _get_ribbon_width_scale() if is_compact else 1.0
	var modal_open: bool = _is_ribbon_reduced()
	var target_row: HBoxContainer = _ribbon_second_row if is_compact else _ribbon_top_row
	for node: Control in [_ribbon_gauge_row, _ribbon_ap_box]:
		var parent: Control = _backpack_rail if node == _ribbon_ap_box and is_backpack_modal_open() and not is_compact else target_row
		if node.get_parent() != parent:
			node.reparent(parent, false)
	_ribbon_top_row.visible = not (is_compact and modal_open)
	_ribbon_second_row.visible = is_compact
	# 상태·효과 칸이 숨는 동안(책 모달)이나 둘째 줄에서는 수치 묶음을 가운데에 둔다
	_ribbon_gauge_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if (is_compact or modal_open) else Control.SIZE_SHRINK_END
	_ribbon_gauge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ribbon_gauge_row.add_theme_constant_override("separation", int(5.0 * k) if is_compact else 2)
	_top_vitals_ribbon_panel.custom_minimum_size.y = (72.0 * k if is_compact else RIBBON_MODAL_HEIGHT) if modal_open else _get_ribbon_height()

	var number_size: int = maxi(12, int(31.0 * k)) if is_compact else 26
	var delta_size: int = maxi(9, int(17.0 * k)) if is_compact else (15 if modal_open else 12)
	var icon_px: float = 40.0 * k if is_compact else 40.0
	var font: Font = _ribbon_ap_label.get_theme_font("font")
	var number_w: float = ceilf(font.get_string_size(RIBBON_NUMBER_SAMPLE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, number_size).x) + 2.0
	var temp_w: float = ceilf(font.get_string_size("36.5!", HORIZONTAL_ALIGNMENT_LEFT, -1.0, number_size).x) + 2.0
	var delta_w: float = ceilf(font.get_string_size(RIBBON_DELTA_SAMPLE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, delta_size).x) + 2.0
	for key: String in _ribbon_cells:
		var cell: Dictionary = _ribbon_cells[key]
		(cell["icon"] as Control).custom_minimum_size = Vector2(icon_px, icon_px)
		(cell["label"] as Label).custom_minimum_size.x = temp_w if key == "body_temp" else number_w
		(cell["label"] as Label).add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, number_size))
		var delta_label: Label = cell["delta"] as Label
		delta_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, delta_size))
		var number_box: float = (cell["label"] as Label).custom_minimum_size.x
		var bar: Control = cell["bar"]
		var bar_h: float = RIBBON_BAR_HEIGHT * k
		bar.offset_right = number_box
		bar.offset_top = -4.0 * k
		bar.offset_bottom = bar.offset_top + bar_h
		(cell["holder"] as Control).custom_minimum_size.y = roundf(48.0 * k)
		if modal_open and not is_compact: # 낮은 띠에서는 숫자 옆에, 지도에서는 숫자 아래에 둔다
			(cell["label"] as Label).custom_minimum_size.x = number_box + delta_w
			delta_label.set_anchors_preset(Control.PRESET_FULL_RECT)
			delta_label.offset_left = number_box + (4.0 if key == "body_temp" else -6.0)
			delta_label.offset_top = 0.0
			delta_label.offset_right = 0.0
			delta_label.offset_bottom = 0.0
		else:
			delta_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			delta_label.offset_left = 0.0
			delta_label.offset_right = maxf(0.0, delta_w - number_box)
			delta_label.offset_top = bar.offset_bottom - 3.0
			delta_label.offset_bottom = delta_label.offset_top + delta_size * 1.4
	var ap_size: int = maxi(12, int(30.0 * k)) if is_compact else 17
	_ribbon_ap_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, ap_size))
	_ribbon_ap_box.visible = _is_any_book_modal_open() # 지도에서는 하단 턴 종료 버튼이 보여 주고, 그 버튼이 가려지는 창에서만 위쪽 띠나 가방 왼쪽 탭 아래에 나온다
	_ribbon_ap_label.custom_minimum_size.x = ceilf(font.get_string_size("10/10 AP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, ap_size).x)
	var status_size: int = maxi(MIN_FONT_SIZE, int(22.0 * k)) if is_compact else 13
	for status_label: Label in [_day_phase_label, _day_label, _top_temp_label, _traces_label]:
		status_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, status_size + (1 if status_label == _day_phase_label else 0)))
	_active_effects_toggle_button.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, status_size))
	_top_unified_status_box.custom_minimum_size.x = roundf(420.0 * k) if is_compact else (290.0 if float((_last_responsive_metrics.get("viewport_size", REFERENCE_VIEWPORT_SIZE) as Vector2).x) >= 1300.0 else 262.0)


func _create_icon_rect(tex: Texture2D, px: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(px, px)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## HUD 시트 아이콘. 조각이 없으면 같은 이름의 기존 아이콘을 쓴다.
func _get_hud_icon(icon_name: String) -> Texture2D:
	var tex: Texture2D = _load_cached_item_texture(HUD_SLICE_DIR + icon_name + ".png")
	if tex != null:
		return tex
	var legacy_names: Dictionary = {"icon_defense": "icon_passive_cover", "icon_shelter": "icon_passive_shelter", "icon_terrain": "icon_search", "icon_noise": "icon_attack"}
	return _load_cached_item_texture("res://art/ui/icons/%s.png" % str(legacy_names.get(icon_name, icon_name)))


## 상단 리본과 기록 줄의 양피지 바탕에서 읽히도록 밝은 상태색만 어둡게 바꾼다.
static func _navy_ink(color: Color) -> Color:
	return color if color.get_luminance() < 0.5 else color.darkened(0.5)


## 양피지 + 나무 틀 (상단 리본 · 하단 독)
func _create_navy_frame_style(content: Vector4) -> StyleBox:
	var style: StyleBox = _create_menu_slice_style("hud/ribbon_navy", 0.28, 90.0, 90.0, content)
	if style != null:
		return style
	var flat: StyleBoxFlat = UiThemeB.create_panel_style(COLOR_NAVY, COLOR_BRASS, 3, 8, content.x, content.y)
	flat.content_margin_right = content.z
	flat.content_margin_bottom = content.w
	return flat


func _create_navy_log_style(alpha: float) -> StyleBoxFlat:
	return UiThemeB.create_panel_style(Color(COLOR_NAVY, alpha), COLOR_BRASS, 2, 7, 10.0, 4.0)


## 양피지 패널 (타일 정보 · 액션 · 이벤트)
func _create_parchment_style(content: Vector4) -> StyleBox:
	var style: StyleBox = _create_menu_slice_style("hud/panel_parchment", 0.34, 90.0, 90.0, content)
	return style if style != null else UiThemeB.create_board_book_frame_style(12.0, 10.0)


func _apply_navy_text_button(button: Button) -> void:
	for state: String in ["normal", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: String in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, UiThemeB.create_panel_style(Color(COLOR_BRASS, 0.25), Color(COLOR_BRASS, 0.0), 0, 5, 0.0, 0.0))
	for color_key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_key, Color(0.45, 0.28, 0.10))


## 일자·온도·흔적 상태창을 상단 바 왼쪽으로 옮겨, 우측 패널이 열려 로그가 숨어도 항상 보이게 한다.
func _compose_top_status_ribbon() -> void:
	if not style_b_clean_board_layout:
		return
	var ribbon_row: Node = _active_effects_toggle_button.get_parent().get_parent().get_parent()
	_top_unified_status_box.reparent(ribbon_row, false)
	ribbon_row.move_child(_top_unified_status_box, 1) # 맨 앞은 톱니바퀴
	_top_unified_status_box.add_theme_stylebox_override("panel", _panel_style_top_transparent)
	_top_ribbon_divider = VSeparator.new()
	ribbon_row.add_child(_top_ribbon_divider)
	ribbon_row.move_child(_top_ribbon_divider, 2)
	var effects_divider: VSeparator = VSeparator.new()
	_ribbon_effects_col.add_sibling(effects_divider)
	_top_unified_status_box.custom_minimum_size = Vector2(290.0, 0.0)
	_top_unified_status_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var status_vbox: VBoxContainer = _top_unified_status_box.get_child(0) as VBoxContainer
	status_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	status_vbox.add_theme_constant_override("separation", 0)
	# 1행 DAY N — 시간대 + 목표 일수 / 2행 외기 온도 + 흔적
	_day_phase_badge_panel.add_theme_stylebox_override("panel", _panel_style_top_transparent)
	_day_phase_badge_panel.reparent(_top_status_row, false)
	_top_status_row.move_child(_day_phase_badge_panel, 0)
	_day_badge_stats_row.reparent(_active_effects_toggle_button.get_parent(), false)
	_day_phase_label.add_theme_color_override("font_color", COLOR_NAVY_TEXT)
	var traces_row: HBoxContainer = HBoxContainer.new()
	traces_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	traces_row.add_theme_constant_override("separation", 5)
	status_vbox.add_child(traces_row)
	_top_snow_icon = _create_icon_rect(_load_cached_item_texture("res://art/ui/icons/icon_debuff_hypothermia.png"), 30.0)
	_top_snow_icon.visible = false
	traces_row.add_child(_top_snow_icon)
	_top_temp_label.reparent(traces_row, false)
	var traces_icon: Texture2D = _get_hud_icon("icon_traces")
	_traces_box = HBoxContainer.new() # 아이콘과 글자 어느 쪽을 눌러도 설명이 열린다
	_traces_box.add_theme_constant_override("separation", 5)
	_traces_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traces_row.add_child(_traces_box)
	if traces_icon != null:
		_traces_box.add_child(_create_icon_rect(traces_icon, 34.0))
	_traces_label.reparent(_traces_box, false)
	_traces_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_traces_label.clip_text = true
	_traces_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _create_preview_overlay(bar: ProgressBar) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.name = "PreviewOverlay"
	rect.anchor_bottom = 1.0
	rect.visible = false
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(rect)
	return rect


func is_active_effects_expanded() -> bool:
	return _active_effects_expanded


func set_active_effects_expanded(expanded: bool) -> void:
	_active_effects_expanded = expanded
	if not expanded:
		_active_effects_show_all = false
	_refresh_active_effects_ui()


func toggle_active_effects() -> bool:
	set_active_effects_expanded(not _active_effects_expanded)
	return _active_effects_expanded


func toggle_active_effects_show_all() -> bool:
	_active_effects_show_all = not _active_effects_show_all
	_refresh_active_effects_ui()
	return _active_effects_show_all


func get_active_effects_snapshot() -> Array[Dictionary]:
	return _last_active_effects.duplicate(true)


func get_active_effects_overflow_count() -> int:
	return _last_active_effects_overflow


func _on_active_effects_toggle_pressed() -> void:
	toggle_active_effects()


func _on_active_effects_overflow_pressed() -> void:
	toggle_active_effects_show_all()


func _collect_active_effects_context() -> Dictionary:
	var ctx: Dictionary = {
		"in_cover": false,
		"near_river": false,
	}
	var grid_obj: Variant = _resolve_active_hex_grid()
	if grid_obj != null:
		var p_coord: Vector2i = _get_current_player_coord()
		if grid_obj.has_method("is_cover_tile"):
			ctx["in_cover"] = bool(grid_obj.call("is_cover_tile", p_coord))
		if grid_obj.has_method("is_near_river"):
			ctx["near_river"] = bool(grid_obj.call("is_near_river", p_coord))
	return ctx


func _resolve_active_effect_icon_path(eff: Dictionary) -> String:
	var eid: String = str(eff.get("id", "")).strip_edges().to_lower()
	var cat: StringName = StringName(str(eff.get("category", "buff")).to_lower())
	if eid.contains("well_rested") or eid.contains("rested"):
		return "res://art/ui/icons/icon_buff_well_rested.png"
	if eid.contains("shelter"):
		return "res://art/ui/icons/icon_passive_shelter.png"
	if eid.contains("cover"):
		return "res://art/ui/icons/icon_passive_cover.png"
	if eid.contains("river"):
		return "res://art/ui/icons/icon_passive_river.png"
	if eid.contains("ironman"):
		return "res://art/ui/icons/icon_passive_ironman.png"
	if eid.contains("bleed"):
		return "res://art/ui/icons/icon_debuff_bleeding.png"
	if eid.begins_with(SanityEffects.EFFECT_ID_PREFIX) and cat == &"debuff":
		return "res://art/ui/icons/icon_debuff_high_stress.png"
	if eid == "crisis_horde":
		return "res://art/enemies/piece_zombie.png"
	if eid.contains("hypothermia") or eid.contains("cold"):
		return "res://art/ui/icons/icon_debuff_hypothermia.png"
	if eid == RestRecovery.FOOD_POISONING_ID:
		return "res://art/ui/icons/icon_debuff_food_poisoning.png"
	if eid.contains("infect"):
		return "res://art/ui/icons/icon_debuff_infection.png"
	if eid.contains("restless"):
		return "res://art/ui/icons/icon_debuff_restless.png"
	if cat == &"passive":
		return "res://art/ui/icons/icon_passive_shelter.png"
	if cat == &"debuff":
		return "res://art/ui/icons/icon_debuff_stat_down.png"
	return "res://art/ui/icons/icon_buff_stat_up.png"


func _resolve_event_art_path(event_id: StringName, title: String, explicit_path: String = "") -> String:
	if not explicit_path.is_empty() and (ResourceLoader.exists(explicit_path) or FileAccess.file_exists(explicit_path)):
		return explicit_path
	var key: String = ("%s %s" % [String(event_id), title]).to_lower()
	if event_id == ForagingSystem.TRACKER_EVENT_ID or key.contains("ambush") or key.contains("raider") or key.contains("매복") or key.contains("기습") or key.contains("습격"):
		return "res://assets/events/event_ambush.png"
	if key.contains("trap") or key.contains("함정") or key.contains("덫") or key.contains("경보"):
		return "res://assets/events/event_trap.png"
	if key.contains("radio") or key.contains("무전") or key.contains("라디오"):
		return "res://assets/events/event_radio.png"
	if key.contains("signal") or key.contains("신호") or key.contains("연기") or key.contains("불빛"):
		return "res://assets/events/event_signal.png"
	return "res://assets/events/event_cache.png"


func _format_active_effect_chip_text(eff: Dictionary) -> String:
	var cat: StringName = StringName(str(eff.get("category", "buff")).to_lower())
	var prefix: String = "▲"
	if cat == &"passive":
		prefix = "◆"
	elif cat == &"debuff":
		prefix = "▼"
	var lbl: String = str(eff.get("label", eff.get("id", "효과")))
	var rem: int = int(eff.get("remaining_turns", -1))
	if rem > 0:
		return "%s %s %dT" % [prefix, lbl, rem]
	return "%s %s" % [prefix, lbl]


## 효과 칩 1개. 설명은 툴팁 대신 클릭 팝오버로 보여 준다.
func _create_effect_chip(eff: Dictionary, cat: StringName, font_size: int, place: String) -> Control:
	var tint: Color = Color(0.82, 1.0, 0.80)
	var ink: Color = Color(0.13, 0.34, 0.20)
	if cat == &"passive":
		tint = Color.WHITE
		ink = UiThemeB.COLOR_INK
	elif cat == &"debuff":
		tint = Color(1.0, 0.80, 0.76)
		ink = Color(0.52, 0.13, 0.10)
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "EffectChip_%s" % str(eff.get("id", ""))
	var chip_style: StyleBoxTexture = _create_menu_slice_style("hud/chip_effect", 0.20, 62.0, 40.0, Vector4(9.0, 3.0, 9.0, 3.0))
	if chip_style != null:
		chip_style.modulate_color = tint
		chip.add_theme_stylebox_override("panel", chip_style)
	else:
		chip.add_theme_stylebox_override("panel", UiThemeB.create_pill_style(UiThemeB.COLOR_CREAM * tint, ink, 8.0, 3.0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var icon_tex: Texture2D = _load_cached_item_texture(_resolve_active_effect_icon_path(eff))
	if icon_tex != null:
		row.add_child(_create_icon_rect(icon_tex, 34.0))
	var label: Label = Label.new()
	label.text = _format_active_effect_chip_text(eff)
	if place == "ribbon": # 옆의 그림이 이미 오르내림을 보여 주므로, 좁은 상단 바에서는 이름에 자리를 준다
		label.text = label.text.substr(2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if place == "ribbon":
		chip.resized.connect(func() -> void: # 넓은 화면에서 이름보다 길게 늘어나지 않는다
			var full_w: float = label.get_theme_font("font").get_string_size(tr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size("font_size")).x + 64.0
			if chip.size.x > full_w + 1.0 and get_ui_scale() < 1.0:
				chip.size_flags_horizontal = Control.SIZE_FILL
				chip.custom_minimum_size.x = full_w
		)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
	label.add_theme_color_override("font_color", ink)
	row.add_child(label)
	var rem: int = int(eff.get("remaining_turns", -1))
	var kind: String = {&"passive": "상시 효과", &"debuff": "해로운 효과"}.get(cat, "이로운 효과")
	_register_popover_target("effect:%s:%s" % [place, str(eff.get("id", ""))], chip, func() -> Dictionary: return {
		"icon": icon_tex,
		"title": str(eff.get("label", eff.get("id", "효과"))),
		"value": "%s · %s" % [kind, "남은 %d턴" % rem if rem > 0 else "조건이 유지되는 동안"],
		"desc": str(eff.get("detail", "")),
	})
	return chip


# ==============================================================================
# 클릭 설명 팝오버 [아이콘 + 명칭 + 수치 + 설명]
# ==============================================================================
## control을 누르면 provider가 돌려준 {"icon", "title", "value", "desc", "items", "note"}를 팝오버로 토글한다. items와 note는 없어도 된다.
func _register_popover_target(key: String, control: Control, provider: Callable) -> void:
	_popover_targets[key] = {"control": control, "provider": provider}
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			control.accept_event()
			toggle_info_popover(key)
	)


func is_info_popover_open() -> bool:
	return _popover_layer != null and is_instance_valid(_popover_layer) and _popover_layer.visible


func close_info_popover() -> void:
	_popover_key = ""
	if _popover_layer != null and is_instance_valid(_popover_layer):
		_popover_layer.visible = false


## 같은 대상을 다시 누르면 닫고, 다른 대상을 누르면 그쪽으로 옮긴다.
func toggle_info_popover(key: String) -> bool:
	var entry: Dictionary = _popover_targets.get(key, {}) as Dictionary
	if (is_info_popover_open() and _popover_key == key) or entry.is_empty() or not is_instance_valid(entry["control"]):
		close_info_popover()
		return false
	_popover_key = key
	if key == "status:traces":
		_finish_first_guide(FirstGuide.TRACES)
	elif key.begins_with("vital:"):
		_finish_first_guide(FirstGuide.ITEMS)
	_popover_layer.move_to_front()
	_popover_layer.visible = true
	_refresh_info_popover()
	return true


## 열려 있는 팝오버의 내용을 다시 채운다 (아이템을 쓴 뒤에는 수치와 남은 개수가 바뀐다).
func _refresh_info_popover() -> void:
	if not is_info_popover_open():
		return
	var entry: Dictionary = _popover_targets[_popover_key] as Dictionary
	var data: Dictionary = (entry["provider"] as Callable).call() as Dictionary
	_popover_icon.texture = data.get("icon", null) as Texture2D
	_popover_icon.visible = _popover_icon.texture != null
	_popover_title_label.text = str(data.get("title", ""))
	_popover_value_label.text = str(data.get("value", ""))
	_popover_value_label.visible = not _popover_value_label.text.is_empty()
	_popover_desc_label.text = str(data.get("desc", ""))
	_popover_desc_label.custom_minimum_size.x = float(data.get("width", 210.0))
	_popover_desc_label.visible = not _popover_desc_label.text.is_empty()
	_fill_popover_sections(data.get("sections", []) as Array, float(data.get("width", 210.0)), int(data.get("split", 0)))
	_fill_popover_items(data.get("items", []) as Array, str(data.get("note", "")), float(data.get("item_rows", POPOVER_ITEM_ROWS)))
	_place_info_popover((entry["control"] as Control).get_global_rect())
	_place_info_popover.call_deferred((entry["control"] as Control).get_global_rect()) # 줄바꿈 높이가 정해진 뒤 한 번 더 맞춘다


## sections: 소제목과 본문 쌍의 목록 [[제목, 본문], ...]
## split이 0보다 크면 앞의 split개를 왼쪽 단, 나머지를 오른쪽 단에 놓는다.
func _fill_popover_sections(sections: Array, width: float, split: int = 0) -> void:
	_clear_container_children(_popover_sections_box)
	_popover_sections_box.visible = not sections.is_empty()
	var boxes: Array[Container] = [_popover_sections_box, _popover_sections_box]
	if split > 0:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		_popover_sections_box.add_child(row)
		width = (width - 24.0) * 0.5
		for i: int in range(2):
			boxes[i] = VBoxContainer.new()
			boxes[i].add_theme_constant_override("separation", _popover_sections_box.get_theme_constant("separation"))
			row.add_child(boxes[i])
	for index: int in range(sections.size()):
		var section: Array = sections[index]
		var box: Container = boxes[0 if index < split else 1]
		for part: int in range(2):
			if str(section[part]).is_empty():
				continue
			var label: Label = _create_kit_label(str(section[part]), MIN_FONT_SIZE, COLOR_CAUTION if part == 0 else COLOR_TEXT)
			label.custom_minimum_size.x = width
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(label)


## 흔적 설명창: 지금 쌓인 양, 흔적이 남는 행동, 쌓였을 때 생기는 일, 줄이는 방법, 그리고 소음과의 차이. 수치는 모두 규칙의 상수에서 읽는다.
func _build_traces_popover() -> Dictionary:
	var foraging: ForagingSystem = _foraging_system as ForagingSystem
	var data: Dictionary = {"icon": _get_hud_icon("icon_traces"), "title": _tr("ui.traces.title", "흔적"), "value": "", "desc": _traces_detail_text}
	if foraging == null or foraging.traces_limit <= 0:
		return data
	var limit: int = foraging.traces_limit
	var forage_traces: int = foraging.get_tile_forage_traces(_get_current_player_coord())
	var forage_line: String = _tr("ui.traces.causes.forage", "", [forage_traces]) if forage_traces > 0 else _tr("ui.traces.causes.no_forage", "", [foraging.get_forage_traces(HexGrid.TERRAIN_RUINS), foraging.get_forage_traces(HexGrid.TERRAIN_CITY)])
	data["value"] = _tr("ui.traces.now", "지금 %d / %d · %s", [foraging.traces, limit, _tr("ui.traces.level.%s" % foraging.get_traces_level())])
	data["desc"] = _tr("ui.traces.effects.limit", "", [limit])
	data["width"] = TRACES_POPOVER_WIDTH
	data["sections"] = [
		[_tr("ui.traces.causes"), forage_line + "\n" + _tr("ui.traces.causes.other", "", [SpecialTiles.SEARCH_TRACES, ForagingSystem.ROAD_TRACES, HuntingSystem.HUNT_TRACES])],
		[_tr("ui.traces.effects"), _tr("ui.traces.effects.follow", "", [HexGrid.TRACES_FOLLOW_MIN, HexGrid.TRACES_FOLLOW_RANGE]) + "\n" + _tr("ui.traces.effects.half", "", [ceili(limit * 0.5)])],
		[_tr("ui.traces.lower"), _tr("ui.traces.lower.desc", "", [ForagingSystem.get_turn_traces_decay(_game_state), MAINTENANCE_TRACES])],
		[_tr("ui.noise.title"), "\n".join([
			_tr("ui.noise.rule"),
			_tr("ui.noise.levels", "", [roundi(foraging.get_noise_enemy_chance(1) * 100.0), roundi(foraging.get_noise_enemy_chance(2) * 100.0)]),
			_tr("ui.noise.wake"),
			_tr("ui.noise.sizes.gun", "", ["pistol", "hunting_rifle", "shotgun"].map(func(id: String) -> int: return int(_game_state.call("get_shot_noise", id)))),
			_tr("ui.noise.sizes.other", "", [SpecialTiles.DEEP_NOISE, SpecialTiles.DEEP_LOUD_NOISE, SpecialTiles.RADIO_NOISE]),
			_tr("ui.noise.sizes.accident", "", [roundi(foraging.get_accident_chance(&"move", _get_player_terrain(), -1, _game_state) * 100.0)]),
		])],
	]
	return data


func _get_player_terrain() -> StringName:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return grid.get_terrain(grid.player_coord) if grid != null else &""


## items: 아이템마다 {"text", "icon", "disabled", "action"}
func _fill_popover_items(items: Array, note: String, max_rows: float = POPOVER_ITEM_ROWS) -> void:
	_clear_container_children(_popover_items_list)
	_popover_items_box.visible = not items.is_empty()
	(_popover_items_box.get_child(0) as Label).text = _tr("ui.popover.use_from_bag", "가방에서 바로 사용")
	_popover_items_note.text = note
	_popover_items_note.visible = not note.is_empty()
	for item: Dictionary in items:
		var button: Button = _create_button(str(item["text"]), _run_action_once.bind(item["action"] as Callable))
		UiThemeB.apply_button_theme(button, &"pill")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = item["icon"] as Texture2D
		button.add_theme_constant_override("icon_max_width", 34)
		button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		button.custom_minimum_size = Vector2(POPOVER_ITEM_WIDTH, POPOVER_ITEM_HEIGHT)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.disabled = bool(item["disabled"])
		button.mouse_filter = Control.MOUSE_FILTER_PASS # 목록을 손가락으로 끌어 넘길 수 있게 한다
		_popover_items_list.add_child(button)
	var shown: float = minf(float(items.size()), max_rows)
	_popover_items_scroll.custom_minimum_size.y = shown * POPOVER_ITEM_HEIGHT + maxf(0.0, ceilf(shown) - 1.0) * 4.0


## 이 수치를 좋게 만드는 가방 속 아이템 목록. 많이 채우는 것부터, 다른 수치를 해치는 것은 뒤에 놓는다.
func get_vital_item_entries(key: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _game_state == null or not is_instance_valid(_game_state) or not _ribbon_cells.has(key):
		return entries
	if key == "body_temp":
		var fires: int = 0 if str(_get_campfire_plan()["source"]).is_empty() else 1
		if fires > 0 and not is_manual_combat_active():
			entries.append({"index": -1, "card": {"id": "campfire"}, "count": fires, "amount": GameStateScript.DEFAULT_CAMPFIRE_TEMP_GAIN, "delta": {}, "is_harmful": false})
		return entries
	for stack: Dictionary in get_stacked_backpack_cards(BACKPACK_FILTER_ALL, false):
		var card: Dictionary = stack["card"] as Dictionary
		if is_manual_combat_active() and ForagingSystem.is_pastime(card):
			continue
		var delta: Dictionary = ForagingSystem.get_adjusted_delta(card, ForagingSystem.get_card_effect(card), _game_state).duplicate()
		if int(delta.get("hp", 0)) > 0 and ForagingSystem.get_item_category(card) == ForagingSystem.ITEM_CATEGORY_MEDICINE:
			delta["hp"] = int(delta["hp"]) + int(_game_state.call("get_relic_effect", "medicine_heal"))
		var amount: float = _get_display_delta(delta, key) * (-1.0 if bool(_ribbon_cells[key]["inverse"]) else 1.0)
		if amount > 0.0:
			var is_harmful: bool = _get_display_delta(delta, "hp") < 0.0 or _get_display_delta(delta, "infection") > 0.0
			entries.append({"index": int(stack["primary_index"]), "card": card, "count": int(stack["count"]), "amount": amount, "delta": delta, "is_harmful": is_harmful})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["amount"]) > float(b["amount"]) if a["is_harmful"] == b["is_harmful"] else not bool(a["is_harmful"])
	)
	return entries


func _is_vital_full(key: String) -> bool:
	if key == "body_temp":
		return float(_game_state.get("body_temp")) >= GameStateScript.CAMPFIRE_MAX_BODY_TEMP
	var cell: Dictionary = _ribbon_cells[key]
	return int(cell["value"]) <= 0 if bool(cell["inverse"]) else int(cell["value"]) >= int(cell["max"])


## 수치 설명창: 이름, 현재값, 설명, 그리고 가방에서 바로 쓸 수 있는 아이템
func _build_vital_popover(key: String) -> Dictionary:
	var cell: Dictionary = _ribbon_cells[key]
	var entries: Array[Dictionary] = get_vital_item_entries(key)
	var note: String = ""
	var is_blocked: bool = true
	if has_pending_map_event():
		note = _tr("ui.warning.event_locked", "이벤트 선택 완료 전까지 행동 잠금")
	elif not _is_player_alive() or _is_player_victory():
		entries.clear()
	elif _is_vital_full(key):
		note = _tr("ui.popover.full", "지금은 더 채울 필요가 없습니다.")
	elif key == "body_temp" and not entries.is_empty() and not bool(_resolve_backpack_foraging().call("can_use_campfire", _game_state)):
		note = _format_survival_block_reason(_resolve_backpack_foraging().call("get_campfire_block_reason", _game_state))
	else:
		is_blocked = false
	var items: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var effect_text: String = _format_effect_deltas(entry["delta"], key) if key != "body_temp" else _tr("ui.popover.campfire", "체온 +%.1f℃ · AP %d", [float(entry["amount"]), int(_get_campfire_plan()["ap_cost"])])
		var count_text: String = " ×%d" % int(entry["count"]) if int(entry["count"]) > 1 else ""
		items.append({
			"text": "%s%s\n%s" % [_get_item_display_name(entry["card"]), count_text, effect_text],
			"icon": _get_item_art_texture(entry["card"]), "disabled": is_blocked, "action": use_item_from_popover.bind(int(entry["index"])),
		})
	var data: Dictionary = {
		"icon": (cell["icon"] as TextureRect).texture if cell["icon"] is TextureRect else null,
		"title": _get_vital_name(key),
		"value": (cell["label"] as Label).text + "℃" if key == "body_temp" else "%d / %d" % [int(cell["value"]), int(cell["max"])],
		"desc": _tr("ui.vital.%s.desc" % key), "items": items, "note": note if not items.is_empty() else "",
	}
	if key == "stress":
		data["width"] = SANITY_POPOVER_WIDTH
		data["item_rows"] = SANITY_POPOVER_ITEM_ROWS
		data["value"] += " · " + _get_sanity_tier_name(SanityEffects.get_tier(int(_game_state.call("get_sanity"))))
		data["sections"] = [_build_sanity_section()]
	return data


## 정신력 설명창에 붙는 단계표 [제목, 본문]. 지금 단계에는 ▶를 붙인다.
func _build_sanity_section() -> Array:
	var now: int = SanityEffects.get_tier_index(int(_game_state.call("get_sanity")))
	var rows: PackedStringArray = PackedStringArray()
	for i: int in range(SanityEffects.TIERS.size()):
		rows.append("%s%s %s: %s" % ["▶ " if i == now else "", SanityEffects.format_range(i), _get_sanity_tier_name(SanityEffects.TIERS[i]), _format_sanity_mods(SanityEffects.TIERS[i])])
	if int(_game_state.get("stress")) >= GameStateScript.HIGH_STRESS_THRESHOLD:
		rows.append(_tr("ui.sanity.sleep", "", [RestRecovery.FACTOR_PCT[&"high_stress"]]))
	return [_tr("ui.sanity.table"), "\n".join(rows)]


func _get_sanity_tier_name(tier: Dictionary) -> String:
	return _tr("ui.sanity.tier.%s" % tier["id"], str(tier["label"]))


func _format_sanity_mods(tier: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for stat_key: String in tier["mods"]:
		parts.append("%s %+d" % [_get_stat_short_name(stat_key), int(tier["mods"][stat_key])])
	return " · ".join(parts) if not parts.is_empty() else _tr("ui.sanity.none")


## 정신력 단계가 바뀌면 활동 기록에 새 단계와 효과를 남긴다.
func _log_sanity_tier_change() -> void:
	var now: int = SanityEffects.get_tier_index(int(_game_state.call("get_sanity")))
	if _last_sanity_tier >= 0 and now != _last_sanity_tier:
		var tier: Dictionary = SanityEffects.TIERS[now]
		_append_log("정신력", _tr("ui.sanity.changed", "", [_get_sanity_tier_name(tier), _format_sanity_mods(tier)]), COLOR_OK if now < _last_sanity_tier else COLOR_WARN)
	_last_sanity_tier = now


## 설명창 목록에서 고른 아이템을 쓴다. card_index가 -1이면 모닥불이다. 창은 열어 둔 채 수치와 목록만 바꾼다.
func use_item_from_popover(card_index: int) -> void:
	if card_index >= 0 and is_manual_combat_active():
		close_info_popover()
		_on_quick_combat_item_pressed(card_index)
		return
	var selected: Dictionary = _game_state.call("get_card_at", _backpack_selected_card_index) as Dictionary if _backpack_selected_card_index >= 0 else {}
	if card_index < 0:
		trigger_use_campfire()
	else:
		trigger_use_card(card_index)
	if not selected.is_empty():
		_reselect_backpack_card(_backpack_selected_card_index, str(selected["id"])) # 앞 카드가 빠지면 번호가 밀린다
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	if _is_player_alive():
		_refresh_info_popover()
	else:
		close_info_popover()


## 대상 바로 아래에 화살표가 대상을 가리키게 놓는다. 아래 공간이 없으면 위로 올리고 화살표를 뒤집는다.
func _place_info_popover(target_rect: Rect2) -> void:
	if not is_info_popover_open():
		return
	var vp_size: Vector2 = _last_responsive_metrics["viewport_size"]
	_popover_panel.size = Vector2.ZERO
	var panel_size: Vector2 = _popover_panel.get_combined_minimum_size()
	var tip_h: float = _popover_pointer.size.y
	var goes_up: bool = target_rect.end.y + tip_h + panel_size.y > vp_size.y - 8.0 and target_rect.position.y > panel_size.y + tip_h
	var x: float = clampf(target_rect.get_center().x - panel_size.x * 0.5, 8.0, maxf(8.0, vp_size.x - panel_size.x - 8.0))
	var overlap: float = 6.0 # 화살표가 본체 테두리를 덮어 한 덩어리로 보이게 한다
	_popover_panel.position = Vector2(x, target_rect.position.y - tip_h + overlap - panel_size.y if goes_up else target_rect.end.y + tip_h - overlap)
	_popover_panel.size = panel_size
	var tip_x: float = clampf(target_rect.get_center().x - _popover_pointer.size.x * 0.5, x + 14.0, x + panel_size.x - 14.0 - _popover_pointer.size.x)
	_popover_pointer.position = Vector2(tip_x, _popover_panel.position.y + panel_size.y - overlap if goes_up else target_rect.end.y)
	if _popover_pointer is TextureRect:
		(_popover_pointer as TextureRect).flip_v = goes_up
	# 위아래 어느 쪽에도 다 들어가지 않는 긴 설명은 대상 왼쪽에 화살표 없이 놓는다
	_popover_pointer.visible = _popover_panel.position.y + panel_size.y <= vp_size.y - 4.0
	if not _popover_pointer.visible:
		_popover_panel.position = Vector2(maxf(8.0, target_rect.position.x - panel_size.x - 4.0), maxf(8.0, vp_size.y - panel_size.y - 8.0))


func _build_info_popover() -> void:
	# 화면 전체를 덮는 투명 층: 바깥을 누르면 닫히고, 그 클릭이 지도까지 전달되지 않는다
	_popover_layer = Control.new()
	_popover_layer.name = "InfoPopoverLayer"
	_popover_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popover_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_popover_layer.visible = false
	_popover_layer.gui_input.connect(_on_popover_layer_input)
	_root_control.add_child(_popover_layer)

	_popover_panel = PanelContainer.new()
	_popover_panel.name = "InfoPopoverPanel"
	_popover_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame: StyleBox = _create_menu_slice_style("hud/popover_body", 0.30, 70.0, 70.0, Vector4(18.0, 15.0, 18.0, 15.0))
	_popover_panel.add_theme_stylebox_override("panel", frame if frame != null else UiThemeB.create_popup_style(COLOR_BRASS))
	_popover_layer.add_child(_popover_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_popover_panel.add_child(row)
	_popover_icon = _create_icon_rect(null, 44.0)
	_popover_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_popover_icon)
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(210.0, 0.0)
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	var labels: Array[Label] = []
	for spec: Array in [[17, UiThemeB.COLOR_INK], [14, COLOR_CAUTION], [14, COLOR_TEXT]]:
		var label: Label = Label.new()
		label.custom_minimum_size = Vector2(210.0, 0.0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(spec[0])))
		label.add_theme_color_override("font_color", spec[1])
		col.add_child(label)
		labels.append(label)
	_popover_title_label = labels[0]
	_popover_value_label = labels[1]
	_popover_desc_label = labels[2]
	_popover_sections_box = VBoxContainer.new()
	_popover_sections_box.name = "PopoverSections"
	_popover_sections_box.add_theme_constant_override("separation", 0)
	col.add_child(_popover_sections_box)
	_popover_items_box = VBoxContainer.new()
	_popover_items_box.name = "PopoverItems"
	_popover_items_box.visible = false
	_popover_items_box.add_theme_constant_override("separation", 4)
	col.add_child(_popover_items_box)
	var items_title: Label = _create_kit_label("", 14, UiThemeB.COLOR_WOOD_DARK)
	items_title.name = "PopoverItemsTitle"
	_popover_items_box.add_child(items_title)
	_popover_items_scroll = _create_scroll()
	_popover_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_popover_items_box.add_child(_popover_items_scroll)
	_popover_items_list = VBoxContainer.new()
	_popover_items_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popover_items_list.add_theme_constant_override("separation", 4)
	_popover_items_scroll.add_child(_popover_items_list)
	_popover_items_note = _create_kit_label("", 13, COLOR_CAUTION)
	_popover_items_note.custom_minimum_size = Vector2(210.0, 0.0)
	_popover_items_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popover_items_box.add_child(_popover_items_note)

	var tip_tex: Texture2D = _get_menu_slice_texture("hud/popover_pointer", 0.30)
	if tip_tex != null:
		_popover_pointer = _create_icon_rect(tip_tex, 0.0)
		_popover_pointer.size = tip_tex.get_size()
	else:
		_popover_pointer = Control.new()
		_popover_pointer.size = Vector2(26.0, 18.0)
		_popover_pointer.draw.connect(func() -> void:
			var goes_up: bool = _popover_pointer.position.y > _popover_panel.position.y
			var base_y: float = 0.0 if goes_up else 18.0
			_popover_pointer.draw_colored_polygon(PackedVector2Array([Vector2(0.0, base_y), Vector2(13.0, 18.0 - base_y), Vector2(26.0, base_y)]), COLOR_BRASS)
		)
		_popover_pointer.item_rect_changed.connect(_popover_pointer.queue_redraw)
	_popover_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popover_layer.add_child(_popover_pointer)


func _on_popover_layer_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	_popover_layer.accept_event()
	var current: String = _popover_key
	var at: Vector2 = _popover_layer.get_global_transform() * (event as InputEventMouseButton).position
	close_info_popover()
	for key: String in _popover_targets:
		var control: Variant = _popover_targets[key]["control"]
		if key != current and is_instance_valid(control) and (control as Control).is_visible_in_tree() and (control as Control).get_global_rect().has_point(at):
			toggle_info_popover(key)
			return


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if is_first_guide_visible() and _first_guide_panel.modulate.a >= 1.0: # 막 나타나는 중에 누른 것은 안내를 보고 누른 것이 아니다
			close_first_guide() # 누른 곳의 동작은 그대로 이어진다
	if is_motion_locked() and event is InputEventKey and event.is_pressed():
		skip_motion()
		get_viewport().set_input_as_handled()
		return
	if is_combat_guide_open() and event.is_action_pressed(&"ui_cancel"):
		close_combat_guide()
		get_viewport().set_input_as_handled()
		return
	if is_info_popover_open() and event.is_action_pressed(&"ui_cancel"):
		close_info_popover()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


## 상단 리본·로그 바의 상태 표시와 타일 정보 아이콘에 클릭 설명을 단다.
func _register_status_popovers() -> void:
	if not style_b_clean_board_layout:
		return
	_register_popover_target("status:day", _day_phase_badge_panel, _build_day_popover)
	_register_popover_target("status:temp", _top_temp_label, func() -> Dictionary: return {
		"icon": _load_cached_item_texture("res://art/ui/icons/icon_debuff_hypothermia.png"), "title": "외기", "value": _top_temp_label.text,
		"desc": "외기는 날마다 내려갑니다. 밤마다 외기에 따라 체온이 오르내리며, 따뜻한 옷·모닥불·거점·동굴이 추위를 막아 줍니다.",
	})
	_register_popover_target("status:traces", _traces_box, _build_traces_popover)
	_register_popover_target("status:threat", _threat_box, func() -> Dictionary:
		var fc: Dictionary = get_current_threat_forecast()
		return {"icon": _get_hud_icon("icon_defense"), "title": "위협: %s" % str(fc["tier_label"]), "value": _tr("ui.threat.day_enemy", "%d일차 · 적 %s", [int(fc["day"]), str(fc["threat_label"])]), "desc": str(fc["forecast"])}
	)
	for key: String in _ribbon_cells:
		_register_popover_target("vital:%s" % key, _ribbon_cells[key]["holder"] as Control, _build_vital_popover.bind(key))
	_register_popover_target("tile:terrain", _tile_terrain_icon, _get_terrain_popover)
	_register_popover_target("tile:facility", _tile_poi_row.get_child(0) as Control, func() -> Dictionary: return {
		"icon": (_tile_poi_row.get_child(0) as TextureRect).texture, "title": str(_focused_site.get("title", "시설")), "value": _tile_poi_label.text,
		"desc": _tile_site_label.text, "width": SITE_POPOVER_WIDTH,
	})
	_register_popover_target("tile:threat", _tile_threat_row.get_child(0) as Control, func() -> Dictionary: return {
		"icon": _get_hud_icon("icon_defense"), "title": "위협 · 이벤트",
		"value": "\n".join(PackedStringArray([_tile_entity_label.text, _tile_event_label.text]).duplicate()).strip_edges(),
		"desc": "적과 같은 칸에 있게 되면 전투가 시작됩니다. 이벤트는 그 칸에 들어가면 발생합니다.",
	})


func _get_terrain_popover() -> Dictionary:
	var s: Dictionary = _focused_tile_summary
	if not bool(s.get("valid", false)) or StringName(s.get("visibility_name", &"")) == &"unexplored":
		return {"icon": _get_hud_icon("icon_terrain"), "title": "미탐사 지형", "value": "", "desc": "시야에 들어오면 지형 정보가 표시됩니다."}
	var cost: int = int(s.get("terrain_move_cost", -1))
	var notes: PackedStringArray = PackedStringArray()
	if not str(s.get("terrain_note", "")).is_empty():
		notes.append(str(s["terrain_note"]))
	if bool(s.get("provides_cover", false)):
		notes.append("은엄폐: 적의 시야에서 벗어납니다.")
	if bool(s.get("near_river", false)):
		notes.append("강 인접: 채수할 수 있습니다.")
	if _tile_road_label.visible:
		notes.append(_tile_road_label.text)
	return {
		"icon": _get_hud_icon("icon_terrain"), "title": str(s.get("terrain_label", "지형")),
		"value": "%s · 위험도 %s" % ["이동 %dAP" % cost if cost >= 0 else "통행 불가", str(s.get("risk_label", "-"))],
		"desc": "\n".join(notes) if not notes.is_empty() else "특별한 지형 효과가 없습니다.",
	}


## 능력치 배지가 옆에 붙으면 칸이 좁아 짧은 이름만 쓴다.
func _refresh_effects_title() -> void:
	if _day_badge_stats_row != null and _day_badge_stats_row.visible:
		_active_effects_toggle_button.text = _tr("ui.top.effects_short", "효과")
		return
	_active_effects_toggle_button.text = "%s %s (%d)" % [_tr("ui.top.effects", "상태 효과"), "▲" if _active_effects_expanded else "▼", _last_active_effects.size()]


func _refresh_active_effects_ui() -> void:
	if not _ui_built or _active_effects_toggle_button == null:
		return
	var effects: Array[Dictionary] = []
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_active_effects"):
		var raw_v: Variant = _game_state.call("get_active_effects", _collect_active_effects_context())
		if raw_v is Array:
			for item: Variant in (raw_v as Array):
				if item is Dictionary:
					effects.append((item as Dictionary).duplicate(true))
	_last_active_effects = effects

	var total_count: int = effects.size()
	_refresh_effects_title()
	if _active_effects_tray_panel != null:
		_active_effects_tray_panel.visible = _active_effects_expanded
	_update_board_side_panels_visibility()

	if _active_effects_chips_flow == null:
		return
	_clear_container_children(_active_effects_chips_flow)

	var is_compact: bool = bool(_last_responsive_metrics.get("is_compact", false))
	var max_visible: int = MOBILE_MAX_VISIBLE_EFFECTS if is_compact else DESKTOP_MAX_VISIBLE_EFFECTS
	var show_limit: int = total_count if _active_effects_show_all else mini(total_count, max_visible)
	_last_active_effects_overflow = maxi(0, total_count - show_limit)

	if total_count == 0:
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "활성 효과 없음"
		empty_lbl.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(_last_responsive_metrics.get("min_font_size", MIN_FONT_SIZE))))
		empty_lbl.add_theme_color_override("font_color", _navy_ink(COLOR_MUTED))
		_active_effects_chips_flow.add_child(empty_lbl)
	else:
		var chip_font: int = maxi(MIN_FONT_SIZE, int(_last_responsive_metrics.get("min_font_size", MIN_FONT_SIZE)))
		for i: int in range(show_limit):
			var eff: Dictionary = effects[i]
			var cat: StringName = StringName(str(eff.get("category", "buff")).to_lower())
			_active_effects_chips_flow.add_child(_create_effect_chip(eff, cat, chip_font, "tray"))

	# 리본 안 요약 칩: 앞의 2개만 보여 주고 나머지는 트레이에서 본다
	_clear_container_children(_ribbon_chip_row)
	for i: int in range(mini(total_count, RIBBON_INLINE_CHIPS)):
		var inline_eff: Dictionary = effects[i]
		var inline_chip: Control = _create_effect_chip(inline_eff, StringName(str(inline_eff.get("category", "buff")).to_lower()), 20 if is_compact else 12, "ribbon")
		inline_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ribbon_chip_row.add_child(inline_chip)

	if _active_effects_overflow_button != null:
		if _last_active_effects_overflow > 0:
			_active_effects_overflow_button.text = "+%d 더보기" % _last_active_effects_overflow
			_active_effects_overflow_button.visible = true
		elif _active_effects_show_all and total_count > max_visible:
			_active_effects_overflow_button.text = "접기"
			_active_effects_overflow_button.visible = true
		else:
			_active_effects_overflow_button.visible = false


func _build_left_status_panel() -> void:
	# v0.3.4 좌상단 3단 컨텍스트 타일 인스펙터 (지형 헤더 / 시설(POI) / 적·유닛·이벤트 + [이동]/[내 위치])
	_left_panel = PanelContainer.new()
	_left_panel.name = "TileInspectorPanel"
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_top = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_bottom = 0.0
	_left_panel.offset_left = PANEL_MARGIN
	_left_panel.offset_top = PANEL_MARGIN * 2.0 + 46.0
	_left_panel.offset_right = PANEL_MARGIN + LEFT_PANEL_WIDTH
	_left_panel.custom_minimum_size = Vector2(LEFT_PANEL_WIDTH, 0.0)
	_left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_style_tile_info = _create_parchment_style(Vector4(20.0, 13.0, 20.0, 17.0)) if style_b_clean_board_layout else UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_GOLD, 1, 8, 6.0, 6.0)
	_left_panel.add_theme_stylebox_override("panel", _panel_style_tile_info)
	_root_control.add_child(_left_panel)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	_left_panel.add_child(content)
	_left_content_vbox = content
	_build_action_info_box(content)

	_tile_info_box = PanelContainer.new()
	_tile_info_box.name = "TilePreviewPanel"
	_tile_info_box.add_theme_stylebox_override("panel", _create_inset_style())
	content.add_child(_tile_info_box)

	var tile_vbox: VBoxContainer = VBoxContainer.new()
	tile_vbox.add_theme_constant_override("separation", 6)
	_tile_info_box.add_child(tile_vbox)
	var caption: Label = Label.new()
	_bind_tr(caption, "ui.tile_info.title", "선택한 타일")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", _get_menu_title_font())
	caption.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	caption.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	tile_vbox.add_child(caption)

	# 1단: [지형 아이콘] 제목 · 이동/채집 요약 · 도로
	var terrain_row: HBoxContainer = _add_tile_section(tile_vbox, "icon_terrain")
	_tile_terrain_icon = terrain_row.get_child(0) as Control
	var terrain_col: Node = terrain_row.get_child(1)
	_tile_title_label = _create_label("타일: -", 12, COLOR_MUTED)
	_tile_title_label.clip_text = true
	_tile_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	terrain_col.add_child(_tile_title_label)
	_tile_status_label = _create_label("이동/조사 정보 대기", 11, COLOR_MUTED)
	_tile_road_label = _create_label("", 11, COLOR_TEXT)

	# 2단: [시설 아이콘] 주택·텐트·초소가 있을 때만 / 3단: [위협 아이콘] 적·이벤트가 있을 때만
	_tile_poi_separator = _add_tile_section_separator(tile_vbox)
	_tile_poi_row = _add_tile_section(tile_vbox, "icon_shelter")
	_tile_poi_label = _create_label("", 11, COLOR_OK)
	# 시설 설명은 아이콘 아래까지 창 전체 폭을 쓴다. 그래도 하단 버튼에 닿을 만큼 길면 이 부분만 밀어서 읽는다
	_tile_site_scroll = _create_scroll()
	_tile_site_scroll.name = "TileSiteScroll"
	_tile_site_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tile_vbox.add_child(_tile_site_scroll)
	_tile_site_label = _create_label("", 11, COLOR_TEXT)
	_tile_site_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_site_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_site_label.add_theme_constant_override("line_spacing", 0)
	_tile_site_scroll.add_child(_tile_site_label)
	_left_panel.minimum_size_changed.connect(_fit_tile_site_scroll, CONNECT_DEFERRED)
	_tile_entity_separator = _add_tile_section_separator(tile_vbox)
	_tile_threat_row = _add_tile_section(tile_vbox, "icon_defense")
	_tile_entity_label = _create_label("", 11, COLOR_WARN)
	_tile_event_label = _create_label("", 11, COLOR_CAUTION)
	for spec: Array in [[terrain_col, _tile_status_label], [terrain_col, _tile_road_label], [_tile_poi_row.get_child(1), _tile_poi_label], [_tile_threat_row.get_child(1), _tile_entity_label], [_tile_threat_row.get_child(1), _tile_event_label]]:
		var section_label: Label = spec[1]
		section_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		section_label.visible = section_label == _tile_status_label
		(spec[0] as Node).add_child(section_label)

	_tile_enemy_icon_row = HBoxContainer.new()
	_tile_enemy_icon_row.name = "TileEnemyIconRow"
	_tile_enemy_icon_row.add_theme_constant_override("separation", 6)
	_tile_enemy_icon_row.visible = false
	_tile_threat_row.get_child(1).add_child(_tile_enemy_icon_row)
	_tile_threat_row.get_child(1).move_child(_tile_enemy_icon_row, 0)

	# POI / 적 504x710 카드 프리뷰 슬롯 (해당 타일에 POI 또는 적이 존재할 때만 노출)
	_tile_card_preview_row = HBoxContainer.new()
	_tile_card_preview_row.name = "TileCardPreviewRow"
	_tile_card_preview_row.add_theme_constant_override("separation", 6)
	_tile_card_preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tile_card_preview_row.visible = false
	tile_vbox.add_child(_tile_card_preview_row)

	var actions_margin: MarginContainer = MarginContainer.new()
	actions_margin.add_theme_constant_override("margin_top", 6)
	tile_vbox.add_child(actions_margin)
	var tile_actions_row: HFlowContainer = HFlowContainer.new()
	tile_actions_row.add_theme_constant_override("h_separation", 10)
	tile_actions_row.add_theme_constant_override("v_separation", 8)
	actions_margin.add_child(tile_actions_row)

	_tile_move_button = _create_button("이동", _on_tile_move_pressed)
	_tile_move_button.disabled = true
	_center_player_button = _create_button("내 위치", _on_center_player_pressed)
	_center_player_button.disabled = true
	tile_actions_row.add_child(_tile_move_button)
	tile_actions_row.add_child(_center_player_button)


## 세로 화면은 정보창이 넓은 대신 지도 위쪽을 덮으므로 한 줄로 이어 높이를 줄인다.
func _get_tile_line_break() -> String:
	return " · " if bool(_last_responsive_metrics.get("is_compact", false)) else "\n"


## [누르면 설명이 뜨는 아이콘] + [글 칸] 한 줄
func _add_tile_section(parent: Control, icon_name: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var icon: TextureRect = _create_icon_rect(_get_hud_icon(icon_name), 46.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	return row


func _add_tile_section_separator(parent: Control) -> HSeparator:
	var line: HSeparator = HSeparator.new()
	line.visible = false
	parent.add_child(line)
	return line


## 고른 칸의 시설 그림. 지도와 같은 그림에서 둘레의 빈 곳만 잘라 작은 칸에서도 크게 보이게 한다. 그림이 없으면 거점 아이콘을 쓴다.
func _get_site_icon(coord: Vector2i) -> Texture2D:
	var path: String = HexMapView.get_site_art_path(_resolve_active_hex_grid() as HexGrid, coord, _game_state)
	if not _site_icon_cache.has(path):
		var source: Texture2D = _load_cached_item_texture(path)
		var icon: AtlasTexture = null
		if source != null:
			icon = AtlasTexture.new()
			icon.atlas = source
			icon.region = Rect2(source.get_image().get_used_rect())
		_site_icon_cache[path] = icon
	return _site_icon_cache[path] if _site_icon_cache[path] != null else _get_hud_icon("icon_shelter")


## 내용이 있는 구획에만 구분선을 보여 준다.
func _sync_tile_section_separators() -> void:
	_tile_poi_separator.visible = _tile_poi_label.visible
	_tile_poi_row.visible = _tile_poi_label.visible
	_tile_site_scroll.visible = _tile_poi_label.visible and not _tile_site_label.text.is_empty()
	_fit_tile_site_scroll.call_deferred()
	_tile_threat_row.visible = _tile_entity_label.visible or _tile_event_label.visible
	_tile_entity_separator.visible = _tile_threat_row.visible


## 시설 설명 칸의 높이를 글에 맞추되, 정보창이 하단 버튼을 덮지 않는 데까지만 늘린다.
func _fit_tile_site_scroll() -> void:
	if not _tile_site_scroll.visible:
		return
	var others: float = _left_panel.get_combined_minimum_size().y - _tile_site_scroll.custom_minimum_size.y
	var room: float = _bottom_action_panel.position.y - _left_panel.position.y - others - 4.0
	var height: float = _tile_site_label.get_combined_minimum_size().y
	if height > room: # 넘치면 스크롤한다. 마지막 줄이 반만 보이지 않게 줄 단위로 끊는다
		height = maxf(floorf(room / _tile_site_label.get_line_height()) * _tile_site_label.get_line_height(), TILE_SITE_MIN_HEIGHT)
	if not is_equal_approx(_tile_site_scroll.custom_minimum_size.y, height):
		_tile_site_scroll.custom_minimum_size.y = height


func _build_right_control_panel() -> void:
	# v0.3.6: 알림 로그창이 상단 바 내부에서 인플레이스 세로 확장되므로 별도 로그 창(_right_panel)은 항상 숨김 유지한다.
	# (반응형 레이아웃 호환 앵커 및 이벤트 강제 모달 구성만 유지)
	_right_panel = PanelContainer.new()
	_right_panel.name = "LogNoticePanel"
	_right_panel.anchor_left = 0.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_bottom = 0.0
	_right_panel.offset_left = PANEL_MARGIN * 2.0 + LEFT_PANEL_WIDTH
	_right_panel.offset_top = PANEL_MARGIN * 2.0 + 116.0
	_right_panel.offset_right = -PANEL_MARGIN
	_right_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_right_panel.custom_minimum_size = Vector2(RIGHT_PANEL_WIDTH, 0.0)
	_right_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_panel.visible = false
	_right_panel.add_theme_stylebox_override("panel", _panel_style_log_expanded)
	_root_control.add_child(_right_panel)

	# V2-07 맵 이벤트 선택지: 화면 가운데 큰 창에 표시하고, 전체 화면 레이어로 입력을 막아
	# 선택 전까지 이동·채집·전투·카드·턴 종료를 잠근다 (강제 선택이므로 X 버튼 없음).
	_event_modal_layer = ColorRect.new()
	_event_modal_layer.name = "EventModalLayer"
	_event_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_event_modal_layer.color = Color(UiThemeB.COLOR_SCRIM, 0.24)
	_event_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_event_modal_layer.visible = false
	_root_control.add_child(_event_modal_layer)

	_event_choice_box = PanelContainer.new()
	_event_choice_box.name = "EventModalPanel"
	_event_choice_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_event_choice_box.visible = false
	_event_choice_box.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(20.0, 15.0, 20.0, 16.0)))
	var event_center: CenterContainer = CenterContainer.new()
	event_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	event_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_modal_layer.add_child(event_center)
	event_center.add_child(_event_choice_box)

	_event_body = BoxContainer.new()
	_event_body.add_theme_constant_override("separation", 18)
	_event_choice_box.add_child(_event_body)
	var event_left: VBoxContainer = VBoxContainer.new()
	event_left.add_theme_constant_override("separation", 8)
	_event_body.add_child(event_left)
	_event_art_frame = _create_event_art_frame(event_left)
	_event_art_rect = _event_art_frame.get_child(0) as TextureRect

	var event_vbox: VBoxContainer = VBoxContainer.new()
	event_vbox.add_theme_constant_override("separation", 8)
	event_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_body.add_child(event_vbox)
	_event_text_column = event_vbox

	_event_title_label = _create_label("[이벤트] 선택 대기", 15, UiThemeB.COLOR_GOLD_DARK)
	_event_title_label.clip_text = true
	_event_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	event_left.add_child(_event_title_label)
	event_left.add_child(HSeparator.new())
	_event_hint_row = HBoxContainer.new()
	_event_hint_row.add_theme_constant_override("separation", 8)
	event_left.add_child(_event_hint_row)
	_event_hint_icon = _create_icon_rect(_load_cached_item_texture("res://art/ui/icons/icon_search.png"), KIT_ICON_SIZE)
	_event_hint_row.add_child(_event_hint_icon)
	_event_hint_label = _create_kit_label("", MIN_FONT_SIZE, COLOR_OK)
	_event_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_event_hint_row.add_child(_event_hint_label)
	_event_desc_label = _create_label("", 12, COLOR_TEXT)
	_event_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for label: Label in [_event_desc_label, _event_hint_label]: # 번역한 글을 어절에 맞춰 나눠 넣는다 (_wrap_event_text)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	event_left.add_child(_event_desc_label)

	# 오른쪽: 위쪽 빈자리에 귀띔, 맨 아래에 선택지 버튼
	_event_trap_label = _create_kit_label("", MIN_FONT_SIZE, COLOR_MUTED)
	_event_trap_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_trap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_trap_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_event_trap_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_vbox.add_child(_event_trap_label)
	_event_choice_list = VBoxContainer.new()
	_event_choice_list.add_theme_constant_override("separation", 10)
	event_vbox.add_child(_event_choice_list)


## 이벤트 그림 액자. 판정 주사위가 이 위에서 구른다.
func _create_event_art_frame(parent: Control) -> PanelContainer:
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_WOOD_FRAME, 2, 8, 3.0, 3.0))
	parent.add_child(frame)
	var art: TextureRect = TextureRect.new()
	art.name = "EventArtRect"
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(art)
	return frame


## 선택지 1개. 윗줄은 제목과 오른쪽 비용, 아랫줄은 나올 수 있는 결과와 확률이다. 칸 어디를 눌러도 고르게 된다.
## 글과 아이콘은 버튼 위에 겹쳐 놓은 칸이라, 길어서 줄이 바뀌면 버튼도 함께 높아진다.
func _add_event_choice(choice: StringName, meta: Dictionary) -> void:
	var stack: PanelContainer = PanelContainer.new()
	stack.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_event_choice_list.add_child(stack)
	var button: Button = Button.new()
	button.custom_minimum_size.y = EVENT_CHOICE_MIN_HEIGHT
	UiThemeB.apply_button_theme(button, &"secondary")
	for spec: Array in [["normal", UiThemeB.COLOR_CREAM, UiThemeB.COLOR_WOOD_FRAME, 2], ["hover", UiThemeB.COLOR_GOLD_SOFT, UiThemeB.COLOR_GOLD_DARK, 2], ["pressed", UiThemeB.COLOR_GOLD_SOFT.darkened(0.08), UiThemeB.COLOR_WOOD_DARK, 2], ["disabled", Color(UiThemeB.COLOR_CREAM, 0.25), Color(UiThemeB.COLOR_WOOD_LIGHT, 0.35), 1]]:
		var style: StyleBoxFlat = UiThemeB.create_panel_style(spec[1], spec[2], spec[3], 8, 0.0, 0.0)
		if spec[0] in ["normal", "hover"]: # 아래쪽 그림자로 누를 수 있는 판처럼 보이게 한다
			style.shadow_color = Color(UiThemeB.COLOR_WOOD_DARK, 0.35)
			style.shadow_size = 2
			style.shadow_offset = Vector2(0.0, 2.0)
		button.add_theme_stylebox_override(spec[0], style)
	button.pressed.connect(_on_event_choice_pressed.bind(choice))
	stack.add_child(button)
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 2)
	stack.add_child(pad)
	if bool(meta.get("disabled", false)): # 고를 수 없으면 제목, 비용, 결과가 모두 연해진다
		pad.modulate.a = EVENT_DISABLED_ALPHA
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	pad.add_child(column)
	var flow: HFlowContainer = _create_event_flow(14)
	flow.alignment = FlowContainer.ALIGNMENT_END # 비용이 많아 넘친 조각도 오른쪽에 모은다
	column.add_child(flow)
	var is_disabled: bool = bool(meta.get("disabled", false))
	var name_label: Label = _create_kit_label(str(meta.get("label", choice)), 21, COLOR_MUTED if is_disabled else COLOR_TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_child(name_label)
	_add_event_costs(flow, meta)
	if flow.get_child_count() == 1:
		flow.add_child(_create_kit_label("비용 없음", MIN_FONT_SIZE, COLOR_MUTED))

	var detail: VBoxContainer = VBoxContainer.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_theme_constant_override("separation", 0)
	column.add_child(detail)
	_event_choice_views[choice] = {"root": stack, "button": button, "costs": flow, "detail": detail}
	for text: String in _get_event_condition_texts(meta):
		_add_event_result_row(detail, {"text": text, "color": COLOR_WARN if is_disabled else COLOR_MUTED})
	for row: Dictionary in _get_event_results(_pending_map_event, choice):
		_add_event_result_row(detail, row, choice)


## 제목 오른쪽: 고르면 언제나 나가는 것만 적는다. 언제나 얻는 것은 아래 결과 줄에 있다.
func _add_event_costs(flow: Control, meta: Dictionary) -> void:
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	for key: String in EventChoices.EFFECT_KEYS:
		var amount: int = _get_event_amount(key, effect)
		if amount == 0 or not EventChoices.is_loss(key, amount):
			continue
		_add_event_chip(flow, _get_event_effect_icon(key), _format_event_amount(key, amount), COLOR_WARN, 20)
	for cost: Dictionary in meta.get("item_costs", []) as Array:
		_add_event_item_chip(flow, cost)


## 이 선택지의 수치 하나. 감염은 몸 상태에 따라 실제로 오르는 양이 달라 그 값을 쓴다.
func _get_event_amount(key: String, effect: Dictionary) -> int:
	var amount: int = int(effect.get(key, 0)) if key != "noise" else EventChoices.get_noise_level(effect)
	return int(_game_state.call("get_infection_gain", amount)) if key == "infection" and _game_state != null else amount


## 흔적은 이름과 쌓이는 양을, 소음은 쌓이지 않으므로 단계를 적는다.
func _format_event_amount(key: String, amount: int) -> String:
	if key == "noise":
		return "소음 %d단계" % amount
	var text: String = _format_signed(EventChoices.get_shown_amount(key, amount))
	return "%s%s" % [EventChoices.EFFECT_LABELS[key], text] if key == "traces" else text


## 나올 수 있는 결과 [{"name", "text", "deltas": [[이름, 값]], "pct", "color", "is_rolled"}]. pct의 합은 언제나 100이다.
## 실제 규칙에 있는 결과만 적는다. 함정은 확률을 숨기고 위쪽 귀띔으로만 알린다.
func _get_event_results(event_offer: Dictionary, choice: StringName) -> Array[Dictionary]:
	var meta: Dictionary = (event_offer.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	if bool(meta.get("is_notice", false)): # 알리기만 하는 창에는 갈리는 결과가 없다
		return []
	var effect: Dictionary = meta.get("effect", {}) as Dictionary
	var gains: Array = []
	for key: String in EventChoices.EFFECT_KEYS:
		var amount: int = _get_event_amount(key, effect)
		if amount != 0 and not EventChoices.is_loss(key, amount):
			gains.append([key, amount])
	var gain: String = _format_event_gain(meta)
	var rows: Array[Dictionary] = []
	var pct: int = _get_event_success_pct(event_offer, choice)
	if pct < 0: # 판정이 없으면 언제나 얻는다. 다만 적이 다가올 수 있는 선택지는 둘로 나눈다
		var texts: Array = [gain] if not gain.is_empty() else []
		texts.append_array((meta.get("notes", []) as Array).map(func(note: String) -> String: return tr(note)))
		var is_empty: bool = texts.is_empty() and gains.is_empty()
		if is_empty:
			texts.append(tr("당장 얻는 것 없음"))
		var approach: int = _get_event_enemy_pct(meta)
		if approach < 100:
			rows.append({"name": _tr("ui.event.on_result", "결과") if is_empty else _tr("ui.event.on_success", "성공"), "text": ", ".join(texts), "deltas": gains, "pct": 100 - approach, "color": COLOR_MUTED if is_empty else COLOR_OK})
		if approach > 0:
			rows.append({"name": _tr("ui.event.on_approach", "적 접근"), "text": ", ".join(texts), "deltas": gains, "pct": approach, "color": COLOR_WARN})
		return rows
	if gain.is_empty() and gains.is_empty():
		gain = tr("추가 피해 없음")
	var great_pct: int = _get_event_great_pct(event_offer, choice)
	if great_pct > 0:
		rows.append({"name": _tr("ui.event.on_great", "대성공"), "text": _format_event_gain(meta, true), "deltas": gains, "pct": great_pct, "color": COLOR_OK, "is_rolled": true})
	if pct > great_pct or pct == 0: # 6으로만 성공할 수 있으면 보통 성공은 나오지 않는다
		rows.append({"name": _tr("ui.event.on_success", "성공"), "text": gain, "deltas": gains, "pct": pct - great_pct, "color": COLOR_OK if pct > 0 else COLOR_MUTED, "is_rolled": true})
	if pct < 100:
		var fail: Dictionary = meta.get("fail", {}) as Dictionary
		var deltas: Array = []
		for key: String in EventChoices.EFFECT_KEYS: # 비용은 다시 적지 않는다. 언제나 얻는 것은 손해와 합친 값이다
			var amount: int = _get_event_amount(key, fail)
			if key == "noise" and amount <= _get_event_amount(key, effect): # 고를 때 난 소리보다 커질 때만 적는다
				continue
			for sure: Array in gains:
				amount += int(sure[1]) if sure[0] == key else 0
			if amount != 0:
				deltas.append([key, amount])
		rows.append({"name": _tr("ui.event.on_fail", "실패"), "text": _join_translated(fail.get("texts", []) as Array), "deltas": deltas, "pct": 100 - pct, "color": COLOR_WARN, "is_rolled": true})
	return rows


## 판정이 없는 선택지를 골랐을 때 적이 올 확률(%). 소리에 몰려오거나, 소리가 부르지 않았으면 따로 다가온다.
func _get_event_enemy_pct(meta: Dictionary) -> int:
	var level: int = EventChoices.get_noise_level(meta.get("effect", {}) as Dictionary)
	var noise_chance: float = float(ForagingSystem.NOISE_LEVELS[level]["chance"]) if level > 0 else 0.0
	return roundi((1.0 - (1.0 - noise_chance) * (1.0 - float(meta.get("approach", 0.0)))) * 100.0)


## 결과 한 줄: 점, 이름과 확률, 글, 괄호 안의 수치 변화. 주사위나 확률로 갈리는 줄은 끝의 기호를 누르면 계산을 보여 준다.
func _add_event_result_row(parent: Control, row: Dictionary, choice: StringName = &"") -> void:
	var color: Color = row["color"]
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 6)
	parent.add_child(line)
	var dot: Label = _create_kit_label("●", MIN_FONT_SIZE, color)
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(dot)
	var flow: HFlowContainer = _create_event_flow(5)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(flow)
	var deltas: Array = row.get("deltas", []) as Array
	var has_text: bool = not str(row["text"]).is_empty() # 수치만 바뀌는 결과는 괄호 없이 적는다
	var head: Label = null
	if row.has("pct"):
		head = _create_kit_label(_tr("ui.event.result_head", "%s(%d%%):", [str(row["name"]), int(row["pct"])]), MIN_FONT_SIZE, color)
		flow.add_child(head)
	if has_text:
		flow.add_child(_create_kit_label(str(row["text"]), MIN_FONT_SIZE, color))
	var group: HBoxContainer = HBoxContainer.new() # 괄호 안은 줄이 바뀌어도 함께 움직인다
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation", 2)
	group.visible = not deltas.is_empty()
	flow.add_child(group)
	if has_text:
		group.add_child(_create_kit_label("(", MIN_FONT_SIZE, color))
	for i: int in range(deltas.size()):
		var key: String = deltas[i][0]
		_add_event_chip(group, _get_event_effect_icon(key), tr(_format_event_amount(key, int(deltas[i][1]))) + ("," if i < deltas.size() - 1 else (")" if has_text else "")), COLOR_WARN if EventChoices.is_loss(key, int(deltas[i][1])) else COLOR_OK, MIN_FONT_SIZE)
	if not bool(row.get("is_rolled", false)):
		return
	var tail: HBoxContainer = HBoxContainer.new()
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.custom_minimum_size.x = 44.0 # 손가락으로 누를 자리
	flow.add_child(tail)
	tail.add_child(UiGlyph.make(&"info", 20.0, color))
	var heads: Array = (_event_choice_views[choice] as Dictionary).get_or_add("chances", [])
	heads.append(head)
	_register_popover_target("event_chance:%s%s" % [choice, "" if heads.size() == 1 else ":%d" % heads.size()], tail, _build_event_chance_popover.bind(choice))


## 확률 설명: 주사위에 더하는 값 하나하나와 목표, 그리고 성공하는 눈. 실제 굴림과 같은 계산(roll_check)을 쓴다.
func _build_event_chance_popover(choice: StringName) -> Dictionary:
	var pct: int = _get_event_success_pct(_pending_map_event, choice)
	var data: Dictionary = {"icon": _load_cached_item_texture(DiceRollCard.FACE_PATH % 5), "title": _tr("ui.event.check_chance", "성공 %d%%", [pct]), "width": 330.0}
	var wins: PackedStringArray = _get_event_winning_dice(_pending_map_event, choice)
	if not bool(((_pending_map_event.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary).get("check", false)) or EventRolls.is_fixed(EventChoices.get_check_options(_pending_map_event, choice)):
		data["desc"] = _tr("ui.event.chance_fixed", "주사위를 굴리지 않고 정해진 확률로 정합니다.")
		return data
	data["value"] = _format_event_check_preview(_pending_map_event, choice)
	data["desc"] = _tr("ui.event.chance_rule", "주사위(1~6)에 보정을 모두 더해 목표 이상이면 성공합니다.")
	data["sections"] = [[_tr("ui.event.chance_wins", "성공하는 눈 (6개 중 %d개)", [wins.size()]), " · ".join(wins) if not wins.is_empty() else _tr("ui.event.chance_none", "없음")]]
	if _get_event_great_pct(_pending_map_event, choice) > 0:
		var meta: Dictionary = _pending_map_event["choices"][choice]
		var extras: PackedStringArray = PackedStringArray()
		if EventChoices.has_great_item(meta):
			extras.append(_tr("ui.event.great_item", "물건 1개 더"))
		if float(meta.get("relic", 0.0)) > 0.0:
			extras.append(_tr("ui.event.great_relic", "유물 확률 2배"))
		data["sections"].append([_tr("ui.event.on_great", "대성공"), _tr("ui.event.great_rule", "주사위 %d으로 성공하면 %s", [EventChoices.GREAT_DIE, ", ".join(extras)])])
	return data


func _create_event_flow(separation: int) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", separation)
	flow.add_theme_constant_override("v_separation", 3)
	return flow


## [그림 + 글] 한 조각. 테두리 없이 글처럼 이어진다.
func _add_event_chip(parent: Control, icon: Texture2D, text: String, color: Color, font_size: int, icon_px: float = KIT_ICON_SIZE) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 2)
	parent.add_child(line)
	if icon != null:
		line.add_child(_create_icon_rect(icon, icon_px))
	line.add_child(_create_kit_label(text, font_size, color))


func _get_event_effect_icon(key: String) -> Texture2D:
	if key == "infection":
		return _get_trimmed_icon("res://art/ui/icons/icon_debuff_infection.png")
	var icon: Texture2D = _get_hud_icon({"hp": "icon_hp", "stress": "icon_stress", "hunger": "icon_food", "thirst": "icon_water", "ap": "icon_ap", "traces": "icon_traces"}.get(key, "icon_noise"))
	return icon if icon != null else _get_hud_icon("icon_noise")


func _get_event_item_name(entry: Dictionary) -> String:
	var item_id: String = str(entry.get("id", ""))
	return tr(str(entry["label"])) if item_id.is_empty() else _get_item_display_name(item_id, false)


func _add_event_item_chip(parent: Control, cost: Dictionary) -> void:
	var item_id: String = str(cost["id"])
	var fallback: String = str(cost.get("icon", ""))
	var icon: Texture2D = _get_item_art_texture({"id": item_id}) if not item_id.is_empty() else (_get_hud_icon(fallback) if fallback.begins_with("icon_") else _get_item_art_texture({"id": fallback}))
	var pattern: String = "%s -%d (보유 %d)" if bool(cost["consumed"]) else "%s 필요 %d (보유 %d)"
	_add_event_chip(parent, icon, pattern % [_get_event_item_name(cost), int(cost["need"]), int(cost["have"])], COLOR_WARN if int(cost["have"]) < int(cost["need"]) else COLOR_TEXT, 20, 38.0)


## 결과 앞에 적는 조건: 모자란 수치와, 판정이 있는 선택지의 참고 글(지금 신뢰도 등)
func _get_event_condition_texts(meta: Dictionary) -> Array[String]:
	var texts: Array[String] = []
	var shown_costs: Array = (meta.get("item_costs", []) as Array).map(func(cost: Dictionary) -> String: return _get_event_item_name(cost))
	var lacks: PackedStringArray = PackedStringArray()
	for lack: Dictionary in meta.get("lacks", []) as Array:
		if shown_costs.has(_get_event_item_name(lack)):
			continue # 위쪽 비용 칸이 이미 빨갛게 보유 수를 보여 준다
		lacks.append(tr("%s %d/%d" % [_get_event_item_name(lack), int(lack["have"]), int(lack["need"])]))
	if not lacks.is_empty():
		texts.append("부족: %s" % ", ".join(lacks))
	if bool(meta.get("check", false)):
		for note: String in meta.get("notes", []) as Array:
			texts.append(note)
	return texts


## 고르면(판정이 있으면 성공했을 때) 얻는 것. 물건은 개수와 종류만 적고 이름은 적지 않는다.
func _format_event_gain(meta: Dictionary, is_great: bool = false) -> String:
	var parts: Array = (meta.get("success", []) as Array).map(func(text: String) -> String: return tr(text))
	var reward: Dictionary = meta.get("reward", {}) as Dictionary
	var count: int = (reward.get("cards", []) as Array).size() + (reward.get("bonus", []) as Array).size() + (0 if (reward.get("pool", []) as Array).is_empty() else 1)
	if count > 0:
		var text: String = _tr("ui.event.gain_items", "물건 %d개", [count + (1 if is_great and EventChoices.has_great_item(meta) else 0)])
		text += " (%s)" % " · ".join(EventChoices.get_reward_types({&"this": meta}).map(func(type: StringName) -> String: return _tr("ui.event.type.%s" % type, String(type))))
		parts.append(text)
	if int(meta.get("trust", 0)) > 0:
		parts.append(tr("신뢰도+%d" % int(meta["trust"])))
	if float(meta.get("relic", 0.0)) > 0.0:
		parts.append(_tr("ui.event.great_relic", "유물 확률 2배") if is_great else _tr("ui.event.gain_relic", "드물게 유물"))
	return ", ".join(parts)


func _join_translated(texts: Array) -> String:
	return ", ".join(texts.map(func(text: String) -> String: return tr(text)))


func get_event_choice_button(choice: StringName) -> Button:
	return (_event_choice_views[choice] as Dictionary)["button"] as Button if _event_choice_views.has(choice) else null


func _refresh_event_choice_buttons(can_choose: bool) -> void:
	for choice: StringName in _event_choice_views:
		var meta: Dictionary = (_pending_map_event.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
		get_event_choice_button(choice).disabled = not can_choose or bool(meta.get("disabled", false))


## 제목 밑 힌트: 조사가 높으면 이 이벤트에 들어 있을 물건의 종류를 모아 알려 준다.
func _refresh_event_sense_hint(choices: Dictionary) -> void:
	var types: Array[StringName] = EventChoices.get_reward_types(choices)
	_event_hint_row.visible = not types.is_empty() and EventChoices.can_sense(_game_state)
	var names: Array = types.map(func(type: StringName) -> String: return _tr("ui.event.type.%s" % type, String(type)))
	_event_hint_text = _tr("ui.event.sense", "조사(%s) 감지: %s 종류가 있을 것 같다", [_format_signed(int(_game_state.call("get_effective_stat", EventChoices.SENSE_STAT))), " · ".join(names)])


## 선택지의 성공 확률(%). 주사위 판정은 여섯 눈을 실제 판정(roll_check)에 하나씩 넣어 센다. 확률이 없으면 -1.
func _get_event_success_pct(event_offer: Dictionary, choice: StringName) -> int:
	var meta: Dictionary = (event_offer.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	if meta.has("chance"):
		return roundi(float(meta["chance"]) * 100.0)
	var options: Dictionary = EventChoices.get_check_options(event_offer, choice)
	if not bool(meta.get("check", false)) or options.is_empty() or _foraging_system == null:
		return -1
	if EventRolls.is_fixed(options):
		return int(options["success_pct"])
	return roundi(_get_event_winning_dice(event_offer, choice).size() * 100.0 / 6.0)


## 대성공 확률(%). 대성공이 없는 선택지이거나 가장 높은 눈으로도 성공할 수 없으면 0이다.
func _get_event_great_pct(event_offer: Dictionary, choice: StringName) -> int:
	var meta: Dictionary = (event_offer.get("choices", {}) as Dictionary).get(choice, {}) as Dictionary
	var success_pct: int = _get_event_success_pct(event_offer, choice)
	return mini(DiceCombat.GREAT_PCT, success_pct) if EventChoices.has_great(meta) and success_pct > 0 else 0


## 판정에 성공하는 주사위 눈의 목록
func _get_event_winning_dice(event_offer: Dictionary, choice: StringName) -> PackedStringArray:
	var wins: PackedStringArray = PackedStringArray()
	var options: Dictionary = EventChoices.get_check_options(event_offer, choice)
	if not event_offer.has("check_type") or _foraging_system == null or EventRolls.is_fixed(options):
		return wins
	for die: int in range(1, 7):
		options["forced_die"] = die
		if bool((_foraging_system.call("roll_check", event_offer["check_type"], options, _game_state) as Dictionary).get("success", false)):
			wins.append(str(die))
	return wins


func _build_bottom_action_panel() -> void:
	# v0.3.4 좌하단 [상태창(위) + 스탯창(아래)] 수직 스택 독
	_left_bottom_dock = PanelContainer.new()
	_left_bottom_dock.name = "LeftBottomVitalsStatsDock"
	_left_bottom_dock.anchor_left = 0.0
	_left_bottom_dock.anchor_top = 1.0
	_left_bottom_dock.anchor_right = 0.0
	_left_bottom_dock.anchor_bottom = 1.0
	_left_bottom_dock.grow_horizontal = Control.GROW_DIRECTION_END
	_left_bottom_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_left_bottom_dock.offset_left = PANEL_MARGIN
	_left_bottom_dock.offset_right = PANEL_MARGIN + 320.0
	_left_bottom_dock.offset_top = -PANEL_MARGIN
	_left_bottom_dock.offset_bottom = -PANEL_MARGIN
	_left_bottom_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_left_bottom_dock.add_theme_stylebox_override("panel", _panel_style_normal)
	_root_control.add_child(_left_bottom_dock)

	_left_bottom_vbox = VBoxContainer.new()
	_left_bottom_vbox.name = "LeftBottomVBox"
	_left_bottom_vbox.add_theme_constant_override("separation", 6)
	_left_bottom_dock.add_child(_left_bottom_vbox)

	# 시안 B 좌하단 독립 DAY N — MORNING 배지 (구형 _left_bottom_dock와 분리해 단독 플로팅 배치)
	_day_phase_badge_panel = PanelContainer.new()
	_day_phase_badge_panel.name = "DayPhaseBadgePanel"
	_day_phase_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day_phase_badge_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_WOOD_FRAME, 2, 8, 18.0, 9.0))
	_root_control.add_child(_day_phase_badge_panel)

	_day_phase_label = _create_label("DAY 1 — MORNING (아침)", 13, UiThemeB.COLOR_WOOD_DARK)
	_day_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var day_badge_vbox: VBoxContainer = VBoxContainer.new()
	day_badge_vbox.add_theme_constant_override("separation", 2)
	day_badge_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day_phase_badge_panel.add_child(day_badge_vbox)
	day_badge_vbox.add_child(_day_phase_label)
	# 보정 중인 스탯만 ▲/▼ 배지로 노출 (평상시에는 숨김)
	_day_badge_stats_row = HBoxContainer.new()
	_day_badge_stats_row.name = "DayBadgeStatsRow"
	_day_badge_stats_row.add_theme_constant_override("separation", 8)
	_day_badge_stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day_badge_stats_row.visible = false
	day_badge_vbox.add_child(_day_badge_stats_row)

	# --- 1) 위쪽: 상태창 (6대 생존 막대 + 철권식 미리보기 오버레이) ---
	_bottom_vitals_panel = PanelContainer.new()
	_bottom_vitals_panel.name = "BottomVitalsPanel"
	_bottom_vitals_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_vitals_panel.add_theme_stylebox_override("panel", _create_inset_style())
	_left_bottom_vbox.add_child(_bottom_vitals_panel)

	var vitals_vbox: VBoxContainer = VBoxContainer.new()
	vitals_vbox.add_theme_constant_override("separation", 4)
	_bottom_vitals_panel.add_child(vitals_vbox)

	var vitals_hdr: HBoxContainer = HBoxContainer.new()
	vitals_hdr.add_theme_constant_override("separation", 6)
	vitals_vbox.add_child(vitals_hdr)

	var vitals_title: Label = _create_label("상태창", 12, COLOR_OK)
	vitals_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_hdr.add_child(vitals_title)

	_outdoor_temp_label = _create_label("외기 20.0℃", 11, COLOR_OK)
	_outdoor_temp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vitals_hdr.add_child(_outdoor_temp_label)

	var vitals_grid: GridContainer = GridContainer.new()
	vitals_grid.columns = 2
	vitals_grid.add_theme_constant_override("h_separation", 6)
	vitals_grid.add_theme_constant_override("v_separation", 4)
	vitals_vbox.add_child(vitals_grid)

	_vital_bar_entries.clear()
	var hp_row: Dictionary = _create_vital_bar_row("체력 100/100", 100.0, 100.0, 0.0, "hp", false)
	_hp_bar = hp_row["bar"] as ProgressBar
	_hp_label = hp_row["label"] as Label
	(hp_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(hp_row["container"] as Control)

	var hunger_row: Dictionary = _create_vital_bar_row("허기 85/100", 85.0, 100.0, 0.0, "hunger", false)
	_hunger_bar = hunger_row["bar"] as ProgressBar
	_hunger_label = hunger_row["label"] as Label
	(hunger_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(hunger_row["container"] as Control)

	var thirst_row: Dictionary = _create_vital_bar_row("갈증 85/100", 85.0, 100.0, 0.0, "thirst", false)
	_thirst_bar = thirst_row["bar"] as ProgressBar
	_thirst_label = thirst_row["label"] as Label
	(thirst_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(thirst_row["container"] as Control)

	var stress_row: Dictionary = _create_vital_bar_row("정신력 100/100", 100.0, 100.0, 0.0, "stress", false)
	_stress_bar = stress_row["bar"] as ProgressBar
	_stress_label = stress_row["label"] as Label
	(stress_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(stress_row["container"] as Control)

	var infection_row: Dictionary = _create_vital_bar_row("감염 0/100", 0.0, 100.0, 0.0, "infection", true)
	_infection_bar = infection_row["bar"] as ProgressBar
	_infection_label = infection_row["label"] as Label
	(infection_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(infection_row["container"] as Control)

	var body_temp_bar_row: Dictionary = _create_vital_bar_row("체온 36.5℃", 36.5, 42.0, 30.0, "body_temp", false)
	_body_temp_bar = body_temp_bar_row["bar"] as ProgressBar
	_body_temp_label = body_temp_bar_row["label"] as Label
	(body_temp_bar_row["container"] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitals_grid.add_child(body_temp_bar_row["container"] as Control)

	# 활성 상태이상(출혈·감염·저체온증) 504x710 카드 표시 영역 (발생 시에만 노출)
	_condition_cards_row = HBoxContainer.new()
	_condition_cards_row.name = "ConditionCardsRow"
	_condition_cards_row.add_theme_constant_override("separation", 6)
	_condition_cards_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_condition_cards_row.visible = false
	vitals_vbox.add_child(_condition_cards_row)

	# --- 2) 아래쪽: 스탯창 (6대 핵심 스탯) ---
	_bottom_stats_panel = PanelContainer.new()
	_bottom_stats_panel.name = "BottomStatsPanel"
	_bottom_stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_stats_panel.add_theme_stylebox_override("panel", _create_inset_style())
	_left_bottom_vbox.add_child(_bottom_stats_panel)

	var stats_vbox: VBoxContainer = VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 4)
	_bottom_stats_panel.add_child(stats_vbox)

	stats_vbox.add_child(_create_label("스탯창", 12, COLOR_CAUTION))

	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 8)
	stats_grid.add_theme_constant_override("v_separation", 3)
	stats_vbox.add_child(stats_grid)

	_stat_labels.clear()
	for entry: Dictionary in STAT_DISPLAY_ORDER:
		var stat_key: String = str(entry["key"])
		var stat_label: Label = _create_label("%s 2" % str(entry["label"]), 12, COLOR_TEXT)
		stat_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_grid.add_child(stat_label)
		_stat_labels[stat_key] = stat_label

	# --- 3) 우하단 독립 콘솔 독: 시안 B 하단 3버튼 (MENU / BAG / ACTION) + 2x2 콤팩트 액션 토스트 ---
	_bottom_action_panel = PanelContainer.new()
	_bottom_action_panel.name = "BottomActionsDock"
	_bottom_action_panel.anchor_left = 1.0
	_bottom_action_panel.anchor_top = 1.0
	_bottom_action_panel.anchor_right = 1.0
	_bottom_action_panel.anchor_bottom = 1.0
	_bottom_action_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bottom_action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_action_panel.offset_left = -(460.0 + PANEL_MARGIN)
	_bottom_action_panel.offset_right = -PANEL_MARGIN
	_bottom_action_panel.offset_top = -PANEL_MARGIN
	_bottom_action_panel.offset_bottom = -PANEL_MARGIN
	_bottom_action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_action_panel.add_theme_stylebox_override("panel", _create_dock_style())
	_root_control.add_child(_bottom_action_panel)

	var console_hbox: HBoxContainer = HBoxContainer.new()
	console_hbox.name = "ConsoleDockHBox"
	console_hbox.add_theme_constant_override("separation", 6)
	_bottom_action_panel.add_child(console_hbox)

	_bottom_actions_panel = PanelContainer.new()
	_bottom_actions_panel.name = "BottomActionsPanel"
	_bottom_actions_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_actions_panel.add_theme_stylebox_override("panel", _create_inset_style())
	console_hbox.add_child(_bottom_actions_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_bottom_actions_panel.add_child(vbox)

	var info_row: HBoxContainer = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 6)
	vbox.add_child(info_row)
	_bottom_legacy_info_row = info_row

	_ap_label = _create_label("행동력 4 / 4", 13, COLOR_OK)
	info_row.add_child(_ap_label)

	_cards_label = _create_label("배낭 0 / 40", 12, COLOR_TEXT)
	info_row.add_child(_cards_label)

	_move_warning_box = PanelContainer.new()
	_move_warning_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_warning_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_OK))
	info_row.add_child(_move_warning_box)

	_move_warning_label = _create_label("이동 가능 (40장 이하)", 11, COLOR_OK)
	_move_warning_label.clip_text = true
	_move_warning_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_move_warning_box.add_child(_move_warning_label)

	_survival_action_hint_label = _create_label("채수: 빈 물병 필요 · 모닥불: 모닥불 카드 필요", 11, COLOR_MUTED)
	_survival_action_hint_label.clip_text = true
	_survival_action_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(_survival_action_hint_label)

	# 하단 독: 가방 / 행동 카드 배열 / 더 보기 화살표 / 턴 종료
	_dock_margin = MarginContainer.new() # 카드 위로 올라온 행동력 토큰의 자리
	vbox.add_child(_dock_margin)
	_dock_row = HBoxContainer.new()
	_dock_row.name = "BottomButtonBar"
	_dock_margin.add_child(_dock_row)

	_backpack_button = _create_button("", _on_backpack_button_pressed)
	_backpack_button.name = "BagButton"
	var bag_labels: Array[Label] = _add_bag_content(_backpack_button)
	_bag_count_label = bag_labels[0]
	_bag_name_label = bag_labels[1]
	_dock_divider = Control.new() # 행동력을 쓰지 않는 가방과 행동 카드를 나누는 황동 막대
	_dock_divider.name = "BagDivider"
	_dock_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_divider.draw.connect(_draw_dock_divider)
	_action_bar = HBoxContainer.new()
	_action_bar.name = "ActionCardBar"
	_action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_page_button = _create_button("", show_next_action_page)
	_action_page_button.name = "ActionPageButton"
	_action_page_label = _add_dock_card_content(_action_page_button, UiGlyph.make(&"down", 34.0, UiThemeB.COLOR_INK))
	_dock_tent_button = _create_button("", toggle_tent)
	_dock_tent_button.name = "DockTentButton"
	_dock_tent_button.visible = false
	var tent_icon: TextureRect = TextureRect.new()
	tent_icon.texture = _get_hud_icon("icon_shelter")
	tent_icon.custom_minimum_size = Vector2(44.0, 32.0)
	tent_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tent_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tent_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_tent_label = _add_dock_card_content(_dock_tent_button, tent_icon)
	_dock_tent_label.add_theme_constant_override("line_spacing", -5)
	# 행동력과 턴 종료를 한 버튼에 둔다.
	_dock_end_turn_button = _create_button("", _on_next_day_pressed)
	_dock_end_turn_button.name = "DockEndTurnButton"
	for dock_button: Button in [_backpack_button, _action_page_button, _dock_tent_button, _dock_end_turn_button]:
		_responsive_buttons.erase(dock_button)
		dock_button.size_flags_horizontal = Control.SIZE_FILL
	var end_turn_col: VBoxContainer = VBoxContainer.new()
	end_turn_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_turn_col.alignment = BoxContainer.ALIGNMENT_CENTER
	end_turn_col.add_theme_constant_override("separation", -4)
	end_turn_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_end_turn_button.add_child(end_turn_col)
	_dock_ap_label = _create_label("4/4 AP", 20, COLOR_TEXT)
	_dock_end_turn_label = _create_label("턴 종료", 14, COLOR_TEXT)
	for end_turn_line: Label in [_dock_ap_label, _dock_end_turn_label]:
		end_turn_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_turn_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		end_turn_col.add_child(end_turn_line)
	_dock_end_turn_button.draw.connect(func() -> void: end_turn_col.modulate.a = 0.55 if _dock_end_turn_button.disabled else 1.0)
	var sleep_info: Button = _create_alert_mark_button()
	sleep_info.name = "SleepInfoButton"
	_dock_end_turn_button.add_child(sleep_info)
	_register_popover_target("sleep:dock", sleep_info, _build_sleep_popover)
	for dock_part: Control in [_backpack_button, _dock_divider, _action_bar, _action_page_button, _dock_tent_button, _dock_end_turn_button]:
		_dock_row.add_child(dock_part)

	# 방금 한 행동의 결과. 독 바로 위에 잠깐 떴다가 사라진다 (기록은 활동 로그에 남는다)
	_action_result_banner = PanelContainer.new()
	_action_result_banner.name = "ActionResultBanner"
	_action_result_banner.visible = false
	_action_result_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_result_banner.minimum_size_changed.connect(_layout_action_result_banner, CONNECT_DEFERRED)
	_root_control.add_child(_action_result_banner)
	_action_result_timer = Timer.new()
	_action_result_timer.one_shot = true
	_action_result_timer.timeout.connect(_clear_action_result_feedback)
	add_child(_action_result_timer)

	_action_result_label = _create_label("", 11, COLOR_TEXT)
	_action_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action_result_banner.add_child(_action_result_label)

	_forage_button = _add_action_row("forage", _on_forage_pressed, "res://art/ui/icons/icon_forage.png")
	_wash_button = _add_action_row("wash", _on_wash_pressed, "res://art/ui/icons/icon_water.png")

	_collect_water_button = _add_action_row("collect_water", _on_collect_water_pressed, "res://art/items/water_bottle.png")
	_overtime_button = _add_action_row("overtime", _on_overtime_pressed, "res://art/ui/icons/icon_hp.png")
	_overtime_button.reparent(_dock_row, false) # 채집을 이어 누르다 잘못 누르지 않게 행동 줄에서 빼 턴 종료 오른쪽에 늘 둔다
	_overtime_button.visible = true

	_campfire_button = _add_action_row("campfire", _on_campfire_pressed, "res://art/items/campfire.png")
	_cook_meat_button = _add_action_row("cook_meat", _on_campfire_recipe_pressed.bind("cook_meat"), "res://art/items/raw_meat.png")
	_boil_water_button = _add_action_row("boil_water", _on_campfire_recipe_pressed.bind("boil_water"), "res://art/items/polluted_water.png")
	_trap_button = _add_action_row("trap", _on_trap_pressed, "res://art/items/snare.png")

	_burn_nest_button = _add_action_row("burn_nest", _on_burn_nest_pressed, "res://art/items/torch.png")

	_trade_button = _add_action_row("trade", _on_trade_pressed, TradeSystem.ART_PATHS[TradeSystem.MERCHANT])

	_deep_search_button = _add_action_row("deep_search", _on_deep_search_pressed, "res://art/items/crowbar.png")

	_radio_button = _add_action_row("radio", _on_radio_pressed, "res://art/items/radio_clue.png")

	_research_button = _add_action_row("research", _on_research_pressed, "res://art/items/mutation_sample.png")

	_cross_button = _add_action_row("cross", _on_cross_pressed, "res://art/combat/quick_icons/rope_hook.png")
	_refresh_action_row_texts()

	_console_menu_panel = null
	_console_settings_button = null
	_console_main_menu_button = null

	_build_console_menu_modal()


## 그림마다 둘레의 투명 여백이 달라 같은 크기로 넣어도 작아 보인다. 보이는 부분만 정사각형으로 잘라 쓴다.
func _get_trimmed_icon(icon_path: String) -> Texture2D:
	if _trimmed_icons.has(icon_path):
		return _trimmed_icons[icon_path]
	var tex: Texture2D = _load_cached_item_texture(icon_path)
	var image: Image = tex.get_image() if tex != null else null
	if image == null or image.is_empty():
		return tex
	if image.is_compressed():
		image.decompress()
	image.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var used: Rect2 = Rect2()
	for y: int in range(64):
		for x: int in range(64):
			if image.get_pixel(x, y).a > 0.2:
				var cell: Rect2 = Rect2(x, y, 1, 1)
				used = cell if used.size == Vector2.ZERO else used.merge(cell)
	var side: float = maxf(used.size.x, used.size.y)
	if side > 0.0 and side < 60.0:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = tex
		var unit: Vector2 = tex.get_size() / 64.0
		var origin: Vector2 = (used.get_center() - Vector2.ONE * side * 0.5).clamp(Vector2.ZERO, Vector2.ONE * (64.0 - side))
		atlas.region = Rect2(origin * unit, Vector2.ONE * side * unit)
		tex = atlas
	_trimmed_icons[icon_path] = tex
	return tex


func _apply_button_icon(btn: Button, icon_path: String, max_icon_px: int = int(KIT_ICON_SIZE)) -> void:
	if btn == null or not is_instance_valid(btn) or icon_path.is_empty():
		return
	var tex: Texture2D = _get_trimmed_icon(icon_path)
	if tex != null:
		btn.icon = tex
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", max_icon_px)


## 가방은 행동력을 쓰지 않으므로 행동 카드와 달리 둥근 갈색 가죽으로 만든다. 그림 아래에 걸친 캡슐 안의 숫자 칸과 이름 칸을 돌려준다.
func _add_bag_content(button: Button) -> Array[Label]:
	for state: Array in [
		["normal", COLOR_LEATHER, COLOR_BRASS], ["hover", COLOR_LEATHER.lightened(0.12), UiThemeB.COLOR_HONEY_GOLD],
		["pressed", COLOR_LEATHER.darkened(0.2), UiThemeB.COLOR_HONEY_GOLD], ["disabled", COLOR_LEATHER.darkened(0.25), Color(0.47, 0.38, 0.28)],
	]:
		var leather: StyleBoxFlat = UiThemeB.create_panel_style(state[1], state[2], 2, 22, 4.0, 4.0)
		leather.expand_margin_top = ACTION_TOKEN_OVERHANG # 토큰 자리까지 올라와 행동 카드보다 크다
		button.add_theme_stylebox_override(state[0], leather)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.offset_top = -ACTION_TOKEN_OVERHANG
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_theme_constant_override("separation", -2)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(outer)
	var column: VBoxContainer = VBoxContainer.new() # 숫자 캡슐이 그림 아래에 걸친다
	column.add_theme_constant_override("separation", -12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(column)
	var icon: Control = _create_icon_rect(_get_hud_icon("icon_bag"), 50.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, COLOR_BRASS, 1, 11, 7.0, 0.0))
	column.add_child(pill)
	var count: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_INK)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(count)
	var name_label: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_CREAM)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(name_label)
	button.draw.connect(func() -> void: outer.modulate.a = 0.55 if button.disabled else 1.0)
	return [count, name_label]


## 가방과 행동 카드 사이의 세로 막대. 위아래 끝과 가운데에 마름모 장식을 단다.
func _draw_dock_divider() -> void:
	var middle: Vector2 = _dock_divider.size * 0.5
	var half: float = middle.y - 3.0
	_dock_divider.draw_line(middle - Vector2(0.0, half), middle + Vector2(0.0, half), COLOR_BRASS, 3.0)
	for y: float in [-half, 0.0, half]:
		var r: float = 6.0 if y == 0.0 else 4.0
		var center: Vector2 = middle + Vector2(0.0, y)
		_dock_divider.draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -r), center + Vector2(r, 0.0), center + Vector2(0.0, r), center + Vector2(-r, 0.0)]), UiThemeB.COLOR_HONEY_GOLD)


## 독의 버튼 안에 그림과 글을 위아래로 쌓는다. 글자 칸을 돌려준다.
func _add_dock_card_content(button: Button, icon: Control) -> Label:
	_apply_dock_card_theme(button)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var label: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	button.draw.connect(func() -> void: column.modulate.a = 0.55 if button.disabled else 1.0)
	return label


## 행동 카드 한 장: 그림과 이름, 왼쪽 위에 행동력 토큰, 오른쪽 위에 설명을 여는 느낌표. 누르면 바로 실행한다.
func _add_action_row(action_id: String, callback: Callable, icon_path: String) -> Button:
	var button: Button = _create_button("", _run_action_once.bind(callback))
	_responsive_buttons.erase(button)
	button.name = "ActionRow_%s" % action_id
	button.custom_minimum_size = ACTION_CARD_SIZE
	button.size_flags_horizontal = Control.SIZE_FILL
	button.visible = false # 어느 쪽에 나올지는 _layout_action_bar()가 정한다
	_action_bar.add_child(button)
	var icon: TextureRect = _create_icon_rect(_get_trimmed_icon(icon_path), 44.0)
	var name_label: Label = _add_dock_card_content(button, icon)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.gui_input.connect(func(event: InputEvent) -> void: # 지금 할 수 없는 행동을 누르면 이유를 보여 준다
		if button.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			toggle_action_info(action_id)
	)

	var token: PanelContainer = PanelContainer.new()
	token.name = "ApToken"
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(token)
	var ap_label: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_PARCHMENT_BRIGHT)
	ap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_child(ap_label)

	var info: Button = _create_alert_mark_button()
	info.name = "ActionInfoButton"
	info.pressed.connect(toggle_action_info.bind(action_id))
	button.add_child(info)
	_action_rows[action_id] = {"button": button, "icon": icon, "name": name_label, "token": token, "ap": ap_label, "shown": false, "reason": ""}
	return button


## 독의 버튼 오른쪽 위에 다는 느낌표. 누르는 자리는 보이는 표시보다 넓다.
func _create_alert_mark_button() -> Button:
	var info: Button = Button.new()
	for state: String in ["normal", "hover", "pressed", "focus"]:
		info.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info.offset_left = -36.0
	info.offset_right = 6.0
	info.offset_top = -ACTION_TOKEN_OVERHANG
	info.offset_bottom = 27.0
	var mark: UiGlyph = UiGlyph.make(&"alert", 26.0, UiThemeB.COLOR_WOOD_DARK)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	info.add_child(mark)
	return info


## 행동력 토큰의 바탕. 파랑: 지금 행동력으로 낼 수 있음 / 빨강: 모자라거나 체력이 든다
func _create_ap_token_style(is_red: bool) -> StyleBoxFlat:
	return UiThemeB.create_panel_style(ACTION_TOKEN_RED if is_red else ACTION_TOKEN_BLUE, UiThemeB.COLOR_HONEY_GOLD, 2, 12, 8.0, 0.0)


## 행동 카드의 것과 같은 행동력 토큰
func _create_ap_token(ap_cost: int) -> PanelContainer:
	var token: PanelContainer = PanelContainer.new()
	token.name = "ApToken"
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_theme_stylebox_override("panel", _create_ap_token_style(ap_cost > _get_current_ap()))
	var label: Label = _create_kit_label(_tr("ui.action.ap_cost", "%d AP", [ap_cost]), MIN_FONT_SIZE, UiThemeB.COLOR_PARCHMENT_BRIGHT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_child(label)
	return token


## 지금 이 칸에서 나올 수 있는 행동인지 정한다. 실제로 보일지는 쪽 나누기가 정한다.
func _set_action_shown(action_id: String, is_shown: bool) -> void:
	_action_rows[action_id]["shown"] = is_shown


func is_action_shown(action_id: String) -> bool:
	return bool(_action_rows[action_id]["shown"])


## 지금 칸의 행동을 할 수 있는 것부터 늘어놓은 순서
func get_action_order() -> Array[String]:
	var ready: Array[String] = []
	var blocked: Array[String] = []
	for action_id: String in _action_rows:
		if is_action_shown(action_id) and action_id != "overtime":
			(blocked if (_action_rows[action_id]["button"] as Button).disabled else ready).append(action_id)
	return ready + blocked


## 한 줄에 다 들어가지 않으면 쪽으로 나누고, 화살표로 다음 쪽을 연다.
func _layout_action_bar() -> void:
	if _action_bar == null or _last_responsive_metrics.is_empty():
		return
	var coord: Vector2i = _get_current_player_coord()
	if coord != _action_page_coord:
		_action_page_coord = coord
		_action_page = 0
	var order: Array[String] = get_action_order()
	var gap: float = float(_action_bar.get_theme_constant("separation"))
	var room: float = _bottom_action_panel.custom_minimum_size.x - _bottom_action_panel.get_theme_stylebox("panel").get_minimum_size().x
	room -= _backpack_button.custom_minimum_size.x + _dock_divider.custom_minimum_size.x + _dock_end_turn_button.get_combined_minimum_size().x + _overtime_button.custom_minimum_size.x + gap * 4.0
	if _dock_tent_button.visible:
		room -= _dock_tent_button.get_combined_minimum_size().x + gap
	var card_w: float = (_action_rows["forage"]["button"] as Button).custom_minimum_size.x
	var per_page: int = maxi(1, floori((room + gap) / (card_w + gap)))
	var has_pages: bool = order.size() > per_page
	if has_pages:
		per_page = maxi(1, floori((room - _action_page_button.custom_minimum_size.x) / (card_w + gap)))
	var pages: int = maxi(1, ceili(float(order.size()) / float(per_page)))
	_action_page = _action_page % pages
	_action_page_button.visible = has_pages
	_action_page_label.text = "%d/%d" % [_action_page + 1, pages]
	for action_id: String in _action_rows:
		if action_id == "overtime":
			continue # 턴 종료 오른쪽에 고정된 버튼
		var index: int = order.find(action_id)
		var button: Button = _action_rows[action_id]["button"]
		button.visible = index >= 0 and index / per_page == _action_page
		if index >= 0 and button.get_index() != index:
			_action_bar.move_child(button, index)
	for index: int in range(order.size()): # 앞에서 옮기며 밀린 카드를 바로잡는다
		_action_bar.move_child(_action_rows[order[index]]["button"], index)


func show_next_action_page() -> void:
	_action_page += 1
	_layout_action_bar()


## 이벤트나 다른 창이 떠 있는 동안에는 메뉴를 열지 않는다.
func _refresh_menu_button() -> void:
	_console_menu_button.tooltip_text = _tr("ui.dock.menu", "메뉴")
	_console_menu_button.disabled = has_pending_map_event() or _is_event_window_open() or _is_any_book_modal_open()


func is_action_info_open() -> bool:
	return not _action_info_id.is_empty()


## 느낌표를 누르면 타일 정보창 자리에 그 행동의 설명을 보여 준다. 다시 누르거나 지도의 칸을 누르면 타일 정보로 돌아간다.
func toggle_action_info(action_id: String) -> void:
	_action_info_id = "" if _action_info_id == action_id else action_id
	_refresh_action_info()
	_update_board_side_panels_visibility()


func close_action_info() -> void:
	if is_action_info_open():
		toggle_action_info(_action_info_id)


func _build_action_info_box(parent: Control) -> void:
	_action_info_box = VBoxContainer.new()
	_action_info_box.name = "ActionInfoBox"
	_action_info_box.visible = false
	_action_info_box.add_theme_constant_override("separation", 6)
	parent.add_child(_action_info_box)
	var caption: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_WOOD_DARK)
	_bind_tr(caption, "ui.action_info.title", "행동 설명")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", _get_menu_title_font())
	_action_info_box.add_child(caption)
	var head: HBoxContainer = _add_tile_section(_action_info_box, "icon_ap")
	_action_info_icon = head.get_child(0) as TextureRect
	for key: String in ["name", "cost", "state", "desc"]:
		var label: Label = _create_label("", 11, COLOR_TEXT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(head.get_child(1) if key in ["name", "cost"] else _action_info_box).add_child(label)
		_action_info_labels[key] = label
	var back: Button = _create_button("", close_action_info)
	_bind_tr(back, "ui.action_info.back", "타일 정보로")
	_action_info_box.add_child(back)


func _refresh_action_info() -> void:
	if _action_info_box == null:
		return
	if is_action_info_open() and (has_pending_map_event() or not is_action_shown(_action_info_id)):
		_action_info_id = "" # 이벤트가 떴거나, 칸을 떠나 더는 나오지 않는 행동이다
	_action_info_box.visible = is_action_info_open()
	_tile_info_box.visible = not is_action_info_open()
	if not is_action_info_open():
		return
	var row: Dictionary = _action_rows[_action_info_id]
	var is_ready: bool = not (row["button"] as Button).disabled
	var note: String = str(row["reason"])
	_action_info_icon.texture = (row["icon"] as TextureRect).texture
	_action_info_labels["name"].text = _get_action_name(_action_info_id)
	_action_info_labels["cost"].text = _tr("ui.action_info.cost", "비용: %s", [(row["ap"] as Label).text])
	if is_ready:
		_action_info_labels["state"].text = _tr("ui.action_info.ready", "지금 할 수 있습니다") + ("" if note.is_empty() else " · " + note)
	else:
		_action_info_labels["state"].text = _tr("ui.action_info.blocked", "지금은 할 수 없음: %s", [note])
	_action_info_labels["state"].add_theme_color_override("font_color", COLOR_OK if is_ready else COLOR_WARN)
	_action_info_labels["desc"].text = _tr("ui.action.desc.%s" % _get_action_variant(_action_info_id), "")


## 같은 버튼이 상황에 따라 다른 행동이 되는 경우까지 나눈 이름
func _get_action_variant(action_id: String) -> String:
	if action_id == "trap" and _is_on_own_trap():
		return "trap_pick"
	if action_id == "campfire" and _is_on_campfire():
		return "warm_up"
	return action_id


func _get_action_name(action_id: String) -> String:
	if action_id == "campfire" and not _is_on_campfire() and _get_campfire_plan()["source"] == "matches":
		return _tr("ui.action.campfire_matches", "모닥불 설치 (성냥)")
	var variant: String = _get_action_variant(action_id)
	return _tr("ui.action.%s" % variant, variant)


func _refresh_action_row_texts() -> void:
	for action_id: String in _action_rows: # 카드는 폭이 좁아 짧은 이름을 쓰고, 정식 이름은 설명에 나온다
		(_action_rows[action_id]["name"] as Label).text = _tr("ui.action.short.%s" % _get_action_variant(action_id), _get_action_name(action_id))
		(_action_rows[action_id]["ap"] as Label).text = _tr("ui.action.ap_cost", "%d AP", [_get_action_ap_cost(action_id)])
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_overtime_hp_cost"):
		(_action_rows["overtime"]["ap"] as Label).text = _tr("ui.action.overtime_cost", "체력 -%d", [int(_game_state.call("get_overtime_hp_cost"))])


func _get_action_ap_cost(action_id: String) -> int:
	if action_id == "forage" and _foraging_system != null and _foraging_system.has_method("get_forage_cost"):
		return maxi(1, int(_foraging_system.call("get_forage_cost", _get_current_player_coord())))
	if (action_id == "trap" and _is_on_own_trap()) or CAMPFIRE_ACTIONS.has(action_id):
		return 0
	if action_id == "campfire":
		return int(_get_campfire_plan()["ap_cost"])
	if action_id == "collect_water" and _game_state != null and is_instance_valid(_game_state):
		return ForagingSystem.get_collect_water_cost(_game_state)
	if action_id == "burn_nest":
		return NestSystem.BURN_AP
	if action_id == "trade":
		return 0
	if action_id == "deep_search":
		return SpecialTiles.DEEP_AP
	if action_id == "cross":
		return maxi(1, int((_get_cross_target()["crossing"] as Dictionary).get("cost", 1)))
	return 1


## 건널 강 칸: 지금 고른 칸이 건너편이면 그 칸에 내리는 강 칸, 옆의 강이면 그 칸, 아니면 건널 수 있는 첫 강 칸. 강 옆이 아니면 crossing이 비어 있다.
func _get_cross_target() -> Dictionary:
	var grid: Variant = _resolve_active_hex_grid()
	var target: Dictionary = {"coord": Vector2i.ZERO, "crossing": {}}
	if grid == null or not grid.has_method("get_river_crossing"):
		return target
	var picked: Vector2i = _focused_tile_summary.get("coord", grid.player_coord)
	if _hex_map_view != null and bool(_hex_map_view.call("has_selected_coord")): # 버튼으로 오는 길에 스친 칸보다 누른 칸이 먼저다
		picked = _hex_map_view.call("get_selected_coord")
	var coords: Array = [picked]
	var route: Dictionary = grid.find_crossing_to(coords[0], _game_state)
	if not route.is_empty():
		return {"coord": route["river"], "crossing": route["crossing"]}
	coords.append_array(HexGrid.get_neighbors(grid.player_coord))
	for coord: Vector2i in coords:
		var crossing: Dictionary = grid.get_river_crossing(coord, _game_state)
		if bool(crossing.get("is_climb", false)) and coord != coords[0]:
			continue # 산은 직접 골랐을 때만 넘는다
		if not crossing.is_empty() and (target["crossing"].is_empty() or (bool(crossing["has_landing"]) and not bool(target["crossing"]["has_landing"]))):
			target = {"coord": coord, "crossing": crossing}
	return target


func _get_cross_block_reason(crossing: Dictionary) -> StringName:
	if not bool(crossing.get("has_tool", false)):
		return &"no_river_tool"
	if not bool(crossing["has_landing"]):
		return &"no_landing"
	return &"insufficient_ap" if _get_current_ap() < int(crossing["cost"]) else &""


func trigger_cross_river() -> Dictionary:
	var target: Dictionary = _get_cross_target()
	var crossing: Dictionary = target["crossing"]
	if crossing.is_empty() or _hex_map_view == null or has_pending_map_event() or is_manual_combat_active():
		return {"ok": false, "reason": &"no_landing"}
	var reason: StringName = _get_cross_block_reason(crossing)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var moved: bool = bool(_hex_map_view.call("_try_player_move", target["coord"], crossing["landing"]))
	return {"ok": moved, "reason": &"" if moved else &"no_landing", "item_id": crossing["item_id"], "ap_cost": crossing["cost"]}


func _on_cross_pressed() -> void:
	var res: Dictionary = trigger_cross_river()
	var is_ok: bool = bool(res["ok"])
	_show_action_result_feedback(_get_action_name("cross"), is_ok, _tr("ui.action.cross_done", "%s(으)로 강을 건넘 (AP-%d)", [_get_item_display_name({"id": res["item_id"]}, false), int(res["ap_cost"])]) if is_ok else _format_survival_block_reason(res["reason"]))


func _set_action_row_state(action_id: String, reason: StringName) -> void:
	var row: Dictionary = _action_rows.get(action_id, {}) as Dictionary
	if row.is_empty():
		return
	(row["button"] as Button).disabled = not reason.is_empty()
	row["reason"] = _get_action_mark_note(action_id) if reason.is_empty() else _format_survival_block_reason(reason)
	(row["token"] as PanelContainer).add_theme_stylebox_override("panel", _create_ap_token_style(action_id == "overtime" or _get_action_ap_cost(action_id) > _get_current_ap()))


## 그 행동을 하면 남는 흔적과 나는 소리의 단계. 없으면 빈 글
func _get_action_mark_note(action_id: String) -> String:
	var foraging: ForagingSystem = _foraging_system as ForagingSystem
	match action_id:
		"forage":
			var traces: int = foraging.get_tile_forage_traces(_get_current_player_coord()) if foraging != null else 0
			return _tr("ui.traces.gain", "흔적 +%d", [traces]) if traces > 0 else ""
		"deep_search":
			return "%s · %s" % [_tr("ui.traces.gain", "흔적 +%d", [SpecialTiles.SEARCH_TRACES]), _tr("ui.noise.size", "소음 %d단계", [SpecialTiles.get_deep_noise(_get_current_special())])]
		"radio":
			return _tr("ui.noise.size", "소음 %d단계", [SpecialTiles.RADIO_NOISE])
	return ""


## 버튼을 빠르게 두 번 눌러도 행동은 한 번만 실행한다 (AP 이중 차감 방지).
func _run_action_once(callback: Callable) -> void:
	var now: int = Time.get_ticks_msec()
	if now < _action_repeat_locked_until:
		return
	_action_repeat_locked_until = now + ACTION_REPEAT_LOCK_MSEC
	callback.call()


func _build_end_modal() -> void:
	# v0.3.2 중앙 종료 모달 일원화 (좌측 별도 종료 표시 제거, 중앙 모달 다이얼로그로 통합)
	_end_modal_layer = ColorRect.new()
	_end_modal_layer.name = "EndGameModalLayer"
	_end_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_modal_layer.color = Color(0.02, 0.03, 0.05, 0.68)
	_end_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_modal_layer.visible = false
	_root_control.add_child(_end_modal_layer)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_modal_layer.add_child(center)

	_game_over_box = PanelContainer.new()
	_game_over_box.name = "EndGameModalPanel"
	_game_over_box.visible = false
	_game_over_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_box.add_theme_stylebox_override("panel", _create_popup_style(COLOR_WARN))
	center.add_child(_game_over_box)

	var game_over_vbox: VBoxContainer = VBoxContainer.new()
	game_over_vbox.add_theme_constant_override("separation", 10)
	_game_over_box.add_child(game_over_vbox)

	_game_over_columns = BoxContainer.new()
	_game_over_columns.add_theme_constant_override("separation", 18)
	game_over_vbox.add_child(_game_over_columns)
	_game_over_art_frame = _create_event_art_frame(_game_over_columns)

	var record_column: VBoxContainer = VBoxContainer.new()
	record_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record_column.alignment = BoxContainer.ALIGNMENT_CENTER
	record_column.add_theme_constant_override("separation", 5)
	_game_over_columns.add_child(record_column)

	_game_over_label = _create_label("게임 오버 · 체력 소진", 24, UiThemeB.COLOR_CREAM)
	_game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game_over_label.max_lines_visible = 2
	_game_over_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	record_column.add_child(_game_over_label)
	_game_over_last_combat_label = _create_label("", MIN_FONT_SIZE, COLOR_TEXT)
	_game_over_last_combat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_last_combat_label.clip_text = true
	_game_over_last_combat_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_game_over_last_combat_label.add_theme_stylebox_override("normal", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 4, 10.0, 2.0))
	record_column.add_child(_game_over_last_combat_label)

	_game_over_badge_labels.clear()
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	record_column.add_child(top_row)
	_add_end_badge(top_row, "days", _create_glyph_icon(&"sun"))
	_add_end_badge(top_row, "cards", _create_icon_rect(_get_hud_icon("icon_bag"), END_BADGE_ICON_SIZE))
	_add_end_badge(record_column, "counts", _create_icon_rect(_get_hud_icon("icon_forage"), END_BADGE_ICON_SIZE))
	_add_end_badge(record_column, "encounters", _create_icon_rect(_get_hud_icon("icon_search"), END_BADGE_ICON_SIZE))
	_add_end_badge(record_column, "actions", _create_icon_rect(_get_hud_icon("icon_attack"), END_BADGE_ICON_SIZE))
	_add_end_badge(record_column, "last_event", _create_icon_rect(_get_hud_icon("icon_noise"), END_BADGE_ICON_SIZE))
	var save_icon: TextureRect = _create_icon_rect(_load_cached_item_texture("res://art/ui/slices/icon_autosave.png"), END_BADGE_ICON_SIZE)
	save_icon.modulate = MENU_ICON_COLOR
	_add_end_badge(record_column, "save", save_icon)

	_retry_button = _create_button(_tr("ui.end.retry", "다시 시작"), _on_retry_pressed)
	_retry_button.add_theme_stylebox_override("normal", _create_accent_button_style(Color(0.68, 0.20, 0.18, 1.0)))
	_retry_button.add_theme_stylebox_override("hover", _create_accent_button_style(Color(0.80, 0.26, 0.24, 1.0)))
	_retry_button.add_theme_stylebox_override("pressed", _create_accent_button_style(Color(0.54, 0.15, 0.14, 1.0)))
	_retry_button.add_theme_color_override("font_color", Color.WHITE)
	_retry_button.custom_minimum_size = Vector2(0.0, 58.0)
	_end_main_menu_button = _create_button(_tr("ui.menu.to_main", "메인 화면으로"), func() -> void: open_main_menu())
	_end_main_menu_button.custom_minimum_size = Vector2(0.0, 58.0)
	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 16)
	button_row.add_child(_end_main_menu_button)
	button_row.add_child(_retry_button)
	game_over_vbox.add_child(button_row)


func _create_glyph_icon(kind: StringName) -> Control:
	return UiGlyph.make(kind, END_BADGE_ICON_SIZE, UiThemeB.COLOR_GOLD_DARK)


## 기록 배지 한 줄: 아이콘 + 한 줄 글. 길면 말줄임으로 자르고 창 높이는 늘리지 않는다.
func _add_end_badge(parent: Control, key: String, icon: Control) -> void:
	var badge: PanelContainer = PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_SAND_DEEP, 1, 6, 8.0, 1.0))
	parent.add_child(badge)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	badge.add_child(row)
	row.add_child(icon)
	var label: Label = _create_label("", MIN_FONT_SIZE, COLOR_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	_game_over_badge_labels[key] = label


## 종료 원인. 여러 원인이 겹치면 감염, 정신력, 굶주림·탈수 순으로 고르고 나머지는 전투로 본다.
func _get_end_art_cause() -> StringName:
	if _is_player_alive():
		return &"victory"
	if bool(_game_state.get("died_of_infection")):
		return &"infection"
	if int(_game_state.get("stress")) >= int(_game_state.get("max_stress")):
		return &"sanity"
	if int(_game_state.get("hunger")) <= 0 or int(_game_state.get("thirst")) <= 0:
		return &"hunger"
	return &"combat"


func _get_end_art(cause: StringName) -> Texture2D:
	# 승리하면 엔딩별 그림(vignette_ending_{엔딩}.png)을 먼저 쓰고, 없으면 생존 성공 그림을 쓴다
	if cause == &"victory":
		var ending_art: Texture2D = _load_cached_item_texture("%svignette_ending_%s.png" % [EVENT_VIGNETTE_DIR, _game_state.call("get_ending_id")])
		if ending_art == null and _game_state.call("get_ending_id") == EndingSystem.ENDING_SETTLEMENT:
			ending_art = _load_cached_item_texture(EVENT_VIGNETTE_DIR + "vignette_ending_survivors.png") # 전용 그림이 올 때까지 빌려 쓴다
		if ending_art != null:
			return ending_art
		return _load_cached_item_texture(EVENT_VIGNETTE_DIR + "vignette_gameover_victory.png")
	# 원인별 그림(vignette_gameover_{원인}.png)이 없으면 전투 사망 그림을 함께 쓴다
	var own_art: Texture2D = _load_cached_item_texture("%svignette_gameover_%s.png" % [EVENT_VIGNETTE_DIR, cause])
	return own_art if own_art != null else _load_cached_item_texture(EVENT_VIGNETTE_DIR + "vignette_gameover_combat.png")


func _refresh_end_window(run_summary: Dictionary, accent: Color) -> void:
	_game_over_box.add_theme_stylebox_override("panel", _create_popup_style(accent))
	_game_over_label.add_theme_stylebox_override("normal", UiThemeB.create_panel_style(accent, UiThemeB.COLOR_GOLD, 2, 6, 14.0, 3.0))
	(_game_over_art_frame.get_child(0) as TextureRect).texture = _get_end_art(_get_end_art_cause())
	var items: Dictionary = _get_run_summary_items(run_summary)
	_game_over_last_combat_label.text = "마지막 전투: %s" % str(run_summary.get("last_combat_summary", "없음"))
	items["last_event"] = "마지막 이벤트: %s" % str(run_summary.get("last_event_summary", "없음"))
	items["save"] = _format_save_meta_brief()
	if items["save"].is_empty():
		items["save"] = items["mode"]
	for key: String in _game_over_badge_labels:
		(_game_over_badge_labels[key] as Label).text = items[key]


func _layout_end_window() -> void:
	var vp: Vector2 = _last_responsive_metrics["viewport_size"]
	var width: float = minf(vp.x - float(_last_responsive_metrics["margin"]) * 2.0, END_WINDOW_WIDTH)
	_game_over_box.custom_minimum_size = Vector2(width, 0.0)
	_game_over_columns.vertical = _is_compact_layout()
	var art_w: float = width - 40.0 if _game_over_columns.vertical else roundf(width * END_ART_WIDTH_RATIO)
	_game_over_art_frame.custom_minimum_size = Vector2(art_w, roundf(art_w * 0.6))


func _get_result_popup_width() -> float:
	var vp: Vector2 = _last_responsive_metrics.get("viewport_size", REFERENCE_VIEWPORT_SIZE)
	return minf(vp.x - float(_last_responsive_metrics.get("margin", PANEL_MARGIN)) * 2.0, RESULT_POPUP_WIDTH)


func _create_result_columns(parent: Control) -> BoxContainer:
	var columns: BoxContainer = BoxContainer.new()
	columns.vertical = _is_compact_layout()
	columns.add_theme_constant_override("separation", 24)
	parent.add_child(columns)
	return columns


func _add_result_column(columns: BoxContainer) -> Label:
	var label: Label = _create_label("", MIN_FONT_SIZE, COLOR_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = RESULT_COLUMN_MAX_LINES
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	columns.add_child(label)
	return label


func _create_panel_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	return UiThemeB.create_panel_style(bg_color, border_color, 1, 8, 12.0, 10.0)


func _create_translucent_log_style(
	bg_alpha: float = LOG_COLLAPSED_BG_ALPHA,
	border_alpha: float = 0.90,
	pad_x: float = 10.0,
	pad_y: float = 6.0
) -> StyleBoxFlat:
	return UiThemeB.create_translucent_log_style(bg_alpha, border_alpha, pad_x, pad_y)


func get_log_panel_bg_alpha() -> Dictionary:
	var collapsed_alpha: float = -1.0
	var expanded_alpha: float = -1.0
	if _top_log_bar_box != null and is_instance_valid(_top_log_bar_box):
		var sb_c: StyleBox = _top_log_bar_box.get_theme_stylebox("panel")
		if sb_c is StyleBoxFlat:
			collapsed_alpha = (sb_c as StyleBoxFlat).bg_color.a
	if _right_panel != null and is_instance_valid(_right_panel):
		var sb_e: StyleBox = _right_panel.get_theme_stylebox("panel")
		if sb_e is StyleBoxFlat:
			expanded_alpha = (sb_e as StyleBoxFlat).bg_color.a
	return {
		"collapsed": collapsed_alpha,
		"expanded": expanded_alpha,
	}


func _create_inset_style() -> StyleBoxFlat:
	return UiThemeB.create_inset_style()


func _create_banner_style(accent: Color) -> StyleBoxFlat:
	return UiThemeB.create_banner_style(accent)


func _create_accent_button_style(bg_color: Color) -> StyleBoxFlat:
	return UiThemeB.create_button_style(bg_color, UiThemeB.COLOR_GOLD, 1, 6, 10.0, 5.0)


func _create_label(initial_text: String, font_size: int = 13, color: Color = COLOR_TEXT) -> Label:
	var label: Label = Label.new()
	label.text = initial_text
	var clamped_size: int = maxi(MIN_FONT_SIZE, font_size)
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, clamped_size))
	label.add_theme_color_override("font_color", color)
	_responsive_labels.append({"label": label, "base_size": clamped_size})
	return label


func _create_button(text: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeB.apply_button_theme(button, &"secondary")
	button.pressed.connect(handler)
	_responsive_buttons.append(button)
	return button


# ==============================================================================
# 새 창 디자인 부품 (docs/ui_mockups): 네이비 틀 + 황동 테두리 + 양피지 바탕
# ==============================================================================
func _create_kit_page_style(pad_x: float, pad_y: float) -> StyleBoxFlat:
	return UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, COLOR_BRASS, 2, 5, pad_x, pad_y)


## 공용 글자 확대를 타지 않는 고정 크기 글자. 칸이 좁은 새 창에서 쓴다.
func _create_kit_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
	label.add_theme_color_override("font_color", color)
	return label


func _create_kit_divider() -> UiGlyph:
	var divider: UiGlyph = UiGlyph.make(&"divider", 12.0, COLOR_BRASS)
	divider.custom_minimum_size = Vector2(0.0, 12.0)
	return divider


## 가운데 네이비 제목판. {root, label}을 돌려준다.
func _create_kit_title_plate(glyph: StringName, font_size: int) -> Dictionary:
	var plate: PanelContainer = PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(COLOR_NAVY, COLOR_BRASS, 2, 6, 20.0, 1.0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	plate.add_child(row)
	if glyph != &"":
		row.add_child(UiGlyph.make(glyph, 34.0, UiGlyph.BRASS_LIGHT))
	var label: Label = _create_kit_label("", font_size, COLOR_NAVY_TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(label)
	return {"root": plate, "label": label}


## 새 창 버튼: 양피지(보통)/황동(강조) 조각과 왼쪽 기호. 높이와 글자 크기는 공용 크기 조정에서도 유지된다.
func _apply_kit_button(button: Button, is_gold: bool, height: float, font_size: int, glyph: StringName = &"") -> void:
	button.set_meta("kit_size", Vector2(height, font_size))
	button.custom_minimum_size.y = height
	button.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
	button.clip_text = true
	var side: float = 50.0 if glyph != &"" else 12.0
	for state: Array in [["normal", "button_hover" if is_gold else "button_normal", 1.0], ["hover", "button_hover", 1.06 if is_gold else 1.0], ["pressed", "button_pressed", 1.0], ["disabled", "button_normal", 0.82]]:
		var style: StyleBoxTexture = _create_menu_slice_style("hud/" + str(state[1]), 0.18, 72.0, 72.0, Vector4(side, 3.0, 12.0, 3.0))
		if style == null:
			UiThemeB.apply_button_theme(button, &"gold" if is_gold else &"secondary")
			break
		style.modulate_color = Color(state[2], state[2], state[2])
		button.add_theme_stylebox_override(state[0], style)
	button.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	button.add_theme_color_override("font_hover_color", UiThemeB.COLOR_INK)
	button.add_theme_color_override("font_pressed_color", UiThemeB.COLOR_INK)
	var mark: UiGlyph = button.get_node_or_null("KitGlyph") as UiGlyph
	if mark == null and glyph != &"":
		mark = UiGlyph.make(glyph, KIT_ICON_SIZE, UiThemeB.COLOR_INK)
		mark.name = "KitGlyph"
		mark.anchor_top = 0.5
		mark.anchor_bottom = 0.5
		mark.offset_left = 13.0
		mark.offset_right = 13.0 + KIT_ICON_SIZE
		mark.offset_top = -KIT_ICON_SIZE * 0.5
		mark.offset_bottom = KIT_ICON_SIZE * 0.5
		button.add_child(mark)
	elif mark != null:
		mark.kind = glyph


## 좁은 세로 탭용: 그림을 위에, 글자를 아래에 둔다.
func _stack_kit_button(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBox = button.get_theme_stylebox(state)
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = KIT_ICON_SIZE + 9.0
		style.content_margin_bottom = 10.0
	var mark: Control = button.get_node("KitGlyph") as Control
	mark.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mark.offset_left = -KIT_ICON_SIZE * 0.5
	mark.offset_right = KIT_ICON_SIZE * 0.5
	mark.offset_top = 10.0
	mark.offset_bottom = 10.0 + KIT_ICON_SIZE


## 같은 폭 버튼 한 줄. 버튼은 보통 모양으로 맞춘다.
func _create_kit_button_row(buttons: Array, separation: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", separation + 3)
	for button: Button in buttons:
		_apply_kit_button(button, false, 38.0, 15)
		button.custom_minimum_size.x = 1.0
		row.add_child(button)
	return row


## 글자 왼쪽, 켬/끔 스위치 오른쪽인 버튼.
func _apply_kit_switch(button: Button, is_on: bool) -> void:
	button.set_meta("kit_size", Vector2(34.0, 15.0))
	button.custom_minimum_size.y = 34.0
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	empty.content_margin_left = 4.0
	empty.content_margin_right = 58.0
	for state: String in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	var mark: UiGlyph = button.get_node_or_null("KitSwitch") as UiGlyph
	if mark == null:
		mark = UiGlyph.make(&"switch_off", 34.0, UiThemeB.COLOR_INK)
		mark.name = "KitSwitch"
		mark.anchor_left = 1.0
		mark.anchor_right = 1.0
		mark.anchor_top = 0.5
		mark.anchor_bottom = 0.5
		mark.offset_left = -52.0
		mark.offset_right = -6.0
		mark.offset_top = -12.0
		mark.offset_bottom = 12.0
		button.add_child(mark)
	mark.kind = &"switch_on" if is_on else &"switch_off"


## 황동 채움 + 네이비 홈 + 둥근 황동 손잡이.
func _apply_kit_slider(slider: HSlider) -> void:
	for spec: Array in [["slider", Color(0.45, 0.33, 0.22)], ["grabber_area", Color(0.82, 0.66, 0.36)], ["grabber_area_highlight", Color(0.88, 0.72, 0.42)]]:
		var bar: StyleBoxFlat = StyleBoxFlat.new()
		bar.bg_color = spec[1]
		bar.border_color = Color(0.45, 0.33, 0.14)
		bar.set_border_width_all(1)
		bar.set_corner_radius_all(5)
		bar.content_margin_top = 5.0
		bar.content_margin_bottom = 5.0
		slider.add_theme_stylebox_override(spec[0], bar)
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 0.72, 0.90, 0.99])
	gradient.colors = PackedColorArray([UiGlyph.BRASS_LIGHT, Color(0.82, 0.66, 0.36), Color(0.45, 0.33, 0.14), Color(0.45, 0.33, 0.14), Color(0.45, 0.33, 0.14, 0.0)])
	var knob: GradientTexture2D = GradientTexture2D.new()
	knob.gradient = gradient
	knob.width = 24
	knob.height = 24
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	for icon_name: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon_name, knob)


## 창틀 오른쪽 위 모서리에 걸치는 둥근 닫기 버튼.
func _add_round_close_button(panel: PanelContainer, handler: Callable, tooltip: String = "닫기") -> Button:
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	var btn: Button = Button.new()
	btn.name = "CornerCloseButton"
	btn.tooltip_text = tooltip
	for state: Array in [["normal", UiThemeB.COLOR_CREAM], ["hover", UiThemeB.COLOR_GOLD_SOFT], ["pressed", UiThemeB.COLOR_SAND_DEEP]]:
		btn.add_theme_stylebox_override(state[0], UiThemeB.create_panel_style(state[1], COLOR_BRASS, 3, 18, 0.0, 0.0))
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.offset_left = -20.0
	btn.offset_right = 16.0
	btn.offset_top = -18.0
	btn.offset_bottom = 18.0
	btn.pressed.connect(handler)
	holder.add_child(btn)
	var mark: UiGlyph = UiGlyph.make(&"close", 16.0, UiThemeB.COLOR_INK)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	btn.add_child(mark)
	return btn


## V2-03: 팝업 우측 상단의 작은 X 버튼. 헤더 행(HBoxContainer)에는 마지막 칸으로, PanelContainer에는 우상단에 겹쳐 배치한다.
## 게임오버·강제 이벤트 모달은 입력 잠금 규칙상 닫을 수 없어야 하므로 붙이지 않는다.
func _add_corner_close_button(parent: Container, handler: Callable, tooltip: String = "닫기") -> Button:
	var btn: Button = Button.new()
	btn.name = "CornerCloseButton"
	btn.text = "✕"
	btn.tooltip_text = tooltip
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if parent is PanelContainer else Control.SIZE_SHRINK_CENTER
	UiThemeB.apply_button_theme(btn, &"pill")
	btn.custom_minimum_size = CORNER_CLOSE_BUTTON_SIZE
	btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	btn.pressed.connect(handler)
	parent.add_child(btn)
	return btn


func _create_vital_bar_row(
	initial_text: String,
	initial_value: float,
	max_value: float,
	min_value: float = 0.0,
	vital_key: String = "",
	is_inverse: bool = false
) -> Dictionary:
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(0.0, 20.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vital_bar_holders.append(holder)

	var bar: ProgressBar = ProgressBar.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.min_value = min_value
	bar.max_value = max_value
	bar.value = clampf(initial_value, min_value, max_value)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _create_bar_bg_style())
	bar.add_theme_stylebox_override("fill", _create_bar_fill_style(COLOR_OK))
	holder.add_child(bar)

	# GDD v0.3.3 철권식 아이템 사용 전 예상 변화량 반투명 오버레이 세그먼트
	var preview_rect: ColorRect = ColorRect.new()
	preview_rect.name = "PreviewOverlay"
	preview_rect.anchor_left = 0.0
	preview_rect.anchor_right = 0.0
	preview_rect.anchor_top = 0.0
	preview_rect.anchor_bottom = 1.0
	preview_rect.offset_left = 0.0
	preview_rect.offset_right = 0.0
	preview_rect.offset_top = 1.0
	preview_rect.offset_bottom = -1.0
	preview_rect.color = COLOR_PREVIEW_GAIN
	preview_rect.visible = false
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(preview_rect)

	var overlay_label: Label = _create_label(initial_text, 11, COLOR_TEXT)
	overlay_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_label.add_theme_color_override("font_shadow_color", Color(0.98, 0.96, 0.92, 0.86))
	overlay_label.add_theme_constant_override("shadow_offset_x", 1)
	overlay_label.add_theme_constant_override("shadow_offset_y", 1)
	holder.add_child(overlay_label)

	var entry: Dictionary = {
		"container": holder,
		"bar": bar,
		"label": overlay_label,
		"preview": preview_rect,
		"inverse": is_inverse,
		"key": vital_key,
	}
	if not vital_key.is_empty():
		_vital_bar_entries[vital_key] = entry
		_base_vital_texts[vital_key] = initial_text
	return entry


func _create_bar_bg_style() -> StyleBoxFlat:
	return UiThemeB.create_bar_bg_style()


func _create_bar_fill_style(fill_color: Color) -> StyleBoxFlat:
	return UiThemeB.create_bar_fill_style(fill_color)


func _get_current_ap() -> int:
	if _game_state == null or not is_instance_valid(_game_state):
		return 0
	var ap_v: Variant = _game_state.get("current_ap")
	return int(ap_v) if ap_v != null else 0


func _set_controls_enabled(has_state: bool, card_count: int, is_alive: bool = true) -> void:
	if not _ui_built:
		return
	var is_victory: bool = _is_player_victory() if has_state else false
	var interactive: bool = has_state and is_alive and not is_victory
	var event_locked: bool = has_pending_map_event()
	var combat_locked: bool = is_manual_combat_active()
	var modal_locked: bool = event_locked or combat_locked
	var action_interactive: bool = interactive and not modal_locked
	if _add_one_button != null:
		_add_one_button.disabled = not action_interactive
	if _add_five_button != null:
		_add_five_button.disabled = not action_interactive
	if _fill_over_limit_button != null:
		_fill_over_limit_button.disabled = not action_interactive
	if _remove_one_button != null:
		_remove_one_button.disabled = (not action_interactive) or (card_count <= 0)
	if _clear_cards_button != null:
		_clear_cards_button.disabled = (not action_interactive) or (card_count <= 0)
	var has_usable: bool = not _usable_card_entries.is_empty() if _ui_built else _has_usable_card()
	if _usable_card_selector != null:
		_usable_card_selector.disabled = (not action_interactive) or (not has_usable)
	if _use_item_button != null:
		_use_item_button.disabled = (not action_interactive) or (not has_usable)
	if _backpack_button != null:
		_backpack_button.disabled = not action_interactive
	if not interactive:
		close_action_info()
	if _dock_end_turn_button != null:
		_dock_end_turn_button.disabled = not action_interactive
	if _test_combat_button != null:
		_test_combat_button.disabled = not action_interactive
	if _save_button != null:
		_save_button.disabled = not action_interactive
	if _load_button != null:
		_load_button.disabled = not action_interactive
	if _save_mode_button != null:
		_save_mode_button.disabled = not action_interactive
	if _game_mode_button != null:
		_game_mode_button.disabled = not action_interactive
	_refresh_survival_action_buttons(action_interactive)
	_update_board_side_panels_visibility()
	_refresh_tile_action_buttons()
	var can_choose_event: bool = interactive and event_locked
	_refresh_event_choice_buttons(can_choose_event)
	_sync_map_interaction_lock()
	if is_backpack_modal_open():
		_refresh_backpack_preview_and_action()


func _get_current_player_coord() -> Vector2i:
	if _foraging_system != null and _foraging_system.has_method("get_hex_grid"):
		var g: Variant = _foraging_system.call("get_hex_grid")
		if g != null:
			var p: Variant = g.get("player_coord")
			if p is Vector2i:
				return p as Vector2i
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		var g2: Variant = _hex_map_view.get("grid")
		if g2 != null:
			var p2: Variant = g2.get("player_coord")
			if p2 is Vector2i:
				return p2 as Vector2i
	return Vector2i.ZERO


func _format_survival_block_reason(reason: StringName) -> String:
	if reason.is_empty():
		return _tr("ui.reason.ok", "가능")
	return _tr("ui.reason.%s" % reason, String(reason))


func _refresh_survival_action_buttons(action_interactive: bool) -> void:
	if not _ui_built or _wash_button == null or _campfire_button == null:
		return
	if _game_state != null:
		_refresh_tent_button(action_interactive)
	_refresh_action_states(action_interactive)
	_layout_action_bar()
	_refresh_action_info()


func _refresh_action_states(action_interactive: bool) -> void:
	_refresh_action_row_texts()
	_refresh_menu_button()
	var crossing: Dictionary = _get_cross_target()["crossing"]
	var on_trap: bool = _is_on_own_trap()
	var on_campfire: bool = _is_on_campfire()
	var special: StringName = _get_current_special()
	# 채집·채수·모닥불은 늘 나온다. 씻기(trigger_wash)는 규칙만 남겨 두고 내지 않는다
	for action_id: String in ["forage", "collect_water", "campfire"]:
		_set_action_shown(action_id, true)
	_set_action_shown("cross", not crossing.is_empty())
	for action_id: String in CAMPFIRE_ACTIONS:
		_set_action_shown(action_id, on_campfire)
	_set_action_shown("burn_nest", _is_on_nest())
	_set_action_shown("overtime", _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("use_overtime"))
	_set_action_shown("trade", not _get_current_trader().is_empty())
	_set_action_shown("deep_search", SpecialTiles.can_deep_search(special))
	_set_action_shown("radio", special == SpecialTiles.RADIO)
	_set_action_shown("research", special == SpecialTiles.LAB)
	_set_action_shown("trap", _game_state != null and is_instance_valid(_game_state) and (on_trap or int(_game_state.call("count_cards_by_id", TRAP_ITEM_ID)) > 0))
	if not action_interactive:
		var locked_reason: StringName = &"pending_map_event" if has_pending_map_event() else (&"in_combat" if is_manual_combat_active() else &"player_dead")
		for action_id: String in _action_rows:
			_set_action_row_state(action_id, locked_reason)
		if _survival_action_hint_label != null:
			if has_pending_map_event():
				_survival_action_hint_label.text = _tr("ui.warning.event_locked", "이벤트 선택 완료 전까지 행동 잠금")
				_survival_action_hint_label.add_theme_color_override("font_color", COLOR_CAUTION)
			else:
				_survival_action_hint_label.text = "채수/모닥불: 비활성"
				_survival_action_hint_label.add_theme_color_override("font_color", COLOR_MUTED)
		return

	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	var forage_reason: StringName = &"" # 맵 연결은 실행할 때 확인한다
	var wash_reason: StringName = &"missing_foraging_system"
	var collect_reason: StringName = &"missing_foraging_system"
	var camp_reason: StringName = &"missing_foraging_system"
	var coord: Vector2i = _get_current_player_coord()
	if foraging != null:
		if foraging.has_method("get_forage_block_reason"):
			forage_reason = StringName(foraging.call("get_forage_block_reason", coord, true, true, _game_state))
		if foraging.has_method("get_wash_block_reason"):
			wash_reason = StringName(foraging.call("get_wash_block_reason", coord, _game_state, 1))
		if foraging.has_method("get_collect_water_block_reason"):
			collect_reason = StringName(foraging.call("get_collect_water_block_reason", coord, _game_state, 1))
		if foraging.has_method("get_campfire_block_reason"):
			camp_reason = StringName(foraging.call("get_campfire_block_reason", _game_state, 1))
	elif _game_state != null and is_instance_valid(_game_state):
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			var temp_f: RefCounted = foraging_script.new(null, _game_state, -1) as RefCounted
			if temp_f != null and temp_f.has_method("get_campfire_block_reason"):
				camp_reason = StringName(temp_f.call("get_campfire_block_reason", _game_state, 1))

	var has_ap: bool = _get_current_ap() > 0
	if not has_ap:
		if forage_reason.is_empty():
			forage_reason = &"insufficient_ap"
		if wash_reason.is_empty():
			wash_reason = &"insufficient_ap"

	_set_action_row_state("forage", forage_reason)
	_set_action_row_state("wash", wash_reason)
	_set_action_row_state("collect_water", collect_reason)
	_set_action_row_state("campfire", camp_reason)
	if on_campfire:
		for action_id: String in CAMPFIRE_ACTIONS:
			_set_action_row_state(action_id, _get_campfire_recipe_block_reason(action_id))
	if is_action_shown("trap"):
		_set_action_row_state("trap", &"" if on_trap else get_place_trap_block_reason())
	if is_action_shown("overtime"):
		_set_action_row_state("overtime", _game_state.call("get_overtime_block_reason"))
	if is_action_shown("burn_nest"):
		_set_action_row_state("burn_nest", NestSystem.get_burn_block_reason(_resolve_active_hex_grid(), _game_state))
	if is_action_shown("trade"):
		_set_action_row_state("trade", &"")
	if is_action_shown("deep_search") and foraging != null:
		_set_action_row_state("deep_search", foraging.call("get_deep_search_block_reason", coord, _game_state))
	if is_action_shown("radio"):
		_set_action_row_state("radio", SpecialTiles.get_radio_block_reason(_resolve_active_hex_grid(), _game_state))
	if is_action_shown("research"): # 재료가 모자라도 눌러서 무엇이 필요한지 볼 수 있다
		_set_action_row_state("research", &"")
		if not EndingSystem.has_research_materials(_game_state):
			_action_rows["research"]["reason"] = _format_survival_block_reason(&"missing_materials")
	if not crossing.is_empty():
		_set_action_row_state("cross", _get_cross_block_reason(crossing))
	var collect_hint: String = _format_survival_block_reason(collect_reason)
	var camp_hint: String = _format_survival_block_reason(camp_reason)
	if _survival_action_hint_label != null:
		if not has_ap and not camp_reason.is_empty() and not collect_reason.is_empty():
			_survival_action_hint_label.text = "행동력 0 — [턴종료] 또는 [배낭] 이용"
			_survival_action_hint_label.add_theme_color_override("font_color", COLOR_WARN)
		else:
			_survival_action_hint_label.text = "채수:%s · 모닥불:%s" % [collect_hint, camp_hint]
			var any_ready: bool = collect_reason.is_empty() or camp_reason.is_empty()
			_survival_action_hint_label.add_theme_color_override("font_color", COLOR_OK if any_ready else COLOR_MUTED)


# ==============================================================================
# 표시 갱신
# ==============================================================================
func _update_day_display(day_value: int) -> void:
	if _day_label == null:
		return
	var is_endless: bool = _is_endless_game_mode()
	if is_endless:
		_day_label.text = _tr("ui.top.day_endless", "%d", [day_value])
	else:
		var target_days: int = _get_target_survival_days()
		_day_label.text = _tr("ui.top.day", "%d / %d", [day_value, target_days])
	_day_label.add_theme_color_override("font_color", _navy_ink(COLOR_OK if _is_player_victory() else COLOR_TEXT))
	_refresh_day_phase_badge(day_value)


func _refresh_day_phase_badge(day_override: int = -1) -> void:
	if _day_phase_label == null:
		return
	var cur_day: int = day_override if day_override > 0 else (int(_game_state.get("day")) if (_game_state != null and is_instance_valid(_game_state) and _game_state.get("day") != null) else 1)
	var phase_id: String = "morning"
	var phase_ko: String = "아침"
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_day_time_phase"):
		var ph: Dictionary = _game_state.call("get_day_time_phase") as Dictionary
		phase_id = str(ph.get("id", "morning"))
		phase_ko = str(ph.get("ko", "아침"))
	_day_phase_label.text = _tr("ui.phase.%s" % phase_id, phase_ko)


## 현재 일차 기준 난이도 스케일링 및 다음 날 위기 예고 요약 딕셔너리를 반환한다.
func get_current_threat_forecast(day_override: int = -1) -> Dictionary:
	var cur_day: int = day_override
	if cur_day <= 0:
		if _game_state != null and is_instance_valid(_game_state) and _game_state.get("day") != null:
			cur_day = maxi(1, int(_game_state.get("day")))
		else:
			cur_day = 1

	var day_scaling: Dictionary = {
		"day": cur_day,
		"tier": &"calm",
		"tier_label": "평온",
		"flee_decay_penalty": 0,
		"event_chance_bonus": 0.0,
		"noise_trap_weight_bonus": 0,
	}
	var base_event_chance: float = 0.25
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script != null and foraging_script.has_method("get_day_scaling"):
		day_scaling = foraging_script.call("get_day_scaling", cur_day) as Dictionary
	var effective_event_chance: float = clampf(base_event_chance + float(day_scaling.get("event_chance_bonus", 0.0)), 0.0, 1.0)
	if _foraging_system != null and _foraging_system.has_method("get_effective_map_event_chance"):
		effective_event_chance = float(_foraging_system.call("get_effective_map_event_chance", base_event_chance, cur_day))

	var combat_scaling: Dictionary = {
		"day": cur_day,
		"threat_level": &"low",
		"threat_label": "낮음",
		"hp_bonus": 0,
		"attack_bonus": 0,
	}
	var combat_script: Variant = load(DICE_COMBAT_SCRIPT_PATH)
	if combat_script != null and combat_script.has_method("get_day_combat_scaling"):
		combat_scaling = combat_script.call("get_day_combat_scaling", cur_day) as Dictionary

	var tier: StringName = StringName(day_scaling.get("tier", &"calm"))
	var tier_label: String = str(day_scaling.get("tier_label", "평온"))
	var threat_level: StringName = StringName(combat_scaling.get("threat_level", &"low"))
	var threat_label: String = str(combat_scaling.get("threat_label", "낮음"))
	var flee_decay_penalty: int = int(day_scaling.get("flee_decay_penalty", 0))
	var event_pct: int = int(round(effective_event_chance * 100.0))
	var enemy_hp_bonus: int = int(combat_scaling.get("hp_bonus", 0))
	var enemy_atk_bonus: int = int(combat_scaling.get("attack_bonus", 0))

	var target_days: int = _get_target_survival_days()
	var next_day_warning: String = ""
	var has_crisis_api: bool = _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_crisis")
	var crisis: Dictionary = CrisisSystem.get_crisis(_game_state, cur_day) if has_crisis_api else {}
	var forecast: Dictionary = CrisisSystem.get_forecast(_game_state, cur_day) if has_crisis_api else {}
	if not crisis.is_empty():
		next_day_warning = "%s · %s" % [_format_crisis_line(crisis), _format_crisis_line(forecast)] if bool(crisis["active"]) and not forecast.is_empty() else _format_crisis_line(crisis)
	elif cur_day < target_days:
		next_day_warning = _format_next_day_warning(cur_day + 1, tier, combat_scaling)

	var enemy_mod_text: String = "적 기본"
	if enemy_hp_bonus > 0 and enemy_atk_bonus > 0:
		enemy_mod_text = "적 HP+%d ATK+%d" % [enemy_hp_bonus, enemy_atk_bonus]
	elif enemy_hp_bonus > 0:
		enemy_mod_text = "적 HP+%d" % enemy_hp_bonus
	var has_multiplier: bool = _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_enemy_stat_multiplier")
	var threat_mult: float = float(_game_state.call("get_enemy_stat_multiplier", "enemy_hp_pct", cur_day)) if has_multiplier else 1.0
	if has_multiplier and next_day_warning.is_empty() and cur_day < target_days:
		var next_mult: float = float(_game_state.call("get_enemy_stat_multiplier", "enemy_hp_pct", cur_day + 1))
		if next_mult > threat_mult:
			next_day_warning = "예고: 내일(%d일차)부터 적 체력·공격 x%.2f" % [cur_day + 1, next_mult]
	if not is_equal_approx(threat_mult, 1.0):
		enemy_mod_text += " (x%s)" % String.num(threat_mult, 2)

	var short_summary: String = "이벤트 %d%% · %s" % [event_pct, enemy_mod_text]
	var forecast_text: String = short_summary if next_day_warning.is_empty() else "%s\n%s" % [short_summary, next_day_warning]

	return {
		"day": cur_day,
		"tier": tier,
		"tier_label": tier_label,
		"threat_level": threat_level,
		"threat_label": threat_label,
		"flee_decay_penalty": flee_decay_penalty,
		"event_chance": effective_event_chance,
		"event_chance_percent": event_pct,
		"enemy_hp_bonus": enemy_hp_bonus,
		"enemy_attack_bonus": enemy_atk_bonus,
		"next_day_warning": next_day_warning,
		"short_summary": short_summary,
		"forecast": forecast_text,
	}


## 내일 위협 단계가 바뀌거나 적이 강해지면 알리는 문장. 바뀌는 것이 없으면 빈 글.
func _format_next_day_warning(next_day: int, tier: StringName, combat_scaling: Dictionary) -> String:
	var next_enemy: Dictionary = DiceCombat.get_day_combat_scaling(next_day)
	var enemy_text: String = "적 HP+%d 공격+%d" % [int(next_enemy["hp_bonus"]), int(next_enemy["attack_bonus"])]
	var next_scaling: Dictionary = ForagingSystem.get_day_scaling(next_day)
	if next_scaling["tier"] != tier:
		return "예고: 내일(%d일차) %s 진입 (%s)" % [next_day, next_scaling["tier_label"], enemy_text]
	if int(next_enemy["hp_bonus"]) != int(combat_scaling["hp_bonus"]) or int(next_enemy["attack_bonus"]) != int(combat_scaling["attack_bonus"]):
		return "예고: 내일(%d일차)부터 %s" % [next_day, enemy_text]
	return ""


func _update_threat_forecast_display(day_value: int = -1, has_state: bool = true) -> void:
	if not _ui_built or _threat_level_label == null or _threat_forecast_label == null:
		return
	if not has_state:
		if _threat_box != null:
			_threat_box.add_theme_stylebox_override("panel", _create_inset_style())
		_threat_level_label.text = _tr("ui.threat.disconnected", "위협: -")
		_threat_level_label.add_theme_color_override("font_color", COLOR_MUTED)
		_threat_forecast_label.text = "GameState 미연결"
		_threat_forecast_label.add_theme_color_override("font_color", COLOR_MUTED)
		return

	var fc: Dictionary = get_current_threat_forecast(day_value)
	var tier: StringName = StringName(fc.get("tier", &"calm"))
	var accent: Color = COLOR_OK
	if tier == &"crisis":
		accent = COLOR_WARN
	elif tier == &"alert":
		accent = COLOR_CAUTION

	if _threat_box != null:
		_threat_box.add_theme_stylebox_override("panel", _create_banner_style(accent))
	_threat_level_label.text = "위협: %s" % str(fc.get("tier_label", "평온"))
	_threat_level_label.add_theme_color_override("font_color", accent)
	_threat_forecast_label.text = str(fc.get("forecast", ""))
	var has_warning: bool = not str(fc.get("next_day_warning", "")).is_empty()
	_threat_forecast_label.add_theme_color_override("font_color", _navy_ink(COLOR_CAUTION if has_warning else COLOR_TEXT))


func _update_ap_display(current_ap: int, max_ap: int) -> void:
	if _ap_label == null:
		return
	_ap_label.text = "행동력 %d / %d" % [current_ap, max_ap]
	if current_ap <= 0:
		_ap_label.add_theme_color_override("font_color", COLOR_WARN)
	elif current_ap == 1:
		_ap_label.add_theme_color_override("font_color", COLOR_CAUTION)
	else:
		_ap_label.add_theme_color_override("font_color", COLOR_OK)
	if _ribbon_ap_label != null:
		_ribbon_ap_label.text = "%d/%d AP" % [current_ap, max_ap]
		_dock_ap_label.text = _ribbon_ap_label.text
		_ribbon_ap_label.add_theme_color_override("font_color", COLOR_WARN if current_ap <= 0 else COLOR_TEXT)
	_refresh_day_phase_badge()
	_refresh_end_turn_prompt(current_ap)


## 행동력이 0이면 하단 턴 종료 버튼의 색을 바꾸고 천천히 깜빡여 다음 날로 넘어갈 때임을 알린다.
func _refresh_end_turn_prompt(current_ap: int = _get_current_ap()) -> void:
	if _dock_end_turn_button == null:
		return
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var is_spent: bool = has_state and current_ap <= 0 and _is_player_alive() and not _is_player_victory()
	_dock_end_turn_label.text = _tr("ui.end_turn.float", "다음 날로") if is_spent else _tr("ui.end_turn.badge", "턴 종료")
	if is_end_turn_confirm_visible():
		if current_ap <= 0 or _dock_end_turn_button.disabled or is_main_menu_open() or _is_any_book_modal_open() or has_pending_map_event():
			_end_turn_confirm_layer.visible = false # 남은 행동력이 없거나 다른 창이 열리면 팝업은 할 일이 끝났다
		else:
			_refresh_end_turn_confirm(current_ap)
			_dock_end_turn_label.text += " ▲"
	if is_spent != is_end_turn_highlighted():
		_dock_ap_tween = _set_button_blink(_dock_end_turn_button, is_spent, _dock_ap_tween)


## 하단 버튼의 색을 바꾸고 천천히 깜빡인다. 연출을 끈 설정이면 색만 바꾼다.
func _set_button_blink(button: Button, is_on: bool, old_tween: Tween) -> Tween:
	if old_tween != null:
		old_tween.kill()
	button.self_modulate = AP_SPENT_TINT if is_on else Color.WHITE
	if not is_on or not is_inside_tree() or not _can_play_motion():
		return null
	var tween: Tween = create_tween().set_loops()
	tween.tween_property(button, "self_modulate", Color.WHITE, 0.7)
	tween.tween_property(button, "self_modulate", AP_SPENT_TINT, 0.7)
	return tween


func is_end_turn_highlighted() -> bool:
	return _dock_ap_tween != null or _dock_end_turn_button.self_modulate == AP_SPENT_TINT


## 옆의 세 버튼과 구분되도록 황금 명패를 쓴다.
func _layout_dock_end_turn_button(height: float, font_size: int) -> void:
	_dock_end_turn_button.custom_minimum_size.y = height
	_dock_ap_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size + 4))
	_dock_end_turn_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(font_size * 0.8)))
	for state: Array in [["normal", "button_hover", 1.0], ["hover", "button_hover", 1.08], ["pressed", "button_pressed", 1.0], ["disabled", "button_hover", 0.75]]:
		var style: StyleBoxTexture = _create_menu_slice_style("hud/" + str(state[1]), 0.22, 72.0, 72.0, Vector4(12.0, 4.0, 12.0, 4.0))
		if style == null:
			UiThemeB.apply_button_theme(_dock_end_turn_button, &"gold")
			return
		style.modulate_color = Color(state[2], state[2], state[2])
		_dock_end_turn_button.add_theme_stylebox_override(state[0], style)


func _update_vitals_display(vitals: Dictionary) -> void:
	if not _ui_built:
		return

	var hp_val: int = int(vitals.get("hp", 0))
	var max_hp_val: int = maxi(1, int(vitals.get("max_hp", 100)))
	var max_stress_val: int = maxi(1, int(vitals.get("max_stress", 100)))
	var sanity_val: int = GameStateScript.to_sanity(int(vitals.get("stress", 0)), max_stress_val)
	var hunger_val: int = int(vitals.get("hunger", 0))
	var max_hunger_val: int = maxi(1, int(vitals.get("max_hunger", 100)))
	var thirst_val: int = int(vitals.get("thirst", 0))
	var max_thirst_val: int = maxi(1, int(vitals.get("max_thirst", 100)))
	var infection_val: int = int(vitals.get("infection", 0))
	var outdoor_temp_val: float = float(vitals.get("outdoor_temp", 20.0))
	var body_temp_val: float = float(vitals.get("body_temp", 36.5))

	var hp_color: Color = get_vital_bar_color(float(hp_val), float(max_hp_val), false)
	var hunger_color: Color = get_vital_bar_color(float(hunger_val), float(max_hunger_val), false)
	var thirst_color: Color = get_vital_bar_color(float(thirst_val), float(max_thirst_val), false)
	var stress_color: Color = get_vital_bar_color(float(sanity_val), float(max_stress_val), false)
	var infection_color: Color = get_infection_color(infection_val)
	var body_temp_color: Color = get_body_temp_color(body_temp_val)
	var is_cold_wave: bool = _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("is_cold_wave_active") and bool(_game_state.call("is_cold_wave_active"))
	var outdoor_color: Color = COLOR_COLD_WAVE if is_cold_wave else (COLOR_WARN if outdoor_temp_val <= 0.0 else (COLOR_CAUTION if outdoor_temp_val <= 10.0 else COLOR_OK))

	var hp_text: String = "체력 %d/%d" % [hp_val, max_hp_val]
	var hunger_text: String = "허기 %d/%d" % [hunger_val, max_hunger_val]
	var thirst_text: String = "갈증 %d/%d" % [thirst_val, max_thirst_val]
	var stress_text: String = "정신력 %d/%d" % [sanity_val, max_stress_val]
	var infection_text: String = "감염 %d/100" % infection_val
	var body_temp_text: String = "체온 %.1f℃" % body_temp_val

	_base_vital_texts["hp"] = hp_text
	_base_vital_texts["hunger"] = hunger_text
	_base_vital_texts["thirst"] = thirst_text
	_base_vital_texts["stress"] = stress_text
	_base_vital_texts["infection"] = infection_text
	_base_vital_texts["body_temp"] = body_temp_text

	_apply_vital_bar(_hp_bar, _hp_label, hp_text, float(hp_val), float(max_hp_val), hp_color)
	_apply_vital_bar(_hunger_bar, _hunger_label, hunger_text, float(hunger_val), float(max_hunger_val), hunger_color)
	_apply_vital_bar(_thirst_bar, _thirst_label, thirst_text, float(thirst_val), float(max_thirst_val), thirst_color)
	_apply_vital_bar(_stress_bar, _stress_label, stress_text, float(sanity_val), float(max_stress_val), stress_color)
	_apply_vital_bar(_infection_bar, _infection_label, infection_text, float(infection_val), 100.0, infection_color)
	_apply_vital_bar(_body_temp_bar, _body_temp_label, body_temp_text, body_temp_val, 42.0, body_temp_color, 30.0)
	_set_ribbon_value("hp", hp_val, max_hp_val)
	_set_ribbon_value("hunger", hunger_val, max_hunger_val)
	_set_ribbon_value("thirst", thirst_val, max_thirst_val)
	_set_ribbon_value("stress", sanity_val, max_stress_val)
	_set_ribbon_value("infection", infection_val, 100)
	_set_ribbon_body_temp(body_temp_val)
	_log_infection_stage_change(infection_val)
	_log_food_poisoning_change()
	_refresh_visible_vital_previews()
	_refresh_condition_cards(vitals)

	if not _active_vital_preview.is_empty():
		set_vital_preview(_active_vital_preview.duplicate(true), _active_stat_preview.duplicate(true))

	if _outdoor_temp_label != null:
		_outdoor_temp_label.text = "외기 %.1f℃" % outdoor_temp_val
		_outdoor_temp_label.add_theme_color_override("font_color", outdoor_color)
	if _top_temp_label != null:
		# 한파 동안에는 "외기" 대신 눈송이를 붙인다. 폭이 늘지 않아 옆의 흔적 글자가 잘리지 않는다
		_top_temp_label.text = "%.1f℃" % outdoor_temp_val if is_cold_wave else _tr("ui.top.outdoor", "외기 %.1f℃", [outdoor_temp_val])
		_top_temp_label.add_theme_color_override("font_color", _navy_ink(outdoor_color))
	if _top_snow_icon != null:
		_top_snow_icon.visible = is_cold_wave
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and "is_freezing" in _hex_map_view:
		_hex_map_view.set("is_freezing", body_temp_val <= CRITICAL_BODY_TEMP_LOW)

	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var alive: bool = _is_player_alive() if has_state else true
	_update_alive_display(alive, has_state)
	var card_count: int = int(_game_state.call("get_card_count")) if (has_state and _game_state.has_method("get_card_count")) else 0
	_set_controls_enabled(has_state, card_count, alive)

	if has_state and alive and not _is_player_victory():
		check_and_show_death_warning(false)
		_show_growth_notice.call_deferred() # 이어서 창이 열리면 닫힌 뒤로 미룬다
		_show_relic_fanfare.call_deferred()
	else:
		dismiss_death_warning()
	_refresh_first_guide.call_deferred()


func _apply_vital_bar(
	bar: ProgressBar,
	label: Label,
	text: String,
	value: float,
	max_value: float,
	bar_color: Color,
	min_value: float = 0.0
) -> void:
	if bar != null:
		bar.min_value = min_value
		bar.max_value = max_value
		bar.value = clampf(value, min_value, max_value)
		bar.add_theme_stylebox_override("fill", _create_bar_fill_style(bar_color))
	if label != null:
		label.text = text
		label.add_theme_color_override("font_color", COLOR_TEXT if bar_color == COLOR_OK else bar_color)


# ==============================================================================
# GDD v0.3.3 철권식 아이템 사용 전 예상 변화량(바이탈·스탯) 반투명 오버레이 미리보기
# ==============================================================================
func get_active_vital_preview() -> Dictionary:
	return {
		"vitals": _active_vital_preview.duplicate(true),
		"stats": _active_stat_preview.duplicate(true),
	}


func clear_vital_preview() -> void:
	_active_vital_preview.clear()
	_active_stat_preview.clear()
	if not _ui_built:
		return
	for key: Variant in _vital_bar_entries.keys():
		var entry: Dictionary = _vital_bar_entries[key] as Dictionary
		var prev_rect: ColorRect = entry.get("preview", null) as ColorRect
		if prev_rect != null and is_instance_valid(prev_rect):
			prev_rect.visible = false
			prev_rect.anchor_left = 0.0
			prev_rect.anchor_right = 0.0
		var lbl: Label = entry.get("label", null) as Label
		var base_txt: String = str(_base_vital_texts.get(str(key), ""))
		if lbl != null and is_instance_valid(lbl) and not base_txt.is_empty():
			lbl.text = base_txt
	_refresh_visible_vital_previews()
	_update_stats_display()


## 상단 리본에 적용 전 예상 변화를 반투명으로 겹쳐 표시한다.
func _refresh_visible_vital_previews() -> void:
	for ribbon_key: String in _ribbon_cells:
		_refresh_ribbon_delta(ribbon_key)


func _apply_preview_overlay(bar: ProgressBar, rect: ColorRect, delta: float, is_inverse: bool) -> void:
	var span: float = maxf(1.0, bar.max_value - bar.min_value)
	var cur_ratio: float = bar.ratio
	var target_ratio: float = (clampf(bar.value + delta, bar.min_value, bar.max_value) - bar.min_value) / span
	rect.anchor_left = minf(cur_ratio, target_ratio)
	rect.anchor_right = maxf(cur_ratio, target_ratio)
	rect.color = COLOR_PREVIEW_GAIN if (delta < 0.0) == is_inverse else COLOR_PREVIEW_LOSS
	rect.visible = absf(target_ratio - cur_ratio) > 0.001


func set_vital_preview(vital_deltas: Dictionary, stat_deltas: Dictionary = {}) -> Dictionary:
	_active_vital_preview = vital_deltas.duplicate(true)
	_active_stat_preview = stat_deltas.duplicate(true)
	var applied: Dictionary = {}
	if not _ui_built:
		return applied

	for key_v: Variant in _vital_bar_entries.keys():
		var key: String = str(key_v)
		var entry: Dictionary = _vital_bar_entries[key_v] as Dictionary
		var bar: ProgressBar = entry.get("bar", null) as ProgressBar
		var prev_rect: ColorRect = entry.get("preview", null) as ColorRect
		var lbl: Label = entry.get("label", null) as Label
		var is_inverse: bool = bool(entry.get("inverse", false))
		var base_txt: String = str(_base_vital_texts.get(key, lbl.text if lbl != null else ""))

		var delta: float = _get_display_delta(vital_deltas, key)
		if bar == null or prev_rect == null or is_zero_approx(delta):
			if prev_rect != null and is_instance_valid(prev_rect):
				prev_rect.visible = false
			if lbl != null and is_instance_valid(lbl) and not base_txt.is_empty():
				lbl.text = base_txt
			continue

		var span: float = maxf(0.001, bar.max_value - bar.min_value)
		var cur_val: float = clampf(bar.value, bar.min_value, bar.max_value)
		var target_val: float = clampf(cur_val + delta, bar.min_value, bar.max_value)
		var cur_ratio: float = clampf((cur_val - bar.min_value) / span, 0.0, 1.0)
		var target_ratio: float = clampf((target_val - bar.min_value) / span, 0.0, 1.0)
		var is_beneficial: bool = (delta < 0.0) if is_inverse else (delta > 0.0)

		prev_rect.anchor_left = minf(cur_ratio, target_ratio)
		prev_rect.anchor_right = maxf(cur_ratio, target_ratio)
		prev_rect.offset_left = 0.0
		prev_rect.offset_right = 0.0
		prev_rect.color = COLOR_PREVIEW_GAIN if is_beneficial else COLOR_PREVIEW_LOSS
		prev_rect.visible = absf(target_ratio - cur_ratio) > 0.001

		var delta_str: String = ("+%d" % int(roundf(delta))) if delta > 0.0 else str(int(roundf(delta)))
		if key == "body_temp":
			delta_str = ("+%.1f" % delta) if delta > 0.0 else ("%.1f" % delta)
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%s (%s)" % [base_txt, delta_str]

		applied[key] = {
			"current": cur_val,
			"target": target_val,
			"delta": delta,
			"beneficial": is_beneficial,
			"visible": prev_rect.visible,
		}

	_refresh_visible_vital_previews()
	_update_stats_display()
	return applied


static func get_vital_bar_color(current: float, maximum: float, inverse: bool = false) -> Color:
	var denom: float = maxf(1.0, maximum)
	var ratio: float = clampf(current / denom, 0.0, 1.0)
	if inverse:
		if ratio >= INVERSE_VITAL_WARN_RATIO:
			return COLOR_WARN
		if ratio >= INVERSE_VITAL_CAUTION_RATIO:
			return COLOR_CAUTION
		return COLOR_OK
	if ratio < VITAL_WARN_RATIO:
		return COLOR_WARN
	if ratio < VITAL_OK_RATIO:
		return COLOR_CAUTION
	return COLOR_OK


## 막대 색과 같은 임계치로 상태 문구([양호, 주의, 위험])를 고른다.
static func get_body_temp_color(body_temp: float) -> Color:
	if body_temp <= CRITICAL_BODY_TEMP_LOW or body_temp >= 38.5:
		return COLOR_WARN
	if body_temp < 35.5 or body_temp > 37.5:
		return COLOR_CAUTION
	return COLOR_OK


func _color_for_low_bad(current: int, maximum: int) -> Color:
	return get_vital_bar_color(float(current), float(maximum), false)


func _color_for_high_bad(current: int, maximum: int) -> Color:
	return get_vital_bar_color(float(current), float(maximum), true)


func format_stat_badge(stat_label: String, detail: Dictionary) -> Dictionary:
	var eff: int = int(detail.get("effective", 2))
	var mod: int = int(detail.get("modifier", 0))
	if mod > 0:
		return {"text": "%s %d▲" % [stat_label, eff], "color": COLOR_OK}
	if mod < 0:
		return {"text": "%s %d▼" % [stat_label, eff], "color": COLOR_WARN}
	return {"text": "%s %d" % [stat_label, eff], "color": COLOR_TEXT}


func _update_stats_display() -> void:
	if not _ui_built or _stat_labels.is_empty():
		return
	var has_state: bool = _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_stat_detail")
	for entry: Dictionary in STAT_DISPLAY_ORDER:
		var stat_key: String = str(entry["key"])
		var stat_name_ko: String = str(entry["label"])
		var label_node: Label = _stat_labels.get(stat_key, null) as Label
		if label_node == null:
			continue
		if not has_state:
			label_node.text = "%s -" % stat_name_ko
			label_node.add_theme_color_override("font_color", COLOR_MUTED)
			continue
		var detail_variant: Variant = _game_state.call("get_stat_detail", stat_key)
		var detail: Dictionary = detail_variant as Dictionary if detail_variant is Dictionary else {}
		var badge: Dictionary = format_stat_badge(stat_name_ko, detail)
		var badge_text: String = str(badge.get("text", stat_name_ko))
		var badge_color: Color = Color(badge.get("color", COLOR_TEXT))
		var preview_delta: int = int(_active_stat_preview.get(stat_key, 0))
		if preview_delta != 0:
			badge_text = "%s (%s)" % [badge_text, _format_signed(preview_delta)]
			badge_color = COLOR_PREVIEW_GAIN if preview_delta > 0 else COLOR_PREVIEW_LOSS
		label_node.text = badge_text
		label_node.add_theme_color_override("font_color", badge_color)
	_refresh_day_badge_stats()
	_refresh_backpack_stats_summary()


func _refresh_day_badge_stats() -> void:
	if _day_badge_stats_row == null or not is_instance_valid(_day_badge_stats_row):
		return
	_clear_container_children(_day_badge_stats_row)
	var changed: Array[Dictionary] = []
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_stat_detail"):
		for entry: Dictionary in STAT_DISPLAY_ORDER:
			var detail: Dictionary = _game_state.call("get_stat_detail", str(entry["key"])) as Dictionary
			if int(detail.get("modifier", 0)) == 0:
				continue
			changed.append({"label": str(entry["label"]).get_slice("(", 0), "detail": detail})
	# 리본 폭을 밀지 않도록 배지는 1개만 둔다: 하나면 그 스탯, 여럿이면 묶어서 보여 주고 내역은 팝오버에 적는다
	if not changed.is_empty():
		_day_badge_stats_row.add_child(_create_stat_delta_badge(changed))
	_day_badge_stats_row.visible = _day_badge_stats_row.get_child_count() > 0
	if _active_effects_toggle_button != null:
		_refresh_effects_title()
	# 배지가 사라지면 패널이 다시 줄어들도록 크기를 재계산한다.
	if _day_phase_badge_panel != null and not style_b_clean_board_layout:
		_day_phase_badge_panel.reset_size()


## 화살표가 그려진 상승/하락 배지. 누르면 보정된 스탯 목록을 보여 준다.
func _create_stat_delta_badge(changed: Array[Dictionary]) -> Control:
	var total: int = 0
	var lines: PackedStringArray = PackedStringArray()
	for item: Dictionary in changed:
		var detail: Dictionary = item["detail"]
		total += int(detail["modifier"])
		lines.append("%s %d (보정 %+d)" % [item["label"], int(detail.get("effective", 2)), int(detail["modifier"])])
		for source_line: String in _format_stat_source_lines(str(detail["stat"])):
			lines.append("   " + source_line)
	var is_up: bool = total > 0
	var color: Color = COLOR_OK if is_up else COLOR_WARN
	var badge: PanelContainer = PanelContainer.new()
	var style: StyleBox = _create_menu_slice_style("hud/delta_up" if is_up else "hud/delta_down", 0.11, 200.0, 90.0, Vector4(22.0, 1.0, 8.0, 1.0))
	badge.add_theme_stylebox_override("panel", style if style != null else UiThemeB.create_pill_style(UiThemeB.COLOR_CREAM, color, 6.0, 1.0))
	var text: String = "%s %d" % [changed[0]["label"], int((changed[0]["detail"] as Dictionary).get("effective", 2))] if changed.size() == 1 else "스탯 %d" % changed.size()
	var label: Label = _create_static_badge_label(text if style != null else text + ("▲" if is_up else "▼"), color)
	label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	badge.add_child(label)
	_register_popover_target("status:stats", badge, func() -> Dictionary: return {
		"icon": _load_cached_item_texture("res://art/ui/icons/icon_%s.png" % ("buff_stat_up" if is_up else "debuff_stat_down")),
		"title": "스탯 보정", "value": "\n".join(lines), "width": 300.0, "desc": "장비·유물·정신력·상태 효과로 바뀐 스탯입니다.",
	})
	return badge


## 매번 다시 만드는 배지용 라벨 (반응형 라벨 목록에 등록하지 않는다)
func _create_static_badge_label(text: String, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	lbl.add_theme_color_override("font_color", color)
	return lbl


## 독립 판정 분해 결과를 최근 로그(최대 6줄 유지)에 한 줄 요약으로 기록한다.
func log_check_result(check_res: Dictionary) -> String:
	var summary_line: String = str(check_res.get("summary_line", "")).strip_edges()
	if summary_line.is_empty():
		var bd: Dictionary = check_res.get("breakdown", {}) as Dictionary
		summary_line = "%s [%s] %d/%d (주사위 %d + %s %d + 도구 %d + 아이템 %d)" % [
			str(check_res.get("label", "판정")),
			"성공" if bool(check_res.get("success", false)) else "실패",
			int(check_res.get("total", 0)),
			int(check_res.get("dc", 0)),
			int(bd.get("die", check_res.get("die", 0))),
			str(bd.get("stat_label", check_res.get("stat", "스탯"))),
			int(bd.get("stat_bonus", check_res.get("stat_bonus", 0))),
			int(bd.get("tool_bonus", check_res.get("tool_bonus", 0))),
			int(bd.get("item_bonus", check_res.get("item_bonus", 0))),
		]
	var success: bool = bool(check_res.get("success", false))
	_append_log("판정", summary_line, COLOR_OK if success else COLOR_WARN)
	return summary_line


func trigger_skill_check(check_type: StringName, options: Dictionary = {}) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("판정", "GameState 없음", COLOR_WARN)
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("판정", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("판정", "클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "reason": &"already_victory"}

	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			foraging = foraging_script.new(null, _game_state, -1) as RefCounted
	if foraging == null or not foraging.has_method("roll_check"):
		return {"ok": false, "reason": &"missing_foraging_system"}

	var res_variant: Variant = foraging.call("roll_check", check_type, options, _game_state)
	if not (res_variant is Dictionary):
		return {"ok": false, "reason": &"invalid_check_result"}
	var res: Dictionary = res_variant as Dictionary
	if bool(res.get("ok", false)):
		log_check_result(res)
	return res


func _update_alive_display(is_alive: bool, has_state: bool) -> void:
	if not _ui_built:
		return
	var show_game_over: bool = has_state and not is_alive
	var show_victory: bool = has_state and is_alive and _is_player_victory()
	var show_banner: bool = show_game_over or show_victory

	if _end_modal_layer != null:
		_end_modal_layer.visible = show_banner
	if _game_over_box != null:
		_game_over_box.visible = show_banner
	if _retry_button != null:
		_retry_button.disabled = not show_banner
		_end_main_menu_button.text = _tr("ui.menu.to_main", "메인 화면으로")

	if show_game_over:
		var run_summary: Dictionary = get_run_summary()
		var end_reason: String = str(run_summary.get("end_reason", "HP 소진"))
		_refresh_end_window(run_summary, COLOR_WARN)
		_game_over_label.text = "게임 오버 · %s" % end_reason
		_retry_button.text = _tr("ui.end.retry", "다시 시작")
		_retry_button.add_theme_stylebox_override("normal", _create_accent_button_style(Color(0.68, 0.20, 0.18, 1.0)))
		_retry_button.add_theme_stylebox_override("hover", _create_accent_button_style(Color(0.80, 0.26, 0.24, 1.0)))
		_retry_button.add_theme_stylebox_override("pressed", _create_accent_button_style(Color(0.54, 0.15, 0.14, 1.0)))
		if _left_panel != null:
			_left_panel.add_theme_stylebox_override("panel", _panel_style_gameover)
	elif show_victory:
		var run_summary: Dictionary = get_run_summary()
		var cur_day: int = int(run_summary.get("day", 1))
		var target_days: int = int(run_summary.get("target_days", _get_target_survival_days()))
		_refresh_end_window(run_summary, COLOR_OK)
		var ending_id: StringName = _game_state.call("get_ending_id")
		if ending_id != EndingSystem.ENDING_SURVIVAL:
			_game_over_label.text = _tr("ui.ending.clear", "엔딩: %s", [_get_ending_title(ending_id)])
		elif _is_endless_game_mode():
			_game_over_label.text = "엔딩 달성! (%d일차)" % cur_day
		else:
			_game_over_label.text = "생존 성공! (%d/%d일)" % [cur_day, target_days]
		_retry_button.text = _tr("ui.end.new_run", "새 회차 시작")
		_retry_button.add_theme_stylebox_override("normal", _create_accent_button_style(Color(0.18, 0.56, 0.30, 1.0)))
		_retry_button.add_theme_stylebox_override("hover", _create_accent_button_style(Color(0.24, 0.68, 0.38, 1.0)))
		_retry_button.add_theme_stylebox_override("pressed", _create_accent_button_style(Color(0.14, 0.44, 0.24, 1.0)))
		if _left_panel != null:
			_left_panel.add_theme_stylebox_override("panel", _panel_style_victory)
	else:
		if _left_panel != null:
			_left_panel.add_theme_stylebox_override("panel", _panel_style_tile_info)


func _is_player_alive() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if _game_state.has_method("is_alive"):
		return bool(_game_state.call("is_alive"))
	return int(_game_state.get("hp")) > 0


func _is_player_victory() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if _game_state.has_method("is_victory"):
		return bool(_game_state.call("is_victory"))
	if _game_state.has_method("has_won"):
		return bool(_game_state.call("has_won"))
	return false


func _get_difficulty_label() -> String:
	return str(_game_state.call("get_difficulty_label")) if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_difficulty_label") else "보통"


func _get_target_survival_days() -> int:
	if _game_state != null and is_instance_valid(_game_state):
		var target_val: Variant = _game_state.get("target_survival_days")
		if target_val != null and int(target_val) > 0:
			return int(target_val)
	return 7


func _has_usable_card() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if _foraging_system != null and _foraging_system.has_method("find_first_usable_card_index"):
		return int(_foraging_system.call("find_first_usable_card_index", _game_state)) >= 0
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script == null:
		return false
	var temp_foraging: Variant = foraging_script.new(null, _game_state, -1)
	if temp_foraging != null and temp_foraging.has_method("find_first_usable_card_index"):
		return int(temp_foraging.call("find_first_usable_card_index", _game_state)) >= 0
	return false


## 전투에서 쓸 무기의 공격력. 장착한 것이 없으면 가방에 든 무기로 센다. 맨손이면 0.
func _get_held_weapon_bonus() -> int:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_combat_weapon"):
		return 0
	var weapon: Dictionary = _game_state.call("get_combat_weapon") as Dictionary
	return int(_game_state.call("get_gear_bonus", weapon, "weapon_bonus")) if not weapon.is_empty() else 0


func get_focused_tile_summary() -> Dictionary:
	return _focused_tile_summary.duplicate(true)


## 양피지 패널 위에서는 안쪽 색 상자를 겹치지 않는다 (위험도는 제목 색으로 구분).
func _set_tile_box_style(legacy_style: StyleBox) -> void:
	_tile_info_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if style_b_clean_board_layout else legacy_style)


func update_tile_info(summary: Dictionary) -> void:
	_focused_tile_summary = summary.duplicate(true)
	if is_info_popover_open() and _popover_key.begins_with("tile:"):
		close_info_popover()
	if not _ui_built or _tile_title_label == null or _tile_status_label == null:
		return

	_refresh_tile_event_line(summary.get("event", {}) as Dictionary)
	_refresh_tile_enemy_icons(summary if bool(summary.get("valid", false)) else {})
	_refresh_tile_road_line(summary.get("road", {}) as Dictionary)
	if not bool(summary.get("valid", false)):
		if _tile_info_box != null:
			_set_tile_box_style(_create_inset_style())
		_tile_title_label.text = "타일: -"
		_tile_title_label.add_theme_color_override("font_color", COLOR_MUTED)
		_tile_status_label.text = "맵 타일을 누르세요."
		_tile_status_label.add_theme_color_override("font_color", COLOR_MUTED)
		if _tile_poi_label != null:
			_tile_poi_label.visible = false
			_tile_poi_label.text = ""
		if _tile_entity_label != null:
			_tile_entity_label.visible = false
			_tile_entity_label.text = ""
		_refresh_tile_card_previews({}, false)
		_refresh_tile_action_buttons()
		return

	var coord: Vector2i = summary.get("coord", Vector2i.ZERO) as Vector2i
	var vis_name: StringName = StringName(summary.get("visibility_name", &"unexplored"))
	var terrain_label: String = str(summary.get("terrain_label", "미탐사"))
	var risk_level: StringName = StringName(summary.get("risk_level", &""))
	var risk_label: String = str(summary.get("risk_label", "미확인"))

	if vis_name == &"unexplored":
		if _tile_info_box != null:
			_set_tile_box_style(_create_inset_style())
		_tile_title_label.text = "타일 (%d,%d) · 미탐사" % [coord.x, coord.y]
		_tile_title_label.add_theme_color_override("font_color", COLOR_MUTED)
		_tile_status_label.text = "시야 밖 · 이동/채집 정보 미확인"
		_tile_status_label.add_theme_color_override("font_color", COLOR_MUTED)
		var trace_line: String = _format_danger_trace(coord)
		if not trace_line.is_empty():
			_tile_status_label.text = trace_line
			_tile_status_label.add_theme_color_override("font_color", COLOR_WARN)
		if _tile_poi_label != null:
			_tile_poi_label.visible = false
			_tile_poi_label.text = ""
		if _tile_entity_label != null:
			var seen_beyond: Dictionary = summary.get("sighting", {}) as Dictionary
			_tile_entity_label.visible = not seen_beyond.is_empty()
			_tile_entity_label.text = "위협/대상: %s" % _format_last_seen(seen_beyond) if _tile_entity_label.visible else ""
			_tile_entity_label.add_theme_color_override("font_color", COLOR_CAUTION)
		_refresh_tile_card_previews({}, false)
		_refresh_tile_action_buttons()
		return

	var risk_color: Color = COLOR_OK
	if risk_level == &"medium":
		risk_color = COLOR_CAUTION
	elif risk_level == &"high":
		risk_color = COLOR_WARN

	if _tile_info_box != null:
		_set_tile_box_style(_create_banner_style(risk_color) if vis_name == &"visible" else _create_inset_style())

	var fog_suffix: String = " (안개)" if vis_name == &"explored" else ""
	var poi_label: String = str(summary.get("poi_label", ""))
	var poi_suffix: String = " · %s" % poi_label if not poi_label.is_empty() else ""
	_tile_title_label.text = "%s%s [%s]%s (%d,%d)" % [terrain_label, poi_suffix, risk_label, fog_suffix, coord.x, coord.y]
	_tile_title_label.add_theme_color_override("font_color", risk_color if vis_name == &"visible" else risk_color.darkened(0.25))

	var is_player_tile: bool = bool(summary.get("is_player_tile", false))
	var passable: bool = bool(summary.get("passable", false))
	var can_move: bool = bool(summary.get("can_move", false))
	var block_reason: StringName = StringName(summary.get("move_block_reason", &""))
	var move_cost: int = int(summary.get("move_cost", -1))
	var forageable: bool = bool(summary.get("forageable", false))
	var visit_count: int = int(summary.get("visit_count", 0))
	var drop_count: int = int(summary.get("drop_count", -1))
	var depleted: bool = bool(summary.get("depleted", false))

	var move_text: String = "이동: 불가(통행 불가)"
	if is_player_tile:
		move_text = "현재 위치"
	elif can_move:
		move_text = "이동: 가능(%dAP)" % move_cost
	elif passable:
		match block_reason:
			&"insufficient_ap":
				move_text = "이동: 차단(AP 부족 · %dAP)" % move_cost
			&"inventory_over_limit":
				move_text = "이동: 차단(가방 초과)"
			&"player_dead", &"already_victory":
				move_text = "이동: 잠금(런 종료)"
			_:
				move_text = "이동: 남은 AP로 갈 수 없음"

	var crossing: Dictionary = summary.get("river_crossing", {}) as Dictionary
	if bool(crossing.get("is_climb", false)):
		move_text = _tr("ui.tile.climb_ready", "넘어가기: %dAP · %s", [int(crossing["cost"]), _get_item_display_name({"id": crossing["item_id"]}, false)]) if bool(crossing["has_landing"]) else _tr("ui.tile.climb_blocked", "넘어가기: 반대편에 설 곳이 없음")
	elif crossing.has("via"):
		move_text = _tr("ui.tile.cross_ready" if can_move else "ui.tile.cross_no_ap", "도하: %dAP · %s", [int(crossing["cost"]), _get_item_display_name({"id": crossing["item_id"]}, false)])
	elif HexGrid.is_river_terrain(StringName(summary.get("terrain", &""))) and not is_player_tile and not passable:
		if crossing.is_empty():
			move_text = _tr("ui.tile.cross_far", "도하: 강 바로 옆에서 가능")
		elif not bool(crossing["has_landing"]):
			move_text = _tr("ui.tile.cross_blocked", "도하: 맞은편에 내릴 곳이 없음")
		elif not bool(crossing["has_tool"]):
			move_text = _tr("ui.tile.cross_need", "도하: 임시 뗏목(1AP) 또는 갈고리 밧줄(2AP) 필요")
		else:
			move_text = _tr("ui.tile.cross_ready" if can_move else "ui.tile.cross_no_ap", "도하: %dAP · %s", [int(crossing["cost"]), _get_item_display_name({"id": crossing["item_id"]}, false)])

	var forage_text: String = "채집: 가능" if forageable else "채집: 불가"
	if depleted:
		forage_text = "채집: 고갈(불가)"
	elif drop_count > 0:
		forage_text = "파밍: %d회 남음" % drop_count

	var visit_parts: PackedStringArray = PackedStringArray()
	if bool(summary.get("already_passed", false)):
		var passed_text: String = str(summary.get("passed_label", "이미 지나간 타일")).strip_edges()
		visit_parts.append(passed_text if not passed_text.is_empty() else "이미 지나간 타일")
	elif visit_count <= 0 and passable:
		visit_parts.append("미방문")
	if visit_count >= 2:
		var pct: int = 100
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null and foraging_script.has_method("get_forage_success_chance_for_visits"):
			pct = int(roundf(float(foraging_script.get_forage_success_chance_for_visits(visit_count)) * 100.0))
		visit_parts.append("%d회(채집 %d%%)" % [visit_count, pct])

	# 가로 화면은 항목마다 줄을 나눠 문장이 중간에서 꺾이지 않게 한다: 이동 / 채집·엄폐 / 방문
	var status_lines: PackedStringArray = PackedStringArray([move_text])
	var terrain_note: String = str(summary.get("terrain_note", ""))
	status_lines.append("%s · 은엄폐" % forage_text if bool(summary.get("provides_cover", false)) and terrain_note.is_empty() else forage_text)
	if not terrain_note.is_empty():
		status_lines.append("특성: %s" % terrain_note)
	if int(summary.get("trap", 0)) > 0:
		status_lines.append(_tr("ui.tile.trap", "덫: 남은 %d회 · 좀비·들개 피해 %d · 사람은 비켜 감", [int(summary["trap"]), HexGrid.TRAP_DAMAGE]))
	var animal: Dictionary = summary.get("animal", {}) as Dictionary
	if not animal.is_empty():
		var animal_name: String = _get_animal_name(animal["species"])
		match animal["state"]:
			&"tracks":
				status_lines.append(_tr("ui.tile.tracks", "%s 발자국: %s으로 이어짐 · %d일 뒤 사라짐", [animal_name, tr(_get_direction_label(coord, animal["next"])), int(animal["days_left"])]))
			&"animal":
				status_lines.append(_tr("ui.tile.animal", "%s 있음: 들어가면 사냥할 수 있음", [animal_name]))
			&"caught":
				status_lines.append(_tr("ui.tile.caught", "덫에 걸린 %s: 들어가면 거둠 · %d일 뒤 사라짐", [animal_name, int(animal["days_left"])]))
	if vis_name == &"explored" and not _format_danger_trace(coord).is_empty():
		status_lines.append(_format_danger_trace(coord))
	if not visit_parts.is_empty():
		status_lines.append("방문: %s" % " · ".join(visit_parts))
	_tile_status_label.text = _get_tile_line_break().join(status_lines)
	_tile_status_label.add_theme_color_override("font_color", COLOR_TEXT if vis_name == &"visible" else COLOR_MUTED)

	# 2단: 시설 이름과 설명 (시설이 있는 칸에서만 노출)
	_focused_site = SiteInfo.describe(_resolve_active_hex_grid() as HexGrid, coord, _game_state)
	if _tile_poi_label != null:
		if not poi_label.is_empty():
			_tile_poi_label.text = "%s: %s%s" % [_get_poi_category_label(coord), poi_label, " (고갈)" if depleted else ""] # 남은 횟수는 1단에 있다
			_tile_poi_label.add_theme_color_override("font_color", COLOR_MUTED if depleted else COLOR_OK)
			_tile_poi_label.visible = true
		else:
			_tile_poi_label.text = str(_focused_site.get("header", ""))
			_tile_poi_label.add_theme_color_override("font_color", COLOR_WARN if bool(_focused_site.get("is_danger", false)) else COLOR_OK)
			_tile_poi_label.visible = not _tile_poi_label.text.is_empty()
		_tile_site_label.text = "\n".join(_focused_site.get("lines", PackedStringArray()))
		if not _focused_site.is_empty():
			(_tile_poi_row.get_child(0) as TextureRect).texture = _get_site_icon(coord)
		_tile_site_scroll.scroll_vertical = 0

	# 3단: 적·좀비·생존자 슬롯 (존재 시에만 노출)
	if _tile_entity_label != null:
		var entity_parts: PackedStringArray = PackedStringArray()
		var ent_v: Variant = summary.get("entity", null)
		if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
			var ent: Dictionary = ent_v as Dictionary
			var e_lbl: String = str(ent.get("label", ent.get("type", "")))
			var e_thr: String = str(ent.get("threat", "")).strip_edges()
			if not e_lbl.is_empty():
				entity_parts.append("%s(%s)" % [e_lbl, e_thr] if not e_thr.is_empty() else e_lbl)
			entity_parts.append_array(_describe_enemy_condition(summary.get("coord", Vector2i.ZERO), ent))
			if HexGrid.is_hunting(ent):
				entity_parts.append(_tr("ui.tile.enemy_hunting", "나를 본 장갑 추적자: 끝까지 쫓아옴"))
			elif ent.has("last_seen_coord"):
				entity_parts.append(_tr("ui.tile.enemy_searching", "나를 놓친 곳이나 소리 난 곳을 찾아가는 중"))
			var exp_path_v: Variant = summary.get("expected_path", [])
			if exp_path_v is Array and (exp_path_v as Array).size() >= 2:
				var route: String = ""
				for step_c: Vector2i in (exp_path_v as Array).slice(1):
					route += "→(%d,%d)" % [step_c.x, step_c.y]
				entity_parts.append("예상 이동 %d칸%s" % [(exp_path_v as Array).size() - 1, route])
		var seen_enemy: Dictionary = summary.get("sighting", {}) as Dictionary
		if not seen_enemy.is_empty():
			entity_parts.append(_format_last_seen(seen_enemy))
		if not entity_parts.is_empty():
			_tile_entity_label.text = "위협/대상: %s" % _get_tile_line_break().join(entity_parts)
			_tile_entity_label.add_theme_color_override("font_color", COLOR_WARN if (ent_v is Dictionary and not (ent_v as Dictionary).is_empty()) else COLOR_CAUTION)
			_tile_entity_label.visible = true
		else:
			_tile_entity_label.text = ""
			_tile_entity_label.visible = false

	_refresh_tile_card_previews(summary, vis_name == &"visible")
	_refresh_tile_action_buttons()


func _format_last_seen(seen: Dictionary) -> String:
	return _tr("ui.tile.last_seen", "%s을(를) 마지막으로 본 곳. 지금은 다른 곳에 있을 수 있음", [tr(str(seen["label"]))])


func _get_poi_category_label(coord: Vector2i) -> String:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var category: String = str(grid.get_special_tile(coord).get("special_category", "")) if grid != null else ""
	return str(SpecialTiles.CATEGORY_LABELS.get(category, "시설"))


## 가까운 위험의 흔적 한 줄. 흔적이 없는 칸이면 빈 글자
func _format_danger_trace(coord: Vector2i) -> String:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var trace: StringName = SpecialTiles.get_danger_traces(grid, _game_state).get(coord, &"") if grid != null else &""
	return _tr("ui.tile.trace.%s" % trace, str(SpecialTiles.TRACE_LABELS[trace])) if not trace.is_empty() else ""


## 다친 적의 남은 체력과 늪에 빠진 좀비가 가라앉기까지 남은 턴
func _describe_enemy_condition(coord: Vector2i, ent: Dictionary) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var grid: Variant = _resolve_active_hex_grid()
	var sink_turns: int = -1
	for member: Dictionary in HexGrid.get_entity_members(ent):
		if int(member.get("hp_damage", 0)) > 0:
			var max_hp: int = DiceCombat.get_enemy_max_hp(StringName(str(member["type"])), int(_game_state.get("day")), _game_state)
			parts.append(_tr("ui.tile.enemy_hurt", "다친 %s: 체력 %d/%d", [str(member.get("label", "적")), maxi(1, max_hp - int(member["hp_damage"])), max_hp]))
		if grid != null and grid.has_method("is_stuck_in_marsh") and bool(grid.call("is_stuck_in_marsh", coord, member)):
			var left: int = HexGrid.MARSH_SINK_TURNS - int(member.get("stuck_turns", 0))
			sink_turns = left if sink_turns < 0 else mini(sink_turns, left)
	if sink_turns >= 0:
		parts.append(_tr("ui.tile.enemy_stuck", "늪에 빠진 좀비: %d턴 뒤 가라앉음", [sink_turns]))
	return parts


## 선택 타일의 도로 연결 여부와 이동·흔적 보정 1줄 요약
func _refresh_tile_road_line(road: Dictionary) -> void:
	if _tile_road_label == null:
		return
	_tile_road_label.visible = not road.is_empty()
	if road.is_empty():
		_tile_road_label.text = ""
	elif not bool(road.get("connected", false)):
		_tile_road_label.text = "도로: 끊김 · 보정 없음"
	else:
		var move_part: String = "이동 0AP" if bool(road.get("free_now", false)) else "2칸째 0AP"
		_tile_road_label.text = "도로: %d방향 연결 · %s · 흔적+%d" % [int(road["links"]), move_part, ForagingSystem.ROAD_TRACES]


## 선택 타일의 이벤트명·예상 위협도·잔여 횟수 1줄 요약
func _refresh_tile_event_line(info: Dictionary) -> void:
	if _tile_event_label == null:
		return
	var line: String = ""
	var line_color: Color = COLOR_MUTED
	match StringName(info.get("state", &"")):
		&"active":
			line = "이벤트: %s · 위협 %s · 남은 %d회" % [info["label"], info["threat_label"], int(info["remaining"])]
			line_color = COLOR_WARN if StringName(info["threat"]) == &"high" else (COLOR_OK if StringName(info["threat"]) == &"low" else COLOR_CAUTION)
		&"unknown":
			line = "이벤트: 미확인(?) · 시야에 들어오면 표시"
		&"consumed":
			line = "이벤트: %s · 소진 · 남은 0회" % info["label"]
	_tile_event_label.text = line
	_tile_event_label.visible = not line.is_empty()
	_tile_event_label.add_theme_color_override("font_color", line_color)


func _refresh_tile_action_buttons() -> void:
	if not _ui_built:
		return
	_sync_tile_section_separators()
	_update_board_side_panels_visibility()
	var has_map: bool = _hex_map_view != null and is_instance_valid(_hex_map_view)
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var interactive: bool = has_state and _is_player_alive() and not _is_player_victory() and not has_pending_map_event() and not is_manual_combat_active()
	if _center_player_button != null:
		_center_player_button.disabled = (not has_map) or has_pending_map_event() or is_manual_combat_active()
	if _tile_move_button != null:
		var valid: bool = bool(_focused_tile_summary.get("valid", false))
		var is_player_tile: bool = bool(_focused_tile_summary.get("is_player_tile", false))
		var can_move: bool = bool(_focused_tile_summary.get("can_move", false))
		var move_cost: int = int(_focused_tile_summary.get("move_cost", -1))
		var has_ap: bool = has_state and _get_current_ap() > 0
		var can_exec_move: bool = has_map and interactive and (has_ap or move_cost == 0) and valid and (not is_player_tile) and can_move
		var move_btn_text: String = "이동 (%dAP)" % move_cost if (can_exec_move and move_cost >= 0) else "이동"
		if can_exec_move and not (_focused_tile_summary.get("river_crossing", {}) as Dictionary).is_empty():
			move_btn_text = _tr("ui.tile.climb_button", "넘기 (%dAP)", [move_cost]) if bool(_focused_tile_summary["river_crossing"].get("is_climb", false)) else _tr("ui.tile.cross_button", "도하 (%dAP)", [move_cost])
		_tile_move_button.disabled = not can_exec_move
		_tile_move_button.text = move_btn_text


func trigger_move_to_focused_tile() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return false
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		return false
	if _hex_map_view.has_method("try_move_to_selected"):
		var moved: bool = bool(_hex_map_view.call("try_move_to_selected"))
		_sync_tile_info_from_map_view()
		return moved
	return false


func trigger_center_on_player() -> bool:
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		return false
	if _hex_map_view.has_method("center_on_player"):
		_hex_map_view.call("center_on_player")
		_sync_tile_info_from_map_view()
		_append_log("시점", "내 위치로 시점 이동", COLOR_MUTED)
		return true
	return false


func _on_tile_move_pressed() -> void:
	trigger_move_to_focused_tile()


func _on_center_player_pressed() -> void:
	trigger_center_on_player()


func _sync_tile_info_from_map_view() -> void:
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		return
	if _hex_map_view.has_method("get_focused_tile_summary"):
		var summary_variant: Variant = _hex_map_view.call("get_focused_tile_summary")
		if summary_variant is Dictionary:
			update_tile_info(summary_variant as Dictionary)


func _update_traces_display() -> void:
	if _traces_label == null:
		return
	var foraging: ForagingSystem = _foraging_system as ForagingSystem
	var level: StringName = foraging.get_traces_level() if foraging != null else ForagingSystem.TRACES_LOW
	var limit: int = foraging.traces_limit if foraging != null else ForagingSystem.TRACES_LIMIT
	_traces_label.text = _format_traces_value(foraging.traces if foraging != null else 0, limit, level)
	_traces_detail_text = _tr("ui.traces.%s.desc" % level)
	var color: Color = COLOR_WARN if level == ForagingSystem.TRACES_HIGH else (COLOR_CAUTION if level == ForagingSystem.TRACES_CAUTION else COLOR_MUTED)
	_traces_label.add_theme_color_override("font_color", _navy_ink(color))


## 흔적은 지금 수치와 한계를 먼저 적고 단계를 덧붙인다: "흔적 3/6 주의". 자리가 좁으면 단계부터 잘린다
func _format_traces_value(traces: int, limit: int, level: StringName) -> String:
	return _tr("ui.traces.hud", "흔적 %d/%d %s", [traces, limit, _tr("ui.traces.hud.%s" % level)])


func _clear_combat_summary() -> void:
	if not _ui_built:
		return
	if _combat_box != null:
		_combat_box.add_theme_stylebox_override("panel", _create_inset_style())
	if _combat_title_label != null:
		_combat_title_label.text = "최근 전투: 없음"
		_combat_title_label.add_theme_color_override("font_color", COLOR_MUTED)
	if _combat_source_label != null:
		_combat_source_label.text = "대기"
		_combat_source_label.add_theme_color_override("font_color", COLOR_MUTED)
	if _combat_deltas_label != null:
		_combat_deltas_label.text = "체력 0 | 정신력 0 | 허기 0 | 갈증 0"
		_combat_deltas_label.add_theme_color_override("font_color", COLOR_MUTED)
	if _combat_loot_label != null:
		_combat_loot_label.text = "획득: 없음 · 소모: 없음"
		_combat_loot_label.add_theme_color_override("font_color", COLOR_MUTED)


func _display_combat_summary(
	result: Dictionary,
	summary: Dictionary,
	enemy_name: String,
	triggered_by_noise: bool = false,
	traces_before: int = -1,
	traces_after: int = -1
) -> void:
	var outcome: StringName = StringName(result.get("outcome", &"ongoing"))
	var outcome_text: String = "종료"
	var color: Color = COLOR_MUTED
	match outcome:
		&"victory":
			outcome_text = "승리"
			color = COLOR_OK
		&"fled":
			outcome_text = "도주"
			color = COLOR_CAUTION
		&"defeat":
			outcome_text = "패배"
			color = COLOR_WARN
		_:
			pass

	var turns: int = int(result.get("turns", 0))
	var threat_label: String = str(summary.get("enemy_threat_label", result.get("enemy_threat_label", "")))
	var enemy_display: String = "%s(위협:%s)" % [enemy_name, threat_label] if not threat_label.is_empty() else enemy_name
	var deltas: Dictionary = summary.get("vital_deltas", result.get("vital_deltas", {})) as Dictionary
	var hp_d: int = int(deltas.get("hp", 0))
	var str_d: int = int(deltas.get("stress", 0))
	var hun_d: int = int(deltas.get("hunger", 0))
	var thi_d: int = int(deltas.get("thirst", 0))

	var title_line: String = "[%s] %s · %d턴" % [outcome_text, enemy_display, turns]
	var source_text: String = "소음 인카운터!" if triggered_by_noise else "일반 전투"
	var source_color: Color = COLOR_WARN if triggered_by_noise else COLOR_MUTED
	var deltas_line: String = "체력 %s | 정신력 %s | 허기 %s | 갈증 %s" % [
		_format_signed(hp_d),
		_format_signed(GameStateScript.to_sanity_delta(str_d)),
		_format_signed(hun_d),
		_format_signed(thi_d),
	]

	var reward_short_labels: PackedStringArray = PackedStringArray()
	var reward_detail_labels: PackedStringArray = PackedStringArray()
	var added_variant: Variant = summary.get("added_cards", [])
	if added_variant is Array:
		for item: Variant in (added_variant as Array):
			if item is Dictionary:
				var card_dict: Dictionary = item as Dictionary
				reward_short_labels.append(_format_card_reward_label(card_dict, false))
				reward_detail_labels.append(_format_card_reward_label(card_dict, true))

	var skipped_labels: PackedStringArray = PackedStringArray()
	var skipped_variant: Variant = summary.get("skipped_cards", [])
	if skipped_variant is Array:
		for item: Variant in (skipped_variant as Array):
			if item is Dictionary:
				skipped_labels.append(str((item as Dictionary).get("id", "?")))

	var consumed_ids: PackedStringArray = PackedStringArray()
	var consumed_variant: Variant = summary.get("consumed_card_ids", [])
	if consumed_variant is Array:
		for card_id: Variant in (consumed_variant as Array):
			consumed_ids.append(str(card_id))

	var banner_loot_parts: PackedStringArray = PackedStringArray([
		"획득: %s" % (", ".join(reward_short_labels) if not reward_short_labels.is_empty() else "없음"),
		"소모: %s" % (", ".join(consumed_ids) if not consumed_ids.is_empty() else "없음"),
	])
	if not skipped_labels.is_empty():
		banner_loot_parts.append("상한보류: %s" % ",".join(skipped_labels))
	if traces_before >= 0 and traces_after >= 0 and traces_before != traces_after:
		banner_loot_parts.append("흔적 사라짐" if traces_after == 0 else "흔적 남음")
	var loot_line: String = " · ".join(banner_loot_parts)

	var popup_loot_parts: PackedStringArray = PackedStringArray([
		"획득: %s" % (", ".join(reward_detail_labels) if not reward_detail_labels.is_empty() else "없음"),
		"소모: %s" % (", ".join(consumed_ids) if not consumed_ids.is_empty() else "없음"),
	])
	if not skipped_labels.is_empty():
		popup_loot_parts.append("40장 상한 보류: %s" % ", ".join(skipped_labels))
	if traces_before >= 0 and traces_after >= 0 and traces_before != traces_after:
		popup_loot_parts.append("흔적 사라짐" if traces_after == 0 else "흔적 남음")
	var popup_loot_line: String = "\n".join(popup_loot_parts)

	if _combat_box != null:
		_combat_box.add_theme_stylebox_override("panel", _create_banner_style(color))
	if _combat_title_label != null:
		_combat_title_label.text = title_line
		_combat_title_label.add_theme_color_override("font_color", color)
	if _combat_source_label != null:
		_combat_source_label.text = source_text
		_combat_source_label.add_theme_color_override("font_color", source_color)
	if _combat_deltas_label != null:
		_combat_deltas_label.text = deltas_line
		_combat_deltas_label.add_theme_color_override("font_color", COLOR_TEXT)
	if _combat_loot_label != null:
		_combat_loot_label.text = loot_line
		_combat_loot_label.add_theme_color_override(
			"font_color",
			COLOR_OK if not reward_short_labels.is_empty() else COLOR_MUTED
		)

	var log_prefix: String = "소음전투" if triggered_by_noise else "전투"
	_append_log(
		log_prefix,
		"[%s] %s 체력%s 정신력%s" % [outcome_text, enemy_display, _format_signed(hp_d), _format_signed(GameStateScript.to_sanity_delta(str_d))],
		color
	)

	_show_combat_popup(
		outcome,
		outcome_text,
		color,
		enemy_display,
		turns,
		triggered_by_noise,
		deltas_line,
		popup_loot_line,
		result
	)


func _format_card_reward_label(card: Dictionary, include_kind: bool) -> String:
	var display_name: String = _get_item_display_name(card, true)
	var effect: Dictionary = ForagingSystem.get_card_effect(card)
	if effect.is_empty():
		return display_name
	var kind_str: String = str(effect.get("kind", ""))
	var delta_str: String = _format_effect_deltas(effect.get("delta", {}) as Dictionary)
	if include_kind and not kind_str.is_empty():
		return "%s[%s %s]" % [display_name, kind_str, delta_str]
	if delta_str != "효과 없음":
		return "%s(%s)" % [display_name, delta_str]
	return display_name


func _ensure_combat_popup() -> void:
	if _combat_popup_panel != null or not _ui_built or _root_control == null:
		return

	_combat_popup_layer = CenterContainer.new()
	_combat_popup_layer.name = "CombatPopupLayer"
	_combat_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_popup_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_combat_popup_layer.visible = false
	_root_control.add_child(_combat_popup_layer)
	_combat_popup_layer.add_child(_create_dialog_backdrop())

	_combat_popup_panel = PanelContainer.new()
	_combat_popup_panel.name = "CombatPopupPanel"
	_combat_popup_panel.custom_minimum_size = Vector2(COMBAT_POPUP_WIDTH, 0.0)
	_combat_popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_combat_popup_layer.grow_vertical = Control.GROW_DIRECTION_BOTH # 큰 가림막 때문에 늘어나도 창은 제자리에 둔다
	_combat_popup_panel.add_theme_stylebox_override("panel", _create_popup_style(COLOR_MUTED))
	_combat_popup_layer.add_child(_combat_popup_panel)

	_popup_body = BoxContainer.new()
	_popup_body.add_theme_constant_override("separation", 18)
	_combat_popup_panel.add_child(_popup_body)
	_popup_left_column = VBoxContainer.new()
	_popup_left_column.add_theme_constant_override("separation", 8)
	_popup_left_column.visible = false
	_popup_body.add_child(_popup_left_column)
	_popup_art_frame = _create_event_art_frame(_popup_left_column)
	_popup_art_frame.visible = false
	var dice_stage: Control = Control.new()
	dice_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_art_frame.add_child(dice_stage)
	_popup_dice = DiceRollCard.new()
	dice_stage.add_child(_popup_dice)
	_popup_dice.set_stage(dice_stage)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_popup_body.add_child(vbox)
	_popup_text_column = vbox

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	_popup_outcome_label = _create_label("전투 결과", 16, COLOR_TEXT)
	_popup_outcome_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_popup_outcome_label)

	_popup_source_label = _create_label("일반 조우", 12, COLOR_MUTED)
	_popup_source_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header_row.add_child(_popup_source_label)

	_popup_subtitle_label = _create_label("상대: - · 0턴", 12, COLOR_MUTED)
	vbox.add_child(_popup_subtitle_label)

	_popup_enemy_card_slot = CenterContainer.new()
	_popup_enemy_card_slot.name = "CombatEnemyCardSlot"
	_popup_enemy_card_slot.custom_minimum_size = Vector2(138.0, 194.0)
	_popup_enemy_card_slot.visible = false
	_popup_body.add_child(_popup_enemy_card_slot)
	_popup_body.move_child(_popup_enemy_card_slot, 0) # 글 옆에 두어 창 높이를 늘리지 않는다

	vbox.add_child(HSeparator.new())

	var rolls_box: PanelContainer = PanelContainer.new()
	rolls_box.add_theme_stylebox_override("panel", _create_inset_style())
	vbox.add_child(rolls_box)
	_popup_rolls_box = rolls_box

	var rolls_vbox: VBoxContainer = VBoxContainer.new()
	rolls_vbox.add_theme_constant_override("separation", 3)
	rolls_box.add_child(rolls_vbox)

	_popup_rolls_title_label = _create_label("주사위 굴림 요약", 11, COLOR_MUTED)
	rolls_vbox.add_child(_popup_rolls_title_label)

	_popup_rolls_columns = _create_result_columns(rolls_vbox)
	_popup_rolls_label = _add_result_column(_popup_rolls_columns)
	_popup_rolls_label.text = "주사위 기록 없음"
	_popup_recent_label = _add_result_column(_popup_rolls_columns)
	_popup_recent_label.visible = false

	_popup_deltas_label = _create_label("생존 변화: 체력 0 | 정신력 0 | 허기 0 | 갈증 0", 12, COLOR_TEXT)
	_popup_deltas_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_popup_deltas_label)

	_popup_loot_label = _create_label("획득: 없음 · 소모: 없음", 12, COLOR_MUTED)
	_popup_loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_popup_loot_label)
	_popup_item_row = _create_event_flow(10)
	_popup_item_row.visible = false
	vbox.add_child(_popup_item_row)

	_popup_gameover_hint_label = _create_label("HP가 0입니다. 닫은 뒤 다시 시작하세요.", 11, COLOR_WARN)
	_popup_gameover_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_gameover_hint_label.visible = false
	vbox.add_child(_popup_gameover_hint_label)

	_popup_close_button = _create_button("닫기", _on_combat_popup_close_pressed)
	vbox.add_child(_popup_close_button)
	_add_corner_close_button(header_row, _on_combat_popup_close_pressed)


func _create_popup_style(accent: Color) -> StyleBoxFlat:
	return UiThemeB.create_popup_style(accent)


func _show_combat_popup(
	outcome: StringName,
	outcome_text: String,
	color: Color,
	enemy_name: String,
	turns: int,
	triggered_by_noise: bool,
	deltas_line: String,
	loot_line: String,
	result: Dictionary
) -> void:
	if not _ui_built:
		return
	_ensure_combat_popup()
	if _combat_popup_layer == null or _combat_popup_panel == null:
		return

	var headline: String = "전투 %s" % outcome_text
	if outcome == &"victory":
		headline = "전투 승리!"
	elif outcome == &"fled":
		headline = "전투 도주"
	elif outcome == &"defeat":
		headline = "전투 패배"

	_combat_popup_panel.add_theme_stylebox_override("panel", _create_popup_style(color))
	_popup_outcome_label.text = headline
	_popup_outcome_label.add_theme_color_override("font_color", color)
	_popup_source_label.text = "[!] 소음 인카운터" if triggered_by_noise else "일반 조우"
	_popup_source_label.add_theme_color_override("font_color", COLOR_WARN if triggered_by_noise else COLOR_MUTED)
	_popup_subtitle_label.text = "상대: %s · 총 %d턴" % [enemy_name, turns]
	var raw_enemy_id: String = str(result.get("enemy_preset", result.get("enemy_id", ""))).strip_edges()
	var resolved_enemy_id: String = resolve_enemy_card_id(raw_enemy_id, enemy_name)
	_last_combat_popup_enemy_id = resolved_enemy_id
	_last_combat_popup_enemy_name = enemy_name
	_refresh_combat_popup_enemy_card(resolved_enemy_id, enemy_name)
	_popup_rolls_label.text = _format_dice_rolls_summary(result)
	_popup_deltas_label.text = "생존 변화: %s" % deltas_line
	_popup_loot_label.text = loot_line
	var is_dead: bool = not _is_player_alive()
	_popup_gameover_hint_label.visible = is_dead
	if is_dead:
		var run_summary: Dictionary = get_run_summary()
		_popup_gameover_hint_label.text = "종료 사유: %s · %d/%d일차 · 채집 %d · 전투 %d(처치 %d) · 카드 %d/%d\n닫은 뒤 다시 시작하세요." % [
			str(run_summary.get("end_reason", "HP 소진")),
			int(run_summary.get("day", 1)),
			int(run_summary.get("target_days", 5)),
			int(run_summary.get("forage_count", 0)),
			int(run_summary.get("combat_count", 0)),
			int(run_summary.get("combat_wins", 0)),
			int(run_summary.get("card_count", 0)),
			int(run_summary.get("card_limit", 40)),
		]

	_popup_rolls_title_label.visible = true
	_popup_recent_label.visible = not _popup_rolls_title_label.visible
	_place_combat_popup(false)
	_combat_popup_layer.visible = true
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null

	if is_inside_tree():
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_popup_tween = create_tween()
		_popup_tween.tween_property(_combat_popup_panel, "modulate:a", 1.0, POPUP_FADE_DURATION)
	else:
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _clear_pending_map_event() -> void:
	_pending_map_event.clear()
	_refresh_event_choice_ui()


func _refresh_event_choice_ui() -> void:
	if not _ui_built or _event_choice_box == null:
		return
	if _popover_key.begins_with("event_chance:"):
		close_info_popover() # 가리키던 선택지가 곧 사라진다
	if _pending_map_event.is_empty():
		_event_choice_box.visible = false
		if _event_modal_layer != null:
			_event_modal_layer.visible = false
		_update_board_side_panels_visibility()
		_sync_map_interaction_lock()
		return

	var title: String = str(_pending_map_event.get("title", "맵 이벤트"))
	var desc: String = str(_pending_map_event.get("description", ""))
	var choices: Dictionary = _pending_map_event.get("choices", {}) as Dictionary

	_event_title_label.text = "[이벤트] %s" % title
	if _event_art_rect != null:
		var ev_id: StringName = StringName(_pending_map_event.get("event_id", &""))
		var ev_art: Texture2D = _get_event_vignette(ev_id)
		if ev_art == null: # 비네트가 없으면 기존 카드 그림을 쓴다
			var ev_art_tex: Texture2D = _load_cached_item_texture(_resolve_event_art_path(ev_id, title, str(_pending_map_event.get("art_path", ""))))
			if ev_art_tex != null and ev_art_tex.resource_path.begins_with(EVENT_VIGNETTE_DIR + "vignette_"):
				ev_art = ev_art_tex # 다른 이벤트의 삽화를 빌려 쓴다. 이미 16:9다
			elif ev_art_tex != null:
				ev_art = _crop_transparent_margin(ev_art_tex) if ev_id == ForagingSystem.TRACKER_EVENT_ID and ev_art_tex.get_width() > ev_art_tex.get_height() else _create_event_card_atlas(ev_art_tex)
		_event_art_rect.texture = ev_art
		_event_art_rect.visible = ev_art != null
	_event_desc_text = desc
	_refresh_event_sense_hint(choices)
	_event_trap_label.text = "드물게 함정이 있을 수 있습니다." if EventChoices.has_trap(choices) else ""
	for old: Node in _event_choice_list.get_children():
		_event_choice_list.remove_child(old)
		old.queue_free() # 방금 누른 버튼의 신호가 끝난 뒤에 지운다
	_event_choice_views.clear()
	_event_choice_list.add_theme_constant_override("separation", 9 if choices.size() < 4 else 5) # 선택지가 많으면 조금 붙여 화면 안에 담는다
	for choice: StringName in choices:
		_add_event_choice(choice, choices[choice])
	_layout_event_choice_box()
	_event_choice_box.visible = true
	if _event_modal_layer != null:
		_event_modal_layer.visible = true
	_hide_combat_popup() # 같은 자리를 쓰는 이전 결과 팝업을 정리한다 (패널 표시 상태도 함께 갱신)
	_sync_map_interaction_lock()

	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var interactive: bool = has_state and _is_player_alive() and not _is_player_victory()
	_refresh_event_choice_buttons(interactive)


func _format_check_bonus_parts(check_res: Dictionary) -> String:
	var bd: Dictionary = check_res.get("breakdown", {}) as Dictionary
	var text: String = ""
	if int(bd.get("tool_bonus", 0)) != 0:
		text += " + %s(%s)" % [_get_item_display_name({"id": bd["tool_source"]}, false), _format_signed(int(bd["tool_bonus"]))]
	if int(bd.get("infection_penalty", 0)) != 0:
		text += " + %s(%s)" % [_tr("ui.event.check_infection", "감염"), _format_signed(int(bd["infection_penalty"]))]
	if int(bd.get("relic_bonus", 0)) != 0:
		text += " + %s(%s)" % [_tr("ui.stat_source.relic", "유물"), _format_signed(int(bd["relic_bonus"]))]
	return text


func _get_stat_label(stat: String) -> String:
	return _tr("ui.stat.%s" % stat, str(ForagingSystem.EVENT_STAT_LABELS.get(stat, stat)))


## 선택지에 적는 판정 구성. 실제 굴림과 같은 계산(roll_check)을 쓴다.
func _format_event_check_preview(event_offer: Dictionary, choice: StringName) -> String:
	var options: Dictionary = EventChoices.get_check_options(event_offer, choice)
	if not options.has("bonus_items") or EventRolls.is_fixed(options) or _foraging_system == null:
		return ""
	options["forced_die"] = 1
	var res: Dictionary = _foraging_system.call("roll_check", event_offer["check_type"], options, _game_state)
	if not bool(res.get("ok", false)):
		return ""
	return _tr("ui.event.check_formula", "주사위 + %s(%s)%s / 목표 %d", [_get_stat_label(res["stat"]), _format_signed(int(res["stat_bonus"])), _format_check_bonus_parts(res), int(res["dc"])])


func _get_check_outcome(res: Dictionary) -> String:
	if bool(res.get("is_great", false)):
		return _tr("ui.event.on_great", "대성공")
	return _tr("ui.event.check_success", "판정 성공") if bool(res.get("success", false)) else _tr("ui.event.check_fail", "판정 실패")


func _format_event_check_result(res: Dictionary) -> String:
	if EventRolls.is_fixed(res):
		return "%s (%s)" % [_get_check_outcome(res), _tr("ui.event.check_chance", "성공 %d%%", [int(res["success_pct"])])]
	return _tr("ui.event.check_result", "%s %d / 목표 %d (주사위 %d + %s(%s)%s)", [_get_check_outcome(res), int(res["total"]), int(res["dc"]), int(res["die"]), _get_stat_label(res["stat"]), _format_signed(int(res["stat_bonus"])), _format_check_bonus_parts(res)])


## 가로형 소음 그림(event_noise.png)에 투명 여백이 있으면 불투명한 안쪽만 16:9로 잘라 쓴다. 여백이 없으면 그대로 쓴다.
func _crop_transparent_margin(tex: Texture2D) -> Texture2D:
	var img: Image = tex.get_image()
	if img == null or img.is_empty() or (img.is_compressed() and img.decompress() != OK) or img.detect_alpha() == Image.ALPHA_NONE:
		return tex
	var mid: Vector2i = img.get_size() / 2
	var left: int = mid.x
	var right: int = mid.x
	var top: int = mid.y
	var bottom: int = mid.y
	while left > 0 and img.get_pixel(left - 1, mid.y).a > 0.9: left -= 1
	while right < img.get_width() - 1 and img.get_pixel(right + 1, mid.y).a > 0.9: right += 1
	while top > 0 and img.get_pixel(mid.x, top - 1).a > 0.9: top -= 1
	while bottom < img.get_height() - 1 and img.get_pixel(mid.x, bottom + 1).a > 0.9: bottom += 1
	var inner: Vector2 = Vector2(right - left, bottom - top)
	if inner.x < 64.0 or inner.y < 36.0:
		return tex
	if left > 0 or right < img.get_width() - 1 or top > 0 or bottom < img.get_height() - 1:
		inner *= 0.90 # 울퉁불퉁한 물감 가장자리까지 제외
	var crop_w: float = minf(inner.x, inner.y * 16.0 / 9.0)
	var crop: Vector2 = Vector2(crop_w, crop_w * 9.0 / 16.0)
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(Vector2(left + right, top + bottom) * 0.5 - crop * 0.5, crop)
	return atlas


## 이벤트 전용 그림이 없을 때 쓰는 카드 그림. 큰 창에 카드 테두리가 보이지 않게 가운데만 16:9로 자른다.
func _create_event_card_atlas(tex: Texture2D) -> Texture2D:
	var source: Texture2D = _create_item_art_atlas(tex)
	var region: Rect2 = (source as AtlasTexture).region if source is AtlasTexture else Rect2(Vector2.ZERO, tex.get_size())
	var crop_w: float = minf(region.size.x * 0.66, region.size.y * 0.66 * 16.0 / 9.0)
	var crop: Vector2 = Vector2(crop_w, crop_w * 9.0 / 16.0)
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(region.get_center() - crop * 0.5, crop)
	return atlas


func _get_event_vignette(event_id: StringName) -> Texture2D:
	var art: Texture2D = _load_cached_item_texture(EVENT_VIGNETTE_DIR + str(EVENT_VIGNETTES.get(event_id, "vignette_%s.png" % event_id))) # 새 이벤트는 이름만 맞으면 나온다
	var source: StringName = EventStory.get_art_source(event_id)
	return _get_event_vignette(source) if art == null and not source.is_empty() else art


## 한국어는 엔진의 자동 줄바꿈이 어절 중간을 끊으므로, 띄어쓰기에서만 줄이 바뀌게 미리 나눈다. 다른 언어는 그대로 둔다.
func _wrap_event_text(label: Label, text: String, width: float, font_size: int) -> String:
	if get_locale_code() != "ko":
		return text
	var font: Font = label.get_theme_font("font")
	var lines: PackedStringArray = PackedStringArray()
	for paragraph: String in text.split("\n"):
		var line: String = ""
		for word: String in paragraph.split(" "):
			var joined: String = word if line.is_empty() else line + " " + word
			if not line.is_empty() and font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > width - 2.0:
				lines.append(line)
				joined = word
			line = joined
		lines.append(line)
	return "\n".join(lines)


## 모든 선택지의 비용과 결과가 줄바꿈 없이 들어가는 데 필요한 폭
func _get_event_one_line_width() -> float:
	var widest: float = 0.0
	for flow: Node in _event_choice_list.find_children("*", "HFlowContainer", true, false):
		var width: float = 40.0 # 칸의 좌우 여백과 앞의 점
		for part: Control in flow.get_children():
			if part.visible:
				width += part.get_combined_minimum_size().x + float((flow as Control).get_theme_constant("h_separation"))
		widest = maxf(widest, width)
	return widest


## 그림 폭에 맞춰 설명과 힌트의 줄을 나눈다.
func _refresh_event_text_wrap() -> void:
	var width: float = _event_art_frame.custom_minimum_size.x
	_event_desc_label.text = _wrap_event_text(_event_desc_label, tr(_event_desc_text), width, _event_desc_label.get_theme_font_size("font_size"))
	_event_hint_label.text = _wrap_event_text(_event_hint_label, _event_hint_text, width - _event_hint_icon.custom_minimum_size.x - 8.0, _event_hint_label.get_theme_font_size("font_size"))


func _layout_event_choice_box() -> void:
	if _last_responsive_metrics.is_empty():
		return
	var body_size: int = clampi(roundi(float(MIN_FONT_SIZE) * float(_last_responsive_metrics["scale_factor"]) * 1.4), 15, 24)
	_event_desc_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, body_size))

	_event_hint_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, body_size - 3))
	var art_ratio: float = EVENT_ART_HEIGHT_RATIO if _event_choice_views.size() < 4 else EVENT_ART_MANY_RATIO
	if _event_desc_text.contains("\n"):
		art_ratio -= EVENT_ART_LONG_TEXT_CUT
	_layout_event_window(_event_choice_box, _event_body, _event_art_frame, _event_text_column, art_ratio)
	_refresh_event_text_wrap()
	if _event_body.vertical:
		return
	# 선택지 글과 비용 아이콘이 길어 옆으로 넘치면 넘친 만큼 그림을 줄인다. 결과가 한 줄에 들어오도록 그림을 조금 더 줄이기도 한다
	var column_w: float = _event_text_column.custom_minimum_size.x
	var spare: float = maxf(0.0, _event_art_frame.custom_minimum_size.x - _get_window_basis().y * EVENT_ART_MANY_RATIO * 16.0 / 9.0)
	var over: float = maxf(_event_choice_list.get_combined_minimum_size().x - column_w, minf(_get_event_one_line_width() - column_w, spare))
	if over > 0.0:
		_event_text_column.custom_minimum_size.x = column_w + ceilf(over)
		var art_w: float = _event_art_frame.custom_minimum_size.x - ceilf(over)
		_event_art_frame.custom_minimum_size = Vector2(art_w, roundf(art_w * 9.0 / 16.0))
		_refresh_event_text_wrap()
	# 그림 밑 설명이 길면 창이 화면 밖으로 밀려나지 않을 때까지 글자를 줄인다
	var room: float = _event_choice_box.custom_minimum_size.y - _event_choice_box.get_theme_stylebox("panel").get_minimum_size().y - _event_art_frame.custom_minimum_size.y
	for label: Control in [_event_title_label, _event_hint_row]:
		room -= label.get_combined_minimum_size().y + 8.0 if label.visible else 0.0
	room -= 24.0 # 구분선과 칸 사이
	var font: Font = _event_desc_label.get_theme_font("font")
	var width: float = _event_art_frame.custom_minimum_size.x
	while body_size > MIN_FONT_SIZE and font.get_multiline_string_size(_wrap_event_text(_event_desc_label, tr(_event_desc_text), width, body_size), HORIZONTAL_ALIGNMENT_LEFT, width, body_size).y > room:
		body_size -= 1
	_event_desc_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, body_size))
	_refresh_event_text_wrap()


## 이벤트 결과창 전용 한글 표기
func _format_event_deltas(delta_dict: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for spec: Array in [["hp", "체력"], ["stress", "정신력"], ["hunger", "허기"], ["thirst", "갈증"], ["infection", "감염"], ["ap", "행동력"]]:
		var amount: int = int(_get_display_delta(delta_dict, spec[0]))
		if amount != 0:
			parts.append("%s%s" % [spec[1], _format_signed(amount)])
	return " · ".join(parts) if not parts.is_empty() else "효과 없음"


func _format_event_card_label(card: Dictionary) -> String:
	var display_name: String = _get_item_display_name(card, true)
	var effect: Dictionary = ForagingSystem.get_card_effect(card)
	var delta_text: String = _format_event_deltas(effect.get("delta", {}) as Dictionary)
	return display_name if delta_text == "효과 없음" else "%s(%s)" % [display_name, delta_text]


func _show_event_result_popup(
	ev: Dictionary,
	card_ids: PackedStringArray,
	delta_summary: String,
	accent_color: Color
) -> void:
	if not _ui_built:
		return
	_ensure_combat_popup()
	if _combat_popup_layer == null or _combat_popup_panel == null:
		return

	var title: String = str(ev.get("title", "맵 이벤트"))
	var choice_label: String = str(ev.get("choice_label", ""))
	var trap_text: String = str(ev.get("trap_text", ""))
	var noise: Dictionary = ev.get("noise", {})
	var marks: PackedStringArray = PackedStringArray()
	if not noise.is_empty():
		marks.append(_describe_noise(noise))
	if int(ev.get("traces_delta", 0)) != 0:
		marks.append("흔적%s" % _format_signed(int(ev["traces_delta"])))

	_combat_popup_panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(20.0, 15.0, 20.0, 16.0)))
	(_popup_art_frame.get_child(0) as TextureRect).texture = _event_art_rect.texture # 방금 고른 이벤트의 그림을 이어서 보여 준다
	_popup_outcome_label.text = "맵 이벤트: %s" % title
	_popup_outcome_label.add_theme_color_override("font_color", accent_color)
	_popup_source_label.text = "함정!" if not trap_text.is_empty() else ""
	_popup_source_label.add_theme_color_override("font_color", COLOR_WARN)
	_popup_subtitle_label.text = "선택: %s" % choice_label
	if not trap_text.is_empty():
		_popup_subtitle_label.text += "\n" + trap_text
	var story_memo: String = EventStory.get_memo(ev.get("story_next", &""))
	if not story_memo.is_empty(): # 이 선택이 며칠 뒤로 이어진다
		_popup_subtitle_label.text += "\n" + story_memo
	_popup_rolls_label.text = "\n".join(marks) if not marks.is_empty() else "흔적·소음 없음"
	var check_line: String = str((ev.get("check_result", {}) as Dictionary).get("summary_line", ""))
	if not check_line.is_empty():
		_popup_rolls_label.text = "%s\n%s" % [check_line, _popup_rolls_label.text]
	_popup_deltas_label.text = "생존 변화: %s" % delta_summary
	if ev.has("story_next") and not str(ev.get("story_note", "")).is_empty():
		_popup_deltas_label.text += "\n" + str(ev["story_note"])
	var skipped_variant: Variant = ev.get("skipped_cards", [])
	var skipped_count: int = (skipped_variant as Array).size() if skipped_variant is Array else 0
	var loot_msg: String = "획득 카드: %s" % (", ".join(card_ids) if not card_ids.is_empty() else "없음")
	if skipped_count > 0:
		loot_msg += " (40장 상한 보류 %d장)" % skipped_count
	var used_items: Array = ev.get("used_items", []) as Array
	if not used_items.is_empty():
		loot_msg += "\n사용한 물건: %s" % ", ".join(used_items.map(func(item_id: String) -> String: return _get_item_display_name(item_id, false)))
	_popup_loot_label.text = loot_msg
	_fill_event_result_items(ev)
	var is_dead: bool = not _is_player_alive()
	_popup_gameover_hint_label.visible = is_dead
	if is_dead:
		var run_summary: Dictionary = get_run_summary()
		_popup_gameover_hint_label.text = "종료 사유: %s · %d/%d일차 · 채집 %d · 전투 %d(처치 %d) · 카드 %d/%d\n닫은 뒤 다시 시작하세요." % [
			str(run_summary.get("end_reason", "HP 소진")),
			int(run_summary.get("day", 1)),
			int(run_summary.get("target_days", 5)),
			int(run_summary.get("forage_count", 0)),
			int(run_summary.get("combat_count", 0)),
			int(run_summary.get("combat_wins", 0)),
			int(run_summary.get("card_count", 0)),
			int(run_summary.get("card_limit", 40)),
		]

	_popup_rolls_title_label.visible = true
	_popup_recent_label.visible = false
	_popup_enemy_card_slot.visible = false
	_place_combat_popup(true)
	_combat_popup_layer.visible = true
	_popup_dice.hide_card()
	_popup_dice_spec = _last_check_spec if not (ev.get("check_result", {}) as Dictionary).is_empty() else {}
	if not is_motion_locked():
		_show_popup_dice() # 굴리는 중이면 _end_motion_lock()이 이어서 부른다
	_update_board_side_panels_visibility()
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null

	if is_inside_tree() and not _is_dice_rolling(): # 주사위가 구를 때 서서히 나타나면 지도가 비쳐 창이 두 번 뜬 것처럼 보인다
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_popup_tween = create_tween()
		_popup_tween.tween_property(_combat_popup_panel, "modulate:a", 1.0, POPUP_FADE_DURATION)
	else:
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


## 얻은 물건을 그림과 이름으로 늘어놓는다. 같은 물건은 장수로 묶는다.
func _fill_event_result_items(ev: Dictionary) -> void:
	for old: Node in _popup_item_row.get_children():
		old.free()
	var counts: Dictionary = {}
	for card: Dictionary in ev.get("added_cards", []) as Array:
		counts[str(card["id"])] = int(counts.get(str(card["id"]), 0)) + 1
	for item_id: String in counts:
		var item_name: String = _get_item_display_name(item_id, false)
		_add_event_chip(_popup_item_row, _get_item_art_texture({"id": item_id}), item_name if int(counts[item_id]) == 1 else "%s x%d" % [item_name, int(counts[item_id])], COLOR_TEXT, 20, EVENT_RESULT_ITEM_ICON)
	var relic: Dictionary = ev.get("added_relic", {}) as Dictionary
	if not relic.is_empty():
		_add_event_chip(_popup_item_row, _load_cached_item_texture("%s%s.png" % [RELIC_ICON_DIR, relic["id"]]), str(relic.get("name", relic["id"])), _get_relic_tier_color(str(relic["id"])), 20, EVENT_RESULT_ITEM_ICON)


func _show_victory_popup(current_day: int, target_days: int) -> void:
	if not _ui_built:
		return
	_ensure_combat_popup()
	if _combat_popup_layer == null or _combat_popup_panel == null:
		return

	var hp_val: int = int(_game_state.get("hp")) if _game_state != null else 0
	var str_val: int = int(_game_state.call("get_sanity")) if _game_state != null else 0
	var hun_val: int = int(_game_state.get("hunger")) if _game_state != null else 0
	var thi_val: int = int(_game_state.get("thirst")) if _game_state != null else 0
	var run_summary: Dictionary = get_run_summary()
	_play_sfx(&"sfx_ending_safe")

	_combat_popup_panel.add_theme_stylebox_override("panel", _create_popup_style(COLOR_OK))
	var ending_id: StringName = _game_state.call("get_ending_id") if _game_state != null else EndingSystem.ENDING_SURVIVAL
	_popup_outcome_label.text = _tr("ui.end.survival_clear", "생존 성공!") if ending_id == EndingSystem.ENDING_SURVIVAL else _tr("ui.ending.clear", "엔딩: %s", [_get_ending_title(ending_id)])
	_popup_outcome_label.add_theme_color_override("font_color", COLOR_OK)
	_popup_source_label.text = "%d / %d일 생존" % [current_day, target_days]
	_popup_source_label.add_theme_color_override("font_color", COLOR_OK)
	_popup_subtitle_label.text = "종료 사유: %s" % str(run_summary.get("end_reason", "%d일 생존 달성" % target_days))
	_popup_recent_label.text = _format_run_recent_lines(run_summary)
	_popup_rolls_label.text = "%s\n최종 상태: 체력 %d | 정신력 %d | 허기 %d | 갈증 %d" % [
		_format_run_summary_lines(run_summary),
		hp_val,
		str_val,
		hun_val,
		thi_val,
	]
	_popup_deltas_label.text = _tr("ui.ending.%s.body" % ending_id, "")
	_popup_loot_label.text = "닫은 뒤 새 회차를 시작할 수 있습니다."
	_popup_gameover_hint_label.visible = false

	_popup_rolls_title_label.visible = false # 승리 창에는 주사위 대신 회차 기록이 나온다
	_popup_recent_label.visible = not _popup_rolls_title_label.visible
	_popup_enemy_card_slot.visible = false # 앞 전투의 적 카드가 남지 않게 한다
	_place_combat_popup(false)
	_combat_popup_layer.visible = true
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null

	if is_inside_tree():
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_popup_tween = create_tween()
		_popup_tween.tween_property(_combat_popup_panel, "modulate:a", 1.0, POPUP_FADE_DURATION)
	else:
		_combat_popup_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _hide_combat_popup() -> void:
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null
	if _combat_popup_layer != null:
		_combat_popup_layer.visible = false
	_update_board_side_panels_visibility()


func _format_dice_rolls_summary(result: Dictionary) -> String:
	var log_variant: Variant = result.get("log", [])
	if not (log_variant is Array):
		return "주사위 기록 없음"

	var lines: PackedStringArray = PackedStringArray()
	for turn_item: Variant in (log_variant as Array):
		if not (turn_item is Dictionary):
			continue
		var turn_dict: Dictionary = turn_item as Dictionary
		var turn_num: int = int(turn_dict.get("turn", 0))
		var events_variant: Variant = turn_dict.get("events", [])
		if not (events_variant is Array):
			continue
		for ev_item: Variant in (events_variant as Array):
			if not (ev_item is Dictionary):
				continue
			var formatted: String = _format_combat_event_line(turn_num, ev_item as Dictionary)
			if not formatted.is_empty():
				lines.append(formatted)

	if lines.is_empty():
		return "주사위 기록 없음"

	var start_idx: int = maxi(0, lines.size() - MAX_POPUP_ROLL_LINES)
	var trimmed: PackedStringArray = PackedStringArray()
	if start_idx > 0:
		trimmed.append("... (이전 기록 %d건 생략)" % start_idx)
	for i: int in range(start_idx, lines.size()):
		trimmed.append(lines[i])
	return "\n".join(trimmed)


func _format_combat_event_line(turn_num: int, ev: Dictionary) -> String:
	var actor: StringName = StringName(ev.get("actor", &""))
	var action: StringName = StringName(ev.get("action", &""))
	var prefix: String = "T%d %s" % [turn_num, "아군" if actor == &"player" else "적"]

	if action == &"assist":
		return "T%d %s" % [turn_num, str(_format_combat_assist(ev)["text"])]

	if action == &"flee":
		var flee_die: int = int(ev.get("flee_die", 0))
		var pursuit_die: int = int(ev.get("pursuit_die", 0))
		var escaped: bool = bool(ev.get("escaped", false))
		return "%s 도주: d6(%d) vs d6(%d) → %s" % [prefix, flee_die, pursuit_die, "성공" if escaped else "실패"]

	if action == &"defend":
		return "%s 방어 태세 (회피+2, 피해-2)" % prefix

	if action == &"guard":
		return "%s 방어 태세" % prefix

	if ev.has("hit_die") or ev.has("hit"):
		var hit_die: int = int(ev.get("hit_die", 0))
		var evade_die: int = int(ev.get("evade_die", 0))
		var hit: bool = bool(ev.get("hit", false))
		if hit:
			var dmg_die: int = int(ev.get("damage_die", 0))
			var dmg: int = int(ev.get("damage", 0))
			return "%s 공격: d6(%d) vs d6(%d) → 명중 (피해 d6(%d)=%d)" % [prefix, hit_die, evade_die, dmg_die, dmg]
		return "%s 공격: d6(%d) vs d6(%d) → 빗나감" % [prefix, hit_die, evade_die]

	return ""


func _format_signed(value: int) -> String:
	if value > 0:
		return "+%d" % value
	return str(value)


func _update_inventory_display(card_count: int, max_cards: int, is_over_limit: bool) -> void:
	if not _ui_built:
		return

	var can_move: bool = not is_over_limit
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("can_move_with_inventory"):
		can_move = bool(_game_state.call("can_move_with_inventory"))

	_cards_label.text = "배낭 %d / %d" % [card_count, max_cards]
	if _backpack_button != null:
		_bag_count_label.text = "%d/%d" % [card_count, max_cards]
		_bag_name_label.text = _tr("ui.dock.bag", "가방")
		_backpack_button.tooltip_text = _bag_name_label.text
		# 한도에 닿으면 행동력을 다 썼을 때처럼 깜빡이고, 넘으면 글자를 빨갛게 한다
		if (card_count >= max_cards) != is_bag_highlighted():
			_bag_blink_tween = _set_button_blink(_backpack_button, card_count >= max_cards, _bag_blink_tween)
		_bag_count_label.add_theme_color_override("font_color", COLOR_WARN if card_count > max_cards else UiThemeB.COLOR_INK)
	if can_move:
		_cards_label.add_theme_color_override("font_color", COLOR_TEXT)
		_move_warning_label.text = "이동 가능 (%d장 이하)" % max_cards
		_move_warning_label.add_theme_color_override("font_color", COLOR_OK)
		_move_warning_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_OK))
	else:
		var excess: int = maxi(1, card_count - max_cards)
		_cards_label.add_theme_color_override("font_color", COLOR_WARN)
		_move_warning_label.text = "[!] 이동 차단: %d장 초과 (-%d장 정리)" % [max_cards, excess]
		_move_warning_label.add_theme_color_override("font_color", COLOR_WARN)
		_move_warning_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_WARN))

	_update_recent_cards_preview()
	_refresh_usable_cards_ui()
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	_set_controls_enabled(has_state, card_count, _is_player_alive() if has_state else true)


func _refresh_usable_cards_ui() -> void:
	if not _ui_built or _usable_card_selector == null:
		return

	var prev_inv_index: int = _selected_usable_inventory_index
	if prev_inv_index < 0 and _usable_card_selector.selected >= 0 and _usable_card_selector.selected < _usable_card_entries.size():
		prev_inv_index = int(_usable_card_entries[_usable_card_selector.selected].get("index", -1))

	_usable_card_entries = get_usable_card_entries()
	_usable_card_selector.clear()

	if _usable_card_entries.is_empty():
		_usable_card_selector.add_item("사용 가능 카드 없음")
		_usable_card_selector.select(0)
		_selected_usable_inventory_index = -1
		if _usable_card_hint_label != null:
			_usable_card_hint_label.text = "효과 카드: 없음"
			_usable_card_hint_label.add_theme_color_override("font_color", COLOR_MUTED)
		return

	var restore_pos: int = 0
	for pos: int in range(_usable_card_entries.size()):
		var entry: Dictionary = _usable_card_entries[pos]
		var inv_idx: int = int(entry.get("index", -1))
		var card_dict: Dictionary = entry.get("card", {}) as Dictionary
		var effect_dict: Dictionary = entry.get("effect", {}) as Dictionary
		var label_str: String = _get_item_display_name(card_dict, true)
		var delta_summary: String = _format_effect_deltas(effect_dict.get("delta", {}) as Dictionary)
		_usable_card_selector.add_item("%s (%s)" % [label_str, delta_summary])
		if inv_idx == prev_inv_index:
			restore_pos = pos

	_usable_card_selector.select(restore_pos)
	_selected_usable_inventory_index = int(_usable_card_entries[restore_pos].get("index", -1))
	_update_usable_card_hint()


func _update_usable_card_hint() -> void:
	if _usable_card_hint_label == null or _usable_card_selector == null:
		return
	var sel: int = _usable_card_selector.selected
	if sel < 0 or sel >= _usable_card_entries.size():
		_usable_card_hint_label.text = "효과 카드: 없음"
		_usable_card_hint_label.add_theme_color_override("font_color", COLOR_MUTED)
		return

	var entry: Dictionary = _usable_card_entries[sel]
	var inv_idx: int = int(entry.get("index", 0))
	var effect_dict: Dictionary = entry.get("effect", {}) as Dictionary
	var kind_str: String = str(effect_dict.get("kind", "item"))
	var delta_summary: String = _format_effect_deltas(effect_dict.get("delta", {}) as Dictionary)
	_usable_card_hint_label.text = "선택 #%d [%s] %s" % [inv_idx + 1, kind_str, delta_summary]
	_usable_card_hint_label.add_theme_color_override("font_color", COLOR_OK)


## first_key: 맨 앞에 적을 수치
func _format_effect_deltas(delta_dict: Dictionary, first_key: String = "") -> String:
	var parts: PackedStringArray = PackedStringArray()
	for spec: Array in [["hp", "체력"], ["stress", "정신력"], ["hunger", "허기"], ["thirst", "갈증"], ["infection", "감염"], ["ap", "행동력"]]:
		var amount: int = int(_get_display_delta(delta_dict, spec[0]))
		if amount != 0:
			parts.insert(0 if spec[0] == first_key else parts.size(), "%s%s" % [spec[1], _format_signed(amount)])
	return " ".join(parts) if not parts.is_empty() else "효과 없음"


func _update_recent_cards_preview() -> void:
	if _recent_cards_label == null:
		return
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var cards_variant: Variant = _game_state.call("get_cards")
	if not (cards_variant is Array):
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var cards: Array = cards_variant as Array
	if cards.is_empty():
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var preview_ids: PackedStringArray = PackedStringArray()
	var start_idx: int = maxi(0, cards.size() - 3)
	for i: int in range(start_idx, cards.size()):
		if cards[i] is Dictionary:
			preview_ids.append(_get_item_display_name(cards[i] as Dictionary, true))
	_recent_cards_label.text = "최근 카드: %s" % ", ".join(preview_ids)


func _append_log(tag: String, message: String, color: Color = COLOR_MUTED) -> void:
	_log_entries.append({
		"text": "[%s] %s" % [tag, message],
		"color": color,
	})
	while _log_entries.size() > MAX_LOG_HISTORY:
		_log_entries.remove_at(0)
	_render_log_lines()


func get_log_history() -> Array[Dictionary]:
	return _log_entries.duplicate(true)


func is_log_expanded() -> bool:
	return _log_expanded


func set_log_expanded(expanded: bool) -> void:
	_log_expanded = expanded
	_render_log_lines()
	_update_board_side_panels_visibility()


func toggle_log_expanded() -> bool:
	set_log_expanded(not _log_expanded)
	return _log_expanded


func get_visible_log_count() -> int:
	if _log_expanded:
		return _log_entries.size()
	return mini(MAX_COLLAPSED_LOG_LINES, _log_entries.size())


func _on_log_expand_pressed() -> void:
	toggle_log_expanded()


func is_log_inplace_expanded() -> bool:
	return (
		_log_expanded
		and _top_log_bar_box != null
		and _log_scroll != null
		and _top_log_bar_box.is_ancestor_of(_log_scroll)
		and (_right_panel == null or not _right_panel.visible)
	)


func _render_log_lines() -> void:
	if not _ui_built:
		return
	var entry_count: int = _log_entries.size()
	var target_rows: int = maxi(MAX_COLLAPSED_LOG_LINES, entry_count)

	if _top_log_title_label != null:
		_top_log_title_label.text = "활동 로그 (%d / %d)" % [entry_count, MAX_LOG_HISTORY]
	if _log_expand_button != null:
		_log_expand_button.text = _tr("ui.log.close", "접기 ▲") if _log_expanded else _tr("ui.log.expand", "펼치기 ▼")
	_top_log_title_label.visible = _log_expanded
	_top_log_line_label.visible = not _log_expanded
	_log_scroll.visible = _log_expanded
	var newest: Dictionary = _log_entries[-1] if entry_count > 0 else {}
	_top_log_line_label.text = str(newest.get("text", "활동 로그 없음"))
	_top_log_line_label.add_theme_color_override("font_color", _navy_ink(Color(newest.get("color", COLOR_MUTED))))
	if _top_log_extra_notice_row != null:
		_top_log_extra_notice_row.visible = _log_expanded
	# v0.3.6: 별도 로그 창(_right_panel)은 열지 않고 상단 _top_log_bar_box 자체를 세로로 인플레이스 확장한다.
	if _right_panel != null and is_instance_valid(_right_panel):
		_right_panel.visible = false
	if _log_scroll != null:
		_log_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		var scroll_h: float = EXPANDED_LOG_SCROLL_HEIGHT if _log_expanded else COLLAPSED_LOG_SCROLL_HEIGHT
		_log_scroll.custom_minimum_size = Vector2(0.0, scroll_h)
		if _top_bar_panel != null and is_instance_valid(_top_bar_panel):
			var margin: float = float(_last_responsive_metrics.get("margin", PANEL_MARGIN))
			var min_btn_h: float = float(_last_responsive_metrics.get("min_button_height", DESKTOP_MIN_BUTTON_HEIGHT))
			var extra_h: float = 22.0 if _log_expanded else 0.0
			_top_bar_panel.offset_bottom = margin + maxf(110.0, min_btn_h + scroll_h + extra_h + 24.0)
			_layout_clean_log_bar()

	if _log_list_vbox != null:
		var font_sz: int = maxi(MIN_FONT_SIZE, int(_last_responsive_metrics.get("min_font_size", MIN_FONT_SIZE)))
		while _log_line_labels.size() < target_rows:
			var extra_label: Label = Label.new()
			extra_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			extra_label.clip_text = true
			extra_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			extra_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			extra_label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_sz))
			extra_label.add_theme_color_override("font_color", COLOR_MUTED)
			_log_list_vbox.add_child(extra_label)
			_log_line_labels.append(extra_label)
		while _log_line_labels.size() > target_rows:
			var tail: Label = _log_line_labels.pop_back() as Label
			if tail != null and is_instance_valid(tail):
				_log_list_vbox.remove_child(tail)
				if is_inside_tree():
					tail.queue_free()
				else:
					tail.free()

	for i: int in range(_log_line_labels.size()):
		var label: Label = _log_line_labels[i]
		if entry_count == 0:
			label.text = "활동 로그 없음" if i == 0 else ""
			label.add_theme_color_override("font_color", COLOR_MUTED)
		elif i < entry_count:
			# 최신 로그가 위쪽에 오도록 역순 표시
			var entry: Dictionary = _log_entries[entry_count - 1 - i]
			label.text = str(entry.get("text", ""))
			var base_color: Color = Color(entry.get("color", COLOR_MUTED))
			label.add_theme_color_override(
				"font_color",
				_navy_ink(base_color) if i == 0 else _navy_ink(base_color).darkened(0.14)
			)
		else:
			label.text = ""

	_top_log_preview_labels.clear()
	for idx: int in range(mini(MAX_COLLAPSED_LOG_LINES, _log_line_labels.size())):
		_top_log_preview_labels.append(_log_line_labels[idx])
	if not _log_line_labels.is_empty():
		_top_log_single_label = _log_line_labels[0]


# ==============================================================================
# 시그널 연결 및 콜백 (존재하는 시그널만 안전 구독)
# ==============================================================================
func _find_autoload_game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _find_sibling_hex_map_view() -> Node:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return null
	for child: Node in parent_node.get_children():
		if child == self:
			continue
		if child.has_signal("player_moved") and child.has_signal("move_rejected"):
			return child
	return null


func is_bag_highlighted() -> bool:
	return _bag_blink_tween != null or _backpack_button.self_modulate == AP_SPENT_TINT


func _bind_game_state(state: Node) -> void:
	_unbind_game_state()
	_game_state = state if (state != null and is_instance_valid(state)) else null
	if _game_state == null:
		return

	if _game_state.has_signal("ap_changed") and not _game_state.is_connected("ap_changed", _on_ap_changed):
		_game_state.connect("ap_changed", _on_ap_changed)
	if _game_state.has_signal("cold_chilled") and not _game_state.is_connected("cold_chilled", _on_cold_chilled):
		_game_state.connect("cold_chilled", _on_cold_chilled)
	if _game_state.has_signal("inventory_changed") and not _game_state.is_connected("inventory_changed", _on_inventory_changed):
		_game_state.connect("inventory_changed", _on_inventory_changed)
	if _game_state.has_signal("vitals_changed") and not _game_state.is_connected("vitals_changed", _on_vitals_changed):
		_game_state.connect("vitals_changed", _on_vitals_changed)
	if _game_state.has_signal("day_advanced") and not _game_state.is_connected("day_advanced", _on_day_advanced):
		_game_state.connect("day_advanced", _on_day_advanced)
	if _game_state.has_signal("trait_discovered") and not _game_state.is_connected("trait_discovered", _on_trait_discovered):
		_game_state.connect("trait_discovered", _on_trait_discovered)
	if _game_state.has_signal("stats_changed") and not _game_state.is_connected("stats_changed", _on_stats_changed):
		_game_state.connect("stats_changed", _on_stats_changed)
	if _game_state.has_signal("stat_grown") and not _game_state.is_connected("stat_grown", _on_stat_grown):
		_game_state.connect("stat_grown", _on_stat_grown)
	if _game_state.has_signal("save_mode_changed") and not _game_state.is_connected("save_mode_changed", _on_save_mode_changed):
		_game_state.connect("save_mode_changed", _on_save_mode_changed)
	if _game_state.has_signal("game_mode_changed") and not _game_state.is_connected("game_mode_changed", _on_game_mode_changed):
		_game_state.connect("game_mode_changed", _on_game_mode_changed)
	if _game_state.has_signal("effects_changed") and not _game_state.is_connected("effects_changed", _on_effects_changed):
		_game_state.connect("effects_changed", _on_effects_changed)
	if _game_state.has_signal("equipment_changed") and not _game_state.is_connected("equipment_changed", _on_equipment_changed):
		_game_state.connect("equipment_changed", _on_equipment_changed)
	if _game_state.has_signal("relic_added") and not _game_state.is_connected("relic_added", _on_relic_added):
		_game_state.connect("relic_added", _on_relic_added)
	_apply_dev_options()


func _unbind_game_state() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		_game_state = null
		return

	if _game_state.has_signal("ap_changed") and _game_state.is_connected("ap_changed", _on_ap_changed):
		_game_state.disconnect("ap_changed", _on_ap_changed)
	if _game_state.has_signal("cold_chilled") and _game_state.is_connected("cold_chilled", _on_cold_chilled):
		_game_state.disconnect("cold_chilled", _on_cold_chilled)
	if _game_state.has_signal("inventory_changed") and _game_state.is_connected("inventory_changed", _on_inventory_changed):
		_game_state.disconnect("inventory_changed", _on_inventory_changed)
	if _game_state.has_signal("vitals_changed") and _game_state.is_connected("vitals_changed", _on_vitals_changed):
		_game_state.disconnect("vitals_changed", _on_vitals_changed)
	if _game_state.has_signal("day_advanced") and _game_state.is_connected("day_advanced", _on_day_advanced):
		_game_state.disconnect("day_advanced", _on_day_advanced)
	if _game_state.has_signal("trait_discovered") and _game_state.is_connected("trait_discovered", _on_trait_discovered):
		_game_state.disconnect("trait_discovered", _on_trait_discovered)
	if _game_state.has_signal("stats_changed") and _game_state.is_connected("stats_changed", _on_stats_changed):
		_game_state.disconnect("stats_changed", _on_stats_changed)
	if _game_state.has_signal("stat_grown") and _game_state.is_connected("stat_grown", _on_stat_grown):
		_game_state.disconnect("stat_grown", _on_stat_grown)
	if _game_state.has_signal("save_mode_changed") and _game_state.is_connected("save_mode_changed", _on_save_mode_changed):
		_game_state.disconnect("save_mode_changed", _on_save_mode_changed)
	if _game_state.has_signal("game_mode_changed") and _game_state.is_connected("game_mode_changed", _on_game_mode_changed):
		_game_state.disconnect("game_mode_changed", _on_game_mode_changed)
	if _game_state.has_signal("effects_changed") and _game_state.is_connected("effects_changed", _on_effects_changed):
		_game_state.disconnect("effects_changed", _on_effects_changed)
	if _game_state.has_signal("equipment_changed") and _game_state.is_connected("equipment_changed", _on_equipment_changed):
		_game_state.disconnect("equipment_changed", _on_equipment_changed)
	if _game_state.has_signal("relic_added") and _game_state.is_connected("relic_added", _on_relic_added):
		_game_state.disconnect("relic_added", _on_relic_added)
	_game_state = null


func _bind_hex_map_view(map_view: Node) -> void:
	_unbind_hex_map_view()
	_hex_map_view = map_view if (map_view != null and is_instance_valid(map_view)) else null
	if _hex_map_view == null:
		return

	if _hex_map_view.has_signal("player_moved") and not _hex_map_view.is_connected("player_moved", _on_map_player_moved):
		_hex_map_view.connect("player_moved", _on_map_player_moved)
	if _hex_map_view.has_signal("move_rejected") and not _hex_map_view.is_connected("move_rejected", _on_map_move_rejected):
		_hex_map_view.connect("move_rejected", _on_map_move_rejected)
	if _hex_map_view.has_signal("tile_selected") and not _hex_map_view.is_connected("tile_selected", _on_map_tile_focused):
		_hex_map_view.connect("tile_selected", _on_map_tile_focused)
	if _hex_map_view.has_signal("tile_clicked") and not _hex_map_view.is_connected("tile_clicked", _on_map_tile_clicked):
		_hex_map_view.connect("tile_clicked", _on_map_tile_clicked)
	if _hex_map_view.has_signal("motion_started"):
		_hex_map_view.connect("motion_started", _begin_motion_lock)
		_hex_map_view.connect("motion_finished", _end_motion_lock)
	if _hex_map_view.has_signal("walk_stopped"):
		_hex_map_view.connect("walk_stopped", _on_map_walk_stopped)
		_hex_map_view.set("walk_guard", _get_walk_stop_reason)
	_apply_motion_setting()
	_apply_dev_options()
	_sync_map_interaction_lock()


func _unbind_hex_map_view() -> void:
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		_hex_map_view = null
		return

	if _hex_map_view.has_signal("player_moved") and _hex_map_view.is_connected("player_moved", _on_map_player_moved):
		_hex_map_view.disconnect("player_moved", _on_map_player_moved)
	if _hex_map_view.has_signal("move_rejected") and _hex_map_view.is_connected("move_rejected", _on_map_move_rejected):
		_hex_map_view.disconnect("move_rejected", _on_map_move_rejected)
	if _hex_map_view.has_signal("tile_selected") and _hex_map_view.is_connected("tile_selected", _on_map_tile_focused):
		_hex_map_view.disconnect("tile_selected", _on_map_tile_focused)
	if _hex_map_view.has_signal("tile_clicked") and _hex_map_view.is_connected("tile_clicked", _on_map_tile_clicked):
		_hex_map_view.disconnect("tile_clicked", _on_map_tile_clicked)
	if _hex_map_view.has_signal("motion_started"):
		_hex_map_view.disconnect("motion_started", _begin_motion_lock)
		_hex_map_view.disconnect("motion_finished", _end_motion_lock)
	if _hex_map_view.has_signal("walk_stopped"):
		_hex_map_view.disconnect("walk_stopped", _on_map_walk_stopped)
		_hex_map_view.set("walk_guard", Callable())
	_hex_map_view = null


func _on_ap_changed(current_ap: int, max_ap: int) -> void:
	_update_ap_display(current_ap, max_ap)
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var card_count: int = int(_game_state.call("get_card_count")) if (has_state and _game_state.has_method("get_card_count")) else 0
	var alive: bool = _is_player_alive() if has_state else true
	_set_controls_enabled(has_state, card_count, alive)


func _on_cold_chilled(before: float, after: float) -> void:
	_append_log("한파", "추위 속에서 움직여 체온이 떨어졌습니다 (%.1f→%.1f℃)" % [before, after], COLOR_CAUTION)


func _on_inventory_changed(card_count: int, max_cards: int, is_over_limit: bool) -> void:
	_update_inventory_display(card_count, max_cards, is_over_limit)
	_update_stats_display()
	_update_traces_display()
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	_update_alive_display(_is_player_alive() if has_state else true, has_state)


func _on_vitals_changed(vitals: Dictionary) -> void:
	_update_vitals_display(vitals)
	_refresh_active_effects_ui()
	_log_sanity_tier_change()


## 특징을 처음 겪으면 활동 로그에 알린다. 도감에 없는 이름은 조용히 넘어간다.
func _on_trait_discovered(trait_id: String) -> void:
	for table: Dictionary in [HexGrid.TERRAIN_TRAITS, SpecialTiles.TRAITS, CombatSession.ENEMY_TRAITS]:
		for owner_id: StringName in table:
			for entry: Array in table[owner_id]:
				if entry[0] == trait_id and not trait_id.begins_with("enter:") and not trait_id.begins_with("near:"):
					_append_log("도감", str(entry[1]) if table != CombatSession.ENEMY_TRAITS else "%s · %s" % [DiceCombat.get_enemy_preset(owner_id).get("name", owner_id), entry[1]], COLOR_OK)
					return


## 도감에 적을 특징 줄. 아직 겪지 못한 것은 내용을 가린다.
func _format_guide_traits(entries: Array) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for entry: Array in entries:
		lines.append("◆ %s" % entry[1] if _is_trait_known(entry[0]) else "◆ ??? (%s)" % _tr("ui.guide.locked", "아직 겪지 못한 특징"))
	return lines


func _is_trait_known(trait_id: String) -> bool:
	return _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("is_trait_discovered") and bool(_game_state.call("is_trait_discovered", trait_id))


func _on_stats_changed(_details: Array) -> void:
	_update_stats_display()
	_refresh_active_effects_ui()


## 성장은 기록에 바로 남기고, 알림은 창과 전투가 모두 닫힌 뒤에 띄운다.
func _on_stat_grown(stat_name: String, new_base: int) -> void:
	if not _pending_growth.has(stat_name):
		_pending_growth[stat_name] = new_base - 1
	_append_log("성장", _tr("ui.growth.up", "%s %d → %d", [_get_growth_stat_name(stat_name), new_base - 1, new_base]), COLOR_OK)


## 의지는 상단 바의 정신력 수치와 이름이 겹치지 않게 따로 적는다.
func _get_growth_stat_name(stat_name: String) -> String:
	return _tr("ui.stat.willpower_short", "의지") if stat_name == "willpower" else _tr("ui.stat.%s" % stat_name, stat_name)


func _gain_check_exp(check_res: Dictionary) -> void:
	if _game_state.has_method("gain_stat_exp"):
		_game_state.call("gain_stat_exp", str(check_res.get("stat", "")), StatGrowth.EXP_CHECK_SUCCESS if bool(check_res.get("success", false)) else StatGrowth.EXP_CHECK_FAIL)


func is_growth_notice_visible() -> bool:
	return _growth_notice_panel != null and _growth_notice_panel.visible


## 창·이벤트·전투가 떠 있거나 말이 움직이는 동안에는 알림을 띄우지 않는다.
func _is_notice_blocked() -> bool:
	return is_motion_locked() or _is_notice_covered()


func _is_notice_covered() -> bool:
	return is_any_dialog_open() or is_manual_combat_active() or has_pending_map_event() or (_combat_session_layer != null and _combat_session_layer.visible)


## 알림이 떠 있는데 이벤트나 다른 창이 열리면 감춘다. 읽을 시간이 모자랐으면 창이 닫힌 뒤 다시 띄운다.
func _hide_covered_notices() -> void:
	if is_death_warning_visible():
		if _death_warning_tween == null or _death_warning_tween.get_total_elapsed_time() < NOTICE_READ_SECONDS:
			_death_warning_acks.clear()
		dismiss_death_warning()
	if is_growth_notice_visible():
		if _growth_notice_tween == null or _growth_notice_tween.get_total_elapsed_time() < NOTICE_READ_SECONDS:
			_requeue_growth_notice()
		_dismiss_growth_notice()
	if is_relic_fanfare_visible():
		if _relic_fanfare.get_elapsed() < NOTICE_READ_SECONDS:
			_pending_relics.push_front(_shown_relic)
		_relic_fanfare.stop()


## 유물은 어디서 얻든 GameState.add_relic()을 거치므로 모두 여기로 모인다.
func _on_relic_added(relic: Dictionary) -> void:
	_pending_relics.append(relic)
	_show_relic_fanfare.call_deferred()


func is_relic_fanfare_visible() -> bool:
	return _relic_fanfare != null and _relic_fanfare.visible


func _clear_relic_fanfare() -> void:
	_pending_relics.clear()
	if _relic_fanfare != null:
		_relic_fanfare.stop()
	if _swarm_alert != null:
		_swarm_alert.stop()


## 얻은 유물을 하나씩 보여 준다. 이벤트, 전투, 말의 움직임, 다른 창이 끝난 뒤에 뜬다.
func _show_relic_fanfare() -> void:
	if _pending_relics.is_empty() or not _ui_built or is_relic_fanfare_visible() or _is_notice_blocked() or is_main_menu_open():
		return
	if _relic_fanfare == null:
		_relic_fanfare = RelicFanfare.new()
		_relic_fanfare.finished.connect(_show_relic_fanfare)
		_root_control.add_child(_relic_fanfare)
	_shown_relic = _pending_relics.pop_front()
	var rid: String = str(_shown_relic["id"])
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(34.0, 22.0, 34.0, 16.0)))
	panel.custom_minimum_size = Vector2(380.0, 0.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	for line: Array in [
		[_tr("ui.relic.gained", "%s 유물 획득!", [_get_relic_tier_text(rid)]), 20, _get_relic_tier_color(rid)],
		[_tr("ui.relic.%s.name" % rid, str(_shown_relic.get("name", rid))), 27, UiThemeB.COLOR_WOOD_DARK],
		[_tr("ui.relic.%s.desc" % rid, str(_shown_relic.get("desc", ""))), 19, COLOR_TEXT],
	]:
		var label: Label = _create_kit_label(line[0], line[1], line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
	var icon_tex: Texture2D = _load_cached_item_texture(RELIC_ICON_DIR + rid + ".png")
	_relic_fanfare.play(panel, _create_icon_rect(icon_tex if icon_tex != null else _load_cached_item_texture("res://art/ui/icons/slot_accessory.png"), RelicFanfare.ICON_PX), _can_play_motion(), GameStateScript.get_relic_tier(rid))
	_play_sfx(&"sfx_ending_safe")


func _requeue_growth_notice() -> void:
	_pending_growth.merge(_shown_growth, true)
	_pending_discoveries = _shown_discoveries + _pending_discoveries
	_shown_growth = {}
	_shown_discoveries = []


func _dismiss_growth_notice() -> void:
	if _growth_notice_tween != null:
		_growth_notice_tween.kill()
		_growth_notice_tween = null
	if _growth_notice_panel != null:
		_growth_notice_panel.visible = false


## 직접 닫은 알림은 다시 띄우지 않는다.
func _on_growth_notice_close_pressed() -> void:
	_shown_growth = {}
	_shown_discoveries = []
	_dismiss_growth_notice()


## 발견한 곳으로 화면만 옮긴다. 여러 곳이면 이어서 볼 수 있게 알림을 남겨 둔다.
func _on_discovery_goto_pressed(coord: Vector2i) -> void:
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.has_method("focus_coord"):
		_hex_map_view.call("focus_coord", coord)
	if _shown_discoveries.size() <= 1:
		_dismiss_growth_notice()
	else:
		_play_growth_notice()


func _show_growth_notice() -> void:
	if (_pending_growth.is_empty() and _pending_discoveries.is_empty()) or not _ui_built or _is_notice_blocked():
		return
	if is_growth_notice_visible():
		_requeue_growth_notice() # 아직 떠 있는 내용과 합쳐 보여 준다
	if _growth_notice_panel == null:
		_growth_notice_panel = PanelContainer.new()
		_growth_notice_panel.name = "GrowthNotice"
		_growth_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_growth_notice_panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(24.0, 14.0, 24.0, 14.0)))
		_root_control.add_child(_growth_notice_panel)
		_growth_notice_list = VBoxContainer.new()
		_growth_notice_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_growth_notice_list.add_theme_constant_override("separation", 6)
		_growth_notice_panel.add_child(_growth_notice_list)
	for old: Node in _growth_notice_list.get_children():
		old.free()
	var title: Label = _create_kit_label(_tr("ui.discovery.title", "새로운 장소를 찾았습니다") if _pending_growth.is_empty() else _tr("ui.growth.title", "행동으로 스탯이 올랐습니다"), 18, COLOR_MUTED)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_growth_notice_list.add_child(title_row)
	title_row.add_child(title)
	_add_corner_close_button(title_row, _on_growth_notice_close_pressed).custom_minimum_size = Vector2(46.0, 46.0)
	for stat_name: String in _pending_growth:
		var text: String = _tr("ui.growth.up", "%s %d → %d", [_get_growth_stat_name(stat_name), int(_pending_growth[stat_name]), int(_game_state.call("get_base_stat", stat_name))])
		_add_notice_row("res://art/ui/icons/icon_buff_stat_up.png", 38.0, "%s\n%s" % [text, _tr("ui.stat_use.%s" % stat_name, "")])
	for found: Dictionary in _pending_discoveries:
		var row: HBoxContainer = _add_notice_row("res://art/ui/icons/icon_search.png" if str(found["category"]) == "story" else HexMapView.get_poi_art_path(SpecialTiles.to_poi(found["type"]), _resolve_active_hex_grid().map_seed, found["coord"]), 64.0, _format_discovery(found))
		var goto_button: Button = _create_kit_goto_button(found["coord"])
		row.add_child(goto_button)
	_shown_growth = _pending_growth
	_shown_discoveries = _pending_discoveries
	_pending_growth = {}
	_pending_discoveries = []
	_growth_notice_panel.move_to_front()
	_growth_notice_panel.visible = true
	_layout_growth_notice()
	_play_growth_notice()


func _play_growth_notice() -> void:
	if _growth_notice_tween != null:
		_growth_notice_tween.kill()
		_growth_notice_tween = null
	_growth_notice_panel.modulate.a = 1.0
	if is_inside_tree():
		_growth_notice_panel.modulate.a = 0.0
		_growth_notice_tween = create_tween()
		_growth_notice_tween.tween_property(_growth_notice_panel, "modulate:a", 1.0, 0.35)
		_growth_notice_tween.tween_interval(DEATH_WARNING_SECONDS if _shown_discoveries.is_empty() else DISCOVERY_NOTICE_SECONDS)
		_growth_notice_tween.tween_property(_growth_notice_panel, "modulate:a", 0.0, 0.6)
		_growth_notice_tween.tween_callback(func() -> void: _growth_notice_panel.visible = false)


func _create_kit_goto_button(coord: Vector2i) -> Button:
	var button: Button = Button.new()
	button.name = "DiscoveryGotoButton"
	button.text = _tr("ui.discovery.goto", "발견 위치로 이동")
	button.pressed.connect(_on_discovery_goto_pressed.bind(coord))
	_apply_kit_button(button, true, 48.0, 18)
	button.custom_minimum_size.x = 176.0
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button


func _add_notice_row(icon_path: String, icon_size: float, text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	row.add_child(_create_icon_rect(_load_cached_item_texture(icon_path), icon_size))
	var label: Label = _create_kit_label(text, 20, COLOR_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	_growth_notice_list.add_child(row)
	return row


## 상단 바 바로 아래 가운데. 생명 위협 알림이 떠 있으면 그 아래에 놓는다.
func _layout_growth_notice() -> void:
	var width: float = float(_last_responsive_metrics["death_warning_width"]) + (200.0 if not _shown_discoveries.is_empty() else 0.0)
	_growth_notice_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_growth_notice_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_growth_notice_panel.custom_minimum_size = Vector2(width, 0.0)
	_growth_notice_panel.offset_left = -width * 0.5
	_growth_notice_panel.offset_right = width * 0.5
	_growth_notice_panel.offset_top = _get_clean_side_panel_top()
	if is_death_warning_visible():
		_growth_notice_panel.offset_top += _death_warning_panel.get_combined_minimum_size().y + 8.0
	_growth_notice_panel.offset_bottom = _growth_notice_panel.offset_top


# ==============================================================================
# 첫 플레이 안내: 켜는 조건과 순서는 first_guide.gd가 정한다. 지도를 막지 않고 확인 버튼도 없다
# ==============================================================================
func is_first_guide_visible() -> bool:
	return _first_guide_panel != null and _first_guide_panel.visible


func _refresh_first_guide() -> void:
	if not _ui_built:
		return
	var step: StringName = _pick_first_guide()
	if step == _first_guide_step:
		if step != &"":
			_fill_first_guide() # 언어나 창 크기가 바뀌었을 수 있다
		return
	if _first_guide_tween != null:
		var was_read: bool = _first_guide_tween.get_total_elapsed_time() >= NOTICE_READ_SECONDS
		_stop_first_guide_tween()
		if was_read and _is_timed_guide(_first_guide_step):
			_game_state.get("first_guide_done")[_first_guide_step] = true
			step = _pick_first_guide()
	_first_guide_step = step
	if step == &"":
		if _first_guide_panel != null:
			_first_guide_panel.visible = false
		return
	_build_first_guide()
	_fill_first_guide()
	_first_guide_panel.move_to_front()
	_first_guide_panel.visible = true
	_first_guide_panel.modulate.a = 1.0
	if is_inside_tree():
		_first_guide_panel.modulate.a = 0.0
		_first_guide_tween = create_tween()
		_first_guide_tween.tween_property(_first_guide_panel, "modulate:a", 1.0, 0.35)
		if _is_timed_guide(step):
			_first_guide_tween.tween_interval(FIRST_GUIDE_SECONDS)
			_first_guide_tween.tween_property(_first_guide_panel, "modulate:a", 0.0, 0.6)
			_first_guide_tween.tween_callback(_finish_first_guide.bind(step))


func _is_timed_guide(step: StringName) -> bool:
	return step in [FirstGuide.ITEMS, FirstGuide.TRACES, FirstGuide.ENEMY]


## 지금 띄울 안내. 창·이벤트가 떠 있거나 말이 움직이는 동안에는 없다.
func _pick_first_guide() -> StringName:
	if _game_state == null or not is_instance_valid(_game_state) or not (_game_state.get("first_guide_done") is Dictionary):
		return &""
	var day: int = int(_game_state.get("day"))
	if not FirstGuide.is_enabled(StringName(_game_state.call("get_difficulty")), day, bool(_user_settings["first_guide"])) or not _is_player_alive() or _is_player_victory():
		return &""
	var is_fighting: bool = is_manual_combat_active()
	if is_fighting:
		if is_motion_locked() or is_backpack_modal_open() or is_enemy_intel_open() or is_combat_guide_open():
			return &""
	elif _is_notice_blocked():
		return &""
	if not _first_guide_hold.is_empty():
		if _first_guide_hold == _get_first_guide_moment():
			return &""
		_first_guide_hold = []
	var foraging: ForagingSystem = _foraging_system as ForagingSystem
	var traces_limit: int = foraging.traces_limit if foraging != null else 0
	return FirstGuide.pick(_game_state.get("first_guide_done"), {
		"day": day,
		"ap": _get_current_ap(),
		"can_forage": foraging != null and foraging.can_forage_at(_get_current_player_coord(), true, true, _game_state),
		"is_fighting": is_fighting,
		"can_use_item": _has_usable_vital_item(),
		"traces_ratio": float(foraging.traces) / float(traces_limit) if traces_limit > 0 else 0.0,
		"enemy_distance": _get_seen_enemy_distance(),
	})


## 수치 설명창을 열면 바로 쓸 수 있는 가방 속 물건이 하나라도 있는지. 체온은 물건이 아니라 모닥불이 나오므로 뺀다.
func _has_usable_vital_item() -> bool:
	for key: String in _ribbon_cells:
		if key != "body_temp" and not _is_vital_full(key) and not get_vital_item_entries(key).is_empty():
			return true
	return false


func _get_first_guide_moment() -> Array:
	return [int(_game_state.get("day")), _get_current_ap(), _get_current_player_coord(), is_manual_combat_active()]


## 아무 곳이나 누르거나 X를 누르면 닫는다. 이어지는 클릭에 다음 안내까지 닫히지 않게, 움직이거나 행동할 때까지 기다린다.
func close_first_guide() -> void:
	if not is_first_guide_visible():
		return
	_first_guide_hold = _get_first_guide_moment()
	_finish_first_guide(_first_guide_step)


## 보이는 적 가운데 가장 가까운 적까지의 거리. 없으면 -1.
func _get_seen_enemy_distance() -> int:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	var nearest: int = -1
	if grid == null:
		return nearest
	for entry: Dictionary in grid.get_hostile_entities():
		if grid.get_visibility(entry["coord"]) == HexGrid.VisibilityState.VISIBLE:
			var distance: int = HexGrid.hex_distance(grid.player_coord, entry["coord"])
			nearest = distance if nearest < 0 else mini(nearest, distance)
	return nearest


## 알려 준 행동을 했거나 눌러서 닫았거나 다 읽을 시간이 지났을 때 부른다. 먼저 해 본 행동은 안내하지 않는다.
func _finish_first_guide(step: StringName) -> void:
	if _game_state == null or not is_instance_valid(_game_state) or not (_game_state.get("first_guide_done") is Dictionary):
		return
	_game_state.get("first_guide_done")[step] = true
	if _first_guide_step == step:
		_stop_first_guide_tween()
		_first_guide_step = &""
		_first_guide_panel.visible = false
	_refresh_first_guide.call_deferred()


func _stop_first_guide_tween() -> void:
	if _first_guide_tween != null:
		_first_guide_tween.kill()
		_first_guide_tween = null


func _build_first_guide() -> void:
	if _first_guide_panel != null:
		return
	_first_guide_panel = PanelContainer.new()
	_first_guide_panel.name = "FirstGuideCard"
	_first_guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_guide_panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(22.0, 12.0, 22.0, 20.0)))
	_root_control.add_child(_first_guide_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	_first_guide_panel.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	_first_guide_title = _create_kit_label("", 20, COLOR_CAUTION)
	_first_guide_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_first_guide_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_first_guide_title)
	_add_corner_close_button(header, close_first_guide, _tr("ui.first_guide.close"))
	_first_guide_text = _create_kit_label("", MIN_FONT_SIZE, COLOR_TEXT)
	_first_guide_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_first_guide_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_first_guide_text)

	_first_guide_panel.minimum_size_changed.connect(_layout_first_guide, CONNECT_DEFERRED)


func _fill_first_guide() -> void:
	_first_guide_title.text = _tr("ui.first_guide.title", "", [_tr("ui.first_guide.%s" % _first_guide_step)])
	_first_guide_text.text = _tr("ui.first_guide.%s.desc" % _first_guide_step)
	_layout_first_guide()
	_layout_first_guide.call_deferred() # 줄바꿈 높이가 정해진 뒤 한 번 더 맞춘다


## 지도에서는 하단 버튼 바로 위 오른쪽. 전투 창에서는 무대 위쪽 가운데.
## 타일 정보창은 마우스를 올린 칸마다 길이가 바뀌므로 그 길이에 맞춰 옮기지 않는다.
func _layout_first_guide() -> void:
	if _first_guide_step == &"":
		return
	var screen: Vector2 = _last_responsive_metrics["viewport_size"]
	var margin: float = float(_last_responsive_metrics["margin"])
	var width: float = minf(FIRST_GUIDE_COMBAT_WIDTH if _first_guide_step == FirstGuide.FIGHT else FIRST_GUIDE_WIDTH, screen.x - margin * 2.0)
	var left: float = screen.x - margin - width

	_first_guide_panel.custom_minimum_size.x = width
	_first_guide_text.size.x = width - 44.0 # 줄바꿈 높이를 새 폭으로 바로 다시 잰다
	_first_guide_panel.size = Vector2(width, 0.0)
	var height: float = _first_guide_panel.get_combined_minimum_size().y
	if _first_guide_step == FirstGuide.FIGHT:
		_first_guide_panel.position = Vector2((screen.x - width) * 0.5, _combat_turn_prompt_label.get_global_rect().end.y + 20.0)
		return
	_first_guide_panel.position = Vector2(left, _bottom_action_panel.get_global_rect().position.y - height - 8.0)


## 스탯 설명 창에 붙는 성장 진행과 올리는 방법
func _get_growth_lines(stat_key: String) -> PackedStringArray:
	var growth: Dictionary = _game_state.call("get_stat_growth", stat_key) as Dictionary
	if int(growth["needed"]) <= 0:
		return PackedStringArray([_tr("ui.growth.max", "성장 +%d · 이 난이도의 최대치", [int(growth["level"])])])
	var ways: Dictionary = {
		"strength": [StatGrowth.EXP_MELEE_HIT], "agility": [StatGrowth.EXP_DODGE, StatGrowth.EXP_FLEE],
		"investigation": [StatGrowth.EXP_FORAGE], "medicine": [StatGrowth.EXP_MEDICINE],
		"finesse": [StatGrowth.EXP_CRAFT, StatGrowth.EXP_DISMANTLE], "willpower": [StatGrowth.EXP_ROUGH_NIGHT],
	}
	return PackedStringArray([
		_tr("ui.growth.progress", "성장 +%d (최대 +%d) · 경험 %d/%d · 오늘 %d/%d", [int(growth["level"]), int(growth["max"]), int(growth["exp"]), int(growth["needed"]), int(growth["today"]), StatGrowth.DAILY_EXP_CAP]),
		_tr("ui.growth.way.%s" % stat_key, "", ways[stat_key]),
		_tr("ui.growth.check", "%s 판정: 성공 +%d · 실패 +%d", [_get_growth_stat_name(stat_key), StatGrowth.EXP_CHECK_SUCCESS, StatGrowth.EXP_CHECK_FAIL]),
	])


func _on_effects_changed(_effects: Array) -> void:
	_refresh_active_effects_ui()


func _on_equipment_changed(_equipment: Dictionary) -> void:
	if _active_combat_session != null and _active_combat_session.has_method("sync_from_game_state"):
		_active_combat_session.call("sync_from_game_state", 0)
		_refresh_manual_combat_ui()
	if is_backpack_modal_open():
		_refresh_backpack_modal()


func _on_day_advanced(new_day: int) -> void:
	_update_day_display(new_day)
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	_update_threat_forecast_display(new_day, has_state)
	var alive: bool = _is_player_alive() if has_state else true
	_update_alive_display(alive, has_state)
	var card_count: int = int(_game_state.call("get_card_count")) if (has_state and _game_state.has_method("get_card_count")) else 0
	_set_controls_enabled(has_state, card_count, alive)


func _on_map_player_moved(coord: Vector2i) -> void:
	_finish_first_guide(FirstGuide.MOVE)
	_append_log("이동", "(%d, %d) 도착" % [coord.x, coord.y], COLOR_OK)
	_lab_visit_done = false
	var move_grid: Variant = _resolve_active_hex_grid()
	_play_sfx(&"sfx_move_road" if move_grid != null and bool(move_grid.call("is_road_tile", coord)) else &"sfx_move_grass")
	if move_grid != null and int(move_grid.get("last_scout_count")) > 0:
		_append_log("정찰", _tr("ui.log.windmill", "풍차에 올라 새로운 칸 %d곳을 찾았습니다", [int(move_grid.get("last_scout_count"))]), COLOR_OK)
	if move_grid != null and bool(move_grid.get("last_ruins_ambush")):
		_append_log("위협 출현", _tr("ui.log.ruins_ambush", "폐허에 숨어 있던 좀비가 덤벼듭니다"), COLOR_WARN)
	if move_grid != null and int(move_grid.get("last_witness_count")) > 0:
		_append_log("은엄폐", _tr("ui.log.witness", "숨는 모습을 적 %d체가 봤습니다. 그곳까지 쫓아옵니다", [int(move_grid.get("last_witness_count"))]), COLOR_CAUTION)
	if move_grid != null and bool(move_grid.get("last_move_left_fire")):
		_append_log("모닥불", "자리를 떠나 모닥불이 꺼졌습니다", COLOR_CAUTION)
	if move_grid != null and not (move_grid.get("last_river_crossing") as Dictionary).is_empty():
		_append_log("도하", _tr("ui.log.raft_broke", "%s을(를) 써서 건넜습니다", [_get_item_display_name({"id": move_grid.get("last_river_crossing")["item_id"]}, false)]), COLOR_CAUTION)
	if move_grid is HexGrid:
		_log_track_step(move_grid as HexGrid)
		_announce_discoveries(move_grid as HexGrid)
		_log_special_effect((move_grid as HexGrid).last_special_visit)
		if not SpecialTiles.get_danger_traces(move_grid as HexGrid, _game_state).is_empty():
			_game_state.call("discover_trait", "trace")
		if not _is_player_alive(): # 오염 지대에서 쓰러졌다
			refresh_from_state()
			_record_run_end_if_dead()
			_handle_ironman_autosave(&"move")
			return
	_action_spawned_enemy = false
	_last_move_was_loud = false
	_move_noise = {}
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging != null and foraging.has_method("apply_road_move_traces"):
		_encounter_deferred = true
		_last_move_was_loud = not (foraging.call("roll_accident", coord, &"move", _game_state) as Dictionary).is_empty()
		var road_traces: int = int(foraging.call("apply_road_move_traces"))
		_encounter_deferred = false
		if road_traces > 0:
			_append_log("도로", "연속 도로 이동 0AP · 흔적+%d" % road_traces, COLOR_CAUTION)
	_sync_tile_info_from_map_view()
	_refresh_active_effects_ui()
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	_refresh_survival_action_buttons(has_state and _is_player_alive() and not _is_player_victory() and not has_pending_map_event())
	_handle_ironman_autosave(&"move")
	if _trigger_map_enemy_overlap_combat(coord, &"player_move"):
		_move_noise = {} # 바로 싸우게 되었으니 소리를 알릴 까닭이 없다
		return
	if _flush_encounter():
		return # 다가오는 적을 먼저 처리하고, 결과창을 닫으면 _resume_tile_event()가 타일 이벤트를 잇는다
	if _try_finish_special_ending(coord):
		return
	_place_due_stories()
	if not _last_move_was_loud and move_grid is HexGrid and EventStory.meet_due(_game_state, move_grid as HexGrid, coord):
		_try_run_map_event(coord, &"move")
		return
	var tile_event: Dictionary = _try_run_map_event(coord, &"move")
	if not bool(tile_event.get("triggered", false)) and _try_story_event(coord, not _last_move_was_loud):
		return
	if _try_hunting(coord) or _try_meet_trader():
		return
	if not _last_move_was_loud and move_grid is HexGrid and (move_grid as HexGrid).try_reveal_hidden_event(coord):
		_try_run_map_event(coord, &"move")
		return
	if not _last_move_was_loud and not bool(tile_event.get("triggered", false)) and not has_pending_map_event():
		_try_move_spawn(coord)


## 전투·소음·타일 이벤트가 없던 이동에서만 시야 밖 적의 접근을 굴린다.
func _try_move_spawn(coord: Vector2i) -> void:
	if _foraging_system == null or not _foraging_system.has_method("try_move_spawn"):
		return
	var spawned: Dictionary = _foraging_system.call("try_move_spawn", coord, _game_state) as Dictionary
	if spawned.is_empty():
		return
	_action_spawned_enemy = true
	_append_log("위협 출현", "%s 어딘가에서 기척이 느껴집니다" % _get_direction_label(coord, spawned["coord"]), COLOR_WARN)
	_sync_tile_info_from_map_view()
	_handle_ironman_autosave(&"move_spawn")


## 여러 칸을 걷는 도중 한 칸을 밟을 때마다 지도가 부른다. 빈 값이 아니면 그 칸에서 멈춘다.
func _get_walk_stop_reason() -> StringName:
	if has_pending_map_event() or is_manual_combat_active() or has_pending_loot_offer() or is_any_dialog_open() or not _is_player_alive() or _is_player_victory():
		return &"event"
	if _action_spawned_enemy:
		return &"enemy"
	if _last_move_was_loud:
		return &"noise"
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	return &"tracks" if grid != null and grid.last_track_step == &"found" else &""


func _on_map_walk_stopped(reason: StringName) -> void:
	if reason == &"event" or reason == &"blocked": # 열린 창이 이유를 말해 준다
		return
	_append_log("이동", "%s · %s" % [_tr("ui.walk.%s" % reason), _tr("ui.walk.ap_left", "", [_get_current_ap()])], COLOR_CAUTION)


func _on_map_tile_focused(summary: Dictionary) -> void:
	update_tile_info(summary)


func _on_map_tile_clicked(_coord: Vector2i) -> void:
	close_action_info()


## 가방이 넘쳐 움직이지 못한 까닭을 화면 가운데에 잠깐 보여 준다.
func _show_bag_over_notice() -> void:
	if not _ui_built:
		return
	if _bag_over_notice == null:
		_bag_over_notice = PanelContainer.new()
		_bag_over_notice.name = "BagOverNotice"
		_bag_over_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bag_over_notice.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(28.0, 20.0, 28.0, 20.0)))
		_root_control.add_child(_bag_over_notice)
		_bag_over_notice_label = _create_kit_label("", 21, COLOR_WARN)
		_bag_over_notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bag_over_notice.add_child(_bag_over_notice_label)
	_bag_over_notice_label.text = _get_bag_over_text()
	_bag_over_notice.set_anchors_preset(Control.PRESET_CENTER)
	_bag_over_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bag_over_notice.offset_left = 0.0
	_bag_over_notice.offset_right = 0.0
	_bag_over_notice.offset_top = 134.0 # 유물 연출 아래, 하단 버튼 위
	_bag_over_notice.offset_bottom = 134.0
	_bag_over_notice.move_to_front()
	_bag_over_notice.visible = true
	_bag_over_notice.modulate.a = 1.0
	if _bag_over_notice_tween != null:
		_bag_over_notice_tween.kill()
	if is_inside_tree():
		_bag_over_notice_tween = create_tween()
		_bag_over_notice_tween.tween_interval(BAG_OVER_NOTICE_SECONDS)
		_bag_over_notice_tween.tween_property(_bag_over_notice, "modulate:a", 0.0, 0.4)
		_bag_over_notice_tween.tween_callback(_bag_over_notice.hide)


func _get_bag_over_text() -> String:
	return _tr("ui.move.bag_over", "가방 초과 +%d장 · 줄여야 이동할 수 있습니다", [int(_game_state.call("get_card_count")) - int(_game_state.call("get_card_limit"))])


func _is_bag_over_limit() -> bool:
	return _game_state != null and is_instance_valid(_game_state) and not bool(_game_state.call("can_move_with_inventory"))


func _on_map_move_rejected(_coord: Vector2i, reason: StringName) -> void:
	if reason == &"not_adjacent" and _is_bag_over_limit(): # 먼 칸도 막힌 까닭은 가방이다
		reason = &"inventory_over_limit"
	match reason:
		&"inventory_over_limit":
			_append_log("이동", "차단: %s" % _get_bag_over_text(), COLOR_WARN)
			_show_bag_over_notice()
		&"insufficient_ap":
			_append_log("이동", "차단: AP 부족 (턴 종료 필요)", COLOR_WARN)
		&"impassable":
			_append_log("이동", "불가: 통행 불가 지형", COLOR_WARN)
		&"not_adjacent":
			_append_log("이동", "불가: 남은 AP로 갈 수 없는 칸", COLOR_MUTED)
		&"modal_locked":
			_append_log("이동", "잠금: 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		_:
			pass


func _on_add_one_pressed() -> void:
	add_test_card(true)


func _on_remove_one_pressed() -> void:
	remove_last_card()


func _on_add_five_pressed() -> void:
	add_test_cards(5, true)


func _on_fill_over_limit_pressed() -> void:
	fill_to_over_limit()


func _on_clear_cards_pressed() -> void:
	clear_cards()


func _on_use_item_pressed() -> void:
	trigger_use_card()


func _on_usable_card_selected(index: int) -> void:
	if index >= 0 and index < _usable_card_entries.size():
		_selected_usable_inventory_index = int(_usable_card_entries[index].get("index", -1))
	else:
		_selected_usable_inventory_index = -1
	_update_usable_card_hint()


func _ensure_foraging_system() -> RefCounted:
	if _foraging_system != null:
		if _hex_map_view != null and is_instance_valid(_hex_map_view) and _foraging_system.has_method("set_hex_grid"):
			var current_grid: Variant = _hex_map_view.get("grid")
			if current_grid != null:
				_foraging_system.call("set_hex_grid", current_grid)
		return _foraging_system

	if _hex_map_view == null and auto_bind_sibling_map_view:
		_bind_hex_map_view(_find_sibling_hex_map_view())
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		return null

	var grid_variant: Variant = _hex_map_view.get("grid")
	if grid_variant == null:
		return null

	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script == null:
		return null

	var created: Variant = foraging_script.new(grid_variant, _game_state, -1)
	if created is RefCounted:
		_bind_foraging_system(created as RefCounted)
		_update_traces_display()
	return _foraging_system


func _bind_foraging_system(foraging_system: RefCounted) -> void:
	_unbind_foraging_system()
	_foraging_system = foraging_system
	if _foraging_system == null:
		return

	if _foraging_system.has_signal("traces_changed") and not _foraging_system.is_connected("traces_changed", _on_traces_changed):
		_foraging_system.connect("traces_changed", _on_traces_changed)
	if _foraging_system.has_signal("noise_made") and not _foraging_system.is_connected("noise_made", _on_noise_made):
		_foraging_system.connect("noise_made", _on_noise_made)
	if _foraging_system.has_signal("traces_limit_reached") and not _foraging_system.is_connected("traces_limit_reached", _on_foraging_traces_limit_reached):
		_foraging_system.connect("traces_limit_reached", _on_foraging_traces_limit_reached)
	if _foraging_system.has_method("sync_traces_limit_to_difficulty"):
		_foraging_system.call("sync_traces_limit_to_difficulty", _game_state)


func _unbind_foraging_system() -> void:
	if _foraging_system == null:
		return
	if _foraging_system.has_signal("traces_changed") and _foraging_system.is_connected("traces_changed", _on_traces_changed):
		_foraging_system.disconnect("traces_changed", _on_traces_changed)
	if _foraging_system.has_signal("noise_made") and _foraging_system.is_connected("noise_made", _on_noise_made):
		_foraging_system.disconnect("noise_made", _on_noise_made)
	if _foraging_system.has_signal("traces_limit_reached") and _foraging_system.is_connected("traces_limit_reached", _on_foraging_traces_limit_reached):
		_foraging_system.disconnect("traces_limit_reached", _on_foraging_traces_limit_reached)
	_foraging_system = null


func _on_traces_changed(_traces: int, _limit: int) -> void:
	_update_traces_display()
	if _ui_built and _game_state != null: # 흔적이 가득 차면 텐트가 소용없다
		_refresh_tent_button(not _dock_end_turn_button.disabled)
		_layout_action_bar()


func _on_noise_made(report: Dictionary) -> void:
	if report["cause"] != &"gun": # 총소리는 전투가 끝난 뒤 _follow_gun_noise()가 한 번에 알린다
		_report_noise(report)


## 소리가 난 칸에 링과 단계를 띄우고, 누가 들었는지 기록한다. 새 적이 나타났으면 숨을지 맞설지 고르게 한다.
func _report_noise(report: Dictionary) -> void:
	var enemy: Dictionary = report["enemy"]
	var coord: Vector2i = report["coord"]
	var is_heard: bool = int(report["listeners"]) > 0 or not enemy.is_empty()
	_append_log("소음", "%s: %s" % [_tr("ui.noise.cause.%s" % report["cause"]), _describe_noise(report)], COLOR_WARN if is_heard else COLOR_CAUTION)
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.has_method("pulse_noise"):
		_hex_map_view.call("pulse_noise", coord, _tr("ui.noise.size", "소음 %d단계", [int(report["level"])]))
		_play_sfx(&"sfx_noise_alert")
	if enemy.is_empty():
		if report["cause"] == &"move":
			_move_noise = report
			if not _encounter_deferred:
				_flush_encounter()
		return
	_next_encounter_seq += 1
	_action_spawned_enemy = true
	_show_swarm_alert((report["swarm"] as Array).size())
	if report["cause"] == &"gun":
		return
	_encounter_queued = true
	_encounter_source = coord
	_encounter_noise = report
	_encounter_enemy = enemy["coord"]
	if not _encounter_deferred:
		_flush_encounter()


## 좀비가 몰려올 때의 큰 경고. 지도에 몰려오는 모습이 먼저 보이게 이어지는 창은 잠깐 미룬다. 탭하면 건너뛴다.
func _show_swarm_alert(count: int) -> void:
	if not _ui_built or _root_control == null:
		return
	if _swarm_alert == null:
		_swarm_alert = SwarmAlert.new()
		_root_control.add_child(_swarm_alert)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(44.0, 18.0, 44.0, 14.0)))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	for line: Array in [
		[_tr("ui.noise.swarm_title", "좀비들이 몰려온다!"), 34, COLOR_WARN],
		[_tr("ui.noise.swarm_count", "소리를 들은 좀비 %d체가 사방에서 다가옵니다", [count]), 21, COLOR_TEXT],
	]:
		var label: Label = _create_kit_label(line[0], line[1], line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
	_swarm_alert.play(panel, _can_play_motion())
	if _can_play_motion() and is_inside_tree() and not is_motion_locked():
		_hold_motion_lock(SwarmAlert.HOLD_SEC)
		_swarm_alert.move_to_front()


func _describe_noise(report: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray([_tr("ui.noise.size", "소음 %d단계", [int(report["level"])])])
	if int(report["listeners"]) > 0:
		parts.append(_tr("ui.noise.heard", "%d칸 안의 적 %d무리가 그 칸으로 옵니다", [int(report["radius"]), int(report["listeners"])]))
	if not (report["enemy"] as Dictionary).is_empty():
		parts.append(_tr("ui.noise.swarm_count", "소리를 들은 좀비 %d체가 사방에서 다가옵니다", [(report["swarm"] as Array).size()]))
		if int(report["woken"]) > 0:
			parts.append(_tr("ui.noise.woken", "", [int(report["woken"])]))
	if parts.size() == 1:
		parts.append(_tr("ui.noise.unheard", "들은 적이 없습니다"))
	return " · ".join(parts)


## 흔적이 한도에 닿음: 25~50% 확률로 약탈자가 따라온다.
func _on_foraging_traces_limit_reached(coord: Vector2i, _traces: int, _limit: int) -> void:
	if _encounter_queued or _foraging_system == null:
		return
	if bool(_foraging_system.call("roll_tracker_event", _game_state)):
		_encounter_queued = true
		_encounter_source = coord
		if not _encounter_deferred:
			_flush_encounter()
	else:
		_append_log("흔적", _tr("ui.traces.log.not_followed", "흔적이 많이 남았지만 아직 따라오는 적은 없습니다"), COLOR_CAUTION)



func _clear_action_result_feedback() -> void:
	if _action_result_banner != null and is_instance_valid(_action_result_banner):
		_action_result_banner.visible = false
	if _action_result_label != null and is_instance_valid(_action_result_label):
		_action_result_label.text = ""


func _show_action_result_feedback(action_label: String, ok: bool, detail: String) -> void:
	if _action_result_banner == null or _action_result_label == null:
		return
	var accent: Color = COLOR_OK if ok else COLOR_CAUTION
	_action_result_banner.add_theme_stylebox_override("panel", _create_banner_style(accent))
	var icon_str: String = "✓" if ok else "!"
	_action_result_label.text = "%s %s: %s" % [icon_str, action_label, detail]
	_action_result_label.add_theme_color_override("font_color", accent)
	cancel_end_turn_dialog() # 같은 자리를 쓴다
	_action_result_banner.visible = not _is_event_window_open()
	_layout_action_result_banner()
	if is_inside_tree():
		_action_result_timer.start(ACTION_RESULT_SECONDS)


func _layout_action_result_banner() -> void:
	if _action_result_banner != null and not _last_responsive_metrics.is_empty():
		_layout_right_parchment_panel(_action_result_banner)


func _on_forage_pressed() -> void:
	var res: Dictionary = trigger_forage()
	if bool(res.get("ok", false)):
		var card_d: Dictionary = res.get("card", {}) as Dictionary
		_show_action_result_feedback(_get_action_name("forage"), true, _tr("ui.action.gained", "%s 획득 (AP-%d)", [_format_found_cards([card_d] + (res.get("bonus_cards", []) as Array)), int(res.get("ap_cost", 1))]))
	else:
		_show_action_result_feedback(_get_action_name("forage"), false, _format_survival_block_reason(StringName(res.get("reason", &""))))


func _on_next_day_pressed() -> void:
	if is_end_turn_confirm_visible():
		cancel_end_turn_dialog()
		return
	request_next_day_with_confirmation()


func _on_test_combat_pressed() -> void:
	trigger_test_combat()


func _on_retry_pressed() -> void:
	trigger_reset_retry(true, true)


func _on_save_pressed() -> void:
	trigger_save()


func _on_load_pressed() -> void:
	close_console_menu_modal()
	request_load_with_confirmation()


func _on_console_menu_pressed() -> void:
	if is_console_menu_open():
		close_console_menu_modal()
	else:
		open_console_menu_modal()


func _on_console_main_menu_pressed() -> void:
	close_console_menu_modal()
	open_main_menu()


# ==============================================================================
# GDD v0.3.6: 콘솔 우측 메뉴 모달(설정·저장·로드·메인화면 복귀), 잔여 AP 턴 종료 확인 팝업, 메인 메뉴
# ==============================================================================
func _build_console_menu_modal() -> void:
	if _console_menu_modal_layer != null or _root_control == null:
		return
	_console_menu_modal_layer = ColorRect.new()
	_console_menu_modal_layer.name = "ConsoleMenuModalLayer"
	_console_menu_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_console_menu_modal_layer.color = COLOR_KIT_SCRIM
	_console_menu_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_console_menu_modal_layer.visible = false
	_root_control.add_child(_console_menu_modal_layer)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console_menu_modal_layer.add_child(center)

	_console_menu_modal_panel = PanelContainer.new()
	_console_menu_modal_panel.name = "ConsoleMenuModalPanel"
	_console_menu_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_console_menu_modal_panel.add_theme_stylebox_override("panel", _create_navy_frame_style(Vector4(13.0, 10.0, 13.0, 13.0)))
	center.add_child(_console_menu_modal_panel)

	# 네이비 머리글 / 양피지 본문 / 네이비 발치
	var frame: VBoxContainer = VBoxContainer.new()
	frame.add_theme_constant_override("separation", 4)
	_console_menu_modal_panel.add_child(frame)
	var title: Dictionary = _create_kit_title_plate(&"", 18)
	_console_menu_title_label = title["label"] as Label
	frame.add_child(title["root"] as Control)
	var page: PanelContainer = PanelContainer.new()
	page.add_theme_stylebox_override("panel", _create_kit_page_style(14.0, 9.0))
	frame.add_child(page)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	page.add_child(body)

	# 1) 저장과 진행 상태
	body.add_child(_create_menu_section_title("ui.menu.section_save", "저장과 진행"))
	_save_button = _create_button("저장", _on_save_pressed)
	_load_button = _create_button("로드", _on_load_pressed)
	body.add_child(_create_kit_button_row([_save_button, _load_button], 5))
	_apply_kit_button(_save_button, true, 46.0, 18, &"save")
	_apply_kit_button(_load_button, true, 46.0, 18, &"folder")
	_console_menu_progress_label = _create_kit_label("", MIN_FONT_SIZE, COLOR_TEXT)
	_console_menu_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_console_menu_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_mode_button = _create_button("모드: 일반", _on_save_mode_pressed)
	_game_mode_button = _create_button("규칙: 50일", _on_game_mode_pressed)
	var progress_row: HBoxContainer = _create_kit_button_row([_save_mode_button, _game_mode_button], 5)
	progress_row.add_child(_console_menu_progress_label)
	progress_row.move_child(_console_menu_progress_label, 0)
	body.add_child(progress_row)
	_console_menu_save_load_button = _create_button("", func():
		close_console_menu_modal()
		open_save_load_modal()
	)
	_console_menu_save_load_button.name = "ConsoleMenuSaveLoadButton"
	_apply_kit_button(_console_menu_save_load_button, true, 46.0, 18, &"save")
	_console_menu_save_load_button.visible = false # 저장 칸 관리는 기능만 남기고 버튼은 내지 않는다
	body.add_child(_console_menu_save_load_button)

	# 2) 소리와 연출
	var system_box: VBoxContainer = VBoxContainer.new()
	system_box.add_theme_constant_override("separation", 5)
	body.add_child(_create_menu_section_title("ui.menu.section_audio", "소리와 연출"))
	_add_sound_and_motion_settings(body, system_box) # 개발자 버튼은 아래 화면과 시스템 칸으로 간다

	# 3) 화면과 시스템
	body.add_child(_create_menu_section_title("ui.menu.section_system", "화면과 시스템"))
	_locale_button = _create_button(_format_locale_button_text(get_locale_code()), _on_locale_button_pressed)
	_console_menu_toggle_log_button = _create_button("", func(): set_legacy_log_bar_visible(not _legacy_log_bar_user_visible))
	_console_menu_toggle_inspector_button = _create_button("", func(): set_legacy_inspector_visible(not _legacy_inspector_user_visible))
	system_box.add_child(_create_kit_button_row([_locale_button, _console_menu_toggle_log_button, _console_menu_toggle_inspector_button], 5))
	system_box.move_child(system_box.get_child(-1), 0)
	_apply_kit_button(_locale_button, false, 46.0, 18, &"globe")
	body.add_child(system_box)

	# 4) 도감과 기록
	body.add_child(_create_menu_section_title("ui.menu.section_records", "도감과 기록"))
	_console_menu_intel_button = _create_button("", func():
		close_console_menu_modal()
		open_enemy_intel_modal()
	)
	_console_menu_ending_button = _create_button("", func() -> void:
		close_console_menu_modal()
		open_ending_panel()
	)
	body.add_child(_create_kit_button_row([_console_menu_intel_button, _console_menu_ending_button], 5))
	_apply_kit_button(_console_menu_intel_button, false, 46.0, 18, &"skull")
	_apply_kit_button(_console_menu_ending_button, false, 46.0, 18, &"map")

	# 5) 기본값 / 나가기 / 계속하기
	_console_menu_reset_button = _create_button("", reset_sound_and_motion_settings)
	_console_menu_to_main_button = _create_button("", _on_console_main_menu_pressed)
	_console_menu_close_button = _create_button("", close_console_menu_modal)
	frame.add_child(_create_kit_button_row([_console_menu_reset_button, _console_menu_to_main_button, _console_menu_close_button], 8))
	_apply_kit_button(_console_menu_reset_button, false, 46.0, 18, &"tune")
	_apply_kit_button(_console_menu_to_main_button, false, 46.0, 18, &"back")
	_apply_kit_button(_console_menu_close_button, true, 46.0, 18, &"arrow")
	for quiet_button: Button in [_console_menu_reset_button, _console_menu_to_main_button]:
		quiet_button.self_modulate = Color(0.88, 0.88, 0.90)
	_add_round_close_button(_console_menu_modal_panel, close_console_menu_modal)
	_refresh_console_menu_texts()


## 구획 제목과 그 옆으로 뻗은 가는 선
func _create_menu_section_title(key: String, fallback: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label: Label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_WOOD_DARK)
	label.add_theme_font_override("font", _get_menu_title_font())
	_bind_tr(label, key, fallback)
	row.add_child(label)
	var line: HSeparator = HSeparator.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	return row


## 소리와 연출, UI 크기만 처음 값으로 되돌린다. 저장·규칙·언어는 건드리지 않는다.
func reset_sound_and_motion_settings() -> void:
	for key: String in ["bgm_volume", "sfx_volume", "muted"]:
		_set_sound_setting(key, UserSettings.DEFAULTS[key], false)
	set_reduce_motion(UserSettings.DEFAULTS["reduce_motion"])
	set_ui_scale(UserSettings.DEFAULTS["ui_scale"])


func _refresh_console_menu_texts() -> void:
	if _console_menu_modal_layer == null or not is_instance_valid(_console_menu_modal_layer):
		return
	_console_menu_title_label.text = _tr("ui.menu.title", "메뉴 · 설정")
	_save_button.text = _tr("ui.menu.save", "저장")
	_load_button.text = _tr("ui.menu.load", "로드")
	_console_menu_progress_label.text = _tr("ui.menu.progress", "지금 %d일째", [int(_game_state.get("day")) if _game_state != null and is_instance_valid(_game_state) else 1])
	_console_menu_reset_button.text = _tr("ui.menu.reset", "기본값으로")
	_console_menu_save_load_button.text = _tr("ui.menu.slots", "세이브 슬롯 관리")
	_console_menu_toggle_log_button.text = _tr("ui.menu.log_panel", "활동 로그 패널")
	_console_menu_toggle_inspector_button.text = _tr("ui.menu.tile_panel", "타일 상세창")
	_apply_kit_button(_console_menu_toggle_log_button, false, 46.0, 18, &"box_on" if _legacy_log_bar_user_visible else &"box_off")
	_apply_kit_button(_console_menu_toggle_inspector_button, false, 46.0, 18, &"box_on" if _legacy_inspector_user_visible else &"box_off")
	_console_menu_intel_button.text = _tr("ui.menu.intel", "도감")
	_console_menu_ending_button.text = _tr("ui.ending.panel", "엔딩 단서")
	_console_menu_to_main_button.text = _tr("ui.menu.to_main", "메인 화면으로")
	_console_menu_close_button.text = _tr("ui.menu.resume", "계속하기")


func is_console_menu_open() -> bool:
	return _console_menu_modal_layer != null and is_instance_valid(_console_menu_modal_layer) and _console_menu_modal_layer.visible


func open_console_menu_modal() -> bool:
	if not _ui_built or _root_control == null:
		return false
	_finish_pre_combat_dice()
	if _console_menu_modal_layer == null:
		_build_console_menu_modal()
	if _console_menu_modal_layer == null:
		return false
	_refresh_console_menu_texts()
	apply_responsive_layout() # 처음 여는 메뉴에도 UI 크기를 맞춘다
	_console_menu_modal_layer.visible = true
	return true


func close_console_menu_modal() -> void:
	if _console_menu_modal_layer != null and is_instance_valid(_console_menu_modal_layer):
		_console_menu_modal_layer.visible = false


func _ensure_end_turn_confirm_dialog() -> void:
	if _end_turn_confirm_layer != null or not _ui_built or _root_control == null:
		return
	# 행동 팝업과 같은 자리·같은 모양. 턴 종료 버튼을 다시 누르거나 X로 닫는다
	_end_turn_confirm_layer = Control.new()
	_end_turn_confirm_layer.name = "EndTurnPopup"
	_end_turn_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_turn_confirm_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_turn_confirm_layer.visible = false
	_root_control.add_child(_end_turn_confirm_layer)
	_root_control.move_child(_end_turn_confirm_layer, _action_result_banner.get_index() + 1) # 나중에 열리는 창보다 아래

	_end_turn_confirm_panel = PanelContainer.new()
	_end_turn_confirm_panel.name = "EndTurnConfirmPanel"
	_end_turn_confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_turn_confirm_panel.add_theme_stylebox_override("panel", _create_parchment_style(Vector4(20.0, 15.0, 20.0, 16.0)))
	_end_turn_confirm_layer.add_child(_end_turn_confirm_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_end_turn_confirm_panel.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)
	_end_turn_confirm_title_label = _create_kit_label("", MIN_FONT_SIZE, UiThemeB.COLOR_WOOD_DARK)
	_end_turn_confirm_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_end_turn_confirm_title_label)
	var sleep_info: Button = _create_alert_mark_button()
	sleep_info.name = "SleepInfoButton"
	sleep_info.custom_minimum_size = Vector2(42.0, 40.0)
	header.add_child(sleep_info)
	_register_popover_target("sleep:popup", sleep_info, _build_sleep_popover)
	_add_corner_close_button(header, cancel_end_turn_dialog)

	_end_turn_token_row = HBoxContainer.new()
	_end_turn_token_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_turn_token_row.add_theme_constant_override("separation", 5)
	vbox.add_child(_end_turn_token_row)

	_end_turn_confirm_body_label = _create_kit_label("", MIN_FONT_SIZE, COLOR_TEXT)
	_end_turn_confirm_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_turn_confirm_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_end_turn_confirm_body_label)

	_end_turn_yes_button = _create_button("", func(): confirm_end_turn_dialog())
	_apply_kit_button(_end_turn_yes_button, true, 58.0, 20, &"moon")
	vbox.add_child(_end_turn_yes_button)


func _refresh_end_turn_confirm(remaining_ap: int) -> void:
	_end_turn_confirm_title_label.text = _tr("ui.turn_end.title", "오늘은 여기까지?")
	_end_turn_confirm_body_label.text = _tr("ui.turn_end.warning", "행동력(AP) %d이 남았습니다.\n남긴 만큼 푹 쉬어 체력을 더 회복합니다.", [remaining_ap])
	if _game_state.has_method("preview_rest"):
		var bed: Dictionary = _get_known_sleep_summary()
		bed["tent"] = bool(bed.get("tent", false)) and _can_tent_help(bed)
		_end_turn_confirm_body_label.text += "\n" + tr(_format_rest_report(_game_state.call("preview_rest", _get_camp_context(bed))))
	_end_turn_yes_button.text = _tr("ui.end_turn.badge", "턴 종료")
	for old: Node in _end_turn_token_row.get_children():
		old.free()
	var total: int = maxi(remaining_ap, int(_game_state.get("max_ap")))
	for i: int in range(total):
		_end_turn_token_row.add_child(UiGlyph.make(&"token" if i < remaining_ap else &"token_empty", 34.0, COLOR_TEXT))
	_layout_right_parchment_panel(_end_turn_confirm_panel)


## 잠자리 판정 미리보기에 쓰는 지금 칸의 정보. 플레이어가 못 본 적은 알려 주지 않는다.
func _get_known_sleep_summary() -> Dictionary:
	var summary: Dictionary = _get_current_tile_summary_for_sleep()
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid != null:
		summary["nearby_hostile"] = HexGrid.get_neighbors(grid.player_coord).any(func(coord: Vector2i) -> bool:
			return grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE and not grid.get_hostile_entity_at(coord).is_empty())
	return summary


## 잠자리 판정 설명창: 판정에 드는 항목을 보는 순서대로 적고, 결과를 정한 줄에 ▶를 붙인다. 끝에 합친 결과를 적는다.
func _build_sleep_popover() -> Dictionary:
	var tile: Dictionary = _get_known_sleep_summary()
	var marks: Dictionary = _get_current_traces_summary_for_sleep()
	var zone: Dictionary = _game_state.call("evaluate_sleep_zone", tile, marks) as Dictionary
	var rule: StringName = zone["rule"]
	var zone_name: String = _tr("ui.night.zone.%s" % zone["zone"])
	var is_covered: bool = rule == &"building"
	var outdoor: String = "%.1f" % float(_game_state.call("get_outdoor_temp"))
	# 적과 흔적이 없었다면 여기서 안전하게 잘 수 있었는지
	var calm: Dictionary = _game_state.call("evaluate_sleep_zone", tile.merged({"entity": {}, "nearby_hostile": false}, true), {}) as Dictionary
	var bed: String = "" if calm["rule"] != &"building" else tr(str(tile.get("poi_label", "")))
	if calm["rule"] == &"building" and bed.is_empty():
		bed = tr(str(TradeSystem.LABELS.get(tile.get("trader", &""), calm["reason"])))
	if calm["reason"] == GameStateScript.TENT_SLEEP_REASON:
		bed = tr("야영 텐트")
	var terrain: String = "%s (%s)" % [tr(str(tile.get("terrain_label", ""))), tr(str(tile.get("risk_label", "")))]
	var rows: Array = [
		[&"enemy", _tr("ui.night.enemy.%s" % ("near" if rule == &"enemy" else "none"))],
		[&"traces", _tr("ui.night.traces.%s" % ("full" if rule == &"traces" else "ok"), "", [int(marks.get("traces", 0)), int(marks.get("limit", 0))])],
		[&"building", _tr("ui.night.building.none") if bed.is_empty() else _tr("ui.night.building.%s" % ("safe" if is_covered else "useless"), "", [bed])],
		[&"cold", _tr("ui.night.cold.%s" % ("blocked" if is_covered else ("yes" if rule == &"cold" else "no")), "", [outdoor])],
		[&"terrain", _tr("ui.night.terrain.%s" % ("blocked" if is_covered else "open"), "", [terrain])],
	]
	var lines: PackedStringArray = PackedStringArray()
	for row: Array in rows:
		lines.append(("▶ " if row[0] == rule else "· ") + str(row[1]))
	return {
		"icon": _get_hud_icon("icon_shelter"), "title": _tr("ui.night.title"), "width": SLEEP_POPOVER_WIDTH,
		"sections": [
			[_tr("ui.night.order"), "\n".join(lines)],
			[_tr("ui.night.result", "", [zone_name]), _tr("ui.night.effect.%s" % zone["zone"], "", [int(zone["stress_relief"])] if zone["zone"] == &"safe" else [])],
			[_tr("ui.night.notes"), _tr("ui.night.notes.desc", "", [GameStateScript.SHELTER_DEFENSE])],
		],
	}


func is_end_turn_confirm_visible() -> bool:
	return _end_turn_confirm_layer != null and is_instance_valid(_end_turn_confirm_layer) and _end_turn_confirm_layer.visible


## 잔여 AP가 남아 있으면 행동 팝업과 같은 자리에 턴 종료 팝업을 띄우고, AP 0이면 즉시 턴을 종료한다.
func request_next_day_with_confirmation() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("일차", "GameState 없음", COLOR_WARN)
		return {"ok": false, "needs_confirm": false, "advanced": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		_append_log("일차", "게임 오버: 다시 시작해야 합니다", COLOR_WARN)
		return {"ok": false, "needs_confirm": false, "advanced": false, "reason": &"player_dead"}
	if _is_player_victory():
		_append_log("일차", "이미 클리어 완료: 새 회차를 시작하세요", COLOR_OK)
		return {"ok": false, "needs_confirm": false, "advanced": false, "reason": &"already_victory"}
	if has_pending_map_event():
		_append_log("일차", "진행 중인 이벤트 선택을 먼저 완료하세요", COLOR_CAUTION)
		return {"ok": false, "needs_confirm": false, "advanced": false, "reason": &"pending_map_event"}

	var remaining_ap: int = _get_current_ap()
	if remaining_ap > 0 and _ui_built and _root_control != null:
		_ensure_end_turn_confirm_dialog()
		if _end_turn_confirm_layer != null:
			_clear_action_result_feedback() # 같은 자리를 쓰므로 하나만 띄운다
			_refresh_end_turn_confirm(remaining_ap)
			_end_turn_confirm_layer.visible = true
			_refresh_end_turn_prompt()
			return {"ok": true, "needs_confirm": true, "advanced": false, "remaining_ap": remaining_ap}

	var next_day: int = trigger_next_day()
	return {"ok": next_day >= 0, "needs_confirm": false, "advanced": next_day > 0, "remaining_ap": remaining_ap, "day": next_day}


func confirm_end_turn_dialog() -> int:
	if _end_turn_confirm_layer != null and is_instance_valid(_end_turn_confirm_layer):
		_end_turn_confirm_layer.visible = false
	return trigger_next_day()


func cancel_end_turn_dialog() -> void:
	if is_end_turn_confirm_visible():
		_end_turn_confirm_layer.visible = false
		_refresh_end_turn_prompt()


func _ensure_main_menu_overlay() -> void:
	if _main_menu_layer != null or not _ui_built or _root_control == null:
		return
	# 시안 B 풀스크린 테이블탑 메인 타이틀:
	# 흰 팝업 창으로 맵을 가리지 않고, 따뜻한 테이블탑·양피지 지도 위에 타이틀 배너 + 중앙 5버튼 + 우하단 핀 메모 + 우상단 동기화 배지를 직접 배치한다.
	_main_menu_layer = ColorRect.new()
	_main_menu_layer.name = "MainMenuOverlayLayer"
	_main_menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_menu_layer.color = Color(0.95, 0.90, 0.80, 0.18)
	_main_menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_main_menu_layer.visible = false
	_root_control.add_child(_main_menu_layer)

	# 풀스크린 일러스트 배경 (WildCamp 시안 main_menu_bg.png 우선, 이전 bg_main_menu_b.png 폴백)
	var bg_tex: Texture2D = _load_cached_item_texture("res://art/ui/main_menu_bg.png")
	if bg_tex == null:
		bg_tex = _load_cached_item_texture("res://assets/ui/bg_main_menu_b.png")
	if bg_tex != null:
		_main_menu_layer.color = Color(0.0, 0.0, 0.0, 0.0)
		var bg_rect: TextureRect = TextureRect.new()
		bg_rect.name = "MainMenuBgArt"
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_main_menu_layer.add_child(bg_rect)

	# 1) 우상단 동기화/세이브 상태 리본 배지
	var status_badge: PanelContainer = PanelContainer.new()
	status_badge.name = "MainMenuStatusBadge"
	status_badge.anchor_left = 1.0
	status_badge.anchor_top = 0.0
	status_badge.anchor_right = 1.0
	status_badge.anchor_bottom = 0.0
	status_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	status_badge.offset_top = 14.0
	status_badge.offset_right = -18.0
	status_badge.offset_left = -18.0
	status_badge.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_WOOD_FRAME, 2, 8, 16.0, 8.0))
	_main_menu_layer.add_child(status_badge)
	_main_menu_status_badge = status_badge

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 6)
	status_badge.add_child(status_row)
	var cloud_tex: Texture2D = _get_menu_slice_texture("icon_autosave", 0.4)
	if cloud_tex != null:
		_main_menu_status_icon = TextureRect.new()
		_main_menu_status_icon.texture = cloud_tex
		_main_menu_status_icon.modulate = MENU_ICON_COLOR
		_main_menu_status_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_main_menu_status_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		status_row.add_child(_main_menu_status_icon)
	_main_menu_status_label = _create_label("자동 저장 기록 없음", 11, UiThemeB.COLOR_INK)
	_main_menu_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main_menu_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_main_menu_status_label.add_theme_constant_override("line_spacing", -2)
	status_row.add_child(_main_menu_status_label)

	# 2) 상단 중앙 타이틀 로고 (WildCamp, 이미지가 없으면 텍스트 폴백)
	var title_anchor: VBoxContainer = VBoxContainer.new()
	title_anchor.name = "MainMenuTitleCrest"
	title_anchor.anchor_left = 0.5
	title_anchor.anchor_top = 0.0
	title_anchor.anchor_right = 0.5
	title_anchor.anchor_bottom = 0.0
	title_anchor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title_anchor.offset_top = 20.0
	title_anchor.alignment = BoxContainer.ALIGNMENT_CENTER
	title_anchor.add_theme_constant_override("separation", 6)
	title_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_menu_layer.add_child(title_anchor)
	_main_menu_title_anchor = title_anchor

	var badge_tex: Texture2D = _load_cached_item_texture(TITLE_BADGE_PATH)
	var logo_tex: Texture2D = _load_cached_item_texture(TITLE_LOGO_PATH) if badge_tex == null else null
	_main_menu_has_badge_logo = badge_tex != null
	if badge_tex != null:
		_main_menu_logo_rect = TextureRect.new()
		_main_menu_logo_rect.name = "MainMenuLogoArt"
		_main_menu_logo_rect.texture = badge_tex
		_main_menu_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_main_menu_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_main_menu_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_main_menu_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_anchor.add_child(_main_menu_logo_rect)
	elif logo_tex != null:
		var logo_rect: TextureRect = TextureRect.new()
		logo_rect.name = "MainMenuLogoArt"
		var logo_atlas: AtlasTexture = AtlasTexture.new()
		logo_atlas.atlas = logo_tex
		logo_atlas.region = Rect2(TITLE_LOGO_REGION.position * logo_tex.get_size(), TITLE_LOGO_REGION.size * logo_tex.get_size())
		logo_rect.texture = logo_atlas
		var logo_shader: Shader = Shader.new()
		logo_shader.code = TITLE_LOGO_SHADER
		var logo_material: ShaderMaterial = ShaderMaterial.new()
		logo_material.shader = logo_shader
		logo_rect.material = logo_material
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_main_menu_logo_rect = logo_rect
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title_anchor.add_child(logo_rect)
	else:
		var crest_box: PanelContainer = PanelContainer.new()
		crest_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var crest_style: StyleBoxFlat = UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_WOOD_FRAME, 3, 18, 34.0, 10.0)
		crest_style.shadow_color = Color(0.24, 0.16, 0.08, 0.30)
		crest_style.shadow_size = 10
		crest_style.shadow_offset = Vector2(0.0, 4.0)
		crest_box.add_theme_stylebox_override("panel", crest_style)
		title_anchor.add_child(crest_box)

		var crest_title: Label = Label.new()
		crest_title.text = GAME_TITLE
		crest_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		crest_title.add_theme_font_size_override("font_size", 46)
		crest_title.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
		crest_title.add_theme_color_override("font_shadow_color", Color(0.83, 0.69, 0.22, 0.45))
		crest_title.add_theme_constant_override("shadow_offset_x", 2)
		crest_title.add_theme_constant_override("shadow_offset_y", 2)
		crest_box.add_child(crest_title)

		var sub_ribbon: PanelContainer = PanelContainer.new()
		sub_ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sub_ribbon.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_WOOD_FRAME, 2, 8, 22.0, 4.0))
		var sub_lbl: Label = Label.new()
		_bind_tr(sub_lbl, "ui.title.tagline", "테이블 위의 생존 기록")
		sub_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		sub_lbl.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
		sub_ribbon.add_child(sub_lbl)
		title_anchor.add_child(sub_ribbon)

	# 3) 정중앙 5버튼 스택 (외곽 흰 팝업 없이 지도 위에 직접 배치)
	_main_menu_panel = PanelContainer.new()
	_main_menu_panel.name = "MainMenuPanel"
	_main_menu_panel.anchor_left = 0.5
	_main_menu_panel.anchor_top = 0.5
	_main_menu_panel.anchor_right = 0.5
	_main_menu_panel.anchor_bottom = 0.5
	_main_menu_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_main_menu_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_main_menu_panel.offset_top = -125.0
	_main_menu_panel.offset_bottom = 265.0
	_main_menu_panel.custom_minimum_size = Vector2(440.0, 0.0)
	_main_menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_menu_panel.add_theme_stylebox_override("panel", _panel_style_top_transparent)
	_main_menu_layer.add_child(_main_menu_panel)

	var btn_col: VBoxContainer = VBoxContainer.new()
	btn_col.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_col.name = "MainMenuButtonColumn"
	btn_col.add_theme_constant_override("separation", 5)
	btn_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_menu_panel.add_child(btn_col)

	_menu_new_game_button = _create_main_menu_button("new", "새 게임", "1일차부터 시작", "icon_new_game", &"menu_card", request_new_game_from_menu)
	_menu_new_game_button.name = "MainMenuNewGameButton"
	_menu_continue_button = _create_main_menu_button("continue", "이어하기", "자동 저장 불러오기", "icon_continue", &"menu_gold", func(): trigger_continue_from_menu())
	_menu_continue_button.name = "MainMenuContinueButton"
	_menu_history_button = _create_main_menu_button("records", "생존 기록", "지난 회차와 엔딩", "icon_records", &"menu_card", func(): toggle_menu_history())
	_menu_history_button.name = "MainMenuRecordsButton"
	_menu_settings_button = _create_main_menu_button("settings", "설정", "소리 · 언어 · 게임 규칙", "icon_settings", &"menu_card", func(): toggle_menu_settings())
	_menu_settings_button.name = "MainMenuSettingsButton"
	_menu_quit_button = _create_main_menu_button("quit", "종료", "게임 끝내기", "icon_quit", &"menu_card", _on_main_menu_quit_pressed)
	_menu_quit_button.name = "MainMenuQuitButton"
	btn_col.add_child(_menu_new_game_button)
	btn_col.add_child(_menu_continue_button)
	btn_col.add_child(_menu_history_button)
	btn_col.add_child(_menu_settings_button)
	btn_col.add_child(_menu_quit_button)

	# 4) 우하단 독립 핀 꽂힌 LATEST RECORD 메모 카드 (지도 우하단 모서리에 고정)
	_menu_latest_record_card = PanelContainer.new()
	_menu_latest_record_card.name = "MainMenuLatestRecordCard"
	_menu_latest_record_card.anchor_left = 1.0
	_main_menu_layer.add_child(_menu_latest_record_card)
	_menu_latest_record_card.anchor_top = 1.0
	_menu_latest_record_card.anchor_right = 1.0
	_menu_latest_record_card.anchor_bottom = 1.0
	_menu_latest_record_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_menu_latest_record_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu_latest_record_card.offset_right = -44.0
	_menu_latest_record_card.offset_bottom = -34.0
	_menu_latest_record_card.offset_left = -340.0
	_menu_latest_record_card.offset_top = -344.0
	_menu_latest_record_card.custom_minimum_size = Vector2(296.0, 300.0)
	_menu_latest_record_card.add_theme_stylebox_override("panel", UiThemeB.create_pinned_note_style())

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 4)
	_menu_latest_record_card.add_child(card_vbox)

	_menu_latest_record_title_label = _create_label("", 14, UiThemeB.COLOR_INK)
	_bind_tr(_menu_latest_record_title_label, "ui.title.latest", "최근 기록")
	_menu_latest_record_title_label.add_theme_font_override("font", _get_menu_title_font())
	_menu_latest_record_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_vbox.add_child(_menu_latest_record_title_label)

	_menu_latest_record_body_label = RichTextLabel.new()
	_menu_latest_record_body_label.bbcode_enabled = true
	_menu_latest_record_body_label.text = "아직 기록된 생존 여정이 없습니다."
	_menu_latest_record_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_latest_record_body_label.add_theme_color_override("default_color", UiThemeB.COLOR_INK)
	_menu_latest_record_body_label.add_theme_constant_override("line_separation", -2)
	var bold_font: FontVariation = FontVariation.new()
	bold_font.base_font = ThemeDB.fallback_font
	bold_font.variation_embolden = 0.45
	_menu_latest_record_body_label.add_theme_font_override("bold_font", bold_font)
	card_vbox.add_child(_menu_latest_record_body_label)

	_menu_latest_record_version_label = Label.new()
	_menu_latest_record_version_label.text = "v0.4.0"
	_menu_latest_record_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_latest_record_version_label.add_theme_color_override("font_color", COLOR_MUTED)
	card_vbox.add_child(_menu_latest_record_version_label)

	# 5) 좌측 플로팅 RECORDS / SETTINGS 드로어 (버튼 클릭 시에만 좌측 빈 지도 위에 깔끔히 표시)
	_menu_history_box = PanelContainer.new()
	_menu_history_box.name = "MainMenuHistoryBox"
	_menu_history_box.visible = false
	_menu_history_box.anchor_left = 0.0
	_menu_history_box.anchor_top = 0.5
	_menu_history_box.anchor_right = 0.0
	_menu_history_box.anchor_bottom = 0.5
	_menu_history_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu_history_box.offset_left = 44.0
	_menu_history_box.offset_right = 374.0
	_menu_history_box.offset_top = -140.0
	_menu_history_box.offset_bottom = 160.0
	_menu_history_box.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(14.0, 12.0))
	_main_menu_layer.add_child(_menu_history_box)

	var hist_vbox: VBoxContainer = VBoxContainer.new()
	hist_vbox.add_theme_constant_override("separation", 6)
	_menu_history_box.add_child(hist_vbox)
	_add_corner_close_button(_menu_history_box, toggle_menu_history)
	var hist_title: Label = _create_label("", 13, UiThemeB.COLOR_WOOD_DARK)
	_bind_tr(hist_title, "ui.title.records_title", "🏅 생존 기록")
	hist_vbox.add_child(hist_title)

	var hist_scroll: ScrollContainer = _create_scroll()
	hist_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hist_scroll.custom_minimum_size = Vector2(0.0, 200.0)
	hist_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hist_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	hist_vbox.add_child(hist_scroll)

	_menu_history_label = _create_label("기록된 생존 이력이 없습니다.", 11, COLOR_MUTED)
	_menu_history_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hist_scroll.add_child(_menu_history_label)

	_menu_settings_box = PanelContainer.new()
	_menu_settings_box.name = "MainMenuSettingsBox"
	_menu_settings_box.visible = false
	_menu_settings_box.anchor_left = 0.0
	_menu_settings_box.anchor_top = 0.5
	_menu_settings_box.anchor_right = 0.0
	_menu_settings_box.anchor_bottom = 0.5
	_menu_settings_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu_settings_box.offset_left = 44.0
	_menu_settings_box.offset_right = 374.0
	_menu_settings_box.offset_top = -130.0
	_menu_settings_box.offset_bottom = 130.0
	_menu_settings_box.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(14.0, 12.0))
	_main_menu_layer.add_child(_menu_settings_box)

	var settings_vbox: VBoxContainer = VBoxContainer.new()
	settings_vbox.add_theme_constant_override("separation", 8)
	_menu_settings_box.add_child(settings_vbox)
	_add_corner_close_button(_menu_settings_box, toggle_menu_settings)

	var settings_title: Label = _create_label("", 13, UiThemeB.COLOR_WOOD_DARK)
	_bind_tr(settings_title, "ui.title.settings_title", "⚙ 게임 설정")
	settings_vbox.add_child(settings_title)
	_menu_settings_save_mode_button = _create_button("모드: 일반", func():
		trigger_toggle_save_mode()
		_refresh_menu_settings_display()
	)
	_menu_settings_game_mode_button = _create_button("규칙: 50일", func():
		trigger_toggle_game_mode()
		_refresh_menu_settings_display()
	)
	_menu_settings_locale_button = _create_button(_format_locale_button_text(get_locale_code()), func():
		cycle_locale()
		_refresh_menu_settings_display()
	)
	settings_vbox.add_child(_menu_settings_save_mode_button)
	settings_vbox.add_child(_menu_settings_game_mode_button)
	settings_vbox.add_child(_menu_settings_locale_button)
	_add_sound_and_motion_settings(settings_vbox)

	# 6) 좌하단 저작권 양피지 스트립
	var copy_strip: PanelContainer = PanelContainer.new()
	copy_strip.name = "MainMenuCopyrightStrip"
	copy_strip.anchor_left = 0.0
	copy_strip.anchor_top = 1.0
	copy_strip.anchor_right = 0.0
	copy_strip.anchor_bottom = 1.0
	copy_strip.grow_horizontal = Control.GROW_DIRECTION_END
	copy_strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	copy_strip.offset_left = 0.0
	copy_strip.offset_bottom = 0.0
	copy_strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	copy_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_menu_copy_strip = copy_strip
	_main_menu_layer.add_child(copy_strip)
	var copy_lbl: Label = Label.new()
	copy_lbl.text = "© 2026 WildCamp Studios"
	copy_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	copy_lbl.add_theme_constant_override("outline_size", 5)
	copy_lbl.add_theme_color_override("font_outline_color", Color(UiThemeB.COLOR_CREAM, 0.80))
	copy_lbl.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	copy_strip.add_child(copy_lbl)

	apply_responsive_layout()


func is_main_menu_open() -> bool:
	return _main_menu_layer != null and is_instance_valid(_main_menu_layer) and _main_menu_layer.visible


func initialize_entry_screen(save_path: String = DEFAULT_SAVE_PATH) -> StringName:
	var target_path: String = save_path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH
	_main_menu_save_path = target_path
	var has_save: bool = false
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("has_valid_save_data"):
		has_save = bool(_game_state.call("has_valid_save_data", target_path))
	if has_save:
		open_main_menu(target_path)
		return &"main_menu"
	close_main_menu()
	return &"playing"


func open_main_menu(save_path: String = "") -> bool:
	if not _ui_built or _root_control == null:
		return false
	_finish_pre_combat_dice()
	close_action_info()
	_clear_action_result_feedback()
	close_console_menu_modal()
	_ensure_main_menu_overlay()
	if _main_menu_layer == null:
		return false
	var target_path: String = save_path.strip_edges()
	if not target_path.is_empty():
		_main_menu_save_path = target_path
	elif _main_menu_save_path.is_empty():
		_main_menu_save_path = DEFAULT_SAVE_PATH

	var has_save: bool = false
	var save_summary: String = _tr("ui.title.no_save", "저장된 게임이 없습니다\n새 게임으로 시작하세요")
	var card_lines: PackedStringArray = PackedStringArray()
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_metadata"):
		var meta_v: Variant = _game_state.call("get_save_metadata", _main_menu_save_path)
		if meta_v is Dictionary and bool((meta_v as Dictionary).get("valid", false)):
			var dm: Dictionary = meta_v as Dictionary
			has_save = true
			var saved_at: String = str(dm.get("saved_at", "")).strip_edges()
			var time_part: String = saved_at.substr(0, 16).replace("T", " ") if saved_at.length() >= 16 else (saved_at if not saved_at.is_empty() else "방금 전")
			save_summary = _tr("ui.title.save_summary", "자동 저장됨\n%d일차 · 체력 %d · 카드 %d장", [
				int(dm.get("day", 1)),
				int(dm.get("hp", 100)),
				int(dm.get("card_count", 0)),
			])
			card_lines.append(_tr("ui.title.in_progress", "[b]진행 중인 게임[/b]\n%s · %d일차 · 체력 %d · 가방 %d장 (%s)", [
				str(GameStateScript.get_difficulty_preset(StringName(dm.get("difficulty", &"normal")))["label"]),
				int(dm.get("day", 1)),
				int(dm.get("hp", 100)),
				int(dm.get("card_count", 0)),
				time_part,
			]))

	var latest_hist: Dictionary = {}
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_latest_run_history_entry"):
		var lh_v: Variant = _game_state.call("get_latest_run_history_entry", _run_history_path)
		if lh_v is Dictionary:
			latest_hist = lh_v as Dictionary
	if not latest_hist.is_empty():
		var st: String = str(latest_hist.get("state", "ended"))
		var st_label: String = _tr("ui.title.won", "생존 승리") if st == "victory" else (_tr("ui.title.died", "사망") if st == "game_over" else _tr("ui.title.stopped", "중단"))
		card_lines.append(_tr("ui.title.last_run", "[b]지난 회차[/b]\n[lb]%s] %d일차 · %s", [
			st_label,
			int(latest_hist.get("day", 1)),
			str(latest_hist.get("end_reason", "기록 완료")),
		]))

	if card_lines.is_empty():
		card_lines.append(_tr("ui.title.no_history", "아직 생존 기록이 없습니다.\n새 게임을 눌러 시작하세요."))

	var best_days: int = 1
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_best_survival_days"):
		best_days = int(_game_state.call("get_best_survival_days", _run_history_path))
	var continue_sub: String = _tr("ui.title.continue_none", "자동 저장 없음")
	if has_save and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_metadata"):
		var dm2: Dictionary = _game_state.call("get_save_metadata", _main_menu_save_path) as Dictionary
		var d_num: int = int(dm2.get("day", 1))
		best_days = maxi(best_days, d_num)
		continue_sub = _tr("ui.title.continue_day", "%d일차 · 자동 저장", [d_num])

	var relic_names: PackedStringArray = PackedStringArray()
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_relics"):
		for rv: Variant in (_game_state.call("get_relics") as Array):
			if rv is Dictionary and relic_names.size() < 3:
				relic_names.append(str((rv as Dictionary).get("name", (rv as Dictionary).get("id", "유물"))))
	if relic_names.is_empty() and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_equipped_items"):
		var eq_m: Dictionary = _game_state.call("get_equipped_items") as Dictionary
		for sk: String in ["weapon", "armor", "accessory"]:
			var ev: Variant = eq_m.get(sk, {})
			if ev is Dictionary and not (ev as Dictionary).is_empty():
				relic_names.append(_get_item_display_name(ev as Dictionary, false))

	var final_lines: PackedStringArray = PackedStringArray([
		_tr("ui.title.best", "[b]최고 생존[/b]\n%d일", [best_days]),
		_tr("ui.title.relics", "[b]주요 유물[/b]\n%s", [", ".join(relic_names) if not relic_names.is_empty() else _tr("ui.common.none", "없음")]),
	])
	final_lines.append_array(card_lines)

	if _main_menu_status_label != null:
		_main_menu_status_label.text = save_summary
	if _menu_latest_record_body_label != null:
		_menu_latest_record_body_label.text = "\n".join(final_lines)
	if _menu_continue_button != null:
		_menu_continue_button.disabled = not has_save
		((_menu_button_parts[_menu_continue_button] as Dictionary)["sub"] as Label).text = continue_sub
	if _menu_new_game_button != null:
		_fit_main_menu_text(_get_main_menu_scale(_last_responsive_metrics["viewport_size"] as Vector2))
	_refresh_menu_history_display()
	_refresh_menu_settings_display()
	_main_menu_layer.visible = true
	_update_bgm()
	_update_board_side_panels_visibility()
	if style_b_clean_board_layout:
		if _active_effects_container != null and is_instance_valid(_active_effects_container):
			_active_effects_container.visible = false
		if _day_phase_badge_panel != null and is_instance_valid(_day_phase_badge_panel):
			_day_phase_badge_panel.visible = false
		if _bottom_action_panel != null and is_instance_valid(_bottom_action_panel):
			_bottom_action_panel.visible = false
	return true


func close_main_menu() -> void:
	if _main_menu_layer != null and is_instance_valid(_main_menu_layer):
		_main_menu_layer.visible = false
	_update_bgm()
	_update_board_side_panels_visibility()
	if _active_effects_container != null and is_instance_valid(_active_effects_container):
		_active_effects_container.visible = true
	if _day_phase_badge_panel != null and is_instance_valid(_day_phase_badge_panel):
		_day_phase_badge_panel.visible = true
	if _bottom_action_panel != null and is_instance_valid(_bottom_action_panel):
		_bottom_action_panel.visible = not _is_event_window_open()


## NEW GAME 버튼: 기존 저장이 있으면 덮어쓰기 확인을 먼저 띄운다.
func request_new_game_from_menu() -> bool:
	var save_path: String = _main_menu_save_path if not _main_menu_save_path.is_empty() else DEFAULT_SAVE_PATH
	_ensure_new_game_confirm_dialog()
	var save_line: String = ""
	var has_save: bool = FileAccess.file_exists(save_path)
	if has_save and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_metadata"):
		var meta: Dictionary = _game_state.call("get_save_metadata", save_path) as Dictionary
		if bool(meta.get("valid", false)):
			save_line = _tr("ui.save.existing", "기존 저장: %s · %d일차 · 체력 %d · 배낭 %d장", [str(GameStateScript.get_difficulty_preset(StringName(meta.get("difficulty", &"normal")))["label"]), int(meta.get("day", 1)), int(meta.get("hp", 100)), int(meta.get("card_count", 0))]) + "\n"
	_new_game_confirm_body_label.text = ("%s새 게임을 시작하면 다음 자동 저장 때 덮어씁니다.\n" % save_line if has_save else "") + "이 난이도로 새 게임을 시작할까요?"
	select_new_game_difficulty(&"easy" if _is_first_time_player(save_path) else &"normal")
	_style_new_game_dialog()
	_new_game_confirm_layer.move_to_front()
	_new_game_confirm_layer.visible = true
	return false


## 저장도 기록도 없으면 처음 하는 사람으로 본다.
func _is_first_time_player(save_path: String) -> bool:
	var paths: Array = [save_path, GameStateScript.get_backup_path(save_path)]
	paths.append_array(range(1, GameStateScript.MANUAL_SAVE_SLOT_COUNT + 1).map(get_manual_save_slot_path))
	if paths.any(func(path: String) -> bool: return FileAccess.file_exists(path)):
		return false
	return _game_state == null or not _game_state.has_method("load_run_history") or (_game_state.call("load_run_history", _run_history_path) as Array).is_empty()


func is_new_game_confirm_visible() -> bool:
	return _new_game_confirm_layer != null and is_instance_valid(_new_game_confirm_layer) and _new_game_confirm_layer.visible


func confirm_new_game_dialog() -> bool:
	cancel_new_game_dialog()
	return trigger_new_game_from_menu(_new_game_difficulty)


## V2-11: 새 게임 팝업에서 난이도를 고른다. 실제 적용은 '예'를 누를 때 한다.
func select_new_game_difficulty(id: StringName) -> void:
	_new_game_difficulty = GameStateScript.normalize_difficulty(id)
	var p: Dictionary = GameStateScript.get_difficulty_preset(_new_game_difficulty)
	for key: StringName in _new_game_difficulty_buttons:
		var btn: Button = _new_game_difficulty_buttons[key] as Button
		var is_on: bool = key == _new_game_difficulty
		btn.text = ("✔ " if is_on else "") + str(GameStateScript.get_difficulty_preset(key)["label"])
		UiThemeB.apply_button_theme(btn, &"gold" if is_on else &"secondary")
		_apply_menu_slice_button(btn, is_on)
	_new_game_difficulty_desc_label.text = "목표 %d일 · 하루 행동력 %d\n허기·갈증 감소 x%.1f · 추위 x%.1f\n흔적 한도 %d%% · 적의 수 x%.1f\n적 체력 x%.2f · 적 공격 x%.2f\n장비 발견 x%.1f · 무기·방어구 효과 +%d\n행동력 0에서 전투 시 체력 -%d" % [
		int(p["target_days"]), int(p["max_ap"]), int(p["vital_drain_pct"]) / 100.0, int(p["outdoor_drop_pct"]) / 100.0,
		int(p["traces_limit_pct"]), int(p["enemy_count_pct"]) / 100.0,
		int(p["enemy_hp_pct"]) / 100.0, int(p["enemy_attack_pct"]) / 100.0,
		int(p["gear_drop_pct"]) / 100.0, int(p["gear_bonus"]), int(p["zero_ap_hp_penalty"]),
	]
	for stage: Array in p["enemy_growth"]:
		_new_game_difficulty_desc_label.text += "\n%d일차부터 적 체력·공격 x%.2f" % [int(stage[0]), int(stage[1]) / 100.0]
	_refresh_new_game_guide_button()


func _refresh_new_game_guide_button() -> void:
	var is_offered: bool = FirstGuide.is_offered(_new_game_difficulty)
	_new_game_guide_button.disabled = not is_offered
	_new_game_guide_button.text = _tr("ui.first_guide.%s" % ("easy_only" if not is_offered else ("on" if bool(_user_settings["first_guide"]) else "off")))


## 새 게임 창에서 고른 값은 기기에 남아 다음 새 게임에도 이어진다.
func toggle_first_guide_setting() -> void:
	_user_settings["first_guide"] = not bool(_user_settings["first_guide"])
	UserSettings.save_all(_user_settings, _settings_path)
	_refresh_new_game_guide_button()


func cancel_new_game_dialog() -> void:
	if _new_game_confirm_layer != null and is_instance_valid(_new_game_confirm_layer):
		_new_game_confirm_layer.visible = false


func _ensure_new_game_confirm_dialog() -> void:
	if _new_game_confirm_layer != null or _root_control == null:
		return
	_new_game_confirm_layer = ColorRect.new()
	_new_game_confirm_layer.name = "NewGameConfirmModalLayer"
	_new_game_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_new_game_confirm_layer.color = Color(UiThemeB.COLOR_SCRIM, 0.45)
	_new_game_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_new_game_confirm_layer.visible = false
	_root_control.add_child(_new_game_confirm_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_new_game_confirm_layer.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(480.0, (_last_responsive_metrics["viewport_size"] as Vector2).x - 24.0), 0.0)
	panel.add_theme_stylebox_override("panel", _create_popup_style(COLOR_CAUTION))
	center.add_child(panel)
	_new_game_confirm_panel = panel
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title: Label = _create_label("새 게임 · 난이도 선택", 15, UiThemeB.COLOR_INK)
	title.add_theme_font_override("font", _get_menu_title_font())
	_new_game_confirm_title_label = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	vbox.add_child(diff_row)
	for diff_id: StringName in GameStateScript.DIFFICULTY_IDS:
		var diff_btn: Button = _create_button("", select_new_game_difficulty.bind(diff_id))
		diff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		diff_row.add_child(diff_btn)
		_new_game_difficulty_buttons[diff_id] = diff_btn
	_new_game_difficulty_desc_label = _create_label("", 12, COLOR_TEXT)
	_new_game_difficulty_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_game_difficulty_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_new_game_difficulty_desc_label)
	_new_game_guide_button = _create_button("", toggle_first_guide_setting)
	_new_game_guide_button.name = "NewGameGuideButton"
	vbox.add_child(_new_game_guide_button)
	_new_game_confirm_body_label = _create_label("", 12, COLOR_TEXT)
	_new_game_confirm_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_game_confirm_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_new_game_confirm_body_label)
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)
	_new_game_confirm_yes_button = _create_button("예", confirm_new_game_dialog)
	_new_game_confirm_no_button = _create_button("아니오", cancel_new_game_dialog)
	UiThemeB.apply_button_theme(_new_game_confirm_no_button, &"gold")
	btn_row.add_child(_new_game_confirm_yes_button)
	btn_row.add_child(_new_game_confirm_no_button)
	_new_game_confirm_close_button = _add_corner_close_button(panel, cancel_new_game_dialog, "취소")
	apply_responsive_layout()


func trigger_new_game_from_menu(new_difficulty: StringName = &"") -> bool:
	if not new_difficulty.is_empty() and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_difficulty"):
		_game_state.call("set_difficulty", new_difficulty)
	var ok: bool = trigger_reset_retry(true, true)
	close_main_menu()
	return ok


func trigger_continue_from_menu(save_path: String = "") -> Dictionary:
	var target_path: String = save_path.strip_edges()
	if target_path.is_empty():
		target_path = _main_menu_save_path if not _main_menu_save_path.is_empty() else DEFAULT_SAVE_PATH
	var res: Dictionary = trigger_load(target_path)
	if bool(res.get("ok", false)):
		close_main_menu()
	return res


func toggle_menu_history() -> bool:
	_ensure_main_menu_overlay()
	if _menu_history_box == null:
		return false
	_menu_history_box.visible = not _menu_history_box.visible
	if _menu_history_box.visible:
		if _menu_settings_box != null:
			_menu_settings_box.visible = false
		_refresh_menu_history_display()
	return _menu_history_box.visible


func toggle_menu_settings() -> bool:
	_ensure_main_menu_overlay()
	if _menu_settings_box == null:
		return false
	_menu_settings_box.visible = not _menu_settings_box.visible
	if _menu_settings_box.visible:
		if _menu_history_box != null:
			_menu_history_box.visible = false
		_refresh_menu_settings_display()
	return _menu_settings_box.visible


func _refresh_menu_settings_display() -> void:
	if _menu_settings_save_mode_button != null:
		var is_iron: bool = _get_current_save_mode() == &"ironman"
		_menu_settings_save_mode_button.text = _tr("ui.mode.ironman", "모드: 철인") if is_iron else _tr("ui.mode.normal", "모드: 일반")
	if _menu_settings_game_mode_button != null:
		if _is_endless_game_mode():
			_menu_settings_game_mode_button.text = _tr("ui.mode.rule_endless", "규칙: 무한 엔딩")
		else:
			_menu_settings_game_mode_button.text = "%s (%s)" % [_tr("ui.mode.rule_days", "규칙: %d일", [_get_target_survival_days()]), _get_difficulty_label()]
	if _menu_settings_locale_button != null:
		_menu_settings_locale_button.text = _format_locale_button_text(get_locale_code())


func _record_run_history_once(end_state: StringName) -> void:
	if _run_end_recorded or not auto_save_enabled:
		return
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("append_run_history") and _game_state.has_method("build_run_history_entry"):
		var entry: Dictionary = _game_state.call("build_run_history_entry", end_state) as Dictionary
		_game_state.call("append_run_history", entry, _run_history_path)
		_run_end_recorded = true


## N-19: 턴 종료 외 경로(전투·이벤트·아이템 사용)에서 사망한 경우에도 RECORDS에 1회 기록한다.
func _record_run_end_if_dead() -> void:
	if _game_state != null and is_instance_valid(_game_state) and not _is_player_alive():
		_record_run_history_once(&"game_over")


func _append_relic_log(relic_v: Variant) -> void:
	if relic_v is Dictionary and not (relic_v as Dictionary).is_empty():
		var relic: Dictionary = relic_v as Dictionary
		_append_log("유물", "%s 획득 (%s)" % [str(relic.get("name", relic.get("id", "유물"))), str(relic.get("desc", ""))], COLOR_OK)


# ==============================================================================
# 시안 B: 수면/휴식 결과 모달 (안전/위험 구역 판정, 차등 스트레스 감소, GAME AUTO-SAVED 배지)
# ==============================================================================
func _get_current_tile_summary_for_sleep() -> Dictionary:
	var coord: Vector2i = _get_current_player_coord()
	var grid_obj: Variant = _resolve_active_hex_grid()
	var summary: Dictionary = {}
	if grid_obj != null and grid_obj.has_method("get_tile_summary"):
		var s_v: Variant = grid_obj.call("get_tile_summary", coord, _game_state)
		if s_v is Dictionary:
			summary = (s_v as Dictionary).duplicate(true)
		summary["tent"] = is_tent_on() and _find_tent() >= 0
		# 인접 6칸 적대 엔티티 존재 여부 체크
		var nearby_hostile: bool = false
		if grid_obj.has_method("get_neighbors") and grid_obj.has_method("get_tile_entity"):
			var neighbors_v: Variant = grid_obj.call("get_neighbors", coord)
			if neighbors_v is Array:
				for nb_v: Variant in (neighbors_v as Array):
					if not (nb_v is Vector2i):
						continue
					var ent_v: Variant = grid_obj.call("get_tile_entity", nb_v as Vector2i)
					if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
						var et: StringName = StringName(str((ent_v as Dictionary).get("type", "")).to_lower())
						if et != &"" and et != &"survivor" and et != &"npc":
							nearby_hostile = true
							break
		summary["nearby_hostile"] = nearby_hostile
	return summary


func _get_current_traces_summary_for_sleep() -> Dictionary:
	return _foraging_system.call("get_traces_summary") if _foraging_system != null else {}


func is_sleep_summary_visible() -> bool:
	return _sleep_modal_layer != null and is_instance_valid(_sleep_modal_layer) and _sleep_modal_layer.visible


func get_last_sleep_summary() -> Dictionary:
	return _last_sleep_summary.duplicate(true)


func close_sleep_summary_modal() -> void:
	if _sleep_modal_layer != null and is_instance_valid(_sleep_modal_layer):
		_sleep_modal_layer.visible = false
	_sync_board_chrome_for_modals()
	_run_morning_event()


func _ensure_sleep_summary_modal() -> void:
	if _sleep_modal_panel != null or not _ui_built or _root_control == null:
		return
	_sleep_modal_layer = ColorRect.new()
	_sleep_modal_layer.name = "SleepSummaryModalLayer"
	_sleep_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_modal_layer.color = COLOR_KIT_SCRIM
	_sleep_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_sleep_modal_layer.visible = false
	_root_control.add_child(_sleep_modal_layer)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_top = 0.0
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.offset_top = 64.0
	center.offset_bottom = -8.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_modal_layer.add_child(center)

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)
	_sleep_modal_panel = PanelContainer.new()
	_sleep_modal_panel.name = "SleepSummaryModalPanel"
	_sleep_modal_panel.custom_minimum_size = Vector2(maxf(940.0, float(m.get("backpack_width", BACKPACK_POPUP_WIDTH)) * 0.94), 0.0)
	_sleep_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sleep_modal_panel.add_theme_stylebox_override("panel", _create_navy_frame_style(Vector4(13.0, 6.0, 13.0, 11.0)))
	center.add_child(_sleep_modal_panel)

	var frame: VBoxContainer = VBoxContainer.new()
	frame.add_theme_constant_override("separation", 4)
	_sleep_modal_panel.add_child(frame)
	var title: Dictionary = _create_kit_title_plate(&"moon", 18)
	_sleep_title_label = title["label"] as Label
	frame.add_child(title["root"] as Control)
	var page: PanelContainer = PanelContainer.new()
	page.name = "SleepPageCard"
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", _create_kit_page_style(14.0, 7.0))
	frame.add_child(page)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	page.add_child(body)

	# 1) 밤사이 경고 3종: 기온 · 적 · 흔적
	var alert_row: HBoxContainer = HBoxContainer.new()
	alert_row.name = "SleepAlertRow"
	alert_row.add_theme_constant_override("separation", 10)
	body.add_child(alert_row)
	_sleep_alert_cards.clear()
	alert_row.add_child(_create_sleep_alert_card("temp", UiGlyph.make(&"thermometer", 38.0, Color(0.74, 0.27, 0.20))))
	alert_row.add_child(_create_sleep_alert_card("enemy", _create_icon_rect(_get_enemy_piece_texture("zombie"), 38.0)))
	alert_row.add_child(_create_sleep_alert_card("traces", _create_icon_rect(_get_hud_icon("icon_traces"), 38.0)))

	# 2) 상태 변화 | 야간 이벤트
	var two_col: HBoxContainer = HBoxContainer.new()
	two_col.name = "SleepTwoColRow"
	two_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two_col.add_theme_constant_override("separation", 10)
	body.add_child(two_col)
	var stat_box: VBoxContainer = _create_sleep_section(two_col, "SleepStatChangesCard")
	_sleep_stat_header_label = stat_box.get_meta("header") as Label
	_sleep_stat_rows.clear()
	for spec: Array in [["hp", "icon_hp"], ["hunger", "icon_food"], ["thirst", "icon_water"], ["stress", "icon_stress"], ["body_temp", ""], ["ap", "icon_ap"]]:
		var icon: Control = UiGlyph.make(&"thermometer", 34.0, Color(0.74, 0.27, 0.20)) if spec[0] == "body_temp" else _create_icon_rect(_get_hud_icon(spec[1]), 34.0)
		_add_sleep_stat_row(stat_box, spec[0], icon)
	_sleep_ap_label = _sleep_stat_rows["ap"]["value"] as Label

	var night_box: VBoxContainer = _create_sleep_section(two_col, "SleepNightEventsCard")
	_sleep_night_header_label = night_box.get_meta("header") as Label
	var night_row: HBoxContainer = HBoxContainer.new()
	night_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	night_row.add_theme_constant_override("separation", 12)
	night_box.add_child(night_row)
	var art_frame: PanelContainer = PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(206.0, 168.0)
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art_frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, COLOR_BRASS, 3, 4, 4.0, 4.0))
	night_row.add_child(art_frame)
	_sleep_night_art_rect = TextureRect.new()
	_sleep_night_art_rect.name = "SleepNightArtRect"
	_sleep_night_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sleep_night_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_frame.add_child(_sleep_night_art_rect)
	var night_text: VBoxContainer = VBoxContainer.new()
	night_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	night_text.alignment = BoxContainer.ALIGNMENT_CENTER
	night_text.add_theme_constant_override("separation", 6)
	night_row.add_child(night_text)
	_sleep_zone_label = _create_kit_label("", 17, COLOR_OK)
	_sleep_night_event_label = _create_kit_label("", 14, COLOR_TEXT)
	_sleep_zone_reason_label = _create_kit_label("", 13, COLOR_MUTED)
	_sleep_effect_label = _create_kit_label("", 14, COLOR_OK)
	for label: Label in [_sleep_zone_label, _sleep_night_event_label, _sleep_zone_reason_label, _sleep_effect_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		night_text.add_child(label)
	_sleep_rest_label = _create_kit_label("", 14, COLOR_TEXT)
	_sleep_rest_label.name = "SleepRestLabel"
	_sleep_rest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	night_box.add_child(_sleep_rest_label)

	# 3) 오늘의 목표
	var goal_box: PanelContainer = PanelContainer.new()
	goal_box.name = "SleepDawnObjectiveBox"
	goal_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_GOLD_SOFT, COLOR_BRASS, 1, 5, 12.0, 3.0))
	body.add_child(goal_box)
	_sleep_objective_label = _create_kit_label("", 15, UiThemeB.COLOR_WOOD_DARK)
	_sleep_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_box.add_child(_sleep_objective_label)

	# 4) 왼쪽 저장 표시 + 오른쪽 황동 버튼
	var footer: HBoxContainer = HBoxContainer.new()
	body.add_child(footer)
	_sleep_autosave_badge_label = _create_kit_label("", 12, COLOR_MUTED)
	_sleep_autosave_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sleep_autosave_badge_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_sleep_autosave_badge_label.clip_text = true
	_sleep_autosave_badge_label.mouse_filter = Control.MOUSE_FILTER_PASS
	footer.add_child(_sleep_autosave_badge_label)
	_sleep_confirm_button = _create_button("", close_sleep_summary_modal)
	_sleep_confirm_button.name = "SleepSummaryConfirmButton"
	_sleep_confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_sleep_confirm_button.custom_minimum_size.x = 320.0
	_apply_kit_button(_sleep_confirm_button, true, 50.0, 18, &"sun")
	footer.add_child(_sleep_confirm_button)
	_add_round_close_button(_sleep_modal_panel, close_sleep_summary_modal)
	apply_responsive_layout()


## 경고 카드: 왼쪽 색 띠 + 그림 + 숫자판 + 한 문장. 띠 색은 _set_sleep_alert()가 정한다.
func _create_sleep_alert_card(key: String, icon: Control) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "SleepAlert_%s" % key
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	card.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	top.add_child(icon)
	var name_label: Label = _create_kit_label("", 15, UiThemeB.COLOR_WOOD_DARK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)
	var plate: PanelContainer = PanelContainer.new()
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.custom_minimum_size = Vector2(104.0, 36.0)
	plate.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, COLOR_BRASS, 2, 5, 6.0, 0.0))
	top.add_child(plate)
	var value_label: Label = _create_kit_label("", 18, COLOR_TEXT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(value_label)
	var text_label: Label = _create_kit_label("", 13, COLOR_TEXT)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text_label)
	_sleep_alert_cards[key] = {"card": card, "name": name_label, "value": value_label, "text": text_label}
	return card


## level: 0 평온(초록), 1 주의(호박색), 2 위험(빨강)
func _set_sleep_alert(key: String, level: int, title: String, value: String, text: String) -> void:
	var card: Dictionary = _sleep_alert_cards[key] as Dictionary
	var color: Color = [COLOR_OK, COLOR_CAUTION, COLOR_WARN][level]
	var style: StyleBoxFlat = UiThemeB.create_panel_style(color.lerp(UiThemeB.COLOR_PARCHMENT_BRIGHT, 0.90), color.lerp(UiThemeB.COLOR_SAND_DEEP, 0.45), 1, 5, 12.0, 4.0)
	style.border_width_left = 8
	style.border_color = color
	style.content_margin_left = 16.0
	(card["card"] as PanelContainer).add_theme_stylebox_override("panel", style)
	(card["card"] as Control).set_meta("level", level)
	(card["name"] as Label).text = title
	(card["value"] as Label).text = value
	(card["value"] as Label).add_theme_color_override("font_color", color.darkened(0.15))
	(card["text"] as Label).text = text


func _create_sleep_section(parent: Container, node_name: String) -> VBoxContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = node_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(0.995, 0.985, 0.96), UiThemeB.COLOR_SAND_DEEP.darkened(0.14), 1, 6, 9.0, 4.0))
	parent.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	card.add_child(column)
	var header_box: PanelContainer = PanelContainer.new()
	header_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 4, 8.0, 0.0))
	column.add_child(header_box)
	var header: Label = _create_kit_label("", 14, UiThemeB.COLOR_WOOD_DARK)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_box.add_child(header)
	column.set_meta("header", header)
	return column


func _add_sleep_stat_row(parent: VBoxContainer, key: String, icon: Control) -> void:
	if not _sleep_stat_rows.is_empty():
		var line: ColorRect = ColorRect.new()
		line.color = Color(UiThemeB.COLOR_SAND_DEEP, 0.8)
		line.custom_minimum_size = Vector2(0.0, 1.0)
		parent.add_child(line)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 36.0
	parent.add_child(row)
	row.add_child(icon)
	var name_label: Label = _create_kit_label("", 18, COLOR_TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label: Label = _create_kit_label("", 22, COLOR_TEXT)
	row.add_child(value_label)
	var delta_label: Label = _create_kit_label("", 20, COLOR_MUTED)
	delta_label.custom_minimum_size.x = 84.0
	delta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(delta_label)
	_sleep_stat_rows[key] = {"name": name_label, "value": value_label, "delta": delta_label}


func _set_sleep_stat_row(key: String, title: String, value: String, delta: float, decimals: int = 0) -> void:
	var row: Dictionary = _sleep_stat_rows[key] as Dictionary
	(row["name"] as Label).text = title
	(row["value"] as Label).text = value
	var label: Label = row["delta"] as Label
	var is_flat: bool = absf(delta) < 0.05
	label.text = "–" if is_flat else "%s%s" % ["▲" if delta > 0.0 else "▼", String.num(absf(delta), decimals)]
	label.add_theme_color_override("font_color", COLOR_MUTED if is_flat else (COLOR_OK if delta > 0.0 else COLOR_WARN))


func _build_sleep_dawn_objective(day_val: int) -> String:
	if _game_state == null or not is_instance_valid(_game_state):
		return _tr("ui.sleep.goal.explore", "주변 헥스를 탐색하며 식량과 식수를 확보하세요.")
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	# 둥지가 생긴 날에는 위기 예고보다 먼저 알린다. 위기는 상단 효과 칩에도 있다
	for nest: Vector2i in NestSystem.get_nests(grid) if grid != null else ([] as Array[Vector2i]):
		if int(grid.nests[nest]) == day_val:
			return _tr("ui.sleep.goal.nest", "%s %d칸의 좀비 둥지를 횃불로 태우기", [tr(_get_direction_label(grid.player_coord, nest)), HexGrid.hex_distance(grid.player_coord, nest)])
	var crisis: Dictionary = _game_state.call("get_crisis") as Dictionary if _game_state.has_method("get_crisis") else {}
	if not crisis.is_empty():
		# 가로 화면 높이에 맞게 한 줄로 줄인다. 자세한 규칙은 상단 효과 칩에 있다
		return "%s · %s" % [_format_crisis_line(crisis), CrisisSystem.HINTS[crisis["kind"]]]
	var v: Dictionary = _game_state.call("get_vitals") as Dictionary if _game_state.has_method("get_vitals") else {}
	var cur_thirst: int = int(v.get("thirst", 100))
	var cur_hunger: int = int(v.get("hunger", 100))
	var cur_hp: int = int(v.get("hp", 100))
	var has_sh: bool = bool(_game_state.get("has_shelter"))
	if cur_hp <= 45:
		return _tr("ui.sleep.goal.heal", "체력이 낮습니다. 안전한 지형에서 의약품으로 치료하세요.")
	if cur_thirst <= 45:
		return _tr("ui.sleep.goal.water", "강가나 폐가에서 깨끗한 식수를 최우선으로 확보하세요.")
	if cur_hunger <= 45:
		return _tr("ui.sleep.goal.food", "숲과 폐가에서 채집·수색해 비상 식량을 보충하세요.")
	if not has_sh:
		return _tr("ui.sleep.goal.shelter", "야간 위험을 줄이기 위해 폐가·야영지 등 안전한 거점을 확보하세요.")
	if day_val >= 4:
		return _tr("ui.sleep.goal.gear", "위협도가 높아지고 있습니다. 무기와 회복 카드를 정비한 뒤 탐색하세요.")
	return _tr("ui.sleep.goal.poi", "아직 가지 않은 시설을 수색해 유용한 도구와 유물을 확보하세요.")


func show_sleep_summary_modal(summary: Dictionary) -> bool:
	if not _ui_built or _root_control == null:
		return false
	_ensure_sleep_summary_modal()
	if _sleep_modal_layer == null:
		return false

	var day_val: int = int(summary.get("day", 2))
	var is_safe: bool = bool(summary.get("is_safe", true))
	var zone: String = "safe" if is_safe else ("normal" if StringName(str(summary.get("zone", ""))) == &"normal" else "danger")
	var zone_color: Color = {"safe": COLOR_OK, "normal": COLOR_CAUTION, "danger": COLOR_WARN}[zone]
	_sleep_title_label.text = _tr("ui.sleep.title", "%d일차 아침", [day_val])
	_refresh_sleep_alerts(summary)

	# 상태 변화
	_sleep_stat_header_label.text = _tr("ui.sleep.stats", "상태 변화")
	var vitals: Dictionary = _game_state.call("get_vitals") as Dictionary if _game_state != null and is_instance_valid(_game_state) else {}
	for spec: Array in [["hp", int(vitals.get("hp", 100)), "hp_delta"], ["hunger", int(vitals.get("hunger", 85)), "hunger_delta"], ["thirst", int(vitals.get("thirst", 85)), "thirst_delta"]]:
		_set_sleep_stat_row(spec[0], _tr("ui.vital.%s.name" % spec[0], spec[0]), str(spec[1]), float(summary.get(spec[2], 0)))
	_set_sleep_stat_row("stress", _tr("ui.vital.stress.name", "정신력"), str(GameStateScript.to_sanity(int(summary.get("stress_after", 0)))), float(GameStateScript.to_sanity_delta(int(summary.get("stress_delta", 0)))))
	_set_sleep_stat_row("body_temp", _tr("ui.vital.body_temp.name", "체온"), "%.1f℃" % float(summary.get("body_temp", 36.5)), float(summary.get("body_temp_delta", 0.0)), 1)
	var max_ap: int = int(_game_state.get("max_ap")) if _game_state != null and is_instance_valid(_game_state) else 4
	_set_sleep_stat_row("ap", _tr("ui.sleep.ap", "행동력"), "%d / %d AP" % [_get_current_ap(), max_ap], 0.0)
	(_sleep_stat_rows["ap"]["delta"] as Label).text = _tr("ui.sleep.ap_full", "회복") if _get_current_ap() >= max_ap else ""

	# 야간 이벤트
	_sleep_night_header_label.text = _tr("ui.sleep.night", "야간 이벤트")
	var art: Texture2D = _load_cached_item_texture("res://assets/ui/sleep_safe_cabin.png" if is_safe else "res://assets/ui/sleep_danger_night.png")
	_sleep_night_art_rect.texture = art if art != null else _load_cached_item_texture("res://art/tiles/tile_forest.png")
	_sleep_zone_label.text = {"safe": _tr("ui.sleep.zone.safe", "안전 구역에서 휴식"), "normal": _tr("ui.sleep.zone.normal", "보통 구역에서 휴식"), "danger": _tr("ui.sleep.zone.danger", "위험 구역에서 휴식")}[zone]
	_sleep_zone_label.add_theme_color_override("font_color", zone_color)
	_sleep_zone_reason_label.text = str(summary.get("reason", ""))
	_sleep_zone_reason_label.visible = not _sleep_zone_reason_label.text.is_empty()
	var encounter: Dictionary = summary.get("enemy_encounter", {}) as Dictionary if summary.get("enemy_encounter", null) is Dictionary else {}
	if not encounter.is_empty():
		var attackers: Array = encounter.get("encounters", []) as Array
		var entity: Dictionary = (attackers[0] as Dictionary).get("entity", {}) as Dictionary if not attackers.is_empty() and attackers[0] is Dictionary else {}
		var attacker_count: int = 0
		for attacker: Dictionary in attackers:
			attacker_count += HexGrid.get_entity_members(attacker.get("entity", {}) as Dictionary).size()
		var attacker_text: String = str(entity.get("label", entity.get("type", "적")))
		if attacker_count > 1:
			attacker_text = _tr("ui.sleep.attackers", "%s 외 %d체", [attacker_text, attacker_count - 1])
		_sleep_night_event_label.text = _tr("ui.sleep.night_fled", "야간 상태: 적의 기습 (%s)\n싸움을 피해 달아났습니다.", [attacker_text]) if encounter.get("outcome", &"") == &"fled" else _tr("ui.sleep.night_won", "야간 상태: 적의 기습 (%s)\n싸워서 물리쳤습니다.", [attacker_text])
	elif is_safe:
		_sleep_night_event_label.text = _tr("ui.sleep.night_safe", "야간 상태: 평온한 밤\n침입 없이 푹 쉬었습니다.")
	else:
		_sleep_night_event_label.text = _tr("ui.sleep.night_uneasy", "야간 상태: 불안정한 밤\n주위를 살피느라 깊이 쉬지 못했습니다.")
	_sleep_effect_label.text = "\n".join([str(summary.get("applied_effect_label", "")), str(summary.get("companion_text", ""))].filter(func(text: String) -> bool: return not text.is_empty()))
	_sleep_effect_label.visible = not _sleep_effect_label.text.is_empty()
	_sleep_effect_label.add_theme_color_override("font_color", zone_color if str(summary.get("companion_text", "")).is_empty() else COLOR_CAUTION)
	var rest_report: Dictionary = summary.get("rest_report", {}) as Dictionary
	_sleep_rest_label.visible = not rest_report.is_empty()
	if not rest_report.is_empty():
		_sleep_rest_label.text = _format_rest_report(rest_report)
		_sleep_rest_label.add_theme_color_override("font_color", COLOR_OK if int(rest_report["hp_delta"]) >= 0 else COLOR_WARN)

	var coord: Vector2i = summary.get("save_coord", Vector2i.ZERO) as Vector2i
	_sleep_autosave_badge_label.text = _tr("ui.sleep.autosaved", "✓ 자동 저장 완료") if bool(summary.get("autosaved", false)) else _tr("ui.sleep.checkpoint", "수면 위치 기록됨")
	_sleep_autosave_badge_label.tooltip_text = "(%d,%d)" % [coord.x, coord.y]
	var objective: String = _build_sleep_dawn_objective(day_val)
	var has_crisis: bool = _game_state != null and is_instance_valid(_game_state) and not (_game_state.call("get_crisis") as Dictionary).is_empty()
	_sleep_objective_label.text = objective if has_crisis else _tr("ui.sleep.goal", "오늘의 목표: %s", [objective])
	_sleep_confirm_button.text = _tr("ui.sleep.start_day", "다음 날 시작")

	_sleep_modal_layer.move_to_front()
	_sleep_modal_layer.visible = true
	_sync_board_chrome_for_modals()
	return true


## 밤사이 바뀐 외기·적·흔적을 경고 카드 3장에 채운다.
func _refresh_sleep_alerts(summary: Dictionary) -> void:
	var outdoor: float = float(summary.get("outdoor_temp", 20.0))
	var temp_delta: float = float(summary.get("outdoor_temp_delta", 0.0))
	var is_freezing: bool = float(summary.get("body_temp", 36.5)) <= GameStateScript.BODY_TEMP_HP_LOSS_LOW
	var temp_level: int = 2 if is_freezing or outdoor <= 4.0 else (1 if temp_delta <= -1.0 else 0)
	var temp_arrow: String = "" if absf(temp_delta) < 0.05 else (" ▲" if temp_delta > 0.0 else " ▼")
	_set_sleep_alert("temp", temp_level, _tr("ui.sleep.alert.temp", "기온"), "%.1f℃%s" % [outdoor, temp_arrow], [
		_tr("ui.sleep.alert.temp0", "추위 걱정은 없습니다."),
		_tr("ui.sleep.alert.temp1", "기온이 %.1f℃ 떨어졌습니다.", [absf(temp_delta)]),
		_tr("ui.sleep.alert.temp2", "몹시 춥습니다. 몸을 녹일 방법을 찾으세요."),
	][temp_level])

	var spawned: int = int(summary.get("enemies_spawned_count", 0))
	var moved: int = int(summary.get("enemies_moved_count", 0))
	var is_ambushed: bool = summary.get("enemy_encounter", null) is Dictionary and not (summary["enemy_encounter"] as Dictionary).is_empty()
	var enemy_level: int = 2 if is_ambushed else (1 if spawned > 0 else 0)
	_set_sleep_alert("enemy", enemy_level, _tr("ui.sleep.alert.enemy", "적"), "+%d" % spawned if spawned > 0 else "0", [
		_tr("ui.sleep.alert.enemy_moved", "적 %d체가 자리를 옮겼습니다.", [moved]) if moved > 0 else _tr("ui.sleep.alert.enemy0", "새로 나타난 적이 없습니다."),
		_tr("ui.sleep.alert.enemy1", "주변에 적 %d체가 새로 나타났습니다.", [spawned]),
		_tr("ui.sleep.alert.enemy2", "적이 야영지까지 들어왔습니다."),
	][enemy_level])

	var marks: Dictionary = _get_current_traces_summary_for_sleep()
	var traces: int = int(marks.get("traces", 0))
	var limit: int = int(marks.get("limit", ForagingSystem.TRACES_LIMIT))
	var traces_level: int = 0 if limit <= 0 else (2 if traces >= limit else (1 if traces * 2 >= limit else 0))
	_set_sleep_alert("traces", traces_level, _tr("ui.traces.title", "흔적"), "%d / %d" % [traces, limit], [
		_tr("ui.sleep.alert.traces0", "남은 흔적이 적습니다."),
		_tr("ui.sleep.alert.traces1", "흔적이 쌓이고 있습니다."),
		_tr("ui.sleep.alert.traces2", "적이 흔적을 따라올 수 있습니다."),
	][traces_level])


## 기록의 엔딩 ID. ending_id가 없던 시절의 승리는 기간 생존이다.
func _get_entry_ending_id(entry: Dictionary) -> StringName:
	if str(entry.get("state", "")) != "victory":
		return &""
	var id: StringName = StringName(str(entry.get("ending_id", "")))
	return id if EndingSystem.ENDING_IDS.has(id) else EndingSystem.ENDING_SURVIVAL


func _refresh_menu_history_display() -> void:
	if _menu_history_label == null:
		return
	var entries: Array = []
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("load_run_history"):
		var raw_v: Variant = _game_state.call("load_run_history", _run_history_path)
		if raw_v is Array:
			entries = raw_v as Array
	if entries.is_empty():
		_menu_history_label.text = "기록된 생존 이력이 없습니다."
		return
	var lines: PackedStringArray = PackedStringArray()
	var reached: PackedStringArray = PackedStringArray()
	var ending_count: int = EndingSystem.get_listed_endings().size()
	for id: StringName in EndingSystem.ENDING_IDS:
		if entries.any(func(e: Variant) -> bool: return e is Dictionary and _get_entry_ending_id(e) == id):
			reached.append(_get_ending_title(id))
			ending_count += int(EndingSystem.HIDDEN_ENDINGS.has(id)) # 숨은 엔딩은 본 뒤에만 센다
	lines.append(_tr("ui.ending.records", "본 엔딩 %d/%d%s", [reached.size(), ending_count, ": " + ", ".join(reached) if not reached.is_empty() else ""]))
	for idx: int in range(entries.size()):
		if not (entries[idx] is Dictionary):
			continue
		var e: Dictionary = entries[idx] as Dictionary
		var st: String = str(e.get("state", "ended"))
		var st_label: String = "승리 · %s" % _get_ending_title(_get_entry_ending_id(e)) if st == "victory" else ("사망" if st == "game_over" else "중단")
		lines.append(_tr("ui.record.line", "#%d [%s] %d일차 · %s", [
			idx + 1,
			st_label,
			int(e.get("day", 1)),
			str(e.get("end_reason", "")),
		]))
	_menu_history_label.text = "\n".join(lines)


func _on_main_menu_quit_pressed() -> void:
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.quit()


# ==============================================================================
# GDD v0.3.4: 로드 확인 다이얼로그 ("최근 저장한 기록으로 로드하시겠습니까?")
# ==============================================================================
func is_load_confirm_visible() -> bool:
	return _load_confirm_layer != null and is_instance_valid(_load_confirm_layer) and _load_confirm_layer.visible


func request_load_with_confirmation(path: String = "") -> bool:
	if not _ui_built or _root_control == null:
		return false
	if _game_state == null or not is_instance_valid(_game_state):
		_append_log("로드", "실패: GameState 없음", COLOR_WARN)
		return false
	_pending_load_path = path.strip_edges()
	_ensure_load_confirm_dialog()
	if _load_confirm_layer == null:
		return false

	var target_path: String = _pending_load_path if not _pending_load_path.is_empty() else DEFAULT_SAVE_PATH
	var meta_line: String = "저장된 파일 정보를 확인할 수 없습니다."
	if _game_state.has_method("get_save_metadata"):
		var disk_meta_v: Variant = _game_state.call("get_save_metadata", target_path)
		if disk_meta_v is Dictionary and bool((disk_meta_v as Dictionary).get("valid", false)):
			var dm: Dictionary = disk_meta_v as Dictionary
			var saved_at: String = str(dm.get("saved_at", "")).strip_edges()
			var time_part: String = saved_at.substr(11, 8) if saved_at.length() >= 19 else (saved_at if not saved_at.is_empty() else "시각 미기록")
			var bak_tag: String = " [백업]" if bool(dm.get("from_backup", false)) else ""
			meta_line = _tr("ui.save.load_target", "대상 기록: %d일차 · 카드 %d장 · %s%s", [
				int(dm.get("day", 1)),
				int(dm.get("card_count", 0)),
				time_part,
				bak_tag,
			])
		else:
			meta_line = "저장된 파일이 없습니다."

	_load_confirm_title_label.text = "최근 저장 로드 확인"
	_load_confirm_body_label.text = "최근 저장한 기록으로 로드하시겠습니까?\n%s" % meta_line
	_load_confirm_layer.visible = true
	return true


func confirm_load_dialog() -> Dictionary:
	var target_path: String = _pending_load_path
	_pending_load_path = ""
	if _load_confirm_layer != null and is_instance_valid(_load_confirm_layer):
		_load_confirm_layer.visible = false
	return trigger_load(target_path)


func cancel_load_dialog() -> void:
	_pending_load_path = ""
	if _load_confirm_layer != null and is_instance_valid(_load_confirm_layer):
		_load_confirm_layer.visible = false


func _ensure_load_confirm_dialog() -> void:
	if _load_confirm_panel != null or not _ui_built or _root_control == null:
		return

	_load_confirm_layer = ColorRect.new()
	_load_confirm_layer.name = "LoadConfirmModalLayer"
	_load_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_confirm_layer.color = Color(0.02, 0.03, 0.05, 0.62)
	_load_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_load_confirm_layer.visible = false
	_root_control.add_child(_load_confirm_layer)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_confirm_layer.add_child(center)

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)
	_load_confirm_panel = PanelContainer.new()
	_load_confirm_panel.name = "LoadConfirmPanel"
	_load_confirm_panel.custom_minimum_size = Vector2(float(m.get("popup_width", COMBAT_POPUP_WIDTH)), 0.0)
	_load_confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_load_confirm_panel.add_theme_stylebox_override("panel", _create_popup_style(COLOR_CAUTION))
	center.add_child(_load_confirm_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_load_confirm_panel.add_child(vbox)

	_load_confirm_title_label = _create_label("최근 저장 로드 확인", 15, COLOR_CAUTION)
	_load_confirm_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_load_confirm_title_label)

	_load_confirm_body_label = _create_label("최근 저장한 기록으로 로드하시겠습니까?", 12, COLOR_TEXT)
	_load_confirm_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_load_confirm_body_label)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	_load_confirm_ok_button = _create_button("확인", _on_load_confirm_ok_pressed)
	_load_confirm_cancel_button = _create_button("취소", _on_load_confirm_cancel_pressed)
	btn_row.add_child(_load_confirm_ok_button)
	btn_row.add_child(_load_confirm_cancel_button)
	_add_corner_close_button(_load_confirm_panel, _on_load_confirm_cancel_pressed, "취소")
	apply_responsive_layout()


func _on_load_confirm_ok_pressed() -> void:
	confirm_load_dialog()


func _on_load_confirm_cancel_pressed() -> void:
	cancel_load_dialog()


func _on_combat_popup_close_pressed() -> void:
	_hide_combat_popup()
	_resume_tile_event()


func _on_event_choice_pressed(choice: StringName) -> void:
	trigger_resolve_map_event(choice)


# ==============================================================================
# GDD [UI-03] 배낭 카드 행렬 인벤토리 모달 ([사용] / [조합] / [분해] 탭 + 확정 미리보기)
# ==============================================================================
func is_backpack_modal_open() -> bool:
	return _backpack_modal_layer != null and is_instance_valid(_backpack_modal_layer) and _backpack_modal_layer.visible


func get_backpack_tab() -> StringName:
	return _backpack_active_tab


func set_backpack_tab(tab: StringName) -> bool:
	if tab != BACKPACK_TAB_USE and tab != BACKPACK_TAB_CRAFT and tab != BACKPACK_TAB_DISMANTLE and tab != BACKPACK_TAB_RELIQUARY:
		return false
	_backpack_active_tab = tab
	_selected_equip_slot = ""
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return true


func select_backpack_card(index: int) -> bool:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_card_count"):
		return false
	var total: int = int(_game_state.call("get_card_count"))
	if index < 0 or index >= total:
		return false
	_backpack_selected_card_index = index
	_selected_equip_slot = ""
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return true


func select_backpack_recipe(recipe_id: StringName) -> bool:
	if _backpack_recipe_ids.is_empty():
		_load_backpack_recipe_ids()
	if not _backpack_recipe_ids.has(recipe_id):
		return false
	_backpack_selected_recipe_id = recipe_id
	if _backpack_recipe_selector != null and is_instance_valid(_backpack_recipe_selector):
		var pos: int = _backpack_recipe_ids.find(recipe_id)
		if pos >= 0 and pos < _backpack_recipe_selector.item_count:
			_backpack_recipe_selector.select(pos)
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return true


## 상단 바를 수치만 남긴 낮은 띠로 줄일지. 가로 화면의 가방은 게임 화면과 같은 상단 바를 그대로 쓴다.
func _is_ribbon_reduced() -> bool:
	return _is_any_book_modal_open() and (_is_compact_layout() or not is_backpack_modal_open())


func _is_any_book_modal_open() -> bool:
	return is_backpack_modal_open() or is_manual_combat_active() or is_enemy_intel_open() or is_save_load_modal_open() or is_sleep_summary_visible() or is_loot_dialog_visible() or is_trade_open()


func _setup_audio() -> void:
	_audio = AudioManager.new()
	add_child(_audio)
	_audio.apply_settings(_user_settings)
	get_tree().node_added.connect(_on_tree_node_added)


## 버튼과 창이 나중에 만들어져도 클릭음·창 소리가 붙도록 트리에 들어올 때 한 번 연결한다.
func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node as BaseButton
		if not button.pressed.is_connected(_on_any_button_pressed):
			button.pressed.connect(_on_any_button_pressed)
	elif _is_modal_layer(node):
		var layer: Control = node as Control
		if not layer.visibility_changed.is_connected(_sync_map_interaction_lock):
			layer.visibility_changed.connect(_sync_map_interaction_lock)
			_sync_map_interaction_lock()
		if not SILENT_LAYERS.has(String(node.name)) and not layer.visibility_changed.is_connected(_on_modal_visibility_changed):
			layer.visibility_changed.connect(_on_modal_visibility_changed.bind(layer))


func _is_modal_layer(node: Node) -> bool:
	return node is Control and node.get_parent() == _root_control and String(node.name).ends_with("Layer")


## 열린 창이 하나라도 있는지 본다. 새 창은 이름이 Layer로 끝나고 _root_control 바로 아래에 있으면 저절로 포함된다.
func is_any_dialog_open() -> bool:
	if _root_control == null:
		return false
	for child: Node in _root_control.get_children():
		if _is_modal_layer(child) and (child as Control).visible:
			return true
	return false


## 지도 잠금은 이 함수에서만 정한다. 모든 창이 닫혀야 풀린다.
func _sync_map_interaction_lock() -> void:
	if _hex_map_view == null or not is_instance_valid(_hex_map_view) or not _hex_map_view.has_method("set_interaction_locked"):
		return
	_hex_map_view.call("set_interaction_locked", has_pending_map_event() or is_manual_combat_active() or is_any_dialog_open())
	_refresh_first_guide.call_deferred()
	if _is_notice_covered():
		_hide_covered_notices()
	elif _ui_built and _is_player_alive() and not _is_player_victory():
		check_and_show_death_warning() # 창이 떠 있는 동안 미뤄 둔 알림
		_show_growth_notice.call_deferred() # 이어서 창이 열리면 닫힌 뒤로 미룬다
		_show_relic_fanfare.call_deferred()


## 어두운 바탕이 없던 창(CenterContainer)에 반투명 바탕을 깔아 뒤쪽 터치를 막는다.
func _create_dialog_backdrop() -> ColorRect:
	var dim: ColorRect = ColorRect.new()
	dim.name = "DialogBackdrop"
	dim.color = DIALOG_DIM_COLOR
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	return dim


func _on_any_button_pressed() -> void:
	_play_sfx(&"sfx_ui_click")


func _on_modal_visibility_changed(layer: Control) -> void:
	# 이동 연출 중에 열린 창은 착지해서 보일 때 소리를 낸다
	if layer.visible and is_motion_locked():
		return
	_play_sfx(&"sfx_ui_popup_open" if layer.visible else &"sfx_ui_popup_close")


func _play_sfx(key: StringName) -> void:
	if _audio != null:
		_audio.play_sfx(key)


## 메인 화면부터 게임까지 한 곡이 끊기지 않고 이어진다. 전투에서만 바뀐다.
func get_wanted_bgm() -> StringName:
	return &"bgm_combat_tension" if is_manual_combat_active() and not is_main_menu_open() else &"bgm_day_explore"


func _update_bgm() -> void:
	if _audio != null:
		_audio.play_bgm(get_wanted_bgm())


func _set_sound_setting(key: String, value: Variant, should_save: bool) -> void:
	_user_settings[key] = value
	if _audio != null:
		_audio.apply_settings(_user_settings)
	if should_save:
		UserSettings.save_all(_user_settings, _settings_path)
	_refresh_sound_controls()


## 메인 메뉴 설정과 게임 중 메뉴가 함께 쓰는 음량 2줄 + [연출][음소거] 버튼
## view_box를 주면 새 메뉴 디자인으로 만들고 개발자 버튼을 그 칸에 넣는다.
func _add_sound_and_motion_settings(parent: Container, view_box: Container = null) -> void:
	var is_kit: bool = view_box != null
	var controls: Dictionary = {"is_kit": is_kit}
	var slider_parent: Container = parent
	if is_kit: # 넓은 새 메뉴에서는 두 음량을 나란히 둔다
		slider_parent = HBoxContainer.new()
		slider_parent.add_theme_constant_override("separation", 24)
		parent.add_child(slider_parent)
	for key: String in ["bgm_volume", "sfx_volume"]:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider_parent.add_child(row)
		if is_kit:
			row.add_child(UiGlyph.make(&"note" if key == "bgm_volume" else &"speaker", KIT_ICON_SIZE, UiThemeB.COLOR_INK))
		var label: Label = _create_kit_label("", 15, COLOR_TEXT) if is_kit else _create_label("", 13, COLOR_TEXT)
		label.custom_minimum_size = Vector2(62.0 if is_kit else 56.0, 0.0)
		row.add_child(label)
		var slider: HSlider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(0.0, 30.0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_kit:
			slider.custom_minimum_size.y = 28.0
			_apply_kit_slider(slider)
		slider.value_changed.connect(func(value: float) -> void: _set_sound_setting(key, value, false))
		slider.drag_ended.connect(func(_is_changed: bool) -> void:
			UserSettings.save_all(_user_settings, _settings_path)
			_play_sfx(&"sfx_ui_click")
		)
		row.add_child(slider)
		var percent: Label = _create_kit_label("", 15, COLOR_TEXT) if is_kit else _create_label("", 13, COLOR_TEXT)
		percent.custom_minimum_size = Vector2(42.0, 0.0)
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(percent)
		controls[key] = {"label": label, "slider": slider, "percent": percent}
	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 6)
	parent.add_child(button_row)
	button_row.add_child(_create_motion_button(is_kit))
	controls["mute"] = _create_button("", func() -> void: _set_sound_setting("muted", not bool(_user_settings["muted"]), true))
	button_row.add_child(controls["mute"])
	var dev_row: HBoxContainer = HBoxContainer.new()
	dev_row.add_theme_constant_override("separation", 8 if is_kit else 6)
	(view_box if is_kit else parent).add_child(dev_row)
	controls["dev"] = _create_button("", func() -> void: set_dev_mode(not bool(_user_settings["dev_mode"])))
	controls["dev_panel"] = _create_button("", open_dev_panel)
	dev_row.add_child(controls["dev"])
	dev_row.add_child(controls["dev_panel"])
	if is_kit:
		button_row.move_child(controls["mute"], 0)
		button_row.add_theme_constant_override("separation", 24)
		for button: Button in [controls["mute"], controls["dev"], controls["dev_panel"]]:
			button.custom_minimum_size.x = 1.0
		_apply_kit_button(controls["dev_panel"], false, 36.0, 15, &"tune")
	_add_ui_scale_row(view_box if is_kit else parent, controls)
	_sound_controls.append(controls)
	_refresh_sound_controls()


func _add_ui_scale_row(parent: Container, controls: Dictionary) -> void:
	var is_kit: bool = controls["is_kit"]
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label: Label = _create_kit_label("", 15, COLOR_TEXT) if is_kit else _create_label("", 13, COLOR_TEXT)
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = UI_SCALE_MIN
	slider.max_value = UI_SCALE_MAX
	slider.step = 10.0
	slider.custom_minimum_size = Vector2(0.0, 28.0 if is_kit else 30.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_kit:
		_apply_kit_slider(slider)
	row.add_child(slider)
	var percent: Label = _create_kit_label("", 15, COLOR_TEXT) if is_kit else _create_label("", 13, COLOR_TEXT)
	percent.custom_minimum_size = Vector2(50.0, 0.0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	controls["ui_scale"] = {"label": label, "slider": slider, "percent": percent}
	# 끄는 동안 화면이 바뀌면 손잡이가 손에서 벗어나므로, 놓았을 때 크기를 바꾼다
	slider.drag_started.connect(slider.set_meta.bind("dragging", true))
	slider.drag_ended.connect(func(_is_changed: bool) -> void:
		slider.remove_meta("dragging")
		set_ui_scale(roundi(slider.value))
		_play_sfx(&"sfx_ui_click")
	)
	slider.value_changed.connect(func(value: float) -> void:
		percent.text = "%d%%" % roundi(value)
		if not slider.has_meta("dragging"): # 방향키나 휠
			set_ui_scale(roundi(value))
	)


func _refresh_sound_controls() -> void:
	for controls: Dictionary in _sound_controls:
		for spec: Array in [["bgm_volume", "ui.settings.bgm", "배경음"], ["sfx_volume", "ui.settings.sfx", "효과음"]]:
			var row: Dictionary = controls[spec[0]]
			var value: float = float(_user_settings[spec[0]])
			(row["label"] as Label).text = _tr(spec[1], spec[2])
			(row["slider"] as HSlider).set_value_no_signal(value)
			(row["percent"] as Label).text = "%d%%" % roundi(value * 100.0)
		(controls["ui_scale"]["label"] as Label).text = _tr("ui.settings.ui_scale", "UI 크기")
		(controls["ui_scale"]["slider"] as HSlider).set_value_no_signal(float(_user_settings["ui_scale"]))
		(controls["ui_scale"]["percent"] as Label).text = "%d%%" % int(_user_settings["ui_scale"])
		(controls["dev"] as Button).text = _tr("ui.dev.toggle_on", "개발자 모드: 켬") if bool(_user_settings["dev_mode"]) else _tr("ui.dev.toggle_off", "개발자 모드: 끔")
		(controls["dev_panel"] as Button).text = _tr("ui.dev.panel", "관리자 화면")
		(controls["dev_panel"] as Button).visible = is_dev_mode()
		(controls["dev"] as Button).visible = can_use_dev_tools()
		(controls["mute"] as Button).text = _tr("ui.settings.sound_off", "소리: 끔") if bool(_user_settings["muted"]) else _tr("ui.settings.sound_on", "소리: 켬")
		if bool(controls["is_kit"]):
			_apply_kit_switch(controls["mute"], not bool(_user_settings["muted"]))
			_apply_kit_button(controls["dev"], false, 36.0, 15, &"box_on" if bool(_user_settings["dev_mode"]) else &"box_off")


# ==============================================================================
# 개발자 모드: 타일 위험도 점과 관리자 화면. 기기 설정에만 저장하고 세이브에는 넣지 않는다.
# ==============================================================================
## 테스트용(디버그) 빌드와 편집기에서만 쓴다. 출시용(릴리스) 빌드에는 버튼도 나오지 않는다.
static func can_use_dev_tools() -> bool:
	return OS.is_debug_build()


func is_dev_mode() -> bool:
	return can_use_dev_tools() and bool(_user_settings.get("dev_mode", false))


func set_dev_mode(enabled: bool) -> void:
	_user_settings["dev_mode"] = enabled and can_use_dev_tools()
	UserSettings.save_all(_user_settings, _settings_path)
	if not enabled:
		close_dev_panel()
	_apply_dev_options()
	_refresh_sound_controls()


func _apply_dev_options() -> void:
	if _user_settings.is_empty():
		return
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_dev_options"):
		_game_state.call("set_dev_options", is_dev_mode(), _user_settings["balance"])
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and "show_risk_markers" in _hex_map_view:
		_hex_map_view.set("show_risk_markers", is_dev_mode())
		_hex_map_view.set("show_piece_labels", is_dev_mode())
		_hex_map_view.call("queue_redraw")


func is_dev_panel_open() -> bool:
	return _dev_panel_layer != null and _dev_panel_layer.visible


func open_dev_panel() -> bool:
	if not _ui_built or not is_dev_mode():
		return false
	if _dev_panel_layer != null: # 언어가 바뀌었을 수 있으므로 열 때마다 다시 만든다
		_dev_panel_layer.free()
	_build_dev_panel()
	_dev_panel_layer.visible = true
	return true


func close_dev_panel() -> void:
	if _dev_panel_layer != null:
		_dev_panel_layer.visible = false


func set_balance_value(key: String, value: float) -> void:
	var spec: Dictionary = GameStateScript.BALANCE_PARAMS[key]
	(_user_settings["balance"] as Dictionary)[key] = clampf(value, float(spec["min"]), float(spec["max"]))
	_apply_dev_options()
	UserSettings.save_all(_user_settings, _settings_path)


## 바꾼 값을 통째로 갈아 끼운다. 관리자 화면에서 코드를 붙여 넣을 때 쓴다.
func replace_balance_values(values: Dictionary) -> void:
	_user_settings["balance"] = values.duplicate(true)
	_apply_dev_options()
	UserSettings.save_all(_user_settings, _settings_path)


func reset_balance_values() -> void:
	replace_balance_values({})
	if is_dev_panel_open():
		open_dev_panel()


func _build_dev_panel() -> void:
	var panel: DevPanel = DevPanel.new()
	panel.name = "DevPanelLayer"
	panel.visible = false
	_dev_panel_layer = panel
	_root_control.add_child(panel)
	panel.setup(self)


func get_balance_default(key: String) -> float:
	return float(_game_state.call("get_balance_default", key))


## 이 기기에서 바꾼 값. 단일 수치는 이름, 표 값은 "표/키/..." 경로로 적는다.
func get_balance_overrides() -> Dictionary:
	return _user_settings["balance"]


## 기본값과 같아지면 지워서, 나중에 기본값이 바뀌면 따라가게 한다.
func set_tuning_value(path: String, value: Variant, default_value: Variant) -> void:
	var overrides: Dictionary = _user_settings["balance"]
	var is_default: bool = value == default_value if value is Array or value is String else is_equal_approx(float(value), float(default_value))
	if is_default:
		overrides.erase(path)
	else:
		overrides[path] = value
	_apply_dev_options()
	UserSettings.save_all(_user_settings, _settings_path)


func _create_dev_label(text: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
	label.add_theme_color_override("font_color", COLOR_TEXT)
	return label


## 연출 중에는 투명한 막이 입력을 받는다. 다시 탭하거나 키를 누르면 연출을 건너뛴다.
func is_motion_locked() -> bool:
	return _motion_shield != null and is_instance_valid(_motion_shield) and _motion_shield.visible


func skip_motion() -> void:
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.has_method("finish_motion"):
		_hex_map_view.call("finish_motion")
	_combat_fx.finish_all()
	if _dice_card != null:
		_dice_card.finish_roll()
	if _audio != null:
		_audio.cancel_delayed()
	if _swarm_alert != null:
		_swarm_alert.stop()
	_end_motion_lock()


func set_reduce_motion(enabled: bool) -> void:
	_user_settings["reduce_motion"] = enabled
	UserSettings.save_all(_user_settings, _settings_path)
	skip_motion()
	_apply_motion_setting()


func _can_play_motion() -> bool:
	return motion_enabled and not bool(_user_settings["reduce_motion"])


func _apply_motion_setting() -> void:
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and "motion_enabled" in _hex_map_view:
		_hex_map_view.set("motion_enabled", _can_play_motion())
	for key: String in _ribbon_cells:
		_refresh_vital_alarm(key)
	for button: Button in _motion_buttons:
		if is_instance_valid(button):
			button.text = _tr("ui.settings.motion_reduced", "연출: 줄이기") if bool(_user_settings["reduce_motion"]) else _tr("ui.settings.motion_full", "연출: 보통")
			if button.has_meta("is_kit"):
				_apply_kit_switch(button, not bool(_user_settings["reduce_motion"]))


func _create_motion_button(is_kit: bool = false) -> Button:
	var button: Button = _create_button("", func() -> void: set_reduce_motion(not bool(_user_settings["reduce_motion"])))
	if is_kit:
		button.set_meta("is_kit", true)
		button.custom_minimum_size.x = 1.0
	_motion_buttons.append(button)
	_apply_motion_setting()
	return button


func _begin_motion_lock() -> void:
	if _root_control == null:
		return
	if _motion_shield == null:
		_motion_shield = Control.new()
		_motion_shield.name = "MotionShield"
		_motion_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
		_motion_shield.mouse_filter = Control.MOUSE_FILTER_STOP
		_motion_shield.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				skip_motion()
		)
		_root_control.add_child(_motion_shield)
	_motion_shield.visible = true
	_motion_shield.move_to_front()
	_veil_new_modals.call_deferred() # 같은 프레임에서 열리는 전투·이벤트·결과 창을 그리기 전에 가린다


func _veil_new_modals() -> void:
	if not is_motion_locked():
		return
	_motion_shield.move_to_front()
	var is_board_motion: bool = not _is_combat_motion
	var popup: CanvasItem = null
	if _is_dice_rolling() and _popup_is_event: # 이벤트 그림 위에서 구르는 동안 결과 글만 가린다
		popup = _popup_text_column
	elif _is_combat_motion or _is_dice_rolling():
		popup = _combat_popup_layer
	for layer: CanvasItem in [_event_modal_layer, _loot_modal_layer, _trade_layer, _sleep_modal_layer, _end_modal_layer, _combat_session_layer if is_board_motion else null, popup, _popup_rolls_box if popup != null and popup == _popup_text_column else null]:
		if layer != null and layer.is_visible_in_tree() and not _veiled_layers.has(layer):
			layer.modulate.a = 0.0
			_veiled_layers.append(layer)


func _end_motion_lock() -> void:
	if not is_motion_locked():
		return
	_motion_shield.visible = false
	_refresh_first_guide.call_deferred()
	if _combat_fx_timer != null:
		_combat_fx_timer.kill()
		_combat_fx_timer = null
	if _is_pre_combat_dice:
		_is_pre_combat_dice = false
		_dice_card.hide_card()
		_set_popup_close_buttons_visible(true)
		_hide_combat_popup()
	if _is_combat_motion:
		_is_combat_motion = false
		_reset_combat_player_pose()
		_refresh_manual_combat_ui()
		if not _veiled_layers.is_empty() and _dice_card != null:
			_dice_card.hide_card() # 보상 창 위에 주사위가 남지 않게 한다
	for layer: CanvasItem in _veiled_layers:
		if is_instance_valid(layer):
			layer.modulate.a = 1.0
	if not _veiled_layers.is_empty():
		_play_sfx(&"sfx_ui_popup_open")
	_veiled_layers.clear()
	_show_popup_dice()
	_sync_board_chrome_for_modals()
	_sync_map_interaction_lock() # 움직이는 동안 미뤄 둔 알림


## 적 말은 전투마다 새로 만들지만 생존자 말은 계속 쓰므로, 쓰러진 모습을 지우고 다시 세운다.
func _reset_combat_player_pose() -> void:
	if _combat_player_mini == null or not is_instance_valid(_combat_player_mini):
		return
	_combat_player_mini.rotation_degrees = 0.0
	_combat_player_mini.modulate = Color.WHITE
	_combat_player_mini.position = Vector2.ZERO


## 이벤트 결과 창이 열려 있는 동안 판정 주사위를 그림 위에 계속 남긴다.
func _show_popup_dice() -> void:
	if _popup_dice != null and not _popup_dice.visible and not _popup_dice_spec.is_empty() and _is_event_result_visible():
		if _dice_card != null:
			_dice_card.hide_card() # 같은 주사위를 두 장 겹쳐 보이지 않는다
		_popup_dice.show_result(_popup_dice_spec)


## 판정에 실패해 바로 전투가 되는 이벤트: 결과 창에 주사위를 잠깐 보여 준 뒤 이미 시작된 전투 창을 드러낸다.
## 전투를 미루지 않으므로 이 사이에 저장하거나 창을 열어도 전투가 빠지거나 두 번 시작되지 않는다.
func _show_pre_combat_dice(ev: Dictionary, card_labels: PackedStringArray, delta_summary: String) -> void:
	_is_pre_combat_dice = true
	_show_event_result_popup(ev, card_labels, delta_summary, COLOR_WARN)
	_set_popup_close_buttons_visible(false)
	_popup_gameover_hint_label.text = _tr("ui.event.combat_soon", "곧 전투가 시작됩니다 (누르면 바로 시작)")
	_popup_gameover_hint_label.visible = true
	_hold_motion_lock(PRE_COMBAT_DICE_SEC)
	if _is_dice_rolling():
		_combat_fx.call_after(_combat_popup_panel, DiceRollCard.ROLL_SEC, _reveal_pre_combat_result)
	else:
		_reveal_pre_combat_result()


func _set_popup_close_buttons_visible(is_shown: bool) -> void:
	_popup_close_button.visible = is_shown
	(_combat_popup_panel.find_child("CornerCloseButton", true, false) as Control).visible = is_shown


func _reveal_pre_combat_result() -> void:
	if not _is_pre_combat_dice:
		return
	_popup_text_column.modulate.a = 1.0
	_popup_rolls_box.modulate.a = 1.0
	_dice_card.hide_card()
	_show_popup_dice()


## 주사위를 보여 주는 중이면 바로 전투 화면으로 넘어간다.
func _finish_pre_combat_dice() -> void:
	if _is_pre_combat_dice:
		skip_motion()


func _is_dice_rolling() -> bool:
	return _dice_card != null and _dice_card.is_rolling()


## 이미 정해진 판정을 주사위로 굴려 보여 주고, 입력을 막을 시간(초)을 돌려준다. '연출 줄이기'면 결과만 바로 띄우고 0이다.
func _show_dice_card(spec: Dictionary) -> float:
	if not _ui_built or _root_control == null or not is_inside_tree():
		return 0.0
	if _dice_card == null:
		_dice_card = DiceRollCard.new()
		_root_control.add_child(_dice_card)
		_dice_card.visibility_changed.connect(_sync_combat_center_with_dice)
	var is_animated: bool = _can_play_motion()
	# 전투에서는 헥스 테이블 위, 맵 이벤트에서는 이벤트 그림 위에서 굴린다 (결과 창의 그림도 같은 자리다)
	_ensure_combat_popup()
	_dice_card.set_stage(_combat_arena_row if is_manual_combat_active() else _event_art_frame)
	if not is_manual_combat_active():
		_dice_card.set_stage(_popup_art_frame)
	_dice_card.play(spec, is_animated)
	_sync_combat_center_with_dice()
	_dice_card.move_to_front()
	return DiceRollCard.ROLL_SEC if is_animated else 0.0


## 주사위가 구르는 자리와 겹치지 않게, 주사위가 보이는 동안 가운데 판정판과 전투 기록을 비운다.
func _sync_combat_center_with_dice() -> void:
	if _combat_dice_panel == null:
		return
	var alpha: float = 0.0 if _dice_card.visible and is_manual_combat_active() else 1.0
	_combat_dice_panel.modulate.a = alpha
	_combat_log_panel.modulate.a = alpha


## 맵 이벤트 판정: 주사위 1개 + 능력치·아이템 보정. 굴리는 동안 뒤이어 열리는 창은 가려 둔다.
func _play_check_dice(check_res: Dictionary) -> void:
	if int(check_res.get("die", 0)) <= 0 or EventRolls.is_fixed(check_res): # 정해진 확률로 정한 결과에는 굴린 눈이 없다
		_last_check_spec = {}
		return
	var is_success: bool = bool(check_res.get("success", false))
	var bonuses: Array[String] = ["%s %s" % [_get_stat_label(str(check_res.get("stat", ""))), _format_signed(int(check_res.get("stat_bonus", 0)))]]
	var parts: Dictionary = check_res.get("breakdown", {}) as Dictionary
	if int(parts.get("tool_bonus", 0)) != 0:
		bonuses.append("%s %s" % [_get_item_display_name({"id": parts["tool_source"]}, false), _format_signed(int(parts["tool_bonus"]))])
	if int(parts.get("infection_penalty", 0)) != 0:
		bonuses.append("%s %s" % [_tr("ui.event.check_infection", "감염"), _format_signed(int(parts["infection_penalty"]))])
	if int(parts.get("relic_bonus", 0)) != 0:
		bonuses.append("%s %s" % [_tr("ui.stat_source.relic", "유물"), _format_signed(int(parts["relic_bonus"]))])
	_play_sfx(&"sfx_dice_roll")
	_last_check_spec = {
		"dice": [{"face": check_res["die"], "caption": _tr("ui.dice.roll", "주사위 %d", [int(check_res["die"])])}],
		"bonuses": bonuses,
		"total": _tr("ui.dice.vs_target", "%d / 목표 %d", [int(check_res.get("total", 0)), int(check_res.get("dc", 0))]),
		"result": _get_check_outcome(check_res),
		"color": COLOR_OK if is_success else COLOR_WARN,
	}
	var lock_sec: float = _show_dice_card(_last_check_spec)
	if lock_sec > 0.0:
		_hold_motion_lock(lock_sec)


## 전투 판정: 내 주사위와 적 주사위를 함께 굴린다. 공격 연출이 시작될 시각을 돌려준다.
func _play_combat_dice(dice: Dictionary) -> float:
	var my_die: int = int(dice.get("player_die", 0))
	if my_die <= 0:
		return 0.0
	var enemy_die: int = int(dice.get("enemy_die", 0))
	var my_total: int = int(dice.get("attack_total", my_die))
	var enemy_total: int = int(dice.get("evade_total", enemy_die))
	var is_flee: bool = StringName(dice.get("action", &"")) == &"flee"
	var is_success: bool = bool(dice.get("hit", false))
	var bonuses: Array[String] = []
	for mod: Dictionary in dice.get("mods", []) as Array:
		bonuses.append(_format_combat_mod(mod))
	if enemy_total != enemy_die:
		bonuses.append("%s %s" % [_tr("ui.dice.enemy", "적 보정"), _format_signed(enemy_total - enemy_die)])
	if is_flee and is_success and my_total < enemy_total:
		bonuses.append(_tr("ui.dice.second_chance", "아이템 재도전"))
	var result_text: String = _tr("ui.dice.escaped", "도주 성공") if is_success else _tr("ui.dice.caught", "도주 실패")
	if not is_flee:
		result_text = _tr("ui.dice.hit", "명중! 피해 %d", [int(dice.get("damage", 0))]) if is_success else _tr("ui.combat.miss", "빗나감")
	return _show_dice_card({
		"dice": [{"face": my_die, "caption": _tr("ui.dice.mine", "나 %d", [my_die])}, {"face": enemy_die, "caption": _tr("ui.dice.theirs", "적 %d", [enemy_die])}],
		"bonuses": bonuses,
		"total": _tr("ui.dice.versus", "%d 대 %d", [my_total, enemy_total]),
		"result": result_text,
		"color": COLOR_OK if is_success else COLOR_WARN,
	})


## 보정 하나를 "근력 +2"처럼 적는다.
func _format_combat_mod(mod: Dictionary) -> String:
	var fallbacks: Dictionary = {
		"base": "기본", "strength": "근력", "agility": "민첩", "attack": "공격력", "high_ground": "언덕", "first_shot": "첫 사격", "focus": "집중",
		"heavy_weapon": "무거운 무기", "guard": "방어 태세", "pack": "무리", "surround": "포위", "heavy_strike": "강타", "bite": "물어뜯기", "foe_speed": "상대 속도", "retreat": "달아나는 중", "relic": "유물", "disguise": "썩은 냄새",
	}
	var key: String = str(mod["key"])
	var label: String = ""
	if key != "weapon":
		label = _tr("ui.combat.mod_" + key, str(fallbacks.get(key, key)))
	elif (mod.get("card", {}) as Dictionary).is_empty():
		label = _tr("ui.combat.held_weapon", "소지 무기")
	else:
		label = _get_item_display_name(mod["card"], false)
	return "%s %s" % [label, _format_signed(int(mod["value"]))]


func _format_combat_mods(mods: Array) -> String:
	return " · ".join(PackedStringArray(mods.map(_format_combat_mod))) if not mods.is_empty() else _tr("ui.combat.mod_none", "보정 없음")


static func _sum_combat_mods(mods: Array) -> int:
	return mods.reduce(func(sum: int, mod: Dictionary) -> int: return sum + int(mod["value"]), 0)


## sec 동안 입력을 막고 새 창을 가린 뒤 푼다. 지도 이동 연출이 아직 남아 있으면 그쪽이 끝날 때 풀린다.
func _hold_motion_lock(sec: float) -> void:
	_begin_motion_lock()
	if _dice_card != null: # 적의 선공에 쓰러지면 주사위를 굴린 적이 없을 수 있다
		_dice_card.move_to_front()
	if _combat_fx_timer != null:
		_combat_fx_timer.kill()
	_combat_fx_timer = create_tween()
	_combat_fx_timer.tween_interval(sec)
	_combat_fx_timer.tween_callback(_end_motion_lock)


## 끝난 판정(report)을 순서대로 보여 준다. target_index는 행동하기 전에 고른 적이다.
func _play_combat_fx(report: Dictionary, target_index: int) -> void:
	if not is_inside_tree() or not is_manual_combat_active():
		return
	var dice_sec: float = _play_combat_dice(report["dice"] as Dictionary)
	if not _can_play_motion():
		if (report["events"] as Array).any(func(event: Dictionary) -> bool: return bool(event.get("hit", false))):
			_play_sfx(&"sfx_hit_light")
		return
	_combat_fx.finish_all()
	var result_rows: Dictionary = _fill_combat_result(report)
	for row: Control in result_rows.values():
		row.modulate.a = 0.0
	_combat_dice_summary_label.text = ""
	var miss_text: String = _tr("ui.combat.miss", "빗나감")
	var at_sec: float = dice_sec # 주사위가 멈춘 뒤에 말이 움직인다
	var events: Array = report["events"] as Array
	for i: int in range(events.size()):
		var event: Dictionary = events[i] as Dictionary
		if result_rows.has(i): # 결과판의 줄은 그 공격이 닿을 때 나타난다
			_combat_fx.call_after(result_rows[i], at_sec, (result_rows[i] as Control).set_modulate.bind(Color.WHITE))
		if event["action"] == &"assist":
			at_sec = _play_companion_assist(events, i, at_sec)
		if event["action"] == &"splash":
			_combat_fx.play_hit_reaction(_get_combat_enemy_mini(int(event["target_index"])), 1.0, int(event["damage"]), at_sec)
			_combat_fx.call_after(_combat_session_panel, at_sec, _show_combat_hp.bind(int(event["target_index"]), int(event["target_hp"])))
		if not event.has("hit_die"):
			continue
		var is_player: bool = event["actor"] == &"player"
		var enemy_mini: Control = _get_combat_enemy_mini(target_index if is_player else int(event["enemy_index"]))
		var is_heavy: bool = int(event["damage_die"]) == 6 or int(event["target_hp"]) <= 0
		var attacker: Control = _combat_player_mini if is_player else enemy_mini
		var target: Control = enemy_mini if is_player else _combat_player_mini
		if bool(event["hit"]) and _audio != null:
			_audio.play_sfx_after(&"sfx_hit_light", at_sec + CombatFx.LUNGE_READY_SEC + CombatFx.LUNGE_DASH_SEC)
		var strike_sec: float = at_sec
		at_sec = _combat_fx.play_strike(attacker, target, 1.0 if is_player else -1.0, int(event["damage"]), is_heavy and bool(event["hit"]), miss_text, at_sec)
		if bool(event["hit"]):
			var contact_sec: float = strike_sec + CombatFx.LUNGE_READY_SEC + CombatFx.LUNGE_DASH_SEC
			_combat_fx.call_after(target, contact_sec, _show_combat_hp.bind(target_index if is_player else -1, int(event["target_hp"])))
			if not is_player:
				var pain: float = float(event["damage"]) / float(maxi(1, int((_active_combat_session.get("player") as Dictionary)["max_hp"])))
				_combat_fx.play_screen_hurt(_combat_hurt_flash, clampf(0.4 + pain * 3.0, 0.4, 1.0), contact_sec)
				_combat_fx.play_punch(_combat_hp_value_label, contact_sec)
			if int(event["target_hp"]) <= 0:
				at_sec = _combat_fx.play_defeat(target, 1.0 if is_player else -1.0, at_sec)
	if at_sec > 0.0 and bool(_active_combat_session.call("is_finished")):
		at_sec += COMBAT_END_HOLD_SEC
	if at_sec > 0.0:
		_hold_motion_lock(at_sec)


## 동료들이 함께 살짝 나서고, 같은 적은 한 번만 흔들린다. 돌려주는 값은 다음 움직임을 시작할 시각이다.
func _play_companion_assist(events: Array, index: int, start_sec: float) -> float:
	var event: Dictionary = events[index]
	if _combat_companion_minis.has(event["companion"]):
		_combat_fx.play_nudge(_combat_companion_minis[event["companion"]], start_sec)
	var next: Dictionary = events[index + 1] if index + 1 < events.size() else {}
	if next.get("action", &"") == &"assist" and int(next["target_index"]) == int(event["target_index"]):
		return start_sec
	var contact_sec: float = start_sec + CombatFx.NUDGE_SEC
	_combat_fx.play_hit_reaction(_get_combat_enemy_mini(int(event["target_index"])), 1.0, int(event["damage"]), contact_sec)
	_combat_fx.call_after(_combat_session_panel, contact_sec, _show_combat_hp.bind(int(event["target_index"]), int(event["target_hp"])))
	return contact_sec + CombatFx.HIT_SEC


## 맞는 순간 말 아래의 체력만 먼저 바꾼다. index가 -1이면 생존자다.
func _show_combat_hp(index: int, hp: int) -> void:
	if _active_combat_session == null:
		return
	if index < 0:
		_set_combat_player_hp(hp, int((_active_combat_session.get("player") as Dictionary)["max_hp"]))
	elif index < _combat_target_buttons.size():
		var enemy: Dictionary = (_active_combat_session.get("enemies") as Array)[index] as Dictionary
		_combat_target_buttons[index].text = "%s\nHP %d/%d" % [_combat_target_buttons[index].text.get_slice("\n", 0), hp, int(enemy["max_hp"])]
		var gauge: CombatGauge = _combat_targets_row.get_node("EnemyUnitCard_%d" % index).find_child("HpGauge", true, false) as CombatGauge
		gauge.set_value(hp, int(enemy["max_hp"]), true)


func _set_combat_player_hp(hp: int, max_hp: int) -> void:
	_combat_hp_value_label.text = "%d/%d" % [hp, max_hp]
	var ratio: float = float(hp) / float(max_hp)
	_combat_hp_value_label.add_theme_color_override("font_color", UiThemeB.COLOR_INK if ratio > 0.5 else (COLOR_CAUTION if ratio > 0.25 else COLOR_WARN))
	_combat_hp_gauge.set_value(hp, max_hp, _can_play_motion())


func _get_combat_enemy_mini(index: int) -> Control:
	var slot: Node = _combat_targets_row.get_node_or_null("EnemyUnitCard_%d" % index)
	return slot.find_child("MiniPiece", true, false) as Control if slot != null else null


## 전투는 상단 바까지 덮어 화면을 채운다. 전투 중 가방이나 도감을 열면 전투를 가리고 상단 바를 돌려놓는다.
func _sync_combat_screen() -> void:
	var is_combat_on_top: bool = is_manual_combat_active() and not is_backpack_modal_open() and not is_enemy_intel_open()
	if _combat_session_panel != null and is_instance_valid(_combat_session_panel):
		_combat_session_panel.visible = is_combat_on_top
	if _top_vitals_ribbon_panel != null and is_instance_valid(_top_vitals_ribbon_panel):
		_top_vitals_ribbon_panel.visible = not is_combat_on_top


func _sync_board_chrome_for_modals() -> void:
	if is_main_menu_open() or is_motion_locked(): # 연출이 끝나면 _end_motion_lock()이 다시 부른다
		return
	_update_board_side_panels_visibility()
	var show_board_chrome: bool = not (style_b_clean_board_layout and _is_any_book_modal_open())
	_sync_combat_screen()
	if _bottom_action_panel != null and is_instance_valid(_bottom_action_panel):
		_bottom_action_panel.visible = show_board_chrome and not _is_event_window_open()
	if _day_phase_badge_panel != null and is_instance_valid(_day_phase_badge_panel):
		_day_phase_badge_panel.visible = show_board_chrome or style_b_clean_board_layout
	# 가방이 아닌 책 모달이 상단 바와 겹치지 않도록, 모달 중에는 게이지와 AP만 남기고 상단 바를 낮춘다.
	var show_full_ribbon: bool = show_board_chrome or not _is_ribbon_reduced()
	if style_b_clean_board_layout and _top_vitals_ribbon_panel != null:
		_top_unified_status_box.visible = show_full_ribbon
		_top_ribbon_divider.visible = show_full_ribbon
		_console_menu_button.visible = show_full_ribbon
		_refresh_menu_button()
		_ribbon_effects_col.visible = show_full_ribbon
		(_top_ribbon_divider.get_parent().get_child(_ribbon_effects_col.get_index() + 1) as Control).visible = show_full_ribbon
		_layout_status_ribbon()
	if _active_effects_toggle_button != null and is_instance_valid(_active_effects_toggle_button):
		_active_effects_toggle_button.visible = show_full_ribbon
		_active_effects_toggle_button.mouse_filter = Control.MOUSE_FILTER_STOP if show_board_chrome else Control.MOUSE_FILTER_IGNORE # 펼친 목록은 가방에 가려지므로 가방에서는 누르지 않는다
	if not show_board_chrome and _active_effects_tray_panel != null and is_instance_valid(_active_effects_tray_panel):
		_active_effects_tray_panel.visible = false


func open_backpack_modal(initial_tab: StringName = &"") -> bool:
	if not _ui_built or _root_control == null:
		return false
	if initial_tab == BACKPACK_TAB_USE or initial_tab == BACKPACK_TAB_CRAFT or initial_tab == BACKPACK_TAB_DISMANTLE or initial_tab == BACKPACK_TAB_RELIQUARY:
		_backpack_active_tab = initial_tab
	_selected_equip_slot = ""
	_ensure_backpack_modal()
	if _backpack_modal_layer == null:
		return false
	_backpack_modal_layer.move_to_front()
	_backpack_modal_layer.visible = true
	_sync_board_chrome_for_modals()
	_refresh_backpack_modal()
	return true


func close_backpack_modal() -> void:
	clear_vital_preview()
	if _backpack_modal_layer != null and is_instance_valid(_backpack_modal_layer):
		_backpack_modal_layer.visible = false
	_sync_board_chrome_for_modals()


func toggle_backpack_modal() -> bool:
	if is_backpack_modal_open():
		close_backpack_modal()
		return false
	return open_backpack_modal()


func _load_backpack_recipe_ids() -> void:
	_backpack_recipe_ids.clear()
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script != null and foraging_script.has_method("get_craft_recipe_ids"):
		var raw_ids: Variant = foraging_script.get_craft_recipe_ids()
		if raw_ids is Array:
			for rid: Variant in (raw_ids as Array):
				_backpack_recipe_ids.append(StringName(rid))
	if _backpack_recipe_ids.is_empty():
		_backpack_recipe_ids = [&"spear", &"campfire"]
	if not _backpack_recipe_ids.has(_backpack_selected_recipe_id):
		_backpack_selected_recipe_id = _backpack_recipe_ids[0]


func _resolve_backpack_foraging() -> RefCounted:
	var foraging: RefCounted = _foraging_system if _foraging_system != null else _ensure_foraging_system()
	if foraging == null:
		var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
		if foraging_script != null:
			foraging = foraging_script.new(null, _game_state, -1) as RefCounted
	return foraging


func get_backpack_action_preview() -> Dictionary:
	var has_state: bool = _game_state != null and is_instance_valid(_game_state)
	var card_count: int = int(_game_state.call("get_card_count")) if (has_state and _game_state.has_method("get_card_count")) else 0
	var card_limit: int = int(_game_state.call("get_card_limit")) if (has_state and _game_state.has_method("get_card_limit")) else 40
	var run_interactive: bool = has_state and _is_player_alive() and not _is_player_victory() and not has_pending_map_event()

	if _backpack_active_tab == BACKPACK_TAB_CRAFT:
		if _backpack_recipe_ids.is_empty():
			_load_backpack_recipe_ids()
		var foraging: RefCounted = _resolve_backpack_foraging()
		if foraging == null or not foraging.has_method("preview_craft_deterministic"):
			return {"tab": BACKPACK_TAB_CRAFT, "can_execute": false, "deterministic": true, "reason": &"missing_foraging_system"}
		var preview: Dictionary = (foraging.call("preview_craft_deterministic", _backpack_selected_recipe_id, _game_state) as Dictionary).duplicate(true)
		preview["tab"] = BACKPACK_TAB_CRAFT
		preview["can_execute"] = run_interactive and bool(preview.get("can_craft", false))
		return preview

	if _backpack_active_tab == BACKPACK_TAB_DISMANTLE:
		var foraging: RefCounted = _resolve_backpack_foraging()
		if foraging == null or not foraging.has_method("preview_dismantle_deterministic"):
			return {"tab": BACKPACK_TAB_DISMANTLE, "can_execute": false, "deterministic": true, "reason": &"missing_foraging_system"}
		var target_idx: int = _resolve_selected_dismantle_index()
		if target_idx < 0:
			return {
				"tab": BACKPACK_TAB_DISMANTLE,
				"ok": true,
				"can_dismantle": false,
				"can_execute": false,
				"deterministic": true,
				"reason": &"card_not_found",
				"predicted_card_count": card_count,
				"card_limit": card_limit,
				"would_exceed_limit": card_count > card_limit,
			}
		var preview: Dictionary = (foraging.call("preview_dismantle_deterministic", target_idx, _game_state) as Dictionary).duplicate(true)
		preview["tab"] = BACKPACK_TAB_DISMANTLE
		preview["can_execute"] = run_interactive and bool(preview.get("can_dismantle", false))
		return preview

	if _backpack_active_tab == BACKPACK_TAB_RELIQUARY: # 유물은 쓰는 물건이 아니다. 고른 가방 카드도 여기서는 건드리지 않는다
		return {"tab": BACKPACK_TAB_RELIQUARY, "ok": true, "can_use": false, "can_execute": false, "deterministic": true, "reason": &"no_usable_card", "ap_cost": 0, "predicted_card_count": card_count, "card_limit": card_limit, "would_exceed_limit": false}

	# [사용] 탭
	var worn_item: Dictionary = _get_selected_equipped_item()
	if not worn_item.is_empty():
		return {
			"tab": BACKPACK_TAB_USE, "ok": true, "is_unequip": true, "can_use": false, "can_execute": run_interactive, "deterministic": true, "reason": &"",
			"card": worn_item, "effect": {}, "ap_cost": 0, "predicted_card_count": card_count + 1, "card_limit": card_limit, "would_exceed_limit": card_count + 1 > card_limit,
		}
	var selected_card: Dictionary = _game_state.call("get_card_at", _backpack_selected_card_index) as Dictionary if has_state and _backpack_selected_card_index >= 0 else {}
	if str(selected_card.get("id", "")) == TRAP_ITEM_ID:
		var trap_reason: StringName = get_place_trap_block_reason()
		return {
			"tab": BACKPACK_TAB_USE, "ok": true, "is_trap": true, "can_use": trap_reason.is_empty(), "can_execute": run_interactive and trap_reason.is_empty(),
			"deterministic": true, "reason": trap_reason, "card_index": _backpack_selected_card_index, "card": selected_card.duplicate(true), "effect": {},
			"ap_cost": 1, "predicted_card_count": card_count - 1, "card_limit": card_limit, "would_exceed_limit": card_count - 1 > card_limit,
		}
	if str(selected_card.get("id", "")) == "campfire":
		var fire_reason: StringName = &"fire_present" if _is_on_campfire() else (&"in_combat" if is_manual_combat_active() else StringName(_resolve_backpack_foraging().call("get_campfire_block_reason", _game_state)))
		return {
			"tab": BACKPACK_TAB_USE, "ok": true, "is_campfire": true, "can_use": fire_reason.is_empty(), "can_execute": run_interactive and fire_reason.is_empty(),
			"deterministic": true, "reason": fire_reason, "card_index": _backpack_selected_card_index, "card": selected_card.duplicate(true), "effect": {},
			"ap_cost": int(_get_campfire_plan()["ap_cost"]), "predicted_card_count": card_count - 1, "card_limit": card_limit, "would_exceed_limit": card_count - 1 > card_limit,
		}
	var recipe_id: StringName = USE_TAB_RECIPES.get(str(selected_card.get("id", "")), &"")
	if not recipe_id.is_empty() and _resolve_backpack_foraging() != null:
		var craft: Dictionary = (_resolve_backpack_foraging().call("preview_craft_deterministic", recipe_id, _game_state) as Dictionary).duplicate(true)
		craft.merge({
			"tab": BACKPACK_TAB_USE, "is_reload": recipe_id == &"reload", "use_recipe": recipe_id, "can_use": bool(craft.get("can_craft", false)), "can_execute": run_interactive and bool(craft.get("can_craft", false)),
			"card_index": _backpack_selected_card_index, "card": selected_card.duplicate(true), "effect": {},
		}, true)
		return craft
	var use_entry: Dictionary = _resolve_selected_usable_entry()
	var equip_slot: String = _get_selected_card_equip_slot()
	if use_entry.is_empty() and not equip_slot.is_empty():
		var is_slot_empty: bool = (_game_state.call("get_equipped_item", equip_slot) as Dictionary).is_empty()
		var count_after_equip: int = card_count - (1 if is_slot_empty else 0) # 끼고 있던 장비는 가방으로 돌아온다
		return {
			"tab": BACKPACK_TAB_USE, "ok": true, "is_equip": true, "can_use": true, "can_execute": run_interactive,
			"deterministic": true, "reason": &"", "card_index": _backpack_selected_card_index, "card": selected_card.duplicate(true), "effect": {},
			"ap_cost": 0, "predicted_card_count": count_after_equip, "card_limit": card_limit, "would_exceed_limit": count_after_equip > card_limit,
		}
	if use_entry.is_empty():
		return {
			"tab": BACKPACK_TAB_USE,
			"ok": true,
			"can_use": false,
			"can_execute": false,
			"deterministic": true,
			"reason": &"no_usable_card",
			"ap_cost": 0,
			"predicted_card_count": card_count,
			"card_limit": card_limit,
			"would_exceed_limit": card_count > card_limit,
		}
	var predicted_after_use: int = maxi(0, card_count - 1)
	var is_wasted: bool = int((use_entry.get("effect", {}).get("delta", {}) as Dictionary).get("ap", 0)) > 0 and _get_current_ap() >= int(_game_state.get("max_ap")) # 행동력이 가득이면 아껴 둔다
	return {
		"tab": BACKPACK_TAB_USE,
		"ok": true,
		"can_use": not is_wasted,
		"can_execute": run_interactive and not is_wasted,
		"deterministic": true,
		"reason": &"ap_full" if is_wasted else &"",
		"card_index": int(use_entry.get("index", -1)),
		"card": (use_entry.get("card", {}) as Dictionary).duplicate(true),
		"effect": (use_entry.get("effect", {}) as Dictionary).duplicate(true),
		"ap_cost": 0,
		"predicted_card_count": predicted_after_use,
		"card_limit": card_limit,
		"would_exceed_limit": predicted_after_use > card_limit,
	}


func _resolve_selected_usable_entry() -> Dictionary:
	var entries: Array[Dictionary] = get_usable_card_entries()
	if entries.is_empty():
		return {}
	if _backpack_selected_card_index >= 0:
		for e: Dictionary in entries:
			if int(e.get("index", -1)) == _backpack_selected_card_index:
				return e
		return {}
	return entries[0]


func _resolve_selected_dismantle_index() -> int:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		return -1
	var cards: Array = _game_state.call("get_cards") as Array
	if _backpack_selected_card_index >= 0 and _backpack_selected_card_index < cards.size():
		return _backpack_selected_card_index
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if foraging_script != null and foraging_script.has_method("is_card_dismantlable"):
		for i: int in range(cards.size()):
			if cards[i] is Dictionary and bool(foraging_script.is_card_dismantlable(str((cards[i] as Dictionary).get("id", "")))):
				return i
	return -1


## 가방에서 고른 탄약 상자로 총을 채우거나 정수 알약으로 오염된 물을 정수한다. 조합 탭의 같은 레시피를 그대로 실행한다.
func _craft_from_use_tab(card_index: int, recipe_id: StringName) -> Dictionary:
	var used_id: String = str((_game_state.call("get_card_at", card_index) as Dictionary).get("id", ""))
	var res: Dictionary = _resolve_backpack_foraging().call("craft_deterministic", recipe_id, _game_state) as Dictionary
	refresh_from_state()
	if bool(res.get("ok", false)):
		_play_sfx(&"sfx_craft_ok")
		var output: Dictionary = res["output_card"]
		if bool(res.get("reloaded", false)):
			_append_log("장비", "%s 재장전 완료 (%s)" % [_get_item_display_name(output, true), _format_durability(output)], COLOR_OK)
		elif bool(res.get("lit_campfire", false)):
			_show_campfire_lit(res["warmth"], int(res["ap_cost"]))
		else:
			_append_log("조합", "%s 확정 제작" % _get_item_display_name(output, true), COLOR_OK)
		_reselect_backpack_card(card_index, used_id, false)
		_handle_ironman_autosave(&"craft")
	else:
		_append_log("장비" if recipe_id == &"reload" else "조합", "불가: %s" % _format_backpack_block_reason(StringName(res.get("reason", &""))), COLOR_WARN)
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return res


func trigger_backpack_primary_action() -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		return {"ok": false, "reason": &"pending_map_event"}

	if _backpack_active_tab == BACKPACK_TAB_USE:
		var preview: Dictionary = get_backpack_action_preview()
		if bool(preview.get("is_unequip", false)):
			return trigger_unequip_slot(_selected_equip_slot)
		if preview.has("use_recipe"):
			return _craft_from_use_tab(int(preview["card_index"]), preview["use_recipe"])
		if not bool(preview.get("can_use", false)):
			return {"ok": false, "reason": &"no_usable_card"}
		var used_index: int = int(preview.get("card_index", -1))
		if bool(preview.get("is_equip", false)):
			return trigger_equip_selected_card(used_index)
		var used_id: String = str((_game_state.call("get_card_at", used_index) as Dictionary).get("id", ""))
		var res: Dictionary = {}
		if bool(preview.get("is_trap", false)):
			res = trigger_place_trap(used_index)
		elif bool(preview.get("is_campfire", false)):
			res = trigger_use_campfire()
		else:
			res = trigger_use_card(used_index)
		_reselect_backpack_card(used_index, used_id, bool(res.get("became_empty", false)))
		if is_backpack_modal_open():
			_refresh_backpack_modal()
		return res
	if _backpack_active_tab == BACKPACK_TAB_RELIQUARY:
		return {"ok": false, "reason": &"no_usable_card"}

	var foraging: RefCounted = _resolve_backpack_foraging()
	if foraging == null:
		return {"ok": false, "reason": &"missing_foraging_system"}

	if _backpack_active_tab == BACKPACK_TAB_CRAFT:
		if not foraging.has_method("craft_deterministic"):
			return {"ok": false, "reason": &"unsupported_foraging"}
		var craft_res: Dictionary = foraging.call("craft_deterministic", _backpack_selected_recipe_id, _game_state) as Dictionary
		refresh_from_state()
		if bool(craft_res.get("ok", false)):
			_play_sfx(&"sfx_craft_ok")
			var out_c: Dictionary = craft_res.get("output_card", {}) as Dictionary
			var dur_str: String = " (%s)" % _format_durability(out_c) if out_c.has("durability") else ""
			if bool(craft_res.get("lit_campfire", false)):
				_show_campfire_lit(craft_res["warmth"], int(craft_res["ap_cost"]))
			elif bool(craft_res.get("repaired", false)):
				_append_log("수리", "%s 수리 완료%s" % [_get_item_display_name(out_c, true), dur_str], COLOR_OK)
			elif bool(craft_res.get("reloaded", false)):
				_append_log("장비", "%s 재장전 완료%s" % [_get_item_display_name(out_c, true), dur_str], COLOR_OK)
			else:
				_append_log("조합", "%s%s 확정 제작" % [_get_item_display_name(out_c, true), dur_str], COLOR_OK)
			_handle_ironman_autosave(&"craft")
		else:
			_append_log("조합", "불가: %s" % _format_backpack_block_reason(StringName(craft_res.get("reason", &""))), COLOR_WARN)
		if is_backpack_modal_open():
			_refresh_backpack_modal()
		return craft_res

	# [분해] 탭
	var target_idx: int = _resolve_selected_dismantle_index()
	if target_idx < 0:
		return {"ok": false, "reason": &"card_not_found"}
	if not foraging.has_method("dismantle_deterministic_at"):
		return {"ok": false, "reason": &"unsupported_foraging"}
	var dis_res: Dictionary = foraging.call("dismantle_deterministic_at", target_idx, _game_state) as Dictionary
	_reselect_backpack_card(target_idx, str(dis_res.get("card_id", "")))
	refresh_from_state()
	if bool(dis_res.get("ok", false)):
		_play_sfx(&"sfx_craft_ok")
		var out_labels: PackedStringArray = PackedStringArray()
		for item: Variant in (dis_res.get("outputs", []) as Array):
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var tag_dur: String = "(%s)" % _format_durability(d) if d.has("durability") else ""
				out_labels.append("%s%s" % [_get_item_display_name(d, false), tag_dur])
		_append_log("분해", "%s → %s 확정 분해" % [_get_item_display_name(str(dis_res.get("card_id", "")), false), ", ".join(out_labels)], COLOR_OK)
		_handle_ironman_autosave(&"dismantle")
	else:
		_append_log("분해", "불가: %s" % _format_backpack_block_reason(StringName(dis_res.get("reason", &""))), COLOR_WARN)
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return dis_res


## 쓴 뒤에도 같은 아이템이 남아 있으면 계속 고른 채로 둔다. 다 썼을 때만 선택을 푼다.
## is_same_slot: 생수병이 빈 물병이 된 것처럼 그 자리의 아이템이 모습만 바뀐 경우
func _reselect_backpack_card(card_index: int, card_id: String, is_same_slot: bool = false) -> void:
	var cards: Array = _game_state.call("get_cards") as Array
	_backpack_selected_card_index = -1
	if card_index >= 0 and card_index < cards.size() and (is_same_slot or str(cards[card_index].get("id", "")) == card_id):
		_backpack_selected_card_index = card_index
		return
	for i: int in range(cards.size()):
		if str(cards[i].get("id", "")) == card_id:
			_backpack_selected_card_index = i
			return


func trigger_empty_selected_container(card_index: int = -1) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state):
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		return {"ok": false, "reason": &"pending_map_event"}

	var foraging: RefCounted = _resolve_backpack_foraging()
	if foraging == null or not foraging.has_method("empty_container_at"):
		return {"ok": false, "reason": &"missing_foraging_system"}

	var target_idx: int = card_index if card_index >= 0 else _backpack_selected_card_index
	if target_idx < 0:
		var use_entry: Dictionary = _resolve_selected_usable_entry()
		if not use_entry.is_empty():
			target_idx = int(use_entry.get("index", -1))
	if target_idx < 0:
		return {"ok": false, "reason": &"card_not_found"}

	var res: Dictionary = foraging.call("empty_container_at", target_idx, _game_state) as Dictionary
	clear_vital_preview()
	refresh_from_state()
	if bool(res.get("ok", false)):
		var prev_c: Dictionary = res.get("previous_card", {}) as Dictionary
		var new_c: Dictionary = res.get("card", {}) as Dictionary
		_append_log("비우기", "%s → %s" % [_get_item_display_name(prev_c, false), _get_item_display_name(new_c, false)], COLOR_CAUTION)
		_handle_ironman_autosave(&"empty_container")
	else:
		_append_log("비우기", "불가: %s" % _format_backpack_block_reason(StringName(res.get("reason", &""))), COLOR_WARN)
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return res


func _format_backpack_block_reason(reason: StringName) -> String:
	match reason:
		&"missing_ingredients":
			return "재료 부족"
		&"needs_campfire":
			return "모닥불이 있는 칸에서만 가능"
		&"nothing_to_repair":
			return "수리할 장비 없음"
		&"nothing_to_reload":
			return _tr("ui.reason.nothing_to_reload", "재장전할 총 없음")

		&"missing_hex_grid":
			return "맵 미연결"
		&"insufficient_ap":
			return "AP 부족"
		&"fire_present", &"ap_full":
			return _format_survival_block_reason(reason)
		&"unknown_dismantle_recipe":
			return "분해 불가 카드"
		&"no_usable_card":
			return "사용 불가 카드"
		&"card_not_found":
			return "대상 카드 없음"
		&"player_dead", &"already_victory":
			return "런 종료"
		&"pending_map_event":
			return "이벤트 대기"
		_:
			return String(reason)


func _create_item_art_atlas(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var rid_key: int = tex.get_instance_id()
	if _backpack_item_atlas_cache.has(rid_key):
		return _backpack_item_atlas_cache[rid_key] as Texture2D
	var sz: Vector2 = tex.get_size()
	if sz.x <= 16.0 or sz.y <= 16.0:
		return tex
	# 504x710 카드 에셋인 경우 상단 수채화 일러스트 영역만 깔끔히 크롭해 밝은 슬롯 카드에 자연스럽게 배치
	if sz.y > sz.x * 1.15:
		var text_box_rect: Rect2 = _get_card_text_box_anchors(tex)
		var crop_top: float = sz.y * 0.065
		var crop_bottom: float = maxf(crop_top + 16.0, sz.y * clampf(text_box_rect.position.y - 0.04, 0.42, 0.62))
		var crop_left: float = sz.x * 0.10
		var crop_w: float = sz.x * 0.80
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(crop_left, crop_top, crop_w, crop_bottom - crop_top)
		_backpack_item_atlas_cache[rid_key] = atlas
		return atlas
	_backpack_item_atlas_cache[rid_key] = tex
	return tex


## 테두리와 그림자가 없는 단색 바탕
func _create_flat_style(color: Color, radius: int, pad: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad.x
	style.content_margin_right = pad.x
	style.content_margin_top = pad.y
	style.content_margin_bottom = pad.y
	return style


## 좁은 칸에 쓰는 스탯 이름. 영어는 낱말이 길어 STR, AGI처럼 줄인다.
func _get_stat_short_name(stat_key: String) -> String:
	if get_locale_code() == "en":
		for spec: Dictionary in STAT_DISPLAY_ORDER:
			if str(spec["key"]) == stat_key:
				return str(spec["label"]).get_slice("(", 1).trim_suffix(")")
	return _tr("ui.stat.willpower_short", "의지") if stat_key == "willpower" else _tr("ui.stat.%s" % stat_key, stat_key)


func _create_hairline() -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = Color(UiThemeB.COLOR_SAND_DEEP.darkened(0.12), 0.8)
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## 스탯창 한 칸: 이름 + 수치. 버프는 초록 ▲, 디버프는 빨강 ▼.
func _create_backpack_stat_badge(stat_key: String) -> Control:
	var plate: PanelContainer = PanelContainer.new()
	plate.name = "StatBadge_%s" % stat_key
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", _create_flat_style(Color(UiThemeB.COLOR_SAND, 0.75), 7, Vector2(9.0, 5.0)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	plate.add_child(row)
	var name_label: Label = _create_kit_label("", 18, COLOR_MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	row.add_child(name_label)
	var delta_label: Label = _create_kit_label("", 18, COLOR_OK)
	row.add_child(delta_label)
	var value_label: Label = _create_kit_label("", 20, COLOR_TEXT)
	row.add_child(value_label)
	_register_popover_target("bag:stat:%s" % stat_key, plate, _build_stat_popover.bind(stat_key))
	_backpack_stat_badges[stat_key] = {"plate": plate, "name": name_label, "value": value_label, "delta": delta_label}
	return plate


## 파생 수치 한 칸: 이름 왼쪽, 숫자 오른쪽
func _create_backpack_derived_chip(key: String) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.add_theme_stylebox_override("panel", _create_flat_style(Color(UiThemeB.COLOR_SAND, 0.75), 7, Vector2(7.0, 5.0)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var name_label: Label = _create_kit_label("", 18, COLOR_MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	var label: Label = _create_kit_label("", 18, UiThemeB.COLOR_WOOD_DARK)
	for part: Label in [name_label, label]:
		row.add_child(part)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_register_popover_target("bag:derived:%s" % key, chip, _build_derived_popover.bind(key))
	_backpack_derived_chips[key] = {"chip": chip, "name": name_label, "label": label}
	return chip


## 스탯을 올리거나 내린 출처를 한 줄씩 적는다: "▼ 상태 이상 · 저체온증 -1"
func _format_stat_source_lines(stat_key: String) -> PackedStringArray:
	var kinds: Dictionary = {
		&"equipment": _tr("ui.stat_source.equipment", "장비"), &"relic": _tr("ui.stat_source.relic", "유물"),
		&"effect": _tr("ui.stat_source.effect", "효과"), &"condition": _tr("ui.stat_source.condition", "상태 이상"),
		&"sanity": _tr("ui.vital.stress.name", "정신력"),
	}
	var lines: PackedStringArray = PackedStringArray()
	var total: int = 0
	for source: Dictionary in _game_state.call("get_stat_modifier_sources", stat_key) as Array:
		var amount: int = int(source["amount"])
		var label: String = _get_item_display_name({"id": source["id"]}, false) if source["kind"] == &"equipment" else str(source["label"])
		lines.append("%s %s · %s %+d" % ["▲" if amount > 0 else "▼", kinds[source["kind"]], label, amount])
		total += amount
	var rest: int = int(_game_state.call("get_stat_modifier", stat_key)) - total
	if rest != 0:
		lines.append("%s %s %+d" % ["▲" if rest > 0 else "▼", _tr("ui.stat_source.cap", "보정 한도로 조정"), rest])
	return lines


func _build_stat_popover(stat_key: String) -> Dictionary:
	var detail: Dictionary = _game_state.call("get_stat_detail", stat_key) as Dictionary
	var modifier: int = int(detail["modifier"])
	var lines: PackedStringArray = _format_stat_source_lines(stat_key)
	lines.append(_tr("ui.stat_use.%s" % stat_key, ""))
	lines.append_array(_get_growth_lines(stat_key))
	return {
		"icon": _load_cached_item_texture("res://art/ui/icons/icon_%s.png" % ("buff_stat_up" if modifier > 0 else "debuff_stat_down")) if modifier != 0 else null,
		"title": "%s %d" % [_tr("ui.stat.%s" % stat_key, stat_key), int(detail["effective"])],
		"value": _tr("ui.stat_source.base", "기본 %d · 보정 %s", [int(detail["base"]), _format_signed(modifier)]),
		"width": 370.0,
		"desc": "\n".join(lines),
	}


## 공격력·방어·탐색 운·도주 확률이 어떤 값을 더해 나온 수치인지 풀어 쓴다. 식은 GameState.get_derived_combat_stats()와 같다.
func _build_derived_popover(key: String) -> Dictionary:
	var stats: Dictionary = _game_state.call("get_derived_combat_stats") as Dictionary
	var relics: Dictionary = _game_state.call("get_relic_bonuses") as Dictionary
	var lines: PackedStringArray = PackedStringArray()
	var add_line: Callable = func(text: String, amount: int, unit: String = "") -> void:
		if amount != 0:
			lines.append("%s %+d%s" % [text, amount, unit])
	var add_stat: Callable = func(stat_key: String, amount: int, unit: String = "") -> void:
		var source_lines: PackedStringArray = _format_stat_source_lines(stat_key)
		var stat_name: String = _tr("ui.stat.%s" % stat_key, stat_key)
		if amount != 0 or not source_lines.is_empty():
			lines.append("%s %+d%s" % [stat_name if unit.is_empty() else "%s %d ·" % [stat_name, int(_game_state.call("get_effective_stat", stat_key))], amount, unit])
		for source_line: String in source_lines:
			lines.append("   " + source_line)
	var add_gear: Callable = func(field: String) -> void:
		var equipped: Dictionary = _game_state.call("get_equipped_items") as Dictionary
		for slot: Array in [["weapon", "weapon_bonus", _tr("ui.slot.weapon", "무기")], ["armor", "defense_bonus", _tr("ui.slot.armor", "방어구")], ["accessory", "", _tr("ui.slot.accessory", "도구")]]:
			var item: Dictionary = equipped.get(slot[0], {}) as Dictionary
			if item.is_empty() or (slot[0] != "accessory" and slot[1] != field):
				continue
			add_line.call("%s · %s" % [slot[2], _get_item_display_name(item, false)], int(_game_state.call("get_tool_bonus", item, field)) if slot[0] == "accessory" else int(_game_state.call("get_gear_bonus", item, field)))
	var relic_name: String = _tr("ui.stat_source.relic", "유물")
	var base_name: String = _tr("ui.derived.base", "기본")
	var title: String = ""
	var note: String = ""
	match key:
		"attack":
			title = "%s %d-%d" % [_tr("ui.derived.attack", "공격력"), int(stats["attack_min"]), int(stats["attack_max"])]
			add_line.call(base_name, 1)
			add_stat.call("strength", int(_game_state.call("get_effective_stat", "strength")))
			add_gear.call("weapon_bonus")
			add_line.call(relic_name, int(relics["attack_bonus"]))
			lines.append(_tr("ui.derived.attack_die", "합계 %d + 주사위 1~6 = %d~%d", [int(stats["attack_min"]) - 1, int(stats["attack_min"]), int(stats["attack_max"])]))
			if (_game_state.call("get_equipped_item", "weapon") as Dictionary).is_empty():
				lines.append(_tr("ui.derived.attack_bag_weapon", "가방에 든 무기 +%d (전투에서만)", [_get_held_weapon_bonus()]) if _get_held_weapon_bonus() > 0 else _tr("ui.derived.attack_unarmed", "맨손입니다. 무기를 장착하면 오릅니다."))
			note = _tr("ui.derived.attack_note", "모두 더한 값에서 적의 방어를 뺀 만큼 피해를 줍니다.")
		"defense":
			title = "%s %d" % [_tr("ui.derived.defense", "방어"), int(stats["defense_cover"])]
			add_line.call(base_name, 1)
			add_gear.call("defense_bonus")
			add_line.call(relic_name, int(relics["defense_bonus"]))
			add_line.call(_tr("ui.derived.shelter", "거점 확보"), int(_game_state.call("get_shelter_defense")))
			note = _tr("ui.derived.defense_note", "적에게 받는 피해를 이만큼 줄입니다.")
		"luck":
			title = "%s %+d%%" % [_tr("ui.derived.luck", "탐색 운"), int(stats["scavenge_luck_pct"])]
			add_stat.call("investigation", (int(_game_state.call("get_effective_stat", "investigation")) - 2) * 5, "%")
			add_stat.call("finesse", (int(_game_state.call("get_effective_stat", "finesse")) - 2) * 3, "%")
			add_line.call(relic_name, int(relics["scavenge_bonus_pct"]), "%")
			for effect: Dictionary in _game_state.call("get_active_effects") as Array:
				add_line.call(str(effect.get("label", "")), int(GameStateScript.EFFECT_SCAVENGE_BONUS_PCT.get(str(effect.get("id", "")), 0)), "%")
			note = _tr("ui.derived.luck_note", "채집할 때 좋은 물건이 나올 확률에 더해집니다.")
		"flee":
			title = "%s %d%%" % [_tr("ui.derived.flee", "도주 확률"), int(stats["speed_flee_pct"])]
			add_line.call(base_name, 50, "%")
			add_stat.call("agility", int(_game_state.call("get_effective_stat", "agility")) * 6, "%")
			var gear_flee: int = int(_game_state.call("get_equipment_effect", "flee_bonus_pct"))
			add_line.call(_tr("ui.dev.tab_gear", "장비"), gear_flee, "%")
			add_line.call(relic_name, int(stats["flee_bonus_pct"]) - gear_flee, "%")
			note = _tr("ui.derived.flee_note", "실제 도주는 적의 민첩에 따라 달라집니다.")
	return {"icon": null, "title": title, "value": "\n".join(lines), "desc": note}


func _ensure_backpack_modal() -> void:
	if _backpack_popup_panel != null or not _ui_built or _root_control == null:
		return

	_load_backpack_recipe_ids()

	_backpack_modal_layer = CenterContainer.new()
	_backpack_modal_layer.name = "BackpackModalLayer"
	_backpack_modal_layer.anchor_left = 0.0
	_backpack_modal_layer.anchor_top = 0.0
	_backpack_modal_layer.anchor_right = 1.0
	_backpack_modal_layer.anchor_bottom = 1.0
	# 상단 5대 수치 리본 바 아래에 배치해 시안 B처럼 상단 리본이 그대로 보이도록 한다
	_backpack_modal_layer.offset_top = 64.0
	_backpack_modal_layer.offset_bottom = -8.0
	_backpack_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_backpack_modal_layer.visible = false
	_root_control.add_child(_backpack_modal_layer)
	var scrim: ColorRect = _create_dialog_backdrop()
	scrim.color = COLOR_KIT_SCRIM
	_backpack_modal_layer.add_child(scrim)

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)

	_backpack_popup_panel = PanelContainer.new()
	_backpack_popup_panel.name = "BackpackPopupPanel"
	_backpack_popup_panel.custom_minimum_size = Vector2(maxf(960.0, float(m.get("backpack_width", BACKPACK_POPUP_WIDTH))), 0.0)
	_backpack_popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_backpack_popup_panel.add_theme_stylebox_override("panel", _create_navy_frame_style(Vector4(13.0, 9.0, 13.0, 13.0)))
	_backpack_modal_layer.add_child(_backpack_popup_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_backpack_popup_panel.add_child(vbox)

	var title_plate: Dictionary = _create_kit_title_plate(&"bag", 17)
	_backpack_title_label = title_plate["label"] as Label
	_backpack_title_label.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	(title_plate["root"] as Control).add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiGlyph.BRASS_LIGHT.darkened(0.08), Color(0.45, 0.33, 0.14), 2, 6, 26.0, 3.0))
	((title_plate["root"] as Control).find_children("*", "UiGlyph", true, false)[0] as UiGlyph).ink = UiThemeB.COLOR_INK
	vbox.add_child(title_plate["root"] as Control)
	_backpack_title_label.set_meta("plate", title_plate["root"])

	# 폴더 탭: 가로 화면은 왼쪽 세로 줄, 세로 화면은 위쪽 가로 줄 (i18n 키 헬퍼 경유 유지)
	_backpack_body = BoxContainer.new()
	_backpack_body.add_theme_constant_override("separation", 8)
	vbox.add_child(_backpack_body)
	var tab_row: BoxContainer = BoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	_backpack_body.add_child(tab_row)
	_backpack_rail = tab_row

	_backpack_tab_use_button = _create_button(_tr("ui.backpack.tab.use", "사용"), _on_backpack_tab_use_pressed)
	_backpack_tab_craft_button = _create_button(_tr("ui.backpack.tab.craft", "조합"), _on_backpack_tab_craft_pressed)
	_backpack_tab_dismantle_button = _create_button(_tr("ui.backpack.tab.dismantle", "분해"), _on_backpack_tab_dismantle_pressed)
	_backpack_tab_reliquary_button = _create_button("", func(): set_backpack_tab(BACKPACK_TAB_RELIQUARY))
	_backpack_tab_reliquary_button.name = "BackpackTabReliquaryButton"
	tab_row.add_child(_backpack_tab_use_button)
	tab_row.add_child(_backpack_tab_craft_button)
	tab_row.add_child(_backpack_tab_dismantle_button)
	tab_row.add_child(_backpack_tab_reliquary_button)
	for tab_button: Button in [_backpack_tab_use_button, _backpack_tab_craft_button, _backpack_tab_dismantle_button, _backpack_tab_reliquary_button]:
		tab_button.custom_minimum_size.x = 1.0

	# 시안 B 좌우 2페이지 펼침 구조: 좌측 스탯+파생 수치+장비 3칸 | 우측 배낭 슬롯 그리드 + 선택 아이템 상세 카드
	var two_col_hbox: BoxContainer = BoxContainer.new()
	_backpack_two_col = two_col_hbox
	two_col_hbox.name = "BackpackTwoColBody"
	two_col_hbox.add_theme_constant_override("separation", 8)
	two_col_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_body.add_child(two_col_hbox)

	# ==================== 좌측 페이지: 상태창 / 스탯창 / 장비창 ====================
	var status_equip_card: PanelContainer = PanelContainer.new()
	status_equip_card.name = "BackpackStatsEquipPanel"
	status_equip_card.custom_minimum_size = Vector2(BACKPACK_LEFT_WIDTH, 0.0)
	status_equip_card.add_theme_stylebox_override("panel", _create_kit_page_style(10.0, 8.0))
	two_col_hbox.add_child(status_equip_card)

	var se_vbox: VBoxContainer = VBoxContainer.new()
	se_vbox.name = "BackpackLeftSections"
	se_vbox.add_theme_constant_override("separation", 6)
	status_equip_card.add_child(se_vbox)

	# 스탯창: 6대 스탯과 파생 수치를 2열로 (생명 수치는 위쪽 띠가 보여 준다)
	var stats_section: VBoxContainer = VBoxContainer.new()
	stats_section.name = "BackpackStatsSection"
	stats_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_section.size_flags_stretch_ratio = 3.0
	stats_section.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_section.add_theme_constant_override("separation", 8)
	se_vbox.add_child(stats_section)
	var stat_grid: GridContainer = GridContainer.new()
	stat_grid.name = "BackpackStatGrid"
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 6)
	stat_grid.add_theme_constant_override("v_separation", 6)
	stats_section.add_child(stat_grid)
	_backpack_stat_badges.clear()
	for stat_spec: Dictionary in STAT_DISPLAY_ORDER:
		stat_grid.add_child(_create_backpack_stat_badge(str(stat_spec["key"])))
	stats_section.add_child(_create_hairline())
	var derived_row: GridContainer = GridContainer.new()
	derived_row.columns = 2
	derived_row.add_theme_constant_override("h_separation", 6)
	derived_row.add_theme_constant_override("v_separation", 6)
	stats_section.add_child(derived_row)
	_backpack_derived_chips.clear()
	for chip_key: String in ["attack", "defense", "luck", "flee"]:
		derived_row.add_child(_create_backpack_derived_chip(chip_key))
	se_vbox.add_child(_create_hairline())

	# 하단 장비 3줄 (Main Hand / Clothing / Accessory)
	var equip_row: BoxContainer = BoxContainer.new()
	equip_row.vertical = true
	equip_row.name = "BackpackEquipmentSlotsRow"
	equip_row.add_theme_constant_override("separation", 6)
	equip_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	equip_row.size_flags_stretch_ratio = 2.4
	se_vbox.add_child(equip_row)

	_backpack_equip_slot_buttons.clear()
	var slot_specs: Array[Dictionary] = [
		{"key": "weapon", "label": "무기\nMain Hand"},
		{"key": "armor", "label": "방어구\nClothing"},
		{"key": "accessory", "label": "도구\nAccessory"},
	]
	for spec: Dictionary in slot_specs:
		var sk: String = str(spec["key"])
		var sl: String = str(spec["label"])
		var eq_btn: Button = _create_button(sl, _on_backpack_equip_slot_pressed.bind(sk))
		eq_btn.name = "EquipSlot_%s" % sk
		eq_btn.disabled = true
		eq_btn.custom_minimum_size = Vector2(1.0, 56.0)
		eq_btn.clip_text = true
		eq_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		eq_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		UiThemeB.apply_button_theme(eq_btn, &"secondary")
		equip_row.add_child(eq_btn)
		_backpack_equip_slot_buttons[sk] = eq_btn

	# ==================== 우측 페이지: BACKPACK SLOTS + SELECTED ITEM DETAIL ====================
	var right_page_card: PanelContainer = PanelContainer.new()
	right_page_card.name = "BackpackRightPagePanel"
	right_page_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_page_card.size_flags_stretch_ratio = 1.28
	right_page_card.add_theme_stylebox_override("panel", _create_kit_page_style(10.0, 8.0))
	two_col_hbox.add_child(right_page_card)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.name = "BackpackRightColumn"
	right_col.add_theme_constant_override("separation", 5)
	right_page_card.add_child(right_col)

	# 상단: 카테고리 필터 + 카드 수 + 이동 가능 여부. 폭이 모자라면 두 줄로 접힌다.
	var top_flow: HFlowContainer = HFlowContainer.new()
	top_flow.add_theme_constant_override("h_separation", 14)
	top_flow.add_theme_constant_override("v_separation", 4)
	right_col.add_child(top_flow)
	_backpack_filter_row = HBoxContainer.new()
	_backpack_filter_row.add_theme_constant_override("separation", 5)
	top_flow.add_child(_backpack_filter_row)
	_backpack_filter_buttons.clear()
	for f_spec: Dictionary in BACKPACK_CATEGORY_FILTERS:
		var cat_id: StringName = StringName(f_spec.get("id", BACKPACK_FILTER_ALL))
		var cat_lbl: String = str(f_spec.get("label", String(cat_id)))
		var f_btn: Button = _create_button(cat_lbl, _on_backpack_filter_pressed.bind(cat_id))
		_backpack_filter_row.add_child(f_btn)
		_backpack_filter_buttons[cat_id] = f_btn

	var weight_row: HBoxContainer = HBoxContainer.new()
	weight_row.add_theme_constant_override("separation", 8)
	weight_row.custom_minimum_size.y = 40.0
	top_flow.add_child(weight_row)
	_backpack_weight_label = _create_kit_label("", 18, UiThemeB.COLOR_WOOD_DARK)
	weight_row.add_child(_backpack_weight_label)
	_backpack_warning_box = PanelContainer.new()
	_backpack_warning_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_backpack_warning_box.add_theme_stylebox_override("panel", _create_banner_style(COLOR_OK))
	weight_row.add_child(_backpack_warning_box)
	_backpack_warning_label = _create_kit_label("이동 가능", 18, COLOR_OK)
	_backpack_warning_box.add_child(_backpack_warning_label)

	# 조합 탭 레시피 선택 행
	_backpack_recipe_row = HBoxContainer.new()
	_backpack_recipe_row.add_theme_constant_override("separation", 6)
	_backpack_recipe_row.visible = false
	right_col.add_child(_backpack_recipe_row)

	var recipe_lbl: Label = Label.new()
	recipe_lbl.text = _tr("ui.backpack.recipe", "레시피:")
	recipe_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	recipe_lbl.add_theme_color_override("font_color", COLOR_MUTED)
	_backpack_recipe_row.add_child(recipe_lbl)

	_backpack_recipe_selector = OptionButton.new()
	_backpack_recipe_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	for rid: StringName in _backpack_recipe_ids:
		var r_label: String = String(rid)
		if foraging_script != null and foraging_script.has_method("get_craft_recipe"):
			var r_dict: Dictionary = foraging_script.get_craft_recipe(rid) as Dictionary
			r_label = str(r_dict.get("label", String(rid)))
		_backpack_recipe_selector.add_item(r_label)
	_backpack_recipe_selector.item_selected.connect(_on_backpack_recipe_selected)
	_backpack_recipe_row.add_child(_backpack_recipe_selector)

	# 우측 페이지 내부 2분할: 좌측 아이템 슬롯 그리드 | 우측 선택 아이템 상세 카드 (시안 B 핵심 레이아웃!)
	var right_split: HBoxContainer = HBoxContainer.new()
	right_split.name = "BackpackGridDetailSplit"
	right_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_split.add_theme_constant_override("separation", 8)
	right_col.add_child(right_split)

	var grid_holder: VBoxContainer = VBoxContainer.new()
	grid_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_holder.size_flags_stretch_ratio = 1.48
	grid_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_split.add_child(grid_holder)

	_backpack_scroll = _create_scroll()
	_backpack_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backpack_scroll.custom_minimum_size = Vector2(0.0, 200.0)
	_backpack_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_backpack_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	grid_holder.add_child(_backpack_scroll)

	_backpack_grid = GridContainer.new()
	_backpack_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_grid.add_theme_constant_override("h_separation", 7)
	_backpack_grid.add_theme_constant_override("v_separation", 7)
	_backpack_scroll.add_child(_backpack_grid)

	# 조합 탭: 고른 레시피의 재료 카드 줄
	_backpack_materials_box = VBoxContainer.new()
	_backpack_materials_box.name = "BackpackMaterials"
	_backpack_materials_box.visible = false
	_backpack_materials_box.add_theme_constant_override("separation", 3)
	grid_holder.add_child(_backpack_materials_box)
	_backpack_materials_label = Label.new()
	_backpack_materials_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	_backpack_materials_box.add_child(_backpack_materials_label)
	_backpack_materials_flow = HFlowContainer.new()
	_backpack_materials_flow.add_theme_constant_override("h_separation", 6)
	_backpack_materials_box.add_child(_backpack_materials_flow)

	# 시안 B RELIQUARY(유물함) 패널
	_backpack_reliquary_box = PanelContainer.new()
	_backpack_reliquary_box.name = "BackpackReliquaryPanel"
	_backpack_reliquary_box.visible = false
	_backpack_reliquary_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backpack_reliquary_box.custom_minimum_size = Vector2(0.0, 330.0)
	_backpack_reliquary_box.add_theme_stylebox_override("panel", UiThemeB.create_inset_style())
	grid_holder.add_child(_backpack_reliquary_box)

	_backpack_reliquary_list_vbox = VBoxContainer.new()
	_backpack_reliquary_list_vbox.add_theme_constant_override("separation", 6)
	_backpack_reliquary_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var relic_scroll: ScrollContainer = _create_scroll()
	relic_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_backpack_reliquary_box.add_child(relic_scroll)
	relic_scroll.add_child(_backpack_reliquary_list_vbox)

	# 우측 끝: 네이비 틀 상세 카드 (이름 + 설명 + 큰 실행 버튼 + 작은 버리기) 와 돌아가기 버튼
	var detail_col: VBoxContainer = VBoxContainer.new()
	detail_col.name = "BackpackDetailColumn"
	detail_col.add_theme_constant_override("separation", 6)
	right_split.add_child(detail_col)
	_backpack_preview_box = PanelContainer.new()
	_backpack_preview_box.name = "BackpackItemDetailCard"
	_backpack_preview_box.custom_minimum_size = Vector2(220.0, 0.0)
	_backpack_preview_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backpack_preview_box.add_theme_stylebox_override("panel", _create_navy_frame_style(Vector4(10.0, 10.0, 10.0, 10.0)))
	detail_col.add_child(_backpack_preview_box)
	var detail_page: PanelContainer = PanelContainer.new()
	detail_page.add_theme_stylebox_override("panel", _create_kit_page_style(8.0, 8.0))
	_backpack_preview_box.add_child(detail_page)

	var detail_vbox: VBoxContainer = VBoxContainer.new()
	detail_vbox.add_theme_constant_override("separation", 5)
	detail_page.add_child(detail_vbox)

	_backpack_detail_name_label = Label.new()
	_backpack_detail_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_detail_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_detail_name_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_backpack_detail_name_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	var name_plate: PanelContainer = PanelContainer.new()
	name_plate.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, COLOR_BRASS, 1, 4, 6.0, 2.0))
	detail_vbox.add_child(name_plate)
	name_plate.add_child(_backpack_detail_name_label)

	_backpack_detail_cat_label = Label.new()
	_backpack_detail_cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_detail_cat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_detail_cat_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_backpack_detail_cat_label.add_theme_color_override("font_color", COLOR_MUTED)

	_backpack_detail_effect_label = _create_kit_label("", 21, COLOR_OK)
	_backpack_detail_effect_label.name = "BackpackDetailEffect"
	_backpack_detail_effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_detail_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_detail_effect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_backpack_preview_title_label = Label.new()
	_backpack_preview_title_label.visible = false
	detail_vbox.add_child(_backpack_preview_title_label)

	var preview_scroll: ScrollContainer = _create_scroll()
	preview_scroll.name = "BackpackPreviewScroll"
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preview_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_scroll.custom_minimum_size = Vector2(0.0, 36.0)
	detail_vbox.add_child(preview_scroll)

	_backpack_preview_body_label = Label.new()
	_backpack_preview_body_label.text = _tr("ui.backpack.preview.empty", "대상 카드 또는 레시피를 선택하세요.")
	_backpack_preview_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_preview_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_preview_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_preview_body_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_backpack_preview_body_label.add_theme_color_override("font_color", COLOR_TEXT)
	var preview_col: VBoxContainer = VBoxContainer.new()
	preview_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.add_child(preview_col)
	preview_col.add_child(_backpack_detail_effect_label)
	preview_col.add_child(_backpack_detail_cat_label)
	preview_col.add_child(_backpack_preview_body_label)

	# 전투/캠프 AP 안내 박스 (시안처럼 우측 상세 카드 하단에 배치)
	var ap_guide_box: PanelContainer = PanelContainer.new()
	ap_guide_box.name = "BackpackApGuideBanner"
	ap_guide_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 6, 6.0, 4.0))
	detail_vbox.add_child(ap_guide_box)

	_backpack_ap_guide_label = Label.new()
	_backpack_ap_guide_label.text = "전투: 돌입 AP 1 · 행동 AP 0\n캠프: 조합·분해 AP 0"
	_backpack_ap_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_backpack_ap_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_ap_guide_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_backpack_ap_guide_label.add_theme_color_override("font_color", UiThemeB.COLOR_GOLD_DARK)
	ap_guide_box.add_child(_backpack_ap_guide_label)

	_backpack_action_button = _create_button("", _on_backpack_action_pressed)
	_apply_kit_button(_backpack_action_button, true, 58.0, 21)
	detail_vbox.add_child(_backpack_action_button)

	# 보조 액션(비우기) + 버리기 버튼은 가로 1줄에 함께 배치해 생수병 선택 시에도 창 높이가 늘어나지 않도록 고정한다
	var secondary_action_row: HBoxContainer = HBoxContainer.new()
	secondary_action_row.name = "BackpackSecondaryActionRow"
	secondary_action_row.add_theme_constant_override("separation", 6)
	detail_vbox.add_child(secondary_action_row)

	_backpack_empty_button = _create_button("비우기", _on_backpack_empty_pressed)
	_backpack_empty_button.name = "BackpackEmptyButton"
	_backpack_empty_button.visible = false
	_apply_kit_button(_backpack_empty_button, false, 44.0, 18)
	_backpack_discard_button = _create_button("", _on_backpack_discard_pressed)
	_backpack_discard_button.name = "BackpackDiscardButton"
	_backpack_discard_button.visible = false
	_backpack_discard_button.set_meta("kit_size", Vector2(44.0, 18.0))
	UiThemeB.apply_button_theme(_backpack_discard_button, &"danger")
	secondary_action_row.add_child(_backpack_empty_button)
	secondary_action_row.add_child(_backpack_discard_button)
	for small_button: Button in [_backpack_empty_button, _backpack_discard_button]:
		small_button.custom_minimum_size.x = 1.0

	_backpack_close_button = _create_button("", _on_backpack_close_pressed)
	_apply_kit_button(_backpack_close_button, false, 44.0, 18, &"back")
	detail_col.add_child(_backpack_close_button)
	_add_round_close_button(_backpack_popup_panel, _on_backpack_close_pressed)
	# 지도에서 누른 자리를 그대로 다시 누르면 닫히도록 독의 가방 버튼과 같은 곳에 둔다
	var bag_holder: Control = Control.new()
	bag_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_popup_panel.add_child(bag_holder)
	_bag_close_button = _create_button("", _on_backpack_close_pressed)
	_bag_close_button.name = "BagCloseButton"
	_responsive_buttons.erase(_bag_close_button)
	_bag_close_labels = _add_bag_content(_bag_close_button)
	bag_holder.add_child(_bag_close_button)
	_backpack_popup_panel.item_rect_changed.connect(_place_bag_close_button, CONNECT_DEFERRED)
	_backpack_modal_layer.sort_children.connect(func() -> void: # 화면이 높아 위가 남아도 독이 있던 아래쪽에 붙인다
		if not _is_compact_layout():
			_backpack_popup_panel.position.y = _backpack_modal_layer.size.y - _backpack_popup_panel.size.y
	)
	apply_responsive_layout()


func _place_bag_close_button() -> void:
	if _bag_close_button == null or not _backpack_modal_layer.visible:
		return
	_bag_close_button.size = _backpack_button.size
	_bag_close_button.global_position = _backpack_button.global_position
	if not _is_compact_layout(): # 왼쪽 탭 줄의 맨 아래 칸처럼 가운데를 맞춘다
		_bag_close_button.global_position.x = _backpack_rail.get_global_rect().get_center().x - _bag_close_button.size.x * 0.5


## 가방·조합·분해가 함께 쓰는 카드 1장: 테두리 + 원본 그림 + 이름 + 보조 문구 + 수량 배지 + 선택 체크.
## spec: name, card, width, title, sub, badge, selected, dimmed, warn, ap (쓰는 데 드는 행동력. 0이면 표시하지 않는다)
func _create_item_card(spec: Dictionary) -> Control:
	var width: float = float(spec.get("width", _backpack_card_width))
	var is_selected: bool = bool(spec.get("selected", false))
	var card: Dictionary = spec.get("card", {}) as Dictionary
	var root: Control = Control.new()
	root.name = str(spec.get("name", "ItemCard"))
	root.custom_minimum_size = Vector2(width, roundf(width * ITEM_CARD_ASPECT))
	root.clip_contents = true
	if bool(spec.get("dimmed", false)):
		root.modulate = Color(1.0, 1.0, 1.0, 0.55)

	var frame_tex: Texture2D = _get_texture_region(CARD_FRAME_GOLD if is_selected else CARD_FRAME_STANDARD)
	if frame_tex != null:
		var frame: TextureRect = _create_card_texture_rect("CardFrame", frame_tex, TextureRect.STRETCH_SCALE)
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(frame)
	else:
		var fallback_frame: Panel = Panel.new()
		fallback_frame.name = "CardFrame"
		fallback_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_GOLD_DARK if is_selected else UiThemeB.COLOR_WOOD_FRAME, 3 if is_selected else 1, 8, 4.0, 4.0))
		root.add_child(fallback_frame)

	var icon_tex: Texture2D = _get_item_art_texture(card)
	if icon_tex != null:
		var icon: TextureRect = _create_card_texture_rect("ItemIcon", icon_tex, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		_anchor_card_part(icon, Rect2(0.13, 0.09, 0.74, 0.48))
		root.add_child(icon)
	else:
		var category: StringName = ForagingSystem.get_item_category(card)
		root.add_child(_create_card_label("ItemIconPlaceholder", "[%s]" % _get_category_display_label(category), width * 0.13, _get_category_fallback_color(category), Rect2(0.1, 0.12, 0.8, 0.43)))

	# 이름은 두 줄까지. 보조 문구가 있으면 이름을 한 줄로 줄이고 아래에 둔다.
	var sub: String = str(spec.get("sub", ""))
	var text_color: Color = COLOR_WARN if bool(spec.get("warn", false)) else UiThemeB.COLOR_WOOD_DARK
	var name_label: Label = _create_card_label("CardNameLabel", str(spec.get("title", _get_item_display_name(card, true))), 18.0, text_color, Rect2(0.06, 0.59, 0.88, 0.35 if sub.is_empty() else 0.18))
	if sub.is_empty():
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.max_lines_visible = 2
		name_label.add_theme_constant_override("line_spacing", -4)
	root.add_child(name_label)
	if not sub.is_empty():
		root.add_child(_create_card_label("CardDescLabel", sub, 18.0, COLOR_WARN if bool(spec.get("warn", false)) else COLOR_MUTED, Rect2(0.06, 0.77, 0.88, 0.18)))
	var badge_text: String = str(spec.get("badge", ""))
	if not badge_text.is_empty():
		root.add_child(_create_card_badge("StackBadge", "StackCountLabel", badge_text, width, false))
	var ap_cost: int = int(spec.get("ap", 0))
	if ap_cost > 0:
		var token: PanelContainer = _create_ap_token(ap_cost)
		token.position = Vector2(2.0, 2.0)
		root.add_child(token)
	if is_selected:
		var check: PanelContainer = _create_card_badge("SelectedCheck", "SelectedCheckLabel", "✓", width, true)
		if ap_cost > 0: # 행동력 토큰 아래로 비킨다
			check.offset_top = 27.0
			check.offset_bottom = 27.0
		root.add_child(check)
	return root


## 가방에서 이 카드를 쓰는 데 드는 행동력
func _get_card_use_ap(card: Dictionary) -> int:
	var id: String = str(card.get("id", ""))
	if id == TRAP_ITEM_ID:
		return 1
	if id == "campfire":
		return int(_get_campfire_plan()["ap_cost"])
	var recipe_id: StringName = USE_TAB_RECIPES.get(id, &"")
	return 0 if recipe_id.is_empty() or _resolve_backpack_foraging() == null else int((_resolve_backpack_foraging().call("preview_craft_deterministic", recipe_id, _game_state) as Dictionary).get("ap_cost", 0))


## 가방 카드에 쓰는 아이템 원본 그림 (카드 틀 없음)
func _get_item_art_texture(card: Dictionary) -> Texture2D:
	var icon_path: String = ForagingSystem.get_item_original_icon_path(card)
	return _get_texture_region([icon_path, ITEM_ART_REGION]) if icon_path.begins_with("res://art/items/") or icon_path.begins_with("res://art/miniatures/") else _load_cached_item_texture(icon_path)


func _create_card_texture_rect(node_name: String, tex: Texture2D, stretch: TextureRect.StretchMode) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = stretch
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _create_card_label(node_name: String, text: String, font_size: float, color: Color, area: Rect2) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(font_size)))
	label.add_theme_color_override("font_color", color)
	_anchor_card_part(label, area)
	return label


func _create_card_badge(node_name: String, label_name: String, text: String, card_width: float, on_left: bool) -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.name = node_name
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_left = 0.03 if on_left else 0.97
	badge.anchor_right = badge.anchor_left
	badge.anchor_top = 0.02
	badge.grow_horizontal = Control.GROW_DIRECTION_END if on_left else Control.GROW_DIRECTION_BEGIN
	badge.add_theme_stylebox_override("panel", UiThemeB.create_pill_style(UiThemeB.COLOR_GOLD if on_left else UiThemeB.COLOR_CREAM, UiThemeB.COLOR_WOOD_FRAME, 5.0, 0.0))
	var label: Label = Label.new()
	label.name = label_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(card_width * 0.13)))
	label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	badge.add_child(label)
	return badge


func _anchor_card_part(part: Control, area: Rect2) -> void:
	part.anchor_left = area.position.x
	part.anchor_top = area.position.y
	part.anchor_right = area.end.x
	part.anchor_bottom = area.end.y


## [경로, 비율 영역]의 부분 텍스처. 가져오기 크기가 바뀌어도 맞도록 비율로 자른다.
func _get_texture_region(spec: Array) -> Texture2D:
	var path: String = str(spec[0])
	if _card_region_cache.has(path):
		return _card_region_cache[path] as Texture2D
	var source: Texture2D = _load_cached_item_texture(path)
	var atlas: AtlasTexture = null
	if source != null:
		var region: Rect2 = spec[1]
		atlas = AtlasTexture.new()
		atlas.atlas = source
		atlas.region = Rect2(region.position * source.get_size(), region.size * source.get_size())
	_card_region_cache[path] = atlas
	return atlas


## 가로 화면은 [캐릭터 | 카드 | 상세] 한 줄, 세로 화면은 캐릭터를 위로 올리고 카드를 크게 보인다.
func _layout_backpack() -> void:
	if _backpack_two_col == null or not is_instance_valid(_backpack_two_col):
		return
	var is_compact: bool = _is_compact_layout()
	var k: float = _get_ribbon_width_scale() if is_compact else 1.0
	var vp_size: Vector2 = _last_responsive_metrics.get("viewport_size", REFERENCE_VIEWPORT_SIZE)
	_backpack_two_col.vertical = is_compact
	_backpack_modal_layer.offset_top = (float(_last_responsive_metrics.get("margin", PANEL_MARGIN)) + 72.0 * k + 8.0) if is_compact else _get_clean_side_panel_top()
	_backpack_body.vertical = is_compact
	_backpack_rail.vertical = not is_compact
	_backpack_rail.custom_minimum_size.x = 0.0 if is_compact else BACKPACK_RAIL_WIDTH
	(_backpack_title_label.get_meta("plate") as Control).visible = is_compact # 가로 화면은 왼쪽 탭이 제목을 대신한다
	var is_craft: bool = _backpack_active_tab == BACKPACK_TAB_CRAFT
	_backpack_grid.columns = BACKPACK_CARD_COLUMNS_COMPACT if is_compact else (BACKPACK_CARD_COLUMNS_WIDE if vp_size.x >= 1300.0 else BACKPACK_CARD_COLUMNS_WIDE - 1)
	# 가로 화면은 탭·왼쪽 쪽·상세 카드를 뺀 폭을 카드가 나눠 쓴다.
	var grid_w: float = _backpack_popup_panel.custom_minimum_size.x - BACKPACK_RAIL_WIDTH - BACKPACK_LEFT_WIDTH - BACKPACK_DETAIL_WIDTH - 26.0 - 16.0 - 20.0 - 8.0 - 14.0
	if not is_compact:
		_backpack_grid.columns = maxi(_backpack_grid.columns, floori(grid_w / 140.0))
	_backpack_card_width = roundf(134.0 * k) if is_compact else clampf(floorf(grid_w / _backpack_grid.columns) - 7.0, 116.0, 150.0)
	# 가로 화면은 본문 높이를 고정해 왼쪽과 오른쪽 카드 칸이 같은 높이로 맞는다.
	_backpack_two_col.custom_minimum_size.y = 0.0 if is_compact else clampf(vp_size.y - _backpack_modal_layer.offset_top - 38.0, 440.0, BACKPACK_BODY_MAX_HEIGHT)
	var area_h: float = maxf(300.0, vp_size.y * 0.40) if is_compact else 200.0
	var materials_h: float = roundf(BACKPACK_MATERIAL_WIDTH * ITEM_CARD_ASPECT) + 34.0
	_backpack_scroll.custom_minimum_size = Vector2(0.0, maxf(136.0, area_h - materials_h) if is_craft else area_h)
	_backpack_reliquary_box.custom_minimum_size = Vector2(0.0, area_h)
	_backpack_preview_box.custom_minimum_size.x = 330.0 * k if is_compact else BACKPACK_DETAIL_WIDTH
	var text_k: float = maxf(1.0, 1.6 * k) if is_compact else 1.0
	var buttons: Array = [_backpack_tab_use_button, _backpack_tab_craft_button, _backpack_tab_dismantle_button, _backpack_tab_reliquary_button, _backpack_action_button, _backpack_empty_button, _backpack_discard_button, _backpack_close_button]
	for button: Button in buttons + _backpack_filter_buttons.values():
		button.custom_minimum_size.y = 72.0 * k if is_compact else (button.get_meta("kit_size", Vector2(34.0, 13.0)) as Vector2).x
		if is_compact:
			button.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(20.0 * k)))
	for spec: Array in [[_backpack_detail_name_label, 23.0], [_backpack_detail_cat_label, 13.0], [_backpack_preview_body_label, 13.0], [_backpack_ap_guide_label, 11.0], [_backpack_materials_label, 12.0], [_backpack_weight_label, 14.0], [_backpack_detail_effect_label, 21.0]]:
		(spec[0] as Label).add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, roundi(float(spec[1]) * text_k)))


## 필터 이름이 길면(영어) 잘리지 않게 그만큼 넓힌다.
func _get_backpack_filter_width(button: Button) -> float:
	var text_w: float = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x + 30.0
	return maxf(text_w, 92.0 if float((_last_responsive_metrics.get("viewport_size", REFERENCE_VIEWPORT_SIZE) as Vector2).x) >= 1300.0 else 76.0)


func _refresh_backpack_modal() -> void:
	if _backpack_grid == null or not is_instance_valid(_backpack_grid):
		return

	_backpack_title_label.text = _tr("ui.backpack.window_title", "캐릭터 · 가방")
	_backpack_close_button.text = _tr("ui.backpack.close", "지도로 돌아가기")
	_bag_close_labels[0].text = _bag_count_label.text
	_bag_close_labels[1].text = _tr("ui.backpack.bag_close", "닫기")
	_bag_close_button.tooltip_text = _bag_close_labels[1].text
	_place_bag_close_button.call_deferred()
	_update_locale_buttons()
	var relic_count: int = (_game_state.call("get_relics") as Array).size() if (_game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_relics")) else 0
	for spec: Array in [
		[_backpack_tab_use_button, BACKPACK_TAB_USE, _tr("ui.backpack.tab.use", "사용"), &"tab_use"],
		[_backpack_tab_craft_button, BACKPACK_TAB_CRAFT, _tr("ui.backpack.tab.craft", "조합"), &"tab_craft"],
		[_backpack_tab_dismantle_button, BACKPACK_TAB_DISMANTLE, _tr("ui.backpack.tab.dismantle", "분해"), &"tab_dismantle"],
		[_backpack_tab_reliquary_button, BACKPACK_TAB_RELIQUARY, _tr("ui.backpack.tab.relic", "유물함 (%d)", [relic_count]), &"tab_relic"],
	]:
		(spec[0] as Button).text = spec[2]
		_apply_kit_button(spec[0], _backpack_active_tab == spec[1], 44.0 if _is_compact_layout() else 84.0, 18, spec[3])
		if not _is_compact_layout():
			_stack_kit_button(spec[0])
	var is_reliquary: bool = (_backpack_active_tab == BACKPACK_TAB_RELIQUARY)
	var is_craft_tab: bool = (_backpack_active_tab == BACKPACK_TAB_CRAFT)
	if _backpack_filter_row != null:
		_backpack_filter_row.visible = _backpack_active_tab == BACKPACK_TAB_USE
	if _backpack_recipe_row != null:
		# 시안 B에서는 레시피 칩 바가 드롭다운 역할을 대체하여 720p 세로 높이(CLOSE 버튼) 잘림을 방지한다.
		_backpack_recipe_row.visible = false
	if _backpack_materials_box != null:
		_backpack_materials_box.visible = is_craft_tab
	if _backpack_scroll != null:
		_backpack_scroll.visible = not is_reliquary
	if _backpack_reliquary_box != null:
		_backpack_reliquary_box.visible = is_reliquary
		if is_reliquary:
			_refresh_backpack_reliquary_panel()
			_game_state.call("mark_relics_seen")
			_pending_relics.clear() # 이미 본 유물은 창을 닫은 뒤 다시 알리지 않는다
	_refresh_relic_tab_glow()
	for cat_key: Variant in _backpack_filter_buttons.keys():
		var f_btn: Button = _backpack_filter_buttons[cat_key] as Button
		if f_btn != null and is_instance_valid(f_btn):
			f_btn.text = _get_category_display_label(StringName(cat_key))
			_apply_kit_button(f_btn, StringName(cat_key) == _backpack_category_filter, 44.0, 18)
			f_btn.custom_minimum_size.x = 0.0 if _is_compact_layout() else _get_backpack_filter_width(f_btn)

	var children: Array[Node] = _backpack_grid.get_children()
	for child: Node in children:
		_backpack_grid.remove_child(child)
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()

	var cards: Array = []
	var card_count: int = 0
	var card_limit: int = 40
	var can_move: bool = true
	if _game_state != null and is_instance_valid(_game_state):
		if _game_state.has_method("get_cards"):
			var raw_cards: Variant = _game_state.call("get_cards")
			if raw_cards is Array:
				cards = raw_cards as Array
		card_count = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else cards.size()
		card_limit = int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40
		can_move = bool(_game_state.call("can_move_with_inventory")) if _game_state.has_method("can_move_with_inventory") else (card_count <= card_limit)

	if _backpack_selected_card_index >= cards.size():
		_backpack_selected_card_index = -1

	var limit_color: Color = COLOR_OK if can_move else COLOR_WARN
	_backpack_warning_box.add_theme_stylebox_override("panel", _create_banner_style(limit_color))
	_backpack_warning_label.add_theme_color_override("font_color", limit_color)
	_backpack_warning_label.text = _tr("ui.backpack.can_move", "이동 가능") if can_move else _tr("ui.backpack.over_limit", "한도 초과 +%d장 · 이동 차단", [maxi(1, card_count - card_limit)])
	_backpack_popup_panel.self_modulate = Color.WHITE if can_move else Color(1.0, 0.62, 0.55)

	_refresh_backpack_stats_and_equipment()

	_layout_backpack()
	if _backpack_active_tab == BACKPACK_TAB_CRAFT:
		_fill_craft_cards()
	else:
		_fill_inventory_cards(cards.is_empty(), card_limit)
	_refresh_backpack_preview_and_action()


func _add_backpack_message(text: String) -> void:
	var label: Label = Label.new()
	label.name = "BackpackEmptyMessage"
	label.text = text
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, int(_last_responsive_metrics.get("min_font_size", MIN_FONT_SIZE))))
	label.add_theme_color_override("font_color", COLOR_MUTED)
	_backpack_grid.columns = 1
	_backpack_grid.add_child(label)


## 사용 탭은 보유 카드 전체, 분해 탭은 분해할 수 있는 카드만 (장착 중인 장비는 인벤토리에 없으므로 나오지 않는다)
func _fill_inventory_cards(is_inventory_empty: bool, card_limit: int) -> void:
	var is_dismantle: bool = _backpack_active_tab == BACKPACK_TAB_DISMANTLE
	var entries: Array[Dictionary] = get_stacked_backpack_cards(BACKPACK_FILTER_ALL if is_dismantle else &"")
	if is_dismantle:
		entries = entries.filter(func(entry: Dictionary) -> bool: return ForagingSystem.is_card_dismantlable(str(entry["id"])))
	if entries.is_empty():
		if is_dismantle:
			_backpack_selected_card_index = -1
			_add_backpack_message(_tr("ui.backpack.no_dismantle", "분해할 수 있는 아이템이 없습니다."))
		else:
			_add_backpack_message("보유 카드가 없습니다." if is_inventory_empty else "선택한 카테고리에 해당하는 카드가 없습니다.")
		return
	var is_selection_listed: bool = entries.any(func(entry: Dictionary) -> bool: return (entry["indices"] as Array).has(_backpack_selected_card_index))
	if _backpack_selected_card_index < 0 or (is_dismantle and not is_selection_listed):
		_backpack_selected_card_index = int(entries[0]["primary_index"])
	for entry: Dictionary in entries:
		var index: int = int(entry["primary_index"])
		var card: Dictionary = entry["card"] as Dictionary
		var tile: Control = _create_item_card({
			"name": "UnifiedCardSlot_%d" % index, "card": card, "badge": "x%d" % int(entry["count"]) if int(entry["count"]) > 1 else "",
			"selected": _selected_equip_slot.is_empty() and (entry["indices"] as Array).has(_backpack_selected_card_index), "warn": index >= card_limit, "ap": 0 if is_dismantle else _get_card_use_ap(card),
		})
		_connect_list_tap(tile, _on_backpack_tile_tapped.bind(index))
		_backpack_grid.add_child(tile)


## 만들 수 있는 결과물을 앞에 두고, 못 만드는 것은 흐리게 하되 고를 수는 있게 한다.
func _fill_craft_cards() -> void:
	var foraging: RefCounted = _resolve_backpack_foraging()
	if foraging == null:
		return
	var ready_ids: Array[StringName] = []
	var blocked_ids: Array[StringName] = []
	var previews: Dictionary = {}
	for recipe_id: StringName in _backpack_recipe_ids:
		previews[recipe_id] = foraging.call("preview_craft_deterministic", recipe_id, _game_state)
		(ready_ids if bool(previews[recipe_id]["can_craft"]) else blocked_ids).append(recipe_id)
	for recipe_id: StringName in ready_ids + blocked_ids:
		var preview: Dictionary = previews[recipe_id]
		var can_craft: bool = bool(preview["can_craft"])
		var tile: Control = _create_item_card({
			"name": "RecipeCard_%s" % recipe_id, "card": preview["output_card"], "title": str(preview["label"]),
			"selected": recipe_id == _backpack_selected_recipe_id, "dimmed": not can_craft, "ap": int(preview.get("ap_cost", 0)),
		})
		_connect_list_tap(tile, func(_is_double: bool) -> void: select_backpack_recipe(recipe_id))
		_backpack_grid.add_child(tile)
	_refresh_backpack_materials()


func _clear_container_children(container: Node) -> void:
	if container == null or not is_instance_valid(container):
		return
	var kids: Array[Node] = container.get_children()
	for child: Node in kids:
		container.remove_child(child)
		if is_inside_tree():
			child.queue_free()
		else:
			child.free()


func _get_category_card_fallback_color(category: StringName) -> Color:
	match category:
		&"enemy":
			return COLOR_WARN
		&"condition":
			return COLOR_CAUTION
		&"poi":
			return COLOR_OK
		_:
			return COLOR_MUTED


func _get_category_card_badge_label(category: StringName) -> String:
	match category:
		&"enemy":
			return "위협"
		&"condition":
			return "상태"
		&"poi":
			return "시설"
		_:
			return "카드"


func _build_category_card_widget(
	category: StringName,
	entry_id: String,
	min_size: Vector2,
	fallback_title: String = "",
	fallback_desc: String = ""
) -> PanelContainer:
	var def: Dictionary = get_category_card_definition(category, entry_id)
	var card_path: String = str(def.get("card_path", "")).strip_edges()
	var card_tex: Texture2D = _load_cached_item_texture(card_path) if not card_path.is_empty() else null

	var name_key: String = str(def.get("name_key", "")).strip_edges()
	var desc_key: String = str(def.get("desc_key", "")).strip_edges()
	var default_title: String = str(def.get("korean_name", "")).strip_edges()
	if default_title.is_empty():
		default_title = fallback_title.strip_edges() if not fallback_title.strip_edges().is_empty() else entry_id
	var default_desc: String = str(def.get("description", "")).strip_edges()
	if default_desc.is_empty():
		default_desc = fallback_desc.strip_edges()

	var display_title: String = _translate_item_key(name_key, default_title)
	var display_desc: String = _translate_item_key(desc_key, default_desc)

	var font_sz: int = maxi(MIN_FONT_SIZE - 1, int(_last_responsive_metrics.get("min_font_size", MIN_FONT_SIZE)) - 1)
	if min_size.x < 115.0:
		font_sz = maxi(9, font_sz - 2)

	var slot_panel: PanelContainer = PanelContainer.new()
	slot_panel.name = "CategoryCardSlot_%s_%s" % [String(category), entry_id]
	slot_panel.custom_minimum_size = min_size
	slot_panel.clip_contents = true
	slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_sb: StyleBoxFlat = StyleBoxFlat.new()
	if card_tex != null:
		frame_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		frame_sb.set_border_width_all(0)
		frame_sb.content_margin_left = 0
		frame_sb.content_margin_right = 0
		frame_sb.content_margin_top = 0
		frame_sb.content_margin_bottom = 0
	else:
		var accent: Color = _get_category_card_fallback_color(category)
		frame_sb.bg_color = Color(0.11, 0.13, 0.16, 0.95)
		frame_sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
		frame_sb.set_border_width_all(1)
		frame_sb.set_corner_radius_all(8)
		frame_sb.content_margin_left = 3
		frame_sb.content_margin_right = 3
		frame_sb.content_margin_top = 3
		frame_sb.content_margin_bottom = 3
	slot_panel.add_theme_stylebox_override("panel", frame_sb)

	var aspect_box: AspectRatioContainer = AspectRatioContainer.new()
	aspect_box.name = "CardAspectBox"
	aspect_box.ratio = CARD_ASPECT_RATIO
	aspect_box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect_box.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	aspect_box.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	aspect_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_panel.add_child(aspect_box)

	var card_canvas: Control = Control.new()
	card_canvas.name = "CardUnifiedCanvas"
	card_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_canvas.clip_contents = true
	card_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect_box.add_child(card_canvas)

	if card_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.name = "ItemIcon"
		icon_rect.texture = card_tex
		icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_SCALE
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_canvas.add_child(icon_rect)
	else:
		var art_layer: Control = Control.new()
		art_layer.name = "CardArtLayer"
		art_layer.anchor_left = 0.0
		art_layer.anchor_top = 0.0
		art_layer.anchor_right = 1.0
		art_layer.anchor_bottom = 0.62
		art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_canvas.add_child(art_layer)

		var img_tier: CenterContainer = CenterContainer.new()
		img_tier.name = "CardImageTier"
		img_tier.set_anchors_preset(Control.PRESET_FULL_RECT)
		img_tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_layer.add_child(img_tier)

		var fb_col: Color = _get_category_card_fallback_color(category)
		var fb_badge: PanelContainer = PanelContainer.new()
		fb_badge.name = "ItemColorFallbackBadge"
		fb_badge.custom_minimum_size = Vector2(minf(80.0, min_size.x * 0.72), minf(42.0, min_size.y * 0.28))
		fb_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_sb: StyleBoxFlat = StyleBoxFlat.new()
		badge_sb.bg_color = Color(fb_col.r, fb_col.g, fb_col.b, 0.22)
		badge_sb.border_color = Color(fb_col.r, fb_col.g, fb_col.b, 0.75)
		badge_sb.set_border_width_all(1)
		badge_sb.set_corner_radius_all(6)
		badge_sb.content_margin_left = 4
		badge_sb.content_margin_right = 4
		badge_sb.content_margin_top = 2
		badge_sb.content_margin_bottom = 2
		fb_badge.add_theme_stylebox_override("panel", badge_sb)
		var ph_lbl: Label = Label.new()
		ph_lbl.name = "ItemIconPlaceholder"
		ph_lbl.text = "[%s]" % _get_category_card_badge_label(category)
		ph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ph_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph_lbl.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_sz))
		ph_lbl.add_theme_color_override("font_color", fb_col.lightened(0.25))
		fb_badge.add_child(ph_lbl)
		img_tier.add_child(fb_badge)

	var overlay_panel: PanelContainer = PanelContainer.new()
	overlay_panel.name = "CardTextOverlayPanel"
	if card_tex != null:
		var box_rect: Rect2 = _get_card_text_box_anchors(card_tex)
		overlay_panel.anchor_left = box_rect.position.x
		overlay_panel.anchor_top = box_rect.position.y
		overlay_panel.anchor_right = box_rect.end.x
		overlay_panel.anchor_bottom = box_rect.end.y
		var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
		empty_sb.content_margin_left = 4
		empty_sb.content_margin_right = 4
		empty_sb.content_margin_top = 2
		empty_sb.content_margin_bottom = 2
		overlay_panel.add_theme_stylebox_override("panel", empty_sb)
	else:
		overlay_panel.anchor_left = 0.04
		overlay_panel.anchor_top = 0.62
		overlay_panel.anchor_right = 0.96
		overlay_panel.anchor_bottom = 0.97
		var dark_sb: StyleBoxFlat = StyleBoxFlat.new()
		dark_sb.bg_color = Color(0.07, 0.10, 0.13, 0.94)
		dark_sb.border_color = Color(0.32, 0.38, 0.46, 0.72)
		dark_sb.set_border_width_all(1)
		dark_sb.set_corner_radius_all(5)
		dark_sb.content_margin_left = 4
		dark_sb.content_margin_right = 4
		dark_sb.content_margin_top = 2
		dark_sb.content_margin_bottom = 2
		overlay_panel.add_theme_stylebox_override("panel", dark_sb)
	overlay_panel.clip_contents = true
	overlay_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_canvas.add_child(overlay_panel)

	var overlay_vbox: VBoxContainer = VBoxContainer.new()
	overlay_vbox.name = "CardOverlayVBox"
	overlay_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_vbox.add_theme_constant_override("separation", 1)
	overlay_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_panel.add_child(overlay_vbox)

	var title_lbl: Label = Label.new()
	title_lbl.name = "CardNameLabel"
	title_lbl.text = display_title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_sz))
	apply_printed_ink_style(title_lbl, null, COLOR_CARD_INK_TITLE)
	overlay_vbox.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.name = "CardDescLabel"
	desc_lbl.text = display_desc
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.clip_text = true
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_sz - 2))
	apply_printed_ink_style(desc_lbl, null, COLOR_CARD_INK_DESC)
	overlay_vbox.add_child(desc_lbl)

	return slot_panel


func _refresh_combat_popup_enemy_card(enemy_id: String, enemy_name: String = "") -> void:
	if _popup_enemy_card_slot == null or not is_instance_valid(_popup_enemy_card_slot):
		return
	_clear_container_children(_popup_enemy_card_slot)
	var resolved_id: String = resolve_enemy_card_id(enemy_id, enemy_name)
	if resolved_id.is_empty() and enemy_name.strip_edges().is_empty():
		_popup_enemy_card_slot.visible = false
		return
	var card_widget: PanelContainer = _build_category_card_widget(
		&"enemy",
		resolved_id if not resolved_id.is_empty() else "zombie",
		Vector2(138.0, 194.0),
		enemy_name
	)
	_popup_enemy_card_slot.add_child(card_widget)
	_popup_enemy_card_slot.visible = true


func get_active_condition_ids(vitals_override: Dictionary = {}) -> Array[String]:
	var vitals: Dictionary = vitals_override
	if vitals.is_empty() and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_vitals"):
		var raw_v: Variant = _game_state.call("get_vitals")
		if raw_v is Dictionary:
			vitals = raw_v as Dictionary
	var active: Array[String] = []
	if vitals.is_empty():
		return active
	var hp_val: int = int(vitals.get("hp", 100))
	var infection_val: int = int(vitals.get("infection", 0))
	var body_temp_val: float = float(vitals.get("body_temp", 36.5))
	if bool(vitals.get("is_bleeding", false)) or int(vitals.get("bleeding", 0)) > 0 or (hp_val > 0 and hp_val <= 40):
		active.append("bleeding")
	if infection_val >= 30:
		active.append("infection")
	if body_temp_val <= 35.0:
		active.append("hypothermia")
	return active


func _refresh_condition_cards(vitals: Dictionary) -> void:
	if _condition_cards_row == null or not is_instance_valid(_condition_cards_row):
		return
	_clear_container_children(_condition_cards_row)
	var active_ids: Array[String] = get_active_condition_ids(vitals)
	if active_ids.is_empty():
		_condition_cards_row.visible = false
		return
	for cond_id: String in active_ids:
		var cond_card: PanelContainer = _build_category_card_widget(
			&"condition",
			cond_id,
			Vector2(90.0, 127.0)
		)
		_condition_cards_row.add_child(cond_card)
	_condition_cards_row.visible = true


func _refresh_tile_card_previews(summary: Dictionary, is_visible_tile: bool) -> void:
	if _tile_card_preview_row == null or not is_instance_valid(_tile_card_preview_row):
		return
	_clear_container_children(_tile_card_preview_row)
	if summary.is_empty() or not bool(summary.get("valid", false)):
		_tile_card_preview_row.visible = false
		return

	var added: int = 0
	var poi_type_str: String = String(summary.get("poi_type", &"")).strip_edges().to_lower()
	var poi_label_str: String = str(summary.get("poi_label", "")).strip_edges()
	if not poi_type_str.is_empty():
		var poi_card: PanelContainer = _build_category_card_widget(
			&"poi",
			poi_type_str,
			Vector2(104.0, 146.0),
			poi_label_str
		)
		_tile_card_preview_row.add_child(poi_card)
		added += 1

	if is_visible_tile:
		var ent_v: Variant = summary.get("entity", null)
		if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
			var ent: Dictionary = ent_v as Dictionary
			var ent_type: String = str(ent.get("type", "")).strip_edges()
			var ent_label: String = str(ent.get("label", ent_type)).strip_edges()
			var resolved_enemy: String = resolve_enemy_card_id(ent_type, ent_label)
			if not resolved_enemy.is_empty() and not get_category_card_definition(&"enemy", resolved_enemy).is_empty():
				var enemy_card: PanelContainer = _build_category_card_widget(
					&"enemy",
					resolved_enemy,
					Vector2(104.0, 146.0),
					ent_label
				)
				_tile_card_preview_row.add_child(enemy_card)
				added += 1

	# 와이드 클린 보드에서는 정보창이 지도와 DAY 배지를 덮지 않도록 카드 삽화를 생략한다 (텍스트 정보는 유지).
	var hide_cards: bool = style_b_clean_board_layout and not bool(_last_responsive_metrics.get("is_compact", false)) and is_inside_tree()
	_tile_card_preview_row.visible = added > 0 and not hide_cards


func _get_card_text_box_anchors(tex: Texture2D) -> Rect2:
	var fallback_rect: Rect2 = Rect2(0.09, 0.63, 0.82, 0.31)
	if tex == null:
		return fallback_rect
	var cache_key: String = tex.resource_path if not tex.resource_path.is_empty() else str(tex.get_instance_id())
	if _card_text_rect_cache.has(cache_key):
		return _card_text_rect_cache[cache_key] as Rect2

	var detected: Rect2 = fallback_rect
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if not img.is_compressed():
			var w: int = img.get_width()
			var h: int = img.get_height()
			if w >= 32 and h >= 32:
				var mid_x: int = int(w * 0.5)
				var y_start_scan: int = int(h * 0.55)
				var best_top: int = -1
				var best_bot: int = -1
				var cur_top: int = -1
				for y: int in range(y_start_scan, h, 2):
					var c: Color = img.get_pixel(mid_x, y)
					var lum: float = (c.r + c.g + c.b) / 3.0
					if c.a > 0.5 and lum < 0.22:
						if cur_top < 0:
							cur_top = y
						if (y - cur_top) > (best_bot - best_top):
							best_top = cur_top
							best_bot = y
					else:
						cur_top = -1
				if best_top >= 0 and best_bot > best_top:
					var mid_y: int = int((best_top + best_bot) * 0.5)
					var left_x: int = -1
					var right_x: int = -1
					for x: int in range(0, w, 2):
						var cx: Color = img.get_pixel(x, mid_y)
						var lum_x: float = (cx.r + cx.g + cx.b) / 3.0
						if cx.a > 0.5 and lum_x < 0.22:
							if left_x < 0:
								left_x = x
							right_x = x
					if left_x >= 0 and right_x > left_x:
						var nl: float = clampf(float(left_x) / float(w) + 0.012, 0.02, 0.45)
						var nr: float = clampf(float(right_x) / float(w) - 0.012, 0.55, 0.98)
						var nt: float = clampf(float(best_top) / float(h) + 0.008, 0.55, 0.80)
						var nb: float = clampf(float(best_bot) / float(h) - 0.008, 0.78, 0.98)
						if (nr - nl) >= 0.55 and (nb - nt) >= 0.18:
							detected = Rect2(nl, nt, nr - nl, nb - nt)

	_card_text_rect_cache[cache_key] = detected
	return detected


func _get_or_create_printed_ink_grain_texture() -> Texture2D:
	if _printed_ink_grain_tex != null:
		return _printed_ink_grain_tex
	var size: int = 64
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(size * size)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026036
	for idx: int in range(size * size):
		raw[idx] = rng.randf()

	var img: Image = Image.create(size, size, false, Image.FORMAT_L8)
	for y: int in range(size):
		var ym1: int = (y - 1 + size) % size
		var yp1: int = (y + 1) % size
		for x: int in range(size):
			var xm1: int = (x - 1 + size) % size
			var xp1: int = (x + 1) % size
			# 타일링 가능한 3x3 부드러운 종이/잉크 그레인 노이즈
			var acc: float = (
				raw[ym1 * size + xm1] + raw[ym1 * size + x] + raw[ym1 * size + xp1]
				+ raw[y * size + xm1] + raw[y * size + x] * 2.0 + raw[y * size + xp1]
				+ raw[yp1 * size + xm1] + raw[yp1 * size + x] + raw[yp1 * size + xp1]
			) / 10.0
			img.set_pixel(x, y, Color(acc, acc, acc, 1.0))

	_printed_ink_grain_tex = ImageTexture.create_from_image(img)
	return _printed_ink_grain_tex


func _get_or_create_printed_ink_shader() -> Shader:
	if _printed_ink_shader != null:
		return _printed_ink_shader
	var shader: Shader = Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D grain_tex : repeat_enable, filter_linear;
uniform float grain_strength : hint_range(0.0, 0.5) = 0.18;
uniform float grain_scale : hint_range(0.2, 4.0) = 1.2;
varying vec2 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float g = texture(grain_tex, v_local_pos / 96.0 * grain_scale).r;
	float wear = mix(1.0, smoothstep(0.15, 0.85, g), grain_strength);
	COLOR.a *= wear;
}
"""
	_printed_ink_shader = shader
	return _printed_ink_shader


func apply_printed_ink_style(
	label: Label,
	grain_tex: Texture2D = null,
	ink_color: Color = COLOR_CARD_INK_TITLE
) -> void:
	if label == null or not is_instance_valid(label):
		return
	label.add_theme_color_override("font_color", ink_color)
	var default_grain: Texture2D = _get_or_create_printed_ink_grain_texture()
	var active_grain: Texture2D = grain_tex if grain_tex != null else default_grain
	if active_grain == null:
		return

	if active_grain == default_grain:
		if _printed_ink_material == null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _get_or_create_printed_ink_shader()
			mat.set_shader_parameter("grain_tex", active_grain)
			mat.set_shader_parameter("grain_strength", 0.18)
			mat.set_shader_parameter("grain_scale", 1.2)
			_printed_ink_material = mat
		label.material = _printed_ink_material
	else:
		var custom_mat: ShaderMaterial = ShaderMaterial.new()
		custom_mat.shader = _get_or_create_printed_ink_shader()
		custom_mat.set_shader_parameter("grain_tex", active_grain)
		custom_mat.set_shader_parameter("grain_strength", 0.18)
		custom_mat.set_shader_parameter("grain_scale", 1.2)
		label.material = custom_mat


func _get_category_display_label(cat_id: StringName) -> String:
	for f_spec: Dictionary in BACKPACK_CATEGORY_FILTERS:
		if StringName(f_spec.get("id", &"")) == cat_id:
			return _tr("ui.category.%s" % cat_id, str(f_spec.get("label", String(cat_id))))
	return _tr("ui.category.general", "일반")


func _get_category_fallback_color(cat_id: StringName) -> Color:
	match cat_id:
		&"food":
			return COLOR_OK
		&"medicine":
			return Color(0.32, 0.80, 0.78, 1.0)
		&"tool":
			return COLOR_CAUTION
		&"equipment":
			return Color(0.92, 0.56, 0.30, 1.0)
		_:
			return COLOR_MUTED


func _load_cached_item_texture(asset_path: String) -> Texture2D:
	var path: String = asset_path.strip_edges()
	if path.is_empty():
		return null
	if _item_icon_cache.has(path):
		return _item_icon_cache[path] as Texture2D

	var loaded: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			loaded = res as Texture2D
	if loaded == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			loaded = ImageTexture.create_from_image(img)
	_item_icon_cache[path] = loaded
	return loaded


func _get_item_card_texture(card: Dictionary, foraging_script: Variant = null) -> Texture2D:
	var f_script: Variant = foraging_script if foraging_script != null else load(FORAGING_SYSTEM_SCRIPT_PATH)
	var candidates: PackedStringArray = PackedStringArray()

	# 1순위: card_path (인스턴스 명시 -> items.json / 규약 조회)
	var inst_card_path: String = str(card.get("card_path", "")).strip_edges()
	if not inst_card_path.is_empty():
		candidates.append(inst_card_path)
	if f_script != null and f_script.has_method("get_item_card_path"):
		var def_card_path: String = str(f_script.call("get_item_card_path", card, true)).strip_edges()
		if not def_card_path.is_empty() and not candidates.has(def_card_path):
			candidates.append(def_card_path)

	# 2순위: icon_path (인스턴스 명시 -> items.json 하위 호환 조회)
	var inst_icon_path: String = str(card.get("icon_path", "")).strip_edges()
	if not inst_icon_path.is_empty() and not candidates.has(inst_icon_path):
		candidates.append(inst_icon_path)
	if f_script != null and f_script.has_method("get_item_icon_path"):
		var def_icon_path: String = str(f_script.call("get_item_icon_path", card, true)).strip_edges()
		if not def_icon_path.is_empty() and not candidates.has(def_icon_path):
			candidates.append(def_icon_path)

	for path_candidate: String in candidates:
		var tex: Texture2D = _load_cached_item_texture(path_candidate)
		if tex != null:
			return tex
	return null


func _get_item_icon_texture(card: Dictionary, foraging_script: Variant = null) -> Texture2D:
	return _get_item_card_texture(card, foraging_script)


func _refresh_backpack_preview_and_action() -> void:
	if _backpack_preview_body_label == null or _backpack_action_button == null:
		return

	_backpack_preview_title_label.text = _tr("ui.backpack.preview.header", "결과 미리보기 (확정)")
	var preview: Dictionary = get_backpack_action_preview()
	var can_exec: bool = bool(preview.get("can_execute", false))
	var lines: PackedStringArray = PackedStringArray()

	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	var show_empty_btn: bool = false
	var can_empty_btn: bool = false
	var preview_vital_deltas: Dictionary = {}
	var preview_stat_deltas: Dictionary = {}

	if _backpack_active_tab == BACKPACK_TAB_CRAFT:
		_backpack_action_button.text = _tr("ui.backpack.execute.craft", "확정 조합 실행")
		var ing_arr: Array = preview.get("ingredients", []) as Array
		var ing_strs: PackedStringArray = PackedStringArray()
		for i: int in range(ing_arr.size()):
			if ing_arr.find(ing_arr[i]) == i: # 같은 재료는 ×2처럼 묶는다
				var amount: int = ing_arr.count(ing_arr[i])
				ing_strs.append(_get_item_display_name(str(ing_arr[i]), false) + (" ×%d" % amount if amount > 1 else ""))
		var out_card: Dictionary = preview.get("output_card", {}) as Dictionary
		var out_dur: String = " (%s)" % _format_durability(out_card) if out_card.has("durability") else ""
		lines.append("소모: %s" % ", ".join(ing_strs))
		lines.append("결과: %s%s" % [_get_item_display_name(out_card, true), out_dur])
		var gear_stats: String = _format_gear_stats(out_card)
		if not gear_stats.is_empty():
			lines.append(gear_stats.replace("\n", " · "))
		if bool(preview.get("inherits_durability", false)):
			lines.append(_tr("ui.backpack.preview.durability_inherit", "핵심 재료 내구도 상속: %d", [int(preview.get("inherited_durability", 0))]))
		var reason: StringName = StringName(preview.get("reason", &""))
		if not reason.is_empty():
			lines.append("상태: %s" % _format_backpack_block_reason(reason))
	elif _backpack_active_tab == BACKPACK_TAB_DISMANTLE:
		_backpack_action_button.text = _tr("ui.backpack.execute.dismantle", "확정 분해 실행")
		if not (preview.get("outputs", []) as Array).is_empty():
			var out_strs: PackedStringArray = PackedStringArray()
			for out_v: Variant in (preview.get("outputs", []) as Array):
				if out_v is Dictionary:
					var d: Dictionary = out_v as Dictionary
					var dur_s: String = "(%s)" % _format_durability(d) if d.has("durability") else ""
					out_strs.append("%s%s" % [_get_item_display_name(d, false), dur_s])
			lines.append("소모: #%d %s" % [int(preview.get("card_index", 0)) + 1, _get_item_display_name(str(preview.get("card_id", "?")), false)])
			lines.append("결과: %s" % ", ".join(out_strs))
			if bool(preview.get("inherits_durability", false)):
				lines.append(_tr("ui.backpack.preview.durability_inherit", "핵심 재료 내구도 상속: %d", [int(preview.get("inherited_durability", 0))]))
		if not bool(preview.get("can_dismantle", false)):
			lines.append("상태: %s" % _format_backpack_block_reason(StringName(preview.get("reason", &"card_not_found"))))
	elif _backpack_active_tab == BACKPACK_TAB_USE:
		_backpack_action_button.text = _tr("ui.backpack.execute.use", "선택 카드 사용")
		if bool(preview.get("is_trap", false)):
			_backpack_action_button.text = _tr("ui.backpack.execute.trap", "덫 설치")
			if not StringName(preview["reason"]).is_empty():
				lines.append(_format_survival_block_reason(preview["reason"]))
		elif bool(preview.get("is_campfire", false)):
			_backpack_action_button.text = _tr("ui.backpack.execute.campfire", "모닥불 설치")
			if not StringName(preview["reason"]).is_empty():
				lines.append(_format_survival_block_reason(preview["reason"]))
		elif bool(preview.get("is_reload", false)):
			_backpack_action_button.text = _tr("ui.backpack.execute.reload", "총 재장전")
			if bool(preview["can_use"]):
				lines.append("%s → %s" % [_get_item_display_name(preview["output_card"], false), _format_durability(preview["output_card"])])
			else:
				lines.append(_format_backpack_block_reason(StringName(preview.get("reason", &""))))
		elif preview.has("use_recipe"):
			var is_fire: bool = preview["use_recipe"] == &"campfire_matches"
			_backpack_action_button.text = _tr("ui.backpack.execute.campfire", "모닥불 설치") if is_fire else _tr("ui.backpack.execute.purify", "오염된 물 정수")
			if is_fire and not bool(preview["can_use"]):
				lines.append(_format_survival_block_reason(&"missing_campfire" if preview["reason"] == &"missing_ingredients" else preview["reason"]))
			elif bool(preview["can_use"]):
				lines.append("결과: %s" % _get_item_display_name(preview["output_card"], true))
			elif StringName(preview.get("reason", &"")) != &"missing_ingredients":
				lines.append(_format_backpack_block_reason(StringName(preview.get("reason", &""))))
		elif bool(preview.get("is_unequip", false)):
			_backpack_action_button.text = _tr("ui.slot.unequip_action", "장비 해제")
		elif bool(preview.get("is_equip", false)):
			_backpack_action_button.text = _tr("ui.backpack.equip", "장착")
		if preview.get("reason") == &"ap_full":
			lines.append(_format_survival_block_reason(&"ap_full"))
		if bool(preview.get("can_use", false)):
			var c_dict: Dictionary = preview.get("card", {}) as Dictionary
			var e_dict: Dictionary = preview.get("effect", {}) as Dictionary
			var d_dict: Dictionary = e_dict.get("delta", {}) as Dictionary
			if is_backpack_modal_open():
				preview_vital_deltas = d_dict.duplicate(true)
				if e_dict.has("stat_delta") and e_dict["stat_delta"] is Dictionary:
					preview_stat_deltas = (e_dict["stat_delta"] as Dictionary).duplicate(true)
			if foraging_script != null and foraging_script.has_method("can_empty_container") and bool(foraging_script.can_empty_container(c_dict)):
				show_empty_btn = true
				can_empty_btn = can_exec
		elif _backpack_selected_card_index < 0 and not preview.has("is_unequip"):
			lines.append(_tr("ui.backpack.preview.empty", "대상 카드 또는 레시피를 선택하세요."))
	var worn_item: Dictionary = _get_selected_equipped_item()
	if (_backpack_active_tab == BACKPACK_TAB_USE or _backpack_active_tab == BACKPACK_TAB_DISMANTLE) and (_backpack_selected_card_index >= 0 or not worn_item.is_empty()):
		var owned: Dictionary = worn_item if not worn_item.is_empty() else _game_state.call("get_card_at", _backpack_selected_card_index) as Dictionary
		if not owned.is_empty():
			if worn_item.is_empty():
				lines.append("%s · %s" % [_tr("ui.backpack.info.count", "수량: %d장", [int(_game_state.call("count_cards_by_id", str(owned["id"])))]), _tr("ui.backpack.info.stack", "한 카드에 최대 %d", [StackLimits.get_limit(str(owned["id"]))])])
			if owned.has("durability"):
				lines.append(_format_durability(owned) if GameStateScript.is_firearm(str(owned["id"])) else _tr("ui.backpack.info.durability", "내구도: %d", [int(owned["durability"])]))

	if bool(preview.get("would_exceed_limit", false)):
		lines.append(_tr("ui.backpack.preview.limit_warn", "[!] 완료 후 %d/%d장 (이동 차단)", [
			int(preview.get("predicted_card_count", 0)),
			int(preview.get("card_limit", 40)),
		]))

	_backpack_preview_body_label.text = "\n".join(lines)
	# 우측 선택 아이템 상세 카드(큰 일러스트·이름·카테고리) 동기화
	if _backpack_detail_name_label != null and _backpack_detail_cat_label != null:
		var sel_card: Dictionary = {}
		if _backpack_selected_card_index >= 0 and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_cards"):
			var all_c: Array = _game_state.call("get_cards") as Array
			if _backpack_selected_card_index < all_c.size() and all_c[_backpack_selected_card_index] is Dictionary:
				sel_card = all_c[_backpack_selected_card_index] as Dictionary
		if not worn_item.is_empty():
			sel_card = worn_item
		if _backpack_active_tab == BACKPACK_TAB_CRAFT:
			_backpack_detail_name_label.text = str(preview.get("label", ""))
			_backpack_detail_cat_label.text = _backpack_preview_title_label.text
		elif _backpack_active_tab == BACKPACK_TAB_RELIQUARY:
			_backpack_detail_name_label.text = _tr("ui.stat_source.relic", "유물")
			_backpack_detail_cat_label.text = _tr("ui.backpack.relic_hint", "유물은 가지고만 있어도 효과가 계속 적용됩니다.")
		elif not sel_card.is_empty():
			_backpack_detail_name_label.text = _get_item_display_name(sel_card, true)
			var cat_s: StringName = foraging_script.get_item_category(sel_card) if (foraging_script != null and foraging_script.has_method("get_item_category")) else &"general"
			var desc_short: String = _get_item_display_description(sel_card).strip_edges()
			_backpack_detail_cat_label.text = _tr("ui.backpack.info.category", "분류: %s", [_get_category_display_label(cat_s)]) + ("\n" + desc_short.replace("\n", " · ") if not desc_short.is_empty() else "")
		else:
			_backpack_detail_name_label.text = _tr("ui.backpack.pick_title", "아이템 선택")
			_backpack_detail_cat_label.text = _tr("ui.backpack.pick_hint", "왼쪽 카드를 눌러 고르세요")
		var sel_effect: Dictionary = ForagingSystem.get_card_effect(sel_card) if not sel_card.is_empty() and _backpack_active_tab == BACKPACK_TAB_USE else {}
		if not sel_effect.is_empty():
			sel_effect["delta"] = ForagingSystem.get_adjusted_delta(sel_card, sel_effect, _game_state)
		_backpack_detail_effect_label.text = _format_quick_item_effect_hint(sel_effect).replace(", ", "\n") if not (sel_effect.get("delta", {}) as Dictionary).is_empty() else ""
		if _backpack_detail_effect_label.text.is_empty() and (_backpack_active_tab == BACKPACK_TAB_USE or _backpack_active_tab == BACKPACK_TAB_DISMANTLE):
			_backpack_detail_effect_label.text = _format_gear_stats(sel_card)
		var needs_water: bool = StringName(preview.get("use_recipe", &"")) == &"purify_water_tablet" and StringName(preview.get("reason", &"")) == &"missing_ingredients"
		if needs_water:
			_backpack_detail_effect_label.text = _tr("ui.backpack.need_polluted_water", "오염된 물이 있어야 정수할 수 있습니다")
		_backpack_detail_effect_label.visible = not _backpack_detail_effect_label.text.is_empty()
		_backpack_detail_effect_label.add_theme_color_override("font_color", COLOR_CAUTION if needs_water or _backpack_detail_effect_label.text.contains("-") else COLOR_OK) # 깎이는 수치가 섞이면 주의색

	var use_ap: int = int(preview.get("ap_cost", 0))
	if _backpack_action_token != null:
		_backpack_action_token.free()
		_backpack_action_token = null
	if use_ap > 0:
		_backpack_action_token = _create_ap_token(use_ap)
		_backpack_action_token.position = Vector2(-4.0, -12.0)
		_backpack_action_button.add_child(_backpack_action_token)
	_backpack_action_button.visible = _backpack_active_tab != BACKPACK_TAB_RELIQUARY
	_backpack_action_button.disabled = not can_exec
	if _backpack_empty_button != null:
		_backpack_empty_button.visible = show_empty_btn
		_backpack_empty_button.disabled = not can_empty_btn
	if _backpack_discard_button != null:
		var has_selected_card: bool = (_backpack_selected_card_index >= 0 and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_card_count") and _backpack_selected_card_index < int(_game_state.call("get_card_count")))
		_backpack_discard_button.visible = has_selected_card and worn_item.is_empty() and _backpack_active_tab != BACKPACK_TAB_RELIQUARY and _backpack_active_tab != BACKPACK_TAB_CRAFT
		_backpack_discard_button.disabled = (not has_selected_card) or has_pending_map_event() or not _is_player_alive() or _is_player_victory()
		_backpack_discard_button.text = _tr("ui.backpack.discard", "버리기")
		var is_alone: bool = not show_empty_btn
		_backpack_discard_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND if is_alone else Control.SIZE_EXPAND_FILL
		_backpack_discard_button.custom_minimum_size.x = 96.0 if is_alone else 1.0
	_backpack_empty_button.text = _tr("ui.backpack.empty", "비우기")

	if bool(preview.get("is_equip", false)) and is_backpack_modal_open() and _game_state.has_method("preview_equip_stat_deltas"):
		var equip_cards: Array = _game_state.call("get_cards") as Array
		if _backpack_selected_card_index >= 0 and _backpack_selected_card_index < equip_cards.size():
			var equip_deltas: Dictionary = _game_state.call("preview_equip_stat_deltas", equip_cards[_backpack_selected_card_index]) as Dictionary
			for stat_key: String in equip_deltas.keys():
				preview_stat_deltas[stat_key] = int(preview_stat_deltas.get(stat_key, 0)) + int(equip_deltas[stat_key])
	if not preview_vital_deltas.is_empty() or not preview_stat_deltas.is_empty():
		set_vital_preview(preview_vital_deltas, preview_stat_deltas)
	else:
		clear_vital_preview()


func _refresh_backpack_stats_and_equipment() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		return
	if _backpack_ap_guide_label != null:
		(_backpack_ap_guide_label.get_parent() as Control).visible = is_manual_combat_active() or has_pending_map_event() # 평소에는 카드 설명 자리를 넓게 쓴다
		if is_manual_combat_active():
			_backpack_ap_guide_label.text = _tr("ui.backpack.ap_combat", "[전투 중 공유 인벤토리] 아이템·장비·공격·도주 AP 0 (주사위 판정)")
			_backpack_ap_guide_label.add_theme_color_override("font_color", COLOR_WARN)
		elif has_pending_map_event():
			_backpack_ap_guide_label.text = _tr("ui.backpack.ap_event", "[이벤트 대기] 인벤토리 확인 가능 · 이벤트 선택 후 사용 가능")
			_backpack_ap_guide_label.add_theme_color_override("font_color", COLOR_CAUTION)
		else:
			_backpack_ap_guide_label.text = _tr("ui.backpack.ap_guide", "전투: 돌입 AP 1 · 행동 AP 0\n캠프: 조합·분해 AP 0")
			_backpack_ap_guide_label.add_theme_color_override("font_color", UiThemeB.COLOR_GOLD_DARK)

	if _backpack_weight_label != null:
		var cur_c: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
		var max_c: int = maxi(1, int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40)
		_backpack_weight_label.text = _tr("ui.backpack.capacity", "카드 %d / %d장", [cur_c, max_c])
		_backpack_weight_label.add_theme_color_override("font_color", COLOR_WARN if cur_c > max_c else UiThemeB.COLOR_WOOD_DARK)

	var ds: Dictionary = _game_state.call("get_derived_combat_stats") as Dictionary if _game_state.has_method("get_derived_combat_stats") else {}
	for chip_spec: Array in [
		["attack", "%d-%d" % [int(ds.get("attack_min", 4)), int(ds.get("attack_max", 9))], "ui.derived.attack", "공격력"],
		["defense", str(int(ds.get("defense_cover", 1))), "ui.derived.defense", "방어"],
		["luck", "%+d%%" % int(ds.get("scavenge_luck_pct", 0)), "ui.derived.luck", "탐색 운"],
		["flee", "%d%%" % int(ds.get("speed_flee_pct", 62)), "ui.derived.flee", "도주 확률"],
	]:
		var chip: Dictionary = _backpack_derived_chips[chip_spec[0]] as Dictionary
		(chip["name"] as Label).text = _tr("%s_short" % chip_spec[2], chip_spec[3])
		(chip["label"] as Label).text = chip_spec[1]
		(chip["chip"] as Control).tooltip_text = "%s %s" % [_tr(chip_spec[2], chip_spec[3]), chip_spec[1]]
	_refresh_backpack_stats_summary()

	if _game_state.has_method("get_equipped_items"):
		var eq_map: Dictionary = _game_state.call("get_equipped_items") as Dictionary
		var slot_names: Dictionary = {"weapon": _tr("ui.slot.weapon", "무기"), "armor": _tr("ui.slot.armor", "방어구"), "accessory": _tr("ui.slot.accessory", "도구")}
		var slot_empty_icons: Dictionary = {
			"weapon": "res://art/ui/icons/slot_weapon.png",
			"armor": "res://art/ui/icons/slot_armor.png",
			"accessory": "res://art/ui/icons/slot_accessory.png",
		}
		for sk: String in ["weapon", "armor", "accessory"]:
			var btn: Button = _backpack_equip_slot_buttons.get(sk, null) as Button
			if btn == null or not is_instance_valid(btn):
				continue
			var item_d: Dictionary = eq_map.get(sk, {}) as Dictionary if eq_map.get(sk, null) is Dictionary else {}
			var sl: String = str(slot_names.get(sk, sk))
			if item_d.is_empty():
				btn.text = "%s\n%s" % [sl, _tr("ui.slot.empty", "비어 있음")]
				btn.disabled = true
				UiThemeB.apply_button_theme(btn, &"secondary")
				_apply_button_icon(btn, str(slot_empty_icons.get(sk, "")))
			else:
				btn.text = "%s\n%s" % [_get_item_display_name(item_d, false), _tr("ui.slot.unequip", "두 번 눌러 해제")]
				btn.disabled = false # 능력치는 언제나 볼 수 있고, 벗을 수 없는 때는 trigger_unequip_slot()이 막는다
				UiThemeB.apply_button_theme(btn, &"gold")
				var eq_tex: Texture2D = _get_item_icon_texture(item_d)
				if eq_tex != null:
					btn.icon = eq_tex
					btn.expand_icon = true
					btn.add_theme_constant_override("icon_max_width", int(KIT_ICON_SIZE))
				else:
					_apply_button_icon(btn, str(slot_empty_icons.get(sk, "")))


## 배낭 스탯 배지: 보정 중인 스탯은 ▲/▼와 색으로, 적용 전 예상 변화는 +n으로 표시한다.
func _refresh_backpack_stats_summary() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		return
	for stat_key: String in _backpack_stat_badges:
		var badge: Dictionary = _backpack_stat_badges[stat_key] as Dictionary
		var detail: Dictionary = _game_state.call("get_stat_detail", stat_key) as Dictionary
		var modifier: int = int(detail.get("modifier", 0))
		var preview: int = int(_active_stat_preview.get(stat_key, 0))
		var state_color: Color = COLOR_OK if modifier > 0 else (COLOR_WARN if modifier < 0 else COLOR_TEXT)
		(badge["name"] as Label).text = _get_stat_short_name(stat_key)
		(badge["value"] as Label).text = "%d%s" % [int(detail.get("effective", 2)), "▲" if modifier > 0 else ("▼" if modifier < 0 else "")]
		(badge["value"] as Label).add_theme_color_override("font_color", state_color)
		(badge["delta"] as Label).text = _format_signed(preview) if preview != 0 else ""
		(badge["delta"] as Label).add_theme_color_override("font_color", COLOR_OK if preview > 0 else COLOR_WARN)


func _get_selected_card_equip_slot() -> String:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		return ""
	if _backpack_selected_card_index < 0:
		return ""
	var cards: Array = _game_state.call("get_cards") as Array
	if _backpack_selected_card_index >= cards.size() or not (cards[_backpack_selected_card_index] is Dictionary):
		return ""
	var card: Dictionary = cards[_backpack_selected_card_index] as Dictionary
	if _game_state.has_method("infer_equipment_slot"):
		return str(_game_state.call("infer_equipment_slot", card))
	return ""


func trigger_equip_selected_card(card_index: int = -1, slot_override: String = "") -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("equip_card_at"):
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive():
		return {"ok": false, "reason": &"player_dead"}
	if _is_player_victory():
		return {"ok": false, "reason": &"already_victory"}
	if has_pending_map_event():
		return {"ok": false, "reason": &"pending_map_event"}
	var target_idx: int = card_index if card_index >= 0 else _backpack_selected_card_index
	if target_idx < 0:
		return {"ok": false, "reason": &"card_not_found"}
	var res: Dictionary = _game_state.call("equip_card_at", target_idx, slot_override) as Dictionary
	if bool(res.get("ok", false)):
		_backpack_selected_card_index = -1
		var eq_card: Dictionary = res.get("equipped", {}) as Dictionary
		var slot_key: String = str(res.get("slot", ""))
		_append_log("장비", "%s 장착 (%s)" % [_get_item_display_name(eq_card, false), slot_key], COLOR_OK)
		_refresh_gear_vision()
		if _active_combat_session != null and _active_combat_session.has_method("sync_from_game_state"):
			_active_combat_session.call("sync_from_game_state", 0)
			_refresh_manual_combat_ui()
	refresh_from_state()
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return res


func trigger_unequip_slot(slot_key: String) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("unequip_slot"):
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return {"ok": false, "reason": &"action_blocked"}
	var res: Dictionary = _game_state.call("unequip_slot", slot_key) as Dictionary
	if bool(res.get("ok", false)):
		var item_d: Dictionary = res.get("unequipped", {}) as Dictionary
		_append_log("장비", "%s 해제 → 배낭 복귀" % _get_item_display_name(item_d, false), COLOR_CAUTION)
		_refresh_gear_vision()
		if _active_combat_session != null and _active_combat_session.has_method("sync_from_game_state"):
			_active_combat_session.call("sync_from_game_state", 0)
			_refresh_manual_combat_ui()
	refresh_from_state()
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return res


## 쌍안경처럼 시야를 바꾸는 장비는 끼고 벗는 즉시 보이는 칸이 달라진다.
func _refresh_gear_vision() -> void:
	var grid: HexGrid = _resolve_active_hex_grid() as HexGrid
	if grid != null:
		grid.update_visibility()


## 한 번 누르면 능력치와 내구도를 보여 주고, 두 번 누르면 벗는다. 폰의 두 번 탭도 pressed 두 번으로 온다.
func _on_backpack_equip_slot_pressed(slot_key: String) -> void:
	var now: int = Time.get_ticks_msec()
	var is_double: bool = _last_tapped_equip_slot == slot_key and now - _last_equip_tap_msec <= DOUBLE_TAP_MSEC
	_last_tapped_equip_slot = "" if is_double else slot_key
	_last_equip_tap_msec = now
	if is_double:
		trigger_unequip_slot(slot_key)
		return
	_backpack_active_tab = BACKPACK_TAB_USE # 상세 칸이 장비를 보여 주는 탭
	_selected_equip_slot = slot_key
	_refresh_backpack_modal()


func _get_selected_equipped_item() -> Dictionary:
	if _selected_equip_slot.is_empty() or _game_state == null or not is_instance_valid(_game_state):
		return {}
	return _game_state.call("get_equipped_item", _selected_equip_slot) as Dictionary


## 장비가 주는 수치를 한 줄에 하나씩. 전투가 쓰는 계산에서 가져온다. 장비가 아니면 빈 글.
func _format_gear_stats(item: Dictionary) -> String:
	if item.is_empty() or _game_state == null or not is_instance_valid(_game_state):
		return ""
	var bonuses: Dictionary = _game_state.call("get_item_equipment_bonuses", item) as Dictionary
	if bonuses.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var slot: String = GameStateScript.infer_equipment_slot(item)
	var attack: int = int(bonuses["weapon_bonus"])
	if slot == "weapon":
		lines.append(_tr("ui.gear.attack", "공격력 +%d", [attack]))
		var penalty: int = GameStateScript.get_weapon_hit_penalty(item)
		if penalty > 0:
			lines.append(_tr("ui.gear.hit", "명중 +%d", [attack - penalty]))
		var stats: Dictionary = GameStateScript.get_gear_stats(str(item.get("id", "")))
		if attack > 0 and stats.has("first_shot_bonus"):
			lines.append(_tr("ui.gear.first_shot", "첫 공격 +%d", [int(stats["first_shot_bonus"])]))
		if attack > 0 and stats.has("splash_pct"):
			lines.append(_tr("ui.gear.splash", "맞히면 다른 적에게 피해 %d%%", [int(stats["splash_pct"])]))
	if int(bonuses["defense_bonus"]) != 0:
		lines.append(_tr("ui.gear.defense", "방어 +%d", [int(bonuses["defense_bonus"])]))
	for stat_name: String in GameStateScript.CORE_STAT_KEYS:
		if int(bonuses["%s_bonus" % stat_name]) != 0:
			lines.append(_tr("ui.gear.stat", "%s %+d", [_tr("ui.stat.%s" % stat_name, stat_name), int(bonuses["%s_bonus" % stat_name])]))
	for spec: Array in [["vision_bonus", "ui.gear.vision", "시야 +%d칸"], ["flee_bonus_pct", "ui.gear.flee", "도주 확률 +%d%%"], ["warmth", "ui.gear.warmth", "체감 온도 +%d℃"]]:
		if int(bonuses[spec[0]]) != 0:
			lines.append(_tr(spec[1], spec[2], [int(bonuses[spec[0]])]))
	return "\n".join(lines)


## 전리품·거래처럼 한 줄로 보여 주는 설명. 장비는 가장 큰 수치와 보온을 앞에 둔다.
func _get_item_short_description(item_id: String) -> String:
	var card: Dictionary = {"id": item_id}
	var desc: String = _get_item_display_description(card).replace("\n", " ").strip_edges()
	if GameStateScript.infer_equipment_slot(card).is_empty():
		return desc
	var parts: PackedStringArray = [_format_gear_stats(card).get_slice("\n", 0)]
	var warmth: int = int(GameStateScript.get_gear_stats(item_id).get("warmth", 0))
	if warmth != 0:
		parts.append(_tr("ui.gear.warmth", "체감 온도 +%d℃", [warmth]))
	parts.append(desc)
	return " · ".join(parts)


## 새 유물이 있으면 유물 탭 버튼이 하얗게 빛난다. 탭을 열어 보면 꺼진다.
func _refresh_relic_tab_glow() -> void:
	var is_on: bool = not (_game_state.call("get_unseen_relic_ids") as Array).is_empty()
	var glow: Panel = _backpack_tab_reliquary_button.get_node_or_null("RelicGlow") as Panel
	if glow == null:
		glow = Panel.new()
		glow.name = "RelicGlow"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color.WHITE
		style.set_corner_radius_all(12)
		style.set_expand_margin_all(4.0)
		style.shadow_color = Color(1.0, 1.0, 1.0, 0.85)
		style.shadow_size = 14
		glow.add_theme_stylebox_override("panel", style)
		glow.show_behind_parent = true # 버튼 뒤에서 빛나야 글자가 묻히지 않는다
		glow.visible = false
		_backpack_tab_reliquary_button.add_child(glow)
	if glow.visible == is_on:
		return
	glow.visible = is_on
	glow.modulate.a = 1.0
	if _relic_glow_tween != null:
		_relic_glow_tween.kill()
		_relic_glow_tween = null
	if is_on and is_inside_tree() and _can_play_motion():
		_relic_glow_tween = create_tween().set_loops()
		_relic_glow_tween.tween_property(glow, "modulate:a", 0.25, 0.6)
		_relic_glow_tween.tween_property(glow, "modulate:a", 1.0, 0.6)


func is_relic_tab_glowing() -> bool:
	var glow: Panel = _backpack_tab_reliquary_button.get_node_or_null("RelicGlow") as Panel if _backpack_tab_reliquary_button != null else null
	return glow != null and glow.visible


func trigger_discard_selected_card(card_index: int = -1) -> Dictionary:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("remove_card_at"):
		return {"ok": false, "reason": &"missing_game_state"}
	if not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return {"ok": false, "reason": &"action_blocked"}
	var target_idx: int = card_index if card_index >= 0 else _backpack_selected_card_index
	if target_idx < 0:
		return {"ok": false, "reason": &"card_not_found"}
	var removed: Variant = _game_state.call("remove_card_at", target_idx)
	if not (removed is Dictionary) or (removed as Dictionary).is_empty():
		return {"ok": false, "reason": &"card_not_found"}
	_reselect_backpack_card(target_idx, str((removed as Dictionary).get("id", "")))
	_append_log("버리기", "%s 폐기 완료" % _get_item_display_name(removed as Dictionary, false), COLOR_MUTED)
	refresh_from_state()
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return {"ok": true, "removed": removed}


func _on_backpack_discard_pressed() -> void:
	trigger_discard_selected_card()


func _refresh_backpack_reliquary_panel() -> void:
	if _backpack_reliquary_list_vbox == null or not is_instance_valid(_backpack_reliquary_list_vbox):
		return
	_clear_container_children(_backpack_reliquary_list_vbox)
	var header_lbl: Label = _create_label(_tr("ui.relic.header", "보유 유물과 상시 보너스"), 12, UiThemeB.COLOR_WOOD_DARK)
	_backpack_reliquary_list_vbox.add_child(header_lbl)
	var relics: Array = _game_state.call("get_relics") as Array if (_game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_relics")) else []
	if relics.is_empty():
		var empty_lbl: Label = _create_label(_tr("ui.relic.empty", "보유 중인 유물이 아직 없습니다.\n탐사·전투 보상에서 희귀 유물을 얻으면 보너스가 계속 적용됩니다."), 11, COLOR_MUTED)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_backpack_reliquary_list_vbox.add_child(empty_lbl)
		return
	for rv: Variant in relics:
		if not (rv is Dictionary):
			continue
		var r: Dictionary = rv as Dictionary
		var r_card: PanelContainer = PanelContainer.new()
		var rid: String = str(r.get("id", ""))
		var tier_color: Color = _get_relic_tier_color(rid)
		var card_style: StyleBoxFlat = UiThemeB.create_toast_card_style()
		if GameStateScript.get_relic_tier(rid) != &"common":
			card_style.border_color = tier_color
		r_card.add_theme_stylebox_override("panel", card_style)
		r_card.mouse_filter = Control.MOUSE_FILTER_PASS # 카드 위에서 끌어도 목록이 움직인다
		var r_vbox: VBoxContainer = VBoxContainer.new()
		r_vbox.add_theme_constant_override("separation", 2)
		r_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r_row: HBoxContainer = HBoxContainer.new()
		r_row.add_theme_constant_override("separation", 10)
		r_card.add_child(r_row)
		var icon_path: String = RELIC_ICON_DIR + rid + ".png"
		var icon_tex: Texture2D = _load_cached_item_texture(icon_path) if ResourceLoader.exists(icon_path) else null
		if icon_tex != null:
			r_row.add_child(_create_icon_rect(icon_tex, 52.0))
		r_row.add_child(r_vbox)
		r_vbox.add_child(_create_label(("" if icon_tex != null else "★ ") + _tr("ui.relic.%s.name" % rid, str(r.get("name", rid))), 13, tier_color))
		var b_parts: PackedStringArray = PackedStringArray()
		if int(r.get("attack_bonus", 0)) != 0:
			b_parts.append("공격 +%d" % int(r.get("attack_bonus", 0)))
		if int(r.get("defense_bonus", 0)) != 0:
			b_parts.append("방어 +%d" % int(r.get("defense_bonus", 0)))
		if int(r.get("scavenge_bonus_pct", 0)) != 0:
			b_parts.append("채집 행운 +%d%%" % int(r.get("scavenge_bonus_pct", 0)))
		if int(r.get("flee_bonus_pct", 0)) != 0:
			b_parts.append("도주율 +%d%%" % int(r.get("flee_bonus_pct", 0)))
		var desc_text: String = _tr("ui.relic.%s.desc" % rid, str(r.get("desc", ""))).strip_edges()
		var sub_line: String = desc_text if not desc_text.is_empty() else (" · ".join(b_parts) if not b_parts.is_empty() else "패시브 유물")
		var sub_lbl: Label = _create_label(sub_line, 11, COLOR_TEXT)
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_vbox.add_child(sub_lbl)
		var tier_lbl: Label = _create_label(_get_relic_tier_text(rid), 11, tier_color)
		tier_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_row.add_child(tier_lbl)
		_backpack_reliquary_list_vbox.add_child(r_card)


func get_backpack_category_filter() -> StringName:
	return _backpack_category_filter


func set_backpack_category_filter(category: StringName) -> bool:
	var valid: bool = false
	for f_spec: Dictionary in BACKPACK_CATEGORY_FILTERS:
		if StringName(f_spec.get("id", &"")) == category:
			valid = true
			break
	if not valid:
		return false
	_backpack_category_filter = category
	if is_backpack_modal_open():
		_refresh_backpack_modal()
	return true


func get_filtered_backpack_cards(category_override: StringName = &"") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		return result
	var raw_cards: Variant = _game_state.call("get_cards")
	if not (raw_cards is Array):
		return result
	var target_cat: StringName = category_override if not category_override.is_empty() else _backpack_category_filter
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	var cards: Array = raw_cards as Array
	for i: int in range(cards.size()):
		if not (cards[i] is Dictionary):
			continue
		var card: Dictionary = cards[i] as Dictionary
		var cat: StringName = &"general"
		if foraging_script != null and foraging_script.has_method("get_item_category"):
			cat = StringName(foraging_script.call("get_item_category", card))
		if target_cat == BACKPACK_FILTER_ALL or cat == target_cat:
			result.append({
				"index": i,
				"category": cat,
				"card": card,
			})
	# 위쪽 카테고리 버튼과 같은 순서로, 같은 분류 안에서는 같은 종류끼리 모은다
	var category_order: Array = BACKPACK_CATEGORY_FILTERS.map(func(spec: Dictionary) -> StringName: return StringName(spec["id"]))
	var sort_keys: Dictionary = {}
	for entry: Dictionary in result:
		var card_id: String = str((entry["card"] as Dictionary).get("id", ""))
		sort_keys[entry["index"]] = [category_order.find(entry["category"]), str(ForagingSystem.get_item_definition(card_id).get("kind", "")), card_id, int(entry["index"])]
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return sort_keys[a["index"]] < sort_keys[b["index"]])
	return result


## 같은 물건을 StackLimits의 한도까지 한 묶음으로 센다. splits_by_limit이 false면 한도 없이 모두 합친다.
func get_stacked_backpack_cards(category_override: StringName = &"", splits_by_limit: bool = true) -> Array[Dictionary]:
	var filtered: Array[Dictionary] = get_filtered_backpack_cards(category_override)
	var stacked: Array[Dictionary] = []
	var key_to_pos: Dictionary = {}
	for entry: Dictionary in filtered:
		var idx: int = int(entry.get("index", 0))
		var card: Dictionary = entry.get("card", {}) as Dictionary
		var cid: String = str(card.get("id", "?")).strip_edges()
		var stack_key: String = cid
		if card.has("durability"):
			stack_key += "|d:%d" % int(card.get("durability", 0))
		if key_to_pos.has(stack_key) and (not splits_by_limit or int(stacked[key_to_pos[stack_key]]["count"]) < StackLimits.get_limit(cid)):
			var pos: int = int(key_to_pos[stack_key])
			var existing: Dictionary = stacked[pos]
			var idx_arr: Array = existing.get("indices", []) as Array
			idx_arr.append(idx)
			existing["indices"] = idx_arr
			existing["count"] = idx_arr.size()
			if card.has("charges"): # 쓰던 것부터 쓰고, 묶음에는 남은 횟수의 합을 보여 준다
				var pile: Dictionary = existing["card"]
				if int(card["charges"]) < int(existing["least_charges"]):
					existing["least_charges"] = int(card["charges"])
					existing["primary_index"] = idx
				pile["charges"] = int(pile["charges"]) + int(card["charges"])
				pile["max_charges"] = int(pile.get("max_charges", 0)) + int(card.get("max_charges", card["charges"]))
			stacked[pos] = existing
		else:
			key_to_pos[stack_key] = stacked.size()
			stacked.append({
				"stack_key": stack_key,
				"id": cid,
				"category": entry.get("category", &"general"),
				"card": card.duplicate(),
				"primary_index": idx,
				"least_charges": int(card.get("charges", 0)),
				"indices": [idx],
				"count": 1,
			})
	return stacked


## 배낭 카드 더블클릭(또는 즉시 실행): 카드를 선택하고 [사용] 탭이면 즉시 사용한다. 장비는 장착한다.
func activate_backpack_card(card_index: int) -> Dictionary:
	if not select_backpack_card(card_index):
		return {"ok": false, "reason": &"invalid_index"}
	if _backpack_active_tab == BACKPACK_TAB_USE:
		return trigger_backpack_primary_action()
	return {"ok": true, "reason": &"selected_only", "card_index": card_index}


func _on_backpack_filter_pressed(category: StringName) -> void:
	set_backpack_category_filter(category)


func _on_backpack_tile_tapped(is_double: bool, card_index: int) -> void:
	# 폰에서는 두 번 탭이 double_click으로 오지 않는 경우가 있어 같은 카드를 빠르게 다시 누른 것도 함께 본다
	var now: int = Time.get_ticks_msec()
	is_double = is_double or (_last_tapped_card_index == card_index and now - _last_card_tap_msec <= DOUBLE_TAP_MSEC)
	_last_tapped_card_index = -1 if is_double else card_index
	_last_card_tap_msec = now
	if is_double:
		_run_action_once(activate_backpack_card.bind(card_index))
	else:
		select_backpack_card(card_index)


## 모든 스크롤 창은 이 함수로 만든다. 조금 떨린 손가락은 누른 것으로 본다.
func _create_scroll() -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.scroll_deadzone = LIST_DRAG_DEADZONE
	return scroll


## 스크롤 목록 안의 카드를 누를 수 있게 한다. 끌면 목록이 움직이고, 제자리에서 떼었을 때만 on_tap(두 번 눌렀는지)을 부른다.
func _connect_list_tap(card: Control, on_tap: Callable) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var press: Dictionary = {}
	card.gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
			return
		var at: Vector2 = card.get_global_transform() * event.position # 목록이 움직이면 카드 안의 위치는 그대로라서 화면 위치로 견준다
		if event.pressed:
			press.assign({"at": at, "is_double": event.double_click})
		elif press.has("at"):
			var is_tap: bool = at.distance_to(press["at"]) <= LIST_DRAG_DEADZONE
			var is_double: bool = press["is_double"]
			press.clear()
			if is_tap:
				on_tap.call(is_double)
	)


func _on_backpack_tab_use_pressed() -> void:
	set_backpack_tab(BACKPACK_TAB_USE)


func _on_backpack_tab_craft_pressed() -> void:
	set_backpack_tab(BACKPACK_TAB_CRAFT)


func _on_backpack_tab_dismantle_pressed() -> void:
	set_backpack_tab(BACKPACK_TAB_DISMANTLE)


func _on_backpack_recipe_selected(index: int) -> void:
	if index >= 0 and index < _backpack_recipe_ids.size():
		select_backpack_recipe(_backpack_recipe_ids[index])


func _on_backpack_action_pressed() -> void:
	_run_action_once(trigger_backpack_primary_action)


func _on_backpack_empty_pressed() -> void:
	trigger_empty_selected_container()


func _on_backpack_button_pressed() -> void:
	toggle_backpack_modal()


func _on_backpack_close_pressed() -> void:
	close_backpack_modal()


# ==============================================================================
# GDD [UI-05] 생명 위협 알림: 잠깐 떴다가 저절로 사라진다. 누를 것도, 지도를 막는 것도 없다
# ==============================================================================
func evaluate_critical_danger(vitals_override: Dictionary = {}) -> Dictionary:
	var vitals: Dictionary = vitals_override
	if vitals.is_empty() and _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_vitals"):
		var v: Variant = _game_state.call("get_vitals")
		if v is Dictionary:
			vitals = v as Dictionary

	var reasons: Array[Dictionary] = []
	if int(vitals.get("hp", 100)) <= 0:
		return {"is_critical": false, "reasons": reasons}

	var max_stress: float = float(vitals.get("max_stress", 100))
	var body_temp: float = float(vitals.get("body_temp", 36.5))
	# 상단 숫자가 붉어지는 지점과 같은 기준으로 알린다
	for spec: Array in [
		["hp", float(vitals.get("hp", 100)), float(vitals.get("max_hp", 100)), "많이 다쳤어요. 치료가 필요해요."],
		["hunger", float(vitals.get("hunger", 100)), float(vitals.get("max_hunger", 100)), "배가 많이 고파요. 먹을 것을 찾아볼까요?"],
		["thirst", float(vitals.get("thirst", 100)), float(vitals.get("max_thirst", 100)), "목이 많이 말라요. 물을 마셔 두세요."],
		["stress", max_stress - float(vitals.get("stress", 0)), max_stress, "마음이 많이 지쳤어요. 잠시 숨을 돌려요."],
		["body_temp", body_temp, 0.0, "몸이 많이 차가워요. 불을 쬐어 주세요." if body_temp < 36.5 else "열이 높아요. 몸을 식히고 쉬어 주세요."],
	]:
		var level: int = _rate_vital(spec[0], spec[1], spec[2])
		if level > 0:
			reasons.append({"key": spec[0], "level": level, "text": spec[3]})
	return {"is_critical": not reasons.is_empty(), "reasons": reasons}


func is_death_warning_visible() -> bool:
	return _death_warning_panel != null and is_instance_valid(_death_warning_panel) and _death_warning_panel.visible


## 같은 위험은 하루에 한 번만 알리고, 더 나빠져 위험 단계가 되면 한 번 더 알린다. 창이나 전투가 떠 있으면 미뤘다가 모두 닫힌 뒤에 알린다.
func check_and_show_death_warning(force: bool = false) -> bool:
	if not _ui_built or _root_control == null:
		return false
	var eval_res: Dictionary = evaluate_critical_danger()
	if not bool(eval_res["is_critical"]):
		_death_warning_acks.clear()
		dismiss_death_warning()
		return false
	var today: int = int(_game_state.get("day")) if _game_state != null and is_instance_valid(_game_state) else 0
	var is_known: bool = (eval_res["reasons"] as Array).all(func(reason: Dictionary) -> bool: return _death_warning_acks.get(reason["key"], []) >= [today, reason["level"]])
	if not force and (is_known or _is_notice_blocked()):
		return false
	for reason: Dictionary in eval_res["reasons"]:
		if not _death_warning_acks.get(reason["key"], []) >= [today, reason["level"]]: # 회복해도 이미 알린 단계는 기억한다
			_death_warning_acks[reason["key"]] = [today, reason["level"]]
	_show_death_warning(eval_res["reasons"] as Array)
	return true


func dismiss_death_warning() -> void:
	if _death_warning_tween != null:
		_death_warning_tween.kill()
		_death_warning_tween = null
	if is_death_warning_visible():
		_death_warning_panel.visible = false


func _show_death_warning(reasons: Array) -> void:
	if _death_warning_panel == null:
		_death_warning_panel = PanelContainer.new()
		_death_warning_panel.name = "DeathWarningToast"
		_death_warning_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_death_warning_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new()) # 바탕은 위험마다 색이 다른 줄이 맡는다
		_root_control.add_child(_death_warning_panel)
		_death_warning_list = VBoxContainer.new()
		_death_warning_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_death_warning_list.add_theme_constant_override("separation", 6)
		_death_warning_panel.add_child(_death_warning_list)
	for old: Node in _death_warning_list.get_children():
		old.free()
	for reason: Dictionary in reasons:
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		row.add_child(_create_icon_rect(_get_vital_icon(str(reason["key"])), 38.0))
		var label: Label = _create_kit_label(str(reason["text"]), 20, COLOR_TEXT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		var colors: Array = DANGER_COLORS[str(reason["key"])]
		var card: PanelContainer = PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(colors[0], colors[1], 3, 12, 18.0, 8.0))
		card.add_child(row)
		_death_warning_list.add_child(card)
	_death_warning_panel.move_to_front()
	_layout_death_warning()
	_death_warning_panel.visible = true
	if _death_warning_tween != null:
		_death_warning_tween.kill()
		_death_warning_tween = null
	_death_warning_panel.modulate.a = 1.0
	if is_inside_tree():
		_death_warning_panel.modulate.a = 0.0
		_death_warning_tween = create_tween()
		_death_warning_tween.tween_property(_death_warning_panel, "modulate:a", 1.0, 0.35)
		_death_warning_tween.tween_interval(DEATH_WARNING_SECONDS)
		_death_warning_tween.tween_property(_death_warning_panel, "modulate:a", 0.0, 0.6)
		_death_warning_tween.tween_callback(func() -> void: _death_warning_panel.visible = false)


## 상단 바 바로 아래 가운데.
func _layout_death_warning() -> void:
	var width: float = float(_last_responsive_metrics["death_warning_width"])
	_death_warning_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_death_warning_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death_warning_panel.custom_minimum_size = Vector2(width, 0.0)
	_death_warning_panel.offset_left = -width * 0.5
	_death_warning_panel.offset_right = width * 0.5
	_death_warning_panel.offset_top = _get_clean_side_panel_top()
	_death_warning_panel.offset_bottom = _death_warning_panel.offset_top


func _get_vital_icon(key: String) -> Texture2D:
	for spec: Dictionary in RIBBON_VITALS:
		if spec["key"] == key:
			var icon: String = str(spec["icon"])
			return _load_cached_item_texture(icon) if icon.begins_with("res://") else _get_hud_icon(icon)
	return null


func _on_wash_pressed() -> void:
	var res: Dictionary = trigger_wash()
	if bool(res.get("ok", false)):
		_show_action_result_feedback(_get_action_name("wash"), true, _tr("ui.action.wash_done", "감염 %d→%d (AP-%d)", [int(res.get("infection_before", 0)), int(res.get("infection_after", 0)), int(res.get("ap_cost", 1))]))
	else:
		_show_action_result_feedback(_get_action_name("wash"), false, _format_survival_block_reason(StringName(res.get("reason", &""))))


func _on_collect_water_pressed() -> void:
	var res: Dictionary = trigger_collect_water()
	if bool(res.get("ok", false)):
		var card_d: Dictionary = res.get("card", {}) as Dictionary
		_show_action_result_feedback(_get_action_name("collect_water"), true, _tr("ui.action.gained", "%s 획득 (AP-%d)", [_get_item_display_name(card_d, true), int(res.get("ap_cost", 1))]))
	else:
		_show_action_result_feedback(_get_action_name("collect_water"), false, _format_survival_block_reason(StringName(res.get("reason", &""))))


func _on_campfire_pressed() -> void:
	var res: Dictionary = trigger_use_campfire()
	if bool(res.get("ok", false)):
		_show_action_result_feedback(_get_action_name("campfire"), true, _tr("ui.action.campfire_done", "체온 %.1f→%.1f℃ (AP-%d)", [float(res.get("body_temp_before", 36.5)), float(res.get("body_temp_after", 36.5)), int(res.get("ap_cost", 1))]))
	else:
		_show_action_result_feedback(_get_action_name("campfire"), false, _format_survival_block_reason(StringName(res.get("reason", &""))))


# ==============================================================================
# GDD v0.3: 전리품 [획득] / [취소] 다이얼로그 (get_card_limit() 한도 제어)
# ==============================================================================
func has_pending_loot_offer() -> bool:
	return not _pending_loot_offer.is_empty()


func is_loot_dialog_visible() -> bool:
	return _loot_modal_layer != null and is_instance_valid(_loot_modal_layer) and _loot_modal_layer.visible


func toggle_loot_item_selection(item_id: String) -> bool:
	var cid: String = item_id.strip_edges()
	if cid.is_empty() or _pending_loot_offer.is_empty():
		return false
	var cur_selected: bool = bool(_loot_selected_item_ids.get(cid, true))
	_loot_selected_item_ids[cid] = not cur_selected
	_refresh_loot_dialog()
	return bool(_loot_selected_item_ids[cid])


func is_loot_item_selected(item_id: String) -> bool:
	return bool(_loot_selected_item_ids.get(item_id.strip_edges(), true))


func format_stacked_loot_items(cards: Array) -> Array[Dictionary]:
	var order: Array[String] = []
	var counts: Dictionary = {}
	var sample_cards: Dictionary = {}
	for item: Variant in cards:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var cid: String = str(d.get("id", "?")).strip_edges()
		if cid.is_empty():
			cid = "?"
		var qty: int = maxi(1, int(d.get("count", d.get("quantity", 1))))
		if not counts.has(cid):
			order.append(cid)
			counts[cid] = 0
			sample_cards[cid] = d
		counts[cid] = int(counts[cid]) + qty
	var out: Array[Dictionary] = []
	for cid: String in order:
		var qty: int = int(counts[cid])
		var sample: Dictionary = sample_cards[cid] as Dictionary
		var disp_name: String = _get_item_display_name(sample, false)
		out.append({
			"id": cid,
			"label": disp_name,
			"count": qty,
			"display": "%s x%d" % [disp_name, qty],
		})
	return out


func get_selected_maintenance() -> StringName:
	return MAINTENANCE_IDS[_selected_maintenance_index] if _selected_maintenance_index >= 0 else &""


## 전투 후 정비를 고른다. 같은 것을 다시 누르면 선택을 푼다.
func select_maintenance(index: int) -> bool:
	if not bool(_pending_loot_offer.get("has_maintenance", false)) or index < 0 or index >= MAINTENANCE_IDS.size():
		return false
	_selected_maintenance_index = -1 if _selected_maintenance_index == index else index
	_refresh_loot_dialog()
	return true


func _get_maintenance_name(id: StringName) -> String:
	return _tr("ui.maintenance.%s" % id, String(id))


## 수리할 장비가 있으면 내구도, 없으면 재료로 바뀌므로 지금 받을 효과를 그대로 적는다.
func _get_maintenance_description(id: StringName) -> String:
	var text: String = _get_maintenance_effect_text(id)
	return text + " · " + _tr("ui.maintenance.magnet", "장비 내구도 +%d", [_get_magnet_repair(id)]) if _get_magnet_repair(id) > 0 else text


## 유물(자석 접시): 장비 손질이 아닌 정비를 골라도 장비를 조금 고친다. 고칠 장비가 없으면 0.
func _get_magnet_repair(id: StringName) -> int:
	if id == MAINTENANCE_SALVAGE or _game_state == null or (_game_state.call("get_repair_target") as Dictionary).is_empty():
		return 0
	return int(_game_state.call("get_relic_effect", "salvage_extra"))


func _get_maintenance_effect_text(id: StringName) -> String:
	match id:
		MAINTENANCE_COVER_TRACKS:
			return _tr("ui.maintenance.cover_tracks.desc", "흔적 -%d · 추적 따돌림 · 밤 기습 -%d%%", [MAINTENANCE_TRACES, int(GameStateScript.EFFECT_NIGHT_AMBUSH_AVOID_PCT[String(id)])])
		MAINTENANCE_FIRST_AID:
			return _tr("ui.maintenance.first_aid.desc", "체력 +%d", [MAINTENANCE_HP])
	var target: Dictionary = _game_state.call("get_repair_target") as Dictionary if _game_state != null else {}
	if target.is_empty():
		return _tr("ui.maintenance.salvage.material", "%s +1", [_get_item_display_name({"id": MAINTENANCE_MATERIAL_ID}, false)])
	return _tr("ui.maintenance.salvage.repair", "%s 내구도 +%d (%d/%d)", [_get_item_display_name(target["card"], false), MAINTENANCE_DURABILITY, int(target["left"]), int(target["max"])])


## 고른 정비를 적용하고 기록을 남긴다. 고르지 않았으면 빈 이름을 돌려준다.
func _apply_selected_maintenance() -> StringName:
	var id: StringName = get_selected_maintenance()
	if id.is_empty():
		return id
	var detail: String = _get_maintenance_description(id)
	if _get_magnet_repair(id) > 0:
		_game_state.call("repair_gear", _get_magnet_repair(id))
	match id:
		MAINTENANCE_COVER_TRACKS:
			if _foraging_system != null:
				_foraging_system.call("decay_traces", MAINTENANCE_TRACES)
			var grid: Variant = _resolve_active_hex_grid()
			if grid != null:
				grid.call("clear_player_trail", MAINTENANCE_TRAIL_RADIUS)
			_game_state.call("add_active_effect", String(id), "흔적 지움", &"buff", 1, "오늘 밤 적의 기습 위험 -20%")
		MAINTENANCE_FIRST_AID:
			_game_state.call("apply_vital_deltas", MAINTENANCE_HP)
		MAINTENANCE_SALVAGE:
			if (_game_state.call("repair_gear", MAINTENANCE_DURABILITY) as Dictionary).is_empty() and not bool(_game_state.call("add_card", {"id": MAINTENANCE_MATERIAL_ID})):
				detail = _tr("ui.maintenance.bag_full", "가방이 가득 차 재료를 담지 못했습니다")
	_append_log("정비", "%s: %s" % [_get_maintenance_name(id), detail], COLOR_OK)
	return id


func present_loot_offer(cards: Array, source_label: String = "전리품", has_maintenance: bool = false, note: String = "") -> bool:
	var valid_cards: Array[Dictionary] = []
	for item: Variant in cards:
		if item is Dictionary and not (item as Dictionary).is_empty():
			valid_cards.append((item as Dictionary).duplicate(true))
	if valid_cards.is_empty():
		return false
	if not _is_player_alive() or _is_player_victory():
		return false

	_selected_maintenance_index = -1
	_loot_selected_item_ids.clear()
	for vc: Dictionary in valid_cards:
		var cid: String = str(vc.get("id", "?")).strip_edges()
		if not cid.is_empty():
			_loot_selected_item_ids[cid] = true
	_pending_loot_offer = {
		"source": source_label,
		"cards": valid_cards,
		"has_maintenance": has_maintenance,
		"note": note,
	}
	if not _ui_built:
		return true
	_ensure_loot_dialog()
	if _loot_modal_layer != null:
		_loot_modal_layer.move_to_front()
		_loot_modal_layer.visible = true
	_sync_board_chrome_for_modals()
	_refresh_loot_dialog()
	return true


func accept_loot_offer(allow_overflow: bool = true) -> Dictionary:
	if _pending_loot_offer.is_empty():
		return {"ok": false, "reason": &"no_pending_loot", "added_cards": [], "rejected_cards": []}
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("add_card"):
		return {"ok": false, "reason": &"missing_game_state", "added_cards": [], "rejected_cards": []}

	var source_label: String = str(_pending_loot_offer.get("source", "전리품"))
	var raw_cards_arr: Array = _pending_loot_offer.get("cards", []) as Array
	var cards_arr: Array = []
	for item_v: Variant in raw_cards_arr:
		if not (item_v is Dictionary):
			continue
		var item_d: Dictionary = item_v as Dictionary
		var item_cid: String = str(item_d.get("id", "?")).strip_edges()
		if is_loot_item_selected(item_cid):
			cards_arr.append(item_d.duplicate(true))

	var added: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []

	for item: Variant in cards_arr:
		if not (item is Dictionary):
			continue
		var card: Dictionary = (item as Dictionary).duplicate(true)
		if bool(_game_state.call("add_card", card, allow_overflow)):
			added.append(card)
		else:
			rejected.append(card)

	if added.is_empty() and not rejected.is_empty():
		var card_limit: int = int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40
		_append_log("전리품", "획득 보류: 카드 한도(%d장) 초과 — 정리 후 획득 또는 건너뛰기" % card_limit, COLOR_WARN)
		_refresh_loot_dialog()
		return {
			"ok": false,
			"reason": &"card_limit_exceeded",
			"source": source_label,
			"added_cards": added,
			"rejected_cards": rejected,
			"card_limit": card_limit,
		}

	var maintenance_id: StringName = _apply_selected_maintenance()
	_clear_pending_loot_offer()
	if not added.is_empty():
		_play_sfx(&"sfx_card_draw")
	refresh_from_state()
	var stacked_added: Array[Dictionary] = format_stacked_loot_items(added)
	var added_names: PackedStringArray = PackedStringArray()
	for st: Dictionary in stacked_added:
		added_names.append(str(st.get("display", "")))
	var msg: String = "획득: %s" % (", ".join(added_names) if not added_names.is_empty() else "선택 항목 없음")
	if not rejected.is_empty():
		msg += " (한도 초과 %d장 제외)" % rejected.size()
	_append_log("전리품", msg, COLOR_OK if rejected.is_empty() else COLOR_CAUTION)
	_resume_tile_event()
	return {
		"ok": true,
		"reason": &"",
		"source": source_label,
		"added_cards": added,
		"rejected_cards": rejected,
		"maintenance": maintenance_id,
	}


func cancel_loot_offer() -> Dictionary:
	if _pending_loot_offer.is_empty():
		return {"ok": false, "reason": &"no_pending_loot"}
	var source_label: String = str(_pending_loot_offer.get("source", "전리품"))
	var count: int = (_pending_loot_offer.get("cards", []) as Array).size()
	var maintenance_id: StringName = _apply_selected_maintenance() # 정비는 가방과 상관없으므로 전리품을 두고 가도 적용한다
	_clear_pending_loot_offer()
	refresh_from_state()
	_append_log("전리품", "%s %d장 건너뛰기" % [source_label, count], COLOR_MUTED)
	_resume_tile_event()
	return {"ok": true, "reason": &"", "cancelled_count": count, "maintenance": maintenance_id}


func _clear_pending_loot_offer() -> void:
	_pending_loot_offer.clear()
	_selected_maintenance_index = -1
	if _loot_modal_layer != null and is_instance_valid(_loot_modal_layer):
		_loot_modal_layer.visible = false
	_sync_board_chrome_for_modals()


func _ensure_loot_dialog() -> void:
	if _loot_popup_panel != null or not _ui_built or _root_control == null:
		return

	_loot_modal_layer = CenterContainer.new()
	_loot_modal_layer.name = "LootDialogLayer"
	_loot_modal_layer.anchor_left = 0.0
	_loot_modal_layer.anchor_top = 0.0
	_loot_modal_layer.anchor_right = 1.0
	_loot_modal_layer.anchor_bottom = 1.0
	_loot_modal_layer.offset_top = 64.0
	_loot_modal_layer.offset_bottom = -8.0
	_loot_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_loot_modal_layer.visible = false
	_root_control.add_child(_loot_modal_layer)
	_loot_modal_layer.add_child(_create_dialog_backdrop())

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)

	_loot_popup_panel = PanelContainer.new()
	_loot_popup_panel.name = "LootDialogPanel"
	_loot_popup_panel.custom_minimum_size = Vector2(maxf(940.0, float(m.get("backpack_width", BACKPACK_POPUP_WIDTH)) * 0.94), 0.0)
	_loot_popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_loot_popup_panel.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(12.0, 8.0))
	_loot_modal_layer.add_child(_loot_popup_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_loot_popup_panel.add_child(vbox)

	# 상단 중앙 밝은 우드 타이틀 리본 (LOOT & REWARDS — VICTORY / SCAVENGE)
	var hdr_plaque: PanelContainer = PanelContainer.new()
	hdr_plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_plaque.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND_DEEP, UiThemeB.COLOR_WOOD_DARK, 2, 8, 12.0, 3.0))
	vbox.add_child(hdr_plaque)

	_loot_title_label = Label.new()
	_loot_title_label.text = ""
	_loot_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_title_label.add_theme_font_size_override("font_size", 23)
	_loot_title_label.add_theme_color_override("font_color", Color(0.20, 0.12, 0.06, 1.0))
	hdr_plaque.add_child(_loot_title_label)
	_add_corner_close_button(hdr_plaque, _on_loot_cancel_pressed, "건너뛰기 (남은 전리품 포기)")

	# 본문 단일 양피지 페이지 카드
	var page_card: PanelContainer = PanelContainer.new()
	page_card.name = "LootPageCard"
	page_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 10, 14.0, 8.0))
	vbox.add_child(page_card)

	var page_vbox: VBoxContainer = VBoxContainer.new()
	page_vbox.add_theme_constant_override("separation", 7)
	page_card.add_child(page_vbox)

	var sub_hdr: Label = Label.new()
	_bind_tr(sub_hdr, "ui.loot.sub", "수색 완료 · 가방에 담을 물품을 고르세요")
	sub_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_hdr.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	sub_hdr.add_theme_color_override("font_color", COLOR_MUTED)
	page_vbox.add_child(sub_hdr)

	# 가로 화면은 왼쪽 발견한 물품, 오른쪽 전투 후 정비로 나란히 둔다
	_loot_columns = BoxContainer.new()
	_loot_columns.name = "LootColumns"
	_loot_columns.add_theme_constant_override("separation", 10)
	page_vbox.add_child(_loot_columns)

	# 1) FOUND ITEMS (발견된 물품) 섹션 카드
	var loot_card: PanelContainer = PanelContainer.new()
	loot_card.name = "LootStackedItemsCard"
	loot_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND.lightened(0.03), UiThemeB.COLOR_SAND_DEEP.darkened(0.14), 1, 10, 12.0, 8.0))
	loot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loot_columns.add_child(loot_card)

	var loot_card_vbox: VBoxContainer = VBoxContainer.new()
	loot_card_vbox.add_theme_constant_override("separation", 6)
	loot_card.add_child(loot_card_vbox)

	var found_title: Label = Label.new()
	_bind_tr(found_title, "ui.loot.found", "발견한 물품")
	found_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	found_title.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	found_title.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)

	var found_hdr_row: HBoxContainer = HBoxContainer.new()
	found_hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	found_hdr_row.add_theme_constant_override("separation", 10)
	loot_card_vbox.add_child(found_hdr_row)
	found_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	found_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	found_hdr_row.add_child(found_title)

	var cap_prefix: Label = Label.new()
	_bind_tr(cap_prefix, "ui.loot.capacity", "가방")
	cap_prefix.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	cap_prefix.add_theme_color_override("font_color", COLOR_MUTED)
	found_hdr_row.add_child(cap_prefix)

	_loot_weight_label = Label.new()
	_loot_weight_label.text = ""
	_loot_weight_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_loot_weight_label.add_theme_color_override("font_color", COLOR_OK)
	found_hdr_row.add_child(_loot_weight_label)

	_loot_weight_bar = ProgressBar.new()
	_loot_weight_bar.min_value = 0.0
	_loot_weight_bar.max_value = 40.0
	_loot_weight_bar.value = 0.0
	_loot_weight_bar.show_percentage = false
	_loot_weight_bar.custom_minimum_size = Vector2(90.0, 12.0)
	_loot_weight_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_loot_weight_bar.add_theme_stylebox_override("background", UiThemeB.create_bar_bg_style())
	_loot_weight_bar.add_theme_stylebox_override("fill", UiThemeB.create_bar_fill_style(COLOR_OK))
	found_hdr_row.add_child(_loot_weight_bar)

	_loot_items_row = HFlowContainer.new()
	_loot_items_row.name = "LootFoundItemCardsRow"
	_loot_items_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_loot_items_row.add_theme_constant_override("h_separation", 8)
	_loot_items_row.add_theme_constant_override("v_separation", 6)
	_loot_items_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loot_items_scroll = _create_scroll()
	_loot_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_loot_items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	loot_card_vbox.add_child(_loot_items_scroll)
	_loot_items_scroll.add_child(_loot_items_row)

	# 기존 스모크 테스트 호환용 요약 라벨 (숨김 유지하되 xN 문자열 최신 갱신)
	_loot_body_label = Label.new()
	_loot_body_label.visible = false
	loot_card_vbox.add_child(_loot_body_label)
	_loot_note_label = Label.new()
	_loot_note_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_loot_note_label.add_theme_color_override("font_color", COLOR_CAUTION)
	_loot_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loot_card_vbox.add_child(_loot_note_label)

	# 2) 전투 후 정비 (택 1 · AP 0): 전투 보상일 때만 보인다
	_maintenance_box = PanelContainer.new()
	_maintenance_box.name = "LootMaintenanceBox"
	_maintenance_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND.lightened(0.03), UiThemeB.COLOR_SAND_DEEP.darkened(0.14), 1, 10, 12.0, 8.0))
	_loot_columns.add_child(_maintenance_box)

	var maintenance_vbox: VBoxContainer = VBoxContainer.new()
	maintenance_vbox.add_theme_constant_override("separation", 5)
	_maintenance_box.add_child(maintenance_vbox)

	for spec: Array in [["ui.maintenance.title", "전투 후 정비 (택 1 · AP 0)", UiThemeB.COLOR_WOOD_DARK], ["ui.maintenance.sub", "가방 칸을 쓰지 않고 바로 적용됩니다", COLOR_MUTED]]:
		var heading: Label = Label.new()
		_bind_tr(heading, spec[0], spec[1])
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		heading.add_theme_color_override("font_color", spec[2])
		maintenance_vbox.add_child(heading)

	_maintenance_row = HBoxContainer.new()
	_maintenance_row.name = "LootMaintenanceRow"
	_maintenance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_maintenance_row.add_theme_constant_override("separation", 10)
	maintenance_vbox.add_child(_maintenance_row)

	_loot_capacity_label = Label.new()
	_loot_capacity_label.text = ""
	_loot_capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_capacity_label.clip_text = true
	_loot_capacity_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_loot_capacity_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_loot_capacity_label.add_theme_color_override("font_color", COLOR_OK)
	page_vbox.add_child(_loot_capacity_label)

	# 3) 최하단 중앙 2버튼 행 (좌: SKIP / CONTINUE | 우: 🎒 TAKE ALL TO BACKPACK)
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	_loot_cancel_button = _create_button("", _on_loot_cancel_pressed)
	_bind_tr(_loot_cancel_button, "ui.loot.skip", "건너뛰기")
	_loot_cancel_button.name = "LootSkipButton"
	_loot_cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_loot_cancel_button.custom_minimum_size = Vector2(240.0, 50.0)
	UiThemeB.apply_button_theme(_loot_cancel_button, &"secondary")
	btn_row.add_child(_loot_cancel_button)

	_loot_accept_button = _create_button("", _on_loot_accept_pressed)
	_bind_tr(_loot_accept_button, "ui.loot.take_all", "🎒  모두 가방에 담기")
	_loot_accept_button.name = "LootTakeAllButton"
	_loot_accept_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_loot_accept_button.custom_minimum_size = Vector2(320.0, 50.0)
	UiThemeB.apply_button_theme(_loot_accept_button, &"menu_gold")
	btn_row.add_child(_loot_accept_button)
	apply_responsive_layout()


func _refresh_loot_dialog() -> void:
	if _loot_popup_panel == null or _pending_loot_offer.is_empty():
		return
	var source_label: String = str(_pending_loot_offer.get("source", "전리품"))
	var cards_arr: Array = _pending_loot_offer.get("cards", []) as Array
	var stacked_items: Array[Dictionary] = format_stacked_loot_items(cards_arr)
	var lines: PackedStringArray = PackedStringArray()
	var selected_item_count: int = 0
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if _loot_items_row != null:
		_clear_container_children(_loot_items_row)
		_loot_item_toggle_buttons.clear()
	for st: Dictionary in stacked_items:
		var cid: String = str(st.get("id", "?"))
		var qty: int = int(st.get("count", 1))
		var is_sel_item: bool = is_loot_item_selected(cid)
		if is_sel_item:
			selected_item_count += qty
		var disp_str: String = str(st.get("display", ""))
		var item_name_only: String = _get_item_display_name({"id": cid}, false)
		lines.append("%s %s" % ["✓" if is_sel_item else "+", disp_str])
		if _loot_items_row != null:
			var card_p: PanelContainer = PanelContainer.new()
			card_p.name = "LootItemCard_%s" % cid
			card_p.custom_minimum_size = Vector2(320.0, 74.0)
			card_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			card_p.add_theme_stylebox_override(
				"panel",
				UiThemeB.create_panel_style(
					UiThemeB.COLOR_GOLD_SOFT if is_sel_item else Color(0.99, 0.98, 0.95, 1.0),
					UiThemeB.COLOR_GOLD_DARK if is_sel_item else UiThemeB.COLOR_SAND_DEEP.darkened(0.14),
					2 if is_sel_item else 1,
					8,
					6.0,
					4.0
				)
			)
			var captured_cid: String = cid
			_connect_list_tap(card_p, func(_is_double: bool) -> void: toggle_loot_item_selection(captured_cid))
			_loot_items_row.add_child(card_p)

			var ihb: HBoxContainer = HBoxContainer.new()
			ihb.add_theme_constant_override("separation", 6)
			ihb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_p.add_child(ihb)

			var art_frame: PanelContainer = PanelContainer.new()
			art_frame.custom_minimum_size = Vector2(60.0, 60.0)
			art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art_frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_SAND_DEEP, 1, 6, 2.0, 2.0))
			ihb.add_child(art_frame)

			var it_tex: Texture2D = _get_item_art_texture({"id": cid})
			if it_tex != null:
				var ir: TextureRect = TextureRect.new()
				ir.texture = it_tex
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
				art_frame.add_child(ir)

			var txt_v: VBoxContainer = VBoxContainer.new()
			txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			txt_v.alignment = BoxContainer.ALIGNMENT_CENTER
			txt_v.add_theme_constant_override("separation", 1)
			txt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ihb.add_child(txt_v)

			var nl: Label = Label.new()
			nl.text = item_name_only if qty <= 1 else "%s ×%d" % [item_name_only, qty]
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.add_theme_font_size_override("font_size", 20)
			nl.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			txt_v.add_child(nl)

			var sl: Label = Label.new()
			var raw_eff: String = _get_item_short_description(cid)
			sl.text = raw_eff if not raw_eff.is_empty() else _get_category_display_label(ForagingSystem.get_item_category({"id": cid}))
			sl.clip_text = true
			sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
			sl.add_theme_color_override("font_color", COLOR_MUTED)
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			txt_v.add_child(sl)

			var chk_btn: Button = Button.new()
			chk_btn.name = "LootItemToggle_%s" % cid
			chk_btn.text = "✓" if is_sel_item else "+"
			chk_btn.custom_minimum_size = Vector2(46.0, 46.0)
			chk_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chk_btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
			UiThemeB.apply_button_theme(chk_btn, &"gold" if is_sel_item else &"secondary")
			chk_btn.pressed.connect(func(): toggle_loot_item_selection(captured_cid))
			ihb.add_child(chk_btn)
			_loot_item_toggle_buttons[cid] = chk_btn

	_loot_note_label.text = str(_pending_loot_offer.get("note", ""))
	_loot_note_label.visible = not _loot_note_label.text.is_empty()
	if _loot_weight_label != null and _loot_weight_bar != null and _game_state != null and is_instance_valid(_game_state):
		var cur_lc: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
		var max_lc: int = maxi(1, int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40)
		var l_ratio: float = float(cur_lc) / float(max_lc)
		var l_color: Color = COLOR_WARN if cur_lc > max_lc else (COLOR_CAUTION if l_ratio >= 0.75 else COLOR_OK)
		_loot_weight_label.text = _tr("ui.loot.cards", "%d / %d장", [cur_lc, max_lc])
		_loot_weight_label.add_theme_color_override("font_color", l_color)
		_loot_weight_bar.max_value = float(max_lc)
		_loot_weight_bar.value = clampf(float(cur_lc), 0.0, float(max_lc))
		_loot_weight_bar.add_theme_stylebox_override("fill", UiThemeB.create_bar_fill_style(l_color))

	var has_maintenance: bool = bool(_pending_loot_offer.get("has_maintenance", false))
	_maintenance_box.visible = has_maintenance
	_clear_container_children(_maintenance_row)
	_maintenance_buttons.clear()
	for idx: int in range(MAINTENANCE_IDS.size() if has_maintenance else 0):
		var id: StringName = MAINTENANCE_IDS[idx]
		var is_sel: bool = idx == _selected_maintenance_index
		var d_name: String = _get_maintenance_name(id)
		var d_sub: String = _get_maintenance_description(id)

		var d_card: PanelContainer = PanelContainer.new()
		d_card.name = "MaintenanceCard_%d" % idx
		d_card.custom_minimum_size = Vector2(204.0, 262.0)
		d_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		d_card.add_theme_stylebox_override(
			"panel",
			UiThemeB.create_panel_style(
				UiThemeB.COLOR_GOLD_SOFT if is_sel else Color(0.99, 0.98, 0.94, 1.0),
				UiThemeB.COLOR_GOLD_DARK if is_sel else UiThemeB.COLOR_SAND_DEEP.darkened(0.18),
				3 if is_sel else 1,
				10,
				9.0,
				6.0
			)
		)
		var captured_idx: int = idx
		d_card.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				select_maintenance(captured_idx)
		)
		_maintenance_row.add_child(d_card)

		var dv: VBoxContainer = VBoxContainer.new()
		dv.alignment = BoxContainer.ALIGNMENT_CENTER
		dv.add_theme_constant_override("separation", 3)
		dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d_card.add_child(dv)

		var tag_l: Label = Label.new()
		tag_l.text = "★ %s · %s" % [["A", "B", "C"][idx], _tr("ui.loot.selected", "선택됨")] if is_sel else ["A", "B", "C"][idx]
		tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_l.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		tag_l.add_theme_color_override("font_color", UiThemeB.COLOR_GOLD_DARK if is_sel else COLOR_MUTED)
		tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(tag_l)

		var dart_box: PanelContainer = PanelContainer.new()
		dart_box.custom_minimum_size = Vector2(0.0, 84.0)
		dart_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dart_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_GOLD if is_sel else UiThemeB.COLOR_SAND_DEEP, 1, 6, 4.0, 4.0))
		dv.add_child(dart_box)

		var d_tex: Texture2D = _load_cached_item_texture("res://art/ui/maintenance/%s.png" % id)
		if d_tex != null:
			var dr: TextureRect = TextureRect.new()
			dr.texture = d_tex
			dr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dart_box.add_child(dr)

		var dname_l: Label = Label.new()
		dname_l.text = d_name
		dname_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dname_l.clip_text = true
		dname_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dname_l.add_theme_font_size_override("font_size", 20)
		dname_l.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
		dname_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(dname_l)

		var dsub_l: Label = Label.new()
		dsub_l.text = d_sub
		dsub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dsub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dsub_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dsub_l.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		dsub_l.add_theme_color_override("font_color", COLOR_TEXT)
		dsub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(dsub_l)

		var btn: Button = Button.new()
		btn.name = "MaintenanceButton_%d" % idx
		btn.text = "✓ " + _tr("ui.loot.selected", "선택됨") if is_sel else _tr("ui.maintenance.choose", "선택")
		btn.custom_minimum_size = Vector2(0.0, 44.0)
		btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		UiThemeB.apply_button_theme(btn, &"gold" if is_sel else &"secondary")
		btn.pressed.connect(func(): select_maintenance(captured_idx))
		dv.add_child(btn)
		_maintenance_buttons.append(btn)

	var gives_material: bool = get_selected_maintenance() == MAINTENANCE_SALVAGE and (_game_state.call("get_repair_target") as Dictionary).is_empty()
	var cur_count: int = int(_game_state.call("get_card_count")) if (_game_state != null and _game_state.has_method("get_card_count")) else 0
	var card_limit: int = int(_game_state.call("get_card_limit")) if (_game_state != null and _game_state.has_method("get_card_limit")) else 40
	var add_total: int = selected_item_count + (1 if gives_material else 0)
	var after_count: int = cur_count + add_total
	var would_exceed: bool = after_count > card_limit

	_loot_title_label.text = _tr("ui.loot.title", "전리품 · %s", [source_label])
	_loot_body_label.text = " · ".join(lines)
	if would_exceed:
		_loot_popup_panel.add_theme_stylebox_override("panel", UiThemeB.create_popup_style(COLOR_WARN))
		_loot_capacity_label.text = _tr("ui.loot.over", "[!] 한도 초과 (%d + %d > %d장) · 모두 담기지만 줄일 때까지 이동 불가", [cur_count, add_total, card_limit])
		_loot_capacity_label.add_theme_color_override("font_color", COLOR_WARN)
	else:
		_loot_popup_panel.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(12.0, 8.0))
		_loot_capacity_label.text = _tr("ui.loot.after", "가방: %d → %d / %d장", [cur_count, after_count, card_limit])
		if has_maintenance:
			var picked: String = _tr("ui.maintenance.tap", "정비를 하나 고르세요") if get_selected_maintenance().is_empty() else _tr("ui.loot.selected_name", "선택: %s", [_get_maintenance_name(get_selected_maintenance())])
			_loot_capacity_label.text = "%s  |  %s" % [picked, _loot_capacity_label.text]
		_loot_capacity_label.add_theme_color_override("font_color", COLOR_OK)


func _on_loot_accept_pressed() -> void:
	accept_loot_offer()


func _on_loot_cancel_pressed() -> void:
	cancel_loot_offer()


func _on_save_mode_pressed() -> void:
	trigger_toggle_save_mode()


func _on_save_mode_changed(_mode: StringName) -> void:
	_update_save_mode_display()


func _is_endless_game_mode() -> bool:
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("is_endless_mode"):
		return bool(_game_state.call("is_endless_mode"))
	return false


func trigger_toggle_game_mode() -> StringName:
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("set_game_mode"):
		return &"survival_days"
	if not _is_player_alive() or _is_player_victory() or has_pending_map_event():
		return StringName(_game_state.call("get_game_mode")) if _game_state.has_method("get_game_mode") else &"survival_days"
	var next_mode: StringName = &"endless_ending" if not _is_endless_game_mode() else &"survival_days"
	if bool(_game_state.call("set_game_mode", next_mode)):
		_update_game_mode_display()
		if _game_state.get("day") != null:
			_update_day_display(int(_game_state.get("day")))
		var label_str: String = "무한 엔딩" if next_mode == &"endless_ending" else "%d일 생존" % _get_target_survival_days()
		_append_log("규칙", "게임 모드 전환: %s" % label_str, COLOR_CAUTION if next_mode == &"endless_ending" else COLOR_OK)
	return next_mode


func _on_game_mode_pressed() -> void:
	trigger_toggle_game_mode()


func _on_game_mode_changed(_mode: StringName) -> void:
	_update_game_mode_display()
	if _game_state != null and is_instance_valid(_game_state) and _game_state.get("day") != null:
		_update_day_display(int(_game_state.get("day")))


func _update_game_mode_display() -> void:
	if not _ui_built or _game_mode_button == null:
		return
	if _is_endless_game_mode():
		_game_mode_button.text = _tr("ui.mode.rule_endless", "규칙: 무한 엔딩")
		_game_mode_button.tooltip_text = "일수 제한 없음 · 특수 엔딩 조건 달성 시 승리"
		_game_mode_button.add_theme_color_override("font_color", COLOR_CAUTION)
	else:
		var target_days: int = _get_target_survival_days()
		_game_mode_button.text = _tr("ui.mode.rule_days", "규칙: %d일", [target_days])
		_game_mode_button.tooltip_text = "%d일 목표 생존 모드 (난이도: %s)" % [target_days, _get_difficulty_label()]
		_game_mode_button.add_theme_color_override("font_color", COLOR_OK)


func _update_save_mode_display() -> void:
	if not _ui_built or _save_mode_button == null:
		return
	var mode: StringName = _get_current_save_mode()
	if mode == &"ironman":
		_save_mode_button.text = _tr("ui.mode.ironman", "모드: 철인")
		_save_mode_button.tooltip_text = _tr("ui.mode.ironman_desc", "행동·이벤트 완료마다 자동 저장")
		_save_mode_button.add_theme_color_override("font_color", COLOR_CAUTION)
	else:
		_save_mode_button.text = _tr("ui.mode.normal", "모드: 일반")
		_save_mode_button.tooltip_text = _tr("ui.mode.normal_desc", "수면 시 자동 저장 · 로드 시 수면 좌표 복귀")
		_save_mode_button.add_theme_color_override("font_color", COLOR_OK)


# ==============================================================================
# 시안 B Phase 2: 수동 전투 UI (DEFEND 제외, ATTACK(AP 1) / USE ITEM / FLEE(AP 1),
#                 적 말 타겟팅·명중률·주사위 바, AP 1 소모 / AP 0 시 HP -20)
# ==============================================================================
func is_manual_combat_active() -> bool:
	return _active_combat_session != null and _combat_session_layer != null and is_instance_valid(_combat_session_layer) and _combat_session_layer.visible


func get_active_combat_session() -> RefCounted:
	return _active_combat_session


func start_manual_combat(
	enemy_configs: Array = [],
	triggered_by_noise: bool = false,
	source_text: String = "조우 전투",
	rng_seed: int = -1,
	is_intruding: bool = false,
	is_enemy_turn: bool = false
) -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		return false
	if not _is_player_alive() or _is_player_victory():
		return false
	var session_script: Variant = load(COMBAT_SESSION_SCRIPT_PATH)
	if session_script == null:
		return false

	var cur_day: int = maxi(1, int(_game_state.get("day"))) if _game_state.get("day") != null else 1
	var resolved_enemies: Array = enemy_configs.duplicate(true)
	if resolved_enemies.is_empty():
		var combat_script: Variant = load(DICE_COMBAT_SCRIPT_PATH)
		var picked_preset: StringName = &"zombie"
		if combat_script != null and combat_script.has_method("pick_enemy_preset_for_day"):
			picked_preset = StringName(combat_script.call("pick_enemy_preset_for_day", cur_day, _next_encounter_seq))
		_next_encounter_seq += 1
		resolved_enemies.append({"preset": picked_preset, "day": cur_day})

	# 언덕에 먼저 서 있었으면 첫 공격이 유리하다. 적이 있는 칸으로 들어간 전투(is_intruding)는 제외한다
	var combat_grid: Variant = _resolve_active_hex_grid()
	var is_high_ground: bool = combat_grid != null and not is_intruding and combat_grid.call("get_terrain", _get_current_player_coord()) == HexGrid.TERRAIN_HILL
	var session: Variant = session_script.new(
		{
			"first_attack_bonus": CombatSession.HIGH_GROUND_ATTACK_BONUS if is_high_ground else 0,
			"apply_entry_cost": not is_enemy_turn, # 행동력을 다 쓰고 턴을 끝냈어도 적 턴의 기습에 체력 벌칙을 주지 않는다
		},
		resolved_enemies,
		_game_state,
		rng_seed
	)
	if not (session is RefCounted):
		return false

	_combat_fx.finish_all()
	_active_combat_session = session as RefCounted
	_active_combat_session.set("source_label", source_text)
	_active_combat_session.set("triggered_by_noise", triggered_by_noise)
	_gun_shots.clear()
	_combat_quick_item_open = false
	_combat_log_open = false

	# 조우 즉시 적 도감에 조우 기록 등록
	if _game_state.has_method("record_enemy_intel"):
		var enemies_arr: Array = _active_combat_session.get("enemies") as Array
		for e_v: Variant in enemies_arr:
			if e_v is Dictionary:
				_game_state.call("record_enemy_intel", str((e_v as Dictionary).get("id", "")), false)

	var entry_cost_d: Dictionary = _active_combat_session.call("get_entry_cost_info") as Dictionary if _active_combat_session.has_method("get_entry_cost_info") else {}
	var entry_ap_spent: int = int(entry_cost_d.get("ap_spent", 0))
	var entry_hp_pen: int = int(entry_cost_d.get("hp_penalty", 0))
	var entry_cost_msg: String = "돌입 AP -%d" % entry_ap_spent if entry_ap_spent > 0 else ("AP 부족 강행 HP -%d" % entry_hp_pen if entry_hp_pen > 0 else "주사위 판정")

	close_combat_guide()
	close_backpack_modal()
	close_action_info()
	_clear_action_result_feedback()
	if _ui_built and _root_control != null:
		_ensure_manual_combat_modal()
		if _combat_session_layer != null:
			_combat_session_layer.move_to_front()
			_combat_session_layer.visible = true
		_reset_combat_player_pose()
		_combat_hp_gauge.set_value(int((_active_combat_session.get("player") as Dictionary)["hp"]), int((_active_combat_session.get("player") as Dictionary)["max_hp"]))
		_sync_board_chrome_for_modals()
		_refresh_manual_combat_ui()

	_append_log("전투", "%s 시작 (%d체 · %s)" % [source_text, resolved_enemies.size(), entry_cost_msg], COLOR_WARN)
	if is_intruding and combat_grid != null and combat_grid.call("get_terrain", _get_current_player_coord()) == HexGrid.TERRAIN_HILL and _game_state.has_method("discover_trait"):
		_game_state.call("discover_trait", "hill_late")
	if is_high_ground:
		_append_log("전투", _tr("ui.log.high_ground", "언덕을 먼저 차지해 첫 공격이 +%d 됩니다", [CombatSession.HIGH_GROUND_ATTACK_BONUS]), COLOR_OK)
	if bool(_active_combat_session.call("is_finished")):
		_finalize_manual_combat_session()
	else:
		refresh_from_state()
	return true


func select_combat_target(target_index: int) -> bool:
	if _active_combat_session == null or not _active_combat_session.has_method("select_target"):
		return false
	var ok: bool = bool(_active_combat_session.call("select_target", target_index))
	if ok:
		_refresh_manual_combat_ui()
	return ok


func execute_manual_combat_action(action: StringName, options: Dictionary = {}) -> Dictionary:
	_finish_pre_combat_dice()
	if _active_combat_session == null or not _active_combat_session.has_method("execute_action"):
		return {"ok": false, "reason": &"no_active_combat"}
	var target_index: int = int(_active_combat_session.get("selected_target_index"))
	var shots_before: int = (_active_combat_session.get("gun_shots") as Array).size()
	var report_v: Variant = _active_combat_session.call("execute_action", action, options)
	for level: int in (_active_combat_session.get("gun_shots") as Array).slice(shots_before):
		_note_gun_noise(level)
	if not (report_v is Dictionary):
		return {"ok": false, "reason": &"invalid_combat_report"}
	var report: Dictionary = report_v as Dictionary
	if not bool(report.get("ok", false)):
		_refresh_manual_combat_ui()
		return report
	_finish_first_guide(FirstGuide.FIGHT)

	var dice_d: Dictionary = report.get("dice", {}) as Dictionary
	if StringName(report["action"]) == &"focus":
		_play_sfx(&"sfx_card_use")
		_append_log("전투", _tr("ui.combat.log_focus", "집중: 다음 굴림 +%d", [int(_active_combat_session.call("get_focus_value"))]), COLOR_OK)
	elif bool(report.get("is_reroll", false)):
		_append_log("전투", _tr("ui.combat.log_reroll", "행동력을 써서 다시 굴림"), COLOR_CAUTION)
	if int(dice_d.get("player_die", 0)) > 0:
		_play_sfx(&"sfx_dice_roll")
	elif StringName(report["action"]) == &"use_item":
		_play_sfx(&"sfx_card_use")
	var dice_summary: String = str(dice_d.get("summary", ""))
	if not dice_summary.is_empty():
		var act_color: Color = COLOR_OK if bool(dice_d.get("hit", false)) else COLOR_CAUTION
		_append_log("전투", dice_summary, act_color)

	# 주사위를 굴린 행동은 연출이 끝난 뒤에 전투 창을 새로 그린다. 그전에 그리면 맞기도 전에 적이 쓰러져 보인다.
	# 적의 선공에 쓰러지면 내 주사위는 없지만 맞는 연출은 있다.
	var has_strike: bool = (report.get("events", []) as Array).any(func(event: Dictionary) -> bool: return event.has("hit_die"))
	_is_combat_motion = _can_play_motion() and is_inside_tree() and (has_strike or int(dice_d.get("player_die", 0)) > 0)
	var is_finished: bool = bool(_active_combat_session.call("is_finished"))
	if is_finished:
		_finalize_manual_combat_session()
	else:
		refresh_from_state()
		_refresh_manual_combat_ui()
	_play_combat_fx(report, target_index)
	if is_finished and motion_enabled and not is_motion_locked():
		_is_combat_motion = true # '연출 줄이기'에서도 쓰러진 적을 잠깐 보여 준 뒤 보상 창을 연다
		_hold_motion_lock(COMBAT_END_HOLD_SEC)
	return report


## 총을 쏜 칸과 소음 단계를 적어 둔다. 적은 전투가 끝난 뒤에 듣는다.
func _note_gun_noise(level: int) -> void:
	_gun_shots.append({"level": level, "coord": _get_current_player_coord()})
	_append_log("소음", _tr("ui.noise.log.gun", "총소리가 멀리 퍼졌습니다 (소음 %d단계)", [level]), COLOR_CAUTION)


## 총소리는 한 발마다 따로 판정한다. 들은 적은 총을 쏜 칸으로 오고, 새 적은 전투 한 번에 1체까지만 나타난다.
func _follow_gun_noise() -> void:
	var shots: Array[Dictionary] = _gun_shots
	_gun_shots = []
	if shots.is_empty() or _foraging_system == null or not _is_player_alive():
		return
	var heard: Dictionary = {}
	for shot: Dictionary in shots:
		var report: Dictionary = _foraging_system.call("make_noise", shot["level"], shot["coord"], &"gun", heard.is_empty() or (heard["enemy"] as Dictionary).is_empty(), _game_state)
		var is_new: bool = not (report["enemy"] as Dictionary).is_empty()
		if heard.is_empty() or is_new or ((heard["enemy"] as Dictionary).is_empty() and int(report["level"]) > int(heard["level"])): # 새 적을 부른 소리, 없으면 가장 큰 소리를 알린다
			heard = report
	_report_noise(heard)


func _finalize_manual_combat_session() -> Dictionary:
	if _active_combat_session == null:
		return {}
	var result: Dictionary = _active_combat_session.call("get_result") as Dictionary
	var summary: Dictionary = _active_combat_session.call("apply_to_game_state", _game_state, true, use_loot_confirm_dialog) as Dictionary
	var triggered_noise: bool = bool(_active_combat_session.get("triggered_by_noise"))

	var outcome_val: StringName = StringName(result.get("outcome", &"ongoing"))
	if _foraging_system != null and _foraging_system.has_method("resolve_traces_after_combat") and not _active_combat_session.has_meta("keep_traces"):
		_foraging_system.call("resolve_traces_after_combat", outcome_val)

	# 맵 위 적과 겹쳐서 시작된 전투 후처리: 승리 시 맵에서 적 제거, 도주 시 직전/인접 안전 타일로 후퇴
	if _active_combat_from_map_overlap:
		var map_grid: Variant = _resolve_active_hex_grid()
		if map_grid != null:
			if outcome_val == &"victory":
				if map_grid.has_method("clear_tile_entity"):
					map_grid.call("clear_tile_entity", _active_combat_map_enemy_coord)
				_append_log("전투", "맵의 적(%s)을 처치해 타일이 확보되었습니다." % str(result.get("enemy_name", "적")), COLOR_OK)
			elif outcome_val == &"fled":
				var cur_p: Vector2i = _get_current_player_coord()
				_store_surviving_map_enemies(map_grid, _active_combat_map_enemy_coord)
				var retreat_c: Vector2i = cur_p
				if map_grid.has_method("find_safe_retreat_coord"):
					retreat_c = map_grid.call("find_safe_retreat_coord", cur_p, _active_combat_retreat_coord) as Vector2i
				if retreat_c != cur_p and map_grid.has_method("set_player_coord"):
					map_grid.call("record_witnesses", cur_p, retreat_c)
					map_grid.call("set_player_coord", retreat_c)
					_sync_shelter_from_player_tile()
					_append_log("도주", "안전 타일 (%d, %d)로 후퇴했습니다." % [retreat_c.x, retreat_c.y], COLOR_CAUTION)
			if _hex_map_view != null and is_instance_valid(_hex_map_view):
				_hex_map_view.call("queue_redraw")
			_sync_tile_info_from_map_view()
		_active_combat_from_map_overlap = false
		_active_combat_map_enemy_coord = Vector2i(999999, 999999)
		_active_combat_retreat_coord = Vector2i(999999, 999999)

	_follow_gun_noise()
	if bool(_active_combat_session.call("is_robbed_on_flee")):
		_lose_item_to_robber()
	if outcome_val == &"fled":
		_lose_companion_on_flee()

	for wear_line: String in _get_gear_wear_lines():
		_append_log("장비", wear_line, COLOR_CAUTION)
	if not _get_guilt_line().is_empty():
		_append_log("정신력", _get_guilt_line(), COLOR_CAUTION)

	if _is_turn_ending:
		_turn_encounter["outcome"] = outcome_val
	var enemy_name: String = str(result.get("enemy_name", "적"))
	var enemy_id: String = str(result.get("enemy_id", ""))
	_record_combat_run_stat(result, summary, enemy_name, enemy_id)

	var deferred_rewards: Variant = summary.get("deferred_reward_cards", [])
	if use_loot_confirm_dialog and deferred_rewards is Array and not (deferred_rewards as Array).is_empty():
		present_loot_offer(deferred_rewards as Array, "전투 보상", true, "\n".join(_get_gear_wear_lines() + PackedStringArray([_get_guilt_line()])).strip_edges())

	refresh_from_state()
	_refresh_manual_combat_ui()
	_append_relic_log(summary.get("added_relic", {}))
	_record_run_end_if_dead()
	_handle_ironman_autosave(&"combat")
	return summary


## 약탈자에게서 도망치면 가방에서 아이템 하나를 떨어뜨린다 (장비한 것은 제외).
func _lose_item_to_robber() -> void:
	var card_count: int = int(_game_state.call("get_card_count"))
	if card_count <= 0:
		return
	var lost: Dictionary = _game_state.call("remove_card_at", randi_range(0, card_count - 1)) as Dictionary
	_append_log("도주", _tr("ui.log.robbed", "약탈자에게 %s을(를) 빼앗겼습니다", [_get_item_display_name(lost, false)]), COLOR_WARN)


## 도망치면 살아남은 적이 다친 만큼 체력이 깎인 채 지도에 그대로 남는다.
func _store_surviving_map_enemies(map_grid: Variant, coord: Vector2i) -> void:
	var members: Array[Dictionary] = HexGrid.get_entity_members(map_grid.call("get_hostile_entity_at", coord) as Dictionary)
	var enemies: Array = _active_combat_session.get("enemies") as Array
	var survivors: Array[Dictionary] = []
	for i: int in range(mini(members.size(), enemies.size())):
		var enemy: Dictionary = enemies[i] as Dictionary
		if bool(enemy.get("alive", true)) and int(enemy["hp"]) > 0:
			members[i]["hp_damage"] = maxi(0, int(enemy["max_hp"]) - int(enemy["hp"]))
			survivors.append(members[i])
	map_grid.call("set_tile_entity_members", coord, survivors)


func close_manual_combat(clear_session: bool = true) -> void:
	close_combat_guide()
	if _combat_fx.has_running() or _is_dice_rolling() or _is_combat_motion or _is_pre_combat_dice:
		skip_motion()
	_combat_quick_item_open = false
	if clear_session:
		_active_combat_session = null
		_active_combat_from_map_overlap = false
		_active_combat_map_enemy_coord = Vector2i(999999, 999999)
		_active_combat_retreat_coord = Vector2i(999999, 999999)
	if _combat_session_layer != null and is_instance_valid(_combat_session_layer):
		_combat_session_layer.visible = false
	_sync_combat_screen() # 메인 메뉴에서 불러올 때도 상단 바가 숨은 채 남지 않게 한다
	_sync_board_chrome_for_modals()
	refresh_from_state()



func get_last_enemy_turn_report() -> Dictionary:
	return _last_enemy_turn_report.duplicate(true)


func _spawn_dynamic_map_enemies_on_turn_end(day_val: int) -> Array[Dictionary]:
	var spawned: Array[Dictionary] = []
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid == null or not map_grid.has_method("spawn_dynamic_enemies_for_day"):
		return spawned
	var traces: int = int(_foraging_system.get("traces")) if _foraging_system != null else 0
	var res_v: Variant = map_grid.call("spawn_dynamic_enemies_for_day", day_val, traces, _next_encounter_seq)
	if res_v is Array:
		for item_v: Variant in (res_v as Array):
			if item_v is Dictionary:
				spawned.append((item_v as Dictionary).duplicate(true))
	if not spawned.is_empty():
		_next_encounter_seq += spawned.size()
		var first_s: Dictionary = spawned[0]
		var s_lbl: String = str(first_s.get("label", first_s.get("type", "적")))
		var s_coord: Vector2i = first_s.get("coord", Vector2i.ZERO) as Vector2i
		var extra_s: String = " 외 %d체" % (spawned.size() - 1) if spawned.size() > 1 else ""
		_append_log("위협 출현", "%s (%d,%d)%s 출현" % [s_lbl, s_coord.x, s_coord.y, extra_s], COLOR_WARN)
		if _hex_map_view != null and is_instance_valid(_hex_map_view):
			_hex_map_view.call("queue_redraw")
		_sync_tile_info_from_map_view()
	return spawned


## 조합 탭: 고른 레시피의 재료를 '보유/필요'로 보이고, 소모될 카드는 골드 테두리와 체크로 강조한다.
func _refresh_backpack_materials() -> void:
	_clear_container_children(_backpack_materials_flow)
	var preview: Dictionary = get_backpack_action_preview()
	var needed: Dictionary = {}
	for raw_id: Variant in preview.get("ingredients", []) as Array:
		needed[str(raw_id)] = int(needed.get(str(raw_id), 0)) + 1
	_backpack_materials_label.text = _tr("ui.backpack.materials", "재료 (보유/필요)")
	for card_id: String in needed:
		var have: int = int(_game_state.call("count_cards_by_id", card_id))
		var need: int = int(needed[card_id])
		var is_enough: bool = have >= need

		_backpack_materials_flow.add_child(_create_item_card({
			"name": "Material_%s" % card_id, "card": {"id": card_id}, "width": BACKPACK_MATERIAL_WIDTH,
			"badge": "%d/%d" % [have, need], "selected": is_enough, "dimmed": not is_enough, "warn": not is_enough,
		}))
	if bool(preview.get("needs_campfire", false)): # 재료가 아니라 서 있는 칸의 불
		var is_lit: bool = _is_on_campfire()
		_backpack_materials_flow.add_child(_create_item_card({
			"name": "Material_campfire", "card": {"id": "campfire"}, "width": BACKPACK_MATERIAL_WIDTH,
			"badge": "%d/1" % int(is_lit), "sub": _tr("ui.backpack.this_tile", "이 칸"), "dimmed": not is_lit, "warn": not is_lit,
		}))


func _advance_map_enemies_on_turn_end() -> Dictionary:
	var empty_rep: Dictionary = {"moved": [], "encounters": []}
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid == null or not map_grid.has_method("advance_enemies_turn"):
		return empty_rep
	var avoid_pct: int = int(_game_state.call("get_night_ambush_avoid_pct")) if _game_state.has_method("get_night_ambush_avoid_pct") else 0
	var rep_v: Variant = map_grid.call("advance_enemies_turn", -1, float(avoid_pct) / 100.0)
	if not (rep_v is Dictionary):
		return empty_rep
	var rep: Dictionary = rep_v as Dictionary
	var avoided_arr: Array = rep.get("avoided", []) as Array
	if not avoided_arr.is_empty():
		_append_log("야간 경계", "적 기습 %d건을 막아냈습니다" % avoided_arr.size(), COLOR_OK)
	var moved_arr: Array = rep.get("moved", []) as Array
	if not moved_arr.is_empty():
		var first_mv: Dictionary = moved_arr[0] as Dictionary if moved_arr[0] is Dictionary else {}
		var ent_d: Dictionary = first_mv.get("entity", {}) as Dictionary
		var e_lbl: String = str(ent_d.get("label", ent_d.get("type", "적")))
		var to_c: Vector2i = first_mv.get("to", Vector2i.ZERO) as Vector2i
		var extra_s: String = " 외 %d체" % (moved_arr.size() - 1) if moved_arr.size() > 1 else ""
		_append_log("적 이동", "%s → (%d, %d)%s" % [e_lbl, to_c.x, to_c.y, extra_s], COLOR_CAUTION)
		if _hex_map_view != null and is_instance_valid(_hex_map_view):
			_hex_map_view.call("queue_redraw")
			if _hex_map_view.has_method("animate_enemy_moves"):
				_hex_map_view.call("animate_enemy_moves", moved_arr)
		_sync_tile_info_from_map_view()
	for sunk_v: Variant in rep.get("sunk", []) as Array:
		var sunk: Dictionary = sunk_v as Dictionary
		if int(map_grid.call("get_visibility", sunk["coord"])) == HexGrid.VisibilityState.VISIBLE:
			_append_log("늪", _tr("ui.log.sunk", "%s이(가) 늪에 완전히 가라앉았습니다", [str((sunk["entity"] as Dictionary).get("label", "좀비"))]), COLOR_OK)
	for moved_v: Variant in moved_arr:
		_log_trap_hit((moved_v as Dictionary).get("trap", {}) as Dictionary)
	return rep


## 소리를 듣고 다가오던 적이 덫을 밟았으면 기록하고 흔들리는 모습을 보여 준다.
func _show_approach_trap(map_grid: Variant) -> void:
	var hit: Dictionary = map_grid.get("last_approach_trap") as Dictionary
	if hit.is_empty():
		return
	_log_trap_hit(hit)
	if _hex_map_view != null and is_instance_valid(_hex_map_view):
		_hex_map_view.call("animate_enemy_moves", [{"from": hit["coord"], "to": hit["coord"], "entity": hit["victim"], "trap": hit}])


func _trigger_map_enemy_overlap_combat(
	coord: Vector2i,
	cause: StringName = &"player_move",
	explicit_encounters: Array = []
) -> bool:
	if is_manual_combat_active() or not _is_player_alive() or _is_player_victory():
		return false
	var map_grid: Variant = _resolve_active_hex_grid()
	if map_grid == null:
		return false

	var members: Array[Dictionary] = HexGrid.get_entity_members(map_grid.call("get_hostile_entity_at", coord) as Dictionary)
	var arrived: Array[Dictionary] = []
	for enc_v: Variant in explicit_encounters:
		if enc_v is Dictionary:
			arrived.append_array(HexGrid.get_entity_members((enc_v as Dictionary).get("entity", {}) as Dictionary))
	arrived = arrived.filter(func(member: Dictionary) -> bool: return not str(member.get("type", "")).is_empty())
	if arrived.size() > members.size(): # 조우한 적이 모두 지도에 남아 있어야 도망친 뒤에도 수가 줄지 않는다
		members = arrived
		map_grid.call("set_tile_entity_members", coord, members)

	var enemy_configs: Array = []
	var enemy_names: PackedStringArray = PackedStringArray()
	var cur_day: int = maxi(1, int(_game_state.get("day"))) if (_game_state != null and _game_state.get("day") != null) else 1
	for member: Dictionary in members:
		var etype: String = str(member["type"]).strip_edges().to_lower()
		enemy_configs.append({"preset": StringName(etype), "day": cur_day, "hp_damage": int(member.get("hp_damage", 0))})
		enemy_names.append(str(member.get("label", etype)))

	if enemy_configs.is_empty():
		return false

	var prefix: String = "적 기습 조우" if cause == &"enemy_turn" else ("소음 조우" if cause == &"noise" else ("흔적 조우" if cause == &"traces" else "맵 조우"))
	var src_text: String = "%s: %s" % [prefix, " & ".join(enemy_names)]
	var started: bool = start_manual_combat(enemy_configs, false, src_text, -1, cause == &"player_move", cause == &"enemy_turn")
	if started:
		_active_combat_from_map_overlap = true
		_active_combat_map_enemy_coord = coord
		var prev_c: Variant = map_grid.get("last_player_coord")
		_active_combat_retreat_coord = (prev_c as Vector2i) if prev_c is Vector2i else coord
	return started


func is_combat_quick_items_open() -> bool:
	return _combat_quick_item_open and _combat_quick_item_panel != null and is_instance_valid(_combat_quick_item_panel) and _combat_quick_item_panel.visible


## 전투에서 쓸 수 있는 가방 아이템: 일반 소비품 + 연막탄 같은 전투 전용품. [{"index", "card", "effect", "flee_pct"}]
func get_combat_item_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = get_usable_card_entries().filter(func(e: Dictionary) -> bool: return ForagingSystem.get_combat_effect(e["card"] as Dictionary).is_empty() and not ForagingSystem.is_pastime(e["card"] as Dictionary))
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		return entries
	var cards: Array = _game_state.call("get_cards") as Array
	for i: int in range(cards.size()):
		var flee_pct: int = int(ForagingSystem.get_combat_effect(cards[i] as Dictionary).get("flee_pct", 0)) if cards[i] is Dictionary else 0
		if flee_pct > 0:
			entries.append({"index": i, "card": cards[i], "effect": {}, "flee_pct": flee_pct})
	return entries


## USE ITEM 옆 칩: 같은 아이템은 수량으로 묶고, 회복량이 큰 것과 도주 보정을 앞에 둔다.
func get_combat_chip_entries() -> Array[Dictionary]:
	var groups: Dictionary = {}
	for entry: Dictionary in get_combat_item_entries():
		var hp_gain: int = int(((entry["effect"] as Dictionary).get("delta", {}) as Dictionary).get("hp", 0))
		var flee_pct: int = int(entry.get("flee_pct", 0))
		if hp_gain <= 0 and flee_pct <= 0:
			continue
		var id: String = str((entry["card"] as Dictionary).get("id", ""))
		if groups.has(id):
			groups[id]["count"] += 1
		else:
			groups[id] = {"id": id, "index": entry["index"], "card": entry["card"], "hp": hp_gain, "flee_pct": flee_pct, "count": 1}
	var chips: Array[Dictionary] = []
	chips.assign(groups.values())
	chips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["hp"]) > int(b["hp"]))
	var flee_pos: int = chips.find_custom(func(c: Dictionary) -> bool: return int(c["flee_pct"]) > 0)
	if flee_pos > 1:
		chips.insert(1, chips.pop_at(flee_pos)) # 회복품이 많아도 도주 보정은 항상 보이게 한다
	return chips.slice(0, COMBAT_CHIP_LIMIT)


func set_combat_quick_items_open(open_flag: bool) -> bool:
	if _active_combat_session == null or bool(_active_combat_session.call("is_finished")):
		_combat_quick_item_open = false
		if _combat_quick_item_panel != null and is_instance_valid(_combat_quick_item_panel):
			_combat_quick_item_panel.visible = false
		return false
	if open_flag and get_combat_item_entries().is_empty():
		_combat_quick_item_open = false
		if _combat_quick_item_panel != null and is_instance_valid(_combat_quick_item_panel):
			_combat_quick_item_panel.visible = false
		return false
	_combat_quick_item_open = open_flag
	_refresh_manual_combat_ui()
	return _combat_quick_item_open


func toggle_combat_quick_items() -> bool:
	return set_combat_quick_items_open(not _combat_quick_item_open)


func _get_combat_art(file_name: String) -> Texture2D:
	for dir: String in COMBAT_ART_DIRS:
		var tex: Texture2D = _load_cached_item_texture(dir + file_name)
		if tex != null:
			return tex
	return null


func _get_combat_item_icon(card: Dictionary) -> Texture2D:
	var icon_name: String = str(COMBAT_QUICK_ICONS.get(str(card.get("id", "")), ""))
	var tex: Texture2D = _get_combat_art("quick_icons/%s.png" % icon_name) if not icon_name.is_empty() else null
	return tex if tex != null else _get_item_icon_texture(card)


## 선택한 적의 발밑 헥스 레티클. 그림이 없으면 코드로 육각형을 그린다.
func _build_target_reticle() -> Control:
	var tex: Texture2D = _get_combat_art("slices/target_reticle.png")
	if tex == null:
		tex = _get_combat_art("slices/reticle_hex.png")
	if tex != null:
		var rect: TextureRect = TextureRect.new()
		rect.texture = tex
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE # 바닥에 놓인 것처럼 세로로 눌러 그린다
		return rect
	var shape: Control = Control.new()
	shape.draw.connect(func() -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(7):
			pts.append(shape.size * 0.5 + Vector2.from_angle(deg_to_rad(60.0 * i - 90.0)) * shape.size * 0.48)
		shape.draw_polyline(pts, COLOR_WARN, 2.5, true)
	)
	return shape


## 선택한 적을 둘러싸는 코너 브래킷. 모서리 조각 → 통짜 그림 → 코드 순으로 대신한다.
func _build_target_brackets() -> Control:
	var layer: Control = Control.new()
	var corners: Array[Texture2D] = []
	for corner: String in ["tl", "tr", "bl", "br"]:
		corners.append(_get_combat_art("slices/bracket_%s.png" % corner))
	var whole: Texture2D = _get_combat_art("slices/target_bracket.png")
	if whole == null:
		whole = _get_combat_art("target_bracket.png")
	if not corners.has(null):
		for i: int in range(4):
			var rect: TextureRect = TextureRect.new()
			rect.texture = corners[i]
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.anchor_left = 0.0 if i % 2 == 0 else 0.76
			rect.anchor_right = rect.anchor_left + 0.24
			rect.anchor_top = 0.0 if i < 2 else 0.76
			rect.anchor_bottom = rect.anchor_top + 0.24
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			layer.add_child(rect)
	elif whole != null:
		var frame: TextureRect = TextureRect.new()
		frame.texture = whole
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(frame)
	else:
		layer.draw.connect(func() -> void:
			var arm: float = layer.size.x * 0.20
			for corner_pos: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
				var at: Vector2 = corner_pos * layer.size
				var inward: Vector2 = Vector2.ONE - corner_pos * 2.0
				layer.draw_polyline(PackedVector2Array([at + Vector2(arm * inward.x, 0.0), at, at + Vector2(0.0, arm * inward.y)]), COLOR_WARN, 3.0, true)
		)
	return layer


func _format_quick_item_effect_hint(effect: Dictionary) -> String:
	var delta_v: Variant = effect.get("delta", {})
	if not (delta_v is Dictionary):
		return "사용"
	var d: Dictionary = delta_v as Dictionary
	var parts: PackedStringArray = PackedStringArray()
	if int(d.get("hp", 0)) != 0:
		parts.append("HP %s" % _format_signed(int(d.get("hp", 0))))
	if int(d.get("hunger", 0)) != 0:
		parts.append("식량 %s" % _format_signed(int(d.get("hunger", 0))))
	if int(d.get("thirst", 0)) != 0:
		parts.append("수분 %s" % _format_signed(int(d.get("thirst", 0))))
	if int(d.get("stress", 0)) != 0:
		parts.append("정신력 %s" % _format_signed(GameStateScript.to_sanity_delta(int(d.get("stress", 0)))))
	return ", ".join(parts) if not parts.is_empty() else "효과 발동"


func _format_combat_intent_label(intent: StringName) -> String:
	match intent:
		&"heavy_strike":
			return _tr("ui.combat.intent_heavy_strike", "강타 예고 (피해+2)")
		&"bite":
			return _tr("ui.combat.intent_bite", "물어뜯기 예고 (명중+1)")
		&"guard":
			return _tr("ui.combat.intent_guard", "방어 태세 예고")
		_:
			return _tr("ui.combat.intent_strike", "공격 예고")


func _get_enemy_piece_texture(enemy_id: String) -> Texture2D:
	var eid: String = enemy_id.strip_edges().to_lower()
	var path: String = "res://art/enemies/piece_zombie.png"
	if eid == "player" or eid == "survivor":
		path = "res://art/enemies/piece_player.png"
	elif eid == "raider" or eid == "scavenger" or eid.contains("bandit") or eid.contains("raider"):
		path = "res://art/enemies/piece_raider.png"
	elif eid == "feral_dog" or eid == "pack_alpha" or eid.contains("wolf") or eid.contains("dog") or eid.contains("hound"):
		path = "res://art/enemies/piece_hound.png"
	elif eid == "infected_brute" or eid.contains("brute") or eid.contains("horde"):
		path = "res://art/enemies/piece_horde.png"
	elif eid == "armored_stalker" or eid.contains("stalker") or eid.contains("seeker"):
		path = "res://art/enemies/piece_seeker.png"
	return _load_cached_item_texture(path)


func _get_enemy_portrait_texture(enemy_id: String) -> Texture2D:
	var eid: String = enemy_id.strip_edges().to_lower()
	var path: String = "res://art/enemies/portrait_zombie.png"
	if eid == "player" or eid == "survivor":
		path = "res://art/enemies/portrait_player.png"
	elif eid == "raider" or eid == "scavenger" or eid.contains("bandit") or eid.contains("raider"):
		path = "res://art/enemies/portrait_raider.png"
	elif eid == "feral_dog" or eid == "pack_alpha" or eid.contains("wolf") or eid.contains("dog") or eid.contains("hound"):
		path = "res://art/enemies/portrait_hound.png"
	elif eid == "infected_brute" or eid.contains("brute") or eid.contains("horde"):
		path = "res://art/enemies/portrait_horde.png"
	elif eid == "armored_stalker" or eid.contains("stalker") or eid.contains("seeker"):
		path = "res://art/enemies/portrait_seeker.png"
	var tex: Texture2D = _load_cached_item_texture(path)
	if tex != null:
		return tex
	return _get_enemy_piece_texture(enemy_id)


func _get_base_ring_texture(threat_level: Variant) -> Texture2D:
	var key: String = str(threat_level).strip_edges().to_lower()
	var path: String = "res://art/pieces/base_ring_low.png"
	if key == "player" or key == "survivor":
		path = "res://art/pieces/base_ring_player.png"
	elif key == "high" or key == "높음" or key == "boss":
		path = "res://art/pieces/base_ring_high.png"
	elif key == "medium" or key == "보통":
		path = "res://art/pieces/base_ring_medium.png"
	return _load_cached_item_texture(path)


func _build_miniature_piece_widget(piece_tex: Texture2D, ring_tex: Texture2D, widget_size: Vector2) -> Control:
	var box: Control = Control.new()
	box.name = "MiniPiece"
	box.custom_minimum_size = widget_size
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if ring_tex != null:
		var ring_rect: TextureRect = TextureRect.new()
		ring_rect.texture = ring_tex
		ring_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ring_rect.anchor_left = 0.0
		ring_rect.anchor_top = 0.44
		ring_rect.anchor_right = 1.0
		ring_rect.anchor_bottom = 1.04
		ring_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(ring_rect)

	if piece_tex != null:
		var piece_rect: TextureRect = TextureRect.new()
		piece_rect.texture = piece_tex
		piece_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		piece_rect.anchor_left = 0.04
		piece_rect.anchor_top = 0.0
		piece_rect.anchor_right = 0.96
		piece_rect.anchor_bottom = 0.86
		piece_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(piece_rect)

	return box


func _create_combat_strip_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_constant_override("line_spacing", -2)
	label.add_theme_font_size_override("font_size", maxi(MIN_FONT_SIZE, font_size))
	label.add_theme_color_override("font_color", color)
	return label


## 행동 버튼 안, 이름 아래에 내용 한 줄을 넣는다.
func _add_action_detail(button: Button, labels: Array[Label]) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.get_theme_stylebox(state).content_margin_bottom = 38.0
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ActionDetail"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 14.0
	row.offset_right = -14.0
	row.offset_top = -40.0
	row.offset_bottom = -10.0
	button.add_child(row)
	for label: Label in labels:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if labels.size() > 1:
			label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		else:
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(label)


## 행동력을 쓰는 작은 전투 버튼 (집중, 다시 굴리기). 글은 두 줄이다.
func _create_combat_ap_button(button_name: String, action: StringName) -> Button:
	var button: Button = _create_button("", func() -> void: execute_manual_combat_action(action))
	button.name = button_name
	button.custom_minimum_size = Vector2(142.0, 54.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_constant_override("line_spacing", -5)
	_combat_ap_box.add_child(button)
	return button


func _style_combat_ap_button(button: Button, text: String, is_usable: bool, is_highlighted: bool) -> void:
	button.text = text
	button.disabled = not is_usable
	UiThemeB.apply_button_theme(button, &"gold" if is_highlighted else &"pill")
	button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBox = button.get_theme_stylebox(state)
		box.content_margin_top = 0.0
		box.content_margin_bottom = 0.0
		box.content_margin_left = 8.0
		box.content_margin_right = 8.0


func _refresh_combat_ap_buttons(finished: bool) -> void:
	_combat_ap_box.visible = not finished
	if finished:
		return
	var focus_bonus: int = int(_active_combat_session.call("get_focus_bonus"))
	var focus_value: int = int(_active_combat_session.call("get_focus_value"))
	var reroll_cost: int = int(_active_combat_session.call("get_reroll_cost"))
	var focus_text: String = _tr("ui.combat.focus_on", "집중 중\n다음 굴림 +%d", [focus_bonus]) if focus_bonus > 0 else _tr("ui.combat.focus", "집중 +%d\nAP %d", [focus_value, CombatSession.FOCUS_AP_COST])
	_style_combat_ap_button(_combat_focus_button, focus_text, bool(_active_combat_session.call("can_focus")), focus_bonus > 0)
	var has_failed: bool = bool(_active_combat_session.call("has_failed_roll"))
	var reroll_text: String = _tr("ui.combat.reroll_idle", "다시 굴리기\nAP %d", [reroll_cost])
	if has_failed:
		reroll_text = _tr("ui.combat.reroll", "다시 굴리기\nAP %d · %d%%", [reroll_cost, int(_active_combat_session.call("compute_reroll_chance"))])
	var can_reroll: bool = bool(_active_combat_session.call("can_reroll"))
	_style_combat_ap_button(_combat_reroll_button, reroll_text, can_reroll, can_reroll)
	_combat_focus_button.tooltip_text = _tr("ui.combat.guide_focus", "", [CombatSession.FOCUS_AP_COST, focus_value])
	_combat_reroll_button.tooltip_text = _tr("ui.combat.guide_reroll", "", [reroll_cost])


func is_combat_guide_open() -> bool:
	return _combat_guide_layer != null and is_instance_valid(_combat_guide_layer)


func close_combat_guide() -> void:
	if is_combat_guide_open():
		_combat_guide_layer.queue_free()
	_combat_guide_layer = null


## 전투 규칙을 여섯 칸으로 나눠 설명한다. 창 밖을 누르거나 X로 닫는다.
func open_combat_guide() -> void:
	close_combat_guide()
	_finish_first_guide(FirstGuide.FIGHT) # 같은 내용을 더 자세히 보여 준다
	_combat_guide_layer = ColorRect.new()
	_combat_guide_layer.name = "CombatGuideLayer"
	_combat_guide_layer.color = COLOR_KIT_SCRIM
	_combat_guide_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_guide_layer.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_combat_guide()
	)
	_combat_session_layer.add_child(_combat_guide_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_guide_layer.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CombatGuidePanel"
	panel.custom_minimum_size = Vector2(1060.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiThemeB.create_popup_style(UiThemeB.COLOR_WOOD_FRAME))
	center.add_child(panel)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)
	header.add_child(_create_combat_strip_label(_tr("ui.combat.guide", "전투 방법"), 26, UiThemeB.COLOR_INK))
	_add_corner_close_button(header, close_combat_guide)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)
	for section: Array in _get_combat_guide_sections():
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_LIGHT, 1, 8, 12.0, 6.0))
		grid.add_child(card)
		var card_box: VBoxContainer = VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 0)
		card.add_child(card_box)
		var title: Label = _create_combat_strip_label(section[0], 20, UiThemeB.COLOR_GOLD_DARK)
		var body: Label = _create_combat_strip_label(section[1], 18, UiThemeB.COLOR_INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for label: Label in [title, body]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			card_box.add_child(label)


func _get_combat_guide_sections() -> Array[Array]:
	var penalty: int = int(_game_state.call("get_zero_ap_hp_penalty")) if _game_state != null and _game_state.has_method("get_zero_ap_hp_penalty") else CombatSession.ZERO_AP_HP_PENALTY
	return [
		[_tr("ui.combat.guide_hit_title", "명중"), _tr("ui.combat.guide_hit", "내 주사위와 보정의 합이 상대의 합보다 같거나 크면 맞습니다. 적이 나를 때릴 때도 같습니다.")],
		[_tr("ui.combat.guide_damage_title", "피해"), _tr("ui.combat.guide_damage", "주사위를 한 번 더 굴려 공격력을 더하고 상대의 방어를 뺍니다. 맞으면 최소 1은 들어갑니다.")],
		[_tr("ui.combat.guide_order_title", "순서"), _tr("ui.combat.guide_order", "내 민첩이 고른 적보다 낮으면 적들이 먼저 공격합니다. 살아 있는 적은 매 턴 모두 움직입니다.")],
		[_tr("ui.combat.guide_intent_title", "적의 예고"), _tr("ui.combat.guide_intent", "강타: 명중 -1, 피해 +2. 물어뜯기: 명중 +1, 피해 +1. 방어 태세: 공격하지 않고 회피 +1, 방어 +2.") + " " + _tr("ui.combat.guide_relentless") + _describe_surround()],
		[_tr("ui.combat.guide_ap_title", "행동력(AP) 쓰기"), _tr("ui.combat.guide_focus", "집중: AP %d로 다음 굴림 한 번에 +%d. 공격이면 피해도 오릅니다.", [CombatSession.FOCUS_AP_COST, CombatSession.FOCUS_BONUS + int(_game_state.call("get_relic_effect", "focus_bonus")) if _game_state != null else CombatSession.FOCUS_BONUS]) + "\n" + _tr("ui.combat.guide_reroll", "다시 굴리기: 빗나간 공격이나 실패한 도주를 AP %d로 한 번 더 굴립니다. 적은 다시 움직이지 않습니다.", [CombatSession.REROLL_AP_COST])],
		[_tr("ui.combat.guide_flee_title", "도주와 시작 비용"), _tr("ui.combat.guide_flee", "도주는 민첩으로 겨루고, 실패하면 적들이 공격합니다. 전투를 걸면 AP 1을 쓰고, 없으면 체력이 %d 줄어듭니다. 적이 걸어온 전투는 비용이 없습니다.", [penalty])],
	]


func _create_combat_vital_row(icon_name: String, icon_px: float, nodes: Array) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var icon: TextureRect = TextureRect.new()
	icon.texture = _get_trimmed_icon("res://art/ui/icons/%s.png" % icon_name)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_px, icon_px)
	row.add_child(icon)
	for node: Control in nodes:
		if node is Label:
			node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(node)
	return row


## 맞았을 때 화면 가장자리를 붉게 물들이는 막.
func _create_hurt_flash() -> TextureRect:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gradient.colors = PackedColorArray([Color(COLOR_WARN, 0.0), Color(COLOR_WARN, 0.0), Color(COLOR_WARN, 0.62)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	texture.width = 128
	texture.height = 128
	var flash: TextureRect = TextureRect.new()
	flash.name = "CombatHurtFlash"
	flash.texture = texture
	flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	return flash


func _ensure_manual_combat_modal() -> void:
	if _combat_session_panel != null or not _ui_built or _root_control == null:
		return
	_combat_session_layer = ColorRect.new()
	_combat_session_layer.name = "ManualCombatModalLayer"
	_combat_session_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_session_layer.color = Color(0.24, 0.16, 0.08, 0.08)
	_combat_session_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_combat_session_layer.visible = false
	_root_control.add_child(_combat_session_layer)

	_combat_session_panel = PanelContainer.new()
	_combat_session_panel.name = "ManualCombatModalPanel"
	_combat_session_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_session_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame: StyleBox = _create_menu_slice_style("panel_record", 0.34, 90.0, 90.0, Vector4(22.0, 18.0, 22.0, 18.0))
	_combat_session_panel.add_theme_stylebox_override("panel", frame if frame != null else UiThemeB.create_board_book_frame_style(14.0, 10.0))
	_combat_session_layer.add_child(_combat_session_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_combat_session_panel.add_child(vbox)

	# 상단 밝은 우드 타이틀 리본 + AP 상태 + BAG / INTEL 바로가기
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	vbox.add_child(hdr_row)

	var hdr_plaque: PanelContainer = PanelContainer.new()
	hdr_plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var plaque_style: StyleBox = _create_menu_slice_style("button_pressed", 0.19, 66.0, 66.0, Vector4(16.0, 4.0, 16.0, 4.0))
	hdr_plaque.add_theme_stylebox_override("panel", plaque_style if plaque_style != null else UiThemeB.create_panel_style(UiThemeB.COLOR_SAND_DEEP, UiThemeB.COLOR_WOOD_DARK, 2, 8, 12.0, 3.0))
	hdr_row.add_child(hdr_plaque)

	_combat_header_label = Label.new()
	_combat_header_label.text = ""
	_combat_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_header_label.add_theme_font_size_override("font_size", 23)
	_combat_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_combat_header_label.add_theme_color_override("font_color", UiThemeB.COLOR_CREAM if plaque_style != null else Color(0.20, 0.12, 0.06, 1.0))
	hdr_plaque.add_child(_combat_header_label)
	_combat_turn_prompt_label = _create_kit_label("", 18, UiThemeB.COLOR_WOOD_DARK)
	_combat_turn_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr_row.add_child(_combat_turn_prompt_label)

	var guide_button: Button = _create_button("", open_combat_guide)
	_bind_tr(guide_button, "ui.combat.guide", "전투 방법")
	guide_button.name = "CombatGuideButton"
	guide_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	guide_button.custom_minimum_size = Vector2(100.0, 44.0)
	UiThemeB.apply_button_theme(guide_button, &"pill")

	_combat_log_button = _create_button("", func() -> void: toggle_combat_log())
	_bind_tr(_combat_log_button, "ui.combat.log", "전투 기록")
	_combat_log_button.name = "CombatLogButton"
	_combat_log_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_combat_log_button.custom_minimum_size = Vector2(100.0, 44.0)
	UiThemeB.apply_button_theme(_combat_log_button, &"pill")
	hdr_row.add_child(_combat_log_button)

	_combat_bag_shortcut_button = _create_button("", func(): open_backpack_modal(&"use"))
	_bind_tr(_combat_bag_shortcut_button, "ui.dock.bag", "가방")
	_combat_bag_shortcut_button.name = "CombatBagButton"
	_combat_bag_shortcut_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_combat_bag_shortcut_button.custom_minimum_size = Vector2(84.0, 44.0)
	UiThemeB.apply_button_theme(_combat_bag_shortcut_button, &"pill")
	hdr_row.add_child(_combat_bag_shortcut_button)

	_combat_intel_shortcut_button = _create_button("", _on_combat_intel_pressed)
	_bind_tr(_combat_intel_shortcut_button, "ui.combat.intel", "적 정보")
	_combat_intel_shortcut_button.name = "CombatIntelButton"
	_combat_intel_shortcut_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_combat_intel_shortcut_button.custom_minimum_size = Vector2(100.0, 44.0)
	UiThemeB.apply_button_theme(_combat_intel_shortcut_button, &"pill")
	hdr_row.add_child(_combat_intel_shortcut_button)
	hdr_row.add_child(guide_button)
	# 전투 도중에는 닫을 수 없도록 종료 후에만 노출한다 (_refresh_manual_combat_ui에서 갱신)
	_combat_corner_close_button = _add_corner_close_button(hdr_row, _on_combat_close_pressed, "전투 종료 확인")
	_combat_corner_close_button.visible = false

	# 전투 스테이지: 헥스 배경 위에 생존자 말 · 가운데 판정판 · 적 1~N명을 세운다
	var arena_panel: PanelContainer = PanelContainer.new()
	arena_panel.name = "CombatArenaPanel"
	arena_panel.clip_contents = true
	arena_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 6, 2.0, 2.0))
	vbox.add_child(arena_panel)
	var bg_tex: Texture2D = _get_combat_art("combat_hex_bg.png")
	if bg_tex != null:
		var bg_rect: TextureRect = TextureRect.new()
		bg_rect.name = "CombatHexBackground"
		bg_rect.texture = bg_tex
		bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arena_panel.add_child(bg_rect)

	var arena_vbox: VBoxContainer = VBoxContainer.new()
	arena_vbox.add_theme_constant_override("separation", 4)
	arena_panel.add_child(arena_vbox)

	var arena_row: HBoxContainer = HBoxContainer.new()
	arena_row.name = "CombatArenaRow"
	_combat_arena_row = arena_row
	arena_row.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_row.add_theme_constant_override("separation", 8)
	arena_row.custom_minimum_size = Vector2(0.0, 240.0)
	arena_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_vbox.add_child(arena_row)

	# 좌측: 생존자 미니어처 말 + 베이스 링
	var player_piece_box: VBoxContainer = VBoxContainer.new()
	player_piece_box.name = "CombatPlayerPieceBox"
	player_piece_box.custom_minimum_size = Vector2(190.0, 0.0)
	player_piece_box.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER # 적이 적으면 셋을 고르게 벌려 세운다
	player_piece_box.alignment = BoxContainer.ALIGNMENT_CENTER
	player_piece_box.add_theme_constant_override("separation", 4)
	arena_row.add_child(player_piece_box)

	var p_mini: Control = _build_miniature_piece_widget(
		_get_enemy_piece_texture("player"),
		_get_base_ring_texture("player"),
		Vector2.ONE * COMBAT_PIECE_PX
	)
	# 컨테이너가 자리를 되돌리지 않도록 빈 칸 안에 넣어 움직인다
	var p_stage: Control = Control.new()
	p_stage.custom_minimum_size = p_mini.custom_minimum_size
	p_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p_mini.size = p_mini.custom_minimum_size
	p_stage.add_child(p_mini)
	player_piece_box.add_child(p_stage)
	_combat_player_mini = p_mini

	_combat_player_piece_label = Label.new()
	_combat_player_piece_label.text = ""
	_combat_player_piece_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_player_piece_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_combat_player_piece_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	player_piece_box.add_child(_combat_player_piece_label)
	_combat_hp_value_label = _create_combat_strip_label("", 30, UiThemeB.COLOR_INK)
	_combat_hp_gauge = CombatGauge.new(Vector2(188.0, 18.0))
	_combat_hp_gauge.is_color_by_ratio = true
	_combat_ap_value_label = _create_combat_strip_label("", 20, UiThemeB.COLOR_INK)
	_combat_ap_gauge = CombatGauge.new(Vector2(96.0, 14.0), UiThemeB.COLOR_GOLD)
	player_piece_box.add_child(_create_combat_vital_row("icon_hp", 34.0, [_combat_hp_value_label]))
	player_piece_box.add_child(_combat_hp_gauge)
	player_piece_box.add_child(_create_combat_vital_row("icon_ap", 28.0, [_combat_ap_gauge, _combat_ap_value_label]))
	for label: Label in [_combat_player_piece_label, _combat_hp_value_label, _combat_ap_value_label]: # 배경의 나무 위에서도 읽히게 한다
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", UiThemeB.COLOR_CREAM)

	# 중앙 결과판: 방금 굴린 주사위와 공격·방어의 결과만 둔다. 계산 내역은 전투 기록에서 본다
	var dice_panel: PanelContainer = PanelContainer.new()
	_combat_dice_panel = dice_panel
	dice_panel.name = "CombatDiceBarPanel"
	dice_panel.custom_minimum_size = Vector2(COMBAT_CENTER_WIDTH, 0.0)
	dice_panel.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	dice_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dice_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(UiThemeB.COLOR_SAND, 0.94), UiThemeB.COLOR_WOOD_LIGHT, 1, 8, 12.0, 6.0))
	arena_row.add_child(dice_panel)
	var dice_vbox: VBoxContainer = VBoxContainer.new()
	dice_vbox.add_theme_constant_override("separation", 4)
	dice_panel.add_child(dice_vbox)
	_combat_result_box = VBoxContainer.new()
	_combat_result_box.name = "CombatResultBox"
	_combat_result_box.add_theme_constant_override("separation", 3)
	dice_vbox.add_child(_combat_result_box)
	_combat_dice_summary_label = _create_combat_strip_label("", 18, COLOR_MUTED)
	_combat_dice_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dice_vbox.add_child(_combat_dice_summary_label)
	_build_combat_log_panel(arena_row)

	# 우측: 적 말 타겟팅 영역 (미니어처 + 베이스 링 + 클릭 버튼)
	_combat_targets_row = GridContainer.new()
	_combat_targets_row.name = "CombatTargetsRow"
	_combat_targets_row.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_combat_targets_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_combat_targets_row.add_theme_constant_override("h_separation", 6)
	_combat_targets_row.add_theme_constant_override("v_separation", 4)
	arena_row.add_child(_combat_targets_row)

	# 시안 B 3단계: 인라인 퀵 아이템 팝오버 (3버튼 행 바깥에 배치해 3버튼 규격 엄수)
	_combat_quick_item_panel = PanelContainer.new()
	_combat_quick_item_panel.name = "CombatQuickItemPanel"
	_combat_quick_item_panel.visible = false
	_combat_quick_item_panel.add_theme_stylebox_override("panel", UiThemeB.create_popup_style(UiThemeB.COLOR_WOOD_FRAME))
	# 창 높이를 밀어 올리지 않도록 화면 가운데에 띄운다
	_combat_quick_item_panel.custom_minimum_size = Vector2(860.0, 0.0)
	var quick_center: CenterContainer = CenterContainer.new()
	quick_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	quick_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_session_layer.add_child(quick_center)
	quick_center.add_child(_combat_quick_item_panel)

	var quick_vbox: VBoxContainer = VBoxContainer.new()
	quick_vbox.add_theme_constant_override("separation", 5)
	_combat_quick_item_panel.add_child(quick_vbox)

	var quick_hdr: HBoxContainer = HBoxContainer.new()
	quick_vbox.add_child(quick_hdr)
	var quick_title: Label = Label.new()
	_bind_tr(quick_title, "ui.combat.quick_title", "바로 쓸 소비품 고르기 (AP 0)")
	quick_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_title.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	quick_title.add_theme_color_override("font_color", UiThemeB.COLOR_GOLD_DARK)
	quick_hdr.add_child(quick_title)
	var quick_close_btn: Button = _create_button("✕", func(): set_combat_quick_items_open(false))
	quick_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	quick_close_btn.custom_minimum_size = Vector2(44.0, 44.0)
	UiThemeB.apply_button_theme(quick_close_btn, &"pill")
	quick_hdr.add_child(quick_close_btn)

	_combat_quick_item_flow = HFlowContainer.new()
	_combat_quick_item_flow.name = "CombatQuickItemFlow"
	_combat_quick_item_flow.add_theme_constant_override("h_separation", 6)
	_combat_quick_item_flow.add_theme_constant_override("v_separation", 6)
	quick_vbox.add_child(_combat_quick_item_flow)

	# 하단 플레이어 턴 행동 카드 (PLAYER TURN — Select Target & Action)
	var action_deck: PanelContainer = PanelContainer.new()
	_combat_action_deck = action_deck
	action_deck.name = "CombatActionDeckPanel"
	action_deck.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(UiThemeB.COLOR_PARCHMENT_BRIGHT, 0.75), UiThemeB.COLOR_WOOD_FRAME, 2, 6, 12.0, 4.0))
	vbox.add_child(action_deck)

	var deck_vbox: VBoxContainer = VBoxContainer.new()
	deck_vbox.add_theme_constant_override("separation", 3)
	action_deck.add_child(deck_vbox)

	# 시안 B 수동 전투 3버튼 (DEFEND 제외): ATTACK(AP 1) / USE ITEM / FLEE(AP 1)
	_combat_action_buttons_row = HBoxContainer.new()
	_combat_action_buttons_row.name = "CombatThreeActionBar"
	_combat_action_buttons_row.add_theme_constant_override("separation", 12)
	deck_vbox.add_child(_combat_action_buttons_row)

	_combat_attack_button = _create_button("", _on_manual_combat_attack_pressed)
	_bind_tr(_combat_attack_button, "ui.combat.attack", "공격 (주사위)")
	_combat_attack_button.name = "CombatAttackButton"
	UiThemeB.apply_button_theme(_combat_attack_button, &"menu_gold")
	_apply_button_icon(_combat_attack_button, "res://art/ui/icons/icon_attack.png")
	_combat_use_item_button = _create_button("", _on_manual_combat_use_item_pressed)
	_combat_use_item_button.name = "CombatUseItemButton"
	UiThemeB.apply_button_theme(_combat_use_item_button, &"menu_card")
	_apply_button_icon(_combat_use_item_button, "res://art/ui/icons/icon_bag.png")
	_combat_flee_button = _create_button("", _on_manual_combat_flee_pressed)
	_bind_tr(_combat_flee_button, "ui.combat.flee", "도주 (주사위)")
	_combat_flee_button.name = "CombatFleeButton"
	UiThemeB.apply_button_theme(_combat_flee_button, &"menu_card")
	_apply_button_icon(_combat_flee_button, "res://art/ui/icons/icon_flee.png")
	for act_btn: Button in [_combat_attack_button, _combat_use_item_button, _combat_flee_button]:
		act_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT # 하단 버튼처럼 왼쪽에 둬야 버튼 높이에 눌려 작아지지 않는다
		_apply_menu_slice_button(act_btn, act_btn == _combat_attack_button, 1.0)
	for act_btn: Button in [_combat_attack_button, _combat_use_item_button, _combat_flee_button]:
		_combat_action_buttons_row.add_child(act_btn)

	_combat_expected_dmg_label = _create_combat_strip_label("", 20, UiThemeB.COLOR_INK)
	_combat_hit_chance_label = _create_combat_strip_label("", 20, COLOR_OK)
	_combat_item_sub_label = _create_combat_strip_label("", 20, UiThemeB.COLOR_INK)
	_combat_flee_sub_label = _create_combat_strip_label("", 20, UiThemeB.COLOR_INK)
	_add_action_detail(_combat_attack_button, [_combat_expected_dmg_label, _combat_hit_chance_label])
	_add_action_detail(_combat_use_item_button, [_combat_item_sub_label])
	_add_action_detail(_combat_flee_button, [_combat_flee_sub_label])

	_combat_turn_order_label = Label.new()
	_combat_turn_order_label.text = ""
	_combat_turn_order_label.name = "CombatTurnOrderLabel"
	_combat_turn_order_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_turn_order_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # 적이 많아도 창 폭을 밀지 않는다
	_combat_turn_order_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_combat_turn_order_label.add_theme_color_override("font_color", COLOR_MUTED)
	deck_vbox.add_child(_combat_turn_order_label)

	# 맨 아래 한 줄: 바로 쓰는 아이템
	_combat_chip_box = HBoxContainer.new()
	_combat_chip_box.name = "CombatItemChips"
	_combat_chip_box.add_theme_constant_override("separation", 12)
	var quick_row: HBoxContainer = HBoxContainer.new()
	quick_row.name = "CombatQuickRow"
	quick_row.add_theme_constant_override("separation", 12)
	deck_vbox.add_child(quick_row)
	_combat_chip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_row.add_child(_combat_chip_box)
	_combat_ap_box = HBoxContainer.new()
	_combat_ap_box.name = "CombatApActions"
	_combat_ap_box.add_theme_constant_override("separation", 12)
	quick_row.add_child(_combat_ap_box)
	_combat_focus_button = _create_combat_ap_button("CombatFocusButton", &"focus")
	_combat_reroll_button = _create_combat_ap_button("CombatRerollButton", &"reroll")
	deck_vbox.move_child(_combat_turn_order_label, -1)

	_combat_session_close_button = _create_button("", _on_combat_close_pressed)
	_bind_tr(_combat_session_close_button, "ui.combat.close", "↩  전투 종료 확인")
	_combat_session_close_button.name = "CombatSessionCloseButton"
	_combat_session_close_button.visible = false
	UiThemeB.apply_button_theme(_combat_session_close_button, &"menu_gold")
	deck_vbox.add_child(_combat_session_close_button)
	_combat_hurt_flash = _create_hurt_flash()
	_combat_session_layer.add_child(_combat_hurt_flash)
	apply_responsive_layout()


## 전투 말의 배율. 말은 UI 크기를 따라 줄지 않고, 창이 작아져 생긴 자리만큼 조금 더 커진다.
func _get_combat_unit_scale() -> float:
	var room: float = float((_last_responsive_metrics["viewport_size"] as Vector2).y) - COMBAT_FIXED_HEIGHT
	return clampf(room / COMBAT_PIECE_PX, 1.0, COMBAT_UNIT_GROW / get_ui_scale())


## 생존자 말의 크기와 하단 행동 창의 폭
func _layout_combat_stage() -> void:
	if _combat_player_mini == null:
		return
	var unit_k: float = _get_combat_unit_scale()
	var stage: Control = _combat_player_mini.get_parent() as Control
	stage.custom_minimum_size = (Vector2.ONE * COMBAT_PIECE_PX * unit_k).round()
	_combat_player_mini.custom_minimum_size = stage.custom_minimum_size
	_combat_player_mini.size = stage.custom_minimum_size
	_layout_combat_companions(stage)
	_combat_fx.unit_scale = unit_k
	var is_small: bool = get_ui_scale() < 1.0
	_combat_action_deck.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if is_small else Control.SIZE_FILL
	_combat_action_deck.custom_minimum_size.x = _get_window_basis().x if is_small else 0.0


## 함께 다니는 동료를 생존자 뒤에 붙여 세운다. 고를 수 없는 그림이고, 생존자의 칸 안에만 둔다.
func _layout_combat_companions(stage: Control) -> void:
	var ids: Array = CompanionSystem.get_members(_game_state).map(func(member: Dictionary) -> String: return member["id"])
	if _combat_companion_minis.keys() != ids:
		for old: Control in _combat_companion_minis.values():
			stage.remove_child(old)
			old.queue_free()
		_combat_companion_minis.clear()
		for id: String in ids:
			var paths: Array = HexMapView.COMPANION_PIECES[id]
			var tex: Texture2D = _load_cached_item_texture(paths[0])
			_combat_companion_minis[id] = _build_miniature_piece_widget(tex if tex != null else _load_cached_item_texture(paths[1]), null, Vector2.ZERO)
			stage.add_child(_combat_companion_minis[id])
	var piece_size: Vector2 = stage.custom_minimum_size * COMBAT_COMPANION_SCALE
	var people: int = 0
	for id: String in ids:
		var is_dog: bool = id == CompanionSystem.DOG
		var mini: Control = _combat_companion_minis[id]
		mini.size = piece_size
		mini.position = stage.custom_minimum_size * (Vector2(0.5, 0.5) + (COMBAT_COMPANION_SPOTS["dog" if is_dog else "person"][0 if is_dog else people] as Vector2)) - piece_size * 0.5
		people += 0 if is_dog else 1
	var order: Array = _combat_companion_minis.values()
	order.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y)
	for i: int in range(order.size()): # 멀리 선 말부터 그리고 생존자를 맨 앞에 둔다
		stage.move_child(order[i], i)


func _build_enemy_slot(index: int, e: Dictionary, is_target: bool, finished: bool, slot_width: float, is_compact: bool) -> Control:
	var is_alive: bool = bool(e.get("alive", false)) and int(e.get("hp", 0)) > 0
	var e_name: String = str(_active_combat_session.call("get_enemy_display_name", index))
	var slot: VBoxContainer = VBoxContainer.new()
	slot.name = "EnemyUnitCard_%d" % index
	slot.custom_minimum_size = Vector2(slot_width, 0.0)
	slot.alignment = BoxContainer.ALIGNMENT_BEGIN # 예고 문장이 두 줄이 되어도 적들의 발밑 높이가 맞는다
	slot.add_theme_constant_override("separation", 2)

	var tag: Label = _create_combat_strip_label("", 12, COLOR_MUTED)
	if not is_alive:
		tag.text = _tr("ui.combat.defeated", "처치됨")
	elif is_target:
		tag.text = _tr("ui.combat.target", "대상")
		tag.add_theme_color_override("font_color", COLOR_WARN)
	elif not finished and slot_width >= 100.0:
		tag.text = _tr("ui.combat.click_target", "눌러서 지정")
	if is_compact: # 두 줄로 설 때는 과녁 표시만으로 대상을 알린다
		tag.free()
	else:
		slot.add_child(tag)

	var unit_k: float = _get_combat_unit_scale()
	var piece_px: float = minf(slot_width - 10.0, 82.0 if is_compact else (164.0 if is_target else 140.0) * unit_k)
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(piece_px, 86.0 if is_compact else minf(slot_width, COMBAT_PIECE_PX * unit_k))
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(stage)
	if is_target:
		var reticle: Control = _build_target_reticle()
		reticle.anchor_left = -0.06
		reticle.anchor_right = 1.06
		reticle.anchor_top = 0.60
		reticle.anchor_bottom = 1.04 if unit_k <= 1.0 else 1.0 # 큰 말의 과녁이 아래 이름을 덮지 않게 한다
		reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(reticle)
	var mini_widget: Control = _build_miniature_piece_widget(
		_get_enemy_piece_texture(str(e.get("id", "zombie"))),
		_get_base_ring_texture(e.get("threat_level", e.get("threat_label", "low"))),
		Vector2(piece_px, piece_px)
	)
	mini_widget.anchor_top = 1.0
	mini_widget.anchor_bottom = 1.0
	mini_widget.offset_top = -piece_px - 4.0
	mini_widget.offset_bottom = -4.0
	if not is_alive:
		mini_widget.modulate = Color(0.65, 0.62, 0.58, 0.55)
	stage.add_child(mini_widget)
	if is_target:
		var brackets: Control = _build_target_brackets()
		brackets.set_anchors_preset(Control.PRESET_FULL_RECT)
		brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(brackets)
	if is_alive and not finished:
		stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		stage.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				select_combat_target.call_deferred(index) # 슬롯을 다시 만들므로 입력 처리가 끝난 뒤 바꾼다
		)

	var btn: Button = Button.new()
	btn.name = "EnemyTarget_%d" % index
	btn.clip_text = true
	btn.disabled = not is_alive or finished
	btn.text = "%s%s\nHP %d/%d" % ["▶ " if is_target else "", e_name, int(e.get("hp", 0)), maxi(1, int(e.get("max_hp", 14)))]
	btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	btn.add_theme_constant_override("line_spacing", -2)
	var hover_style: StyleBox = UiThemeB.create_button_style(Color(UiThemeB.COLOR_GOLD_SOFT, 0.8), UiThemeB.COLOR_GOLD, 1, 6, 2.0, 1.0)
	var flat_style: StyleBox = UiThemeB.create_button_style(Color(UiThemeB.COLOR_CREAM, 0.0), Color(UiThemeB.COLOR_GOLD, 0.0), 1, 6, 2.0, 1.0)
	for state: String in ["normal", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, flat_style)
	for state: String in ["hover", "pressed"]:
		btn.add_theme_stylebox_override(state, hover_style)
	for color_key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		btn.add_theme_color_override(color_key, UiThemeB.COLOR_INK)
	btn.add_theme_color_override("font_disabled_color", COLOR_MUTED)
	btn.pressed.connect(func() -> void: select_combat_target.call_deferred(index))
	slot.add_child(btn)
	_combat_target_buttons.append(btn)
	var gauge: CombatGauge = CombatGauge.new(Vector2(minf(slot_width - 28.0, 120.0), 10.0), UiThemeB.COLOR_WARN)
	gauge.name = "HpGauge"
	gauge.set_value(int(e.get("hp", 0)), int(e.get("max_hp", 14)))
	slot.add_child(gauge)

	var intent: Label = _create_combat_strip_label(_format_combat_intent_label(StringName(e.get("next_intent", &"strike"))) if is_alive and not finished else "", 11, COLOR_CAUTION)
	if is_compact:
		intent.tooltip_text = intent.text
		intent.text = intent.text.get_slice("(", 0).get_slice("（", 0).strip_edges() if is_alive else _tr("ui.combat.defeated", "처치됨")
		intent.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		intent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intent.add_theme_constant_override("line_spacing", -6)
	slot.add_child(intent)
	for node: Node in slot.find_children("*", "", true, false): # 배경의 나무 위에서도 글자가 읽히게 한다
		if node is Label or node is Button:
			(node as Control).add_theme_constant_override("outline_size", 5)
			(node as Control).add_theme_color_override("font_outline_color", UiThemeB.COLOR_CREAM)
	return slot


## 맨 아래 바로 쓰기 버튼 (썸네일 · 이름 x수량 · 효과). 누르면 바로 1개를 쓴다.
func _refresh_combat_item_chips(finished: bool) -> void:
	_clear_container_children(_combat_chip_box)
	var chips: Array[Dictionary] = []
	if not finished:
		chips = get_combat_chip_entries()
	_combat_chip_box.visible = not chips.is_empty()
	(_combat_chip_box.get_parent() as Control).visible = not finished
	var active_flee: int = int((_active_combat_session.get("player") as Dictionary).get("item_flee_bonus_pct", 0))
	for chip: Dictionary in chips:
		var flee_pct: int = int(chip["flee_pct"])
		var is_used: bool = flee_pct > 0 and active_flee >= flee_pct
		var btn: Button = Button.new()
		btn.name = "CombatChip_%s" % str(chip["id"])
		btn.icon = _get_item_art_texture(chip["card"] as Dictionary)
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(1.0, 54.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.disabled = is_used
		btn.text = "%s x%d\n%s" % [_get_item_display_name(chip["card"], false), int(chip["count"]), _tr("ui.combat.in_use", "사용 중") if is_used else (_tr("ui.combat.flee_bonus", "도주 +%d%%", [flee_pct]) if flee_pct > 0 else _tr("ui.combat.hp_bonus", "체력 +%d", [int(chip["hp"])]))]
		UiThemeB.apply_button_theme(btn, &"pill")
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var box: StyleBox = btn.get_theme_stylebox(state)
			box.content_margin_top = 1.0
			box.content_margin_bottom = 1.0
			box.content_margin_left = 14.0
			box.content_margin_right = 6.0
		btn.add_theme_constant_override("icon_max_width", 46)
		btn.add_theme_constant_override("line_spacing", -5)
		btn.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		btn.pressed.connect(_on_quick_combat_item_pressed.bind(int(chip["index"])), CONNECT_DEFERRED)
		_combat_chip_box.add_child(btn)


## 가운데 판정판 자리에 겹쳐 여는 전투 기록. 적과 행동 버튼은 그대로 보여 기록을 보면서 싸울 수 있다.
func _build_combat_log_panel(arena_row: HBoxContainer) -> void:
	_combat_log_panel = PanelContainer.new()
	_combat_log_panel.name = "CombatLogPanel"
	_combat_log_panel.visible = false
	_combat_log_panel.custom_minimum_size = Vector2(COMBAT_CENTER_WIDTH, 0.0)
	_combat_log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_panel.size_flags_stretch_ratio = 2.0
	_combat_log_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(UiThemeB.COLOR_SAND, 0.96), UiThemeB.COLOR_WOOD_LIGHT, 1, 8, 12.0, 6.0))
	arena_row.add_child(_combat_log_panel)
	var log_vbox: VBoxContainer = VBoxContainer.new()
	log_vbox.add_theme_constant_override("separation", 4)
	_combat_log_panel.add_child(log_vbox)
	_combat_modifier_label = _create_combat_strip_label("", 18, UiThemeB.COLOR_INK)
	_combat_modifier_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_vbox.add_child(_combat_modifier_label)
	log_vbox.add_child(_create_hairline())
	_combat_log_scroll = _create_scroll()
	_combat_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_vbox.add_child(_combat_log_scroll)
	_combat_log_lines_box = VBoxContainer.new()
	_combat_log_lines_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combat_log_lines_box.add_theme_constant_override("separation", 2)
	_combat_log_scroll.add_child(_combat_log_lines_box)


func is_combat_log_open() -> bool:
	return _combat_log_open and is_manual_combat_active()


func toggle_combat_log() -> bool:
	_combat_log_open = not _combat_log_open and _active_combat_session != null
	_refresh_combat_log()
	return _combat_log_open


func _refresh_combat_log() -> void:
	_combat_dice_panel.visible = not _combat_log_open
	_combat_log_panel.visible = _combat_log_open
	UiThemeB.apply_button_theme(_combat_log_button, &"gold" if _combat_log_open else &"pill")
	if not _combat_log_open:
		return
	_clear_container_children(_combat_log_lines_box)
	for line: Dictionary in get_combat_log_lines():
		var label: Label = _create_combat_strip_label(str(line["text"]), 18, line["color"] as Color)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_combat_log_lines_box.add_child(label)
		if line.has("detail"):
			var detail: Label = _create_combat_strip_label("   " + str(line["detail"]).replace("\n", "\n   "), 18, COLOR_MUTED)
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_combat_log_lines_box.add_child(detail)
	# 줄 높이가 정해진 다음 프레임에 가장 최근 기록으로 내린다
	if is_inside_tree():
		await get_tree().process_frame
		if is_instance_valid(_combat_log_scroll):
			_combat_log_scroll.scroll_vertical = int(_combat_log_scroll.get_v_scroll_bar().max_value)


## 이번 전투의 기록. 턴 제목 아래에 누가 누구를 어떻게 했는지 한 줄씩 적는다. [{"text", "color"}]
func get_combat_log_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if _active_combat_session == null:
		return lines
	var last_turn: int = -1
	for report: Dictionary in _active_combat_session.call("get_turn_log") as Array[Dictionary]:
		if StringName(report["action"]) == &"use_item":
			lines.append({"text": _tr("ui.combat.log_item", "%s 사용", [_get_item_display_name(report["item_card"], false)]), "color": COLOR_OK})
			continue
		if int(report["turn"]) != last_turn:
			last_turn = int(report["turn"])
			lines.append({"text": _tr("ui.combat.log_turn", "%d턴", [last_turn]), "color": COLOR_MUTED})
		if StringName(report["action"]) == &"focus":
			lines.append({"text": _tr("ui.combat.log_focus", "집중: 다음 굴림 +%d", [int(_active_combat_session.call("get_focus_value"))]), "color": COLOR_OK})
			continue
		if bool(report.get("is_reroll", false)):
			lines.append({"text": _tr("ui.combat.log_reroll", "행동력을 써서 다시 굴림"), "color": COLOR_CAUTION})
		for event: Dictionary in report["events"] as Array:
			var line: Dictionary = _format_combat_log_event(event)
			if event.has("mods"):
				line["detail"] = _format_roll_detail(event)
			lines.append(line)
	if lines.is_empty():
		lines.append({"text": _tr("ui.combat.log_empty", "아직 주고받은 공격이 없습니다."), "color": COLOR_MUTED})
	return lines


## 기록의 둘째 줄: 양쪽 주사위와 보정, 맞았으면 피해 계산까지.
func _format_roll_detail(event: Dictionary) -> String:
	var is_flee: bool = event["action"] == &"flee"
	var text: String = "%d (%s) : %d (%s)" % [
		int(event["flee_die" if is_flee else "hit_die"]), _format_combat_mods(event["mods"]),
		int(event["pursuit_die" if is_flee else "evade_die"]), _format_combat_mods(event["foe_mods"]),
	]
	if bool(event.get("hit", false)):
		text += "\n" + _tr("ui.combat.row_hurt", "피해 %d", [int(event["damage"])]) + " = " + _format_damage_detail(event)
	return text


func _format_combat_assist(event: Dictionary) -> Dictionary:
	var key: String = "ui.combat.log_assist_kill" if int(event["target_hp"]) <= 0 else "ui.combat.log_assist"
	var foe_name: String = str(_active_combat_session.call("get_enemy_display_name", int(event["target_index"]))) if _active_combat_session != null else tr(str(event["target_name"]))
	return {"text": _tr(key, "", [_get_companion_name(event["companion"]), foe_name, int(event["damage"])]), "color": COLOR_OK}


func _format_combat_log_event(event: Dictionary) -> Dictionary:
	if event["action"] == &"assist":
		return _format_combat_assist(event)
	var is_player: bool = event["actor"] == &"player"
	var enemy_name: String = str(_active_combat_session.call("get_enemy_display_name", int(event.get("target_index" if is_player else "enemy_index", 0))))
	if event["action"] == &"flee":
		var rolls: Array = [int(event["flee_total"]), int(event["pursuit_total"])]
		if bool(event["escaped"]):
			return {"text": _tr("ui.combat.log_flee_ok", "나: 도주 성공 (%d 대 %d)", rolls), "color": COLOR_OK}
		return {"text": _tr("ui.combat.log_flee_fail", "나: 도주 실패 (%d 대 %d)", rolls), "color": COLOR_WARN}
	if event["action"] == &"splash":
		return {"text": _tr("ui.combat.log_splash", "산탄 → %s: 피해 %d", [enemy_name, int(event["damage"])]), "color": COLOR_OK}
	if not event.has("hit_die"):
		return {"text": _tr("ui.combat.log_guard", "%s: 방어 태세", [enemy_name]), "color": COLOR_MUTED}
	var totals: Array = [int(event["attack_total"]), int(event["evade_total"])]
	if not bool(event["hit"]):
		if is_player:
			return {"text": _tr("ui.combat.log_my_miss", "나 → %s: 빗나감 (%d 대 %d)", [enemy_name] + totals), "color": COLOR_MUTED}
		return {"text": _tr("ui.combat.log_foe_miss", "%s → 나: 빗나감 (%d 대 %d)", [enemy_name] + totals), "color": COLOR_MUTED}
	if not is_player:
		return {"text": _tr("ui.combat.log_foe_hit", "%s → 나: 피해 %d (%d 대 %d)", [enemy_name, int(event["damage"])] + totals), "color": COLOR_WARN}
	if int(event["target_hp"]) <= 0:
		return {"text": _tr("ui.combat.log_my_kill", "나 → %s: 피해 %d, 처치 (%d 대 %d)", [enemy_name, int(event["damage"])] + totals), "color": COLOR_OK}
	return {"text": _tr("ui.combat.log_my_hit", "나 → %s: 피해 %d (%d 대 %d)", [enemy_name, int(event["damage"])] + totals), "color": COLOR_OK}


## 결과판 맨 아래 한 줄: 쓴 아이템의 이름이나, 산탄처럼 여럿을 맞혔을 때의 합계. 적을 것이 없으면 비운다.
func _format_combat_result_line(report: Dictionary) -> String:
	if report.is_empty():
		return ""
	if StringName(report["action"]) == &"use_item":
		return _tr("ui.combat.log_item", "%s 사용", [_get_item_display_name(report["item_card"], false)])
	var mine: Array = (report["events"] as Array).filter(func(event: Dictionary) -> bool: return event["actor"] == &"player")
	var add_damage: Callable = func(sum: int, event: Dictionary) -> int: return sum + int(event.get("damage", 0))
	var parts: PackedStringArray = PackedStringArray()
	if mine.size() >= 2:
		parts.append(_tr("ui.combat.dealt", "준 피해 %d", [mine.reduce(add_damage, 0)]))
	var assists: Array = (report["events"] as Array).filter(func(event: Dictionary) -> bool: return event["actor"] == &"companion")
	if not assists.is_empty():
		parts.append(_tr("ui.combat.assist_total", "", [assists.reduce(add_damage, 0)]))
	return " · ".join(parts)


## 가운데에 보여 줄 마지막 행동. 집중은 굴림이 아니므로 그 전 결과를 그대로 둔다.
func _get_last_combat_report() -> Dictionary:
	var turn_log: Array = _active_combat_session.call("get_turn_log") as Array
	for i: int in range(turn_log.size() - 1, -1, -1):
		if StringName(turn_log[i]["action"]) != &"focus":
			return turn_log[i]
	return {}


## 결과판에 내 주사위와 적들의 공격을 적는다. 사건 번호마다 그 결과를 보여 주는 줄을 돌려준다.
func _fill_combat_result(report: Dictionary) -> Dictionary:
	_clear_container_children(_combat_result_box)
	var rows: Dictionary = {}
	if report.is_empty() or StringName(report["action"]) == &"use_item":
		return rows
	var events: Array = report["events"] as Array
	var foe_indices: Array = range(events.size()).filter(func(i: int) -> bool: return events[i]["actor"] == &"enemy")
	for i: int in range(events.size()):
		var event: Dictionary = events[i] as Dictionary
		if event["actor"] == &"player" and event["action"] != &"splash":
			rows[i] = _create_attack_result(event)
			_combat_result_box.add_child(rows[i])
	if foe_indices.is_empty():
		return rows
	if not rows.is_empty():
		_combat_result_box.add_child(_create_hairline())
	var taken: int = foe_indices.reduce(func(sum: int, i: int) -> int: return sum + int(events[i].get("damage", 0)), 0)
	_combat_result_box.add_child(_create_combat_strip_label("%s · %s" % [_tr("ui.combat.row_defense", "방어"), _tr("ui.combat.taken", "받은 피해 %d", [taken])], 18, UiThemeB.COLOR_WOOD_DARK))
	var shown: int = foe_indices.size() if foe_indices.size() <= COMBAT_DEFENSE_ROW_LIMIT else COMBAT_DEFENSE_ROW_LIMIT - 1
	for i: int in foe_indices.slice(0, shown):
		rows[i] = _create_defense_result(events[i])
		_combat_result_box.add_child(rows[i])
	if shown < foe_indices.size():
		var rest: Array = foe_indices.slice(shown)
		var rest_damage: int = rest.reduce(func(sum: int, i: int) -> int: return sum + int(events[i].get("damage", 0)), 0)
		var more: Label = _create_combat_strip_label(_tr("ui.combat.more_foes", "외 %d체의 공격: 피해 %d", [rest.size(), rest_damage]), 18, COLOR_WARN if rest_damage > 0 else COLOR_MUTED)
		_combat_result_box.add_child(more)
		rows[rest[-1]] = more
	return rows


## 내 행동의 결과: 주사위 + 보정 = 합계를 양쪽에 놓고, 어떤 보정인지와 명중·피해를 아래에 적는다.
func _create_attack_result(event: Dictionary) -> Control:
	var is_flee: bool = event["action"] == &"flee"
	var is_success: bool = bool(event["escaped"] if is_flee else event["hit"])
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "AttackResult"
	box.add_theme_constant_override("separation", 0)
	var dice_row: HBoxContainer = HBoxContainer.new()
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.add_theme_constant_override("separation", 6)
	box.add_child(dice_row)
	var sides: Array = [
		[int(event["flee_die" if is_flee else "hit_die"]), event["mods"], int(event["flee_total" if is_flee else "attack_total"])],
		[int(event["pursuit_die" if is_flee else "evade_die"]), event["foe_mods"], int(event["pursuit_total" if is_flee else "evade_total"])],
	]
	for i: int in range(2):
		if i == 1:
			dice_row.add_child(_create_combat_shrink_label(_tr("ui.combat.versus", "대"), 20, COLOR_MUTED))
		dice_row.add_child(_create_die_icon(sides[i][0], 42.0))
		dice_row.add_child(_create_combat_shrink_label(_format_signed(_sum_combat_mods(sides[i][1])), 20, UiThemeB.COLOR_GOLD_DARK))
		dice_row.add_child(_create_combat_shrink_label("= %d" % sides[i][2], 24, UiThemeB.COLOR_INK))
	var foe_name: String = str(_active_combat_session.call("get_enemy_display_name", int(event["target_index"])))
	for pair: Array in [[_tr("ui.combat.me", "나"), event["mods"]], [foe_name, event["foe_mods"]]]:
		# 보정마다 라벨을 따로 두어, 줄이 넘어가도 이름과 숫자가 갈라지지 않게 한다
		var mods_row: HFlowContainer = HFlowContainer.new()
		mods_row.alignment = FlowContainer.ALIGNMENT_CENTER
		mods_row.add_theme_constant_override("h_separation", 12)
		mods_row.add_theme_constant_override("v_separation", 0)
		box.add_child(mods_row)
		mods_row.add_child(_create_combat_shrink_label(str(pair[0]), 18, COLOR_MUTED))
		for mod: Dictionary in pair[1] as Array:
			mods_row.add_child(_create_combat_shrink_label(_format_combat_mod(mod), 18, UiThemeB.COLOR_INK))
	var text: String = ""
	if is_flee:
		text = _tr("ui.dice.escaped", "도주 성공") if is_success else _tr("ui.dice.caught", "도주 실패")
	else:
		text = _tr("ui.dice.hit", "명중! 피해 %d", [int(event["damage"])]) if is_success else _tr("ui.combat.miss", "빗나감")
	if bool(event.get("is_reroll", false)):
		text = "%s · %s" % [_tr("ui.combat.rerolled", "다시 굴림"), text]
	box.add_child(_create_combat_strip_label(text, 26, COLOR_OK if is_success else COLOR_CAUTION))
	if is_success and not is_flee:
		box.add_child(_create_combat_strip_label(_format_damage_detail(event), 18, COLOR_MUTED))
	return box


## "주사위 4 · 공격력 +8 · 방어 -1"
func _format_damage_detail(event: Dictionary) -> String:
	return _tr("ui.combat.damage_detail", "주사위 %d · 공격력 %s · 방어 %s", [int(event["damage_die"]), _format_signed(int(event["power"])), _format_signed(-int(event["defense"]))])


func _create_combat_shrink_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = _create_combat_strip_label(text, font_size, color)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return label


## 적 한 명의 공격을 막은 결과 한 줄: 이름, 적 주사위와 보정, 내 주사위와 보정, 피해.
func _create_defense_result(event: Dictionary) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "DefenseResult"
	row.add_theme_constant_override("separation", 4)
	var foe: Label = _create_combat_strip_label(str(_active_combat_session.call("get_enemy_display_name", int(event["enemy_index"]))), 18, UiThemeB.COLOR_INK)
	foe.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	foe.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(foe)
	var text: String = _tr("ui.combat.row_guard", "방어 태세")
	var color: Color = COLOR_MUTED
	if event.has("hit_die"):
		row.add_child(_create_die_icon(int(event["hit_die"]), 26.0))
		row.add_child(_create_combat_shrink_label(_format_signed(_sum_combat_mods(event["mods"])), 18, UiThemeB.COLOR_GOLD_DARK))
		row.add_child(_create_combat_shrink_label(_tr("ui.combat.versus", "대"), 18, COLOR_MUTED))
		row.add_child(_create_die_icon(int(event["evade_die"]), 26.0))
		row.add_child(_create_combat_shrink_label(_format_signed(_sum_combat_mods(event["foe_mods"])), 18, UiThemeB.COLOR_GOLD_DARK))
		text = _tr("ui.combat.row_hurt", "피해 %d", [int(event["damage"])]) if bool(event["hit"]) else _tr("ui.combat.row_dodged", "피함")
		color = COLOR_WARN if bool(event["hit"]) else COLOR_OK
	var result: Label = _create_combat_strip_label(text, 20, color)
	result.size_flags_horizontal = Control.SIZE_SHRINK_END
	result.custom_minimum_size.x = 72.0
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(result)
	return row


func _create_die_icon(face: int, px: float) -> TextureRect:
	var die: TextureRect = TextureRect.new()
	die.texture = load(DiceRollCard.FACE_PATH % clampi(face, 1, 6)) as Texture2D
	die.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	die.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	die.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	die.custom_minimum_size = Vector2(px, px)
	die.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return die


## 총은 "잔탄 4/6"이나 "탄약 없음", 나머지는 "내구 12"로 적는다.
func _format_durability(card: Dictionary) -> String:
	var card_id: String = str(card.get("id", ""))
	if not GameStateScript.is_firearm(card_id):
		return "내구 %d" % int(card.get("durability", 0))
	var ammo_max: int = GameStateScript.get_max_durability(card_id)
	var ammo: int = int(card.get("durability", ammo_max))
	return _tr("ui.item.ammo", "잔탄 %d/%d", [ammo, ammo_max]) if ammo > 0 else _tr("ui.item.no_ammo", "탄약 없음")


## 이번 전투에서 닳거나 부러진 장비를 알리는 문장들
func _get_gear_wear_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if _active_combat_session == null:
		return lines
	for worn: Dictionary in _active_combat_session.get("gear_wear") as Array:
		var weapon_name: String = _get_item_display_name(worn["card"], false)
		if bool(worn.get("is_firearm", false)):
			lines.append(_tr("ui.combat.gun_empty" if int(worn["left"]) <= 0 else "ui.combat.gun_used", "%s 탄약 -%d (잔탄 %d/%d)", [weapon_name, int(worn["used"]), int(worn["left"]), int(worn["max"])]))
		elif bool(worn["broken"]):
			lines.append(_tr("ui.combat.weapon_broken", "%s 부러짐 (내구도 -%d)", [weapon_name, int(worn["used"])]))
		else:
			lines.append(_tr("ui.combat.weapon_wear", "%s 내구도 -%d (남은 내구도 %d/%d)", [weapon_name, int(worn["used"]), int(worn["left"]), int(worn["max"])]))
	return lines


## 사람을 쓰러뜨리고 이긴 뒤의 죄책감. 사람이 없었으면 빈 문자열.
func _get_guilt_line() -> String:
	var guilt: Dictionary = _active_combat_session.call("get_result")["guilt"] if _active_combat_session != null else {}
	if guilt.is_empty():
		return ""
	return _tr("ui.combat.guilt", "", [int(guilt["sanity"]), int(guilt["people"])]) if int(guilt["sanity"]) > 0 else _tr("ui.combat.guilt_none")


func _refresh_manual_combat_ui() -> void:
	if not _ui_built or _combat_session_panel == null or _active_combat_session == null or _is_combat_motion:
		return
	var finished: bool = bool(_active_combat_session.call("is_finished"))
	var turn_num: int = int(_active_combat_session.get("turn_count"))
	var src_lbl: String = str(_active_combat_session.get("source_label"))
	var outcome_val: StringName = StringName(_active_combat_session.get("outcome"))
	var cur_ap: int = _get_current_ap()
	var max_ap_val: int = int(_game_state.get("max_ap")) if (_game_state != null and _game_state.get("max_ap") != null) else 4

	var title_suffix: String = _tr("ui.combat.turn", "%d턴", [maxi(1, turn_num + (0 if finished else 1))])
	if finished:
		match outcome_val:
			&"victory":
				title_suffix = _tr("ui.combat.victory", "승리!")
			&"fled":
				title_suffix = _tr("ui.dice.escaped", "도주 성공")
			&"defeat":
				title_suffix = _tr("ui.combat.defeat", "패배")
	var foe_count: int = (_active_combat_session.get("enemies") as Array).size()
	var foe_text: String = str(_active_combat_session.call("get_enemy_display_name", 0))
	if foe_count > 2: # 적이 많으면 이름을 다 늘어놓지 않는다
		foe_text = _tr("ui.sleep.attackers", "%s 외 %d체", [str(((_active_combat_session.get("enemies") as Array)[0] as Dictionary).get("name", "적")), foe_count - 1])
	elif foe_count == 2:
		foe_text += " & " + str(_active_combat_session.call("get_enemy_display_name", 1))
	_combat_header_label.text = _tr("ui.combat.title", "전투: %s · %s", [foe_text, title_suffix])
	_combat_header_label.tooltip_text = src_lbl

	# 좌측 생존자 말 카드 갱신
	var p_dict: Dictionary = _active_combat_session.get("player") as Dictionary
	var p_hp: int = int(p_dict.get("hp", 0))
	var p_max_hp: int = maxi(1, int(p_dict.get("max_hp", 100)))
	_combat_player_piece_label.text = _tr("ui.combat.survivor", "생존자")
	_set_combat_player_hp(p_hp, p_max_hp)
	_combat_ap_gauge.segments = maxi(max_ap_val, cur_ap) # 무리해서 최대치를 넘었으면 칸도 늘린다
	_combat_ap_gauge.set_value(cur_ap, maxi(max_ap_val, cur_ap))
	_combat_ap_value_label.text = "%d/%d" % [cur_ap, max_ap_val]

	# 적 1~N명 슬롯 재구성 (인원이 많으면 폭을 나눠 줄인다)
	_clear_container_children(_combat_targets_row)
	_combat_target_buttons.clear()
	var enemies_arr: Array = _active_combat_session.get("enemies") as Array
	var sel_idx: int = int(_active_combat_session.get("selected_target_index"))
	# 한 줄에 다 서지 못하면 두 줄로 나눠 세운다
	_layout_combat_stage()
	var unit_k: float = _get_combat_unit_scale()
	var area_width: float = _root_control.size.x - COMBAT_CENTER_WIDTH - COMBAT_SIDE_WIDTH - maxf(0.0, COMBAT_PIECE_PX * unit_k - 190.0) - (0.0 if unit_k <= 1.0 else 8.0)
	var foe_total: int = maxi(1, enemies_arr.size())
	var is_two_rows: bool = foe_total > 1 and area_width / float(foe_total) < COMBAT_SLOT_MIN_WIDTH
	_combat_targets_row.columns = ceili(foe_total / 2.0) if is_two_rows else foe_total
	var slot_width: float = clampf(area_width / float(_combat_targets_row.columns) - 6.0, 72.0, 200.0 * unit_k)
	for i: int in range(enemies_arr.size()):
		var is_target: bool = i == sel_idx and bool((enemies_arr[i] as Dictionary).get("alive", false)) and not finished
		_combat_targets_row.add_child(_build_enemy_slot(i, enemies_arr[i] as Dictionary, is_target, finished, slot_width, is_two_rows))

	# 명중률·도주율·예상 피해 바 & 중앙 콜아웃
	var hit_info: Dictionary = _active_combat_session.call("compute_hit_chance") as Dictionary
	var flee_info: Dictionary = _active_combat_session.call("compute_flee_chance") as Dictionary
	var hit_pct: int = int(hit_info.get("percent", 0))
	var flee_pct: int = int(flee_info.get("percent", 0))
	var target: Dictionary = _active_combat_session.call("get_selected_target") as Dictionary
	_combat_modifier_label.text = _tr("ui.combat.modifier", "지금 공격 보정")
	if not target.is_empty():
		_combat_modifier_label.text += "\n" + _format_combat_mods((_active_combat_session.call("get_attack_spec", target) as Dictionary)["mods"] as Array)
	var held_weapon: Dictionary = _game_state.call("get_combat_weapon") as Dictionary if _game_state != null and _game_state.has_method("get_combat_weapon") else {}
	var max_durability: int = GameStateScript.get_max_durability(str(held_weapon.get("id", "")))
	if max_durability > 0:
		var durability_left: int = int(held_weapon.get("durability", max_durability))
		_combat_modifier_label.text += "\n" + (_format_durability(held_weapon) if GameStateScript.is_firearm(str(held_weapon["id"])) else _tr("ui.combat.durability", "내구도 %d/%d", [durability_left, maxi(max_durability, durability_left)]))
	_combat_hit_chance_label.text = _tr("ui.combat.attack_hit", "명중률 %d%%", [hit_pct])
	var hit_color: Color = COLOR_OK if hit_pct >= 65 else (COLOR_CAUTION if hit_pct >= 40 else COLOR_WARN)
	_combat_hit_chance_label.add_theme_color_override("font_color", hit_color.darkened(0.35)) # 황금색 버튼 위에서도 읽히게 짙게 쓴다

	var min_d: int = 1
	var max_d: int = 6
	var avg_d: int = 0
	if _active_combat_session.has_method("compute_expected_damage"):
		var exp_dmg: Dictionary = _active_combat_session.call("compute_expected_damage") as Dictionary
		min_d = int(exp_dmg.get("min_dmg", 1))
		max_d = int(exp_dmg.get("max_dmg", 6))
		avg_d = int(exp_dmg.get("avg_dmg", 0))
	_combat_expected_dmg_label.text = _tr("ui.combat.attack_dmg", "예상 피해 %d-%d", [min_d, max_d])
	_combat_modifier_label.text += "\n" + _tr("ui.combat.roll_need", "평균 피해 %d", [avg_d])
	_combat_modifier_label.text = _combat_modifier_label.text.replace("\n", " · ")
	_combat_attack_button.text = _tr("ui.combat.attack", "공격 (주사위)")
	if GameStateScript.is_firearm(str(held_weapon.get("id", ""))):
		_combat_attack_button.text += " · " + _format_durability(held_weapon)
	if _combat_flee_sub_label != null:
		_combat_flee_sub_label.text = _tr("ui.combat.flee_sub", "성공률 %d%% (옆 칸으로 후퇴)", [flee_pct])
		if bool(_active_combat_session.call("has_robber")) and int(_game_state.call("get_card_count")) > 0:
			_combat_flee_sub_label.text = _tr("ui.combat.flee_robbed", "성공률 %d%% (아이템 1개를 빼앗김)", [flee_pct])

	# 방금 굴린 주사위와 공격·방어 결과
	var last_report: Dictionary = _get_last_combat_report()
	_fill_combat_result(last_report)
	var snap: Dictionary = _active_combat_session.get("last_dice_snapshot") as Dictionary
	if snap.is_empty():
		var ec_d: Dictionary = _active_combat_session.call("get_entry_cost_info") as Dictionary if _active_combat_session.has_method("get_entry_cost_info") else {}
		var ec_hp: int = int(ec_d.get("hp_penalty", 0))
		var ec_ap: int = int(ec_d.get("ap_spent", 0))
		if ec_hp > 0:
			_combat_dice_summary_label.text = _tr("ui.combat.entry_hp", "전투 돌입 (AP 부족 HP -%d)", [ec_hp])
		elif ec_ap > 0:
			_combat_dice_summary_label.text = _tr("ui.combat.entry_ap", "전투 돌입 (AP -%d)", [ec_ap])
		else:
			_combat_dice_summary_label.text = _tr("ui.combat.ambush", "적의 기습! 싸워야 턴이 끝납니다.") if _is_turn_ending else _tr("ui.combat.pick_action", "공격, 아이템 사용, 도주 중에서 고르세요. (AP 0)")
	else:
		_combat_dice_summary_label.text = _format_combat_result_line(last_report)
	if finished:
		for wear_line: String in _get_gear_wear_lines():
			_combat_dice_summary_label.text += "\n" + wear_line
		_combat_dice_summary_label.text += "\n" + _get_guilt_line()
		_combat_dice_summary_label.text = _combat_dice_summary_label.text.strip_edges()
	_combat_dice_summary_label.visible = not _combat_dice_summary_label.text.is_empty()

	# 인라인 퀵 아이템 팝오버 갱신
	var usable_entries: Array[Dictionary] = get_combat_item_entries()
	var usable_count: int = usable_entries.size()
	if _combat_quick_item_panel != null and _combat_quick_item_flow != null:
		if finished or usable_count <= 0:
			_combat_quick_item_open = false
		_combat_quick_item_panel.visible = _combat_quick_item_open
		if _combat_quick_item_open:
			_clear_container_children(_combat_quick_item_flow)
			for entry: Dictionary in usable_entries:
				var inv_idx: int = int(entry.get("index", -1))
				var card_d: Dictionary = entry.get("card", {}) as Dictionary
				var eff_d: Dictionary = entry.get("effect", {}) as Dictionary
				var item_lbl: String = _get_item_display_name(card_d, false)
				var eff_hint: String = _tr("ui.combat.flee_bonus", "도주 +%d%%", [int(entry["flee_pct"])]) if entry.has("flee_pct") else _format_quick_item_effect_hint(eff_d)
				var q_btn: Button = Button.new()
				q_btn.name = "QuickItem_%d" % inv_idx
				q_btn.text = "%s (%s)" % [item_lbl, eff_hint]
				UiThemeB.apply_button_theme(q_btn, &"pill")
				q_btn.icon = _get_combat_item_icon(card_d)
				q_btn.add_theme_constant_override("icon_max_width", int(KIT_ICON_SIZE))
				q_btn.disabled = entry.has("flee_pct") and int(p_dict.get("item_flee_bonus_pct", 0)) >= int(entry["flee_pct"])
				var cap_idx: int = inv_idx
				q_btn.pressed.connect(func(): _on_quick_combat_item_pressed(cap_idx))
				_combat_quick_item_flow.add_child(q_btn)

	# 3버튼 상태 갱신 (DEFEND 제외! 전투 중 공격/도주는 주사위 판정·AP 소모 0)
	_combat_use_item_button.text = _tr("ui.combat.use_item", "아이템 사용 (%d)", [usable_count])
	_combat_item_sub_label.text = _tr("ui.combat.item_sub", "AP 0 · 바로 사용")
	if usable_count <= 0:
		_combat_item_sub_label.text = _tr("ui.combat.no_item", "쓸 수 있는 아이템 없음")
	elif usable_count == 1: # 하나뿐이면 누르는 즉시 쓰므로 무엇인지 알려 준다
		var only: Dictionary = usable_entries[0]
		_combat_item_sub_label.text = "%s · %s" % [_get_item_display_name(only["card"], false), _tr("ui.combat.flee_bonus", "도주 +%d%%", [int(only["flee_pct"])]) if only.has("flee_pct") else _format_quick_item_effect_hint(only["effect"])]
	_combat_attack_button.disabled = finished
	_combat_use_item_button.disabled = finished or (usable_count <= 0)
	_combat_flee_button.disabled = finished
	_refresh_combat_item_chips(finished)
	_refresh_combat_ap_buttons(finished)
	# 전투가 끝나면 행동 버튼 자리를 종료 확인 버튼이 대신한다
	_combat_action_buttons_row.visible = not finished
	_combat_turn_prompt_label.text = _tr("ui.combat.over", "전투 종료") if finished else _tr("ui.combat.your_turn", "내 차례")

	# 턴 순서 바 갱신
	if _combat_turn_order_label != null and _active_combat_session.has_method("get_turn_order_names"):
		var order_names: Array = _active_combat_session.call("get_turn_order_names") as Array
		var joined_order: PackedStringArray = PackedStringArray()
		for n_v: Variant in order_names:
			joined_order.append(str(n_v))
		_combat_turn_order_label.visible = not finished
		_combat_turn_order_label.text = _tr("ui.combat.turn_order", "턴 순서: %s", [" → ".join(joined_order)])

	_refresh_combat_log()
	_combat_session_close_button.visible = finished
	_combat_corner_close_button.visible = finished


func _on_manual_combat_attack_pressed() -> void:
	_combat_quick_item_open = false
	execute_manual_combat_action(&"attack")


func _on_manual_combat_use_item_pressed() -> void:
	var usable_entries: Array[Dictionary] = get_combat_item_entries()
	if usable_entries.size() >= 2:
		toggle_combat_quick_items()
		return
	_combat_quick_item_open = false
	execute_manual_combat_action(&"use_item", {"card_index": int(usable_entries[0]["index"])} if usable_entries.size() == 1 else {})


func _on_quick_combat_item_pressed(card_index: int) -> void:
	_combat_quick_item_open = false
	execute_manual_combat_action(&"use_item", {"card_index": card_index})


func _on_manual_combat_flee_pressed() -> void:
	_combat_quick_item_open = false
	execute_manual_combat_action(&"flee")


func _on_combat_intel_pressed() -> void:
	var target_id: String = ""
	if _active_combat_session != null and _active_combat_session.has_method("get_selected_target"):
		var t: Dictionary = _active_combat_session.call("get_selected_target") as Dictionary
		target_id = str(t.get("id", ""))
	open_enemy_intel_modal(target_id)


# ==============================================================================
# 시안 B Phase 2: 적 상세정보(도감 / Enemy Intel) 창
#                 (조우 목록, 위험도/베이스 링 컬러, 행동 패턴, 드롭 보상 xN)
# ==============================================================================
func is_enemy_intel_open() -> bool:
	return _enemy_intel_layer != null and is_instance_valid(_enemy_intel_layer) and _enemy_intel_layer.visible


func get_enemy_intel_entries(encountered_only: bool = false, search_query: String = "") -> Array[Dictionary]:
	var session_script: Variant = load(COMBAT_SESSION_SCRIPT_PATH)
	if session_script == null or not session_script.has_method("get_enemy_intel_catalog"):
		return []
	var enc_map: Dictionary = {}
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_encountered_enemies"):
		var raw_v: Variant = _game_state.call("get_encountered_enemies")
		if raw_v is Dictionary:
			enc_map = raw_v as Dictionary
	var all_entries: Array = session_script.call("get_enemy_intel_catalog", enc_map) as Array
	var q_lower: String = search_query.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for item: Variant in all_entries:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		if encountered_only and not bool(d.get("encountered", false)):
			continue
		if not q_lower.is_empty():
			var hay: String = "%s %s %s %s %s %s" % [
				str(d.get("id", "")),
				str(d.get("name", "")),
				str(d.get("threat_label", "")),
				str(d.get("threat_type", "")),
				str(d.get("habitats", "")),
				str(d.get("danger_stars", "")),
			]
			if not hay.to_lower().contains(q_lower):
				continue
		out.append(d.duplicate(true))
	return out


func set_enemy_intel_filter_encountered_only(encountered_only: bool) -> void:
	_enemy_intel_filter_encountered_only = encountered_only
	if is_enemy_intel_open():
		_refresh_enemy_intel_modal()


func set_enemy_intel_search_query(query: String) -> void:
	_enemy_intel_search_query = query.strip_edges()
	if _enemy_intel_search_input != null and is_instance_valid(_enemy_intel_search_input) and _enemy_intel_search_input.text != _enemy_intel_search_query:
		_enemy_intel_search_input.text = _enemy_intel_search_query
	if is_enemy_intel_open():
		_refresh_enemy_intel_modal()


func get_enemy_intel_search_query() -> String:
	return _enemy_intel_search_query


func select_enemy_intel(enemy_id: String) -> bool:
	var clean_id: String = enemy_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return false
	_enemy_intel_selected_id = clean_id
	_guide_subject = &"enemy"
	if is_enemy_intel_open():
		_refresh_enemy_intel_modal()
	return true


func open_enemy_intel_modal(initial_enemy_id: String = "") -> bool:
	if not _ui_built or _root_control == null:
		return false
	_ensure_enemy_intel_modal()
	if _enemy_intel_layer == null:
		return false
	var clean_id: String = initial_enemy_id.strip_edges().to_lower()
	if not clean_id.is_empty():
		_enemy_intel_selected_id = clean_id
		_guide_mode = &"enemy"
	_enemy_intel_layer.move_to_front()
	_enemy_intel_layer.visible = true
	_sync_board_chrome_for_modals()
	_refresh_enemy_intel_modal()
	return true


## 도감 목록을 전체·적·타일로 바꿔 본다. 전체에서는 고른 쪽의 설명을 그대로 이어 보여 준다.
func set_guide_mode(mode: StringName) -> void:
	_guide_mode = mode
	_refresh_enemy_intel_modal()


func open_tile_guide(terrain: StringName) -> bool:
	_guide_terrain = HexGrid.TERRAIN_RIVER if terrain == HexGrid.TERRAIN_WATER else terrain
	_guide_mode = &"tile"
	return open_enemy_intel_modal()


func close_enemy_intel_modal() -> void:
	if _enemy_intel_layer != null and is_instance_valid(_enemy_intel_layer):
		_enemy_intel_layer.visible = false
	_sync_board_chrome_for_modals()


## 선택한 칸에 있는 적 목록. entity의 count가 2 이상이면 그 수만큼 센다.
static func get_tile_enemy_list(summary: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var sources: Array = summary.get("entities", [summary.get("entity", {})]) as Array
	for source: Variant in sources:
		if not (source is Dictionary) or not HexGrid.HOSTILE_ENTITY_TYPES.has(StringName((source as Dictionary).get("type", &""))):
			continue
		var members: Array[Dictionary] = HexGrid.get_entity_members(source as Dictionary)
		for i: int in range(maxi(members.size(), int((source as Dictionary).get("count", 1)))):
			list.append(members[mini(i, members.size() - 1)])
	return list


## 적 아이콘을 최대 4개까지 늘어놓고 나머지는 +N으로 줄인다. 누르면 그 적의 도감이 열린다.
func _refresh_tile_enemy_icons(summary: Dictionary) -> void:
	_clear_container_children(_tile_enemy_icon_row)
	var enemies: Array[Dictionary] = get_tile_enemy_list(summary) if StringName(summary.get("visibility_name", &"visible")) == &"visible" else ([] as Array[Dictionary])
	for i: int in range(mini(enemies.size(), TILE_ENEMY_ICON_MAX)):
		_tile_enemy_icon_row.add_child(_create_tile_enemy_button(enemies[i], ""))
	if enemies.size() > TILE_ENEMY_ICON_MAX:
		_tile_enemy_icon_row.add_child(_create_tile_enemy_button(enemies[TILE_ENEMY_ICON_MAX], "+%d" % (enemies.size() - TILE_ENEMY_ICON_MAX)))
	_tile_enemy_icon_row.visible = not enemies.is_empty()


func _create_tile_enemy_button(enemy: Dictionary, badge_text: String) -> Button:
	var enemy_type: String = str(enemy.get("type", ""))
	var button: Button = Button.new()
	button.name = "TileEnemyMore" if not badge_text.is_empty() else "TileEnemyIcon"
	button.tooltip_text = "%s · %s" % [str(enemy.get("label", enemy_type)), _tr("ui.tile.enemy_tip", "누르면 적 도감을 봅니다")]
	button.custom_minimum_size = TILE_ENEMY_ICON_SIZE
	UiThemeB.apply_button_theme(button, &"pill")
	var portrait: Texture2D = _load_cached_item_texture("res://art/enemies/portrait_%s.png" % resolve_enemy_card_id(enemy_type, str(enemy.get("label", "")))) if badge_text.is_empty() else null
	if portrait != null:
		var icon: TextureRect = _create_icon_rect(portrait, 0.0)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		button.add_child(icon)
	else:
		button.text = badge_text if not badge_text.is_empty() else str(enemy.get("label", enemy_type)).left(1)
	button.pressed.connect(func() -> void:
		if not has_pending_map_event():
			open_enemy_intel_modal(enemy_type)
	)
	return button


func _add_intel_stat_cell(grid: GridContainer, key: String, title_txt: String) -> Label:
	var cell: PanelContainer = PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 6, 8.0, 4.0))
	grid.add_child(cell)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 1)
	cell.add_child(cv)

	var t_lbl: Label = Label.new()
	_bind_tr(t_lbl, "ui.intel.stat_%s" % key, title_txt)
	t_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	t_lbl.add_theme_color_override("font_color", COLOR_MUTED)
	cv.add_child(t_lbl)

	var v_lbl: Label = Label.new()
	v_lbl.text = "-"
	v_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	v_lbl.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	cv.add_child(v_lbl)
	_enemy_intel_stat_cells[key] = v_lbl
	return v_lbl


func _ensure_enemy_intel_modal() -> void:
	if _enemy_intel_panel != null or not _ui_built or _root_control == null:
		return
	_enemy_intel_layer = ColorRect.new()
	_enemy_intel_layer.name = "EnemyIntelModalLayer"
	_enemy_intel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_intel_layer.color = Color(0.24, 0.16, 0.08, 0.08)
	_enemy_intel_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_enemy_intel_layer.visible = false
	_root_control.add_child(_enemy_intel_layer)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_top = 0.0
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.offset_top = 64.0
	center.offset_bottom = -8.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_intel_layer.add_child(center)

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)
	_enemy_intel_panel = PanelContainer.new()
	_enemy_intel_panel.name = "EnemyIntelModalPanel"
	_enemy_intel_panel.custom_minimum_size = Vector2(maxf(980.0, float(m.get("backpack_width", BACKPACK_POPUP_WIDTH))), 0.0)
	_enemy_intel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_enemy_intel_panel.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(12.0, 8.0))
	center.add_child(_enemy_intel_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_enemy_intel_panel.add_child(vbox)

	# 상단 밝은 우드 타이틀 리본
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	vbox.add_child(hdr_row)

	var hdr_plaque: PanelContainer = PanelContainer.new()
	hdr_plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_plaque.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND_DEEP, UiThemeB.COLOR_WOOD_DARK, 2, 8, 12.0, 3.0))
	hdr_row.add_child(hdr_plaque)

	var title_lbl: Label = Label.new()
	_bind_tr(title_lbl, "ui.intel.title", "생존 도감")
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.20, 0.12, 0.06, 1.0))
	hdr_plaque.add_child(title_lbl)

	# 만난 적만 추리는 기능은 남기고 버튼은 내지 않는다
	_enemy_intel_filter_all_button = _create_button("전체", func(): set_enemy_intel_filter_encountered_only(false))
	_enemy_intel_filter_all_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_enemy_intel_filter_all_button.custom_minimum_size = Vector2(64.0, 30.0)
	_enemy_intel_filter_met_button = _create_button("조우함", func(): set_enemy_intel_filter_encountered_only(true))
	_enemy_intel_filter_met_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_enemy_intel_filter_met_button.custom_minimum_size = Vector2(74.0, 30.0)
	hdr_row.add_child(_enemy_intel_filter_all_button)
	hdr_row.add_child(_enemy_intel_filter_met_button)
	_enemy_intel_filter_all_button.visible = false
	_enemy_intel_filter_met_button.visible = false
	_add_corner_close_button(hdr_row, close_enemy_intel_modal)

	# 본문 좌우 2페이지 펼침
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.name = "EnemyIntelBodyHBox"
	body_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(body_hbox)

	# ==================== 좌측 페이지: MUTANTS & MONSTERS 목록 ====================
	var list_panel: PanelContainer = PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(286.0, 440.0)
	list_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 10, 10.0, 8.0))
	body_hbox.add_child(list_panel)

	var list_col: VBoxContainer = VBoxContainer.new()
	list_col.add_theme_constant_override("separation", 6)
	list_panel.add_child(list_col)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "GuideTabs"
	tab_row.add_theme_constant_override("separation", 4)
	list_col.add_child(tab_row)
	_guide_all_button = _create_button("", set_guide_mode.bind(&"all"))
	_bind_tr(_guide_all_button, "ui.guide.all", "전체")
	_guide_enemy_button = _create_button("", set_guide_mode.bind(&"enemy"))
	_bind_tr(_guide_enemy_button, "ui.guide.enemies", "적")
	_guide_tile_button = _create_button("", set_guide_mode.bind(&"tile"))
	_bind_tr(_guide_tile_button, "ui.guide.tiles", "타일")
	for mode_button: Button in [_guide_all_button, _guide_enemy_button, _guide_tile_button]:
		_responsive_buttons.erase(mode_button)
		mode_button.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		mode_button.custom_minimum_size = Vector2(1.0, 44.0)
		tab_row.add_child(mode_button)

	_enemy_intel_list_header_label = Label.new()
	_enemy_intel_list_header_label.text = ""
	_enemy_intel_list_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_intel_list_header_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_list_header_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	list_col.add_child(_enemy_intel_list_header_label)

	_enemy_intel_search_input = LineEdit.new()
	_enemy_intel_search_input.name = "EnemyIntelSearchInput"
	_enemy_intel_search_input.placeholder_text = "🔍 이름 · 지형 · 위험도 검색..."
	_enemy_intel_search_input.clear_button_enabled = true
	_enemy_intel_search_input.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_search_input.add_theme_stylebox_override("normal", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_SAND_DEEP.darkened(0.15), 1, 6, 8.0, 4.0))
	_enemy_intel_search_input.add_theme_color_override("font_color", COLOR_TEXT)
	_enemy_intel_search_input.add_theme_color_override("font_placeholder_color", COLOR_MUTED)
	_enemy_intel_search_input.text_changed.connect(func(new_text: String): set_enemy_intel_search_query(new_text))
	list_col.add_child(_enemy_intel_search_input)

	var list_scroll: ScrollContainer = _create_scroll()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_col.add_child(list_scroll)

	_enemy_intel_list_vbox = VBoxContainer.new()
	_enemy_intel_list_vbox.name = "EnemyIntelListVBox"
	_enemy_intel_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_intel_list_vbox.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_enemy_intel_list_vbox)

	# ==================== 우측 페이지: 선택 적 상세 + 미니어처 + 행동 패턴 + 처치 보상 ====================
	var detail_panel: PanelContainer = PanelContainer.new()
	detail_panel.name = "EnemyIntelDetailPanel"
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 10, 14.0, 10.0))
	body_hbox.add_child(detail_panel)
	_enemy_intel_detail_panel = detail_panel
	_build_tile_guide_panel(body_hbox)

	var detail_vbox: VBoxContainer = VBoxContainer.new()
	detail_vbox.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail_vbox)

	# 상단 좌/우 분할: 좌측(이름 · 위험도 리본 · 2x3 스탯 카드) | 우측(대형 적 미니어처 + 베이스 링 캡션)
	var upper_row: HBoxContainer = HBoxContainer.new()
	upper_row.add_theme_constant_override("separation", 12)
	detail_vbox.add_child(upper_row)

	var upper_left: VBoxContainer = VBoxContainer.new()
	upper_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_left.size_flags_stretch_ratio = 2.4
	upper_left.add_theme_constant_override("separation", 6)
	upper_row.add_child(upper_left)

	_enemy_intel_name_label = Label.new()
	_enemy_intel_name_label.text = "좀비"
	_enemy_intel_name_label.add_theme_font_size_override("font_size", 22)
	_enemy_intel_name_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 14)
	upper_left.add_child(name_row)
	name_row.add_child(_enemy_intel_name_label)

	_enemy_intel_threat_badge = PanelContainer.new()
	_enemy_intel_threat_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_enemy_intel_threat_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_enemy_intel_threat_badge.add_theme_stylebox_override("panel", _create_banner_style(COLOR_OK))
	name_row.add_child(_enemy_intel_threat_badge)

	_enemy_intel_threat_label = Label.new()
	_enemy_intel_threat_label.text = "위험도: 낮음 (★☆☆)"
	_enemy_intel_threat_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_threat_label.add_theme_color_override("font_color", COLOR_OK)
	_enemy_intel_threat_badge.add_child(_enemy_intel_threat_label)

	var stat_grid: GridContainer = GridContainer.new()
	stat_grid.columns = 3
	stat_grid.add_theme_constant_override("h_separation", 8)
	stat_grid.add_theme_constant_override("v_separation", 6)
	upper_left.add_child(stat_grid)

	_enemy_intel_stat_cells.clear()
	_add_intel_stat_cell(stat_grid, "hp", "♥ HP")
	_add_intel_stat_cell(stat_grid, "move", "이동")
	_add_intel_stat_cell(stat_grid, "atk", "공격")
	_add_intel_stat_cell(stat_grid, "def", "방어 · 민첩")
	_add_intel_stat_cell(stat_grid, "flee", "도주 보정")
	_add_intel_stat_cell(stat_grid, "record", "조우 기록 · 정신력")

	# 기존 테스트 호환용 스탯 요약 라벨 (숨김 유지하되 데이터 최신 갱신)
	_enemy_intel_stats_label = Label.new()
	_enemy_intel_stats_label.visible = false
	upper_left.add_child(_enemy_intel_stats_label)

	# 우측 상단: 대형 적 미니어처 + 베이스 링 + 캡션
	var upper_right: VBoxContainer = VBoxContainer.new()
	upper_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_right.size_flags_stretch_ratio = 0.80
	upper_right.alignment = BoxContainer.ALIGNMENT_CENTER
	upper_right.add_theme_constant_override("separation", 4)
	upper_row.add_child(upper_right)

	_enemy_intel_card_slot = CenterContainer.new()
	_enemy_intel_card_slot.custom_minimum_size = Vector2(150.0, 150.0)
	upper_right.add_child(_enemy_intel_card_slot)

	var ring_row: HBoxContainer = HBoxContainer.new()
	ring_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ring_row.add_theme_constant_override("separation", 6)
	upper_right.add_child(ring_row)

	_enemy_intel_ring_swatch = ColorRect.new()
	_enemy_intel_ring_swatch.name = "EnemyRingColorSwatch"
	_enemy_intel_ring_swatch.custom_minimum_size = Vector2(18.0, 18.0)
	_enemy_intel_ring_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_enemy_intel_ring_swatch.color = COLOR_OK
	ring_row.add_child(_enemy_intel_ring_swatch)

	_enemy_intel_ring_label = Label.new()
	_enemy_intel_ring_label.text = "베이스 링: 에메랄드 링 (#2E7D4F)"
	_enemy_intel_ring_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_ring_label.add_theme_color_override("font_color", COLOR_TEXT)
	_enemy_intel_ring_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # 영어·일본어 이름이 길어도 도감이 화면 옆으로 넘치지 않게 한다
	_enemy_intel_ring_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ring_row.add_child(_enemy_intel_ring_label)

	detail_vbox.add_child(HSeparator.new())

	# 하단 좌/우 분할: 좌측(주요 특성 및 행동 패턴 + 약점 박스) | 우측(처치 보상 정사각형 슬롯 카드 + 유물 힌트 박스)
	var lower_row: HBoxContainer = HBoxContainer.new()
	lower_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lower_row.add_theme_constant_override("separation", 12)
	detail_vbox.add_child(lower_row)

	var pat_col: VBoxContainer = VBoxContainer.new()
	pat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pat_col.size_flags_stretch_ratio = 1.05
	pat_col.add_theme_constant_override("separation", 5)
	lower_row.add_child(pat_col)

	var pat_hdr: Label = Label.new()
	pat_hdr.text = "주요 특성 및 행동 패턴"
	pat_hdr.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	pat_hdr.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	pat_col.add_child(pat_hdr)

	var pat_scroll: ScrollContainer = _create_scroll()
	pat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	pat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pat_col.add_child(pat_scroll)

	_enemy_intel_patterns_label = Label.new()
	_enemy_intel_patterns_label.text = "-"
	_enemy_intel_patterns_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_intel_patterns_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy_intel_patterns_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_patterns_label.add_theme_color_override("font_color", COLOR_TEXT)
	pat_scroll.add_child(_enemy_intel_patterns_label)

	var weak_box: PanelContainer = PanelContainer.new()
	weak_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_GOLD, 1, 6, 8.0, 5.0))
	pat_col.add_child(weak_box)

	_enemy_intel_weakness_label = Label.new()
	_enemy_intel_weakness_label.text = "🔥 약점 · 대응: -"
	_enemy_intel_weakness_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy_intel_weakness_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_weakness_label.add_theme_color_override("font_color", UiThemeB.COLOR_WARN)
	weak_box.add_child(_enemy_intel_weakness_label)

	var reward_col: VBoxContainer = VBoxContainer.new()
	reward_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_col.size_flags_stretch_ratio = 0.95
	reward_col.add_theme_constant_override("separation", 5)
	lower_row.add_child(reward_col)

	var reward_hdr: Label = Label.new()
	reward_hdr.text = "처치 보상"
	reward_hdr.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	reward_hdr.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	reward_col.add_child(reward_hdr)

	_enemy_intel_drops_cards_row = HBoxContainer.new()
	_enemy_intel_drops_cards_row.name = "EnemyIntelDropCardsRow"
	_enemy_intel_drops_cards_row.add_theme_constant_override("separation", 8)
	reward_col.add_child(_enemy_intel_drops_cards_row)

	# 기존 테스트 계약용 드롭 요약 라벨 (숨김 유지하되 xN 문자열 최신 갱신)
	_enemy_intel_drops_label = Label.new()
	_enemy_intel_drops_label.visible = false
	reward_col.add_child(_enemy_intel_drops_label)

	var relic_box: PanelContainer = PanelContainer.new()
	relic_box.size_flags_vertical = Control.SIZE_SHRINK_END
	relic_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 6, 8.0, 5.0))
	reward_col.add_child(relic_box)

	_enemy_intel_relic_hint_label = Label.new()
	_enemy_intel_relic_hint_label.text = "🏆 유물 힌트: -"
	_enemy_intel_relic_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy_intel_relic_hint_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_relic_hint_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	relic_box.add_child(_enemy_intel_relic_hint_label)

	_enemy_intel_habitat_label = Label.new()
	_enemy_intel_habitat_label.text = "종류: -  |  서식지: -"
	_enemy_intel_habitat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy_intel_habitat_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_enemy_intel_habitat_label.add_theme_color_override("font_color", COLOR_MUTED)
	detail_vbox.add_child(_enemy_intel_habitat_label)

	# 최하단 우측 독립 황금 CLOSE 버튼 (시안 B 우하단 배치)
	var bottom_bar: HBoxContainer = HBoxContainer.new()
	bottom_bar.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(bottom_bar)

	_enemy_intel_close_button = _create_button("", close_enemy_intel_modal)
	_bind_tr(_enemy_intel_close_button, "ui.intel.close", "↩  돌아가기")
	_enemy_intel_close_button.name = "EnemyIntelCloseButton"
	_enemy_intel_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	UiThemeB.apply_button_theme(_enemy_intel_close_button, &"menu_gold")
	bottom_bar.add_child(_enemy_intel_close_button)
	apply_responsive_layout()


## 도감의 타일 쪽 오른쪽 페이지: 그림과 이름 · 기본 정보 · 특징 · 채집물
func _build_tile_guide_panel(parent: Control) -> void:
	_tile_guide_panel = PanelContainer.new()
	_tile_guide_panel.name = "TileGuidePanel"
	_tile_guide_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_guide_panel.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 10, 14.0, 10.0))
	parent.add_child(_tile_guide_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_tile_guide_panel.add_child(column)

	var upper: HBoxContainer = HBoxContainer.new()
	upper.add_theme_constant_override("separation", 14)
	column.add_child(upper)
	var facts: VBoxContainer = VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 8)
	upper.add_child(facts)
	_tile_guide_name_label = Label.new()
	_tile_guide_name_label.add_theme_font_size_override("font_size", 22)
	_tile_guide_name_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	facts.add_child(_tile_guide_name_label)
	_tile_guide_facts_grid = GridContainer.new()
	_tile_guide_facts_grid.columns = 4
	_tile_guide_facts_grid.add_theme_constant_override("h_separation", 8)
	_tile_guide_facts_grid.add_theme_constant_override("v_separation", 6)
	facts.add_child(_tile_guide_facts_grid)
	_tile_guide_art = _create_icon_rect(null, 150.0)
	upper.add_child(_tile_guide_art)
	column.add_child(HSeparator.new())

	column.add_child(_create_guide_heading("ui.guide.traits", "특징"))
	_tile_guide_traits_label = Label.new()
	_tile_guide_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_guide_traits_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_tile_guide_traits_label.add_theme_color_override("font_color", COLOR_TEXT)
	_tile_guide_traits_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var traits_scroll: ScrollContainer = _create_scroll()
	traits_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	traits_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(traits_scroll)
	traits_scroll.add_child(_tile_guide_traits_label)
	column.add_child(_create_guide_heading("ui.guide.drops", "여기서 채집할 수 있는 것"))
	_tile_guide_drops_row = HBoxContainer.new()
	_tile_guide_drops_row.add_theme_constant_override("separation", 8)
	column.add_child(_tile_guide_drops_row)


func _create_guide_heading(key: String, fallback: String) -> Label:
	var heading: Label = Label.new()
	_bind_tr(heading, key, fallback)
	heading.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	heading.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	return heading


func _get_terrain_name(terrain: StringName) -> String:
	if SpecialTiles.TYPES.has(terrain):
		return str(SpecialTiles.TYPES[terrain]["label"])
	return _tr("ui.terrain.%s" % terrain, str((HexGrid.TERRAIN_TABLE[terrain] as Dictionary)["label"]))


func _get_tile_traits(terrain: StringName) -> Array:
	return SpecialTiles.TRAITS[terrain] if SpecialTiles.TRAITS.has(terrain) else HexGrid.TERRAIN_TRAITS[terrain]


## 검색어가 이름이나 이미 겪은 특징에 들어 있는 지형 목록 (도감 순서)
func get_tile_guide_entries(search_query: String = "") -> Array[StringName]:
	var query: String = search_query.strip_edges().to_lower()
	return (HexGrid.TERRAIN_GUIDE_ORDER + SpecialTiles.ORDER).filter(func(terrain: StringName) -> bool:
		var words: PackedStringArray = PackedStringArray([tr(_get_terrain_name(terrain))])
		for entry: Array in _get_tile_traits(terrain):
			if _is_trait_known(entry[0]):
				words.append(tr(entry[1]))
		return query.is_empty() or " ".join(words).to_lower().contains(query)
	)


## 목록에 지형을 덧붙이고, 지형을 고른 상태면 오른쪽 설명도 채운다.
func _refresh_tile_guide(terrains: Array[StringName]) -> void:
	if terrains.is_empty():
		return
	if not terrains.has(_guide_terrain):
		_guide_terrain = terrains[0]
	for terrain: StringName in terrains:
		var row: Button = Button.new()
		row.name = "TileGuide_%s" % terrain
		row.text = _get_terrain_name(terrain)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(0.0, 44.0)
		UiThemeB.apply_button_theme(row, &"gold" if terrain == _guide_terrain and _guide_subject == &"tile" else &"secondary")
		row.icon = _get_terrain_art(terrain)
		row.add_theme_constant_override("icon_max_width", 40)
		row.pressed.connect(func() -> void:
			_guide_terrain = terrain
			_guide_subject = &"tile"
			_refresh_enemy_intel_modal.call_deferred() # 목록을 다시 만들므로 입력 처리가 끝난 뒤 바꾼다
		)
		row.mouse_filter = Control.MOUSE_FILTER_PASS # 목록을 끌어 넘길 수 있게 한다
		_enemy_intel_list_vbox.add_child(row)
	if _guide_subject != &"tile":
		return

	_tile_guide_name_label.text = _get_terrain_name(_guide_terrain)
	_tile_guide_art.texture = _get_terrain_art(_guide_terrain)
	_clear_container_children(_tile_guide_facts_grid)
	_tile_guide_traits_label.text = "\n".join(_format_guide_traits(_get_tile_traits(_guide_terrain)))
	if SpecialTiles.TYPES.has(_guide_terrain):
		_refresh_special_guide()
		return
	var info: Dictionary = HexGrid.TERRAIN_TABLE[_guide_terrain] as Dictionary
	var sight: int = int(info.get("vision_bonus", 0)) - int(info["vision_penalty"])
	var forage: Dictionary = ForagingSystem.FORAGE_TABLE.get(_guide_terrain, {}) as Dictionary
	var can_forage: bool = bool(info["forageable"]) and not (forage.get("drops", []) as Array).is_empty()
	_add_guide_fact(_tr("ui.guide.move", "이동"), "AP %d" % int(info["move_cost"]) if bool(info["passable"]) else _tr("ui.guide.blocked", "지나갈 수 없음"))
	_add_guide_fact(_tr("ui.guide.cover", "숨기"), _tr("ui.guide.yes", "가능") if bool(info["provides_cover"]) else _tr("ui.guide.no", "불가"))
	_add_guide_fact(_tr("ui.guide.sight", "이 칸에서 시야"), _format_signed(sight) if sight != 0 else _tr("ui.guide.normal", "보통"))
	_add_guide_fact(_tr("ui.guide.forage", "채집"), _tr("ui.guide.forage_cost", "AP %d · 흔적 %d", [int(forage["ap_cost"]), int(forage["traces"])]) if can_forage else _tr("ui.guide.no", "불가"))

	_clear_container_children(_tile_guide_drops_row)
	if not can_forage:
		var none_label: Label = _create_combat_strip_label(_tr("ui.guide.no_drops", "없음"), 13, COLOR_MUTED)
		none_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tile_guide_drops_row.add_child(none_label)
		return
	for drop: Dictionary in forage["drops"]:
		_tile_guide_drops_row.add_child(_create_item_card({"name": "TileDrop_%s" % drop["id"], "card": {"id": drop["id"]}, "width": 106.0}))


## 특수 타일의 도감: 분류, 위험, 훑기, 심층 수색과 나오는 물건. 아직 찾지 못한 곳은 물건을 가린다.
func _refresh_special_guide() -> void:
	var spec: Dictionary = SpecialTiles.TYPES[_guide_terrain]
	var is_known: bool = _is_trait_known("special:%s" % _guide_terrain)
	_add_guide_fact(_tr("ui.guide.category", "분류"), str(SpecialTiles.CATEGORY_LABELS[spec["category"]]))
	_add_guide_fact(_tr("ui.guide.risk", "위험"), str(HexGrid.RISK_LABELS[spec["risk"]]))
	_add_guide_fact(_tr("ui.guide.forage", "채집"), _tr("ui.guide.special_forage", "%d회 · AP %d · 흔적 %d", [int(spec["default_drops"]), SpecialTiles.SEARCH_AP, SpecialTiles.SEARCH_TRACES]) if int(spec["default_drops"]) > 0 else _tr("ui.guide.normal", "보통"))
	_add_guide_fact(_tr("ui.action.deep_search", "심층 수색"), _tr("ui.guide.deep_search_cost", "AP %d · 소음 %d단계", [SpecialTiles.DEEP_AP, SpecialTiles.get_deep_noise(_guide_terrain)]) if SpecialTiles.can_deep_search(_guide_terrain) else _tr("ui.guide.no", "불가"))
	_clear_container_children(_tile_guide_drops_row)
	var drops: Array[Dictionary] = _foraging_system.call("get_poi_drop_table", SpecialTiles.to_poi(_guide_terrain)) if _foraging_system != null else ([] as Array[Dictionary])
	if not is_known or drops.is_empty():
		var none_label: Label = _create_combat_strip_label(_tr("ui.guide.no_drops", "없음") if is_known else "???", 13, COLOR_MUTED)
		none_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tile_guide_drops_row.add_child(none_label)
		return
	for drop: Dictionary in drops.slice(0, 5):
		_tile_guide_drops_row.add_child(_create_item_card({"name": "TileDrop_%s" % drop["id"], "card": {"id": drop["id"]}, "width": 106.0}))


func _get_special_art_path(type: StringName) -> String:
	if TradeSystem.ART_PATHS.has(type):
		return TradeSystem.ART_PATHS[type]
	return "res://art/miniatures/poi_%s.png" % SpecialTiles.to_poi(type)


func _get_terrain_art(terrain: StringName) -> Texture2D:
	if SpecialTiles.TYPES.has(terrain):
		return _load_cached_item_texture(_get_special_art_path(terrain))
	return _hex_map_view.call("get_tile_texture", terrain) as Texture2D if _hex_map_view != null and is_instance_valid(_hex_map_view) else null


func _add_guide_fact(title: String, value: String) -> void:
	var cell: PanelContainer = PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 6, 8.0, 4.0))
	_tile_guide_facts_grid.add_child(cell)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	cell.add_child(box)
	box.add_child(_create_combat_strip_label(title, 11, COLOR_MUTED))
	box.add_child(_create_combat_strip_label(value, 14, UiThemeB.COLOR_WOOD_DARK))


func _refresh_enemy_intel_modal() -> void:
	if not _ui_built or _enemy_intel_list_vbox == null:
		return
	for tab: Array in [[_guide_all_button, &"all"], [_guide_enemy_button, &"enemy"], [_guide_tile_button, &"tile"]]:
		UiThemeB.apply_button_theme(tab[0], &"gold" if _guide_mode == tab[1] else &"secondary")
	var entries: Array[Dictionary] = []
	var terrains: Array[StringName] = []
	if _guide_mode != &"tile":
		entries = get_enemy_intel_entries(_enemy_intel_filter_encountered_only, _enemy_intel_search_query)
	if _guide_mode != &"enemy":
		terrains = get_tile_guide_entries(_enemy_intel_search_query)
	if _guide_mode != &"all":
		_guide_subject = _guide_mode
	elif (entries if _guide_subject == &"enemy" else terrains).is_empty() and not (entries.is_empty() and terrains.is_empty()):
		_guide_subject = &"tile" if entries.is_empty() else &"enemy" # 검색에 걸린 쪽을 보여 준다
	_enemy_intel_detail_panel.visible = _guide_subject == &"enemy"
	_tile_guide_panel.visible = _guide_subject == &"tile" and not terrains.is_empty()

	var tile_count: String = _tr("ui.guide.tile_count", "지형 %d종", [HexGrid.TERRAIN_GUIDE_ORDER.size() + SpecialTiles.ORDER.size()])
	_enemy_intel_list_header_label.visible = _guide_mode != &"all" # 전체에서는 목록을 한 줄 더 보여 준다
	_enemy_intel_list_header_label.text = tile_count if _guide_mode == &"tile" else _tr("ui.intel.met", "변이체와 괴물 (%d종 조우)", [get_enemy_intel_entries(true, "").size()])
	_clear_container_children(_enemy_intel_list_vbox)

	var selected_entry: Dictionary = {}
	if entries.is_empty() and terrains.is_empty():
		var empty_msg: String = "검색 결과가 없습니다." if not _enemy_intel_search_query.is_empty() else "조우한 적이 아직 없습니다."
		var empty_lbl: Label = Label.new()
		empty_lbl.text = empty_msg
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		empty_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		_enemy_intel_list_vbox.add_child(empty_lbl)
	elif not entries.is_empty():
		for entry: Dictionary in entries:
			var eid: String = str(entry.get("id", ""))
			if eid == _enemy_intel_selected_id:
				selected_entry = entry
		if selected_entry.is_empty():
			selected_entry = entries[0]
			_enemy_intel_selected_id = str(selected_entry.get("id", "zombie"))

		for entry: Dictionary in entries:
			var eid: String = str(entry.get("id", ""))
			var is_sel: bool = eid == _enemy_intel_selected_id and _guide_subject == &"enemy"
			var met: bool = bool(entry.get("encountered", false))
			var enc_cnt: int = int(entry.get("encounter_count", 0))
			var def_cnt: int = int(entry.get("defeated_count", 0))
			var ring_col: Color = Color(entry.get("ring_color", COLOR_OK))
			var stars_str: String = str(entry.get("danger_stars", "★☆☆"))
			var met_tag: String = "조우 %d · 처치 %d" % [enc_cnt, def_cnt] if met else "미조우"

			var row_card: PanelContainer = PanelContainer.new()
			row_card.name = "IntelEntry_%s" % eid
			row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row_card.add_theme_stylebox_override(
				"panel",
				UiThemeB.create_panel_style(
					UiThemeB.COLOR_GOLD_SOFT if is_sel else Color(0.99, 0.98, 0.95, 1.0),
					UiThemeB.COLOR_GOLD_DARK if is_sel else UiThemeB.COLOR_SAND_DEEP.darkened(0.12),
					2 if is_sel else 1,
					8,
					7.0,
					5.0
				)
			)
			var captured_id: String = eid
			_connect_list_tap(row_card, func(_is_double: bool) -> void: select_enemy_intel(captured_id))
			_enemy_intel_list_vbox.add_child(row_card)

			var row_hbox: HBoxContainer = HBoxContainer.new()
			row_hbox.add_theme_constant_override("separation", 8)
			row_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_card.add_child(row_hbox)

			var thumb_frame: PanelContainer = PanelContainer.new()
			thumb_frame.custom_minimum_size = Vector2(44.0, 44.0)
			thumb_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, ring_col, 2, 6, 2.0, 2.0))
			row_hbox.add_child(thumb_frame)

			var p_tex: Texture2D = _get_enemy_portrait_texture(eid)
			if p_tex != null:
				var p_rect: TextureRect = TextureRect.new()
				p_rect.texture = p_tex
				p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				p_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				thumb_frame.add_child(p_rect)

			var txt_col: VBoxContainer = VBoxContainer.new()
			txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			txt_col.alignment = BoxContainer.ALIGNMENT_CENTER
			txt_col.add_theme_constant_override("separation", 1)
			txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_hbox.add_child(txt_col)

			var name_l: Label = Label.new()
			name_l.text = str(entry.get("name", eid))
			name_l.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
			name_l.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK if (met or is_sel) else COLOR_MUTED)
			name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			txt_col.add_child(name_l)

			var sub_l: Label = Label.new()
			sub_l.text = "%s [%s] · %s" % [stars_str, str(entry.get("threat_label", "낮음")), met_tag]
			sub_l.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
			sub_l.add_theme_color_override("font_color", ring_col if is_sel else COLOR_MUTED)
			sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			txt_col.add_child(sub_l)

	_refresh_tile_guide(terrains)
	if _guide_subject == &"tile":
		return
	if selected_entry.is_empty():
		_enemy_intel_name_label.text = "선택된 적 없음"
		_enemy_intel_threat_label.text = "위험도: -"
		_enemy_intel_ring_label.text = "베이스 링: -"
		_enemy_intel_stats_label.text = "-"
		_enemy_intel_patterns_label.text = "-"
		_enemy_intel_drops_label.text = "-"
		if _enemy_intel_drops_cards_row != null:
			_clear_container_children(_enemy_intel_drops_cards_row)
		if _enemy_intel_weakness_label != null:
			_enemy_intel_weakness_label.text = "🔥 약점 · 대응: -"
		if _enemy_intel_relic_hint_label != null:
			_enemy_intel_relic_hint_label.text = "🏆 유물 힌트: -"
		if _enemy_intel_habitat_label != null:
			_enemy_intel_habitat_label.text = "종류: - | 서식지: -"
		if _enemy_intel_card_slot != null:
			_enemy_intel_card_slot.visible = false
		return

	var sel_eid: String = str(selected_entry.get("id", "zombie"))
	var sel_ring_col: Color = Color(selected_entry.get("ring_color", COLOR_OK))
	var sel_threat_lbl: String = str(selected_entry.get("threat_label", "낮음"))
	var sel_stars: String = str(selected_entry.get("danger_stars", "★☆☆"))
	_enemy_intel_name_label.text = str(selected_entry.get("name", "적"))
	_enemy_intel_threat_badge.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(sel_ring_col, sel_ring_col.darkened(0.25), 1, 5, 10.0, 3.0))
	_enemy_intel_threat_label.text = "위험도: %s (%s)" % [sel_threat_lbl, sel_stars]
	_enemy_intel_threat_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94, 1.0))
	_enemy_intel_ring_swatch.color = sel_ring_col
	_enemy_intel_ring_label.text = "베이스 링: %s (%s)" % [
		str(selected_entry.get("ring_name", "에메랄드 링")),
		str(selected_entry.get("ring_hex", "#2E7D4F")),
	]

	var max_hp_v: int = int(selected_entry.get("max_hp", 14))
	var mv_v: int = int(selected_entry.get("movement_hexes", 1))
	var atk_v: int = int(selected_entry.get("attack", 3))
	var def_v: int = int(selected_entry.get("defense", 1))
	var agi_v: int = int(selected_entry.get("agility", 1))
	var flee_v: int = int(selected_entry.get("flee_modifier", 0))
	var stress_v: int = int(selected_entry.get("stress_on_hit", 5))
	var enc_v: int = int(selected_entry.get("encounter_count", 0))
	var defc_v: int = int(selected_entry.get("defeated_count", 0))
	_enemy_intel_stats_label.text = "HP %d · 이동 %d칸/턴 · 공격 %d · 방어 %d · 민첩 %d\n도주보정 %s · 피격 정신력 -%d (조우 %d · 처치 %d)" % [
		max_hp_v, mv_v, atk_v, def_v, agi_v, _format_signed(flee_v), stress_v, enc_v, defc_v
	]
	if _enemy_intel_stat_cells.has("hp"):
		(_enemy_intel_stat_cells["hp"] as Label).text = "%d / %d" % [max_hp_v, max_hp_v]
	if _enemy_intel_stat_cells.has("move"):
		(_enemy_intel_stat_cells["move"] as Label).text = _tr("ui.intel.move", "한 턴에 %d칸", [mv_v])
	if _enemy_intel_stat_cells.has("atk"):
		(_enemy_intel_stat_cells["atk"] as Label).text = "공격력 %d" % atk_v
	if _enemy_intel_stat_cells.has("def"):
		(_enemy_intel_stat_cells["def"] as Label).text = "방어 %d · 민첩 %d" % [def_v, agi_v]
	if _enemy_intel_stat_cells.has("flee"):
		(_enemy_intel_stat_cells["flee"] as Label).text = "도주 %s" % _format_signed(flee_v)
	if _enemy_intel_stat_cells.has("record"):
		(_enemy_intel_stat_cells["record"] as Label).text = "조우 %d·처치 %d (정신력 -%d)" % [enc_v, defc_v, stress_v]

	if _enemy_intel_weakness_label != null:
		_enemy_intel_weakness_label.text = "🔥 약점 · 대응 팁: %s" % str(selected_entry.get("weakness", "정면 교전 주의"))

	var pat_lines: PackedStringArray = PackedStringArray()
	pat_lines.append_array(_format_guide_traits(selected_entry.get("traits", []) as Array))
	for p_v: Variant in (selected_entry.get("patterns", []) as Array):
		pat_lines.append("• %s" % str(p_v))
	_enemy_intel_patterns_label.text = "\n".join(pat_lines) if not pat_lines.is_empty() else "• 정보 없음"

	var drop_lines: PackedStringArray = PackedStringArray()
	var foraging_script: Variant = load(FORAGING_SYSTEM_SCRIPT_PATH)
	if _enemy_intel_drops_cards_row != null:
		_clear_container_children(_enemy_intel_drops_cards_row)
	for d_v: Variant in (selected_entry.get("drops", []) as Array):
		if d_v is Dictionary:
			var dd: Dictionary = d_v as Dictionary
			drop_lines.append("• %s" % str(dd.get("display", "")))
			if _enemy_intel_drops_cards_row != null:
				var d_id: String = str(dd.get("id", ""))
				var d_lbl: String = str(dd.get("label", d_id))
				var d_cnt: int = maxi(1, int(dd.get("count", 1)))
				var d_card: PanelContainer = PanelContainer.new()
				d_card.custom_minimum_size = Vector2(92.0, 96.0)
				d_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(0.99, 0.98, 0.94, 1.0), UiThemeB.COLOR_SAND_DEEP.darkened(0.14), 1, 8, 5.0, 5.0))
				_enemy_intel_drops_cards_row.add_child(d_card)

				var dv: VBoxContainer = VBoxContainer.new()
				dv.alignment = BoxContainer.ALIGNMENT_CENTER
				dv.add_theme_constant_override("separation", 2)
				d_card.add_child(dv)

				var art_c: Control = Control.new()
				art_c.custom_minimum_size = Vector2(0.0, 52.0)
				art_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				dv.add_child(art_c)

				var d_tex: Texture2D = _get_item_card_texture({"id": d_id}, foraging_script)
				if d_tex != null:
					var ir: TextureRect = TextureRect.new()
					ir.texture = _create_item_art_atlas(d_tex)
					ir.set_anchors_preset(Control.PRESET_FULL_RECT)
					ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					art_c.add_child(ir)

				var cnt_l: Label = Label.new()
				cnt_l.text = "x%d" % d_cnt
				cnt_l.anchor_left = 1.0
				cnt_l.anchor_right = 1.0
				cnt_l.anchor_top = 0.0
				cnt_l.offset_left = -28.0
				cnt_l.offset_right = -2.0
				cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				cnt_l.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
				cnt_l.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
				art_c.add_child(cnt_l)

				var dl_lbl: Label = Label.new()
				dl_lbl.text = d_lbl
				dl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				dl_lbl.clip_text = true
				dl_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				dl_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
				dl_lbl.add_theme_color_override("font_color", COLOR_TEXT)
				dv.add_child(dl_lbl)
	_enemy_intel_drops_label.text = "\n".join(drop_lines) if not drop_lines.is_empty() else "• 드롭 없음"

	if _enemy_intel_relic_hint_label != null:
		_enemy_intel_relic_hint_label.text = "🏆 유물 힌트: %s" % str(selected_entry.get("relic_hint", "기본 보급품 확보"))
	if _enemy_intel_habitat_label != null:
		_enemy_intel_habitat_label.text = "종류: %s  |  서식지: %s" % [
			str(selected_entry.get("threat_type", "위협체")),
			str(selected_entry.get("habitats", "전 지역")),
		]

	if _enemy_intel_card_slot != null:
		_clear_container_children(_enemy_intel_card_slot)
		var mini_w: Control = _build_miniature_piece_widget(
			_get_enemy_piece_texture(sel_eid),
			_get_base_ring_texture(selected_entry.get("threat_level", "low")),
			Vector2(160.0, 154.0)
		)
		_enemy_intel_card_slot.add_child(mini_w)
		_enemy_intel_card_slot.visible = true


# ==============================================================================
# 시안 B Phase 3: 세이브/로드 통합 모달 (탭 없음 단일 화면: AUTO-SAVE + 수동 슬롯 3칸 + WORLD SEED + RANDOM)
# ==============================================================================
func is_save_load_modal_open() -> bool:
	return _save_load_modal_layer != null and is_instance_valid(_save_load_modal_layer) and _save_load_modal_layer.visible


func open_save_load_modal(autosave_path: String = "", manual_slot_paths: Array = []) -> bool:
	if not _ui_built or _root_control == null:
		return false
	_finish_pre_combat_dice()
	if not autosave_path.strip_edges().is_empty():
		_save_load_autosave_path = autosave_path.strip_edges()
	if manual_slot_paths.size() == 3:
		_save_load_manual_paths = [
			str(manual_slot_paths[0]).strip_edges(),
			str(manual_slot_paths[1]).strip_edges(),
			str(manual_slot_paths[2]).strip_edges(),
		]
	_ensure_save_load_modal()
	if _save_load_modal_layer == null:
		return false
	_save_load_modal_layer.move_to_front()
	_save_load_modal_layer.visible = true
	_sync_board_chrome_for_modals()
	_refresh_save_load_modal()
	return true


func close_save_load_modal() -> void:
	if _save_load_modal_layer != null and is_instance_valid(_save_load_modal_layer):
		_save_load_modal_layer.visible = false
	_sync_board_chrome_for_modals()


func get_manual_save_slot_path(slot_index: int) -> String:
	var idx: int = clampi(slot_index, 1, 3) - 1
	if idx >= 0 and idx < _save_load_manual_paths.size() and not _save_load_manual_paths[idx].is_empty():
		return _save_load_manual_paths[idx]
	return "user://save_slot_%d.json" % (idx + 1)


func get_save_load_slots_snapshot() -> Dictionary:
	var auto_meta: Dictionary = {"exists": false, "valid": false, "path": _save_load_autosave_path}
	var manual_list: Array[Dictionary] = []
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_save_metadata"):
		auto_meta = _game_state.call("get_save_metadata", _save_load_autosave_path) as Dictionary
		for s_idx: int in range(1, 4):
			var spath: String = get_manual_save_slot_path(s_idx)
			var smeta: Dictionary = _game_state.call("get_save_metadata", spath) as Dictionary
			smeta["slot_index"] = s_idx
			manual_list.append(smeta)
	else:
		for s_idx: int in range(1, 4):
			manual_list.append({"slot_index": s_idx, "exists": false, "valid": false, "path": get_manual_save_slot_path(s_idx)})
	var cur_seed: int = int(_game_state.call("get_world_seed")) if (_game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_world_seed")) else 2026
	return {
		"autosave": auto_meta,
		"manual_slots": manual_list,
		"world_seed": cur_seed,
	}


func trigger_load_autosave_slot() -> Dictionary:
	var res: Dictionary = trigger_load(_save_load_autosave_path)
	if bool(res.get("ok", false)):
		close_save_load_modal()
	else:
		_refresh_save_load_modal()
	return res


func trigger_save_manual_slot(slot_index: int) -> Dictionary:
	var spath: String = get_manual_save_slot_path(slot_index)
	var res: Dictionary = trigger_save(spath)
	_refresh_save_load_modal()
	return res


func trigger_load_manual_slot(slot_index: int) -> Dictionary:
	var spath: String = get_manual_save_slot_path(slot_index)
	var res: Dictionary = trigger_load(spath)
	if bool(res.get("ok", false)):
		close_save_load_modal()
	else:
		_refresh_save_load_modal()
	return res


func trigger_delete_manual_slot(slot_index: int) -> Dictionary:
	var spath: String = get_manual_save_slot_path(slot_index)
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("delete_save_file"):
		return {"ok": false, "reason": &"missing_game_state", "path": spath}
	var res: Dictionary = _game_state.call("delete_save_file", spath) as Dictionary
	if bool(res.get("ok", false)):
		_append_log("저장", "슬롯 %d 삭제 완료" % clampi(slot_index, 1, 3), COLOR_CAUTION)
	_refresh_save_load_modal()
	return res


func trigger_set_world_seed(seed_value: int) -> int:
	var applied: int = maxi(1, abs(seed_value))
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_world_seed"):
		applied = int(_game_state.call("set_world_seed", applied))
	_world_seed_user_locked = true
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.get("map_seed") != null:
		_hex_map_view.set("map_seed", applied)
	if _world_seed_input != null and is_instance_valid(_world_seed_input):
		_world_seed_input.text = str(applied)
	_update_world_seed_code_label()
	_append_log("시드", "월드 시드 설정: %d" % applied, COLOR_OK)
	return applied


func trigger_set_world_seed_text(seed_text: String) -> Dictionary:
	var cleaned: String = seed_text.strip_edges()
	if cleaned.is_empty():
		return {"ok": false, "seed": int(_game_state.call("get_world_seed")) if (_game_state != null and _game_state.has_method("get_world_seed")) else 2026, "code": ""}
	var applied_seed: int = 2026
	var applied_code: String = cleaned.to_upper()
	var is_custom_code: bool = false
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("set_world_seed_from_text"):
		var res_d: Dictionary = _game_state.call("set_world_seed_from_text", cleaned) as Dictionary
		applied_seed = int(res_d.get("seed", 2026))
		applied_code = str(res_d.get("code", ""))
		is_custom_code = bool(res_d.get("is_custom_code", false))
	elif cleaned.is_valid_int():
		applied_seed = maxi(1, abs(cleaned.to_int()))
		applied_code = str(applied_seed)
	_world_seed_user_locked = true
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.get("map_seed") != null:
		_hex_map_view.set("map_seed", applied_seed)
	if _world_seed_input != null and is_instance_valid(_world_seed_input):
		_world_seed_input.text = applied_code if is_custom_code else str(applied_seed)
	_update_world_seed_code_label()
	_append_log("시드", "월드 시드 설정: %s (%d)" % [applied_code, applied_seed], COLOR_OK)
	return {"ok": true, "seed": applied_seed, "code": applied_code, "is_custom_code": is_custom_code}


func trigger_randomize_world_seed() -> int:
	var next_seed: int = 2026
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("randomize_world_seed"):
		next_seed = int(_game_state.call("randomize_world_seed"))
	else:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		next_seed = rng.randi_range(100000, 999999)
	_world_seed_user_locked = true
	if _hex_map_view != null and is_instance_valid(_hex_map_view) and _hex_map_view.get("map_seed") != null:
		_hex_map_view.set("map_seed", next_seed)
	if _world_seed_input != null and is_instance_valid(_world_seed_input):
		_world_seed_input.text = str(next_seed)
	_update_world_seed_code_label()
	_append_log("시드", "월드 시드 무작위 생성: %d" % next_seed, COLOR_OK)
	return next_seed


func _update_world_seed_code_label() -> void:
	if _world_seed_code_label == null or not is_instance_valid(_world_seed_code_label):
		return
	var code_str: String = ""
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("get_world_seed_code"):
		code_str = str(_game_state.call("get_world_seed_code"))
	_world_seed_code_label.text = "시드 코드: %s · 고유한 헥스 지형·POI·위험 구역을 생성합니다." % (code_str if not code_str.is_empty() else "2026-WOLF")


func _format_slot_meta_line(meta: Dictionary, include_relics: bool = false) -> String:
	if not bool(meta.get("valid", false)):
		return _tr("ui.save.none", "저장된 기록이 없습니다.")
	var saved_at: String = str(meta.get("saved_at", "")).strip_edges()
	var time_part: String = saved_at.substr(0, 16).replace("T", " ") if saved_at.length() >= 16 else (saved_at if not saved_at.is_empty() else _tr("ui.save.just_now", "방금 전"))
	var seed_code: String = str(meta.get("world_seed_code", str(int(meta.get("world_seed", 2026)))))
	var line: String = _tr("ui.save.meta", "체력 %d/%d · 식량 %d · 수분 %d · 정신력 %d · 카드 %d장\n저장 시각 %s · 시드 %s", [
		int(meta.get("hp", 100)),
		maxi(1, int(meta.get("max_hp", 100))),
		int(meta.get("hunger", 100)),
		int(meta.get("thirst", 100)),
		GameStateScript.to_sanity(int(meta.get("stress", 0))),
		int(meta.get("card_count", 0)),
		time_part,
		seed_code,
	])
	if include_relics:
		var r_names: Array = meta.get("relic_names", []) as Array
		if not r_names.is_empty():
			var joined_r: PackedStringArray = PackedStringArray()
			for rv: Variant in r_names:
				joined_r.append(str(rv))
			line += "\n" + _tr("ui.save.relics", "유물: %s", [", ".join(joined_r)])
		else:
			line += "\n" + _tr("ui.save.relics", "유물: %s", [_tr("ui.common.none", "없음")])
	return line


func _ensure_save_load_modal() -> void:
	if _save_load_modal_panel != null or not _ui_built or _root_control == null:
		return

	_save_load_modal_layer = ColorRect.new()
	_save_load_modal_layer.name = "SaveLoadUnifiedModalLayer"
	_save_load_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_load_modal_layer.color = Color(0.24, 0.16, 0.08, 0.08)
	_save_load_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_save_load_modal_layer.visible = false
	_root_control.add_child(_save_load_modal_layer)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_top = 0.0
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.offset_top = 64.0
	center.offset_bottom = -8.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_load_modal_layer.add_child(center)

	var m: Dictionary = _last_responsive_metrics if not _last_responsive_metrics.is_empty() else compute_responsive_metrics(REFERENCE_VIEWPORT_SIZE)
	_save_load_modal_panel = PanelContainer.new()
	_save_load_modal_panel.name = "SaveLoadUnifiedModalPanel"
	_save_load_modal_panel.custom_minimum_size = Vector2(maxf(940.0, float(m.get("backpack_width", BACKPACK_POPUP_WIDTH)) * 0.94), 0.0)
	_save_load_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_save_load_modal_panel.add_theme_stylebox_override("panel", UiThemeB.create_board_book_frame_style(12.0, 8.0))
	center.add_child(_save_load_modal_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_save_load_modal_panel.add_child(vbox)

	# 상단 중앙 밝은 우드 타이틀 리본 (SAVE & LOAD CHRONICLE)
	var hdr_plaque: PanelContainer = PanelContainer.new()
	hdr_plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_plaque.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND_DEEP, UiThemeB.COLOR_WOOD_DARK, 2, 8, 12.0, 3.0))
	vbox.add_child(hdr_plaque)

	var title_lbl: Label = Label.new()
	_bind_tr(title_lbl, "ui.save.title", "저장 · 불러오기")
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.20, 0.12, 0.06, 1.0))
	hdr_plaque.add_child(title_lbl)
	_add_corner_close_button(hdr_plaque, close_save_load_modal)

	# 본문 단일 양피지 페이지 카드 (탭 없음)
	var page_card: PanelContainer = PanelContainer.new()
	page_card.name = "SaveLoadPageCard"
	page_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_FRAME, 2, 10, 14.0, 10.0))
	vbox.add_child(page_card)

	var page_vbox: VBoxContainer = VBoxContainer.new()
	page_vbox.add_theme_constant_override("separation", 8)
	page_card.add_child(page_vbox)

	# 1) 최상단 AUTO-SAVE (Sleep Slot) 골드 하이라이트 카드
	var auto_card: PanelContainer = PanelContainer.new()
	auto_card.name = "AutoSaveSleepSlotCard"
	auto_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_GOLD_SOFT, UiThemeB.COLOR_GOLD_DARK, 2, 10, 12.0, 8.0))
	page_vbox.add_child(auto_card)

	var auto_hbox: HBoxContainer = HBoxContainer.new()
	auto_hbox.add_theme_constant_override("separation", 12)
	auto_card.add_child(auto_hbox)

	var auto_thumb_frame: PanelContainer = PanelContainer.new()
	auto_thumb_frame.custom_minimum_size = Vector2(64.0, 64.0)
	auto_thumb_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	auto_thumb_frame.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_GOLD_DARK, 2, 8, 3.0, 3.0))
	auto_hbox.add_child(auto_thumb_frame)

	var auto_tex: Texture2D = _load_cached_item_texture("res://art/miniatures/poi_house.png")
	if auto_tex == null:
		auto_tex = _load_cached_item_texture("res://art/pois/card_house.png")
	if auto_tex != null:
		var auto_rect: TextureRect = TextureRect.new()
		auto_rect.texture = auto_tex if auto_tex.resource_path.contains("/miniatures/") else _create_item_art_atlas(auto_tex)
		auto_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		auto_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		auto_thumb_frame.add_child(auto_rect)

	var auto_info_vbox: VBoxContainer = VBoxContainer.new()
	auto_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	auto_info_vbox.add_theme_constant_override("separation", 2)
	auto_hbox.add_child(auto_info_vbox)

	_save_load_auto_title_label = Label.new()
	_save_load_auto_title_label.text = ""
	_save_load_auto_title_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_save_load_auto_title_label.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	auto_info_vbox.add_child(_save_load_auto_title_label)

	_save_load_auto_meta_label = Label.new()
	_save_load_auto_meta_label.text = ""
	_save_load_auto_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_load_auto_meta_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_save_load_auto_meta_label.add_theme_color_override("font_color", COLOR_TEXT)
	auto_info_vbox.add_child(_save_load_auto_meta_label)

	_save_load_auto_load_button = _create_button("", func(): trigger_load_autosave_slot())
	_bind_tr(_save_load_auto_load_button, "ui.save.load", "불러오기")
	_save_load_auto_load_button.name = "AutoSaveLoadButton"
	_save_load_auto_load_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_save_load_auto_load_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save_load_auto_load_button.custom_minimum_size = Vector2(114.0, 38.0)
	UiThemeB.apply_button_theme(_save_load_auto_load_button, &"menu_gold")
	auto_hbox.add_child(_save_load_auto_load_button)

	# 2) 수동 슬롯 3칸 (Slot 1 ~ 3: 썸네일 + 메타 + LOAD / OVERWRITE(SAVE NEW) / DELETE)
	_save_load_slot_title_labels.clear()
	_save_load_slot_meta_labels.clear()
	_save_load_slot_cards.clear()
	_save_load_slot_thumbs.clear()
	_save_load_slot_load_buttons.clear()
	_save_load_slot_overwrite_buttons.clear()
	_save_load_slot_delete_buttons.clear()
	var slot_art_paths: Array[String] = [
		"res://art/miniatures/poi_tent.png",
		"res://art/miniatures/poi_windmill.png",
		"res://art/miniatures/poi_supply_post.png",
	]
	for s_idx: int in range(1, 4):
		var slot_card: PanelContainer = PanelContainer.new()
		slot_card.name = "ManualSaveSlotCard_%d" % s_idx
		slot_card.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(Color(0.99, 0.98, 0.95, 1.0), UiThemeB.COLOR_SAND_DEEP.darkened(0.12), 1, 8, 10.0, 7.0))
		page_vbox.add_child(slot_card)
		_save_load_slot_cards.append(slot_card)

		var slot_hbox: HBoxContainer = HBoxContainer.new()
		slot_hbox.add_theme_constant_override("separation", 10)
		slot_card.add_child(slot_hbox)

		var thumb_box: PanelContainer = PanelContainer.new()
		thumb_box.custom_minimum_size = Vector2(54.0, 54.0)
		thumb_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thumb_box.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_SAND, UiThemeB.COLOR_SAND_DEEP, 1, 6, 2.0, 2.0))
		slot_hbox.add_child(thumb_box)

		var thumb_rect: TextureRect = TextureRect.new()
		var stex: Texture2D = _load_cached_item_texture(slot_art_paths[s_idx - 1])
		if stex != null:
			thumb_rect.texture = stex
		thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb_rect.visible = false
		thumb_box.add_child(thumb_rect)
		_save_load_slot_thumbs.append(thumb_rect)

		var slot_info_vbox: VBoxContainer = VBoxContainer.new()
		slot_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_info_vbox.add_theme_constant_override("separation", 2)
		slot_hbox.add_child(slot_info_vbox)

		var s_title: Label = Label.new()
		s_title.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		s_title.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
		slot_info_vbox.add_child(s_title)
		_save_load_slot_title_labels.append(s_title)

		var meta_lbl: Label = Label.new()
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
		meta_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		slot_info_vbox.add_child(meta_lbl)
		_save_load_slot_meta_labels.append(meta_lbl)

		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_row.add_theme_constant_override("separation", 6)
		slot_hbox.add_child(btn_row)

		var captured_slot: int = s_idx
		var load_btn: Button = _create_button("", func(): trigger_load_manual_slot(captured_slot))
		_bind_tr(load_btn, "ui.save.load", "불러오기")
		load_btn.name = "Slot%dLoadButton" % s_idx
		load_btn.custom_minimum_size = Vector2(78.0, 34.0)
		UiThemeB.apply_button_theme(load_btn, &"secondary")
		var ow_btn: Button = _create_button("", func(): trigger_save_manual_slot(captured_slot))
		ow_btn.name = "Slot%dOverwriteButton" % s_idx
		ow_btn.custom_minimum_size = Vector2(106.0, 34.0)
		UiThemeB.apply_button_theme(ow_btn, &"gold")
		var del_btn: Button = _create_button("", func(): trigger_delete_manual_slot(captured_slot))
		_bind_tr(del_btn, "ui.save.delete", "삭제")
		del_btn.name = "Slot%dDeleteButton" % s_idx
		del_btn.custom_minimum_size = Vector2(88.0, 34.0)
		UiThemeB.apply_button_theme(del_btn, &"danger")

		btn_row.add_child(load_btn)
		btn_row.add_child(ow_btn)
		btn_row.add_child(del_btn)
		_save_load_slot_load_buttons.append(load_btn)
		_save_load_slot_overwrite_buttons.append(ow_btn)
		_save_load_slot_delete_buttons.append(del_btn)

	page_vbox.add_child(HSeparator.new())

	# 3) 하단 푸터 1줄 통합: [ CANCEL ] | WORLD SEED: [입력창] [🎲 RANDOM] | [ CLOSE ] (시안 B 1:1 배치)
	var footer_row: HBoxContainer = HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	page_vbox.add_child(footer_row)

	_save_load_cancel_button = _create_button("", close_save_load_modal)
	_bind_tr(_save_load_cancel_button, "ui.common.cancel", "취소")
	_save_load_cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_save_load_cancel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save_load_cancel_button.custom_minimum_size = Vector2(108.0, 36.0)
	UiThemeB.apply_button_theme(_save_load_cancel_button, &"secondary")
	footer_row.add_child(_save_load_cancel_button)

	var seed_center_vbox: VBoxContainer = VBoxContainer.new()
	seed_center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_center_vbox.add_theme_constant_override("separation", 3)
	footer_row.add_child(seed_center_vbox)

	var seed_row: HBoxContainer = HBoxContainer.new()
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seed_row.add_theme_constant_override("separation", 8)
	seed_center_vbox.add_child(seed_row)

	var seed_lbl: Label = Label.new()
	_bind_tr(seed_lbl, "ui.save.seed", "월드 시드")
	seed_lbl.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	seed_lbl.add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
	seed_row.add_child(seed_lbl)

	_world_seed_input = LineEdit.new()
	_world_seed_input.name = "WorldSeedInput"
	_world_seed_input.custom_minimum_size = Vector2(230.0, 34.0)
	_world_seed_input.text = "2026"
	_world_seed_input.placeholder_text = "예: 4829-X92-WOLF"
	_world_seed_input.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_world_seed_input.add_theme_stylebox_override("normal", UiThemeB.create_panel_style(UiThemeB.COLOR_CREAM, UiThemeB.COLOR_SAND_DEEP.darkened(0.2), 1, 6, 8.0, 4.0))
	_world_seed_input.add_theme_color_override("font_color", COLOR_TEXT)
	_world_seed_input.text_submitted.connect(_on_world_seed_submitted)
	seed_row.add_child(_world_seed_input)

	_world_seed_random_button = _create_button("", func(): trigger_randomize_world_seed())
	_bind_tr(_world_seed_random_button, "ui.save.random", "무작위")
	_world_seed_random_button.name = "WorldSeedRandomButton"
	_world_seed_random_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_world_seed_random_button.custom_minimum_size = Vector2(114.0, 34.0)
	UiThemeB.apply_button_theme(_world_seed_random_button, &"secondary")
	_apply_button_icon(_world_seed_random_button, "res://art/ui/dice/die_d6_5.png")
	seed_row.add_child(_world_seed_random_button)

	_world_seed_code_label = Label.new()
	_world_seed_code_label.text = "시드 코드: - · 고유한 헥스 지형·POI·위험 구역을 생성합니다."
	_world_seed_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_seed_code_label.add_theme_font_size_override("font_size", MIN_FONT_SIZE)
	_world_seed_code_label.add_theme_color_override("font_color", COLOR_MUTED)
	seed_center_vbox.add_child(_world_seed_code_label)

	_save_load_close_button = _create_button("", close_save_load_modal)
	_bind_tr(_save_load_close_button, "ui.common.close", "닫기")
	_save_load_close_button.name = "SaveLoadCloseButton"
	_save_load_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_save_load_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save_load_close_button.custom_minimum_size = Vector2(108.0, 36.0)
	UiThemeB.apply_button_theme(_save_load_close_button, &"menu_gold")
	footer_row.add_child(_save_load_close_button)
	apply_responsive_layout()


func _on_world_seed_submitted(new_text: String) -> void:
	var cleaned: String = new_text.strip_edges()
	if not cleaned.is_empty():
		trigger_set_world_seed_text(cleaned)
	else:
		_refresh_save_load_modal()


func _refresh_save_load_modal() -> void:
	if _save_load_modal_panel == null or not is_instance_valid(_save_load_modal_panel):
		return
	var snap: Dictionary = get_save_load_slots_snapshot()
	var auto_meta: Dictionary = snap.get("autosave", {}) as Dictionary
	var auto_valid: bool = bool(auto_meta.get("valid", false))
	if _save_load_auto_title_label != null:
		if auto_valid:
			var a_loc: String = _tr("ui.save.at_shelter", "거점 쉼터") if bool(auto_meta.get("has_shelter", false)) else _tr("ui.save.outdoors", "야외")
			_save_load_auto_title_label.text = _tr("ui.save.auto_title", "자동 저장 · %d일차 · %s", [int(auto_meta.get("day", 1)), a_loc])
		else:
			_save_load_auto_title_label.text = _tr("ui.save.auto_empty", "자동 저장 · 비어 있음")
	if _save_load_auto_meta_label != null:
		_save_load_auto_meta_label.text = _format_slot_meta_line(auto_meta, true)
		_save_load_auto_meta_label.add_theme_color_override("font_color", COLOR_TEXT if auto_valid else COLOR_MUTED)
	if _save_load_auto_load_button != null:
		_save_load_auto_load_button.disabled = not auto_valid

	var manual_slots: Array = snap.get("manual_slots", []) as Array
	for i: int in range(mini(3, manual_slots.size())):
		var smeta: Dictionary = manual_slots[i] as Dictionary
		var svalid: bool = bool(smeta.get("valid", false))
		var s_num: int = i + 1
		if i < _save_load_slot_title_labels.size():
			if svalid:
				var loc_s: String = _tr("ui.save.at_shelter", "거점 쉼터") if bool(smeta.get("has_shelter", false)) else _tr("ui.save.outdoors", "야외")
				_save_load_slot_title_labels[i].text = _tr("ui.save.slot_title", "슬롯 %d · %d일차 · %s", [s_num, int(smeta.get("day", 1)), loc_s])
				_save_load_slot_title_labels[i].add_theme_color_override("font_color", UiThemeB.COLOR_WOOD_DARK)
			else:
				_save_load_slot_title_labels[i].text = _tr("ui.save.slot_empty", "슬롯 %d · 비어 있음", [s_num])
				_save_load_slot_title_labels[i].add_theme_color_override("font_color", COLOR_MUTED)
		if i < _save_load_slot_cards.size():
			_save_load_slot_cards[i].add_theme_stylebox_override(
				"panel",
				UiThemeB.create_panel_style(
					Color(0.99, 0.98, 0.95, 1.0) if svalid else UiThemeB.COLOR_SAND.lightened(0.04),
					UiThemeB.COLOR_SAND_DEEP.darkened(0.15) if svalid else UiThemeB.COLOR_SAND_DEEP,
					1,
					8,
					10.0,
					7.0
				)
			)
		if i < _save_load_slot_thumbs.size():
			_save_load_slot_thumbs[i].visible = svalid
		if i < _save_load_slot_meta_labels.size():
			_save_load_slot_meta_labels[i].text = _format_slot_meta_line(smeta, false)
			_save_load_slot_meta_labels[i].add_theme_color_override("font_color", COLOR_TEXT if svalid else COLOR_MUTED)
		if i < _save_load_slot_load_buttons.size():
			_save_load_slot_load_buttons[i].disabled = not svalid
		if i < _save_load_slot_delete_buttons.size():
			_save_load_slot_delete_buttons[i].disabled = not svalid
		if i < _save_load_slot_overwrite_buttons.size():
			_save_load_slot_overwrite_buttons[i].text = _tr("ui.save.overwrite", "덮어쓰기") if svalid else _tr("ui.save.new", "새로 저장")
			_save_load_slot_overwrite_buttons[i].disabled = (_game_state == null or not is_instance_valid(_game_state))
			UiThemeB.apply_button_theme(_save_load_slot_overwrite_buttons[i], &"gold" if svalid else &"secondary")

	if _world_seed_input != null:
		var custom_code: String = str(_game_state.get("world_seed_code")).strip_edges() if (_game_state != null and is_instance_valid(_game_state) and _game_state.get("world_seed_code") != null) else ""
		_world_seed_input.text = custom_code if not custom_code.is_empty() else str(int(snap.get("world_seed", 2026)))
	_update_world_seed_code_label()
