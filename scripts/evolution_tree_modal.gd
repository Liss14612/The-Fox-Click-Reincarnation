class_name EvolutionTreeModal
extends PanelContainer

signal closed
signal perk_bought(pos: Vector2, label_txt: String)
signal reincarnate_triggered

const EvolutionTreeViewScript := preload("res://scripts/evolution_tree_view.gd")

var _shards_lbl: Label
var _cycle_lbl: Label
var _reinc_btn: Button
var _tree_view: EvolutionTreeViewScript

var _inspect_title: Label
var _inspect_status: Label
var _inspect_desc: Label
var _buy_btn: Button
var _selected_node: Dictionary = {}

var _state_cb: Callable
var _up_cb: Callable

func _ready() -> void:
	add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 16, 14))
	custom_minimum_size = Vector2(1180, 720)
	FoxTheme.attach_ritual_corners(self, FoxTheme.RED, 12.0)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# --- Ритуальная шапка полноэкранной модалки
	var hdr_info := FoxTheme.make_ritual_header("/SYS/EVOLUTION // ДРЕВО ПЕРЕРОЖДЕНИЯ", "⸸", FoxTheme.RED, "evolution")
	root.add_child(hdr_info["root"])
	var hdr: HBoxContainer = hdr_info["hbox"]

	_shards_lbl = Label.new()
	_shards_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shards_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shards_lbl.add_theme_color_override("font_color", FoxTheme.AMBER)
	_shards_lbl.add_theme_font_size_override("font_size", 13)
	hdr.add_child(_shards_lbl)

	_cycle_lbl = Label.new()
	_cycle_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_cycle_lbl.add_theme_font_size_override("font_size", 12)
	hdr.add_child(_cycle_lbl)

	var center_btn := Button.new()
	center_btn.text = "ЦЕНТР"
	RitualIcon.attach_to_button(center_btn, "system", FoxTheme.RED, 15.0, 8.0)
	FoxTheme.style_button(center_btn, FoxTheme.RED, false, 12, 6)
	FoxTheme.attach_button_fx(center_btn)
	center_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		if is_instance_valid(_tree_view):
			_tree_view.center_view()
	)
	hdr.add_child(center_btn)

	_reinc_btn = Button.new()
	_reinc_btn.text = "ПЕРЕРОДИТЬСЯ"
	RitualIcon.attach_to_button(_reinc_btn, "evolution", FoxTheme.AMBER, 16.0, 9.0)
	FoxTheme.style_button(_reinc_btn, FoxTheme.AMBER, true, 12, 6, true)
	FoxTheme.attach_button_fx(_reinc_btn)
	_reinc_btn.pressed.connect(func() -> void:
		if GameState.reincarnate():
			reincarnate_triggered.emit()
			refresh_all()
	)
	hdr.add_child(_reinc_btn)

	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ"
	FoxTheme.style_button(close_btn, FoxTheme.RED, false, 12, 6)
	FoxTheme.attach_button_fx(close_btn)
	close_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		closed.emit()
	)
	hdr.add_child(close_btn)

	# --- Поле древа + фиксированный инспектор справа
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var tree_frame := PanelContainer.new()
	tree_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree_frame.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 3, 2, 2))
	body.add_child(tree_frame)

	_tree_view = EvolutionTreeViewScript.new()
	_tree_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_view.node_selected.connect(_on_node_selected)
	_tree_view.node_hovered.connect(_on_node_hovered)
	_tree_view.node_activated.connect(_on_node_activated)
	tree_frame.add_child(_tree_view)

	# Панель-инспектор
	var insp := PanelContainer.new()
	insp.custom_minimum_size = Vector2(340, 0)
	insp.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.BG, 1, 3, 16, 14))
	FoxTheme.attach_ritual_corners(insp, FoxTheme.LINE_HOVER, 8.0)
	body.add_child(insp)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 10)
	insp.add_child(ivb)

	var ihdr := Label.new()
	ihdr.text = "◈ ИНСПЕКТОР УЗЛА"
	ihdr.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	ihdr.add_theme_font_size_override("font_size", 11)
	ivb.add_child(ihdr)

	_inspect_title = Label.new()
	_inspect_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_title.text = "Выберите узел на древе"
	_inspect_title.add_theme_color_override("font_color", FoxTheme.TEXT)
	_inspect_title.add_theme_font_size_override("font_size", 16)
	ivb.add_child(_inspect_title)

	_inspect_status = Label.new()
	_inspect_status.text = "Статус: ожидание выбора"
	_inspect_status.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_inspect_status.add_theme_font_size_override("font_size", 12)
	ivb.add_child(_inspect_status)

	ivb.add_child(FoxTheme.make_ritual_divider(FoxTheme.LINE_HOVER))

	_inspect_desc = Label.new()
	_inspect_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspect_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_desc.text = "Кликните по любому узлу или мосту 4 ветвей (Кровь, Данные, Глитч, Культ), чтобы изучить его характеристики."
	_inspect_desc.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_inspect_desc.add_theme_font_size_override("font_size", 13)
	ivb.add_child(_inspect_desc)

	_buy_btn = Button.new()
	_buy_btn.text = "ИЗУЧИТЬ"
	_buy_btn.custom_minimum_size = Vector2(0, 42)
	_buy_btn.disabled = true
	RitualIcon.attach_to_button(_buy_btn, "blood", FoxTheme.RED, 16.0, 10.0)
	FoxTheme.style_button(_buy_btn, FoxTheme.RED, true, 12, 8, true)
	FoxTheme.attach_button_fx(_buy_btn)
	_buy_btn.pressed.connect(_buy_selected)
	ivb.add_child(_buy_btn)

	var isep2 := HSeparator.new()
	ivb.add_child(isep2)

	var legend := Label.new()
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.text = "Легенда:\n• Тусклый контур — заблокирован\n• Алая рамка — доступен к изучению\n• Заливка алым — изучен\n\nЛКМ/ПКМ: обзор · Колесо: зум к курсору"
	legend.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
	legend.add_theme_font_size_override("font_size", 11)
	ivb.add_child(legend)

	_state_cb = Callable(self, "_refresh_header")
	_up_cb = Callable(self, "refresh_all")
	if not GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.connect(_state_cb)
	if not GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.connect(_up_cb)

