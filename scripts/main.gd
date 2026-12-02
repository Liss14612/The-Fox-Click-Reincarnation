extends Node2D

const SIGIL_TITLES: Array[String] = [
	"SIGIL LV.1 // РЖАВАЯ КНОПКА",
	"SIGIL LV.2 // ХИЩНЫЙ ТЕРМИНАЛ",
	"SIGIL LV.3 // РЕАКТОР КОДА 146",
	"SIGIL LV.4 // ЦИФРОВОЙ РАЗЛОМ"
]

const CRT_SHADER_PATH := "res://shaders/fox_crt.gdshader"
const FoxTransitionScript := preload("res://scripts/fox_transition.gd")
const RightDockPanelScript := preload("res://scripts/right_dock_panel.gd")
const BuffPillsBarScript := preload("res://scripts/buff_pills_bar.gd")
const AchievementsModalScript := preload("res://scripts/achievements_modal.gd")
const EvolutionTreeModalScript := preload("res://scripts/evolution_tree_modal.gd")
const DebugOverlayScript := preload("res://scripts/debug_overlay.gd")

const FALLBACK_DEALS: Array[Dictionary] = [
	{ "id": "greed", "name": "Сделка Жадности", "rew": "×3 к доходу на 6 мин.", "cur": "Все числа и цены заменены на ERR_0x00." },
	{ "id": "over",  "name": "Разгон Буфера",   "rew": "×4 к пассивному доходу на 4 мин.", "cur": "Экран переходит в жёсткий 1-битный ч/б режим." }
]

var ui_root: VBoxContainer
var bg_rect: ColorRect
var vfx: VfxLayer
var crt_mat: ShaderMaterial
var sigil_btn: CoreSigilButton
var core_glow_rect: Control
var fox_pet: FoxPetActor
var right_dock: RightDockPanelScript
var buff_pills: BuffPillsBarScript

var coins_lbl: Label
var cps_lbl: Label
var phase_lbl: Label
var phase_pct_lbl: Label
var phase_bar: ProgressBar
var voice_lbl: Label
var sigil_lbl: Label
var combo_lbl: Label
var mute_fox_btn: Button

var ach_btn: Button
var settings_btn: Button
var pause_btn: Button

var tick_timer: Timer
var _autoclick_cd: float = 0.0
var _typewriter_busy: bool = false
var _typewriter_full: String = ""
var _typewriter_pos: int = 0
var _typewriter_timer: Timer

var _last_phase: int = -1
var _phase_bar_target: float = 0.0
var _core_sync_accum: float = 0.0
var _combo_hot_state: int = -1
var _last_combo_cnt: int = -1

var deal_overlay: ColorRect
var deal_box: PanelContainer
var deal_name_lbl: Label
var deal_rew_lbl: Label
var deal_cur_lbl: Label
var deal_bar: ProgressBar
var current_deal: Dictionary = {}
var deal_left: float = 0.0

var mut_overlay: ColorRect
var mut_box: PanelContainer
var mut_cards_box: VBoxContainer

var logs_overlay: ColorRect
var logs_modal: AchievementsModalScript

var tree_overlay: ColorRect
var tree_modal: EvolutionTreeModalScript

var settings_overlay: ColorRect
var direct_settings_panel: SettingsPanel

var pause_overlay: ColorRect
var pause_panel: PanelContainer
var pause_settings_panel: SettingsPanel
var pause_sound_btn: Button

var debug_overlay: DebugOverlayScript

var recent_clicks: Array[float] = []
var shake_time: float = 0.0
var flash_red_val: float = 0.0

func _bg_color_for_phase(phase: int) -> Color:
	var max_p: int = maxi(1, GameData.PHASES.size() - 1)
	var t: float = clampf(float(phase - 1) / float(max_p), 0.0, 1.0)
	return FoxTheme.BG.lerp(Color("#1A050B"), t)

func _ready() -> void:
	_build_ui()
	_build_shader_and_vfx()
	_build_modals()
	_build_pause_overlay()

	if not GameState.state_changed.is_connected(_refresh_ui):
		GameState.state_changed.connect(_refresh_ui)
	if not GameState.phase_changed.is_connected(_on_phase_changed_to):
		GameState.phase_changed.connect(_on_phase_changed_to)
	if not GameState.reincarnated.is_connected(_on_reincarnated):
		GameState.reincarnated.connect(_on_reincarnated)
	if not GameState.voice_logged.is_connected(_on_voice_logged):
		GameState.voice_logged.connect(_on_voice_logged)
	if not GameState.deal_requested.is_connected(_open_deal):
		GameState.deal_requested.connect(_open_deal)
	if not GameState.glitch_spawn_requested.is_connected(_on_glitch_spawn_requested):
		GameState.glitch_spawn_requested.connect(_on_glitch_spawn_requested)
	if not GameState.screen_flash_requested.is_connected(_on_screen_flash_requested):
		GameState.screen_flash_requested.connect(_on_screen_flash_requested)

	if not Mutations.choices_offered.is_connected(_open_mutations_modal):
		Mutations.choices_offered.connect(_open_mutations_modal)
	if not Achievements.unlocked_new.is_connected(_on_achievement_unlocked):
		Achievements.unlocked_new.connect(_on_achievement_unlocked)
	if not FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.connect(_on_reduce_noise_changed)
	_on_reduce_noise_changed(FoxSettings.reduce_noise)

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
	if phase_bar != null:
		phase_bar.value = _phase_bar_target
	WorldWatch.on_enter_main()

