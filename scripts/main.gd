extends Node2D

const SIGIL_TITLES: Array[String] = [
	"SIGIL LV.1 // РЖАВАЯ КНОПКА",
	"SIGIL LV.2 // ХИЩНЫЙ ТЕРМИНАЛ",
	"SIGIL LV.3 // РЕАКТОР КОДА 146",
	"SIGIL LV.4 // ЦИФРОВОЙ РАЗЛОМ"
]

const DRAWER_PANEL_W := 440.0
const HANDLE_W := 38.0
const TOTAL_DRAWER_W := DRAWER_PANEL_W + HANDLE_W
const CRT_SHADER_PATH := "res://shaders/fox_crt.gdshader"

const FALLBACK_DEALS: Array[Dictionary] = [
	{ "id": "greed", "name": "Сделка Жадности", "rew": "×3 к доходу на 6 мин.", "cur": "Все числа и цены заменены на ERR_0x00." },
	{ "id": "over",  "name": "Разгон Буфера",   "rew": "×4 к пассивному доходу на 4 мин.", "cur": "Экран переходит в жёсткий 1-битный ч/б режим." }
]

var sb_btn_normal: StyleBoxFlat
var sb_btn_hover: StyleBoxFlat
var sb_btn_pressed: StyleBoxFlat
var sb_btn_disabled: StyleBoxFlat
var sb_btn_active: StyleBoxFlat
var sb_btn_acid: StyleBoxFlat
var sb_bar_bg: StyleBoxFlat
var sb_bar_fill: StyleBoxFlat

var ui_root: VBoxContainer
var bg_rect: ColorRect
var vfx: VfxLayer
var crt_mat: ShaderMaterial
var sigil_btn: CoreSigilButton
var fox_pet: FoxPetActor
var core_arch: CoreArchitectureView

var left_drawer: HBoxContainer
var right_drawer: HBoxContainer
var left_pinned: bool = false
var right_pinned: bool = false
var left_open_t: float = 0.0
var right_open_t: float = 0.0
var left_grace: float = 0.0
var right_grace: float = 0.0

var coins_lbl: Label
var cps_lbl: Label
var phase_lbl: Label
var voice_lbl: Label
var sigil_lbl: Label
var combo_lbl: Label
var fx_lbl: Label
var phase_bar: ProgressBar
var ach_btn: Button
var menu_btn: Button
var pause_overlay: ColorRect
var tick_timer: Timer
var _autoclick_cd: float = 0.0
var sound_btn: Button
var mute_fox_btn: Button

var _typewriter_busy: bool = false
var _typewriter_full: String = ""
var _typewriter_pos: int = 0
var _typewriter_timer: Timer

var _last_phase: int = -1
var _core_sync_accum: float = 0.0

var shop_list: VBoxContainer
var shop_rows: Array[Dictionary] = []
var fake_row: Control = null
var fake_timer: float = 16.0

var ups_box: VBoxContainer
var amt_btns: Dictionary = {}

var deal_overlay: ColorRect
var deal_name_lbl: Label
var deal_rew_lbl: Label
var deal_cur_lbl: Label
var deal_bar: ProgressBar
var current_deal: Dictionary = {}
var deal_left: float = 0.0

var mut_overlay: ColorRect
var mut_cards_box: VBoxContainer

var logs_overlay: ColorRect
var logs_list_box: VBoxContainer
var logs_lore_lbl: Label

var debug_overlay: ColorRect

var recent_clicks: Array[float] = []
var shake_time: float = 0.0
var flash_red_val: float = 0.0

func _bg_color_for_phase(phase: int) -> Color:
	var max_p: int = maxi(1, GameData.PHASES.size() - 1)
	var t: float = clampf(float(phase - 1) / float(max_p), 0.0, 1.0)
	return Color("#030102").lerp(Color("#120206"), t)

func _can_afford_bn(cost: BigNum) -> bool:
	if cost == null:
		return true
	if GameState.coins == null:
		return false
	return GameState.coins.gte(cost)

func _ready() -> void:
	_init_shared_styles()
	_build_ui()
	_build_shader_and_vfx()
	_build_modals()
	_build_pause_overlay()

	GameState.state_changed.connect(_refresh_ui)
	GameState.phase_changed.connect(_on_phase_changed_to)
	GameState.reincarnated.connect(func(new_shards: int) -> void:
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_floating_text(get_viewport_rect().get_center(), "РЕИНКАРНАЦИЯ +%d" % new_shards, Color("#00e5ff"), 1.35)
	)
	GameState.voice_logged.connect(func(txt: String) -> void:
		_type_voice("> Fox OS: " + txt)
	)
	GameState.deal_requested.connect(_open_deal)
	GameState.glitch_spawn_requested.connect(func(cnt: int) -> void:
		if vfx != null and is_instance_valid(vfx):
			for _i: int in range(cnt):
				vfx.spawn_glitch_artifact()
	)
	GameState.screen_flash_requested.connect(func(intensity: float, shake: bool) -> void:
		flash_red_val = maxf(flash_red_val, intensity)
		if shake:
			shake_time = 0.32
	)

	Mutations.choices_offered.connect(_open_mutations_modal)
	Achievements.unlocked_new.connect(func(_id: int, path: String, _lore: String) -> void:
		_type_voice("> Fox OS: Файл расшифрован -> " + path)
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_floating_text(Vector2(800, 90), "UNLOCK: " + path, Color("#00e5ff"), 1.05)
	)

	tick_timer = Timer.new()
	tick_timer.wait_time = 0.1
	tick_timer.autostart = true
	tick_timer.timeout.connect(func() -> void:
		if is_inside_tree():
			GameState.step(0.1)
	)
	add_child(tick_timer)

	var save_timer := Timer.new()
	save_timer.wait_time = 5.0
	save_timer.autostart = true
	save_timer.timeout.connect(func() -> void:
		if is_inside_tree():
			GameState.save_game()
	)
	add_child(save_timer)

	_last_phase = Economy.phase_of(GameState)
	if bg_rect != null and is_instance_valid(bg_rect):
		bg_rect.color = _bg_color_for_phase(_last_phase)
	if fox_pet != null and is_instance_valid(fox_pet):
		fox_pet.evolve(Economy.tier_of(_last_phase))

	_type_voice("> Fox OS: Заработай. Возвысься. Стань мной.")
	_refresh_ui()

