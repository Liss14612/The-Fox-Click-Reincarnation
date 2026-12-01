extends Node

signal state_changed
signal phase_reached(phase_index: int)
signal reincarnated(new_shards_gained: int)

var coins: BigNum
var run_earned: BigNum
var life_earned: BigNum

var run_sec: float = 0.0
var total_play_sec: float = 0.0
var clicks: int = 0
var manual_clicks: int = 0
var fake_clicks: int = 0
var peak_coins: BigNum

var b: Array[int] = []
var b_up: Array = []
var cu: Dictionary = {}

var shards: int = 0
var free_shards: int = 0
var spent: int = 0
var tree: Dictionary = {}
var perks: Dictionary = {}

var rush: float = 0.0
var reinc: int = 0
var phase_t: Array = []
var fx: Dictionary = {}
var ach: Dictionary = {}
var settings: Dictionary = {}

var tree_nodes: Dictionary = {}
var tree_adj: Dictionary = {}
var tree_edges: Array = []

var last_phase: int = 1
var last_saved_unix: int = 0
var _save_timer: float = 0.0

const DEFAULT_PERK_KEYS: Array[String] = [
	"inc_add", "click_mult", "click_flat", "click_pct_add", "click_cap_add",
	"crit_chance", "crit_mult_add", "growth_red", "offline_add", "offline_cap_add",
	"cost_red", "up_cost_red", "up_bonus", "per_bld_100", "diversity",
	"glitch_life_add", "glitch_loss_red", "glitch_buff_add", "glitch_buff_mult_add",
	"glitch_freq", "glitch_grab", "fake_gain", "fake_freq",
	"shard_bonus_add", "shard_gain", "min_shard_red", "curse_red", "reward_mult",
	"deal_interval_red", "rush_dur", "rush_mult", "start_coins", "start_piggy", "per_reinc"
]

const DEFAULT_TIER_COUNTS: Array[int] = [1, 3, 5, 5, 5, 5, 5, 3, 2, 1]
const DEFAULT_TIER_COST: Array[int] = [1, 2, 3, 5, 8, 12, 18, 27, 40, 60]