func _exit_tree() -> void:
	if GameState.state_changed.is_connected(_refresh_ui):
		GameState.state_changed.disconnect(_refresh_ui)
	if GameState.phase_changed.is_connected(_on_phase_changed_to):
		GameState.phase_changed.disconnect(_on_phase_changed_to)
	if GameState.reincarnated.is_connected(_on_reincarnated):
		GameState.reincarnated.disconnect(_on_reincarnated)
	if GameState.voice_logged.is_connected(_on_voice_logged):
		GameState.voice_logged.disconnect(_on_voice_logged)
	if GameState.deal_requested.is_connected(_open_deal):
		GameState.deal_requested.disconnect(_open_deal)
	if GameState.glitch_spawn_requested.is_connected(_on_glitch_spawn_requested):
		GameState.glitch_spawn_requested.disconnect(_on_glitch_spawn_requested)
	if GameState.screen_flash_requested.is_connected(_on_screen_flash_requested):
		GameState.screen_flash_requested.disconnect(_on_screen_flash_requested)
	if Mutations.choices_offered.is_connected(_open_mutations_modal):
		Mutations.choices_offered.disconnect(_open_mutations_modal)
	if Achievements.unlocked_new.is_connected(_on_achievement_unlocked):
		Achievements.unlocked_new.disconnect(_on_achievement_unlocked)
	if FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.disconnect(_on_reduce_noise_changed)
	if vfx != null and is_instance_valid(vfx):
		vfx.clear_glitches()

func _on_reincarnated(new_shards: int) -> void:
	if vfx != null and is_instance_valid(vfx):
		vfx.spawn_floating_text(get_viewport_rect().get_center(), "РЕИНКАРНАЦИЯ +%d ОСК." % new_shards, FoxTheme.AMBER, 1.35)

func _on_voice_logged(txt: String) -> void:
	_type_voice("> Fox OS: " + txt)

func _on_glitch_spawn_requested(cnt: int) -> void:
	if vfx != null and is_instance_valid(vfx):
		for _i: int in range(cnt):
			vfx.spawn_glitch_artifact()

func _on_screen_flash_requested(intensity: float, shake: bool) -> void:
	if FoxSettings.reduce_noise:
		return
	flash_red_val = maxf(flash_red_val, intensity)
	if shake:
		shake_time = 0.32

func _on_reduce_noise_changed(enabled: bool) -> void:
	if enabled:
		shake_time = 0.0
		flash_red_val = 0.0
		if ui_root != null and is_instance_valid(ui_root):
			ui_root.position = Vector2.ZERO
		if coins_lbl != null and is_instance_valid(coins_lbl):
			coins_lbl.modulate.a = 1.0
		if right_dock != null and is_instance_valid(right_dock):
			right_dock.reset_shop_offsets()
	_apply_crt_params(Economy.phase_of(GameState))

func _apply_crt_params(cur_ph: int) -> void:
	if crt_mat == null:
		return
	var calm: bool = FoxSettings.reduce_noise
	var ph_f: float = float(cur_ph) / float(maxi(1, GameData.PHASES.size()))
	var aber: float = 0.0 if calm else (0.00018 + ph_f * 0.0009 + (0.001 if Mutations.has_glitch("chroma") else 0.0))
	var tear: float = 0.0 if calm else (0.005 if (cur_ph >= 12 or Mutations.has_glitch("tear")) else 0.0)
	crt_mat.set_shader_parameter("scanline_alpha", 0.0 if calm else 0.11)
	crt_mat.set_shader_parameter("aberration", aber)
	crt_mat.set_shader_parameter("tear_strength", tear)
	crt_mat.set_shader_parameter("bw_mode", 1.0 if float(GameState.fx.get("over", 0.0)) > 0.0 else 0.0)
	crt_mat.set_shader_parameter("flash_red", 0.0 if calm else flash_red_val * 0.45)

func _on_achievement_unlocked(_id: int, path: String, _lore: String) -> void:
	_type_voice("> Fox OS: Файл расшифрован -> " + path)
	if vfx != null and is_instance_valid(vfx):
		var vp: Vector2 = get_viewport_rect().size
		vfx.spawn_floating_text(Vector2(vp.x * 0.5, vp.y * 0.1), "UNLOCK: " + path, FoxTheme.AMBER, 1.05)

func _is_any_modal_open() -> bool:
	return (
		(deal_overlay != null and deal_overlay.visible)
		or (debug_overlay != null and debug_overlay.visible)
		or (mut_overlay != null and mut_overlay.visible)
		or (logs_overlay != null and logs_overlay.visible)
		or (tree_overlay != null and tree_overlay.visible)
		or (settings_overlay != null and settings_overlay.visible)
		or (pause_overlay != null and pause_overlay.visible)
	)

