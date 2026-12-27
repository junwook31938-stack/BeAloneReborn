extends Node
## PC 단축키: I는 가방, 1~5는 하단 행동 카드를 보이는 순서대로 누른다. 버튼의 신호를 그대로 내므로 규칙은 버튼과 같다.
## HUD의 자식으로 붙고, 휴대폰에서는 키도 표식도 없다.

const BAG_KEY: Key = KEY_I
const ACTION_COUNT: int = 5
const BADGE_NAME: String = "KeyBadge"
const BADGE_FONT_SIZE: int = 18
const CARD_BADGE_POS: Vector2 = Vector2(4.0, 20.0) # 왼쪽 위의 행동력 토큰 아래, 그림 왼쪽
const BAG_BADGE_POS: Vector2 = Vector2(5.0, -7.0) # 가방은 토큰이 없으니 왼쪽 위 모서리

var _hud: SurvivalHud = null


func _init(hud: SurvivalHud) -> void:
	name = "PcShortcuts"
	_hud = hud


## 가방은 -1, 행동 카드는 0부터 센 자리. 단축키가 아니면 -2.
## 한국어나 일본어 입력기가 켜져 있어도 되도록 자판의 자리(physical_keycode)로 본다.
static func get_slot(event: InputEventKey) -> int:
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == BAG_KEY:
		return -1
	for first: Key in [KEY_1, KEY_KP_1]:
		if key >= first and key < first + ACTION_COUNT:
			return key - first
	return -2


static func is_shortcut(event: InputEvent) -> bool:
	return DeviceKind.is_pc() and event is InputEventKey and get_slot(event as InputEventKey) != -2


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
	if slot == -1 and _is_bag_on_top():
		_hud._bag_close_button.pressed.emit()
		return true
	if _hud.is_any_dialog_open() or _hud.is_manual_combat_active() or _hud.has_pending_map_event():
		return false
	if slot == -1:
		return _press_button(_hud._backpack_button)
	var cards: Array[Button] = get_action_cards()
	if slot >= cards.size():
		return false
	if _press_button(cards[slot]):
		return true
	if not cards[slot].is_visible_in_tree():
		return false
	_hud.toggle_action_info(get_action_id(cards[slot])) # 할 수 없는 행동을 눌렀을 때처럼 이유를 보여 준다
	return true


func _press_button(button: Button) -> bool:
	if button.disabled or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


func _is_typing() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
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
	var cards: Array[Button] = get_action_cards()
	for i: int in range(cards.size()):
		_set_badge(cards[i], str(i + 1) if i < ACTION_COUNT else "")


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
	var style: StyleBoxFlat = UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiThemeB.COLOR_WOOD_DARK, 1, 5, 6.0, 0.0)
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
