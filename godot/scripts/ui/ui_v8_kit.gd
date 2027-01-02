class_name UiV8Kit
extends RefCounted
## WildCamp v8 목업(Warm Watercolor Tabletop / Wood & Brass Frame / Cream Parchment)
## 공용 v8 PNG 9-slice·아이콘·엠블럼 로더, 프로시저럴 폴백 텍스처, 장식 드로잉 유틸리티.

const V8_ART_DIR: String = "res://art/ui/v8/"
const V8_ICON_FILES: Dictionary = {
	&"sun_morning": "icon_phase_morning.png",
	&"ap_diamond": "icon_ap_diamond.png",
	&"stat_tent": "icon_stat_days.png",
	&"slider_knob_brass": "slider_knob_brass.png",
}
const BUTTON_ART_DIR: String = "res://art/ui/buttons/"
const SHEET_BUTTON_COLORS: Dictionary = { # 버튼 종류 → 시안 색 (tools/art/button_sheet.py)
	&"gold": "gold",
	&"cream": "cream",
	&"copper": "orange",
	&"danger": "red",
	&"ok": "green",
}

const PARCHMENT: Color = Color("#FAF5E8")
const PARCHMENT_WARM: Color = Color("#F3EAD4")
const PARCHMENT_DEEP: Color = Color("#E6D8BA")
const WOOD_LIGHT: Color = Color("#A57A4E")
const WOOD_MID: Color = Color("#8C6239")
const WOOD_DARK: Color = Color("#5C3E22")
const WOOD_INK: Color = Color("#3D2816")
const BRASS_BRIGHT: Color = Color("#ECD184")
const BRASS_GOLD: Color = Color("#D4AF37")
const BRASS_MID: Color = Color("#B8904D")
const BRASS_DARK: Color = Color("#7A5C24")
const INK: Color = Color("#3E2E22")
const INK_MUTED: Color = Color("#6E5A47")
const CRIMSON: Color = Color("#A83B2E")
const CRIMSON_DARK: Color = Color("#6E2219")
const COPPER: Color = Color("#C4743B")
const COPPER_DARK: Color = Color("#7F431B")
const FOREST_GREEN: Color = Color("#4E7D4A")
const FELT_BG: Color = Color("#D6D2B4")
const FELT_EDGE: Color = Color("#B4AE8B")

static var _tex_cache: Dictionary = {}
static var _style_cache: Dictionary = {}


static func _load_v8_texture(filename: String) -> Texture2D:
	var key: String = "v8_raw_%s" % filename
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var path: String = V8_ART_DIR + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _load_v8_resized_image_texture(filename: String, sz: int) -> ImageTexture:
	var src: Texture2D = _load_v8_texture(filename)
	if src == null:
		return null
	var img: Image = src.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	var target_sz: int = maxi(1, sz)
	if img.get_width() != target_sz or img.get_height() != target_sz:
		img.resize(target_sz, target_sz, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func _set_px_blend(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or col.a <= 0.0:
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, col)
		return
	var dst: Color = img.get_pixel(x, y)
	var out_a: float = col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.0001:
		return
	var r: float = (col.r * col.a + dst.r * dst.a * (1.0 - col.a)) / out_a
	var g: float = (col.g * col.a + dst.g * dst.a * (1.0 - col.a)) / out_a
	var b: float = (col.b * col.a + dst.b * dst.a * (1.0 - col.a)) / out_a
	img.set_pixel(x, y, Color(r, g, b, out_a))


static func _fill_circle_aa(img: Image, cx: float, cy: float, radius: float, col: Color) -> void:
	var x0: int = maxi(0, floori(cx - radius - 1.5))
	var x1: int = mini(img.get_width() - 1, ceili(cx + radius + 1.5))
	var y0: int = maxi(0, floori(cy - radius - 1.5))
	var y1: int = mini(img.get_height() - 1, ceili(cy + radius + 1.5))
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d: float = Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			var cov: float = clampf(radius + 0.6 - d, 0.0, 1.0)
			if cov > 0.0:
				_set_px_blend(img, x, y, Color(col.r, col.g, col.b, col.a * cov))


static func _draw_line_aa(img: Image, p0: Vector2, p1: Vector2, thickness: float, col: Color) -> void:
	var half_t: float = thickness * 0.5
	var x0: int = maxi(0, floori(minf(p0.x, p1.x) - half_t - 1.5))
	var x1: int = mini(img.get_width() - 1, ceili(maxf(p0.x, p1.x) + half_t + 1.5))
	var y0: int = maxi(0, floori(minf(p0.y, p1.y) - half_t - 1.5))
	var y1: int = mini(img.get_height() - 1, ceili(maxf(p0.y, p1.y) + half_t + 1.5))
	var seg: Vector2 = p1 - p0
	var seg_len_sq: float = maxf(0.0001, seg.length_squared())
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var t: float = clampf((p - p0).dot(seg) / seg_len_sq, 0.0, 1.0)
			var d: float = p.distance_to(p0 + seg * t)
			var cov: float = clampf(half_t + 0.55 - d, 0.0, 1.0)
			if cov > 0.0:
				_set_px_blend(img, x, y, Color(col.r, col.g, col.b, col.a * cov))


static func _fill_rounded_rect(img: Image, rect: Rect2, radius: float, col: Color) -> void:
	var x0: int = maxi(0, floori(rect.position.x))
	var x1: int = mini(img.get_width() - 1, ceili(rect.end.x) - 1)
	var y0: int = maxi(0, floori(rect.position.y))
	var y1: int = mini(img.get_height() - 1, ceili(rect.end.y) - 1)
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var px: float = float(x) + 0.5
			var py: float = float(y) + 0.5
			var qx: float = maxf(rect.position.x + r - px, maxf(0.0, px - (rect.end.x - r)))
			var qy: float = maxf(rect.position.y + r - py, maxf(0.0, py - (rect.end.y - r)))
			var d: float = Vector2(qx, qy).length() - r
			var cov: float = clampf(0.55 - d, 0.0, 1.0)
			if cov > 0.0:
				_set_px_blend(img, x, y, Color(col.r, col.g, col.b, col.a * cov))


static func _hash_grain(x: int, y: int) -> float:
	var n: int = (x * 374761393 + y * 668265263) ^ ((x + y) * 1274126177)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 255) / 255.0 - 0.5


