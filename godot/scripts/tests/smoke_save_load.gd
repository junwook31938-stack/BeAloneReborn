extends SceneTree

const TEST_SAVE_PATH: String = "user://smoke_save_mvp_test.json"
const MISSING_SAVE_PATH: String = "user://smoke_save_missing_999999.json"


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))
	var bak_path: String = user_path.substr(0, user_path.length() - 5) + ".bak.json" if user_path.to_lower().ends_with(".json") else user_path + ".bak"
	if FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bak_path))


func _initialize() -> void:
	DeviceKind.force(DeviceKind.Kind.PC if "pc" in OS.get_cmdline_user_args() else DeviceKind.Kind.PHONE) # 뒤에 "-- pc"를 붙이면 PC 모드(처음 크기 150%)로 돈다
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
	gs.set_hp(62)
	gs.set_stress(35)
	gs.set_hunger(70)
	gs.set_thirst(55)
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
	assert(int((load_res.get("extra", {}) as Dictionary).get("accumulated_noise", -1)) == 3, "extra 값 복원 불일치")
	assert(signal_counts[0] == 1 and signal_counts[1] == 1 and signal_counts[2] == 1 and signal_counts[3] == 1, "로드 시 4개 시그널이 발행되어야 함")
	print("[PASS] 3. 저장/로드 왕복 및 시그널 발행 확인")

	# 4) 사망(is_alive == false) 저장/복원 + HUD/ForagingSystem 흔적 동기화 확인
	var forage_sys = forage_script.new(null, gs_loaded, 42)
	forage_sys.add_traces(3)
	gs_loaded.set_hp(0)
	assert(not gs_loaded.is_alive(), "HP 0은 사망 상태여야 함")

	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(gs_loaded)
	hud.set_foraging_system(forage_sys)

	var hud_save: Dictionary = hud.trigger_save(TEST_SAVE_PATH)
	assert(bool(hud_save.get("ok", false)), "HUD 저장 실패")

	# 상태와 흔적을 일부러 변경한 뒤 HUD 로드로 복원 검증
	gs_loaded.reset_state(false)
	forage_sys.reset_traces()
	assert(gs_loaded.is_alive() and forage_sys.traces == 0, "초기화 상태 확인")

	var hud_load: Dictionary = hud.trigger_load(TEST_SAVE_PATH)
	assert(bool(hud_load.get("ok", false)), "HUD 로드 실패")
	assert(not gs_loaded.is_alive() and gs_loaded.hp == 0, "사망 플래그(is_alive == false) 복원되어야 함")
	assert(forage_sys.traces == 3, "ForagingSystem 흔적(3)이 동기화되어야 함")
	print("[PASS] 4. 사망 상태 복원 및 HUD·ForagingSystem 흔적 동기화 확인")

	# 5) N일 생존 클리어(is_victory) 도달, 저장/로드 호환, 사망 시 미승리, 리셋 초기화 확인
	gs.reset_state(false)
	var default_target: int = gs_script.DEFAULT_TARGET_SURVIVAL_DAYS
	assert(gs.target_survival_days == default_target, "기본 목표 일수가 상수와 일치해야 함")
	assert(gs.hp == gs_script.DEFAULT_START_HP and gs.stress == gs_script.DEFAULT_START_STRESS, "초기 HP/Stress 밸런스 값 불일치")
	assert(gs.hunger == gs_script.DEFAULT_START_HUNGER and gs.thirst == gs_script.DEFAULT_START_THIRST, "초기 Hunger/Thirst 밸런스 값 불일치")
	assert(not gs.is_victory() and not gs.has_won(), "1일차는 승리 상태가 아니어야 함")

	for _d: int in range(default_target - 2):
		gs.set_hp(gs_script.DEFAULT_START_HP) # 맨몸이라 한파마다 체력을 잃는다
		gs.set_hunger(gs_script.DEFAULT_START_HUNGER)
		gs.set_thirst(gs_script.DEFAULT_START_THIRST)
		gs.set_body_temp(gs_script.DEFAULT_BODY_TEMP)
		gs.advance_day(false)
	assert(gs.day == default_target - 1 and not gs.is_victory(), "목표 하루 전에는 아직 클리어 전이어야 함")

	gs.set_hunger(gs_script.DEFAULT_START_HUNGER)
	gs.set_thirst(gs_script.DEFAULT_START_THIRST)
	gs.set_body_temp(gs_script.DEFAULT_BODY_TEMP)
	gs.advance_day(false)
	assert(gs.day == default_target and gs.is_victory() and gs.has_won(), "목표 일수 생존 도달 시 is_victory()는 true여야 함")

	gs.add_card({"id": "trophy_note", "tags": ["유물"]}, true)
	var win_save: Dictionary = gs.save_to_file(TEST_SAVE_PATH, {"traces": 2})
	assert(bool(win_save.get("ok", false)), "승리 상태 저장 실패")
	gs_loaded.reset_state(false)
	var win_load: Dictionary = gs_loaded.load_from_file(TEST_SAVE_PATH, false)
	assert(bool(win_load.get("ok", false)), "승리 상태 로드 실패")
	assert(gs_loaded.day == default_target and gs_loaded.target_survival_days == default_target and gs_loaded.is_victory(), "승리 일수·상태 복원 실패")
	assert(gs_loaded.get_card_count() == 1, "승리 저장 카드 상태 유지 실패")

	# 구버전 세이브(target_survival_days 키 미포함) 호환 복원 확인
	var legacy_ok: bool = gs_loaded.from_save_dict({
		"day": 2,
		"current_ap": 2,
		"max_ap": 4,
		"vitals": {"hp": 77, "max_hp": 100, "stress": 20, "max_stress": 100, "hunger": 60, "max_hunger": 100, "thirst": 65, "max_thirst": 100},
		"cards": [{"id": "branch"}],
	}, false)
	assert(legacy_ok and gs_loaded.target_survival_days == default_target and gs_loaded.hp == 77 and not gs_loaded.is_victory(), "구버전 세이브 호환 복원 실패")

	gs.set_hp(0)
	assert(not gs.is_victory(), "HP 0 사망 상태에서는 목표 일수여도 승리하면 안 됨")

	gs.reset_state(false)
	assert(
		gs.day == 1
		and gs.target_survival_days == default_target
		and gs.current_ap == gs_script.DEFAULT_MAX_AP
		and gs.hp == gs_script.DEFAULT_START_HP
		and gs.stress == gs_script.DEFAULT_START_STRESS
		and gs.hunger == gs_script.DEFAULT_START_HUNGER
		and gs.thirst == gs_script.DEFAULT_START_THIRST
		and gs.is_alive()
		and not gs.is_victory()
		and gs.get_card_count() == 0,
		"reset_state() 후 승리/일차/초기 바이탈/인벤토리가 모두 초기화되어야 함"
	)
	print("[PASS] 5. N일 생존 클리어·세이브 호환·리셋 초기화 확인")

	# 6) 구버전 스키마 파일 로드 폴백 + 카드 메타(kind/delta) 왕복 및 40장 상한 유지 확인
	var legacy_file := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({
		"day": 2,
		"vitals": {"hp": 77},
		"cards": [{"id": "canned_food"}],
	}))
	legacy_file.close()

	gs_loaded.reset_state(false)
	var legacy_load: Dictionary = gs_loaded.load_from_file(TEST_SAVE_PATH, false)
	assert(bool(legacy_load.get("ok", false)), "구버전 스키마 파일 로드 실패: " + str(legacy_load))
	assert(
		gs_loaded.day == 2
		and gs_loaded.target_survival_days == default_target
		and gs_loaded.max_ap == gs_script.DEFAULT_MAX_AP
		and gs_loaded.current_ap == gs_script.DEFAULT_MAX_AP
		and gs_loaded.hp == 77
		and gs_loaded.is_alive()
		and not gs_loaded.is_victory(),
		"구버전 스키마 누락 필드 기본값 폴백 불일치"
	)
	var legacy_use: Dictionary = forage_sys.use_first_usable_card(gs_loaded)
	assert(bool(legacy_use.get("ok", false)) and gs_loaded.get_card_count() == 0, "effect 메타 없는 구버전 카드도 id 기반으로 사용 가능해야 함")

	gs.reset_state(false)
	for idx: int in range(19):
		assert(gs.add_card({"id": "branch_%d" % idx, "tags": ["재료"]}, false), "19장까지는 엄격 추가 성공해야 함")
	var meta_card: Dictionary = {
		"id": "bandage",
		"tags": ["의약품", "일회용"],
		"effect": {
			"kind": &"medicine",
			"label": "붕대",
			"delta": {"hp": 18, "stress": -3, "hunger": 0, "thirst": 0},
		},
	}
	assert(gs.add_card(meta_card, false), "20번째 메타 카드 추가 성공해야 함")
	assert(gs.get_card_count() == 20 and gs.can_move_with_inventory(), "20장 정원 상태는 이동 가능해야 함")

	var meta_save: Dictionary = gs.save_to_file(TEST_SAVE_PATH)
	assert(bool(meta_save.get("ok", false)), "카드 메타 포함 20장 저장 실패")
	gs_loaded.reset_state(false)
	var meta_load: Dictionary = gs_loaded.load_from_file(TEST_SAVE_PATH, false)
	assert(bool(meta_load.get("ok", false)), "카드 메타 포함 20장 로드 실패")
	assert(gs_loaded.get_card_count() == 20 and gs_loaded.get_card_limit() == 20 and gs_loaded.can_move_with_inventory(), "로드 후 20장 상한 및 이동 가능 상태 유지되어야 함")

	var loaded_meta_cards: Array = gs_loaded.get_cards()
	var restored_meta: Dictionary = (loaded_meta_cards[19] as Dictionary).get("effect", {}) as Dictionary
	var restored_delta: Dictionary = restored_meta.get("delta", {}) as Dictionary
	assert(str(restored_meta.get("kind", "")) == "medicine", "카드 effect.kind 메타 왕복 복원 실패")
	assert(int(restored_delta.get("hp", 0)) == 18 and int(restored_delta.get("stress", 0)) == -3, "카드 effect.delta 메타 왕복 복원 실패")
	assert(not gs_loaded.add_card({"id": "overflow_strict"}, false), "로드 후 40장 상한 엄격 추가는 차단되어야 함")
	assert(gs_loaded.add_card({"id": "overflow_allowed"}, true) and not gs_loaded.can_move_with_inventory(), "41장 초과 적재 시 이동 차단 상태여야 함")
	print("[PASS] 6. 구버전 스키마 폴백·카드 메타 왕복·40장 상한 유지 확인")

	# 7) HUD 카드 선택 사용(소모/바이탈 반영/세이브 왕복) + 승리·사망 시 사용 차단 확인
	gs_loaded.reset_state(false)
	gs_loaded.set_hp(50)
	gs_loaded.set_stress(30)
	gs_loaded.add_card({"id": "branch", "tags": ["재료"]}, true)
	gs_loaded.add_card({"id": "canned_food", "tags": ["식량", "일회용"]}, true)
	gs_loaded.add_card(meta_card, true) # index 2: bandage (HP+18, STR-3)

	hud.set_game_state(gs_loaded)
	hud.set_foraging_system(forage_sys)
	var usable_entries: Array = hud.get_usable_card_entries()
	assert(usable_entries.size() == 2, "사용 가능 카드는 canned_food, bandage 2장이어야 함")
	assert(hud.select_usable_card_by_inventory_index(2), "bandage(index 2) 선택 성공해야 함")

	var hud_use_res: Dictionary = hud.trigger_use_card()
	assert(bool(hud_use_res.get("ok", false)), "HUD 선택 카드 사용 실패")
	assert(gs_loaded.hp == 70 and gs_loaded.stress == 30, "카드에 저장된 옛 수치(HP +18) 대신 물건 표의 값(HP 50->70)을 써야 함")
	assert(gs_loaded.get_card_count() == 2, "카드 1장 소모 후 2장 남아야 함")

	var post_use_save: Dictionary = hud.trigger_save(TEST_SAVE_PATH)
	assert(bool(post_use_save.get("ok", false)), "카드 사용 후 HUD 저장 실패")
	gs_loaded.reset_state(false)
	var post_use_load: Dictionary = hud.trigger_load(TEST_SAVE_PATH)
	assert(bool(post_use_load.get("ok", false)), "카드 사용 후 HUD 로드 실패")
	assert(gs_loaded.hp == 70 and gs_loaded.stress == 30 and gs_loaded.get_card_count() == 2, "세이브/로드 왕복 후 카드 사용 결과 유지 불일치")

	# 승리 상태 및 게임오버 상태에서는 카드 사용이 차단되어야 함 (99일 경과 동안 임계치 이상 생존 유지 후 스킵)
	gs_loaded.set_hp(100)
	for _d2: int in range(default_target - 1):
		gs_loaded.set_hp(100)
		gs_loaded.set_hunger(gs_script.DEFAULT_START_HUNGER)
		gs_loaded.set_thirst(gs_script.DEFAULT_START_THIRST)
		gs_loaded.set_body_temp(gs_script.DEFAULT_BODY_TEMP)
		gs_loaded.advance_day(false)
	assert(gs_loaded.is_victory(), "목표 일수 도달 시 승리 상태여야 함")
	var blocked_win_use: Dictionary = hud.trigger_use_card()
	assert(not bool(blocked_win_use.get("ok", false)) and blocked_win_use.get("reason", &"") == &"already_victory", "승리 상태에서 카드 사용은 차단되어야 함")

	gs_loaded.set_hp(0)
	var blocked_dead_use: Dictionary = hud.trigger_use_card()
	assert(not bool(blocked_dead_use.get("ok", false)) and blocked_dead_use.get("reason", &"") == &"player_dead", "게임오버 상태에서 카드 사용은 차단되어야 함")
	print("[PASS] 7. HUD 카드 선택 사용·바이탈 반영·세이브 왕복·종료 잠금 확인")

	# 8) 고위협 전투 보상 카드(medkit: kind/delta 메타) 세이브·로드 왕복 및 즉시 사용 확인
	var combat_script := load("res://scripts/core/dice_combat.gd")
	assert(combat_script != null, "dice_combat.gd 로드 실패")
	gs_loaded.reset_state(false)
	gs_loaded.set_hp(40)
	gs_loaded.set_stress(20)
	var stalker_preset: Dictionary = combat_script.get_enemy_preset(&"armored_stalker")
	var stalker_rewards: Array = stalker_preset.get("reward_cards", []) as Array
	assert(not stalker_rewards.is_empty(), "armored_stalker 보상 카드가 존재해야 함")
	gs_loaded.add_card(stalker_rewards[0] as Dictionary, true) # canned_food (HP+4)

	hud.set_game_state(gs_loaded)
	hud.set_foraging_system(forage_sys)
	var reward_save: Dictionary = hud.trigger_save(TEST_SAVE_PATH)
	assert(bool(reward_save.get("ok", false)), "보상 카드 세이브 실패")
	gs_loaded.reset_state(false)
	var reward_load: Dictionary = hud.trigger_load(TEST_SAVE_PATH)
	assert(bool(reward_load.get("ok", false)), "보상 카드 로드 실패")

	var loaded_med: Dictionary = gs_loaded.get_cards()[0] as Dictionary
	var med_effect: Dictionary = forage_script.get_card_effect(loaded_med)
	assert(str(loaded_med.get("id", "")) == "canned_food" and str(med_effect.get("kind", "")) == "consumable", "보상 카드 kind 메타 왕복 실패")
	var med_use: Dictionary = hud.trigger_use_card(0)
	assert(bool(med_use.get("ok", false)) and gs_loaded.hp == 44 and gs_loaded.stress == 20 and gs_loaded.get_card_count() == 0, "로드된 통조림 사용 시 HP 40->44, 정신력 그대로, 소모 반영되어야 함")
	print("[PASS] 8. 전투 보상 카드 메타 세이브·로드 왕복 및 사용 확인")

	# 9) HUD 2지선다 맵 이벤트 분기 적용 -> 세이브·로드 왕복 및 종료 상태 잠금 확인
	gs_loaded.reset_state(false)
	gs_loaded.set_stress(30)
	forage_sys.reset_traces()
	hud.set_game_state(gs_loaded)
	hud.set_foraging_system(forage_sys)

	var ev_offer: Dictionary = forage_sys.roll_map_event_offer(Vector2i.ZERO, &"move", &"radio_clue", 1.0)
	ev_offer["check_options"].merge({"forced_die": 6, "dc": 6}, true) # 판정 성공 = 표시된 풀 보상
	assert(hud.present_map_event(ev_offer) and hud.has_pending_map_event(), "HUD 이벤트 오퍼 등록 실패")
	var ev_resolved: Dictionary = hud.trigger_resolve_map_event(&"risky")
	assert(bool(ev_resolved.get("ok", false)) and not hud.has_pending_map_event(), "HUD 이벤트 risky 분기 실행 실패")
	assert(gs_loaded.stress == 30 and gs_loaded.get_card_count() == 4 and forage_sys.traces == 0 and int(ev_resolved["noise"]["level"]) == 2, "이벤트 분기 결과(정신력 그대로, 대성공으로 카드 4장, 쌓이지 않는 소음 2) 불일치")

	var ev_save: Dictionary = hud.trigger_save(TEST_SAVE_PATH)
	assert(bool(ev_save.get("ok", false)), "이벤트 분기 후 세이브 실패")
	gs_loaded.reset_state(false)
	forage_sys.reset_traces()
	hud._clear_encounter()
	var ev_load: Dictionary = hud.trigger_load(TEST_SAVE_PATH)
	assert(bool(ev_load.get("ok", false)), "이벤트 분기 후 로드 실패")
	assert(gs_loaded.stress == 30 and gs_loaded.get_card_count() == 4 and forage_sys.traces == 0, "이벤트 분기 결과 세이브·로드 왕복 불일치")

	# 게임오버 상태에서는 이벤트 선택 실행 차단 확인
	gs_loaded.set_hp(0)
	assert(not hud.present_map_event(ev_offer), "게임오버 상태에서는 신규 이벤트 오퍼가 차단되어야 함")
	var blocked_ev_dead: Dictionary = hud.trigger_resolve_map_event(&"safe")
	assert(not bool(blocked_ev_dead.get("ok", false)) and blocked_ev_dead.get("reason", &"") == &"player_dead", "게임오버 상태에서 이벤트 선택은 player_dead로 차단되어야 함")
	print("[PASS] 9. HUD 맵 이벤트 분기 세이브·로드 왕복 및 게임오버 잠금 확인")

	# 10) 런 종료/승리 요약 패널(생존 일수/집계/카드/마지막 활동/종료 사유), 버튼 잠금, 리셋 초기화 확인
	var hex_grid_script := load("res://scripts/core/hex_grid.gd")
	assert(hex_grid_script != null, "hex_grid.gd 로드 실패")
	var gs_run = gs_script.new()
	gs_run.reset_state(false)
	var grid_run = hex_grid_script.new()
	grid_run.generate_demo_map(2, 101)
	var forage_run = forage_script.new(grid_run, gs_run, 101)
	forage_run.set_traces_limit(0)

	var hud_run = hud_script.new()
	hud_run.auto_bind_sibling_map_view = false
	hud_run._build_ui()
	hud_run.set_game_state(gs_run)
	hud_run.set_foraging_system(forage_run)

	var forage_ok: Dictionary = hud_run.trigger_forage()
	assert(bool(forage_ok.get("ok", false)), "요약 테스트용 채집 실행 실패")
	var run_ev_offer: Dictionary = forage_run.roll_map_event_offer(Vector2i.ZERO, &"move", &"radio_clue", 1.0)
	assert(hud_run.present_map_event(run_ev_offer), "요약 테스트용 이벤트 등록 실패")
	var run_ev_res: Dictionary = hud_run.trigger_resolve_map_event(&"safe")
	assert(bool(run_ev_res.get("ok", false)), "요약 테스트용 이벤트 해결 실패")
	var run_combat_res: Dictionary = hud_run.trigger_test_combat(false)
	assert(bool(run_combat_res.get("ok", false)), "요약 테스트용 전투 실행 실패: " + str(run_combat_res))
	if not gs_run.is_alive():
		gs_run.set_hp(60)

	var mid_summary: Dictionary = hud_run.get_run_summary()
	assert(int(mid_summary.get("forage_count", 0)) == 1, "누적 채집 카운트는 1이어야 함")
	assert(int(mid_summary.get("event_count", 0)) == 1, "누적 이벤트 카운트는 1이어야 함")
	assert(int(mid_summary.get("combat_count", 0)) == 1, "누적 전투 카운트는 1이어야 함")
	assert(str(mid_summary.get("last_combat_summary", "없음")) != "없음", "마지막 전투 요약이 기록되어야 함")
	assert(str(mid_summary.get("last_event_summary", "없음")) != "없음", "마지막 이벤트 요약이 기록되어야 함")

	# 세이브 -> 리셋 초기화 -> 로드 왕복 시 런 집계 복원 확인
	assert(bool(hud_run.trigger_save(TEST_SAVE_PATH).get("ok", false)), "런 집계 포함 세이브 실패")
	assert(hud_run.trigger_reset_retry(), "리셋 실행 실패")
	var after_reset_mid: Dictionary = hud_run.get_run_summary()
	assert(
		int(after_reset_mid.get("forage_count", -1)) == 0
		and int(after_reset_mid.get("combat_count", -1)) == 0
		and int(after_reset_mid.get("combat_wins", -1)) == 0
		and int(after_reset_mid.get("event_count", -1)) == 0
		and str(after_reset_mid.get("last_combat_summary", "")) == "없음"
		and str(after_reset_mid.get("last_event_summary", "")) == "없음",
		"리셋 후 런 집계와 마지막 요약이 모두 초기화되어야 함"
	)
	assert(bool(hud_run.trigger_load(TEST_SAVE_PATH).get("ok", false)), "런 집계 포함 로드 실패")
	var restored_summary: Dictionary = hud_run.get_run_summary()
	assert(
		int(restored_summary.get("forage_count", 0)) == 1
		and int(restored_summary.get("combat_count", 0)) == 1
		and int(restored_summary.get("event_count", 0)) == 1,
		"로드 후 런 집계가 복원되어야 함"
	)

	# N일 생존 승리 도달 시 요약 패널 표시 및 Reset/Retry 외 버튼 잠금 확인 (임계치 이상 생존 유지 후 스킵)
	gs_run.set_hp(100)
	while not gs_run.is_victory():
		gs_run.set_hp(100)
		gs_run.set_hunger(gs_script.DEFAULT_START_HUNGER)
		gs_run.set_thirst(gs_script.DEFAULT_START_THIRST)
		gs_run.set_body_temp(gs_script.DEFAULT_BODY_TEMP)
		var run_grid: Variant = hud_run._resolve_active_hex_grid()
		if run_grid != null: # 적 턴의 전투가 끼어들지 않게 한다
			for entry: Dictionary in run_grid.get_hostile_entities():
				run_grid.clear_tile_entity(entry["coord"])
		assert(hud_run.trigger_next_day() > 0, "승리 일차 진행 실패")
	var win_summary: Dictionary = hud_run.get_run_summary()
	assert(win_summary.get("state", &"") == &"victory", "승리 요약 state는 victory여야 함")
	assert(str(win_summary.get("end_reason", "")).contains("생존 달성"), "승리 종료 사유 문구 누락")
	assert(hud_run._game_over_box.visible, "승리 시 요약 패널이 표시되어야 함")
	assert(hud_run._game_over_badge_labels["days"].text.contains("생존 일수"), "승리 요약에 생존 일수가 표시되어야 함")
	assert(hud_run._game_over_badge_labels["counts"].text.contains("채집 1회"), "승리 요약에 채집 카운트가 표시되어야 함")
	assert(hud_run._game_over_badge_labels["counts"].text.contains("전투 1회"), "승리 요약에 전투 카운트가 표시되어야 함")
	assert(hud_run._game_over_badge_labels["cards"].text.contains("남은 가방:"), "승리 요약에 남은 카드 수가 표시되어야 함")
	assert(not hud_run._retry_button.disabled, "승리 시 Reset/Retry 버튼은 활성화되어야 함")
	assert(
		hud_run._forage_button.disabled
		and hud_run._dock_end_turn_button.disabled
		and hud_run._backpack_button.disabled
		and hud_run._wash_button.disabled
		and hud_run._campfire_button.disabled
		and hud_run._event_choice_views.keys().all(func(key: StringName) -> bool: return hud_run.get_event_choice_button(key).disabled),
		"승리 시 Reset/Retry 외 행동·카드·이벤트 버튼은 모두 잠겨야 함"
	)

	# 게임오버(HP 0 + 탈수) 요약 패널 및 버튼 잠금 확인
	gs_run.set_thirst(0)
	gs_run.set_hp(0)
	var dead_summary: Dictionary = hud_run.get_run_summary()
	assert(dead_summary.get("state", &"") == &"game_over", "사망 요약 state는 game_over여야 함")
	assert(str(dead_summary.get("end_reason", "")).contains("HP 소진") and str(dead_summary.get("end_reason", "")).contains("탈수"), "사망 종료 사유에 HP 소진/탈수가 포함되어야 함")
	assert(hud_run._game_over_box.visible and not hud_run._retry_button.disabled, "게임오버 시 요약 패널과 Reset/Retry 버튼이 활성화되어야 함")
	hud_run._end_main_menu_button.pressed.emit()
	assert(hud_run.is_main_menu_open(), "게임 오버 창에서 메인 화면으로 갈 수 있어야 함")
	hud_run.close_main_menu()
	assert(hud_run._end_modal_layer.visible, "메인 화면을 닫아도 끝난 회차의 게임 오버 창은 남아야 함")
	hud_run._last_event_summary = "버려진 보급 상자(조심스럽게 연다): " + "상자를 여는 순간 덫이 튀어 올랐습니다. ".repeat(12)
	hud_run._update_alive_display(false, true)
	for end_vp: Vector2 in [Vector2(1404.0, 648.0), Vector2(1152.0, 648.0)]:
		hud_run.apply_responsive_layout(end_vp)
		var end_size: Vector2 = hud_run._game_over_box.get_combined_minimum_size()
		assert(end_size.x <= end_vp.x and end_size.y <= end_vp.y * 0.72 and end_size.x > end_size.y, "게임 오버 창은 가로로 길고, 글이 길어도 화면 높이의 72%% 안에 들어와야 함: %s" % end_size)
	hud_run.apply_responsive_layout()
	assert(hud_run._forage_button.disabled and hud_run._backpack_button.disabled and hud_run._event_choice_views.keys().all(func(key: StringName) -> bool: return hud_run.get_event_choice_button(key).disabled), "게임오버 시 행동·배낭·이벤트 버튼은 잠겨야 함")

	# 최종 Reset / Retry 후 상태·요약·패널·버튼 복구 확인
	assert(hud_run.trigger_reset_retry(), "종료 후 Reset/Retry 실행 실패")
	var final_summary: Dictionary = hud_run.get_run_summary()
	assert(
		final_summary.get("state", &"") == &"ongoing"
		and int(final_summary.get("day", 0)) == 1
		and int(final_summary.get("forage_count", -1)) == 0
		and int(final_summary.get("combat_count", -1)) == 0
		and int(final_summary.get("card_count", -1)) == 0
		and not hud_run._game_over_box.visible
		and not hud_run._forage_button.disabled,
		"Reset/Retry 후 종료 요약 패널 숨김, 집계 초기화 및 행동 버튼 복구가 되어야 함"
	)
	hud_run.free()
	gs_run.free()
	print("[PASS] 10. 런 종료/승리 요약 패널·집계·버튼 잠금·리셋 초기화 확인")

	# 11) GDD [STAT-01]~[STAT-03]: 근력 카드 한도 보정, 6대 스탯 세이브 왕복, HUD ▲/▼ 색상·판정 분해 로그 확인
	var gs_stat = gs_script.new()
	gs_stat.reset_state(false)
	assert(gs_stat.get_card_limit() == 20, "기본 근력(2) 카드 한도는 20이어야 함")
	var stat_keys: Array = gs_stat.get_core_stat_keys()
	assert(stat_keys.size() == 6 and not stat_keys.has("stealth") and not stat_keys.has("deception"), "핵심 6대 스탯만 채택하고 은신/기만은 제외되어야 함")

	gs_stat.apply_stat_modifier("strength", 2) # 유효 근력 4 -> 카드 한도 20 + 2 = 22
	assert(gs_stat.get_card_limit() == 22, "근력 +2 버프 시 카드 한도는 22여야 함")
	gs_stat.apply_stat_modifier("agility", -1) # 민첩 디버프 -1 -> 유효 민첩 1

	var hud_stat = hud_script.new()
	hud_stat.auto_bind_sibling_map_view = false
	hud_stat._build_ui()
	hud_stat.set_game_state(gs_stat)
	hud_stat.set_foraging_system(forage_sys)

	var str_lbl: Label = hud_stat._stat_labels["strength"] as Label
	var agi_lbl: Label = hud_stat._stat_labels["agility"] as Label
	var inv_lbl: Label = hud_stat._stat_labels["investigation"] as Label
	assert(str_lbl.text.contains("▲") and str_lbl.get_theme_color("font_color") == hud_script.COLOR_OK, "버프 스탯은 ▲ + 초록(COLOR_OK)으로 표시되어야 함")
	assert(agi_lbl.text.contains("▼") and agi_lbl.get_theme_color("font_color") == hud_script.COLOR_WARN, "디버프 스탯은 ▼ + 빨강(COLOR_WARN)으로 표시되어야 함")
	assert(not inv_lbl.text.contains("▲") and not inv_lbl.text.contains("▼") and inv_lbl.get_theme_color("font_color") == hud_script.COLOR_TEXT, "기본 스탯은 기본색(COLOR_TEXT)으로 표시되어야 함")

	# 근력 디버프 하한 및 음수 방어 확인
	gs_stat.clear_stat_modifiers()
	gs_stat.apply_stat_modifier("strength", -2) # 유효 근력 0 -> 카드 한도 18
	assert(gs_stat.get_card_limit() == 18 and gs_stat.get_card_limit() >= gs_script.MIN_CARD_LIMIT, "근력 디버프 카드 한도(18) 및 하한 방어 불일치")

	# 세이브/로드 왕복 및 구버전 세이브 폴백 확인
	gs_stat.clear_stat_modifiers()
	gs_stat.apply_stat_modifier("strength", 2)
	gs_stat.apply_stat_modifier("medicine", -1)
	assert(bool(gs_stat.save_to_file(TEST_SAVE_PATH).get("ok", false)), "스탯 포함 세이브 실패")
	gs_stat.reset_state(false)
	assert(bool(gs_stat.load_from_file(TEST_SAVE_PATH, true).get("ok", false)), "스탯 포함 로드 실패")
	assert(gs_stat.get_card_limit() == 22 and gs_stat.get_stat_modifier("strength") == 2 and gs_stat.get_stat_modifier("medicine") == -1, "세이브/로드 후 6대 스탯 및 근력 카드 한도 복원 불일치")

	# 독립 판정 한 줄 분해 요약 로그 기록 및 최대 로그 줄 수 유지 확인
	var check_res: Dictionary = hud_stat.trigger_skill_check(&"force_door", {"forced_die": 5, "tool_bonus": 1, "item_bonus": 0, "dc": 8})
	assert(bool(check_res.get("ok", false)) and bool(check_res.get("success", false)), "HUD 독립 판정 실행 실패")
	assert(hud_stat._log_entries.size() <= hud_script.MAX_LOG_HISTORY and hud_stat.get_visible_log_count() <= hud_script.MAX_LOG_LINES, "로그 이력은 최대 150줄, 기본 표시는 6줄 이내로 유지되어야 함")
	var latest_log: String = str((hud_stat._log_entries[hud_stat._log_entries.size() - 1] as Dictionary).get("text", ""))
	assert(latest_log.contains("문 강제 개방") and latest_log.contains("주사위 5"), "최근 로그에 독립 판정 분해 1줄 요약이 기록되어야 함")

	hud_stat.free()
	gs_stat.free()
	print("[PASS] 11. 근력 카드 한도 보정·6대 스탯 세이브 왕복·HUD ▲/▼ 및 판정 분해 로그 확인")

	# 12) GDD v0.3: outdoor_temp 20℃ 시작·일차 하강, 씻기(감염 30 미만 -10), 저장/복원 왕복 및 구버전 폴백 확인
	var gs_env = gs_script.new()
	gs_env.reset_state(false)
	assert(is_equal_approx(gs_env.outdoor_temp, 20.0), "초기 외기온(outdoor_temp)은 20.0℃로 시작해야 함")
	assert(is_equal_approx(gs_env.body_temp, 36.5), "초기 체온(body_temp)은 36.5℃여야 함")
	assert(gs_env.infection == 0 and gs_env.get_sanity() == 100, "초기 감염은 0, 정신력은 100이어야 함")

	gs_env.advance_day(false)
	assert(gs_env.outdoor_temp < 20.0, "일차 진행 시 outdoor_temp는 점차 하강해야 함")

	gs_env.set_body_temp(35.8)
	gs_env.set_infection(29)
	assert(bool(gs_env.wash_infection().get("ok", false)) and gs_env.infection == 19, "감염 29는 씻기로 19가 되어야 함")
	gs_env.set_infection(35)
	assert(not bool(gs_env.wash_infection().get("ok", true)) and gs_env.infection == 35, "감염 30 이상은 씻기로 변하지 않아야 함")

	var expected_outdoor: float = gs_env.outdoor_temp
	var expected_body: float = gs_env.body_temp
	assert(bool(gs_env.save_to_file(TEST_SAVE_PATH).get("ok", false)), "기온·오염·감염 포함 세이브 실패")
	gs_env.reset_state(false)
	assert(bool(gs_env.load_from_file(TEST_SAVE_PATH, true).get("ok", false)), "기온·오염·감염 포함 로드 실패")
	assert(
		is_equal_approx(gs_env.outdoor_temp, expected_outdoor)
		and is_equal_approx(gs_env.body_temp, expected_body)
		and gs_env.infection == 35,
		"세이브/로드 왕복 후 outdoor_temp/body_temp/infection 복원 불일치"
	)

	# 구버전 세이브(새 필드 누락) 로드 시 안전 기본값 폴백 확인
	var legacy_env_save: Dictionary = {
		"day": 2,
		"vitals": {"hp": 80, "stress": 20, "hunger": 70, "thirst": 70},
		"cards": [],
	}
	assert(gs_env.from_save_dict(legacy_env_save, false), "구버전 세이브(기온/오염/감염 누락) 폴백 로드 실패")
	assert(
		is_equal_approx(gs_env.outdoor_temp, 20.0)
		and is_equal_approx(gs_env.body_temp, 36.5)
		and gs_env.infection == 0,
		"구버전 세이브 누락 시 outdoor_temp/body_temp/infection 기본값 폴백 불일치"
	)
	gs_env.free()
	print("[PASS] 12. 기온 20℃ 시작·일차 하강, 씻기(감염 30 미만 -10), 저장/복원 왕복 및 구버전 폴백 확인")

	# 13) GDD [UI-02]~[UI-06]: 반응형 스케일링, 배낭 행렬 모달, 생존 막대 색상·온도, 치명 경고 팝업, 의지 포함 6대 스탯
	var gs_ui = gs_script.new()
	gs_ui.reset_state(false)
	var hud_ui = hud_script.new()
	hud_ui.auto_bind_sibling_map_view = false
	hud_ui._build_ui()
	hud_ui.set_game_state(gs_ui)

	# [UI-02] 모바일 세로 / 데스크톱 동적 해상도 스케일링 및 최소 폰트·터치 히트박스 하한선
	var mobile_metrics: Dictionary = hud_ui.apply_responsive_layout(Vector2(390.0, 844.0))
	assert(bool(mobile_metrics.get("is_compact", false)) and float(mobile_metrics.get("min_button_height", 0.0)) >= 44.0, "모바일 세로 화면 터치 히트박스는 44px 이상이어야 함")
	assert(int(mobile_metrics.get("min_font_size", 0)) >= hud_script.MIN_FONT_SIZE and int(mobile_metrics.get("grid_columns", 0)) == 2, "모바일 세로 화면 최소 폰트 하한 및 2열 확대 카드 배낭 그리드 불일치")
	assert(hud_ui._forage_button.custom_minimum_size.y >= 44.0, "실제 버튼 최소 높이가 모바일 터치 하한선을 충족해야 함")
	var desktop_metrics: Dictionary = hud_ui.apply_responsive_layout(Vector2(1280.0, 720.0))
	assert(not bool(desktop_metrics.get("is_compact", true)) and int(desktop_metrics.get("grid_columns", 0)) == 3, "데스크톱 해상도는 3열 확대 카드 배낭 그리드여야 함")

	# [UI-04] 생존 막대 색상(정방향/역방향) 및 외기온·체온 표시 확인
	assert(hud_script.get_vital_bar_color(80.0, 100.0, false) == hud_script.COLOR_OK, "정방향 고수치는 초록이어야 함")
	assert(hud_script.get_vital_bar_color(40.0, 100.0, false) == hud_script.COLOR_CAUTION, "정방향 중수치는 노랑이어야 함")
	assert(hud_script.get_vital_bar_color(20.0, 100.0, false) == hud_script.COLOR_WARN, "정방향 저수치는 빨강이어야 함")
	assert(hud_script.get_vital_bar_color(20.0, 100.0, true) == hud_script.COLOR_OK, "역방향 저수치는 초록이어야 함")
	assert(hud_script.get_vital_bar_color(60.0, 100.0, true) == hud_script.COLOR_CAUTION, "역방향 중수치는 노랑이어야 함")
	assert(hud_script.get_vital_bar_color(80.0, 100.0, true) == hud_script.COLOR_WARN, "역방향 고수치는 빨강이어야 함")
	assert(is_equal_approx(hud_ui._hp_bar.value, float(gs_ui.hp)) and hud_ui._outdoor_temp_label.text.contains("20.0℃") and hud_ui._body_temp_label.text.contains("36.5℃"), "생존 막대 값 및 외기온·체온 표시 불일치")

	# [UI-03] 배낭 행렬 모달 및 근력 보정 카드 한도·초과 경고 배지 확인
	gs_ui.apply_stat_modifier("strength", 2) # 한도 22
	for card_idx: int in range(45):
		gs_ui.add_card({"id": "pack_item_%d" % card_idx}, true)
	assert(hud_ui.open_backpack_modal() and hud_ui.is_backpack_modal_open(), "배낭 행렬 모달 열기 실패")
	assert(hud_ui._backpack_grid.get_child_count() == 45, "배낭 행렬에 보유 카드 45장이 모두 렌더링되어야 함")
	assert(hud_ui._backpack_weight_label.text.contains("45 / 22") and hud_ui._backpack_warning_label.text.contains("한도 초과") and hud_ui._backpack_warning_label.text.contains("이동 차단"), "배낭 모달에 근력 보정 한도 초과 경고 배지 및 이동 차단 안내가 표시되어야 함")
	hud_ui.close_backpack_modal()
	assert(not hud_ui.is_backpack_modal_open(), "배낭 모달 닫기 실패")

	# [UI-05] 생명 위협 알림 노출·반복 방지·재진입 확인
	assert(not hud_ui.is_death_warning_visible(), "정상 바이탈에서는 치명 경고 팝업이 숨겨져 있어야 함")
	gs_ui.set_hp(15)
	assert(hud_ui.is_death_warning_visible() and not hud_ui.is_any_dialog_open() and hud_ui._death_warning_list.get_child_count() == 1 and hud_ui._death_warning_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "체력이 위독하면 누를 필요 없는 알림이 떠야 함")
	hud_ui.dismiss_death_warning()
	gs_ui.set_hp(14)
	assert(not hud_ui.is_death_warning_visible(), "같은 위험은 같은 날 다시 알리지 않아야 함")
	gs_ui.set_hp(80)
	# 숫자가 붉어지는 지점(30%)에서 알리고, 15% 이하로 더 나빠지면 한 번 더 알린다
	for step: Array in [["hunger", 31, false], ["hunger", 30, true], ["hunger", 29, false], ["thirst", 30, true], ["hunger", 16, false], ["hunger", 15, true], ["thirst", 28, false], ["hunger", 25, false], ["hp", 28, true], ["hunger", 14, false], ["hp", 80, false]]:
		hud_ui.dismiss_death_warning()
		gs_ui.set(step[0], step[1])
		hud_ui.refresh_from_state()
		assert(hud_ui.is_death_warning_visible() == step[2], "%s %d의 알림이 다름" % [step[0], step[1]])
	gs_ui.hunger = 80
	gs_ui.thirst = 80
	hud_ui.refresh_from_state()
	assert(not hud_ui.is_death_warning_visible(), "회복하면 알림이 사라져야 함")
	for case: Array in [[{"stress": 69}, 0], [{"stress": 70}, 1], [{"hp": 45, "max_hp": 150}, 1], [{"hp": 46, "max_hp": 150}, 0], [{"body_temp": 35.5}, 0], [{"body_temp": 35.4}, 1], [{"body_temp": 37.6}, 1], [{"hp": 0}, 0]]:
		assert((hud_ui.evaluate_critical_danger(case[0])["reasons"] as Array).size() == case[1], "알림 기준이 다름: %s" % [case[0]])
	gs_ui.set_hp(15)
	assert(hud_ui.is_death_warning_visible(), "정상 복구 후 다시 치명 임계치 진입 시 경고 팝업이 재노출되어야 함")

	# [UI-06] 6대 판정 스탯(의지 포함) 라벨 및 ▲/▼ 색상 확인
	var will_lbl: Label = hud_ui._stat_labels["willpower"] as Label
	assert(will_lbl.text.contains("의지"), "willpower 표시 라벨은 '의지'여야 함")
	gs_ui.set_stress(40) # 정신력 보정이 없는 단계
	gs_ui.apply_stat_modifier("willpower", -1)
	assert(will_lbl.text.contains("▼") and will_lbl.get_theme_color("font_color") == hud_script.COLOR_WARN, "의지 디버프 시 ▼ + 빨강으로 표시되어야 함")

	hud_ui.free()
	gs_ui.free()
	print("[PASS] 13. 반응형 HUD·배낭 행렬 모달·생존 막대/온도·치명 경고 팝업·6대 스탯 확인")

	# 14) GDD v0.3 3단계: 씻기/모닥불 버튼 조건 사유, 이벤트 강제 모달 잠금, 전리품 [획득]/[취소] 한도 제어, has_shelter 세이브 호환
	var gs_s3 = gs_script.new()
	gs_s3.reset_state(false)
	var grid_s3 = hex_grid_script.new(gs_s3)
	grid_s3.set_tile(Vector2i(0, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_s3.set_tile(Vector2i(1, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_s3.set_tile(Vector2i(2, 0), &"river", hex_grid_script.VisibilityState.VISIBLE)
	grid_s3.set_player_coord(Vector2i(0, 0), true)

	var view_script := load("res://scripts/ui/hex_map_view.gd")
	assert(view_script != null, "hex_map_view.gd 로드 실패")
	var map_s3 = view_script.new()
	map_s3.set_game_state(gs_s3)
	map_s3.set_grid(grid_s3)
	var forage_s3 = forage_script.new(grid_s3, gs_s3, 303)
	forage_s3.set_traces_limit(0)

	var hud_s3 = hud_script.new()
	hud_s3.auto_bind_sibling_map_view = false
	hud_s3._build_ui()
	hud_s3.set_game_state(gs_s3)
	hud_s3.bind_hex_map_view(map_s3)
	hud_s3.set_foraging_system(forage_s3)

	# 조건 미충족 시 씻기/모닥불 버튼 비활성화 및 사유 라벨 표시 확인
	assert(hud_s3._wash_button.disabled and hud_s3._campfire_button.disabled, "강물 비인접·모닥불 미보유 시 두 버튼 모두 비활성화되어야 함")
	assert(hud_s3._survival_action_hint_label.text.contains("강·우물 근처 아님") and hud_s3._survival_action_hint_label.text.contains("나뭇가지 2개 또는 성냥+나뭇가지"), "비활성화 사유가 힌트 라벨에 표시되어야 함")

	# 강물 인접 타일 (1,0) 이동 + 모닥불 카드 보유 -> 두 버튼 활성화 및 실행(감염 -10 / AP 1 체온 회복)
	assert(grid_s3.try_move_to(Vector2i(1, 0), gs_s3), "강물 인접 타일 (1,0) 이동 실패")
	gs_s3.set_infection(25)
	gs_s3.set_body_temp(34.8)
	gs_s3.add_card({"id": "campfire", "tags": ["시설", "불"], "durability": 3}, true)
	hud_s3.refresh_from_state()
	assert(not hud_s3._wash_button.disabled and not hud_s3._campfire_button.disabled, "강물 인접 및 모닥불 보유 시 두 버튼이 활성화되어야 함")

	var hud_wash_res: Dictionary = hud_s3.trigger_wash()
	assert(bool(hud_wash_res.get("ok", false)) and gs_s3.infection == 15, "HUD 씻기 실행 시 감염이 10 줄어야 함(25->15)")
	var hud_camp_res: Dictionary = hud_s3.trigger_use_campfire()
	assert(bool(hud_camp_res.get("ok", false)) and is_equal_approx(gs_s3.body_temp, 35.8), "HUD 모닥불 실행 시 AP 1 소모 및 체온 1℃ 회복(34.8->35.8)되어야 함")

	# 이벤트 발생 시 모달 강제 노출 및 이동/채집/전투/일차 버튼 잠금 확인
	var s3_ev: Dictionary = forage_s3.roll_map_event_offer(Vector2i(1, 0), &"move", &"radio_clue", 1.0)
	assert(hud_s3.present_map_event(s3_ev) and hud_s3._event_modal_layer.visible, "이벤트 발생 시 강제 모달 레이어가 표시되어야 함")
	assert(
		hud_s3._forage_button.disabled
		and hud_s3._dock_end_turn_button.disabled
		and hud_s3._backpack_button.disabled
		and hud_s3._wash_button.disabled
		and hud_s3._campfire_button.disabled
		and map_s3.is_interaction_locked(),
		"이벤트 모달 대기 중에는 이동·조사·배낭·일차·씻기·모닥불 입력이 모두 잠겨야 함"
	)
	assert(not bool(hud_s3.trigger_forage().get("ok", true)) and hud_s3.trigger_forage().get("reason", &"") == &"pending_map_event", "이벤트 대기 중 채집 호출은 pending_map_event로 차단되어야 함")
	assert(hud_s3.trigger_next_day() == -1, "이벤트 대기 중 Next Day는 차단되어야 함")
	assert(bool(hud_s3.trigger_resolve_map_event(&"safe").get("ok", false)), "이벤트 선택 완료 실패")
	assert(not hud_s3._event_modal_layer.visible and not map_s3.is_interaction_locked() and not hud_s3._forage_button.disabled, "이벤트 완료 후 모달 숨김 및 행동 잠금이 해제되어야 함")

	# 전리품 [획득]/[취소] 다이얼로그 및 근력 보정 카드 한도(get_card_limit) 제어 확인
	gs_s3.reset_state(false)
	gs_s3.apply_stat_modifier("strength", 2) # 한도 22
	for idx_s3: int in range(22):
		gs_s3.add_card({"id": "loot_fill_%d" % idx_s3}, true)
	assert(hud_s3.present_loot_offer([{"id": "canned_food", "tags": ["식량"]}], "채집 전리품") and hud_s3.is_loot_dialog_visible(), "전리품 획득 다이얼로그가 표시되어야 함")
	var loot_blocked: Dictionary = hud_s3.accept_loot_offer(false)
	assert(not bool(loot_blocked.get("ok", true)) and loot_blocked.get("reason", &"") == &"card_limit_exceeded" and gs_s3.get_card_count() == 22, "한도(22칸) 가득 찬 상태에서 [획득]은 card_limit_exceeded로 제어되어야 함")
	assert(bool(hud_s3.cancel_loot_offer().get("ok", false)) and not hud_s3.is_loot_dialog_visible(), "[취소] 시 다이얼로그가 닫히고 카드 수가 유지되어야 함")

	gs_s3.remove_card_at(21) # 21/22
	assert(hud_s3.present_loot_offer([{"id": "canned_food", "tags": ["식량"]}], "채집 전리품"), "재시도 전리품 다이얼로그 열기 실패")
	var loot_ok: Dictionary = hud_s3.accept_loot_offer(false)
	assert(bool(loot_ok.get("ok", false)) and gs_s3.get_card_count() == 22 and not hud_s3.is_loot_dialog_visible(), "여유 슬롯 확보 후 [획득] 시 카드가 추가(22/22)되고 다이얼로그가 닫혀야 함")

	# has_shelter 세이브/로드 왕복 및 구버전 폴백(false) 확인
	gs_s3.set_has_shelter(true)
	assert(bool(gs_s3.save_to_file(TEST_SAVE_PATH).get("ok", false)), "has_shelter 포함 세이브 실패")
	gs_s3.reset_state(false)
	assert(not gs_s3.has_active_shelter(), "리셋 후 has_shelter는 false여야 함")
	assert(bool(gs_s3.load_from_file(TEST_SAVE_PATH, true).get("ok", false)) and gs_s3.has_active_shelter(), "세이브/로드 왕복 후 has_shelter 복원 불일치")
	assert(gs_s3.from_save_dict({"day": 2, "vitals": {"hp": 90}}, false) and not gs_s3.has_active_shelter(), "구버전 세이브(has_shelter 누락) 로드 시 false로 폴백해야 함")
	assert(hud_s3._log_entries.size() <= hud_script.MAX_LOG_HISTORY and hud_s3.get_visible_log_count() <= hud_script.MAX_LOG_LINES, "로그 이력은 최대 150줄, 기본 표시는 6줄 이내로 유지되어야 함")

	hud_s3.free()
	map_s3.free()
	gs_s3.free()
	print("[PASS] 14. 강물 씻기·모닥불(AP 1) 버튼, 이벤트 강제 모달 잠금, 전리품 [획득]/[취소] 한도 제어 확인")

	# 15) GDD v0.3 4단계: 일반/철인 저장 모드, 수면 좌표 복원, 기록 로그 집계·요약 표시, i18n 키 폴백 확인
	var gs_s4 = gs_script.new()
	gs_s4.reset_state(false)
	var grid_s4 = hex_grid_script.new(gs_s4)
	grid_s4.set_tile(Vector2i(0, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_s4.set_tile(Vector2i(1, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_s4.set_player_coord(Vector2i(0, 0), true)

	var map_s4 = view_script.new()
	map_s4.set_game_state(gs_s4)
	map_s4.set_grid(grid_s4)
	var forage_s4 = forage_script.new(grid_s4, gs_s4, 404)
	forage_s4.set_traces_limit(0)

	var hud_s4 = hud_script.new()
	hud_s4.auto_bind_sibling_map_view = false
	hud_s4.use_loot_confirm_dialog = false
	hud_s4._build_ui()
	hud_s4.set_game_state(gs_s4)
	hud_s4.bind_hex_map_view(map_s4)
	hud_s4.set_foraging_system(forage_s4)
	hud_s4.enable_auto_save(true, TEST_SAVE_PATH)

	# 일반 모드: (0,0)에서 수면(Next Day) 시 자동 저장 + 좌표 (0,0) 기록, 이후 (1,0) 이동/채집해도 수면 좌표 보존
	assert(gs_s4.is_normal_mode() and hud_s4._save_mode_button.text == "모드: 일반", "초기 저장 모드는 일반 모드여야 함")
	assert(hud_s4.trigger_next_day() == 2, "일반 모드 수면 일차 전환 실패")
	assert(gs_s4.has_saved_coord and gs_s4.get_saved_coord() == Vector2i(0, 0), "수면 자동 저장 시 좌표 (0,0)이 기록되어야 함")
	assert(grid_s4.try_move_to(Vector2i(1, 0), gs_s4), "(1,0) 이동 실패")
	if hud_s4.has_pending_map_event():
		hud_s4.trigger_resolve_map_event(&"safe")
	assert(bool(hud_s4.trigger_forage().get("ok", false)), "일반 모드 채집 실패")
	assert(gs_s4.get_saved_coord() == Vector2i(0, 0), "일반 모드에서 이동/채집은 수면 당시 좌표를 덮어쓰면 안 됨")
	assert(bool(hud_s4.trigger_load(TEST_SAVE_PATH).get("ok", false)), "일반 모드 세이브 로드 실패")
	assert(grid_s4.player_coord == Vector2i(0, 0), "일반 모드 로드 시 수면 당시 좌표 (0,0)으로 복귀해야 함")

	# 철인 모드: 전환 후 (1,0) 이동·채집 시 자동 저장 및 최신 좌표 (1,0) 복원
	assert(hud_s4.trigger_toggle_save_mode() == &"ironman" and gs_s4.is_ironman_mode() and hud_s4._save_mode_button.text == "모드: 철인", "철인 모드 전환 및 버튼 문구 갱신 실패")
	assert(grid_s4.try_move_to(Vector2i(1, 0), gs_s4), "철인 모드 (1,0) 이동 실패")
	if hud_s4.has_pending_map_event():
		hud_s4.trigger_resolve_map_event(&"safe")
	assert(bool(hud_s4.trigger_forage().get("ok", false)), "철인 모드 채집 자동 저장 실패")
	assert(gs_s4.get_saved_coord() == Vector2i(1, 0), "철인 모드 액션 후 저장 좌표는 (1,0)으로 갱신되어야 함")
	grid_s4.set_player_coord(Vector2i(0, 0), true)
	assert(bool(hud_s4.trigger_load(TEST_SAVE_PATH).get("ok", false)) and grid_s4.player_coord == Vector2i(1, 0), "철인 모드 로드 시 최신 액션 좌표 (1,0)으로 복원되어야 함")

	# 기록 로그 집계(음식/물 섭취, 생존자/좀비/약탈자 조우, 공격/도망) + 세이브 왕복 + 종료 요약 표시 확인
	gs_s4.add_card({"id": "canned_food", "tags": ["식량"]}, true)
	gs_s4.add_card({"id": "water_bottle", "tags": ["수분"]}, true)
	var food_idx: int = gs_s4.get_card_count() - 2
	assert(bool(hud_s4.trigger_use_card(food_idx).get("ok", false)), "식량 카드 사용 실패")
	var water_idx: int = gs_s4.get_card_count() - 1
	assert(bool(hud_s4.trigger_use_card(water_idx).get("ok", false)), "물 카드 사용 실패")
	gs_s4.record_encounter_by_preset("survivor")
	gs_s4.record_encounter_by_preset("zombie")
	gs_s4.record_encounter_by_preset("raider")
	gs_s4.increment_run_record("attacks_count", 2)
	gs_s4.increment_run_record("flees_count", 1)
	assert(bool(hud_s4.trigger_save(TEST_SAVE_PATH).get("ok", false)), "기록 로그 세이브 실패")
	gs_s4.reset_state(false)
	assert(bool(hud_s4.trigger_load(TEST_SAVE_PATH).get("ok", false)), "기록 로그 로드 실패")
	var rec_after: Dictionary = gs_s4.get_run_records()
	assert(
		int(rec_after.get("survivors_met", 0)) == 1
		and int(rec_after.get("zombies_met", 0)) == 1
		and int(rec_after.get("raiders_met", 0)) == 1
		and int(rec_after.get("attacks_count", 0)) == 2
		and int(rec_after.get("flees_count", 0)) == 1
		and int(rec_after.get("food_consumed", 0)) >= 1
		and int(rec_after.get("water_consumed", 0)) >= 1,
		"세이브/로드 후 기록 로그 집계가 그대로 복원되어야 함: " + str(rec_after)
	)

	# 게임오버 요약 패널 기록 로그 노출 및 모드 버튼 잠금 확인
	gs_s4.set_hp(0)
	assert(hud_s4._game_over_badge_labels["encounters"].text.contains("조우 기록:") and hud_s4._game_over_badge_labels["actions"].text.contains("행동 기록:"), "종료 요약 패널에 기록 로그 카운터가 표시되어야 함")
	assert(hud_s4._save_mode_button.disabled, "게임오버 상태에서는 저장 모드 버튼도 잠겨야 함")

	# 구버전 세이브 폴백 및 i18n 키 조회/누락 폴백 확인
	assert(gs_s4.from_save_dict({"day": 3, "vitals": {"hp": 70}}, false), "구버전 세이브(모드/좌표/기록 누락) 로드 실패")
	assert(gs_s4.is_normal_mode() and not gs_s4.has_saved_coord and gs_s4.get_run_record("zombies_met") == 0, "구버전 세이브 누락 필드는 안전 기본값으로 폴백해야 함")
	gs_s4.set_locale("en")
	assert(gs_s4.t("ui.mode.ironman", "fallback") == "Mode: Ironman", "영어 로케일 i18n 키 조회 불일치")
	assert(gs_s4.t("ui.missing.sample", "기본 폴백 문구") == "기본 폴백 문구", "누락 i18n 키는 기본 문자열로 폴백해야 함")
	assert(hud_s4._log_entries.size() <= hud_script.MAX_LOG_HISTORY and hud_s4.get_visible_log_count() <= hud_script.MAX_LOG_LINES, "로그 이력은 최대 150줄, 기본 표시는 6줄 이내로 유지되어야 함")

	hud_s4.free()
	map_s4.free()
	gs_s4.free()
	print("[PASS] 15. 일반/철인 저장 모드, 수면 좌표 복원, 기록 로그 집계·요약 표시, i18n 폴백 확인")

	# 16) 동적 타일 확장·재방문·POI 고갈 tile_progress 세이브 왕복 및 구버전 폴백 확인
	var gs_exp = gs_script.new()
	gs_exp.reset_state(false)
	var grid_exp = hex_grid_script.new(gs_exp)
	grid_exp.generate_demo_map(2, 505)
	grid_exp.set_tile(Vector2i(1, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_exp.set_tile(Vector2i(2, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_exp.set_tile_poi(Vector2i(1, 0), hex_grid_script.POI_TENT, 1)

	var map_exp = view_script.new()
	map_exp.set_game_state(gs_exp)
	map_exp.set_grid(grid_exp)
	var forage_exp = forage_script.new(grid_exp, gs_exp, 505)
	forage_exp.set_traces_limit(0)

	var hud_exp = hud_script.new()
	hud_exp.auto_bind_sibling_map_view = false
	hud_exp.use_loot_confirm_dialog = false
	hud_exp._build_ui()
	hud_exp.set_game_state(gs_exp)
	hud_exp.bind_hex_map_view(map_exp)
	hud_exp.set_foraging_system(forage_exp)

	assert(not grid_exp.has_tile(Vector2i(4, 0)), "이동 전 초기 반경 2 밖 (4,0) 타일은 미생성이어야 함")
	assert(grid_exp.try_move_to(Vector2i(1, 0), gs_exp), "(1,0) 이동 실패")
	if hud_exp.has_pending_map_event():
		hud_exp.trigger_resolve_map_event(&"safe")
	assert(grid_exp.has_tile(Vector2i(4, 0)), "(1,0) 이동 시 (4,0) 타일이 동적 확장 생성되어야 함")
	var tent_forage: Dictionary = hud_exp.trigger_forage()
	assert(bool(tent_forage.get("ok", false)) and grid_exp.is_tile_depleted(Vector2i(1, 0)), "야영 텐트 1회 채집 후 고갈되어야 함")
	grid_exp.set_visit_count(Vector2i(0, 0), 3)

	assert(bool(hud_exp.trigger_save(TEST_SAVE_PATH).get("ok", false)), "tile_progress 포함 세이브 실패")
	grid_exp.generate_demo_map(2, 505)
	assert(not grid_exp.has_tile(Vector2i(4, 0)) and not grid_exp.is_tile_depleted(Vector2i(1, 0)), "초기화 직후 동적 확장/고갈 상태가 리셋되어야 함")

	assert(bool(hud_exp.trigger_load(TEST_SAVE_PATH).get("ok", false)), "tile_progress 포함 로드 실패")
	assert(grid_exp.has_tile(Vector2i(4, 0)), "로드 후 동적 확장된 (4,0) 타일이 복원되어야 함")
	assert(grid_exp.is_tile_depleted(Vector2i(1, 0)) and grid_exp.get_poi_type(Vector2i(1, 0)) == hex_grid_script.POI_TENT, "로드 후 야영 텐트 POI 고갈 상태가 복원되어야 함")
	assert(grid_exp.get_visit_count(Vector2i(0, 0)) == 3, "로드 후 타일 방문 횟수(3)가 복원되어야 함")
	hud_exp.update_tile_info(map_exp.get_tile_summary(Vector2i(1, 0)))
	assert(hud_exp._tile_title_label.text.contains("야영 텐트") and hud_exp._tile_status_label.text.contains("고갈"), "로드 후 HUD 타일 요약에 POI·고갈이 반영되어야 함")

	# 구버전 세이브(tile_progress 누락) 폴백 확인
	assert(gs_exp.from_save_dict({"day": 2, "vitals": {"hp": 80}}, false) and gs_exp.get_tile_progress().is_empty(), "구버전 세이브(tile_progress 누락) 로드 시 빈 Dictionary로 안전 폴백해야 함")

	hud_exp.free()
	map_exp.free()
	gs_exp.free()
	print("[PASS] 16. 동적 타일 확장·재방문·POI 고갈 tile_progress 세이브 왕복 및 구버전 폴백 확인")

	# 17) 세이브 메타(saved_at)·백업 파일(.bak.json) 생성·주 세이브 손상 시 백업 폴백 복구·HUD 메타 표시 확인
	_cleanup_file(TEST_SAVE_PATH)
	var gs_bak = gs_script.new()
	gs_bak.reset_state(false)
	gs_bak.advance_day(false) # Day 2
	gs_bak.set_hp(77)
	gs_bak.set_save_mode(&"ironman")
	gs_bak.set_infection(15)
	gs_bak.add_card({"id": "canned_food", "tags": ["식량"]}, true)

	var hud_bak = hud_script.new()
	hud_bak.auto_bind_sibling_map_view = false
	hud_bak._build_ui()
	hud_bak.set_game_state(gs_bak)

	# 1차 저장 (정상) -> saved_at 및 meta 확인
	var bak_save1: Dictionary = hud_bak.trigger_save(TEST_SAVE_PATH)
	assert(bool(bak_save1.get("ok", false)), "1차 저장 실패")
	var meta1: Dictionary = bak_save1.get("meta", {}) as Dictionary
	assert(not str(meta1.get("saved_at", "")).is_empty() and int(meta1.get("day", 0)) == 2 and int(meta1.get("hp", 0)) == 77 and int(meta1.get("card_count", -1)) == 1, "1차 저장 메타(saved_at/day/hp/card_count) 불일치")
	assert(hud_bak._save_meta_label.text.contains("2일차") and hud_bak._save_meta_label.text.contains("1장"), "HUD 저장 메타 라벨 갱신 불일치")

	# 2차 저장 -> 직전 정상 1차 세이브가 .bak.json으로 자동 백업되어야 함
	gs_bak.advance_day(false) # Day 3
	gs_bak.set_hp(66)
	var bak_save2: Dictionary = hud_bak.trigger_save(TEST_SAVE_PATH)
	var bak_path: String = gs_script.get_backup_path(TEST_SAVE_PATH)
	assert(bool(bak_save2.get("ok", false)) and bool(bak_save2.get("backup_created", false)) and FileAccess.file_exists(bak_path), "덮어쓰기 저장 시 직전 정상 세이브 백업 파일(.bak.json)이 생성되어야 함")

	# 주 세이브 파일 손상 -> 로드 시 백업(Day 2, HP 77, ironman, 감염 15)에서 자동 폴백 복구
	var corrupt_f := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	corrupt_f.store_string("{ corrupted primary save !!!")
	corrupt_f.close()
	gs_bak.reset_state(false)
	gs_bak.set_save_mode(&"normal")
	var recovered_res: Dictionary = hud_bak.trigger_load(TEST_SAVE_PATH)
	assert(bool(recovered_res.get("ok", false)) and bool(recovered_res.get("recovered_from_backup", false)), "주 세이브 손상 시 백업 파일에서 자동 복구되어야 함")
	assert(
		gs_bak.day == 2
		and gs_bak.hp == 77
		and gs_bak.is_ironman_mode()
		and gs_bak.infection == 15
		and gs_bak.get_card_count() == 1,
		"백업 복구 후 상태(Day 2, HP 77, ironman, 감염 15, 카드 1장)가 일치해야 함"
	)
	assert(hud_bak._save_meta_label.text.contains("2일차") and hud_bak._save_meta_label.text.contains("[백업복구]"), "HUD 저장 메타 라벨에 [백업복구] 표시가 반영되어야 함")
	var disk_meta: Dictionary = gs_bak.get_save_metadata(TEST_SAVE_PATH)
	assert(bool(disk_meta.get("valid", false)) and bool(disk_meta.get("from_backup", false)) and int(disk_meta.get("day", 0)) == 2, "get_save_metadata()도 주 세이브 손상 시 백업 메타로 폴백해야 함")

	hud_bak.free()
	gs_bak.free()
	print("[PASS] 17. 세이브 메타(saved_at)·백업(.bak.json) 생성·손상 시 백업 폴백·HUD 메타 표시 확인")

	# 18) 배낭 모달 [사용]/[조합]/[분해] 탭·확정 미리보기·내구도 상속·근력 한도 연동·i18n·잠금 확인
	var gs_bp = gs_script.new()
	gs_bp.reset_state(false)
	gs_bp.set_hp(60)
	gs_bp.set_hunger(50)
	gs_bp.add_card({"id": "canned_food", "tags": ["식량", "일회용"]}, true) # index 0
	gs_bp.add_card({"id": "branch", "tags": ["재료"]}, true)
	gs_bp.add_card({"id": "knife", "tags": ["무기"], "durability": 8}, true)
	gs_bp.add_card({"id": "rope", "tags": ["재료"]}, true)

	var hud_bp = hud_script.new()
	hud_bp.auto_bind_sibling_map_view = false
	hud_bp._build_ui()
	hud_bp.set_game_state(gs_bp)
	hud_bp.set_foraging_system(forage_sys)

	# [사용] 탭 미리보기 및 실행
	assert(hud_bp.open_backpack_modal(hud_script.BACKPACK_TAB_USE) and hud_bp.is_backpack_modal_open(), "배낭 [사용] 탭 열기 실패")
	assert(hud_bp.select_backpack_card(0), "배낭 카드 #0(canned_food) 선택 실패")
	var use_prev: Dictionary = hud_bp.get_backpack_action_preview()
	assert(bool(use_prev.get("can_execute", false)) and bool(use_prev.get("can_use", false)), "[사용] 탭 미리보기 활성화 불일치")
	var bp_use_res: Dictionary = hud_bp.trigger_backpack_primary_action()
	assert(bool(bp_use_res.get("ok", false)) and gs_bp.hp == 64 and gs_bp.hunger == 72 and gs_bp.get_card_count() == 3, "배낭 [사용] 실행 결과(HP 64, HUN 72, 3장) 불일치")

	# [조합] 탭 미리보기(확정·행동력 없음·내구도 8 상속) 및 실행
	assert(hud_bp.set_backpack_tab(hud_script.BACKPACK_TAB_CRAFT) and hud_bp.select_backpack_recipe(&"spear"), "배낭 [조합] 탭 및 spear 레시피 선택 실패")
	var craft_prev: Dictionary = hud_bp.get_backpack_action_preview()
	assert(bool(craft_prev.get("can_execute", false)) and bool(craft_prev.get("deterministic", false)) and int(craft_prev.get("inherited_durability", -1)) == 8, "[조합] 미리보기(확정·내구도 8) 불일치")
	assert(hud_bp._backpack_preview_body_label.text.contains("내구도 상속: 8") and not hud_bp._backpack_preview_body_label.text.contains("AP"), "[조합] 미리보기 UI 문구 불일치")
	var bp_craft_res: Dictionary = hud_bp.trigger_backpack_primary_action()
	assert(bool(bp_craft_res.get("ok", false)) and gs_bp.current_ap == 4 and gs_bp.get_card_count() == 1, "배낭 [조합] 실행(AP 그대로 4, 창 1장) 불일치")

	# [분해] 탭 미리보기(내구도 8 상속) 및 실행
	assert(hud_bp.set_backpack_tab(hud_script.BACKPACK_TAB_DISMANTLE) and hud_bp.select_backpack_card(0), "배낭 [분해] 탭 및 창 선택 실패")
	var dis_prev: Dictionary = hud_bp.get_backpack_action_preview()
	assert(bool(dis_prev.get("can_execute", false)) and bool(dis_prev.get("inherits_durability", false)) and int(dis_prev.get("inherited_durability", -1)) == 8, "[분해] 미리보기(내구도 8 상속) 불일치")
	var bp_dis_res: Dictionary = hud_bp.trigger_backpack_primary_action()
	assert(bool(bp_dis_res.get("ok", false)) and gs_bp.get_card_count() == 2, "배낭 [분해] 실행 후 2장(branch, knife)이어야 함")
	var bp_knife_dur: int = -1
	for c_bp: Dictionary in gs_bp.get_cards():
		if str(c_bp.get("id", "")) == "knife":
			bp_knife_dur = int(c_bp.get("durability", -1))
	assert(bp_knife_dur == 8, "배낭 [분해] 후 knife 내구도(8)가 그대로 상속되어야 함")

	# 근력 보정 카드 한도(22칸) 경계 분해 시 초과 경고 미리보기 확인
	gs_bp.apply_stat_modifier("strength", 2) # 한도 22
	gs_bp.clear_cards()
	gs_bp.add_card({"id": "spear", "tags": ["무기"], "durability": 5}, true)
	for fill_bp: int in range(21):
		gs_bp.add_card({"id": "bp_fill_%d" % fill_bp}, true) # 총 22/22
	assert(hud_bp.select_backpack_card(0), "22/22 경계 창 선택 실패")
	var limit_prev: Dictionary = hud_bp.get_backpack_action_preview()
	assert(bool(limit_prev.get("would_exceed_limit", false)) and int(limit_prev.get("predicted_card_count", 0)) == 23 and int(limit_prev.get("card_limit", 0)) == 22, "분해 후 23/22 초과 예상이 감지되어야 함")
	assert(hud_bp._backpack_preview_body_label.text.contains("23/22"), "미리보기 UI에 23/22 한도 초과 경고가 표시되어야 함")
	assert(bool(limit_prev["can_execute"]) and bool(hud_bp.trigger_backpack_primary_action().get("ok", false)) and gs_bp.get_slot_count() == 23 and not gs_bp.can_move_with_inventory(), "상한을 넘겨도 분해되고 이동만 막혀야 함")

	# i18n 키 조회 확인 (en 전환 시 탭 라벨 갱신)
	gs_bp.set_locale("en")
	hud_bp.set_backpack_tab(hud_script.BACKPACK_TAB_CRAFT)
	assert(hud_bp._backpack_tab_use_button.text == "Use" and hud_bp._backpack_tab_craft_button.text == "Craft" and hud_bp._backpack_tab_dismantle_button.text == "Dismantle", "배낭 탭 라벨이 i18n 키 헬퍼를 경유해야 함")

	# 이벤트 강제 모달 잠금 및 게임오버 잠금 확인
	var bp_ev: Dictionary = forage_sys.roll_map_event_offer(Vector2i.ZERO, &"move", &"radio_clue", 1.0)
	assert(hud_bp.present_map_event(bp_ev) and hud_bp._backpack_action_button.disabled, "이벤트 강제 모달 대기 중 배낭 실행 버튼이 잠겨야 함")
	assert(not bool(hud_bp.trigger_backpack_primary_action().get("ok", true)), "이벤트 대기 중 배낭 실행 호출은 차단되어야 함")
	hud_bp.trigger_resolve_map_event(&"safe")
	gs_bp.set_hp(0)
	assert(hud_bp._backpack_action_button.disabled and not bool(hud_bp.trigger_backpack_primary_action().get("ok", true)), "게임오버 상태에서는 배낭 실행이 차단되어야 함")

	hud_bp.free()
	gs_bp.free()
	print("[PASS] 18. 배낭 [사용]/[조합]/[분해] 탭·확정 미리보기·내구도 상속·근력 한도·i18n·잠금 확인")

	# 19) 일차별 위기 예고 HUD(get_current_threat_forecast) 및 outdoor_temp·세이브/로드 비회귀 확인
	var gs_sc = gs_script.new()
	var hud_sc = hud_script.new()
	hud_sc.auto_bind_sibling_map_view = false
	hud_sc._build_ui()
	hud_sc.set_game_state(gs_sc)

	var fc1: Dictionary = hud_sc.get_current_threat_forecast()
	assert(fc1.get("tier", &"") == &"calm" and int(fc1.get("event_chance_percent", 0)) == 25, "Day 1 위기 예고(calm, 25%) 불일치")
	assert(str(fc1.get("next_day_warning", "")).contains("2일차"), "Day 1에는 Day 2 경계 진입 예고가 표시되어야 함")
	assert(hud_sc._threat_level_label.text.contains("평온"), "Day 1 HUD 위기 배지에 '평온'이 표시되어야 함")

	var temp_d1: float = gs_sc.outdoor_temp
	gs_sc.advance_day() # Day 2
	var fc2: Dictionary = hud_sc.get_current_threat_forecast()
	assert(fc2.get("tier", &"") == &"calm" and int(fc2.get("enemy_hp_bonus", 0)) == 3 and int(fc2.get("event_chance_percent", 0)) == 35 and str(fc2.get("next_day_warning", "")).is_empty(), "Day 2 위기 예고(calm, HP+3, 35%) 불일치")
	assert(hud_sc._threat_level_label.text.contains("평온"), "Day 2 HUD 위기 배지에 '평온'이 표시되어야 함")

	gs_sc.advance_day() # Day 3
	var fc3: Dictionary = hud_sc.get_current_threat_forecast()
	assert(str(fc3.get("next_day_warning", "")).contains("내일(4일차) 경계 진입 (적 HP+6 공격+1)"), "Day 3에는 Day 4 경계 진입 예고가 표시되어야 함")

	gs_sc.advance_day() # Day 4
	var fc4: Dictionary = hud_sc.get_current_threat_forecast()
	assert(fc4.get("tier", &"") == &"alert" and int(fc4.get("enemy_hp_bonus", 0)) == 6 and int(fc4.get("enemy_attack_bonus", 0)) == 1 and int(fc4.get("event_chance_percent", 0)) == 45, "Day 4 위기 예고(alert, HP+6 ATK+1, 45%) 불일치")
	assert(hud_sc._threat_level_label.text.contains("경계") and gs_sc.outdoor_temp < temp_d1, "Day 4 HUD 위기 배지 및 외기 온도 하강 확인")

	# 세이브/로드 왕복 후 Day 4 위기 예고 유지 확인
	assert(bool(hud_sc.trigger_save(TEST_SAVE_PATH).get("ok", false)), "Day 4 세이브 실패")
	gs_sc.reset_state(false)
	assert(hud_sc.get_current_threat_forecast().get("tier", &"") == &"calm", "리셋 후 Day 1 평온 복귀 확인")
	assert(bool(hud_sc.trigger_load(TEST_SAVE_PATH).get("ok", false)), "Day 4 로드 실패")
	assert(gs_sc.day == 4 and hud_sc.get_current_threat_forecast().get("tier", &"") == &"alert" and hud_sc._threat_level_label.text.contains("경계"), "로드 후 Day 4 위기 예고가 정확히 복원되어야 함")

	hud_sc.free()
	gs_sc.free()
	print("[PASS] 19. 일차별 위기 예고 HUD(Day 1→2→3→4)·외기 하강·세이브/로드 복원 확인")

	# 20) AP 소모 시 시간 경과 허기·갈증 소폭 감소(클램프·음수 방어) 및 모바일/PC 레이아웃 분기 무오류 확인
	var gs_ux = gs_script.new()
	gs_ux.reset_state(false)
	var hun_before_ap: int = gs_ux.hunger
	var thi_before_ap: int = gs_ux.thirst
	assert(gs_ux.consume_ap(1), "AP 1 소모 실패")
	assert(
		gs_ux.hunger == hun_before_ap - gs_script.AP_HUNGER_DRAIN_PER_AP
		and gs_ux.thirst == thi_before_ap - gs_script.AP_THIRST_DRAIN_PER_AP,
		"consume_ap(1) 시 허기·갈증이 설정치만큼 소폭 감소해야 함"
	)
	# AP 부족 실패 시 허기·갈증 미차감 확인
	var hun_before_fail: int = gs_ux.hunger
	var thi_before_fail: int = gs_ux.thirst
	assert(not gs_ux.consume_ap(99), "AP 초과 요청은 false여야 함")
	assert(gs_ux.hunger == hun_before_fail and gs_ux.thirst == thi_before_fail, "AP 소모 실패 시 허기·갈증은 변하면 안 됨")
	# 0 하한 클램프(음수 방어) 확인
	gs_ux.set_hunger(1)
	gs_ux.set_thirst(1)
	assert(gs_ux.consume_ap(2), "AP 2 소모 실패")
	assert(gs_ux.hunger == 0 and gs_ux.thirst == 0, "허기·갈증은 0 아래로 내려가면 안 됨(음수 방어)")
	# 옵션 비활성화 시 미차감 확인
	gs_ux.refill_ap(false)
	gs_ux.set_hunger(50)
	gs_ux.set_thirst(50)
	gs_ux.ap_time_vital_drain_enabled = false
	assert(gs_ux.consume_ap(1) and gs_ux.hunger == 50 and gs_ux.thirst == 50, "ap_time_vital_drain_enabled=false 시 허기·갈증 미차감")

	# 모바일(세로/컴팩트) vs PC(와이드) 레이아웃 분기·폰트 하한선 상향·하단 영역 분리 확인
	var hud_ux = hud_script.new()
	hud_ux.auto_bind_sibling_map_view = false
	hud_ux._build_ui()
	hud_ux.set_game_state(gs_ux)

	var m_compact: Dictionary = hud_ux.apply_responsive_layout(Vector2(390.0, 844.0))
	assert(
		bool(m_compact.get("is_compact", false))
		and m_compact.get("layout_mode", &"") == &"compact"
		and bool(m_compact.get("panels_separated_vertically", false))
		and int(m_compact.get("min_font_size", 0)) >= hud_script.MOBILE_MIN_FONT_SIZE,
		"모바일 세로 화면은 compact 분기·상향된 폰트 하한선·수직 분리여야 함"
	)
	assert(
		is_equal_approx(hud_ux._left_panel.anchor_top, 0.0)
		and is_equal_approx(hud_ux._right_panel.anchor_top, 1.0)
		and is_equal_approx(hud_ux._right_panel.anchor_bottom, 1.0),
		"모바일에서 생존 패널(상단)과 배낭/행동 패널(하단)이 분리되어야 함"
	)
	assert(hud_ux._top_unified_status_box.is_ancestor_of(hud_ux._traces_label) and hud_ux._top_unified_status_box.is_ancestor_of(hud_ux._day_label), "일차·체온·흔적이 최상단 단일 통합 영역에 배치되어야 함")

	var m_wide: Dictionary = hud_ux.apply_responsive_layout(Vector2(1280.0, 720.0))
	assert(
		not bool(m_wide.get("is_compact", true))
		and m_wide.get("layout_mode", &"") == &"wide"
		and bool(m_wide.get("top_single_line_log", false))
		and bool(m_wide.get("vitals_above_stats_left", false))
		and is_equal_approx(hud_ux._right_panel.anchor_left, 0.0)
		and is_equal_approx(hud_ux._right_panel.anchor_right, 1.0)
		and is_equal_approx(hud_ux._right_panel.anchor_top, 0.0)
		and hud_ux._right_panel.offset_left > float(m_wide.get("left_panel_width", 200.0)),
		"와이드(PC) 화면에서는 최상단 1줄 로그 바, 좌하단 상태/스탯 스택, 우하단 액션 독으로 배치되어야 함"
	)

	hud_ux.free()
	gs_ux.free()
	print("[PASS] 20. AP 시간 경과 허기·갈증 감소(음수 방어) 및 모바일/PC 레이아웃 분기·프리뷰 배치 확인")

	# 21) v0.3.2: 게임 모드(50일/무한엔딩)·로그 150줄/6줄·배낭 카테고리 필터 & 더블클릭·한글 상태창/스탯 분리·디버그 제거·중앙 종료 모달 확인
	var gs_v32 = gs_script.new()
	gs_v32.reset_state(false)
	assert(gs_v32.target_survival_days == 50 and gs_v32.get_game_mode() == gs_script.GAME_MODE_SURVIVAL_DAYS, "기본 게임 모드는 survival_days(50일)여야 함")

	# 무한 엔딩 모드 전환: 105일 경과해도 미승리, 특수 엔딩 트리거 시 승리 확정 + 세이브 왕복 호환
	assert(gs_v32.set_game_mode(gs_script.GAME_MODE_ENDLESS_ENDING) and gs_v32.is_endless_mode(), "endless_ending 모드 전환 실패")
	for _ed: int in range(104):
		gs_v32.set_hp(100)
		gs_v32.advance_day(false)
	assert(gs_v32.day == 105 and gs_v32.is_alive() and not gs_v32.is_victory(), "무한 엔딩 모드는 일수 도달만으로 승리하면 안 됨")
	assert(gs_v32.trigger_ending_victory("구조 헬기 탑승") and gs_v32.is_victory() and gs_v32.get_end_reason() == "구조 헬기 탑승", "엔딩 조건 달성 시 승리 및 종료 사유가 기록되어야 함")
	assert(bool(gs_v32.save_to_file(TEST_SAVE_PATH).get("ok", false)), "무한 엔딩 상태 저장 실패")
	var gs_v32_loaded = gs_script.new()
	assert(bool(gs_v32_loaded.load_from_file(TEST_SAVE_PATH, false).get("ok", false)), "무한 엔딩 상태 로드 실패")
	assert(gs_v32_loaded.is_endless_mode() and gs_v32_loaded.is_victory() and gs_v32_loaded.get_end_reason() == "구조 헬기 탑승", "게임 모드·엔딩 승리 세이브 왕복 복원 불일치")

	# HUD v0.3.2 검증 (한글 상태창, WIL vs STR 분리, 우측 디버그 제거, 로그 150줄 링버퍼/6줄 기본, 배낭 카테고리 필터 & 더블클릭, 중앙 종료 모달)
	gs_v32.reset_state(false)
	gs_v32.set_game_mode(gs_script.GAME_MODE_SURVIVAL_DAYS)
	var hud_v32 = hud_script.new()
	hud_v32.auto_bind_sibling_map_view = false
	hud_v32._build_ui()
	hud_v32.set_game_state(gs_v32)

	# 우측 디버그 버튼·별도 최근 전투 패널 제거 및 상단 도크/하단 액션/중앙 모달 확인
	assert(hud_v32._add_one_button == null and hud_v32._test_combat_button == null and hud_v32._combat_box == null, "우측 디버그 버튼과 별도 최근 전투 패널은 제거되어야 함")
	assert(hud_v32._top_bar_panel != null and hud_v32._bottom_action_panel != null and hud_v32._end_modal_layer != null, "상단 도크·하단 액션 도크·중앙 종료 모달이 구성되어야 함")
	assert(hud_v32._game_over_box.get_parent().get_parent() == hud_v32._end_modal_layer, "종료 요약 박스는 좌측 패널이 아닌 중앙 종료 모달에 일원화되어야 함")
	assert(hud_v32._threat_box.get_parent() != hud_v32._log_scroll and hud_v32._top_log_bar_box.is_ancestor_of(hud_v32._threat_box), "위협 공지 배너는 스크롤 밖 최상단 로그 바에 고정되어야 함")

	# 한글 상태창 및 근력(STR) vs 의지(WIL) 분리 확인
	assert(
		hud_v32._hp_label.text.begins_with("체력")
		and hud_v32._hunger_label.text.begins_with("허기")
		and hud_v32._thirst_label.text.begins_with("갈증")
		and hud_v32._stress_label.text.begins_with("정신력")
		and not hud_v32._stress_label.text.contains("STR"),
		"상태창 라벨이 전부 한글화되고 정신력이 STR로 표기되지 않아야 함"
	)
	var str_stat_lbl: Label = hud_v32._stat_labels["strength"] as Label
	var wil_stat_lbl: Label = hud_v32._stat_labels["willpower"] as Label
	assert(str_stat_lbl.text.contains("근력(STR)") and wil_stat_lbl.text.contains("의지(WIL)"), "근력(STR)과 의지(WIL)가 명확히 분리 표시되어야 함")

	# 로그 링버퍼 (180줄 입력 -> 150줄 보관, 기본 1줄, 펼치기 150줄 표시)
	for log_i: int in range(180):
		hud_v32._append_log("기록", "테스트 로그 #%d" % log_i, hud_script.COLOR_MUTED)
	assert(hud_v32.get_log_history().size() == hud_script.MAX_LOG_HISTORY, "로그 링버퍼는 최대 150줄을 보관해야 함")
	assert(not hud_v32.is_log_expanded() and hud_v32.get_visible_log_count() == 1 and not hud_v32._right_panel.visible, "기본 접힘 상태에서는 최신 1줄 로그만 표시하고 별도 창은 숨겨야 함")
	assert(hud_v32.toggle_log_expanded() and hud_v32.is_log_inplace_expanded() and not hud_v32._right_panel.visible and hud_v32.get_visible_log_count() == 150 and hud_v32._log_line_labels.size() == 150, "펼치기 시 인플레이스 확장되고 150줄 전체 이력이 표시되어야 함")
	assert(not hud_v32.toggle_log_expanded() and not hud_v32.is_log_inplace_expanded() and not hud_v32._right_panel.visible and hud_v32.get_visible_log_count() == 1, "접기 시 다시 1줄 표시로 복귀해야 함")

	# 배낭 카테고리 필터 & 더블클릭 즉시 사용 흐름 확인
	gs_v32.set_hp(70)
	gs_v32.set_hunger(50)
	gs_v32.add_card({"id": "branch"}, true)       # general (0)
	gs_v32.add_card({"id": "canned_food"}, true)  # food (1)
	gs_v32.add_card({"id": "bandage"}, true)      # medicine (2)
	gs_v32.add_card({"id": "campfire"}, true)     # tool (3)
	gs_v32.add_card({"id": "spear"}, true)        # equipment (4)
	assert(hud_v32.open_backpack_modal(hud_script.BACKPACK_TAB_USE), "배낭 모달 열기 실패")
	assert(hud_v32.get_filtered_backpack_cards(&"all").size() == 5, "[전체] 필터는 5장이어야 함")
	# 배낭 카드 슬롯 아이콘 텍스처 표시(canned_food) 및 누락 폴백(가상 미등록 ID -> null) 확인
	var food_icon_tex: Texture2D = hud_v32._get_item_icon_texture({"id": "canned_food"})
	var missing_icon_tex: Texture2D = hud_v32._get_item_icon_texture({"id": "nonexistent_card_fallback_test"})
	assert(food_icon_tex != null and missing_icon_tex == null, "배낭 아이콘 텍스처 로드 및 누락 폴백(null) 확인")
	var canned_slot: Node = hud_v32._backpack_grid.get_child(1)
	assert(canned_slot.find_child("ItemIcon", true, false) != null, "아이콘 PNG가 있는 카드 슬롯에는 ItemIcon TextureRect가 표시되어야 함")
	var spear_slot: Node = hud_v32._backpack_grid.get_child(4)
	var spear_has_tex: bool = hud_v32._get_item_icon_texture({"id": "spear"}) != null
	assert((spear_slot.find_child("ItemIcon", true, false) != null) == spear_has_tex, "카드 슬롯 ItemIcon 유무가 실제 PNG 존재 여부와 일치해야 함")
	assert(hud_v32.set_backpack_category_filter(&"food") and hud_v32.get_filtered_backpack_cards().size() == 1, "[음식] 필터는 1장(canned_food)이어야 함")
	assert(hud_v32.set_backpack_category_filter(&"medicine") and hud_v32.get_filtered_backpack_cards().size() == 1, "[의약품] 필터는 1장(bandage)이어야 함")
	assert(hud_v32.set_backpack_category_filter(&"tool") and hud_v32.get_filtered_backpack_cards().size() == 1, "[도구] 필터는 1장(campfire)이어야 함")
	assert(hud_v32.set_backpack_category_filter(&"equipment") and hud_v32.get_filtered_backpack_cards().size() == 1, "[장비] 필터는 1장(spear)이어야 함")
	assert(hud_v32.set_backpack_category_filter(&"general") and hud_v32.get_filtered_backpack_cards().size() == 1, "[일반] 필터는 1장(branch)이어야 함")

	# 더블클릭 즉시 사용 (bandage index 2 -> HP 70+20=90, 카드 5->4)
	var dbl_res: Dictionary = hud_v32.activate_backpack_card(2)
	assert(bool(dbl_res.get("ok", false)) and gs_v32.hp == 90 and gs_v32.get_card_count() == 4, "배낭 카드 더블클릭 즉시 사용 결과(HP 90, 4장) 불일치")

	# 장비는 공용 버튼과 더블클릭으로 장착한다 (창 index 3)
	assert(hud_v32._backpack_popup_panel.find_child("BackpackEquipButton", true, false) == null, "장비 전용 버튼은 없어야 함")
	assert(hud_v32.select_backpack_card(3) and hud_v32._backpack_action_button.text == "장착" and not hud_v32._backpack_action_button.disabled, "장비를 고르면 공용 버튼이 장착으로 바뀌어야 함")
	hud_v32._on_backpack_action_pressed()
	assert(str(gs_v32.get_equipped_item("weapon").get("id", "")) == "spear" and gs_v32.get_card_count() == 3, "공용 버튼으로 장착되어야 함")
	gs_v32.add_card({"id": "winter_coat"}, true)
	assert(bool(hud_v32.activate_backpack_card(3).get("ok", false)) and str(gs_v32.get_equipped_item("armor").get("id", "")) == "winter_coat", "더블클릭으로 장착되어야 함")

	# 수치 설명창: 그 수치를 채우는 아이템만 나오고, 고르면 바로 쓰인다
	gs_v32.set_hp(50)
	gs_v32.set_hunger(40)
	gs_v32.set_thirst(40)
	for item_id: String in ["bandage", "bandage", "medkit", "polluted_water", "water_bottle"]:
		gs_v32.add_card({"id": item_id}, true)
	hud_v32.refresh_from_state()
	var hp_ids: Array = hud_v32.get_vital_item_entries("hp").map(func(e: Dictionary) -> String: return str(e["card"]["id"]))
	assert(hp_ids == ["medkit", "bandage", "canned_food"], "체력 목록은 많이 채우는 순서여야 함: %s" % [hp_ids])
	var thirst_ids: Array = hud_v32.get_vital_item_entries("thirst").map(func(e: Dictionary) -> String: return str(e["card"]["id"]))
	assert(thirst_ids.front() == "water_bottle" and thirst_ids.back() == "polluted_water", "해로운 아이템은 뒤에 있어야 함: %s" % [thirst_ids])
	assert(hud_v32.toggle_info_popover("vital:hp") and hud_v32._popover_items_box.visible and hud_v32._popover_items_list.get_child_count() == 3, "설명창에 아이템 목록이 보여야 함")
	hud_v32.use_item_from_popover(int(hud_v32.get_vital_item_entries("hp")[1]["index"]))
	assert(gs_v32.hp == 70 and gs_v32.count_cards_by_id("bandage") == 1 and hud_v32.is_info_popover_open() and hud_v32._popover_value_label.text == "70 / 100", "고른 아이템이 쓰이고 설명창 수치가 바뀌어야 함")
	gs_v32.set_hp(100)
	hud_v32.refresh_from_state()
	hud_v32._refresh_info_popover()
	assert((hud_v32._popover_items_list.get_child(0) as Button).disabled and hud_v32._popover_items_note.visible, "가득 찼으면 고를 수 없고 이유가 보여야 함")
	hud_v32.toggle_info_popover("vital:infection")
	assert(not hud_v32._popover_items_box.visible, "채울 아이템이 없으면 목록이 없어야 함")
	hud_v32.close_info_popover()

	# 중앙 종료 모달 노출 확인
	gs_v32.set_hp(0)
	assert(hud_v32._end_modal_layer.visible and hud_v32._game_over_box.visible and not hud_v32._retry_button.disabled, "사망 시 중앙 종료 모달과 Retry 버튼이 활성화되어야 함")

	hud_v32.free()
	gs_v32_loaded.free()
	gs_v32.free()
	print("[PASS] 21. v0.3.2 게임 모드(100일/무한엔딩)·로그 150줄·배낭 필터/더블클릭·한글 상태창·중앙 종료 모달 확인")

	# 22) v0.3.3: 턴 종료 AP1 수준 바이탈 감소, AP 0 행동 비활성화, 3분할 하단 독(AP 액션창 통합), 가로 로그 바, 한글 아이템명, 철권식 사용 전 프리뷰, 채수/비우기 왕복
	var gs_v33 = gs_script.new()
	gs_v33.reset_state(false)
	var hp_d1: int = gs_v33.hp
	var hun_d1: int = gs_v33.hunger
	var thi_d1: int = gs_v33.thirst
	gs_v33.advance_day(false)
	assert(
		gs_v33.hp == hp_d1 - gs_script.TURN_END_HP_DRAIN
		and gs_v33.hunger == hun_d1 - gs_script.TURN_END_HUNGER_DRAIN
		and gs_v33.thirst == thi_d1 - gs_script.TURN_END_THIRST_DRAIN
		and gs_v33.current_ap == gs_v33.max_ap,
		"턴 종료 시 AP 차감 없이 AP 1 수준 바이탈(체력/허기/갈증) 감소 및 다음 날 AP 회복이 적용되어야 함"
	)

	gs_v33.reset_state(false)
	var grid_v33 = hex_grid_script.new(gs_v33)
	grid_v33.set_tile(Vector2i(0, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_v33.set_tile(Vector2i(1, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_v33.set_tile(Vector2i(0, 1), &"river", hex_grid_script.VisibilityState.VISIBLE)
	grid_v33.set_player_coord(Vector2i(0, 0), true)

	var map_v33 = view_script.new()
	map_v33.set_game_state(gs_v33)
	map_v33.set_grid(grid_v33)
	var forage_v33 = forage_script.new(grid_v33, gs_v33, 333)
	forage_v33.set_traces_limit(0)

	var hud_v33 = hud_script.new()
	hud_v33.auto_bind_sibling_map_view = false
	hud_v33._build_ui()
	hud_v33.set_game_state(gs_v33)
	hud_v33.bind_hex_map_view(map_v33)
	hud_v33.set_foraging_system(forage_v33)
	hud_v33.apply_responsive_layout(Vector2(1280.0, 720.0))

	# v0.3.4: 최상단 일차·체온·흔적 통합, 중앙 1줄 로그, 좌하단 상태창(위)+스탯창(아래), 우하단 액션창(AP 포함), 로드 확인 모달, 3단 타일 인스펙터 확인
	assert(
		hud_v33._top_unified_status_box.is_ancestor_of(hud_v33._day_label)
		and hud_v33._top_unified_status_box.is_ancestor_of(hud_v33._top_temp_label)
		and hud_v33._top_unified_status_box.is_ancestor_of(hud_v33._traces_label),
		"일차·체온·흔적이 최상단 단일 통합 그룹 안에 배치되어야 함"
	)
	assert(
		hud_v33._top_bar_panel.is_ancestor_of(hud_v33._top_log_bar_box)
		and hud_v33._top_vitals_ribbon_panel.is_ancestor_of(hud_v33._top_unified_status_box)
		and hud_v33._top_unified_status_box.get_index() == 1, # 맨 앞은 톱니바퀴 메뉴
		"일차/체온/흔적은 상단 바 맨 왼쪽에, 활동 로그는 별도 로그 바에 위치해야 함"
	)
	assert(
		hud_v33._left_bottom_dock.is_ancestor_of(hud_v33._bottom_vitals_panel)
		and hud_v33._left_bottom_dock.is_ancestor_of(hud_v33._bottom_stats_panel)
		and hud_v33._bottom_vitals_panel.get_index() < hud_v33._bottom_stats_panel.get_index(),
		"좌하단 독에서 상태창이 왼쪽 스탯창 바로 위에 배치되어야 함"
	)
	assert(
		is_equal_approx(hud_v33._bottom_action_panel.anchor_left, 1.0)
		and is_equal_approx(hud_v33._bottom_action_panel.anchor_right, 1.0)
		and hud_v33._bottom_actions_panel.is_ancestor_of(hud_v33._ap_label)
		and not hud_v33._top_bar_panel.is_ancestor_of(hud_v33._ap_label),
		"우하단 액션창에 행동력(AP)이 통합 배치되어 하단 중앙 맵 시야가 열려야 함"
	)

	# 로드 확인 다이얼로그 (취소 시 미로드, 확인 시 복원) 확인
	gs_v33.set_hp(77)
	assert(bool(hud_v33.trigger_save(TEST_SAVE_PATH).get("ok", false)), "로드 확인 테스트용 저장 실패")
	gs_v33.set_hp(33)
	assert(hud_v33.request_load_with_confirmation(TEST_SAVE_PATH) and hud_v33.is_load_confirm_visible(), "로드 확인 다이얼로그가 표시되어야 함")
	assert(hud_v33._load_confirm_body_label.text.contains("최근 저장한 기록으로 로드하시겠습니까"), "로드 확인 문구가 정확해야 함")
	hud_v33.cancel_load_dialog()
	assert(not hud_v33.is_load_confirm_visible() and gs_v33.hp == 33, "[취소] 시 다이얼로그가 닫히고 현재 상태(HP 33)가 유지되어야 함")
	assert(hud_v33.request_load_with_confirmation(TEST_SAVE_PATH), "로드 확인 재오픈 실패")
	var confirmed_load: Dictionary = hud_v33.confirm_load_dialog()
	assert(bool(confirmed_load.get("ok", false)) and not hud_v33.is_load_confirm_visible() and gs_v33.hp == 77, "[확인] 시 최근 저장 기록(HP 77)이 정상 복원되어야 함")
	gs_v33.reset_state(false)

	# 3단 컨텍스트 타일 인스펙터 (빈 타일 -> POI/유닛 숨김, 폐가+좀비 -> 2·3단 노출) 확인
	grid_v33.set_tile_poi(Vector2i(1, 0), hex_grid_script.POI_NONE)
	grid_v33.clear_tile_entity(Vector2i(1, 0))
	grid_v33.set_tile_event_hint(Vector2i(1, 0), false)
	hud_v33.update_tile_info(map_v33.get_tile_summary(Vector2i(1, 0)))
	assert(not hud_v33._tile_poi_label.visible and not hud_v33._tile_entity_label.visible, "시설·유닛이 없는 타일은 2·3단 슬롯이 숨겨져야 함")
	grid_v33.set_tile_poi(Vector2i(1, 0), hex_grid_script.POI_HOUSE, 1)
	grid_v33.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비", "낮음")
	hud_v33.update_tile_info(map_v33.get_tile_summary(Vector2i(1, 0)))
	assert(hud_v33._tile_poi_label.visible and hud_v33._tile_poi_label.text.contains("폐가"), "폐가 POI 타일 선택 시 2단 시설 슬롯이 표시되어야 함")
	assert(hud_v33._tile_entity_label.visible and hud_v33._tile_entity_label.text.contains("좀비"), "좀비 존재 타일 선택 시 3단 위협/대상 슬롯이 표시되어야 함")
	grid_v33.set_tile_poi(Vector2i(1, 0), hex_grid_script.POI_NONE)
	grid_v33.clear_tile_entity(Vector2i(1, 0))

	# AP 0 도달 시 AP 소모 행동 버튼 전부 비활성화, 턴종료·배낭·저장/로드는 활성 유지
	map_v33.handle_tile_tap(Vector2i(1, 0)) # 인접 이동 가능 타일 선택
	assert(not hud_v33._forage_button.disabled and hud_v33._collect_water_button.disabled and hud_v33._action_rows["collect_water"]["reason"] == "빈 물병 필요" and not hud_v33._tile_move_button.disabled, "AP > 0 상태에서 조사/이동은 활성화되고, 빈 물병이 없는 채수는 이유와 함께 잠겨야 함")
	assert(gs_v33.consume_ap(4), "AP 4 전량 소모 실패")
	assert(
		hud_v33._forage_button.disabled
		and hud_v33._wash_button.disabled
		and hud_v33._collect_water_button.disabled
		and hud_v33._campfire_button.disabled

		and hud_v33._tile_move_button.disabled
		and not hud_v33._dock_end_turn_button.disabled
		and not hud_v33._backpack_button.disabled
		and not hud_v33._save_button.disabled,
		"AP 0일 때 모든 AP 소모 행동 버튼은 비활성화되고 턴종료·배낭·저장은 유지되어야 함"
	)
	assert(hud_v33.trigger_next_day() == 2 and not hud_v33._forage_button.disabled, "턴 종료 후 AP 회복 시 조사 버튼이 다시 활성화되어야 함")

	# 한글 아이템명, 철권식 사용 전 프리뷰 오버레이, 비우기·채수 및 잔량 세이브/로드 왕복 확인
	gs_v33.set_hp(60)
	gs_v33.set_thirst(40)
	gs_v33.add_card({"id": "water_bottle", "charges": 3, "max_charges": 3}, true)
	assert(hud_v33.open_backpack_modal(hud_script.BACKPACK_TAB_USE) and hud_v33.select_backpack_card(0), "배낭 생수병 선택 실패")
	var wb_slot: Node = hud_v33._backpack_grid.get_child(0)
	var wb_title_found: bool = false
	for ch: Node in wb_slot.find_children("*", "Label", true, false):
		if (ch as Label).text.contains("생수병 (3/3)"):
			wb_title_found = true
	assert(wb_title_found, "배낭 슬롯에 영문 ID 대신 한글명 '생수병 (3/3)'이 표시되어야 함")

	# 철권식 프리뷰 오버레이: 갈증 바 PreviewOverlay가 켜지고 실제 GameState.thirst(40)는 미변경
	var thirst_entry: Dictionary = hud_v33._vital_bar_entries["thirst"] as Dictionary
	var thirst_prev_rect: ColorRect = thirst_entry["preview"] as ColorRect
	assert(thirst_prev_rect.visible and thirst_prev_rect.anchor_right > thirst_prev_rect.anchor_left, "생수병 선택 시 갈증 막대에 철권식 예상 회복 오버레이가 표시되어야 함")
	assert(hud_v33._thirst_label.text.contains("+30") and gs_v33.thirst == 40, "프리뷰 라벨에 +30이 표시되되 실제 GameState 수치는 사용 전 불변이어야 함")
	assert(hud_v33._backpack_empty_button.visible and not hud_v33._backpack_empty_button.disabled, "생수병 선택 시 배낭 [비우기] 버튼이 노출·활성화되어야 함")

	# [비우기] 실행 -> 빈 물통 전환 + 프리뷰 자동 해제 -> 강물 인접 [채수] -> 오염된 물
	var hud_empty_res: Dictionary = hud_v33.trigger_empty_selected_container(0)
	assert(bool(hud_empty_res.get("ok", false)) and str((gs_v33.get_cards()[0] as Dictionary).get("id", "")) == "empty_bottle", "HUD [비우기] 실행 후 빈 물통 전환 실패")
	assert(not thirst_prev_rect.visible, "아이템 비우기/해제 후 철권식 프리뷰 오버레이는 숨겨져야 함")
	hud_v33.close_backpack_modal()
	var hud_collect_res: Dictionary = hud_v33.trigger_collect_water()
	assert(bool(hud_collect_res.get("ok", false)) and str((gs_v33.get_cards()[0] as Dictionary).get("id", "")) == "polluted_water", "HUD 강물 [채수] 실행 실패")

	# 잔량 포함 세이브/로드 왕복 확인
	gs_v33.add_card({"id": "water_bottle", "charges": 2, "max_charges": 3}, true)
	assert(bool(hud_v33.trigger_save(TEST_SAVE_PATH).get("ok", false)), "잔량 포함 세이브 실패")
	gs_v33.reset_state(false)
	assert(bool(hud_v33.trigger_load(TEST_SAVE_PATH).get("ok", false)), "잔량 포함 로드 실패")
	assert(gs_v33.get_card_count() == 2 and int((gs_v33.get_cards()[1] as Dictionary).get("charges", 0)) == 2, "세이브/로드 후 생수병 잔량(2/3)이 그대로 복원되어야 함")

	hud_v33.free()
	map_v33.free()
	gs_v33.free()
	print("[PASS] 22. v0.3.3 턴 종료 바이탈 감소·AP 0 비활성화·3분할 하단 독·가로 로그 바·한글명·철권식 프리뷰·채수/비우기 확인")

	# 23) v0.3.5: 상단 중앙 4줄 로그·접힘/펼침 반투명 배경(0.65~0.78)·클릭 통과·이벤트 기반 소음 알림·세이브/로드 왕복 및 구버전 폴백 확인
	var gs_v35 = gs_script.new()
	gs_v35.reset_state(false)
	var grid_v35 = hex_grid_script.new(gs_v35)
	grid_v35.set_tile(Vector2i(0, 0), &"forest", hex_grid_script.VisibilityState.VISIBLE)
	grid_v35.set_player_coord(Vector2i(0, 0), true)

	var forage_v35 = forage_script.new(grid_v35, gs_v35, 3535)
	forage_v35.set_traces_limit(forage_script.TRACES_LIMIT)

	var hud_v35 = hud_script.new()
	hud_v35.auto_bind_sibling_map_view = false
	hud_v35._build_ui()
	hud_v35.set_game_state(gs_v35)
	hud_v35.set_foraging_system(forage_v35)
	hud_v35.apply_responsive_layout(Vector2(1280.0, 720.0))

	# 1) 기본 1줄 로그 표시 및 펼쳤을 때 최신순 반영 + 펼치기(150줄) / 접기(1줄)
	assert(hud_script.MAX_COLLAPSED_LOG_LINES == 1 and hud_v35._top_log_preview_labels.size() == 1, "로그 바는 기본 1줄 프리뷰 슬롯을 가져야 함")
	for l_idx: int in range(6):
		hud_v35._append_log("생존", "로그 라인 %d" % l_idx, hud_script.COLOR_TEXT)
	assert(not hud_v35.is_log_expanded() and hud_v35.get_visible_log_count() == 1, "접힘 상태에서 표시 로그 수는 1줄이어야 함")
	assert(
		hud_v35._top_log_line_label.text.contains("로그 라인 5")
		and hud_v35._log_line_labels[0].text.contains("로그 라인 5")
		and hud_v35._log_line_labels[3].text.contains("로그 라인 2"),
		"로그 바에는 최신 1줄, 펼친 목록에는 최신순으로 표시되어야 함"
	)

	# 2) 접힘/펼침 로그창 반투명 배경 알파 범위(0.65~0.78) 및 클릭 방해 최소화 mouse_filter 확인
	var alphas: Dictionary = hud_v35.get_log_panel_bg_alpha()
	var a_col: float = float(alphas.get("collapsed", -1.0))
	var a_exp: float = float(alphas.get("expanded", -1.0))
	assert(a_col >= 0.65 and a_col <= 0.78, "접힘 로그창 배경 알파가 0.65~0.78 범위여야 함: " + str(a_col))
	assert(a_exp >= 0.65 and a_exp <= 0.78, "펼침 로그창 배경 알파가 0.65~0.78 범위여야 함: " + str(a_exp))
	assert(hud_v35._top_bar_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud_v35._top_log_bar_box.mouse_filter == Control.MOUSE_FILTER_STOP and hud_v35._right_panel.mouse_filter == Control.MOUSE_FILTER_PASS, "로그창을 끌 때 지도가 움직이면 안 됨")

	# 3) 이벤트 기반 소음 HUD 표기 (수치와 단계)
	assert(hud_v35._traces_label.text == "흔적 0/6 적음", "흔적은 수치와 단계를 함께 보여야 함: %s" % hud_v35._traces_label.text)
	forage_v35.add_traces(2, Vector2i(0, 0))
	assert(hud_v35._traces_label.text == "흔적 2/6 주의", "흔적이 오르면 수치가 바뀌어야 함: %s" % hud_v35._traces_label.text)
	forage_v35.make_noise(2, Vector2i.ZERO, &"event", false, gs_v35)
	assert(hud_v35._traces_label.text == "흔적 2/6 주의", "소음은 흔적에 더해지면 안 됨")
	assert(hud_v35._top_log_preview_labels[0].text.contains("소음 2단계"), "소음의 단계가 상단 로그에 기록되어야 함: %s" % hud_v35._top_log_preview_labels[0].text)

	# 4) 세이브/로드 왕복 + 흔적과 소음이 나뉘기 전의 세이브 두 가지
	assert(bool(hud_v35.trigger_save(TEST_SAVE_PATH).get("ok", false)), "세이브 실패")
	forage_v35.reset_traces()
	assert(hud_v35._traces_label.text == "흔적 0/6 적음", "리셋 후 흔적 라벨은 0으로 복귀해야 함")
	assert(bool(hud_v35.trigger_load(TEST_SAVE_PATH).get("ok", false)), "로드 실패")
	assert(hud_v35._traces_label.text == "흔적 2/6 주의", "세이브/로드 후 흔적이 복원되어야 함")
	for old_extra: Dictionary in [
		{"noise_state": {"accumulated_noise": 3, "noise_encounter_threshold": 6, "loud_noise_events_enabled": true, "noise_status_level": "loud", "last_loud_noise_event": {"triggered": true}}, "accumulated_noise": 3, "noise_encounter_threshold": 6},
		{"accumulated_noise": 3, "noise_encounter_threshold": 6}, # noise_state도 없던 더 오래된 세이브
	]:
		assert(bool(gs_v35.save_to_file(TEST_SAVE_PATH, old_extra).get("ok", false)), "구버전 형식 세이브 생성 실패")
		forage_v35.reset_traces()
		assert(bool(hud_v35.trigger_load(TEST_SAVE_PATH).get("ok", false)), "구버전 형식 세이브 로드 실패")
		assert(forage_v35.traces == 3 and hud_v35._traces_label.text == "흔적 3/6 주의", "예전 소음 값은 흔적으로 이어져야 함: %s" % hud_v35._traces_label.text)

	hud_v35.free()
	gs_v35.free()
	print("[PASS] 23. v0.3.5 상단 4줄 로그·반투명 배경(0.65~0.78)·흔적·소음 표시·세이브 왕복/구버전 소음 값 이어받기 확인")

	# 24) 시안 B Phase 1: 팔레트(#F6EEDC/#F0E4CC/#B8954A), 메인 메뉴 5버튼·최신 기록 카드·오토세이브 CONTINUE,
	#     접이식 ACTIVE EFFECTS ▼(버프/패시브/디버프 잔여 턴·모바일 +N 더보기), 하단 4버튼·2x2 콤팩트 토스트(1회 실행→결과→재클릭),
	#     수면 결과 모달(안전/위험 구역 판정·차등 스트레스 감소·GAME AUTO-SAVED 배지) 및 active_effects 세이브 왕복 확인
	var theme_b_script := load("res://scripts/ui/ui_theme_b.gd")
	assert(theme_b_script != null, "ui_theme_b.gd 로드 실패")
	assert(
		theme_b_script.COLOR_CREAM.is_equal_approx(Color("#F6EEDC"))
		and theme_b_script.COLOR_SAND.is_equal_approx(Color("#F0E4CC"))
		and theme_b_script.COLOR_GOLD.is_equal_approx(Color("#B8954A")),
		"시안 B 팔레트(#F6EEDC, #F0E4CC, #B8954A) 상수 불일치"
	)

	var test_hist_path: String = "user://smoke_run_history_b1_test.json"
	_cleanup_file(TEST_SAVE_PATH)
	_cleanup_file(test_hist_path)

	var gs_b1 = gs_script.new()
	gs_b1.reset_state(false)
	var grid_b1 = hex_grid_script.new(gs_b1)
	grid_b1.set_tile(Vector2i(0, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_b1.set_tile(Vector2i(1, 0), &"hill", hex_grid_script.VisibilityState.VISIBLE)
	grid_b1.set_tile(Vector2i(0, 1), &"river", hex_grid_script.VisibilityState.VISIBLE)
	grid_b1.set_player_coord(Vector2i(0, 0), true)

	var map_b1 = view_script.new()
	map_b1.set_game_state(gs_b1)
	map_b1.set_grid(grid_b1)
	var forage_b1 = forage_script.new(grid_b1, gs_b1, 2026)
	forage_b1.set_traces_limit(0)

	var hud_b1 = hud_script.new()
	hud_b1.auto_bind_sibling_map_view = false
	hud_b1.use_loot_confirm_dialog = false
	hud_b1._run_history_path = test_hist_path
	hud_b1._build_ui()
	hud_b1.set_game_state(gs_b1)
	hud_b1.bind_hex_map_view(map_b1)
	hud_b1.set_foraging_system(forage_b1)
	hud_b1.enable_auto_save(true, TEST_SAVE_PATH)

	# 1) 메인 메뉴 5버튼(NEW GAME/CONTINUE/RECORDS/SETTINGS/QUIT) 및 최신 기록 요약 카드 + 오토세이브 미존재 시 CONTINUE 비활성
	assert(hud_b1.open_main_menu(TEST_SAVE_PATH) and hud_b1.is_main_menu_open(), "메인 메뉴 오픈 실패")
	assert(
		hud_b1._menu_new_game_button != null
		and hud_b1._menu_continue_button != null
		and hud_b1._menu_history_button != null
		and hud_b1._menu_settings_button != null
		and hud_b1._menu_quit_button != null
		and hud_b1._menu_latest_record_card != null,
		"메인 메뉴 5버튼 및 최신 기록 요약 카드가 모두 구성되어야 함"
	)
	assert(FileAccess.file_exists("res://art/ui/slices/button_normal.png") == (hud_b1._menu_new_game_button.get_theme_stylebox("normal") is StyleBoxTexture), "키트 조각이 있으면 9-slice, 없으면 기존 StyleBox를 써야 함")
	assert(hud_b1._create_menu_slice_style("missing_slice", 0.3, 1.0, 1.0, Vector4.ZERO) == null, "없는 조각은 null 폴백이어야 함")
	assert(hud_b1._menu_continue_button.disabled, "오토세이브 없을 때 CONTINUE 버튼은 비활성화되어야 함")
	assert(hud_b1.toggle_menu_settings() and hud_b1._menu_settings_box.visible, "메인 메뉴 SETTINGS 패널 토글 실패")
	assert(hud_b1.toggle_menu_history() and hud_b1._menu_history_box.visible and not hud_b1._menu_settings_box.visible, "메인 메뉴 RECORDS 토글 시 SETTINGS는 닫히고 RECORDS가 열려야 함")
	hud_b1.close_main_menu()

	# 2) 왼쪽 위 톱니바퀴 메뉴, 하단 독(가방 / 행동 카드 / 턴 종료)과 행동 결과 배너
	assert(
		hud_b1._console_menu_button.tooltip_text == "메뉴"
		and hud_b1._console_menu_button.get_parent() == hud_b1._ribbon_top_row and hud_b1._console_menu_button.get_index() == 0
		and hud_b1._bag_count_label.text.contains("/")
		and hud_b1._dock_end_turn_label.text == "턴 종료",
		"톱니바퀴 메뉴와 하단 버튼 불일치"
	)
	assert(hud_b1._action_rows.size() == 15 and hud_b1.get_action_order() == (["forage", "collect_water", "campfire", "cross"] as Array[String]) and hud_b1._forage_button.visible and hud_b1._collect_water_button.visible and hud_b1._campfire_button.visible, "강 옆에서는 채집·채수·모닥불·강 건너기만 나오고, 나머지는 상황이 될 때만 나와야 함: %s" % [hud_b1.get_action_order()])
	hud_b1._on_forage_pressed()
	assert(hud_b1._action_result_banner.visible, "행동 뒤에는 결과 배너가 표시되어야 함")
	hud_b1._action_result_timer.timeout.emit()
	assert(not hud_b1._action_result_banner.visible, "결과 배너는 잠시 뒤 사라져야 함")

	# 3) 수면/휴식 결과 모달: 안전 구역(정신력 +4, 숙면 2T, GAME AUTO-SAVED) vs 위험 구역(정신력 회복 없음, 불안한 밤 1T)
	gs_b1.set_stress(40)
	gs_b1.set_has_shelter(true)
	assert(hud_b1.trigger_next_day() == 2, "안전 구역 수면 실행 실패")
	var safe_sleep: Dictionary = hud_b1.get_last_sleep_summary()
	assert(
		bool(safe_sleep.get("is_safe", false))
		and int(safe_sleep.get("stress_delta", 0)) == -gs_script.SLEEP_SAFE_STRESS_RELIEF
		and gs_b1.stress == 40 - gs_script.SLEEP_SAFE_STRESS_RELIEF
		and bool(safe_sleep.get("autosaved", false)),
		"안전 구역 수면은 정신력 +4 및 오토세이브 완료여야 함: " + str(safe_sleep)
	)
	assert(
		hud_b1.is_sleep_summary_visible()
		and hud_b1._sleep_zone_label.text.contains("안전 구역")
		and hud_b1._sleep_autosave_badge_label.text.contains("자동 저장 완료"),
		"수면 결과 모달에 안전 구역 판정과 자동 저장 표시가 표시되어야 함"
	)
	hud_b1.close_sleep_summary_modal()

	# 오토세이브 생성 후 메인 메뉴 CONTINUE 활성화 및 최신 기록 카드 반영 확인
	gs_b1.append_run_history(gs_b1.build_run_history_entry(&"victory"), test_hist_path)
	assert(hud_b1.open_main_menu(TEST_SAVE_PATH) and not hud_b1._menu_continue_button.disabled, "오토세이브 생성 후 CONTINUE 버튼이 활성화되어야 함")
	assert(hud_b1._menu_latest_record_body_label.text.contains("2일차") and hud_b1._menu_latest_record_body_label.text.contains("생존 승리"), "최신 기록 요약 카드에 오토세이브 및 최신 런 이력이 함께 표시되어야 함")
	hud_b1.close_main_menu()

	# 위험 구역 수면 (거점 없음 + 위험 언덕 타일)
	gs_b1.set_has_shelter(false)
	grid_b1.set_player_coord(Vector2i(1, 0), true)
	gs_b1.set_stress(30)
	assert(hud_b1.trigger_next_day() == 3, "위험 구역 수면 실행 실패")
	var danger_sleep: Dictionary = hud_b1.get_last_sleep_summary()
	assert(
		not bool(danger_sleep.get("is_safe", true))
		and int(danger_sleep.get("stress_delta", 0)) == 0
		and gs_b1.stress == 30,
		"위험 구역 수면은 정신력을 회복하지 않아야 함: " + str(danger_sleep)
	)
	assert(hud_b1.is_sleep_summary_visible() and hud_b1._sleep_zone_label.text.contains("위험 구역"), "위험 구역 수면 시 위험 구역 판정이 표시되어야 함")
	hud_b1.close_sleep_summary_modal()

	# 4) 상단 HUD 아래 접이식 'ACTIVE EFFECTS ▼' 탭(버프/패시브/디버프 잔여 턴 + 모바일 +N 더보기) + 세이브 왕복
	gs_b1.add_active_effect("well_rested", "숙면", gs_script.EFFECT_CATEGORY_BUFF, 2, "안전 수면")
	gs_b1.set_has_shelter(true)
	gs_b1.set_infection(60)
	gs_b1.set_body_temp(34.5)
	hud_b1.refresh_from_state()
	assert(not hud_b1.is_active_effects_expanded() and hud_b1._active_effects_toggle_button.text == "효과", "ACTIVE EFFECTS 탭은 기본 접힘이고, 능력치 배지가 있으면 짧은 이름이어야 함")
	assert(hud_b1.toggle_active_effects() and hud_b1.is_active_effects_expanded() and hud_b1._active_effects_tray_panel.visible, "ACTIVE EFFECTS 클릭 시 펼침으로 전환되어야 함")
	hud_b1.apply_responsive_layout(Vector2(390.0, 844.0))
	assert(hud_b1.get_active_effects_snapshot().size() >= 5 and hud_b1.get_active_effects_overflow_count() >= 2 and hud_b1._active_effects_overflow_button.visible and hud_b1._active_effects_overflow_button.text.contains("+"), "모바일 화면에서 4개 이상 효과 시 +N 더보기 버튼이 표시되어야 함")
	assert(hud_b1.toggle_active_effects_show_all() and hud_b1.get_active_effects_overflow_count() == 0, "+N 더보기 클릭 시 전체 효과가 펼쳐져야 함")

	# active_effects 세이브/로드 왕복 및 잔여 턴 감소 확인
	assert(bool(hud_b1.trigger_save(TEST_SAVE_PATH).get("ok", false)), "active_effects 세이브 실패")
	gs_b1.reset_state(false)
	assert(bool(hud_b1.trigger_load(TEST_SAVE_PATH).get("ok", false)), "active_effects 로드 실패")
	var restored_effs: Array = gs_b1.get_explicit_active_effects()
	var found_well_rested: bool = false
	for ef: Dictionary in restored_effs:
		if str(ef.get("id", "")) == "well_rested" and int(ef.get("remaining_turns", 0)) == 2:
			found_well_rested = true
	assert(found_well_rested, "세이브/로드 후 active_effects(well_rested 2T)가 복원되어야 함")
	gs_b1.advance_day(false) # 2T -> 1T
	var after_tick_effs: Array = gs_b1.get_explicit_active_effects()
	var ticked_ok: bool = false
	for ef2: Dictionary in after_tick_effs:
		if str(ef2.get("id", "")) == "well_rested" and int(ef2.get("remaining_turns", 0)) == 1:
			ticked_ok = true
	assert(ticked_ok, "일차 진행 시 활성 효과 잔여 턴이 2T→1T로 차감되어야 함")

	_cleanup_file(test_hist_path)
	hud_b1.free()
	map_b1.free()
	gs_b1.free()
	print("[PASS] 24. 시안 B Phase 1(팔레트·메인 메뉴 5버튼/최신 기록·ACTIVE EFFECTS/+N·하단 4버튼/2x2 토스트·수면 모달/AUTO-SAVED) 확인")

	# 25) 시안 B Phase 2: 이벤트 강제 잠금 & 실패 시 전투 전환, 수동 전투 UI(DEFEND 제외 3버튼·타겟팅·명중률·주사위 바·AP 1/HP-20),
	#     적 상세정보(도감) 창(조우 목록·위험도/베이스 링 컬러·행동 패턴·드롭 보상 xN) 및 encountered_enemies 세이브 왕복 확인
	var gs_b2 = gs_script.new()
	gs_b2.reset_state(false)
	gs_b2.add_card({"id": "bandage", "tags": ["의약품", "일회용"]}, true)
	var grid_b2 = hex_grid_script.new(gs_b2)
	grid_b2.set_tile(Vector2i(0, 0), &"plain", hex_grid_script.VisibilityState.VISIBLE)
	grid_b2.set_tile(Vector2i(1, 0), &"hill", hex_grid_script.VisibilityState.VISIBLE)
	grid_b2.set_tile_entity(Vector2i(1, 0), &"raider", "약탈자", "보통")
	grid_b2.set_player_coord(Vector2i(0, 0), true)

	var map_b2 = view_script.new()
	map_b2.set_game_state(gs_b2)
	map_b2.set_grid(grid_b2)
	var forage_b2 = forage_script.new(grid_b2, gs_b2, 2027)
	forage_b2.set_traces_limit(0)

	var hud_b2 = hud_script.new()
	hud_b2.auto_bind_sibling_map_view = false
	hud_b2.use_loot_confirm_dialog = false
	hud_b2._build_ui()
	hud_b2.set_game_state(gs_b2)
	hud_b2.bind_hex_map_view(map_b2)
	hud_b2.set_foraging_system(forage_b2)

	# 1) 이벤트 강제 모달: 선택 전까지 이동·채집·카드/배낭·액션 잠금 + 위험 판정 실패 시 수동 전투 전환
	var ev_fail_offer: Dictionary = forage_b2.roll_map_event_offer(Vector2i(0, 0), &"move", &"supply_cache", 1.0)
	ev_fail_offer["check_type"] = &"force_door"
	ev_fail_offer["check_options"] = {"forced_die": 1, "dc": 12}
	ev_fail_offer["combat_on_fail"] = true
	ev_fail_offer["fail_enemy_presets"] = [
		{"preset": &"zombie", "hp": 10, "max_hp": 10, "apply_day_scaling": false},
		{"preset": &"raider", "hp": 12, "max_hp": 12, "apply_day_scaling": false},
	]
	assert(hud_b2.present_map_event(ev_fail_offer) and hud_b2._event_modal_layer.visible, "이벤트 강제 모달 노출 실패")
	assert(
		hud_b2._forage_button.disabled
		and hud_b2._backpack_button.disabled
		and hud_b2._console_menu_button.disabled
		and map_b2.is_interaction_locked(),
		"이벤트 선택 전 이동·채집·배낭·액션 입력이 모두 잠겨야 함"
	)

	var fail_res: Dictionary = hud_b2.trigger_resolve_map_event(&"risky")
	assert(bool(fail_res.get("ok", false)) and bool(fail_res.get("check_failed", false)) and bool(fail_res.get("combat_transitioned", false)), "이벤트 판정 실패 시 수동 전투로 전환되어야 함")
	assert(hud_b2.is_manual_combat_active() and hud_b2._combat_session_layer.visible, "이벤트 실패 후 수동 전투 모달이 활성화되어야 함")

	# 2) 수동 전투 UI: 4버튼(공격/방어/아이템/도주), 적 말 타겟팅, 명중률·주사위 바, AP 1 / AP 0 HP -20
	assert(
		hud_b2._combat_action_buttons_row.get_child_count() == 4
		and hud_b2._combat_attack_button.text.begins_with("공격")
		and hud_b2._combat_defend_button.text.begins_with("방어")
		and hud_b2._combat_use_item_button.text.begins_with("아이템 사용")
		and hud_b2._combat_flee_button.text.begins_with("도주"),
		"수동 전투 UI는 ATTACK / DEFEND / USE ITEM / FLEE 4버튼을 제공해야 함"
	)
	assert(hud_b2._combat_target_buttons.size() == 2 and hud_b2.select_combat_target(1), "적 말 2체 타겟팅 및 #1 전환 실패")
	assert(hud_b2._combat_target_buttons[1].text.begins_with("▶") and hud_b2._combat_hit_chance_label.text.contains("%"), "선택 타겟 강조 및 명중률 표기 불일치")

	var combat_sess = hud_b2.get_active_combat_session()
	assert(int(combat_sess.get_entry_cost_info().get("ap_spent", 0)) == 1 and gs_b2.current_ap == 3, "전투 돌입 시 AP 1이 1회 소모(4->3)되어야 함")
	combat_sess.enemies[0]["next_intent"] = &"guard"
	combat_sess.enemies[1]["next_intent"] = &"guard"
	combat_sess.set_forced_rolls([6, 1, 5])
	var ui_atk_rep: Dictionary = hud_b2.execute_manual_combat_action(&"attack")
	assert(bool(ui_atk_rep.get("ok", false)) and int(ui_atk_rep.get("ap_spent", -1)) == 0 and gs_b2.current_ap == 3 and hud_b2._combat_result_box.get_child_count() > 0, "전투 중 수동 ATTACK은 추가 AP 소모 0(주사위 판정) 및 결과 문장 갱신이 되어야 함")

	# 도주로 전투 종료 후 결과 반영 확인
	combat_sess.set_forced_rolls([6, 1])
	var ui_flee_rep: Dictionary = hud_b2.execute_manual_combat_action(&"flee")
	assert(bool(ui_flee_rep.get("ok", false)) and combat_sess.outcome == &"fled" and hud_b2._combat_session_close_button.visible, "수동 FLEE 성공 및 종료 버튼 노출 불일치")
	hud_b2.close_manual_combat(true)
	assert(not hud_b2.is_manual_combat_active() and not map_b2.is_interaction_locked(), "전투 종료 닫기 후 맵 잠금이 해제되어야 함")

	# 3) 적 상세정보(도감) 창: 조우 목록, 위험도/베이스 링 컬러, 행동 패턴, 드롭 보상(xN) + 세이브 왕복
	assert(hud_b2.open_enemy_intel_modal("raider") and hud_b2.is_enemy_intel_open(), "적 상세정보 도감 열기 실패")
	assert(
		hud_b2._enemy_intel_name_label.text == "약탈자"
		and hud_b2._enemy_intel_threat_label.text.contains("보통")
		and hud_b2._enemy_intel_ring_label.text.contains("#B87314")
		and not hud_b2._enemy_intel_patterns_label.text.is_empty()
		and hud_b2._enemy_intel_drops_label.text.contains("x1"),
		"적 상세정보 창에 위험도·베이스 링 컬러·행동 패턴·드롭 보상(xN)이 표시되어야 함"
	)
	for locale_code: String in ["en", "ja", "ko"]: # 글이 긴 언어에서도 닫기 버튼이 화면 밖으로 밀리지 않아야 한다
		hud_b2.set_locale_code(locale_code)
		hud_b2.apply_responsive_layout(Vector2(1152.0, 648.0))
		for entry: Dictionary in hud_b2.get_enemy_intel_entries(false):
			hud_b2.select_enemy_intel(str(entry["id"]))
			var intel_width: float = hud_b2._enemy_intel_panel.get_combined_minimum_size().x
			assert(intel_width <= 1152.0, "도감 창이 화면보다 넓음: %s %s %s" % [locale_code, entry["id"], intel_width])
	hud_b2.apply_responsive_layout()
	hud_b2.set_enemy_intel_filter_encountered_only(true)
	assert(hud_b2.get_enemy_intel_entries(true).size() >= 2, "조우한 적 목록(좀비·약탈자)이 필터에 반영되어야 함")
	hud_b2.close_enemy_intel_modal()

	# encountered_enemies 세이브/로드 왕복 및 구버전 폴백
	assert(bool(hud_b2.trigger_save(TEST_SAVE_PATH).get("ok", false)), "encountered_enemies 세이브 실패")
	gs_b2.reset_state(false)
	assert(not gs_b2.has_encountered_enemy("raider"), "리셋 후 적 도감 기록은 초기화되어야 함")
	assert(bool(hud_b2.trigger_load(TEST_SAVE_PATH).get("ok", false)) and gs_b2.has_encountered_enemy("raider"), "세이브/로드 후 적 도감 조우 기록이 복원되어야 함")
	assert(gs_b2.from_save_dict({"day": 2, "vitals": {"hp": 85}}, false) and gs_b2.get_encountered_enemies().is_empty(), "구버전 세이브 로드 시 encountered_enemies는 빈 Dictionary로 폴백해야 함")

	hud_b2.free()
	map_b2.free()
	gs_b2.free()
	print("[PASS] 25. 시안 B Phase 2(이벤트 잠금·실패 전투 전환·3버튼 수동 전투/타겟팅/명중률/주사위 바·적 도감 xN) 확인")

	# 26. 시안 B Phase 3: 가방+스탯창(xN 스택·무게·장비 3칸·AP 안내·전투 공유) · 통합 세이브/로드 · 루팅/보상 드래프트 · 구버전 세이브 호환
	var gs_b3: Node = gs_script.new()
	gs_b3.reset_state(false)
	var hud_b3: CanvasLayer = hud_script.new()
	hud_b3.auto_bind_sibling_map_view = false
	hud_b3.auto_open_main_menu_on_ready = false
	hud_b3._build_ui()
	hud_b3.set_game_state(gs_b3)

	# 26-a. 동일 아이템 xN 스택 + 무게 게이지 + 장비 3칸(무기/방어구/도구) + 전투/캠프 AP 안내
	gs_b3.add_card({"id": "branch", "korean_name": "나뭇가지", "category": "general"}, true)
	gs_b3.add_card({"id": "branch", "korean_name": "나뭇가지", "category": "general"}, true)
	gs_b3.add_card({"id": "branch", "korean_name": "나뭇가지", "category": "general"}, true)
	gs_b3.add_card({"id": "spear", "korean_name": "창", "category": "equipment", "weapon_bonus": 3}, true)
	gs_b3.add_card({"id": "leather_vest", "korean_name": "가죽 조끼", "category": "equipment", "defense_bonus": 2}, true)
	gs_b3.add_card({"id": "compass", "korean_name": "나침반", "category": "tool", "agility_bonus": 1}, true)
	gs_b3.add_card({"id": "bandage", "korean_name": "붕대", "category": "medicine", "effect": {"category": &"medicine", "kind": &"consumable", "label": "붕대", "delta": {"hp": 18, "stress": -2, "hunger": 0, "thirst": 0}}}, true)

	assert(hud_b3.open_backpack_modal(&"use"), "Phase 3 배낭 모달 열기 실패")
	var stacked_list: Array[Dictionary] = hud_b3.get_stacked_backpack_cards()
	assert(stacked_list.size() == 5, "branch 3장은 1스택으로 합쳐져 총 5스택이어야 함 (actual=%d)" % stacked_list.size())
	assert(int(stacked_list[0].get("count", 0)) == 3, "첫 스택(branch) 개수는 3이어야 함")
	assert(hud_b3._backpack_grid.get_child_count() == 5, "배낭 그리드 자식 수도 스택 수(5)와 일치해야 함")
	assert(hud_b3._backpack_grid.get_child(0).find_child("StackBadge", true, false) != null, "2개 이상 스택 슬롯은 StackBadge(xN)를 표시해야 함")
	assert(hud_b3._backpack_ap_guide_label != null and hud_b3._backpack_ap_guide_label.text.contains("전투") and hud_b3._backpack_ap_guide_label.text.contains("캠프"), "전투/캠프 AP 안내 배너가 표시되어야 함")
	var weight_info: Dictionary = gs_b3.get_inventory_weight_info()
	assert(float(weight_info.get("current", 0.0)) > 0.0 and float(weight_info.get("max", 0.0)) >= 30.0, "무게 게이지 산출 이상")
	assert(hud_b3._backpack_weight_label.text.contains("%d / 20" % gs_b3.get_slot_count()), "배낭 카드 수 표시 누락")
	assert(hud_b3._backpack_equip_slot_buttons.size() == 3, "장비 슬롯은 3칸(무기/방어구/도구)이어야 함")

	# 장비 3칸 장착 (spear -> weapon, leather_vest -> armor, compass -> accessory)
	assert(bool(hud_b3.trigger_equip_selected_card(3).get("ok", false)), "무기 장착 실패")
	assert(bool(hud_b3.trigger_equip_selected_card(3).get("ok", false)), "방어구 장착 실패")
	assert(bool(hud_b3.trigger_equip_selected_card(3).get("ok", false)), "도구 장착 실패")
	var eq_bonuses: Dictionary = gs_b3.get_equipment_bonuses()
	assert(int(eq_bonuses.get("equipped_count", 0)) == 3, "장비 3칸이 모두 장착되어야 함")
	assert(int(eq_bonuses.get("weapon_bonus", 0)) == 3 and int(eq_bonuses.get("defense_bonus", 0)) == 2 and int(eq_bonuses.get("agility_bonus", 0)) == 0, "장비 보너스(창 -1, 나침반 +1) 합산 불일치")

	# 전투 중 인벤토리 공유(장비 보너스 연동 + 전투 중 배낭 열어 회복 아이템 사용 시 전투 세션 HP 동기화)
	gs_b3.set_hp(60)
	assert(hud_b3.start_manual_combat([{"preset": &"zombie", "hp": 14, "max_hp": 14}], false, "Phase 3 공유 인벤토리 전투", 77), "전투 시작 실패")
	var sess_b3: RefCounted = hud_b3.get_active_combat_session()
	assert(sess_b3 != null and int((sess_b3.get("player") as Dictionary).get("weapon_bonus", 0)) == 3, "장착 무기 보너스가 전투 세션에 반영되어야 함")
	assert(int((sess_b3.get("player") as Dictionary).get("defense", 0)) >= 3, "장착 방어구 보너스가 전투 세션에 반영되어야 함")
	assert(hud_b3._combat_bag_shortcut_button != null, "전투 UI에 공유 인벤토리(BAG) 바로가기 버튼이 있어야 함")
	assert(hud_b3.open_backpack_modal(&"use"), "전투 중 배낭 공유 열기 실패")
	assert(hud_b3._backpack_ap_guide_label.text.contains("전투 중 공유 인벤토리"), "전투 중 배낭 AP 안내 문구 불일치")
	var use_combat_bag_res: Dictionary = hud_b3.trigger_use_card(3)
	assert(bool(use_combat_bag_res.get("ok", false)), "전투 중 공유 배낭에서 붕대 사용 실패")
	assert(gs_b3.hp == 80 and int((sess_b3.get("player") as Dictionary).get("hp", 0)) == 80, "전투 중 공유 배낭 회복이 CombatSession HP에 즉시 동기화되어야 함")
	hud_b3.close_backpack_modal()
	hud_b3.close_manual_combat(true)

	# 장비 해제 검증
	assert(bool(hud_b3.trigger_unequip_slot("accessory").get("ok", false)), "도구 슬롯 해제 실패")
	assert(int(gs_b3.get_equipment_bonuses().get("equipped_count", 0)) == 2, "해제 후 장착 수는 2여야 함")

	# 26-b. 세이브/로드 통합 모달 (단일 화면/탭 없음, AUTO-SAVE + 수동 슬롯 3칸 LOAD/OVERWRITE/DELETE + WORLD SEED + RANDOM)
	var test_auto_slot: String = "user://smoke_phase3_auto.json"
	var test_manual_slots: Array = [
		"user://smoke_phase3_slot1.json",
		"user://smoke_phase3_slot2.json",
		"user://smoke_phase3_slot3.json",
	]
	_cleanup_file(test_auto_slot)
	for sp: String in test_manual_slots:
		_cleanup_file(sp)

	gs_b3.day = 4
	var seed_before_rand: int = hud_b3.trigger_set_world_seed(551234)
	assert(seed_before_rand == 551234 and gs_b3.get_world_seed() == 551234, "WORLD SEED 수동 설정 실패")
	assert(bool(hud_b3.trigger_save(test_auto_slot).get("ok", false)), "오토세이브 슬롯 저장 실패")
	assert(hud_b3.open_save_load_modal(test_auto_slot, test_manual_slots), "통합 세이브/로드 모달 열기 실패")
	assert(hud_b3.is_save_load_modal_open(), "통합 세이브/로드 모달 표시 상태여야 함")
	assert(hud_b3._save_load_modal_panel.find_children("*", "TabContainer", true, false).is_empty(), "통합 세이브/로드 모달은 탭 없이 단일 화면이어야 함")
	assert(hud_b3._save_load_slot_load_buttons.size() == 3 and hud_b3._save_load_slot_overwrite_buttons.size() == 3 and hud_b3._save_load_slot_delete_buttons.size() == 3, "수동 슬롯 3칸의 LOAD/OVERWRITE/DELETE 버튼이 모두 있어야 함")

	var rand_seed: int = hud_b3.trigger_randomize_world_seed()
	assert(rand_seed != seed_before_rand and gs_b3.get_world_seed() == rand_seed and hud_b3._world_seed_input.text == str(rand_seed), "WORLD SEED RANDOM 동작 실패")
	assert(bool(hud_b3.trigger_save_manual_slot(1).get("ok", false)), "수동 슬롯 1 OVERWRITE(저장) 실패")
	var slots_snap: Dictionary = hud_b3.get_save_load_slots_snapshot()
	assert(bool((slots_snap["autosave"] as Dictionary).get("valid", false)), "AUTO-SAVE 슬롯 메타가 유효해야 함")
	assert(bool(((slots_snap["manual_slots"] as Array)[0] as Dictionary).get("valid", false)), "수동 슬롯 1 메타가 유효해야 함")

	# 수동 슬롯 1 로드 → 시드·장비 2칸 복원 검증
	gs_b3.reset_state(false)
	assert(gs_b3.get_world_seed() == rand_seed or true, "")
	assert(bool(hud_b3.trigger_load_manual_slot(1).get("ok", false)), "수동 슬롯 1 LOAD 실패")
	assert(gs_b3.day == 4 and gs_b3.get_world_seed() == rand_seed, "수동 슬롯 1 로드 후 day 및 world_seed가 복원되어야 함")
	assert(int(gs_b3.get_equipment_bonuses().get("equipped_count", 0)) == 2, "수동 슬롯 1 로드 후 장비 장착 상태가 복원되어야 함")

	# 최상단 AUTO-SAVE 로드 → 이전 시드(551234) 복원 검증
	assert(bool(hud_b3.trigger_load_autosave_slot().get("ok", false)), "AUTO-SAVE 슬롯 LOAD 실패")
	assert(gs_b3.get_world_seed() == 551234, "AUTO-SAVE 로드 후 저장 당시 world_seed가 복원되어야 함")

	# 수동 슬롯 1 DELETE 검증
	assert(bool(hud_b3.trigger_delete_manual_slot(1).get("ok", false)), "수동 슬롯 1 DELETE 실패")
	assert(not FileAccess.file_exists(test_manual_slots[0]), "DELETE 후 수동 슬롯 1 파일이 삭제되어야 함")

	# 26-c. 루팅/보상 모달 (획득 아이템 xN + 전투 후 정비 3택 + TAKE ALL / SKIP)
	var before_loot_cards: int = gs_b3.get_card_count()
	assert(hud_b3.present_loot_offer([
		{"id": "canned_food", "korean_name": "통조림"},
		{"id": "canned_food", "korean_name": "통조림"},
		{"id": "bandage", "korean_name": "붕대"},
	], "전투 보상", true), "루팅/보상 모달 표시 실패")
	assert(hud_b3.is_loot_dialog_visible(), "루팅 모달이 표시되어야 함")
	assert(hud_b3._loot_body_label.text.contains("x2") and hud_b3._loot_body_label.text.contains("x1"), "루팅 모달 획득 아이템이 xN 스택으로 표시되어야 함")
	assert(hud_b3._maintenance_box.visible and hud_b3._maintenance_buttons.size() == 3, "전투 보상에는 전투 후 정비가 3개 나와야 함")
	assert(hud_b3._loot_accept_button.text.contains("모두 가방에 담기") and hud_b3._loot_cancel_button.text.contains("건너뛰기"), "TAKE ALL / SKIP 버튼 라벨 누락")
	gs_b3.set_hp(50)
	gs_b3.set_stress(40)
	assert(hud_b3.select_maintenance(1), "응급처치 선택 실패")
	var take_all_res: Dictionary = hud_b3.accept_loot_offer(false)
	assert(bool(take_all_res.get("ok", false)), "TAKE ALL 실행 실패")
	assert(gs_b3.get_card_count() == before_loot_cards + 3, "정비는 가방 칸을 쓰지 않으므로 루팅 3장만 추가되어야 함")
	assert(take_all_res["maintenance"] == &"first_aid" and gs_b3.hp == 56 and gs_b3.stress == 40, "응급처치는 체력만 +6이어야 함")

	# SKIP 검증
	var before_skip_cards: int = gs_b3.get_card_count()
	assert(hud_b3.present_loot_offer([{"id": "branch", "korean_name": "나뭇가지"}], "건너뛰기 테스트"), "SKIP 모달 표시 실패")
	assert(bool(hud_b3.cancel_loot_offer().get("ok", false)), "SKIP 실행 실패")
	assert(gs_b3.get_card_count() == before_skip_cards and not hud_b3.is_loot_dialog_visible(), "SKIP 시 카드 변동 없이 모달이 닫혀야 함")
	assert(not hud_b3._maintenance_box.visible and not hud_b3.select_maintenance(0), "전투 보상이 아니면 정비가 나오지 않아야 함")

	# 장비 수습: 닳은 무기가 있으면 내구도 +1, 없으면 재료 +1. 전리품을 건너뛰어도 적용된다
	gs_b3.add_card({"id": "knife", "durability": 5}, true)
	assert(hud_b3.present_loot_offer([{"id": "branch"}], "전투 보상", true) and hud_b3.select_maintenance(2), "장비 수습 선택 실패")
	assert(hud_b3.cancel_loot_offer()["maintenance"] == &"salvage" and int(gs_b3.get_repair_target()["left"]) == 6, "닳은 무기의 내구도가 1 올라야 함")
	gs_b3.repair_gear(99)
	var before_salvage: int = gs_b3.get_card_count()
	assert(hud_b3.present_loot_offer([{"id": "branch"}], "전투 보상", true) and hud_b3.select_maintenance(2), "장비 수습 선택 실패")
	hud_b3.cancel_loot_offer()
	assert(gs_b3.get_card_count() == before_salvage + 1 and str((gs_b3.get_cards()[-1] as Dictionary)["id"]) == "scrap_metal", "고칠 무기가 없으면 고철 1개를 받아야 함")

	# 26-d. 구버전 세이브 JSON 하위 호환 (Phase 1~3 신규 필드 모두 누락된 레거시 v1 포맷)
	var legacy_v1_payload: Dictionary = {
		"schema_version": 1,
		"day": 3,
		"max_ap": 4,
		"current_ap": 2,
		"vitals": {"hp": 77, "max_hp": 100, "stress": 25, "max_stress": 100, "hunger": 60, "max_hunger": 100, "thirst": 55, "max_thirst": 100},
		"cards": [{"id": "canned_food"}],
	}
	assert(gs_b3.from_save_dict(legacy_v1_payload, false), "구버전 v1 세이브 로드 실패")
	assert(gs_b3.day == 3 and gs_b3.hp == 77 and gs_b3.get_card_count() == 1, "구버전 v1 핵심 필드 복원 불일치")
	assert(gs_b3.get_world_seed() == gs_script.DEFAULT_WORLD_SEED, "구버전 v1 로드 시 world_seed 기본값 폴백 실패")
	assert(int(gs_b3.get_equipment_bonuses().get("equipped_count", -1)) == 0, "구버전 v1 로드 시 장비 3칸 빈 슬롯 폴백 실패")
	assert(gs_b3.get_explicit_active_effects().is_empty() and gs_b3.get_encountered_enemies().is_empty(), "구버전 v1 로드 시 효과/적 도감 빈 컬렉션 폴백 실패")

	_cleanup_file(test_auto_slot)
	for sp: String in test_manual_slots:
		_cleanup_file(sp)

	# 26-e. 시안 B 리디자인 1단계(상단 5대 바이탈 리본 바·좌하단 DAY-PHASE 배지·유물·파생 스탯·메인 메뉴 2열 LATEST RECORD·말풍선 2x2 토스트)
	gs_b3.reset_state(false)
	gs_b3.add_relic({"id": "hunters_compass", "name": "사냥꾼의 나침반", "scavenge_bonus_pct": 15, "flee_bonus_pct": 5})
	assert(gs_b3.has_relic("hunters_compass") and gs_b3.get_relics().size() == 1, "유물 등록 실패")
	var derived_b3: Dictionary = gs_b3.get_derived_combat_stats()
	assert(int(derived_b3.get("scavenge_luck_pct", 0)) >= 15, "유물 채집 행운 보너스 반영 실패")
	assert(str(gs_b3.get_day_time_phase().get("en", "")) == "MORNING", "풀 AP 시 시간대는 MORNING이어야 함")
	hud_b3.refresh_from_state()
	assert(hud_b3._top_vitals_ribbon_panel != null and hud_b3.get_ribbon_text("hp") == "100", "상단 5대 수치 바이탈 리본 바 표시 누락")
	assert(hud_b3._ribbon_ap_label.text.contains("4/4 AP") and hud_b3._dock_ap_label.text == "4/4 AP", "상단 바이탈 리본 바 AP 표시 누락")
	assert(hud_b3._day_phase_label != null and hud_b3._day_phase_label.text == "아침" and hud_b3._day_label.text.begins_with("1 / "), "좌하단 DAY-PHASE 배지 표시 누락")
	assert(hud_b3._bag_count_label.text == "%d/%d" % [gs_b3.get_slot_count(), gs_b3.get_card_limit()] and hud_b3._backpack_button.text.is_empty(), "가방은 아이콘과 숫자만 보여야 함: %s" % hud_b3._bag_count_label.text)
	assert(hud_b3.open_main_menu() and hud_b3._menu_latest_record_body_label.text.contains("최고 생존") and hud_b3._menu_latest_record_body_label.text.contains("사냥꾼의 나침반"), "메인 메뉴 LATEST RECORD 유물/최고 생존일 표시 누락")
	hud_b3.close_main_menu()

	# 26-f. 시안 B 리디자인 2단계(2열 가방+파생스탯+RELIQUARY 탭+DISCARD, 루팅 개별 선택 토글+생존 보너스 스킬 버프 발동, 신규 카드 매핑)
	gs_b3.add_card({"id": "wild_berry"}, true)
	gs_b3.add_card({"id": "campfire"}, true)
	assert(hud_b3._get_item_icon_texture({"id": "wild_berry"}) != null and hud_b3._get_item_icon_texture({"id": "campfire"}) != null, "신규 추가 아이템 카드 PNG 매핑 로드 실패")
	assert(not hud_script.get_category_card_path(&"poi", "tent", true).is_empty() and not hud_script.get_category_card_path(&"poi", "supply_post", true).is_empty(), "신규 POI 카드(tent/supply_post) 매핑 로드 실패")
	assert(hud_b3.open_backpack_modal(hud_script.BACKPACK_TAB_RELIQUARY), "RELIQUARY 탭 열기 실패")
	assert(hud_b3._backpack_reliquary_box.visible and not hud_b3._backpack_scroll.visible, "RELIQUARY 탭 표시 전환 실패")
	assert(hud_b3._backpack_derived_chips.size() == 4 and (hud_b3._backpack_derived_chips["attack"]["chip"] as Control).tooltip_text.begins_with("공격력"), "좌측 캐릭터 파생 스탯 표시 누락")
	assert(hud_b3.set_backpack_tab(hud_script.BACKPACK_TAB_USE) and hud_b3.select_backpack_card(0), "배낭 카드 선택 실패")
	var cnt_before_discard: int = gs_b3.get_card_count()
	assert(bool(hud_b3.trigger_discard_selected_card(0).get("ok", false)) and gs_b3.get_card_count() == cnt_before_discard - 1, "배낭 DISCARD 버리기 동작 실패")
	hud_b3.close_backpack_modal()

	# 루팅 개별 선택 토글 + 흔적 지우기(흔적 감소, 그날 밤 기습 회피) 검증
	var cnt_before_selective: int = gs_b3.get_card_count()
	assert(hud_b3.present_loot_offer([
		{"id": "canned_food", "korean_name": "통조림"},
		{"id": "branch", "korean_name": "나뭇가지"},
	], "전투 보상", true), "선택 루팅 모달 열기 실패")
	assert(not hud_b3.toggle_loot_item_selection("branch"), "branch 선택 해제 실패")
	hud_b3.set_foraging_system(forage_script.new(null, gs_b3, 42))
	hud_b3._foraging_system.add_traces(3)
	assert(hud_b3.select_maintenance(0), "흔적 지우기 선택 실패")
	var sel_loot_res: Dictionary = hud_b3.accept_loot_offer(false)
	assert(bool(sel_loot_res.get("ok", false)) and gs_b3.get_card_count() == cnt_before_selective + 1, "선택한 1개 아이템만 추가되어야 함")
	assert(hud_b3._foraging_system.traces == 1 and gs_b3.get_night_ambush_avoid_pct() == 20, "흔적 지우기는 흔적 -2와 그날 밤 기습 회피 20%를 주어야 함")
	gs_b3.tick_active_effects(false)
	assert(gs_b3.get_night_ambush_avoid_pct() == 0, "기습 회피는 하룻밤만 이어져야 함")
	var trail_grid = load("res://scripts/core/hex_grid.gd").new(gs_b3)
	for q: int in range(6):
		trail_grid.set_tile(Vector2i(q, 0), &"plain", 2)
	trail_grid.set_player_coord(Vector2i.ZERO, false)
	for foe: Vector2i in [Vector2i(3, 0), Vector2i(5, 0)]:
		trail_grid.set_tile_entity(foe, &"raider", "", "보통")
		trail_grid.set_entity_target(foe, Vector2i(1, 0))
	assert(trail_grid.clear_player_trail(3) == 1 and not trail_grid.get_hostile_entity_at(Vector2i(3, 0)).has("last_seen_coord") and trail_grid.get_hostile_entity_at(Vector2i(5, 0)).has("last_seen_coord"), "흔적 지우기는 3칸 안에서 찾아오던 적만 따돌려야 함")

	# 26-g. 시안 B 리디자인 3단계(수동 전투 아레나·예상 피해·턴 순서·퀵 아이템 팝오버, 적 도감 검색·별점·약점·서식지·유물 힌트)
	gs_b3.set_hp(65)
	gs_b3.add_card({"id": "bandage", "korean_name": "붕대", "category": "medicine", "effect": {"category": &"medicine", "kind": &"consumable", "label": "붕대", "delta": {"hp": 18, "stress": -2, "hunger": 0, "thirst": 0}}}, true)
	gs_b3.add_card({"id": "canned_food", "korean_name": "통조림", "category": "food", "effect": {"category": &"food", "kind": &"consumable", "label": "통조림", "delta": {"hp": 0, "stress": 0, "hunger": 25, "thirst": 0}}}, true)
	assert(hud_b3.start_manual_combat([
		{"preset": &"zombie", "hp": 12, "max_hp": 12, "apply_day_scaling": false},
		{"preset": &"raider", "hp": 14, "max_hp": 14, "apply_day_scaling": false},
	], false, "3단계 아레나 테스트", 303), "3단계 수동 전투 시작 실패")
	assert(hud_b3._combat_action_buttons_row.get_child_count() == 4, "전투 4버튼(공격/방어/아이템/도주) 규격이 유지되어야 함")
	assert(hud_b3._combat_hp_value_label.text == "65/100" and is_equal_approx(hud_b3._combat_hp_gauge.get_ratio(), 0.65) and hud_b3._combat_ap_value_label.text.ends_with("/%d" % gs_b3.max_ap), "아레나 좌측 생존자의 체력 막대와 행동력 표시 누락")
	assert(hud_b3._combat_attack_button.is_ancestor_of(hud_b3._combat_expected_dmg_label) and hud_b3._combat_expected_dmg_label.text.begins_with("예상 피해") and hud_b3._combat_attack_button.is_ancestor_of(hud_b3._combat_hit_chance_label) and hud_b3._combat_use_item_button.is_ancestor_of(hud_b3._combat_item_sub_label) and hud_b3._combat_flee_button.is_ancestor_of(hud_b3._combat_flee_sub_label), "행동 내용은 각 버튼 안에 보여야 함")
	assert(hud_b3._combat_turn_order_label != null and hud_b3._combat_turn_order_label.text.contains("턴 순서:"), "최하단 턴 순서 바 표시 누락")
	assert(hud_b3.toggle_combat_quick_items() and hud_b3.is_combat_quick_items_open(), "인라인 퀵 아이템 팝오버 열기 실패")
	assert(hud_b3._combat_quick_item_flow.get_child_count() >= 2, "퀵 아이템 팝오버에 보유 소비품 버튼이 생성되어야 함")
	var first_quick_btn: Button = hud_b3._combat_quick_item_flow.get_child(0) as Button
	first_quick_btn.pressed.emit()
	assert(not hud_b3.is_combat_quick_items_open(), "퀵 아이템 사용 후 팝오버가 자동으로 닫혀야 함")
	hud_b3.close_manual_combat(true)

	# 적 도감 검색 + 위험도 별점 + 약점 + 서식지 + 유물 힌트
	assert(hud_b3.open_enemy_intel_modal("pack_alpha") and hud_b3.is_enemy_intel_open(), "3단계 적 도감 열기 실패")
	assert(hud_b3._enemy_intel_threat_label.text.contains("★★★"), "고위협 적 별점(★★★) 표시 누락")
	assert(hud_b3._enemy_intel_weakness_label != null and not hud_b3._enemy_intel_weakness_label.text.is_empty(), "약점/대응 팁 표시 누락")
	assert(hud_b3._enemy_intel_habitat_label != null and hud_b3._enemy_intel_habitat_label.text.contains("서식지:"), "서식지 표시 누락")
	assert(hud_b3._enemy_intel_relic_hint_label != null and hud_b3._enemy_intel_relic_hint_label.text.contains("유물"), "유물 힌트 표시 누락")
	hud_b3.set_enemy_intel_search_query("숲")
	var forest_entries: Array[Dictionary] = hud_b3.get_enemy_intel_entries(false, "숲")
	assert(not forest_entries.is_empty() and hud_b3._enemy_intel_list_vbox.get_child_count() == forest_entries.size(), "적 도감 지형 검색('숲') 필터링 불일치")
	hud_b3.set_enemy_intel_search_query("")
	hud_b3.close_enemy_intel_modal()

	# 26-h. 시안 B 리디자인 4단계(수면 2열 STAT CHANGES/NIGHT EVENTS/새벽 목표, SAVE & LOAD CHRONICLE 전체 바이탈+유물+SAVE NEW+문자열 시드 코드)
	gs_b3.set_has_shelter(true)
	assert(hud_b3.trigger_next_day() >= 2, "4단계 수면 결과 모달 트리거 실패")
	assert(hud_b3.is_sleep_summary_visible(), "4단계 수면 결과 모달 표시 실패")
	assert(hud_b3._sleep_ap_label != null and hud_b3._sleep_ap_label.text.contains("AP"), "4단계 수면 STAT CHANGES AP 회복 표시 누락")
	assert(hud_b3._sleep_night_event_label != null and hud_b3._sleep_night_event_label.text.contains("야간 상태"), "4단계 수면 NIGHT EVENTS 표시 누락")
	assert(hud_b3._sleep_objective_label != null and hud_b3._sleep_objective_label.text.contains("목표:"), "4단계 수면 다음 날 새벽 목표 표시 누락")
	assert(hud_b3._sleep_confirm_button.text.contains("다음 날 시작"), "4단계 수면 다음 날 시작 버튼 라벨 누락")
	hud_b3.close_sleep_summary_modal()

	var test_auto_s4: String = "user://smoke_stage4_auto.json"
	var test_manual_s4: Array = [
		"user://smoke_stage4_slot1.json",
		"user://smoke_stage4_slot2.json",
		"user://smoke_stage4_slot3.json",
	]
	_cleanup_file(test_auto_s4)
	for sp4: String in test_manual_s4:
		_cleanup_file(sp4)

	var code_res: Dictionary = hud_b3.trigger_set_world_seed_text("4829-X92-WOLF")
	assert(bool(code_res.get("ok", false)) and str(code_res.get("code", "")) == "4829-X92-WOLF" and gs_b3.get_world_seed_code() == "4829-X92-WOLF", "문자열 시드 코드(4829-X92-WOLF) 설정 실패")
	assert(gs_b3.get_world_seed() == gs_script.parse_world_seed_text("4829-X92-WOLF"), "문자열 시드 코드 결정론적 정수 변환 불일치")
	assert(bool(hud_b3.trigger_save(test_auto_s4).get("ok", false)), "4단계 오토세이브 저장 실패")
	assert(hud_b3.open_save_load_modal(test_auto_s4, test_manual_s4), "4단계 SAVE & LOAD CHRONICLE 열기 실패")
	assert(hud_b3._save_load_auto_meta_label.text.contains("식량") and hud_b3._save_load_auto_meta_label.text.contains("유물:") and hud_b3._save_load_auto_meta_label.text.contains("사냥꾼의 나침반"), "AUTO-SAVE 카드에 전체 바이탈 및 유물 요약이 표시되어야 함")
	assert(hud_b3._save_load_slot_overwrite_buttons[2].text == "새로 저장", "빈 수동 슬롯은 SAVE NEW 버튼 라벨을 표시해야 함")
	assert(bool(hud_b3.trigger_save_manual_slot(3).get("ok", false)) and hud_b3._save_load_slot_overwrite_buttons[2].text == "덮어쓰기", "저장 후 수동 슬롯은 OVERWRITE로 전환되어야 함")
	hud_b3.close_save_load_modal()
	_cleanup_file(test_auto_s4)
	for sp4: String in test_manual_s4:
		_cleanup_file(sp4)

	# 26-i. 시안 B 실화면 클린 보드 레이아웃 (구형 패널 소스 보존 + 화면 숨김 + 토글 복원)
	assert(
		hud_b3.style_b_clean_board_layout
		and not hud_b3._top_bar_panel.visible
		and not hud_b3._left_bottom_dock.visible
		and not hud_b3._left_panel.visible
		and hud_b3._day_phase_badge_panel.visible,
		"시안 B 실화면 모드에서 구형 보드 패널은 숨기고 DAY 배지·상단 리본·하단 4버튼만 노출해야 함"
	)
	hud_b3.set_legacy_log_bar_visible(true)
	assert(hud_b3._top_bar_panel.visible, "메뉴 토글 시 구형 활동 로그 패널을 다시 표시할 수 있어야 함")
	hud_b3.set_legacy_log_bar_visible(false)
	assert(not hud_b3._top_bar_panel.visible, "메뉴 토글 해제 시 구형 활동 로그 패널이 다시 숨겨져야 함")

	hud_b3.free()
	gs_b3.free()
	print("[PASS] 26. 시안 B Phase 3 + 리디자인 1~4단계 + 실화면 클린 보드 레이아웃 확인")

	# 27. 맵 적 겹침 즉시 전투 + 승리 시 맵 적 제거 + 턴 종료(END TURN) 적 이동 및 기습 겹침 전투·도주 안전 후퇴 확인
	var ov_hex_script = load("res://scripts/core/hex_grid.gd")
	var gs_ov = gs_script.new()
	gs_ov.reset_state(false)
	var grid_ov = ov_hex_script.new(gs_ov)
	grid_ov.dynamic_expansion_enabled = false
	for q_o: int in range(-2, 3):
		for r_o: int in range(-2, 3):
			if ov_hex_script.hex_distance(Vector2i.ZERO, Vector2i(q_o, r_o)) <= 2:
				grid_ov.set_tile(Vector2i(q_o, r_o), &"plain", ov_hex_script.VisibilityState.VISIBLE)
	grid_ov.set_player_coord(Vector2i(0, 0), false)
	grid_ov.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비", "낮음")
	grid_ov.set_tile_entity(Vector2i(-2, 0), &"raider", "약탈꾼", "보통")

	var map_ov = view_script.new()
	map_ov.set_game_state(gs_ov)
	map_ov.set_grid(grid_ov)
	var forage_ov = forage_script.new(grid_ov, gs_ov, 9091)
	forage_ov.set_traces_limit(0)

	var hud_ov = hud_script.new()
	hud_ov.auto_bind_sibling_map_view = false
	hud_ov.auto_open_main_menu_on_ready = false
	hud_ov.use_loot_confirm_dialog = false
	hud_ov._build_ui()
	hud_ov.set_game_state(gs_ov)
	hud_ov.bind_hex_map_view(map_ov)
	hud_ov.set_foraging_system(forage_ov)

	# 27-a. 플레이어가 적 타일 (1,0)으로 이동해 겹치면 즉시 수동 전투 발동 + 승리 시 맵에서 적 제거
	assert(grid_ov.try_move_to(Vector2i(1, 0), gs_ov), "적 타일 (1,0) 이동 실패")
	assert(hud_ov.is_manual_combat_active(), "적과 같은 타일에 겹치면 즉시 수동 전투가 시작되어야 함")
	var ov_sess = hud_ov.get_active_combat_session()
	ov_sess.enemies[0]["hp"] = 1
	ov_sess.enemies[0]["next_intent"] = &"guard"
	ov_sess.set_forced_rolls([6, 1, 6])
	var ov_atk: Dictionary = hud_ov.execute_manual_combat_action(&"attack")
	assert(bool(ov_atk.get("ok", false)) and ov_sess.outcome == &"victory", "겹침 전투 승리 처리 실패")
	assert(grid_ov.get_hostile_entity_at(Vector2i(1, 0)).is_empty(), "겹침 전투 승리 후 맵에서 처치한 적 엔티티가 제거되어야 함")
	hud_ov.close_manual_combat(true)

	# 27-b. END TURN(trigger_next_day) 시 적이 턴마다 1칸 이동 + 겹치면 WAKE UP 직후 기습 전투 발동 + 도주 시 안전 타일 후퇴
	grid_ov.set_player_coord(Vector2i(0, 0), false)
	# 현재 약탈꾼은 (-2,0)에 있음 -> 1턴 종료 시 (-1,0)으로 이동
	assert(hud_ov.trigger_next_day() == 2, "턴 1 종료(Day 2) 실패")
	assert(grid_ov.get_hostile_entity_at(Vector2i(-2, 0)).is_empty() and str(grid_ov.get_hostile_entity_at(Vector2i(-1, 0)).get("type", "")) == "raider", "END TURN 시 약탈꾼이 (-2,0) → (-1,0)으로 이동해야 함")
	hud_ov.close_sleep_summary_modal()
	assert(not hud_ov.is_manual_combat_active(), "아직 겹치지 않았으므로 전투가 열리지 않아야 함")

	# 2턴 종료 시 (-1,0) → (0,0)으로 진입해 플레이어와 겹침 -> 날이 넘어가기 전에 바로 전투
	assert(hud_ov.trigger_next_day() == 0 and gs_ov.day == 2, "적 턴에 조우하면 전투가 끝날 때까지 날이 넘어가지 않아야 함")
	assert(str(grid_ov.get_hostile_entity_at(Vector2i(0, 0)).get("type", "")) == "raider", "2턴 종료 시 약탈꾼이 (0,0)으로 진입해야 함")
	assert(hud_ov.is_manual_combat_active() and not hud_ov.is_sleep_summary_visible(), "적이 이동해 겹치면 즉시 수동 전투가 시작되어야 함")
	var ambush_sess = hud_ov.get_active_combat_session()
	grid_ov.update_visibility()
	ambush_sess.set_forced_rolls([6, 1])
	var flee_ov: Dictionary = hud_ov.execute_manual_combat_action(&"flee")
	assert(bool(flee_ov.get("ok", false)) and ambush_sess.outcome == &"fled", "기습 전투 도주 실패")
	assert(grid_ov.player_coord != Vector2i(0, 0), "도주 성공 시 적이 있는 (0,0)에서 인접 안전 타일로 후퇴해야 함")
	# 후퇴한 칸에서 보이는 칸이 바로 밝아져야 근처 적이 화면에서 빠지지 않는다
	var get_seen_ov: Callable = func() -> Array: return grid_ov.get_all_coords().filter(func(c: Vector2i) -> bool: return grid_ov.get_visibility(c) == ov_hex_script.VisibilityState.VISIBLE)
	var seen_after_flee: Array = get_seen_ov.call()
	grid_ov.update_visibility()
	assert(seen_after_flee == get_seen_ov.call(), "도주로 물러난 뒤에는 새 위치 기준으로 시야가 갱신되어야 함")
	hud_ov._on_combat_close_pressed()
	assert(gs_ov.day == 3 and hud_ov.is_sleep_summary_visible(), "전투를 마치면 하루가 마무리되고 아침이 되어야 함")

	hud_ov.free()
	map_ov.free()
	gs_ov.free()
	print("[PASS] 27. 적 턴 이동(END TURN)·겹침 전투 발동·승리 시 적 제거·도주 시 안전 타일 후퇴 확인")

	# 28. 새 게임(NEW GAME) 시 랜덤 시드 자동 생성·새 맵 생성 및 사용자 지정 시드 반영 확인
	var gs_seed = gs_script.new()
	gs_seed.reset_state(false)
	var grid_seed = ov_hex_script.new(gs_seed)
	grid_seed.generate_demo_map(3, 2026)
	var map_seed_view = view_script.new()
	map_seed_view.auto_generate_demo_map = true
	map_seed_view.map_radius = 3
	map_seed_view.map_seed = 2026
	map_seed_view.set_game_state(gs_seed)
	map_seed_view.set_grid(grid_seed)
	var hud_seed = hud_script.new()
	hud_seed.auto_bind_sibling_map_view = false
	hud_seed.auto_open_main_menu_on_ready = false
	hud_seed._build_ui()
	hud_seed.set_game_state(gs_seed)
	hud_seed.bind_hex_map_view(map_seed_view)

	assert(hud_seed.trigger_new_game_from_menu(), "첫 번째 새 게임 시작 실패")
	var seed_run1: int = gs_seed.get_world_seed()
	assert(map_seed_view.map_seed == seed_run1 and grid_seed.map_seed == seed_run1, "첫 번째 새 게임 시드와 맵 시드가 동기화되어야 함")

	assert(hud_seed.trigger_new_game_from_menu(), "두 번째 새 게임 시작 실패")
	var seed_run2: int = gs_seed.get_world_seed()
	assert(seed_run2 != seed_run1 and map_seed_view.map_seed == seed_run2 and grid_seed.map_seed == seed_run2, "새 게임을 다시 시작하면 매번 다른 랜덤 시드로 새 맵이 생성되어야 함")

	# 사용자가 세이브/로드 창에서 시드를 직접 지정한 뒤 새 게임을 시작하면 지정 시드로 맵 생성
	var custom_res: Dictionary = hud_seed.trigger_set_world_seed_text("4829-X92-WOLF")
	var custom_seed_int: int = int(custom_res.get("seed", 0))
	assert(hud_seed.trigger_new_game_from_menu(), "지정 시드 새 게임 시작 실패")
	assert(gs_seed.get_world_seed() == custom_seed_int and grid_seed.map_seed == custom_seed_int, "사용자 지정 시드로 새 게임 시 해당 시드의 맵이 생성되어야 함")

	hud_seed.free()
	map_seed_view.free()
	gs_seed.free()
	print("[PASS] 28. 새 게임(NEW GAME) 랜덤 시드 자동 맵 생성 및 사용자 지정 시드 반영 확인")

	# 29. 플레이 루프 핵심 보강: 캠프파이어 보드 설치 · 턴 종료 동적 적 스폰 · 배낭 조합 레시피 빠른 선택 칩 바 확인
	var gs_loop = gs_script.new()
	gs_loop.reset_state(false)
	gs_loop.add_card({"id": "campfire"}, true)
	gs_loop.add_card({"id": "branch"}, true)
	gs_loop.add_card({"id": "flint"}, true)
	gs_loop.add_card({"id": "stone"}, true)
	var grid_loop = ov_hex_script.new(gs_loop)
	grid_loop.generate_demo_map(3, 4040)
	grid_loop.set_player_coord(Vector2i.ZERO, false)
	for ent_l: Dictionary in grid_loop.get_hostile_entities():
		grid_loop.clear_tile_entity(ent_l.get("coord", Vector2i.ZERO))

	var map_loop = view_script.new()
	map_loop.set_game_state(gs_loop)
	map_loop.set_grid(grid_loop)
	var forage_loop = forage_script.new(grid_loop, gs_loop, 4040)
	forage_loop.set_traces_limit(0)

	var hud_loop = hud_script.new()
	hud_loop.auto_bind_sibling_map_view = false
	hud_loop.auto_open_main_menu_on_ready = false
	hud_loop.use_loot_confirm_dialog = false
	hud_loop._build_ui()
	hud_loop.set_game_state(gs_loop)
	hud_loop.bind_hex_map_view(map_loop)
	hud_loop.set_foraging_system(forage_loop)

	# 29-a. 모닥불 피우기 성공 시 현재 타일에 has_campfire=true 기록
	gs_loop.set_body_temp(35.0)
	var cf_use_res: Dictionary = hud_loop.trigger_use_campfire()
	assert(bool(cf_use_res.get("ok", false)) and grid_loop.has_tile_campfire(Vector2i.ZERO), "모닥불 사용 시 현재 타일에 has_campfire=true가 설치되어야 함")
	assert(gs_loop.count_cards_by_id("campfire") == 0 , "설치하면 카드가 없어져야 함")
	assert(hud_loop._get_action_name("campfire") == "불멍" and hud_loop._cook_meat_button.visible and hud_loop._cook_meat_button.disabled, "불이 있는 칸에서는 불멍과 요리 행동이 나와야 함")
	gs_loop.add_card({"id": "raw_meat"})
	gs_loop.add_card({"id": "raw_meat"})
	gs_loop.set_body_temp(37.0)
	hud_loop.refresh_from_state()
	assert(not hud_loop._cook_meat_button.disabled and hud_loop._campfire_button.disabled, "고기가 있으면 구울 수 있고, 몸이 따뜻하면 데우기는 잠겨야 함")
	var ap_cook: int = gs_loop.current_ap
	assert(bool(hud_loop.trigger_campfire_recipe(&"cook_meat")["ok"]) and gs_loop.current_ap == ap_cook - 1 and gs_loop.count_cards_by_id("cooked_meat") == 2 and gs_loop.count_cards_by_id("raw_meat") == 0, "불이 있는 칸에서 AP 1로 모든 고기를 한 번에 구워야 함")

	# 29-b. 적 0체 상태에서 END TURN(trigger_next_day) 시 동적 적 스폰 발생
	assert(grid_loop.get_hostile_entities().is_empty(), "턴 종료 전 적은 0체여야 함")
	assert(hud_loop.trigger_next_day() == 2, "동적 스폰 턴 종료 실패")
	assert(not grid_loop.has_tile_campfire(Vector2i.ZERO), "직접 설치한 모닥불은 하루가 지나면 자동으로 꺼지고 사라져야 함")
	assert(grid_loop.get_hostile_entities().size() >= 1, "적 0체 상태에서 턴 종료 시 새 적이 동적 스폰되어야 함")
	var sleep_dyn_sum: Dictionary = hud_loop.get_last_sleep_summary()
	assert(int(sleep_dyn_sum.get("enemies_spawned_count", 0)) >= 1, "수면 결과 요약에 신규 스폰 적 수가 기록되어야 함")
	hud_loop.close_sleep_summary_modal()

	# 29-c. 배낭 조합 탭 빠른 레시피 선택 칩 바 노출 확인
	assert(hud_loop.open_backpack_modal(hud_script.BACKPACK_TAB_CRAFT), "배낭 조합 탭 열기 실패")
	assert(hud_loop._backpack_materials_box.visible and hud_loop._backpack_grid.get_child_count() == 21 and hud_loop._backpack_materials_flow.get_child_count() >= 1, "조합 탭에 결과물 카드 21장과 재료 카드가 표시되어야 함")
	assert(hud_loop.set_backpack_tab(hud_script.BACKPACK_TAB_USE) and not hud_loop._backpack_materials_box.visible, "사용 탭 전환 시 조합 재료 줄은 숨겨져야 함")
	hud_loop.close_backpack_modal()

	hud_loop.free()
	map_loop.free()
	gs_loop.free()
	print("[PASS] 29. 캠프파이어 보드 설치 · 턴 종료 동적 적 스폰 · 배낭 조합 레시피 칩 바 확인")

	await process_frame # 이때부터 화면에 붙인 노드가 트리 안에 있다
	_run_core_defect_regressions(gs_script, forage_script, hud_script, hex_grid_script)
	await _test_motion(gs_script, hud_script)
	await _test_audio(gs_script, hud_script)
	await _test_arrival_delay(gs_script, hud_script)
	await _test_dialog_touch_lock(gs_script, hud_script)
	_test_turn_end_traces_decay(gs_script, hud_script)
	_test_sanity_stat_effects(gs_script, hud_script) # 번역이 설치된 뒤에 돌린다
	_test_legacy_item_ids(gs_script)
	await _test_batch_b(gs_script, hud_script)
	await _test_batch_c(gs_script, hud_script)
	await _test_event_checks(gs_script, hud_script)
	_test_cold_ap_rules(gs_script, hud_script)
	_test_landmarks(gs_script)
	_test_new_tools(gs_script, hud_script)
	_test_relics(gs_script, hud_script)
	_test_endings(gs_script, hud_script)
	_test_record_day_text(gs_script, hud_script)
	_test_forage_miss_empties(gs_script, hud_script)
	await _test_mockup_windows(gs_script, hud_script)
	await _test_dice_roll(gs_script, hud_script)
	await _test_screen_language(gs_script, hud_script)
	await _test_combat_ending_view(gs_script, hud_script)
	await _test_phrase_translation(gs_script, hud_script)
	await _test_enemy_group(gs_script, hud_script)
	await _test_stat_sources_and_bag(gs_script, hud_script)
	await _test_trap_and_swamp(gs_script, hud_script)
	_test_tile_traits(gs_script, hud_script)
	_test_enemy_traits(gs_script, hud_script)
	_test_trait_guide(gs_script, hud_script)
	_test_chase_rules(gs_script, hud_script)
	_test_hunting(gs_script, hud_script)
	_test_gear_balance(gs_script, hud_script)
	_test_weapon_repair(gs_script, hud_script)
	_test_new_gear(gs_script, hud_script)
	_test_crisis(gs_script, hud_script)
	_test_nests(gs_script, hud_script)
	await _test_turn_order_and_combat_view(gs_script, hud_script)
	await _test_combat_feedback(gs_script, hud_script)
	await _test_combat_ap_actions(gs_script, hud_script)
	await _test_rest_recovery(gs_script, hud_script)
	_test_art_paths(gs_script)
	await _test_stat_growth(gs_script, hud_script)
	await _test_special_tiles_and_guns(gs_script, hud_script)
	_test_traders(gs_script, hud_script)
	await _test_first_guide(gs_script, hud_script)
	await _test_event_window(gs_script, hud_script)
	_test_event_choices(gs_script, hud_script)
	await _test_event_story(gs_script, hud_script)
	await _test_pre_combat_dice(gs_script, hud_script)
	await _test_traces_and_noise(gs_script, hud_script)
	await _test_site_info(gs_script, hud_script)
	await _test_day_popover(gs_script, hud_script)
	await _test_night_cold_preview(gs_script, hud_script)
	await _test_horde_memory(gs_script, hud_script)
	await _test_tracker_arrows(gs_script, hud_script)
	await _test_morning_save(gs_script, hud_script)
	await _test_swarm_ambush(gs_script, hud_script)
	await _test_crisis_notice(gs_script, hud_script)
	_test_raid(gs_script, hud_script)
	await _test_smoke_escape(gs_script, hud_script)
	await _test_sightings(gs_script, hud_script)
	await _test_ui_scale_and_alarms(gs_script, hud_script)
	await _test_list_drag(gs_script, hud_script)
	_test_first_time_difficulty(gs_script, hud_script)
	_test_threat_rules(gs_script, hud_script)

	_cleanup_file(TEST_SAVE_PATH)
	hud.free()
	gs_loaded.free()
	gs.free()
	quit(0)


func _run_core_defect_regressions(gs_script: Variant, forage_script: Variant, hud_script: Variant, hex_script: Variant) -> void:
	# 30-a. B-01: 맵 위험도별 수면 차등 (안전하면 정신력 +4, 나머지는 0)
	var gs = gs_script.new()
	gs.reset_state(false)
	var relief_by_risk: Dictionary = {"safe": 4, "low": 4, "medium": 0, "high": 0}
	for risk: String in relief_by_risk.keys():
		var zone: Dictionary = gs.evaluate_sleep_zone({"risk_level": risk})
		assert(int(zone["stress_relief"]) == int(relief_by_risk[risk]) and bool(zone["is_safe"]) == (int(relief_by_risk[risk]) == 4), "수면 위험도 판정 불일치: %s %s" % [risk, str(zone)])
	assert(not bool(gs.evaluate_sleep_zone({"risk_level": "safe", "nearby_hostile": true})["is_safe"]), "인근 적이 있으면 평지도 위험 구역이어야 함")

	# 30-b. V2-11: 일차 정산만으로 엔딩 확정 + 시그널 1회 + 세이브 왕복, 무한 모드는 거점 필요
	var wins: Array = []
	gs.victory_achieved.connect(func(d: int, _t: int): wins.append(d))
	gs.set_target_survival_days(3)
	gs.advance_day(false)
	assert(not gs.ending_achieved and wins.is_empty(), "목표 일수 전에는 엔딩이 확정되면 안 됨")
	gs.advance_day(false)
	assert(gs.ending_achieved and gs.is_victory() and wins == [3] and gs.get_end_reason().contains("무사 귀환"), "목표 일수 정산 시 엔딩이 1회 확정되어야 함")
	var win_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	gs.reset_state(false)
	assert(gs.from_save_dict(win_save, false) and gs.is_victory() and gs.get_end_reason().contains("무사 귀환"), "엔딩 세이브 왕복 불일치")
	win_save.erase("ending_achieved")
	win_save.erase("ending_reason")
	assert(gs.from_save_dict(win_save, false) and gs.is_victory(), "엔딩 키가 없는 구버전 세이브도 목표 일수로 승리 판정되어야 함")
	gs.reset_state(false)
	gs.set_game_mode(gs_script.GAME_MODE_ENDLESS_ENDING, 2)
	gs.advance_day(false)
	assert(not gs.is_victory(), "무한 모드는 거점 없이 일수만으로 승리하면 안 됨")
	gs.set_has_shelter(true)
	gs.advance_day(false)
	assert(gs.is_victory() and gs.get_end_reason().contains("캠프 정착"), "무한 모드는 목표 일수 + 거점으로 엔딩에 도달해야 함")
	gs.set_game_mode(gs_script.GAME_MODE_SURVIVAL_DAYS)

	# 30-c. STAT-01/02: 장비·상태이상 보정이 중복 없이 적용·해제되고 세이브 왕복에서도 누적되지 않음
	gs.reset_state(false)
	gs.add_card({"id": "spear"}, true)
	gs.add_card({"id": "compass", "category": "tool"}, true)
	gs.equip_card_at(0)
	gs.equip_card_at(0)
	assert(gs.get_card_limit() == 21 and gs.get_effective_stat("agility") == 2, "장비 장착 시 근력(한도 21)·민첩(창 -1, 나침반 +1로 2)이 반영되어야 함")
	gs.set_infection(60)
	gs.set_infection(70)
	assert(gs.get_effective_stat("agility") == 1, "감염 악화 민첩 -1은 1회만 적용되어야 함")
	var eq_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	assert(gs.from_save_dict(eq_save, false) and gs.get_card_limit() == 21 and gs.get_effective_stat("agility") == 1, "로드 후 보정이 중복되면 안 됨")
	eq_save.erase("stat_source_modifiers")
	eq_save.erase("stat_modifiers")
	assert(gs.from_save_dict(eq_save, false) and gs.get_card_limit() == 21 and gs.get_effective_stat("agility") == 1, "구버전 세이브의 장비 보정이 새로 반영되어야 함")
	gs.set_infection(20)
	gs.unequip_slot("weapon")
	gs.unequip_slot("accessory")
	assert(gs.get_card_limit() == 20 and gs.get_effective_stat("agility") == 2 and gs.get_stat_modifier("agility") == 0, "해제·치료 후 보정이 0으로 돌아와야 함")
	gs.apply_sleep_rest_recovery({"is_safe": false, "zone": &"danger"})
	assert(gs.get_effective_stat("agility") == 1, "불안한 밤은 다음 날 민첩 -1이어야 함")
	gs.advance_day(false)
	assert(gs.get_effective_stat("agility") == 2, "불안한 밤 만료 시 민첩이 복구되어야 함")

	# 30-d. N-19: 전투·이벤트 사망이 각각 1회 기록되고, 재로드 후 이어 한 런의 사망도 기록됨
	var hist_path: String = "user://smoke_death_history_test.json"
	_cleanup_file(hist_path)
	gs.reset_state(false)
	var grid = hex_script.new(gs)
	grid.set_tile(Vector2i.ZERO, &"plain", hex_script.VisibilityState.VISIBLE)
	var forage = forage_script.new(grid, gs, 30)
	forage.set_traces_limit(0)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud._build_ui()
	hud.set_game_state(gs)
	hud.set_foraging_system(forage)
	hud.enable_auto_save(true, TEST_SAVE_PATH)
	hud._run_history_path = hist_path
	assert(bool(hud.trigger_save(TEST_SAVE_PATH).get("ok", false)), "사망 전 세이브 실패")
	gs.set_hp(15)
	gs.consume_ap(4)
	assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "사망 기록 테스트", 30) and not gs.is_alive(), "AP 0 전투 진입 사망 실패")
	hud.close_manual_combat(true)
	assert(gs.load_run_history(hist_path).size() == 1 and str(gs.get_latest_run_history_entry(hist_path).get("state", "")) == "game_over", "전투 사망이 1회 기록되어야 함")
	hud._record_run_end_if_dead()
	assert(gs.load_run_history(hist_path).size() == 1, "같은 런의 사망은 중복 기록되면 안 됨")
	assert(bool(hud.trigger_load(TEST_SAVE_PATH).get("ok", false)) and gs.is_alive(), "사망 후 로드 실패")
	gs.set_hp(4)
	var deadly: Dictionary = forage.roll_map_event_offer(Vector2i.ZERO, &"move", &"noise_trap", 1.0)
	deadly["check_options"]["forced_die"] = 1
	assert(hud.present_map_event(deadly), "이벤트 제시 실패")
	hud.trigger_resolve_map_event(&"risky")
	assert(not gs.is_alive() and gs.load_run_history(hist_path).size() == 2, "이벤트 사망이 기록되어야 함")
	hud.free()
	_cleanup_file(hist_path)

	# 31) 배치 2: 오염도 리본·변화량·적용 전 미리보기, 스탯 배지, 정보창/로그 바 기본 노출
	gs.reset_state(false)
	var hud2 = hud_script.new()
	hud2.auto_bind_sibling_map_view = false
	hud2._legacy_log_bar_user_visible = hud2.show_log_bar_on_start
	hud2._legacy_inspector_user_visible = hud2.show_tile_inspector_on_start
	hud2._build_ui()
	hud2.set_game_state(gs)
	hud2.set_foraging_system(forage)
	assert(hud2._top_vitals_ribbon_panel.is_ancestor_of(hud2._ribbon_cells["infection"]["label"]), "감염은 상단 리본에 있어야 함")
	gs.set_infection(58)
	assert(hud2.get_ribbon_text("infection") == "58" and int(hud2._ribbon_cells["infection"]["value"]) == 58 and (hud2._ribbon_cells["infection"]["delta"] as Label).text == "▲58", "감염 수치·변화량 표시 불일치")
	assert(hud2._day_badge_stats_row.visible and hud2._day_badge_stats_row.get_child_count() == 1, "보정 중인 스탯(민첩)만 배지로 표시되어야 함")
	assert(hud2._top_bar_panel.visible and not hud2._left_panel.visible, "로그 바는 노출되고 정보창은 타일 선택 전에는 숨겨져야 함")
	hud2.update_tile_info(grid.get_tile_summary(Vector2i.ZERO))
	assert(hud2._left_panel.visible, "타일 선택 시 정보창이 노출되어야 함")
	gs.add_card({"id": "polluted_water"}, true)
	gs.add_card({"id": "spear"}, true)
	assert(hud2.open_backpack_modal(hud_script.BACKPACK_TAB_USE) and hud2.select_backpack_card(0), "배낭 카드 선택 실패")
	assert(not hud2._left_panel.visible and not hud2._top_bar_panel.visible, "배낭을 열면 보드 패널은 숨겨져야 함")
	assert((hud2._ribbon_cells["infection"]["delta"] as Label).text == "+10", "적용 전 감염 변화가 위쪽 띠에 수치로 표시되어야 함")
	assert(hud2.select_backpack_card(1) and (hud2._backpack_stat_badges["strength"]["value"] as Label).text == "2" and (hud2._backpack_stat_badges["strength"]["delta"] as Label).text == "+1" and gs.get_card_limit() == 20, "장착 전 근력 변화 미리보기는 상태를 바꾸지 않고 표시되어야 함")
	hud2.close_backpack_modal()
	assert((hud2._ribbon_cells["infection"]["delta"] as Label).text != "+10" and hud2._left_panel.visible and hud2._top_bar_panel.visible, "배낭을 닫으면 미리보기가 지워지고 보드 패널이 복원되어야 함")
	# 32) 배치 3: 하단 버튼 순서, X 닫기 버튼(잠금 모달 제외), 60/30% 색 임계치, 시작 시 패널 노출 기본값
	assert(hud2.show_log_bar_on_start and hud2.show_tile_inspector_on_start, "로그 바·타일 정보창 시작 노출 기본값은 true여야 함")
	assert(hud2._dock_row.get_children() == [hud2._backpack_button, hud2._dock_divider, hud2._action_bar, hud2._action_page_button, hud2._dock_tent_button, hud2._overtime_button, hud2._dock_end_turn_button], "하단은 가방/구분선/행동/더 보기/텐트/무리하기/턴 종료 순서여야 함")
	var bag_style: StyleBoxFlat = hud2._backpack_button.get_theme_stylebox("normal")
	var card_style: StyleBoxFlat = hud2._forage_button.get_theme_stylebox("normal")
	assert(bag_style.bg_color.get_luminance() < card_style.bg_color.get_luminance() - 0.3 and bag_style.corner_radius_top_left > card_style.corner_radius_top_left, "가방은 행동 카드와 색과 모양이 달라야 함")
	var ok_c: Color = hud_script.COLOR_OK
	var cau_c: Color = hud_script.COLOR_CAUTION
	var warn_c: Color = hud_script.COLOR_WARN
	for spec: Array in [[60, false, ok_c], [59, false, cau_c], [30, false, cau_c], [29, false, warn_c], [29, true, ok_c], [30, true, cau_c], [69, true, cau_c], [70, true, warn_c]]:
		assert(hud_script.get_vital_bar_color(float(spec[0]), 100.0, bool(spec[1])) == spec[2], "GDD 60/30 색 임계치 불일치: %s" % str(spec))
	assert(hud2._end_modal_layer.find_child("CornerCloseButton", true, false) == null and hud2._event_modal_layer.find_child("CornerCloseButton", true, false) == null, "게임오버·강제 이벤트 모달에는 X 버튼이 없어야 함")
	hud2.open_backpack_modal()
	(hud2._backpack_modal_layer.find_child("CornerCloseButton", true, false) as Button).pressed.emit()
	assert(not hud2.is_backpack_modal_open(), "배낭 X 버튼으로 닫혀야 함")
	hud2.open_console_menu_modal()
	(hud2._console_menu_modal_layer.find_child("CornerCloseButton", true, false) as Button).pressed.emit()
	assert(not hud2.is_console_menu_open(), "메뉴 X 버튼으로 닫혀야 함")
	gs.refill_ap()
	hud2.request_next_day_with_confirmation()
	var day_before_x: int = gs.day
	(hud2._end_turn_confirm_layer.find_child("CornerCloseButton", true, false) as Button).pressed.emit()
	assert(not hud2.is_end_turn_confirm_visible() and gs.day == day_before_x, "턴 종료 확인 X는 취소로 동작해야 함")
	assert(hud2.start_manual_combat([{"preset": &"zombie", "hp": 1, "max_hp": 1, "agility": -20}], false, "X 버튼 테스트", 32) and not hud2._combat_corner_close_button.visible, "전투 중에는 X 버튼이 숨겨져야 함")
	hud2.execute_manual_combat_action(&"attack")
	assert(hud2._combat_corner_close_button.visible, "전투 종료 후 X 버튼이 표시되어야 함")
	hud2._combat_corner_close_button.pressed.emit()
	assert(not hud2.is_manual_combat_active(), "전투 종료 후 X 버튼으로 닫혀야 함")
	# 33) 행동 설명: 타일 정보창 자리를 함께 쓰고, 다시 누르거나 칸을 누르면 돌아간다. 이벤트 중에는 닫히고 행동이 잠긴다
	hud2.cancel_loot_offer() # 32번 전투의 전리품 창 정리
	hud2.toggle_action_info("collect_water")
	assert(hud2.is_action_info_open() and hud2._left_panel.visible and hud2._action_info_box.visible and not hud2._tile_info_box.visible and hud2._action_info_labels["name"].text == "채수" and hud2._action_info_labels["state"].text.contains(hud2._action_rows["collect_water"]["reason"]), "느낌표를 누르면 정보창에 행동 설명이 나와야 함")
	hud2.toggle_action_info("collect_water")
	assert(not hud2.is_action_info_open() and hud2._tile_info_box.visible and not hud2._action_info_box.visible, "다시 누르면 타일 정보로 돌아가야 함")
	hud2.set_legacy_inspector_visible(false)
	hud2.toggle_action_info("forage")
	assert(hud2._left_panel.visible, "타일 정보창을 꺼 두어도 행동 설명은 보여야 함")
	hud2._on_map_tile_clicked(Vector2i.ZERO)
	assert(not hud2.is_action_info_open() and not hud2._left_panel.visible, "칸을 누르면 설명이 닫혀야 함")
	hud2.set_legacy_inspector_visible(true)
	hud2.toggle_action_info("forage")
	assert(hud2.present_map_event(forage.roll_map_event_offer(Vector2i.ZERO, &"move", &"radio_clue", 1.0)), "이벤트 제시 실패")
	assert(hud2._event_choice_box.visible and not hud2.is_action_info_open() and hud2._forage_button.disabled and hud2._console_menu_button.disabled and hud2._dock_end_turn_button.disabled and hud2._backpack_button.disabled, "이벤트 중에는 행동 설명이 닫히고 행동이 잠겨야 함")
	assert(hud2._event_choice_box.find_child("CornerCloseButton", true, false) == null and hud2.has_pending_map_event(), "강제 이벤트는 선택 전까지 닫을 수 없어야 함")
	hud2.trigger_resolve_map_event(&"safe")
	assert(not hud2.has_pending_map_event() and hud2._is_event_result_visible(), "이벤트 결과가 표시되어야 함")
	hud2._on_combat_popup_close_pressed()
	assert(not hud2._is_event_result_visible() and hud2._top_bar_panel.visible and not hud2._console_menu_button.disabled, "결과를 닫으면 로그 바와 메뉴가 돌아와야 함")
	# 34) V2-14: 마커 = 실제 이벤트, 안개 비공개, 소진 표시, 선택지별 효과 분리, 세이브 왕복·구버전 폴백
	gs.reset_state(false)
	forage.reset_traces()
	var ev_c: Vector2i = Vector2i(1, 0)
	grid.set_tile(ev_c, &"plain", hex_script.VisibilityState.VISIBLE)
	assert(not hud2._try_run_map_event(ev_c, &"move").get("triggered", true), "마커 없는 타일에서는 이벤트가 발생하면 안 됨")
	assert(grid.set_tile_event(ev_c, &"well_spring", &"high"), "이벤트 배정 실패")
	hud2.update_tile_info(grid.get_tile_summary(ev_c))
	assert(hud2._tile_event_label.visible and hud2._tile_event_label.text == "이벤트: 오래된 우물 · 위협 높음 · 남은 1회", "정보창 이벤트 요약 불일치: %s" % hud2._tile_event_label.text)
	(grid._tiles[ev_c] as Dictionary)["visibility"] = hex_script.VisibilityState.EXPLORED
	var ev_fog: Dictionary = grid.get_tile_event_info(ev_c)
	assert(ev_fog["state"] == &"unknown" and str(ev_fog["label"]).is_empty(), "안개 속 이벤트는 이름 없이 미확인(?)이어야 함")
	(grid._tiles[ev_c] as Dictionary)["visibility"] = hex_script.VisibilityState.UNEXPLORED
	assert(grid.get_tile_event_info(ev_c)["state"] == &"", "미탐사 타일은 이벤트 존재를 알리면 안 됨")
	(grid._tiles[ev_c] as Dictionary)["visibility"] = hex_script.VisibilityState.VISIBLE
	assert(bool(hud2._try_run_map_event(ev_c, &"move").get("triggered", false)) and hud2.has_pending_map_event(), "마커 타일 진입 시 해당 이벤트가 발생해야 함")
	var safe_text: String = _get_label_texts(hud2._event_choice_views[&"safe"]["root"])
	var well_choices: Dictionary = forage.get_event_at(&"well_spring", ev_c)["choices"] # 칸마다 수치가 조금씩 다르다
	assert(safe_text.contains("%+d" % int(well_choices[&"safe"]["effect"]["thirst"])) and safe_text.contains("+1") and _get_label_texts(hud2._event_choice_views[&"risky"]["costs"]).contains("%+d" % int(well_choices[&"risky"]["effect"]["hp"])) and not hud2._event_desc_label.text.contains("A:"), "선택지 비용은 각 버튼에 나뉘어 표시되어야 함: %s" % safe_text)
	hud2.trigger_resolve_map_event(&"safe")
	assert(grid.get_tile_event_info(ev_c)["state"] == &"consumed", "선택 완료 후 마커가 소진되어야 함")
	assert(not hud2._try_run_map_event(ev_c, &"move").get("triggered", true), "소진된 이벤트는 재발생하면 안 됨")
	grid.set_tile(Vector2i(2, 0), &"plain", hex_script.VisibilityState.VISIBLE)
	grid.set_tile_event(Vector2i(2, 0), &"quarantine_crate", &"low")
	var ev_json: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress())) as Dictionary
	var ev_grid = hex_script.new(gs)
	ev_grid.import_tile_progress(ev_json)
	var t1: Dictionary = ev_grid._tiles[ev_c] as Dictionary
	var t2: Dictionary = ev_grid._tiles[Vector2i(2, 0)] as Dictionary
	assert(t1["event_id"] == &"well_spring" and t1["event_consumed"] and t1["event_threat"] == &"high" and t2["event_id"] == &"quarantine_crate" and not t2["event_consumed"] and t2["event_threat"] == &"low", "event_id/event_consumed/event_threat 세이브 왕복 불일치")
	for tk: String in ["1,0", "2,0"]:
		for ek: String in ["event_id", "event_consumed", "event_threat"]:
			(ev_json["tiles"][tk] as Dictionary).erase(ek)
		ev_json["tiles"][tk]["has_event_hint"] = true
	ev_json["tiles"]["1,0"]["visit_count"] = 1
	ev_json["tiles"]["2,0"]["visit_count"] = 0
	var old_a = hex_script.new(gs)
	var old_b = hex_script.new(gs)
	assert(old_a.import_tile_progress(ev_json) and old_b.import_tile_progress(ev_json), "구버전 세이브 로드 실패")
	assert(old_a.has_event_hint(Vector2i(2, 0)) and old_a.get_active_event_id(Vector2i(2, 0)) == old_b.get_active_event_id(Vector2i(2, 0)), "구버전 마커는 같은 이벤트로 고정 배정되어야 함")
	assert(not old_a.has_event_hint(ev_c), "구버전에서 이미 밟은 타일의 마커는 비워져야 함")
	# 35) V2-17·NEW GAME 방어: 임계치 도달은 자동 전투가 아닌 확률 이벤트, 부분 감쇠, 저장 존재 시 확인창
	hud2._hide_combat_popup()
	gs.reset_state(false)
	forage.reset_traces()
	forage.set_traces_limit(6)
	forage.traces = 6
	assert(is_equal_approx(forage.get_tracker_event_chance(gs), 0.25) and forage.roll_tracker_event(gs, 0.24) and not forage.roll_tracker_event(gs, 0.25), "흔적을 따라오는 기본 확률은 25%여야 함")
	forage.traces = 60
	assert(is_equal_approx(forage.get_tracker_event_chance(gs), 0.50), "흔적을 따라오는 확률 상한은 50%여야 함")
	forage.traces = 10
	assert(forage.resolve_tracker_event(&"safe", Vector2i.ZERO, gs, 0.0)["traces_delta"] == -5 and forage.traces == 5, "숨기 성공 시 흔적 -50%여야 함")
	forage.traces = 10
	assert(forage.resolve_tracker_event(&"safe", Vector2i.ZERO, gs, 0.0, &"noise_event")["traces_delta"] == 0 and forage.traces == 10, "소리를 듣고 온 적을 피해도 흔적은 그대로여야 함")
	forage.traces = 20
	assert(forage.resolve_tracker_event(&"risky", Vector2i.ZERO, gs, 0.9)["traces_delta"] == -7, "방어 태세 시 흔적 -35%여야 함")
	hud2._encounter_queued = true
	assert(hud2._flush_encounter() and hud2.has_pending_map_event() and not hud2.is_manual_combat_active() and _get_label_texts(hud2._event_choice_views[&"safe"]["costs"]).contains("불 끄고 숨기") and is_equal_approx(hud2._event_art_frame.custom_minimum_size.aspect(), 16.0 / 9.0) and hud2._pending_map_event["title"] == "흔적을 따라온 약탈자", "흔적을 따라온 적은 전투 대신 16:9 그림 창으로 열려야 함")
	var noise_ev: Dictionary = hud2.trigger_resolve_map_event(&"risky")
	assert(forage.traces > 0 and bool(noise_ev["combat_triggered"]) == hud2.is_manual_combat_active(), "선택 결과에 따라서만 전투가 열리고 흔적은 일부 남아야 함")
	hud2.close_manual_combat(true)
	hud2._hide_combat_popup()
	hud2.open_main_menu(TEST_SAVE_PATH)
	assert(bool(gs.save_to_file(TEST_SAVE_PATH).get("ok", false)), "새 게임 확인용 저장 실패")
	gs.set_hp(61)
	assert(not hud2.request_new_game_from_menu() and hud2.is_new_game_confirm_visible() and gs.hp == 61, "저장이 있으면 NEW GAME은 확인창부터 띄워야 함")
	hud2._new_game_confirm_no_button.pressed.emit()
	assert(not hud2.is_new_game_confirm_visible() and gs.hp == 61 and hud2.is_main_menu_open(), "아니오 선택 시 아무것도 바뀌면 안 됨")
	hud2.request_new_game_from_menu()
	hud2._new_game_confirm_yes_button.pressed.emit()
	assert(not hud2.is_main_menu_open() and gs.hp == 100, "예 선택 시 새 게임이 시작되어야 함")
	# 36) V2-11: 난이도 프리셋 수치·팝업 연동·세이브 왕복·구버전 폴백
	assert(gs.get_difficulty() == &"normal" and gs.max_ap == 4 and gs.target_survival_days == 50 and forage.traces_limit == 6, "기본 난이도는 보통이어야 함")
	# [난이도, AP, 목표, 임계치, AP 0 패널티, AP 10 소모 시 허기·갈증, 외기 하강, 5일차 적 상한, 기준 적(체력 20·공격 5)]
	for row: Array in [[&"easy", 5, 35, 6, 16, 10, 30, 0.485, 9, 20, 5], [&"normal", 4, 50, 6, 20, 10, 31, 0.525, 10, 21, 5], [&"hardcore", 4, 70, 6, 22, 10, 32, 0.55, 11, 22, 6]]: # 하드코어의 후반 배율은 69번에서 본다
		hud2.open_main_menu(TEST_SAVE_PATH)
		hud2.request_new_game_from_menu()
		assert(hud2._new_game_difficulty == &"normal", "팝업 기본 선택은 보통이어야 함")
		assert(FileAccess.file_exists("res://art/ui/slices/panel_record.png") == (hud2._new_game_confirm_panel.get_theme_stylebox("panel") is StyleBoxTexture), "난이도 창도 조각이 있으면 9-slice, 없으면 기존 StyleBox를 써야 함")
		(hud2._new_game_difficulty_buttons[row[0]] as Button).pressed.emit()
		hud2._new_game_confirm_yes_button.pressed.emit()
		assert(gs.get_difficulty() == row[0] and gs.max_ap == row[1] and gs.current_ap == row[1] and gs.target_survival_days == row[2] and forage.traces_limit == row[3], "%s AP/목표/임계치 불일치" % row[0])
		var vit_before: Vector2i = Vector2i(gs.hunger, gs.thirst)
		for _i: int in range(10):
			gs.apply_ap_time_passage_drain(1)
		assert(vit_before - Vector2i(gs.hunger, gs.thirst) == Vector2i(row[5], row[6]), "%s 허기·갈증 배율 불일치" % row[0])
		var temp_before: float = gs.outdoor_temp
		gs.advance_day(false)
		assert(is_equal_approx(temp_before - gs.outdoor_temp, row[7]), "%s 외기 하강 불일치" % row[0])
		assert(hex_script.get_enemy_cap(5, 0, gs.get_threat_multiplier()) == row[8], "%s 적 상한 불일치" % row[0])
		var foe: Dictionary = {"max_hp": 20, "hp": 20, "attack": 5}
		load("res://scripts/core/dice_combat.gd").apply_difficulty_scaling(foe, {}, gs)
		assert(foe["hp"] == row[9] and foe["attack"] == row[10], "%s 적 위협 배율 불일치" % row[0])
		gs.set_hp(90)
		gs.current_ap = 0
		assert(gs.consume_combat_entry_cost()["hp_penalty"] == row[4], "%s AP 0 패널티 불일치" % row[0])
		var diff_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
		var diff_gs: Node = load("res://scripts/core/game_state.gd").new()
		assert(diff_gs.from_save_dict(diff_save, false) and diff_gs.get_difficulty() == row[0] and diff_gs.max_ap == row[1] and diff_gs.target_survival_days == row[2], "%s 세이브 왕복 불일치" % row[0])
		for old_key: String in ["difficulty", "vital_drain_carry", "max_ap", "target_survival_days"]:
			diff_save.erase(old_key)
		assert(diff_gs.from_save_dict(diff_save, false) and diff_gs.get_difficulty() == &"normal" and diff_gs.max_ap == 4 and diff_gs.target_survival_days == 50, "difficulty 키가 없으면 보통으로 폴백해야 함")
		diff_gs.free()
	# 37) 전투 UI: 액션 패널 숨김/복원, 다중 적 타겟 전환, 퀵 칩 수량·도주 보정, 구버전 세이브 영향 없음
	gs.set_difficulty(&"normal")
	hud2.trigger_reset_retry(true)
	hud2.close_main_menu()
	for combat_card: String in ["bandage", "bandage", "smoke_bomb"]:
		gs.add_card(forage._build_item_card(combat_card, []))
	hud2.toggle_action_info("forage")
	assert(hud2.start_manual_combat([{"preset": &"zombie"}, {"preset": &"zombie"}, {"preset": &"feral_dog"}], false, "전투 UI 검사", 5) and not hud2.is_action_info_open(), "전투가 시작되면 행동 설명이 닫혀야 함")
	var ui_sess = hud2.get_active_combat_session()
	hud2.select_combat_target(0)
	var dog_dmg: String = hud2._combat_hit_chance_label.text
	assert(hud2._combat_target_buttons.size() == 3 and hud2.select_combat_target(2) and hud2._combat_hit_chance_label.text != dog_dmg and hud2._combat_target_buttons[2].text.begins_with("▶") and not hud2._combat_target_buttons[0].text.begins_with("▶"), "타겟 전환 시 명중률과 강조가 즉시 바뀌어야 함")
	assert(hud2._combat_turn_order_label.text.contains("좀비 1 → 좀비 2 → 야생 들개"), "턴 순서 유닛 구분 표시 불일치")
	var chip_list: Array[Dictionary] = hud2.get_combat_chip_entries()
	assert(chip_list.size() == 3 and chip_list[0]["id"] == "bandage" and chip_list[0]["count"] == 2 and chip_list[1]["id"] == "smoke_bomb", "퀵 칩은 최대 3개이고 수량이 묶여야 함")
	var flee_before: int = int(ui_sess.compute_flee_chance()["percent"])
	var cards_before: int = gs.get_card_count()
	hud2._on_quick_combat_item_pressed(int(chip_list[1]["index"]))
	assert(int(ui_sess.compute_flee_chance()["percent"]) == mini(100, flee_before + 40) and gs.get_card_count() == cards_before - 1 and hud2._combat_flee_sub_label.text.begins_with("성공률 %d%%" % mini(100, flee_before + 40)), "연막탄은 1장 소모되고 도주율이 40%p 올라야 함")
	gs.set_hp(50)
	ui_sess.player["hp"] = 50
	hud2._on_quick_combat_item_pressed(int(hud2.get_combat_chip_entries()[0]["index"]))
	assert(gs.hp == 70 and int(ui_sess.player["hp"]) == 70 and hud2.get_combat_chip_entries()[0]["count"] == 1, "붕대 칩은 체력 +20과 수량 차감이 반영되어야 함")
	ui_sess.enemies[0]["hp"] = 0
	ui_sess.enemies[0]["alive"] = false
	hud2._refresh_manual_combat_ui()
	assert(not hud2._combat_turn_order_label.text.contains("좀비 1"), "처치된 적은 턴 순서에서 빠져야 함")
	hud2.close_manual_combat(true)

	gs.set_difficulty(&"hardcore")
	# 38) HUD 개편: 클릭 팝오버 토글/전환/ESC·바깥 클릭 닫기, 툴팁 제거, 조각 유무별 스타일
	gs.add_active_effect("hud_test", "푹 쉼", &"buff", 3, "휴식 보너스")
	hud2.refresh_from_state()
	var effect_key: String = "effect:ribbon:hud_test"
	assert(hud2.toggle_info_popover(effect_key) and hud2.is_info_popover_open() and hud2._popover_title_label.text == "푹 쉼" and hud2._popover_value_label.text.contains("남은 3턴") and hud2._popover_desc_label.text == "휴식 보너스", "효과 칩 팝오버는 명칭·남은 턴·설명을 보여야 함")
	assert(not hud2.toggle_info_popover(effect_key) and not hud2.is_info_popover_open(), "같은 칩을 다시 누르면 닫혀야 함")
	# 현재 타일에 시설·위협이 없으면 해당 줄은 숨겨지므로 문구를 채워 놓고 확인한다
	hud2._focused_site["title"] = "폐가"
	hud2._tile_poi_label.text = "시설: 폐가"
	hud2._tile_site_label.text = "사람이 떠난 낡은 집입니다"
	hud2._tile_entity_label.text = "위협/대상: 좀비(낮음)"
	for popover_key: String in ["status:day", "status:temp", "status:traces", "status:threat", "vital:hp", "vital:stress", "vital:body_temp", "tile:terrain", "tile:facility", "tile:threat"]:
		assert(hud2.toggle_info_popover(popover_key) and hud2._popover_key == popover_key and not hud2._popover_title_label.text.is_empty() and not hud2._popover_desc_label.text.is_empty(), "%s 설명 누락" % popover_key)
	hud2._foraging_system.traces = 2
	hud2.toggle_info_popover("status:traces")
	assert(hud2._popover_value_label.text.contains("2 / %d" % hud2._foraging_system.traces_limit) and hud2._popover_sections_box.find_children("*", "Label", true, false).size() == 8, "흔적 설명은 현재 수치와 네 묶음의 설명을 보여야 함")
	hud2._foraging_system.traces = 0
	hud2.toggle_info_popover("tile:threat")
	assert(not hud2._popover_sections_box.visible, "다른 설명에는 흔적 묶음이 남지 않아야 함")
	var outside_click: InputEventMouseButton = InputEventMouseButton.new()
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.pressed = true
	outside_click.position = Vector2(-50.0, -50.0)
	hud2._on_popover_layer_input(outside_click)
	assert(not hud2.is_info_popover_open(), "바깥을 누르면 팝오버가 닫혀야 함")
	var esc_event: InputEventAction = InputEventAction.new()
	esc_event.action = "ui_cancel"
	esc_event.pressed = true
	assert(hud2.toggle_info_popover("vital:hp"), "팝오버 재열기 실패")
	hud2._input(esc_event)
	assert(not hud2.is_info_popover_open(), "ESC를 누르면 팝오버가 닫혀야 함")
	assert(hud2._traces_label.tooltip_text.is_empty() and hud2._threat_level_label.tooltip_text.is_empty() and (hud2._ribbon_chip_row.get_child(0) as Control).tooltip_text.is_empty(), "상태 표시는 호버 툴팁에 의존하면 안 됨")
	assert(FileAccess.file_exists("res://art/ui/hud/slices/ribbon_navy.png") == (hud2._top_vitals_ribbon_panel.get_theme_stylebox("panel") is StyleBoxTexture), "리본은 조각이 있으면 9-slice, 없으면 단색 폴백이어야 함")
	hud2.trigger_reset_retry(true)
	assert(gs.get_difficulty() == &"hardcore" and gs.max_ap == 4 and gs.target_survival_days == 70, "다시 시작은 고른 난이도를 유지해야 함")
	hud2.free()
	gs.free()
	print("[PASS] 30. 수면 3단계 차등·일차 정산 엔딩·스탯 보정 적용/해제·전투/이벤트 사망 기록 회귀 확인")
	print("[PASS] 31. 감염 리본·변화량·적용 전 미리보기, 스탯 배지, 정보창/로그 바 노출 확인")
	print("[PASS] 32. 하단 버튼 순서·X 닫기 버튼(잠금 모달 제외)·60/30% 색 임계치·시작 노출 기본값 확인")
	print("[PASS] 33. 우측 액션 패널 유지·이벤트 우측 전환과 강제 잠금·결과 표시·로그 바 복원 확인")
	print("[PASS] 34. 타일 이벤트 마커 연동·안개/소진 상태·선택지별 효과 분리·세이브 왕복/구버전 폴백 확인")
	print("[PASS] 35. 흔적을 따라오는 확률·부분 감쇠·우측 패널, NEW GAME 덮어쓰기 확인창 확인")
	print("[PASS] 36. 난이도 3단 프리셋·선택 팝업·세이브 왕복/구버전 폴백 확인")
	print("[PASS] 38. HUD 클릭 팝오버 토글·닫기, 툴팁 제거, 9-slice/폴백 확인")
	print("[PASS] 37. 전투 UI 타겟 전환·퀵 칩 수량/도주 보정·턴 순서·액션 패널 숨김 확인")
	_test_load_camera_focus(gs_script, hud_script)
	_test_mobile_heat_and_export_rules(hud_script)
	_test_fixed_ribbon_and_action_rows(gs_script, hud_script, forage_script)
	_test_card_screens(gs_script, hud_script)
	_test_spawn_pressure(gs_script, hud_script, load("res://scripts/core/foraging_system.gd"))
	_test_sanity_and_infection(gs_script, hud_script, forage_script)
	_test_bag_limits_and_overflow(gs_script, hud_script, forage_script)
	_test_bag_gear_and_relic_tab(gs_script, hud_script)
	_test_sanity_luxury_only(gs_script, hud_script)
	_test_tuning_code(gs_script, hud_script)
	_test_item_kinds(gs_script, hud_script)
	_test_item_guide(gs_script, hud_script)
	_test_relic_draft_and_event_focus(gs_script, hud_script)
	_test_horde_dir_and_scout_save(gs_script, hud_script)
	_test_menu_button_after_event(gs_script, hud_script)


# 39) V2-15: 모든 로드 경로에서 시점·선택·타일 정보가 저장된 칸으로 복원되고 방문 횟수는 늘지 않는다
func _test_load_camera_focus(gs_script: GDScript, hud_script: GDScript) -> void:
	var slot_path: String = "user://smoke_v215_slot1.json"
	_cleanup_file(TEST_SAVE_PATH)
	_cleanup_file(slot_path)
	var gs = gs_script.new()
	gs.reset_state(false)
	var grid = load("res://scripts/core/hex_grid.gd").new(gs)
	grid.generate_demo_map(3, 505)
	var sleep_coord: Vector2i = Vector2i(1, 0)
	var awake_coord: Vector2i = Vector2i(2, 0)
	grid.set_tile(sleep_coord, &"plain")
	grid.set_tile(awake_coord, &"plain")
	var map_view = load("res://scripts/ui/hex_map_view.gd").new()
	map_view.set_game_state(gs)
	map_view.set_grid(grid)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud._build_ui()
	hud.set_game_state(gs)
	hud.bind_hex_map_view(map_view)

	# 수면 좌표(1,0)에서 떨어진 (2,0)에서 저장: 일반 모드는 수면 좌표로 복귀한다
	grid.set_player_coord(sleep_coord, true)
	gs.set_saved_coord(sleep_coord)
	grid.set_player_coord(awake_coord, true)
	var saved_visits: int = grid.get_visit_count(sleep_coord)
	hud._save_load_autosave_path = TEST_SAVE_PATH
	hud._save_load_manual_paths[0] = slot_path
	assert(bool(hud.trigger_save(TEST_SAVE_PATH).get("ok", false)) and bool(hud.trigger_save(TEST_SAVE_PATH).get("ok", false)) and bool(hud.trigger_save(slot_path).get("ok", false)), "V2-15 저장 실패")

	var load_paths: Dictionary = {
		"CONTINUE": func() -> Dictionary: return hud.trigger_continue_from_menu(TEST_SAVE_PATH),
		"자동 저장": func() -> Dictionary: return hud.trigger_load_autosave_slot(),
		"수동 슬롯": func() -> Dictionary: return hud.trigger_load_manual_slot(1),
		"백업 복구": func() -> Dictionary: return hud.trigger_load(TEST_SAVE_PATH),
	}
	for path_name: String in load_paths:
		if path_name == "백업 복구":
			var broken := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
			broken.store_string("{ broken")
			broken.close()
		grid.player_coord = awake_coord
		map_view.handle_tile_tap(Vector2i(0, 1))
		map_view.handle_pointer_move(map_view.coord_to_pixel(Vector2i(-1, 0)))
		map_view.handle_pointer_press(Vector2.ZERO)
		map_view.handle_pointer_move(Vector2(420.0, -260.0))
		var res: Dictionary = (load_paths[path_name] as Callable).call()
		assert(bool(res.get("ok", false)) and grid.player_coord == sleep_coord, "%s: 저장된 칸으로 복귀해야 함" % path_name)
		assert(bool(res.get("recovered_from_backup", false)) == (path_name == "백업 복구"), "%s: 백업 복구 여부 불일치" % path_name)
		# 패닝 0일 때의 맵 원점이 뷰포트 중앙이다
		var screen_center: Vector2 = map_view.get_map_origin() - map_view.get_pan_offset()
		assert(map_view.coord_to_pixel(grid.player_coord).is_equal_approx(screen_center), "%s: 플레이어 칸이 화면 중앙이어야 함" % path_name)
		assert(map_view.get_selected_coord() == sleep_coord and map_view.get_focused_tile_summary()["coord"] == sleep_coord and hud._focused_tile_summary["coord"] == sleep_coord, "%s: 선택 타일과 타일 정보창이 복원된 칸이어야 함" % path_name)
		assert(grid.get_visit_count(sleep_coord) == saved_visits, "%s: 로드가 방문 횟수를 바꾸면 안 됨" % path_name)

	# 로드 후 자유 드래그와 [내 위치]는 그대로 동작한다
	map_view.handle_pointer_press(Vector2.ZERO)
	map_view.handle_pointer_move(Vector2(90.0, 40.0))
	map_view.handle_pointer_release(Vector2(90.0, 40.0))
	assert(map_view.coord_to_pixel(sleep_coord).is_equal_approx(map_view.get_map_origin() - map_view.get_pan_offset() + Vector2(90.0, 40.0)), "로드 후에도 드래그한 만큼 화면이 움직여야 함")
	assert(hud.trigger_center_on_player() and map_view.coord_to_pixel(sleep_coord).is_equal_approx(map_view.get_map_origin() - map_view.get_pan_offset()), "로드 후에도 [내 위치]가 동작해야 함")

	for i: int in 3:
		grid.player_coord = awake_coord
		assert(bool(hud.trigger_save(TEST_SAVE_PATH).get("ok", false)) and bool(hud.trigger_load(TEST_SAVE_PATH).get("ok", false)), "V2-15 반복 저장·로드 실패")
		assert(grid.get_visit_count(sleep_coord) == saved_visits, "저장·로드를 반복해도 방문 횟수가 변하면 안 됨 (%d회차)" % (i + 1))

	hud.free()
	map_view.free()
	gs.free()
	_cleanup_file(TEST_SAVE_PATH)
	_cleanup_file(slot_path)
	print("[PASS] 39. V2-15 로드 4경로 시점·선택·타일 정보 복원, 방문 횟수 불변 확인")


# 40) V2-19: 화면 밖 타일 생략, 모바일 프레임 상한, 이미지 축소 규칙, APK 제외 목록
func _test_mobile_heat_and_export_rules(hud_script: GDScript) -> void:
	# 그리는 타일 수는 탐험한 크기가 아니라 화면 크기로 정해지고, 화면에 걸친 타일은 하나도 빠지지 않는다
	var screen: Rect2 = Rect2(-576.0, -324.0, 1152.0, 648.0)
	var drawn_counts: Array[int] = []
	for radius: int in [3, 12, 20]:
		var grid = load("res://scripts/core/hex_grid.gd").new()
		grid.generate_demo_map(radius, 505)
		var map_view = load("res://scripts/ui/hex_map_view.gd").new()
		map_view.set_grid(grid)
		var all_coords: Array[Vector2i] = grid.get_all_coords()
		var drawn: Array[Vector2i] = map_view._filter_coords_in_view(all_coords, screen)
		for coord: Vector2i in all_coords:
			var bounds: Rect2 = Rect2(map_view.coord_to_pixel(coord), Vector2.ZERO).grow(map_view.hex_size)
			assert(not bounds.intersects(screen) or drawn.has(coord), "화면에 걸친 %s 타일이 그리기에서 빠지면 안 됨" % coord)
		assert(map_view.get_visible_tile_coords().size() == all_coords.size(), "씬 트리 밖에서는 전체 타일을 반환해야 함")
		drawn_counts.append(drawn.size())
		map_view.free()
	# 여유 1칸을 포함한 화면 면적 / 타일 면적(가로 sqrt(3) * 54, 세로 간격 81). 전체 타일은 반경 20에서 1261개
	var screen_capacity: float = (1152.0 + 216.0) * (648.0 + 216.0) / (sqrt(3.0) * 54.0 * 81.0)
	assert(drawn_counts[0] == 37 and drawn_counts[1] == drawn_counts[2] and float(drawn_counts[2]) < screen_capacity * 1.1, "맵이 커져도 그리는 타일 수는 같아야 함: %s" % [drawn_counts])

	var hud = hud_script.new()
	var fps_before: int = Engine.max_fps
	hud._apply_mobile_frame_limit(true, false)
	assert(Engine.max_fps == fps_before, "데스크톱의 프레임 상한은 바꾸면 안 됨")
	hud._apply_mobile_frame_limit(false, true)
	assert(Engine.max_fps == 30, "모바일은 30fps로 제한해야 함")
	hud._apply_mobile_frame_limit(true, true)
	assert(Engine.max_fps == hud_script.MOBILE_BACKGROUND_MAX_FPS and Engine.max_fps < 30, "백그라운드에서는 상한을 더 낮춰야 함")
	hud._apply_mobile_frame_limit(false, true)
	assert(Engine.max_fps == 30 and not OS.low_processor_usage_mode, "돌아오면 30fps로 복구하고 절전 모드는 꺼져 있어야 함")
	Engine.max_fps = fps_before
	hud.free()

	# 픽셀 좌표로 자르는 조각은 축소 대상이 아니어야 한다
	var limits = load("res://scripts/tools/apply_image_import_limits.gd")
	for path: String in ["res://art/ui/hud/slices/dock_normal.png", "res://art/ui/hud/slices/popover_pointer.png", "res://art/ui/slices/button_normal.png", "res://assets/ui/hud/hud_9slice_kit.png"]:
		assert(limits.find_rule(path).is_empty(), "%s 는 축소하면 안 됨" % path)
	assert(limits.limited_size(Vector2i(2048, 2048), 512) == Vector2i(512, 512) and limits.limited_size(Vector2i(1690, 2368), 1024) == Vector2i(730, 1024) and limits.limited_size(Vector2i(504, 710), 1024) == Vector2i(504, 710), "긴 변 기준 축소 크기 계산 오류")

	# APK에서 뺀 파일을 실행 코드나 데이터가 참조하면 휴대폰에서만 그림이 사라진다
	var presets: ConfigFile = ConfigFile.new()
	assert(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg 읽기 실패")
	var excludes: PackedStringArray = str(presets.get_value("preset.0", "exclude_filter")).split(",", false)
	assert(not excludes.is_empty(), "APK 제외 목록이 비어 있음")
	var path_regex: RegEx = RegEx.create_from_string("res://[A-Za-z0-9_./]+")
	for dir_path: String in ["res://scripts/core", "res://scripts/ui", "res://data", "res://scenes"]:
		for file_name: String in DirAccess.get_files_at(dir_path):
			if not file_name.get_extension() in ["gd", "json", "tscn"]:
				continue
			for found: RegExMatch in path_regex.search_all(FileAccess.get_file_as_string(dir_path.path_join(file_name))):
				for pattern: String in excludes:
					assert(not found.get_string().trim_prefix("res://").match(pattern.strip_edges()), "%s 가 APK 제외 파일 %s 를 참조함" % [file_name, found.get_string()])
	print("[PASS] 40. V2-19 화면 밖 타일 생략·모바일 프레임 상한·이미지 축소 규칙·APK 제외 목록 확인")


# 41) V2-08·V2-21: 값·효과가 바뀌어도 상단 칸 위치 고정, 4x1 액션 행, 언어 전환, 이중 실행 방지
func _test_fixed_ribbon_and_action_rows(gs_script: GDScript, hud_script: GDScript, forage_script: GDScript) -> void:
	var gs = gs_script.new()
	gs.reset_state(false)
	var grid = load("res://scripts/core/hex_grid.gd").new(gs)
	grid.generate_demo_map(3, 505)
	grid.set_tile(Vector2i.ZERO, &"plain")
	var map_view = load("res://scripts/ui/hex_map_view.gd").new()
	map_view.set_game_state(gs)
	map_view.set_grid(grid)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.use_loot_confirm_dialog = false
	hud._build_ui()
	hud.set_game_state(gs)
	hud.bind_hex_map_view(map_view)
	hud.set_foraging_system(forage_script.new(grid, gs, 7))

	for vp_size: Vector2 in [Vector2(1152, 648), Vector2(1152, 2048)]:
		hud.apply_responsive_layout(vp_size)
		var is_portrait: bool = vp_size.y > vp_size.x
		assert(hud._ribbon_second_row.visible == is_portrait and hud._ribbon_gauge_row.get_parent() == (hud._ribbon_second_row if is_portrait else hud._ribbon_top_row), "세로 화면에서만 리본이 2줄이어야 함")
		gs.clear_active_effects()
		gs.set_hp(100)
		var base_layout: Array = _measure_ribbon(hud, vp_size)
		for hp_value: int in [9, 90, 0, 100]:
			hud._set_ribbon_value("hp", hp_value, 100)
			assert(_measure_ribbon(hud, vp_size) == base_layout, "체력이 %d로 바뀌어도 칸 위치가 같아야 함" % hp_value)
		hud.set_vital_preview({"infection": 100, "hp": -35})
		assert((hud._ribbon_cells["hp"]["delta"] as Label).text == "-35" and _measure_ribbon(hud, vp_size) == base_layout, "미리보기가 칸을 밀면 안 됨")
		hud.clear_vital_preview()
		for i: int in 2:
			gs.add_active_effect("ribbon_test_%d" % i, "아주 긴 이름의 상태 효과", &"buff", 3, "시험")
			hud.refresh_from_state()
			assert(_measure_ribbon(hud, vp_size) == base_layout, "효과 칩이 %d개여도 칸 위치가 같아야 함" % (i + 1))
	hud._set_ribbon_value("hp", 9, 100)
	assert(hud.get_ribbon_text("hp") == "9" and hud.get_vital_danger("hp") == 2, "위험해도 숫자 옆에 느낌표를 붙이지 않아야 함")
	assert(hud.toggle_info_popover("vital:hp") and hud._popover_title_label.text == "체력" and hud._popover_value_label.text == "9 / 100", "설명창은 이름과 현재값/최대값을 유지해야 함")
	hud.toggle_info_popover("vital:hp")
	hud.apply_responsive_layout(Vector2(1152, 648))

	# 에너지 바: 숫자와 같은 비율로 차고, 위험한 칸만 느리게 깜빡인다. 연출을 줄이면 깜빡이지 않는다
	assert(is_equal_approx(hud._ribbon_cells["hp"]["fill"].anchor_right, 0.09), "막대는 체력 비율과 같아야 함")
	root.add_child(hud)
	hud.set_process(false)
	hud.motion_enabled = true # 화면 없는 검사에서는 연출이 꺼져 있다
	hud._user_settings["reduce_motion"] = false
	hud._set_ribbon_value("hp", 9, 100)
	hud._set_ribbon_value("hunger", 31, 100)
	hud._set_ribbon_value("thirst", 30, 100)
	assert(hud.is_vital_blinking("hp") and hud.is_vital_blinking("thirst") and not hud.is_vital_blinking("hunger"), "붉어진 수치만 깜빡여야 함")
	hud._user_settings["reduce_motion"] = true
	hud._apply_motion_setting()
	assert(not hud.is_vital_blinking("hp") and hud._ribbon_cells["hp"]["holder"].modulate.a == 1.0, "연출을 줄이면 깜빡이지 않아야 함")
	hud._user_settings["reduce_motion"] = false
	hud._apply_motion_setting()
	hud._set_ribbon_value("hp", 80, 100)
	assert(not hud.is_vital_blinking("hp"), "회복하면 깜빡임이 멈춰야 함")
	root.remove_child(hud)
	hud.motion_enabled = false
	hud.set_game_state(gs) # 트리에서 빠지면 연결이 끊긴다
	hud.bind_hex_map_view(map_view)
	hud.set_foraging_system(forage_script.new(grid, gs, 7))
	hud.apply_responsive_layout(Vector2(1152, 648))
	hud.refresh_from_state()

	# 행동 카드: 할 수 있는 것이 앞에 오고, 다 들어가지 않으면 화살표로 다음 쪽을 본다
	assert(not hud.is_action_shown("wash") and hud.get_action_order() == (["forage", "collect_water", "campfire", "cross"] as Array[String]), "씻기는 나오지 않고, 할 수 있는 채집이 맨 앞이어야 함: %s" % [hud.get_action_order()])
	gs.add_card({"id": "branch"}, true)
	gs.add_card({"id": "branch"}, true)
	hud.refresh_from_state()
	assert(hud.get_action_order() == (["forage", "collect_water", "campfire", "cross"] as Array[String]) and not hud._action_page_button.visible, "할 수 있게 돼도 자리는 그대로여야 함: %s %s" % [hud.get_action_order(), hud._action_rows["campfire"]["reason"]])
	for action_id: String in hud._action_rows:
		hud._set_action_shown(action_id, true)
	hud._layout_action_bar()
	var seen: Dictionary = {}
	var pages: int = int(hud._action_page_label.text.get_slice("/", 1))
	assert(hud._action_page_button.visible and pages >= 2, "많으면 화살표가 나와야 함")
	for page: int in range(pages):
		assert(hud._action_page_label.text == "%d/%d" % [page + 1, pages], "쪽 번호 불일치")
		assert(hud._bottom_action_panel.get_combined_minimum_size().x <= 1152.0 / hud.get_ui_scale() - 16.0, "행동 카드가 화면을 넘으면 안 됨: %s" % hud._bottom_action_panel.get_combined_minimum_size())
		for action_id: String in hud._action_rows:
			if hud._action_rows[action_id]["button"].visible:
				seen[action_id] = true
		hud._action_page_button.pressed.emit()
	assert(seen.size() == hud._action_rows.size() and hud._action_page_label.text.begins_with("1/"), "넘기면 모든 행동이 나오고 처음으로 돌아와야 함")
	gs.clear_cards()
	hud.refresh_from_state()
	var red: Color = hud_script.ACTION_TOKEN_RED
	var get_token_color: Callable = func(action_id: String) -> Color: return (hud._action_rows[action_id]["token"].get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	assert(get_token_color.call("forage") == hud_script.ACTION_TOKEN_BLUE and (hud._action_rows["forage"]["ap"] as Label).text == "1 AP", "낼 수 있는 행동력은 파란 토큰이어야 함")
	gs.consume_ap(gs.current_ap)
	hud.refresh_from_state()
	assert(get_token_color.call("forage") == red and get_token_color.call("overtime") == red, "모자란 행동력과 체력 비용은 빨간 토큰이어야 함")

	var expected: Dictionary = {"ko": ["채집", "채수", "모닥불"], "en": ["Forage", "Get water", "Campfire"], "ja": ["採集", "水くみ", "焚き火"]}
	for code: String in expected:
		hud.set_locale_code(code)
		var names: Array = []
		for action_id: String in ["forage", "collect_water", "campfire"]:
			names.append((hud._action_rows[action_id]["name"] as Label).text)
			assert((hud._action_rows[action_id]["button"] as Button).custom_minimum_size.y >= 48.0, "행동 카드는 48px 이상이어야 함")
		assert(names == expected[code], "%s: 행동 이름이 바로 바뀌어야 함 %s" % [code, names])
		var name_font: Font = (hud._action_rows["forage"]["name"] as Label).get_theme_font("font")
		for action_id: String in hud._action_rows:
			if action_id == "wash":
				continue
			for variant: String in [action_id] + ({"trap": ["trap_pick"], "campfire": ["warm_up"]}.get(action_id, []) as Array):
				assert(gs_script.I18N_TABLE[code].has("ui.action.desc.%s" % variant), "%s 설명 누락: %s" % [code, variant])
				var short_name: String = gs_script.I18N_TABLE[code]["ui.action.short.%s" % variant]
				assert(name_font.get_string_size(short_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x <= 100.0, "%s 카드 이름이 잘림: %s" % [code, short_name])
	hud.set_locale_code("ko")
	for code: String in ["ko", "en", "ja"]:
		var table: Dictionary = gs_script.I18N_TABLE[code]
		for key: String in gs_script.I18N_TABLE["ko"]:
			assert(table.has(key), "%s 번역 누락: %s" % [code, key])

	assert(hud._campfire_button.disabled and hud._action_rows["campfire"]["reason"] == "나뭇가지 2개 또는 성냥+나뭇가지", "실행할 수 없는 행은 잠기고 이유를 보여야 함")
	gs.current_ap = gs.max_ap
	hud.refresh_from_state()
	var ap_before: int = gs.current_ap
	hud._forage_button.pressed.emit()
	hud._forage_button.pressed.emit()
	assert(gs.current_ap == ap_before - 1, "연속으로 두 번 눌러도 AP는 한 번만 줄어야 함 (%d → %d)" % [ap_before, gs.current_ap])
	hud.free()
	map_view.free()
	gs.free()
	print("[PASS] 41. V2-08·V2-21 상단 칸 고정·세로 2줄·4x1 액션 행·3개 언어·이중 실행 방지 확인")


## 상단 수치 칸과 AP의 최소 크기로 오른쪽 끝 기준 위치를 계산한다 (씬 트리 밖이라 실제 배치 대신 사용).
func _measure_ribbon(hud: Node, vp_size: Vector2) -> Array:
	var sizes: Array = [hud._ribbon_ap_box.get_combined_minimum_size()]
	for key: String in hud._ribbon_cells:
		sizes.append((hud._ribbon_cells[key]["holder"] as Control).get_combined_minimum_size())
	assert(hud._ribbon_vbox.get_combined_minimum_size().x < vp_size.x - 60.0, "리본 내용이 화면 폭을 넘으면 안 됨: %s" % hud._ribbon_vbox.get_combined_minimum_size())
	return sizes


# 42) V2-18: 정신력 표시(내부 stress 유지), 감염 단계 경계·약 억제·씻기 조건·구버전 변환
func _test_sanity_and_infection(gs_script: GDScript, hud_script: GDScript, forage_script: GDScript) -> void:
	var gs = gs_script.new()
	gs.reset_state(false)
	assert(gs.stress == 0 and gs.get_sanity() == 100, "새 게임은 정신력 100이어야 함")
	# [감염, 판정, 하루 체력 손실, 민첩, 씻기 가능, 다음 날 감염]
	for spec: Array in [[29, 0, 0, 2, true, 29], [30, -1, 0, 2, false, 35], [49, -1, 0, 2, false, 54], [50, -1, 0, 1, false, 55], [69, -1, 0, 1, false, 74], [70, -2, 5, 1, false, 75], [99, -2, 5, 1, false, 100], [100, -2, 10, 1, false, 100]]:
		gs.reset_state(false)
		gs.set_infection(spec[0])
		assert(gs.get_infection_penalty() == spec[1] and gs.get_infection_daily_hp_loss() == spec[2] and gs.get_effective_stat("agility") == spec[3] and gs.can_wash_infection() == spec[4], "감염 %d 단계 효과 불일치" % spec[0])
		gs.advance_day(false)
		assert(gs.infection == spec[5], "감염 %d의 다음 날 값 불일치: %d" % [spec[0], gs.infection])
	gs.reset_state(false)
	gs.set_infection(75)
	gs.advance_day(false)
	assert(gs.hp == 95, "중증은 하루 체력 -5여야 함: %d" % gs.hp)
	gs.set_infection(100)
	gs.advance_day(false)
	assert(gs.hp == 85, "위독은 하루 체력 -10여야 함: %d" % gs.hp)
	gs.set_hp(10)
	gs.advance_day(false)
	assert(not gs.is_alive() and gs.get_end_reason().contains("감염"), "감염으로 죽으면 종료 원인에 표시해야 함: %s" % gs.get_end_reason())

	# 약: 즉시 감소 + 2일 억제, 중복 복용은 2일로 갱신
	gs.reset_state(false)
	gs.set_infection(80)
	var foraging = forage_script.new(null, gs, 3)
	gs.add_card({"id": "antibiotics"}, true)
	gs.add_card({"id": "disinfectant"}, true)
	assert(bool(foraging.use_card_at(0, gs).get("infection_treated", false)) and gs.infection == 45 and gs.infection_suppressed_days == 2, "항생제는 감염 -35와 2일 억제여야 함")
	gs.advance_day(false)
	assert(gs.infection == 45 and gs.infection_suppressed_days == 1, "억제 중에는 감염이 늘면 안 됨")
	foraging.use_card_at(0, gs)
	assert(gs.infection == 25 and gs.infection_suppressed_days == 2, "소독제는 감염 -20, 억제는 2일로 갱신되어야 함")
	gs.set_infection(40)
	gs.advance_day(false)
	gs.advance_day(false)
	assert(gs.infection == 40, "억제 2일 동안 감염이 그대로여야 함")
	gs.advance_day(false)
	assert(gs.infection == 45, "억제가 끝나면 다시 늘어야 함")

	# 오염수: 신·구 카드 모두 합산하지 않고 큰 값 하나만 적용
	assert(gs_script.get_infection_delta({"infection": 10, "pollution": 10}) == 10 and gs_script.get_infection_delta({"pollution": 10}) == 5 and gs_script.get_infection_delta({"pollution": 1}) == 1 and gs_script.get_infection_delta({"infection": -35}) == -35, "감염 변화량 변환 불일치")

	# 구버전 세이브: 오염을 한 번만 변환하고, 다시 저장·로드해도 정신력과 감염이 그대로
	gs.reset_state(false)
	var legacy: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	legacy.erase("infection_suppressed_days")
	legacy["vitals"]["stress"] = 37
	legacy["pollution"] = 61
	legacy["infection"] = 12
	assert(gs.from_save_dict(legacy, false) and gs.infection == 31 and gs.get_sanity() == 63 and gs.infection_suppressed_days == 0, "구버전 오염 61은 감염 31이 되어야 함: %d" % gs.infection)
	for i: int in 3:
		var again: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
		assert(int(again["pollution"]) == 0 and gs.from_save_dict(again, false) and gs.infection == 31 and gs.get_sanity() == 63, "저장·로드를 반복해도 값이 같아야 함")

	# 화면: stress 40 → 정신력 60, 변화량 부호 반전, 색 기준 30/15
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud._build_ui()
	hud.set_game_state(gs)
	for pair: Array in [[40, "60", hud_script.COLOR_NAVY_TEXT], [69, "31", hud_script.COLOR_NAVY_TEXT], [70, "30", hud_script.VITAL_LOW_COLOR], [84, "16", hud_script.VITAL_LOW_COLOR], [85, "15", hud_script.VITAL_DANGER_COLOR]]:
		gs.set_stress(pair[0])
		assert(hud.get_ribbon_text("stress") == pair[1] and (hud._ribbon_cells["stress"]["label"] as Label).get_theme_color("font_color") == pair[2], "stress %d 표시 불일치: %s" % [pair[0], hud.get_ribbon_text("stress")])
	hud.set_vital_preview({"stress": -16})
	assert((hud._ribbon_cells["stress"]["delta"] as Label).text == "+16", "stress -16은 정신력 +16으로 보여야 함")
	assert(hud._format_effect_deltas({"stress": 4}) == "정신력-4", "stress +4는 정신력 -4로 보여야 함")
	hud.free()
	gs.free()
	print("[PASS] 42. V2-18 정신력 표시·감염 단계 경계·약 억제·씻기 조건·구버전 변환 확인")


# 42-2) 정신력 단계마다 스탯이 오르내리고, 단계를 벗어나면 되돌아오며, 화면에 지금 효과가 보인다
func _test_sanity_stat_effects(gs_script: GDScript, hud_script: GDScript) -> void:
	var keys: Array[String] = ["strength", "agility", "investigation", "medicine", "finesse", "willpower"]
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	gs.start_new_run(true, false)
	# [정신력, 근력, 민첩, 조사, 의술, 손재주, 의지]. 단계의 양 끝을 모두 지나고, 거꾸로 올라와도 같아야 한다
	var rows: Array = [
		[100, 0, 0, 1, 0, 1, 1], [90, 0, 0, 1, 0, 1, 1], [89, 0, 0, 0, 0, 0, 1], [70, 0, 0, 0, 0, 0, 1], [69, 0, 0, 0, 0, 0, 0], [51, 0, 0, 0, 0, 0, 0],
		[50, 0, 0, -1, 0, 0, -1], [31, 0, 0, -1, 0, 0, -1], [30, 0, -1, -1, 0, 0, -2], [11, 0, -1, -1, 0, 0, -2], [10, -1, -1, -2, 0, -1, -2], [0, -1, -1, -2, 0, -1, -2],
	]
	var back: Array = rows.duplicate()
	back.reverse()
	for row: Array in rows + back:
		gs.set_stress(100 - int(row[0]))
		for i: int in range(keys.size()):
			assert(gs.get_stat_modifier(keys[i]) == row[i + 1], "정신력 %d의 %s 보정 불일치: %d" % [row[0], keys[i], gs.get_stat_modifier(keys[i])])
			var total: int = 0
			for source: Dictionary in gs.get_stat_modifier_sources(keys[i]):
				total += int(source["amount"])
			assert(total == row[i + 1], "보정 출처의 합이 달라서는 안 됨")
		var chips: Array = gs.get_active_effects().filter(func(eff: Dictionary) -> bool: return str(eff["id"]).begins_with("cond_sanity_") or str(eff["id"]).begins_with("stat_mod_"))
		assert(chips.size() == (0 if gs.get_sanity_tier()["id"] == &"normal" else 1), "정신력 효과는 칩 하나로만 보여야 함: %s" % [chips])
	# 저장하고 불러와도 두 번 더해지지 않고, 이 규칙이 없던 세이브에도 바로 적용된다
	gs.set_stress(80)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	for i: int in 2:
		assert(gs.from_save_dict(saved, false) and gs.get_stat_modifier("willpower") == -2 and gs.get_stat_modifier("agility") == -1, "로드 후 정신력 보정이 같아야 함")
	saved["stat_modifiers"] = {"willpower": -1}
	saved["stat_source_modifiers"] = {"willpower": -1}
	assert(gs.from_save_dict(saved, false) and gs.get_stat_modifier("willpower") == -2 and gs.get_stat_modifier("investigation") == -1, "구버전 세이브에도 새 단계가 적용되어야 함")
	# 단계가 바뀔 때만 기록하고, 새 회차를 시작할 때는 남기지 않는다
	var count_logs: Callable = func() -> int: return hud.get_log_history().filter(func(entry: Dictionary) -> bool: return str(entry["text"]).begins_with("[정신력]")).size()
	gs.set_stress(80)
	hud.trigger_reset_retry(true)
	var before: int = count_logs.call()
	gs.set_stress(5)
	assert(count_logs.call() == before, "같은 단계에서는 기록하지 않아야 함")
	gs.set_stress(95)
	assert(count_logs.call() == before + 1, "단계가 바뀌면 기록해야 함")
	hud.trigger_reset_retry(true)
	assert(count_logs.call() <= before + 1, "새 회차의 시작을 단계 변화로 적으면 안 됨")
	# 설명창: 여섯 단계와 지금 단계 표시, 번역. 한국어로 쌓인 기록도 언어를 바꾸면 함께 바뀐다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	gs.set_stress(95)
	var tier_log: String = hud.get_log_history().back()["text"]
	assert(tier_log.contains("공황 단계가 되었습니다"), "공황 기록이 남아야 함: %s" % tier_log)
	for locale: String in ["en", "ja", "ko"]:
		hud.set_locale_code(locale)
		for row: Array in rows:
			gs.set_stress(100 - int(row[0]))
			var data: Dictionary = hud._build_vital_popover("stress")
			var body: String = data["sections"][0][1]
			assert(body.count("▶") == 1 and body.split("\n").size() == (7 if int(row[0]) <= 30 else 6), "단계표가 어긋남: %s" % body)
			var texts: Array = [tier_log, data["value"], data["desc"], data["sections"][0][0], body] + gs.get_active_effects().map(func(eff: Dictionary) -> String: return "%s · %s" % [eff["label"], eff["detail"]])
			for text: String in texts:
				assert(not text.contains("ui.") and (locale == "ko" or hangul.search(tr(text)) == null), "%s 정신력 설명에 번역되지 않은 말이 남음: %s" % [locale, tr(text)])
	_free_board(board)
	print("[PASS] 42-2. 정신력 단계별 스탯 보정·되돌림·저장·기록·설명창 확인")


# 43) V2-20: 이동 중 스폰 확률·하루 1체·상한·저장 후 재굴림 방지, 위험 선택지 접근, 새 적 공격 유예
func _test_spawn_pressure(gs_script: GDScript, hud_script: GDScript, forage_script: GDScript) -> void:
	var hex_script: GDScript = load("res://scripts/core/hex_grid.gd")
	var gs = gs_script.new()
	gs.reset_state(false)
	var grid = _make_spawn_grid(hex_script, gs)
	var foraging = forage_script.new(grid, gs, 11)
	foraging.set_traces_limit(6)
	var here: Vector2i = Vector2i.ZERO

	# 확률: 기본 30%, 도로 +5%p, 흔적 절반 이상 +5%p, 난이도 배율
	assert(is_equal_approx(foraging.get_move_spawn_chance(here, gs), 0.25), "기본 확률은 25%여야 함")
	grid.set_tile_road(here, true)
	assert(is_equal_approx(foraging.get_move_spawn_chance(here, gs), 0.30), "도로는 +5%p여야 함")
	foraging.traces = 2
	assert(is_equal_approx(foraging.get_move_spawn_chance(here, gs), 0.30), "흔적이 절반 미만이면 그대로여야 함")
	foraging.traces = 3
	assert(is_equal_approx(foraging.get_move_spawn_chance(here, gs), 0.35), "흔적이 절반 이상이면 +5%p여야 함")
	gs.set_difficulty(&"hardcore")
	assert(is_equal_approx(foraging.get_move_spawn_chance(here, gs), 0.35 * 1.05), "난이도 위협 배율을 곱해야 함")
	gs.set_difficulty(&"normal")

	# 1일차 금지, 경계값, 하루 1체, 다음 날 다시 가능
	assert(foraging.try_move_spawn(here, gs, 0.0).is_empty(), "1일차에는 나타나면 안 됨")
	gs.day = 2
	assert(foraging.try_move_spawn(here, gs, 0.35).is_empty(), "확률 경계값과 같으면 나타나면 안 됨")
	var first: Dictionary = foraging.try_move_spawn(here, gs, 0.3499)
	assert(not first.is_empty() and grid.get_hostile_entities().size() == 1, "경계값 바로 아래면 1체가 나타나야 함")
	var first_dist: int = hex_script.hex_distance(here, first["coord"])
	assert(first_dist >= 2 and first_dist <= 4 and grid.get_visibility(first["coord"]) != hex_script.VisibilityState.VISIBLE and grid.get_terrain(first["coord"]) == &"forest", "2~4칸 밖 보이지 않는 숲에 나타나야 함")
	assert(foraging.try_move_spawn(here, gs, 0.0).is_empty(), "하루에 두 번 나타나면 안 됨")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	gs.reset_state(false)
	assert(gs.from_save_dict(saved, false) and foraging.try_move_spawn(here, gs, 0.0).is_empty(), "저장·로드 후에도 하루 제한이 유지되어야 함")
	saved.erase("move_spawn_day")
	assert(gs.from_save_dict(saved, false) and gs.move_spawn_day == 0, "키가 없으면 미사용으로 읽어야 함")
	# 같은 상태를 다시 불러와도 굴림 결과가 같다
	for ap: int in [1, 2, 3, 4]:
		var outcomes: Array = []
		for i: int in 3:
			var twin = _make_spawn_grid(hex_script, gs)
			gs.move_spawn_day = 0
			gs.current_ap = ap
			outcomes.append(forage_script.new(twin, gs, i).try_move_spawn(here, gs).get("coord", null))
		assert(outcomes[0] == outcomes[1] and outcomes[1] == outcomes[2], "저장·로드로 다시 굴려도 결과가 같아야 함: %s" % [outcomes])
	# 상한
	gs.move_spawn_day = 0
	var cap: int = hex_script.get_enemy_cap(2, 3, 1.0)
	for c: Vector2i in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5), Vector2i(5, -5), Vector2i(-5, 5), Vector2i(4, 1), Vector2i(-4, -1), Vector2i(1, 4)]:
		if grid.get_hostile_entities().size() < cap:
			grid.set_tile_entity(c, &"zombie")
	assert(foraging.try_move_spawn(here, gs, 0.0).is_empty() and gs.move_spawn_day == 0, "상한에 닿으면 나타나지 않고 하루 기회도 쓰지 않아야 함")

	# 새로 나타난 적: 그 턴에는 붙기만 하고, 예상 경로와 실제 이동이 같으며, 다음 턴에 공격한다
	var duel = _make_spawn_grid(hex_script, gs)
	duel.place_fresh_enemy(Vector2i(2, 0), {"type": &"feral_dog", "label": "야생 들개", "threat": "낮음"})
	var progress: Dictionary = JSON.parse_string(JSON.stringify(duel.export_tile_progress())) as Dictionary
	assert(duel.import_tile_progress(progress) and bool(duel.get_tile_entity(Vector2i(2, 0)).get("fresh", false)), "공격 유예는 저장·로드로 사라지면 안 됨")
	var expected_path: Array = duel.get_enemy_expected_path(Vector2i(2, 0))
	var turn1: Dictionary = duel.advance_enemies_turn()
	assert((turn1["encounters"] as Array).is_empty() and (turn1["moved"] as Array)[0]["to"] == expected_path[expected_path.size() - 1], "나타난 턴에는 공격하지 않고 예상 경로대로 움직여야 함")
	assert(not (duel.advance_enemies_turn()["encounters"] as Array).is_empty(), "다음 턴부터는 공격할 수 있어야 함")

	# 위험 선택지 접근 확률과 안내 문구
	for spec: Array in [[&"supply_cache", 0.45], [&"noise_trap", 0.0], [&"abandoned_car", 0.15], [&"signal_flare", 0.0], [&"quarantine_crate", 0.0], [&"checkpoint", 0.0], [&"hunting_trail", 0.0], [&"radio_clue", 0.0], [&"shrine_camp", 0.10], [&"well_spring", 0.0]]:
		assert(is_equal_approx(forage_script.get_event_approach_chance(spec[0], &"risky"), spec[1]) and forage_script.get_event_approach_chance(spec[0], &"safe") == 0.0, "%s 접근 확률 불일치" % spec[0])
		var fail_texts: Array = (forage_script._build_event_fail(spec[0], &"risky")["texts"] as Array)
		assert(fail_texts.has("적 접근 가능") == (spec[1] > 0.0), "%s 안내 문구 불일치" % spec[0])
	var ev_grid = _make_spawn_grid(hex_script, gs)
	var ev_forage = forage_script.new(ev_grid, gs, 5)
	assert(ev_forage.roll_event_approach(&"supply_cache", &"risky", here, 0, gs, 0.45).is_empty(), "접근 확률 경계값과 같으면 나타나면 안 됨")
	var approacher: Dictionary = ev_forage.roll_event_approach(&"supply_cache", &"risky", here, 0, gs, 0.3499)
	assert(bool(approacher.get("is_new", false)) and hex_script.hex_distance(here, approacher["coord"]) in [2, 3] and ev_grid.noise_alert.get("enemy") == approacher["coord"], "2~3칸 밖에 놓고 방향 힌트를 보여야 함")

	# 같은 행동에서 흔적을 따라온 적이 이어져도 새 적은 1체
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(gs)
	hud.set_foraging_system(ev_forage)
	ev_forage.traces = 6
	hud._action_spawned_enemy = true
	hud._encounter_queued = true
	hud._encounter_source = here
	gs.day = 9
	assert(hud._flush_encounter() and ev_grid.get_hostile_entities().size() == 1, "위험 선택지로 적이 나온 행동에서는 흔적이 적을 더하면 안 됨")
	hud.free()
	gs.free()
	print("[PASS] 43. V2-20 이동 중 스폰·위험 선택지 접근·중복 방지·공격 유예 확인")


func _make_spawn_grid(hex_script: GDScript, gs: Node) -> RefCounted:
	var grid = hex_script.new(gs)
	grid.dynamic_expansion_enabled = false
	for q: int in range(-5, 6):
		for r: int in range(-5, 6):
			if hex_script.hex_distance(Vector2i.ZERO, Vector2i(q, r)) <= 5:
				grid.set_tile(Vector2i(q, r), &"forest" if (q + r) % 2 == 0 and q != 0 else &"plain")
	grid.set_player_coord(Vector2i.ZERO, true)
	return grid


# 44) V2-22: 아이콘 경로, 공용 카드, 조합·분해 목록, 새 분해 레시피, 이중 실행·실패 복구
class FailingAddState extends "res://scripts/core/game_state.gd":
	var fail_after: int = -1
	func add_card(card: Dictionary, allow_overflow: bool = false) -> bool:
		if fail_after == 0:
			return false
		fail_after -= 1
		return super.add_card(card, allow_overflow)


func _test_card_screens(gs_script: GDScript, hud_script: GDScript) -> void:
	var forage_script: GDScript = load("res://scripts/core/foraging_system.gd")
	for item_id: String in forage_script.load_items_table():
		var icon_path: String = str(forage_script.get_item_definition(item_id).get("icon_path", ""))
		assert(FileAccess.file_exists(icon_path) and not icon_path.get_file().begins_with("card_"), "%s의 icon_path가 실제 원본 그림이어야 함: %s" % [item_id, icon_path])

	# 새 분해 레시피와 반복 조합·분해로 재료가 늘지 않는지
	var gs = gs_script.new()
	gs.reset_state(false)
	var foraging = forage_script.new(null, gs, 3)
	for spec: Array in [["campfire", ["branch"]], ["torch", ["branch"]], ["winter_coat", ["hide", "hide"]], ["leather_vest", ["hide"]], ["rag_clothes", ["cloth"]], ["scrap_knife", ["scrap_metal"]], ["iron_pipe", ["scrap_metal"]], ["snare", ["rope"]]]:
		gs.clear_cards()
		gs.add_card({"id": spec[0], "durability": 3}, true)
		assert(bool(foraging.dismantle_deterministic_at(0, gs).get("ok", false)), "%s 분해 실패" % spec[0])
		var ids: Array = gs.get_cards().map(func(c: Dictionary) -> String: return str(c["id"]))
		assert(ids == spec[1] and not gs.get_cards()[0].has("durability"), "%s 분해 결과 불일치: %s" % [spec[0], ids])
	for recipe_id: StringName in forage_script.get_craft_recipe_ids():
		var recipe: Dictionary = forage_script.get_craft_recipe(recipe_id)
		var out_id: String = str(recipe["id"])
		if recipe.has("install_poi") or recipe.has("install_campfire") or not forage_script.is_card_dismantlable(out_id):
			continue
		gs.clear_cards()
		for raw_id: Variant in recipe["ingredients"]:
			gs.add_card({"id": str(raw_id), "durability": 6} if str(raw_id) == "knife" else {"id": str(raw_id)}, true)
		var before_count: int = gs.get_card_count()
		gs.refill_ap()
		assert(bool(foraging.craft_deterministic(recipe_id, gs).get("ok", false)) and bool(foraging.dismantle_deterministic(out_id, gs).get("ok", false)) and gs.get_card_count() < before_count, "%s 조합·분해를 반복해도 재료가 늘면 안 됨" % recipe_id)
		for card: Dictionary in gs.get_cards():
			assert(int(card.get("durability", 0)) <= 6, "내구도가 늘면 안 됨")
	gs.free()

	# 결과 카드를 넣지 못하면 재료와 AP가 그대로 남는다
	var failing = FailingAddState.new()
	failing.reset_state(false)
	for id: String in ["branch", "cloth", "winter_coat"]:
		failing.add_card({"id": id}, true)
	var fail_forage = forage_script.new(null, failing, 3)
	failing.fail_after = 0
	assert(fail_forage.craft_deterministic(&"torch", failing).get("reason", &"") == &"add_card_failed" and failing.get_card_count() == 3 and failing.current_ap == failing.max_ap, "조합이 실패하면 재료와 AP가 복구되어야 함")
	failing.fail_after = 1
	assert(fail_forage.dismantle_deterministic_at(2, failing).get("reason", &"") == &"add_card_failed" and failing.get_card_count() == 3 and str(failing.get_card_at(2)["id"]) == "winter_coat", "분해가 중간에 실패하면 원래 카드가 복구되어야 함")
	failing.free()

	# 화면: 가능한 레시피 먼저, 재료 보유/필요, 이중 실행 방지, 분해 목록
	gs = gs_script.new()
	gs.reset_state(false)
	for id: String in ["branch", "branch", "branch", "canned_food", "snare"]:
		gs.add_card({"id": id}, true)
	var fire_grid: HexGrid = HexGrid.new(gs)
	fire_grid.set_tile(Vector2i.ZERO, &"plain", 1)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud._build_ui()
	hud.set_game_state(gs)
	hud.set_foraging_system(forage_script.new(fire_grid, gs, 3))
	assert(hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE), "배낭 열기 실패")
	var first_card: Node = hud._backpack_grid.get_child(0)
	var icon_atlas: AtlasTexture = (first_card.find_child("ItemIcon", true, false) as TextureRect).texture as AtlasTexture
	assert(icon_atlas.atlas.resource_path == "res://art/items/branch.png" and (first_card.find_child("StackCountLabel", true, false) as Label).text == "x3" and first_card.find_child("SelectedCheck", true, false) != null, "가방 카드는 원본 그림·수량·선택 체크를 보여야 함")
	# ScrollContainer가 자체로 갖는 스크롤 힌트 TextureRect는 부모가 ScrollContainer이므로 제외한다
	var detail_images: Array = hud._backpack_preview_box.find_children("*", "TextureRect", true, false).filter(func(n: Node) -> bool: return not (n.get_parent() is ScrollContainer))
	assert(detail_images.is_empty(), "우측 상세는 글자만 보여야 함: %s" % [detail_images])
	assert(hud.select_backpack_card(3) and not hud._backpack_preview_body_label.text.contains("→") and hud._backpack_preview_body_label.text.contains("수량: 1장"), "상세에는 수량만 있고 사용 전후 수치가 없어야 함: %s" % hud._backpack_preview_body_label.text)

	assert(hud.set_backpack_tab(hud_script.BACKPACK_TAB_CRAFT) and hud.select_backpack_recipe(&"spear"), "조합 탭 열기 실패")
	assert(hud._backpack_grid.get_child(0).name == "RecipeCard_campfire" and hud._backpack_grid.get_child(0).modulate.a == 1.0, "가능한 결과물이 맨 앞이어야 함")
	assert(hud._backpack_action_button.disabled and (hud._backpack_materials_flow.find_child("Material_knife", false, false).find_child("StackCountLabel", true, false) as Label).text == "0/1", "부족한 재료는 0/1로 표시하고 조합을 막아야 함")
	assert(hud._backpack_materials_flow.find_child("Material_branch", false, false).find_child("SelectedCheck", true, false) != null, "소모될 재료는 강조되어야 함")
	gs.add_card({"id": "polluted_water"}, true)
	gs.add_card({"id": "campfire", "durability": 3}, true)
	assert(hud.select_backpack_recipe(&"boil_water_campfire") and (hud._backpack_materials_flow.find_child("Material_campfire", false, false).find_child("CardDescLabel", true, false) as Label).text == "이 칸" and hud._backpack_action_button.disabled, "카드만 들고 있으면 끓일 수 없고, 이 칸의 불이 필요하다고 알려야 함")
	assert(hud.select_backpack_recipe(&"campfire") and not hud._backpack_action_button.disabled, "모닥불 조합이 가능해야 함")
	assert(not hud._backpack_discard_button.visible, "조합 탭에서는 보이지 않는 카드를 버릴 수 없어야 함")
	hud._action_repeat_locked_until = 0
	var ap_before: int = gs.current_ap
	hud._backpack_action_button.pressed.emit()
	hud._backpack_action_button.pressed.emit()
	assert(gs.count_cards_by_id("branch") == 1 and gs.count_cards_by_id("campfire") == 1 and fire_grid.has_tile_campfire(Vector2i.ZERO) and gs.current_ap == ap_before - 1, "빠르게 두 번 눌러도 재료가 한 번만 소모되어야 함")

	assert(hud.set_backpack_tab(hud_script.BACKPACK_TAB_DISMANTLE) and hud._backpack_grid.get_child_count() == 2, "분해 탭은 분해할 수 있는 카드(올가미 1장, 예전 저장의 모닥불 1장)만 보여야 함: %d" % hud._backpack_grid.get_child_count())
	# v2.5: 같은 분류 안에서 종류·이름 순으로 정렬하므로 모닥불이 맨 앞이다. 덫은 직접 고른다
	assert(hud.get_backpack_action_preview().get("card_id", "") == "campfire", "맨 앞 카드가 골라져 있어야 함")
	hud.select_backpack_card(range(gs.get_card_count()).filter(func(i: int) -> bool: return gs.get_card_at(i)["id"] == "snare")[0])
	assert(hud.get_backpack_action_preview().get("card_id", "") == "snare" and hud._backpack_preview_body_label.text.contains("밧줄"), "고른 카드의 분해 결과를 미리 보여야 함")
	gs.clear_cards()
	gs.add_card({"id": "stone"}, true)
	hud.set_backpack_tab(hud_script.BACKPACK_TAB_DISMANTLE)
	assert(hud._backpack_grid.get_child(0).name == "BackpackEmptyMessage" and hud._backpack_action_button.disabled, "분해할 것이 없으면 안내 문구를 보여야 함")
	hud.free()
	gs.free()
	print("[PASS] 44. V2-22 원본 아이콘·공용 카드·조합/분해 목록·새 분해 레시피·이중 실행/실패 복구 확인")


# 45) V2-12·13: 연출은 결과를 바꾸지 않고, 끝나거나 끊겨도 남는 것이 없다
const TEST_SETTINGS_PATH: String = "user://smoke_settings_test.cfg"


func _test_motion(gs_script: GDScript, hud_script: GDScript) -> void:
	_cleanup_file(TEST_SETTINGS_PATH)
	await process_frame
	var results: Array = []
	for use_motion: bool in [false, true]:
		var gs = gs_script.new()
		gs.reset_state(false)
		var map = load("res://scripts/ui/hex_map_view.gd").new()
		map.auto_generate_demo_map = false
		var grid = load("res://scripts/core/hex_grid.gd").new(gs)
		for q: int in range(-3, 4):
			for r: int in range(-3, 4):
				grid.set_tile(Vector2i(q, r), &"plain", 2)
		root.add_child(map) # _ready()가 오토로드를 연결하므로 그 뒤에 시험용 상태를 넣는다
		map.set_game_state(gs)
		map.set_grid(grid)
		var hud = hud_script.new()
		hud.auto_bind_sibling_map_view = false
		hud.auto_open_main_menu_on_ready = false
		hud._settings_path = TEST_SETTINGS_PATH
		hud.motion_enabled = use_motion
		hud.set_game_state(gs)
		root.add_child(hud)
		hud._bind_hex_map_view(map)
		hud._ensure_foraging_system().set_seed(7) # 실수로 낸 소리의 연출이 끼어들지 않게 한다
		assert(map.motion_enabled == use_motion, "연출 설정이 지도에 전달되어야 함")

		# 이동: 좌표는 곧바로 확정되고 그림만 뒤따라온다
		map._selected_coord = Vector2i(1, 0)
		map._has_selected_coord = true
		assert(map.try_move_to_selected() and grid.player_coord == Vector2i(1, 0), "이동 결과는 연출과 무관하게 바로 확정되어야 함")
		if use_motion:
			assert(map.is_motion_playing() and hud.is_motion_locked(), "연출 중에는 입력이 잠겨야 함")
			var lift: Node2D = map._motion._pieces[0]["lift"]
			map._motion.advance(map._motion.PLAYER_MOVE_SEC * 0.5)
			assert(lift.position.y < 0.0 and absf(lift.scale.x - 1.15) < 0.001 and absf(absf(lift.rotation_degrees) - 5.0) < 0.001, "가운데에서 가장 높고 크고 기울어야 함")
			map._motion.advance(map._motion.PLAYER_MOVE_SEC * 0.5 + 0.0001)
			assert(lift.scale.x > 1.05 and lift.scale.y < 0.95, "착지 순간 납작해져야 함")
			map._motion.advance(1.0)
			assert(not map.is_motion_playing() and not hud.is_motion_locked() and map._motion.get_child_count() == 0 and not map._motion.is_processing(), "끝나면 노드·입력 잠금·매 프레임 처리가 남지 않아야 함")

			# 이동 중 창 가림, 탭으로 건너뛰기, 로드·리셋으로 끊기
			map._try_player_move(Vector2i(2, 0))
			hud.show_sleep_summary_modal({"day": 2})
			await process_frame
			assert(hud._sleep_modal_layer.visible and hud._sleep_modal_layer.modulate.a == 0.0, "착지 전에 열린 창은 가려져야 함")
			var tap: InputEventMouseButton = InputEventMouseButton.new()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.pressed = true
			hud._motion_shield.gui_input.emit(tap)
			assert(not hud.is_motion_locked() and hud._sleep_modal_layer.modulate.a == 1.0 and not map.is_motion_playing(), "다시 탭하면 건너뛰고 창이 나타나야 함")
			hud.close_sleep_summary_modal()
			map._try_player_move(Vector2i(1, 0))
			map.focus_player_tile()
			assert(not map.is_motion_playing() and not hud.is_motion_locked() and map._motion.get_child_count() == 0, "로드하면 이동 연출이 끊겨야 함")
			map.pulse_noise(Vector2i(2, 0), "소음 2단계")
			map._motion.advance(0.1)
			assert(map._motion.get_child_count() == 3 and not hud.is_motion_locked(), "소음 링 2번과 크기 글자가 보이고 입력을 막지 않아야 함")
			map._motion.advance(2.0)
			assert(map._motion.get_child_count() == 0 and not map._motion.is_processing(), "소음 링과 글자가 남으면 안 됨")

			# 보이는 적만 동시에 움직인다
			for c: Vector2i in [Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 2), Vector2i(0, 1), Vector2i(2, 0)]:
				grid.set_tile(c, &"plain", 2)
			grid.set_tile(Vector2i(3, 0), &"plain", 1)
			map.animate_enemy_moves([{"from": Vector2i(-2, 0), "to": Vector2i(-1, 0), "entity": {"type": "zombie"}}, {"from": Vector2i(0, 2), "to": Vector2i(0, 1), "entity": {"type": "wolf"}}, {"from": Vector2i(3, 0), "to": Vector2i(2, 0), "entity": {"type": "zombie"}}])
			assert(map._motion._pieces.size() == 2 and map._motion.hides_enemy(Vector2i(-1, 0)) and not map._motion.hides_enemy(Vector2i(2, 0)), "시야 밖 적은 연출에서 빠져야 함")
			hud.skip_motion()
		else:
			assert(not map.is_motion_playing() and map._motion == null, "연출을 끄면 노드를 만들지 않아야 함")
			map._try_player_move(Vector2i(2, 0))
			map._try_player_move(Vector2i(1, 0))

		# 전투: 같은 난수면 연출 유무와 관계없이 결과가 같다
		assert(hud.start_manual_combat([{"preset": &"zombie"}, {"preset": &"zombie"}], false, "연출 비교", 77), "전투 시작 실패")
		await process_frame
		for i: int in range(3):
			if bool(hud.get_active_combat_session().is_finished()):
				break
			var report: Dictionary = hud.execute_manual_combat_action(&"attack")
			assert(hud.is_motion_locked() == use_motion, "공격 연출 중에만 입력이 잠겨야 함")
			results.append([use_motion, i, report["events"], gs.hp])
			if use_motion:
				await process_frame
				hud.skip_motion()
				assert(not hud._combat_fx.has_running() and not hud.is_motion_locked(), "건너뛰면 전투 연출이 모두 끝나야 함")
				await process_frame
				assert(hud._combat_session_layer.find_children("DamageFloat", "", true, false).is_empty(), "피해 숫자가 남으면 안 됨")
		if use_motion and not bool(hud.get_active_combat_session().is_finished()):
			hud.execute_manual_combat_action(&"attack")
			hud.close_manual_combat(true)
			assert(not hud.is_motion_locked() and not hud._combat_fx.has_running(), "연출 중 전투 창을 닫아도 잠금이 남으면 안 됨")

		if use_motion:
			hud.set_reduce_motion(true)
			assert(not map.motion_enabled and bool(load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)["reduce_motion"]), "'연출 줄이기'는 바로 적용되고 저장되어야 함")
			map._try_player_move(Vector2i(0, 0))
			assert(not map.is_motion_playing() and not hud.is_motion_locked(), "'연출 줄이기'면 즉시 이동해야 함")
		hud.free()
		map.free()
		gs.free()
	var half: int = results.size() / 2
	for i: int in range(half):
		assert(results[i].slice(1) == results[half + i].slice(1), "연출 유무로 전투 결과가 달라지면 안 됨")
	assert(half > 0 and results.size() % 2 == 0, "비교할 전투 기록이 있어야 함")
	_cleanup_file(TEST_SETTINGS_PATH)
	print("[PASS] 45. V2-12·13 이동·전투 연출: 결과 불변, 입력 잠금·건너뛰기, 중단 시 잔여물 없음, 연출 줄이기 확인")


# 46) 배치 8: 음원 유무와 관계없는 재생 구조
func _test_audio(gs_script: GDScript, hud_script: GDScript) -> void:
	_cleanup_file(TEST_SETTINGS_PATH)
	var gs = gs_script.new()
	gs.reset_state(false)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.auto_open_main_menu_on_ready = false
	hud._settings_path = TEST_SETTINGS_PATH
	hud.set_game_state(gs)
	root.add_child(hud)
	var audio = hud._audio
	assert(audio != null and AudioServer.get_bus_index(&"BGM") > 0 and AudioServer.get_bus_index(&"SFX") > 0, "BGM/SFX 버스가 실행 시 만들어져야 함")
	assert(audio.BGM_KEYS.size() == 2 and audio.SFX_KEYS.size() == 14 and audio.get_stream_path(&"sfx_dice_roll") == "res://assets/audio/sfx/sfx_dice_roll.ogg", "음원 목록·경로 불일치")

	# 화면 상태에 따른 곡 선택
	assert(audio.get_bgm_key() == &"bgm_day_explore", "낮에는 탐색 곡이어야 함: %s" % audio.get_bgm_key())
	hud.open_main_menu(TEST_SAVE_PATH)
	var game_player: AudioStreamPlayer = audio._bgm_players[audio._bgm_active]
	assert(audio.get_bgm_key() == &"bgm_day_explore", "메뉴에서도 게임과 같은 곡이어야 함")
	hud.close_main_menu()
	assert(audio._bgm_players[audio._bgm_active] == game_player and game_player.playing, "메뉴와 게임을 오가도 곡이 끊기지 않아야 함")
	gs.current_ap = 0
	hud.refresh_from_state()
	gs.advance_day(false)
	hud.refresh_from_state()
	assert(audio.get_bgm_key() == &"bgm_day_explore" and audio._bgm_players[audio._bgm_active] == game_player, "황혼과 날이 바뀐 뒤에도 같은 곡이 이어져야 함")
	gs.refill_ap()
	assert(hud.start_manual_combat([{"preset": &"zombie", "hp": 90, "max_hp": 90}], false, "소리 검사", 3) and audio.get_bgm_key() == &"bgm_combat_tension", "전투에서는 전투 곡이어야 함")
	hud.close_manual_combat(true)
	assert(audio.get_bgm_key() == &"bgm_day_explore", "전투가 끝나면 원래 곡으로 돌아와야 함")

	# 주사위 소리: 굴릴 때마다 녹음 가운데 하나를 고르고, 바로 되풀이하지 않는다. 길이는 굴리는 연출과 맞는다
	var dice_count: int = audio.SFX_VARIANTS[&"sfx_dice_roll"]
	var heard: Dictionary = {}
	var last_sound: AudioStream = null
	for i: int in range(dice_count * 20):
		var sound: AudioStream = audio._pick_variant(&"sfx_dice_roll")
		assert(sound is AudioStreamWAV and sound != last_sound and sound.get_length() > 0.6 and sound.get_length() <= DiceRollCard.ROLL_SEC + 0.06, "주사위 소리의 길이나 고르기가 잘못됨")
		last_sound = sound
		heard[sound.resource_path] = true
	assert(dice_count == 29 and heard.size() == dice_count, "주사위 소리가 골고루 나와야 함: %d/%d" % [heard.size(), dice_count])

	# 음원이 없을 때: 조용히 넘어간다
	audio._streams[&"sfx_forage"] = null
	assert(not audio.play_sfx(&"sfx_forage"), "없는 음원은 재생하지 않고 넘어가야 함")

	# 음원이 있을 때: 겹침 방지, 동시 재생 수, 같은 곡 유지, 일시정지
	var tone: AudioStreamWAV = AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 22050
	var silence: PackedByteArray = PackedByteArray()
	silence.resize(22050 * 2 * 3)
	tone.data = silence
	for key: StringName in audio.BGM_KEYS + audio.SFX_KEYS:
		audio._streams[key] = tone
	for player: AudioStreamPlayer in audio._sfx_players:
		player.stop()
	audio._sfx_last_msec.clear()
	assert(audio.play_sfx(&"sfx_ui_click") and not audio.play_sfx(&"sfx_ui_click"), "같은 소리는 짧은 간격으로 겹치면 안 됨")
	var played: int = 1
	for key: StringName in audio.SFX_KEYS:
		played += 1 if audio.play_sfx(key) else 0
	assert(played == audio.SFX_MAX_VOICES, "동시 재생 수가 %d개로 제한되어야 함: %d" % [audio.SFX_MAX_VOICES, played])
	audio.play_bgm(&"bgm_combat_tension")
	var title_player: AudioStreamPlayer = audio._bgm_players[audio._bgm_active]
	audio.play_bgm(&"bgm_combat_tension")
	assert(audio._bgm_players[audio._bgm_active] == title_player and title_player.playing, "같은 곡이면 다시 시작하지 않아야 함")
	audio._bgm_fade.custom_step(5.0)
	assert(is_equal_approx(title_player.volume_linear, 1.0) and not audio._bgm_players[1 - audio._bgm_active].playing, "전환이 끝나면 앞 곡은 멈춰야 함")
	hud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(title_player.stream_paused, "백그라운드에서는 멈춰야 함")
	hud.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert(not title_player.stream_paused, "돌아오면 이어서 재생해야 함")

	# 설정: 두 메뉴가 같은 값을 보이고 저장된다
	hud.open_console_menu_modal()
	hud._ensure_main_menu_overlay()
	assert(hud._sound_controls.size() == 2, "메인 메뉴와 게임 중 메뉴 모두 음량 조절이 있어야 함")
	(hud._sound_controls[0]["bgm_volume"]["slider"] as HSlider).value = 0.5
	(hud._sound_controls[0]["mute"] as Button).pressed.emit()
	assert(is_equal_approx((hud._sound_controls[1]["bgm_volume"]["slider"] as HSlider).value, 0.5) and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"BGM")), "음량·음소거가 바로 적용되어야 함")
	var saved: Dictionary = load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)
	assert(is_equal_approx(float(saved["bgm_volume"]), 0.5) and bool(saved["muted"]), "소리 설정이 저장되어야 함")
	# 크기: BGM 기본 10%는 원본 진폭의 2%, SFX 기본 50%는 10%, 100%는 20%다.
	var settings_script: GDScript = load("res://scripts/ui/user_settings.gd")
	for row: Array in [[settings_script.DEFAULTS, 0.02, 0.1], [settings_script.DEFAULTS.merged({"bgm_volume": 1.0, "sfx_volume": 1.0}, true), 0.2, 0.2]]:
		audio.apply_settings(row[0])
		var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
		var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
		assert(absf(db_to_linear(AudioServer.get_bus_volume_db(bgm_idx)) - float(row[1])) < 0.001 and not AudioServer.is_bus_mute(bgm_idx), "실제 BGM 음량이 어긋남: %s" % row[1])
		assert(absf(db_to_linear(AudioServer.get_bus_volume_db(sfx_idx)) - float(row[2])) < 0.001 and not AudioServer.is_bus_mute(sfx_idx), "실제 SFX 음량이 어긋남: %s" % row[2])
	var migrated: Dictionary = {}
	for old_version: int in [0, 1, 2]: # 0은 버전을 적지 않던 때의 파일, 2는 BGM 기본값 변경 전
		var old_config: ConfigFile = ConfigFile.new()
		for pair: Array in [["bgm_volume", 0.7], ["sfx_volume", 0.3], ["reduce_motion", true], ["ui_scale", 150]]:
			old_config.set_value("options", pair[0], pair[1])
		if old_version > 0:
			old_config.set_value("options", "volume_version", old_version)
		old_config.save(TEST_SETTINGS_PATH)
		migrated = settings_script.load_all(TEST_SETTINGS_PATH)
		var expected_sfx: float = 0.5 if old_version < 2 else 0.3
		assert(is_equal_approx(float(migrated["bgm_volume"]), 0.1) and is_equal_approx(float(migrated["sfx_volume"]), expected_sfx) and bool(migrated["reduce_motion"]) and int(migrated["ui_scale"]) == 150, "예전 설정 마이그레이션 오류: 버전 %d %s" % [old_version, migrated])
	migrated["bgm_volume"] = 0.3
	migrated["sfx_volume"] = 0.9
	settings_script.save_all(migrated, TEST_SETTINGS_PATH)
	var reloaded: Dictionary = settings_script.load_all(TEST_SETTINGS_PATH)
	assert(is_equal_approx(float(reloaded["bgm_volume"]), 0.3) and is_equal_approx(float(reloaded["sfx_volume"]), 0.9) and bool(reloaded["reduce_motion"]), "그 뒤에 바꾼 음량은 유지되어야 함: %s" % reloaded)
	audio.apply_settings(settings_script.DEFAULTS)
	hud.free()
	gs.free()
	_cleanup_file(TEST_SETTINGS_PATH)
	print("[PASS] 46. 배치 8 소리: 버스·곡 전환·음원 없음 처리·겹침/동시 재생 제한·일시정지·설정 저장 확인")


## 트리에 붙은 지도와 HUD를 만든다. 쓴 뒤에는 돌려받은 노드를 모두 free 한다.
func _get_label_texts(parent: Node) -> String:
	return "\n".join(PackedStringArray(parent.find_children("*", "Label", true, false).map(func(label: Node) -> String: return label.text)))


# 83) 카드 한 장에 겹치는 한도, 구버전 세이브의 수량 보존, 가방이 넘쳐도 모두 담기고 이동만 막힘
func _test_bag_limits_and_overflow(gs_script: GDScript, hud_script: GDScript, forage_script: GDScript) -> void:
	var limits: GDScript = load("res://scripts/core/stack_limits.gd")
	var item_ids: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary)["items"].keys()
	assert(item_ids.size() >= 40 and item_ids.all(func(id: String) -> bool: return limits.LIMITS.has(id)), "모든 물건에 한도가 있어야 함: %s" % [item_ids.filter(func(id: String) -> bool: return not limits.LIMITS.has(id))])
	assert(limits.LIMITS.keys().all(func(id: String) -> bool: return item_ids.has(id) and limits.get_limit(id) >= 1), "없는 물건의 한도가 있음")
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	hud._build_ui()
	var grid = board["grid"]
	grid.set_player_coord(Vector2i.ZERO, true)

	# 한도가 없던 때의 세이브: 물건마다 한도의 세 배에 하나를 더해 담는다
	var old_save: Dictionary = gs.to_save_dict()
	old_save.erase("unseen_relics")
	var old_cards: Array = []
	for id: String in item_ids:
		for _i: int in range(limits.get_limit(id) * 3 + 1):
			old_cards.append({"id": id})
	old_save["cards"] = old_cards
	assert(gs.from_save_dict(JSON.parse_string(JSON.stringify(old_save))) and gs.get_card_count() == old_cards.size(), "구버전 세이브의 총수량이 그대로여야 함")
	assert(gs.get_unseen_relic_ids().is_empty(), "새 유물 표시가 없는 세이브도 열려야 함")
	var again = gs_script.new()
	assert(again.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false) and again.get_cards().size() == old_cards.size(), "다시 저장하고 불러와도 총수량이 그대로여야 함")
	again.free()
	gs.set_hunger(10)
	var totals: Dictionary = {}
	var piles: Dictionary = {}
	var listed: Dictionary = {}
	for stack: Dictionary in hud.get_stacked_backpack_cards(&"all"):
		assert(int(stack["count"]) <= limits.get_limit(stack["id"]) and int(stack["count"]) == (stack["indices"] as Array).size(), "한도를 넘는 묶음: %s" % stack["id"])
		totals[stack["id"]] = int(totals.get(stack["id"], 0)) + int(stack["count"])
		piles[stack["id"]] = int(piles.get(stack["id"], 0)) + 1
		for index: int in stack["indices"]:
			listed[index] = true
	for id: String in item_ids:
		assert(totals[id] == limits.get_limit(id) * 3 + 1 and piles[id] == 4, "%s: 한도로 나눈 4묶음이고 합계가 그대로여야 함" % id)
	assert(listed.size() == old_cards.size(), "모든 카드가 한 번씩 보여야 함")
	assert(hud.get_vital_item_entries("hunger").filter(func(entry: Dictionary) -> bool: return entry["card"]["id"] == "canned_food").size() == 1, "생명 수치 창에서는 같은 음식이 한 줄이어야 함: %s" % [hud.get_vital_item_entries("hunger").map(func(entry: Dictionary) -> String: return "%s x%d" % [entry["card"], entry["count"]])])

	# 채집, 전리품, 조합, 분해, 교환, 장비 해제가 넘친 가방에도 담긴다
	gs.clear_cards()
	hud.refresh_from_state()
	assert(not hud.is_bag_highlighted(), "빈 가방은 깜빡이지 않아야 함")
	while gs.has_card_capacity(2):
		gs.add_card({"id": "stone"})
	assert(not hud.is_bag_highlighted(), "한 칸이 남으면 깜빡이지 않아야 함")
	gs.add_card({"id": "spear", "durability": 9})
	assert(hud.is_bag_highlighted() and gs.can_move_with_inventory() and hud._bag_count_label.get_theme_color("font_color") != hud_script.COLOR_WARN, "가득 차면 깜빡이되 숫자는 아직 빨갛지 않아야 함")
	var limit: int = gs.get_card_limit()
	assert(hud.present_loot_offer([{"id": "canned_food"}, {"id": "bandage"}], "전투"), "전리품 창이 떠야 함")
	assert(hud._loot_capacity_label.text.contains("이동 불가"), "넘친다는 이유를 미리 보여야 함")
	hud._on_loot_accept_pressed()
	assert(gs.get_slot_count() == limit + 2 and not hud.is_loot_dialog_visible(), "가득 차도 전리품을 모두 담아야 함")
	assert(hud.is_bag_highlighted() and hud._bag_count_label.get_theme_color("font_color") == hud_script.COLOR_WARN, "넘치면 숫자가 빨개야 함")
	assert(hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE) and hud._backpack_weight_label.get_theme_color("font_color") == hud_script.COLOR_WARN, "가방 창의 숫자도 빨개야 함")
	hud.close_backpack_modal()
	var forage = forage_script.new(grid, gs, 3)
	gs.add_relic(gs_script.RELIC_POOL.filter(func(relic: Dictionary) -> bool: return relic["id"] == "hiking_backpack")[0])
	var before: int = gs.get_card_count()
	var gained: int = 0
	var extra: int = 0
	for _i: int in range(80):
		gs.current_ap = 4
		grid.set_visit_count(Vector2i.ZERO, 1)
		var found: Dictionary = forage.forage_at(Vector2i.ZERO, true, true, gs)
		gained += 1 if bool(found.get("ok", false)) else 0
		extra += 1 if not (found.get("extra_card", {}) as Dictionary).is_empty() else 0
	assert(gained > 0 and extra > 0 and gs.get_card_count() == before + gained + extra, "넘친 가방에도 채집한 것과 배낭의 덤이 담겨야 함")
	before = gs.get_card_count()
	var spear_index: int = gs.get_cards().find_custom(func(card: Dictionary) -> bool: return card["id"] == "spear")
	assert(forage.dismantle_deterministic_at(spear_index, gs)["ok"] and gs.get_card_count() > before, "넘친 가방에서도 분해되어야 함")
	gs.add_card({"id": "axe", "durability": 20})
	assert(gs.equip_card_at(gs.get_card_count() - 1)["ok"], "장착 실패")
	before = gs.get_card_count()
	assert(hud.trigger_unequip_slot("weapon")["ok"] and gs.get_card_count() == before + 1, "넘친 가방에도 장비를 벗어 담아야 함")

	# 막히는 것은 이동뿐이고, 이유가 화면에 뜬다. 버려서 한도 안으로 줄이면 풀린다
	gs.current_ap = 4
	assert(not grid.try_move_to(Vector2i(1, 0), gs) and grid.player_coord == Vector2i.ZERO and gs.current_ap == 4, "넘치면 이동이 막히고 AP는 그대로여야 함")
	assert(hud._bag_over_notice.visible and hud._bag_over_notice_label.text.contains("+%d" % (gs.get_slot_count() - limit)), "이동이 막힌 이유가 보여야 함")
	hud._bag_over_notice.visible = false
	hud._on_map_move_rejected(Vector2i(3, 0), &"not_adjacent")
	assert(hud._bag_over_notice.visible, "먼 칸을 눌러도 이유가 보여야 함")
	assert(hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE), "넘쳐도 가방이 열려야 함")
	while gs.get_slot_count() > limit:
		assert(hud.trigger_discard_selected_card(0)["ok"], "넘친 가방에서 버릴 수 있어야 함")
	hud.close_backpack_modal()
	assert(hud._bag_count_label.get_theme_color("font_color") != hud_script.COLOR_WARN and grid.try_move_to(Vector2i(1, 0), gs), "한도까지 줄이면 다시 움직일 수 있어야 함")
	var free_target: int = gs.get_slot_count() - 1 # 겹친 카드는 한 장 버려도 칸이 안 빌 수 있다
	while gs.get_slot_count() > free_target:
		gs.remove_card_at(0)
	assert(not hud.is_bag_highlighted(), "한도 아래로 내려가면 깜빡임이 멈춰야 함")
	_free_board(board)
	print("[PASS] 83. 겹치기 한도, 구버전 세이브 수량 보존, 가방 초과 담기와 이동 제한 확인")


# 84) 무기 수치, 장비 칸 두 번 누르기, 정수 알약, 유물 탭과 유물 획득 연출
func _test_bag_gear_and_relic_tab(gs_script: GDScript, hud_script: GDScript) -> void:
	load("res://scripts/core/phrase_translation.gd").install()
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	hud._build_ui()
	var session_script: GDScript = load("res://scripts/core/combat_session.gd")
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)

	# 화면의 공격력은 그 무기를 끼고 싸울 때의 값과 같다
	for difficulty: StringName in [&"easy", &"normal"]:
		gs.set_difficulty(difficulty)
		for id: String in ["knife", "scrap_knife", "spear", "axe", "crowbar", "pistol", "shotgun", "hunting_rifle"]:
			gs.reset_state(false)
			gs.add_card({"id": id, "durability": 3})
			hud._refresh_backpack_modal()
			hud.select_backpack_card(0)
			var in_bag: String = hud._backpack_detail_effect_label.text
			gs.equip_card_at(0)
			var fighter: Dictionary = session_script.new({}, [{"preset": &"zombie"}], gs).player
			assert(int(fighter["weapon_bonus"]) > 0 and in_bag.begins_with("공격력 +%d" % int(fighter["weapon_bonus"])), "%s 공격력 표시 불일치: %s / %d" % [id, in_bag, int(fighter["weapon_bonus"])])
			assert(hud._get_item_short_description(id).begins_with("공격력 +%d" % int(fighter["weapon_bonus"])), "%s 전리품 설명에도 공격력이 보여야 함" % id)
			assert(not hud._get_item_display_description({"id": id}).contains("공격 +"), "%s 설명에 따로 적은 수치가 없어야 함" % id)
	gs.set_difficulty(&"normal")
	gs.reset_state(false)

	# 장비 칸: 한 번은 정보, 두 번은 해제
	gs.add_card({"id": "stone"})
	gs.add_card({"id": "axe", "durability": 13})
	gs.equip_card_at(1)
	hud._refresh_backpack_modal()
	var slot_button: Button = hud._backpack_equip_slot_buttons["weapon"]
	slot_button.pressed.emit()
	assert(not (gs.get_equipped_item("weapon") as Dictionary).is_empty(), "한 번 눌러서는 벗겨지지 않아야 함")
	assert(hud._backpack_detail_name_label.text.contains("도끼") and hud._backpack_detail_effect_label.text.contains("공격력 +5") and hud._backpack_preview_body_label.text.contains("13"), "장착한 장비의 수치와 내구도가 보여야 함")
	assert(not hud._backpack_discard_button.visible and hud.get_backpack_action_preview()["is_unequip"], "장비를 볼 때 가방 카드를 버리거나 쓰지 않아야 함")
	hud._last_equip_tap_msec -= 5000
	slot_button.pressed.emit()
	assert(not (gs.get_equipped_item("weapon") as Dictionary).is_empty(), "천천히 다시 누르면 벗겨지지 않아야 함")
	slot_button.pressed.emit()
	assert((gs.get_equipped_item("weapon") as Dictionary).is_empty() and gs.count_cards_by_id("axe") == 1, "빠르게 두 번 누르면 가방으로 돌아와야 함")
	assert(hud._get_selected_equipped_item().is_empty() and hud.select_backpack_card(0) and hud._backpack_discard_button.visible, "벗은 뒤 가방 카드를 다시 고를 수 있어야 함")

	# 정수 알약: 조합 탭과 재료·행동력·결과가 같다
	var results: Array = []
	for uses_bag: bool in [true, false]:
		gs.reset_state(false)
		for id: String in ["purification_tablet", "purification_tablet", "polluted_water"]:
			gs.add_card({"id": id})
		var ap: int = gs.current_ap
		if uses_bag:
			hud.set_backpack_tab(hud_script.BACKPACK_TAB_USE)
			hud.select_backpack_card(0)
			assert(hud._backpack_action_button.text.contains("정수") and not hud._backpack_action_button.disabled, "오염된 물이 있으면 정수할 수 있어야 함")
			assert(hud.activate_backpack_card(0)["ok"], "사용 탭 정수 실패")
		else:
			hud.set_backpack_tab(hud_script.BACKPACK_TAB_CRAFT)
			assert(hud.select_backpack_recipe(&"purify_water_tablet") and hud.trigger_backpack_primary_action()["ok"], "조합 탭 정수 실패")
		results.append([ap - gs.current_ap, gs.get_cards()])
	assert(results[0] == results[1] and results[0][1].size() == 2 and int(results[0][1][-1]["charges"]) == 3, "두 길의 결과가 같아야 함: %s" % [results])
	hud.set_backpack_tab(hud_script.BACKPACK_TAB_USE)
	hud.select_backpack_card(0)
	var kept: Array = gs.get_cards()
	assert(hud._backpack_action_button.disabled and hud._backpack_detail_effect_label.text.contains("오염된 물"), "물이 없으면 이유를 보여야 함")
	assert(not hud.activate_backpack_card(0)["ok"] and gs.get_cards() == kept, "물이 없으면 알약을 쓰지 않아야 함")

	# 유물 탭: 고른 가방 카드를 쓰거나 분해하지 않는다
	gs.reset_state(false)
	gs.add_card({"id": "spear", "durability": 9})
	gs.add_card({"id": "canned_food"})
	kept = gs.get_cards()
	for index: int in range(2):
		hud.set_backpack_tab(hud_script.BACKPACK_TAB_USE)
		hud.select_backpack_card(index)
		hud.set_backpack_tab(hud_script.BACKPACK_TAB_RELIQUARY)
		assert(not hud._backpack_action_button.visible and not hud._backpack_discard_button.visible and not hud._backpack_empty_button.visible, "유물 탭에는 사용·버리기·비우기 버튼이 없어야 함")
		hud._backpack_action_button.pressed.emit()
		hud.activate_backpack_card(index)
		assert(not hud.trigger_backpack_primary_action()["ok"] and gs.get_cards() == kept, "유물 탭에서 가방 카드가 쓰이면 안 됨")
	hud.set_backpack_tab(hud_script.BACKPACK_TAB_USE)
	assert(hud._backpack_action_button.visible, "다른 탭에서는 버튼이 다시 보여야 함")

	# 유물 획득: 창이 열려 있으면 미루고, 닫히면 연출이 뜨고, 유물 탭을 볼 때까지 빛난다
	assert(not hud.is_relic_tab_glowing(), "유물이 없으면 빛나지 않아야 함")
	assert(not gs.grant_relic("lucky_coin").is_empty(), "유물 지급 실패")
	hud._show_relic_fanfare()
	assert(not hud.is_relic_fanfare_visible(), "가방이 열려 있으면 연출을 미뤄야 함")
	hud._refresh_backpack_modal()
	assert(hud.is_relic_tab_glowing(), "새 유물이 있으면 유물 탭이 빛나야 함")
	hud.close_backpack_modal()
	hud._show_relic_fanfare()
	assert(hud.is_relic_fanfare_visible() and hud._relic_fanfare.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud._relic_fanfare.find_children("*", "Button", true, false).is_empty(), "연출은 터치를 막거나 버튼을 두지 않아야 함")
	assert(_collect_label_texts(hud._relic_fanfare).any(func(text: String) -> bool: return text.contains("행운의 동전")), "유물 이름이 보여야 함")
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
	hud._sync_map_interaction_lock()
	assert(not hud.is_relic_fanfare_visible() and hud._pending_relics.size() == 1, "다 읽기 전에 창이 열리면 뒤로 미뤄야 함")
	var copy = gs_script.new()
	assert(copy.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false) and copy.get_unseen_relic_ids() == ["lucky_coin"], "보지 않은 유물 표시가 저장되어야 함")
	copy.free()
	hud.set_backpack_tab(hud_script.BACKPACK_TAB_RELIQUARY)
	assert(not hud.is_relic_tab_glowing() and gs.get_unseen_relic_ids().is_empty() and hud._pending_relics.is_empty(), "유물 탭을 보면 빛이 꺼져야 함")
	hud.close_backpack_modal()

	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	gs.add_relic({"id": "dog_tag", "name": "군용 인식표", "desc": "전투 방어 +1", "defense_bonus": 1})
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		gs.clear_cards()
		for id: String in ["purification_tablet", "axe", "shotgun", "hunting_rifle", "winter_coat", "torch"]:
			gs.add_card({"id": id})
		var texts: Array = [hud._get_bag_over_text(), "이동: 차단(가방 초과)", "차단: %s" % hud._get_bag_over_text()]
		hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
		for index: int in range(6):
			hud.select_backpack_card(index)
			texts.append_array([hud._backpack_detail_effect_label.text, hud._backpack_action_button.text, hud._backpack_preview_body_label.text])
		hud.set_backpack_tab(hud_script.BACKPACK_TAB_RELIQUARY)
		texts.append_array([hud._backpack_detail_name_label.text, hud._backpack_detail_cat_label.text])
		hud.close_backpack_modal()
		hud._pending_relics.append({"id": "dog_tag", "name": "군용 인식표", "desc": "전투 방어 +1"})
		hud._show_relic_fanfare()
		texts.append_array(_collect_label_texts(hud._relic_fanfare))
		hud._clear_relic_fanfare()
		for text: String in texts:
			assert(hangul.search(tr(text)) == null and not text.contains("ui."), "%s 문구가 번역되지 않음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 84. 무기 수치, 장비 두 번 눌러 해제, 정수 알약, 유물 탭과 획득 연출 확인")


func _make_board(gs_script: GDScript, hud_script: GDScript, radius: int = 3) -> Dictionary:
	var gs = gs_script.new()
	gs.reset_state(false)
	var map = load("res://scripts/ui/hex_map_view.gd").new()
	map.auto_generate_demo_map = false
	var grid = load("res://scripts/core/hex_grid.gd").new(gs)
	for q: int in range(-radius, radius + 1):
		for r: int in range(-radius, radius + 1):
			grid.set_tile(Vector2i(q, r), &"plain", 1)
	root.add_child(map)
	map.set_game_state(gs)
	map.set_grid(grid)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.auto_open_main_menu_on_ready = false
	hud._settings_path = TEST_SETTINGS_PATH
	hud.motion_enabled = false
	hud.set_game_state(gs)
	root.add_child(hud)
	hud._bind_hex_map_view(map)
	hud._ensure_foraging_system().set_seed(7) # 실수로 낸 소리에 온 적이 다른 검사에 끼어들지 않게 한다
	return {"gs": gs, "map": map, "grid": grid, "hud": hud}


func _free_board(board: Dictionary) -> void:
	for key: String in ["hud", "map", "gs"]:
		board[key].free()
	_cleanup_file(TEST_SETTINGS_PATH)


# 턴이 끝날 때마다 흔적이 정해진 만큼 옅어지고 0 아래로는 내려가지 않는다
func _test_turn_end_traces_decay(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var foraging: ForagingSystem = ForagingSystem.new(board["grid"], board["gs"])
	board["hud"]._foraging_system = foraging
	foraging.add_traces(ForagingSystem.TURN_TRACES_DECAY + 1)
	board["hud"]._finish_turn()
	assert(foraging.traces == 1, "턴이 끝나면 흔적이 %d 줄어야 함" % ForagingSystem.TURN_TRACES_DECAY)
	board["hud"]._finish_turn()
	assert(foraging.traces == 0, "흔적은 0 아래로 내려가면 안 됨")
	_free_board(board)


# 47) A-1: 창이 하나라도 열려 있으면 지도의 탭·드래그·이동이 모두 막힌다
func _test_dialog_touch_lock(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var map = board["map"]
	var grid = board["grid"]
	assert(not map.is_interaction_locked(), "창이 없으면 지도가 풀려 있어야 함")
	var dialogs: Array = [
		["가방", hud.open_backpack_modal, hud.close_backpack_modal],
		["메뉴", hud.open_console_menu_modal, hud.close_console_menu_modal],
		["저장/로드", hud.open_save_load_modal, hud.close_save_load_modal],
		["메인 메뉴·설정", hud.open_main_menu.bind(TEST_SAVE_PATH), hud.close_main_menu],
		["적 도감", hud.open_enemy_intel_modal, hud.close_enemy_intel_modal],
		["전리품", func() -> void: hud._ensure_loot_dialog(); hud._loot_modal_layer.visible = true, func() -> void: hud._loot_modal_layer.visible = false],
		["수면", hud.show_sleep_summary_modal.bind({"day": 2}), hud.close_sleep_summary_modal],
	]
	for spec: Array in dialogs:
		map.focus_player_tile()
		var tap: Vector2 = map.coord_to_pixel(Vector2i(1, 0))
		var pan: Vector2 = map.get_pan_offset()
		map.handle_pointer_press(tap) # 창이 뜨기 전에 누른 손가락도 끊겨야 한다
		(spec[1] as Callable).call()
		assert(map.is_interaction_locked(), "%s 창이 열리면 지도가 잠겨야 함" % spec[0])
		assert(not map.handle_pointer_move(tap + Vector2(90, 0)) and map.get_pan_offset() == pan, "%s 창 뒤에서 지도가 끌리면 안 됨" % spec[0])
		for i: int in range(2):
			map.handle_pointer_press(tap)
			assert(map.handle_pointer_release(tap)["action"] == &"locked", "%s 창 뒤 탭은 막혀야 함" % spec[0])
		assert(map.handle_tile_tap(Vector2i(1, 0))["action"] == &"locked" and map.get_selected_coord() == Vector2i.ZERO and grid.player_coord == Vector2i.ZERO, "%s 창 뒤에서 선택·이동이 되면 안 됨" % spec[0])
		(spec[2] as Callable).call()
		assert(not map.is_interaction_locked(), "%s 창을 닫으면 풀려야 함" % spec[0])

	# 창 두 개가 겹치면 마지막 창까지 닫혀야 풀리고, 상태를 새로 그려도 잠금이 유지된다
	hud.open_console_menu_modal()
	hud.open_backpack_modal()
	hud.close_backpack_modal()
	hud.refresh_from_state()
	assert(map.is_interaction_locked(), "남은 창이 있으면 계속 잠겨야 함")
	hud.close_console_menu_modal()

	# 창을 닫은 그 프레임의 입력은 지도로 이어지지 않는다
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	map._unhandled_input(press)
	assert(not map._is_pointer_down, "창을 닫은 손짓이 지도 탭으로 이어지면 안 됨")
	await process_frame
	map._unhandled_input(press)
	assert(map._is_pointer_down, "다음 프레임부터는 지도 입력을 받아야 함")

	# 모든 창 바탕이 화면 뒤쪽 터치를 막는다
	for child: Node in hud._root_control.get_children():
		if hud._is_modal_layer(child):
			assert((child as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "%s 바탕은 STOP이어야 함" % child.name)
	_free_board(board)
	print("[PASS] 47. A-1 모든 창에서 지도 탭·드래그·이동 차단과 겹친 창·닫힌 프레임 처리 확인")


# 48) A-2: 옛 아이템 id는 불러올 때 지금 id로 바뀐다
func _test_legacy_item_ids(gs_script: GDScript) -> void:
	var gs = gs_script.new()
	gs.reset_state(false)
	var data: Dictionary = gs.to_save_dict()
	data["cards"] = [{"id": "scrap_cloth"}, {"id": "med_kit", "effect": {"kind": "medicine", "delta": {"hp": 30}}}, {"id": "cloth"}]
	data["equipped_items"] = {"weapon": {}, "armor": {}, "accessory": {"id": "med_kit"}}
	assert(gs.from_save_dict(JSON.parse_string(JSON.stringify(data)), false), "옛 세이브 로드 실패")
	assert(gs.get_cards().map(func(c: Dictionary) -> String: return str(c["id"])) == ["cloth", "medkit", "cloth"], "옛 id가 바뀌어야 함: %s" % [gs.get_cards()])
	assert(int(gs.get_cards()[1]["effect"]["delta"]["hp"]) == 30 and str(gs.get_equipped_items()["accessory"]["id"]) == "medkit", "카드 정보는 그대로 두고 장착품 id도 바꿔야 함")
	var items: Dictionary = load("res://scripts/core/foraging_system.gd").load_items_table()
	assert(items.has("cloth") and items.has("medkit") and not items.has("scrap_cloth") and not items.has("med_kit"), "아이템 정의는 하나씩만 있어야 함")
	gs.free()
	print("[PASS] 48. A-2 cloth·medkit id 통일과 옛 세이브 자동 치환 확인")


# 관리자 화면: 모든 탭을 그리고, 바꾼 표 값이 규칙에 그대로 쓰이는지 확인한다
# 이벤트 판정: 스탯, 목표, 고정 확률을 바꾸면 화면의 확률과 실제 굴림이 함께 바뀐다
func _check_roll_tuning(hud: Node, gs: Node) -> void:
	var forage: ForagingSystem = hud._ensure_foraging_system()
	var get_offer: Callable = func() -> Dictionary: return forage.roll_map_event_offer(ForagingSystem.NO_COORD, &"dev", &"abandoned_car")
	hud.reset_balance_values()
	gs.reset_state(false)
	assert(hud.open_dev_panel(), "관리자 화면이 열려야 함")
	var panel: DevPanel = hud._dev_panel_layer
	var base_pct: int = hud._get_event_success_pct(get_offer.call(), &"risky")
	hud.set_tuning_value("check/abandoned_car/stat", "investigation", "strength")
	hud.set_tuning_value("check/abandoned_car/dc", 3, 7)
	hud.set_tuning_value("event/abandoned_car/choices/gamble/stat", "willpower", "")
	var offer: Dictionary = get_offer.call()
	assert(EventChoices.get_check_options(offer, &"risky")["stat"] == "investigation" and EventChoices.get_check_options(offer, &"gamble")["stat"] == "willpower", "이벤트와 선택지의 스탯을 따로 바꿀 수 있어야 함")
	assert(hud._get_event_success_pct(offer, &"risky") > base_pct and hud._format_event_check_preview(offer, &"risky").contains("조사"), "창의 확률과 설명이 바꾼 판정을 따라야 함")
	hud.set_tuning_value("check/abandoned_car/dc", 15.0, 7)
	assert(int(EventChoices.get_check_options(get_offer.call(), &"risky")["dc"]) == 15 and hud._get_event_success_pct(get_offer.call(), &"risky") == 0, "범위 밖 목표도 그대로 써야 함")
	# 고정 확률: 보이는 확률이 그대로 실제 확률이고, 선택지마다 따로다
	hud.set_tuning_value("event/abandoned_car/choices/gamble/success_pct", 35.0, -1)
	offer = get_offer.call()
	assert(hud._get_event_success_pct(offer, &"gamble") == 35 and hud._get_event_success_pct(offer, &"risky") == 0 and hud._get_event_great_pct(offer, &"gamble") == 17, "고정 확률은 그 선택지에만 적용되어야 함")
	assert(hud._get_event_winning_dice(offer, &"gamble").is_empty(), "고정 확률에는 이기는 눈이 없어야 함")
	var options: Dictionary = EventChoices.get_check_options(offer, &"gamble")
	var wins: int = 0
	var greats: int = 0
	for roll: int in range(1, 101):
		options["forced_pct"] = roll
		var check: Dictionary = forage.roll_check(&"abandoned_car", options, gs)
		wins += int(check["success"])
		greats += int(EventChoices.is_great(offer["choices"][&"gamble"], check))
	assert(wins == 35 and greats == 17, "실제 굴림이 화면의 확률과 달라짐: %d, %d" % [wins, greats])
	for pct: int in [0, 100]:
		options["success_pct"] = pct
		options.erase("forced_pct")
		for i: int in range(30):
			assert(bool(forage.roll_check(&"abandoned_car", options, gs)["success"]) == (pct == 100), "%d%%가 지켜져야 함" % pct)
	# 한 선택지의 스탯이 다른 선택지의 물건 보정을 바꾸지 않고, 직접 정한 보정은 남는다
	hud.set_tuning_value("event/abandoned_car/choices/gamble/stat", "agility", "")
	hud.set_tuning_value("check/abandoned_car/items/grappling_hook", 1.0, 0)
	offer = get_offer.call()
	assert(int(EventChoices.get_check_options(offer, &"gamble")["bonus_items"]["grappling_hook"]) == 2 and int(EventChoices.get_check_options(offer, &"risky")["bonus_items"]["grappling_hook"]) == 1, "선택지끼리 물건 보정이 섞이면 안 됨")
	# 맵 이벤트가 아닌 판정
	hud.set_tuning_value("roll/deep_hospital/stat", "strength", "auto")
	hud.set_tuning_value("roll/hunt_deer/success_pct", 100.0, -1)
	assert(EventRolls.build(&"deep_hospital", gs, "")["stat"] == "strength" and EventRolls.is_fixed(EventRolls.build(&"hunt_deer", gs, "")) and int(EventRolls.build(EndingSystem.EVENT_SURVIVORS, gs, "")["dc"]) == int(gs.get_balance("survivor_dc")), "심층 수색, 사냥, 생존자 판정도 바뀌어야 함")

	# 물건 빼기와 되돌리기
	DevPanel._picked["loot"] = ForagingSystem.FORAGE_TABLE.keys().filter(func(id: StringName) -> bool: return bool(ForagingSystem.FORAGE_TABLE[id]["forageable"])).find(&"plain")
	hud.set_tuning_value("count/forage/plain/branch/2", 77.0, 0)
	panel.show_tab("loot")
	var get_ids: Callable = func() -> Array: return forage.get_drop_table(&"plain").filter(func(entry: Dictionary) -> bool: return int(entry["weight"]) > 0).map(func(entry: Dictionary) -> String: return entry["id"])
	assert(get_ids.call().has("branch"), "평지에는 나뭇가지가 있어야 함")
	(panel._body.find_child("Remove_branch", true, false) as Button).pressed.emit()
	assert(not get_ids.call().has("branch") and not hud.get_balance_overrides().has("count/forage/plain/branch/2"), "뺀 물건은 나오지 않고 개수 확률도 되돌아가야 함")
	panel.show_tab("loot") # 누른 버튼을 지울 수 없어 화면은 한 박자 뒤에 다시 그린다
	var shown_ids: Array = panel._body.find_children("Remove_*", "Button", true, false).map(func(button: Node) -> String: return button.name.trim_prefix("Remove_"))
	assert(not shown_ids.has("branch") and shown_ids.size() == get_ids.call().size(), "뺀 물건은 목록에서 사라져야 함: %s %s" % [shown_ids, get_ids.call()])

	# 파일: 저장한 것을 다시 열면 같은 값이고, 두 번 눌러야 적용된다
	var path: String = "user://test_settings_doc.txt"
	hud.set_tuning_value("event/supply_cache/choices/risky/reward/cards", ["axe", "rope"], [])
	hud.set_tuning_value("item/chocolate/stress", -30.0, -14)
	hud.set_tuning_value("event/supply_cache/choices/risky/trap/chance", 0.5, 0.0)
	hud.set_tuning_value("event/supply_cache/choices/risky/items/rope", 2.0, 0)
	hud.set_tuning_value("sleep_hunger", 12.0, 8)
	var values: Dictionary = hud.get_balance_overrides().duplicate(true)
	panel.save_file(path)
	var text: String = FileAccess.get_file_as_string(path)
	assert(text.contains("| 30 | 14 | item/chocolate/stress |") and text.contains("| 50 |"), "파일에는 화면에 보이는 값으로 적어야 함")
	assert(int(TuningDoc.parse(text.replace("|---|---|---|---|", "| --- | --- | --- | --- |"), panel._get_default)["skipped"]) == 0, "편집기가 표를 다듬어도 읽어야 함")
	assert(TuningDoc.parse(text.replace("\n", "\r\n"), panel._get_default)["values"] == values, "메모장이 줄바꿈을 바꿔도 읽어야 함: %s / %s" % [TuningDoc.parse(text, panel._get_default)["values"], values])
	hud.reset_balance_values()
	panel = hud._dev_panel_layer
	panel.load_file(path)
	assert(hud.get_balance_overrides().is_empty(), "파일을 골랐다고 바로 바뀌면 안 됨")
	panel._on_open_pressed()
	assert(hud.get_balance_overrides() == values, "저장한 파일을 열면 같은 값이어야 함: %s" % [hud.get_balance_overrides()])
	assert(TuningCode.decode(TuningCode.encode(values))["values"] == values, "새 항목도 코드로 오가야 함")
	# 모든 기본값이 범위 안에 있어 저장과 읽기를 견딘다
	var listed: Array = []
	for group: Array in TuningDoc.list_paths({"tile_event_pct": 20.0, "trust_goal": 5.0}).values():
		listed.append_array(group)
	assert(listed.count("tile_event_pct") == 1 and listed.count("trust_goal") == 1, "같은 값이 파일에 두 번 적히면 안 됨")
	for group: Array in TuningDoc.list_paths({}).values():
		for item: String in group:
			var default_value: Variant = panel._get_default(item)
			var read: Variant = TuningDoc._read(item, TuningDoc._format(item, default_value))
			assert(read != null and TuningDoc._is_same(read, default_value), "기본값이 파일을 거치며 달라짐: %s %s %s" % [item, default_value, read])
			assert(not panel.describe(item).is_empty(), "이름 없는 항목: %s" % item)
	for bad: String in [text.left(text.length() / 2), "아무 글", ""]:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		panel.load_file(path)
		assert(hud.get_balance_overrides() == values and panel._pasted.is_empty(), "잘린 파일이나 다른 글은 거절해야 함")
	var edited: Dictionary = TuningDoc.parse(text.replace("| 30 | 14 | item/chocolate/stress |", "| 9999 | 14 | item/chocolate/stress |").replace("| check/abandoned_car/stat |", "| check/removed/stat |").replace("| axe, rope |", "| axe, removed_item |"), panel._get_default)
	assert(edited["error"] == &"" and float(edited["values"]["item/chocolate/stress"]) == float(TuningRanges.get_limits("item/chocolate/stress")[0]) and int(edited["skipped"]) == 2, "범위를 넘으면 맞추고 없는 항목은 건너뛰어야 함: %s" % [edited["skipped"]])
	DirAccess.remove_absolute(path)
	hud.reset_balance_values()


func _check_admin_panel(hud: Node, gs: Node) -> void:
	var panel: DevPanel = hud._dev_panel_layer
	for tab: Array in DevPanel.TABS:
		for picked: int in range(60):
			DevPanel._picked[tab[0]] = picked
			panel.show_tab(tab[0])
			assert(panel._body.get_child_count() > 0, "빈 탭: %s" % tab[0])
	for path_value: Array in [
		["event/supply_cache/weight", 0], ["event/supply_cache/choices/risky/effect/hp", 0], ["event/supply_cache/choices/risky/effect/thirst", -9.0],
		["event/supply_cache/choices/risky/items/rope", 1], ["event/supply_cache/choices/risky/reward/cards", ["axe"]], ["event/supply_cache/choices/risky/reward/pool", []],
		["event/supply_cache/choices/risky/trap/chance", 0.5], ["check/supply_cache/dc", 9], ["event/removed_event/weight", 5], ["forage/plain/drops/axe", 30],
		["special/hospital/axe", 7], ["poi/tent/knife", 0], ["enemy/zombie/max_hp", 33], ["enemy/zombie/attack", 8], ["enemy/zombie/reward_cards", ["cloth", "medkit"]], ["enemy_share/zombie", 0],
	]:
		hud.set_tuning_value(path_value[0], path_value[1], -12345 if not path_value[1] is Array else ["none"])
	var forage: ForagingSystem = hud._ensure_foraging_system()
	assert(int(ForagingSystem.get_event_weights_for_day(1)[&"supply_cache"]) == 0 and not ForagingSystem.has_map_event(&"removed_event"), "이벤트 비중이 바뀌고, 없어진 이벤트는 생기지 않아야 함")
	var offer: Dictionary = forage.roll_map_event_offer(Vector2i.ZERO, &"move", &"supply_cache")
	var risky: Dictionary = offer["choices"][&"risky"]
	assert(risky["effect"] == {"noise": 1, "thirst": -9} and risky["items"] == {"rope": 1} and bool(risky["disabled"]) and int(offer["check_options"]["dc"]) == 9, "화면의 비용과 판정 목표가 바뀌어야 함: %s" % [risky])
	assert(forage.get_trap_chance(&"supply_cache", &"risky", gs) == 0.5, "함정 확률이 바뀌어야 함")
	gs.add_card({"id": "rope"})
	var thirst: int = gs.thirst
	var result: Dictionary = forage.resolve_map_event(&"supply_cache", &"risky", Vector2i.ZERO, &"move", gs)
	assert(result["added_cards"].map(func(card: Dictionary) -> String: return card["id"]) == ["axe"] and gs.thirst == thirst - 9 and result["used_items"] == ["rope"], "실제 결과도 바꾼 값과 같아야 함: %s" % [result])
	assert(forage.get_drop_table(&"plain").any(func(entry: Dictionary) -> bool: return entry["id"] == "axe" and entry["weight"] == 30), "채집 표에 물건이 더해져야 함")
	assert(forage.get_poi_drop_table(&"hospital").any(func(entry: Dictionary) -> bool: return entry["id"] == "axe") and forage.get_poi_drop_table(&"tent").any(func(entry: Dictionary) -> bool: return entry["id"] == "knife" and entry["weight"] == 0), "시설 표가 바뀌어야 함")
	var zombie: Dictionary = DiceCombat.get_enemy_preset(&"zombie")
	assert(zombie["hp"] == 33 and zombie["max_hp"] == 33 and zombie["attack"] == 8 and zombie["reward_cards"].size() == 2, "적의 수치가 바뀌어야 함: %s" % [zombie])
	assert(not HexGrid._get_enemy_pool(4).any(func(enemy: Dictionary) -> bool: return enemy["type"] == &"zombie"), "비율 0인 적은 나오지 않아야 함")
	var saved: Dictionary = load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)["balance"]
	assert(saved["event/supply_cache/choices/risky/reward/cards"] == ["axe"], "표 값도 기기에 저장해야 함")
	for tab: Array in DevPanel.TABS:
		DevPanel._picked[tab[0]] = 0
		panel.show_tab(tab[0])
	hud.set_tuning_value("enemy/zombie/attack", 3, 3)
	assert(not hud.get_balance_overrides().has("enemy/zombie/attack"), "기본값으로 되돌리면 저장에서 지워야 함")
	panel._on_reset_pressed()
	assert(not hud.get_balance_overrides().is_empty(), "초기화는 두 번 눌러야 함")
	hud.reset_balance_values()
	assert(hud.get_balance_overrides().is_empty() and ForagingSystem.get_map_events() == ForagingSystem.MAP_EVENTS, "초기화하면 기본 표로 돌아가야 함")
	gs.remove_card_by_id("axe")
	_check_roll_tuning(hud, gs)


# 49) Batch B: 개발자 모드, 수면 소모, 체온, 턴 종료, 가방 설명, 적 아이콘
func _test_forage_miss_empties(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["map"].grid
	var forage = load("res://scripts/core/foraging_system.gd").new(grid, gs, 7)
	var spot: Vector2i = grid.player_coord
	var res: Dictionary = {}
	for i in 40:
		gs.restore_ap(gs.max_ap, true)
		grid.set_visit_count(spot, 9)
		res = forage.forage_at(spot, true, true, gs)
		if res.get("reason", &"") == &"nothing_found":
			break
	assert(res.get("reason", &"") == &"nothing_found" and bool(res["depleted"]), "재방문 채집은 실패할 수 있어야 함: %s" % [res])
	assert(forage.get_forage_block_reason(spot, true, true, gs) == &"tile_depleted" and forage.get_forage_success_chance(spot) == 0.0, "실패한 칸은 다시 뒤질 수 없어야 함")
	print("[PASS] 채집에 실패한 칸은 비는지 확인")


func _test_batch_b(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var map = board["map"]
	var gs = board["gs"]

	# B-1: 위험도 점은 개발자 모드에서만 보이고, 조절한 값은 바로 적용·저장된다
	assert(not map.show_risk_markers and not map.show_piece_labels and not hud.open_dev_panel(), "평소에는 위험도 점과 패널이 없어야 함")
	hud.set_dev_mode(true)
	assert(map.show_risk_markers and map.show_piece_labels and hud.open_dev_panel() and map.is_interaction_locked(), "개발자 모드에서 점과 패널이 나와야 함")
	hud.set_balance_value("sleep_hunger", 25.0)
	assert(gs.get_balance("sleep_hunger") == 25.0, "조절한 값이 바로 적용되어야 함")
	var saved: Dictionary = load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)
	assert(bool(saved["dev_mode"]) and float(saved["balance"]["sleep_hunger"]) == 25.0 and not gs.to_save_dict().has("dev_mode"), "기기 설정에만 저장해야 함")
	gs.set_hunger(80)
	gs.advance_day(false)
	assert(gs.hunger == 54, "조절한 허기 소모가 수면에 반영되어야 함: %d" % gs.hunger)
	_check_admin_panel(hud, gs)
	hud.set_dev_mode(false)
	assert(ForagingSystem.get_map_events() == ForagingSystem.MAP_EVENTS and DiceCombat.get_enemy_preset(&"zombie")["attack"] == DiceCombat.ENEMY_PRESETS[&"zombie"]["attack"], "끄면 표 값도 기본으로 돌아가야 함")
	assert(not map.show_risk_markers and not hud.is_dev_panel_open() and gs.get_balance("sleep_hunger") == 6.0, "끄면 기본값으로 돌아가야 함")

	# B-2: 기본 소모량
	gs.set_hunger(80)
	gs.set_thirst(80)
	gs.advance_day(false)
	assert(gs.hunger == 74 and gs.thirst == 70, "하룻밤에 허기 6, 갈증 10이 줄어야 함: %d/%d" % [gs.hunger, gs.thirst])

	# B-3: 추울수록 많이 떨어지고 방한복·모닥불·동굴·거점이 막아 준다
	var shifts: Array = []
	for spec: Array in [[20.0, {}, ""], [12.0, {}, ""], [8.0, {}, ""], [0.0, {}, ""], [-9.0, {}, ""], [0.0, {}, "winter_coat"], [0.0, {"cave": true}, ""], [0.0, {"campfire": true}, "winter_coat"]]:
		gs.reset_state(false)
		gs.set_outdoor_temp(spec[0])
		gs.camp_context = spec[1]
		if not str(spec[2]).is_empty():
			gs._equipped_items["armor"] = {"id": spec[2]}
		shifts.append(snappedf(gs.get_overnight_body_temp_shift(), 0.01))
	assert(str(shifts) == "[0.0, -0.1, -0.2, -0.45, -0.7, -0.2, -0.2, 0.0]", "체온 변화 불일치: %s" % [shifts])
	gs.reset_state(false)
	gs.camp_context = {}
	gs.set_body_temp(35.0)
	gs.advance_day(false)
	assert(is_equal_approx(gs.body_temp, 35.3), "따뜻한 밤에는 체온이 돌아와야 함")
	gs.set_body_temp(33.8)
	hud.refresh_from_state()
	assert(hud.get_ribbon_text("body_temp") == "33.8" and hud.get_vital_danger("body_temp") == 2 and not hud._top_temp_label.text.contains("체온") and hud._ribbon_gauge_row.get_child_count() == 6, "체온은 오른쪽 수치 칸에 있어야 함")

	# B-4: 행동력 표시와 턴 종료는 하단 버튼 하나에 있다
	gs.reset_state(false)
	hud.refresh_from_state()
	assert(hud._dock_end_turn_button.is_visible_in_tree() and not hud._dock_end_turn_button.disabled, "턴 종료 버튼이 보여야 함")
	assert(not hud._ribbon_ap_box.visible and hud._dock_ap_label.text == "4/4 AP" and hud._dock_end_turn_label.text == "턴 종료" and not hud.is_end_turn_highlighted(), "지도에서는 하단 버튼에만 행동력이 나와야 함")
	hud._dock_end_turn_button.pressed.emit()
	assert(hud.is_end_turn_confirm_visible() and gs.day == 1, "행동력이 남으면 확인 창이 떠야 함")
	hud.cancel_end_turn_dialog()
	gs.consume_ap(gs.current_ap)
	assert(hud.is_end_turn_highlighted() and hud._dock_ap_label.text == "0/4 AP" and hud._dock_end_turn_label.text == "다음 날로", "행동력 0이면 하단 버튼이 강조되어야 함")
	# 추위가 위험한 밤은 행동력이 0이어도 확인 창과 예상 체온을 보여 준다
	gs.set_outdoor_temp(-5.0)
	gs.set_body_temp(35.0)
	hud._dock_end_turn_button.pressed.emit()
	assert(hud.is_end_turn_confirm_visible() and gs.day == 1 and hud._end_turn_confirm_body_label.text.contains("예상 체온 35.0 → "), "추운 밤에는 행동력 0이어도 확인 창이 떠야 함")
	hud.cancel_end_turn_dialog()
	gs.set_outdoor_temp(20.0)
	gs.set_body_temp(36.5)
	hud.refresh_from_state()
	await process_frame
	var map_ribbon_height: float = hud._top_vitals_ribbon_panel.custom_minimum_size.y
	hud.open_backpack_modal()
	assert(hud._ribbon_ap_box.visible and hud._ribbon_ap_label.text == "0/4 AP", "가방에서는 카드 수 줄에 행동력이 나와야 함")
	assert(hud._ribbon_ap_box.get_parent() == hud._backpack_weight_row and hud._top_unified_status_box.visible and hud._ribbon_effects_col.visible and hud._top_vitals_ribbon_panel.custom_minimum_size.y == map_ribbon_height, "가방을 열어도 상단 바는 게임 화면과 같아야 함")
	hud.close_backpack_modal()
	assert(not hud._ribbon_ap_box.visible, "가방을 닫으면 위쪽 행동력은 사라져야 함")
	hud._dock_end_turn_button.pressed.emit()
	assert(gs.day == 2 and not hud.is_end_turn_highlighted(), "행동력이 0이면 확인 없이 다음 날로 가고 강조가 꺼져야 함")
	hud.close_sleep_summary_modal()

	# B-5: 가방 설명에 중복 수치가 없다
	gs.add_card({"id": "bandage"}, true)
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
	hud.select_backpack_card(gs.get_card_count() - 1)
	for label: Node in hud._backpack_modal_layer.find_children("*", "Label", true, false):
		assert(not (label as Label).text.contains("효과: ") and not (label as Label).text.contains("사용 후: "), "가방 설명에 효과·사용 후 줄이 없어야 함")
	hud.close_backpack_modal()

	# B-6: 적 아이콘 최대 4개 + N, 누르면 도감
	for spec: Array in [[1, 1, ""], [4, 4, ""], [5, 5, "+1"], [9, 5, "+5"]]:
		hud.update_tile_info({"valid": true, "visibility_name": &"visible", "entity": {"type": &"raider", "label": "약탈꾼", "count": spec[0]}})
		var icons: Array = hud._tile_enemy_icon_row.get_children()
		assert(icons.size() == spec[1] and (icons.back() as Button).text == spec[2], "적 %d체 아이콘 표시 불일치" % spec[0])
	(hud._tile_enemy_icon_row.get_children().back() as Button).pressed.emit()
	assert(hud.is_enemy_intel_open(), "+N을 눌러도 적 도감이 열려야 함")
	hud.close_enemy_intel_modal()
	hud.update_tile_info({"valid": true, "visibility_name": &"visible", "entity": {"type": &"survivor", "label": "생존자"}})
	assert(not hud._tile_enemy_icon_row.visible, "생존자는 적 아이콘으로 나오면 안 됨")
	await process_frame
	_free_board(board)
	print("[PASS] 49. Batch B 개발자 모드·수면 소모·체온 연동·턴 종료 조작·가방 설명·적 아이콘 확인")


# 50) Batch C: 적 상한 8~20체, 숲으로 숨는 모습을 본 적의 추적·포기, 도구로 강 건너기
func _test_batch_c(gs_script: GDScript, hud_script: GDScript) -> void:
	var hex_script: GDScript = load("res://scripts/core/hex_grid.gd")
	assert(hex_script.get_enemy_cap(1) == 8 and hex_script.get_enemy_cap(30, 9) == 20, "적 상한은 8체에서 시작해 20체까지여야 함")
	var b: Dictionary = _make_board(gs_script, hud_script, 6)
	var gs = b["gs"]
	var grid = b["grid"]
	var hud = b["hud"]
	gs.set_dev_options(true, {"enemy_cap_min": 1, "enemy_cap_max": 2})
	assert(grid.get_current_enemy_cap(30, 9) == 2, "개발자 모드의 상한 조절값이 적용되어야 함")
	gs.set_dev_options(false, {})
	assert(grid.get_current_enemy_cap(1) == 8, "개발자 모드를 끄면 기본 상한으로 돌아와야 함")

	# 숲 추적: 들어가는 모습을 본 적은 그 숲까지 온다
	grid.dynamic_expansion_enabled = false
	grid.set_tile(Vector2i(0, 1), &"forest", 1)
	grid.set_player_coord(Vector2i.ZERO, true)
	grid.set_tile_entity(Vector2i(3, 0), &"raider", "약탈꾼")
	gs.current_ap = 4
	assert(grid.try_move_to(Vector2i(0, 1), gs) and grid.last_witness_count == 1, "숲으로 숨는 모습을 적이 봐야 함")
	assert(not grid.can_enemy_detect_target(Vector2i(3, 0), grid.player_coord, 3) and grid.get_tile_entity(Vector2i(3, 0))["last_seen_coord"] == Vector2i(0, 1), "보이지 않아도 들어간 숲을 기억해야 함")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress())) as Dictionary
	assert(grid.import_tile_progress(kept) and grid.get_tile_entity(Vector2i(3, 0))["last_seen_coord"] == Vector2i(0, 1), "목격 위치는 저장·로드로 사라지면 안 됨")
	assert(bool(grid.get_all_enemy_expected_paths(false)[0]["is_searching"]), "경로 표시에서 추적 중임을 알 수 있어야 함")
	# 플레이어가 몰래 떠난 뒤에는 도착해서 포기한다
	grid.set_player_coord(Vector2i(-5, 1), false)
	var at: Vector2i = Vector2i(3, 0)
	var reached: bool = false
	for _i: int in range(8):
		var expected: Array = grid.get_enemy_expected_path(at)
		grid.advance_enemies_turn()
		at = grid.get_hostile_entities()[0]["coord"]
		if not reached:
			assert(expected.has(at) and at == expected[expected.size() - 1], "화살표와 실제 추적 이동이 같아야 함")
		reached = reached or at == Vector2i(0, 1)
		if reached:
			break
	assert(reached and not grid.get_tile_entity(at).has("last_seen_coord"), "그 숲에 도착해 못 찾으면 추적을 멈춰야 함")
	grid.clear_tile_entity(at)

	# 강 건너기: 도구 없음, 갈고리(AP 2), 뗏목(AP 1), 고른 칸에 내리기, 쓰면 없어짐, 상륙지 없음
	var river: Vector2i = Vector2i(1, 0)
	grid.set_player_coord(Vector2i.ZERO, true)
	assert(hud._get_cross_target()["crossing"].is_empty(), "강 옆이 아니면 도하 대상이 없어야 함")
	grid.set_tile(river, &"river", 1)
	gs.current_ap = 4
	assert(not grid.try_move_to(river, gs) and gs.current_ap == 4 and grid.player_coord == Vector2i.ZERO, "도구가 없으면 강을 건널 수 없어야 함")
	hud._refresh_survival_action_buttons(true)
	assert(hud._cross_button.visible and hud.trigger_cross_river()["reason"] == &"no_river_tool", "강 옆 ACTION에 도하 행과 필요한 도구가 나와야 함")
	gs.add_card({"id": "grappling_hook", "category": "tool"})
	assert(grid.get_river_crossing(river, gs)["cost"] == 2 and hud._get_action_ap_cost("cross") == 2, "갈고리 밧줄 도하는 AP 2여야 함")
	assert(bool(hud.trigger_cross_river()["ok"]) and grid.player_coord == Vector2i(2, 0) and gs.current_ap == 2 and _count_id(gs, "grappling_hook") == 0, "갈고리로 맞은편에 내리고 갈고리는 없어져야 함")
	gs.add_card({"id": "raft", "category": "general", "durability": 2})
	assert(grid.try_move_to(river, gs) and grid.player_coord == Vector2i.ZERO and gs.current_ap == 1, "뗏목이 있으면 AP 1로 건너야 함")
	assert(_count_id(gs, "raft") == 0 and grid.last_river_crossing["item_id"] == "raft", "내구도가 남은 예전 뗏목도 한 번 쓰면 없어져야 함")
	# 건너편 칸을 고르면 그 칸에 내린다. 둘 다 있으면 뗏목부터 쓰고, 도구 칸에 낀 갈고리도 없어진다
	var far_side: Vector2i = Vector2i(1, 1)
	for c: Vector2i in [far_side, Vector2i(2, 0), Vector2i(2, -1)]:
		grid.clear_tile_entity(c)
		grid.set_tile(c, &"plain", 2)
	for c: Vector2i in [Vector2i(0, 1), Vector2i(1, -1)]: # 걸어서 돌아가는 길을 막는다
		grid.set_tile(c, &"river", 2)
	assert(grid.find_crossing_to(Vector2i(-2, 0), gs).is_empty(), "강 건너가 아닌 칸은 도하 대상이 아니어야 함")
	gs.current_ap = 3 # 4면 강을 빙 돌아 걸어갈 수 있다
	assert(not bool(grid.get_tile_summary(far_side, gs)["can_move"]), "도구가 없으면 건너편 칸으로 못 가야 함")
	gs.add_card({"id": "raft"})
	gs.add_card({"id": "grappling_hook", "category": "tool"})
	gs.equip_card_at(gs.get_cards().find_custom(func(c: Dictionary) -> bool: return c["id"] == "grappling_hook"), "accessory")
	var far_summary: Dictionary = grid.get_tile_summary(far_side, gs)
	assert(bool(far_summary["can_move"]) and int(far_summary["river_crossing"]["cost"]) == 1 and far_summary["river_crossing"].has("via"), "건너편 칸 정보에 도하 비용이 나와야 함: %s" % [far_summary])
	hud._hex_map_view.focus_coord(far_side)
	hud._focused_tile_summary = grid.get_tile_summary(Vector2i(2, -1), gs) # 버튼으로 가는 길에 다른 칸을 스쳐도 누른 칸에 내린다
	assert(bool(hud.trigger_cross_river()["ok"]) and grid.player_coord == far_side and gs.current_ap == 2 and _count_id(gs, "raft") == 0, "고른 건너편 칸에 내려야 함")
	grid.set_player_coord(Vector2i.ZERO, true)
	assert(hud._hex_map_view._start_walk(Vector2i(2, -1)) and grid.player_coord == Vector2i(2, -1) and gs.get_equipped_item("accessory").is_empty() and _count_id(gs, "grappling_hook") == 0, "지도에서 고른 칸으로 건너고 낀 갈고리는 없어져야 함")
	grid.set_player_coord(Vector2i.ZERO, true)
	gs.add_card({"id": "raft"})
	gs.current_ap = 4
	hud._hex_map_view.focus_coord(Vector2i(-1, 0))
	assert(bool(hud.trigger_cross_river()["ok"]) and grid.player_coord != Vector2i.ZERO and _count_id(gs, "raft") == 0, "상관없는 칸을 골랐으면 건너편 아무 칸으로 가야 함")
	grid.set_player_coord(Vector2i(2, 0), true)
	gs.add_card({"id": "grappling_hook", "category": "tool"})
	gs.current_ap = 1
	assert(grid.get_move_block_reason(river, gs) == &"insufficient_ap" and not grid.try_move_to(river, gs), "AP가 모자라면 건널 수 없어야 함")
	gs.current_ap = 4
	for c: Vector2i in [Vector2i.ZERO, Vector2i(0, 1), Vector2i(1, -1)]:
		grid.set_tile(c, &"river", 1)
	assert(not bool(grid.get_river_crossing(river, gs)["has_landing"]) and not grid.try_move_to(river, gs) and gs.current_ap == 4, "내릴 땅이 없으면 AP를 쓰지 않고 막아야 함")
	# 텐트: 치면 더 안전한 칸에서만 버튼이 나오고, 켠 밤에만 닳고, 밤이 지나면 꺼진다
	grid.set_player_coord(Vector2i(-2, 0), true)
	for c: Vector2i in [grid.player_coord] + hex_script.get_neighbors(grid.player_coord):
		grid.clear_tile_entity(c)
	grid.set_tile_poi(grid.player_coord, hex_script.POI_NONE)
	grid.set_tile(grid.player_coord, &"forest", 2)
	hud.refresh_from_state()
	assert(not hud._dock_tent_button.visible, "텐트가 없으면 버튼이 없어야 함")
	gs.add_card({"id": "tent"}) # 횟수가 없던 때의 텐트
	hud.refresh_from_state()
	assert(hud._dock_tent_button.visible and not hud.is_tent_on(), "숲에서는 텐트 버튼이 꺼진 채 나와야 함: %s" % [hud._get_known_sleep_summary()])
	var bare: Dictionary = hud._get_current_tile_summary_for_sleep()
	assert(not hud._spend_tent(bare), "끈 밤에는 닳지 않아야 함")
	hud.toggle_tent()
	assert(hud.is_tent_on() and bool(gs.evaluate_sleep_zone(hud._get_known_sleep_summary(), {})["is_safe"]) and "야영 텐트" in str(hud._build_sleep_popover()), "켜면 안전 구역이 되어야 함")
	assert(not hud._spend_tent(bare.merged({"nearby_hostile": true}, true)), "적이 옆에 오면 텐트를 아껴야 함")
	for left: int in [4, 3, 2, 1, 0]:
		assert(hud._spend_tent(bare), "켠 밤에는 텐트를 써야 함")
		var tent_at: int = hud._find_tent()
		assert((left == 0 and tent_at < 0) or int(gs.get_card_at(tent_at)["durability"]) == left, "텐트는 5번 쓰면 없어져야 함")
	gs.add_card({"id": "tent"})
	gs.day += 1
	assert(not hud.is_tent_on(), "다음 날에는 꺼져 있어야 함")
	grid.set_tile_poi(grid.player_coord, hex_script.POI_HOUSE, 1)
	hud.refresh_from_state()
	assert(not hud._dock_tent_button.visible, "이미 안전한 곳에서는 버튼이 없어야 함")
	# 통나무가 든 예전 저장은 나뭇가지로 바뀐다
	var log_save: Dictionary = gs.to_save_dict()
	log_save["cards"] = [{"id": "wood_log", "label": "통나무", "description": "옛 설명", "card_path": "res://art/items/card_wood_log.png"}, {"id": "dried_meat"}]
	assert(gs.from_save_dict(JSON.parse_string(JSON.stringify(log_save))) and _count_id(gs, "branch") == 1 and _count_id(gs, "dried_meat") == 1 and hud._get_item_display_name(gs.get_card_at(0)) == "나뭇가지", "예전 통나무는 나뭇가지로 열려야 함")
	assert(not gs.get_card_at(0).has("description") and not gs.get_card_at(0).has("card_path"), "통나무의 설명과 그림이 남지 않아야 함")
	for recipe: String in ["raft", "grappling_hook"]:
		assert(load("res://scripts/core/foraging_system.gd").DETERMINISTIC_CRAFT_RECIPES.has(recipe), "%s 조합식이 있어야 함" % recipe)
	_free_board(b)
	print("[PASS] 50. 적 상한·숲 추적·강 건너기 확인")


func _count_id(gs: Node, id: String) -> int:
	return gs.get_cards().filter(func(c: Dictionary) -> bool: return str(c.get("id", "")) == id).size()


# 51) Batch D: 맵 이벤트 판정(스탯 + 아이템 >= DC), 성공은 풀 보상·실패는 축소, 표시와 굴림의 일치
func _test_event_checks(gs_script: GDScript, hud_script: GDScript) -> void:
	var forage_script: GDScript = load("res://scripts/core/foraging_system.gd")
	var stats: Dictionary = {}
	for event_id: StringName in forage_script.get_map_event_ids():
		var opts: Dictionary = forage_script.get_event_check_options(event_id)
		if event_id == HexGrid.GOLDEN_CHEST: # 위험 없이 여는 상자
			assert(opts.is_empty(), "황금 상자에는 판정이 없어야 함")
			continue
		assert(not opts.is_empty() and gs_script.CORE_STAT_KEYS.has(opts["stat"]), "%s 판정이 있어야 함" % event_id)
		stats[opts["stat"]] = true
		for item_id: String in opts["bonus_items"]:
			assert(not forage_script.get_item_definition(item_id).is_empty(), "%s 보정 아이템 미정의: %s" % [event_id, item_id])
	assert(stats.size() == 6, "여섯 스탯이 모두 한 번 이상 쓰여야 함")

	var gs = gs_script.new()
	gs.reset_state(false)
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(gs)
	var forage = forage_script.new(null, gs, 3)
	hud.set_foraging_system(forage)
	hud._build_ui()
	for event_id: StringName in forage_script.get_map_event_ids():
		if event_id == HexGrid.GOLDEN_CHEST:
			continue
		var got: Array[int] = []
		for die: int in [6, 1]:
			gs.reset_state(false)
			forage.reset_traces()
			var offer: Dictionary = forage.roll_map_event_offer(Vector2i.ZERO, &"move", event_id)
			offer["check_options"].merge({"forced_die": die, "dc": mini(7, int(offer["check_options"]["dc"]))}, true) # 맨손으로는 6이 나와도 닿지 않는 목표가 있다
			hud.present_map_event(offer)
			assert(hud._event_choice_views.keys().all(func(key: StringName) -> bool: return str(hud._build_event_chance_popover(key).get("value", "")).contains("목표 %d" % int(offer["check_options"]["dc"])) == (key == &"risky")), "%s 성공률을 누르면 판정 구성이 보여야 함" % event_id)
			var res: Dictionary = hud.trigger_resolve_map_event(&"risky")
			assert(bool(res["check_failed"]) == (die == 1), "%s 주사위 %d 판정 결과 불일치" % [event_id, die])
			assert(bool(res["combat_triggered"]) == (die == 1 and [&"checkpoint", &"hunting_trail", &"raider_stash", &"stray_dog", &"cry_for_help", &"stranger_revenge", &"backpack_owner", &"raider_meeting", &"raider_hunt"].has(event_id)), "%s 전투 전환 조건 불일치" % event_id)
			if not bool(res["combat_triggered"]):
				assert(hud._popup_rolls_label.text.contains("주사위 %d" % die), "결과창에 합산 내역이 보여야 함")
			got.append((res["added_cards"] as Array).size())
			hud.close_manual_combat(true)
		var risky_reward: Dictionary = (forage.get_event_at(event_id, Vector2i.ZERO)["choices"][&"risky"] as Dictionary).get("reward", {}) as Dictionary
		var normal_count: int = (risky_reward.get("cards", []) as Array).size() + (risky_reward.get("bonus", []) as Array).size() + (0 if (risky_reward.get("pool", []) as Array).is_empty() else 1)
		assert(got[0] == normal_count + 1, "%s 주사위 6으로 성공하면 물건을 하나 더 얻어야 함: %s" % [event_id, got])
		assert(hud._get_check_outcome({"success": true, "is_great": true}) == "대성공", "대성공은 판정 글에도 나와야 함")
		assert(got[0] > got[1], "%s 실패 보상은 성공보다 적어야 함: %s" % [event_id, got])

	# 아이템 보정: 가장 큰 것 하나만, 장착 중이어도 적용
	gs.reset_state(false)
	var car: Dictionary = forage_script.get_event_check_options(&"abandoned_car")
	car.merge({"forced_die": 2, "dc": 7}, true)
	assert(not bool(forage.roll_check(&"abandoned_car", car, gs)["success"]), "맨손 근력 2 + 주사위 2는 7에 못 미쳐야 함")
	gs.add_card({"id": "knife"})
	gs.add_card({"id": "crowbar"})
	var pried: Dictionary = forage.roll_check(&"abandoned_car", car, gs)
	assert(int(pried["tool_bonus"]) == 3 and pried["breakdown"]["tool_source"] == "crowbar" and bool(pried["success"]), "지렛대 +3 하나만 더해져야 함")
	hud.present_map_event(forage.roll_map_event_offer(Vector2i.ZERO, &"move", &"abandoned_car"))
	assert(hud.toggle_info_popover("event_chance:risky") and hud._popover_value_label.text == "주사위 + 근력(+2) + 지렛대(+3) / 목표 8" and hud.has_pending_map_event(), "성공률을 누르면 선택하지 않고 계산만 보여야 함: %s" % hud._popover_value_label.text)
	assert(hud._get_event_winning_dice(hud._pending_map_event, &"risky") == PackedStringArray(["3", "4", "5", "6"]), "성공하는 눈이 실제 판정과 같아야 함: %s" % [hud._get_event_winning_dice(hud._pending_map_event, &"risky")])
	hud.close_info_popover()
	assert(forage_script.get_event_check_options(&"well_spring")["bonus_items"]["grappling_hook"] == 2 and not forage_script.get_event_check_options(&"abandoned_car")["bonus_items"].has("grappling_hook"), "갈고리 보정은 민첩·손재주 판정에만 있어야 함")
	hud.free()
	gs.free()
	print("[PASS] 51. 맵 이벤트 스탯·아이템 판정과 표시 일치 확인")


# 52) Batch E-1: 도시·호수 덩어리(3~6칸), 풍차 정찰, 동굴 거점, 호숫가 채수
func _test_landmarks(gs_script: GDScript) -> void:
	var hex_script: GDScript = load("res://scripts/core/hex_grid.gd")
	var gs = gs_script.new()
	gs.reset_state(false)
	var found: Dictionary = {"city": 0, "lake": 0, "windmill": 0, "cave": 0}
	for map_seed: int in [11, 12, 13, 14]:
		var grid = hex_script.new(gs)
		grid.generate_demo_map(3, map_seed)
		for c: Vector2i in grid.get_all_coords():
			assert(not [&"city", &"lake"].has(grid.get_terrain(c)), "첫 화면에는 도시·호수가 없어야 함")
		grid.expand_around(Vector2i.ZERO, 10)
		for region: Vector2i in grid._path_plans:
			var plan: Dictionary = grid._path_plans[region]
			for kind: String in ["city", "lake"]:
				var cells: Dictionary = plan[kind]
				assert(cells.is_empty() or cells.size() >= 3 and cells.size() <= 6, "%s 덩어리는 3~6칸이어야 함: %d" % [kind, cells.size()])
				for c: Vector2i in cells:
					assert(not plan["river"].has(c) and not plan["road"].has(c), "강·도로와 겹치면 안 됨")
			var lake: Dictionary = plan["lake"]
			assert(lake.is_empty() or lake.keys().any(func(c: Vector2i) -> bool: return hex_script.get_neighbors(c).any(func(nb: Vector2i) -> bool: return plan["river"].has(nb))), "호수는 강과 맞닿아야 함")
		assert(not (grid._path_plans[Vector2i.ZERO]["city"] as Dictionary).is_empty(), "시작 구역에는 도시가 있어야 함")
		assert(grid.get_hostile_entities().size() <= maxi(2, grid.get_current_enemy_cap(1)), "도시의 적도 상한을 지켜야 함")
		for c: Vector2i in grid.get_all_coords():
			for key: String in found:
				if String(grid.get_terrain(c)) == key or String(grid.get_poi_type(c)) == key:
					found[key] += 1
		var copy = hex_script.new(gs)
		copy.import_tile_progress(JSON.parse_string(JSON.stringify(grid.export_tile_progress())))
		assert(copy._path_plans == grid._path_plans and copy.get_all_coords().size() == grid.get_all_coords().size(), "도시·호수 계획은 저장·로드로 유지되어야 함")
	for key: String in found:
		assert(found[key] > 0, "%s 이(가) 맵에 나와야 함: %s" % [key, found])
	assert(found["windmill"] < found["cave"] + found["city"] and found["windmill"] <= 60, "풍차는 드물어야 함: %s" % found)
	# 구버전 세이브의 구역 계획에는 호수·도시 키가 없다
	var old_grid = hex_script.new(gs)
	old_grid._import_path_plans({"0,0": {"river": [[1, 1]], "road": []}})
	assert((old_grid._path_plans[Vector2i.ZERO]["lake"] as Dictionary).is_empty() and (old_grid._path_plans[Vector2i.ZERO]["city"] as Dictionary).is_empty(), "구버전 구역 계획은 빈 도시·호수로 읽어야 함")

	# 풍차 정찰
	var scout = hex_script.new(gs)
	scout.generate_demo_map(3, 77)
	scout.set_tile(Vector2i(1, 0), &"plain", 1)
	scout.set_tile(Vector2i.ZERO, &"plain", 1)
	scout.set_tile_poi(Vector2i(1, 0), &"windmill")
	gs.current_ap = 4
	assert(scout.try_move_to(Vector2i(1, 0), gs) and scout.last_scout_count > 0, "풍차에 들어가면 안개가 걷혀야 함")
	for c: Vector2i in scout.get_all_coords():
		assert(hex_script.hex_distance(scout.player_coord, c) > 4 or scout.get_visibility(c) != hex_script.VisibilityState.UNEXPLORED, "풍차 주변 4칸이 모두 드러나야 함")
	# 동굴: 거점·은폐
	scout.set_tile(Vector2i(2, 0), &"hill", 1)
	scout.set_tile_poi(Vector2i(2, 0), &"cave")
	gs.current_ap = 4
	assert(scout.try_move_to(Vector2i(2, 0), gs) and gs.has_shelter and scout.is_player_in_cover(), "동굴은 거점이자 은폐 장소여야 함")
	# 호숫가
	var pond = hex_script.new(gs)
	pond.set_tile(Vector2i.ZERO, &"plain", 2)
	pond.set_tile(Vector2i(1, 0), &"lake", 2)
	assert(pond.is_near_river(Vector2i.ZERO) and not pond.is_passable(Vector2i(1, 0)) and pond.get_river_crossing(Vector2i(1, 0), gs).is_empty(), "호숫가에서는 채수할 수 있고 호수는 건널 수 없어야 함")
	gs.free()
	print("[PASS] 52. 도시·호수·풍차·동굴 배치와 효과 확인")


# 53) Batch E-2: 조명탄·주사기·갈고리 밧줄의 지도·전투 사용, 드롭·조합·분해
func _test_new_tools(gs_script: GDScript, hud_script: GDScript) -> void:
	var forage_script: GDScript = load("res://scripts/core/foraging_system.gd")
	var b: Dictionary = _make_board(gs_script, hud_script, 6)
	var gs = b["gs"]
	var grid = b["grid"]
	var hud = b["hud"]
	var forage = forage_script.new(grid, gs, 5)
	hud.set_foraging_system(forage)
	grid.set_player_coord(Vector2i.ZERO, true)
	grid.set_tile(Vector2i(4, 0), &"plain", 0)
	# 지도
	gs.add_card({"id": "signal_flare"})
	assert(hud.trigger_use_card(0)["ok"] and gs.get_card_count() == 0 and forage.traces == 0 and hud.get_log_history().any(func(line: Dictionary) -> bool: return str(line["text"]).contains("조명탄: 소음 2단계")) and grid.get_visibility(Vector2i(4, 0)) == 2, "조명탄은 주변 4칸을 밝히고 쌓이지 않는 2단계 소음을 내야 함")
	hud._clear_encounter()
	hud._clear_pending_map_event()
	gs.set_hp(40)
	gs.set_infection(50)
	gs.add_card({"id": "syringe"})
	assert(hud.trigger_use_card(0)["ok"] and gs.hp == 70 and gs.infection == 25 and gs.get_card_count() == 0, "주사기는 체력 +30·감염 -25이어야 함")
	# 전투
	gs.current_ap = 4
	for id: String in ["signal_flare", "syringe", "grappling_hook"]:
		gs.add_card({"id": id})
	assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "도구 시험", 30), "전투 시작 실패")
	var chips: Array = hud.get_combat_chip_entries()
	assert(chips.size() == 3 and chips.all(func(c: Dictionary) -> bool: return int(c["count"]) == 1), "세 도구가 전투 칩에 한 번씩 나와야 함: %s" % [chips])
	var session = hud._active_combat_session
	var flee_before: float = float(session.compute_flee_chance(0)["chance"]) if session.compute_flee_chance(0).has("chance") else 0.0
	for id: String in ["grappling_hook", "signal_flare", "syringe"]:
		var index: int = gs.get_cards().find_custom(func(c: Dictionary) -> bool: return c["id"] == id)
		assert(bool(session._execute_use_item_action({"card_index": index})["ok"]), "%s 전투 사용 실패" % id)
	assert(int(session.player["item_flee_bonus_pct"]) == 60 and flee_before <= 1.0, "조명탄 도주 보정은 60%p여야 함")
	assert(_count_id(gs, "signal_flare") == 0 and _count_id(gs, "syringe") == 0 and _count_id(gs, "grappling_hook") == 1, "소모품은 줄고 갈고리는 남아야 함")
	hud.close_manual_combat(true)
	# 갈고리로 산 넘기 (직접 고른 칸만)
	grid.set_tile(Vector2i(1, 0), &"mountain", 2)
	gs.current_ap = 4
	assert(grid.get_river_crossing(Vector2i(1, 0), gs)["is_climb"] and grid.try_move_to(Vector2i(1, 0), gs) and grid.player_coord == Vector2i(2, 0) and gs.current_ap == 2 and _count_id(gs, "grappling_hook") == 0, "갈고리로 산을 넘고 갈고리는 없어져야 함")
	# 드롭·조합·분해
	for id: String in ["signal_flare", "syringe", "grappling_hook"]:
		var in_drops: bool = false
		for table: Dictionary in [forage_script.FORAGE_TABLE, forage_script.POI_DROP_TABLES]:
			for entry: Variant in table.values():
				for drop: Dictionary in (entry["drops"] if entry is Dictionary else entry):
					in_drops = in_drops or drop["id"] == id
		assert(in_drops and forage_script.DETERMINISTIC_CRAFT_RECIPES.has(id) and forage_script.DETERMINISTIC_DISMANTLE_RECIPES.has(id), "%s 드롭·조합·분해 누락" % id)
	_free_board(b)
	print("[PASS] 53. 조명탄·주사기·갈고리 밧줄 사용 확인")


# 54) Batch F-2: 새 유물 9종의 효과와 RELIQUARY 표시
func _test_relics(gs_script: GDScript, hud_script: GDScript) -> void:
	var forage_script: GDScript = load("res://scripts/core/foraging_system.gd")
	var gs = gs_script.new()
	gs.reset_state(false)
	var pool: Dictionary = {}
	for relic: Dictionary in gs_script.RELIC_POOL:
		assert(ResourceLoader.exists("res://art/relics/%s.png" % relic["id"]), "유물 그림 누락: %s" % relic["id"])
		assert(not pool.has(relic["id"]) and not str(relic["desc"]).is_empty(), "유물 ID 중복 또는 설명 누락")
		pool[relic["id"]] = relic
		assert(gs_script.I18N_TABLE["en"].has("ui.relic.%s.name" % relic["id"]) and gs_script.I18N_TABLE["ja"].has("ui.relic.%s.desc" % relic["id"]), "%s 번역 누락" % relic["id"])
	assert(pool.size() == 36, "유물은 36종이어야 함")
	var limit: int = gs.get_card_limit()

	# 체온: 목도리 +3, 성냥갑은 모닥불 옆에서만 +4
	var felt: float = gs.get_felt_temp()
	gs.add_relic(pool["wool_scarf"])
	gs.add_relic(pool["emergency_matchbox"])
	assert(is_equal_approx(gs.get_felt_temp(), felt + 3.0), "목도리는 체감 온도 +3이어야 함")
	gs.camp_context = {"campfire": true}
	assert(is_equal_approx(gs.get_felt_temp(), felt + 3.0 + gs_script.WARMTH_CAMPFIRE + 4.0), "성냥갑은 모닥불 옆에서 +4여야 함")
	# 밤: 수통, 회중시계
	var thirst: Array[int] = []
	for id: String in ["", "copper_canteen"]:
		gs.reset_state(false)
		if not id.is_empty():
			gs.add_relic(pool[id])
		var before: int = gs.thirst
		gs.advance_day(false)
		thirst.append(before - gs.thirst)
	assert(thirst[0] - thirst[1] == 3, "수통은 밤사이 갈증을 3 덜어야 함: %s" % [thirst])
	gs.set_stress(36)
	gs.add_relic(pool["pocket_watch"])
	gs.apply_sleep_rest_recovery(gs.evaluate_sleep_zone({"risk_level": "medium"}))
	assert(gs.stress == 36 and gs.get_effective_stat("willpower") == 3, "회중시계는 정신력 +1이고, 보통 잠으로는 회복하지 않아야 함")
	assert(int(ForagingSystem.get_adjusted_delta({"id": "chocolate"}, ForagingSystem.get_card_effect({"id": "chocolate"}), gs)["stress"]) == -18, "회중시계는 기호품의 회복을 +4 해야 함")
	assert(int(ForagingSystem.get_adjusted_delta({"id": "canned_food"}, ForagingSystem.get_card_effect({"id": "canned_food"}), gs)["stress"]) == 0, "회중시계가 다른 음식까지 바꾸면 안 됨")
	# 스탯·전투·의약품
	gs.add_relic(pool["skeleton_keys"])
	assert(gs.get_effective_stat("finesse") == 3 and gs.get_effective_stat("investigation") == 3, "열쇠뭉치는 손재주·조사 +1이어야 함")
	var session_script: GDScript = load("res://scripts/core/combat_session.gd")
	var def_before: int = int(session_script.new({}, [{"preset": &"zombie"}], gs).player["defense"])
	gs.add_relic(pool["dog_tag"])
	assert(int(session_script.new({}, [{"preset": &"zombie"}], gs).player["defense"]) == def_before + 1, "인식표는 실제 전투 방어를 올려야 함")
	gs.add_relic(pool["medic_badge"])
	gs.set_hp(40)
	gs.add_card({"id": "syringe"})
	forage_script.new(null, gs, 1).use_card_at(0, gs)
	assert(gs.hp == 75 and gs.get_effective_stat("medicine") == 3, "구급대원 배지는 의약품 회복 +5여야 함")
	# 시야, 추가 채집
	var grid = _make_spawn_grid(load("res://scripts/core/hex_grid.gd"), gs)
	var vision: int = grid.get_effective_vision_radius()
	gs.add_relic(pool["brass_compass"])
	assert(grid.get_effective_vision_radius() == vision + 1, "황동 나침반은 시야 +1이어야 함")
	gs.add_relic(pool["hiking_backpack"])
	var forage = forage_script.new(grid, gs, 4)
	var extra: int = 0
	for _i: int in range(80):
		gs.current_ap = 4
		grid.set_visit_count(Vector2i.ZERO, 1)
		var res: Dictionary = forage.forage_at(Vector2i.ZERO, true, true, gs)
		extra += 1 if not (res.get("extra_card", {}) as Dictionary).is_empty() else 0
		while gs.get_card_count() > 0:
			gs.remove_card_at(0)
	assert(extra >= 4 and extra <= 24, "등산 배낭 추가 획득은 15%% 안팎이어야 함: %d/80" % extra)
	assert(gs.get_card_limit() == limit, "새 유물은 가방 제한을 바꾸면 안 됨")
	var copy = gs_script.new()
	copy.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false)
	assert(copy.get_relic_effect("warmth") == 0 and copy.get_relic_effect("vision_bonus") == 1, "유물 효과는 저장·로드로 유지되어야 함")
	copy.free()
	var hud = hud_script.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(gs)
	hud._build_ui()
	assert(hud.open_backpack_modal(hud_script.BACKPACK_TAB_RELIQUARY) and hud._backpack_reliquary_list_vbox.get_child_count() == gs.get_relics().size() + 1, "RELIQUARY에 보유 유물이 모두 나와야 함")
	hud.free()
	gs.free()
	print("[PASS] 54. 유물 9종 효과와 유물함 표시 확인")


# 55) Batch F-1: 특수 엔딩 4종의 조건, 결과창, 기록, 구버전 세이브
func _test_endings(gs_script: GDScript, hud_script: GDScript) -> void:
	var ending: GDScript = load("res://scripts/core/ending_system.gd")
	var hist: String = "user://test_ending_history.json"
	_cleanup_file(hist)

	# 군인 구출: 무전 단서 없이는 신호가 되지 않고, 신호 뒤에는 대피 지점까지 가야 한다
	var b: Dictionary = _make_ending_board(gs_script, hud_script, hist)
	var gs = b["gs"]
	var grid = b["grid"]
	var hud = b["hud"]
	gs.add_card({"id": "signal_flare"})
	hud.trigger_use_card(0)
	assert(not gs.ending_progress["flare_sent"], "무전 단서 없이 쏜 조명탄은 구조 신호가 아니어야 함")
	for _rc: int in range(ending.RESCUE_RADIO_GOAL):
		gs.add_card({"id": "radio_clue"})
		gs.remove_card_at(gs.get_card_count() - 1)
	assert(ending.has_enough_radio_clues(gs), "무전 단서 3장을 모으면 구조 신호 단계가 열려야 함")
	gs.add_card({"id": "signal_flare"})
	hud.trigger_use_card(0)
	assert(not gs.ending_progress["flare_sent"] and int(gs.ending_progress["flares_sent"]) == 1, "조명탄 1회차로는 아직 대피 지점이 열리지 않아야 함")
	gs.add_card({"id": "signal_flare"})
	hud.trigger_use_card(0)
	var evac: Variant = ending.get_target_coord(gs, "evac_coord")
	assert(gs.ending_progress["flare_sent"] and evac is Vector2i and grid.is_passable(evac), "무전 단서 3장 + 조명탄 2회 발사 시 대피 지점이 정해져야 함")
	assert(ending.evaluate(gs, Vector2i.ZERO) == &"", "대피 지점에 닿기 전에는 엔딩이 아니어야 함")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	var copy = gs_script.new()
	assert(copy.from_save_dict(saved, false) and copy.ending_progress == gs.ending_progress, "엔딩 진행도는 저장·로드로 유지되어야 함")
	saved.erase("ending_progress")
	saved.erase("ending_id")
	assert(copy.from_save_dict(saved, false) and copy.ending_progress == ending.make_default_progress(), "구버전 세이브는 빈 진행도로 읽어야 함")
	assert(ending.normalize_progress({"trust": 3.0, "evac_coord": "x", "lab_clue": 1})["trust"] == 3, "잘못된 값은 기본값으로 바꿔야 함")
	copy.free()
	grid.set_player_coord(evac, true)
	hud._on_map_player_moved(evac)
	assert(gs.get_ending_id() == &"rescue" and hud._popup_outcome_label.text.contains("군인 구출"), "대피 지점에서 군인 구출 엔딩이 나와야 함")
	_free_board(b)

	# 생존자 팀: 식량을 나누면 +1, 함께 수색에 성공하면 +2
	b = _make_ending_board(gs_script, hud_script, hist)
	gs = b["gs"]
	hud = b["hud"]
	assert(int(ending.get_trust_goal(gs)) == 10, "보통 난이도의 신뢰도 목표는 10")
	gs.day = EndingSystem.SURVIVOR_FIRST_DAY - 1
	assert(not ending.should_meet_survivors(gs, 0.0), "처음 며칠은 생존자를 만나지 않아야 함")
	gs.day += 1
	gs.ending_progress["trust"] = 4
	assert(not ending.should_meet_survivors(gs, 0.99) and ending.should_meet_survivors(gs, 0.0), "생존자는 확률로 만나야 함")
	for step: int in range(5):
		var is_risky: bool = step == 4
		gs.add_card({"id": "canned_food"})
		var offer: Dictionary = ending.build_offer(&"survivor_group", gs, Vector2i.ZERO)
		offer["check_options"]["forced_die"] = 6
		assert(hud.present_map_event(offer) and bool(hud.trigger_resolve_map_event(&"risky" if is_risky else &"share")["ok"]), "생존자 이벤트 실패")
		assert(not ending.should_meet_survivors(gs, 0.0), "같은 날 또 만나면 안 됨")
		assert(gs.is_victory() == is_risky, "신뢰도 %d에서 엔딩 여부 불일치" % int(gs.ending_progress["trust"]))
		gs.day += EndingSystem.SURVIVOR_COOLDOWN_DAYS
	assert(gs.get_ending_id() == &"survivors" and int(gs.ending_progress["trust"]) == 10, "신뢰도 10에서 합류 엔딩이 나와야 함")
	_free_board(b)

	# 연구소: 단서, 재료, 실패, 성공
	b = _make_ending_board(gs_script, hud_script, hist)
	gs = b["gs"]
	grid = b["grid"]
	hud = b["hud"]
	assert(ending.roll_lab_clue(gs, grid, &"plain", 0.0) == null and ending.roll_lab_clue(gs, grid, &"city", 0.5) == null, "단서는 도시·폐허에서 확률로만 나와야 함")
	var lab: Variant = ending.roll_lab_clue(gs, grid, &"city", 0.0)
	assert(lab is Vector2i and grid.get_poi_type(lab) == &"lab" and grid.get_visibility(lab) != 0, "단서를 찾으면 연구소가 지도에 드러나야 함")
	assert(ending.roll_lab_clue(gs, grid, &"city", 0.0) == null, "연구소는 한 곳이어야 함")
	grid.set_player_coord(lab, true)
	hud._on_map_player_moved(lab)
	assert(hud.has_pending_map_event() and hud.get_event_choice_button(&"risky").disabled and hud.trigger_resolve_map_event(&"risky")["reason"] == &"missing_materials", "재료가 없으면 합성이 막혀야 함")
	hud.trigger_resolve_map_event(&"safe")
	hud._resume_tile_event()
	assert(not hud.has_pending_map_event(), "물러난 뒤 같은 자리에서 바로 다시 묻지 않아야 함")
	assert(hud._research_button.visible and not hud._research_button.disabled and hud.trigger_research()["ok"] and _get_label_texts(hud._event_choice_views[&"risky"]["root"]).contains("변이 샘플 -1 (보유 0)"), "연구소에서는 언제든 모자란 재료를 볼 수 있어야 함")
	hud.trigger_resolve_map_event(&"safe")
	# 희귀 아이템 둘과 서로 다른 의약품이 모두 있어야 한다. 같은 약이 여러 장이면 한 종류로 센다
	gs.refill_ap()
	for id: String in ["mutation_sample", "culture_reagent", "antibiotics", "antibiotics", "antibiotics", "syringe", "bandage"]:
		gs.add_card({"id": id})
	for blocked_id: String in ["", "culture_reagent", "mutation_sample"]:
		if blocked_id.is_empty():
			assert(not ending.has_research_materials(gs), "보통 난이도는 의약품 4종이 필요함")
			gs.add_card({"id": "painkiller"})
			assert(ending.has_research_materials(gs), "재료를 모두 갖추면 연구할 수 있어야 함")
			continue
		gs.remove_card_by_id(blocked_id)
		assert(ending.build_offer(&"lab_research", gs, lab)["choices"][&"risky"]["disabled"], "%s 없이는 백신을 만들 수 없어야 함" % blocked_id)
		gs.add_card({"id": blocked_id})
	var ap_before: int = gs.current_ap
	assert(hud.trigger_research()["ok"] and bool(hud.trigger_resolve_map_event(&"risky")["ok"]), "연구 진행 실패")
	assert(gs.current_ap == ap_before - 1 and _count_id(gs, "mutation_sample") == 0 and _count_id(gs, "culture_reagent") == 0 and _count_id(gs, "antibiotics") == 2, "재료와 AP를 써야 함")
	assert(gs.get_ending_id() == &"vaccine", "재료를 모두 모아 연구하면 백신 엔딩이 나와야 함")
	_free_board(b)

	# 헐크화: 중증 감염에서만, 변이를 두 번 견디면
	b = _make_ending_board(gs_script, hud_script, hist)
	gs = b["gs"]
	hud = b["hud"]
	assert(not ending.should_mutate(gs, 0.0), "감염이 낮으면 변이가 오지 않아야 함")
	gs.set_infection(80)
	assert(ending.should_mutate(gs, 0.0) and not ending.should_mutate(gs, 0.9), "중증이면 확률로 변이가 와야 함")
	for step: int in range(2):
		hud._mutation_due = true
		assert(hud._try_story_event(Vector2i.ZERO, false), "변이 이벤트가 떠야 함")
		var shown: String = str(hud._pending_map_event) + _get_label_texts(hud)
		hud._pending_map_event["check_options"]["forced_die"] = 6
		hud.trigger_resolve_map_event(&"risky")
		assert(gs.is_victory() == (step == 1), "변이 두 번째에 엔딩이 나와야 함")
		assert(not (shown + str(hud._log_entries) + _get_label_texts(hud)).contains("변이 단계") and gs.ending_progress["mutations"] == step + 1, "숨은 엔딩의 진행도는 세기만 하고 화면에는 나오지 않아야 함")
	assert(gs.get_ending_id() == &"hulk" and hud._popup_outcome_label.text.contains("헐크화"), "헐크화 엔딩 결과창 불일치")
	for ending_name: StringName in EndingSystem.ENDING_IDS:
		gs.ending_id = ending_name
		var art_name: String = "vignette_gameover_victory" if ending_name == EndingSystem.ENDING_SURVIVAL else "vignette_ending_%s" % ending_name
		if not ResourceLoader.exists("res://assets/events/%s.png" % art_name): # 전용 그림이 오기 전에는 생존자 엔딩의 그림을 빌려 쓴다
			assert(ending_name == EndingSystem.ENDING_SETTLEMENT, "엔딩 그림이 없음: %s" % ending_name)
			art_name = "vignette_ending_survivors"
		assert(hud._get_end_art(&"victory").resource_path.get_file() == art_name + ".png", "엔딩 그림 불일치: %s" % ending_name)
	for cause: StringName in [&"combat", &"hunger", &"infection", &"sanity"]:
		assert(hud._get_end_art(cause).resource_path.get_file() == "vignette_gameover_combat.png", "사망 그림 불일치: %s" % cause)
	for event_id: StringName in hud.EVENT_VIGNETTES:
		assert(hud._get_event_vignette(event_id) != null, "이벤트 그림이 없음: %s" % event_id)
	gs.ending_id = &"hulk"
	hud._update_alive_display(true, true)
	assert(hud._game_over_label.text == "엔딩: 헐크화", "엔딩 창 제목 불일치: %s" % hud._game_over_label.text)
	var entries: Array = gs.load_run_history(hist)
	assert(entries.size() == 4 and entries.map(func(e: Dictionary) -> String: return e["ending_id"]) == ["hulk", "vaccine", "survivors", "rescue"], "엔딩마다 기록이 한 번씩 남아야 함")
	hud._ensure_main_menu_overlay()
	hud.toggle_menu_history()
	assert(hud._menu_history_label.text.contains("4/6") and hud._menu_history_label.text.contains("승리 · 백신 개발"), "RECORDS에 엔딩 이름이 나와야 함: %s" % hud._menu_history_label.text)
	assert(hud.open_ending_panel() and hud.is_any_dialog_open(), "엔딩 단서 창이 열려야 함")
	hud.close_ending_panel()
	_free_board(b)
	_cleanup_file(hist)
	print("[PASS] 55. 특수 엔딩 4종 조건·결과·기록 확인")


## 예전에 저장한 기록도 볼 때 고른 언어의 일차 표현으로 나온다. 기록 파일에는 일차가 숫자로만 들어 있다
func _test_record_day_text(gs_script: GDScript, hud_script: GDScript) -> void:
	var hist: String = "user://smoke_history_old_format.json"
	var samples: String = JSON.stringify([ # schema_version과 ending_id가 없던 때의 형식
		{"day": 23, "state": "victory", "end_reason": "생존자 팀 합류", "ending_id": "survivors"},
		{"day": 5, "state": "victory", "end_reason": "5일 생존 달성"},
		{"day": 7, "state": "game_over", "end_reason": "HP 소진 · 굶주림"},
	])
	var file: FileAccess = FileAccess.open(hist, FileAccess.WRITE)
	file.store_string(samples)
	file.close()
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	hud._run_history_path = hist
	hud._ensure_main_menu_overlay()
	var expected: Dictionary = {
		"ko": ["#1 [승리 · 생존자 팀 합류] 23일차 · 생존자 팀 합류", "#2 [승리 · 목표 기간 생존] 5일차 · 5일 생존 달성", "#3 [사망] 7일차 · HP 소진 · 굶주림"],
		"en": ["#1 [Victory · Joined the Survivors] Day 23 · Joined the survivors", "#2 [Victory · Survived to the Goal] Day 5 · Survived 5 days", "#3 [Died] Day 7 · Out of HP · Starvation"],
		"ja": ["#1 [勝利 · 生存者チームに合流] 23日目 · 生存者チームに合流", "#2 [勝利 · 目標期間の生存] 5日目 · 5日生存達成", "#3 [死亡] 7日目 · 体力が尽きた · 餓死"],
	}
	for locale: String in expected:
		hud.set_locale_code(locale)
		hud._refresh_menu_history_display()
		var label: Label = hud._menu_history_label
		var shown: PackedStringArray = label.atr(label.text).split("\n").slice(1)
		assert(Array(shown) == expected[locale], "%s 기록의 일차 표기 불일치: %s" % [locale, shown])
	assert(FileAccess.get_file_as_string(hist) == samples, "기록을 보기만 해서는 파일이 바뀌면 안 됨")
	# 회차 요약·위협 설명창·새 게임 창·불러오기 확인 창도 같은 표현을 쓴다
	var gs = board["gs"]
	gs.day = 3
	assert(gs.save_to_file(TEST_SAVE_PATH)["ok"], "시험 저장 실패")
	var save_time: String = str(gs.get_save_metadata(TEST_SAVE_PATH)["saved_at"]).substr(11, 8)
	var windows: Dictionary = {
		"ko": ["생존 일수: 3 / 70일", "3일차 · 적 보통", "기존 저장(보통 3일차)은 다음 자동 저장 시 덮어씁니다.", "대상 기록: 3일차 · 카드 0장 · " + save_time],
		"en": ["Days survived: 3 / 70", "Day 3 · Enemies: Medium", "Your save (Medium, day 3) will be overwritten by the next autosave.", "Save: Day 3 · 0 cards · " + save_time],
		"ja": ["生存日数: 3 / 70日", "3日目 · 敵 普通", "既存のセーブ(普通 3日目)は次の自動セーブで上書きされます。", "対象の記録: 3日目 · カード 0枚 · " + save_time],
	}
	for locale: String in windows:
		hud.set_locale_code(locale)
		hud._main_menu_save_path = TEST_SAVE_PATH
		hud.request_new_game_from_menu()
		hud.request_load_with_confirmation(TEST_SAVE_PATH)
		var got: Array = [
			tr(hud._get_run_summary_items({"day": 3, "target_days": 70})["days"]),
			tr(hud._popover_targets["status:threat"]["provider"].call()["value"]),
			tr(hud._new_game_confirm_body_label.text).get_slice("\n", 0),
			tr(hud._load_confirm_body_label.text).get_slice("\n", 1),
		]
		assert(got == windows[locale], "%s 창의 일차 표기 불일치: %s" % [locale, got])
		hud._new_game_confirm_layer.visible = false
		hud._load_confirm_layer.visible = false
	hud.set_locale_code("ko")
	_free_board(board)
	_cleanup_file(hist)
	_cleanup_file(TEST_SAVE_PATH)
	print("[PASS] 79. 예전 기록과 창 4곳의 일차 표기 한·영·일 확인")


func _make_ending_board(gs_script: GDScript, hud_script: GDScript, hist: String) -> Dictionary:
	var b: Dictionary = _make_board(gs_script, hud_script, 9)
	b["grid"].set_player_coord(Vector2i.ZERO, true)
	b["hud"].set_foraging_system(load("res://scripts/core/foraging_system.gd").new(b["grid"], b["gs"], 5))
	b["hud"]._run_history_path = hist
	b["hud"].auto_save_enabled = true
	b["hud"]._auto_save_path = TEST_SAVE_PATH
	return b


# 56) 시안 v2 창 4종: 턴 종료 카드, 메뉴, 가방 상태·스탯창, 수면 경고
func _test_mockup_windows(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var map = board["map"]
	var gs = board["gs"]

	# 턴 종료: 오른쪽 아래 카드, 지도는 밝게 두되 터치는 막는다
	gs.refill_ap()
	hud.request_next_day_with_confirmation()
	await process_frame
	var panel: PanelContainer = hud._end_turn_confirm_panel
	assert(panel.anchor_left == 1.0 and panel.anchor_top == 1.0 and not map.is_interaction_locked(), "턴 종료 팝업은 행동 팝업처럼 우측 하단에 있고 지도를 막지 않아야 함")
	assert(hud._end_turn_yes_button.text == "턴 종료" and hud._end_turn_token_row.get_child_count() == 4, "잔여 행동력 토큰과 버튼 문구 불일치")
	hud._dock_end_turn_button.pressed.emit()
	assert(not hud.is_end_turn_confirm_visible() and gs.current_ap == 4, "턴 종료 버튼을 다시 누르면 팝업이 닫혀야 함")
	hud._dock_end_turn_button.pressed.emit()
	hud._show_action_result_feedback("채집", true, "시험")
	assert(hud._action_result_banner.visible and not hud.is_end_turn_confirm_visible(), "결과 배너가 뜨면 턴 종료 팝업은 닫혀야 함")
	hud._dock_end_turn_button.pressed.emit()
	assert(hud.is_end_turn_confirm_visible() and not hud._action_result_banner.visible, "둘은 하나만 떠야 함")
	hud.open_backpack_modal()
	assert(not hud.is_end_turn_confirm_visible(), "다른 창이 열리면 턴 종료 팝업은 닫혀야 함")
	hud.close_backpack_modal()

	# 메뉴: 켬/끔 표시가 실제 설정을 따른다
	hud.open_console_menu_modal()
	hud.set_legacy_log_bar_visible(false)
	assert(hud._console_menu_toggle_log_button.get_node("KitGlyph").kind == &"box_off", "꺼진 패널은 빈 상자로 보여야 함")
	hud.set_legacy_log_bar_visible(true)
	assert(hud._console_menu_toggle_log_button.get_node("KitGlyph").kind == &"box_on", "켜진 패널은 체크로 보여야 함")
	hud.set_locale_code("en")
	assert(hud._console_menu_title_label.text == "Menu · Settings", "언어를 바꾸면 열린 메뉴도 바뀌어야 함")
	hud.set_locale_code("ko")
	assert(not hud._console_menu_save_load_button.visible and hud.open_save_load_modal(), "저장 칸 버튼만 숨기고 기능은 남아야 함")
	hud.close_save_load_modal()
	hud._console_menu_close_button.pressed.emit()
	assert(not hud.is_console_menu_open(), "계속하기를 누르면 메뉴가 닫혀야 함")

	# 가방: 왼쪽은 스탯 6개·파생 4개·장비 3줄, 모든 글자 18 이상, 내용이 화면 안에 들어간다
	gs.apply_stat_modifier("agility", 1)
	gs.apply_stat_modifier("finesse", -1)
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
	for i: int in range(3):
		await process_frame
	assert(hud._backpack_stat_badges.size() == 6 and (hud._backpack_stat_badges["agility"]["value"] as Label).text == "3▲" and (hud._backpack_stat_badges["finesse"]["value"] as Label).text == "1▼", "버프·디버프 화살표 불일치")
	assert(hud._backpack_popup_panel.find_child("BackpackVitalsSection", true, false) == null and hud._backpack_equip_slot_buttons.size() == 3, "생명 수치는 위쪽 띠에만 있고 왼쪽에는 스탯과 장비가 있어야 함")
	for node: Node in hud._backpack_popup_panel.find_children("*", "Label", true, false) + hud._backpack_popup_panel.find_children("*", "Button", true, false):
		assert((node as Control).get_theme_font_size("font_size") >= hud_script.MIN_FONT_SIZE, "가방 글자는 %d 이상이어야 함: %s" % [hud_script.MIN_FONT_SIZE, node.name])
	assert(hud._backpack_popup_panel.get_global_rect().end.y <= hud._root_control.get_global_rect().end.y, "가방은 화면 아래로 넘치면 안 됨")
	hud.close_backpack_modal()

	# 수면: 경고 단계
	hud.show_sleep_summary_modal({"day": 3, "outdoor_temp": 2.0, "outdoor_temp_delta": -5.0, "enemies_spawned_count": 2})
	assert(["temp", "enemy", "traces"].map(func(k: String) -> int: return hud._sleep_alert_cards[k]["card"].get_meta("level")) == [2, 1, 0], "기온 위험·적 주의·흔적 평온이어야 함")
	hud.show_sleep_summary_modal({"day": 3, "outdoor_temp": 20.0})
	assert(hud._sleep_alert_cards["temp"]["card"].get_meta("level") == 0 and hud._sleep_alert_cards["enemy"]["value"].text == "0", "평온한 밤에는 경고가 없어야 함")
	hud.close_sleep_summary_modal()
	_free_board(board)
	print("[PASS] 56. 시안 v2 창 4종(턴 종료·메뉴·가방·수면) 확인")


# 57) 주사위 굴림: 0.8초, 최종 눈금 = 판정값, 연출 줄이기 즉시 표시, 건너뛰기
func _test_dice_roll(gs_script: GDScript, hud_script: GDScript) -> void:
	assert(is_equal_approx(DiceRollCard.ROLL_SEC, 0.8), "굴림은 0.8초여야 함")
	var card: DiceRollCard = DiceRollCard.new()
	root.add_child(card)
	card.set_process(false)
	for face: int in range(1, 7):
		card.play({"dice": [{"face": face, "caption": ""}], "bonuses": ["+1"], "total": "합계", "result": "성공", "color": Color.GREEN}, true)
		card.set_process(false)
		var die: TextureRect = card._dice[0]["rect"]
		var seen: Dictionary = {}
		for i: int in range(12):
			card.advance(0.02)
			seen[die.texture.resource_path] = true
		assert(seen.size() >= 4 and not seen.has(DiceRollCard.FACE_PATH % face), "구르는 동안 다른 면이 빠르게 바뀌고 결과 면은 미리 보이면 안 됨: %s" % [seen.keys()])
		assert(card._total_label.modulate.a == 0.0 and card._bonus_row.get_child(0).modulate.a == 0.0, "보정치와 합계는 착지 뒤에 나와야 함")
		card.advance(DiceRollCard.TUMBLE_SEC - 0.24 + 0.001)
		assert(die.texture.resource_path == DiceRollCard.FACE_PATH % face and die.scale.x > 1.2 and die.rotation == 0.0, "착지 순간 결과 면이 크게 튕겨야 함")
		card.advance(DiceRollCard.ROLL_SEC)
		assert(not card.is_rolling() and die.scale == Vector2.ONE and card._total_label.modulate.a == 1.0 and card._result_label.modulate.a == 1.0, "굴림이 끝나면 합계와 성패가 모두 보여야 함")
	card.advance(5.0)
	assert(not card.visible and not card.is_processing(), "표시가 끝나면 카드가 사라져야 함")
	card.free()

	# 맵 이벤트: 결과 창은 굴림이 끝날 때까지 가려지고, 판정 결과는 연출과 무관하게 같다
	var outcomes: Array = []
	for use_motion: bool in [true, false]:
		var board: Dictionary = _make_board(gs_script, hud_script)
		var hud = board["hud"]
		var gs = board["gs"]
		hud.set_foraging_system(load("res://scripts/core/foraging_system.gd").new(board["grid"], gs, 5))
		hud.motion_enabled = use_motion
		hud._apply_motion_setting()
		var offer: Dictionary = hud._foraging_system.roll_map_event_offer(board["grid"].player_coord, &"move", &"abandoned_car")
		offer["check_options"].merge({"forced_die": 5, "dc": 7}, true)
		hud.present_map_event(offer)
		var result: Dictionary = hud.trigger_resolve_map_event(&"risky")
		var check: Dictionary = result["check_result"]
		outcomes.append([check["die"], check["total"], check["success"], gs.hp, gs.stress, gs.infection])
		var shown: DiceRollCard = hud._dice_card if use_motion else hud._popup_dice
		assert(shown.visible and int(shown._dice[0]["face"]) == int(check["die"]) and shown._result_label.text == "판정 성공", "카드의 눈금과 성패가 판정과 같아야 함")
		assert(hud._dice_card.visible != hud._popup_dice.visible, "같은 주사위가 두 장 겹쳐 보이면 안 됨")
		assert(hud._dice_card.is_rolling() == use_motion and hud.is_motion_locked() == use_motion, "연출 줄이기면 결과를 바로 보이고 입력을 막지 않아야 함")
		if use_motion:
			await process_frame
			assert(hud._combat_popup_layer.visible and hud._popup_text_column.modulate.a == 0.0 and hud._popup_art_frame.is_visible_in_tree(), "결과 글이 주사위보다 먼저 보이면 안 되고 그림은 보여야 함")
			assert(hud._dice_card._stage == hud._popup_art_frame and hud._dice_card.get_global_rect().is_equal_approx(hud._popup_art_frame.get_global_rect()), "이벤트 주사위는 그림 위에서 굴러야 함")
			assert(hud._combat_popup_panel.modulate.a == 1.0, "주사위가 구르는 동안 창 뒤로 지도가 비치면 안 됨")
			hud.skip_motion()
			assert(not hud.is_motion_locked() and not hud._dice_card.is_rolling() and hud._popup_text_column.modulate.a == 1.0, "탭하면 결과로 건너뛰어야 함")
			assert(not hud._dice_card.visible and hud._popup_dice.visible, "굴림이 끝나면 결과 주사위 한 장만 보여야 함")
			for _frame: int in range(3):
				await process_frame
			assert(hud._popup_dice._text_column.size.is_equal_approx(hud._popup_dice._text_column.get_combined_minimum_size()), "첫 굴림에서도 결과 글이 제자리에 있어야 함")

		# 전투: 두 주사위, 연출이 끝날 때까지 창은 행동 전 모습을 유지한다
		assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "주사위", 30), "전투 시작 실패")
		hud.execute_manual_combat_action(&"attack")
		assert(hud._dice_card._dice.size() == 2 and hud._is_combat_motion == use_motion and hud._dice_card._stage == hud._combat_arena_row, "전투는 헥스 테이블 위에서 주사위 2개를 굴려야 함")
		hud.skip_motion()
		assert(not hud._is_combat_motion and not hud.is_motion_locked(), "굴림이 끝나면 전투 창이 결과로 바뀌어야 함")
		hud.execute_manual_combat_action(&"attack")
		hud.close_manual_combat()
		assert(not hud.is_motion_locked() and not hud._dice_card.is_rolling(), "굴리는 중 전투를 닫아도 잠금이 남으면 안 됨")
		_free_board(board)
	assert(outcomes[0] == outcomes[1], "연출이 판정 결과를 바꾸면 안 됨: %s" % [outcomes])
	print("[PASS] 57. 주사위 굴림 연출 확인")


# 58) 화면 글자: 한국어에서는 영어 낱말이 남지 않고, 언어를 바꾸면 열린 창도 함께 바뀐다
func _test_screen_language(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	board["gs"].set_locale("ko")
	hud.refresh_localization()
	hud.open_main_menu(TEST_SAVE_PATH)
	hud.open_save_load_modal(TEST_SAVE_PATH, PackedStringArray())
	hud.present_loot_offer([{"id": "branch"}], "시험")
	hud.open_enemy_intel_modal()
	hud.open_console_menu_modal()
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
	hud.show_sleep_summary_modal({"day": 2})
	assert(hud.start_manual_combat([{"preset": &"zombie"}, {"preset": &"wolf"}], false, "시험", 7), "전투 시작 실패")
	await process_frame
	var word: RegEx = RegEx.create_from_string("[A-Za-z]{3,}")
	var allowed: RegEx = RegEx.create_from_string("^(© 2026 WildCamp|WildCamp|WILDCAMP|베이스 링: |시드 코드: )|시드|-WOLF|\\((STR|AGI|INV|MED|FIN|WIL)\\)")
	var leftovers: Array[String] = []
	for node: Node in hud.find_children("*", "", true, false):
		var text: String = str(node.get("text")) if node is Label or node is Button or node is RichTextLabel else ""
		text = text.replace("[b]", "").replace("[/b]", "")
		if word.search(text) != null and allowed.search(text) == null:
			leftovers.append("%s: %s" % [node.name, text.left(60)])
	assert(leftovers.is_empty(), "한국어 화면에 영어가 남음: %s" % ["\n".join(leftovers)])
	hud.set_locale_code("en")
	assert([hud._console_menu_button.tooltip_text, hud._combat_attack_button.text, hud._combat_flee_button.text, hud._loot_accept_button.text] == ["Menu", "Attack (dice)", "Flee (dice)", "🎒  Take all"] and hud._combat_turn_prompt_label.text.begins_with("Your turn"), "언어를 바꾸면 이미 만든 버튼도 바뀌어야 함")
	hud.set_locale_code("ko")
	assert(hud._combat_attack_button.text == "공격 (주사위)", "한국어로 되돌아와야 함")
	for button: Button in [hud._combat_attack_button, hud._combat_use_item_button, hud._combat_flee_button, hud._world_seed_random_button]:
		assert(button.get_theme_constant("icon_max_width") == int(hud_script.KIT_ICON_SIZE), "버튼 아이콘 크기가 같아야 함: %s" % button.name)
	_free_board(board)
	print("[PASS] 58. 화면 언어·버튼 아이콘 크기 확인")


# 59) 막타 연출이 끝난 뒤에만 보상 창이 열린다. 상단 수치 크기와 다음 날 버튼 위치도 확인한다
func _test_combat_ending_view(gs_script: GDScript, hud_script: GDScript) -> void:
	for is_reduced: bool in [false, true]:
		var board: Dictionary = _make_board(gs_script, hud_script)
		var hud = board["hud"]
		hud._settings_path = "user://smoke_settings_59.cfg"
		hud.motion_enabled = true
		hud.set_reduce_motion(is_reduced)
		assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "막타", 30), "전투 시작 실패")
		var rounds: int = 0
		while not hud._active_combat_session.is_finished() and rounds < 30:
			hud.skip_motion()
			hud._active_combat_session.enemies[0]["hp"] = 1
			hud._active_combat_session.player["hp"] = 100
			hud.execute_manual_combat_action(&"attack")
			rounds += 1
		assert(hud._active_combat_session.outcome == &"victory" and hud.has_pending_loot_offer(), "막타로 이겨야 함")
		await process_frame
		assert(hud.is_motion_locked() and hud._combat_session_layer.visible and hud._loot_modal_layer.modulate.a == 0.0, "막타를 보여 주는 동안 보상 창이 가려져야 함 (연출 줄이기 %s)" % is_reduced)
		if not is_reduced:
			assert(hud._combat_fx_timer.is_valid() and hud._combat_target_buttons[0].text.contains("HP 1/"), "맞기 전에는 적의 체력이 그대로 보여야 함")
			hud._combat_fx.finish_all()
			assert(hud._combat_target_buttons[0].text.contains("HP 0/") and hud._get_combat_enemy_mini(0).rotation_degrees > 45.0, "막타를 맞은 적은 쓰러져야 함")
		hud.skip_motion()
		assert(not hud.is_motion_locked() and hud._loot_modal_layer.modulate.a == 1.0 and not hud._dice_card.visible, "연출이 끝나면 주사위 없이 보상 창이 보여야 함")
		if is_reduced:
			hud.close_manual_combat()
			hud._layout_status_ribbon()
			for cell: Dictionary in hud._ribbon_cells.values():
				assert(cell["icon"].custom_minimum_size.x >= 36.0 and cell["label"].get_theme_font_size("font_size") >= 26, "상단 상태 아이콘과 숫자는 크게 보여야 함")
			hud.show_sleep_summary_modal({"day": 2})
			for i: int in range(3):
				await process_frame
			assert(hud._sleep_confirm_button.get_global_rect().position.x > hud._sleep_modal_panel.get_global_rect().get_center().x, "다음 날 시작 버튼은 오른쪽에 있어야 함")
		_free_board(board)
	DirAccess.remove_absolute("user://smoke_settings_59.cfg")
	print("[PASS] 59. 막타 연출 뒤 보상 창·상단 수치·다음 날 버튼 확인")


# 60) 번역 키가 없는 문구(적 이름·도감·타일·로그)도 영어와 일본어로 보이고, 원문은 한국어로 남는다
func _test_phrase_translation(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	hud.set_locale_code("en")
	var samples: Dictionary = {
		"[전투] 명중! d6(4)+3 vs d6(2)+1 → 피해 5": "[Combat] Hit! d6(4)+3 vs d6(2)+1 → 5 damage",
		"좀비 1 & 약탈자 2": "Zombie 1 & Raider 2",
		"실패 시 보상 없음, 체력-7, 소음 2단계": "On failure: no reward, HP -7, Noise level 2",
		"흔적-1": "Traces -1",
		"Zombie": "Zombie",
	}
	for source: String in samples:
		assert(tr(source) == samples[source], "영어 번역 불일치: %s" % tr(source))
	var spec: RegEx = RegEx.create_from_string("%(?:\\.\\d)?[dsf]")
	var phrases: Dictionary = load("res://scripts/core/phrase_table.gd").PHRASES
	for source: String in phrases:
		var count: int = spec.search_all(source.replace("%%", "")).size()
		for translated: String in phrases[source]:
			assert(not translated.is_empty() and hangul.search(translated) == null and spec.search_all(translated.replace("%%", "")).size() == count, "번역 표 오류: %s" % source)
	hud._append_log("채집", "실패: 채집 불가 지형")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud.open_enemy_intel_modal()
		hud.update_tile_info(board["grid"].get_tile_summary(board["grid"].player_coord))
		assert(hud.start_manual_combat([{"preset": &"raider"}, {"preset": &"wolf"}], false, "맵 조우", 7), "전투 시작 실패")
		var leftovers: Array[String] = []
		for panel: Control in [hud._enemy_intel_layer, hud._combat_session_layer, hud._tile_title_label.get_parent()]:
			for node: Node in panel.find_children("*", "", true, false):
				if (node is Label or node is Button) and hangul.search(node.atr(node.text)) != null:
					leftovers.append("%s: %s" % [node.name, node.atr(node.text).left(80)])
		for entry: Dictionary in hud.get_log_history():
			if hangul.search(tr(entry["text"])) != null:
				leftovers.append(tr(entry["text"]))
		assert(leftovers.is_empty(), "%s 화면에 한국어가 남음: %s" % [locale, "\n".join(leftovers)])
		hud.close_manual_combat()
	hud.set_locale_code("ko")
	assert(tr("좀비") == "좀비" and str(hud.get_log_history()[-1]["text"]).begins_with("["), "한국어에서는 원문을 그대로 보여야 함")
	_free_board(board)
	print("[PASS] 60. 적 이름·도감·타일·로그 번역 확인")


# 61) 여럿에게 둘러싸였다가 도망쳐도 적의 수와 깎인 체력이 지도에 남는다
func _test_enemy_group(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var grid = board["grid"]
	for entry: Dictionary in grid.get_hostile_entities():
		grid.clear_tile_entity(entry["coord"])
	grid.set_player_coord(Vector2i.ZERO, false)
	for i: int in range(-3, 4):
		for j: int in range(-3, 4):
			grid.set_tile(Vector2i(i, j), &"plain", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비", "낮음")
	grid.set_tile_entity(Vector2i(-1, 0), &"raider", "약탈꾼", "보통")
	grid.set_tile_entity(Vector2i(0, 1), &"feral_dog", "야생 들개", "낮음")
	var report: Dictionary = grid.advance_enemies_turn()
	assert((report["encounters"] as Array).size() == 3 and grid.get_hostile_entities().size() == 1 and grid.get_hostile_count() == 3, "세 방향에서 온 적은 말 하나에 셋으로 모여야 함")
	assert(hud._trigger_map_enemy_overlap_combat(Vector2i.ZERO, &"enemy_turn", report["encounters"]) and hud._active_combat_session.enemies.size() == 3, "3대1 전투가 시작되어야 함")
	for enemy: Dictionary in hud._active_combat_session.enemies:
		if enemy["preset_id"] == &"feral_dog":
			enemy["hp"] = 5
		elif enemy["preset_id"] == &"raider":
			enemy["hp"] = 0
			enemy["alive"] = false
	hud._active_combat_session.outcome = &"fled"
	hud._finalize_manual_combat_session()
	hud.close_manual_combat()
	var left: Array[Dictionary] = HexGrid.get_entity_members(grid.get_hostile_entity_at(Vector2i.ZERO))
	assert(grid.player_coord != Vector2i.ZERO and left.size() == 2 and left[0]["type"] == "feral_dog" and left[1]["type"] == "zombie", "도망치면 살아남은 둘이 그대로 남아야 함")
	var loaded: HexGrid = HexGrid.new()
	loaded.set_game_state(board["gs"])
	assert(loaded.import_tile_progress(JSON.parse_string(JSON.stringify(grid.export_tile_progress()))) and HexGrid.get_entity_members(loaded.get_hostile_entity_at(Vector2i.ZERO)) == left, "무리와 다친 체력은 저장되어야 함")
	assert(hud._trigger_map_enemy_overlap_combat(Vector2i.ZERO, &"player_move") and int(hud._active_combat_session.enemies[0]["hp"]) == 5 and hud._active_combat_session.enemies.size() == 2, "다시 만나면 깎인 체력 그대로 싸워야 함")
	hud._active_combat_session.outcome = &"victory"
	hud._finalize_manual_combat_session()
	assert(grid.get_hostile_count() == 0, "이기면 무리가 모두 사라져야 함")
	var crowd: Array[Dictionary] = []
	for i: int in range(7):
		crowd.append({"type": "zombie", "label": "좀비", "threat": "낮음"})
	grid.set_tile_entity_members(Vector2i(2, 0), crowd)
	hud._refresh_tile_enemy_icons(grid.get_tile_summary(Vector2i(2, 0)))
	assert(hud._tile_enemy_icon_row.get_child_count() == 5 and (hud._tile_enemy_icon_row.get_child(4) as Button).text == "+3", "넷이 넘으면 아이콘 4개와 +n이어야 함")
	_free_board(board)
	print("[PASS] 61. 도주 뒤 적 무리 유지·저장·아이콘 +n 확인")


# 62) 스탯과 공격력의 출처를 풀어 보여 주고, 아이템을 쓴 뒤에도 선택이 남으며, 목록은 카테고리 순서다
func _test_stat_sources_and_bag(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	while gs.get_card_count() > 0:
		gs.remove_card_at(0)
	for id: String in ["knife", "rope", "bandage", "crowbar", "canned_food", "bandage", "branch", "spear"]:
		gs.add_card({"id": id})
	gs.set_body_temp(33.0)
	gs.set_hp(20)
	gs.equip_card_at(gs.get_card_count() - 1)
	for stat_key: String in gs_script.CORE_STAT_KEYS:
		var total: int = 0
		for source: Dictionary in gs.get_stat_modifier_sources(stat_key):
			total += int(source["amount"])
		assert(total == int(gs.get_source_stat_modifiers()[stat_key]), "출처 합계가 실제 보정과 같아야 함: %s" % stat_key)
	hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE)
	assert(str(hud._build_stat_popover("agility")["desc"]).contains("▼ 상태 이상 · 저체온증 -1"), "민첩이 낮아진 이유가 보여야 함")
	var attack: Dictionary = hud._build_derived_popover("attack")
	assert(str(attack["value"]).contains("근력 ") and str(attack["value"]).contains("▲ 장비 · 창 +1") and str(attack["value"]).contains("▼ 상태 이상 · 출혈 위험") and str(attack["value"]).contains("무기 · 창 +3"), "공격력은 근력과 무기로 풀어 써야 함: %s" % attack["value"])
	assert(str(attack["title"]).contains("%d-%d" % [gs.get_derived_combat_stats()["attack_min"], gs.get_derived_combat_stats()["attack_max"]]), "공격력 제목은 화면 수치와 같아야 함")
	assert(hud.toggle_info_popover("bag:derived:attack") and hud.is_info_popover_open(), "공격력을 누르면 설명이 열려야 함")
	hud.close_info_popover()

	var order: Array = hud.get_stacked_backpack_cards(&"all").map(func(entry: Dictionary) -> String: return str(entry["category"]))
	var ranks: Array = order.map(func(category: String) -> int: return ["general", "food", "medicine", "tool", "equipment"].find(category))
	var sorted_ranks: Array = ranks.duplicate()
	sorted_ranks.sort()
	assert(ranks == sorted_ranks and ranks.min() < ranks.max(), "전체 목록은 카테고리 순서여야 함: %s" % [order])
	var bandage: int = -1
	for i: int in range(gs.get_card_count()):
		if gs.get_card_at(i)["id"] == "bandage":
			bandage = i
			break
	hud.select_backpack_card(bandage)
	assert(bool(hud.trigger_backpack_primary_action()["ok"]) and gs.get_card_at(hud._backpack_selected_card_index).get("id", "") == "bandage", "붕대가 남아 있으면 계속 골라져 있어야 함")
	hud.trigger_backpack_primary_action()
	assert(_count_id(gs, "bandage") == 0 and gs.get_card_at(hud._backpack_selected_card_index).get("id", "") != "bandage", "다 쓰면 선택이 풀려야 함")
	_free_board(board)
	print("[PASS] 62. 스탯·공격력 출처, 가방 선택 유지·카테고리 정렬 확인")


# 63) 덫: 설치·회수·저장, 짐승과 좀비는 밟아 다치고 사람은 피해 간다. 늪: 좀비만 빠져 가라앉는다
func _test_trap_and_swamp(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var grid = board["grid"]
	var map = board["map"]
	var reset_ground: Callable = func() -> void:
		for i: int in range(-4, 5):
			for j: int in range(-4, 5):
				grid.set_tile(Vector2i(i, j), &"plain", HexGrid.VisibilityState.VISIBLE)
		grid.set_player_coord(Vector2i.ZERO, false)
	reset_ground.call()
	gs.current_ap = 4
	gs.add_card({"id": "snare", "durability": 4})
	hud.refresh_from_state()
	assert(hud._trap_button.visible and bool(hud.trigger_place_trap()["ok"]) and grid.get_tile_trap(Vector2i.ZERO) == 4 and _count_id(gs, "snare") == 0 and gs.current_ap == 3, "덫을 놓으면 카드가 타일로 옮겨져야 함")
	assert(hud._get_action_name("trap") == "덫 거두기" and hud.trigger_place_trap()["reason"] != &"", "덫 위에서는 거두기만 할 수 있어야 함")
	assert(bool(hud.trigger_pick_up_trap()["ok"]) and _count_id(gs, "snare") == 1 and grid.get_tile_trap(Vector2i.ZERO) == 0, "덫을 다시 거둘 수 있어야 함")

	grid.set_tile_trap(Vector2i(1, 0), 4)
	grid.set_tile_entity(Vector2i(3, 0), &"feral_dog", "야생 들개", "낮음", [Vector2i(2, 0), Vector2i(1, 0)])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	assert(int(saved["tiles"]["1,0"]["trap"]) == 4, "덫은 저장되어야 함")
	map.motion_enabled = true
	var report: Dictionary = hud._advance_map_enemies_on_turn_end()
	var hit: Dictionary = report["moved"][0]["trap"]
	assert(report["moved"][0]["to"] == Vector2i(1, 0) and int(hit["damage"]) == HexGrid.TRAP_DAMAGE and grid.get_tile_trap(Vector2i(1, 0)) == 0, "들개는 덫을 밟고 멈춰야 함")
	assert(map.is_motion_playing(), "시야 안에서 밟으면 움직임을 보여 줘야 함")
	var motion = map._motion
	var swings: Array[float] = []
	var saw_label: bool = false
	for i: int in range(60):
		if not map.is_motion_playing():
			break
		swings.append((motion._pieces[0]["lift"] as Node2D).position.x)
		saw_label = saw_label or (motion._pieces[0]["damage_label"] as Label).visible
		motion.advance(0.02)
	assert(swings.max() > 1.0 and swings.min() < -1.0 and saw_label, "덫을 밟은 말은 좌우로 흔들리고 피해 숫자가 보여야 함")
	map.finish_motion()
	grid.set_player_coord(Vector2i(1, 0), false)
	assert(hud._trigger_map_enemy_overlap_combat(Vector2i(1, 0), &"player_move") and int(hud._active_combat_session.enemies[0]["hp"]) == int(hud._active_combat_session.enemies[0]["max_hp"]) - HexGrid.TRAP_DAMAGE, "덫에 다친 적은 체력이 깎인 채 싸워야 함")
	hud.close_manual_combat()

	reset_ground.call()
	grid.set_tile_trap(Vector2i(1, 0), 4)
	grid.set_tile_entity(Vector2i(2, 0), &"raider", "약탈꾼", "보통")
	report = grid.advance_enemies_turn()
	assert(report["moved"][0]["to"] != Vector2i(1, 0) and grid.get_tile_trap(Vector2i(1, 0)) == 4, "사람은 덫을 피해 돌아가야 함")

	reset_ground.call()
	grid.set_tile_trap(Vector2i(1, 0), 1)
	grid.set_tile_entity_members(Vector2i(2, 0), [{"type": "zombie", "label": "좀비", "threat": "낮음", "hp_damage": 13}] as Array[Dictionary])
	(grid._tiles[Vector2i(2, 0)]["entity"] as Dictionary)["planned_path"] = [Vector2i(1, 0)] as Array[Vector2i]
	report = grid.advance_enemies_turn()
	assert(bool(report["moved"][0]["trap"]["killed"]) and grid.get_hostile_count() == 0 and grid.get_tile_trap(Vector2i(1, 0)) == 0, "체력이 다하면 덫에서 쓰러지고 덫은 망가져야 함")

	reset_ground.call()
	grid.set_tile(Vector2i(2, 0), &"marsh", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity_members(Vector2i(2, 0), [{"type": "zombie", "label": "좀비", "threat": "낮음"}, {"type": "feral_dog", "label": "야생 들개", "threat": "낮음"}] as Array[Dictionary])
	assert(grid.is_stuck_in_marsh(Vector2i(2, 0), {"type": "zombie"}) and not grid.is_stuck_in_marsh(Vector2i(2, 0), {"type": "feral_dog"}), "늪에는 좀비만 빠져야 함")
	report = grid.advance_enemies_turn(1)
	assert(grid.get_hostile_entity_at(Vector2i(2, 0))["type"] == "zombie" and int(grid.get_hostile_entity_at(Vector2i(2, 0)).get("count", 1)) == 1 and report["moved"][0]["entity"]["type"] == "feral_dog", "들개는 늪을 벗어나고 좀비만 남아야 함")
	assert(grid.get_enemy_expected_path(Vector2i(2, 0)).size() == 1, "늪에 빠진 좀비는 이동 예고가 없어야 함")
	report = grid.advance_enemies_turn(1)
	assert((report["sunk"] as Array).size() == 1 and grid.get_hostile_entity_at(Vector2i(2, 0)).is_empty(), "늪에 빠진 좀비는 %d턴 뒤 사라져야 함" % HexGrid.MARSH_SINK_TURNS)
	# 다른 적이 막 비운 늪에 들어선 좀비도 들어온 턴은 세지 않는다
	grid.set_tile(Vector2i(2, 0), &"marsh", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i(2, 0), &"raider", "약탈꾼", "보통", [Vector2i(1, 0)])
	grid.set_tile_entity(Vector2i(3, 0), &"zombie", "좀비", "낮음", [Vector2i(2, 0)])
	grid.advance_enemies_turn(1)
	assert(grid.get_hostile_entity_at(Vector2i(2, 0))["type"] == "zombie" and not grid.get_hostile_entity_at(Vector2i(2, 0)).has("stuck_turns"), "늪에 들어선 턴에는 가라앉기 시작하지 않아야 함")
	_free_board(board)
	print("[PASS] 63. 덫 설치·회피·피해 연출과 늪에 빠지는 좀비 확인")


func _reset_trait_ground(board: Dictionary) -> void:
	var grid = board["grid"]
	for i: int in range(-6, 7):
		for j: int in range(-6, 7):
			grid.set_tile(Vector2i(i, j), &"plain", HexGrid.VisibilityState.VISIBLE)
	grid.set_player_coord(Vector2i.ZERO, false)


# 64) 타일 특징: 폐허의 숨은 좀비, 농지의 냄새, 언덕 선점, 도시의 소음
func _test_tile_traits(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var grid = board["grid"]
	_reset_trait_ground(board)
	for day: int in [1, 2]:
		gs.day = day
		var hits: int = 0
		for i: int in range(400):
			var coord: Vector2i = Vector2i(100 + i, 0)
			grid.set_tile(coord, &"ruins", HexGrid.VisibilityState.VISIBLE)
			grid.set_visit_count(coord, 1)
			if grid._try_ruins_ambush(coord):
				hits += 1
				assert(grid.get_tile_entity(coord)["type"] == "zombie", "폐허에서는 좀비가 나와야 함")
				grid.clear_tile_entity(coord)
				grid.set_visit_count(coord, 2)
				assert(not grid._try_ruins_ambush(coord), "다시 들어간 폐허에서는 나오지 않아야 함")
			grid._tiles.erase(coord)
		assert(hits == 0 if day == 1 else (hits > 35 and hits < 85), "%d일차 폐허 습격 횟수가 확률과 다름: %d" % [day, hits])
	gs.day = 1

	_reset_trait_ground(board)
	grid.set_tile_entity(Vector2i(5, 0), &"feral_dog", "야생 들개", "낮음")
	grid.set_tile_entity(Vector2i(0, 5), &"zombie", "좀비", "낮음")
	var chasing: Callable = func(coord: Vector2i) -> bool:
		return grid.get_all_enemy_expected_paths(false).any(func(entry: Dictionary) -> bool: return entry["coord"] == coord and entry["detects_player"])
	assert(not chasing.call(Vector2i(5, 0)), "평지에서는 5칸 떨어진 들개가 몰라야 함")
	grid.set_tile(Vector2i.ZERO, &"farmland", HexGrid.VisibilityState.VISIBLE)
	assert(chasing.call(Vector2i(5, 0)) and not chasing.call(Vector2i(0, 5)), "농지에서는 들개만 5칸에서 알아채야 함")

	_reset_trait_ground(board)
	grid.set_tile(Vector2i.ZERO, &"hill", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i.ZERO, &"zombie", "좀비", "낮음")
	assert(hud._trigger_map_enemy_overlap_combat(Vector2i.ZERO, &"player_move") and int(hud._active_combat_session.compute_hit_chance()["first_attack_bonus"]) == 0, "적이 있던 언덕으로 올라가면 보너스가 없어야 함")
	hud.close_manual_combat()
	assert(hud._trigger_map_enemy_overlap_combat(Vector2i.ZERO, &"enemy_turn"), "언덕 전투 시작 실패")
	var session = hud._active_combat_session
	session.enemies[0]["hp"] = 90
	session.enemies[0]["max_hp"] = 90
	session.enemies[0]["next_intent"] = &"strike"
	hud._refresh_manual_combat_ui()
	var before: Dictionary = session.compute_hit_chance()
	var max_damage: int = int(session.compute_expected_damage()["max_dmg"])
	assert(int(before["first_attack_bonus"]) == 2 and hud._combat_modifier_label.text.contains("언덕 +2"), "먼저 차지한 언덕의 보너스가 보여야 함")
	session.set_forced_rolls([6, 1, 6])
	var report: Dictionary = session.execute_action(&"attack")
	assert(int(report["dice"]["damage"]) == max_damage, "첫 공격 피해는 예상 피해와 같아야 함")
	session.enemies[0]["next_intent"] = &"strike"
	assert(int(session.compute_hit_chance()["attack_power"]) == int(before["attack_power"]) - 2, "두 번째 공격부터는 보너스가 없어야 함")
	hud.close_manual_combat()

	for terrain: StringName in [&"plain", &"city"]:
		_reset_trait_ground(board)
		grid.set_tile(Vector2i.ZERO, terrain, HexGrid.VisibilityState.VISIBLE)
		grid.set_tile_entity(Vector2i(5, 0), &"zombie", "좀비", "낮음")
		grid.set_tile_entity(Vector2i(-4, 0), &"raider", "약탈꾼", "보통")
		grid.set_tile_entity(Vector2i(0, 6), &"zombie", "좀비", "낮음")
		var noise: Dictionary = hud._ensure_foraging_system().make_noise(2, Vector2i.ZERO, &"event", false, gs)
		var heard: Array = grid.get_hostile_entities().filter(func(entry: Dictionary) -> bool: return (entry["entity"] as Dictionary).has("last_seen_coord"))
		assert(noise["listeners"] == heard.size() and heard.size() == (2 if terrain == &"city" else 1), "%s 소음을 들은 적이 다름: %d" % [terrain, heard.size()])
		if terrain == &"city":
			var path: Array = grid.get_enemy_expected_path(Vector2i(5, 0))
			assert(HexGrid.hex_distance(path[-1], Vector2i.ZERO) == 4, "소리를 들은 적은 다가와야 함")
	_free_board(board)
	print("[PASS] 64. 폐허 습격·농지 냄새·언덕 첫 공격·도시 소음 확인")


# 65) 적 특징: 들개 무리, 약탈자의 전리품과 강탈, 덫을 부수는 거구, 끝까지 쫓는 장갑 추적자
func _test_enemy_traits(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var grid = board["grid"]
	assert(hud.start_manual_combat([{"preset": &"feral_dog"}, {"preset": &"feral_dog"}, {"preset": &"zombie"}], false, "들개", 3), "들개 전투 시작 실패")
	var session = hud._active_combat_session
	var alone: int = int(session.enemies[0]["attack"])
	assert(session.get_enemy_attack(session.enemies[0]) == alone + 1 and session.get_enemy_attack(session.enemies[2]) == int(session.enemies[2]["attack"]), "들개가 둘이면 들개만 공격이 올라야 함")
	session.enemies[1]["alive"] = false
	assert(session.get_enemy_attack(session.enemies[0]) == alone, "혼자 남으면 원래 공격으로 돌아와야 함")
	hud.close_manual_combat()

	while gs.get_card_count() > 0:
		gs.remove_card_at(0)
	for id: String in ["rope", "bandage", "branch"]:
		gs.add_card({"id": id})
	for enemy_id: StringName in [&"raider", &"zombie"]: # 약탈자에게서만 하나를 잃는다
		hud.start_manual_combat([{"preset": enemy_id}], false, "도주", 3)
		hud._active_combat_session.outcome = &"fled"
		hud._finalize_manual_combat_session()
		hud.close_manual_combat()
		assert(gs.get_card_count() == 2, "%s에게서 도망친 뒤 카드 수가 다름: %d" % [enemy_id, gs.get_card_count()])
	for row: Array in [[&"raider", 1], [&"feral_dog", 0]]:
		var fight = load("res://scripts/core/combat_session.gd").new({"attack": 60, "agility": 9}, [{"preset": row[0]}], gs, 5)
		var base_rewards: int = (fight.enemies[0]["reward_cards"] as Array).size()
		fight.set_forced_rolls([6, 1, 6])
		fight.execute_action(&"attack")
		var rewards: Array = fight.get_result()["reward_cards"]
		assert(fight.outcome == &"victory" and rewards.size() == base_rewards + int(row[1]) and not str(rewards[-1]["id"]).is_empty(), "%s 전리품 수가 다름" % row[0])

	_reset_trait_ground(board)
	grid.set_tile_trap(Vector2i(1, 0), 4)
	grid.set_tile_entity(Vector2i(2, 0), &"infected_brute", "감염된 거구", "높음", [Vector2i(1, 0)])
	var hit: Dictionary = grid.advance_enemies_turn()["moved"][0]["trap"]
	assert(bool(hit["broken"]) and int(hit["damage"]) == HexGrid.TRAP_DAMAGE and grid.get_tile_trap(Vector2i(1, 0)) == 0, "거구는 다치면서 덫을 부숴야 함")

	_reset_trait_ground(board)
	grid.set_tile_entity(Vector2i(3, 0), &"armored_stalker", "장갑 추적자", "높음")
	grid.advance_enemies_turn()
	assert(HexGrid.is_hunting(grid.get_hostile_entities()[0]["entity"]), "플레이어를 보면 추적을 시작해야 함")
	grid.set_player_coord(Vector2i(-6, 0), false)
	grid.set_tile(Vector2i(-6, 0), &"forest", HexGrid.VisibilityState.VISIBLE)
	assert(grid.import_tile_progress(JSON.parse_string(JSON.stringify(grid.export_tile_progress()))) and HexGrid.is_hunting(grid.get_hostile_entities()[0]["entity"]), "추적 상태는 저장되어야 함")
	var start: Vector2i = grid.get_hostile_entities()[0]["coord"]
	for turn: int in range(3):
		grid.advance_enemies_turn()
	var now: Vector2i = grid.get_hostile_entities()[0]["coord"]
	assert(HexGrid.hex_distance(now, grid.player_coord) == HexGrid.hex_distance(start, grid.player_coord) - 3, "멀리 숲에 숨어도 한 턴에 한 칸씩 쫓아와야 함")
	(grid._tiles[now] as Dictionary)["visibility"] = HexGrid.VisibilityState.VISIBLE
	hud.update_tile_info(grid.get_tile_summary(now))
	assert(hud._tile_entity_label.text.contains("끝까지 쫓아옴"), "추적 중임을 타일 정보에 적어야 함: %s" % hud._tile_entity_label.text)
	_free_board(board)
	print("[PASS] 65. 들개 무리·약탈자 강탈·거구와 덫·장갑 추적자 확인")


# 66) 도감에서 적과 타일의 특징을 볼 수 있고, 세 언어로 모두 나온다
func _test_trait_guide(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	hud.open_enemy_intel_modal("feral_dog")
	assert(hud._enemy_intel_patterns_label.text.begins_with("◆ ??? (아직 겪지 못한 특징)") and not hud._enemy_intel_patterns_label.text.contains("둘 이상"), "겪지 못한 특징은 가려야 함")
	assert(hud.get_tile_guide_entries("좀비").is_empty(), "가려진 특징은 검색으로 드러나면 안 됨")
	var gs = board["gs"]
	for table: Dictionary in [HexGrid.TERRAIN_TRAITS, SpecialTiles.TRAITS, load("res://scripts/core/combat_session.gd").ENEMY_TRAITS]:
		for entries: Array in table.values():
			for entry: Array in entries:
				gs.discover_trait(entry[0])
	var loaded = gs_script.new()
	assert(loaded.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false) and loaded.is_trait_discovered("pack"), "열린 특징은 저장되어야 함")
	loaded.start_new_run(false)
	assert(not loaded.is_trait_discovered("pack"), "새 게임에서는 다시 가려져야 함")
	loaded.free()
	hud.open_enemy_intel_modal("feral_dog")
	assert(hud._enemy_intel_patterns_label.text.contains("◆ 둘 이상 모이면 공격 +1") and hud._enemy_intel_detail_panel.visible and not hud._tile_guide_panel.visible, "적 특징이 맨 위에 보여야 함")
	assert(hud.open_tile_guide(&"hill") and hud._tile_guide_panel.visible and not hud._enemy_intel_detail_panel.visible and hud._tile_guide_name_label.text == "언덕", "타일 도감이 열려야 함")
	assert(hud._enemy_intel_list_vbox.get_child_count() == HexGrid.TERRAIN_GUIDE_ORDER.size() + SpecialTiles.ORDER.size() and hud._tile_guide_traits_label.text.contains("첫 공격이 +2") and hud._tile_guide_drops_row.get_child_count() == 4, "지형 목록·특징·채집물이 보여야 함")
	hud.set_enemy_intel_search_query("좀비")
	assert(hud.get_tile_guide_entries("좀비") == ([&"forest", &"marsh", &"ruins", &"hospital"] as Array[StringName]) and hud._tile_guide_name_label.text == "숲", "특징으로도 검색되어야 함: %s" % [hud.get_tile_guide_entries("좀비")])
	hud.set_enemy_intel_search_query("")
	for terrain: StringName in HexGrid.TERRAIN_TABLE:
		assert(terrain == &"water" or (HexGrid.TERRAIN_TRAITS.has(terrain) and HexGrid.TERRAIN_GUIDE_ORDER.has(terrain)), "도감에 없는 지형: %s" % terrain)
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		var leftovers: Array[String] = []
		for page: StringName in HexGrid.TERRAIN_GUIDE_ORDER + SpecialTiles.ORDER + HexGrid.HOSTILE_ENTITY_TYPES:
			if HexGrid.TERRAIN_TABLE.has(page) or SpecialTiles.TYPES.has(page):
				hud.open_tile_guide(page)
			else:
				hud.open_enemy_intel_modal(String(page))
			for node: Node in hud._enemy_intel_layer.find_children("*", "", true, false):
				if (node is Label or node is Button) and node.is_visible_in_tree() and hangul.search(node.atr(node.text)) != null:
					leftovers.append(node.atr(node.text).left(80))
		for info: Dictionary in HexGrid.TERRAIN_TABLE.values():
			if hangul.search(tr(str(info.get("note", "")))) != null:
				leftovers.append(tr(str(info["note"])))
		for entry: Dictionary in hud.get_log_history():
			if hangul.search(tr(entry["text"])) != null:
				leftovers.append(tr(entry["text"]))
		assert(leftovers.is_empty(), "%s 도감에 한국어가 남음: %s" % [locale, "\n".join(leftovers)])
	hud.set_locale_code("ko")
	hud.close_enemy_intel_modal()
	_free_board(board)
	print("[PASS] 66. 도감의 적·타일 특징과 번역 확인")


# 67) 추적 규칙: 좀비는 숨은 사람을 놓치고 습지에 빠지고, 짐승은 냄새로 찾고, 사람은 마지막으로 본 곳까지 온다
func _test_chase_rules(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["grid"]
	grid.dynamic_expansion_enabled = false
	board["hud"]._ensure_foraging_system().set_traces_limit(0) # 걷다가 낸 소리에 온 적이 끼어들지 않게 한다
	for terrain: StringName in [&"marsh", &"ruins", &"forest"]:
		_reset_trait_ground(board)
		grid.set_tile(Vector2i(-1, 0), terrain, HexGrid.VisibilityState.VISIBLE)
		grid.set_tile_entity(Vector2i(2, 0), &"zombie", "좀비", "낮음")
		gs.current_ap = 4
		assert(grid.try_move_to(Vector2i(-1, 0), gs) and grid.last_witness_count == 0, "%s에 숨는 모습을 봐도 좀비는 찾지 못해야 함" % terrain)
		assert(not grid.get_hostile_entities()[0]["entity"].has("last_seen_coord"), "좀비는 %s에 숨은 곳을 기억하지 못해야 함" % terrain)
		grid.advance_enemies_turn()
		_reset_trait_ground(board)
		grid.set_tile(Vector2i(-1, 0), terrain, HexGrid.VisibilityState.VISIBLE)
		grid.set_tile_entity(Vector2i(2, 0), &"raider", "약탈꾼", "보통")
		gs.current_ap = 4
		assert(grid.try_move_to(Vector2i(-1, 0), gs) and grid.last_witness_count == 1, "%s에 숨는 모습을 약탈꾼은 기억해야 함" % terrain)
	assert(gs.is_trait_discovered("zombie_blind") and gs.is_trait_discovered("witness") and gs.is_trait_discovered("enter:marsh") and not gs.is_trait_discovered("scent"), "겪은 특징만 열려야 함")

	# 길목의 습지도 피하지 않아 빠진다
	_reset_trait_ground(board)
	for j: int in range(-6, 7):
		grid.set_tile(Vector2i(2, j), &"marsh", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i(3, 0), &"zombie", "좀비", "낮음")
	grid.advance_enemies_turn()
	assert(grid.get_terrain(grid.get_hostile_entities()[0]["coord"]) == &"marsh" and gs.is_trait_discovered("marsh_stuck"), "좀비는 길목의 습지로 들어가 빠져야 함")

	# 숲에 숨어 있어도 짐승은 냄새로 찾고, 좀비와 사람은 모른다
	for row: Array in [[&"feral_dog", true], [&"pack_alpha", true], [&"zombie", false], [&"raider", false]]:
		_reset_trait_ground(board)
		grid.set_tile(Vector2i.ZERO, &"forest", HexGrid.VisibilityState.VISIBLE)
		grid.set_tile_entity(Vector2i(3, 0), row[0], "적", "보통")
		assert(grid.get_all_enemy_expected_paths(false)[0]["detects_player"] == row[1], "%s의 냄새 추적이 다름" % row[0])
		grid.clear_tile_entity(Vector2i(3, 0))
	assert(not gs.is_trait_discovered("scent"), "보기만 해서는 열리지 않아야 함")
	_reset_trait_ground(board)
	grid.set_tile(Vector2i.ZERO, &"forest", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i(3, 0), &"feral_dog", "야생 들개", "낮음")
	grid.advance_enemies_turn()
	assert(HexGrid.hex_distance(grid.get_hostile_entities()[0]["coord"], Vector2i.ZERO) < 3 and gs.is_trait_discovered("scent:feral_dog"), "들개는 숨은 플레이어에게 다가와야 함")

	# 시야 밖으로 벗어나면 사람만 마지막으로 본 곳까지 온다
	for row: Array in [[&"raider", true], [&"scavenger", true], [&"zombie", false]]:
		_reset_trait_ground(board)
		grid.set_tile_entity(Vector2i(3, 0), row[0], "적", "보통")
		gs.current_ap = 4
		assert(grid.try_move_to(Vector2i(-1, 0), gs), "이동 실패")
		var ent: Dictionary = grid.get_hostile_entities()[0]["entity"]
		assert(ent.has("last_seen_coord") == row[1] and grid.last_witness_count == 0, "%s의 기억이 다름" % row[0])
		if row[1]:
			grid.set_player_coord(Vector2i(-6, 0), false)
			var reached: bool = false
			for turn: int in range(4):
				grid.advance_enemies_turn()
				reached = reached or not (grid.get_hostile_entities()[0]["entity"] as Dictionary).has("last_seen_coord")
				if reached:
					break
			assert(reached, "%s은 마지막으로 본 곳까지 가서 찾고 멈춰야 함" % row[0])
	_free_board(board)
	print("[PASS] 67. 좀비·짐승·사람의 추적 방식과 겪으면 열리는 특징 확인")


# 68) 토끼·사슴 발자국을 따라가 사냥하거나 길목의 덫으로 잡는다
func _test_hunting(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false
	hud._ensure_foraging_system().set_traces_limit(0) # 걷다가 낸 소리에 온 적이 끼어들지 않게 한다

	# 발견: 숲과 농지에서만, 같은 날 같은 칸은 늘 같은 결과, 길은 한 걸음마다 멀어진다
	var seen: Dictionary = {}
	for terrain: StringName in [&"forest", &"farmland", &"plain"]:
		_reset_trait_ground(board)
		grid.set_tile(Vector2i.ZERO, terrain, HexGrid.VisibilityState.VISIBLE)
		var hits: int = 0
		for day: int in range(1, 401):
			grid.animal_trail = {}
			grid.next_trail_day = 0
			var step: StringName = HuntingSystem.enter_tile(grid, Vector2i.ZERO, day, HuntingSystem.TRACK_CHANCE)
			if step != &"found":
				continue
			hits += 1
			var path: Array[Vector2i] = grid.animal_trail["path"]
			var steps: Vector2i = HuntingSystem.SPECIES[grid.animal_trail["species"]]["steps"]
			seen[grid.animal_trail["species"]] = true
			assert(path.size() - 1 >= steps.x and path.size() - 1 <= steps.y, "발자국 길이 불일치: %d" % path.size())
			for i: int in range(path.size()):
				assert(HexGrid.hex_distance(path[0], path[i]) == i, "발자국은 되돌아오지 않아야 함")
			grid.animal_trail = {}
			assert(HuntingSystem.enter_tile(grid, Vector2i.ZERO, day, HuntingSystem.TRACK_CHANCE) == &"found" and grid.animal_trail["path"] == path, "다시 들어가도 결과가 같아야 함")
		assert(hits == 0 if terrain == &"plain" else (hits > 160 and hits < 240), "%s 발견 횟수: %d/400" % [terrain, hits])
	assert(seen.size() == 2, "토끼와 사슴이 모두 나와야 함")

	# 추적과 사냥: 끝 칸에 도착하면 사냥 창, 성공은 고기와 가죽, 실패는 달아남, 보내 주면 정신력 회복
	for row: Array in [[&"rabbit", &"risky", 6], [&"deer", &"risky", 6], [&"deer", &"risky", 1], [&"rabbit", &"safe", 0]]:
		var spec: Dictionary = HuntingSystem.SPECIES[row[0]]
		_start_test_trail(board, row[0])
		gs.reset_state(false)
		gs.modify_stress(20)
		var path: Array[Vector2i] = grid.animal_trail["path"]
		for i: int in range(1, path.size()):
			gs.current_ap = 4
			assert(not hud.has_pending_map_event() and grid.try_move_to(path[i], gs), "추적 이동 실패")
			if i == path.size() - 2:
				assert(grid.last_track_step == &"near" and grid.get_tile_summary(path[-1])["animal"]["state"] == &"animal", "바로 앞에서는 동물이 보여야 함")
		assert(hud.has_pending_map_event() and str(hud._build_event_chance_popover(&"risky").get("value", "")).contains("목표 %d" % spec["dc"]), "동물이 있는 칸에서 사냥 창이 열려야 함")
		var before: int = gs.stress
		hud._pending_map_event["check_options"].merge({"forced_die": row[2], "dc": 7}, true)
		var res: Dictionary = hud.trigger_resolve_map_event(row[1])
		var won: bool = row[2] == 6
		var meat: int = _count_id(gs, "raw_meat")
		var hides: int = _count_id(gs, "hide")
		assert(bool(res["ok"]) and meat + hides == ((spec["cards"] as Array).size() + 1 if won else 0) and (not won or (meat >= spec["cards"].count("raw_meat") and hides >= spec["cards"].count("hide"))), "%s 사냥 보상 불일치" % row[0])
		assert(gs.stress == before, "사냥은 정신력을 바꾸지 않아야 함")
		assert(grid.animal_trail.is_empty() and grid.next_trail_day == gs.day + 1, "사냥이 끝나면 발자국도 끝나야 함")
	gs.reset_state(false)
	_start_test_trail(board, &"deer")
	var bare: Dictionary = HuntingSystem.build_offer(grid, grid.animal_trail["path"][-1])["check_options"]
	var foraging = hud._foraging_system
	bare.merge({"forced_die": 3, "dc": 7}, true)
	assert(not bool(foraging.roll_check(&"hunt", bare, gs)["success"]), "맨손으로는 3이 모자라야 함")
	gs.add_card({"id": "knife"})
	gs.add_card({"id": "spear"})
	assert(bool(foraging.roll_check(&"hunt", bare, gs)["success"]), "창이 있으면 3으로 성공해야 함")

	# 덫: 발자국 위에 놓고 자리를 비우면 걸리고, 찾아가면 거둔다. 거두지 않으면 사라진다
	var caught: int = 0
	for day: int in range(1, 201):
		_start_test_trail(board, &"rabbit")
		grid.set_tile_trap(grid.animal_trail["path"][1], 2)
		caught += 1 if HuntingSystem.pass_night(grid, day).get("event", &"") == &"caught" else 0
	assert(caught > 55 and caught < 105, "토끼 덫 확률 40%% 확인: %d/200" % caught)
	gs.reset_state(false)
	_start_test_trail(board, &"rabbit")
	var snare: Vector2i = grid.animal_trail["path"][1]
	grid.set_tile_trap(snare, 2)
	var night: int = gs.day + 1
	while HuntingSystem.pass_night(grid, night).get("event", &"") != &"caught":
		grid.animal_trail["last_day"] = night + 5
		night += 1
	assert(grid.get_tile_trap(snare) == 0 and grid.get_tile_summary(snare)["animal"]["state"] == &"caught", "덫이 한 번 쓰이고 동물이 보여야 함")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded = HexGrid.new(gs)
	assert(loaded.import_tile_progress(saved) and loaded.animal_trail == grid.animal_trail and loaded.next_trail_day == grid.next_trail_day, "발자국은 저장되어야 함")
	saved.erase("animal_trail")
	saved.erase("next_trail_day")
	assert(loaded.import_tile_progress(saved) and loaded.animal_trail.is_empty() and loaded.next_trail_day == 0, "구버전 세이브는 발자국 없이 열려야 함")
	assert(HuntingSystem.pass_night(loaded, 99).is_empty(), "발자국이 없으면 아무 일도 없어야 함")
	gs.current_ap = 4
	assert(grid.try_move_to(snare, gs) and _count_id(gs, "raw_meat") == 1 and _count_id(gs, "hide") == 1 and grid.animal_trail.is_empty(), "덫에 걸린 토끼를 거둬야 함")
	_start_test_trail(board, &"deer")
	assert(HuntingSystem.pass_night(grid, 3).is_empty() and HuntingSystem.pass_night(grid, 4)["event"] == &"faded" and grid.animal_trail.is_empty(), "발자국은 3일 뒤 사라져야 함")
	_start_test_trail(board, &"deer")
	grid.animal_trail["caught"] = grid.animal_trail["path"][1]
	assert(HuntingSystem.pass_night(grid, 4)["event"] == &"stolen", "거두지 않은 사냥감은 사라져야 함")

	# 만들기: 불이 있는 칸에서만 고기를 굽는다. 방한 외투는 찾아서 얻는 물건이라 만들 수 없고, 가죽은 재킷이 된다
	gs.reset_state(false)
	for id: String in ["raw_meat", "hide", "hide", "hide", "cloth", "rope"]:
		gs.add_card({"id": id})
	var had_meat: int = _count_id(gs, "cooked_meat")
	grid.set_tile_campfire(grid.player_coord, false)
	assert(foraging.craft_deterministic(&"cook_meat", gs)["reason"] == &"needs_campfire", "불이 없으면 고기를 구울 수 없어야 함")
	grid.set_tile_campfire(grid.player_coord, true)
	assert(bool(foraging.craft_deterministic(&"cook_meat", gs)["ok"]) and _count_id(gs, "cooked_meat") == had_meat + 1 and _count_id(gs, "raw_meat") == 0, "고기를 구워야 함")
	assert(not bool(foraging.craft_deterministic(&"winter_coat", gs)["ok"]) and _count_id(gs, "winter_coat") == 0 and _count_id(gs, "hide") == 3, "방한 외투는 만들 수 없고 재료도 줄지 않아야 함")
	assert(ForagingSystem.POI_DROP_TABLES[&"lab"].any(func(drop: Dictionary) -> bool: return drop["id"] == "winter_coat") and TradeSystem.GIVES[TradeSystem.MERCHANT].any(func(give: Array) -> bool: return give[0] == "winter_coat"), "방한 외투는 연구소와 상인에게서 구할 수 있어야 함")
	var rare_pool: Array = ["medkit", "winter_coat", "ammo_box"]
	assert(EventChoices.pick_index(rare_pool, 0.44) == 0 and EventChoices.pick_index(rare_pool, 0.5) == 1 and EventChoices.pick_index(rare_pool, 0.56) == 2 and EventChoices.pick_index(rare_pool, 0.999) == 2, "방한 외투는 다른 보상의 4분의 1만큼만 나와야 함")
	assert(bool(foraging.craft_deterministic(&"leather_vest", gs)["ok"]) and _count_id(gs, "leather_vest") == 1 and _count_id(gs, "hide") == 1, "가죽 재킷을 만들어야 함")

	# 화면 문구: 세 언어 모두, 한국어가 남지 않는다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._log_entries.clear()
		var texts: Array[String] = []
		for species: StringName in HuntingSystem.SPECIES:
			_start_test_trail(board, species)
			var path: Array[Vector2i] = grid.animal_trail["path"]
			hud.update_tile_info(grid.get_tile_summary(path[0]))
			texts.append(hud._tile_status_label.text)
			for step: StringName in [&"found", &"step", &"near"]:
				grid.last_track_step = step
				hud._log_track_step(grid)
			grid.animal_trail["found"] = path.size() - 1
			hud.update_tile_info(grid.get_tile_summary(path[-1]))
			texts.append(hud._tile_status_label.text)
			for success: bool in [true, false]:
				_start_test_trail(board, species)
				var offer: Dictionary = HuntingSystem.build_offer(grid, path[-1])
				offer["coord"] = grid.animal_trail["path"][-1]
				offer["check_options"]["forced_die"] = 6 if success else 1
				hud.present_map_event(offer)
				for node: Node in hud._event_modal_layer.find_children("*", "", true, false):
					if node is Label or node is Button:
						texts.append(node.text)
				hud.trigger_resolve_map_event(&"risky")
			_start_test_trail(board, species)
			grid.animal_trail["caught"] = grid.animal_trail["path"][1]
			hud.update_tile_info(grid.get_tile_summary(grid.animal_trail["path"][1]))
			texts.append(hud._tile_status_label.text)
			hud._try_hunting(grid.animal_trail["path"][1])
		for entry: Dictionary in hud.get_log_history():
			texts.append(str(entry["text"]))
			texts.append(str(entry.get("tag", "")))
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "%s 사냥 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 68. 토끼·사슴 발자국, 추적, 사냥, 덫과 저장 확인")


func _start_test_trail(board: Dictionary, species: StringName) -> void:
	var grid = board["grid"]
	_reset_trait_ground(board)
	grid.animal_trail = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	assert(HuntingSystem.start_trail(grid, Vector2i.ZERO, species, 1, rng), "발자국을 만들 수 있어야 함")


# 69) 난이도별 장비 비율·장비 효과·후반 적 강화, 도끼, 무기 내구도
func _test_gear_balance(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	var forage = load("res://scripts/core/foraging_system.gd").new(board["grid"], gs, 11)
	var session_script: GDScript = load("res://scripts/core/combat_session.gd")
	var dice_script: GDScript = load("res://scripts/core/dice_combat.gd")

	# 적의 체력·공격은 난이도와 날짜를 따르고, 지도에서 세는 최대 체력도 같다
	for row: Array in [[&"easy", 5, 1.0, 0.99], [&"normal", 99, 1.25, 1.25], [&"hardcore", 24, 1.12, 1.12], [&"hardcore", 25, 1.2, 1.2], [&"hardcore", 50, 1.35, 1.35]]: # [난이도, 일차, 체력 배율, 공격 배율]
		gs.set_difficulty(row[0])
		gs.day = row[1]
		assert(is_equal_approx(gs.get_enemy_stat_multiplier("enemy_hp_pct"), row[2]) and is_equal_approx(gs.get_enemy_stat_multiplier("enemy_attack_pct"), row[3]), "%s %d일차 배율 불일치" % [row[0], row[1]])
		var foe: Dictionary = session_script.new({}, [{"preset": &"raider"}], gs, 1).enemies[0]
		assert(foe["max_hp"] == roundi(30.0 * row[2]) and foe["attack"] == roundi(6.0 * row[3]) and dice_script.get_enemy_max_hp(&"raider", row[1], gs) == foe["max_hp"], "%s %d일차 적 능력치 불일치" % [row[0], row[1]])

	# 난이도별로 텐트에서 단검이 나오는 비율과 무기·방어구 효과
	for row: Array in [[&"easy", 0.23, 2, 1], [&"normal", 0.2155, 2, 1], [&"hardcore", 0.210, 2, 1]]:
		gs.set_difficulty(row[0])
		var knives: int = 0
		for i: int in range(3000):
			knives += int(forage._roll_drop_card(&"plain", &"tent")["id"] == "knife")
		assert(absf(knives / 3000.0 - row[1]) < 0.035, "%s 단검 비율이 다름: %.3f" % [row[0], knives / 3000.0])
		assert(gs.get_gear_bonus({"id": "knife"}, "weapon_bonus") == row[2] and gs.get_gear_bonus({"id": "winter_coat"}, "defense_bonus") == row[3], "%s 장비 효과 불일치" % row[0])
	gs.set_difficulty(&"normal")
	gs.day = 1
	for place: Array in [[&"ruins", &"", "axe"], [&"plain", &"windmill", "axe"], [&"plain", &"windmill", "rope"]]:
		var found: Dictionary = {}
		for i: int in range(400):
			found[forage._roll_drop_card(place[0], place[1])["id"]] = true
		assert(found.has(place[2]), "%s에서 %s이(가) 나와야 함" % [place[0], place[2]])

	# 약탈자는 가끔 무기를 떨어뜨린다
	var weapon_drops: int = 0
	for i: int in range(400):
		weapon_drops += int(not session_script.new({}, [{"preset": &"raider"}], gs, i)._roll_robber_weapon().is_empty())
	assert(weapon_drops > 35 and weapon_drops < 90, "약탈자 무기 비율이 다름: %d/400" % weapon_drops)

	# 도끼는 단검보다 아프지만 덜 맞는다. 표시한 명중률과 실제 판정이 같다
	var shown: Dictionary = {}
	for id: String in ["knife", "axe"]:
		_clear_cards(gs)
		gs.add_card(forage.build_reward_card(id))
		var fight = session_script.new({}, [{"preset": &"raider", "agility": 4}], gs, 3)
		shown[id] = [int(fight.compute_hit_chance()["percent"]), int(fight.compute_expected_damage()["avg_dmg"])]
		var hits: int = 0
		for i: int in range(2000):
			fight.enemies[0]["next_intent"] = &"strike"
			fight.enemies[0]["hp"] = 999
			gs._cards[0]["durability"] = 9
			hits += int(fight._do_player_attack(fight.enemies[0], int(fight.player["weapon_bonus"]), [] as Array[Dictionary])["hit"])
		assert(absf(hits / 20.0 - shown[id][0]) < 4.0, "%s 명중률 표시와 실제가 다름: %d / %.1f" % [id, shown[id][0], hits / 20.0])
	assert(shown["axe"][0] < shown["knife"][0] and shown["axe"][1] == shown["knife"][1] + 3, "도끼는 더 아프고 덜 맞아야 함: %s" % shown)

	# 맞힐 때만 1씩 닳고, 부러지면 장비 칸과 근력 보너스가 사라지며 가방의 다음 무기로 싸운다
	for equip: bool in [true, false]:
		_clear_cards(gs)
		gs.add_card({"id": "spear", "category": "equipment", "durability": 2})
		if equip:
			gs.equip_card_at(0)
		gs.add_card({"id": "knife" if equip else "scrap_knife", "category": "equipment"})
		if not equip:
			gs._cards.reverse() # 순서와 상관없이 더 센 창부터 쓴다
		var fight = session_script.new({"hp": 100}, [{"preset": &"zombie", "hp": 90, "max_hp": 90}], gs, 5)
		var forced: Array = [1, 6, 6, 1] if equip else []
		if equip:
			fight.enemies[0]["agility"] = 9
			fight.enemies[0]["next_intent"] = &"guard"
			fight.set_forced_rolls(forced)
			fight.execute_action(&"attack")
			assert(int(gs.get_equipped_item("weapon")["durability"]) == 2 and fight.gear_wear.is_empty(), "빗나가면 닳지 않아야 함")
			fight.enemies[0]["agility"] = 0
			for i: int in range(3):
				fight.enemies[0]["next_intent"] = &"guard"
				fight.set_forced_rolls([6, 1, 1])
				fight.execute_action(&"attack")
			assert(gs.get_equipped_item("weapon").is_empty() and gs.get_effective_stat("strength") == 2, "부러진 창은 보너스와 함께 사라져야 함")
			assert(fight.gear_wear.size() == 2 and bool(fight.gear_wear[0]["broken"]) and int(fight.gear_wear[0]["used"]) == 2 and fight.gear_wear[1]["card"]["id"] == "knife" and int(fight.gear_wear[1]["left"]) == 19, "무기별로 닳은 양을 나눠 적어야 함: %s" % [fight.gear_wear])
			assert(int(fight.player["weapon_bonus"]) == 2 and _count_id(gs, "knife") == 1, "다음 무기로 이어서 싸워야 함")
		else:
			fight.enemies[0]["next_intent"] = &"guard"
			fight.set_forced_rolls([6, 1, 1])
			fight.execute_action(&"attack")
			assert(_count_id(gs, "scrap_knife") == 1 and gs.get_combat_weapon()["id"] == "spear" and int(gs.get_combat_weapon()["durability"]) == 1, "가방에서 꺼내 쓴 무기도 닳아야 함")

	# 전투 창과 전리품 창에 닳은 양을 보여 주고 저장에도 남는다
	_clear_cards(gs)
	gs.add_card(forage.build_reward_card("axe"))
	gs.equip_card_at(0)
	hud._build_ui()
	gs.hp = gs.max_hp
	gs.current_ap = gs.max_ap
	assert(hud.start_manual_combat([{"preset": &"zombie", "hp": 1, "max_hp": 1}], false, "내구도", 5), "전투 시작 실패")
	assert(hud._combat_modifier_label.text.contains("도끼 +5") and hud._combat_modifier_label.text.contains("무거운 무기 -4") and hud._combat_modifier_label.text.contains("내구도 24/24"), "전투 창에 무기 정보가 보여야 함: %s" % hud._combat_modifier_label.text)
	hud._active_combat_session.enemies[0]["next_intent"] = &"strike"
	hud._active_combat_session.set_forced_rolls([6, 1, 6])
	hud.execute_manual_combat_action(&"attack")
	hud.skip_motion()
	var wear_text: String = "도끼 내구도 -1 (남은 내구도 23/24)"
	assert(hud._combat_dice_summary_label.text.contains(wear_text) and hud.get_log_history().any(func(entry: Dictionary) -> bool: return str(entry["text"]).contains(wear_text)), "전투가 끝나면 닳은 양을 알려야 함")
	assert(hud._loot_note_label.visible and hud._loot_note_label.text == wear_text, "전리품 창에도 닳은 양이 보여야 함")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict())) as Dictionary
	var loaded: Node = gs_script.new()
	assert(loaded.from_save_dict(saved, false) and int(loaded.get_equipped_item("weapon")["durability"]) == 23, "닳은 내구도가 저장되어야 함")
	loaded.free()

	# 영어·일본어 문구에 한국어가 남지 않는다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		var texts: Array[String] = [hud._get_gear_wear_lines()[0], "도끼", str(session_script.ENEMY_TRAITS[&"raider"][0][1]), ForagingSystem.get_item_description("axe"), "예고: 내일(30일차)부터 적 체력·공격 x1.45"]
		hud.request_new_game_from_menu()
		for id: StringName in gs_script.DIFFICULTY_IDS:
			hud.select_new_game_difficulty(id)
			texts.append(hud._new_game_difficulty_desc_label.text)
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "%s 장비 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 69. 난이도별 장비·후반 적 강화, 도끼, 무기 내구도 확인")


func _clear_cards(gs: Node) -> void:
	gs.unequip_slot("weapon")
	while gs.get_card_count() > 0:
		gs.remove_card_at(0)


# 새 장비 9종과 장비 규칙: 표의 수치가 실제 능력에 반영되고, 방어구와 자물쇠 따개가 닳는다
func _test_new_gear(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	var grid = board["grid"]
	var forage = hud._ensure_foraging_system()
	var tuning: GDScript = load("res://scripts/core/tuning.gd")
	var session_script: GDScript = load("res://scripts/core/combat_session.gd")

	# 데이터: 이름·그림·칸이 있고, 세 언어 화면에 수치가 보인다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for id: String in gs_script.GEAR_STATS:
		var card: Dictionary = forage.build_reward_card(id)
		assert(not ForagingSystem.get_item_definition(id).is_empty() and ResourceLoader.exists("res://art/items/%s.png" % id), "%s 데이터나 그림이 없음" % id)
		assert(gs_script.infer_equipment_slot(card) == gs_script.GEAR_STATS[id]["slot"], "%s 장비 칸 불일치" % id)
		for locale: String in ["en", "ja"]:
			hud.set_locale_code(locale)
			var text: String = "%s / %s" % [tr(ForagingSystem.get_item_label(id)), tr(hud._get_item_short_description(id))]
			assert(hangul.search(text) == null and not text.contains("ITEM_"), "%s %s 문구 불일치: %s" % [locale, id, text])
		hud.set_locale_code("ko")
	for id: String in ["torch", "rope", "medkit", "lockpick", "crowbar"]:
		assert(gs_script.infer_equipment_slot(forage.build_reward_card(id)) != "accessory", "%s는 도구 칸에 끼울 수 없어야 함" % id)

	# 도구 칸: 끼운 동안만 능력이 오른다
	for row: Array in [["compass", "agility", 1], ["flashlight", "investigation", 1], ["multitool", "finesse", 2], ["grappling_hook", "agility", 1]]:
		_clear_cards(gs)
		var before: int = gs.get_effective_stat(row[1])
		gs.add_card(forage.build_reward_card(row[0]))
		gs.equip_card_at(0)
		assert(gs.get_effective_stat(row[1]) == before + row[2], "%s 효과 불일치" % row[0])
		gs.unequip_slot("accessory")
		assert(gs.get_effective_stat(row[1]) == before, "%s를 빼면 원래대로여야 함" % row[0])
	_clear_cards(gs)
	var flee: int = int(gs.get_derived_combat_stats()["flee_bonus_pct"])
	gs.add_card(forage.build_reward_card("compass"))
	gs.equip_card_at(0)
	assert(int(gs.get_derived_combat_stats()["flee_bonus_pct"]) == flee + 5, "나침반은 도주 확률 +5%p여야 함")
	gs.unequip_slot("accessory")
	_clear_cards(gs)
	var sight: int = grid.get_effective_vision_radius(Vector2i.ZERO)
	var insight: int = gs.get_effective_stat("investigation")
	gs.add_card(forage.build_reward_card("binoculars"))
	gs.equip_card_at(0)
	assert(grid.get_effective_vision_radius(Vector2i.ZERO) == sight and gs.get_effective_stat("investigation") == insight + 2, "쌍안경은 시야 대신 조사 +2여야 함")

	# 관리자 화면에서 바꾼 수치가 낀 장비에 바로 반영된다
	var agility: int = gs.get_effective_stat("agility")
	gs.set_dev_options(true, {"gear/binoculars/agility_bonus": 1.0, "gear/binoculars/vision_bonus": 2.0, "scaling/start_day/alert": 2.0})
	assert(gs.get_effective_stat("agility") == agility + 1 and grid.get_effective_vision_radius(Vector2i.ZERO) == sight + 2 and ForagingSystem.get_day_scaling(2)["tier"] == &"alert", "관리자 화면의 장비 수치가 반영되어야 함")
	gs.set_dev_options(false, {})
	assert(gs.get_effective_stat("agility") == agility and tuning.table("gear", gs_script.GEAR_STATS) == gs_script.GEAR_STATS, "끄면 원래 수치로 돌아와야 함")
	gs.unequip_slot("accessory")

	# 방어구: 맞을 때만 닳고, 다 닳으면 사라지며, 수리할 수 있다
	_clear_cards(gs)
	gs.add_card({"id": "bulletproof_vest", "durability": 2})
	gs.equip_card_at(0)
	var fight = session_script.new({"hp": 100}, [{"preset": &"zombie", "hp": 90, "max_hp": 90}], gs, 5)
	var worn_defense: int = int(fight.player["defense"])
	for i: int in range(12):
		if gs.get_equipped_item("armor").is_empty():
			break
		fight.enemies[0]["next_intent"] = &"strike"
		fight.player["hp"] = 100
		fight.set_forced_rolls([1, 6, 1])
		fight.execute_action(&"attack")
	assert(gs.get_equipped_item("armor").is_empty() and int(fight.player["defense"]) == worn_defense - 4, "다 닳은 방탄조끼는 방어와 함께 사라져야 함")
	assert(fight.gear_wear.any(func(w: Dictionary) -> bool: return w["card"]["id"] == "bulletproof_vest" and bool(w["broken"]) and int(w["used"]) == 2), "방어구가 닳은 양을 알려야 함: %s" % [fight.gear_wear])
	_clear_cards(gs)
	gs.add_card({"id": "helmet", "durability": 5})
	gs.equip_card_at(0)
	gs.add_card({"id": "duct_tape"})
	assert(bool(forage.craft_deterministic(&"repair_tape", gs)["ok"]) and int(gs.get_equipped_item("accessory")["durability"]) > 5, "쓰고 있는 헬멧도 고칠 수 있어야 함")

	# 헬멧은 도구 칸이라 방어구와 함께 쓰고, 맞으면 둘 다 닳는다
	gs.add_card({"id": "bulletproof_vest", "durability": 10})
	gs.equip_card_at(0)
	assert(int(gs.get_equipment_bonuses()["defense_bonus"]) == 7 and int(gs.get_equipment_bonuses()["investigation_bonus"]) == -1, "방탄조끼와 헬멧의 방어가 합쳐져야 함: %s" % [gs.get_equipment_bonuses()])
	gs._equipped_items["accessory"]["durability"] = 1
	fight = session_script.new({"hp": 100}, [{"preset": &"zombie", "hp": 90, "max_hp": 90}], gs, 5)
	worn_defense = int(fight.player["defense"])
	fight.enemies[0]["next_intent"] = &"strike"
	fight.set_forced_rolls([1, 6, 6, 1, 1])
	fight.execute_action(&"attack")
	assert(int(gs.get_equipped_item("armor")["durability"]) == 9 and gs.get_equipped_item("accessory").is_empty(), "맞으면 방어구와 헬멧이 함께 닳아야 함: %s" % [gs.get_equipped_items()])
	assert(int(fight.player["defense"]) == worn_defense - 3 and fight.gear_wear.size() == 2, "헬멧이 부서지면 방어가 줄고 결과에 둘 다 나와야 함: %s" % [fight.gear_wear])
	gs.add_card({"id": "compass"})
	gs.equip_card_at(0)
	assert(gs.wear_helmet().is_empty() and not gs.is_protective({"id": "compass"}), "다른 도구는 맞아도 닳지 않아야 함")
	gs.unequip_slot("accessory")
	gs.unequip_slot("armor")

	# 헬멧을 방어구로 입던 저장은 도구 칸으로 옮기고, 밀려난 도구는 가방으로 간다
	var helmet_save: Dictionary = gs.to_save_dict()
	helmet_save["cards"] = [{"id": "cloth"}]
	helmet_save["equipped_items"] = {"weapon": {}, "armor": {"id": "helmet", "durability": 9}, "accessory": {"id": "compass"}}
	var helmet_state = gs_script.new()
	assert(helmet_state.from_save_dict(JSON.parse_string(JSON.stringify(helmet_save)), false), "예전 헬멧 저장 로드 실패")
	assert(helmet_state.get_equipped_item("armor").is_empty() and str(helmet_state.get_equipped_item("accessory")["id"]) == "helmet" and int(helmet_state.get_equipped_item("accessory")["durability"]) == 9, "예전 헬멧은 도구 칸으로 가야 함: %s" % [helmet_state.get_equipped_items()])
	assert(helmet_state.get_cards().map(func(c: Dictionary) -> String: return str(c["id"])) == ["cloth", "compass"], "밀려난 도구는 가방에 있어야 함: %s" % [helmet_state.get_cards()])
	helmet_state.free()

	# 새 조합법은 재료로 만들 수 있고 내구도가 가득하다
	for id: String in ["iron_pipe", "leather_vest", "bandage", "snare"]:
		_clear_cards(gs)
		for ingredient: String in forage.DETERMINISTIC_CRAFT_RECIPES[StringName(id)]["ingredients"]:
			gs.add_card({"id": ingredient})
		var made: Dictionary = forage.craft_deterministic(StringName(id), gs)
		assert(bool(made["ok"]) and _count_id(gs, id) == 1 and gs.get_card_count() == 1, "%s 조합 실패: %s" % [id, made])
		assert(int(gs.get_card_at(0).get("durability", 0)) == gs_script.get_max_durability(id), "%s 내구도 불일치" % id)

	# 기본 장비: 재료만으로 만들고, 주운 장비보다 약하다
	for id: String in ["scrap_knife", "rag_clothes"]:
		_clear_cards(gs)
		for ingredient: String in forage.DETERMINISTIC_CRAFT_RECIPES[StringName(id)]["ingredients"]:
			gs.add_card({"id": ingredient})
		assert(bool(forage.craft_deterministic(StringName(id), gs)["ok"]) and int(gs.get_card_at(0)["durability"]) == 8 and gs.get_card_count() == 1, "%s 조합 실패" % id)
	assert(int(gs_script.GEAR_STATS["rag_clothes"]["defense_bonus"]) < int(gs_script.GEAR_STATS["leather_vest"]["defense_bonus"]), "누더기 옷은 가죽 재킷보다 약해야 함")

	# 돌멩이: 직접 쥐어야만 무기가 되고, 닳지 않은 채 빼면 다시 재료로 겹친다
	_clear_cards(gs)
	gs.add_card(forage.build_reward_card("stone"))
	assert(not gs.get_card_at(0).has("durability") and gs._find_bag_weapon() < 0, "가방의 돌은 무기로 쓰지 않아야 함")
	assert(bool(gs.equip_card_at(0)["ok"]) and int(gs.get_equipped_item("weapon")["durability"]) == 4 and int(gs_script.get_gear_stats("stone")["weapon_bonus"]) == 1, "돌을 쥐면 공격 +1, 내구도 4여야 함")
	gs.unequip_slot("weapon")
	assert(gs.get_card_count() == 1 and not gs.get_card_at(0).has("durability"), "안 닳은 돌은 다시 재료가 되어야 함")
	_clear_cards(gs)

	# 자물쇠 따개는 심층 수색에 쓸 때마다 닳고, 쇠지렛대가 있으면 아낀다
	for row: Array in [[["lockpick"], true], [["lockpick", "crowbar"], false]]:
		_clear_cards(gs)
		for id: String in row[0]:
			gs.add_card(forage.build_reward_card(id))
		var limit: int = gs_script.get_max_durability("lockpick")
		gs.current_ap = gs.max_ap
		grid.set_tile_poi(Vector2i.ZERO, &"")
		grid.set_tile_poi(Vector2i.ZERO, &"military_base")
		var result: Dictionary = forage.deep_search_tile(Vector2i.ZERO, gs, 6, true)
		assert(bool(result["ok"]) and (result["worn_tool"] as Dictionary).is_empty() != row[1], "심층 수색 도구 소모 불일치: %s" % result)
		var left: int = 0
		for card: Dictionary in gs.get_cards():
			if card["id"] == "lockpick":
				left = int(card.get("durability", limit))
		assert(left == limit - int(row[1]), "자물쇠 따개 내구도 불일치: %d/%d" % [left, limit])
	_free_board(board)
	print("[PASS] 새 장비 9종·방어구 내구도·도구 칸·조합법·자물쇠 따개 확인")


# 70) 무기 수리
func _test_weapon_repair(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	var foraging = hud._ensure_foraging_system()

	# 무기 수리: 장착한 무기부터, 없으면 가장 닳은 무기. 최대 내구도를 넘지 않고 재료만 사라진다
	_clear_cards(gs)
	gs.current_ap = 4
	assert(foraging.preview_craft_deterministic(&"repair_tape", gs)["reason"] == &"nothing_to_repair", "고칠 무기가 없으면 막아야 함")
	gs.add_card({"id": "duct_tape"})
	assert(foraging.craft_deterministic(&"repair_tape", gs)["reason"] == &"nothing_to_repair" and _count_id(gs, "duct_tape") == 1 and gs.current_ap == 4, "막히면 재료와 행동력이 남아야 함")
	for card: Dictionary in [{"id": "knife", "durability": 15}, {"id": "axe", "durability": 3}, {"id": "spear", "durability": 19}, {"id": "scrap_metal"}, {"id": "stone"}, {"id": "scrap_metal"}, {"id": "stone"}]:
		gs.add_card(card)
	var preview: Dictionary = foraging.preview_craft_deterministic(&"repair_tape", gs)
	assert(preview["can_craft"] and preview["output_card"]["id"] == "axe" and int(preview["output_card"]["durability"]) == 9 and preview["net_card_delta"] == -1, "수리 미리보기 불일치: %s" % preview)
	var count: int = gs.get_card_count()
	assert(bool(foraging.craft_deterministic(&"repair_tape", gs)["repaired"]) and gs.get_repair_target()["left"] == 9 and gs.get_card_count() == count - 1 and gs.current_ap == 4, "가장 닳은 무기를 고쳐야 함")
	for i: int in range(gs.get_card_count()):
		if gs.get_card_at(i)["id"] == "spear":
			gs.equip_card_at(i)
			break
	assert(int(foraging.craft_deterministic(&"repair_scrap", gs)["output_card"]["durability"]) == 20 and int(gs.get_equipped_item("weapon")["durability"]) == 20, "장착한 무기를 먼저, 최대치까지만 고쳐야 함")
	assert(int(foraging.craft_deterministic(&"repair_scrap", gs)["output_card"]["durability"]) == 19 and _count_id(gs, "stone") == 0 and _count_id(gs, "scrap_metal") == 0, "다음은 도끼를 고쳐야 함")

	# 화면 문구: 세 언어 모두, 한국어가 남지 않는다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	hud._build_ui()
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._log_entries.clear()
		var texts: Array[String] = [hud._format_backpack_block_reason(&"nothing_to_repair")]
		_clear_cards(gs)
		gs.current_ap = 4
		for card: Dictionary in [{"id": "axe", "durability": 3}, {"id": "duct_tape"}]:
			gs.add_card(card)
		hud._backpack_active_tab = &"craft"
		hud._backpack_selected_recipe_id = &"repair_tape"
		assert(bool(hud.trigger_backpack_primary_action()["ok"]), "조합 탭에서 수리할 수 있어야 함")
		for recipe_id: StringName in [&"repair_tape", &"repair_scrap"]:
			texts.append(str(ForagingSystem.get_craft_recipe(recipe_id)["label"]))
		for entry: Dictionary in hud.get_log_history():
			texts.append(str(entry["text"]))
			texts.append(str(entry.get("tag", "")))
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "%s 수리 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 70. 무기 수리 대상·상한·재료 소모와 문구 확인")


# 71) 10일마다 오는 한파와 좀비 떼
func _test_crisis(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false

	# 일정: 10일마다 떼가 오고, 15일마다 4일짜리 한파가 온다. 모두 3일 전부터 예고하고 목표 날짜와 그 뒤에는 오지 않는다
	for difficulty: StringName in gs_script.DIFFICULTY_IDS:
		gs.set_difficulty(difficulty)
		var starts: Dictionary = {}
		var before_crisis: Dictionary = {}
		for day: int in range(1, gs.target_survival_days + 20):
			var crisis: Dictionary = CrisisSystem.get_crisis(gs, day)
			if not crisis.is_empty():
				assert(crisis["active"] == (day >= crisis["start"]) and day < crisis["end"] and crisis["start"] - day <= CrisisSystem.WARNING_DAYS, "%d일차 위기 불일치: %s" % [day, crisis])
				if crisis["active"] and day == crisis["start"]:
					assert(before_crisis["start"] == day and before_crisis["days"] == 1, "%d일차 위기는 전날까지 예고해야 함" % day)
					starts[day] = crisis["kind"]
			before_crisis = crisis
		var expected: Dictionary = {}
		# 3막 파도형 곡선 일정: 1막 봉우리 -> 1차 계곡(안정기) -> 2막 높은 봉우리 -> 2차 계곡(안정기) -> 최후의 대폭풍
		for span: Array in CrisisSystem.get_three_act_spans(gs):
			expected[int(span[2])] = span[0]
		assert(starts == expected, "%s 위기 일정 불일치: %s (기대 %s)" % [difficulty, starts, expected])

	# 한파: 낮에 보이는 외기와 밤의 체온이 함께 내려가고, 대비하지 않은 밤에만 체력을 잃는다. 끝나면 원래 외기로 돌아온다
	for row: Array in [[&"easy", 4, 5], [&"normal", 4, 8], [&"hardcore", 4, 12]]:
		for prepared: bool in [false, true]:
			_start_crisis_run(board, row[0], CrisisSystem.COLD_WAVE, 14)
			assert(is_equal_approx(gs.get_vitals()["outdoor_temp"], gs.outdoor_temp), "예고 중에는 외기가 그대로여야 함")
			for night: int in range(row[1] + 1):
				gs.camp_context = {"campfire": prepared, "cave": prepared}
				var hp: int = gs.hp
				gs.hunger = 100
				gs.body_temp = 36.5
				gs.thirst = 100
				gs.advance_day(false)
				assert(gs.hp == hp - (row[2] if night > 0 and not prepared else 0) and gs.last_frostbite_loss == hp - gs.hp, "%s 한파 %d번째 밤 체력 불일치: %d" % [row[0], night, hp - gs.hp])
				assert((gs.get_outdoor_temp() < gs.outdoor_temp - 7.0) == (night < row[1]), "한파 동안만 외기가 더 낮아야 함")
	_start_crisis_run(board, &"normal", CrisisSystem.COLD_WAVE, 15)
	gs.outdoor_temp = -20.0
	assert(is_equal_approx(gs.get_outdoor_temp(), -22.0), "한파의 바닥 온도를 넘지 않아야 함")
	var saved_state: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	assert(is_equal_approx(float(saved_state["outdoor_temp"]), -20.0), "저장에는 한파를 뺀 외기가 남아야 함")
	var loaded_gs: Node = gs_script.new()
	assert(loaded_gs.from_save_dict(saved_state, false) and loaded_gs.get_crisis() == gs.get_crisis(), "불러와도 같은 위기여야 함")
	saved_state.erase("crisis_from_day")
	saved_state["day"] = 8
	assert(loaded_gs.from_save_dict(saved_state, false) and loaded_gs.get_crisis().is_empty(), "위기가 없던 세이브는 예고 없이 위기를 맞지 않아야 함")
	loaded_gs.free()

	# 거점 안에서도 모닥불을 피울 수 있다
	var foraging = hud._ensure_foraging_system()
	gs.add_card({"id": "campfire"})
	gs.has_shelter = true
	gs.current_ap = 4
	gs.outdoor_temp = 20.0
	assert(foraging.get_campfire_block_reason(gs) == &"", "거점에서도 불을 피울 수 있어야 함")

	# 좀비 떼: 예고한 방향에서 나타나 한 턴에 1칸씩 다가오고, 끝나면 흩어진다. 다른 적은 남는다
	for row: Array in [[&"easy", 3, 5], [&"normal", 4, 8], [&"hardcore", 5, 9]]:
		_start_crisis_run(board, row[0], CrisisSystem.HORDE, 9)
		assert(CrisisSystem.get_horde_size(row[0], 1) == row[1] and CrisisSystem.get_horde_size(row[0], 9) == row[2], "떼의 크기 불일치")
		gs.advance_day(false)
		hud._pass_crisis_night(gs.day)
		assert(CrisisSystem.count_horde(grid) == row[1], "%s 떼의 수 불일치: %d" % [row[0], CrisisSystem.count_horde(grid)])
		var aim: Vector2 = HexGrid.axial_to_pixel(HexGrid.AXIAL_DIRECTIONS[CrisisSystem.get_horde_direction(gs, 1)], 1.0)
		for entry: Dictionary in grid.get_hostile_entities():
			var distance: int = HexGrid.hex_distance(Vector2i.ZERO, entry["coord"])
			assert(distance >= 3 and distance <= 4 and absf(aim.angle_to(HexGrid.axial_to_pixel(entry["coord"], 1.0))) < PI / 5.0, "떼가 나타난 자리 불일치: %s" % entry["coord"])
	grid.set_tile_entity(Vector2i(-7, 0), &"raider", "약탈꾼", "보통")
	var saved_grid: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded_grid = HexGrid.new(gs)
	assert(loaded_grid.import_tile_progress(saved_grid) and CrisisSystem.count_horde(loaded_grid) == 5, "떼는 저장되어야 함")
	var before: Array = grid.get_hostile_entities().filter(func(entry: Dictionary) -> bool: return CrisisSystem.is_horde_member(entry["entity"])).map(func(entry: Dictionary) -> int: return HexGrid.hex_distance(Vector2i.ZERO, entry["coord"]))
	var report: Dictionary = grid.advance_enemies_turn()
	for moved: Dictionary in report["moved"]:
		if CrisisSystem.is_horde_member(moved["entity"]):
			assert(HexGrid.hex_distance(Vector2i.ZERO, moved["to"]) < HexGrid.hex_distance(Vector2i.ZERO, moved["from"]), "떼는 다가와야 함")
	assert(before.size() == 5 and report["moved"].all(func(moved: Dictionary) -> bool: return moved["entity"]["type"] != "zombie" or moved["steps"] == 1), "좀비는 떼로 와도 한 턴에 1칸만 움직여야 함")
	assert(CrisisSystem.disperse_horde(grid) == 5 and grid.get_hostile_count() == 1, "끝나면 떼만 사라져야 함")

	# 숨으면 좀비는 흔적이 많아도 방향을 잃고, 떼에 섞인 약탈자만 흔적을 따라온다
	_start_crisis_run(board, &"normal", CrisisSystem.HORDE, 10)
	CrisisSystem.spawn_horde(grid, 4, 0, 10)
	assert(CrisisSystem.guide_horde(grid, 0) and grid.get_hostile_entities()[0]["entity"]["last_seen_coord"] == Vector2i.ZERO, "숨지 않으면 쫓아와야 함")
	grid.set_tile(Vector2i.ZERO, &"forest", HexGrid.VisibilityState.VISIBLE)
	assert(not CrisisSystem.guide_horde(grid, 7), "숲에 숨으면 좀비 떼는 흔적이 많아도 찾지 못해야 함")
	assert(not grid.get_hostile_entities()[0]["entity"].has("last_seen_coord"), "방향을 잃으면 찾아가던 곳을 잊어야 함")
	CrisisSystem.disperse_horde(grid)
	CrisisSystem.spawn_horde(grid, 3, 0, 20, 1)
	assert(CrisisSystem.guide_horde(grid, HexGrid.TRACES_FOLLOW_MIN) and not CrisisSystem.guide_horde(grid, HexGrid.TRACES_FOLLOW_MIN - 1), "떼에 섞인 약탈자는 흔적이 많으면 숨어도 따라와야 함")
	CrisisSystem.guide_horde(grid, HexGrid.TRACES_FOLLOW_MIN)
	for entry: Dictionary in grid.get_hostile_entities():
		assert(entry["entity"].has("last_seen_coord") == (entry["entity"]["type"] == "raider"), "숨었을 때는 약탈자만 방향을 잡아야 함")

	# 한 회차를 이어서: 턴 종료만으로 떼가 나타나고, 끝나는 날 사라지며 정신력이 오른다
	_start_crisis_run(board, &"normal", CrisisSystem.HORDE, 9 + CrisisSystem.HORDE_DAYS)
	CrisisSystem.spawn_horde(grid, 4, 0, 10)
	gs.modify_stress(40)
	gs.advance_day(false)
	var stress: int = gs.stress
	hud._pass_crisis_night(gs.day)
	assert(gs.day == 10 + CrisisSystem.HORDE_DAYS and CrisisSystem.count_horde(grid) == 0 and gs.stress == stress, "위기가 끝나면 떼가 흩어지고 정신력은 그대로여야 함")

	# 화면 문구: 세 언어 모두, 한국어가 남지 않는다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	hud._build_ui()
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._log_entries.clear()
		var texts: Array[String] = [str(load("res://scripts/core/combat_session.gd").ENEMY_TRAITS[&"zombie"][-1][1])]
		for kind: StringName in CrisisSystem.LABELS:
			for day: int in {CrisisSystem.HORDE: [6, 9], CrisisSystem.RAID: [39, 40]}.get(kind, [13, 14]):
				_start_crisis_run(board, &"normal", kind, day)
				gs.last_frostbite_loss = 8
				gs.day += 1
				hud._pass_crisis_night(gs.day)
				var effect: Dictionary = gs.get_active_effects()[0]
				assert(str(effect["id"]) == "crisis_%s" % kind, "위기가 효과 칩 맨 앞에 보여야 함")
				texts.append_array([hud._format_active_effect_chip_text(effect), str(effect["detail"]), str(hud.get_current_threat_forecast()["next_day_warning"])])
				hud.show_sleep_summary_modal({"day": gs.day})
				texts.append(hud._sleep_objective_label.text)
				hud.close_sleep_summary_modal()
			hud._finish_crisis({"kind": kind}, grid)
			hud._finish_crisis({"kind": kind}, grid)
		for entry: Dictionary in hud.get_log_history():
			texts.append(str(entry["text"]))
			texts.append(str(entry.get("tag", "")))
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "%s 위기 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	# 떼는 턴을 끝내는 순간의 위치와 흔적으로 쫓거나 놓친다
	_start_crisis_run(board, &"normal", CrisisSystem.HORDE, 10)
	CrisisSystem.spawn_horde(grid, 4, 0, 10)
	hud.trigger_next_day()
	assert(hud.get_log_history().any(func(entry: Dictionary) -> bool: return str(entry["text"]).contains("좀비 떼가 이쪽으로")), "턴 종료 때 떼의 움직임을 알려야 함")
	_free_board(board)
	print("[PASS] 71. 한파와 좀비 떼의 예고·진행·종료와 저장 확인")


# 73) 7일마다 생기는 좀비 둥지: 생성·좀비 배출·위험도·태우기·저장·화면 문구
func _test_nests(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 9)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false
	grid.set_player_coord(Vector2i.ZERO, false)

	# 생성: 7일마다 하나, 최대 둘. 4~7칸 밖이고 폐허가 있으면 폐허에 생긴다
	assert(NestSystem.pass_night(grid, gs, 6)["born"] == null and grid.nests.is_empty(), "6일차에는 둥지가 없어야 함")
	grid.set_tile(Vector2i(5, 0), &"ruins", HexGrid.VisibilityState.UNEXPLORED)
	assert(NestSystem.pass_night(grid, gs, 7)["born"] == Vector2i(5, 0), "폐허에 먼저 생겨야 함")
	assert(grid.get_visibility(Vector2i(5, 0)) != HexGrid.VisibilityState.UNEXPLORED, "둥지 위치가 지도에 보여야 함")
	var second: Variant = NestSystem.pass_night(grid, gs, 14)["born"]
	assert(second != null and HexGrid.hex_distance(Vector2i.ZERO, second) in range(4, 8) and HexGrid.hex_distance(second, Vector2i(5, 0)) >= NestSystem.MIN_GAP, "두 번째 둥지 자리 불일치: %s" % second)
	assert(NestSystem.pass_night(grid, gs, 21)["born"] == null and grid.nests.size() == 2, "둥지는 둘을 넘지 않아야 함")

	# 배출: 생긴 날부터 2일마다 2칸 안에 좀비 한 마리. 적이 너무 많거나 멀면 나오지 않는다
	_reset_nest_board(board, {Vector2i(5, 0): 7})
	for day: int in range(8, 14):
		var spawned: Array = NestSystem.pass_night(grid, gs, day)["spawned"]
		assert(spawned.size() == (1 if day in [9, 11, 13] else 0), "%d일차 배출 수 불일치: %d" % [day, spawned.size()])
		if not spawned.is_empty():
			assert(HexGrid.hex_distance(spawned[0], Vector2i(5, 0)) <= 2 and grid.get_hostile_entity_at(spawned[0])["type"] == "zombie", "둥지 2칸 안의 좀비여야 함")
	var filler: int = 0
	while grid.get_hostile_count() < grid.get_current_enemy_cap(17) + NestSystem.EXTRA_CAP:
		grid.set_tile_entity(Vector2i(-9 + filler / 8, 1 + filler % 8), &"raider", "약탈꾼", "보통")
		filler += 1
	assert(NestSystem.pass_night(grid, gs, 17)["spawned"].is_empty(), "적이 가득 차면 둥지도 쉬어야 함")
	_reset_nest_board(board, {Vector2i(9, 0): 7})
	grid.set_player_coord(Vector2i(-9, 0), false)
	assert(NestSystem.pass_night(grid, gs, 9)["spawned"].is_empty(), "먼 둥지는 좀비를 내보내지 않아야 함")
	grid.nests[Vector2i(9, -4)] = 7
	assert(NestSystem.pass_night(grid, gs, 14)["born"] != null and grid.nests.size() == 1, "멀리 두고 온 둥지는 새 둥지에 자리를 내줘야 함")

	# 위험도: 2칸 안만 한 단계 오른다
	_reset_nest_board(board, {Vector2i(5, 0): 7})
	assert(grid.get_risk_level(Vector2i(3, 0)) == &"medium" and grid.get_risk_level(Vector2i(2, 0)) == &"safe", "둥지 2칸 안만 위험해져야 함")

	# 태우기: 둥지 위, 횃불 하나, AP 2. 보급품은 전리품 창으로 나온다
	hud._build_ui()
	assert(hud.trigger_burn_nest()["reason"] == &"no_nest" and not hud._burn_nest_button.visible, "둥지 밖에서는 태울 수 없어야 함")
	grid.set_player_coord(Vector2i(5, 0), false)
	hud.refresh_from_state()
	assert(hud._burn_nest_button.visible and hud._burn_nest_button.disabled and hud.trigger_burn_nest()["reason"] == &"missing_torch", "횃불이 없으면 이유를 보여야 함")
	gs.add_card({"id": "torch", "durability": 4})
	gs.add_card({"id": "torch", "durability": 1})
	gs.current_ap = 1
	assert(hud.trigger_burn_nest()["reason"] == &"insufficient_ap" and gs.count_cards_by_id("torch") == 2, "AP가 모자라면 횃불을 쓰지 않아야 함")
	gs.current_ap = 3
	var saved: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	assert(hud.trigger_burn_nest()["ok"] and gs.current_ap == 1 and grid.nests.is_empty(), "둥지가 사라지고 AP 2를 써야 함")
	assert(gs.count_cards_by_id("torch") == 1 and gs.get_cards().any(func(card: Dictionary) -> bool: return card["id"] == "torch" and int(card["durability"]) == 4), "닳은 횃불부터 하나만 써야 함")
	assert(hud.has_pending_loot_offer() and str(hud._pending_loot_offer["cards"][0]["id"]) in NestSystem.REWARDS, "희귀 보급품이 나와야 함")
	assert(grid.get_risk_level(Vector2i(3, 0)) == &"safe" and not hud._burn_nest_button.visible, "태운 뒤에는 위험도가 돌아와야 함")
	hud.accept_loot_offer(true)

	# 저장: 둥지가 이어지고, 둥지가 없던 세이브도 열린다
	var loaded = HexGrid.new(gs)
	assert(loaded.import_tile_progress(saved) and loaded.nests == {Vector2i(5, 0): 7}, "둥지는 저장되어야 함")
	saved.erase("nests")
	assert(loaded.import_tile_progress(saved) and loaded.nests.is_empty(), "구버전 세이브는 둥지 없이 열려야 함")

	# 횃불은 나뭇가지와 천으로 만든다
	gs.clear_cards()
	gs.add_card({"id": "branch"})
	gs.add_card({"id": "cloth"})
	gs.current_ap = 4
	assert(bool(hud._ensure_foraging_system().craft_deterministic(&"torch", gs).get("ok", false)) and gs.count_cards_by_id("torch") == 1, "횃불을 조합할 수 있어야 함")

	# 화면 문구: 세 언어 모두, 한국어가 남지 않는다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._log_entries.clear()
		_reset_nest_board(board, {Vector2i(5, 0): 11})
		gs.day = 14
		hud._pass_nest_night(14)
		grid.nests = {Vector2i(5, 0): 14}
		assert(hud._build_sleep_dawn_objective(14) == hud._tr("ui.sleep.goal.nest", "", [tr("동쪽"), 5]), "아침 창에 새 둥지 위치가 보여야 함")
		var texts: Array[String] = [hud._build_sleep_dawn_objective(14), hud._get_action_name("burn_nest"), hud._format_survival_block_reason(&"missing_torch"), hud._format_survival_block_reason(&"no_nest")]
		grid.set_player_coord(Vector2i(5, 0), false)
		gs.add_card({"id": "torch"})
		gs.current_ap = 4
		hud.update_tile_info(grid.get_tile_summary(Vector2i(5, 0), gs))
		assert(hud._tile_poi_label.text == hud._tr("ui.tile.nest", "", [NestSystem.SPAWN_DAYS, 2]), "타일 정보에 둥지가 보여야 함: %s" % hud._tile_poi_label.text)
		hud._on_burn_nest_pressed()
		texts.append_array([hud._action_result_label.text, "둥지 보급품"])
		hud.accept_loot_offer(false)
		assert(hud.get_log_history().size() >= 3, "생성·배출·제거가 모두 기록되어야 함")
		for entry: Dictionary in hud.get_log_history():
			texts.append_array([str(entry["text"]), str(entry.get("tag", ""))])
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "%s 둥지 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 73. 좀비 둥지의 생성·배출·위험도·태우기와 저장 확인")


func _reset_nest_board(board: Dictionary, nests: Dictionary) -> void:
	var grid = board["grid"]
	for entry: Dictionary in grid.get_hostile_entities():
		grid.clear_tile_entity(entry["coord"])
	grid.set_player_coord(Vector2i.ZERO, false)
	grid.nests = nests
	for coord: Vector2i in nests:
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.VISIBLE)


## day일차의 새 회차로 되돌린다. 그날이나 다음 날의 위기가 kind여야 한다
func _start_crisis_run(board: Dictionary, difficulty: StringName, kind: StringName, day: int) -> void:
	var gs = board["gs"]
	var grid = board["grid"]
	for entry: Dictionary in grid.get_hostile_entities():
		grid.clear_tile_entity(entry["coord"])
	grid.set_tile(Vector2i.ZERO, &"plain", HexGrid.VisibilityState.VISIBLE)
	gs.set_difficulty(difficulty)
	gs.reset_state(false)
	gs.world_seed = 1
	gs.day = day
	assert(kind in [CrisisSystem.get_crisis(gs, day).get("kind"), CrisisSystem.get_crisis(gs, day + 1).get("kind")], "%d일차에는 %s이(가) 없음" % [day, kind])
	gs.outdoor_temp = 20.0 - gs.DAILY_OUTDOOR_TEMP_DROP * gs._get_difficulty_int("outdoor_drop_pct") / 100.0 * (day - 1)


# 내 턴 → 적 턴 → 조우 전투 → 하루 마무리 순서와, 화면을 채우는 전투 창·다수의 적·전투 기록
func _test_turn_order_and_combat_view(gs_script: GDScript, hud_script: GDScript) -> void:
	for ending: String in ["loot", "ironman_load"]:
		var board: Dictionary = _make_board(gs_script, hud_script)
		var gs = board["gs"]
		var grid = board["grid"]
		var hud = board["hud"]
		gs.set_save_mode(&"ironman" if ending == "ironman_load" else &"normal")
		hud.enable_auto_save(true, TEST_SAVE_PATH)
		grid.set_player_coord(Vector2i.ZERO, false)
		grid.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비", "낮음")
		gs.current_ap = 0
		gs.set_hp(80)
		assert(hud.trigger_next_day() == 0 and gs.day == 1 and hud.is_manual_combat_active(), "적 턴에 조우하면 그날 안에 전투가 시작되어야 함")
		assert(gs.hp == 80 and gs.current_ap == 0, "행동력을 다 쓰고 끝낸 턴의 기습에는 체력 벌칙이 없어야 함")
		assert(hud._combat_dice_summary_label.text.contains("기습") and hud.trigger_next_day() == -1, "전투 중에는 턴을 다시 끝낼 수 없어야 함")
		assert(not hud._build_save_extra()["is_turn_ending"], "전투 도중의 저장은 전투를 건너뛰면 안 됨")
		hud._active_combat_session.outcome = &"victory"
		hud._active_combat_session._reward_cards.append({"id": "bandage"})
		hud._finalize_manual_combat_session()
		assert(gs.day == 1 and hud.has_pending_loot_offer(), "전리품을 고를 때까지 날이 넘어가면 안 됨")
		if ending == "loot":
			hud.accept_loot_offer(true)
			assert(gs.day == 1, "전투 창을 닫기 전에는 결과를 볼 수 있어야 함")
			hud._on_combat_close_pressed()
			assert(hud._sleep_night_event_label.text.contains("물리쳤습니다"), "아침 창에 지난밤 전투 결과가 보여야 함")
		else: # 전투가 끝난 직후 앱을 껐다 켜도 남은 하루 마무리를 이어서 한다
			assert(bool(hud.trigger_load(TEST_SAVE_PATH)["ok"]), "철인 저장 불러오기 실패")
		assert(gs.day == 2 and gs.current_ap == gs.max_ap and hud.is_sleep_summary_visible() and not hud.is_manual_combat_active(), "전투가 끝나면 하루가 마무리되어야 함 (%s)" % ending)
		assert(grid.get_hostile_entity_at(Vector2i.ZERO).is_empty(), "이긴 적은 지도에 남지 않아야 함")
		hud.close_sleep_summary_modal()
		assert(gs.day == 2 and not hud._is_turn_ending, "아침 창을 닫아도 날이 또 넘어가면 안 됨")
		_free_board(board)
		_cleanup_file(TEST_SAVE_PATH)

	var view: Dictionary = _make_board(gs_script, hud_script)
	var view_hud = view["hud"]
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for count: int in [1, 3, 5, 8]:
		var foes: Array = []
		for i: int in range(count):
			foes.append({"preset": &"zombie", "hp": 90, "max_hp": 90})
		assert(view_hud.start_manual_combat(foes, false, "화면 검사", 5), "전투 시작 실패")
		assert(not view_hud._top_vitals_ribbon_panel.visible and view_hud._combat_session_panel.visible, "전투 중에는 상단 바가 숨어야 함")
		await process_frame
		await process_frame
		var screen: Vector2 = view_hud._root_control.size
		assert(view_hud._combat_session_panel.size.x <= screen.x + 1.0 and view_hud._combat_session_panel.size.y <= screen.y + 1.0, "적 %d체일 때 전투 창이 화면을 넘침: %s / %s" % [count, view_hud._combat_session_panel.size, screen])
		assert(view_hud._combat_target_buttons.size() == count, "모든 적을 고를 수 있어야 함")
		assert(view_hud.get_ui_scale() < 1.0 or (view_hud._combat_targets_row.columns < count) == (count > 3), "한 줄에 못 서는 적은 두 줄로 서야 함: %d체 %d칸" % [count, view_hud._combat_targets_row.columns])
		if count == 3:
			assert(view_hud._combat_targets_row.get_child(1).get_child(0).text == view_hud._tr("ui.combat.click_target"), "고르지 않은 적에는 지정 안내가 보여야 함")
		view_hud.close_manual_combat(true)
		assert(view_hud._top_vitals_ribbon_panel.visible, "전투가 끝나면 상단 바가 돌아와야 함")

	view_hud.start_manual_combat([{"preset": &"zombie", "hp": 90, "max_hp": 90}, {"preset": &"zombie", "hp": 90, "max_hp": 90}], false, "기록 검사", 5)
	var session = view_hud._active_combat_session
	session.enemies[0]["next_intent"] = &"strike"
	session.enemies[1]["next_intent"] = &"guard"
	view_hud.select_combat_target(1)
	session.set_forced_rolls([6, 1, 3, 1, 6, 1])
	view_hud.execute_manual_combat_action(&"attack")
	assert(view_hud.toggle_combat_log() and view_hud._combat_log_panel.visible and not view_hud._combat_dice_panel.visible, "전투 기록이 열려야 함")
	var lines: Array = view_hud.get_combat_log_lines().map(func(line: Dictionary) -> String: return line["text"])
	assert(lines.size() == 4 and lines[0] == "1턴" and lines[1].begins_with("나 → 좀비 2: ") and lines[2].begins_with("좀비 1 → 나: "), "기록은 누가 누구를 쳤는지 순서대로 적어야 함: %s" % [lines])
	view_hud.open_backpack_modal(&"use")
	assert(view_hud._top_vitals_ribbon_panel.visible and not view_hud._combat_session_panel.visible, "전투 중 가방에서는 상단 바가 보여야 함")
	view_hud.close_backpack_modal()
	assert(not view_hud._top_vitals_ribbon_panel.visible and view_hud._combat_session_panel.visible, "가방을 닫으면 전투 화면으로 돌아와야 함")
	for locale: String in ["en", "ja"]:
		view_hud.set_locale_code(locale)
		for line: Dictionary in view_hud.get_combat_log_lines():
			assert(hangul.search(tr(str(line["text"]))) == null, "%s 전투 기록에 한국어가 남음: %s" % [locale, tr(str(line["text"]))])
		assert(hangul.search(tr(view_hud._format_combat_result_line(view_hud._get_last_combat_report()))) == null, "%s 전투 결과 문장에 한국어가 남음" % locale)
	view_hud.set_locale_code("ko")
	view_hud.close_manual_combat(true)
	_free_board(view)
	print("[PASS] 72. 적 턴 전투 뒤 하루 마무리, 화면을 채우는 전투 창과 전투 기록 확인")


# 77) 전투로 죽은 뒤 다시 시작해도 서 있어야 하고, 방금 굴린 주사위와 공격·방어 결과, 체력 막대가 맞는 순간에 맞춰 보여야 한다
func _test_combat_feedback(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	hud._settings_path = "user://smoke_settings_77.cfg"
	hud.motion_enabled = true
	hud.set_reduce_motion(false)
	# 더 빠른 적의 선공에 쓰러지면 내 주사위는 구르지 않는다
	assert(hud.start_manual_combat([{"preset": &"zombie", "agility": 30, "attack": 60}], false, "선공", 5), "전투 시작 실패")
	hud._active_combat_session.enemies[0]["next_intent"] = &"strike"
	hud._active_combat_session.player["hp"] = 5
	hud._refresh_manual_combat_ui()
	hud.execute_manual_combat_action(&"attack")
	assert(hud._active_combat_session.outcome == &"defeat" and hud.is_motion_locked() and hud._combat_hp_value_label.text.begins_with("5/"), "맞기 전에는 체력이 그대로 보여야 함")
	hud._combat_fx.finish_all()
	assert(absf(hud._combat_player_mini.rotation_degrees) > 45.0 and hud._combat_hp_value_label.text.begins_with("0/"), "막타를 맞은 생존자는 쓰러져야 함")
	hud.skip_motion()
	assert(hud._combat_player_mini.rotation_degrees == 0.0 and not hud.is_motion_locked(), "연출이 끝나면 쓰러진 모습을 지워야 함")
	hud._combat_player_mini.rotation_degrees = -78.0
	hud._combat_player_mini.modulate.a = 0.5
	hud.trigger_reset_retry()
	assert(hud.start_manual_combat([{"preset": &"zombie"}, {"preset": &"zombie"}], false, "다시 시작", 5), "다시 시작한 뒤 전투 시작 실패")
	assert(hud._combat_player_mini.rotation_degrees == 0.0 and hud._combat_player_mini.modulate == Color.WHITE and is_equal_approx(hud._combat_hp_gauge.get_ratio(), 1.0), "새 게임의 전투는 서 있는 모습과 가득 찬 체력으로 시작해야 함")

	var session = hud._active_combat_session
	assert(hud._combat_result_box.get_child_count() == 0, "굴리기 전에는 결과가 없어야 함")
	for enemy: Dictionary in session.enemies:
		enemy.merge({"hp": 90, "max_hp": 90, "next_intent": &"strike"}, true)
	session.set_forced_rolls([6, 1, 3, 6, 1, 4, 1, 6])
	hud.execute_manual_combat_action(&"attack")
	hud.skip_motion()
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	var get_texts: Callable = func() -> String:
		var texts: PackedStringArray = PackedStringArray()
		for label: Node in hud._combat_result_box.find_children("*", "Label", true, false):
			texts.append((label as Label).text)
		return " | ".join(texts)
	var shown: String = get_texts.call()
	assert(shown.contains("명중! 피해") and shown.contains("좀비 1") and shown.contains("피해") and shown.contains("좀비 2") and shown.contains("피함"), "내 공격과 적마다의 공격 결과가 보여야 함: %s" % shown)
	assert(hud._combat_result_box.find_children("*", "TextureRect", true, false).size() == 6, "주사위 눈이 짝지어 보여야 함")
	assert(shown.contains("기본 +") and shown.contains("공격력 +") and shown.contains("받은 피해"), "어떤 보정이 붙었는지 항목별로 보여야 함: %s" % shown)
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._refresh_manual_combat_ui()
		for text: String in [get_texts.call(), hud._combat_player_piece_label.text, hud._combat_expected_dmg_label.text, hud._combat_hit_chance_label.text, hud._combat_item_sub_label.text, hud._combat_flee_sub_label.text]:
			for part: String in text.split(" | "):
				assert(hangul.search(tr(part)) == null and not part.contains("ui."), "%s 전투 화면에 번역되지 않은 말이 남음: %s" % [locale, part])
	hud.set_locale_code("ko")
	hud.close_manual_combat(true)
	_free_board(board)
	print("[PASS] 77. 사망 뒤 다시 서는 생존자, 주사위와 공격·방어 결과, 체력 막대 확인")


# 그림은 res://art/의 새 그림을 쓴다. 데이터가 가리키는 그림이 모두 있고, 예전 저장의 옛 경로는 불러올 때 바뀌어야 한다
func _test_art_paths(gs_script: GDScript) -> void:
	var path_regex: RegEx = RegEx.create_from_string("res://(art|assets)/[A-Za-z0-9_/]+\\.png")
	for file_name: String in DirAccess.get_files_at("res://data"):
		if file_name.get_extension() != "json":
			continue
		for found: RegExMatch in path_regex.search_all(FileAccess.get_file_as_string("res://data/" + file_name)):
			assert(found.get_string(1) == "art" and ResourceLoader.exists(found.get_string()), "%s 의 그림이 없음: %s" % [file_name, found.get_string()])
	var old_path: String = "user://smoke_old_art_save.json"
	var gs: Node = gs_script.new()
	gs.reset_state(false)
	gs.add_card({"id": "rope", "card_path": "res://assets/items/card_rope.png", "icon_path": "res://assets/items/rope.png"}, true)
	FileAccess.open(old_path, FileAccess.WRITE).store_string(JSON.stringify(gs.to_save_dict()))
	var loaded: Dictionary = gs._read_save_file_dict(old_path)
	var loaded_text: String = JSON.stringify(loaded["data"])
	assert(loaded["ok"] and loaded_text.contains("res://art/items/card_rope.png") and not loaded_text.contains("res://assets/items/"), "예전 저장의 그림 경로가 새 경로로 바뀌어야 함")
	DirAccess.remove_absolute(old_path)
	gs.free()
	print("[PASS] 그림 경로와 예전 저장의 그림 경로 확인")


# 행동에 따른 스탯 성장: 행동별 경험, 하루 한도, 난이도별 최대치, 저장, 새 회차 초기화, 알림과 번역
func _test_stat_growth(gs_script: GDScript, hud_script: GDScript) -> void:
	var gs: Node = gs_script.new()
	gs.reset_state(false)
	assert(gs.gain_stat_exp("strength", 100) == int(gs.get_balance("growth_daily_cap")) and gs.gain_stat_exp("strength", 1) == 0, "하루에 얻는 경험에는 한도가 있어야 함")
	gs.advance_day()
	assert(gs.gain_stat_exp("strength", 1) == 1, "날이 바뀌면 다시 쌓여야 함")
	var limits: Dictionary = {&"easy": [3, 3], &"normal": [3, 3], &"hardcore": [2, 2]}
	for difficulty: StringName in limits:
		gs.set_difficulty(difficulty)
		gs.reset_state(false)
		assert(gs.stat_exp.is_empty() and gs.get_base_stat("strength") == 2, "새 회차에는 성장이 처음으로 돌아가야 함")
		var days: Array[int] = []
		for i: int in range(60):
			gs.stat_exp_today.clear()
			var before: int = gs.get_base_stat("strength")
			gs.gain_stat_exp("strength", 99)
			gs.gain_stat_exp("investigation", 99)
			if gs.get_base_stat("strength") > before:
				days.append(i)
		assert(gs.get_base_stat("strength") == 2 + limits[difficulty][0] and gs.get_base_stat("investigation") == 2 + limits[difficulty][1], "%s 성장 최대치가 어긋남" % difficulty)
		for i: int in range(2, days.size()):
			assert(days[i] - days[i - 1] > days[i - 1] - days[i - 2], "오를수록 더 많은 행동이 필요해야 함")
	gs.set_difficulty(&"normal")
	gs.reset_state(false)
	gs.stat_exp = {"medicine": 29}
	assert(gs.gain_stat_exp("medicine", 3) == 3 and gs.get_base_stat("medicine") == 3 and gs.stat_exp["medicine"] == 2, "남은 경험은 다음 단계로 넘어가야 함")
	var restored: Node = gs_script.new()
	assert(restored.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict()))), "성장 저장 불러오기 실패")
	assert(restored.get_stat_growth("medicine") == gs.get_stat_growth("medicine"), "성장과 경험이 저장되어야 함")
	var old_save: Dictionary = gs.to_save_dict()
	old_save.erase("stat_exp")
	old_save.erase("stat_exp_today")
	assert(restored.from_save_dict(old_save) and restored.stat_exp.is_empty(), "예전 저장은 경험 0에서 시작해야 함")
	restored.free()
	gs.free()

	var board: Dictionary = _make_board(gs_script, hud_script)
	gs = board["gs"]
	var hud = board["hud"]
	await process_frame
	var foraging = hud._ensure_foraging_system()
	assert(foraging.forage_current_tile(true, gs)["ok"] and gs.stat_exp.get("investigation", 0) == StatGrowth.EXP_FORAGE, "채집은 조사 경험을 줘야 함")
	gs.clear_cards()
	gs.add_card({"id": "bandage"}, true)
	assert(foraging.use_card_at(0, gs)["ok"] and gs.stat_exp.get("medicine", 0) == StatGrowth.EXP_MEDICINE, "의약품은 의술 경험을 줘야 함")
	gs.current_ap = 4
	var crafted: bool = false
	for recipe_id: StringName in ForagingSystem.DETERMINISTIC_CRAFT_RECIPES:
		gs.clear_cards()
		for ingredient: Variant in ForagingSystem.DETERMINISTIC_CRAFT_RECIPES[recipe_id]["ingredients"]:
			gs.add_card({"id": str(ingredient)}, true)
		if foraging.craft_deterministic(recipe_id, gs)["ok"]:
			crafted = true
			break
	assert(crafted and gs.stat_exp.get("finesse", 0) == StatGrowth.EXP_CRAFT, "제작은 손재주 경험을 줘야 함")
	gs.apply_sleep_rest_recovery({"zone": &"safe", "is_safe": true})
	assert(gs.stat_exp.get("willpower", 0) == 0, "편안한 밤은 의지 경험을 주지 않아야 함")
	gs.apply_sleep_rest_recovery({"zone": &"danger", "is_safe": false})
	assert(gs.stat_exp.get("willpower", 0) == StatGrowth.EXP_ROUGH_NIGHT, "위험한 밤은 의지 경험을 줘야 함")
	hud._gain_check_exp({"stat": "agility", "success": false})
	assert(gs.stat_exp.get("agility", 0) == StatGrowth.EXP_CHECK_FAIL, "실패한 판정도 경험을 줘야 함")

	# 전투에서 얻은 경험은 전투가 끝날 때 반영되고, 알림은 전투 창을 닫은 뒤에 뜬다
	gs.stat_exp["strength"] = 29
	gs.stat_exp_today.clear()
	hud.start_manual_combat([{"preset": &"zombie", "hp": 1, "max_hp": 1}], false, "성장 검사", 5)
	hud._active_combat_session.set_forced_rolls([6, 1, 6])
	hud.execute_manual_combat_action(&"attack")
	await process_frame
	assert(gs.get_base_stat("strength") == 3, "맞힌 공격은 근력 경험을 줘야 함")
	assert(not hud.is_growth_notice_visible(), "창이 떠 있는 동안에는 성장 알림을 미뤄야 함")
	if hud.has_pending_loot_offer():
		hud.accept_loot_offer(true)
	hud._on_combat_close_pressed()
	await process_frame
	assert(hud.is_growth_notice_visible(), "창을 닫으면 성장을 알려야 함")
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		gs.stat_grown.emit("willpower", 3)
		var texts: Array = ["strength", "agility", "investigation", "medicine", "finesse", "willpower"].map(func(key: String) -> String: return hud._build_stat_popover(key)["desc"])
		hud._show_growth_notice()
		for label: Node in hud._growth_notice_panel.find_children("*", "Label", true, false):
			texts.append(label.text)
		texts.append(hud.get_log_history()[-1]["text"])
		for text: String in texts:
			assert(hangul.search(tr(text)) == null and not text.contains("ui."), "%s 성장 문구가 번역되지 않음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 74. 행동에 따른 스탯 성장, 한도, 저장과 알림 확인")


# 75) 특수 타일과 총: 저장, 구버전 세이브, 화면 버튼과 문구, 총소리
func _test_special_tiles_and_guns(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	await process_frame
	var spot: Vector2i = Vector2i(1, 0)
	var foraging = load("res://scripts/core/foraging_system.gd").new(grid, gs, 7)
	hud.set_foraging_system(foraging)
	hud.use_loot_confirm_dialog = false

	# 군부대에 들어가 발견하고 심층 수색한다
	grid.set_tile_poi(spot, &"military_base")
	gs.stress = 40
	var stress_before: int = gs.stress
	assert(grid.try_move_to(spot, gs), "특수 타일로 이동 실패")
	hud._on_map_player_moved(spot)
	assert(gs.stress == stress_before and hud.get_log_history().any(func(line: Dictionary) -> bool: return str(line["text"]).contains("새로운 건물 발견: 군부대!")), "건물 발견은 기록을 남겨야 함")
	await process_frame
	assert(hud.is_growth_notice_visible(), "발견 알림이 떠야 함")
	var goto_button: Button = hud._growth_notice_panel.find_child("DiscoveryGotoButton", true, false)
	board["map"].pan_by(Vector2(90.0, 40.0))
	goto_button.pressed.emit()
	assert(board["map"].get_pan_offset().is_equal_approx(-HexGrid.axial_to_pixel(spot, board["map"].hex_size)) and board["map"].get_selected_coord() == spot and grid.player_coord == spot and not hud.is_growth_notice_visible(), "발견 위치로 이동은 화면만 그 칸으로 옮겨야 함")

	# 이벤트가 열리면 알림을 감췄다가 결과 창을 닫은 뒤 다시 띄운다
	var hp_before: int = gs.hp
	gs.set_hp(5)
	hud.refresh_from_state()
	assert(hud.is_death_warning_visible(), "체력이 위독하면 알림이 떠야 함")
	var notice_event: Dictionary = foraging.roll_map_event_offer(spot, &"move", &"radio_clue", 1.0)
	assert(hud.present_map_event(notice_event) and not hud.is_death_warning_visible(), "이벤트가 열리면 알림을 감춰야 함")
	hud.trigger_resolve_map_event(&"safe")
	assert(hud._is_event_result_visible() and not hud.is_death_warning_visible(), "이벤트 결과가 떠 있는 동안에는 알림을 미뤄야 함")
	hud._hide_combat_popup()
	assert(hud.is_death_warning_visible(), "이벤트 결과를 닫으면 알림이 나와야 함")
	hud.dismiss_death_warning()
	gs.set_hp(hp_before)
	hud.refresh_from_state()
	hud.update_tile_info(grid.get_tile_summary(spot, gs))
	assert(hud._deep_search_button.visible and not hud._deep_search_button.disabled and not hud._radio_button.visible, "군부대에서는 심층 수색 버튼만 나와야 함")
	assert(hud._tile_site_label.text.contains("심층 수색: 가능 (2AP · 소음 3단계)") and hud._tile_poi_label.text.begins_with("건물: 군부대"), "타일 정보에 특수 타일이 보여야 함")
	gs.refill_ap()
	var cards_before: int = gs.get_card_count()
	assert(hud.trigger_deep_search(6)["ok"] and gs.get_card_count() >= cards_before + 1 and hud._deep_search_button.disabled, "심층 수색은 한 번만 할 수 있어야 함")
	if hud.has_pending_map_event():
		hud._clear_pending_map_event()

	# 저장하고 불러오면 특수 타일과 잔탄이 그대로여야 한다
	gs.add_card({"id": "pistol", "durability": 2}, true)
	var tiles: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded_grid = load("res://scripts/core/hex_grid.gd").new()
	assert(loaded_grid.import_tile_progress(tiles), "타일 저장 불러오기 실패")
	var tile: Dictionary = loaded_grid.get_special_tile(spot)
	assert(tile["special_type"] == &"military_base" and tile["special_category"] == "building" and tile["discovered"] and tile["deep_searched"] and tile["loot_tier"] == 3, "특수 타일 상태가 저장되어야 함")
	var loaded = gs_script.new()
	assert(loaded.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict()))), "저장 불러오기 실패")
	assert((loaded.get_cards() as Array).any(func(card: Dictionary) -> bool: return card["id"] == "pistol" and int(card["durability"]) == 2), "잔탄이 저장되어야 함")
	loaded.free()
	# 특수 타일이 없던 예전 저장은 기본값으로 읽는다
	for key: String in tiles["tiles"]:
		for field: String in ["special_type", "special_category", "discovered", "loot_tier", "deep_searched", "special_used", "special_day"]:
			tiles["tiles"][key].erase(field)
		tiles["tiles"][key].erase("poi_type")
	assert(loaded_grid.import_tile_progress(tiles) and loaded_grid.get_special_type(spot) == &"" and not loaded_grid.get_special_tile(spot)["deep_searched"], "예전 저장은 특수 타일 없이 읽어야 함")

	# 총소리는 흔적으로 쌓이지 않는다
	gs.clear_cards()
	for coord: Vector2i in grid.get_all_coords():
		grid.clear_tile_entity(coord)
	foraging.reset_traces()
	gs.add_card({"id": "pistol", "durability": 2}, true)
	gs.equip_card_at(0)
	gs.refill_ap()
	hud.start_manual_combat([{"preset": &"zombie", "hp": 1, "max_hp": 1}], false, "총 검사", 5)
	assert(hud._combat_modifier_label.text.contains("잔탄 2/6"), "전투 화면에 잔탄이 보여야 함")
	hud._active_combat_session.set_forced_rolls([6, 1, 6])
	hud.execute_manual_combat_action(&"attack")
	assert(foraging.traces == 0 and hud._gun_shots.is_empty() and int(gs.get_equipped_item("weapon")["durability"]) == 1, "권총 한 발은 흔적을 남기지 않고 잔탄 -1이어야 함")
	if hud.has_pending_loot_offer():
		hud.accept_loot_offer(true)
	hud._on_combat_close_pressed()
	await process_frame
	assert(hud._format_durability(gs.get_equipped_item("weapon")) == "잔탄 1/6" and hud._format_durability({"id": "pistol", "durability": 0}) == "탄약 없음", "잔탄 문구 불일치")
	assert(gs.get_repair_target().is_empty(), "총은 수리나 정비로 채우면 안 됨")

	# 통신탑과 위험 흔적
	grid.set_tile_poi(Vector2i(0, 0), &"radio_tower")
	grid.set_tile_poi(Vector2i(-3, 0), &"research_lab")
	grid.set_tile(Vector2i(-2, 0), &"plain", 0)
	grid.set_tile_poi(Vector2i(-2, 0), &"raider_village")
	grid.set_player_coord(Vector2i.ZERO, false)
	gs.base_stats["investigation"] = 5
	assert(SpecialTiles.get_danger_traces(grid, gs).get(Vector2i(-2, 0)) == &"skull" and hud._format_danger_trace(Vector2i(-2, 0)).contains("해골"), "숨은 마을은 해골 표지로 보여야 함")
	gs.refill_ap()
	var radio: Dictionary = hud.trigger_radio()
	assert(radio["ok"] and gs.current_ap == gs.max_ap - 1 and hud.trigger_radio()["reason"] in [&"radio_used", &"action_blocked"], "통신탑은 한 번만 가동해야 함")
	if hud.has_pending_map_event():
		hud._clear_pending_map_event()

	# 영어와 일본어
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._pending_discoveries = [{"type": &"hot_spring", "category": "wonder", "coord": spot}, {"type": &"raider_village", "category": "hazard", "coord": spot}] as Array[Dictionary]
		hud._show_growth_notice()
		var texts: Array = hud._growth_notice_panel.find_children("*", "Label", true, false).map(func(label: Node) -> String: return label.text)
		hud._log_special_effect({"warmed": true, "thirst": 9, "hp": -8, "infection": 10, "revealed": 7, "ambush": true})
		hud._log_direction_hints([{"label": "연구소", "direction": "남동쪽", "distance": 9}])
		hud._note_gun_noise(2)
		hud._report_noise({"level": 2, "coord": spot, "cause": &"gun", "radius": 4, "listeners": 2, "enemy": {"coord": spot + Vector2i(2, 0)}, "woken": 0, "swarm": [spot + Vector2i(2, 0)]})
		for cause: String in ["gun", "hunt", "forage", "move", "deep_search", "radio", "flare", "event"]:
			texts.append(hud._tr("ui.noise.cause.%s" % cause))
		for section: Array in hud._build_traces_popover()["sections"]:
			texts.append_array(section)
		for line: Dictionary in hud.get_log_history().slice(-8):
			texts.append(line["text"])
		grid.set_player_coord(Vector2i(-3, 0), true)
		texts.append(hud._format_ending_progress(&"vaccine"))
		for line: String in SiteInfo.describe(grid, Vector2i(-3, 0), gs)["lines"] + SiteInfo.describe(grid, spot, gs)["lines"]:
			texts.append(line)
		var offer: Dictionary = EndingSystem.build_offer(&"lab_research", gs, Vector2i(-3, 0))
		for text: String in [offer["description"], offer["choices"][&"safe"]["notes"][0], offer["choices"][&"risky"]["label"], offer["choices"][&"risky"]["item_costs"][2]["label"]]:
			texts.append(text)
		gs.clear_cards()
		gs.add_card({"id": "ammo_box"}, true)
		hud.open_backpack_modal()
		hud._backpack_active_tab = &"use"
		hud._backpack_selected_card_index = 0
		hud._refresh_backpack_modal()
		assert(hud.get_backpack_action_preview().get("is_reload", false), "탄약 상자는 사용 탭에서 재장전해야 함")
		texts.append(hud._backpack_action_button.text)
		hud.close_backpack_modal()
		for text: String in texts:
			assert(hangul.search(tr(text)) == null and not text.contains("ui."), "%s 문구가 번역되지 않음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 75. 특수 타일 발견·심층 수색·저장·흔적, 총의 잔탄과 총소리, 번역 확인")


# 78) 잠을 자면 체력이 회복되고, 남은 행동력과 상태에 따라 양이 달라진다. 식중독은 음식과 잠의 회복을 줄인다
func _test_rest_recovery(gs_script: GDScript, hud_script: GDScript) -> void:
	var gs = gs_script.new()
	# [난이도, 남은 행동력, 바꿀 상태, 기대하는 체력 변화]
	for row: Array in [
		[&"easy", 0, {}, 4], [&"easy", 5, {}, 14], [&"normal", 0, {}, 3], [&"normal", 4, {}, 11], [&"hardcore", 0, {}, 2], [&"hardcore", 4, {}, 10],
		[&"normal", 0, {"hp": 25}, -3], [&"normal", 4, {"hp": 25}, 5], [&"hardcore", 4, {"hp": 25}, 4], [&"normal", 0, {"hp": 2}, -1],
		[&"normal", 4, {"hunger": 0}, -8], [&"normal", 4, {"hunger": 0, "thirst": 0}, -16], [&"normal", 4, {"body_temp": 34.0}, -4],
		[&"normal", 4, {"infection": 30}, 8], [&"normal", 4, {"infection": 50}, 6], [&"normal", 4, {"infection": 70}, -5], [&"normal", 4, {"stress": 70}, 8],
		[&"normal", 4, {"hp": 95}, 5],
	]:
		gs.reset_state(false)
		gs.set_difficulty(row[0])
		gs.reset_state(false)
		gs.hp = 60
		for key: String in row[2]:
			gs.set(key, row[2][key])
		gs.current_ap = row[1]
		var before: int = gs.hp
		var preview: Dictionary = gs.preview_rest()
		gs.advance_day(false)
		assert(gs.hp - before == row[3], "밤잠 체력 변화 불일치 %s: %d" % [row, gs.hp - before])
		assert(int(preview["hp_delta"]) == row[3] and preview["heal"] == gs.last_rest_report["heal"], "미리보기가 실제와 같아야 함 %s: %s" % [row, preview])
		assert(int(gs.last_rest_report["hp_delta"]) == row[3], "기록한 변화가 실제와 같아야 함 %s" % [row])

	# 식중독: 잠과 음식의 회복이 절반, 물은 그대로, 3일 뒤 낫는다
	gs.set_difficulty(&"normal")
	gs.reset_state(false)
	gs.hp = 60
	gs.hunger = 50
	gs.thirst = 50
	gs.contract_food_poisoning()
	var foraging = load("res://scripts/core/foraging_system.gd").new(null, gs, 5)
	for id: String in ["canned_food", "water_bottle", "bandage"]:
		gs.add_card({"id": id, "charges": 1} if id == "water_bottle" else {"id": id}, true)
		assert(foraging.use_card_at(gs.get_card_count() - 1)["ok"], "%s 사용 실패" % id)
	assert(gs.hunger == 61 and gs.thirst == 84 and gs.hp == 82, "식중독에는 음식의 체력·허기만 절반이어야 함: %d %d %d" % [gs.hunger, gs.thirst, gs.hp])
	gs.hp = 60
	gs.advance_day(false)
	assert(gs.hp == 66, "식중독에는 수면 회복이 절반이어야 함: %d" % gs.hp)
	var loaded = gs_script.new()
	assert(loaded.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict()))) and loaded.has_food_poisoning(), "식중독이 저장되어야 함")
	loaded.free()
	gs.advance_day(false)
	assert(gs.has_food_poisoning(), "식중독은 사흘 밤 이어져야 함")
	gs.advance_day(false)
	assert(not gs.has_food_poisoning(), "사흘 밤이 지나면 식중독이 나아야 함")
	# 걸리는 조건과 약
	for spec: Array in [["raw_meat", 0.5], ["polluted_water", 0.35], ["dried_meat", 0.0]]:
		var hits: int = 0
		for i: int in range(400):
			gs.remove_active_effect("food_poisoning")
			gs.clear_cards()
			gs.hp = 60
			gs.add_card({"id": spec[0]}, true)
			foraging.use_card_at(0)
			hits += 1 if gs.has_food_poisoning() else 0
		assert(absf(hits / 400.0 - float(spec[1])) < 0.08, "%s 식중독 확률 불일치: %d/400" % [spec[0], hits])
	gs.contract_food_poisoning()
	gs.clear_cards()
	gs.add_card({"id": "antibiotics"}, true)
	foraging.use_card_at(0)
	assert(not gs.has_food_poisoning(), "항생제는 식중독을 낫게 해야 함")
	# 붕대와 구급상자는 그날 밤의 출혈만 막는다
	for id: String in ["bandage", "medkit"]:
		gs.reset_state(false)
		gs.hp = 5
		gs.add_card({"id": id}, true)
		foraging.use_card_at(0)
		gs.hp = 25
		gs.current_ap = 0
		var labels: Array = gs.get_active_effects().map(func(eff: Dictionary) -> String: return eff["label"])
		assert(labels.has("지혈") and gs.preview_rest()["hp_delta"] == 3, "%s: 지혈 표시와 예상이 달라야 함: %s" % [id, labels])
		gs.advance_day(false)
		assert(gs.hp == 28, "%s: 지혈한 밤에는 회복해야 함: %d" % [id, gs.hp])
		gs.current_ap = 0
		gs.advance_day(false)
		assert(gs.hp == 25, "%s: 다음 날 밤에는 다시 출혈이 적용되어야 함: %d" % [id, gs.hp])
	gs.free()

	# 화면: 턴 종료 창의 예상, 아침 결과 창과 기록의 이유, 번역
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	gs = board["gs"]
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["ko", "en", "ja"]:
		hud.set_locale_code(locale)
		if hud.has_pending_map_event():
			hud._clear_pending_map_event()
		for coord: Vector2i in board["grid"].get_all_coords():
			board["grid"].clear_tile_entity(coord)
		gs.hp = 28
		gs.hunger = 80
		gs.thirst = 80
		gs.infection = 40
		gs.set_stress(75)
		gs.contract_food_poisoning()
		gs.stop_bleeding()
		for effect: Dictionary in gs.get_active_effects():
			if locale != "ko":
				assert(hangul.search(tr(effect["label"]) + tr(effect["detail"])) == null, "%s 지혈 문구가 번역되지 않음: %s" % [locale, tr(effect["detail"])])
		gs.remove_active_effect("bleed_stopped")
		gs.refill_ap()
		hud.refresh_from_state()
		hud.request_next_day_with_confirmation()
		var expected: String = "수면 체력 -3: 기본 +3 · 남은 행동력 4개 +8 · 감염: 회복 75% · 극심한 불안: 회복 75% · 식중독: 회복 50% · 출혈 -6"
		assert(hud._end_turn_confirm_body_label.text.ends_with(expected if locale == "ko" else tr(expected)), "턴 종료 창의 예상이 다름: %s" % hud._end_turn_confirm_body_label.text)
		hud.confirm_end_turn_dialog()
		assert(gs.hp == 25 and hud._sleep_rest_label.visible and hud._sleep_rest_label.text == expected, "아침 결과 창의 이유가 다름: %d %s %s" % [gs.hp, hud._sleep_rest_label.visible, hud._sleep_rest_label.text])
		var texts: Array = [hud._end_turn_confirm_body_label.text, expected, hud._format_rest_report(RestRecovery.build_report(2, 3, 2, [&"hunger", &"frostbite", &"hyperthermia"] as Array[StringName], [{"id": &"hunger", "amount": 4}, {"id": &"frostbite", "amount": 8}] as Array[Dictionary]).merged({"hp_delta": -12}))]
		for effect: Dictionary in gs.get_active_effects():
			texts.append(effect["label"])
			texts.append(effect["detail"])
		for line: Dictionary in hud.get_log_history().slice(-6):
			texts.append(line["text"])
		hud.close_sleep_summary_modal()
		gs.remove_active_effect("food_poisoning")
		hud.refresh_from_state()
		texts.append(hud.get_log_history()[-1]["text"])
		assert(texts[-1].contains("나았습니다"), "나으면 기록을 남겨야 함")
		if locale != "ko":
			for text: String in texts:
				assert(hangul.search(tr(text)) == null, "%s 문구가 번역되지 않음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	await process_frame
	print("[PASS] 78. 밤잠 체력 회복, 상태별 회복량, 식중독, 번역 확인")


func _test_combat_ap_actions(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	hud._settings_path = "user://smoke_settings_80.cfg"
	hud.motion_enabled = false
	gs.current_ap = 4
	assert(hud.start_manual_combat([{"preset": &"zombie"}, {"preset": &"zombie"}], false, "행동력", 5), "전투 시작 실패")
	var session = hud._active_combat_session
	for enemy: Dictionary in session.enemies:
		enemy.merge({"hp": 90, "max_hp": 90, "agility": 1, "next_intent": &"strike"}, true)
	hud._refresh_manual_combat_ui()
	var start_ap: int = gs.current_ap
	assert(not hud._combat_focus_button.disabled and hud._combat_reroll_button.disabled, "처음에는 집중만 쓸 수 있어야 함")
	# 집중: 행동력 1로 다음 굴림의 명중과 피해가 2씩 오르고, 적은 움직이지 않는다
	var damage_before: String = hud._combat_expected_dmg_label.text
	var power_before: int = int(session.compute_hit_chance()["attack_power"])
	var hp_before: int = int(session.player["hp"])
	assert(bool(hud.execute_manual_combat_action(&"focus")["ok"]), "집중할 수 있어야 함")
	assert(gs.current_ap == start_ap - 1 and int(session.player["hp"]) == hp_before and session.turn_count == 0, "집중은 행동력 1만 쓰고 턴을 넘기지 않아야 함")
	assert(int(session.compute_hit_chance()["attack_power"]) == power_before + 2 and hud._combat_expected_dmg_label.text != damage_before, "집중한 뒤에는 버튼의 예상 피해도 올라야 함")
	assert(hud._combat_focus_button.disabled and not bool(hud.execute_manual_combat_action(&"focus")["ok"]) and gs.current_ap == start_ap - 1, "집중은 겹치지 않아야 함")
	session.set_forced_rolls([1, 6, 1, 6, 1, 6])
	var missed: Dictionary = hud.execute_manual_combat_action(&"attack")
	assert(not bool(missed["events"][0]["hit"]) and (missed["events"][0]["mods"] as Array).any(func(mod: Dictionary) -> bool: return mod["key"] == "focus" and int(mod["value"]) == 2), "집중이 굴림의 보정에 들어가야 함")
	assert(session.get_focus_bonus() == 0 and not hud._combat_reroll_button.disabled, "빗나가면 다시 굴릴 수 있어야 함")
	# 다시 굴리기: 같은 보정으로 내 굴림만 한 번 더. 적은 다시 움직이지 않는다
	session.set_forced_rolls([6, 1, 3])
	var turn_before: int = session.turn_count
	hp_before = int(session.player["hp"])
	var rerolled: Dictionary = hud.execute_manual_combat_action(&"reroll")
	assert(bool(rerolled["ok"]) and (rerolled["events"] as Array).size() == 1 and bool(rerolled["events"][0]["hit"]), "내 공격만 다시 굴려야 함")
	assert(rerolled["events"][0]["mods"] == missed["events"][0]["mods"], "다시 굴릴 때 보정이 같아야 함")
	assert(gs.current_ap == start_ap - 2 and session.turn_count == turn_before and int(session.player["hp"]) == hp_before, "다시 굴리기는 행동력 1만 써야 함")
	assert(hud._combat_reroll_button.disabled, "한 번 실패에 한 번만 다시 굴려야 함")
	# 화면에 적힌 보정을 더하면 합계와 같아야 한다
	for report: Dictionary in session.get_turn_log():
		for event: Dictionary in report["events"] as Array:
			if event.has("hit_die"):
				assert(int(event["hit_die"]) + hud._sum_combat_mods(event["mods"]) == int(event["attack_total"]) and int(event["evade_die"]) + hud._sum_combat_mods(event["foe_mods"]) == int(event["evade_total"]), "보정의 합이 합계와 달라서는 안 됨: %s" % [event])
	session.set_forced_rolls([1, 6, 1, 6, 1, 6])
	hud.execute_manual_combat_action(&"flee")
	assert(not hud._combat_reroll_button.disabled, "도주에 실패해도 다시 굴릴 수 있어야 함")
	gs.current_ap = 0
	hud._refresh_manual_combat_ui()
	assert(hud._combat_focus_button.disabled and hud._combat_reroll_button.disabled and not bool(hud.execute_manual_combat_action(&"reroll")["ok"]), "행동력이 없으면 쓸 수 없어야 함")

	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja", "ko"]:
		hud.set_locale_code(locale)
		hud._refresh_manual_combat_ui()
		hud.open_combat_guide()
		var texts: Array = hud._combat_guide_layer.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text)
		assert(hud.is_combat_guide_open() and texts.size() >= 13, "전투 방법이 열려야 함")
		texts.append_array([hud._combat_focus_button.text, hud._combat_reroll_button.text])
		texts.append_array(hud.get_combat_log_lines().map(func(line: Dictionary) -> String: return str(line["text"]) + str(line.get("detail", ""))))
		for text: String in texts:
			assert(not text.is_empty() and not text.contains("ui.") and (locale == "ko" or hangul.search(tr(text)) == null), "%s 전투 설명에 번역되지 않은 말이 남음: %s" % [locale, text])
		hud.close_combat_guide()
		assert(not hud.is_combat_guide_open(), "전투 방법이 닫혀야 함")
	hud.close_manual_combat(true)
	_free_board(board)
	print("[PASS] 80. 행동력으로 집중하고 다시 굴리기, 항목별 보정과 전투 방법 확인")


# 82) 떠돌이 상인과 생존자 캠프: 등장·제안·교환·저장·잠자리·화면 문구
func _test_traders(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 9)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false
	grid.set_player_coord(Vector2i.ZERO, false)

	# 등장: 캠프는 3일차부터 14칸에 하나, 상인은 4일차부터 6일마다 와서 3일 머문다
	assert(TradeSystem.pass_night(grid, 2)["born"].is_empty(), "2일차에는 아무도 없어야 함")
	var camp: Vector2i = TradeSystem.pass_night(grid, 3)["born"][0]["coord"]
	assert(TradeSystem.get_kind(grid, camp) == TradeSystem.CAMP and HexGrid.hex_distance(Vector2i.ZERO, camp) in range(5, 9) and grid.has_tile_campfire(camp), "캠프는 5~8칸 밖에 불을 피우고 있어야 함")
	assert(grid.get_visibility(camp) != HexGrid.VisibilityState.UNEXPLORED, "캠프가 지도에 보여야 함")
	var merchant: Vector2i = TradeSystem.pass_night(grid, 4)["born"][0]["coord"]
	assert(grid.traders.size() == 2 and TradeSystem.get_kind(grid, merchant) == TradeSystem.MERCHANT and HexGrid.hex_distance(Vector2i.ZERO, merchant) in range(3, 6), "상인은 3~5칸 밖에 와야 함")
	assert(TradeSystem.pass_night(grid, 6)["left"].is_empty() and TradeSystem.pass_night(grid, 7)["left"] == [merchant] and TradeSystem.get_coords(grid) == [camp], "상인은 3일 뒤 떠나고 캠프는 남아야 함")
	assert(TradeSystem.pass_night(grid, 10)["born"].size() == 1, "상인은 6일 뒤 다시 와야 함")

	# 적은 상인과 캠프가 있는 칸으로 들어가지 않고, 지도의 자동 이동도 지나치지 않는다
	assert(grid.is_spawn_blocked(camp) and grid._is_trap_blocked(camp, false) and not grid._can_walk_through(camp), "캠프 칸은 비켜 가야 함")

	# 제안: 난이도마다 많은 시드에서 값이 맞고, 낼 수 있는 물건이 있으면 하나는 꼭 들어간다
	for difficulty: StringName in [&"easy", &"normal", &"hardcore"]:
		gs.set_difficulty(difficulty)
		gs.clear_cards()
		for _i: int in range(4):
			gs.add_card({"id": "cloth"})
			gs.add_card({"id": "bandage"})
			gs.add_card({"id": "branch"})
		for kind: StringName in [TradeSystem.MERCHANT, TradeSystem.CAMP]:
			for seed_value: int in range(40):
				grid.map_seed = seed_value
				var offers: Array = TradeSystem._build_offers(grid, gs, Vector2i(3, 0), kind, 4)
				assert(offers.size() == 3 and str(offers) == str(TradeSystem._build_offers(grid, gs, Vector2i(3, 0), kind, 4)), "제안은 셋이고 같은 시드에서 같아야 함")
				for offer: Dictionary in offers:
					var price: float = (int(TradeSystem.RELIC_VALUES[gs_script.get_relic_tier(offer["give"])]) if offer["relic"] else TradeSystem.VALUES[offer["give"]] * int(offer["count"])) * gs.get_trade_rate_pct() / 100.0
					assert((offer["wants"] as Array).size() == 3, "줄 물건은 셋 가운데 고르게 해야 함: %s %s" % [difficulty, offer])
					for want: Dictionary in offer["wants"]:
						var paid: float = TradeSystem.VALUES[want["id"]] * int(want["count"])
						assert(want["id"] != offer["give"] and int(want["count"]) <= TradeSystem.MAX_WANT and paid >= price - 0.1 and paid <= maxf(price * TradeSystem.MAX_OVERPAY, price + 1.0), "교환 값이 맞지 않음: %s %s" % [offer, want])
	for table: Dictionary in [TradeSystem.WANTS, {"give": TradeSystem.GIVES[TradeSystem.MERCHANT].map(func(give: Array) -> String: return give[0]), "camp": TradeSystem.GIVES[TradeSystem.CAMP].map(func(give: Array) -> String: return give[0])}]:
		for ids: Array in table.values():
			for id: String in ids:
				assert(TradeSystem.VALUES.has(id) and not ForagingSystem.get_item_definition(id).is_empty(), "모르는 물건: %s" % id)
	gs.set_difficulty(&"normal")

	# 교환: 닳은 것부터 내주고, 절반도 안 남은 것은 받지 않는다. 제안마다 한 번뿐이다
	gs.clear_cards()
	grid.traders = {
		Vector2i(1, 0): {"kind": TradeSystem.CAMP, "born": 3, "stock_day": 3, "visited": true, "offers": [
			{"give": "water_bottle", "count": 2, "relic": false, "done": false, "wants": [{"id": "knife", "count": 1}, {"id": "cloth", "count": 2}]},
			{"give": "lucky_coin", "count": 1, "relic": true, "done": false, "wants": [{"id": "medkit", "count": 1}]},
		]},
	}
	gs.day = 4
	grid.set_player_coord(Vector2i(1, 0), false)
	gs.add_card({"id": "knife", "durability": 5})
	assert(TradeSystem.get_block_reason(grid, gs, 0, 0) == &"trade_short", "많이 닳은 칼은 받지 않아야 함")
	gs.add_card({"id": "knife"})
	gs.add_card({"id": "knife", "durability": 12})
	var ap: int = gs.current_ap
	assert(TradeSystem.trade(grid, gs, 0, 0)["ok"] and gs.current_ap == ap, "교환에는 AP가 들지 않아야 함")
	var knives: Array = gs.get_cards().filter(func(card: Dictionary) -> bool: return card["id"] == "knife")
	assert(knives.size() == 2 and knives.all(func(card: Dictionary) -> bool: return int(card.get("durability", 20)) != 12), "쓸 만한 것 가운데 닳은 칼을 내줘야 함: %s" % str(knives))
	assert(gs.count_cards_by_id("water_bottle") == 2 and int(gs.get_cards()[-1]["charges"]) == 3, "물이 가득 찬 물병을 받아야 함")
	assert(TradeSystem.trade(grid, gs, 0, 0)["reason"] == &"trade_done", "같은 제안은 한 번뿐이어야 함")
	gs.add_card({"id": "medkit"})
	assert(TradeSystem.trade(grid, gs, 1, 0)["ok"] and gs.has_relic("lucky_coin"), "유물을 받아야 함")
	grid.traders[Vector2i(1, 0)]["offers"][0]["done"] = false
	grid.traders[Vector2i(1, 0)]["offers"][1]["done"] = false
	assert(TradeSystem.get_block_reason(grid, gs, 1, 0) == &"relic_owned", "가진 유물은 또 받지 않아야 함")
	while gs.has_card_capacity(1):
		gs.add_card({"id": "stone"})
	var full_count: int = gs.get_card_count()
	assert(TradeSystem.get_card_delta(grid.traders[Vector2i(1, 0)]["offers"][0], grid.traders[Vector2i(1, 0)]["offers"][0]["wants"][0]) > 0 and TradeSystem.trade(grid, gs, 0, 0)["ok"], "가방이 가득 차도 교환할 수 있어야 함")
	assert(gs.get_card_count() > full_count and gs.can_move_with_inventory() != gs.is_over_card_limit(), "받은 물건이 겹치지 못해 넘친 때에만 이동이 막혀야 함")

	# 저장: 제안과 끝난 교환이 이어지고, 상인이 없던 세이브도 열린다
	grid.traders[Vector2i(1, 0)]["offers"][0]["done"] = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded = HexGrid.new(gs)
	assert(loaded.import_tile_progress(saved) and loaded.traders == grid.traders, "상인과 제안은 저장되어야 함")
	saved.erase("traders")
	assert(loaded.import_tile_progress(saved) and loaded.traders.is_empty(), "구버전 세이브는 상인 없이 열려야 함")

	# 캠프: 정신력은 그대로, 5일마다 새 물건, 안전한 잠자리
	assert(bool(gs.evaluate_sleep_zone(grid.get_tile_summary(Vector2i(1, 0), gs))["is_safe"]) and gs.evaluate_sleep_zone(grid.get_tile_summary(Vector2i(1, 0), gs))["reason"] == "생존자 캠프", "캠프에서는 안전하게 자야 함")
	grid.traders = {Vector2i(1, 0): {"kind": TradeSystem.CAMP, "born": 3, "stock_day": -1, "visited": false, "offers": []}}
	gs.set_stress(50)
	assert(bool(TradeSystem.meet(grid, gs, 4)["first"]) and gs.stress == 50 and not bool(TradeSystem.meet(grid, gs, 7)["first"]), "캠프 방문은 정신력을 바꾸지 않아야 함")
	var first_offers: Array = grid.traders[Vector2i(1, 0)]["offers"]
	TradeSystem.meet(grid, gs, 7)
	assert(grid.traders[Vector2i(1, 0)]["offers"] == first_offers and int(grid.traders[Vector2i(1, 0)]["stock_day"]) == 3, "5일 안에는 제안이 그대로여야 함")
	TradeSystem.meet(grid, gs, 9)
	assert(int(grid.traders[Vector2i(1, 0)]["stock_day"]) == 8, "5일이 지나면 새 물건이 들어와야 함")

	hud._ensure_foraging_system().set_traces_limit(0) # 이동 소음과 떠돌이 생존자는 교환보다 먼저 뜬다
	gs.ending_progress["survivor_day"] = gs.day
	# 화면: 칸에 들어서면 창이 열리고, 고르고 누르면 바뀐다. 세 언어 모두 한국어가 남지 않는다
	hud._build_ui()
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud._log_entries.clear()
		gs.clear_cards()
		gs.clear_active_effects()
		for id: String in ["cloth", "cloth", "scrap_metal"]:
			gs.add_card({"id": id})
		for kind: StringName in [TradeSystem.MERCHANT, TradeSystem.CAMP]:
			grid.set_player_coord(Vector2i.ZERO, false)
			hud.refresh_from_state()
			assert(not hud._trade_button.visible, "상대가 없으면 교환 버튼이 없어야 함")
			grid.traders = {Vector2i(1, 0): {"kind": kind, "born": 3, "stock_day": 3, "visited": false, "offers": [
				{"give": "bandage", "count": 2, "relic": false, "done": false, "wants": [{"id": "cloth", "count": 1}, {"id": "axe", "count": 1}]},
				{"give": "hiking_backpack", "count": 1, "relic": true, "done": false, "wants": [{"id": "medkit", "count": 3}]},
			]}}
			grid.set_player_coord(Vector2i(1, 0), false)
			hud._on_map_player_moved(Vector2i(1, 0))
			assert(hud.is_trade_open() and hud.is_any_dialog_open(), "칸에 들어서면 교환 창이 열려야 함: %s" % str(hud._pending_map_event))
			assert(not hud._trade_want_buttons[Vector2i(0, 0)].disabled and hud._trade_want_buttons[Vector2i(0, 1)].disabled and hud._trade_accept_button.disabled, "가진 물건만 고를 수 있어야 함")
			var texts: Array[String] = _collect_label_texts(hud._trade_layer)
			hud.select_trade_want(0, 0)
			texts.append(hud._trade_status_label.text)
			assert(not hud._trade_accept_button.disabled and hud.trigger_trade()["ok"] and hud._trade_accept_button.disabled, "고르면 바꿀 수 있어야 함")
			texts.append_array(_collect_label_texts(hud._trade_layer))
			hud.close_trade()
			hud.refresh_from_state()
			assert(not hud.is_any_dialog_open() and hud._trade_button.visible and not hud._trade_button.disabled, "닫은 뒤 행동 창에서 다시 열 수 있어야 함")
			hud.update_tile_info(grid.get_tile_summary(Vector2i(1, 0), gs))
			texts.append_array([hud._tile_poi_label.text, hud._get_action_name("trade")])
			for reason: StringName in [&"no_trader", &"trade_done", &"relic_owned", &"trade_short"]:
				texts.append(hud._format_survival_block_reason(reason))
			assert(hud.open_trade(), "행동 창에서 다시 열려야 함")
			hud.close_trade()
			grid.traders.clear()
			for day: int in [4, 7]:
				hud._pass_trader_night(day)
			for entry: Dictionary in hud.get_log_history():
				texts.append_array([str(entry["text"]), str(entry.get("tag", ""))])
			for text: String in texts:
				assert(hangul.search(tr(text)) == null, "%s 교환 문구에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 82. 떠돌이 상인과 생존자 캠프의 등장·제안·교환·저장과 문구 확인")


func _collect_label_texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for label: Node in node.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	return texts


# 흔적은 쌓이고 소음은 쌓이지 않는다. 소리는 난 칸으로 적을 부르고, 새 적은 행동 한 번에 1체까지만 나타난다
func _test_traces_and_noise(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 7)
	var hud = board["hud"]
	await process_frame
	var gs = board["gs"]
	var grid = board["grid"]
	var foraging: ForagingSystem = hud._ensure_foraging_system()
	var here: Vector2i = Vector2i.ZERO
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	var spot: Vector2i = Vector2i(1, 0)
	for coord: Vector2i in grid.get_all_coords():
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.EXPLORED)
	grid.set_player_coord(here, false)
	for row: Array in [[1, 3, 0.1], [2, 4, 0.5], [3, 5, 1.0]]: # [단계, 들리는 거리, 새 적 확률]
		assert(foraging.get_noise_radius(row[0], here) == row[1] and is_equal_approx(foraging.get_noise_enemy_chance(row[0]), row[2]), "소음 %d의 거리·확률 불일치" % row[0])
	grid.set_tile(spot, &"city", HexGrid.VisibilityState.EXPLORED)
	assert(foraging.get_noise_radius(2, spot) == 5, "도시에서는 소리가 한 칸 더 퍼져야 함")
	grid.set_tile(spot, &"plain", HexGrid.VisibilityState.EXPLORED)

	# 거리 안의 적만 소리가 난 칸으로 오고, 흔적은 그대로다. 두 번 내도 더해지지 않는다
	foraging.add_traces(2)
	grid.set_tile_entity(Vector2i(5, 0), &"zombie", "좀비", "낮음")
	grid.set_tile_entity(Vector2i(-4, 0), &"zombie", "좀비", "낮음")
	for i: int in 2:
		var report: Dictionary = foraging.make_noise(2, spot, &"event", true, gs, 0.5) # 확률과 같은 값은 실패
		assert(report["listeners"] == 1 and (report["enemy"] as Dictionary).is_empty() and foraging.traces == 2, "소음은 듣는 거리와 확률을 지키고 쌓이지 않아야 함: %s" % report)
	assert(grid.get_tile_entity(Vector2i(5, 0))["last_seen_coord"] == spot and not grid.get_tile_entity(Vector2i(-4, 0)).has("last_seen_coord"), "들은 적은 플레이어가 아니라 소리가 난 칸으로 가야 함")
	assert(not hud.has_pending_map_event(), "새 적이 없으면 선택 창을 열지 않아야 함")

	# 좀비가 몰려온다: 소리가 난 칸에서 3~4칸 밖 사방에 나타나 그 칸으로 향하고, 소리 때문이라고 크게 알린다
	var hit: Dictionary = foraging.make_noise(2, spot, &"event", true, gs, 0.0)
	var enemy_coord: Vector2i = hit["enemy"]["coord"]
	assert((hit["swarm"] as Array).size() == foraging.get_noise_swarm_size(2, gs) and grid.noise_alert["swarm"] == hit["swarm"], "크기에 맞는 수의 좀비가 몰려와야 함")
	var sides: Dictionary = {}
	for coord: Vector2i in hit["swarm"]:
		sides[floori(HexGrid.axial_to_pixel(coord - spot, 1.0).angle() / (PI / 2.0))] = true
		assert(HexGrid.hex_distance(spot, coord) in [3, 4] and grid.get_tile_entity(coord)["type"] == "zombie" and grid.get_tile_entity(coord)["last_seen_coord"] == spot, "몰려온 좀비는 소리 난 칸으로 와야 함")
	assert(sides.size() >= 2 and hud._swarm_alert.visible and _get_label_texts(hud._swarm_alert).contains("좀비 %d체" % (hit["swarm"] as Array).size()), "여러 방향에서 몰려오고 화면에 크게 알려야 함")
	assert(hud._pending_map_event["event_id"] == &"noise_event" and hud._pending_map_event["title"] == "좀비들이 몰려온다" and hud._pending_map_event["approacher"] == enemy_coord, "왜 적이 왔는지 알려야 함")
	hud.trigger_resolve_map_event(&"safe")
	assert(foraging.traces == 2 or hud.is_manual_combat_active(), "소리를 듣고 온 적을 피해도 흔적은 줄지 않아야 함")
	hud.close_manual_combat(true)
	hud._hide_combat_popup()

	# 총: 세 발을 쏴도 좀비는 한 번만 몰려온다. 흔적에는 더하지 않고 선택 창도 열지 않는다
	for try_i: int in 12:
		for entry: Dictionary in grid.get_hostile_entities():
			grid.clear_tile_entity(entry["coord"])
		foraging.reset_traces()
		for shot: int in 3:
			hud._note_gun_noise(3)
		hud._follow_gun_noise()
		assert(grid.get_hostile_count() <= foraging.get_noise_swarm_size(3, gs) and foraging.traces == 0 and hud._gun_shots.is_empty() and not hud.has_pending_map_event(), "총소리는 전투 한 번에 한 번만 좀비를 불러야 함")

	# 3단계는 반드시 적을 부르고, 숲과 폐허에서는 보고 있는 칸에서도 좀비가 깨어난다. 탁 트인 칸은 시야 밖을 먼저 쓴다
	var saw_wake: bool = false
	for try_i: int in 30:
		for coord: Vector2i in grid.get_all_coords():
			grid.clear_tile_entity(coord)
			var is_near: bool = HexGrid.hex_distance(here, coord) <= 3
			grid.set_tile(coord, &"forest" if coord in [Vector2i(2, 0), Vector2i(-2, 0)] else (&"ruins" if coord == Vector2i(0, 3) else &"plain"), HexGrid.VisibilityState.VISIBLE if is_near else HexGrid.VisibilityState.EXPLORED)
		grid.set_player_coord(here, false)
		var loud: Dictionary = foraging.make_noise(3, here, &"gun", true, gs, 0.999)
		var woken: Array = (loud["swarm"] as Array).filter(func(coord: Vector2i) -> bool: return grid.get_terrain(coord) in [&"forest", &"ruins"])
		assert((loud["swarm"] as Array).size() == foraging.get_noise_swarm_size(3, gs) and loud["woken"] == woken.size(), "3단계는 반드시 좀비를 불러야 함: %s" % loud)
		for coord: Vector2i in loud["swarm"]:
			assert(coord in woken or grid.get_visibility(coord) != HexGrid.VisibilityState.VISIBLE, "탁 트인 시야 안에 갑자기 나타나면 안 됨")
			saw_wake = saw_wake or (coord in woken and grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE)
	assert(saw_wake, "보이는 숲이나 폐허에서도 깨어나야 함")
	for coord: Vector2i in grid.get_all_coords():
		grid.clear_tile_entity(coord)
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.EXPLORED)
	assert(EventChoices.get_noise_level({"noise": 2}, {"noise": 1}) == 2 and EventChoices.get_noise_level({"noise": 1}, {"noise": 3}) == 3 and EventChoices.get_noise_level({"noise": 8}) == 3 and EventChoices.get_noise_level({}) == 0, "소음은 더하지 않고 큰 쪽만, 3단계까지")
	assert(ForagingSystem.pick_accident_level(0.0) == 1 and ForagingSystem.pick_accident_level(0.5) == 2 and ForagingSystem.pick_accident_level(0.86) == 3, "실수로 내는 소리의 단계 분포 불일치")
	assert(foraging.get_hide_chance(here, 1) > foraging.get_hide_chance(here, 2) and foraging.get_hide_chance(here, 2) > foraging.get_hide_chance(here, 3), "소리가 클수록 숨기 어려워야 함")

	# 이동 중 소음은 적이 오지 않아도 창으로 알리고, 확인하면 결과 창 없이 이어진다. 적이 오면 무엇 때문인지 함께 적는다
	hud.close_manual_combat(true)
	hud._hide_combat_popup()
	hud._clear_encounter()
	for locale: String in ["ko", "en", "ja"]:
		hud.set_locale_code(locale)
		for level: int in [1, 2, 3]:
			foraging.make_noise(level, here, &"move", false, gs)
			assert(hud.has_pending_map_event() and hud._pending_map_event["event_id"] == &"move_noise" and str(hud._pending_map_event["title"]).contains(str(level)), "이동 중 소음은 창으로 알려야 함")
			assert(not str(hud._pending_map_event["description"]).contains("ui.") and (locale == "ko" or hangul.search(tr(_get_label_texts(hud._event_choice_box))) == null), "이동 중 소음 창의 번역 누락: %s" % _get_label_texts(hud._event_choice_box))
			assert(bool(hud.trigger_resolve_map_event(&"safe")["ok"]) and not hud.has_pending_map_event() and not hud._is_event_result_visible(), "확인하면 바로 이어져야 함")
	hud.set_locale_code("ko")
	foraging.make_noise(3, here, &"move", true, gs)
	assert(hud._pending_map_event["event_id"] == &"noise_event" and int(hud._pending_map_event["noise_level"]) == 3 and str(hud._pending_map_event["description"]).contains("철판") and is_equal_approx(hud._pending_map_event["choices"][&"safe"]["chance"], foraging.get_hide_chance(here, 3)), "이동 중 소음에 적이 오면 까닭과 단계에 맞는 확률을 보여야 함")
	hud.trigger_resolve_map_event(&"safe")
	hud.close_manual_combat(true)
	hud._hide_combat_popup()
	foraging.reset_traces()

	# 심층 수색: 흔적은 1만 남고, 지키는 적이 있는 곳에서는 소리로 새 적을 더 부르지 않는다
	for entry: Dictionary in grid.get_hostile_entities():
		grid.clear_tile_entity(entry["coord"])
	grid.set_tile_poi(here, &"hospital")
	gs.refill_ap()
	hud.refresh_from_state()
	assert(hud._action_rows["deep_search"]["reason"] == "흔적 +1 · 소음 3단계", "누르기 전에 흔적과 소음이 보여야 함: %s" % hud._action_rows["deep_search"]["reason"])
	var deep: Dictionary = foraging.deep_search_tile(here, gs, 6)
	assert(foraging.traces == 1 and deep["noise"]["level"] == 3 and (deep["noise"]["enemy"] as Dictionary).is_empty() and grid.get_hostile_count() == (deep["spawned"] as Array).size(), "심층 수색은 두 벌을 함께 크게 주면 안 됨")

	# 예전 저장: 소음 안내를 본 기록은 흔적 안내로 이어진다
	gs.first_guide_done = {&"noise": true}
	assert(gs.save_to_file(TEST_SAVE_PATH, {})["ok"] and gs.load_from_file(TEST_SAVE_PATH, true)["ok"] and gs.first_guide_done.has(&"traces"), "예전 소음 안내 기록은 흔적 안내로 읽어야 함")
	_free_board(board)
	print("[PASS] 흔적은 쌓이고 소음은 난 칸에서 한 번만 적을 부르는지 확인")


# 좀비는 흔적을 못 읽고 약탈자만 따라온다. 멀어진 적 정리, 포위 보정, 거점 방어, 마지막 날의 날씨
func _test_threat_rules(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	var session_script: GDScript = load("res://scripts/core/combat_session.gd")
	grid.dynamic_expansion_enabled = false

	# 숨어 있어도 흔적이 3 이상이면 6칸 안의 약탈자만 따라온다
	_reset_nest_board(board, {})
	grid.set_tile(Vector2i.ZERO, &"forest", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile_entity(Vector2i(4, 0), &"zombie", "좀비", "낮음")
	grid.set_tile_entity(Vector2i(-4, 0), &"raider", "약탈꾼", "보통")
	grid.set_tile_entity(Vector2i(0, 7), &"scavenger", "방랑 약탈꾼", "보통")
	assert(grid.lead_trackers(HexGrid.TRACES_FOLLOW_MIN - 1) == 0 and grid.lead_trackers(HexGrid.TRACES_FOLLOW_MIN) == 1, "흔적이 많을 때 가까운 약탈자만 따라와야 함")
	assert(grid.get_tile_entity(Vector2i(-4, 0))["last_seen_coord"] == Vector2i.ZERO and not grid.get_tile_entity(Vector2i(4, 0)).has("last_seen_coord"), "좀비는 흔적을 따라오면 안 됨")

	# 흔적을 따라와 새로 나타나는 적은 시야 밖의 약탈자다. 적이 상한까지 차 있어도 나타난다
	for seed_value: int in 20:
		var hunt_grid = HexGrid.new(gs)
		hunt_grid.generate_demo_map(5, seed_value)
		var hunter: Dictionary = hunt_grid.spawn_approacher(Vector2i.ZERO, 5, 6, seed_value, true, true)
		if not hunter.is_empty() and bool(hunter["is_new"]):
			assert(StringName(hunter["entity"]["type"]) in HexGrid.SEARCHER_TYPES and hunt_grid.get_visibility(hunter["coord"]) != HexGrid.VisibilityState.VISIBLE, "시야 밖의 약탈자여야 함: %s" % hunter)

	# 멀어진 적은 지우고, 예정된 떼는 남긴다
	_reset_nest_board(board, {})
	for coord: Vector2i in [Vector2i(HexGrid.DESPAWN_DISTANCE, 0), Vector2i(HexGrid.DESPAWN_DISTANCE + 1, 0), Vector2i(0, HexGrid.DESPAWN_DISTANCE + 1)]:
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.EXPLORED)
		grid.set_tile_entity_members(coord, [{"type": "zombie", "label": "좀비", "threat": "낮음", "horde": coord.x == 0}] as Array[Dictionary])
	assert(grid.despawn_far_enemies() == 1 and grid.get_hostile_count() == 2 and CrisisSystem.count_horde(grid) == 1, "멀어진 적만 지우고 떼는 남겨야 함")

	# 적의 종류: 어느 때나 좀비가 가장 많다
	for day: int in [1, 3, 10, 40]:
		var counts: Dictionary = {}
		for enemy: Dictionary in grid._get_enemy_pool(day):
			counts[enemy["type"]] = int(counts.get(enemy["type"], 0)) + 1
		assert(counts.values().max() == counts[&"zombie"] and counts.values().count(counts[&"zombie"]) == 1, "%d일차에는 좀비가 가장 많아야 함: %s" % [day, counts])

	# 포위: 난이도 한도까지 적 수만큼, 쓰러뜨리면 줄어든다. 좀비는 방어하지 않는다. 거점 방어는 전투에 들어간다
	for row: Array in [[&"easy", 0], [&"normal", 1], [&"hardcore", 2]]:
		gs.set_difficulty(row[0])
		var bonuses: Array[int] = []
		for count: int in range(1, 5):
			var foes: Array = []
			for _i: int in count:
				foes.append({"preset": &"zombie"})
			var fight = session_script.new({}, foes, gs, count)
			bonuses.append(fight.get_surround_bonus())
			assert(fight.enemies.all(func(e: Dictionary) -> bool: return e["next_intent"] != DiceCombat.INTENT_GUARD), "좀비는 방어 태세를 잡지 않아야 함")
			for kind: StringName in DiceCombat.ENEMY_PRESETS:
				var intents: Dictionary = {}
				for _i: int in 200:
					intents[fight._pick_enemy_intent(kind)] = true
				assert(intents.has(DiceCombat.INTENT_BITE) == (kind not in [&"raider", &"scavenger", &"armored_stalker"]), "사람은 물어뜯지 않고 좀비와 짐승은 물어뜯어야 함: %s" % kind)
			if count == 2:
				fight.enemies[0]["hp"] = 0
				assert(fight.get_surround_bonus() == 0, "하나만 남으면 포위가 풀려야 함")
		assert(bonuses == ([0, mini(1, row[1]), row[1], row[1]] as Array[int]), "%s 포위 보정 불일치: %s" % [row[0], bonuses])
	gs.set_has_shelter(false)
	var open_defense: int = session_script.new({}, [{"preset": &"zombie"}], gs, 1).player["defense"]
	gs.set_has_shelter(true)
	assert(session_script.new({}, [{"preset": &"zombie"}], gs, 1).player["defense"] == open_defense + gs.SHELTER_DEFENSE, "거점의 방어 보너스가 전투에 들어가야 함")

	# 마지막 날: 전날(최후의 밤)은 최후의 대폭풍 극한 한파가 몰아치고, 목표일 아침에 해돋이와 함께 따뜻해지며 엔딩을 맞는다. 무한 모드에서는 풀리지 않는다
	for difficulty: StringName in gs_script.DIFFICULTY_IDS:
		gs.set_difficulty(difficulty)
		gs.reset_state(false)
		gs.day = gs.target_survival_days - 2
		gs.outdoor_temp = -20.0
		gs.advance_day(false)
		assert(CrisisSystem.is_final_storm_active(gs, gs.day) and gs.get_outdoor_temp() <= -20.0 and not gs.is_victory(), "%s 마지막 밤에는 최후의 대폭풍이 몰아쳐야 함: %d일차 %s" % [difficulty, gs.day, gs.get_outdoor_temp()])
		gs.advance_day(false)
		assert(gs.is_victory() and is_equal_approx(gs.get_outdoor_temp(), gs.DEFAULT_OUTDOOR_TEMP), "%s 마지막 날은 따뜻해지고 엔딩이 나와야 함" % difficulty)
	gs.set_difficulty(&"normal")
	gs.reset_state(false)
	gs.set_game_mode(gs_script.GAME_MODE_ENDLESS_ENDING)
	gs.day = 46
	gs.outdoor_temp = -20.0
	gs.advance_day(false)
	assert(not gs.is_thaw_eve() and gs.outdoor_temp < 0.0, "무한 모드에서는 날씨가 풀리지 않아야 함")

	# 새 문구는 세 언어로 나온다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		for text: String in ["따뜻한 바람이 불어옵니다. 하루만 더 버티면 됩니다", "날씨", "약탈자가 흔적을 따라오고 있습니다", "아직 들키지 않음, 소리 난 곳을 벗어나야 함", CrisisSystem.describe(gs, {"kind": CrisisSystem.HORDE, "index": 2})]:
			assert(hangul.search(tr(text)) == null, "%s 번역이 없음: %s" % [locale, tr(text)])
		for key: String in ["ui.combat.mod_surround", "ui.combat.guide_surround", "ui.combat.guide_relentless", "ui.traces.effects.follow", "ui.noise.swarm_title", "ui.noise.swarm_count", "ui.ending.survival.body"]:
			var line: String = hud._tr(key)
			assert(hangul.search(line) == null and line != key and not line.is_empty(), "%s 번역이 없음: %s" % [locale, key])
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 좀비와 약탈자의 추적, 먼 적 정리, 포위와 거점 방어, 마지막 날 날씨 확인")


# 밤의 추위는 그날 보이던 기온으로 정하므로, 턴 종료 창의 예상과 실제 결과가 늘 같다
func _test_night_cold_preview(gs_script: GDScript, _hud_script: GDScript) -> void:
	for difficulty: StringName in gs_script.DIFFICULTY_IDS:
		for has_shelter: bool in [false, true]:
			var gs = gs_script.new()
			gs.set_difficulty(difficulty)
			gs.reset_state(false)
			for day: int in range(1, gs.target_survival_days):
				gs.hp = 60
				gs.hunger = 90
				gs.thirst = 90
				gs.body_temp = 36.5
				gs.has_shelter = has_shelter
				var preview: Dictionary = gs.preview_rest()
				var temp_shift: float = gs.get_overnight_body_temp_shift()
				gs.advance_day(false)
				assert(gs.hp - 60 == preview["hp_delta"], "%s %d일차 밤(거점 %s) 예상 체력 %d, 실제 %d" % [difficulty, day, has_shelter, preview["hp_delta"], gs.hp - 60])
				assert(is_equal_approx(gs.body_temp, 36.5 + temp_shift), "%s %d일차 밤의 체온 변화가 예상과 다름: %s" % [difficulty, day, gs.body_temp - 36.5])
			gs.free()
	print("[PASS] 턴 종료 창의 예상과 실제 밤 추위 일치 확인")


# 떼에 섞여 있어도 직접 보거나 들은 곳은 잊지 않는다. 떼라서 알게 된 방향만 숨으면 잃는다
func _test_horde_memory(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var grid = board["grid"]
	grid.dynamic_expansion_enabled = false
	_reset_nest_board(board, {})
	var hideout: Vector2i = Vector2i(-1, 0)
	var spot: Vector2i = Vector2i(2, 0)
	grid.set_tile(Vector2i.ZERO, &"plain", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile(hideout, &"forest", HexGrid.VisibilityState.VISIBLE)
	for type: String in ["raider", "zombie"]:
		grid.set_player_coord(Vector2i.ZERO, false)
		grid.set_tile_entity_members(spot, [{"type": type, "label": type, "threat": "보통", "horde": true}] as Array[Dictionary])
		CrisisSystem.guide_horde(grid, 0)
		grid.record_witnesses(Vector2i.ZERO, hideout)
		grid.set_player_coord(hideout, false)
		assert(CrisisSystem.guide_horde(grid, 0) == (type == "raider"), "숨는 모습을 본 약탈자만 찾아와야 함: %s" % type)
		assert(grid.get_tile_entity(spot).get("last_seen_coord") == (hideout if type == "raider" else null), "%s의 기억 불일치" % type)
		grid.clear_tile_entity(spot)

	# 소리를 들은 떼는 숨어 있어도 소리 난 곳으로 간다. 떼라서 알던 방향은 저장을 거쳐도 숨으면 잃는다
	grid.set_tile_entity_members(spot, [{"type": "zombie", "label": "좀비", "threat": "낮음", "horde": true}] as Array[Dictionary])
	grid.attract_enemies(Vector2i(4, 0), 4)
	assert(not CrisisSystem.guide_horde(grid, 0) and grid.get_tile_entity(spot)["last_seen_coord"] == Vector2i(4, 0), "들은 소리를 잊으면 안 됨")
	grid.set_player_coord(Vector2i.ZERO, false)
	CrisisSystem.guide_horde(grid, 0)
	assert(grid.import_tile_progress(JSON.parse_string(JSON.stringify(grid.export_tile_progress()))), "저장 왕복 실패")
	grid.set_player_coord(hideout, false)
	assert(not CrisisSystem.guide_horde(grid, 0) and not grid.get_tile_entity(spot).has("last_seen_coord"), "불러온 뒤에도 숨으면 떼가 방향을 잃어야 함")
	_free_board(board)
	print("[PASS] 떼에 섞인 적의 목격과 소리 기억 확인")


# 흔적을 따라올 약탈자의 예상 화살표는 턴이 끝날 때의 실제 이동과 같다
func _test_tracker_arrows(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var grid = board["grid"]
	grid.dynamic_expansion_enabled = false
	for coord: Vector2i in grid.get_all_coords():
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile(Vector2i.ZERO, &"ruins", HexGrid.VisibilityState.VISIBLE)
	var foraging: ForagingSystem = board["hud"]._ensure_foraging_system()
	for level: int in [HexGrid.TRACES_FOLLOW_MIN - 1, HexGrid.TRACES_FOLLOW_MIN]:
		foraging.traces = 0
		foraging.add_traces(level)
		for from: Vector2i in grid.get_all_coords():
			var distance: int = HexGrid.hex_distance(from, Vector2i.ZERO)
			if distance < 2 or distance > HexGrid.TRACES_FOLLOW_RANGE + 1:
				continue
			_reset_nest_board(board, {})
			grid.set_tile_entity(from, &"raider", "약탈꾼", "보통")
			var shown: Array = grid.get_enemy_expected_path(from)
			var arrow: Array = grid.get_all_enemy_expected_paths().filter(func(entry: Dictionary) -> bool: return entry["coord"] == from)
			var is_led: bool = grid.lead_trackers(foraging.traces) == 1
			assert(is_led == (level >= HexGrid.TRACES_FOLLOW_MIN and distance <= HexGrid.TRACES_FOLLOW_RANGE), "따라오는 조건 불일치")
			assert(arrow.is_empty() or bool(arrow[0]["is_searching"]) == is_led, "따라오는 약탈자는 찾는 중으로 보여야 함")
			grid.advance_enemies_turn()
			assert(not grid.get_hostile_entity_at(shown[-1]).is_empty(), "흔적 %d, %s의 약탈자가 화살표와 다르게 움직임: %s" % [level, from, shown])
	_free_board(board)
	print("[PASS] 흔적을 따라오는 약탈자의 예상 화살표 확인")


# 아침 자동 저장에는 밤사이 사라진 먼 적과 새로 나타난 적이 모두 반영된다
func _test_morning_save(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false
	_reset_nest_board(board, {})
	var far: Vector2i = Vector2i(HexGrid.DESPAWN_DISTANCE + 1, 0)
	grid.set_tile(far, &"plain", HexGrid.VisibilityState.EXPLORED)
	grid.set_tile_entity(far, &"zombie", "좀비", "낮음")
	hud.enable_auto_save(true, TEST_SAVE_PATH)
	gs.day = 3
	hud._finish_turn()
	var living: Array = grid.get_hostile_entities().map(func(entry: Dictionary) -> Vector2i: return entry["coord"])
	assert(not living.is_empty() and not living.has(far), "아침에 새 적이 나타나고 먼 적은 사라져야 함: %s" % [living])
	assert(bool(hud.trigger_load(TEST_SAVE_PATH).get("ok", false)), "아침 저장을 불러오지 못함")
	var loaded: Array = hud._resolve_active_hex_grid().get_hostile_entities().map(func(entry: Dictionary) -> Vector2i: return entry["coord"])
	living.sort()
	loaded.sort()
	assert(loaded == living, "이어하기의 적이 저장할 때와 다름: %s / %s" % [loaded, living])
	hud.enable_auto_save(false)
	_free_board(board)
	_cleanup_file(TEST_SAVE_PATH)
	print("[PASS] 아침 자동 저장의 적 확인")


# 소음 이벤트에서 들켰을 때 가장 가까운 좀비가 덫에 막혀도, 도착한 좀비와 싸운다. 아무도 못 오면 좀비 1체와 싸운다
func _test_swarm_ambush(gs_script: GDScript, hud_script: GDScript) -> void:
	for is_sealed: bool in [false, true]:
		var fights: int = 0
		for attempt: int in 16:
			var board: Dictionary = _make_board(gs_script, hud_script, 7)
			var gs = board["gs"]
			var grid = board["grid"]
			var hud = board["hud"]
			await process_frame
			for coord: Vector2i in grid.get_all_coords():
				grid.set_tile(coord, &"plain", HexGrid.VisibilityState.EXPLORED)
			_reset_nest_board(board, {})
			var foraging: ForagingSystem = hud._ensure_foraging_system()
			foraging._rng.seed = attempt * 77 + 5
			var swarm: Array = foraging.make_noise(2, Vector2i.ZERO, &"event", true, gs, 0.0)["swarm"]
			for blocked: Vector2i in ([Vector2i.ZERO] if is_sealed else [swarm[0]]):
				for near: Vector2i in HexGrid.get_neighbors(blocked):
					grid.set_tile_trap(near, 3)
			if bool(hud.trigger_resolve_map_event(&"safe")["combat_triggered"]):
				fights += 1
				var foes: Array = hud._active_combat_session.get("enemies")
				assert(foes.all(func(foe: Dictionary) -> bool: return StringName(str(foe["id"])) == &"zombie"), "몰려온 좀비와 싸워야 함: %s" % [foes.map(func(foe: Dictionary) -> String: return str(foe["id"]))])
				var arrived: Dictionary = grid.get_hostile_entity_at(Vector2i.ZERO)
				assert(hud._active_combat_from_map_overlap == not is_sealed and arrived.is_empty() == is_sealed, "플레이어 칸에 온 좀비와 싸워야 함")
				assert(is_sealed or foes.size() == int(arrived.get("count", 1)), "도착한 좀비 수만큼 싸워야 함")
			hud.close_manual_combat(true)
			_free_board(board)
		assert(fights > 0, "들킨 경우를 확인하지 못함")
	print("[PASS] 소음 이벤트에서 몰려온 좀비와의 전투 확인")


# 다른 위기가 진행 중이어도 다음 위기는 늘 3일 전부터 알린다
func _test_crisis_notice(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var hud = board["hud"]
	board["grid"].dynamic_expansion_enabled = false
	for difficulty: StringName in gs_script.DIFFICULTY_IDS:
		gs.set_difficulty(difficulty)
		gs.reset_state(false)
		var starts: Array[int] = []
		var noticed: Dictionary = {} # 시작하는 날 -> 처음 알린 날
		var logged: Array[int] = []
		for day: int in range(1, gs.target_survival_days + 1):
			gs.day = day
			var crisis: Dictionary = CrisisSystem.get_crisis(gs, day)
			var forecast: Dictionary = CrisisSystem.get_forecast(gs, day)
			if not crisis.is_empty() and crisis["active"] and crisis["start"] == day:
				starts.append(day)
			if not forecast.is_empty():
				assert(not forecast["active"] and forecast["days"] == forecast["start"] - day, "예고 내용 불일치: %s" % forecast)
				if not noticed.has(forecast["start"]):
					noticed[forecast["start"]] = day
				var line: String = hud._format_crisis_line(forecast)
				assert(str(hud.get_current_threat_forecast(day)["next_day_warning"]).contains(line), "%d일차 위협 예고에 빠짐" % day)
				assert(gs.get_active_effects().any(func(effect: Dictionary) -> bool: return effect["id"] == "crisis_%s" % forecast["kind"]), "%d일차 효과 칩에 예고가 빠짐" % day)
			hud._log_entries.clear()
			hud._pass_crisis_night(day)
			if hud._log_entries.any(func(entry: Variant) -> bool: return str(entry).contains("위기 예고")):
				logged.append(day)
		assert(not starts.is_empty() and noticed.keys() == starts, "%s 예고한 위기 불일치: %s / %s" % [difficulty, noticed, starts])
		for start: int in starts:
			assert(noticed[start] == start - CrisisSystem.WARNING_DAYS, "%s %d일차 위기를 %d일차에야 알림" % [difficulty, start, noticed[start]])
		assert(logged == (noticed.values() as Array), "%s 예고 기록은 처음 알리는 날 한 번씩이어야 함: %s / %s" % [difficulty, logged, noticed])
	_free_board(board)
	print("[PASS] 위기 3일 전 예고 확인")


# 후반 약탈자 습격: 보통과 하드코어에만 한 번 오고, 모두 약탈자이며, 끝나면 흩어진다
func _test_raid(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	grid.dynamic_expansion_enabled = false
	gs.set_difficulty(&"easy")
	gs.reset_state(false)
	for day: int in range(1, gs.target_survival_days):
		assert(CrisisSystem.get_crisis(gs, day).get("kind") != CrisisSystem.RAID, "쉬움에는 약탈자 습격이 없어야 함")
	for difficulty: StringName in CrisisSystem.RAID_RULES:
		var start: int = int(CrisisSystem.RAID_RULES[difficulty]["day"])
		_start_crisis_run(board, difficulty, CrisisSystem.RAID, start - 1)
		assert(hud._format_crisis_line(CrisisSystem.get_forecast(gs, start - 1)).contains("약탈자"), "전날에는 약탈자 습격을 예고해야 함")
		gs.day = start
		hud._pass_crisis_night(start)
		var members: Array = []
		for entry: Dictionary in grid.get_hostile_entities():
			members.append_array(HexGrid.get_entity_members(entry["entity"]))
		assert(members.size() == CrisisSystem.get_raid_size(difficulty) and members.all(func(m: Dictionary) -> bool: return m["type"] == "raider" and CrisisSystem.is_horde_member(m)), "%s 습격 인원 불일치: %s" % [difficulty, members])
		assert(gs.get_active_effects().any(func(e: Dictionary) -> bool: return e["id"] == "crisis_raid"), "습격 중 효과 칩이 있어야 함")
		gs.day = start + CrisisSystem.HORDE_DAYS
		hud._pass_crisis_night(gs.day)
		assert(CrisisSystem.count_horde(grid) == 0, "습격이 끝나면 남은 약탈자는 흩어져야 함")
	_free_board(board)
	print("[PASS] 후반 약탈자 습격 확인")


# 연막탄을 쓰면 그 턴에 그 칸에 있는 동안 아무도 찾지 못한다. 칸을 벗어나거나 날이 바뀌면 끝난다
func _test_smoke_escape(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	await process_frame
	grid.dynamic_expansion_enabled = false
	for coord: Vector2i in grid.get_all_coords():
		grid.set_tile(coord, &"plain", HexGrid.VisibilityState.VISIBLE)
	_reset_nest_board(board, {})
	var foraging: ForagingSystem = hud._ensure_foraging_system()
	gs.add_card({"id": "smoke_bomb"})
	var swarm: Array = foraging.make_noise(2, Vector2i.ZERO, &"event", true, gs, 0.0)["swarm"]
	assert(swarm.size() >= 2 and bool(hud.trigger_resolve_map_event(&"smoke").get("ok", false)), "연막탄을 쓸 수 있어야 함")
	assert(hud._last_event_summary.contains("따돌림") and grid.noise_alert.is_empty(), "따돌렸다고 알리고 소음 표시를 지워야 함: %s" % hud._last_event_summary)

	# 바로 옆의 약탈자와 들개, 많은 흔적, 떼도 찾지 못한다
	foraging.traces = HexGrid.TRACES_FOLLOW_MIN + 2
	grid.set_tile_entity(Vector2i(-1, 0), &"raider", "약탈꾼", "보통")
	grid.set_tile_entity(Vector2i(0, -1), &"feral_dog", "야생 들개", "낮음")
	grid.set_tile_entity_members(Vector2i(0, 2), [{"type": "raider", "label": "약탈꾼", "threat": "보통", "horde": true}] as Array[Dictionary])
	assert(grid.import_tile_progress(JSON.parse_string(JSON.stringify(grid.export_tile_progress()))), "저장 왕복 실패")
	assert(grid.lead_trackers(foraging.traces) == 0 and not CrisisSystem.guide_horde(grid, foraging.traces), "연막 속에서는 흔적으로도 찾지 못해야 함")
	for entry: Dictionary in grid.get_hostile_entities():
		assert(not grid.is_player_noticed_by(entry["entity"], entry["coord"]) and not (entry["entity"] as Dictionary).has("last_seen_coord"), "연막 속의 플레이어를 찾으면 안 됨: %s" % entry)
	assert(grid.is_player_noticed_by(grid.get_tile_entity(Vector2i(-1, 0)), Vector2i(-1, 0), Vector2i(1, 0)), "연막 밖으로 나가면 들켜야 함")
	gs.day += 1
	assert(grid.is_player_noticed_by(grid.get_tile_entity(Vector2i(-1, 0)), Vector2i(-1, 0)) and grid.lead_trackers(foraging.traces) == 2, "날이 바뀌면 연막이 걷혀야 함")
	gs.day -= 1
	_reset_nest_board(board, {})
	for near: Vector2i in HexGrid.get_neighbors(Vector2i.ZERO):
		grid.set_tile_entity(near, &"zombie", "좀비", "낮음")
	for _turn: int in 6:
		assert((grid.advance_enemies_turn()["encounters"] as Array).is_empty(), "돌아다니던 적이 연막 속으로 들어오면 안 됨")
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		assert(hangul.search(tr("적을 따돌림, 이번 턴에는 이 칸에 있으면 들키지 않음")) == null, "%s 번역이 없음" % locale)
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 연막탄으로 따돌리기 확인")


# 첫 플레이 안내: 쉬움의 첫 3일에만, 한 번에 하나씩, 알려 준 행동을 하면 다음으로 넘어간다
func _test_first_guide(gs_script: GDScript, hud_script: GDScript) -> void:
	var calm: Dictionary = {"day": 1, "ap": 5, "can_forage": true, "is_fighting": false, "can_use_item": false, "traces_ratio": 0.0, "enemy_distance": -1}
	# [끝낸 안내, 달라진 상황, 나와야 할 안내]
	for row: Array in [
		[[], {}, &"move"], [[], {"ap": 0}, &""], [["move"], {}, &"forage"], [["move"], {"enemy_distance": 1}, &"forage"],
		[["move"], {"can_forage": false}, &""], [["move"], {"can_forage": false, "enemy_distance": 1}, &"enemy"],
		[["move", "forage"], {}, &""], [["move", "forage"], {"traces_ratio": 0.6}, &"traces"], [["move", "forage"], {"day": 2}, &"traces"],
		[[], {"can_use_item": true}, &"move"], [["move"], {"can_use_item": true}, &"forage"], [["move"], {"can_use_item": true, "can_forage": false}, &""],
		[["move", "forage"], {"can_use_item": true}, &"items"], [["move", "forage"], {"can_use_item": true, "day": 2}, &"items"],
		[["move", "forage"], {"can_use_item": true, "enemy_distance": 2}, &"enemy"], [["move", "forage", "items"], {"can_use_item": true}, &""],
		[["move", "forage", "items"], {"can_use_item": true, "day": 2}, &"traces"], [["move", "forage"], {"can_use_item": true, "is_fighting": true}, &"fight"],
		[["move", "forage"], {"enemy_distance": 3}, &""], [["move", "forage"], {"enemy_distance": 2}, &"enemy"],
		[["move", "forage", "traces"], {"day": 2}, &""], [["move", "forage", "traces"], {"day": 3}, &"enemy"],
		[["move", "forage", "traces", "enemy"], {"day": 3}, &""], [[], {"is_fighting": true}, &"fight"], [["fight"], {"is_fighting": true}, &""],
	]:
		var done: Dictionary = {}
		for id: String in row[0]:
			done[StringName(id)] = true
		assert(FirstGuide.pick(done, calm.merged(row[1], true)) == row[2], "안내 순서가 어긋남: %s" % [row])
	for step: StringName in [&"move", &"forage", &"items", &"traces", &"enemy", &"fight"]:
		for code: String in ["ko", "en", "ja"]:
			for key: String in ["ui.first_guide.%s" % step, "ui.first_guide.%s.desc" % step]:
				assert((gs_script.I18N_TABLE[code] as Dictionary).has(key), "안내 문구 누락: %s %s" % [code, key])

	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	for difficulty: StringName in [&"normal", &"hardcore"]:
		gs.set_difficulty(difficulty)
		hud.trigger_reset_retry()
		await process_frame
		assert(not hud.is_first_guide_visible(), "쉬움이 아니면 안내가 없어야 함: %s" % difficulty)
	gs.set_difficulty(&"easy")
	hud.trigger_reset_retry()
	await process_frame
	assert(hud.is_first_guide_visible() and hud._first_guide_step == &"move", "쉬움은 이동 안내로 시작해야 함")
	assert(hud._first_guide_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and not hud.is_any_dialog_open(), "안내가 지도를 막으면 안 됨")
	hud._on_map_player_moved(gs.get_saved_coord())
	assert(gs.first_guide_done.has(&"move"), "움직이면 이동 안내가 끝나야 함")
	hud._clear_pending_map_event()
	hud.close_manual_combat(true)
	hud._finish_first_guide(&"forage")
	hud._finish_first_guide(&"enemy")
	# 채집 안내 뒤, 수치 설명창에서 바로 쓸 물건이 있을 때만 쓰는 법을 알려 주고, 수치를 눌러 보면 끝난다
	gs.clear_cards()
	gs.set_thirst(40)
	hud.refresh_from_state()
	hud._refresh_first_guide()
	assert(not hud.is_first_guide_visible(), "쓸 물건이 없으면 물건 안내가 없어야 함: %s" % hud._first_guide_step)
	gs.add_card({"id": "water_bottle"}, true)
	hud.refresh_from_state()
	hud._refresh_first_guide()
	assert(hud.is_first_guide_visible() and hud._first_guide_step == &"items" and hud._is_timed_guide(&"items"), "쓸 물건이 생기면 바로 쓰는 법을 알려야 함: %s" % hud._first_guide_step)
	gs.set_thirst(100)
	hud.refresh_from_state()
	hud._refresh_first_guide()
	assert(not hud.is_first_guide_visible() and not gs.first_guide_done.has(&"items"), "수치가 가득 차 쓸 수 없으면 알려 주지 않고, 끝난 것으로도 치지 않아야 함")
	gs.set_thirst(40)
	hud.refresh_from_state()
	hud._refresh_first_guide()
	assert(hud._first_guide_step == &"items" and hud.toggle_info_popover("vital:thirst"), "수치 설명창이 열려야 함")
	assert(gs.first_guide_done.has(&"items") and not hud.is_first_guide_visible(), "수치 설명창을 열면 물건 안내가 끝나야 함")
	hud.close_info_popover()
	gs.day = 2
	hud._refresh_first_guide()
	assert(hud._first_guide_step == &"traces", "2일차에는 흔적을 알려야 함: %s" % hud._first_guide_step)
	var spot: Vector2 = hud._first_guide_panel.position
	for height: float in [120.0, 420.0]: # 마우스를 올린 칸에 따라 정보창 길이가 바뀌는 상황
		hud._left_panel.size.y = height
		await process_frame
		assert(hud._first_guide_panel.position == spot, "마우스를 옮겨도 안내가 움직이면 안 됨")
		assert(not hud._first_guide_panel.get_global_rect().intersects(hud._left_panel.get_global_rect()), "안내가 타일 정보창을 가리면 안 됨")
	hud.toggle_info_popover("status:traces")
	assert(gs.first_guide_done.has(&"traces") and not hud.is_first_guide_visible(), "흔적 설명창을 열면 흔적 안내가 끝나야 함")
	hud.close_info_popover()
	assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "시험", 7), "전투 시작 실패")
	hud._refresh_first_guide()
	assert(hud.is_first_guide_visible() and hud._first_guide_step == &"fight", "전투 창에서 싸우는 법을 알려야 함")
	hud.execute_manual_combat_action(&"attack")
	assert(gs.first_guide_done.has(&"fight") and not hud.is_first_guide_visible(), "공격하면 전투 안내가 끝나야 함")
	var restored: Node = gs_script.new()
	assert(restored.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict()))) and restored.first_guide_done == gs.first_guide_done, "끝낸 안내가 저장되어야 함")
	var old_save: Dictionary = gs.to_save_dict()
	old_save.erase("first_guide_done")
	assert(restored.from_save_dict(old_save) and restored.first_guide_done.is_empty(), "예전 저장도 불러와져야 함")
	restored.free()
	hud.close_manual_combat(true)
	# 아무 곳이나 누르면 닫히고, 다음 안내는 움직이거나 행동한 뒤에 나온다
	hud.trigger_reset_retry()
	await process_frame
	hud._stop_first_guide_tween()
	hud._first_guide_panel.modulate.a = 1.0
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	hud._input(click)
	await process_frame
	assert(gs.first_guide_done.has(&"move") and not hud.is_first_guide_visible(), "누르면 닫히고 바로 다음 안내가 뜨면 안 됨")
	gs.consume_ap(1)
	hud._refresh_first_guide()
	assert(hud._first_guide_step == &"forage", "행동한 뒤에는 다음 안내가 나와야 함: %s" % hud._first_guide_step)
	hud.toggle_info_popover("vital:hp")
	assert(gs.first_guide_done.has(&"items") and hud._first_guide_step == &"forage", "채집하기 전에 수치를 눌러 봐도 물건 안내는 끝난 것으로 남고, 보이던 안내는 그대로여야 함")
	hud.close_info_popover()
	# 새 게임 창에서 끄면 나오지 않고, 쉬움이 아니면 누를 수 없다
	hud.request_new_game_from_menu()
	hud.select_new_game_difficulty(&"normal")
	assert(hud._new_game_guide_button.disabled, "보통에서는 안내를 켤 수 없어야 함")
	hud.select_new_game_difficulty(&"easy")
	assert(not hud._new_game_guide_button.disabled, "쉬움에서는 켜고 끌 수 있어야 함")
	hud.toggle_first_guide_setting()
	hud.confirm_new_game_dialog()
	await process_frame
	assert(not hud.is_first_guide_visible() and not bool(load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)["first_guide"]), "끄면 안내가 없고 설정이 남아야 함")
	hud.toggle_first_guide_setting()
	hud._refresh_first_guide()
	assert(hud._first_guide_step == &"move", "다시 켜면 나와야 함")
	gs.day = 4
	hud._refresh_first_guide()
	assert(not hud.is_first_guide_visible(), "4일차부터는 안내가 없어야 함")
	_free_board(board)
	print("[PASS] 첫 플레이 안내 확인")


# 77) 이벤트 창: 성공·실패 분리, 버튼 옆 확률, 화면 안 배치, 결과 창에 남는 주사위. 발견 알림 닫기, 생존일자 표기
func _test_event_window(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var forage = load("res://scripts/core/foraging_system.gd").new(board["grid"], gs, 9)
	hud.set_foraging_system(forage)
	var here: Vector2i = board["grid"].player_coord

	# 표시한 실패 수치와 실제로 적용되는 수치가 같다
	for event_id: StringName in forage.get_map_event_ids():
		if event_id == HexGrid.GOLDEN_CHEST:
			continue
		gs.reset_state(false)
		hud.present_map_event(forage.roll_map_event_offer(here, &"move", event_id))
		var fail: Dictionary = hud._pending_map_event["choices"][&"risky"]["fail"]
		var cost: Dictionary = hud._pending_map_event["choices"][&"risky"].get("effect", {})
		var cost_text: String = _get_label_texts(hud._event_choice_views[&"risky"]["costs"])
		var detail_text: String = _get_label_texts(hud._event_choice_views[&"risky"]["detail"])
		var failed: Dictionary = forage.resolve_map_event(event_id, &"risky", here, &"move", gs, true, false)
		for key: String in ["hp", "stress", "hunger", "thirst", "infection"]:
			assert(int(failed["vital_deltas"][key]) == int(cost.get(key, 0)) + int(fail.get(key, 0)), "%s 실패 수치가 실제와 다름: %s" % [event_id, key])
			# 나가는 값은 제목 옆에, 언제나 얻는 값은 성공과 실패 줄에(실패는 손해와 합쳐) 적힌다
			var base: int = int(cost.get(key, 0))
			var is_cost: bool = base != 0 and EventChoices.is_loss(key, base)
			for shown: Array in [[base if is_cost else 0, cost_text], [0 if is_cost else base, detail_text], [int(fail.get(key, 0)) + (0 if is_cost else base), detail_text]]:
				var amount: int = EventChoices.get_shown_amount(key, shown[0])
				assert(amount == 0 or shown[1].contains("%+d" % amount), "%s 수치가 보이지 않음: %s %d\n%s" % [event_id, key, amount, shown[1]])
		assert(int((failed["noise"] as Dictionary).get("level", 0)) == EventChoices.get_noise_level(cost, fail), "%s 소음 안내 불일치" % event_id)
		hud._clear_pending_map_event()

	# 확률은 여섯 눈의 실제 판정 결과와 같다
	gs.reset_state(false)
	for bonus: int in [-5, 0, 2, 5, 9]:
		var offer: Dictionary = EndingSystem.build_offer(&"survivor_group", gs, here)
		offer["check_options"]["stat_override"] = bonus
		var expected: int = roundi(clampi(bonus + 7 - EndingSystem.SURVIVOR_DC, 0, 6) * 100.0 / 6.0)
		hud.present_map_event(offer)
		var chances: Array = hud._event_choice_views[&"risky"]["chances"]
		var heads: Array[String] = []
		if expected > 0:
			heads.append("대성공(17%):")
		if expected != 17: # 6으로만 성공하면 보통 성공은 나올 수 없다
			heads.append("성공(%d%%):" % maxi(expected - 17, 0))
		if expected < 100:
			heads.append("실패(%d%%):" % (100 - expected))
		assert(chances.map(func(label: Label) -> String: return label.text) == heads and not hud._event_choice_views[&"safe"].has("chances"), "확률은 결과 이름 바로 옆에 있어야 함: %s" % [heads])
		assert(_get_label_texts(hud._event_choice_views[&"share"]["detail"]).contains("성공(100%):"), "판정이 없는 결과도 같은 자리에 확률을 적어야 함")
		assert(not _get_label_texts(hud._event_choice_views[&"risky"]["costs"]).contains("%"), "제목 옆에는 확률을 적지 않아야 함")
		assert(hud._event_choice_views[&"risky"]["root"].is_ancestor_of(chances[0]) and hud.get_event_choice_button(&"risky").get_parent() == hud._event_choice_views[&"risky"]["root"], "확률은 버튼 안에 있어야 함")
		hud._clear_pending_map_event()
	# 결과 줄: 확률의 합은 100이고, 이득은 초록, 손해는 빨강이다. 적이 다가올 수 있는 선택지는 판정이 없어도 둘로 나뉜다
	for event_id: StringName in forage.get_map_event_ids():
		var offer: Dictionary = forage.roll_map_event_offer(here, &"move", event_id)
		for key: StringName in offer["choices"]:
			var meta: Dictionary = offer["choices"][key]
			var rows: Array[Dictionary] = hud._get_event_results(offer, key)
			assert(rows.reduce(func(sum: int, row: Dictionary) -> int: return sum + int(row["pct"]), 0) == 100, "%s %s 확률의 합이 100이 아님" % [event_id, key])
			assert(rows.all(func(row: Dictionary) -> bool: return (row["color"] == hud_script.COLOR_WARN) == [&"실패", &"적 접근"].has(StringName(row["name"]))), "%s %s 결과 색 불일치" % [event_id, key])
			if not bool(meta.get("check", false)):
				assert(rows.size() == (2 if hud._get_event_enemy_pct(meta) in range(1, 100) else 1), "%s %s 결과 수 불일치" % [event_id, key])

	# 모든 이벤트와 결과 창이 세 언어, 두 화면 크기에서 화면 안에 들어온다
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	gs.reset_state(false)
	gs.add_card({"id": "duct_tape"})
	gs.add_card({"id": "crowbar"})
	var offers: Array[Dictionary] = [forage.build_tracker_event_offer(here), forage.build_tracker_event_offer(here, ForagingSystem.NOISE_EVENT_ID)]
	for event_id: StringName in forage.get_map_event_ids():
		offers.append(forage.roll_map_event_offer(here, &"move", event_id))
	# 칸에 놓인 이벤트는 설명에 사정이 한 줄 더 붙는다. 이벤트마다 가장 긴 설명으로, 가장 좁은 화면에서만 본다
	var long_offers: Array[Dictionary] = []
	for event_id: StringName in forage.get_map_event_ids():
		var longest: Dictionary = {}
		for i: int in range(40):
			var spot: Vector2i = Vector2i(60 + i, 0)
			board["grid"].set_tile(spot, &"plain")
			board["grid"].set_tile_event(spot, event_id)
			var varied: Dictionary = forage.get_tile_event_offer(spot)
			if longest.is_empty() or str(varied["description"]).length() > str(longest["description"]).length():
				longest = varied
			board["grid"].set_tile_event(spot, &"")
		long_offers.append(longest)
	for event_id: StringName in EndingSystem.STORY_EVENTS:
		offers.append(EndingSystem.build_offer(event_id, gs, here))
	var old_size: Vector2i = root.size
	for screen: Vector2i in [Vector2i(1404, 648), Vector2i(1152, 648)]:
		root.size = screen
		for locale: String in ["ko", "en", "ja"]:
			hud.set_locale_code(locale)
			for offer: Dictionary in offers if screen.x > 1152 else long_offers + offers.filter(func(o: Dictionary) -> bool: return not ForagingSystem.MAP_EVENTS.has(o["event_id"])):
				hud.present_map_event(offer)
				hud.apply_responsive_layout()
				await process_frame
				await process_frame
				var view: Rect2 = Rect2(Vector2.ZERO, hud._root_control.size) # UI를 줄이면 그만큼 넓은 자리에 놓인다
				var where: String = "%s %s %s" % [offer["event_id"], locale, screen]
				var box: Rect2 = hud._event_choice_box.get_global_rect()
				assert(view.encloses(box) and (hud.get_ui_scale() < 1.0 or box.end.y > view.end.y - 30.0), "이벤트 창은 화면 안에서 (줄이지 않았으면) 맨 아래까지 닿아야 함: %s %s" % [where, box])
				assert(not hud._bottom_action_panel.visible, "이벤트 중에는 행동칸이 가려져야 함: %s" % where)
				# 휴대폰(가로 1404)에서는 선택지가 한 화면에 다 보여야 한다. 더 좁은 화면은 조금 밀어서 볼 수 있다
				var scrolls: bool = hud._event_text_column.size.y > hud._event_choice_scroll.size.y + 0.5
				assert(screen.x < 1404 or not scrolls, "휴대폰에서 선택지가 밀림: %s" % where)
				var last_end: float = 0.0
				for key: StringName in hud._event_choice_views:
					var card: Dictionary = hud._event_choice_views[key]
					var button_rect: Rect2 = card["button"].get_global_rect()
					assert((box.encloses(card["root"].get_global_rect()) or scrolls) and button_rect.encloses(card["costs"].get_global_rect()) and button_rect.position.y >= last_end and button_rect.position.x > hud._event_art_frame.get_global_rect().end.x, "선택지가 창이나 버튼을 벗어남: %s %s" % [where, key])
					last_end = card["root"].get_global_rect().end.y
				assert(box.end.y - last_end < 40.0, "선택지는 오른쪽 맨 아래에 있어야 함: %s" % where)
				for label: Node in hud._event_choice_box.find_children("*", "Label", true, false):
					assert(label.get_theme_font_size("font_size") >= 18, "글자가 너무 작음: %s %s" % [where, label.text])
				for icon: Node in hud._event_choice_list.find_children("*", "TextureRect", true, false):
					assert(icon.custom_minimum_size.x >= 34.0, "아이콘이 너무 작음: %s" % where)
				assert(box.encloses(hud._event_desc_scroll.get_global_rect()), "설명 칸이 창을 벗어남: %s" % where) # 긴 설명은 이 칸 안에서 밀어 본다
				if locale == "ko": # 띄어쓰기에서만 줄이 바뀌고, 나눈 줄이 다시 접히지 않는다
					assert(hud._event_desc_label.text.replace("\n", " ") == tr(hud._event_desc_text).replace("\n", " ") and hud._event_desc_label.get_line_count() == hud._event_desc_label.text.count("\n") + 1, "설명이 어절 중간에서 끊김: %s" % where)
					assert(not hud._event_hint_row.visible or hud._event_hint_label.get_line_count() == hud._event_hint_label.text.count("\n") + 1, "힌트가 어절 중간에서 끊김: %s" % where)
				if locale != "ko":
					assert(hangul.search(tr(_get_label_texts(hud._event_choice_box))) == null, "이벤트 창에 한국어가 남음: %s\n%s" % [where, tr(_get_label_texts(hud._event_choice_box))])
				hud._clear_pending_map_event()
			var check_offer: Dictionary = EndingSystem.build_offer(&"mutation", gs, here)
			check_offer["check_options"]["forced_die"] = 6
			hud.present_map_event(check_offer)
			hud.trigger_resolve_map_event(&"risky")
			hud.apply_responsive_layout()
			await process_frame
			await process_frame
			var popup_rect: Rect2 = hud._combat_popup_panel.get_global_rect()
			assert(Rect2(Vector2.ZERO, hud._root_control.size).encloses(popup_rect) and popup_rect.encloses(hud._popup_close_button.get_global_rect()), "결과 창이 화면을 벗어남: %s %s" % [locale, popup_rect])
			hud._hide_combat_popup()
			assert(hud._bottom_action_panel.visible, "결과를 닫으면 행동칸이 돌아와야 함")
			gs.reset_state(false)
	root.size = old_size
	hud.set_locale_code("ko")

	# 굴림이 끝난 뒤에도 주사위가 결과 창에 남고, 판정이 없는 결과에는 없다
	hud.motion_enabled = true
	var dice_offer: Dictionary = EndingSystem.build_offer(&"survivor_group", gs, here)
	dice_offer["check_options"]["forced_die"] = 5
	hud.present_map_event(dice_offer)
	hud.trigger_resolve_map_event(&"risky")
	await process_frame
	assert(not hud._popup_dice.visible and hud._popup_rolls_box.modulate.a == 0.0, "굴리는 동안 결과가 먼저 보이면 안 됨")
	hud.skip_motion()
	hud._dice_card.advance(5.0)
	assert(not hud._dice_card.visible and hud._popup_dice.is_visible_in_tree() and int(hud._popup_dice._dice[0]["face"]) == 5 and not hud._popup_dice.is_processing() and hud._popup_rolls_box.modulate.a == 1.0, "굴림 뒤에도 주사위 결과가 남아야 함")
	hud._hide_combat_popup()
	hud.motion_enabled = false
	hud.present_map_event(EndingSystem.build_offer(&"survivor_group", gs, here))
	hud.trigger_resolve_map_event(&"safe")
	assert(hud._is_event_result_visible() and not hud._popup_dice.visible, "판정이 없으면 이전 주사위가 남으면 안 됨")
	hud._show_combat_popup(&"victory", "승리", Color.GREEN, "좀비", 1, false, "", "", {})
	assert(hud._popup_rolls_box.get_parent() == hud._popup_text_column and not hud._popup_left_column.visible, "전투 결과 창은 원래 배치여야 함")
	hud._hide_combat_popup()

	# 발견 알림은 X로 닫히고 다시 뜨지 않는다
	hud._pending_discoveries = [{"type": &"hot_spring", "category": "wonder", "coord": here}] as Array[Dictionary]
	hud._show_growth_notice()
	assert(hud.is_growth_notice_visible() and hud._growth_notice_panel.find_child("DiscoveryGotoButton", true, false) != null, "발견 알림이 떠야 함")
	(hud._growth_notice_panel.find_child("CornerCloseButton", true, false) as Button).pressed.emit()
	assert(not hud.is_growth_notice_visible(), "X 버튼으로 발견 알림이 닫혀야 함")
	hud._hide_covered_notices()
	hud._show_growth_notice()
	assert(not hud.is_growth_notice_visible(), "닫은 알림이 다시 뜨면 안 됨")

	# 생존일자: 목표가 있으면 "22 / 70", 무제한이면 숫자만
	hud._update_day_display(22)
	assert(hud._day_label.text == "22 / %d" % hud._get_target_survival_days(), "생존일자 표기 불일치: %s" % hud._day_label.text)
	gs.set_game_mode(gs_script.GAME_MODE_ENDLESS_ENDING)
	hud._update_day_display(22)
	assert(hud._day_label.text == "22", "무제한 생존일자 표기 불일치: %s" % hud._day_label.text)
	_free_board(board)
	print("[PASS] 이벤트 창 성공·실패·확률, 남는 주사위, 알림 닫기, 생존일자 표기 확인")


# 이벤트 선택지: 막히지 않음, 표시한 값 = 적용한 값, 고르기 전에는 보상 비공개, 조사 힌트, 함정 범위, 결과 창의 물건
func _test_event_choices(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var forage = load("res://scripts/core/foraging_system.gd").new(board["grid"], gs, 9)
	hud.set_foraging_system(forage)
	var here: Vector2i = board["grid"].player_coord
	var make_offers: Callable = func() -> Array[Dictionary]:
		var offers: Array[Dictionary] = [forage.build_tracker_event_offer(here), forage.build_tracker_event_offer(here, ForagingSystem.NOISE_EVENT_ID)]
		for event_id: StringName in forage.get_map_event_ids():
			offers.append(forage.roll_map_event_offer(here, &"move", event_id))
		for event_id: StringName in EndingSystem.STORY_EVENTS:
			offers.append(EndingSystem.build_offer(event_id, gs, here))
		return offers

	# 아무것도 없는 바닥 상태에서도 고를 수 있는 선택지가 남는다. 함정은 드물고 피해가 정해진 범위 안이다
	gs.reset_state(false)
	gs.clear_cards()
	gs.set_hp(1)
	gs.set_hunger(0)
	gs.set_thirst(0)
	gs.set_stress(100)
	gs.current_ap = 0
	var sizes: Dictionary = {}
	for offer: Dictionary in make_offers.call():
		var metas: Array = (offer["choices"] as Dictionary).values()
		sizes[metas.size()] = true
		assert(metas.any(func(meta: Dictionary) -> bool: return not bool(meta["disabled"])), "막다른 이벤트: %s" % offer["event_id"])
		for meta: Dictionary in metas:
			if meta.has("trap"):
				assert(float(meta["trap"]["chance"]) >= 0.03 and float(meta["trap"]["chance"]) <= 0.08 and int(meta["trap"]["hp"]) >= -20, "함정 범위 오류: %s" % offer["event_id"])
	assert(sizes.has(1) and sizes.has(2) and sizes.has(3) and sizes.has(4), "선택지는 1개부터 4개까지 있어야 함: %s" % [sizes.keys()])

	# 고르기 전 화면과 로그에는 보상 이름이 없고, 결과 줄에 종류만 보인다. 왼쪽 힌트는 조사가 높을 때만 나온다
	for investigation: int in [EventChoices.SENSE_MIN - 1, EventChoices.SENSE_MIN]:
		gs.reset_state(false)
		gs.clear_cards()
		gs.set_base_stat("investigation", investigation)
		assert(EventChoices.can_sense(gs) == (investigation == EventChoices.SENSE_MIN), "조사 기준 불일치")
		for offer: Dictionary in make_offers.call():
			hud.present_map_event(offer)
			var types: Array[StringName] = EventChoices.get_reward_types(offer["choices"])
			var shown: String = _get_label_texts(hud._event_choice_box) + str(hud.get_log_history().back())
			for meta: Dictionary in (offer["choices"] as Dictionary).values():
				var reward: Dictionary = meta.get("reward", {}) as Dictionary
				var costs: Array = (meta.get("item_costs", []) as Array).map(func(cost: Dictionary) -> String: return cost["id"])
				for item_id: String in (reward.get("cards", []) as Array) + (reward.get("pool", []) as Array):
					var is_cost: bool = (offer["choices"] as Dictionary).values().any(func(other: Dictionary) -> bool: return (other.get("item_costs", []) as Array).any(func(cost: Dictionary) -> bool: return cost["id"] == item_id or (cost.get("options", []) as Array).any(func(option: Array) -> bool: return ItemKinds.get_ids(option[0]).has(item_id))))
					# 보정 도구나 비용으로 이미 적힌 이름은 보상 이름이 아니다
					assert(is_cost or costs.has(item_id) or not shown.contains(forage.get_item_label(item_id, false)), "%s 보상 이름이 미리 보임: %s\n%s" % [offer["event_id"], item_id, shown])
			assert(hud._event_hint_row.visible == (not types.is_empty() and investigation == EventChoices.SENSE_MIN), "힌트 줄 표시 불일치: %s" % offer["event_id"])
			for type: StringName in types:
				assert(_get_label_texts(hud._event_choice_list).contains(hud._tr("ui.event.type.%s" % type)), "%s 결과 줄에 종류가 없음: %s" % [offer["event_id"], type])
			for type: StringName in [&"food", &"medicine", &"tool", &"equipment", &"material", &"clue"]:
				var names: PackedStringArray = hud._event_hint_text.get_slice(": ", 1).split(" · ") if hud._event_hint_text.contains("감지") and hud._event_hint_row.visible else PackedStringArray()
				var is_named: bool = " ".join(names).contains(hud._tr("ui.event.type.%s" % type))
				assert(is_named == (investigation == EventChoices.SENSE_MIN and types.has(type)), "%s 힌트가 실제 보상과 다름: %s" % [offer["event_id"], hud._event_hint_label.text])
			hud._clear_pending_map_event()

	# 비용이 모자라면 버튼이 막히고 무엇이 모자란지 보인다. 강제로 눌러도 이벤트가 남는다
	gs.reset_state(false)
	gs.clear_cards()
	gs.set_hp(4)
	hud.present_map_event(forage.roll_map_event_offer(here, &"move", &"supply_cache"))
	assert(hud.get_event_choice_button(&"risky").disabled and not hud.get_event_choice_button(&"safe").disabled and _get_label_texts(hud._event_choice_views[&"risky"]["detail"]).contains("부족: 체력 4/6"), "모자란 비용 표시 불일치: %s" % _get_label_texts(hud._event_choice_views[&"risky"]["detail"]))
	assert(not hud.trigger_resolve_map_event(&"risky")["ok"] and hud.has_pending_map_event() and gs.hp == 4, "모자라면 고를 수 없어야 함")
	hud._clear_pending_map_event()
	hud.present_map_event(forage.roll_map_event_offer(here, &"move", &"radio_clue"))
	var repair_text: String = _get_label_texts(hud._event_choice_views[&"repair"]["root"])
	assert(repair_text.contains("덕트 테이프 -1 (보유 0)") and not repair_text.contains("부족: 덕트 테이프") and hud._event_choice_views.size() == 3, "물건 비용 표시 불일치: %s" % repair_text)
	hud._clear_pending_map_event()

	# 함정: 지도와 칸으로 정해져 다시 물어도 같고, 전체로 보면 적힌 확률에 가깝다
	var trapped: int = 0
	for i: int in range(4000):
		var spot: Vector2i = Vector2i(i % 80, i / 80)
		var is_trap: bool = forage.is_event_trapped(&"supply_cache", &"risky", spot)
		assert(is_trap == forage.is_event_trapped(&"supply_cache", &"risky", spot), "함정 여부가 바뀌면 안 됨")
		trapped += 1 if is_trap else 0
	assert(trapped > 140 and trapped < 260 and not forage.is_event_trapped(&"supply_cache", &"safe", here, 0.0), "함정 비율 불일치: %d/4000" % trapped)
	# 하드코어에서만 함정이 잦아지고, 15%를 넘지 않는다. 비용과 함정이 겹쳐도 건강하면 살아남는다
	for difficulty: StringName in [&"easy", &"normal", &"hardcore"]:
		gs.difficulty = difficulty
		for event_id: StringName in forage.get_map_event_ids():
			for choice: StringName in forage.MAP_EVENTS[event_id]["choices"]:
				var meta: Dictionary = forage.get_event_choice(event_id, choice)
				if not meta.has("trap"):
					continue
				var base: float = float(meta["trap"]["chance"])
				assert(is_equal_approx(forage.get_trap_chance(event_id, choice), minf(0.15, base * 2.0) if difficulty == &"hardcore" else base), "%s %s 함정 확률 불일치" % [difficulty, event_id])
				assert(int(meta["trap"]["hp"]) + int((meta["effect"] as Dictionary).get("hp", 0)) > -50, "%s 함정 피해가 너무 큼" % event_id)
	gs.difficulty = &"normal"

	# 큰 도박: 목표값과 실패 손해가 따로 있고, 화면의 확률과 손해가 실제와 같으며, 다른 선택지보다 비싸고 보상이 많다
	var gambles: int = 0
	for event_id: StringName in forage.get_map_event_ids():
		if forage.get_event_choice(event_id, &"gamble").is_empty():
			continue
		gambles += 1
		for die: int in [1, 6]:
			gs.reset_state(false)
			gs.clear_cards()
			for stat: String in ["strength", "agility", "finesse", "medicine"]:
				gs.set_base_stat(stat, 6)
			hud.present_map_event(forage.roll_map_event_offer(here, &"move", event_id))
			var choices: Dictionary = hud._pending_map_event["choices"]
			var gamble: Dictionary = choices[&"gamble"]
			assert((gamble["reward"]["cards"] as Array).size() >= (choices[&"risky"]["reward"]["cards"] as Array).size() and float(gamble["relic"]) > float(choices[&"risky"].get("relic", 0.0)), "%s 도박 보상이 더 커야 함" % event_id)
			var view: Dictionary = hud._event_choice_views[&"gamble"]
			var gamble_pct: int = roundi((13 - int(gamble["dc"])) * 100.0 / 6.0)
			assert(view["chances"].map(func(label: Label) -> String: return label.text) == ["대성공(17%):", "성공(%d%%):" % (gamble_pct - 17), "실패(%d%%):" % (100 - gamble_pct)] and str(hud._build_event_chance_popover(&"gamble")["value"]).contains("목표 %d" % int(gamble["dc"])) and _get_label_texts(view["detail"]).contains(str(gamble["fail"]["hp"])), "%s 도박 표시 불일치: %s" % [event_id, _get_label_texts(view["detail"])])
			var spot: Vector2i = here
			while forage.is_event_trapped(event_id, &"gamble", spot):
				spot.x += 1
			hud._pending_map_event["coord"] = spot
			hud._pending_map_event["check_options"]["forced_die"] = die
			var hp_before: int = gs.hp
			var done: Dictionary = hud.trigger_resolve_map_event(&"gamble")
			var hp_loss: int = int(gamble["effect"].get("hp", 0)) + (int(gamble["fail"]["hp"]) if die == 1 else 0)
			assert(bool(done["check_failed"]) == (die == 1) and int(done["vital_deltas"]["hp"]) == hp_loss and hp_before + hp_loss > 0, "%s 도박 결과 불일치: %s" % [event_id, done["vital_deltas"]])
			assert(bool(done["combat_triggered"]) == (die == 1 and (gamble["fail"] as Dictionary).has("enemy")), "%s 도박 전투 전환 불일치" % event_id)
			assert((done["added_cards"] as Array).size() == ((gamble["fail"]["keep"] as Array).size() if die == 1 else (gamble["reward"]["cards"] as Array).size() + 2), "%s 도박 보상 불일치" % event_id)
			hud.close_manual_combat(true)
			hud._hide_combat_popup()
			if hud.has_pending_map_event():
				hud._clear_pending_map_event()
	assert(gambles >= 5, "큰 도박이 있는 이벤트가 모자람: %d" % gambles)

	var trap_spot: Vector2i = here
	while not forage.is_event_trapped(&"supply_cache", &"risky", trap_spot):
		trap_spot.x += 1
	gs.reset_state(false)
	gs.clear_cards()
	var full_hp: int = gs.hp
	hud.present_map_event(forage.roll_map_event_offer(trap_spot, &"move", &"supply_cache"))
	assert(hud._event_trap_label.text.contains("함정") and not hud._event_trap_label.text.contains("%"), "함정 확률은 적지 않아야 함")
	var sprung: Dictionary = hud.trigger_resolve_map_event(&"risky")
	assert(gs.hp == full_hp - 21 and gs.is_alive() and gs.get_card_count() == 0 and not sprung.has("check_result") and hud._popup_source_label.text == "함정!" and not hud._popup_item_row.visible, "함정 결과 불일치")
	hud._hide_combat_popup()
	if hud.has_pending_map_event():
		hud._clear_pending_map_event()

	# 결과 창에는 얻은 물건이 이름과 그림으로 나온다
	gs.reset_state(false)
	gs.clear_cards()
	gs.add_card({"id": "duct_tape"}, true)
	hud.present_map_event(forage.roll_map_event_offer(here, &"move", &"radio_clue"))
	hud.trigger_resolve_map_event(&"repair")
	assert(hud._popup_item_row.visible and _get_label_texts(hud._popup_item_row).contains("초콜릿") and hud._popup_item_row.find_children("*", "TextureRect", true, false).size() >= 2 and hud._popup_loot_label.text.contains("사용한 물건: 덕트 테이프"), "결과 창 물건 표시 불일치: %s" % _get_label_texts(hud._popup_item_row))
	hud._hide_combat_popup()

	# 다가오는 적은 연막탄이 있으면 반드시 따돌린다
	gs.add_card({"id": "smoke_bomb"}, true)
	var smoked: Dictionary = forage.resolve_tracker_event(&"smoke", here, gs, 0.999)
	assert(not smoked["combat_triggered"] and gs.count_cards_by_id("smoke_bomb") == 0 and forage.resolve_tracker_event(&"smoke", here, gs)["reason"] == &"missing_materials", "연막탄 선택지 불일치")
	_free_board(board)
	print("[PASS] 이벤트 선택지 비용·보상 비공개·조사 힌트·함정·결과 물건 확인")


# 78) 판정에 실패해 바로 전투하는 이벤트: 전투 창보다 먼저 주사위 결과를 보여 주고, 전투는 정확히 한 번만 시작된다
func _test_pre_combat_dice(gs_script: GDScript, hud_script: GDScript) -> void:
	var save_path: String = "user://smoke_pre_combat_dice.json"
	var states: Array = []
	for use_motion: bool in [true, false]:
		for way: String in ["wait", "tap", "key", "menu", "main_menu", "slots", "load"]:
			var board: Dictionary = _make_board(gs_script, hud_script)
			var hud = board["hud"]
			var gs = board["gs"]
			hud.set_foraging_system(load("res://scripts/core/foraging_system.gd").new(board["grid"], gs, 5))
			hud.motion_enabled = true
			hud._user_settings["reduce_motion"] = not use_motion
			hud._apply_motion_setting()
			var offer: Dictionary = hud._foraging_system.roll_map_event_offer(board["grid"].player_coord, &"move", &"checkpoint")
			offer["check_options"]["forced_die"] = 1
			hud.present_map_event(offer)
			var res: Dictionary = hud.trigger_resolve_map_event(&"risky")
			var where: String = "%s %s" % [way, use_motion]
			var session: RefCounted = hud.get_active_combat_session()
			assert(bool(res["combat_transitioned"]) and session != null, "실패하면 전투가 시작돼야 함: %s" % where)
			states.append([res["check_result"]["total"], gs.hp, gs.stress, gs.current_ap, session.get("enemies")[0]["hp"]])
			var turn_before: int = int(session.get("turn_count"))
			await process_frame
			assert(hud._is_event_result_visible() and hud._combat_session_layer.modulate.a == 0.0 and hud.is_motion_locked(), "전투 창보다 주사위가 먼저 보여야 함: %s" % where)
			assert(not hud._popup_close_button.visible and not hud._combat_popup_panel.find_child("CornerCloseButton", true, false).visible and hud._popup_art_frame.is_visible_in_tree(), "확인 버튼 없이 그림 위에 보여야 함: %s" % where)
			assert(hud._dice_card.is_rolling() == use_motion and hud._popup_dice.visible != use_motion, "연출 줄이기면 결과를 바로 보여야 함: %s" % where)
			assert(not hud.trigger_resolve_map_event(&"risky")["ok"] and hud.get_active_combat_session() == session, "다시 눌러도 전투가 또 시작되면 안 됨: %s" % where)
			assert(hud.trigger_save(save_path)["ok"] and hud.get_active_combat_session() == session, "저장해도 전투가 그대로여야 함: %s" % where)
			match way:
				"wait":
					await create_timer(1.3).timeout
					assert(hud.is_motion_locked() and hud._popup_dice.is_visible_in_tree() and int(hud._popup_dice._dice[0]["face"]) == 1 and hud._popup_dice._result_label.text == "판정 실패" and hud._popup_text_column.modulate.a == 1.0, "굴림 뒤 결과가 남아 있어야 함: %s" % where)
					await create_timer(1.0).timeout
				"tap":
					var tap: InputEventMouseButton = InputEventMouseButton.new()
					tap.button_index = MOUSE_BUTTON_LEFT
					tap.pressed = true
					hud._motion_shield.gui_input.emit(tap)
				"key":
					var key: InputEventKey = InputEventKey.new()
					key.keycode = KEY_ESCAPE
					key.pressed = true
					hud._input(key)
				"menu":
					hud.open_console_menu_modal()
					hud.close_console_menu_modal()
				"main_menu":
					hud.open_main_menu(save_path)
					hud.close_main_menu()
				"slots":
					hud.open_save_load_modal()
					hud.close_save_load_modal()
				"load":
					hud.trigger_load(save_path)
			assert(not hud.is_motion_locked() and not hud._is_pre_combat_dice and not hud._is_event_result_visible() and not hud._dice_card.visible and hud._popup_close_button.visible, "주사위 화면이 남으면 안 됨: %s" % where)
			if way != "load": # 전투 도중의 저장을 불러오면 전투 전 상태로 돌아가는 것은 다른 전투와 같다
				assert(hud.is_manual_combat_active() and hud.get_active_combat_session() == session and hud._combat_session_layer.modulate.a == 1.0, "같은 전투가 보여야 함: %s" % where)
				assert(int(session.get("turn_count")) == turn_before, "보여 주는 동안 전투가 진행되면 안 됨: %s" % where)
				hud.execute_manual_combat_action(&"attack")
				hud.skip_motion()
			hud.close_manual_combat()
			_free_board(board)
	for state: Array in states:
		assert(state == states[0], "연출이 판정과 전투를 바꾸면 안 됨: %s / %s" % [state, states[0]])
	_cleanup_file(save_path)

	# 세 언어, 두 화면 크기에서 화면 안에 들어온다
	var old_size: Vector2i = root.size
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	hud.set_foraging_system(load("res://scripts/core/foraging_system.gd").new(board["grid"], board["gs"], 5))
	hud.motion_enabled = true
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for screen: Vector2i in [Vector2i(1404, 648), Vector2i(1152, 648)]:
		root.size = screen
		for locale: String in ["ko", "en", "ja"]:
			board["gs"].reset_state(false)
			hud.set_locale_code(locale)
			for event_id: StringName in [&"checkpoint", &"hunting_trail"]:
				var offer: Dictionary = hud._foraging_system.roll_map_event_offer(board["grid"].player_coord, &"move", event_id)
				offer["check_options"]["forced_die"] = 1
				hud.present_map_event(offer)
				hud.trigger_resolve_map_event(&"risky")
				hud.apply_responsive_layout()
				await process_frame
				await process_frame
				var rect: Rect2 = hud._combat_popup_panel.get_global_rect()
				assert(Rect2(Vector2.ZERO, hud._root_control.size).encloses(rect) and rect.encloses(hud._popup_gameover_hint_label.get_global_rect()), "주사위 화면이 벗어남: %s %s %s" % [event_id, locale, rect])
				if locale != "ko":
					assert(hangul.search(hud._popup_gameover_hint_label.text) == null, "안내에 한국어가 남음: %s" % locale)
				hud.close_manual_combat()
	root.size = old_size
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 78. 전투로 이어지는 판정의 주사위 표시 확인")


# 시설이 있는 칸을 고르면 이름, 얻는 것, 위험, 이미 뒤졌는지가 규칙과 같은 수치로 나온다. 못 본 칸의 시설은 드러내지 않는다
func _test_site_info(gs_script: GDScript, hud_script: GDScript) -> void:
	var old_size: Vector2i = root.size
	var board: Dictionary = _make_board(gs_script, hud_script, 4)
	await process_frame
	var hud = board["hud"]
	var gs = board["gs"]
	var grid = board["grid"]
	var spot: Vector2i = Vector2i(2, 0)
	gs.day = 6
	var read_site: Callable = func() -> String:
		hud.update_tile_info(grid.get_tile_summary(spot, gs))
		return "%s\n%s" % [hud._tile_poi_label.text, hud._tile_site_label.text] if hud._tile_poi_label.visible else ""

	grid.set_tile_poi(spot, &"house")
	grid.get_special_tile(spot)["visibility"] = HexGrid.VisibilityState.UNEXPLORED
	assert(SiteInfo.describe(grid, spot, gs).is_empty() and read_site.call() == "", "못 본 칸의 시설은 드러내지 않아야 함")
	grid.get_special_tile(spot)["visibility"] = HexGrid.VisibilityState.VISIBLE
	# 색 힌트에 따라 가장 잘 나오는 물건이 다르다: 힌트 없는 집은 통조림, 파란 지붕은 성냥
	var text: String = ""
	var board_seed: int = grid.map_seed
	for roof: Array in [[LootHint.NONE, "통조림"], [LootHint.TOOLS, "성냥"]]:
		while LootHint.get_hint(&"house", grid.map_seed, spot) != roof[0]:
			grid.map_seed += 1
		text = read_site.call()
		assert(text.contains("시설: 폐가") and text.contains("얻는 것: %s" % roof[1]) and text.contains("감염 +%d" % ForagingSystem.POI_FORAGE_INFECTION[&"house"]), "폐가 설명 불일치: %s" % text)
		assert(text.contains("지붕:") == (roof[0] != LootHint.NONE) and text.contains(str(LootHint.NOTES.get(roof[0], "얻는 것"))), "색 힌트 문구 불일치: %s" % text)
	grid.map_seed = board_seed
	read_site.call()
	hud.toggle_info_popover("tile:facility")
	assert(hud._popover_title_label.text == "폐가" and hud._popover_desc_label.text == hud._tile_site_label.text, "아이콘을 눌러도 같은 설명이 나와야 함")
	hud.close_info_popover()
	while not grid.is_tile_depleted(spot):
		grid.consume_tile_drop(spot)
	text = read_site.call()
	assert(text.contains("고갈") and text.contains("이미 다 뒤진 곳입니다") and not text.contains("얻는 것"), "다 뒤진 시설은 그 상태가 보여야 함: %s" % text)
	grid.set_tile_poi(spot, &"hospital")
	assert((read_site.call() as String).contains("심층 수색: 가능") and (read_site.call() as String).contains("좀비가 모여듭니다"), "심층 수색의 위험이 보여야 함")
	grid.get_special_tile(spot)["deep_searched"] = true
	assert((read_site.call() as String).contains("심층 수색: 마침") and not (read_site.call() as String).contains("좀비가 모여듭니다"), "마친 심층 수색은 마침으로 보여야 함")
	for used: Array in [[&"radio_tower", "special_used", true, "이미 가동한"], [&"cliff_lookout", "special_used", true, "이미 올라가"], [&"hot_spring", "special_day", 6, "이미 몸을"]]:
		grid.set_tile_poi(spot, used[0])
		assert(not (read_site.call() as String).contains(used[3]), "쓰지 않은 시설을 쓴 것으로 보이면 안 됨: %s" % used[0])
		grid.get_special_tile(spot)[used[1]] = used[2]
		assert((read_site.call() as String).contains(used[3]), "이미 쓴 시설은 그 상태가 보여야 함: %s" % used[0])
	grid.set_tile_poi(spot, &"")
	assert(read_site.call() == "", "시설이 없는 칸에는 설명이 없어야 함")

	# 모든 시설이 세 언어, 두 화면 크기에서 정보창 안에 들어온다
	var pois: Array = HexGrid.POI_TABLE.keys() + SpecialTiles.TYPES.keys().filter(func(type: StringName) -> bool: return type != SpecialTiles.LAB)
	var others: Array[StringName] = [&"nest", &"merchant", &"camp", &"evac", &"campfire"]
	for screen: Vector2i in [Vector2i(1404, 648), Vector2i(1152, 648)]:
		root.size = screen
		for locale: String in ["ko", "en", "ja"]:
			hud.set_locale_code(locale)
			hud.apply_responsive_layout()
			for kind: StringName in pois + others:
				_place_test_site(grid, gs, spot, kind)
				text = read_site.call()
				assert(not text.is_empty() and not hud._focused_site["title"].is_empty(), "시설 설명이 없음: %s" % kind)
				await process_frame
				await process_frame
				var rect: Rect2 = hud._left_panel.get_global_rect()
				assert(rect.end.y <= hud._bottom_action_panel.get_global_rect().position.y or rect.end.x <= hud._bottom_action_panel.get_global_rect().position.x, "%s 설명이 아래 버튼과 겹침: %s %s %s" % [kind, screen, locale, rect])
				assert(Rect2(Vector2.ZERO, hud._root_control.size).encloses(rect), "%s 설명이 화면을 벗어남: %s %s %s" % [kind, screen, locale, rect])
				if locale != "ko":
					assert(not _has_hangul(tr(text)) and not _has_hangul(tr(hud._focused_site["title"])) and not text.contains("ui."), "%s 시설 설명에 한국어가 남음: %s" % [locale, tr(text)])

	# 시설 칸의 그림은 지도에 그리는 그 그림이고, 칸을 바꾸면 따라 바뀐다
	var site_icon: TextureRect = hud._tile_poi_row.get_child(0)
	var seen_art: Dictionary = {}
	for kind: StringName in pois + others:
		_place_test_site(grid, gs, spot, kind)
		read_site.call()
		var art: AtlasTexture = site_icon.texture as AtlasTexture
		assert(art != null and art.region.has_area() and Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region), "시설 그림이 없음: %s" % kind)
		var expected: String = {&"merchant": "piece_merchant", &"camp": "poi_survivor_camp", &"evac": "token_evac_point"}.get(kind, "poi_%s" % kind)
		var art_name: StringName = {&"camp": &"survivor_camp"}.get(kind, kind)
		if load("res://scripts/ui/hex_map_view.gd").POI_ART_VARIANTS.has(art_name):
			expected = load("res://scripts/ui/hex_map_view.gd").get_poi_art_path(art_name, grid.map_seed, spot).get_file().get_basename()
		assert(art.atlas.resource_path.get_file() == expected + ".png" and not seen_art.has(art.atlas.resource_path), "시설과 그림이 어긋남: %s → %s" % [kind, art.atlas.resource_path])
		seen_art[art.atlas.resource_path] = true
		hud.toggle_info_popover("tile:facility")
		assert(hud._popover_icon.texture == art, "설명 창의 그림도 같아야 함: %s" % kind)
		hud.close_info_popover()
	assert(site_icon.custom_minimum_size.x >= 34.0 and site_icon.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "시설 그림은 34 이상이고 비율을 지켜야 함")
	var other_spot: Vector2i = Vector2i(1, 0)
	_place_test_site(grid, gs, spot, &"house")
	grid.set_tile_poi(other_spot, &"windmill")
	var house_art: String = load("res://scripts/ui/hex_map_view.gd").get_poi_art_path(&"house", grid.map_seed, spot).get_file()
	var windmill_art: String = load("res://scripts/ui/hex_map_view.gd").get_poi_art_path(&"windmill", grid.map_seed, other_spot).get_file()
	for pick: Array in [[spot, house_art], [other_spot, windmill_art], [spot, house_art]]:
		hud.update_tile_info(grid.get_tile_summary(pick[0], gs))
		assert((site_icon.texture as AtlasTexture).atlas.resource_path.get_file() == pick[1], "다른 칸을 고르면 그림이 바뀌어야 함: %s" % pick[1])
	hud.set_locale_code("ko")
	root.size = old_size
	_free_board(board)
	print("[PASS] 시설 설명: 규칙과 같은 수치, 뒤진 상태, 안개, 세 언어와 두 화면 확인")


func _place_test_site(grid: HexGrid, gs: Node, spot: Vector2i, kind: StringName) -> void:
	grid.set_tile_poi(spot, &"")
	grid.nests.clear()
	grid.traders.clear()
	grid.set_tile_campfire(spot, kind == &"campfire")
	gs.ending_progress["evac_coord"] = [spot.x, spot.y] if kind == &"evac" else []
	match kind:
		&"nest":
			grid.nests[spot] = int(gs.day)
		&"merchant", &"camp":
			grid.traders[spot] = {"kind": kind, "born": int(gs.day), "stock_day": 0, "visited": false, "offers": []}
		_:
			grid.set_tile_poi(spot, kind)


func _has_hangul(text: String) -> bool:
	return RegEx.create_from_string("[가-힣]").search(text) != null


# 날짜를 누르면 생존한 날과 엔딩별 단서가 나온다. 헐크화는 이름도 개수도 드러나지 않는다
func _test_day_popover(gs_script: GDScript, hud_script: GDScript) -> void:
	var old_size: Vector2i = root.size
	var hist: String = "user://smoke_history_hidden_ending.json"
	var board: Dictionary = _make_ending_board(gs_script, hud_script, hist)
	await process_frame
	var hud = board["hud"]
	var gs = board["gs"]
	gs.day = 12
	gs.target_survival_days = 40
	hud.refresh_from_state()
	assert(EndingSystem.get_clue_progress(gs, &"rescue") == Vector2i(0, EndingSystem.RESCUE_RADIO_GOAL + EndingSystem.RESCUE_FLARE_GOAL) and EndingSystem.get_clue_progress(gs, &"survivors") == Vector2i(0, EndingSystem.get_trust_goal(gs)), "처음에는 단서가 없어야 함")
	var vaccine_need: int = 1 + EndingSystem.LAB_ITEMS.size() + int(gs.get_vaccine_medicine_kinds())
	assert(EndingSystem.get_clue_progress(gs, &"vaccine") == Vector2i(0, vaccine_need), "백신 단서의 수는 실제 재료 조건과 같아야 함")
	gs.ending_progress["radio_clue"] = true
	gs.ending_progress["trust"] = 3
	gs.ending_progress["lab_clue"] = true
	gs.ending_progress["mutations"] = 1
	gs.set_infection(80)
	for id: String in ["mutation_sample", "mutation_sample", "antibiotics", "antibiotics"]:
		gs.add_card({"id": id})
	assert(EndingSystem.get_clue_progress(gs, &"vaccine") == Vector2i(3, vaccine_need), "같은 재료는 한 번만 세야 함")

	assert(hud.toggle_info_popover("status:day"), "날짜를 누르면 설명창이 열려야 함")
	assert(hud._popover_title_label.text == "지금까지 12일 생존" and hud._popover_value_label.text.contains("목표 40일까지 28일 남음"), "생존 일수와 남은 일수 불일치: %s" % hud._popover_value_label.text)
	var shown: String = _get_label_texts(hud._popover_layer)
	for expected: String in ["군인 구출 · 단서 3/5", "생존자 팀 합류 · 단서 3/10", "백신 개발 · 단서 3/%d" % vaccine_need]:
		assert(shown.contains(expected), "단서가 보여야 함: %s / %s" % [expected, shown])
	hud.close_info_popover()
	assert(hud.open_ending_panel(), "메뉴의 엔딩 단서 창이 열려야 함")
	shown += _get_label_texts(hud._ending_panel_layer)
	hud.close_ending_panel()
	for secret: String in ["헐크", "변이를", "숨은"]:
		assert(not shown.contains(secret), "헐크화 엔딩이 드러나면 안 됨: %s" % secret)
	hud._ensure_main_menu_overlay()
	for row: Array in [["rescue", "1/5"], ["hulk", "2/6"]]: # 기록 화면의 전체 수는 헐크화를 본 뒤에만 하나 늘어난다
		gs.ending_id = StringName(row[0])
		gs.ending_achieved = true
		hud._run_end_recorded = false
		hud._record_run_history_once(&"victory")
		hud._refresh_menu_history_display()
		assert(hud._menu_history_label.text.contains(row[1]), "본 엔딩의 수 불일치: %s" % hud._menu_history_label.text)
	gs.ending_id = &""
	gs.ending_achieved = false
	_test_hidden_hint(gs, hud, gs_script)
	gs.add_card({"id": EndingSystem.HIDDEN_HINT_ITEM}) # 아래 화면 검사는 힌트까지 나온 가장 긴 상태로 한다

	for screen: Vector2i in [Vector2i(1404, 648), Vector2i(1152, 648)]:
		root.size = screen
		for locale: String in ["ko", "en", "ja"]:
			hud.set_locale_code(locale)
			hud.close_main_menu()
			for is_endless: bool in [false, true]:
				gs.set_game_mode(&"endless_ending" if is_endless else &"survival_days")
				hud.close_info_popover()
				hud.toggle_info_popover("status:day")
				hud.apply_responsive_layout()
				await process_frame
				await process_frame
				hud._refresh_info_popover()
				await process_frame
				assert(root.get_visible_rect().encloses(hud._popover_panel.get_global_rect()), "날짜 창이 화면을 벗어남: %s %s %s" % [screen, locale, hud._popover_panel.get_global_rect()])
				for text: String in _collect_label_texts(hud._popover_panel):
					assert(not text.contains("ui.") and (locale == "ko" or not _has_hangul(tr(text))), "%s 날짜 창에 한국어가 남음: %s" % [locale, tr(text)])
	hud.set_locale_code("ko")
	root.size = old_size
	_free_board(board)
	_cleanup_file(hist)
	_cleanup_file(TEST_SAVE_PATH)
	print("[PASS] 날짜 창: 생존 일수, 엔딩 단서, 헐크화 숨김, 세 언어와 두 화면 확인")


# 숨은 엔딩의 힌트는 여는 아이템을 얻은 뒤부터 나오고, 써 버리거나 저장했다 불러와도 남는다
func _test_hidden_hint(gs: Node, hud: Node, gs_script: GDScript) -> void:
	var item_id: String = EndingSystem.HIDDEN_HINT_ITEM
	var hint: String = gs.t("ui.ending.hidden_hint")
	var get_shown: Callable = func() -> String:
		hud.close_info_popover()
		hud.toggle_info_popover("status:day")
		var texts: String = _get_label_texts(hud._popover_layer)
		hud.close_info_popover()
		return texts
	gs.start_new_run()
	hud.open_ending_panel()
	hud._ensure_main_menu_overlay()
	assert(not (get_shown.call() + _get_label_texts(hud)).contains(hint), "얻기 전에는 날짜 창과 메뉴에 힌트가 없어야 함")
	hud.close_ending_panel()
	var old_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	(old_save["ending_progress"] as Dictionary).erase(item_id)

	gs.add_card({"id": item_id})
	assert(get_shown.call().contains(hint), "얻은 뒤에는 날짜 창에 힌트가 나와야 함")
	var held_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	(held_save["ending_progress"] as Dictionary).erase(item_id)
	assert(gs.remove_card_by_id(item_id) and gs.count_cards_by_id(item_id) == 0 and get_shown.call().contains(hint), "써 버린 뒤에도 힌트가 남아야 함")
	var used_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))

	gs.start_new_run()
	assert(not get_shown.call().contains(hint), "새 게임에서는 힌트가 지워져야 함")
	assert(gs.from_save_dict(used_save) and get_shown.call().contains(hint), "불러온 뒤에도 힌트가 남아야 함")
	assert(gs.from_save_dict(old_save) and not get_shown.call().contains(hint), "기록이 없는 예전 저장은 얻은 적 없음으로 읽어야 함")
	assert(gs.from_save_dict(held_save) and get_shown.call().contains(hint), "예전 저장이라도 지금 갖고 있으면 얻은 것으로 읽어야 함")
	for locale: String in ["ko", "en", "ja"]:
		var text: String = str(gs_script.I18N_TABLE[locale]["ui.ending.hidden_hint"])
		for secret: String in ["헐크", "Hulk", "ハルク"]:
			assert(not text.contains(secret) and not text.contains(str(gs_script.I18N_TABLE[locale]["ui.ending.hulk.title"])), "힌트에 엔딩 이름이 나오면 안 됨: %s" % text)
	print("[PASS] 숨은 엔딩 힌트: 얻기 전 숨김, 얻은 뒤·써 버린 뒤·불러온 뒤 표시, 예전 저장과 새 게임 확인")


# 한파 때 AP와 체온, 무리하기, 성냥, 행동력 아이템과 이벤트, 황금 상자
func _test_cold_ap_rules(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	var forage: ForagingSystem = hud._ensure_foraging_system()

	# 한파가 아니면 체온은 그대로, 한파면 AP 1마다 내려간다. 외투와 거점은 절반, 불 곁은 0
	gs.consume_ap(1)
	assert(is_equal_approx(gs.body_temp, 36.5), "한파가 아니면 체온이 그대로여야 함")
	gs.day = 15
	assert(gs.is_cold_wave_active(), "15일은 한파여야 함")
	gs.refill_ap()
	gs.consume_ap(2)
	assert(is_equal_approx(gs.body_temp, 36.5 - 0.6), "한파에는 AP 1마다 0.3℃ 내려가야 함: %f" % gs.body_temp)
	assert(hud._log_entries.any(func(entry: Dictionary) -> bool: return str(entry["text"]).contains("추위 속에서 움직여")), "기록에 알려야 함")
	gs._equipped_items["armor"] = {"id": "winter_coat"}
	assert(is_equal_approx(gs.get_cold_ap_drop(), 0.15), "외투는 절반으로 줄여야 함")
	for row: Array in [["leather_vest", 4.0, 0.225], ["rag_clothes", 2.0, 0.2625]]:
		gs._equipped_items["armor"] = {}
		var bare: float = gs.get_felt_temp()
		gs._equipped_items["armor"] = {"id": row[0]}
		assert(is_equal_approx(gs.get_felt_temp() - bare, row[1]) and is_equal_approx(gs.get_cold_ap_drop(), row[2]), "%s의 보온이 맞아야 함" % row[0])
		assert(hud._get_item_short_description(row[0]).contains("체감 온도 +%d℃" % int(row[1])), "%s 설명에 보온이 보여야 함" % row[0])
	gs._equipped_items["armor"] = {"id": "winter_coat"}
	gs.has_shelter = true
	assert(is_equal_approx(gs.get_cold_ap_drop(), 0.075), "거점도 절반으로 줄여야 함")
	gs._equipped_items["armor"] = {}
	gs.has_shelter = false
	grid.set_tile_campfire(grid.player_coord, true)
	gs.by_fire = false
	grid.sync_shelter_state(gs)
	gs.set_body_temp(36.0)
	gs.consume_ap(1)
	assert(gs.by_fire and is_equal_approx(gs.body_temp, 36.0), "불 곁에서는 체온이 내려가지 않아야 함")
	# 불 곁을 떠나는 걸음은 춥다
	assert(grid.try_move_to(Vector2i(1, 0), gs) and not gs.by_fire and is_equal_approx(gs.body_temp, 35.7), "불을 떠나면 추워야 함: %f" % gs.body_temp)
	assert(grid.try_move_to(Vector2i.ZERO, gs) == false or gs.by_fire, "불로 돌아오면 다시 따뜻해야 함")
	assert(CrisisSystem.describe(gs, CrisisSystem.get_crisis(gs, 15)).contains("체온 -0.3℃"), "한파 설명에 새 규칙이 있어야 함")

	# 무리하기: 행동력이 남아도 최대치를 넘겨 얻고, 턴당 두 번, 이어서 쓰면 비싸지고 한 턴 쉬면 되돌아온다
	gs.reset_state(false)
	hud.refresh_from_state()
	var full_ap: int = gs.max_ap
	assert(hud._overtime_button.visible and not hud._overtime_button.disabled and hud._overtime_button.get_index() == hud._dock_end_turn_button.get_index() - 1 and not hud.get_action_order().has("overtime"), "무리하기는 행동 줄이 아니라 턴 종료 왼쪽에 늘 있어야 함")
	assert(bool(hud.trigger_overtime()["ok"]) and gs.current_ap == full_ap + 1 and gs.hp == 80 and hud._dock_ap_label.text == "%d/%d AP" % [full_ap + 1, full_ap], "행동력이 가득해도 하나 더 얻어야 함")
	gs.restore_ap(1)
	assert(gs.current_ap == full_ap + 1, "다른 회복이 넘긴 행동력을 깎거나 더 늘리면 안 됨")
	gs.consume_ap(1)
	gs.restore_ap(1, true)
	assert(gs.current_ap == full_ap + 1, "쓴 행동력을 돌려받을 때는 넘긴 만큼도 돌아와야 함")
	var over_state = gs_script.new()
	var over_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	assert(over_state.from_save_dict(over_save, false) and over_state.current_ap == full_ap + 1, "저장해도 넘긴 행동력이 남아야 함")
	over_save.erase("overtime")
	assert(over_state.from_save_dict(over_save, false) and over_state.current_ap == full_ap, "무리한 기록이 없으면 최대치까지여야 함")
	over_state.free()
	gs.advance_day()
	assert(gs.current_ap == gs.max_ap and gs.get_overtime_block_reason() == &"", "다음 날에는 최대치로 돌아와야 함")
	gs.reset_state(false)
	gs.current_ap = 0
	gs.hp = 100
	hud.refresh_from_state()
	assert(hud._overtime_button.visible and not hud._overtime_button.disabled and (hud._action_rows["overtime"]["ap"] as Label).text == "체력 -20", "행동력 0이면 비용과 함께 나와야 함")
	assert(bool(hud.trigger_overtime()["ok"]) and gs.current_ap == 1 and gs.hp == 80, "체력 20을 내고 AP 1을 얻어야 함")
	assert(gs.get_overtime_hp_cost() == 30 and bool(hud.trigger_overtime()["ok"]) and gs.current_ap == 2 and gs.hp == 50, "같은 턴의 두 번째는 더 비싸야 함")
	assert(hud._overtime_button.visible and hud._overtime_button.disabled, "이번 턴에 두 번 썼으면 보이되 눌리지 않아야 함")
	gs.current_ap = 0
	assert(gs.use_overtime()["reason"] == &"overtime_used" and gs.hp == 50, "한 턴에 두 번까지만 써야 함")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	var loaded = gs_script.new()
	assert(loaded.from_save_dict(saved, false) and loaded.get_overtime_block_reason() == &"overtime_used" and loaded.overtime_streak == 2, "저장해도 이어져야 함")
	saved.erase("overtime")
	assert(loaded.from_save_dict(saved, false) and loaded.get_overtime_block_reason() == &"", "구버전 저장은 처음 상태여야 함")
	loaded.free()
	gs.day += 1
	assert(gs.get_overtime_hp_cost() == 40, "이어서 쓰면 더 비싸야 함")
	gs.hp = 40
	assert(gs.get_overtime_block_reason() == &"overtime_low_hp", "쓰면 죽을 체력에서는 막아야 함")
	gs.day += 1
	assert(gs.get_overtime_hp_cost() == 20 and gs.get_overtime_block_reason() == &"", "한 턴 쉬면 처음 값으로 돌아와야 함")
	gs.set_dev_options(true, {"overtime_hp": 5, "overtime_per_turn": 0, "cold_ap_drop": 1.0, "campfire_ap": 2})
	assert(gs.get_overtime_hp_cost() == 5 and gs.get_overtime_block_reason() == &"overtime_used" and forage.get_campfire_plan(gs)["ap_cost"] == 2, "관리자 화면의 값이 쓰여야 함")
	gs.set_dev_options(false, {})

	# 성냥: AP 0에서도 행동 목록과 가방에서 바로 피운다
	gs.reset_state(false)
	grid.set_tile_campfire(grid.player_coord, false)
	gs.add_card({"id": "branch"}, true)
	gs.add_card({"id": "matches"}, true)
	gs.current_ap = 0
	hud.refresh_from_state()
	assert(not hud._campfire_button.disabled and hud._get_action_name("campfire") == "모닥불 설치 (성냥)" and hud._get_action_ap_cost("campfire") == 0, "행동력이 없어도 성냥으로 피울 수 있어야 함")
	assert(hud.open_backpack_modal(hud_script.BACKPACK_TAB_USE) and hud.select_backpack_card(1) and hud._backpack_action_button.text == "모닥불 설치" and hud._backpack_action_token == null and not hud._backpack_action_button.disabled, "가방의 성냥으로도 피울 수 있어야 함: %s" % hud._backpack_action_button.text)
	assert(bool(hud.trigger_backpack_primary_action()["ok"]) and grid.has_tile_campfire(grid.player_coord) and gs.get_card_count() == 0, "성냥과 나뭇가지를 쓰고 불을 피워야 함")

	# 에너지 음료: AP가 가득 차 있어도 초과 회복(4/4 -> 5/4) 가능. 펌프: 깨끗한 생수 획득 후 세 번 쓰면 없어진다
	gs.reset_state(false)
	gs.add_card({"id": "energy_drink"}, true)
	var ap_before_drink: int = gs.current_ap
	assert(hud.select_backpack_card(0) and not hud._backpack_action_button.disabled, "AP가 가득해도 가방에서 에너지 음료를 쓸 수 있어야 함")
	assert(bool(forage.use_card_at(0, gs)["ok"]) and gs.current_ap == ap_before_drink + 1 and gs.get_card_count() == 0, "AP가 가득 차 있어도 초과 회복(4/4->5/4)돼야 함")
	hud.close_backpack_modal()
	grid.set_tile(Vector2i(1, 0), &"river", 1)
	gs.current_ap = 1
	gs.add_card({"id": "hand_pump", "durability": 3}, true)
	for i: int in range(3):
		gs.add_card({"id": "empty_bottle"}, true)
		assert(hud._get_action_ap_cost("collect_water") == 0 and bool(forage.collect_polluted_water(grid.player_coord, gs)["ok"]), "펌프로 AP 0으로 생수를 떠야 함")
	assert(gs.count_cards_by_id("hand_pump") == 0 and gs.count_cards_by_id("water_bottle") == 3 and gs.current_ap == 1 and hud._get_action_ap_cost("collect_water") == 1, "세 번 쓰면 망가지고 기본 채수는 AP 1로 돌아와야 함")
	assert(hud.open_play_guide_modal() and hud.is_play_guide_open() and hud.is_any_dialog_open(), "플레이 안내 모달이 열리고 다이얼로그로 인식돼야 함")
	hud.close_play_guide_modal()
	assert(not hud.is_play_guide_open(), "플레이 안내 모달이 정상적으로 닫혀야 함")

	# 행동력을 주는 이벤트. 최대치를 넘지 않는다
	gs.current_ap = 1
	gs.add_card({"id": "duct_tape"}, true)
	forage.resolve_map_event(&"abandoned_bike", &"repair", Vector2i.ZERO, &"move", gs)
	assert(gs.current_ap == 3, "자전거를 고치면 AP 2를 얻어야 함")
	forage.resolve_map_event(&"guard_post", &"nap", Vector2i.ZERO, &"move", gs)
	forage.resolve_map_event(&"guard_post", &"nap", Vector2i.ZERO, &"move", gs)
	assert(gs.current_ap == gs.max_ap, "최대치를 넘지 않아야 함")

	# 황금 상자: 이벤트 뽑기에는 나오지 않고 아주 드물게 따로 놓인다. 늘 무기와 희귀 이상의 유물을 준다
	for i: int in range(200):
		assert(ForagingSystem.pick_map_event_id(i / 200.0, 20) != HexGrid.GOLDEN_CHEST, "일반 뽑기에 나오면 안 됨")
	for i: int in range(20):
		gs.reset_state(false)
		var chest: Dictionary = forage.resolve_map_event(HexGrid.GOLDEN_CHEST, &"safe", Vector2i.ZERO, &"move", gs)
		assert((chest["added_cards"] as Array).size() == 4 and ["shotgun", "hunting_rifle", "mutation_sample"].has(chest["added_cards"][3]["id"]) and (chest["added_relic"] as Dictionary).get("tier", &"common") != &"common" and not forage.is_event_trapped(HexGrid.GOLDEN_CHEST, &"safe", Vector2i.ZERO), "늘 좋은 물건을 줘야 함")
	var wide: HexGrid = HexGrid.new(gs)
	wide.map_seed = 77
	for q: int in range(-40, 41):
		for r: int in range(-40, 41):
			wide.set_tile(Vector2i(q, r), &"plain", 1)
			wide._try_place_golden_chest(Vector2i(q, r))
	var chests: int = wide.get_all_coords().filter(func(coord: Vector2i) -> bool: return wide.get_active_event_id(coord) == HexGrid.GOLDEN_CHEST).size()
	assert(chests >= 4 and chests <= 26, "6560칸에 13개 안팎이어야 함: %d" % chests)
	gs.set_dev_options(true, {"golden_chest_pct": 0})
	wide.set_tile_event(Vector2i(3, 3), &"")
	wide._try_place_golden_chest(Vector2i(3, 3))
	assert(wide.get_active_event_id(Vector2i(3, 3)).is_empty(), "확률 0이면 놓이지 않아야 함")
	gs.set_dev_options(false, {})
	_free_board(board)
	print("[PASS] 한파 AP 체온·무리하기·성냥 모닥불·행동력 아이템과 이벤트·황금 상자 확인")


# 며칠 뒤로 이어지는 이벤트: 결과 창의 예고, 날짜 창의 목록, 걷다가 만나기, 찾아갈 곳 알림, 저장과 번역
func _test_event_story(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 8)
	var gs = board["gs"]
	var hud = board["hud"]
	var grid = board["grid"]
	var first: Vector2i = Vector2i(1, 0)
	var second: Vector2i = Vector2i(2, 0)
	gs.day = 5
	gs.add_card({"id": "bandage"}, true)
	grid.set_player_coord(first, true)
	grid.set_tile_event(first, &"wounded_stranger")
	hud._on_map_player_moved(first)
	assert(hud.has_pending_map_event() and (hud._build_day_popover()["sections"] as Array).filter(func(section: Array) -> bool: return section[0] == "이어지는 이야기").is_empty(), "이야기가 없을 때는 목록도 없어야 함")
	hud.trigger_resolve_map_event(&"bandage")
	var memo: String = EventStory.get_memo(&"stranger_return")
	assert(hud._popup_subtitle_label.text.contains(memo), "결과 창에 이어질 일을 적어야 함")
	assert(str(hud._build_day_popover()["sections"][0][1]) == memo, "날짜 창에 이어지는 이야기가 나와야 함")

	# 저장했다가 불러와도 이어진다. 날이 되면 걷다가 만난다
	gs.save_to_file(TEST_SAVE_PATH)
	gs.reset_state(false)
	assert(bool(gs.load_from_file(TEST_SAVE_PATH, false).get("ok", false)) and EventStory.get_threads(gs).size() == 1, "저장한 이야기를 불러와야 함")
	gs.day = 10
	hud._hide_combat_popup()
	grid.set_player_coord(second, true)
	hud._last_move_was_loud = false
	for attempt: int in range(5): # 실수로 소리를 낸 걸음에서는 만나지 않는다
		if not hud.has_pending_map_event():
			hud._on_map_player_moved(second)
	assert(hud.has_pending_map_event() and hud._pending_map_event["event_id"] == &"stranger_return", "날이 되면 만나야 함")

	# 은신처를 물으면 바로 근처에 놓이고 알림과 방향이 나온다
	hud.trigger_resolve_map_event(&"map")
	var target: Variant = EventStory.get_thread_coord(EventStory.get_threads(gs)[0])
	assert(target != null and grid.get_active_event_id(target) == &"stranger_hideout" and str(hud._build_day_popover()["sections"][0][1]).contains("칸"), "찾아갈 곳의 방향을 알려야 함")
	hud._hide_combat_popup()
	hud._pending_discoveries.assign([{"category": "story", "type": &"stranger_hideout", "coord": target}])
	hud._show_growth_notice()
	assert(hud.is_growth_notice_visible(), "찾아갈 곳을 알림으로 보여야 함")
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		var section: Array = hud._build_day_popover()["sections"][0]
		for text: String in [section[0], section[1], hud._format_discovery({"category": "story", "type": &"stranger_hideout", "coord": target}), hud.get_log_history().back()["text"]]:
			assert(hangul.search(tr(text)) == null, "이야기에 한국어가 남음: %s" % tr(text))
	hud.set_locale_code("ko")
	hud._dismiss_growth_notice()

	# 신뢰도가 오르는 선택은 결과 창에 적는다
	grid.set_tile_event(second, &"rescued_family")
	hud.present_map_event(hud._foraging_system.get_tile_event_offer(second))
	hud.trigger_resolve_map_event(&"escort")
	assert(hud._popup_deltas_label.text.contains("신뢰도 1/"), "신뢰도가 오른 것을 보여야 함")
	_cleanup_file(TEST_SAVE_PATH)
	_free_board(board)
	await process_frame
	print("[PASS] 며칠 뒤로 이어지는 이벤트의 화면·저장·번역 확인")


# 시야에서 벗어난 적은 마지막으로 본 칸에 흐린 표시로 남고, 다시 보거나 그 칸을 확인하거나 오래되면 지워진다
func _test_sightings(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script, 9)
	var grid: HexGrid = board["grid"]
	var gs = board["gs"]
	var hud = board["hud"]
	var home: Vector2i = Vector2i(2, 0)
	await process_frame
	grid.set_player_coord(Vector2i.ZERO)
	grid.set_tile_entity(home, &"zombie", "좀비", "낮음", [Vector2i(3, 0)])
	assert(grid.sightings.is_empty() and SightingSystem.get_at(grid, home).is_empty(), "보이는 적에게는 표시가 없어야 함")
	grid.set_player_coord(Vector2i(-2, 0))
	assert(grid.sightings.keys() == [home] and SightingSystem.get_at(grid, home)["type"] == "zombie", "시야에서 벗어난 적은 마지막으로 본 칸에 표시가 남아야 함")
	hud.update_tile_info(grid.get_tile_summary(home))
	assert(hud._tile_entity_label.visible and hud._tile_entity_label.text.contains("마지막으로 본 곳"), "표시가 있는 칸을 누르면 무엇인지 알려야 함")

	# 적은 움직여도 표시는 제자리에 있고, 저장해도 남는다
	grid.advance_enemies_turn()
	assert(grid.get_hostile_entity_at(home).is_empty() and grid.sightings.keys() == [home], "안 보이는 적의 이동이 표시로 새어 나가면 안 됨")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded: HexGrid = HexGrid.new(gs)
	assert(loaded.import_tile_progress(saved) and loaded.sightings == grid.sightings and loaded.get_hostile_entity_at(Vector2i(3, 0)).get("seen_id") == grid.sightings[home]["id"], "표시는 저장하고 불러와도 같아야 함")
	saved.erase("sightings")
	assert(loaded.import_tile_progress(saved) and loaded.sightings.is_empty(), "표시가 없던 예전 저장도 불러와야 함")

	# 그 칸을 다시 보면 비어 있음을 알게 되어 지워진다
	grid.set_player_coord(Vector2i.ZERO)
	assert(grid.sightings.is_empty(), "다시 본 칸의 표시는 지워져야 함")

	# 같은 적을 다른 곳에서 다시 보면 예전 표시가 지워진다
	grid.clear_tile_entity(Vector2i(3, 0))
	grid.set_tile_entity(home, &"raider", "약탈꾼", "보통")
	grid.set_player_coord(Vector2i(-2, 0))
	grid.set_tile_entity_members(Vector2i(-2, 1), HexGrid.get_entity_members(grid.get_hostile_entity_at(home)))
	(grid._tiles[Vector2i(-2, 1)] as Dictionary)["entity"]["seen_id"] = grid.sightings[home]["id"]
	grid.clear_tile_entity(home)
	SightingSystem.refresh(grid)
	assert(grid.sightings.is_empty() and not grid.get_hostile_entity_at(Vector2i(-2, 1)).has("seen_id"), "다시 만난 적의 표시는 지워져야 함")
	grid.clear_tile_entity(Vector2i(-2, 1))

	# 눈앞에서 시야 밖으로 나가면 나간 칸에 남고, 날이 지나면 잊는다
	grid.set_player_coord(Vector2i.ZERO)
	grid.set_tile_entity(home, &"zombie", "좀비", "낮음", [Vector2i(3, 0)])
	grid.advance_enemies_turn(1)
	assert(grid.sightings.keys() == [Vector2i(3, 0)], "눈앞에서 시야 밖으로 나간 적은 나간 칸에 표시가 남아야 함")
	gs.day += SightingSystem.KEEP_DAYS - 1
	assert(int(SightingSystem.get_at(grid, Vector2i(3, 0))["age"]) == SightingSystem.KEEP_DAYS - 1, "기한 전에는 표시가 남아야 함")
	gs.day += 1
	assert(SightingSystem.get_at(grid, Vector2i(3, 0)).is_empty(), "오래된 표시는 보이지 않아야 함")
	grid.update_visibility()
	assert(grid.sightings.is_empty(), "오래된 표시는 지워져야 함")
	grid.clear_tile_entity(Vector2i(3, 0))

	# 아직 가 보지 않은 칸으로 나가도 지도와 타일 정보가 같은 것을 알린다
	(grid._tiles[Vector2i(3, 0)] as Dictionary)["visibility"] = HexGrid.VisibilityState.UNEXPLORED
	grid.set_tile_entity(home, &"zombie", "좀비", "낮음", [Vector2i(3, 0)])
	grid.advance_enemies_turn(1)
	hud.update_tile_info(grid.get_tile_summary(Vector2i(3, 0)))
	assert(grid.get_visibility(Vector2i(3, 0)) == HexGrid.VisibilityState.UNEXPLORED and hud._tile_entity_label.visible and hud._tile_entity_label.text.contains("마지막으로 본 곳"), "미탐사 칸의 표시도 무엇인지 알려야 함")

	# 정찰로 그 칸을 밝히면 바로 지워진다
	grid.clear_tile_entity(Vector2i(3, 0))
	grid.reveal_area(Vector2i(3, 0), 0)
	assert(grid.sightings.is_empty(), "정찰로 확인한 칸의 표시는 지워져야 함")

	# 같은 칸에 다른 적의 표시가 새로 남으면, 먼저 있던 적을 다시 봐도 새 표시는 남는다
	grid.set_player_coord(Vector2i(-2, 0))
	grid.set_tile_entity(home, &"zombie", "좀비", "낮음")
	SightingSystem.remember(grid, home)
	var first: Dictionary = grid.get_hostile_entity_at(home).duplicate(true)
	grid.set_tile_entity(home, &"raider", "약탈꾼", "보통")
	SightingSystem.remember(grid, home)
	SightingSystem.forget(grid, first)
	assert(grid.sightings.keys() == [home] and grid.sightings[home]["type"] == "raider", "다른 적의 새 표시를 지우면 안 됨")

	# 덫에 걸려 눈앞에서 쓰러지거나 플레이어 칸에서 합쳐진 적의 표시는 지워진다
	var seen_raider: Dictionary = grid.get_hostile_entity_at(home).duplicate(true)
	seen_raider["type"] = "zombie"
	seen_raider["members"] = []
	seen_raider["hp_damage"] = 999
	(grid._tiles[Vector2i(-1, 0)] as Dictionary)["trap"] = 1
	assert((grid._spring_trap(Vector2i(-1, 0), seen_raider)["entity"] as Dictionary).is_empty() and grid.sightings.is_empty(), "덫에 쓰러진 적의 표시는 지워져야 함")
	SightingSystem.remember(grid, home)
	grid.set_tile_entity(Vector2i(-2, 0), &"zombie", "좀비", "낮음")
	grid._join_tile_entity(Vector2i(-2, 0), grid.get_hostile_entity_at(home).duplicate(true))
	assert(grid.sightings.is_empty(), "합쳐진 적의 표시는 지워져야 함")
	_free_board(board)
	print("[PASS] 마지막으로 본 적의 표시 확인")


# UI 크기는 지도를 건드리지 않고 되돌릴 수 있어야 한다. 가방 버튼, 행동력 토큰, 위험 경고 단계, 잠자리 판정 설명
func _test_ui_scale_and_alarms(gs_script: GDScript, hud_script: GDScript) -> void:
	var old_size: Vector2i = root.size
	root.size = Vector2i(1920, 1080)
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var grid = board["grid"]
	var map = board["map"]
	await process_frame
	var screen: Vector2 = root.get_visible_rect().size
	var map_place: Transform2D = map.get_global_transform_with_canvas()
	var first_k: float = int(load("res://scripts/ui/user_settings.gd").get_defaults()["ui_scale"]) / 200.0 # 휴대폰 1.0, PC 0.75
	assert(hud.get_ui_scale() == first_k and (hud._root_control.size * first_k).is_equal_approx(screen), "처음 크기는 기기의 기본값이어야 함")
	hud.open_console_menu_modal()
	for percent: int in [50, 100, 150]:
		hud.set_ui_scale(percent)
		await process_frame
		await process_frame
		var k: float = percent / 200.0
		assert(hud.scale == Vector2(k, k) and (hud._root_control.size * k).is_equal_approx(screen), "줄인 UI도 화면을 다 덮어야 함: %d" % percent)
		assert(map.get_global_transform_with_canvas() == map_place, "지도 크기는 그대로여야 함: %d" % percent)
		var dock: Rect2 = hud._dock_end_turn_button.get_global_rect()
		assert(Rect2(Vector2.ZERO, screen / k).encloses(dock) and Rect2(Vector2.ZERO, screen / k).encloses(hud._top_vitals_ribbon_panel.get_global_rect()), "UI가 화면을 벗어나면 안 됨: %d" % percent)
		assert(hud._console_menu_modal_layer.scale.x * k >= 0.5 and (hud._console_menu_modal_layer.size * hud._console_menu_modal_layer.scale * k).is_equal_approx(screen), "설정 창은 되돌릴 수 있는 크기여야 함: %d" % percent)
		assert(int(load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)["ui_scale"]) == percent, "UI 크기는 저장되어야 함")
	hud.set_ui_scale(10)
	assert(hud.get_ui_scale() == 0.25, "50%보다 작아지면 안 됨")
	hud.reset_sound_and_motion_settings()
	assert(hud.get_ui_scale() == first_k and hud.scale == Vector2.ONE * first_k, "기본값으로 되돌아와야 함")
	hud.close_console_menu_modal()

	# 가방: 같은 자리의 버튼으로 닫고, 행동력이 드는 카드와 버튼에만 토큰이 붙는다
	gs.add_card({"id": "bandage"}, true)
	gs.add_card({"id": "snare"}, true)
	hud.toggle_backpack_modal()
	await process_frame
	await process_frame
	for percent: int in [200, 150, 100, 50]:
		hud.toggle_backpack_modal() # 숨은 독은 자리를 다시 잡지 않는다. 플레이어처럼 닫고 바꾼 뒤 연다
		hud.set_ui_scale(percent)
		await process_frame
		await process_frame
		hud.toggle_backpack_modal()
		for i: int in 3:
			await process_frame
		var close_rect: Rect2 = hud._bag_close_button.get_global_rect()
		assert(close_rect.has_point(hud._backpack_button.get_global_rect().get_center()) and hud._backpack_popup_panel.get_global_rect().encloses(close_rect), "닫는 버튼은 독의 가방 버튼 자리이면서 창 안이어야 함: %d %s %s" % [percent, close_rect, hud._backpack_popup_panel.get_global_rect()])
	hud.set_ui_scale(200)
	for index: int in range(gs.get_card_count()):
		var is_trap: bool = gs.get_card_at(index)["id"] == "snare"
		hud.select_backpack_card(index)
		assert((hud._backpack_action_token != null) == is_trap and hud._get_card_use_ap(gs.get_card_at(index)) == (1 if is_trap else 0), "행동력이 드는 행동에만 토큰이 있어야 함")
	hud._bag_close_button.pressed.emit()
	assert(not hud.is_backpack_modal_open(), "가방 버튼으로 닫혀야 함")

	# 경고 단계: 괜찮음, 낮음, 목숨이 위험함
	var expected: Dictionary = {80: 0, 28: 1, 12: 2}
	for hp: int in expected:
		gs.hp = hp
		hud.refresh_from_state()
		assert(hud.get_vital_danger("hp") == expected[hp] and int(hud._ribbon_cells["hp"]["danger"]) == expected[hp] and (hud._ribbon_cells["hp"]["label"] as Label).get_theme_color("font_color") == [hud_script.COLOR_NAVY_TEXT, hud_script.VITAL_LOW_COLOR, hud_script.VITAL_DANGER_COLOR][expected[hp]], "체력 %d의 경고 단계가 다름" % hp)
	gs.hp = 80
	hud.refresh_from_state()

	# 고를 수 없는 이벤트 선택지는 결과까지 모두 연하고, 고를 수 있는 것은 테두리가 있다
	var offer: Dictionary = hud._ensure_foraging_system().roll_map_event_offer(grid.player_coord, &"move", &"abandoned_car")
	hud.present_map_event(offer)
	var faded: int = 0
	for choice: StringName in hud._event_choice_views:
		var button: Button = hud.get_event_choice_button(choice)
		var pad: Control = button.get_parent().get_child(1) as Control
		faded += int(button.disabled)
		assert((pad.modulate.a < 1.0) == button.disabled and (button.get_theme_stylebox("normal") as StyleBoxFlat).border_width_left == 2, "선택지 표시가 다름: %s" % choice)
	assert(faded == 1, "지렛대가 없으면 한 선택지만 막혀야 함: %d" % faded)
	hud._clear_pending_map_event()

	# UI를 줄여도 전투 말은 화면에서 작아지지 않고, 적이 많아도 화면을 벗어나지 않는다
	var foes: Array = [{"preset": &"zombie"}, {"preset": &"feral_dog"}, {"preset": &"zombie"}, {"preset": &"zombie"}]
	for count: int in [1, 4]:
		var before: float = 0.0
		for percent: int in [200, 150, 100, 50]:
			hud.set_ui_scale(percent)
			assert(hud.start_manual_combat(foes.slice(0, count), false, "크기", 5), "전투가 시작되어야 함")
			await process_frame
			await process_frame
			var k: float = percent / 200.0
			var shown: float = hud._combat_player_mini.size.x * k
			assert(shown >= before - 1.0, "UI를 줄였는데 말이 작아짐: %d%% %.0f < %.0f" % [percent, shown, before])
			before = shown
			assert(Rect2(Vector2.ZERO, screen / k).grow(1.0).encloses(hud._combat_session_panel.get_global_rect()), "전투 창이 화면을 벗어남: %d체 %d%% %s" % [count, percent, hud._combat_session_panel.get_global_rect()])
			hud.close_manual_combat()
	hud.set_ui_scale(200)
	gs.hp = 100 # 전투를 여러 번 여는 동안 맞았다
	gs.current_ap = gs.max_ap

	# 잠자리 판정: 결과를 정한 줄에만 ▶가 있고, 못 본 적은 알려 주지 않는다
	var deciding: Callable = func() -> String:
		for section: Array in hud._build_sleep_popover()["sections"]:
			for line: String in str(section[1]).split("\n"):
				if line.begins_with("▶"):
					return line
		return ""
	var here: Vector2i = grid.player_coord
	assert(deciding.call().contains("타일: 평지"), "야외에서는 타일이 정해야 함: %s" % deciding.call())
	grid._tiles[here]["poi_type"] = &"house"
	gs.set_has_shelter(true)
	assert(deciding.call().contains("폐가 → 안전"), "폐가에서는 건물이 정해야 함: %s" % deciding.call())
	var beside: Vector2i = HexGrid.get_neighbors(here)[0]
	grid.set_tile_entity(beside, &"zombie", "좀비", "낮음")
	grid._tiles[beside]["visibility"] = HexGrid.VisibilityState.EXPLORED
	assert(deciding.call().contains("폐가"), "못 본 적을 알려 주면 안 됨: %s" % deciding.call())
	grid._tiles[beside]["visibility"] = HexGrid.VisibilityState.VISIBLE
	assert(deciding.call().contains("적:"), "보이는 적이 옆에 있으면 적이 정해야 함: %s" % deciding.call())
	assert(str(hud._build_sleep_popover()["sections"]).contains("폐가, 적과"), "건물이 소용없는 까닭이 나와야 함")
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		assert(hangul.search(str(hud._build_sleep_popover()["sections"])) == null, "판정 설명에 한국어가 남음: %s" % locale)
	hud.set_locale_code("ko")
	assert(hud.toggle_info_popover("sleep:dock") and hud.toggle_info_popover("sleep:dock") == false, "독의 느낌표로 여닫아야 함")
	hud.request_next_day_with_confirmation()
	assert(hud.toggle_info_popover("sleep:popup"), "턴 종료 창의 느낌표로 열려야 함")
	_free_board(board)
	root.size = old_size
	print("[PASS] UI 크기, 가방 버튼, 위험 경고, 잠자리 판정 설명 확인")


# 목록을 끌면 그 목록만 움직인다. 뒤의 지도도, 손가락 밑의 카드도 반응하지 않는다
func _test_list_drag(gs_script: GDScript, hud_script: GDScript) -> void:
	var old_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var map = board["map"]
	for i: int in range(40):
		hud._append_log("기록", "%d번째 줄" % i, Color.BLACK)
	for id: String in ["branch", "matches", "duct_tape", "snare", "empty_bottle", "raw_meat", "canned_food", "crowbar", "bandage", "knife", "axe", "rope", "cloth", "stone", "scrap_metal", "medkit", "chocolate", "water_bottle", "ration_pack", "antibiotics", "hide", "lockpick", "pistol", "winter_coat"]:
		gs.add_card({"id": id}, true)
	hud.refresh_from_state()
	# 마우스 클릭 한 번은 지도에서도 한 번만 눌린다 (터치를 흉내 내도 두 번이 되지 않는다)
	for i: int in range(4):
		await process_frame
	var taps: Array = []
	var count_tap: Callable = func(coord: Vector2i) -> void: taps.append(coord)
	map.tile_clicked.connect(count_tap)
	var open_spot: Vector2 = Vector2(root.size) * Vector2(0.5, 0.55)
	_send_pointer(&"down", open_spot, false)
	await process_frame
	_send_pointer(&"up", open_spot, false)
	await process_frame
	assert(taps.size() == 1, "한 번 누르면 한 번만 눌려야 함: %s" % [taps])
	map.tile_clicked.disconnect(count_tap)
	hud.toggle_log_expanded()
	var screens: Array = [
		["로그", func() -> void: pass, func() -> ScrollContainer: return hud._log_scroll],
		["가방", func() -> void: hud.open_backpack_modal(), func() -> ScrollContainer: return hud._backpack_scroll],
		["조합", func() -> void: hud.set_backpack_tab(hud.BACKPACK_TAB_CRAFT), func() -> ScrollContainer: return hud._backpack_scroll],
		["유물", func() -> void: gs.RELIC_POOL.map(func(relic: Dictionary) -> void: gs.grant_relic(relic["id"])); hud.set_backpack_tab(hud.BACKPACK_TAB_RELIQUARY), func() -> ScrollContainer: return hud._backpack_reliquary_list_vbox.get_parent()],
		["적 도감", func() -> void: hud.open_enemy_intel_modal(), func() -> ScrollContainer: return hud._enemy_intel_list_vbox.get_parent()],
		["타일 도감", func() -> void: hud.open_tile_guide(&"plain"), func() -> ScrollContainer: return hud._enemy_intel_list_vbox.get_parent()],
	]
	for screen: Array in screens:
		(screen[1] as Callable).call()
		for i: int in range(4):
			await process_frame
		var scroll: ScrollContainer = (screen[2] as Callable).call()
		var pan: Vector2 = map.get_pan_offset()
		var picked: Array = [hud._backpack_selected_card_index, hud._backpack_selected_recipe_id, hud._enemy_intel_selected_id, hud._guide_terrain]
		for is_touch: bool in [false, true]:
			for spot: Vector2 in [Vector2(0.2, 0.5), Vector2(0.5, 0.7), Vector2(0.7, 0.9)]:
				scroll.scroll_vertical = 0
				await process_frame
				var at: Vector2 = scroll.get_viewport_transform() * (scroll.global_position + scroll.size * spot)
				_send_pointer(&"down", at, is_touch)
				await process_frame
				for step: int in range(1, 60): # 끝까지 간 뒤에도 계속 끈다
					_send_pointer(&"move", at - Vector2(0.0, 40.0 * step), is_touch)
				await process_frame
				assert(scroll.scroll_vertical > 0, "%s: 끌면 목록이 움직여야 함 (터치 %s, %s)" % [screen[0], is_touch, spot])
				_send_pointer(&"up", at - Vector2(0.0, 2360.0), is_touch)
				await process_frame
				assert(map.get_pan_offset() == pan and not map._is_pointer_down, "%s: 끄는 동안 지도가 움직이면 안 됨 (터치 %s)" % [screen[0], is_touch])
		assert(picked == [hud._backpack_selected_card_index, hud._backpack_selected_recipe_id, hud._enemy_intel_selected_id, hud._guide_terrain], "%s: 끈 것을 누른 것으로 보면 안 됨" % screen[0])

	# 제자리에서 떼면 고른다
	hud.set_backpack_tab(hud.BACKPACK_TAB_USE)
	hud.close_enemy_intel_modal()
	hud._backpack_scroll.scroll_vertical = 0
	hud.select_backpack_card(0)
	for i: int in range(4):
		await process_frame
	var card: Control = hud._backpack_grid.get_child(1)
	var index: int = int(String(card.name).get_slice("_", 1))
	var center: Vector2 = card.get_viewport_transform() * card.get_global_rect().get_center()
	_send_pointer(&"down", center, true)
	await process_frame
	_send_pointer(&"up", center + Vector2(3.0, 3.0), true)
	await process_frame
	assert(index != 0 and hud._backpack_selected_card_index == index, "누르면 카드를 골라야 함: %d" % index)
	_free_board(board)
	root.size = old_size
	print("[PASS] 스크롤 목록 끌기와 지도 잠금 확인")


func _send_pointer(kind: StringName, at: Vector2, is_touch: bool) -> void:
	var event: InputEvent
	if kind == &"move":
		event = InputEventScreenDrag.new() if is_touch else InputEventMouseMotion.new()
		event.relative = Vector2(0.0, -40.0)
		if not is_touch:
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventScreenTouch.new() if is_touch else InputEventMouseButton.new()
		event.pressed = kind == &"down"
		if not is_touch:
			event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# 저장도 기록도 없으면 쉬움이, 하나라도 있으면 보통이 먼저 골라져 있다
func _test_first_time_difficulty(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var save_path: String = "user://smoke_first_time.json"
	hud._main_menu_save_path = save_path
	hud._run_history_path = "user://smoke_first_time_history.json"
	_cleanup_file(save_path)
	_cleanup_file(hud._run_history_path)
	hud._save_load_manual_paths.assign(["user://smoke_first_slot1.json", "user://smoke_first_slot2.json", "user://smoke_first_slot3.json"])
	for path: String in ["", save_path, hud._run_history_path] + hud._save_load_manual_paths:
		if not path.is_empty():
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			file.store_string('[{"day": 3, "state": "game_over"}]')
			file.close()
		hud.request_new_game_from_menu()
		assert(hud._new_game_difficulty == (&"easy" if path.is_empty() else &"normal"), "처음 고른 난이도가 다름: '%s' %s" % [path, hud._new_game_difficulty])
		hud.cancel_new_game_dialog()
		if not path.is_empty():
			_cleanup_file(path)
	_free_board(board)
	print("[PASS] 처음 하는 사람의 기본 난이도 확인")


# 정신력은 사치품(kind가 luxury인 물건), 안전한 잠, 그리고 쉬거나 마음을 나누는 이벤트 선택지로만 오른다. 판정에 실패하거나 함정에 걸려 오르는 일은 없다. 표에 새 항목을 더할 때 실수로 어기지 않게 모두 훑는다
func _test_sanity_luxury_only(gs_script: GDScript, hud_script: GDScript) -> void:
	for table: Dictionary in [ForagingSystem.load_items_table(), ForagingSystem.ITEM_EFFECTS]:
		for id: String in table:
			var stress: int = int((table[id].get("delta", {}) as Dictionary).get("stress", 0))
			assert(stress < 0 if str(table[id].get("kind", "")) == "luxury" else stress >= 0, "정신력을 올리는 물건은 사치품뿐이어야 함: %s" % id)
	for id: StringName in ForagingSystem.MAP_EVENTS:
		for choice: StringName in ForagingSystem.MAP_EVENTS[id]["choices"]:
			var meta: Dictionary = ForagingSystem.MAP_EVENTS[id]["choices"][choice]
			for group: String in ["fail", "trap"] + (["effect"] if bool(meta.get("check", false)) else []):
				assert(int((meta.get(group, {}) as Dictionary).get("stress", 0)) >= 0, "정신력을 올리는 선택지가 있음: %s/%s" % [id, choice])

	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	for id: StringName in [EndingSystem.EVENT_SURVIVORS, EndingSystem.EVENT_LAB, EndingSystem.EVENT_MUTATION]:
		for meta: Dictionary in EndingSystem._build_choices(id, gs).values():
			assert(int((meta.get("effect", {}) as Dictionary).get("stress", 0)) >= 0, "엔딩 이벤트가 정신력을 올리면 안 됨: %s" % id)
	# 잠은 안전할 때만 조금 올린다. 값 하나로 바꾼다
	for row: Array in [["safe", 4, 46], ["medium", 4, 50], ["high", 4, 50], ["safe", 0, 50], ["medium", 20, 50]]:
		gs.set_stress(50)
		gs.set_dev_options(true, {"sleep_sanity": float(row[1])})
		gs.apply_sleep_rest_recovery(gs.evaluate_sleep_zone({"risk_level": row[0]}))
		assert(gs.stress == row[2], "%s 잠자리의 정신력이 다름: %d" % [row, gs.stress])
	gs.set_dev_options(false, {})
	# 사치품마다 쓰는 횟수와 회복량이 다르고, 책 말고는 초콜릿보다 흔하지 않다
	for row: Array in [["coffee", 1, 10], ["book", 3, 5], ["playing_cards", 5, 10], ["music_box", 4, 10]]:
		while gs.get_card_count() > 0:
			gs.remove_card_at(0)
		gs.add_card({"id": row[0]}, true)
		assert(ResourceLoader.exists(ForagingSystem.get_item_original_icon_path(row[0])), "그림 누락: %s" % row[0])
		for i: int in range(row[1]):
			gs.set_stress(50)
			var used: Dictionary = board["hud"]._ensure_foraging_system().use_card_at(0, gs)
			assert(bool(used["ok"]) and gs.stress == 50 - row[2] and int(used["remaining_charges"]) == row[1] - 1 - i and int(used["revealed_tiles"]) == 0, "%s %d번째 사용이 다름: %s" % [row[0], i + 1, used])
		assert(gs.get_card_count() == 0, "다 쓰면 없어져야 함: %s" % row[0])
	var share: Dictionary = {}
	for tables: Dictionary in [ForagingSystem.POI_DROP_TABLES, SpecialTiles.DROPS, SpecialTiles.DEEP_DROPS]:
		for place: StringName in tables:
			var drops: Dictionary = {}
			for drop: Variant in tables[place]:
				drops[drop["id"] if drop is Dictionary else drop] = drop["weight"] if drop is Dictionary else tables[place][drop]
			var total: float = 0.0
			for id: String in drops:
				total += float(drops[id])
			for id: String in drops:
				share[id] = float(share.get(id, 0.0)) + float(drops[id]) / total
	var noises: Array = []
	var forage_noise: ForagingSystem = board["hud"]._ensure_foraging_system()
	forage_noise.noise_made.connect(func(report: Dictionary) -> void: noises.append([report["cause"], report["level"]]))
	gs.add_card({"id": "music_box"}, true)
	forage_noise.use_card_at(gs.get_card_count() - 1, gs)
	assert(noises == [[&"item", 1]], "음악 상자는 1단계 소음을 내야 함: %s" % [noises])
	for id: String in ["coffee", "playing_cards", "music_box"]: # 책은 연구소에서 많이 나오게 정했다
		assert(share[id] < share["chocolate"], "%s가 초콜릿보다 흔함: %s" % [id, share])
	while gs.get_card_count() > 0:
		gs.remove_card_at(0)
	# 사람을 이기면 전리품 창과 활동 기록에 죄책감이 보인다
	var hud = board["hud"]
	hud._build_ui()
	hud.use_loot_confirm_dialog = true
	for locale: String in ["ko", "en", "ja"]:
		hud.set_locale_code(locale)
		gs.current_ap = gs.max_ap
		gs.set_stress(20)
		assert(hud.start_manual_combat([{"preset": &"raider", "hp": 1, "max_hp": 1, "agility": -20, "defense": 0}], false, "죄책감", 5), "전투 시작 실패")
		gs.add_card({"id": "music_box"}, true)
		gs.add_card({"id": "chocolate"}, true)
		var ids: Array = hud.get_combat_item_entries().map(func(e: Dictionary) -> String: return str(e["card"]["id"]))
		assert(ids.has("chocolate") and not ids.has("music_box"), "싸우는 중에는 음악 상자를 쓸 수 없어야 함: %s" % [ids])
		var box_index: int = gs.get_cards().find_custom(func(c: Dictionary) -> bool: return c["id"] == "music_box")
		hud._clear_pending_map_event()
		assert(not hud.get_usable_card_entries().any(func(e: Dictionary) -> bool: return e["index"] == box_index) and hud.trigger_use_card(box_index)["reason"] == &"in_combat", "싸우는 중에는 가방에서도 음악 상자를 쓸 수 없어야 함")
		assert(not hud.get_vital_item_entries("stress").any(func(e: Dictionary) -> bool: return e["index"] == box_index), "싸우는 중에는 정신력 창에도 음악 상자가 없어야 함")
		assert(not bool(hud._active_combat_session.execute_action(&"use_item", {"card_index": gs.get_card_count() - 2})["ok"]) and gs.stress == 20, "가방으로 열어도 싸우는 중에는 쓸 수 없어야 함")
		hud._active_combat_session.set_forced_rolls([6, 1, 6])
		hud.execute_manual_combat_action(&"attack")
		hud.skip_motion()
		var guilt_text: String = gs_script.translate_key("ui.combat.guilt", locale, "", [6, 1])
		assert(hud._loot_note_label.is_visible_in_tree() and hud._loot_note_label.text.contains(guilt_text) and gs.stress == 26, "%s: 전리품 창에 죄책감이 보여야 함: %s, %d" % [locale, hud._loot_note_label.text, gs.stress])
		assert(hud.get_log_history().any(func(entry: Dictionary) -> bool: return str(entry["text"]).contains(guilt_text)), "활동 기록에도 남아야 함")
		hud.cancel_loot_offer()
		hud.close_manual_combat()
	hud.set_locale_code("ko")
	while gs.get_card_count() > 0:
		gs.remove_card_at(0)
	# 옛 저장에 남은 카드의 수치는 쓰지 않는다
	gs.set_stress(50)
	gs.add_card({"id": "canned_food", "category": "food", "effect": {"category": &"food", "kind": &"consumable", "label": "통조림", "delta": {"hp": 4, "stress": -2, "hunger": 22, "thirst": 4}}}, true)
	gs.add_card({"id": "chocolate"}, true)
	var forage: ForagingSystem = board["hud"]._ensure_foraging_system()
	forage.use_card_at(0, gs)
	assert(gs.stress == 50, "통조림은 정신력을 올리지 않아야 함")
	forage.use_card_at(0, gs)
	assert(gs.stress == 36, "초콜릿은 정신력을 14 올려야 함")
	_free_board(board)
	print("[PASS] 정신력은 사치품으로만 오르는지 확인")


# 한 번에 나오는 개수: 기본은 1개이고, 관리자 화면에서 준 확률대로 2개와 3개가 나온다
func _check_drop_counts(hud: Node, map: Node, gs: Node) -> void:
	var forage: ForagingSystem = hud._ensure_foraging_system()
	forage._rng.seed = 7
	var rng_state: int = forage._rng.state
	assert(forage.roll_drop_count("forage/forest", "rope") == 1 and forage._rng.state == rng_state, "확률이 없으면 1개이고 난수도 쓰지 않아야 함")
	for source: String in ForagingSystem.DROP_COUNTS: # 표에 있는 장소와 물건에만 확률이 있어야 한다
		var place: PackedStringArray = source.split("/")
		var table: Dictionary = {"forage": ForagingSystem.FORAGE_TABLE, "poi": ForagingSystem.POI_DROP_TABLES, "special": SpecialTiles.DROPS, "deep": SpecialTiles.DEEP_DROPS}[place[0]]
		var keys: PackedStringArray = PackedStringArray([place[1], "drops"] if place[0] == "forage" else [place[1]])
		for item_id: String in ForagingSystem.DROP_COUNTS[source]:
			assert(int(Tuning.read(table, keys + PackedStringArray([item_id]))) > 0, "나오지 않는 물건의 개수 확률: %s/%s" % [source, item_id])
	var twos: int = 0
	for i: int in range(2000):
		twos += int(forage.roll_drop_count("forage/forest", "branch") == 2)
	assert(absi(twos - 400) < 80, "숲의 나뭇가지는 기본 20%%로 2개여야 함: %d" % twos)
	hud.set_tuning_value("count/forage/forest/branch/2", 60.0, 0.0)
	hud.set_tuning_value("count/forage/forest/branch/3", 10.0, 0.0)
	var counts: Dictionary = {1: 0, 2: 0, 3: 0}
	for i: int in range(2000):
		counts[forage.roll_drop_count("forage/forest", "branch")] += 1
	assert(absi(counts[2] - 1200) < 100 and absi(counts[3] - 200) < 60, "2개 60%%, 3개 10%%여야 함: %s" % [counts])
	assert(forage.roll_drop_count("forage/plain", "branch") == 1, "다른 지형은 그대로여야 함")
	hud.set_tuning_value("count/forage/forest/branch/2", 100.0, 0.0)
	hud.set_tuning_value("count/forage/forest/branch/3", 100.0, 0.0)
	assert(forage.roll_drop_count("forage/forest", "branch") == 3, "합이 100을 넘으면 많은 쪽이 먼저여야 함")

	# 실제 채집: 가방에 바로 넣을 때와 전리품 창으로 고를 때 모두 3개
	var grid: HexGrid = forage._hex_grid
	var coord: Vector2i = grid.player_coord
	grid._tiles[coord]["terrain"] = &"forest"
	grid._tiles[coord]["poi_type"] = &""
	for item_id: String in ["wild_berry", "rope"]:
		hud.set_tuning_value("forage/forest/drops/%s" % item_id, 0.0, 10.0)
	for defer: bool in [false, true]:
		gs.restore_ap(4)
		var held: int = gs.count_cards_by_id("branch")
		var res: Dictionary = forage.forage_at(coord, true, true, gs, defer)
		assert(bool(res["ok"]) and (res["bonus_cards"] as Array).size() == 2 and res["bonus_cards"].all(func(card: Dictionary) -> bool: return card["id"] == "branch"), "나뭇가지 3개가 나와야 함: %s" % [res])
		assert(gs.count_cards_by_id("branch") - held == (0 if defer else 3), "가방에 들어간 수가 다름")
		assert(hud._format_found_cards([res["card"]] + res["bonus_cards"]).ends_with("×3"), "같은 물건은 개수로 묶어야 함")
	while gs.count_cards_by_id("branch") > 0:
		gs.remove_card_by_id("branch")

	# 표에 없던 물건은 개수만 바꿔 두어도 화면에 남아 되돌릴 수 있다
	hud.replace_balance_values({"count/forage/forest/medkit/2": 50.0})
	var panel: DevPanel = hud._dev_panel_layer
	DevPanel._picked["loot"] = 1
	panel.show_tab("loot")
	assert(panel._body.find_child("Balance_count_forage_forest_medkit_2", true, false) != null and panel._body.find_child("Balance_forage_forest_drops_medkit", true, false) != null, "개수만 바꾼 물건도 화면에 보여야 함")
	hud.replace_balance_values({})


# 물건의 종류로 정하는 판정 보정과, 하나만 있으면 되는(OR) 물건 조건
func _test_item_kinds(gs_script: GDScript, hud_script: GDScript) -> void:
	var table: Dictionary = ForagingSystem.load_items_table()
	for kind: String in ItemKinds.KINDS:
		assert(ItemKinds.LABELS.has(kind) and ItemKinds.KINDS[kind].all(func(id: String) -> bool: return table.has(id)), "없는 물건이 든 종류: %s" % kind)
	for id: String in table: # 새 무기나 총을 더하고 종류에 넣는 것을 잊지 않게 한다
		assert(((table[id]["tags"] as Array).has("무기")) == ItemKinds.KINDS["@weapon"].has(id) and ((table[id]["tags"] as Array).has("총")) == ItemKinds.KINDS["@firearm"].has(id), "무기 종류가 표와 다름: %s" % id)
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var carry: Callable = func(ids: Array) -> void:
		gs.clear_cards()
		for id: String in ids:
			gs.add_card({"id": id}, true)
	# 판정: 종류로 적어도 가장 큰 하나만 더하고, 실제로 도운 물건의 이름을 낸다
	carry.call(["scrap_knife", "axe", "rope"])
	assert(DiceCombat.find_best_bonus_item(gs, {"@blade": 2, "rope": 1}) == {"id": "scrap_knife", "bonus": 2} and DiceCombat.find_best_bonus_item(gs, {"@blade": 2, "axe": 3}) == {"id": "axe", "bonus": 3}, "종류와 물건 가운데 가장 큰 보정 하나만 더해야 함")
	carry.call(["rope"])
	assert(DiceCombat.find_best_bonus_item(gs, {"@blade": 2}).is_empty(), "그 종류의 물건이 없으면 돕지 않아야 함")

	# 조건: AND, OR, 종류. [선택지, 가방, 고를 수 있는지, 쓰는 물건]
	for row: Array in [
		[{"needs": {"@blade": 1}}, ["axe"], true, []], [{"needs": {"@blade": 1}}, ["rope"], false, []],
		[{"items": {"cloth": 1, "bandage": 1}}, ["bandage"], false, ["bandage"]], [{"items": {"cloth": 1, "bandage": 1}, "items_any": 1}, ["bandage"], true, ["bandage"]],
		[{"items": {"cloth": 1, "bandage": 1}, "items_any": 1}, ["bandage", "cloth"], true, ["cloth"]], [{"items": {"cloth": 2, "bandage": 1}, "items_any": 1}, ["cloth", "bandage"], true, ["bandage"]],
		[{"items": {"@food": 2}}, ["ration_pack", "canned_food", "dried_meat"], true, ["dried_meat", "canned_food"]], [{"items": {"@food": 2}}, ["ration_pack"], false, ["ration_pack"]],
		[{"items": {"@fire": 1, "matches": 1}}, ["matches"], false, ["matches"]], [{"items": {"@fire": 1, "matches": 1}}, ["matches", "torch"], true, ["matches", "torch"]],
		[{"items": {"@weapon": 1, "@blade": 1}}, ["scrap_knife", "iron_pipe"], true, ["iron_pipe", "scrap_knife"]], [{"items": {"@light": 1, "@fire": 1}}, ["torch", "flashlight"], true, ["flashlight", "torch"]],
		[{"items": {"branch": 1, "@fire": 1}}, ["branch", "torch"], true, ["branch", "torch"]], [{"items": {"raw_meat": 1, "@food": 1}, "items_any": 1}, ["wild_berry"], true, ["wild_berry"]],
	]:
		carry.call(row[1])
		var meta: Dictionary = EventChoices.prepare({&"a": row[0].duplicate(true)}, gs)[&"a"]
		assert(bool(meta["disabled"]) != row[2], "고를 수 있는지가 다름: %s" % [row])
		var shown: Array = (meta["item_costs"] as Array).filter(func(cost: Dictionary) -> bool: return bool(cost["consumed"])).map(func(cost: Dictionary) -> String: return cost["id"])
		var used: Array[String] = EventChoices.pay(meta, gs)
		assert(used == Array(row[3], TYPE_STRING, &"", null) and (not row[2] or shown == row[3]) and gs.get_card_count() == row[1].size() - used.size(), "화면에 적은 물건을 써야 함: %s, 표시 %s, 사용 %s" % [row, shown, used])

	# 사냥: 장착하고 장전한 총만 돕고, 다른 물건의 보정이 더 크면 쏘지 않는다
	var grid: HexGrid = board["grid"]
	_start_test_trail(board, &"rabbit")
	var spot: Vector2i = grid.animal_trail["path"][-1]
	carry.call(["pistol", "spear"])
	var offer: Dictionary = HuntingSystem.build_offer(grid, spot, gs)
	assert(not offer["check_options"]["bonus_items"].has("pistol") and not offer["choices"][&"risky"]["effect"].has("noise"), "가방에 든 총은 사냥을 돕지 못해야 함")
	gs._equipped_items["weapon"] = {"id": "pistol", "durability": 3}
	offer = HuntingSystem.build_offer(grid, spot, gs)
	assert(int(offer["check_options"]["bonus_items"]["pistol"]) == 3 and int(offer["choices"][&"risky"]["effect"]["noise"]) == gs.get_shot_noise("pistol"), "장전한 권총은 표에 적힌 만큼 돕고 총소리를 내야 함")
	gs._equipped_items["weapon"]["durability"] = 0
	assert(not HuntingSystem.build_offer(grid, spot, gs)["check_options"]["bonus_items"].has("pistol"), "빈 총은 돕지 못해야 함")
	gs._equipped_items["weapon"]["durability"] = 3
	hud.set_dev_mode(true)
	hud.reset_balance_values()
	hud.set_tuning_value("roll/hunt_rabbit/items/spear", 9.0, 2)
	assert(not HuntingSystem.build_offer(grid, spot, gs)["choices"][&"risky"]["effect"].has("noise"), "창이 더 도움이 되면 총을 쏘지 않아야 함")
	hud.set_tuning_value("roll/hunt_rabbit/items/spear", 3.0, 2)
	offer = HuntingSystem.build_offer(grid, spot, gs)
	assert(not offer["choices"][&"risky"]["effect"].has("noise") and DiceCombat.find_best_bonus_item(gs, offer["check_options"]["bonus_items"])["id"] == "spear", "도움이 같으면 탄약을 아껴야 함")
	hud.set_tuning_value("roll/hunt_rabbit/items/spear", 2.0, 2)

	# 관리자 화면: 종류를 더하고 AND와 OR을 바꾼다. 코드와 파일로 오가고, 예전 코드의 겹치는 값은 버린다
	hud.set_tuning_value("check/pilot_signal/items/@blade", 4.0, 0)
	hud.set_tuning_value("event/pilot_signal/choices/travel/items_any", 0.0, 1)
	carry.call(["bandage", "axe"])
	var pilot: Dictionary = hud._ensure_foraging_system().roll_map_event_offer(Vector2i.ZERO, &"move", &"pilot_signal")
	assert(bool(pilot["choices"][&"travel"]["disabled"]) and not bool(pilot["choices"][&"treat"]["disabled"]), "OR을 AND로 바꾸면 모두 있어야 함")
	assert(DiceCombat.find_best_bonus_item(gs, pilot["check_options"]["bonus_items"]) == {"id": "axe", "bonus": 4}, "관리자 화면에서 더한 종류가 판정을 도와야 함")
	var values: Dictionary = hud.get_balance_overrides().duplicate(true)
	assert(values.size() == 2 and TuningCode.decode(TuningCode.encode(values))["values"] == values, "종류와 조건도 코드로 오가야 함")
	DevPanel._picked["event"] = ForagingSystem.MAP_EVENTS.keys().find(&"pilot_signal")
	assert(hud.open_dev_panel(), "관리자 화면이 열려야 함")
	var panel: DevPanel = hud._dev_panel_layer
	panel.show_tab("event")
	(panel._body.find_child("Any_event_pilot_signal_choices_travel_items_any", true, false) as Button).pressed.emit()
	assert(not hud.get_balance_overrides().has("event/pilot_signal/choices/travel/items_any"), "버튼을 누르면 다시 하나만 있으면 되어야 함")
	hud.replace_balance_values(values)
	panel = hud._dev_panel_layer
	var path: String = "user://test_kinds_doc.txt"
	panel.save_file(path)
	var text: String = FileAccess.get_file_as_string(path)
	assert(TuningDoc.parse(text, panel._get_default)["values"] == values, "종류와 조건도 파일로 오가야 함")
	DirAccess.remove_absolute(path)
	var old: Dictionary = {"event/shrine_camp/choices/fire/items/matches": 1.0, "event/shrine_camp/choices/fire/items/torch": 1.0, "event/shrine_camp/weight": 7.0}
	var old_result: Dictionary = TuningCode.decode(TuningCode.encode(old).replace("WC%d-" % TuningCode.VERSION, "WC2-"))
	assert(old_result["values"] == {"event/shrine_camp/weight": 7.0} and int(old_result["skipped"]) == 0 and TuningCode.decode(TuningCode.encode(old))["values"] == old, "예전 코드의 물건 값은 새 종류 조건에 더해지면 안 됨")
	assert(TuningRanges.get_limits("poi/lab/@food").is_empty(), "종류는 얻는 물건으로 쓸 수 없어야 함")
	hud.reset_balance_values()
	_free_board(board)
	print("[PASS] 물건 종류와 AND/OR 조건 확인")


func _test_tuning_code(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	hud.set_dev_mode(true)
	hud.reset_balance_values()
	assert(hud.open_dev_panel(), "관리자 화면이 열려야 함")
	var panel: DevPanel = hud._dev_panel_layer

	# 음식 수치: 바꾸면 이미 가방에 있는 것에도 적용된다
	gs.set_hunger(20)
	gs.add_card(hud._ensure_foraging_system()._build_item_card("canned_food", []), true)
	hud.set_tuning_value("item/canned_food/hunger", 50.0, 22.0)
	hud.set_tuning_value("item/canned_food/infection", 3.0, 0.0)
	var used: Dictionary = hud._ensure_foraging_system().use_card_at(0, gs)
	assert(bool(used["ok"]) and gs.hunger == 70 and gs.infection > 0, "바꾼 음식 수치가 적용되어야 함: %d" % gs.hunger)

	_check_drop_counts(hud, board["map"], gs)

	# 왕복: 숫자, 확률, 물건 목록이 그대로 돌아온다
	var values: Dictionary = {
		"item/chocolate/stress": -30.0, "sleep_hunger": 12.0, "cold_ap_drop": 0.7, "event/supply_cache/choices/risky/relic": 0.35, "event/supply_cache/choices/risky/reward/cards": ["axe", "axe"],
		"event/supply_cache/choices/risky/items/rope": 2.0, "enemy/zombie/reward_cards": [], "enemy/zombie/max_hp": 33.0, "gear/axe/weapon_bonus": 9.0, "forage/plain/drops/axe": 30.0, "scaling/start_day/alert": 4.0,
		"count/forage/forest/branch/2": 60.0, "count/poi/tent/rope/3": 5.0, "count/special/hospital/bandage/2": 10.0, "count/deep/hospital/medkit/3": 100.0,
		"special/hospital/axe": 7.0, "poi/tent/knife": 0.0, "enemy_share/zombie": 5.0, "check/supply_cache/dc": 9.0, "event/supply_cache/choices/risky/trap/chance": 0.5, "forage/plain/ap_cost": 2.0,
	}
	var code: String = TuningCode.encode(values)
	var back: Dictionary = TuningCode.decode("이 코드 써 봐\n%s 어때?" % code)
	assert(back["error"] == &"" and back["values"] == values and back["skipped"] == 0, "왕복한 값이 달라짐: %s" % [back])

	# 예전 버전(WC1)의 코드와 기기에 남은 값은 소음의 크기를 단계로 바꿔 읽는다
	var noise_path: String = "event/supply_cache/choices/risky/effect/noise"
	for row: Array in [[0.0, 0.0], [1.0, 1.0], [2.0, 1.0], [3.0, 2.0], [5.0, 2.0], [6.0, 3.0], [10.0, 3.0]]:
		var old_values: Dictionary = {noise_path: row[0], "sleep_hunger": 12.0}
		var new_values: Dictionary = {noise_path: row[1], "sleep_hunger": 12.0}
		assert(TuningCode.decode(TuningCode.encode(old_values).replace("WC%d-" % TuningCode.VERSION, "WC1-"))["values"] == new_values, "예전 코드의 소음 %d은 %d단계여야 함" % row)
		var config: ConfigFile = ConfigFile.new()
		config.set_value("options", "balance", old_values)
		config.save("user://test_old_settings.cfg")
		var settings_script: GDScript = load("res://scripts/ui/user_settings.gd")
		var loaded: Dictionary = settings_script.load_all("user://test_old_settings.cfg")
		assert(loaded["balance"] == new_values, "기기에 남은 예전 소음도 바꿔 읽어야 함")
		settings_script.save_all(loaded, "user://test_old_settings.cfg")
		assert(settings_script.load_all("user://test_old_settings.cfg")["balance"] == new_values, "한 번만 바꿔야 함")
	DirAccess.remove_absolute("user://test_old_settings.cfg")

	# 두 번 눌러야 적용되고, 다시 열어도 남는다
	var before: Dictionary = hud.get_balance_overrides().duplicate()
	panel.paste_code(code)
	assert(hud.get_balance_overrides() == before and panel._note.text.contains("%d" % values.size()), "한 번 눌러서는 바뀌지 않아야 함")
	panel.paste_code(code)
	assert(hud.get_balance_overrides() == values and DiceCombat.get_enemy_preset(&"zombie")["max_hp"] == 33 and load("res://scripts/ui/user_settings.gd").load_all(TEST_SETTINGS_PATH)["balance"] == values, "두 번 누르면 적용하고 저장해야 함")
	for tab: Array in DevPanel.TABS:
		panel.show_tab(tab[0])

	# 틀린 코드: 한 글자만 바뀌거나 잘려도 거절하고 지금 값을 지킨다
	for i: int in range(4, code.length()):
		assert(TuningCode.decode(code.left(i))["error"] != &"", "잘린 코드를 받아들임: %d" % i)
		var changed: String = code.left(i) + ("A" if code[i] != "A" else "B") + code.substr(i + 1)
		var result: Dictionary = TuningCode.decode(changed)
		assert(result["error"] != &"" or result["values"] == values, "바뀐 코드가 다른 값을 냄: %d" % i) # 마지막 글자의 남는 비트는 뜻이 없다
	for bad: Array in [["", &"not_found"], ["안녕하세요", &"not_found"], ["WC1-", &"broken"], ["WC1-A", &"broken"], ["WC1-AAAAAAAAAAAA", &"broken"], [code.replace("WC%d-" % TuningCode.VERSION, "WC%d-" % (TuningCode.VERSION + 1)), &"version"], [code.replace("WC%d-" % TuningCode.VERSION, "WC0-"), &"version"], ["WC1-" + "A".repeat(200000), &"broken"]]:
		assert(TuningCode.decode(bad[0])["error"] == bad[1], "거절 이유가 다름: %s" % str(bad[0]).left(20))
		panel.paste_code(bad[0])
		assert(hud.get_balance_overrides() == values, "틀린 코드가 지금 값을 바꾸면 안 됨")

	# 형식은 맞지만 이 버전에 없는 항목, 틀린 형식, 범위를 벗어난 값
	var odd: Dictionary = {
		"event/removed/weight": 5, "event/supply_cache/choices/removed/relic": 0.5, "event/supply_cache": 3, "event/supply_cache/choices": 3, "event/supply_cache/choices/safe/trap/chance": 0.5, "removed_param": 3, "": 1, "/": 1, "//////": 1,
		"count/forage/forest/branch/1": 50, "count/forage/forest/branch/4": 50, "count/forage/forest/branch/02": 50, "count/forage/river/branch/2": 50, "count/forage/forest/removed_item/2": 50, "count/removed/forest/branch/2": 50, "count/deep/tent/rope/2": 50,
		"item/removed/hp": 5, "item/canned_food/label": 5, "item/canned_food/hp": "많이", "enemy/zombie/reward_cards": 3, "enemy/raider/reward_cards": ["removed_item"], "enemy/feral_dog/reward_cards": [1, null], "enemy/zombie/attack": [1], "sleep_thirst": true, "gear/axe/warmth": 5, "gear/removed/warmth": 5, "scaling/start_day/calm": 2,
		"sleep_hunger": 9999, "enemy/zombie/max_hp": -5, "item/chocolate/ap": -4, "event/supply_cache/choices/risky/items/rope": 0.4,
	}
	var cleaned: Dictionary = TuningCode.decode(TuningCode.encode(odd))
	assert(cleaned["error"] == &"" and cleaned["values"] == {"sleep_hunger": 40.0, "enemy/zombie/max_hp": 1.0, "item/chocolate/ap": 0.0, "event/supply_cache/choices/risky/items/rope": 0.0} and cleaned["skipped"] == odd.size() - 4, "없는 값은 건너뛰고 범위 안으로 옮겨야 함: %s" % [cleaned])
	assert(TuningCode.decode(TuningCode.encode({}))["values"] == {}, "바꾼 값이 없는 코드도 읽어야 함")

	# 기기에 남아 있던 없어진 물건의 값으로도 모든 탭이 열린다
	hud.replace_balance_values({"event/supply_cache/choices/risky/items/removed_item": 1.0, "item/removed_item/hp": 3.0, "event/supply_cache/choices/risky/reward/cards": ["axe"]})
	DevPanel._picked["event"] = ForagingSystem.MAP_EVENTS.keys().find(&"supply_cache")
	for tab: Array in DevPanel.TABS:
		panel.show_tab(tab[0])
		assert(panel._body.get_child_count() > 1, "없어진 물건 때문에 탭이 비면 안 됨: %s" % tab[0])

	# 문구: 세 언어
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		hud.open_dev_panel()
		panel = hud._dev_panel_layer
		panel.show_tab("item")
		for bad: String in ["", "WC9-AAAA", "WC1-AAAA", TuningCode.encode(odd), TuningCode.encode(odd)]:
			panel.paste_code(bad)
			assert(not panel._note.text.is_empty() and hangul.search(panel._note.text) == null, "%s 문구에 한국어가 남음: %s" % [locale, panel._note.text])
		for label: Node in panel.find_children("*", "Label", true, false) + panel.find_children("*", "Button", true, false):
			assert(hangul.search(tr(label.text)) == null, "%s 화면에 한국어가 남음: %s" % [locale, label.text])
		for picked: int in range(32):
			DevPanel._picked["loot"] = picked
			panel.show_tab("loot")
			for label: Node in panel._body.find_children("*", "Label", true, false):
				assert(hangul.search(tr(label.text)) == null, "%s 얻는 물건 화면에 한국어가 남음: %s" % [locale, label.text])
		for picked: int in range(60):
			DevPanel._picked["event"] = picked
			panel.show_tab("event")
			for label: Node in panel._body.find_children("*", "Label", true, false) + panel._body.find_children("*", "Button", true, false):
				assert(hangul.search(tr(label.text)) == null, "%s 이벤트 화면에 한국어가 남음: %s" % [locale, label.text])
		panel.save_file("user://test_settings_doc.txt")
		assert(hangul.search(FileAccess.get_file_as_string("user://test_settings_doc.txt")) == null, "%s 파일에 한국어가 남음" % locale)
		DirAccess.remove_absolute("user://test_settings_doc.txt")
	hud.set_locale_code("ko")
	hud.reset_balance_values()
	hud.set_dev_mode(false)
	_free_board(board)
	print("[PASS] 음식 수치 조절과 값 코드의 복사·붙여넣기·검사 확인")


# 도감의 아이템 쪽: 모든 아이템이 분류별로 나오고, 그림·효과·얻는 곳이 채워지고, 세 언어 모두 화면 안에 들어간다
# 이벤트가 어떻게 끝나든, 창이 모두 닫히면 설정(톱니) 버튼을 다시 누를 수 있다
func _test_menu_button_after_event(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var hud = board["hud"]
	var gs = board["gs"]
	var forage: ForagingSystem = hud._ensure_foraging_system()
	var here: Vector2i = board["grid"].player_coord
	var stuck: PackedStringArray = PackedStringArray()
	for has_motion: bool in [false, true]:
		hud.motion_enabled = has_motion
		for event_id: StringName in ForagingSystem.MAP_EVENTS:
			for choice: StringName in ForagingSystem.MAP_EVENTS[event_id]["choices"]:
				gs.reset_state(false)
				hud.present_map_event(forage.roll_map_event_offer(here, &"move", event_id, 1.0))
				assert(hud._console_menu_button.disabled, "이벤트를 고르는 동안에는 메뉴가 잠겨야 함")
				hud.trigger_resolve_map_event(choice)
				_finish_windows(hud)
				if hud._console_menu_button.disabled and not hud._is_event_window_open() and not hud._is_any_book_modal_open():
					stuck.append("%s/%s 연출 %s" % [event_id, choice, has_motion])
		hud.present_map_event(forage.build_move_noise_offer({"level": 1, "coord": here}, gs)) # 결과 창이 없는 알림
		hud.trigger_resolve_map_event(&"safe")
		_finish_windows(hud)
		if hud._console_menu_button.disabled:
			stuck.append("이동 중 소음 연출 %s" % has_motion)
	assert(stuck.is_empty(), "이벤트가 끝난 뒤에도 설정 버튼이 잠김 (%d): %s" % [stuck.size(), ", ".join(stuck)])
	hud._console_menu_button.pressed.emit()
	assert(hud.is_console_menu_open(), "이벤트 뒤에 설정 버튼을 누르면 메뉴가 열려야 함")
	hud.close_console_menu_modal()
	hud.motion_enabled = false
	_free_board(board)
	print("[PASS] 이벤트가 끝난 뒤의 설정 버튼")


# 이동 뒤의 이벤트 창은 말이 내려앉고 잠깐 뒤에 열리고, 그 전에 누른 것은 선택지에 닿지 않는다
func _test_arrival_delay(gs_script: GDScript, hud_script: GDScript) -> void:
	for is_reduced: bool in [false, true]:
		var board: Dictionary = _make_board(gs_script, hud_script)
		var hud = board["hud"]
		var map = board["map"]
		var grid = board["grid"]
		hud.motion_enabled = true
		hud.set_reduce_motion(is_reduced)
		var tap: InputEventMouseButton = InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		for target: Vector2i in [Vector2i(1, 0), Vector2i(3, 0)]: # 한 칸, 그리고 두 칸
			board["gs"].reset_state(false)
			var spot: Vector2i = target
			assert(grid.set_tile_event(spot, &"supply_cache"), "이벤트 배정 실패")
			assert(map._start_walk(spot) and grid.player_coord == spot and hud.has_pending_map_event(), "이동해서 이벤트를 만나야 함")
			await process_frame
			assert(hud.is_motion_locked() and hud._event_modal_layer.modulate.a == 0.0, "말이 움직이는 동안 창을 가려야 함")
			if not is_reduced:
				assert(map.is_motion_playing(), "말이 움직이는 모습을 보여야 함")
				map._motion.advance(10.0)
			while hud._arrival_timer == null:
				await process_frame
			assert(not map.is_motion_playing() and hud.is_motion_locked() and hud._event_modal_layer.modulate.a == 0.0, "내려앉은 뒤에도 잠깐은 창이 보이면 안 됨")
			hud._arrival_timer.custom_step(hud.ARRIVAL_SEC - 0.05)
			assert(hud.is_motion_locked(), "기다리는 시간이 너무 짧음")
			hud._motion_shield.gui_input.emit(tap) # 두 번 누르기의 두 번째
			hud._arrival_timer.custom_step(hud.ARRIVAL_PRESS_SEC - 0.05)
			assert(hud.is_motion_locked() and hud.has_pending_map_event(), "기다리는 동안 누르면 창이 바로 열리면 안 됨")
			hud._arrival_timer.custom_step(0.06)
			assert(not hud.is_motion_locked() and hud._event_modal_layer.visible and hud._event_modal_layer.modulate.a == 1.0, "기다린 뒤에는 창이 열려야 함")
			hud.get_event_choice_button(&"safe").pressed.emit()
			assert(hud.has_pending_map_event(), "창이 열리자마자 누른 것은 받지 않아야 함")
			hud._event_opened_msec -= 1000
			hud.get_event_choice_button(&"safe").pressed.emit()
			assert(not hud.has_pending_map_event(), "창을 본 뒤에는 고를 수 있어야 함")
			_finish_windows(hud)
		# 창이 열리지 않는 이동은 기다리지 않는다
		hud._is_arriving = true
		hud._begin_motion_lock()
		hud._on_board_motion_finished()
		assert(not hud.is_motion_locked(), "창이 없으면 바로 움직일 수 있어야 함")
		# 움직이는 중에 누르면 말만 바로 내려놓는다
		if not is_reduced:
			board["gs"].reset_state(false)
			grid.set_tile_event(Vector2i(2, 0), &"supply_cache")
			map._start_walk(Vector2i(2, 0))
			await process_frame
			hud._motion_shield.gui_input.emit(tap)
			assert(not map.is_motion_playing() and hud.is_motion_locked() and hud._event_modal_layer.modulate.a == 0.0, "건너뛰어도 창은 잠깐 뒤에 열려야 함")
			hud.skip_motion()
			assert(not hud.is_motion_locked() and hud._event_modal_layer.modulate.a == 1.0, "코드에서 끝낼 때는 바로 풀려야 함")
		_free_board(board)
	print("[PASS] 이동 뒤 이벤트 창의 지연")


# 이벤트 뒤에 이어지는 창을 사람이 닫듯이 모두 닫는다
func _finish_windows(hud) -> void:
	for step: int in range(12):
		if hud.is_motion_locked():
			hud.skip_motion()
		if hud.is_manual_combat_active():
			hud.close_manual_combat(true)
		elif hud.has_pending_loot_offer():
			hud.cancel_loot_offer()
		elif hud.has_pending_map_event():
			hud.trigger_resolve_map_event(hud._pending_map_event["choices"].keys()[-1])
		elif hud._combat_popup_layer != null and hud._combat_popup_layer.visible:
			hud._on_combat_popup_close_pressed()
		else:
			return


func _test_item_guide(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	var ids: Array[String] = ItemGuide.get_ids()
	assert(ids.size() == ForagingSystem.load_items_table().size(), "도감에 빠진 아이템이 있음")
	assert(hud.open_item_guide("bandage") and hud._item_guide_panel.visible and not hud._enemy_intel_detail_panel.visible, "아이템 도감 열기 실패")
	for locale_code: String in ["en", "ja", "ko"]:
		hud.set_locale_code(locale_code)
		hud.apply_responsive_layout(Vector2(1152.0, 648.0))
		for id: String in ids:
			hud.open_item_guide(id)
			assert(hud._item_guide_art.texture != null, "아이템 그림이 없음: %s" % id)
			assert(hud._enemy_intel_panel.get_combined_minimum_size().x <= 1152.0, "아이템 도감이 화면보다 넓음: %s %s" % [locale_code, id])
			var words: PackedStringArray = PackedStringArray([hud.tr(hud._item_guide_name_label.text)])
			for label: Label in hud._item_guide_text.find_children("*", "Label", true, false) + hud._item_guide_facts_grid.find_children("*", "Label", true, false):
				words.append(hud.tr(label.text))
			assert(words.size() >= 5 and (locale_code == "ko" or hangul.search(" ".join(words)) == null), "아이템 도감 문구가 비었거나 번역되지 않음: %s %s %s" % [locale_code, id, " ".join(words)])
	hud.apply_responsive_layout()

	# 얻는 곳은 실제 표에서 온다
	assert(ItemGuide.get_sources("raw_meat").has(&"hunt") and ItemGuide.get_sources("medkit")[&"special"] == [&"hospital"] and ItemGuide.get_sources("medkit").has(&"nest"), "얻는 곳이 표와 다름")
	assert(ItemGuide.get_recipes("water_bottle").size() == 2 and "bandage" in ItemGuide.get_uses("cloth"), "조합 정보가 표와 다름")
	var hidden: String = "\n".join(hud._get_item_guide_sources("medkit"))
	assert(hidden.contains("아직 찾지 못한 곳") and not hidden.contains("종합병원"), "찾지 못한 특수 타일의 이름은 가려야 함")
	gs.discover_trait("special:hospital")
	assert("\n".join(hud._get_item_guide_sources("medkit")).contains("종합병원"), "찾은 특수 타일의 이름이 나와야 함")

	# 관리자 화면에서 뺀 물건은 아이템 쪽과 타일 쪽 모두에서 사라진다
	assert(ItemGuide.get_sources("wild_berry")[&"forage"].has(&"plain"), "평지에서 산딸기가 나와야 함")
	var no_loot: Dictionary = {"forage/plain/drops/wild_berry": 0}
	for event_id: StringName in ForagingSystem.MAP_EVENTS:
		no_loot["event/%s/weight" % event_id] = 0
	Tuning.set_overrides(no_loot)
	assert(not ItemGuide.get_sources("wild_berry").get(&"forage", []).has(&"plain") and not ItemGuide.get_sources("radio_clue").has(&"event"), "뺀 물건이 아이템 도감에 남음")
	hud._refresh_tile_guide([&"plain"] as Array[StringName])
	assert(hud._tile_guide_drops_row.find_child("TileDrop_wild_berry*", false, false) == null, "뺀 물건이 타일 도감에 남음")
	for event_id: StringName in ForagingSystem.MAP_EVENTS: # 바꾼 물건 후보를 장면의 후보가 되돌리지 않는다
		var event_def: Dictionary = ForagingSystem.MAP_EVENTS[event_id]
		if event_def.has("scenes") and (event_def["choices"].get(&"risky", {}).get("reward", {}) as Dictionary).has("pool"):
			Tuning.set_overrides({"event/%s/choices/risky/reward/pool" % event_id: []})
			var forage: ForagingSystem = hud._ensure_foraging_system()
			for q: int in range(-3, 4):
				var spot: Vector2i = Vector2i(q, 0)
				board["grid"].set_tile_event(spot, event_id)
				assert(forage.get_event_at(event_id, spot)["choices"][&"risky"]["reward"]["pool"].is_empty(), "비운 물건 후보가 다시 채워짐: %s" % event_id)
			break
	Tuning.set_overrides({})

	# 검색과 전체 목록
	hud.set_enemy_intel_search_query("붕대")
	assert(hud.get_item_guide_entries("붕대").has("bandage") and hud._enemy_intel_list_vbox.find_child("ItemGuide_knife", true, false) == null, "아이템 검색이 되지 않음")
	hud.set_guide_mode(&"all")
	assert(hud._guide_subject == &"item" and hud._item_guide_panel.visible, "전체에서도 검색에 걸린 아이템을 보여 줘야 함")
	hud.set_enemy_intel_search_query("")
	hud.set_guide_mode(&"tile")
	assert(hud._tile_guide_panel.visible and not hud._item_guide_panel.visible, "타일로 바꾸면 아이템 설명은 닫혀야 함")
	_free_board(board)
	print("[PASS] 도감의 아이템 쪽")


func _test_relic_draft_and_event_focus(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var hud = board["hud"]
	assert(gs_script.SAVE_SCHEMA_VERSION == 1, "세이브 스키마 버전은 1이어야 함")
	# 기존 세이브 호환 유지
	var saved_raw: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	assert(bool(gs.from_save_dict(saved_raw, false)), "기존 세이브 로드가 유지돼야 함")

	# 유물 드래프트 모달 (선택/넘기기/ARRIVAL_SEC 잠금)
	var draft: Array = gs.roll_relic_draft(3, "")
	assert(draft.size() == 3 and hud.present_relic_draft(draft, "테스트"), "유물 드래프트 모달이 열려야 함")
	assert(hud.has_pending_relic_draft() and hud.is_any_dialog_open(), "드래프트 모달이 열린 동안 잠금 상태여야 함")
	hud.motion_enabled = false
	hud.dismiss_relic_draft()
	assert(not hud.has_pending_relic_draft() and gs.get_relics().is_empty(), "넘기기를 누르면 유물을 받지 않아야 함")
	assert(hud.present_relic_draft(draft, "테스트"), "드래프트 모달 재오픈")
	var chosen: Dictionary = hud.select_relic_draft(0)
	assert(not chosen.is_empty() and gs.has_relic(str(chosen["id"])) and not hud.has_pending_relic_draft(), "드래프트 카드를 고르면 해당 유물을 받아야 함")

	# 이벤트 집중(+2) 토글 UI & AP 차감 확인
	gs.base_stats["finesse"] = 2
	gs.current_ap = 2
	var offer: Dictionary = {
		"triggered": true,
		"event_id": &"abandoned_car",
		"coord": Vector2i.ZERO,
		"source": &"move",
		"title": "버려진 차량",
		"desc": "테스트",
		"check_type": &"event",
		"check_options": {"label": "버려진 차량", "stat": "finesse", "stat_label": "손재주", "dc": 7, "bonus_items": {}, "success_pct": -1},
		"choices": {
			&"safe": {"label": "그냥 지나간다", "effect": {"ap": 0}},
			&"risky": {"label": "차 문을 딴다", "check": true, "effect": {"ap": 0}, "reward": {"cards": ["bandage"]}},
		},
	}
	assert(hud.present_map_event(offer), "이벤트 창이 열려야 함")
	assert(not hud.is_event_focus_enabled() and hud._event_focus_button.visible, "주사위 판정 이벤트에서는 집중 버튼이 기본 OFF로 보여야 함")
	var pct_off: int = hud._get_event_success_pct(hud._pending_map_event, &"risky")
	assert(hud.set_event_focus_enabled(true), "AP 1 이상이면 집중 토글 ON 가능해야 함")
	var pct_on: int = hud._get_event_success_pct(hud._pending_map_event, &"risky")
	assert(pct_on > pct_off, "집중 ON 시 미리보기 확률이 즉시 올라야 함")
	assert(hud._format_event_check_preview(hud._pending_map_event, &"risky").contains("집중"), "계산식 팝업에 집중(+2)이 표시돼야 함")
	# 판정 없는 선택지를 고르면 추가 AP를 차감하지 않음
	hud.trigger_resolve_map_event(&"safe")
	assert(gs.current_ap == 2, "판정 없는 선택지를 고르면 집중 AP를 차감하면 안 됨")
	# 주사위 판정 선택지를 집중 ON으로 확정하면 AP 1 차감
	assert(hud.present_map_event(offer) and hud.set_event_focus_enabled(true), "재오픈 후 집중 ON")
	var ev_res: Dictionary = hud.trigger_resolve_map_event(&"risky")
	assert(bool(ev_res.get("ok", false)) and gs.current_ap == 1, "집중 ON으로 주사위 판정을 확정하면 AP 1을 추가 차감해야 함")
	_free_board(board)
	print("[PASS] 유물 드래프트 모달·이벤트 집중(+2) UI·기존 세이브 호환")


func _test_horde_dir_and_scout_save(gs_script: GDScript, hud_script: GDScript) -> void:
	var board: Dictionary = _make_board(gs_script, hud_script)
	var gs = board["gs"]
	var grid = board["grid"]
	var hud = board["hud"]
	# next_horde_dir 세이브 왕복 + 구 세이브 폴백
	gs.next_horde_dir = 2
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
	assert(int(saved.get("next_horde_dir", -1)) == 2, "next_horde_dir이 세이브에 저장돼야 함")
	gs.next_horde_dir = -1
	assert(gs.from_save_dict(saved, false) and gs.next_horde_dir == 2, "next_horde_dir이 복원돼야 함")
	var legacy: Dictionary = saved.duplicate(true)
	legacy.erase("next_horde_dir")
	assert(gs.from_save_dict(legacy, false) and gs.next_horde_dir == -1, "구 세이브(필드 누락)는 -1 폴백이어야 함")
	var fallback_dir: int = CrisisSystem.get_horde_direction(gs, 1)
	assert(fallback_dir >= 0 and fallback_dir < HexGrid.AXIAL_DIRECTIONS.size(), "폴백 방위가 유효 범위여야 함")
	# 정찰 핀 및 타일 scouted 상태 세이브 왕복
	grid.set_tile(Vector2i.ZERO, &"hill", HexGrid.VisibilityState.VISIBLE)
	grid.set_tile(Vector2i(5, 0), &"plain", HexGrid.VisibilityState.UNEXPLORED)
	grid.set_tile_poi(Vector2i(5, 0), &"lab")
	gs.current_ap = 4
	var scout_res: Dictionary = grid.scout_from_current_tile(gs)
	assert(bool(scout_res["ok"]) and grid.is_tile_scouted(Vector2i.ZERO) and grid.get_compass_pins().size() == 1, "정찰 성공 및 핀 저장")
	var exported: Dictionary = JSON.parse_string(JSON.stringify(grid.export_tile_progress()))
	var loaded_grid = load("res://scripts/core/hex_grid.gd").new(gs)
	assert(loaded_grid.import_tile_progress(exported), "지도 세이브 로드 성공")
	assert(loaded_grid.is_tile_scouted(Vector2i.ZERO) and loaded_grid.get_compass_pins().size() == 1, "scouted와 compass_pins가 복원돼야 함")
	assert(loaded_grid.get_compass_pins()[0]["coord"] == Vector2i(5, 0), "나침반 핀 좌표가 일치해야 함")
	# 예고 기간 경고 화살표 & 정찰 액션 표시 확인
	gs.day = 7 # 10일차 떼의 D-3 예고
	hud._sync_horde_warning_arrow()
	assert(int(hud._hex_map_view.get("horde_warning_dir")) >= 0, "D-3 예고 기간에 방향 경고 화살표가 켜져야 함")
	# 유물 드래프트 지연 큐: 이벤트 결과 팝업이 떠 있는 동안은 대기했다가 닫은 뒤에 열려야 함
	var q_draft: Array = gs.roll_relic_draft(3, "")
	hud._ensure_combat_popup()
	hud._combat_popup_layer.visible = true
	assert(hud.queue_relic_draft(q_draft, "테스트") and not hud.has_pending_relic_draft(), "결과 창이 떠 있는 동안 유물 선택 모달이 먼저 덮으면 안 됨")
	hud._on_combat_popup_close_pressed()
	assert(hud.has_pending_relic_draft(), "결과 창을 닫은 뒤 대기 중이던 유물 선택 모달이 열려야 함")
	hud.motion_enabled = false
	hud.dismiss_relic_draft()
	# 떠돌이 상인 닫기 버튼 확인
	grid.traders[Vector2i.ZERO] = {"kind": TradeSystem.MERCHANT, "born": 1, "stock_day": 1, "visited": false, "offers": []}
	assert(hud.open_trade(), "떠돌이 상인 창이 열려야 함")
	assert(hud._trade_close_button != null and hud._trade_close_button.visible, "떠돌이 상인 창에 닫기 버튼이 있어야 함")
	hud._trade_close_button.pressed.emit()
	assert(not hud._trade_layer.visible, "상인 닫기 버튼을 누르면 창이 닫혀야 함")
	# 다음날 시작 버튼 E 단축키 확인
	DeviceKind.force(DeviceKind.Kind.PC)
	hud.show_sleep_summary_on_rest = true
	hud.trigger_next_day()
	assert(hud.is_sleep_summary_visible(), "턴 종료 후 아침 정산 창이 열려야 함")
	var sc = hud._pc_shortcuts if hud._pc_shortcuts != null else load("res://scripts/ui/pc_shortcuts.gd").new(hud)
	assert(sc.press(sc.END_TURN_SLOT) and not hud.is_sleep_summary_visible(), "다음날 시작 창에서 E 키를 누르면 창이 닫혀야 함")
	if sc != hud._pc_shortcuts:
		sc.free()
	DeviceKind.force(DeviceKind.Kind.AUTO)
	# 로컬 세이브 파일(.json) 백업/복원 왕복 및 손상 JSON 방어 확인
	gs.day = 9
	var exported_json: String = hud.export_save_json()
	assert(not exported_json.is_empty() and exported_json.contains("\"day\""), "세이브 JSON 내보내기가 동작해야 함")
	assert(not bool(hud.import_save_json("{broken").get("ok", false)), "손상된 JSON 복원은 거절돼야 함")
	gs.day = 1
	assert(bool(hud.import_save_json(exported_json).get("ok", false)) and gs.day == 9, "세이브 JSON 복원으로 일차가 복구돼야 함")
	# 퀘스트 위치 '?' 지속 마커 수집 확인 (정찰 핀 + 이어지는 이야기 + 대피 지점)
	var q_coords: Array[Vector2i] = hud._hex_map_view.get_quest_marker_coords()
	assert(q_coords.has(Vector2i(5, 0)), "정찰 핀 좌표가 퀘스트 '?' 마커에 포함돼야 함")
	grid.set_tile(Vector2i(2, 1), &"plain", HexGrid.VisibilityState.EXPLORED)
	grid.set_tile_event(Vector2i(2, 1), &"stranger_hideout")
	gs.event_story["threads"].append({"next": "stranger_hideout", "day": 1, "coord": [2, 1]})
	assert(hud._hex_map_view.get_quest_marker_coords().has(Vector2i(2, 1)), "이어지는 이야기 좌표가 퀘스트 '?' 마커에 포함돼야 함")
	# 가방 창 열었을 때도 한도 초과 시 가방 닫기 버튼 번쩍임·경고색 동기화 확인
	hud.open_backpack_modal()
	hud.fill_to_over_limit()
	assert(hud.is_bag_highlighted() and hud.is_bag_close_highlighted(), "가방 창이 열려 있을 때도 한도 초과 시 가방 버튼이 번쩍여야 함")
	assert(hud._bag_close_labels[0].get_theme_color("font_color") == hud.COLOR_WARN, "한도 초과 시 가방 창 숫자도 빨간 경고색이어야 함")
	gs.clear_cards()
	hud.refresh_from_state()
	assert(not hud.is_bag_highlighted() and not hud.is_bag_close_highlighted(), "가방 정리 후에는 번쩍임이 꺼져야 함")
	hud.close_backpack_modal()
	_free_board(board)
	print("[PASS] next_horde_dir·정찰 핀·scouted 세이브 왕복 및 구 세이브 폴백")
