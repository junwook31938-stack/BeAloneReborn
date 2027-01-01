extends SceneTree
# PC와 휴대폰의 차이: UI 크기의 처음 값, 조작 문구, 단축키, 장식 효과의 양. 게임 규칙은 기기와 무관해야 한다

const SETTINGS_PATH: String = "user://smoke_pc_phone.cfg"
const UserSettings := preload("res://scripts/ui/user_settings.gd")
const ColdLook := preload("res://scripts/ui/cold_look.gd")
const GoldenGlint := preload("res://scripts/ui/golden_glint.gd")
const PcShortcuts := preload("res://scripts/ui/pc_shortcuts.gd")
const PC: DeviceKind.Kind = DeviceKind.Kind.PC
const PHONE: DeviceKind.Kind = DeviceKind.Kind.PHONE

## 조작을 뜻하는 말. "억누르기", "상처를 누르다", "押し寄せる"처럼 조작이 아닌 말은 걸리지 않거나 NOT_CONTROLS로 뺀다
const CONTROL_WORDS: Dictionary = {
	"ko": "(?<!억)(누르|누른|눌러|눌렀)|터치|탭하|클릭",
	"en": "(?i)\\b(tap|taps|tapped|tapping|press|presses|pressed|pressing|click|clicks|clicked|clicking|touch|swipe)\\b",
	"ja": "押す|押して|押し(?!寄|入)|タップ|タッチ|クリック",
}
const PHONE_WORDS: Dictionary = {"ko": "(?<!억)(누르|누른|눌러|눌렀)|터치|탭하", "en": "(?i)\\b(tap|press|touch|swipe)", "ja": "押す|押して|押し(?!寄|入)|タップ|タッチ"}
const PC_WORDS: Dictionary = {"ko": "클릭", "en": "(?i)\\bclick", "ja": "クリック"}
const NOT_CONTROLS: Array[String] = [
	"버팀목을 밀고 들어간다", # 支柱を押して入る
	"발밑에서 딸깍 소리가 났습니다. 문틀에 걸어 둔 종이 흔들리기 직전입니다.", # Something clicked
	"인접 노란 타일 클릭으로 이동", # 옛 저장의 활동 로그에만 남아 있다
]

var _gs_script: GDScript = load("res://scripts/core/game_state.gd")


func _initialize() -> void:
	await process_frame
	_test_settings()
	_test_texts()
	_test_hardcoded_texts()
	await _test_rules_are_shared()
	await _test_shortcuts()
	await _test_badges()
	await _test_resize_tokens()
	_test_stack_slots()
	await _test_effects()
	_test_first_window()
	await _test_windows_fit()
	DeviceKind.force(DeviceKind.Kind.AUTO)
	_remove_settings()
	print("[PASS] PC와 휴대폰 구분 테스트 전체 통과")
	quit(0)


func _remove_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


func _write_old_settings(percent: int) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("options", "ui_scale", percent)
	config.set_value("options", "volume_version", 2)
	config.set_value("options", "bgm_volume", 0.3)
	config.save(SETTINGS_PATH)


func _test_settings() -> void:
	assert(DeviceKind.is_pc() != DeviceKind.is_phone(), "둘 중 하나여야 함")
	for row: Array in [[PC, 150], [PHONE, 200]]:
		DeviceKind.force(row[0])
		_remove_settings()
		assert(UserSettings.load_all(SETTINGS_PATH)["ui_scale"] == row[1] and UserSettings.get_defaults()["ui_scale"] == row[1], "처음 크기가 다름: %s" % [row])
		for percent: int in [50, 100, 190, 200]: # 표시가 없던 때의 파일
			_write_old_settings(percent)
			var values: Dictionary = UserSettings.load_all(SETTINGS_PATH)
			assert(values["ui_scale"] == (row[1] if percent == 200 else percent) and is_equal_approx(values["bgm_volume"], 0.1), "예전 기본값만 바뀌어야 함: %s %d %s" % [row, percent, values])
			values["ui_scale"] = 200 # 플레이어가 직접 고른 200
			UserSettings.save_all(values, SETTINGS_PATH)
			assert(UserSettings.load_all(SETTINGS_PATH)["ui_scale"] == 200, "바꾼 뒤에 고른 값은 지켜야 함")
	assert(UserSettings.DEFAULTS["ui_scale"] == 200, "원래 기본값은 그대로여야 함")
	print("[PASS] 기기별 처음 크기와 저장한 크기 유지")


