class_name FoxPetActor
extends Control

var anchor: Control

const SIT_DX := -142.0
const SIT_Y_FRAC := 0.54
const SIT_DY := -68.0

var _t: float = 0.0
var _hop: float = 0.0
var _wake: float = 0.0
var _ear_twitch: float = 0.0
var _blink: float = 0.0
var _blink_cd: float = 3.0
var _was_sleeping: bool = false

var _current_tier: int = 1
var _tier_tween: Tween
var _bubble_tween: Tween

var _tw_timer: Timer
var _tw_full: String = ""
var _tw_pos: int = 0
var _tw_busy: bool = false

var bubble: PanelContainer
var bubble_hdr: Label
var bubble_lbl: Label

var _base_body := PackedVector2Array([Vector2(46, 70), Vector2(84, 70), Vector2(92, 118), Vector2(40, 118)])
var _base_ear_l := PackedVector2Array([Vector2(40, 20), Vector2(57, 38), Vector2(42, 52)])
var _base_face := PackedVector2Array([Vector2(42, 52), Vector2(65, 76), Vector2(88, 52), Vector2(73, 38), Vector2(57, 38)])
var _base_nose := PackedVector2Array([Vector2(61, 63), Vector2(69, 63), Vector2(65, 68)])
var _fill3 := PackedVector2Array()
var _close3 := PackedVector2Array()
var _fill4 := PackedVector2Array()
var _close4 := PackedVector2Array()
var _fill5 := PackedVector2Array()
var _close5 := PackedVector2Array()
var _last_bubble_x: float = -72.0
var _last_redraw_t: float = -1.0
var _last_redraw_mouse: Vector2 = Vector2(-1.0, -1.0)
var _last_redraw_tier: int = -1
var _last_redraw_sleep: bool = false
var _reduce_noise: bool = false
var _say_cb: Callable
var _noise_cb: Callable

func _ready() -> void:
	_fill3.resize(3)
	_close3.resize(4)
	_fill4.resize(4)
	_close4.resize(5)
	_fill5.resize(5)
	_close5.resize(6)
	custom_minimum_size = Vector2(130, 140)
	size = Vector2(130, 140)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size * 0.5
	_current_tier = Economy.tier_of(Economy.phase_of(GameState))
	_reduce_noise = FoxSettings.reduce_noise

	bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 2, 2))
	bubble.custom_minimum_size = Vector2(316, 76)
	bubble.position = Vector2(-72, -104)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FoxTheme.attach_ritual_corners(bubble, FoxTheme.RED, 7.0)
	add_child(bubble)

	var b_margin := MarginContainer.new()
	b_margin.add_theme_constant_override("margin_left", 14)
	b_margin.add_theme_constant_override("margin_right", 16)
	b_margin.add_theme_constant_override("margin_top", 10)
	b_margin.add_theme_constant_override("margin_bottom", 14)
	b_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(b_margin)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 5)
	b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_margin.add_child(b_vbox)

	bubble_hdr = Label.new()
	bubble_hdr.text = "⸸ FOX_OS // КОМПАНИОН"
	bubble_hdr.add_theme_color_override("font_color", FoxTheme.RED)
	bubble_hdr.add_theme_font_size_override("font_size", 10)
	bubble_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vbox.add_child(bubble_hdr)

	bubble_lbl = Label.new()
	bubble_lbl.text = ""
	bubble_lbl.custom_minimum_size = Vector2(280, 0)
	bubble_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bubble_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	bubble_lbl.add_theme_font_size_override("font_size", 12)
	bubble_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vbox.add_child(bubble_lbl)

	_say_cb = Callable(self, "_type_bubble")
	if not Fox.say.is_connected(_say_cb):
		Fox.say.connect(_say_cb)
	_noise_cb = Callable(self, "_on_reduce_noise_changed")
	if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.connect(_noise_cb)

	_type_bubble("Жми на красную печать! Нам нужна энергия!")

func _exit_tree() -> void:
	if _say_cb.is_valid() and Fox.say.is_connected(_say_cb):
		Fox.say.disconnect(_say_cb)
	if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.disconnect(_noise_cb)

