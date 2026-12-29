class_name DevPanel
extends ColorRect
## 관리자 화면(개발자 모드). 확률, 비용, 얻는 물건, 적의 수치를 게임 안에서 바꾼다. 값의 저장과 적용은 SurvivalHud가 한다.
## 단일 수치는 GameState.BALANCE_PARAMS에서, 표 값은 규칙의 기본 표에서 읽으므로 표에 항목을 더하면 화면에도 나온다.

const TABS: Array = [["event", "이벤트"], ["loot", "얻는 물건"], ["enemy", "적"], ["gear", "장비"], ["item", "음식·약"], ["survival", "생존"], ["ending", "엔딩"]]
const CHOICE_CHANCES: Array = [[["relic"], "ui.dev.relic", "유물 확률(%)"], [["approach"], "ui.dev.approach", "적이 다가올 확률(%)"], [["trap", "chance"], "ui.dev.trap", "함정 확률(%)"]]
const CODE_ERRORS: Dictionary = {
	TuningCode.ERROR_NOT_FOUND: ["ui.dev.code_not_found", "복사해 둔 코드가 없습니다. WC로 시작하는 코드를 복사한 뒤 다시 눌러 주세요."],
	TuningCode.ERROR_VERSION: ["ui.dev.code_version", "다른 버전의 게임에서 만든 코드라서 쓸 수 없습니다. 지금 값은 그대로입니다."],
	TuningCode.ERROR_BROKEN: ["ui.dev.code_broken", "코드가 잘렸거나 글자가 바뀌었습니다. 전체를 다시 복사해 주세요. 지금 값은 그대로입니다."],
}
const FILE_FILTERS: PackedStringArray = ["*.txt,*.md;WildCamp;text/plain,text/markdown"]
const ADDED_WEIGHT: int = 10 # 표에 없던 물건을 더할 때의 비중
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
var _open_button: Button = null
var _pasted: Dictionary = {} # 한 번 더 누르면 적용할 코드나 파일의 내용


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
	head.add_child(_create_button(_t("ui.dev.file_save", "파일 저장"), _on_save_pressed))
	_open_button = _create_button(_t("ui.dev.file_open", "파일 열기"), _on_open_pressed)
	head.add_child(_open_button)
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
		"survival":
			_build_growth_rows()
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
	var rolls: Dictionary = EventRolls.get_base()
	var id: StringName = (ids + rolls.keys())[_add_picker(ids.map(func(key: StringName) -> String: return tr(str(events[key]["title"]))) + rolls.keys().map(_get_roll_title))]
	if rolls.has(id):
		_build_roll(id)
		return
	var def: Dictionary = events[id]
	_add_info(tr(str(def["description"])))
	_add_info(_format_event_features(id, def))
	_add_table_number(_t("ui.dev.event_weight", "나오는 비중"), "event", events, [id, "weight"])
	_add_event_random_toggle(id)
	if ForagingSystem.EVENT_CHECKS.has(id):
		_add_item_counts(_t("ui.dev.roll_items", "판정에 더하는 물건"), "check/%s/items" % id, ForagingSystem.EVENT_CHECKS[id]["items"])
	for choice: StringName in def["choices"]:
		var meta: Dictionary = def["choices"][choice]
		var base: Array = [id, "choices", choice]
		_add_heading(tr(str(meta["label"])))
		_add_info(_format_choice_features(id, choice, meta))
		if bool(meta.get("check", false)):
			_add_roll_editor("event/%s" % "/".join(base) if meta.has("dc") else "check/%s" % id, func() -> Dictionary: return _hud._ensure_foraging_system().roll_map_event_offer(ForagingSystem.NO_COORD, &"dev", id), choice)
		var grid: GridContainer = _add_grid()
		for key: String in EventChoices.EFFECT_KEYS: # 정신력은 화면에 보이는 부호로 적는다
			_add_table_number(tr(EventChoices.EFFECT_LABELS[key]), "event", events, base + ["effect", key], -1.0 if key == "stress" else 1.0, grid)
		for spec: Array in CHOICE_CHANCES:
			if spec[0].size() == 1 or meta.has(spec[0][0]):
				_add_table_number(_t(spec[1], spec[2]), "event", events, base + spec[0], 100.0, grid)
		_add_item_counts(_t("ui.dev.items", "쓰는 물건"), "event/%s/choices/%s/items" % [id, choice], meta.get("items", {}))
		_add_item_counts(_t("ui.dev.needs", "필요한 물건"), "event/%s/choices/%s/needs" % [id, choice], meta.get("needs", {}))
		var grow: String = "event/%s/choices/%s/grow_" % [id, choice]
		_add_stat_picker(grow + "stat", _t("ui.dev.choice_grow_stat", "고르면 오르는 스탯"))
		_add_number(_body, _t("ui.dev.choice_grow_exp", "고르면 얻는 경험"), grow + "exp", StatGrowth.EXP_CHECK_FAIL, 1.0)
		var reward: Dictionary = meta.get("reward", {})
		_add_item_list(_t("ui.dev.cards", "모두 얻는 물건"), "event/%s/choices/%s/reward/cards" % [id, choice], reward.get("cards", []))
		_add_item_list(_t("ui.dev.pool", "이 중 하나"), "event/%s/choices/%s/reward/pool" % [id, choice], reward.get("pool", []))


