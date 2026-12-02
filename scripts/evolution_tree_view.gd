class_name EvolutionTreeView
extends Control

signal node_selected(info: Dictionary)
signal node_hovered(info: Dictionary)
signal node_activated(info: Dictionary)

const RING_BRIDGE := 82.0
const TIER_STEP := 62.0
const NODE_RADIUS := 16.0
const BRIDGE_RADIUS := 20.0
const MIN_ZOOM := 0.48
const MAX_ZOOM := 1.85

var _nodes: Array[Dictionary] = []
var _edges: Array[Vector2i] = []
var _node_lookup: Dictionary = {}
var _pan: Vector2 = Vector2.ZERO
var _zoom: float = 0.86
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _hovered_i: int = -1
var _selected_i: int = -1
var _has_available_pulse: bool = false
var _pulse_t: float = 0.0
var _reduce_noise: bool = false
var _noise_cb: Callable

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_reduce_noise = FoxSettings.reduce_noise
	_noise_cb = Callable(self, "_on_reduce_noise_changed")
	if not FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.connect(_noise_cb)
	_build_graph_layout()
	refresh_state()

func _exit_tree() -> void:
	if _noise_cb.is_valid() and FoxSettings.reduce_noise_changed.is_connected(_noise_cb):
		FoxSettings.reduce_noise_changed.disconnect(_noise_cb)

func _on_reduce_noise_changed(enabled: bool) -> void:
	_reduce_noise = enabled
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _reduce_noise or not _has_available_pulse:
		return
	_pulse_t += delta * 3.4
	queue_redraw()

func center_view() -> void:
	_pan = Vector2.ZERO
	_zoom = 0.82
	queue_redraw()

func get_selected_info() -> Dictionary:
	if _selected_i >= 0 and _selected_i < _nodes.size():
		return _nodes[_selected_i]
	return {}

func refresh_state() -> void:
	var avail: int = Economy.avail_shards(GameState)
	_has_available_pulse = false
	for n: Dictionary in _nodes:
		var bkey: String = str(n["branch_key"])
		var idx: int = int(n["idx"])
		var is_br: bool = bool(n["is_bridge"])
		var nid: String = str(n["id"])
		var owned: bool = GameState.is_tree_node_owned(nid)
		var can_unlock: bool = (not owned) and GameState.can_buy_tree_node(bkey, idx, is_br)
		var cost: int = int(n["cost"])
		n["owned"] = owned
		n["can_unlock"] = can_unlock
		n["affordable"] = can_unlock and avail >= cost
		if can_unlock:
			_has_available_pulse = true
	queue_redraw()
	if _selected_i >= 0 and _selected_i < _nodes.size():
		node_selected.emit(_nodes[_selected_i])

func _build_graph_layout() -> void:
	_nodes.clear()
	_edges.clear()
	_node_lookup.clear()

	for br: Dictionary in GameData.TREE_BRANCHES:
		var key: String = str(br.get("key", ""))
		var bname: String = str(br.get("name", ""))
		var blabel: String = str(br.get("label", ""))
		var ang_deg: float = float(br.get("ang", 0.0))
		var ang_rad: float = deg_to_rad(ang_deg)
		var dir := Vector2.from_angle(ang_rad)
		var perp := Vector2(-dir.y, dir.x)

		var br_dict: Dictionary = br.get("bridge", {})
		var br_id: String = str(br_dict.get("id", "br_" + key))
		var br_pos: Vector2 = dir * RING_BRIDGE
		var br_entry := {
			"id": br_id,
			"branch_key": key,
			"branch_name": bname,
			"branch_label": blabel,
			"is_bridge": true,
			"idx": -1,
			"tier": 0,
			"name": str(br_dict.get("name", "Мост")),
			"effects": br_dict.get("e", {}),
			"cost": GameState.get_tree_node_cost(key, -1, true),
			"pos": br_pos,
			"owned": false,
			"can_unlock": false,
			"affordable": false
		}
		var br_node_idx: int = _nodes.size()
		_nodes.append(br_entry)
		_node_lookup[br_id] = br_node_idx

		var raw_nodes: Array = br.get("nodes", [])
		var prev_tier_indices: Array[int] = [br_node_idx]
		var cursor: int = 0
		for t_idx: int in range(GameData.TIER_COUNTS.size()):
			var cnt: int = int(GameData.TIER_COUNTS[t_idx])
			var r_dist: float = RING_BRIDGE + float(t_idx + 1) * TIER_STEP
			var spread: float = 42.0
			var cur_tier_indices: Array[int] = []
			for slot: int in range(cnt):
				if cursor >= raw_nodes.size():
					break
				var raw_entry: Array = raw_nodes[cursor]
				var n_name: String = str(raw_entry[0]) if raw_entry.size() >= 1 else "Перк"
				var n_eff: Dictionary = raw_entry[1] if (raw_entry.size() >= 2 and raw_entry[1] is Dictionary) else {}
				var offset_f: float = (float(slot) - float(cnt - 1) * 0.5) * spread
				var n_pos: Vector2 = dir * r_dist + perp * offset_f
				var nid: String = GameState.tree_node_id(key, cursor)
				var n_entry := {
					"id": nid,
					"branch_key": key,
					"branch_name": bname,
					"branch_label": blabel,
					"is_bridge": false,
					"idx": cursor,
					"tier": t_idx + 1,
					"name": n_name,
					"effects": n_eff,
					"cost": GameState.get_tree_node_cost(key, cursor, false),
					"pos": n_pos,
					"owned": false,
					"can_unlock": false,
					"affordable": false
				}
				var n_node_idx: int = _nodes.size()
				_nodes.append(n_entry)
				_node_lookup[nid] = n_node_idx
				cur_tier_indices.append(n_node_idx)

				if prev_tier_indices.size() == 1:
					_edges.append(Vector2i(prev_tier_indices[0], n_node_idx))
				else:
					for p_idx: int in prev_tier_indices:
						var p_pos: Vector2 = _nodes[p_idx]["pos"]
						if p_pos.distance_to(n_pos) <= TIER_STEP * 1.45:
							_edges.append(Vector2i(p_idx, n_node_idx))
					var has_edge := false
					for e: Vector2i in _edges:
						if e.y == n_node_idx:
							has_edge = true
							break
					if not has_edge:
						var best_p: int = prev_tier_indices[0]
						var best_d: float = 1e9
						for p_idx: int in prev_tier_indices:
							var d: float = (_nodes[p_idx]["pos"] as Vector2).distance_to(n_pos)
							if d < best_d:
								best_d = d
								best_p = p_idx
						_edges.append(Vector2i(best_p, n_node_idx))
				cursor += 1
			prev_tier_indices = cur_tier_indices