func _find(pattern: String, text: String) -> bool:
	return RegEx.create_from_string(pattern).search(text) != null


func _test_texts() -> void:
	var table: Dictionary = _gs_script.I18N_TABLE
	var spec: RegEx = RegEx.create_from_string("%(?:\\.\\d)?[dsf%]")
	var specs: Callable = func(text: String) -> Array: return spec.search_all(text).map(func(found: RegExMatch) -> String: return found.get_string())
	var pc_count: int = 0
	for locale: String in table:
		for key: String in table[locale]:
			var text: String = table[locale][key]
			if key.ends_with(DeviceKind.PC_SUFFIX):
				var phone_key: String = key.trim_suffix(DeviceKind.PC_SUFFIX)
				assert(table[locale].has(phone_key) and specs.call(text) == specs.call(table[locale][phone_key]), "짝이 되는 문구와 자리 표시가 같아야 함: %s %s" % [locale, key])
				assert(not _find(PHONE_WORDS[locale], text), "PC 문구에 휴대폰 말이 있음: %s %s" % [locale, key])
				pc_count += int(locale == "ko")
			elif _find(CONTROL_WORDS[locale], text):
				assert(not _find(PC_WORDS[locale], text), "휴대폰 문구에 클릭이 있음: %s %s" % [locale, key])
				for each: String in table:
					assert(table[each].has(key + DeviceKind.PC_SUFFIX), "PC 문구 누락: %s %s" % [each, key])
	var phrases: Dictionary = load("res://scripts/core/phrase_table.gd").PHRASES.merged(load("res://scripts/core/event_phrases.gd").PHRASES)
	var pc_phrases: Array = DeviceKind.PC_PHRASES.values()
	for phone_text: String in phrases:
		if phone_text in NOT_CONTROLS or phone_text in pc_phrases:
			continue
		var words: bool = _find(CONTROL_WORDS["ko"], phone_text) or _find(CONTROL_WORDS["en"], phrases[phone_text][0]) or _find(CONTROL_WORDS["ja"], phrases[phone_text][1])
		assert(not words or DeviceKind.PC_PHRASES.has(phone_text), "PC 문구 누락: %s %s" % [phone_text, phrases[phone_text]])
	for pc_text: String in pc_phrases:
		assert(phrases.has(pc_text) and not _find(PHONE_WORDS["ko"], pc_text) and _find(PC_WORDS["en"], phrases[pc_text][0]) and _find(PC_WORDS["ja"], phrases[pc_text][1]), "PC 문구의 번역이 없거나 휴대폰 말이 있음: %s" % pc_text)
	for row: Array in [[PC, "클릭해서 지정", "Click to target", "クリックで指定", "맵 타일을 클릭하세요."], [PHONE, "눌러서 지정", "Tap to target", "タップで指定", "맵 타일을 누르세요."]]:
		DeviceKind.force(row[0])
		assert([_gs_script.translate_key("ui.combat.click_target", "ko"), _gs_script.translate_key("ui.combat.click_target", "en"), _gs_script.translate_key("ui.combat.click_target", "ja")] == row.slice(1, 4), "기기별 문구가 다름: %s" % [row])
		assert(DeviceKind.phrase("맵 타일을 누르세요.") == row[4] and DeviceKind.phrase("다른 문구") == "다른 문구", "키 없는 문구가 다름: %s" % [row])
	print("[PASS] PC 문구 %d개와 키 없는 문구 %d개 (한/영/일)" % [pc_count, pc_phrases.size()])


