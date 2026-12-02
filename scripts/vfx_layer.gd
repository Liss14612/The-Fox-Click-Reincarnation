class_name VfxLayer
extends CanvasLayer

var canvas: Control
var particles: Array[Dictionary] = []
var ring_bursts: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var active_glitches: Array[Dictionary] = []
var bg_bits: Array[Dictionary] = []
var glitch_style: StyleBoxFlat
var time_acc: float = 0.0
var _reduce_noise: bool = false
var _noise_cb: Callable
var _vignette_tex: GradientTexture2D

func _ready() -> void:
	layer = 5
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_canvas_draw)
	add_child(canvas)

	glitch_style = FoxTheme.button_style(FoxTheme.SURFACE_ELEVATED, FoxTheme.RED, 2, 12, 8, 8, 6)
	_vignette_tex = _build_vignette_texture()

	for _i in range(42):
		bg_bits.append({
			"nx": randf(),
			"ny": randf(),
			"vy": randf_range(0.02, 0.065),
			"size": randf_range(2.0, 3.6)
		})

	_on_reduce_noise_changed(FoxSettings.reduce_noise)
	_noise_cb = Callable(self, "_on_reduce_noise_changed")
	if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.connect(_noise_cb)

func _exit_tree() -> void:
	if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.disconnect(_noise_cb)