func _get_roll_title(id: StringName) -> String:
	var title: String = tr(str(EventRolls.get_base()[id]["title"]))
	return "%s · %s" % [title, _t("ui.dev.deep", "심층 수색")] if String(id).begins_with(EventRolls.DEEP_PREFIX) else title


## 맵 이벤트 표에 없는 판정: 엔딩 이야기, 동료의 다툼, 사냥, 심층 수색
func _build_roll(id: StringName) -> void:
	_hud._ensure_foraging_system()
	var info: String = _t("ui.dev.info_deep", "특수 건물을 샅샅이 뒤질 때의 판정입니다. 성공하면 희귀한 물건을 4~6개 얻습니다.")
	if String(id).begins_with(EventRolls.HUNT_PREFIX):
		info = _t("ui.dev.info_hunt", "발자국 끝에서 동물을 만났을 때의 판정입니다. 개와 함께 있거나 총을 들면 더 쉬워집니다.")
	else:
		for story: Dictionary in [EndingSystem.STORY_EVENTS, CompanionSystem.EVENTS]:
			if story.has(id):
				info = tr(str(story[id]["description"]))
	_add_info(info)
	_add_item_counts(_t("ui.dev.roll_items", "판정에 더하는 물건"), "roll/%s/items" % id, EventRolls.get_base()[id]["items"])
	_add_heading(_get_roll_title(id))
	_add_roll_editor("roll/%s" % id, func() -> Dictionary: return {"choices": {&"risky": {"check": true}}, "check_type": id, "check_options": EventRolls.build(id, _hud._game_state, "")}, &"risky")


## 판정 하나: 주사위로 정할지 확률을 고정할지, 스탯, 목표. 맨 아래에 지금 능력치로 계산한 실제 확률을 적는다.
func _add_roll_editor(base: String, get_offer: Callable, choice: StringName) -> void:
	var pct_path: String = base + "/success_pct"
	var is_fixed: bool = int(_get_value(pct_path, EventRolls.NO_FIXED_PCT)) >= 0
	var odds: Label = _create_label("", 15)
	odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	odds.name = "Odds_%s" % choice
	var refresh: Callable = func() -> void:
		if is_fixed and int(_get_value(pct_path, EventRolls.NO_FIXED_PCT)) < 0: # 0보다 내리면 주사위로 돌아가지 않고 0%에 머문다
			_store(pct_path, 0.0, EventRolls.NO_FIXED_PCT)
			return
		var offer: Dictionary = get_offer.call()
		odds.text = _t("ui.dev.odds", "지금 능력치로 성공 %d%%") % _hud._get_event_success_pct(offer, choice)
		if not EventRolls.is_fixed(EventChoices.get_check_options(offer, choice)):
			odds.text += " · " + _hud._format_event_check_preview(offer, choice)
	var row: HBoxContainer = _add_labeled_row(_t("ui.dev.roll_mode", "성공을 정하는 방법"), is_fixed)
	var mode: Button = _create_button(_t("ui.dev.roll_fixed", "고정 확률") if is_fixed else _t("ui.dev.roll_dice", "주사위"), func() -> void:
		_store(pct_path, EventRolls.NO_FIXED_PCT if is_fixed else maxi(0, _hud._get_event_success_pct(get_offer.call(), choice)), EventRolls.NO_FIXED_PCT))
	mode.name = "RollMode_%s" % choice
	mode.custom_minimum_size.x = 170.0
	row.add_child(mode)
	if is_fixed:
		_add_number(_body, _t("ui.dev.success_pct", "성공 확률(%)"), pct_path, EventRolls.NO_FIXED_PCT, 5, 1.0, refresh)
	else:
		_add_stat_picker(base + "/stat")
		var dc_path: String = "survivor_dc" if base == "roll/%s" % EndingSystem.EVENT_SURVIVORS else base + "/dc"
		_add_number(_body, _t("ui.dev.event_dc", "판정 목표"), dc_path, _get_default(dc_path), 1, 1.0, refresh)
	_body.add_child(odds)
	refresh.call()


