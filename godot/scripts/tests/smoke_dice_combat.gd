extends SceneTree

func _initialize() -> void:
	var gs_script := load("res://scripts/core/game_state.gd")
	var combat_script := load("res://scripts/core/dice_combat.gd")
	if gs_script == null or combat_script == null:
		push_error("필수 스크립트(game_state.gd / dice_combat.gd) 로드 실패")
		quit(1)
		return

	# 1) GameState 부재 방어 (종료된 전투라도 GameState 없으면 크래시 없이 실패 반환)
	var combat_no_gs = combat_script.new(
		{"hp": 20, "max_hp": 20, "attack": 10, "agility": 5},
		{"hp": 5, "max_hp": 5, "attack": 1, "defense": 0, "agility": 1},
		null,
		100
	)
	combat_no_gs.set_forced_rolls([6, 1, 6]) # 명중(16>=2), 피해(6+10=16) -> 즉사 승리
	var no_gs_turn: Dictionary = combat_no_gs.execute_turn(&"unarmed_attack")
	assert(bool(no_gs_turn.get("ok", false)), "단독 전투 턴 실행 실패")
	assert(combat_no_gs.outcome == &"victory", "승리 상태여야 함")
	var no_gs_apply: Dictionary = combat_no_gs.apply_to_game_state(null, true, false)
	assert(not bool(no_gs_apply.get("ok", false)), "GameState 부재 시 apply는 실패해야 함")
	assert(no_gs_apply.get("reason", &"") == &"missing_game_state", "사유는 missing_game_state여야 함")
	var dummy_node := Node.new()
	var invalid_apply: Dictionary = combat_no_gs.apply_to_game_state(dummy_node, true, false)
	dummy_node.free()
	assert(not bool(invalid_apply.get("ok", false)) and invalid_apply.get("reason", &"") == &"invalid_game_state", "필수 메서드 없는 Node는 invalid_game_state여야 함")
	print("[PASS] 1. GameState 부재/무효 방어")

	# 2) 승리 시나리오: 무기 공격(카드 소모) -> 보상 카드 획득 + vital 델타 반영 + 중복 반영 차단
	var gs = gs_script.new()
	gs.reset_state(false)
	gs.add_card({"id": "molotov", "tags": ["무기", "일회용"]}, true)
	assert(gs.get_card_count() == 1, "초기 카드 1장이어야 함")

	var win_combat = combat_script.new(
		{"attack": 4, "defense": 1, "agility": 4, "weapon_bonus": 3},
		{
			"id": "zombie",
			"hp": 8,
			"max_hp": 8,
			"attack": 2,
			"defense": 1,
			"agility": 1,
			"reward_cards": [{"id": "canned_food", "tags": ["식량", "일회용"]}],
		},
		gs,
		2026
	)
	win_combat.set_forced_rolls([6, 1, 5]) # 명중(6+4+3=13 >= 2), 피해(5+4+3-1=11 >= 8) -> 승리
	var win_turn: Dictionary = win_combat.execute_turn(
		&"weapon_attack",
		{"weapon_bonus": 3, "consume_card_id": "molotov"}
	)
	assert(bool(win_turn.get("ok", false)), "무기 공격 턴 실패")
	assert(win_combat.outcome == &"victory", "승리해야 함")

	var win_result: Dictionary = win_combat.get_result()
	assert(bool(win_result.get("finished", false)), "전투 종료 상태여야 함")
	assert((win_result.get("reward_cards", []) as Array).size() == 1, "보상 카드 1장이어야 함")

	var win_apply: Dictionary = win_combat.apply_to_game_state(gs)
	assert(bool(win_apply.get("ok", false)), "승리 결과 반영 실패: " + str(win_apply))
	assert(bool(win_apply.get("is_alive", false)), "승리 후 생존 상태여야 함")
	assert(gs.get_card_count() == 1, "molotov 소모(-1) + canned_food 보상(+1) = 1장이어야 함")
	assert(str((gs.get_cards()[0] as Dictionary).get("id", "")) == "canned_food", "보상 카드가 반영되어야 함")
	assert(gs.hunger < gs.max_hunger and gs.thirst < gs.max_thirst, "전투 턴 허기/갈증 델타 반영되어야 함")

	var dup_apply: Dictionary = win_combat.apply_to_game_state(gs)
	assert(not bool(dup_apply.get("ok", false)) and dup_apply.get("reason", &"") == &"already_applied", "중복 반영은 차단되어야 함")
	print("[PASS] 2. 승리/카드 소모·보상/중복 반영 차단 확인")

	# 3) 방어 + 도주 성공 시나리오
	gs.reset_state(false)
	var flee_combat = combat_script.new(
		{"attack": 2, "defense": 2, "agility": 3},
		{"preset": &"raider"},
		gs,
		77
	)
	# 1턴 방어: 적 공격(intent가 guard가 아니면 굴림 소모) 후 생존 확인
	flee_combat.enemy_next_intent = &"strike"
	flee_combat.set_forced_rolls([1, 6, 6, 1]) # 1턴 적 빗나감(1+4 < 6+3+2), 2턴 도주 성공(6+3+1 >= 1+3)
	var defend_turn: Dictionary = flee_combat.execute_turn(&"defend")
	assert(bool(defend_turn.get("ok", false)) and not flee_combat.is_finished(), "방어 턴 후 전투 지속되어야 함")
	var flee_turn: Dictionary = flee_combat.execute_turn(&"flee")
	assert(bool(flee_turn.get("ok", false)) and flee_combat.outcome == &"fled", "도주 성공해야 함")
	var flee_apply: Dictionary = flee_combat.apply_to_game_state(gs)
	assert(bool(flee_apply.get("ok", false)) and gs.get_card_count() == 0, "도주 시 보상 카드가 없어야 함")
	assert(gs.stress > 0, "도주 시 스트레스 델타 반영되어야 함")
	print("[PASS] 3. 방어 + 도주 성공 시나리오 확인")

	# 4) 도주 실패 반격 + 패배 -> GameState.is_alive() == false 전이 확인
	gs.reset_state(false)
	gs.set_hp(6)
	var defeat_combat = combat_script.new(
		{"attack": 1, "defense": 0, "agility": 1},
		{"id": "brute", "hp": 30, "max_hp": 30, "attack": 8, "defense": 2, "agility": 4, "stress_on_hit": 10},
		gs,
		99
	)
	defeat_combat.enemy_next_intent = &"heavy_strike"
	# 도주 실패(1+1+1=3 < 6+4=10) -> 적 반격 명중(6+8-1=13 >= 1+1+1=3), 피해(6+8+2-0=16 >= 6) -> 패배
	defeat_combat.set_forced_rolls([1, 6, 6, 1, 6])
	var defeat_turn: Dictionary = defeat_combat.execute_turn(&"flee")
	assert(bool(defeat_turn.get("ok", false)), "패배 턴 실행 실패")
	assert(defeat_combat.outcome == &"defeat", "HP 0 도달 시 defeat여야 함")
	assert(int(defeat_combat.player["hp"]) == 0, "전투 플레이어 HP는 0이어야 함")

	var defeat_apply: Dictionary = defeat_combat.apply_to_game_state(gs)
	assert(bool(defeat_apply.get("ok", false)), "패배 결과 반영 실패")
	assert(gs.hp == 0, "GameState HP는 0이어야 함")
	assert(not gs.is_alive(), "hp <= 0 시 GameState.is_alive()는 false여야 함")
	assert(not bool(defeat_apply.get("is_alive", true)), "apply 요약의 is_alive도 false여야 함")
	print("[PASS] 4. 도주 실패 반격 + 패배(is_alive == false) 전이 확인")

	# 5) 확장 적 프리셋(야생 들개 / 감염된 거구 / 방랑 약탈꾼) 및 도주 보정·apply 호환 확인
	var preset_ids: Array = combat_script.get_enemy_preset_ids()
	assert(preset_ids.has(&"feral_dog") and preset_ids.has(&"infected_brute") and preset_ids.has(&"scavenger"), "신규 적 프리셋 3종이 등록되어야 함")

	gs.reset_state(false)
	var brute_combat = combat_script.new(
		{"attack": 2, "defense": 1, "agility": 1},
		{"preset": &"infected_brute"},
		gs,
		303
	)
	assert(str(brute_combat.enemy.get("name", "")) == "감염된 거구", "프리셋 이름이 반영되어야 함")
	# infected_brute의 flee_modifier(+2): flee_total = 1 + 1 + 1 + 2 = 5 >= pursuit 4 + 1 = 5 -> 도주 성공
	brute_combat.set_forced_rolls([1, 4])
	var brute_flee: Dictionary = brute_combat.execute_turn(&"flee")
	assert(bool(brute_flee.get("ok", false)) and brute_combat.outcome == &"fled", "감염된 거구의 도주 보정(+2)으로 도주 성공해야 함")
	var brute_apply: Dictionary = brute_combat.apply_to_game_state(gs)
	assert(bool(brute_apply.get("ok", false)) and gs.is_alive(), "확장 프리셋 전투 결과도 apply_to_game_state()와 호환되어야 함")
	var brute_dup: Dictionary = brute_combat.apply_to_game_state(gs)
	assert(not bool(brute_dup.get("ok", false)) and brute_dup.get("reason", &"") == &"already_applied", "확장 프리셋 중복 반영은 차단되어야 함")

	# feral_dog(야생 들개): 선공 피해 적용 + wild_herb 보상 카드 + 중복 반영 차단 확인
	gs.reset_state(false)
	var hp_before_dog: int = gs.hp
	var dog_combat = combat_script.new(
		{"attack": 12, "defense": 0, "agility": 1},
		{"preset": &"feral_dog"},
		gs,
		404
	)
	assert(str(dog_combat.enemy.get("name", "")) == "야생 들개", "야생 들개 프리셋 이름 불일치")
	dog_combat.enemy_next_intent = &"strike"
	# 적 선공 명중(6+3>=1+1), 피해(4+4=8) -> 아군 반격 명중(6+12>=1+4), 피해(6+12=18>=17) 승리
	dog_combat.set_forced_rolls([6, 1, 4, 6, 1, 6])
	var dog_turn: Dictionary = dog_combat.execute_turn(&"unarmed_attack")
	assert(bool(dog_turn.get("ok", false)) and dog_combat.outcome == &"victory", "야생 들개 전투 승리해야 함")
	var dog_apply: Dictionary = dog_combat.apply_to_game_state(gs)
	assert(bool(dog_apply.get("ok", false)), "야생 들개 결과 반영 실패")
	assert(gs.hp == hp_before_dog - 8, "야생 들개 피해(-8)가 GameState에 정확히 반영되어야 함")
	assert(gs.get_card_count() == 2 and str((gs.get_cards()[0] as Dictionary).get("id", "")) == "wild_herb" and gs.count_cards_by_id("raw_meat") == 1, "야생 들개 보상(wild_herb, raw_meat)이 지급되어야 함")
	var dog_dup: Dictionary = dog_combat.apply_to_game_state(gs)
	assert(not bool(dog_dup.get("ok", false)) and dog_dup.get("reason", &"") == &"already_applied", "야생 들개 중복 반영은 차단되어야 함")
	assert(gs.hp == hp_before_dog - 8 and gs.get_card_count() == 2, "중복 반영 차단 후 HP·카드 수가 유지되어야 함")

	# scavenger(방랑 약탈꾼): water_bottle 보상 카드 + 중복 반영 차단 확인
	gs.reset_state(false)
	var scav_combat = combat_script.new(
		{"attack": 18, "defense": 0, "agility": 5},
		{"preset": &"scavenger"},
		gs,
		505
	)
	assert(str(scav_combat.enemy.get("name", "")) == "방랑 약탈꾼", "방랑 약탈꾼 프리셋 이름 불일치")
	scav_combat.enemy_next_intent = &"strike"
	scav_combat.set_forced_rolls([6, 1, 6]) # 명중(23>=3), 피해(6+18-1=23>=23) 1턴 승리
	var scav_turn: Dictionary = scav_combat.execute_turn(&"unarmed_attack")
	assert(bool(scav_turn.get("ok", false)) and scav_combat.outcome == &"victory", "방랑 약탈꾼 전투 승리해야 함")
	var scav_apply: Dictionary = scav_combat.apply_to_game_state(gs)
	assert(bool(scav_apply.get("ok", false)) and gs.get_card_count() == 3, "방랑 약탈꾼 결과 및 보상 3장 반영되어야 함")
	assert(str((gs.get_cards()[0] as Dictionary).get("id", "")) == "water_bottle", "방랑 약탈꾼 보상(water_bottle)이 지급되어야 함")
	var scav_dup: Dictionary = scav_combat.apply_to_game_state(gs)
	assert(not bool(scav_dup.get("ok", false)) and scav_dup.get("reason", &"") == &"already_applied" and gs.get_card_count() == 3, "방랑 약탈꾼 중복 반영 차단되어야 함")
	print("[PASS] 5. 확장 적 프리셋 피해·보상·도주 보정·중복 반영 차단 확인")

	# 6) 고위협 적 프리셋(장갑 추적자 / 무리 우두머리), 보상 kind/delta 메타, 40장 상한 안전 처리 확인
	assert(preset_ids.has(&"armored_stalker") and preset_ids.has(&"pack_alpha"), "고위협 적 2종이 등록되어야 함")

	gs.reset_state(false)
	for filler_i: int in range(19):
		gs.add_card({"id": "scrap_%d" % filler_i, "tags": ["재료"]}, false)
	assert(gs.get_card_count() == 19, "19장 세팅 확인")

	var stalker_combat = combat_script.new(
		{"attack": 33, "defense": 2, "agility": 6},
		{"preset": &"armored_stalker"},
		gs,
		606
	)
	assert(str(stalker_combat.enemy.get("name", "")) == "장갑 추적자", "장갑 추적자 이름 불일치")
	assert(stalker_combat.enemy.get("threat_level", &"") == &"high", "장갑 추적자는 high 위협도여야 함")
	stalker_combat.enemy_next_intent = &"strike"
	stalker_combat.set_forced_rolls([6, 1, 6]) # 명중(39>=4), 피해(6+33-3=36>=33) 1턴 승리
	var stalker_turn: Dictionary = stalker_combat.execute_turn(&"unarmed_attack")
	assert(bool(stalker_turn.get("ok", false)) and stalker_combat.outcome == &"victory", "장갑 추적자 승리해야 함")

	var stalker_res: Dictionary = stalker_combat.get_result()
	var stalker_rewards: Array = stalker_res.get("reward_cards", []) as Array
	assert(stalker_rewards.size() == 4, "장갑 추적자 보상은 4장이어야 함")
	var item_script: GDScript = load("res://scripts/core/foraging_system.gd")
	assert(stalker_rewards[0]["id"] == "canned_food" and item_script.get_card_effect(stalker_rewards[0]) == item_script.get_item_effect_by_id("canned_food"), "전리품의 회복량은 같은 아이템과 같아야 함")

	# allow_overflow = false(엄격 20장 상한): 19장 -> 1장 추가(20장), 나머지 보상은 skipped_cards로 안전 보류
	var stalker_apply: Dictionary = stalker_combat.apply_to_game_state(gs, false)
	assert(bool(stalker_apply.get("ok", false)), "20장 경계 반영은 크래시 없이 성공해야 함")
	assert(gs.get_card_count() == 20 and gs.can_move_with_inventory(), "엄격 상한에서는 20장을 넘지 않아야 함")
	assert((stalker_apply.get("added_cards", []) as Array).size() == 1, "1장은 추가되어야 함")
	assert((stalker_apply.get("skipped_cards", []) as Array).size() == 3, "상한 초과 보상 3장은 skipped_cards에 기록되어야 함")
	var stalker_dup: Dictionary = stalker_combat.apply_to_game_state(gs, false)
	assert(not bool(stalker_dup.get("ok", false)) and stalker_dup.get("reason", &"") == &"already_applied", "고위협 적 중복 반영 차단 확인")

	# pack_alpha(무리 우두머리): flee_modifier(-2)로 도주 난이도 상승 확인
	gs.reset_state(false)
	var alpha_combat = combat_script.new(
		{"attack": 2, "defense": 1, "agility": 2},
		{"preset": &"pack_alpha"},
		gs,
		707
	)
	assert(str(alpha_combat.enemy.get("name", "")) == "무리 우두머리" and alpha_combat.enemy.get("threat_level", &"") == &"high", "무리 우두머리 메타 불일치")
	alpha_combat.enemy_next_intent = &"guard"
	# flee_total = 4 + 2 + 1 + (-2) = 5 < pursuit 2 + 4 = 6 -> 도주 실패 후 반격
	alpha_combat.set_forced_rolls([4, 2, 1, 6])
	var alpha_flee: Dictionary = alpha_combat.execute_turn(&"flee")
	assert(bool(alpha_flee.get("ok", false)) and alpha_combat.outcome == &"ongoing", "무리 우두머리 도주 보정(-2)으로 도주 실패해야 함")
	print("[PASS] 6. 고위협 적·보상 kind/delta 메타·40장 상한 안전 처리 확인")

	# 7) GDD [STAT-01][STAT-03]: GameState 민첩 보정 도망 연동 및 독립 판정 분해 확인
	gs.reset_state(false)
	gs.apply_stat_modifier("agility", 3) # 유효 민첩 2+3 = 5
	var agi_flee_combat = combat_script.new(
		{"attack": 2, "defense": 1},
		{"preset": &"pack_alpha"},
		gs,
		708
	)
	assert(int(agi_flee_combat.player.get("agility", 0)) == 5, "GameState 민첩 버프(5)가 전투 플레이어 민첩에 자동 연동되어야 함")
	agi_flee_combat.enemy_next_intent = &"guard"
	# 동일 주사위(4 vs 2): flee_total = 4 + 5 + 1 + (-2) = 8 >= pursuit 2 + 4 = 6 -> 민첩 보정으로 도주 성공!
	agi_flee_combat.set_forced_rolls([4, 2])
	var agi_flee_turn: Dictionary = agi_flee_combat.execute_turn(&"flee")
	assert(bool(agi_flee_turn.get("ok", false)) and agi_flee_combat.outcome == &"fled", "민첩 버프 연동으로 무리 우두머리 도주에 성공해야 함")
	var flee_events: Array = agi_flee_turn.get("events", []) as Array
	assert(int((flee_events[0] as Dictionary).get("agility_bonus", 0)) == 5, "도망 이벤트에 agility_bonus(5)가 기록되어야 함")

	var combat_check: Dictionary = agi_flee_combat.roll_check(&"force_door", {"forced_die": 3, "tool_bonus": 1, "item_bonus": 1, "dc": 7}, gs)
	assert(bool(combat_check.get("ok", false)) and bool(combat_check.get("success", false)) and int(combat_check.get("total", 0)) == 7, "DiceCombat.roll_check 합산(3+2+1+1=7) 불일치")
	print("[PASS] 7. 민첩 도망 보정 연동 및 독립 판정(roll_check) 분해 확인")

	# 8) 전투 진입 AP 1 강제 소모 / AP 0 시 HP -20(음수 방어·사망 전이·중복 차감 차단) 확인
	gs.reset_state(false)
	var ap_combat = combat_script.new(
		{"attack": 12, "defense": 1, "agility": 5},
		{"id": "zombie", "hp": 6, "max_hp": 6, "attack": 1, "defense": 0, "agility": 1},
		gs,
		801
	)
	ap_combat.set_forced_rolls([6, 1, 6])
	assert(bool(ap_combat.execute_turn(&"unarmed_attack").get("ok", false)) and ap_combat.outcome == &"victory", "AP 1 소모 확인 전투 승리해야 함")
	var ap_apply: Dictionary = ap_combat.apply_to_game_state(gs)
	assert(bool(ap_apply.get("ok", false)) and int(ap_apply.get("ap_spent", 0)) == 1 and int(ap_apply.get("hp_penalty", -1)) == 0, "AP 보유 시 전투 진입은 AP 1만 소모해야 함")
	assert(gs.current_ap == 3 and gs.hp == 100, "AP 4->3 소모 및 HP 100 유지 확인")
	var dup_entry: Dictionary = ap_combat.apply_combat_entry_cost(gs)
	assert(not bool(dup_entry.get("ok", true)) and dup_entry.get("reason", &"") == &"already_applied", "전투 진입 비용 중복 차감은 차단되어야 함")

	# AP 0 상태에서 전투 시 HP 20 차감 확인
	gs.reset_state(false)
	assert(gs.consume_ap(4) and gs.current_ap == 0, "AP 0 세팅 실패")
	var zero_ap_combat = combat_script.new(
		{"attack": 12, "defense": 1, "agility": 5},
		{"id": "zombie", "hp": 6, "max_hp": 6, "attack": 1, "defense": 0, "agility": 1},
		gs,
		802
	)
	zero_ap_combat.set_forced_rolls([6, 1, 6])
	assert(bool(zero_ap_combat.execute_turn(&"unarmed_attack").get("ok", false)) and zero_ap_combat.outcome == &"victory", "AP 0 전투 승리해야 함")
	var zero_ap_apply: Dictionary = zero_ap_combat.apply_to_game_state(gs)
	assert(bool(zero_ap_apply.get("ok", false)) and int(zero_ap_apply.get("ap_spent", -1)) == 0 and int(zero_ap_apply.get("hp_penalty", 0)) == 20, "AP 0 전투 시 HP 20 차감되어야 함")
	assert(gs.current_ap == 0 and gs.hp == 80 and gs.is_alive(), "AP 0 유지 및 HP 100->80 확인")

	# AP 0 & HP 15 상태에서 전투 진입 시 음수 방어(HP 0) 및 사망 전이(is_alive == false) 확인
	gs.reset_state(false)
	assert(gs.consume_ap(4), "AP 0 세팅 실패")
	gs.set_hp(15)
	var lethal_entry: Dictionary = gs.consume_combat_entry_cost()
	assert(int(lethal_entry.get("ap_spent", -1)) == 0 and int(lethal_entry.get("hp_penalty", 0)) == 15, "HP 15에서 -20 차감 시 실제 차감은 15여야 함")
	assert(gs.hp == 0 and not gs.is_alive() and not bool(lethal_entry.get("is_alive", true)), "HP 음수 방어(0 클램프) 및 사망 전이(is_alive == false) 확인")
	print("[PASS] 8. 전투 진입 AP 1 강제 소모·AP 0 시 HP -20(음수 방어·사망 전이) 확인")

	# 9) 일차별 적 풀/위협도 스케일링 및 기존 전투 진입 비용·감염 페널티 비회귀 확인
	var ds1: Dictionary = combat_script.get_day_combat_scaling(1)
	var ds2: Dictionary = combat_script.get_day_combat_scaling(2)
	var ds4: Dictionary = combat_script.get_day_combat_scaling(4)
	assert(ds1.get("threat_level", &"") == combat_script.THREAT_LOW and int(ds1.get("hp_bonus", -1)) == 0 and int(ds1.get("attack_bonus", -1)) == 0, "Day 1 전투 스케일링 불일치")
	assert(ds2.get("threat_level", &"") == combat_script.THREAT_MEDIUM and int(ds2.get("hp_bonus", -1)) == 3 and int(ds2.get("attack_bonus", -1)) == 0, "Day 2 전투 스케일링 불일치")
	assert(ds4.get("threat_level", &"") == combat_script.THREAT_HIGH and int(ds4.get("hp_bonus", -1)) == 6 and int(ds4.get("attack_bonus", -1)) == 1, "Day 4 전투 스케일링 불일치")

	var pool_d1: Array[StringName] = combat_script.get_preset_pool_for_day(1)
	var pool_d4: Array[StringName] = combat_script.get_preset_pool_for_day(4)
	assert(pool_d1.has(&"zombie") and not pool_d1.has(&"armored_stalker"), "Day 1 적 풀에는 초반 적이 포함되어야 함")
	assert(pool_d4.has(&"armored_stalker") and pool_d4.has(&"pack_alpha"), "Day 4 적 풀에는 고위협 적이 포함되어야 함")
	assert(combat_script.pick_enemy_preset_for_day(4, 0) == pool_d4[0], "pick_enemy_preset_for_day 순환 선택 불일치")

	gs.reset_state(false)
	gs.set_difficulty(&"normal")
	var z_d1 = combat_script.new({}, {"preset": &"zombie", "day": 1}, gs, 901)
	var z_d4 = combat_script.new({}, {"preset": &"zombie", "day": 4}, gs, 902)
	var z_d4_optout = combat_script.new({}, {"preset": &"zombie", "day": 4, "apply_day_scaling": false}, gs, 903)
	var base_z: Dictionary = combat_script.get_enemy_preset(&"zombie")
	var hp_mult: float = gs.get_enemy_stat_multiplier("enemy_hp_pct", 1)
	var atk_mult: float = gs.get_enemy_stat_multiplier("enemy_attack_pct", 1)
	var d4_scale: Dictionary = combat_script.get_day_combat_scaling(4)
	var exp_hp_d1: int = maxi(1, roundi(float(base_z["max_hp"]) * hp_mult))
	var exp_atk_d1: int = maxi(1, roundi(float(base_z["attack"]) * atk_mult))
	var exp_hp_d4: int = maxi(1, roundi(float(int(base_z["max_hp"]) + int(d4_scale["hp_bonus"])) * hp_mult))
	var exp_atk_d4: int = maxi(1, roundi(float(int(base_z["attack"]) + int(d4_scale["attack_bonus"])) * atk_mult))
	assert(int(z_d1.enemy["max_hp"]) == exp_hp_d1 and int(z_d1.enemy["attack"]) == exp_atk_d1 and z_d1.enemy["threat_level"] == combat_script.THREAT_LOW, "Day 1 좀비 기본 스탯 불일치: %s/%s" % [z_d1.enemy["max_hp"], z_d1.enemy["attack"]])
	assert(int(z_d4.enemy["max_hp"]) == exp_hp_d4 and int(z_d4.enemy["attack"]) == exp_atk_d4 and z_d4.enemy["threat_level"] == combat_script.THREAT_MEDIUM, "Day 4 좀비 HP+6·ATK+1·위협 승급 불일치: %s/%s" % [z_d4.enemy["max_hp"], z_d4.enemy["attack"]])
	assert(int(z_d4_optout.enemy["max_hp"]) == exp_hp_d1 and int(z_d4_optout.enemy["attack"]) == exp_atk_d1, "apply_day_scaling=false 옵션이 존중되어야 함")

	# Day 4 감염 상태에서도 roll_check 감염 페널티 비회귀 확인
	gs.set_infection(50)
	var inf_check: Dictionary = z_d4.roll_check(&"force_door", {"forced_die": 4, "dc": 7}, gs)
	assert(int(inf_check.get("infection_penalty", 0)) < 0, "Day 4 전투 세션에서도 감염 페널티가 roll_check에 유지되어야 함")
	print("[PASS] 9. 일차별 적 풀·위협도 스케일링 및 감염 판정 비회귀 확인")

	# 10) 시안 B Phase 2: CombatSession.execute_action() 순수 로직 (DEFEND 제외 3버튼, 다중 타겟팅, 2d6 명중률,
	#     AP 1 소모 / AP 0 시 HP -20, USE ITEM AP 0, FLEE, 적 도감 카탈로그 링 컬러·행동 패턴·드롭 xN)
	var session_script := load("res://scripts/core/combat_session.gd")
	assert(session_script != null, "combat_session.gd 로드 실패")
	var avail_acts: Array = session_script.get_available_actions()
	assert(
		avail_acts.size() == 4
		and avail_acts.has(&"attack")
		and avail_acts.has(&"defend")
		and avail_acts.has(&"use_item")
		and avail_acts.has(&"flee"),
		"CombatSession 가용 액션은 ATTACK / DEFEND / USE ITEM / FLEE 4종이어야 함"
	)

	gs.reset_state(false)
	gs.set_hp(80)
	gs.add_card({"id": "bandage", "tags": ["의약품", "일회용"]}, true)
	var sess = session_script.new(
		{"attack": 8, "defense": 1, "agility": 4, "weapon_bonus": 2},
		[
			{"preset": &"zombie", "hp": 10, "max_hp": 10, "apply_day_scaling": false},
			{"preset": &"raider", "hp": 12, "max_hp": 12, "apply_day_scaling": false},
		],
		gs,
		2026
	)
	# DEFEND(방어/버티기): 받는 피해 50% 감소 + 다음 공격 반격 보너스(명중+1, 피해+2)
	var def_sess = session_script.new(
		{"hp": 80, "max_hp": 80, "attack": 4, "defense": 0, "agility": 4, "weapon_bonus": 0},
		[{"preset": &"zombie", "hp": 25, "max_hp": 25, "attack": 6, "defense": 0, "agility": 1, "apply_day_scaling": false}],
		null,
		2027
	)
	def_sess.enemies[0]["next_intent"] = &"heavy_strike"
	def_sess.set_forced_rolls([6, 1, 6]) # 적 명중(6+6-1 vs 1+4), 피해 주사위 6 -> 원피해 6+6+2=14 -> 방어 50% = 7
	var def_rep: Dictionary = def_sess.execute_action(&"defend")
	assert(bool(def_rep.get("ok", false)) and int(def_sess.player["hp"]) == 73, "방어 시 받는 피해가 50%% 감소해야 함 (기대 HP 73, 실제 %d)" % int(def_sess.player["hp"]))
	assert(def_sess.get_counter_hit_bonus() == 1 and def_sess.get_counter_damage_bonus() == 2, "방어 후 다음 공격 반격 보너스(명중+1, 피해+2) 부여 누락")
	var exp_with_counter: Dictionary = def_sess.compute_expected_damage(0)
	assert(int(exp_with_counter["min_dmg"]) == 7 and int(exp_with_counter["max_dmg"]) == 12, "예상 피해에 반격 +2가 반영되어야 함: %s" % [exp_with_counter])

	# 예고 저지: 선공 명중 시 강타/물어뜯기 예고 취소(일반 공격으로 하향)
	def_sess.enemies[0]["next_intent"] = &"heavy_strike"
	def_sess.set_forced_rolls([6, 1, 2, 1, 6]) # 플레이어 명중(강타 저지) -> 적 반격 빗나감
	var int_rep: Dictionary = def_sess.execute_action(&"attack")
	assert(bool(int_rep.get("ok", false)), "예고 저지 공격 실패")
	var p_evs: Array = (int_rep["events"] as Array).filter(func(e: Dictionary) -> bool: return e["actor"] == &"player")
	var e_evs: Array = (int_rep["events"] as Array).filter(func(e: Dictionary) -> bool: return e["actor"] == &"enemy")
	assert(not p_evs.is_empty() and bool(p_evs[0].get("interrupted", false)) and p_evs[0].get("interrupted_intent", &"") == &"heavy_strike", "강타 예고 중인 적 명중 시 저지 플래그가 기록되어야 함")
	assert(not e_evs.is_empty() and e_evs[0].get("action", &"") == &"strike", "저지된 적은 이번 턴에 강타 대신 일반 공격으로 행동해야 함: %s" % [e_evs])
	assert(def_sess.get_counter_hit_bonus() == 0 and def_sess.get_counter_damage_bonus() == 0, "공격 후 반격 보너스가 소비되어야 함")

	# 다중 적 말 타겟팅 & 2d6 명중률·예상 피해·턴 순서 확인 (좀비 민첩1 vs 약탈자 민첩3)
	var hit_z: int = int(sess.compute_hit_chance(0).get("percent", -1))
	var hit_r: int = int(sess.compute_hit_chance(1).get("percent", -1))
	assert(hit_z > 0 and hit_r > 0 and hit_z >= hit_r, "명중률 계산이 타겟 민첩에 따라 정확히 반영되어야 함")
	var exp_dmg: Dictionary = sess.compute_expected_damage(0)
	assert(int(exp_dmg.get("min_dmg", 0)) >= 1 and int(exp_dmg.get("max_dmg", 0)) >= int(exp_dmg.get("min_dmg", 0)) and int(exp_dmg.get("crit_chance_pct", 0)) == 17, "예상 피해 범위·치명타 계산 불일치")
	var turn_order: Array[String] = sess.get_turn_order_names()
	assert(turn_order.size() == 3 and turn_order[0] == "생존자", "민첩 기반 턴 순서(생존자 선공) 계산 불일치")
	assert(sess.select_target(1) and sess.selected_target_index == 1, "2번 적 말(약탈자) 타겟팅 전환 실패")

	# 전투 돌입 시 AP 1 1회 소모 (4 -> 3) 확인
	assert(gs.current_ap == 3 and int(sess.get_entry_cost_info().get("ap_spent", 0)) == 1, "전투 돌입 시 AP 1이 1회 소모(4->3)되어야 함")

	# USE ITEM: AP 0 소모, HP 회복 (80 -> 100)
	var ap_before_item: int = gs.current_ap
	var item_rep: Dictionary = sess.execute_action(&"use_item")
	assert(bool(item_rep.get("ok", false)) and int(item_rep.get("ap_spent", -1)) == 0 and gs.current_ap == ap_before_item and int(sess.player["hp"]) == 100, "USE ITEM은 AP 0 소모 및 HP 회복을 반영해야 함")

	# ATTACK (전투 중 AP 소모 0 · 주사위 판정): 타겟 #1(약탈자) 처치 -> 자동 타겟 #0(좀비) 전환
	sess.enemies[0]["next_intent"] = &"guard"
	sess.enemies[1]["next_intent"] = &"strike"
	sess.set_forced_rolls([6, 1, 6]) # 명중(6+10>=1+3), 피해(6+10-2=14>=12) -> 약탈자 처치
	var atk_rep: Dictionary = sess.execute_action(&"attack")
	assert(bool(atk_rep.get("ok", false)) and int(atk_rep.get("ap_spent", -1)) == 0 and gs.current_ap == 3, "전투 중 ATTACK은 추가 AP 소모 없이(AP 3 유지) 주사위 굴림으로 판정해야 함")
	assert(not bool(sess.enemies[1]["alive"]) and sess.selected_target_index == 0, "타겟 처치 후 살아있는 다음 적 말(#0)로 자동 전환되어야 함")
	assert(not (sess.last_dice_snapshot as Dictionary).is_empty() and int((sess.last_dice_snapshot as Dictionary).get("player_die", 0)) == 6, "주사위 바 스냅샷이 기록되어야 함")

	# 연속 ATTACK도 AP 소모 0 · 주사위 판정으로 최종 적 처치 승리
	sess.enemies[0]["next_intent"] = &"guard"
	sess.set_forced_rolls([6, 1, 6])
	var atk2_rep: Dictionary = sess.execute_action(&"attack")
	assert(bool(atk2_rep.get("ok", false)) and int(atk2_rep.get("ap_spent", -1)) == 0 and int(atk2_rep.get("hp_penalty", -1)) == 0 and gs.current_ap == 3, "연속 ATTACK도 AP 소모 0·추가 HP 페널티 없이 주사위로 판정해야 함")
	assert(sess.outcome == &"victory" and gs.hp == 100, "최종 적 처치 승리 및 HP 유지 상태 불일치")
	var sess_apply: Dictionary = sess.apply_to_game_state(gs, true, false)
	assert(bool(sess_apply.get("ok", false)) and int(sess_apply.get("ap_spent", 0)) == 1 and gs.has_encountered_enemy("zombie") and gs.has_encountered_enemy("raider"), "전투 결과 반영 시 돌입 AP 1 및 조우 적 도감 기록이 남아야 함")

	# AP 0 상태에서 전투 돌입 시 1회 HP -20 페널티, 이후 전투 중 ATTACK은 추가 HP 페널티 없이 주사위 판정
	assert(gs.consume_ap(3) and gs.current_ap == 0, "AP 0 세팅 실패")
	var zero_sess = session_script.new(
		{"attack": 10, "defense": 1, "agility": 4},
		[{"preset": &"zombie", "hp": 8, "max_hp": 8, "apply_day_scaling": false}],
		gs,
		2027
	)
	assert(int(zero_sess.get_entry_cost_info().get("hp_penalty", 0)) == 20 and gs.hp == 80 and int(zero_sess.player["hp"]) == 80, "AP 0 전투 돌입 시 1회 HP -20 페널티가 적용되어야 함")
	zero_sess.enemies[0]["next_intent"] = &"guard"
	zero_sess.set_forced_rolls([6, 1, 6])
	var zero_atk_rep: Dictionary = zero_sess.execute_action(&"attack")
	assert(bool(zero_atk_rep.get("ok", false)) and int(zero_atk_rep.get("ap_spent", -1)) == 0 and int(zero_atk_rep.get("hp_penalty", -1)) == 0 and zero_sess.outcome == &"victory", "전투 중 ATTACK은 AP 0이어도 추가 HP 페널티 없이 주사위로 승리해야 함")
	var zero_sess_apply: Dictionary = zero_sess.apply_to_game_state(gs, true, false)
	assert(bool(zero_sess_apply.get("ok", false)) and gs.hp == 80, "AP 0 전투 종료 후 돌입 페널티(-20)만 1회 반영(HP 80)되어야 함")

	# 적 도감 카탈로그 검증 (위험도·별점·종류·서식지·약점·유물 힌트·베이스 링 컬러·행동 패턴·드롭 보상 xN)
	var intel_cat: Array = session_script.get_enemy_intel_catalog(gs.get_encountered_enemies())
	assert(intel_cat.size() >= 7, "적 도감 카탈로그는 7종 이상 프리셋을 포함해야 함")
	var found_raider_intel: bool = false
	for entry: Dictionary in intel_cat:
		if str(entry.get("id", "")) == "raider":
			found_raider_intel = true
			assert(
				bool(entry.get("encountered", false))
				and str(entry.get("ring_hex", "")) == "#B87314"
				and str(entry.get("danger_stars", "")) == "★★☆"
				and not str(entry.get("weakness", "")).is_empty()
				and not str(entry.get("habitats", "")).is_empty()
				and not str(entry.get("relic_hint", "")).is_empty()
				and int(entry.get("movement_hexes", 0)) >= 1
				and not (entry.get("patterns", []) as Array).is_empty()
				and str(((entry.get("drops", []) as Array)[0] as Dictionary).get("display", "")).contains("x1"),
				"약탈자 도감 메타(조우·별점·약점·서식지·유물 힌트·베이스 링·행동 패턴·드롭 xN) 불일치"
			)
	assert(found_raider_intel, "약탈자 도감 항목을 찾을 수 없음")
	print("[PASS] 10. 시안 B Phase 2+3단계 CombatSession.execute_action() 3버튼·아레나 예측·턴 순서·적 도감 메타 확인")

	# 11) N-13: 유물 도주 보너스가 실제 도주 판정과 표시 확률에 반영됨
	gs.reset_state(false)
	var flee_foe: Array = [{"preset": &"pack_alpha", "agility": 20, "apply_day_scaling": false}]
	var plain_sess = load("res://scripts/core/combat_session.gd").new({}, flee_foe, gs, 11)
	assert(int(plain_sess.compute_flee_chance().get("percent", -1)) == 0, "보너스가 없으면 도주율 0%여야 함")
	gs.add_relic({"id": "runner_charm", "flee_bonus_pct": 10})
	gs.refill_ap()
	var charm_sess = load("res://scripts/core/combat_session.gd").new({}, flee_foe, gs, 11)
	assert(int(charm_sess.compute_flee_chance().get("percent", -1)) == 10, "도주율 +10% 유물이 표시 확률에 반영되어야 함")
	# 연막탄 +40%p: 주사위 승률 0%·유물 10%에 그대로 더해지고, 실제 재도전 확률도 같아야 함
	charm_sess.player["item_flee_bonus_pct"] = 40
	var smoke_flee: Dictionary = charm_sess.compute_flee_chance()
	assert(int(smoke_flee.get("percent", -1)) == 50 and int(smoke_flee.get("retry_pct", -1)) == 50, "연막탄 도주 보정 계산 불일치")
	charm_sess.player["item_flee_bonus_pct"] = 0
	charm_sess.player["flee_bonus_pct"] = 100
	charm_sess.execute_action(&"flee")
	assert(charm_sess.outcome == &"fled", "도주 보너스가 실제 판정에 반영되어야 함")
	print("[PASS] 11. 유물 도주 보너스의 표시 확률·실제 판정 반영 확인")

	# 12) 총: 맞든 빗나가든 1발, 0이 되어도 부서지지 않고 보너스가 사라진다
	var gun_session: GDScript = load("res://scripts/core/combat_session.gd")
	gs.reset_state(false)
	gs.clear_cards()
	gs.add_card({"id": "pistol", "durability": 2})
	gs.equip_card_at(0)
	gs.refill_ap()
	gs.stat_exp.clear()
	assert(gs.get_gear_bonus(gs.get_equipped_item("weapon"), "weapon_bonus") == 6, "권총 공격력은 +6이어야 함")
	var gun_fight = gun_session.new({}, [{"preset": &"zombie", "hp": 500, "max_hp": 500, "agility": 3, "apply_day_scaling": false}], gs, 11)
	for shot: Array in [[1, 1], [6, 0]]: # [명중 주사위, 남는 탄약]
		gun_fight.player["hp"] = 100
		gun_fight.set_forced_rolls([shot[0], 6 if shot[0] == 1 else 1, 3])
		gun_fight.execute_action(&"attack")
		assert(int(gs.get_equipped_item("weapon").get("durability", -1)) == shot[1], "한 번 쏠 때마다 탄약이 1씩 줄어야 함")
	assert(gun_fight.gun_shots == [2, 2] and int(gun_fight.player["weapon_bonus"]) == 0, "총소리는 발마다 2단계, 빈 총은 보너스가 없어야 함")
	assert(gs.get_equipped_item("weapon").get("id", "") == "pistol" and gs.get_gear_bonus(gs.get_equipped_item("weapon"), "weapon_bonus") == 0, "빈 총은 부서지지 않아야 함")
	assert(int(gs.stat_exp.get("strength", 0)) == 0 and gun_fight._growth_exp["strength"] == 0, "총은 근력 경험을 주지 않아야 함")
	gun_fight.player["hp"] = 100
	gun_fight.execute_action(&"attack")
	assert(gun_fight.gun_shots.size() == 2 and gs.get_equipped_item("weapon")["durability"] == 0, "빈 총으로 때리면 소음도 탄약도 쓰지 않아야 함")
	gs.add_card({"id": "axe"})
	assert(gs.get_combat_weapon()["id"] == "axe", "총이 비면 가방의 근접 무기를 써야 함")
	# 산탄총은 다른 적에게도 절반, 사냥용 소총은 첫 발만 +3
	for gun_id: String in ["shotgun", "hunting_rifle"]:
		gs.reset_state(false)
		gs.clear_cards()
		gs.add_card({"id": gun_id, "durability": 3})
		gs.equip_card_at(0)
		gs.refill_ap()
		var fight = gun_session.new({}, [{"preset": &"zombie", "hp": 90, "max_hp": 90, "apply_day_scaling": false}, {"preset": &"zombie", "hp": 90, "max_hp": 90, "apply_day_scaling": false}], gs, 11)
		assert(int(fight.compute_hit_chance()["first_shot_bonus"]) == (3 if gun_id == "hunting_rifle" else 0), "첫 사격 보너스 불일치")
		fight.set_forced_rolls([6, 1, 4])
		fight.execute_action(&"attack")
		var dealt: Array = [90 - int(fight.enemies[0]["hp"]), 90 - int(fight.enemies[1]["hp"])]
		assert(dealt[0] > 0 and dealt[1] == (maxi(1, dealt[0] / 2) if gun_id == "shotgun" else 0), "%s 피해가 어긋남: %s" % [gun_id, dealt])
		assert(int(fight.compute_hit_chance()["first_shot_bonus"]) == 0, "첫 사격 보너스는 한 번이어야 함")
	print("[PASS] 12. 총의 탄약 소모·빈 총·소음·산탄·첫 사격 확인")

	gs.free()
	quit(0)