const DEFAULT_TREE_BRANCHES: Array[Dictionary] = [
	{
		"key": "b", "name": "Ветвь Крови", "label": "КРОВЬ", "ang": 180.0, "col": "#ff1e38",
		"bridge": { "id": "brB", "name": "Мост Крови", "e": { "click_mult": 0.1 } },
		"nodes": [
			["Первая кровь", { "click_flat": 1.0 }],
			["Заточенные когти", { "click_mult": 0.05 }], ["Метка охотника", { "crit_chance": 0.01 }], ["Жажда", { "click_pct_add": 0.002 }],
			["Рваные раны", { "click_mult": 0.06 }], ["Кровавая искра", { "crit_chance": 0.015 }], ["Привкус железа", { "click_flat": 3.0 }], ["Горячая кровь", { "click_pct_add": 0.003 }], ["Быстрые лапы", { "click_cap_add": 1 }],
			["Глубокий укус", { "crit_mult_add": 1.0 }], ["Алая вспышка", { "click_mult": 0.08 }], ["Пульс 146", { "click_pct_add": 0.004 }], ["Охотничий азарт", { "crit_chance": 0.02 }], ["Мясной крюк", { "click_flat": 8.0 }],
			["Ритм бойни", { "click_cap_add": 1 }], ["Кровавый поток", { "click_mult": 0.1 }], ["Хруст костей", { "crit_mult_add": 2.0 }], ["Резня", { "click_pct_add": 0.005 }], ["Прицельный удар", { "crit_chance": 0.025 }],
			["Багровый рефлекс", { "click_cap_add": 2 }], ["Ярость Лиса", { "click_mult": 0.12 }], ["Вены как провода", { "click_pct_add": 0.006 }], ["Хищный глаз", { "crit_chance": 0.03 }], ["Острее бритвы", { "click_flat": 25.0 }],
			["Перелом", { "crit_mult_add": 3.0 }], ["Багровая жатва", { "click_mult": 0.15 }], ["Кинетический укус", { "click_pct_add": 0.008 }], ["Метроном смерти", { "click_cap_add": 2 }], ["Аортный разрыв", { "crit_chance": 0.035 }],
			["Ураган когтей", { "click_mult": 0.2, "click_cap_add": 1 }], ["Кровавая алгебра", { "click_pct_add": 0.012 }], ["Бойня без остановки", { "crit_mult_add": 4.0, "crit_chance": 0.02 }],
			["Сердцебиение Бога", { "click_pct_add": 0.015, "click_mult": 0.25 }], ["Палач 146", { "crit_chance": 0.05, "crit_mult_add": 6.0 }],
			["КРОВАВЫЙ ЛИС", { "click_mult": 0.5, "click_pct_add": 0.02, "click_flat": 100.0 }]
		]
	},
	{
		"key": "d", "name": "Ветвь Данных", "label": "ДАННЫЕ", "ang": 0.0, "col": "#00e5ff",
		"bridge": { "id": "brD", "name": "Мост Данных", "e": { "cost_red": 0.03 } },
		"nodes": [
			["Чистый лист", { "cost_red": 0.02 }],
			["Дешёвая рабсила", { "cost_red": 0.02 }], ["Кэш-память", { "offline_add": 0.05 }], ["Алгоритм роста", { "growth_red": 0.001 }],
			["Оптовые закупки", { "cost_red": 0.03 }], ["Ночной режим", { "offline_cap_add": 2.0 }], ["Рефакторинг", { "growth_red": 0.0015 }], ["Скидка для своих", { "up_cost_red": 0.05 }], ["Связка модулей", { "diversity": 0.004 }],
			["Дефрагментация", { "inc_add": 0.03 }], ["Сжатие цен", { "growth_red": 0.002 }], ["Фоновые процессы", { "offline_add": 0.08 }], ["Конвейер", { "per_bld_100": 0.01 }], ["Бракованные чертежи", { "up_cost_red": 0.06 }],
			["Резервный канал", { "offline_cap_add": 3.0 }], ["Теневой бюджет", { "cost_red": 0.04 }], ["Синергия блоков", { "diversity": 0.006 }], ["Мемоизация", { "growth_red": 0.0025 }], ["Паразитный доход", { "inc_add": 0.04 }],
			["Автопилот", { "offline_add": 0.1 }], ["Распределённый кэш", { "per_bld_100": 0.015 }], ["Контрабандные поставки", { "cost_red": 0.05 }], ["Ускорение улучшений", { "up_bonus": 0.03 }], ["Параллельность", { "inc_add": 0.05 }],
			["Нулевая задержка", { "growth_red": 0.003 }], ["Серверная ферма", { "per_bld_100": 0.02 }], ["Спящий режим", { "offline_cap_add": 4.0 }], ["Многоуровневая синергия", { "diversity": 0.008 }], ["Оптимизатор 146", { "up_cost_red": 0.08 }],
			["Квантовый кэш", { "offline_add": 0.15, "offline_cap_add": 4.0 }], ["Бесконечный цикл", { "growth_red": 0.004, "cost_red": 0.05 }], ["Теневая сеть", { "inc_add": 0.08, "up_bonus": 0.05 }],
			["Архив мёртвых душ", { "per_bld_100": 0.03, "diversity": 0.01 }], ["Безлимитный трафик", { "growth_red": 0.005, "up_bonus": 0.08 }],
			["ЗОЛОТОЕ СЕЧЕНИЕ", { "growth_red": 0.008, "inc_add": 0.15, "offline_add": 0.2 }]
		]
	},
	{
		"key": "g", "name": "Ветвь Глитча", "label": "ГЛИТЧ", "ang": 270.0, "col": "#d6ff3a",
		"bridge": { "id": "brG", "name": "Мост Глитча", "e": { "glitch_life_add": 1.0 } },
		"nodes": [
			["Битый пиксель", { "glitch_life_add": 1.0 }],
			["Эхо сбоя", { "glitch_freq": 0.05 }], ["Мягкий откат", { "glitch_loss_red": 0.1 }], ["Эхо-ячейка", { "glitch_grab": 2.0 }],
			["Долгий отклик", { "glitch_life_add": 1.0 }], ["Жадный перехват", { "glitch_grab": 5.0 }], ["Сброс шума", { "glitch_loss_red": 0.1 }], ["Ложный след", { "fake_gain": 3.0 }], ["Шум в канале", { "glitch_freq": 0.06 }],
			["Буферный разгон", { "glitch_buff_add": 3.0 }], ["Синхронный сбой", { "inc_add": 0.02 }], ["Фальшивая дверь", { "fake_freq": 0.1 }], ["Страховка сбоя", { "glitch_loss_red": 0.15 }], ["Глитч-резерв", { "glitch_grab": 6.0 }],
			["Перегрузка", { "glitch_buff_mult_add": 1.0 }], ["Чужие деньги", { "fake_gain": 5.0 }], ["Ускоренный сбой", { "glitch_freq": 0.06 }], ["Резонанс", { "inc_add": 0.03 }], ["Дрожащая рука", { "glitch_life_add": 1.5 }],
			["Кража кадров", { "glitch_grab": 10.0 }], ["Очистка буфера", { "glitch_buff_add": 3.0 }], ["Ловушка для лжи", { "fake_freq": 0.15 }], ["Гнилой компилятор", { "glitch_freq": 0.07 }], ["Питательный сбой", { "glitch_grab": 8.0 }],
			["Растяжка буфера", { "glitch_buff_add": 5.0 }], ["Выгодный обман", { "fake_gain": 8.0 }], ["Всплеск данных", { "inc_add": 0.04 }], ["Безболезненный сбой", { "glitch_loss_red": 0.2 }], ["Генератор ошибок", { "glitch_buff_mult_add": 1.5 }],
			["Каскад ERROR", { "glitch_grab": 20.0, "glitch_freq": 0.08 }], ["Глитч-поток", { "glitch_buff_add": 4.0, "glitch_freq": 0.05 }], ["Мастер подлога", { "fake_gain": 12.0, "fake_freq": 0.2 }],
			["Хаос-двигатель", { "inc_add": 0.06, "glitch_buff_mult_add": 2.0 }], ["Режим бога ошибок", { "glitch_loss_red": 0.3, "glitch_life_add": 2.0 }],
			["ТОЧКА СИНГУЛЯРНОГО СБОЯ", { "inc_add": 0.12, "glitch_grab": 30.0, "glitch_buff_mult_add": 2.5, "glitch_freq": 0.1 }]
		]
	},
	{
		"key": "c", "name": "Ветвь Культа", "label": "КУЛЬТ", "ang": 90.0, "col": "#c77dff",
		"bridge": { "id": "brC", "name": "Мост Культа", "e": { "shard_bonus_add": 0.002 } },
		"nodes": [
			["Первая молитва", { "shard_bonus_add": 0.002 }],
			["Алтарная свеча", { "start_coins": 500.0 }], ["Шёпот паствы", { "per_reinc": 0.01 }], ["Кровавый шрам", { "curse_red": 0.05 }],
			["Пепел предков", { "shard_gain": 0.03 }], ["Дар первых", { "start_piggy": 5.0 }], ["Скорбь", { "rush_dur": 30.0 }], ["Покаяние", { "curse_red": 0.06 }], ["Тайный псалом", { "shard_bonus_add": 0.002 }],
			["Культ чистого тела", { "per_reinc": 0.015 }], ["Ритуал спешки", { "rush_mult": 0.25 }], ["Щедрый дьявол", { "reward_mult": 0.05 }], ["Урожай душ", { "shard_gain": 0.04 }], ["Пепельный капитал", { "start_coins": 5000.0 }],
			["Отпущение", { "curse_red": 0.08 }], ["Хор мёртвых", { "shard_bonus_add": 0.003 }], ["Рожденные заново", { "start_piggy": 10.0 }], ["Ускорение рассвета", { "rush_dur": 45.0 }], ["Договорная сила", { "deal_interval_red": 0.05 }],
			["Слепая вера", { "per_reinc": 0.02 }], ["Золото алтаря", { "start_coins": 50000.0 }], ["Оптовая жертва", { "reward_mult": 0.08 }], ["Колесо жатвы", { "shard_gain": 0.05 }], ["Милость Лиса", { "min_shard_red": 1.0 }],
			["Вечный прах", { "shard_bonus_add": 0.004 }], ["Время течёт вспять", { "rush_mult": 0.4 }], ["Грех без цены", { "curse_red": 0.1 }], ["Фанатизм", { "per_reinc": 0.025 }], ["Конвейер душ", { "shard_gain": 0.06 }],
			["Купель мучений", { "reward_mult": 0.1, "deal_interval_red": 0.05 }], ["Лисий псалтырь", { "start_coins": 1.0e6, "start_piggy": 20.0 }], ["Мессия руин", { "rush_dur": 90.0, "rush_mult": 0.35 }],
			["Отречение от боли", { "curse_red": 0.15, "min_shard_red": 1.0 }], ["Алтарь вечной ночи", { "shard_bonus_add": 0.006, "shard_gain": 0.08 }],
			["ВЕРХОВНЫЙ ЖРЕЦ 146", { "per_reinc": 0.04, "shard_bonus_add": 0.01, "reward_mult": 0.15, "rush_mult": 0.5, "curse_red": 0.1 }]
		]
	}
]

