class_name FoxTheme
extends RefCounted

# Кроваво-обсидиановая палитра оккультного CRT-терминала
const BG := Color("#0D0306")
const PANEL_BG := Color("#140509")
const SURFACE_DARK := Color("#0D0306")
const SURFACE := Color("#140509")
const SURFACE_HOVER := Color("#210810")
const SURFACE_ELEVATED := Color("#2B0B15")

const LINE := Color("#541320")
const LINE_HOVER := Color("#A81C32")
const LINE_ACTIVE := Color("#FF2438")
const LINE_DISABLED := Color("#380E16")

const TEXT := Color("#F5E9EB")
const TEXT_DIM := Color("#C29BA3")
const TEXT_MUTED := Color("#8F646D")

const RED := Color("#FF2438")
const RED_BRIGHT := Color("#FF2A40")
const RED_CORE := Color("#E61E32")
const RED_DARK := Color("#9E1626")
const RED_SOFT := Color("#FF6B78")
const RED_DIM := Color("#6E101C")

# Раскалённый ритуальный янтарь — строго для критов, сделок с дьяволом и осколков
const AMBER := Color("#FF9E2C")

static var _cached_font: SystemFont
static var _cached_hdr_grad: GradientTexture2D

static func get_mono_font() -> SystemFont:
	if _cached_font == null:
		_cached_font = SystemFont.new()
		_cached_font.font_names = PackedStringArray([
			"JetBrains Mono", "Consolas", "Cascadia Mono", "Courier New",
			"DejaVu Sans Mono", "Liberation Mono", "monospace"
		])
	return _cached_font

static func _get_header_gradient_tex() -> GradientTexture2D:
	if _cached_hdr_grad == null:
		var g := Gradient.new()
		g.set_color(0, Color("#2E0913"))
		g.set_color(1, PANEL_BG)
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_LINEAR
		tex.fill_from = Vector2(0.0, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 256
		tex.height = 16
		_cached_hdr_grad = tex
	return _cached_hdr_grad

static func build_theme(base_font_size: int = 14) -> Theme:
	var th := Theme.new()
	th.default_font = get_mono_font()
	th.default_font_size = base_font_size

	var tip_panel := panel_style(LINE_HOVER, Color("#140409"), 1, 3, 10, 7)
	tip_panel.shadow_size = 10
	tip_panel.shadow_color = Color(0.9, 0.08, 0.16, 0.28)
	th.set_stylebox("panel", "TooltipPanel", tip_panel)
	th.set_color("font_color", "TooltipLabel", TEXT)
	th.set_font_size("font_size", "TooltipLabel", 12)

	var le_norm := button_style(BG, LINE, 1, 0, 3, 10, 6)
	var le_focus := button_style(SURFACE_HOVER, RED, 1, 8, 3, 10, 6)
	th.set_stylebox("normal", "LineEdit", le_norm)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_stylebox("read_only", "LineEdit", le_norm)
	th.set_color("font_color", "LineEdit", TEXT)
	th.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	th.set_color("caret_color", "LineEdit", RED)
	th.set_color("selection_color", "LineEdit", RED_DARK)

	var sep_sb := StyleBoxLine.new()
	sep_sb.color = LINE
	sep_sb.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep_sb)
	th.set_stylebox("separator", "VSeparator", sep_sb)
	return th

