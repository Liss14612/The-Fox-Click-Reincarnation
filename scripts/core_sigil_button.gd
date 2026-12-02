class_name CoreSigilButton
extends Control

signal clicked(global_pos: Vector2)

const SIGIL_CENTER := Vector2(40.0, 42.0)
const SIGIL_SCALE := 0.92

var POLY_TRI_DOWN := PackedVector2Array([Vector2(40, 75), Vector2(11, 25), Vector2(69, 25)])
var POLY_TRI_UP := PackedVector2Array([Vector2(40, 9), Vector2(14, 57), Vector2(66, 57)])
var POLY_HORN_L := PackedVector2Array([Vector2(21, 25), Vector2(9, 13), Vector2(13, 5), Vector2(25, 21)])
var POLY_HORN_R := PackedVector2Array([Vector2(59, 25), Vector2(71, 13), Vector2(67, 5), Vector2(55, 21)])
var POLY_EAR_L := PackedVector2Array([Vector2(15, 16), Vector2(31, 31), Vector2(17, 43)])
var POLY_EAR_R := PackedVector2Array([Vector2(65, 16), Vector2(49, 31), Vector2(63, 43)])
var POLY_FACE := PackedVector2Array([Vector2(17, 43), Vector2(40, 68), Vector2(63, 43), Vector2(49, 31), Vector2(31, 31)])
var POLY_EYE_L := PackedVector2Array([Vector2(23, 42), Vector2(35, 45), Vector2(27, 48)])
var POLY_EYE_R := PackedVector2Array([Vector2(57, 42), Vector2(45, 45), Vector2(53, 48)])
var POLY_FANG_L := PackedVector2Array([Vector2(32, 59), Vector2(34.5, 66), Vector2(37, 61)])
var POLY_FANG_R := PackedVector2Array([Vector2(48, 59), Vector2(45.5, 66), Vector2(43, 61)])
var POLY_THIRD_EYE := PackedVector2Array([Vector2(40, 21), Vector2(46, 27), Vector2(40, 33), Vector2(34, 27)])
var POLY_NOSE := PackedVector2Array([Vector2(36, 54), Vector2(44, 54), Vector2(40, 59)])

var tier: int = 1
var infection_pct: int = 0
var combo_ratio: float = 0.0
var show_combo_ring: bool = false
var press_anim: float = 0.0
var is_pressed: bool = false
var hovered: bool = false
var time_acc: float = 0.0
var crit_glow: float = 0.0

var shockwaves: Array[Dictionary] = []
var click_sparks: Array[Dictionary] = []

var _buf3 := PackedVector2Array()
var _buf4 := PackedVector2Array()
var _buf5 := PackedVector2Array()
var _buf6 := PackedVector2Array()
var _buf_dyn := PackedVector2Array()
var _drawn_tier: int = -1
var _drawn_inf: int = -1
var _drawn_hovered: bool = false
var _combo_smooth: float = 0.0
var _hover_smooth: float = 0.0
var _reduce_noise: bool = false
var _noise_cb: Callable

func _ready() -> void:
	_buf3.resize(3)
	_buf4.resize(4)
	_buf5.resize(5)
	_buf6.resize(6)
	custom_minimum_size = Vector2(244, 244)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_reduce_noise = FoxSettings.reduce_noise
	_noise_cb = Callable(self, "_on_reduce_noise_changed")
	if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.connect(_noise_cb)
	mouse_entered.connect(func() -> void:
		hovered = true
		queue_redraw()
	)
	mouse_exited.connect(func() -> void:
		hovered = false
		is_pressed = false
		queue_redraw()
	)

func _exit_tree() -> void:
	if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.disconnect(_noise_cb)

func _on_reduce_noise_changed(enabled: bool) -> void:
	_reduce_noise = enabled
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		if event.pressed:
			is_pressed = true
			clicked.emit(get_global_mouse_position())
		else:
			is_pressed = false