func _ready() -> void:
	_build_tree_graph()
	_reset_all_state()
	if not _load_save():
		_init_perks()
	_apply_offline_progress()
	last_phase = Economy.phase_of(self)
	_sync_peak_coins()
	state_changed.emit()

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var time_mult: float = 1.0
	if rush > 0.0:
		var r_mult: float = float(perks.get("rush_mult", 0.0))
		if r_mult > 0.0:
			time_mult += r_mult
		rush = maxf(0.0, rush - delta)

	var sdt: float = delta * time_mult
	run_sec += sdt
	total_play_sec += sdt

	var passive_bn: BigNum = _get_passive_cps_bn()
	if passive_bn != null:
		var gained_bn: BigNum = _bn_mul_float(passive_bn, sdt)
		if gained_bn.to_float() > 0.0:
			_earn_bignum(gained_bn)

	_tick_fx(sdt)

	_save_timer += delta
	if _save_timer >= 5.0:
		_save_timer = 0.0
		save_game()

func _bn_from_float(val: float) -> BigNum:
	if is_nan(val) or is_inf(val) or val <= 0.0:
		return BigNum.new(0.0, 0)
	return BigNum.new(val, 0)

func _bn_clone(bn: BigNum) -> BigNum:
	if bn == null:
		return BigNum.new(0.0, 0)
	return BigNum.new(bn.mantissa, bn.exponent)

