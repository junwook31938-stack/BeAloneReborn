extends SceneTree
# 한파 연출: 날짜로 정하는 네 단계, 불러온 직후의 모습, 눈발과 성에가 켜지고 꺼지는 때, 상단 온도 표시

const SETTINGS_PATH: String = "user://smoke_cold_look.cfg"
const HISTORY_PATH: String = "user://smoke_cold_look_history.json"
const ColdLook := preload("res://scripts/ui/cold_look.gd")

var _gs_script: GDScript = load("res://scripts/core/game_state.gd")


func _initialize() -> void:
	await process_frame
	_test_phases()
	_test_snow_cells()
	await _test_map_and_hud()
	for path: String in [SETTINGS_PATH, HISTORY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("[PASS] 한파 연출 테스트 전체 통과")
	quit(0)


func _test_phases() -> void:
	var gs: Node = _gs_script.new()
	gs.reset_state(false)
	for row: Array in [[&"easy", 4], [&"normal", 4], [&"hardcore", 4]]:
		gs.set_difficulty(row[0])
		var cold_starts: Array[int] = []
		for span: Array in CrisisSystem.get_three_act_spans(gs):
			if span[0] == CrisisSystem.COLD_WAVE:
				cold_starts.append(int(span[2]))
		var starts: Array[int] = []
		for day: int in range(1, gs.target_survival_days + 3):
			gs.day = day
			var expected: ColdLook.Phase = ColdLook.Phase.NONE
			for start: int in cold_starts:
				if day == start:
					starts.append(day)
				if day == start - 1:
					expected = ColdLook.Phase.EVE
				elif day >= start and day < start + row[1]:
					expected = ColdLook.Phase.ACTIVE
				elif day == start + row[1]:
					expected = ColdLook.Phase.THAW
			assert(ColdLook.get_phase(gs) == expected, "%s %d일차 한파 모습 불일치: %d (기대 %d)" % [row[0], day, ColdLook.get_phase(gs), expected])
			assert((ColdLook.get_phase(gs) == ColdLook.Phase.ACTIVE) == gs.is_cold_wave_active(), "눈 덮임은 한파 규칙이 적용되는 날과 같아야 함")
			var loaded: Node = _gs_script.new()
			assert(loaded.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false) and ColdLook.get_phase(loaded) == expected, "%d일차를 불러와도 같은 모습이어야 함" % day)
			loaded.free()
		assert(not starts.is_empty(), "한파가 한 번은 있어야 함")
	# 3막 파도형 곡선(안정기·적 성장 계단·7일 기상 예보) 검증
	gs.crisis_from_day = 0
	gs.set_difficulty(&"normal")
	gs.reset_state(false)
	assert(CrisisSystem.is_lull_active(gs, 19) and CrisisSystem.is_lull_active(gs, 22) and not CrisisSystem.is_lull_active(gs, 23), "보통 1막 봉우리 직후 19~22일은 안정기여야 함")
	assert(CrisisSystem.is_lull_active(gs, 36) and CrisisSystem.is_lull_active(gs, 39) and not CrisisSystem.is_lull_active(gs, 40), "보통 2막 봉우리 직후 36~39일은 안정기여야 함")
	assert(CrisisSystem.get_crisis(gs, 20).is_empty(), "1차 이완기(20일차)에는 불필요한 좀비 떼가 없어야 함")
	assert(is_equal_approx(gs.get_enemy_stat_multiplier("enemy_hp_pct", 10), 1.06) and is_equal_approx(gs.get_enemy_stat_multiplier("enemy_hp_pct", 25), 1.15) and is_equal_approx(gs.get_enemy_stat_multiplier("enemy_hp_pct", 45), 1.25), "보통 난이도 2막(25일)·3막(45일) 적 성장 계단 불일치")
	gs.day = 44
	var week_fc: Array[Dictionary] = CrisisSystem.get_week_forecast(gs, 44, 7)
	assert(week_fc.size() == 7 and week_fc[2]["kind"] == &"final_storm" and week_fc[6]["kind"] == &"sunrise", "7일 기상·위기 예보가 대폭풍과 50일 해돋이를 포함해야 함: %s" % [week_fc])
	# 최후의 대폭풍: 보통 46~49일차 계단식 기온(-12/-18/-24/-30), AP 체온하락 1.5배, 눈보라 시야 -1, 연료 유지, 복합 좀비 러시
	gs.crisis_from_day = 0
	gs.set_difficulty(&"normal")
	gs.reset_state(false)
	gs.outdoor_temp = 10.0
	var expected_storm_temps: Array[float] = [-12.0, -18.0, -24.0, -30.0]
	for i: int in range(4):
		gs.day = 46 + i
		assert(CrisisSystem.is_final_storm_active(gs, gs.day), "보통 %d일차는 최후의 대폭풍 기간이어야 함" % gs.day)
		assert(is_equal_approx(gs.get_outdoor_temp(), expected_storm_temps[i]), "대폭풍 %d밤차 기온 불일치: %.1f (기대 %.1f)" % [i + 1, gs.get_outdoor_temp(), expected_storm_temps[i]])
	gs.day = 46
	assert(is_equal_approx(gs.get_cold_ap_drop(), gs.get_balance("cold_ap_drop") * CrisisSystem.FINAL_STORM_AP_CHILL_MULT), "대폭풍 야외 AP 체온 하락은 1.5배여야 함")
	var storm_grid: HexGrid = HexGrid.new(gs)
	storm_grid.generate_demo_map(5, 2026)
	var storm_vision: int = storm_grid.get_effective_vision_radius(storm_grid.player_coord)
	gs.day = 10
	var normal_vision: int = storm_grid.get_effective_vision_radius(storm_grid.player_coord)
	assert(storm_vision == maxi(1, normal_vision - 1), "대폭풍 중 눈보라로 시야가 1칸 줄어야 함: %d vs %d" % [storm_vision, normal_vision])
	gs.day = 49
	var spawned_final: Array[Vector2i] = CrisisSystem.spawn_final_storm_horde(storm_grid, gs, 49)
	assert(spawned_final.size() >= 6, "최후의 밤(49일차) 복합 좀비 떼가 스폰되어야 함: %d" % spawned_final.size())
	gs.add_card({"id": "branch"}, true)
	var fuel_used: String = CrisisSystem.consume_storm_campfire_fuel(gs)
	assert(fuel_used == "branch", "대폭풍 모닥불 연료 투입은 나뭇가지를 소모해야 함")
	gs.set_difficulty(&"normal")
	gs.crisis_from_day = 20 # 위기가 없던 옛 저장에서 건너뛴 한파
	for day: int in [14, 15, 17]:
		gs.day = day
		assert(ColdLook.get_phase(gs) == ColdLook.Phase.NONE, "건너뛴 한파에는 눈이 오지 않아야 함")
	assert(ColdLook.get_phase(null) == ColdLook.Phase.NONE, "상태가 없으면 평소 모습이어야 함")
	# 한파 종료 다음 날 기온 15℃ 회복 및 세이브 왕복 확인
	gs.crisis_from_day = 0
	gs.set_difficulty(&"normal")
	gs.day = 18 # 한파 마지막 날(15~18)
	gs.outdoor_temp = 2.0
	gs.advance_day() # 19일차: 한파 종료
	assert(is_equal_approx(gs.outdoor_temp, CrisisSystem.COLD_RECOVERY_TEMP), "한파 종료 다음 날 기준 기온은 15℃로 회복돼야 함: %.1f" % gs.outdoor_temp)
	var saved_temp: Node = _gs_script.new()
	assert(saved_temp.from_save_dict(JSON.parse_string(JSON.stringify(gs.to_save_dict())), false) and is_equal_approx(saved_temp.outdoor_temp, CrisisSystem.COLD_RECOVERY_TEMP), "회복된 기온 15℃가 세이브 왕복 후에도 유지돼야 함")
	saved_temp.free()
	gs.free()
	print("[PASS] 한파 단계 계산과 저장 왕복")


