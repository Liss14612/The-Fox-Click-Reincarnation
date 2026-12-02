extends Node

signal state_changed
signal upgrades_changed
signal phase_changed(new_phase: int)
signal phase_completed(finished_phase: int, elapsed_sec: float)
signal reincarnated(new_shards: int)
signal stall_detected
signal voice_logged(text: String)
signal deal_requested(deal: Dictionary)
signal glitch_spawn_requested(count: int)
signal screen_flash_requested(intensity: float, shake: bool)

const STALL_SECONDS := 180.0
const MAX_STEP_DT := 1.0

const DEALS: Array[Dictionary] = [
	{ "id": "over",     "name": "Кровавый оверклокинг", "rew": "×4 к пассивному доходу на 4 мин.",            "cur": "Экран переходит в жёсткий 1-битный ч/б режим." },
	{ "id": "eater",    "name": "Пожиратель курсора",   "rew": "×10 к силе клика на 2 мин.",                  "cur": "Кнопки магазина убегают от курсора при наведении." },
	{ "id": "sac",      "name": "Жертва паствы",        "rew": "Мгновенно: 15 минут текущего CPS.",            "cur": "Сжигает 20% самого дорогого купленного здания." },
	{ "id": "greed",    "name": "Слепая жадность",      "rew": "×3 ко всему доходу на 6 мин.",                "cur": "Все числа и цены заменены на ERR_0x00." },
	{ "id": "spam",     "name": "Вирусный спам",        "rew": "Мгновенно: 5 глитч-артефактов 146.",           "cur": "Штраф за пропуск глитча растёт с 5% до 15%." },
	{ "id": "rollback", "name": "Откат ядра",           "rew": "Стоимость всех зданий −35% на 3 мин.",        "cur": "Пассивный доход падает до 0 (только клики)." },
	{ "id": "phantom",  "name": "Фантомная боль",       "rew": "10% шанс критического удара ×250.",           "cur": "Каждый клик без крита сжигает 0.5% монет." },
	{ "id": "void",     "name": "Сделка с Пустотой",    "rew": "Мгновенно: +25% к монетам забега.",           "cur": "Улучшения заблокированы на 10 мин." },
	{ "id": "agony",    "name": "Агония Fox OS",        "rew": "×6.66 ко всему доходу на 66 сек.",            "cur": "После баффа: −50% ко всему доходу на 5 мин." }
]

var coins: BigNum = BigNum.zero()
var run_earned: BigNum = BigNum.zero()
var life_earned: BigNum = BigNum.zero()
var max_coins: BigNum = BigNum.zero()

var shards: int = 0
var free_shards: int = 0
var reinc: int = 0
var spent: int = 0
var tree: Dictionary = {}
var perks: Dictionary = {}

var b: Array[int] = []
var b_up: Array = []
var cu: Dictionary = {}
var fx: Dictionary = {}

var run_sec: float = 0.0
var phase_time: float = 0.0
var clicks: int = 0
var manual_clicks: int = 0
var fake_clicks: int = 0
var click_win: Array[float] = []

var total_sec: float = 0.0
var last_phase: int = 1

var buy_amt: String = "1"
var buff_until: float = 0.0
var deal_timer: float = 0.0
var glitch_timer: float = 45.0

var _stall_cd: float = 2.0
var _stall_offered: bool = false

func _ready() -> void:
	reset_run_data()
	load_game()
	last_phase = Economy.phase_of(self)
	var p_idx: int = clampi(last_phase - 1, 0, GameData.PHASES.size() - 1)
	voice_logged.emit(str(GameData.PHASES[p_idx].get("log", "")))