## 코드에 직접 적은 한국어 조작 문구는 번역표에 같은 원문이 있거나 DeviceKind.phrase()를 거쳐야 한다
func _test_hardcoded_texts() -> void:
	var known: Array = _gs_script.I18N_TABLE["ko"].values()
	var literal: RegEx = RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for folder: String in ["res://scripts/ui", "res://scripts/core"]:
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd") or file in ["phrase_table.gd", "event_phrases.gd", "device_kind.gd"]:
				continue
			for line: String in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
				if line.strip_edges().begins_with("#") or not _find(CONTROL_WORDS["ko"], line):
					continue
				for found: RegExMatch in literal.search_all(line.get_slice(" # ", 0)):
					var text: String = found.get_string(1).c_unescape()
					if _find(CONTROL_WORDS["ko"], text):
						assert(known.has(text) or (DeviceKind.PC_PHRASES.has(text) and line.contains("DeviceKind.phrase(")), "기기를 가리지 않는 조작 문구: %s %s" % [file, text])
	print("[PASS] 코드에 직접 적은 조작 문구")


func _make_board(kind: DeviceKind.Kind) -> Dictionary:
	DeviceKind.force(kind)
	_remove_settings()
	seed(11)
	var gs: Node = _gs_script.new()
	gs.reset_state(false)
	var map: Node = load("res://scripts/ui/hex_map_view.gd").new()
	map.auto_generate_demo_map = false
	var grid: HexGrid = HexGrid.new(gs)
	for q: int in range(-3, 4):
		for r: int in range(-3, 4):
			grid.set_tile(Vector2i(q, r), &"plain", 1)
	root.add_child(map)
	map.set_game_state(gs)
	map.set_grid(grid)
	var hud: SurvivalHud = SurvivalHud.new()
	hud.auto_bind_sibling_map_view = false
	hud.auto_open_main_menu_on_ready = false
	hud._settings_path = SETTINGS_PATH
	hud.motion_enabled = false
	hud.set_game_state(gs)
	root.add_child(hud)
	hud._bind_hex_map_view(map)
	hud._ensure_foraging_system().set_seed(7)
	return {"gs": gs, "map": map, "grid": grid, "hud": hud}


func _free_board(board: Dictionary) -> void:
	for key: String in ["hud", "map", "gs"]:
		board[key].free()


## 같은 씨앗으로 같은 행동을 하면 저장할 상태가 똑같아야 한다. 규칙 코드는 기기를 묻지 않는다.
func _test_rules_are_shared() -> void:
	var saves: Array[String] = []
	for kind: DeviceKind.Kind in [PC, PHONE]:
		var board: Dictionary = _make_board(kind)
		await process_frame
		seed(23)
		board["hud"]._forage_button.pressed.emit()
		board["hud"]._clear_pending_map_event()
		board["gs"].add_card({"id": "bandage"}, true)
		board["gs"].advance_day(false)
		var data: Dictionary = board["gs"].to_save_dict()
		data.erase("saved_at") # 저장한 시각만 다르다
		data["meta"].erase("saved_at")
		saves.append(JSON.stringify(data, "", true))
		assert(not saves[0].contains("ui_scale") and not saves[0].contains("device"), "저장에 기기가 남으면 안 됨")
		_free_board(board)
	assert(saves[0] == saves[1], "기기가 달라도 결과가 같아야 함:\n%s\n%s" % saves)
	for file: String in DirAccess.get_files_at("res://scripts/core"):
		if file.ends_with(".gd"):
			var uses: int = FileAccess.get_file_as_string("res://scripts/core/" + file).count("DeviceKind.is_")
			assert(uses == int(file == "game_state.gd"), "규칙 코드가 기기를 물으면 안 됨 (번역 함수만 허용): %s" % file)
	print("[PASS] 게임 규칙과 저장은 기기와 무관")


func _press(key: Key, changes: Dictionary = {}) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	for property: String in changes:
		event.set(property, changes[property])
	root.push_input(event)


