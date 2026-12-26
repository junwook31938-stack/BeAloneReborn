extends SceneTree
## svg/의 아이템과 svg/relics/의 유물 밑그림을 게임 그림(512x512 PNG)으로 바꾼다. Python이 없는 PC에서도 돌아간다.
## 선을 손으로 그은 듯 흔들고 수채화처럼 얼룩을 넣는다. godot/ 폴더에서 실행:
##   godot --headless --path . --script ../tools/art/svg_items.gd -- helmet (이름을 빼면 전부)

const SIZE: int = 512


func _init() -> void:
	var folder: String = ProjectSettings.globalize_path("res://").path_join("../tools/art/svg")
	var names: PackedStringArray = OS.get_cmdline_user_args()
	for place: Array in [["", "items"], ["relics", "relics"]]:
		for file: String in DirAccess.get_files_at(folder.path_join(place[0])):
			if names.is_empty() or names.has(file.get_basename()):
				_render(folder.path_join(place[0]).path_join(file), ProjectSettings.globalize_path("res://art/%s/%s.png" % [place[1], file.get_basename()]))
	quit()


func _render(source: String, target: String) -> void:
	var drawn: Image = Image.new()
	drawn.load_svg_from_string(FileAccess.get_file_as_string(source), 2.0)
	drawn.convert(Image.FORMAT_RGBA8)
	var wobble: FastNoiseLite = FastNoiseLite.new()
	wobble.seed = hash(source.get_file())
	wobble.frequency = 0.009
	wobble.fractal_type = FastNoiseLite.FRACTAL_NONE
	var stain: FastNoiseLite = wobble.duplicate()
	stain.frequency = 0.009
	stain.fractal_type = FastNoiseLite.FRACTAL_FBM
	stain.fractal_octaves = 4
	var result: Image = Image.create(SIZE * 2, SIZE * 2, false, Image.FORMAT_RGBA8)
	for y: int in range(SIZE * 2):
		for x: int in range(SIZE * 2):
			var sx: int = clampi(x + roundi(wobble.get_noise_2d(x, y) * 7.0), 0, SIZE * 2 - 1)
			var sy: int = clampi(y + roundi(wobble.get_noise_2d(x + 3000, y) * 7.0), 0, SIZE * 2 - 1)
			var color: Color = drawn.get_pixel(sx, sy)
			if color.a > 0.0:
				var tone: float = stain.get_noise_2d(x, y) * 0.26
				var mixed: Color = color.lerp(Color(1.0, 0.98, 0.89) if tone > 0.0 else Color(0.16, 0.15, 0.18), absf(tone))
				color = Color(mixed.r, mixed.g, mixed.b, color.a)
			result.set_pixel(x, y, color)
	result.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	result.save_png(target)
	print(target)
