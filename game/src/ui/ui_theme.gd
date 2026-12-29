class_name UiTheme
extends RefCounted


static func build_theme() -> Theme:
	return build_custom_theme(
		Color("#11151d"),
		Color("#334155"),
		Color("#1e293b"),
		Color("#0284c7"),
		Color("#e2e8f0")
	)


static func build_custom_theme(bg: Color, border: Color, btn_bg: Color, btn_border: Color, text_col: Color) -> Theme:
	var theme := Theme.new()

	# Panels
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = bg
	panel_sb.border_color = border
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(4)
	panel_sb.set_content_margin_all(10)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons
	var normal := _make_btn_style(btn_bg, btn_border)
	var hover := _make_btn_style(btn_bg.lightened(0.15), btn_border.lightened(0.2))
	var pressed := _make_btn_style(btn_bg.darkened(0.2), btn_border)
	var disabled := _make_btn_style(btn_bg.darkened(0.4), Color("#334155"))

	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("focus", "Button", hover)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", text_col)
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
