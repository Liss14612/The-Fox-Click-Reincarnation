class_name EvolutionTab
extends VBoxContainer

signal open_tree_requested
signal reincarnate_triggered

var _shards_lbl: Label
var _cycle_lbl: Label
var _forecast_lbl: Label
var _shard_bar: ProgressBar
var _reinc_btn: Button
var _open_tree_btn: Button
var _bonuses_lbl: Label

var _last_avail: int = -1
var _last_new: int = -1
var _last_spent: int = -1
var _last_reinc: int = -1
var _state_cb: Callable
var _up_cb: Callable

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	# --- Карточка осколков и перерождения
	var top_card := PanelContainer.new()
	top_card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 3, 14, 12))
	FoxTheme.attach_ritual_corners(top_card, FoxTheme.LINE_HOVER, 7.0)
	add_child(top_card)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 8)
	top_card.add_child(top_vb)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	top_vb.add_child(row1)

	_shards_lbl = Label.new()
	_shards_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shards_lbl.add_theme_color_override("font_color", FoxTheme.AMBER)
	_shards_lbl.add_theme_font_size_override("font_size", 14)
	row1.add_child(_shards_lbl)

	_cycle_lbl = Label.new()
	_cycle_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_cycle_lbl.add_theme_font_size_override("font_size", 12)
	row1.add_child(_cycle_lbl)

	_forecast_lbl = Label.new()
	_forecast_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_forecast_lbl.add_theme_font_size_override("font_size", 12)
	top_vb.add_child(_forecast_lbl)

	_shard_bar = ProgressBar.new()
	_shard_bar.max_value = 1.0
	_shard_bar.show_percentage = false
	_shard_bar.custom_minimum_size = Vector2(0, 8)
	FoxTheme.style_progress_bar(_shard_bar, FoxTheme.AMBER, FoxTheme.BG, FoxTheme.LINE)
	top_vb.add_child(_shard_bar)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	top_vb.add_child(actions)

	_reinc_btn = Button.new()
	_reinc_btn.text = "ПЕРЕРОДИТЬСЯ"
	_reinc_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reinc_btn.custom_minimum_size = Vector2(0, 38)
	RitualIcon.attach_to_button(_reinc_btn, "evolution", FoxTheme.AMBER, 16.0, 10.0)
	FoxTheme.style_button(_reinc_btn, FoxTheme.AMBER, false, 10, 6, true)
	FoxTheme.attach_button_fx(_reinc_btn)
	_reinc_btn.tooltip_text = "Сбросить текущий забег и забрать накопленные Осколки."
	_reinc_btn.pressed.connect(func() -> void:
		if GameState.reincarnate():
			reincarnate_triggered.emit()
	)
	actions.add_child(_reinc_btn)

	_open_tree_btn = Button.new()
	_open_tree_btn.text = "ОТКРЫТЬ ДРЕВО ЭВОЛЮЦИИ"
	_open_tree_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open_tree_btn.custom_minimum_size = Vector2(0, 40)
	RitualIcon.attach_to_button(_open_tree_btn, "sigil", FoxTheme.RED, 17.0, 10.0)
	FoxTheme.style_button(_open_tree_btn, FoxTheme.RED, true, 12, 6, true)
	FoxTheme.attach_button_fx(_open_tree_btn)
	_open_tree_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		open_tree_requested.emit()
	)
	add_child(_open_tree_btn)

	# --- Краткая сводка активных бонусов дерева
	var bonus_card := PanelContainer.new()
	bonus_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bonus_card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 3, 14, 12))
	add_child(bonus_card)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 8)
	bonus_card.add_child(bvb)

	var bhdr := Label.new()
	bhdr.text = "◈ АКТИВНЫЕ БОНУСЫ ДРЕВА"
	bhdr.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	bhdr.add_theme_font_size_override("font_size", 11)
	bvb.add_child(bhdr)

	var bscroll := ScrollContainer.new()
	bscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(bscroll.get_v_scroll_bar())
	bvb.add_child(bscroll)

	_bonuses_lbl = Label.new()
	_bonuses_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bonuses_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bonuses_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	_bonuses_lbl.add_theme_font_size_override("font_size", 12)
	_bonuses_lbl.add_theme_constant_override("line_spacing", 5)
	bscroll.add_child(_bonuses_lbl)

	_state_cb = Callable(self, "_refresh_summary")
	_up_cb = Callable(self, "force_refresh")
	if not GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.connect(_state_cb)
	if not GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.connect(_up_cb)

	force_refresh()

func _exit_tree() -> void:
	if _state_cb.is_valid() and GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.disconnect(_state_cb)
	if _up_cb.is_valid() and GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.disconnect(_up_cb)

func force_refresh() -> void:
	_last_avail = -1
	_refresh_summary()