func _test_shortcuts() -> void:
	var board: Dictionary = _make_board(PC)
	var hud: SurvivalHud = board["hud"]
	var gs: Node = board["gs"]
	for i: int in 3:
		await process_frame
	var keys: PcShortcuts = hud._pc_shortcuts
	var pressed: Array[String] = []
	for action_id: String in hud._action_rows: # 규칙은 버튼의 처리 함수가 맡으므로 눌린 버튼만 센다
		var button: Button = hud._action_rows[action_id]["button"]
		for link: Dictionary in button.pressed.get_connections():
			if (link["callable"] as Callable).get_method() == &"_run_action_once":
				button.pressed.disconnect(link["callable"])
		button.pressed.connect(func() -> void: pressed.append(action_id))

	# 가방: 열고 닫기, 입력기가 켜져 글자 값이 달라도 자판의 자리로 본다
	_press(KEY_I)
	assert(hud.is_backpack_modal_open(), "I로 가방이 열려야 함")
	_press(KEY_1)
	assert(pressed.is_empty(), "가방이 열려 있으면 행동은 막혀야 함")
	_press(KEY_I, {"keycode": KEY_UNKNOWN})
	assert(not hud.is_backpack_modal_open(), "다시 누르면 닫혀야 함")

	# 1~9와 키패드: 보이는 순서 그대로
	var cards: Array[Button] = keys.get_action_cards()
	assert(cards.size() >= 3, "카드가 세 장 이상이어야 함: %d" % cards.size())
	var lefts: Array = cards.map(func(card: Button) -> float: return card.global_position.x)
	var sorted: Array = lefts.duplicate()
	sorted.sort()
	assert(lefts == sorted, "왼쪽부터 세야 함: %s" % [lefts])
	for i: int in range(cards.size()):
		for first: Key in [KEY_1, KEY_KP_1]:
			pressed.clear()
			hud.close_action_info()
			_press(first + i)
			var id: String = keys.get_action_id(cards[i])
			if cards[i].disabled:
				assert(pressed.is_empty() and hud._action_info_id == id, "할 수 없는 행동은 이유만 보여야 함: %s" % id)
			else:
				assert(pressed == [id], "%d번이 다른 버튼을 누름: %s" % [i + 1, pressed])
	hud.close_action_info()
	pressed.clear()
	assert(not cards[0].disabled, "첫 카드는 할 수 있는 행동이어야 함")
	_press(KEY_1 + cards.size())
	_press(KEY_6)
	assert(pressed.is_empty() and not hud.is_action_info_open(), "없는 카드의 번호는 반응이 없어야 함")

	# 반복 입력과 조합 키
	for change: Dictionary in [{"echo": true}, {"ctrl_pressed": true}, {"alt_pressed": true}, {"meta_pressed": true}, {"pressed": false}]:
		_press(KEY_1, change)
		_press(KEY_I, change)
		assert(pressed.is_empty() and not hud.is_backpack_modal_open(), "무시해야 함: %s" % change)

	# 막혀야 하는 때
	var blocked: Callable = func(why: String) -> void:
		var was_open: bool = hud.is_backpack_modal_open()
		_press(KEY_1)
		_press(KEY_I)
		assert(pressed.is_empty() and hud.is_backpack_modal_open() == was_open and not hud.is_action_info_open(), "막혀야 함: %s" % why)
	hud.open_console_menu_modal()
	blocked.call("메뉴")
	hud.close_console_menu_modal()
	hud.open_main_menu("user://smoke_pc_phone_none.json")
	blocked.call("메인 메뉴")
	hud.close_main_menu()
	hud.toggle_info_popover("vital:hp")
	assert(hud.is_info_popover_open(), "설명창이 열려야 함")
	blocked.call("설명창")
	hud.close_info_popover()
	hud.present_map_event(hud._ensure_foraging_system().roll_map_event_offer(board["grid"].player_coord, &"move", &"abandoned_car"))
	assert(hud.has_pending_map_event(), "이벤트가 떠야 함")
	blocked.call("이벤트")
	hud._clear_pending_map_event()
	hud.refresh_from_state()
	hud._begin_motion_lock()
	blocked.call("말이 움직이는 중")
	for key: Key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_KP_1, KEY_I]:
		_press(key)
		assert(pressed.is_empty() and not hud.is_backpack_modal_open() and not hud.is_action_info_open(), "말이 움직이는 동안 단축키는 아무 일도 하지 않아야 함: %s" % OS.get_keycode_string(key))
	assert(hud.is_motion_locked(), "단축키로 연출이 건너뛰어지면 안 됨")
	_press(KEY_SPACE)
	assert(not hud.is_motion_locked(), "다른 키는 전처럼 연출을 건너뛰어야 함")
	for typing: Control in [LineEdit.new(), TextEdit.new()]:
		hud._root_control.add_child(typing)
		typing.grab_focus()
		assert(typing.has_focus() and not keys.press(0) and not keys.press(-1), "글자를 쓰는 중에는 막혀야 함")
		blocked.call("글자 입력")
		assert(str(typing.get("text")).is_empty() or not hud.is_backpack_modal_open(), "글자가 먼저여야 함")
		typing.free()
	assert(hud.start_manual_combat([{"preset": &"zombie"}], false, "단축키", 5), "전투가 시작되어야 함")
	blocked.call("전투")
	hud.open_backpack_modal()
	_press(KEY_I)
	assert(not hud.is_backpack_modal_open() and hud.is_manual_combat_active(), "전투 중에 연 가방도 I로 닫혀야 함")
	hud.close_manual_combat()

	# 가방 위에 다른 창이 있으면 가방을 닫지 않는다
	hud.refresh_from_state()
	hud.open_backpack_modal()
	var cover: Control = Control.new()
	cover.name = "CoverLayer"
	hud._root_control.add_child(cover)
	_press(KEY_I)
	assert(hud.is_backpack_modal_open(), "위에 다른 창이 있으면 그대로여야 함")
	cover.free()
	_press(KEY_I)
	assert(not hud.is_backpack_modal_open(), "창이 닫히면 다시 닫을 수 있어야 함")

	pressed.clear()
	_press(KEY_1)
	assert(pressed.size() == 1, "막는 것이 사라지면 다시 눌려야 함")
	gs.hp = 0
	hud.refresh_from_state()
	pressed.clear()
	blocked.call("사망")
	_free_board(board)

	var phone: Dictionary = _make_board(PHONE)
	await process_frame
	assert(phone["hud"]._pc_shortcuts == null and not PcShortcuts.is_shortcut(InputEventKey.new()), "휴대폰에는 단축키가 없어야 함")
	_press(KEY_I)
	assert(not phone["hud"].is_backpack_modal_open() and phone["hud"]._backpack_button.get_node_or_null(PcShortcuts.BADGE_NAME) == null, "휴대폰에서는 키와 표식이 없어야 함")
	_free_board(phone)
	print("[PASS] PC 단축키와 막혀야 하는 때")