func _input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12 and OS.is_debug_build() and debug_overlay != null:
			debug_overlay.toggle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if pause_overlay.visible:
				if pause_settings_panel != null and pause_settings_panel.visible:
					pause_settings_panel.visible = false
					if pause_panel != null:
						pause_panel.visible = true
				else:
					_set_paused(false)
			elif tree_overlay.visible:
				FoxTheme.animate_modal_close(tree_overlay, tree_modal)
			elif settings_overlay.visible:
				FoxTheme.animate_modal_close(settings_overlay, direct_settings_panel)
			elif deal_overlay.visible:
				FoxTheme.animate_modal_close(deal_overlay, deal_box)
				_type_voice("> Fox OS: Отказ записан. Я запомню.")
			elif mut_overlay.visible:
				FoxTheme.animate_modal_close(mut_overlay, mut_box)
			elif logs_overlay.visible:
				FoxTheme.animate_modal_close(logs_overlay, logs_modal)
			elif OS.is_debug_build() and debug_overlay != null and debug_overlay.visible:
				debug_overlay.close()
			else:
				_set_paused(true)
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or sigil_btn == null:
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if not event.pressed:
			sigil_btn.is_pressed = false
			return
		if _is_any_modal_open():
			return
		sigil_btn.is_pressed = true
		sigil_btn.clicked.emit(sigil_btn.get_global_rect().get_center())
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	var cur_ph: int = Economy.phase_of(GameState)
	if cur_ph != _last_phase:
		_on_phase_changed(_last_phase, cur_ph)
		_last_phase = cur_ph

	if phase_bar != null:
		phase_bar.value = lerpf(phase_bar.value, _phase_bar_target, minf(1.0, delta * 9.0))

	_core_sync_accum += delta
	if _core_sync_accum >= 0.12:
		_core_sync_accum = 0.0
		_sync_core_architecture()

	var now: float = Time.get_unix_time_from_system()
	while not recent_clicks.is_empty() and now - recent_clicks[0] > 1.0:
		recent_clicks.pop_front()
	var combo_cnt: int = recent_clicks.size()
	var combo_norm: float = clampf(float(combo_cnt) / 8.0, 0.0, 1.0)
	if sigil_btn != null:
		sigil_btn.combo_ratio = combo_norm
	if core_glow_rect != null and is_instance_valid(core_glow_rect):
		var ph_norm: float = clampf(float(cur_ph - 1) / float(maxi(1, GameData.PHASES.size() - 1)), 0.0, 1.0)
		var target_glow: float = 0.45 + ph_norm * 0.25 + (0.0 if FoxSettings.reduce_noise else combo_norm * 0.30)
		core_glow_rect.modulate.a = lerpf(core_glow_rect.modulate.a, clampf(target_glow, 0.4, 1.0), minf(1.0, delta * 8.0))
	if combo_cnt != _last_combo_cnt:
		_last_combo_cnt = combo_cnt
		combo_lbl.text = "РИТМ: %d КЛ/С" % combo_cnt
	var combo_hot: int = 1 if combo_cnt >= 4 else 0
	if combo_hot != _combo_hot_state:
		_combo_hot_state = combo_hot
		combo_lbl.add_theme_color_override("font_color", FoxTheme.RED if combo_hot == 1 else FoxTheme.TEXT_DIM)

	if FoxSettings.autoclick_hold and sigil_btn.is_pressed and not _is_any_modal_open():
		_autoclick_cd -= delta
		if _autoclick_cd <= 0.0:
			_autoclick_cd = 0.12
			sigil_btn.clicked.emit(sigil_btn.get_global_rect().get_center())
	else:
		_autoclick_cd = 0.0

	var calm: bool = FoxSettings.reduce_noise
	if calm:
		shake_time = 0.0
		ui_root.position = Vector2.ZERO
	elif shake_time > 0.0:
		shake_time -= delta
		var shk: float = FoxSettings.shake_mult() * 2.0
		ui_root.position = Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0)) * shk
	else:
		ui_root.position = Vector2.ZERO

	if right_dock != null:
		right_dock.tick_effects(delta, cur_ph, calm)

	coins_lbl.modulate.a = (0.78 + 0.22 * sin(now * 16.0)) if (not calm and (cur_ph >= 6 or Mutations.has_glitch("echo"))) else 1.0

	if deal_overlay.visible:
		deal_left -= delta
		deal_bar.value = clampf(deal_left / 30.0, 0.0, 1.0)
		if deal_left <= 0.0:
			FoxTheme.animate_modal_close(deal_overlay, deal_box)
			_type_voice("> Fox OS: Ты молчал. Я записал это как отказ.")

	flash_red_val = 0.0 if calm else maxf(0.0, flash_red_val - delta * 1.4)
	_apply_crt_params(cur_ph)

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
		_typewriter_timer.wait_time = 0.020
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