static func _draw_brass_rivet(img: Image, cx: float, cy: float, r: float) -> void:
	_fill_circle_aa(img, cx, cy + 0.7, r + 0.9, WOOD_INK)
	_fill_circle_aa(img, cx, cy, r, BRASS_MID)
	_fill_circle_aa(img, cx - r * 0.25, cy - r * 0.25, r * 0.58, BRASS_BRIGHT)


## 목업 v8 대형 모달용 우드 액자 + L자형 황동 코너 브래킷 + 리벳 + 양피지 내부 9-slice 텍스처.
static func get_wood_modal_frame_texture(inner_bg: Color = PARCHMENT, thick_wood: bool = true) -> ImageTexture:
	var key: String = "wood_modal_%s_%s" % [inner_bg.to_html(true), "thick" if thick_wood else "thin"]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz: int = 96
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var bw: int = 12 if thick_wood else 7
	var bracket_len: int = 22 if thick_wood else 14
	var bracket_w: int = 7 if thick_wood else 5

	# 1. 외곽 잉크 테두리 & 우드 프레임 본체 (미세 나뭇결 포함)
	_fill_rounded_rect(img, Rect2(0, 0, sz, sz), 6.0, WOOD_INK)
	for y: int in range(2, sz - 2):
		for x: int in range(2, sz - 2):
			if x >= bw and x < sz - bw and y >= bw and y < sz - bw:
				continue
			var grain: float = sin(float(y) * 0.65 + float(x) * 0.08) * 0.035 + _hash_grain(x, y) * 0.03
			var bevel: float = 0.0
			if y < bw:
				bevel = lerpf(0.08, -0.06, float(y - 2) / float(maxi(1, bw - 2)))
			elif y >= sz - bw:
				bevel = lerpf(-0.04, -0.14, float(y - (sz - bw)) / float(maxi(1, bw - 2)))
			elif x < bw:
				bevel = lerpf(0.05, -0.05, float(x - 2) / float(maxi(1, bw - 2)))
			else:
				bevel = lerpf(-0.04, -0.10, float(x - (sz - bw)) / float(maxi(1, bw - 2)))
			var col: Color = WOOD_MID.lightened(maxf(0.0, bevel + grain)).darkened(maxf(0.0, -(bevel + grain)))
			img.set_pixel(x, y, col)

	# 2. 우드 안쪽 어두운 잉크선 + 크림 양피지 채움 (미세 종이 질감 + 가장자리 음영)
	_fill_rounded_rect(img, Rect2(bw - 1, bw - 1, sz - (bw - 1) * 2, sz - (bw - 1) * 2), 2.0, WOOD_INK)
	for y: int in range(bw + 1, sz - bw - 1):
		for x: int in range(bw + 1, sz - bw - 1):
			var edge_d: int = mini(mini(x - (bw + 1), sz - bw - 2 - x), mini(y - (bw + 1), sz - bw - 2 - y))
			var vignette: float = clampf(1.0 - float(edge_d) / 10.0, 0.0, 1.0) * 0.055
			var g: float = _hash_grain(x, y) * 0.018
			var pcol: Color = inner_bg.darkened(maxf(0.0, vignette - g))
			img.set_pixel(x, y, pcol)

	# 3. 내부 황동 이중 장식선
	var in1: int = bw + 4
	for i: int in range(in1, sz - in1):
		_set_px_blend(img, i, in1, Color(BRASS_MID, 0.55))
		_set_px_blend(img, i, sz - 1 - in1, Color(BRASS_MID, 0.55))
		_set_px_blend(img, in1, i, Color(BRASS_MID, 0.55))
		_set_px_blend(img, sz - 1 - in1, i, Color(BRASS_MID, 0.55))

	# 4. 4모서리 L자형 황동 코너 브래킷 + 리벳
	var corners: Array = [
		[0, 0, 1, 1],
		[sz - 1, 0, -1, 1],
		[0, sz - 1, 1, -1],
		[sz - 1, sz - 1, -1, -1],
	]
	for c: Array in corners:
		var ox: int = int(c[0])
		var oy: int = int(c[1])
		var sx: int = int(c[2])
		var sy: int = int(c[3])
		for dy: int in range(bracket_len):
			for dx: int in range(bracket_len):
				var on_arm: bool = dx < bracket_w or dy < bracket_w
				if not on_arm:
					continue
				var px: int = ox + dx * sx
				var py: int = oy + dy * sy
				var is_edge: bool = dx == 0 or dy == 0 or dx == bracket_len - 1 or dy == bracket_len - 1 or (dx == bracket_w - 1 and dy >= bracket_w - 1) or (dy == bracket_w - 1 and dx >= bracket_w - 1)
				var bcol: Color = WOOD_INK if is_edge else (BRASS_BRIGHT if (dx < 2 or dy < 2) else BRASS_MID)
				img.set_pixel(px, py, bcol)
		var r_off: float = float(bracket_w) * 0.55
		_draw_brass_rivet(img, float(ox) + r_off * float(sx), float(oy) + r_off * float(sy), 2.3 if thick_wood else 1.8)
		if thick_wood:
			_draw_brass_rivet(img, float(ox) + float(bracket_len - 5) * float(sx), float(oy) + r_off * float(sy), 1.6)
			_draw_brass_rivet(img, float(ox) + r_off * float(sx), float(oy) + float(bracket_len - 5) * float(sy), 1.6)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func create_wood_modal_style(pad: Vector4 = Vector4(24.0, 20.0, 24.0, 20.0), inner_bg: Color = PARCHMENT, thick_wood: bool = true) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	if thick_wood and inner_bg.is_equal_approx(PARCHMENT):
		var panel_tex: Texture2D = _load_v8_texture("panel_wood_brass.png")
		if panel_tex != null:
			sb.texture = panel_tex
			sb.texture_margin_left = 32.0
			sb.texture_margin_top = 32.0
			sb.texture_margin_right = 32.0
			sb.texture_margin_bottom = 32.0
	if sb.texture == null:
		sb.texture = get_wood_modal_frame_texture(inner_bg, thick_wood)
		var m: float = 28.0 if thick_wood else 18.0
		sb.texture_margin_left = m
		sb.texture_margin_top = m
		sb.texture_margin_right = m
		sb.texture_margin_bottom = m
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