## 표식은 보이는 순서대로 번호가 붙고, 행동력 토큰과 느낌표와 글자를 가리지 않는다
func _test_badges() -> void:
	var old_size: Vector2i = root.size
	root.size = Vector2i(1600, 900)
	var board: Dictionary = _make_board(PC)
	var hud: SurvivalHud = board["hud"]
	board["gs"].add_card({"id": "snare"}, true)
	for percent: int in [150, 200]:
		hud.set_ui_scale(percent)
		for locale: String in ["ko", "en", "ja"]:
			board["gs"].set_locale(locale)
			hud._sync_translation_server_locale()
			hud.refresh_from_state()
			for i: int in 3:
				await process_frame
			var cards: Array[Button] = hud._pc_shortcuts.get_action_cards()
			for i: int in range(cards.size()):
				var badge: Control = cards[i].get_node(PcShortcuts.BADGE_NAME)
				assert(badge.visible == (i < PcShortcuts.ACTION_COUNT) and (i >= PcShortcuts.ACTION_COUNT or (badge.get_child(0) as Label).text == str(i + 1)), "번호가 보이는 순서와 다름: %d" % i)
				var row: Dictionary = hud._action_rows[hud._pc_shortcuts.get_action_id(cards[i])]
				var info: Control = cards[i].get_node("ActionInfoButton").get_child(0)
				for other: Control in [row["token"], info, row["name"]]:
					assert(not badge.get_global_rect().intersects(other.get_global_rect()), "표식이 %s를 가림: %d%% %s %s" % [other.name, percent, badge.get_global_rect(), other.get_global_rect()])
				assert((badge.get_child(0) as Label).get_theme_font_size("font_size") >= 18, "표식 글자가 작음")
			var bag_badge: Control = hud._backpack_button.get_node(PcShortcuts.BADGE_NAME)
			assert((bag_badge.get_child(0) as Label).text == "I" and not bag_badge.get_global_rect().intersects(hud._bag_count_label.get_parent().get_global_rect()), "가방의 I가 장수를 가리면 안 됨")
	# 쪽을 넘기면 새로 보이는 카드가 1번부터다
	for action_id: String in ["forage", "collect_water", "campfire", "trap", "cook_meat", "boil_water", "trade", "deep_search", "radio", "research", "burn_nest", "cross"]:
		hud._set_action_shown(action_id, true)
	hud._layout_action_bar()
	var first_page: Array[Button] = hud._pc_shortcuts.get_action_cards()
	assert(hud._action_page_button.visible, "쪽이 나뉘어야 함")
	hud.show_next_action_page()
	var second_page: Array[Button] = hud._pc_shortcuts.get_action_cards()
	assert(second_page[0] != first_page[0] and (second_page[0].get_node(PcShortcuts.BADGE_NAME).get_child(0) as Label).text == "1", "다음 쪽도 1번부터여야 함")
	_free_board(board)
	root.size = old_size
	print("[PASS] 단축키 표식의 순서와 자리")


