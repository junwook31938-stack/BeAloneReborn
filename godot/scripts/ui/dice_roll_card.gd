class_name DiceRollCard
extends PanelContainer

## 주사위 판정 연출. 이미 정해진 결과를 0.5초 안에 보여 줄 뿐, 난수나 게임 상태는 건드리지 않는다.
## 면 바꾸기·회전 → 착지 튕김 → 보정치 → 합계·성패 순서이고, 끝난 뒤에는 입력을 막지 않고 잠시 남았다 사라진다.

signal landed # 결과가 모두 드러난 순간

const TUMBLE_SEC: float = 0.26
const PUNCH_SEC: float = 0.10
const BONUS_AT_SEC: float = 0.32
const BONUS_STEP_SEC: float = 0.04
const BONUS_POP_SEC: float = 0.06
const TOTAL_AT_SEC: float = 0.42
const ROLL_SEC: float = 0.48
const HOLD_SEC: float = 0.75
const REDUCED_HOLD_SEC: float = 1.4 # 연출을 줄이면 결과를 읽을 시간을 조금 더 준다
const FADE_SEC: float = 0.15
const FACE_SEC: float = 0.04
const PUNCH_SCALE: float = 1.25
const BOUNCE_PX: float = 26.0
const DIE_PX: Array[float] = [84.0, 58.0]
const FACE_PATH: String = "res://assets/ui/dice/die_d6_%d.png"

var _time: float = 0.0
var _hold_sec: float = HOLD_SEC
var _faces: Array[Texture2D] = []
var _dice: Array[Dictionary] = []
var _dice_row: HBoxContainer = null
var _bonus_row: HBoxContainer = null
var _total_label: Label = null
var _result_label: Label = null


func _init() -> void:
	name = "DiceRollCard"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_PARCHMENT_BRIGHT, UiGlyph.BRASS, 3, 10, 18.0, 10.0))
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	_dice_row = _create_row(column, 16)
	_bonus_row = _create_row(column, 6)
	_total_label = _create_label(column, 19)
	_result_label = _create_label(column, 22)
	set_process(false)


## spec: dice [{face, caption}], bonuses [글자], total, result, color. animated가 false면 결과를 바로 보인다.
func play(spec: Dictionary, animated: bool) -> void:
	if _faces.is_empty():
		for face: int in range(1, 7):
			_faces.append(load(FACE_PATH % face) as Texture2D if ResourceLoader.exists(FACE_PATH % face) else null)
	for row: Node in [_dice_row, _bonus_row]:
		for child: Node in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_dice.clear()
	for die: Dictionary in spec["dice"]:
		_add_die(int(die["face"]), str(die["caption"]))
	for text: String in spec["bonuses"]:
		var chip: PanelContainer = PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UiThemeB.create_panel_style(UiThemeB.COLOR_GOLD_SOFT, UiGlyph.BRASS, 1, 6, 8.0, 1.0))
		_create_label(chip, 14).text = text
		_bonus_row.add_child(chip)
	_total_label.text = str(spec["total"])
	_result_label.text = str(spec["result"])
	_result_label.add_theme_color_override("font_color", spec["color"])
	_hold_sec = HOLD_SEC if animated else REDUCED_HOLD_SEC
	modulate.a = 1.0
	visible = true
	reset_size()
	_time = 0.0 if animated else ROLL_SEC
	_apply_pose()
	set_process(true)
	if not animated:
		landed.emit()


func is_rolling() -> bool:
	return visible and _time < ROLL_SEC


## 굴리는 중이면 결과 화면으로 건너뛴다.
func finish_roll() -> void:
	if is_rolling():
		_time = ROLL_SEC
		_apply_pose()
		landed.emit()


func hide_card() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var was_rolling: bool = is_rolling()
	_time += delta
	if was_rolling and _time >= ROLL_SEC:
		landed.emit()
	if _time >= ROLL_SEC + _hold_sec + FADE_SEC:
		hide_card()
		return
	modulate.a = 1.0 - clampf((_time - ROLL_SEC - _hold_sec) / FADE_SEC, 0.0, 1.0)
	_apply_pose()


func _apply_pose() -> void:
	var is_tumbling: bool = _time < TUMBLE_SEC
	var fall: float = clampf(_time / TUMBLE_SEC, 0.0, 1.0)
	for i: int in range(_dice.size()):
		var die: TextureRect = _dice[i]["rect"] as TextureRect
		var face: int = int(_dice[i]["face"])
		if is_tumbling: # 결과 면이 미리 보이지 않게 앞뒤로 다른 면을 섞어 보여 준다
			face = (face + (int(_time / FACE_SEC) * 2 + i) % 5) % 6 + 1
		die.texture = _faces[face - 1]
		die.pivot_offset = die.size * 0.5
		die.rotation = (1.0 - fall) * TAU * (1.25 if i == 0 else -1.0)
		die.position = Vector2(0.0, -absf(cos(fall * PI * 1.5)) * BOUNCE_PX * (1.0 - fall))
		var punch: float = clampf((_time - TUMBLE_SEC) / PUNCH_SEC, 0.0, 1.0)
		_pop(_dice[i]["caption"] as Control, TUMBLE_SEC)
		die.scale = Vector2.ONE * (1.0 if is_tumbling else lerpf(PUNCH_SCALE, 1.0, ease(punch, 0.4)))
	for i: int in range(_bonus_row.get_child_count()):
		_pop(_bonus_row.get_child(i) as Control, BONUS_AT_SEC + BONUS_STEP_SEC * minf(i, 2.0))
	_pop(_total_label, TOTAL_AT_SEC)
	_pop(_result_label, TOTAL_AT_SEC)


func _pop(node: Control, start_sec: float) -> void:
	var t: float = clampf((_time - start_sec) / BONUS_POP_SEC, 0.0, 1.0)
	node.modulate.a = t
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * lerpf(1.3, 1.0, t)


func _add_die(face: int, caption: String) -> void:
	var px: float = DIE_PX[mini(_dice.size(), 1)]
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_END
	_dice_row.add_child(column)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(holder)
	var rect: TextureRect = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(px, px)
	holder.add_child(rect)
	var caption_label: Label = _create_label(column, 13)
	caption_label.text = caption
	_dice.append({"rect": rect, "face": clampi(face, 1, 6), "caption": caption_label})


func _create_row(parent: Container, separation: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _create_label(parent: Container, font_size: int) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	parent.add_child(label)
	return label
