class_name RightDockPanel
extends PanelContainer

signal burst_requested(pos: Vector2, label_txt: String, is_major: bool)
signal fake_feedback_requested(pos: Vector2, text: String, col: Color, scale_mult: float, flash_val: float, shake_val: float)
signal core_sync_requested
signal open_tree_requested

const EvolutionTabScript := preload("res://scripts/evolution_tab.gd")
const BUILDING_ICONS: Array[String] = [
	"nodes", "nodes", "nodes", "blood",
	"blood", "system", "blood", "sigil",
	"debug", "trophy", "system", "evolution"
]

enum Tab { NODES = 0, SYSTEM = 1, EVOLUTION = 2 }

var _active_tab: int = Tab.NODES
var _tab_btns: Array[Button] = []
var _tab_badges: Array[Label] = []
var _tab_pages: Array[Control] = []
var _tab_indicator: ColorRect
var _tab_bar: HBoxContainer
var _pages_holder: Control
var _tab_tween: Tween

var amt_btns: Dictionary = {}
var _last_buy_amt: String = ""
var shop_list: VBoxContainer
var shop_rows: Array[Dictionary] = []
var fake_row: Control = null
var fake_timer: float = 16.0

var _ups_header_btn: Button
var _ups_scroll: ScrollContainer
var ups_box: VBoxContainer
var _ups_collapsed: bool = false
var _last_ups_keys: Array[String] = []
var _up_rows: Array[Dictionary] = []

var core_arch: CoreArchitectureView
var _sys_stats_lbl: Label
var evolution_tab: EvolutionTabScript

var _prev_active_slots: int = 0
var _badge_nodes_new: int = 0
var _badge_system_new: bool = false
var _badge_evo_new: bool = false

var _state_cb: Callable
var _up_cb: Callable
var _reinc_cb: Callable

func _ready() -> void:
	add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE_HOVER, FoxTheme.PANEL_BG, 1, 3, 12, 10))
	FoxTheme.attach_ritual_corners(self, FoxTheme.RED, 8.0)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# --- 3 строгие вкладки: УЗЛЫ, СИСТЕМА, ЭВОЛЮЦИЯ
	var tab_wrap := Control.new()
	tab_wrap.custom_minimum_size = Vector2(0, 40)
	root.add_child(tab_wrap)

	_tab_bar = HBoxContainer.new()
	_tab_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tab_bar.add_theme_constant_override("separation", 6)
	tab_wrap.add_child(_tab_bar)

	var tab_titles := ["УЗЛЫ", "СИСТЕМА", "ЭВОЛЮЦИЯ"]
	var tab_icons := ["nodes", "system", "evolution"]
	for i: int in range(tab_titles.size()):
		var btn := Button.new()
		btn.text = tab_titles[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 13)
		RitualIcon.attach_to_button(btn, tab_icons[i], FoxTheme.RED, 16.0, 9.0)
		FoxTheme.style_button(btn, FoxTheme.RED, false, 10, 7, true)
		FoxTheme.attach_button_fx(btn, 1.015, 0.98)
		btn.pressed.connect(func() -> void:
			Audio.play_sfx("ui")
			_select_tab(i, true)
		)
		_tab_bar.add_child(btn)
		_tab_btns.append(btn)

		var badge := Label.new()
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_font_size_override("font_size", 10)
		badge.add_theme_color_override("font_color", FoxTheme.BG)
		badge.add_theme_stylebox_override("normal", FoxTheme.pill_style(FoxTheme.AMBER, FoxTheme.AMBER))
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -28
		badge.offset_top = -4
		badge.offset_right = -4
		badge.offset_bottom = 14
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_child(badge)
		_tab_badges.append(badge)

	_tab_indicator = ColorRect.new()
	_tab_indicator.color = FoxTheme.RED
	_tab_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_indicator.size = Vector2(80, 2)
	_tab_indicator.position = Vector2(0, 38)
	tab_wrap.add_child(_tab_indicator)
	tab_wrap.resized.connect(_sync_tab_indicator.bind(false))

	_pages_holder = Control.new()
	_pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pages_holder.clip_contents = true
	root.add_child(_pages_holder)

	_build_nodes_tab()
	_build_system_tab()
	_build_evolution_tab()

	_state_cb = Callable(self, "_on_state_changed")
	_up_cb = Callable(self, "_on_upgrades_changed")
	_reinc_cb = Callable(self, "_on_reincarnated")
	if not GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.connect(_state_cb)
	if not GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.connect(_up_cb)
	if not GameState.reincarnated.is_connected(_reinc_cb):
		GameState.reincarnated.connect(_reinc_cb)

	_prev_active_slots = Economy.core_active_slots(GameState)
	_select_tab(Tab.NODES, false)
	_refresh_amt_buttons()
	_rebuild_upgrades()
	_on_state_changed()

