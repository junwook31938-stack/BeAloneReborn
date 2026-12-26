extends SceneTree
## V2-19: 큰 원본 PNG를 가져올 때의 크기 제한과 밉맵, 압축 설정을 .import에 적용한다. 원본 PNG는 바꾸지 않는다.
## .import 파일은 .gitignore 대상이라 저장소를 새로 받거나 .import가 다시 만들어지면 이 도구를 다시 실행해야 한다.
##   godot --headless --path . --script res://scripts/tools/apply_image_import_limits.gd [-- --dry-run]
##   godot --headless --path . --import

# [경로 패턴, 긴 변 제한(0 = 제한 없음), 분류]. 위에서부터 처음 맞는 규칙 하나만 적용한다.
# 여기 없는 파일(ui/slices, ui/hud 9-slice 조각, 원본 시트, 앱 아이콘, 로고)은 픽셀 좌표로 쓰거나 실행 중에 쓰지 않으므로 건드리지 않는다.
const RULES: Array[Array] = [
	["res://assets/ui/icons/app_icon_*", -1, "제외"],
	["res://art/ui/icons/*.png", 256, "아이콘"],
	["res://art/ui/hud/slices/icon_*.png", 256, "아이콘"],
	["res://art/combat/quick_icons/*.png", 256, "아이콘"],
	["res://art/items/card_*.png", 1024, "카드"],
	["res://art/items/*.png", 512, "아이템 원본"],
	["res://art/tiles/*.png", 512, "타일"],
	["res://assets/overlays/sheet.png", -1, "제외"],
	["res://art/overlays/*.png", 512, "강·도로"],
	["res://art/weather/*.png", 0, "날씨"],
	["res://art/ui/dice/*.png", 512, "주사위"],
	["res://art/miniatures/*.png", 512, "미니어처"],
	["res://art/tokens/*.png", 512, "미니어처"],
	["res://art/pieces/*.png", 512, "미니어처"],
	["res://art/enemies/piece_*.png", 512, "미니어처"],
	["res://art/enemies/*.png", 1024, "초상화·카드"],
	["res://art/cards/*.png", 1024, "카드"],
	["res://art/pois/*.png", 1024, "카드"],
	["res://art/conditions/*.png", 1024, "카드"],
	["res://art/combat/target_*.png", 512, "전투 표시"],
	["res://art/combat/slices/*.png", 0, "전투 표시"],
	["res://art/combat/combat_hex_bg.png", 0, "배경"],
	["res://assets/ui/sleep_*.png", 1024, "수면 카드 그림"],
	["res://art/ui/main_menu_bg.png", 0, "배경"],
	["res://assets/ui/bg_main_menu_b.png", 0, "배경"],
	["res://assets/events/*.png", 0, "이벤트 그림"],
]
# 손실 압축으로 담는 분류와 화질. 무손실이면 APK에서 가장 큰 자리를 차지하는 두 묶음이다. 0.75는 종이와 풀밭의 질감이 뭉개진다
const LOSSY_QUALITY: Dictionary = {"이벤트 그림": 0.92, "타일": 0.92}


static func find_rule(path: String) -> Array:
	for rule: Array in RULES:
		if path.match(str(rule[0])):
			return rule
	return []


static func limited_size(size: Vector2i, limit: int) -> Vector2i:
	var longest: int = maxi(size.x, size.y)
	if limit <= 0 or longest <= limit:
		return size
	return Vector2i(maxi(1, size.x * limit / longest), maxi(1, size.y * limit / longest))


func _initialize() -> void:
	var dry_run: bool = OS.get_cmdline_user_args().has("--dry-run")
	var totals: Dictionary = {}
	var changed: int = 0
	for path: String in _list_pngs("res://art") + _list_pngs("res://assets"):
		var rule: Array = find_rule(path)
		if rule.is_empty() or int(rule[1]) < 0:
			continue
		var import_path: String = path + ".import"
		if not FileAccess.file_exists(import_path):
			push_warning("먼저 --import를 실행하세요: %s" % import_path)
			continue
		var size: Vector2i = _read_png_size(path)
		var target: Vector2i = limited_size(size, int(rule[1]))
		var row: Array = totals.get_or_add(str(rule[2]), [0, 0.0, 0.0])
		row[0] += 1
		row[1] += size.x * size.y * 4.0
		row[2] += target.x * target.y * 4.0 * 4.0 / 3.0
		var text: String = FileAccess.get_file_as_string(import_path)
		var updated: String = _set_param(_set_param(text, "process/size_limit", str(rule[1])), "mipmaps/generate", "true")
		if LOSSY_QUALITY.has(rule[2]):
			updated = _set_param(_set_param(updated, "compress/mode", "1"), "compress/lossy_quality", str(LOSSY_QUALITY[rule[2]]))
		if updated == text:
			continue
		changed += 1
		if not dry_run:
			FileAccess.open(import_path, FileAccess.WRITE).store_string(updated)
	print("분류 | 파일 | 메모리 전(MB) | 후(MB, 밉맵 포함)")
	for key: String in totals:
		print("%s | %d | %.0f | %.0f" % [key, totals[key][0], totals[key][1] / 1048576.0, totals[key][2] / 1048576.0])
	print("%s: .import %d개" % ["변경 예정" if dry_run else "변경 완료", changed])
	quit()


func _set_param(text: String, key: String, value: String) -> String:
	var regex: RegEx = RegEx.create_from_string("(?m)^%s=.*$" % key)
	return regex.sub(text, "%s=%s" % [key, value])


## PNG 머리글(IHDR)만 읽어 원본 크기를 얻는다.
func _read_png_size(path: String) -> Vector2i:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	file.big_endian = true
	file.seek(16)
	return Vector2i(file.get_32(), file.get_32())


func _list_pngs(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		found.append_array(_list_pngs(dir_path.path_join(sub_dir)))
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension().to_lower() == "png":
			found.append(dir_path.path_join(file_name))
	return found
