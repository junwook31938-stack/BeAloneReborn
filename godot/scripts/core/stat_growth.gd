class_name StatGrowth
extends RefCounted
## 행동에 따른 스탯 성장 규칙. 경험은 GameState.stat_exp에 쌓이고, 다 차면 그 회차의 기본 스탯이 1 오른다.

## 성장 1단계, 2단계, 3단계에 필요한 경험. 오를수록 더 많이 든다.
const EXP_STEPS: Array[int] = [15, 35, 60]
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


## level단계에서 다음 단계로 오르는 데 필요한 경험. 더 오를 단계가 없으면 0.
static func get_needed_exp(level: int) -> int:
	return EXP_STEPS[level] if level >= 0 and level < EXP_STEPS.size() else 0
