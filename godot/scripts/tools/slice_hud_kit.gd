extends "res://scripts/tools/slice_main_menu_kit.gd"
## HUD 시트 4장을 독립 PNG로 자동 분할해 assets/ui/hud/slices/ 에 저장한다.
## 외곽선 기준으로 자르므로 hover 광채는 옆 조각에 섞이지 않고, 조각마다 투명 여백(PAD)을 둔다.
## 실행: godot --headless --path . --script res://scripts/tools/slice_hud_kit.gd

const HUD_DIR: String = "res://assets/ui/hud/"
const HUD_OUT: String = HUD_DIR + "slices/"
# 시트마다 "위에서 아래, 왼쪽에서 오른쪽" 순서의 이름. 줄마다 배열 하나.
const HUD_SHEETS: Dictionary = {
	"hud_9slice_kit": [["ribbon_navy"], ["button_normal", "button_hover", "button_pressed"], ["panel_parchment", "chip_effect"]],
	"hud_icons_sheet": [
		["icon_hp", "icon_food", "icon_water", "icon_stress", "icon_ap", "icon_noise"],
		["icon_menu", "icon_bag", "icon_end_turn", "icon_defense", "icon_shelter", "icon_terrain"],
	],
	"hud_inspector_bars_kit": [["bar_track"], ["bar_fill"], ["popover_frame"], ["delta_up"], ["delta_down"]],
	"hud_bottom_buttons_kit": [["dock_normal"], ["dock_hover"], ["dock_pressed"]],
}


func _initialize() -> void:
	cut_enclosed_background = false # 방패의 회색 금속을 배경으로 오인하지 않게 한다
	var ok: bool = true
	for sheet_name: String in HUD_SHEETS:
		var path: String = HUD_DIR + sheet_name + ".png"
		if FileAccess.file_exists(path):
			ok = _slice_named_rows(path, HUD_SHEETS[sheet_name] as Array) and ok
		else:
			print("건너뜀: %s 없음 (게임은 기존 StyleBox를 사용)" % path)
	if FileAccess.file_exists(HUD_OUT + "popover_frame.png"):
		_split_popover()
	quit(0 if ok else 1)


func _slice_named_rows(path: String, rows: Array) -> bool:
	var sheet: Dictionary = _scan_sheet(path)
	var parts: Array[Rect2i] = sheet["parts"]
	var expected: int = 0
	for row: Array in rows:
		expected += row.size()
	if parts.size() != expected:
		push_error("%s: 요소 %d개를 기대했지만 %d개를 찾았습니다. 저장하지 않습니다." % [path, expected, parts.size()])
		return false
	parts.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.y < b.position.y)
	var start: int = 0
	for row: Array in rows:
		var boxes: Array[Rect2i] = parts.slice(start, start + row.size())
		boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
		for i: int in range(row.size()):
			_save_part(sheet, boxes[i], HUD_OUT + str(row[i]) + ".png")
		start += row.size()
	return true


## 팝오버를 화살표와 본체로 나눈다. 화살표를 9-slice 밖에 두어야 창이 늘어나도 모양이 유지되고, 가리키는 위치도 옮길 수 있다.
func _split_popover() -> void:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(HUD_OUT + "popover_frame.png"))
	var tops: Array[int] = []
	for x: int in range(img.get_width()):
		var y: int = 0
		while y < img.get_height() and img.get_pixel(x, y).a < 0.5:
			y += 1
		tops.append(y)
	var sorted_tops: Array[int] = tops.duplicate()
	sorted_tops.sort()
	var body_top: int = sorted_tops[sorted_tops.size() / 2]
	var x0: int = -1
	var x1: int = -1
	for x: int in range(img.get_width()):
		if tops[x] < body_top - 4:
			x0 = x if x0 < 0 else x0
			x1 = x
	if x0 < 0:
		push_warning("팝오버에서 화살표를 찾지 못해 본체만 저장합니다.")
		img.save_png(ProjectSettings.globalize_path(HUD_OUT + "popover_body.png"))
		return
	x0 -= 6
	x1 += 6
	var border: int = 26 # 화살표가 덮어야 하는 위쪽 테두리 두께
	var pointer: Image = img.get_region(Rect2i(x0, 0, x1 - x0, body_top + border))
	pointer.save_png(ProjectSettings.globalize_path(HUD_OUT + "popover_pointer.png"))
	# 본체의 열린 자리는 바로 왼쪽 테두리를 복사해 메운다
	img.blit_rect(img, Rect2i(x0 - (x1 - x0) - 10, 0, x1 - x0, body_top + 60), Vector2i(x0, 0))
	img.get_region(Rect2i(0, body_top - PAD, img.get_width(), img.get_height() - body_top + PAD)).save_png(ProjectSettings.globalize_path(HUD_OUT + "popover_body.png"))
	print("저장: popover_body.png, popover_pointer.png")
