class_name CoreArchitectureView
extends Control

const SLOTS_COUNT: int = 12
const COLS: int = 4
const ROWS: int = 3

const MODULE_SHORTS: Array[String] = [
	"КОПИЛКА", "БАК", "ТАЙНИК", "ЛАРЁК", "ПИТОН", "ТЕРМИНАЛ",
	"АЛТАРЬ", "ХРАМ", "СЕРВЕР", "ПЬЕДЕСТАЛ", "УЗЕЛ", "СИНГУЛЯРН."
]

var building_counts: Array[int] = []
var building_names: Array[String] = []
var building_cps: Array[float] = []
var total_cps: float = 0.0
var infection_pct: int = 0
var overdrive_step: int = 100
var overdrive_mult: float = 2.5

var _t: float = 0.0
var _hovered_idx: int = -1
var _hud_active_lbl: Label
var _hud_hover_lbl: Label
var _canvas_area: Control
var _wave_pts := PackedVector2Array()
var _glyph_pts4 := PackedVector2Array()
var _glyph_pts5 := PackedVector2Array()
var _slot_rects: Array[Rect2] = []
var _cached_sz: Vector2 = Vector2(-1.0, -1.0)
var _reduce_noise: bool = false
var _noise_cb: Callable

func _ready() -> void:
	_wave_pts.resize(7)
	_glyph_pts4.resize(4)
	_glyph_pts5.resize(5)
	_slot_rects.resize(SLOTS_COUNT)
	custom_minimum_size = Vector2(360.0, 240.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(_on_mouse_exited)

	_reduce_noise = FoxSettings.reduce_noise
	_noise_cb = Callable(self, "_on_reduce_noise_changed")
	if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.connect(_noise_cb)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)

	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 3, 10, 10))
	FoxTheme.attach_ritual_corners(frame, FoxTheme.LINE_HOVER, 8.0)
	root.add_child(frame)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_child(inner)

	_canvas_area = Control.new()
	_canvas_area.custom_minimum_size = Vector2(0.0, 196.0)
	_canvas_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas_area.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas_area.draw.connect(_draw_architecture)
	_canvas_area.mouse_exited.connect(_on_mouse_exited)
	inner.add_child(_canvas_area)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sep)

	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 8)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(hud)

	_hud_active_lbl = Label.new()
	_hud_active_lbl.text = "МОДУЛЕЙ АКТИВНО: 0 / 12"
	_hud_active_lbl.add_theme_font_size_override("font_size", 11)
	_hud_active_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_hud_active_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_active_lbl)

	_hud_hover_lbl = Label.new()
	_hud_hover_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_hover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_hover_lbl.text = "Наведи на модуль для телеметрии"
	_hud_hover_lbl.add_theme_font_size_override("font_size", 11)
	_hud_hover_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	_hud_hover_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_hover_lbl)

func _exit_tree() -> void:
	if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.disconnect(_noise_cb)

func _on_reduce_noise_changed(enabled: bool) -> void:
	_reduce_noise = enabled
	if is_instance_valid(_canvas_area):
		_canvas_area.queue_redraw()

func sync_from_state(
	counts: Array[int],
	names: Array[String] = [],
	cps_list: Array[float] = [],
	total_c: float = 0.0,
	inf_pct: int = 0
) -> void:
	var changed: bool = (
		counts != building_counts
		or inf_pct != infection_pct
		or not is_equal_approx(total_c, total_cps)
	)
	building_counts = counts
	building_names = names
	building_cps = cps_list
	total_cps = total_c
	infection_pct = clampi(inf_pct, 0, 100)

	var active: int = 0
	for n: int in building_counts:
		if n > 0:
			active += 1
	_hud_active_lbl.text = "УЗЛОВ: %d / %d" % [active, SLOTS_COUNT]

	if _hovered_idx >= 0 and _hovered_idx < SLOTS_COUNT:
		var b_name: String = building_names[_hovered_idx] if _hovered_idx < building_names.size() else MODULE_SHORTS[_hovered_idx]
		var own: int = building_counts[_hovered_idx] if _hovered_idx < building_counts.size() else 0
		var b_c: float = building_cps[_hovered_idx] if _hovered_idx < building_cps.size() else 0.0
		var share: float = (b_c / total_cps * 100.0) if total_cps > 0.0 else 0.0
		var b_str: String = BigNum.from_float(b_c).format_ru() if b_c > 0.0 else "0"
		_hud_hover_lbl.text = "%s: ×%d (%s/с · %.1f%%)" % [b_name, own, b_str, share]
		_hud_hover_lbl.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	else:
		_hud_hover_lbl.text = "Наведи на модуль для телеметрии" if active > 0 else "Ядро пусто — купи первый узел"
		_hud_hover_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)

	if changed and _canvas_area != null and is_instance_valid(_canvas_area):
		_canvas_area.queue_redraw()

func _get_slot_rect(idx: int, area_size: Vector2) -> Rect2:
	var pad_x: float = 6.0
	var pad_y: float = 6.0
	var gap_x: float = 8.0
	var gap_y: float = 8.0
	var w: float = maxf(36.0, (area_size.x - pad_x * 2.0 - gap_x * float(COLS - 1)) / float(COLS))
	var h: float = maxf(44.0, (area_size.y - pad_y * 2.0 - gap_y * float(ROWS - 1)) / float(ROWS))
	var col: int = idx % COLS
	var row: int = idx / COLS
	return Rect2(pad_x + float(col) * (w + gap_x), pad_y + float(row) * (h + gap_y), w, h)

func _on_mouse_exited() -> void:
	if _hovered_idx != -1:
		_hovered_idx = -1
		sync_from_state(building_counts, building_names, building_cps, total_cps, infection_pct)
		if _canvas_area != null and is_instance_valid(_canvas_area):
			_canvas_area.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if _canvas_area == null or not is_instance_valid(_canvas_area):
		return
	if event is InputEventMouseMotion:
		var local_pos: Vector2 = _canvas_area.get_local_mouse_position()
		var found: int = -1
		for i: int in range(SLOTS_COUNT):
			var slot_rect: Rect2 = _get_slot_rect(i, _canvas_area.size)
			if slot_rect.has_point(local_pos):
				found = i
				break
		if found != _hovered_idx:
			_hovered_idx = found
			sync_from_state(building_counts, building_names, building_cps, total_cps, infection_pct)
			_canvas_area.queue_redraw()

func _has_active_animation() -> bool:
	if _reduce_noise:
		return false
	var sz: int = building_counts.size()
	for idx: int in [4, 6, 9, 11]:
		if idx < sz and building_counts[idx] > 0:
			return true
	for i: int in range(mini(SLOTS_COUNT - 1, sz - 1)):
		if building_counts[i] > 0 and building_counts[i + 1] > 0:
			return true
	return false

func _process(delta: float) -> void:
	if _canvas_area == null or not is_instance_valid(_canvas_area) or not is_visible_in_tree():
		return
	if not _has_active_animation():
		return
	_t += delta * 1.5
	_canvas_area.queue_redraw()

func _draw_dashed_rect(rect: Rect2, color: Color, width: float) -> void:
	var tl := rect.position
	var tr := Vector2(rect.end.x, rect.position.y)
	var br := rect.end
	var bl := Vector2(rect.position.x, rect.end.y)
	_canvas_area.draw_dashed_line(tl, tr, color, width, 4.0, true)
	_canvas_area.draw_dashed_line(tr, br, color, width, 4.0, true)
	_canvas_area.draw_dashed_line(br, bl, color, width, 4.0, true)
	_canvas_area.draw_dashed_line(bl, tl, color, width, 4.0, true)

func _draw_module_glyph(idx: int, center: Vector2, col: Color) -> void:
	match idx:
		0:
			_canvas_area.draw_rect(Rect2(center + Vector2(-8.0, -5.0), Vector2(16.0, 11.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-3.0, -5.0), center + Vector2(3.0, -5.0), col, 1.5)
		1:
			_canvas_area.draw_rect(Rect2(center + Vector2(-6.0, -5.0), Vector2(12.0, 12.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-8.0, -7.0), center + Vector2(8.0, -7.0), col, 1.5)
		2:
			_canvas_area.draw_rect(Rect2(center + Vector2(-9.0, -6.0), Vector2(18.0, 12.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-9.0, 0.0), center + Vector2(9.0, 0.0), col, 1.2)
		3:
			_canvas_area.draw_rect(Rect2(center + Vector2(-8.0, -1.0), Vector2(16.0, 8.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-10.0, -1.0), center + Vector2(0.0, -8.0), col, 1.5)
			_canvas_area.draw_line(center + Vector2(10.0, -1.0), center + Vector2(0.0, -8.0), col, 1.5)
		4:
			_canvas_area.draw_rect(Rect2(center + Vector2(-8.0, -7.0), Vector2(16.0, 14.0)), col, false, 1.2)
			for wi: int in range(7):
				var x: float = float(-6 + wi * 2)
				var wy: float = sin(x * 0.7 + (0.0 if _reduce_noise else _t * 3.0)) * 3.0
				_wave_pts[wi] = center + Vector2(x, wy)
			_canvas_area.draw_polyline(_wave_pts, col, 1.6, true)
		5:
			_canvas_area.draw_rect(Rect2(center + Vector2(-9.0, -7.0), Vector2(18.0, 11.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-4.0, 6.0), center + Vector2(4.0, 6.0), col, 1.5)
		6:
			_canvas_area.draw_circle(center + Vector2(0.0, -4.0 + (0.0 if _reduce_noise else sin(_t * 2.0) * 1.2)), 3.0, col)
			_canvas_area.draw_line(center + Vector2(-8.0, 7.0), center + Vector2(8.0, 7.0), col, 1.8)
		7:
			_glyph_pts4[0] = center + Vector2(-8.0, 7.0)
			_glyph_pts4[1] = center + Vector2(0.0, -8.0)
			_glyph_pts4[2] = center + Vector2(8.0, 7.0)
			_glyph_pts4[3] = _glyph_pts4[0]
			_canvas_area.draw_polyline(_glyph_pts4, col, 1.5, true)
		8:
			_canvas_area.draw_rect(Rect2(center + Vector2(-7.0, -8.0), Vector2(14.0, 16.0)), col, false, 1.5)
			_canvas_area.draw_line(center + Vector2(-4.0, -4.0), center + Vector2(4.0, -4.0), col, 1.5)
			_canvas_area.draw_line(center + Vector2(-4.0, 0.0), center + Vector2(4.0, 0.0), col, 1.5)
			_canvas_area.draw_line(center + Vector2(-4.0, 4.0), center + Vector2(4.0, 4.0), col, 1.5)
		9:
			_glyph_pts5[0] = center + Vector2(0.0, -8.0)
			_glyph_pts5[1] = center + Vector2(5.0, 0.0)
			_glyph_pts5[2] = center + Vector2(0.0, 8.0)
			_glyph_pts5[3] = center + Vector2(-5.0, 0.0)
			_glyph_pts5[4] = _glyph_pts5[0]
			_canvas_area.draw_polyline(_glyph_pts5, col, 1.5, true)
			var orb_ang: float = 0.7 if _reduce_noise else _t * 2.5
			var orb: Vector2 = center + Vector2(cos(orb_ang) * 9.0, sin(orb_ang) * 4.0)
			_canvas_area.draw_circle(orb, 2.2, FoxTheme.RED)
		10:
			_canvas_area.draw_arc(center + Vector2(0.0, -1.0), 7.0, PI, TAU, 16, col, 1.5, true)
			_canvas_area.draw_line(center + Vector2(0.0, -1.0), center + Vector2(0.0, 7.0), col, 1.5)
		11:
			_canvas_area.draw_circle(center, 4.0, FoxTheme.AMBER)
			var r_ring: float = 9.0 + (0.0 if _reduce_noise else sin(_t * 3.0) * 1.5)
			_canvas_area.draw_arc(center, r_ring, 0.0, TAU, 24, FoxTheme.RED, 1.6, true)

func _draw_architecture() -> void:
	if _canvas_area == null or not is_instance_valid(_canvas_area):
		return
	var sz: Vector2 = _canvas_area.size
	if sz.x < 20.0 or sz.y < 20.0:
		return

	var font: Font = FoxTheme.get_mono_font()
	if sz != _cached_sz:
		_cached_sz = sz
		for i: int in range(SLOTS_COUNT):
			_slot_rects[i] = _get_slot_rect(i, sz)
	var rects: Array[Rect2] = _slot_rects

	# Линии связей между соседними узлами
	for i: int in range(SLOTS_COUNT - 1):
		var c1: Vector2 = rects[i].get_center()
		var c2: Vector2 = rects[i + 1].get_center()
		var n1: int = building_counts[i] if i < building_counts.size() else 0
		var n2: int = building_counts[i + 1] if (i + 1) < building_counts.size() else 0
		var active: bool = n1 > 0 and n2 > 0
		var highlighted: bool = _hovered_idx == i or _hovered_idx == (i + 1)
		var wire_col: Color = FoxTheme.RED_BRIGHT if (highlighted and active) else (FoxTheme.RED if active else Color("#3A0C15"))
		_canvas_area.draw_line(c1, c2, wire_col, 2.4 if (highlighted and active) else (1.8 if active else 1.0), true)

		if active and not _reduce_noise:
			var p: float = fmod(_t * 0.48 + float(i) * 0.17, 1.0)
			var pulse_pos: Vector2 = c1.lerp(c2, p)
			var pulse_col: Color = FoxTheme.AMBER if i >= 8 else FoxTheme.RED_BRIGHT
			_canvas_area.draw_rect(Rect2(pulse_pos - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), pulse_col, true)

	for i: int in range(SLOTS_COUNT):
		var r: Rect2 = rects[i]
		var own: int = building_counts[i] if i < building_counts.size() else 0
		var is_hov: bool = _hovered_idx == i
		var od_stacks: int = maxi(0, (own - overdrive_step) / 25)

		var bg_col: Color = FoxTheme.SURFACE_ELEVATED if own > 0 else FoxTheme.PANEL_BG
		if is_hov:
			bg_col = FoxTheme.SURFACE_HOVER.lightened(0.06)
		_canvas_area.draw_rect(r, bg_col, true)

		var border_col: Color = FoxTheme.LINE
		if is_hov:
			border_col = FoxTheme.RED
		elif od_stacks > 0:
			border_col = FoxTheme.AMBER
		elif own > 0:
			border_col = FoxTheme.LINE_HOVER

		if own > 0 or is_hov or od_stacks > 0:
			var bw: float = 1.8 if (is_hov or od_stacks > 0) else 1.2
			_canvas_area.draw_rect(r, border_col, false, bw)
		else:
			_draw_dashed_rect(r, border_col, 1.0)

		var short_name: String = MODULE_SHORTS[i] if i < MODULE_SHORTS.size() else ("УЗЕЛ %02d" % (i + 1))
		if own > 0:
			var glyph_col: Color = FoxTheme.AMBER if i >= 9 else (FoxTheme.RED_BRIGHT if i >= 5 else FoxTheme.TEXT)
			_draw_module_glyph(i, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.36), glyph_col)
			_canvas_area.draw_string(font, Vector2(r.position.x + 5.0, r.end.y - 16.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, int(r.size.x - 10.0), 9, FoxTheme.TEXT_DIM)
			var cnt_txt: String = "×%d" % own
			var cnt_col: Color = FoxTheme.AMBER if od_stacks > 0 else FoxTheme.TEXT
			_canvas_area.draw_string(font, Vector2(r.position.x + 5.0, r.end.y - 4.0), cnt_txt, HORIZONTAL_ALIGNMENT_CENTER, int(r.size.x - 10.0), 10, cnt_col)
		else:
			var idx_txt: String = "[%02d]" % (i + 1)
			_canvas_area.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.48), idx_txt, HORIZONTAL_ALIGNMENT_CENTER, int(r.size.x), 10, FoxTheme.TEXT_MUTED)
			_canvas_area.draw_string(font, Vector2(r.position.x + 4.0, r.end.y - 6.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, int(r.size.x - 8.0), 9, FoxTheme.TEXT_MUTED)
