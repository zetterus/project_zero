class_name UiTheme
extends RefCounted

const PRESETS: Array[Dictionary] = [
	{
		"id": "tactical_slate",
		"name": "Тактический сланец",
		"bg": "#0f141b",
		"border": "#2c3748",
		"btn_bg": "#1d354a",
		"btn_border": "#38bdf8",
		"text": "#e2e8f0",
	},
	{
		"id": "corp_neon",
		"name": "Корпоративный неон",
		"bg": "#0e0d19",
		"border": "#00e5ff",
		"btn_bg": "#2b1b4e",
		"btn_border": "#e879f9",
		"text": "#f1f5f9",
	},
	{
		"id": "amber_terminal",
		"name": "Янтарный терминал",
		"bg": "#14110d",
		"border": "#5c4326",
		"btn_bg": "#3b2814",
		"btn_border": "#f59e0b",
		"text": "#fef3c7",
	},
	{
		"id": "biohazard",
		"name": "Био-опасность",
		"bg": "#0c1410",
		"border": "#24543b",
		"btn_bg": "#173b28",
		"btn_border": "#4ade80",
		"text": "#ecfdf5",
	},
]


static func build_theme() -> Theme:
	var p: Dictionary = PRESETS[0]
	return build_custom_theme(
		Color(str(p["bg"])),
		Color(str(p["border"])),
		Color(str(p["btn_bg"])),
		Color(str(p["btn_border"])),
		Color(str(p["text"]))
	)


static func build_custom_theme(bg: Color, border: Color, btn_bg: Color, btn_border: Color, text_col: Color) -> Theme:
	var theme := Theme.new()

	# Panels (windows / cards)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = bg
	panel_sb.border_color = border
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(4)
	panel_sb.set_content_margin_all(10)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# TabContainer panel + tabs
	var tab_panel_sb := panel_sb.duplicate() as StyleBoxFlat
	tab_panel_sb.bg_color = bg.darkened(0.08)
	theme.set_stylebox("panel", "TabContainer", tab_panel_sb)

	var tab_selected := _make_btn_style(btn_bg, btn_border)
	var tab_unselected := _make_btn_style(bg.lightened(0.05), border)
	theme.set_stylebox("tab_selected", "TabContainer", tab_selected)
	theme.set_stylebox("tab_unselected", "TabContainer", tab_unselected)
	theme.set_stylebox("tab_hovered", "TabContainer", _make_btn_style(btn_bg.lightened(0.1), btn_border))
	theme.set_color("font_selected_color", "TabContainer", Color("#ffffff"))
	theme.set_color("font_unselected_color", "TabContainer", text_col.darkened(0.2))

	# Buttons (distinct fill + high-contrast border vs panel background)
	var normal := _make_btn_style(btn_bg, btn_border)
	var hover := _make_btn_style(btn_bg.lightened(0.18), btn_border.lightened(0.25))
	var pressed := _make_btn_style(btn_bg.darkened(0.22), btn_border)
	var disabled := _make_btn_style(bg.lightened(0.04), border.darkened(0.2))

	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("focus", "Button", hover)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", text_col)
	theme.set_color("font_hover_color", "Button", Color("#ffffff"))
	theme.set_color("font_pressed_color", "Button", Color("#ffffff"))
	theme.set_color("font_disabled_color", "Button", text_col.darkened(0.55))

	# Labels & RichTextLabel default text color
	theme.set_color("font_color", "Label", text_col)
	theme.set_color("default_color", "RichTextLabel", text_col)

	return theme


static func apply_to_canvas_layer(layer: CanvasLayer, theme: Theme) -> void:
	if layer == null:
		return
	for child in layer.get_children():
		if child is Control:
			(child as Control).theme = theme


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