func _exit_tree() -> void:
	if vfx != null and is_instance_valid(vfx):
		vfx.clear_glitches()

func _input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12:
			debug_overlay.visible = not debug_overlay.visible
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if pause_overlay.visible:
				_set_paused(false)
			elif debug_overlay.visible or logs_overlay.visible:
				debug_overlay.visible = false
				logs_overlay.visible = false
			else:
				_set_paused(true)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	var cur_ph: int = Economy.phase_of(GameState)
	if cur_ph != _last_phase:
		_on_phase_changed(_last_phase, cur_ph)
		_last_phase = cur_ph

	_core_sync_accum += delta
	if _core_sync_accum >= 0.12:
		_core_sync_accum = 0.0
		_sync_core_architecture()

	var now: float = Time.get_unix_time_from_system()
	while not recent_clicks.is_empty() and now - recent_clicks[0] > 1.0:
		recent_clicks.pop_front()
	combo_lbl.text = "РИТМ: %d КЛ/С" % recent_clicks.size()
	combo_lbl.add_theme_color_override("font_color", Color("#39ff88") if recent_clicks.size() >= 4 else Color("#926870"))

	_update_drawers(delta)

	if FoxSettings.autoclick_hold and sigil_btn.is_pressed and not pause_overlay.visible:
		_autoclick_cd -= delta
		if _autoclick_cd <= 0.0:
			_autoclick_cd = 0.12
			sigil_btn.clicked.emit(sigil_btn.get_global_rect().get_center())
	else:
		_autoclick_cd = 0.0

	if shake_time > 0.0:
		shake_time -= delta
		var shk: float = FoxSettings.shake_mult() * 2.0
		ui_root.position = Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0)) * shk
	else:
		ui_root.position = Vector2.ZERO

	var jitter_active: bool = cur_ph >= 3 or Mutations.has_glitch("ui_jitter")
	for r: Dictionary in shop_rows:
		var btn: Button = r["btn"]
		if btn.has_meta("dodging"):
			continue
		if jitter_active:
			var jit: float = randf_range(-1.8, 1.8)
			btn.offset_left = jit
			btn.offset_right = jit
		elif not is_zero_approx(btn.offset_left) or not is_zero_approx(btn.offset_right):
			btn.offset_left = 0.0
			btn.offset_right = 0.0

	coins_lbl.modulate.a = (0.76 + 0.24 * sin(now * 16.0)) if (cur_ph >= 6 or Mutations.has_glitch("echo")) else 1.0
	_tick_fake_button(delta, cur_ph)

	if deal_overlay.visible:
		deal_left -= delta
		deal_bar.value = clampf(deal_left / 30.0, 0.0, 1.0)
		if deal_left <= 0.0:
			deal_overlay.visible = false
			_type_voice("> Fox OS: Ты молчал. Я записал это как отказ.")

	flash_red_val = maxf(0.0, flash_red_val - delta * 1.4)
	if crt_mat:
		var ph_f: float = float(cur_ph) / float(maxi(1, GameData.PHASES.size()))
		var aber: float = 0.0002 + ph_f * 0.001 + (0.001 if Mutations.has_glitch("chroma") else 0.0)
		var tear: float = 0.005 if (cur_ph >= 12 or Mutations.has_glitch("tear")) else 0.0
		crt_mat.set_shader_parameter("aberration", aber)
		crt_mat.set_shader_parameter("tear_strength", tear)
		crt_mat.set_shader_parameter("bw_mode", 1.0 if float(GameState.fx.get("over", 0.0)) > 0.0 else 0.0)
		crt_mat.set_shader_parameter("flash_red", flash_red_val * 0.5)

func _on_phase_changed_to(new_ph: int) -> void:
	var prev_ph: int = _last_phase if _last_phase > 0 else 1
	_on_phase_changed(prev_ph, new_ph)
	_last_phase = new_ph

func _on_phase_changed(old_ph: int, new_ph: int) -> void:
	var old_tier: int = Economy.tier_of(old_ph) if old_ph > 0 else 1
	var new_tier: int = Economy.tier_of(new_ph)

	if fox_pet != null and is_instance_valid(fox_pet):
		fox_pet.evolve(new_tier)

	if bg_rect != null and is_instance_valid(bg_rect) and is_inside_tree():
		var bg_tw: Tween = create_tween()
		bg_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		bg_tw.tween_property(bg_rect, "color", _bg_color_for_phase(new_ph), 0.9)

	var p_idx: int = clampi(new_ph - 1, 0, GameData.PHASES.size() - 1)
	var phase_name: String = str(GameData.PHASES[p_idx]["name"]).to_upper()
	if new_tier > old_tier:
		_type_voice("> Fox OS: ФАЗА %d // %s. Тир Лиса повышен до %d. Метки переписаны." % [new_ph, phase_name, new_tier])
	else:
		_type_voice("> Fox OS: ФАЗА %d // %s. Глубина растёт." % [new_ph, phase_name])

func _type_voice(text: String) -> void:
	_typewriter_full = text
	_typewriter_pos = 0
	_typewriter_busy = true
	voice_lbl.text = ""
	if _typewriter_timer == null:
		_typewriter_timer = Timer.new()
		_typewriter_timer.wait_time = 0.022
		_typewriter_timer.timeout.connect(_type_voice_tick)
		add_child(_typewriter_timer)
	_typewriter_timer.start()

func _type_voice_tick() -> void:
	if not is_inside_tree() or not _typewriter_busy:
		if _typewriter_timer != null and is_instance_valid(_typewriter_timer):
			_typewriter_timer.stop()
		return
	_typewriter_pos += 1
	voice_lbl.text = _typewriter_full.substr(0, _typewriter_pos)
	if _typewriter_pos >= _typewriter_full.length():
		_typewriter_timer.stop()
		_typewriter_busy = false