## 입체 베벨 버튼 9-slice 텍스처 (gold / cream / copper / danger / wood_tab)
static func get_bevel_button_texture(variant: StringName, state: StringName) -> ImageTexture:
	var key: String = "btn_%s_%s" % [String(variant), String(state)]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w: int = 96
	var h: int = 48
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var top_col: Color = PARCHMENT
	var bot_col: Color = PARCHMENT_DEEP
	var border_col: Color = WOOD_DARK
	var inner_line: Color = Color(BRASS_MID, 0.55)
	match variant:
		&"gold":
			top_col = Color("#EED183")
			bot_col = Color("#C4983E")
			border_col = WOOD_INK
			inner_line = Color("#FFF3C4", 0.65)
		&"copper":
			top_col = Color("#D88649")
			bot_col = Color("#A85426")
			border_col = Color("#4F2510")
			inner_line = Color("#F5BE89", 0.55)
		&"danger":
			top_col = Color("#D46252")
			bot_col = Color("#A23A2D")
			border_col = CRIMSON_DARK
			inner_line = Color("#F2A89C", 0.55)
		&"wood_tab":
			top_col = Color("#9B7249")
			bot_col = Color("#734E2C")
			border_col = WOOD_INK
			inner_line = Color(BRASS_MID, 0.45)
		_:
			top_col = PARCHMENT
			bot_col = PARCHMENT_WARM
			border_col = WOOD_FRAME_OR_DARK()
			inner_line = Color(BRASS_MID, 0.45)

	match state:
		&"hover":
			top_col = top_col.lightened(0.08)
			bot_col = bot_col.lightened(0.06)
		&"pressed":
			var tmp: Color = top_col.darkened(0.10)
			top_col = bot_col.darkened(0.08)
			bot_col = tmp
		&"disabled":
			top_col = top_col.lerp(Color("#C8BFB0"), 0.55)
			bot_col = bot_col.lerp(Color("#B6AC9C"), 0.55)
			border_col = border_col.lerp(Color("#8A7E6E"), 0.45)

	# 하단 그림자
	_fill_rounded_rect(img, Rect2(2, 4, w - 4, h - 4), 7.0, Color(0.18, 0.11, 0.05, 0.28))
	# 외곽 테두리
	_fill_rounded_rect(img, Rect2(2, 1, w - 4, h - 5), 7.0, border_col)
	# 내부 그라데이션 채움
	for y: int in range(3, h - 6):
		var t: float = float(y - 3) / float(maxi(1, h - 10))
		var row_col: Color = top_col.lerp(bot_col, t)
		for x: int in range(4, w - 4):
			var g: float = _hash_grain(x, y) * 0.014
			_set_px_blend(img, x, y, row_col.lightened(maxf(0.0, g)).darkened(maxf(0.0, -g)))
	# 상단 하이라이트 라인 & 내부 얇은 황동선
	for x: int in range(8, w - 8):
		_set_px_blend(img, x, 4, Color(1.0, 0.98, 0.90, 0.52 if state != &"pressed" else 0.15))
		_set_px_blend(img, x, 6, inner_line)
		_set_px_blend(img, x, h - 9, inner_line)
	for y: int in range(6, h - 8):
		_set_px_blend(img, 7, y, inner_line)
		_set_px_blend(img, w - 8, y, inner_line)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func WOOD_FRAME_OR_DARK() -> Color:
	return Color("#6E4E2E")


