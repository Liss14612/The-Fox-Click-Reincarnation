class_name MenuFox
extends Control

const RED := Color("#ff1e38")
const S := 2.6
const HEAD_C := Vector2(65.0, 52.0)

var _t: float = 0.0
var _bounce: float = 0.0
var _blink: float = 0.0
var _blink_cd: float = 2.5
var _ear: float = 0.0

var _base_body := PackedVector2Array([Vector2(48, 68), Vector2(82, 68), Vector2(87, 98), Vector2(43, 98)])
var _base_ear_l := PackedVector2Array([Vector2(40, 20), Vector2(57, 38), Vector2(42, 52)])
var _base_face := PackedVector2Array([Vector2(42, 52), Vector2(65, 76), Vector2(88, 52), Vector2(73, 38), Vector2(57, 38)])
var _base_nose := PackedVector2Array([Vector2(61, 63), Vector2(69, 63), Vector2(65, 68)])
var _fill3 := PackedVector2Array()
var _close3 := PackedVector2Array()
var _fill4 := PackedVector2Array()
var _close4 := PackedVector2Array()
var _fill5 := PackedVector2Array()
var _close5 := PackedVector2Array()
var _last_redraw_t: float = -1.0
var _last_redraw_mouse: Vector2 = Vector2(-1.0, -1.0)

func _ready() -> void:
	_fill3.resize(3)
	_close3.resize(4)
	_fill4.resize(4)
	_close4.resize(5)
	_fill5.resize(5)
	_close5.resize(6)
	custom_minimum_size = Vector2(340.0, 370.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func poke() -> void:
	_bounce = 1.0
	_ear = 0.4

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		poke()
		Audio.play_sfx("ui")

func _process(delta: float) -> void:
	_t += delta
	_bounce = maxf(0.0, _bounce - delta * 3.0)
	_ear = maxf(0.0, _ear - delta)
	_blink = maxf(0.0, _blink - delta)
	_blink_cd -= delta
	if _blink_cd <= 0.0:
		_blink = 0.12
		_blink_cd = randf_range(2.0, 5.0)
	if not is_visible_in_tree():
		return
	var calm: bool = FoxSettings.reduce_noise
	var mpos: Vector2 = get_global_mouse_position()
	if (not calm) or _bounce > 0.0 or _ear > 0.0 or _blink > 0.0 or not mpos.is_equal_approx(_last_redraw_mouse) or absf(_t - _last_redraw_t) >= 0.04:
		_last_redraw_t = _t
		_last_redraw_mouse = mpos
		queue_redraw()

func _fill_from(src: PackedVector2Array, bob: float, fill_out: PackedVector2Array, close_out: PackedVector2Array) -> void:
	var n: int = src.size()
	for i: int in range(n):
		var p := Vector2(src[i].x, src[i].y + bob)
		fill_out[i] = p
		close_out[i] = p
	close_out[n] = fill_out[0]

func _outlined_buf(fill_pts: PackedVector2Array, close_pts: PackedVector2Array, fill: Color, line: Color, w: float) -> void:
	draw_colored_polygon(fill_pts, fill)
	draw_polyline(close_pts, line, w, true)

func _draw() -> void:
	var calm: bool = FoxSettings.reduce_noise
	var bob := sin(_t * 2.0) * (0.4 if calm else 1.2) - sin(_bounce * PI) * 10.0
	var sway := sin(_t * 1.6) * (1.5 if calm else 5.0)
	draw_set_transform(Vector2(30.0, 20.0), 0.0, Vector2(S, S))

	draw_circle(Vector2(65.0, 126.0), 26.0, Color(0, 0, 0, 0.7))

	_fill4[0] = Vector2(48.0, 86.0 + bob)
	_fill4[1] = Vector2(24.0, 48.0 - sway + bob)
	_fill4[2] = Vector2(36.0, 30.0 - sway + bob)
	_fill4[3] = Vector2(50.0, 74.0 + bob)
	for i: int in range(4):
		_close4[i] = _fill4[i]
	_close4[4] = _fill4[0]
	_outlined_buf(_fill4, _close4, Color("#160205"), Color("#c0392b"), 1.6)

	_fill4[0] = Vector2(48.0, 92.0 + bob)
	_fill4[1] = Vector2(18.0, 76.0 + sway + bob)
	_fill4[2] = Vector2(22.0, 52.0 + sway + bob)
	_fill4[3] = Vector2(46.0, 80.0 + bob)
	for i: int in range(4):
		_close4[i] = _fill4[i]
	_close4[4] = _fill4[0]
	_outlined_buf(_fill4, _close4, Color("#1e0408"), RED, 2.0)

	draw_rect(Rect2(Vector2(50, 96 + bob * 0.3), Vector2(7, 24 - bob * 0.3)), Color("#160205"), true)
	draw_rect(Rect2(Vector2(68, 96 + bob * 0.3), Vector2(7, 24 - bob * 0.3)), Color("#240408"), true)

	_fill_from(_base_body, bob, _fill4, _close4)
	_outlined_buf(_fill4, _close4, Color("#180306"), RED, 2.0)

	_fill_from(_base_ear_l, bob, _fill3, _close3)
	_outlined_buf(_fill3, _close3, Color("#1a0205"), RED, 2.2)

	var twitch := Vector2(randf_range(-4.0, 4.0), randf_range(-5.0, 2.0)) if _ear > 0.0 else Vector2.ZERO
	_fill3[0] = Vector2(90.0 + twitch.x, 20.0 + twitch.y + bob)
	_fill3[1] = Vector2(73.0, 38.0 + bob)
	_fill3[2] = Vector2(88.0, 52.0 + bob)
	for i: int in range(3):
		_close3[i] = _fill3[i]
	_close3[3] = _fill3[0]
	_outlined_buf(_fill3, _close3, Color("#1a0205"), Color("#d6ff3a") if _ear > 0.0 else RED, 2.4)

	_fill_from(_base_face, bob, _fill5, _close5)
	_outlined_buf(_fill5, _close5, Color("#120103"), RED, 2.2)

	# глаза следят за курсором
	var head_g := global_position + (HEAD_C + Vector2(30.0 / S, 20.0 / S + bob)) * S
	var to_mouse := get_global_mouse_position() - head_g
	var look := to_mouse.normalized() * clampf(to_mouse.length() / 160.0, 0.0, 1.0) * 2.0
	for ex: float in [55.0, 75.0]:
		var ec := Vector2(ex, 53.0 + bob)
		if _blink > 0.0:
			draw_line(ec + Vector2(-4, 0), ec + Vector2(4, 0), Color("#926870"), 2.0)
		else:
			draw_circle(ec, 4.4, Color.WHITE)
			draw_circle(ec + look, 2.4, RED)

	_fill_from(_base_nose, bob, _fill3, _close3)
	_outlined_buf(_fill3, _close3, Color.WHITE, Color.WHITE, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