func _update_drawers(delta: float) -> void:
	var modal_busy: bool = (
		deal_overlay.visible
		or debug_overlay.visible
		or mut_overlay.visible
		or logs_overlay.visible
		or pause_overlay.visible
	)
	var mpos: Vector2 = get_global_mouse_position()

	var l_hover: bool = not modal_busy and left_drawer.get_global_rect().has_point(mpos)
	left_grace = 0.18 if (left_pinned or l_hover) else maxf(0.0, left_grace - delta)
	left_open_t = lerpf(left_open_t, 1.0 if (left_pinned or left_grace > 0.0) else 0.0, minf(1.0, delta * 14.0))
	left_drawer.offset_left = lerpf(-DRAWER_PANEL_W, 0.0, left_open_t)
	left_drawer.offset_right = left_drawer.offset_left + TOTAL_DRAWER_W

	var r_hover: bool = not modal_busy and right_drawer.get_global_rect().has_point(mpos)
	right_grace = 0.18 if (right_pinned or r_hover) else maxf(0.0, right_grace - delta)
	right_open_t = lerpf(right_open_t, 1.0 if (right_pinned or right_grace > 0.0) else 0.0, minf(1.0, delta * 14.0))
	right_drawer.offset_right = lerpf(DRAWER_PANEL_W, 0.0, right_open_t)
	right_drawer.offset_left = right_drawer.offset_right - TOTAL_DRAWER_W

func _init_shared_styles() -> void:
	sb_btn_normal = FoxTheme.panel_style(Color("#c0392b"), Color("#190609"), 2)
	sb_btn_hover = FoxTheme.panel_style(Color("#ff1e38"), Color("#2d0a11"), 2)
	sb_btn_pressed = FoxTheme.panel_style(Color("#ff1e38"), Color("#c0392b"), 2)
	sb_btn_disabled = FoxTheme.panel_style(Color("#3a0b10"), Color("#0d0305"), 2)
	sb_btn_active = FoxTheme.panel_style(Color("#ff5266"), Color("#c0392b"), 2)
	sb_btn_acid = FoxTheme.panel_style(Color("#d6ff3a"), Color("#161c04"), 2)

	sb_bar_bg = StyleBoxFlat.new()
	sb_bar_bg.bg_color = Color("#050102")
	sb_bar_bg.border_color = Color("#4a0e16")
	sb_bar_bg.set_border_width_all(2)

	sb_bar_fill = StyleBoxFlat.new()
	sb_bar_fill.bg_color = Color("#c0392b")

