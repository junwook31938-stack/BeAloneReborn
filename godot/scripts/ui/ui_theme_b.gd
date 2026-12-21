class_name UiThemeB
extends RefCounted
## BeAloneReborn 시안 B(Warm Parchment & Antique Gold) 팔레트 및 StyleBox 빌더.
##
## 핵심 팔레트:
## - 크림 바탕: #F8F4EC
## - 샌드 서브 카드: #F5EBE0
## - 골드 테두리/강조: #D4AF37

const COLOR_CREAM: Color = Color(0.972549, 0.956863, 0.92549, 1.0)        # #F8F4EC 크림 양피지
const COLOR_PARCHMENT_BRIGHT: Color = Color(0.980392, 0.960784, 0.909804, 1.0) # #FAF5E8 밝은 양피지
const COLOR_SAND: Color = Color(0.960784, 0.921569, 0.878431, 1.0)        # #F5EBE0 따뜻한 샌드
const COLOR_GOLD: Color = Color(0.831373, 0.686275, 0.215686, 1.0)        # #D4AF37 앤틱 골드
const COLOR_HONEY_GOLD: Color = Color(0.901961, 0.737255, 0.345098, 1.0)  # #E6BC58 허니 골드
const COLOR_GOLD_DARK: Color = Color(0.619608, 0.490196, 0.109804, 1.0)   # #9E7D1C
const COLOR_GOLD_SOFT: Color = Color(0.960784, 0.909804, 0.752941, 1.0)   # #F5E8C0
const COLOR_SAND_DEEP: Color = Color(0.898039, 0.839216, 0.768627, 1.0)   # #E5D6C4
const COLOR_WOOD_FRAME: Color = Color(0.603922, 0.419608, 0.270588, 1.0)  # #9A6B45 우드 프레임
const COLOR_WOOD_DARK: Color = Color(0.427451, 0.286275, 0.172549, 1.0)   # #6D492C 짙은 우드 테두리
const COLOR_WOOD_LIGHT: Color = Color(0.843137, 0.725490, 0.556863, 1.0)  # #D7B98E 햇살 테이블 우드

const COLOR_INK: Color = Color(0.243137, 0.180392, 0.133333, 1.0)         # #3E2E22 따뜻한 갈색 잉크
const COLOR_INK_MUTED: Color = Color(0.466667, 0.400000, 0.337255, 1.0)   # #776656
const COLOR_OK: Color = Color(0.211765, 0.545098, 0.352941, 1.0)          # #368B5A
const COLOR_CAUTION: Color = Color(0.760784, 0.478431, 0.117647, 1.0)     # #C27A1E
const COLOR_WARN: Color = Color(0.839216, 0.301961, 0.243137, 1.0)        # #D64D3E 코랄 레드
const COLOR_INFO: Color = Color(0.223529, 0.486275, 0.654902, 1.0)        # #397CA7
const COLOR_STRESS_PURPLE: Color = Color(0.556863, 0.368627, 0.658824, 1.0) # #8E5EA8 스트레스 보라

const COLOR_SCRIM: Color = Color(0.18, 0.13, 0.09, 0.54)
const COLOR_MENU_SCRIM: Color = Color(0.843137, 0.725490, 0.556863, 0.94)