## 눈은 타일 그림 속 나무와 바위에 맞춰져 있다. 타일 그림이 늘거나 줄면 눈 그림도 다시 받아야 한다.
func _test_snow_cells() -> void:
	var map: Node2D = load("res://scripts/ui/hex_map_view.gd").new()
	var used: Dictionary = {}
	for terrain: StringName in ColdLook.SNOW_CELLS:
		var count: int = map.get_tile_variant_count(terrain)
		assert(count == ColdLook.SNOW_CELLS[terrain].size(), "%s 타일 그림 %d장과 눈 그림의 수가 다름" % [terrain, count])
		for number: int in range(1, count + 1):
			used[ColdLook.get_snow_cell(StringName("%s_v4_%02d" % [terrain, number]))] = true
	map.free()
	assert(ColdLook.get_snow_cell(&"plain_v4_11") == -1 and ColdLook.get_snow_cell(&"plain") == -1 and ColdLook.get_snow_cell(&"lake_open_v4_01") == -1 and ColdLook.get_snow_cell(&"") == -1, "짝이 없는 그림에는 눈을 얹지 않아야 함")
	for cell: int in ColdLook.FIELD_SNOW_CELLS + ColdLook.SHORE_SNOW_CELLS:
		used[cell] = true
	var atlas: Image = (load(ColdLook.SNOW_ATLAS_PATH) as Texture2D).get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var cell_size: Vector2i = atlas.get_size() / ColdLook.SNOW_ATLAS_GRID
	for cell: int in used:
		var origin: Vector2i = Vector2i(cell % ColdLook.SNOW_ATLAS_GRID.x, cell / ColdLook.SNOW_ATLAS_GRID.x) * cell_size
		assert(cell >= 0 and not atlas.get_region(Rect2i(origin, cell_size)).is_invisible(), "눈 칸 %d이 비어 있음" % cell)
	print("[PASS] 타일 그림과 눈 그림의 짝")