static func create_bevel_button_style(variant: StringName, state: StringName, pad: Vector4 = Vector4(14.0, 6.0, 14.0, 8.0)) -> StyleBoxTexture:
	if SHEET_BUTTON_COLORS.has(variant):
		var sheet_sb: StyleBoxTexture = sheet_button_style(variant, state, pad)
		if sheet_sb != null:
			return sheet_sb
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = get_bevel_button_texture(variant, state)
	sb.texture_margin_left = 14.0
	sb.texture_margin_top = 12.0
	sb.texture_margin_right = 14.0
	sb.texture_margin_bottom = 14.0
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


## 버튼 시안 조각(9-slice). 그림은 2배 크기라 절반 크기로 알려야 휴대폰의 큰 UI에서도 흐리지 않다.
static func sheet_button_style(variant: StringName, state: StringName, pad: Vector4) -> StyleBoxTexture:
	var color: String = SHEET_BUTTON_COLORS.get(variant, "cream")
	var key: String = "sheet_" + color
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var path: String = BUTTON_ART_DIR + "button_%s.png" % color
		if not ResourceLoader.exists(path):
			return null
		var image: Image = (load(path) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var half: Vector2i = image.get_size() / 2
		image.generate_mipmaps()
		tex = ImageTexture.create_from_image(image)
		tex.set_size_override(half)
		_tex_cache[key] = tex
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 22.0
	sb.texture_margin_top = 17.0
	sb.texture_margin_right = 22.0
	sb.texture_margin_bottom = 17.0
	match state:
		&"hover":
			sb.modulate_color = Color(1.07, 1.07, 1.05)
		&"pressed":
			sb.modulate_color = Color(0.84, 0.81, 0.78)
		&"disabled":
			sb.modulate_color = Color(0.80, 0.80, 0.82, 0.62)
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


static func apply_bevel_button(button: Button, variant: StringName = &"cream", pad: Vector4 = Vector4(14.0, 6.0, 14.0, 8.0)) -> void:
	if button == null:
		return
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(String(state), create_bevel_button_style(variant, state, pad))
	var is_dark_bg: bool = variant == &"danger" or variant == &"ok" or variant == &"wood_tab"
	var text_col: Color = PARCHMENT if is_dark_bg else INK
	button.add_theme_color_override("font_color", text_col)
	button.add_theme_color_override("font_hover_color", text_col)
	button.add_theme_color_override("font_pressed_color", text_col)
	button.add_theme_color_override("font_focus_color", text_col)
	button.add_theme_color_override("font_disabled_color", Color(text_col, 0.55))


## 상단 리본/플래카드 타이틀 스타일 (cream 은 v8 리본 PNG, brown / crimson / gold 는 프로시저럴)
static func create_title_plaque_style(variant: StringName = &"brown", pad: Vector4 = Vector4(26.0, 6.0, 26.0, 7.0)) -> StyleBoxTexture:
	if variant == &"cream":
		var ribbon_tex: Texture2D = _load_v8_texture("ribbon_title_cream.png")
		if ribbon_tex != null:
			var cream_sb: StyleBoxTexture = StyleBoxTexture.new()
			cream_sb.texture = ribbon_tex
			cream_sb.texture_margin_left = 44.0
			cream_sb.texture_margin_top = 16.0
			cream_sb.texture_margin_right = 44.0
			cream_sb.texture_margin_bottom = 16.0
			cream_sb.content_margin_left = pad.x
			cream_sb.content_margin_top = pad.y
			cream_sb.content_margin_right = pad.z
			cream_sb.content_margin_bottom = pad.w
			return cream_sb
	var key: String = "plaque_%s" % String(variant)
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var w: int = 120
		var h: int = 44
		var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.0, 0.0, 0.0))
		var bg_top: Color = WOOD_MID
		var bg_bot: Color = WOOD_DARK
		var border: Color = WOOD_INK
		var trim: Color = BRASS_BRIGHT
		match variant:
			&"cream":
				bg_top = PARCHMENT
				bg_bot = PARCHMENT_WARM
				border = WOOD_DARK
				trim = BRASS_MID
			&"crimson":
				bg_top = Color("#B84333")
				bg_bot = Color("#87291E")
				border = Color("#4E160F")
				trim = BRASS_BRIGHT
			&"gold":
				bg_top = Color("#E7C670")
				bg_bot = Color("#C2953B")
				border = WOOD_INK
				trim = Color("#FFF4CA")
			_:
				bg_top = Color("#7A5434")
				bg_bot = Color("#5A3B21")
				border = WOOD_INK
				trim = BRASS_BRIGHT
		_fill_rounded_rect(img, Rect2(2, 3, w - 4, h - 4), 8.0, Color(0.15, 0.08, 0.03, 0.30))
		_fill_rounded_rect(img, Rect2(2, 1, w - 4, h - 5), 8.0, border)
		for y: int in range(3, h - 6):
			var t: float = float(y - 3) / float(maxi(1, h - 10))
			var c: Color = bg_top.lerp(bg_bot, t)
			for x: int in range(4, w - 4):
				_set_px_blend(img, x, y, c)
		for x: int in range(10, w - 10):
			_set_px_blend(img, x, 5, Color(trim, 0.72))
			_set_px_blend(img, x, h - 8, Color(trim, 0.72))
		_draw_brass_rivet(img, 10.0, float(h - 3) * 0.5, 2.2)
		_draw_brass_rivet(img, float(w - 10), float(h - 3) * 0.5, 2.2)
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 18.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 18.0
	sb.texture_margin_bottom = 12.0
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


