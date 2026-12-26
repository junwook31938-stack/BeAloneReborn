class_name DiceRollCard
extends Control

## 주사위 판정 연출. 상자 없이 전투의 헥스 테이블이나 이벤트 그림(무대) 위로 주사위가 굴러 들어와 멈춘다.
## 이미 정해진 결과를 0.8초 안에 보여 줄 뿐, 난수나 게임 상태는 건드리지 않는다.
## 굴러오며 튕김 → 착지 → 보정치 → 합계·성패 순서이고, 끝난 뒤에는 입력을 막지 않고 잠시 남았다 사라진다.

const TUMBLE_SEC: float = 0.58
const PUNCH_SEC: float = 0.10
const BONUS_AT_SEC: float = 0.63
const BONUS_STEP_SEC: float = 0.03
const BONUS_POP_SEC: float = 0.06
const TOTAL_AT_SEC: float = 0.73
const ROLL_SEC: float = 0.8
const HOLD_SEC: float = 0.85
const REDUCED_HOLD_SEC: float = 1.4 # 연출을 줄이면 결과를 읽을 시간을 조금 더 준다
const FADE_SEC: float = 0.15
const FACE_SEC: float = 0.05
const PUNCH_SCALE: float = 1.25
const HOP_PX: float = 46.0
const HOPS: float = 3.5 # 멈추기 전까지 바닥에 튕기는 횟수
const DIE_PX: Array[float] = [84.0, 66.0]
const DICE_GAP: float = 34.0
const BONUS_WIDTH: float = 360.0
const STAGE_BASE_H: float = 216.0 # 무대가 이보다 높으면 주사위도 그만큼 키운다
const MAX_DIE_SCALE: float = 1.4
const FACE_PATH: String = "res://art/ui/dice/die_d6_%d.png"

var _time: float = 0.0
var _hold_sec: float = HOLD_SEC
var _faces: Array[Texture2D] = []
var _dice: Array[Dictionary] = []
var _stage: Control = null
var _text_column: VBoxContainer = null
var _bonus_row: HFlowContainer = null # 보정이 많으면 여러 줄로 넘긴다
var _total_label: Label = null
var _result_label: Label = null


func _init() -> void:
	name = "DiceRollCard"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_column = VBoxContainer.new()
	_text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_column.add_theme_constant_override("separation", 0)
	add_child(_text_column)
	_bonus_row = HFlowContainer.new()
	_bonus_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_bonus_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bonus_row.custom_minimum_size.x = BONUS_WIDTH
	_bonus_row.add_theme_constant_override("h_separation", 6)
	_bonus_row.add_theme_constant_override("v_separation", 3)
	_text_column.add_child(_bonus_row)
	var total_row: HBoxContainer = _create_row(_text_column, 14)
	_total_label = _create_label(total_row, 22)
	_result_label = _create_label(total_row, 28)
	set_process(false)


## 주사위가 굴러다닐 무대. 무대가 화면에 보이는 동안 그 자리를 따라간다.
func set_stage(stage: Control) -> void:
	_stage = stage
	_follow_stage()


func _follow_stage() -> void:
	if _stage != null and is_instance_valid(_stage) and _stage.is_visible_in_tree() and _stage.size.x > 0.0:
		global_position = _stage.global_position
		size = _stage.size


## spec: dice [{face, caption}], bonuses [글자], total, result, color. animated가 false면 결과를 바로 보인다.
func play(spec: Dictionary, animated: bool) -> void:
	if _faces.is_empty():
		for face: int in range(1, 7):
			_faces.append(load(FACE_PATH % face) as Texture2D if ResourceLoader.exists(FACE_PATH % face) else null)
	for die: Dictionary in _dice:
		(die["rect"] as Node).queue_free()
		(die["caption"] as Node).queue_free()
	_dice.clear()
	for child: Node in _bonus_row.get_children():
		_bonus_row.remove_child(child)
		child.queue_free()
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
	_time = 0.0 if animated else ROLL_SEC
	_apply_pose()
	set_process(true)


## 다 구른 모습을 그대로 두고 저절로 사라지지 않게 한다. 무대 크기가 바뀌면 자리만 다시 맞춘다.
func show_result(spec: Dictionary) -> void:
	play(spec, false)
	set_process(false)
	if not _stage.resized.is_connected(_apply_pose):
		_stage.resized.connect(_apply_pose)
		_text_column.minimum_size_changed.connect(_apply_pose) # 처음 보일 때는 글자 칸의 높이가 한 박자 늦게 정해진다


func is_rolling() -> bool:
	return visible and _time < ROLL_SEC


## 굴리는 중이면 결과 화면으로 건너뛴다.
func finish_roll() -> void:
	if is_rolling():
		_time = ROLL_SEC
		_apply_pose()


func hide_card() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	if _time >= ROLL_SEC + _hold_sec + FADE_SEC:
		hide_card()
		return
	modulate.a = 1.0 - clampf((_time - ROLL_SEC - _hold_sec) / FADE_SEC, 0.0, 1.0)
	_apply_pose()