func reset_run_data() -> void:
	var start_c: float = float(perks.get("start_coins", 0.0))
	var start_p: int = maxi(0, int(floor(float(perks.get("start_piggy", 0.0)))))
	coins = BigNum.from_float(start_c) if start_c > 0.0 else BigNum.zero()
	run_earned = BigNum.zero()
	b.clear()
	b_up.clear()
	for _i: int in range(GameData.BUILDINGS.size()):
		b.append(0)
		b_up.append([])
	if start_p > 0 and not b.is_empty():
		b[0] = start_p
	cu.clear()
	for u: Dictionary in GameData.SYSTEM_UPS:
		cu[String(u["k"])] = false
	phase_time = 0.0
	run_sec = 0.0
	clicks = 0
	manual_clicks = 0
	fake_clicks = 0
	fx.clear()
	click_win.clear()
	deal_timer = 0.0
	glitch_timer = 45.0
	buff_until = 0.0
	_stall_cd = 2.0
	_stall_offered = false

func reset_all_state() -> void:
	life_earned = BigNum.zero()
	max_coins = BigNum.zero()
	shards = 0
	free_shards = 0
	reinc = 0
	spent = 0
	tree.clear()
	perks.clear()
	total_sec = 0.0
	last_phase = 1
	buy_amt = "1"
	reset_run_data()

func _reset_all_state() -> void:
	reset_all_state()

func is_buff_active() -> bool:
	return Time.get_unix_time_from_system() < buff_until

func get_effective_cps() -> BigNum:
	if float(fx.get("rollback", 0.0)) > 0.0:
		return BigNum.zero()
	var base_f: float = Economy.cps(self, is_buff_active())
	if is_nan(base_f) or is_inf(base_f) or base_f <= 0.0:
		return BigNum.zero()
	return BigNum.from_float(base_f)

func earn(amount: Variant) -> void:
	var bn: BigNum
	if amount is BigNum:
		bn = (amount as BigNum).copy()
	elif typeof(amount) == TYPE_FLOAT or typeof(amount) == TYPE_INT:
		var f_val: float = float(amount)
		if is_nan(f_val) or is_inf(f_val) or f_val <= 0.0:
			return
		bn = BigNum.from_float(f_val)
	else:
		return

	if is_nan(bn.mantissa) or is_inf(bn.mantissa) or is_zero_approx(bn.mantissa) or bn.mantissa < 0.0:
		return

	coins = coins.add(bn)
	run_earned = run_earned.add(bn)
	life_earned = life_earned.add(bn)
	if coins.gte(max_coins):
		max_coins = coins.copy()

	var ph: int = Economy.phase_of(self)
	if ph > last_phase:
		var finished_p: int = last_phase
		var elapsed: float = phase_time
		last_phase = ph
		phase_time = 0.0
		phase_completed.emit(finished_p, elapsed)
		phase_changed.emit(ph)
		var p_idx: int = clampi(ph - 1, 0, GameData.PHASES.size() - 1)
		var pdata: Dictionary = GameData.PHASES[p_idx]
		voice_logged.emit(str(pdata.get("log", "")))
		screen_flash_requested.emit(1.0, true)
		if ph >= 5:
			Achievements.try_unlock_by_key("phase_5")
		if ph >= 10:
			Achievements.try_unlock_by_key("phase_10")
		if ph >= 16:
			Achievements.try_unlock_by_key("phase_16")

func register_click(is_manual: bool = true) -> float:
	var res: Dictionary = do_click(is_manual)
	var g: BigNum = res.get("gain", BigNum.zero())
	return g.to_float() if g != null else 0.0