static func create_panel_style(
	bg_color: Color = COLOR_CREAM,
	border_color: Color = COLOR_GOLD,
	border_width: int = 1,
	corner_radius: int = 8,
	pad_x: float = 12.0,
	pad_y: float = 10.0
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = pad_x
	style.content_margin_top = pad_y
	style.content_margin_right = pad_x
	style.content_margin_bottom = pad_y
	return style


static func create_inset_style(
	bg_color: Color = COLOR_SAND,
	border_color: Color = Color(0.831373, 0.686275, 0.215686, 0.68)
) -> StyleBoxFlat:
	return create_panel_style(bg_color, border_color, 1, 6, 8.0, 6.0)


static func create_popup_style(accent: Color = COLOR_GOLD) -> StyleBoxFlat:
	var style: StyleBoxFlat = create_panel_style(COLOR_CREAM, accent, 2, 10, 16.0, 14.0)
	style.shadow_color = Color(0.10, 0.08, 0.06, 0.24)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


static func create_translucent_log_style(
	bg_alpha: float = 0.72,
	border_alpha: float = 0.90,
	pad_x: float = 10.0,
	pad_y: float = 6.0
) -> StyleBoxFlat:
	var bg: Color = Color(COLOR_CREAM.r, COLOR_CREAM.g, COLOR_CREAM.b, clampf(bg_alpha, 0.65, 0.78))
	var border: Color = Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, clampf(border_alpha, 0.45, 1.0))
	return create_panel_style(bg, border, 1, 8, pad_x, pad_y)


static func create_banner_style(accent: Color) -> StyleBoxFlat:
	var bg: Color = COLOR_SAND.lerp(accent, 0.14)
	bg.a = 0.96
	var border: Color = Color(accent.r, accent.g, accent.b, 0.92)
	return create_panel_style(bg, border, 1, 6, 8.0, 4.0)


static func create_pill_style(
	bg_color: Color = COLOR_SAND,
	border_color: Color = COLOR_GOLD,
	pad_x: float = 8.0,
	pad_y: float = 3.0
) -> StyleBoxFlat:
	return create_panel_style(bg_color, border_color, 1, 10, pad_x, pad_y)


static func create_button_style(
	bg_color: Color,
	border_color: Color = COLOR_GOLD,
	border_width: int = 2,
	corner_radius: int = 8,
	pad_x: float = 14.0,
	pad_y: float = 8.0
) -> StyleBoxFlat:
	return create_panel_style(bg_color, border_color, border_width, corner_radius, pad_x, pad_y)