## 전투 중앙 목재 + 황동 코너 + 펠트 바닥 주사위 트레이 (9-slice StyleBoxTexture)
static func create_dice_tray_style(pad: Vector4 = Vector4(18.0, 14.0, 18.0, 14.0)) -> StyleBoxTexture:
	var key: String = "dice_tray_wood"
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var sz: int = 96
		var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.0, 0.0, 0.0))
		var bw: int = 11
		# 그림자 + 우드 테두리
		_fill_rounded_rect(img, Rect2(2, 4, sz - 4, sz - 4), 6.0, Color(0.15, 0.09, 0.04, 0.30))
		_fill_rounded_rect(img, Rect2(1, 1, sz - 2, sz - 4), 6.0, WOOD_INK)
		for y: int in range(3, sz - 5):
			for x: int in range(3, sz - 3):
				if x >= bw and x < sz - bw and y >= bw and y < sz - bw - 2:
					continue
				var grain: float = sin(float(y) * 0.7 + float(x) * 0.1) * 0.04 + _hash_grain(x, y) * 0.025
				var col: Color = WOOD_MID.lightened(maxf(0.0, grain)).darkened(maxf(0.0, -grain))
				img.set_pixel(x, y, col)
		# 내부 펠트 바닥 + 벽면 그림자
		_fill_rounded_rect(img, Rect2(bw - 1, bw - 1, sz - (bw - 1) * 2, sz - (bw - 1) * 2 - 2), 2.0, WOOD_INK)
		for y: int in range(bw + 1, sz - bw - 3):
			for x: int in range(bw + 1, sz - bw - 1):
				var top_sh: float = clampf(1.0 - float(y - (bw + 1)) / 10.0, 0.0, 1.0) * 0.16
				var side_sh: float = clampf(1.0 - float(mini(x - (bw + 1), sz - bw - 2 - x)) / 8.0, 0.0, 1.0) * 0.10
				var g: float = _hash_grain(x, y) * 0.03
				var fcol: Color = FELT_BG.darkened(maxf(0.0, top_sh + side_sh - g))
				img.set_pixel(x, y, fcol)
		# 4모서리 황동 코너 브래킷
		for c: Array in [[1, 1, 1, 1], [sz - 2, 1, -1, 1], [1, sz - 4, 1, -1], [sz - 2, sz - 4, -1, -1]]:
			var ox: int = int(c[0])
			var oy: int = int(c[1])
			var sx: int = int(c[2])
			var sy: int = int(c[3])
			for dy: int in range(18):
				for dx: int in range(18):
					if dx >= 6 and dy >= 6:
						continue
					var edge: bool = dx == 0 or dy == 0 or dx == 17 or dy == 17 or (dx == 5 and dy >= 5) or (dy == 5 and dx >= 5)
					img.set_pixel(ox + dx * sx, oy + dy * sy, WOOD_INK if edge else (BRASS_BRIGHT if dx < 2 or dy < 2 else BRASS_MID))
			_draw_brass_rivet(img, float(ox) + 3.2 * float(sx), float(oy) + 3.2 * float(sy), 1.8)
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 22.0
	sb.texture_margin_top = 22.0
	sb.texture_margin_right = 22.0
	sb.texture_margin_bottom = 24.0
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	return sb


