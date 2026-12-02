class_name AchievementsModal
extends PanelContainer

signal closed

enum FilterMode { ALL = 0, UNLOCKED = 1, LOCKED = 2 }

var _count_lbl: Label
var _prog_bar: ProgressBar
var _close_btn: Button
var _filter_btns: Array[Button] = []
var _search_edit: LineEdit
var _grid: GridContainer
var _empty_lbl: Label
var _scroll: ScrollContainer

var _filter_mode: int = FilterMode.ALL
var _search_query: String = ""
var _cards: Array[Dictionary] = [] # кэш 146 карточек: не пересоздаётся при фильтрации/обновлении
var _prog_tw: Tween

var _sb_card_open: StyleBoxFlat
var _sb_card_locked: StyleBoxFlat
var _sb_pill_open: StyleBoxFlat
var _sb_pill_locked: StyleBoxFlat

func _ready() -> void:
	add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 18, 16))
	custom_minimum_size = Vector2(960, 620)
	FoxTheme.attach_ritual_corners(self, FoxTheme.RED, 12.0)

	_sb_card_open = FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.SURFACE_ELEVATED, 1, 3, 12, 10)
	_sb_card_locked = FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 3, 12, 10)
	_sb_pill_open = FoxTheme.pill_style(FoxTheme.RED, FoxTheme.SURFACE_HOVER)
	_sb_pill_locked = FoxTheme.pill_style(FoxTheme.LINE, FoxTheme.BG)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# --- Ритуальная шапка + счётчик + прогресс-бар
	var hdr_info := FoxTheme.make_ritual_header("/SYS/146 // АРХИВ ДОСТИЖЕНИЙ", "◈", FoxTheme.RED, "trophy")
	root.add_child(hdr_info["root"])
	var top_line: HBoxContainer = hdr_info["hbox"]

	_count_lbl = Label.new()
	_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	_count_lbl.add_theme_font_size_override("font_size", 13)
	top_line.add_child(_count_lbl)

	_close_btn = Button.new()
	_close_btn.text = "ЗАКРЫТЬ"
	FoxTheme.style_button(_close_btn, FoxTheme.RED, false, 12, 6)
	FoxTheme.attach_button_fx(_close_btn)
	_close_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		closed.emit()
	)
	top_line.add_child(_close_btn)

	_prog_bar = ProgressBar.new()
	_prog_bar.max_value = 1.0
	_prog_bar.value = 0.0
	_prog_bar.show_percentage = false
	_prog_bar.custom_minimum_size = Vector2(0, 7)
	FoxTheme.style_progress_bar(_prog_bar, FoxTheme.RED, FoxTheme.BG, FoxTheme.LINE)
	root.add_child(_prog_bar)

	# --- Панель фильтров и быстрого поиска
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	root.add_child(ctrl_row)

	var filter_titles := ["ВСЕ", "ОТКРЫТЫЕ", "ЗАКРЫТЫЕ"]
	for i: int in range(filter_titles.size()):
		var fb := Button.new()
		fb.text = filter_titles[i]
		fb.add_theme_font_size_override("font_size", 12)
		FoxTheme.style_button(fb, FoxTheme.RED, i == 0, 12, 6)
		FoxTheme.attach_button_fx(fb)
		fb.pressed.connect(func() -> void:
			Audio.play_sfx("ui")
			_set_filter(i)
		)
		ctrl_row.add_child(fb)
		_filter_btns.append(fb)

	_search_edit = LineEdit.new()
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.placeholder_text = "Поиск по названию, файлу или описанию..."
	_search_edit.clear_button_enabled = true
	_search_edit.text_changed.connect(func(new_text: String) -> void:
		_search_query = new_text.strip_edges().to_lower()
		_apply_filter()
	)
	ctrl_row.add_child(_search_edit)

	var sep := FoxTheme.make_ritual_divider(FoxTheme.LINE_HOVER)
	root.add_child(sep)

	# --- Сетка карточек
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(_scroll.get_v_scroll_bar())
	root.add_child(_scroll)

	var scroll_vb := VBoxContainer.new()
	scroll_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vb.add_theme_constant_override("separation", 10)
	_scroll.add_child(scroll_vb)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll_vb.add_child(_grid)

	_empty_lbl = Label.new()
	_empty_lbl.visible = false
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.text = "Совпадений не найдено."
	_empty_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	_empty_lbl.add_theme_font_size_override("font_size", 13)
	scroll_vb.add_child(_empty_lbl)

	resized.connect(_update_grid_columns)
	_update_grid_columns()

func _update_grid_columns() -> void:
	if _grid == null:
		return
	var target_cols: int = 3 if size.x >= 880.0 else 2
	if _grid.columns != target_cols:
		_grid.columns = target_cols

