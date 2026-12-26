class_name DevPanel
extends ColorRect
## 관리자 화면(개발자 모드). 확률, 비용, 얻는 물건, 적의 수치를 게임 안에서 바꾼다. 값의 저장과 적용은 SurvivalHud가 한다.
## 단일 수치는 GameState.BALANCE_PARAMS에서, 표 값은 규칙의 기본 표에서 읽으므로 표에 항목을 더하면 화면에도 나온다.

const TABS: Array = [["event", "이벤트"], ["loot", "얻는 물건"], ["enemy", "적"], ["gear", "장비"], ["item", "음식·약"], ["survival", "생존"], ["ending", "엔딩"]]
const CHOICE_CHANCES: Array = [[["relic"], "ui.dev.relic", "유물 확률(%)"], [["approach"], "ui.dev.approach", "적이 다가올 확률(%)"], [["trap", "chance"], "ui.dev.trap", "함정 확률(%)"]]
const CODE_ERRORS: Dictionary = {
	TuningCode.ERROR_NOT_FOUND: ["ui.dev.code_not_found", "복사해 둔 코드가 없습니다. WC1-로 시작하는 코드를 복사한 뒤 다시 눌러 주세요."],
	TuningCode.ERROR_VERSION: ["ui.dev.code_version", "다른 버전의 게임에서 만든 코드라서 쓸 수 없습니다. 지금 값은 그대로입니다."],
	TuningCode.ERROR_BROKEN: ["ui.dev.code_broken", "코드가 잘렸거나 글자가 바뀌었습니다. 전체를 다시 복사해 주세요. 지금 값은 그대로입니다."],
}
const GameStateScript := preload("res://scripts/core/game_state.gd")
const COLOR_CHANGED: Color = Color(0.65, 0.25, 0.05)

static var _last_tab: String = "event" # 언어를 바꾸거나 다시 열어도 보던 곳을 잇는다
static var _picked: Dictionary = {} # 탭 -> 고른 항목 번호

var _hud: Node = null
var _tab_row: HBoxContainer = null
var _scroll: ScrollContainer = null
var _body: VBoxContainer = null
var _note: Label = null
var _reset_button: Button = null
var _is_reset_armed: bool = false
var _paste_button: Button = null
var _pasted: Dictionary = {} # 한 번 더 누르면 적용할 코드의 내용


func setup(hud: Node) -> void:
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 0.6)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiThemeB.create_popup_style())
	margin.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var head: HBoxContainer = _add_row(box)
	var title: Label = _create_label(_t("ui.dev.title", "관리자 화면"), 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_reset_button = _create_button(_t("ui.dev.reset", "모두 기본값으로"), _on_reset_pressed)
	head.add_child(_reset_button)
	head.add_child(_create_button(_t("ui.dev.copy", "코드 복사"), copy_changes))
	_paste_button = _create_button(_t("ui.dev.paste", "코드 붙여넣기"), func() -> void: paste_code(DisplayServer.clipboard_get()))
	head.add_child(_paste_button)
	head.add_child(_create_button(_t("ui.common.close", "닫기"), func() -> void: _hud.close_dev_panel()))

	_tab_row = _add_row(box)
	for tab: Array in TABS:
		var button: Button = _create_button(_t("ui.dev.tab_%s" % tab[0], tab[1]), show_tab.bind(tab[0]))
		button.name = "Tab_%s" % tab[0]
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tab_row.add_child(button)

	_scroll = ScrollContainer.new()
	_scroll.scroll_deadzone = 8
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_note = _create_label(_t("ui.dev.note", "바로 적용되고 이 기기에 저장됩니다. 지도에 놓이는 이벤트와 적은 새로 생기는 칸부터 바뀝니다."), 13)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)
	show_tab(_last_tab)