func _exit_tree() -> void:
	if _state_cb.is_valid() and GameState.state_changed.is_connected(_state_cb):
		GameState.state_changed.disconnect(_state_cb)
	if _up_cb.is_valid() and GameState.upgrades_changed.is_connected(_up_cb):
		GameState.upgrades_changed.disconnect(_up_cb)
	if _reinc_cb.is_valid() and GameState.reincarnated.is_connected(_reinc_cb):
		GameState.reincarnated.disconnect(_reinc_cb)

func _build_nodes_tab() -> void:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 8)
	_pages_holder.add_child(page)
	_tab_pages.append(page)

	var amt_panel := PanelContainer.new()
	amt_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 4, 10, 6))
	page.add_child(amt_panel)

	var amt_row := HBoxContainer.new()
	amt_row.add_theme_constant_override("separation", 6)
	amt_panel.add_child(amt_row)

	var amt_lbl := Label.new()
	amt_lbl.text = "ПАРТИЯ:"
	amt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amt_lbl.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
	amt_lbl.add_theme_font_size_override("font_size", 12)
	amt_row.add_child(amt_lbl)

	for mode: String in ["1", "10", "100", "max"]:
		var ab := Button.new()
		ab.text = "МАКС" if mode == "max" else "×" + mode
		ab.custom_minimum_size = Vector2(58, 28)
		ab.add_theme_font_size_override("font_size", 12)
		FoxTheme.style_button(ab, FoxTheme.RED, false, 8, 4)
		FoxTheme.attach_button_fx(ab)
		ab.pressed.connect(func() -> void:
			Audio.play_sfx("ui")
			GameState.buy_amt = mode
			_refresh_amt_buttons()
			_on_state_changed()
		)
		amt_row.add_child(ab)
		amt_btns[mode] = ab

	# Блок улучшений (обновляется строго по сигналу upgrades_changed)
	var ups_panel := PanelContainer.new()
	ups_panel.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 4, 8, 6))
	page.add_child(ups_panel)

	var ups_vb := VBoxContainer.new()
	ups_vb.add_theme_constant_override("separation", 6)
	ups_panel.add_child(ups_vb)

	_ups_header_btn = Button.new()
	_ups_header_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ups_header_btn.text = "▼ ДОСТУПНЫЕ УЛУЧШЕНИЯ (0)"
	_ups_header_btn.add_theme_font_size_override("font_size", 12)
	FoxTheme.style_button(_ups_header_btn, FoxTheme.RED, false, 8, 4)
	_ups_header_btn.pressed.connect(func() -> void:
		Audio.play_sfx("ui")
		_ups_collapsed = not _ups_collapsed
		_ups_scroll.visible = not _ups_collapsed
		_update_ups_header_text()
	)
	ups_vb.add_child(_ups_header_btn)

	_ups_scroll = ScrollContainer.new()
	_ups_scroll.custom_minimum_size = Vector2(0, 126)
	_ups_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(_ups_scroll.get_v_scroll_bar())
	ups_vb.add_child(_ups_scroll)

	ups_box = VBoxContainer.new()
	ups_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ups_box.add_theme_constant_override("separation", 5)
	_ups_scroll.add_child(ups_box)

	var shop_scroll := ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	FoxTheme.apply_scrollbar(shop_scroll.get_v_scroll_bar())
	page.add_child(shop_scroll)

	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 6)
	shop_scroll.add_child(shop_list)

	for i: int in range(GameData.BUILDINGS.size()):
		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 4, 8, 6))
		shop_list.add_child(row_card)

		var row_box := VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 4)
		row_card.add_child(row_box)

		var btn_holder := Control.new()
		btn_holder.custom_minimum_size = Vector2(0, 34)
		row_box.add_child(btn_holder)

		var btn := Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		var b_ico: String = BUILDING_ICONS[i] if i < BUILDING_ICONS.size() else "nodes"
		RitualIcon.attach_to_button(btn, b_ico, FoxTheme.RED, 15.0, 8.0)
		FoxTheme.style_button(btn, FoxTheme.RED, false, 10, 5)
		FoxTheme.attach_button_fx(btn, 1.012, 0.985)
		btn.pressed.connect(func() -> void:
			var n: int = GameState.amt_for(i)
			if GameState.buy_building(i, n):
				burst_requested.emit(btn.get_global_rect().get_center(), "ПОДКЛЮЧЕНО!", false)
				core_sync_requested.emit()
		)
		btn.mouse_entered.connect(func() -> void: _on_shop_btn_hover(btn))
		btn_holder.add_child(btn)

		var meta := Label.new()
		meta.add_theme_color_override("font_color", FoxTheme.TEXT_DIM)
		meta.add_theme_font_size_override("font_size", 11)
		row_box.add_child(meta)

		shop_rows.append({ "card": row_card, "btn": btn, "meta": meta })