func _build_ui() -> void:
	var shared_theme: Theme = FoxTheme.build_theme(14)

	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)

	bg_rect = ColorRect.new()
	bg_rect.color = FoxTheme.BG
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(bg_rect)

	ui_root = VBoxContainer.new()
	ui_root.theme = shared_theme
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.offset_left = 12
	ui_root.offset_top = 12
	ui_root.offset_right = -12
	ui_root.offset_bottom = -12
	ui_root.add_theme_constant_override("separation", 10)
	ui_layer.add_child(ui_root)

	# --- 1. ВЕРХНЯЯ КОМПАКТНАЯ ПАНЕЛЬ СТАТУСА
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 14, 10))
	FoxTheme.attach_ritual_corners(hdr, FoxTheme.RED, 8.0)
	ui_root.add_child(hdr)

	var hdr_hbox := HBoxContainer.new()
	hdr_hbox.add_theme_constant_override("separation", 14)
	hdr.add_child(hdr_hbox)

	var phase_box := VBoxContainer.new()
	phase_box.custom_minimum_size = Vector2(310, 0)
	phase_box.add_theme_constant_override("separation", 4)
	hdr_hbox.add_child(phase_box)

	var phase_top := HBoxContainer.new()
	phase_top.add_theme_constant_override("separation", 8)
	phase_box.add_child(phase_top)

	phase_lbl = Label.new()
	phase_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phase_lbl.add_theme_color_override("font_color", FoxTheme.RED)
	phase_lbl.add_theme_font_size_override("font_size", 13)
	phase_top.add_child(phase_lbl)

	phase_pct_lbl = Label.new()
	phase_pct_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	phase_pct_lbl.add_theme_font_size_override("font_size", 11)
	phase_top.add_child(phase_pct_lbl)

	phase_bar = ProgressBar.new()
	phase_bar.max_value = 1.0
	phase_bar.show_percentage = false
	phase_bar.custom_minimum_size = Vector2(0, 7)
	FoxTheme.style_progress_bar(phase_bar, FoxTheme.RED, FoxTheme.BG, FoxTheme.LINE)
	phase_box.add_child(phase_bar)

	var pills_scroll := ScrollContainer.new()
	pills_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pills_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pills_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	hdr_hbox.add_child(pills_scroll)

	var pills_center := CenterContainer.new()
	pills_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pills_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pills_scroll.add_child(pills_center)

	buff_pills = BuffPillsBarScript.new()
	pills_center.add_child(buff_pills)

	var sys_btns := HBoxContainer.new()
	sys_btns.add_theme_constant_override("separation", 8)
	hdr_hbox.add_child(sys_btns)

	if OS.is_debug_build():
		var dbg_btn := Button.new()
		dbg_btn.text = "DBG"
		dbg_btn.add_theme_font_size_override("font_size", 12)
		RitualIcon.attach_to_button(dbg_btn, "debug", FoxTheme.AMBER, 15.0, 8.0)
		FoxTheme.style_button(dbg_btn, FoxTheme.AMBER, false, 10, 6, true)
		FoxTheme.attach_button_fx(dbg_btn)
		dbg_btn.pressed.connect(func() -> void:
			Audio.play_sfx("ui")
			if debug_overlay != null:
				debug_overlay.toggle()
		)
		sys_btns.add_child(dbg_btn)

	ach_btn = Button.new()
	ach_btn.text = "ДОСТИЖЕНИЯ"
	ach_btn.add_theme_font_size_override("font_size", 12)
	RitualIcon.attach_to_button(ach_btn, "trophy", FoxTheme.RED, 15.0, 9.0)
	FoxTheme.style_button(ach_btn, FoxTheme.RED, false, 12, 6, true)
	FoxTheme.attach_button_fx(ach_btn)
	ach_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		_open_logs_modal()
	)
	sys_btns.add_child(ach_btn)

	settings_btn = Button.new()
	settings_btn.text = "НАСТРОЙКИ"
	settings_btn.add_theme_font_size_override("font_size", 12)
	RitualIcon.attach_to_button(settings_btn, "settings", FoxTheme.RED, 15.0, 9.0)
	FoxTheme.style_button(settings_btn, FoxTheme.RED, false, 12, 6)
	FoxTheme.attach_button_fx(settings_btn)
	settings_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		FoxTheme.animate_modal_open(settings_overlay, direct_settings_panel)
	)
	sys_btns.add_child(settings_btn)

	pause_btn = Button.new()
	pause_btn.text = "ПАУЗА"
	pause_btn.add_theme_font_size_override("font_size", 12)
	RitualIcon.attach_to_button(pause_btn, "pause", FoxTheme.RED, 15.0, 9.0)
	FoxTheme.style_button(pause_btn, FoxTheme.RED, true, 12, 6, true)
	FoxTheme.attach_button_fx(pause_btn)
	pause_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		_set_paused(true)
	)
	sys_btns.add_child(pause_btn)

	# --- 2. РАБОЧЕЕ ПРОСТРАНСТВО (СЦЕНА ЯДРА + ПРАВАЯ ДОК-ПАНЕЛЬ)
	var workspace := HBoxContainer.new()
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation", 12)
	ui_root.add_child(workspace)

	var core_panel := PanelContainer.new()
	core_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	core_panel.size_flags_stretch_ratio = 1.15
	core_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 18, 14))
	FoxTheme.attach_ritual_corners(core_panel, FoxTheme.RED, 10.0)
	workspace.add_child(core_panel)

	var center_vbox := VBoxContainer.new()
	center_vbox.add_theme_constant_override("separation", 10)
	core_panel.add_child(center_vbox)

	var top_bar := HBoxContainer.new()
	center_vbox.add_child(top_bar)

	sigil_lbl = Label.new()
	sigil_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sigil_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	sigil_lbl.add_theme_font_size_override("font_size", 12)
	top_bar.add_child(sigil_lbl)

	combo_lbl = Label.new()
	combo_lbl.text = "РИТМ: 0 КЛ/С"
	combo_lbl.add_theme_font_size_override("font_size", 12)
	combo_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	top_bar.add_child(combo_lbl)

	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 2)
	center_vbox.add_child(stats_box)

	coins_lbl = Label.new()
	coins_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coins_lbl.add_theme_font_size_override("font_size", 46)
	coins_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	stats_box.add_child(coins_lbl)

	cps_lbl = Label.new()
	cps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cps_lbl.add_theme_font_size_override("font_size", 14)
	cps_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	stats_box.add_child(cps_lbl)

	var btn_center := CenterContainer.new()
	btn_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vbox.add_child(btn_center)

	# Фоновое багровое свечение (чистая процедурная отрисовка без квадратных текстур)
	core_glow_rect = Control.new()
	core_glow_rect.custom_minimum_size = Vector2(540, 540)
	core_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core_glow_rect.modulate.a = 0.55
	core_glow_rect.draw.connect(func() -> void:
		var c := core_glow_rect.size * 0.5
		var max_r: float = minf(c.x, c.y) - 12.0
		var steps: int = 28
		for i: int in range(steps):
			var t: float = float(i) / float(steps - 1)
			var r: float = lerpf(max_r, 22.0, t)
			var alpha: float = 0.004 + 0.028 * pow(t, 1.3)
			core_glow_rect.draw_circle(c, r, Color(0.85, 0.07, 0.14, alpha))
	)
	btn_center.add_child(core_glow_rect)

	sigil_btn = CoreSigilButton.new()
	sigil_btn.show_combo_ring = true
	sigil_btn.clicked.connect(func(gpos: Vector2) -> void:
		recent_clicks.append(Time.get_unix_time_from_system())
		var click_res: Dictionary = GameState.do_click(true)
		var gain: BigNum = click_res.get("gain", BigNum.zero())
		var is_crit: bool = bool(click_res.get("is_crit", false))
		var crit_mult: float = float(click_res.get("crit_mult", 1.0))

		sigil_btn.trigger_hit_vfx(is_crit)
		if fox_pet != null and is_instance_valid(fox_pet):
			fox_pet.react(is_crit)
		if FoxSettings.button_bounce and not FoxSettings.reduce_noise and is_inside_tree():
			sigil_btn.pivot_offset = sigil_btn.size * 0.5
			var bt: Tween = create_tween()
			bt.tween_property(sigil_btn, "scale", Vector2(0.94, 0.94), 0.04)
			bt.tween_property(sigil_btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0
		var amount_str: String = "ERR_0x00" if greed else gain.format_ru()
		var txt: String = ("КРИТ ×%.0f! +%s" % [crit_mult, amount_str]) if is_crit else ("+%s" % amount_str)
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_floating_text(gpos, txt, FoxTheme.AMBER if is_crit else FoxTheme.RED, 1.28 if is_crit else 1.0)
		_sync_core_architecture()
	)
	btn_center.add_child(sigil_btn)

	var voice_panel := PanelContainer.new()
	voice_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.BG, 1, 3, 12, 8))
	FoxTheme.attach_ritual_corners(voice_panel, FoxTheme.RED, 6.0)
	center_vbox.add_child(voice_panel)

	var voice_hbox := HBoxContainer.new()
	voice_hbox.add_theme_constant_override("separation", 10)
	voice_panel.add_child(voice_hbox)

	voice_lbl = Label.new()
	voice_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	voice_lbl.text = "> Fox OS: Заработай. Возвысься. Стань мной."
	voice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	voice_lbl.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	voice_lbl.add_theme_font_size_override("font_size", 13)
	voice_hbox.add_child(voice_lbl)

	mute_fox_btn = Button.new()
	mute_fox_btn.text = "ЛИС: МОЛЧИТ" if Fox.muted else "ЛИС: ГОВОРИТ"
	mute_fox_btn.add_theme_font_size_override("font_size", 11)
	RitualIcon.attach_to_button(mute_fox_btn, "sigil", FoxTheme.RED, 13.0, 7.0)
	FoxTheme.style_button(mute_fox_btn, FoxTheme.RED, false, 8, 4)
	FoxTheme.attach_button_fx(mute_fox_btn)
	mute_fox_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		Fox.set_muted(not Fox.muted)
		mute_fox_btn.text = "ЛИС: МОЛЧИТ" if Fox.muted else "ЛИС: ГОВОРИТ"
	)
	voice_hbox.add_child(mute_fox_btn)

	right_dock = RightDockPanelScript.new()
	right_dock.custom_minimum_size = Vector2(560, 0)
	right_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_dock.size_flags_stretch_ratio = 0.88
	right_dock.burst_requested.connect(func(pos: Vector2, label_txt: String, is_major: bool) -> void:
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_purchase_burst(pos, label_txt, is_major)
	)
	right_dock.fake_feedback_requested.connect(func(pos: Vector2, text: String, col: Color, sc: float, fl: float, shk: float) -> void:
		if not FoxSettings.reduce_noise:
			flash_red_val = maxf(flash_red_val, fl)
			shake_time = maxf(shake_time, shk)
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_floating_text(pos, text, col, sc)
	)
	right_dock.core_sync_requested.connect(_sync_core_architecture)
	right_dock.open_tree_requested.connect(_open_tree_modal)
	workspace.add_child(right_dock)

