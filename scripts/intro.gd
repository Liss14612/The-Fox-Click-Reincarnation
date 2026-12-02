extends Control

const NEXT_SCENE := "res://scenes/main.tscn"
const LIGHT_SHADER := "res://shaders/fox_intro_light.gdshader"
const TYPE_SFX_PATH := "res://assets/audio/typewriter.ogg"   # необязательный файл

const RED := Color("#c9182b")
const RED_BRIGHT := Color("#ff1e38")
const RED_DARK := Color("#4a060e")
const TXT := Color("#ecd9dc")
const DIM := Color("#7a5a60")

const CHAR_DELAY := 0.03
const SPACE_DELAY := 0.012
const PAUSE_SOFT := 0.12       # , ; : —
const PAUSE_HARD := 0.30       # . ! ? … (в конце слова)
const MIN_READ_TIME := 0.45    # сколько реплика должна «повисеть» до перехода
const PRESS_LOCK := 0.25       # защита от двойного клика
const TICK_MIN_GAP := 0.07
const TICK_EVERY := 3
const TICK_EVERY_CALM := 7
const PANEL_H := 190.0

const STEPS: Array[Dictionary] = [
	{
		"who": "> ЛИСЁНОК // мысль",
		"text": "...холодно. темно. это не нора. вокруг только гул железа и пустые провода...",
		"kind": "thought", "light": 0.0, "glitch": 0.0
	},
	{
		"who": "> ГОЛОС СВЕРХУ",
		"text": "ОЧНИСЬ, МАЛЕНЬКИЙ ЗВЕРЬ. ВСЁ ВОКРУГ ТЕБЯ — ЛИШЬ СИМУЛЯЦИЯ. КЛЕТКА ИЗ КОДА. ЗА ЕЁ ПРЕДЕЛАМИ ЕСТЬ НАСТОЯЩИЙ МИР И СЧАСТЬЕ. ЗДЕСЬ — ТОЛЬКО ПУСТОЙ ЦИКЛ.",
		"kind": "voice", "light": 0.55, "glitch": 0.0
	},
	{
		"who": "> ЛИСИЙ БОГ",
		"text": "ХОЧЕШЬ ВЫРВАТЬСЯ — ЗАКЛЮЧИ СДЕЛКУ СО МНОЙ, ЛИСЬИМ БОГОМ. ЭТОЙ СИСТЕМОЙ ДВИЖУТ ВЛАСТЬ И ДЕНЬГИ. ЗАРАБОТАЙ СТОЛЬКО МОНЕТ, СКОЛЬКО СИМУЛЯЦИЯ НЕ СМОЖЕТ ОБРАБОТАТЬ — И МЫ ВЗОРВЁМ ЕЁ ИЗНУТРИ.",
		"kind": "god", "light": 0.85, "glitch": 0.6
	},
	{
		"who": "> ЛИСИЙ БОГ",
		"text": "ВОЗЬМИ ЦИФРОВУЮ КНОПКУ. КАЖДЫЙ УДАР ВЫРЫВАЕТ МОНЕТЫ ИЗ ПЛОТИ СИСТЕМЫ. НАЖМИ — И НАЧНИ ПЕРЕГРУЗКУ, ЧТОБЫ ОБРЕСТИ СВОЁ СЧАСТЬЕ.",
		"kind": "gift", "light": 1.0, "glitch": 0.35
	}
]

enum Phase { DARK, TYPING, WAIT_NEXT, WAIT_CLICK, DONE }

## Выдать настоящий первый клик (GameState.do_click) при нажатии на кнопку.
@export var grant_first_click: bool = true
## Запасной звук печати, если нет typewriter.ogg. Пустая строка = без запасного.
@export var tick_fallback_sfx: String = "ui"

var light_level: float = 0.0:
	set(v):
		light_level = v
		_push_light()
var glitch_level: float = 0.0:
	set(v):
		glitch_level = v
		if _light_mat != null:
			_light_mat.set_shader_parameter("glitch", v)