## 창을 좁혔다가 되돌려도 행동력 토큰이 처음 크기로 돌아와야 한다
func _test_resize_tokens() -> void:
	var old_size: Vector2i = root.size
	root.size = Vector2i(1600, 900)
	var board: Dictionary = _make_board(PC)
	var hud: SurvivalHud = board["hud"]
	var sizes: Callable = func() -> Array:
		return ["forage", "collect_water", "campfire", "overtime"].map(func(id: String) -> Vector2: return (hud._action_rows[id]["token"] as Control).size)
	for i: int in 3:
		await process_frame
	var before: Array = sizes.call()
	for size: Vector2i in [Vector2i(700, 1300), Vector2i(2560, 1440), Vector2i(600, 900), Vector2i(1600, 900)]:
		root.size = size
		for i: int in 4:
			await process_frame
	var after: Array = sizes.call()
	assert(before == after, "창 크기를 바꿨다가 되돌리면 행동력 토큰 크기가 달라짐: %s -> %s" % [before, after])
	_free_board(board)
	root.size = old_size
	print("[PASS] 창 크기를 되돌린 뒤의 행동력 토큰")


## 겹친 카드는 가방 한 칸이다
func _test_stack_slots() -> void:
	var gs: Node = load("res://scripts/core/game_state.gd").new()
	gs.reset_state(false)
	for i: int in 5:
		gs.add_card({"id": "wild_herb"}, true)
	assert(gs.get_card_count() == 5 and gs.get_slot_count() == 1, "야생 약초 5장은 1칸")
	gs.add_card({"id": "wild_herb"}, true)
	assert(gs.get_slot_count() == 2, "한도를 넘은 1장은 새 칸")
	for i: int in 18:
		gs.add_card({"id": "filler_%d" % i}, true)
	assert(gs.get_slot_count() == 20 and gs.can_move_with_inventory(), "20칸까지는 이동 가능")
	assert(gs.add_card({"id": "wild_herb"}, false) and gs.get_slot_count() == 20, "겹칠 수 있으면 가득 차도 담긴다")
	assert(not gs.add_card({"id": "bandage"}, false), "새 칸이 필요하면 담기지 않는다")
	gs.add_card({"id": "bandage"}, true)
	assert(gs.is_over_card_limit() and gs.get_slot_count_after([gs.get_card_count() - 1], []) == 20, "빼면 20칸")
	gs.free()
	print("[PASS] 겹친 카드는 한 칸")


