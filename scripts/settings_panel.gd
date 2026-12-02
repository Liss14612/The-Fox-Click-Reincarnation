class_name SettingsPanel
extends PanelContainer

signal closed
signal shake_preview(mult: float)

var _toggle_btns: Dictionary = {} # key: String -> Button
var _slider_controls: Dictionary = {} # key: String -> { "slider": HSlider, "label": Label }
var _settings_changed_cb: Callable
var _close_btn: Button

func _ready() -> void:
	add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 18, 16))
	custom_minimum_size = Vector2(680.0, 500.0)
	FoxTheme.attach_ritual_corners(self, FoxTheme.RED, 10.0)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var hdr_info := FoxTheme.make_ritual_header("/SYS/CONFIG // НАСТРОЙКИ", "⟁", FoxTheme.RED, "settings")
	root.add_child(hdr_info["root"])
	var head: HBoxContainer = hdr_info["hbox"]

	_close_btn = Button.new()
	_close_btn.text = "ЗАКРЫТЬ"
	FoxTheme.style_button(_close_btn, FoxTheme.RED, false, 12, 6)
	FoxTheme.attach_button_fx(_close_btn)
	_close_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		closed.emit()
	)
	head.add_child(_close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(scroll.get_v_scroll_bar())
	root.add_child(scroll)

	var sections := VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation", 12)
	scroll.add_child(sections)

	var sec_video := _make_section(sections, "◈ ЭКРАН И ГРАФИКА")
	_toggle(sec_video, "Полноэкранный режим", "fullscreen", "Развернуть окно на весь экран")
	_slider(sec_video, "Тряска экрана", "screen_shake", true, "Интенсивность тряски при критах и смене фаз")
	_toggle(sec_video, "Упругий отскок кнопок", "button_bounce", "Плавная Tween-отдача при нажатии")

	var sec_access := _make_section(sections, "◈ ДОСТУПНОСТЬ И СНИЖЕНИЕ ШУМА")
	_toggle(sec_access, "Снизить визуальный шум / CRT", "reduce_noise", "Отключает мерцание, хроматическую аберрацию, вспышки и тряску (цвета сохраняются)")
	_toggle(sec_access, "Авто-клик при зажатии", "autoclick_hold", "Удерживание ЛКМ/ПКМ по печати автоматически повторяет клики")

	var sec_audio := _make_section(sections, "◈ ЗВУК")
	_slider(sec_audio, "Общая громкость", "master_volume", false, "Мастер-громкость синтезатора и эффектов")
	_toggle(sec_audio, "Звук интерфейса и кликов", "sfx_on", "Включение/выключение звуковых эффектов (SFX)")

	_settings_changed_cb = Callable(self, "_on_external_setting_changed")
	if not FoxSettings.changed.is_connected(_settings_changed_cb):
		FoxSettings.changed.connect(_settings_changed_cb)

func _exit_tree() -> void:
	if _settings_changed_cb.is_valid() and FoxSettings.changed.is_connected(_settings_changed_cb):
		FoxSettings.changed.disconnect(_settings_changed_cb)

func _make_section(parent: VBoxContainer, title_txt: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 4, 14, 10))
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(lbl)

	return vb

func _row(page: VBoxContainer, text: String, hint: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.tooltip_text = hint
	page.add_child(row)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)

	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", FoxTheme.TEXT)
	l.add_theme_font_size_override("font_size", 14)
	vb.add_child(l)

	if hint != "":
		var hl := Label.new()
		hl.text = hint
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
		hl.add_theme_font_size_override("font_size", 11)
		vb.add_child(hl)

	return row

func _toggle(page: VBoxContainer, text: String, key: String, hint: String = "") -> void:
	var row := _row(page, text, hint)
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(114.0, 32.0)
	var initial_on := bool(FoxSettings.get(key))
	b.set_pressed_no_signal(initial_on)
	_apply_toggle_visual(b, initial_on)
	FoxTheme.attach_button_fx(b)
	b.toggled.connect(_on_toggle_pressed.bind(key))
	row.add_child(b)
	_toggle_btns[key] = b

func _apply_toggle_visual(b: Button, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	b.text = "ВКЛ" if on else "ВЫКЛ"
	FoxTheme.style_button(b, FoxTheme.RED, on, 10, 5)

func _on_toggle_pressed(on: bool, key: String) -> void:
	if not is_inside_tree():
		return
	FoxSettings.set_value(key, on)
	if _toggle_btns.has(key):
		_apply_toggle_visual(_toggle_btns[key], on)
	Audio.play_sfx("click")

func _on_external_setting_changed(key: String) -> void:
	if not is_inside_tree():
		return
	if _toggle_btns.has(key):
		var b: Button = _toggle_btns[key]
		if b != null and is_instance_valid(b):
			var target_on := bool(FoxSettings.get(key))
			if b.button_pressed != target_on:
				b.set_pressed_no_signal(target_on)
			_apply_toggle_visual(b, target_on)
	if _slider_controls.has(key):
		var entry: Dictionary = _slider_controls[key]
		var sl: HSlider = entry["slider"]
		var lbl: Label = entry["label"]
		var v := float(FoxSettings.get(key))
		if sl != null and is_instance_valid(sl) and not is_equal_approx(sl.value, v):
			sl.set_value_no_signal(v)
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%d%%" % int(round(v * 100.0))

func _slider(page: VBoxContainer, text: String, key: String, preview_shake: bool, hint: String = "") -> void:
	var row := _row(page, text, hint)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.01
	sl.value = float(FoxSettings.get(key))
	sl.custom_minimum_size = Vector2(200.0, 26.0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = FoxTheme.BG
	track.set_border_width_all(1)
	track.border_color = FoxTheme.LINE
	track.set_corner_radius_all(3)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = FoxTheme.RED
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	row.add_child(sl)
	var val := Label.new()
	val.custom_minimum_size = Vector2(48.0, 0.0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_color_override("font_color", FoxTheme.TEXT)
	val.add_theme_font_size_override("font_size", 13)
	val.text = "%d%%" % int(round(sl.value * 100.0))
	row.add_child(val)
	_slider_controls[key] = { "slider": sl, "label": val }
	sl.value_changed.connect(_on_slider_value_changed.bind(key, val))
	sl.drag_ended.connect(_on_slider_drag_ended.bind(preview_shake))

func _on_slider_value_changed(v: float, key: String, lbl: Label) -> void:
	if not is_inside_tree():
		return
	FoxSettings.set_value(key, v)
	if lbl != null and is_instance_valid(lbl):
		lbl.text = "%d%%" % int(round(v * 100.0))

func _on_slider_drag_ended(_changed: bool, preview_shake: bool) -> void:
	if not is_inside_tree():
		return
	Audio.play_sfx("click")
	if preview_shake:
		shake_preview.emit(FoxSettings.screen_shake)