func show_tab(tab: String) -> void:
	var kept_scroll: int = _scroll.scroll_vertical if tab == _last_tab else 0
	_last_tab = tab
	for button: Button in _tab_row.get_children():
		button.set_pressed_no_signal(button.name == "Tab_%s" % tab)
		button.modulate = Color.WHITE if button.button_pressed else Color(1.0, 1.0, 1.0, 0.6)
	if _body != null:
		_scroll.remove_child(_body)
		_body.queue_free()
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	for key: String in GameStateScript.BALANCE_PARAMS:
		var spec: Dictionary = GameStateScript.BALANCE_PARAMS[key]
		if spec["tab"] == tab:
			_add_number(_body, _t("ui.dev.%s" % key, key), key, _hud.get_balance_default(key), float(spec["step"]))
	match tab:
		"event":
			_build_event_tab()
		"loot":
			_build_loot_tab()
		"enemy":
			_build_enemy_tab()
		"gear":
			_build_gear_tab()
		"item":
			_build_item_tab()
	_restore_scroll.call_deferred(kept_scroll)


func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value


func _rebuild() -> void:
	show_tab.call_deferred(_last_tab)


# ==============================================================================
# 탭 내용
# ==============================================================================
func _build_event_tab() -> void:
	var events: Dictionary = ForagingSystem.MAP_EVENTS
	var ids: Array = events.keys()
	var id: StringName = ids[_add_picker(ids.map(func(key: StringName) -> String: return tr(str(events[key]["title"]))))]
	var def: Dictionary = events[id]
	_add_table_number(_t("ui.dev.event_weight", "나오는 비중"), "event", events, [id, "weight"])
	if ForagingSystem.EVENT_CHECKS.has(id):
		_add_table_number(_t("ui.dev.event_dc", "판정 목표"), "check", ForagingSystem.EVENT_CHECKS, [id, "dc"])
	for choice: StringName in def["choices"]:
		var meta: Dictionary = def["choices"][choice]
		var base: Array = [id, "choices", choice]
		_add_heading(tr(str(meta["label"])))
		if meta.has("dc"):
			_add_table_number(_t("ui.dev.choice_dc", "이 선택지의 판정 목표"), "event", events, base + ["dc"])
		var grid: GridContainer = _add_grid()
		for key: String in EventChoices.EFFECT_KEYS: # 정신력은 화면에 보이는 부호로 적는다
			_add_table_number(tr(EventChoices.EFFECT_LABELS[key]), "event", events, base + ["effect", key], -1.0 if key == "stress" else 1.0, grid)
		for spec: Array in CHOICE_CHANCES:
			if spec[0].size() == 1 or meta.has(spec[0][0]):
				_add_table_number(_t(spec[1], spec[2]), "event", events, base + spec[0], 100.0, grid)
		_add_item_counts(_t("ui.dev.items", "쓰는 물건"), "event/%s/choices/%s/items" % [id, choice], meta.get("items", {}))
		_add_item_counts(_t("ui.dev.needs", "필요한 물건"), "event/%s/choices/%s/needs" % [id, choice], meta.get("needs", {}))
		var reward: Dictionary = meta.get("reward", {})
		_add_item_list(_t("ui.dev.cards", "모두 얻는 물건"), "event/%s/choices/%s/reward/cards" % [id, choice], reward.get("cards", []))
		_add_item_list(_t("ui.dev.pool", "이 중 하나"), "event/%s/choices/%s/reward/pool" % [id, choice], reward.get("pool", []))


