extends SceneTree
# 동료(개와 사람): 합류, 먹이, 이탈, 전투 도움, 소음, 도주, 다툼, 생존자 그룹 엔딩, 저장과 번역

const SAVE_PATH: String = "user://smoke_companions.json"
const SETTINGS_PATH: String = "user://smoke_companions.cfg"
const JOIN_CHOICES: Dictionary = {&"dog_friend": [&"adopt", "dog"], &"stranger_hideout": [&"travel", "stranger"], &"rescued_family": [&"travel", "family"], &"letter_sender": [&"travel", "sender"], &"pilot_signal": [&"travel", "pilot"]}
const PEOPLE: Array[String] = ["stranger", "family", "pilot"]

var _gs_script: GDScript = load("res://scripts/core/game_state.gd")


func _initialize() -> void:
	await process_frame
	_test_join()
	_test_feeding()
	_test_save()
	_test_combat()
	_test_risks()
	_test_quarrel()
	await _test_camp_ending()
	await _test_combat_stage()
	for path: String in [SAVE_PATH, SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("[PASS] 동료 테스트 전체 통과")
	quit(0)


func _make_board() -> Dictionary:
	var gs = _gs_script.new()
	gs.reset_state(false)
	var map = load("res://scripts/ui/hex_map_view.gd").new()
	map.auto_generate_demo_map = false
	var grid = HexGrid.new(gs)
	for q: int in range(-6, 7):
		for r: int in range(-6, 7):
			grid.set_tile(Vector2i(q, r), &"plain", 1)
	root.add_child(map)
	map.set_game_state(gs)
	map.set_grid(grid)
	var hud = load("res://scripts/ui/survival_hud.gd").new()
	hud.auto_bind_sibling_map_view = false
	hud.auto_open_main_menu_on_ready = false
	hud._settings_path = SETTINGS_PATH
	hud._run_history_path = "user://smoke_companions_history.json"
	hud.motion_enabled = false
	hud.auto_save_enabled = false
	hud.set_game_state(gs)
	root.add_child(hud)
	hud._bind_hex_map_view(map)
	hud._ensure_foraging_system().set_seed(7)
	grid.set_player_coord(Vector2i.ZERO, true)
	return {"gs": gs, "map": map, "grid": grid, "hud": hud}


func _free_board(board: Dictionary) -> void:
	for key: String in ["hud", "map", "gs"]:
		board[key].free()


func _make_state(ids: Array, food: int = 0) -> Node:
	var gs: Node = _gs_script.new()
	gs.reset_state(false)
	for id: String in ids:
		assert(CompanionSystem.join(gs, id), "합류해야 함: %s" % id)
	for i: int in range(food):
		gs.add_card({"id": "canned_food"}, true)
	return gs


# 이벤트의 선택지로 합류하고, 이미 함께 있거나 자리가 없으면 그 선택지가 나오지 않는다
func _test_join() -> void:
	var board: Dictionary = _make_board()
	var gs = board["gs"]
	var hud = board["hud"]
	var forage = hud._foraging_system
	for id: String in ["canned_food", "canned_food", "bandage"]:
		gs.add_card({"id": id}, true)
	for event_id: StringName in JOIN_CHOICES:
		var choice: StringName = JOIN_CHOICES[event_id][0]
		var id: String = JOIN_CHOICES[event_id][1]
		var had: bool = CompanionSystem.count_people(gs) < CompanionSystem.MAX_PEOPLE or id == "dog"
		var offer: Dictionary = forage.roll_map_event_offer(Vector2i.ZERO, &"move", event_id)
		assert(offer["choices"].has(choice) == had, "자리가 있을 때만 권해야 함: %s" % event_id)
		if not had:
			continue
		gs.refill_ap()
		assert(hud.present_map_event(offer), "이벤트가 떠야 함: %s" % event_id)
		hud.trigger_resolve_map_event(choice)
		assert(CompanionSystem.get_members(gs).any(func(member: Dictionary) -> bool: return member["id"] == id), "합류해야 함: %s" % id)
		assert(not forage.roll_map_event_offer(Vector2i.ZERO, &"move", event_id)["choices"].has(choice), "이미 함께 있으면 다시 권하지 않아야 함: %s" % id)
		hud._hide_combat_popup()
		hud._clear_pending_map_event()
	assert(CompanionSystem.count_people(gs) == 3 and CompanionSystem.has_dog(gs), "사람 셋과 개가 모여야 함")
	assert(gs.count_cards_by_id("canned_food") == 0, "합류할 때 식량을 내야 함")
	assert(str(hud._build_day_popover()["sections"]).contains("수레꾼"), "날짜 창에 동료가 나와야 함")

	# 생존자 무리에서 데려오기: 신뢰도와 식량을 쓰고, 두 명까지만
	gs.companions = CompanionSystem.make_default()
	assert(not EndingSystem.build_offer(&"survivor_group", gs, Vector2i.ZERO)["choices"].has(&"recruit"), "신뢰도가 모자라면 권하지 않아야 함")
	gs.ending_progress["trust"] = 7
	for count: int in range(1, 3):
		gs.refill_ap()
		assert(bool(EndingSystem.build_offer(&"survivor_group", gs, Vector2i.ZERO)["choices"][&"recruit"]["disabled"]), "식량이 없으면 고를 수 없어야 함")
		gs.add_card({"id": "canned_food"}, true)
		assert(bool(EndingSystem.resolve(&"survivor_group", &"recruit", true, gs, forage, Vector2i.ZERO)["ok"]), "데려와야 함")
		assert(CompanionSystem.count_people(gs) == count and gs.ending_progress["trust"] == 7 - 2 * count and gs.count_cards_by_id("canned_food") == 0, "신뢰도와 식량을 내고 합류해야 함")
	assert(not EndingSystem.build_offer(&"survivor_group", gs, Vector2i.ZERO)["choices"].has(&"recruit"), "두 명을 데려온 뒤에는 권하지 않아야 함")
	_free_board(board)
	print("[PASS] 1. 이벤트로 합류·자리 제한·날짜 창")


# 개는 나흘, 사람은 사흘에 식량 하나. 사흘 이어서 거르면 떠난다
func _test_feeding() -> void:
	for row: Array in [["dog", 3], ["pilot", 4]]: # 합류한 날부터 12밤 동안 먹는 양
		var fed: Node = _make_state([row[0]], 10)
		for night: int in range(12):
			CompanionSystem.pass_night(fed, 1.0)
		assert(10 - fed.count_cards_by_id("canned_food") == row[1], "먹은 양 불일치: %s %d" % [row[0], 10 - fed.count_cards_by_id("canned_food")])
		fed.free()
	var gs: Node = _make_state(["dog", "stranger"])
	gs.add_card({"id": "raw_meat"}, true)
	gs.add_card({"id": "water_bottle"}, true)
	gs.add_card({"id": "polluted_water"}, true)
	var types: Array = []
	for night: int in range(5):
		types.append(CompanionSystem.pass_night(gs, 1.0).map(func(note: Dictionary) -> String: return "%s %s" % [note["type"], note.get("id", "")]))
	assert(types == [[], [], ["hungry stranger"], ["ate dog", "hungry stranger"], ["left stranger"]], "사람은 날고기를 먹지 않고, 개는 먹어야 함: %s" % [types])
	assert(gs.count_cards_by_id("water_bottle") == 1 and gs.count_cards_by_id("polluted_water") == 1 and gs.count_cards_by_id("raw_meat") == 0, "물은 먹이로 쓰지 않아야 함")
	gs.free()
	print("[PASS] 2. 먹이 주기·굶으면 이탈")


func _test_save() -> void:
	var gs: Node = _make_state(["dog", "family"])
	gs.companions["camp_left"] = 3
	assert(bool(gs.save_to_file(SAVE_PATH).get("ok", false)), "저장 실패")
	var saved: Dictionary = gs.companions.duplicate(true)
	gs.reset_state(false)
	assert(CompanionSystem.get_members(gs).is_empty(), "새 게임은 혼자 시작해야 함")
	assert(bool(gs.load_from_file(SAVE_PATH, false).get("ok", false)) and gs.companions == saved, "저장한 동료를 불러와야 함: %s" % [gs.companions])
	# 동료가 없던 때의 세이브
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	var holder: Dictionary = data if data.has("companions") else data["state"] if data.has("state") else data["game_state"]
	assert(holder.erase("companions"), "저장 파일에 동료가 있어야 함")
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	assert(bool(gs.load_from_file(SAVE_PATH, false).get("ok", false)) and gs.companions == CompanionSystem.make_default(), "옛 세이브는 동료 없이 열려야 함")
	for broken: Variant in [null, 3, {"members": 1}, {"members": [{"id": "ghost"}, 5, {"id": "dog"}, {"id": "dog", "fed": "x"}], "due": "none", "camp_left": -2}]:
		var fixed: Dictionary = CompanionSystem.normalize(broken)
		assert(fixed["members"].size() == (1 if broken is Dictionary and broken["members"] is Array else 0) and fixed["camp_left"] == 0 and fixed["due"] == "", "망가진 값은 버려야 함: %s" % [broken])
	var crowd: Array = CompanionSystem.KINDS.keys().map(func(id: String) -> Dictionary: return {"id": id})
	assert(CompanionSystem.normalize({"members": crowd})["members"].size() == 4, "불러올 때도 사람은 셋까지여야 함")
	gs.free()
	print("[PASS] 3. 저장·옛 세이브")


# 주사위 없이 내 공격 뒤에 때린다. 빗나가도 돕고, 다시 굴려도 또 때리지 않는다
func _test_combat() -> void:
	var enemy: Dictionary = {"id": "zombie", "name": "좀비", "hp": 30, "max_hp": 30, "attack": 0, "defense": 9, "agility": 1}
	for row: Array in [[[], 0], [["dog"], 2], [["dog", "family"], 4], [["dog"] + PEOPLE, 4]]:
		var gs: Node = _make_state(row[0])
		var combat = load("res://scripts/core/combat_session.gd").new({}, [enemy], gs, 5)
		combat.set_forced_rolls([1, 6, 1, 6]) # 내 공격은 빗나간다
		var events: Array = combat.execute_action(&"attack")["events"]
		var assists: Array = events.filter(func(event: Dictionary) -> bool: return event["action"] == &"assist")
		var total: int = 0
		for assist: Dictionary in assists:
			total += int(assist["damage"])
			assert(not assist.has("hit_die"), "동료는 주사위를 굴리지 않아야 함")
		assert(total == row[1] and int(combat.enemies[0]["hp"]) == 30 - total, "동료 피해 불일치: %s %d" % [row[0], total])
		if combat.can_reroll():
			assert((combat.execute_action(&"reroll")["events"] as Array).all(func(event: Dictionary) -> bool: return event["action"] != &"assist"), "다시 굴릴 때는 또 돕지 않아야 함")
		gs.free()
	# 동료가 마지막 적을 쓰러뜨리면 이긴다
	var state: Node = _make_state(["dog"])
	enemy["hp"] = 2
	var last = load("res://scripts/core/combat_session.gd").new({}, [enemy], state, 5)
	last.set_forced_rolls([1, 6])
	last.execute_action(&"attack")
	assert(last.outcome == &"victory" and not last.has_failed_roll(), "동료가 쓰러뜨려도 승리해야 함: %s" % last.outcome)
	state.free()
	print("[PASS] 4. 전투 자동 도움")


func _test_risks() -> void:
	var gs: Node = _make_state([])
	var forage: ForagingSystem = ForagingSystem.new(null, gs, 3)
	var alone: float = forage.get_accident_chance(&"move", &"", -1, gs)
	CompanionSystem.join(gs, "dog")
	assert(is_equal_approx(forage.get_accident_chance(&"move", &"", -1, gs), alone), "개는 소리를 내지 않아야 함")
	for id: String in PEOPLE:
		CompanionSystem.join(gs, id)
	assert(is_equal_approx(forage.get_accident_chance(&"move", &"", -1, gs), alone + 0.03), "사람마다 소리 낼 확률이 올라야 함")
	assert(CompanionSystem.lose_on_flee(gs, 0.24) == "pilot" and CompanionSystem.lose_on_flee(gs, 0.25).is_empty(), "도주할 때 25%로 한 명을 잃어야 함")
	gs.free()
	print("[PASS] 5. 소음과 도주의 위험")


func _test_quarrel() -> void:
	for choice: StringName in [&"risky", &"share", &"safe"]:
		var gs: Node = _make_state(["family", "pilot"], 3)
		gs.day = 9
		CompanionSystem.pass_night(gs, 0.9)
		assert(CompanionSystem.get_due_event(gs).is_empty(), "확률을 넘으면 다투지 않아야 함")
		CompanionSystem.pass_night(gs, 0.0)
		assert(CompanionSystem.get_due_event(gs) == CompanionSystem.EVENT_QUARREL, "둘 이상이면 다툴 수 있어야 함")
		var before: int = gs.count_cards_by_id("canned_food")
		var ev: Dictionary = CompanionSystem.resolve(CompanionSystem.EVENT_QUARREL, choice, false, gs, ForagingSystem.new(null, gs, 3), Vector2i.ZERO)
		assert(bool(ev["ok"]) and CompanionSystem.count_people(gs) == (1 if choice == &"risky" else 2), "말리다 실패했을 때만 한 명이 떠나야 함: %s" % choice)
		assert(before - gs.count_cards_by_id("canned_food") == (1 if choice == &"share" else 0), "나눠 줄 때만 식량을 내야 함")
		assert(int(ev["vital_deltas"]["stress"]) >= 0, "다툼은 정신력을 올리지 않아야 함")
		CompanionSystem.pass_night(gs, 0.0)
		assert(CompanionSystem.get_due_event(gs).is_empty(), "다툰 뒤 며칠은 조용해야 함")
		gs.free()
	print("[PASS] 6. 다툼 이벤트")


# 셋을 모으고, 정해진 날부터 식량을 내고, 셋을 지키며 버텨야 끝난다
func _test_camp_ending() -> void:
	for difficulty: StringName in CompanionSystem.CAMP_RULES:
		var board: Dictionary = _make_board()
		var gs = board["gs"]
		var hud = board["hud"]
		gs.set_difficulty(difficulty)
		var rule: Dictionary = CompanionSystem.CAMP_RULES[difficulty]
		var start: int = CompanionSystem.get_camp_start_day(gs)
		assert(start + int(rule["nights"]) < gs.target_survival_days, "생존 성공보다는 빨라야 뜻이 있음")
		for id: String in PEOPLE:
			CompanionSystem.join(gs, id)
		gs.day = start - 1
		CompanionSystem.pass_night(gs, 1.0)
		assert(CompanionSystem.get_due_event(gs).is_empty() and not CompanionSystem.can_offer_camp(gs), "정해진 날 전에는 시작할 수 없어야 함")
		gs.day = start
		gs.set_max_inventory_slots(40) if gs.has_method("set_max_inventory_slots") else null
		CompanionSystem.pass_night(gs, 1.0)
		assert(CompanionSystem.get_due_event(gs) == CompanionSystem.EVENT_CAMP, "셋이 모이고 날이 되면 물어야 함")
		assert(bool(CompanionSystem.build_offer(CompanionSystem.EVENT_CAMP, gs, Vector2i.ZERO)["choices"][&"found"]["disabled"]), "식량이 모자라면 고를 수 없어야 함")
		while gs.count_cards_by_id("canned_food") < int(rule["food"]):
			gs.inventory.append({"id": "canned_food"}) if "inventory" in gs else gs.add_card({"id": "canned_food"}, true)
		gs.refill_ap()
		assert(hud._try_story_event(Vector2i.ZERO, false), "그룹 이벤트가 떠야 함")
		await process_frame
		hud.trigger_resolve_map_event(&"found")
		assert(gs.count_cards_by_id("canned_food") == 0 and gs.companions["camp_left"] == rule["nights"], "식량을 내고 버티기 시작해야 함")
		hud._hide_combat_popup()

		# 한 명이라도 떠나면 처음부터
		var kept: Dictionary = gs.companions.duplicate(true)
		assert(CompanionSystem.leave(gs, "pilot") and gs.companions["camp_left"] == 0, "사람이 모자라면 버틴 날이 사라져야 함")
		gs.companions = kept
		for night: int in range(int(rule["nights"])):
			assert(not CompanionSystem.is_camp_done(gs) and EndingSystem.evaluate(gs, Vector2i.ZERO).is_empty(), "다 버티기 전에는 끝나지 않아야 함")
			for member: Dictionary in CompanionSystem.get_members(gs):
				member["fed"] = 1
			hud._pass_companion_night()
			hud._clear_pending_map_event()
		assert(CompanionSystem.is_camp_done(gs) and hud._try_story_event(Vector2i.ZERO, false) and gs.get_ending_id() == &"settlement", "다 버티면 엔딩이 나와야 함")
		assert(hud._popup_outcome_label.text.contains("생존자 그룹 결성"), "엔딩 창 제목 불일치: %s" % hud._popup_outcome_label.text)
		_free_board(board)

	# 화면에 나오는 글은 모두 번역된다
	var board: Dictionary = _make_board()
	var gs = board["gs"]
	var hud = board["hud"]
	for id: String in PEOPLE + (["dog"] as Array[String]):
		CompanionSystem.join(gs, id)
	var hangul: RegEx = RegEx.create_from_string("[가-힣]")
	for locale: String in ["en", "ja"]:
		hud.set_locale_code(locale)
		var texts: Array = [hud._format_companions(), hud._format_ending_progress(&"settlement"), hud._get_ending_title(&"settlement")]
		for key: String in _gs_script.I18N_TABLE["ko"]:
			if key.begins_with("ui.companion.") or key.begins_with("ui.ending.settlement"):
				texts.append(hud._tr(key))
				assert(str(hud._tr(key)).count("%") == str(_gs_script.I18N_TABLE["ko"][key]).count("%"), "자리표시 수 불일치: %s" % key)
		for event_id: StringName in CompanionSystem.EVENTS:
			var offer: Dictionary = CompanionSystem.build_offer(event_id, gs, Vector2i.ZERO)
			texts.append_array([offer["title"], offer["description"]])
			hud.present_map_event(offer)
			await process_frame
			for label: Node in hud._event_choice_box.find_children("*", "Label", true, false):
				texts.append(label.text)
			hud._clear_pending_map_event()
		for text: String in texts:
			assert(hangul.search(tr(text)) == null, "한국어가 남음(%s): %s" % [locale, tr(text)])
	# 동료 넷과 이야기 넷이 함께 있어도 날짜 창이 화면을 넘지 않는다
	gs.day = 36
	for next: String in ["dog_home", "backpack_owner", "letter_house", "pilot_signal"]:
		gs.event_story["threads"].append({"next": next, "coord": [9, 9], "day": 40})
	for locale: String in ["ko", "en", "ja"]:
		hud.set_locale_code(locale)
		hud.close_info_popover()
		assert(hud._format_story_threads().size() == 4 and hud.toggle_info_popover("status:day"), "날짜 창이 열려야 함")
		for i: int in range(4):
			await process_frame
		assert(Rect2(Vector2.ZERO, hud._root_control.size).encloses(hud._popover_panel.get_global_rect()), "날짜 창이 화면을 벗어남(%s): %s" % [locale, hud._popover_panel.get_global_rect()])
	hud.close_info_popover()
	hud.set_locale_code("ko")
	_free_board(board)
	print("[PASS] 7. 생존자 그룹 엔딩·번역")


# 전투 화면: 사람은 생존자 뒤에, 개는 앞에 서고, 누를 수 없고, 무대 밖이나 다른 칸을 덮지 않는다
func _test_combat_stage() -> void:
	var board: Dictionary = _make_board()
	var gs = board["gs"]
	var hud = board["hud"]
	for id: String in ["dog"] + PEOPLE:
		CompanionSystem.join(gs, id)
	for foe_count: int in [1, 8]:
		var foes: Array = []
		for i: int in range(foe_count):
			foes.append({"id": "zombie", "name": "좀비", "hp": 60, "max_hp": 60, "attack": 0, "defense": 1, "agility": 1})
		gs.refill_ap()
		hud.start_manual_combat(foes)
		for percent: int in [200, 150, 100, 50]:
			hud.set_ui_scale(percent)
			for frame: int in range(4):
				await process_frame
			var stage: Control = hud._combat_player_mini.get_parent()
			var arena: Rect2 = hud._combat_session_panel.find_child("CombatArenaPanel", true, false).get_global_rect()
			assert(hud._combat_companion_minis.keys() == ["dog"] + PEOPLE, "동료가 모두 서야 함")
			for id: String in hud._combat_companion_minis:
				var mini: Control = hud._combat_companion_minis[id]
				var where: String = "%s %d명 %d%%" % [id, foe_count, percent]
				var seen: Rect2 = _get_seen_rect(mini)
				assert(arena.encloses(seen), "동료가 무대 밖으로 나감: %s" % where)
				for other: Control in [hud._combat_dice_panel, hud._combat_targets_row, hud._combat_action_deck, hud._combat_hp_value_label]:
					assert(not seen.intersects(other.get_global_rect()), "동료가 다른 칸을 덮음: %s %s" % [where, other.name])
				assert(mini.mouse_filter == Control.MOUSE_FILTER_IGNORE and (mini.get_index() > hud._combat_player_mini.get_index()) == (id == "dog"), "동료는 누를 수 없고, 개만 생존자 앞에 있어야 함: %s" % where)
			assert(stage.get_child(-1) == hud._combat_companion_minis["dog"], "개가 맨 앞이어야 함")
		hud.set_ui_scale(200)
		await process_frame

		# 도울 때 살짝 나섰다가 제자리로 돌아온다
		hud.motion_enabled = true
		var spots: Array = hud._combat_companion_minis.values().map(func(mini: Control) -> Vector2: return mini.position)
		hud.execute_manual_combat_action(&"attack")
		var is_moved: bool = false
		for frame: int in range(400):
			await create_timer(0.01).timeout
			is_moved = is_moved or hud._combat_companion_minis["dog"].position.x > spots[0].x + 1.0
			if is_moved and not hud._combat_fx.has_running():
				break
		assert(is_moved and hud._combat_companion_minis.values().map(func(mini: Control) -> Vector2: return mini.position) == spots, "도운 동료는 움직였다가 제자리로 돌아와야 함")
		hud.motion_enabled = false
		hud._active_combat_session = null

	# 떠난 동료는 다음 전투에 서지 않는다
	CompanionSystem.leave(gs, "dog")
	hud.start_manual_combat([{"id": "zombie", "hp": 9, "max_hp": 9}])
	assert(hud._combat_companion_minis.keys() == PEOPLE and hud._combat_player_mini.get_parent().get_child(-1) == hud._combat_player_mini, "떠난 동료는 없고 생존자가 맨 앞이어야 함")
	hud._active_combat_session = null
	_free_board(board)
	print("[PASS] 8. 전투 화면의 동료")


## 그림의 투명한 가장자리를 뺀 자리
func _get_seen_rect(mini: Control) -> Rect2:
	var piece: TextureRect = mini.get_child(0)
	var area: Rect2 = piece.get_global_rect()
	var tex_size: Vector2 = piece.texture.get_size()
	var ratio: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
	var used: Rect2 = piece.texture.get_image().get_used_rect()
	return Rect2(area.position + (area.size - tex_size * ratio) * 0.5 + used.position * ratio, used.size * ratio)