func trigger_hit_vfx(is_crit: bool) -> void:
	var c := size * 0.5
	var max_sw: float = 160.0 if is_crit else 132.0
	shockwaves.append({
		"r": 74.0,
		"max_r": max_sw,
		"alpha": 0.72 if _reduce_noise else 1.0,
		"color": FoxTheme.AMBER if is_crit else FoxTheme.RED,
		"width": 3.5 if is_crit else 2.2
	})
	if is_crit:
		crit_glow = 0.45 if _reduce_noise else 1.0
	if _reduce_noise:
		queue_redraw()
		return
	var count: int = 18 if is_crit else 8
	for _i in range(count):
		var ang := randf() * TAU
		var spd := randf_range(95.0, 270.0 if is_crit else 185.0)
		click_sparks.append({
			"pos": c + Vector2.from_angle(ang) * randf_range(44.0, 72.0),
			"vel": Vector2.from_angle(ang) * spd,
			"life": randf_range(0.24, 0.46),
			"max_life": 0.46,
			"size": randf_range(3.0, 6.0 if is_crit else 4.2),
			"color": FoxTheme.AMBER if is_crit else (FoxTheme.TEXT if randf() > 0.6 else FoxTheme.RED)
		})

func _process(delta: float) -> void:
	var dirty: bool = (tier != _drawn_tier or infection_pct != _drawn_inf or hovered != _drawn_hovered)
	if not _reduce_noise and (tier >= 2 or show_combo_ring or hovered):
		time_acc += delta
		dirty = true

	var target: float = 1.0 if is_pressed else 0.0
	if not is_equal_approx(press_anim, target):
		press_anim = lerpf(press_anim, target, minf(1.0, delta * 28.0))
		if absf(press_anim - target) < 0.002:
			press_anim = target
		dirty = true

	var h_target: float = 1.0 if hovered else 0.0
	if not is_equal_approx(_hover_smooth, h_target):
		_hover_smooth = lerpf(_hover_smooth, h_target, minf(1.0, delta * 14.0))
		if absf(_hover_smooth - h_target) < 0.002:
			_hover_smooth = h_target
		dirty = true

	var c_target: float = clampf(combo_ratio, 0.0, 1.0)
	if not is_equal_approx(_combo_smooth, c_target):
		_combo_smooth = lerpf(_combo_smooth, c_target, minf(1.0, delta * 10.0))
		if absf(_combo_smooth - c_target) < 0.002:
			_combo_smooth = c_target
		dirty = true

	if crit_glow > 0.0:
		crit_glow = maxf(0.0, crit_glow - delta * 3.5)
		dirty = true

	if not shockwaves.is_empty():
		var i := shockwaves.size() - 1
		while i >= 0:
			var sw: Dictionary = shockwaves[i]
			sw["r"] = lerpf(float(sw["r"]), float(sw["max_r"]), minf(1.0, delta * 9.0))
			sw["alpha"] = float(sw["alpha"]) - delta * 2.2
			if float(sw["alpha"]) <= 0.0:
				shockwaves[i] = shockwaves[shockwaves.size() - 1]
				shockwaves.pop_back()
			i -= 1
		dirty = true

	if not click_sparks.is_empty():
		var i := click_sparks.size() - 1
		while i >= 0:
			var sp: Dictionary = click_sparks[i]
			sp["pos"] = Vector2(sp["pos"]) + Vector2(sp["vel"]) * delta
			sp["vel"] = Vector2(sp["vel"]) * 0.91
			sp["life"] = float(sp["life"]) - delta
			if float(sp["life"]) <= 0.0:
				click_sparks[i] = click_sparks[click_sparks.size() - 1]
				click_sparks.pop_back()
			i -= 1
		dirty = true

	if dirty:
		queue_redraw()

func _to_cap(pt: Vector2, cap_c: Vector2) -> Vector2:
	return cap_c + (pt - SIGIL_CENTER) * SIGIL_SCALE

