class_name SurvivalHud
extends CanvasLayer
## BeAloneReborn 3차 생존 HUD 오버레이 (좌상단 상태 패널 + 우상단 인벤토리/일차 조작 패널).
##
## 설계 원칙:
## - 화면 좌상단·우상단에만 컴팩트 패널을 배치하고 중앙 영역은 MOUSE_FILTER_IGNORE로 비워
##   아래 HexMapView의 헥스 타일 클릭·호버를 가리지 않는다.
## - GameState 시그널(ap_changed, inventory_changed, vitals_changed, day_advanced)은
##   존재하는 것만 안전하게 연결하며, Autoload GameState가 없어도 크래시 나지 않는다.

const PANEL_MARGIN: float = 14.0
const LEFT_PANEL_WIDTH: float = 240.0
const RIGHT_PANEL_WIDTH: float = 280.0
const TEST_CARD_POOL: Array[String] = [
	"branch",
	"water_bottle",
	"canned_food",
	"bandage",
	"scrap_knife",
]

const COLOR_OK: Color = Color(0.55, 0.90, 0.62, 1.0)
const COLOR_WARN: Color = Color(0.98, 0.45, 0.38, 1.0)
const COLOR_MUTED: Color = Color(0.75, 0.78, 0.84, 1.0)

@export var auto_bind_sibling_map_view: bool = true

var _game_state: Node = null
var _hex_map_view: Node = null
var _ui_built: bool = false
var _next_test_card_seq: int = 1

var _root_control: Control = null
var _day_label: Label = null
var _ap_label: Label = null
var _hp_label: Label = null
var _stress_label: Label = null
var _hunger_label: Label = null
var _thirst_label: Label = null

var _cards_label: Label = null
var _move_warning_label: Label = null
var _recent_cards_label: Label = null
var _feedback_label: Label = null

var _add_one_button: Button = null
var _remove_one_button: Button = null
var _add_five_button: Button = null
var _fill_over_limit_button: Button = null
var _clear_cards_button: Button = null
var _next_day_button: Button = null


func _ready() -> void:
	_build_ui()
	if _game_state == null:
		_bind_game_state(_find_autoload_game_state())
	if auto_bind_sibling_map_view and _hex_map_view == null:
		_bind_hex_map_view(_find_sibling_hex_map_view())
	refresh_from_state()


func _exit_tree() -> void:
	_unbind_game_state()
	_unbind_hex_map_view()


# ==============================================================================
# 외부 연동 / 주입 API (테스트 및 씬 연결용)
# ==============================================================================
func set_game_state(game_state: Node) -> void:
	_bind_game_state(game_state)
	refresh_from_state()


func get_game_state() -> Node:
	return _game_state


func bind_hex_map_view(map_view: Node) -> void:
	_bind_hex_map_view(map_view)


func refresh_from_state() -> void:
	if not _ui_built:
		return

	if _game_state == null or not is_instance_valid(_game_state):
		_day_label.text = "Day: -"
		_ap_label.text = "AP: - / -"
		_hp_label.text = "HP: - / -"
		_stress_label.text = "Stress: - / -"
		_hunger_label.text = "Hunger: - / -"
		_thirst_label.text = "Thirst: - / -"
		_cards_label.text = "Cards: - / 40"
		_move_warning_label.text = "경고: GameState 미연결"
		_move_warning_label.add_theme_color_override("font_color", COLOR_WARN)
		_recent_cards_label.text = "최근 카드: 없음"
		_set_controls_enabled(false, 0)
		return

	var current_day: int = int(_game_state.get("day"))
	var current_ap: int = int(_game_state.get("current_ap"))
	var max_ap: int = int(_game_state.get("max_ap"))
	_update_day_display(current_day)
	_update_ap_display(current_ap, max_ap)

	if _game_state.has_method("get_vitals"):
		var vitals: Variant = _game_state.call("get_vitals")
		if vitals is Dictionary:
			_update_vitals_display(vitals as Dictionary)

	var card_count: int = 0
	var max_cards: int = 40
	var is_over_limit: bool = false
	if _game_state.has_method("get_card_count"):
		card_count = int(_game_state.call("get_card_count"))
	if _game_state.has_method("get_card_limit"):
		max_cards = int(_game_state.call("get_card_limit"))
	if _game_state.has_method("can_move_with_inventory"):
		is_over_limit = not bool(_game_state.call("can_move_with_inventory"))
	else:
		is_over_limit = card_count > max_cards
	_update_inventory_display(card_count, max_cards, is_over_limit)