func do_click(is_manual: bool = true) -> Dictionary:
	var now: float = Time.get_unix_time_from_system()
	clicks += 1
	if is_manual:
		manual_clicks += 1
		if manual_clicks == 1:
			Achievements.try_unlock_by_key("first_click")

	var cap: int = Economy.click_cap_now(self)
	while not click_win.is_empty() and now - click_win[0] > 1.0:
		click_win.pop_front()

	var gain: BigNum = BigNum.from_float(Economy.click_base(self))
	var pct: float = Economy.click_pct(self)
	if pct > 0.0 and click_win.size() < cap:
		click_win.append(now)
		gain = gain.add(get_effective_cps().mul_float(pct))

	var click_mult_total: float = (1.0 + float(perks.get("click_mult", 0.0))) * Mutations.click_mult()
	gain = gain.mul_float(click_mult_total)
	if float(fx.get("eater", 0.0)) > 0.0:
		gain = gain.mul_float(10.0)
	if float(fx.get("greed", 0.0)) > 0.0:
		gain = gain.mul_float(3.0 * Economy.reward_k(self))
	if float(fx.get("agony", 0.0)) > 0.0:
		gain = gain.mul_float(1.0 + 5.66 * Economy.reward_k(self))
	if float(fx.get("agony_debuff", 0.0)) > 0.0:
		gain = gain.mul_float(maxf(0.05, 1.0 - 0.5 * Economy.curse_k(self)))

	var is_crit: bool = false
	var crit_mult: float = 1.0
	if float(fx.get("phantom", 0.0)) > 0.0 and randf() < 0.10:
		is_crit = true
		crit_mult = 250.0
		gain = gain.mul_float(crit_mult)
	else:
		var crit_chance: float = minf(0.75, float(perks.get("crit_chance", 0.0)))
		if crit_chance > 0.0 and randf() < crit_chance:
			is_crit = true
			crit_mult = GameData.CRIT_BASE + float(perks.get("crit_mult_add", 0.0))
			gain = gain.mul_float(crit_mult)

	earn(gain)
	if float(fx.get("phantom", 0.0)) > 0.0 and not is_crit:
		var penalty_rate: float = 0.005 * Economy.curse_k(self)
		coins = coins.mul_float(maxf(0.0, 1.0 - penalty_rate))

	Audio.play_sfx("crit" if is_crit else "click")
	Fox.on_activity()
	state_changed.emit()
	return { "gain": gain, "is_crit": is_crit, "crit_mult": crit_mult }

func amt_for(i: int) -> int:
	if i < 0 or i >= b.size():
		return 1
	if buy_amt == "max":
		return maxi(1, Economy.max_affordable(self, i, b[i], coins))
	return maxi(1, int(buy_amt))

func buy_building(i: int, count: int = -1) -> bool:
	if i < 0 or i >= b.size():
		return false
	var n: int = amt_for(i) if count <= 0 else count
	var cost: BigNum = Economy.b_cost_n_bn(self, i, b[i], n)
	if not coins.gte(cost):
		Audio.play_sfx("error")
		return false
	coins = coins.sub(cost)
	b[i] += n
	_stall_offered = false
	if i == 0 and b[0] >= 1:
		Achievements.try_unlock_by_key("first_piggy")
	if i == 11 and b[11] >= 1:
		Achievements.try_unlock_by_key("singularity")
	Audio.play_sfx("buy")
	Fox.on_activity()
	upgrades_changed.emit()
	state_changed.emit()
	return true

func get_available_upgrades() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var up_red: float = 1.0 - minf(0.6, float(perks.get("up_cost_red", 0.0)))
	for u: Dictionary in GameData.SYSTEM_UPS:
		var k: String = String(u["k"])
		if bool(cu.get(k, false)):
			continue
		var req: String = String(u.get("req", ""))
		if req != "" and not bool(cu.get(req, false)):
			continue
		list.append({
			"type": "sys",
			"key": k,
			"label": String(u["name"]),
			"desc": String(u["desc"]),
			"cost": BigNum.from_float(float(u["cost"]) * up_red)
		})
	for i: int in range(GameData.BUILDINGS.size()):
		for ti: int in range(GameData.UP_THRESHOLDS.size()):
			var th: int = GameData.UP_THRESHOLDS[ti]
			if b[i] >= th and not (th in b_up[i]):
				var tier_name: String = GameData.UP_TIERS[ti] if ti < GameData.UP_TIERS.size() else ("Уровень %d" % (ti + 1))
				list.append({
					"type": "bld",
					"bld_idx": i,
					"th": th,
					"label": "%s — %s (%d шт)" % [String(GameData.BUILDINGS[i]["name"]), tier_name, th],
					"desc": "Доход этого здания ×%.1f" % (2.0 + float(perks.get("up_bonus", 0.0))),
					"cost": BigNum.from_float(Economy.up_cost(self, i, th))
				})
	list.sort_custom(func(a: Dictionary, b_item: Dictionary) -> bool:
		var ca: BigNum = a.get("cost", BigNum.zero())
		var cb: BigNum = b_item.get("cost", BigNum.zero())
		return not ca.gte(cb)
	)
	return list