func _poly_to_cap(pts: PackedVector2Array, cap_c: Vector2, close_loop: bool = false) -> PackedVector2Array:
	var n := pts.size()
	var target_len := n + (1 if close_loop else 0)
	var out: PackedVector2Array
	match target_len:
		3:
			out = _buf3
		4:
			out = _buf4
		5:
			out = _buf5
		6:
			out = _buf6
		_:
			if _buf_dyn.size() != target_len:
				_buf_dyn.resize(target_len)
			out = _buf_dyn
	for idx in range(n):
		out[idx] = cap_c + (pts[idx] - SIGIL_CENTER) * SIGIL_SCALE
	if close_loop:
		out[n] = out[0]
	return out

func _draw() -> void:
	_drawn_tier = tier
	_drawn_inf = infection_pct
	_drawn_hovered = hovered
	var c := size * 0.5
	var bezel_r := 92.0
	var cap_r := 72.0

	# 0. Насыщенная багровая аура (остаётся яркой и при reduce_noise, без пульсаций)
	var pulse: float = 0.0 if _reduce_noise else (sin(time_acc * 3.0) * 0.5 + 0.5)
	var aura_col := FoxTheme.RED_CORE.lerp(FoxTheme.RED_BRIGHT, clampf(_combo_smooth, 0.0, 1.0))
	if crit_glow > 0.1:
		aura_col = aura_col.lerp(FoxTheme.AMBER, crit_glow * 0.78)
	var aura_base_a: float = 0.12 + _hover_smooth * 0.12 + _combo_smooth * 0.20 + pulse * (0.0 if _reduce_noise else 0.08)
	draw_circle(c, bezel_r + 22.0 + _combo_smooth * 10.0, Color(aura_col.r, aura_col.g, aura_col.b, aura_base_a * 0.45))
	draw_circle(c, bezel_r + 11.0 + _hover_smooth * 4.0, Color(aura_col.r, aura_col.g, aura_col.b, aura_base_a * 0.85))

	# Индикатор комбо-ритма по внешнему контуру
	if show_combo_ring:
		var ring_r: float = bezel_r + 12.0
		draw_arc(c, ring_r, 0.0, TAU, 64, Color(FoxTheme.LINE.r, FoxTheme.LINE.g, FoxTheme.LINE.b, 0.85), 3.0, true)
		if _combo_smooth > 0.01:
			var combo_col: Color = FoxTheme.RED.lerp(FoxTheme.AMBER, clampf((_combo_smooth - 0.5) / 0.5, 0.0, 1.0))
			draw_arc(c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * _combo_smooth, 64, combo_col, 3.8, true)

	# 1. Ударные волны
	for sw: Dictionary in shockwaves:
		var col: Color = sw["color"]
		col.a = clampf(float(sw["alpha"]), 0.0, 1.0)
		draw_arc(c, float(sw["r"]), 0.0, TAU, 48, col, float(sw["width"]), true)

	# 2. Основание-безель кнопки (эволюция по тирам 1..4 в адских тонах)
	draw_circle(c + Vector2(0.0, 11.0), bezel_r, Color(0.03, 0.005, 0.01, 0.96))
	var bezel_bg := Color("#1D060B")
	var bezel_border := FoxTheme.RED_DARK
	if tier == 2:
		bezel_bg = Color("#24060E")
		bezel_border = FoxTheme.RED_CORE
	elif tier == 3:
		bezel_bg = Color("#2E0711")
		bezel_border = FoxTheme.RED
	elif tier >= 4:
		bezel_bg = Color("#180308")
		bezel_border = FoxTheme.AMBER.lerp(FoxTheme.TEXT, 0.45)

	draw_circle(c, bezel_r, bezel_bg)
	draw_arc(c, bezel_r, 0.0, TAU, 64, bezel_border.lerp(FoxTheme.TEXT, _hover_smooth * 0.22), 3.5, true)

	if tier >= 3:
		var segs := 18
		var step := TAU / float(segs)
		var rot := 0.0 if _reduce_noise else time_acc * 0.7
		for s in range(segs):
			var a0 := rot + float(s) * step
			draw_arc(c, bezel_r - 7.0, a0, a0 + step * 0.55, 6, FoxTheme.RED_SOFT, 1.8, true)

	# 3. Подвижная 3D-шляпка
	var cap_y := lerpf(-6.0 - _hover_smooth * 1.5, 4.0, press_anim)
	var cap_c := c + Vector2(0.0, cap_y)
	draw_circle(cap_c + Vector2(0.0, 8.0 * (1.0 - press_anim)), cap_r, Color("#4A0712"))

	var cap_col := Color("#9E1023").lerp(Color("#C9162D"), _hover_smooth)
	if tier >= 4:
		cap_col = cap_col.lerp(Color("#DE1B35"), 0.5)
	cap_col = cap_col.lerp(FoxTheme.AMBER, crit_glow * 0.55)
	draw_circle(cap_c, cap_r, cap_col)
	draw_arc(cap_c, cap_r, 0.0, TAU, 64, FoxTheme.AMBER if crit_glow > 0.2 else (FoxTheme.TEXT if tier >= 4 else FoxTheme.RED_SOFT), 3.0, true)

	# 4. Векторная печать Лиса
	if tier >= 3:
		draw_polyline(_poly_to_cap(POLY_TRI_DOWN, cap_c, true), Color(1.0, 0.6, 0.65, 0.65), 1.4, true)
		draw_colored_polygon(_poly_to_cap(POLY_HORN_L, cap_c), Color("#2b0309"))
		draw_polyline(_poly_to_cap(POLY_HORN_L, cap_c, true), Color.WHITE, 1.8, true)
		draw_colored_polygon(_poly_to_cap(POLY_HORN_R, cap_c), Color("#2b0309"))
		draw_polyline(_poly_to_cap(POLY_HORN_R, cap_c, true), Color.WHITE, 1.8, true)

	if tier >= 4:
		draw_polyline(_poly_to_cap(POLY_TRI_UP, cap_c, true), Color(1.0, 1.0, 1.0, 0.75), 1.3, true)

	draw_colored_polygon(_poly_to_cap(POLY_EAR_L, cap_c), Color("#1a0205"))
	draw_polyline(_poly_to_cap(POLY_EAR_L, cap_c, true), Color.WHITE, 2.0, true)
	draw_colored_polygon(_poly_to_cap(POLY_EAR_R, cap_c), Color("#1a0205"))
	draw_polyline(_poly_to_cap(POLY_EAR_R, cap_c, true), Color.WHITE, 2.0, true)
	draw_colored_polygon(_poly_to_cap(POLY_FACE, cap_c), Color("#120103"))
	draw_polyline(_poly_to_cap(POLY_FACE, cap_c, true), Color.WHITE, 2.2, true)

	if tier == 1:
		draw_circle(_to_cap(Vector2(31, 44), cap_c), 2.8, Color.WHITE)
		draw_circle(_to_cap(Vector2(49, 44), cap_c), 2.8, Color.WHITE)
	else:
		draw_colored_polygon(_poly_to_cap(POLY_EYE_L, cap_c), Color.WHITE)
		draw_colored_polygon(_poly_to_cap(POLY_EYE_R, cap_c), Color.WHITE)
		draw_colored_polygon(_poly_to_cap(POLY_FANG_L, cap_c), Color.WHITE)
		draw_colored_polygon(_poly_to_cap(POLY_FANG_R, cap_c), Color.WHITE)

	if tier >= 4:
		draw_colored_polygon(_poly_to_cap(POLY_THIRD_EYE, cap_c), Color("#1a0004"))
		draw_polyline(_poly_to_cap(POLY_THIRD_EYE, cap_c, true), Color.WHITE, 1.5, true)
		draw_circle(_to_cap(Vector2(40, 27), cap_c), 2.0, FoxTheme.RED)

	draw_colored_polygon(_poly_to_cap(POLY_NOSE, cap_c), Color.WHITE)

	# 5. Искры
	for sp: Dictionary in click_sparks:
		var scol: Color = sp["color"]
		scol.a = clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
		var sz := float(sp["size"])
		draw_rect(Rect2(Vector2(sp["pos"]) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), scol, true)
