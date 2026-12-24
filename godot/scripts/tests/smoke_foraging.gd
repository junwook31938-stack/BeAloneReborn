extends SceneTree

func _initialize() -> void:
    var gs_script := load("res://scripts/core/game_state.gd")
    var grid_script := load("res://scripts/core/hex_grid.gd")
    var forage_script := load("res://scripts/core/foraging_system.gd")
    if gs_script == null or grid_script == null or forage_script == null:
        push_error("필수 스크립트 로드 실패")
        quit(1)
        return

    # 1) GameState 부재 방어
    var sys_no_gs = forage_script.new()
    var res_no_gs = sys_no_gs.forage_at(Vector2i(0, 0), true, true)
    assert(not bool(res_no_gs.get("ok", false)), "GameState 없을 때 채집은 실패해야 함")
    print("[PASS] 1. GameState 부재 방어")

    # 2) HexGrid 데모 맵 생성 + 채집 가능/불가 좌표 지정
    var gs = gs_script.new()
    gs.reset_state(false)
    var grid = grid_script.new(gs)
    grid.generate_demo_map(3, 2026)

    var forage_coord := Vector2i(0, 0)
    var blocked_coord := Vector2i(1, 0)

    # 데모 맵 좌표의 지형을 테스트 목적에 맞게 맞춤(시그니처가 다르면 아래 블록만 조정)
    if grid.has_method("set_tile"):
        var t_ok: Dictionary = grid.get_tile(forage_coord)
        if not t_ok.is_empty():
            grid.set_tile(forage_coord, &"forest", int(t_ok.get("elevation", 0)))
        var t_blk: Dictionary = grid.get_tile(blocked_coord)
        if not t_blk.is_empty():
            grid.set_tile(blocked_coord, &"water", int(t_blk.get("elevation", 0)))

    var sys = forage_script.new(grid, gs, 42)
    var ap_before: int = gs.current_ap
    var res_ok = sys.forage_at(forage_coord, true, true)
    assert(bool(res_ok.get("ok", false)), "forest 채집은 성공해야 함: " + str(res_ok))
    assert(gs.current_ap < ap_before, "채집 시 AP가 차감되어야 함")
    assert(gs.get_card_count() >= 1, "채집 시 카드가 최소 1장 추가되어야 함")
    print("[PASS] 2. 정상 채집: ap=", gs.current_ap, " cards=", gs.get_card_count())

    # 3) 40장 초과 적재 후 이동 제한 연동 확인
    gs.reset_state(false)
    for i in range(40):
        gs.add_card({"id": "scrap_%d" % i}, true)
    assert(gs.can_move_with_inventory(), "40장에서는 이동 가능해야 함")
    var _overflow_res = sys.forage_at(forage_coord, false, true)
    if gs.get_card_count() > 40:
        assert(not gs.can_move_with_inventory(), "40장 초과 시 can_move_with_inventory()는 false여야 함")
    print("[PASS] 3. 40장 제한 연동: cards=", gs.get_card_count(), " can_move=", gs.can_move_with_inventory())

    # 4) 이동 불가 지형 차단 (AP 불변)
    gs.reset_state(false)
    ap_before = gs.current_ap
    var res_blocked = sys.forage_at(blocked_coord, true, true)
    assert(not bool(res_blocked.get("ok", false)), "water 채집은 차단되어야 함: " + str(res_blocked))
    assert(gs.current_ap == ap_before, "차단 시 AP가 변하면 안 됨")
    print("[PASS] 4. 불가 지형 차단")

    # 5) 소음 임계치 도달/0 이하 비활성화 방어 + 전투 종료 후 감쇠/리셋 회귀 확인
    gs.reset_state(false)
    sys.reset_noise()
    sys.set_noise_encounter_threshold(0)
    sys.add_noise(10, forage_coord)
    assert(not sys.is_noise_threshold_reached(), "임계치 0 이하(비활성화)에서는 도달 판정이 false여야 함")

    sys.reset_noise()
    sys.set_noise_encounter_threshold(forage_script.NOISE_ENCOUNTER_THRESHOLD)
    var encounter_count := [0]
    sys.encounter_triggered.connect(func(_c, _n, _t): encounter_count[0] += 1)
    var forage_terrain: StringName = sys.get_hex_grid().get_terrain(forage_coord)
    sys.set_noise_encounter_threshold(forage_script.FORAGE_TABLE[&"city"]["noise"] * 2)
    sys.get_hex_grid().set_tile(forage_coord, &"city", 2)
    var r1: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r1.get("ok", false)) and not bool(r1.get("encounter_triggered", false)), "1회 채집(소음 2/4)은 임계치 미만이어야 함")
    var r2: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r2.get("ok", false)) and bool(r2.get("encounter_triggered", false)), "2회 채집(소음 4/4)에서 인카운터가 트리거되어야 함")
    assert(encounter_count[0] == 1, "encounter_triggered 시그널이 1회 발행되어야 함")
    sys.get_hex_grid().set_tile(forage_coord, forage_terrain, 2)
    var quiet_before: int = sys.accumulated_noise
    assert(sys.forage_at(forage_coord, true, true)["ok"] and sys.accumulated_noise == quiet_before, "야외 채집은 소음을 내지 않아야 함")

    var noise_after_flee: int = sys.resolve_noise_after_combat(&"fled")
    assert(noise_after_flee > 0 and noise_after_flee < forage_script.NOISE_ENCOUNTER_THRESHOLD, "도주 후 소음이 감쇠되어야 함")
    var noise_after_win: int = sys.resolve_noise_after_combat(&"victory")
    assert(noise_after_win == 0 and not sys.is_noise_threshold_reached(), "승리 후 소음이 0으로 리셋되어야 함")
    print("[PASS] 5. 소음 임계치/비활성화 방어 및 전투 후 감쇠·리셋 확인")

    # 6) 카드 효과 사용 + 최소 맵 이벤트 3종(보급품 캐시, 소음 함정, 무전 단서) 회귀 확인
    gs.reset_state(false)
    sys.reset_noise()
    gs.set_hp(50)
    gs.set_hunger(40)
    gs.add_card({"id": "bandage", "tags": ["의약품", "일회용"]}, true)
    var use_res: Dictionary = sys.use_first_usable_card(gs)
    assert(bool(use_res.get("ok", false)), "붕대 카드 사용은 성공해야 함")
    assert(gs.hp > 50 and gs.get_card_count() == 0, "붕대 사용 시 HP 회복 및 카드 소모되어야 함")

    var ev_cache: Dictionary = sys.try_trigger_map_event(forage_coord, &"move", &"supply_cache", gs)
    assert(bool(ev_cache.get("triggered", false)) and gs.get_card_count() == 1, "보급품 캐시 이벤트는 보급 카드를 추가해야 함")

    var stress_before_trap: int = gs.stress
    var ev_trap: Dictionary = sys.try_trigger_map_event(forage_coord, &"forage", &"noise_trap", gs)
    assert(bool(ev_trap.get("triggered", false)) and sys.accumulated_noise >= 2 and gs.stress > stress_before_trap, "소음 함정 이벤트는 소음과 스트레스를 증가시켜야 함")

    var stress_before_clue: int = gs.stress
    var ev_clue: Dictionary = sys.try_trigger_map_event(forage_coord, &"move", &"radio_clue", gs)
    assert(bool(ev_clue.get("triggered", false)) and gs.stress < stress_before_clue and gs.get_card_count() == 2, "무전 단서 이벤트는 스트레스 완화 및 단서 카드를 추가해야 함")

    # 비사용 재료 카드는 not_usable 거절(카드·바이탈 불변), 메타 보유 단서 카드는 사용 가능 확인
    gs.reset_state(false)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    var unusable_res: Dictionary = sys.use_card_at(0, gs)
    assert(not bool(unusable_res.get("ok", false)) and unusable_res.get("reason", &"") == &"not_usable" and gs.get_card_count() == 1, "재료 카드는 사용 거절되고 소모되지 않아야 함")
    print("[PASS] 6. 카드 효과 사용 및 맵 이벤트 3종 확인")

    # 7) 맵 이벤트 2지선다 분기(safe/risky, choice_a/choice_b 별칭) 결과 차이 회귀 확인
    gs.reset_state(false)
    sys.reset_noise()
    var offer: Dictionary = sys.roll_map_event_offer(forage_coord, &"move", &"supply_cache", 1.0)
    assert(bool(offer.get("triggered", false)) and (offer.get("choices", {}) as Dictionary).has(&"safe") and (offer.get("choices", {}) as Dictionary).has(&"risky"), "맵 이벤트 오퍼는 safe/risky 2지선다를 제공해야 함")
    assert(gs.get_card_count() == 0 and sys.accumulated_noise == 0, "오퍼 추첨만으로는 GameState/소음이 변하면 안 됨")

    var sc_safe: Dictionary = sys.resolve_map_event(&"supply_cache", &"safe", forage_coord, &"move", gs)
    assert(bool(sc_safe.get("ok", false)) and gs.get_card_count() == 1 and sys.accumulated_noise == 0, "보급품 캐시 safe 분기는 카드 1장·소음 0이어야 함")

    gs.reset_state(false)
    sys.reset_noise()
    var hp_before_risky: int = gs.hp
    var stress_before_risky: int = gs.stress
    var sc_risky: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs)
    assert(bool(sc_risky.get("ok", false)) and gs.get_card_count() == 2 and sys.accumulated_noise == 2 and gs.stress > stress_before_risky and gs.hp < hp_before_risky, "보급품 캐시 risky 분기는 카드 2장·HP 감소·소음+2·스트레스 증가여야 함")

    # 소음 함정 safe(소음 감쇠 -1) vs risky(HP 감소·소음+3·붕대 kind/delta 메타 카드)
    gs.reset_state(false)
    sys.reset_noise()
    sys.add_noise(3, forage_coord)
    var trap_safe: Dictionary = sys.resolve_map_event(&"noise_trap", &"safe", forage_coord, &"move", gs)
    assert(bool(trap_safe.get("ok", false)) and sys.accumulated_noise == 2 and int(trap_safe.get("noise_delta", 0)) == -1 and gs.get_card_count() == 0, "소음 함정 safe 분기는 소음 감쇠(-1)여야 함")
    sys.reset_noise()
    var hp_before_trap_risky: int = gs.hp
    var trap_risky: Dictionary = sys.resolve_map_event(&"noise_trap", &"risky", forage_coord, &"move", gs)
    assert(bool(trap_risky.get("ok", false)) and sys.accumulated_noise == 3 and gs.hp < hp_before_trap_risky and gs.get_card_count() == 1, "소음 함정 risky 분기는 HP 감소·소음+3·보상 카드 1장이어야 함")
    var trap_card: Dictionary = trap_risky.get("added_card", {}) as Dictionary
    assert(str(trap_card.get("id", "")) == "snare" and int(trap_card.get("durability", 0)) == 4, "소음 함정을 걷으면 다시 설치할 수 있는 덫을 얻어야 함")

    gs.reset_state(false)
    sys.reset_noise()
    gs.set_stress(30)
    var clue_b: Dictionary = sys.try_trigger_map_event(forage_coord, &"forage", &"radio_clue", gs, 1.0, &"choice_b")
    assert(bool(clue_b.get("ok", false)) and gs.stress == 18 and gs.get_card_count() == 2 and sys.accumulated_noise == 2, "무전 단서 choice_b(risky) 분기는 STR-12·카드 2장·소음+2여야 함")

    # 40장 상한(allow_overflow = false) 시 맵 이벤트 2장 보상 안전 처리(1장 추가 + 1장 skipped_cards)
    gs.reset_state(false)
    sys.reset_noise()
    for fill_idx: int in range(39):
        gs.add_card({"id": "fill_%d" % fill_idx, "tags": ["재료"]}, false)
    var cap_ev: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs, false)
    assert(bool(cap_ev.get("ok", false)) and gs.get_card_count() == 40 and gs.can_move_with_inventory(), "엄격 40장 상한에서는 40장을 넘지 않아야 함")
    assert((cap_ev.get("added_cards", []) as Array).size() == 1 and (cap_ev.get("skipped_cards", []) as Array).size() == 1, "상한 초과 보상 1장은 skipped_cards로 안전 보류되어야 함")
    print("[PASS] 7. 맵 이벤트 2지선다 분기(HP/소음 증감/메타/40장 상한) 확인")

    # 8) GDD [STAT-01]~[STAT-03]: 민첩 소음 감쇠 보정 및 독립 판정(roll_check) 구성 요소 분해 확인
    gs.reset_state(false)
    sys.reset_noise()
    sys.set_noise_encounter_threshold(6)
    sys.accumulated_noise = 6
    var decay_base: int = sys.resolve_noise_after_combat(&"fled", gs) # 기본 민첩 2 (offset 0) -> 감쇠 3 -> 잔여 3

    gs.apply_stat_modifier("agility", 2) # 민첩 4 (offset +2) -> 추가 감쇠 +2 -> 감쇠 5 -> 잔여 1
    sys.accumulated_noise = 6
    var decay_buff: int = sys.resolve_noise_after_combat(&"fled", gs)
    assert(decay_buff < decay_base, "민첩 버프 시 도주 후 소음 감쇠가 더 커져 잔여 소음이 줄어야 함")

    gs.clear_stat_modifiers()
    gs.apply_stat_modifier("agility", -1) # 민첩 1 (offset -1) -> 감쇠 2 -> 잔여 4
    sys.accumulated_noise = 6
    var decay_debuff: int = sys.resolve_noise_after_combat(&"fled", gs)
    assert(decay_debuff > decay_base, "민첩 디버프 시 도주 후 소음 감쇠가 줄어 잔여 소음이 더 커야 함")

    # 독립 판정: 문 강제 개방(force_door) & 장치 해제(disarm_device) 분해 내역 확인
    gs.reset_state(false)
    gs.apply_stat_modifier("strength", 1) # 근력 3
    gs.add_card({"id": "knife", "tags": ["무기"]}, true) # 도구 보정 +2
    gs.add_card({"id": "rope", "tags": ["재료"]}, true) # 아이템 보정 +1
    var door_check: Dictionary = sys.roll_check(&"force_door", {"forced_die": 4, "dc": 9}, gs)
    assert(bool(door_check.get("ok", false)) and bool(door_check.get("success", false)), "문 강제 개방 판정 성공(4+3+2+1=10 >= 9)해야 함")
    assert(int(door_check.get("total", 0)) == 10, "문 강제 개방 합산(4+3+2+1=10) 불일치")
    var door_bd: Dictionary = door_check.get("breakdown", {}) as Dictionary
    assert(
        int(door_bd.get("die", 0)) == 4
        and int(door_bd.get("stat_bonus", 0)) == 3
        and int(door_bd.get("tool_bonus", 0)) == 2
        and int(door_bd.get("item_bonus", 0)) == 1,
        "문 강제 개방 구성 요소 분해 내역 불일치"
    )

    var disarm_check: Dictionary = sys.roll_check(&"disarm_device", {"forced_die": 1, "dc": 10}, gs)
    assert(bool(disarm_check.get("ok", false)) and not bool(disarm_check.get("success", true)), "장치 해제 DC 미달 시 실패해야 함")
    assert(str(disarm_check.get("summary_line", "")).contains("장치 해제"), "판정 한 줄 요약 문구 누락")
    print("[PASS] 8. 민첩 소음 감쇠 보정 및 독립 판정(문 강제 개방·장치 해제) 분해 확인")

    # 9) GDD v0.3: 강물 근처 씻기(감염 30 미만만 감소, 30 이상은 약 필요), 감염 백그라운드 보정, 확정 조합/분해(RNG 배제)
    gs.reset_state(false)
    gs.set_infection(25)
    var ap_before_wash: int = gs.current_ap
    var wash_ok: Dictionary = sys.wash_near_water(forage_coord, gs)
    assert(bool(wash_ok.get("ok", false)), "강물 인접 타일에서는 씻기가 성공해야 함")
    assert(gs.current_ap == ap_before_wash - 1, "씻기 시 AP 1이 소모되어야 함")
    assert(gs.infection == 15, "잠복 단계 씻기는 감염을 10 낮춰야 함(25->15)")
    gs.set_infection(40)
    var ap_before_refusal: int = gs.current_ap
    assert(sys.wash_near_water(forage_coord, gs).get("reason", &"") == &"needs_medicine" and gs.infection == 40 and gs.current_ap == ap_before_refusal, "감염 30 이상은 씻기로 낮출 수 없고 AP도 쓰지 않아야 함")

    # 감염(40 >= 30) 백그라운드 보정(-1)이 독립 판정에 반영되는지 확인
    var inf_check: Dictionary = sys.roll_check(&"force_door", {"forced_die": 4, "dc": 10}, gs)
    var inf_bd: Dictionary = inf_check.get("breakdown", {}) as Dictionary
    assert(int(inf_bd.get("infection_penalty", 0)) == -1, "감염(40) 시 독립 판정 백그라운드 보정은 -1이어야 함")

    # 강물 비인접 타일에서는 씻기 거절 확인
    var dry_grid = grid_script.new(gs)
    dry_grid.set_tile(Vector2i.ZERO, &"plain", grid_script.VisibilityState.VISIBLE)
    var dry_sys = forage_script.new(dry_grid, gs, 7)
    var wash_fail: Dictionary = dry_sys.wash_near_water(Vector2i.ZERO, gs)
    assert(not bool(wash_fail.get("ok", true)) and wash_fail.get("reason", &"") == &"not_near_water", "강물 비인접 타일 씻기는 not_near_water로 거절되어야 함")
    assert(gs.infection == 40, "씻기 거절 시 감염이 변하면 안 됨")

    # 확정 조합/분해 (RNG 배제 + 내구도 상속 유지)
    gs.reset_state(false)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    gs.add_card({"id": "knife", "tags": ["무기"], "durability": 7}, true)
    gs.add_card({"id": "rope", "tags": ["재료"]}, true)
    var craft_res: Dictionary = sys.craft_deterministic(&"spear", gs)
    assert(bool(craft_res.get("ok", false)) and bool(craft_res.get("deterministic", false)), "창 확정 조합은 항상 성공해야 함")
    assert(gs.current_ap == 3 and int((craft_res.get("output_card", {}) as Dictionary).get("durability", -1)) == 7, "확정 조합 시 AP 1 소모 및 칼 내구도(7) 상속되어야 함")
    var dismantle_res: Dictionary = sys.dismantle_deterministic("spear", gs)
    assert(bool(dismantle_res.get("ok", false)) and bool(dismantle_res.get("deterministic", false)), "창 확정 분해는 항상 성공해야 함")
    var found_knife_dur: int = -1
    for card: Dictionary in gs.get_cards():
        if str(card.get("id", "")) == "knife":
            found_knife_dur = int(card.get("durability", -1))
    assert(found_knife_dur == 7, "창 확정 분해 시 칼 내구도(7)가 그대로 유지되어야 함")
    print("[PASS] 9. 강물 씻기(감염 30 미만 -10)·감염 보정·확정 조합/분해 확인")

    # 10) 강물(river) 인접 씻기 + 나뭇가지 확정 조합 모닥불(AP 1) 체온 회복 및 거점 보유 차단 확인
    gs.reset_state(false)
    var river_grid = grid_script.new(gs)
    river_grid.set_tile(Vector2i(0, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    river_grid.set_tile(Vector2i(1, 0), &"river", grid_script.VisibilityState.VISIBLE)
    var river_sys = forage_script.new(river_grid, gs, 99)
    assert(river_sys.is_near_river(Vector2i(0, 0)), "river 인접 타일은 is_near_river가 true여야 함")
    gs.set_infection(29)
    var river_wash: Dictionary = river_sys.wash_near_water(Vector2i(0, 0), gs, 1)
    assert(bool(river_wash.get("ok", false)) and gs.infection == 19, "river 인접 씻기는 감염을 10 낮춰야 함(29->19)")

    # 나뭇가지 2개로 모닥불 확정 조합 (RNG 배제) -> 저체온 상태에서 거점 없을 때 AP 1 체온 회복
    gs.reset_state(false)
    gs.set_body_temp(34.5)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    var camp_craft: Dictionary = river_sys.craft_deterministic(&"campfire", gs)
    assert(bool(camp_craft.get("ok", false)) and bool(camp_craft.get("deterministic", false)), "나뭇가지 모닥불 조합은 확정 성공해야 함")
    assert(gs.current_ap == 3, "모닥불 조합 시 AP 1이 소모되어야 함")

    var camp_use: Dictionary = river_sys.use_campfire(gs, 1, 1.5)
    assert(bool(camp_use.get("ok", false)) and gs.current_ap == 2 and is_equal_approx(gs.body_temp, 36.0), "거점 미보유 시 모닥불 사용으로 AP 1 소모 및 body_temp 회복(34.5->36.0)되어야 함")

    # 거점(주택/텐트) 보유 시 모닥불 사용 거절 확인
    gs.set_has_shelter(true)
    var camp_blocked: Dictionary = river_sys.use_campfire(gs, 1, 1.5)
    assert(not bool(camp_blocked.get("ok", true)) and camp_blocked.get("reason", &"") == &"has_shelter", "거점 보유 중에는 모닥불 사용이 has_shelter로 거절되어야 함")
    assert(gs.current_ap == 2 and is_equal_approx(gs.body_temp, 36.0), "모닥불 거절 시 AP와 체온이 변하면 안 됨")
    print("[PASS] 10. river 씻기(잠복 감염 -10)·나뭇가지 모닥불 확정 조합 및 AP 1 체온 회복·거점 차단 확인")

    # 11) 재방문 채집 확률 감소 및 1회성 POI 고갈 차단 회귀 확인
    gs.reset_state(false)
    var poi_grid = grid_script.new(gs)
    poi_grid.set_tile(Vector2i.ZERO, &"plain", grid_script.VisibilityState.VISIBLE)
    poi_grid.set_visit_count(Vector2i.ZERO, 1)
    poi_grid.set_tile_poi(Vector2i.ZERO, grid_script.POI_HOUSE, 1)
    var poi_sys = forage_script.new(poi_grid, gs, 77)
    poi_sys.set_noise_encounter_threshold(0)

    var p1: float = forage_script.get_forage_success_chance_for_visits(1)
    var p2: float = forage_script.get_forage_success_chance_for_visits(2)
    var p3: float = forage_script.get_forage_success_chance_for_visits(3)
    var p10: float = forage_script.get_forage_success_chance_for_visits(10)
    assert(is_equal_approx(p1, 1.0) and p2 < p1 and p3 < p2 and p10 >= 0.25, "재방문 횟수 증가 시 채집 확률이 단조 감소하고 하한 0.25를 유지해야 함")

    var first_poi_forage: Dictionary = poi_sys.forage_at(Vector2i.ZERO, true, true, gs)
    assert(bool(first_poi_forage.get("ok", false)) and bool(first_poi_forage.get("depleted", false)) and int(first_poi_forage.get("remaining_drops", -1)) == 0, "1회성 POI 채집 1회 후 고갈 상태가 되어야 함")
    assert(is_equal_approx(poi_sys.get_forage_success_chance(Vector2i.ZERO), 0.0), "고갈된 타일의 채집 확률은 0.0이어야 함")

    var ap_before_depleted: int = gs.current_ap
    var second_poi_forage: Dictionary = poi_sys.forage_at(Vector2i.ZERO, true, true, gs)
    assert(not bool(second_poi_forage.get("ok", true)) and second_poi_forage.get("reason", &"") == &"tile_depleted", "고갈된 POI 재채집은 tile_depleted로 차단되어야 함")
    assert(gs.current_ap == ap_before_depleted, "고갈 차단 시 AP가 소모되면 안 됨")
    print("[PASS] 11. 재방문 확률 감소 및 1회성 POI 고갈 차단 확인")

    # 12) 확정 조합/분해 미리보기(RNG 배제) 및 인덱스 지정 분해 내구도 상속 회귀 확인
    gs.reset_state(false)
    var miss_preview: Dictionary = sys.preview_craft_deterministic(&"spear", gs)
    assert(bool(miss_preview.get("deterministic", false)) and not bool(miss_preview.get("can_craft", true)) and miss_preview.get("reason", &"") == &"missing_ingredients", "재료 부족 시 확정 조합 미리보기는 missing_ingredients여야 함")

    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    gs.add_card({"id": "knife", "tags": ["무기"], "durability": 6}, true)
    gs.add_card({"id": "rope", "tags": ["재료"]}, true)
    var ok_preview: Dictionary = sys.preview_craft_deterministic(&"spear", gs)
    assert(
        bool(ok_preview.get("can_craft", false))
        and bool(ok_preview.get("deterministic", false))
        and int(ok_preview.get("ap_cost", 0)) == 1
        and bool(ok_preview.get("inherits_durability", false))
        and int(ok_preview.get("inherited_durability", -1)) == 6,
        "창 확정 조합 미리보기(AP 1, 내구도 6 상속) 불일치"
    )
    assert(bool(sys.craft_deterministic(&"spear", gs).get("ok", false)), "창 확정 조합 실행 실패")

    var dis_preview: Dictionary = sys.preview_dismantle_deterministic(0, gs)
    assert(
        bool(dis_preview.get("can_dismantle", false))
        and bool(dis_preview.get("deterministic", false))
        and bool(dis_preview.get("inherits_durability", false))
        and int(dis_preview.get("inherited_durability", -1)) == 6,
        "창 확정 분해 미리보기(내구도 6 상속) 불일치"
    )
    var dis_exec: Dictionary = sys.dismantle_deterministic_at(0, gs)
    assert(bool(dis_exec.get("ok", false)) and int(dis_exec.get("inherited_durability", -1)) == 6, "인덱스 지정 확정 분해 실행 실패")
    var restored_knife_dur: int = -1
    for card: Dictionary in gs.get_cards():
        if str(card.get("id", "")) == "knife":
            restored_knife_dur = int(card.get("durability", -1))
    assert(restored_knife_dur == 6, "인덱스 지정 분해 후 knife 내구도(6)가 상속되어야 함")
    print("[PASS] 12. 확정 조합/분해 미리보기·인덱스 분해 내구도 상속 확인")

    # 13) 일차별 난이도 스케일링(소음·도주 감쇠·이벤트 확률/상한 클램프·함정 가중치) 및 기존 규칙 비회귀 확인
    gs.reset_state(false)
    var s1: Dictionary = sys.get_current_day_scaling(gs)
    assert(s1.get("tier", &"") == forage_script.SCALING_TIER_CALM, "Day 1 스케일링은 calm이어야 함")
    assert(["plain", "farmland", "forest", "hill", "marsh"].all(func(id: String) -> bool: return sys.get_forage_noise(StringName(id)) == 0) and sys.get_forage_noise(&"ruins") == 1 and sys.get_forage_noise(&"city") == 2, "야외 채집은 조용하고 폐허 1, 도시 2여야 함")

    var ch1: float = sys.get_effective_map_event_chance(0.25, 1, gs)
    var ch2: float = sys.get_effective_map_event_chance(0.25, 2, gs)
    var ch4: float = sys.get_effective_map_event_chance(0.25, 4, gs)
    var ch_clamp: float = sys.get_effective_map_event_chance(0.95, 4, gs)
    var ch_zero: float = sys.get_effective_map_event_chance(0.0, 4, gs)
    assert(is_equal_approx(ch1, 0.25) and is_equal_approx(ch2, 0.35) and is_equal_approx(ch4, 0.45), "일차별 이벤트 확률(0.25/0.35/0.45) 불일치")
    assert(is_equal_approx(ch_clamp, 1.0) and is_equal_approx(ch_zero, 0.0), "이벤트 확률 상한 클램프(1.0) 및 0.0 비활성 보존 불일치")

    var w1: Dictionary = forage_script.get_event_weights_for_day(1)
    var w4: Dictionary = forage_script.get_event_weights_for_day(4)
    assert(int(w4.get(&"noise_trap", 0)) > int(w1.get(&"noise_trap", 0)), "Day 4 소음 함정 가중치는 Day 1보다 높아야 함")

    # Day 4 진행 시 get_current_day_scaling 및 도주 감쇠(일차 페널티 + 민첩 보정 공존) 확인
    gs.advance_day() # Day 2
    assert(sys.get_current_day_scaling(gs).get("tier", &"") == forage_script.SCALING_TIER_ALERT, "Day 2는 alert 티어여야 함")
    gs.advance_day() # Day 3
    gs.advance_day() # Day 4
    var s4: Dictionary = sys.get_current_day_scaling(gs)
    assert(s4.get("tier", &"") == forage_script.SCALING_TIER_CRISIS, "Day 4는 crisis여야 함")

    sys.set_noise_encounter_threshold(6)
    sys.reset_noise()
    sys.add_noise(6, Vector2i.ZERO)
    var rem_day4_base: int = sys.resolve_noise_after_combat(&"fled", gs, 4) # base 3 + agi 0 - penalty 1 = 2 감쇠 -> 4
    assert(rem_day4_base == 4, "Day 4 기본 민첩 도주 감쇠 후 잔여 소음은 4여야 함")

    gs.apply_stat_modifier("agility", 2)
    sys.reset_noise()
    sys.add_noise(6, Vector2i.ZERO)
    var rem_day4_agi: int = sys.resolve_noise_after_combat(&"fled", gs, 4) # base 3 + agi 2 - penalty 1 = 4 감쇠 -> 2
    assert(rem_day4_agi == 2 and rem_day4_agi < rem_day4_base, "Day 4에서도 민첩 버프가 도주 감쇠에 추가 반영되어야 함")
    print("[PASS] 13. 일차별 난이도 스케일링(소음·이벤트 확률 클램프·함정 가중치·도주 감쇠) 확인")

    # 14) 외부 아이템 데이터 테이블(res://data/items.json) 로딩·카테고리 5종·폴백 방어 확인
    var items_table: Dictionary = forage_script.load_items_table(forage_script.ITEMS_DATA_PATH, true)
    assert(forage_script.is_items_table_loaded_from_file() and not items_table.is_empty(), "res://data/items.json 외부 테이블 로딩 실패")
    assert(forage_script.get_item_category("branch") == forage_script.ITEM_CATEGORY_GENERAL, "branch 카테고리는 general이어야 함")
    assert(forage_script.get_item_category("canned_food") == forage_script.ITEM_CATEGORY_FOOD, "canned_food 카테고리는 food여야 함")
    assert(forage_script.get_item_category("bandage") == forage_script.ITEM_CATEGORY_MEDICINE, "bandage 카테고리는 medicine이어야 함")
    assert(forage_script.get_item_category("campfire") == forage_script.ITEM_CATEGORY_TOOL, "campfire 카테고리는 tool이어야 함")
    assert(forage_script.get_item_category("spear") == forage_script.ITEM_CATEGORY_EQUIPMENT, "spear 카테고리는 equipment여야 함")
    var wb_eff: Dictionary = forage_script.get_item_effect_by_id("water_bottle")
    assert(int((wb_eff.get("delta", {}) as Dictionary).get("thirst", 0)) == 30, "외부 테이블 생수병 갈증 회복 수치(30) 불일치")
    var canned_icon: String = forage_script.get_item_icon_path("canned_food", true)
    var canned_card: String = forage_script.get_item_card_path("canned_food", true)
    assert(canned_icon == "res://art/items/card_canned_food.png" or canned_icon == "res://art/items/item_canned_food.png", "존재하는 아이템 icon_path 조회 불일치: " + canned_icon)
    assert(canned_card == canned_icon, "존재하는 아이템 card_path/icon_path 조회 계약 불일치")
    var empty_bottle_card: String = forage_script.get_item_card_path("empty_bottle", true)
    assert(empty_bottle_card == "res://art/items/card_empty_bottle.png" or empty_bottle_card == "res://art/items/item_empty_bottle.png", "빈 물병 card_path 조회 불일치: " + empty_bottle_card)
    assert(forage_script.get_item_icon_path("unknown_missing_item_xyz", true) == "", "없는 아이템 icon_path는 빈 문자열 폴백이어야 함")

    # 존재하지 않는 경로 지정 시 안전한 기본 폴백 동작 확인 후 기본 경로 복원
    var fb_table: Dictionary = forage_script.load_items_table("res://data/nonexistent_items_fallback_test.json", true)
    assert(not forage_script.is_items_table_loaded_from_file() and fb_table.has("canned_food") and fb_table.has("bandage"), "외부 테이블 누락 시 안전 폴백이 동작해야 함")
    forage_script.load_items_table(forage_script.ITEMS_DATA_PATH, true)
    assert(forage_script.is_items_table_loaded_from_file(), "기본 items.json 경로 재로딩 실패")
    print("[PASS] 14. 외부 아이템 데이터 테이블(items.json) 로딩·5종 카테고리·폴백 방어 확인")

    # 15) v0.3.3: 현실적 드롭 분리(자연 vs POI), 생수병 다회 사용(3/3→2/3→빈 물통)·비우기, 강물 채수, 확정 정화(알약/모닥불 유지), 한글명 확인
    var plain_table: Array = sys.get_drop_table(&"plain")
    var forest_table: Array = sys.get_drop_table(&"forest")
    var house_table: Array = sys.get_poi_drop_table(grid_script.POI_HOUSE)
    var plain_ids: Array[String] = []
    for e: Dictionary in plain_table:
        plain_ids.append(str(e.get("id", "")))
    assert(not plain_ids.has("canned_food") and not plain_ids.has("bandage"), "자연 평지 드롭 테이블에서 통조림·붕대는 제외되어야 함")
    var forest_branch_w: int = 0
    for e_f: Dictionary in forest_table:
        if str(e_f.get("id", "")) == "branch":
            forest_branch_w = int(e_f.get("weight", 0))
    assert(forest_branch_w >= 50, "숲 지형은 나뭇가지(branch) 드롭 가중치가 상향되어야 함")
    var house_ids: Array[String] = []
    for e_h: Dictionary in house_table:
        house_ids.append(str(e_h.get("id", "")))
    assert(house_ids.has("canned_food") and house_ids.has("bandage") and house_ids.has("water_bottle"), "폐가(POI_HOUSE) 드롭 테이블에는 도시 보급품(통조림/붕대/생수병)이 포함되어야 함")

    # 한글명 헬퍼 검증
    assert(forage_script.get_item_label("branch", false) == "나뭇가지", "branch 한글명 불일치")
    assert(forage_script.get_item_label({"id": "water_bottle", "charges": 3, "max_charges": 3}, true) == "생수병 (3/3)", "생수병 잔량 포함 한글명 불일치")

    # 생수병 3/3 다회 사용 -> 2/3 -> 1/3 -> 빈 물통 전환
    gs.reset_state(false)
    gs.set_thirst(10)
    gs.add_card({"id": "water_bottle", "charges": 3, "max_charges": 3}, true)
    var u1: Dictionary = sys.use_card_at(0, gs)
    assert(bool(u1.get("ok", false)) and int(u1.get("remaining_charges", -1)) == 2 and not bool(u1.get("became_empty", true)), "생수병 1회 사용 후 2/3 유지되어야 함")
    assert(gs.get_card_count() == 1 and int((gs.get_cards()[0] as Dictionary).get("charges", 0)) == 2, "인벤토리 생수병 잔량이 2여야 함")
    var u2: Dictionary = sys.use_card_at(0, gs)
    assert(bool(u2.get("ok", false)) and int(u2.get("remaining_charges", -1)) == 1, "생수병 2회 사용 후 1/3이어야 함")
    var u3: Dictionary = sys.use_card_at(0, gs)
    assert(bool(u3.get("ok", false)) and bool(u3.get("became_empty", false)) and str((gs.get_cards()[0] as Dictionary).get("id", "")) == "empty_bottle", "생수병 마지막 사용 시 빈 물통(empty_bottle)으로 전환되어야 함")

    # 용기 비우기(empty_container_at)
    gs.clear_cards()
    gs.add_card({"id": "water_bottle", "charges": 2, "max_charges": 3}, true)
    assert(forage_script.can_empty_container(gs.get_cards()[0]), "생수병은 비우기 가능해야 함")
    var emp_res: Dictionary = sys.empty_container_at(0, gs)
    assert(bool(emp_res.get("ok", false)) and str((gs.get_cards()[0] as Dictionary).get("id", "")) == "empty_bottle", "비우기 후 empty_bottle로 전환되어야 함")

    # 강물 인접 채수(AP 1): 빈 물통에 오염된 물 채우기 + 강물 비인접 차단
    var water_grid = grid_script.new(gs)
    water_grid.set_tile(Vector2i(0, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    water_grid.set_tile(Vector2i(1, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    water_grid.set_tile(Vector2i(2, 0), &"river", grid_script.VisibilityState.VISIBLE)
    var water_sys = forage_script.new(water_grid, gs, 909)
    var far_collect: Dictionary = water_sys.collect_polluted_water(Vector2i(0, 0), gs, 1)
    assert(not bool(far_collect.get("ok", true)) and far_collect.get("reason", &"") == &"not_near_water", "강물 비인접 타일에서는 채수가 차단되어야 함")
    var near_collect: Dictionary = water_sys.collect_polluted_water(Vector2i(1, 0), gs, 1)
    assert(bool(near_collect.get("ok", false)) and bool(near_collect.get("used_empty_bottle", false)) and gs.get_card_count() == 1 and str((gs.get_cards()[0] as Dictionary).get("id", "")) == "polluted_water", "강물 인접 채수 시 빈 물통이 polluted_water로 채워져야 함")

    # 우물: 이벤트를 끝낸 뒤에도 그 칸에서 물을 길을 수 있다
    water_grid.set_tile_event(Vector2i(0, 0), &"well_spring", &"", true)
    assert(water_sys.can_collect_water_at(Vector2i(0, 0), gs, 0, false) and water_sys.get_collect_water_block_reason(Vector2i(0, 0), gs, 0) == &"missing_empty_bottle", "우물 칸에서는 빈 물병만 있으면 채수할 수 있어야 함")

    # 확정 물 정화 1: 정수 알약 (polluted_water + purification_tablet -> water_bottle 3/3)
    gs.add_card({"id": "purification_tablet"}, true)
    var tab_craft: Dictionary = water_sys.craft_deterministic(&"purify_water_tablet", gs)
    assert(bool(tab_craft.get("ok", false)) and gs.get_card_count() == 1 and str((gs.get_cards()[0] as Dictionary).get("id", "")) == "water_bottle" and int((gs.get_cards()[0] as Dictionary).get("charges", 0)) == 3, "정수 알약 정화 시 water_bottle(3/3) 1장이 생성되어야 함")

    # 확정 물 정화 2: 모닥불 끓이기 (polluted_water + campfire -> water_bottle 3/3, campfire 유지!)
    gs.clear_cards()
    gs.refill_ap(false)
    gs.add_card({"id": "polluted_water", "charges": 1, "max_charges": 1}, true)
    gs.add_card({"id": "campfire", "durability": 3}, true)
    var boil_prev: Dictionary = water_sys.preview_craft_deterministic(&"boil_water_campfire", gs)
    assert(bool(boil_prev.get("can_craft", false)) and int(boil_prev.get("net_card_delta", -99)) == 0, "모닥불 끓이기 미리보기에서 모닥불 유지로 순 카드 변화는 0이어야 함")
    var boil_res: Dictionary = water_sys.craft_deterministic(&"boil_water_campfire", gs)
    assert(bool(boil_res.get("ok", false)) and gs.get_card_count() == 2, "모닥불 끓이기 후 모닥불 유지 + 생수병 생성으로 2장이어야 함")
    var has_campfire_left: bool = false
    var has_purified_water: bool = false
    for c_boil: Dictionary in gs.get_cards():
        if str(c_boil.get("id", "")) == "campfire":
            has_campfire_left = true
        if str(c_boil.get("id", "")) == "water_bottle" and int(c_boil.get("charges", 0)) == 3:
            has_purified_water = true
    assert(has_campfire_left and has_purified_water, "모닥불 끓이기 후 campfire 유지 및 water_bottle(3/3) 생성 확인")
    print("[PASS] 15. v0.3.3 현실적 드롭 분리·생수병 3/3 다회 사용/비우기·강물 채수·정화 조합(알약/모닥불 유지)·한글명 확인")

    # 16) v0.3.5: 확률적 큰 소음 이벤트 트리거(행동·지형·일차·민첩 보정), 비활성화 방어, 반응 대상 메타, 상태 요약·직렬화 복원 확인
    gs.reset_state(false)
    sys.reset_noise()
    sys.set_noise_encounter_threshold(forage_script.NOISE_ENCOUNTER_THRESHOLD)
    sys.set_loud_noise_events_enabled(true)

    var ch_move_plain_d1: float = sys.get_loud_noise_chance(&"move", &"plain", 1, gs)
    var ch_forage_plain_d1: float = sys.get_loud_noise_chance(&"forage", &"plain", 1, gs)
    var ch_forage_hill_d1: float = sys.get_loud_noise_chance(&"forage", &"hill", 1, gs)
    var ch_forage_hill_d4: float = sys.get_loud_noise_chance(&"forage", &"hill", 4, gs)
    assert(ch_move_plain_d1 > 0.0 and ch_forage_plain_d1 > ch_move_plain_d1, "채집 큰 소음 확률은 이동보다 높아야 함")
    assert(ch_forage_hill_d1 > ch_forage_plain_d1 and ch_forage_hill_d4 > ch_forage_hill_d1, "지형(hill) 및 일차(Day 4)에 따라 큰 소음 확률이 증가해야 함")

    gs.apply_stat_modifier("agility", 2)
    var ch_forage_agi_buff: float = sys.get_loud_noise_chance(&"forage", &"hill", 4, gs)
    assert(ch_forage_agi_buff < ch_forage_hill_d4, "민첩 보정이 높을수록 큰 소음 발생 확률이 낮아져야 함")
    gs.clear_stat_modifiers()

    # 비활성화 방어 (임계치 0 또는 loud_noise_events_enabled=false 시 확률 0.0 및 미발동)
    sys.set_noise_encounter_threshold(0)
    assert(is_equal_approx(sys.get_loud_noise_chance(&"forage", &"forest", 4, gs), 0.0), "임계치 0에서는 큰 소음 확률이 0.0이어야 함")
    var disabled_roll: Dictionary = sys.roll_loud_noise_event(forage_coord, &"forage", &"forest", gs, 1.0, 0.0, true)
    assert(not bool(disabled_roll.get("triggered", true)) and bool(disabled_roll.get("disabled", false)), "임계치 0에서는 큰 소음 이벤트가 비활성 차단되어야 함")

    sys.set_noise_encounter_threshold(forage_script.NOISE_ENCOUNTER_THRESHOLD)
    sys.set_loud_noise_events_enabled(false)
    assert(is_equal_approx(sys.get_loud_noise_chance(&"forage", &"forest", 4, gs), 0.0), "loud_noise_events_enabled=false에서는 확률이 0.0이어야 함")
    sys.set_loud_noise_events_enabled(true)

    # 확률 미발동(forced_roll=1.0) vs 발동(forced_roll=0.0, 전용 시그널·반응 대상·상태 요약 확인)
    var loud_signals: Array[Dictionary] = []
    sys.loud_noise_triggered.connect(func(ev: Dictionary): loud_signals.append(ev))
    var quiet_sum: Dictionary = sys.get_noise_status_summary()
    assert(quiet_sum.get("level", &"") == forage_script.NOISE_STATE_QUIET and str(quiet_sum.get("short_label", "")) == "소음: 조용함", "초기 소음 상태는 '소음: 조용함'이어야 함")

    var miss_noise: Dictionary = sys.roll_loud_noise_event(forage_coord, &"forage", &"forest", gs, 0.25, 0.99, false)
    assert(not bool(miss_noise.get("triggered", true)) and loud_signals.is_empty(), "확률 미충족 시 큰 소음 이벤트가 발동되면 안 됨")

    var hit_noise: Dictionary = sys.roll_loud_noise_event(forage_coord, &"chop", &"forest", gs, 0.35, 0.0, false, &"zombie_and_survivor")
    assert(bool(hit_noise.get("triggered", false)) and loud_signals.size() == 1, "확률 충족 시 큰 소음 이벤트 및 loud_noise_triggered 시그널이 발행되어야 함")
    assert(str(hit_noise.get("listener_label", "")) == "좀비·주변 생존자" and str(hit_noise.get("message", "")).contains("큰 소음 발생!"), "큰 소음 이벤트에 반응 대상과 알림 문구가 포함되어야 함")
    var loud_sum: Dictionary = sys.get_noise_status_summary()
    assert(loud_sum.get("level", &"") == forage_script.NOISE_STATE_LOUD and str(loud_sum.get("short_label", "")).contains("좀비·주변 생존자"), "큰 소음 발생 후 상태 요약에 반응 대상 알림이 반영되어야 함")

    # 직렬화/복원(신규 스키마 + 구버전 accumulated_noise 폴백) 및 전투 후 소음 진정 확인
    var exported_ns: Dictionary = sys.export_noise_state()
    sys.reset_noise()
    assert(sys.get_noise_status_summary().get("level", &"") == forage_script.NOISE_STATE_QUIET, "reset_noise() 시 큰 소음 이벤트 상태도 quiet으로 초기화되어야 함")
    sys.import_noise_state(exported_ns)
    assert(sys.get_noise_status_summary().get("level", &"") == forage_script.NOISE_STATE_LOUD and str(sys.get_noise_status_summary().get("listener_label", "")) == "좀비·주변 생존자", "noise_state 직렬화·복원이 일치해야 함")

    sys.resolve_noise_after_combat(&"victory", gs)
    assert(sys.get_noise_status_summary().get("level", &"") == forage_script.NOISE_STATE_QUIET, "전투 승리 후 소음 상태가 조용함으로 복귀해야 함")

    sys.import_noise_state({"accumulated_noise": 2, "noise_encounter_threshold": 6})
    assert(sys.accumulated_noise == 2 and sys.get_noise_status_summary().get("level", &"") == forage_script.NOISE_STATE_CAUTION, "구버전 accumulated_noise 전용 세이브 로드 시 caution 상태로 안전 폴백해야 함")
    print("[PASS] 16. v0.3.5 확률적 큰 소음 이벤트·비활성화 방어·반응 대상 메타·상태 요약/직렬화 복원 확인")

    # 17) 감염 상승 -> 씻기, 거점 진입/이탈/설치, 채집 행운·야간 경계·유물 획득 경로
    gs.reset_state(false)
    var camp_grid = grid_script.new(gs)
    camp_grid.dynamic_expansion_enabled = false
    for cx: int in range(3):
        camp_grid.set_tile(Vector2i(cx, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    camp_grid.set_tile(Vector2i(0, 1), &"river", grid_script.VisibilityState.VISIBLE)
    camp_grid.set_tile_poi(Vector2i(1, 0), &"house", 5)
    camp_grid.set_player_coord(Vector2i.ZERO, true)
    var camp_sys = forage_script.new(camp_grid, gs, 17)
    camp_sys.set_noise_encounter_threshold(0)
    assert(camp_grid.try_move_to(Vector2i(1, 0), gs) and gs.has_active_shelter(), "폐가 진입 시 거점이 확보되어야 함")
    assert(bool(camp_sys.forage_current_tile(true, gs).get("ok", false)) and gs.infection == 4, "폐가 수색 시 감염이 4 올라야 함")
    camp_sys.resolve_map_event(&"supply_cache", &"risky", Vector2i(1, 0), &"move", gs)
    assert(gs.infection == 7, "보급 캐시 위험 분기에서 감염이 3 올라야 함")
    assert(int(camp_sys.wash_near_water(Vector2i(0, 0), gs, 0).get("infection_reduced", 0)) == 7, "씻기로 실제 감염이 줄어야 함")
    assert(camp_grid.try_move_to(Vector2i(2, 0), gs) and not gs.has_active_shelter(), "폐가 이탈 시 거점이 해제되어야 함")
    gs.clear_cards()
    for mat_id: String in ["branch", "branch", "cloth", "cloth", "rope"]:
        gs.add_card({"id": mat_id}, true)
    gs.refill_ap()
    assert(int(camp_sys.preview_craft_deterministic(&"tent", gs).get("net_card_delta", 0)) == -5, "텐트 설치는 카드 5장을 소모해야 함")
    assert(bool(camp_sys.craft_deterministic(&"tent", gs).get("installed", false)) and gs.has_active_shelter() and gs.get_card_count() == 0, "텐트 설치 시 거점이 확보되어야 함")
    assert(camp_sys.preview_craft_deterministic(&"tent", gs).get("can_craft", true) == false, "재료·빈 타일 없이는 재설치할 수 없어야 함")

    gs.set_stress(40) # 정신력 보정이 없는 단계
    assert(is_equal_approx(camp_sys._apply_luck_to_success_chance(0.5, 15), 0.65) and camp_sys._get_scavenge_luck_pct(gs) == 0, "채집 행운 기본값/확률 반영 불일치")
    gs.add_active_effect("scavengers_luck", "탐색의 행운", &"buff", 2)
    assert(camp_sys._get_scavenge_luck_pct(gs) == 15, "탐색의 행운은 채집 행운 +15%여야 함")
    gs.add_active_effect("alert_watch", "야간 경계", &"passive", -1)
    assert(gs.get_night_ambush_avoid_pct() == 20, "야간 경계는 기습 회피 20%여야 함")
    camp_grid.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비")
    var guarded: Dictionary = camp_grid.advance_enemies_turn(-1, 1.0)
    assert((guarded["encounters"] as Array).is_empty() and (guarded["avoided"] as Array).size() == 1, "기습 회피 성공 시 조우가 없어야 함")
    assert((camp_grid.advance_enemies_turn()["encounters"] as Array).size() == 1, "경계가 없으면 인접 적이 기습해야 함")

    # V2-10: 도로 위 채집도 조용하고, 0AP 연속 도로 이동에만 노출 소음 +1
    var road_noise: Array[int] = []
    for with_road: bool in [false, true]:
        gs.reset_state(false)
        var rn_grid = HexGrid.new(gs)
        for q_n: int in range(0, 3):
            rn_grid.set_tile(Vector2i(q_n, 0), &"plain", HexGrid.VisibilityState.VISIBLE)
            rn_grid.set_tile_road(Vector2i(q_n, 0), with_road)
        var rn_sys = forage_script.new(rn_grid, gs, 7)
        rn_sys.set_noise_encounter_threshold(0)
        rn_sys.forage_at(Vector2i.ZERO, true, true, gs)
        road_noise.append(rn_sys.accumulated_noise)
        rn_sys.reset_noise()
        assert(rn_grid.try_move_to(Vector2i(1, 0), gs) and rn_sys.apply_road_move_noise() == 0, "첫 칸 이동은 추가 소음이 없어야 함")
        assert(rn_grid.try_move_to(Vector2i(2, 0), gs) and rn_sys.apply_road_move_noise() == (1 if with_road else 0), "0AP 도로 이동만 소음이 늘어야 함")
    assert(road_noise == [0, 0], "평지 채집은 도로 위에서도 조용해야 함")

    var relic_rng: RandomNumberGenerator = RandomNumberGenerator.new()
    relic_rng.seed = 17
    for _ri: int in range(gs_script.RELIC_POOL.size() - gs.get_relics().size()):
        assert(not gs.try_grant_random_relic(1.0, relic_rng).is_empty(), "미보유 유물이 있으면 획득되어야 함")
    assert(gs.try_grant_random_relic(1.0, relic_rng).is_empty() and gs.get_relics().size() == gs_script.RELIC_POOL.size(), "유물은 중복 획득되면 안 됨")
    # 18) V2-14: 인카운터 10종이 모두 2지선다·개별 효과 요약을 갖고, 결과 적용 시 해당 타일 마커만 소진됨
    var new_ids: Array[StringName] = [&"abandoned_car", &"checkpoint", &"hunting_trail", &"shrine_camp", &"well_spring", &"signal_flare", &"quarantine_crate"]
    assert(forage_script.get_map_event_ids().size() == 10, "맵 이벤트는 10종이어야 함")
    var ev_coord: Vector2i = Vector2i(1, 0)
    for ev_id: StringName in forage_script.get_map_event_ids():
        for ch: StringName in [&"safe", &"risky"]:
            gs.reset_state(false)
            camp_sys.reset_noise()
            assert(camp_grid.set_tile_event(ev_coord, ev_id), "%s 마커 배정 실패" % ev_id)
            var ev_offer: Dictionary = camp_sys.get_tile_event_offer(ev_coord)
            assert(ev_offer.get("event_id", &"") == ev_id and not str(ev_offer["choices"][ch].get("hint", "")).is_empty(), "%s 오퍼/효과 요약 누락" % ev_id)
            var ev_done: Dictionary = camp_sys.resolve_map_event(ev_id, ch, ev_coord, &"move", gs)
            assert(bool(ev_done.get("ok", false)) and not camp_grid.has_event_hint(ev_coord), "%s 해결 후 마커가 소진되어야 함" % ev_id)
            assert(camp_sys.get_tile_event_offer(ev_coord).get("reason", &"") == &"no_tile_event", "소진된 타일은 이벤트가 다시 발생하면 안 됨")
            if new_ids.has(ev_id):
                var out: Dictionary = ev_offer["choices"][ch]["outcome"]
                for dk: String in ["hp", "stress", "hunger", "thirst", "infection"]:
                    assert(int(ev_done["vital_deltas"][dk]) == int(out.get(dk, 0)), "%s/%s %s 결과가 표시와 다름" % [ev_id, ch, dk])
                assert((ev_done["added_cards"] as Array).size() == (out.get("cards", []) as Array).size() + (1 if out.has("pool") else 0), "%s/%s 보상 장수가 표시와 다름" % [ev_id, ch])
                for card_v: Variant in ev_done["added_cards"]:
                    assert(not forage_script.get_item_definition(str(card_v["id"])).is_empty(), "%s 보상 아이템 미정의" % card_v["id"])
    assert(StringName(camp_sys.roll_map_event_offer(ev_coord, &"move", &"checkpoint").get("fail_enemy_preset", &"")) == &"raider", "검문소 판정 실패 적은 약탈자여야 함")
    print("[PASS] 17. 감염 상승·씻기, 거점 진입/설치, 채집 행운·야간 경계, 유물 획득 경로 확인")
    print("[PASS] 18. 인카운터 10종 2지선다·효과 요약 일치·타일 마커 소진 확인")

    # 19) 특수 타일: 조용히 훑기, 심층 수색 1회 제한, 소음과 적 출현, 탄약 상자 재장전
    for deep_type: StringName in [&"junkyard", &"hospital", &"military_base", &"raider_village"]:
        for deep_die: int in [1, 6]:
            gs.reset_state(false)
            gs.clear_cards()
            var dg = grid_script.new(gs)
            for dq: int in range(-4, 5):
                for dr: int in range(-4, 5):
                    dg.set_tile(Vector2i(dq, dr), &"plain", grid_script.VisibilityState.VISIBLE)
            dg.set_tile_poi(Vector2i.ZERO, deep_type)
            var ds = forage_script.new(dg, gs, 11)
            ds.set_noise_encounter_threshold(0)
            if deep_die == 1:
                gs.base_stats["finesse"] = 1
                gs.base_stats["investigation"] = 1
            else:
                gs.add_card({"id": "crowbar"})
            var kit_count: int = gs.get_card_count()
            var deep: Dictionary = ds.deep_search_tile(Vector2i.ZERO, gs, deep_die)
            assert(deep["ok"] and gs.current_ap == gs.max_ap - 2 and deep["success"] == (deep_die == 6), "%s 심층 수색 판정이 어긋남" % deep_type)
            var got: int = gs.get_card_count() - kit_count
            assert(got >= 4 and got <= 6 if deep_die == 6 else got == 1, "성공은 4~6장, 실패는 1장이어야 함")
            var is_guarded: bool = deep_type != &"junkyard"
            assert(ds.accumulated_noise == (6 if is_guarded else 3) and (deep["spawned"] as Array).is_empty() != is_guarded, "%s 소음과 적 출현이 어긋남" % deep_type)
            for enemy_coord: Vector2i in deep["spawned"]:
                assert(grid_script.hex_distance(Vector2i.ZERO, enemy_coord) in [2, 3] and not dg.get_tile_entity(enemy_coord).is_empty(), "적은 2~3칸 밖에 나와야 함")
            gs.refill_ap()
            assert(ds.deep_search_tile(Vector2i.ZERO, gs)["reason"] == &"deep_searched" and gs.current_ap == gs.max_ap, "심층 수색은 타일마다 한 번이어야 함")
            ds.reset_noise()
            var quiet: Dictionary = ds.forage_at(Vector2i.ZERO, true, true, gs)
            assert(quiet["ok"] and int(quiet["ap_cost"]) == 1 and ds.accumulated_noise == 1, "조용히 훑기는 AP 1, 소음 1이어야 함")
    # 폭포에서는 빈 물병을 모두 깨끗한 물로 채운다
    gs.reset_state(false)
    gs.clear_cards()
    var fall_grid = grid_script.new(gs)
    fall_grid.set_tile(Vector2i.ZERO, &"forest", grid_script.VisibilityState.VISIBLE)
    fall_grid.set_tile_poi(Vector2i.ZERO, &"pure_waterfall")
    for _bi: int in range(3):
        gs.add_card({"id": "empty_bottle"})
    var fall_sys = forage_script.new(fall_grid, gs, 3)
    assert(fall_sys.collect_polluted_water(Vector2i.ZERO, gs, 1)["ok"] and gs.count_cards_by_id("water_bottle") == 3 and gs.infection == 0, "폭포에서는 빈 물병 3개가 모두 생수가 되어야 함")
    # 재장전: 상자 1개로 가득. 수리로는 채울 수 없다
    gs.clear_cards()
    gs.add_card({"id": "shotgun", "durability": 0})
    gs.add_card({"id": "ammo_box"})
    gs.add_card({"id": "ammo_box"})
    gs.refill_ap()
    assert(gs.get_repair_target().is_empty(), "총은 수리 대상이 아니어야 함")
    var reload: Dictionary = fall_sys.craft_deterministic(&"reload", gs)
    assert(reload["ok"] and int(reload["output_card"]["durability"]) == 3 and gs.count_cards_by_id("ammo_box") == 1 and gs.get_card_count() == 2, "재장전은 탄약 상자 1개로 가득 채워야 함")
    assert(fall_sys.craft_deterministic(&"reload", gs)["reason"] == &"nothing_to_reload" and gs.count_cards_by_id("ammo_box") == 1, "가득 찬 총에는 상자를 쓰지 않아야 함")
    print("[PASS] 19. 조용히 훑기·심층 수색 1회·소음과 적 출현·폭포·탄약 상자 재장전 확인")

    gs.free()
    quit(0)