func _build_vignette_texture() -> GradientTexture2D:
	var g := Gradient.new()
	var edge := Color("#040102")
	g.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	g.colors = PackedColorArray([
		Color(0.02, 0.0, 0.01, 0.0),
		Color(edge.r, edge.g, edge.b, 0.14),
		Color(edge.r, edge.g, edge.b, 0.52)
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 256
	tex.height = 256
	return tex

func _on_reduce_noise_changed(enabled: bool) -> void:
	_reduce_noise = enabled
	if enabled:
		particles.clear()
		for g: Dictionary in active_glitches:
			var btn: Button = g["btn"]
			if is_instance_valid(btn):
				btn.position = Vector2(g["base_pos"])
				btn.modulate.a = 1.0
	if is_instance_valid(canvas):
		canvas.queue_redraw()

func spawn_floating_text(pos: Vector2, txt: String, color: Color = FoxTheme.RED, scale_mult: float = 1.0) -> void:
	var spread_x: float = 0.0 if _reduce_noise else randf_range(-18.0, 18.0)
	var vx: float = 0.0 if _reduce_noise else randf_range(-14.0, 14.0)
	floating_texts.append({
		"pos": pos + Vector2(spread_x, -12.0),
		"vel": Vector2(vx, -78.0),
		"text": txt,
		"color": color,
		"life": 0.92,
		"max_life": 0.92,
		"scale": scale_mult
	})

func spawn_purchase_burst(pos: Vector2, label_txt: String, is_major: bool = false) -> void:
	var col := FoxTheme.AMBER if is_major else FoxTheme.RED
	ring_bursts.append({
		"pos": pos,
		"size": Vector2(24.0, 16.0),
		"target": Vector2(180.0, 56.0) if is_major else Vector2(120.0, 42.0),
		"alpha": 0.65 if _reduce_noise else 0.92,
		"color": col
	})
	if not _reduce_noise:
		for _i in range(14 if is_major else 8):
			var ang := randf() * TAU
			var spd := randf_range(70.0, 200.0)
			particles.append({
				"pos": pos,
				"vel": Vector2.from_angle(ang) * spd,
				"life": randf_range(0.30, 0.56),
				"max_life": 0.56,
				"size": randf_range(2.8, 5.0),
				"color": col if randf() > 0.35 else FoxTheme.TEXT
			})
	spawn_floating_text(pos + Vector2(0.0, -14.0), label_txt, col, 1.05 if is_major else 0.95)

func spawn_glitch_artifact(life_sec: float = 8.0) -> void:
	var vp := canvas.get_viewport_rect().size
	var btn := Button.new()
	btn.text = "⸸ ERR\n146"
	btn.custom_minimum_size = Vector2(76, 76)
	btn.position = Vector2(
		randf_range(90.0, maxf(160.0, vp.x - 180.0)),
		randf_range(110.0, maxf(190.0, vp.y - 140.0))
	)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", glitch_style)
	btn.add_theme_stylebox_override("hover", glitch_style)
	btn.add_theme_color_override("font_color", FoxTheme.RED)
	btn.add_theme_font_size_override("font_size", 14)
	add_child(btn)

	var entry := { "btn": btn, "life": life_sec, "base_pos": btn.position }
	active_glitches.append(entry)

	btn.pressed.connect(func() -> void:
		if entry in active_glitches:
			active_glitches.erase(entry)
			var gpos := btn.position + btn.size * 0.5
			btn.queue_free()
			var bonus: BigNum = GameState.catch_glitch()
			var bmult: float = Economy.buff_mult(GameState)
			var bstr: String = "%d" % int(round(bmult)) if is_equal_approx(bmult, round(bmult)) else "%.1f" % bmult
			spawn_purchase_burst(gpos, "БУФЕР ×%s! +%s" % [bstr, bonus.format_ru()], true)
	)

func clear_glitches() -> void:
	for g: Dictionary in active_glitches:
		if is_instance_valid(g["btn"]):
			g["btn"].queue_free()
	active_glitches.clear()

func _process(delta: float) -> void:
	time_acc += delta

	if not _reduce_noise:
		for b: Dictionary in bg_bits:
			b["ny"] = fmod(float(b["ny"]) + float(b["vy"]) * delta, 1.0)

	var i := particles.size() - 1
	while i >= 0:
		var p: Dictionary = particles[i]
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
		p["vel"] = Vector2(p["vel"]) * 0.91
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles[i] = particles[particles.size() - 1]
			particles.pop_back()
		i -= 1

	i = ring_bursts.size() - 1
	while i >= 0:
		var rb: Dictionary = ring_bursts[i]
		rb["size"] = Vector2(rb["size"]).lerp(Vector2(rb["target"]), minf(1.0, delta * 9.0))
		rb["alpha"] = float(rb["alpha"]) - delta * 2.2
		if float(rb["alpha"]) <= 0.0:
			ring_bursts[i] = ring_bursts[ring_bursts.size() - 1]
			ring_bursts.pop_back()
		i -= 1

	i = floating_texts.size() - 1
	while i >= 0:
		var ft: Dictionary = floating_texts[i]
		var vel: Vector2 = Vector2(ft["vel"])
		ft["pos"] = Vector2(ft["pos"]) + vel * delta
		ft["vel"] = vel * 0.95
		ft["life"] = float(ft["life"]) - delta
		if float(ft["life"]) <= 0.0:
			floating_texts[i] = floating_texts[floating_texts.size() - 1]
			floating_texts.pop_back()
		i -= 1

	i = active_glitches.size() - 1
	while i >= 0:
		var g: Dictionary = active_glitches[i]
		g["life"] = float(g["life"]) - delta
		var btn: Button = g["btn"]
		if is_instance_valid(btn):
			if _reduce_noise:
				btn.position = Vector2(g["base_pos"])
				btn.modulate.a = 1.0
			else:
				btn.position = Vector2(g["base_pos"]) + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
				btn.modulate.a = clampf(float(g["life"]) / 1.5, 0.35, 1.0)
		if float(g["life"]) <= 0.0:
			active_glitches.remove_at(i)
			if is_instance_valid(btn):
				btn.queue_free()
			GameState.miss_glitch()
		i -= 1

	if not _reduce_noise or not particles.is_empty() or not ring_bursts.is_empty() or not floating_texts.is_empty():
		canvas.queue_redraw()

func _on_canvas_draw() -> void:
	var vp := canvas.get_viewport_rect().size
	var ph: int = Economy.phase_of(GameState)
	var tier: int = Economy.tier_of(ph)

	# 0. Мягкая тёмно-кровавая виньетка по краям экрана (остаётся насыщенной и при reduce_noise)
	if _vignette_tex != null:
		canvas.draw_texture_rect(_vignette_tex, Rect2(Vector2.ZERO, vp), false)

	# 1. Динамический оккультный фон по тирам 1..4 (отключено движение/мерцание при reduce_noise)
	if not _reduce_noise:
		if tier == 1:
			for b: Dictionary in bg_bits:
				var sz := float(b["size"])
				canvas.draw_rect(Rect2(float(b["nx"]) * vp.x, float(b["ny"]) * vp.y, sz, sz), Color(0.95, 0.14, 0.22, 0.20), true)
		elif tier == 2:
			for k in range(12):
				var p1 := Vector2(vp.x * (0.1 + float(k % 4) * 0.26) + sin(time_acc + k) * 24.0, vp.y * (0.18 + (float(k) / 4.0) * 0.32))
				canvas.draw_rect(Rect2(p1 - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(1.0, 0.14, 0.22, 0.26), true)
				if k < 11:
					var p2 := Vector2(vp.x * (0.1 + float((k + 1) % 4) * 0.26), vp.y * (0.18 + (float(k + 1) / 4.0) * 0.32))
					canvas.draw_line(p1, p2, Color(1.0, 0.14, 0.22, 0.11), 1.2)
		elif tier == 3:
			var center := vp * 0.5
			var r := minf(vp.x, vp.y) * 0.42
			canvas.draw_arc(center, r, 0.0, TAU, 64, Color(1.0, 0.14, 0.22, 0.14), 2.0, true)
			var tri := PackedVector2Array()
			tri.resize(4)
			for k in range(3):
				var a := time_acc * 0.15 + PI * 0.5 + float(k) * (TAU / 3.0)
				tri[k] = center + Vector2.from_angle(a) * r
			tri[3] = tri[0]
			canvas.draw_polyline(tri, Color(1.0, 0.14, 0.22, 0.14), 1.8, true)
		else:
			var center := vp * 0.5
			for r_idx in range(4):
				var rad := fmod(time_acc * 40.0 + float(r_idx) * 110.0, 440.0) + 40.0
				var a := clampf(0.22 * (1.0 - rad / 480.0), 0.0, 0.22)
				canvas.draw_arc(center, rad, 0.0, TAU, 64, Color(1.0, 0.14, 0.22, a), 2.0, true)

	# 2. Импульсы покупок
	for rb: Dictionary in ring_bursts:
		var col: Color = rb["color"]
		col.a = clampf(float(rb["alpha"]), 0.0, 1.0)
		var sz: Vector2 = rb["size"]
		canvas.draw_rect(Rect2(Vector2(rb["pos"]) - sz * 0.5, sz), col, false, 2.2)

	# 3. Частицы
	for p: Dictionary in particles:
		var col: Color = p["color"]
		col.a = clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var sz := float(p["size"])
		canvas.draw_rect(Rect2(Vector2(p["pos"]) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col, true)

	# 4. Всплывающий текст
	var font: Font = FoxTheme.get_mono_font()
	for ft: Dictionary in floating_texts:
		var t_ratio: float = clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
		var col: Color = ft["color"]
		col.a = smoothstep(0.0, 0.35, t_ratio)
		var pop: float = 1.0 + (0.14 * sin((1.0 - t_ratio) * PI) if not _reduce_noise else 0.0)
		var fsize := int(17.0 * float(ft["scale"]) * pop)
		var pos: Vector2 = ft["pos"]
		canvas.draw_string(font, pos + Vector2(1.5, 1.5), str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, Color(0.0, 0.0, 0.0, col.a * 0.92))
		canvas.draw_string(font, pos, str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col)