# ==============================================================================
# 테스트용 카드 조작 및 일차 전환
# ==============================================================================
func add_test_card(allow_overflow: bool = true) -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		_set_feedback("GameState가 없어 카드를 추가할 수 없습니다.", COLOR_WARN)
		return false
	if not _game_state.has_method("add_card"):
		return false

	var base_id: String = TEST_CARD_POOL[(_next_test_card_seq - 1) % TEST_CARD_POOL.size()]
	var card: Dictionary = {
		"id": "%s_%d" % [base_id, _next_test_card_seq],
	}
	var added: bool = bool(_game_state.call("add_card", card, allow_overflow))
	if added:
		_next_test_card_seq += 1
		_set_feedback("카드 추가: %s" % str(card["id"]), COLOR_MUTED)
	return added


func add_test_cards(count: int, allow_overflow: bool = true) -> int:
	if count <= 0:
		return 0
	var added_count: int = 0
	for _i: int in range(count):
		if add_test_card(allow_overflow):
			added_count += 1
		else:
			break
	if added_count > 0:
		_set_feedback("테스트 카드 +%d장 추가" % added_count, COLOR_MUTED)
	return added_count


func fill_to_over_limit() -> int:
	if _game_state == null or not is_instance_valid(_game_state):
		_set_feedback("GameState가 없어 초과 테스트를 실행할 수 없습니다.", COLOR_WARN)
		return 0

	var current_count: int = int(_game_state.call("get_card_count")) if _game_state.has_method("get_card_count") else 0
	var card_limit: int = int(_game_state.call("get_card_limit")) if _game_state.has_method("get_card_limit") else 40
	var target_count: int = card_limit + 1
	var needed: int = target_count - current_count
	if needed <= 0:
		_set_feedback("이미 %d장 초과 상태입니다 (%d/%d)" % [card_limit, current_count, card_limit], COLOR_WARN)
		return 0

	var added_count: int = add_test_cards(needed, true)
	if added_count > 0:
		_set_feedback("초과 테스트: %d/%d장 (이동 차단 상태)" % [current_count + added_count, card_limit], COLOR_WARN)
	return added_count


func remove_last_card() -> bool:
	if _game_state == null or not is_instance_valid(_game_state):
		_set_feedback("GameState가 없어 카드를 제거할 수 없습니다.", COLOR_WARN)
		return false
	if not _game_state.has_method("get_card_count") or not _game_state.has_method("remove_card_at"):
		return false

	var count: int = int(_game_state.call("get_card_count"))
	if count <= 0:
		return false

	var removed: Variant = _game_state.call("remove_card_at", count - 1)
	if removed is Dictionary and not (removed as Dictionary).is_empty():
		var removed_id: String = str((removed as Dictionary).get("id", "card"))
		_set_feedback("카드 제거: %s" % removed_id, COLOR_MUTED)
		return true
	return false


func clear_cards() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		return
	if _game_state.has_method("clear_cards"):
		_game_state.call("clear_cards")
		_set_feedback("인벤토리 카드 전체 비움", COLOR_MUTED)


func trigger_next_day() -> int:
	if _game_state == null or not is_instance_valid(_game_state):
		_set_feedback("GameState가 없어 일차를 넘길 수 없습니다.", COLOR_WARN)
		return -1
	if not _game_state.has_method("advance_day"):
		return -1

	var next_day: int = int(_game_state.call("advance_day"))
	refresh_from_state()
	_set_feedback("Day %d 시작 (AP 회복)" % next_day, COLOR_OK)
	return next_day


# ==============================================================================
# UI 구성 (좌상단 상태 패널 + 우상단 인벤토리/조작 패널)
# ==============================================================================
func _build_ui() -> void:
	if _ui_built:
		return

	_root_control = Control.new()
	_root_control.name = "HudRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_control)

	_build_left_status_panel()
	_build_right_control_panel()

	_ui_built = true


