extends Node
## PC 단축키: I는 가방, 1~9는 하단 행동 카드를 보이는 순서대로 누른다. 버튼의 신호를 그대로 내므로 규칙은 버튼과 같다.
## E는 턴 종료이고 두 번 눌러야 끝난다. 전투 중에는 1~5가 전투 버튼(공격, 아이템, 도주, 집중, 다시 굴림)이 된다.
## HUD의 자식으로 붙고, 휴대폰에서는 키도 표식도 없다.

const BAG_KEY: Key = KEY_I
const END_TURN_KEY: Key = KEY_E
const BAG_SLOT: int = -1
const NO_SLOT: int = -2
const END_TURN_SLOT: int = -3
const END_TURN_ARM_MSEC: int = 3000 # 행동력이 없을 때 E를 다시 눌러야 하는 시간
const ACTION_COUNT: int = 9
const BADGE_NAME: String = "KeyBadge"
const BADGE_FONT_SIZE: int = 18
const CARD_BADGE_POS: Vector2 = Vector2(3.0, 20.0) # 왼쪽 위의 행동력 토큰 아래, 그림 왼쪽
const BAG_BADGE_POS: Vector2 = Vector2(5.0, -7.0) # 가방은 토큰이 없으니 왼쪽 위 모서리

var _hud: SurvivalHud = null
var _end_turn_armed_until: int = 0


func _init(hud: SurvivalHud) -> void:
	name = "PcShortcuts"
	_hud = hud


## 가방은 -1, 턴 종료는 -3, 행동 카드는 0부터 센 자리. 단축키가 아니면 -2.
## 한국어나 일본어 입력기가 켜져 있어도 되도록 자판의 자리(physical_keycode)로 본다.
static func get_slot(event: InputEventKey) -> int:
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == BAG_KEY:
		return BAG_SLOT
	if key == END_TURN_KEY:
		return END_TURN_SLOT
	for first: Key in [KEY_1, KEY_KP_1]:
		if key >= first and key < first + ACTION_COUNT:
			return key - first
	return NO_SLOT


static func is_shortcut(event: InputEvent) -> bool:
	return DeviceKind.is_pc() and event is InputEventKey and get_slot(event as InputEventKey) != NO_SLOT


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or not is_shortcut(event):
		return
	var key: InputEventKey = event as InputEventKey
	if key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if press(get_slot(key)):
		get_viewport().set_input_as_handled()


## 단축키 하나를 누른다. 지금 받을 수 없으면 아무 일도 하지 않고 false를 돌려준다.
func press(slot: int) -> bool:
	if _is_typing() or _is_moving():
		return false
	if slot == BAG_SLOT and _is_bag_on_top():
		_hud._bag_close_button.pressed.emit()
		return true
	if slot == END_TURN_SLOT and _hud.is_sleep_summary_visible():
		return _press_button(_hud._sleep_confirm_button)
	if slot == END_TURN_SLOT and _hud.is_end_turn_confirm_visible():
		return _press_button(_hud._end_turn_yes_button)
	if _hud.is_manual_combat_active():
		return slot >= 0 and _press_combat(slot)
	if _hud.is_any_dialog_open() or _hud.has_pending_map_event():
		return false
	if slot == BAG_SLOT:
		return _press_button(_hud._backpack_button)
	if slot == END_TURN_SLOT:
		return _press_end_turn()
	var cards: Array[Button] = get_action_cards()
	if slot >= cards.size():
		return false
	if _press_button(cards[slot]):
		return true
	if not cards[slot].is_visible_in_tree():
		return false
	_hud.toggle_action_info(get_action_id(cards[slot])) # 할 수 없는 행동을 눌렀을 때처럼 이유를 보여 준다
	return true


## 한 번 누르면 확인 창이 열리고, 다시 누르면 턴이 끝난다.
## 행동력이 없으면 확인 창 없이 바로 끝나는 버튼이라, 안내를 띄우고 한 번 더 누르게 한다.
func _press_end_turn() -> bool:
	if _hud.is_end_turn_confirm_visible():
		return _press_button(_hud._end_turn_yes_button)
	var button: Button = _hud._dock_end_turn_button
	if button.disabled or not button.is_visible_in_tree():
		return false
	if _hud._get_current_ap() <= 0:
		var now: int = Time.get_ticks_msec()
		if now >= _end_turn_armed_until:
			_end_turn_armed_until = now + END_TURN_ARM_MSEC
			_hud._show_action_result_feedback(_hud._tr("ui.end_turn.badge", "턴 종료"), true, _hud._tr("ui.end_turn.key_again", "E 한 번 더: 턴 종료"))
			return true
	_end_turn_armed_until = 0
	return _press_button(button)