func _build_loot_tab() -> void:
	var places: Array = [] # [이름, 표 이름, 표, 키...]
	for terrain: StringName in ForagingSystem.FORAGE_TABLE:
		if bool(ForagingSystem.FORAGE_TABLE[terrain]["forageable"]):
			places.append([_t("ui.terrain.%s" % terrain, terrain), "forage", ForagingSystem.FORAGE_TABLE, [terrain, "drops"]])
	for poi: StringName in ForagingSystem.POI_DROP_TABLES:
		places.append([_t("ui.poi.%s" % poi, poi), "poi", ForagingSystem.POI_DROP_TABLES, [poi]])
	for type: StringName in SpecialTiles.DROPS:
		places.append([tr(str(SpecialTiles.TYPES[type]["label"])), "special", SpecialTiles.DROPS, [type]])
	for type: StringName in SpecialTiles.DEEP_DROPS:
		places.append(["%s · %s" % [tr(str(SpecialTiles.TYPES[type]["label"])), _t("ui.dev.deep", "심층 수색")], "deep", SpecialTiles.DEEP_DROPS, [type]])
	var place: Array = places[_add_picker(places.map(func(row: Array) -> String: return row[0]))]
	if place[1] == "forage":
		_add_table_number(_t("ui.dev.forage_ap", "채집에 드는 행동"), "forage", place[2], [place[3][0], "ap_cost"])
		_add_table_number(_t("ui.dev.forage_traces", "남는 흔적"), "forage", place[2], [place[3][0], "traces"])
	_add_heading(_t("ui.dev.loot_weight", "나오는 비중 (오른쪽은 실제 확률)"))
	var prefix: String = "%s/%s" % [place[1], "/".join(place[3])]
	var source: Variant = Tuning.read(place[2], PackedStringArray(place[3]))
	var ids: Array = (source as Array).map(func(entry: Dictionary) -> String: return entry["id"]) if source is Array else (source as Dictionary).keys()
	var count_prefix: String = "count/%s/%s/" % [place[1], place[3][0]]
	for path: String in _hud.get_balance_overrides(): # 표에 없던 물건은 비중이나 개수를 바꿔 둔 것만 보인다
		var added_id: String = path.get_base_dir().get_file() if path.begins_with(count_prefix) else (path.get_file() if path.begins_with(prefix + "/") else "")
		if not ids.has(added_id) and ForagingSystem.load_items_table().has(added_id):
			ids.append(added_id)
	var shares: Array[Callable] = []
	var refresh: Callable = func() -> void:
		for share: Callable in shares:
			share.call()
	var get_weight: Callable = func(item_id: String) -> float: return float(_get_value("%s/%s" % [prefix, item_id], _read_or_zero(place[2], place[3] + [item_id])))
	for item_id: String in ids:
		var row: HBoxContainer = _add_number(_body, ForagingSystem.get_item_label(item_id, false), "%s/%s" % [prefix, item_id], _read_or_zero(place[2], place[3] + [item_id]), 1, 1.0, refresh)
		var share_label: Label = _create_label("", 15)
		share_label.custom_minimum_size.x = 64.0
		share_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(share_label)
		shares.append(func() -> void:
			var total: float = 0.0
			for id: String in ids:
				total += get_weight.call(id)
			share_label.text = "%.0f%%" % (get_weight.call(item_id) * 100.0 / maxf(total, 1.0)))
	refresh.call()
	_add_item_adder(_body, ids, func(item_id: String) -> void: _store("%s/%s" % [prefix, item_id], 10, 0))

	_add_heading(_t("ui.dev.loot_count", "한 번에 나오는 개수의 확률(%) · 나머지는 1개"))
	var grid: GridContainer = _add_grid()
	for item_id: String in ids:
		for count: int in ForagingSystem.EXTRA_COUNTS:
			_add_number(grid, _t("ui.dev.loot_count_item", "%s %d개") % [tr(ForagingSystem.get_item_label(item_id, false)), count], "%s%s/%d" % [count_prefix, item_id, count], ForagingSystem.get_default_count_chance("%s/%s" % [place[1], place[3][0]], item_id, count), 10)


func _build_enemy_tab() -> void:
	_add_table_number(_t("ui.dev.alert_day", "경계가 시작되는 날"), "scaling", ForagingSystem.DAY_SCALING, ["start_day", "alert"])
	_add_table_number(_t("ui.dev.crisis_day", "위기가 시작되는 날"), "scaling", ForagingSystem.DAY_SCALING, ["start_day", "crisis"])
	var presets: Dictionary = DiceCombat.ENEMY_PRESETS
	var ids: Array = HexGrid.ENEMY_SHARES.keys()
	var id: StringName = ids[_add_picker(ids.map(func(key: StringName) -> String: return tr(str(presets[key]["name"]))))]
	_add_table_number(_t("ui.dev.enemy_share", "나오는 비율(%)"), "enemy_share", HexGrid.ENEMY_SHARES, [id], 1.0, null, 10)
	for spec: Array in TuningRanges.ENEMY_STATS:
		_add_table_number(_t(spec[1], spec[2]), "enemy", presets, [id, spec[0]])
	_add_item_list(_t("ui.dev.enemy_reward", "전리품"), "enemy/%s/reward_cards" % id, (presets[id]["reward_cards"] as Array).map(func(card: Dictionary) -> String: return card["id"]))