func _test_map_and_hud() -> void:
	var gs: Node = _gs_script.new()
	gs.reset_state(false)
	gs.set_difficulty(&"normal")
	var map: Node2D = load("res://scripts/ui/hex_map_view.gd").new()
	map.auto_generate_demo_map = false
	var grid: HexGrid = HexGrid.new(gs)
	for q: int in range(-4, 5):
		for r: int in range(-4, 5):
			grid.set_tile(Vector2i(q, r), &"plain", 1)
	root.add_child(map)
	map.set_game_state(gs)
	map.set_grid(grid)
	var hud: Node = load("res://scripts/ui/survival_hud.gd").new()
	hud.auto_bind_sibling_map_view = false
	hud.auto_open_main_menu_on_ready = false
	hud._settings_path = SETTINGS_PATH
	hud._run_history_path = HISTORY_PATH
	hud.auto_save_enabled = false
	hud.set_game_state(gs)
	root.add_child(hud)
	hud._bind_hex_map_view(map)
	hud.motion_enabled = true
	hud.set_reduce_motion(false)

	await _show(gs, hud, map, 10)
	assert(map._cold_look == null and map.modulate == Color.WHITE and not hud._top_snow_icon.visible and hud._top_temp_label.text.contains("외기"), "평소에는 연출 노드도 푸른빛도 없어야 함")
	await _show(gs, hud, map, 14)
	var eve_flakes: int = map._cold_look.get_flake_count()
	assert(eve_flakes > 0 and map.modulate == Color.WHITE and map._snow_atlas == null and not hud._top_snow_icon.visible, "전날에는 눈발만 날려야 함")
	await _show(gs, hud, map, 15)
	assert(map._cold_look.get_flake_count() > eve_flakes and map.modulate != Color.WHITE and not map._cold_look.has_frost(), "한파에는 눈이 늘고 푸르러지며, 체온이 안전하면 성에가 없어야 함")
	assert(map._snow_atlas != null, "한파에는 눈이 쌓여야 함")
	assert(hud._top_snow_icon.visible and hud._top_temp_label.get_theme_color("font_color") == hud.COLOR_COLD_WAVE and hud._top_temp_label.text == "%.1f℃" % gs.get_outdoor_temp(), "상단 온도는 파란색과 눈송이여야 함")

	gs.set_body_temp(hud.CRITICAL_BODY_TEMP_LOW + 0.1)
	await process_frame
	assert(not map._cold_look.has_frost(), "위험 체온보다 높으면 성에가 없어야 함")
	gs.set_body_temp(hud.CRITICAL_BODY_TEMP_LOW)
	hud.refresh_from_state()
	await _wait_draw()
	assert(hud.get_vital_danger("body_temp") == 2 and map._cold_look.has_frost(), "상단 체온이 위험으로 바뀔 때 성에가 껴야 함")
	gs.set_body_temp(hud.CRITICAL_BODY_TEMP_HIGH)
	hud.refresh_from_state()
	await _wait_draw()
	assert(not map._cold_look.has_frost(), "고열에는 성에가 없어야 함")
	gs.set_body_temp(36.5)

	hud.set_reduce_motion(true)
	await _wait_draw()
	assert(map._cold_look.get_flake_count() == 0 and map.modulate != Color.WHITE, "연출을 줄이면 눈발만 멈추고 색은 남아야 함")
	hud.set_reduce_motion(false)
	await _show(gs, hud, map, 19)
	assert(map._cold_look.get_flake_count() == 0 and map.modulate == Color.WHITE and map._cold_phase == ColdLook.Phase.THAW and map._snow_atlas != null and not hud._top_snow_icon.visible, "끝난 다음 날에는 녹는 눈만 남아야 함")
	await _show(gs, hud, map, 20)
	assert(map._cold_phase == ColdLook.Phase.NONE and map._snow_atlas == null and map._cold_look.get_child_count() == 0, "그다음 날에는 모두 사라져야 함")
	for node: Node in [hud, map, gs]:
		node.free()
	print("[PASS] 지도와 상단 표시의 한파 연출")


func _show(gs: Node, hud: Node, map: Node2D, day: int) -> void:
	gs.day = day
	hud.refresh_from_state()
	map.queue_redraw()
	await _wait_draw()


func _wait_draw() -> void:
	await process_frame
	await process_frame