func _refresh_summary() -> void:
	if not is_inside_tree():
		return
	var avail: int = Economy.avail_shards(GameState)
	var new_sh: int = Economy.new_shards(GameState)
	var min_sh: int = Economy.min_new_shards(GameState)
	var can_reinc: bool = GameState.can_reincarnate()
	var shard_bonus_pct: float = (GameData.SHARD_BONUS + float(GameState.perks.get("shard_bonus_add", 0.0))) * 100.0

	if avail != _last_avail or new_sh != _last_new or GameState.spent != _last_spent or GameState.reinc != _last_reinc:
		_last_avail = avail
		_last_new = new_sh
		_last_spent = GameState.spent
		_last_reinc = GameState.reinc

		_shards_lbl.text = "ОСКОЛКИ: %d (×%.2f · +%.1f%%/оск.)" % [avail, Economy.shard_mult(GameState), shard_bonus_pct]
		_cycle_lbl.text = "ЦИКЛОВ: %d" % GameState.reinc
		if can_reinc:
			_forecast_lbl.text = "Готово к перерождению: +%d оск." % new_sh
			_forecast_lbl.add_theme_color_override("font_color", FoxTheme.AMBER)
		else:
			_forecast_lbl.text = "Прогноз перерождения: +%d / %d оск." % [new_sh, min_sh]
			_forecast_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
		_shard_bar.value = clampf(float(new_sh) / float(maxi(1, min_sh)), 0.0, 1.0)
		_reinc_btn.disabled = not can_reinc
		FoxTheme.sync_button_state(_reinc_btn, can_reinc)
		_update_bonuses_summary()

func _update_bonuses_summary() -> void:
	if GameState.perks.is_empty():
		_bonuses_lbl.text = "Пока не изучено ни одного узла Древа.\n\nОткройте Древо Эволюции, чтобы распределять Осколки между 4 ветвями: Кровь, Данные, Глитч и Культ."
		_bonuses_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
		return
	var lines: Array[String] = []
	for pk: String in GameData.PERK_KEYS:
		if GameState.perks.has(pk):
			var v: float = float(GameState.perks[pk])
			if not is_zero_approx(v):
				lines.append("• " + format_single_perk(pk, v))
	if lines.is_empty():
		_bonuses_lbl.text = "Активных бонусов нет."
		_bonuses_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	else:
		_bonuses_lbl.text = "\n".join(lines)
		_bonuses_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)

static func format_effects(eff: Dictionary) -> String:
	if eff.is_empty():
		return "Без эффекта."
	var parts: Array[String] = []
	for pk: String in eff.keys():
		var v: float = float(eff[pk])
		parts.append("• " + format_single_perk(pk, v))
	return "\n".join(parts)

static func format_single_perk(pk: String, v: float) -> String:
	match pk:
		"inc_add": return "+%.0f%% к доходу всех узлов" % (v * 100.0)
		"click_mult": return "+%.0f%% к силе клика" % (v * 100.0)
		"click_flat": return "+%.0f к базовому клику" % v
		"click_pct_add": return "+%.2f%% от CPS за клик" % (v * 100.0)
		"click_cap_add": return "+%d к лимиту кликов/с с CPS" % int(round(v))
		"crit_chance": return "+%.1f%% шанс крита" % (v * 100.0)
		"crit_mult_add": return "+%.1f× к множителю крита" % v
		"growth_red": return "-%.4f к росту цен узлов" % v
		"offline_add": return "+%.0f%% к оффлайн-доходу" % (v * 100.0)
		"offline_cap_add": return "+%.0f ч. к лимиту оффлайна" % v
		"cost_red": return "-%.0f%% к цене узлов" % (v * 100.0)
		"up_cost_red": return "-%.0f%% к цене улучшений" % (v * 100.0)
		"up_bonus": return "+%.2f× к бонусу улучшений" % v
		"per_bld_100": return "+%.1f%% дохода за каждые 100 узлов" % (v * 100.0)
		"diversity": return "+%.2f%% дохода за каждый тип узла" % (v * 100.0)
		"glitch_life_add": return "+%.1fс жизни глитча 146" % v
		"glitch_loss_red": return "-%.0f%% потерь при пропуске глитча" % (v * 100.0)
		"glitch_buff_add": return "+%.0fс длительности буфера" % v
		"glitch_buff_mult_add": return "+%.1f× к множителю буфера" % v
		"glitch_freq": return "+%.0f%% к частоте глитчей" % (v * 100.0)
		"glitch_grab": return "+%.0fс CPS за поимку глитча" % v
		"fake_gain": return "+%.0f%% награды фейк-взлома" % (v * 100.0)
		"fake_freq": return "+%.0f%% к шансу фейк-кнопки" % (v * 100.0)
		"shard_bonus_add": return "+%.2f%% к бонусу каждого осколка" % (v * 100.0)
		"shard_gain": return "+%.0f%% к получению осколков" % (v * 100.0)
		"min_shard_red": return "-%d к порогу осколков для перерождения" % int(round(v))
		"curse_red": return "-%.0f%% к силе проклятий сделок" % (v * 100.0)
		"reward_mult": return "+%.0f%% к наградам сделок" % (v * 100.0)
		"deal_interval_red": return "-%.0f%% времени между сделками" % (v * 100.0)
		"rush_dur": return "+%.0fс к длительности ускорения" % v
		"rush_mult": return "+%.2f× к силе ускорения" % v
		"start_coins": return "+%s стартовых монет после перерождения" % BigNum.from_float(v).format_ru()
		"start_piggy": return "+%d стартовых копилок после перерождения" % int(round(v))
		"per_reinc": return "+%.1f%% к доходу за каждый цикл" % (v * 100.0)
		_: return "%s: +%.2f" % [pk, v]