func _build_gear_tab() -> void:
	var gear: Dictionary = GameStateScript.GEAR_STATS
	var ids: Array = gear.keys()
	var id: String = ids[_add_picker(ids.map(func(key: String) -> String: return ForagingSystem.get_item_label(key, false)))]
	for spec: Array in TuningRanges.get_gear_fields(id):
		var default_value: float = float((gear[id] as Dictionary).get(spec[0], GameStateScript.get_max_durability(id) if spec[0] == "reload_amount" else 0))
		_add_number(_body, _t(spec[1], spec[2]), "gear/%s/%s" % [id, spec[0]], default_value, 1.0)


func _build_item_tab() -> void:
	var items: Dictionary = ForagingSystem.get_item_deltas()
	var ids: Array = items.keys()
	var id: String = ids[_add_picker(ids.map(func(key: String) -> String: return ForagingSystem.get_item_label(key, false)))]
	for key: String in TuningRanges.ITEM_KEYS:
		_add_table_number(tr(EventChoices.EFFECT_LABELS[key]), "item", items, [id, key], -1.0 if key == "stress" else 1.0)


# ==============================================================================
# 부품
# ==============================================================================
func _t(key: String, fallback: String) -> String:
	return _hud._tr(key, fallback)


func _get_value(path: String, default_value: Variant) -> Variant:
	return _hud.get_balance_overrides().get(path, default_value)


func _read_or_zero(base: Dictionary, keys: Array) -> float:
	var value: Variant = Tuning.read(base, PackedStringArray(keys))
	return 0.0 if value == null else float(value)


func _store(path: String, value: Variant, default_value: Variant) -> void:
	_disarm_reset()
	_hud.set_tuning_value(path, value, default_value)
	_rebuild()


func _add_row(parent: Container) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _add_grid() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	return grid


func _add_heading(text: String) -> void:
	_body.add_child(HSeparator.new())
	var label: Label = _create_label(text, 16)
	label.add_theme_color_override("font_color", COLOR_CHANGED)
	_body.add_child(label)


## 고를 항목이 많은 탭에서 하나만 펼친다. 고른 번호를 돌려준다.
func _add_picker(names: Array) -> int:
	_body.add_child(HSeparator.new())
	var tab: String = _last_tab
	var picked: int = clampi(int(_picked.get(tab, 0)), 0, names.size() - 1)
	var row: HBoxContainer = _add_row(_body)
	var pick: Callable = func(index: int) -> void:
		_picked[tab] = posmod(index, names.size())
		_rebuild()
	row.add_child(_create_button("◀", pick.bind(picked - 1)))
	var option: OptionButton = _create_option()
	option.name = "Picker"
	for item_name: String in names:
		option.add_item(item_name)
	option.select(picked)
	option.item_selected.connect(pick)
	row.add_child(option)
	row.add_child(_create_button("▶", pick.bind(picked + 1)))
	return picked


func _add_table_number(text: String, table: String, base: Dictionary, keys: Array, scale: float = 1.0, parent: Container = null, step: float = 1.0) -> void:
	_add_number(parent if parent != null else _body, text, "%s/%s" % [table, "/".join(keys)], _read_or_zero(base, keys), step, scale)


