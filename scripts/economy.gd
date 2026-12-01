class_name Economy
extends RefCounted

static func avail_shards(s: Node) -> int:
	return maxi(0, int(s.shards) + int(s.free_shards) - int(s.spent))

static func curse_k(s: Node) -> float:
	return 1.0 - minf(0.8, float(s.perks.get("curse_red", 0.0)))

static func reward_k(s: Node) -> float:
	return 1.0 + float(s.perks.get("reward_mult", 0.0))

static func growth(s: Node) -> float:
	return maxf(GameData.GROWTH_FLOOR, GameData.BASE_GROWTH - float(s.perks.get("growth_red", 0.0)))

static func buff_mult(s: Node) -> float:
	return GameData.BUFF_MULT + float(s.perks.get("glitch_buff_mult_add", 0.0))

static func min_new_shards(s: Node) -> int:
	var red: int = mini(4, int(floor(float(s.perks.get("min_shard_red", 0.0)))))
	return maxi(1, GameData.MIN_NEW_SHARDS - red)

static func click_cap_now(s: Node) -> int:
	return GameData.CLICK_CAP + int(floor(float(s.perks.get("click_cap_add", 0.0))))

static func offline_rate_now(s: Node) -> float:
	return minf(1.5, 0.5 + float(s.perks.get("offline_add", 0.0)))

static func offline_cap_now(s: Node) -> float:
	return 8.0 + float(s.perks.get("offline_cap_add", 0.0))

static func cost_mul(s: Node) -> float:
	var roll: float = 0.65 if float(s.fx.get("rollback", 0.0)) > 0.0 else 1.0
	return roll * (1.0 - minf(0.6, float(s.perks.get("cost_red", 0.0))))

static func b_cost(s: Node, idx: int, owned: int) -> float:
	var base: float = float(GameData.BUILDINGS[idx]["base"])
	return base * pow(growth(s), float(owned)) * cost_mul(s)

static func b_cost_n(s: Node, idx: int, owned: int, n: int) -> float:
	if n <= 0:
		return 0.0
	var g: float = growth(s)
	if absf(g - 1.0) < 1e-9:
		return b_cost(s, idx, owned) * float(n)
	return b_cost(s, idx, owned) * (pow(g, float(n)) - 1.0) / (g - 1.0)

static func max_affordable(s: Node, idx: int, owned: int, coins_val: float) -> int:
	var first: float = b_cost(s, idx, owned)
	if coins_val < first or first <= 0.0:
		return 0
	var g: float = growth(s)
	var n: int = int(floor(log(coins_val * (g - 1.0) / first + 1.0) / log(g)))
	while n > 0 and b_cost_n(s, idx, owned, n) > coins_val:
		n -= 1
	while b_cost_n(s, idx, owned, n + 1) <= coins_val:
		n += 1
	return maxi(0, n)

static func up_cost(s: Node, idx: int, th: int) -> float:
	var base: float = float(GameData.BUILDINGS[idx]["base"])
	var red: float = 1.0 - minf(0.6, float(s.perks.get("up_cost_red", 0.0)))
	return base * 10.0 * (float(th) / 5.0) * red

static func overdrive_stacks(owned: int) -> int:
	return maxi(0, int((float(owned) - float(GameData.OVERDRIVE_START)) / float(GameData.OVERDRIVE_STEP)))

static func b_mult(s: Node, idx: int) -> float:
	var up_bonus: float = float(s.perks.get("up_bonus", 0.0))
	var ups_cnt: int = (s.b_up[idx] as Array).size()
	var base_up: float = pow(2.0 + up_bonus, float(ups_cnt))
	var od: float = pow(GameData.OVERDRIVE_MULT, float(overdrive_stacks(int(s.b[idx]))))
	return base_up * od

static func core_active_slots(s: Node) -> int:
	var cnt: int = 0
	for v in s.b:
		if int(v) > 0:
			cnt += 1
	return cnt

