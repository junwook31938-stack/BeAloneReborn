extends SceneTree
## 메인 메뉴 키트 시트를 독립 PNG로 자동 분할한다. 좌표를 손으로 적지 않고 외곽선으로 요소를 찾는다.
## 실행: godot --headless --path . --script res://scripts/tools/slice_main_menu_kit.gd
## 그림을 바꿨으면 다시 실행한 뒤 편집기를 열거나 --import 로 가져온다.

const KIT_PATH: String = "res://assets/ui/ui_main_menu_kit.png"
const LOGO_PATH: String = "res://assets/ui/wildcamp_logo_badge.png"
const OUT_DIR: String = "res://assets/ui/slices/"
const OUTLINE_LUMA: int = 96      # 이보다 어두우면 요소의 외곽선
const MIN_AREA: int = 2000        # 이보다 작은 얼룩은 무시
const PAD: int = 2
var cut_enclosed_background: bool = true # 요소 안에 갇힌 회색 배경(톱니바퀴 구멍)도 비울지
const ICON_NAMES: Array[String] = ["icon_new_game", "icon_continue", "icon_records", "icon_settings", "icon_quit", "icon_autosave"]


func _initialize() -> void:
	var ok: bool = true
	if FileAccess.file_exists(KIT_PATH):
		ok = _slice_kit()
	else:
		print("건너뜀: %s 없음 (게임은 기존 StyleBox를 사용)" % KIT_PATH)
	if FileAccess.file_exists(LOGO_PATH):
		ok = _trim_art(LOGO_PATH, OUT_DIR + "logo_badge.png", 1024) and ok
	else:
		print("건너뜀: %s 없음 (게임은 기존 로고를 사용)" % LOGO_PATH)
	quit(0 if ok else 1)


func _slice_kit() -> bool:
	var sheet: Dictionary = _scan_sheet(KIT_PATH)
	var parts: Array[Rect2i] = sheet["parts"]
	if parts.size() != 11:
		push_error("요소 11개(버튼 3·패널 1·리본 1·아이콘 6)를 기대했지만 %d개를 찾았습니다. 저장하지 않습니다." % parts.size())
		return false
	var named: Dictionary = _classify(parts)
	for key: String in named:
		_save_part(sheet, named[key] as Rect2i, OUT_DIR + key + ".png")
	return true


## 회색 배경 시트에서 외곽선으로 둘러싸인 요소의 범위를 찾는다. {"rgb", "luma", "outside", "bg_luma", "w", "h", "parts"}
func _scan_sheet(path: String) -> Dictionary:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGB8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var rgb: PackedByteArray = img.get_data()
	var luma: PackedByteArray = PackedByteArray()
	luma.resize(w * h)
	var bg_luma: int = (int(rgb[0]) + int(rgb[1]) + int(rgb[2])) / 3
	var outside: PackedByteArray = PackedByteArray() # 1 = 배경
	outside.resize(w * h)
	for i: int in range(w * h):
		luma[i] = (int(rgb[i * 3]) * 3 + int(rgb[i * 3 + 1]) * 6 + int(rgb[i * 3 + 2])) / 10
	# 1) 가장자리에서 외곽선을 넘지 않고 닿는 곳은 모두 배경 (hover 광채·워터마크도 여기서 빠진다)
	_fill(w * h, w, [0], outside, func(p: int) -> bool: return luma[p] >= OUTLINE_LUMA)
	# 2) 톱니바퀴 구멍처럼 요소 안에 갇힌 회색 배경
	var is_gray: Callable = func(p: int) -> bool:
		var r: int = rgb[p * 3]
		var g: int = rgb[p * 3 + 1]
		var b: int = rgb[p * 3 + 2]
		return absi(luma[p] - bg_luma) < 14 and maxi(r, maxi(g, b)) - mini(r, mini(g, b)) < 12
	var tested: PackedByteArray = outside.duplicate()
	for p: int in range(w * h if cut_enclosed_background else 0):
		if tested[p] == 0 and is_gray.call(p):
			var hole: PackedInt32Array = _fill(w * h, w, [p], tested, is_gray)
			if hole.size() >= 400:
				for q: int in hole:
					outside[q] = 1
	# 3) 남은 덩어리 = 요소
	var parts: Array[Rect2i] = []
	var seen: PackedByteArray = outside.duplicate()
	for p: int in range(w * h):
		if seen[p] == 0:
			var body: PackedInt32Array = _fill(w * h, w, [p], seen, func(_q: int) -> bool: return true)
			if body.size() >= MIN_AREA:
				var box: Rect2i = Rect2i(p % w, p / w, 1, 1)
				for q: int in body:
					box = box.expand(Vector2i(q % w, q / w))
				box.size += Vector2i.ONE
				parts.append(box)
	return {"rgb": rgb, "luma": luma, "outside": outside, "bg_luma": bg_luma, "w": w, "h": h, "parts": parts}


