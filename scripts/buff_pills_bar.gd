class_name BuffPillsBar
extends HBoxContainer

const FX_META: Dictionary = {
	"over": { "label": "ОВЕРКЛОК", "desc": "×4 к пассивному доходу (1-бит ч/б режим)", "col": FoxTheme.AMBER },
	"eater": { "label": "ПОЖИРАТЕЛЬ", "desc": "×10 к силе клика (убегающие кнопки)", "col": FoxTheme.RED },
	"greed": { "label": "ЖАДНОСТЬ", "desc": "×3 ко всему доходу (числа скрыты ERR_0x00)", "col": FoxTheme.AMBER },
	"spam": { "label": "СПАМ", "desc": "Штраф пропуска глитча повышен до 15%", "col": FoxTheme.RED },
	"rollback": { "label": "ОТКАТ", "desc": "Цена узлов -35%, пассивный доход = 0", "col": FoxTheme.AMBER },
	"phantom": { "label": "ФАНТОМ", "desc": "10% шанс крита ×250 (промах жжёт 0.5% монет)", "col": FoxTheme.AMBER },
	"void_lock": { "label": "ПУСТОТА", "desc": "Улучшения и перерождение временно заблокированы", "col": FoxTheme.RED },
	"agony": { "label": "АГОНИЯ+", "desc": "×6.66 ко всему доходу", "col": FoxTheme.AMBER },
	"agony_debuff": { "label": "ОТКАТ АГОНИИ", "desc": "-50% ко всему доходу после Агонии", "col": FoxTheme.RED },
	"buffer_overflow": { "label": "БУФЕР", "desc": "Переполнение буфера: доход ускорен", "col": FoxTheme.AMBER }
}

var _pool: Array[Dictionary] = []
var _empty_lbl: Label

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	_empty_lbl = Label.new()
	_empty_lbl.text = "МОДИФИКАТОРЫ: НЕТ"
	_empty_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_MUTED)
	_empty_lbl.add_theme_font_size_override("font_size", 11)
	add_child(_empty_lbl)

func _ensure_pill(slot: int) -> Dictionary:
	while _pool.size() <= slot:
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)
		add_child(panel)
		_pool.append({
			"panel": panel,
			"lbl": lbl,
			"last_col": Color.TRANSPARENT,
			"last_txt": "",
			"last_tip": ""
		})
	return _pool[slot]

func _fmt_sec(sec_f: float) -> String:
	var s: int = maxi(0, int(ceil(sec_f)))
	if s >= 60:
		return "%d:%02d" % [s / 60, s % 60]
	return "%dс" % s

func refresh_from_state() -> void:
	var items: Array[Dictionary] = []

	if GameState.is_buff_active():
		var rem: float = maxf(0.0, GameState.buff_until - Time.get_unix_time_from_system())
		var bmult: float = Economy.buff_mult(GameState)
		var bstr: String = "%d" % int(round(bmult)) if is_equal_approx(bmult, round(bmult)) else "%.1f" % bmult
		items.append({
			"txt": "БУФЕР ×%s · %s" % [bstr, _fmt_sec(rem)],
			"tip": "Активное переполнение буфера от глитча 146 (×%s к доходу)." % bstr,
			"col": FoxTheme.AMBER
		})

	for k: String in GameState.fx.keys():
		var left: float = float(GameState.fx[k])
		if left <= 0.0:
			continue
		var meta: Dictionary = FX_META.get(k, { "label": k.to_upper(), "desc": "Активный эффект", "col": FoxTheme.RED })
		items.append({
			"txt": "%s · %s" % [str(meta["label"]), _fmt_sec(left)],
			"tip": "%s (%s)" % [str(meta["desc"]), _fmt_sec(left)],
			"col": meta["col"]
		})

	for mut_id: String in Mutations.active:
		if Mutations.POOL.has(mut_id):
			var minfo: Dictionary = Mutations.POOL[mut_id]
			items.append({
				"txt": "ШТАММ: %s" % str(minfo["name"]).to_upper(),
				"tip": "%s — %s" % [str(minfo["name"]), str(minfo["desc"])],
				"col": FoxTheme.LINE_HOVER
			})

	_empty_lbl.visible = items.is_empty()

	for idx: int in range(items.size()):
		var entry: Dictionary = _ensure_pill(idx)
		var panel: PanelContainer = entry["panel"]
		var lbl: Label = entry["lbl"]
		var item: Dictionary = items[idx]
		var col: Color = item["col"]
		var txt: String = str(item["txt"])
		var tip: String = str(item["tip"])

		panel.visible = true
		if entry["last_col"] != col:
			entry["last_col"] = col
			var bg := Color("#241304") if col.is_equal_approx(FoxTheme.AMBER) else FoxTheme.SURFACE_ELEVATED
			panel.add_theme_stylebox_override("panel", FoxTheme.pill_style(col, bg))
			var txt_col := FoxTheme.AMBER if col.is_equal_approx(FoxTheme.AMBER) else (FoxTheme.RED_SOFT if col.is_equal_approx(FoxTheme.RED) else FoxTheme.TEXT)
			lbl.add_theme_color_override("font_color", txt_col)
		if entry["last_txt"] != txt:
			entry["last_txt"] = txt
			lbl.text = txt
		if entry["last_tip"] != tip:
			entry["last_tip"] = tip
			panel.tooltip_text = tip

	for idx: int in range(items.size(), _pool.size()):
		var p: PanelContainer = _pool[idx]["panel"]
		if p.visible:
			p.visible = false
