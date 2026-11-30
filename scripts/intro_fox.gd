class_name IntroFox
extends Control

const RED := Color("#ff1e38")
const LINE_DIM := Color("#7a1020")
const FILL_TAIL := Color("#1e0408")
const FILL_BODY := Color("#180306")
const FILL_BODY_LIT := Color("#2a0509")
const FILL_PAW := Color("#240408")
const FILL_EAR := Color("#1a0205")
const FILL_HEAD := Color("#120103")

## Сила красного света 0..1 (ставит intro.gd).
var light: float = 0.0
## 0 = глаза закрыты, 1 = открыты.
var eye_open: float = 0.0
var has_look_target: bool = false
var look_target: Vector2 = Vector2.ZERO

var _t: float = 0.0
var _hop: float = 0.0
var _ear_l: float = 0.0
var _ear_r: float = 0.0
var _ear_cd: float = 1.6
var _blink: float = 0.0
var _blink_cd: float = 3.0
var _glitch_left: float = 0.0

var _tail := PackedVector2Array([Vector2(48, 100), Vector2(26, 112), Vector2(10, 132), Vector2(22, 136), Vector2(40, 116)])
var _body := PackedVector2Array([Vector2(46, 70), Vector2(84, 70), Vector2(92, 118), Vector2(40, 118)])
var _pts_ear_l := PackedVector2Array([Vector2(40, 20), Vector2(57, 38), Vector2(42, 52)])
var _pts_ear_r := PackedVector2Array([Vector2(90, 20), Vector2(73, 38), Vector2(88, 52)])
var _head := PackedVector2Array([Vector2(42, 52), Vector2(65, 76), Vector2(88, 52), Vector2(73, 38), Vector2(57, 38)])
var _nose := PackedVector2Array([Vector2(61, 63), Vector2(69, 63), Vector2(65, 68)])

func _ready() -> void:
	custom_minimum_size = Vector2(130.0, 140.0)
	size = Vector2(130.0, 140.0)
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- API

func open_eyes() -> void:
	create_tween().tween_property(self, "eye_open", 1.0, 0.8)

func poke() -> void:
	_hop = 1.0
	_ear_r = 0.35

func glitch(sec: float) -> void:
	_glitch_left = sec

func set_look_target(global_pt: Vector2) -> void:
	look_target = global_pt
	has_look_target = true

# ---------------------------------------------------------------- LOOP

func _process(delta: float) -> void:
	if modulate.a < 0.01 or not is_visible_in_tree():
		return
	_t += delta
	_hop = maxf(0.0, _hop - delta * 3.5)
	_ear_l = maxf(0.0, _ear_l - delta)
	_ear_r = maxf(0.0, _ear_r - delta)
	_glitch_left = maxf(0.0, _glitch_left - delta)
	_blink = maxf(0.0, _blink - delta)
	_blink_cd -= delta
	if _blink_cd <= 0.0:
		_blink = 0.12
		_blink_cd = randf_range(2.0, 5.0)
	# «прислушивается»: уши подёргиваются по очереди
	if eye_open > 0.9:
		_ear_cd -= delta
		if _ear_cd <= 0.0:
			_ear_cd = randf_range(1.2, 3.2)
			if randf() < 0.5:
				_ear_r = 0.3
			else:
				_ear_l = 0.3
	queue_redraw()

func _shape(pts: PackedVector2Array, fill: Color, line: Color, w: float) -> void:
	draw_colored_polygon(pts, fill)
	draw_polyline(pts, line, w, true)
	draw_line(pts[pts.size() - 1], pts[0], line, w, true)

func _draw() -> void:
	var calm: bool = FoxSettings.reduce_noise
	var lt: float = clampf(light, 0.0, 1.0)
	var bob: float = sin(_t * 2.2) * (0.8 if calm else 1.6) - sin(_hop * PI) * 16.0
	var sway: float = sin(_t * 1.5) * (2.0 if calm else 6.0)
	var droop: float = lt * 7.0
	var off := Vector2.ZERO
	if not calm:
		if lt > 0.8:
			off.x += randf_range(-1.2, 1.2)
		if _glitch_left > 0.0:
			off.x += randf_range(-4.0, 4.0)
	var line: Color = LINE_DIM.lerp(RED, clampf(lt * 1.3, 0.0, 1.0))
	var lw: float = 2.0 + lt * 0.6

	draw_set_transform(off + Vector2(0.0, bob), 0.0, Vector2.ONE)

	# хвост
	_tail[1] = Vector2(26.0 + sway * 0.4, 112.0)
	_tail[2] = Vector2(10.0 + sway, 132.0)
	_tail[3] = Vector2(22.0 + sway, 136.0)
	_shape(_tail, FILL_TAIL, line, lw)

	# туловище и лапки
	_shape(_body, FILL_BODY.lerp(FILL_BODY_LIT, lt), line, lw)
	draw_rect(Rect2(54.0, 104.0, 8.0, 16.0), FILL_PAW, true)
	draw_rect(Rect2(68.0, 104.0, 8.0, 16.0), FILL_PAW, true)

	# уши: опускаются от света, подёргиваются
	var tw_l := Vector2.ZERO
	var tw_r := Vector2.ZERO
	if _ear_l > 0.0:
		tw_l = Vector2(randf_range(-5.0, 5.0), randf_range(-6.0, 3.0))
	if _ear_r > 0.0:
		tw_r = Vector2(randf_range(-5.0, 5.0), randf_range(-6.0, 3.0))
	_pts_ear_l[0] = Vector2(40.0, 20.0 + droop) + tw_l
	_pts_ear_r[0] = Vector2(90.0, 20.0 + droop) + tw_r
	_shape(_pts_ear_l, FILL_EAR, line, lw)
	_shape(_pts_ear_r, FILL_EAR, line, lw)

	# морда
	_shape(_head, FILL_HEAD, line, lw)

	# глаза
	var open: float = clampf(eye_open, 0.0, 1.0)
	if open < 0.35 or _blink > 0.0:
		draw_line(Vector2(51.0, 53.0), Vector2(59.0, 54.0), Color("#926870"), 2.0)
		draw_line(Vector2(71.0, 54.0), Vector2(79.0, 53.0), Color("#926870"), 2.0)
	else:
		var head_g: Vector2 = get_global_transform() * Vector2(65.0, 53.0 + bob)
		var v: Vector2
		if has_look_target:
			v = look_target - head_g
		else:
			# при свете лисёнок поднимает взгляд вверх
			var mv: Vector2 = get_global_mouse_position() - head_g
			v = mv.lerp(Vector2(0.0, -140.0), clampf(lt * 1.5, 0.0, 1.0))
		var look: Vector2 = v.normalized() * clampf(v.length() / 140.0, 0.0, 1.0) * 1.9
		var r: float = lerpf(2.2, 4.0, (open - 0.35) / 0.65)
		for ex: float in [55.0, 75.0]:
			var ec := Vector2(ex, 53.0)
			draw_circle(ec, r, Color.WHITE)
			draw_circle(ec + look, r * 0.58, RED)
			if lt > 0.6 and not calm:
				draw_circle(ec + look, r * 1.6, Color(1.0, 0.1, 0.2, 0.12 * lt))

	# носик
	draw_colored_polygon(_nose, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)