class_name WuxiaTheme
extends RefCounted

## Shared crisp CJK-ready Korean-wuxia UI styles (deep jade-lacquer translucent panels + gold rims).


static func build_theme() -> Theme:
	var theme: Theme = Theme.new()
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray([
		"PingFang SC",
		"Noto Sans CJK SC",
		"Microsoft YaHei",
		"Hiragino Sans GB",
		"WenQuanYi Zen Hei",
		"Sans-Serif",
	])
	theme.default_font = font
	theme.default_font_size = 15

	var btn_normal: StyleBoxFlat = make_panel_style(Color(0.11, 0.22, 0.28, 0.92), Color(0.84, 0.67, 0.30, 0.88), 2, 6)
	var btn_hover: StyleBoxFlat = make_panel_style(Color(0.18, 0.34, 0.42, 0.96), Color(1.0, 0.86, 0.45, 1.0), 2, 6)
	var btn_press: StyleBoxFlat = make_panel_style(Color(0.56, 0.20, 0.16, 0.98), Color(1.0, 0.92, 0.56, 1.0), 2, 6)
	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_press)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", Color(0.98, 0.94, 0.84))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.98, 0.88))
	theme.set_color("font_color", "Label", Color(0.98, 0.95, 0.88))
	return theme


static func make_panel_style(bg: Color, border: Color, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func make_bar_style(bg: Color, fill: Color, radius: int = 4) -> Array[StyleBoxFlat]:
	var s_bg: StyleBoxFlat = StyleBoxFlat.new()
	s_bg.bg_color = bg
	s_bg.set_corner_radius_all(radius)
	var s_fg: StyleBoxFlat = StyleBoxFlat.new()
	s_fg.bg_color = fill
	s_fg.set_corner_radius_all(radius)
	return [s_bg, s_fg]
