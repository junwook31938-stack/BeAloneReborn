class_name StatGrowth
extends RefCounted
## 행동에 따른 스탯 성장 규칙. 경험은 GameState.stat_exp에 쌓이고, 다 차면 그 회차의 기본 스탯이 1 오른다.

## 성장 1단계, 2단계, 3단계에 필요한 경험. 오를수록 더 많이 든다.
const EXP_STEPS: Array[int] = [30, 70, 140] # v2.50: 한 스탯만 노려야 +3. GameState.BALANCE_PARAMS의 growth_step*
## 스탯 하나가 하루에 얻는 경험의 한도. 한자리에서 같은 행동만 되풀이해 올리는 것을 막는다.
const DAILY_EXP_CAP: int = 6
## 전투 결과를 바로 바꾸는 스탯. 난이도별 성장 한도를 따로 둔다 (GameState.DIFFICULTY_PRESETS).
const COMBAT_STATS: Array[String] = ["strength", "agility"]

const EXP_MELEE_HIT: int = 1     # 근력: 근접 공격 명중
const EXP_DODGE: int = 2         # 민첩: 적의 공격을 피함
const EXP_FLEE: int = 3          # 민첩: 도주 성공
const EXP_FORAGE: int = 1        # 조사: 채집 (소득이 없어도)
const EXP_MEDICINE: int = 3      # 의술: 의약품 사용
const EXP_CRAFT: int = 2         # 손재주: 제작·설치·수리
const EXP_DISMANTLE: int = 1     # 손재주: 분해
const EXP_ROUGH_NIGHT: int = 2   # 의지: 위험한 잠자리나 낮은 정신력으로 넘긴 밤
const ROUGH_NIGHT_STRESS: int = 50
const EXP_CHECK_SUCCESS: int = 3 # 판정에 쓴 스탯
const EXP_CHECK_FAIL: int = 2

## 행동마다 어느 스탯의 경험이 얼마나 오르는지. 관리자 화면에서 "growth/<행동>/stat|exp"로 바꾼다.
## 이벤트의 선택지는 표의 grow_stat, grow_exp로 따로 준다.
const ACTIONS: Dictionary = {
	&"melee_hit": {"label": "근접 공격 명중", "stat": "strength", "exp": EXP_MELEE_HIT},
	&"dodge": {"label": "공격 회피", "stat": "agility", "exp": EXP_DODGE},
	&"flee": {"label": "도주 성공", "stat": "agility", "exp": EXP_FLEE},
	&"forage": {"label": "채집", "stat": "investigation", "exp": EXP_FORAGE},
	&"medicine": {"label": "의약품 사용", "stat": "medicine", "exp": EXP_MEDICINE},
	&"craft": {"label": "제작·수리", "stat": "finesse", "exp": EXP_CRAFT},
	&"dismantle": {"label": "분해", "stat": "finesse", "exp": EXP_DISMANTLE},
	&"rough_night": {"label": "위험한 밤", "stat": "willpower", "exp": EXP_ROUGH_NIGHT},
}
const STATS: Array[String] = ["strength", "agility", "investigation", "medicine", "finesse", "willpower"]


static func get_action(id: StringName) -> Dictionary:
	return Tuning.table("growth", ACTIONS)[id]


## level단계에서 다음 단계로 오르는 데 필요한 경험. 더 오를 단계가 없으면 0.
static func get_needed_exp(level: int, state: Node = null) -> int:
	if level < 0 or level >= EXP_STEPS.size():
		return 0
	return int(state.call("get_balance", "growth_step%d" % (level + 1))) if state != null else EXP_STEPS[level]
