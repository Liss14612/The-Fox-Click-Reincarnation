extends Control

const MAIN_SCENE := "res://scenes/main.tscn"
const INTRO_SCENE := "res://scenes/intro.tscn"
const CRT_SHADER := "res://shaders/fox_crt.gdshader"
const FoxTransitionScript := preload("res://scripts/fox_transition.gd")
const AchievementsModalScript := preload("res://scripts/achievements_modal.gd")
const TITLE_TEXT := "THE FOX CLICK\nREINCARNATION"
const GLITCH_GLYPHS := "#%&@01▓░▒/\\"
const SEAL_SCALE := 1.35
const SAVE_FILE_FALLBACK := "user://fox_save.json"

@onready var bg: MenuBackground = %MenuBackground
@onready var visual: Control = %Visual
@onready var fox: MenuFox = %MenuFox
@onready var seal_holder: Control = %SealHolder
@onready var tag_lbl: Label = %TagLabel
@onready var title_lbl: Label = %TitleLabel
@onready var voice_lbl: Label = %VoiceLabel
@onready var version_lbl: Label = %VersionLabel
@onready var continue_btn: Button = %ContinueButton
@onready var new_btn: Button = %NewGameButton
@onready var ach_btn: Button = %AchievementsButton
@onready var settings_btn: Button = %SettingsButton
@onready var credits_btn: Button = %CreditsButton
@onready var quit_btn: Button = %QuitButton
@onready var shade: ColorRect = %Shade
@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var legacy_archive_panel: PanelContainer = %ArchivePanel
@onready var confirm_panel: PanelContainer = %ConfirmPanel
@onready var confirm_lbl: Label = %ConfirmLabel
@onready var yes_btn: Button = %YesButton
@onready var no_btn: Button = %NoButton
@onready var info_panel: PanelContainer = %InfoPanel
@onready var info_lbl: Label = %InfoLabel
@onready var info_close_btn: Button = %InfoCloseButton
@onready var crt_overlay: ColorRect = %CrtOverlay
@onready var flash: ColorRect = %Flash
@onready var fade: ColorRect = %Fade

var _seal: CoreSigilButton
var _entering: bool = false
var _user_interacted: bool = false
var _open_panel: Control = null
var _has_save: bool = false
var _crt_mat: ShaderMaterial
var _ach_wrap: MarginContainer
var _ach_modal: AchievementsModalScript

func _get_save_path() -> String:
	if "SAVE_PATH" in GameData:
		return str(GameData.SAVE_PATH)
	return SAVE_FILE_FALLBACK

func _ready() -> void:
	_user_interacted = false
	fade.color = Color(0.027, 0.008, 0.016, 1.0)
	fade.modulate = Color(1.0, 1.0, 1.0, 1.0)
	fade.visible = true
	flash.color = Color(0.0, 0.0, 0.0, 1.0)
	flash.modulate = Color(1.0, 1.0, 1.0, 0.0)
	flash.visible = false
	visual.visible = true
	_sync_bg_layout()

	if legacy_archive_panel != null:
		legacy_archive_panel.visible = false

	_has_save = FileAccess.file_exists(_get_save_path())
	_apply_mono_theme()
	_style_texts()
	_style_menu_buttons()
	_style_panels()
	_build_achievements_modal()
	_build_seal()
	_setup_crt()
	if bg != null:
		bg.setup(GameState.last_phase if _has_save else 1, GameState.reinc if _has_save else 0)

	for p: Control in [shade, settings_panel, _ach_wrap, confirm_panel, info_panel]:
		if p != null:
			p.visible = false

	continue_btn.disabled = not _has_save
	continue_btn.pressed.connect(_enter_game)
	new_btn.pressed.connect(_on_new_game)
	ach_btn.pressed.connect(_open_archive)
	settings_btn.pressed.connect(func() -> void: _show_panel(settings_panel))
	credits_btn.pressed.connect(func() -> void: _show_panel(info_panel))
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	yes_btn.pressed.connect(func() -> void:
		_hide_panels()
		_wipe_progress()
		_enter_game()
	)
	no_btn.pressed.connect(_hide_panels)
	info_close_btn.pressed.connect(_hide_panels)
	settings_panel.closed.connect(_hide_panels)
	settings_panel.shake_preview.connect(_shake)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_hide_panels()
	)
	for b: Button in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn, yes_btn, no_btn, info_close_btn]:
		b.mouse_entered.connect(func() -> void:
			if _user_interacted and not _entering and not b.disabled:
				Audio.play_sfx("ui")
		)
		b.focus_entered.connect(func() -> void:
			if _user_interacted and not _entering and not b.disabled:
				Audio.play_sfx("ui")
		)
	if not FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.connect(_on_reduce_noise_changed)

	visual.resized.connect(_layout_visual)
	title_lbl.resized.connect(func() -> void:
		title_lbl.pivot_offset = title_lbl.size * 0.5
	)
	title_lbl.text = TITLE_TEXT
	_layout_visual()
	_apply_noise_mode()

	await get_tree().process_frame
	if not is_inside_tree():
		return
	visual.visible = true

	var fade_tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade_tw.tween_property(fade, "modulate:a", 0.0, 0.75)

	_type_voice_line()
	(continue_btn if _has_save else new_btn).grab_focus()
	_title_glitch_loop()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton:
		_user_interacted = true