func _sync_core_architecture() -> void:
	if right_dock != null and is_instance_valid(right_dock):
		right_dock.sync_core_architecture()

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
	var shared_theme: Theme = FoxTheme.build_theme(14)

	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 20
	add_child(modal_layer)

	# --- Сделка с дьяволом
	deal_overlay = ColorRect.new()
	deal_overlay.theme = shared_theme
	deal_overlay.color = Color(0.027, 0.008, 0.016, 0.88)
	deal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	deal_overlay.visible = false
	modal_layer.add_child(deal_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	deal_overlay.add_child(cc)

	deal_box = PanelContainer.new()
	deal_box.custom_minimum_size = Vector2(540, 0)
	deal_box.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.AMBER, FoxTheme.PANEL_BG, 1, 3, 20, 18))
	FoxTheme.attach_ritual_corners(deal_box, FoxTheme.AMBER, 10.0)
	cc.add_child(deal_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	deal_box.add_child(vb)

	var deal_hdr := FoxTheme.make_ritual_header("СИСТЕМНЫЙ ПЕРЕХВАТ // СДЕЛКА С ДЬЯВОЛОМ", "⸸", FoxTheme.AMBER, "blood")
	vb.add_child(deal_hdr["root"])

	deal_name_lbl = Label.new()
	deal_name_lbl.add_theme_font_size_override("font_size", 22)
	deal_name_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	vb.add_child(deal_name_lbl)

	deal_rew_lbl = Label.new()
	deal_rew_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deal_rew_lbl.add_theme_color_override("font_color", FoxTheme.AMBER)
	vb.add_child(deal_rew_lbl)

	deal_cur_lbl = Label.new()
	deal_cur_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deal_cur_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	vb.add_child(deal_cur_lbl)

	deal_bar = ProgressBar.new()
	deal_bar.max_value = 1.0
	deal_bar.value = 1.0
	deal_bar.show_percentage = false
	deal_bar.custom_minimum_size = Vector2(0, 8)
	FoxTheme.style_progress_bar(deal_bar, FoxTheme.AMBER, FoxTheme.BG, FoxTheme.LINE)
	vb.add_child(deal_bar)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var yes_btn := Button.new()
	yes_btn.text = "ПРИНЯТЬ ГРЕХ"
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RitualIcon.attach_to_button(yes_btn, "blood", FoxTheme.AMBER, 16.0, 10.0)
	FoxTheme.style_button(yes_btn, FoxTheme.AMBER, true, 12, 8, true)
	FoxTheme.attach_button_fx(yes_btn)
	yes_btn.pressed.connect(func() -> void:
		FoxTheme.animate_modal_close(deal_overlay, deal_box)
		GameState.apply_deal(current_deal)
	)
	btns.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "ОТВЕРГНУТЬ"
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RitualIcon.attach_to_button(no_btn, "pause", FoxTheme.RED, 16.0, 10.0)
	FoxTheme.style_button(no_btn, FoxTheme.RED, false, 12, 8)
	FoxTheme.attach_button_fx(no_btn)
	no_btn.pressed.connect(func() -> void:
		FoxTheme.animate_modal_close(deal_overlay, deal_box)
		_type_voice("> Fox OS: Отказ записан. Я запомню.")
	)
	btns.add_child(no_btn)

	# --- Мутации (выбор 1 из 3 штаммов при фазе)
	mut_overlay = ColorRect.new()
	mut_overlay.theme = shared_theme
	mut_overlay.color = Color(0.027, 0.008, 0.016, 0.88)
	mut_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	mut_overlay.visible = false
	modal_layer.add_child(mut_overlay)

	var mut_cc := CenterContainer.new()
	mut_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mut_overlay.add_child(mut_cc)

	mut_box = PanelContainer.new()
	mut_box.custom_minimum_size = Vector2(620, 0)
	mut_box.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 20, 18))
	FoxTheme.attach_ritual_corners(mut_box, FoxTheme.RED, 10.0)
	mut_cc.add_child(mut_box)

	var mut_vb := VBoxContainer.new()
	mut_vb.add_theme_constant_override("separation", 12)
	mut_box.add_child(mut_vb)

	var mut_hdr := FoxTheme.make_ritual_header("МУТАЦИЯ СИСТЕМЫ // ВЫБОР ШТАММА (1 ИЗ 3)", "◈", FoxTheme.RED, "nodes")
	mut_vb.add_child(mut_hdr["root"])

	mut_cards_box = VBoxContainer.new()
	mut_cards_box.add_theme_constant_override("separation", 8)
	mut_vb.add_child(mut_cards_box)

	# --- Достижения /sys/146 (сетка карточек + фильтры + поиск)
	logs_overlay = ColorRect.new()
	logs_overlay.theme = shared_theme
	logs_overlay.color = Color(0.027, 0.008, 0.016, 0.88)
	logs_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	logs_overlay.visible = false
	logs_overlay.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			FoxTheme.animate_modal_close(logs_overlay, logs_modal)
	)
	modal_layer.add_child(logs_overlay)

	var log_margin := MarginContainer.new()
	log_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	log_margin.add_theme_constant_override("margin_left", 60)
	log_margin.add_theme_constant_override("margin_right", 60)
	log_margin.add_theme_constant_override("margin_top", 44)
	log_margin.add_theme_constant_override("margin_bottom", 44)
	log_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	logs_overlay.add_child(log_margin)

	logs_modal = AchievementsModalScript.new()
	logs_modal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logs_modal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logs_modal.closed.connect(func() -> void:
		FoxTheme.animate_modal_close(logs_overlay, logs_modal)
	)
	log_margin.add_child(logs_modal)

	# --- Полноэкранное Древо Эволюции
	tree_overlay = ColorRect.new()
	tree_overlay.theme = shared_theme
	tree_overlay.color = Color(0.027, 0.008, 0.016, 0.92)
	tree_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	tree_overlay.visible = false
	modal_layer.add_child(tree_overlay)

	var tree_margin := MarginContainer.new()
	tree_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	tree_margin.add_theme_constant_override("margin_left", 24)
	tree_margin.add_theme_constant_override("margin_right", 24)
	tree_margin.add_theme_constant_override("margin_top", 24)
	tree_margin.add_theme_constant_override("margin_bottom", 24)
	tree_overlay.add_child(tree_margin)

	tree_modal = EvolutionTreeModalScript.new()
	tree_modal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_modal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree_modal.closed.connect(func() -> void:
		FoxTheme.animate_modal_close(tree_overlay, tree_modal)
	)
	tree_modal.perk_bought.connect(func(pos: Vector2, label_txt: String) -> void:
		if vfx != null and is_instance_valid(vfx):
			vfx.spawn_purchase_burst(pos, label_txt, true)
	)
	tree_modal.reincarnate_triggered.connect(_sync_core_architecture)
	tree_margin.add_child(tree_modal)

	# --- Настройки (из шапки)
	settings_overlay = ColorRect.new()
	settings_overlay.theme = shared_theme
	settings_overlay.color = Color(0.027, 0.008, 0.016, 0.88)
	settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	settings_overlay.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			FoxTheme.animate_modal_close(settings_overlay, direct_settings_panel)
	)
	modal_layer.add_child(settings_overlay)

	var scc := CenterContainer.new()
	scc.set_anchors_preset(Control.PRESET_FULL_RECT)
	scc.mouse_filter = Control.MOUSE_FILTER_PASS
	settings_overlay.add_child(scc)

	direct_settings_panel = SettingsPanel.new()
	direct_settings_panel.closed.connect(func() -> void:
		FoxTheme.animate_modal_close(settings_overlay, direct_settings_panel)
	)
	direct_settings_panel.shake_preview.connect(func(mult: float) -> void:
		if mult > 0.0 and not FoxSettings.reduce_noise:
			shake_time = 0.25
	)
	scc.add_child(direct_settings_panel)

	# --- Debug (строго под OS.is_debug_build())
	if OS.is_debug_build():
		debug_overlay = DebugOverlayScript.new()
		debug_overlay.theme = shared_theme
		debug_overlay.open_deal_requested.connect(func() -> void:
			var pool: Array = GameState.DEALS if not GameState.DEALS.is_empty() else FALLBACK_DEALS
			_open_deal(pool[randi() % pool.size()])
		)
		debug_overlay.clear_glitches_requested.connect(func() -> void:
			if vfx != null and is_instance_valid(vfx):
				vfx.clear_glitches()
		)
		modal_layer.add_child(debug_overlay)