func _build_left_status_panel() -> void:
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.name = "StatusPanel"
	left_panel.anchor_left = 0.0
	left_panel.anchor_top = 0.0
	left_panel.anchor_right = 0.0
	left_panel.anchor_bottom = 0.0
	left_panel.offset_left = PANEL_MARGIN
	left_panel.offset_top = PANEL_MARGIN
	left_panel.offset_right = PANEL_MARGIN + LEFT_PANEL_WIDTH
	left_panel.custom_minimum_size = Vector2(LEFT_PANEL_WIDTH, 0.0)
	left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	left_panel.add_theme_stylebox_override("panel", _create_panel_style())
	_root_control.add_child(left_panel)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	left_panel.add_child(content)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	content.add_child(header_row)

	_day_label = _create_label("Day: 1")
	_day_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_day_label)

	_ap_label = _create_label("AP: 4 / 4")
	header_row.add_child(_ap_label)

	content.add_child(HSeparator.new())

	var vitals_grid: GridContainer = GridContainer.new()
	vitals_grid.columns = 2
	vitals_grid.add_theme_constant_override("h_separation", 10)
	vitals_grid.add_theme_constant_override("v_separation", 4)
	content.add_child(vitals_grid)

	_hp_label = _create_label("HP: 100 / 100")
	_stress_label = _create_label("Stress: 0 / 100")
	_hunger_label = _create_label("Hunger: 100 / 100")
	_thirst_label = _create_label("Thirst: 100 / 100")
	vitals_grid.add_child(_hp_label)
	vitals_grid.add_child(_stress_label)
	vitals_grid.add_child(_hunger_label)
	vitals_grid.add_child(_thirst_label)


func _build_right_control_panel() -> void:
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.name = "InventoryActionPanel"
	right_panel.anchor_left = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_bottom = 0.0
	right_panel.offset_left = -(RIGHT_PANEL_WIDTH + PANEL_MARGIN)
	right_panel.offset_top = PANEL_MARGIN
	right_panel.offset_right = -PANEL_MARGIN
	right_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_panel.custom_minimum_size = Vector2(RIGHT_PANEL_WIDTH, 0.0)
	right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	right_panel.add_theme_stylebox_override("panel", _create_panel_style())
	_root_control.add_child(right_panel)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	right_panel.add_child(content)

	_cards_label = _create_label("Cards: 0 / 40")
	content.add_child(_cards_label)

	_move_warning_label = _create_label("이동 가능 (40장 이하)")
	_move_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_move_warning_label)

	_recent_cards_label = _create_label("최근 카드: 없음")
	_recent_cards_label.add_theme_color_override("font_color", COLOR_MUTED)
	_recent_cards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_recent_cards_label)

	var card_row_primary: HBoxContainer = HBoxContainer.new()
	card_row_primary.add_theme_constant_override("separation", 6)
	content.add_child(card_row_primary)

	_add_one_button = _create_button("+1", _on_add_one_pressed)
	_remove_one_button = _create_button("-1", _on_remove_one_pressed)
	_add_five_button = _create_button("+5", _on_add_five_pressed)
	card_row_primary.add_child(_add_one_button)
	card_row_primary.add_child(_remove_one_button)
	card_row_primary.add_child(_add_five_button)

	var card_row_overflow: HBoxContainer = HBoxContainer.new()
	card_row_overflow.add_theme_constant_override("separation", 6)
	content.add_child(card_row_overflow)

	_fill_over_limit_button = _create_button("41장 초과 테스트", _on_fill_over_limit_pressed)
	_clear_cards_button = _create_button("Clear", _on_clear_cards_pressed)
	card_row_overflow.add_child(_fill_over_limit_button)
	card_row_overflow.add_child(_clear_cards_button)

	content.add_child(HSeparator.new())

	_next_day_button = _create_button("Next Day", _on_next_day_pressed)
	content.add_child(_next_day_button)

	_feedback_label = _create_label("인접 노란 타일을 클릭해 이동하세요.")
	_feedback_label.add_theme_color_override("font_color", COLOR_MUTED)
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_feedback_label)