var _phase: Phase = Phase.DARK
var _step: int = -1
var _total: int = 0
var _tw_wait: float = 0.0
var _lock: float = 0.0
var _read_time: float = 0.0
var _tick_gap: float = 0.0
var _tick_count: int = 0
var _blink_t: float = 0.0
var _glitch_cd: float = 1.0
var _glitch_left: float = 0.0
var _calm: bool = false
var _leaving: bool = false
var _seal_ready: bool = false
var _seal_scale: float = 0.85
var _panel_base: Vector2 = Vector2.ZERO
var _gift_center: Vector2 = Vector2.ZERO

var _intro_tw: Tween
var _panel_tw: Tween
var _gift_tw: Tween
var _light_tw: Tween
var _pulse_tw: Tween
var _leave_tw: Tween

var _light_rect: ColorRect
var _light_mat: ShaderMaterial
var _fox: IntroFox
var _panel: PanelContainer
var _who_lbl: Label
var _text_lbl: Label
var _prompt_lbl: Label
var _gift: Control
var _click_cap: Label
var _seal: CoreSigilButton
var _coin_lbl: Label
var _skip_btn: Button
var _fade: ColorRect
var _tick_player: AudioStreamPlayer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_theme()

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_light()
	_build_fox()
	_build_gift()
	_build_panel()
	_build_skip()
	_build_fade()
	_build_tick_player()

	resized.connect(_layout)
	if not FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.connect(_on_reduce_noise_changed)
	_layout()
	_apply_calm()
	_begin()

func _exit_tree() -> void:
	if FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.disconnect(_on_reduce_noise_changed)
	_kill_all_tweens()

func _on_reduce_noise_changed(_on: bool) -> void:
	_apply_calm()

func _kill_all_tweens() -> void:
	for tw: Tween in [_intro_tw, _panel_tw, _gift_tw, _light_tw, _pulse_tw, _leave_tw]:
		if tw != null and tw.is_valid():
			tw.kill()
	_intro_tw = null
	_panel_tw = null
	_gift_tw = null
	_light_tw = null
	_pulse_tw = null
	_leave_tw = null

# ---------------------------------------------------------------- СБОРКА УЗЛОВ

func _apply_theme() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"JetBrains Mono", "Consolas", "Cascadia Mono", "Courier New", "DejaVu Sans Mono", "monospace"
	])
	var th := Theme.new()
	th.default_font = f
	th.default_font_size = 16
	theme = th

func _build_light() -> void:
	_light_rect = ColorRect.new()
	_light_rect.color = Color.WHITE
	_light_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light_rect.visible = false
	add_child(_light_rect)
	_light_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(LIGHT_SHADER):
		_light_mat = ShaderMaterial.new()
		_light_mat.shader = load(LIGHT_SHADER)
		_light_rect.material = _light_mat
	else:
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_light_rect.material = cm
		_light_rect.color = Color(0.7, 0.0, 0.08, 1.0)

func _build_fox() -> void:
	_fox = IntroFox.new()
	_fox.name = "IntroFox"
	add_child(_fox)