func _open_mutations_modal(options: Array[String]) -> void:
	for ch: Node in mut_cards_box.get_children():
		ch.queue_free()
	for id: String in options:
		if not Mutations.POOL.has(id):
			continue
		var info: Dictionary = Mutations.POOL[id]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s\n%s" % [str(info["name"]), str(info["desc"])]
		RitualIcon.attach_to_button(btn, "blood", FoxTheme.RED, 18.0, 12.0)
		FoxTheme.style_button(btn, FoxTheme.RED, false, 14, 10, true)
		FoxTheme.attach_button_fx(btn)
		btn.pressed.connect(func() -> void:
			Mutations.pick(id)
			FoxTheme.animate_modal_close(mut_overlay, mut_box)
			if vfx != null and is_instance_valid(vfx):
				vfx.spawn_purchase_burst(get_viewport_rect().size * 0.5, "ШТАММ ВЖИВЛЁН: " + str(info["name"]), true)
		)
		mut_cards_box.add_child(btn)
	if mut_cards_box.get_child_count() > 0:
		FoxTheme.animate_modal_open(mut_overlay, mut_box)

func _open_logs_modal() -> void:
	if logs_modal != null and is_instance_valid(logs_modal):
		logs_modal.refresh_and_prepare()
	FoxTheme.animate_modal_open(logs_overlay, logs_modal)

