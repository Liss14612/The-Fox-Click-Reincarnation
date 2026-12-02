class_name Economy
extends RefCounted

static func avail_shards(s: Variant) -> int:
	if s == null:
		return 0
	return maxi(0, int(s.shards) + int(s.free_shards) - int(s.spent))

static func curse_k(s: Variant) -> float:
	if s == null:
		return 1.0
	return 1.0 - minf(0.8, float(s.perks.get("curse_red", 0.0)))

static func reward_k(s: Variant) -> float:
	if s == null:
		return 1.0
	return 1.0 + float(s.perks.get("reward_mult", 0.0))

static func growth(s: Variant) -> float:
	if s == null:
		return GameData.BASE_GROWTH
	return maxf(GameData.GROWTH_FLOOR, GameData.BASE_GROWTH - float(s.perks.get("growth_red", 0.0)))

static func buff_mult(s: Variant) -> float:
	if s == null:
		return GameData.BUFF_MULT
	return GameData.BUFF_MULT + float(s.perks.get("glitch_buff_mult_add", 0.0))

static func min_new_shards(s: Variant) -> int:
	if s == null:
		return GameData.MIN_NEW_SHARDS
	var red: int = mini(4, int(floor(float(s.perks.get("min_shard_red", 0.0)))))
	return maxi(1, GameData.MIN_NEW_SHARDS - red)

static func click_cap_now(s: Variant) -> int:
	if s == null:
		return GameData.CLICK_CAP
	return GameData.CLICK_CAP + int(floor(float(s.perks.get("click_cap_add", 0.0))))

static func offline_rate_now(s: Variant) -> float:
	if s == null:
		return GameData.OFFLINE_RATE
	return minf(1.5, GameData.OFFLINE_RATE + float(s.perks.get("offline_add", 0.0)))

static func offline_cap_now(s: Variant) -> float:
	if s == null:
		return GameData.OFFLINE_CAP_H
	return GameData.OFFLINE_CAP_H + float(s.perks.get("offline_cap_add", 0.0))

static func cost_mul(s: Variant) -> float:
	if s == null:
		return 1.0
	var roll: float = 0.65 if float(s.fx.get("rollback", 0.0)) > 0.0 else 1.0
	return roll * (1.0 - minf(0.6, float(s.perks.get("cost_red", 0.0))))

static func b_cost(s: Variant, idx: int, owned: int) -> float:
	if s == null or idx < 0 or idx >= GameData.BUILDINGS.size():
		return 0.0
	var base: float = float(GameData.BUILDINGS[idx]["base"])
	return base * pow(growth(s), float(owned)) * cost_mul(s)

static func b_cost_n(s: Variant, idx: int, owned: int, n: int) -> float:
	if s == null or n <= 0:
		return 0.0
	var g: float = growth(s)
	if absf(g - 1.0) < 1e-9:
		return b_cost(s, idx, owned) * float(n)
	return b_cost(s, idx, owned) * (pow(g, float(n)) - 1.0) / (g - 1.0)

static func b_cost_bn(s: Variant, idx: int, owned: int) -> BigNum:
	if s == null or idx < 0 or idx >= GameData.BUILDINGS.size():
		return BigNum.zero()
	var base: float = float(GameData.BUILDINGS[idx]["base"])
	return BigNum.pow_float(growth(s), float(owned)).mul_float(base * cost_mul(s))

static func b_cost_n_bn(s: Variant, idx: int, owned: int, n: int) -> BigNum:
	if s == null or n <= 0:
		return BigNum.zero()
	var first: BigNum = b_cost_bn(s, idx, owned)
	if n == 1:
		return first
	var g: float = growth(s)
	if absf(g - 1.0) < 1e-9:
		return first.mul_float(float(n))
	var g_pow_n: BigNum = BigNum.pow_float(g, float(n))
	var factor: BigNum = g_pow_n.sub(BigNum.one()).div(BigNum.from_float(g - 1.0))
	return first.mul(factor)