## 이름, −, 직접 쓰는 칸, +. 화면의 값 = 저장하는 값 × scale (확률은 100, 정신력은 -1). 바꾼 값은 주황색이다. 범위는 TuningRanges에 있다.
func _add_number(parent: Container, text: String, path: String, default_value: float, step: float, scale: float = 1.0, on_changed: Callable = Callable()) -> HBoxContainer:
	var limits: Array = TuningRanges.get_limits(path)
	var row: HBoxContainer = _add_row(parent)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label: Label = _create_label(text, 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)
	var edit: LineEdit = LineEdit.new()
	edit.name = "Balance_%s" % path.replace("/", "_")
	edit.custom_minimum_size = Vector2(72.0, 42.0)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL if limits[0] >= 0 and scale > 0.0 else LineEdit.KEYBOARD_TYPE_DEFAULT
	edit.select_all_on_focus = true
	edit.add_theme_font_size_override("font_size", 17)
	edit.add_theme_stylebox_override("normal", UiThemeB.create_panel_style(Color.WHITE, UiThemeB.COLOR_SAND_DEEP, 1, 6, 4.0, 4.0))
	edit.add_theme_stylebox_override("focus", UiThemeB.create_panel_style(Color.WHITE, UiThemeB.COLOR_GOLD_DARK, 2, 6, 4.0, 4.0))
	edit.add_theme_color_override("caret_color", UiThemeB.COLOR_INK)
	edit.add_theme_color_override("font_selected_color", UiThemeB.COLOR_INK)
	edit.add_theme_color_override("selection_color", UiThemeB.COLOR_GOLD_SOFT)
	var get_shown: Callable = func() -> float: return snappedf(float(_get_value(path, default_value)) * scale, 0.01)
	var show_value: Callable = func() -> void:
		edit.text = String.num(get_shown.call(), 2).trim_suffix(".0")
		var is_changed: bool = not is_equal_approx(get_shown.call(), snappedf(default_value * scale, 0.01))
		edit.add_theme_color_override("font_color", COLOR_CHANGED if is_changed else UiThemeB.COLOR_INK)
	var apply: Callable = func(shown: float) -> void:
		_disarm_reset()
		_hud.set_tuning_value(path, TuningRanges.fit(path, shown / scale), default_value)
		show_value.call()
		if on_changed.is_valid():
			on_changed.call()
	var apply_text: Callable = func() -> void:
		if edit.text.strip_edges().is_valid_float() and not is_equal_approx(float(edit.text), get_shown.call()):
			apply.call(float(edit.text))
		else:
			show_value.call()
	edit.text_submitted.connect(func(_text: String) -> void: edit.release_focus())
	edit.focus_exited.connect(apply_text)
	show_value.call()
	row.add_child(_create_button("−", func() -> void: apply.call(get_shown.call() - step)))
	row.add_child(edit)
	row.add_child(_create_button("+", func() -> void: apply.call(get_shown.call() + step)))
	return row


## 물건 이름을 누르면 빠지고, 오른쪽 목록에서 고르면 들어간다. 같은 물건을 여러 번 넣을 수 있다.
func _add_item_list(text: String, path: String, default_ids: Array) -> void:
	var ids: Array = (_get_value(path, default_ids) as Array).duplicate()
	var flow: HFlowContainer = _add_flow(text, ids != default_ids)
	for index: int in range(ids.size()):
		flow.add_child(_create_button("%s  ×" % ForagingSystem.get_item_label(ids[index], false), func() -> void:
			var next: Array = ids.duplicate()
			next.remove_at(index)
			_store(path, next, default_ids)))
	if ids.size() < TuningRanges.MAX_LIST_ITEMS:
		_add_item_adder(flow, [], func(item_id: String) -> void: _store(path, ids + [item_id], default_ids))


## 물건과 개수. 0개로 줄이면 빠진다.
func _add_item_counts(text: String, prefix: String, defaults: Dictionary) -> void:
	var ids: Array = defaults.keys()
	for path: String in _hud.get_balance_overrides():
		if path.begins_with(prefix + "/") and not ids.has(path.get_file()) and ForagingSystem.load_items_table().has(path.get_file()):
			ids.append(path.get_file())
	_add_item_adder(_add_flow(text, false), ids, func(item_id: String) -> void: _store("%s/%s" % [prefix, item_id], 1, 0))
	for item_id: String in ids:
		_add_number(_body, "    " + ForagingSystem.get_item_label(item_id, false), "%s/%s" % [prefix, item_id], float(defaults.get(item_id, 0)), 1)


