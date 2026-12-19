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

    quit(0)