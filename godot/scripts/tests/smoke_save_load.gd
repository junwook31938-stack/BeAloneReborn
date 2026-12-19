extends SceneTree

const TEST_SAVE_PATH: String = "user://smoke_save_mvp_test.json"
const MISSING_SAVE_PATH: String = "user://smoke_save_missing_999999.json"


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _initialize() -> void:
	var gs_script := load("res://scripts/core/game_state.gd")
	var forage_script := load("res://scripts/core/foraging_system.gd")
	var hud_script := load("res://scripts/ui/survival_hud.gd")
	if gs_script == null or forage_script == null or hud_script == null:
		push_error("필수 스크립트 로드 실패")
		quit(1)
		return

	_cleanup_file(TEST_SAVE_PATH)
	_cleanup_file(MISSING_SAVE_PATH)

	# 1) 파일 부재 방어
	var gs = gs_script.new()
	gs.reset_state(false)
	gs.set_hp(88)
	var missing_res: Dictionary = gs.load_from_file(MISSING_SAVE_PATH, false)
	assert(not bool(missing_res.get("ok", false)), "없는 파일 로드는 실패해야 함")
	assert(missing_res.get("reason", &"") == &"file_not_found", "사유는 file_not_found여야 함")
	assert(gs.hp == 88, "로드 실패 시 기존 상태는 유지되어야 함")
	print("[PASS] 1. 파일 부재 방어 확인")

	# 2) 파싱 실패 및 손상 데이터 방어
	var broken_file := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	broken_file.store_string("{ broken json !!!")
	broken_file.close()
	var parse_fail: Dictionary = gs.load_from_file(TEST_SAVE_PATH, false)
	assert(not bool(parse_fail.get("ok", false)) and parse_fail.get("reason", &"") == &"parse_failed", "깨진 JSON은 parse_failed여야 함")
	assert(gs.hp == 88, "파싱 실패 시 기존 상태는 유지되어야 함")

	var empty_obj_file := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	empty_obj_file.store_string("{}")
	empty_obj_file.close()
	var invalid_data: Dictionary = gs.load_from_file(TEST_SAVE_PATH, false)
	assert(not bool(invalid_data.get("ok", false)) and invalid_data.get("reason", &"") == &"invalid_save_data", "필수 필드 누락 JSON은 invalid_save_data여야 함")
	assert(gs.hp == 88, "유효하지 않은 데이터 로드 시 기존 상태는 유지되어야 함")
	print("[PASS] 2. JSON 파싱 실패/손상 데이터 방어 확인")

	# 3) 정상 저장 -> 로드 왕복 검증 (Day, AP, Vitals, Cards, Extra noise)
	gs.reset_state(false)
	gs.advance_day(false)
	gs.advance_day(false) # Day 3
	assert(gs.consume_ap(3), "AP 3 소모 성공해야 함") # AP 1/4
	gs.apply_vital_deltas(-38, 35, -30, -45) # HP 62, Stress 35, Hunger 70, Thirst 55
	gs.add_card({"id": "knife", "durability": 8, "tags": ["무기"]}, true)
	gs.add_card({"id": "canned_food", "tags": ["식량", "일회용"]}, true)
	gs.add_card({"id": "branch", "tags": ["재료"]}, true)

	var save_res: Dictionary = gs.save_to_file(TEST_SAVE_PATH, {"accumulated_noise": 3})
	assert(bool(save_res.get("ok", false)), "저장 실패: " + str(save_res))

	var gs_loaded = gs_script.new()
	gs_loaded.reset_state(false)
	var signal_counts := [0, 0, 0, 0] # ap, inv, vitals, day
	gs_loaded.ap_changed.connect(func(_c, _m): signal_counts[0] += 1)
	gs_loaded.inventory_changed.connect(func(_c, _m, _o): signal_counts[1] += 1)
	gs_loaded.vitals_changed.connect(func(_v): signal_counts[2] += 1)
	gs_loaded.day_advanced.connect(func(_d): signal_counts[3] += 1)

	var load_res: Dictionary = gs_loaded.load_from_file(TEST_SAVE_PATH, true)
	assert(bool(load_res.get("ok", false)), "로드 실패: " + str(load_res))
	assert(gs_loaded.day == 3, "Day 3 복원되어야 함")
	assert(gs_loaded.current_ap == 1 and gs_loaded.max_ap == 4, "AP 1/4 복원되어야 함")
	assert(gs_loaded.hp == 62 and gs_loaded.stress == 35 and gs_loaded.hunger == 70 and gs_loaded.thirst == 55, "생존 수치 복원 불일치")
	assert(gs_loaded.is_alive(), "HP 62는 생존 상태여야 함")
	assert(gs_loaded.get_card_count() == 3, "카드 3장 복원되어야 함")
	var loaded_cards: Array = gs_loaded.get_cards()
	assert(str((loaded_cards[0] as Dictionary).get("id", "")) == "knife", "첫 카드 id 복원 불일치")
	assert(int((loaded_cards[0] as Dictionary).get("durability", -1)) == 8, "내구도 복원 불일치")
	assert(int((load_res.get("extra", {}) as Dictionary).get("accumulated_noise", -1)) == 3, "extra 소음 복원 불일치")
	assert(signal_counts[0] == 1 and signal_counts[1] == 1 and signal_counts[2] == 1 and signal_counts[3] == 1, "로드 시 4개 시그널이 발행되어야 함")
	print("[PASS] 3. 저장/로드 왕복 및 시그널 발행 확인")

	# 4) 사망(is_alive == false) 저장/복원 + HUD/ForagingSystem 소음 동기화 확인
	var forage_sys = forage_script.new(null, gs_loaded, 42)
	forage_sys.add_noise(3)
	gs_loaded.set_hp(0)
	assert(not gs_loaded.is_alive(), "HP 0은 사망 상태여야 함")

	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(gs_loaded)
	hud.set_foraging_system(forage_sys)

	var hud_save: Dictionary = hud.trigger_save(TEST_SAVE_PATH)
	assert(bool(hud_save.get("ok", false)), "HUD 저장 실패")

	# 상태와 소음을 일부러 변경한 뒤 HUD 로드로 복원 검증
	gs_loaded.reset_state(false)
	forage_sys.reset_noise()
	assert(gs_loaded.is_alive() and forage_sys.accumulated_noise == 0, "초기화 상태 확인")

	var hud_load: Dictionary = hud.trigger_load(TEST_SAVE_PATH)
	assert(bool(hud_load.get("ok", false)), "HUD 로드 실패")
	assert(not gs_loaded.is_alive() and gs_loaded.hp == 0, "사망 플래그(is_alive == false) 복원되어야 함")
	assert(forage_sys.accumulated_noise == 3, "ForagingSystem 누적 소음(3)이 동기화되어야 함")
	print("[PASS] 4. 사망 상태 복원 및 HUD·ForagingSystem 소음 동기화 확인")

	_cleanup_file(TEST_SAVE_PATH)
	hud.free()
	gs_loaded.free()
	gs.free()
	quit(0)