func _bn_mul_float(bn: BigNum, mult: float) -> BigNum:
	if bn == null:
		return BigNum.new(0.0, 0)
	var copy: BigNum = BigNum.new(bn.mantissa * mult, bn.exponent)
	if copy.has_method("normalize"):
		copy.normalize()
	return copy

func _bn_sub(a: BigNum, b_val: BigNum) -> BigNum:
	if a == null:
		return BigNum.new(0.0, 0)
	if b_val == null:
		return _bn_clone(a)
	if _bn_cmp(a, b_val) <= 0:
		return BigNum.new(0.0, 0)
	var af: float = a.to_float()
	var bf: float = b_val.to_float()
	if is_inf(af) or is_inf(bf) or absf(af - bf) > 1e12:
		return _bn_clone(a)
	return BigNum.new(maxf(0.0, af - bf), 0)

func _bn_cmp(a: BigNum, b_val: BigNum) -> int:
	if a == null and b_val == null:
		return 0
	if a == null:
		return -1
	if b_val == null:
		return 1
	if is_zero_approx(a.mantissa) and is_zero_approx(b_val.mantissa):
		return 0
	if is_zero_approx(a.mantissa):
		return -1 if b_val.mantissa > 0.0 else 1
	if is_zero_approx(b_val.mantissa):
		return 1 if a.mantissa > 0.0 else -1
	if a.mantissa > 0.0 and b_val.mantissa < 0.0:
		return 1
	if a.mantissa < 0.0 and b_val.mantissa > 0.0:
		return -1
	var dir_sign: float = 1.0 if a.mantissa > 0.0 else -1.0
	if a.exponent != b_val.exponent:
		return int(dir_sign) if a.exponent > b_val.exponent else -int(dir_sign)
	if is_equal_approx(a.mantissa, b_val.mantissa):
		return 0
	return 1 if a.mantissa > b_val.mantissa else -1