## 행동마다 오르는 스탯과 경험
func _build_growth_rows() -> void:
	_add_heading(_t("ui.dev.growth_actions", "행동별 성장"))
	for action: StringName in StatGrowth.ACTIONS:
		var spec: Dictionary = StatGrowth.ACTIONS[action]
		_add_info(tr(str(spec["label"])))
		_add_stat_picker("growth/%s/stat" % action, _t("ui.dev.growth_stat", "오르는 스탯"))
		var path: String = "growth/%s/exp" % action
		_add_number(_body, _t("ui.dev.growth_exp", "경험"), path, int(spec["exp"]), 1.0)


func _add_stat_picker(path: String, label: String = "") -> void:
	var stats: Array = TuningRanges.get_stat_options(path)
	var default_value: String = TuningRanges.get_default(path)
	var current: String = _get_value(path, default_value)
	var option: OptionButton = _create_option()
	option.name = "Stat_%s" % path.replace("/", "_")
	option.size_flags_horizontal = Control.SIZE_SHRINK_END
	for stat: String in stats:
		option.add_item(_t("ui.dev.growth_none", "없음") if stat.is_empty() and path.ends_with("/grow_stat") else _get_stat_name(stat))
	option.select(stats.find(current))
	option.item_selected.connect(func(index: int) -> void: _store(path, stats[index], default_value))
	_add_labeled_row(label if not label.is_empty() else _t("ui.dev.roll_stat", "판정에 쓰는 스탯"), current != default_value).add_child(option)


func _get_stat_name(stat: String) -> String:
	if stat.is_empty():
		return _t("ui.dev.stat_same", "이벤트와 같음")
	return _t("ui.dev.stat_auto", "조사·손재주 중 높은 쪽") if stat == EventRolls.STAT_AUTO else _t("ui.stat.%s" % stat, stat)