func _exit_tree() -> void:
	if FoxSettings.reduce_noise_changed.is_connected(_on_reduce_noise_changed):
		FoxSettings.reduce_noise_changed.disconnect(_on_reduce_noise_changed)

func _on_reduce_noise_changed(_on: bool) -> void:
	_apply_noise_mode()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _open_panel != null:
		_hide_panels()
		get_viewport().set_input_as_handled()

func _apply_mono_theme() -> void:
	theme = FoxTheme.build_theme(14)

func _style_texts() -> void:
	title_lbl.add_theme_font_size_override("font_size", 42)
	title_lbl.add_theme_color_override("font_color", FoxTheme.RED)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	voice_lbl.add_theme_font_size_override("font_size", 15)
	voice_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	voice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	version_lbl.add_theme_font_size_override("font_size", 12)
	version_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
	version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _style_menu_buttons() -> void:
	continue_btn.text = "ПРОДОЛЖИТЬ"
	new_btn.text = "НОВАЯ ИГРА"
	ach_btn.text = "ДОСТИЖЕНИЯ"
	settings_btn.text = "НАСТРОЙКИ"
	credits_btn.text = "АВТОРЫ"
	quit_btn.text = "ВЫХОД"
	yes_btn.text = "ДА"
	no_btn.text = "НЕТ"
	info_close_btn.text = "ЗАКРЫТЬ"

	var icon_map := {
		continue_btn: "sigil",
		new_btn: "blood",
		ach_btn: "trophy",
		settings_btn: "settings",
		credits_btn: "system",
		quit_btn: "pause",
		yes_btn: "blood",
		no_btn: "pause",
		info_close_btn: "sigil"
	}
	for b: Button in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn, yes_btn, no_btn, info_close_btn]:
		var primary := (b == continue_btn and _has_save) or (b == new_btn and not _has_save) or (b == yes_btn)
		var is_main_btn := b in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn]
		RitualIcon.attach_to_button(b, str(icon_map.get(b, "sigil")), FoxTheme.RED, 18.0 if is_main_btn else 16.0, 14.0)
		FoxTheme.style_button(b, FoxTheme.RED, primary, 18, 12, primary or b in [continue_btn, new_btn, ach_btn, settings_btn, yes_btn])
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", 16)
		FoxTheme.attach_button_fx(b, 1.02, 0.97)
	for b: Button in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn]:
		b.custom_minimum_size = Vector2(380.0, 48.0)
	FoxTheme.sync_button_state(continue_btn, continue_btn != null and not continue_btn.disabled)

func _style_panels() -> void:
	for p: PanelContainer in [confirm_panel, info_panel]:
		p.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 20, 18))
		FoxTheme.attach_ritual_corners(p, FoxTheme.RED, 9.0)
	confirm_lbl.text = "⸸  " + confirm_lbl.text
	confirm_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	confirm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_lbl.custom_minimum_size = Vector2(420.0, 0.0)
	info_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	info_lbl.add_theme_font_size_override("font_size", 15)
	info_lbl.add_theme_constant_override("line_spacing", 6)
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.custom_minimum_size = Vector2(420.0, 0.0)
	info_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _build_achievements_modal() -> void:
	_ach_wrap = MarginContainer.new()
	_ach_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ach_wrap.add_theme_constant_override("margin_left", 60)
	_ach_wrap.add_theme_constant_override("margin_right", 60)
	_ach_wrap.add_theme_constant_override("margin_top", 44)
	_ach_wrap.add_theme_constant_override("margin_bottom", 44)
	_ach_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	_ach_wrap.visible = false
	add_child(_ach_wrap)
	move_child(_ach_wrap, shade.get_index() + 1)

	_ach_modal = AchievementsModalScript.new()
	_ach_modal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ach_modal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ach_modal.closed.connect(_hide_panels)
	_ach_wrap.add_child(_ach_modal)