func _save_part(sheet: Dictionary, part: Rect2i, out_path: String) -> void:
	var rgb: PackedByteArray = sheet["rgb"]
	var luma: PackedByteArray = sheet["luma"]
	var outside: PackedByteArray = sheet["outside"]
	var bg_luma: int = sheet["bg_luma"]
	var w: int = sheet["w"]
	var box: Rect2i = part.grow(PAD).intersection(Rect2i(0, 0, w, int(sheet["h"])))
	var out: Image = Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
	for y: int in range(box.size.y):
		for x: int in range(box.size.x):
			var p: int = (box.position.y + y) * w + box.position.x + x
			var col: Color = Color8(rgb[p * 3], rgb[p * 3 + 1], rgb[p * 3 + 2])
			if outside[p] == 1:
				# 배경과 섞인 경계 픽셀만 외곽선 색의 반투명으로 남겨 회색 테두리를 없앤다
				var alpha: float = clampf(float(bg_luma - 8 - luma[p]) / float(bg_luma - 48), 0.0, 1.0)
				col = Color(0.20, 0.13, 0.08, alpha)
			out.set_pixel(x, y, col)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	out.save_png(ProjectSettings.globalize_path(out_path))
	print("저장: %s  %s" % [out_path, str(box)])


## 모양과 위치로 이름을 붙인다: 가장 큰 것=패널, 맨 윗줄 3개=버튼, 남은 가장 넓은 것=리본, 나머지=아이콘 2행 3열
func _classify(parts: Array[Rect2i]) -> Dictionary:
	var named: Dictionary = {}
	parts.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_area() > b.get_area())
	named["panel_record"] = parts.pop_front()
	parts.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_center().y < b.get_center().y)
	var buttons: Array[Rect2i] = parts.slice(0, 3)
	var rest: Array[Rect2i] = parts.slice(3)
	buttons.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
	for i: int in range(3):
		named[["button_normal", "button_hover", "button_pressed"][i]] = buttons[i]
	rest.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.size.x > b.size.x)
	named["ribbon_badge"] = rest.pop_front()
	rest.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_center().y < b.get_center().y)
	for row: int in range(2):
		var icons: Array[Rect2i] = rest.slice(row * 3, row * 3 + 3)
		icons.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
		for i: int in range(3):
			named[ICON_NAMES[row * 3 + i]] = icons[i]
	return named


## 이미 투명 배경인 그림에서 가장 큰 덩어리의 범위만 남기고 여백을 잘라 max_width 이하로 줄인다.
func _trim_art(path: String, out_path: String, max_width: int) -> bool:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGBA8)
	var small: Image = img.duplicate() as Image
	small.resize(512, maxi(1, 512 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	var w: int = small.get_width()
	var h: int = small.get_height()
	var data: PackedByteArray = small.get_data()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	var best: PackedInt32Array = PackedInt32Array()
	var is_opaque: Callable = func(p: int) -> bool: return data[p * 4 + 3] > 20
	for p: int in range(w * h):
		if seen[p] == 0 and is_opaque.call(p):
			var body: PackedInt32Array = _fill(w * h, w, [p], seen, is_opaque)
			if body.size() > best.size():
				best = body
	if best.is_empty():
		push_error("%s에서 불투명 영역을 찾지 못했습니다." % path)
		return false
	var box: Rect2i = Rect2i(best[0] % w, best[0] / w, 1, 1)
	for q: int in best:
		box = box.expand(Vector2i(q % w, q / w))
	var ratio: float = float(img.get_width()) / float(w)
	var region: Rect2i = Rect2i(Vector2i(Vector2(box.position) * ratio), Vector2i(Vector2(box.size + Vector2i.ONE) * ratio)).grow(4).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var out: Image = img.get_region(region)
	if out.get_width() > max_width:
		out.resize(max_width, max_width * out.get_height() / out.get_width(), Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	out.save_png(ProjectSettings.globalize_path(out_path))
	print("저장: %s  %s" % [out_path, str(region)])
	return true


## 상하좌우로 번지며 조건에 맞는 칸을 mark에 1로 표시하고, 칠한 칸 목록을 돌려준다.
func _fill(total: int, w: int, seeds: Array, mark: PackedByteArray, accepts: Callable) -> PackedInt32Array:
	var stack: PackedInt32Array = PackedInt32Array(seeds)
	var filled: PackedInt32Array = PackedInt32Array()
	while not stack.is_empty():
		var p: int = stack[-1]
		stack.resize(stack.size() - 1)
		if mark[p] != 0 or not accepts.call(p):
			continue
		mark[p] = 1
		filled.append(p)
		var x: int = p % w
		if x > 0 and mark[p - 1] == 0:
			stack.append(p - 1)
		if x < w - 1 and mark[p + 1] == 0:
			stack.append(p + 1)
		if p >= w and mark[p - w] == 0:
			stack.append(p - w)
		if p + w < total and mark[p + w] == 0:
			stack.append(p + w)
	return filled
