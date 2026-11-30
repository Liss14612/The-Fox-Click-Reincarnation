class_name MenuBackground
extends Control

const SHADER_PATH := "res://shaders/fox_menu_bg.gdshader"
const TIME_WRAP := 3600.0
const BOOT_DELAY := 0.25
const BOOT_SEC := 1.3

## Для теста в инспекторе: 1..16 принудительно задаёт фазу. 0 = берём из игры.
@export_range(0, 16) var debug_phase: int = 0

var _layer: ColorRect
var _mat: ShaderMaterial
var _t: float = 0.0
var _calm: bool = false
var _tier: int = 0
var _boot_tw: Tween

var _has_layout: bool = false
var _seal_c: Vector2 = Vector2.ZERO
var _seal_r: float = 146.0
var _fox_c: Vector2 = Vector2.ZERO
var _fox_h: Vector2 = Vector2(100.0, 135.0)
var _ui_rect: Rect2 = Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if not ResourceLoader.exists(SHADER_PATH):
		visible = false
		set_process(false)
		return

	_layer = get_node_or_null("Layer") as ColorRect
	if _layer == null:
		_layer = ColorRect.new()
		_layer.name = "Layer"
		add_child(_layer)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.color = Color.BLACK

	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH)
	_layer.material = _mat

	resized.connect(_on_resized)
	_on_resized()
	_apply_phase(1, 0)
	_update_process()

func _process(delta: float) -> void:
	_t = fmod(_t + delta, TIME_WRAP)
	_mat.set_shader_parameter("t", _t)

# ---------------------------------------------------------------- API

## Выбирает тир и intensity по фазе (1..16), включает шрам при reinc > 0
## и запускает проявление фона при входе.
func setup(phase: int, reinc: int) -> void:
	if _mat == null:
		return
	var p: int = debug_phase if debug_phase > 0 else phase
	_apply_phase(p, reinc)
	_update_process()
	_play_boot()

## Режим «Снизить визуальный шум».
func set_calm(on: bool) -> void:
	_calm = on
	if _mat == null:
		return
	_mat.set_shader_parameter("calm", on)
	if on:
		_kill_boot()
		_mat.set_shader_parameter("boot", 1.0)
	_update_process()

## Реальная геометрия меню в ГЛОБАЛЬНЫХ координатах (пиксели):
## центр и радиус печати, центр и полуразмеры лиса, прямоугольник левой колонки UI.
func set_layout(seal_center: Vector2, seal_radius: float, fox_center: Vector2, fox_half: Vector2, ui_rect: Rect2) -> void:
	_seal_c = seal_center
	_seal_r = maxf(seal_radius, 1.0)
	_fox_c = fox_center
	_fox_h = Vector2(maxf(fox_half.x, 1.0), maxf(fox_half.y, 1.0))
	_ui_rect = ui_rect
	_has_layout = true
	_push_layout()

# ---------------------------------------------------------------- INTERNAL

func _apply_phase(phase: int, reinc: int) -> void:
	var p: int = clampi(phase, 1, 16)
	_tier = clampi(floori(float(p - 1) / 4.0), 0, 3)
	var intensity: float = float((p - 1) % 4) / 3.0
	var scar: float = 0.0
	if reinc > 0:
		scar = maxf(0.15, minf(float(reinc), 10.0) / 10.0)
	_mat.set_shader_parameter("tier", _tier)
	_mat.set_shader_parameter("intensity", intensity)
	_mat.set_shader_parameter("scar_amount", scar)
	_mat.set_shader_parameter("calm", _calm)
	_mat.set_shader_parameter("t", _t)

func _update_process() -> void:
	# calm: на T1/T2 фон замирает; на T3/T4 время идёт ради медленного «дыхания».
	set_process(_mat != null and (not _calm or _tier >= 2))

func _kill_boot() -> void:
	if _boot_tw != null and _boot_tw.is_valid():
		_boot_tw.kill()
	_boot_tw = null

func _play_boot() -> void:
	_kill_boot()
	if _calm:
		_mat.set_shader_parameter("boot", 1.0)
		return
	_mat.set_shader_parameter("boot", 0.0)
	_boot_tw = create_tween()
	_boot_tw.tween_interval(BOOT_DELAY)
	_boot_tw.tween_method(
		func(v: float) -> void: _mat.set_shader_parameter("boot", v),
		0.0, 1.0, BOOT_SEC
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_resized() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("res", Vector2(maxf(size.x, 1.0), maxf(size.y, 1.0)))
	_push_layout()

func _push_layout() -> void:
	if _mat == null or not _has_layout or size.x <= 1.0 or size.y <= 1.0:
		return
	var origin: Vector2 = get_global_transform().origin
	_mat.set_shader_parameter("seal_pos", (_seal_c - origin) / size)
	_mat.set_shader_parameter("fox_pos", (_fox_c - origin) / size)
	_mat.set_shader_parameter("seal_radius", _seal_r)
	_mat.set_shader_parameter("fox_half", _fox_h)
	var tl: Vector2 = (_ui_rect.position - origin) / size
	var br: Vector2 = (_ui_rect.end - origin) / size
	_mat.set_shader_parameter("ui_rect", Vector4(tl.x, tl.y, br.x, br.y))