## 난이도 엠블럼 3종 (res://art/ui/v8/ PNG를 128x128 ImageTexture로 리사이즈·캐시, 미존재 시 프로시저럴 폴백)
## - &"easy": 캠핑 수통 + 초록 잎 2장
## - &"normal": 황동 나침반 + 캠핑 랜턴
## - &"hardcore": 교차 양날 도끼 + 철제 방패 + 붉은 경고 삼각
static func get_difficulty_emblem(diff_id: StringName) -> ImageTexture:
	var key: String = "diff_emblem_%s" % String(diff_id)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz: int = 128
	var emblem_file: String = "emblem_diff_easy.png" if diff_id == &"easy" else ("emblem_diff_normal.png" if diff_id == &"normal" else "emblem_diff_hardcore.png")
	var art_tex: ImageTexture = _load_v8_resized_image_texture(emblem_file, sz)
	if art_tex != null:
		_tex_cache[key] = art_tex
		return art_tex
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	match diff_id:
		&"easy":
			# 뒤쪽 큰 잎 (왼쪽)
			for i: int in range(44):
				var t: float = float(i) / 43.0
				var lx: float = lerpf(24.0, 62.0, t)
				var ly: float = lerpf(42.0, 92.0, t)
				var rr: float = sin(t * PI) * 18.0
				_fill_circle_aa(img, lx, ly, rr + 2.2, WOOD_INK)
				_fill_circle_aa(img, lx, ly, rr, Color("#6C9E54").lerp(Color("#8BB86D"), t))
			_draw_line_aa(img, Vector2(28, 48), Vector2(60, 88), 2.4, WOOD_INK)
			# 수통 본체 (중앙-오른쪽)
			_fill_circle_aa(img, 74.0, 66.0, 27.0, WOOD_INK)
			_fill_circle_aa(img, 74.0, 66.0, 24.0, Color("#7D9C63"))
			_fill_circle_aa(img, 66.0, 56.0, 12.0, Color("#9FB882", 0.55))
			# 수통 가죽 띠
			_fill_rounded_rect(img, Rect2(49, 64, 50, 16), 5.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(51, 66, 46, 12), 4.0, WOOD_MID)
			# 수통 목과 코르크 마개
			_fill_rounded_rect(img, Rect2(65, 29, 18, 16), 4.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(68, 32, 12, 11), 3.0, Color("#B99562"))
			# 앞쪽 작은 새싹 잎 (오른쪽 아래)
			for i: int in range(28):
				var t: float = float(i) / 27.0
				var lx: float = lerpf(78.0, 102.0, t)
				var ly: float = lerpf(94.0, 72.0, t)
				var rr: float = sin(t * PI) * 11.0
				_fill_circle_aa(img, lx, ly, rr + 2.0, WOOD_INK)
				_fill_circle_aa(img, lx, ly, rr, Color("#7EB25E"))

		&"normal":
			# 왼쪽 황동 나침반
			_fill_circle_aa(img, 48.0, 72.0, 30.0, WOOD_INK)
			_fill_circle_aa(img, 48.0, 72.0, 27.0, BRASS_MID)
			_fill_circle_aa(img, 48.0, 72.0, 22.0, WOOD_INK)
			_fill_circle_aa(img, 48.0, 72.0, 20.0, PARCHMENT)
			# 나침반 상단 고리
			_fill_circle_aa(img, 48.0, 38.0, 7.5, WOOD_INK)
			_fill_circle_aa(img, 48.0, 38.0, 4.5, PARCHMENT)
			# 나침반 바늘 (빨강/남색)
			_draw_line_aa(img, Vector2(48, 72), Vector2(58, 56), 4.5, CRIMSON)
			_draw_line_aa(img, Vector2(48, 72), Vector2(38, 88), 4.5, Color("#3E5468"))
			_fill_circle_aa(img, 48.0, 72.0, 3.8, BRASS_GOLD)
			# 오른쪽 캠핑 랜턴
			_fill_rounded_rect(img, Rect2(74, 34, 34, 68), 10.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(77, 46, 28, 38), 6.0, Color("#F6E6A8"))
			# 랜턴 불꽃
			_fill_circle_aa(img, 91.0, 68.0, 9.0, Color("#F09C34"))
			_fill_circle_aa(img, 91.0, 70.0, 5.0, Color("#FFF3B8"))
			# 랜턴 뚜껑 & 받침대
			_fill_rounded_rect(img, Rect2(72, 34, 38, 14), 6.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(75, 37, 32, 8), 4.0, BRASS_MID)
			_fill_rounded_rect(img, Rect2(72, 84, 38, 18), 6.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(75, 87, 32, 12), 4.0, BRASS_GOLD)

		_: # hardcore
			# 교차된 도끼 자루 2개
			_draw_line_aa(img, Vector2(28, 30), Vector2(96, 102), 11.0, WOOD_INK)
			_draw_line_aa(img, Vector2(28, 30), Vector2(96, 102), 6.5, WOOD_MID)
			_draw_line_aa(img, Vector2(100, 30), Vector2(32, 102), 11.0, WOOD_INK)
			_draw_line_aa(img, Vector2(100, 30), Vector2(32, 102), 6.5, WOOD_MID)
			# 도끼 날 (좌/우 상단)
			_fill_circle_aa(img, 32.0, 42.0, 17.0, WOOD_INK)
			_fill_circle_aa(img, 32.0, 42.0, 14.0, Color("#9EA4A8"))
			_fill_circle_aa(img, 96.0, 42.0, 17.0, WOOD_INK)
			_fill_circle_aa(img, 96.0, 42.0, 14.0, Color("#9EA4A8"))
			# 중앙 철제 방패
			_fill_rounded_rect(img, Rect2(40, 36, 48, 56), 14.0, WOOD_INK)
			_fill_rounded_rect(img, Rect2(44, 40, 40, 48), 11.0, Color("#B4ABA0"))
			_fill_rounded_rect(img, Rect2(48, 44, 32, 40), 8.0, Color("#8E867D"))
			# 방패 위 X 자국
			_draw_line_aa(img, Vector2(52, 52), Vector2(76, 78), 5.0, WOOD_MID)
			_draw_line_aa(img, Vector2(76, 52), Vector2(52, 78), 5.0, WOOD_MID)
			# 우하단 붉은 경고 삼각형
			for row: int in range(30):
				var half_w: float = float(row) * 0.62
				var y: int = 72 + row
				for dx: int in range(-ceili(half_w) - 2, ceili(half_w) + 3):
					var is_b: bool = absf(float(dx)) >= half_w - 1.5 or row <= 2 or row >= 27
					_set_px_blend(img, 92 + dx, y, WOOD_INK if is_b else CRIMSON)
			_draw_line_aa(img, Vector2(92, 81), Vector2(92, 91), 3.6, PARCHMENT)
			_fill_circle_aa(img, 92.0, 96.0, 2.2, PARCHMENT)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## 보조 아이콘 (sun_morning/ap_diamond/stat_tent/slider_knob_brass 는 v8 PNG 리사이즈·캐시, 나머지는 코드 생성)