## 전투 버튼. 지금 보이지 않는 버튼이 있어도 번호는 바뀌지 않는다.
func get_combat_buttons() -> Array[Button]:
	return [_hud._combat_attack_button, _hud._combat_defend_button, _hud._combat_use_item_button, _hud._combat_flee_button, _hud._combat_focus_button, _hud._combat_reroll_button]


func _press_combat(slot: int) -> bool:
	# 위에 다른 창이 떠 있으면 뒤의 전투 버튼을 누르지 않는다
	if _hud.is_backpack_modal_open() or _hud.is_enemy_intel_open() or _hud.is_combat_guide_open() or _hud.is_combat_quick_items_open() or _hud.is_info_popover_open() or _hud.is_console_menu_open():
		return false
	var buttons: Array[Button] = get_combat_buttons()
	if slot >= buttons.size():
		return false
	var button: Button = buttons[slot]
	return button != null and _press_button(button)


func _press_button(button: Button) -> bool:
	if button.disabled or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


func _is_typing() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focused: Control = vp.gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit


func _is_moving() -> bool:
	var map: Node = _hud._hex_map_view
	return _hud.is_motion_locked() or (map != null and is_instance_valid(map) and map.has_method("is_motion_playing") and bool(map.call("is_motion_playing")))


## 맨 위에 있는 창이 가방인지. 가방 위에 다른 창이 떠 있으면 가방을 닫지 않는다.
func _is_bag_on_top() -> bool:
	if not _hud.is_backpack_modal_open():
		return false
	var top: Node = null
	for child: Node in _hud._root_control.get_children():
		if _hud._is_modal_layer(child) and (child as Control).visible:
			top = child
	return top == _hud._backpack_modal_layer


## 지금 쪽에 보이는 행동 카드. 화면의 왼쪽부터 차례로 1, 2, 3...
func get_action_cards() -> Array[Button]:
	var cards: Array[Button] = []
	for child: Node in _hud._action_bar.get_children():
		if (child as Button).visible:
			cards.append(child as Button)
	return cards


func get_action_id(card: Button) -> String:
	for action_id: String in _hud._action_rows:
		if _hud._action_rows[action_id]["button"] == card:
			return action_id
	return ""


## 카드의 순서나 쪽이 바뀔 때마다 HUD가 부른다.
func refresh_badges() -> void:
	for bag: Button in [_hud._backpack_button, _hud._bag_close_button]:
		if bag != null:
			_set_badge(bag, OS.get_keycode_string(BAG_KEY), BAG_BADGE_POS)
	if _hud._dock_end_turn_button != null:
		_set_badge(_hud._dock_end_turn_button, OS.get_keycode_string(END_TURN_KEY), BAG_BADGE_POS)
	if _hud._sleep_confirm_button != null:
		_set_badge(_hud._sleep_confirm_button, OS.get_keycode_string(END_TURN_KEY), BAG_BADGE_POS)
	refresh_combat_badges()
	var cards: Array[Button] = get_action_cards()
	for i: int in range(cards.size()):
		_set_badge(cards[i], str(i + 1) if i < ACTION_COUNT else "")


func refresh_combat_badges() -> void:
	var buttons: Array[Button] = get_combat_buttons()
	for i: int in range(buttons.size()):
		if buttons[i] != null:
			_set_badge(buttons[i], str(i + 1), BAG_BADGE_POS)


func _set_badge(button: Button, text: String, at: Vector2 = CARD_BADGE_POS) -> void:
	var badge: PanelContainer = button.get_node_or_null(BADGE_NAME) as PanelContainer
	if badge == null:
		badge = _create_badge()
		badge.position = at
		button.add_child(badge)
	badge.visible = not text.is_empty()
	(badge.get_child(0) as Label).text = text


## 자판 모양의 작은 표식. 행동력 토큰, 느낌표, 이름을 가리지 않는다.
static func _create_badge() -> PanelContainer:
	var badge: PanelContainer = PanelContainer.new()
	badge.name = BADGE_NAME
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_DARK, 1, 5, 5.0, 0.0)
	style.border_width_bottom = 3
	badge.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", BADGE_FONT_SIZE)
	label.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size.x = 11.0 # 좁은 글자(I)도 숫자와 같은 폭
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(label)
	return badge