func _add_flow(text: String, is_changed: bool) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	_body.add_child(flow)
	var label: Label = _create_label(text, 15)
	label.custom_minimum_size = Vector2(130.0, 42.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_changed:
		label.add_theme_color_override("font_color", COLOR_CHANGED)
	flow.add_child(label)
	return flow


func _add_item_adder(parent: Container, excluded: Array, on_picked: Callable) -> void:
	var option: OptionButton = _create_option()
	option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	option.add_item(_t("ui.dev.add_item", "+ 물건 추가"))
	var ids: Array = ForagingSystem.load_items_table().keys().filter(func(id: String) -> bool: return not excluded.has(id))
	for id: String in ids:
		option.add_item(ForagingSystem.get_item_label(id, false))
	option.item_selected.connect(func(index: int) -> void:
		if index > 0:
			on_picked.call(ids[index - 1]))
	parent.add_child(option)


func _create_option() -> OptionButton:
	var option: OptionButton = OptionButton.new()
	option.fit_to_longest_item = false
	option.custom_minimum_size = Vector2(170.0, 42.0)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeB.apply_button_theme(option, &"secondary")
	option.get_popup().max_size = Vector2i(420, 460)
	option.get_popup().add_theme_constant_override("v_separation", 14)
	return option


func _create_button(text: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(46.0, 42.0)
	UiThemeB.apply_button_theme(button, &"secondary")
	button.pressed.connect(handler)
	return button


func _create_label(text: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	return label


# ==============================================================================
# 전체 버튼
# ==============================================================================
## 다른 기기나 개발자에게 넘길 수 있게 바꾼 값만 코드로 복사한다.
func copy_changes() -> void:
	_disarm_reset()
	var values: Dictionary = _hud.get_balance_overrides()
	DisplayServer.clipboard_set(TuningCode.encode(values))
	_note.text = _t("ui.dev.code_copied", "바꾼 값 %d개를 코드로 복사했습니다. 메신저나 메모에 붙여 넣어 보관하세요.") % values.size()


## 붙여 넣은 값은 지금 값을 모두 대신하므로, 무엇이 바뀌는지 알린 뒤 한 번 더 눌러야 적용한다.
func paste_code(text: String) -> void:
	var result: Dictionary = TuningCode.decode(text)
	if not str(result["error"]).is_empty():
		_disarm_reset()
		var message: Array = CODE_ERRORS[result["error"]]
		_note.text = _t(message[0], message[1])
		return
	if result != _pasted:
		_disarm_reset()
		_pasted = result
		_paste_button.text = _t("ui.dev.paste_confirm", "한 번 더 누르면 적용")
		_note.text = _t("ui.dev.code_ready", "코드에 값 %d개가 있습니다. 적용하면 지금 바꿔 둔 값은 사라집니다.") % (result["values"] as Dictionary).size() + _get_skipped_text(result)
		return
	_disarm_reset()
	_hud.replace_balance_values(result["values"])
	_note.text = _t("ui.dev.code_applied", "코드의 값 %d개를 적용했습니다.") % (result["values"] as Dictionary).size() + _get_skipped_text(result)
	_rebuild()


func _get_skipped_text(result: Dictionary) -> String:
	return "" if int(result["skipped"]) == 0 else " " + _t("ui.dev.code_skipped", "이 버전에 없는 값 %d개는 건너뜁니다.") % int(result["skipped"])


## 애써 맞춘 값이 한 번의 실수로 사라지지 않게 두 번 눌러야 지운다.
func _on_reset_pressed() -> void:
	if not _is_reset_armed:
		_disarm_reset()
		_is_reset_armed = true
		_reset_button.text = _t("ui.dev.reset_confirm", "한 번 더 누르면 초기화")
		return
	_disarm_reset()
	_hud.reset_balance_values()


func _disarm_reset() -> void:
	_is_reset_armed = false
	_reset_button.text = _t("ui.dev.reset", "모두 기본값으로")
	_pasted = {}
	_paste_button.text = _t("ui.dev.paste", "코드 붙여넣기")