func buy_upgrade(up: Dictionary) -> bool:
	if float(fx.get("void_lock", 0.0)) > 0.0:
		Audio.play_sfx("error")
		return false
	var cost: BigNum = up.get("cost", null)
	if cost == null or not coins.gte(cost):
		Audio.play_sfx("error")
		return false
	coins = coins.sub(cost)
	if str(up.get("type", "")) == "sys":
		cu[String(up["key"])] = true
	else:
		var idx: int = int(up.get("bld_idx", -1))
		if idx >= 0 and idx < b_up.size():
			var th_val: int = int(up.get("th", 0))
			if not (th_val in b_up[idx]):
				b_up[idx].append(th_val)
	_stall_offered = false
	Audio.play_sfx("buy")
	Fox.on_activity()
	upgrades_changed.emit()
	state_changed.emit()
	return true

func catch_glitch() -> BigNum:
	buff_until = Time.get_unix_time_from_system() + GameData.BUFF_SEC + float(perks.get("glitch_buff_add", 0.0))
	var bonus: BigNum = get_effective_cps().mul_float(5.0 + float(perks.get("glitch_grab", 0.0)))
	earn(bonus)
	Audio.play_sfx("win")
	voice_logged.emit("Переполнение буфера. Ешь.")
	state_changed.emit()
	return bonus

func miss_glitch() -> void:
	var loss_rate: float = 0.15 if float(fx.get("spam", 0.0)) > 0.0 else GameData.GLITCH_LOSS
	loss_rate = maxf(0.0, loss_rate * (1.0 - minf(0.8, float(perks.get("glitch_loss_red", 0.0)))))
	var lost: BigNum = coins.mul_float(loss_rate)
	coins = coins.sub(lost)
	Audio.play_sfx("error")
	voice_logged.emit("Ты не успел. Я забрал своё: −%s" % lost.format_ru())
	screen_flash_requested.emit(0.85, true)
	state_changed.emit()

func apply_deal(deal: Dictionary) -> void:
	var id: String = str(deal.get("id", ""))
	match id:
		"over":
			fx["over"] = 240.0
		"eater":
			fx["eater"] = 120.0
		"sac":
			earn(get_effective_cps().mul_float(900.0))
			for i: int in range(b.size() - 1, -1, -1):
				if b[i] > 0:
					b[i] = maxi(0, b[i] - maxi(1, int(floor(float(b[i]) * 0.2))))
					break
			upgrades_changed.emit()
		"greed":
			fx["greed"] = 360.0
		"spam":
			fx["spam"] = 180.0
			glitch_spawn_requested.emit(5)
		"rollback":
			fx["rollback"] = 180.0
		"phantom":
			fx["phantom"] = 120.0
		"void":
			earn(run_earned.mul_float(0.25))
			fx["void_lock"] = 600.0
		"agony":
			fx["agony"] = 66.0
			fx.erase("agony_debuff")
		_:
			return
	Achievements.try_unlock_by_key("deal_signed")
	voice_logged.emit("Грех принят: %s." % str(deal.get("name", "???")))
	screen_flash_requested.emit(0.9, true)
	state_changed.emit()

func can_reincarnate() -> bool:
	return Economy.can_reincarnate(self)