func _get_passive_cps_bn() -> BigNum:
	var res: Variant = Economy.cps(self, false)
	if res is BigNum:
		return res
	return _bn_from_float(float(res))

func _get_cost_bignum(idx: int, count: int) -> BigNum:
	var res: Variant = Economy.b_cost_n(self, idx, int(b[idx]), count)
	if res is BigNum:
		return res
	return _bn_from_float(float(res))

func _init_perks() -> void:
	perks.clear()
	for k in DEFAULT_PERK_KEYS:
		perks[k] = 0.0

func recalc_perks() -> void:
	_init_perks()
	for node_id in tree.keys():
		if not bool(tree[node_id]):
			continue
		if not tree_nodes.has(node_id):
			continue
		var eff: Dictionary = tree_nodes[node_id].get("e", {})
		for k in eff.keys():
			perks[k] = float(perks.get(k, 0.0)) + float(eff[k])
	state_changed.emit()

func _reset_all_state() -> void:
	coins = BigNum.new(0.0, 0)
	run_earned = BigNum.new(0.0, 0)
	life_earned = BigNum.new(0.0, 0)
	peak_coins = BigNum.new(0.0, 0)

	run_sec = 0.0
	total_play_sec = 0.0
	clicks = 0
	manual_clicks = 0
	fake_clicks = 0

	b.clear()
	b_up.clear()
	for _i in range(GameData.BUILDINGS.size()):
		b.append(0)
		b_up.append([])

	cu = {}
	for u in GameData.SYSTEM_UPS:
		cu[String(u["k"])] = false

	shards = 0
	free_shards = 0
	spent = 0
	tree = {}
	_init_perks()

	rush = 0.0
	reinc = 0
	fx = {}
	ach = {}
	settings = {
		"fog": true,
		"reduced_motion": false
	}
	_reset_phase_times()
	last_phase = 1

func _reset_phase_times() -> void:
	phase_t.clear()
	var pt_len: int = maxi(0, GameData.PHASES.size() - 1)
	for _k in range(pt_len):
		phase_t.append(null)

func _earn_bignum(add_bn: BigNum) -> void:
	if add_bn == null or add_bn.to_float() <= 0.0:
		return
	coins = coins.add(add_bn)
	run_earned = run_earned.add(add_bn)
	life_earned = life_earned.add(add_bn)
	_sync_peak_coins()
	_check_phase_timings()
	_check_phase_change()

func earn(amount: float) -> void:
	if is_nan(amount) or is_inf(amount) or amount <= 0.0:
		return
	_earn_bignum(_bn_from_float(amount))

func _sync_peak_coins() -> void:
	if _bn_cmp(coins, peak_coins) > 0:
		peak_coins = _bn_clone(coins)

func _check_phase_timings() -> void:
	var run_f: float = run_earned.to_float()
	var pt_len: int = mini(phase_t.size(), GameData.PHASES.size() - 1)
	for k in range(pt_len):
		if phase_t[k] == null:
			var edge: float = float(GameData.PHASES[k + 1]["edge"])
			if run_f >= edge:
				phase_t[k] = run_sec

func _check_phase_change() -> void:
	var current_p: int = Economy.phase_of(self)
	if current_p > last_phase:
		last_phase = current_p
		phase_reached.emit(current_p)
	elif current_p < last_phase:
		last_phase = current_p

func register_click(is_manual: bool = true) -> float:
	clicks += 1
	if is_manual:
		manual_clicks += 1

	var base_click: float = float(Economy.click_base(self))
	var gain: float = base_click * (1.0 + float(perks.get("click_mult", 0.0)))
	var pct: float = float(Economy.click_pct(self))
	if pct > 0.0:
		gain += _get_passive_cps_bn().to_float() * pct

	var crit_chance: float = minf(0.75, float(perks.get("crit_chance", 0.0)))
	if crit_chance > 0.0 and randf() < crit_chance:
		gain *= 5.0 + float(perks.get("crit_mult_add", 0.0))

	earn(gain)
	state_changed.emit()
	return gain

