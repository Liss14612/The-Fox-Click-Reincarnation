class_name DebugOverlay
extends ColorRect

signal open_deal_requested
signal clear_glitches_requested

const DEBUG_QUOTES: Array[String] = [
	"DBG // КОНТРОЛЬНЫЙ СИГНАЛ ЯДРА 146 ПРИНЯТ.",
	"DBG // Я вижу твои брейкпоинты, разработчик.",
	"DBG // ПРОВЕРКА ПЕРИМЕТРА: ВСЕ КОНТУРЫ ПОД НАПРЯЖЕНИЕМ.",
	"DBG // КТО ТЕСТИРУЕТ ЛОГ — ТОТ СТАНОВИТСЯ ЛОГОМ."
]

var panel: PanelContainer
var _diag_lbl: Label
var _diag_timer: Timer
var _phase_btns: Array[Button] = []
var _last_diag_phase: int = -1
var _total_tree_nodes: int = 0
var _quote_idx: int = 0

func _ready() -> void:
	if not OS.is_debug_build():
		visible = false
		return

	color = Color(0.027, 0.008, 0.016, 0.88)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close()
	)

	_total_tree_nodes = _count_total_tree_nodes()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(margin)

	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cc.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(cc)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.AMBER, FoxTheme.PANEL_BG, 1, 6, 18, 16))
	FoxTheme.attach_ritual_corners(panel, FoxTheme.AMBER, 10.0)
	cc.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var hdr := FoxTheme.make_ritual_header("РИТУАЛЬНАЯ КОНСОЛЬ РАЗРАБОТЧИКА [ DBG // F12 ]", "◈", FoxTheme.AMBER, "debug")
	root_vb.add_child(hdr["root"])
	var hdr_hbox: HBoxContainer = hdr["hbox"]

	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ [ESC]"
	RitualIcon.attach_to_button(close_btn, "pause", FoxTheme.AMBER, 14.0, 8.0)
	FoxTheme.style_button(close_btn, FoxTheme.AMBER, false, 10, 6)
	FoxTheme.attach_button_fx(close_btn)
	close_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		close()
	)
	hdr_hbox.add_child(close_btn)

	# --- Живая диагностика в шапке консоли
	var diag_panel := PanelContainer.new()
	diag_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.BG, 1, 5, 12, 8))
	root_vb.add_child(diag_panel)

	_diag_lbl = Label.new()
	_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diag_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	_diag_lbl.add_theme_font_size_override("font_size", 12)
	_diag_lbl.add_theme_constant_override("line_spacing", 4)
	diag_panel.add_child(_diag_lbl)

	# --- Прокручиваемая рабочая зона с 4 блоками
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(scroll.get_v_scroll_bar())
	root_vb.add_child(scroll)

	var blocks_vb := VBoxContainer.new()
	blocks_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blocks_vb.add_theme_constant_override("separation", 10)
	scroll.add_child(blocks_vb)

	_build_economy_block(blocks_vb)
	_build_phases_block(blocks_vb)
	_build_rituals_block(blocks_vb)
	_build_meta_block(blocks_vb)

	_diag_timer = Timer.new()
	_diag_timer.wait_time = 0.25
	_diag_timer.autostart = false
	_diag_timer.timeout.connect(_refresh_diagnostics)
	add_child(_diag_timer)

func _exit_tree() -> void:
	if _diag_timer != null and is_instance_valid(_diag_timer):
		_diag_timer.stop()

func open() -> void:
	if not OS.is_debug_build():
		return
	_refresh_diagnostics()
	if _diag_timer != null and is_instance_valid(_diag_timer):
		_diag_timer.start()
	FoxTheme.animate_modal_open(self, panel)

func close() -> void:
	if _diag_timer != null and is_instance_valid(_diag_timer):
		_diag_timer.stop()
	FoxTheme.animate_modal_close(self, panel)

func toggle() -> void:
	if not OS.is_debug_build():
		return
	if visible:
		close()
	else:
		open()

func _make_block(parent: VBoxContainer, title_txt: String, icon_kind: String, accent: Color = FoxTheme.RED) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 5, 12, 10))
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	vb.add_child(h)

	var ico := RitualIcon.new()
	ico.icon_kind = icon_kind
	ico.accent_color = accent
	ico.custom_minimum_size = Vector2(15, 15)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ico)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.add_theme_color_override("font_color", accent)
	lbl.add_theme_font_size_override("font_size", 12)
	h.add_child(lbl)

	return vb

func _dbg_btn(parent: Control, label_txt: String, icon_kind: String, accent: Color, on_press: Callable, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 12)
	if icon_kind != "":
		RitualIcon.attach_to_button(btn, icon_kind, accent, 14.0, 8.0)
	FoxTheme.style_button(btn, accent, primary, 10, 6)
	FoxTheme.attach_button_fx(btn, 1.015, 0.98)
	btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		on_press.call()
		_refresh_diagnostics()
	)
	parent.add_child(btn)
	return btn