func reincarnate() -> bool:
	if not can_reincarnate():
		Audio.play_sfx("error")
		return false
	var gained_shards: int = Economy.new_shards(self)
	shards += gained_shards
	reinc += 1
	reset_run_data()
	last_phase = 1
	Mutations.purge()
	Audio.play_sfx("win")
	voice_logged.emit("Реинкарнация №%d. Осколков получено: +%d." % [reinc, gained_shards])
	reincarnated.emit(gained_shards)
	phase_changed.emit(1)
	screen_flash_requested.emit(1.0, true)
	upgrades_changed.emit()
	state_changed.emit()
	save_game()
	return true

func _check_stall() -> void:
	if _stall_offered:
		return
	var c_val: float = get_effective_cps().to_float()
	if c_val <= 0.0 or is_nan(c_val) or is_inf(c_val):
		return
	var cheapest: BigNum = BigNum.new(9.9, 999)
	for i: int in range(GameData.BUILDINGS.size()):
		var c: BigNum = BigNum.from_float(Economy.b_cost(self, i, b[i]))
		if not c.gte(cheapest):
			cheapest = c
	var gap: float = cheapest.sub(coins).to_float()
	if gap > 0.0 and (gap / c_val) > STALL_SECONDS:
		_stall_offered = true
		stall_detected.emit()

func step(dt: float) -> void:
	if is_nan(dt) or is_inf(dt) or dt <= 0.0:
		return
	var tree_node: SceneTree = get_tree()
	if tree_node != null and tree_node.paused:
		return
	dt = minf(dt, MAX_STEP_DT)

	run_sec += dt
	total_sec += dt
	phase_time += dt
	earn(get_effective_cps().mul_float(dt))

	for k: String in fx.keys():
		fx[k] = float(fx[k]) - dt
		if float(fx[k]) <= 0.0:
			fx.erase(k)
			if k == "agony":
				fx["agony_debuff"] = 300.0

	_stall_cd -= dt
	if _stall_cd <= 0.0:
		_stall_cd = 2.0
		_check_stall()

	deal_timer += dt
	if deal_timer >= 900.0:
		deal_timer = 0.0
		deal_requested.emit(DEALS[randi() % DEALS.size()])

	glitch_timer -= dt
	if glitch_timer <= 0.0:
		glitch_timer = randf_range(55.0, 95.0)
		glitch_spawn_requested.emit(1)

	state_changed.emit()

func debug_set_phase(p: int) -> void:
	var target_p: int = clampi(p, 1, GameData.PHASES.size())
	var cur_p: int = Economy.phase_of(self)
	var idx: int = target_p - 1
	var edge: float = float(GameData.PHASES[idx]["edge"])
	var val: BigNum = BigNum.from_float(0.0 if edge == 0.0 else edge * 1.001 + 10.0)
	if target_p < cur_p:
		for i: int in range(b.size()):
			b[i] = 0
		coins = val.copy()
		run_earned = val.copy()
	else:
		run_earned = val.copy()
		if not coins.gte(val):
			coins = val.copy()
		if not life_earned.gte(val):
			life_earned = val.copy()
	last_phase = target_p
	phase_time = 0.0
	var pdata: Dictionary = GameData.PHASES[idx]
	voice_logged.emit(str(pdata.get("log", "")))
	phase_changed.emit(target_p)
	screen_flash_requested.emit(0.8, true)
	upgrades_changed.emit()
	state_changed.emit()