static func get_icon_texture(kind: StringName, sz: int = 48) -> ImageTexture:
	var key: String = "v8_icon_%s_%d" % [String(kind), sz]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	if V8_ICON_FILES.has(kind):
		var art_tex: ImageTexture = _load_v8_resized_image_texture(String(V8_ICON_FILES[kind]), sz)
		if art_tex != null:
			_tex_cache[key] = art_tex
			return art_tex
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	var s: float = float(sz) / 48.0

	match kind:
		&"slider_knob_brass":
			_fill_circle_aa(img, c.x, c.y + 1.0 * s, 19.0 * s, Color(0.18, 0.10, 0.04, 0.35))
			_fill_circle_aa(img, c.x, c.y, 18.0 * s, WOOD_INK)
			_fill_circle_aa(img, c.x, c.y, 15.0 * s, BRASS_MID)
			_fill_circle_aa(img, c.x - 2.5 * s, c.y - 2.5 * s, 10.5 * s, BRASS_BRIGHT)
			_fill_circle_aa(img, c.x - 4.0 * s, c.y - 4.0 * s, 4.0 * s, Color("#FFF8DB"))
		&"ap_diamond":
			for y: int in range(sz):
				for x: int in range(sz):
					var dx: float = absf(float(x) + 0.5 - c.x)
					var dy: float = absf(float(y) + 0.5 - c.y)
					var md: float = (dx + dy) / (19.0 * s)
					if md <= 1.0:
						var col: Color = WOOD_INK if md > 0.84 else (BRASS_BRIGHT if float(y) < c.y and float(x) < c.x else (BRASS_GOLD if float(y) < c.y else BRASS_MID))
						img.set_pixel(x, y, col)
		&"sun_morning":
			for i: int in range(8):
				var ang: float = TAU * float(i) / 8.0
				var p0: Vector2 = c + Vector2.from_angle(ang) * 12.0 * s
				var p1: Vector2 = c + Vector2.from_angle(ang) * 20.0 * s
				_draw_line_aa(img, p0, p1, 4.2 * s, WOOD_INK)
				_draw_line_aa(img, p0, p1, 2.4 * s, Color("#E8A438"))
			_fill_circle_aa(img, c.x, c.y, 11.0 * s, WOOD_INK)
			_fill_circle_aa(img, c.x, c.y, 8.8 * s, Color("#F4C453"))
			_fill_circle_aa(img, c.x - 2.0 * s, c.y - 2.0 * s, 4.0 * s, Color("#FFF3B8"))
		&"stat_tent":
			# 작은 태양 + 캠핑 텐트
			_fill_circle_aa(img, 14.0 * s, 14.0 * s, 5.5 * s, Color("#EFA93B"))
			_draw_line_aa(img, Vector2(8, 38) * s, Vector2(24, 14) * s, 3.8 * s, WOOD_INK)
			_draw_line_aa(img, Vector2(40, 38) * s, Vector2(24, 14) * s, 3.8 * s, WOOD_INK)
			for row: int in range(int(22 * s)):
				var t: float = float(row) / maxf(1.0, 22.0 * s)
				var y: int = int(16.0 * s) + row
				var hw: int = int(t * 15.0 * s)
				for dx: int in range(-hw, hw + 1):
					var is_door: bool = absf(float(dx)) < t * 5.0 * s and row > int(8 * s)
					_set_px_blend(img, int(24.0 * s) + dx, y, WOOD_DARK if is_door else Color("#D8B872"))
			_draw_line_aa(img, Vector2(6, 38) * s, Vector2(42, 38) * s, 3.2 * s, WOOD_INK)
		&"stat_swords":
			_draw_line_aa(img, Vector2(10, 38) * s, Vector2(38, 10) * s, 6.0 * s, WOOD_INK)
			_draw_line_aa(img, Vector2(10, 38) * s, Vector2(38, 10) * s, 3.2 * s, Color("#CFD4D8"))
			_draw_line_aa(img, Vector2(38, 38) * s, Vector2(10, 10) * s, 6.0 * s, WOOD_INK)
			_draw_line_aa(img, Vector2(38, 38) * s, Vector2(10, 10) * s, 3.2 * s, Color("#CFD4D8"))
			_draw_line_aa(img, Vector2(12, 28) * s, Vector2(20, 36) * s, 4.0 * s, BRASS_GOLD)
			_draw_line_aa(img, Vector2(36, 28) * s, Vector2(28, 36) * s, 4.0 * s, BRASS_GOLD)
		&"stat_cause":
			# 물방울 + 하트/해골 상징
			_fill_circle_aa(img, 18.0 * s, 28.0 * s, 10.0 * s, WOOD_INK)
			_fill_circle_aa(img, 18.0 * s, 28.0 * s, 7.6 * s, Color("#569AC4"))
			_draw_line_aa(img, Vector2(18, 10) * s, Vector2(12, 26) * s, 4.0 * s, Color("#569AC4"))
			_draw_line_aa(img, Vector2(18, 10) * s, Vector2(24, 26) * s, 4.0 * s, Color("#569AC4"))
			_fill_circle_aa(img, 32.0 * s, 27.0 * s, 9.5 * s, WOOD_INK)
			_fill_circle_aa(img, 32.0 * s, 27.0 * s, 7.2 * s, CRIMSON)
			_draw_line_aa(img, Vector2(32, 21) * s, Vector2(30, 27) * s, 2.2 * s, PARCHMENT)
			_draw_line_aa(img, Vector2(30, 27) * s, Vector2(34, 33) * s, 2.2 * s, PARCHMENT)
		_:
			_fill_circle_aa(img, c.x, c.y, 14.0 * s, BRASS_GOLD)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## 4모서리 보태니컬/덩굴 필리그리 장식 그리기
