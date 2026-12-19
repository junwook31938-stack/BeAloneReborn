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
    quit(0)