func _build_system_tab() -> void:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	_pages_holder.add_child(page)
	_tab_pages.append(page)

	core_arch = CoreArchitectureView.new()
	core_arch.custom_minimum_size = Vector2(360, 290)
	core_arch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(core_arch)

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", FoxTheme.panel_style(FoxTheme.LINE, FoxTheme.BG, 1, 4, 14, 10))
	page.add_child(stats_card)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 6)
	stats_card.add_child(svb)

	var shdr := Label.new()
	shdr.text = "◈ ТЕЛЕМЕТРИЯ КОНТУРА ЯДРА"
	shdr.add_theme_color_override("font_color", FoxTheme.RED_SOFT)
	shdr.add_theme_font_size_override("font_size", 11)
	svb.add_child(shdr)

	_sys_stats_lbl = Label.new()
	_sys_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sys_stats_lbl.add_theme_color_override("font_color", FoxTheme.TEXT)
	_sys_stats_lbl.add_theme_font_size_override("font_size", 12)
	_sys_stats_lbl.add_theme_constant_override("line_spacing", 5)
	svb.add_child(_sys_stats_lbl)

func _build_evolution_tab() -> void:
	evolution_tab = EvolutionTabScript.new()
	evolution_tab.set_anchors_preset(Control.PRESET_FULL_RECT)
	evolution_tab.open_tree_requested.connect(func() -> void:
		open_tree_requested.emit()
	)
	evolution_tab.reincarnate_triggered.connect(func() -> void:
		core_sync_requested.emit()
	)
	_pages_holder.add_child(evolution_tab)
	_tab_pages.append(evolution_tab)