static func apply_button_theme(button: Button, variant: StringName = &"secondary") -> void:
	if button == null:
		return
	match variant:
		&"primary", &"gold":
			button.add_theme_stylebox_override("normal", create_button_style(COLOR_GOLD, COLOR_GOLD_DARK, 1, 6))
			button.add_theme_stylebox_override("hover", create_button_style(COLOR_GOLD.lightened(0.10), COLOR_GOLD_DARK, 1, 6))
			button.add_theme_stylebox_override("pressed", create_button_style(COLOR_GOLD_DARK, COLOR_GOLD_DARK, 1, 6))
			button.add_theme_stylebox_override("disabled", create_button_style(COLOR_SAND_DEEP, Color(0.68, 0.62, 0.54, 0.65), 1, 6))
			button.add_theme_color_override("font_color", COLOR_INK)
			button.add_theme_color_override("font_hover_color", COLOR_INK)
			button.add_theme_color_override("font_pressed_color", COLOR_CREAM)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		&"danger":
			button.add_theme_stylebox_override("normal", create_button_style(COLOR_WARN, COLOR_WARN.darkened(0.25), 1, 6))
			button.add_theme_stylebox_override("hover", create_button_style(COLOR_WARN.lightened(0.10), COLOR_WARN.darkened(0.25), 1, 6))
			button.add_theme_stylebox_override("pressed", create_button_style(COLOR_WARN.darkened(0.15), COLOR_WARN.darkened(0.35), 1, 6))
			button.add_theme_stylebox_override("disabled", create_button_style(COLOR_SAND_DEEP, Color(0.68, 0.62, 0.54, 0.65), 1, 6))
			button.add_theme_color_override("font_color", COLOR_CREAM)
			button.add_theme_color_override("font_hover_color", COLOR_CREAM)
			button.add_theme_color_override("font_pressed_color", COLOR_CREAM)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		&"ok":
			button.add_theme_stylebox_override("normal", create_button_style(COLOR_OK, COLOR_OK.darkened(0.25), 1, 6))
			button.add_theme_stylebox_override("hover", create_button_style(COLOR_OK.lightened(0.10), COLOR_OK.darkened(0.25), 1, 6))
			button.add_theme_stylebox_override("pressed", create_button_style(COLOR_OK.darkened(0.15), COLOR_OK.darkened(0.35), 1, 6))
			button.add_theme_stylebox_override("disabled", create_button_style(COLOR_SAND_DEEP, Color(0.68, 0.62, 0.54, 0.65), 1, 6))
			button.add_theme_color_override("font_color", COLOR_CREAM)
			button.add_theme_color_override("font_hover_color", COLOR_CREAM)
			button.add_theme_color_override("font_pressed_color", COLOR_CREAM)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		&"pill":
			button.add_theme_stylebox_override("normal", create_button_style(COLOR_CREAM, COLOR_GOLD, 1, 12, 10.0, 4.0))
			button.add_theme_stylebox_override("hover", create_button_style(COLOR_GOLD_SOFT, COLOR_GOLD_DARK, 1, 12, 10.0, 4.0))
			button.add_theme_stylebox_override("pressed", create_button_style(COLOR_SAND_DEEP, COLOR_GOLD_DARK, 1, 12, 10.0, 4.0))
			button.add_theme_stylebox_override("disabled", create_button_style(COLOR_SAND, Color(0.68, 0.62, 0.54, 0.55), 1, 12, 10.0, 4.0))
			button.add_theme_color_override("font_color", COLOR_INK)
			button.add_theme_color_override("font_hover_color", COLOR_INK)
			button.add_theme_color_override("font_pressed_color", COLOR_INK)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		&"menu_card":
			var mc_norm: StyleBoxFlat = create_button_style(COLOR_CREAM, COLOR_WOOD_FRAME, 3, 10, 18.0, 10.0)
			mc_norm.shadow_color = Color(0.22, 0.15, 0.08, 0.28)
			mc_norm.shadow_size = 6
			mc_norm.shadow_offset = Vector2(0.0, 3.0)
			var mc_hov: StyleBoxFlat = create_button_style(COLOR_GOLD_SOFT, COLOR_WOOD_DARK, 3, 10, 18.0, 10.0)
			mc_hov.shadow_color = Color(0.22, 0.15, 0.08, 0.32)
			mc_hov.shadow_size = 8
			mc_hov.shadow_offset = Vector2(0.0, 4.0)
			var mc_prs: StyleBoxFlat = create_button_style(COLOR_SAND_DEEP, COLOR_WOOD_DARK, 3, 10, 18.0, 10.0)
			var mc_dis: StyleBoxFlat = create_button_style(Color(0.93, 0.90, 0.85, 0.82), Color(0.65, 0.58, 0.49, 0.65), 2, 10, 18.0, 10.0)
			button.add_theme_stylebox_override("normal", mc_norm)
			button.add_theme_stylebox_override("hover", mc_hov)
			button.add_theme_stylebox_override("pressed", mc_prs)
			button.add_theme_stylebox_override("disabled", mc_dis)
			button.add_theme_color_override("font_color", COLOR_WOOD_DARK)
			button.add_theme_color_override("font_hover_color", COLOR_INK)
			button.add_theme_color_override("font_pressed_color", COLOR_INK)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		&"menu_gold":
			var mg_norm: StyleBoxFlat = create_button_style(Color(0.95, 0.85, 0.56, 0.98), COLOR_GOLD_DARK, 3, 10, 18.0, 10.0)
			mg_norm.shadow_color = Color(0.24, 0.16, 0.08, 0.32)
			mg_norm.shadow_size = 8
			mg_norm.shadow_offset = Vector2(0.0, 4.0)
			var mg_hov: StyleBoxFlat = create_button_style(Color(0.98, 0.89, 0.62, 1.0), COLOR_WOOD_DARK, 3, 10, 18.0, 10.0)
			mg_hov.shadow_color = Color(0.24, 0.16, 0.08, 0.36)
			mg_hov.shadow_size = 10
			mg_hov.shadow_offset = Vector2(0.0, 5.0)
			var mg_prs: StyleBoxFlat = create_button_style(COLOR_GOLD, COLOR_WOOD_DARK, 3, 10, 18.0, 10.0)
			var mg_dis: StyleBoxFlat = create_button_style(Color(0.92, 0.88, 0.80, 0.82), Color(0.68, 0.60, 0.48, 0.65), 2, 10, 18.0, 10.0)
			button.add_theme_stylebox_override("normal", mg_norm)
			button.add_theme_stylebox_override("hover", mg_hov)
			button.add_theme_stylebox_override("pressed", mg_prs)
			button.add_theme_stylebox_override("disabled", mg_dis)
			button.add_theme_color_override("font_color", COLOR_WOOD_DARK)
			button.add_theme_color_override("font_hover_color", COLOR_INK)
			button.add_theme_color_override("font_pressed_color", COLOR_INK)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		_:
			button.add_theme_stylebox_override("normal", create_button_style(COLOR_SAND, COLOR_GOLD, 1, 6))
			button.add_theme_stylebox_override("hover", create_button_style(COLOR_GOLD_SOFT, COLOR_GOLD_DARK, 1, 6))
			button.add_theme_stylebox_override("pressed", create_button_style(COLOR_SAND_DEEP, COLOR_GOLD_DARK, 1, 6))
			button.add_theme_stylebox_override("disabled", create_button_style(Color(0.92, 0.89, 0.84, 0.82), Color(0.72, 0.66, 0.58, 0.65), 1, 6))
			button.add_theme_color_override("font_color", COLOR_INK)
			button.add_theme_color_override("font_hover_color", COLOR_INK)
			button.add_theme_color_override("font_pressed_color", COLOR_INK)
			button.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)


