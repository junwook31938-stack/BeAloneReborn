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
signal inventory_changed(card_count: int, max_cards: int, is_over_limit: bool)
signal vitals_changed(vitals: Dictionary)
signal day_advanced(new_day: int)
signal victory_achieved(day: int, target_days: int)

# ==============================================================================
# 상수
# ==============================================================================
const DEFAULT_START_DAY: int = 1
const DEFAULT_TARGET_SURVIVAL_DAYS: int = 5  # MVP 플레이테스트 기준 5일 단기 생존 런
const DEFAULT_MAX_AP: int = 4                # GDD [T-01] 확정: 일일 행동력 4
const MAX_CARDS: int = 40                    # GDD [T-02] 확정: 이동 시 40장 이하 필수
const SAVE_SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save_mvp.json"

# NOTE(placeholder): 아래 생존 수치 최대치·초기치는 MVP 플레이테스트 기준 기본값이며
# 세부 밸런스 확정 후 데이터 테이블/리소스로 분리한다.
const MIN_VITAL: int = 0
const DEFAULT_MAX_HP: int = 100
const DEFAULT_START_HP: int = 100
const DEFAULT_MAX_STRESS: int = 100    # 0 = 안정, 100 = 한계 (단계형 임계치 추후 확정)
const DEFAULT_START_STRESS: int = 10   # 초반 긴장감 반영 (주의 임계 50 미만)
const DEFAULT_MAX_HUNGER: int = 100    # 100 = 포만, 0 = 굶주림
const DEFAULT_START_HUNGER: int = 85   # 식량 사용 여지 확보
const DEFAULT_MAX_THIRST: int = 100    # 100 = 수분 충분, 0 = 탈수
const DEFAULT_START_THIRST: int = 85   # 수분 보충 여지 확보

# ==============================================================================
# 상태 필드
# ==============================================================================
var day: int = DEFAULT_START_DAY
var target_survival_days: int = DEFAULT_TARGET_SURVIVAL_DAYS
var max_ap: int = DEFAULT_MAX_AP
var current_ap: int = DEFAULT_MAX_AP
var max_hp: int = DEFAULT_MAX_HP
var hp: int = DEFAULT_START_HP
var max_stress: int = DEFAULT_MAX_STRESS
var stress: int = DEFAULT_START_STRESS
var max_hunger: int = DEFAULT_MAX_HUNGER
var hunger: int = DEFAULT_START_HUNGER
var max_thirst: int = DEFAULT_MAX_THIRST
var thirst: int = DEFAULT_START_THIRST

# items.json 단일 스키마 기반 카드 인스턴스 목록 (예: {"id": "knife", "durability": 10})
var _cards: Array[Dictionary] = []

# TODO(향후 확장 placeholder - 별도 모듈/확정 후 연결):
# - 체온(temperature) 및 상태이상(출혈/식중독/감염/부상/저체온): GDD [C-01], [C-04]
# - 캐릭터 주요 8개 스탯(힘/민첩/의술 등): GDD [C-06]
# - 현재 헥스 좌표, 시야/Fog, 소음 누적 및 추적자 상태: GDD [M-03], [T-03]
# - 미니 턴제 주사위 전투 세션 및 명중·피해·회피 공식: GDD [B-01]~[B-04]

# ==============================================================================
# 초기화
# ==============================================================================
func reset_state(emit_signals: bool = true) -> void:
	day = DEFAULT_START_DAY
	target_survival_days = DEFAULT_TARGET_SURVIVAL_DAYS
	max_ap = DEFAULT_MAX_AP
	current_ap = max_ap
	max_hp = DEFAULT_MAX_HP
	hp = DEFAULT_START_HP
	max_stress = DEFAULT_MAX_STRESS
	stress = DEFAULT_START_STRESS
	max_hunger = DEFAULT_MAX_HUNGER
	hunger = DEFAULT_START_HUNGER
	max_thirst = DEFAULT_MAX_THIRST
	thirst = DEFAULT_START_THIRST
	_cards.clear()
	if emit_signals:
		ap_changed.emit(current_ap, max_ap)
		_emit_inventory_changed()
		_emit_vitals_changed()
		day_advanced.emit(day)

# ==============================================================================
# 행동력(AP) 및 일차 전환
# ==============================================================================
func can_consume_ap(cost: int) -> bool:
	if cost < 0:
		return false
	return current_ap >= cost

func consume_ap(cost: int) -> bool:
	if cost < 0:
		push_warning("GameState.consume_ap: 음수 비용(%d)은 허용되지 않습니다." % cost)
		return false
	if cost == 0:
		return true
	if current_ap < cost:
		return false
	current_ap -= cost
	ap_changed.emit(current_ap, max_ap)
	return true

func restore_ap(amount: int) -> void:
	if amount < 0:
		push_warning("GameState.restore_ap: 음수 회복량(%d)은 허용되지 않습니다." % amount)
		return
	if amount == 0:
		return
	var next_ap: int = clampi(current_ap + amount, 0, max_ap)
	if next_ap != current_ap:
		current_ap = next_ap
		ap_changed.emit(current_ap, max_ap)

func refill_ap(force_emit: bool = false) -> void:
	if force_emit or current_ap != max_ap:
		current_ap = max_ap
		ap_changed.emit(current_ap, max_ap)

func advance_day(emit_ap_on_day_start: bool = true) -> int:
	day += 1
	# TODO(밸런스 미확정 placeholder):
	# - 일차 전환 시 허기/갈증 자연 감소량 및 수면 부족 패널티 (GDD [C-03])
	# - 야외 캠핑 기습/AP 회복 감소 규칙 (GDD [T-04])
	# - 소음 누적에 따른 추적자 전진 판정 (GDD [T-03])
	refill_ap(emit_ap_on_day_start)
	day_advanced.emit(day)
	if is_victory():
		victory_achieved.emit(day, target_survival_days)
	return day