func _on_reduce_noise_changed(enabled: bool) -> void:
	_reduce_noise = enabled
	queue_redraw()

func react(is_crit: bool = false) -> void:
	_hop = 1.0
	if is_crit:
		_ear_twitch = 0.35
	Fox.on_activity()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_hop = 1.0
		if event.position.y <= 78.0:
			_ear_twitch = 0.35
		Fox.on_poke()

func evolve(to_tier: int) -> void:
	if to_tier == _current_tier:
		return
	var rising: bool = to_tier > _current_tier
	_current_tier = to_tier
	_wake = 1.0
	_hop = 1.0
	if _tier_tween != null and _tier_tween.is_valid():
		_tier_tween.kill()
	pivot_offset = size * 0.5
	if not _reduce_noise:
		_tier_tween = create_tween()
		_tier_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var peak: float = 1.32 if rising else 0.86
		_tier_tween.tween_property(self, "scale", Vector2(peak, peak), 0.22)
		_tier_tween.tween_property(self, "scale", Vector2.ONE, 0.38)
	_type_bubble("Эволюция // ТИР %d. Метки переписаны." % to_tier)

func _type_bubble(text: String) -> void:
	_tw_full = text
	_tw_pos = 0
	_tw_busy = true
	bubble_lbl.text = ""
	if bubble != null and is_instance_valid(bubble):
		bubble.reset_size()
	if bubble != null and is_instance_valid(bubble) and is_inside_tree():
		if _bubble_tween != null and _bubble_tween.is_valid():
			_bubble_tween.kill()
		bubble.pivot_offset = bubble.size * 0.5
		if _reduce_noise:
			bubble.modulate.a = 0.6
			_bubble_tween = create_tween()
			_bubble_tween.tween_property(bubble, "modulate:a", 1.0, 0.14)
		else:
			bubble.modulate.a = 0.0
			bubble.scale = Vector2(0.95, 0.95)
			_bubble_tween = create_tween().set_parallel(true)
			_bubble_tween.tween_property(bubble, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_bubble_tween.tween_property(bubble, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _tw_timer == null:
		_tw_timer = Timer.new()
		_tw_timer.wait_time = 0.020
		_tw_timer.timeout.connect(_tw_tick)
		add_child(_tw_timer)
	_tw_timer.start()

func _tw_tick() -> void:
	if not _tw_busy:
		_tw_timer.stop()
		return
	_tw_pos += 1
	bubble_lbl.text = _tw_full.substr(0, _tw_pos)
	if bubble != null and is_instance_valid(bubble):
		bubble.reset_size()
	if _tw_pos >= _tw_full.length():
		_tw_timer.stop()
		_tw_busy = false

func _process(delta: float) -> void:
	var ct: int = Economy.tier_of(Economy.phase_of(GameState))
	if ct != _current_tier:
		evolve(ct)

	_t += delta
	bubble.visible = not Fox.muted
	_hop = maxf(0.0, _hop - delta * 3.5)
	_wake = maxf(0.0, _wake - delta)
	_ear_twitch = maxf(0.0, _ear_twitch - delta)
	_blink = maxf(0.0, _blink - delta)
	_blink_cd -= delta
	if _blink_cd <= 0.0:
		_blink = 0.12
		_blink_cd = randf_range(2.2, 5.2)

	var sleeping: bool = Fox.state == Fox.S.SLEEPING
	if _was_sleeping and not sleeping:
		_wake = 0.6
		_hop = 1.0
	_was_sleeping = sleeping

	var vp: Vector2 = get_viewport_rect().size
	var target: Vector2
	if anchor != null and is_instance_valid(anchor):
		var r: Rect2 = anchor.get_global_rect()
		target = Vector2(maxf(24.0, r.position.x + SIT_DX), r.position.y + r.size.y * SIT_Y_FRAC + SIT_DY)
	else:
		target = Vector2(120.0, vp.y - 142.0)
	if position.distance_squared_to(target) > 0.01:
		position = position.lerp(target, minf(1.0, delta * 12.0))
	else:
		position = target

	var min_sz: Vector2 = bubble.get_combined_minimum_size()
	var bw: float = maxf(bubble.size.x, maxf(min_sz.x, 316.0))
	var bh: float = maxf(bubble.size.y, maxf(min_sz.y, 76.0))
	var shift: float = 0.0
	if position.x - 72.0 < 16.0:
		shift = 16.0 - (position.x - 72.0)
	elif position.x - 72.0 + bw > vp.x - 16.0:
		shift = (vp.x - 16.0) - (position.x - 72.0 + bw)
	var new_bx: float = -72.0 + shift
	if not is_equal_approx(new_bx, _last_bubble_x):
		_last_bubble_x = new_bx
		bubble.position.x = new_bx
	bubble.position.y = -bh - 14.0

	if not is_visible_in_tree():
		return
	var mpos: Vector2 = get_global_mouse_position()
	var animating: bool = (
		not _reduce_noise
		or _hop > 0.0
		or _wake > 0.0
		or _ear_twitch > 0.0
		or _blink > 0.0
		or ct != _last_redraw_tier
		or sleeping != _last_redraw_sleep
		or (not sleeping and not mpos.is_equal_approx(_last_redraw_mouse))
		or absf(_t - _last_redraw_t) >= (0.04 if _reduce_noise else 0.0)
	)
	if animating:
		_last_redraw_t = _t
		_last_redraw_mouse = mpos
		_last_redraw_tier = ct
		_last_redraw_sleep = sleeping
		queue_redraw()

func _pt(v: Vector2, bob: float) -> Vector2:
	return v + Vector2(0.0, bob)

func _fill_from(src: PackedVector2Array, bob: float, fill_out: PackedVector2Array, close_out: PackedVector2Array) -> void:
	var n: int = src.size()
	for i: int in range(n):
		var p := Vector2(src[i].x, src[i].y + bob)
		fill_out[i] = p
		close_out[i] = p
	close_out[n] = fill_out[0]

func _shape_buf(fill_pts: PackedVector2Array, close_pts: PackedVector2Array, fill: Color, line: Color, w: float) -> void:
	draw_colored_polygon(fill_pts, fill)
	draw_polyline(close_pts, line, w, true)

func _draw() -> void:
	var tier: int = Economy.tier_of(Economy.phase_of(GameState))
	var sleeping: bool = Fox.state == Fox.S.SLEEPING
	var calm: bool = _reduce_noise
	var breathe: float = sin(_t * (1.2 if sleeping else 2.2)) * (0.7 if calm else 1.5)
	var body_bob: float = breathe + (4.0 if sleeping else 0.0) - sin(_hop * PI) * 14.0
	var head_bob: float = body_bob + (5.0 if sleeping else 0.0)
	var sway: float = sin(_t * 1.5) * (1.8 if calm else 5.5)
	var red: Color = FoxTheme.RED

	draw_circle(Vector2(65.0, 128.0), 24.0, Color(0, 0, 0, 0.7))

	_fill5[0] = Vector2(48.0, 100.0 + body_bob)
	_fill5[1] = Vector2(26.0 + sway * 0.4, 112.0 + body_bob)
	_fill5[2] = Vector2(10.0 + sway, 132.0 + body_bob)
	_fill5[3] = Vector2(22.0 + sway, 136.0 + body_bob)
	_fill5[4] = Vector2(40.0, 116.0 + body_bob)
	for i: int in range(5):
		_close5[i] = _fill5[i]
	_close5[5] = _fill5[0]
	_shape_buf(_fill5, _close5, Color("#1e0408"), red, 2.0)

	if tier >= 3:
		_fill5[0] = Vector2(50.0, 96.0 + body_bob)
		_fill5[1] = Vector2(30.0, 104.0 - sway * 0.3 + body_bob)
		_fill5[2] = Vector2(16.0, 120.0 - sway + body_bob)
		_fill5[3] = Vector2(30.0, 122.0 - sway + body_bob)
		_fill5[4] = Vector2(46.0, 108.0 + body_bob)
		for i: int in range(5):
			_close5[i] = _fill5[i]
		_close5[5] = _fill5[0]
		_shape_buf(_fill5, _close5, Color("#160205"), FoxTheme.RED_DARK, 1.6)

	_fill_from(_base_body, body_bob, _fill4, _close4)
	_shape_buf(_fill4, _close4, Color("#180306"), red if tier >= 2 else FoxTheme.RED_DARK, 2.0)

	draw_rect(Rect2(_pt(Vector2(54, 104), body_bob), Vector2(8, 16)), Color("#240408"), true)
	draw_rect(Rect2(_pt(Vector2(68, 104), body_bob), Vector2(8, 16)), Color("#240408"), true)

	_fill_from(_base_ear_l, head_bob, _fill3, _close3)
	_shape_buf(_fill3, _close3, Color("#1a0205"), red, 2.2)

	var tw: Vector2 = Vector2.ZERO
	if _ear_twitch > 0.0 and not calm:
		tw = Vector2(randf_range(-4.0, 4.0), randf_range(-5.0, 2.0))
	var perk: Vector2 = Vector2(0.0, -6.0) if _wake > 0.0 else Vector2.ZERO
	_fill3[0] = Vector2(90.0 + tw.x + perk.x, 20.0 + tw.y + perk.y + head_bob)
	_fill3[1] = Vector2(73.0, 38.0 + head_bob)
	_fill3[2] = Vector2(88.0, 52.0 + head_bob)
	for i: int in range(3):
		_close3[i] = _fill3[i]
	_close3[3] = _fill3[0]
	_shape_buf(_fill3, _close3,
		Color("#2d050b") if _ear_twitch > 0.0 else Color("#1a0205"),
		FoxTheme.AMBER if _ear_twitch > 0.0 else red, 2.4)

	_fill_from(_base_face, head_bob, _fill5, _close5)
	_shape_buf(_fill5, _close5, Color("#120103"), FoxTheme.TEXT if tier >= 4 else red, 2.2)

	if sleeping or _blink > 0.0:
		draw_line(_pt(Vector2(51, 53), head_bob), _pt(Vector2(59, 54), head_bob), FoxTheme.TEXT_DIM, 2.0)
		draw_line(_pt(Vector2(71, 54), head_bob), _pt(Vector2(79, 53), head_bob), FoxTheme.TEXT_DIM, 2.0)
	else:
		var head_global: Vector2 = global_position + Vector2(65.0, 53.0 + head_bob)
		var to_mouse: Vector2 = get_global_mouse_position() - head_global
		var look: Vector2 = to_mouse.normalized() * clampf(to_mouse.length() / 140.0, 0.0, 1.0) * 1.9
		var pup: Color = FoxTheme.AMBER if _ear_twitch > 0.0 else red
		for ex: float in [55.0, 75.0]:
			var ec: Vector2 = _pt(Vector2(ex, 53.0), head_bob)
			draw_circle(ec, 4.0, FoxTheme.TEXT)
			draw_circle(ec + look, 2.3, pup)
	if tier >= 4:
		draw_circle(_pt(Vector2(65, 38), head_bob), 3.0, red)

	if tier >= 3:
		var mark_col: Color = FoxTheme.RED_SOFT
		draw_line(_pt(Vector2(42, 60), head_bob), _pt(Vector2(50, 64), head_bob), mark_col, 1.4)
		draw_line(_pt(Vector2(88, 60), head_bob), _pt(Vector2(80, 64), head_bob), mark_col, 1.4)
		draw_circle(_pt(Vector2(46, 68), head_bob), 1.2, mark_col)
		draw_circle(_pt(Vector2(84, 68), head_bob), 1.2, mark_col)
	if tier >= 4:
		draw_line(_pt(Vector2(65, 38), head_bob), _pt(Vector2(65, 30), head_bob), FoxTheme.AMBER, 1.6)
		draw_circle(_pt(Vector2(65, 28), head_bob), 2.4, FoxTheme.AMBER)

	_fill_from(_base_nose, head_bob, _fill3, _close3)
	draw_colored_polygon(_fill3, FoxTheme.TEXT)

	if _wake > 0.0:
		draw_string(get_theme_default_font(), _pt(Vector2(94, 22), head_bob), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, FoxTheme.AMBER)