func _select_tab(idx: int, animate: bool = true) -> void:
	_active_tab = clampi(idx, 0, _tab_pages.size() - 1)
	if _active_tab == Tab.NODES:
		_badge_nodes_new = 0
	elif _active_tab == Tab.SYSTEM:
		_badge_system_new = false
	elif _active_tab == Tab.EVOLUTION:
		_badge_evo_new = false
		if is_instance_valid(evolution_tab):
			evolution_tab.force_refresh()
	_update_badges()

	for i: int in range(_tab_btns.size()):
		var act := i == _active_tab
		FoxTheme.style_button(_tab_btns[i], FoxTheme.RED, act, 10, 7)

	var calm: bool = FoxSettings.reduce_noise
	if _tab_tween != null and _tab_tween.is_valid():
		_tab_tween.kill()

	for i: int in range(_tab_pages.size()):
		var p := _tab_pages[i]
		if i == _active_tab:
			p.visible = true
			if animate and is_inside_tree():
				p.modulate.a = 0.0
				p.position.x = 0.0 if calm else 14.0
				_tab_tween = create_tween().set_parallel(true)
				_tab_tween.tween_property(p, "modulate:a", 1.0, 0.14 if calm else 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				if not calm:
					_tab_tween.tween_property(p, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				p.modulate.a = 1.0
				p.position.x = 0.0
		else:
			p.visible = false
	_sync_tab_indicator(animate)

func _sync_tab_indicator(animate: bool) -> void:
	if _tab_indicator == null or _active_tab < 0 or _active_tab >= _tab_btns.size():
		return
	var btn := _tab_btns[_active_tab]
	var target_x: float = btn.position.x
	var target_w: float = maxf(btn.size.x, 40.0)
	_tab_indicator.color = FoxTheme.RED
	if animate and is_inside_tree() and not FoxSettings.reduce_noise:
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_tab_indicator, "position:x", target_x, 0.18)
		tw.tween_property(_tab_indicator, "size:x", target_w, 0.18)
	else:
		_tab_indicator.position.x = target_x
		_tab_indicator.size.x = target_w

func _update_badges() -> void:
	var n_up_avail: int = _up_rows.size()
	if _badge_nodes_new > 0 and _active_tab != Tab.NODES:
		_tab_badges[Tab.NODES].visible = true
		_tab_badges[Tab.NODES].text = str(_badge_nodes_new)
	elif n_up_avail > 0 and _active_tab != Tab.NODES:
		_tab_badges[Tab.NODES].visible = true
		_tab_badges[Tab.NODES].text = str(n_up_avail)
	else:
		_tab_badges[Tab.NODES].visible = false

	_tab_badges[Tab.SYSTEM].visible = _badge_system_new and _active_tab != Tab.SYSTEM
	_tab_badges[Tab.SYSTEM].text = "!"

	var evo_ready: bool = GameState.can_reincarnate() or GameState.has_affordable_tree_node()
	_tab_badges[Tab.EVOLUTION].visible = (_badge_evo_new or evo_ready) and _active_tab != Tab.EVOLUTION
	_tab_badges[Tab.EVOLUTION].text = "★" if GameState.can_reincarnate() else "+"

func _can_afford_bn(cost: BigNum) -> bool:
	if cost == null:
		return true
	if GameState.coins == null:
		return false
	return GameState.coins.gte(cost)

func _refresh_amt_buttons() -> void:
	if _last_buy_amt == GameState.buy_amt:
		return
	_last_buy_amt = GameState.buy_amt
	for mode: String in amt_btns.keys():
		var ab: Button = amt_btns[mode]
		var is_sel: bool = (mode == GameState.buy_amt)
		FoxTheme.style_button(ab, FoxTheme.RED, is_sel, 8, 4)

func _upgrade_key(up: Dictionary) -> String:
	if str(up.get("type", "")) == "sys":
		return "sys:" + str(up.get("key", ""))
	return "bld:%d:%d" % [int(up.get("bld_idx", -1)), int(up.get("th", 0))]

func _update_ups_header_text() -> void:
	var arrow := "►" if _ups_collapsed else "▼"
	_ups_header_btn.text = "%s ДОСТУПНЫЕ УЛУЧШЕНИЯ (%d)" % [arrow, _up_rows.size()]

func _on_upgrades_changed() -> void:
	_rebuild_upgrades()
	if _active_tab != Tab.NODES and _up_rows.size() > 0:
		_badge_nodes_new = _up_rows.size()
	var active_now: int = Economy.core_active_slots(GameState)
	if active_now > _prev_active_slots:
		_prev_active_slots = active_now
		if _active_tab != Tab.SYSTEM:
			_badge_system_new = true
	_update_badges()

func _on_reincarnated(_new_shards: int) -> void:
	_prev_active_slots = Economy.core_active_slots(GameState)
	_badge_evo_new = true
	_update_badges()

func _rebuild_upgrades() -> void:
	if not is_inside_tree() or ups_box == null:
		return
	var avail_ups: Array[Dictionary] = GameState.get_available_upgrades()
	var next_keys: Array[String] = []
	next_keys.resize(avail_ups.size())
	for i: int in range(avail_ups.size()):
		next_keys[i] = _upgrade_key(avail_ups[i])
	if next_keys == _last_ups_keys:
		_update_ups_header_text()
		return
	_last_ups_keys = next_keys
	_up_rows.clear()
	for child: Node in ups_box.get_children():
		child.queue_free()

	var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0
	var void_locked: bool = float(GameState.fx.get("void_lock", 0.0)) > 0.0
	for up: Dictionary in avail_ups:
		var u_cost: BigNum = up.get("cost", BigNum.zero())
		var label_str: String = str(up.get("label", ""))
		var desc_str: String = str(up.get("desc", ""))
		var cost_str: String = u_cost.format_ru()
		var u_btn := Button.new()
		u_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		u_btn.add_theme_font_size_override("font_size", 12)
		u_btn.text = "%s  [%s]" % [label_str, "ERR_0x00" if greed else cost_str]
		u_btn.tooltip_text = "%s\nЭффект: %s\nЦена: %s" % [label_str, desc_str, "ERR_0x00" if greed else cost_str]
		var u_ico: String = "system" if str(up.get("type", "")) == "sys" else "blood"
		RitualIcon.attach_to_button(u_btn, u_ico, FoxTheme.RED, 14.0, 8.0)
		FoxTheme.style_button(u_btn, FoxTheme.RED, false, 10, 6)
		FoxTheme.attach_button_fx(u_btn, 1.012, 0.985)
		u_btn.disabled = void_locked or not _can_afford_bn(u_cost)
		FoxTheme.sync_button_state(u_btn, false)
		u_btn.pressed.connect(func() -> void:
			if GameState.buy_upgrade(up):
				burst_requested.emit(u_btn.get_global_rect().get_center(), "УЛУЧШЕНО!", false)
				core_sync_requested.emit()
		)
		ups_box.add_child(u_btn)
		_up_rows.append({
			"btn": u_btn,
			"cost": u_cost,
			"label": label_str,
			"desc": desc_str,
			"cost_str": cost_str
		})
	_update_ups_header_text()
	_ups_scroll.visible = (not _ups_collapsed) and (not _up_rows.is_empty())

func _on_state_changed() -> void:
	if not is_inside_tree():
		return
	var greed: bool = float(GameState.fx.get("greed", 0.0)) > 0.0
	var bin_shop: bool = Mutations.has_glitch("binary_shop")

	if _last_buy_amt != GameState.buy_amt:
		_refresh_amt_buttons()

	var gm: float = Economy.global_mult(GameState)
	var buff_k: float = Economy.buff_mult(GameState) if GameState.is_buff_active() else 1.0
	for i: int in range(GameData.BUILDINGS.size()):
		var bdata: Dictionary = GameData.BUILDINGS[i]
		var n: int = GameState.amt_for(i)
		var cost: BigNum = Economy.b_cost_n_bn(GameState, i, GameState.b[i], n)
		var unit_cps := BigNum.from_float(float(bdata["cps"]) * Economy.b_mult(GameState, i) * gm * buff_k)
		var row: Dictionary = shop_rows[i]
		var btn: Button = row["btn"]
		var meta: Label = row["meta"]
		var owned: int = int(GameState.b[i])
		var new_btn_txt: String = "%s   [×%d]" % [str(bdata["name"]), owned]
		if btn.text != new_btn_txt:
			btn.text = new_btn_txt
		var new_disabled: bool = not _can_afford_bn(cost)
		if btn.disabled != new_disabled:
			btn.disabled = new_disabled
			FoxTheme.sync_button_state(btn, false)
		var cost_str: String = "ERR_0x00" if greed else ("0x" + String.num_int64(int(cost.to_float()), 16) if (bin_shop and cost.exponent < 9) else cost.format_ru())
		var total_unit_cps := BigNum.from_float(float(owned) * float(bdata["cps"]) * Economy.b_mult(GameState, i) * gm * buff_k)
		var new_meta_txt: String = "Цена%s: %s  ·  +%s/с  (всего: %s/с)" % [
			(" ×%d" % n if n > 1 else ""),
			cost_str,
			"ERR_0x00" if greed else unit_cps.format_ru(),
			"ERR_0x00" if greed else total_unit_cps.format_ru()
		]
		if meta.text != new_meta_txt:
			meta.text = new_meta_txt

	var void_locked: bool = float(GameState.fx.get("void_lock", 0.0)) > 0.0
	for u_row: Dictionary in _up_rows:
		var u_btn: Button = u_row["btn"]
		if not is_instance_valid(u_btn):
			continue
		var u_cost: BigNum = u_row["cost"]
		var new_up_disabled: bool = void_locked or not _can_afford_bn(u_cost)
		if u_btn.disabled != new_up_disabled:
			u_btn.disabled = new_up_disabled
			FoxTheme.sync_button_state(u_btn, false)
		var wanted_txt: String = "%s  [%s]" % [
			str(u_row["label"]),
			"ERR_0x00" if greed else str(u_row["cost_str"])
		]
		if u_btn.text != wanted_txt:
			u_btn.text = wanted_txt

	if is_instance_valid(_sys_stats_lbl) and _active_tab == Tab.SYSTEM:
		var click_b: float = Economy.click_base(GameState)
		var click_pct: float = Economy.click_pct(GameState) * 100.0
		var crit_ch: float = minf(75.0, float(GameState.perks.get("crit_chance", 0.0)) * 100.0)
		var crit_m: float = GameData.CRIT_BASE + float(GameState.perks.get("crit_mult_add", 0.0))
		var off_r: float = Economy.offline_rate_now(GameState) * 100.0
		var off_h: float = Economy.offline_cap_now(GameState)
		_sys_stats_lbl.text = "База клика: %.0f  |  +%.1f%% CPS/кл (кап %d/с)\nКрит: %.1f%% (×%.1f)  |  Синергия: ×%.2f\nОсколки: ×%.2f  |  Оффлайн: %.0f%% (до %.0f ч.)" % [
			click_b, click_pct, Economy.click_cap_now(GameState),
			crit_ch, crit_m, Economy.arch_synergy_mult(GameState),
			Economy.shard_mult(GameState), off_r, off_h
		]

	_update_badges()

func sync_core_architecture() -> void:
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
	core_arch.sync_from_state(counts, names, cps_list, total_c, 0)

func tick_effects(delta: float, cur_ph: int, calm: bool) -> void:
	var jitter_active: bool = not calm and (cur_ph >= 3 or Mutations.has_glitch("ui_jitter"))
	for r: Dictionary in shop_rows:
		var btn: Button = r["btn"]
		if btn.has_meta("dodging"):
			continue
		if jitter_active:
			var jit: float = randf_range(-1.6, 1.6)
			btn.offset_left = jit
			btn.offset_right = jit
		elif not is_zero_approx(btn.offset_left) or not is_zero_approx(btn.offset_right):
			btn.offset_left = 0.0
			btn.offset_right = 0.0

	_tick_fake_button(delta, cur_ph)

func reset_shop_offsets() -> void:
	for r: Dictionary in shop_rows:
		var btn: Button = r["btn"]
		if is_instance_valid(btn) and not btn.has_meta("dodging"):
			btn.offset_left = 0.0
			btn.offset_right = 0.0

func _on_shop_btn_hover(btn: Button) -> void:
	if FoxSettings.reduce_noise:
		return
	var is_eater: bool = float(GameState.fx.get("eater", 0.0)) > 0.0
	var cur_ph: int = Economy.phase_of(GameState)
	if (not is_eater and cur_ph < 8 and not Mutations.has_glitch("dodge_shop")) or btn.has_meta("dodging") or not is_inside_tree():
		return
	var dist: float = 30.0 if is_eater else 20.0
	var dx: float = randf_range(-dist, dist)
	var dy: float = randf_range(-6.0, 6.0)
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
			fbtn.text = "%s [ERROR 146]  ВЗЛОМАТЬ" % [str(GameData.BUILDINGS[idx]["name"])]
			RitualIcon.attach_to_button(fbtn, "debug", FoxTheme.AMBER, 16.0, 8.0)
			FoxTheme.style_button(fbtn, FoxTheme.AMBER, true, 10, 5, true)

			fbtn.pressed.connect(func() -> void:
				GameState.fake_clicks += 1
				var gpos: Vector2 = fbtn.get_global_rect().get_center()
				var roll: float = randf()
				if roll < 0.45:
					Audio.play_sfx("win")
					GameState.fx["buffer_overflow"] = 15.0
					GameState.voice_logged.emit("Переполнение буфера. Доход ускорен.")
					var bmult: float = Economy.buff_mult(GameState)
					var bstr: String = "%d" % int(round(bmult)) if is_equal_approx(bmult, round(bmult)) else "%.1f" % bmult
					fake_feedback_requested.emit(gpos, "БУФЕР ×%s (15с)!" % bstr, FoxTheme.AMBER, 1.2, 0.4, 0.25)
				elif roll < 0.85:
					Audio.play_sfx("win")
					var bonus_f: float = GameState.get_effective_cps().to_float() * 30.0
					GameState.earn(bonus_f)
					GameState.voice_logged.emit("Аномальный сектор расшифрован. Пакет данных принят.")
					fake_feedback_requested.emit(gpos, "ДАННЫЕ ЗАХВАЧЕНЫ!", FoxTheme.AMBER, 1.2, 0.6, 0.25)
				else:
					Audio.play_sfx("error")
					var cur_f: float = GameState.coins.to_float() if GameState.coins != null else 0.0
					GameState.coins = BigNum.from_float(maxf(0.0, cur_f * 0.95))
					GameState.state_changed.emit()
					GameState.voice_logged.emit("Ошибка доступа. Пакет поврежден, ресурсы сброшены.")
					fake_feedback_requested.emit(gpos, "СБОЙ СИСТЕМЫ!", FoxTheme.RED, 1.3, 0.9, 0.25)

				if is_instance_valid(fake_row):
					fake_row.queue_free()
					fake_row = null
			)

			holder.add_child(fbtn)
			shop_list.add_child(holder)
			shop_list.move_child(holder, randi() % shop_list.get_child_count())
			fake_row = holder
