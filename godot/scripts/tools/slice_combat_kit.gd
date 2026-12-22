extends "res://scripts/tools/slice_main_menu_kit.gd"
## 전투 UI 키트를 독립 PNG로 자동 분할한다 (코너 브래킷 4, 헥스 레티클 1, 퀵 아이템 8).
## 실행: godot --headless --path . --script res://scripts/tools/slice_combat_kit.gd
## 원본은 assets/ui/combat/ 또는 assets/combat/ 에서 찾고, 결과는 같은 폴더의 slices/ 와 quick_icons/ 에 저장한다.

const COMBAT_DIRS: Array[String] = ["res://assets/ui/combat/", "res://assets/combat/"]
const QUICK_ICON_NAMES: Array[String] = ["bandage", "smoke_bomb", "pill_bottle", "knife", "flare", "syringe", "canned_food", "rope_hook"]


func _initialize() -> void:
	var ok: bool = true
	for dir: String in COMBAT_DIRS:
		if FileAccess.file_exists(dir + "combat_ui_kit.png"):
			ok = _slice_combat_kit(dir) and ok
		for art: String in ["target_bracket", "target_reticle"]:
			if FileAccess.file_exists(dir + art + ".png"):
				ok = _trim_art(dir + art + ".png", dir + "slices/" + art + ".png", 512) and ok
	quit(0 if ok else 1)


func _slice_combat_kit(dir: String) -> bool:
	var sheet: Dictionary = _scan_sheet(dir + "combat_ui_kit.png")
	var parts: Array[Rect2i] = sheet["parts"]
	if parts.size() != 13:
		push_error("요소 13개(브래킷 4·레티클 1·아이콘 8)를 기대했지만 %d개를 찾았습니다. 저장하지 않습니다." % parts.size())
		return false
	# 크기 순: 레티클 1 > 아이콘 8 > 브래킷 4
	parts.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_area() > b.get_area())
	_save_part(sheet, parts[0], dir + "slices/reticle_hex.png")
	var icons: Array[Rect2i] = _sort_grid(parts.slice(1, 9), 4)
	for i: int in range(icons.size()):
		_save_part(sheet, icons[i], dir + "quick_icons/" + QUICK_ICON_NAMES[i] + ".png")
	var corners: Array[Rect2i] = _sort_grid(parts.slice(9), 2)
	for i: int in range(corners.size()):
		_save_part(sheet, corners[i], dir + "slices/" + ["bracket_tl", "bracket_tr", "bracket_bl", "bracket_br"][i] + ".png")
	return true


## 위에서 아래로, 같은 줄은 왼쪽에서 오른쪽으로 정렬한다.
func _sort_grid(boxes: Array[Rect2i], columns: int) -> Array[Rect2i]:
	boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_center().y < b.get_center().y)
	var sorted: Array[Rect2i] = []
	for start: int in range(0, boxes.size(), columns):
		var row: Array[Rect2i] = boxes.slice(start, start + columns)
		row.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
		sorted.append_array(row)
	return sorted
