class_name UiThemeB
extends RefCounted
## BeAloneReborn 시안 B(Warm Parchment & Antique Gold) 팔레트 및 StyleBox 빌더.
##
## 핵심 팔레트:
## - 크림 바탕: #F8F4EC
## - 샌드 서브 카드: #F5EBE0
## - 골드 테두리/강조: #D4AF37

const COLOR_CREAM: Color = Color(0.972549, 0.956863, 0.92549, 1.0)       # #F8F4EC
const COLOR_SAND: Color = Color(0.960784, 0.921569, 0.878431, 1.0)       # #F5EBE0
const COLOR_GOLD: Color = Color(0.831373, 0.686275, 0.215686, 1.0)       # #D4AF37
const COLOR_GOLD_DARK: Color = Color(0.619608, 0.490196, 0.109804, 1.0)  # #9E7D1C
const COLOR_GOLD_SOFT: Color = Color(0.94902, 0.894118, 0.72549, 1.0)    # #F2E4B9
const COLOR_SAND_DEEP: Color = Color(0.898039, 0.839216, 0.768627, 1.0)  # #E5D6C4

const COLOR_INK: Color = Color(0.172549, 0.141176, 0.117647, 1.0)        # #2C241E
const COLOR_INK_MUTED: Color = Color(0.431373, 0.384314, 0.337255, 1.0)  # #6E6256
const COLOR_OK: Color = Color(0.180392, 0.490196, 0.309804, 1.0)         # #2E7D4F
const COLOR_CAUTION: Color = Color(0.721569, 0.45098, 0.078431, 1.0)     # #B87314
const COLOR_WARN: Color = Color(0.721569, 0.196078, 0.164706, 1.0)       # #B8322A
const COLOR_INFO: Color = Color(0.180392, 0.415686, 0.556863, 1.0)       # #2E6A8E

const COLOR_SCRIM: Color = Color(0.12, 0.10, 0.08, 0.64)
const COLOR_MENU_SCRIM: Color = Color(0.11, 0.09, 0.07, 0.82)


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
	border_width: int = 1,
	corner_radius: int = 6,
	pad_x: float = 10.0,
	pad_y: float = 5.0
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