func _create_panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.10, 0.13, 0.88)
	style.border_color = Color(0.32, 0.36, 0.44, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12.0
	style.content_margin_top = 10.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 10.0
	return style


func _create_label(initial_text: String) -> Label:
	var label: Label = Label.new()
	label.text = initial_text
	return label


func _create_button(text: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	return button


func _set_controls_enabled(has_state: bool, card_count: int) -> void:
	if not _ui_built:
		return
	_add_one_button.disabled = not has_state
	_add_five_button.disabled = not has_state
	_fill_over_limit_button.disabled = not has_state
	_remove_one_button.disabled = (not has_state) or (card_count <= 0)
	_clear_cards_button.disabled = (not has_state) or (card_count <= 0)
	_next_day_button.disabled = not has_state


# ==============================================================================
# 표시 갱신
# ==============================================================================
func _update_day_display(day_value: int) -> void:
	if _day_label != null:
		_day_label.text = "Day: %d" % day_value


func _update_ap_display(current_ap: int, max_ap: int) -> void:
	if _ap_label == null:
		return
	_ap_label.text = "AP: %d / %d" % [current_ap, max_ap]
	_ap_label.add_theme_color_override("font_color", COLOR_WARN if current_ap <= 0 else COLOR_OK)


func _update_vitals_display(vitals: Dictionary) -> void:
	if not _ui_built:
		return
	_hp_label.text = "HP: %d / %d" % [int(vitals.get("hp", 0)), int(vitals.get("max_hp", 100))]
	_stress_label.text = "Stress: %d / %d" % [int(vitals.get("stress", 0)), int(vitals.get("max_stress", 100))]
	_hunger_label.text = "Hunger: %d / %d" % [int(vitals.get("hunger", 0)), int(vitals.get("max_hunger", 100))]
	_thirst_label.text = "Thirst: %d / %d" % [int(vitals.get("thirst", 0)), int(vitals.get("max_thirst", 100))]


func _update_inventory_display(card_count: int, max_cards: int, is_over_limit: bool) -> void:
	if not _ui_built:
		return

	var can_move: bool = not is_over_limit
	if _game_state != null and is_instance_valid(_game_state) and _game_state.has_method("can_move_with_inventory"):
		can_move = bool(_game_state.call("can_move_with_inventory"))

	_cards_label.text = "Cards: %d / %d" % [card_count, max_cards]
	if can_move:
		_cards_label.add_theme_color_override("font_color", Color.WHITE)
		_move_warning_label.text = "이동 가능 (%d장 이하)" % max_cards
		_move_warning_label.add_theme_color_override("font_color", COLOR_OK)
	else:
		_cards_label.add_theme_color_override("font_color", COLOR_WARN)
		_move_warning_label.text = "이동 차단: %d장 초과 (%d장 제거 필요)" % [max_cards, card_count - max_cards]
		_move_warning_label.add_theme_color_override("font_color", COLOR_WARN)

	_update_recent_cards_preview()
	_set_controls_enabled(_game_state != null and is_instance_valid(_game_state), card_count)


func _update_recent_cards_preview() -> void:
	if _recent_cards_label == null:
		return
	if _game_state == null or not is_instance_valid(_game_state) or not _game_state.has_method("get_cards"):
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var cards_variant: Variant = _game_state.call("get_cards")
	if not (cards_variant is Array):
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var cards: Array = cards_variant as Array
	if cards.is_empty():
		_recent_cards_label.text = "최근 카드: 없음"
		return

	var preview_ids: PackedStringArray = PackedStringArray()
	var start_idx: int = maxi(0, cards.size() - 3)
	for i: int in range(start_idx, cards.size()):
		if cards[i] is Dictionary:
			preview_ids.append(str((cards[i] as Dictionary).get("id", "?")))
	_recent_cards_label.text = "최근 카드: %s" % ", ".join(preview_ids)


func _set_feedback(message: String, color: Color) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = message
	_feedback_label.add_theme_color_override("font_color", color)


# ==============================================================================
# 시그널 연결 및 콜백 (존재하는 시그널만 안전 구독)
# ==============================================================================
func _find_autoload_game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _find_sibling_hex_map_view() -> Node:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return null
	for child: Node in parent_node.get_children():
		if child == self:
			continue
		if child.has_signal("player_moved") and child.has_signal("move_rejected"):
			return child
	return null


func _bind_game_state(state: Node) -> void:
	_unbind_game_state()
	_game_state = state if (state != null and is_instance_valid(state)) else null
	if _game_state == null:
		return

	if _game_state.has_signal("ap_changed") and not _game_state.is_connected("ap_changed", _on_ap_changed):
		_game_state.connect("ap_changed", _on_ap_changed)
	if _game_state.has_signal("inventory_changed") and not _game_state.is_connected("inventory_changed", _on_inventory_changed):
		_game_state.connect("inventory_changed", _on_inventory_changed)
	if _game_state.has_signal("vitals_changed") and not _game_state.is_connected("vitals_changed", _on_vitals_changed):
		_game_state.connect("vitals_changed", _on_vitals_changed)
	if _game_state.has_signal("day_advanced") and not _game_state.is_connected("day_advanced", _on_day_advanced):
		_game_state.connect("day_advanced", _on_day_advanced)


func _unbind_game_state() -> void:
	if _game_state == null or not is_instance_valid(_game_state):
		_game_state = null
		return

	if _game_state.has_signal("ap_changed") and _game_state.is_connected("ap_changed", _on_ap_changed):
		_game_state.disconnect("ap_changed", _on_ap_changed)
	if _game_state.has_signal("inventory_changed") and _game_state.is_connected("inventory_changed", _on_inventory_changed):
		_game_state.disconnect("inventory_changed", _on_inventory_changed)
	if _game_state.has_signal("vitals_changed") and _game_state.is_connected("vitals_changed", _on_vitals_changed):
		_game_state.disconnect("vitals_changed", _on_vitals_changed)
	if _game_state.has_signal("day_advanced") and _game_state.is_connected("day_advanced", _on_day_advanced):
		_game_state.disconnect("day_advanced", _on_day_advanced)
	_game_state = null


func _bind_hex_map_view(map_view: Node) -> void:
	_unbind_hex_map_view()
	_hex_map_view = map_view if (map_view != null and is_instance_valid(map_view)) else null
	if _hex_map_view == null:
		return

	if _hex_map_view.has_signal("player_moved") and not _hex_map_view.is_connected("player_moved", _on_map_player_moved):
		_hex_map_view.connect("player_moved", _on_map_player_moved)
	if _hex_map_view.has_signal("move_rejected") and not _hex_map_view.is_connected("move_rejected", _on_map_move_rejected):
		_hex_map_view.connect("move_rejected", _on_map_move_rejected)


func _unbind_hex_map_view() -> void:
	if _hex_map_view == null or not is_instance_valid(_hex_map_view):
		_hex_map_view = null
		return

	if _hex_map_view.has_signal("player_moved") and _hex_map_view.is_connected("player_moved", _on_map_player_moved):
		_hex_map_view.disconnect("player_moved", _on_map_player_moved)
	if _hex_map_view.has_signal("move_rejected") and _hex_map_view.is_connected("move_rejected", _on_map_move_rejected):
		_hex_map_view.disconnect("move_rejected", _on_map_move_rejected)
	_hex_map_view = null


func _on_ap_changed(current_ap: int, max_ap: int) -> void:
	_update_ap_display(current_ap, max_ap)


func _on_inventory_changed(card_count: int, max_cards: int, is_over_limit: bool) -> void:
	_update_inventory_display(card_count, max_cards, is_over_limit)


func _on_vitals_changed(vitals: Dictionary) -> void:
	_update_vitals_display(vitals)


func _on_day_advanced(new_day: int) -> void:
	_update_day_display(new_day)


func _on_map_player_moved(coord: Vector2i) -> void:
	_set_feedback("이동 완료: (%d, %d)" % [coord.x, coord.y], COLOR_OK)


func _on_map_move_rejected(_coord: Vector2i, reason: StringName) -> void:
	match reason:
		&"inventory_over_limit":
			_set_feedback("이동 차단: 카드 40장 초과", COLOR_WARN)
		&"insufficient_ap":
			_set_feedback("이동 차단: AP 부족 (Next Day 필요)", COLOR_WARN)
		&"impassable":
			_set_feedback("이동 불가: 통행 불가 지형", COLOR_WARN)
		&"not_adjacent":
			_set_feedback("이동 불가: 인접 헥스만 이동 가능", COLOR_MUTED)
		_:
			pass


func _on_add_one_pressed() -> void:
	add_test_card(true)


func _on_remove_one_pressed() -> void:
	remove_last_card()


func _on_add_five_pressed() -> void:
	add_test_cards(5, true)


func _on_fill_over_limit_pressed() -> void:
	fill_to_over_limit()


func _on_clear_cards_pressed() -> void:
	clear_cards()


func _on_next_day_pressed() -> void:
	trigger_next_day()