# ==============================================================================
# 인벤토리 카드 관리 (MAX_CARDS = 40)
# ==============================================================================
func get_card_count() -> int:
	return _cards.size()

func get_card_limit() -> int:
	# TODO(GDD [C-05] 검토): 배낭 확장 패시브 유물 확정 시 확장 용량 합산
	return MAX_CARDS

func get_remaining_card_capacity() -> int:
	return maxi(0, get_card_limit() - _cards.size())

func has_card_capacity(count: int = 1) -> bool:
	if count < 0:
		return false
	return _cards.size() + count <= get_card_limit()

func is_over_card_limit() -> bool:
	return _cards.size() > get_card_limit()

func can_move_with_inventory() -> bool:
	# GDD [T-02] 확정: 정지 시 40장 초과 가능, 이동 시 40장 이하 필수
	return not is_over_card_limit()

func get_cards() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for card: Dictionary in _cards:
		snapshot.append(card.duplicate(true))
	return snapshot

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
	if not allow_overflow and not has_card_capacity(1):
		return false
	var normalized: Dictionary = card.duplicate(true)
	normalized["id"] = card_id
	_cards.append(normalized)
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
	inventory_changed.emit(_cards.size(), get_card_limit(), is_over_card_limit())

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
	}

func is_alive() -> bool:
	return hp > MIN_VITAL

func is_victory() -> bool:
	return target_survival_days > 0 and is_alive() and day >= target_survival_days

func has_won() -> bool:
	return is_victory()

func get_end_reason() -> String:
	if is_victory():
		return "%d일 생존 달성" % target_survival_days
	if not is_alive():
		var causes: PackedStringArray = PackedStringArray(["HP 소진"])
		if hunger <= MIN_VITAL:
			causes.append("굶주림")
		if thirst <= MIN_VITAL:
			causes.append("탈수")
		if stress >= max_stress:
			causes.append("스트레스 한계")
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
		"card_count": get_card_count(),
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
	vitals_changed.emit(get_vitals())


# ==============================================================================
# 최소 저장/로드 직렬화 (user://save_mvp.json)
# ==============================================================================
func to_save_dict(extra: Dictionary = {}) -> Dictionary:
	var payload: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"day": day,
		"target_survival_days": target_survival_days,
		"max_ap": max_ap,
		"current_ap": current_ap,
		"vitals": get_vitals(),
		"is_alive": is_alive(),
		"is_victory": is_victory(),
		"cards": get_cards(),
	}
	if not extra.is_empty():
		payload["extra"] = extra.duplicate(true)
	return payload


func from_save_dict(data: Dictionary, emit_signals: bool = true) -> bool:
	if data.is_empty():
		push_warning("GameState.from_save_dict: 빈 저장 데이터입니다.")
		return false
	if not data.has("day") and not data.has("vitals"):
		push_warning("GameState.from_save_dict: 필수 필드(day/vitals)가 누락되었습니다.")
		return false

	var next_day: int = maxi(DEFAULT_START_DAY, int(data.get("day", DEFAULT_START_DAY)))
	var next_target_days: int = maxi(1, int(data.get("target_survival_days", DEFAULT_TARGET_SURVIVAL_DAYS)))
	var next_max_ap: int = maxi(1, int(data.get("max_ap", DEFAULT_MAX_AP)))
	var next_current_ap: int = clampi(int(data.get("current_ap", next_max_ap)), 0, next_max_ap)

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
			if normalized.has("durability"):
				normalized["durability"] = int(normalized["durability"])
			next_cards.append(normalized)

	day = next_day
	target_survival_days = next_target_days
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
	_cards = next_cards

	if emit_signals:
		ap_changed.emit(current_ap, max_ap)
		_emit_inventory_changed()
		_emit_vitals_changed()
		day_advanced.emit(day)
		if is_victory():
			victory_achieved.emit(day, target_survival_days)
	return true


func save_to_file(path: String = DEFAULT_SAVE_PATH, extra: Dictionary = {}) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH

	var payload: Dictionary = to_save_dict(extra)
	var file: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		push_warning("GameState.save_to_file: 저장 파일을 열 수 없습니다 (%s)." % target_path)
		return {"ok": false, "reason": &"file_open_failed", "path": target_path}

	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return {"ok": true, "reason": &"", "path": target_path, "data": payload}


func load_from_file(path: String = DEFAULT_SAVE_PATH, emit_signals: bool = true) -> Dictionary:
	var target_path: String = path.strip_edges()
	if target_path.is_empty():
		target_path = DEFAULT_SAVE_PATH

	if not FileAccess.file_exists(target_path):
		return {"ok": false, "reason": &"file_not_found", "path": target_path, "extra": {}}

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		push_warning("GameState.load_from_file: 저장 파일을 열 수 없습니다 (%s)." % target_path)
		return {"ok": false, "reason": &"file_open_failed", "path": target_path, "extra": {}}

	var raw_text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw_text)
	if parse_err != OK or not (json.data is Dictionary):
		push_warning("GameState.load_from_file: JSON 파싱 실패 (%s)." % target_path)
		return {"ok": false, "reason": &"parse_failed", "path": target_path, "extra": {}}

	var parsed: Dictionary = json.data as Dictionary
	if not from_save_dict(parsed, emit_signals):
		return {"ok": false, "reason": &"invalid_save_data", "path": target_path, "extra": {}}

	var extra_data: Dictionary = {}
	if parsed.has("extra") and parsed["extra"] is Dictionary:
		extra_data = (parsed["extra"] as Dictionary).duplicate(true)

	return {"ok": true, "reason": &"", "path": target_path, "extra": extra_data}