static func panel_style(
	border_col: Color = LINE,
	bg_col: Color = PANEL_BG,
	border_w: int = 1,
	radius: int = 5,
	pad_h: int = 14,
	pad_v: int = 12
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.set_border_width_all(border_w)
	s.border_color = border_col
	s.set_corner_radius_all(radius)
	s.corner_detail = 1
	var glow_a: float = 0.34 if (border_col.is_equal_approx(RED) or border_col.is_equal_approx(LINE_HOVER) or border_col.is_equal_approx(AMBER)) else 0.18
	s.shadow_color = Color(border_col.r, border_col.g * 0.4, border_col.b * 0.4, glow_a)
	s.shadow_size = 12 if glow_a > 0.25 else 8
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func button_style(
	bg_col: Color,
	border_col: Color,
	border_w: int = 1,
	shadow: int = 0,
	radius: int = 6,
	pad_h: int = 12,
	pad_v: int = 7,
	left_pad_override: int = -1,
	right_pad_override: int = -1
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.set_border_width_all(border_w)
	s.border_color = border_col
	s.set_corner_radius_all(radius)
	s.corner_detail = 1
	if shadow > 0:
		s.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.36)
		s.shadow_size = shadow
	s.content_margin_left = left_pad_override if left_pad_override >= 0 else pad_h
	s.content_margin_right = right_pad_override if right_pad_override >= 0 else pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func pill_style(border_col: Color = LINE, bg_col: Color = SURFACE_ELEVATED) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.set_border_width_all(1)
	s.border_color = border_col
	s.set_corner_radius_all(8)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

static func make_ritual_header(title_text: String, marker: String = "⸸", accent: Color = RED, icon_kind: String = "") -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)

	var frame := PanelContainer.new()
	var sb := StyleBoxTexture.new()
	sb.texture = _get_header_gradient_tex()
	sb.content_margin_left = 12
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	frame.add_theme_stylebox_override("panel", sb)
	wrap.add_child(frame)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	frame.add_child(hbox)

	var resolved_icon: String = icon_kind
	if resolved_icon == "":
		match marker:
			"⸸": resolved_icon = "sigil"
			"◈": resolved_icon = "system"
			"⟁": resolved_icon = "evolution"

	if resolved_icon != "":
		var ico := RitualIcon.new()
		ico.icon_kind = resolved_icon
		ico.accent_color = accent
		ico.custom_minimum_size = Vector2(18, 18)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(ico)

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.text = title_text if resolved_icon != "" else ("%s  %s" % [marker, title_text])
	lbl.add_theme_color_override("font_color", accent)
	lbl.add_theme_font_size_override("font_size", 16)
	hbox.add_child(lbl)

	var div := make_ritual_divider(accent)
	wrap.add_child(div)
	return { "root": wrap, "hbox": hbox, "label": lbl, "frame": frame }

static func make_ritual_divider(accent: Color = LINE_HOVER) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)

	var top_line := ColorRect.new()
	top_line.custom_minimum_size = Vector2(0, 1)
	top_line.color = accent
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_line)

	var bot_line := ColorRect.new()
	bot_line.custom_minimum_size = Vector2(0, 1)
	bot_line.color = LINE
	bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bot_line)
	return vb

static func attach_ritual_corners(target: Control, col: Color = RED, corner_len: float = 10.0) -> void:
	if target == null or target.has_meta("_ritual_corners"):
		return
	target.set_meta("_ritual_corners", true)
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 2
	overlay.draw.connect(func() -> void:
		var s: Vector2 = overlay.size
		if s.x < corner_len * 3.0 or s.y < corner_len * 3.0:
			return
		var w: float = 1.6
		var m: float = 2.0
		var l: float = corner_len
		# Верхний левый ┌
		overlay.draw_line(Vector2(m, m + l), Vector2(m, m), col, w)
		overlay.draw_line(Vector2(m, m), Vector2(m + l, m), col, w)
		# Верхний правый ┐
		overlay.draw_line(Vector2(s.x - m - l, m), Vector2(s.x - m, m), col, w)
		overlay.draw_line(Vector2(s.x - m, m), Vector2(s.x - m, m + l), col, w)
		# Нижний левый └
		overlay.draw_line(Vector2(m, s.y - m - l), Vector2(m, s.y - m), col, w)
		overlay.draw_line(Vector2(m, s.y - m), Vector2(m + l, s.y - m), col, w)
		# Нижний правый ┘
		overlay.draw_line(Vector2(s.x - m - l, s.y - m), Vector2(s.x - m, s.y - m), col, w)
		overlay.draw_line(Vector2(s.x - m, s.y - m), Vector2(s.x - m, s.y - m - l), col, w)
	)
	target.add_child(overlay)