# ------------------------------------------------------------------------------
# 이벤트의 특징. 표에서 바로 뽑으므로 이벤트를 고치면 설명도 함께 바뀐다.
# ------------------------------------------------------------------------------
func _format_event_features(id: StringName, def: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray([_t("ui.dev.info_threat", "위험도 %s") % tr(ForagingSystem.EVENT_THREAT_LABELS[def["threat"]])])
	var sources: PackedStringArray = PackedStringArray()
	for from: StringName in EventStory.LINKS:
		for choice: StringName in EventStory.LINKS[from]:
			for outcome: String in EventStory.LINKS[from][choice]:
				var title: String = tr(str(ForagingSystem.MAP_EVENTS[from]["title"]))
				if EventStory.LINKS[from][choice][outcome][0] == id and not sources.has(title):
					sources.append(title)
	if not sources.is_empty():
		parts.append(_t("ui.dev.info_from", "앞 이벤트에서 이어짐: %s") % ", ".join(sources))
		parts.append(_t("ui.dev.info_place", "지도에 표시가 생겨 찾아감") if bool(def.get("place", false)) else _t("ui.dev.info_meet", "걷다가 만남"))
	elif ForagingSystem.EVENT_TERRAINS.has(id):
		parts.append(_t("ui.dev.info_terrain", "나오는 곳: %s") % ", ".join((ForagingSystem.EVENT_TERRAINS[id] as Array).map(func(terrain: StringName) -> String: return _t("ui.terrain.%s" % terrain, terrain))))
	else:
		parts.append(_t("ui.dev.info_anywhere", "어디에나 나옴"))
	if def.has("scenes"):
		parts.append(_t("ui.dev.info_scenes", "장면 %d가지") % ((def["scenes"] as Array).size() + 1))
	if bool(def.get("swap", false)):
		parts.append(_t("ui.dev.info_swap", "물건이 비슷한 것으로 가끔 바뀜"))
	if bool(def.get("fixed", false)):
		parts.append(_t("ui.dev.info_fixed", "어느 칸에서나 똑같음"))
	return " · ".join(parts)


func _format_choice_features(id: StringName, choice: StringName, meta: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if bool(meta.get("forced", false)):
		parts.append(_t("ui.dev.info_forced", "피할 수 없음"))
	if bool(meta.get("check", false)):
		var fail: Dictionary = ForagingSystem.get_event_check_fail(id, choice)
		var losses: PackedStringArray = PackedStringArray([tr("얻는 것 없음") if (fail["keep"] as Array).is_empty() else tr("일부만 얻음")])
		for key: String in EventChoices.EFFECT_KEYS:
			if int(fail.get(key, 0)) != 0:
				losses.append(tr("소음 %d단계" % int(fail[key])) if key == "noise" else "%s %+d" % [tr(EventChoices.EFFECT_LABELS[key]), EventChoices.get_shown_amount(key, int(fail[key]))])
		if fail.has("enemy"):
			losses.append(tr("%s 전투" % fail["enemy_label"]))
		parts.append(_t("ui.dev.info_fail", "실패하면 %s") % ", ".join(losses))
	else:
		parts.append(_t("ui.dev.info_sure", "판정 없이 언제나 성공"))
	if meta.has("trap"):
		parts.append(_t("ui.dev.info_trap", "함정이 있을 수 있음"))
	if meta.has("companion"):
		parts.append(_t("ui.dev.info_companion", "동료가 합류"))
	if int(meta.get("trust", 0)) > 0:
		parts.append(_t("ui.dev.info_trust", "생존자 신뢰도 +%d") % int(meta["trust"]))
	var links: Dictionary = (EventStory.LINKS.get(id, {}) as Dictionary).get(choice, {}) as Dictionary
	for outcome: String in links:
		var link: Array = links[outcome]
		parts.append(_t("ui.dev.info_next", "%s일 뒤 이어짐: %s") % [str(link[1]) if link[1] == link[2] else "%d~%d" % [link[1], link[2]], tr(str(ForagingSystem.MAP_EVENTS[link[0]]["title"]))])
	return " · ".join(parts)


func _build_loot_tab() -> void:
	var places: Array = [] # [이름, 표 이름, 표, 키...]
	for terrain: StringName in ForagingSystem.FORAGE_TABLE:
		if bool(ForagingSystem.FORAGE_TABLE[terrain]["forageable"]):
			places.append([_get_place_name("forage", terrain), "forage", ForagingSystem.FORAGE_TABLE, [terrain, "drops"]])
	for poi: StringName in ForagingSystem.POI_DROP_TABLES:
		places.append([_get_place_name("poi", poi), "poi", ForagingSystem.POI_DROP_TABLES, [poi]])
	for type: StringName in SpecialTiles.DROPS:
		places.append([_get_place_name("special", type), "special", SpecialTiles.DROPS, [type]])
	for type: StringName in SpecialTiles.DEEP_DROPS:
		places.append([_get_place_name("deep", type), "deep", SpecialTiles.DEEP_DROPS, [type]])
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
	var removed: Array = ids.filter(func(item_id: String) -> bool: return get_weight.call(item_id) <= 0.0 and _read_or_zero(place[2], place[3] + [item_id]) > 0.0) # 표에 있던 물건 가운데 뺀 것
	ids = ids.filter(func(item_id: String) -> bool: return not removed.has(item_id))
	for item_id: String in ids:
		var row: HBoxContainer = _add_number(_body, ForagingSystem.get_item_label(item_id, false), "%s/%s" % [prefix, item_id], _read_or_zero(place[2], place[3] + [item_id]), 1, 1.0, refresh)
		var share_label: Label = _create_label("", 15)
		share_label.custom_minimum_size.x = 64.0
		share_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(share_label)
		var remove: Button = _create_button("×", _remove_loot.bind("%s/%s" % [prefix, item_id], count_prefix + item_id, _read_or_zero(place[2], place[3] + [item_id])))
		remove.name = "Remove_%s" % item_id
		remove.tooltip_text = _t("ui.dev.remove_item", "이 장소에서 빼기")
		remove.disabled = ids.size() == 1 # 하나는 남아야 채집이 된다
		row.add_child(remove)
		shares.append(func() -> void:
			var total: float = 0.0
			for id: String in ids:
				total += get_weight.call(id)
			share_label.text = "%.0f%%" % (get_weight.call(item_id) * 100.0 / maxf(total, 1.0)))
	refresh.call()
	var put_back: Callable = func(item_id: String) -> void:
		var default_weight: float = _read_or_zero(place[2], place[3] + [item_id])
		_store("%s/%s" % [prefix, item_id], default_weight if default_weight > 0.0 else float(ADDED_WEIGHT), default_weight)
	if not removed.is_empty():
		var flow: HFlowContainer = _add_flow(_t("ui.dev.removed", "뺀 물건 (누르면 되돌림)"), true)
		for item_id: String in removed:
			flow.add_child(_create_button("+ %s" % ForagingSystem.get_item_label(item_id, false), put_back.bind(item_id)))
	_add_item_adder(_body, ids, put_back)

	_add_heading(_t("ui.dev.loot_count", "한 번에 나오는 개수의 확률(%) · 나머지는 1개"))
	var grid: GridContainer = _add_grid()
	for item_id: String in ids:
		for count: int in ForagingSystem.EXTRA_COUNTS:
			_add_number(grid, _t("ui.dev.loot_count_item", "%s %d개") % [tr(ForagingSystem.get_item_label(item_id, false)), count], "%s%s/%d" % [count_prefix, item_id, count], ForagingSystem.get_default_count_chance("%s/%s" % [place[1], place[3][0]], item_id, count), 10)


## 표에 있던 물건은 비중을 0으로, 더했던 물건은 바꾼 값을 지워 없앤다. 개수 확률도 함께 되돌린다.
func _remove_loot(path: String, count_base: String, default_weight: float) -> void:
	for count: int in ForagingSystem.EXTRA_COUNTS:
		var count_path: String = "%s/%d" % [count_base, count]
		if _hud.get_balance_overrides().has(count_path):
			_hud.set_tuning_value(count_path, TuningRanges.get_default(count_path), TuningRanges.get_default(count_path))
	_store(path, 0.0, default_weight)


func _get_place_name(table: String, place: StringName) -> String:
	if table in ["forage", "poi"]:
		return _t("ui.%s.%s" % ["terrain" if table == "forage" else "poi", place], place)
	var title: String = tr(str(SpecialTiles.TYPES[place]["label"]))
	return "%s · %s" % [title, _t("ui.dev.deep", "심층 수색")] if table == "deep" else title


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


## 난이도에 따라 달라지는 값까지 아는 기본값
func _get_default(path: String) -> Variant:
	return _hud.get_balance_default(path) if GameStateScript.BALANCE_PARAMS.has(path) else TuningRanges.get_default(path)


func _store(path: String, value: Variant, default_value: Variant) -> void:
	_disarm_reset()
	_hud.set_tuning_value(path, value, default_value)
	_rebuild()


func _add_row(parent: Container) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _add_labeled_row(text: String, is_changed: bool) -> HBoxContainer:
	var row: HBoxContainer = _add_row(_body)
	var label: Label = _create_label(text, 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_changed:
		label.add_theme_color_override("font_color", COLOR_CHANGED)
	row.add_child(label)
	return row


func _add_info(text: String) -> void:
	var label: Label = _create_label(text, 14)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.8
	_body.add_child(label)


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


func _add_event_random_toggle(event_id: StringName) -> void:
	var path: String = "event/%s/allow_random" % String(event_id)
	var default_val: int = 1 if ForagingSystem.is_event_random_default(event_id) else 0
	var cur_val: int = int(_get_value(path, default_val))
	var cur_on: bool = cur_val != 0
	var row: HBoxContainer = _add_labeled_row(_t("ui.dev.event_allow_random", "지도 없이 랜덤 등장"), cur_val != default_val)
	var btn: Button = _create_button(_t("ui.dev.event_random_on", "허용 (지도 + 랜덤)") if cur_on else _t("ui.dev.event_random_off", "지도 마커 전용"), func() -> void:
		var next_val: int = 0 if cur_on else 1
		_store(path, next_val, default_val)
		_rebuild()
	)
	btn.name = "EventRandomToggle_%s" % String(event_id)
	btn.custom_minimum_size = Vector2(210.0, 42.0)
	row.add_child(btn)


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
	var weights: Array = ids.map(func(item_id: String) -> float: return float(EventChoices.RARE_WEIGHTS.get(item_id, 1.0)))
	var total: float = weights.reduce(func(sum: float, weight: float) -> float: return sum + weight, 0.0)
	var is_uneven: bool = path.ends_with("/pool") and weights.any(func(weight: float) -> bool: return weight != 1.0) # 드문 물건이 섞이면 하나씩의 확률을 적는다
	for index: int in range(ids.size()):
		var title: String = tr(ForagingSystem.get_item_label(ids[index], false))
		if is_uneven:
			title += " %d%%" % roundi(weights[index] * 100.0 / total)
		flow.add_child(_create_button("%s  ×" % title, func() -> void:
			var next: Array = ids.duplicate()
			next.remove_at(index)
			_store(path, next, default_ids)))
	if ids.size() < TuningRanges.MAX_LIST_ITEMS:
		_add_item_adder(flow, [], func(item_id: String) -> void: _store(path, ids + [item_id], default_ids))


## 물건과 개수. 0개로 줄이면 빠진다.
## 물건이나 종류(ItemKinds)마다 수를 정하는 목록. 쓰는 물건과 필요한 물건이 둘 이상이면 모두 필요한지(AND) 하나면 되는지(OR)도 고른다.
func _add_item_counts(text: String, prefix: String, defaults: Dictionary) -> void:
	var ids: Array = defaults.keys()
	for path: String in _hud.get_balance_overrides():
		if path.begins_with(prefix + "/") and not ids.has(path.get_file()) and not TuningRanges.get_limits(path).is_empty():
			ids.append(path.get_file())
	_add_item_adder(_add_flow(text, false), ids, func(item_id: String) -> void: _store("%s/%s" % [prefix, item_id], 1, defaults.get(item_id, 0)), true)
	var rows: Array[Control] = [] # AND와 OR을 고르는 줄. 쓰는 물건이 둘 이상일 때만 보인다
	var refresh: Callable = func() -> void:
		var used: Array = ids.filter(func(item_id: String) -> bool: return float(_get_value("%s/%s" % [prefix, item_id], defaults.get(item_id, 0))) > 0.0)
		for row: Control in rows:
			row.visible = used.size() > 1
	for item_id: String in ids:
		_add_number(_body, "    " + _get_item_name(item_id), "%s/%s" % [prefix, item_id], float(defaults.get(item_id, 0)), 1, 1.0, refresh)
	if not prefix.begins_with("event/"): # 판정 보정은 언제나 가장 큰 하나만 더한다
		if not ids.is_empty():
			_add_info(_t("ui.dev.roll_items_info", "가진 것 가운데 보정이 가장 큰 하나만 더해집니다."))
		return
	if ids.size() < 2:
		return
	var path: String = prefix + "_any"
	var default_any: int = int(_get_default(path))
	var is_any: bool = int(_get_value(path, default_any)) == 1
	var mode: Button = _create_button(_t("ui.dev.items_any", "하나만 있으면 됨 (OR)") if is_any else _t("ui.dev.items_all", "모두 필요 (AND)"), func() -> void: _store(path, 0 if is_any else 1, default_any))
	mode.name = "Any_%s" % path.replace("/", "_")
	mode.custom_minimum_size.x = 170.0
	var mode_row: HBoxContainer = _add_labeled_row("    " + _t("ui.dev.items_mode", "여러 개일 때"), int(is_any) != default_any)
	mode_row.add_child(mode)
	rows.append(mode_row)
	refresh.call()


func _get_item_name(id: String) -> String:
	return _t("ui.dev.kind", "%s 종류") % _hud.get_item_or_kind_name(id) if ItemKinds.is_kind(id) else tr(ForagingSystem.get_item_label(id, false))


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


func _add_item_adder(parent: Container, excluded: Array, on_picked: Callable, has_kinds: bool = false) -> void:
	var option: OptionButton = _create_option()
	option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	option.add_item(_t("ui.dev.add_item_kind", "+ 물건이나 종류 추가") if has_kinds else _t("ui.dev.add_item", "+ 물건 추가"))
	var ids: Array = ((ItemKinds.KINDS.keys() if has_kinds else []) + ForagingSystem.load_items_table().keys()).filter(func(id: String) -> bool: return not excluded.has(id))
	for id: String in ids:
		option.add_item(_get_item_name(id))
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
	_offer_values(TuningCode.decode(text), _paste_button)


func _offer_values(result: Dictionary, button: Button) -> void:
	if not str(result["error"]).is_empty():
		_disarm_reset()
		var message: Array = CODE_ERRORS[result["error"]]
		_note.text = _t(message[0], message[1])
		return
	if result != _pasted:
		_disarm_reset()
		_pasted = result
		button.text = _t("ui.dev.paste_confirm", "한 번 더 누르면 적용")
		_note.text = _t("ui.dev.code_ready", "불러올 값은 %d개입니다. 적용하면 지금 바꿔 둔 값은 사라집니다.") % (result["values"] as Dictionary).size() + _get_skipped_text(result)
		return
	_disarm_reset()
	_hud.replace_balance_values(result["values"])
	_note.text = _t("ui.dev.code_applied", "값 %d개를 적용했습니다.") % (result["values"] as Dictionary).size() + _get_skipped_text(result)
	_rebuild()


# 파일: 휴대폰과 PC 모두 운영체제의 파일 창을 쓴다. 안드로이드는 파일 경로 대신 content:// 주소를 주는데 FileAccess가 그대로 읽고 쓴다.
func _on_save_pressed() -> void:
	_disarm_reset()
	_show_file_dialog(DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, save_file)


## 파일을 고르면 무엇이 바뀌는지 먼저 알리고, 같은 버튼을 한 번 더 눌러야 적용한다.
func _on_open_pressed() -> void:
	if not _pasted.is_empty() and _open_button.text != _t("ui.dev.file_open", "파일 열기"):
		_offer_values(_pasted, _open_button)
		return
	_disarm_reset()
	_show_file_dialog(DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, load_file)


func _show_file_dialog(mode: DisplayServer.FileDialogMode, on_picked: Callable) -> void:
	var on_closed: Callable = func(is_ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if is_ok and not paths.is_empty():
			on_picked.call_deferred(paths[0]) # 운영체제의 창이 다른 스레드에서 부를 수 있다
	var filters: PackedStringArray = PackedStringArray() if OS.has_feature("android") and mode == DisplayServer.FILE_DIALOG_MODE_OPEN_FILE else FILE_FILTERS # 메신저로 받은 파일은 종류가 달라져 회색으로 막힐 수 있다
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE) or DisplayServer.file_dialog_show("WildCamp", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), TuningDoc.FILE_NAME, false, mode, filters, on_closed) != OK:
		_note.text = _t("ui.dev.file_unavailable", "이 기기에서는 파일 창을 열 수 없습니다. 코드 복사와 붙여넣기를 써 주세요.")


func save_file(path: String) -> void:
	var titles: Dictionary = {}
	for tab: Array in TABS:
		titles[tab[0]] = _t("ui.dev.tab_%s" % tab[0], tab[1])
	var header: Array = [_t("ui.dev.file_name", "항목"), _t("ui.dev.file_value", "지금 값"), _t("ui.dev.file_default", "기본값"), _t("ui.dev.file_path", "경로")]
	var intro: String = _t("ui.dev.file_intro", "\"지금 값\" 칸만 고쳐서 관리자 화면의 '파일 열기'로 불러오세요. 기본값과 경로 칸은 그대로 두세요. 성공 확률의 -1은 주사위로 정한다는 뜻입니다.")
	var names: PackedStringArray = PackedStringArray(["## %s" % _t("ui.dev.file_names", "물건과 스탯의 이름표"), ""])
	for stat: String in [EventRolls.STAT_AUTO] + ForagingSystem.EVENT_STAT_LABELS.keys():
		names.append("- %s: %s" % [stat, _get_stat_name(stat)])
	for item_id: String in ForagingSystem.load_items_table():
		names.append("- %s: %s" % [item_id, _get_item_name(item_id)])
	for kind: String in ItemKinds.KINDS:
		names.append("- %s: %s (%s)" % [kind, _get_item_name(kind), ", ".join(ItemKinds.KINDS[kind])])
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_note.text = _t("ui.dev.file_error", "파일을 열 수 없습니다. 다른 곳을 골라 주세요.")
		return
	var is_saved: bool = file.store_string(TuningDoc.build(_hud.get_balance_overrides(), titles, intro, header, "\n".join(names), describe, _get_default))
	file.close()
	_note.text = _t("ui.dev.file_saved", "관리자 화면의 값을 파일로 저장했습니다. 바꾼 값은 %d개입니다.") % _hud.get_balance_overrides().size() if is_saved else _t("ui.dev.file_error", "파일을 열 수 없습니다. 다른 곳을 골라 주세요.")


func load_file(path: String) -> void:
	_disarm_reset()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > TuningDoc.MAX_BYTES:
		_note.text = _t("ui.dev.file_error", "파일을 열 수 없습니다. 다른 곳을 골라 주세요.")
		return
	var result: Dictionary = TuningDoc.parse(file.get_buffer(file.get_length()).get_string_from_utf8(), _get_default)
	if not str(result["error"]).is_empty() and result["error"] != TuningCode.ERROR_VERSION:
		_note.text = _t("ui.dev.file_broken", "설정 파일이 아니거나 중간에 잘렸습니다. 지금 값은 그대로입니다.")
		return
	_offer_values(result, _open_button)


## 파일에 적는 항목의 이름. 화면의 이름을 그대로 쓴다.
func describe(path: String) -> String:
	var keys: PackedStringArray = path.split("/")
	var last: String = keys[-1]
	var names: Dictionary = {"weight": ["ui.dev.event_weight", "나오는 비중"], "dc": ["ui.dev.event_dc", "판정 목표"], "stat": ["ui.dev.roll_stat", "판정에 쓰는 스탯"], "success_pct": ["ui.dev.success_pct", "성공 확률(%)"], "ap_cost": ["ui.dev.forage_ap", "채집에 드는 행동"], "traces": ["ui.dev.forage_traces", "남는 흔적"], "relic": ["ui.dev.relic", "유물 확률(%)"], "approach": ["ui.dev.approach", "적이 다가올 확률(%)"], "chance": ["ui.dev.trap", "함정 확률(%)"], "cards": ["ui.dev.cards", "모두 얻는 물건"], "pool": ["ui.dev.pool", "이 중 하나"], "reward_cards": ["ui.dev.enemy_reward", "전리품"], "alert": ["ui.dev.alert_day", "경계가 시작되는 날"], "crisis": ["ui.dev.crisis_day", "위기가 시작되는 날"]}
	for spec: Array in TuningRanges.ENEMY_STATS + TuningRanges.GEAR_FIELDS:
		names[spec[0]] = [spec[1], spec[2]]
	var field: String = _t(names[last][0], names[last][1]) if names.has(last) else (tr(EventChoices.EFFECT_LABELS[last]) if EventChoices.EFFECT_LABELS.has(last) else _get_item_name(last))
	match keys[0]:
		"event", "check", "roll":
			var parts: PackedStringArray = PackedStringArray([_get_roll_title(keys[1]) if keys[0] == "roll" else tr(str(ForagingSystem.MAP_EVENTS[StringName(keys[1])]["title"]))])
			if keys.size() > 4:
				parts.append(tr(str(ForagingSystem.MAP_EVENTS[StringName(keys[1])]["choices"][StringName(keys[3])]["label"])))
			if last in ["items_any", "needs_any"]:
				return " · ".join(parts + PackedStringArray([_t("ui.dev.%s" % last.trim_suffix("_any"), last), _t("ui.dev.items_any_file", "하나만 있으면 됨 (1 = 예, 0 = 모두 필요)")]))
			if keys[-2] in ["items", "needs"]:
				parts.append(_t("ui.dev.%s" % keys[-2], keys[-2]) if keys[0] == "event" else _t("ui.dev.roll_items", "판정에 더하는 물건"))
			return " · ".join(parts + PackedStringArray([field]))
		"count":
			return "%s · %s (%%)" % [_get_place_name(keys[1], keys[2]), _t("ui.dev.loot_count_item", "%s %d개") % [tr(ForagingSystem.get_item_label(keys[3], false)), int(last)]]
		"forage", "poi", "special", "deep":
			return "%s · %s" % [_get_place_name(keys[0], keys[1]), field]
		"enemy", "enemy_share":
			return "%s · %s" % [tr(str(DiceCombat.ENEMY_PRESETS[StringName(keys[1])]["name"])), _t("ui.dev.enemy_share", "나오는 비율(%)") if keys[0] == "enemy_share" else field]
		"gear", "item":
			return "%s · %s" % [tr(ForagingSystem.get_item_label(keys[1], false)), field]
		"scaling":
			return field
	return _t("ui.dev.%s" % path, path)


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
	_open_button.text = _t("ui.dev.file_open", "파일 열기")
