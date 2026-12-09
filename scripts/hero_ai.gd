extends RefCounted
# 英雄 AI（移植自 ai.js HeroAI）

var h  # Hero
var next_think := 0.1
var goal := "farm"
var tx := 0.0
var ty := 0.0
var repurchase := 20.0
var skill_order := ["r", "e", "w", "q"]


func reset() -> void:
	goal = "farm"
	next_think = 0.0


func _difficulty() -> Dictionary:
	var d: float = Game.diff
	return {
		"react": 0.85 - d * 0.25,
		"use": 0.5 + d * 0.24,
	}


func enemies() -> Array:
	return Game.heroes.filter(func(e): return e.team != h.team and not e.dead and e.is_targetable(h.team))


func allies() -> Array:
	return Game.heroes.filter(func(e): return e.team == h.team and not e.dead)


func think(dt: float) -> void:
	if h.dead:
		return
	next_think -= dt
	if next_think > 0:
		_steer(dt)
		return
	var D := _difficulty()
	next_think = D.react * (0.7 + randf() * 0.6)
	_decide()
	_steer(dt)


func _decide() -> void:
	var D := _difficulty()
	var hp_r: float = h.hp / h.max_hp_now()
	var foes := enemies()
	var foe = null
	var fd := 9e18
	for f in foes:
		var d := U.dist(h, f)
		if d < fd:
			fd = d
			foe = f
	var r = Game.roshan

	# 商店
	repurchase -= next_think
	if h.gold > 300 and U.dist(h, Config.team(h.team).base) < 260:
		_shop()

	# 1) 被肉山点名
	if r != null and is_instance_valid(r) and r.target == h and not h.dead:
		if h.candy >= r.demand - r.feed:
			goal = "feed"
			return
		if h.candy > 0:
			var mates := allies().filter(func(a): return a != h and a.candy > h.candy)
			mates.sort_custom(func(a, b): return U.dist(h, a) < U.dist(h, b))
			if not mates.is_empty():
				goal = "hand"
				tx = mates[0].position.x
				ty = mates[0].position.y
				return
		goal = "fleeRosh"
		return
	# 2) 队友被点名 → 接班
	if r != null and is_instance_valid(r) and r.target != null and r.target.team == h.team and r.target != h and not r.enraged:
		if (h.role == "前排" or h.role == "辅助") and h.candy == 0 and U.dist(h, r) < 900 and hp_r > 0.6:
			goal = "tank"
			tx = r.position.x
			ty = r.position.y
			return
	# 3) 濒死撤退
	var can_fight := 0.28 if h.role == "前排" else 0.42
	if hp_r < can_fight and fd < 520:
		goal = "back"
		return
	# 4) 糖井目标
	var well = _target_well()
	# 5) 团战
	var strong := foes.filter(func(f): return U.dist(h, f) < 460)
	var mine := allies().filter(func(a): return U.dist(h, a) < 520)
	if foe != null and fd < 420 and (mine.size() >= strong.size() or hp_r > 0.85) and h.role != "机动":
		goal = "fight"
		tx = foe.position.x
		ty = foe.position.y
		return
	# 6) 运糖
	if h.candy >= (3 if h.role == "机动" else 5):
		goal = "deposit"
		return
	# 7) 打肉山
	if r != null and is_instance_valid(r) and not r.enraged and h.role != "机动" and U.dist(h, r) < 620 and hp_r > 0.65:
		goal = "rosh"
		return
	# 8) 推糖井
	if well != null and hp_r > 0.6:
		goal = "siege"
		tx = well.position.x
		ty = well.position.y
		return
	# 9) 捡糖
	var cand = _nearest_candy(900)
	if cand != null:
		goal = "candy"
		tx = cand.pos.x
		ty = cand.pos.y
		return
	# 10) 追残血
	var weak := foes.filter(func(f): return f.hp / f.max_hp_now() < 0.4 and U.dist(h, f) < 620 and f.candy > 0)
	if not weak.is_empty() and (h.role == "爆发" or h.role == "团战"):
		goal = "fight"
		tx = weak[0].position.x
		ty = weak[0].position.y
		return
	# 11) 打架
	if foe != null and fd < 520 and randf() < D.use + 0.25:
		goal = "fight"
		tx = foe.position.x
		ty = foe.position.y
		return
	# 12) 补刀
	goal = "farm"
	var tgt = _nearest_farmable(1400)
	if tgt != null:
		tx = tgt.position.x
		ty = tgt.position.y


