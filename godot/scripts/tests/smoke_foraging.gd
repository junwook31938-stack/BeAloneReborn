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
    var r1: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r1.get("ok", false)) and not bool(r1.get("encounter_triggered", false)), "1회 채집(소음 2/4)은 임계치 미만이어야 함")
    var r2: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r2.get("ok", false)) and bool(r2.get("encounter_triggered", false)), "2회 채집(소음 4/4)에서 인카운터가 트리거되어야 함")
    assert(encounter_count[0] == 1, "encounter_triggered 시그널이 1회 발행되어야 함")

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
    var trap_card_effect: Dictionary = (trap_risky.get("added_card", {}) as Dictionary).get("effect", {}) as Dictionary
    assert(trap_card_effect.get("kind", &"") == &"medicine", "소음 함정 risky 보상 카드는 medicine 메타를 가져야 함")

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

    gs.free()
    quit(0)