func _world_to_screen(p: Vector2) -> Vector2:
	return size * 0.5 + _pan + p * _zoom

func _screen_to_world(sp: Vector2) -> Vector2:
	return (sp - size * 0.5 - _pan) / maxf(_zoom, 0.01)

func _zoom_at(screen_pos: Vector2, delta_z: float) -> void:
	var old_world := _screen_to_world(screen_pos)
	_zoom = clampf(_zoom + delta_z, MIN_ZOOM, MAX_ZOOM)
	var new_screen := _world_to_screen(old_world)
	_pan = (_pan + (screen_pos - new_screen)).clamp(Vector2(-900.0, -900.0), Vector2(900.0, 900.0))
	queue_redraw()

func _pick_node(local_pos: Vector2) -> int:
	var w_pos := _screen_to_world(local_pos)
	var best_i: int = -1
	var best_d: float = 1e9
	for i: int in range(_nodes.size()):
		var n: Dictionary = _nodes[i]
		var r: float = (BRIDGE_RADIUS if bool(n["is_bridge"]) else NODE_RADIUS) + 6.0
		var d: float = (n["pos"] as Vector2).distance_to(w_pos)
		if d <= r and d < best_d:
			best_d = d
			best_i = i
	return best_i

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 0.11)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, -0.11)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_start = mb.position
				_pan_start = _pan
			else:
				var was_click: bool = _dragging and not _drag_moved
				_dragging = false
				if was_click:
					var hit: int = _pick_node(mb.position)
					if hit >= 0:
						var same := (_selected_i == hit)
						_selected_i = hit
						node_selected.emit(_nodes[hit])
						if same or mb.double_click:
							node_activated.emit(_nodes[hit])
						queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			var delta_p: Vector2 = mm.position - _drag_start
			if delta_p.length() > 5.0:
				_drag_moved = true
			if _drag_moved:
				_pan = (_pan_start + delta_p).clamp(Vector2(-900.0, -900.0), Vector2(900.0, 900.0))
				queue_redraw()
		else:
			var hit: int = _pick_node(mm.position)
			if hit != _hovered_i:
				_hovered_i = hit
				if hit >= 0:
					node_hovered.emit(_nodes[hit])
				queue_redraw()