func _target_well():
	var list := Game.buildings.filter(func(b): return not b.is_vat and b.team != h.team and not b.dead)
	var vats := Game.buildings.filter(func(b): return b.is_vat and b.team != h.team and not b.dead)
	var pool := vats if list.is_empty() else list
	if pool.is_empty():
		return null
	pool.sort_custom(func(a, b): return U.dist(h, a) < U.dist(h, b))
	return pool[0]


func _steer(dt: float) -> void:
	var D := _difficulty()
	var tpos := Vector2(tx, ty)
	var stop_dist := 0.0
	var atk = null

	match goal:
		"fight":
			atk = _nearest_enemy(h.atk_range + 120)
			var e = _nearest_enemy(1e9)
			if e != null:
				tpos = e.position
				stop_dist = h.atk_range * (0.82 if h.atk_range > 200 else 0.7)
				if h.hp / h.max_hp_now() < 0.35 and e.hp / e.max_hp_now() > 0.5:
					tpos = h.position * 2 - e.position
			_try_skills(e, D)
		"siege":
			var blist := Game.buildings.filter(func(x): return x.team != h.team and not x.dead)
			if not blist.is_empty():
				blist.sort_custom(func(a, b): return U.dist(h, a) < U.dist(h, b))
				var b = blist[0]
				atk = b
				tpos = b.position
				stop_dist = b.radius + h.atk_range * 0.85
			_try_skills(atk, D)
		"rosh":
			var r = Game.roshan
			if r != null and is_instance_valid(r):
				atk = r
				tpos = r.position
				stop_dist = r.radius + h.atk_range * 0.85
				_try_skills(r, D)
			else:
				goal = "farm"
		"feed":
			var r = Game.roshan
			if r != null and is_instance_valid(r):
				if U.dist(h, r) < 190:
					Game.feed_rosh(h)
					return
				tpos = r.position
			else:
				goal = "farm"
		"hand":
			if h.position.distance_to(Vector2(tx, ty)) < 120:
				Game.transfer_candy(h, Vector2(tx, ty))
				goal = "back"
				return
		"tank":
			var r = Game.roshan
			if r != null and is_instance_valid(r):
				if U.dist(h, r) < 170:
					Game.feed_rosh(h)
					return
				tpos = r.position
			else:
				goal = "farm"
		"fleeRosh":
			var b: Vector2 = Config.team(h.team).base
			tpos = b
			var vats := Game.buildings.filter(func(x): return x.is_vat and x.team == h.team and not x.dead)
			if not vats.is_empty() and U.dist(h, vats[0]) < Config.DEPOSIT_RADIUS + vats[0].radius:
				Game.deposit(h)
		"back":
			var b: Vector2 = Config.team(h.team).base
			tpos = b
			if h.position.distance_to(b) < 240:
				h.hp = minf(h.max_hp_now(), h.hp + h.max_hp_now() * 0.12 * dt)
				h.mana = minf(h.mana_base, h.mana + h.mana_base * 0.2 * dt)
				if h.hp > h.max_hp_now() * 0.92:
					goal = "farm"
		"deposit":
			var vats := Game.buildings.filter(func(x): return x.is_vat and x.team == h.team and not x.dead)
			if not vats.is_empty():
				tpos = vats[0].position
				if U.dist(h, vats[0]) < Config.DEPOSIT_RADIUS + vats[0].radius:
					Game.deposit(h)
					goal = "farm"
			else:
				goal = "farm"
		"candy":
			pass
		_:
			var t = _nearest_farmable(1500)
			if t != null:
				tpos = t.position
			var near = _nearest_enemy(h.atk_range)
			if near != null:
				atk = near
			if atk == null:
				atk = _nearest_farmable(h.atk_range)
			if atk != null:
				tpos = atk.position
				stop_dist = atk.radius + h.atk_range * 0.8
				_try_skills(atk, D)

	if atk != null and not atk.dead and U.dist(h, atk) <= h.atk_range + atk.radius:
		Game.basic_attack(h, atk)

	var arrived: bool = h.position.distance_to(tpos) < (stop_dist if stop_dist > 0 else 30)
	if not arrived and h.buff.stun <= 0:
		var sp: float = h.spd() * (1.02 if goal == "fleeRosh" or goal == "back" else 1.0)
		U.move_toward_pos(h, tpos, dt, sp)
		U.resolve_walls(h)
		h.face = 1.0 if tpos.x >= h.position.x else -1.0

	var vats := Game.buildings.filter(func(x): return x.is_vat and x.team == h.team and not x.dead)
	if not vats.is_empty() and h.candy > 0 and U.dist(h, vats[0]) < Config.DEPOSIT_RADIUS + vats[0].radius:
		Game.deposit(h)