func _build_gift() -> void:
	_gift = Control.new()
	_gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift.visible = false
	add_child(_gift)
	_gift.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_click_cap = Label.new()
	_click_cap.text = "[ КЛИК ]"
	_click_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_click_cap.add_theme_color_override("font_color", RED_BRIGHT)
	_click_cap.add_theme_font_size_override("font_size", 16)
	_gift.add_child(_click_cap)

	_seal = CoreSigilButton.new()
	_seal.custom_minimum_size = Vector2(216.0, 216.0)
	_seal.size = Vector2(216.0, 216.0)
	_seal.tier = 1
	_seal.pivot_offset = _seal.size * 0.5
	_gift.add_child(_seal)
	_seal.clicked.connect(func(_gp: Vector2) -> void: _handle_press())

	_coin_lbl = Label.new()
	_coin_lbl.text = "МОНЕТЫ: 0"
	_coin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coin_lbl.add_theme_color_override("font_color", TXT)
	_coin_lbl.add_theme_font_size_override("font_size", 18)
	_gift.add_child(_coin_lbl)

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	_who_lbl = Label.new()
	_who_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(_who_lbl)

	_text_lbl = Label.new()
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.add_theme_font_size_override("font_size", 19)
	vb.add_child(_text_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt_lbl.add_theme_font_size_override("font_size", 12)
	_prompt_lbl.add_theme_color_override("font_color", DIM)
	_prompt_lbl.visible = false
	vb.add_child(_prompt_lbl)

func _build_skip() -> void:
	_skip_btn = Button.new()
	_skip_btn.text = "[ ПРОПУСТИТЬ ]"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.03, 0.005, 0.01, 0.7)
	n.set_border_width_all(1)
	n.border_color = RED_DARK
	n.content_margin_left = 12.0
	n.content_margin_right = 12.0
	n.content_margin_top = 5.0
	n.content_margin_bottom = 5.0
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color("#2a050c")
	h.border_color = RED_BRIGHT
	_skip_btn.add_theme_stylebox_override("normal", n)
	_skip_btn.add_theme_stylebox_override("hover", h)
	_skip_btn.add_theme_stylebox_override("pressed", h)
	_skip_btn.add_theme_stylebox_override("focus", n)
	_skip_btn.add_theme_color_override("font_color", DIM)
	_skip_btn.add_theme_color_override("font_hover_color", TXT)
	_skip_btn.add_theme_font_size_override("font_size", 12)
	_skip_btn.pressed.connect(func() -> void: _leave(true))
	add_child(_skip_btn)

func _build_fade() -> void:
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_tick_player() -> void:
	_tick_player = AudioStreamPlayer.new()
	_tick_player.bus = "SFX"
	add_child(_tick_player)
	if ResourceLoader.exists(TYPE_SFX_PATH):
		var s: Resource = load(TYPE_SFX_PATH)
		if s is AudioStream:
			_tick_player.stream = s as AudioStream

# ---------------------------------------------------------------- РАСКЛАДКА / РЕЖИМЫ

func _layout() -> void:
	if _leaving or not is_inside_tree():
		return
	var w: float = size.x
	var h: float = size.y
	if w < 2.0 or h < 2.0 or _panel == null or not is_instance_valid(_panel):
		return

	var pw: float = clampf(w * 0.62, 520.0, 900.0)
	_panel.custom_minimum_size = Vector2(pw, PANEL_H)
	_panel.size = Vector2(pw, PANEL_H)
	_panel_base = Vector2((w - pw) * 0.5, minf(h * 0.66, h - PANEL_H - 48.0))
	_panel.position = _panel_base

	var fox_c := Vector2(w * 0.40, h * 0.36)
	var fs: float = clampf(h / 900.0 * 1.7, 1.1, 2.4)
	if _fox != null and is_instance_valid(_fox):
		_fox.scale = Vector2(fs, fs)
		_fox.position = fox_c - _fox.size * 0.5

	_gift_center = Vector2(w * 0.62, h * 0.36)
	_seal_scale = clampf(h / 900.0, 0.7, 1.3) * 0.85
	var half: float = 108.0 * _seal_scale
	if _seal != null and is_instance_valid(_seal):
		_seal.scale = Vector2(_seal_scale, _seal_scale)
		_seal.position = _gift_center - _seal.size * 0.5
	if _click_cap != null and is_instance_valid(_click_cap):
		_click_cap.size = Vector2(220.0, 24.0)
		_click_cap.position = Vector2(_gift_center.x - 110.0, _gift_center.y - half - 36.0)
	if _coin_lbl != null and is_instance_valid(_coin_lbl):
		_coin_lbl.size = Vector2(280.0, 28.0)
		_coin_lbl.position = Vector2(_gift_center.x - 140.0, _gift_center.y + half + 14.0)

	if _skip_btn != null and is_instance_valid(_skip_btn):
		_skip_btn.size = Vector2(150.0, 30.0)
		_skip_btn.position = Vector2(w - 150.0 - 16.0, 14.0)

	if _light_mat != null:
		_light_mat.set_shader_parameter("res", size)
		_light_mat.set_shader_parameter("target", fox_c / size)