func _test_effects() -> void:
	for phase: ColdLook.Phase in [ColdLook.Phase.EVE, ColdLook.Phase.ACTIVE]:
		var counts: Array[int] = []
		for kind: DeviceKind.Kind in [PC, PHONE]:
			DeviceKind.force(kind)
			var look: ColdLook = ColdLook.new()
			root.add_child(look)
			look.show_look(phase, false, true, Vector2(1152.0, 648.0))
			counts.append(look.get_flake_count())
			assert(look._flakes.fixed_fps == (20 if kind == PHONE else 0), "눈송이 갱신 횟수가 다름")
			look.show_look(phase, true, false, Vector2(1152.0, 648.0))
			assert(look.get_flake_count() == 0 and look.has_frost(), "연출 줄이기는 전처럼 눈발만 꺼야 함")
			look.free()
		assert(counts[0] == ColdLook.FLAKE_COUNTS[phase] and counts[1] > 0 and counts[1] * 2 <= counts[0], "휴대폰 눈발은 절반 이하여야 함: %s" % [counts])
	var draws: Array[int] = []
	for kind: DeviceKind.Kind in [PC, PHONE]:
		DeviceKind.force(kind)
		var glint: GoldenGlint = GoldenGlint.new()
		var drawn: int = 0
		for i: int in 60: # 1초를 60번으로 나눠 넘긴다
			var before: float = glint._drawn_time
			glint._process(1.0 / 60.0)
			drawn += int(glint._drawn_time != before)
		draws.append(drawn)
		glint.free()
	assert(draws[0] == 60 and draws[1] >= 11 and draws[1] <= 15, "황금 상자의 빛은 휴대폰에서 덜 그려야 함: %s" % [draws])
	print("[PASS] 휴대폰에서 줄인 장식 효과")


## 첫 창: 넉넉하면 1600x900, 모자라면 비율을 지켜 줄이고, 테두리까지 쓸 수 있는 자리 안의 가운데에 놓는다
func _test_first_window() -> void:
	var frame: Vector2i = Vector2i(16, 39)
	for row: Array in [
		[Rect2i(0, 0, 1920, 1040), Vector2i.ZERO, Rect2i(160, 70, 1600, 900)],
		[Rect2i(0, 0, 1920, 1040), frame, Rect2i(160, 81, 1600, 900)],
		[Rect2i(1920, 40, 2560, 1400), Vector2i.ZERO, Rect2i(2400, 290, 1600, 900)], # 두 번째 화면
		[Rect2i(0, 0, 1280, 720), Vector2i.ZERO, Rect2i(0, 0, 1280, 720)],
	]:
		assert(DeviceKind.get_first_window_rect(row[0], row[1]) == row[2], "첫 창이 다름: %s %s" % [row, DeviceKind.get_first_window_rect(row[0], row[1])])
	for screen: Vector2i in [Vector2i(1366, 728), Vector2i(1280, 984), Vector2i(1024, 728), Vector2i(1536, 824), Vector2i(3440, 1400)]:
		var usable: Rect2i = Rect2i(Vector2i(0, 40), screen)
		var inner: Rect2i = DeviceKind.get_first_window_rect(usable, frame)
		var outer: Rect2i = Rect2i(inner.position - Vector2i(8, 31), inner.size + frame)
		assert(usable.encloses(outer) and absf(float(inner.size.x) / inner.size.y - 16.0 / 9.0) < 0.01, "작은 화면에서도 비율을 지키며 들어가야 함: %s %s" % [screen, inner])
		assert(((outer.get_center() - usable.get_center()) as Vector2i).abs() <= Vector2i(1, 1), "가운데에 있어야 함: %s %s" % [screen, inner])
	var size_before: Vector2i = root.size
	DeviceKind.fit_first_window(root)
	assert(root.size == size_before, "화면이 없는 실행에서는 창을 건드리면 안 됨")
	print("[PASS] PC에서 처음 켤 때의 창 크기")


## 지금 보이는 버튼. 스크롤 안에서 가려진 버튼은 뺀다.
func _get_shown_buttons(top: Node) -> Dictionary:
	var shown: Dictionary = {}
	for button: BaseButton in top.find_children("*", "BaseButton", true, false):
		if not button.is_visible_in_tree():
			continue
		var rect: Rect2 = button.get_global_rect()
		var parent: Node = button.get_parent()
		while parent is Control:
			if parent is ScrollContainer or (parent as Control).clip_contents:
				rect = rect.intersection((parent as Control).get_global_rect())
			parent = parent.get_parent()
		if rect.has_area():
			shown[button] = rect
	return shown