func _try_skills(tgt, D: Dictionary) -> void:
	if tgt == null or (tgt is Object and not is_instance_valid(tgt)) or tgt.dead:
		return
	if randf() > D.use:
		return
	var d := U.dist(h, tgt)
	for k in skill_order:
		var s: Dictionary = h.def.get(k, {})
		if s.is_empty():
			continue
		if h.cd[k] > 0 or h.mana < s.mana or h.buff.silence > 0 or h.buff.stun > 0:
			continue
		var ok := false
		match s.type:
			"blink":
				ok = d > h.atk_range * 0.9 and d < s.dist * 0.95 and h.hp / h.max_hp_now() > 0.4
			"shot":
				ok = d < s.range * 0.9 and d > 180
			"strike", "bash":
				ok = d < s.range * 0.92
			"aoe":
				ok = d < s.radius * 0.85 and _enemies_near(tgt, 200) >= (2 if k == "r" else 1)
			"silence":
				ok = _enemies_near(tgt, s.radius) >= 2
			"heal":
				ok = _allies_hurt() >= (2 if k == "r" else 1)
			"slow":
				ok = _enemies_near(tgt, s.radius) >= 1
			"shield":
				ok = h.hp / h.max_hp_now() < 0.62
			"invis":
				ok = h.hp / h.max_hp_now() > 0.5 and d < 620 and d > 200
			"magnet":
				var n := 0
				for c in Game.candies:
					if U.d2(c.pos.x, c.pos.y, h.position.x, h.position.y) < pow(s.radius, 2):
						n += 1
				ok = n >= 3
			"haste":
				ok = d < 620 or h.candy >= 5
		if ok:
			Skills.cast_skill(h, k, tgt.position)
			return


func _enemies_near(tgt, r: float) -> int:
	var n := 0
	for e in Game.heroes:
		if e.team != h.team and not e.dead and U.d2(e.position.x, e.position.y, tgt.position.x, tgt.position.y) < r * r:
			n += 1
	return n


func _allies_hurt() -> int:
	return Game.heroes.filter(func(a): return a.team == h.team and not a.dead and a.hp < a.max_hp_now() * 0.7).size()


func _nearest_enemy(r: float):
	var best = null
	var bd := r * r
	for e in Game.heroes:
		if e.team == h.team or e.dead or not e.is_targetable(h.team):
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


func _nearest_farmable(r: float):
	var best = null
	var bd := r * r
	for c in Game.creeps:
		if c.neutral or c.team == h.team or c.dead:
			continue
		var d := U.d2(h.position.x, h.position.y, c.position.x, c.position.y)
		if d < bd:
			bd = d
			best = c
	for cp in Game.camps:
		for u in cp.units:
			if u.dead:
				continue
			var d := U.d2(h.position.x, h.position.y, u.position.x, u.position.y)
			if d < bd:
				bd = d
				best = u
	return best


func _shop() -> void:
	var have: Array[String] = h.items
	var want: Array = []
	match h.role:
		"机动":
			want = ["boots", "blink", "blade"]
		"前排":
			want = ["ring", "blade", "boots"]
		"辅助":
			want = ["ring", "ward", "boots"]
		_:
			want = ["blade", "ring", "boots"]
	want.append("ward")
	for id in want:
		if id in have:
			continue
		var it = Config.ITEMS.filter(func(i): return i.id == id)[0]
		if h.gold >= it.cost:
			h.gold -= it.cost
			h.items.append(id)
			repurchase = 26.0
			return