func _open_tree_modal() -> void:
	if tree_modal != null and is_instance_valid(tree_modal):
		tree_modal.refresh_all()
	FoxTheme.animate_modal_open(tree_overlay, tree_modal)

func _open_deal(deal: Dictionary) -> void:
	if deal_overlay.visible:
		return
	current_deal = deal
	deal_left = 30.0
	deal_name_lbl.text = str(deal.get("name", "Сделка"))
	deal_rew_lbl.text = "НАГРАДА: " + str(deal.get("rew", ""))
	deal_cur_lbl.text = "ПРОКЛЯТИЕ: " + str(deal.get("cur", ""))
	deal_bar.value = 1.0
	if not FoxSettings.reduce_noise:
		flash_red_val = 0.75
	FoxTheme.animate_modal_open(deal_overlay, deal_box)

func _refresh_ui() -> void:
	if not is_inside_tree():
		return
	var ph: int = Economy.phase_of(GameState)
	var p_idx: int = clampi(ph - 1, 0, GameData.PHASES.size() - 1)
	var tier: int = Economy.tier_of(ph)
	var t_idx: int = clampi(tier - 1, 0, SIGIL_TITLES.size() - 1)
	var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0

	sigil_btn.tier = tier
	sigil_lbl.text = SIGIL_TITLES[t_idx]
	phase_lbl.text = "ФАЗА %d/%d · %s" % [ph, GameData.PHASES.size(), str(GameData.PHASES[p_idx]["name"]).to_upper()]
	ach_btn.text = "ДОСТИЖЕНИЯ %d/%d" % [Achievements.unlocked.size(), Achievements.TOTAL]

	coins_lbl.text = "ERR_0x00" if greed else GameState.coins.format_ru()
	var total_cps: BigNum = GameState.get_effective_cps()
	cps_lbl.text = "%s / сек  ·  множитель ×%.2f" % ["ERR_0x00" if greed else total_cps.format_ru(), Economy.global_mult(GameState)]

	if buff_pills != null and is_instance_valid(buff_pills):
		buff_pills.refresh_from_state()

	if ph < GameData.PHASES.size():
		var next_edge_f: float = maxf(1.0, float(GameData.PHASES[ph]["edge"]))
		var run_f: float = GameState.run_earned.to_float() if GameState.run_earned != null else 0.0
		_phase_bar_target = clampf(run_f / next_edge_f, 0.0, 1.0)
		phase_pct_lbl.text = "%d%%" % int(round(_phase_bar_target * 100.0))
	else:
		_phase_bar_target = 1.0
		phase_pct_lbl.text = "MAX"

	_sync_core_architecture()

