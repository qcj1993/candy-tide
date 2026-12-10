extends RefCounted
# AI 队友（暗潮守家式）：清路兵、集火 BOSS、残血回基地、波间自动消费糖果升级。


var h  # Hero
var next_think := 0.1
var goal := "hold"
var tx := 0.0
var ty := 0.0
var buy_t := 3.0
var skill_order := ["r", "e", "w", "q"]


func reset() -> void:
	goal = "hold"
	next_think = 0.0
	buy_t = randf_range(1.0, 4.0)


func _difficulty() -> Dictionary:
	var d: float = Game.diff
	return {
		"react": 0.85 - d * 0.25,
		"use": 0.5 + d * 0.24,
	}


func hostiles() -> Array:
	var out: Array = []
	for c in Game.creeps:
		if not c.dead and not c.neutral:
			out.append(c)
	if Game.roshan != null and is_instance_valid(Game.roshan) and not Game.roshan.dead:
		out.append(Game.roshan)
	return out


func think(dt: float) -> void:
	if h.dead:
		return
	next_think -= dt
	if next_think > 0:
		_steer(dt)
		return
	var D := _difficulty()
	next_think = D.react * (0.7 + randf() * 0.6)
	_auto_buy()
	_decide()
	_steer(dt)


# 波间用随身糖果给自己买升级（简单贪心：按角色偏好轮转档位）
func _auto_buy() -> void:
	buy_t -= next_think
	if buy_t > 0 or Game.phase != "inter":
		return
	buy_t = randf_range(2.0, 4.0)
	var prefs: Array
	match h.role:
		"前排", "机动":
			prefs = ["hp", "dmg", "tower", "aspd", "spd", "skill"]
		"辅助", "控制":
			prefs = ["tower", "skill", "hp", "rng", "aspd", "dmg"]
		_:
			prefs = ["dmg", "aspd", "skill", "tower", "hp", "rng"]
	for uid in prefs:
		var list := Config.UPGRADES.filter(func(u): return u.id == uid)
		if list.is_empty():
			continue
		var udef: Dictionary = list[0]
		var lv: int = h.up(uid)
		if lv >= udef.costs.size():
			continue
		var cost: int = udef.costs[lv]
		if h.candy >= cost:
			h.candy -= cost
			h.upg[uid] = lv + 1
			if uid == "hp":
				h.hp += 140.0
			return


func _decide() -> void:
	var hp_r: float = h.hp / h.max_hp_now()
	var base: Vector2 = Config.team(0).base
	var foe = _nearest_hostile(1e9)
	var fd := 1e18 if foe == null else U.dist(h, foe)

	# 1) 濒死撤退回基地
	var can_fight := 0.25 if h.role == "前排" else 0.42
	if hp_r < can_fight:
		goal = "back"
		return
	# 2) BOSS 优先：存在 BOSS 且不太远 → 集火
	var r = Game.roshan
	if r != null and is_instance_valid(r) and not r.dead:
		var dr := U.dist(h, r)
		if r.target == h and dr > 500 and h.role == "机动":
			goal = "kite"   # 被点名且是机动位：拉扯
		elif dr < 900 and hp_r > 0.55:
			goal = "boss"
			return
	# 3) 交战：附近有敌兵
	if foe != null and fd < 620:
		goal = "fight"
		tx = foe.position.x
		ty = foe.position.y
		return
	# 4) 拦截：站到威胁与基地之间（最靠前敌兵）
	var adv = _most_advanced()
	if adv != null:
		goal = "intercept"
		var to_base: Vector2 = (base - adv.position).normalized()
		tx = adv.position.x + to_base.x * 260.0
		ty = adv.position.y + to_base.y * 260.0
		return
	# 5) 波间/无威胁：捡糖、打野、回位
	var cand = _nearest_candy(800)
	if cand != null:
		goal = "candy"
		tx = cand.pos.x
		ty = cand.pos.y
		return
	var camp_u = _nearest_neutral(1100)
	if camp_u != null and hp_r > 0.7:
		goal = "farm"
		tx = camp_u.position.x
		ty = camp_u.position.y
		return
	goal = "hold"
	tx = base.x - 160.0
	ty = base.y