func _exit_tree() -> void:
	if _state_cb.is_valid() and GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.disconnect(_state_cb)
	if _up_cb.is_valid() and GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.disconnect(_up_cb)

func refresh_all() -> void:
	_refresh_header()
	if is_instance_valid(_tree_view):
		_tree_view.refresh_state()
		var sel := _tree_view.get_selected_info()
		if not sel.is_empty():
			_render_inspector(sel)

func _refresh_header() -> void:
	if not is_inside_tree():
		return
	var avail: int = Economy.avail_shards(GameState)
	var new_sh: int = Economy.new_shards(GameState)
	var min_sh: int = Economy.min_new_shards(GameState)
	var can_reinc: bool = GameState.can_reincarnate()
	_shards_lbl.text = "ОСКОЛКИ: %d   ·   ПРИ ПЕРЕРОЖДЕНИИ: +%d (ПОРОГ: %d)" % [avail, new_sh, min_sh]
	_cycle_lbl.text = "ЦИКЛОВ: %d" % GameState.reinc
	_reinc_btn.disabled = not can_reinc
	FoxTheme.sync_button_state(_reinc_btn, can_reinc)

func _on_node_selected(info: Dictionary) -> void:
	_selected_node = info
	_render_inspector(info)

func _on_node_hovered(info: Dictionary) -> void:
	if _selected_node.is_empty():
		_render_inspector(info)

func _on_node_activated(info: Dictionary) -> void:
	_selected_node = info
	_buy_selected()

func _buy_selected() -> void:
	if _selected_node.is_empty():
		return
	var bkey: String = str(_selected_node.get("branch_key", ""))
	var idx: int = int(_selected_node.get("idx", -1))
	var is_br: bool = bool(_selected_node.get("is_bridge", false))
	if GameState.buy_tree_node(bkey, idx, is_br):
		perk_bought.emit(_buy_btn.get_global_rect().get_center(), "ИЗУЧЕНО: " + str(_selected_node.get("name", "")))
		refresh_all()

func _render_inspector(info: Dictionary) -> void:
	if info.is_empty():
		return
	var tier_num: int = int(info.get("tier", 0))
	var tier_txt: String = "МОСТ ВЕТВИ" if bool(info.get("is_bridge", false)) else ("ТИР %d" % tier_num)
	_inspect_title.text = "%s\n%s · %s" % [str(info.get("name", "")), str(info.get("branch_label", "")), tier_txt]

	var owned: bool = bool(info.get("owned", false))
	var can_unlock: bool = bool(info.get("can_unlock", false))
	var affordable: bool = bool(info.get("affordable", false))
	var cost: int = int(info.get("cost", 1))

	if owned:
		_inspect_status.text = "Статус: ИЗУЧЕНО"
		_inspect_status.add_theme_color_override("font_color", FoxTheme.TEXT)
		_buy_btn.text = "ИЗУЧЕНО"
		_buy_btn.disabled = true
	elif affordable:
		_inspect_status.text = "Статус: ДОСТУПНО · Цена: %d оск." % cost
		_inspect_status.add_theme_color_override("font_color", FoxTheme.RED)
		_buy_btn.text = "ИЗУЧИТЬ ЗА %d ОСК." % cost
		_buy_btn.disabled = false
	elif can_unlock:
		_inspect_status.text = "Статус: МАЛО ОСКОЛКОВ · Нужно: %d оск." % cost
		_inspect_status.add_theme_color_override("font_color", FoxTheme.AMBER)
		_buy_btn.text = "НУЖНО %d ОСК." % cost
		_buy_btn.disabled = true
	else:
		_inspect_status.text = "Статус: ЗАБЛОКИРОВАНО · Цена: %d оск." % cost
		_inspect_status.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
		_buy_btn.text = "ЗАБЛОКИРОВАНО"
		_buy_btn.disabled = true
	FoxTheme.sync_button_state(_buy_btn, affordable)

	_inspect_desc.text = EvolutionTab.format_effects(info.get("effects", {}))
	_inspect_desc.add_theme_color_override("font_color", FoxTheme.TEXT)