func _build_economy_block(parent: VBoxContainer) -> void:
	var vb := _make_block(parent, "[ РЕСУРСЫ И ЭКОНОМИКА ]", "blood", FoxTheme.AMBER)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vb.add_child(row1)
	_dbg_btn(row1, "+1K", "blood", FoxTheme.RED, func() -> void:
		GameState.earn(1.0e3)
		GameState.state_changed.emit()
	)
	_dbg_btn(row1, "+1M", "blood", FoxTheme.RED, func() -> void:
		GameState.earn(1.0e6)
		GameState.state_changed.emit()
	)
	_dbg_btn(row1, "+1B", "blood", FoxTheme.RED, func() -> void:
		GameState.earn(1.0e9)
		GameState.state_changed.emit()
	)
	_dbg_btn(row1, "+1e50", "sigil", FoxTheme.AMBER, func() -> void:
		GameState.earn(BigNum.new(1.0, 50))
		GameState.state_changed.emit()
	)
	_dbg_btn(row1, "+1e305 (MAX)", "sigil", FoxTheme.AMBER, func() -> void:
		GameState.earn(BigNum.new(1.0, 305))
		GameState.state_changed.emit()
	)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vb.add_child(row2)
	_dbg_btn(row2, "×10 МОНЕТ", "nodes", FoxTheme.RED, func() -> void:
		if GameState.coins == null or GameState.coins.mantissa <= 0.0:
			GameState.earn(10.0)
		else:
			GameState.earn(GameState.coins.mul_float(9.0))
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "СБРОС МОНЕТ (0)", "pause", FoxTheme.RED, func() -> void:
		GameState.coins = BigNum.zero()
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "+10 ОСК.", "evolution", FoxTheme.AMBER, func() -> void:
		GameState.shards += 10
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "+100 ОСК.", "evolution", FoxTheme.AMBER, func() -> void:
		GameState.shards += 100
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "+1000 ОСК.", "evolution", FoxTheme.AMBER, func() -> void:
		GameState.shards += 1000
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "+1 РЕИНКАРН.", "evolution", FoxTheme.AMBER, func() -> void:
		GameState.reinc += 1
		GameState.reincarnated.emit(0)
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)

func _build_phases_block(parent: VBoxContainer) -> void:
	var vb := _make_block(parent, "[ ФАЗЫ И ЭВОЛЮЦИЯ ]", "evolution", FoxTheme.RED)

	var step_row := HBoxContainer.new()
	step_row.add_theme_constant_override("separation", 6)
	vb.add_child(step_row)

	_dbg_btn(step_row, "-1 ФАЗА", "pause", FoxTheme.RED, func() -> void:
		var cur_p: int = Economy.phase_of(GameState)
		GameState.debug_set_phase(maxi(1, cur_p - 1))
	)
	_dbg_btn(step_row, "+1 ФАЗА", "evolution", FoxTheme.RED, func() -> void:
		var cur_p: int = Economy.phase_of(GameState)
		GameState.debug_set_phase(mini(GameData.PHASES.size(), cur_p + 1))
	)
	_dbg_btn(step_row, "ИЗУЧИТЬ ВСЕ ПЕРКИ ДРЕВА", "sigil", FoxTheme.AMBER, func() -> void:
		for br: Dictionary in GameData.TREE_BRANCHES:
			var bkey: String = str(br.get("key", ""))
			var bridge_dict: Dictionary = br.get("bridge", {})
			var bridge_id: String = str(bridge_dict.get("id", "br_" + bkey))
			GameState.tree[bridge_id] = true
			var nodes_arr: Array = br.get("nodes", [])
			for i: int in range(nodes_arr.size()):
				GameState.tree[GameState.tree_node_id(bkey, i)] = true
		GameState.recompute_perks()
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)
	_dbg_btn(step_row, "СБРОСИТЬ ДРЕВО ЭВОЛЮЦИИ", "pause", FoxTheme.RED, func() -> void:
		GameState.tree.clear()
		GameState.spent = 0
		GameState.recompute_perks()
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)

	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(grid)

	_phase_btns.clear()
	for p_num: int in range(1, GameData.PHASES.size() + 1):
		var p_idx: int = p_num - 1
		var p_name: String = str(GameData.PHASES[p_idx].get("name", "Фаза %d" % p_num))
		var pb := _dbg_btn(grid, "Ф%d" % p_num, "", FoxTheme.RED, func() -> void:
			GameState.debug_set_phase(p_num)
		)
		pb.tooltip_text = "Фаза %d: %s" % [p_num, p_name]
		_phase_btns.append(pb)

