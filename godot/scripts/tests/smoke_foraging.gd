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

    # 3) 20장 초과 적재 후 이동 제한 연동 확인
    gs.reset_state(false)
    for i in range(20):
        gs.add_card({"id": "scrap_%d" % i}, true)
    assert(gs.can_move_with_inventory(), "20장에서는 이동 가능해야 함")
    var _overflow_res = sys.forage_at(forage_coord, false, true)
    if gs.get_card_count() > 20:
        assert(not gs.can_move_with_inventory(), "20장 초과 시 can_move_with_inventory()는 false여야 함")
    print("[PASS] 3. 20장 제한 연동: cards=", gs.get_card_count(), " can_move=", gs.can_move_with_inventory())

    # 4) 이동 불가 지형 차단 (AP 불변)
    gs.reset_state(false)
    ap_before = gs.current_ap
    var res_blocked = sys.forage_at(blocked_coord, true, true)
    assert(not bool(res_blocked.get("ok", false)), "water 채집은 차단되어야 함: " + str(res_blocked))
    assert(gs.current_ap == ap_before, "차단 시 AP가 변하면 안 됨")
    print("[PASS] 4. 불가 지형 차단")

    # 5) 흔적 한도 도달/0 이하 비활성화 방어 + 전투 종료 후 감쇠/리셋 회귀 확인
    gs.reset_state(false)
    sys.reset_traces()
    sys.set_traces_limit(0)
    sys.add_traces(10, forage_coord)
    assert(not sys.is_traces_limit_reached(), "임계치 0 이하(비활성화)에서는 도달 판정이 false여야 함")

    sys.reset_traces()
    sys.set_traces_limit(forage_script.TRACES_LIMIT)
    var encounter_count := [0]
    sys.traces_limit_reached.connect(func(_c, _n, _t): encounter_count[0] += 1)
    var forage_terrain: StringName = sys.get_hex_grid().get_terrain(forage_coord)
    sys.set_traces_limit(forage_script.FORAGE_TABLE[&"city"]["traces"] * 2)
    sys.get_hex_grid().set_tile(forage_coord, &"city", 2)
    var r1: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r1.get("ok", false)) and not bool(r1.get("traces_limit_reached", false)), "1회 채집(흔적 2/4)은 한도 미만이어야 함")
    var r2: Dictionary = sys.forage_at(forage_coord, true, true)
    assert(bool(r2.get("ok", false)) and bool(r2.get("traces_limit_reached", false)), "2회 채집(흔적 4/4)에서 한도에 닿아야 함")
    assert(encounter_count[0] == 1, "traces_limit_reached 시그널이 1회 발행되어야 함")
    sys.get_hex_grid().set_tile(forage_coord, forage_terrain, 2)
    var quiet_before: int = sys.traces
    assert(sys.forage_at(forage_coord, true, true)["ok"] and sys.traces == quiet_before, "야외 채집은 흔적을 남기지 않아야 함")

    var traces_after_flee: int = sys.resolve_traces_after_combat(&"fled")
    assert(traces_after_flee > 0 and traces_after_flee < forage_script.TRACES_LIMIT, "도주 후 흔적이 옅어져야 함")
    var traces_after_win: int = sys.resolve_traces_after_combat(&"victory")
    assert(traces_after_win == 0 and not sys.is_traces_limit_reached(), "승리 후 흔적이 0으로 리셋되어야 함")
    print("[PASS] 5. 흔적 한도/비활성화 방어 및 전투 후 감쇠·리셋 확인")

    # 6) 카드 효과 사용 + 최소 맵 이벤트 3종(보급품 캐시, 소음 함정, 무전 단서) 회귀 확인
    gs.reset_state(false)
    sys.reset_traces()
    gs.set_hp(50)
    gs.set_hunger(40)
    gs.add_card({"id": "bandage", "tags": ["의약품", "일회용"]}, true)
    var use_res: Dictionary = sys.use_first_usable_card(gs)
    assert(bool(use_res.get("ok", false)), "붕대 카드 사용은 성공해야 함")
    assert(gs.hp > 50 and gs.get_card_count() == 0, "붕대 사용 시 HP 회복 및 카드 소모되어야 함")

    var ev_cache: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs)
    assert(bool(ev_cache.get("triggered", false)) and gs.get_card_count() == 3, "보급품 캐시 이벤트는 보급 카드를 추가해야 함")

    var stress_before_trap: int = gs.stress
    var ev_trap: Dictionary = sys.resolve_map_event(&"noise_trap", &"risky", forage_coord, &"forage", gs, true, false)
    assert(bool(ev_trap.get("triggered", false)) and int(ev_trap["noise"]["level"]) == 2 and sys.traces == 0 and gs.stress > stress_before_trap, "소음 함정 이벤트는 소리를 한 번 내고 스트레스를 증가시켜야 함")

    var stress_before_clue: int = gs.stress
    var ev_clue: Dictionary = sys.resolve_map_event(&"radio_clue", &"safe", forage_coord, &"move", gs)
    assert(bool(ev_clue.get("triggered", false)) and gs.stress == stress_before_clue and gs.get_card_count() == 4, "무전 단서 이벤트는 정신력은 그대로 두고 단서 카드를 추가해야 함")

    # 비사용 재료 카드는 not_usable 거절(카드·바이탈 불변), 메타 보유 단서 카드는 사용 가능 확인
    gs.reset_state(false)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    var unusable_res: Dictionary = sys.use_card_at(0, gs)
    assert(not bool(unusable_res.get("ok", false)) and unusable_res.get("reason", &"") == &"not_usable" and gs.get_card_count() == 1, "재료 카드는 사용 거절되고 소모되지 않아야 함")
    print("[PASS] 6. 카드 효과 사용 및 맵 이벤트 3종 확인")

    # 7) 맵 이벤트 선택지별 결과: 열지 않으면 비용이 없고, 열면 비용과 보상이 있고, 함정이면 비용과 피해만 남는다
    gs.reset_state(false)
    sys.reset_traces()
    var offer: Dictionary = sys.roll_map_event_offer(forage_coord, &"move", &"supply_cache", 1.0)
    assert(bool(offer.get("triggered", false)) and (offer["choices"] as Dictionary).size() == 2, "상자는 여는 것과 열지 않는 것 중에 골라야 함")
    assert(gs.get_card_count() == 0 and sys.traces == 0, "오퍼 추첨만으로는 GameState/흔적이 변하면 안 됨")
    var full: Array = [gs.hp, gs.stress, gs.hunger, gs.thirst]
    var sc_safe: Dictionary = sys.resolve_map_event(&"supply_cache", &"safe", forage_coord, &"move", gs)
    assert(bool(sc_safe["ok"]) and gs.get_card_count() == 0 and (sc_safe["noise"] as Dictionary).is_empty() and [gs.hp, gs.stress, gs.hunger, gs.thirst] == full, "열어보지 않으면 비용도 보상도 없어야 함")
    var sc_risky: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs)
    assert(bool(sc_risky["ok"]) and gs.get_card_count() == 3 and [gs.hp, gs.stress, gs.hunger] == [full[0] - 5, full[1], full[2]], "상자를 열면 적힌 비용만 들고 카드 3장을 얻어야 함")
    gs.reset_state(false)
    # 대성공: 물건 하나 더, 유물 확률 두 배. 성공이 아니거나 6이 아니면 대성공이 아니다
    var great_meta: Dictionary = {"check": true, "reward": {"cards": ["cloth"], "pool": ["knife", "rope"]}, "relic": 0.1}
    assert(EventChoices.is_great(great_meta, {"success": true, "die": 6}) and not EventChoices.is_great(great_meta, {"success": true, "die": 5}) and not EventChoices.is_great(great_meta, {"success": false, "die": 6}), "대성공 조건 불일치")
    assert(not EventChoices.has_great({"check": true}) and not EventChoices.has_great({"reward": {"cards": ["cloth"]}}), "더 얻을 것이 없거나 판정이 없으면 대성공도 없어야 함")
    assert(EventChoices.pick_great_item(great_meta, 0.0) == "knife" and EventChoices.pick_great_item(great_meta, 1.0) == "rope" and EventChoices.pick_great_item({"reward": {"cards": ["cloth"]}}, 0.5) == "cloth", "대성공으로 더 얻는 물건 불일치")
    var relic_hits: Array[int] = [0, 0]
    var great_gs: Node = load("res://scripts/core/game_state.gd").new()
    for i: int in range(1200):
        great_gs.reset_state(false)
        var great_res: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", great_gs, true, true, false, i % 2 == 1)
        assert((great_res["added_cards"] as Array).size() == (sc_risky["added_cards"] as Array).size() + i % 2, "대성공은 물건을 하나 더 줘야 함")
        relic_hits[i % 2] += 0 if (great_res["added_relic"] as Dictionary).is_empty() else 1
    great_gs.free()
    print("대성공 유물 횟수 (보통/대성공, 600번씩): %s" % [relic_hits])
    assert(relic_hits[1] > relic_hits[0] * 1.4, "대성공이면 유물 확률이 두 배여야 함: %s" % [relic_hits])
    var sc_trap: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs, true, true, true)
    assert(gs.get_card_count() == 0 and gs.hp == full[0] - 21 and int(sc_trap["noise"]["level"]) == 1 and not str(sc_trap["trap_text"]).is_empty() and (sc_trap["added_relic"] as Dictionary).is_empty(), "함정이면 비용에 피해가 더해지고 얻는 것이 없어야 함")

    # 소음 함정은 피할 수 없어 선택지가 하나다. 없는 이름을 넘겨도 그 하나로 처리한다
    gs.reset_state(false)
    sys.reset_traces()
    var trap_res: Dictionary = sys.resolve_map_event(&"noise_trap", &"safe", forage_coord, &"move", gs)
    assert(trap_res["choice"] == &"risky" and (trap_res["noise"] as Dictionary).is_empty() and gs.get_card_count() == 1, "철사를 조용히 풀면 소리 없이 덫을 얻어야 함")
    var trap_card: Dictionary = trap_res.get("added_card", {}) as Dictionary
    assert(str(trap_card.get("id", "")) == "snare" and int(trap_card.get("durability", 0)) == 1, "소음 함정을 걷으면 다시 설치할 수 있는 덫을 얻어야 함")

    gs.reset_state(false)
    gs.set_stress(30)
    var clue_b: Dictionary = sys.resolve_map_event(&"radio_clue", &"choice_b", forage_coord, &"forage", gs)
    assert(bool(clue_b.get("ok", false)) and gs.stress == 30 and gs.get_card_count() == 3 and sys.traces == 0 and int(clue_b["noise"]["level"]) == 2, "예전 이름 choice_b는 risky로 처리해야 함")
    assert(sys.resolve_map_event(&"radio_clue", &"repair", forage_coord, &"move", gs)["reason"] == &"missing_materials" and gs.get_card_count() == 3, "물건이 없으면 그 선택지는 막혀야 함")
    gs.add_card({"id": "duct_tape"}, true)
    var fixed: Dictionary = sys.resolve_map_event(&"radio_clue", &"repair", forage_coord, &"move", gs)
    assert(fixed["used_items"] == (["duct_tape"] as Array[String]) and gs.count_cards_by_id("duct_tape") == 0 and int(fixed["noise"]["level"]) == 1, "드는 물건은 실제로 줄어야 함")

    # 20장 상한(allow_overflow = false) 시 맵 이벤트 3장 보상 안전 처리(1장 추가 + 2장 skipped_cards)
    gs.reset_state(false)
    sys.reset_traces()
    for fill_idx: int in range(19):
        gs.add_card({"id": "fill_%d" % fill_idx, "tags": ["재료"]}, false)
    var cap_ev: Dictionary = sys.resolve_map_event(&"supply_cache", &"risky", forage_coord, &"move", gs, false)
    assert(bool(cap_ev.get("ok", false)) and gs.get_card_count() == 20 and gs.can_move_with_inventory(), "엄격 20장 상한에서는 20장을 넘지 않아야 함")
    assert((cap_ev.get("added_cards", []) as Array).size() == 1 and (cap_ev.get("skipped_cards", []) as Array).size() == 2, "상한 초과 보상 2장은 skipped_cards로 안전 보류되어야 함")
    print("[PASS] 7. 맵 이벤트 선택지(비용·함정·물건·40장 상한) 확인")

    # 8) GDD [STAT-01]~[STAT-03]: 민첩 흔적 감쇠 보정 및 독립 판정(roll_check) 구성 요소 분해 확인
    gs.reset_state(false)
    sys.reset_traces()
    sys.set_traces_limit(6)
    sys.traces = 6
    var decay_base: int = sys.resolve_traces_after_combat(&"fled", gs) # 기본 민첩 2 (offset 0) -> 감쇠 3 -> 잔여 3

    gs.apply_stat_modifier("agility", 2) # 민첩 4 (offset +2) -> 추가 감쇠 +2 -> 감쇠 5 -> 잔여 1
    sys.traces = 6
    var decay_buff: int = sys.resolve_traces_after_combat(&"fled", gs)
    assert(decay_buff < decay_base, "민첩 버프 시 도주 후 흔적이 더 많이 줄어 남은 흔적이 줄어야 함")

    gs.clear_stat_modifiers()
    gs.apply_stat_modifier("agility", -1) # 민첩 1 (offset -1) -> 감쇠 2 -> 잔여 4
    sys.traces = 6
    var decay_debuff: int = sys.resolve_traces_after_combat(&"fled", gs)
    assert(decay_debuff > decay_base, "민첩 디버프 시 도주 후 흔적이 덜 줄어 남은 흔적이 더 커야 함")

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
    print("[PASS] 8. 민첩 흔적 감쇠 보정 및 독립 판정(문 강제 개방·장치 해제) 분해 확인")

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
    assert(gs.current_ap == 4 and int((craft_res.get("output_card", {}) as Dictionary).get("durability", -1)) == 7, "확정 조합은 AP가 들지 않고 칼 내구도(7)를 상속해야 함")
    var dismantle_res: Dictionary = sys.dismantle_deterministic("spear", gs)
    assert(bool(dismantle_res.get("ok", false)) and bool(dismantle_res.get("deterministic", false)), "창 확정 분해는 항상 성공해야 함")
    var found_knife_dur: int = -1
    for card: Dictionary in gs.get_cards():
        if str(card.get("id", "")) == "knife":
            found_knife_dur = int(card.get("durability", -1))
    assert(found_knife_dur == 7, "창 확정 분해 시 칼 내구도(7)가 그대로 유지되어야 함")
    print("[PASS] 9. 강물 씻기(감염 30 미만 -10)·감염 보정·확정 조합/분해 확인")

    # 10) 강물(river) 인접 씻기 + 나뭇가지 확정 조합 모닥불 설치(AP 1)와 몸 데우기, 밤이 지나 꺼지는 것 확인
    gs.reset_state(false)
    var river_grid = grid_script.new(gs)
    river_grid.set_tile(Vector2i(0, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    river_grid.set_tile(Vector2i(1, 0), &"river", grid_script.VisibilityState.VISIBLE)
    var river_sys = forage_script.new(river_grid, gs, 99)
    assert(river_sys.is_near_river(Vector2i(0, 0)), "river 인접 타일은 is_near_river가 true여야 함")
    gs.set_infection(29)
    var river_wash: Dictionary = river_sys.wash_near_water(Vector2i(0, 0), gs, 1)
    assert(bool(river_wash.get("ok", false)) and gs.infection == 19, "river 인접 씻기는 감염을 10 낮춰야 함(29->19)")

    # 나뭇가지 2개로 모닥불 확정 조합 (RNG 배제) -> 지금 칸에 설치하며 바로 몸을 데운다
    gs.reset_state(false)
    gs.set_body_temp(34.5)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    gs.add_card({"id": "branch", "tags": ["재료"]}, true)
    var camp_craft: Dictionary = river_sys.craft_deterministic(&"campfire", gs)
    assert(bool(camp_craft.get("ok", false)) and bool(camp_craft.get("deterministic", false)), "나뭇가지 모닥불 조합은 확정 성공해야 함")
    assert(gs.current_ap == 3 and gs.get_card_count() == 0 and is_equal_approx(gs.body_temp, 35.5), "나뭇가지 2개와 AP 1로 바로 불을 피우고 체온을 1℃ 올려야 함(34.5->35.5)")
    assert(river_grid.has_tile_campfire(Vector2i.ZERO) and river_sys.preview_craft_deterministic(&"campfire", gs)["reason"] != &"", "칸에 불이 남아야 함")
    # 성냥이 있으면 나뭇가지 1개와 함께 AP 없이 피운다. AP가 0이어도 된다
    river_grid.set_tile_campfire(Vector2i.ZERO, false)
    for id: String in ["branch", "branch", "matches", "campfire"]:
        gs.add_card({"id": id}, true)
    gs.current_ap = 0
    gs.set_body_temp(34.5)
    var camp_use: Dictionary = river_sys.use_campfire(gs)
    assert(bool(camp_use["placed"]) and camp_use["source"] == "matches" and gs.current_ap == 0 and is_equal_approx(gs.body_temp, 35.5), "성냥은 AP 없이 불을 피우고 체온을 1℃ 올려야 함")
    assert(gs.count_cards_by_id("branch") == 1 and gs.count_cards_by_id("matches") == 0 and gs.count_cards_by_id("campfire") == 1, "성냥 1개와 나뭇가지 1개만 써야 함")
    # 예전 저장에 남은 모닥불 카드도 쓸 수 있고, AP가 없으면 막힌다
    river_grid.set_tile_campfire(Vector2i.ZERO, false)
    assert(river_sys.get_campfire_block_reason(gs) == &"insufficient_ap", "성냥이 없으면 AP가 필요함")
    gs.current_ap = 4
    assert(river_sys.use_campfire(gs)["source"] == "card" and gs.current_ap == 3 and gs.count_cards_by_id("campfire") == 0 and river_grid.has_tile_campfire(Vector2i.ZERO), "모닥불 카드는 AP 1로 설치해야 함")
    gs.set_body_temp(36.0)

    # 카드가 없어도 불이 있는 칸이면 불멍으로 정신력을 회복한다. 정신력이 가득하면 막는다
    gs.set_has_shelter(true)
    gs.apply_vital_deltas(0, 30, 0, 0) # 정신력 70으로 낮춤
    var sanity_before_fire: int = gs.get_sanity()
    var warm_res: Dictionary = river_sys.use_campfire(gs, 1, 1.5)
    assert(bool(warm_res["ok"]) and not bool(warm_res["placed"]) and gs.current_ap == 2 and gs.get_sanity() == sanity_before_fire + forage_script.CAMPFIRE_MIND_REST_SANITY, "불이 있는 칸에서는 불멍으로 정신력이 회복돼야 함")
    assert(is_equal_approx(gs.body_temp, 36.5), "불멍은 체온을 올리되 정상 체온을 넘지 않아야 함: %f" % gs.body_temp)
    assert(river_sys.use_campfire(gs, 1, 1.5)["reason"] == &"fire_rested" and gs.current_ap == 2, "불멍은 하루 한 번이어야 함")
    gs.fire_rest_day = 0
    gs.apply_vital_deltas(0, -100, 0, 0) # 정신력 100
    assert(river_sys.use_campfire(gs, 1, 1.5)["reason"] == &"sanity_full" and gs.current_ap == 2, "정신력이 가득하면 AP를 쓰지 않아야 함")

    # 불은 머무는 동안 계속 타고, 저장해도 이어지고, 떠나면 꺼진다. 예전 세이브의 떠난 칸 불도 꺼진다
    river_grid.set_tile(Vector2i(-1, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    river_grid.set_tile_campfire(Vector2i(-1, 0), true)
    var fire_save: Dictionary = JSON.parse_string(JSON.stringify(river_grid.export_tile_progress()))
    for key: String in fire_save["tiles"]:
        fire_save["tiles"][key]["campfire_nights"] = 2
    var fire_grid = grid_script.new(gs)
    assert(fire_grid.import_tile_progress(fire_save) and fire_grid.has_tile_campfire(Vector2i.ZERO) and not fire_grid.has_tile_campfire(Vector2i(-1, 0)), "불러오면 지금 칸의 불만 남아야 함")
    river_grid.set_tile_campfire(Vector2i(-1, 0), false)
    gs.current_ap = 4
    assert(river_grid.try_move_to(Vector2i(-1, 0), gs) and river_grid.last_move_left_fire and not river_grid.has_tile_campfire(Vector2i.ZERO), "칸을 떠나면 불이 꺼져야 함")
    assert(river_grid.try_move_to(Vector2i.ZERO, gs) and not river_grid.last_move_left_fire and not river_grid.has_tile_campfire(Vector2i.ZERO), "돌아와도 불은 없어야 함")
    print("[PASS] 10. river 씻기(잠복 감염 -10)·모닥불 조합과 설치·몸 데우기·떠나면 꺼지기·저장 확인")

    # 11) 재방문 채집 확률 감소 및 1회성 POI 고갈 차단 회귀 확인
    gs.reset_state(false)
    var poi_grid = grid_script.new(gs)
    poi_grid.set_tile(Vector2i.ZERO, &"plain", grid_script.VisibilityState.VISIBLE)
    poi_grid.set_visit_count(Vector2i.ZERO, 1)
    poi_grid.set_tile_poi(Vector2i.ZERO, grid_script.POI_HOUSE, 1)
    var poi_sys = forage_script.new(poi_grid, gs, 77)
    poi_sys.set_traces_limit(0)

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
        and int(ok_preview.get("ap_cost", 0)) == 0
        and bool(ok_preview.get("inherits_durability", false))
        and int(ok_preview.get("inherited_durability", -1)) == 6,
        "창 확정 조합 미리보기(AP 0, 내구도 6 상속) 불일치"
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
    assert(["plain", "farmland", "forest", "hill", "marsh"].all(func(id: String) -> bool: return sys.get_forage_traces(StringName(id)) == 0) and sys.get_forage_traces(&"ruins") == 1 and sys.get_forage_traces(&"city") == 2, "야외 채집은 조용하고 폐허 1, 도시 2여야 함")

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
    gs.advance_day() # Day 3
    assert(sys.get_current_day_scaling(gs).get("tier", &"") == forage_script.SCALING_TIER_CALM, "Day 3까지는 calm이어야 함")
    gs.advance_day() # Day 4
    var s4: Dictionary = sys.get_current_day_scaling(gs)
    assert(s4.get("tier", &"") == forage_script.SCALING_TIER_ALERT, "Day 4는 alert여야 함")
    assert(forage_script.get_day_scaling(13)["tier"] == forage_script.SCALING_TIER_ALERT and forage_script.get_day_scaling(14)["tier"] == forage_script.SCALING_TIER_CRISIS, "crisis는 14일차부터여야 함")

    sys.set_traces_limit(6)
    sys.reset_traces()
    sys.add_traces(6, Vector2i.ZERO)
    var rem_day4_base: int = sys.resolve_traces_after_combat(&"fled", gs, 4) # base 3 + agi 0 - penalty 1 = 2 감쇠 -> 4
    assert(rem_day4_base == 4, "Day 4 기본 민첩 도주 감쇠 후 잔여 소음은 4여야 함")

    gs.apply_stat_modifier("agility", 2)
    sys.reset_traces()
    sys.add_traces(6, Vector2i.ZERO)
    var rem_day4_agi: int = sys.resolve_traces_after_combat(&"fled", gs, 4) # base 3 + agi 2 - penalty 1 = 4 감쇠 -> 2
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
    # 색 힌트: 가리키는 물건이 더 잘 나오되, 모든 집을 합치면 힌트가 없을 때와 비율이 같아야 함
    var hint_mix: Dictionary = {}
    var base_mix: Dictionary = {}
    var hint_counts: Dictionary = {}
    var hint_parts: Dictionary = {}
    for hint_q: int in range(4000):
        var hint_name: StringName = LootHint.get_hint(&"house", 11, Vector2i(hint_q, 3))
        hint_counts[hint_name] = int(hint_counts.get(hint_name, 0)) + 1
    for hint_name: StringName in hint_counts:
        var hint_table: Array[Dictionary] = LootHint.apply(sys.get_poi_drop_table(&"house"), hint_name)
        var hint_total: float = 0.0
        for hint_entry: Dictionary in hint_table:
            hint_total += int(hint_entry["weight"])
        for hint_entry: Dictionary in hint_table:
            var hint_kind: StringName = LootHint.get_kind(hint_entry)
            var hint_part: float = int(hint_entry["weight"]) / hint_total
            hint_mix[hint_kind] = float(hint_mix.get(hint_kind, 0.0)) + hint_part * int(hint_counts[hint_name]) / 4000.0
            if hint_name == LootHint.NONE:
                base_mix[hint_kind] = float(base_mix.get(hint_kind, 0.0)) + hint_part
            elif hint_kind == hint_name:
                hint_parts[hint_name] = float(hint_parts.get(hint_name, 0.0)) + hint_part
    assert(LootHint.get_hint(&"tent", 11, Vector2i.ZERO) == LootHint.NONE and hint_counts.has(LootHint.NONE), "힌트는 폐가에만 있고, 힌트 없는 집도 있어야 함")
    for hint_kind: StringName in LootHint.NOTES:
        assert(hint_parts[hint_kind] > 0.6 and absf(hint_mix[hint_kind] - base_mix[hint_kind]) < 0.03, "색 힌트의 비율이 어긋남: %s %s %s" % [hint_kind, hint_mix, base_mix])
    # 행운은 힌트로 올린 가중치가 아니라 원래 가중치로 희귀한지 본다
    for hint_entry: Dictionary in LootHint.apply(sys.get_poi_drop_table(&"house"), LootHint.MEDICINE):
        var plain_entry: Dictionary = house_table.filter(func(entry: Dictionary) -> bool: return entry["id"] == hint_entry["id"])[0]
        assert(int(hint_entry.get("base_weight", hint_entry["weight"])) == int(plain_entry["weight"]), "행운 판정의 가중치가 원래 표와 다름: %s" % hint_entry["id"])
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

    # 확정 물 정화 2: 불이 타는 칸에서 끓이기 (polluted_water -> water_bottle 3/3)
    gs.clear_cards()
    gs.refill_ap(false)
    gs.add_card({"id": "polluted_water", "charges": 1, "max_charges": 1}, true)
    assert(water_sys.preview_craft_deterministic(&"boil_water_campfire", gs)["reason"] == &"needs_campfire", "불이 없는 칸에서는 끓일 수 없어야 함")
    water_sys._hex_grid.set_tile_campfire(water_sys._hex_grid.player_coord)
    var boil_prev: Dictionary = water_sys.preview_craft_deterministic(&"boil_water_campfire", gs)
    assert(bool(boil_prev.get("can_craft", false)) and int(boil_prev.get("net_card_delta", -99)) == 0, "모닥불 끓이기의 순 카드 변화는 0이어야 함")
    var boil_res: Dictionary = water_sys.craft_deterministic(&"boil_water_campfire", gs)
    assert(bool(boil_res.get("ok", false)) and gs.get_card_count() == 1 and gs.get_card_at(0)["id"] == "water_bottle" and int(gs.get_card_at(0)["charges"]) == 3, "끓이면 생수병(3/3) 1장이 되어야 함")

    # 생수는 어디서 얻어도 한 종류다: 횟수가 없던 약탈꾼의 생수와 옛 세이브의 생수도 3번 마신다
    gs.clear_cards()
    gs.add_card({"id": "water_bottle", "effect": {"kind": &"consumable", "delta": {"thirst": 25}}}, true)
    var old_save: Dictionary = JSON.parse_string(JSON.stringify(gs.to_save_dict()))
    old_save["cards"] = [{"id": "water_bottle", "effect": {"delta": {"thirst": 25}}}, {"id": "water_bottle", "charges": 2, "max_charges": 3}]
    assert(int(gs.get_card_at(0)["charges"]) == 3 and not gs.get_card_at(0).has("effect"), "횟수 없는 생수도 3번짜리가 되어야 함")
    assert(gs.from_save_dict(old_save, false) and int(gs.get_card_at(0)["charges"]) == 3 and int(gs.get_card_at(1)["charges"]) == 2 and not gs.get_card_at(0).has("effect"), "옛 세이브의 생수도 같은 종류로 맞춰야 함")
    print("[PASS] 15. v0.3.3 현실적 드롭 분리·생수병 3/3 다회 사용/비우기·강물 채수·정화 조합(알약/모닥불 유지)·한글명 확인")

    # 16) 실수로 내는 소리(행동·지형·일차·민첩 보정), 끄기, 흔적 단계, 저장과 예전 소음 값 이어받기
    gs.reset_state(false)
    sys.reset_traces()
    sys.set_traces_limit(forage_script.TRACES_LIMIT)
    var ch_move: float = sys.get_accident_chance(&"move", &"plain", 1, gs)
    var ch_ruins: float = sys.get_accident_chance(&"forage", &"ruins", 1, gs)
    var ch_ruins_d4: float = sys.get_accident_chance(&"forage", &"ruins", 4, gs)
    assert(is_equal_approx(ch_move, 0.02) and is_equal_approx(ch_ruins, 0.04) and ch_ruins_d4 > ch_ruins, "실수로 소리를 낼 확률은 행동·지형·일차에 따라 올라야 함")
    gs.apply_stat_modifier("agility", 2)
    assert(sys.get_accident_chance(&"forage", &"ruins", 4, gs) < ch_ruins_d4, "민첩이 높으면 실수가 줄어야 함")
    gs.clear_stat_modifiers()

    var noises: Array[Dictionary] = []
    sys.noise_made.connect(func(report: Dictionary): noises.append(report))
    assert(sys.roll_accident(forage_coord, &"forage", gs, 0.99).is_empty() and noises.is_empty(), "확률에 들지 않으면 소리가 나면 안 됨")
    var slip: Dictionary = sys.roll_accident(forage_coord, &"forage", gs, 0.0)
    assert(int(slip["level"]) in [1, 2, 3] and slip["coord"] == forage_coord and noises.size() == 1 and sys.traces == 0, "실수로 난 소리는 그 칸에서 한 번 나고 흔적에 더해지지 않아야 함")
    sys.set_traces_limit(0)
    assert(is_equal_approx(sys.get_accident_chance(&"forage", &"ruins", 4, gs), 0.0) and (sys.make_noise(3, forage_coord, &"event", true, gs, 0.0)["enemy"] as Dictionary).is_empty(), "한도 0이면 소리가 적을 부르지 않아야 함")

    sys.set_traces_limit(forage_script.TRACES_LIMIT)
    for row: Array in [[0, &"low"], [1, &"caution"], [5, &"caution"], [6, &"high"]]:
        sys.traces = row[0]
        assert(sys.get_traces_level() == row[1], "흔적 %d의 단계 불일치" % row[0])
    var exported: Dictionary = sys.export_traces_state()
    sys.reset_traces()
    sys.import_traces_state(exported)
    assert(sys.traces == 6 and sys.traces_limit == forage_script.TRACES_LIMIT, "흔적 저장·복원이 일치해야 함")
    sys.import_traces_state({"accumulated_noise": 2, "noise_encounter_threshold": 5, "loud_noise_events_enabled": true, "noise_status_level": "loud", "last_loud_noise_event": {}})
    assert(sys.traces == 2 and sys.traces_limit == 5 and sys.get_traces_level() == &"caution", "예전 저장의 소음 값은 흔적으로 읽어야 함")
    sys.set_traces_limit(forage_script.TRACES_LIMIT)
    sys.reset_traces()
    print("[PASS] 16. 실수로 내는 소리·끄기·흔적 단계·저장과 예전 소음 값 이어받기 확인")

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
    camp_sys.set_traces_limit(0)
    assert(camp_grid.try_move_to(Vector2i(1, 0), gs) and gs.has_active_shelter(), "폐가 진입 시 거점이 확보되어야 함")
    assert(bool(camp_sys.forage_current_tile(true, gs).get("ok", false)) and gs.infection == 4, "폐가 수색 시 감염이 4 올라야 함")
    camp_sys.resolve_map_event(&"well_spring", &"risky", Vector2i(1, 0), &"move", gs)
    assert(gs.infection == 8, "우물에 내려가면 감염이 4 올라야 함")
    assert(int(camp_sys.wash_near_water(Vector2i(0, 0), gs, 0).get("infection_reduced", 0)) == 8, "씻기로 실제 감염이 줄어야 함")
    assert(camp_grid.try_move_to(Vector2i(2, 0), gs) and not gs.has_active_shelter(), "폐가 이탈 시 거점이 해제되어야 함")
    gs.clear_cards()
    for mat_id: String in ["branch", "branch", "cloth", "cloth", "rope"]:
        gs.add_card({"id": mat_id}, true)
    gs.refill_ap()
    assert(bool(camp_sys.craft_deterministic(&"tent", gs)["ok"]) and gs.get_card_count() == 1 and int(gs.get_card_at(0)["durability"]) == 5 and not gs.has_active_shelter(), "텐트는 5번 쓰는 물건으로 만들어져야 함")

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
        rn_sys.set_traces_limit(0)
        rn_sys.forage_at(Vector2i.ZERO, true, true, gs)
        road_noise.append(rn_sys.traces)
        rn_sys.reset_traces()
        assert(rn_grid.try_move_to(Vector2i(1, 0), gs) and rn_sys.apply_road_move_traces() == 0, "첫 칸 이동은 추가 소음이 없어야 함")
        assert(rn_grid.try_move_to(Vector2i(2, 0), gs) and rn_sys.apply_road_move_traces() == (1 if with_road else 0), "0AP 도로 이동만 소음이 늘어야 함")
    assert(road_noise == [0, 0], "평지 채집은 도로 위에서도 조용해야 함")

    var relic_rng: RandomNumberGenerator = RandomNumberGenerator.new()
    relic_rng.seed = 17
    for _ri: int in range(gs_script.RELIC_POOL.size() - gs.get_relics().size()):
        assert(not gs.try_grant_random_relic(1.0, relic_rng).is_empty(), "미보유 유물이 있으면 획득되어야 함")
    assert(gs.try_grant_random_relic(1.0, relic_rng).is_empty() and gs.get_relics().size() == gs_script.RELIC_POOL.size(), "유물은 중복 획득되면 안 됨")
    # 18) V2-14: 인카운터의 모든 선택지가 표시한 비용 그대로 적용되고, 결과 적용 시 해당 타일 마커만 소진됨
    assert(forage_script.get_map_event_ids().size() == 46, "맵 이벤트는 46종이어야 함")
    var ev_coord: Vector2i = Vector2i(1, 0)
    for ev_id: StringName in forage_script.get_map_event_ids():
        for ch: StringName in forage_script.MAP_EVENTS[ev_id]["choices"]:
            gs.reset_state(false)
            for tool_id: String in ["duct_tape", "crowbar", "canned_food", "snare", "branch", "rope", "disinfectant", "dried_meat", "bandage", "painkiller", "scrap_metal", "grappling_hook", "axe", "stone", "torch", "smoke_bomb", "cloth", "knife", "matches", "ammo_box"]:
                gs.add_card({"id": tool_id}, true)
            camp_sys.reset_traces()
            assert(camp_grid.set_tile_event(ev_coord, ev_id), "%s 마커 배정 실패" % ev_id)
            var ev_offer: Dictionary = camp_sys.get_tile_event_offer(ev_coord)
            assert(ev_offer.get("event_id", &"") == ev_id and not bool(ev_offer["choices"][ch]["disabled"]), "%s 오퍼 누락" % ev_id)
            var ev_done: Dictionary = camp_sys.resolve_map_event(ev_id, ch, ev_coord, &"move", gs)
            assert(bool(ev_done.get("ok", false)) and not camp_grid.has_event_hint(ev_coord), "%s 해결 후 마커가 소진되어야 함" % ev_id)
            assert(camp_sys.get_tile_event_offer(ev_coord).get("reason", &"") == &"no_tile_event", "소진된 타일은 이벤트가 다시 발생하면 안 됨")
            var meta: Dictionary = ev_offer["choices"][ch]
            for dk: String in ["hp", "stress", "hunger", "thirst", "infection"]:
                assert(int(ev_done["vital_deltas"][dk]) == int((meta.get("effect", {}) as Dictionary).get(dk, 0)), "%s/%s %s 결과가 표시와 다름" % [ev_id, ch, dk])
            var reward: Dictionary = meta.get("reward", {}) as Dictionary
            assert((ev_done["added_cards"] as Array).size() == (reward.get("cards", []) as Array).size() + (1 if reward.has("pool") else 0) + (reward.get("bonus", []) as Array).size(), "%s/%s 보상 장수가 다름" % [ev_id, ch])
            for card_v: Variant in ev_done["added_cards"]:
                assert(not forage_script.get_item_definition(str(card_v["id"])).is_empty(), "%s 보상 아이템 미정의" % card_v["id"])
    assert(StringName(camp_sys.roll_map_event_offer(ev_coord, &"move", &"checkpoint").get("fail_enemy_preset", &"")) == &"raider", "검문소 판정 실패 적은 약탈자여야 함")
    print("[PASS] 17. 감염 상승·씻기, 거점 진입/설치, 채집 행운·야간 경계, 유물 획득 경로 확인")
    print("[PASS] 18. 인카운터 선택지·비용 일치·타일 마커 소진 확인")

    # 18-2) 같은 이벤트도 칸마다 다르고, 같은 칸에서는 늘 같다. 어떤 칸이든 값이 정해진 범위를 지키고, 보상 이름과 번역 빠짐이 없다
    var phrases: Dictionary = load("res://scripts/core/event_phrases.gd").PHRASES.merged(load("res://scripts/core/phrase_table.gd").PHRASES)
    for ev_id: StringName in forage_script.get_map_event_ids():
        var base_def: Dictionary = forage_script.get_map_events()[ev_id]
        if bool(base_def.get("fixed", false)):
            camp_grid.set_tile(Vector2i(0, 40), &"plain", HexGrid.VisibilityState.VISIBLE)
            camp_grid.set_tile_event(Vector2i(0, 40), ev_id)
            assert(camp_sys.get_event_at(ev_id, Vector2i(0, 40)) == base_def, "%s 내용은 바뀌면 안 됨" % ev_id)
            continue
        assert((base_def["choices"] as Dictionary).has(&"risky") and forage_script.get_event_checks().has(ev_id), "%s 판정 선택지 누락" % ev_id)
        for terrain: StringName in forage_script.EVENT_TERRAINS.get(ev_id, []):
            assert(terrain in [&"plain", &"farmland", &"forest", &"hill", &"marsh", &"ruins", &"city", &"wasteland"], "%s 지형 이름 오류: %s" % [ev_id, terrain])
        var kinds: Dictionary = {}
        for i: int in range(150):
            var spot: Vector2i = Vector2i(i, 40)
            camp_grid.set_tile(spot, &"plain", HexGrid.VisibilityState.VISIBLE)
            camp_grid.set_tile_event(spot, ev_id)
            var varied: Dictionary = camp_sys.get_event_at(ev_id, spot)
            assert(varied == camp_sys.get_event_at(ev_id, spot), "같은 칸의 이벤트가 바뀌면 안 됨")
            kinds[hash(varied["choices"])] = true
            for line: String in [str(varied["title"])] + Array(str(varied["description"]).split("\n")):
                assert(phrases.has(line), "번역 없는 문장: %s" % line)
            for ch: StringName in varied["choices"]:
                var vm: Dictionary = varied["choices"][ch]
                assert(phrases.has(vm["label"]) and (not vm.has("trap") or phrases.has(vm["trap"]["text"])), "번역 없는 선택지: %s" % vm["label"])
                assert(int(vm.get("dc", 6)) >= 4 and int(vm.get("dc", 6)) <= 12 and float(vm.get("approach", 0.0)) <= 0.8 and float((vm.get("trap", {}) as Dictionary).get("chance", 0.0)) <= 0.12, "%s 범위 초과" % ev_id)
                var worst: int = int((vm.get("effect", {}) as Dictionary).get("hp", 0)) + mini(int((vm.get("fail", {}) as Dictionary).get("hp", 0)), int((vm.get("trap", {}) as Dictionary).get("hp", 0)))
                assert(worst > -45, "%s/%s 피해가 너무 큼: %d" % [ev_id, ch, worst])
                var vr: Dictionary = vm.get("reward", {})
                for item_id: String in (vr.get("cards", []) as Array) + (vr.get("pool", []) as Array) + (vr.get("bonus", []) as Array):
                    assert(not forage_script.get_item_definition(item_id).is_empty(), "%s 없는 물건: %s" % [ev_id, item_id])
                    assert(not str(varied["description"]).contains(forage_script.get_item_label(item_id, false)), "%s 설명에 보상 이름이 보임: %s" % [ev_id, item_id])
        assert(kinds.size() >= 25, "%s 변화가 너무 적음: %d" % [ev_id, kinds.size()])
        assert((base_def["choices"] as Dictionary).size() == 1 or (base_def["choices"] as Dictionary).values().any(func(m: Dictionary) -> bool: return bool(m.get("forced", false)) or not m.has("items") and not m.has("needs") and not (m.get("effect", {}) as Dictionary).keys().any(func(k: String) -> bool: return k != "infection" and EventChoices.is_loss(k, int(m["effect"][k])))), "%s 비용 없는 선택지 누락" % ev_id)
    # 끝난 뒤 적이 다가오는 확률도 같은 내용을 읽고, 폭을 0으로 두면 기본 표 그대로다
    camp_grid.set_tile_event(Vector2i(0, 40), &"supply_cache", &"", true)
    assert(camp_sys.get_event_at(&"supply_cache", Vector2i(0, 40)) != forage_script.get_map_events()[&"supply_cache"], "끝난 이벤트도 칸의 내용을 써야 함")
    assert(EventVariation.vary(forage_script.get_map_events()[&"supply_cache"], {}, 1, 0) == forage_script.get_map_events()[&"supply_cache"], "폭이 0이면 변화가 없어야 함")
    print("[PASS] 18-2. 칸마다 다른 이벤트 내용·범위·번역 확인")

    # 18-3) 며칠 뒤로 이어지는 이벤트: 표에 적힌 이름이 모두 맞고, 이어지는 이벤트마다 부르는 선택이 있다
    var called: Dictionary = {}
    for from_id: StringName in EventStory.LINKS:
        for ch: StringName in EventStory.LINKS[from_id]:
            assert((forage_script.MAP_EVENTS[from_id]["choices"] as Dictionary).has(ch), "%s에 없는 선택지: %s" % [from_id, ch])
            for link: Array in (EventStory.LINKS[from_id][ch] as Dictionary).values():
                assert(EventStory.is_follow_up(link[0]) and int(link[1]) <= int(link[2]), "이어질 이벤트 오류: %s" % [link])
                called[link[0]] = true
    for next_id: StringName in EventStory.EVENTS:
        assert(called.has(next_id) and phrases.has(EventStory.get_memo(next_id)) and forage_script.MAP_EVENTS.has(EventStory.get_art_source(next_id)), "%s를 부르는 선택, 번역, 그림이 있어야 함" % next_id)
    for i: int in range(300):
        assert(not EventStory.is_follow_up(forage_script.pick_map_event_id(i / 300.0, 20)), "이어지는 이벤트는 뽑기에 나오면 안 됨")

    # 도운 사람은 며칠 뒤 걷다가 만나고, 은신처를 물으면 바로 근처 칸에 놓인다. 같은 이야기는 한 번만 이어진다
    var story_grid: HexGrid = HexGrid.new(gs)
    story_grid.map_seed = 5
    for q: int in range(-8, 9):
        for r: int in range(-8, 9):
            story_grid.set_tile(Vector2i(q, r), &"plain", HexGrid.VisibilityState.UNEXPLORED)
    var story_sys: RefCounted = forage_script.new(story_grid, gs, 1)
    var first: Vector2i = Vector2i(1, 0)
    gs.reset_state(false)
    gs.add_card({"id": "bandage"}, true)
    story_grid.set_tile_event(first, &"wounded_stranger")
    assert(story_sys.resolve_map_event(&"wounded_stranger", &"bandage", first, &"move", gs)["story_next"] == &"stranger_return", "도우면 이야기가 이어져야 함")
    var walk: Vector2i = Vector2i(2, 0)
    assert(not EventStory.meet_due(gs, story_grid, walk), "날이 되기 전에는 만나면 안 됨")
    gs.day += 5
    assert(EventStory.place_due(gs, story_grid).is_empty() and not EventStory.meet_due(gs, story_grid, first) and EventStory.meet_due(gs, story_grid, walk) and story_grid.get_active_event_id(walk) == &"stranger_return", "날이 되면 빈 칸에서 만나야 함")
    var saved_story: Dictionary = EventStory.normalize(JSON.parse_string(JSON.stringify(gs.event_story)))
    assert(saved_story == gs.event_story and (EventStory.normalize(null)["threads"] as Array).is_empty() and (EventStory.normalize({"threads": [{"next": "없는 것"}, 3], "seen": ["x"]})["seen"] as Array).is_empty(), "저장한 이야기를 그대로 읽어야 함")
    assert(story_sys.resolve_map_event(&"stranger_return", &"map", walk, &"move", gs)["story_next"] == &"stranger_hideout", "은신처로 이어져야 함")
    var placed: Array[Dictionary] = EventStory.place_due(gs, story_grid)
    assert(placed.size() == 1 and story_grid.get_active_event_id(placed[0]["coord"]) == &"stranger_hideout" and HexGrid.hex_distance(story_grid.player_coord, placed[0]["coord"]) >= 3 and story_grid.get_visibility(placed[0]["coord"]) != HexGrid.VisibilityState.UNEXPLORED and EventStory.place_due(gs, story_grid).is_empty(), "찾아갈 곳은 한 번만 놓이고 지도에 보여야 함")
    story_sys.resolve_map_event(&"stranger_hideout", &"safe", placed[0]["coord"], &"move", gs)
    assert(EventStory.get_threads(gs).is_empty(), "끝난 이야기는 목록에서 빠져야 함")
    gs.add_card({"id": "bandage"}, true)
    story_grid.set_tile_event(Vector2i(3, 0), &"wounded_stranger")
    assert(story_sys.resolve_map_event(&"wounded_stranger", &"bandage", Vector2i(3, 0), &"move", gs)["story_next"] == &"", "같은 이야기는 한 번만 이어져야 함")

    # 실패와 함정은 이야기를 잇지 않고, 무리에 소개하면 신뢰도가 오른다
    gs.reset_state(false)
    story_grid.set_tile_event(Vector2i(4, 0), &"raider_stash")
    assert(story_sys.resolve_map_event(&"raider_stash", &"risky", Vector2i(4, 0), &"move", gs, true, false)["story_next"] == &"", "실패하면 이어지면 안 됨")
    for i: int in range(20): # 실패해서 약탈자와 바로 싸우면 소리에 좀비까지 몰려오지는 않는다
        gs.reset_state(false)
        story_grid.set_tile_event(Vector2i(4, 0), &"checkpoint")
        var raid: Dictionary = story_sys.resolve_map_event(&"checkpoint", &"gamble", Vector2i(4, 0), &"move", gs, true, false)
        assert(int(raid["noise"]["level"]) > 0 and (raid["noise"]["swarm"] as Array).is_empty(), "실패로 싸우게 되면 소음이 새 적을 더 부르면 안 됨: %s" % [raid])
    gs.reset_state(false)
    story_grid.set_tile_event(Vector2i(5, 0), &"raider_stash")
    assert(story_sys.resolve_map_event(&"raider_stash", &"risky", Vector2i(5, 0), &"move", gs, true, true, true)["story_next"] == &"", "함정이면 이어지면 안 됨")
    story_sys.resolve_map_event(&"rescued_family", &"escort", Vector2i(6, 0), &"move", gs)
    assert(int(gs.ending_progress["trust"]) == 1, "무리에 데려다주면 신뢰도가 올라야 함")
    gs.reset_state(false)
    assert(EventStory.get_threads(gs).is_empty() and (gs.event_story["seen"] as Array).is_empty(), "새 게임에서는 이야기가 비어야 함")
    print("[PASS] 18-3. 며칠 뒤로 이어지는 이벤트 확인")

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
            ds.set_traces_limit(0)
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
            assert(ds.traces == 1 and int(deep["noise"]["level"]) == (3 if is_guarded else 2) and (deep["spawned"] as Array).is_empty() != is_guarded, "%s 흔적·소음과 적 출현이 어긋남" % deep_type)
            for enemy_coord: Vector2i in deep["spawned"]:
                assert(grid_script.hex_distance(Vector2i.ZERO, enemy_coord) in [2, 3] and not dg.get_tile_entity(enemy_coord).is_empty(), "적은 2~3칸 밖에 나와야 함")
            gs.refill_ap()
            assert(ds.deep_search_tile(Vector2i.ZERO, gs)["reason"] == &"deep_searched" and gs.current_ap == gs.max_ap, "심층 수색은 타일마다 한 번이어야 함")
            ds.reset_traces()
            var quiet: Dictionary = ds.forage_at(Vector2i.ZERO, true, true, gs)
            assert(quiet["ok"] and int(quiet["ap_cost"]) == 1 and ds.traces == 1, "조용히 훑기는 AP 1, 흔적 1이어야 함")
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
    # 재장전: 산탄총은 상자 1개로 2발. 수리로는 채울 수 없다
    gs.clear_cards()
    gs.add_card({"id": "shotgun", "durability": 0})
    gs.add_card({"id": "ammo_box"})
    gs.add_card({"id": "ammo_box"})
    gs.refill_ap()
    assert(gs.get_repair_target().is_empty(), "총은 수리 대상이 아니어야 함")
    var reload: Dictionary = fall_sys.craft_deterministic(&"reload", gs)
    assert(reload["ok"] and int(reload["output_card"]["durability"]) == 2 and gs.count_cards_by_id("ammo_box") == 1 and gs.get_card_count() == 2, "산탄총은 탄약 상자 1개로 2발을 채워야 함")
    assert(int(fall_sys.craft_deterministic(&"reload", gs)["output_card"]["durability"]) == 3 and gs.count_cards_by_id("ammo_box") == 0, "두 번째 상자로 최대치까지만 채워야 함")
    gs.add_card({"id": "ammo_box"})
    assert(fall_sys.craft_deterministic(&"reload", gs)["reason"] == &"nothing_to_reload" and gs.count_cards_by_id("ammo_box") == 1, "가득 찬 총에는 상자를 쓰지 않아야 함")
    print("[PASS] 19. 조용히 훑기·심층 수색 1회·소음과 적 출현·폭포·탄약 상자 재장전 확인")

    # 20. 이벤트 집중(+2): 미리보기/실제 판정 일치, 고정 확률 미적용, 대성공 원눈 6 유지, AP 검사
    gs.reset_state(false)
    gs.clear_cards()
    gs.base_stats["finesse"] = 2
    gs.current_ap = 1
    var focus_offer: Dictionary = {
        "check_type": &"event",
        "check_options": {"label": "집중 테스트", "stat": "finesse", "stat_label": "손재주", "dc": 7, "bonus_items": {}, "success_pct": -1},
        "choices": {
            &"risky": {"label": "주사위 시도", "check": true, "effect": {"ap": 0}, "reward": {"cards": ["bandage"]}},
            &"gamble": {"label": "고정 확률 시도", "check": true, "success_pct": 50, "effect": {"ap": 0}},
            &"safe": {"label": "확정 선택", "effect": {"ap": 0}},
        },
    }
    var base_opts: Dictionary = EventChoices.get_check_options(focus_offer, &"risky", 0)
    var focus_opts: Dictionary = EventChoices.get_check_options(focus_offer, &"risky", EventChoices.EVENT_FOCUS_BONUS)
    assert(EventChoices.is_dice_check(focus_offer, &"risky") and not EventChoices.is_dice_check(focus_offer, &"gamble") and not EventChoices.is_dice_check(focus_offer, &"safe"), "주사위 판정 판별이 어긋남")
    assert(int(focus_opts.get("focus_bonus", 0)) == 2, "주사위 판정에 집중 보정이 들어가야 함")
    assert(not EventChoices.get_check_options(focus_offer, &"gamble", 2).has("focus_bonus"), "고정 확률 선택지에는 집중 보정이 들어가면 안 됨")
    var wins_base: int = 0
    var wins_focus: int = 0
    for d: int in range(1, 7):
        var ob: Dictionary = base_opts.duplicate(true)
        ob["forced_die"] = d
        if bool(fall_sys.roll_check(&"event", ob, gs)["success"]):
            wins_base += 1
        var of: Dictionary = focus_opts.duplicate(true)
        of["forced_die"] = d
        if bool(fall_sys.roll_check(&"event", of, gs)["success"]):
            wins_focus += 1
    assert(wins_focus > wins_base, "집중(+2) 시 성공하는 주사위 눈 수가 늘어야 함")
    var die5_focus: Dictionary = focus_opts.duplicate(true)
    die5_focus["forced_die"] = 5
    var res5: Dictionary = fall_sys.roll_check(&"event", die5_focus, gs)
    assert(bool(res5["success"]) and int(res5["focus_bonus"]) == 2 and not EventChoices.is_great(focus_offer["choices"][&"risky"], res5), "원눈 5 + 집중 2는 성공하지만 대성공은 아니어야 함")
    var fixed_opts: Dictionary = EventChoices.get_check_options(focus_offer, &"gamble", 2)
    fixed_opts["focus_bonus"] = 2
    fixed_opts["forced_pct"] = 99
    var res_fixed: Dictionary = fall_sys.roll_check(&"event", fixed_opts, gs)
    assert(not bool(res_fixed["success"]) and int(res_fixed["focus_bonus"]) == 0, "고정 확률 판정은 집중 보정을 무시해야 함")
    assert(EventChoices.find_lacks({"effect": {"ap": -1}}, gs, 1).size() == 1, "기본 AP 1 + 집중 AP 1 부족이 감지돼야 함")
    assert(EventChoices.find_lacks({"effect": {"ap": 0}}, gs, 1).is_empty(), "AP 1이면 기본 AP 0 + 집중 AP 1은 가능해야 함")
    print("[PASS] 20. 이벤트 집중(+2) 보정·고정 확률 미적용·대성공 기준·AP 검사 확인")

    # 21. 채수 AP 1(빈 물병 전부 3/3 충전) & 휴대용 펌프(생수 3/3 일괄), 모닥불 고기 일괄 굽기(AP 1), 체온 풀회복·수면 보호·1일 후 자동 소멸
    gs.reset_state(false)
    gs.clear_cards()
    gs.current_ap = 4
    var w_grid = grid_script.new(gs)
    w_grid.set_tile(Vector2i.ZERO, &"plain", grid_script.VisibilityState.VISIBLE)
    w_grid.set_tile(Vector2i(1, 0), &"river", grid_script.VisibilityState.VISIBLE)
    w_grid.player_coord = Vector2i.ZERO
    var w_sys = forage_script.new(w_grid, gs, 7)
    gs.add_card({"id": "empty_bottle"})
    gs.add_card({"id": "empty_bottle"})
    var w_collect: Dictionary = w_sys.collect_polluted_water(Vector2i.ZERO, gs)
    assert(bool(w_collect["ok"]) and int(w_collect["ap_cost"]) == 1 and gs.current_ap == 3 and int(w_collect["filled"]) == 2 and gs.count_cards_by_id("polluted_water") == 2, "채수는 AP 1로 모든 빈 물병을 채워야 함")
    for pc: Dictionary in gs.get_cards():
        assert(int(pc.get("charges", 0)) == 3 and int(pc.get("max_charges", 0)) == 3, "채수한 오염수는 3/3까지 차야 함: %s" % [pc])
    gs.clear_cards()
    gs.add_card({"id": "empty_bottle"})
    gs.add_card({"id": "empty_bottle"})
    gs.add_card({"id": "hand_pump", "durability": 3})
    var w_pump: Dictionary = w_sys.collect_polluted_water(Vector2i.ZERO, gs)
    assert(bool(w_pump["ok"]) and int(w_pump["ap_cost"]) == 0 and gs.current_ap == 3 and int(w_pump["filled"]) == 2 and gs.count_cards_by_id("water_bottle") == 2 and int(w_pump["infection_added"]) == 0, "휴대용 펌프 채수는 AP 0으로 모든 빈 물병을 깨끗한 생수로 채워야 함")
    var pump_cards: Array = gs.get_cards().filter(func(c: Dictionary) -> bool: return str(c.get("id", "")) == "hand_pump")
    assert(pump_cards.size() == 1 and int(pump_cards[0].get("durability", 0)) == 2, "휴대용 펌프 내구도가 1 차감돼야 함")
    # 모닥불 고기 굽기: AP 1로 보유한 생고기 전체 일괄 조리
    gs.clear_cards()
    gs.current_ap = 2
    w_grid.set_tile_campfire(Vector2i.ZERO, true)
    gs.add_card({"id": "raw_meat"})
    gs.add_card({"id": "raw_meat"})
    gs.add_card({"id": "raw_meat"})
    var cook_all: Dictionary = w_sys.craft_deterministic(&"cook_meat", gs)
    assert(bool(cook_all["ok"]) and int(cook_all["ap_cost"]) == 1 and gs.current_ap == 1 and int(cook_all["output_count"]) == 3 and gs.count_cards_by_id("raw_meat") == 0 and gs.count_cards_by_id("cooked_meat") == 3, "모닥불 고기 굽기는 AP 1로 모든 생고기를 구워야 함")
    # 모닥불: 체온 1℃ 회복, 수면 시 체온 미감소, 하루 지나면 직접 설치한 모닥불만 소멸(캠프 유지)
    gs.body_temp = 33.5
    w_sys._light_campfire(gs, gs.DEFAULT_CAMPFIRE_TEMP_GAIN)
    assert(is_equal_approx(gs.body_temp, 34.5), "모닥불 설치 시 체온이 1℃ 올라야 함")
    gs.camp_context = {"campfire": true}
    gs.body_temp = 35.0
    assert(is_equal_approx(gs.get_overnight_body_temp_shift(15), 1.0), "모닥불 옆에서 자면 밤새 체온이 1℃ 올라야 함")
    w_grid.set_tile(Vector2i(2, 0), &"plain", grid_script.VisibilityState.VISIBLE)
    w_grid.set_tile_campfire(Vector2i(2, 0), true)
    w_grid.traders[Vector2i(2, 0)] = {"kind": TradeSystem.CAMP, "born": 1, "stock_day": 1, "visited": false, "offers": []}
    assert(w_grid.expire_player_campfires() == 1 and not w_grid.has_tile_campfire(Vector2i.ZERO) and w_grid.has_tile_campfire(Vector2i(2, 0)), "직접 설치한 모닥불은 1일 후 소멸하고 캠프 모닥불은 유지돼야 함")
    print("[PASS] 21. 채수 AP 1 일괄 3/3·고기 일괄 굽기(AP 1)·모닥불 체온 풀회복/수면 보호/1일 소멸 확인")

    # 22. 지형 + 미니어처(평지+오두막) 동시 드롭 확인
    gs.reset_state(false)
    gs.clear_cards()
    gs.current_ap = 4
    var dual_grid = grid_script.new(gs)
    dual_grid.set_tile(Vector2i.ZERO, &"plain", grid_script.VisibilityState.VISIBLE)
    dual_grid.set_tile_poi(Vector2i.ZERO, &"house", 2)
    dual_grid.player_coord = Vector2i.ZERO
    var dual_sys = forage_script.new(dual_grid, gs, 99)
    var dual_res: Dictionary = dual_sys.forage_at(Vector2i.ZERO, true, true, gs)
    assert(bool(dual_res["ok"]) and not (dual_res["card"] as Dictionary).is_empty(), "평지+오두막 채집이 성공해야 함")
    assert((dual_res["bonus_cards"] as Array).size() >= 1 and gs.get_card_count() >= 2, "평지+오두막 채집 시 미니어처와 지형 각각에서 최소 1장씩(총 2장 이상) 나와야 함: %d" % gs.get_card_count())
    print("[PASS] 22. 지형+미니어처(평지+오두막) 각각 계산 후 합산 드롭 확인")

    # 23. B1 밸런스: 일반 타일 연속 채집 시 visit_count 증가(확률 감쇠) 및 B1 기본 수치 확인
    gs.reset_state(false)
    gs.clear_cards()
    gs.current_ap = 4
    var decay_grid = grid_script.new(gs)
    decay_grid.set_tile(Vector2i.ZERO, &"farmland", grid_script.VisibilityState.VISIBLE)
    decay_grid.set_visit_count(Vector2i.ZERO, 1)
    decay_grid.player_coord = Vector2i.ZERO
    var decay_sys = forage_script.new(decay_grid, gs, 77)
    var p_before: float = decay_sys.get_forage_success_chance(Vector2i.ZERO)
    var first_farm: Dictionary = decay_sys.forage_at(Vector2i.ZERO, true, true, gs)
    assert(bool(first_farm["ok"]) and decay_grid.get_visit_count(Vector2i.ZERO) == 2, "일반 타일 채집 성공 후 visit_count가 1→2로 증가해야 함")
    assert(decay_sys.get_forage_success_chance(Vector2i.ZERO) < p_before, "일반 타일 연속 채집 시 다음 성공 확률이 감소해야 함")
    assert(gs.AP_HUNGER_DRAIN_PER_AP == 1 and gs.TURN_END_HUNGER_DRAIN == 6 and is_equal_approx(forage_script.MOVE_SPAWN_BASE_CHANCE, 0.25), "B1 기본 수치(허기/이동 스폰) 일치 확인")
    assert(int(HuntingSystem.SPECIES[&"rabbit"]["dc"]) == 6 and int(HuntingSystem.SPECIES[&"deer"]["dc"]) == 8, "B1 사냥 DC(토끼 6/사슴 8) 일치 확인")
    print("[PASS] 23. B1 밸런스(일반 타일 연속 채집 감쇠·허기/이동 스폰/사냥 DC) 확인")

    gs.free()
    quit(0)