func can_buy_building(idx: int, count: int) -> bool:
	if idx < 0 or idx >= GameData.BUILDINGS.size() or count <= 0:
		return false
	var cost_bn: BigNum = _get_cost_bignum(idx, count)
	return _bn_cmp(coins, cost_bn) >= 0

func buy_building(idx: int, count: int) -> bool:
	if not can_buy_building(idx, count):
		return false
	var cost_bn: BigNum = _get_cost_bignum(idx, count)
	coins = _bn_sub(coins, cost_bn)
	b[idx] = int(b[idx]) + count
	_check_phase_change()
	state_changed.emit()
	return true

func spend_coins(amount: float) -> bool:
	if amount <= 0.0:
		return true
	var cost_bn: BigNum = _bn_from_float(amount)
	if _bn_cmp(coins, cost_bn) < 0:
		return false
	coins = _bn_sub(coins, cost_bn)
	state_changed.emit()
	return true

func get_new_shards() -> int:
	var life_f: float = maxf(0.0, life_earned.to_float())
	var gain_mult: float = 1.0 + float(perks.get("shard_gain", 0.0))
	var total_possible: int = int(floor(pow(life_f / 1.5e6, 1.0 / 3.0) * gain_mult + 1e-9))
	return maxi(0, total_possible - shards)

func get_min_new_shards() -> int:
	var red: int = mini(4, int(floor(float(perks.get("min_shard_red", 0.0)))))
	return maxi(1, 5 - red)

func can_reincarnate() -> bool:
	if float(fx.get("void_lock", 0.0)) > 0.0:
		return false
	return get_new_shards() >= get_min_new_shards()

func perform_reincarnation() -> int:
	if not can_reincarnate():
		return 0
	var gained: int = get_new_shards()
	if gained <= 0:
		return 0

	shards += gained
	reinc += 1

	coins = BigNum.new(float(perks.get("start_coins", 0.0)), 0)
	run_earned = BigNum.new(0.0, 0)
	run_sec = 0.0
	_sync_peak_coins()
	_reset_phase_times()

	for i in range(GameData.BUILDINGS.size()):
		b[i] = 0
		b_up[i] = []

	var start_piggy: int = int(floor(float(perks.get("start_piggy", 0.0))))
	if start_piggy > 0 and b.size() > 0:
		b[0] = start_piggy

	for u in GameData.SYSTEM_UPS:
		cu[String(u["k"])] = false

	var r_dur: float = float(perks.get("rush_dur", 0.0))
	var r_mult: float = float(perks.get("rush_mult", 0.0))
	rush = r_dur if r_mult > 0.0 else 0.0

	last_phase = Economy.phase_of(self)
	reincarnated.emit(gained)
	save_game()
	state_changed.emit()
	return gained

func _tick_fx(dt: float) -> void:
	for k in fx.keys():
		var left: float = float(fx[k]) - dt
		if left <= 0.0:
			fx.erase(k)
		else:
			fx[k] = left

func _apply_offline_progress() -> void:
	if last_saved_unix <= 0:
		return
	var now_unix: int = int(Time.get_unix_time_from_system())
	var elapsed: float = float(maxi(0, now_unix - last_saved_unix))
	if elapsed <= 10.0:
		return

	var cap_h: float = 8.0 + float(perks.get("offline_cap_add", 0.0))
	var rate: float = minf(1.5, 0.5 + float(perks.get("offline_add", 0.0)))
	var effective_sec: float = minf(elapsed, cap_h * 3600.0)

	var passive_bn: BigNum = _get_passive_cps_bn()
	if passive_bn != null:
		var offline_bn: BigNum = _bn_mul_float(passive_bn, effective_sec * rate)
		if offline_bn.to_float() > 0.0:
			_earn_bignum(offline_bn)
	_tick_fx(elapsed)