func _build_rituals_block(parent: VBoxContainer) -> void:
	var vb := _make_block(parent, "[ РИТУАЛЫ И СОБЫТИЯ ]", "debug", FoxTheme.RED)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vb.add_child(row1)

	_dbg_btn(row1, "СПАВН ERROR 146", "debug", FoxTheme.AMBER, func() -> void:
		close()
		GameState.glitch_spawn_requested.emit(1)
	)
	_dbg_btn(row1, "СДЕЛКА С ДЬЯВОЛОМ", "blood", FoxTheme.AMBER, func() -> void:
		close()
		open_deal_requested.emit()
	)
	_dbg_btn(row1, "ВЫБОР МУТАЦИИ", "nodes", FoxTheme.RED, func() -> void:
		if Mutations.active.size() >= Mutations.POOL.size():
			Fox.say_forced("DBG // ВСЕ ШТАММЫ УЖЕ АКТИВНЫ. ОЧИСТИ БАФФЫ/МУТАЦИИ.")
			return
		close()
		Mutations.offer()
	)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vb.add_child(row2)

	_dbg_btn(row2, "АКТИВИРОВАТЬ БАФФ (×7)", "sigil", FoxTheme.AMBER, func() -> void:
		GameState.buff_until = Time.get_unix_time_from_system() + GameData.BUFF_SEC + float(GameState.perks.get("glitch_buff_add", 0.0))
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "ОЧИСТИТЬ БАФФЫ/ГЛИТЧИ", "pause", FoxTheme.RED, func() -> void:
		GameState.fx.clear()
		GameState.buff_until = 0.0
		Mutations.purge()
		clear_glitches_requested.emit()
		GameState.state_changed.emit()
	)
	_dbg_btn(row2, "РЕПЛИКА ЛИСА", "system", FoxTheme.RED, func() -> void:
		var q: String = DEBUG_QUOTES[_quote_idx % DEBUG_QUOTES.size()]
		_quote_idx += 1
		Fox.say_forced(q)
	)

func _build_meta_block(parent: VBoxContainer) -> void:
	var vb := _make_block(parent, "[ МЕТА И СОХРАНЕНИЯ ]", "trophy", FoxTheme.RED)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	_dbg_btn(row, "СЛУЧАЙНАЯ АЧИВКА", "trophy", FoxTheme.AMBER, func() -> void:
		Achievements.unlock_random()
		GameState.state_changed.emit()
	)
	_dbg_btn(row, "ОТКРЫТЬ ВСЕ 146", "trophy", FoxTheme.AMBER, func() -> void:
		Achievements.unlock_all()
		GameState.state_changed.emit()
	)
	_dbg_btn(row, "СБРОС АЧИВОК", "pause", FoxTheme.RED, func() -> void:
		Achievements.reset_all()
		GameState.state_changed.emit()
	)
	_dbg_btn(row, "СОХРАНИТЬ ИГРУ", "system", FoxTheme.RED, func() -> void:
		GameState.save_game()
		Fox.say_forced("DBG // СОХРАНЕНИЕ ЗАПИСАНО НА ДИСК.")
	)
	_dbg_btn(row, "СБРОС ЗАБЕГА", "blood", FoxTheme.RED, func() -> void:
		GameState.reset_run_data()
		GameState.last_phase = 1
		Mutations.purge()
		GameState.phase_changed.emit(1)
		GameState.upgrades_changed.emit()
		GameState.state_changed.emit()
	)

func _count_total_tree_nodes() -> int:
	var total: int = 0
	for br: Dictionary in GameData.TREE_BRANCHES:
		total += 1 # мост ветви
		var nodes_arr: Array = br.get("nodes", [])
		total += nodes_arr.size()
	return total

func _count_owned_tree_nodes() -> int:
	var cnt: int = 0
	for k: Variant in GameState.tree.keys():
		if bool(GameState.tree[k]):
			cnt += 1
	return cnt

func _refresh_diagnostics() -> void:
	if not is_inside_tree() or _diag_lbl == null:
		return
	var fps: int = Engine.get_frames_per_second()
	var coins_bn: BigNum = GameState.coins if GameState.coins != null else BigNum.zero()
	var cps_bn: BigNum = GameState.get_effective_cps()
	var ph: int = Economy.phase_of(GameState)
	var tier: int = Economy.tier_of(ph)
	var mut_cnt: int = Mutations.active.size()
	var owned_tree: int = _count_owned_tree_nodes()

	_diag_lbl.text = (
		"FPS: %d   |   МОНЕТЫ: %s  (m=%.4f, e=%d)   |   CPS: %s/с\n"
		+ "ТИР ЯДРА: %d/4  (Фаза %d/%d)   |   МУТАЦИИ: %d/%d   |   УЗЛЫ ДРЕВА: %d/%d   |   ОСКОЛКИ: %d (цикл %d)"
	) % [
		fps,
		coins_bn.format_ru(),
		coins_bn.mantissa,
		coins_bn.exponent,
		cps_bn.format_ru(),
		tier,
		ph,
		GameData.PHASES.size(),
		mut_cnt,
		Mutations.POOL.size(),
		owned_tree,
		_total_tree_nodes,
		Economy.avail_shards(GameState),
		GameState.reinc
	]

	if _last_diag_phase != ph:
		_last_diag_phase = ph
		for i: int in range(_phase_btns.size()):
			FoxTheme.style_button(_phase_btns[i], FoxTheme.AMBER if (i + 1 == ph) else FoxTheme.RED, i + 1 == ph, 8, 5)