static func draw_botanical_corners(canvas: Control, rect: Rect2, color: Color = Color(BRASS_MID, 0.62), inset: float = 16.0, span: float = 24.0) -> void:
	var corners: Array = [
		[rect.position + Vector2(inset, inset), Vector2(1, 1)],
		[Vector2(rect.end.x - inset, rect.position.y + inset), Vector2(-1, 1)],
		[Vector2(rect.position.x + inset, rect.end.y - inset), Vector2(1, -1)],
		[rect.end - Vector2(inset, inset), Vector2(-1, -1)],
	]
	for entry: Array in corners:
		var o: Vector2 = entry[0] as Vector2
		var d: Vector2 = entry[1] as Vector2
		# L자형 코너 곡선 + 작은 소용돌이
		canvas.draw_line(o, o + Vector2(span * d.x, 0.0), color, 1.5, true)
		canvas.draw_line(o, o + Vector2(0.0, span * d.y), color, 1.5, true)
		canvas.draw_circle(o + Vector2(4.0 * d.x, 4.0 * d.y), 2.2, color)
		canvas.draw_line(o + Vector2(6.0 * d.x, 6.0 * d.y), o + Vector2(14.0 * d.x, 14.0 * d.y), color, 1.3, true)
		canvas.draw_circle(o + Vector2(span * d.x, 0.0), 1.8, color)
		canvas.draw_circle(o + Vector2(0.0, span * d.y), 1.8, color)


## 은은한 지형 등고선 장식 (메인 메뉴 우측 상단 / 좌측 하단 및 맵 배경용)
static func draw_topographic_contours(canvas: Control, rect: Rect2, color: Color = Color(BRASS_MID, 0.14)) -> void:
	for ring: int in range(5):
		var r: float = 70.0 + float(ring) * 34.0
		var pts_tr: PackedVector2Array = PackedVector2Array()
		var pts_bl: PackedVector2Array = PackedVector2Array()
		for i: int in range(18):
			var t: float = float(i) / 17.0
			var ang: float = lerpf(PI * 0.5, PI, t)
			var wave: float = sin(t * PI * 3.0 + float(ring)) * 10.0
			pts_tr.append(Vector2(rect.end.x, rect.position.y) + Vector2.from_angle(ang) * (r + wave))
			var ang2: float = lerpf(-PI * 0.5, 0.0, t)
			pts_bl.append(Vector2(rect.position.x, rect.end.y) + Vector2.from_angle(ang2) * (r * 0.85 + wave))
		canvas.draw_polyline(pts_tr, color, 1.3, true)
		canvas.draw_polyline(pts_bl, color, 1.3, true)


## 점선 사각형 그리기 (가방 빈 슬롯 / 장착 장비 빈 슬롯 / 유물 빈 슬롯용)
static func draw_dashed_rect(canvas: Control, rect: Rect2, color: Color, dash: float = 6.0, gap: float = 4.0, width: float = 1.6) -> void:
	var edges: Array = [
		[rect.position, Vector2(rect.end.x, rect.position.y)],
		[Vector2(rect.end.x, rect.position.y), rect.end],
		[rect.end, Vector2(rect.position.x, rect.end.y)],
		[Vector2(rect.position.x, rect.end.y), rect.position],
	]
	for edge: Array in edges:
		var p0: Vector2 = edge[0] as Vector2
		var p1: Vector2 = edge[1] as Vector2
		var dist: float = p0.distance_to(p1)
		if dist < 1.0:
			continue
		var dir: Vector2 = (p1 - p0) / dist
		var pos: float = 0.0
		while pos < dist:
			var seg_end: float = minf(pos + dash, dist)
			canvas.draw_line(p0 + dir * pos, p0 + dir * seg_end, color, width, true)
			pos += dash + gap


## 설정 화면 v8 황동 슬라이더 스타일 적용 (나무 트랙 + 황금 채움 + 입체 황동 원형 노브)
static func apply_v8_slider(slider: HSlider) -> void:
	if slider == null:
		return
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color("#6B4E31")
	track.border_color = WOOD_INK
	track.set_border_width_all(2)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5.0
	track.content_margin_bottom = 5.0
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = BRASS_GOLD
	fill.border_color = WOOD_INK
	fill.set_border_width_all(2)
	fill.set_corner_radius_all(5)
	var knob: ImageTexture = get_icon_texture(&"slider_knob_brass", 26)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", knob)
	slider.add_theme_icon_override("grabber_highlight", knob)
	slider.add_theme_icon_override("grabber_disabled", knob)
