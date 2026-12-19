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

    # 시각화 스펙: 이동 가능 / 통행 불가 사선 / 채집 마커 / 위험도 / Fog / 플레이어+선택 겹침 확인
    var spec_origin: Dictionary = map_view.get_tile_visual_spec(Vector2i(0, 0))
    assert(bool(spec_origin.get("is_player_tile", false)) and bool(spec_origin.get("is_selected", false)) and bool(spec_origin.get("show_forage_marker", false)), "원점 플레이어·선택·채집 스펙 불일치")

    var spec_hill: Dictionary = map_view.get_tile_visual_spec(Vector2i(1, 0))
    assert(spec_hill.get("border_role", &"") == &"movable" and spec_hill.get("risk_level", &"") == &"high" and bool(spec_hill.get("show_event_marker", false)) and spec_hill.get("label_text", "") == "H 2", "이동 가능 언덕 시각화 스펙 불일치")

    var spec_mtn: Dictionary = map_view.get_tile_visual_spec(Vector2i(0, 1))
    assert(spec_mtn.get("border_role", &"") == &"impassable" and bool(spec_mtn.get("show_impassable_hatch", false)) and not bool(spec_mtn.get("show_forage_marker", true)) and spec_mtn.get("label_text", "") == "M X", "통행 불가 산 시각화 스펙 불일치")

    var spec_fog: Dictionary = map_view.get_tile_visual_spec(Vector2i(3, 0))
    assert(spec_fog.get("label_text", "") == "?" and not bool(spec_fog.get("show_forage_marker", true)) and not bool(spec_fog.get("show_impassable_hatch", true)), "미탐사 Fog 시각화 스펙 불일치")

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

    # GDD [UI-01]: 이동 후 이전 타일 선택/호버 시 "이미 지나간 타일" 상태 및 HUD 요약 연동 확인
    gs.refill_ap(false)
    assert(grid.try_move_to(Vector2i(1, 0), gs), "AP 회복 후 인접 언덕 (1,0) 이동은 성공해야 함")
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

    hud.free()
    map_view.free()
    gs.free()
    print("[PASS] 지형·위험도·Fog·방문 타일·강물 인접 요약 및 HexMapView·HUD 연동 확인")
    quit(0)