static func max_affordable(s: Variant, idx: int, owned: int, coins_val: Variant) -> int:
	if s == null or idx < 0 or idx >= GameData.BUILDINGS.size() or coins_val == null:
		return 0
	var coins_bn: BigNum
	if coins_val is BigNum:
		coins_bn = coins_val as BigNum
	elif coins_val is float or coins_val is int:
		var cf: float = float(coins_val)
		if is_nan(cf) or is_inf(cf) or cf <= 0.0:
			return 0
		coins_bn = BigNum.from_float(cf)
	else:
		return 0
	if is_nan(coins_bn.mantissa) or is_inf(coins_bn.mantissa) or coins_bn.mantissa <= 0.0 or coins_bn.exponent >= 999999999:
		return 0
	var first_bn: BigNum = b_cost_bn(s, idx, owned)
	if is_nan(first_bn.mantissa) or first_bn.mantissa <= 0.0 or not coins_bn.gte(first_bn):
		return 0
	const MAX_BUY_CAP := 1000000000
	const MAX_REFINE_ITERS := 64
	var g: float = growth(s)
	if absf(g - 1.0) < 1e-9:
		var ratio_bn: BigNum = coins_bn.div(first_bn)
		if ratio_bn.exponent >= 9:
			return MAX_BUY_CAP
		return clampi(int(floor(ratio_bn.to_float())), 0, MAX_BUY_CAP)
	var x_bn: BigNum = coins_bn.mul_float(g - 1.0).div(first_bn)
	var target_bn: BigNum = x_bn.add(BigNum.one())
	var log10_target: float = target_bn.log10_val()
	var log10_g: float = log(g) / log(10.0)
	if is_nan(log10_target) or is_inf(log10_target) or log10_g <= 0.0:
		return 0
	var est_f: float = floor(log10_target / log10_g)
	if is_nan(est_f) or est_f < 0.0:
		return 0
	var n: int = clampi(int(minf(est_f, float(MAX_BUY_CAP))), 0, MAX_BUY_CAP)
	var iters: int = 0
	while n > 0 and iters < MAX_REFINE_ITERS and not coins_bn.gte(b_cost_n_bn(s, idx, owned, n)):
		n -= 1
		iters += 1
	iters = 0
	while n < MAX_BUY_CAP and iters < MAX_REFINE_ITERS and coins_bn.gte(b_cost_n_bn(s, idx, owned, n + 1)):
		n += 1
		iters += 1
	return maxi(0, n)

static func up_cost(s: Variant, idx: int, th: int) -> float:
	if s == null or idx < 0 or idx >= GameData.BUILDINGS.size():
		return 0.0
	var base: float = float(GameData.BUILDINGS[idx]["base"])
	var red: float = 1.0 - minf(0.6, float(s.perks.get("up_cost_red", 0.0)))
	return base * 10.0 * (float(th) / 5.0) * red

static func overdrive_stacks(owned: int) -> int:
	return maxi(0, int(floor((float(owned) - float(GameData.OVERDRIVE_START)) / float(GameData.OVERDRIVE_STEP))))

static func b_mult(s: Variant, idx: int) -> float:
	if s == null:
		return 1.0
	var up_bonus: float = float(s.perks.get("up_bonus", 0.0))
	var ups_arr: Array = s.b_up[idx] as Array if idx >= 0 and idx < s.b_up.size() and s.b_up[idx] is Array else []
	var ups_cnt: int = ups_arr.size()
	var base_up: float = pow(2.0 + up_bonus, float(ups_cnt))
	var od: float = pow(GameData.OVERDRIVE_MULT, float(overdrive_stacks(int(s.b[idx]))))
	return base_up * od

static func core_active_slots(s: Variant) -> int:
	if s == null:
		return 0
	var cnt: int = 0
	for v in s.b:
		if int(v) > 0:
			cnt += 1
	return cnt

static func core_total_buildings(s: Variant) -> int:
	if s == null:
		return 0
	var total: int = 0
	for v in s.b:
		total += int(v)
	return total

static func arch_synergy_mult(s: Variant) -> float:
	return 1.0 + float(core_total_buildings(s)) * GameData.ARCH_SYNERGY_PER_BLD

static func shard_mult(s: Variant) -> float:
	if s == null:
		return 1.0
	var total_shards: float = float(int(s.shards) + int(s.free_shards))
	var bonus_per: float = GameData.SHARD_BONUS + float(s.perks.get("shard_bonus_add", 0.0))
	return 1.0 + bonus_per * total_shards

static func sync_mult(s: Variant) -> float:
	if s == null:
		return 1.0
	return GameData.SYNC_MULT if bool(s.cu.get("sync", false)) else 1.0