func save_game() -> void:
	var data: Dictionary = {
		"ver": GameData.VERSION,
		"coins": coins.to_dict(),
		"run_earned": run_earned.to_dict(),
		"life_earned": life_earned.to_dict(),
		"max_coins": max_coins.to_dict(),
		"run_sec": run_sec,
		"total_sec": total_sec,
		"phase_time": phase_time,
		"clicks": clicks,
		"manual_clicks": manual_clicks,
		"b": b,
		"b_up": b_up,
		"cu": cu,
		"shards": shards,
		"free_shards": free_shards,
		"reinc": reinc,
		"spent": spent,
		"tree": tree,
		"perks": perks,
		"last_phase": last_phase,
		"mutations": Mutations.active,
		"ach": Achievements.unlocked
	}
	var f: FileAccess = FileAccess.open(GameData.SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameState.save_game: не удалось открыть файл для записи (%s)" % GameData.SAVE_PATH)
		return
	f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(GameData.SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(GameData.SAVE_PATH, FileAccess.READ)
	if f == null:
		push_warning("GameState.load_game: не удалось открыть файл для чтения (%s)" % GameData.SAVE_PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameState.load_game: некорректный файл сохранения, используем значения по умолчанию")
		return

	coins = BigNum.from_dict(parsed.get("coins"))
	run_earned = BigNum.from_dict(parsed.get("run_earned"))
	life_earned = BigNum.from_dict(parsed.get("life_earned"))
	max_coins = BigNum.from_dict(parsed.get("max_coins"))
	run_sec = maxf(0.0, float(parsed.get("run_sec", 0.0)))
	total_sec = maxf(0.0, float(parsed.get("total_sec", 0.0)))
	phase_time = maxf(0.0, float(parsed.get("phase_time", 0.0)))
	clicks = maxi(0, int(parsed.get("clicks", 0)))
	manual_clicks = maxi(0, int(parsed.get("manual_clicks", 0)))
	shards = maxi(0, int(parsed.get("shards", 0)))
	free_shards = maxi(0, int(parsed.get("free_shards", 0)))
	reinc = maxi(0, int(parsed.get("reinc", 0)))
	spent = maxi(0, int(parsed.get("spent", 0)))
	last_phase = clampi(int(parsed.get("last_phase", 1)), 1, GameData.PHASES.size())

	var saved_b: Variant = parsed.get("b", [])
	if saved_b is Array:
		for i: int in range(mini(b.size(), saved_b.size())):
			b[i] = maxi(0, int(saved_b[i]))

	var saved_b_up: Variant = parsed.get("b_up", [])
	if saved_b_up is Array:
		for i: int in range(mini(b_up.size(), saved_b_up.size())):
			if saved_b_up[i] is Array:
				b_up[i] = (saved_b_up[i] as Array).duplicate()

	var saved_cu: Variant = parsed.get("cu", {})
	if saved_cu is Dictionary:
		for k: String in cu.keys():
			cu[k] = bool(saved_cu.get(k, false))

	var saved_tree: Variant = parsed.get("tree", {})
	tree = (saved_tree as Dictionary).duplicate(true) if saved_tree is Dictionary else {}
	var saved_perks: Variant = parsed.get("perks", {})
	perks = (saved_perks as Dictionary).duplicate(true) if saved_perks is Dictionary else {}
	if not tree.is_empty():
		recompute_perks()

	var saved_muts: Variant = parsed.get("mutations", [])
	Mutations.load_active(saved_muts if saved_muts is Array else [])
	var saved_ach: Variant = parsed.get("ach", {})
	Achievements.load_unlocked(saved_ach if saved_ach is Dictionary else {})

static func tree_tier_of_index(idx: int) -> int:
	var acc: int = 0
	for t: int in range(GameData.TIER_COUNTS.size()):
		acc += int(GameData.TIER_COUNTS[t])
		if idx < acc:
			return t
	return GameData.TIER_COUNTS.size() - 1

static func tree_tier_range(tier_idx: int) -> Vector2i:
	var start_idx: int = 0
	for t: int in range(mini(tier_idx, GameData.TIER_COUNTS.size())):
		start_idx += int(GameData.TIER_COUNTS[t])
	var cnt: int = int(GameData.TIER_COUNTS[tier_idx]) if tier_idx >= 0 and tier_idx < GameData.TIER_COUNTS.size() else 0
	return Vector2i(start_idx, start_idx + cnt)

static func tree_node_id(branch_key: String, idx: int) -> String:
	return "%s_%d" % [branch_key, idx]

func is_tree_node_owned(node_id: String) -> bool:
	return bool(tree.get(node_id, false))

func get_tree_node_cost(branch_key: String, idx: int, is_bridge: bool = false) -> int:
	if is_bridge:
		return int(GameData.TIER_COST[0])
	var tier_idx: int = clampi(tree_tier_of_index(idx), 0, GameData.TIER_COST.size() - 1)
	return int(GameData.TIER_COST[tier_idx])

func can_buy_tree_node(branch_key: String, idx: int, is_bridge: bool = false) -> bool:
	var branch_dict: Dictionary = {}
	for br: Dictionary in GameData.TREE_BRANCHES:
		if str(br.get("key", "")) == branch_key:
			branch_dict = br
			break
	if branch_dict.is_empty():
		return false
	var bridge_dict: Dictionary = branch_dict.get("bridge", {})
	var bridge_id: String = str(bridge_dict.get("id", "br_" + branch_key))
	if is_bridge:
		return not is_tree_node_owned(bridge_id)
	var nodes_arr: Array = branch_dict.get("nodes", [])
	if idx < 0 or idx >= nodes_arr.size():
		return false
	var nid: String = tree_node_id(branch_key, idx)
	if is_tree_node_owned(nid):
		return false
	var tier_idx: int = tree_tier_of_index(idx)
	if tier_idx == 0:
		return is_tree_node_owned(bridge_id)
	var prev_rng: Vector2i = tree_tier_range(tier_idx - 1)
	for p_i: int in range(prev_rng.x, prev_rng.y):
		if is_tree_node_owned(tree_node_id(branch_key, p_i)):
			return true
	return false

func buy_tree_node(branch_key: String, idx: int, is_bridge: bool = false) -> bool:
	if not can_buy_tree_node(branch_key, idx, is_bridge):
		Audio.play_sfx("error")
		return false
	var cost: int = get_tree_node_cost(branch_key, idx, is_bridge)
	if Economy.avail_shards(self) < cost:
		Audio.play_sfx("error")
		return false
	var nid: String = ""
	if is_bridge:
		for br: Dictionary in GameData.TREE_BRANCHES:
			if str(br.get("key", "")) == branch_key:
				nid = str((br.get("bridge", {}) as Dictionary).get("id", "br_" + branch_key))
				break
	else:
		nid = tree_node_id(branch_key, idx)
	if nid == "":
		return false
	spent += cost
	tree[nid] = true
	recompute_perks()
	Audio.play_sfx("buy")
	Fox.on_activity()
	upgrades_changed.emit()
	state_changed.emit()
	save_game()
	return true

func has_affordable_tree_node() -> bool:
	var avail: int = Economy.avail_shards(self)
	if avail <= 0:
		return false
	for br: Dictionary in GameData.TREE_BRANCHES:
		var key: String = str(br.get("key", ""))
		if can_buy_tree_node(key, -1, true) and avail >= get_tree_node_cost(key, -1, true):
			return true
		var nodes_arr: Array = br.get("nodes", [])
		for i: int in range(nodes_arr.size()):
			if can_buy_tree_node(key, i, false) and avail >= get_tree_node_cost(key, i, false):
				return true
	return false

func recompute_perks() -> void:
	perks.clear()
	for br: Dictionary in GameData.TREE_BRANCHES:
		var key: String = str(br.get("key", ""))
		var bridge_dict: Dictionary = br.get("bridge", {})
		var bridge_id: String = str(bridge_dict.get("id", "br_" + key))
		if is_tree_node_owned(bridge_id):
			var be: Dictionary = bridge_dict.get("e", {})
			for pk: String in be.keys():
				perks[pk] = float(perks.get(pk, 0.0)) + float(be[pk])
		var nodes_arr: Array = br.get("nodes", [])
		for i: int in range(nodes_arr.size()):
			if is_tree_node_owned(tree_node_id(key, i)):
				var entry: Array = nodes_arr[i]
				if entry.size() >= 2 and entry[1] is Dictionary:
					var eff: Dictionary = entry[1]
					for pk: String in eff.keys():
						perks[pk] = float(perks.get(pk, 0.0)) + float(eff[pk])