func _style_button(btn: Button, is_acid: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", sb_btn_acid if is_acid else sb_btn_normal)
	btn.add_theme_stylebox_override("hover", sb_btn_hover)
	btn.add_theme_stylebox_override("pressed", sb_btn_pressed)
	btn.add_theme_stylebox_override("disabled", sb_btn_disabled)
	btn.add_theme_color_override("font_color", Color("#d6ff3a") if is_acid else Color("#ff1e38"))
	btn.add_theme_color_override("font_hover_color", Color("#ff5266"))
	btn.add_theme_color_override("font_pressed_color", Color.BLACK)
	btn.add_theme_color_override("font_disabled_color", Color("#6e3b42"))

func _style_progress_bar(bar: ProgressBar) -> void:
	bar.add_theme_stylebox_override("background", sb_bar_bg)
	bar.add_theme_stylebox_override("fill", sb_bar_fill)

func _build_drawer_handle(vertical_title: String, is_left: bool) -> PanelContainer:
	var handle := PanelContainer.new()
	handle.custom_minimum_size = Vector2(HANDLE_W, 0)
	handle.mouse_filter = Control.MOUSE_FILTER_PASS
	var hs: StyleBox = FoxTheme.panel_style(Color("#c0392b"), Color("#120306"), 2)
	hs.content_margin_left = 4
	hs.content_margin_right = 4
	handle.add_theme_stylebox_override("panel", hs)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_theme_constant_override("separation", 10)
	handle.add_child(vb)

	var pin_btn := DrawerPinButton.new()
	vb.add_child(pin_btn)
	if is_left:
		pin_btn.toggled.connect(func(p: bool) -> void: left_pinned = p)
	else:
		pin_btn.toggled.connect(func(p: bool) -> void: right_pinned = p)

	var sp1 := Control.new()
	sp1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp1.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(sp1)

	var tag := Label.new()
	tag.text = vertical_title
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_color_override("font_color", Color("#ff1e38"))
	tag.add_theme_font_size_override("font_size", 13)
	vb.add_child(tag)

	var sp2 := Control.new()
	sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(sp2)
	return handle

func _build_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)

	bg_rect = ColorRect.new()
	bg_rect.color = Color("#030102")
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(bg_rect)

	ui_root = VBoxContainer.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_theme_constant_override("separation", 6)
	ui_layer.add_child(ui_root)

	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#c0392b"), Color("#0c0204"), 2))
	ui_root.add_child(hdr)

	var hdr_hbox := HBoxContainer.new()
	hdr_hbox.add_theme_constant_override("separation", 8)
	hdr.add_child(hdr_hbox)

	var title := Label.new()
	title.text = "[FOX_OS // 146] THE FOX CLICK REINCARNATION"
	title.add_theme_color_override("font_color", Color("#ff1e38"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hbox.add_child(title)

	ach_btn = Button.new()
	ach_btn.text = "[ ДОСТИЖЕНИЯ ]"
	_style_button(ach_btn)
	ach_btn.pressed.connect(_open_logs_modal)
	hdr_hbox.add_child(ach_btn)

	sound_btn = Button.new()
	sound_btn.text = "[ЗВУК: ВКЛ]" if Audio.sound_on else "[ЗВУК: ВЫКЛ]"
	_style_button(sound_btn)
	sound_btn.pressed.connect(func() -> void:
		Audio.set_sound(not Audio.sound_on)
		sound_btn.text = "[ЗВУК: ВКЛ]" if Audio.sound_on else "[ЗВУК: ВЫКЛ]"
	)
	hdr_hbox.add_child(sound_btn)

	mute_fox_btn = Button.new()
	mute_fox_btn.text = "[ЛИС: МОЛЧИТ]" if Fox.muted else "[ЛИС: ГОВОРИТ]"
	_style_button(mute_fox_btn)
	mute_fox_btn.pressed.connect(func() -> void:
		Fox.set_muted(not Fox.muted)
		mute_fox_btn.text = "[ЛИС: МОЛЧИТ]" if Fox.muted else "[ЛИС: ГОВОРИТ]"
	)
	hdr_hbox.add_child(mute_fox_btn)

	var dbg_btn := Button.new()
	dbg_btn.text = "[DEBUG // F12]"
	_style_button(dbg_btn, true)
	dbg_btn.pressed.connect(func() -> void: debug_overlay.visible = not debug_overlay.visible)
	hdr_hbox.add_child(dbg_btn)

	phase_lbl = Label.new()
	phase_lbl.add_theme_color_override("font_color", Color("#c0392b"))
	hdr_hbox.add_child(phase_lbl)

	menu_btn = Button.new()
	menu_btn.text = "[ МЕНЮ ]"
	_style_button(menu_btn)
	menu_btn.pressed.connect(func() -> void: _set_paused(true))
	hdr_hbox.add_child(menu_btn)

	var voice_panel := PanelContainer.new()
	voice_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#4a0e16"), Color("#090204"), 2))
	ui_root.add_child(voice_panel)

	voice_lbl = Label.new()
	voice_lbl.text = "> Fox OS: Заработай. Возвысься. Стань мной."
	voice_lbl.add_theme_color_override("font_color", Color("#ff1e38"))
	voice_panel.add_child(voice_lbl)

	var workspace := Control.new()
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.clip_contents = true
	workspace.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_root.add_child(workspace)

	var center_panel := PanelContainer.new()
	center_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_panel.offset_left = HANDLE_W + 6.0
	center_panel.offset_right = -(HANDLE_W + 6.0)
	center_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	center_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#c0392b"), Color(0.045, 0.012, 0.02, 0.88), 2))
	workspace.add_child(center_panel)

	var center_vbox := VBoxContainer.new()
	center_vbox.add_theme_constant_override("separation", 6)
	center_panel.add_child(center_vbox)

	var top_bar := HBoxContainer.new()
	center_vbox.add_child(top_bar)
	sigil_lbl = Label.new()
	sigil_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sigil_lbl.add_theme_color_override("font_color", Color("#c0392b"))
	top_bar.add_child(sigil_lbl)

	combo_lbl = Label.new()
	combo_lbl.text = "РИТМ: 0 КЛ/С"
	top_bar.add_child(combo_lbl)

	coins_lbl = Label.new()
	coins_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coins_lbl.add_theme_font_size_override("font_size", 42)
	coins_lbl.add_theme_color_override("font_color", Color("#ff1e38"))
	center_vbox.add_child(coins_lbl)

	cps_lbl = Label.new()
	cps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cps_lbl.add_theme_color_override("font_color", Color("#ecd9dc"))
	center_vbox.add_child(cps_lbl)

	var btn_center := CenterContainer.new()
	btn_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vbox.add_child(btn_center)

	sigil_btn = CoreSigilButton.new()
	sigil_btn.clicked.connect(func(gpos: Vector2) -> void:
		recent_clicks.append(Time.get_unix_time_from_system())
		var click_res: Dictionary = GameState.do_click(true)
		var gain: BigNum = click_res.get("gain", BigNum.zero())
		var is_crit: bool = bool(click_res.get("is_crit", false))
		var crit_mult: float = float(click_res.get("crit_mult", 1.0))

		sigil_btn.trigger_hit_vfx(is_crit)
		if fox_pet != null and is_instance_valid(fox_pet):
			fox_pet.react(is_crit)
		if FoxSettings.button_bounce and is_inside_tree():
			sigil_btn.pivot_offset = sigil_btn.size * 0.5
			var bt: Tween = create_tween()
			bt.tween_property(sigil_btn, "scale", Vector2(0.94, 0.94), 0.04)
			bt.tween_property(sigil_btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0
		var amount_str: String = "ERR_0x00" if greed else gain.format_ru()
		var txt: String = ("КРИТ ×%.0f! +%s" % [crit_mult, amount_str]) if is_crit else ("+%s" % amount_str)
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_floating_text(gpos, txt, Color("#d6ff3a") if is_crit else Color("#ff1e38"), 1.25 if is_crit else 1.0)
		_sync_core_architecture()
	)
	btn_center.add_child(sigil_btn)

	fx_lbl = Label.new()
	fx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fx_lbl.add_theme_color_override("font_color", Color("#39ff88"))
	center_vbox.add_child(fx_lbl)

	# Архитектура ядра (12 модулей из альфы) в центре под кнопкой
	var arch_wrap := CenterContainer.new()
	center_vbox.add_child(arch_wrap)

	core_arch = CoreArchitectureView.new()
	core_arch.custom_minimum_size = Vector2(460, 152)
	arch_wrap.add_child(core_arch)

	var fox_spacer := Control.new()
	fox_spacer.custom_minimum_size = Vector2(0, 62)
	fox_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_child(fox_spacer)

	left_drawer = HBoxContainer.new()
	left_drawer.anchor_left = 0.0
	left_drawer.anchor_right = 0.0
	left_drawer.anchor_top = 0.0
	left_drawer.anchor_bottom = 1.0
	left_drawer.offset_left = -DRAWER_PANEL_W
	left_drawer.offset_right = HANDLE_W
	left_drawer.mouse_filter = Control.MOUSE_FILTER_PASS
	left_drawer.add_theme_constant_override("separation", 0)
	workspace.add_child(left_drawer)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	left_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#ff1e38"), Color(0.035, 0.012, 0.02, 0.97), 2))
	left_drawer.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_panel.add_child(left_vbox)

	var amt_row := HBoxContainer.new()
	left_vbox.add_child(amt_row)
	var amt_title := Label.new()
	amt_title.text = "МАГАЗИН МОДУЛЕЙ:  "
	amt_title.add_theme_color_override("font_color", Color("#c0392b"))
	amt_row.add_child(amt_title)

	for mode: String in ["1", "10", "max"]:
		var ab := Button.new()
		ab.text = "МАКС" if mode == "max" else "×" + mode
		_style_button(ab)
		ab.pressed.connect(func() -> void:
			GameState.buy_amt = mode
			_refresh_ui()
		)
		amt_row.add_child(ab)
		amt_btns[mode] = ab

	var shop_scroll := ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	FoxTheme.apply_scrollbar(shop_scroll.get_v_scroll_bar())
	left_vbox.add_child(shop_scroll)

	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 6)
	shop_scroll.add_child(shop_list)

	for i: int in range(GameData.BUILDINGS.size()):
		var row_box := VBoxContainer.new()
		shop_list.add_child(row_box)

		var btn_holder := Control.new()
		btn_holder.custom_minimum_size = Vector2(0, 36)
		row_box.add_child(btn_holder)

		var btn := Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style_button(btn)
		btn.pressed.connect(func() -> void:
			var n: int = GameState.amt_for(i)
			if GameState.buy_building(i, n):
				if vfx != null and is_instance_valid(vfx):
					vfx.spawn_purchase_burst(get_global_mouse_position(), "ПОДКЛЮЧЕНО!")
				_sync_core_architecture()
		)
		btn.mouse_entered.connect(func() -> void: _on_shop_btn_hover(btn))
		btn_holder.add_child(btn)

		var meta := Label.new()
		meta.add_theme_color_override("font_color", Color("#926870"))
		meta.add_theme_font_size_override("font_size", 12)
		row_box.add_child(meta)

		shop_rows.append({ "btn": btn, "meta": meta })

	left_drawer.add_child(_build_drawer_handle("М\nА\nГ\nА\nЗ\nИ\nН", true))

	right_drawer = HBoxContainer.new()
	right_drawer.anchor_left = 1.0
	right_drawer.anchor_right = 1.0
	right_drawer.anchor_top = 0.0
	right_drawer.anchor_bottom = 1.0
	right_drawer.offset_left = -HANDLE_W
	right_drawer.offset_right = DRAWER_PANEL_W
	right_drawer.mouse_filter = Control.MOUSE_FILTER_PASS
	right_drawer.add_theme_constant_override("separation", 0)
	workspace.add_child(right_drawer)

	right_drawer.add_child(_build_drawer_handle("А\nП\nГ\nР\nЕ\nЙ\nД\nЫ", false))

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	right_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#ff1e38"), Color(0.035, 0.012, 0.02, 0.97), 2))
	right_drawer.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_panel.add_child(right_vbox)

	var up_title := Label.new()
	up_title.text = "УЛУЧШЕНИЯ ЯДРА"
	up_title.add_theme_color_override("font_color", Color("#c0392b"))
	right_vbox.add_child(up_title)

	var up_scroll := ScrollContainer.new()
	up_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	FoxTheme.apply_scrollbar(up_scroll.get_v_scroll_bar())
	right_vbox.add_child(up_scroll)

	ups_box = VBoxContainer.new()
	ups_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ups_box.add_theme_constant_override("separation", 6)
	up_scroll.add_child(ups_box)

	phase_bar = ProgressBar.new()
	phase_bar.max_value = 1.0
	phase_bar.custom_minimum_size = Vector2(0, 16)
	_style_progress_bar(phase_bar)
	right_vbox.add_child(phase_bar)

func _sync_core_architecture() -> void:
	if core_arch == null or not is_instance_valid(core_arch):
		return
	var counts: Array[int] = []
	var names: Array[String] = []
	var cps_list: Array[float] = []
	var gm: float = Economy.global_mult(GameState)
	var buff_k: float = Economy.buff_mult(GameState) if GameState.is_buff_active() else 1.0

	for i: int in range(GameData.BUILDINGS.size()):
		var own: int = int(GameState.b[i]) if i < GameState.b.size() else 0
		var bdata: Dictionary = GameData.BUILDINGS[i]
		counts.append(own)
		names.append(str(bdata.get("name", "Модуль %02d" % (i + 1))))
		var unit_c: float = float(bdata.get("cps", 0.0)) * Economy.b_mult(GameState, i) * gm * buff_k
		cps_list.append(float(own) * unit_c)

	var total_c: float = GameState.get_effective_cps().to_float() if GameState.get_effective_cps() != null else 0.0
	core_arch.sync_from_state(counts, names, cps_list, total_c, int(GameState.infection))

func _build_shader_and_vfx() -> void:
	vfx = VfxLayer.new()
	add_child(vfx)

	var pet_layer := CanvasLayer.new()
	pet_layer.layer = 7
	add_child(pet_layer)

	fox_pet = FoxPetActor.new()
	fox_pet.anchor = sigil_btn
	pet_layer.add_child(fox_pet)

	if not ResourceLoader.exists(CRT_SHADER_PATH):
		push_warning("Main: шейдер CRT не найден по пути %s" % CRT_SHADER_PATH)
		return

	var res: Resource = load(CRT_SHADER_PATH)
	if not (res is Shader):
		push_warning("Main: ресурс %s не является Shader" % CRT_SHADER_PATH)
		return

	var shader_layer := CanvasLayer.new()
	shader_layer.layer = 10
	add_child(shader_layer)

	var crt_rect := ColorRect.new()
	crt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt_mat = ShaderMaterial.new()
	crt_mat.shader = res as Shader
	crt_rect.material = crt_mat
	shader_layer.add_child(crt_rect)

func _build_modals() -> void:
	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 20
	add_child(modal_layer)

	deal_overlay = ColorRect.new()
	deal_overlay.color = Color(0.0, 0.0, 0.0, 0.84)
	deal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	deal_overlay.visible = false
	modal_layer.add_child(deal_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	deal_overlay.add_child(cc)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(540, 0)
	box.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#ff1e38"), Color.BLACK, 4))
	cc.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	var dtitle := Label.new()
	dtitle.text = "СИСТЕМНЫЙ ПЕРЕХВАТ // СДЕЛКА С ДЬЯВОЛОМ"
	dtitle.add_theme_color_override("font_color", Color("#ff1e38"))
	vb.add_child(dtitle)

	deal_name_lbl = Label.new()
	deal_name_lbl.add_theme_font_size_override("font_size", 22)
	deal_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(deal_name_lbl)

	deal_rew_lbl = Label.new()
	deal_rew_lbl.add_theme_color_override("font_color", Color("#39ff88"))
	vb.add_child(deal_rew_lbl)

	deal_cur_lbl = Label.new()
	deal_cur_lbl.add_theme_color_override("font_color", Color("#ff5266"))
	vb.add_child(deal_cur_lbl)

	deal_bar = ProgressBar.new()
	deal_bar.max_value = 1.0
	deal_bar.value = 1.0
	deal_bar.show_percentage = false
	deal_bar.custom_minimum_size = Vector2(0, 12)
	_style_progress_bar(deal_bar)
	vb.add_child(deal_bar)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var yes_btn := Button.new()
	yes_btn.text = "ПРИНЯТЬ ГРЕХ"
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(yes_btn)
	yes_btn.pressed.connect(func() -> void:
		deal_overlay.visible = false
		GameState.apply_deal(current_deal)
	)
	btns.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "ОТВЕРГНУТЬ"
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(no_btn)
	no_btn.pressed.connect(func() -> void:
		deal_overlay.visible = false
		_type_voice("> Fox OS: Отказ записан. Я запомню.")
	)
	btns.add_child(no_btn)

	mut_overlay = ColorRect.new()
	mut_overlay.color = Color(0.0, 0.0, 0.0, 0.86)
	mut_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	mut_overlay.visible = false
	modal_layer.add_child(mut_overlay)

	var mut_cc := CenterContainer.new()
	mut_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mut_overlay.add_child(mut_cc)

	var mut_box := PanelContainer.new()
	mut_box.custom_minimum_size = Vector2(620, 0)
	mut_box.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#ff1e38"), Color("#090103"), 3))
	mut_cc.add_child(mut_box)

	var mut_vb := VBoxContainer.new()
	mut_vb.add_theme_constant_override("separation", 12)
	mut_box.add_child(mut_vb)

	var mut_t := Label.new()
	mut_t.text = "[МУТАЦИЯ СИСТЕМЫ] ВЫБЕРИ ШТАММ РАЗВИТИЯ (1 ИЗ 3)"
	mut_t.add_theme_color_override("font_color", Color("#ff1e38"))
	mut_vb.add_child(mut_t)

	mut_cards_box = VBoxContainer.new()
	mut_cards_box.add_theme_constant_override("separation", 8)
	mut_vb.add_child(mut_cards_box)

	logs_overlay = ColorRect.new()
	logs_overlay.color = Color(0.0, 0.0, 0.0, 0.86)
	logs_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	logs_overlay.visible = false
	modal_layer.add_child(logs_overlay)

	var log_cc := CenterContainer.new()
	log_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	logs_overlay.add_child(log_cc)

	var log_box := PanelContainer.new()
	log_box.custom_minimum_size = Vector2(720, 480)
	log_box.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#00e5ff"), Color("#050103"), 2))
	log_cc.add_child(log_box)

	var log_vb := VBoxContainer.new()
	log_vb.add_theme_constant_override("separation", 8)
	log_box.add_child(log_vb)

	var log_hdr := HBoxContainer.new()
	log_vb.add_child(log_hdr)
	var log_t := Label.new()
	log_t.text = "ВИРТУАЛЬНАЯ ФАЙЛОВАЯ СИСТЕМА // /SYS/146/*.LOG"
	log_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_t.add_theme_color_override("font_color", Color("#00e5ff"))
	log_hdr.add_child(log_t)

	var log_close := Button.new()
	log_close.text = "ЗАКРЫТЬ [ESC]"
	_style_button(log_close)
	log_close.pressed.connect(func() -> void: logs_overlay.visible = false)
	log_hdr.add_child(log_close)

	var log_scroll := ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	FoxTheme.apply_scrollbar(log_scroll.get_v_scroll_bar())
	log_vb.add_child(log_scroll)

	logs_list_box = VBoxContainer.new()
	logs_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logs_list_box.add_theme_constant_override("separation", 4)
	log_scroll.add_child(logs_list_box)

	logs_lore_lbl = Label.new()
	logs_lore_lbl.text = "Выбери расшифрованный лог из списка выше..."
	logs_lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	logs_lore_lbl.add_theme_color_override("font_color", Color("#ecd9dc"))
	log_vb.add_child(logs_lore_lbl)

	debug_overlay = ColorRect.new()
	debug_overlay.color = Color(0.0, 0.0, 0.0, 0.82)
	debug_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	debug_overlay.visible = false
	modal_layer.add_child(debug_overlay)

	var dcc := CenterContainer.new()
	dcc.set_anchors_preset(Control.PRESET_FULL_RECT)
	debug_overlay.add_child(dcc)

	var dbox := PanelContainer.new()
	dbox.custom_minimum_size = Vector2(580, 0)
	dbox.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#d6ff3a"), Color("#080203"), 3))
	dcc.add_child(dbox)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 10)
	dbox.add_child(dvb)

	var dhdr := HBoxContainer.new()
	dvb.add_child(dhdr)
	var dlbl := Label.new()
	dlbl.text = "[DEBUG] ПРОВЕРКА ЭВОЛЮЦИИ, КАЗИНО И МУТАЦИЙ"
	dlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlbl.add_theme_color_override("font_color", Color("#d6ff3a"))
	dhdr.add_child(dlbl)

	var dclose := Button.new()
	dclose.text = "ЗАКРЫТЬ [ESC]"
	_style_button(dclose, true)
	dclose.pressed.connect(func() -> void: debug_overlay.visible = false)
	dhdr.add_child(dclose)

	var tier_row := HBoxContainer.new()
	dvb.add_child(tier_row)
	for p_num: int in [1, 5, 9, 13, 16]:
		var tb := Button.new()
		tb.text = "Фаза %d" % p_num
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(tb)
		tb.pressed.connect(func() -> void:
			GameState.debug_set_phase(p_num)
		)
		tier_row.add_child(tb)

	var chaos_row := HBoxContainer.new()
	dvb.add_child(chaos_row)

	var add_money := Button.new()
	add_money.text = "+100 млн"
	add_money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(add_money)
	add_money.pressed.connect(func() -> void:
		GameState.earn(1.0e8)
		GameState.state_changed.emit()
	)
	chaos_row.add_child(add_money)

	var sp_glitch := Button.new()
	sp_glitch.text = "Глитч 146"
	sp_glitch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(sp_glitch)
	sp_glitch.pressed.connect(func() -> void:
		debug_overlay.visible = false
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_glitch_artifact()
	)
	chaos_row.add_child(sp_glitch)

	var sp_deal := Button.new()
	sp_deal.text = "Сделка"
	sp_deal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(sp_deal)
	sp_deal.pressed.connect(func() -> void:
		debug_overlay.visible = false
		var pool: Array = GameState.DEALS if not GameState.DEALS.is_empty() else FALLBACK_DEALS
		_open_deal(pool[randi() % pool.size()])
	)
	chaos_row.add_child(sp_deal)

	var clr_fx := Button.new()
	clr_fx.text = "Снять эффекты"
	clr_fx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(clr_fx)
	clr_fx.pressed.connect(func() -> void:
		GameState.fx.clear()
		if vfx != null and is_instance_valid(vfx):
			vfx.clear_glitches()
		GameState.state_changed.emit()
	)
	chaos_row.add_child(clr_fx)

func _open_mutations_modal(options: Array[String]) -> void:
	for ch: Node in mut_cards_box.get_children():
		ch.queue_free()
	for id: String in options:
		var info: Dictionary = Mutations.POOL[id]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s\n%s" % [str(info["name"]), str(info["desc"])]
		_style_button(btn, true)
		btn.pressed.connect(func() -> void:
			Mutations.pick(id)
			mut_overlay.visible = false
			if vfx != null and is_instance_valid(vfx):
				vfx.spawn_purchase_burst(Vector2(800, 450), "ШТАММ ВЖИВЛЁН: " + str(info["name"]), true)
		)
		mut_cards_box.add_child(btn)
	mut_overlay.visible = true

func _open_logs_modal() -> void:
	for ch: Node in logs_list_box.get_children():
		ch.queue_free()
	var items: Array = Achievements.listing()
	for item: Dictionary in items:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s  —  %s" % [str(item["path"]), str(item["title"])]
		_style_button(btn, bool(item["ok"]))
		btn.disabled = not bool(item["ok"])
		btn.pressed.connect(func() -> void:
			logs_lore_lbl.text = "[%s] %s" % [str(item["path"]), str(item["lore"])]
		)
		logs_list_box.add_child(btn)
	logs_overlay.visible = true

func _open_deal(deal: Dictionary) -> void:
	if deal_overlay.visible:
		return
	current_deal = deal
	deal_left = 30.0
	deal_name_lbl.text = str(deal.get("name", "Сделка"))
	deal_rew_lbl.text = "НАГРАДА: " + str(deal.get("rew", ""))
	deal_cur_lbl.text = "ПРОКЛЯТИЕ: " + str(deal.get("cur", ""))
	deal_bar.value = 1.0
	deal_overlay.visible = true
	flash_red_val = 0.75

func _on_shop_btn_hover(btn: Button) -> void:
	var is_eater: bool = float(GameState.fx.get("eater", 0.0)) > 0.0
	var cur_ph: int = Economy.phase_of(GameState)
	if (not is_eater and cur_ph < 8 and not Mutations.has_glitch("dodge_shop")) or btn.has_meta("dodging") or not is_inside_tree():
		return
	var dist: float = 34.0 if is_eater else 22.0
	var dx: float = randf_range(-dist, dist)
	var dy: float = randf_range(-8.0, 8.0)
	btn.set_meta("dodging", true)
	var tw: Tween = create_tween()
	tw.tween_property(btn, "offset_left", dx, 0.12)
	tw.parallel().tween_property(btn, "offset_right", dx, 0.12)
	tw.parallel().tween_property(btn, "offset_top", dy, 0.12)
	tw.parallel().tween_property(btn, "offset_bottom", dy, 0.12)
	tw.tween_interval(0.55)
	tw.tween_property(btn, "offset_left", 0.0, 0.18)
	tw.parallel().tween_property(btn, "offset_right", 0.0, 0.18)
	tw.parallel().tween_property(btn, "offset_top", 0.0, 0.18)
	tw.parallel().tween_property(btn, "offset_bottom", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		if is_instance_valid(btn):
			btn.remove_meta("dodging")
	)

func _tick_fake_button(delta: float, cur_ph: int) -> void:
	if is_instance_valid(fake_row):
		fake_timer -= delta
		if fake_timer <= 0.0 or cur_ph < 12:
			fake_row.queue_free()
			fake_row = null
			fake_timer = randf_range(12.0, 20.0)
		return
	if cur_ph >= 12:
		fake_timer -= delta
		if fake_timer <= 0.0:
			fake_timer = 7.5
			var idx: int = randi() % GameData.BUILDINGS.size()
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(0, 38)
			var fbtn := Button.new()
			fbtn.set_anchors_preset(Control.PRESET_FULL_RECT)
			fbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			fbtn.text = "%s [ERROR 146]  [ВЗЛОМАТЬ]" % [str(GameData.BUILDINGS[idx]["name"])]
			_style_button(fbtn, true)

			fbtn.pressed.connect(func() -> void:
				GameState.fake_clicks += 1
				shake_time = 0.25

				var roll: float = randf()
				if roll < 0.45:
					Audio.play_sfx("win")
					flash_red_val = 0.4
					GameState.fx["buffer_overflow"] = 15.0
					_type_voice("> Fox OS: Переполнение буфера. Доход ускорен.")
					if vfx != null and is_instance_valid(vfx):
						vfx.spawn_floating_text(get_global_mouse_position(), "БУФЕР ×7 (15с)!", Color("#39ff88"), 1.2)
				elif roll < 0.85:
					Audio.play_sfx("win")
					flash_red_val = 0.6
					var bonus_f: float = GameState.get_effective_cps().to_float() * 30.0
					GameState.earn(bonus_f)
					_type_voice("> Fox OS: Аномальный сектор расшифрован. Пакет данных принят.")
					if vfx != null and is_instance_valid(vfx):
						vfx.spawn_floating_text(get_global_mouse_position(), "ДАННЫЕ ЗАХВАЧЕНЫ!", Color("#d6ff3a"), 1.2)
				else:
					Audio.play_sfx("error")
					flash_red_val = 0.9
					var cur_f: float = GameState.coins.to_float() if GameState.coins != null else 0.0
					GameState.coins = BigNum.from_float(maxf(0.0, cur_f * 0.95))
					GameState.state_changed.emit()
					_type_voice("> Fox OS: Ошибка доступа. Пакет поврежден, ресурсы сброшены.")
					if vfx != null and is_instance_valid(vfx):
						vfx.spawn_floating_text(get_global_mouse_position(), "СБОЙ СИСТЕМЫ!", Color("#ff1e38"), 1.3)

				if is_instance_valid(fake_row):
					fake_row.queue_free()
					fake_row = null
			)

			holder.add_child(fbtn)
			shop_list.add_child(holder)
			shop_list.move_child(holder, randi() % shop_list.get_child_count())
			fake_row = holder

func _refresh_ui() -> void:
	if not is_inside_tree():
		return
	var ph: int = Economy.phase_of(GameState)
	var p_idx: int = clampi(ph - 1, 0, GameData.PHASES.size() - 1)
	var tier: int = Economy.tier_of(ph)
	var t_idx: int = clampi(tier - 1, 0, SIGIL_TITLES.size() - 1)
	var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0
	var bin_shop: bool = Mutations.has_glitch("binary_shop")

	sigil_btn.tier = tier
	if "infection_pct" in sigil_btn:
		sigil_btn.infection_pct = GameState.infection
	sigil_lbl.text = SIGIL_TITLES[t_idx]
	phase_lbl.text = "ФАЗА %d/%d: %s" % [ph, GameData.PHASES.size(), str(GameData.PHASES[p_idx]["name"]).to_upper()]
	ach_btn.text = "[ ДОСТИЖЕНИЯ: %d/%d ]" % [Achievements.unlocked.size(), Achievements.TOTAL]

	coins_lbl.text = "ERR_0x00" if greed else GameState.coins.format_ru()
	var total_cps: BigNum = GameState.get_effective_cps()
	cps_lbl.text = "%s / сек  (×%.2f)" % ["ERR_0x00" if greed else total_cps.format_ru(), Economy.global_mult(GameState)]

	var fx_parts: Array[String] = []
	if GameState.is_buff_active():
		fx_parts.append("[БУФЕР ×%.1f]" % Economy.buff_mult(GameState))
	if not Mutations.active.is_empty():
		fx_parts.append("[ШТАММОВ: %d/5]" % Mutations.active.size())
	for k: String in GameState.fx.keys():
		fx_parts.append("[%s: %dс]" % [k.to_upper(), int(ceil(float(GameState.fx[k])))])
	fx_lbl.text = "  |  ".join(fx_parts)

	if ph < GameData.PHASES.size():
		var next_edge_f: float = maxf(1.0, float(GameData.PHASES[ph]["edge"]))
		var run_f: float = GameState.run_earned.to_float() if GameState.run_earned != null else 0.0
		phase_bar.value = clampf(run_f / next_edge_f, 0.0, 1.0)
	else:
		phase_bar.value = 1.0

	for mode: String in amt_btns.keys():
		var ab: Button = amt_btns[mode]
		var is_sel: bool = (mode == GameState.buy_amt)
		ab.add_theme_stylebox_override("normal", sb_btn_active if is_sel else sb_btn_normal)
		ab.add_theme_color_override("font_color", Color.BLACK if is_sel else Color("#ff1e38"))

	var gm: float = Economy.global_mult(GameState)
	var buff_k: float = Economy.buff_mult(GameState) if GameState.is_buff_active() else 1.0
	for i: int in range(GameData.BUILDINGS.size()):
		var bdata: Dictionary = GameData.BUILDINGS[i]
		var n: int = GameState.amt_for(i)
		var cost := BigNum.from_float(Economy.b_cost_n(GameState, i, GameState.b[i], n))
		var unit_cps := BigNum.from_float(float(bdata["cps"]) * Economy.b_mult(GameState, i) * gm * buff_k)
		var row: Dictionary = shop_rows[i]
		var btn: Button = row["btn"]
		var meta: Label = row["meta"]
		var owned: int = int(GameState.b[i])
		btn.text = "%s   [×%d]" % [str(bdata["name"]), owned]
		btn.disabled = not _can_afford_bn(cost)
		var cost_str: String = "ERR_0x00" if greed else ("0x" + String.num_int64(int(cost.to_float()), 16) if (bin_shop and cost.exponent < 9) else cost.format_ru())
		meta.text = "Цена%s: %s · +%s/с" % [
			(" ×%d" % n if n > 1 else ""),
			cost_str,
			"ERR_0x00" if greed else unit_cps.format_ru()
		]

	for child: Node in ups_box.get_children():
		child.queue_free()

	var void_locked: bool = float(GameState.fx.get("void_lock", 0.0)) > 0.0
	var avail_ups: Array[Dictionary] = GameState.get_available_upgrades()
	for up: Dictionary in avail_ups:
		var u_cost: BigNum = up.get("cost", BigNum.zero())
		var u_btn := Button.new()
		u_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		u_btn.text = "%s (%s)\n%s" % [
			str(up.get("label", "")),
			"ERR_0x00" if greed else u_cost.format_ru(),
			str(up.get("desc", ""))
		]
		_style_button(u_btn)
		u_btn.disabled = void_locked or not _can_afford_bn(u_cost)
		u_btn.pressed.connect(func() -> void:
			if GameState.buy_upgrade(up):
				if vfx != null and is_instance_valid(vfx):
					vfx.spawn_purchase_burst(get_global_mouse_position(), "УЛУЧШЕНО!")
				_sync_core_architecture()
		)
		ups_box.add_child(u_btn)

	_sync_core_architecture()

func _build_pause_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 22
	add_child(layer)

	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(0.0, 0.0, 0.0, 0.82)
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	layer.add_child(pause_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(cc)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(Color("#ff1e38"), Color("#080103"), 2))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(360.0, 0.0)
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "/SYS/PAUSE // ПАУЗА"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Color("#ff1e38"))
	vb.add_child(t)

	var resume := Button.new()
	resume.text = "[ ПРОДОЛЖИТЬ ]"
	_style_button(resume, true)
	resume.pressed.connect(func() -> void: _set_paused(false))
	vb.add_child(resume)

	var to_menu := Button.new()
	to_menu.text = "[ В ГЛАВНОЕ МЕНЮ ]"
	_style_button(to_menu)
	to_menu.pressed.connect(_go_to_menu)
	vb.add_child(to_menu)

	var hint := Label.new()
	hint.text = "Прогресс сохраняется автоматически."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color("#926870"))
	vb.add_child(hint)

func _set_paused(on: bool) -> void:
	pause_overlay.visible = on
	if tick_timer != null and is_instance_valid(tick_timer):
		tick_timer.paused = on
	if _typewriter_timer != null and is_instance_valid(_typewriter_timer):
		_typewriter_timer.paused = on
	if on:
		GameState.save_game()

func _go_to_menu() -> void:
	GameState.save_game()
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