func save_game() -> void:
	last_saved_unix = int(Time.get_unix_time_from_system())
	var payload: Dictionary = {
		"ver": "fox_alpha_v6_godot",
		"saved_at": last_saved_unix,
		"coins": coins.to_float(),
		"run_earned": run_earned.to_float(),
		"life_earned": life_earned.to_float(),
		"peak_coins": peak_coins.to_float(),
		"run_sec": run_sec,
		"total_play_sec": total_play_sec,
		"clicks": clicks,
		"manual_clicks": manual_clicks,
		"fake_clicks": fake_clicks,
		"b": b.duplicate(),
		"b_up": b_up.duplicate(true),
		"cu": cu.duplicate(),
		"shards": shards,
		"free_shards": free_shards,
		"spent": spent,
		"tree": tree.duplicate(),
		"rush": rush,
		"reinc": reinc,
		"phase_t": phase_t.duplicate(),
		"fx": fx.duplicate(),
		"ach": ach.duplicate(),
		"settings": settings.duplicate()
	}
	var file := FileAccess.open("user://fox_save.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload))

func _load_save() -> bool:
	if not FileAccess.file_exists("user://fox_save.json"):
		return false
	var file := FileAccess.open("user://fox_save.json", FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed

	coins = BigNum.new(float(d.get("coins", 0.0)), 0)
	run_earned = BigNum.new(float(d.get("run_earned", 0.0)), 0)
	life_earned = BigNum.new(float(d.get("life_earned", 0.0)), 0)
	peak_coins = BigNum.new(float(d.get("peak_coins", coins.to_float())), 0)

	run_sec = float(d.get("run_sec", 0.0))
	total_play_sec = float(d.get("total_play_sec", run_sec))
	clicks = int(d.get("clicks", 0))
	manual_clicks = int(d.get("manual_clicks", clicks))
	fake_clicks = int(d.get("fake_clicks", 0))

	var raw_b: Array = d.get("b", [])
	for i in range(GameData.BUILDINGS.size()):
		b[i] = int(raw_b[i]) if i < raw_b.size() else 0

	var raw_bup: Array = d.get("b_up", [])
	for i in range(GameData.BUILDINGS.size()):
		if i < raw_bup.size() and typeof(raw_bup[i]) == TYPE_ARRAY:
			b_up[i] = (raw_bup[i] as Array).duplicate()
		else:
			b_up[i] = []

	var raw_cu: Dictionary = d.get("cu", {})
	for u in GameData.SYSTEM_UPS:
		var key: String = String(u["k"])
		cu[key] = bool(raw_cu.get(key, false))

	shards = int(d.get("shards", 0))
	free_shards = int(d.get("free_shards", 0))
	spent = int(d.get("spent", 0))
	tree = {}
	var raw_tree: Dictionary = d.get("tree", {})
	for k in raw_tree.keys():
		if tree_nodes.has(String(k)) and bool(raw_tree[k]):
			tree[String(k)] = 1
	recalc_perks()

	rush = float(d.get("rush", 0.0))
	reinc = int(d.get("reinc", 0))

	var pt_len: int = maxi(0, GameData.PHASES.size() - 1)
	var raw_pt: Array = d.get("phase_t", [])
	phase_t.clear()
	for k in range(pt_len):
		if k < raw_pt.size() and raw_pt[k] != null:
			phase_t.append(float(raw_pt[k]))
		else:
			phase_t.append(null)

	fx = d.get("fx", {}).duplicate() if typeof(d.get("fx", {})) == TYPE_DICTIONARY else {}
	ach = d.get("ach", {}).duplicate() if typeof(d.get("ach", {})) == TYPE_DICTIONARY else {}
	if typeof(d.get("settings", {})) == TYPE_DICTIONARY:
		for sk in (d["settings"] as Dictionary).keys():
			settings[sk] = d["settings"][sk]

	last_saved_unix = int(d.get("saved_at", 0))
	return true

func _build_tree_graph() -> void:
	tree_nodes.clear()
	tree_adj.clear()
	tree_edges.clear()

	var add_node := func(id: String, title: String, eff: Dictionary, cost: int, x: float, y: float, br: String, kind: String, tier: int) -> void:
		tree_nodes[id] = {
			"id": id, "name": title, "e": eff, "cost": cost,
			"x": x, "y": y, "br": br, "kind": kind, "tier": tier
		}
		tree_adj[id] = []

	var edge_set: Dictionary = {}
	var link_nodes := func(a: String, b_id: String) -> void:
		var k: String = "%s|%s" % [a, b_id] if a < b_id else "%s|%s" % [b_id, a]
		if edge_set.has(k):
			return
		edge_set[k] = true
		tree_edges.append([a, b_id])
		(tree_adj[a] as Array).append(b_id)
		(tree_adj[b_id] as Array).append(a)

	add_node.call("core", "Точка входа // Ядро 146", { "inc_add": 0.05 }, 1, 0.0, 0.0, "core", "core", -1)
	add_node.call("ring", "Печать пересечения", { "inc_add": 0.1, "per_reinc": 0.01 }, 8, -36.0, -36.0, "core", "bridge", -1)
	link_nodes.call("core", "ring")

	var deg2rad: float = PI / 180.0

	for branch in DEFAULT_TREE_BRANCHES:
		var b_key: String = String(branch["key"])
		var ang: float = float(branch["ang"]) * deg2rad
		var dx: float = cos(ang)
		var dy: float = sin(ang)
		var px: float = -dy
		var py: float = dx

		var bridge: Dictionary = branch["bridge"]
		var bx: float = snappedf(dx * 68.0, 0.1)
		var by: float = snappedf(dy * 68.0, 0.1)
		var br_id: String = String(bridge["id"])
		add_node.call(br_id, String(bridge["name"]), bridge.get("e", {}), 2, bx, by, b_key, "bridge", -1)
		link_nodes.call("core", br_id)
		if b_key == "b" or b_key == "g":
			link_nodes.call("ring", br_id)

		var nodes_list: Array = branch["nodes"]
		var idx: int = 0
		var prev_ids: Array[String] = [br_id]
		var prev_x: Array[float] = [0.0]

		for t in range(DEFAULT_TIER_COUNTS.size()):
			var cnt: int = int(DEFAULT_TIER_COUNTS[t])
			var cost: int = int(DEFAULT_TIER_COST[t]) if t < DEFAULT_TIER_COST.size() else 1
			var cur_ids: Array[String] = []
			var cur_x: Array[float] = []

			for j in range(cnt):
				if idx >= nodes_list.size():
					break
				var xj: float = float(j) - (float(cnt) - 1.0) / 2.0
				var spec: Array = nodes_list[idx]
				var nx: float = snappedf(dx * (124.0 + float(t) * 58.0) + px * (xj * 54.0), 0.1)
				var ny: float = snappedf(dy * (124.0 + float(t) * 58.0) + py * (xj * 54.0), 0.1)
				var nid: String = "%s%d" % [b_key, idx]
				var kind: String = "key" if t >= 8 else "node"
				add_node.call(nid, String(spec[0]), spec[1], cost, nx, ny, b_key, kind, t)
				cur_ids.append(nid)
				cur_x.append(xj)
				idx += 1

			for j in range(cur_ids.size()):
				if t == 0:
					link_nodes.call(cur_ids[j], prev_ids[0])
					continue
				var ranked: Array = []
				for k in range(prev_x.size()):
					ranked.append({ "k": k, "d": absf(prev_x[k] - cur_x[j]) })
				ranked.sort_custom(func(a_item: Dictionary, b_item: Dictionary) -> bool:
					return float(a_item["d"]) < float(b_item["d"])
				)
				link_nodes.call(cur_ids[j], prev_ids[int(ranked[0]["k"])])
				if ranked.size() > 1 and float(ranked[1]["d"]) <= 1.05:
					link_nodes.call(cur_ids[j], prev_ids[int(ranked[1]["k"])])

			for j in range(1, cur_ids.size()):
				link_nodes.call(cur_ids[j - 1], cur_ids[j])

			prev_ids = cur_ids
			prev_x = cur_x