static func deal_mult(s: Variant) -> float:
	if s == null:
		return 1.0
	var f: Dictionary = s.fx
	if float(f.get("rollback", 0.0)) > 0.0:
		return 0.0
	var rk: float = reward_k(s)
	var ck: float = curse_k(s)
	var m: float = 1.0
	if float(f.get("over", 0.0)) > 0.0:
		m *= 1.0 + 3.0 * rk
	if float(f.get("greed", 0.0)) > 0.0:
		m *= 1.0 + 2.0 * rk
	if float(f.get("agony", 0.0)) > 0.0:
		m *= 1.0 + 5.66 * rk
	if float(f.get("agony_debuff", 0.0)) > 0.0:
		m *= maxf(0.05, 1.0 - 0.5 * ck)
	return m

static func perk_mult(s: Variant) -> float:
	if s == null:
		return 1.0
	var tb: int = core_total_buildings(s)
	var types: int = core_active_slots(s)
	var inc_add: float = float(s.perks.get("inc_add", 0.0))
	var per_100: float = float(s.perks.get("per_bld_100", 0.0))
	var div_b: float = float(s.perks.get("diversity", 0.0))
	var per_reinc: float = float(s.perks.get("per_reinc", 0.0))

	return arch_synergy_mult(s) \
		* (1.0 + inc_add) \
		* (1.0 + per_100 * float(tb) / 100.0) \
		* (1.0 + div_b * float(types)) \
		* (1.0 + per_reinc * float(s.reinc))

static func global_mult(s: Variant) -> float:
	if s == null:
		return 1.0
	return shard_mult(s) * sync_mult(s) * deal_mult(s) * perk_mult(s) * Mutations.building_mult()

static func base_cps(s: Variant) -> float:
	if s == null:
		return 0.0
	var total: float = 0.0
	for i: int in range(GameData.BUILDINGS.size()):
		var owned: int = int(s.b[i])
		var cps_base: float = float(GameData.BUILDINGS[i]["cps"])
		total += float(owned) * cps_base * b_mult(s, i)
	return total

static func cps(s: Variant, buff_active: bool = false) -> float:
	if s == null:
		return 0.0
	return base_cps(s) * global_mult(s) * (buff_mult(s) if buff_active else 1.0)

static func click_pct(s: Variant) -> float:
	if s == null:
		return 0.0
	var base_pct: float = 0.05 if bool(s.cu.get("rag", false)) else (0.01 if bool(s.cu.get("code", false)) else 0.0)
	return base_pct + float(s.perks.get("click_pct_add", 0.0))

static func click_base(s: Variant) -> float:
	if s == null:
		return 1.0
	var val: float = 1.0
	if bool(s.cu.get("claws", false)):
		val += 1.0
	if bool(s.cu.get("fang", false)):
		val += 4.0
	return val + float(s.perks.get("click_flat", 0.0))

static func phase_of(s: Variant) -> int:
	if s == null:
		return 1
	var p: int = 1
	var run_f: float = s.run_earned.to_float() if s.run_earned != null else 0.0
	for k: int in range(1, GameData.PHASES.size()):
		var edge: float = float(GameData.PHASES[k]["edge"])
		if run_f >= edge:
			p = k + 1
		else:
			break
	return p

static func tier_of(phase: int) -> int:
	return clampi(ceili(float(phase) / 4.0), 1, 4)

static func new_shards(s: Variant) -> int:
	if s == null:
		return 0
	var gain_mult: float = 1.0 + float(s.perks.get("shard_gain", 0.0))
	var life_bn: BigNum = s.life_earned
	if life_bn == null or life_bn.mantissa <= 0.0:
		return 0
	var life_f: float = life_bn.to_float()
	var total_possible: int = 0
	if is_inf(life_f) or life_bn.exponent > 290:
		var log10_val: float = (life_bn.log10_val() - log(GameData.SHARD_DIV) / log(10.0)) / 3.0
		var est_f: float = pow(10.0, minf(log10_val, 8.9)) * gain_mult
		total_possible = clampi(int(floor(est_f)), 0, 1000000000)
	else:
		total_possible = int(floor(pow(life_f / GameData.SHARD_DIV, 1.0 / 3.0) * gain_mult + 1e-9))
	return maxi(0, total_possible - int(s.shards))

static func can_reincarnate(s: Variant) -> bool:
	if s == null:
		return false
	if float(s.fx.get("void_lock", 0.0)) > 0.0:
		return false
	return new_shards(s) >= min_new_shards(s)