static func create_bar_bg_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_SAND_DEEP
	style.border_color = Color(COLOR_GOLD.r, COLOR_GOLD.g, COLOR_GOLD.b, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


static func create_bar_fill_style(fill_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(fill_color.r, fill_color.g, fill_color.b, 0.86)
	style.set_corner_radius_all(3)
	return style


## 시안 B 테이블탑 보드 책 프레임 (외곽 우드 테두리 + 밝은 크림 양피지)
static func create_board_book_frame_style(pad_x: float = 18.0, pad_y: float = 14.0) -> StyleBoxFlat:
	var style: StyleBoxFlat = create_panel_style(COLOR_CREAM, COLOR_WOOD_FRAME, 4, 12, pad_x, pad_y)
	style.shadow_color = Color(0.22, 0.15, 0.09, 0.32)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0.0, 5.0)
	return style


## 시안 B 상단 중앙 5대 수치 바이탈 리본 바
static func create_top_ribbon_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = create_panel_style(COLOR_CREAM, COLOR_WOOD_FRAME, 3, 12, 22.0, 10.0)
	style.shadow_color = Color(0.20, 0.14, 0.08, 0.26)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


## 시안 B 메인 메뉴 우하단 핀 꽂힌 LATEST RECORD 메모 카드
static func create_pinned_note_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = create_panel_style(Color(0.99, 0.97, 0.92, 1.0), COLOR_WOOD_FRAME, 2, 6, 14.0, 12.0)
	style.shadow_color = Color(0.20, 0.14, 0.08, 0.28)
	style.shadow_size = 8
	style.shadow_offset = Vector2(3.0, 4.0)
	return style


## 시안 B 하단 우드 보드 독 스타일
static func create_wood_dock_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = create_panel_style(COLOR_WOOD_FRAME.lightened(0.18), COLOR_WOOD_DARK, 3, 12, 14.0, 10.0)
	style.shadow_color = Color(0.18, 0.12, 0.07, 0.30)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


## 시안 B 2x2 말풍선 액션 토스트 내부 카드
static func create_toast_card_style() -> StyleBoxFlat:
	return create_panel_style(Color(0.99, 0.975, 0.94, 1.0), COLOR_SAND_DEEP.darkened(0.12), 2, 10, 12.0, 9.0)