func _setup_crt() -> void:
	if not ResourceLoader.exists(CRT_SHADER):
		crt_overlay.visible = false
		return
	_crt_mat = ShaderMaterial.new()
	_crt_mat.shader = load(CRT_SHADER)
	crt_overlay.material = _crt_mat

func _apply_noise_mode() -> void:
	var calm: bool = FoxSettings.reduce_noise
	if _crt_mat:
		_crt_mat.set_shader_parameter("aberration", 0.0 if calm else 0.00022)
		_crt_mat.set_shader_parameter("scanline_alpha", 0.0 if calm else 0.04)
		_crt_mat.set_shader_parameter("tear_strength", 0.0)
	crt_overlay.visible = _crt_mat != null
	if bg != null:
		bg.set_calm(calm)
	_restore_title()

func _build_seal() -> void:
	_seal = CoreSigilButton.new()
	_seal.custom_minimum_size = Vector2(244.0, 244.0)
	_seal.size = Vector2(244.0, 244.0)
	_seal.tier = 2
	_seal.scale = Vector2(SEAL_SCALE, SEAL_SCALE)
	_seal.pivot_offset = _seal.size * 0.5
	seal_holder.add_child(_seal)
	_seal.clicked.connect(func(_gp: Vector2) -> void:
		_seal.trigger_hit_vfx(randf() < 0.12)
		fox.poke()
		Audio.play_sfx("click")
		if FoxSettings.button_bounce and not FoxSettings.reduce_noise:
			var tw := create_tween()
			tw.tween_property(_seal, "scale", Vector2.ONE * SEAL_SCALE * 0.9, 0.05)
			tw.tween_property(_seal, "scale", Vector2.ONE * SEAL_SCALE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

func _layout_visual() -> void:
	var s := visual.size
	seal_holder.position = s * Vector2(0.30, 0.55) - Vector2(122.0, 122.0)
	fox.position = s * Vector2(0.70, 0.52) - fox.custom_minimum_size * 0.5
	fox.size = fox.custom_minimum_size
	_sync_bg_layout()
	_queue_bg_sync()

func _sync_bg_layout() -> void:
	if _seal == null:
		return
	var xf := visual.get_global_transform()
	var sc: Vector2 = xf.get_scale()
	var s := visual.size
	var ui := Rect2()
	var first := true
	for c: Control in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn]:
		var r := c.get_global_rect()
		ui = r if first else ui.merge(r)
		first = false
	ui = ui.expand(tag_lbl.get_global_rect().position)
	bg.set_layout(
		xf * (s * Vector2(0.30, 0.55)),
		_seal.size.x * SEAL_SCALE * 0.5 * sc.x,
		xf * (s * Vector2(0.70, 0.52)),
		fox.size * 0.5 * sc,
		ui
	)

func _queue_bg_sync() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		_sync_bg_layout()

func _title_glitch_loop() -> void:
	while is_inside_tree() and not _entering:
		var calm: bool = FoxSettings.reduce_noise
		var wait_sec: float = randf_range(6.5, 11.0) if calm else randf_range(2.2, 4.8)
		await get_tree().create_timer(wait_sec).timeout
		if not is_inside_tree() or _entering:
			return
		var tw := create_tween()
		if calm:
			tw.tween_callback(_scramble_title_soft)
			tw.tween_interval(0.05)
		else:
			for _i in range(randi_range(2, 3)):
				tw.tween_callback(_scramble_title)
				tw.tween_interval(randf_range(0.035, 0.07))
		tw.tween_callback(_restore_title)

func _scramble_title_soft() -> void:
	if _entering:
		return
	var chars: PackedStringArray = TITLE_TEXT.split("")
	var tries: int = 0
	while tries < chars.size():
		var i := randi() % chars.size()
		if chars[i] != " " and chars[i] != "\n":
			chars[i] = GLITCH_GLYPHS[randi() % GLITCH_GLYPHS.length()]
			break
		tries += 1
	title_lbl.text = "".join(chars)

func _scramble_title() -> void:
	if _entering:
		return
	var chars: PackedStringArray = TITLE_TEXT.split("")
	for _n in range(randi_range(2, 4)):
		var i := randi() % chars.size()
		if chars[i] != " " and chars[i] != "\n":
			chars[i] = GLITCH_GLYPHS[randi() % GLITCH_GLYPHS.length()]
	title_lbl.text = "".join(chars)
	title_lbl.scale = Vector2(randf_range(0.97, 1.04), 1.0)
	title_lbl.modulate = Color(1.0, 0.45, 0.5, 1.0) if randf() < 0.5 else Color.WHITE

func _restore_title() -> void:
	title_lbl.text = TITLE_TEXT
	title_lbl.scale = Vector2.ONE
	title_lbl.modulate = Color.WHITE

func _voice_text() -> String:
	if GameState.reinc > 0:
		return "> Fox OS: Снова ты? Реинкарнация №%d." % GameState.reinc
	if _has_save:
		return "> Fox OS: Ты вернулся. Фаза %d. Я не скучал." % GameState.last_phase
	return "> Fox OS: Я ждал тебя. Нажми."

func _type_voice_line() -> void:
	voice_lbl.text = _voice_text()
	voice_lbl.visible_ratio = 0.0
	var dur := maxf(0.4, float(voice_lbl.text.length()) * 0.03)
	create_tween().tween_property(voice_lbl, "visible_ratio", 1.0, dur)

func _show_panel(p: Control) -> void:
	if _entering:
		return
	_hide_panels(true)
	_open_panel = p
	var target_box: Control = _ach_modal if p == _ach_wrap else p
	if p == _ach_wrap:
		_ach_wrap.visible = true
	FoxTheme.animate_modal_open(shade, target_box)
	if p != _ach_wrap:
		p.visible = true

func _hide_panels(instant: bool = false) -> void:
	if _open_panel == null:
		return
	var p := _open_panel
	_open_panel = null
	var target_box: Control = _ach_modal if p == _ach_wrap else p
	if instant:
		p.visible = false
		shade.visible = false
		return
	FoxTheme.animate_modal_close(shade, target_box, func() -> void:
		if is_instance_valid(p):
			p.visible = false
	)

func _open_archive() -> void:
	if _ach_modal != null:
		_ach_modal.refresh_and_prepare()
	_show_panel(_ach_wrap)

func _on_new_game() -> void:
	if _has_save:
		confirm_lbl.text = "ПЕРЕЗАПИСАТЬ СОХРАНЕНИЕ?\nВесь прогресс забега и реинкарнаций будет удалён. Достижения останутся."
		_show_panel(confirm_panel)
		no_btn.grab_focus()
	else:
		_enter_game()

func _wipe_progress() -> void:
	if GameState.has_method("reset_all_state"):
		GameState.reset_all_state()
	elif GameState.has_method("_reset_all_state"):
		GameState._reset_all_state()
	if "purge" in Mutations:
		Mutations.purge()
	GameState.state_changed.emit()
	GameState.save_game()
	_has_save = false

func _shake(mult: float) -> void:
	if mult <= 0.0 or _entering:
		return
	var scale_mult: float = 0.25 if FoxSettings.reduce_noise else 1.0
	var amp := 12.0 * mult * scale_mult
	var sh := create_tween()
	for _i in range(5):
		sh.tween_property(self, "position", Vector2(randf_range(-amp, amp), randf_range(-amp, amp) * 0.6), 0.03)
	sh.tween_property(self, "position", Vector2.ZERO, 0.03)

func _enter_game() -> void:
	if _entering:
		return
	_entering = true
	_hide_panels(true)
	for b: Button in [continue_btn, new_btn, ach_btn, settings_btn, credits_btn, quit_btn]:
		b.disabled = true
	Audio.play_sfx("crit")
	Audio.play_sfx("click")

	position = Vector2.ZERO
	_restore_title()
	flash.visible = false
	flash.modulate.a = 0.0

	var next_scene: String = MAIN_SCENE
	if not _has_save and ResourceLoader.exists(INTRO_SCENE):
		next_scene = INTRO_SCENE
	FoxTransitionScript.transition_to(get_tree(), next_scene, FoxTheme.RED)
