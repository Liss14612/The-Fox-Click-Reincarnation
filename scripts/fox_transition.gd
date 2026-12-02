class_name FoxTransition
extends CanvasLayer

var _canvas: Control
var _progress: float = 0.0
var _opening: bool = false
var _calm: bool = false
var _accent: Color = FoxTheme.RED

static var _active: CanvasLayer = null

static func transition_to(tree: SceneTree, scene_path: String, accent: Color = FoxTheme.RED) -> void:
	if tree == null or scene_path == "":
		return
	if _active != null and is_instance_valid(_active):
		return
	var tr: CanvasLayer = new()
	tr._accent = accent
	tr._calm = FoxSettings.reduce_noise
	_active = tr
	tree.root.add_child(tr)
	tr._run(tree, scene_path)

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

func _run(tree: SceneTree, scene_path: String) -> void:
	var close_dur := 0.22 if _calm else 0.28
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_set_progress, 0.0, 1.0, close_dur)
	await tw.finished
	if not is_instance_valid(tree):
		queue_free()
		return
	tree.paused = false
	var err: Error = tree.change_scene_to_file(scene_path)
	if err != OK:
		push_warning("FoxTransition: failed to load %s (%s)" % [scene_path, str(err)])
	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_opening = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var open_dur := 0.24 if _calm else 0.32
	var tw2 := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_method(_set_progress, 1.0, 0.0, open_dur)
	await tw2.finished
	if _active == self:
		_active = null
	queue_free()

func _set_progress(v: float) -> void:
	_progress = clampf(v, 0.0, 1.0)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()

func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	if _calm:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.027, 0.008, 0.016, _progress), true)
		return

	# Стилизованное CRT-сжатие/раскрытие: шторки сверху и снизу + горизонтальная линия развёртки
	var p: float = _progress
	var alpha: float = clampf(p * 1.15, 0.0, 1.0)
	var shut_t: float = clampf(p / 0.72, 0.0, 1.0)
	var bar_h: float = vp.y * 0.5 * shut_t

	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.027, 0.008, 0.016, alpha * 0.65), true)
	_canvas.draw_rect(Rect2(0.0, 0.0, vp.x, bar_h), Color(0.02, 0.005, 0.01, 1.0), true)
	_canvas.draw_rect(Rect2(0.0, vp.y - bar_h, vp.x, bar_h), Color(0.02, 0.005, 0.01, 1.0), true)

	# Светящаяся линия CRT-луча в центре при схлопывании/раскрытии
	var beam_alpha: float = sin(p * PI)
	if beam_alpha > 0.02:
		var cy: float = vp.y * 0.5
		var horiz_shrink: float = maxf(0.0, (p - 0.68) / 0.32)
		var beam_w: float = lerpf(vp.x, 8.0, horiz_shrink)
		var bx: float = (vp.x - beam_w) * 0.5
		var glow_col := Color(_accent.r, _accent.g, _accent.b, beam_alpha * 0.45)
		_canvas.draw_rect(Rect2(bx, cy - 5.0, beam_w, 10.0), glow_col, true)
		_canvas.draw_rect(Rect2(bx, cy - 1.5, beam_w, 3.0), Color(1.0, 0.92, 0.94, beam_alpha * 0.9), true)