func _most_advanced():
	# 离基地最近的敌兵 = 推进最深
	var best = null
	var bd := 1e18
	var base: Vector2 = Config.team(0).base
	for c in Game.creeps:
		if c.dead or c.neutral:
			continue
		var d := U.d2(c.position.x, c.position.y, base.x, base.y)
		if d < bd:
			bd = d
			best = c
	return best


func _steer(dt: float) -> void:
	var D := _difficulty()
	var tpos := Vector2(tx, ty)
	var stop_dist := 0.0
	var atk = null

	match goal:
		"fight":
			atk = _nearest_hostile(h.atk_range + 140)
			var e = _nearest_hostile(1e9)
			if e != null:
				tpos = e.position
				stop_dist = h.atk_range * (0.82 if h.atk_range > 200 else 0.7)
			_try_skills(e, D)
		"farm":
			# 打野：普攻/技能都要能打到野怪（之前只认敌兵，打野光站着不动）
			atk = _nearest_attackable(h.atk_range)
			if atk != null:
				tpos = atk.position
				stop_dist = atk.radius + h.atk_range * 0.8
				_try_skills(atk, D)
			else:
				tpos = Vector2(tx, ty)
		"boss":
			var r = Game.roshan
			if r != null and is_instance_valid(r) and not r.dead:
				atk = r
				tpos = r.position
				stop_dist = r.radius + h.atk_range * 0.85
				_try_skills(r, D)
			else:
				goal = "hold"
		"kite":
			var r2 = Game.roshan
			if r2 != null and is_instance_valid(r2) and not r2.dead:
				# 绕着基地外侧拉扯 BOSS 点名
				var away: Vector2 = (h.position - r2.position).normalized()
				tpos = h.position + away * 300.0
				atk = _nearest_hostile(h.atk_range)
				if atk != null:
					_try_skills(atk, D)
			else:
				goal = "hold"
		"intercept":
			atk = _nearest_hostile(h.atk_range + 60)
			if atk != null:
				tpos = atk.position
				stop_dist = atk.radius + h.atk_range * 0.8
				_try_skills(atk, D)
		"back":
			var b: Vector2 = Config.team(0).base
			tpos = b
			if h.position.distance_to(b) < 260.0:
				h.hp = minf(h.max_hp_now(), h.hp + h.max_hp_now() * 0.14 * dt)
				h.mana = minf(h.mana_base, h.mana + h.mana_base * 0.22 * dt)
				if h.hp > h.max_hp_now() * 0.9:
					goal = "hold"
		"candy":
			pass
		_:  # hold
			var e2 = _nearest_hostile(h.atk_range)
			if e2 != null:
				atk = e2
				tpos = e2.position
				stop_dist = e2.radius + h.atk_range * 0.8
				_try_skills(e2, D)

	if atk != null and not atk.dead and U.dist(h, atk) <= h.atk_range + atk.radius:
		Game.basic_attack(h, atk)

	var arrived: bool = h.position.distance_to(tpos) < (stop_dist if stop_dist > 0 else 30)
	if not arrived and h.buff.stun <= 0:
		var sp: float = h.spd() * (1.04 if goal == "back" or goal == "kite" else 1.0)
		U.move_toward_pos(h, tpos, dt, sp)
		U.resolve_walls(h)
		h.face = 1.0 if tpos.x >= h.position.x else -1.0


