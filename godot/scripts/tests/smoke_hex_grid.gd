extends SceneTree

func _initialize() -> void:
    var gs_script := load("res://scripts/core/game_state.gd")
    var hex_script := load("res://scripts/core/hex_grid.gd")
    if gs_script == null:
        push_error("game_state.gd 로드 실패")
        quit(1)
        return
    if hex_script == null:
        push_warning("hex_grid.gd가 아직 없어 GameState 단독 스모크만 수행합니다.")
        var gs = gs_script.new()
        assert(gs.current_ap == 4, "초기 AP는 4여야 함")
        print("[PASS] GameState 단독 로드 확인")
        quit(0)
        return
    var grid_no_gs = hex_script.new()
    var moved_no_gs := false
    if grid_no_gs.has_method("try_move_to"):
        moved_no_gs = grid_no_gs.try_move_to(Vector2i(1, 0))
    assert(not moved_no_gs, "GameState 없을 때 이동은 false여야 함")
    print("[PASS] Autoload 부재 방어 확인")

    # 언덕·전망대 1회 정찰(AP 1 차감, 재정찰 차단, 미발견 목표 없을 때 AP 미차감), 목표 발견 시 핀 제거, 좀비 떼 방위 스폰 방향 일치
    var sc_gs = gs_script.new()
    sc_gs.reset_state(false)
    sc_gs.current_ap = 4
    var sc_grid = hex_script.new(sc_gs)
    sc_grid.dynamic_expansion_enabled = false
    for dq: int in range(-8, 9):
        for dr: int in range(-8, 9):
            sc_grid.set_tile(Vector2i(dq, dr), &"plain", hex_script.VisibilityState.UNEXPLORED)
    sc_grid.player_coord = Vector2i.ZERO
    sc_grid.set_tile(Vector2i.ZERO, &"hill", hex_script.VisibilityState.VISIBLE)
    var no_target: Dictionary = sc_grid.scout_from_current_tile(sc_gs)
    assert(not bool(no_target["ok"]) and no_target["reason"] == &"no_scout_target" and sc_gs.current_ap == 4, "미발견 목표가 없으면 AP를 소모하지 않고 실패해야 함")
    sc_grid.set_tile_poi(Vector2i(6, 0), &"lab")
    sc_grid.set_tile_poi(Vector2i(4, 0), &"house")
    var scout_ok: Dictionary = sc_grid.scout_from_current_tile(sc_gs)
    assert(bool(scout_ok["ok"]) and sc_gs.current_ap == 3 and sc_grid.is_tile_scouted(Vector2i.ZERO), "언덕 정찰은 AP 1을 차감하고 scouted를 true로 만들어야 함")
    assert(scout_ok["pin"]["coord"] == Vector2i(6, 0), "주요 지점(연구소)이 가까운 보급소보다 우선 선택돼야 함")
    assert(sc_grid.get_compass_pins().size() == 1, "나침반 핀이 1개 저장돼야 함")
    var rescout: Dictionary = sc_grid.scout_from_current_tile(sc_gs)
    assert(not bool(rescout["ok"]) and rescout["reason"] == &"already_scouted" and sc_gs.current_ap == 3, "같은 언덕에서 재정찰은 차단돼야 함")
    sc_grid.set_tile(Vector2i(6, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    assert(sc_grid.prune_visible_compass_pins() == 1 and sc_grid.get_compass_pins().is_empty(), "목표 타일이 시야에 들어오면 나침반 핀이 자동 제거돼야 함")
    # 좀비 떼 방위 스폰 방향 일치 확인
    sc_gs.next_horde_dir = 0 # 동쪽
    var dir_idx: int = CrisisSystem.get_horde_direction(sc_gs, 1)
    assert(dir_idx == 0, "next_horde_dir이 설정되어 있으면 그 방위를 써야 함")
    var aim: Vector2 = hex_script.axial_to_pixel(hex_script.AXIAL_DIRECTIONS[dir_idx], 1.0)
    var spawned_horde: Array[Vector2i] = CrisisSystem.spawn_horde(sc_grid, 3, dir_idx, 10, 0)
    assert(spawned_horde.size() == 3, "좀비 떼 3체가 스폰돼야 함")
    for hc: Vector2i in spawned_horde:
        var angle: float = absf(aim.angle_to(hex_script.axial_to_pixel(hc, 1.0)))
        assert(angle <= PI / 3.0 + 0.01, "충분한 칸이 있으면 예고 방위 부채꼴(±1 방위) 안에 스폰돼야 함: %s" % hc)
    sc_gs.free()
    print("[PASS] 언덕 정찰(AP·재정찰·핀 제거) 및 좀비 떼 방위 스폰 일치 확인")

    # 숲 타일 정찰: 기본 시야 1칸 -> 정찰(AP 1) 후 2칸 확장 -> 이동 시 해제(explored 유지)
    var fg_gs = gs_script.new()
    fg_gs.reset_state(false)
    fg_gs.current_ap = 3
    var fg_grid = hex_script.new(fg_gs)
    fg_grid.dynamic_expansion_enabled = false
    for dq: int in range(-4, 5):
        for dr: int in range(-4, 5):
            fg_grid.set_tile(Vector2i(dq, dr), &"plain", hex_script.VisibilityState.UNEXPLORED)
    fg_grid.set_tile(Vector2i.ZERO, &"forest", hex_script.VisibilityState.VISIBLE)
    fg_grid.player_coord = Vector2i.ZERO
    fg_grid.update_visibility()
    assert(fg_grid.get_effective_vision_radius(Vector2i.ZERO) == 1, "숲 기본 시야는 1칸이어야 함")
    assert(fg_grid.get_visibility(Vector2i(2, 0)) == hex_script.VisibilityState.UNEXPLORED, "정찰 전에는 2칸 밖이 안 보여야 함")
    var f_scout: Dictionary = fg_grid.scout_forest_tile(fg_gs)
    assert(bool(f_scout["ok"]) and fg_gs.current_ap == 2 and fg_grid.get_effective_vision_radius(Vector2i.ZERO) == 2, "숲 정찰(AP 1) 후 시야가 2칸이어야 함")
    assert(fg_grid.get_visibility(Vector2i(2, 0)) == hex_script.VisibilityState.VISIBLE, "정찰 후 2칸 거리가 보여야 함")
    var f_rescout: Dictionary = fg_grid.scout_forest_tile(fg_gs)
    assert(not bool(f_rescout["ok"]) and f_rescout["reason"] == &"already_scouted" and fg_gs.current_ap == 2, "이미 정찰한 숲에서 중복 정찰은 막혀야 함")
    fg_grid.player_coord = Vector2i(1, 0)
    fg_grid._put_out_left_campfire(Vector2i.ZERO)
    fg_grid.update_visibility()
    assert(fg_grid.forest_scout_coord == null and fg_grid.get_effective_vision_radius(Vector2i.ZERO) == 1, "다른 타일로 이동하면 숲 정찰 보너스가 해제돼야 함")
    fg_gs.free()
    print("[PASS] 숲 타일 정찰(시야 1→2칸·AP 1·이동 시 해제) 확인")

    # 지형·위험도·채집 가능·Fog of War 타일 요약 및 HexMapView 연동 회귀 확인
    var gs = gs_script.new()
    gs.reset_state(false)
    var grid = hex_script.new(gs)
    grid.generate_demo_map(3, 2026)
    grid.set_tile(Vector2i(0, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    grid.set_tile(Vector2i(1, 0), &"hill", hex_script.VisibilityState.VISIBLE)
    grid.set_tile(Vector2i(0, 1), &"mountain", hex_script.VisibilityState.VISIBLE)
    grid.set_tile(Vector2i(2, 0), &"forest", hex_script.VisibilityState.EXPLORED)
    grid.set_tile(Vector2i(3, 0), &"forest", hex_script.VisibilityState.UNEXPLORED)
    grid.set_tile_event_hint(Vector2i(1, 0), true)
    grid.set_tile_event_hint(Vector2i(2, 0), true)

    var s_origin: Dictionary = grid.get_tile_summary(Vector2i(0, 0), gs)
    assert(s_origin.get("terrain_label", "") == "평지" and s_origin.get("risk_label", "") == "안전" and bool(s_origin.get("forageable", false)), "원점 평지 요약 불일치")

    var s_hill: Dictionary = grid.get_tile_summary(Vector2i(1, 0), gs)
    assert(s_hill.get("terrain_label", "") == "언덕" and s_hill.get("risk_label", "") == "위험" and bool(s_hill.get("can_move", false)) and bool(s_hill.get("has_event_hint", false)), "언덕 위험도·이동·이벤트 징후 불일치")

    var s_mtn: Dictionary = grid.get_tile_summary(Vector2i(0, 1), gs)
    assert(s_mtn.get("terrain_label", "") == "산" and not bool(s_mtn.get("passable", true)) and not bool(s_mtn.get("forageable", true)), "산 타일 불가/채집불가 요약 불일치")

    var s_explored: Dictionary = grid.get_tile_summary(Vector2i(2, 0), gs)
    assert(s_explored.get("visibility_name", &"") == &"explored" and s_explored.get("terrain_label", "") == "숲" and s_explored.get("risk_label", "") == "보통" and not bool(s_explored.get("has_event_hint", true)), "EXPLORED 안개 타일 요약 불일치")

    var s_fog: Dictionary = grid.get_tile_summary(Vector2i(3, 0), gs)
    assert(s_fog.get("visibility_name", &"") == &"unexplored" and s_fog.get("terrain_label", "") == "미탐사" and s_fog.get("risk_label", "") == "미확인", "미탐사 타일은 지형/위험도를 누출하면 안 됨")

    var view_script := load("res://scripts/ui/hex_map_view.gd")
    var hud_script := load("res://scripts/ui/survival_hud.gd")
    assert(view_script != null and hud_script != null, "hex_map_view.gd 또는 survival_hud.gd 로드 실패")
    var map_view = view_script.new()
    map_view.set_game_state(gs)
    map_view.set_grid(grid)
    var focused: Dictionary = map_view.get_focused_tile_summary()
    assert(bool(focused.get("valid", false)) and focused.get("coord", Vector2i(-99, -99)) == Vector2i(0, 0), "HexMapView 포커스 타일 요약 불일치")
    map_view.handle_pointer_move(map_view.coord_to_pixel(Vector2i(1, 0)))
    assert(map_view.get_focused_tile_summary()["coord"] == Vector2i(0, 0), "마우스를 올려도 고른 칸의 정보가 그대로여야 함")

    # 시각화 스펙: 이동 가능 / 통행 불가 사선 / 채집 마커 / 위험도 / Fog / 플레이어+선택 겹침 확인
    var spec_origin: Dictionary = map_view.get_tile_visual_spec(Vector2i(0, 0))
    assert(bool(spec_origin.get("is_player_tile", false)) and bool(spec_origin.get("is_selected", false)), "원점 플레이어·선택 스펙 불일치")

    var spec_hill: Dictionary = map_view.get_tile_visual_spec(Vector2i(1, 0))
    assert(spec_hill.get("border_role", &"") == &"movable" and spec_hill.get("risk_level", &"") == &"high" and bool(spec_hill.get("show_event_marker", false)) and spec_hill.get("label_text", "") == "H 2", "이동 가능 언덕 시각화 스펙 불일치")

    var spec_mtn: Dictionary = map_view.get_tile_visual_spec(Vector2i(0, 1))
    assert(spec_mtn.get("border_role", &"") == &"impassable" and bool(spec_mtn.get("show_impassable_hatch", false)) and spec_mtn.get("label_text", "") == "M X", "통행 불가 산 시각화 스펙 불일치")

    var spec_fog: Dictionary = map_view.get_tile_visual_spec(Vector2i(3, 0))
    assert(spec_fog.get("label_text", "") == "?" and not bool(spec_fog.get("show_impassable_hatch", true)), "미탐사 Fog 시각화 스펙 불일치")

    # AP 부족 차단 시각화 + HUD 타일 요약 표시 연동 확인
    assert(gs.consume_ap(3), "AP 3 소모 실패")
    var spec_blocked: Dictionary = map_view.get_tile_visual_spec(Vector2i(1, 0))
    assert(spec_blocked.get("border_role", &"") == &"blocked", "AP 부족 인접 타일은 blocked 테두리여야 함")

    var hud = hud_script.new()
    hud.auto_bind_sibling_map_view = false
    hud._build_ui()
    hud.set_game_state(gs)
    hud.bind_hex_map_view(map_view)
    hud.update_tile_info(map_view.get_tile_summary(Vector2i(1, 0)))
    assert(hud._tile_title_label.text.contains("언덕") and hud._tile_title_label.text.contains("위험"), "HUD 타일 제목에 지형·위험도가 표시되어야 함")
    assert(hud._tile_status_label.text.contains("AP 부족") and hud._tile_status_label.text.contains("채집: 가능"), "HUD 타일 상태에 이동 차단 사유·채집 가능 여부가 표시되어야 함")

    # GDD [UI-01]: 이동 후 이전 타일 선택/호버 시 "이미 지나간 타일" 상태 및 HUD 요약 연동 + 동적 타일 확장·POI·고갈 확인
    var tile_count_before_move: int = grid.get_all_coords().size()
    assert(not grid.has_tile(Vector2i(4, 0)), "이동 전 초기 반경 3 밖 (4,0) 타일은 미생성 상태여야 함")
    gs.refill_ap(false)
    assert(grid.try_move_to(Vector2i(1, 0), gs), "AP 회복 후 인접 언덕 (1,0) 이동은 성공해야 함")
    assert(grid.get_all_coords().size() > tile_count_before_move and grid.has_tile(Vector2i(4, 0)), "이동 시 시야 경계 밖 (4,0) 타일이 동적으로 확장 생성되어야 함")

    # POI 설정·잔여 파밍·고갈 시각화 및 HUD 요약 연동 확인
    assert(grid.set_tile_poi(Vector2i(1, 0), hex_script.POI_HOUSE, 1), "POI_HOUSE 설정 실패")
    var poi_summary: Dictionary = map_view.get_tile_summary(Vector2i(1, 0))
    assert(poi_summary.get("poi_label", "") == "폐가" and int(poi_summary.get("drop_count", -1)) == 1 and not bool(poi_summary.get("depleted", true)), "POI 요약 불일치")
    hud.update_tile_info(poi_summary)
    assert(hud._tile_title_label.text.contains("폐가") and hud._tile_status_label.text.contains("파밍: 1회 남음"), "HUD 타일 요약에 POI 이름과 잔여 파밍 횟수가 표시되어야 함")
    var drop_res: Dictionary = grid.consume_tile_drop(Vector2i(1, 0))
    assert(bool(drop_res.get("ok", false)) and bool(drop_res.get("depleted", false)) and grid.is_tile_depleted(Vector2i(1, 0)) and not grid.is_forageable(Vector2i(1, 0)), "1회성 POI 소진 후 고갈 상태가 되어야 함")
    assert(bool(map_view.get_tile_visual_spec(Vector2i(1, 0)).get("depleted", false)), "HexMapView 시각화 스펙에 고갈 상태가 반영되어야 함")
    hud.update_tile_info(map_view.get_tile_summary(Vector2i(1, 0)))
    assert(hud._tile_status_label.text.contains("고갈"), "HUD 타일 요약에 고갈 상태가 표시되어야 함")

    var passed_summary: Dictionary = map_view.get_tile_summary(Vector2i(0, 0))
    var current_summary: Dictionary = map_view.get_tile_summary(Vector2i(1, 0))
    assert(bool(passed_summary.get("already_passed", false)) and passed_summary.get("passed_label", "") == "이미 지나간 타일", "지나온 출발 타일 (0,0)은 '이미 지나간 타일' 상태를 노출해야 함")
    assert(bool(current_summary.get("visited", false)) and not bool(current_summary.get("already_passed", true)), "현재 서 있는 타일 (1,0)은 already_passed가 false여야 함")
    hud.update_tile_info(passed_summary)
    assert(hud._tile_status_label.text.contains("이미 지나간 타일"), "HUD 타일 요약에 '이미 지나간 타일' 문구가 연동되어야 함")

    # 재진입 시에도 "이미 지나간 타일" 노출 및 강물(river) 인접 판별 헬퍼 확인
    assert(grid.try_move_to(Vector2i(0, 0), gs), "이전 타일 (0,0) 재진입은 성공해야 함")
    var reentry_summary: Dictionary = map_view.get_tile_summary(Vector2i(0, 0))
    assert(int(reentry_summary.get("visit_count", 0)) >= 2 and bool(reentry_summary.get("already_passed", false)) and reentry_summary.get("passed_label", "") == "이미 지나간 타일", "방문 이력 있는 타일 재진입 시에도 '이미 지나간 타일' 상태가 유지되어야 함")
    hud.update_tile_info(reentry_summary)
    assert(hud._tile_status_label.text.contains("이미 지나간 타일"), "재진입 후 HUD 타일 요약에 '이미 지나간 타일'이 표시되어야 함")

    var river_grid = hex_script.new(gs)
    river_grid.set_tile(Vector2i(0, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    river_grid.set_tile(Vector2i(1, 0), &"river", hex_script.VisibilityState.VISIBLE)
    river_grid.set_tile(Vector2i(-2, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    assert(river_grid.is_near_river(Vector2i(0, 0)) and not river_grid.is_near_river(Vector2i(-2, 0)), "강물(river) 인접/비인접 판별이 정확해야 함")
    assert(bool(river_grid.get_tile_summary(Vector2i(0, 0), gs).get("near_river", false)), "타일 요약에 near_river 플래그가 포함되어야 함")

    # 게임오버 시 이동 차단 및 HUD 요약 반영 확인
    gs.set_hp(0)
    assert(not grid.try_move_to(Vector2i(1, 0), gs), "게임오버 상태에서는 타일 이동이 차단되어야 함")
    hud.update_tile_info(map_view.get_tile_summary(Vector2i(1, 0)))
    assert(hud._tile_status_label.text.contains("런 종료"), "게임오버 시 타일 요약에 런 종료 잠금이 표시되어야 함")

    # 드래그 패닝 오프셋, center_on_player(), 2단계 탭 선택·이동 및 HUD 노이즈 아래 타일 프리뷰/버튼 연동 확인
    gs.reset_state(false)
    var ux_grid = hex_script.new(gs)
    ux_grid.set_tile(Vector2i(0, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    ux_grid.set_tile(Vector2i(1, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    ux_grid.set_tile(Vector2i(2, 0), &"forest", hex_script.VisibilityState.VISIBLE)
    ux_grid.set_player_coord(Vector2i(0, 0), true)

    var ux_view = view_script.new()
    ux_view.set_game_state(gs)
    ux_view.set_grid(ux_grid)
    assert(not ux_view.follow_player and ux_view.two_step_tap_move, "기본값은 자유 패닝(follow_player=false) 및 2단계 탭(two_step_tap_move=true)이어야 함")

    # 12px 이상 이동은 드래그 패닝으로 인식(이동 미발생), center_on_player()로 원위치 복귀
    ux_view.handle_pointer_press(Vector2(100.0, 100.0))
    assert(ux_view.handle_pointer_move(Vector2(130.0, 115.0)), "12px 이상 포인터 이동은 드래그로 전환되어야 함")
    var drag_rel: Dictionary = ux_view.handle_pointer_release(Vector2(130.0, 115.0))
    assert(bool(drag_rel.get("dragged", false)) and not bool(drag_rel.get("moved", true)) and ux_view.get_pan_offset() != Vector2.ZERO, "드래그 해제 시 패닝 오프셋이 반영되고 타일 이동은 발생하지 않아야 함")
    assert(ux_grid.player_coord == Vector2i(0, 0), "드래그 중 플레이어 위치는 변하면 안 됨")

    ux_view.center_on_player()
    assert(ux_view.get_pan_offset().is_equal_approx(Vector2.ZERO), "원점 플레이어 기준 center_on_player()는 오프셋을 (0,0)으로 정렬해야 함")

    # 2단계 탭: 1회 탭(12px 미만) = 선택 + 프리뷰만, 같은 인접 타일 재탭 = 이동 실행
    var selected_signals: Array[Vector2i] = []
    ux_view.tile_selected.connect(func(s: Dictionary): selected_signals.append(s.get("coord", Vector2i(-99, -99))))
    var target_px: Vector2 = ux_view.coord_to_pixel(Vector2i(1, 0))
    ux_view.handle_pointer_press(target_px)
    ux_view.handle_pointer_move(target_px + Vector2(4.0, 3.0)) # 5px < 12px
    var tap1: Dictionary = ux_view.handle_pointer_release(target_px + Vector2(4.0, 3.0))
    assert(tap1.get("action", &"") == &"select" and not bool(tap1.get("moved", true)) and ux_grid.player_coord == Vector2i(0, 0) and ux_view.get_selected_coord() == Vector2i(1, 0), "1회 탭 시 인접 타일은 선택만 되고 이동하지 않아야 함")
    assert(not selected_signals.is_empty() and selected_signals[selected_signals.size() - 1] == Vector2i(1, 0), "1회 탭 시 선택 타일 프리뷰 시그널이 발행되어야 함")

    # HUD 노이즈 바로 아래 프리뷰 배치 및 [이동]/[내 위치] 버튼 연동
    var ux_hud = hud_script.new()
    ux_hud.auto_bind_sibling_map_view = false
    ux_hud._build_ui()
    ux_hud.set_game_state(gs)
    ux_hud.bind_hex_map_view(ux_view)
    assert(ux_hud._top_unified_status_box.is_ancestor_of(ux_hud._traces_label), "v0.3.4 흔적 표시는 최상단 통합 상태창(일자·체온·흔적) 안에 배치되어야 함")
    assert(ux_hud._left_panel.is_ancestor_of(ux_hud._tile_info_box), "타일 인스펙터 창은 좌상단 패널에 배치되어야 함")
    assert(not ux_hud._tile_move_button.disabled and not ux_hud._center_player_button.disabled, "이동 가능한 인접 타일 선택 시 [이동]·[내 위치] 버튼이 활성화되어야 함")

    var tap2: Dictionary = ux_view.handle_tile_tap(Vector2i(1, 0))
    assert(tap2.get("action", &"") == &"move" and bool(tap2.get("moved", false)) and ux_grid.player_coord == Vector2i(1, 0), "이미 선택된 인접 타일 재탭 시 이동이 실행되어야 함")
    # 이동 직후 25% 확률로 맵 이벤트 모달이 뜬 경우 선택을 완료해 잠금 해제(비결정성 제거)
    if ux_hud.has_pending_map_event():
        assert(bool(ux_hud.trigger_resolve_map_event(&"safe").get("ok", false)), "이동 중 발생한 맵 이벤트 해소 실패")

    # 시점 이동 후 [내 위치] 버튼으로 플레이어 중심 정렬 확인
    ux_view.pan_by(Vector2(80.0, -40.0))
    assert(ux_hud.trigger_center_on_player(), "HUD [내 위치] 버튼 실행 실패")
    assert(ux_view.get_pan_offset().is_equal_approx(-hex_script.axial_to_pixel(Vector2i(1, 0), ux_view.hex_size)), "[내 위치] 실행 후 (1,0) 플레이어 위치로 패닝 오프셋이 정렬되어야 함")

    # 다음 인접 타일 (2,0) 선택 후 HUD [이동] 버튼으로 이동 확인
    var tap_next: Dictionary = ux_view.handle_tile_tap(Vector2i(2, 0))
    assert(tap_next.get("action", &"") == &"select" and ux_grid.player_coord == Vector2i(1, 0), "(2,0) 1회 탭은 선택만 되어야 함")
    assert(ux_hud.trigger_move_to_focused_tile() and ux_grid.player_coord == Vector2i(2, 0), "HUD [이동] 버튼 클릭 시 선택 타일 (2,0)으로 이동해야 함")
    if ux_hud.has_pending_map_event():
        ux_hud.trigger_resolve_map_event(&"safe")

    # 타일 PNG 텍스처 캐시 로드 및 없는 지형 안전 폴백 확인
    assert(ux_view.get_tile_texture(&"plain") != null and ux_view.get_tile_texture(&"forest") != null and ux_view.get_tile_texture(&"river") != null, "존재하는 타일 PNG(plain/forest/river) 텍스처가 로드되어야 함")
    assert(ux_view.get_tile_texture(&"water") != null, "water 지형은 tile_lake.png 등 폴백 텍스처를 로드해야 함")
    assert(ux_view.get_tile_texture(&"nonexistent_terrain_xyz") == null, "없는 지형 텍스처는 null 폴백이어야 함")

    # 평지 그림 10장: 모두 쓰이고, 맞닿은 칸끼리는 다르고, 다시 불러도 같은 그림이어야 함
    assert(ux_view.get_tile_variant_count(&"plain") == 10 and ux_view.get_tile_variant_key(&"nonexistent_terrain_xyz", Vector2i.ZERO) == &"nonexistent_terrain_xyz", "평지 그림은 10장이고, 여러 장이 없는 지형은 원래 그림을 써야 함")
    # 받은 시트에서 쓸 수 있는 칸만 골라 지형마다 장수가 다르다
    var sheet_counts: Dictionary = {&"hill_dry": 3, &"marsh": 8, &"mountain": 8, &"mountain_dry": 8, &"wasteland": 7}
    for sheet_terrain: StringName in [&"city", &"farmland", &"forest", &"hill", &"hill_dry", &"lake", &"lake_open", &"marsh", &"mountain", &"mountain_dry", &"ruins", &"wasteland"]:
        var sheet_count: int = int(sheet_counts.get(sheet_terrain, 10))
        assert(ux_view.get_tile_variant_count(sheet_terrain) == sheet_count, "%s 그림은 %d장이어야 함" % [sheet_terrain, sheet_count])
        for sheet_index: int in range(1, sheet_count + 1):
            assert(ux_view.get_tile_texture(StringName("%s_v4_%02d" % [sheet_terrain, sheet_index])) != null, "%s 그림 %d번이 불러와져야 함" % [sheet_terrain, sheet_index])
    # 폐가 그림: 힌트 없음(1장) + 약 힌트(1장) + 식량·도구 힌트(각 8장) = 총 18장 (v2.57 기준)
    var house_paths: Dictionary = {}
    for house_q: int in range(1200):
        var house_path: String = ux_view.get_poi_art_path(&"house", 7, Vector2i(house_q, -3))
        assert(house_path == ux_view.get_poi_art_path(&"house", 7, Vector2i(house_q, -3)) and ResourceLoader.exists(house_path), "폐가 그림은 칸마다 정해져 있고 파일이 있어야 함: %s" % house_path)
        house_paths[house_path] = true
    assert(house_paths.size() == 18 and ux_view.get_poi_art_path(&"hospital", 7, Vector2i.ZERO) == "res://art/miniatures/poi_hospital.png", "폐가 그림 18장이 모두 쓰이고 특수 건물은 한 장이어야 함: %d" % house_paths.size())
    for art_name: StringName in ux_view.POI_ART_VARIANTS:
        for art_index: int in range(1, int(ux_view.POI_ART_VARIANTS[art_name]) + 1):
            assert(ResourceLoader.exists("res://art/miniatures/poi_%s_v4_%02d.png" % [art_name, art_index]), "시설 그림이 없음: %s %d" % [art_name, art_index])
        assert(not ResourceLoader.exists("res://art/miniatures/poi_%s_v4_%02d.png" % [art_name, int(ux_view.POI_ART_VARIANTS[art_name]) + 1]), "쓰이지 않는 시설 그림이 남음: %s" % art_name)
    # 이어진 농지는 같은 작물이고, 떨어진 밭끼리는 작물이 갈린다
    var field_view: Node2D = ux_view.get_script().new()
    field_view.grid = hex_script.new()
    field_view.grid.generate_demo_map(12, 5)
    var crops: Dictionary = {}
    for field_coord: Vector2i in field_view.grid.get_all_coords():
        if field_view.grid.get_terrain(field_coord) != &"farmland":
            continue
        var crop: StringName = field_view.get_tile_variant_key(&"farmland", field_coord)
        crops[crop] = true
        for near_field: Vector2i in hex_script.get_neighbors(field_coord):
            assert(field_view.grid.get_terrain(near_field) != &"farmland" or field_view.get_tile_variant_key(&"farmland", near_field) == crop, "이어진 농지는 같은 작물이어야 함: %s" % field_coord)
    assert(crops.size() >= 3, "밭마다 작물이 달라야 함: %d" % crops.size())
    # 걸어서 지도가 넓어져도 이미 본 밭의 작물은 그대로이고, 새로 이어진 칸도 같은 작물이어야 함
    for walk_seed: int in range(1, 7):
        field_view.grid = hex_script.new()
        field_view.grid.generate_demo_map(8, walk_seed)
        var seen_crops: Dictionary = {}
        for walk_step: int in range(0, 40, 2):
            field_view.grid.expand_around(Vector2i(walk_step, 0) if walk_seed % 2 == 1 else Vector2i(0, walk_step))
            for walked: Vector2i in field_view.grid.get_all_coords():
                if field_view.grid.get_terrain(walked) != &"farmland":
                    continue
                var walked_crop: StringName = field_view.get_tile_variant_key(&"farmland", walked)
                assert(seen_crops.get(walked, walked_crop) == walked_crop, "지도가 넓어져도 작물이 바뀌면 안 됨: %d %s" % [walk_seed, walked])
                seen_crops[walked] = walked_crop
        for walked: Vector2i in seen_crops:
            for near_walked: Vector2i in hex_script.get_neighbors(walked):
                assert(seen_crops.get(near_walked, seen_crops[walked]) == seen_crops[walked], "이어진 농지는 같은 작물이어야 함: %d %s" % [walk_seed, walked])
    field_view.free()
    var variant_view: Node2D = ux_view.get_script().new()
    variant_view.grid = ux_view.grid
    var used_variants: Dictionary = {}
    for vq: int in range(-12, 13):
        for vr: int in range(-12, 13):
            var variant_coord: Vector2i = Vector2i(vq, vr)
            var variant_key: StringName = ux_view.get_tile_variant_key(&"plain", variant_coord)
            used_variants[variant_key] = true
            assert(ux_view.get_tile_texture(variant_key) != null and variant_view.get_tile_variant_key(&"plain", variant_coord) == variant_key, "같은 칸은 늘 같은 평지 그림이어야 함")
            for near_coord: Vector2i in hex_script.get_neighbors(variant_coord):
                assert(ux_view.get_tile_variant_key(&"plain", near_coord) != variant_key, "맞닿은 평지는 서로 다른 그림이어야 함")
    assert(used_variants.size() == 10, "평지 그림 10장이 모두 쓰여야 함")
    variant_view.free()

    ux_hud.free()
    # v0.3.3: 최소 3타일 연속 강물 체인 및 평지 도로 자동 타일링 비트마스크·진행도 직렬화 확인
    var auto_grid = hex_script.new()
    auto_grid.generate_demo_map(3, 2026)
    assert(auto_grid.get_longest_river_chain_length() >= 3, "데모 맵 생성 시 최소 3타일 이상 연속 강물 체인이 보장되어야 함")
    var found_connected_river: bool = false
    var found_connected_road: bool = false
    for c_auto: Vector2i in auto_grid.get_all_coords():
        if auto_grid.get_river_connection_mask(c_auto) != 0:
            found_connected_river = true
        if auto_grid.is_road_tile(c_auto) and auto_grid.get_road_connection_mask(c_auto) != 0:
            found_connected_road = true
    assert(found_connected_river, "연속 강물 타일의 연결 비트마스크(river_mask)가 0이 아니어야 함")
    assert(found_connected_road, "인접 평지 도로 타일의 연결 비트마스크(road_mask)가 0이 아니어야 함")

    # 수동 3타일 강물 굽이(→ ↙) 및 도로 타일 연결 마스크 + HexMapView visual_spec + export/import 왕복 확인
    var custom_auto = hex_script.new()
    custom_auto.set_tile(Vector2i(0, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    custom_auto.set_tile(Vector2i(1, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    custom_auto.set_tile_road(Vector2i(0, 0), true)
    custom_auto.set_tile_road(Vector2i(1, 0), true)
    custom_auto.set_tile(Vector2i(0, 1), &"river", hex_script.VisibilityState.VISIBLE)
    custom_auto.set_tile(Vector2i(1, 1), &"river", hex_script.VisibilityState.VISIBLE)
    custom_auto.set_tile(Vector2i(0, 2), &"river", hex_script.VisibilityState.VISIBLE)
    assert(custom_auto.get_river_chain_length_at(Vector2i(0, 1)) == 3, "3타일 연속 강물 체인 길이는 3이어야 함")
    assert(custom_auto.get_river_connection_mask(Vector2i(0, 1)) != 0 and custom_auto.get_road_connection_mask(Vector2i(0, 0)) != 0, "강물/도로 연결 마스크 계산 불일치")

    var auto_view = view_script.new()
    auto_view.set_grid(custom_auto)
    var river_spec: Dictionary = auto_view.get_tile_visual_spec(Vector2i(0, 1))
    var road_spec: Dictionary = auto_view.get_tile_visual_spec(Vector2i(0, 0))
    assert(int(river_spec.get("river_mask", 0)) != 0 and not bool(river_spec.get("show_impassable_hatch", true)), "HexMapView 강 타일은 river_mask를 갖고 검은 사선 해치가 제거되어야 함")
    assert(bool(road_spec.get("has_road", false)) and int(road_spec.get("road_mask", 0)) != 0, "HexMapView visual_spec에 has_road/road_mask가 포함되어야 함")

    # v0.3.5: res://art/overlays/ 강 5종(cap/straight/curve_wide/curve_sharp/hub) 캐시 로드·60° 회전각·Fog 드로우 순서·미존재 폴백 확인
    var cap_spec: Dictionary = view_script.get_modular_overlay_spec(1 << 0, &"river")
    var cap_se_spec: Dictionary = view_script.get_modular_overlay_spec(1 << 5, &"river")
    var straight_spec: Dictionary = view_script.get_modular_overlay_spec((1 << 0) | (1 << 3), &"river")
    var sharp_spec: Dictionary = view_script.get_modular_overlay_spec((1 << 0) | (1 << 1), &"river")
    var wide_spec: Dictionary = view_script.get_modular_overlay_spec((1 << 0) | (1 << 2), &"river")
    var hub_sym_spec: Dictionary = view_script.get_modular_overlay_spec((1 << 0) | (1 << 2) | (1 << 4), &"river")
    var hub_odd_spec: Dictionary = view_script.get_modular_overlay_spec((1 << 1) | (1 << 3) | (1 << 5), &"river")
    assert(cap_spec.get("shape", &"") == &"cap" and int(cap_spec.get("rotation_step", -1)) == 0 and is_equal_approx(float(cap_spec.get("rotation_rad", 0.0)), deg_to_rad(-90.0)), "동쪽 1방향 연결은 cap(k=0, -90°)이어야 함")
    assert(cap_se_spec.get("shape", &"") == &"cap" and int(cap_se_spec.get("rotation_step", -1)) == 1 and is_equal_approx(float(cap_se_spec.get("rotation_rad", 0.0)), deg_to_rad(60.0 - 90.0)), "남동 1방향 연결은 cap(k=1, 60°-90°)이어야 함")
    assert(straight_spec.get("shape", &"") == &"straight" and is_equal_approx(float(straight_spec.get("rotation_rad", 0.0)), deg_to_rad(-90.0)), "마주보는 2방향 연결은 straight 조각이어야 함")
    assert(sharp_spec.get("shape", &"") == &"curve_sharp", "60도 인접 2방향 연결은 curve_sharp 조각이어야 함")
    assert(wide_spec.get("shape", &"") == &"curve_wide", "120도 2방향 연결은 curve_wide 조각이어야 함")
    assert(hub_sym_spec.get("shape", &"") == &"hub" and bool(hub_sym_spec.get("is_symmetric_hub", false)) and int(hub_sym_spec.get("rotation_step", -1)) == 0, "짝수 3방향 Y 합류는 대칭 hub(k=0)여야 함")
    assert(hub_odd_spec.get("shape", &"") == &"hub" and bool(hub_odd_spec.get("is_symmetric_hub", false)) and int(hub_odd_spec.get("rotation_step", -1)) == 5, "홀수 3방향 Y 합류는 대칭 hub(k=5)여야 함")

    for shape_name: StringName in view_script.OVERLAY_SHAPES:
        var expected_path: String = "res://art/overlays/river_%s_v4_01.png" % String(shape_name)
        assert(auto_view.get_overlay_texture_path(&"river", shape_name) == expected_path, "강 오버레이 경로 불일치: " + expected_path)
        assert(auto_view.get_overlay_texture(&"river", shape_name) != null, "강 오버레이 텍스처 로드 실패: " + expected_path)
        for overlay_kind: StringName in [&"river", &"road"]:
            var seen_overlays: Dictionary = {}
            for oc: int in range(60):
                var overlay_key: StringName = auto_view.get_overlay_variant_key(overlay_kind, shape_name, Vector2i(oc, oc / 7))
                seen_overlays[overlay_key] = true
                assert(auto_view.get_overlay_texture(overlay_kind, overlay_key) != null, "강·도로 그림이 모두 불러와져야 함: %s_%s" % [overlay_kind, overlay_key])
            assert(seen_overlays.size() >= 3, "강·도로 모양마다 그림이 여러 장 섞여야 함")
    assert(auto_view.get_overlay_texture(&"river", &"missing_shape_xyz") == null, "미존재 오버레이 형태는 null로 안전 스킵되어야 함")
    assert(auto_view.get_overlay_texture(&"missing_kind_xyz", &"cap") == null, "미존재 오버레이 종류는 null로 안전 스킵되어야 함")

    var draw_layers: Array = view_script.get_tile_draw_layer_order()
    assert(draw_layers.find(&"modular_overlay") >= 0 and draw_layers.find(&"fog_overlay") > draw_layers.find(&"modular_overlay"), "Fog of War 오버레이는 강/도로 모듈형 오버레이 위에 그려져야 함")

    assert(custom_auto.set_tile_entity(Vector2i(0, 0), &"zombie", "좀비", "낮음"), "타일 엔티티 설정 실패")
    var exported_auto: Dictionary = custom_auto.export_tile_progress()
    var restored_auto = hex_script.new()
    assert(restored_auto.import_tile_progress(exported_auto), "has_road/entity 포함 tile_progress 복원 실패")
    assert(restored_auto.is_road_tile(Vector2i(0, 0)) and restored_auto.is_road_tile(Vector2i(1, 0)) and restored_auto.get_road_connection_mask(Vector2i(0, 0)) != 0, "복원 후 평지 도로 연결이 유지되어야 함")
    assert(str(restored_auto.get_tile_entity(Vector2i(0, 0)).get("label", "")) == "좀비", "복원 후 타일 엔티티(좀비) 정보가 유지되어야 함")

    # 적 턴 이동(advance_enemies_turn) 및 플레이어 타일 겹침(encounters) 확인
    var patrol_grid = hex_script.new()
    for q_p: int in range(-2, 3):
        for r_p: int in range(-2, 3):
            if hex_script.hex_distance(Vector2i.ZERO, Vector2i(q_p, r_p)) <= 2:
                patrol_grid.set_tile(Vector2i(q_p, r_p), &"plain", hex_script.VisibilityState.VISIBLE)
    patrol_grid.set_player_coord(Vector2i(0, 0), false)
    patrol_grid.set_tile_entity(Vector2i(2, 0), &"zombie", "좀비", "보통")
    var rep_t1: Dictionary = patrol_grid.advance_enemies_turn()
    assert((rep_t1.get("moved", []) as Array).size() == 1, "턴 1: 좀비가 1칸 이동해야 함")
    assert(patrol_grid.get_hostile_entity_at(Vector2i(2, 0)).is_empty() and str(patrol_grid.get_hostile_entity_at(Vector2i(1, 0)).get("type", "")) == "zombie", "턴 1: 좀비가 (2,0) → (1,0)으로 접근해야 함")
    assert((rep_t1.get("encounters", []) as Array).is_empty(), "턴 1: 아직 플레이어와 겹치지 않아야 함")

    var rep_t2: Dictionary = patrol_grid.advance_enemies_turn()
    assert((rep_t2.get("encounters", []) as Array).size() == 1, "턴 2: 좀비가 (0,0)으로 진입해 플레이어와 겹침(encounters)이 감지되어야 함")
    assert(str(patrol_grid.get_hostile_entity_at(Vector2i(0, 0)).get("type", "")) == "zombie", "턴 2: 좀비 좌표가 (0,0)이어야 함")

    # V2-02: 유닛별 이동력만큼만 예상 경로를 표시하고, 표시 경로와 실제 이동이 일치해야 함
    for path_case: Array in [
        [&"zombie", &"plain", false, 1], [&"raider", &"plain", false, 1], [&"infected_brute", &"plain", false, 1], [&"armored_stalker", &"plain", false, 1],
        [&"feral_dog", &"plain", false, 2], [&"feral_dog", &"forest", false, 1], [&"pack_alpha", &"forest", false, 2],
        [&"scavenger", &"plain", false, 2], [&"scavenger", &"forest", false, 1], [&"scavenger", &"forest", true, 2],
    ]:
        var step_grid = hex_script.new()
        for q_s: int in range(0, 5):
            step_grid.set_tile(Vector2i(q_s, 0), path_case[1], hex_script.VisibilityState.VISIBLE)
        if path_case[2]: # 출발 칸만 도로
            step_grid.set_tile(Vector2i(4, 0), &"plain", hex_script.VisibilityState.VISIBLE)
            step_grid.set_tile_road(Vector2i(4, 0), true)
        step_grid.set_tile_entity(Vector2i(4, 0), path_case[0])
        var step_view = view_script.new()
        step_view.set_grid(step_grid)
        var step_specs: Array = step_view.get_rendered_enemy_path_specs()
        assert(step_specs.size() == 1 and int(step_specs[0]["steps"]) == path_case[3], "예상 경로 칸 수 불일치: %s" % str(path_case))
        var shown_path: Array = step_specs[0]["path"]
        step_grid.advance_enemies_turn()
        assert(not step_grid.get_hostile_entity_at(shown_path[shown_path.size() - 1]).is_empty(), "표시 경로와 실제 도착 칸이 달라서는 안 됨: %s" % str(path_case))
        step_view.free()
    var cut_grid = hex_script.new()
    for q_c: int in range(0, 5):
        cut_grid.set_tile(Vector2i(q_c, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    cut_grid.set_tile_entity(Vector2i(4, 0), &"feral_dog")
    cut_grid.set_tile(Vector2i(2, 0), &"mountain", hex_script.VisibilityState.VISIBLE)
    assert(cut_grid.get_enemy_expected_path(Vector2i(4, 0)).size() == 2, "산에 막히면 1칸까지만 표시되어야 함")
    cut_grid.set_tile(Vector2i(2, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    cut_grid.set_tile_entity(Vector2i(3, 0), &"zombie")
    cut_grid.set_tile(Vector2i(1, 0), &"water", hex_script.VisibilityState.VISIBLE)
    cut_grid.set_tile(Vector2i(2, 0), &"water", hex_script.VisibilityState.VISIBLE)
    assert(cut_grid.get_enemy_expected_path(Vector2i(4, 0)).size() == 1, "점유된 칸 앞에서는 이동 표시가 없어야 함")

    # V2-10: 도로 연속 이동 1AP → 0AP → 1AP, 도로를 벗어나거나 하루가 지나면 초기화, 세이브 왕복
    gs.reset_state(false)
    var road_grid = hex_script.new(gs)
    road_grid.dynamic_expansion_enabled = false
    for q_r: int in range(0, 5):
        road_grid.set_tile(Vector2i(q_r, 0), &"plain", hex_script.VisibilityState.VISIBLE)
        road_grid.set_tile_road(Vector2i(q_r, 0), q_r <= 3)
    var ap_start: int = gs.current_ap
    assert(road_grid.try_move_to(Vector2i(1, 0), gs) and gs.current_ap == ap_start - 1 and road_grid.get_move_cost(Vector2i(2, 0)) == 0, "도로 1칸째는 1AP, 이어지는 칸은 0AP여야 함")
    var road_saved: Dictionary = JSON.parse_string(JSON.stringify(road_grid.export_tile_progress())) as Dictionary
    var road_restored = hex_script.new(gs)
    assert(road_restored.import_tile_progress(road_saved) and road_restored.get_move_cost(Vector2i(2, 0)) == 0, "연속 도로 보너스 세이브 왕복 실패")
    road_saved.erase("road_bonus_ready")
    assert(road_restored.import_tile_progress(road_saved) and road_restored.get_move_cost(Vector2i(2, 0)) == 1, "구버전 세이브는 보너스 없이 로드되어야 함")
    assert(road_grid.try_move_to(Vector2i(2, 0), gs) and gs.current_ap == ap_start - 1 and road_grid.get_move_cost(Vector2i(3, 0)) == 1, "2칸째는 0AP, 3칸째는 다시 1AP여야 함")
    assert(road_grid.try_move_to(Vector2i(3, 0), gs) and road_grid.get_move_cost(Vector2i(4, 0)) == 1, "도로가 끝나면 할인되지 않아야 함")
    road_grid.advance_enemies_turn()
    assert(road_grid.get_move_cost(Vector2i(2, 0)) == 1, "턴이 끝나면 연속 도로 보너스가 초기화되어야 함")
    print("[PASS] 유닛별 예상 경로 칸 수·차단 절단·표시/실제 이동 일치 및 도로 연속 이동 AP 보정 확인")

    # V2-16: 신규 지형 4종 규칙·시야 보정·텍스처, 생성 시 등장, 세이브 왕복
    var nt_grid = hex_script.new(gs)
    nt_grid.dynamic_expansion_enabled = false
    for nt: Array in [[&"marsh", 2, true, 1], [&"ruins", 2, true, 2], [&"farmland", 1, false, 3], [&"wasteland", 1, false, 2]]:
        nt_grid.set_tile(Vector2i(9, 0), nt[0], hex_script.VisibilityState.VISIBLE)
        assert(nt_grid.get_move_cost(Vector2i(9, 0)) == nt[1] and nt_grid.is_passable(Vector2i(9, 0)) == (nt[1] > 0) and nt_grid.is_cover_tile(Vector2i(9, 0)) == nt[2] and nt_grid.get_effective_vision_radius(Vector2i(9, 0)) == nt[3], "신규 지형 규칙 불일치: %s" % nt[0])
        assert(auto_view.get_tile_texture_path(nt[0]) == "" or auto_view.get_tile_texture(nt[0]) != null, "신규 지형 텍스처 로드 실패")
        var nt_back = hex_script.new()
        assert(nt_back.import_tile_progress(JSON.parse_string(JSON.stringify(nt_grid.export_tile_progress()))) and nt_back.get_terrain(Vector2i(9, 0)) == nt[0], "신규 지형 세이브 왕복 실패")
    assert(ForagingSystem.new(nt_grid, gs).is_terrain_forageable(&"plain") and not ForagingSystem.new(nt_grid, gs).is_terrain_forageable(&"wasteland"), "황무지에서는 채집할 수 없어야 함")
    # 예전 저장의 절벽은 황무지로 이어진다
    var old_cliff: Dictionary = JSON.parse_string(JSON.stringify(nt_grid.export_tile_progress()))
    old_cliff["tiles"]["9,0"]["terrain"] = "cliff"
    var old_cliff_grid = hex_script.new()
    assert(old_cliff_grid.import_tile_progress(old_cliff) and old_cliff_grid.get_terrain(Vector2i(9, 0)) == &"wasteland" and old_cliff_grid.is_passable(Vector2i(9, 0)), "예전 저장의 절벽은 황무지가 되어야 함")
    # 언덕과 산은 옆 땅에 맞춘 그림을 쓴다: 황무지에 닿거나 닿은 언덕과 이어지면 흙빛
    var tone_grid = hex_script.new(gs)
    tone_grid.dynamic_expansion_enabled = false
    for tone: Array in [[Vector2i(0, 0), &"wasteland"], [Vector2i(1, 0), &"hill"], [Vector2i(2, 0), &"mountain"], [Vector2i(3, 0), &"hill"], [Vector2i(4, 0), &"plain"]]:
        tone_grid.set_tile(tone[0], tone[1], hex_script.VisibilityState.VISIBLE)
    var tone_view = view_script.new()
    tone_view.grid = tone_grid
    assert(String(tone_view.get_tile_variant_key(&"hill", Vector2i(1, 0))).begins_with("hill_dry_v4_") and String(tone_view.get_tile_variant_key(&"mountain", Vector2i(2, 0))).begins_with("mountain_dry_v4_"), "황무지 쪽 언덕과 산은 흙빛이어야 함")
    assert(String(tone_view.get_tile_variant_key(&"hill", Vector2i(3, 0))).begins_with("hill_v4_"), "초원 쪽 언덕은 풀빛이어야 함")
    tone_view.free()
    var nt_seen: Dictionary = {}
    for nt_seed: int in range(20):
        nt_grid.generate_demo_map(4, nt_seed)
        for nt_c: Vector2i in nt_grid.get_all_coords():
            nt_seen[nt_grid.get_terrain(nt_c)] = true
    assert(nt_seen.has(&"marsh") and nt_seen.has(&"ruins") and nt_seen.has(&"farmland") and nt_seen.has(&"wasteland") and not nt_seen.has(&"cliff"), "신규 지형이 맵 생성에 등장해야 함")
    var lake_view = view_script.new()
    lake_view.grid = nt_grid
    for lake_c: Vector2i in [Vector2i(20, 0), Vector2i(21, 0)]:
        nt_grid.set_tile(lake_c, &"lake", hex_script.VisibilityState.VISIBLE)
    assert(lake_view.get_tile_texture(&"lake_open") != null and lake_view._get_lake_neighbor_mask(Vector2i(20, 0)) == 1 and lake_view._get_lake_neighbor_mask(Vector2i(21, 0)) == 8, "이어진 호수는 맞닿은 변만 물로 이어져야 함")
    lake_view.free()
    print("[PASS] 신규 지형 4종(습지·폐허·농지·황무지) 규칙·시야·생성·세이브 확인")

    # V2-17: 흔적을 따라온 적 — 거리 2~3칸·시야 밖(또는 숲/폐허/도로)·상한 준수, 1칸 접근과 동일 칸 진입
    for ns_seed: int in range(30):
        var ns_grid = hex_script.new(gs)
        ns_grid.generate_demo_map(4, ns_seed)
        for ns_e: Dictionary in ns_grid.get_hostile_entities():
            ns_grid.clear_tile_entity(ns_e["coord"])
        var ns_hit: Dictionary = ns_grid.spawn_approacher(Vector2i.ZERO, 1, 6, ns_seed)
        if ns_hit.is_empty():
            continue
        var ns_c: Vector2i = ns_hit["coord"]
        var ns_d: int = hex_script.hex_distance(Vector2i.ZERO, ns_c)
        assert(ns_d >= 2 and ns_d <= 3 and ns_grid.is_passable(ns_c), "접근 스폰은 2~3칸 거리의 통행 가능 칸이어야 함")
        assert(ns_grid.get_visibility(ns_c) != hex_script.VisibilityState.VISIBLE or [&"forest", &"ruins"].has(ns_grid.get_terrain(ns_c)) or ns_grid.is_road_tile(ns_c), "보이는 칸에는 숲·폐허·도로에만 스폰되어야 함")
        var ns_next: Vector2i = ns_grid.approach_player(ns_c, 1)
        assert(hex_script.hex_distance(ns_c, ns_next) == 1 and not ns_grid.get_hostile_entity_at(ns_next).is_empty() and ns_grid.get_hostile_entity_at(ns_c).is_empty() and ns_grid.noise_alert["enemy"] == ns_next, "방어 태세 후 적은 정확히 1칸 다가와야 함")
        var ns_end: Vector2i = ns_grid.approach_player(ns_next, 99)
        var ns_stuck: bool = ns_grid.is_stuck_in_marsh(ns_end, ns_grid.get_hostile_entity_at(ns_end)) # v2.5: 좀비는 가는 길에 늪에 빠지면 멈춘다
        assert((ns_end == Vector2i.ZERO or ns_stuck) and not ns_grid.get_hostile_entity_at(ns_end).is_empty(), "발각 시 적이 플레이어 칸까지 들어와야 함")
    var cap_grid = hex_script.new(gs)
    for q_cap: int in range(-3, 4):
        for r_cap: int in range(-3, 4):
            cap_grid.set_tile(Vector2i(q_cap, r_cap), &"plain", hex_script.VisibilityState.EXPLORED)
    for cap_c: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 2), Vector2i(0, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, -1), Vector2i(-3, 1), Vector2i(-1, 3), Vector2i(1, -3), Vector2i(-2, 3), Vector2i(2, -3)].slice(0, hex_script.get_enemy_cap(1, 6)):
        cap_grid.set_tile_entity(cap_c, &"zombie", "좀비")
    var cap_hit: Dictionary = cap_grid.spawn_approacher(Vector2i.ZERO, 1, 6)
    assert(cap_grid.get_hostile_entities().size() == hex_script.get_enemy_cap(1, 6) and not bool(cap_hit["is_new"]) and cap_hit["coord"] == Vector2i(0, 2), "상한에서는 새로 만들지 않고 가장 가까운 기존 적이 접근해야 함")
    cap_grid.advance_enemies_turn()
    assert(cap_grid.noise_alert.is_empty() and not cap_grid.export_tile_progress().has("noise_alert"), "다가오는 적 표시는 턴 종료 시 사라지고 저장되지 않아야 함")
    print("[PASS] 흔적을 따라온 적 거리·은폐·상한·1칸 접근·동일 칸 진입 확인")

    # 캠프파이어 타일 설치·직렬화 및 일차·흔적 기반 동적 적 스폰 확인
    assert(patrol_grid.set_tile_campfire(Vector2i(0, 0), true) and patrol_grid.has_tile_campfire(Vector2i(0, 0)), "캠프파이어 타일 설정/조회 실패")
    var cf_exported: Dictionary = patrol_grid.export_tile_progress()
    var cf_restored = hex_script.new()
    assert(cf_restored.import_tile_progress(cf_exported) and cf_restored.has_tile_campfire(Vector2i(0, 0)), "캠프파이어 타일 직렬화(export/import) 복원 실패")

    var dyn_grid = hex_script.new()
    dyn_grid.generate_demo_map(4, 3030)
    dyn_grid.set_player_coord(Vector2i.ZERO, false)
    for ent_d: Dictionary in dyn_grid.get_hostile_entities():
        dyn_grid.clear_tile_entity(ent_d.get("coord", Vector2i.ZERO))
    assert(dyn_grid.get_hostile_entities().is_empty(), "동적 스폰 사전 정리 실패")
    var spawned_d1: Array[Dictionary] = dyn_grid.spawn_dynamic_enemies_for_day(1, 0, 1)
    assert(spawned_d1.size() == 6 and dyn_grid.get_hostile_entities().size() == 6, "Day 1 빈 맵에서 6체가 동적 스폰되어야 함")
    for sp_item: Dictionary in spawned_d1:
        var sp_coord: Vector2i = sp_item.get("coord", Vector2i.ZERO)
        var sp_dist: int = hex_script.hex_distance(Vector2i.ZERO, sp_coord)
        assert(sp_dist >= 2 and sp_dist <= 4, "동적 스폰 적은 플레이어 거리 2~4 범위에 배치되어야 함: " + str(sp_coord))
    for cap_seq: int in range(2, 12):
        dyn_grid.spawn_dynamic_enemies_for_day(1, 0, cap_seq)
    var day1_cap: int = hex_script.get_enemy_cap(1, 0)
    assert(dyn_grid.get_hostile_count() == day1_cap and dyn_grid.spawn_dynamic_enemies_for_day(1, 0, 12).is_empty(), "목표 상한(%d체) 도달 시 추가 스폰되지 않아야 함" % day1_cap)
    var spawned_d4: Array[Dictionary] = dyn_grid.spawn_dynamic_enemies_for_day(4, 6, 3)
    assert(spawned_d4.size() >= 1 and dyn_grid.get_hostile_count() > day1_cap, "Day 4 + 많은 흔적 시 목표 상한이 올라 추가 스폰되어야 함")

    auto_view.free()
    ux_view.free()
    hud.free()
    map_view.free()
    gs.free()
    print("[PASS] 지형·위험도·Fog·동적 확장·POI·고갈·방문 타일·강물 인접 요약 및 HexMapView·HUD 연동 확인")
    print("[PASS] 자유 드래그 패닝·center_on_player()·2단계 탭·타일 인스펙터/[이동]/[내 위치] 확인")
    print("[PASS] v0.3.4 연속 강/도로 5종 모듈형 오버레이 분류·사선 해치 제거·타일 엔티티 직렬화 확인")
    print("[PASS] 적 턴 이동(advance_enemies_turn) 및 플레이어 겹침 조우 판정 확인")
    # 지형 뭉치기: 이웃 칸이 같은 지형인 비율이 구버전 방식보다 뚜렷이 높고, 저장·로드와 구버전 세이브에서 생성 방식이 유지된다
    var same_rate: Dictionary = {}
    for is_clustered: bool in [true, false]:
        var same_count: int = 0
        var pair_count: int = 0
        for patch_seed: int in range(1, 9):
            var patch_grid = hex_script.new()
            patch_grid.map_seed = patch_seed * 7919
            patch_grid.is_terrain_clustered = is_clustered
            patch_grid.expand_around(Vector2i.ZERO, 9)
            for pc: Vector2i in patch_grid.get_all_coords():
                for nb: Vector2i in hex_script.get_neighbors(pc):
                    if patch_grid.has_tile(nb):
                        pair_count += 1
                        same_count += 1 if patch_grid.get_terrain(nb) == patch_grid.get_terrain(pc) else 0
        same_rate[is_clustered] = float(same_count) / float(pair_count)
    assert(same_rate[true] > same_rate[false] + 0.15, "같은 지형이 뭉쳐야 함: %s" % same_rate)
    var layout_grid = hex_script.new()
    layout_grid.generate_demo_map(3, 2026)
    var layout_json: Dictionary = JSON.parse_string(JSON.stringify(layout_grid.export_tile_progress())) as Dictionary
    var layout_loaded = hex_script.new()
    assert(layout_loaded.import_tile_progress(layout_json) and layout_loaded.is_terrain_clustered, "뭉친 맵은 불러와도 같은 방식으로 넓어져야 함")
    layout_json.erase("terrain_clustered")
    assert(layout_loaded.import_tile_progress(layout_json) and not layout_loaded.is_terrain_clustered, "구버전 세이브는 예전 방식으로 넓어져야 함")

    # 이동할 수 있는 옆 칸만 주황색 테두리로 표시하고, 채집 표시는 지도에 그리지 않는다
    var move_view = view_script.new()
    var move_grid = hex_script.new()
    for move_q: int in range(0, 3):
        move_grid.set_tile(Vector2i(move_q, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    var move_state = load("res://scripts/core/game_state.gd").new()
    move_state.reset_state(false)
    move_view.set_game_state(move_state)
    move_view.set_grid(move_grid)
    var move_spec: Dictionary = move_view.get_tile_visual_spec(Vector2i(1, 0))
    assert(move_spec["border_role"] == &"movable" and move_spec["border_color"] == view_script.COLOR_BORDER_MOVABLE and not move_spec.has("show_forage_marker"), "이동할 수 있는 옆 칸은 주황색 테두리여야 함")
    assert(move_view.get_tile_visual_spec(Vector2i(2, 0))["border_role"] != &"movable" and move_view.get_tile_visual_spec(Vector2i(0, 0))["border_role"] != &"movable", "떨어진 칸과 현재 칸은 이동 표시가 없어야 함")
    var range_edges: Array = move_view.get_move_range_edges()
    var shared_mid: Vector2 = hex_script.axial_to_pixel(Vector2i(1, 0), move_view.hex_size) * 0.5
    assert(range_edges.size() == 14 and range_edges.all(func(e: PackedVector2Array) -> bool: return ((e[0] + e[1]) * 0.5).distance_to(shared_mid) > 1.0), "이동 범위는 바깥 변만 강조하고 칸 사이의 변은 그리지 않아야 함")
    # AP로 갈 수 있는 범위: 비용 합계, 도로 보너스, 멈춰야 하는 칸, 도중에 적이 보이면 정지
    var reach_grid = hex_script.new()
    for rq: int in range(0, 9):
        reach_grid.set_tile(Vector2i(rq, 0), &"plain", hex_script.VisibilityState.VISIBLE)
    move_state.current_ap = 4
    reach_grid.set_game_state(move_state)
    var reach: Dictionary = reach_grid.get_move_range(move_state)
    assert(reach.size() == 4 and reach[Vector2i(4, 0)]["cost"] == 4 and (reach[Vector2i(3, 0)]["path"] as Array).size() == 3, "평지에서는 AP만큼의 칸까지 갈 수 있어야 함")
    reach_grid.set_tile(Vector2i(2, 0), &"forest", hex_script.VisibilityState.VISIBLE)
    reach = reach_grid.get_move_range(move_state)
    assert(reach.size() == 3 and reach[Vector2i(2, 0)]["cost"] == 3 and reach_grid.get_tile_summary(Vector2i(3, 0), move_state)["move_cost"] == 4, "숲은 2AP로 더해져야 함")
    reach_grid.set_tile_event(Vector2i(2, 0), &"supply_cache")
    assert(reach_grid.get_move_range(move_state).keys() == [Vector2i(1, 0), Vector2i(2, 0)], "이벤트 칸은 도착지일 뿐 지나가지 않아야 함")
    reach_grid.set_tile(Vector2i(2, 0), &"mountain", hex_script.VisibilityState.VISIBLE)
    assert(reach_grid.get_move_range(move_state).size() == 1 and not reach_grid.get_tile_summary(Vector2i(3, 0), move_state)["can_move"], "산은 지나갈 수 없어야 함")
    for rq: int in range(0, 9):
        reach_grid.set_tile(Vector2i(rq, 0), &"plain", hex_script.VisibilityState.VISIBLE)
        reach_grid.set_tile_road(Vector2i(rq, 0), true)
    reach = reach_grid.get_move_range(move_state)
    assert(reach.size() == 8 and reach[Vector2i(2, 0)]["cost"] == 1 and reach[Vector2i(8, 0)]["cost"] == 4, "이어진 도로는 두 번째 칸마다 0AP여야 함: %s" % [reach])
    reach_grid.dynamic_expansion_enabled = false
    move_view.set_grid(reach_grid)
    move_view.handle_tile_tap(Vector2i(8, 0))
    assert(reach_grid.player_coord == Vector2i.ZERO and move_view.handle_tile_tap(Vector2i(8, 0))["moved"] and reach_grid.player_coord == Vector2i(8, 0) and move_state.current_ap == 0, "두 번 누르면 표시된 AP만 쓰고 끝까지 걸어야 함")
    # 안개 속에 있던 적이 보이면 남은 AP를 쓰지 않고 멈춘다
    move_state.current_ap = 4
    reach_grid.player_coord = Vector2i.ZERO
    reach_grid.road_bonus_ready = false
    for rq: int in range(0, 9):
        reach_grid.set_tile_road(Vector2i(rq, 0), false)
    reach_grid.set_tile_entity(Vector2i(5, 0), &"zombie", "좀비", "낮음")
    reach_grid.update_visibility()
    var stops: Array[StringName] = []
    move_view.walk_stopped.connect(func(reason: StringName) -> void: stops.append(reason))
    move_view._selected_coord = Vector2i(4, 0)
    move_view._has_selected_coord = true
    var sight: int = reach_grid.get_effective_vision_radius()
    assert(move_view.try_move_to_selected() and stops == [&"enemy"], "새 적이 보이면 멈춰야 함")
    assert(reach_grid.player_coord.x < 4 and move_state.current_ap == 4 - reach_grid.player_coord.x, "멈추면 남은 AP가 그대로여야 함 (시야 %d)" % sight)
    # 여러 칸을 가면 말은 연출 한 번 안에서 칸마다 뛰며, 한 칸씩 누를 때보다 빠르다
    reach_grid.set_tile_entity_members(Vector2i(5, 0), [] as Array[Dictionary])
    reach_grid.player_coord = Vector2i.ZERO
    move_state.current_ap = 4
    move_view.motion_enabled = true
    var motion_count: Array[int] = [0]
    move_view.motion_started.connect(func() -> void: motion_count[0] += 1)
    move_view._selected_coord = Vector2i(4, 0)
    assert(move_view.try_move_to_selected() and motion_count[0] == 1 and move_view._motion._pieces.size() == 1, "먼 이동은 연출 한 번이어야 함")
    var far_piece: Dictionary = move_view._motion._pieces[0]
    var far_motion = move_view._motion
    assert(far_piece["path"].size() == 5 and far_piece["to"] == Vector2i(4, 0) and far_piece["sec"] < 4.0 * (far_motion.PLAYER_MOVE_SEC + far_motion.LAND_SEC), "칸마다 뛰되 한 칸 이동을 이어 붙인 것보다 빨라야 함")
    for hop_i: int in range(1, 4):
        far_piece["t"] = hop_i * (far_motion.WALK_HOP_SEC + far_motion.WALK_LAND_SEC)
        far_motion._place_piece(far_piece)
        assert(far_piece["root"].position.is_equal_approx(move_view.coord_to_pixel(Vector2i(hop_i, 0))) and is_zero_approx(far_piece["lift"].position.y), "%d번째 칸을 밟아야 함" % hop_i)
    move_view.free()

    # 적의 이동 칸 수: 좀비는 언제나 1칸, 사람은 길이 좋을 때만 2칸, 개는 2칸. 붉은 예상 경로도 같다
    for speed_row: Array in [[&"zombie", 1, 1, 1], [&"infected_brute", 1, 1, 1], [&"armored_stalker", 1, 1, 1], [&"raider", 1, 1, 2], [&"scavenger", 1, 2, 2], [&"feral_dog", 2, 2, 2], [&"pack_alpha", 2, 2, 2]]:
        for ground: int in range(3): # 폐허, 평지, 도로
            var speed_grid = hex_script.new()
            for sq: int in range(0, 9):
                speed_grid.set_tile(Vector2i(sq, 0), &"ruins" if ground == 0 else &"plain", hex_script.VisibilityState.VISIBLE)
                speed_grid.set_tile_road(Vector2i(sq, 0), ground == 2)
            speed_grid.set_tile_entity(Vector2i(4, 0), speed_row[0], "적", "낮음")
            speed_grid.set_entity_target(Vector2i(4, 0), Vector2i.ZERO)
            var shown: Array = speed_grid.get_enemy_expected_path(Vector2i(4, 0))
            assert(shown.size() - 1 == speed_row[ground + 1] and speed_grid.advance_enemies_turn()["moved"][0]["to"] == shown[-1], "%s의 이동 칸 수 불일치 (지면 %d): %s" % [speed_row[0], ground, shown])
    # 들개는 숲이나 습지에 들어가거나 거기서 나올 때 1칸만 움직인다. 두 번째 칸이 숲이면 2칸 그대로다
    for dog_row: Array in [[4, &"forest", 1], [3, &"forest", 1], [3, &"marsh", 1], [2, &"forest", 2]]:
        var dog_grid = hex_script.new()
        for dq: int in range(0, 9):
            dog_grid.set_tile(Vector2i(dq, 0), dog_row[1] if dq == dog_row[0] else &"plain", hex_script.VisibilityState.VISIBLE)
        dog_grid.set_tile_entity(Vector2i(4, 0), &"feral_dog", "들개", "보통")
        dog_grid.set_entity_target(Vector2i(4, 0), Vector2i.ZERO)
        var dog_path: Array = dog_grid.get_enemy_expected_path(Vector2i(4, 0))
        assert(dog_path.size() - 1 == dog_row[2] and dog_grid.advance_enemies_turn()["moved"][0]["to"] == dog_path[-1], "들개의 이동 칸 수 불일치: %s %s" % [dog_row, dog_path])
    move_state.free()

    # V2-16) 강·도로: 시드별 길이·폐곡선·연결, 확장/세이브 일관성, 구버전 맵 보존, 안개 구분, 조각 중복 없음
    var bridge_count: int = 0
    for path_seed: int in [2026, 7, 99, 1234, 31]:
        var pg = hex_script.new()
        pg.generate_demo_map(3, path_seed)
        assert(pg.get_road_connection_mask(Vector2i.ZERO) != 0, "시작 칸에서 도로가 이어져야 함")
        var path_json: Dictionary = JSON.parse_string(JSON.stringify(pg.export_tile_progress())) as Dictionary
        pg.expand_around(Vector2i.ZERO, 14)
        assert(not pg.has_river_closed_loop(), "강은 폐곡선을 만들면 안 됨 (시드 %d)" % path_seed)
        var pg_loaded = hex_script.new()
        assert(pg_loaded.import_tile_progress(path_json), "강·도로 계획 세이브 로드 실패")
        pg_loaded.expand_around(Vector2i.ZERO, 14)
        path_json.erase("path_plans")
        var pg_old = hex_script.new()
        assert(pg_old.import_tile_progress(path_json), "구버전 세이브 로드 실패")
        var old_terrain: Dictionary = {}
        for pc: Vector2i in pg_old.get_all_coords():
            old_terrain[pc] = [pg_old.get_terrain(pc), pg_old.is_road_tile(pc)]
        pg_old.expand_around(Vector2i.ZERO, 14)
        assert(not pg_old.has_river_closed_loop(), "구버전 맵 확장도 강 폐곡선이 없어야 함")
        for pc: Vector2i in old_terrain:
            assert([pg_old.get_terrain(pc), pg_old.is_road_tile(pc)] == old_terrain[pc], "구버전 맵의 기존 타일은 바뀌면 안 됨")
        for pc: Vector2i in pg.get_all_coords():
            assert(pg.get_terrain(pc) == pg_loaded.get_terrain(pc) and pg.is_road_tile(pc) == pg_loaded.is_road_tile(pc), "저장 후 이어서 확장해도 같은 강·도로가 나와야 함")
            if hex_script.hex_distance(Vector2i.ZERO, pc) > 8:
                continue
            if pg.get_terrain(pc) == &"river":
                assert(pg.get_river_chain_length_at(pc) >= hex_script.MIN_RIVER_LENGTH and pg.get_river_chain_length_at(pc) <= hex_script.MAX_RIVER_LENGTH + hex_script.RIVER_BRANCH_MAX and pg.get_river_connection_mask(pc) != 0, "강 길이는 5~15칸이고 지류는 4칸까지여야 함")
            assert(pg.is_bridge_tile(pc) == pg_loaded.is_bridge_tile(pc), "다리는 저장 후에도 같아야 함")
            if pg.is_bridge_tile(pc):
                bridge_count += 1
                var bridge_dir: int = pg.get_bridge_direction(pc)
                assert(bridge_dir >= 0 and pg.is_passable(pc) and pg.get_move_cost(pc) >= 0, "다리 칸은 걸어서 지날 수 있어야 함")
                for bridge_end: Vector2i in [pc + hex_script.AXIAL_DIRECTIONS[bridge_dir], pc - hex_script.AXIAL_DIRECTIONS[bridge_dir]]:
                    assert(pg.is_passable(bridge_end) and not hex_script.is_river_terrain(pg.get_terrain(bridge_end)), "다리 양 끝은 내릴 수 있는 땅이어야 함 (시드 %d)" % path_seed)
            if pg.is_road_tile(pc):
                var links: Array = pg.get_connected_directions(pc, &"road")
                assert(not links.is_empty(), "고립된 도로 칸이 없어야 함")
                for ld: int in links:
                    var lnb: Vector2i = pc + hex_script.AXIAL_DIRECTIONS[ld]
                    assert((pg.get_road_connection_mask(lnb) & (1 << posmod(ld + 3, 6))) != 0, "도로 연결은 양쪽 칸에서 같아야 함")
                    assert(links.size() > 1 or pg.get_connected_directions(lnb, &"road").size() > 1, "2칸짜리 도로 조각이 없어야 함")
    assert(bridge_count > 0, "갈라지는 강에는 다리가 있어야 함")
    var tri_grid = hex_script.new()
    for tc: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
        tri_grid.set_tile(tc, &"plain", hex_script.VisibilityState.VISIBLE)
        tri_grid.set_tile_road(tc, true)
    var tri_links: int = 0
    for tc: Vector2i in tri_grid.get_all_coords():
        tri_links += tri_grid.get_connected_directions(tc, &"road").size()
    assert(tri_links == 4, "맞닿은 세 도로는 두 변만 이어 삼각형을 만들지 않아야 함")
    assert(tri_grid.get_fog_connection_mask(Vector2i.ZERO, &"road") == 0, "발견한 이웃은 안개 연결이 아니어야 함")
    var fog_total: int = 0
    tri_grid._tiles[Vector2i(1, 0)]["visibility"] = hex_script.VisibilityState.UNEXPLORED
    for tc: Vector2i in [Vector2i(0, 0), Vector2i(0, 1)]:
        fog_total |= tri_grid.get_fog_connection_mask(tc, &"road")
    assert(fog_total != 0, "미발견 이웃으로 이어지는 도로는 안개 연결로 구분되어야 함")
    for piece_mask: int in range(1, 64):
        var bits: int = 0
        for b: int in range(6):
            bits += (piece_mask >> b) & 1
        var pieces: Array = view_script.get_overlay_pieces(piece_mask)
        var has_hub: bool = pieces.any(func(p: Dictionary) -> bool: return p["shape"] == &"hub")
        assert(pieces.size() == (1 if bits <= 2 or has_hub else bits - 1) and (not has_hub or bits >= 3), "마스크 %d: 조각이 겹치거나 hub가 잘못 쓰임" % piece_mask)
        for p: Dictionary in pieces:
            assert(is_zero_approx(fposmod(float(p["rotation_deg"]) + 90.0, 60.0)), "조각 회전은 -90° + 60°*k여야 함")
    print("[PASS] V2-16. 강·도로 생성·연결·안개 구분·구버전 세이브 확장 확인")
    # 특수 타일: 시드마다 연구소가 하나는 있고, 11종이 모두 나오며, 지형 규칙을 지킨다
    var seen_types: Dictionary = {}
    for special_seed: int in range(1, 9):
        var sg = hex_script.new()
        sg.generate_demo_map(3, special_seed * 7919)
        sg.expand_around(Vector2i.ZERO, 16)
        assert(sg.get_special_coords().any(func(c: Vector2i) -> bool: return sg.get_special_type(c) == &"research_lab"), "맵마다 연구소가 하나는 있어야 함 (시드 %d)" % special_seed)
        for c: Vector2i in sg.get_special_coords():
            var special_type: StringName = sg.get_special_type(c)
            seen_types[special_type] = true
            assert(sg.is_passable(c) and not sg.is_road_tile(c) and sg.get_special_tile(c)["special_category"] == SpecialTiles.TYPES[special_type]["category"], "특수 타일 배치 규칙 위반")
        var same = hex_script.new()
        same.generate_demo_map(3, special_seed * 7919)
        same.expand_around(Vector2i.ZERO, 16)
        assert(same.get_special_coords() == sg.get_special_coords(), "같은 시드는 특수 타일도 같아야 함")
    assert(seen_types.size() == SpecialTiles.ORDER.size(), "특수 타일 11종이 모두 나와야 함: %s" % [seen_types.keys()])
    # 발견은 한 번만 알리고 정신력은 바꾸지 않는다
    var find_gs = gs_script.new()
    for find: StringName in [&"hot_spring", &"hospital", &"contaminated_zone"]:
        find_gs.reset_state(false)
        find_gs.stress = 50
        var fg = hex_script.new(find_gs)
        for fc: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0)]:
            fg.set_tile(fc, &"plain", hex_script.VisibilityState.UNEXPLORED)
        fg.set_tile_poi(Vector2i(1, 0), find)
        fg.reveal_area(Vector2i.ZERO, 1)
        fg.reveal_area(Vector2i.ZERO, 1)
        assert(find_gs.stress == 50 and fg.take_discoveries().size() == 1, "%s 발견은 한 번만 알리고 정신력은 그대로여야 함" % find)
    find_gs.free()
    # 방향 힌트
    var hint_grid = hex_script.new()
    for hq: int in range(-6, 7):
        hint_grid.set_tile(Vector2i(hq, 0), &"plain", hex_script.VisibilityState.UNEXPLORED)
    assert(not hint_grid.get_direction_hint_to("military_base")["found"], "없는 시설은 찾지 못해야 함")
    hint_grid.set_tile_poi(Vector2i(5, 0), &"military_base")
    hint_grid.set_tile_poi(Vector2i(-6, 0), &"military_base")
    var hint: Dictionary = hint_grid.get_direction_hint_to("military_base")
    assert(hint["found"] and hint["coord"] == Vector2i(5, 0) and hint["distance"] == 5 and hint["direction"] == hex_script.get_direction_label(Vector2i.ZERO, Vector2i(5, 0)), "가까운 군부대의 방향과 거리가 맞아야 함")
    # 시설과 이벤트는 어울리는 지형에만 새로 놓이고, 이미 본 칸은 불러와도 그대로다
    var site_counts: Dictionary = {}
    for site_seed: int in [11, 222, 3333]:
        var site_grid = hex_script.new()
        site_grid.generate_demo_map(3, site_seed)
        site_grid.expand_around(Vector2i.ZERO, 20)
        for sc: Vector2i in site_grid.get_all_coords():
            var site: StringName = site_grid.get_poi_type(sc)
            var ground: StringName = site_grid.get_terrain(sc)
            site_counts[site] = int(site_counts.get(site, 0)) + 1
            assert(not hex_script.POI_TERRAINS.has(site) or (hex_script.POI_TERRAINS[site] as Array).has(ground), "%s 시설이 %s 지형에 놓임" % [site, ground])
            assert(ForagingSystem.is_event_fit_for_terrain(site_grid.get_active_event_id(sc), ground), "%s 이벤트가 %s 지형에 놓임" % [site_grid.get_active_event_id(sc), ground])
    for site: StringName in hex_script.POI_TERRAINS:
        assert(int(site_counts.get(site, 0)) > 0, "%s 시설이 하나도 없음" % site)
    var marsh_grid = hex_script.new()
    marsh_grid.set_tile(Vector2i.ZERO, &"plain", hex_script.VisibilityState.VISIBLE)
    marsh_grid.set_tile(Vector2i(1, 0), &"marsh", hex_script.VisibilityState.EXPLORED)
    marsh_grid.set_tile(Vector2i(2, 0), &"marsh", hex_script.VisibilityState.UNEXPLORED)
    for mc: Vector2i in [Vector2i(1, 0), Vector2i(2, 0)]:
        marsh_grid.set_tile_poi(mc, &"house")
    var marsh_back = hex_script.new()
    assert(marsh_back.import_tile_progress(JSON.parse_string(JSON.stringify(marsh_grid.export_tile_progress()))), "습지 세이브 불러오기 실패")
    assert(marsh_back.get_poi_type(Vector2i(1, 0)) == &"house" and marsh_back.get_poi_type(Vector2i(2, 0)).is_empty(), "이미 본 습지의 집은 남고, 못 본 습지의 집은 사라져야 함")
    # 시설과 이벤트는 드문드문 있고(100칸에 14~25개), 그래도 시작 지점 가까이에 들를 곳과 물이 있으며 연구소는 꼭 있다
    var spread_gs = load("res://scripts/core/game_state.gd").new()
    spread_gs.reset_state(false)
    spread_gs.day = 10
    var spread_tiles: int = 0
    var spread_sites: int = 0
    for spread_seed: int in range(6):
        var spread = hex_script.new(spread_gs)
        spread.dynamic_expansion_enabled = true
        spread.generate_demo_map(3, 3000 + spread_seed)
        spread.expand_around(Vector2i.ZERO, 11)
        var near_sites: int = 0
        var has_water: bool = false
        var has_lab: bool = false
        for sp: Vector2i in spread.get_all_coords():
            var site_count: int = int(not spread.get_active_event_id(sp).is_empty()) + int(not spread.get_poi_type(sp).is_empty())
            var is_near: bool = hex_script.hex_distance(Vector2i.ZERO, sp) <= 5
            spread_tiles += 1
            spread_sites += site_count
            near_sites += site_count if is_near else 0
            has_water = has_water or hex_script.hex_distance(Vector2i.ZERO, sp) <= 6 and spread.is_near_river(sp) and spread.is_passable(sp)
            has_lab = has_lab or spread.get_poi_type(sp) == &"lab"
        assert(near_sites >= 3 and has_water and has_lab, "시작 지점 둘레가 비어 있음: 시드 %d 들를 곳 %d 물 %s 연구소 %s" % [spread_seed, near_sites, has_water, has_lab])
    assert(spread_sites * 100 > spread_tiles * 14 and spread_sites * 100 < spread_tiles * 25, "시설·이벤트 밀도 오류: %d/%d" % [spread_sites, spread_tiles])
    spread_gs.free()
    # 시야 밖 다가오는 적 방향 기척(get_approaching_enemy_cues) 검증
    var cue_grid = hex_script.new()
    for dq: int in range(-5, 6):
        for dr: int in range(-5, 6):
            if hex_script.hex_distance(Vector2i.ZERO, Vector2i(dq, dr)) <= 5:
                cue_grid.set_tile(Vector2i(dq, dr), &"plain", hex_script.VisibilityState.EXPLORED)
    cue_grid.player_coord = Vector2i.ZERO
    cue_grid.update_visibility(2)
    cue_grid.set_tile_entity(Vector2i(1, 0), &"zombie", "좀비", "낮음") # 시야 안 -> 제외
    cue_grid.set_tile_entity(Vector2i(3, 0), &"zombie", "좀비", "낮음") # 시야 밖 거리 3 동쪽 -> 포함
    cue_grid.set_tile_entity(Vector2i(4, 0), &"zombie", "좀비", "낮음")
    cue_grid.set_entity_target(Vector2i(4, 0), Vector2i.ZERO) # 같은 동쪽 추적 중 -> 동쪽 count 합산(2)
    cue_grid.set_tile_entity(Vector2i(-5, 0), &"zombie", "좀비", "낮음") # 거리 5 -> 제외
    var cues: Array[Dictionary] = cue_grid.get_approaching_enemy_cues(4)
    var cue_coords: Array = cues.map(func(c: Dictionary) -> Vector2i: return c["coord"])
    assert(cues.size() == 2 and cue_coords.has(Vector2i(3, 0)) and cue_coords.has(Vector2i(4, 0)) and not cue_coords.has(Vector2i(1, 0)) and not cue_coords.has(Vector2i(-5, 0)), "시야 밖 접근 적 소리 파동 타일 불일치: %s" % [cues])
    # 캐릭터 상태별 외형 전환 경로 검증 (정상 / 배고픔·갈증 / 오염 / 저체온증 우선순위)
    var map_view_script = load("res://scripts/ui/hex_map_view.gd")
    var p_gs = load("res://scripts/core/game_state.gd").new()
    p_gs.body_temp = 36.5
    p_gs.infection = 0
    p_gs.hunger = 80
    p_gs.thirst = 80
    assert(map_view_script.get_player_piece_path(p_gs) == map_view_script.PLAYER_PIECE_PATH, "정상 상태는 기본 캐릭터 말이어야 함")
    p_gs.hunger = 25
    assert(map_view_script.get_player_piece_path(p_gs) == map_view_script.PLAYER_PIECE_HUNGRY_PATH, "배고픔 25 이하는 배고픔/갈증 외형이어야 함")
    p_gs.hunger = 80
    p_gs.thirst = 20
    assert(map_view_script.get_player_piece_path(p_gs) == map_view_script.PLAYER_PIECE_HUNGRY_PATH, "갈증 25 이하는 배고픔/갈증 외형이어야 함")
    p_gs.infection = 30
    assert(map_view_script.get_player_piece_path(p_gs) == map_view_script.PLAYER_PIECE_INFECTED_PATH, "감염 30 이상은 배고픔보다 우선해 오염 외형이어야 함")
    p_gs.body_temp = 35.0
    assert(map_view_script.get_player_piece_path(p_gs) == map_view_script.PLAYER_PIECE_COLD_PATH, "저체온 35.0 이하가 최우선 저체온증 외형이어야 함")
    p_gs.free()
    print("[PASS] 시설·이벤트 지형 적합성 확인: %s" % [site_counts])
    print("[PASS] 특수 타일 11종 배치·발견 정신력·방향 힌트 확인")
    print("[PASS] 캠프파이어 타일 직렬화 및 일차·흔적 기반 동적 적 스폰 확인")
    quit(0)