func _build_pause_overlay() -> void:
	var shared_theme: Theme = FoxTheme.build_theme(14)

	var layer := CanvasLayer.new()
	layer.layer = 22
	add_child(layer)

	pause_overlay = ColorRect.new()
	pause_overlay.theme = shared_theme
	pause_overlay.color = Color(0.027, 0.008, 0.016, 0.88)
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	layer.add_child(pause_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(cc)

	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 20, 18))
	FoxTheme.attach_ritual_corners(pause_panel, FoxTheme.RED, 10.0)
	cc.add_child(pause_panel)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(360.0, 0.0)
	vb.add_theme_constant_override("separation", 12)
	pause_panel.add_child(vb)

	var pause_hdr := FoxTheme.make_ritual_header("/SYS/PAUSE // ПАУЗА", "⟁", FoxTheme.RED, "pause")
	vb.add_child(pause_hdr["root"])

	var resume := Button.new()
	resume.text = "ПРОДОЛЖИТЬ"
	RitualIcon.attach_to_button(resume, "sigil", FoxTheme.RED, 16.0, 12.0)
	FoxTheme.style_button(resume, FoxTheme.RED, true, 12, 8, true)
	FoxTheme.attach_button_fx(resume)
	resume.pressed.connect(func() -> void: _set_paused(false))
	vb.add_child(resume)

	var p_settings_btn := Button.new()
	p_settings_btn.text = "НАСТРОЙКИ"
	RitualIcon.attach_to_button(p_settings_btn, "settings", FoxTheme.RED, 16.0, 12.0)
	FoxTheme.style_button(p_settings_btn, FoxTheme.RED, false, 12, 8)
	FoxTheme.attach_button_fx(p_settings_btn)
	p_settings_btn.pressed.connect(func() -> void:
		if pause_panel != null:
			pause_panel.visible = false
		if pause_settings_panel != null:
			pause_settings_panel.visible = true
	)
	vb.add_child(p_settings_btn)

	pause_sound_btn = Button.new()
	pause_sound_btn.text = "ЗВУК: ВКЛ" if Audio.sound_on else "ЗВУК: ВЫКЛ"
	RitualIcon.attach_to_button(pause_sound_btn, "system", FoxTheme.RED, 16.0, 12.0)
	FoxTheme.style_button(pause_sound_btn, FoxTheme.RED, false, 12, 8)
	FoxTheme.attach_button_fx(pause_sound_btn)
	pause_sound_btn.pressed.connect(func() -> void:
		Audio.set_sound(not Audio.sound_on)
		pause_sound_btn.text = "ЗВУК: ВКЛ" if Audio.sound_on else "ЗВУК: ВЫКЛ"
	)
	vb.add_child(pause_sound_btn)

	var to_menu := Button.new()
	to_menu.text = "В ГЛАВНОЕ МЕНЮ"
	RitualIcon.attach_to_button(to_menu, "pause", FoxTheme.RED, 16.0, 12.0)
	FoxTheme.style_button(to_menu, FoxTheme.RED, false, 12, 8)
	FoxTheme.attach_button_fx(to_menu)
	to_menu.pressed.connect(_go_to_menu)
	vb.add_child(to_menu)

	var hint := Label.new()
	hint.text = "Прогресс сохраняется автоматически."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 11)
	vb.add_child(hint)

	pause_settings_panel = SettingsPanel.new()
	pause_settings_panel.visible = false
	pause_settings_panel.closed.connect(func() -> void:
		pause_settings_panel.visible = false
		if pause_panel != null:
			pause_panel.visible = true
	)
	pause_settings_panel.shake_preview.connect(func(mult: float) -> void:
		if mult > 0.0 and not FoxSettings.reduce_noise:
			shake_time = 0.25
	)
	cc.add_child(pause_settings_panel)

func _set_paused(on: bool) -> void:
	if pause_settings_panel != null:
		pause_settings_panel.visible = false
	if pause_sound_btn != null:
		pause_sound_btn.text = "ЗВУК: ВКЛ" if Audio.sound_on else "ЗВУК: ВЫКЛ"
	if on:
		if pause_panel != null:
			pause_panel.visible = true
		FoxTheme.animate_modal_open(pause_overlay, pause_panel)
		GameState.save_game()
	else:
		FoxTheme.animate_modal_close(pause_overlay, pause_panel)
	if tick_timer != null and is_instance_valid(tick_timer):
		tick_timer.paused = on
	if _typewriter_timer != null and is_instance_valid(_typewriter_timer):
		_typewriter_timer.paused = on

func _go_to_menu() -> void:
	GameState.save_game()
	if is_inside_tree():
		FoxTransitionScript.transition_to(get_tree(), "res://scenes/main_menu.tscn", FoxTheme.RED)