static func style_button(
	btn: Button,
	accent: Color = RED,
	is_primary: bool = false,
	pad_h: int = 12,
	pad_v: int = 7,
	ritual_decor: bool = false
) -> void:
	if btn == null:
		return
	var is_amber := accent.is_equal_approx(AMBER)
	var bg_norm := Color("#251104") if (is_primary and is_amber) else (Color("#22070E") if is_primary else Color("#140408"))
	var bd_norm := accent if is_primary else (Color("#7C4710") if is_amber else Color("#6E1423"))
	var bg_hov := Color("#381B06") if (is_primary and is_amber) else (Color("#360A16") if is_primary else Color("#22070E"))
	var bd_hov := accent
	var bg_prs := Color("#613109") if is_amber else Color("#520D1B")
	var bd_prs := Color("#FFC46B") if is_amber else Color("#FF6B78")
	var bg_dis := Color("#0B0205")
	var bd_dis := Color("#340B13")

	var left_pad: int = pad_h + int(btn.get_meta("_ritual_icon_pad")) if btn.has_meta("_ritual_icon_pad") else pad_h
	var right_pad: int = pad_h + int(btn.get_meta("_ritual_icon_right_pad")) if btn.has_meta("_ritual_icon_right_pad") else pad_h
	var bevel: int = 7 if is_primary else 6

	var sb_n := button_style(bg_norm, bd_norm, 2 if is_primary else 1, 9 if is_primary else 0, bevel, pad_h, pad_v, left_pad, right_pad)
	var sb_h := button_style(bg_hov, bd_hov, 2 if is_primary else 1, 14 if is_primary else 8, bevel, pad_h, pad_v, left_pad, right_pad)
	var sb_p := button_style(bg_prs, bd_prs, 2, 6, bevel, pad_h, pad_v, left_pad, right_pad)
	var sb_d := button_style(bg_dis, bd_dis, 1, 0, bevel, pad_h, pad_v, left_pad, right_pad)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("hover_pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)

	btn.add_theme_color_override("font_color", AMBER if (is_amber and is_primary) else TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if btn.has_meta("_ritual_icon"):
		var ico: Variant = btn.get_meta("_ritual_icon")
		if ico is RitualIcon and is_instance_valid(ico):
			(ico as RitualIcon).accent_color = accent
			(ico as RitualIcon).sync_from_button(btn, is_primary)

	if ritual_decor:
		attach_ritual_button_decor(btn, accent, is_primary)
	elif btn.has_meta("_ritual_btn_decor"):
		var dec: Variant = btn.get_meta("_ritual_btn_decor")
		if dec is RitualButtonDecor and is_instance_valid(dec):
			(dec as RitualButtonDecor).configure(accent, is_primary, (dec as RitualButtonDecor).show_blood_drops)

static func attach_ritual_button_decor(btn: Button, accent: Color = RED, is_primary: bool = true, with_blood_drops: bool = true) -> void:
	if btn == null:
		return
	var decor: RitualButtonDecor = null
	if btn.has_meta("_ritual_btn_decor"):
		var existing: Variant = btn.get_meta("_ritual_btn_decor")
		if existing is RitualButtonDecor and is_instance_valid(existing):
			decor = existing as RitualButtonDecor
	if decor == null:
		decor = RitualButtonDecor.new()
		btn.add_child(decor)
		btn.set_meta("_ritual_btn_decor", decor)
	decor.bind_button(btn)
	decor.configure(accent, is_primary, with_blood_drops)

static func sync_button_state(btn: Button, is_primary: bool = false) -> void:
	if btn == null:
		return
	if btn.has_meta("_ritual_icon"):
		var ico: Variant = btn.get_meta("_ritual_icon")
		if ico is RitualIcon and is_instance_valid(ico):
			(ico as RitualIcon).sync_from_button(btn, is_primary)
	if btn.has_meta("_ritual_btn_decor"):
		var dec: Variant = btn.get_meta("_ritual_btn_decor")
		if dec is RitualButtonDecor and is_instance_valid(dec):
			var d := dec as RitualButtonDecor
			d.configure(d.accent_col, d.is_primary, d.show_blood_drops)

static func style_progress_bar(bar: ProgressBar, fill_col: Color = RED_CORE, bg_col: Color = BG, border_col: Color = LINE) -> void:
	if bar == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = border_col
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	bg.corner_detail = 1

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(2)
	fill.corner_detail = 1

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)

static func apply_scrollbar(sb: VScrollBar) -> void:
	if not sb:
		return
	var grab := StyleBoxFlat.new()
	grab.bg_color = LINE_HOVER
	grab.set_corner_radius_all(2)
	var grab_h := StyleBoxFlat.new()
	grab_h.bg_color = RED
	grab_h.set_corner_radius_all(2)
	var track := StyleBoxFlat.new()
	track.bg_color = BG
	track.set_corner_radius_all(2)
	sb.add_theme_stylebox_override("grabber", grab)
	sb.add_theme_stylebox_override("grabber_highlight", grab_h)
	sb.add_theme_stylebox_override("grabber_pressed", grab_h)
	sb.add_theme_stylebox_override("scroll", track)

static func attach_button_fx(btn: Button, hover_scale: float = 1.02, press_scale: float = 0.97) -> void:
	if btn == null or btn.has_meta("_fox_fx_bound"):
		return
	btn.set_meta("_fox_fx_bound", true)
	btn.pivot_offset = btn.size * 0.5
	btn.resized.connect(func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5
	)
	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		var target := Vector2.ONE if FoxSettings.reduce_noise else Vector2(hover_scale, hover_scale)
		_tween_scale(btn, target, 0.09, Tween.TRANS_CUBIC, Tween.EASE_OUT)
		_flash_contour(btn, 1.20)
	)
	btn.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		_tween_scale(btn, Vector2.ONE, 0.11, Tween.TRANS_CUBIC, Tween.EASE_OUT)
		btn.self_modulate = Color.WHITE
	)
	btn.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		_flash_contour(btn, 1.32)
		if not FoxSettings.button_bounce or FoxSettings.reduce_noise:
			return
		_tween_scale(btn, Vector2(press_scale, press_scale), 0.045, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	)
	btn.button_up.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		var target := Vector2.ONE if FoxSettings.reduce_noise else (Vector2(hover_scale, hover_scale) if btn.is_hovered() else Vector2.ONE)
		_tween_scale(btn, target, 0.13, Tween.TRANS_BACK, Tween.EASE_OUT)
	)