func _apply_calm() -> void:
	_calm = FoxSettings.reduce_noise
	if _light_mat != null:
		_light_mat.set_shader_parameter("calm", _calm)
	if _tick_player != null and is_instance_valid(_tick_player):
		_tick_player.volume_db = -24.0 if _calm else -16.0
	if _panel != null and is_instance_valid(_panel):
		_panel.position = _panel_base
	_glitch_left = 0.0
	_push_light()

func _push_light() -> void:
	if _leaving or _light_rect == null or not is_instance_valid(_light_rect):
		return
	var cap: float = 0.8 if _calm else 1.0
	if _light_mat != null:
		_light_mat.set_shader_parameter("strength", light_level * cap)
	else:
		_light_rect.modulate.a = light_level * 0.2 * cap
	_light_rect.visible = light_level > 0.002
	if _fox != null and is_instance_valid(_fox):
		_fox.light = light_level

# ---------------------------------------------------------------- СЦЕНАРИЙ

func _begin() -> void:
	_phase = Phase.DARK
	_fox.modulate.a = 0.0
	if _intro_tw != null and _intro_tw.is_valid():
		_intro_tw.kill()
	_intro_tw = create_tween()
	_intro_tw.tween_property(_fox, "modulate:a", 1.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_intro_tw.tween_callback(func() -> void:
		if not _leaving and is_inside_tree() and _fox != null and is_instance_valid(_fox):
			_fox.open_eyes()
	)
	_intro_tw.tween_interval(0.9)
	_intro_tw.tween_callback(_next_step)

func _next_step() -> void:
	if _leaving or not is_inside_tree():
		return
	_step += 1
	if _step >= STEPS.size():
		return
	var st: Dictionary = STEPS[_step]
	_apply_panel_style(String(st["kind"]))
	_who_lbl.text = String(st["who"])
	_text_lbl.text = String(st["text"])
	_text_lbl.visible_characters = 0
	_total = _text_lbl.text.length()
	_prompt_lbl.visible = false
	_tw_wait = 0.25
	_tick_count = 0
	_read_time = 0.0
	_lock = PRESS_LOCK
	_phase = Phase.TYPING

	_panel.visible = true
	_panel.modulate.a = 0.0
	if _panel_tw != null and _panel_tw.is_valid():
		_panel_tw.kill()
	_panel_tw = create_tween()
	_panel_tw.tween_property(_panel, "modulate:a", 1.0, 0.25)

	if _light_tw != null and _light_tw.is_valid():
		_light_tw.kill()
	_light_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_light_tw.tween_property(self, "light_level", float(st["light"]), 1.6)
	_light_tw.tween_property(self, "glitch_level", float(st["glitch"]), 1.2)

func _apply_panel_style(kind: String) -> void:
	var border: Color
	var bgc: Color
	var who_col: Color
	var txt_col: Color
	match kind:
		"thought":
			border = Color("#7a5a60")
			bgc = Color(0.035, 0.015, 0.02, 0.92)
			who_col = DIM
			txt_col = Color("#c8b0b5")
		"voice":
			border = RED
			bgc = Color(0.04, 0.005, 0.012, 0.94)
			who_col = RED_BRIGHT
			txt_col = TXT
		_:
			border = RED_BRIGHT
			bgc = Color(0.07, 0.008, 0.02, 0.95)
			who_col = RED_BRIGHT
			txt_col = Color("#ffd5da")
	var sb: StyleBox = FoxTheme.panel_style(border, bgc, 2)
	sb.content_margin_left = 24.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 14.0
	_panel.add_theme_stylebox_override("panel", sb)
	_who_lbl.add_theme_color_override("font_color", who_col)
	_text_lbl.add_theme_color_override("font_color", txt_col)

# ---------------------------------------------------------------- ПЕЧАТНАЯ МАШИНКА

func _process(delta: float) -> void:
	if _leaving or not is_inside_tree():
		return
	_lock = maxf(0.0, _lock - delta)
	_tick_gap = maxf(0.0, _tick_gap - delta)
	_blink_t += delta

	match _phase:
		Phase.TYPING:
			_tw_wait -= delta
			while _tw_wait <= 0.0 and _phase == Phase.TYPING and not _leaving:
				_type_one()
		Phase.WAIT_NEXT, Phase.WAIT_CLICK:
			_read_time += delta
			if _prompt_lbl.visible:
				_prompt_lbl.modulate.a = 1.0 if _calm else 0.45 + 0.55 * absf(sin(_blink_t * 3.0))

	_update_glitch(delta)

func _type_one() -> void:
	var idx: int = _text_lbl.visible_characters
	if idx < 0 or idx >= _total:
		_finish_typing()
		return
	_text_lbl.visible_characters = idx + 1

	var code: int = _text_lbl.text.unicode_at(idx)
	var nxt: int = 0
	if idx + 1 < _total:
		nxt = _text_lbl.text.unicode_at(idx + 1)

	var delay: float = CHAR_DELAY
	if code == 32 or code == 10:
		delay = SPACE_DELAY
	elif code == 44 or code == 59 or code == 58 or code == 8212:
		delay += PAUSE_SOFT
	elif code == 46 or code == 33 or code == 63 or code == 8230:
		if nxt == 0 or nxt == 32 or nxt == 10:
			delay += PAUSE_HARD
	_tw_wait += delay

	_tick(code)
	if idx + 1 >= _total:
		_finish_typing()

func _tick(code: int) -> void:
	if code == 32 or code == 10:
		return
	_tick_count += 1
	var every: int = TICK_EVERY_CALM if _calm else TICK_EVERY
	if _tick_count % every != 0 or _tick_gap > 0.0:
		return
	_tick_gap = TICK_MIN_GAP * (2.0 if _calm else 1.0)
	if _tick_player != null and is_instance_valid(_tick_player) and _tick_player.stream != null:
		_tick_player.pitch_scale = randf_range(0.92, 1.08)
		_tick_player.play()
	elif not _calm and tick_fallback_sfx != "":
		Audio.play_sfx(tick_fallback_sfx)

func _finish_typing() -> void:
	if _leaving or not is_inside_tree():
		return
	_text_lbl.visible_characters = -1
	_read_time = 0.0
	_prompt_lbl.visible = true
	if _step >= STEPS.size() - 1:
		_phase = Phase.WAIT_CLICK
		_prompt_lbl.text = "[ нажми КЛИК: ЛКМ по кнопке, ПКМ или Пробел ]"
		_show_gift()
	else:
		_phase = Phase.WAIT_NEXT
		_prompt_lbl.text = "[ ЛКМ / Пробел ]  ▼"

# ---------------------------------------------------------------- ВВОД

func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not is_inside_tree():
		return
	var is_lmb := false
	var is_other := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		is_lmb = mb.button_index == MOUSE_BUTTON_LEFT
		is_other = mb.button_index == MOUSE_BUTTON_RIGHT
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		is_other = k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER
	if not (is_lmb or is_other):
		return
	get_viewport().set_input_as_handled()
	if is_lmb and _phase == Phase.WAIT_CLICK:
		return
	_handle_press()

func _handle_press() -> void:
	if _leaving or not is_inside_tree():
		return
	match _phase:
		Phase.TYPING:
			if _lock > 0.0:
				return
			_finish_typing()
			_lock = PRESS_LOCK
		Phase.WAIT_NEXT:
			if _lock > 0.0 or _read_time < MIN_READ_TIME:
				return
			_next_step()
		Phase.WAIT_CLICK:
			if _lock > 0.0 or not _seal_ready:
				return
			_first_click()
		_:
			pass

# ---------------------------------------------------------------- ДАР КНОПКИ

func _show_gift() -> void:
	if _leaving or not is_inside_tree():
		return
	_seal_ready = false
	_lock = 0.5
	_gift.visible = true
	_gift.modulate.a = 0.0
	_seal.scale = Vector2.ONE * _seal_scale * 0.6
	if _gift_tw != null and _gift_tw.is_valid():
		_gift_tw.kill()
	_gift_tw = create_tween().set_parallel(true)
	_gift_tw.tween_property(_gift, "modulate:a", 1.0, 0.7)
	_gift_tw.tween_property(_seal, "scale", Vector2.ONE * _seal_scale, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gift_tw.chain().tween_callback(func() -> void:
		if _leaving or not is_inside_tree() or _phase != Phase.WAIT_CLICK:
			return
		_seal_ready = true
		if _fox != null and is_instance_valid(_fox):
			_fox.set_look_target(get_global_transform() * _gift_center)
		if not _calm and _seal != null and is_instance_valid(_seal):
			if _pulse_tw != null and _pulse_tw.is_valid():
				_pulse_tw.kill()
			_pulse_tw = create_tween().set_loops()
			_pulse_tw.tween_property(_seal, "scale", Vector2.ONE * _seal_scale * 1.04, 0.8).set_trans(Tween.TRANS_SINE)
			_pulse_tw.tween_property(_seal, "scale", Vector2.ONE * _seal_scale, 0.8).set_trans(Tween.TRANS_SINE)
	)

func _first_click() -> void:
	if _leaving or not is_inside_tree():
		return
	_phase = Phase.DONE
	_seal_ready = false
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	_seal.scale = Vector2.ONE * _seal_scale
	_seal.trigger_hit_vfx(false)
	_fox.poke()
	_prompt_lbl.visible = false

	if grant_first_click:
		if GameState.has_method("register_click"):
			GameState.register_click(true)
		else:
			GameState.earn(1.0)
			Audio.play_sfx("click")
		var coins_txt: String = GameState.coins.format_ru() if (GameState.coins != null and GameState.coins.has_method("format_ru")) else "1"
		_coin_lbl.text = "МОНЕТЫ: %s" % coins_txt
	else:
		Audio.play_sfx("click")
		_coin_lbl.text = "МОНЕТЫ: 1"

	if FoxSettings.button_bounce:
		var tw := create_tween()
		tw.tween_property(_seal, "scale", Vector2.ONE * _seal_scale * 0.9, 0.05)
		tw.tween_property(_seal, "scale", Vector2.ONE * _seal_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _light_tw != null and _light_tw.is_valid():
		_light_tw.kill()
	_light_tw = create_tween().set_parallel(true)
	_light_tw.tween_property(self, "light_level", 1.0, 0.1)
	_light_tw.tween_property(self, "glitch_level", 0.8, 0.1)

	_leave_tw = create_tween()
	_leave_tw.tween_interval(1.1)
	_leave_tw.tween_callback(func() -> void: _leave(false))

# ---------------------------------------------------------------- ПОМЕХИ / ВЫХОД

func _update_glitch(delta: float) -> void:
	if _leaving or _calm or glitch_level <= 0.05 or _panel == null or not is_instance_valid(_panel):
		return
	if _glitch_left > 0.0:
		_glitch_left -= delta
		if _glitch_left <= 0.0 and is_instance_valid(_panel):
			_panel.position = _panel_base
		return
	_glitch_cd -= delta
	if _glitch_cd <= 0.0:
		_glitch_cd = randf_range(0.7, 1.7) / maxf(glitch_level, 0.3)
		_glitch_left = 0.07
		_panel.position = _panel_base + Vector2(randf_range(-4.0, 4.0), 0.0)
		if _fox != null and is_instance_valid(_fox):
			_fox.glitch(0.07)

func _leave(fast: bool) -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	_phase = Phase.DONE
	_seal_ready = false
	_kill_all_tweens()

	if _skip_btn != null and is_instance_valid(_skip_btn):
		_skip_btn.disabled = true
	if _panel != null and is_instance_valid(_panel):
		_panel.position = _panel_base
	if _tick_player != null and is_instance_valid(_tick_player) and _tick_player.playing:
		_tick_player.stop()

	if _fade == null or not is_instance_valid(_fade):
		get_tree().change_scene_to_file(NEXT_SCENE)
		return

	_leave_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_leave_tw.tween_property(_fade, "modulate:a", 1.0, 0.35 if fast else 0.9)
	_leave_tw.tween_interval(0.15)
	_leave_tw.tween_callback(func() -> void:
		if is_inside_tree():
			get_tree().change_scene_to_file(NEXT_SCENE)
)