## 버튼이 화면 안에 있고, 서로 겹치지 않고, 글자가 잘리지 않는지 본다. 문제를 모아 돌려준다.
func _find_button_problems(hud: SurvivalHud, top: Node) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var screen: Rect2 = Rect2(Vector2.ZERO, hud._root_control.size).grow(0.5)
	var shown: Dictionary = _get_shown_buttons(top)
	if shown.is_empty():
		problems.append("버튼이 없음")
	var buttons: Array = shown.keys()
	for i: int in range(buttons.size()):
		var button: BaseButton = buttons[i]
		var rect: Rect2 = shown[button]
		var who: String = "%s '%s' %s" % [button.name, button.get("text"), rect]
		if not screen.encloses(rect):
			problems.append("화면 밖: " + who)
		if button is Button and not (button as Button).text.is_empty() and (button as Button).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var text_w: float = button.get_theme_font("font").get_multiline_string_size((button as Button).text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, button.get_theme_font_size("font_size")).x
			if text_w > button.size.x + 0.5:
				problems.append("글자 잘림 %.0f: %s" % [text_w, who])
		for k: int in range(i):
			var other: BaseButton = buttons[k]
			if not other.is_ancestor_of(button) and not button.is_ancestor_of(other) and rect.grow(-1.0).intersects(shown[other]):
				problems.append("겹침: %s / %s %s" % [who, other.name, shown[other]])
	return problems


## PC의 처음 크기(150%)로 창을 하나씩 열어 본다. 1152x648은 1600x900과 비율이 같아 배치도 같다. 1280x800은 창을 늘린 때다.
func _test_windows_fit() -> void:
	var old_size: Vector2i = root.size
	var problems: PackedStringArray = PackedStringArray()
	var count: int = 0
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1152, 648), Vector2i(1280, 800)]:
		root.size = size
		for locale: String in ["ko", "en", "ja"]:
			var board: Dictionary = _make_board(PC)
			var hud: SurvivalHud = board["hud"]
			var gs: Node = board["gs"]
			hud.set_locale_code(locale)
			for id: String in ["snare", "bandage", "wood", "canned_food"]:
				gs.add_card({"id": id}, true)
			var forage: ForagingSystem = hud._ensure_foraging_system()
			var here: Vector2i = board["grid"].player_coord
			var windows: Array[Array] = [ # 이름, 여는 법, 닫는 법
				["지도", func() -> void: pass, func() -> void: pass],
				["가방", hud.open_backpack_modal.bind(&"use"), hud.close_backpack_modal],
				["제작", hud.open_backpack_modal.bind(&"craft"), hud.close_backpack_modal],
				["메뉴와 설정", hud.open_console_menu_modal, hud.close_console_menu_modal],
				["적 도감", hud.open_enemy_intel_modal, hud.close_enemy_intel_modal],
				["타일 도감", hud.open_tile_guide.bind(&"forest"), hud.close_enemy_intel_modal],
				["아이템 도감", hud.open_item_guide.bind("bandage"), hud.close_enemy_intel_modal],
			]
			for foes: int in [1, 5, 8]:
				windows.append(["전투 %d" % foes, func() -> void:
					var list: Array = []
					for i: int in range(foes):
						list.append({"preset": &"zombie"})
					hud.start_manual_combat(list, false, "화면 검사", 5), hud.close_manual_combat.bind(true)])
			for event_id: StringName in ForagingSystem.MAP_EVENTS:
				windows.append(["이벤트 %s" % event_id, func() -> void: hud.present_map_event(forage.roll_map_event_offer(here, &"move", event_id)), hud._clear_pending_map_event])
			windows.append(["사망", func() -> void: gs.set_hp(0), func() -> void: pass])
			for window: Array in windows:
				(window[1] as Callable).call()
				for i: int in 4:
					await process_frame
				var top: Node = hud._root_control
				for child: Node in hud._root_control.get_children():
					if hud._is_modal_layer(child) and (child as Control).visible:
						top = child
				assert((top == hud._root_control) == (window[0] == "지도"), "창이 열려야 함: %s" % window[0])
				for problem: String in _find_button_problems(hud, top):
					problems.append("%s %s %s(%s): %s" % [size, locale, window[0], top.name, problem])
				count += 1
				(window[2] as Callable).call()
				hud.refresh_from_state()
			_free_board(board)
	root.size = old_size
	assert(problems.is_empty(), "버튼 문제 %d개:\n%s" % [problems.size(), "\n".join(problems)])
	print("[PASS] PC 처음 크기에서 창 %d개의 버튼이 화면 안에 있음" % count)