func _try_skills(tgt, D: Dictionary) -> void:
	if tgt == null or (tgt is Object and not is_instance_valid(tgt)) or tgt.dead:
		return
	var d := U.dist(h, tgt)
	for k in skill_order:
		var s: Dictionary = h.def.get(k, {})
		if s.is_empty():
			continue
		if h.cd[k] > 0 or h.mana < s.mana or h.buff.silence > 0 or h.buff.stun > 0:
			continue
		# 小技能有反应概率门槛（模拟走神），大招好了就用（人类玩家也这么干）
		if k != "r" and randf() > D.use:
			continue
		var ok := false
		var cast_pos: Vector2 = tgt.position
		match s.type:
			"blink":
				ok = d > h.atk_range * 0.9 and d < s.dist * 0.95 and h.hp / h.max_hp_now() > 0.4
			"shot":
				ok = d < s.range * 0.9 and d > 160
				# 预判敌兵行进方向
				if tgt is Creep and not tgt.neutral:
					var lane: Array = Config.LANES[tgt.lane]
					if tgt.wp < lane.size():
						var mv: Vector2 = (lane[tgt.wp] - tgt.position).normalized()
						cast_pos = tgt.position + mv * minf(160.0, d * 0.25)
			"strike", "bash":
				ok = d < s.range * 0.92
			"aoe":
				var c := _densest_near(tgt, s.radius)
				ok = U.dist(h, c) <= s.radius + h.atk_range and _hostiles_near(c, s.radius) >= (2 if k == "r" else 1)
				cast_pos = c
			"silence":
				var c2 := _densest_near(tgt, s.radius)
				ok = _hostiles_near(c2, s.radius) >= 2
				cast_pos = c2
			"heal":
				var hurt = _most_hurt_ally()
				ok = hurt != null and (k == "r" or _allies_hurt() >= 1)
				if hurt != null:
					cast_pos = hurt.position
			"slow":
				var c3 := _densest_near(tgt, s.radius)
				ok = _hostiles_near(c3, s.radius) >= (2 if k == "r" else 1)
				cast_pos = c3
			"shield":
				ok = h.hp / h.max_hp_now() < 0.62 or (tgt is Object and tgt is Roshan and d < 400)
				cast_pos = h.position
			"invis":
				ok = h.hp / h.max_hp_now() > 0.5 and d < 620 and d > 200
				cast_pos = h.position
			"magnet":
				var n := 0
				for c4 in Game.candies:
					if U.d2(c4.pos.x, c4.pos.y, h.position.x, h.position.y) < pow(s.radius, 2):
						n += 1
				ok = n >= 3
				cast_pos = h.position
			"haste":
				ok = d < 620 or h.hp / h.max_hp_now() < 0.5
				cast_pos = h.position
		if ok:
			Skills.cast_skill(h, k, cast_pos)
			return


func _densest_near(tgt, r: float) -> Vector2:
	# 以敌兵为圆心找最密集点（AI 群伤技能不空放）
	var best: Vector2 = tgt.position
	var best_n := 1
	for e in hostiles():
		if U.dist(e, tgt) > r * 2.2:
			continue
		var n := 0
		for e2 in hostiles():
			if U.d2(e2.position.x, e2.position.y, e.position.x, e.position.y) < r * r:
				n += 1
		if n > best_n:
			best_n = n
			best = e.position
	return best


func _most_hurt_ally():
	var best = null
	var br := 2.0
	for a in Game.heroes:
		if a.team != h.team or a.dead:
			continue
		var r: float = a.hp / maxf(a.max_hp_now(), 1.0)
		if r < br:
			br = r
			best = a
	return best if br < 0.8 else null


func _hostiles_near(tgt, r: float) -> int:
	# tgt 可能是单位对象，也可能是 _densest_near 返回的裸 Vector2
	var tp: Vector2 = tgt if tgt is Vector2 else tgt.position
	var n := 0
	for e in hostiles():
		if U.d2(e.position.x, e.position.y, tp.x, tp.y) < r * r:
			n += 1
	return n


func _allies_hurt() -> int:
	return Game.heroes.filter(func(a): return a.team == h.team and not a.dead and a.hp < a.max_hp_now() * 0.7).size()


func _nearest_hostile(r: float):
	var best = null
	var bd := r * r
	for e in hostiles():
		if not e.is_targetable(h.team):
			continue
		var d := U.d2(h.position.x, h.position.y, e.position.x, e.position.y)
		if d < bd:
			bd = d
			best = e
	return best


func _nearest_attackable(r: float):
	# 打野用：敌兵+野怪都能当普攻目标（hostiles 不含野怪，farm 光站着不动）
	var best = null
	var bd := r * r
	for e in Game.creeps:
		if e.dead or not is_instance_valid(e) or e.team == h.team:
			continue
		var d := U.d2(h.position.x, h.position.y, e.position.x, e.position.y)
		if d < bd:
			bd = d
			best = e
	return best


func _nearest_candy(r: float):
	var best = null
	var bd := r * r
	for c in Game.candies:
		var d := U.d2(h.position.x, h.position.y, c.pos.x, c.pos.y)
		if d < bd:
			bd = d
			best = c
	return best


func _nearest_neutral(r: float):
	var best = null
	var bd := r * r
	for cp in Game.camps:
		if not cp.alive:
			continue
		for u in cp.units:
			if u.dead:
				continue
			var d := U.d2(h.position.x, h.position.y, u.position.x, u.position.y)
			if d < bd:
				bd = d
				best = u
	return best