static func _flash_contour(ctrl: Control, peak: float) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	if ctrl.has_meta("_fox_flash_tw"):
		var old_tw: Variant = ctrl.get_meta("_fox_flash_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	if FoxSettings.reduce_noise:
		ctrl.self_modulate = Color.WHITE
		return
	ctrl.self_modulate = Color(peak, 1.0 + (peak - 1.0) * 0.25, 1.0 + (peak - 1.0) * 0.25, 1.0)
	var tw := ctrl.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "self_modulate", Color.WHITE, 0.16)
	ctrl.set_meta("_fox_flash_tw", tw)

static func _tween_scale(ctrl: Control, target: Vector2, dur: float, trans: Tween.TransitionType, ease_t: Tween.EaseType) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	if ctrl.has_meta("_fox_scale_tw"):
		var old_tw: Variant = ctrl.get_meta("_fox_scale_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween().set_trans(trans).set_ease(ease_t)
	tw.tween_property(ctrl, "scale", target, dur)
	ctrl.set_meta("_fox_scale_tw", tw)

static func animate_modal_open(overlay: Control, panel: Control) -> void:
	if overlay == null or not is_instance_valid(overlay) or not overlay.is_inside_tree():
		return
	if overlay.has_meta("_modal_tw"):
		var old_tw: Variant = overlay.get_meta("_modal_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	overlay.visible = true
	overlay.modulate.a = 0.0
	var calm: bool = FoxSettings.reduce_noise
	if panel != null and is_instance_valid(panel):
		panel.visible = true
		panel.pivot_offset = panel.size * 0.5
		panel.modulate.a = 0.0
		panel.scale = Vector2.ONE if calm else Vector2(0.95, 0.95)
	var tw := overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.14 if calm else 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if panel != null and is_instance_valid(panel):
		tw.tween_property(panel, "modulate:a", 1.0, 0.14 if calm else 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not calm:
			tw.tween_property(panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	overlay.set_meta("_modal_tw", tw)

static func animate_modal_close(overlay: Control, panel: Control, on_done: Callable = Callable()) -> void:
	if overlay == null or not is_instance_valid(overlay):
		if on_done.is_valid():
			on_done.call()
		return
	if not overlay.visible or not overlay.is_inside_tree():
		overlay.visible = false
		if on_done.is_valid():
			on_done.call()
		return
	if overlay.has_meta("_modal_tw"):
		var old_tw: Variant = overlay.get_meta("_modal_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var calm: bool = FoxSettings.reduce_noise
	var tw := overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if panel != null and is_instance_valid(panel):
		panel.pivot_offset = panel.size * 0.5
		tw.tween_property(panel, "modulate:a", 0.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		if not calm:
			tw.tween_property(panel, "scale", Vector2(0.97, 0.97), 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(overlay):
			overlay.visible = false
			overlay.modulate.a = 1.0
		if panel != null and is_instance_valid(panel):
			panel.scale = Vector2.ONE
			panel.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)
	overlay.set_meta("_modal_tw", tw)

class _BloodDropsLayer extends Control:
	var accent_col: Color = Color("#FF2438")
	var _drop_a := PackedVector2Array()
	var _drop_b := PackedVector2Array()
	var _drop_c := PackedVector2Array()
	var _cached_sz: Vector2 = Vector2.ZERO
	var _pulse_tw: Tween
	var _noise_cb: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_drop_a.resize(5)
		_drop_b.resize(5)
		_drop_c.resize(5)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_noise_cb = Callable(self, "_on_noise_changed")
		if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
			FoxSettings.reduce_noise_changed.connect(_noise_cb)
		_sync_pulse(FoxSettings.reduce_noise)
		queue_redraw()

	func _exit_tree() -> void:
		if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
			FoxSettings.reduce_noise_changed.disconnect(_noise_cb)
		if _pulse_tw != null and _pulse_tw.is_valid():
			_pulse_tw.kill()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			if not size.is_equal_approx(_cached_sz):
				_rebuild()
				queue_redraw()

	func _on_noise_changed(calm: bool) -> void:
		_sync_pulse(calm)

	func _sync_pulse(calm: bool) -> void:
		if _pulse_tw != null and _pulse_tw.is_valid():
			_pulse_tw.kill()
		if calm or not is_inside_tree():
			modulate.a = 0.85
			return
		modulate.a = 0.62
		_pulse_tw = create_tween().set_loops()
		_pulse_tw.tween_property(self, "modulate:a", 1.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse_tw.tween_property(self, "modulate:a", 0.62, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func _fill_drop(buf: PackedVector2Array, cx: float, bottom_y: float, w: float, h: float) -> void:
		buf[0] = Vector2(cx, bottom_y - h)
		buf[1] = Vector2(cx + w * 0.5, bottom_y - h * 0.32)
		buf[2] = Vector2(cx + w * 0.34, bottom_y)
		buf[3] = Vector2(cx - w * 0.34, bottom_y)
		buf[4] = Vector2(cx - w * 0.5, bottom_y - h * 0.32)

	func _rebuild() -> void:
		_cached_sz = size
		var w: float = size.x
		var h: float = size.y
		if w < 32.0 or h < 18.0:
			return
		var y_bot: float = h - 1.5
		_fill_drop(_drop_a, w * 0.22, y_bot, 4.4, 5.2)
		_fill_drop(_drop_b, w * 0.56, y_bot, 3.6, 4.2)
		_fill_drop(_drop_c, w * 0.81, y_bot, 4.8, 5.8)

	func _draw() -> void:
		if not size.is_equal_approx(_cached_sz):
			_rebuild()
		if size.x < 32.0 or size.y < 18.0:
			return
		var col := Color(accent_col.r, accent_col.g, accent_col.b, 0.85)
		draw_colored_polygon(_drop_a, col)
		draw_colored_polygon(_drop_b, col * Color(1, 1, 1, 0.78))
		draw_colored_polygon(_drop_c, col)

class RitualButtonDecor extends Control:
	var accent_col: Color = Color("#FF2438")
	var is_primary: bool = false
	var show_blood_drops: bool = true

	var _bound_btn: Button = null
	var _hovered: bool = false
	var _pressed: bool = false
	var _cached_sz: Vector2 = Vector2.ZERO
	var _drops_layer: _BloodDropsLayer = null

	var _inner_frame := PackedVector2Array()
	var _fang_tl := PackedVector2Array()
	var _fang_tr := PackedVector2Array()
	var _fang_bl := PackedVector2Array()
	var _fang_br := PackedVector2Array()

	var _cb_enter: Callable
	var _cb_exit: Callable
	var _cb_down: Callable
	var _cb_up: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_inner_frame.resize(9)
		_fang_tl.resize(3)
		_fang_tr.resize(3)
		_fang_bl.resize(3)
		_fang_br.resize(3)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _drops_layer == null:
			_drops_layer = _BloodDropsLayer.new()
			_drops_layer.accent_col = accent_col
			_drops_layer.visible = show_blood_drops
			add_child(_drops_layer)
		_rebuild()
		queue_redraw()

	func _exit_tree() -> void:
		_unbind_btn()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			if not size.is_equal_approx(_cached_sz):
				_rebuild()
				queue_redraw()

	func configure(accent: Color, primary: bool, blood_drops: bool) -> void:
		accent_col = accent
		is_primary = primary
		show_blood_drops = blood_drops
		if _drops_layer != null:
			_drops_layer.accent_col = accent
			_drops_layer.visible = blood_drops and (_bound_btn == null or not _bound_btn.disabled)
			_drops_layer.queue_redraw()
		queue_redraw()

	func bind_button(btn: Button) -> void:
		if _bound_btn == btn:
			return
		_unbind_btn()
		_bound_btn = btn
		if _bound_btn == null:
			return
		_cb_enter = Callable(self, "_on_hover").bind(true)
		_cb_exit = Callable(self, "_on_hover").bind(false)
		_cb_down = Callable(self, "_on_press").bind(true)
		_cb_up = Callable(self, "_on_press").bind(false)
		if not _bound_btn.mouse_entered.is_connected(_cb_enter):
			_bound_btn.mouse_entered.connect(_cb_enter)
		if not _bound_btn.mouse_exited.is_connected(_cb_exit):
			_bound_btn.mouse_exited.connect(_cb_exit)
		if not _bound_btn.button_down.is_connected(_cb_down):
			_bound_btn.button_down.connect(_cb_down)
		if not _bound_btn.button_up.is_connected(_cb_up):
			_bound_btn.button_up.connect(_cb_up)

	func _unbind_btn() -> void:
		if _bound_btn == null or not is_instance_valid(_bound_btn):
			_bound_btn = null
			return
		if _cb_enter.is_valid() and _bound_btn.mouse_entered.is_connected(_cb_enter):
			_bound_btn.mouse_entered.disconnect(_cb_enter)
		if _cb_exit.is_valid() and _bound_btn.mouse_exited.is_connected(_cb_exit):
			_bound_btn.mouse_exited.disconnect(_cb_exit)
		if _cb_down.is_valid() and _bound_btn.button_down.is_connected(_cb_down):
			_bound_btn.button_down.disconnect(_cb_down)
		if _cb_up.is_valid() and _bound_btn.button_up.is_connected(_cb_up):
			_bound_btn.button_up.disconnect(_cb_up)
		_bound_btn = null

	func _on_hover(v: bool) -> void:
		if _hovered != v:
			_hovered = v
			if not v:
				_pressed = false
			queue_redraw()

	func _on_press(v: bool) -> void:
		if _pressed != v:
			_pressed = v
			queue_redraw()

	func _rebuild() -> void:
		_cached_sz = size
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 14.0:
			return
		var m: float = 3.5
		var c: float = clampf(minf(w, h) * 0.16, 4.0, 6.5)
		_inner_frame[0] = Vector2(m + c, m)
		_inner_frame[1] = Vector2(w - m - c, m)
		_inner_frame[2] = Vector2(w - m, m + c)
		_inner_frame[3] = Vector2(w - m, h - m - c)
		_inner_frame[4] = Vector2(w - m - c, h - m)
		_inner_frame[5] = Vector2(m + c, h - m)
		_inner_frame[6] = Vector2(m, h - m - c)
		_inner_frame[7] = Vector2(m, m + c)
		_inner_frame[8] = _inner_frame[0]

		var f: float = 5.5
		_fang_tl[0] = Vector2(m, m + c)
		_fang_tl[1] = Vector2(m + c, m)
		_fang_tl[2] = Vector2(m + c * 0.35 + f * 0.3, m + c * 0.35 + f * 0.3)

		_fang_tr[0] = Vector2(w - m - c, m)
		_fang_tr[1] = Vector2(w - m, m + c)
		_fang_tr[2] = Vector2(w - m - c * 0.35 - f * 0.3, m + c * 0.35 + f * 0.3)

		_fang_bl[0] = Vector2(m, h - m - c)
		_fang_bl[1] = Vector2(m + c, h - m)
		_fang_bl[2] = Vector2(m + c * 0.35 + f * 0.3, h - m - c * 0.35 - f * 0.3)

		_fang_br[0] = Vector2(w - m - c, h - m)
		_fang_br[1] = Vector2(w - m, h - m - c)
		_fang_br[2] = Vector2(w - m - c * 0.35 - f * 0.3, h - m - c * 0.35 - f * 0.3)

	func _draw() -> void:
		if not size.is_equal_approx(_cached_sz):
			_rebuild()
		if size.x < 20.0 or size.y < 14.0:
			return
		var dis: bool = _bound_btn != null and _bound_btn.disabled
		var alpha_frame: float = 0.14 if dis else (0.72 if (_hovered or _pressed) else (0.44 if is_primary else 0.28))
		var alpha_fang: float = 0.22 if dis else (0.95 if (_hovered or _pressed) else (0.75 if is_primary else 0.50))
		var col_f := Color(accent_col.r, accent_col.g, accent_col.b, alpha_frame)
		var col_fang := Color(accent_col.r, accent_col.g, accent_col.b, alpha_fang)
		draw_polyline(_inner_frame, col_f, 1.0, true)
		draw_colored_polygon(_fang_tl, col_fang)
		draw_colored_polygon(_fang_tr, col_fang)
		draw_colored_polygon(_fang_bl, col_fang)
		draw_colored_polygon(_fang_br, col_fang)
