extends Node
## BeAloneReborn 핵심 런타임 상태(AP, 일차, 카드 인벤토리, 생존 수치)를 관리한다.
##
## 설계 원칙:
## - 기획 정본은 docs/GDD.md로 통일한다.
## - GDD 확정 규칙(일일 AP 4, 이동 시 카드 40장 제한, 생존 수치 클램프)을 단일 진입점으로 유지한다.
## - Autoload 전역 싱글톤으로 등록하거나, 단위 테스트에서는 GameState.new()로 독립 인스턴스를 사용한다.
## - 아직 확정되지 않은 세부 밸런스(일일 소모량, 스트레스 임계치, 야간 패널티, 전투 공식)는
##   placeholder/주석으로 남기고 추후 데이터 또는 전용 모듈로 분리한다.

# ==============================================================================
# 시그널 (향후 헥스/시야, 카드 UI, 주사위 전투 모듈 연결용)
# ==============================================================================
signal ap_changed(current_ap: int, max_ap: int)
signal cold_chilled(before: float, after: float) ## 한파 속에서 행동력을 써 체온이 내려갔을 때
signal inventory_changed(card_count: int, max_cards: int, is_over_limit: bool)
signal vitals_changed(vitals: Dictionary)
signal day_advanced(new_day: int)
signal victory_achieved(day: int, target_days: int)
signal stats_changed(stat_details: Array)
signal stat_grown(stat_name: String, new_base: int)
signal trait_discovered(trait_id: String)
signal save_mode_changed(mode: StringName)
signal game_mode_changed(mode: StringName)
signal effects_changed(effects: Array)
signal equipment_changed(equipment: Dictionary)
signal relic_added(relic: Dictionary)

# ==============================================================================
# 상수
# ==============================================================================
## 옛 세이브에 남아 있는 아이템 id와 지금 쓰는 id
const StackLimits := preload("res://scripts/core/stack_limits.gd")
const LEGACY_ITEM_IDS: Dictionary = {"scrap_cloth": "cloth", "med_kit": "medkit", "wood_log": "branch"}
const DEFAULT_START_DAY: int = 1
const DEFAULT_TARGET_SURVIVAL_DAYS: int = 50 # 보통 난이도의 목표 일수. 한 판 30분 정도를 겨냥한다
const GAME_MODE_SURVIVAL_DAYS: StringName = &"survival_days"
const GAME_MODE_ENDLESS_ENDING: StringName = &"endless_ending"
const DEFAULT_MAX_AP: int = 4                # GDD [T-01] 확정: 일일 행동력 4
## V2-11: 난이도 프리셋. 배율은 %(정수)로 두며, 보통(100%)이 기준이다. 난이도를 더하려면 여기와 DIFFICULTY_IDS에만 넣으면 된다.
## enemy_count_pct: 지도 위 적의 수와 적이 흔적을 따라올 확률. enemy_growth: [일차, 적 체력·공격 배율]이며 그날부터 앞의 배율을 대신한다.
## surround_max: 여러 적과 싸울 때 적의 공격에 더하는 포위 보정의 한도 (CombatSession.get_surround_bonus).
## gear_drop_pct: 채집·전리품에서 무기와 방어구가 나오는 비율. gear_bonus: 무기 공격력과 방어구 방어에 더하는 값.
## trade_rate_pct: 상인과 캠프가 교환할 때 달라고 하는 물건의 양.
## sleep_hp: 하룻밤 기본 체력 회복. sleep_hp_per_ap: 남기고 잔 행동력 1당 더하는 회복. sleep_bleed: 출혈 중에 잘 때 잃는 체력 (RestRecovery)
## growth_max: 행동으로 오르는 기본 스탯의 한도. combat_growth_max: 그중 근력과 민첩의 한도.
const DEFAULT_DIFFICULTY: StringName = &"normal"
const DIFFICULTY_IDS: Array[StringName] = [&"easy", &"normal", &"hardcore"]
const DIFFICULTY_PRESETS: Dictionary = {
	&"easy": {
		"label": "쉬움", "max_ap": 5, "target_days": 35,
		"vital_drain_pct": 101, "outdoor_drop_pct": 97, "traces_limit_pct": 108, "zero_ap_hp_penalty": 16,
		"enemy_hp_pct": 100, "enemy_attack_pct": 99, "enemy_count_pct": 93, "enemy_growth": [], "surround_max": 0,
		"gear_drop_pct": 114, "gear_bonus": 0, "trade_rate_pct": 92,
		"growth_max": 3, "combat_growth_max": 3, "vaccine_medicine": 3, "trust_goal": 9,
		"sleep_hp": 4, "sleep_hp_per_ap": 2, "sleep_bleed": 5,
	},
	&"normal": {
		"label": "보통", "max_ap": DEFAULT_MAX_AP, "target_days": DEFAULT_TARGET_SURVIVAL_DAYS,
		"vital_drain_pct": 106, "outdoor_drop_pct": 105, "traces_limit_pct": 100, "zero_ap_hp_penalty": COMBAT_ZERO_AP_HP_PENALTY,
		"enemy_hp_pct": 106, "enemy_attack_pct": 105, "enemy_count_pct": 100, "enemy_growth": [[25, 115], [45, 125]], "surround_max": 1,
		"gear_drop_pct": 100, "gear_bonus": 0, "trade_rate_pct": 100,
		"growth_max": 3, "combat_growth_max": 3, "vaccine_medicine": 4, "trust_goal": 10,
		"sleep_hp": 3, "sleep_hp_per_ap": 2, "sleep_bleed": 6,
	},
	&"hardcore": {
		"label": "하드코어", "max_ap": 4, "target_days": 70,
		"vital_drain_pct": 107, "outdoor_drop_pct": 110, "traces_limit_pct": 95, "zero_ap_hp_penalty": 22,
		"enemy_hp_pct": 112, "enemy_attack_pct": 112, "enemy_count_pct": 105, "enemy_growth": [[25,120],[50,135]], "surround_max": 2,
		"gear_drop_pct": 95, "gear_bonus": 0, "trade_rate_pct": 105,
		"growth_max": 2, "combat_growth_max": 2, "vaccine_medicine": 5, "trust_goal": 14,
		"sleep_hp": 2, "sleep_hp_per_ap": 2, "sleep_bleed": 6,
	},
}
const AP_HUNGER_DRAIN_PER_AP: int = 1        # AP 1 소모당 시간 경과 허기 소폭 감소
const AP_THIRST_DRAIN_PER_AP: int = 3        # AP 1 소모당 시간 경과 갈증 소폭 감소
const TURN_END_HP_DRAIN: int = 0             # v0.3.6: 정상 상태 턴 종료 시 기본 HP 감소 없음 (임계치 이하 시에만 연동)
const TURN_END_HUNGER_DRAIN: int = 6         # 하룻밤 자는 동안 줄어드는 허기
const TURN_END_THIRST_DRAIN: int = 10        # 하룻밤 자는 동안 줄어드는 갈증
# 관리자 화면(개발자 모드)에 나오는 수치. 항목을 더하면 tab에 적은 화면에 저절로 나온다. 이름은 ui.dev.<key>
# 이벤트의 선택지, 채집 표, 적의 능력치처럼 표에 있는 값은 Tuning이 따로 덮어쓴다
const BALANCE_PARAMS: Dictionary = {
	"tile_event_pct": {"default": HexGrid.TILE_EVENT_PCT, "min": 0, "max": 60, "step": 1, "tab": "event"},
	"hidden_event_pct": {"default": HexGrid.HIDDEN_EVENT_PCT, "min": 0, "max": 100, "step": 1, "tab": "event"},
	"event_vary_pct": {"default": EventVariation.DEFAULT_PCT, "min": 0, "max": 60, "step": 5, "tab": "event"},
	"trust_goal": {"default": 10, "min": 1, "max": 40, "step": 1, "tab": "ending"}, # 기본값은 난이도 표의 trust_goal
	"survivor_first_day": {"default": EndingSystem.SURVIVOR_FIRST_DAY, "min": 1, "max": 50, "step": 1, "tab": "ending"},
	"survivor_cooldown": {"default": EndingSystem.SURVIVOR_COOLDOWN_DAYS, "min": 1, "max": 20, "step": 1, "tab": "ending"},
	"survivor_pct": {"default": EndingSystem.SURVIVOR_PCT, "min": 0, "max": 100, "step": 1, "tab": "ending"},
	"survivor_dc": {"default": EndingSystem.SURVIVOR_DC, "min": 1, "max": 15, "step": 1, "tab": "ending"},
	"sleep_sanity": {"default": SLEEP_SAFE_STRESS_RELIEF, "min": 0, "max": 40, "step": 1, "tab": "survival"},
	"guilt_sanity": {"default": GUILT_SANITY, "min": 0, "max": 40, "step": 1, "tab": "survival"},
	"sleep_hunger": {"default": TURN_END_HUNGER_DRAIN, "min": 0, "max": 40, "step": 1, "tab": "survival"},
	"sleep_thirst": {"default": TURN_END_THIRST_DRAIN, "min": 0, "max": 40, "step": 1, "tab": "survival"},
	"enemy_cap_min": {"default": 8, "min": 1, "max": 20, "step": 1, "tab": "enemy"}, # HexGrid.ENEMY_CAP_MIN
	"enemy_cap_max": {"default": 20, "min": 1, "max": 30, "step": 1, "tab": "enemy"}, # HexGrid.ENEMY_CAP_MAX
	"enemy_spawn_per_turn": {"default": 6, "min": 0, "max": 10, "step": 1, "tab": "enemy"},
	"move_spawn_pct": {"default": 25, "min": 0, "max": 100, "step": 5, "tab": "enemy"}, # ForagingSystem.MOVE_SPAWN_BASE_CHANCE
	"wander_spawn_pct": {"default": 15, "min": 0, "max": 50, "step": 1, "tab": "enemy"},
	"track_pct": {"default": 50, "min": 0, "max": 100, "step": 5, "tab": "survival"}, # HuntingSystem.TRACK_CHANCE
	"cold_ap_drop": {"default": COLD_AP_BODY_TEMP_DROP, "min": 0, "max": 2, "step": 0.1, "tab": "survival"},
	"campfire_ap": {"default": 1, "min": 0, "max": 4, "step": 1, "tab": "survival"}, # 성냥 없이 나뭇가지로 불을 피울 때
	"overtime_hp": {"default": COMBAT_ZERO_AP_HP_PENALTY, "min": 0, "max": 90, "step": 1, "tab": "survival"}, # 기본값은 난이도 표의 zero_ap_hp_penalty
	"overtime_hp_step": {"default": 10, "min": 0, "max": 50, "step": 1, "tab": "survival"},
	"overtime_per_turn": {"default": 2, "min": 0, "max": 5, "step": 1, "tab": "survival"},
	"golden_chest_pct": {"default": HexGrid.GOLDEN_CHEST_PCT, "min": 0, "max": 20, "step": 0.1, "tab": "event"},
	"crisis_interval": {"default": CrisisSystem.INTERVAL_DAYS, "min": 7, "max": 30, "step": 1, "tab": "enemy"},
	"coldwave_first": {"default": CrisisSystem.COLD_FIRST_DAY, "min": 3, "max": 40, "step": 1, "tab": "survival"},
	"coldwave_gap": {"default": CrisisSystem.COLD_GAP_DAYS, "min": 9, "max": 40, "step": 1, "tab": "survival"},
	"coldwave_nights": {"default": CrisisSystem.COLD_NIGHTS, "min": 1, "max": 7, "step": 1, "tab": "survival"},
	"coldwave_power_pct": {"default": CrisisSystem.COLD_POWER_PCT, "min": 0, "max": 200, "step": 5, "tab": "survival"},
	"coldwave_last_pct": {"default": CrisisSystem.COLD_LAST_PCT, "min": 100, "max": 200, "step": 5, "tab": "survival"},
	"final_storm_pct": {"default": CrisisSystem.FINAL_STORM_PCT, "min": 50, "max": 200, "step": 5, "tab": "survival"},
	"daily_temp_drop": {"default": 0.5, "min": 0, "max": 2, "step": 0.1, "tab": "survival"},
	"sleep_fire_temp": {"default": 1.0, "min": 0, "max": 2, "step": 0.1, "tab": "survival"},
	"starve_hp": {"default": 8, "min": 0, "max": 50, "step": 1, "tab": "survival"}, # 허기나 갈증이 0인 밤에 각각 잃는 체력
	"growth_step1": {"default": StatGrowth.EXP_STEPS[0], "min": 1, "max": 500, "step": 1, "tab": "survival"},
	"growth_step2": {"default": StatGrowth.EXP_STEPS[1], "min": 1, "max": 500, "step": 1, "tab": "survival"},
	"growth_step3": {"default": StatGrowth.EXP_STEPS[2], "min": 1, "max": 500, "step": 1, "tab": "survival"},
	"growth_daily_cap": {"default": StatGrowth.DAILY_EXP_CAP, "min": 0, "max": 100, "step": 1, "tab": "survival"},
	"growth_cap": {"default": 3, "min": 0, "max": 3, "step": 1, "tab": "survival"}, # 기본값은 난이도 표의 growth_max
	"growth_cap_combat": {"default": 3, "min": 0, "max": 3, "step": 1, "tab": "survival"}, # 근력과 민첩. 난이도 표의 combat_growth_max
	"horde_hide_pct": {"default": 70, "min": 5, "max": 95, "step": 5, "tab": "event"}, # 좀비가 몰려올 때 숨기 성공(%)
	"horde_trace_pct": {"default": 5, "min": 0, "max": 20, "step": 1, "tab": "event"}, # 흔적 1마다 숨기에서 빼는 값(%)
	"horde_defend_combat_pct": {"default": 50, "min": 0, "max": 100, "step": 5, "tab": "event"},
	"horde_defend_hp_pct": {"default": 75, "min": 10, "max": 100, "step": 5, "tab": "event"}, # 방어 태세로 싸울 때 적 체력(%)
	"horde_loot_extra": {"default": 1, "min": 0, "max": 5, "step": 1, "tab": "event"},
	"trap_damage": {"default": HexGrid.TRAP_DAMAGE, "min": 0, "max": 100, "step": 1, "tab": "enemy"},
	"camp_attack": {"default": 1, "min": 0, "max": 10, "step": 1, "tab": "survival"}, # 생존자 캠프 칸에서 싸울 때
	"camp_defense": {"default": 1, "min": 0, "max": 10, "step": 1, "tab": "survival"},
	"nest_interval": {"default": NestSystem.INTERVAL_DAYS, "min": 2, "max": 30, "step": 1, "tab": "enemy"},
	"nest_relic_pct": {"default": NestSystem.RELIC_PCT, "min": 0, "max": 100, "step": 5, "tab": "enemy"},
}
const COLD_AP_BODY_TEMP_DROP: float = 0.3    # 한파 때 불에서 떨어져 AP 1을 쓸 때마다 내려가는 체온
const COLD_AP_SHELTERED_RATIO: float = 0.5   # 거점 안이거나 FULL_GEAR_WARMTH만큼 따뜻한 옷을 입었으면 이만큼만 내려간다 (둘 다면 곱한다)
const FULL_GEAR_WARMTH: float = 8.0          # 방한 외투의 보온. 이보다 얇은 옷은 보온에 비례해 덜 줄인다
const HUNGER_HP_LOSS_THRESHOLD: int = 0      # v2.50: 허기가 0일 때만 체력 감소 (양은 starve_hp)
const THIRST_HP_LOSS_THRESHOLD: int = 0      # v2.50: 갈증이 0일 때만 체력 감소 (양은 starve_hp)
const BODY_TEMP_HP_LOSS_LOW: float = 35.0    # v0.3.6: 저체온(35.0℃ 이하) 시 체력 감소 연동
const BODY_TEMP_HP_LOSS_HIGH: float = 38.5   # v0.3.6: 고열(38.5℃ 이상) 시 체력 감소 연동
const VITAL_THRESHOLD_HP_PENALTY: int = 4    # v0.3.6: 임계치 위반 항목당 턴 종료 HP 감소량
const SHELTER_DEFENSE: int = 2               # 거점 안에서 싸울 때 더하는 방어
const COMBAT_ENTRY_AP_COST: int = 1          # 전투 진입/반영 시 AP 1 강제 소모
const COMBAT_ZERO_AP_HP_PENALTY: int = 20    # AP 0 이하 상태에서 전투 시 HP 20 차감
const MAX_CARDS: int = 20                    # 기본 가방 칸 수. 겹친 카드는 한 칸이다 (StackLimits). 이동하려면 이 칸 수 이하여야 한다
const CARD_LIMIT_PER_STRENGTH: int = 1       # GDD [STAT-02]: 근력 1당 가방 칸 ±1 보정
const MIN_CARD_LIMIT: int = 10               # 음수/과소 한도 방어 하한
const MAX_CARD_LIMIT_CAP: int = 30           # 과도 상한 방어 상한
const SAVE_SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save_mvp.json"
const MANUAL_SAVE_SLOT_COUNT: int = 3
const DEFAULT_WORLD_SEED: int = 2026
const EQUIPMENT_SLOT_KEYS: Array[String] = ["weapon", "armor", "accessory"]
const EQUIPMENT_SLOT_LABELS: Dictionary = {
	"weapon": "무기",
	"armor": "방어구",
	"accessory": "도구",
}
const DEFAULT_BASE_WEIGHT_LIMIT: float = 30.0
const MIN_WEIGHT_LIMIT: float = 15.0
const DEFAULT_HISTORY_PATH: String = "user://run_history_mvp.json"
const MAX_RUN_HISTORY_ENTRIES: int = 20
const SCREEN_STATE_MAIN_MENU: StringName = &"main_menu"
const SCREEN_STATE_PLAYING: StringName = &"playing"
const SAVE_MODE_NORMAL: StringName = &"normal"
const SAVE_MODE_IRONMAN: StringName = &"ironman"
const EFFECT_CATEGORY_BUFF: StringName = &"buff"
const EFFECT_CATEGORY_PASSIVE: StringName = &"passive"
const EFFECT_CATEGORY_DEBUFF: StringName = &"debuff"
const SLEEP_ZONE_SAFE: StringName = &"safe"
const SLEEP_ZONE_DANGER: StringName = &"danger"
const SLEEP_ZONE_NORMAL: StringName = &"normal"
const SLEEP_SAFE_STRESS_RELIEF: int = 4 # 정신력은 사치품과 안전한 잠으로만 오른다. 보통과 위험한 잠자리는 0
const GUILT_SANITY: int = 6 # 사람 하나를 쓰러뜨리고 이겼을 때 떨어지는 정신력. 한 사람 늘 때마다 절반씩 더한다
const GUILT_MAX_PEOPLE: int = 4
const SLEEP_SAFE_WELL_RESTED_TURNS: int = 2
const SLEEP_DANGER_RESTLESS_TURNS: int = 1
const ENDING_REASON_SAFE_RETURN: String = "무사 귀환"
const ENDING_REASON_CAMP_SETTLED: String = "캠프 정착"

# STAT-01/02 · N-11/N-12: 활성 효과 ID별 실제 보정값 (ID 기준 조회라 구버전 세이브의 효과에도 그대로 적용된다)
const EFFECT_STAT_MODIFIERS: Dictionary = {
	"well_rested": {"agility": 1},
	"restless_night": {"agility": -1},
}
const EFFECT_SCAVENGE_BONUS_PCT: Dictionary = {
	"scavengers_luck": 15,
	"well_rested": 5,
	"restless_night": -10,
}
const EFFECT_NIGHT_AMBUSH_AVOID_PCT: Dictionary = {
	"alert_watch": 20,
	"cover_tracks": 20, # 전투 후 정비: 흔적 지우기 (그날 밤만)
}
# 바이탈 기반 상태이상(get_active_effects의 cond_* ID)별 스탯 보정. 감염의 판정 보정은 get_infection_penalty()가 따로 반영하고 여기서는 악화 단계의 민첩만 다룬다.
const CONDITION_STAT_MODIFIERS: Dictionary = {
	"cond_bleeding": {"strength": -1},
	"cond_hypothermia": {"agility": -1},
	"cond_infection_worse": {"agility": -1},
}
# 장비의 칸과 수치. 관리자 화면에서 바꿀 수 있으므로 직접 읽지 말고 get_gear_stats()로 읽는다. 카드에 같은 이름의 필드가 있으면 그 값을 우선한다.
# 도구 칸에는 여기 적힌 것만 낀다. 성냥이나 횃불처럼 들고만 있으면 되는 물건은 장비가 아니다.
# hit_penalty: 명중 판정에서만 뺀다. 도끼는 공격 +5지만 명중에는 +1만 더해져 단검(+2)보다 잘 빗나간다.
# splash_pct: 맞히면 나머지 적에게 주는 피해 비율. first_shot_bonus: 전투의 첫 공격에 더하는 값
const DEFAULT_WEAPON_BONUS: int = 2
const DEFAULT_ARMOR_BONUS: int = 2
# makeshift: 장비로 만든 것이 아니라 손에 쥐면 무기가 되는 재료. 직접 장착해야만 쓰고, 수리하지 않으며, 난이도별 장비 발견 비율을 따르지 않는다
const GEAR_STATS: Dictionary = {
	"stone": {"slot": "weapon", "weapon_bonus": 1, "makeshift": true},
	"scrap_knife": {"slot": "weapon", "weapon_bonus": 2},
	"knife": {"slot": "weapon", "weapon_bonus": 2, "agility_bonus": 1},
	"crowbar": {"slot": "weapon", "weapon_bonus": 3, "strength_bonus": 1},
	"spear": {"slot": "weapon", "weapon_bonus": 3, "strength_bonus": 1, "agility_bonus": -1},
	"iron_pipe": {"slot": "weapon", "weapon_bonus": 3},
	"machete": {"slot": "weapon", "weapon_bonus": 4, "hit_penalty": 2},
	"axe": {"slot": "weapon", "weapon_bonus": 5, "hit_penalty": 4, "strength_bonus": 1, "agility_bonus": -1},
	"pistol": {"slot": "weapon", "weapon_bonus": 6},
	"shotgun": {"slot": "weapon", "weapon_bonus": 10, "splash_pct": 50, "reload_amount": 2}, # reload_amount: 탄약 상자 1개로 채우는 발수. 없으면 가득
	"hunting_rifle": {"slot": "weapon", "weapon_bonus": 8, "first_shot_bonus": 3, "agility_bonus": -1},
	"winter_coat": {"slot": "armor", "defense_bonus": 1, "warmth": 8},
	"rag_clothes": {"slot": "armor", "defense_bonus": 1, "warmth": 2},
	"leather_vest": {"slot": "armor", "defense_bonus": 2, "warmth": 4},
	"helmet": {"slot": "accessory", "defense_bonus": 3, "investigation_bonus": -1},
	"bulletproof_vest": {"slot": "armor", "defense_bonus": 4, "agility_bonus": -1, "warmth": 2},
	"compass": {"slot": "accessory", "agility_bonus": 1, "flee_bonus_pct": 5},
	"flashlight": {"slot": "accessory", "investigation_bonus": 1, "flee_bonus_pct": 5},
	"binoculars": {"slot": "accessory", "investigation_bonus": 2},
	"multitool": {"slot": "accessory", "finesse_bonus": 2},
	"grappling_hook": {"slot": "accessory", "agility_bonus": 1},
}
const BLEEDING_HP_PCT: int = 30
const HIGH_STRESS_THRESHOLD: int = 70

# 이벤트·전투 보상으로 얻을 수 있는 유물 풀 (중복 획득 없음)
const RELIC_POOL: Array[Dictionary] = [
	{"id": "hunters_compass", "tier": &"rare", "name": "사냥꾼의 나침반", "desc": "채집 행운 +15% · 도주율 +5%", "scavenge_bonus_pct": 15, "flee_bonus_pct": 5},
	{"id": "lucky_coin", "tier": &"common", "name": "행운의 동전", "desc": "채집 행운 +10%", "scavenge_bonus_pct": 10},
	{"id": "runner_charm", "tier": &"common", "name": "주자의 부적", "desc": "도주율 +10%", "flee_bonus_pct": 10},
	{"id": "climber_harness", "tier": &"common", "name": "등반가의 하네스", "desc": "근력 +1 (가방 +1칸)", "strength_bonus": 1},
	{"id": "worn_dancing_shoes", "tier": &"common", "name": "낡은 무용화", "desc": "민첩 +1 (소음·도주 보정)", "agility_bonus": 1},
	# F-2: *_bonus는 스탯·전투, 나머지 키는 get_relic_effect()로 각 규칙에서 읽는다
	{"id": "hiking_backpack", "tier": &"rare", "name": "낡은 등산 배낭", "desc": "채집에 성공하면 15% 확률로 1장 더", "forage_extra_pct": 15},
	{"id": "copper_canteen", "tier": &"common", "name": "구리 수통", "desc": "밤사이 갈증 -3 덜 소모", "sleep_thirst_relief": 3},
	{"id": "emergency_matchbox", "tier": &"common", "name": "비상 성냥갑", "desc": "모닥불 옆에서 잘 때 체감 온도 +4℃", "campfire_warmth": 4},
	{"id": "brass_compass", "tier": &"legendary", "name": "황동 나침반", "desc": "시야 +1칸", "vision_bonus": 1},
	{"id": "skeleton_keys", "tier": &"rare", "name": "다용도 열쇠뭉치", "desc": "손재주 +1 · 조사 +1", "finesse_bonus": 1, "investigation_bonus": 1},
	{"id": "dog_tag", "tier": &"rare", "name": "군용 인식표", "desc": "전투 방어 +1", "defense_bonus": 1},
	{"id": "wool_scarf", "tier": &"common", "name": "두꺼운 양모 목도리", "desc": "체감 온도 항상 +3℃", "warmth": 3},
	{"id": "pocket_watch", "tier": &"rare", "name": "낡은 회중시계", "desc": "정신력 +1 · 기호품의 정신력 회복 +4", "willpower_bonus": 1, "luxury_sanity": 4},
	{"id": "medic_badge", "tier": &"rare", "name": "구급대원 배지", "desc": "의술 +1 · 의약품 체력 회복 +5", "medicine_bonus": 1, "medicine_heal": 5},
	# 새 유물 20종: 값은 get_relic_effect()로 각 규칙에서 읽고, 뒤의 네 개는 이득과 손해가 함께 있다
	{"id": "oiled_whetstone", "tier": &"rare", "name": "기름 먹인 숫돌", "desc": "근접 공격이 맞아도 35% 확률로 무기가 닳지 않음", "wear_save_pct": 35},
	{"id": "can_silencer", "tier": &"common", "name": "깡통 소음기", "desc": "총소리 1단계 감소", "gun_noise_cut": 1},
	{"id": "rigged_dice", "tier": &"legendary", "name": "납 박힌 주사위", "desc": "전투마다 첫 다시 굴리기 AP 0", "free_rerolls": 1},
	{"id": "boxing_gloves", "tier": &"rare", "name": "낡은 권투 장갑", "desc": "무기 없이 싸울 때 공격 +2", "unarmed_attack": 2},
	{"id": "shooting_glasses", "tier": &"common", "name": "금 간 사격 안경", "desc": "전투 집중 보정 +1", "focus_bonus": 1},
	{"id": "rear_mirror", "tier": &"rare", "name": "헬멧용 후방 거울", "desc": "포위당해도 적의 공격이 오르지 않음", "ignore_surround": 1},
	{"id": "magnet_dish", "tier": &"common", "name": "정비공의 자석 접시", "desc": "승리 후 다른 정비를 골라도 장비 내구도 +1", "salvage_extra": 1},
	{"id": "water_straw", "tier": &"common", "name": "휴대용 정수 빨대", "desc": "오염된 물을 탈 없이 마심", "safe_water": 1},
	{"id": "gas_mask", "tier": &"rare", "name": "낡은 방독면", "desc": "감염이 오르는 양 -25%", "infection_cut_pct": 25},
	{"id": "family_photo", "tier": &"rare", "name": "코팅된 가족 사진", "desc": "체력 30% 이하면 공격 +2 · 판정 +2", "low_hp_power": 2},
	{"id": "tin_lunchbox", "tier": &"common", "name": "양철 도시락", "desc": "음식의 허기 회복 +5", "food_hunger": 5},
	{"id": "pine_broom", "tier": &"common", "name": "솔가지 빗자루", "desc": "턴이 끝날 때 흔적 1 더 지움", "traces_decay": 1},
	{"id": "access_card", "tier": &"common", "name": "보안 출입증", "desc": "심층 수색 판정 +2", "deep_search_check": 2},
	{"id": "trekking_pole", "tier": &"rare", "name": "경량 등산 스틱", "desc": "가방 10칸 이하면 하루 첫 이동의 AP 1 돌려받음", "light_move": 1},
	{"id": "dealer_ledger", "tier": &"rare", "name": "고물상 장부", "desc": "유물 3개마다 교환 값 -5% (최대 -30%)", "trade_cut_per_3": 5},
	{"id": "joker_card", "tier": &"common", "name": "접힌 조커 카드", "desc": "이벤트 도박 판정 +2", "gamble_check": 2},
	{"id": "tool_belt", "tier": &"legendary", "name": "덜컹거리는 공구 벨트", "desc": "하루 AP +1 · 무리하기 불가 · 턴이 끝날 때 흔적이 1 덜 지워짐", "max_ap_bonus": 1, "traces_decay": -1, "no_overtime": 1},
	{"id": "wire_gloves", "tier": &"rare", "name": "철사 감은 장갑", "desc": "무기로 근접 공격 +2 · 무기가 두 배로 닳음", "melee_attack": 2, "extra_wear": 1},
	{"id": "rot_vial", "tier": &"legendary", "name": "부패액 병", "desc": "좀비의 공격 -2 · 밤마다 감염 +2 (29까지)", "zombie_attack_cut": 2, "night_infection": 2},
	# 사람을 이긴 뒤의 죄책감을 줄이는 유물
	{"id": "prayer_beads", "tier": &"common", "name": "닳은 묵주", "desc": "죄책감 -50%", "guilt_cut_pct": 50},
	{"id": "raider_mask", "tier": &"rare", "name": "약탈자의 가면", "desc": "죄책감 없음 · 기호품의 정신력 회복 -4", "guilt_cut_pct": 100, "luxury_sanity": -4},
	{"id": "steel_plate", "tier": &"legendary", "name": "찌그러진 철판", "desc": "방어 +2 · 민첩 -1", "defense_bonus": 2, "agility_bonus": -1},
]
## 낮은 등급부터. weight는 아직 없는 유물 하나하나가 뽑힐 비중이다. 처음에는 일반 66%, 희귀 29%, 전설 5%쯤이다.
const RELIC_TIERS: Dictionary = {
	&"common": {"weight": 10, "label": "일반"},
	&"rare": {"weight": 5, "label": "희귀"},
	&"legendary": {"weight": 2, "label": "전설"},
}
const RELIC_TRADE_CUT_MAX_PCT: int = 30
const LIGHT_MOVE_MAX_CARDS: int = 10
const RELIC_DROP_CHANCE_BY_THREAT: Dictionary = {
	&"low": 0.0,
	&"medium": 0.10,
	&"high": 0.25,
}
const DEFAULT_STARTING_ITEMS: Array[Dictionary] = [
	{
		"id": "canned_food",
		"name_key": "ITEM_CANNED_FOOD_NAME",
		"desc_key": "ITEM_CANNED_FOOD_DESC",
		"korean_name": "통조림",
		"label": "통조림",
		"description": "보존 기간이 긴 비상 식량. 허기를 크게 채우고 체력을 소폭 회복합니다.",
		"category": "food",
		"card_path": "res://art/items/card_canned_food.png",
		"icon_path": "res://art/items/item_canned_food.png",
		"tags": ["식량", "일회용"],
		"effect": {"category": &"food", "kind": &"consumable", "label": "통조림", "delta": {"hp": 4, "stress": 0, "hunger": 22, "thirst": 4}},
	},
	{
		"id": "branch",
		"name_key": "ITEM_BRANCH_NAME",
		"desc_key": "ITEM_BRANCH_DESC",
		"korean_name": "나뭇가지",
		"label": "나뭇가지",
		"description": "모닥불·창 제작에 쓰이는 기본 목재 재료입니다.",
		"category": "general",
		"card_path": "res://art/items/card_branch.png",
		"icon_path": "res://art/items/item_branch.png",
		"tags": ["재료"],
	},
	{
		"id": "water_bottle",
		"name_key": "ITEM_WATER_BOTTLE_NAME",
		"desc_key": "ITEM_WATER_BOTTLE_DESC",
		"korean_name": "생수병",
		"label": "생수병",
		"description": "깨끗한 식수(최대 3회). 다 마시거나 비우면 빈 물병이 남습니다.",
		"category": "food",
		"card_path": "res://art/items/card_water_bottle.png",
		"icon_path": "res://art/items/item_water_bottle.png",
		"charges": 3,
		"max_charges": 3,
		"tags": ["수분", "용기"],
		"effect": {"category": &"food", "kind": &"consumable", "label": "생수병", "delta": {"hp": 0, "stress": 0, "hunger": 0, "thirst": 30}},
	},
]

# GDD v0.3 4단계: 런 종료 기록 로그 집계 기본 키
const DEFAULT_RUN_RECORDS: Dictionary = {
	"days_survived": 1,
	"survivors_met": 0,
	"zombies_met": 0,
	"raiders_met": 0,
	"attacks_count": 0,
	"flees_count": 0,
	"food_consumed": 0,
	"water_consumed": 0,
}

# 다국어화(i18n) 최소 키 사전 (누락 시 기본 문자열 폴백)
const I18N_TABLE: Dictionary = {
	"ko": {
		"ui.guide.locked": "아직 겪지 못한 특징",
		"ui.combat.flee_robbed": "성공률 %d%% (아이템 1개를 빼앗김)",
		"ui.log.high_ground": "언덕을 먼저 차지해 첫 공격이 +%d 됩니다",
		"ui.log.robbed": "약탈자에게 %s을(를) 빼앗겼습니다",
		"ui.combat.durability": "내구도 %d/%d",
		"ui.combat.weapon_wear": "%s 내구도 -%d (남은 내구도 %d/%d)",
		"ui.combat.weapon_broken": "%s 망가짐 (내구도 -%d)",
		"ui.tile.enemy_hunting": "나를 본 장갑 추적자: 끝까지 쫓아옴",
		"ui.log.ruins_ambush": "폐허에 숨어 있던 좀비가 덤벼듭니다",
		"ui.log.trap_smashed": "감염된 거구가 덫을 부쉈습니다",
		"ui.guide.enemies": "적",
		"ui.guide.tiles": "타일",
		"ui.guide.all": "전체",
		"ui.guide.traits": "특징",
		"ui.guide.drops": "여기서 채집할 수 있는 것",
		"ui.guide.tile_count": "지형 %d종",
		"ui.guide.move": "이동",
		"ui.guide.blocked": "지나갈 수 없음",
		"ui.guide.cover": "숨기",
		"ui.guide.yes": "가능",
		"ui.guide.no": "불가",
		"ui.guide.sight": "이 칸에서 시야",
		"ui.guide.normal": "보통",
		"ui.guide.forage": "채집",
		"ui.guide.forage_cost": "AP %d · 흔적 %d",
		"ui.guide.no_drops": "없음",
		"ui.guide.items": "아이템",
		"ui.guide.item_count": "아이템 %d종",
		"ui.guide.stack": "가방 한 칸에",
		"ui.guide.stack_value": "최대 %d개",
		"ui.guide.ammo": "탄약",
		"ui.guide.charges": "쓰는 횟수",
		"ui.guide.durability": "내구도",
		"ui.guide.effect": "효과",
		"ui.guide.recipe": "조합 재료",
		"ui.guide.needs_fire": "모닥불 필요",
		"ui.guide.sources": "얻는 방법",
		"ui.guide.no_source": "지금은 얻을 수 없습니다",
		"ui.guide.used_for": "이 재료로 만드는 것",
		"ui.guide.unknown_place": "아직 찾지 못한 곳",
		"ui.guide.way.start": "처음부터 가지고 있음",
		"ui.guide.way.forage": "채집",
		"ui.guide.way.site": "시설",
		"ui.guide.way.special": "특수 타일",
		"ui.guide.way.deep": "심층 수색",
		"ui.guide.way.water": "빈 물병으로 강가에서 물 뜨기",
		"ui.guide.way.hunt": "사냥",
		"ui.guide.way.enemy": "처치 보상",
		"ui.guide.way.event": "지도 이벤트",
		"ui.guide.way.trade": "교환",
		"ui.guide.way.nest": "좀비 둥지를 태운 보상",
		"ui.guide.way.dismantle": "분해",
		"ui.sleep.attackers": "%s 외 %d체",
		"ui.stat_source.equipment": "장비",
		"ui.stat_source.relic": "유물",
		"ui.stat_source.effect": "효과",
		"ui.stat_source.condition": "상태 이상",
		"ui.stat_source.cap": "보정 한도로 조정",
		"ui.growth.progress": "성장 +%d (최대 +%d) · 경험 %d/%d · 오늘 %d/%d",
		"ui.growth.max": "성장 +%d · 이 난이도의 최대치",
		"ui.growth.up": "%s %d → %d",
		"ui.growth.check": "%s 판정: 성공 +%d · 실패 +%d",
		"ui.growth.title": "행동으로 스탯이 올랐습니다",
		"ui.stat_source.base": "기본 %d · 보정 %s",
		"ui.stat_use.strength": "근력은 공격력과 가방 칸을 올립니다.",
		"ui.stat_use.agility": "민첩은 선공, 회피, 도주에 쓰입니다.",
		"ui.stat_use.investigation": "조사는 탐색 운과 수색 판정을 올립니다.",
		"ui.stat_use.medicine": "의술은 의료 이벤트 판정에 쓰입니다.",
		"ui.stat_use.finesse": "손재주는 함정 해체와 탐색 운에 쓰입니다.",
		"ui.stat_use.willpower": "의지는 정신력을 시험하는 판정에 쓰입니다.",
		"ui.derived.base": "기본",
		"ui.derived.attack_die": "합계 %d + 주사위 1~6 = %d~%d",
		"ui.derived.attack_bag_weapon": "가방에 든 무기 +%d (전투에서만)",
		"ui.derived.attack_unarmed": "맨손입니다. 무기를 장착하면 오릅니다.",
		"ui.derived.attack_note": "모두 더한 값에서 적의 방어를 뺀 만큼 피해를 줍니다.",
		"ui.derived.shelter": "거점 확보",
		"ui.derived.defense_note": "적에게 받는 피해를 이만큼 줄입니다.",
		"ui.derived.luck_note": "채집할 때 좋은 물건이 나올 확률에 더해집니다.",
		"ui.derived.flee_note": "실제 도주는 적의 민첩에 따라 달라집니다.",
		"ui.backpack.execute.trap": "덫 설치",
		"ui.action.trap": "덫 설치",
		"ui.action.trap_pick": "덫 거두기",
		"ui.action.trap_done": "남은 횟수 %d",
		"ui.reason.no_trap": "덫 없음",
		"ui.reason.trap_present": "이미 덫이 있음",
		"ui.log.trap_placed": "덫을 놓았습니다 (남은 횟수 %d). 좀비나 들개를 이쪽으로 끌어들이세요",
		"ui.log.trap_picked": "덫을 거두었습니다 (남은 횟수 %d)",
		"ui.log.trap_far": "멀리서 덫이 닫히는 소리가 들립니다",
		"ui.log.trap_killed": "%s이(가) 덫에 걸려 쓰러졌습니다",
		"ui.log.trap_hit": "%s이(가) 덫을 밟아 %d 피해 (체력 %d/%d)",
		"ui.log.trap_broke": "덫이 망가졌습니다",
		"ui.log.sunk": "%s이(가) 늪에 완전히 가라앉았습니다",
		"ui.tile.trap": "덫: 남은 %d회 · 좀비·들개 피해 %d · 사람은 비켜 감",
		"ui.animal.rabbit": "토끼",
		"ui.animal.deer": "사슴",
		"ui.tile.tracks": "%s 발자국: %s으로 이어짐 · %d일 뒤 사라짐",
		"ui.tile.animal": "%s 있음: 들어가면 사냥할 수 있음",
		"ui.tile.caught": "덫에 걸린 %s: 들어가면 거둠 · %d일 뒤 사라짐",
		"ui.log.tracks_found": "%s 발자국 발견. %s으로 이어집니다 (%d일 뒤 사라짐)",
		"ui.log.tracks_step": "%s 발자국이 %s으로 이어집니다",
		"ui.log.tracks_near": "%s 발견! 바로 옆 %s에 있습니다",
		"ui.log.tracks_faded": "%s 발자국이 사라졌습니다",
		"ui.log.trap_caught": "덫에 %s 걸림! %s에 있습니다",
		"ui.log.catch_lost": "덫에 걸린 %s: 다른 짐승이 먼저 가져갔습니다",
		"ui.log.trap_on_trail": "발자국 길목에 덫을 놓았습니다 (남은 횟수 %d). 자리를 비우고 하루를 보내면 걸릴 수 있습니다",
		"ui.hunt.collect": "덫 거두기",
		"ui.dev.track_pct": "발자국 발견 확률(%)",
		"ui.dev.add_item": "+ 물건 추가",
		"ui.dev.approach": "적이 다가올 확률(%)",
		"ui.dev.campfire_ap": "성냥 없이 불 피우는 AP",
		"ui.dev.cold_ap_drop": "한파 때 AP 1당 체온 감소(℃)",
		"ui.dev.coldwave_first": "첫 한파가 오는 날",
		"ui.dev.coldwave_gap": "한파 간격(일)",
		"ui.dev.coldwave_nights": "한파 길이(일)",
		"ui.dev.coldwave_power_pct": "한파 세기(%)",
		"ui.dev.coldwave_last_pct": "마지막 한파 세기(%)",
		"ui.dev.final_storm_pct": "최후의 대폭풍 강도(%)",
		"ui.crisis.final_storm": "최후의 대폭풍",
		"ui.crisis.final_storm_warn": "%d일 뒤 최후의 대폭풍이 닥칩니다",
		"ui.crisis.final_storm_active": "최후의 대폭풍 (%d밤 남음)",
		"ui.crisis.final_storm_wave": "최후의 대폭풍 속에서 좀비 떼가 사방에서 몰려옵니다!",
		"ui.crisis.final_storm_end": "최후의 대폭풍이 걷히고 아침 해가 떠올랐습니다!",
		"ui.campfire.fuel_kept": "대폭풍 밤: %s 1개를 투입해 모닥불을 유지했습니다",
		"ui.campfire.fuel_out": "연료가 없어 대폭풍 속에 모닥불이 꺼졌습니다",
		"ui.crisis.lull": "안정기 (%d일 남음)",
		"ui.crisis.lull_desc": "고비를 넘긴 정비 구간입니다. 야간 적 스폰이 절반으로 줄고 수면 체력 회복이 +20% 오릅니다.",
		"ui.crisis.lull_log": "안정기 시작: %d일간 적 등장이 줄고 수면 회복이 올라갑니다",
		"ui.forecast.title": "향후 7일 기상·위기 예보",
		"ui.forecast.day": "%d일",
		"ui.newgame.overwrite": "기존 저장(%s %d일차)은 다음 자동 저장 시 덮어씁니다.",
		"ui.newgame.overwrite_plain": "기존 저장은 다음 자동 저장 시 덮어씁니다.",
		"ui.newgame.difficulty_desc": "허기·갈증 x%.1f · 추위 x%.1f · 흔적 한도 %d%% · 적 수 x%.1f · 적 체력 x%.2f · 적 공격 x%.2f · 장비 발견 x%.1f (+%d) · 0 AP 전투 HP -%d",
		"ui.newgame.growth": " · %d일차+ x%.2f",
		"ui.forecast.calm": "평온",
		"ui.forecast.lull": "안정기",
		"ui.forecast.cold": "한파",
		"ui.forecast.horde": "좀비 떼",
		"ui.forecast.raid": "약탈자 습격",
		"ui.forecast.storm": "최후의 대폭풍",
		"ui.forecast.storm_wave": "대폭풍 · 좀비 러시",
		"ui.forecast.sunrise": "해돋이 (생존 달성)",
		"ui.dev.daily_temp_drop": "하루 기온 하강(℃)",
		"ui.dev.sleep_fire_temp": "모닥불 옆 잠의 체온 회복(℃)",
		"ui.dev.starve_hp": "허기·갈증 0일 때 체력 감소",
		"ui.dev.growth_step1": "성장 +1에 필요한 경험",
		"ui.dev.growth_step2": "성장 +2에 필요한 경험",
		"ui.dev.growth_step3": "성장 +3에 필요한 경험",
		"ui.dev.growth_daily_cap": "스탯 하나의 하루 경험 한도",
		"ui.dev.growth_cap": "스탯 성장 최대치",
		"ui.dev.growth_cap_combat": "근력·민첩 성장 최대치",
		"ui.dev.trap_damage": "덫 피해",
		"ui.dev.horde_hide_pct": "몰려올 때 숨기 성공(%)",
		"ui.dev.horde_trace_pct": "흔적 1당 숨기 감소(%)",
		"ui.dev.horde_defend_combat_pct": "방어 태세에서 전투가 날 확률(%)",
		"ui.dev.horde_defend_hp_pct": "방어 태세 전투의 적 체력(%)",
		"ui.dev.horde_loot_extra": "방어 태세 승리의 추가 전리품",
		"ui.dev.camp_attack": "캠프 칸 전투 공격 보너스",
		"ui.dev.camp_defense": "캠프 칸 전투 방어 보너스",
		"ui.dev.growth_actions": "행동별 성장",
		"ui.dev.growth_stat": "오르는 스탯",
		"ui.dev.growth_exp": "경험",
		"ui.dev.growth_none": "없음",
		"ui.dev.choice_grow_stat": "고르면 오르는 스탯",
		"ui.dev.choice_grow_exp": "고르면 얻는 경험",
		"ui.dev.overtime_hp": "무리하기 체력 비용",
		"ui.dev.overtime_hp_step": "연달아 무리할 때 더 드는 체력",
		"ui.dev.overtime_per_turn": "한 턴에 무리할 수 있는 횟수",
		"ui.dev.golden_chest_pct": "황금 상자가 놓일 확률(%)",
		"ui.dev.cards": "모두 얻는 물건",
		"ui.dev.file_save": "파일 저장",
		"ui.dev.file_open": "파일 열기",
		"ui.dev.file_names": "물건과 스탯의 이름표",
		"ui.dev.file_name": "항목",
		"ui.dev.file_value": "지금 값",
		"ui.dev.file_default": "기본값",
		"ui.dev.file_path": "경로",
		"ui.dev.file_intro": "\"지금 값\" 칸만 고쳐서 관리자 화면의 '파일 열기'로 불러오세요. 기본값과 경로 칸은 그대로 두세요. 성공 확률의 -1은 주사위로 정한다는 뜻입니다.",
		"ui.dev.file_saved": "관리자 화면의 값을 파일로 저장했습니다. 바꾼 값은 %d개입니다.",
		"ui.dev.file_error": "파일을 열 수 없습니다. 다른 곳을 골라 주세요.",
		"ui.dev.file_broken": "설정 파일이 아니거나 중간에 잘렸습니다. 지금 값은 그대로입니다.",
		"ui.dev.file_unavailable": "이 기기에서는 파일 창을 열 수 없습니다. 코드 복사와 붙여넣기를 써 주세요.",
		"ui.dev.roll_items": "판정에 더하는 물건",
		"ui.dev.roll_mode": "성공을 정하는 방법",
		"ui.dev.roll_dice": "주사위",
		"ui.dev.roll_fixed": "고정 확률",
		"ui.dev.roll_stat": "판정에 쓰는 스탯",
		"ui.dev.stat_same": "이벤트와 같음",
		"ui.dev.stat_auto": "조사·손재주 중 높은 쪽",
		"ui.dev.success_pct": "성공 확률(%)",
		"ui.dev.odds": "지금 능력치로 성공 %d%%",
		"ui.dev.remove_item": "이 장소에서 빼기",
		"ui.dev.removed": "뺀 물건 (누르면 되돌림)",
		"ui.dev.removed.pc": "뺀 물건 (클릭하면 되돌림)",
		"ui.dev.info_threat": "위험도 %s",
		"ui.dev.info_from": "앞 이벤트에서 이어짐: %s",
		"ui.dev.info_place": "지도에 표시가 생겨 찾아감",
		"ui.dev.info_meet": "걷다가 만남",
		"ui.dev.info_terrain": "나오는 곳: %s",
		"ui.dev.info_anywhere": "어디에나 나옴",
		"ui.dev.info_scenes": "장면 %d가지",
		"ui.dev.info_swap": "물건이 비슷한 것으로 가끔 바뀜",
		"ui.dev.info_fixed": "어느 칸에서나 똑같음",
		"ui.dev.info_forced": "피할 수 없음",
		"ui.dev.info_fail": "실패하면 %s",
		"ui.dev.info_sure": "판정 없이 언제나 성공",
		"ui.dev.info_trap": "함정이 있을 수 있음",
		"ui.dev.info_companion": "동료가 합류",
		"ui.dev.info_trust": "생존자 신뢰도 +%d",
		"ui.dev.info_next": "%s일 뒤 이어짐: %s",
		"ui.dev.info_deep": "특수 건물을 샅샅이 뒤질 때의 판정입니다. 성공하면 희귀한 물건을 4~6개 얻습니다.",
		"ui.dev.info_hunt": "발자국 끝에서 동물을 만났을 때의 판정입니다. 개와 함께 있거나 총을 들면 더 쉬워집니다.",
		"ui.dev.copy": "코드 복사",
		"ui.dev.paste": "코드 붙여넣기",
		"ui.dev.paste_confirm": "한 번 더 누르면 적용",
		"ui.dev.paste_confirm.pc": "한 번 더 클릭하면 적용",
		"ui.dev.code_copied": "바꾼 값 %d개를 코드로 복사했습니다. 메신저나 메모에 붙여 넣어 보관하세요.",
		"ui.dev.code_ready": "불러올 값은 %d개입니다. 적용하면 지금 바꿔 둔 값은 사라집니다.",
		"ui.dev.code_applied": "값 %d개를 적용했습니다.",
		"ui.dev.code_skipped": "이 버전에 없는 값 %d개는 건너뜁니다.",
		"ui.dev.code_not_found": "복사해 둔 코드가 없습니다. WC로 시작하는 코드를 복사한 뒤 다시 눌러 주세요.",
		"ui.dev.code_not_found.pc": "복사해 둔 코드가 없습니다. WC로 시작하는 코드를 복사한 뒤 다시 클릭해 주세요.",
		"ui.dev.code_version": "다른 버전의 게임에서 만든 코드라서 쓸 수 없습니다. 지금 값은 그대로입니다.",
		"ui.dev.code_broken": "코드가 잘렸거나 글자가 바뀌었습니다. 전체를 다시 복사해 주세요. 지금 값은 그대로입니다.",
		"ui.dev.tab_item": "음식·약",
		"ui.dev.sleep_sanity": "안전한 잠의 정신력 회복",
		"ui.dev.guilt_sanity": "죄책감",
		"ui.combat.guilt": "죄책감: 정신력 -%d (쓰러뜨린 사람 %d명)",
		"ui.combat.guilt_none": "유물 덕분에 죄책감을 느끼지 않습니다",
		"ui.log.item_noise": "소음 %d단계",
		"ui.dev.deep": "심층 수색",
		"ui.dev.enemy_agility": "민첩",
		"ui.dev.enemy_attack": "공격력",
		"ui.dev.enemy_defense": "방어력",
		"ui.dev.enemy_hp": "체력",
		"ui.dev.enemy_reward": "전리품",
		"ui.dev.enemy_share": "나오는 비율(%)",
		"ui.dev.event_dc": "판정 목표",
		"ui.dev.event_weight": "나오는 비중",
		"ui.dev.event_allow_random": "지도 없이 랜덤 등장",
		"ui.dev.event_random_on": "허용 (지도 + 랜덤)",
		"ui.dev.event_random_off": "지도 마커 전용",
		"ui.dev.forage_ap": "채집에 드는 행동",
		"ui.dev.forage_traces": "남는 흔적",
		"ui.dev.hidden_event_pct": "표시 없는 칸의 숨은 이벤트(%)",
		"ui.dev.event_vary_pct": "같은 이벤트의 수치 변화 폭(%)",
		"ui.dev.items": "쓰는 물건",
		"ui.dev.loot_weight": "나오는 비중 (오른쪽은 실제 확률)",
		"ui.dev.loot_count": "한 번에 나오는 개수의 확률(%) · 나머지는 1개",
		"ui.dev.loot_count_item": "%s %d개",
		"ui.dev.needs": "필요한 물건",
		"ui.dev.roll_items_info": "가진 것 가운데 보정이 가장 큰 하나만 더해집니다.",
		"ui.dev.add_item_kind": "+ 물건이나 종류 추가",
		"ui.dev.items_mode": "여러 개일 때",
		"ui.dev.items_any": "하나만 있으면 됨 (OR)",
		"ui.dev.items_all": "모두 필요 (AND)",
		"ui.dev.items_any_file": "하나만 있으면 됨 (1 = 예, 0 = 모두 필요)",
		"ui.dev.kind": "%s 종류",
		"ui.event.any_use": "이 중에서 씀: %s",
		"ui.event.any_need": "이 중에서 있으면 됨: %s",
		"ui.kind.weapon": "무기",
		"ui.kind.blade": "날붙이",
		"ui.kind.firearm": "총",
		"ui.kind.food": "음식",
		"ui.kind.medicine": "약",
		"ui.kind.luxury": "사치품",
		"ui.kind.fire": "불씨",
		"ui.kind.light": "조명",
		"ui.kind.tool": "공구",
		"ui.kind.material": "재료",
		"ui.dev.pool": "이 중 하나",
		"ui.dev.relic": "유물 확률(%)",
		"ui.dev.reset_confirm": "한 번 더 누르면 초기화",
		"ui.dev.reset_confirm.pc": "한 번 더 클릭하면 초기화",
		"ui.dev.survivor_cooldown": "다시 만나기까지(일)",
		"ui.dev.survivor_dc": "함께 수색 판정 목표",
		"ui.dev.survivor_first_day": "생존자를 만나는 첫날",
		"ui.dev.survivor_pct": "이동할 때 만날 확률(%)",
		"ui.dev.tab_ending": "엔딩",
		"ui.dev.tab_enemy": "적",
		"ui.dev.tab_gear": "장비",
		"ui.dev.gear_hit": "명중에서 빼는 값",
		"ui.dev.gear_first_shot": "첫 공격 보너스",
		"ui.dev.gear_splash": "다른 적 피해(%)",
		"ui.dev.gear_reload": "탄약 상자당 발수",
		"ui.dev.gear_warmth": "보온(℃)",
		"ui.dev.gear_vision": "시야(칸)",
		"ui.dev.alert_day": "경계가 시작되는 날",
		"ui.dev.crisis_day": "위기가 시작되는 날",
		"ui.dev.nest_relic_pct": "둥지를 태울 때 유물 확률(%)",
		"ui.dev.tab_event": "이벤트",
		"ui.dev.tab_loot": "얻는 물건",
		"ui.dev.tab_survival": "생존",
		"ui.dev.tile_event_pct": "지도에 보이는 이벤트(칸당 %)",
		"ui.dev.trap": "함정 확률(%)",
		"ui.dev.trust_goal": "생존자 합류에 필요한 신뢰도",
		"ui.dev.crisis_interval": "위기 간격(일)",
		"ui.dev.nest_interval": "둥지 간격(일)",
		"ui.action.trade": "물물교환",
		"ui.trade.accept": "교환하기",
		"ui.trade.talk.merchant": "길 위에선 물건이 곧 돈이지. 마음에 드는 게 있나?",
		"ui.trade.talk.camp": "어서 와요. 남는 물건이 있으면 서로 바꿔 씁시다.",
		"ui.trade.leaves": "%d일 뒤 떠남",
		"ui.trade.restock": "%d일 뒤 새 물건",
		"ui.trade.have": "보유 %d",
		"ui.trade.got": "%s을(를) 받았습니다",
		"ui.trade.sold_out": "준비한 물건을 모두 바꿨습니다",
		"ui.trade.pick": "오른쪽에서 내줄 물건을 하나 고르세요",
		"ui.tile.trader.merchant": "떠돌이 상인: 들어가면 물물교환 · %d일 뒤 떠남",
		"ui.tile.trader.camp": "생존자 캠프: 물물교환, 모닥불, 안전한 잠자리 · %d일 뒤 새 물건",
		"ui.reason.no_trader": "교환할 상대 없음",
		"ui.reason.trade_done": "교환 완료",
		"ui.reason.relic_owned": "이미 가진 유물입니다",
		"ui.reason.trade_short": "물건이 모자랍니다",
		"ui.action.burn_nest": "둥지 태우기",
		"ui.action.burn_nest_done": "둥지 제거 (AP-%d)",
		"ui.reason.missing_torch": "횃불 필요",
		"ui.reason.no_nest": "둥지 없음",
		"ui.action.deep_search": "심층 수색",
		"ui.action.scout": "정찰",
		"ui.action.scout_done": "%s 방향 약 %d칸에서 %s 발견",
		"ui.action.scout_forest_done": "숲 정찰 완료: 이 칸에서 시야 2칸 확보 (AP-%d)",
		"ui.action.deep_search_done": "카드 %d장 발견 (AP-%d)",
		"ui.action.radio": "통신탑 가동",
		"ui.action.radio_done": "주변이 보입니다 (AP-%d)",
		"ui.action.research": "연구 진행",
		"ui.reason.deep_searched": "이미 뒤진 곳",
		"ui.reason.not_deep_searchable": "뒤질 곳 없음",
		"ui.reason.radio_used": "이미 가동함",
		"ui.reason.no_radio_tower": "통신탑 아님",
		"ui.reason.no_lab": "연구소 아님",
		"ui.reason.nothing_to_reload": "재장전할 총 없음",
		"ui.item.ammo": "잔탄 %d/%d",
		"ui.item.no_ammo": "탄약 없음",
		"ui.combat.gun_used": "%s 탄약 -%d (잔탄 %d/%d)",
		"ui.combat.gun_empty": "%s 탄약 -%d · 탄약 없음 (%d/%d)",
		"ui.combat.log_splash": "산탄 → %s: 피해 %d",
		"ui.backpack.execute.reload": "총 재장전",
		"ui.first_guide.title": "첫 안내 · %s",
		"ui.first_guide.close": "이 안내 닫기",
		"ui.first_guide.move": "이동",
		"ui.first_guide.move.desc": "주황 테두리 안의 칸을 누르면 갈 길이 보이고, 같은 칸을 한 번 더 누르면 그곳으로 갑니다. 이동하면 행동력(AP)이 줄어듭니다.",
		"ui.first_guide.move.desc.pc": "주황 테두리 안의 칸을 클릭하면 갈 길이 보이고, 같은 칸을 한 번 더 클릭하면 그곳으로 갑니다. 이동하면 행동력(AP)이 줄어듭니다.",
		"ui.first_guide.forage": "채집",
		"ui.first_guide.forage.desc": "아래의 '채집'을 누르면 지금 있는 칸에서 물건을 찾습니다. 행동력이 들고, 폐허와 도시에서는 흔적도 남습니다. 같은 칸을 다시 뒤지면 점점 덜 나옵니다. 느낌표를 누르면 설명이 나옵니다.",
		"ui.first_guide.forage.desc.pc": "아래의 '채집'을 클릭하면 지금 있는 칸에서 물건을 찾습니다. 행동력이 들고, 폐허와 도시에서는 흔적도 남습니다. 같은 칸을 다시 뒤지면 점점 덜 나옵니다. 느낌표를 클릭하면 설명이 나옵니다. 단축키: 행동 1~9, 가방 I",
		"ui.first_guide.items": "물건 바로 쓰기",
		"ui.first_guide.items.desc": "위쪽의 체력이나 갈증 같은 수치를 누르면, 그 수치를 회복하는 가방 속 물건이 나옵니다. 물건을 누르면 가방을 열지 않고 바로 씁니다.",
		"ui.first_guide.items.desc.pc": "위쪽의 체력이나 갈증 같은 수치를 클릭하면, 그 수치를 회복하는 가방 속 물건이 나옵니다. 물건을 클릭하면 가방을 열지 않고 바로 씁니다.",
		"ui.first_guide.traces": "흔적과 소음",
		"ui.first_guide.traces.desc": "뒤진 자리에는 흔적이 쌓이고, 많아지면 적이 따라옵니다. 총처럼 큰 소리는 쌓이지 않지만 바로 그 칸으로 적을 부릅니다. 왼쪽 위의 흔적을 눌러 보세요.",
		"ui.first_guide.traces.desc.pc": "뒤진 자리에는 흔적이 쌓이고, 많아지면 적이 따라옵니다. 총처럼 큰 소리는 쌓이지 않지만 바로 그 칸으로 적을 부릅니다. 왼쪽 위의 흔적을 클릭해 보세요.",
		"ui.first_guide.enemy": "적과 전투",
		"ui.first_guide.enemy.desc": "안개 칸의 붉은 파동((()은 시야 밖에서 다가오는 적의 소음입니다. 빨간 화살표는 적의 다음 이동 칸이나 좀비 떼 방향이고, 노란 화살표는 정찰로 찾은 시설 방향입니다. 적이 있는 칸으로 들어가면 전투가 시작됩니다.",
		"ui.first_guide.fight": "전투",
		"ui.first_guide.fight.desc": "'공격'을 누르면 주사위를 굴리고, 맞힐 확률은 버튼에 나옵니다. 적 아래 글자는 적이 이번에 할 행동입니다. 위험하면 '도주'를 고르세요.",
		"ui.first_guide.fight.desc.pc": "'공격'을 클릭하면 주사위를 굴리고, 맞힐 확률은 버튼에 나옵니다. 적 아래 글자는 적이 이번에 할 행동입니다. 위험하면 '도주'를 고르세요.",
		"ui.discovery.title": "새로운 장소를 찾았습니다",
		"ui.discovery.goto": "발견 위치로 이동",
		"ui.tile.deep_ready": "심층 수색: 가능 (%dAP · 소음 %d단계)",
		"ui.tile.deep_done": "심층 수색: 마침",
		"ui.tile.research": "백신 재료: %s",
		"ui.tile.trace.footprints": "징후: 발자국. 근처에 적이 있습니다",
		"ui.tile.trace.skull": "징후: 해골 표지. 약탈꾼 마을이 있습니다",
		"ui.tile.trace.contamination": "징후: 오염. 완전 오염 지대입니다",
		"ui.guide.category": "분류",
		"ui.guide.risk": "위험",
		"ui.guide.special_forage": "%d회 · AP %d · 흔적 %d",
		"ui.guide.deep_search_cost": "AP %d · 소음 %d단계",
		"ui.tile.nest": "좀비 둥지: %d일 뒤 좀비가 나옴 · 이 칸에서 횃불 1개, %dAP로 태움",
		"ui.sleep.goal.nest": "%s %d칸의 좀비 둥지를 횃불로 태우기",
		"ui.tile.enemy_hurt": "다친 %s: 체력 %d/%d",
		"ui.tile.enemy_stuck": "늪에 빠진 좀비: %d턴 뒤 가라앉음",
		"ui.dock.menu": "메뉴",
		"ui.dock.bag": "가방",
		"ui.tile_info.title": "선택한 타일",
		"ui.log.close": "접기 ▲",
		"ui.log.expand": "펼치기 ▼",
		"ui.end.retry": "다시 시작",
		"ui.end.new_run": "새 회차 시작",
		"ui.end.survival_clear": "생존 성공!",
		"ui.combat.log": "전투 기록",
		"ui.combat.roll_need": "평균 피해 %d",
		"ui.combat.taken": "받은 피해 %d",
		"ui.combat.log_turn": "%d턴",
		"ui.combat.log_empty": "아직 주고받은 공격이 없습니다.",
		"ui.combat.log_item": "%s 사용",
		"ui.combat.log_flee_ok": "나: 도주 성공 (%d 대 %d)",
		"ui.combat.log_flee_fail": "나: 도주 실패 (%d 대 %d)",
		"ui.combat.log_guard": "%s: 방어 태세",
		"ui.combat.log_my_miss": "나 → %s: 빗나감 (%d 대 %d)",
		"ui.combat.log_foe_miss": "%s → 나: 빗나감 (%d 대 %d)",
		"ui.combat.log_foe_hit": "%s → 나: 피해 %d (%d 대 %d)",
		"ui.combat.log_my_kill": "나 → %s: 피해 %d, 처치 (%d 대 %d)",
		"ui.combat.log_my_hit": "나 → %s: 피해 %d (%d 대 %d)",
		"ui.combat.ambush": "적의 기습! 싸워야 턴이 끝납니다.",
		"ui.combat.intel": "적 정보",
		"ui.combat.attack_dmg": "예상 피해 %d-%d",
		"ui.combat.attack_hit": "명중률 %d%%",
		"ui.combat.no_item": "쓸 수 있는 아이템 없음",
		"ui.combat.dealt": "준 피해 %d",
		"ui.combat.versus": "대",
		"ui.combat.me": "나",
		"ui.combat.rerolled": "다시 굴림",
		"ui.combat.focus": "집중 +%d\nAP %d",
		"ui.combat.focus_on": "집중 중\n다음 굴림 +%d",
		"ui.combat.reroll_idle": "다시 굴리기\nAP %d",
		"ui.combat.reroll": "다시 굴리기\nAP %d · %d%%",
		"ui.combat.log_focus": "집중: 다음 굴림 +%d",
		"ui.combat.log_reroll": "행동력을 써서 다시 굴림",
		"ui.combat.defend": "방어 (버티기)",
		"ui.combat.defend_sub": "피해 -50% · 반격 +1/+2",
		"ui.combat.defend_result": "방어 태세 · 피해 -50% · 다음 공격 반격",
		"ui.combat.log_defend": "나: 방어 태세 (피해 -50%, 다음 공격 명중+1·피해+2)",
		"ui.combat.mod_counter": "반격",
		"ui.combat.interrupted": "예고 저지됨",
		"ui.combat.interrupted_badge": "예고 저지!",
		"ui.combat.log_interrupt": "%s의 %s 예고를 저지했습니다!",
		"ui.combat.damage_detail": "주사위 %d · 공격력 %s · 방어 %s",
		"ui.combat.mod_none": "보정 없음",
		"ui.combat.mod_base": "기본",
		"ui.combat.mod_strength": "근력",
		"ui.combat.mod_agility": "민첩",
		"ui.combat.mod_attack": "공격력",
		"ui.combat.mod_high_ground": "언덕",
		"ui.combat.mod_first_shot": "첫 사격",
		"ui.combat.mod_focus": "집중",
		"ui.combat.mod_heavy_weapon": "무거운 무기",
		"ui.combat.mod_guard": "방어 태세",
		"ui.combat.mod_pack": "무리",
		"ui.combat.mod_surround": "포위",
		"ui.combat.mod_heavy_strike": "강타",
		"ui.combat.mod_bite": "물어뜯기",
		"ui.combat.mod_foe_speed": "상대 속도",
		"ui.combat.mod_retreat": "달아나는 중",
		"ui.combat.mod_relic": "유물",
		"ui.combat.mod_disguise": "썩은 냄새",
		"ui.combat.guide": "전투 방법",
		"ui.combat.guide_hit_title": "명중",
		"ui.combat.guide_hit": "내 주사위와 보정의 합이 상대의 합보다 같거나 크면 맞습니다. 적이 나를 때릴 때도 같습니다.",
		"ui.combat.guide_damage_title": "피해",
		"ui.combat.guide_damage": "주사위를 한 번 더 굴려 공격력을 더하고 상대의 방어를 뺍니다. 맞으면 최소 1은 들어갑니다.",
		"ui.combat.guide_order_title": "순서",
		"ui.combat.guide_order": "내 민첩이 고른 적보다 낮으면 적들이 먼저 공격합니다. 살아 있는 적은 매 턴 모두 움직입니다.",
		"ui.combat.guide_intent_title": "적의 예고",
		"ui.combat.guide_intent": "강타: 명중 -1, 피해 +2. 물어뜯기: 명중 +1, 피해 +1. 방어 태세: 공격하지 않고 회피 +1, 방어 +2.",
		"ui.combat.guide_surround": "포위: 살아 있는 적이 둘 이상이면 한 체 늘 때마다 모든 적의 공격 +1 (최대 +%d).",
		"ui.combat.guide_relentless": "좀비와 거구는 방어 태세를 잡지 않습니다.",
		"ui.combat.guide_ap_title": "행동력(AP) 쓰기",
		"ui.combat.guide_focus": "집중: AP %d로 다음 굴림 한 번에 +%d. 공격이면 피해도 오릅니다.",
		"ui.combat.guide_reroll": "다시 굴리기: 빗나간 공격이나 실패한 도주를 AP %d로 한 번 더 굴립니다. 적은 다시 움직이지 않습니다.",
		"ui.combat.guide_flee_title": "도주와 시작 비용",
		"ui.combat.guide_flee": "도주는 민첩으로 겨루고, 실패하면 적들이 공격합니다. 전투를 걸면 AP 1을 쓰고, 없으면 체력이 %d 줄어듭니다. 적이 걸어온 전투는 비용이 없습니다.",
		"ui.combat.more_foes": "외 %d체의 공격: 피해 %d",
		"ui.combat.row_defense": "방어",
		"ui.combat.row_guard": "방어 태세",
		"ui.combat.row_hurt": "피해 %d",
		"ui.combat.row_dodged": "피함",
		"ui.combat.quick_title": "바로 쓸 소비품 고르기 (AP 0)",
		"ui.combat.attack": "공격 (주사위)",
		"ui.combat.flee": "도주 (주사위)",
		"ui.combat.use_item": "아이템 사용 (%d)",
		"ui.combat.item_sub": "AP 0 · 바로 사용",
		"ui.combat.close": "↩  전투 종료 확인",
		"ui.combat.target": "대상",
		"ui.combat.click_target": "눌러서 지정",
		"ui.combat.click_target.pc": "클릭해서 지정",
		"ui.combat.defeated": "처치됨",
		"ui.combat.in_use": "사용 중",
		"ui.combat.flee_bonus": "도주 +%d%%",
		"ui.combat.hp_bonus": "체력 +%d",
		"ui.combat.held_weapon": "소지 무기",
		"ui.combat.unarmed": "맨손",
		"ui.combat.turn": "%d턴",
		"ui.combat.victory": "승리!",
		"ui.combat.defeat": "패배",
		"ui.combat.title": "전투: %s · %s",
		"ui.combat.survivor": "생존자",
		"ui.combat.modifier": "지금 공격 보정",
		"ui.combat.flee_sub": "성공률 %d%% (옆 칸으로 후퇴)",
		"ui.combat.entry_hp": "전투 돌입 (AP 부족 HP -%d)",
		"ui.combat.entry_ap": "전투 돌입 (AP -%d)",
		"ui.combat.pick_action": "공격, 아이템 사용, 도주 중에서 고르세요. (AP 0)",
		"ui.combat.over": "전투 종료",
		"ui.combat.your_turn": "내 차례",
		"ui.combat.turn_order": "턴 순서: %s",
		"ui.combat.intent_heavy_strike": "강타 예고 (피해+2)",
		"ui.combat.intent_bite": "물어뜯기 예고 (명중+1)",
		"ui.combat.intent_guard": "방어 태세 예고",
		"ui.combat.intent_strike": "공격 예고",
		"ui.loot.sub": "수색 완료 · 가방에 담을 물품을 고르세요",
		"ui.loot.found": "발견한 물품",
		"ui.loot.capacity": "가방",
		"ui.loot.skip": "건너뛰기",
		"ui.loot.take_all": "🎒  모두 가방에 담기",
		"ui.loot.cards": "%d / %d칸",
		"ui.loot.selected": "선택됨",
		"ui.loot.title": "전리품 · %s",
		"ui.loot.selected_name": "선택: %s",
		"ui.loot.after": "가방: %d → %d / %d칸",
		"ui.loot.over": "[!] 한도 초과 (%d → %d / %d칸) · 모두 담기지만 줄일 때까지 이동 불가",
		"ui.maintenance.title": "전투 후 정비 (택 1 · AP 0)",
		"ui.maintenance.sub": "가방 칸을 쓰지 않고 바로 적용됩니다",
		"ui.maintenance.choose": "선택",
		"ui.maintenance.tap": "정비를 하나 고르세요",
		"ui.maintenance.cover_tracks": "흔적 지우기",
		"ui.maintenance.first_aid": "현장 응급처치",
		"ui.maintenance.salvage": "장비 수습·해체",
		"ui.maintenance.cover_tracks.desc": "흔적 -%d · 추적 따돌림 · 밤 기습 -%d%%",
		"ui.maintenance.first_aid.desc": "체력 +%d",
		"ui.maintenance.salvage.repair": "%s 내구도 +%d (%d/%d)",
		"ui.maintenance.salvage.material": "%s +1",
		"ui.maintenance.magnet": "장비 내구도 +%d",
		"ui.maintenance.bag_full": "가방이 가득 차 재료를 담지 못했습니다",
		"ui.intel.title": "생존 도감",
		"ui.intel.met": "변이체와 괴물 (%d종 조우)",
		"ui.intel.stat_move": "이동",
		"ui.intel.stat_atk": "공격",
		"ui.intel.stat_def": "방어 · 민첩",
		"ui.intel.stat_flee": "도주 보정",
		"ui.intel.stat_record": "조우 기록 · 정신력",
		"ui.intel.move": "한 턴에 %d칸",
		"ui.intel.close": "↩  돌아가기",
		"ui.save.title": "저장 · 불러오기",
		"ui.save.load": "불러오기",
		"ui.save.delete": "삭제",
		"ui.save.random": "무작위",
		"ui.save.seed": "월드 시드",
		"ui.save.auto_title": "자동 저장 · %d일차 · %s",
		"ui.save.auto_empty": "자동 저장 · 비어 있음",
		"ui.save.slot_title": "슬롯 %d · %d일차 · %s",
		"ui.save.slot_empty": "슬롯 %d · 비어 있음",
		"ui.save.at_shelter": "거점 쉼터",
		"ui.save.outdoors": "야외",
		"ui.save.overwrite": "덮어쓰기",
		"ui.save.new": "새로 저장",
		"ui.save.none": "저장된 기록이 없습니다.",
		"ui.save.just_now": "방금 전",
		"ui.save.meta": "체력 %d/%d · 식량 %d · 수분 %d · 정신력 %d · 카드 %d장\n저장 시각 %s · 시드 %s",
		"ui.save.relics": "유물: %s",
		"ui.common.none": "없음",
		"ui.title.new": "새 게임",
		"ui.title.new_sub": "1일차부터 시작",
		"ui.title.continue": "이어하기",
		"ui.title.continue_sub": "자동 저장 불러오기",
		"ui.title.records": "생존 기록",
		"ui.title.records_sub": "지난 회차와 엔딩",
		"ui.title.settings": "설정",
		"ui.title.settings_sub": "소리 · 언어 · 게임 규칙",
		"ui.title.quit": "종료",
		"ui.title.quit_sub": "게임 끝내기",
		"ui.title.tagline": "테이블 위의 생존 기록",
		"ui.title.latest": "최근 기록",
		"ui.title.records_title": "🏅 생존 기록",
		"ui.title.settings_title": "⚙ 게임 설정",
		"ui.title.no_save": "저장된 게임이 없습니다\n새 게임으로 시작하세요",
		"ui.title.save_summary": "자동 저장됨\n%d일차 · 체력 %d · 카드 %d장",
		"ui.title.in_progress": "[b]진행 중인 게임[/b]\n%s · %d일차 · 체력 %d · 가방 %d장 (%s)",
		"ui.title.won": "생존 승리",
		"ui.title.died": "사망",
		"ui.title.stopped": "중단",
		"ui.title.last_run": "[b]지난 회차[/b]\n[lb]%s] %d일차 · %s",
		"ui.title.no_history": "아직 생존 기록이 없습니다.\n새 게임을 눌러 시작하세요.",
		"ui.title.no_history.pc": "아직 생존 기록이 없습니다.\n새 게임을 클릭해 시작하세요.",
		"ui.title.continue_none": "자동 저장 없음",
		"ui.title.continue_day": "%d일차 · 자동 저장",
		"ui.title.best": "[b]최고 생존[/b]\n%d일",
		"ui.title.relics": "[b]주요 유물[/b]\n%s",
		"ui.dice.roll": "주사위 %d",
		"ui.dice.vs_target": "%d / 목표 %d",
		"ui.dice.agility": "민첩 보정",
		"ui.dice.attack": "공격 보정",
		"ui.dice.enemy": "적 보정",
		"ui.dice.second_chance": "아이템 재도전",
		"ui.dice.escaped": "도주 성공",
		"ui.dice.caught": "도주 실패",
		"ui.dice.hit": "명중! 피해 %d",
		"ui.dice.mine": "나 %d",
		"ui.dice.theirs": "적 %d",
		"ui.dice.versus": "%d 대 %d",
		"ui.sleep.title": "%d일차 아침",
		"ui.sleep.stats": "상태 변화",
		"ui.sleep.night": "야간 이벤트",
		"ui.sleep.ap": "행동력",
		"ui.sleep.ap_full": "회복",
		"ui.sleep.zone.safe": "안전 구역에서 휴식",
		"ui.sleep.zone.normal": "보통 구역에서 휴식",
		"ui.sleep.zone.danger": "위험 구역에서 휴식",
		"ui.sleep.night_won": "야간 상태: 적의 기습 (%s)\n싸워서 물리쳤습니다.",
		"ui.sleep.night_fled": "야간 상태: 적의 기습 (%s)\n싸움을 피해 달아났습니다.",
		"ui.sleep.night_safe": "야간 상태: 평온한 밤\n침입 없이 푹 쉬었습니다.",
		"ui.sleep.night_uneasy": "야간 상태: 불안정한 밤\n주위를 살피느라 깊이 쉬지 못했습니다.",
		"ui.sleep.autosaved": "✓ 자동 저장 완료",
		"ui.sleep.checkpoint": "수면 위치 기록됨",
		"ui.sleep.goal": "오늘의 목표: %s",
		"ui.sleep.start_day": "다음 날 시작",
		"ui.sleep.goal.explore": "주변 헥스를 탐색하며 식량과 식수를 확보하세요.",
		"ui.sleep.goal.heal": "체력이 낮습니다. 안전한 지형에서 의약품으로 치료하세요.",
		"ui.sleep.goal.water": "강가나 폐가에서 깨끗한 식수를 최우선으로 확보하세요.",
		"ui.sleep.goal.food": "숲과 폐가에서 채집·수색해 비상 식량을 보충하세요.",
		"ui.sleep.goal.shelter": "야간 위험을 줄이기 위해 폐가·야영지 등 안전한 거점을 확보하세요.",
		"ui.sleep.goal.gear": "위협도가 높아지고 있습니다. 무기와 회복 카드를 정비한 뒤 탐색하세요.",
		"ui.sleep.goal.poi": "아직 가지 않은 시설을 수색해 유용한 도구와 유물을 확보하세요.",
		"ui.sleep.alert.temp": "기온",
		"ui.sleep.alert.enemy": "적",
		"ui.sleep.alert.temp0": "추위 걱정은 없습니다.",
		"ui.sleep.alert.temp1": "기온이 %.1f℃ 떨어졌습니다.",
		"ui.sleep.alert.temp2": "몹시 춥습니다. 몸을 녹일 방법을 찾으세요.",
		"ui.sleep.alert.enemy0": "새로 나타난 적이 없습니다.",
		"ui.sleep.alert.enemy_moved": "적 %d체가 자리를 옮겼습니다.",
		"ui.sleep.alert.enemy1": "주변에 적 %d체가 새로 나타났습니다.",
		"ui.sleep.alert.enemy2": "적이 야영지까지 들어왔습니다.",
		"ui.sleep.alert.traces0": "남은 흔적이 적습니다.",
		"ui.sleep.alert.traces1": "흔적이 쌓이고 있습니다.",
		"ui.sleep.alert.traces2": "적이 흔적을 따라올 수 있습니다.",
		"ui.relic.header": "보유 유물과 상시 보너스",
		"ui.relic.empty": "보유 중인 유물이 아직 없습니다.\n탐사·전투 보상에서 희귀 유물을 얻으면 보너스가 계속 적용됩니다.",
		"ui.backpack.window_title": "캐릭터 · 가방",
		"ui.backpack.close": "지도로 돌아가기",
		"ui.backpack.tab.relic": "유물함 (%d)",
		"ui.backpack.recipe": "레시피:",
		"ui.backpack.can_move": "이동 가능",
		"ui.backpack.over_limit": "한도 초과 +%d칸 · 이동 차단",
		"ui.backpack.pick_title": "아이템 선택",
		"ui.backpack.pick_hint": "왼쪽 카드를 눌러 고르세요",
		"ui.backpack.pick_hint.pc": "왼쪽 카드를 클릭해 고르세요",
		"ui.backpack.equip": "장착",
		"ui.backpack.discard": "버리기",
		"ui.backpack.empty": "비우기",
		"ui.backpack.ap_combat": "[전투 중 공유 인벤토리] 아이템·장비·공격·도주 AP 0 (주사위 판정)",
		"ui.backpack.ap_event": "[이벤트 대기] 인벤토리 확인 가능 · 이벤트 선택 후 사용 가능",
		"ui.backpack.ap_guide": "전투: 돌입 AP 1 · 행동 AP 0\n캠프: 조합·분해 AP 0",
		"ui.backpack.capacity": "가방 %d / %d칸",
		"ui.backpack.no_effects": "✔ 상태 이상 없음",
		"ui.derived.attack_short": "공격력",
		"ui.derived.attack": "공격력",
		"ui.derived.defense_short": "방어",
		"ui.derived.defense": "방어",
		"ui.derived.luck_short": "탐색 운",
		"ui.derived.luck": "탐색 운",
		"ui.derived.flee_short": "도주 확률",
		"ui.derived.flee": "도주 확률",
		"ui.slot.weapon": "무기",
		"ui.slot.armor": "방어구",
		"ui.slot.accessory": "도구",
		"ui.slot.empty": "비어 있음",
		"ui.slot.unequip": "두 번 눌러 해제",
		"ui.slot.unequip.pc": "두 번 클릭해 해제",
		"ui.slot.unequip_action": "장비 해제",
		"ui.gear.attack": "공격력 +%d",
		"ui.gear.hit": "명중 +%d",
		"ui.gear.splash": "맞히면 다른 적에게 피해 %d%%",
		"ui.gear.first_shot": "첫 공격 +%d",
		"ui.gear.defense": "방어 +%d",
		"ui.gear.vision": "시야 +%d칸",
		"ui.gear.flee": "도주 확률 +%d%%",
		"ui.gear.warmth": "체감 온도 +%d℃",
		"ui.popover.warmth": "방한 +%d℃",
		"ui.popover.warmth_detail": "옷·장비 +%d℃ · 유물 +%d℃",
		"ui.gear.stat": "%s %+d",
		"ui.backpack.info.stack": "한 칸에 최대 %d",
		"ui.backpack.execute.purify": "오염된 물 정수",
		"ui.backpack.need_polluted_water": "오염된 물이 있어야 정수할 수 있습니다",
		"ui.backpack.relic_hint": "유물은 가지고만 있어도 효과가 계속 적용됩니다.",
		"ui.relic.gained": "%s 유물 획득!",
		"ui.relic.draft_title": "유물 선택",
		"ui.relic.draft_desc": "보유하지 않은 유물 중 하나를 선택하세요. (넘기기 가능)",
		"ui.relic.draft_skip": "넘기기",
		"ui.relic.draft_skipped": "유물 선택을 넘겼습니다.",
		"ui.relic.tier.common": "일반",
		"ui.relic.tier.rare": "희귀",
		"ui.relic.tier.legendary": "전설",
		"ui.move.bag_over": "가방 초과 +%d칸 · 줄여야 이동할 수 있습니다",
		"ui.stat.willpower_short": "의지",
		"ui.category.all": "전체",
		"ui.category.general": "일반",
		"ui.category.food": "음식",
		"ui.category.medicine": "의약품",
		"ui.category.tool": "도구",
		"ui.category.equipment": "장비",
		"ui.menu.title": "메뉴 · 설정",
		"ui.menu.save": "저장",
		"ui.menu.load": "로드",
		"ui.menu.export_save": "파일 백업",
		"ui.menu.import_save": "파일 복원",
		"ui.menu.local_storage_note": "저장 데이터는 서버로 전송되지 않고 현재 기기(브라우저)에만 보관됩니다.",
		"ui.menu.export_done": "세이브 파일(.json) 백업 완료",
		"ui.menu.import_done": "세이브 파일 복원 완료",
		"ui.menu.import_fail": "올바른 세이브 파일(.json)이 아닙니다.",
		"ui.menu.slots": "세이브 슬롯 관리",
		"ui.menu.section_save": "저장과 진행",
		"ui.menu.section_audio": "소리와 연출",
		"ui.menu.section_system": "화면과 시스템",
		"ui.menu.section_records": "도감과 기록",
		"ui.menu.progress": "지금 %d일째",
		"ui.menu.reset": "기본값으로",
		"ui.menu.resume": "계속하기",
		"ui.menu.log_panel": "활동 로그 패널",
		"ui.menu.tile_panel": "타일 상세창",
		"ui.menu.intel": "도감",
		"ui.menu.play_guide": "플레이 안내",
		"ui.play_guide.title": "플레이 안내 · 지도 표식",
		"ui.play_guide.subtitle": "지도에 나타나는 소음 파동, 화살표, 캐릭터 외형 변화를 한눈에 확인하세요.",
		"ui.play_guide.sound_title": "붉은 소음 파동  (((",
		"ui.play_guide.sound_desc": "시야 밖 안개 칸에 붉은 파동이 울리면 그 칸이나 바로 옆에서 다가오는 적이 있다는 신호입니다. 소리가 들리는 쪽으로 갈 때는 전투에 대비하세요.",
		"ui.play_guide.red_arrow_title": "빨간색 화살표",
		"ui.play_guide.red_arrow_desc": "적 옆의 빨간 점선 화살표는 적이 다음 턴에 이동할 칸입니다. 지도 외곽의 큰 빨간 화살표는 며칠 뒤 좀비 떼가 밀려올 방향을 미리 예고합니다.",
		"ui.play_guide.yellow_arrow_title": "노란색 화살표 · 황금 ?",
		"ui.play_guide.yellow_arrow_desc": "언덕이나 전망대에서 정찰하면 미발견 주요 시설의 방향이 노란색(황동) 화살표로 표시됩니다. 퀘스트와 엔딩 단서로 알아낸 위치는 황금 ? 표식으로 유지됩니다.",
		"ui.play_guide.status_title": "생존 상태 · 캐릭터 외형",
		"ui.play_guide.status_desc": "저체온증(35.0℃ 이하), 오염·감염(30 이상), 배고픔·갈증(25 이하) 상태가 되면 지도와 전투 화면의 캐릭터 외형이 즉시 변해 위험을 알립니다.",
		"ui.menu.to_main": "메인 화면으로",
		"ui.mode.rule_endless": "규칙: 무한 엔딩",
		"ui.mode.rule_days": "규칙: %d일",
		"ui.common.cancel": "취소",
		"ui.turn_end.title": "오늘은 여기까지?",
		"ui.turn_end.warning": "행동력(AP) %d이 남았습니다.\n남긴 만큼 푹 쉬어 체력을 더 회복합니다.",
		"ui.turn_end.cold_title": "오늘 밤은 추위가 위험합니다",
		"ui.turn_end.cold_temp": "예상 체온 %.1f → %.1f℃",
		"ui.forage.picked_clean": "이 타일엔 남은 물건이 없습니다.",
		"ui.forage.running_low": "이 타일엔 남은 물건이 적습니다.",
		"ui.ending.dist": "%s %d칸",
		"ui.ending.panel": "엔딩 단서",
		"ui.ending.evac": "대피",
		"ui.ending.here": "현재 위치",
		"ui.story.title": "이어지는 이야기",
		"ui.ending.clear": "엔딩: %s",
		"ui.ending.records": "본 엔딩 %d/%d%s",
		"ui.record.line": "#%d [%s] %d일차 · %s",
		"ui.summary.days": "생존 일수: %d / %d일",
		"ui.threat.day_enemy": "%d일차 · 적 %s",
		"ui.save.existing": "기존 저장: %s · %d일차 · 체력 %d · 배낭 %d장",
		"ui.save.load_target": "대상 기록: %d일차 · 카드 %d장 · %s%s",
		"ui.ending.survival.title": "목표 기간 생존",
		"ui.ending.rescue.title": "군인 구출",
		"ui.ending.survivors.title": "생존자 팀 합류",
		"ui.ending.settlement.title": "생존자 그룹 결성",
		"ui.ending.settlement.body": "네 사람이 한 지붕 아래 불을 피웁니다. 떠돌던 날은 끝났고, 이곳이 새로운 마을의 첫 집입니다.",
		"ui.ending.settlement.gather": "함께 다닐 사람 %d/%d · %d일부터 식량 %d개로 시작",
		"ui.ending.settlement.hold": "세 사람과 %d일 더 버티면 됩니다",
		"ui.companion.title": "함께 다니는 동료",
		"ui.companion.dog": "개",
		"ui.companion.stranger": "길잡이",
		"ui.companion.family": "수레꾼",
		"ui.companion.sender": "편지 주인",
		"ui.companion.pilot": "조종사",
		"ui.companion.scout": "정찰꾼",
		"ui.companion.cook": "요리사",
		"ui.companion.line_fed": "%s: %d일 뒤 식량 1개",
		"ui.companion.line_tonight": "%s: 오늘 밤 식량 1개",
		"ui.companion.line_hungry": "%s: %d일째 굶음. %d일째에 떠남",
		"ui.companion.risk": "사람 %d명: 실수로 소리 낼 확률 +%d%%, 도주하면 %d%% 확률로 한 명을 잃음",
		"ui.companion.ate": "%s: %s 1개를 먹음",
		"ui.companion.hungry": "%s: 굶음 %d/%d일",
		"ui.companion.left": "%s: 굶주려 떠남",
		"ui.companion.broken": "사람이 모자라 함께 버티던 날이 끝났습니다",
		"ui.companion.held": "함께 버티기: %d일 남음",
		"ui.companion.lost": "%s: 도망치다 흩어짐",
		"ui.combat.log_assist": "%s → %s: 피해 %d",
		"ui.combat.log_assist_kill": "%s → %s: 피해 %d, 처치",
		"ui.combat.assist_total": "동료 도움: 피해 %d",
		"ui.noise.cause.companions": "동료들의 말소리",
		"ui.ending.vaccine.title": "백신 개발",
		"ui.ending.hulk.title": "헐크화",
		"ui.ending.survival.body": "얼어붙었던 땅에 따뜻한 바람이 돌아왔습니다. 몰려들던 좀비들도 하나둘 멈춰 섰습니다. 세계는 안정을 되찾았고, 당신은 끝까지 살아남았습니다.",
		"ui.ending.rescue.body": "붉은 빛을 본 헬기가 내려앉습니다. 군인이 손을 내밀고, 숲이 발아래로 멀어집니다.",
		"ui.ending.survivors.body": "모닥불 곁에 당신의 자리가 생겼습니다. 이제 혼자가 아닙니다.",
		"ui.ending.vaccine.body": "시험관 안의 용액이 맑아집니다. 이 한 병이 세상을 되돌릴 첫걸음입니다.",
		"ui.ending.hulk.body": "감염은 당신을 죽이지 못했습니다. 이제 숲의 괴물들이 당신을 피해 달아납니다.",
		"ui.ending.rescue.go": "대피 지점으로 이동: %s",
		"ui.ending.rescue.flare": "무전 단서 확보. 야외에서 조명탄을 쏘아 신호를 보내세요",
		"ui.ending.rescue.flare_count": "무전 단서 확보. 야외에서 조명탄 신호 발사 (%d/%d)",
		"ui.ending.rescue.hint_count": "비상 무전 단서 수집 (%d/%d)",
		"ui.ending.rescue.hint": "비상 무전 신호를 찾아보세요",
		"ui.ending.survivors.progress": "생존자 무리와의 신뢰도 %d/%d",
		"ui.ending.vaccine.go": "연구소: %s · %s",
		"ui.ending.vaccine.hint": "연구소를 찾으세요. 필요한 것: %s",
		"ui.ending.clues": "%s · 단서 %d/%d",
		"ui.ending.hidden_hint": "감염이 깊어지면 몸이 달라집니다. 그 변화를 거부하지 않는 길도 있을지 모릅니다.",
		"ui.day.survived": "지금까지 %d일 생존",
		"ui.day.left": "목표 %d일까지 %d일 남음",
		"ui.day.no_target": "목표 일수 없음",
		"ui.day.endless": "%d일째부터는 거점에서 밤을 보내면 엔딩을 봅니다.",
		"ui.ending.survival.progress": "%d / %d일 생존",
		"ui.log.relic_extra": "낡은 등산 배낭: %s 1장 추가",
		"ui.log.lab_clue": "연구소 위치를 알아냈습니다: %s",
		"ui.log.evac": "구조대가 응답했습니다. 대피 지점: %s",
		"ui.poi.lab": "연구소",
		"ui.reason.missing_materials": "재료 부족",
		"ui.relic.hunters_compass.name": "사냥꾼의 나침반",
		"ui.relic.hunters_compass.desc": "채집 행운 +15% · 도주율 +5%",
		"ui.relic.lucky_coin.name": "행운의 동전",
		"ui.relic.lucky_coin.desc": "채집 행운 +10%",
		"ui.relic.runner_charm.name": "주자의 부적",
		"ui.relic.runner_charm.desc": "도주율 +10%",
		"ui.relic.climber_harness.name": "등반가의 하네스",
		"ui.relic.climber_harness.desc": "근력 +1 (가방 +1칸)",
		"ui.relic.worn_dancing_shoes.name": "낡은 무용화",
		"ui.relic.worn_dancing_shoes.desc": "민첩 +1 (소음 실수·도주 보정)",
		"ui.relic.hiking_backpack.name": "낡은 등산 배낭",
		"ui.relic.hiking_backpack.desc": "채집에 성공하면 15% 확률로 1장 더",
		"ui.relic.copper_canteen.name": "구리 수통",
		"ui.relic.copper_canteen.desc": "밤사이 갈증 -3 덜 소모",
		"ui.relic.emergency_matchbox.name": "비상 성냥갑",
		"ui.relic.emergency_matchbox.desc": "모닥불 옆에서 잘 때 체감 온도 +4℃",
		"ui.relic.brass_compass.name": "황동 나침반",
		"ui.relic.brass_compass.desc": "시야 +1칸",
		"ui.relic.skeleton_keys.name": "다용도 열쇠뭉치",
		"ui.relic.skeleton_keys.desc": "손재주 +1 · 조사 +1",
		"ui.relic.dog_tag.name": "군용 인식표",
		"ui.relic.dog_tag.desc": "전투 방어 +1",
		"ui.relic.wool_scarf.name": "두꺼운 양모 목도리",
		"ui.relic.wool_scarf.desc": "체감 온도 항상 +3℃",
		"ui.relic.pocket_watch.name": "낡은 회중시계",
		"ui.relic.pocket_watch.desc": "정신력 +1 · 기호품의 정신력 회복 +4",
		"ui.relic.medic_badge.name": "구급대원 배지",
		"ui.relic.medic_badge.desc": "의술 +1 · 의약품 체력 회복 +5",
		"ui.relic.oiled_whetstone.name": "기름 먹인 숫돌",
		"ui.relic.oiled_whetstone.desc": "근접 공격이 맞아도 35% 확률로 무기가 닳지 않음",
		"ui.relic.can_silencer.name": "깡통 소음기",
		"ui.relic.can_silencer.desc": "총소리 1단계 감소",
		"ui.relic.rigged_dice.name": "납 박힌 주사위",
		"ui.relic.rigged_dice.desc": "전투마다 첫 다시 굴리기 AP 0",
		"ui.relic.boxing_gloves.name": "낡은 권투 장갑",
		"ui.relic.boxing_gloves.desc": "무기 없이 싸울 때 공격 +2",
		"ui.relic.shooting_glasses.name": "금 간 사격 안경",
		"ui.relic.shooting_glasses.desc": "전투 집중 보정 +1",
		"ui.relic.rear_mirror.name": "헬멧용 후방 거울",
		"ui.relic.rear_mirror.desc": "포위당해도 적의 공격이 오르지 않음",
		"ui.relic.magnet_dish.name": "정비공의 자석 접시",
		"ui.relic.magnet_dish.desc": "승리 후 다른 정비를 골라도 장비 내구도 +1",
		"ui.relic.water_straw.name": "휴대용 정수 빨대",
		"ui.relic.water_straw.desc": "오염된 물을 탈 없이 마심",
		"ui.relic.gas_mask.name": "낡은 방독면",
		"ui.relic.gas_mask.desc": "감염이 오르는 양 -25%",
		"ui.relic.family_photo.name": "코팅된 가족 사진",
		"ui.relic.family_photo.desc": "체력 30% 이하면 공격 +2 · 판정 +2",
		"ui.relic.tin_lunchbox.name": "양철 도시락",
		"ui.relic.tin_lunchbox.desc": "음식의 허기 회복 +5",
		"ui.relic.pine_broom.name": "솔가지 빗자루",
		"ui.relic.pine_broom.desc": "턴이 끝날 때 흔적 1 더 지움",
		"ui.relic.access_card.name": "보안 출입증",
		"ui.relic.access_card.desc": "심층 수색 판정 +2",
		"ui.relic.trekking_pole.name": "경량 등산 스틱",
		"ui.relic.trekking_pole.desc": "가방 10칸 이하면 하루 첫 이동의 AP 1 돌려받음",
		"ui.relic.dealer_ledger.name": "고물상 장부",
		"ui.relic.dealer_ledger.desc": "유물 3개마다 교환 값 -5% (최대 -30%)",
		"ui.relic.joker_card.name": "접힌 조커 카드",
		"ui.relic.joker_card.desc": "이벤트 도박 판정 +2",
		"ui.relic.tool_belt.name": "덜컹거리는 공구 벨트",
		"ui.relic.tool_belt.desc": "하루 AP +1 · 무리하기 불가 · 턴이 끝날 때 흔적이 1 덜 지워짐",
		"ui.relic.wire_gloves.name": "철사 감은 장갑",
		"ui.relic.wire_gloves.desc": "무기로 근접 공격 +2 · 무기가 두 배로 닳음",
		"ui.relic.rot_vial.name": "부패액 병",
		"ui.relic.rot_vial.desc": "좀비의 공격 -2 · 밤마다 감염 +2 (29까지)",
		"ui.relic.prayer_beads.name": "닳은 묵주",
		"ui.relic.prayer_beads.desc": "죄책감 -50%",
		"ui.relic.raider_mask.name": "약탈자의 가면",
		"ui.relic.raider_mask.desc": "죄책감 없음 · 기호품의 정신력 회복 -4",
		"ui.relic.steel_plate.name": "찌그러진 철판",
		"ui.relic.steel_plate.desc": "방어 +2 · 민첩 -1",
		"ui.terrain.city": "도시",
		"ui.terrain.lake": "호수",
		"ui.poi.windmill": "풍차",
		"ui.poi.cave": "동굴",
		"ui.log.flare": "주변 %d칸 정찰 · 새로 드러난 칸 %d · 소음 %d단계",
		"ui.log.windmill": "풍차에 올라 새로운 칸 %d곳을 찾았습니다",
		"ui.tile.climb_ready": "넘어가기: %dAP · %s",
		"ui.tile.climb_blocked": "넘어가기: 반대편에 설 곳이 없음",
		"ui.walk.enemy": "적이 나타나 멈췄습니다",
		"ui.walk.noise": "소리가 나서 멈췄습니다",
		"ui.walk.tracks": "발자국을 발견해 멈췄습니다",
		"ui.walk.ap_left": "남은 AP %d",
		"ui.tile.climb_button": "넘기 (%dAP)",
		"ui.event.check_formula": "주사위 + %s(%s)%s / 목표 %d",
		"ui.event.check_focus": "집중",
		"ui.event.focus_toggle": "집중 +%d (AP %d)",
		"ui.event.focus_toggle_on": "집중 +%d 적용 중 (AP %d)",
		"ui.event.focus_hint": "주사위 판정이 있는 선택지에만 적용 · 대성공(원눈 6) 기준 유지",
		"ui.event.check_infection": "감염",
		"ui.event.check_success": "판정 성공",
		"ui.event.check_fail": "판정 실패",
		"ui.event.check_result": "%s %d / 목표 %d (주사위 %d + %s(%s)%s)",
		"ui.event.check_chance": "성공 %d%%",
		"ui.event.sense": "조사(%s) 감지: %s 종류가 있을 것 같다",
		"ui.event.type.food": "음식",
		"ui.event.type.medicine": "의약품",
		"ui.event.type.tool": "도구",
		"ui.event.type.equipment": "장비",
		"ui.event.type.material": "재료",
		"ui.event.type.clue": "단서",
		"ui.event.gain_items": "물건 %d개",
		"ui.event.gain_relic": "드물게 유물",
		"ui.event.chance_rule": "주사위(1~6)에 보정을 모두 더해 목표 이상이면 성공합니다.",
		"ui.event.chance_fixed": "주사위를 굴리지 않고 정해진 확률로 정합니다.",
		"ui.event.chance_wins": "성공하는 눈 (6개 중 %d개)",
		"ui.event.chance_none": "없음",
		"ui.event.on_great": "대성공",
		"ui.event.great_item": "물건 1개 더",
		"ui.event.great_relic": "유물 확률 2배",
		"ui.event.great_rule": "주사위 %d으로 성공하면 %s",
		"ui.event.result_head": "%s(%d%%):",
		"ui.event.on_success": "성공",
		"ui.event.on_fail": "실패",
		"ui.event.on_approach": "적 접근",
		"ui.event.on_result": "결과",
		"ui.event.combat_soon": "곧 전투가 시작됩니다 (누르면 바로 시작)",
		"ui.event.combat_soon.pc": "곧 전투가 시작됩니다 (클릭하면 바로 시작)",
		"ui.stat.strength": "근력",
		"ui.stat.agility": "민첩",
		"ui.stat.investigation": "조사",
		"ui.stat.medicine": "의술",
		"ui.stat.finesse": "손재주",
		"ui.stat.willpower": "정신력",
		"ui.action.cross": "강 건너기",
		"ui.action.cross_done": "%s(으)로 강을 건넘 (AP-%d)",
		"ui.reason.no_river_tool": "뗏목·갈고리 필요",
		"ui.reason.no_landing": "내릴 곳 없음",
		"ui.tile.cross_ready": "도하: 가능(%dAP · %s)",
		"ui.tile.cross_no_ap": "도하: AP 부족(%dAP · %s)",
		"ui.tile.cross_need": "도하: 임시 뗏목(1AP) 또는 갈고리 밧줄(2AP) 필요",
		"ui.tile.cross_blocked": "도하: 맞은편에 내릴 곳이 없음",
		"ui.tile.cross_far": "도하: 강 바로 옆에서 가능",
		"ui.tile.cross_button": "도하 (%dAP)",
		"ui.tile.last_seen": "%s을(를) 마지막으로 본 곳. 지금은 다른 곳에 있을 수 있음",
		"ui.tile.enemy_searching": "나를 놓친 곳이나 소리 난 곳을 찾아가는 중",
		"ui.log.witness": "숨는 모습을 적 %d체가 봤습니다. 그곳까지 쫓아옵니다",
		"ui.log.raft_broke": "%s을(를) 써서 건넜습니다",
		"ui.dev.enemy_cap_min": "적 상한 시작값(1일차)",
		"ui.dev.enemy_cap_max": "적 상한 최대값",
		"ui.dev.enemy_spawn_per_turn": "하룻밤 최대 등장 수",
		"ui.dev.move_spawn_pct": "이동 중 등장 확률(%)",
		"ui.dev.wander_spawn_pct": "새 칸의 배회 적 확률(%)",
		"ui.common.close": "닫기",
		"ui.top.outdoor": "외기 %.1f℃",
		"ui.vital.body_temp.name": "체온",
		"ui.vital.body_temp.desc": "밤마다 외기 온도에 따라 오르내립니다. 따뜻한 옷·모닥불·거점·동굴이 추위를 막아 줍니다. 35℃ 이하에서는 턴마다 체력이 줄어듭니다.",
		"ui.end_turn.badge": "턴 종료",
		"ui.status.noticed": "들킴",
		"ui.status.noticed.desc": "적이 당신을 알아챘거나 쫓고 있습니다",
		"ui.status.hidden": "은신",
		"ui.status.hidden.desc": "몸을 숨길 수 있어 좀비 눈에 띄지 않습니다 (냄새를 맡는 적은 예외)",
		"ui.status.smoke": "은신",
		"ui.status.smoke.desc": "연막 속이라 이번 턴에는 적이 찾지 못합니다",
		"ui.status.camp": "안전",
		"ui.status.camp.desc": "생존자 캠프라 약탈자가 건드리지 않고, 싸울 때 유리합니다",
		"ui.status.shelter": "안전",
		"ui.status.shelter.desc": "지붕이 있는 곳이라 편히 쉬고 방어가 유리합니다",
		"ui.end_turn.key_again": "E 한 번 더: 턴 종료",
		"ui.tent.on": "텐트에서 자기\n켜짐 · %d/%d",
		"ui.tent.off": "텐트에서 자기\n꺼짐 · %d/%d",
		"ui.end_turn.float": "다음 날로",
		"ui.dev.toggle_on": "개발자 모드: 켬",
		"ui.dev.toggle_off": "개발자 모드: 끔",
		"ui.dev.panel": "관리자 화면",
		"ui.dev.title": "관리자 화면",
		"ui.dev.note": "바로 적용되고 이 기기에 저장됩니다. 지도에 놓이는 이벤트와 적은 새로 생기는 칸부터 바뀝니다.",
		"ui.dev.reset": "모두 기본값으로",
		"ui.dev.sleep_hunger": "수면 후 허기 소모",
		"ui.dev.sleep_thirst": "수면 후 갈증 소모",
		"ui.tile.enemy_tip": "누르면 적 도감을 봅니다",
		"ui.tile.enemy_tip.pc": "클릭하면 적 도감을 봅니다",
		"ui.settings.bgm": "배경음",
		"ui.settings.sfx": "효과음",
		"ui.settings.sound_on": "소리: 켬",
		"ui.settings.sound_off": "소리: 끔",
		"ui.settings.motion_full": "연출: 보통",
		"ui.settings.ui_scale": "UI 크기",
		"ui.backpack.bag_close": "닫기",
		"ui.night.title": "잠자리 판정",
		"ui.night.zone.safe": "안전 구역",
		"ui.night.zone.normal": "보통 구역",
		"ui.night.zone.danger": "위험 구역",
		"ui.night.order": "위에서부터 보고, 처음 걸린 ▶ 줄로 정합니다",
		"ui.night.enemy.near": "적: 바로 옆에 있음 → 위험",
		"ui.night.enemy.none": "적: 옆 칸에 보이는 적 없음",
		"ui.night.traces.full": "흔적: %d/%d, 가득 참 → 위험",
		"ui.night.traces.ok": "흔적: %d/%d, 가득 차면 위험",
		"ui.night.building.safe": "건물: %s → 안전",
		"ui.night.building.useless": "건물: %s, 적과 가득 찬 흔적은 막지 못함",
		"ui.night.building.none": "건물: 잠자리로 쓸 곳 없음",
		"ui.night.cold.yes": "추위: 외기 %s℃ → 위험",
		"ui.night.cold.no": "추위: 외기 %s℃, 4℃ 이하면 위험",
		"ui.night.cold.blocked": "추위: 외기 %s℃, 건물이 막아 줌",
		"ui.night.terrain.open": "타일: %s",
		"ui.night.terrain.blocked": "타일: %s, 건물이 막아 줌",
		"ui.night.result": "결과: %s",
		"ui.night.effect.safe": "정신력 +%d · 숙면 2턴 (민첩 +1, 채집 행운 +5%%)",
		"ui.night.effect.normal": "정신력 회복 없음 · 다음 날 효과 없음",
		"ui.night.effect.danger": "정신력 회복 없음 · 불안한 밤 1턴 (민첩 -1, 채집 행운 -10%%)",
		"ui.night.notes": "알아 두기",
		"ui.night.notes.desc": "· 턴을 끝내면 적이 먼저 움직여 결과가 바뀔 수 있습니다.\n· 폐가, 텐트, 동굴에서도 적은 들어옵니다. 안에서 싸우면 방어 +%d.\n· 체력 회복은 이 판정과 상관없습니다.",
		"ui.first_guide.on": "첫 플레이 안내: 켬",
		"ui.first_guide.off": "첫 플레이 안내: 끔",
		"ui.first_guide.easy_only": "첫 플레이 안내: 쉬움에서만",
		"ui.settings.motion_reduced": "연출: 줄이기",
		"ui.combat.miss": "빗나감",
		"ui.backpack.craftable": "제작 가능",
		"ui.backpack.materials": "재료 (보유/필요)",
		"ui.backpack.this_tile": "이 칸",
		"ui.backpack.short": "부족",
		"ui.backpack.no_dismantle": "분해할 수 있는 아이템이 없습니다.\n창·모닥불·횃불·방한복·올가미를 분해할 수 있습니다.",
		"ui.backpack.info.category": "분류: %s",
		"ui.backpack.info.count": "수량: %d장",
		"ui.backpack.info.durability": "내구도: %d",
		"ui.backpack.info.effect": "효과: %s",
		"ui.backpack.info.after": "사용 후: %s",
		"ui.reason.needs_medicine": "약이 필요합니다",
		"ui.infection.stage_changed": "감염 단계: %s → %s",
		"ui.infection.treated": "감염 %d → %d · 진행 억제 %d일",
		"ui.infection.latent": "잠복",
		"ui.infection.infected": "진행",
		"ui.infection.worse": "악화",
		"ui.infection.severe": "중증",
		"ui.infection.critical": "위독",
		"ui.poi.house": "폐가",
		"ui.poi.tent": "야영 텐트",
		"ui.poi.supply_post": "보급 초소",
		"ui.vital.hp.name": "체력",
		"ui.vital.hp.desc": "0이 되면 사망합니다. 자고 나면 조금 회복하며, 행동력을 남길수록 많이 회복합니다. 급할 때는 붕대·구급상자를 쓰세요.",
		"ui.vital.hunger.name": "허기",
		"ui.vital.hunger.desc": "행동과 턴 종료 때 줄어듭니다. 0이 되면 턴마다 체력이 크게 줄어듭니다.",
		"ui.vital.thirst.name": "갈증",
		"ui.vital.thirst.desc": "행동과 턴 종료 때 줄어듭니다. 0이 되면 턴마다 체력이 크게 줄어듭니다.",
		"ui.vital.stress.name": "정신력",
		"ui.vital.stress.desc": "전투와 이벤트로 줄고, 사람을 이겨도 죄책감으로 줄어듭니다. 초콜릿 같은 기호품과 안전한 잠으로 회복합니다. 0이 되어도 쓰러지지는 않지만 능력치가 크게 떨어집니다.",
		"ui.sanity.tier.clear": "맑은 정신",
		"ui.sanity.tier.calm": "안정",
		"ui.sanity.tier.normal": "보통",
		"ui.sanity.tier.uneasy": "불안",
		"ui.sanity.tier.anxious": "극심한 불안",
		"ui.sanity.tier.panic": "공황",
		"ui.sanity.table": "정신력 단계별 스탯 효과",
		"ui.sanity.none": "변화 없음",
		"ui.sanity.sleep": "잠잘 때 체력 회복 %d%%",
		"ui.sanity.changed": "%s 단계가 되었습니다 (%s)",
		"ui.vital.infection.name": "감염",
		"ui.vital.infection.desc": "30 이상이면 날마다 나빠지고 판정이 불리해집니다. 70부터는 체력이 줄어듭니다. 항생제·소독약으로 치료합니다.",
		"ui.popover.use_from_bag": "가방에서 바로 사용",
		"ui.popover.full": "지금은 더 채울 필요가 없습니다.",
		"ui.popover.campfire": "체온 +%.1f℃ · AP %d",
		"ui.top.ap.name": "행동력",
		"ui.top.ap.desc": "이동·채집·전투 돌입에 씁니다. 턴을 마치면 모두 회복됩니다.",
		"ui.top.effects": "상태 효과",
		"ui.top.effects_short": "효과",
		"ui.top.day": "%d / %d",
		"ui.top.day_endless": "%d",
		"ui.top.temp": "체온 %.1f℃ (외기 %.1f℃)",
		"ui.phase.morning": "아침",
		"ui.phase.noon": "낮",
		"ui.phase.afternoon": "오후",
		"ui.phase.dusk": "황혼",
		"ui.traces.title": "흔적",
		"ui.traces.now": "지금 %d / %d · %s",
		"ui.traces.hud": "흔적 %d/%d %s",
		"ui.traces.hud.low": "적음",
		"ui.traces.hud.caution": "주의",
		"ui.traces.hud.high": "많음",
		"ui.traces.level.low": "적음",
		"ui.traces.level.caution": "주의",
		"ui.traces.level.high": "많음",
		"ui.traces.low.desc": "남긴 흔적이 거의 없습니다.",
		"ui.traces.caution.desc": "지나온 자리에 흔적이 남아 있습니다.",
		"ui.traces.high.desc": "흔적이 많아 약탈자가 따라올 수 있습니다.",
		"ui.traces.gain": "흔적 +%d",
		"ui.traces.causes": "흔적이 남는 행동",
		"ui.traces.causes.forage": "· 지금 이 칸에서 채집: +%d",
		"ui.traces.causes.no_forage": "· 채집: 폐허 +%d, 도시 +%d (야외 채집은 남지 않음)",
		"ui.traces.causes.other": "· 특수 장소 수색 +%d · 도로로 빠르게 이동 +%d · 총 없이 사냥 +%d",
		"ui.traces.effects": "흔적이 쌓이면",
		"ui.traces.effects.limit": "쌓여서 %d에 닿으면 시야 밖에서 약탈자가 나타나 따라올 수 있습니다.",
		"ui.traces.effects.follow": "· %d부터는 %d칸 안의 약탈자가 숨어 있어도 따라옵니다.",
		"ui.traces.effects.half": "· %d부터는 이동 중 적이 더 잘 나타나고, 한도에 닿은 채로 자면 위험합니다. 좀비는 흔적을 따라오지 않습니다.",
		"ui.traces.lower": "흔적을 줄이려면",
		"ui.traces.lower.desc": "턴이 끝날 때마다 -%d입니다. 전투가 끝나면 0이 되고, 도망치면 일부만 줄어듭니다. 전투 뒤 '흔적 지우기'는 -%d입니다.",
		"ui.traces.log.followed": "흔적을 따라 %s %d칸 거리에서 약탈자가 다가옵니다",
		"ui.traces.log.not_followed": "흔적이 많이 남았지만 아직 따라오는 적은 없습니다",
		"ui.noise.title": "소음은 쌓이지 않습니다",
		"ui.noise.rule": "· 소리가 난 순간 한 번만 정합니다. 가까운 적이 그 칸으로 오고, 단계에 따라 좀비들이 나타납니다.",
		"ui.noise.levels": "· 1단계 작은 소리: %d%%\n· 2단계 큰 소리: %d%%\n· 3단계 아주 큰 소리: 반드시 나타남",
		"ui.noise.wake": "· 숲과 폐허에서는 잠든 좀비가 깨어나, 보이는 칸에서도 나타납니다.",
		"ui.noise.sizes.gun": "· 총: 권총 %d단계, 소총 %d단계, 산탄총 %d단계",
		"ui.noise.sizes.other": "· 심층 수색 %d단계 (병원·군부대·약탈꾼 마을 %d단계) · 통신탑 %d단계",
		"ui.noise.sizes.accident": "· 폐허와 도시를 뒤지거나 이동할 때(%d%%) 실수로 1~3단계 소리를 낼 수 있습니다.",
		"ui.noise.size": "소음 %d단계",
		"ui.noise.heard": "%d칸 안의 적 %d무리가 그 칸으로 옵니다",
		"ui.noise.swarm_title": "좀비들이 몰려온다!",
		"ui.noise.swarm_count": "소리를 들은 좀비 %d체가 사방에서 다가옵니다",
		"ui.noise.woken": "그중 %d체는 가까운 숲이나 폐허에서 깨어났습니다",
		"ui.noise.unheard": "들은 적이 없습니다",
		"ui.noise.log.gun": "총소리가 멀리 퍼졌습니다 (소음 %d단계)",
		"ui.noise.cause.gun": "총소리",
		"ui.noise.cause.hunt": "사냥 총소리",
		"ui.noise.cause.forage": "뒤지던 물건이 무너짐",
		"ui.noise.cause.move": "걷다가 소리를 냄",
		"ui.noise.cause.deep_search": "심층 수색",
		"ui.noise.cause.radio": "통신탑 가동",
		"ui.noise.cause.flare": "조명탄",
		"ui.noise.cause.item": "음악 소리",
		"ui.noise.cause.event": "요란한 행동",
		"ui.action.forage": "채집",
		"ui.action.short.forage": "채집",
		"ui.action.short.collect_water": "채수",
		"ui.action.short.campfire": "모닥불",
		"ui.action.short.warm_up": "불멍",
		"ui.action.short.cook_meat": "고기 굽기",
		"ui.action.short.boil_water": "물 끓이기",
		"ui.action.short.trap": "덫 설치",
		"ui.action.short.trap_pick": "덫 거두기",
		"ui.action.short.burn_nest": "둥지 소각",
		"ui.action.short.overtime": "무리하기",
		"ui.action.short.trade": "물물교환",
		"ui.action.short.deep_search": "심층 수색",
		"ui.action.short.scout": "정찰",
		"ui.action.short.radio": "통신탑",
		"ui.action.short.research": "연구",
		"ui.action.short.cross": "강 건너기",
		"ui.action.desc.forage": "지금 있는 칸에서 물건을 찾습니다. 뒤질수록 남은 물건이 줄어들고, 폐허와 도시에서는 흔적이 남습니다.",
		"ui.action.desc.collect_water": "강이나 우물 가까이에서 빈 물병에 물을 담습니다. 강물은 끓이거나 정수한 뒤 마시는 편이 안전합니다.",
		"ui.action.desc.campfire": "나뭇가지로 불을 피워 몸을 데웁니다. 불 곁에서 자면 덜 춥고, 고기를 굽거나 물을 끓일 수 있습니다.",
		"ui.action.desc.warm_up": "하루 한 번 모닥불을 바라보며 정신력과 체온을 조금 회복합니다.",
		"ui.action.desc.cook_meat": "생고기를 불에 구워 안전한 음식으로 만듭니다.",
		"ui.action.desc.boil_water": "오염된 물을 끓여 마실 수 있는 물로 만듭니다.",
		"ui.action.desc.trap": "지금 있는 칸에 덫을 놓습니다. 밟은 적이 다칩니다. 덫을 알아보는 적은 피해 갑니다.",
		"ui.action.desc.trap_pick": "놓아 둔 덫을 거두어 가방에 넣습니다.",
		"ui.action.desc.burn_nest": "횃불로 좀비 둥지를 태워 없앱니다. 더는 좀비가 나오지 않고 주변도 덜 위험해집니다.",
		"ui.action.desc.overtime": "체력을 내고 행동력 1을 더 얻습니다. 행동력이 남아 있어도 쓸 수 있습니다. 이어서 쓸수록 체력이 더 많이 듭니다.",
		"ui.action.desc.trade": "이 칸에 있는 사람과 물건을 바꿉니다.",
		"ui.action.desc.deep_search": "건물 안을 샅샅이 뒤져 물건을 많이 얻습니다. 한 곳에서 한 번만 할 수 있고 소리가 납니다.",
		"ui.action.desc.scout": "언덕·전망대에서 주요 지점 방향을 찾거나, 숲에서 정찰해 현재 타일의 시야를 2칸으로 넓힙니다.",
		"ui.action.desc.radio": "통신탑을 켜 멀리까지 지도를 밝힙니다. 한 번만 쓸 수 있고 소리가 납니다.",
		"ui.action.desc.research": "연구소에서 백신을 만듭니다. 재료가 모자라도 눌러서 무엇이 필요한지 볼 수 있습니다.",
		"ui.action.desc.research.pc": "연구소에서 백신을 만듭니다. 재료가 모자라도 클릭해서 무엇이 필요한지 볼 수 있습니다.",
		"ui.action.desc.cross": "도구를 써서 옆의 강을 건넙니다. 도구는 없어집니다. 건너편 칸을 먼저 고르면 그 칸에 내립니다.",
		"ui.action_info.title": "행동 설명",
		"ui.action_info.back": "타일 정보로",
		"ui.action_info.cost": "비용: %s",
		"ui.action_info.ready": "지금 할 수 있습니다",
		"ui.action_info.blocked": "지금은 할 수 없음: %s",
		"ui.action.wash": "씻기",
		"ui.action.collect_water": "채수",
		"ui.action.campfire": "모닥불 설치",
		"ui.action.overtime": "무리하기",
		"ui.action.overtime_cost": "체력 -%d",
		"ui.action.campfire_matches": "모닥불 설치 (성냥)",
		"ui.action.overtime_done": "행동력 +1 (체력 -%d)",
		"ui.action.warm_up": "불멍",
		"ui.action.warm_up_done": "불멍: 정신력 +%d · 체온 %.1f℃ (AP-%d)",
		"ui.action.cook_meat": "고기 굽기",
		"ui.action.boil_water": "물 끓이기",
		"ui.action.made": "%s 완성",
		"ui.backpack.execute.campfire": "모닥불 설치",
		"ui.action.ap_cost": "%d AP",
		"ui.action.gained": "%s 획득 (AP-%d)",
		"ui.action.wash_done": "감염 %d→%d (AP-%d)",
		"ui.action.campfire_done": "체온 %.1f→%.1f℃ (AP-%d)",
		"ui.reason.ok": "가능",
		"ui.reason.not_near_water": "강·우물 근처 아님",
		"ui.reason.missing_empty_bottle": "빈 물병 필요",
		"ui.reason.body_warm": "이미 따뜻함",
		"ui.reason.fire_present": "이미 불이 있음",
		"ui.reason.missing_raw_meat": "생고기 필요",
		"ui.reason.missing_polluted_water": "오염된 물 필요",
		"ui.reason.missing_campfire": "나뭇가지 2개 또는 성냥+나뭇가지",
		"ui.reason.ap_full": "행동력이 가득함",
		"ui.reason.overtime_used": "이번 턴에는 더 무리할 수 없음",
		"ui.reason.overtime_tool_belt": "공구 벨트를 차고는 무리할 수 없음",
		"ui.reason.overtime_low_hp": "체력 부족",
		"ui.reason.insufficient_ap": "AP 부족",
		"ui.reason.missing_hex_grid": "맵 미연결",
		"ui.reason.missing_foraging_system": "맵 미연결",
		"ui.reason.player_dead": "생존 종료",
		"ui.reason.already_victory": "생존 종료",
		"ui.reason.pending_map_event": "이벤트 선택 대기",
		"ui.reason.in_combat": "전투 중",
		"ui.reason.not_forageable": "채집할 것 없음",
		"ui.reason.tile_depleted": "고갈된 타일",
		"ui.reason.camp_tile": "캠프에서는 채집 불가",
		"ui.reason.not_scout_terrain": "언덕·전망대에서만 정찰 가능",
		"ui.reason.already_scouted": "이미 정찰한 위치",
		"ui.reason.no_scout_target": "반경 내 미발견 목표 없음",
		"ui.reason.sanity_full": "정신력이 이미 가득 참",
		"ui.reason.fire_rested": "불멍은 하루 한 번",
		"ui.reason.nothing_found": "아무것도 못 찾음",
		"ui.reason.not_on_tile": "현재 칸 아님",
		"ui.reason.out_of_bounds": "맵 밖",
		"ui.reason.inventory_full": "배낭 가득 참",
		"ui.reason.add_card_failed": "배낭 가득 참",
		"ui.terrain.outdoor": "야외",
		"ui.terrain.plain": "평지",
		"ui.terrain.forest": "숲",
		"ui.terrain.hill": "언덕",
		"ui.terrain.mountain": "산",
		"ui.terrain.water": "강",
		"ui.terrain.river": "강",
		"ui.terrain.marsh": "습지",
		"ui.terrain.ruins": "폐허",
		"ui.terrain.farmland": "농지",
		"ui.terrain.wasteland": "황무지",
		"ui.mode.normal": "모드: 일반",
		"ui.mode.ironman": "모드: 철인",
		"ui.mode.normal_desc": "수면 시 자동 저장 · 로드 시 수면 좌표 복귀",
		"ui.mode.ironman_desc": "행동·이벤트 완료마다 자동 저장",
		"ui.mode.switched": "저장 모드 전환: %s (%s)",
		"ui.autosave.sleep": "수면 자동 저장 완료 (%d,%d)",
		"ui.autosave.ironman": "철인 자동 저장 (%s · %d,%d)",
		"ui.load.coord_restored": "좌표 복귀 (%d,%d)",
		"ui.summary.mode": "저장 모드: %s",
		"ui.summary.encounters": "조우 기록: 생존자 %d · 좀비 %d · 약탈자 %d",
		"ui.summary.actions": "행동 기록: 공격 %d회 · 도망 %d회 · 식량 %d · 수분 %d",
		"ui.warning.event_locked": "이벤트 선택 완료 전까지 행동 잠금",
		"ui.noise_event.title": "좀비들이 몰려온다",
		"ui.noise_event.desc": "방금 난 소리에 좀비들이 사방에서 몰려옵니다. 머뭇거리면 둘러싸입니다.",
		"ui.move_noise.title": "이동 중 소음 (%d단계)",
		"ui.move_noise.1": "마른 나뭇가지를 밟아 작은 소리가 났습니다.",
		"ui.move_noise.2": "빈 깡통 더미를 걷어차 큰 소리가 났습니다.",
		"ui.move_noise.3": "쌓여 있던 철판이 무너지며 아주 큰 소리가 울려 퍼졌습니다.",
		"ui.move_noise.heard": "%d칸 안의 적 %d무리가 듣고 이 칸으로 옵니다. 서둘러 벗어나세요.",
		"ui.move_noise.quiet": "귀를 기울였지만 다가오는 기척은 없습니다.",
		"ui.move_noise.go": "주위를 살피고 다시 움직인다",
		"ui.traces_event.title": "흔적을 따라온 약탈자",
		"ui.traces_event.desc": "남긴 흔적을 따라 약탈자가 다가옵니다.",
		"ui.noise_event.safe": "불 끄고 숨기",
		"ui.noise_event.risky": "방어 태세·대기",
		"ui.backpack.title": "배낭 인벤토리",
		"ui.backpack.tab.use": "사용",
		"ui.backpack.tab.craft": "조합",
		"ui.backpack.tab.dismantle": "분해",
		"ui.backpack.execute.use": "선택 카드 사용",
		"ui.backpack.execute.craft": "확정 조합 실행",
		"ui.backpack.execute.dismantle": "확정 분해 실행",
		"ui.backpack.preview.header": "결과 미리보기 (확정)",
		"ui.backpack.preview.empty": "대상 카드 또는 레시피를 선택하세요.",
		"ui.backpack.preview.durability_inherit": "핵심 재료 내구도 상속: %d",
		"ui.backpack.preview.limit_warn": "[!] 완료 후 %d/%d칸 (이동 차단)",
	},
	"en": {
		"ui.guide.locked": "not experienced yet",
		"ui.combat.flee_robbed": "%d%% chance (you lose 1 item)",
		"ui.log.high_ground": "You hold the high ground: your first attack gets +%d",
		"ui.log.robbed": "The raiders took your %s",
		"ui.combat.durability": "Durability %d/%d",
		"ui.combat.weapon_wear": "%s durability -%d (%d/%d left)",
		"ui.combat.weapon_broken": "%s broke (durability -%d)",
		"ui.tile.enemy_hunting": "Armored stalker has seen you and will never stop chasing",
		"ui.log.ruins_ambush": "A zombie hiding in the ruins attacks",
		"ui.log.trap_smashed": "The infected brute smashed the trap",
		"ui.guide.enemies": "Enemies",
		"ui.guide.tiles": "Tiles",
		"ui.guide.all": "All",
		"ui.guide.traits": "Traits",
		"ui.guide.drops": "What you can forage here",
		"ui.guide.tile_count": "%d terrains",
		"ui.guide.move": "Movement",
		"ui.guide.blocked": "Impassable",
		"ui.guide.cover": "Cover",
		"ui.guide.yes": "Yes",
		"ui.guide.no": "No",
		"ui.guide.sight": "Sight from here",
		"ui.guide.normal": "Normal",
		"ui.guide.forage": "Foraging",
		"ui.guide.forage_cost": "AP %d · Traces %d",
		"ui.guide.no_drops": "None",
		"ui.guide.items": "Items",
		"ui.guide.item_count": "%d items",
		"ui.guide.stack": "Per bag slot",
		"ui.guide.stack_value": "up to %d",
		"ui.guide.ammo": "Ammo",
		"ui.guide.charges": "Uses",
		"ui.guide.durability": "Durability",
		"ui.guide.effect": "Effect",
		"ui.guide.recipe": "Crafted from",
		"ui.guide.needs_fire": "needs a campfire",
		"ui.guide.sources": "How to get it",
		"ui.guide.no_source": "There is currently no way to get this",
		"ui.guide.used_for": "Used to make",
		"ui.guide.unknown_place": "a place not found yet",
		"ui.guide.way.start": "You start with it",
		"ui.guide.way.forage": "Foraging",
		"ui.guide.way.site": "Sites",
		"ui.guide.way.special": "Special tiles",
		"ui.guide.way.deep": "Deep search",
		"ui.guide.way.water": "Fill an empty bottle by a river",
		"ui.guide.way.hunt": "Hunting",
		"ui.guide.way.enemy": "Loot from",
		"ui.guide.way.event": "Map events",
		"ui.guide.way.trade": "Trading",
		"ui.guide.way.nest": "Reward for burning a zombie nest",
		"ui.guide.way.dismantle": "Dismantling",
		"ui.sleep.attackers": "%s and %d more",
		"ui.stat_source.equipment": "Gear",
		"ui.stat_source.relic": "Relic",
		"ui.stat_source.effect": "Effect",
		"ui.stat_source.condition": "Condition",
		"ui.stat_source.cap": "Capped",
		"ui.growth.progress": "Growth +%d (max +%d) · XP %d/%d · today %d/%d",
		"ui.growth.max": "Growth +%d · max for this difficulty",
		"ui.growth.up": "%s %d → %d",
		"ui.growth.check": "%s check: pass +%d · fail +%d",
		"ui.growth.title": "Your actions made you better",
		"ui.stat_source.base": "Base %d · Modifier %s",
		"ui.stat_use.strength": "Strength raises attack and bag slots.",
		"ui.stat_use.agility": "Agility affects initiative, dodging and fleeing.",
		"ui.stat_use.investigation": "Investigation raises scavenge luck and search checks.",
		"ui.stat_use.medicine": "Medicine is used in medical event checks.",
		"ui.stat_use.finesse": "Finesse helps disarm traps and raises scavenge luck.",
		"ui.stat_use.willpower": "Willpower is used in checks that test your sanity.",
		"ui.derived.base": "Base",
		"ui.derived.attack_die": "Total %d + die 1-6 = %d-%d",
		"ui.derived.attack_bag_weapon": "Weapon in bag +%d (combat only)",
		"ui.derived.attack_unarmed": "Unarmed. Equip a weapon to raise it.",
		"ui.derived.attack_note": "Damage is the total minus the enemy's defense.",
		"ui.derived.shelter": "Shelter secured",
		"ui.derived.defense_note": "Reduces the damage you take by this much.",
		"ui.derived.luck_note": "Added to the chance of good finds when foraging.",
		"ui.derived.flee_note": "The actual chance depends on the enemy's agility.",
		"ui.backpack.execute.trap": "Set Trap",
		"ui.action.trap": "Set Trap",
		"ui.action.trap_pick": "Pick Up Trap",
		"ui.action.trap_done": "%d uses left",
		"ui.reason.no_trap": "No trap",
		"ui.reason.trap_present": "Trap already set",
		"ui.log.trap_placed": "Trap set (%d uses). Lure zombies or dogs over it",
		"ui.log.trap_picked": "Trap picked up (%d uses left)",
		"ui.log.trap_far": "You hear a trap snap shut in the distance",
		"ui.log.trap_killed": "%s was killed by the trap",
		"ui.log.trap_hit": "%s stepped on the trap: %d damage (HP %d/%d)",
		"ui.log.trap_broke": "The trap broke",
		"ui.log.sunk": "%s sank into the swamp",
		"ui.tile.trap": "Trap: %d uses · %d dmg to zombies/dogs · humans avoid it",
		"ui.animal.rabbit": "Rabbit",
		"ui.animal.deer": "Deer",
		"ui.tile.tracks": "%s tracks: lead %s · gone in %d day(s)",
		"ui.tile.animal": "%s here: enter to hunt",
		"ui.tile.caught": "%s in the trap: enter to collect · gone in %d day(s)",
		"ui.log.tracks_found": "%s tracks found, leading %s (gone in %d days)",
		"ui.log.tracks_step": "%s tracks continue %s",
		"ui.log.tracks_near": "%s spotted! It is right next to you, to the %s",
		"ui.log.tracks_faded": "%s tracks have faded",
		"ui.log.trap_caught": "%s caught in your trap to the %s",
		"ui.log.catch_lost": "The %s in your trap was taken by another animal",
		"ui.log.trap_on_trail": "Trap set on the trail (%d uses). Leave the tile overnight and something may get caught",
		"ui.hunt.collect": "Collect the catch",
		"ui.dev.track_pct": "Animal track chance (%)",
		"ui.dev.add_item": "+ Add item",
		"ui.dev.approach": "Enemy approach (%)",
		"ui.dev.campfire_ap": "AP to light a fire without matches",
		"ui.dev.cold_ap_drop": "Body temp lost per AP in a cold wave (℃)",
		"ui.dev.coldwave_first": "Day of the first cold wave",
		"ui.dev.coldwave_gap": "Days between cold waves",
		"ui.dev.coldwave_nights": "Cold wave length (days)",
		"ui.dev.coldwave_power_pct": "Cold wave strength (%)",
		"ui.dev.coldwave_last_pct": "Last cold wave strength (%)",
		"ui.dev.final_storm_pct": "Final Storm intensity (%)",
		"ui.crisis.final_storm": "The Final Storm",
		"ui.crisis.final_storm_warn": "The Final Storm arrives in %d days",
		"ui.crisis.final_storm_active": "The Final Storm (%d nights left)",
		"ui.crisis.final_storm_wave": "A horde surges through the Final Storm!",
		"ui.crisis.final_storm_end": "The Final Storm breaks as the sun rises!",
		"ui.campfire.fuel_kept": "Final Storm: fed 1 %s to keep the campfire burning",
		"ui.campfire.fuel_out": "Out of fuel — your campfire went out in the storm",
		"ui.crisis.lull": "Calm Spell (%dd left)",
		"ui.crisis.lull_desc": "Recovery window after a major crisis. Night spawns are halved and sleep HP recovery rises by +20%.",
		"ui.crisis.lull_log": "Calm spell begins: fewer enemy spawns and +20% sleep healing for %d days",
		"ui.forecast.title": "7-Day Weather & Crisis Forecast",
		"ui.forecast.day": "Day %d",
		"ui.newgame.overwrite": "Your save (%s, day %d) will be overwritten by the next autosave.",
		"ui.newgame.overwrite_plain": "Your save will be overwritten by the next autosave.",
		"ui.newgame.difficulty_desc": "Hunger·Thirst x%.1f · Cold x%.1f · Trace limit %d%% · Enemy count x%.1f · Enemy HP x%.2f · Enemy attack x%.2f · Gear finds x%.1f (+%d) · 0 AP combat HP -%d",
		"ui.newgame.growth": " · Day %d+ x%.2f",
		"ui.forecast.calm": "Clear",
		"ui.forecast.lull": "Calm Spell",
		"ui.forecast.cold": "Cold Wave",
		"ui.forecast.horde": "Horde",
		"ui.forecast.raid": "Raider raid",
		"ui.forecast.storm": "Final Storm",
		"ui.forecast.storm_wave": "Storm + Horde",
		"ui.forecast.sunrise": "Sunrise (Survival Goal)",
		"ui.dev.daily_temp_drop": "Daily temperature drop (℃)",
		"ui.dev.sleep_fire_temp": "Body temp gained sleeping by a fire (℃)",
		"ui.dev.starve_hp": "HP lost at 0 hunger or thirst",
		"ui.dev.growth_step1": "XP for growth +1",
		"ui.dev.growth_step2": "XP for growth +2",
		"ui.dev.growth_step3": "XP for growth +3",
		"ui.dev.growth_daily_cap": "Daily XP limit per stat",
		"ui.dev.growth_cap": "Max stat growth",
		"ui.dev.growth_cap_combat": "Max strength/agility growth",
		"ui.dev.trap_damage": "Snare damage",
		"ui.dev.horde_hide_pct": "Horde: hide success (%)",
		"ui.dev.horde_trace_pct": "Hide penalty per trace (%)",
		"ui.dev.horde_defend_combat_pct": "Brace: chance of a fight (%)",
		"ui.dev.horde_defend_hp_pct": "Brace fight: enemy HP (%)",
		"ui.dev.horde_loot_extra": "Brace win: extra loot",
		"ui.dev.camp_attack": "Attack bonus in a camp",
		"ui.dev.camp_defense": "Defense bonus in a camp",
		"ui.dev.growth_actions": "Growth by action",
		"ui.dev.growth_stat": "Stat raised",
		"ui.dev.growth_exp": "XP",
		"ui.dev.growth_none": "None",
		"ui.dev.choice_grow_stat": "Choosing raises",
		"ui.dev.choice_grow_exp": "XP for choosing",
		"ui.dev.overtime_hp": "HP cost to push on",
		"ui.dev.overtime_hp_step": "Extra HP when pushing on in a row",
		"ui.dev.overtime_per_turn": "Times you can push on per turn",
		"ui.dev.golden_chest_pct": "Golden chest chance (%)",
		"ui.dev.cards": "All gained",
		"ui.dev.file_save": "Save file",
		"ui.dev.file_open": "Open file",
		"ui.dev.file_names": "Item and stat names",
		"ui.dev.file_name": "Setting",
		"ui.dev.file_value": "Current value",
		"ui.dev.file_default": "Default",
		"ui.dev.file_path": "Path",
		"ui.dev.file_intro": "Edit only the \"Current value\" column, then load the file with 'Open file' on the admin screen. Leave the Default and Path columns as they are. A success chance of -1 means dice decide.",
		"ui.dev.file_saved": "Saved the admin values to a file. Changed values: %d.",
		"ui.dev.file_error": "Can't open the file. Please choose another location.",
		"ui.dev.file_broken": "This isn't a settings file, or part of it is missing. Your values are unchanged.",
		"ui.dev.file_unavailable": "This device can't open a file picker. Please copy and paste the code instead.",
		"ui.dev.roll_items": "Items that help the check",
		"ui.dev.roll_mode": "How success is decided",
		"ui.dev.roll_dice": "Dice",
		"ui.dev.roll_fixed": "Fixed chance",
		"ui.dev.roll_stat": "Stat used in the check",
		"ui.dev.stat_same": "Same as the event",
		"ui.dev.stat_auto": "Higher of Investigation and Finesse",
		"ui.dev.success_pct": "Success chance (%)",
		"ui.dev.odds": "Success with your current stats: %d%%",
		"ui.dev.remove_item": "Remove from this place",
		"ui.dev.removed": "Removed (tap to put back)",
		"ui.dev.removed.pc": "Removed (click to put back)",
		"ui.dev.info_threat": "Threat: %s",
		"ui.dev.info_from": "Follows: %s",
		"ui.dev.info_place": "Marked on the map to visit",
		"ui.dev.info_meet": "Encountered while walking",
		"ui.dev.info_terrain": "Found in: %s",
		"ui.dev.info_anywhere": "Found anywhere",
		"ui.dev.info_scenes": "%d scenes",
		"ui.dev.info_swap": "Items sometimes swap for similar ones",
		"ui.dev.info_fixed": "Same on every tile",
		"ui.dev.info_forced": "Can't be avoided",
		"ui.dev.info_fail": "On failure: %s",
		"ui.dev.info_sure": "Always succeeds, no check",
		"ui.dev.info_trap": "May be trapped",
		"ui.dev.info_companion": "A companion joins",
		"ui.dev.info_trust": "Survivor trust +%d",
		"ui.dev.info_next": "Continues in %s day(s): %s",
		"ui.dev.info_deep": "The check for searching a special building from top to bottom. Success gives 4 to 6 rare items.",
		"ui.dev.info_hunt": "The check when tracks lead you to an animal. A dog or a loaded gun makes it easier.",
		"ui.dev.copy": "Copy code",
		"ui.dev.paste": "Paste code",
		"ui.dev.paste_confirm": "Tap again to apply",
		"ui.dev.paste_confirm.pc": "Click again to apply",
		"ui.dev.code_copied": "Copied as a code (changed values: %d). Paste it into a chat or a note to keep it.",
		"ui.dev.code_ready": "Values to load: %d. Applying them replaces your current changes.",
		"ui.dev.code_applied": "Applied %d values.",
		"ui.dev.code_skipped": "Skipped, not in this version: %d.",
		"ui.dev.code_not_found": "No code on the clipboard. Copy a code that starts with WC and tap again.",
		"ui.dev.code_not_found.pc": "No code on the clipboard. Copy a code that starts with WC and click again.",
		"ui.dev.code_version": "This code was made in a different version of the game. Your values are unchanged.",
		"ui.dev.code_broken": "The code is cut off or altered. Copy the whole code again. Your values are unchanged.",
		"ui.dev.tab_item": "Food & meds",
		"ui.dev.sleep_sanity": "Sanity from safe sleep",
		"ui.dev.guilt_sanity": "Guilt",
		"ui.combat.guilt": "Guilt: Sanity -%d (people defeated: %d)",
		"ui.combat.guilt_none": "Your relic keeps the guilt away",
		"ui.log.item_noise": "noise level %d",
		"ui.dev.deep": "Deep search",
		"ui.dev.enemy_agility": "Agility",
		"ui.dev.enemy_attack": "Attack",
		"ui.dev.enemy_defense": "Defense",
		"ui.dev.enemy_hp": "Health",
		"ui.dev.enemy_reward": "Spoils",
		"ui.dev.enemy_share": "Spawn share (%)",
		"ui.dev.event_dc": "Check target",
		"ui.dev.event_weight": "Weight",
		"ui.dev.event_allow_random": "Random encounter (no map marker)",
		"ui.dev.event_random_on": "Allowed (Map + Random)",
		"ui.dev.event_random_off": "Map marker only",
		"ui.dev.forage_ap": "Foraging AP cost",
		"ui.dev.forage_traces": "Traces left",
		"ui.dev.hidden_event_pct": "Hidden events on plain tiles (%)",
		"ui.dev.event_vary_pct": "How much an event varies (%)",
		"ui.dev.items": "Items used",
		"ui.dev.loot_weight": "Weight (actual chance on the right)",
		"ui.dev.loot_count": "Chance to find 2 or 3 at once (%) · otherwise 1",
		"ui.dev.loot_count_item": "%s ×%d",
		"ui.dev.needs": "Items needed",
		"ui.dev.roll_items_info": "Only the largest bonus among the items you have is added.",
		"ui.dev.add_item_kind": "+ Add item or type",
		"ui.dev.items_mode": "When there are multiple",
		"ui.dev.items_any": "Any one (OR)",
		"ui.dev.items_all": "All needed (AND)",
		"ui.dev.items_any_file": "Any one is enough (1 = yes, 0 = all needed)",
		"ui.dev.kind": "Any %s",
		"ui.event.any_use": "Uses one of: %s",
		"ui.event.any_need": "Needs one of: %s",
		"ui.kind.weapon": "weapon",
		"ui.kind.blade": "blade",
		"ui.kind.firearm": "gun",
		"ui.kind.food": "food",
		"ui.kind.medicine": "medicine",
		"ui.kind.luxury": "luxury item",
		"ui.kind.fire": "fire source",
		"ui.kind.light": "light",
		"ui.kind.tool": "tool",
		"ui.kind.material": "material",
		"ui.dev.pool": "One of these",
		"ui.dev.relic": "Relic chance (%)",
		"ui.dev.reset_confirm": "Tap again to reset",
		"ui.dev.reset_confirm.pc": "Click again to reset",
		"ui.dev.survivor_cooldown": "Days until next meeting",
		"ui.dev.survivor_dc": "Joint search target",
		"ui.dev.survivor_first_day": "First day to meet survivors",
		"ui.dev.survivor_pct": "Meeting chance per move (%)",
		"ui.dev.tab_ending": "Endings",
		"ui.dev.tab_enemy": "Enemies",
		"ui.dev.tab_gear": "Gear",
		"ui.dev.gear_hit": "Accuracy penalty",
		"ui.dev.gear_first_shot": "First attack bonus",
		"ui.dev.gear_splash": "Damage to others (%)",
		"ui.dev.gear_reload": "Shots per ammo box",
		"ui.dev.gear_warmth": "Warmth (℃)",
		"ui.dev.gear_vision": "Sight (tiles)",
		"ui.dev.alert_day": "Day the Alert level starts",
		"ui.dev.crisis_day": "Day the Crisis level starts",
		"ui.dev.nest_relic_pct": "Relic chance when burning a nest (%)",
		"ui.dev.tab_event": "Events",
		"ui.dev.tab_loot": "Loot",
		"ui.dev.tab_survival": "Survival",
		"ui.dev.tile_event_pct": "Visible events (% per tile)",
		"ui.dev.trap": "Trap chance (%)",
		"ui.dev.trust_goal": "Trust needed to join survivors",
		"ui.dev.crisis_interval": "Days between crises",
		"ui.dev.nest_interval": "Days between nests",
		"ui.action.trade": "Barter",
		"ui.trade.accept": "Trade",
		"ui.trade.talk.merchant": "Out here, goods are money. See anything you like?",
		"ui.trade.talk.camp": "Welcome. If you have anything to spare, let's trade.",
		"ui.trade.leaves": "Leaves in %d d",
		"ui.trade.restock": "New goods in %d d",
		"ui.trade.have": "Have %d",
		"ui.trade.got": "You received %s",
		"ui.trade.sold_out": "Everything on offer has been traded",
		"ui.trade.pick": "Pick one item on the right to give",
		"ui.tile.trader.merchant": "Wandering trader: enter to barter · leaves in %d d",
		"ui.tile.trader.camp": "Survivor camp: barter, campfire, safe sleep · new goods in %d d",
		"ui.reason.no_trader": "Nobody to trade with",
		"ui.reason.trade_done": "Traded",
		"ui.reason.relic_owned": "You already own this relic",
		"ui.reason.trade_short": "Not enough of that item",
		"ui.action.burn_nest": "Burn Nest",
		"ui.action.burn_nest_done": "Nest destroyed (AP-%d)",
		"ui.reason.missing_torch": "Needs a torch",
		"ui.reason.no_nest": "No nest here",
		"ui.action.deep_search": "Deep Search",
		"ui.action.scout": "Scout",
		"ui.action.scout_done": "To the %s, about %d tiles: %s",
		"ui.action.scout_forest_done": "Forest scouted: vision extended to 2 tiles here (AP-%d)",
		"ui.action.deep_search_done": "Found %d cards (AP-%d)",
		"ui.action.radio": "Use Radio Tower",
		"ui.action.radio_done": "The area is revealed (AP-%d)",
		"ui.action.research": "Do Research",
		"ui.reason.deep_searched": "Already searched",
		"ui.reason.not_deep_searchable": "Nothing to search",
		"ui.reason.radio_used": "Already used",
		"ui.reason.no_radio_tower": "No radio tower",
		"ui.reason.no_lab": "Not a lab",
		"ui.reason.nothing_to_reload": "No gun to reload",
		"ui.item.ammo": "Ammo %d/%d",
		"ui.item.no_ammo": "No ammo",
		"ui.combat.gun_used": "%s ammo -%d (%d/%d left)",
		"ui.combat.gun_empty": "%s ammo -%d · No ammo (%d/%d)",
		"ui.combat.log_splash": "Buckshot → %s: %d damage",
		"ui.backpack.execute.reload": "Reload gun",
		"ui.first_guide.title": "First steps · %s",
		"ui.first_guide.close": "Close this tip",
		"ui.first_guide.move": "Moving",
		"ui.first_guide.move.desc": "Tap a tile inside the orange border to see the path, then tap it again to go there. Moving uses action points (AP).",
		"ui.first_guide.move.desc.pc": "Click a tile inside the orange border to see the path, then click it again to go there. Moving uses action points (AP).",
		"ui.first_guide.forage": "Foraging",
		"ui.first_guide.forage.desc": "Tap 'Forage' at the bottom to look for items on your tile. It costs AP, and you leave traces in ruins and cities. Searching the same tile again finds less and less. Tap the ! for details.",
		"ui.first_guide.forage.desc.pc": "Click 'Forage' at the bottom to look for items on your tile. It costs AP, and you leave traces in ruins and cities. Searching the same tile again finds less and less. Click the ! for details. Keys: actions 1-9, bag I.",
		"ui.first_guide.items": "Quick item use",
		"ui.first_guide.items.desc": "Tap a stat at the top, such as HP or Thirst, to see items in your bag that restore it. Tap an item to use it right away without opening the bag.",
		"ui.first_guide.items.desc.pc": "Click a stat at the top, such as HP or Thirst, to see items in your bag that restore it. Click an item to use it right away without opening the bag.",
		"ui.first_guide.traces": "Traces and noise",
		"ui.first_guide.traces.desc": "Searching leaves traces that build up, and enemies follow them. Loud noises like gunfire don't build up, but draw enemies to that tile at once. Tap Traces at the top left.",
		"ui.first_guide.traces.desc.pc": "Searching leaves traces that build up, and enemies follow them. Loud noises like gunfire don't build up, but draw enemies to that tile at once. Click Traces at the top left.",
		"ui.first_guide.enemy": "Enemies",
		"ui.first_guide.enemy.desc": "Red sound ripples ((( on fog tiles warn of enemies nearby outside sight. Red arrows show enemy paths or incoming hordes, and yellow arrows point to scouted landmarks. Entering an enemy tile starts a fight.",
		"ui.first_guide.fight": "Fighting",
		"ui.first_guide.fight.desc": "'Attack' rolls dice, and the button shows your hit chance. The text under an enemy is its next move. If it looks bad, choose 'Flee'.",
		"ui.first_guide.fight.desc.pc": "Click 'Attack' to roll dice; the button shows your hit chance. The text under an enemy is its next move. If it looks bad, choose 'Flee'.",
		"ui.discovery.title": "You found a new place",
		"ui.discovery.goto": "Show on map",
		"ui.tile.deep_ready": "Deep search: ready (%d AP · noise level %d)",
		"ui.tile.deep_done": "Deep search: done",
		"ui.tile.research": "Vaccine needs: %s",
		"ui.tile.trace.footprints": "Sign: footprints. An enemy is near",
		"ui.tile.trace.skull": "Sign: skull mark. A scavenger village",
		"ui.tile.trace.contamination": "Sign: contamination. A fully contaminated zone",
		"ui.guide.category": "Type",
		"ui.guide.risk": "Danger",
		"ui.guide.special_forage": "%d times · AP %d · traces %d",
		"ui.guide.deep_search_cost": "AP %d · Noise level %d",
		"ui.tile.nest": "Zombie nest: next zombie in %d d · burn it here with 1 torch, %d AP",
		"ui.sleep.goal.nest": "Burn the zombie nest: %s, %d tiles away (torch)",
		"ui.tile.enemy_hurt": "Wounded %s: HP %d/%d",
		"ui.tile.enemy_stuck": "Zombie stuck in swamp: sinks in %d turns",
		"ui.dock.menu": "Menu",
		"ui.dock.bag": "Bag",
		"ui.tile_info.title": "Selected tile",
		"ui.log.close": "Close ▲",
		"ui.log.expand": "Expand ▼",
		"ui.end.retry": "Retry",
		"ui.end.new_run": "New run",
		"ui.end.survival_clear": "Survived!",
		"ui.combat.log": "Combat log",
		"ui.combat.roll_need": "avg damage %d",
		"ui.combat.taken": "Damage taken %d",
		"ui.combat.log_turn": "Turn %d",
		"ui.combat.log_empty": "No blows traded yet.",
		"ui.combat.log_item": "Used %s",
		"ui.combat.log_flee_ok": "You: escaped (%d vs %d)",
		"ui.combat.log_flee_fail": "You: failed to escape (%d vs %d)",
		"ui.combat.log_guard": "%s: guards",
		"ui.combat.log_my_miss": "You → %s: miss (%d vs %d)",
		"ui.combat.log_foe_miss": "%s → you: miss (%d vs %d)",
		"ui.combat.log_foe_hit": "%s → you: %d damage (%d vs %d)",
		"ui.combat.log_my_kill": "You → %s: %d damage, defeated (%d vs %d)",
		"ui.combat.log_my_hit": "You → %s: %d damage (%d vs %d)",
		"ui.combat.ambush": "Ambush! Fight to end the turn.",
		"ui.combat.intel": "Intel",
		"ui.combat.attack_dmg": "Damage %d-%d",
		"ui.combat.attack_hit": "Hit %d%%",
		"ui.combat.no_item": "No usable items",
		"ui.combat.dealt": "Damage dealt %d",
		"ui.combat.versus": "vs",
		"ui.combat.me": "You",
		"ui.combat.rerolled": "Reroll",
		"ui.combat.focus": "Focus +%d\n%d AP",
		"ui.combat.focus_on": "Focused\nNext roll +%d",
		"ui.combat.reroll_idle": "Reroll\n%d AP",
		"ui.combat.reroll": "Reroll\n%d AP · %d%%",
		"ui.combat.log_focus": "Focus: next roll +%d",
		"ui.combat.log_reroll": "Spent AP to reroll",
		"ui.combat.defend": "Defend",
		"ui.combat.defend_sub": "-50% dmg · Counter",
		"ui.combat.defend_result": "Guarding · -50% dmg · Counter ready",
		"ui.combat.log_defend": "You: guard (-50% dmg, next attack hit +1 / dmg +2)",
		"ui.combat.mod_counter": "Counter",
		"ui.combat.interrupted": "Interrupted",
		"ui.combat.interrupted_badge": "Interrupted!",
		"ui.combat.log_interrupt": "Interrupted %s's %s!",
		"ui.combat.damage_detail": "Die %d · attack %s · defense %s",
		"ui.combat.mod_none": "no bonus",
		"ui.combat.mod_base": "Base",
		"ui.combat.mod_strength": "STR",
		"ui.combat.mod_agility": "AGI",
		"ui.combat.mod_attack": "Attack",
		"ui.combat.mod_high_ground": "Hill",
		"ui.combat.mod_first_shot": "First shot",
		"ui.combat.mod_focus": "Focus",
		"ui.combat.mod_heavy_weapon": "Heavy weapon",
		"ui.combat.mod_guard": "Guard",
		"ui.combat.mod_pack": "Pack",
		"ui.combat.mod_surround": "Surrounded",
		"ui.combat.mod_heavy_strike": "Heavy blow",
		"ui.combat.mod_bite": "Bite",
		"ui.combat.mod_foe_speed": "Foe speed",
		"ui.combat.mod_retreat": "Fleeing",
		"ui.combat.mod_relic": "Relic",
		"ui.combat.mod_disguise": "Rot scent",
		"ui.combat.guide": "How to fight",
		"ui.combat.guide_hit_title": "Hitting",
		"ui.combat.guide_hit": "You hit when your die plus bonuses is equal to or higher than theirs. Enemies follow the same rule.",
		"ui.combat.guide_damage_title": "Damage",
		"ui.combat.guide_damage": "Roll another die, add attack and subtract defense. A hit always deals at least 1.",
		"ui.combat.guide_order_title": "Turn order",
		"ui.combat.guide_order": "If your agility is lower than your target's, enemies strike first. Every living enemy acts each turn.",
		"ui.combat.guide_intent_title": "Enemy intent",
		"ui.combat.guide_intent": "Heavy blow: hit -1, damage +2. Bite: hit +1, damage +1. Guard: no attack, evasion +1, defense +2.",
		"ui.combat.guide_surround": "Surrounded: with two or more living enemies, each extra one gives all of them attack +1 (up to +%d).",
		"ui.combat.guide_relentless": "Zombies and brutes never guard.",
		"ui.combat.guide_ap_title": "Spending AP",
		"ui.combat.guide_focus": "Focus: %d AP gives +%d to your next roll. For attacks it also raises damage.",
		"ui.combat.guide_reroll": "Reroll: roll a missed attack or failed escape once more for %d AP. Enemies do not act again.",
		"ui.combat.guide_flee_title": "Fleeing and entry cost",
		"ui.combat.guide_flee": "Fleeing is an agility contest. If it fails, enemies attack. Starting a fight costs 1 AP, or %d HP without AP. Fights started by enemies are free.",
		"ui.combat.more_foes": "%d other foes: %d damage",
		"ui.combat.row_defense": "Defense",
		"ui.combat.row_guard": "On guard",
		"ui.combat.row_hurt": "%d dmg",
		"ui.combat.row_dodged": "Dodged",
		"ui.combat.quick_title": "Pick an item to use now (0 AP)",
		"ui.combat.attack": "Attack (dice)",
		"ui.combat.flee": "Flee (dice)",
		"ui.combat.use_item": "Use item (%d)",
		"ui.combat.item_sub": "0 AP, used at once",
		"ui.combat.close": "↩  Leave combat",
		"ui.combat.target": "Target",
		"ui.combat.click_target": "Tap to target",
		"ui.combat.click_target.pc": "Click to target",
		"ui.combat.defeated": "Defeated",
		"ui.combat.in_use": "In use",
		"ui.combat.flee_bonus": "Flee +%d%%",
		"ui.combat.hp_bonus": "HP +%d",
		"ui.combat.held_weapon": "Carried weapon",
		"ui.combat.unarmed": "Unarmed",
		"ui.combat.turn": "Turn %d",
		"ui.combat.victory": "Victory!",
		"ui.combat.defeat": "Defeat",
		"ui.combat.title": "Combat: %s · %s",
		"ui.combat.survivor": "Survivor",
		"ui.combat.modifier": "Current attack bonuses",
		"ui.combat.flee_sub": "%d%% success (retreat one tile)",
		"ui.combat.entry_hp": "Combat begins (no AP, HP -%d)",
		"ui.combat.entry_ap": "Combat begins (AP -%d)",
		"ui.combat.pick_action": "Attack, use an item or flee. (0 AP)",
		"ui.combat.over": "Combat over",
		"ui.combat.your_turn": "Your turn",
		"ui.combat.turn_order": "Turn order: %s",
		"ui.combat.intent_heavy_strike": "Heavy blow next (damage +2)",
		"ui.combat.intent_bite": "Bite next (hit +1)",
		"ui.combat.intent_guard": "Guarding next",
		"ui.combat.intent_strike": "Attack next",
		"ui.loot.sub": "Search complete. Choose what goes in your bag.",
		"ui.loot.found": "Found items",
		"ui.loot.capacity": "Bag",
		"ui.loot.skip": "Skip",
		"ui.loot.take_all": "🎒  Take all",
		"ui.loot.cards": "%d / %d slots",
		"ui.loot.selected": "Selected",
		"ui.loot.title": "Loot · %s",
		"ui.loot.selected_name": "Selected: %s",
		"ui.loot.after": "Bag: %d → %d / %d slots",
		"ui.loot.over": "[!] Over the limit (%d → %d / %d slots). You can take it all, but cannot move until you drop some.",
		"ui.maintenance.title": "After-fight care (pick 1 · 0 AP)",
		"ui.maintenance.sub": "Applied at once. Takes no bag space.",
		"ui.maintenance.choose": "Choose",
		"ui.maintenance.tap": "Pick one",
		"ui.maintenance.cover_tracks": "Cover tracks",
		"ui.maintenance.first_aid": "Field first aid",
		"ui.maintenance.salvage": "Salvage gear",
		"ui.maintenance.cover_tracks.desc": "Traces -%d · Lose pursuers · Night raid -%d%%",
		"ui.maintenance.first_aid.desc": "HP +%d",
		"ui.maintenance.salvage.repair": "%s durability +%d (%d/%d)",
		"ui.maintenance.salvage.material": "%s +1",
		"ui.maintenance.magnet": "gear durability +%d",
		"ui.maintenance.bag_full": "The bag is full, so the material was left behind",
		"ui.intel.title": "Survival guide",
		"ui.intel.met": "Mutants and monsters (%d met)",
		"ui.intel.stat_move": "Movement",
		"ui.intel.stat_atk": "Attack",
		"ui.intel.stat_def": "Defense · Agility",
		"ui.intel.stat_flee": "Escape modifier",
		"ui.intel.stat_record": "Encounters · sanity",
		"ui.intel.move": "%d tile(s) per turn",
		"ui.intel.close": "↩  Back",
		"ui.save.title": "Save and load",
		"ui.save.load": "Load",
		"ui.save.delete": "Delete",
		"ui.save.random": "Random",
		"ui.save.seed": "World seed",
		"ui.save.auto_title": "Auto-save · Day %d · %s",
		"ui.save.auto_empty": "Auto-save · empty",
		"ui.save.slot_title": "Slot %d · Day %d · %s",
		"ui.save.slot_empty": "Slot %d · empty",
		"ui.save.at_shelter": "Shelter",
		"ui.save.outdoors": "Outdoors",
		"ui.save.overwrite": "Overwrite",
		"ui.save.new": "Save",
		"ui.save.none": "No saved game.",
		"ui.save.just_now": "just now",
		"ui.save.meta": "HP %d/%d · Food %d · Water %d · Sanity %d · %d cards\nSaved %s · Seed %s",
		"ui.save.relics": "Relics: %s",
		"ui.common.none": "None",
		"ui.title.new": "New game",
		"ui.title.new_sub": "Start from day 1",
		"ui.title.continue": "Continue",
		"ui.title.continue_sub": "Load the auto-save",
		"ui.title.records": "Records",
		"ui.title.records_sub": "Past runs and endings",
		"ui.title.settings": "Settings",
		"ui.title.settings_sub": "Sound, language and rules",
		"ui.title.quit": "Quit",
		"ui.title.quit_sub": "Exit the game",
		"ui.title.tagline": "A tabletop survival chronicle",
		"ui.title.latest": "Latest record",
		"ui.title.records_title": "🏅 Survival records",
		"ui.title.settings_title": "⚙ Game settings",
		"ui.title.no_save": "No saved game yet\nStart a new game",
		"ui.title.save_summary": "Auto-saved\nDay %d · HP %d · %d cards",
		"ui.title.in_progress": "[b]Game in progress[/b]\n%s · Day %d · HP %d · %d cards (%s)",
		"ui.title.won": "Survived",
		"ui.title.died": "Died",
		"ui.title.stopped": "Stopped",
		"ui.title.last_run": "[b]Last run[/b]\n[lb]%s] Day %d · %s",
		"ui.title.no_history": "No records yet.\nTap New game to begin.",
		"ui.title.no_history.pc": "No records yet.\nClick New game to begin.",
		"ui.title.continue_none": "No auto-save",
		"ui.title.continue_day": "Day %d · auto-save",
		"ui.title.best": "[b]Best survival[/b]\n%d days",
		"ui.title.relics": "[b]Key relics[/b]\n%s",
		"ui.dice.roll": "Die %d",
		"ui.dice.vs_target": "%d / Target %d",
		"ui.dice.agility": "Agility",
		"ui.dice.attack": "Attack",
		"ui.dice.enemy": "Enemy",
		"ui.dice.second_chance": "Second chance",
		"ui.dice.escaped": "Escaped",
		"ui.dice.caught": "Caught",
		"ui.dice.hit": "Hit! %d damage",
		"ui.dice.mine": "You %d",
		"ui.dice.theirs": "Enemy %d",
		"ui.dice.versus": "%d vs %d",
		"ui.sleep.title": "Morning of Day %d",
		"ui.sleep.stats": "Status changes",
		"ui.sleep.night": "Night events",
		"ui.sleep.ap": "Action points",
		"ui.sleep.ap_full": "Full",
		"ui.sleep.zone.safe": "Rested in a safe zone",
		"ui.sleep.zone.normal": "Rested in a normal zone",
		"ui.sleep.zone.danger": "Rested in a danger zone",
		"ui.sleep.night_won": "Night: ambushed (%s)\nYou fought them off.",
		"ui.sleep.night_fled": "Night: ambushed (%s)\nYou got away.",
		"ui.sleep.night_safe": "Night: calm\nNo intruders. You slept well.",
		"ui.sleep.night_uneasy": "Night: uneasy\nYou kept watch and barely rested.",
		"ui.sleep.autosaved": "✓ Auto-saved",
		"ui.sleep.checkpoint": "Checkpoint recorded",
		"ui.sleep.goal": "Today's goal: %s",
		"ui.sleep.start_day": "Start the day",
		"ui.sleep.goal.explore": "Explore nearby hexes for food and water.",
		"ui.sleep.goal.heal": "HP is low. Heal with medicine on safe ground.",
		"ui.sleep.goal.water": "Find clean water by a river or in an abandoned house first.",
		"ui.sleep.goal.food": "Forage forests and abandoned houses for food.",
		"ui.sleep.goal.shelter": "Secure a shelter to make nights safer.",
		"ui.sleep.goal.gear": "Threat is rising. Ready weapons and healing first.",
		"ui.sleep.goal.poi": "Search unvisited sites for tools and relics.",
		"ui.sleep.alert.temp": "Outside",
		"ui.sleep.alert.enemy": "Enemies",
		"ui.sleep.alert.temp0": "No risk from the cold.",
		"ui.sleep.alert.temp1": "It got %.1f℃ colder.",
		"ui.sleep.alert.temp2": "Bitterly cold. Find a way to warm up.",
		"ui.sleep.alert.enemy0": "No new enemies.",
		"ui.sleep.alert.enemy_moved": "%d enemies moved.",
		"ui.sleep.alert.enemy1": "%d new enemies nearby.",
		"ui.sleep.alert.enemy2": "Enemies reached your camp.",
		"ui.sleep.alert.traces0": "You have left few traces.",
		"ui.sleep.alert.traces1": "Traces are building up.",
		"ui.sleep.alert.traces2": "Enemies may follow your traces.",
		"ui.relic.header": "Relics and passive bonuses",
		"ui.relic.empty": "No relics yet.\nRare relics from exploring and combat give lasting bonuses.",
		"ui.backpack.window_title": "Character · Backpack",
		"ui.backpack.close": "Back to map",
		"ui.backpack.tab.relic": "Relics (%d)",
		"ui.backpack.recipe": "Recipe:",
		"ui.backpack.can_move": "Can move",
		"ui.backpack.over_limit": "Over limit +%d slots · cannot move",
		"ui.backpack.pick_title": "Pick an item",
		"ui.backpack.pick_hint": "Tap a card on the left",
		"ui.backpack.pick_hint.pc": "Click a card on the left",
		"ui.backpack.equip": "Equip",
		"ui.backpack.discard": "Discard",
		"ui.backpack.empty": "Empty",
		"ui.backpack.ap_combat": "[In combat] Items, gear, attack and flee cost 0 AP (dice check)",
		"ui.backpack.ap_event": "[Event] You can look now; use items after choosing",
		"ui.backpack.ap_guide": "Combat: enter 1 · act 0 AP\nCamp: craft, dismantle 0 AP",
		"ui.backpack.capacity": "Slots %d / %d",
		"ui.backpack.no_effects": "✔ No active effects",
		"ui.derived.attack_short": "Attack",
		"ui.derived.attack": "Attack",
		"ui.derived.defense_short": "Defense",
		"ui.derived.defense": "Defense",
		"ui.derived.luck_short": "Luck",
		"ui.derived.luck": "Scavenge luck",
		"ui.derived.flee_short": "Flee",
		"ui.derived.flee": "Flee chance",
		"ui.slot.weapon": "Weapon",
		"ui.slot.armor": "Armor",
		"ui.slot.accessory": "Tool",
		"ui.slot.empty": "Empty",
		"ui.slot.unequip": "Tap twice: remove",
		"ui.slot.unequip.pc": "Click twice: remove",
		"ui.slot.unequip_action": "Unequip",
		"ui.gear.attack": "Attack +%d",
		"ui.gear.hit": "Accuracy +%d",
		"ui.gear.splash": "On hit, %d%% damage to other enemies",
		"ui.gear.first_shot": "First attack +%d",
		"ui.gear.defense": "Defense +%d",
		"ui.gear.vision": "Sight +%d",
		"ui.gear.flee": "Flee chance +%d%%",
		"ui.gear.warmth": "Warmth +%d℃",
		"ui.popover.warmth": "Cold protection +%d℃",
		"ui.popover.warmth_detail": "Clothes and gear +%d℃ · Relics +%d℃",
		"ui.gear.stat": "%s %+d",
		"ui.backpack.info.stack": "Up to %d per slot",
		"ui.backpack.execute.purify": "Purify water",
		"ui.backpack.need_polluted_water": "You need polluted water to purify",
		"ui.backpack.relic_hint": "Relics work all the time just by owning them.",
		"ui.relic.gained": "%s relic found!",
		"ui.relic.draft_title": "Choose a Relic",
		"ui.relic.draft_desc": "Pick one unowned relic, or skip it.",
		"ui.relic.draft_skip": "Skip",
		"ui.relic.draft_skipped": "Skipped the relic choice.",
		"ui.relic.tier.common": "Common",
		"ui.relic.tier.rare": "Rare",
		"ui.relic.tier.legendary": "Legendary",
		"ui.move.bag_over": "Bag over by %d slots · Drop some to move",
		"ui.stat.willpower_short": "Will",
		"ui.category.all": "All",
		"ui.category.general": "General",
		"ui.category.food": "Food",
		"ui.category.medicine": "Medicine",
		"ui.category.tool": "Tools",
		"ui.category.equipment": "Gear",
		"ui.menu.title": "Menu · Settings",
		"ui.menu.save": "Save",
		"ui.menu.load": "Load",
		"ui.menu.export_save": "Backup File",
		"ui.menu.import_save": "Restore File",
		"ui.menu.local_storage_note": "Save data stays only on this device (browser) and is never sent to any server.",
		"ui.menu.export_done": "Save file (.json) backed up",
		"ui.menu.import_done": "Save file restored",
		"ui.menu.import_fail": "Invalid save file (.json).",
		"ui.menu.slots": "Manage save slots",
		"ui.menu.section_save": "Save & Progress",
		"ui.menu.section_audio": "Sound & Motion",
		"ui.menu.section_system": "Display & System",
		"ui.menu.section_records": "Guide & Records",
		"ui.menu.progress": "Day %d",
		"ui.menu.reset": "Reset Defaults",
		"ui.menu.resume": "Resume",
		"ui.menu.log_panel": "Activity log panel",
		"ui.menu.tile_panel": "Tile details",
		"ui.menu.intel": "Guide",
		"ui.menu.play_guide": "Play Guide",
		"ui.play_guide.title": "Play Guide · Map Cues",
		"ui.play_guide.subtitle": "Quick reference for map sound ripples, colored arrows, and survivor appearance states.",
		"ui.play_guide.sound_title": "Red Sound Ripples  (((",
		"ui.play_guide.sound_desc": "Red ripples on an unseen fog tile mean enemies are lurking or approaching right there or next door. Prepare for combat before moving toward the sound.",
		"ui.play_guide.red_arrow_title": "Red Arrows",
		"ui.play_guide.red_arrow_desc": "A dashed red arrow beside an enemy shows its next tile. A large red arrow along the map edge warns which direction an incoming zombie horde will approach from.",
		"ui.play_guide.yellow_arrow_title": "Yellow Arrows · Gold ?",
		"ui.play_guide.yellow_arrow_desc": "Scouting from a hill or lookout marks the direction of an undiscovered landmark with a yellow brass arrow. Quest and ending locations stay marked with a gold ? icon.",
		"ui.play_guide.status_title": "Vital States · Appearance",
		"ui.play_guide.status_desc": "When hypothermia (35.0℃ or lower), infection (30 or higher), or hunger/thirst (25 or lower) sets in, your survivor piece changes appearance on both the map and combat stage.",
		"ui.menu.to_main": "Main screen",
		"ui.mode.rule_endless": "Rule: Endless",
		"ui.mode.rule_days": "Rule: %d days",
		"ui.common.cancel": "Cancel",
		"ui.turn_end.title": "Rest for the day?",
		"ui.turn_end.warning": "You still have %d AP.\nUnused AP becomes extra rest and restores more HP.",
		"ui.turn_end.cold_title": "The cold is dangerous tonight",
		"ui.turn_end.cold_temp": "Expected body temp %.1f → %.1f℃",
		"ui.forage.picked_clean": "Nothing is left on this tile.",
		"ui.forage.running_low": "Little is left on this tile.",
		"ui.ending.dist": "%s, %d tiles",
		"ui.ending.panel": "Endings",
		"ui.ending.evac": "EVAC",
		"ui.ending.here": "here",
		"ui.story.title": "Unfinished stories",
		"ui.ending.clear": "Ending: %s",
		"ui.ending.records": "Endings seen %d/%d%s",
		"ui.record.line": "#%d [%s] Day %d · %s",
		"ui.summary.days": "Days survived: %d / %d",
		"ui.threat.day_enemy": "Day %d · Enemies: %s",
		"ui.save.existing": "Existing save: %s · Day %d · HP %d · %d cards",
		"ui.save.load_target": "Save: Day %d · %d cards · %s%s",
		"ui.ending.survival.title": "Survived to the Goal",
		"ui.ending.rescue.title": "Military Rescue",
		"ui.ending.survivors.title": "Joined the Survivors",
		"ui.ending.settlement.title": "Founded a Survivor Group",
		"ui.ending.settlement.body": "Four people light a fire under one roof. The wandering is over, and this is the first house of a new village.",
		"ui.ending.settlement.gather": "People with you %d/%d · from day %d, costs %d food",
		"ui.ending.settlement.hold": "Hold out %d more days with all three",
		"ui.companion.title": "Companions",
		"ui.companion.dog": "Dog",
		"ui.companion.stranger": "Guide",
		"ui.companion.family": "Cart hauler",
		"ui.companion.sender": "Letter sender",
		"ui.companion.pilot": "Pilot",
		"ui.companion.scout": "Scout",
		"ui.companion.cook": "Cook",
		"ui.companion.line_fed": "%s: eats 1 food in %d days",
		"ui.companion.line_tonight": "%s: eats 1 food tonight",
		"ui.companion.line_hungry": "%s: unfed, day %d. Leaves on day %d",
		"ui.companion.risk": "People %d: accidental noise +%d%%, %d%% chance to lose one when fleeing",
		"ui.companion.ate": "%s: ate 1 %s",
		"ui.companion.hungry": "%s: unfed %d/%d days",
		"ui.companion.left": "%s: left, starving",
		"ui.companion.broken": "Too few people left to hold out together",
		"ui.companion.held": "Holding out: %d days left",
		"ui.companion.lost": "%s: lost while fleeing",
		"ui.combat.log_assist": "%s → %s: %d damage",
		"ui.combat.log_assist_kill": "%s → %s: %d damage, killed",
		"ui.combat.assist_total": "Companions dealt %d damage",
		"ui.noise.cause.companions": "Companions talking",
		"ui.ending.vaccine.title": "Vaccine Developed",
		"ui.ending.hulk.title": "Mutation",
		"ui.ending.survival.body": "Warm winds have returned to the frozen land. One by one, the zombies have gone still. The world is stable again, and you survived to see it.",
		"ui.ending.rescue.body": "Spotting the red light, a helicopter touches down. A soldier reaches out, and the forest falls away below.",
		"ui.ending.survivors.body": "There is a place for you by the fire. You are no longer alone.",
		"ui.ending.vaccine.body": "The solution in the vial turns clear. This one bottle is the first step back.",
		"ui.ending.hulk.body": "The infection could not kill you. Now the monsters of the forest flee from you.",
		"ui.ending.rescue.go": "Go to the evac point: %s",
		"ui.ending.rescue.flare": "Radio clue found. Fire a Signal Flare outdoors",
		"ui.ending.rescue.flare_count": "Radio clues ready. Fire Signal Flares outdoors (%d/%d)",
		"ui.ending.rescue.hint_count": "Collect Emergency Radio Clues (%d/%d)",
		"ui.ending.rescue.hint": "Look for an emergency radio signal",
		"ui.ending.survivors.progress": "Trust with the survivors %d/%d",
		"ui.ending.vaccine.go": "Lab: %s · %s",
		"ui.ending.vaccine.hint": "Find a research lab. You need: %s",
		"ui.ending.clues": "%s · clues %d/%d",
		"ui.ending.hidden_hint": "As the infection deepens, the body changes. There may be a path for those who do not resist it.",
		"ui.day.survived": "Survived %d day(s) so far",
		"ui.day.left": "Goal: day %d · %d day(s) left",
		"ui.day.no_target": "No target day",
		"ui.day.endless": "From day %d, spend a night in a shelter to reach an ending.",
		"ui.ending.survival.progress": "Day %d / %d",
		"ui.log.relic_extra": "Hiking Backpack: +1 %s",
		"ui.log.lab_clue": "You learned where the lab is: %s",
		"ui.log.evac": "Rescue answered. Evac point: %s",
		"ui.poi.lab": "Laboratory",
		"ui.reason.missing_materials": "Missing materials",
		"ui.relic.hunters_compass.name": "Hunter's Compass",
		"ui.relic.hunters_compass.desc": "Scavenge luck +15% · Flee +5%",
		"ui.relic.lucky_coin.name": "Lucky Coin",
		"ui.relic.lucky_coin.desc": "Scavenge luck +10%",
		"ui.relic.runner_charm.name": "Runner's Charm",
		"ui.relic.runner_charm.desc": "Flee +10%",
		"ui.relic.climber_harness.name": "Climber's Harness",
		"ui.relic.climber_harness.desc": "Strength +1 (bag +1 slot)",
		"ui.relic.worn_dancing_shoes.name": "Worn Dancing Shoes",
		"ui.relic.worn_dancing_shoes.desc": "Agility +1 (less noise, flee bonus)",
		"ui.relic.hiking_backpack.name": "Old Hiking Backpack",
		"ui.relic.hiking_backpack.desc": "15% chance of an extra card when foraging",
		"ui.relic.copper_canteen.name": "Copper Canteen",
		"ui.relic.copper_canteen.desc": "Lose 3 less Thirst overnight",
		"ui.relic.emergency_matchbox.name": "Emergency Matchbox",
		"ui.relic.emergency_matchbox.desc": "+4℃ felt temp when sleeping by a campfire",
		"ui.relic.brass_compass.name": "Brass Compass",
		"ui.relic.brass_compass.desc": "Sight +1 tile",
		"ui.relic.skeleton_keys.name": "Skeleton Keys",
		"ui.relic.skeleton_keys.desc": "Finesse +1 · Investigation +1",
		"ui.relic.dog_tag.name": "Dog Tag",
		"ui.relic.dog_tag.desc": "Combat defense +1",
		"ui.relic.wool_scarf.name": "Thick Wool Scarf",
		"ui.relic.wool_scarf.desc": "Felt temp always +3℃",
		"ui.relic.pocket_watch.name": "Old Pocket Watch",
		"ui.relic.pocket_watch.desc": "Willpower +1 · +4 Sanity from comforts",
		"ui.relic.medic_badge.name": "Medic Badge",
		"ui.relic.medic_badge.desc": "Medicine +1 · medicine heals +5 HP",
		"ui.relic.oiled_whetstone.name": "Oiled Whetstone",
		"ui.relic.oiled_whetstone.desc": "35% chance a melee hit costs no durability",
		"ui.relic.can_silencer.name": "Tin Can Silencer",
		"ui.relic.can_silencer.desc": "Gunshot noise level -1",
		"ui.relic.rigged_dice.name": "Loaded Dice",
		"ui.relic.rigged_dice.desc": "First reroll in each fight costs 0 AP",
		"ui.relic.boxing_gloves.name": "Old Boxing Gloves",
		"ui.relic.boxing_gloves.desc": "Attack +2 when fighting unarmed",
		"ui.relic.shooting_glasses.name": "Cracked Shooting Glasses",
		"ui.relic.shooting_glasses.desc": "Focus bonus in combat +1",
		"ui.relic.rear_mirror.name": "Helmet Rear Mirror",
		"ui.relic.rear_mirror.desc": "Being surrounded no longer raises enemy attack",
		"ui.relic.magnet_dish.name": "Mechanic's Magnet Dish",
		"ui.relic.magnet_dish.desc": "Any after-fight care also gives gear durability +1",
		"ui.relic.water_straw.name": "Filter Straw",
		"ui.relic.water_straw.desc": "Drink polluted water with no ill effects",
		"ui.relic.gas_mask.name": "Old Gas Mask",
		"ui.relic.gas_mask.desc": "Infection gains -25%",
		"ui.relic.family_photo.name": "Laminated Family Photo",
		"ui.relic.family_photo.desc": "At 30% HP or less: Attack +2 · checks +2",
		"ui.relic.tin_lunchbox.name": "Tin Lunchbox",
		"ui.relic.tin_lunchbox.desc": "Food restores +5 Hunger",
		"ui.relic.pine_broom.name": "Pine Broom",
		"ui.relic.pine_broom.desc": "Clears 1 more Trace at the end of each turn",
		"ui.relic.access_card.name": "Security Pass",
		"ui.relic.access_card.desc": "Deep search checks +2",
		"ui.relic.trekking_pole.name": "Light Trekking Pole",
		"ui.relic.trekking_pole.desc": "First move each day refunds 1 AP with 10 slots or fewer used",
		"ui.relic.dealer_ledger.name": "Junk Dealer's Ledger",
		"ui.relic.dealer_ledger.desc": "Trade prices -5% per 3 relics (max -30%)",
		"ui.relic.joker_card.name": "Folded Joker",
		"ui.relic.joker_card.desc": "Event gambling checks +2",
		"ui.relic.tool_belt.name": "Rattling Tool Belt",
		"ui.relic.tool_belt.desc": "Daily AP +1 · can't push on · clears 1 less Trace each turn",
		"ui.relic.wire_gloves.name": "Wire-Wrapped Gloves",
		"ui.relic.wire_gloves.desc": "Melee attack with a weapon +2 · weapons wear twice as fast",
		"ui.relic.rot_vial.name": "Vial of Rot",
		"ui.relic.rot_vial.desc": "Zombie attack -2 · infection +2 each night (up to 29)",
		"ui.relic.prayer_beads.name": "Worn Rosary",
		"ui.relic.prayer_beads.desc": "Guilt -50%",
		"ui.relic.raider_mask.name": "Raider's Mask",
		"ui.relic.raider_mask.desc": "No guilt · -4 Sanity from comforts",
		"ui.relic.steel_plate.name": "Dented Steel Plate",
		"ui.relic.steel_plate.desc": "Defense +2 · Agility -1",
		"ui.terrain.city": "City",
		"ui.terrain.lake": "Lake",
		"ui.poi.windmill": "Windmill",
		"ui.poi.cave": "Cave",
		"ui.log.flare": "Scouted %d tiles around · %d new · noise level %d",
		"ui.log.windmill": "From the windmill you spotted %d new tiles",
		"ui.tile.climb_ready": "Climb over: %dAP · %s",
		"ui.tile.climb_blocked": "Climb over: no footing on the far side",
		"ui.walk.enemy": "Stopped: an enemy appeared",
		"ui.walk.noise": "Stopped: you made a noise",
		"ui.walk.tracks": "Stopped: you found tracks",
		"ui.walk.ap_left": "%d AP left",
		"ui.tile.climb_button": "Climb (%dAP)",
		"ui.event.check_formula": "Die + %s (%s)%s / Target %d",
		"ui.event.check_focus": "Focus",
		"ui.event.focus_toggle": "Focus +%d (AP %d)",
		"ui.event.focus_toggle_on": "Focus +%d active (AP %d)",
		"ui.event.focus_hint": "Applies only to dice-check choices · Great success still requires a natural 6",
		"ui.event.check_infection": "Infection",
		"ui.event.check_success": "Check passed",
		"ui.event.check_fail": "Check failed",
		"ui.event.check_result": "%s %d / Target %d (Die %d + %s (%s)%s)",
		"ui.event.check_chance": "%d%% success",
		"ui.event.sense": "Investigation (%s): probably %s here",
		"ui.event.type.food": "food",
		"ui.event.type.medicine": "medicine",
		"ui.event.type.tool": "tools",
		"ui.event.type.equipment": "gear",
		"ui.event.type.material": "materials",
		"ui.event.type.clue": "a clue",
		"ui.event.gain_items": "%d item(s)",
		"ui.event.gain_relic": "rarely a relic",
		"ui.event.chance_rule": "Roll a die (1-6) and add every bonus. Reach the target to succeed.",
		"ui.event.chance_fixed": "No die is rolled. The chance is fixed.",
		"ui.event.chance_wins": "Winning rolls (%d of 6)",
		"ui.event.chance_none": "None",
		"ui.event.on_great": "Great success",
		"ui.event.great_item": "1 extra item",
		"ui.event.great_relic": "2x relic chance",
		"ui.event.great_rule": "Succeed with a %d: %s",
		"ui.event.result_head": "%s (%d%%):",
		"ui.event.on_success": "Success",
		"ui.event.on_fail": "Failure",
		"ui.event.on_approach": "Enemies come",
		"ui.event.on_result": "Result",
		"ui.event.combat_soon": "Combat is about to start (tap to start now)",
		"ui.event.combat_soon.pc": "Combat is about to start (click to start now)",
		"ui.stat.strength": "Strength",
		"ui.stat.agility": "Agility",
		"ui.stat.investigation": "Investigation",
		"ui.stat.medicine": "Medicine",
		"ui.stat.finesse": "Finesse",
		"ui.stat.willpower": "Willpower",
		"ui.action.cross": "Cross River",
		"ui.action.cross_done": "Crossed with %s (AP-%d)",
		"ui.reason.no_river_tool": "Needs raft or hook",
		"ui.reason.no_landing": "No landing spot",
		"ui.tile.cross_ready": "Cross: ready (%dAP · %s)",
		"ui.tile.cross_no_ap": "Cross: not enough AP (%dAP · %s)",
		"ui.tile.cross_need": "Cross: needs a Makeshift Raft (1AP) or Grappling Hook (2AP)",
		"ui.tile.cross_blocked": "Cross: no landing on the far bank",
		"ui.tile.cross_far": "Cross: stand next to the river",
		"ui.tile.cross_button": "Cross (%dAP)",
		"ui.tile.last_seen": "%s last seen here. May have moved",
		"ui.tile.enemy_searching": "Searching where it lost you or heard a noise",
		"ui.log.witness": "%d enemies saw you hide and will come to that spot",
		"ui.log.raft_broke": "Used up %s to cross",
		"ui.dev.enemy_cap_min": "Enemy cap, day 1",
		"ui.dev.enemy_cap_max": "Enemy cap, maximum",
		"ui.dev.enemy_spawn_per_turn": "Max spawns per night",
		"ui.dev.move_spawn_pct": "Spawn chance on move (%)",
		"ui.dev.wander_spawn_pct": "Wanderer chance on new tiles (%)",
		"ui.common.close": "Close",
		"ui.top.outdoor": "Air %.1f℃",
		"ui.vital.body_temp.name": "Body Temp",
		"ui.vital.body_temp.desc": "Shifts every night with the outside temperature. Warm clothes, a campfire, shelter or cave keep you warm. At 35℃ or less you lose HP every turn.",
		"ui.end_turn.badge": "END TURN",
		"ui.status.noticed": "Spotted",
		"ui.status.noticed.desc": "An enemy has noticed you or is chasing you",
		"ui.status.hidden": "Hidden",
		"ui.status.hidden.desc": "Cover here keeps zombies from spotting you (enemies that track by scent still can)",
		"ui.status.smoke": "Hidden",
		"ui.status.smoke.desc": "The smoke keeps enemies from finding you this turn",
		"ui.status.camp": "Safe",
		"ui.status.camp.desc": "Raiders leave you alone in the survivor camp, and you fight with an edge",
		"ui.status.shelter": "Safe",
		"ui.status.shelter.desc": "Under a roof you rest well and defend better",
		"ui.end_turn.key_again": "E once more to end the turn",
		"ui.tent.on": "Sleep in tent\nON · %d/%d",
		"ui.tent.off": "Sleep in tent\nOFF · %d/%d",
		"ui.end_turn.float": "Next Day",
		"ui.dev.toggle_on": "Developer mode: On",
		"ui.dev.toggle_off": "Developer mode: Off",
		"ui.dev.panel": "Admin panel",
		"ui.dev.title": "Admin panel",
		"ui.dev.note": "Applied at once and saved on this device. Events and enemies on the map change from newly created tiles on.",
		"ui.dev.reset": "Reset all",
		"ui.dev.sleep_hunger": "Hunger lost per sleep",
		"ui.dev.sleep_thirst": "Thirst lost per sleep",
		"ui.tile.enemy_tip": "Tap to open Enemy Intel",
		"ui.tile.enemy_tip.pc": "Click to open Enemy Intel",
		"ui.settings.bgm": "Music",
		"ui.settings.sfx": "Sound",
		"ui.settings.sound_on": "Sound: On",
		"ui.settings.sound_off": "Sound: Off",
		"ui.settings.motion_full": "Motion: Full",
		"ui.settings.ui_scale": "UI Size",
		"ui.backpack.bag_close": "Close",
		"ui.night.title": "Sleep Safety",
		"ui.night.zone.safe": "Safe zone",
		"ui.night.zone.normal": "Normal zone",
		"ui.night.zone.danger": "Danger zone",
		"ui.night.order": "Checked from the top; the first match (▶) decides",
		"ui.night.enemy.near": "Enemies: right next to you → Danger",
		"ui.night.enemy.none": "Enemies: none seen on adjacent tiles",
		"ui.night.traces.full": "Traces: %d/%d, full → Danger",
		"ui.night.traces.ok": "Traces: %d/%d, danger when full",
		"ui.night.building.safe": "Shelter: %s → Safe",
		"ui.night.building.useless": "Shelter: %s, no help against enemies or full traces",
		"ui.night.building.none": "Shelter: nowhere to sleep here",
		"ui.night.cold.yes": "Cold: %s℃ outside → Danger",
		"ui.night.cold.no": "Cold: %s℃ outside, danger at 4℃ or below",
		"ui.night.cold.blocked": "Cold: %s℃ outside, blocked by shelter",
		"ui.night.terrain.open": "Tile: %s",
		"ui.night.terrain.blocked": "Tile: %s, blocked by shelter",
		"ui.night.result": "Result: %s",
		"ui.night.effect.safe": "Sanity +%d · Well rested for 2 turns (Agility +1, foraging luck +5%%)",
		"ui.night.effect.normal": "No Sanity recovery · No effect the next day",
		"ui.night.effect.danger": "No Sanity recovery · Restless night for 1 turn (Agility -1, foraging luck -10%%)",
		"ui.night.notes": "Good to know",
		"ui.night.notes.desc": "· Enemies move first when you end the turn, so the result can change.\n· Enemies can still enter abandoned houses, tents, and caves. Fighting inside gives Defense +%d.\n· HP recovery does not depend on this check.",
		"ui.first_guide.on": "First steps tips: On",
		"ui.first_guide.off": "First steps tips: Off",
		"ui.first_guide.easy_only": "First steps tips: Easy only",
		"ui.settings.motion_reduced": "Motion: Reduced",
		"ui.combat.miss": "Miss",
		"ui.backpack.craftable": "Craftable",
		"ui.backpack.materials": "Materials (have/need)",
		"ui.backpack.this_tile": "This tile",
		"ui.backpack.short": "Missing",
		"ui.backpack.no_dismantle": "Nothing to dismantle.\nSpears, campfires, torches, winter coats and snares can be dismantled.",
		"ui.backpack.info.category": "Type: %s",
		"ui.backpack.info.count": "Count: %d",
		"ui.backpack.info.durability": "Durability: %d",
		"ui.backpack.info.effect": "Effect: %s",
		"ui.backpack.info.after": "After use: %s",
		"ui.reason.needs_medicine": "Needs medicine",
		"ui.infection.stage_changed": "Infection stage: %s → %s",
		"ui.infection.treated": "Infection %d → %d · held for %d days",
		"ui.infection.latent": "Latent",
		"ui.infection.infected": "Advancing",
		"ui.infection.worse": "Worsening",
		"ui.infection.severe": "Severe",
		"ui.infection.critical": "Critical",
		"ui.poi.house": "Abandoned House",
		"ui.poi.tent": "Camping Tent",
		"ui.poi.supply_post": "Supply Post",
		"ui.vital.hp.name": "HP",
		"ui.vital.hp.desc": "You die at 0. Sleep restores a little, and more for each AP you leave unused. In an emergency, use bandages or a medkit.",
		"ui.vital.hunger.name": "Hunger",
		"ui.vital.hunger.desc": "Drops with actions and at end of turn. At 0 you lose a lot of HP every turn.",
		"ui.vital.thirst.name": "Thirst",
		"ui.vital.thirst.desc": "Drops with actions and at end of turn. At 0 you lose a lot of HP every turn.",
		"ui.vital.stress.name": "Sanity",
		"ui.vital.stress.desc": "Falls in combat and events, and from guilt when you defeat people. Safe sleep and comforts like chocolate restore it. Hitting 0 does not kill you, but your stats drop sharply.",
		"ui.sanity.tier.clear": "Clear mind",
		"ui.sanity.tier.calm": "Calm",
		"ui.sanity.tier.normal": "Neutral",
		"ui.sanity.tier.uneasy": "Uneasy",
		"ui.sanity.tier.anxious": "Severe anxiety",
		"ui.sanity.tier.panic": "Panic",
		"ui.sanity.table": "Stat effects by Sanity",
		"ui.sanity.none": "No change",
		"ui.sanity.sleep": "HP recovery when sleeping %d%%",
		"ui.sanity.changed": "You are now in the %s state (%s)",
		"ui.vital.infection.name": "Infection",
		"ui.vital.infection.desc": "At 30 or more it worsens daily and hurts your rolls; from 70 you lose HP. Treat it with antibiotics or disinfectant.",
		"ui.popover.use_from_bag": "Use from bag",
		"ui.popover.full": "No need to use one right now.",
		"ui.popover.campfire": "Body temp +%.1f℃ · AP %d",
		"ui.top.ap.name": "Action Points",
		"ui.top.ap.desc": "Spent on moving, foraging and entering combat. Fully restored at end of turn.",
		"ui.top.effects": "Effects",
		"ui.top.effects_short": "Effect",
		"ui.top.day": "%d / %d",
		"ui.top.day_endless": "%d",
		"ui.top.temp": "Body %.1f℃ (Air %.1f℃)",
		"ui.phase.morning": "Morning",
		"ui.phase.noon": "Noon",
		"ui.phase.afternoon": "Afternoon",
		"ui.phase.dusk": "Dusk",
		"ui.traces.title": "Traces",
		"ui.traces.now": "Now %d / %d · %s",
		"ui.traces.hud": "Traces %d/%d %s",
		"ui.traces.hud.low": "Low",
		"ui.traces.hud.caution": "Alert",
		"ui.traces.hud.high": "High",
		"ui.traces.level.low": "Low",
		"ui.traces.level.caution": "Alert",
		"ui.traces.level.high": "High",
		"ui.traces.low.desc": "You have left almost no traces.",
		"ui.traces.caution.desc": "You have left traces where you went.",
		"ui.traces.high.desc": "Raiders may follow the traces you left.",
		"ui.traces.gain": "Traces +%d",
		"ui.traces.causes": "What leaves traces",
		"ui.traces.causes.forage": "· Foraging on this tile: +%d",
		"ui.traces.causes.no_forage": "· Foraging: ruins +%d, city +%d (none outdoors)",
		"ui.traces.causes.other": "· Special site search +%d · Fast road travel +%d · Gunless hunting +%d",
		"ui.traces.effects": "When traces build up",
		"ui.traces.effects.limit": "They add up. At %d, raiders may appear out of sight and follow you.",
		"ui.traces.effects.follow": "· From %d, raiders within %d tiles follow you even if you hide.",
		"ui.traces.effects.half": "· From %d, enemies appear more often as you move. Sleeping at the limit is risky. Zombies never follow traces.",
		"ui.traces.lower": "How to lower them",
		"ui.traces.lower.desc": "-%d at the end of each turn. A finished fight resets them to 0, fleeing lowers them partly, and covering your tracks after a fight gives -%d.",
		"ui.traces.log.followed": "A raider is following your traces: %s, %d tiles away",
		"ui.traces.log.not_followed": "You left many traces, but nothing is following you yet",
		"ui.noise.title": "Noise does not build up",
		"ui.noise.rule": "· Decided once, the moment it happens. Nearby enemies come to that tile, and zombies may appear depending on the level.",
		"ui.noise.levels": "· Level 1, a small sound: %d%%\n· Level 2, a loud sound: %d%%\n· Level 3, a huge sound: they always come",
		"ui.noise.wake": "· In forests and ruins, sleeping zombies may wake, even on tiles you can see.",
		"ui.noise.sizes.gun": "· Guns: pistol level %d, rifle level %d, shotgun level %d",
		"ui.noise.sizes.other": "· Deep search: level %d (hospital, military base, scavenger village: level %d) · Radio tower: level %d",
		"ui.noise.sizes.accident": "· Accidents: searching or moving in ruins and cities (%d%%), any level from 1 to 3",
		"ui.noise.size": "Noise level %d",
		"ui.noise.heard": "within %d tiles, %d enemy groups are coming to that tile",
		"ui.noise.swarm_title": "The dead are coming!",
		"ui.noise.swarm_count": "%d zombies heard you and are closing in from all sides",
		"ui.noise.woken": "%d of them woke up in nearby forests or ruins",
		"ui.noise.unheard": "no enemy heard it",
		"ui.noise.log.gun": "The gunshot carried far (noise level %d)",
		"ui.noise.cause.gun": "Gunshot",
		"ui.noise.cause.hunt": "Hunting shot",
		"ui.noise.cause.forage": "Something collapsed as you searched",
		"ui.noise.cause.move": "You made a sound while walking",
		"ui.noise.cause.deep_search": "Deep search",
		"ui.noise.cause.radio": "Radio tower",
		"ui.noise.cause.flare": "Signal flare",
		"ui.noise.cause.item": "Music",
		"ui.noise.cause.event": "A noisy act",
		"ui.action.forage": "Forage",
		"ui.action.short.forage": "Forage",
		"ui.action.short.collect_water": "Get water",
		"ui.action.short.campfire": "Campfire",
		"ui.action.short.warm_up": "Fire Rest",
		"ui.action.short.cook_meat": "Cook",
		"ui.action.short.boil_water": "Boil",
		"ui.action.short.trap": "Set trap",
		"ui.action.short.trap_pick": "Take trap",
		"ui.action.short.burn_nest": "Burn nest",
		"ui.action.short.overtime": "Push on",
		"ui.action.short.trade": "Barter",
		"ui.action.short.deep_search": "Search",
		"ui.action.short.scout": "Scout",
		"ui.action.short.radio": "Radio",
		"ui.action.short.research": "Research",
		"ui.action.short.cross": "Cross",
		"ui.action.desc.forage": "Look for supplies on this tile. Each search leaves less to find, and you leave traces in ruins and cities.",
		"ui.action.desc.collect_water": "Fill an empty bottle near a river or well. River water is safer after boiling or purifying.",
		"ui.action.desc.campfire": "Light a fire with branches and warm up. Sleeping beside it is less cold, and you can cook meat or boil water there.",
		"ui.action.desc.warm_up": "Once a day, watch the fire to restore a little Sanity and warmth.",
		"ui.action.desc.cook_meat": "Cook raw meat over the fire so it is safe to eat.",
		"ui.action.desc.boil_water": "Boil dirty water to make it safe to drink.",
		"ui.action.desc.trap": "Set a trap on this tile. An enemy that steps on it is hurt. Some enemies notice traps and go around.",
		"ui.action.desc.trap_pick": "Pick up your trap and put it back in the bag.",
		"ui.action.desc.burn_nest": "Burn the zombie nest with a torch. No more zombies come from it and the area gets safer.",
		"ui.action.desc.overtime": "Spend HP to gain 1 extra AP, even if you still have AP left. Each use in a row costs more HP.",
		"ui.action.desc.trade": "Swap items with the people on this tile.",
		"ui.action.desc.deep_search": "Search the whole building for many items. It works once per place and makes noise.",
		"ui.action.desc.scout": "Pinpoint a landmark from a hill or lookout, or scout a forest tile to extend vision to 2 tiles while here.",
		"ui.action.desc.radio": "Switch on the tower to reveal a wide area of the map. It works once and makes noise.",
		"ui.action.desc.research": "Work on a vaccine in the lab. You can open it to see what is missing even without the materials.",
		"ui.action.desc.research.pc": "Work on a vaccine in the lab. Click to see what is missing even without the materials.",
		"ui.action.desc.cross": "Use up a tool to cross the river beside you. Pick a tile on the far bank first to land there.",
		"ui.action_info.title": "About This Action",
		"ui.action_info.back": "Back to Tile",
		"ui.action_info.cost": "Cost: %s",
		"ui.action_info.ready": "You can do this now",
		"ui.action_info.blocked": "Not possible now: %s",
		"ui.action.wash": "Wash",
		"ui.action.collect_water": "Collect Water",
		"ui.action.campfire": "Set Campfire",
		"ui.action.overtime": "Push On",
		"ui.action.overtime_cost": "HP -%d",
		"ui.action.campfire_matches": "Set Campfire (matches)",
		"ui.action.overtime_done": "+1 AP (HP -%d)",
		"ui.action.warm_up": "Stare at Fire",
		"ui.action.warm_up_done": "Fire rest: Sanity +%d · body %.1f℃ (AP-%d)",
		"ui.action.cook_meat": "Cook Meat",
		"ui.action.boil_water": "Boil Water",
		"ui.action.made": "Made %s",
		"ui.backpack.execute.campfire": "Set Campfire",
		"ui.action.ap_cost": "%d AP",
		"ui.action.gained": "Got %s (AP-%d)",
		"ui.action.wash_done": "Infection %d→%d (AP-%d)",
		"ui.action.campfire_done": "Body temp %.1f→%.1f℃ (AP-%d)",
		"ui.reason.ok": "Ready",
		"ui.reason.not_near_water": "No river or well here",
		"ui.reason.missing_empty_bottle": "No empty bottle",
		"ui.reason.body_warm": "Already warm",
		"ui.reason.fire_present": "Fire already lit",
		"ui.reason.missing_raw_meat": "Need raw meat",
		"ui.reason.missing_polluted_water": "Need polluted water",
		"ui.reason.missing_campfire": "2 branches, or matches + branch",
		"ui.reason.ap_full": "AP is full",
		"ui.reason.overtime_used": "Can't push on again this turn",
		"ui.reason.overtime_tool_belt": "Can't push on while wearing the tool belt",
		"ui.reason.overtime_low_hp": "Not enough HP",
		"ui.reason.insufficient_ap": "Not enough AP",
		"ui.reason.missing_hex_grid": "No map",
		"ui.reason.missing_foraging_system": "No map",
		"ui.reason.player_dead": "Run ended",
		"ui.reason.already_victory": "Run ended",
		"ui.reason.pending_map_event": "Resolve the event first",
		"ui.reason.in_combat": "In combat",
		"ui.reason.not_forageable": "Nothing to forage",
		"ui.reason.tile_depleted": "Depleted tile",
		"ui.reason.camp_tile": "No foraging in camp",
		"ui.reason.not_scout_terrain": "Scout only from hills or lookouts",
		"ui.reason.already_scouted": "Already scouted here",
		"ui.reason.no_scout_target": "No undiscovered target in range",
		"ui.reason.sanity_full": "Sanity is already full",
		"ui.reason.fire_rested": "Fire rest is once a day",
		"ui.reason.nothing_found": "Found nothing",
		"ui.reason.not_on_tile": "Not on this tile",
		"ui.reason.out_of_bounds": "Out of bounds",
		"ui.reason.inventory_full": "Backpack full",
		"ui.reason.add_card_failed": "Backpack full",
		"ui.terrain.outdoor": "Outdoors",
		"ui.terrain.plain": "Plains",
		"ui.terrain.forest": "Forest",
		"ui.terrain.hill": "Hill",
		"ui.terrain.mountain": "Mountain",
		"ui.terrain.water": "River",
		"ui.terrain.river": "River",
		"ui.terrain.marsh": "Swamp",
		"ui.terrain.ruins": "Ruins",
		"ui.terrain.farmland": "Farmland",
		"ui.terrain.wasteland": "Wasteland",
		"ui.mode.normal": "Mode: Normal",
		"ui.mode.ironman": "Mode: Ironman",
		"ui.mode.normal_desc": "Auto-save on sleep · return to sleep spot on load",
		"ui.mode.ironman_desc": "Auto-save after every action/event",
		"ui.mode.switched": "Save mode switched: %s (%s)",
		"ui.autosave.sleep": "Sleep autosave complete (%d,%d)",
		"ui.autosave.ironman": "Ironman autosave (%s · %d,%d)",
		"ui.load.coord_restored": "Returned to (%d,%d)",
		"ui.summary.mode": "Save Mode: %s",
		"ui.summary.encounters": "Encounters: Survivors %d · Zombies %d · Raiders %d",
		"ui.summary.actions": "Actions: Attacks %d · Flees %d · Food %d · Water %d",
		"ui.warning.event_locked": "Actions locked until event resolved",
		"ui.noise_event.title": "The Dead Are Coming",
		"ui.noise_event.desc": "The noise you made is drawing zombies from every side. Hesitate and you will be surrounded.",
		"ui.move_noise.title": "Noise on the Move (Level %d)",
		"ui.move_noise.1": "You stepped on a dry branch and made a small sound.",
		"ui.move_noise.2": "You kicked a pile of empty cans and made a loud clatter.",
		"ui.move_noise.3": "A stack of metal sheets collapsed with a huge crash.",
		"ui.move_noise.heard": "Within %d tiles, %d enemy groups heard it and are coming to this tile. Get away quickly.",
		"ui.move_noise.quiet": "You listen closely, but nothing seems to be coming.",
		"ui.move_noise.go": "Look around and move on",
		"ui.traces_event.title": "Raiders on Your Trail",
		"ui.traces_event.desc": "A raider is following the traces you left.",
		"ui.noise_event.safe": "Extinguish Fire & Hide",
		"ui.noise_event.risky": "Brace & Wait",
		"ui.backpack.title": "Backpack Inventory",
		"ui.backpack.tab.use": "Use",
		"ui.backpack.tab.craft": "Craft",
		"ui.backpack.tab.dismantle": "Dismantle",
		"ui.backpack.execute.use": "Use Selected",
		"ui.backpack.execute.craft": "Craft (Guaranteed)",
		"ui.backpack.execute.dismantle": "Dismantle (Guaranteed)",
		"ui.backpack.preview.header": "Result Preview (Guaranteed)",
		"ui.backpack.preview.empty": "Select a card or recipe.",
		"ui.backpack.preview.durability_inherit": "Core durability inherited: %d",
		"ui.backpack.preview.limit_warn": "[!] After: %d/%d slots (Move blocked)",
	},
	"ja": {
		"ui.guide.locked": "まだ体験していない特徴",
		"ui.combat.flee_robbed": "成功率 %d%%（アイテム1個を失う）",
		"ui.log.high_ground": "丘を先に取ったため最初の攻撃が +%d になります",
		"ui.log.robbed": "略奪者に%sを奪われました",
		"ui.combat.durability": "耐久 %d/%d",
		"ui.combat.weapon_wear": "%s 耐久 -%d（残り %d/%d）",
		"ui.combat.weapon_broken": "%s 壊れた（耐久 -%d）",
		"ui.tile.enemy_hunting": "装甲追跡者に見つかった: 最後まで追ってくる",
		"ui.log.ruins_ambush": "廃墟に潜んでいたゾンビが襲ってきます",
		"ui.log.trap_smashed": "感染した巨漢が罠を壊しました",
		"ui.guide.enemies": "敵",
		"ui.guide.tiles": "タイル",
		"ui.guide.all": "すべて",
		"ui.guide.traits": "特徴",
		"ui.guide.drops": "ここで採集できるもの",
		"ui.guide.tile_count": "地形 %d種",
		"ui.guide.move": "移動",
		"ui.guide.blocked": "通行不可",
		"ui.guide.cover": "隠れる",
		"ui.guide.yes": "可能",
		"ui.guide.no": "不可",
		"ui.guide.sight": "このマスの視界",
		"ui.guide.normal": "普通",
		"ui.guide.forage": "採集",
		"ui.guide.forage_cost": "AP %d · 痕跡 %d",
		"ui.guide.no_drops": "なし",
		"ui.guide.items": "アイテム",
		"ui.guide.item_count": "アイテム %d種",
		"ui.guide.stack": "1枠に",
		"ui.guide.stack_value": "最大%d個",
		"ui.guide.ammo": "弾薬",
		"ui.guide.charges": "使える回数",
		"ui.guide.durability": "耐久度",
		"ui.guide.effect": "効果",
		"ui.guide.recipe": "クラフト材料",
		"ui.guide.needs_fire": "焚き火が必要",
		"ui.guide.sources": "入手方法",
		"ui.guide.no_source": "今は入手できません",
		"ui.guide.used_for": "この材料で作れるもの",
		"ui.guide.unknown_place": "まだ見つけていない場所",
		"ui.guide.way.start": "最初から持っている",
		"ui.guide.way.forage": "採集",
		"ui.guide.way.site": "施設",
		"ui.guide.way.special": "特殊タイル",
		"ui.guide.way.deep": "徹底捜索",
		"ui.guide.way.water": "空のボトルで川の水をくむ",
		"ui.guide.way.hunt": "狩り",
		"ui.guide.way.enemy": "撃破報酬",
		"ui.guide.way.event": "マップイベント",
		"ui.guide.way.trade": "交換",
		"ui.guide.way.nest": "ゾンビの巣を燃やした報酬",
		"ui.guide.way.dismantle": "分解",
		"ui.sleep.attackers": "%s ほか%d体",
		"ui.stat_source.equipment": "装備",
		"ui.stat_source.relic": "遺物",
		"ui.stat_source.effect": "効果",
		"ui.stat_source.condition": "状態異常",
		"ui.stat_source.cap": "補正上限で調整",
		"ui.growth.progress": "成長 +%d（最大 +%d）· 経験 %d/%d · 今日 %d/%d",
		"ui.growth.max": "成長 +%d · この難易度の最大値",
		"ui.growth.up": "%s %d → %d",
		"ui.growth.check": "%s判定: 成功 +%d · 失敗 +%d",
		"ui.growth.title": "行動で能力が上がりました",
		"ui.stat_source.base": "基本%d · 補正%s",
		"ui.stat_use.strength": "筋力は攻撃力とカード上限を上げます。",
		"ui.stat_use.agility": "敏捷は先攻・回避・逃走に使います。",
		"ui.stat_use.investigation": "調査は探索運と捜索判定を上げます。",
		"ui.stat_use.medicine": "医術は医療イベントの判定に使います。",
		"ui.stat_use.finesse": "器用さは罠の解除と探索運に使います。",
		"ui.stat_use.willpower": "意志は精神力を試す判定に使います。",
		"ui.derived.base": "基本",
		"ui.derived.attack_die": "合計%d + ダイス1~6 = %d~%d",
		"ui.derived.attack_bag_weapon": "バッグの武器 +%d (戦闘のみ)",
		"ui.derived.attack_unarmed": "素手です。武器を装備すると上がります。",
		"ui.derived.attack_note": "合計から敵の防御を引いた分のダメージを与えます。",
		"ui.derived.shelter": "拠点確保",
		"ui.derived.defense_note": "敵から受けるダメージをこの分減らします。",
		"ui.derived.luck_note": "採集で良い物が出る確率に加わります。",
		"ui.derived.flee_note": "実際の逃走は敵の敏捷によって変わります。",
		"ui.backpack.execute.trap": "罠を設置",
		"ui.action.trap": "罠を設置",
		"ui.action.trap_pick": "罠を回収",
		"ui.action.trap_done": "残り%d回",
		"ui.reason.no_trap": "罠なし",
		"ui.reason.trap_present": "設置済み",
		"ui.log.trap_placed": "罠を設置しました (残り%d回)。ゾンビや野犬をおびき寄せましょう",
		"ui.log.trap_picked": "罠を回収しました (残り%d回)",
		"ui.log.trap_far": "遠くで罠が閉じる音がします",
		"ui.log.trap_killed": "%sが罠にかかって倒れました",
		"ui.log.trap_hit": "%sが罠を踏んで%dダメージ (HP %d/%d)",
		"ui.log.trap_broke": "罠が壊れました",
		"ui.log.sunk": "%sが沼に完全に沈みました",
		"ui.tile.trap": "罠: 残り%d回 · ゾンビ・野犬に%dダメージ · 人間は避ける",
		"ui.animal.rabbit": "ウサギ",
		"ui.animal.deer": "シカ",
		"ui.tile.tracks": "%sの足跡: %sへ続く · %d日後に消える",
		"ui.tile.animal": "%sがいる: 入ると狩りができる",
		"ui.tile.caught": "罠にかかった%s: 入ると回収 · %d日後に消える",
		"ui.log.tracks_found": "%sの足跡を発見。%sへ続いています (%d日後に消える)",
		"ui.log.tracks_step": "%sの足跡は%sへ続いています",
		"ui.log.tracks_near": "%sを発見! すぐ隣の%sにいます",
		"ui.log.tracks_faded": "%sの足跡が消えました",
		"ui.log.trap_caught": "%sが罠にかかりました! %sにいます",
		"ui.log.catch_lost": "罠にかかった%sは他の獣に持ち去られました",
		"ui.log.trap_on_trail": "足跡の通り道に罠を設置しました (残り%d回)。この場を離れて一晩待つとかかることがあります",
		"ui.hunt.collect": "獲物を回収",
		"ui.dev.track_pct": "足跡の発見率(%)",
		"ui.dev.add_item": "+ 物を追加",
		"ui.dev.approach": "敵が近づく確率(%)",
		"ui.dev.campfire_ap": "マッチなしで火をおこすAP",
		"ui.dev.cold_ap_drop": "寒波中のAP1ごとの体温低下(℃)",
		"ui.dev.coldwave_first": "最初の寒波が来る日",
		"ui.dev.coldwave_gap": "寒波の間隔(日)",
		"ui.dev.coldwave_nights": "寒波の長さ(日)",
		"ui.dev.coldwave_power_pct": "寒波の強さ(%)",
		"ui.dev.coldwave_last_pct": "最後の寒波の強さ(%)",
		"ui.dev.final_storm_pct": "最終大嵐の強さ(%)",
		"ui.crisis.final_storm": "最終大嵐",
		"ui.crisis.final_storm_warn": "%d日後に最終大嵐が襲来します",
		"ui.crisis.final_storm_active": "最終大嵐 (残り%d夜)",
		"ui.crisis.final_storm_wave": "最終大嵐の中、ゾンビの群れが四方から押し寄せます！",
		"ui.crisis.final_storm_end": "最終大嵐が晴れ、朝日が昇りました！",
		"ui.campfire.fuel_kept": "最終大嵐: %sを1つ投入して焚き火を維持しました",
		"ui.campfire.fuel_out": "燃料が足りず、嵐の中で焚き火が消えました",
		"ui.crisis.lull": "安定期 (残り%d日)",
		"ui.crisis.lull_desc": "危機を越えた整備期間です。夜間の敵出現が半減し、睡眠時の体力回復が+20%上がります。",
		"ui.crisis.lull_log": "安定期開始: %d日間、敵の出現が減り睡眠回復が上がります",
		"ui.forecast.title": "今後7日間の気象・危機予報",
		"ui.forecast.day": "%d日目",
		"ui.newgame.overwrite": "既存のセーブ(%s %d日目)は次の自動セーブで上書きされます。",
		"ui.newgame.overwrite_plain": "既存のセーブは次の自動セーブで上書きされます。",
		"ui.newgame.difficulty_desc": "空腹·渇き x%.1f · 寒さ x%.1f · 痕跡の限度 %d%% · 敵の数 x%.1f · 敵の体力 x%.2f · 敵の攻撃 x%.2f · 装備の発見 x%.1f (+%d) · 0 AP戦闘 HP -%d",
		"ui.newgame.growth": " · %d日目+ x%.2f",
		"ui.forecast.calm": "平穏",
		"ui.forecast.lull": "安定期",
		"ui.forecast.cold": "寒波",
		"ui.forecast.horde": "ゾンビの群れ",
		"ui.forecast.raid": "略奪者の襲撃",
		"ui.forecast.storm": "最終大嵐",
		"ui.forecast.storm_wave": "大嵐・襲撃",
		"ui.forecast.sunrise": "日の出 (生存達成)",
		"ui.dev.daily_temp_drop": "1日の気温低下(℃)",
		"ui.dev.sleep_fire_temp": "焚き火横の睡眠の体温回復(℃)",
		"ui.dev.starve_hp": "空腹・渇き0の時の体力減少",
		"ui.dev.growth_step1": "成長+1に必要な経験",
		"ui.dev.growth_step2": "成長+2に必要な経験",
		"ui.dev.growth_step3": "成長+3に必要な経験",
		"ui.dev.growth_daily_cap": "能力値ごとの1日の経験上限",
		"ui.dev.growth_cap": "能力値の成長上限",
		"ui.dev.growth_cap_combat": "筋力・敏捷の成長上限",
		"ui.dev.trap_damage": "罠のダメージ",
		"ui.dev.horde_hide_pct": "襲来時の隠密成功(%)",
		"ui.dev.horde_trace_pct": "痕跡1ごとの隠密低下(%)",
		"ui.dev.horde_defend_combat_pct": "身構えで戦闘になる確率(%)",
		"ui.dev.horde_defend_hp_pct": "身構え戦闘の敵体力(%)",
		"ui.dev.horde_loot_extra": "身構え勝利の追加戦利品",
		"ui.dev.camp_attack": "キャンプでの攻撃ボーナス",
		"ui.dev.camp_defense": "キャンプでの防御ボーナス",
		"ui.dev.growth_actions": "行動ごとの成長",
		"ui.dev.growth_stat": "上がる能力値",
		"ui.dev.growth_exp": "経験",
		"ui.dev.growth_none": "なし",
		"ui.dev.choice_grow_stat": "選ぶと上がる能力値",
		"ui.dev.choice_grow_exp": "選ぶと得る経験",
		"ui.dev.overtime_hp": "無理をする体力コスト",
		"ui.dev.overtime_hp_step": "続けて無理をした時の追加体力",
		"ui.dev.overtime_per_turn": "1ターンに無理できる回数",
		"ui.dev.golden_chest_pct": "黄金の箱が置かれる確率(%)",
		"ui.dev.cards": "すべて入手",
		"ui.dev.file_save": "ファイル保存",
		"ui.dev.file_open": "ファイルを開く",
		"ui.dev.file_names": "アイテムと能力値の名前",
		"ui.dev.file_name": "項目",
		"ui.dev.file_value": "今の値",
		"ui.dev.file_default": "初期値",
		"ui.dev.file_path": "パス",
		"ui.dev.file_intro": "「今の値」の欄だけを変更し、管理者画面の「ファイルを開く」で読み込んでください。初期値とパスの欄はそのままにしてください。成功率の-1はダイスで決めるという意味です。",
		"ui.dev.file_saved": "管理者画面の値をファイルに保存しました。変更した値は%d個です。",
		"ui.dev.file_error": "ファイルを開けません。別の場所を選んでください。",
		"ui.dev.file_broken": "設定ファイルではないか、途中で切れています。今の値はそのままです。",
		"ui.dev.file_unavailable": "この端末ではファイル選択画面を開けません。コードのコピーと貼り付けを使ってください。",
		"ui.dev.roll_items": "判定を助けるアイテム",
		"ui.dev.roll_mode": "成功の決め方",
		"ui.dev.roll_dice": "ダイス",
		"ui.dev.roll_fixed": "固定確率",
		"ui.dev.roll_stat": "判定に使う能力値",
		"ui.dev.stat_same": "出来事と同じ",
		"ui.dev.stat_auto": "調査と器用さの高い方",
		"ui.dev.success_pct": "成功率(%)",
		"ui.dev.odds": "今の能力値で成功率 %d%%",
		"ui.dev.remove_item": "この場所から外す",
		"ui.dev.removed": "外した物 (押すと戻す)",
		"ui.dev.removed.pc": "外した物 (クリックで戻す)",
		"ui.dev.info_threat": "危険度: %s",
		"ui.dev.info_from": "前の出来事から続く: %s",
		"ui.dev.info_place": "地図に印が出て向かう",
		"ui.dev.info_meet": "歩いていて遭遇する",
		"ui.dev.info_terrain": "出る場所: %s",
		"ui.dev.info_anywhere": "どこにでも出る",
		"ui.dev.info_scenes": "場面 %d種",
		"ui.dev.info_swap": "アイテムが似た物に時々変わる",
		"ui.dev.info_fixed": "どのマスでも同じ",
		"ui.dev.info_forced": "避けられない",
		"ui.dev.info_fail": "失敗すると %s",
		"ui.dev.info_sure": "判定なしで必ず成功",
		"ui.dev.info_trap": "罠があるかもしれない",
		"ui.dev.info_companion": "仲間が加わる",
		"ui.dev.info_trust": "生存者の信頼度 +%d",
		"ui.dev.info_next": "%s日後に続く: %s",
		"ui.dev.info_deep": "特別な建物をくまなく探す時の判定です。成功すると珍しい物を4〜6個手に入れます。",
		"ui.dev.info_hunt": "足跡の先で動物に出会った時の判定です。犬がいるか銃を持つと成功しやすくなります。",
		"ui.dev.copy": "コードをコピー",
		"ui.dev.paste": "コードを貼り付け",
		"ui.dev.paste_confirm": "もう一度押すと適用",
		"ui.dev.paste_confirm.pc": "もう一度クリックで適用",
		"ui.dev.code_copied": "変更した値%d個をコードにしてコピーしました。チャットやメモに貼り付けて保管してください。",
		"ui.dev.code_ready": "読み込む値は%d個です。適用すると、今の変更は消えます。",
		"ui.dev.code_applied": "値%d個を適用しました。",
		"ui.dev.code_skipped": "このバージョンにない値%d個はスキップされます。",
		"ui.dev.code_not_found": "コピーしたコードがありません。WCで始まるコードをコピーしてから、もう一度押してください。",
		"ui.dev.code_not_found.pc": "コピーしたコードがありません。WCで始まるコードをコピーしてから、もう一度クリックしてください。",
		"ui.dev.code_version": "別のバージョンのゲームで作られたコードなので使えません。今の値はそのままです。",
		"ui.dev.code_broken": "コードが途中で切れているか、文字が変わっています。全体をもう一度コピーしてください。今の値はそのままです。",
		"ui.dev.tab_item": "食べ物・薬",
		"ui.dev.sleep_sanity": "安全な睡眠の精神力回復",
		"ui.dev.guilt_sanity": "罪悪感",
		"ui.combat.guilt": "罪悪感: 精神力 -%d（倒した人 %d人）",
		"ui.combat.guilt_none": "遺物のおかげで罪悪感を感じません",
		"ui.log.item_noise": "騒音レベル%d",
		"ui.dev.deep": "深層捜索",
		"ui.dev.enemy_agility": "敏捷",
		"ui.dev.enemy_attack": "攻撃力",
		"ui.dev.enemy_defense": "防御力",
		"ui.dev.enemy_hp": "体力",
		"ui.dev.enemy_reward": "戦利品",
		"ui.dev.enemy_share": "出現比率(%)",
		"ui.dev.event_dc": "判定目標",
		"ui.dev.event_weight": "出現の重み",
		"ui.dev.event_allow_random": "マーカーなしランダム出現",
		"ui.dev.event_random_on": "許可 (マップ + ランダム)",
		"ui.dev.event_random_off": "マップマーカー専用",
		"ui.dev.forage_ap": "採集の行動力",
		"ui.dev.forage_traces": "残る痕跡",
		"ui.dev.hidden_event_pct": "印のないマスの隠れた出来事(%)",
		"ui.dev.event_vary_pct": "同じ出来事の数値の変化幅(%)",
		"ui.dev.items": "使う物",
		"ui.dev.loot_weight": "出現の重み (右は実際の確率)",
		"ui.dev.loot_count": "一度に見つかる個数の確率(%) · それ以外は1個",
		"ui.dev.loot_count_item": "%s %d個",
		"ui.dev.needs": "必要な物",
		"ui.dev.roll_items_info": "持っている物のうち、補正が一番大きい1つだけが加算されます。",
		"ui.dev.add_item_kind": "+ 物や種類を追加",
		"ui.dev.items_mode": "複数ある場合",
		"ui.dev.items_any": "どれか1つ (OR)",
		"ui.dev.items_all": "すべて必要 (AND)",
		"ui.dev.items_any_file": "どれか1つでよい (1 = はい、0 = すべて必要)",
		"ui.dev.kind": "%s（種類）",
		"ui.event.any_use": "この中から使う: %s",
		"ui.event.any_need": "この中のどれかが必要: %s",
		"ui.kind.weapon": "武器",
		"ui.kind.blade": "刃物",
		"ui.kind.firearm": "銃",
		"ui.kind.food": "食べ物",
		"ui.kind.medicine": "薬",
		"ui.kind.luxury": "嗜好品",
		"ui.kind.fire": "火種",
		"ui.kind.light": "明かり",
		"ui.kind.tool": "工具",
		"ui.kind.material": "素材",
		"ui.dev.pool": "この中の一つ",
		"ui.dev.relic": "遺物の確率(%)",
		"ui.dev.reset_confirm": "もう一度押すと初期化",
		"ui.dev.reset_confirm.pc": "もう一度クリックで初期化",
		"ui.dev.survivor_cooldown": "再会までの日数",
		"ui.dev.survivor_dc": "合同捜索の判定目標",
		"ui.dev.survivor_first_day": "生存者に出会う最初の日",
		"ui.dev.survivor_pct": "移動時の遭遇率(%)",
		"ui.dev.tab_ending": "エンディング",
		"ui.dev.tab_enemy": "敵",
		"ui.dev.tab_gear": "装備",
		"ui.dev.gear_hit": "命中から引く値",
		"ui.dev.gear_first_shot": "最初の攻撃ボーナス",
		"ui.dev.gear_splash": "他の敵へのダメージ(%)",
		"ui.dev.gear_reload": "弾薬箱1つの弾数",
		"ui.dev.gear_warmth": "保温(℃)",
		"ui.dev.gear_vision": "視界(マス)",
		"ui.dev.alert_day": "警戒が始まる日",
		"ui.dev.crisis_day": "危機が始まる日",
		"ui.dev.nest_relic_pct": "巣を焼いた時の遺物確率(%)",
		"ui.dev.tab_event": "出来事",
		"ui.dev.tab_loot": "入手品",
		"ui.dev.tab_survival": "生存",
		"ui.dev.tile_event_pct": "地図に見える出来事(マスごと%)",
		"ui.dev.trap": "罠の確率(%)",
		"ui.dev.trust_goal": "生存者合流に必要な信頼度",
		"ui.dev.crisis_interval": "危機の間隔(日)",
		"ui.dev.nest_interval": "巣の間隔(日)",
		"ui.action.trade": "物々交換",
		"ui.trade.accept": "交換する",
		"ui.trade.talk.merchant": "旅の途中では品物がお金だ。気に入った物はあるかい？",
		"ui.trade.talk.camp": "いらっしゃい。余った物があれば交換しましょう。",
		"ui.trade.leaves": "%d日後に出発",
		"ui.trade.restock": "%d日後に新しい品",
		"ui.trade.have": "所持 %d",
		"ui.trade.got": "%sを受け取りました",
		"ui.trade.sold_out": "用意した品はすべて交換しました",
		"ui.trade.pick": "右側から渡す物を一つ選んでください",
		"ui.tile.trader.merchant": "旅の商人: 入ると物々交換 · %d日後に出発",
		"ui.tile.trader.camp": "生存者キャンプ: 物々交換、焚き火、安全な寝床 · %d日後に新しい品",
		"ui.reason.no_trader": "交換する相手がいない",
		"ui.reason.trade_done": "交換済み",
		"ui.reason.relic_owned": "すでに持っている遺物です",
		"ui.reason.trade_short": "品物が足りません",
		"ui.action.burn_nest": "巣を燃やす",
		"ui.action.burn_nest_done": "巣を除去 (AP-%d)",
		"ui.reason.missing_torch": "たいまつが必要",
		"ui.reason.no_nest": "巣がない",
		"ui.action.deep_search": "徹底捜索",
		"ui.action.scout": "偵察",
		"ui.action.scout_done": "%sへ約%dマスに%sを確認",
		"ui.action.scout_forest_done": "森を偵察完了：このマスで視界2マスを確保（AP-%d）",
		"ui.action.deep_search_done": "カード%d枚を発見 (AP-%d)",
		"ui.action.radio": "通信塔を起動",
		"ui.action.radio_done": "周囲が見えます (AP-%d)",
		"ui.action.research": "研究を進める",
		"ui.reason.deep_searched": "捜索済み",
		"ui.reason.not_deep_searchable": "捜索できない",
		"ui.reason.radio_used": "起動済み",
		"ui.reason.no_radio_tower": "通信塔ではない",
		"ui.reason.no_lab": "研究所ではない",
		"ui.reason.nothing_to_reload": "装填する銃がない",
		"ui.item.ammo": "残弾 %d/%d",
		"ui.item.no_ammo": "弾切れ",
		"ui.combat.gun_used": "%s 弾薬 -%d (残弾 %d/%d)",
		"ui.combat.gun_empty": "%s 弾薬 -%d・弾切れ (%d/%d)",
		"ui.combat.log_splash": "散弾 → %s: ダメージ%d",
		"ui.backpack.execute.reload": "銃を装填",
		"ui.first_guide.title": "はじめの案内・%s",
		"ui.first_guide.close": "この案内を閉じる",
		"ui.first_guide.move": "移動",
		"ui.first_guide.move.desc": "オレンジの枠内のマスを押すと道が見え、同じマスをもう一度押すとそこへ進みます。移動すると行動力(AP)が減ります。",
		"ui.first_guide.move.desc.pc": "オレンジの枠内のマスをクリックすると道が見え、同じマスをもう一度クリックするとそこへ進みます。移動すると行動力(AP)が減ります。",
		"ui.first_guide.forage": "採集",
		"ui.first_guide.forage.desc": "下の「採集」を押すと、今いるマスで物を探します。行動力を消費し、廃墟と都市では痕跡も残ります。！を押すと説明が出ます。",
		"ui.first_guide.forage.desc.pc": "下の「採集」をクリックすると、今いるマスで物を探します。行動力を消費し、廃墟と都市では痕跡も残ります。！をクリックすると説明が出ます。キー操作: 行動 1~9、バッグ I",
		"ui.first_guide.items": "アイテムをすぐ使う",
		"ui.first_guide.items.desc": "上の体力や渇きなどの数値を押すと、それを回復するバッグの中のアイテムが出ます。アイテムを押すと、バッグを開かずにすぐ使えます。",
		"ui.first_guide.items.desc.pc": "上の体力や渇きなどの数値をクリックすると、それを回復するバッグの中のアイテムが出ます。アイテムをクリックすると、バッグを開かずにすぐ使えます。",
		"ui.first_guide.traces": "痕跡と騒音",
		"ui.first_guide.traces.desc": "探した場所には痕跡がたまり、多くなると敵が追ってきます。銃声など大きな音はたまりませんが、すぐにそのマスへ敵を呼びます。左上の痕跡を押してみてください。",
		"ui.first_guide.traces.desc.pc": "探した場所には痕跡がたまり、多くなると敵が追ってきます。銃声など大きな音はたまりませんが、すぐにそのマスへ敵を呼びます。左上の痕跡をクリックしてみてください。",
		"ui.first_guide.enemy": "敵と戦闘",
		"ui.first_guide.enemy.desc": "霧マスの赤い波紋(((は視界外から近づく敵の物音です。赤い矢印は敵の次の一手やゾンビの群れの方向、黄色い矢印は偵察で見つけた施設の方向を示します。敵のマスに入ると戦闘になります。",
		"ui.first_guide.fight": "戦闘",
		"ui.first_guide.fight.desc": "「攻撃」を押すとダイスを振ります。命中率はボタンに出ます。敵の下の文字は敵の次の行動です。危ないときは「逃走」を選びましょう。",
		"ui.first_guide.fight.desc.pc": "「攻撃」をクリックするとダイスを振ります。命中率はボタンに出ます。敵の下の文字は敵の次の行動です。危ないときは「逃走」を選びましょう。",
		"ui.discovery.title": "新しい場所を見つけました",
		"ui.discovery.goto": "発見場所を見る",
		"ui.tile.deep_ready": "徹底捜索: 可能 (%dAP · 騒音レベル%d)",
		"ui.tile.deep_done": "徹底捜索: 済み",
		"ui.tile.research": "ワクチンの材料: %s",
		"ui.tile.trace.footprints": "兆し: 足跡。近くに敵がいます",
		"ui.tile.trace.skull": "兆し: 髑髏の標識。スカベンジャーの村です",
		"ui.tile.trace.contamination": "兆し: 汚染。完全汚染地帯です",
		"ui.guide.category": "分類",
		"ui.guide.risk": "危険度",
		"ui.guide.special_forage": "%d回・AP %d・痕跡 %d",
		"ui.guide.deep_search_cost": "AP %d · 騒音レベル%d",
		"ui.tile.nest": "ゾンビの巣: %d日後にゾンビが出現 · このマスでたいまつ1本と%dAPで燃やす",
		"ui.sleep.goal.nest": "%s %dマス先のゾンビの巣をたいまつで燃やす",
		"ui.tile.enemy_hurt": "負傷した%s: HP %d/%d",
		"ui.tile.enemy_stuck": "沼にはまったゾンビ: %dターン後に沈む",
		"ui.dock.menu": "メニュー",
		"ui.dock.bag": "バッグ",
		"ui.tile_info.title": "選択中のタイル",
		"ui.log.close": "閉じる ▲",
		"ui.log.expand": "開く ▼",
		"ui.end.retry": "やり直す",
		"ui.end.new_run": "新しい周回",
		"ui.end.survival_clear": "生存成功！",
		"ui.combat.log": "戦闘記録",
		"ui.combat.roll_need": "平均ダメージ %d",
		"ui.combat.taken": "被ダメージ %d",
		"ui.combat.log_turn": "%dターン",
		"ui.combat.log_empty": "まだ攻撃のやり取りはありません。",
		"ui.combat.log_item": "%sを使用",
		"ui.combat.log_flee_ok": "自分: 逃走成功 (%d 対 %d)",
		"ui.combat.log_flee_fail": "自分: 逃走失敗 (%d 対 %d)",
		"ui.combat.log_guard": "%s: 防御態勢",
		"ui.combat.log_my_miss": "自分 → %s: ミス (%d 対 %d)",
		"ui.combat.log_foe_miss": "%s → 自分: ミス (%d 対 %d)",
		"ui.combat.log_foe_hit": "%s → 自分: ダメージ %d (%d 対 %d)",
		"ui.combat.log_my_kill": "自分 → %s: ダメージ %d、撃破 (%d 対 %d)",
		"ui.combat.log_my_hit": "自分 → %s: ダメージ %d (%d 対 %d)",
		"ui.combat.ambush": "敵の奇襲！戦わなければターンが終わりません。",
		"ui.combat.intel": "敵情報",
		"ui.combat.attack_dmg": "ダメージ %d-%d",
		"ui.combat.attack_hit": "命中率 %d%%",
		"ui.combat.no_item": "使えるアイテムなし",
		"ui.combat.dealt": "与ダメージ %d",
		"ui.combat.versus": "対",
		"ui.combat.me": "自分",
		"ui.combat.rerolled": "振り直し",
		"ui.combat.focus": "集中 +%d\nAP %d",
		"ui.combat.focus_on": "集中中\n次の判定 +%d",
		"ui.combat.reroll_idle": "振り直し\nAP %d",
		"ui.combat.reroll": "振り直し\nAP %d · %d%%",
		"ui.combat.log_focus": "集中: 次の判定 +%d",
		"ui.combat.log_reroll": "APを使って振り直し",
		"ui.combat.defend": "防御",
		"ui.combat.defend_sub": "被ダメ半減・反撃",
		"ui.combat.defend_result": "防御態勢・被ダメ半減・次の攻撃に反撃",
		"ui.combat.log_defend": "自分: 防御態勢 (被ダメ半減、次の攻撃命中+1・威力+2)",
		"ui.combat.mod_counter": "反撃",
		"ui.combat.interrupted": "予告阻止",
		"ui.combat.interrupted_badge": "予告阻止！",
		"ui.combat.log_interrupt": "%sの%s予告を阻止しました！",
		"ui.combat.damage_detail": "ダイス %d · 攻撃力 %s · 防御 %s",
		"ui.combat.mod_none": "補正なし",
		"ui.combat.mod_base": "基本",
		"ui.combat.mod_strength": "筋力",
		"ui.combat.mod_agility": "敏捷",
		"ui.combat.mod_attack": "攻撃力",
		"ui.combat.mod_high_ground": "丘",
		"ui.combat.mod_first_shot": "初撃",
		"ui.combat.mod_focus": "集中",
		"ui.combat.mod_heavy_weapon": "重い武器",
		"ui.combat.mod_guard": "防御態勢",
		"ui.combat.mod_pack": "群れ",
		"ui.combat.mod_surround": "包囲",
		"ui.combat.mod_heavy_strike": "強打",
		"ui.combat.mod_bite": "噛みつき",
		"ui.combat.mod_foe_speed": "相手の速さ",
		"ui.combat.mod_retreat": "逃走中",
		"ui.combat.mod_relic": "遺物",
		"ui.combat.mod_disguise": "腐臭",
		"ui.combat.guide": "戦い方",
		"ui.combat.guide_hit_title": "命中",
		"ui.combat.guide_hit": "自分のダイスと補正の合計が相手の合計以上なら命中します。敵の攻撃も同じです。",
		"ui.combat.guide_damage_title": "ダメージ",
		"ui.combat.guide_damage": "もう一度ダイスを振り、攻撃力を足して相手の防御を引きます。命中すれば最低1は入ります。",
		"ui.combat.guide_order_title": "順番",
		"ui.combat.guide_order": "自分の敏捷が選んだ敵より低いと敵が先に攻撃します。生きている敵は毎ターン全員動きます。",
		"ui.combat.guide_intent_title": "敵の予告",
		"ui.combat.guide_intent": "強打: 命中 -1、ダメージ +2。噛みつき: 命中 +1、ダメージ +1。防御態勢: 攻撃せず、回避 +1、防御 +2。",
		"ui.combat.guide_surround": "包囲: 生きている敵が2体以上なら、1体増えるごとに全員の攻撃 +1(最大 +%d)。",
		"ui.combat.guide_relentless": "ゾンビと巨漢は防御態勢をとりません。",
		"ui.combat.guide_ap_title": "APの使い方",
		"ui.combat.guide_focus": "集中: AP %dで次の判定1回に +%d。攻撃ならダメージも上がります。",
		"ui.combat.guide_reroll": "振り直し: 外れた攻撃や失敗した逃走をAP %dでもう一度振ります。敵は再び動きません。",
		"ui.combat.guide_flee_title": "逃走と開始コスト",
		"ui.combat.guide_flee": "逃走は敏捷で競い、失敗すると敵が攻撃します。戦闘を仕掛けるとAPを1使い、なければ体力が%d減ります。敵から仕掛けられた戦闘はコストがかかりません。",
		"ui.combat.more_foes": "他%d体の攻撃: ダメージ%d",
		"ui.combat.row_defense": "防御",
		"ui.combat.row_guard": "防御態勢",
		"ui.combat.row_hurt": "被弾 %d",
		"ui.combat.row_dodged": "回避",
		"ui.combat.quick_title": "すぐ使うアイテムを選択 (AP 0)",
		"ui.combat.attack": "攻撃 (ダイス)",
		"ui.combat.flee": "逃走 (ダイス)",
		"ui.combat.use_item": "アイテム使用 (%d)",
		"ui.combat.item_sub": "AP 0・即使用",
		"ui.combat.close": "↩  戦闘を終える",
		"ui.combat.target": "対象",
		"ui.combat.click_target": "タップで指定",
		"ui.combat.click_target.pc": "クリックで指定",
		"ui.combat.defeated": "撃破",
		"ui.combat.in_use": "使用中",
		"ui.combat.flee_bonus": "逃走 +%d%%",
		"ui.combat.hp_bonus": "体力 +%d",
		"ui.combat.held_weapon": "所持武器",
		"ui.combat.unarmed": "素手",
		"ui.combat.turn": "%dターン",
		"ui.combat.victory": "勝利！",
		"ui.combat.defeat": "敗北",
		"ui.combat.title": "戦闘: %s · %s",
		"ui.combat.survivor": "生存者",
		"ui.combat.modifier": "現在の攻撃補正",
		"ui.combat.flee_sub": "成功率 %d%% (隣のマスへ後退)",
		"ui.combat.entry_hp": "戦闘開始 (AP不足 HP -%d)",
		"ui.combat.entry_ap": "戦闘開始 (AP -%d)",
		"ui.combat.pick_action": "攻撃・アイテム・逃走から選んでください。(AP 0)",
		"ui.combat.over": "戦闘終了",
		"ui.combat.your_turn": "自分の番",
		"ui.combat.turn_order": "行動順: %s",
		"ui.combat.intent_heavy_strike": "強打の予告 (ダメージ+2)",
		"ui.combat.intent_bite": "噛みつきの予告 (命中+1)",
		"ui.combat.intent_guard": "防御の予告",
		"ui.combat.intent_strike": "攻撃の予告",
		"ui.loot.sub": "探索完了・バッグに入れる物を選択",
		"ui.loot.found": "見つけた物",
		"ui.loot.capacity": "バッグ",
		"ui.loot.skip": "スキップ",
		"ui.loot.take_all": "🎒  すべてバッグへ",
		"ui.loot.cards": "%d / %d枠",
		"ui.loot.selected": "選択中",
		"ui.loot.title": "戦利品・%s",
		"ui.loot.selected_name": "選択: %s",
		"ui.loot.after": "バッグ: %d → %d / %d枠",
		"ui.loot.over": "[!] 上限超過 (%d → %d / %d枠)・すべて入りますが、減らすまで移動できません",
		"ui.maintenance.title": "戦闘後の整備 (1つ選択・AP 0)",
		"ui.maintenance.sub": "バッグの枠を使わず、すぐに反映されます",
		"ui.maintenance.choose": "選択",
		"ui.maintenance.tap": "整備を1つ選択",
		"ui.maintenance.cover_tracks": "痕跡を消す",
		"ui.maintenance.first_aid": "応急手当",
		"ui.maintenance.salvage": "装備の回収・分解",
		"ui.maintenance.cover_tracks.desc": "痕跡 -%d・追跡をまく・夜襲 -%d%%",
		"ui.maintenance.first_aid.desc": "体力 +%d",
		"ui.maintenance.salvage.repair": "%sの耐久度 +%d (%d/%d)",
		"ui.maintenance.salvage.material": "%s +1",
		"ui.maintenance.magnet": "装備の耐久 +%d",
		"ui.maintenance.bag_full": "バッグがいっぱいで素材を入れられませんでした",
		"ui.intel.title": "サバイバル図鑑",
		"ui.intel.met": "変異体と怪物 (%d種に遭遇)",
		"ui.intel.stat_move": "移動",
		"ui.intel.stat_atk": "攻撃",
		"ui.intel.stat_def": "防御・敏捷",
		"ui.intel.stat_flee": "逃走補正",
		"ui.intel.stat_record": "遭遇記録・精神力",
		"ui.intel.move": "1ターンに%dマス",
		"ui.intel.close": "↩  戻る",
		"ui.save.title": "セーブ・ロード",
		"ui.save.load": "ロード",
		"ui.save.delete": "削除",
		"ui.save.random": "ランダム",
		"ui.save.seed": "ワールドシード",
		"ui.save.auto_title": "オートセーブ・%d日目・%s",
		"ui.save.auto_empty": "オートセーブ・空き",
		"ui.save.slot_title": "スロット %d・%d日目・%s",
		"ui.save.slot_empty": "スロット %d・空き",
		"ui.save.at_shelter": "拠点シェルター",
		"ui.save.outdoors": "野外",
		"ui.save.overwrite": "上書き",
		"ui.save.new": "新規保存",
		"ui.save.none": "セーブデータがありません。",
		"ui.save.just_now": "たった今",
		"ui.save.meta": "体力 %d/%d・食料 %d・水分 %d・精神力 %d・カード %d枚\n保存 %s・シード %s",
		"ui.save.relics": "遺物: %s",
		"ui.common.none": "なし",
		"ui.title.new": "ニューゲーム",
		"ui.title.new_sub": "1日目から始める",
		"ui.title.continue": "続きから",
		"ui.title.continue_sub": "オートセーブを読み込む",
		"ui.title.records": "生存記録",
		"ui.title.records_sub": "過去の周回とエンディング",
		"ui.title.settings": "設定",
		"ui.title.settings_sub": "サウンド・言語・ルール",
		"ui.title.quit": "終了",
		"ui.title.quit_sub": "ゲームを終える",
		"ui.title.tagline": "卓上サバイバル記",
		"ui.title.latest": "最近の記録",
		"ui.title.records_title": "🏅 生存記録",
		"ui.title.settings_title": "⚙ ゲーム設定",
		"ui.title.no_save": "セーブデータがありません\nニューゲームで開始",
		"ui.title.save_summary": "オートセーブ済み\n%d日目・体力 %d・カード %d枚",
		"ui.title.in_progress": "[b]プレイ中[/b]\n%s・%d日目・体力 %d・カード %d枚 (%s)",
		"ui.title.won": "生存勝利",
		"ui.title.died": "死亡",
		"ui.title.stopped": "中断",
		"ui.title.last_run": "[b]前回の周回[/b]\n[lb]%s] %d日目・%s",
		"ui.title.no_history": "まだ記録がありません。\nニューゲームで始めましょう。",
		"ui.title.no_history.pc": "まだ記録がありません。\nニューゲームで始めましょう。",
		"ui.title.continue_none": "オートセーブなし",
		"ui.title.continue_day": "%d日目・オートセーブ",
		"ui.title.best": "[b]最長生存[/b]\n%d日",
		"ui.title.relics": "[b]主な遺物[/b]\n%s",
		"ui.dice.roll": "ダイス %d",
		"ui.dice.vs_target": "%d / 目標 %d",
		"ui.dice.agility": "敏捷補正",
		"ui.dice.attack": "攻撃補正",
		"ui.dice.enemy": "敵補正",
		"ui.dice.second_chance": "再挑戦",
		"ui.dice.escaped": "逃走成功",
		"ui.dice.caught": "逃走失敗",
		"ui.dice.hit": "命中！ ダメージ %d",
		"ui.dice.mine": "自分 %d",
		"ui.dice.theirs": "敵 %d",
		"ui.dice.versus": "%d 対 %d",
		"ui.sleep.title": "%d日目の朝",
		"ui.sleep.stats": "状態の変化",
		"ui.sleep.night": "夜の出来事",
		"ui.sleep.ap": "行動力",
		"ui.sleep.ap_full": "回復",
		"ui.sleep.zone.safe": "安全地帯で休息",
		"ui.sleep.zone.normal": "普通の場所で休息",
		"ui.sleep.zone.danger": "危険地帯で休息",
		"ui.sleep.night_won": "夜: 敵の奇襲 (%s)\n戦って退けました。",
		"ui.sleep.night_fled": "夜: 敵の奇襲 (%s)\n戦いを避けて逃げました。",
		"ui.sleep.night_safe": "夜: 穏やか\n侵入もなく、ぐっすり眠れました。",
		"ui.sleep.night_uneasy": "夜: 不穏\n周囲を警戒して深く休めませんでした。",
		"ui.sleep.autosaved": "✓ 自動保存完了",
		"ui.sleep.checkpoint": "就寝位置を記録",
		"ui.sleep.goal": "今日の目標: %s",
		"ui.sleep.start_day": "次の日を始める",
		"ui.sleep.goal.explore": "周辺を探索して食料と水を確保しましょう。",
		"ui.sleep.goal.heal": "体力が低いです。安全な場所で治療しましょう。",
		"ui.sleep.goal.water": "川や廃屋できれいな水を最優先で確保しましょう。",
		"ui.sleep.goal.food": "森や廃屋で食料を補充しましょう。",
		"ui.sleep.goal.shelter": "夜の危険を減らすため、安全な拠点を確保しましょう。",
		"ui.sleep.goal.gear": "脅威が高まっています。武器と回復を整えて探索しましょう。",
		"ui.sleep.goal.poi": "未探索の施設で道具や遺物を探しましょう。",
		"ui.sleep.alert.temp": "気温",
		"ui.sleep.alert.enemy": "敵",
		"ui.sleep.alert.temp0": "寒さの心配はありません。",
		"ui.sleep.alert.temp1": "気温が%.1f℃下がりました。",
		"ui.sleep.alert.temp2": "とても寒いです。体を温めましょう。",
		"ui.sleep.alert.enemy0": "新しい敵はいません。",
		"ui.sleep.alert.enemy_moved": "敵%d体が移動しました。",
		"ui.sleep.alert.enemy1": "周辺に敵が%d体現れました。",
		"ui.sleep.alert.enemy2": "敵が野営地に侵入しました。",
		"ui.sleep.alert.traces0": "残した痕跡は少ないです。",
		"ui.sleep.alert.traces1": "痕跡がたまっています。",
		"ui.sleep.alert.traces2": "敵が痕跡を追ってくるかもしれません。",
		"ui.relic.header": "所持遺物と常時ボーナス",
		"ui.relic.empty": "遺物はまだありません。\n探索や戦闘の報酬で手に入れると、効果がずっと続きます。",
		"ui.backpack.window_title": "キャラクター・バッグ",
		"ui.backpack.close": "地図へ戻る",
		"ui.backpack.tab.relic": "遺物 (%d)",
		"ui.backpack.recipe": "レシピ:",
		"ui.backpack.can_move": "移動可能",
		"ui.backpack.over_limit": "上限超過 +%d枠・移動不可",
		"ui.backpack.pick_title": "アイテム選択",
		"ui.backpack.pick_hint": "左のカードを選んでください",
		"ui.backpack.pick_hint.pc": "左のカードを選んでください",
		"ui.backpack.equip": "装備",
		"ui.backpack.discard": "捨てる",
		"ui.backpack.empty": "空にする",
		"ui.backpack.ap_combat": "[戦闘中] アイテム・装備・攻撃・逃走はAP 0（ダイス判定）",
		"ui.backpack.ap_event": "[イベント中] 確認のみ可能・選択後に使用できます",
		"ui.backpack.ap_guide": "戦闘: 突入AP 1・行動AP 0\nキャンプ: クラフト・分解AP 0",
		"ui.backpack.capacity": "バッグ %d / %d枠",
		"ui.backpack.no_effects": "✔ 状態異常なし",
		"ui.derived.attack_short": "攻撃力",
		"ui.derived.attack": "攻撃力",
		"ui.derived.defense_short": "防御",
		"ui.derived.defense": "防御",
		"ui.derived.luck_short": "探索運",
		"ui.derived.luck": "探索運",
		"ui.derived.flee_short": "逃走率",
		"ui.derived.flee": "逃走率",
		"ui.slot.weapon": "武器",
		"ui.slot.armor": "防具",
		"ui.slot.accessory": "道具",
		"ui.slot.empty": "なし",
		"ui.slot.unequip": "2回タップで外す",
		"ui.slot.unequip.pc": "2回クリックで外す",
		"ui.slot.unequip_action": "装備を外す",
		"ui.gear.attack": "攻撃力 +%d",
		"ui.gear.hit": "命中 +%d",
		"ui.gear.splash": "命中時、他の敵に%d%%のダメージ",
		"ui.gear.first_shot": "最初の攻撃 +%d",
		"ui.gear.defense": "防御 +%d",
		"ui.gear.vision": "視界 +%dマス",
		"ui.gear.flee": "逃走率 +%d%%",
		"ui.gear.warmth": "体感温度 +%d℃",
		"ui.popover.warmth": "防寒 +%d℃",
		"ui.popover.warmth_detail": "服・装備 +%d℃ · 遺物 +%d℃",
		"ui.gear.stat": "%s %+d",
		"ui.backpack.info.stack": "1枠に最大%d個",
		"ui.backpack.execute.purify": "汚染水を浄化",
		"ui.backpack.need_polluted_water": "浄化には汚染された水が必要です",
		"ui.backpack.relic_hint": "遺物は持っているだけで効果が続きます。",
		"ui.relic.gained": "%s遺物を獲得！",
		"ui.relic.draft_title": "遺物選択",
		"ui.relic.draft_desc": "未所持の遺物から1つ選んでください。（スキップ可能）",
		"ui.relic.draft_skip": "スキップ",
		"ui.relic.draft_skipped": "遺物の選択をスキップしました。",
		"ui.relic.tier.common": "一般",
		"ui.relic.tier.rare": "希少",
		"ui.relic.tier.legendary": "伝説",
		"ui.move.bag_over": "バッグ超過 +%d枠・減らすと移動できます",
		"ui.stat.willpower_short": "意志",
		"ui.category.all": "全て",
		"ui.category.general": "一般",
		"ui.category.food": "食料",
		"ui.category.medicine": "医薬品",
		"ui.category.tool": "道具",
		"ui.category.equipment": "装備",
		"ui.menu.title": "メニュー・設定",
		"ui.menu.save": "セーブ",
		"ui.menu.load": "ロード",
		"ui.menu.export_save": "ファイル保存",
		"ui.menu.import_save": "ファイル復元",
		"ui.menu.local_storage_note": "セーブデータはこの端末（ブラウザ）のみに保存され、外部サーバーへ送信されません。",
		"ui.menu.export_done": "セーブファイル(.json)を保存しました",
		"ui.menu.import_done": "セーブファイルを復元しました",
		"ui.menu.import_fail": "有効なセーブファイル(.json)ではありません。",
		"ui.menu.slots": "セーブスロット管理",
		"ui.menu.section_save": "セーブと進行",
		"ui.menu.section_audio": "音と演出",
		"ui.menu.section_system": "画面とシステム",
		"ui.menu.section_records": "図鑑と記録",
		"ui.menu.progress": "現在 %d日目",
		"ui.menu.reset": "初期値に戻す",
		"ui.menu.resume": "続ける",
		"ui.menu.log_panel": "行動ログ",
		"ui.menu.tile_panel": "タイル詳細",
		"ui.menu.intel": "図鑑",
		"ui.menu.play_guide": "プレイ案内",
		"ui.play_guide.title": "プレイ案内 · マップ標識",
		"ui.play_guide.subtitle": "マップに表示される物音の波紋、矢印の色、生存者の外見変化をまとめて確認できます。",
		"ui.play_guide.sound_title": "赤い物音の波紋  (((",
		"ui.play_guide.sound_desc": "視界外の霧マスに赤い波紋が出ているときは、そのマスや隣に敵が潜んでいる合図です。音がする方向へ進むときは戦闘に備えましょう。",
		"ui.play_guide.red_arrow_title": "赤い矢印",
		"ui.play_guide.red_arrow_desc": "敵の横の赤い点線矢印は次のターンに進むマスを示します。マップ外縁の大きな赤い矢印は、数日後にゾンビの群れが迫る方角を予告します。",
		"ui.play_guide.yellow_arrow_title": "黄色い矢印 · 金色の ?",
		"ui.play_guide.yellow_arrow_desc": "丘や見張り台から偵察すると、未発見の主要施設の方角が黄色い真鍮の矢印で示されます。クエストやエンディングの手がかり地点は金色の ? 印で残ります。",
		"ui.play_guide.status_title": "体調状態 · キャラ外見",
		"ui.play_guide.status_desc": "低体温症（35.0℃以下）、汚染・感染（30以上）、空腹・渇き（25以下）になると、マップと戦闘画面の生存者の外見がすぐ変化して危険を知らせます。",
		"ui.menu.to_main": "メイン画面へ",
		"ui.mode.rule_endless": "ルール: 無限",
		"ui.mode.rule_days": "ルール: %d日",
		"ui.common.cancel": "取消",
		"ui.turn_end.title": "今日はここまで？",
		"ui.turn_end.warning": "行動力(AP)が%d残っています。\n残した分だけよく休み、体力が多く回復します。",
		"ui.turn_end.cold_title": "今夜は寒さが危険です",
		"ui.turn_end.cold_temp": "予想体温 %.1f → %.1f℃",
		"ui.forage.picked_clean": "このマスにはもう何もありません。",
		"ui.forage.running_low": "このマスには物があまり残っていません。",
		"ui.ending.dist": "%s %dマス",
		"ui.ending.panel": "エンディングの手がかり",
		"ui.ending.evac": "避難",
		"ui.ending.here": "現在地",
		"ui.story.title": "続いている物語",
		"ui.ending.clear": "エンディング: %s",
		"ui.ending.records": "見たエンディング %d/%d%s",
		"ui.record.line": "#%d [%s] %d日目 · %s",
		"ui.summary.days": "生存日数: %d / %d日",
		"ui.threat.day_enemy": "%d日目 · 敵 %s",
		"ui.save.existing": "既存の保存: %s · %d日目 · 体力 %d · リュック %d枚",
		"ui.save.load_target": "対象の記録: %d日目 · カード %d枚 · %s%s",
		"ui.ending.survival.title": "目標期間の生存",
		"ui.ending.rescue.title": "軍の救出",
		"ui.ending.survivors.title": "生存者チームに合流",
		"ui.ending.settlement.title": "生存者グループ結成",
		"ui.ending.settlement.body": "四人が一つ屋根の下で火を起こす。さまよう日々は終わり、ここが新しい村の最初の家になる。",
		"ui.ending.settlement.gather": "同行する人 %d/%d · %d日目から食料%d個で開始",
		"ui.ending.settlement.hold": "三人とあと%d日耐えれば達成",
		"ui.companion.title": "同行する仲間",
		"ui.companion.dog": "犬",
		"ui.companion.stranger": "案内人",
		"ui.companion.family": "荷車引き",
		"ui.companion.sender": "手紙の主",
		"ui.companion.pilot": "操縦士",
		"ui.companion.scout": "斥候",
		"ui.companion.cook": "料理人",
		"ui.companion.line_fed": "%s: %d日後に食料1個",
		"ui.companion.line_tonight": "%s: 今夜食料1個",
		"ui.companion.line_hungry": "%s: 空腹%d日目。%d日目に去る",
		"ui.companion.risk": "同行者 %d人: うっかり音を立てる確率 +%d%%、逃走時に%d%%で一人を失う",
		"ui.companion.ate": "%s: %sを1個食べた",
		"ui.companion.hungry": "%s: 空腹 %d/%d日",
		"ui.companion.left": "%s: 空腹で去った",
		"ui.companion.broken": "人が足りず、共に耐える日々は終わった",
		"ui.companion.held": "共に耐える: 残り%d日",
		"ui.companion.lost": "%s: 逃走中にはぐれた",
		"ui.combat.log_assist": "%s → %s: ダメージ%d",
		"ui.combat.log_assist_kill": "%s → %s: ダメージ%d、撃破",
		"ui.combat.assist_total": "仲間の助け: ダメージ%d",
		"ui.noise.cause.companions": "仲間の話し声",
		"ui.ending.vaccine.title": "ワクチン開発",
		"ui.ending.hulk.title": "変異体化",
		"ui.ending.survival.body": "凍りついた大地に暖かい風が戻ってきた。押し寄せていたゾンビも、次々と動きを止めた。世界は安定を取り戻し、あなたは最後まで生き延びた。",
		"ui.ending.rescue.body": "赤い光を見たヘリが降り立つ。兵士が手を差し伸べ、森が足元へ遠ざかる。",
		"ui.ending.survivors.body": "焚き火のそばにあなたの席ができた。もう一人ではない。",
		"ui.ending.vaccine.body": "試験管の液が澄んでいく。この一本が世界を取り戻す第一歩だ。",
		"ui.ending.hulk.body": "感染はあなたを殺せなかった。今や森の怪物たちがあなたから逃げていく。",
		"ui.ending.rescue.go": "避難地点へ向かう: %s",
		"ui.ending.rescue.flare": "無線の手がかりを確保。野外で信号弾を撃とう",
		"ui.ending.rescue.flare_count": "無線の手がかり確保。野外で信号弾を発射 (%d/%d)",
		"ui.ending.rescue.hint_count": "緊急無線の手がかりを収集 (%d/%d)",
		"ui.ending.rescue.hint": "非常無線の信号を探そう",
		"ui.ending.survivors.progress": "生存者たちとの信頼度 %d/%d",
		"ui.ending.vaccine.go": "研究所: %s · %s",
		"ui.ending.vaccine.hint": "研究所を探そう。必要なもの: %s",
		"ui.ending.clues": "%s · 手がかり %d/%d",
		"ui.ending.hidden_hint": "感染が深まると体が変わっていきます。その変化を拒まない道もあるのかもしれません。",
		"ui.day.survived": "これまで%d日生存",
		"ui.day.left": "目標%d日まであと%d日",
		"ui.day.no_target": "目標日数なし",
		"ui.day.endless": "%d日目からは、拠点で夜を過ごすとエンディングです。",
		"ui.ending.survival.progress": "%d / %d日生存",
		"ui.log.relic_extra": "古い登山リュック: %sを1枚追加",
		"ui.log.lab_clue": "研究所の場所が分かった: %s",
		"ui.log.evac": "救助隊が応答。避難地点: %s",
		"ui.poi.lab": "研究所",
		"ui.reason.missing_materials": "材料不足",
		"ui.relic.hunters_compass.name": "狩人の羅針盤",
		"ui.relic.hunters_compass.desc": "採集運 +15% · 逃走率 +5%",
		"ui.relic.lucky_coin.name": "幸運のコイン",
		"ui.relic.lucky_coin.desc": "採集運 +10%",
		"ui.relic.runner_charm.name": "走者のお守り",
		"ui.relic.runner_charm.desc": "逃走率 +10%",
		"ui.relic.climber_harness.name": "登山家のハーネス",
		"ui.relic.climber_harness.desc": "筋力 +1 (カード上限 +2)",
		"ui.relic.worn_dancing_shoes.name": "古いダンスシューズ",
		"ui.relic.worn_dancing_shoes.desc": "敏捷 +1 (物音の失敗・逃走補正)",
		"ui.relic.hiking_backpack.name": "古い登山リュック",
		"ui.relic.hiking_backpack.desc": "採集成功時15%でもう1枚",
		"ui.relic.copper_canteen.name": "銅の水筒",
		"ui.relic.copper_canteen.desc": "夜間の渇き消費 -3",
		"ui.relic.emergency_matchbox.name": "非常用マッチ箱",
		"ui.relic.emergency_matchbox.desc": "焚き火のそばで眠ると体感温度 +4℃",
		"ui.relic.brass_compass.name": "真鍮の羅針盤",
		"ui.relic.brass_compass.desc": "視界 +1マス",
		"ui.relic.skeleton_keys.name": "万能鍵の束",
		"ui.relic.skeleton_keys.desc": "器用さ +1 · 調査 +1",
		"ui.relic.dog_tag.name": "軍用認識票",
		"ui.relic.dog_tag.desc": "戦闘防御 +1",
		"ui.relic.wool_scarf.name": "厚手のウールマフラー",
		"ui.relic.wool_scarf.desc": "体感温度 常に +3℃",
		"ui.relic.pocket_watch.name": "古い懐中時計",
		"ui.relic.pocket_watch.desc": "精神力 +1 · 嗜好品の精神力回復 +4",
		"ui.relic.medic_badge.name": "救急隊員バッジ",
		"ui.relic.medic_badge.desc": "医術 +1 · 医薬品の体力回復 +5",
		"ui.relic.oiled_whetstone.name": "油を含んだ砥石",
		"ui.relic.oiled_whetstone.desc": "近接攻撃が当たっても35%で武器が傷まない",
		"ui.relic.can_silencer.name": "空き缶サイレンサー",
		"ui.relic.can_silencer.desc": "銃声の騒音レベル -1",
		"ui.relic.rigged_dice.name": "鉛入りのサイコロ",
		"ui.relic.rigged_dice.desc": "戦闘ごとに最初の振り直しがAP 0",
		"ui.relic.boxing_gloves.name": "古いボクシンググローブ",
		"ui.relic.boxing_gloves.desc": "武器なしで戦うとき攻撃 +2",
		"ui.relic.shooting_glasses.name": "ひび割れた射撃用眼鏡",
		"ui.relic.shooting_glasses.desc": "戦闘の集中補正 +1",
		"ui.relic.rear_mirror.name": "ヘルメット用バックミラー",
		"ui.relic.rear_mirror.desc": "囲まれても敵の攻撃が上がらない",
		"ui.relic.magnet_dish.name": "整備士の磁石皿",
		"ui.relic.magnet_dish.desc": "勝利後にどの整備を選んでも装備の耐久 +1",
		"ui.relic.water_straw.name": "携帯浄水ストロー",
		"ui.relic.water_straw.desc": "汚染水を害なく飲める",
		"ui.relic.gas_mask.name": "古いガスマスク",
		"ui.relic.gas_mask.desc": "感染の増加量 -25%",
		"ui.relic.family_photo.name": "ラミネートの家族写真",
		"ui.relic.family_photo.desc": "体力30%以下で攻撃 +2 · 判定 +2",
		"ui.relic.tin_lunchbox.name": "ブリキの弁当箱",
		"ui.relic.tin_lunchbox.desc": "食べ物の空腹回復 +5",
		"ui.relic.pine_broom.name": "松枝のほうき",
		"ui.relic.pine_broom.desc": "ターン終了時に痕跡をさらに1消す",
		"ui.relic.access_card.name": "保安通行証",
		"ui.relic.access_card.desc": "徹底捜索の判定 +2",
		"ui.relic.trekking_pole.name": "軽量トレッキングポール",
		"ui.relic.trekking_pole.desc": "バッグ10枠以下なら1日の最初の移動でAP 1が戻る",
		"ui.relic.dealer_ledger.name": "古物商の帳簿",
		"ui.relic.dealer_ledger.desc": "遺物3個ごとに交換の値段 -5%（最大 -30%）",
		"ui.relic.joker_card.name": "折ったジョーカー",
		"ui.relic.joker_card.desc": "イベントの賭け判定 +2",
		"ui.relic.tool_belt.name": "ガタつく工具ベルト",
		"ui.relic.tool_belt.desc": "1日のAP +1 · 無理できない · ターン終了時に消える痕跡 -1",
		"ui.relic.wire_gloves.name": "針金を巻いた手袋",
		"ui.relic.wire_gloves.desc": "武器の近接攻撃 +2 · 武器の消耗が2倍",
		"ui.relic.rot_vial.name": "腐敗液の瓶",
		"ui.relic.rot_vial.desc": "ゾンビの攻撃 -2 · 毎晩感染 +2（29まで）",
		"ui.relic.prayer_beads.name": "すり減ったロザリオ",
		"ui.relic.prayer_beads.desc": "罪悪感 -50%",
		"ui.relic.raider_mask.name": "略奪者の仮面",
		"ui.relic.raider_mask.desc": "罪悪感なし · 嗜好品の精神力回復 -4",
		"ui.relic.steel_plate.name": "へこんだ鉄板",
		"ui.relic.steel_plate.desc": "防御 +2 · 敏捷 -1",
		"ui.terrain.city": "都市",
		"ui.terrain.lake": "湖",
		"ui.poi.windmill": "風車",
		"ui.poi.cave": "洞窟",
		"ui.log.flare": "周囲%dマスを偵察 · 新しいマス%d · 騒音レベル%d",
		"ui.log.windmill": "風車から新しいマスを%dか所見つけた",
		"ui.tile.climb_ready": "越える: %dAP · %s",
		"ui.tile.climb_blocked": "越える: 向こう側に足場がない",
		"ui.walk.enemy": "敵が現れたので止まりました",
		"ui.walk.noise": "音が出たので止まりました",
		"ui.walk.tracks": "足跡を見つけたので止まりました",
		"ui.walk.ap_left": "残りAP %d",
		"ui.tile.climb_button": "越える (%dAP)",
		"ui.event.check_formula": "ダイス + %s(%s)%s / 目標 %d",
		"ui.event.check_focus": "集中",
		"ui.event.focus_toggle": "集中 +%d (AP %d)",
		"ui.event.focus_toggle_on": "集中 +%d 適用中 (AP %d)",
		"ui.event.focus_hint": "ダイス判定のある選択肢にのみ適用・大成功（素の6）基準は維持",
		"ui.event.check_infection": "感染",
		"ui.event.check_success": "判定成功",
		"ui.event.check_fail": "判定失敗",
		"ui.event.check_result": "%s %d / 目標 %d (ダイス %d + %s(%s)%s)",
		"ui.event.check_chance": "成功 %d%%",
		"ui.event.sense": "調査(%s) 感知: %s がありそうだ",
		"ui.event.type.food": "食料",
		"ui.event.type.medicine": "医薬品",
		"ui.event.type.tool": "道具",
		"ui.event.type.equipment": "装備",
		"ui.event.type.material": "素材",
		"ui.event.type.clue": "手がかり",
		"ui.event.gain_items": "物資%d個",
		"ui.event.gain_relic": "まれに遺物",
		"ui.event.chance_rule": "ダイス(1~6)に補正をすべて足し、目標以上なら成功です。",
		"ui.event.chance_fixed": "ダイスを振らず、決まった確率で決まります。",
		"ui.event.chance_wins": "成功する目 (6つのうち%dつ)",
		"ui.event.chance_none": "なし",
		"ui.event.on_great": "大成功",
		"ui.event.great_item": "物資+1個",
		"ui.event.great_relic": "遺物の確率2倍",
		"ui.event.great_rule": "%dの目で成功：%s",
		"ui.event.result_head": "%s(%d%%):",
		"ui.event.on_success": "成功",
		"ui.event.on_fail": "失敗",
		"ui.event.on_approach": "敵が接近",
		"ui.event.on_result": "結果",
		"ui.event.combat_soon": "まもなく戦闘開始（タップですぐ開始）",
		"ui.event.combat_soon.pc": "まもなく戦闘開始（クリックですぐ開始）",
		"ui.stat.strength": "筋力",
		"ui.stat.agility": "敏捷",
		"ui.stat.investigation": "調査",
		"ui.stat.medicine": "医術",
		"ui.stat.finesse": "器用さ",
		"ui.stat.willpower": "精神力",
		"ui.action.cross": "川を渡る",
		"ui.action.cross_done": "%sで川を渡った (AP-%d)",
		"ui.reason.no_river_tool": "いかだか鉤縄が必要",
		"ui.reason.no_landing": "上陸できない",
		"ui.tile.cross_ready": "渡河: 可能(%dAP · %s)",
		"ui.tile.cross_no_ap": "渡河: AP不足(%dAP · %s)",
		"ui.tile.cross_need": "渡河: 簡易いかだ(1AP)か鉤縄(2AP)が必要",
		"ui.tile.cross_blocked": "渡河: 対岸に上陸できない",
		"ui.tile.cross_far": "渡河: 川の隣で可能",
		"ui.tile.cross_button": "渡河 (%dAP)",
		"ui.tile.last_seen": "最後に%sを見た場所。もう移動したかもしれない",
		"ui.tile.enemy_searching": "見失った場所か音のした場所を探しに行く途中",
		"ui.log.witness": "隠れるところを敵 %d体に見られました。そこまで追ってきます",
		"ui.log.raft_broke": "%sを使い切って渡りました",
		"ui.dev.enemy_cap_min": "敵の上限(1日目)",
		"ui.dev.enemy_cap_max": "敵の上限(最大)",
		"ui.dev.enemy_spawn_per_turn": "一晩の最大出現数",
		"ui.dev.move_spawn_pct": "移動中の出現率(%)",
		"ui.dev.wander_spawn_pct": "新しいマスの徘徊敵(%)",
		"ui.common.close": "閉じる",
		"ui.top.outdoor": "外気 %.1f℃",
		"ui.vital.body_temp.name": "体温",
		"ui.vital.body_temp.desc": "毎晩、外気温によって変化します。暖かい服・焚き火・拠点・洞窟が寒さを防ぎます。35℃以下では毎ターン体力が減ります。",
		"ui.end_turn.badge": "ターン終了",
		"ui.status.noticed": "発見された",
		"ui.status.noticed.desc": "敵に気づかれたか、追われています",
		"ui.status.hidden": "潜伏",
		"ui.status.hidden.desc": "身を隠せるのでゾンビに見つかりません（匂いで追う敵は別です）",
		"ui.status.smoke": "潜伏",
		"ui.status.smoke.desc": "煙の中なので、このターンは敵に見つかりません",
		"ui.status.camp": "安全",
		"ui.status.camp.desc": "生存者キャンプでは略奪者に狙われず、戦闘でも有利です",
		"ui.status.shelter": "安全",
		"ui.status.shelter.desc": "屋根のある場所なので、よく休めて守りも有利です",
		"ui.end_turn.key_again": "もう一度Eでターン終了",
		"ui.tent.on": "テントで寝る\nオン · %d/%d",
		"ui.tent.off": "テントで寝る\nオフ · %d/%d",
		"ui.end_turn.float": "翌日へ",
		"ui.dev.toggle_on": "開発者モード: オン",
		"ui.dev.toggle_off": "開発者モード: オフ",
		"ui.dev.panel": "管理者画面",
		"ui.dev.title": "管理者画面",
		"ui.dev.note": "すぐに適用され、この端末に保存されます。地図上の出来事と敵は、新しくできるマスから変わります。",
		"ui.dev.reset": "すべて初期値に",
		"ui.dev.sleep_hunger": "睡眠後の空腹消費",
		"ui.dev.sleep_thirst": "睡眠後の渇き消費",
		"ui.tile.enemy_tip": "押すと敵図鑑を開きます",
		"ui.tile.enemy_tip.pc": "クリックで敵図鑑を開きます",
		"ui.settings.bgm": "BGM",
		"ui.settings.sfx": "効果音",
		"ui.settings.sound_on": "音: オン",
		"ui.settings.sound_off": "音: オフ",
		"ui.settings.motion_full": "演出: 標準",
		"ui.settings.ui_scale": "UIサイズ",
		"ui.backpack.bag_close": "閉じる",
		"ui.night.title": "寝床の判定",
		"ui.night.zone.safe": "安全区域",
		"ui.night.zone.normal": "普通区域",
		"ui.night.zone.danger": "危険区域",
		"ui.night.order": "上から順に見て、最初に当てはまる▶の行で決まります",
		"ui.night.enemy.near": "敵: すぐ隣にいる → 危険",
		"ui.night.enemy.none": "敵: 隣のマスに見える敵なし",
		"ui.night.traces.full": "痕跡: %d/%d、上限 → 危険",
		"ui.night.traces.ok": "痕跡: %d/%d、上限になると危険",
		"ui.night.building.safe": "建物: %s → 安全",
		"ui.night.building.useless": "建物: %s、敵と上限に達した痕跡は防げない",
		"ui.night.building.none": "建物: 寝床になる場所なし",
		"ui.night.cold.yes": "寒さ: 外気 %s℃ → 危険",
		"ui.night.cold.no": "寒さ: 外気 %s℃、4℃以下で危険",
		"ui.night.cold.blocked": "寒さ: 外気 %s℃、建物が防ぐ",
		"ui.night.terrain.open": "マス: %s",
		"ui.night.terrain.blocked": "マス: %s、建物が防ぐ",
		"ui.night.result": "結果: %s",
		"ui.night.effect.safe": "精神力 +%d ・ 熟睡 2ターン（敏捷 +1、採集の運 +5%%）",
		"ui.night.effect.normal": "精神力の回復なし ・ 翌日の効果なし",
		"ui.night.effect.danger": "精神力の回復なし ・ 不安な夜 1ターン（敏捷 -1、採集の運 -10%%）",
		"ui.night.notes": "覚えておくこと",
		"ui.night.notes.desc": "・ターンを終えると敵が先に動くため、結果が変わることがあります。\n・廃屋、テント、洞窟にも敵は入ってきます。中で戦うと防御 +%d。\n・体力の回復はこの判定と関係ありません。",
		"ui.first_guide.on": "はじめの案内: オン",
		"ui.first_guide.off": "はじめの案内: オフ",
		"ui.first_guide.easy_only": "はじめの案内: やさしいのみ",
		"ui.settings.motion_reduced": "演出: 控えめ",
		"ui.combat.miss": "ミス",
		"ui.backpack.craftable": "作成可能",
		"ui.backpack.materials": "素材 (所持/必要)",
		"ui.backpack.this_tile": "このマス",
		"ui.backpack.short": "不足",
		"ui.backpack.no_dismantle": "分解できるアイテムがありません。\n槍・焚き火・たいまつ・防寒コート・罠を分解できます。",
		"ui.backpack.info.category": "分類: %s",
		"ui.backpack.info.count": "数量: %d枚",
		"ui.backpack.info.durability": "耐久: %d",
		"ui.backpack.info.effect": "効果: %s",
		"ui.backpack.info.after": "使用後: %s",
		"ui.reason.needs_medicine": "薬が必要",
		"ui.infection.stage_changed": "感染段階: %s → %s",
		"ui.infection.treated": "感染 %d → %d · 進行抑制 %d日",
		"ui.infection.latent": "潜伏",
		"ui.infection.infected": "進行",
		"ui.infection.worse": "悪化",
		"ui.infection.severe": "重症",
		"ui.infection.critical": "危篤",
		"ui.poi.house": "廃屋",
		"ui.poi.tent": "野営テント",
		"ui.poi.supply_post": "補給所",
		"ui.vital.hp.name": "体力",
		"ui.vital.hp.desc": "0になると死亡します。眠ると少し回復し、行動力を残すほど多く回復します。緊急時は包帯や救急箱を使いましょう。",
		"ui.vital.hunger.name": "空腹",
		"ui.vital.hunger.desc": "行動とターン終了で減ります。0になるとターンごとに体力が大きく減ります。",
		"ui.vital.thirst.name": "渇き",
		"ui.vital.thirst.desc": "行動とターン終了で減ります。0になるとターンごとに体力が大きく減ります。",
		"ui.vital.stress.name": "精神力",
		"ui.vital.stress.desc": "戦闘やイベントで減り、人を倒しても罪悪感で減ります。チョコレートなどの嗜好品と安全な睡眠で回復します。0になっても倒れませんが、能力値が大きく下がります。",
		"ui.sanity.tier.clear": "澄んだ心",
		"ui.sanity.tier.calm": "安定",
		"ui.sanity.tier.normal": "普通",
		"ui.sanity.tier.uneasy": "不安",
		"ui.sanity.tier.anxious": "極度の不安",
		"ui.sanity.tier.panic": "パニック",
		"ui.sanity.table": "精神力の段階ごとの効果",
		"ui.sanity.none": "変化なし",
		"ui.sanity.sleep": "睡眠時の体力回復 %d%%",
		"ui.sanity.changed": "%sの段階になりました（%s）",
		"ui.vital.infection.name": "感染",
		"ui.vital.infection.desc": "30以上になると毎日悪化し、判定が不利になります。70からは体力が減ります。抗生物質か消毒薬で治療します。",
		"ui.popover.use_from_bag": "バッグからすぐ使う",
		"ui.popover.full": "今は使う必要がありません。",
		"ui.popover.campfire": "体温 +%.1f℃ · AP %d",
		"ui.top.ap.name": "行動力",
		"ui.top.ap.desc": "移動・採集・戦闘開始に使います。ターン終了で全回復します。",
		"ui.top.effects": "状態効果",
		"ui.top.effects_short": "効果",
		"ui.top.day": "%d / %d",
		"ui.top.day_endless": "%d",
		"ui.top.temp": "体温 %.1f℃ (外気 %.1f℃)",
		"ui.phase.morning": "朝",
		"ui.phase.noon": "昼",
		"ui.phase.afternoon": "午後",
		"ui.phase.dusk": "夕暮れ",
		"ui.traces.title": "痕跡",
		"ui.traces.now": "現在 %d / %d ・ %s",
		"ui.traces.hud": "痕跡 %d/%d %s",
		"ui.traces.hud.low": "少ない",
		"ui.traces.hud.caution": "注意",
		"ui.traces.hud.high": "多い",
		"ui.traces.level.low": "少ない",
		"ui.traces.level.caution": "注意",
		"ui.traces.level.high": "多い",
		"ui.traces.low.desc": "痕跡はほとんど残っていません。",
		"ui.traces.caution.desc": "通った場所に痕跡が残っています。",
		"ui.traces.high.desc": "痕跡が多く、略奪者が追ってくるかもしれません。",
		"ui.traces.gain": "痕跡 +%d",
		"ui.traces.causes": "痕跡が残る行動",
		"ui.traces.causes.forage": "・このマスで採集: +%d",
		"ui.traces.causes.no_forage": "・採集: 廃墟 +%d、都市 +%d（野外は残らない）",
		"ui.traces.causes.other": "・特殊な場所の捜索 +%d ・ 道路での素早い移動 +%d ・ 銃なしの狩り +%d",
		"ui.traces.effects": "痕跡がたまると",
		"ui.traces.effects.limit": "たまって%dに達すると、視界の外から略奪者が現れて追ってくることがあります。",
		"ui.traces.effects.follow": "・%dからは、隠れていても%dマス以内の略奪者が追ってきます。",
		"ui.traces.effects.half": "・%dからは移動中に敵が出やすくなり、限度に達したまま眠ると危険です。ゾンビは痕跡を追いません。",
		"ui.traces.lower": "痕跡を減らすには",
		"ui.traces.lower.desc": "ターンが終わるたびに-%d。戦闘が終わると0になり、逃走では一部だけ減ります。戦闘後の「痕跡を消す」で-%d。",
		"ui.traces.log.followed": "痕跡を追って%s %dマス先から略奪者が近づいています",
		"ui.traces.log.not_followed": "痕跡が多く残っていますが、まだ追ってくる敵はいません",
		"ui.noise.title": "騒音はたまりません",
		"ui.noise.rule": "・音が出た瞬間に一度だけ決まります。近くの敵がそのマスへ来て、レベルに応じてゾンビが現れます。",
		"ui.noise.levels": "・レベル1 小さな音: %d%%\n・レベル2 大きな音: %d%%\n・レベル3 とても大きな音: 必ず現れる",
		"ui.noise.wake": "・森と廃墟では眠っていたゾンビが目を覚まし、見えているマスにも現れます。",
		"ui.noise.sizes.gun": "・銃: 拳銃 レベル%d、ライフル レベル%d、散弾銃 レベル%d",
		"ui.noise.sizes.other": "・徹底捜索 レベル%d（病院・軍事基地・スカベンジャーの村 レベル%d） ・ 通信塔 レベル%d",
		"ui.noise.sizes.accident": "・廃墟や都市の捜索中や移動中（%d%%）に、うっかりレベル1〜3の音を立てることがあります。",
		"ui.noise.size": "騒音レベル%d",
		"ui.noise.heard": "%dマス以内の敵%d組がそのマスへ来ます",
		"ui.noise.swarm_title": "ゾンビが押し寄せてくる！",
		"ui.noise.swarm_count": "音を聞いたゾンビ%d体が四方から近づいています",
		"ui.noise.woken": "そのうち%d体は近くの森や廃墟で目を覚ましました",
		"ui.noise.unheard": "聞いた敵はいません",
		"ui.noise.log.gun": "銃声が遠くまで響きました (騒音レベル%d)",
		"ui.noise.cause.gun": "銃声",
		"ui.noise.cause.hunt": "狩りの銃声",
		"ui.noise.cause.forage": "捜索中に物が崩れた",
		"ui.noise.cause.move": "歩いて音を立てた",
		"ui.noise.cause.deep_search": "徹底捜索",
		"ui.noise.cause.radio": "通信塔の起動",
		"ui.noise.cause.flare": "信号弾",
		"ui.noise.cause.item": "音楽",
		"ui.noise.cause.event": "騒がしい行動",
		"ui.action.forage": "採集",
		"ui.action.short.forage": "採集",
		"ui.action.short.collect_water": "水くみ",
		"ui.action.short.campfire": "焚き火",
		"ui.action.short.warm_up": "焚き火休憩",
		"ui.action.short.cook_meat": "肉を焼く",
		"ui.action.short.boil_water": "湯沸かし",
		"ui.action.short.trap": "罠を設置",
		"ui.action.short.trap_pick": "罠を回収",
		"ui.action.short.burn_nest": "巣を焼く",
		"ui.action.short.overtime": "無理する",
		"ui.action.short.trade": "物々交換",
		"ui.action.short.deep_search": "徹底捜索",
		"ui.action.short.scout": "偵察",
		"ui.action.short.radio": "通信塔",
		"ui.action.short.research": "研究",
		"ui.action.short.cross": "川を渡る",
		"ui.action.desc.forage": "今いるマスで物資を探します。探すほど残りが減り、廃墟と都市では痕跡が残ります。",
		"ui.action.desc.collect_water": "川や井戸の近くで空のボトルに水を入れます。川の水は沸かすか浄化してから飲むほうが安全です。",
		"ui.action.desc.campfire": "小枝で火をおこして体を温めます。火のそばで眠ると寒さが和らぎ、肉を焼いたり水を沸かしたりできます。",
		"ui.action.desc.warm_up": "一日一回、焚き火を眺めて精神力と体温を少し回復します。",
		"ui.action.desc.cook_meat": "生肉を火で焼いて安全な食べ物にします。",
		"ui.action.desc.boil_water": "汚れた水を沸かして飲める水にします。",
		"ui.action.desc.trap": "今いるマスに罠を置きます。踏んだ敵が傷つきます。罠に気づく敵は避けて通ります。",
		"ui.action.desc.trap_pick": "置いた罠を回収してバッグに戻します。",
		"ui.action.desc.burn_nest": "たいまつでゾンビの巣を焼き払います。ゾンビが出なくなり、周囲の危険も下がります。",
		"ui.action.desc.overtime": "体力を払って行動力を1増やします。行動力が残っていても使えます。続けて使うほど消費体力が増えます。",
		"ui.action.desc.trade": "このマスにいる人と物を交換します。",
		"ui.action.desc.deep_search": "建物の中をくまなく探して多くの物資を得ます。一か所で一度だけでき、音が出ます。",
		"ui.action.desc.scout": "丘や展望台で重要地点の方角を探すか、森を偵察してこのマスでの視界を2マスに広げます。",
		"ui.action.desc.radio": "通信塔を起動して地図を広く明かします。一度だけ使え、音が出ます。",
		"ui.action.desc.research": "研究所でワクチンを作ります。材料が足りなくても、開いて何が必要か確かめられます。",
		"ui.action.desc.research.pc": "研究所でワクチンを作ります。材料が足りなくても、開いて何が必要か確かめられます。",
		"ui.action.desc.cross": "道具を使い切って隣の川を渡ります。先に対岸のマスを選ぶと、そこに着きます。",
		"ui.action_info.title": "行動の説明",
		"ui.action_info.back": "マス情報へ",
		"ui.action_info.cost": "コスト: %s",
		"ui.action_info.ready": "今できます",
		"ui.action_info.blocked": "今はできません: %s",
		"ui.action.wash": "洗う",
		"ui.action.collect_water": "水くみ",
		"ui.action.campfire": "焚き火を設置",
		"ui.action.overtime": "無理をする",
		"ui.action.overtime_cost": "体力 -%d",
		"ui.action.campfire_matches": "焚き火を設置 (マッチ)",
		"ui.action.overtime_done": "行動力 +1 (体力 -%d)",
		"ui.action.warm_up": "焚き火で一息",
		"ui.action.warm_up_done": "焚き火休憩：精神力 +%d・体温 %.1f℃（AP-%d）",
		"ui.action.cook_meat": "肉を焼く",
		"ui.action.boil_water": "水を沸かす",
		"ui.action.made": "%s 完成",
		"ui.backpack.execute.campfire": "焚き火を設置",
		"ui.action.ap_cost": "%d AP",
		"ui.action.gained": "%s を入手 (AP-%d)",
		"ui.action.wash_done": "感染 %d→%d (AP-%d)",
		"ui.action.campfire_done": "体温 %.1f→%.1f℃ (AP-%d)",
		"ui.reason.ok": "可能",
		"ui.reason.not_near_water": "川や井戸の近くではない",
		"ui.reason.missing_empty_bottle": "空きボトルが必要",
		"ui.reason.body_warm": "もう暖かい",
		"ui.reason.fire_present": "すでに火がある",
		"ui.reason.missing_raw_meat": "生肉が必要",
		"ui.reason.missing_polluted_water": "汚染水が必要",
		"ui.reason.missing_campfire": "小枝2本、またはマッチ+小枝",
		"ui.reason.ap_full": "行動力が満タン",
		"ui.reason.overtime_used": "このターンはもう無理できない",
		"ui.reason.overtime_tool_belt": "工具ベルトを着けていると無理できない",
		"ui.reason.overtime_low_hp": "体力不足",
		"ui.reason.insufficient_ap": "AP不足",
		"ui.reason.missing_hex_grid": "マップ未接続",
		"ui.reason.missing_foraging_system": "マップ未接続",
		"ui.reason.player_dead": "生存終了",
		"ui.reason.already_victory": "生存終了",
		"ui.reason.pending_map_event": "イベント選択待ち",
		"ui.reason.in_combat": "戦闘中",
		"ui.reason.not_forageable": "採集できない地形",
		"ui.reason.tile_depleted": "枯渇したタイル",
		"ui.reason.camp_tile": "キャンプでは採集不可",
		"ui.reason.not_scout_terrain": "丘・展望台でのみ偵察可能",
		"ui.reason.already_scouted": "ここは偵察済み",
		"ui.reason.no_scout_target": "範囲内に未発見の目標なし",
		"ui.reason.sanity_full": "精神力はすでに最大です",
		"ui.reason.fire_rested": "焚き火休憩は一日一回です",
		"ui.reason.nothing_found": "何も見つからない",
		"ui.reason.not_on_tile": "現在のマスではない",
		"ui.reason.out_of_bounds": "マップ外",
		"ui.reason.inventory_full": "バックパック満杯",
		"ui.reason.add_card_failed": "バックパック満杯",
		"ui.terrain.outdoor": "野外",
		"ui.terrain.plain": "平地",
		"ui.terrain.forest": "森",
		"ui.terrain.hill": "丘",
		"ui.terrain.mountain": "山",
		"ui.terrain.water": "川",
		"ui.terrain.river": "川",
		"ui.terrain.marsh": "湿地",
		"ui.terrain.ruins": "廃墟",
		"ui.terrain.farmland": "農地",
		"ui.terrain.wasteland": "荒れ地",
		"ui.noise_event.title": "ゾンビが押し寄せる",
		"ui.noise_event.desc": "今の音で、ゾンビが四方から押し寄せてきます。ためらえば囲まれます。",
		"ui.move_noise.title": "移動中の騒音（レベル%d）",
		"ui.move_noise.1": "枯れ枝を踏んで、小さな音を立ててしまいました。",
		"ui.move_noise.2": "空き缶の山を蹴ってしまい、大きな音が鳴りました。",
		"ui.move_noise.3": "積まれた鉄板が崩れ、とても大きな音が響き渡りました。",
		"ui.move_noise.heard": "%dマス以内の敵%d組が聞きつけ、このマスへ向かっています。急いで離れましょう。",
		"ui.move_noise.quiet": "耳を澄ませましたが、近づいてくる気配はありません。",
		"ui.move_noise.go": "周りを確かめて再び動く",
		"ui.traces_event.title": "痕跡を追ってきた略奪者",
		"ui.traces_event.desc": "残した痕跡をたどって、略奪者が近づいてきます。",
		"ui.noise_event.safe": "火を消して隠れる",
		"ui.noise_event.risky": "防御態勢で待つ",
		"ui.mode.normal": "モード: 通常",
		"ui.mode.ironman": "モード: 鉄人",
		"ui.mode.normal_desc": "睡眠時に自動保存 · ロード時に睡眠座標へ復帰",
		"ui.mode.ironman_desc": "行動・イベント完了ごとに自動保存",
		"ui.mode.switched": "保存モード切替: %s (%s)",
		"ui.autosave.sleep": "睡眠自動保存完了 (%d,%d)",
		"ui.autosave.ironman": "鉄人自動保存 (%s · %d,%d)",
		"ui.load.coord_restored": "座標復帰 (%d,%d)",
		"ui.summary.mode": "保存モード: %s",
		"ui.summary.encounters": "遭遇記録: 生存者 %d · ゾンビ %d · 略奪者 %d",
		"ui.summary.actions": "行動記録: 攻撃 %d回 · 逃走 %d回 · 食料 %d · 水分 %d",
		"ui.warning.event_locked": "イベント解決まで行動ロック",
		"ui.backpack.title": "バックパック",
		"ui.backpack.tab.use": "使用",
		"ui.backpack.tab.craft": "クラフト",
		"ui.backpack.tab.dismantle": "分解",
		"ui.backpack.execute.use": "選択カードを使用",
		"ui.backpack.execute.craft": "確定クラフト実行",
		"ui.backpack.execute.dismantle": "確定分解実行",
		"ui.backpack.preview.header": "結果プレビュー (確定)",
		"ui.backpack.preview.empty": "対象カードまたはレシピを選択してください。",
		"ui.backpack.preview.durability_inherit": "コア素材の耐久継承: %d",
		"ui.backpack.preview.limit_warn": "[!] 完了後 %d/%d枠 (移動不可)",
	},
}

# GDD [STAT-01] 핵심 6대 스탯 (은신/기만 미채택)
const CORE_STAT_KEYS: Array[String] = [
	"strength",
	"agility",
	"investigation",
	"medicine",
	"finesse",
	"willpower",
]
const DEFAULT_BASE_STATS: Dictionary = {
	"strength": 2,
	"agility": 2,
	"investigation": 2,
	"medicine": 2,
	"finesse": 2,
	"willpower": 2,
}
const STAT_BUFF_CAP: Dictionary = {
	"strength": 3,
	"agility": 3,
	"investigation": 3,
	"medicine": 3,
	"finesse": 3,
	"willpower": 3,
}
const STAT_DEBUFF_FLOOR: Dictionary = {
	"strength": -2,
	"agility": -2,
	"investigation": -2,
	"medicine": -2,
	"finesse": -2,
	"willpower": -2,
}
const STAT_TOTAL_CAP: Dictionary = {
	"strength": 7,
	"agility": 7,
	"investigation": 7,
	"medicine": 7,
	"finesse": 7,
	"willpower": 7,
}

# NOTE(placeholder): 아래 생존 수치 최대치·초기치는 MVP 플레이테스트 기준 기본값이며
# 세부 밸런스 확정 후 데이터 테이블/리소스로 분리한다.
const MIN_VITAL: int = 0
const DEFAULT_MAX_HP: int = 100
const DEFAULT_START_HP: int = 100
const DEFAULT_MAX_STRESS: int = 100    # 0 = 안정, 100 = 한계 (단계형 임계치 추후 확정)
const DEFAULT_START_STRESS: int = 0    # 화면에는 정신력(max_stress - stress)으로 보이므로 정신력 100에서 시작한다
const DEFAULT_MAX_HUNGER: int = 100    # 100 = 포만, 0 = 굶주림
const DEFAULT_START_HUNGER: int = 85   # 식량 사용 여지 확보
const DEFAULT_MAX_THIRST: int = 100    # 100 = 수분 충분, 0 = 탈수
const DEFAULT_START_THIRST: int = 85   # 수분 보충 여지 확보

# GDD v0.3 환경·체온·감염 상태
const DEFAULT_OUTDOOR_TEMP: float = 20.0
const MIN_OUTDOOR_TEMP: float = -20.0
const MAX_OUTDOOR_TEMP: float = 40.0
const DAILY_OUTDOOR_TEMP_DROP: float = 1.0
const THAW_EVE_TEMP: float = 12.0 # 목표일 전날의 외기. 목표일에는 처음 기온으로 돌아온다
const DEFAULT_BODY_TEMP: float = 36.5
# 밤사이 체온 변화: 체감 온도(외기 + 보온)가 이 값 미만이면 표의 폭만큼 떨어지고, 가장 따뜻한 줄 이상이면 정상 체온으로 돌아온다.
const BODY_TEMP_DROP_TABLE: Array = [[-5.0, 0.7], [4.0, 0.45], [10.0, 0.2], [14.0, 0.1]]
const BODY_TEMP_RECOVER_STEP: float = 0.3
const WARMTH_SHELTER: float = 8.0
const WARMTH_CAVE: float = 8.0
const WARMTH_CAMPFIRE: float = 10.0
const MIN_BODY_TEMP: float = 30.0
const MAX_BODY_TEMP: float = 42.0
const LEGACY_POLLUTION_TO_INFECTION: float = 0.5 # 구버전 오염 수치를 감염으로 바꾸는 비율
const MIN_INFECTION: int = 0
const MAX_INFECTION: int = 100
const DEFAULT_START_INFECTION: int = 0
const DAILY_INFECTION_GROWTH: int = 5
# V2-18 감염 단계 시작값과 단계별 효과
const INFECTION_STAGE_INFECTED: int = 30 # 자연 증가 시작, 판정 -1, 씻기 불가
const INFECTION_STAGE_WORSE: int = 50 # 민첩 -1
const INFECTION_STAGE_SEVERE: int = 70 # 판정 -2, 하루 체력 감소
const INFECTION_STAGE_CRITICAL: int = 100
const INFECTION_SEVERE_HP_LOSS: int = 5
const INFECTION_CRITICAL_HP_LOSS: int = 10
const INFECTION_SUPPRESS_DAYS: int = 2 # 약을 먹은 뒤 자연 증가가 멈추는 날 수
const WASH_INFECTION_REDUCTION: int = 10
const INFECTION_STAGE_LABELS: Dictionary = {&"latent": "잠복", &"infected": "진행", &"worse": "악화", &"severe": "중증", &"critical": "위독"}
const DEFAULT_CAMPFIRE_TEMP_GAIN: float = 1.0 # 불 피우기와 불멍이 각각 올리는 체온
const CAMPFIRE_MAX_BODY_TEMP: float = 37.0

# ==============================================================================
# 상태 필드
# ==============================================================================
var day: int = DEFAULT_START_DAY
var target_survival_days: int = DEFAULT_TARGET_SURVIVAL_DAYS
var game_mode: StringName = GAME_MODE_SURVIVAL_DAYS
var difficulty: StringName = DEFAULT_DIFFICULTY
var _hunger_drain_carry: int = 0 # 난이도 배율로 생긴 1 미만 감소분(1/100 단위)
var _thirst_drain_carry: int = 0
var ending_achieved: bool = false
var ending_reason: String = ""
var ending_id: StringName = &"" # EndingSystem.ENDING_IDS 중 하나. 구버전 세이브는 비어 있다
var ending_progress: Dictionary = EndingSystem.make_default_progress()
var event_story: Dictionary = EventStory.make_default() # 며칠 뒤로 이어질 이벤트
var companions: Dictionary = CompanionSystem.make_default() # 함께 다니는 개와 사람
var max_ap: int = DEFAULT_MAX_AP
var current_ap: int = DEFAULT_MAX_AP
var ap_time_vital_drain_enabled: bool = true
var turn_end_vital_drain_enabled: bool = true
var _applying_ap_vital_drain: bool = false
var max_hp: int = DEFAULT_MAX_HP
var hp: int = DEFAULT_START_HP
var max_stress: int = DEFAULT_MAX_STRESS
var stress: int = DEFAULT_START_STRESS
var max_hunger: int = DEFAULT_MAX_HUNGER
var hunger: int = DEFAULT_START_HUNGER
var max_thirst: int = DEFAULT_MAX_THIRST
var thirst: int = DEFAULT_START_THIRST
var outdoor_temp: float = DEFAULT_OUTDOOR_TEMP
var body_temp: float = DEFAULT_BODY_TEMP
var infection: int = DEFAULT_START_INFECTION
var infection_suppressed_days: int = 0
var died_of_infection: bool = false
var by_fire: bool = false # 지금 불이 타는 칸(온천 포함)에 있는지. HexGrid.sync_shelter_state가 맞춘다. 저장하지 않는다
var fire_rest_day: int = 0 # 마지막으로 불멍한 날 (하루 한 번)
var overtime_day: int = 0 # 마지막으로 무리한 날
var overtime_used: int = 0 # 그날 무리한 횟수
var overtime_streak: int = 0 # 이어서 무리한 횟수
var camp_context: Dictionary = {} # 이번 밤 잠자리: {"campfire": bool, "cave": bool, "tent": bool}
var dev_mode: bool = false # 세이브가 아니라 기기 설정(settings.cfg)에서 온다
var balance_overrides: Dictionary = {}
var light_move_day: int = 0 # 등산 스틱으로 행동력을 돌려받은 마지막 날 (하루 한 번)
var move_spawn_day: int = 0 # 이동 중 적이 마지막으로 나타난 날 (하루 1체 제한)
# 거점(주택/텐트) 보유 여부: 거점이 없을 때만 모닥불(AP 1) 체온 회복 사용 가능
var has_shelter: bool = false
var at_camp: bool = false # 생존자 캠프 칸에 서 있는지. HexGrid.sync_shelter_state가 맞춘다
var crisis_from_day: int = 0 # 이 날보다 먼저 시작하는 위기는 오지 않는다. 위기가 없던 세이브를 이어 할 때 예고 기간을 준다
var next_horde_dir: int = -1 # 예고된 다음 좀비 떼 접근 방위 (HexGrid.AXIAL_DIRECTIONS 순번, -1이면 미결정)
var last_frostbite_loss: int = 0 # 지난밤 한파로 잃은 체력 (표시용)
var last_rest_report: Dictionary = {} # 지난밤 체력 변화 내역 (RestRecovery.build_report)

# GDD v0.3 4단계: 저장 모드(normal / ironman), 저장 당시 좌표, 기록 로그, 로케일
var save_mode: StringName = SAVE_MODE_NORMAL
var saved_coord: Vector2i = Vector2i.ZERO
var has_saved_coord: bool = false
var world_seed: int = DEFAULT_WORLD_SEED
var world_seed_code: String = ""
var run_records: Dictionary = DEFAULT_RUN_RECORDS.duplicate(true)
var locale: String = "ko"
# Phase 2 동적 확장·방문·POI 고갈 진행도 스냅샷 (save_mvp.json 직렬화용)
var _tile_progress: Dictionary = {}

# GDD [STAT-01]: 기본 스탯과 버프/디버프 오프셋 분리 관리
var base_stats: Dictionary = DEFAULT_BASE_STATS.duplicate(true)
var stat_modifiers: Dictionary = {
	"strength": 0,
	"agility": 0,
	"investigation": 0,
	"medicine": 0,
	"finesse": 0,
	"willpower": 0,
}

# 행동에 따른 성장(StatGrowth): 다음 단계까지 쌓은 경험과 오늘 얻은 경험. 오른 몫은 base_stats에 들어 있고 새 회차에는 모두 처음으로 돌아간다.
var stat_exp: Dictionary = {}
var stat_exp_today: Dictionary = {}
var first_guide_done: Dictionary = {} # 이번 회차에 끝낸 첫 플레이 안내 (FirstGuide의 id)

# 장비·유물·활성 효과·상태이상에서 온 보정 중 stat_modifiers에 이미 반영된 몫 (중복 적용·해제 누락 방지)
var _applied_source_mods: Dictionary = {}

# items.json 단일 스키마 기반 카드 인스턴스 목록 (예: {"id": "knife", "durability": 10})
var _cards: Array[Dictionary] = []
# Phase 3 장비 3칸 (weapon / armor / accessory)
var _equipped_items: Dictionary = {
	"weapon": {},
	"armor": {},
	"accessory": {},
}
# B-01 활성 효과(버프/패시브/디버프) 목록: {"id", "label", "category", "remaining_turns", "detail"}
var _active_effects: Array[Dictionary] = []
# Phase 2 적 도감(Enemy Intel) 조우/처치 기록: {"zombie": {"count": 1, "defeated": 1, "last_day": 2}}
var _encountered_enemies: Dictionary = {}
var _discovered_traits: Dictionary = {} # 직접 겪어 도감에 열린 특징 {trait_id: true}
# 시안 B 유물함(Reliquary): [{"id", "name", "desc", "scavenge_bonus_pct", "defense_bonus", "attack_bonus", "flee_bonus_pct", "<스탯>_bonus"}]
var _relics: Array[Dictionary] = []
var _unseen_relic_ids: Array[String] = [] # 얻은 뒤 아직 유물 탭에서 보지 않은 것

# TODO(향후 확장 placeholder - 별도 모듈/확정 후 연결):
# - 체온(temperature) 및 상태이상(출혈/식중독/감염/부상/저체온): GDD [C-01], [C-04]
# - 캐릭터 주요 8개 스탯(힘/민첩/의술 등): GDD [C-06]
# - 현재 헥스 좌표, 시야/Fog, 흔적 및 추적자 상태: GDD [M-03], [T-03]
# - 미니 턴제 주사위 전투 세션 및 명중·피해·회피 공식: GDD [B-01]~[B-04]

func _ready() -> void:
	if _cards.is_empty() and day == DEFAULT_START_DAY:
		grant_starting_items(false)


# ==============================================================================
# 초기화 및 신규 회차 시작 (초기 지급 아이템: 음식·나뭇가지·생수)
# ==============================================================================
func grant_starting_items(emit_signal: bool = true) -> Array[Dictionary]:
	var granted: Array[Dictionary] = []
	for item_template: Dictionary in DEFAULT_STARTING_ITEMS:
		var card_copy: Dictionary = item_template.duplicate(true)
		_cards.append(card_copy)
		granted.append(card_copy.duplicate(true))
	if emit_signal:
		_emit_inventory_changed()
	return granted


func start_new_run(emit_signals: bool = true, grant_starter_kit: bool = true) -> void:
	reset_state(false, grant_starter_kit)
	if emit_signals:
		ap_changed.emit(current_ap, max_ap)
		_emit_inventory_changed()
		_emit_vitals_changed()
		stats_changed.emit(get_core_stat_details())
		day_advanced.emit(day)


func reset_state(emit_signals: bool = true, grant_starter_kit: bool = false) -> void:
	day = DEFAULT_START_DAY
	set_difficulty(difficulty) # 다시 시작은 고른 난이도를 유지한다
	ending_achieved = false
	ending_reason = ""
	ending_id = &""
	ending_progress = EndingSystem.make_default_progress()
	event_story = EventStory.make_default()
	companions = CompanionSystem.make_default()
	_applying_ap_vital_drain = false
	max_hp = DEFAULT_MAX_HP
	hp = DEFAULT_START_HP
	max_stress = DEFAULT_MAX_STRESS
	stress = DEFAULT_START_STRESS
	max_hunger = DEFAULT_MAX_HUNGER
	hunger = DEFAULT_START_HUNGER
	max_thirst = DEFAULT_MAX_THIRST
	thirst = DEFAULT_START_THIRST
	outdoor_temp = DEFAULT_OUTDOOR_TEMP
	body_temp = DEFAULT_BODY_TEMP
	infection = DEFAULT_START_INFECTION
	infection_suppressed_days = 0
	died_of_infection = false
	move_spawn_day = 0
	light_move_day = 0
	has_shelter = false
	at_camp = false
	by_fire = false
	overtime_day = 0
	fire_rest_day = 0
	overtime_used = 0
	overtime_streak = 0
	crisis_from_day = 0
	next_horde_dir = -1
	last_frostbite_loss = 0
	saved_coord = Vector2i.ZERO
	has_saved_coord = false
	run_records = DEFAULT_RUN_RECORDS.duplicate(true)
	_tile_progress.clear()
	base_stats = DEFAULT_BASE_STATS.duplicate(true)
	stat_exp.clear()
	stat_exp_today.clear()
	first_guide_done.clear()
	stat_modifiers = {}
	for key: String in CORE_STAT_KEYS:
		stat_modifiers[key] = 0
	_applied_source_mods.clear()
	_cards.clear()
	_equipped_items = {"weapon": {}, "armor": {}, "accessory": {}}
	_active_effects.clear()
	_encountered_enemies.clear()
	_discovered_traits.clear()
	_relics.clear()
	_unseen_relic_ids.clear()
	if grant_starter_kit:
		grant_starting_items(false)
	if emit_signals:
		ap_changed.emit(current_ap, max_ap)
		_emit_inventory_changed()
		equipment_changed.emit(get_equipped_items())
		_emit_vitals_changed()
		stats_changed.emit(get_core_stat_details())
		effects_changed.emit(get_active_effects())
		day_advanced.emit(day)

# ==============================================================================
# 난이도 (V2-11)
# ==============================================================================
static func normalize_difficulty(raw: Variant) -> StringName:
	var id: StringName = StringName(str(raw).strip_edges().to_lower())
	return id if DIFFICULTY_PRESETS.has(id) else DEFAULT_DIFFICULTY


static func get_difficulty_preset(id: StringName) -> Dictionary:
	return (DIFFICULTY_PRESETS[normalize_difficulty(id)] as Dictionary).duplicate()


## 난이도를 정하고 일일 행동력·목표 일수를 프리셋 값으로 맞춘다. 새 회차를 시작할 때만 쓴다.
func set_difficulty(id: StringName) -> void:
	difficulty = normalize_difficulty(id)
	var preset: Dictionary = DIFFICULTY_PRESETS[difficulty] as Dictionary
	max_ap = int(preset["max_ap"])
	current_ap = max_ap
	target_survival_days = int(preset["target_days"])
	_hunger_drain_carry = 0
	_thirst_drain_carry = 0


func get_difficulty() -> StringName:
	return difficulty


func get_difficulty_label() -> String:
	return str((DIFFICULTY_PRESETS[difficulty] as Dictionary)["label"])


## 백신을 만들 때 있어야 하는 서로 다른 의약품의 종류 수
func get_vaccine_medicine_kinds() -> int:
	return _get_difficulty_int("vaccine_medicine")


func _get_difficulty_int(key: String) -> int:
	return int((DIFFICULTY_PRESETS[difficulty] as Dictionary)[key])


## 적 출현 상한·적이 흔적을 따라올 확률에 곱하는 배율
func get_threat_multiplier() -> float:
	return float(_get_difficulty_int("enemy_count_pct")) / 100.0


## 적 체력·공격에 곱하는 배율. key는 enemy_hp_pct 또는 enemy_attack_pct이고, enemy_growth에 적힌 날부터는 그 값을 쓴다.
func get_enemy_stat_multiplier(key: String, at_day: int = 0) -> float:
	var pct: int = _get_difficulty_int(key)
	for stage: Array in (DIFFICULTY_PRESETS[difficulty] as Dictionary)["enemy_growth"]:
		if (at_day if at_day > 0 else day) >= int(stage[0]):
			pct = int(stage[1])
	return float(pct) / 100.0


## 무기·방어구가 나오는 비율 (%)
func get_gear_drop_pct() -> int:
	return _get_difficulty_int("gear_drop_pct")


func get_trade_rate_pct() -> int:
	var cut: int = mini(RELIC_TRADE_CUT_MAX_PCT, get_relic_effect("trade_cut_per_3") * floori(_relics.size() / 3.0))
	return roundi(_get_difficulty_int("trade_rate_pct") * (100 - cut) / 100.0)


func get_zero_ap_hp_penalty() -> int:
	return _get_difficulty_int("zero_ap_hp_penalty")


func get_scaled_traces_limit(base_threshold: int) -> int:
	return maxi(1, roundi(float(base_threshold * _get_difficulty_int("traces_limit_pct")) / 100.0))


## 허기·갈증 감소에 난이도 배율을 적용한다. 1 미만은 버리지 않고 다음 감소로 넘겨 누적 배율을 정확히 지킨다.
func _apply_scaled_hunger_thirst_drain(hunger_base: int, thirst_base: int) -> void:
	var pct: int = _get_difficulty_int("vital_drain_pct")
	var hunger_total: int = hunger_base * pct + _hunger_drain_carry
	var thirst_total: int = thirst_base * pct + _thirst_drain_carry
	_hunger_drain_carry = hunger_total % 100
	_thirst_drain_carry = thirst_total % 100
	hunger = clampi(hunger - floori(hunger_total / 100.0), MIN_VITAL, max_hunger)
	thirst = clampi(thirst - floori(thirst_total / 100.0), MIN_VITAL, max_thirst)


# ==============================================================================
# 행동력(AP) 및 일차 전환
# ==============================================================================
func can_consume_ap(cost: int) -> bool:
	if cost < 0:
		return false
	return current_ap >= cost

func consume_ap(cost: int, apply_time_drain: bool = true) -> bool:
	if cost < 0:
		push_warning("GameState.consume_ap: 음수 비용(%d)은 허용되지 않습니다." % cost)
		return false
	if cost == 0:
		return true
	if current_ap < cost:
		return false
	current_ap -= cost
	ap_changed.emit(current_ap, max_ap)
	if apply_time_drain and ap_time_vital_drain_enabled:
		apply_ap_time_passage_drain(cost)
	_apply_cold_wave_chill(cost)
	return true


func is_cold_wave_active() -> bool:
	var crisis: Dictionary = CrisisSystem.get_crisis(self, day)
	return not crisis.is_empty() and bool(crisis["active"]) and crisis["kind"] == CrisisSystem.COLD_WAVE


## 지금 이 자리에서 AP 1을 쓰면 내려가는 체온. 한파가 아니거나 불 곁이면 0이다.
func get_cold_ap_drop() -> float:
	if by_fire or not is_cold_wave_active():
		return 0.0
	var drop: float = get_balance("cold_ap_drop")
	if CrisisSystem.is_final_storm_active(self, day):
		drop *= CrisisSystem.FINAL_STORM_AP_CHILL_MULT
	drop *= lerpf(1.0, COLD_AP_SHELTERED_RATIO, clampf(float(get_equipment_effect("warmth")) / FULL_GEAR_WARMTH, 0.0, 1.0))
	return drop * COLD_AP_SHELTERED_RATIO if has_shelter else drop


func _apply_cold_wave_chill(ap_spent: int) -> void:
	var before: float = body_temp
	modify_body_temp(-get_cold_ap_drop() * float(ap_spent))
	if body_temp < before:
		cold_chilled.emit(before, body_temp)


# ==============================================================================
# 무리하기: 체력을 내고 AP 1을 더 얻는다. 행동력이 남아 있어도 미리 쓸 수 있고, 이때만 최대치를 넘는다. 이어서 쓸 때마다(같은 턴이든 다음 턴이든) 비용이 오르고, 한 턴 쉬면 처음 값으로 돌아온다
# ==============================================================================
func _get_overtime_streak() -> int:
	return overtime_streak if overtime_day >= day - 1 else 0


func get_overtime_used_today() -> int:
	return overtime_used if overtime_day == day else 0


func get_overtime_hp_cost() -> int:
	return roundi(get_balance("overtime_hp") + get_balance("overtime_hp_step") * float(_get_overtime_streak()))


func get_overtime_block_reason() -> StringName:
	if not is_alive():
		return &"player_dead"
	if is_victory():
		return &"already_victory"
	if get_relic_effect("no_overtime") > 0:
		return &"overtime_tool_belt"
	if get_overtime_used_today() >= int(get_balance("overtime_per_turn")):
		return &"overtime_used"
	return &"" if hp > get_overtime_hp_cost() else &"overtime_low_hp"


func use_overtime() -> Dictionary:
	var reason: StringName = get_overtime_block_reason()
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var cost: int = get_overtime_hp_cost()
	overtime_streak = _get_overtime_streak() + 1
	overtime_used = get_overtime_used_today() + 1
	overtime_day = day
	apply_vital_deltas(-cost)
	current_ap += 1
	ap_changed.emit(current_ap, max_ap)
	return {"ok": true, "reason": &"", "hp_cost": cost, "next_hp_cost": get_overtime_hp_cost()}


## AP 실제 소모에 따른 시간 경과 허기·갈증 소폭 감소 (0 하한 클램프, 재귀/중복 차감 방어).
func apply_ap_time_passage_drain(ap_spent: int) -> Dictionary:
	if ap_spent <= 0 or not ap_time_vital_drain_enabled or _applying_ap_vital_drain:
		return {"applied": false, "hunger_delta": 0, "thirst_delta": 0}
	_applying_ap_vital_drain = true
	var prev_hunger: int = hunger
	var prev_thirst: int = thirst
	_apply_scaled_hunger_thirst_drain(ap_spent * AP_HUNGER_DRAIN_PER_AP, ap_spent * AP_THIRST_DRAIN_PER_AP)
	var changed: bool = hunger != prev_hunger or thirst != prev_thirst
	_applying_ap_vital_drain = false
	if changed:
		_emit_vitals_changed()
	return {
		"applied": changed,
		"ap_spent": ap_spent,
		"hunger_delta": hunger - prev_hunger,
		"thirst_delta": thirst - prev_thirst,
	}

## 회복은 최대치까지다. 방금 쓴 행동력을 돌려줄 때(is_refund)는 무리해서 넘긴 만큼도 그대로 돌려준다.
func restore_ap(amount: int, is_refund: bool = false) -> void:
	if amount < 0:
		push_warning("GameState.restore_ap: 음수 회복량(%d)은 허용되지 않습니다." % amount)
		return
	if amount == 0:
		return
	var next_ap: int = current_ap + amount if is_refund else maxi(current_ap, mini(current_ap + amount, max_ap)) # 무리해서 넘긴 행동력을 깎지 않는다
	if next_ap != current_ap:
		current_ap = next_ap
		ap_changed.emit(current_ap, max_ap)

func refill_ap(force_emit: bool = false) -> void:
	if force_emit or current_ap != max_ap:
		current_ap = max_ap
		ap_changed.emit(current_ap, max_ap)

## 전투 진입/반영 시 AP 1을 강제 소모하고, AP가 0 이하이면 대신 난이도별 HP(보통 20)를 차감(0 하한 클램프)한다.
func consume_combat_entry_cost() -> Dictionary:
	if current_ap >= COMBAT_ENTRY_AP_COST:
		consume_ap(COMBAT_ENTRY_AP_COST)
		return {
			"ap_spent": COMBAT_ENTRY_AP_COST,
			"hp_penalty": 0,
			"is_alive": is_alive(),
		}
	var before_hp: int = hp
	var penalty: int = get_zero_ap_hp_penalty()
	apply_vital_deltas(-penalty, 0, 0, 0)
	return {
		"ap_spent": 0,
		"hp_penalty": maxi(0, before_hp - hp),
		"requested_hp_penalty": penalty,
		"is_alive": is_alive(),
	}

## v0.3.6: 허기·갈증·체온 임계치 이하 여부 및 연동 HP 감소량을 계산한다.
func compute_vital_threshold_hp_loss(at_hunger: int = hunger, at_thirst: int = thirst, at_temp: float = body_temp) -> Dictionary:
	var reasons: Array[StringName] = []
	var total_loss: int = TURN_END_HP_DRAIN
	if at_hunger <= HUNGER_HP_LOSS_THRESHOLD:
		total_loss += get_vital_penalty(&"hunger")
		reasons.append(&"hunger")
	if at_thirst <= THIRST_HP_LOSS_THRESHOLD:
		total_loss += get_vital_penalty(&"thirst")
		reasons.append(&"thirst")
	if at_temp <= BODY_TEMP_HP_LOSS_LOW:
		total_loss += VITAL_THRESHOLD_HP_PENALTY
		reasons.append(&"hypothermia")
	elif at_temp >= BODY_TEMP_HP_LOSS_HIGH:
		total_loss += VITAL_THRESHOLD_HP_PENALTY
		reasons.append(&"hyperthermia")
	return {
		"hp_loss": total_loss,
		"reasons": reasons,
		"any_threshold_breached": not reasons.is_empty(),
	}


## 턴 종료 때 그 이유 하나로 잃는 체력
func get_vital_penalty(reason: StringName) -> int:
	return int(get_balance("starve_hp")) if reason == &"hunger" or reason == &"thirst" else VITAL_THRESHOLD_HP_PENALTY


## 하룻밤의 체력 변화 내역. 값은 밤사이 변화가 끝난 뒤의 상태이고, 출혈만 잠들 때의 체력으로 정한다.
func _build_rest_report(ap: int, start_hp: int, at_hunger: int, at_thirst: int, at_temp: float, at_infection: int, frostbite: int, night_day: int = -1) -> Dictionary:
	var factors: Array[StringName] = []
	var losses: Array[Dictionary] = []
	for id: StringName in compute_vital_threshold_hp_loss(at_hunger, at_thirst, at_temp)["reasons"]:
		factors.append(id)
		losses.append({"id": id, "amount": get_vital_penalty(id)})
	if frostbite > 0:
		factors.append(&"frostbite")
		losses.append({"id": &"frostbite", "amount": frostbite})
	var stage: StringName = get_infection_stage(at_infection)
	if stage != &"latent":
		factors.append(stage)
	if get_infection_daily_hp_loss(at_infection) > 0:
		losses.append({"id": stage, "amount": get_infection_daily_hp_loss(at_infection)})
	if stress >= HIGH_STRESS_THRESHOLD:
		factors.append(&"high_stress")
	if has_food_poisoning():
		factors.append(&"food_poisoning")
	var check_day: int = day if night_day < 0 else night_day
	if CrisisSystem.is_lull_active(self, check_day):
		factors.append(&"lull")
	if is_bleeding(start_hp) and not _has_effect(RestRecovery.BLEEDING_STOPPED_ID):
		losses.append({"id": &"bleeding", "amount": _get_difficulty_int("sleep_bleed")})
	return RestRecovery.build_report(ap, _get_difficulty_int("sleep_hp"), _get_difficulty_int("sleep_hp_per_ap"), factors, losses)


## 지금 턴을 끝내면 체력이 어떻게 바뀌는지 미리 계산한다. camp는 잠자리 정보(camp_context)다.
func preview_rest(camp: Dictionary = {}) -> Dictionary:
	var pct: int = _get_difficulty_int("vital_drain_pct")
	var next_hunger: int = maxi(MIN_VITAL, hunger - floori(float(int(get_balance("sleep_hunger")) * pct + _hunger_drain_carry) / 100.0))
	var next_thirst: int = maxi(MIN_VITAL, thirst - floori(float(_get_sleep_thirst_drain() * pct + _thirst_drain_carry) / 100.0))
	var next_infection: int = infection + get_night_infection_gain()
	var prev_camp: Dictionary = camp_context
	camp_context = camp
	var next_temp: float = clampf(body_temp + get_overnight_body_temp_shift(day), MIN_BODY_TEMP, MAX_BODY_TEMP)
	var frostbite: int = CrisisSystem.get_frostbite_loss(self, get_felt_temp(day), day)
	camp_context = prev_camp
	var report: Dictionary = _build_rest_report(current_ap, hp, next_hunger, next_thirst, next_temp, next_infection, frostbite, day)
	report["body_temp"] = next_temp
	report["frostbite"] = frostbite
	report["hp_delta"] = RestRecovery.get_next_hp(hp, max_hp, report) - hp
	return report


func _get_sleep_thirst_drain() -> int:
	return maxi(0, int(get_balance("sleep_thirst")) - get_relic_effect("sleep_thirst_relief"))


func is_bleeding(at_hp: int = hp) -> bool:
	return at_hp > 0 and at_hp * 100 <= max_hp * BLEEDING_HP_PCT


func _has_effect(id: String) -> bool:
	return _active_effects.any(func(eff: Dictionary) -> bool: return str(eff.get("id", "")) == id)


func has_food_poisoning() -> bool:
	return _has_effect(RestRecovery.FOOD_POISONING_ID)


## 붕대·구급상자로 그날 밤의 출혈을 막는다. 전투 중에는 체력이 나중에 반영되므로 지금 출혈이 아니어도 기억해 둔다.
func stop_bleeding() -> void:
	add_active_effect(RestRecovery.BLEEDING_STOPPED_ID, "지혈", EFFECT_CATEGORY_BUFF, 1, "오늘 밤은 출혈로 체력이 줄지 않습니다")


## 식중독에 걸린다. 이미 걸려 있으면 남은 날을 처음 값으로 되돌린다.
func contract_food_poisoning() -> void:
	add_active_effect(RestRecovery.FOOD_POISONING_ID, "식중독", EFFECT_CATEGORY_DEBUFF, RestRecovery.FOOD_POISONING_NIGHTS,
		"음식의 체력·허기 회복 %d%% · 수면 회복 %d%%" % [RestRecovery.FOOD_POISONING_FOOD_PCT, RestRecovery.FACTOR_PCT[&"food_poisoning"]])


func advance_day(emit_ap_on_day_start: bool = true) -> int:
	var rest_ap: int = current_ap
	var hp_before_night: int = hp
	last_rest_report = {}
	day += 1
	stat_exp_today.clear()
	run_records["days_survived"] = maxi(int(run_records.get("days_survived", 1)), day)
	# GDD v0.3.6: 완만한 외기 온도 하강(0.6℃/일), 저온 노출 시 체온 점진 하강,
	# 그리고 허기·갈증·체온 임계치 이하 시에만 HP 감소를 연동한다.
	var vitals_dirty: bool = false
	# 지난밤의 추위는 기온을 새 날로 바꾸기 전에 정한다. 그래야 턴 종료 창의 예상과 같다
	var body_shift: float = get_overnight_body_temp_shift(day - 1)
	last_frostbite_loss = CrisisSystem.get_frostbite_loss(self, get_felt_temp(day - 1), day - 1)
	camp_context = {} # 잠자리 정보는 그 밤에만 쓴다
	var next_outdoor: float = clampf(outdoor_temp - get_balance("daily_temp_drop") * float(_get_difficulty_int("outdoor_drop_pct")) / 100.0, MIN_OUTDOOR_TEMP, MAX_OUTDOOR_TEMP)
	var prev_crisis_for_temp: Dictionary = CrisisSystem.get_crisis(self, day - 1)
	var curr_crisis_for_temp: Dictionary = CrisisSystem.get_crisis(self, day)
	var cold_just_ended: bool = bool(prev_crisis_for_temp.get("active", false)) and prev_crisis_for_temp.get("kind") == CrisisSystem.COLD_WAVE and (curr_crisis_for_temp.is_empty() or not bool(curr_crisis_for_temp.get("active", false)) or curr_crisis_for_temp.get("kind") != CrisisSystem.COLD_WAVE)
	if cold_just_ended:
		next_outdoor = maxf(next_outdoor, CrisisSystem.COLD_RECOVERY_TEMP)
	next_outdoor = maxf(next_outdoor, _get_thaw_temp())
	if not is_equal_approx(next_outdoor, outdoor_temp):
		outdoor_temp = next_outdoor
		vitals_dirty = true
	if last_frostbite_loss > 0:
		hp = maxi(MIN_VITAL, hp - last_frostbite_loss)
		vitals_dirty = true
	if CrisisSystem.get_crisis(self, day).get("active", false) != CrisisSystem.get_crisis(self, day - 1).get("active", false):
		vitals_dirty = true # 한파가 시작되거나 끝나면 표시하는 외기가 바뀐다
	if not is_zero_approx(body_shift):
		body_temp = clampf(body_temp + body_shift, MIN_BODY_TEMP, MAX_BODY_TEMP)
		vitals_dirty = true
	if infection_suppressed_days > 0:
		infection_suppressed_days -= 1
		vitals_dirty = true
	elif get_night_infection_gain() > 0:
		infection += get_night_infection_gain()
		vitals_dirty = true
	if turn_end_vital_drain_enabled:
		var prev_hunger: int = hunger
		var prev_thirst: int = thirst
		_apply_scaled_hunger_thirst_drain(int(get_balance("sleep_hunger")), _get_sleep_thirst_drain())
		if hunger != prev_hunger or thirst != prev_thirst:
			vitals_dirty = true
		var hp_pen_info: Dictionary = compute_vital_threshold_hp_loss()
		var hp_loss: int = maxi(0, int(hp_pen_info.get("hp_loss", 0)))
		if hp_loss > 0:
			var next_hp: int = clampi(hp - hp_loss, MIN_VITAL, max_hp)
			if next_hp != hp:
				hp = next_hp
				vitals_dirty = true
		var infection_loss: int = get_infection_daily_hp_loss()
		if infection_loss > 0 and hp > MIN_VITAL:
			hp = maxi(MIN_VITAL, hp - infection_loss)
			died_of_infection = hp <= MIN_VITAL
			vitals_dirty = true
		last_rest_report = _build_rest_report(rest_ap, hp_before_night, hunger, thirst, body_temp, infection, last_frostbite_loss, day - 1)
		if hp > MIN_VITAL:
			hp = RestRecovery.get_next_hp(hp_before_night, max_hp, last_rest_report)
			vitals_dirty = true
		last_rest_report["hp_delta"] = hp - hp_before_night
	# TODO(밸런스 미확정 placeholder):
	# - 야외 캠핑 기습/AP 회복 감소 규칙 (GDD [T-04])
	# - 흔적에 따른 추적자 전진 판정 (GDD [T-03])
	tick_active_effects(true)
	refill_ap(emit_ap_on_day_start)
	if vitals_dirty:
		_emit_vitals_changed()
	day_advanced.emit(day)
	if not _try_trigger_day_goal_ending() and is_victory():
		victory_achieved.emit(day, target_survival_days)
	return day


## 목표일 아침 해돋이와 함께 기온이 풀린다. 최후의 대폭풍이 켜져 있으면 전날(49일차)은 해빙하지 않고 극한 한파를 유지한다.
func _get_thaw_temp() -> float:
	if is_endless_mode() or target_survival_days <= 0 or day < target_survival_days:
		return MIN_OUTDOOR_TEMP
	return DEFAULT_OUTDOOR_TEMP


func is_thaw_eve() -> bool:
	return not is_endless_mode() and target_survival_days > 1 and day == target_survival_days - 1 and not CrisisSystem.is_final_storm_active(self, day)


## 전투에서 적이 한 체 늘 때마다 오르는 포위 보정의 한도
func get_surround_max() -> int:
	return 0 if get_relic_effect("ignore_surround") > 0 else _get_difficulty_int("surround_max")


## 그날의 위기. 없으면 빈 Dictionary (CrisisSystem.get_crisis 참고)
func get_crisis() -> Dictionary:
	return CrisisSystem.get_crisis(self, day)


## 한파까지 반영한 실제 외기. outdoor_temp는 한파를 뺀 기준값이다.
func get_outdoor_temp(at_day: int = day) -> float:
	return CrisisSystem.get_outdoor_temp(self, outdoor_temp, at_day)


## 외기 온도에 방한복·모닥불·거점·동굴 보온을 더한 체감 온도. 거점과 동굴은 겹치지 않는다.
func get_felt_temp(at_day: int = day) -> float:
	var warmth: float = float(get_relic_effect("warmth")) + float(get_equipment_effect("warmth"))
	if bool(camp_context.get("cave", false)):
		warmth += WARMTH_CAVE
	elif has_shelter or bool(camp_context.get("tent", false)):
		warmth += WARMTH_SHELTER
	if bool(camp_context.get("campfire", false)):
		warmth += WARMTH_CAMPFIRE + float(get_relic_effect("campfire_warmth"))
	return get_outdoor_temp(at_day) + warmth


func get_overnight_body_temp_shift(at_day: int = day) -> float:
	# 모닥불 옆에서 자면 추위와 상관없이 체온이 감소하지 않고, 정상 체온까지 sleep_fire_temp만큼 돌아온다.
	if bool(camp_context.get("campfire", false)):
		return clampf(DEFAULT_BODY_TEMP - body_temp, 0.0, get_balance("sleep_fire_temp"))
	var felt: float = get_felt_temp(at_day)
	for row: Array in BODY_TEMP_DROP_TABLE:
		if felt < float(row[0]):
			return -float(row[1])
	return clampf(DEFAULT_BODY_TEMP - body_temp, -BODY_TEMP_RECOVER_STEP, BODY_TEMP_RECOVER_STEP)


func get_balance_default(key: String) -> float:
	match key:
		"trust_goal":
			return float(_get_difficulty_int("trust_goal"))
		"growth_cap":
			return float(_get_difficulty_int("growth_max"))
		"growth_cap_combat":
			return float(_get_difficulty_int("combat_growth_max"))
		"overtime_hp": # 행동력 없이 싸울 때 잃는 체력과 같아야, 싸우기 전에 무리하는 것이 공짜 이득이 되지 않는다
			return float(get_zero_ap_hp_penalty())
	return float(BALANCE_PARAMS[key]["default"])


## 개발자 모드에서 바꾼 값이 있으면 그 값을, 아니면 기본값을 쓴다.
func get_balance(key: String) -> float:
	var spec: Dictionary = BALANCE_PARAMS[key]
	if not dev_mode or not balance_overrides.has(key):
		return get_balance_default(key)
	return clampf(float(balance_overrides[key]), float(spec["min"]), float(spec["max"]))


func set_dev_options(enabled: bool, overrides: Dictionary) -> void:
	var gear_before: Dictionary = get_equipment_bonuses()
	dev_mode = enabled
	balance_overrides = overrides.duplicate()
	Tuning.set_overrides(overrides if enabled else {})
	if get_equipment_bonuses() != gear_before: # 끼고 있는 장비의 수치를 바꿨다
		_sync_source_stat_modifiers()


## V2-11: 일차 정산 시 목표 생존 일수 달성 조건을 검사해 기본 엔딩을 확정한다.
## - 목표 일수 모드: 목표 일수 도달 시 승리 (거점 보유 "캠프 정착" / 미보유 "무사 귀환")
## - 무한 엔딩 모드: 일수 도달만으로는 승리하지 않으며, 거점까지 확보했을 때 "캠프 정착"
func _try_trigger_day_goal_ending() -> bool:
	if ending_achieved or not is_alive() or target_survival_days <= 0 or day < target_survival_days:
		return false
	if is_endless_mode() and not has_shelter:
		return false
	var ending_name: String = ENDING_REASON_CAMP_SETTLED if has_shelter else ENDING_REASON_SAFE_RETURN
	ending_id = EndingSystem.ENDING_SURVIVAL
	return trigger_ending_victory("%s (%d일 생존 달성)" % [ending_name, target_survival_days])

# ==============================================================================
# 인벤토리 카드 관리 (MAX_CARDS = 20칸)
# ==============================================================================
func get_card_count() -> int:
	return _cards.size()

## 가방에서 차지하는 칸 수. 한도는 낱개 수(get_card_count)가 아니라 이 값으로 따진다.
func get_slot_count() -> int:
	return StackLimits.count_slots(_cards)

## removed_indices의 카드를 빼고 added 카드를 넣었을 때의 칸 수. 가방은 바꾸지 않는다.
func get_slot_count_after(removed_indices: Array, added: Array) -> int:
	var after: Array = []
	for i: int in range(_cards.size()):
		if not removed_indices.has(i):
			after.append(_cards[i])
	after.append_array(added)
	return StackLimits.count_slots(after)

func get_strength_card_limit_bonus() -> int:
	var eff_str: int = get_effective_stat("strength")
	var default_str: int = int(DEFAULT_BASE_STATS.get("strength", 2))
	return (eff_str - default_str) * CARD_LIMIT_PER_STRENGTH

func get_card_limit() -> int:
	# 기본 MAX_CARDS(20칸) + 근력 보정 (하한 10 ~ 상한 30 안전 클램프)
	var adjusted: int = MAX_CARDS + get_strength_card_limit_bonus()
	return clampi(adjusted, MIN_CARD_LIMIT, MAX_CARD_LIMIT_CAP)

func get_remaining_card_capacity() -> int:
	return maxi(0, get_card_limit() - get_slot_count())

func has_card_capacity(count: int = 1) -> bool:
	if count < 0:
		return false
	return get_slot_count() + count <= get_card_limit() # count는 새로 쓰는 칸 수

func is_over_card_limit() -> bool:
	return get_slot_count() > get_card_limit()

func can_move_with_inventory() -> bool:
	# 정지 시에는 한도를 넘길 수 있지만, 이동하려면 한도 칸 수 이하여야 한다
	return not is_over_card_limit()

func get_cards() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for card: Dictionary in _cards:
		snapshot.append(card.duplicate(true))
	return snapshot

## 인벤토리 특정 인덱스의 카드를 제자리에서 갱신한다 (물통 잔량 감소/비우기 등).
func update_card_at(index: int, updated_card: Dictionary) -> bool:
	if index < 0 or index >= _cards.size() or updated_card.is_empty():
		return false
	var card_id: String = str(updated_card.get("id", "")).strip_edges()
	if card_id.is_empty():
		return false
	var normalized: Dictionary = updated_card.duplicate(true)
	normalized["id"] = card_id
	_cards[index] = normalized
	_emit_inventory_changed()
	return true


## 배낭 탭용 읽기·검증 헬퍼 (확정 조합/분해 재료 검증, RNG 없음)
func get_card_at(index: int) -> Dictionary:
	if index < 0 or index >= _cards.size():
		return {}
	return _cards[index].duplicate(true)


## 조합·분해가 중간에 실패했을 때 실행 전 인벤토리로 되돌린다.
func restore_cards(snapshot: Array) -> void:
	_cards.clear()
	for card: Variant in snapshot:
		_cards.append((card as Dictionary).duplicate(true))
	_emit_inventory_changed()


func count_cards_by_id(card_id: String) -> int:
	var target: String = card_id.strip_edges()
	if target.is_empty():
		return 0
	var total: int = 0
	for card: Dictionary in _cards:
		if str(card.get("id", "")) == target:
			total += 1
	return total


func has_required_cards(required_ids: Array) -> Dictionary:
	var needed: Dictionary = {}
	for raw_id: Variant in required_ids:
		var cid: String = str(raw_id).strip_edges()
		if cid.is_empty():
			continue
		needed[cid] = int(needed.get(cid, 0)) + 1

	var available: Dictionary = {}
	for card: Dictionary in _cards:
		var cid: String = str(card.get("id", ""))
		available[cid] = int(available.get(cid, 0)) + 1

	var missing: Array[String] = []
	for req_key: Variant in needed.keys():
		var cid: String = str(req_key)
		var req_cnt: int = int(needed[req_key])
		var have_cnt: int = int(available.get(cid, 0))
		if have_cnt < req_cnt:
			for _m: int in range(req_cnt - have_cnt):
				missing.append(cid)

	return {
		"ok": missing.is_empty(),
		"needed": needed,
		"available": available,
		"missing": missing,
	}


func add_card(card: Dictionary, allow_overflow: bool = true) -> bool:
	if card.is_empty():
		push_warning("GameState.add_card: 빈 카드 Dictionary는 추가할 수 없습니다.")
		return false
	var card_id: String = str(card.get("id", "")).strip_edges()
	if card_id.is_empty():
		push_warning("GameState.add_card: 유효한 카드 id가 필요합니다.")
		return false
	if card.has("durability") and int(card.get("durability", 0)) < 0:
		push_warning("GameState.add_card: 음수 내구도(%s)는 허용되지 않습니다." % str(card.get("durability")))
		return false
	if not allow_overflow and get_slot_count_after([], [card]) > get_card_limit():
		return false
	var normalized: Dictionary = card.duplicate(true)
	normalized["id"] = card_id
	_normalize_charges(normalized)
	_cards.append(normalized)
	if card_id == "radio_clue":
		EndingSystem.record_radio_clue(self) # 카드를 써 버려도 구조 신호의 단서는 남는다
	EndingSystem.record_obtained(ending_progress, card_id)
	_emit_inventory_changed()
	return true

func remove_card_at(index: int) -> Dictionary:
	if index < 0 or index >= _cards.size():
		return {}
	var removed: Dictionary = _cards[index].duplicate(true)
	_cards.remove_at(index)
	_emit_inventory_changed()
	return removed

func remove_card_by_id(card_id: String) -> bool:
	var normalized_id: String = card_id.strip_edges()
	if normalized_id.is_empty():
		return false
	for i: int in range(_cards.size()):
		if str(_cards[i].get("id", "")).strip_edges() == normalized_id:
			_cards.remove_at(i)
			_emit_inventory_changed()
			return true
	return false

func clear_cards() -> void:
	if _cards.is_empty():
		return
	_cards.clear()
	_emit_inventory_changed()

func _emit_inventory_changed() -> void:
	inventory_changed.emit(get_slot_count(), get_card_limit(), is_over_card_limit())


# ==============================================================================
# 핵심 6대 스탯 및 버프/디버프 오프셋 관리 (GDD [STAT-01]~[STAT-03])
# ==============================================================================
func get_core_stat_keys() -> Array[String]:
	return CORE_STAT_KEYS.duplicate()


func get_base_stats() -> Dictionary:
	return base_stats.duplicate(true)


func get_base_stat(stat_name: String) -> int:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return 0
	return maxi(0, int(base_stats.get(key, DEFAULT_BASE_STATS[key])))


func set_base_stat(stat_name: String, value: int) -> bool:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return false
	var total_cap: int = int(STAT_TOTAL_CAP.get(key, 7))
	var next_val: int = clampi(value, 0, total_cap)
	if int(base_stats.get(key, DEFAULT_BASE_STATS[key])) == next_val:
		return true
	base_stats[key] = next_val
	if key == "strength":
		_emit_inventory_changed()
	stats_changed.emit(get_core_stat_details())
	return true


## 행동으로 오른 단계 수
func get_stat_growth_level(stat_name: String) -> int:
	return maxi(0, get_base_stat(stat_name) - int(DEFAULT_BASE_STATS.get(stat_name, 0)))


func get_stat_growth_max(stat_name: String) -> int:
	return int(get_balance("growth_cap_combat" if StatGrowth.COMBAT_STATS.has(stat_name) else "growth_cap"))


## 화면에 보일 성장 상태: {"level", "max", "exp", "needed"(더 오를 수 없으면 0), "today"}
func get_stat_growth(stat_name: String) -> Dictionary:
	var level: int = get_stat_growth_level(stat_name)
	var limit: int = get_stat_growth_max(stat_name)
	return {
		"level": level,
		"max": limit,
		"exp": int(stat_exp.get(stat_name, 0)),
		"needed": StatGrowth.get_needed_exp(level, self) if level < limit else 0,
		"today": int(stat_exp_today.get(stat_name, 0)),
	}


## 행동으로 얻은 경험을 쌓고, 다 찼으면 기본 스탯을 1 올린다. 실제로 쌓인 양을 돌려준다.
func gain_stat_exp(stat_name: String, amount: int) -> int:
	if amount <= 0 or not DEFAULT_BASE_STATS.has(stat_name) or not is_alive():
		return 0
	var growth: Dictionary = get_stat_growth(stat_name)
	var needed: int = int(growth["needed"])
	var gained: int = mini(amount, int(get_balance("growth_daily_cap")) - int(growth["today"]))
	if needed <= 0 or gained <= 0:
		return 0
	stat_exp_today[stat_name] = int(growth["today"]) + gained
	stat_exp[stat_name] = int(growth["exp"]) + gained
	if int(stat_exp[stat_name]) >= needed: # 하루 한도가 한 단계 몫보다 작아 한 번에 두 단계는 오르지 않는다
		stat_exp[stat_name] = maxi(0, int(stat_exp[stat_name]) - needed) if int(growth["level"]) + 1 < int(growth["max"]) else 0
		set_base_stat(stat_name, get_base_stat(stat_name) + 1)
		stat_grown.emit(stat_name, get_base_stat(stat_name))
	return gained


## 행동 하나(StatGrowth.ACTIONS)의 경험을 얻는다
func gain_action_exp(action: StringName) -> int:
	var spec: Dictionary = StatGrowth.get_action(action)
	return gain_stat_exp(str(spec["stat"]), int(spec["exp"]))


func _read_saved_exp(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		for key: String in CORE_STAT_KEYS:
			if (raw as Dictionary).has(key):
				result[key] = maxi(0, int(raw[key]))
	return result


func get_stat_modifiers() -> Dictionary:
	return stat_modifiers.duplicate(true)


func get_stat_modifier(stat_name: String) -> int:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return 0
	return int(stat_modifiers.get(key, 0))


func get_effective_stat(stat_name: String) -> int:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return 0
	var base_val: int = get_base_stat(key)
	var mod_val: int = get_stat_modifier(key)
	var total_cap: int = int(STAT_TOTAL_CAP.get(key, 7))
	return clampi(base_val + mod_val, 0, total_cap)


func get_effective_stats() -> Dictionary:
	var result: Dictionary = {}
	for key: String in CORE_STAT_KEYS:
		result[key] = get_effective_stat(key)
	return result


func get_stat_offset_from_default(stat_name: String) -> int:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return 0
	return get_effective_stat(key) - int(DEFAULT_BASE_STATS[key])


func get_stat_detail(stat_name: String) -> Dictionary:
	var key: String = stat_name.strip_edges().to_lower()
	var base_val: int = get_base_stat(key)
	var mod_val: int = get_stat_modifier(key)
	var eff_val: int = get_effective_stat(key)
	var state_name: StringName = &"normal"
	if mod_val > 0:
		state_name = &"buff"
	elif mod_val < 0:
		state_name = &"debuff"
	return {
		"stat": key,
		"base": base_val,
		"modifier": mod_val,
		"effective": eff_val,
		"state": state_name,
	}


func get_core_stat_details() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key: String in CORE_STAT_KEYS:
		list.append(get_stat_detail(key))
	return list


func apply_stat_modifier(stat_name: String, delta: int, emit_signals: bool = true) -> Dictionary:
	var key: String = stat_name.strip_edges().to_lower()
	if not DEFAULT_BASE_STATS.has(key):
		return {"ok": false, "reason": &"unknown_stat", "stat": key}
	var cur_mod: int = get_stat_modifier(key)
	var min_mod: int = int(STAT_DEBUFF_FLOOR.get(key, -2))
	var max_mod: int = int(STAT_BUFF_CAP.get(key, 3))
	var next_mod: int = clampi(cur_mod + delta, min_mod, max_mod)
	var capped: bool = (cur_mod + delta) != next_mod
	stat_modifiers[key] = next_mod
	if next_mod != cur_mod and emit_signals:
		if key == "strength":
			_emit_inventory_changed()
		stats_changed.emit(get_core_stat_details())
	return {
		"ok": true,
		"stat": key,
		"before_mod": cur_mod,
		"after_mod": next_mod,
		"capped": capped,
		"effective_value": get_effective_stat(key),
	}


func clear_stat_modifiers() -> void:
	var prev_str: int = get_stat_modifier("strength")
	stat_modifiers = {}
	for key: String in CORE_STAT_KEYS:
		stat_modifiers[key] = 0
	_applied_source_mods.clear()
	_sync_source_stat_modifiers(false)
	if prev_str != get_stat_modifier("strength"):
		_emit_inventory_changed()
	stats_changed.emit(get_core_stat_details())


## 장비·유물·활성 효과·상태이상이 현재 부여해야 하는 스탯 보정 합계를 계산한다.
func get_source_stat_modifiers() -> Dictionary:
	var totals: Dictionary = {}
	for key: String in CORE_STAT_KEYS:
		totals[key] = 0
	var eq_b: Dictionary = get_equipment_bonuses()
	for key: String in CORE_STAT_KEYS:
		totals[key] += int(eq_b["%s_bonus" % key])
	for relic: Dictionary in _relics:
		for key: String in CORE_STAT_KEYS:
			totals[key] += int(relic.get("%s_bonus" % key, 0))
	for eff: Dictionary in _active_effects:
		_accumulate_stat_mods(totals, EFFECT_STAT_MODIFIERS.get(str(eff.get("id", "")), {}))
	if hp > 0 and hp * 100 <= max_hp * BLEEDING_HP_PCT:
		_accumulate_stat_mods(totals, CONDITION_STAT_MODIFIERS["cond_bleeding"])
	if body_temp <= BODY_TEMP_HP_LOSS_LOW:
		_accumulate_stat_mods(totals, CONDITION_STAT_MODIFIERS["cond_hypothermia"])
	if infection >= INFECTION_STAGE_WORSE:
		_accumulate_stat_mods(totals, CONDITION_STAT_MODIFIERS["cond_infection_worse"])
	_accumulate_stat_mods(totals, get_sanity_tier()["mods"])
	return totals


## 지금 스탯을 올리거나 내리는 출처를 하나씩 나눈 목록: [{"kind", "id", "label", "amount"}]. 합계는 get_source_stat_modifiers()와 같다.
func get_stat_modifier_sources(stat_name: String) -> Array[Dictionary]:
	var key: String = stat_name.strip_edges().to_lower()
	var sources: Array[Dictionary] = []
	for slot_key: String in EQUIPMENT_SLOT_KEYS:
		var item: Dictionary = get_equipped_item(slot_key)
		var amount: int = get_gear_value(item, "%s_bonus" % key)
		sources.append({"kind": &"equipment", "id": str(item.get("id", "")), "label": str(item.get("label", "")), "amount": amount})
	for relic: Dictionary in _relics:
		sources.append({"kind": &"relic", "id": str(relic.get("id", "")), "label": str(relic.get("name", "")), "amount": int(relic.get("%s_bonus" % key, 0))})
	for eff: Dictionary in _active_effects:
		var mods: Dictionary = EFFECT_STAT_MODIFIERS.get(str(eff.get("id", "")), {}) as Dictionary
		sources.append({"kind": &"effect", "id": str(eff.get("id", "")), "label": str(eff.get("label", "")), "amount": int(mods.get(key, 0))})
	for condition: Array in [
		["cond_bleeding", "출혈 위험 (체력 30% 이하)", hp > 0 and hp * 100 <= max_hp * BLEEDING_HP_PCT],
		["cond_hypothermia", "저체온증", body_temp <= BODY_TEMP_HP_LOSS_LOW],
		["cond_infection_worse", "감염 악화", infection >= INFECTION_STAGE_WORSE],
	]:
		if bool(condition[2]):
			sources.append({"kind": &"condition", "id": condition[0], "label": condition[1], "amount": int((CONDITION_STAT_MODIFIERS[condition[0]] as Dictionary).get(key, 0))})
	var tier: Dictionary = get_sanity_tier()
	sources.append({"kind": &"sanity", "id": "%s%s" % [SanityEffects.EFFECT_ID_PREFIX, tier["id"]], "label": str(tier["label"]), "amount": int((tier["mods"] as Dictionary).get(key, 0))})
	return sources.filter(func(source: Dictionary) -> bool: return int(source["amount"]) != 0)


func _accumulate_stat_mods(totals: Dictionary, mods: Dictionary) -> void:
	for key: Variant in mods.keys():
		totals[key] = int(totals.get(key, 0)) + int(mods[key])


## 출처별 보정의 변화분만 apply_stat_modifier로 반영한다. 실제 적용된 양(상·하한 클램프 후)을 기억하므로
## 여러 번 호출해도 중복되지 않고, 출처가 사라지면 정확히 되돌아간다.
func _sync_source_stat_modifiers(emit_signals: bool = true) -> void:
	var desired: Dictionary = get_source_stat_modifiers()
	for key: String in CORE_STAT_KEYS:
		var applied: int = int(_applied_source_mods.get(key, 0))
		var delta: int = int(desired[key]) - applied
		if delta == 0:
			continue
		var before_mod: int = get_stat_modifier(key)
		# 재진입(시그널 처리 중 재동기화) 시 중복 반영을 막기 위해 적용 예정치를 먼저 기록한다.
		var next_mod: int = clampi(before_mod + delta, int(STAT_DEBUFF_FLOOR.get(key, -2)), int(STAT_BUFF_CAP.get(key, 3)))
		_applied_source_mods[key] = applied + next_mod - before_mod
		apply_stat_modifier(key, delta, emit_signals)

# ==============================================================================
# 생존 상태 값 (HP, 스트레스, 허기, 갈증)
# ==============================================================================
func get_vitals() -> Dictionary:
	return {
		"hp": hp,
		"max_hp": max_hp,
		"stress": stress,
		"max_stress": max_stress,
		"hunger": hunger,
		"max_hunger": max_hunger,
		"thirst": thirst,
		"max_thirst": max_thirst,
		"outdoor_temp": get_outdoor_temp(),
		"body_temp": body_temp,
		"infection": infection,
	}

func is_alive() -> bool:
	return hp > MIN_VITAL

func set_game_mode(mode: StringName, custom_target_days: int = -1) -> bool:
	var normalized: StringName = StringName(String(mode).strip_edges().to_lower())
	if normalized != GAME_MODE_SURVIVAL_DAYS and normalized != GAME_MODE_ENDLESS_ENDING:
		return false
	var changed: bool = game_mode != normalized
	game_mode = normalized
	if custom_target_days > 0:
		target_survival_days = custom_target_days
		changed = true
	if changed:
		game_mode_changed.emit(game_mode)
	return true

func get_game_mode() -> StringName:
	return game_mode

func is_endless_mode() -> bool:
	return game_mode == GAME_MODE_ENDLESS_ENDING

## 무한 엔딩 모드(또는 특수 이벤트 조건 달성 시) 엔딩 승리를 확정한다.
func trigger_ending_victory(reason: String = "특수 엔딩 조건 달성") -> bool:
	if not is_alive():
		return false
	ending_achieved = true
	ending_reason = reason.strip_edges() if not reason.strip_edges().is_empty() else "특수 엔딩 조건 달성"
	victory_achieved.emit(day, 0 if is_endless_mode() else target_survival_days)
	return true

## 특수 엔딩 달성. 기록 화면과 결과창은 ending_id로 구분한다.
func trigger_special_ending(id: StringName) -> bool:
	if not is_alive() or is_victory():
		return false
	ending_id = id
	return trigger_ending_victory(str(EndingSystem.ENDING_TITLES[id]))

## 달성한 엔딩 ID. ending_id가 없는 구버전 승리 세이브는 기간 생존으로 본다.
func get_ending_id() -> StringName:
	if not is_victory():
		return &""
	return ending_id if not ending_id.is_empty() else EndingSystem.ENDING_SURVIVAL

func is_victory() -> bool:
	if not is_alive():
		return false
	if game_mode == GAME_MODE_ENDLESS_ENDING:
		return ending_achieved
	return ending_achieved or (target_survival_days > 0 and day >= target_survival_days)

func has_won() -> bool:
	return is_victory()

func get_end_reason() -> String:
	if is_victory():
		if ending_achieved and not ending_reason.is_empty():
			return ending_reason
		return "%d일 생존 달성" % target_survival_days
	if not is_alive():
		var causes: PackedStringArray = PackedStringArray(["HP 소진"])
		if hunger <= MIN_VITAL:
			causes.append("굶주림")
		if thirst <= MIN_VITAL:
			causes.append("탈수")
		if stress >= max_stress:
			causes.append("정신력 고갈")
		if died_of_infection:
			causes.append("감염")
		return " · ".join(causes)
	return "진행 중"

func get_run_status_snapshot() -> Dictionary:
	var state_name: StringName = &"ongoing"
	if not is_alive():
		state_name = &"game_over"
	elif is_victory():
		state_name = &"victory"
	return {
		"state": state_name,
		"end_reason": get_end_reason(),
		"day": day,
		"target_survival_days": target_survival_days,
		"card_count": get_slot_count(), # 가방 칸 수
		"card_limit": get_card_limit(),
		"vitals": get_vitals(),
	}

func set_target_survival_days(days: int) -> void:
	target_survival_days = maxi(1, days)

func set_hp(value: int) -> void:
	var next_hp: int = clampi(value, MIN_VITAL, max_hp)
	if next_hp != hp:
		hp = next_hp
		_emit_vitals_changed()

func modify_hp(delta: int) -> void:
	set_hp(hp + delta)

func set_stress(value: int) -> void:
	var next_stress: int = clampi(value, MIN_VITAL, max_stress)
	if next_stress != stress:
		stress = next_stress
		# TODO(GDD [C-01][E-05]): 스트레스 단계 하락(1단계 디버프 / 2단계 극단선택) 임계치 판정 연결
		_emit_vitals_changed()

func modify_stress(delta: int) -> void:
	set_stress(stress + delta)

func set_hunger(value: int) -> void:
	var next_hunger: int = clampi(value, MIN_VITAL, max_hunger)
	if next_hunger != hunger:
		hunger = next_hunger
		_emit_vitals_changed()

func modify_hunger(delta: int) -> void:
	set_hunger(hunger + delta)

func set_thirst(value: int) -> void:
	var next_thirst: int = clampi(value, MIN_VITAL, max_thirst)
	if next_thirst != thirst:
		thirst = next_thirst
		_emit_vitals_changed()

func modify_thirst(delta: int) -> void:
	set_thirst(thirst + delta)

func set_outdoor_temp(value: float) -> void:
	var next_temp: float = clampf(value, MIN_OUTDOOR_TEMP, MAX_OUTDOOR_TEMP)
	if not is_equal_approx(next_temp, outdoor_temp):
		outdoor_temp = next_temp
		_emit_vitals_changed()

func modify_outdoor_temp(delta: float) -> void:
	set_outdoor_temp(outdoor_temp + delta)

func set_body_temp(value: float) -> void:
	var next_temp: float = clampf(value, MIN_BODY_TEMP, MAX_BODY_TEMP)
	if not is_equal_approx(next_temp, body_temp):
		body_temp = next_temp
		_emit_vitals_changed()

func modify_body_temp(delta: float) -> void:
	set_body_temp(body_temp + delta)

func set_infection(value: int) -> void:
	var next_infection: int = clampi(value, MIN_INFECTION, MAX_INFECTION)
	if next_infection != infection:
		infection = next_infection
		_emit_vitals_changed()

func modify_infection(delta: int) -> void:
	set_infection(infection + get_infection_gain(delta))


## 유물까지 따진 실제 감염 증가량. 화면과 보고에도 이 값을 쓴다. 줄어드는 값은 그대로 둔다.
func get_infection_gain(amount: int) -> int:
	var cut_pct: int = get_relic_effect("infection_cut_pct")
	return amount if amount <= 0 or cut_pct <= 0 else maxi(1, roundi(amount * (100 - cut_pct) / 100.0))


## 오늘 밤 오르는 감염. 억제 중이면 0이다. 유물이 올리는 몫은 진행 단계 직전에서 멈춘다.
func get_night_infection_gain() -> int:
	if infection_suppressed_days > 0:
		return 0
	if infection >= INFECTION_STAGE_INFECTED:
		return mini(MAX_INFECTION - infection, get_infection_gain(DAILY_INFECTION_GROWTH))
	return mini(INFECTION_STAGE_INFECTED - 1 - infection, get_infection_gain(get_relic_effect("night_infection")))

static func get_infection_stage(value: int) -> StringName:
	if value >= INFECTION_STAGE_CRITICAL:
		return &"critical"
	if value >= INFECTION_STAGE_SEVERE:
		return &"severe"
	if value >= INFECTION_STAGE_WORSE:
		return &"worse"
	if value >= INFECTION_STAGE_INFECTED:
		return &"infected"
	return &"latent"


func get_infection_penalty() -> int:
	if infection >= INFECTION_STAGE_SEVERE:
		return -2
	if infection >= INFECTION_STAGE_INFECTED:
		return -1
	return 0


func get_infection_daily_hp_loss(at_infection: int = infection) -> int:
	if at_infection >= INFECTION_STAGE_CRITICAL:
		return INFECTION_CRITICAL_HP_LOSS
	if at_infection >= INFECTION_STAGE_SEVERE:
		return INFECTION_SEVERE_HP_LOSS
	return 0


## 항생제·소독제: 감염을 낮추고 자연 증가를 멈춘다. 다시 먹으면 남은 날을 처음 값으로 되돌린다.
func treat_infection(amount: int) -> void:
	infection_suppressed_days = INFECTION_SUPPRESS_DAYS
	infection = clampi(infection - maxi(0, amount), MIN_INFECTION, MAX_INFECTION)
	_emit_vitals_changed()


## 구버전 오염 수치 → 감염 수치 (절반, 반올림, 최소 1)
static func pollution_to_infection(pollution_amount: int) -> int:
	return maxi(1, roundi(float(pollution_amount) * LEGACY_POLLUTION_TO_INFECTION)) if pollution_amount > 0 else 0


## 효과 delta의 감염 변화량. 구버전 카드처럼 오염과 감염이 함께 있으면 더하지 않고 큰 값 하나만 쓴다.
static func get_infection_delta(delta: Dictionary) -> int:
	var infection_amount: int = int(delta.get("infection", 0))
	return maxi(infection_amount, pollution_to_infection(int(delta["pollution"]))) if int(delta.get("pollution", 0)) > 0 else infection_amount


## 내부 stress(0=안정, 100=한계)를 화면용 정신력(100=안정, 0=한계)으로 바꾸는 유일한 함수. 저장값과 아이템·이벤트 delta는 stress 그대로 둔다.
static func to_sanity(stress_value: int, max_value: int = DEFAULT_MAX_STRESS) -> int:
	return clampi(max_value - stress_value, MIN_VITAL, max_value)


static func to_sanity_delta(stress_delta: int) -> int:
	return -stress_delta


func get_sanity() -> int:
	return to_sanity(stress, max_stress)


## 지금 정신력의 단계와 스탯 보정 (SanityEffects.TIERS의 한 줄)
func get_sanity_tier() -> Dictionary:
	return SanityEffects.get_tier(get_sanity())


## 강물 근처 '씻기': 감염 30 미만(잠복)일 때만 감염을 낮춘다. 그 이상은 약이 필요하다.
func wash_infection(amount: int = WASH_INFECTION_REDUCTION) -> Dictionary:
	var before: int = infection
	if not can_wash_infection():
		return {"ok": false, "reason": &"needs_medicine", "infection_before": before, "infection_after": before, "infection_reduced": 0}
	infection = maxi(MIN_INFECTION, infection - maxi(0, amount))
	if infection != before:
		_emit_vitals_changed()
	return {"ok": true, "reason": &"", "infection_before": before, "infection_after": infection, "infection_reduced": before - infection}


func can_wash_infection() -> bool:
	return infection < INFECTION_STAGE_INFECTED


func get_shelter_defense() -> int:
	return (SHELTER_DEFENSE if has_shelter else 0) + (int(get_balance("camp_defense")) if at_camp else 0)


## 생존자 캠프 칸에서는 사람들이 거들어 공격이 오른다
func get_camp_attack() -> int:
	return int(get_balance("camp_attack")) if at_camp else 0


func set_has_shelter(enabled: bool) -> void:
	if has_shelter != enabled:
		has_shelter = enabled
		_emit_vitals_changed()

func has_active_shelter() -> bool:
	return has_shelter

func warm_body_temp(amount: float = DEFAULT_CAMPFIRE_TEMP_GAIN) -> Dictionary:
	var gain: float = maxf(0.0, amount)
	var before_temp: float = body_temp
	var target_temp: float = body_temp
	if body_temp < CAMPFIRE_MAX_BODY_TEMP:
		target_temp = minf(CAMPFIRE_MAX_BODY_TEMP, body_temp + gain)
	target_temp = clampf(target_temp, MIN_BODY_TEMP, MAX_BODY_TEMP)
	var actual_gain: float = maxf(0.0, target_temp - before_temp)
	if not is_equal_approx(target_temp, body_temp):
		body_temp = target_temp
		_emit_vitals_changed()
	return {
		"ok": true,
		"body_temp_before": before_temp,
		"body_temp_after": body_temp,
		"temp_gained": actual_gain,
	}

func apply_vital_deltas(
	hp_delta: int = 0,
	stress_delta: int = 0,
	hunger_delta: int = 0,
	thirst_delta: int = 0
) -> void:
	var next_hp: int = clampi(hp + hp_delta, MIN_VITAL, max_hp)
	var next_stress: int = clampi(stress + stress_delta, MIN_VITAL, max_stress)
	var next_hunger: int = clampi(hunger + hunger_delta, MIN_VITAL, max_hunger)
	var next_thirst: int = clampi(thirst + thirst_delta, MIN_VITAL, max_thirst)
	var changed: bool = (
		next_hp != hp
		or next_stress != stress
		or next_hunger != hunger
		or next_thirst != thirst
	)
	if not changed:
		return
	hp = next_hp
	stress = next_stress
	hunger = next_hunger
	thirst = next_thirst
	_emit_vitals_changed()

func _emit_vitals_changed() -> void:
	_sync_source_stat_modifiers()
	vitals_changed.emit(get_vitals())


# ==============================================================================
# GDD v0.3 4단계: 저장 모드(normal / ironman), 기록 로그 집계, 다국어화(i18n)
# ==============================================================================
func set_save_mode(mode: StringName) -> bool:
	var normalized: StringName = StringName(String(mode).strip_edges().to_lower())
	if normalized != SAVE_MODE_NORMAL and normalized != SAVE_MODE_IRONMAN:
		return false
	if save_mode != normalized:
		save_mode = normalized
		save_mode_changed.emit(save_mode)
	return true


func get_save_mode() -> StringName:
	return save_mode


func is_ironman_mode() -> bool:
	return save_mode == SAVE_MODE_IRONMAN


func is_normal_mode() -> bool:
	return save_mode == SAVE_MODE_NORMAL


func set_saved_coord(coord: Vector2i) -> void:
	saved_coord = coord
	has_saved_coord = true


func get_saved_coord() -> Vector2i:
	return saved_coord


func set_tile_progress(progress: Dictionary) -> void:
	_tile_progress = progress.duplicate(true)


func get_tile_progress() -> Dictionary:
	return _tile_progress.duplicate(true)


## 수면/휴식 종료 체크포인트: 일반·철인 모드 모두 저장 좌표를 갱신하고 필요 시 파일로 자동 저장한다.
func record_sleep_checkpoint(
	coord: Vector2i,
	save_path: String = "",
	extra: Dictionary = {}
) -> Dictionary:
	set_saved_coord(coord)
	var target_path: String = save_path.strip_edges()
	if target_path.is_empty():
		return {
			"ok": true,
			"saved": false,
			"mode": save_mode,
			"coord": saved_coord,
			"reason": &"no_save_path",
		}
	var save_res: Dictionary = save_to_file(target_path, extra)
	save_res["saved"] = bool(save_res.get("ok", false))
	save_res["mode"] = save_mode
	save_res["coord"] = saved_coord
	return save_res


## 주요 액션·이벤트 완료 체크포인트:
## - 철인 모드: 현재 좌표를 갱신하고 자동 저장 수행
## - 일반 모드: 수면 당시 저장 좌표를 덮어쓰지 않고 자동 저장 생략
func record_action_checkpoint(
	action_name: StringName,
	coord: Vector2i,
	save_path: String = "",
	extra: Dictionary = {}
) -> Dictionary:
	if not is_ironman_mode():
		return {
			"ok": true,
			"saved": false,
			"mode": save_mode,
			"action": action_name,
			"coord": saved_coord,
			"reason": &"normal_mode_skip",
		}
	set_saved_coord(coord)
	var target_path: String = save_path.strip_edges()
	if target_path.is_empty():
		return {
			"ok": true,
			"saved": false,
			"mode": save_mode,
			"action": action_name,
			"coord": saved_coord,
			"reason": &"no_save_path",
		}
	var save_res: Dictionary = save_to_file(target_path, extra)
	save_res["saved"] = bool(save_res.get("ok", false))
	save_res["mode"] = save_mode
	save_res["action"] = action_name
	save_res["coord"] = saved_coord
	return save_res


func increment_run_record(key: String, amount: int = 1) -> int:
	if amount <= 0:
		return get_run_record(key)
	var k: String = key.strip_edges()
	if not DEFAULT_RUN_RECORDS.has(k):
		return 0
	var next_val: int = maxi(0, int(run_records.get(k, DEFAULT_RUN_RECORDS[k])) + amount)
	run_records[k] = next_val
	return next_val


func get_run_record(key: String) -> int:
	var k: String = key.strip_edges()
	if k == "days_survived":
		return maxi(day, int(run_records.get("days_survived", day)))
	if not DEFAULT_RUN_RECORDS.has(k):
		return 0
	return maxi(0, int(run_records.get(k, DEFAULT_RUN_RECORDS[k])))


func get_run_records() -> Dictionary:
	var copy: Dictionary = DEFAULT_RUN_RECORDS.duplicate(true)
	for key: Variant in DEFAULT_RUN_RECORDS.keys():
		var k: String = str(key)
		copy[k] = get_run_record(k)
	copy["days_survived"] = maxi(day, int(copy.get("days_survived", day)))
	return copy


func record_encounter_by_preset(enemy_id_or_name: String) -> String:
	var lower: String = enemy_id_or_name.strip_edges().to_lower()
	if not lower.is_empty():
		record_enemy_intel(lower, false)
	if lower.contains("zombie") or lower.contains("infected") or lower.contains("stalker") or lower.contains("좀비") or lower.contains("감염"):
		increment_run_record("zombies_met", 1)
		return "zombies_met"
	if lower.contains("raider") or lower.contains("scavenger") or lower.contains("약탈"):
		increment_run_record("raiders_met", 1)
		return "raiders_met"
	if lower.contains("survivor") or lower.contains("human") or lower.contains("npc") or lower.contains("생존자"):
		increment_run_record("survivors_met", 1)
		return "survivors_met"
	return ""


func record_enemy_intel(enemy_id: String, defeated: bool = false) -> void:
	var clean_id: String = enemy_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return
	var entry: Dictionary = {}
	if _encountered_enemies.has(clean_id) and _encountered_enemies[clean_id] is Dictionary:
		entry = (_encountered_enemies[clean_id] as Dictionary).duplicate(true)
	var cur_count: int = maxi(0, int(entry.get("count", 0)))
	var cur_defeated: int = maxi(0, int(entry.get("defeated", 0)))
	if defeated:
		entry["count"] = maxi(1, cur_count)
		entry["defeated"] = cur_defeated + 1
	else:
		entry["count"] = cur_count + 1
		entry["defeated"] = cur_defeated
	entry["last_day"] = day
	_encountered_enemies[clean_id] = entry


## 도감 특징을 연다. 처음 겪었을 때만 신호를 보낸다.
func discover_trait(trait_id: String) -> void:
	if not _discovered_traits.has(trait_id):
		_discovered_traits[trait_id] = true
		trait_discovered.emit(trait_id)


func is_trait_discovered(trait_id: String) -> bool:
	return _discovered_traits.has(trait_id)


func get_encountered_enemies() -> Dictionary:
	return _encountered_enemies.duplicate(true)


func has_encountered_enemy(enemy_id: String) -> bool:
	var clean_id: String = enemy_id.strip_edges().to_lower()
	if not _encountered_enemies.has(clean_id):
		return false
	var entry: Variant = _encountered_enemies[clean_id]
	return entry is Dictionary and int((entry as Dictionary).get("count", 0)) > 0


func record_consumable_use(card: Dictionary, effect: Dictionary) -> void:
	var delta_variant: Variant = effect.get("delta", {})
	var delta: Dictionary = delta_variant as Dictionary if delta_variant is Dictionary else {}
	var hunger_gain: int = int(delta.get("hunger", 0))
	var thirst_gain: int = int(delta.get("thirst", 0))
	var card_id: String = str(card.get("id", "")).to_lower()
	if hunger_gain > 0 or card_id.contains("food") or card_id.contains("berry") or card_id.contains("chocolate"):
		increment_run_record("food_consumed", 1)
	if thirst_gain > 0 or card_id.contains("water"):
		increment_run_record("water_consumed", 1)


func set_locale(next_locale: String) -> void:
	var code: String = next_locale.strip_edges().to_lower()
	if not code.is_empty():
		locale = code


func get_locale() -> String:
	return locale


func t(key: String, default_text: String = "", args: Array = []) -> String:
	return translate_key(key, locale, default_text, args)


static func translate_key(
	key: String,
	locale_code: String = "ko",
	default_text: String = "",
	args: Array = []
) -> String:
	if DeviceKind.is_pc() and I18N_TABLE["ko"].has(key + DeviceKind.PC_SUFFIX): # PC에서만 다르게 쓰는 조작 문구
		key += DeviceKind.PC_SUFFIX
	var template: String = ""
	var code: String = locale_code.strip_edges().to_lower()
	if I18N_TABLE.has(code):
		var loc_dict: Dictionary = I18N_TABLE[code] as Dictionary
		if loc_dict.has(key):
			template = str(loc_dict[key])
	if template.is_empty() and I18N_TABLE.has("ko"):
		var ko_dict: Dictionary = I18N_TABLE["ko"] as Dictionary
		if ko_dict.has(key):
			template = str(ko_dict[key])
	if template.is_empty():
		template = default_text if not default_text.is_empty() else key
	if args.is_empty():
		return template
	return template % args


# ==============================================================================
# 최소 저장/로드 직렬화 + 메타·안전 백업 폴백 (user://save_mvp.json / .bak.json)
# ==============================================================================
static func get_backup_path(path: String = DEFAULT_SAVE_PATH) -> String:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH
	if target_path.to_lower().ends_with(".json"):
		return target_path.substr(0, target_path.length() - 5) + ".bak.json"
	return target_path + ".bak"


static func extract_save_meta(parsed: Dictionary) -> Dictionary:
	var raw_meta: Dictionary = parsed.get("meta", {}) as Dictionary if parsed.get("meta", null) is Dictionary else {}
	var vitals_src: Dictionary = parsed.get("vitals", {}) as Dictionary if parsed.get("vitals", null) is Dictionary else parsed
	var cards_arr: Array = parsed.get("cards", []) as Array if parsed.get("cards", null) is Array else []
	var relics_arr: Array = parsed.get("relics", []) as Array if parsed.get("relics", null) is Array else []

	var meta_day: int = maxi(DEFAULT_START_DAY, int(raw_meta.get("day", parsed.get("day", DEFAULT_START_DAY))))
	var meta_hp: int = maxi(MIN_VITAL, int(raw_meta.get("hp", vitals_src.get("hp", DEFAULT_START_HP))))
	var meta_max_hp: int = maxi(1, int(raw_meta.get("max_hp", vitals_src.get("max_hp", DEFAULT_MAX_HP))))
	var meta_hunger: int = clampi(int(raw_meta.get("hunger", vitals_src.get("hunger", DEFAULT_START_HUNGER))), MIN_VITAL, DEFAULT_MAX_HUNGER)
	var meta_thirst: int = clampi(int(raw_meta.get("thirst", vitals_src.get("thirst", DEFAULT_START_THIRST))), MIN_VITAL, DEFAULT_MAX_THIRST)
	var meta_stress: int = clampi(int(raw_meta.get("stress", vitals_src.get("stress", DEFAULT_START_STRESS))), MIN_VITAL, DEFAULT_MAX_STRESS)
	var meta_shelter: bool = bool(raw_meta.get("has_shelter", parsed.get("has_shelter", false)))
	var meta_cards: int = maxi(0, int(raw_meta.get("card_count", cards_arr.size())))
	var meta_alive: bool = bool(raw_meta.get("is_alive", parsed.get("is_alive", meta_hp > MIN_VITAL)))
	var meta_victory: bool = bool(raw_meta.get("victory", parsed.get("is_victory", false)))
	var saved_at: String = str(parsed.get("saved_at", raw_meta.get("saved_at", ""))).strip_edges()
	var schema_ver: int = maxi(1, int(parsed.get("schema_version", SAVE_SCHEMA_VERSION)))
	var meta_seed: int = int(raw_meta.get("world_seed", parsed.get("world_seed", DEFAULT_WORLD_SEED)))
	var meta_seed_code: String = str(raw_meta.get("world_seed_code", parsed.get("world_seed_code", ""))).strip_edges()
	if meta_seed_code.is_empty():
		meta_seed_code = format_world_seed_code(meta_seed)

	var relic_names: Array[String] = []
	if raw_meta.get("relic_names", null) is Array:
		for rn: Variant in (raw_meta["relic_names"] as Array):
			var s: String = str(rn).strip_edges()
			if not s.is_empty():
				relic_names.append(s)
	elif not relics_arr.is_empty():
		for rv: Variant in relics_arr:
			if rv is Dictionary:
				var rname: String = str((rv as Dictionary).get("name", (rv as Dictionary).get("id", ""))).strip_edges()
				if not rname.is_empty():
					relic_names.append(rname)

	return {
		"saved_at": saved_at,
		"schema_version": schema_ver,
		"difficulty": normalize_difficulty(parsed.get("difficulty", DEFAULT_DIFFICULTY)),
		"day": meta_day,
		"hp": meta_hp,
		"max_hp": meta_max_hp,
		"hunger": meta_hunger,
		"thirst": meta_thirst,
		"stress": meta_stress,
		"has_shelter": meta_shelter,
		"relic_names": relic_names,
		"card_count": meta_cards,
		"is_alive": meta_alive,
		"victory": meta_victory,
		"world_seed": meta_seed,
		"world_seed_code": meta_seed_code,
	}


func to_save_dict(extra: Dictionary = {}) -> Dictionary:
	var saved_at: String = Time.get_datetime_string_from_system(false, false)
	var alive_now: bool = is_alive()
	var victory_now: bool = is_victory()
	var relic_name_list: Array[String] = []
	for rv: Dictionary in _relics:
		var rname: String = str(rv.get("name", rv.get("id", ""))).strip_edges()
		if not rname.is_empty():
			relic_name_list.append(rname)
	var payload: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"saved_at": saved_at,
		"meta": {
			"saved_at": saved_at,
			"schema_version": SAVE_SCHEMA_VERSION,
			"day": day,
			"hp": hp,
			"max_hp": max_hp,
			"hunger": hunger,
			"thirst": thirst,
			"stress": stress,
			"has_shelter": has_shelter,
			"relic_names": relic_name_list,
			"card_count": _cards.size(),
			"is_alive": alive_now,
			"victory": victory_now,
			"world_seed": world_seed,
			"world_seed_code": get_world_seed_code(),
			"difficulty": String(difficulty),
		},
		"difficulty": String(difficulty),
		"vital_drain_carry": {"hunger": _hunger_drain_carry, "thirst": _thirst_drain_carry},
		"day": day,
		"world_seed": world_seed,
		"world_seed_code": world_seed_code,
		"target_survival_days": target_survival_days,
		"game_mode": String(game_mode),
		"ending_achieved": ending_achieved,
		"ending_reason": ending_reason,
		"ending_id": String(ending_id),
		"ending_progress": ending_progress.duplicate(true),
		"event_story": event_story.duplicate(true),
		"companions": companions.duplicate(true),
		"max_ap": max_ap,
		"current_ap": current_ap,
		"vitals": get_vitals(),
		"outdoor_temp": outdoor_temp,
		"body_temp": body_temp,
		"pollution": 0, # 감염으로 통합됨. 0으로 남겨 다시 불러와도 두 번 변환되지 않게 한다
		"infection": infection,
		"infection_suppressed_days": infection_suppressed_days,
		"died_of_infection": died_of_infection,
		"move_spawn_day": move_spawn_day,
		"light_move_day": light_move_day,
		"overtime": [overtime_day, overtime_used, overtime_streak],
		"fire_rest_day": fire_rest_day,
		"has_shelter": has_shelter,
		"crisis_from_day": crisis_from_day,
		"next_horde_dir": next_horde_dir,
		"save_mode": String(save_mode),
		"saved_coord": {"x": saved_coord.x, "y": saved_coord.y},
		"has_saved_coord": has_saved_coord,
		"run_records": get_run_records(),
		"locale": locale,
		"is_alive": alive_now,
		"is_victory": victory_now,
		"base_stats": get_base_stats(),
		"stat_exp": stat_exp.duplicate(),
		"stat_exp_today": stat_exp_today.duplicate(),
		"first_guide_done": first_guide_done.keys(),
		"stat_modifiers": get_stat_modifiers(),
		"stat_source_modifiers": _applied_source_mods.duplicate(true),
		"active_effects": get_explicit_active_effects(),
		"encountered_enemies": get_encountered_enemies(),
		"discovered_traits": _discovered_traits.keys(),
		"equipped_items": get_equipped_items(),
		"relics": get_relics(),
		"unseen_relics": get_unseen_relic_ids(),
		"cards": get_cards(),
	}
	if not _tile_progress.is_empty():
		payload["tile_progress"] = _tile_progress.duplicate(true)
	if not extra.is_empty():
		payload["extra"] = extra.duplicate(true)
	return payload


## 이름이 바뀐 아이템의 옛 id를 지금 id로 바꾼다. 옛 세이브를 읽을 때만 쓴다.
static func _migrate_legacy_card(card: Dictionary) -> Dictionary:
	var id: String = str(card.get("id", "")).strip_edges()
	if LEGACY_ITEM_IDS.has(id):
		card["id"] = LEGACY_ITEM_IDS[id]
		for key: String in ["name_key", "desc_key", "korean_name", "label", "description", "card_path", "icon_path"]: # 옛 이름과 그림이 화면에 남지 않게 한다
			card.erase(key)
	return card


## 여러 번 쓰는 물건(생수병)은 어디서 얻었든 같은 종류로 맞춘다. 횟수가 없는 카드는 새것으로 보고, 카드에 따로 적힌 효과는 지운다.
func _normalize_charges(card: Dictionary) -> void:
	var full: int = int(_get_item_definition(str(card["id"])).get("max_charges", 0))
	if full <= 0:
		return
	card.erase("effect")
	card["max_charges"] = full
	card["charges"] = clampi(int(card.get("charges", full)), 1, full)


func from_save_dict(data: Dictionary, emit_signals: bool = true) -> bool:
	if data.is_empty():
		push_warning("GameState.from_save_dict: 빈 저장 데이터입니다.")
		return false
	if not data.has("day") and not data.has("vitals"):
		push_warning("GameState.from_save_dict: 필수 필드(day/vitals)가 누락되었습니다.")
		return false

	var next_day: int = maxi(DEFAULT_START_DAY, int(data.get("day", DEFAULT_START_DAY)))
	# 구버전 세이브에는 difficulty 키가 없으므로 "normal"로 읽는다. 저장된 AP·목표 일수가 있으면 그 값을 우선한다.
	var next_difficulty: StringName = normalize_difficulty(data.get("difficulty", DEFAULT_DIFFICULTY))
	var next_preset: Dictionary = DIFFICULTY_PRESETS[next_difficulty] as Dictionary
	var next_drain_carry: Dictionary = data["vital_drain_carry"] as Dictionary if data.get("vital_drain_carry", null) is Dictionary else {}
	var next_target_days: int = maxi(1, int(data.get("target_survival_days", next_preset["target_days"])))
	var raw_game_mode: StringName = StringName(str(data.get("game_mode", String(GAME_MODE_SURVIVAL_DAYS))).strip_edges().to_lower())
	var next_game_mode: StringName = raw_game_mode if (raw_game_mode == GAME_MODE_SURVIVAL_DAYS or raw_game_mode == GAME_MODE_ENDLESS_ENDING) else GAME_MODE_SURVIVAL_DAYS
	var next_ending_achieved: bool = bool(data.get("ending_achieved", false))
	var next_ending_reason: String = str(data.get("ending_reason", "")).strip_edges()
	var next_max_ap: int = maxi(1, int(data.get("max_ap", next_preset["max_ap"])))
	var saved_overtime: Array = data["overtime"] if data.get("overtime") is Array and (data["overtime"] as Array).size() == 3 else [0, 0, 0] # 구버전 세이브에는 없다
	var ap_over: int = maxi(0, int(saved_overtime[1])) if int(saved_overtime[0]) == int(data.get("day", 1)) else 0 # 오늘 무리한 만큼은 최대치를 넘을 수 있다
	var next_current_ap: int = clampi(int(data.get("current_ap", next_max_ap)), 0, next_max_ap + ap_over)

	var vitals_src: Dictionary = data
	if data.has("vitals"):
		if not (data["vitals"] is Dictionary):
			push_warning("GameState.from_save_dict: vitals 필드가 Dictionary가 아닙니다.")
			return false
		vitals_src = data["vitals"] as Dictionary

	var next_max_hp: int = maxi(1, int(vitals_src.get("max_hp", DEFAULT_MAX_HP)))
	var next_hp: int = clampi(int(vitals_src.get("hp", next_max_hp)), MIN_VITAL, next_max_hp)
	if data.has("is_alive") and not bool(data["is_alive"]):
		next_hp = MIN_VITAL

	var next_max_stress: int = maxi(1, int(vitals_src.get("max_stress", DEFAULT_MAX_STRESS)))
	var next_stress: int = clampi(int(vitals_src.get("stress", MIN_VITAL)), MIN_VITAL, next_max_stress)
	var next_max_hunger: int = maxi(1, int(vitals_src.get("max_hunger", DEFAULT_MAX_HUNGER)))
	var next_hunger: int = clampi(int(vitals_src.get("hunger", next_max_hunger)), MIN_VITAL, next_max_hunger)
	var next_max_thirst: int = maxi(1, int(vitals_src.get("max_thirst", DEFAULT_MAX_THIRST)))
	var next_thirst: int = clampi(int(vitals_src.get("thirst", next_max_thirst)), MIN_VITAL, next_max_thirst)

	var raw_outdoor: Variant = data.get("outdoor_temp", vitals_src.get("outdoor_temp", DEFAULT_OUTDOOR_TEMP))
	var next_outdoor_temp: float = clampf(float(raw_outdoor), MIN_OUTDOOR_TEMP, MAX_OUTDOOR_TEMP)
	var raw_body: Variant = data.get("body_temp", vitals_src.get("body_temp", DEFAULT_BODY_TEMP))
	var next_body_temp: float = clampf(float(raw_body), MIN_BODY_TEMP, MAX_BODY_TEMP)
	var legacy_pollution: int = clampi(int(data.get("pollution", vitals_src.get("pollution", 0))), 0, 100)
	var raw_infection: Variant = data.get("infection", vitals_src.get("infection", DEFAULT_START_INFECTION))
	var next_infection: int = maxi(clampi(int(raw_infection), MIN_INFECTION, MAX_INFECTION), pollution_to_infection(legacy_pollution))
	var next_suppressed_days: int = clampi(int(data.get("infection_suppressed_days", 0)), 0, INFECTION_SUPPRESS_DAYS)
	var next_has_shelter: bool = bool(data.get("has_shelter", false))

	var raw_mode: StringName = StringName(str(data.get("save_mode", String(SAVE_MODE_NORMAL))).strip_edges().to_lower())
	var next_save_mode: StringName = raw_mode if (raw_mode == SAVE_MODE_NORMAL or raw_mode == SAVE_MODE_IRONMAN) else SAVE_MODE_NORMAL
	var next_saved_coord: Vector2i = Vector2i.ZERO
	var next_has_saved_coord: bool = bool(data.get("has_saved_coord", false))
	var raw_coord: Variant = data.get("saved_coord", null)
	if raw_coord is Dictionary:
		var cd: Dictionary = raw_coord as Dictionary
		next_saved_coord = Vector2i(int(cd.get("x", 0)), int(cd.get("y", 0)))
		if not data.has("has_saved_coord"):
			next_has_saved_coord = true
	elif raw_coord is Vector2i:
		next_saved_coord = raw_coord as Vector2i
		if not data.has("has_saved_coord"):
			next_has_saved_coord = true

	var next_run_records: Dictionary = DEFAULT_RUN_RECORDS.duplicate(true)
	next_run_records["days_survived"] = next_day
	if data.has("run_records") and data["run_records"] is Dictionary:
		var saved_recs: Dictionary = data["run_records"] as Dictionary
		for key: Variant in DEFAULT_RUN_RECORDS.keys():
			var k: String = str(key)
			if saved_recs.has(k):
				next_run_records[k] = maxi(0, int(saved_recs[k]))
		next_run_records["days_survived"] = maxi(next_day, int(next_run_records.get("days_survived", next_day)))

	var next_locale: String = str(data.get("locale", locale)).strip_edges().to_lower()
	if next_locale.is_empty():
		next_locale = "ko"

	var next_tile_progress: Dictionary = {}
	if data.has("tile_progress") and data["tile_progress"] is Dictionary:
		next_tile_progress = (data["tile_progress"] as Dictionary).duplicate(true)

	var next_active_effects: Array[Dictionary] = []
	if data.has("active_effects") and data["active_effects"] is Array:
		for raw_eff: Variant in (data["active_effects"] as Array):
			if not (raw_eff is Dictionary):
				continue
			var ed: Dictionary = raw_eff as Dictionary
			var eid: String = str(ed.get("id", "")).strip_edges()
			if eid.is_empty():
				continue
			var raw_cat: StringName = StringName(str(ed.get("category", "buff")).strip_edges().to_lower())
			var norm_cat: StringName = raw_cat if (raw_cat == EFFECT_CATEGORY_BUFF or raw_cat == EFFECT_CATEGORY_PASSIVE or raw_cat == EFFECT_CATEGORY_DEBUFF) else EFFECT_CATEGORY_BUFF
			var rem_turns: int = int(ed.get("remaining_turns", -1))
			if rem_turns == 0:
				continue
			next_active_effects.append({
				"id": eid,
				"label": str(ed.get("label", eid)).strip_edges(),
				"category": norm_cat,
				"remaining_turns": rem_turns,
				"detail": str(ed.get("detail", "")).strip_edges(),
			})

	var next_encountered_enemies: Dictionary = {}
	if data.has("encountered_enemies") and data["encountered_enemies"] is Dictionary:
		var src_enc: Dictionary = data["encountered_enemies"] as Dictionary
		for ek: Variant in src_enc.keys():
			var eid: String = str(ek).strip_edges().to_lower()
			var ev: Variant = src_enc[ek]
			if eid.is_empty() or not (ev is Dictionary):
				continue
			var ed: Dictionary = ev as Dictionary
			next_encountered_enemies[eid] = {
				"count": maxi(0, int(ed.get("count", 0))),
				"defeated": maxi(0, int(ed.get("defeated", 0))),
				"last_day": maxi(1, int(ed.get("last_day", next_day))),
			}

	var next_world_seed: int = int(data.get("world_seed", DEFAULT_WORLD_SEED))
	var next_world_seed_code: String = str(data.get("world_seed_code", "")).strip_edges()
	var next_equipped_items: Dictionary = {"weapon": {}, "armor": {}, "accessory": {}}
	if data.has("equipped_items") and data["equipped_items"] is Dictionary:
		var src_eq: Dictionary = data["equipped_items"] as Dictionary
		for sk: String in EQUIPMENT_SLOT_KEYS:
			var sv: Variant = src_eq.get(sk, {})
			if sv is Dictionary and not (sv as Dictionary).is_empty():
				var item_d: Dictionary = _migrate_legacy_card((sv as Dictionary).duplicate(true))
				if not str(item_d.get("id", "")).strip_edges().is_empty():
					next_equipped_items[sk] = item_d

	# 헬멧이 방어구 칸에 있던 저장: 쓰고 있던 헬멧을 도구 칸으로 옮기고, 거기 있던 도구는 아래에서 가방에 넣는다
	var displaced_tool: Dictionary = {}
	if infer_equipment_slot(next_equipped_items["armor"]) == "accessory":
		displaced_tool = next_equipped_items["accessory"]
		next_equipped_items["accessory"] = next_equipped_items["armor"]
		next_equipped_items["armor"] = {}

	var next_relics: Array[Dictionary] = []
	if data.has("relics") and data["relics"] is Array:
		for rv: Variant in (data["relics"] as Array):
			if rv is Dictionary and not str((rv as Dictionary).get("id", "")).strip_edges().is_empty():
				next_relics.append((rv as Dictionary).duplicate(true))
				if next_relics[-1].has("gun_noise_cut"): # v2.47까지는 소음 크기를 3 줄였다. 지금은 1단계다
					next_relics[-1].merge({"gun_noise_cut": 1, "desc": "총소리 1단계 감소"}, true)

	var next_cards: Array[Dictionary] = []
	if data.has("cards"):
		if not (data["cards"] is Array):
			push_warning("GameState.from_save_dict: cards 필드가 Array가 아닙니다.")
			return false
		for raw_card: Variant in (data["cards"] as Array):
			if not (raw_card is Dictionary):
				continue
			var card_dict: Dictionary = raw_card as Dictionary
			var card_id: String = str(card_dict.get("id", "")).strip_edges()
			if card_id.is_empty():
				continue
			if card_dict.has("durability") and int(card_dict.get("durability", 0)) < 0:
				continue
			var normalized: Dictionary = card_dict.duplicate(true)
			normalized["id"] = card_id
			_migrate_legacy_card(normalized)
			_normalize_charges(normalized)
			if normalized.has("durability"):
				normalized["durability"] = int(normalized["durability"])
			next_cards.append(normalized)
	if not displaced_tool.is_empty():
		next_cards.append(displaced_tool)

	day = next_day
	difficulty = next_difficulty
	_hunger_drain_carry = clampi(int(next_drain_carry.get("hunger", 0)), 0, 99)
	_thirst_drain_carry = clampi(int(next_drain_carry.get("thirst", 0)), 0, 99)
	target_survival_days = next_target_days
	game_mode = next_game_mode
	ending_achieved = next_ending_achieved
	ending_reason = next_ending_reason
	ending_id = StringName(str(data.get("ending_id", "")))
	ending_progress = EndingSystem.normalize_progress(data.get("ending_progress", null))
	event_story = EventStory.normalize(data.get("event_story", null))
	companions = CompanionSystem.normalize(data.get("companions", null))
	max_ap = next_max_ap
	current_ap = next_current_ap
	max_hp = next_max_hp
	hp = next_hp
	max_stress = next_max_stress
	stress = next_stress
	max_hunger = next_max_hunger
	hunger = next_hunger
	max_thirst = next_max_thirst
	thirst = next_thirst
	outdoor_temp = next_outdoor_temp
	body_temp = next_body_temp
	infection = next_infection
	infection_suppressed_days = next_suppressed_days
	died_of_infection = bool(data.get("died_of_infection", false))
	move_spawn_day = maxi(0, int(data.get("move_spawn_day", 0)))
	light_move_day = maxi(0, int(data.get("light_move_day", 0)))
	has_shelter = next_has_shelter
	by_fire = false
	at_camp = false
	overtime_day = maxi(0, int(saved_overtime[0]))
	fire_rest_day = maxi(0, int(data.get("fire_rest_day", 0)))
	overtime_used = maxi(0, int(saved_overtime[1]))
	overtime_streak = maxi(0, int(saved_overtime[2]))
	crisis_from_day = maxi(0, int(data.get("crisis_from_day", day + CrisisSystem.WARNING_DAYS)))
	var saved_horde_dir: int = int(data.get("next_horde_dir", -1))
	next_horde_dir = saved_horde_dir if saved_horde_dir >= 0 and saved_horde_dir < HexGrid.AXIAL_DIRECTIONS.size() else -1
	last_frostbite_loss = 0
	save_mode = next_save_mode
	saved_coord = next_saved_coord
	has_saved_coord = next_has_saved_coord
	run_records = next_run_records
	locale = next_locale
	_tile_progress = next_tile_progress
	_active_effects = next_active_effects
	_encountered_enemies = next_encountered_enemies
	_discovered_traits.clear() # 구버전 세이브에는 없다
	if data.get("discovered_traits", null) is Array:
		for trait_id: Variant in data["discovered_traits"]:
			_discovered_traits[str(trait_id)] = true
	world_seed = next_world_seed
	world_seed_code = next_world_seed_code
	_equipped_items = next_equipped_items
	_relics = next_relics
	_unseen_relic_ids.clear() # 구버전 세이브에는 없다
	if data.get("unseen_relics", null) is Array:
		for relic_id: Variant in data["unseen_relics"]:
			if has_relic(str(relic_id)):
				_unseen_relic_ids.append(str(relic_id))
	_cards = next_cards
	for item: Dictionary in _cards + _equipped_items.values(): # 획득 기록이 없는 구버전 세이브는 지금 가진 것으로 판단한다
		EndingSystem.record_obtained(ending_progress, str(item.get("id", "")))
	base_stats = DEFAULT_BASE_STATS.duplicate(true)
	if data.has("base_stats") and data["base_stats"] is Dictionary:
		var saved_base: Dictionary = data["base_stats"] as Dictionary
		for key: String in CORE_STAT_KEYS:
			if saved_base.has(key):
				base_stats[key] = clampi(int(saved_base[key]), 0, int(STAT_TOTAL_CAP.get(key, 7)))
	stat_exp = _read_saved_exp(data.get("stat_exp", null)) # 구버전 세이브에는 없다
	stat_exp_today = _read_saved_exp(data.get("stat_exp_today", null))
	first_guide_done.clear()
	if data.get("first_guide_done", null) is Array: # 구버전 세이브에는 없다
		for guide_id: Variant in data["first_guide_done"]:
			first_guide_done[FirstGuide.TRACES if str(guide_id) == "noise" else StringName(str(guide_id))] = true # 예전 저장의 소음 안내는 흔적 안내가 되었다
	stat_modifiers = {}
	for key: String in CORE_STAT_KEYS:
		stat_modifiers[key] = 0
	if data.has("stat_modifiers") and data["stat_modifiers"] is Dictionary:
		var saved_mods: Dictionary = data["stat_modifiers"] as Dictionary
		for key: String in CORE_STAT_KEYS:
			if saved_mods.has(key):
				stat_modifiers[key] = clampi(
					int(saved_mods[key]),
					int(STAT_DEBUFF_FLOOR.get(key, -2)),
					int(STAT_BUFF_CAP.get(key, 3))
				)
	# 구버전 세이브에는 이 키가 없으므로 빈 값에서 시작해 장비·효과 보정을 새로 반영한다.
	_applied_source_mods = {}
	if data.has("stat_source_modifiers") and data["stat_source_modifiers"] is Dictionary:
		var saved_src: Dictionary = data["stat_source_modifiers"] as Dictionary
		for key: String in CORE_STAT_KEYS:
			if saved_src.has(key):
				_applied_source_mods[key] = int(saved_src[key])
	_sync_source_stat_modifiers(false)

	if emit_signals:
		ap_changed.emit(current_ap, max_ap)
		_emit_inventory_changed()
		equipment_changed.emit(get_equipped_items())
		_emit_vitals_changed()
		stats_changed.emit(get_core_stat_details())
		effects_changed.emit(get_active_effects())
		save_mode_changed.emit(save_mode)
		day_advanced.emit(day)
		if is_victory():
			victory_achieved.emit(day, target_survival_days)
	return true


func _is_valid_save_payload(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if not data.has("day") and not data.has("vitals"):
		return false
	if data.has("vitals") and not (data["vitals"] is Dictionary):
		return false
	if data.has("cards") and not (data["cards"] is Array):
		return false
	return true


## 예전 저장의 카드는 옛 그림 폴더(assets) 경로를 갖고 있다. 이어하기에서도 새 그림(res://art/)이 나오게 바꾼다.
static func _migrate_saved_art_paths(raw_text: String) -> String:
	var migrated: String = raw_text
	for folder: String in ["items", "relics", "conditions", "enemies", "cards", "pois", "miniatures", "tokens", "ui/icons"]:
		migrated = migrated.replace("res://assets/%s/" % folder, "res://art/%s/" % folder)
	return migrated


func _read_save_file_dict(target_path: String, warn_on_error: bool = true) -> Dictionary:
	if not FileAccess.file_exists(target_path):
		return {"ok": false, "reason": &"file_not_found", "data": {}}

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		if warn_on_error:
			push_warning("GameState.load_from_file: 저장 파일을 열 수 없습니다 (%s)." % target_path)
		return {"ok": false, "reason": &"file_open_failed", "data": {}}

	var raw_text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(_migrate_saved_art_paths(raw_text))
	if parse_err != OK or not (json.data is Dictionary):
		if warn_on_error:
			push_warning("GameState.load_from_file: JSON 파싱 실패 (%s)." % target_path)
		return {"ok": false, "reason": &"parse_failed", "data": {}}

	return {"ok": true, "reason": &"", "data": json.data as Dictionary, "raw_text": raw_text}


func get_save_metadata(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH
	var backup_path: String = get_backup_path(target_path)
	var has_backup: bool = FileAccess.file_exists(backup_path)

	var primary_read: Dictionary = _read_save_file_dict(target_path, false)
	if bool(primary_read.get("ok", false)):
		var primary_data: Dictionary = primary_read.get("data", {}) as Dictionary
		if _is_valid_save_payload(primary_data):
			var meta: Dictionary = extract_save_meta(primary_data)
			meta["exists"] = true
			meta["valid"] = true
			meta["has_backup"] = has_backup
			meta["from_backup"] = false
			meta["path"] = target_path
			return meta

	if has_backup:
		var backup_read: Dictionary = _read_save_file_dict(backup_path, false)
		if bool(backup_read.get("ok", false)):
			var backup_data: Dictionary = backup_read.get("data", {}) as Dictionary
			if _is_valid_save_payload(backup_data):
				var b_meta: Dictionary = extract_save_meta(backup_data)
				b_meta["exists"] = true
				b_meta["valid"] = true
				b_meta["has_backup"] = true
				b_meta["from_backup"] = true
				b_meta["path"] = backup_path
				return b_meta

	return {
		"exists": FileAccess.file_exists(target_path) or has_backup,
		"valid": false,
		"saved_at": "",
		"schema_version": SAVE_SCHEMA_VERSION,
		"day": 0,
		"hp": 0,
		"card_count": 0,
		"is_alive": false,
		"victory": false,
		"has_backup": has_backup,
		"from_backup": false,
		"path": target_path,
	}


func save_to_file(path: String = DEFAULT_SAVE_PATH, extra: Dictionary = {}) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH
	var backup_path: String = get_backup_path(target_path)
	var backup_created: bool = false

	# 덮어쓰기 전 직전 정상 세이브만 안전 백업으로 보존 (손상 파일로 정상 백업을 덮어쓰지 않음)
	if FileAccess.file_exists(target_path):
		var prev_read: Dictionary = _read_save_file_dict(target_path, false)
		if bool(prev_read.get("ok", false)):
			var prev_data: Dictionary = prev_read.get("data", {}) as Dictionary
			if _is_valid_save_payload(prev_data):
				var bak_file: FileAccess = FileAccess.open(backup_path, FileAccess.WRITE)
				if bak_file != null:
					bak_file.store_string(str(prev_read.get("raw_text", "")))
					bak_file.close()
					backup_created = true

	var payload: Dictionary = to_save_dict(extra)
	var file: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		push_warning("GameState.save_to_file: 저장 파일을 열 수 없습니다 (%s)." % target_path)
		return {
			"ok": false,
			"reason": &"file_open_failed",
			"path": target_path,
			"backup_path": backup_path,
			"backup_created": backup_created,
		}

	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return {
		"ok": true,
		"reason": &"",
		"path": target_path,
		"backup_path": backup_path,
		"backup_created": backup_created,
		"meta": extract_save_meta(payload),
		"data": payload,
	}


func load_from_file(path: String = DEFAULT_SAVE_PATH, emit_signals: bool = true) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH
	var backup_path: String = get_backup_path(target_path)

	var primary_read: Dictionary = _read_save_file_dict(target_path, true)
	var primary_reason: StringName = StringName(primary_read.get("reason", &""))
	if bool(primary_read.get("ok", false)):
		var parsed: Dictionary = primary_read.get("data", {}) as Dictionary
		if from_save_dict(parsed, emit_signals):
			var extra_data: Dictionary = {}
			if parsed.has("extra") and parsed["extra"] is Dictionary:
				extra_data = (parsed["extra"] as Dictionary).duplicate(true)
			return {
				"ok": true,
				"reason": &"",
				"path": target_path,
				"backup_path": backup_path,
				"recovered_from_backup": false,
				"meta": extract_save_meta(parsed),
				"extra": extra_data,
			}
		primary_reason = &"invalid_save_data"

	# 주 세이브 손상·파싱 실패·부재 시 유효한 백업이 있으면 자동 폴백 복구
	if FileAccess.file_exists(backup_path):
		var backup_read: Dictionary = _read_save_file_dict(backup_path, false)
		if bool(backup_read.get("ok", false)):
			var backup_parsed: Dictionary = backup_read.get("data", {}) as Dictionary
			if from_save_dict(backup_parsed, emit_signals):
				var backup_extra: Dictionary = {}
				if backup_parsed.has("extra") and backup_parsed["extra"] is Dictionary:
					backup_extra = (backup_parsed["extra"] as Dictionary).duplicate(true)
				push_warning("GameState.load_from_file: 주 세이브(%s) 손상으로 백업(%s)에서 복구했습니다." % [target_path, backup_path])
				return {
					"ok": true,
					"reason": &"",
					"path": backup_path,
					"primary_path": target_path,
					"backup_path": backup_path,
					"recovered_from_backup": true,
					"meta": extract_save_meta(backup_parsed),
					"extra": backup_extra,
				}

	return {
		"ok": false,
		"reason": primary_reason,
		"path": target_path,
		"backup_path": backup_path,
		"recovered_from_backup": false,
		"meta": {},
		"extra": {},
	}


# ==============================================================================
# GDD v0.3.6: 저장 데이터 유무 분기 메인 메뉴 상태 및 런 이력(히스토리) 관리
# ==============================================================================
func has_valid_save_data(path: String = DEFAULT_SAVE_PATH) -> bool:
	var meta: Dictionary = get_save_metadata(path)
	return bool(meta.get("valid", false))


## 저장 데이터가 있으면 메인 메뉴(이어하기/새로 시작/이력/종료), 없으면 바로 플레이 진입 분기를 반환한다.
func get_initial_screen_state(save_path: String = DEFAULT_SAVE_PATH) -> StringName:
	return SCREEN_STATE_MAIN_MENU if has_valid_save_data(save_path) else SCREEN_STATE_PLAYING


func build_run_history_entry(end_state_override: StringName = &"") -> Dictionary:
	var state_name: StringName = end_state_override
	if state_name.is_empty():
		if not is_alive():
			state_name = &"game_over"
		elif is_victory():
			state_name = &"victory"
		else:
			state_name = &"abandoned"
	return {
		"ended_at": Time.get_datetime_string_from_system(false, false),
		"day": day,
		"target_survival_days": target_survival_days,
		"state": String(state_name),
		"end_reason": get_end_reason(),
		"ending_id": String(get_ending_id()),
		"game_mode": String(game_mode),
		"save_mode": String(save_mode),
		"card_count": _cards.size(),
		"run_records": get_run_records(),
	}


func load_run_history(history_path: String = DEFAULT_HISTORY_PATH) -> Array[Dictionary]:
	var target_path: String = history_path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_HISTORY_PATH
	var entries: Array[Dictionary] = []
	if not FileAccess.file_exists(target_path):
		return entries

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		return entries

	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	var arr_v: Variant = parsed.get("entries", []) if parsed is Dictionary else parsed
	if arr_v is Array:
		for item: Variant in (arr_v as Array):
			if item is Dictionary:
				entries.append((item as Dictionary).duplicate(true))
	return entries



func append_run_history(entry: Dictionary = {}, history_path: String = DEFAULT_HISTORY_PATH) -> Array[Dictionary]:
	var target_path: String = history_path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_HISTORY_PATH
	var entries: Array[Dictionary] = load_run_history(target_path)
	var to_add: Dictionary = entry.duplicate(true) if not entry.is_empty() else build_run_history_entry()
	entries.insert(0, to_add)
	while entries.size() > MAX_RUN_HISTORY_ENTRIES:
		entries.pop_back()
	var file: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"schema_version": 1, "entries": entries}, "\t"))
		file.close()
	return entries


func get_latest_run_history_entry(history_path: String = DEFAULT_HISTORY_PATH) -> Dictionary:
	var entries: Array[Dictionary] = load_run_history(history_path)
	if entries.is_empty():
		return {}
	return entries[0].duplicate(true)


# ==============================================================================
# B-01 연동: 활성 효과(버프/패시브/디버프) 및 수면/휴식 구역 판정·차등 스트레스 회복
# ==============================================================================
func add_active_effect(
	effect_id: String,
	label: String,
	category: StringName = EFFECT_CATEGORY_BUFF,
	remaining_turns: int = -1,
	detail: String = "",
	emit_signal: bool = true
) -> bool:
	var clean_id: String = effect_id.strip_edges()
	if clean_id.is_empty():
		return false
	var norm_cat: StringName = StringName(String(category).strip_edges().to_lower())
	if norm_cat != EFFECT_CATEGORY_BUFF and norm_cat != EFFECT_CATEGORY_PASSIVE and norm_cat != EFFECT_CATEGORY_DEBUFF:
		norm_cat = EFFECT_CATEGORY_BUFF
	var clean_label: String = label.strip_edges()
	if clean_label.is_empty():
		clean_label = clean_id
	var entry: Dictionary = {
		"id": clean_id,
		"label": clean_label,
		"category": norm_cat,
		"remaining_turns": remaining_turns,
		"detail": detail.strip_edges(),
	}
	var updated: bool = false
	for i: int in range(_active_effects.size()):
		if str(_active_effects[i].get("id", "")) == clean_id:
			_active_effects[i] = entry
			updated = true
			break
	if not updated:
		_active_effects.append(entry)
	_sync_source_stat_modifiers(emit_signal)
	if emit_signal:
		effects_changed.emit(get_active_effects())
	return true


func remove_active_effect(effect_id: String, emit_signal: bool = true) -> bool:
	var clean_id: String = effect_id.strip_edges()
	if clean_id.is_empty():
		return false
	for i: int in range(_active_effects.size()):
		if str(_active_effects[i].get("id", "")) == clean_id:
			_active_effects.remove_at(i)
			_sync_source_stat_modifiers(emit_signal)
			if emit_signal:
				effects_changed.emit(get_active_effects())
			return true
	return false


func clear_active_effects(emit_signal: bool = true) -> void:
	if _active_effects.is_empty():
		return
	_active_effects.clear()
	_sync_source_stat_modifiers(emit_signal)
	if emit_signal:
		effects_changed.emit(get_active_effects())


func get_explicit_active_effects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eff: Dictionary in _active_effects:
		var copy: Dictionary = eff.duplicate(true)
		copy["category"] = String(eff.get("category", EFFECT_CATEGORY_BUFF))
		out.append(copy)
	return out


func tick_active_effects(emit_signal: bool = true) -> Array[String]:
	var expired: Array[String] = []
	var kept: Array[Dictionary] = []
	var changed: bool = false
	for eff: Dictionary in _active_effects:
		var rem: int = int(eff.get("remaining_turns", -1))
		if rem > 0:
			var next_rem: int = rem - 1
			changed = true
			if next_rem <= 0:
				expired.append(str(eff.get("id", "")))
				continue
			var copy: Dictionary = eff.duplicate(true)
			copy["remaining_turns"] = next_rem
			kept.append(copy)
		else:
			kept.append(eff.duplicate(true))
	_active_effects = kept
	_sync_source_stat_modifiers(emit_signal)
	if changed and emit_signal:
		effects_changed.emit(get_active_effects())
	return expired


func _sum_effect_values(table: Dictionary) -> int:
	var total: int = 0
	for eff: Dictionary in _active_effects:
		total += int(table.get(str(eff.get("id", "")), 0))
	return total


## N-12 야간 경계: 턴 종료 시 적이 플레이어 타일로 파고드는 기습을 막을 확률(%)
func get_night_ambush_avoid_pct() -> int:
	return clampi(_sum_effect_values(EFFECT_NIGHT_AMBUSH_AVOID_PCT), 0, 100)


func get_active_effects(context: Dictionary = {}) -> Array[Dictionary]:
	var buffs: Array[Dictionary] = []
	var passives: Array[Dictionary] = []
	var debuffs: Array[Dictionary] = []
	var seen_ids: Dictionary = {}

	for eff: Dictionary in _active_effects:
		var eid: String = str(eff.get("id", ""))
		if eid.is_empty() or (eid == RestRecovery.BLEEDING_STOPPED_ID and not is_bleeding()):
			continue
		seen_ids[eid] = true
		var copy: Dictionary = eff.duplicate(true)
		var cat: StringName = StringName(str(eff.get("category", EFFECT_CATEGORY_BUFF)).to_lower())
		copy["category"] = cat
		match cat:
			EFFECT_CATEGORY_DEBUFF:
				debuffs.append(copy)
			EFFECT_CATEGORY_PASSIVE:
				passives.append(copy)
			_:
				buffs.append(copy)

	var stat_names: Dictionary = {
		"strength": "근력",
		"agility": "민첩",
		"investigation": "조사",
		"medicine": "의술",
		"finesse": "손재주",
		"willpower": "의지",
	}
	var sanity_tier: Dictionary = get_sanity_tier()
	for key: String in CORE_STAT_KEYS:
		var mod: int = get_stat_modifier(key)
		if mod == 0 or mod == int((sanity_tier["mods"] as Dictionary).get(key, 0)): # 정신력만으로 바뀐 스탯은 정신력 단계 칩에 함께 적는다
			continue
		var sid: String = "stat_mod_%s" % key
		if seen_ids.has(sid):
			continue
		var sname: String = str(stat_names.get(key, key))
		if mod > 0:
			buffs.append({
				"id": sid,
				"label": "%s +%d" % [sname, mod],
				"category": EFFECT_CATEGORY_BUFF,
				"remaining_turns": -1,
				"detail": "스탯 상승 보정",
			})
		else:
			debuffs.append({
				"id": sid,
				"label": "%s %d" % [sname, mod],
				"category": EFFECT_CATEGORY_DEBUFF,
				"remaining_turns": -1,
				"detail": "스탯 하락 보정",
			})

	# 환경/거점/모드 패시브
	if has_shelter and not seen_ids.has("passive_shelter"):
		passives.append({
			"id": "passive_shelter",
			"label": "거점 확보",
			"category": EFFECT_CATEGORY_PASSIVE,
			"remaining_turns": -1,
			"detail": "안전 수면 및 한파 완화",
		})
	if bool(context.get("in_cover", false)) and not seen_ids.has("passive_cover"):
		passives.append({
			"id": "passive_cover",
			"label": "지형 은엄폐",
			"category": EFFECT_CATEGORY_PASSIVE,
			"remaining_turns": -1,
			"detail": "적 시야 탐지 차단",
		})
	if bool(context.get("near_river", false)) and not seen_ids.has("passive_river"):
		passives.append({
			"id": "passive_river",
			"label": "강물 인접",
			"category": EFFECT_CATEGORY_PASSIVE,
			"remaining_turns": -1,
			"detail": "채수 가능",
		})
	if is_ironman_mode() and not seen_ids.has("passive_ironman"):
		passives.append({
			"id": "passive_ironman",
			"label": "철인 모드",
			"category": EFFECT_CATEGORY_PASSIVE,
			"remaining_turns": -1,
			"detail": "행동마다 자동 저장",
		})

	# 바이탈 기반 상태이상 디버프
	if hp > 0 and hp * 100 <= max_hp * BLEEDING_HP_PCT and not seen_ids.has("cond_bleeding"):
		debuffs.append({
			"id": "cond_bleeding",
			"label": "출혈 위험",
			"category": EFFECT_CATEGORY_DEBUFF,
			"remaining_turns": -1,
			"detail": "체력 30% 이하" + ("" if _has_effect(RestRecovery.BLEEDING_STOPPED_ID) else " · 잘 때 체력 -%d" % _get_difficulty_int("sleep_bleed")),
		})
	if infection >= INFECTION_STAGE_INFECTED and not seen_ids.has("cond_infection"):
		debuffs.append({
			"id": "cond_infection",
			"label": "감염 %s" % INFECTION_STAGE_LABELS[get_infection_stage(infection)],
			"category": EFFECT_CATEGORY_DEBUFF,
			"remaining_turns": -1,
			"detail": _describe_infection_effects(),
		})
	if infection_suppressed_days > 0 and not seen_ids.has("infection_suppressed"):
		buffs.append({
			"id": "infection_suppressed",
			"label": "감염 억제 %d일" % infection_suppressed_days,
			"category": EFFECT_CATEGORY_BUFF,
			"remaining_turns": -1,
			"detail": "약효로 감염이 자연 증가하지 않습니다",
		})
	if body_temp <= BODY_TEMP_HP_LOSS_LOW and not seen_ids.has("cond_hypothermia"):
		debuffs.append({
			"id": "cond_hypothermia",
			"label": "저체온증",
			"category": EFFECT_CATEGORY_DEBUFF,
			"remaining_turns": -1,
			"detail": "턴 종료 체력 감소 · 수면 회복 없음",
		})
	var sanity_sign: int = SanityEffects.get_tier_sign(sanity_tier)
	if sanity_sign != 0:
		var sanity_parts: PackedStringArray = PackedStringArray(["정신력 %s" % SanityEffects.format_range(SanityEffects.TIERS.find(sanity_tier))])
		for key: String in sanity_tier["mods"]:
			sanity_parts.append("%s %+d" % [stat_names[key], int(sanity_tier["mods"][key])])
		if stress >= HIGH_STRESS_THRESHOLD:
			sanity_parts.append("수면 회복 %d%%" % RestRecovery.FACTOR_PCT[&"high_stress"])
		(buffs if sanity_sign > 0 else debuffs).append({
			"id": "%s%s" % [SanityEffects.EFFECT_ID_PREFIX, sanity_tier["id"]],
			"label": sanity_tier["label"],
			"category": EFFECT_CATEGORY_BUFF if sanity_sign > 0 else EFFECT_CATEGORY_DEBUFF,
			"remaining_turns": -1,
			"detail": " · ".join(sanity_parts),
		})

	var merged: Array[Dictionary] = []
	var crises: Array[Dictionary] = [get_crisis()]
	if crises[0].get("active", false):
		crises.append(CrisisSystem.get_forecast(self, day)) # 진행 중인 위기가 다음 예고를 가리지 않게 한다
	for crisis: Dictionary in crises: # 가장 먼저 보이게 맨 앞에 둔다
		if crisis.is_empty():
			continue
		merged.append({
			"id": "crisis_%s" % crisis["kind"],
			"label": ("%s %d일 남음" if crisis["active"] else "%s %d일 전") % [crisis["label"], crisis["days"]],
			"category": EFFECT_CATEGORY_DEBUFF,
			"remaining_turns": -1,
			"detail": CrisisSystem.describe(self, crisis),
		})
	var lull_left: int = CrisisSystem.get_lull_days_left(self, day)
	if lull_left > 0:
		buffs.append({
			"id": "crisis_lull",
			"label": translate_key("ui.crisis.lull", locale) % [lull_left],
			"category": EFFECT_CATEGORY_BUFF,
			"remaining_turns": -1,
			"detail": translate_key("ui.crisis.lull_desc", locale),
		})
	merged.append_array(buffs)
	merged.append_array(passives)
	merged.append_array(debuffs)
	return merged


func _describe_infection_effects() -> String:
	var parts: PackedStringArray = PackedStringArray(["판정 %d" % get_infection_penalty()])
	if infection >= INFECTION_STAGE_WORSE:
		parts.append("민첩 -1")
	if get_infection_daily_hp_loss() > 0:
		parts.append("하루 체력 -%d" % get_infection_daily_hp_loss())
	var rest_pct: int = RestRecovery.FACTOR_PCT[get_infection_stage(infection)]
	parts.append("수면 회복 %d%%" % rest_pct if rest_pct > 0 else "수면 회복 없음")
	if get_night_infection_gain() > 0:
		parts.append("하루 감염 +%d" % get_night_infection_gain())
	return " · ".join(parts)


const TENT_SLEEP_REASON: String = "텐트에서 휴식"


func evaluate_sleep_zone(tile_summary: Dictionary = {}, traces_summary: Dictionary = {}) -> Dictionary:
	var traces_level: StringName = StringName(traces_summary.get("level", &"low"))
	var ent_v: Variant = tile_summary.get("entity", null)
	var has_hostile_here: bool = false
	if ent_v is Dictionary and not (ent_v as Dictionary).is_empty():
		var ent_type: StringName = StringName(str((ent_v as Dictionary).get("type", "")).strip_edges().to_lower())
		has_hostile_here = (ent_type != &"" and ent_type != &"survivor" and ent_type != &"npc")
	var nearby_hostile: bool = bool(tile_summary.get("nearby_hostile", false))
	var poi_type: StringName = StringName(str(tile_summary.get("poi_type", "")).strip_edges().to_lower())
	var poi_label: String = str(tile_summary.get("poi_label", "")).strip_edges()
	var risk_level: StringName = StringName(str(tile_summary.get("risk_level", "low")).strip_edges().to_lower())
	var provides_cover: bool = bool(tile_summary.get("provides_cover", false))

	var is_safe: bool = false
	var is_normal: bool = false
	var reason: String = ""
	var rule: StringName = &"building" # 결과를 정한 항목. 턴 종료 창의 판정 설명에 쓴다

	if has_hostile_here or nearby_hostile:
		rule = &"enemy"
		is_safe = false
		reason = "인근 적대 위협 감지"
	elif traces_level == &"high":
		rule = &"traces"
		is_safe = false
		reason = "흔적이 너무 많음"
	elif has_shelter:
		is_safe = true
		reason = "거점 확보"
	elif poi_type == SpecialTiles.HOT_SPRING:
		is_safe = true
		reason = "온천 휴식"
	elif StringName(str(tile_summary.get("trader", ""))) == TradeSystem.CAMP:
		is_safe = true
		reason = "생존자 캠프"
	elif poi_type == &"house" or poi_type == &"tent" or poi_type == &"supply_post":
		is_safe = true
		reason = "%s 은신처" % (poi_label if not poi_label.is_empty() else "시설")
	elif bool(tile_summary.get("tent", false)): # 오늘 밤 텐트를 치기로 했다
		is_safe = true
		reason = TENT_SLEEP_REASON
	elif get_outdoor_temp() <= 4.0:
		rule = &"cold"
		is_safe = false
		reason = "한파 야외 노숙"
	elif risk_level == &"safe" or risk_level == &"low":
		# HexGrid.RISK_SAFE("safe")가 정본이며 "low"는 구버전 호출 호환용이다.
		rule = &"terrain"
		is_safe = true
		reason = "평온한 지형"
	elif risk_level == &"medium":
		rule = &"terrain"
		is_normal = true
		reason = "은엄폐 지형 야영" if provides_cover else "보통 위험 지형 야영"
	else:
		rule = &"terrain"
		is_safe = false
		reason = "위험 지형 야외 노숙" if risk_level == &"high" else "노출된 야외 구역"

	if is_normal:
		return {
			"zone": SLEEP_ZONE_NORMAL,
			"rule": rule,
			"is_safe": false,
			"zone_label": "보통 구역",
			"zone_badge": "NORMAL ZONE",
			"reason": reason,
			"stress_relief": 0,
		}
	var zone_id: StringName = SLEEP_ZONE_SAFE if is_safe else SLEEP_ZONE_DANGER
	var stress_relief: int = int(get_balance("sleep_sanity")) if is_safe else 0
	return {
		"zone": zone_id,
		"rule": rule,
		"is_safe": is_safe,
		"zone_label": "안전 구역" if is_safe else "위험 구역",
		"zone_badge": "SAFE ZONE" if is_safe else "DANGER ZONE",
		"reason": reason,
		"stress_relief": stress_relief,
	}


func apply_sleep_rest_recovery(zone_info: Dictionary) -> Dictionary:
	var is_safe: bool = bool(zone_info.get("is_safe", false))
	var is_normal: bool = StringName(str(zone_info.get("zone", ""))) == SLEEP_ZONE_NORMAL
	var requested_relief: int = maxi(0, int(zone_info.get("stress_relief", 0)))
	var before_stress: int = stress
	if stress >= StatGrowth.ROUGH_NIGHT_STRESS or not (is_safe or is_normal):
		gain_action_exp(&"rough_night")
	if requested_relief > 0:
		modify_stress(-requested_relief)
	var actual_delta: int = stress - before_stress

	var applied_effect_label: String = ""
	if is_safe:
		remove_active_effect("restless_night", false)
		add_active_effect(
			"well_rested",
			"숙면",
			EFFECT_CATEGORY_BUFF,
			SLEEP_SAFE_WELL_RESTED_TURNS,
			"민첩 +1 · 채집 행운 +5%",
			true
		)
		applied_effect_label = "▲ 숙면 (%dT)" % SLEEP_SAFE_WELL_RESTED_TURNS
	elif is_normal:
		# 보통 구역: 숙면·불안한 밤 모두 부여하지 않고 이전 수면 효과만 정리한다.
		remove_active_effect("restless_night", false)
		remove_active_effect("well_rested", true)
	else:
		remove_active_effect("well_rested", false)
		add_active_effect(
			"restless_night",
			"불안한 밤",
			EFFECT_CATEGORY_DEBUFF,
			SLEEP_DANGER_RESTLESS_TURNS,
			"민첩 -1 · 채집 행운 -10%",
			true
		)
		applied_effect_label = "▼ 불안한 밤 (%dT)" % SLEEP_DANGER_RESTLESS_TURNS

	return {
		"zone": SLEEP_ZONE_SAFE if is_safe else (SLEEP_ZONE_NORMAL if is_normal else SLEEP_ZONE_DANGER),
		"is_safe": is_safe,
		"zone_label": str(zone_info.get("zone_label", "안전 구역" if is_safe else "위험 구역")),
		"zone_badge": str(zone_info.get("zone_badge", "SAFE ZONE" if is_safe else "DANGER ZONE")),
		"reason": str(zone_info.get("reason", "")),
		"stress_before": before_stress,
		"stress_after": stress,
		"stress_delta": actual_delta,
		"requested_stress_relief": requested_relief,
		"applied_effect_label": applied_effect_label,
	}


# ==============================================================================
# Phase 3: 장비 3칸(무기/방어구/도구), 무게 게이지, 월드 시드, 수동 세이브 슬롯 관리
# ==============================================================================
static func get_manual_slot_path(slot_index: int) -> String:
	var idx: int = clampi(slot_index, 1, MANUAL_SAVE_SLOT_COUNT)
	return "user://save_slot_%d.json" % idx


static func delete_save_file(path: String) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		return {"ok": false, "reason": &"empty_path", "deleted_primary": false, "deleted_backup": false}
	var backup_path: String = get_backup_path(target_path)
	var del_primary: bool = false
	var del_backup: bool = false
	if FileAccess.file_exists(target_path):
		var err_p: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(target_path))
		del_primary = (err_p == OK) or (not FileAccess.file_exists(target_path))
	if FileAccess.file_exists(backup_path):
		var err_b: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
		del_backup = (err_b == OK) or (not FileAccess.file_exists(backup_path))
	return {
		"ok": del_primary or del_backup or (not FileAccess.file_exists(target_path)),
		"path": target_path,
		"deleted_primary": del_primary,
		"deleted_backup": del_backup,
	}


static func parse_world_seed_text(seed_text: String) -> int:
	var cleaned: String = seed_text.strip_edges()
	if cleaned.is_empty():
		return DEFAULT_WORLD_SEED
	if cleaned.is_valid_int():
		return maxi(1, abs(cleaned.to_int()))
	var upper: String = cleaned.to_upper()
	var hash_val: int = 2166136261
	for i: int in range(upper.length()):
		hash_val = int((hash_val * 16777619) ^ upper.unicode_at(i)) & 0x7FFFFFFF
	return (hash_val % 899999) + 100000


static func format_world_seed_code(seed_value: int) -> String:
	var s: int = maxi(1, abs(seed_value))
	var tags: Array[String] = ["WOLF", "PINE", "MILL", "CAMP", "RIVER", "ASH", "FROST", "CROW"]
	var part1: int = (s % 9000) + 1000
	var mid_letter: String = char(65 + ((s / 7) % 26))
	var mid_num: int = (s / 13) % 90 + 10
	var tag: String = tags[s % tags.size()]
	return "%04d-%s%02d-%s" % [part1, mid_letter, mid_num, tag]


func set_world_seed(seed_value: int) -> int:
	world_seed = maxi(1, abs(seed_value))
	world_seed_code = ""
	return world_seed


func set_world_seed_from_text(seed_text: String) -> Dictionary:
	var cleaned: String = seed_text.strip_edges()
	if cleaned.is_empty():
		return {"seed": world_seed, "code": get_world_seed_code(), "is_custom_code": not world_seed_code.is_empty()}
	if cleaned.is_valid_int():
		world_seed = maxi(1, abs(cleaned.to_int()))
		world_seed_code = ""
		return {"seed": world_seed, "code": get_world_seed_code(), "is_custom_code": false}
	world_seed = parse_world_seed_text(cleaned)
	world_seed_code = cleaned.to_upper()
	return {"seed": world_seed, "code": world_seed_code, "is_custom_code": true}


func get_world_seed() -> int:
	return world_seed


func get_world_seed_code() -> String:
	if not world_seed_code.is_empty():
		return world_seed_code
	return format_world_seed_code(world_seed)


func randomize_world_seed() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var next_seed: int = rng.randi_range(100000, 999999)
	if next_seed == world_seed:
		next_seed = ((next_seed + 137) % 899999) + 100000
	world_seed = next_seed
	world_seed_code = ""
	return world_seed


static func infer_equipment_slot(card: Dictionary) -> String:
	if card.is_empty():
		return ""
	var explicit_slot: String = str(card.get("equip_slot", "")).strip_edges().to_lower()
	if EQUIPMENT_SLOT_KEYS.has(explicit_slot):
		return explicit_slot
	var cid: String = str(card.get("id", "")).strip_edges().to_lower()
	var cat: String = str(card.get("category", "")).strip_edges().to_lower()
	if GEAR_STATS.has(cid):
		return GEAR_STATS[cid]["slot"]
	if cid == "ammo_box": # 탄약은 쥐는 장비가 아니다
		return ""
	if (
		is_firearm(cid) or cid.contains("spear") or cid.contains("knife") or cid.contains("blade")
		or cid.contains("bat") or cid.contains("axe") or cid.contains("bow")
		or cid.contains("gun") or cid.contains("club") or cid.contains("sword")
		or cid.contains("crowbar") or cid.contains("weapon")
	):
		return "weapon"
	if (
		cid.contains("armor") or cid.contains("vest")
		or cid.contains("coat") or cid.contains("jacket") or cid.contains("shield")
		or cid.contains("pad") or cid.contains("glove") or cid.contains("boot")
	):
		return "armor"
	return ""


static func is_makeshift(card_id: String) -> bool:
	return bool((GEAR_STATS.get(card_id, {}) as Dictionary).get("makeshift", false))


static func get_gear_stats(card_id: String) -> Dictionary:
	return Tuning.table("gear", GEAR_STATS).get(card_id.strip_edges().to_lower(), {})


## 장비 하나의 수치. 카드에 적힌 값이 있으면 그 값, 없으면 표의 값.
static func get_gear_value(item: Dictionary, field: String) -> int:
	return int(item.get(field, get_gear_stats(str(item.get("id", ""))).get(field, 0)))


## 맞을 때 몸을 지켜 주는 장비. 방어구 칸의 옷과 도구 칸의 헬멧이 있다. 맞으면 닳고, 수리할 수 있고, 난이도 보너스를 받는다.
static func is_protective(card: Dictionary) -> bool:
	return infer_equipment_slot(card) == "armor" or get_gear_value(card, "defense_bonus") > 0


## 도구 칸 장비 하나의 수치. 헬멧의 방어에는 방어구처럼 난이도 보너스가 붙는다.
func get_tool_bonus(item: Dictionary, field: String) -> int:
	return get_gear_bonus(item, field) if field == "defense_bonus" and is_protective(item) else get_gear_value(item, field)


## 낀 장비 세 칸이 주는 효과의 합 (warmth, vision_bonus, flee_bonus_pct처럼 스탯이 아닌 것)
func get_equipment_effect(field: String) -> int:
	var total: int = 0
	for slot_key: String in EQUIPMENT_SLOT_KEYS:
		total += get_gear_value(_equipped_items[slot_key], field)
	return total


static func get_card_weight(card: Dictionary) -> float:
	if card.is_empty():
		return 0.0
	if card.has("weight"):
		return maxf(0.1, float(card.get("weight", 1.0)))
	var cid: String = str(card.get("id", "")).strip_edges().to_lower()
	var cat: String = str(card.get("category", "")).strip_edges().to_lower()
	var slot: String = infer_equipment_slot(card)
	if slot == "weapon" or slot == "armor" or cat == "equipment":
		return 2.0
	if slot == "accessory" or cat == "tool":
		return 1.4
	if cat == "food" or cid.contains("food") or cid.contains("water"):
		return 1.2
	if cat == "medicine" or cid.contains("bandage") or cid.contains("med") or cid.contains("pill") or cid.contains("herb"):
		return 0.5
	return 0.8


func get_max_inventory_weight() -> float:
	var str_bonus: float = float(get_strength_card_limit_bonus()) * 1.5
	return maxf(MIN_WEIGHT_LIMIT, DEFAULT_BASE_WEIGHT_LIMIT + str_bonus)


func get_inventory_weight_info() -> Dictionary:
	var bag_weight: float = 0.0
	for c: Dictionary in _cards:
		bag_weight += get_card_weight(c)
	var eq_weight: float = 0.0
	for sk: String in EQUIPMENT_SLOT_KEYS:
		var item_v: Variant = _equipped_items.get(sk, {})
		if item_v is Dictionary and not (item_v as Dictionary).is_empty():
			eq_weight += get_card_weight(item_v as Dictionary) * 0.5
	var total_weight: float = snappedf(bag_weight + eq_weight, 0.1)
	var max_weight: float = snappedf(get_max_inventory_weight(), 0.1)
	var ratio: float = clampf(total_weight / maxf(0.1, max_weight), 0.0, 2.0)
	return {
		"current": total_weight,
		"bag_weight": snappedf(bag_weight, 0.1),
		"equipped_weight": snappedf(eq_weight, 0.1),
		"max": max_weight,
		"ratio": ratio,
		"overweight": total_weight > max_weight,
	}


func get_equipped_items() -> Dictionary:
	var copy: Dictionary = {}
	for sk: String in EQUIPMENT_SLOT_KEYS:
		var item_v: Variant = _equipped_items.get(sk, {})
		copy[sk] = (item_v as Dictionary).duplicate(true) if item_v is Dictionary else {}
	return copy


func get_equipped_item(slot_key: String) -> Dictionary:
	var sk: String = slot_key.strip_edges().to_lower()
	if not EQUIPMENT_SLOT_KEYS.has(sk):
		return {}
	var item_v: Variant = _equipped_items.get(sk, {})
	return (item_v as Dictionary).duplicate(true) if item_v is Dictionary else {}


func get_equipment_bonuses() -> Dictionary:
	var weapon: Dictionary = get_equipped_item("weapon")
	var armor: Dictionary = get_equipped_item("armor")
	var tool: Dictionary = get_equipped_item("accessory")
	var bonuses: Dictionary = {
		"weapon_bonus": get_gear_value(tool, "weapon_bonus") + (get_gear_bonus(weapon, "weapon_bonus") if not weapon.is_empty() else 0),
		"defense_bonus": get_tool_bonus(tool, "defense_bonus") + (get_gear_bonus(armor, "defense_bonus") if not armor.is_empty() else 0),
		"equipped_count": [weapon, armor, tool].filter(func(item: Dictionary) -> bool: return not item.is_empty()).size(),
	}
	for key: String in CORE_STAT_KEYS:
		bonuses["%s_bonus" % key] = get_equipment_effect("%s_bonus" % key)
	for field: String in ["warmth", "vision_bonus", "flee_bonus_pct"]:
		bonuses[field] = get_equipment_effect(field)
	return bonuses


## 무기의 공격력(weapon_bonus)이나 방어구의 방어(defense_bonus). 난이도 보너스를 포함한다.
func get_gear_bonus(item: Dictionary, field: String) -> int:
	var fallback: int = DEFAULT_ARMOR_BONUS
	if field == "weapon_bonus":
		if is_empty_firearm(item):
			return 0 # 빈 총은 때리는 데 도움이 되지 않는다
		fallback = DEFAULT_WEAPON_BONUS
	return maxi(1, int(item.get(field, get_gear_stats(str(item.get("id", ""))).get(field, fallback)))) + _get_difficulty_int("gear_bonus")


static func _get_item_definition(card_id: String) -> Dictionary:
	return load("res://scripts/core/foraging_system.gd").get_item_definition(card_id) as Dictionary


## 총의 durability는 남은 탄약이다. 0이 되어도 부서지지 않고, 수리가 아니라 재장전으로 채운다.
static func is_firearm(card_id: String) -> bool:
	return bool(_get_item_definition(card_id).get("is_firearm", false))


static func is_empty_firearm(card: Dictionary) -> bool:
	var card_id: String = str(card.get("id", ""))
	return is_firearm(card_id) and int(card.get("durability", get_max_durability(card_id))) <= 0


static func get_fire_noise(card_id: String) -> int:
	return int(_get_item_definition(card_id).get("fire_noise", 0))


## 유물까지 따진 총소리의 소음 단계. 소음기가 있어도 소리가 아주 사라지지는 않는다.
func get_shot_noise(card_id: String) -> int:
	return maxi(mini(1, get_fire_noise(card_id)), get_fire_noise(card_id) - get_relic_effect("gun_noise_cut"))


## 전투에서 쓰는 무기. 장착한 것이 없거나 탄약이 떨어진 총이면 가방에서 공격력이 가장 높은 근접 무기를 꺼내 쓴다. 맨손이면 빈 값.
func get_combat_weapon() -> Dictionary:
	var equipped: Dictionary = get_equipped_item("weapon")
	var index: int = _find_bag_weapon() if is_using_bag_weapon() else -1
	return _cards[index].duplicate(true) if index >= 0 else equipped


func is_using_bag_weapon() -> bool:
	var equipped: Dictionary = get_equipped_item("weapon")
	return (equipped.is_empty() or is_empty_firearm(equipped)) and _find_bag_weapon() >= 0


func _find_bag_weapon() -> int:
	var best: int = -1
	for i: int in range(_cards.size()):
		if infer_equipment_slot(_cards[i]) != "weapon" or is_firearm(str(_cards[i].get("id", ""))) or is_makeshift(str(_cards[i].get("id", ""))): # 총은 장착해야만 쏜다. 돌은 재료라 멋대로 쓰지 않는다
			continue
		if best < 0 or get_gear_bonus(_cards[i], "weapon_bonus") > get_gear_bonus(_cards[best], "weapon_bonus"):
			best = i
	return best


static func get_weapon_hit_penalty(weapon: Dictionary) -> int:
	return get_gear_value(weapon, "hit_penalty")


static func get_max_durability(card_id: String) -> int:
	var definition: Dictionary = _get_item_definition(card_id)
	return int(definition.get("max_durability", definition.get("durability", 0)))


## 전투에서 쓰는 무기의 내구도를 깎고 0이 되면 없앤다. 총은 탄약이 떨어져도 남는다. {"card", "left", "max", "broken", "is_firearm"}, 맨손이면 빈 값.
## 전투 도중에 부르므로 시그널은 보내지 않는다. 화면은 HUD가 행동이 끝난 뒤 새로 그린다.
func wear_combat_weapon(amount: int = 1) -> Dictionary:
	var index: int = _find_bag_weapon() if is_using_bag_weapon() else -1
	var is_equipped: bool = index < 0
	if is_equipped and (get_equipped_item("weapon").is_empty() or is_empty_firearm(_equipped_items["weapon"])):
		return {}
	var weapon: Dictionary = _equipped_items["weapon"] if is_equipped else _cards[index]
	var max_durability: int = get_max_durability(str(weapon.get("id", "")))
	if max_durability <= 0:
		return {}
	var left: int = maxi(0, int(weapon.get("durability", max_durability)) - amount)
	weapon["durability"] = left
	var is_gun: bool = is_firearm(str(weapon.get("id", "")))
	var report: Dictionary = {"card": weapon.duplicate(true), "left": left, "max": maxi(max_durability, left), "broken": left <= 0 and not is_gun, "is_firearm": is_gun}
	if left <= 0 and not is_gun:
		if is_equipped:
			_equipped_items["weapon"] = {}
		else:
			_cards.remove_at(index)
		_sync_source_stat_modifiers(false)
	return report


## 판정에 쓴 소모성 도구를 1 닳게 하고 0이 되면 없앤다. 여러 개면 가장 닳은 것부터. {"card", "left"}, 없으면 빈 값.
func wear_tool(card_id: String) -> Dictionary:
	var index: int = -1
	var limit: int = get_max_durability(card_id)
	for i: int in range(_cards.size()):
		if str(_cards[i].get("id", "")) == card_id and (index < 0 or int(_cards[i].get("durability", limit)) < int(_cards[index].get("durability", limit))):
			index = i
	if index < 0 or limit <= 0:
		return {}
	var card: Dictionary = _cards[index]
	card["durability"] = maxi(0, int(card.get("durability", limit)) - 1)
	if int(card["durability"]) <= 0:
		_cards.remove_at(index)
	_emit_inventory_changed()
	return {"card": card.duplicate(true), "left": int(card["durability"])}


## 맞을 때마다 입은 방어구의 내구도를 깎고 0이 되면 없앤다. 돌려주는 값은 wear_combat_weapon()과 같다.
func wear_armor(amount: int = 1) -> Dictionary:
	return _wear_protection("armor", amount)


## 도구 칸의 헬멧도 맞을 때마다 닳는다. 다른 도구는 닳지 않는다.
func wear_helmet(amount: int = 1) -> Dictionary:
	return _wear_protection("accessory", amount) if is_protective(_equipped_items["accessory"]) else {}


func _wear_protection(slot_key: String, amount: int) -> Dictionary:
	var armor: Dictionary = _equipped_items[slot_key]
	var max_durability: int = get_max_durability(str(armor.get("id", "")))
	if max_durability <= 0:
		return {}
	var left: int = maxi(0, int(armor.get("durability", max_durability)) - amount)
	armor["durability"] = left
	var report: Dictionary = {"card": armor.duplicate(true), "left": left, "max": maxi(max_durability, left), "broken": left <= 0, "is_firearm": false}
	if left <= 0:
		_equipped_items[slot_key] = {}
		_sync_source_stat_modifiers(false)
	return report


## 수리할 장비. 장착한 무기, 방어구, 헬멧 가운데 가장 닳은 것, 모두 멀쩡하면 가방에서 가장 많이 닳은 것.
## {"index": 가방 순번(장착 중이면 -1), "slot": 장비 칸, "card", "left", "max"}
func get_repair_target() -> Dictionary:
	var worn: Array[Dictionary] = [get_equipped_item("weapon"), get_equipped_item("armor"), get_equipped_item("accessory")]
	var target: Dictionary = _find_most_worn(worn)
	if not target.is_empty():
		target["index"] = -1
		return target
	return _find_most_worn(_cards)


func _find_most_worn(cards: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	for i: int in range(cards.size()):
		var card: Dictionary = cards[i]
		var slot: String = infer_equipment_slot(card)
		if not (slot == "weapon" or is_protective(card)) or is_firearm(str(card.get("id", ""))) or is_makeshift(str(card.get("id", ""))): # 총은 재장전한다
			continue
		var limit: int = get_max_durability(str(card.get("id", "")))
		var left: int = int(card.get("durability", limit))
		if left < limit and (best.is_empty() or left * int(best["max"]) < int(best["left"]) * limit):
			best = {"index": i, "slot": slot, "card": card.duplicate(true), "left": left, "max": limit}
	return best


## 수리할 장비의 내구도를 amount만큼 되돌린다(최대치까지). 고친 카드를 돌려주고, 고칠 것이 없으면 빈 값.
func repair_gear(amount: int) -> Dictionary:
	var target: Dictionary = get_repair_target()
	if target.is_empty():
		return {}
	var card: Dictionary = _equipped_items[target["slot"]] if int(target["index"]) < 0 else _cards[target["index"]]
	card["durability"] = mini(int(target["max"]), int(target["left"]) + amount)
	if int(target["index"]) < 0:
		equipment_changed.emit(get_equipped_items())
	else:
		_emit_inventory_changed()
	return card.duplicate(true)


## 재장전할 총. 장착한 총이 덜 찼으면 그것, 아니면 가방에서 탄약이 가장 적게 남은 총. {"index": 가방 순번(장착 중이면 -1), "card", "left", "max", "loaded": 탄약 상자 1개를 쓴 뒤의 잔탄}
func get_reload_target() -> Dictionary:
	var best: Dictionary = {}
	var guns: Array[Dictionary] = [get_equipped_item("weapon")]
	guns.append_array(_cards)
	for i: int in range(guns.size()):
		var card_id: String = str(guns[i].get("id", ""))
		if not is_firearm(card_id):
			continue
		var limit: int = get_max_durability(card_id)
		var left: int = int(guns[i].get("durability", limit))
		if left >= limit:
			continue
		var loaded: int = mini(limit, left + int(get_gear_stats(card_id).get("reload_amount", limit)))
		if i == 0:
			return {"index": -1, "card": guns[i], "left": left, "max": limit, "loaded": loaded}
		if best.is_empty() or left * int(best["max"]) < int(best["left"]) * limit:
			best = {"index": i - 1, "card": guns[i].duplicate(true), "left": left, "max": limit, "loaded": loaded}
	return best


## 재장전할 총에 탄약 상자 1개만큼 채운다. 채운 카드를 돌려주고, 채울 총이 없으면 빈 값. 탄약 상자는 부르는 쪽이 치운다.
func reload_firearm() -> Dictionary:
	var target: Dictionary = get_reload_target()
	if target.is_empty():
		return {}
	var card: Dictionary = _equipped_items["weapon"] if int(target["index"]) < 0 else _cards[target["index"]]
	card["durability"] = int(target["loaded"])
	if int(target["index"]) < 0:
		equipment_changed.emit(get_equipped_items())
	else:
		_emit_inventory_changed()
	return card.duplicate(true)


## 이 장비 하나가 주는 공격력·방어·스탯과 그 밖의 효과. 실제 전투가 쓰는 계산을 그대로 쓴다.
func get_item_equipment_bonuses(item: Dictionary) -> Dictionary:
	var slot_key: String = infer_equipment_slot(item)
	if slot_key.is_empty():
		return {}
	var worn: Dictionary = _equipped_items
	_equipped_items = {"weapon": {}, "armor": {}, "accessory": {}, slot_key: item}
	var bonuses: Dictionary = get_equipment_bonuses()
	_equipped_items = worn
	return bonuses


## 카드를 장착했을 때의 스탯 변화량을 상태 변경 없이 계산한다 (배낭 적용 전 미리보기용).
func preview_equip_stat_deltas(card: Dictionary) -> Dictionary:
	var slot_key: String = infer_equipment_slot(card)
	var deltas: Dictionary = {}
	if slot_key.is_empty():
		return deltas
	var before: Dictionary = get_equipment_bonuses()
	var prev_item: Variant = _equipped_items[slot_key]
	_equipped_items[slot_key] = card
	var after: Dictionary = get_equipment_bonuses()
	_equipped_items[slot_key] = prev_item
	for stat_name: String in CORE_STAT_KEYS:
		var diff: int = int(after["%s_bonus" % stat_name]) - int(before["%s_bonus" % stat_name])
		if diff != 0:
			deltas[stat_name] = diff
	return deltas


## 장비를 끼면 바뀌는 파생 수치(공격력·방어·탐색 운·도주 확률). 식은 get_derived_combat_stats()와 같다.
func preview_equip_derived_deltas(card: Dictionary) -> Dictionary:
	var slot_key: String = infer_equipment_slot(card)
	if slot_key.is_empty():
		return {}
	var stats: Dictionary = preview_equip_stat_deltas(card)
	var before: Dictionary = get_derived_combat_stats()
	var prev_item: Variant = _equipped_items[slot_key]
	_equipped_items[slot_key] = card
	var after: Dictionary = get_derived_combat_stats() # 장비 보너스는 바로 반영되고, 능력치 몫은 아래에서 더한다
	_equipped_items[slot_key] = prev_item
	var changes: Dictionary = {
		"attack": int(after["attack_min"]) - int(before["attack_min"]) + int(stats.get("strength", 0)),
		"defense": int(after["defense_cover"]) - int(before["defense_cover"]),
		"luck": int(after["scavenge_luck_pct"]) - int(before["scavenge_luck_pct"]) + int(stats.get("investigation", 0)) * 5 + int(stats.get("finesse", 0)) * 3,
		"flee": int(after["speed_flee_pct"]) - int(before["speed_flee_pct"]) + int(stats.get("agility", 0)) * 6,
	}
	for key: String in changes.keys():
		if int(changes[key]) == 0:
			changes.erase(key)
	return changes


func equip_card_at(card_index: int, slot_override: String = "") -> Dictionary:
	if card_index < 0 or card_index >= _cards.size():
		return {"ok": false, "reason": &"card_not_found"}
	var target_card: Dictionary = _cards[card_index].duplicate(true)
	var slot_key: String = slot_override.strip_edges().to_lower()
	if slot_key.is_empty():
		slot_key = infer_equipment_slot(target_card)
	if not EQUIPMENT_SLOT_KEYS.has(slot_key):
		return {"ok": false, "reason": &"not_equippable", "card": target_card}

	_cards.remove_at(card_index)
	var prev_item: Dictionary = get_equipped_item(slot_key)
	if not prev_item.is_empty():
		_cards.append(_pack_gear(prev_item))
	if is_makeshift(str(target_card.get("id", ""))) and not target_card.has("durability"):
		target_card["durability"] = get_max_durability(str(target_card["id"]))
	_equipped_items[slot_key] = target_card
	_sync_source_stat_modifiers()

	equipment_changed.emit(get_equipped_items())
	_emit_inventory_changed()
	return {
		"ok": true,
		"reason": &"",
		"slot": slot_key,
		"equipped": target_card.duplicate(true),
		"returned": prev_item,
	}


## 닳지 않은 돌은 다시 평범한 재료가 되어 다른 돌과 겹친다.
static func _pack_gear(item: Dictionary) -> Dictionary:
	var card_id: String = str(item.get("id", ""))
	if is_makeshift(card_id) and int(item.get("durability", 0)) >= get_max_durability(card_id):
		item.erase("durability")
	return item


func unequip_slot(slot_key: String) -> Dictionary:
	var sk: String = slot_key.strip_edges().to_lower()
	if not EQUIPMENT_SLOT_KEYS.has(sk):
		return {"ok": false, "reason": &"invalid_slot"}
	var cur_item: Dictionary = get_equipped_item(sk)
	if cur_item.is_empty():
		return {"ok": false, "reason": &"slot_empty", "slot": sk}
	_equipped_items[sk] = {}
	_cards.append(_pack_gear(cur_item))
	_sync_source_stat_modifiers()
	equipment_changed.emit(get_equipped_items())
	_emit_inventory_changed()
	return {
		"ok": true,
		"reason": &"",
		"slot": sk,
		"unequipped": cur_item.duplicate(true),
	}


# ==============================================================================
# 시안 B 확장: 유물함(Reliquary), 시간대(Phase of Day), 최고 생존일, 파생 스탯
# ==============================================================================
func add_relic(relic: Dictionary) -> bool:
	var rid: String = str(relic.get("id", "")).strip_edges().to_lower()
	if rid.is_empty():
		return false
	for existing: Dictionary in _relics:
		if str(existing.get("id", "")).strip_edges().to_lower() == rid:
			return false
	var copy: Dictionary = relic.duplicate(true)
	copy["id"] = rid
	_relics.append(copy)
	_unseen_relic_ids.append(rid)
	_sync_source_stat_modifiers()
	var ap_bonus: int = int(copy.get("max_ap_bonus", 0))
	if ap_bonus > 0: # 최대 행동력은 저장되므로 얻을 때 한 번만 더한다
		max_ap += ap_bonus
		restore_ap(ap_bonus, true)
	stats_changed.emit(get_core_stat_details())
	relic_added.emit(copy.duplicate(true))
	return true


## 정해진 유물을 얻는다. 이미 가졌거나 모르는 이름이면 빈 값.
func grant_relic(relic_id: String) -> Dictionary:
	for relic: Dictionary in RELIC_POOL:
		if str(relic["id"]) == relic_id and add_relic(relic):
			return relic.duplicate(true)
	return {}


## 미보유 유물 풀에서 등급 가중치(RELIC_TIERS)를 적용해 중복 없이 최대 count장을 추출한다.
## min_tier가 비어 있으면 "common"을 기준으로 하며, "rare" 이상이 주어지면 해당 등급 이상만 추출한다.
## 미보유(또는 조건에 맞는) 유물이 count장 미만이면 남은 수만큼, 0장이면 빈 배열을 반환한다.
func roll_relic_draft(count: int = 3, min_tier: String = "", rng: RandomNumberGenerator = null) -> Array:
	if count <= 0:
		return []
	var unowned: Array[Dictionary] = RELIC_POOL.filter(func(relic: Dictionary) -> bool: return not has_relic(str(relic["id"])))
	if unowned.is_empty():
		return []
	var tier_key: StringName = &"common" if min_tier.strip_edges().is_empty() else StringName(min_tier.strip_edges().to_lower())
	var tiers: Array = RELIC_TIERS.keys()
	var min_idx: int = maxi(0, tiers.find(tier_key))
	var remaining: Array[Dictionary] = unowned.filter(func(relic: Dictionary) -> bool: return tiers.find(relic["tier"]) >= min_idx)
	if remaining.is_empty():
		return []
	var picked: Array = []
	var target_count: int = mini(count, remaining.size())
	while picked.size() < target_count and not remaining.is_empty():
		var total: int = 0
		for relic: Dictionary in remaining:
			total += int(RELIC_TIERS[relic["tier"]]["weight"])
		var roll: int = rng.randi_range(1, total) if rng != null else randi_range(1, total)
		var chosen_idx: int = remaining.size() - 1
		for i: int in range(remaining.size()):
			roll -= int(RELIC_TIERS[remaining[i]["tier"]]["weight"])
			if roll <= 0:
				chosen_idx = i
				break
		picked.append(remaining[chosen_idx].duplicate(true))
		remaining.remove_at(chosen_idx)
	return picked


## 확률 판정에 성공하면 미보유 유물 1개를 RELIC_POOL에서 뽑아 획득한다. 미획득 시 빈 Dictionary를 반환한다.
func try_grant_random_relic(chance: float, rng: RandomNumberGenerator, min_tier: StringName = &"common") -> Dictionary:
	if chance <= 0.0 or rng == null or rng.randf() >= chance:
		return {}
	var picked: Dictionary = pick_unowned_relic(rng, min_tier)
	return picked if add_relic(picked) else {}


## 유물의 등급. 예전 저장의 유물에는 등급이 없으므로 늘 목록에서 찾는다.
static func get_relic_tier(relic_id: String) -> StringName:
	for relic: Dictionary in RELIC_POOL:
		if str(relic["id"]) == relic_id:
			return relic["tier"]
	return &"common"


## 아직 없는 유물 하나를 등급 비중에 따라 고르기만 한다. min_tier 이상이 남지 않았으면 남은 것에서 고르고, 다 가졌으면 빈 값.
func pick_unowned_relic(rng: RandomNumberGenerator, min_tier: StringName = &"common") -> Dictionary:
	var unowned: Array[Dictionary] = RELIC_POOL.filter(func(relic: Dictionary) -> bool: return not has_relic(str(relic["id"])))
	var tiers: Array = RELIC_TIERS.keys()
	var candidates: Array[Dictionary] = unowned.filter(func(relic: Dictionary) -> bool: return tiers.find(relic["tier"]) >= tiers.find(min_tier))
	if candidates.is_empty():
		candidates = unowned
	if candidates.is_empty():
		return {}
	var total: int = 0
	for relic: Dictionary in candidates:
		total += int(RELIC_TIERS[relic["tier"]]["weight"])
	var roll: int = rng.randi_range(1, total)
	for relic: Dictionary in candidates:
		roll -= int(RELIC_TIERS[relic["tier"]]["weight"])
		if roll <= 0:
			return relic.duplicate(true)
	return {}


## 전투 승리 시 적 위협도에 따른 유물 드롭을 판정한다.
func try_grant_combat_relic(threat_level: StringName, rng: RandomNumberGenerator) -> Dictionary:
	return try_grant_random_relic(float(RELIC_DROP_CHANCE_BY_THREAT.get(threat_level, 0.0)), rng)


func get_relics() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _relics:
		out.append(r.duplicate(true))
	return out


func get_unseen_relic_ids() -> Array[String]:
	return _unseen_relic_ids.duplicate()


func mark_relics_seen() -> void:
	_unseen_relic_ids.clear()


func has_relic(relic_id: String) -> bool:
	var rid: String = relic_id.strip_edges().to_lower()
	for r: Dictionary in _relics:
		if str(r.get("id", "")).strip_edges().to_lower() == rid:
			return true
	return false


## 보유 유물의 key 효과 합계 (RELIC_POOL 참고). 구버전 세이브의 유물에 없는 키는 0이다.
func get_relic_effect(key: String) -> int:
	var total: int = 0
	for relic: Dictionary in _relics:
		total += int(relic.get(key, 0))
	return total


## 사람 people명을 쓰러뜨리고 이겼을 때 떨어지는 정신력. 유물이 줄인 뒤의 값이다.
func get_guilt(people: int) -> int:
	if people <= 0:
		return 0
	var raw: float = get_balance("guilt_sanity") * (1.0 + 0.5 * (mini(people, GUILT_MAX_PEOPLE) - 1))
	return roundi(raw * (100 - mini(100, get_relic_effect("guilt_cut_pct"))) / 100.0)


## 지금 든 무기와 체력에 따라 달라지는 유물 공격 보정. 전투 중에는 전투의 체력을 넘긴다.
func get_relic_attack_bonus(at_hp: int = hp) -> int:
	var weapon: Dictionary = get_combat_weapon()
	var bonus: int = get_relic_effect("unarmed_attack") if weapon.is_empty() else 0
	# 닳는 것이 대가이므로 맨손에는 붙지 않는다
	if not weapon.is_empty() and (not is_firearm(str(weapon.get("id", ""))) or is_empty_firearm(weapon)):
		bonus += get_relic_effect("melee_attack")
	return bonus + (get_relic_effect("low_hp_power") if is_bleeding(at_hp) else 0)


## 판정에 더하는 유물 보정. check_key는 그 판정만 올리는 유물 키다.
func get_relic_check_bonus(check_key: String = "") -> int:
	return (get_relic_effect("low_hp_power") if is_bleeding() else 0) + (get_relic_effect(check_key) if not check_key.is_empty() else 0)


## 짐이 가벼우면 하루 첫 이동의 행동력을 조금 돌려준다. 돌려준 양을 반환한다.
func refund_light_move() -> int:
	var refund: int = get_relic_effect("light_move")
	if refund <= 0 or light_move_day == day or get_slot_count() > LIGHT_MOVE_MAX_CARDS:
		return 0
	light_move_day = day
	restore_ap(refund, true)
	return refund


func get_relic_bonuses() -> Dictionary:
	var attack_bonus: int = get_relic_attack_bonus()
	var defense_bonus: int = 0
	var scavenge_pct: int = 0
	var flee_pct: int = 0
	for r: Dictionary in _relics:
		attack_bonus += int(r.get("attack_bonus", 0))
		defense_bonus += int(r.get("defense_bonus", 0))
		scavenge_pct += int(r.get("scavenge_bonus_pct", 0))
		flee_pct += int(r.get("flee_bonus_pct", 0))
	return {
		"attack_bonus": attack_bonus,
		"defense_bonus": defense_bonus,
		"scavenge_bonus_pct": scavenge_pct,
		"flee_bonus_pct": flee_pct,
		"count": _relics.size(),
	}


func get_day_time_phase() -> Dictionary:
	var ratio: float = float(current_ap) / float(maxi(1, max_ap))
	if ratio >= 0.99:
		return {"id": &"morning", "en": "MORNING", "ko": "아침"}
	if ratio >= 0.65:
		return {"id": &"noon", "en": "NOON", "ko": "낮"}
	if ratio >= 0.35:
		return {"id": &"afternoon", "en": "AFTERNOON", "ko": "오후"}
	return {"id": &"dusk", "en": "DUSK", "ko": "황혼"}


func get_best_survival_days(history_path: String = DEFAULT_HISTORY_PATH) -> int:
	var best: int = day
	var entries: Array[Dictionary] = load_run_history(history_path)
	for entry: Dictionary in entries:
		best = maxi(best, int(entry.get("day", 1)))
	return best


func get_derived_combat_stats() -> Dictionary:
	var str_v: int = get_effective_stat("strength")
	var agi_v: int = get_effective_stat("agility")
	var inv_v: int = get_effective_stat("investigation")
	var fin_v: int = get_effective_stat("finesse")
	var eq_b: Dictionary = get_equipment_bonuses()
	var rel_b: Dictionary = get_relic_bonuses()
	var atk_base: int = 1 + str_v + int(eq_b.get("weapon_bonus", 0)) + int(rel_b.get("attack_bonus", 0))
	var def_val: int = 1 + int(eq_b.get("defense_bonus", 0)) + int(rel_b.get("defense_bonus", 0)) + get_shelter_defense()
	var scavenge_luck: int = clampi((inv_v - 2) * 5 + (fin_v - 2) * 3 + int(rel_b.get("scavenge_bonus_pct", 0)) + _sum_effect_values(EFFECT_SCAVENGE_BONUS_PCT), -20, 60)
	# 장비 민첩은 유효 민첩(agi_v)에 이미 포함된다. flee_bonus_pct는 전투 도주 판정에 그대로 더해지는 몫이다.
	var flee_bonus_pct: int = clampi(int(rel_b.get("flee_bonus_pct", 0)) + int(eq_b["flee_bonus_pct"]), 0, 50)
	var speed_flee: int = clampi(50 + agi_v * 6 + flee_bonus_pct, 15, 95)
	return {
		"attack_min": maxi(1, atk_base + 1),
		"attack_max": maxi(2, atk_base + 6),
		"weapon_bonus": int(eq_b.get("weapon_bonus", 0)),
		"defense_cover": def_val,
		"scavenge_luck_pct": scavenge_luck,
		"speed_flee_pct": speed_flee,
		"flee_bonus_pct": flee_bonus_pct,
	}
