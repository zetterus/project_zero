class_name UiTheme
extends RefCounted


static func build_theme() -> Theme:
	var theme := Theme.new()

	# Panels (windows)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color("#11151d")
	panel_sb.border_color = Color("#334155")
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(4)
	panel_sb.set_content_margin_all(10)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons (distinct color + cyan border)
	var btn_normal := _make_btn_style(Color("#1e293b"), Color("#0284c7"))
	var btn_hover := _make_btn_style(Color("#26354d"), Color("#00f0ff"))
	var btn_pressed := _make_btn_style(Color("#0f172a"), Color("#38bdf8"))
	var btn_disabled := _make_btn_style(Color("#161b24"), Color("#334155"))

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", Color("#e2e8f0"))
	theme.set_color("font_hover_color", "Button", Color("#ffffff"))
	theme.set_color("font_disabled_color", "Button", Color("#64748b"))

	return theme


static func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb
