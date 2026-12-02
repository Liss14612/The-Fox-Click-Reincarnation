class_name RitualIcon
extends Control

const TWO_PI := TAU
const RING_SEGS := 24

var icon_kind: String = "sigil":
	set(v):
		if icon_kind != v:
			icon_kind = v
			_geom_dirty = true
			queue_redraw()

var accent_color: Color = Color("#FF2438"):
	set(v):
		if not accent_color.is_equal_approx(v):
			accent_color = v
			queue_redraw()

var secondary_color: Color = Color("#FF9E2C"):
	set(v):
		if not secondary_color.is_equal_approx(v):
			secondary_color = v
			queue_redraw()

var base_color: Color = Color("#F5E9EB"):
	set(v):
		if not base_color.is_equal_approx(v):
			base_color = v
			queue_redraw()

var is_active: bool = false:
	set(v):
		if is_active != v:
			is_active = v
			queue_redraw()

var is_dimmed: bool = false:
	set(v):
		if is_dimmed != v:
			is_dimmed = v
			queue_redraw()

var _hovered: bool = false
var _pressed: bool = false
var _bound_btn: BaseButton = null
var _cached_size: Vector2 = Vector2.ZERO
var _geom_dirty: bool = true

var _cb_enter: Callable
var _cb_exit: Callable
var _cb_down: Callable
var _cb_up: Callable
var _cb_toggled: Callable

# Предвыделенные буферы без аллокаций в _draw()
var _ring_outer := PackedVector2Array()
var _ring_inner := PackedVector2Array()
var _star5 := PackedVector2Array()
var _tri_a := PackedVector2Array()
var _tri_b := PackedVector2Array()
var _poly4 := PackedVector2Array()
var _poly4_b := PackedVector2Array()
var _poly5 := PackedVector2Array()
var _poly6 := PackedVector2Array()
var _poly8 := PackedVector2Array()
var _blade_l := PackedVector2Array()
var _blade_r := PackedVector2Array()
var _drop := PackedVector2Array()
var _gear := PackedVector2Array()
var _seg_pair := PackedVector2Array()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_outer.resize(RING_SEGS + 1)
	_ring_inner.resize(RING_SEGS + 1)
	_star5.resize(6)
	_tri_a.resize(3)
	_tri_b.resize(3)
	_poly4.resize(4)
	_poly4_b.resize(4)
	_poly5.resize(5)
	_poly6.resize(6)
	_poly8.resize(8)
	_blade_l.resize(5)
	_blade_r.resize(5)
	_drop.resize(6)
	_gear.resize(25)
	_seg_pair.resize(2)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bind_parent_if_button()
	_rebuild_geometry()
	queue_redraw()

func _exit_tree() -> void:
	_unbind_button()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if not size.is_equal_approx(_cached_size):
			_geom_dirty = true
			queue_redraw()

func bind_button(btn: BaseButton) -> void:
	if _bound_btn == btn:
		return
	_unbind_button()
	_bound_btn = btn
	if _bound_btn == null:
		return
	_cb_enter = Callable(self, "_on_btn_hover").bind(true)
	_cb_exit = Callable(self, "_on_btn_hover").bind(false)
	_cb_down = Callable(self, "_on_btn_press").bind(true)
	_cb_up = Callable(self, "_on_btn_press").bind(false)
	_cb_toggled = Callable(self, "_on_btn_toggled")
	if not _bound_btn.mouse_entered.is_connected(_cb_enter):
		_bound_btn.mouse_entered.connect(_cb_enter)
	if not _bound_btn.mouse_exited.is_connected(_cb_exit):
		_bound_btn.mouse_exited.connect(_cb_exit)
	if not _bound_btn.button_down.is_connected(_cb_down):
		_bound_btn.button_down.connect(_cb_down)
	if not _bound_btn.button_up.is_connected(_cb_up):
		_bound_btn.button_up.connect(_cb_up)
	if _bound_btn.toggle_mode and not _bound_btn.toggled.is_connected(_cb_toggled):
		_bound_btn.toggled.connect(_cb_toggled)
	is_dimmed = _bound_btn.disabled
	if _bound_btn.toggle_mode:
		is_active = _bound_btn.button_pressed
	queue_redraw()

func _bind_parent_if_button() -> void:
	if _bound_btn != null:
		return
	var p: Node = get_parent()
	if p is BaseButton:
		bind_button(p as BaseButton)

func _unbind_button() -> void:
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
	if _cb_toggled.is_valid() and _bound_btn.toggled.is_connected(_cb_toggled):
		_bound_btn.toggled.disconnect(_cb_toggled)
	_bound_btn = null

func _on_btn_hover(v: bool) -> void:
	if _hovered != v:
		_hovered = v
		if not v:
			_pressed = false
		queue_redraw()

func _on_btn_press(v: bool) -> void:
	if _pressed != v:
		_pressed = v
		queue_redraw()

func _on_btn_toggled(v: bool) -> void:
	is_active = v

func sync_from_button(btn: BaseButton, active_state: bool = false) -> void:
	if btn == null:
		return
	var changed: bool = false
	if is_dimmed != btn.disabled:
		is_dimmed = btn.disabled
		changed = true
	if is_active != active_state:
		is_active = active_state
		changed = true
	if changed:
		queue_redraw()

static func attach_to_button(
	btn: Button,
	kind: String,
	accent: Color = Color("#FF2438"),
	icon_sz: float = 16.0,
	edge_pad: float = 10.0,
	right_side: bool = false
) -> RitualIcon:
	if btn == null:
		return null
	var icon: RitualIcon = null
	if btn.has_meta("_ritual_icon"):
		var existing: Variant = btn.get_meta("_ritual_icon")
		if existing is RitualIcon and is_instance_valid(existing):
			icon = existing as RitualIcon
	if icon == null:
		icon = RitualIcon.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)
		btn.set_meta("_ritual_icon", icon)
	icon.icon_kind = kind
	icon.accent_color = accent
	icon.custom_minimum_size = Vector2(icon_sz, icon_sz)
	icon.size = Vector2(icon_sz, icon_sz)
	if right_side:
		icon.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		icon.offset_left = -edge_pad - icon_sz
		icon.offset_right = -edge_pad
		icon.offset_top = -icon_sz * 0.5
		icon.offset_bottom = icon_sz * 0.5
		btn.set_meta("_ritual_icon_right_pad", int(ceilf(icon_sz + 8.0)))
	else:
		icon.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		icon.offset_left = edge_pad
		icon.offset_right = edge_pad + icon_sz
		icon.offset_top = -icon_sz * 0.5
		icon.offset_bottom = icon_sz * 0.5
		btn.set_meta("_ritual_icon_pad", int(ceilf(icon_sz + 8.0)))
	icon.bind_button(btn)
	_apply_margin_pad(btn, right_side, int(ceilf(icon_sz + 8.0)))
	return icon

static func _apply_margin_pad(btn: Button, right_side: bool, extra: int) -> void:
	for state_name: String in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		if not btn.has_theme_stylebox_override(state_name):
			continue
		var sb: StyleBox = btn.get_theme_stylebox(state_name)
		if sb == null:
			continue
		if right_side:
			sb.content_margin_right = maxf(sb.content_margin_right, float(extra + 10))
		else:
			sb.content_margin_left = maxf(sb.content_margin_left, float(extra + 10))

func _fill_circle(buf: PackedVector2Array, c: Vector2, r: float) -> void:
	for i: int in range(RING_SEGS + 1):
		var a: float = (float(i) / float(RING_SEGS)) * TWO_PI
		buf[i] = c + Vector2(cos(a) * r, sin(a) * r)

func _rebuild_geometry() -> void:
	_cached_size = size
	_geom_dirty = false
	var s: Vector2 = size if size.x >= 4.0 and size.y >= 4.0 else custom_minimum_size
	var c: Vector2 = s * 0.5
	var r: float = minf(s.x, s.y) * 0.46
	if r <= 1.0:
		return

	match icon_kind:
		"sigil", "core":
			_fill_circle(_ring_outer, c, r * 0.96)
			_fill_circle(_ring_inner, c, r * 0.74)
			var sr: float = r * 0.72
			var order: Array[int] = [0, 2, 4, 1, 3, 0]
			for i: int in range(6):
				var a: float = PI * 0.5 + float(order[i]) * (TWO_PI / 5.0)
				_star5[i] = c + Vector2(cos(a) * sr, sin(a) * sr)
			_drop[0] = c + Vector2(0.0, -r * 0.24)
			_drop[1] = c + Vector2(r * 0.16, r * 0.04)
			_drop[2] = c + Vector2(r * 0.11, r * 0.22)
			_drop[3] = c + Vector2(0.0, r * 0.28)
			_drop[4] = c + Vector2(-r * 0.11, r * 0.22)
			_drop[5] = c + Vector2(-r * 0.16, r * 0.04)

		"nodes", "altar":
			# Шипастый ромб-алтарь с ядром внутри
			_poly8[0] = c + Vector2(0.0, -r)
			_poly8[1] = c + Vector2(r * 0.28, -r * 0.34)
			_poly8[2] = c + Vector2(r, 0.0)
			_poly8[3] = c + Vector2(r * 0.28, r * 0.34)
			_poly8[4] = c + Vector2(0.0, r)
			_poly8[5] = c + Vector2(-r * 0.28, r * 0.34)
			_poly8[6] = c + Vector2(-r, 0.0)
			_poly8[7] = c + Vector2(-r * 0.28, -r * 0.34)
			_poly4[0] = c + Vector2(0.0, -r * 0.42)
			_poly4[1] = c + Vector2(r * 0.42, 0.0)
			_poly4[2] = c + Vector2(0.0, r * 0.42)
			_poly4[3] = c + Vector2(-r * 0.42, 0.0)

		"system", "matrix":
			# Шестиугольник + перевёрнутые треугольники + центральное око
			for i: int in range(6):
				var a: float = -PI * 0.5 + float(i) * (TWO_PI / 6.0)
				_poly6[i] = c + Vector2(cos(a) * r * 0.96, sin(a) * r * 0.96)
			_tri_a[0] = c + Vector2(0.0, -r * 0.78)
			_tri_a[1] = c + Vector2(r * 0.68, r * 0.42)
			_tri_a[2] = c + Vector2(-r * 0.68, r * 0.42)
			_tri_b[0] = c + Vector2(0.0, r * 0.78)
			_tri_b[1] = c + Vector2(r * 0.68, -r * 0.42)
			_tri_b[2] = c + Vector2(-r * 0.68, -r * 0.42)
			_poly4[0] = c + Vector2(-r * 0.44, 0.0)
			_poly4[1] = c + Vector2(0.0, -r * 0.24)
			_poly4[2] = c + Vector2(r * 0.44, 0.0)
			_poly4[3] = c + Vector2(0.0, r * 0.24)

		"evolution", "rebirth":
			# Рогатый полумесяц + восходящее остриё феникса
			_poly8[0] = c + Vector2(-r * 0.86, -r * 0.26)
			_poly8[1] = c + Vector2(-r * 0.46, r * 0.38)
			_poly8[2] = c + Vector2(0.0, r * 0.60)
			_poly8[3] = c + Vector2(r * 0.46, r * 0.38)
			_poly8[4] = c + Vector2(r * 0.86, -r * 0.26)
			_poly8[5] = c + Vector2(r * 0.42, r * 0.74)
			_poly8[6] = c + Vector2(0.0, r * 0.88)
			_poly8[7] = c + Vector2(-r * 0.42, r * 0.74)
			_poly4[0] = c + Vector2(0.0, -r * 0.98)
			_poly4[1] = c + Vector2(r * 0.34, r * 0.05)
			_poly4[2] = c + Vector2(0.0, r * 0.42)
			_poly4[3] = c + Vector2(-r * 0.34, r * 0.05)

		"trophy", "relic":
			# Рогатый череп / кровавая чаша
			_poly6[0] = c + Vector2(-r * 0.56, -r * 0.34)
			_poly6[1] = c + Vector2(0.0, -r * 0.54)
			_poly6[2] = c + Vector2(r * 0.56, -r * 0.34)
			_poly6[3] = c + Vector2(r * 0.44, r * 0.34)
			_poly6[4] = c + Vector2(0.0, r * 0.66)
			_poly6[5] = c + Vector2(-r * 0.44, r * 0.34)
			_tri_a[0] = c + Vector2(-r * 0.52, -r * 0.30)
			_tri_a[1] = c + Vector2(-r * 0.94, -r * 0.92)
			_tri_a[2] = c + Vector2(-r * 0.28, -r * 0.46)
			_tri_b[0] = c + Vector2(r * 0.52, -r * 0.30)
			_tri_b[1] = c + Vector2(r * 0.94, -r * 0.92)
			_tri_b[2] = c + Vector2(r * 0.28, -r * 0.46)
			_poly4[0] = c + Vector2(-r * 0.46, r * 0.88)
			_poly4[1] = c + Vector2(r * 0.46, r * 0.88)
			_poly4[2] = c + Vector2(r * 0.24, r * 0.68)
			_poly4[3] = c + Vector2(-r * 0.24, r * 0.68)

		"settings", "gear":
			# Оккультная шестерня с вписанным перевёрнутым треугольником
			for i: int in range(24):
				var a: float = (float(i) / 24.0) * TWO_PI
				var tooth: int = i % 3
				var rr: float = r * (0.98 if tooth == 0 else 0.72)
				_gear[i] = c + Vector2(cos(a) * rr, sin(a) * rr)
			_gear[24] = _gear[0]
			_tri_a[0] = c + Vector2(0.0, r * 0.58)
			_tri_a[1] = c + Vector2(-r * 0.50, -r * 0.32)
			_tri_a[2] = c + Vector2(r * 0.50, -r * 0.32)

		"pause", "blades":
			# Два параллельных ритуальных клинка
			var dx: float = r * 0.38
			_blade_l[0] = c + Vector2(-dx, -r * 0.94)
			_blade_l[1] = c + Vector2(-dx + r * 0.20, -r * 0.36)
			_blade_l[2] = c + Vector2(-dx + r * 0.14, r * 0.54)
			_blade_l[3] = c + Vector2(-dx - r * 0.14, r * 0.54)
			_blade_l[4] = c + Vector2(-dx - r * 0.20, -r * 0.36)
			_blade_r[0] = c + Vector2(dx, -r * 0.94)
			_blade_r[1] = c + Vector2(dx + r * 0.20, -r * 0.36)
			_blade_r[2] = c + Vector2(dx + r * 0.14, r * 0.54)
			_blade_r[3] = c + Vector2(dx - r * 0.14, r * 0.54)
			_blade_r[4] = c + Vector2(dx - r * 0.20, -r * 0.36)

		"debug", "abyss":
			# Всевидящее око / оккультный скарабей в круге
			_fill_circle(_ring_outer, c, r * 0.92)
			_poly4[0] = c + Vector2(-r * 0.76, 0.0)
			_poly4[1] = c + Vector2(0.0, -r * 0.42)
			_poly4[2] = c + Vector2(r * 0.76, 0.0)
			_poly4[3] = c + Vector2(0.0, r * 0.42)
			_poly4_b[0] = c + Vector2(0.0, -r * 0.30)
			_poly4_b[1] = c + Vector2(r * 0.11, 0.0)
			_poly4_b[2] = c + Vector2(0.0, r * 0.30)
			_poly4_b[3] = c + Vector2(-r * 0.11, 0.0)

		"blood", "deal":
			# Острая капля крови / кинжал
			_drop[0] = c + Vector2(0.0, -r * 0.96)
			_drop[1] = c + Vector2(r * 0.58, r * 0.18)
			_drop[2] = c + Vector2(r * 0.44, r * 0.66)
			_drop[3] = c + Vector2(0.0, r * 0.92)
			_drop[4] = c + Vector2(-r * 0.44, r * 0.66)
			_drop[5] = c + Vector2(-r * 0.58, r * 0.18)
			_tri_a[0] = c + Vector2(0.0, -r * 0.52)
			_tri_a[1] = c + Vector2(r * 0.22, r * 0.22)
			_tri_a[2] = c + Vector2(0.0, r * 0.46)

func _draw() -> void:
	if _geom_dirty or not size.is_equal_approx(_cached_size):
		_rebuild_geometry()
	var s: Vector2 = size if size.x >= 4.0 and size.y >= 4.0 else custom_minimum_size
	var c: Vector2 = s * 0.5
	var r: float = minf(s.x, s.y) * 0.46
	if r <= 1.0:
		return

	var dim_k: float = 0.42 if is_dimmed else 1.0
	var hot: bool = (_hovered or is_active or _pressed) and not is_dimmed
	var col_main: Color = (Color.WHITE if _pressed else (accent_color.lightened(0.18) if hot else accent_color)) * Color(1, 1, 1, dim_k)
	var col_base: Color = (Color.WHITE if hot else base_color) * Color(1, 1, 1, dim_k)
	var col_sec: Color = secondary_color * Color(1, 1, 1, dim_k)
	var col_fill: Color = Color(accent_color.r, accent_color.g, accent_color.b, (0.34 if hot else 0.18) * dim_k)
	var lw: float = clampf(r * 0.15, 1.2, 2.2)

	match icon_kind:
		"sigil", "core":
			draw_polyline(_ring_outer, col_main, lw, true)
			draw_polyline(_ring_inner, col_base * Color(1, 1, 1, 0.72), lw * 0.85, true)
			draw_polyline(_star5, col_base, lw, true)
			draw_colored_polygon(_drop, col_main)

		"nodes", "altar":
			draw_colored_polygon(_poly8, col_fill)
			draw_polyline(_poly8, col_main, lw, true)
			draw_line(_poly8[7], _poly8[0], col_main, lw, true)
			draw_colored_polygon(_poly4, col_sec if hot else col_base)
			draw_circle(c, maxf(1.4, r * 0.14), col_main)

		"system", "matrix":
			draw_colored_polygon(_poly6, col_fill)
			draw_polyline(_poly6, col_main, lw, true)
			draw_line(_poly6[5], _poly6[0], col_main, lw, true)
			draw_polyline(_tri_a, col_base * Color(1, 1, 1, 0.82), lw * 0.85, true)
			draw_line(_tri_a[2], _tri_a[0], col_base * Color(1, 1, 1, 0.82), lw * 0.85, true)
			draw_polyline(_tri_b, col_base * Color(1, 1, 1, 0.65), lw * 0.85, true)
			draw_line(_tri_b[2], _tri_b[0], col_base * Color(1, 1, 1, 0.65), lw * 0.85, true)
			draw_colored_polygon(_poly4, col_main)
			draw_circle(c, maxf(1.4, r * 0.13), col_sec if hot else base_color)

		"evolution", "rebirth":
			draw_colored_polygon(_poly8, col_main * Color(1, 1, 1, 0.85))
			draw_colored_polygon(_poly4, col_base)
			draw_polyline(_poly4, col_sec if hot else col_main, lw * 0.9, true)
			draw_line(_poly4[3], _poly4[0], col_sec if hot else col_main, lw * 0.9, true)

		"trophy", "relic":
			draw_colored_polygon(_tri_a, col_sec if hot else col_main)
			draw_colored_polygon(_tri_b, col_sec if hot else col_main)
			draw_colored_polygon(_poly6, col_fill)
			draw_polyline(_poly6, col_base, lw, true)
			draw_line(_poly6[5], _poly6[0], col_base, lw, true)
			draw_colored_polygon(_poly4, col_main)
			draw_circle(c + Vector2(-r * 0.20, -r * 0.08), maxf(1.3, r * 0.13), col_main)
			draw_circle(c + Vector2(r * 0.20, -r * 0.08), maxf(1.3, r * 0.13), col_main)

		"settings", "gear":
			draw_polyline(_gear, col_main, lw, true)
			draw_colored_polygon(_tri_a, col_fill)
			draw_polyline(_tri_a, col_base, lw * 0.95, true)
			draw_line(_tri_a[2], _tri_a[0], col_base, lw * 0.95, true)
			draw_circle(c, maxf(1.5, r * 0.16), col_sec if hot else col_main)

		"pause", "blades":
			draw_colored_polygon(_blade_l, col_base)
			draw_colored_polygon(_blade_r, col_base)
			draw_polyline(_blade_l, col_main, lw * 0.85, true)
			draw_polyline(_blade_r, col_main, lw * 0.85, true)
			draw_line(c + Vector2(-r * 0.66, r * 0.56), c + Vector2(-r * 0.10, r * 0.56), col_main, lw * 1.15, true)
			draw_line(c + Vector2(r * 0.10, r * 0.56), c + Vector2(r * 0.66, r * 0.56), col_main, lw * 1.15, true)
			draw_line(c + Vector2(-r * 0.38, r * 0.56), c + Vector2(-r * 0.38, r * 0.92), col_sec if hot else col_main, lw * 1.2, true)
			draw_line(c + Vector2(r * 0.38, r * 0.56), c + Vector2(r * 0.38, r * 0.92), col_sec if hot else col_main, lw * 1.2, true)

		"debug", "abyss":
			draw_polyline(_ring_outer, col_sec if hot else col_main, lw, true)
			draw_colored_polygon(_poly4, col_fill)
			draw_polyline(_poly4, col_base, lw * 0.9, true)
			draw_line(_poly4[3], _poly4[0], col_base, lw * 0.9, true)
			draw_colored_polygon(_poly4_b, col_sec)
			draw_line(c + Vector2(-r * 0.98, -r * 0.38), c + Vector2(-r * 0.68, -r * 0.18), col_main, lw * 0.9, true)
			draw_line(c + Vector2(r * 0.98, -r * 0.38), c + Vector2(r * 0.68, -r * 0.18), col_main, lw * 0.9, true)
			draw_line(c + Vector2(-r * 0.98, r * 0.38), c + Vector2(-r * 0.68, r * 0.18), col_main, lw * 0.9, true)
			draw_line(c + Vector2(r * 0.98, r * 0.38), c + Vector2(r * 0.68, r * 0.18), col_main, lw * 0.9, true)

		"blood", "deal":
			draw_colored_polygon(_drop, col_main)
			draw_polyline(_drop, col_base * Color(1, 1, 1, 0.85), lw * 0.85, true)
			draw_line(_drop[5], _drop[0], col_base * Color(1, 1, 1, 0.85), lw * 0.85, true)
			draw_colored_polygon(_tri_a, col_sec if hot else col_base * Color(1, 1, 1, 0.72))