func refresh_and_prepare() -> void:
	var entries: Array[Dictionary] = Achievements.listing()
	var open_cnt: int = 0

	if _cards.is_empty():
		for i: int in range(entries.size()):
			var e: Dictionary = entries[i]
			var ok: bool = bool(e["ok"])
			if ok:
				open_cnt += 1
			var card := _create_card(e)
			_grid.add_child(card["panel"])
			_cards.append(card)
	else:
		var cnt: int = mini(entries.size(), _cards.size())
		for i: int in range(cnt):
			var e: Dictionary = entries[i]
			var c: Dictionary = _cards[i]
			var ok: bool = bool(e["ok"])
			if ok:
				open_cnt += 1
			if bool(c["ok"]) != ok:
				_update_card(c, e)

	var total: int = Achievements.TOTAL
	var pct: float = float(open_cnt) / float(maxi(1, total))
	_count_lbl.text = "ДОСТИЖЕНИЯ: %d / %d (%d%%)" % [open_cnt, total, int(round(pct * 100.0))]

	if _prog_tw != null and _prog_tw.is_valid():
		_prog_tw.kill()
	if is_inside_tree() and not FoxSettings.reduce_noise:
		_prog_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_prog_tw.tween_property(_prog_bar, "value", pct, 0.35)
	else:
		_prog_bar.value = pct

	_apply_filter()

func _create_card(e: Dictionary) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(240, 108)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)

	var ico := RitualIcon.new()
	ico.icon_kind = "trophy"
	ico.custom_minimum_size = Vector2(15, 15)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ico)

	var path_lbl := Label.new()
	path_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_lbl.add_theme_font_size_override("font_size", 11)
	top.add_child(path_lbl)

	var status_lbl := Label.new()
	status_lbl.add_theme_font_size_override("font_size", 10)
	top.add_child(status_lbl)

	var title_lbl := Label.new()
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(title_lbl)

	var lore_lbl := Label.new()
	lore_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(lore_lbl)

	var data := {
		"panel": panel,
		"icon": ico,
		"path_lbl": path_lbl,
		"status_lbl": status_lbl,
		"title_lbl": title_lbl,
		"lore_lbl": lore_lbl,
		"id": int(e["id"]),
		"ok": false,
		"search_blob": ""
	}
	_update_card(data, e)
	return data

func _update_card(c: Dictionary, e: Dictionary) -> void:
	var ok: bool = bool(e["ok"])
	var id_num: int = int(e["id"])
	var path_s: String = str(e["path"])
	var title_s: String = str(e["title"])
	var lore_s: String = str(e["lore"])

	c["ok"] = ok
	var panel: PanelContainer = c["panel"]
	var ico: RitualIcon = c["icon"]
	var path_lbl: Label = c["path_lbl"]
	var status_lbl: Label = c["status_lbl"]
	var title_lbl: Label = c["title_lbl"]
	var lore_lbl: Label = c["lore_lbl"]

	panel.add_theme_stylebox_override("panel", _sb_card_open if ok else _sb_card_locked)
	if ico != null:
		ico.accent_color = FoxTheme.AMBER if ok else FoxTheme.TEXT_MUTED
		ico.is_active = ok
		ico.is_dimmed = not ok
	if ok:
		path_lbl.text = path_s
		path_lbl.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
		status_lbl.text = "ОТКРЫТО"
		status_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
		status_lbl.add_theme_stylebox_override("normal", _sb_pill_open)
		title_lbl.text = title_s
		title_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
		lore_lbl.text = lore_s
		lore_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
		c["search_blob"] = ("%s %s %s %03d" % [path_s, title_s, lore_s, id_num]).to_lower()
	else:
		path_lbl.text = "/sys/146/%03d.log" % id_num
		path_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
		status_lbl.text = "ЗАКРЫТО"
		status_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
		status_lbl.add_theme_stylebox_override("normal", _sb_pill_locked)
		title_lbl.text = "ЗАШИФРОВАННЫЙ СЕКТОР #%03d" % id_num
		title_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
		lore_lbl.text = "[ДАННЫЕ ЗАШИФРОВАНЫ]"
		lore_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
		c["search_blob"] = ("/sys/146/%03d.log %03d зашифрованный сектор" % [id_num, id_num]).to_lower()

func _set_filter(mode: int) -> void:
	_filter_mode = mode
	for i: int in range(_filter_btns.size()):
		FoxTheme.style_button(_filter_btns[i], FoxTheme.RED, i == _filter_mode, 12, 6)
	_apply_filter()

func _apply_filter() -> void:
	var shown: int = 0
	for c: Dictionary in _cards:
		var ok: bool = bool(c["ok"])
		var pass_mode: bool = (
			_filter_mode == FilterMode.ALL
			or (_filter_mode == FilterMode.UNLOCKED and ok)
			or (_filter_mode == FilterMode.LOCKED and not ok)
		)
		var pass_search: bool = _search_query.is_empty() or (str(c["search_blob"]).find(_search_query) != -1)
		var vis: bool = pass_mode and pass_search
		(c["panel"] as Control).visible = vis
		if vis:
			shown += 1
	if _empty_lbl != null:
		_empty_lbl.visible = (shown == 0)