## 첫 주사위는 왼쪽(나), 둘째는 오른쪽(적)에서 굴러 들어와 무대 가운데에 멈춘다.
func _apply_pose() -> void:
	_follow_stage()
	var is_tumbling: bool = _time < TUMBLE_SEC
	var fall: float = clampf(_time / TUMBLE_SEC, 0.0, 1.0)
	var slide: float = ease(fall, 0.45) # 빠르게 들어와 서서히 멈춘다
	var text_size: Vector2 = _text_column.get_combined_minimum_size()
	var caption_h: float = 26.0
	var unit: float = clampf(size.y / STAGE_BASE_H, 1.0, MAX_DIE_SCALE)
	var row_h: float = DIE_PX[0] * unit
	var block_top: float = (size.y - row_h - caption_h - text_size.y) * 0.5
	_text_column.size = text_size
	_text_column.position = Vector2((size.x - text_size.x) * 0.5, block_top + row_h + caption_h)
	for i: int in range(_dice.size()):
		var die: TextureRect = _dice[i]["rect"] as TextureRect
		var px: float = float(_dice[i]["px"]) * unit
		die.size = Vector2(px, px)
		var side: float = -1.0 if i == 0 else 1.0
		var land: Vector2 = Vector2(size.x * 0.5, block_top + row_h - px * 0.5)
		if _dice.size() > 1:
			land.x += side * (px + DICE_GAP) * 0.5
		var ground: Vector2 = land + Vector2(side * size.x * 0.34, 26.0) * (1.0 - slide)
		var hop: float = absf(cos(fall * PI * HOPS)) * HOP_PX * (1.0 - fall)
		var face: int = int(_dice[i]["face"])
		if is_tumbling: # 결과 면이 미리 보이지 않게 앞뒤로 다른 면을 섞어 보여 준다
			face = (face + (int(_time / FACE_SEC) * 2 + i) % 5) % 6 + 1
		die.texture = _faces[face - 1]
		die.pivot_offset = die.size * 0.5
		die.rotation = (1.0 - slide) * TAU * 2.0 * side
		die.position = ground - die.size * 0.5 - Vector2(0.0, hop)
		var punch: float = clampf((_time - TUMBLE_SEC) / PUNCH_SEC, 0.0, 1.0)
		die.scale = Vector2.ONE * (1.0 if is_tumbling else lerpf(PUNCH_SCALE, 1.0, ease(punch, 0.4)))
		_dice[i]["shadow"] = Vector3(ground.x, ground.y + px * 0.46, px * (0.52 - 0.2 * hop / HOP_PX))
		var caption: Label = _dice[i]["caption"] as Label
		caption.size = Vector2(maxf(px + DICE_GAP, caption.get_combined_minimum_size().x), caption_h)
		caption.position = Vector2(land.x - caption.size.x * 0.5, block_top + row_h)
		_pop(caption, TUMBLE_SEC)
	for i: int in range(_bonus_row.get_child_count()):
		_pop(_bonus_row.get_child(i) as Control, BONUS_AT_SEC + BONUS_STEP_SEC * minf(i, 2.0))
	_pop(_total_label, TOTAL_AT_SEC)
	_pop(_result_label, TOTAL_AT_SEC)
	queue_redraw()


## 바닥 그림자: 높이 튀어 오를수록 작아진다.
func _draw() -> void:
	for die: Dictionary in _dice:
		var shadow: Vector3 = die["shadow"]
		for ring: int in range(3):
			draw_set_transform(Vector2(shadow.x, shadow.y), 0.0, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, shadow.z * (1.12 - 0.14 * ring), Color(UiThemeB.COLOR_WOOD_DARK, 0.14))
	draw_set_transform(Vector2.ZERO)


func _pop(node: Control, start_sec: float) -> void:
	var t: float = clampf((_time - start_sec) / BONUS_POP_SEC, 0.0, 1.0)
	node.modulate.a = t
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * lerpf(1.3, 1.0, t)


func _add_die(face: int, caption: String) -> void:
	var px: float = DIE_PX[mini(_dice.size(), 1)]
	var rect: TextureRect = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	var caption_label: Label = _create_label(self, 14)
	caption_label.text = caption
	_dice.append({"rect": rect, "px": px, "face": clampi(face, 1, 6), "caption": caption_label, "shadow": Vector3.ZERO})


func _create_row(parent: Container, separation: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


## 그림 위에서도 읽히도록 글자에 밝은 테두리를 두른다.
func _create_label(parent: Node, font_size: int) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", maxi(18, font_size))
	label.add_theme_color_override("font_color", UiThemeB.COLOR_INK)
	label.add_theme_color_override("font_outline_color", UiThemeB.COLOR_PARCHMENT_BRIGHT)
	label.add_theme_constant_override("outline_size", 10)
	parent.add_child(label)
	return label
