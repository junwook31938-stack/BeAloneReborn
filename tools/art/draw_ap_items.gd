extends SceneTree
## 황금 상자 그림 2장(기존 보급 상자를 금색으로), 행동력 아이템 그림 2장, 자전거 토큰과 삽화을 만든다.
## 실행(godot 폴더에서): godot --headless --path . --script ../tools/art/draw_ap_items.gd
## 사용자가 만든 그림을 받으면 다시 실행하지 않는다 (덮어쓴다).

const INK: String = "#3d2c1f"
const GOLD_DARK: Color = Color(0.30, 0.17, 0.05)
const GOLD_MID: Color = Color(0.86, 0.60, 0.14)
const GOLD_LIGHT: Color = Color(1.0, 0.90, 0.52)
# 삽화에서 상자가 차지하는 자리
const CHEST_OUTLINE: Array[Vector2] = [Vector2(451, 432), Vector2(640, 411), Vector2(779, 424), Vector2(779, 577), Vector2(560, 629), Vector2(453, 588)]


func _init() -> void:
	var token: Image = _load("res://art/tokens/token_supply_cache_chest.png")
	_gild(token, PackedVector2Array())
	token.save_png("res://art/tokens/token_golden_chest.png")
	var scene: Image = _load("res://assets/events/vignette_supply_cache_chest.png")
	_gild(scene, PackedVector2Array(CHEST_OUTLINE))
	scene.save_png("res://assets/events/vignette_golden_chest.png")
	_draw_item("res://art/tokens/token_abandoned_bike.png", """
<g transform="rotate(-6 256 256)" fill="none" stroke-linecap="round">
<g stroke-width="22"><circle cx="146" cy="300" r="66"/><ellipse cx="368" cy="304" rx="70" ry="60" transform="rotate(24 368 304)"/></g>
<g stroke="#a9adae" stroke-width="8"><circle cx="146" cy="300" r="66"/><ellipse cx="368" cy="304" rx="70" ry="60" transform="rotate(24 368 304)"/></g>
<g stroke-width="4"><path d="M146 236 V364 M82 300 H210 M100 256 L192 344 M192 256 L100 344"/><path d="M368 246 V362 M300 304 H436 M322 260 L414 348 M414 260 L322 348"/></g>
<path stroke-width="24" d="M146 300 L202 206 L322 206 L244 304 Z M202 206 L244 304 M322 206 L368 304 M314 162 L322 206 M196 180 L202 206"/>
<path stroke="#b3563f" stroke-width="11" d="M146 300 L202 206 L322 206 L244 304 Z M202 206 L244 304 M322 206 L368 304 M314 162 L322 206 M196 180 L202 206"/>
<path stroke-width="20" d="M166 176 H226 M288 158 Q330 140 346 172"/>
</g>""")
	var trail: Image = _load("res://assets/events/vignette_animal_hunting_trail.png") # 자전거 삽화 (임시)
	var bike: Image = _load("res://art/tokens/token_abandoned_bike.png")
	bike.resize(720, 720, Image.INTERPOLATE_LANCZOS)
	trail.blend_rect(bike, Rect2i(0, 0, 720, 720), Vector2i(330, 20))
	trail.save_png("res://assets/events/vignette_abandoned_bike.png")
	_draw_item("res://art/items/energy_drink.png", """
<g transform="rotate(8 256 256)">
<path d="M180 118 Q256 92 332 118 L346 150 L346 392 Q340 420 326 428 Q256 446 186 428 Q172 420 166 392 L166 150 Z" fill="#a9adae"/>
<path d="M166 176 Q256 200 346 176 L346 376 Q256 400 166 376 Z" fill="#5f8f6b"/>
<path d="M310 186 L346 176 L346 376 L310 386 Z" fill="#4b7557"/>
<ellipse cx="256" cy="120" rx="76" ry="20" fill="#c6c8c6"/>
<path d="M236 116 q20 -10 40 0 q-4 12 -20 12 q-16 0 -20 -12 z" fill="#8b8f90"/>
<path d="M276 206 L214 300 L252 300 L232 372 L302 268 L262 268 L286 206 Z" fill="#e3b94a"/>
</g>""")
	_draw_item("res://art/items/hand_pump.png", """
<g transform="rotate(20 256 256)">
<path d="M246 70 L266 70 L266 190 L246 190 Z" fill="#a9adae"/>
<path d="M176 52 Q256 36 336 52 L336 84 Q256 70 176 84 Z" fill="#8a5f3c"/>
<path d="M212 176 L300 176 L300 392 L212 392 Z" fill="#7f9aa3"/>
<path d="M276 176 L300 176 L300 392 L276 392 Z" fill="#657f88"/>
<path d="M204 164 L308 164 L308 196 L204 196 Z" fill="#b07a45"/>
<path d="M204 376 L308 376 L308 408 L204 408 Z" fill="#b07a45"/>
<path d="M240 408 L272 408 L272 462 L240 462 Z" fill="#5d5a55"/>
<path d="M300 222 L362 222 Q384 224 384 250 L384 296 L356 296 L356 252 L300 252 Z" fill="#5d5a55"/>
<path d="M370 316 q-16 24 0 34 q16 -10 0 -34 z" fill="#5fa3c4"/>
</g>""")
	quit()


func _load(path: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image


## 밝기는 그대로 두고 색만 금빛으로 바꾼다. outline이 있으면 그 안쪽만 바꾼다.
func _gild(image: Image, outline: PackedVector2Array) -> void:
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var color: Color = image.get_pixel(x, y)
			if color.a <= 0.0:
				continue
			if not outline.is_empty() and (color.g > color.r * 1.02 or not Geometry2D.is_point_in_polygon(Vector2(x, y), outline)): # 상자 앞의 풀은 그대로 둔다
				continue
			var light: float = clampf((color.get_luminance() - 0.12) / 0.55, 0.0, 1.0)
			var gold: Color = GOLD_DARK.lerp(GOLD_MID, light / 0.59) if light < 0.59 else GOLD_MID.lerp(GOLD_LIGHT, (light - 0.59) / 0.41)
			gold.a = color.a
			image.set_pixel(x, y, color.lerp(gold, 0.88))


## 갈색 외곽선과 종이 질감을 입힌 그림 (512x512, 투명 배경)
func _draw_item(path: String, body: String) -> void:
	var image: Image = Image.new()
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='512' height='512' viewBox='0 0 512 512'><g stroke='%s' stroke-width='9' stroke-linejoin='round'>%s</g></svg>" % [INK, body])
	image.convert(Image.FORMAT_RGBA8)
	var paper: FastNoiseLite = FastNoiseLite.new()
	paper.seed = 7
	paper.frequency = 0.012
	var wobble: FastNoiseLite = FastNoiseLite.new()
	wobble.seed = 11
	wobble.frequency = 0.02
	var out: Image = Image.create(512, 512, false, Image.FORMAT_RGBA8)
	for y: int in range(512):
		for x: int in range(512):
			var color: Color = image.get_pixel(clampi(x + roundi(wobble.get_noise_2d(x, y) * 7.0), 0, 511), clampi(y + roundi(wobble.get_noise_2d(x + 900, y) * 7.0), 0, 511))
			var shade: float = 1.0 + paper.get_noise_2d(x, y) * 0.28
			out.set_pixel(x, y, Color(color.r * shade, color.g * shade, color.b * shade, color.a))
	out.save_png(path)