func _draw() -> void:
	var center := _world_to_screen(Vector2.ZERO)
	var font: Font = FoxTheme.get_mono_font()

	# Глубокая кровавая бездна и оккультная радиальная разметка
	draw_rect(Rect2(Vector2.ZERO, size), FoxTheme.BG, true)
	for ring_i: int in [1, 3, 6, 10]:
		var rr: float = (RING_BRIDGE + float(ring_i) * TIER_STEP) * _zoom
		draw_arc(center, rr, 0.0, TAU, 72, Color(FoxTheme.LINE.r, FoxTheme.LINE.g, FoxTheme.LINE.b, 0.65), 1.0, true)

	# Связи от центра к мостам
	for br: Dictionary in GameData.TREE_BRANCHES:
		var br_id: String = str((br.get("bridge", {}) as Dictionary).get("id", ""))
		if _node_lookup.has(br_id):
			var idx: int = int(_node_lookup[br_id])
			var n: Dictionary = _nodes[idx]
			var p2 := _world_to_screen(n["pos"])
			var active: bool = bool(n["owned"])
			var col: Color = FoxTheme.RED_BRIGHT if active else FoxTheme.LINE_HOVER
			draw_line(center, p2, col, 2.6 if active else 1.5, true)

	# Связи между узлами
	for e: Vector2i in _edges:
		var n1: Dictionary = _nodes[e.x]
		var n2: Dictionary = _nodes[e.y]
		var p1 := _world_to_screen(n1["pos"])
		var p2 := _world_to_screen(n2["pos"])
		var owned_both: bool = bool(n1["owned"]) and bool(n2["owned"])
		var avail_link: bool = bool(n1["owned"]) and bool(n2["can_unlock"])
		var col: Color
		var w: float = 1.1
		if owned_both:
			col = FoxTheme.RED_BRIGHT
			w = 2.6
		elif avail_link:
			col = FoxTheme.RED_DARK
			w = 1.7
		else:
			col = Color("#3A0C15")
		draw_line(p1, p2, col, w, true)

	# Центральное ядро перерождения
	var core_r: float = 28.0 * _zoom
	draw_circle(center, core_r + 8.0 * _zoom, Color(FoxTheme.RED.r, FoxTheme.RED.g, FoxTheme.RED.b, 0.18))
	draw_circle(center, core_r, FoxTheme.SURFACE_ELEVATED)
	draw_arc(center, core_r, 0.0, TAU, 36, FoxTheme.RED, 2.2, true)
	draw_string(font, center + Vector2(-24.0 * _zoom, 5.0 * _zoom), "⸸ ЯДРО", HORIZONTAL_ALIGNMENT_CENTER, int(48.0 * _zoom), maxi(9, int(11.0 * _zoom)), FoxTheme.AMBER)

	# Подписи 4 ветвей
	for br: Dictionary in GameData.TREE_BRANCHES:
		var ang_rad: float = deg_to_rad(float(br.get("ang", 0.0)))
		var dir := Vector2.from_angle(ang_rad)
		var lpos := _world_to_screen(dir * (RING_BRIDGE + 11.15 * TIER_STEP))
		draw_string(font, lpos + Vector2(-56.0, 4.0), "◈ " + str(br.get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 112, 12, FoxTheme.RED_SOFT)

	var pulse: float = 0.5 if _reduce_noise else (sin(_pulse_t) * 0.5 + 0.5)

	# Узлы дерева
	for i: int in range(_nodes.size()):
		var n: Dictionary = _nodes[i]
		var sp := _world_to_screen(n["pos"])
		var base_r: float = (BRIDGE_RADIUS if bool(n["is_bridge"]) else NODE_RADIUS) * _zoom
		var owned: bool = bool(n["owned"])
		var can_unlock: bool = bool(n["can_unlock"])
		var affordable: bool = bool(n["affordable"])
		var is_sel: bool = (i == _selected_i)
		var is_hov: bool = (i == _hovered_i)

		var fill_col: Color
		var border_col: Color
		var bw: float = 1.2

		if owned:
			fill_col = FoxTheme.RED_DARK
			border_col = FoxTheme.RED_BRIGHT
			bw = 2.4
		elif can_unlock:
			fill_col = FoxTheme.SURFACE_HOVER
			border_col = FoxTheme.RED
			bw = 1.9 + pulse * 0.9
			if not _reduce_noise:
				draw_circle(sp, base_r + (3.5 + pulse * 3.5) * _zoom, Color(FoxTheme.RED.r, FoxTheme.RED.g, FoxTheme.RED.b, 0.12 + pulse * 0.16))
		else:
			fill_col = FoxTheme.PANEL_BG
			border_col = FoxTheme.LINE
			bw = 1.1

		if is_sel or is_hov:
			draw_circle(sp, base_r + 5.0 * _zoom, Color(FoxTheme.RED.r, FoxTheme.RED.g, FoxTheme.RED.b, 0.18 if is_sel else 0.10))
			border_col = FoxTheme.AMBER if is_sel else FoxTheme.TEXT
			bw = 2.5

		draw_circle(sp, base_r, fill_col)
		draw_arc(sp, base_r, 0.0, TAU, 24, border_col, bw, true)

		var badge_txt: String = "★" if bool(n["is_bridge"]) else str(n["cost"])
		if owned:
			badge_txt = "✓"
		var txt_col: Color = FoxTheme.TEXT if owned else (FoxTheme.AMBER if affordable else (FoxTheme.RED_SOFT if can_unlock else FoxTheme.TEXT_MUTED))
		draw_string(font, sp + Vector2(-base_r, 4.0 * _zoom), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, int(base_r * 2.0), maxi(8, int(10.0 * _zoom)), txt_col)