static func core_total_buildings(s: Node) -> int:
	var total: int = 0
	for v in s.b:
		total += int(v)
	return total

static func arch_synergy_mult(s: Node) -> float:
	return 1.0 + float(core_total_buildings(s)) * GameData.ARCH_SYNERGY_PER_BLD

static func shard_mult(s: Node) -> float:
	var total_shards: float = float(int(s.shards) + int(s.free_shards))
	var bonus_per: float = GameData.SHARD_BONUS + float(s.perks.get("shard_bonus_add", 0.0))
	return 1.0 + bonus_per * total_shards

static func sync_mult(s: Node) -> float:
	return GameData.SYNC_MULT if bool(s.cu.get("sync", false)) else 1.0

static func deal_mult(s: Node) -> float:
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
		m *= 1.0 - 0.5 * ck
	return m

static func perk_mult(s: Node) -> float:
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

static func global_mult(s: Node) -> float:
	return shard_mult(s) * sync_mult(s) * deal_mult(s) * perk_mult(s)

static func base_cps(s: Node) -> float:
	var total: float = 0.0
	for i in range(GameData.BUILDINGS.size()):
		var owned: int = int(s.b[i])
		var cps_base: float = float(GameData.BUILDINGS[i]["cps"])
		total += float(owned) * cps_base * b_mult(s, i)
	return total

static func cps(s: Node, buff_active: bool = false) -> float:
	return base_cps(s) * global_mult(s) * (buff_mult(s) if buff_active else 1.0)

static func click_pct(s: Node) -> float:
	var base_pct: float = 0.05 if bool(s.cu.get("rag", false)) else (0.01 if bool(s.cu.get("code", false)) else 0.0)
	return base_pct + float(s.perks.get("click_pct_add", 0.0))

static func click_base(s: Node) -> float:
	var val: float = 1.0
	if bool(s.cu.get("claws", false)):
		val += 1.0
	if bool(s.cu.get("fang", false)):
		val += 4.0
	return val + float(s.perks.get("click_flat", 0.0))

static func phase_of(s: Node) -> int:
	var p: int = 1
	for k in range(1, GameData.PHASES.size()):
		var edge: float = float(GameData.PHASES[k]["edge"])
		if s.run_earned.to_float() >= edge:
			p = k + 1
		else:
			break
	return p

static func tier_of(phase: int) -> int:
	return clampi(ceili(float(phase) / 4.0), 1, 4)

static func new_shards(s: Node) -> int:
	var life_f: float = maxf(0.0, s.life_earned.to_float())
	var gain_mult: float = 1.0 + float(s.perks.get("shard_gain", 0.0))
	var total_possible: int = int(floor(pow(life_f / GameData.SHARD_DIV, 1.0 / 3.0) * gain_mult + 1e-9))
	return maxi(0, total_possible - int(s.shards))

static func can_reincarnate(s: Node) -> bool:
	if float(s.fx.get("void_lock", 0.0)) > 0.0:
		return false
	return new_shards(s) >= min_new_shards(s)

static func format_num(val: float) -> String:
	if is_inf(val):
		return "∞"
	if val < 1000.0:
		if val < 10.0:
			return str(snappedf(val, 0.01))
		if val < 100.0:
			return str(snappedf(val, 0.1))
		return str(int(floor(val)))
	var suffixes: Array[String] = ["", "тыс", "млн", "млрд", "трлн", "квдрлн", "квинтлн", "секстлн", "септлн", "октлн", "нонлн", "децлн"]
	var idx: int = int(floor(log(val) / log(1000.0)))
	if idx >= suffixes.size():
		return "%.2e" % val
	var scaled: float = val / pow(1000.0, float(idx))
	var fmt_val: String = "%.2f" % scaled if scaled < 10.0 else ("%.1f" % scaled if scaled < 100.0 else "%.0f" % scaled)
	return "%s %s" % [fmt_val, suffixes[idx]]
