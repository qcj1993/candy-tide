extends Node
# 糖果暗潮 · 游戏核心（autoload "Game"，移植自 game.js + skills.js + ai.js 规则部分）

signal log_message(text: String, color: Color)
signal round_banner(result: Dictionary)
signal game_over

var state := "menu"
var round_i := 1
var t := 105.0
var diff := 1.0
var round_over_t := 0.0
var game_time := 0.0
var paused := false

var player = null
var heroes: Array = []
var creeps: Array = []
var buildings: Array = []
var camps: Array = []
var candies: Array = []
var roshan = null
var rosh_spawned := false
var rosh_killer := -1

var teams := []
var cam := Vector2(1300, 850)
var shake := 0.0
var wave_t := 0.0
var wave_n := 0
var bush_t := 0.0
var round_result: Dictionary = {}

var fx_root: Node2D = null   # 由战场场景注入
var world: Node2D = null


func player_team() -> int:
	return 0


# ---------- 新游戏 ----------
func new_game(hero_id: String, difficulty := 1.0) -> void:
	diff = difficulty
	round_i = 1
	game_time = 0.0
	teams = []
	for i in range(2):
		teams.append({
			"candy": 0, "total": [0, 0, 0], "round_win": [0, 0, 0],
			"rosh_kills": 0, "wells_killed": 0, "vats_lost": 0, "score": 0,
		})
	_clear_battlefield()

	var pool := Config.HEROES.filter(func(h): return h.id != hero_id)
	pool.shuffle()

	var pdef := Config.hero_by_id(hero_id)
	var b0: Vector2 = Config.team(0).base
	player = Hero.new()
	add_child(player)
	player.setup(pdef, 0, b0 + Vector2(60, 0), true)
	heroes.append(player)

	var allies := [0, 1]
	var enemies := [0, 1, 2, 3]
	for i in range(2):
		var h := Hero.new()
		add_child(h)
		h.setup(pool[i], 0, b0 + Vector2(U.randf_range(-30, 70), 150 if i == 1 else -150), false)
		heroes.append(h)
	var b1: Vector2 = Config.team(1).base
	for i in range(4):
		var h := Hero.new()
		add_child(h)
		h.setup(pool[2 + i], 1, b1 + Vector2(U.randf_range(-70, 30), (i - 1.5) * 110), false)
		heroes.append(h)
	lane_assign(allies, enemies)

	for v in Config.MAP.vats:
		var b := Building.new()
		add_child(b)
		b.setup({"team": v.team, "pos": v.pos, "hp": v.hp, "r": v.r, "is_vat": true,
			"atk": 55.0, "atk_range": 330.0,
			"name": ("夜魇糖罐" if v.team == 1 else "天辉糖罐")})
		buildings.append(b)
	for w in Config.MAP.wells:
		var b := Building.new()
		add_child(b)
		b.setup({"team": w.team, "lane": w.lane, "pos": w.pos, "hp": w.hp, "r": w.r,
			"atk": 40.0, "atk_range": 300.0,
			"name": ("夜魇糖井" if w.team == 1 else "天辉糖井")})
		buildings.append(b)

	for c in Config.MAP.camps:
		var arr: Array = []
		for i in range(c.n):
			var u := Creep.new()
			add_child(u)
			u.setup({
				"team": -1, "neutral": true, "name": "野怪",
				"pos": c.pos + Vector2(U.randf_range(-46, 46), U.randf_range(-40, 40)),
				"home": c.pos, "max_hp": 300.0, "dmg0": 26.0, "spd0": 0.0,
				"range": 120.0, "candy_drop": U.irand(2, 5),
			})
			arr.append(u)
		for u in arr:
			u.camp = arr
		camps.append({"pos": c.pos, "units": arr, "alive": true, "respawn": 0.0})

	cam = player.position
	_start_round(1)
	state = "play"


# 分路：前 2 个己方英雄 + 4 个敌方英雄按序分路，其余随机
func lane_assign(allies: Array, enemies: Array) -> void:
	var idx := 0
	for i in range(2):
		heroes[1 + i].set_meta("lane", allies[i])
	for i in range(4):
		heroes[3 + i].set_meta("lane", enemies[i] % 2)
	for h in heroes:
		if not h.has_meta("lane"):
			h.set_meta("lane", U.irand(0, 1))


func _clear_battlefield() -> void:
	for arr in [heroes, creeps, buildings]:
		for u in arr:
			if is_instance_valid(u):
				u.queue_free()
	heroes.clear()
	creeps.clear()
	buildings.clear()
	camps.clear()
	candies.clear()
	if roshan and is_instance_valid(roshan):
		roshan.queue_free()
	roshan = null
	rosh_spawned = false


func _start_round(n: int) -> void:
	round_i = n
	t = Config.ROUND_TIME
	round_over_t = 0.0
	candies.clear()
	for c in creeps:
		if is_instance_valid(c):
			c.queue_free()
	creeps.clear()
	if roshan and is_instance_valid(roshan):
		roshan.queue_free()
	roshan = null
	rosh_spawned = false
	wave_n = 0
	wave_t = 5.0
	rosh_killer = -1
	bush_t = 2.0
	for b in buildings:
		b.dead = false
		b.hp = b.max_hp0
		b.visible = true
	for c in camps:
		c.alive = true
		c.respawn = 0.0
		for u in c.units:
			u.dead = false
			u.hp = u.max_hp
			u.position = u.home + Vector2(U.randf_range(-40, 40), U.randf_range(-36, 36))
			u.visible = true
	for h in heroes:
		h.dead = false
		h.dead_t = 0.0
		h.candy = 0
		for k in h.buff:
			h.buff[k] = 0.0
		h.level = [1, 9, 15][n - 1]
		h.xp = 0
		var b: Vector2 = Config.team(h.team).base
		h.position = b + Vector2(U.randf_range(-40, 60), U.randf_range(-140, 140))
		h.hp = h.max_hp_now()
		h.mana = h.mana_base
		if h.ai != null:
			h.ai.reset()
	log_msg("第 %d 轮开始 · 等级上限 %d" % [n, Config.LEVEL_CAP[n - 1]], Color("#8fd3ff"))
	log_msg("把糖果送进己方糖罐，小心 45 秒后出场的肉山", Color("#ffd76b"))


# ---------- 击杀 ----------
func kill_unit(u, src) -> void:
	if u.dead:
		return
	u.dead = true
	u.dead_t = 0.0
	match u.kind:
		"hero":
			if u.candy > 0:
				u.drop_candy(true)
			_shake(9)
			log_msg("%s 击杀了 %s·%s" % [src.unit_name if src else "未知",
				Config.team(u.team).short, u.unit_name],
				Color("#ff9a8f") if u.team == 0 else Color("#a8f0a0"))
			if src:
				src.kills += 1
				src.gold += 140 + u.level * 8
				src.gain_xp(120 + u.level * 12)
				fx_ring(u.position, 70, Color.WHITE)
			u.respawn_t = Config.RESPAWN_BASE + u.level * Config.RESPAWN_PER_LVL
			u.hp = 0
			u.visible = false
			if u.is_player:
				# 死亡遮罩由 HUD 处理
				pass
		"creep":
			if u.neutral:
				if src:
					_fly_candy(u.position, src, u.candy_drop)
				for c in camps:
					if u in c.units and c.units.all(func(k): return k.dead):
						c.alive = false
						c.respawn = 26.0
				if src:
					src.gold += 45
					src.gain_xp(45)
			else:
				if src:
					_fly_candy(u.position, src, u.candy_drop)
					src.gold += 30
					src.gain_xp(26)
			u.play_death()
		"bld":
			_shake(14)
			var foe: int = 1 - u.team
			if u.is_vat:
				var steal: int = mini(20, teams[u.team].candy)
				teams[u.team].candy -= steal
				teams[foe].candy += steal
				teams[foe].vats_lost += 1
				log_msg("%s 抢走糖罐 %d 颗糖果！" % [Config.team(foe).short, steal],
					Color("#a8f0a0") if foe == 0 else Color("#ff9a8f"))
				if src:
					src.gold += 260
				u.dead = false
				u.hp = u.max_hp0 * 0.55
			else:
				var got: int = mini(Config.WELL_STEAL, teams[u.team].candy)
				teams[u.team].candy -= got
				teams[foe].candy += got
				teams[foe].wells_killed += 1
				log_msg("%s 摧毁%s糖井，抢夺 %d 颗" % [Config.team(foe).short,
					("夜魇" if u.team == 1 else "天辉"), got],
					Color("#a8f0a0") if foe == 0 else Color("#ff9a8f"))
				if src:
					src.gold += 200
					src.gain_xp(90)
				u.respawn_t = 18.0
				u.visible = false
			fx_boom(u.position, 90, Color("#ffb347"))
		"rosh":
			var tt: int = src.team if (src != null and src.team >= 0) else -1
			if tt >= 0:
				teams[tt].rosh_kills += 1
				teams[tt].candy += 25
				log_msg("%s 击杀肉山！+25 糖果 · %d 结算分" % [Config.team(tt).name, Config.ROSH_SCORE],
					Color("#a8f0a0") if tt == 0 else Color("#ff9a8f"))
				for h in heroes.filter(func(h): return h.team == tt):
					h.gain_xp(220)
					h.gold += 220
			rosh_killer = tt
			roshan.queue_free()
			roshan = null
			fx_boom(u.position, 160, Color("#ff6b6b"))
			_shake(20)


func _fly_candy(p: Vector2, unit, n: int) -> void:
	for i in range(n):
		candies.append({
			"pos": p + Vector2(U.randf_range(-30, 30), U.randf_range(-30, 30)),
			"t": 60.0, "vel": Vector2.ZERO, "fly": unit,
		})


# ---------- 主循环 ----------
func _process(dt: float) -> void:
	if state != "play":
		return
	game_time += dt
	shake = maxf(0.0, shake - dt * 40.0)

	if round_over_t > 0:
		round_over_t -= dt
		if round_over_t <= 0:
			_next_round()
	elif not paused:
		t -= dt
		if t <= 0:
			_end_round()

	# 兵线
	if not paused:
		wave_t -= dt
		if wave_t <= 0 and t > 12:
			wave_t = Config.CREEP_WAVE
			_spawn_wave()
		bush_t -= dt
		if bush_t <= 0:
			bush_t = 9.0
			_spawn_bush()

	# 单位
	for h in heroes:
		if h.dead:
			h.dead_t += dt
			if h.dead_t >= h.respawn_t:
				h.respawn_unit()
				h.visible = true
		else:
			h.tick(dt)
			if h.ai != null and not paused:
				h.ai.think(dt)
	for c in creeps:
		if c.dead:
			continue
		c.tick(dt)
		if not paused:
			preload("res://scripts/creep_ai.gd").creep_ai(c, dt)
	for b in buildings:
		if b.dead:
			b.dead_t += dt
			if b.respawn_t > 0 and b.dead_t >= b.respawn_t:
				b.respawn_unit()
			continue
		b.tick(dt)
		if not paused:
			_building_ai(b, dt)
	for c in camps:
		if not c.alive:
			c.respawn -= dt
			if c.respawn <= 0:
				c.alive = true
				for u in c.units:
					u.dead = false
					u.hp = u.max_hp
					u.visible = true
		for u in c.units:
			if not u.dead:
				u.tick(dt)
				if not paused:
					_neutral_ai(u, dt)

	# 肉山
	if not rosh_spawned and t <= Config.ROSTHAN_AT:
		rosh_spawned = true
		roshan = Roshan.new()
		add_child(roshan)
		roshan.setup(Config.MAP.roshan_pit, round_i)
		pick_rosh_target()
		log_msg("肉山出山！被点名的英雄快交糖或找人接班", Color("#ff7b5e"))
		_shake(12)
	if roshan != null and is_instance_valid(roshan):
		roshan.tick(dt)
		if not paused:
			if roshan.hp < roshan.max_hp_now():
				roshan.hp += roshan.max_hp_now() * 0.004 * dt
			_roshan_ai(roshan, dt)

	_update_candies(dt)
	Skills.skills_update(dt)

	# 镜头
	var k := 1.0 - pow(0.0016, dt)
	cam = cam.lerp(player.position, k)


# ---------- 刷兵 / 糖丛 ----------
func _spawn_bush() -> void:
	if candies.size() > 46:
		return
	var b: Vector2 = U.pick(Config.MAP.bushes)
	for i in range(U.irand(2, 4)):
		candies.append({
			"pos": b + Vector2(U.randf_range(-70, 70), U.randf_range(-60, 60)),
			"t": 26.0, "vel": Vector2.ZERO, "fly": null,
		})
	fx_ring(b, 60, Color("#ffe08a"))


func _spawn_wave() -> void:
	wave_n += 1
	var mul := 1.0 + (round_i - 1) * 0.22 + wave_n * 0.05
	for team_i in [0, 1]:
		for lane in range(2):
			var b: Vector2 = Config.team(team_i).base
			for i in range(3):
				var c := Creep.new()
				add_child(c)
				c.setup({
					"team": team_i, "lane": lane, "wave": wave_n, "name": "小兵",
					"pos": b + Vector2(U.randf_range(-40, 40), (190 if lane == 1 else -190) + U.randf_range(-24, 24)),
					"max_hp": 190.0 * mul, "dmg0": 20.0 * mul, "spd0": 168.0,
					"range": 130.0, "candy_drop": 1,
				})
				creeps.append(c)
			if wave_n % 3 == 0:
				var c := Creep.new()
				add_child(c)
				c.setup({
					"team": team_i, "lane": lane, "wave": wave_n, "name": "肉山宝宝", "baby": true,
					"pos": b + Vector2(U.randf_range(-30, 30), 210 if lane == 1 else -210),
					"max_hp": 620.0 * mul, "dmg0": 46.0 * mul, "spd0": 150.0,
					"range": 150.0, "candy_drop": 2,
				})
				creeps.append(c)


# ---------- 肉山 ----------
func pick_rosh_target() -> void:
	if roshan == null:
		return
	var alive = heroes.filter(func(h): return not h.dead)
	if alive.is_empty():
		return
	var best = null
	var bs := -1e18
	for h in alive:
		var s: float = float(h.candy) + teams[h.team].candy * 0.06
		if roshan.last_victim == h:
			s -= 999
		if roshan.last_team == h.team:
			s -= 30
		if s > bs:
			bs = s
			best = h
	roshan.target = best
	var lead := absi(teams[0].candy - teams[1].candy)
	var t_team: int = best.team if best != null else 0
	roshan.demand = Config.rosh_demand(round_i, lead) + (1 if t_team == 1 else 0)
	roshan.feed = 0
	roshan.enraged = false
	roshan.state = "walk"
	roshan.state_t = 0.0
	if best != null and best.is_player:
		log_msg("肉山盯上了你！交糖或找人接班", Color("#ff5b5b"))
		_shake(6)
	elif best != null:
		log_msg("肉山盯上了 %s" % best.unit_name, Color("#ffb05e"))


func feed_rosh(h) -> bool:
	if roshan == null or roshan.target != h or U.dist(roshan, h) > 220:
		return false
	if h.candy <= 0:
		log_msg("你没有糖果可交！", Color("#ff6b6b"))
		return false
	var n: int = mini(h.candy, roshan.demand - roshan.feed)
	h.candy -= n
	roshan.feed += n
	fx_text(roshan.position + Vector2(0, -60), "-%d 糖" % n, Color("#ffd76b"))
	if roshan.feed >= roshan.demand:
		log_msg("%s 喂饱肉山（%d/%d）" % [Config.team(h.team).short, roshan.feed, roshan.demand],
			Color("#a8f0a0"))
		roshan.last_team = h.team
		roshan.last_victim = h
		pick_rosh_target()
	return true


func transfer_candy(h, p: Vector2) -> void:
	if h.candy <= 0:
		return
	var mates = heroes.filter(func(a): return a != h and not a.dead and a.team == h.team and a.position.distance_to(p) < 160)
	if mates.is_empty():
		return
	var mate = mates[0]
	var n: int = h.candy
	h.candy = 0
	mate.candy += n
	fx_text(mate.position + Vector2(0, -40), "+%d 传球" % n, Color("#8fd3ff"))


func _roshan_ai(r, dt: float) -> void:
	r.state_t -= dt
	if r.enraged:
		if r.target == null or r.target.dead:
			pick_rosh_target()
			if r.target == null:
				return
		var t2 = r.target
		if U.dist(r, t2) > r.atk_range:
			U.move_toward_pos(r, t2.position, dt, r.spd() * 1.28)
			U.resolve_walls(r)
		else:
			_rosh_hit(r, t2)
		return
	if r.target == null or r.target.dead:
		pick_rosh_target()
		return
	var t = r.target
	var d := U.dist(r, t)
	if d > r.atk_range + 20:
		U.move_toward_pos(r, t.position, dt, r.spd())
		U.resolve_walls(r)
		r.aura_t -= dt
		if r.aura_t <= 0 and d < 260:
			r.aura_t = 2.2
			for h in heroes:
				if not h.dead and U.dist(h, r) < 240:
					h.take(60.0 + round_i * 22.0, r)
			fx_ring(r.position, 240, Color("#ff8a5e"))
	else:
		if r.state_t <= 0:
			r.state_t = 1.4
			_rosh_hit(r, t)


func _rosh_hit(r, t) -> void:
	t.take(r.dmg_now() * 0.8, r)
	fx_ring(t.position, 60, Color("#ff6b6b"))
	if t.dead:
		log_msg("肉山处决了 %s！" % t.unit_name, Color("#ff5b5b"))
		if t.is_player:
			_shake(22)
		for m in heroes.filter(func(h): return h.team == t.team and not h.dead):
			m.buff.mark = 20.0
		r.last_team = t.team
		r.last_victim = t
		pick_rosh_target()


func _building_ai(b, dt: float) -> void:
	if b.dmg_base <= 0:
		return
	var tgt = null
	var bd: float = b.atk_range * b.atk_range
	var candidates: Array = []
	candidates.append_array(heroes)
	for c in creeps:
		if not c.neutral:
			candidates.append(c)
	if roshan != null and is_instance_valid(roshan):
		candidates.append(roshan)
	for u in candidates:
		if u.dead or not u.is_targetable(b.team):
			continue
		var d := U.d2(b.position.x, b.position.y, u.position.x, u.position.y)
		if d < bd:
			bd = d
			tgt = u
	if tgt != null:
		b.atk_t -= dt
		if b.atk_t <= 0:
			b.atk_t = 1.1
			tgt.take(b.dmg_base, b)


func _neutral_ai(u, dt: float) -> void:
	var tgt = null
	var bd := 300.0 * 300.0
	for h in heroes:
		if h.dead:
			continue
		var d := U.d2(u.position.x, u.position.y, h.position.x, h.position.y)
		if d < bd:
			bd = d
			tgt = h
	if tgt == null:
		for c in creeps:
			if c.dead:
				continue
			var d := U.d2(u.position.x, u.position.y, c.position.x, c.position.y)
			if d < bd:
				bd = d
				tgt = c
	if tgt != null:
		if U.dist(u, tgt) > u.atk_range:
			U.move_toward_pos(u, tgt.position, dt, 150.0)
		basic_attack(u, tgt)
		for m in u.camp:
			if not m.dead and m != u:
				if U.dist(m, tgt) > m.atk_range:
					U.move_toward_pos(m, tgt.position, dt, 120.0)
				basic_attack(m, tgt)
		return
	if u.hp < u.max_hp:
		u.hp += u.max_hp * 0.05 * dt
	U.move_toward_pos(u, u.home, dt, 90.0)


func basic_attack(a, t) -> void:
	if a.dead or t.dead or a.cd.atk > 0:
		return
	var rr: float = a.atk_range + t.radius
	if U.dist(a, t) > rr:
		return
	a.cd.atk = Config.ATK_CD
	var dmg: float = a.dmg_now() * U.randf_range(0.9, 1.1)
	t.take(dmg, a)
	# 可读性：与玩家相关的普攻给飘字 + 阵营色弹道线
	var a_team: int = a.team if a.team >= 0 else -1
	var mine: bool = ("is_player" in a) and a.is_player
	var involves_player: bool = mine or t == Game.player
	var side_involved: bool = a_team == player_team() or t.team == player_team()
	if involves_player or side_involved:
		var col: Color = Config.team(a_team).color.lightened(0.3) if a_team >= 0 else Color("#e8dfc0")
		fx_text(t.position + Vector2(U.randf_range(-12, 12), -46), str(roundi(dmg)), col)
		if a.atk_range > 170:
			fx_line(a.position + Vector2(0, -16), t.position + Vector2(0, -16), col, 0.15, 2.5)
	if mine:
		fx_ring(t.position, 26, Color.WHITE)


# ---------- 糖果 ----------
func _update_candies(dt: float) -> void:
	var picked: Array = []
	for i in range(candies.size() - 1, -1, -1):
		var c = candies[i]
		c.t -= dt
		var drop := false
		if c.fly != null and is_instance_valid(c.fly) and not c.fly.dead:
			var d := U.candy_move(c, c.fly.position, dt, 620.0)
			if d < 26:
				c.fly.candy += 1
				c.fly.gain_xp(6)
				c.fly.gold += 6
				drop = true
		elif c.fly != null:
			c.fly = null
		if not drop:
			if c.vel != Vector2.ZERO:
				c.pos += c.vel * dt
				c.vel *= 0.9
			if c.t <= 0:
				drop = true
		if not drop:
			for h in heroes:
				if h.dead:
					continue
				if U.d2(c.pos.x, c.pos.y, h.position.x, h.position.y) < 44 * 44:
					h.candy += 1
					h.gain_xp(4)
					h.gold += 5
					drop = true
					break
		if drop:
			candies.remove_at(i)


func deposit(h) -> int:
	if h.dead or h.candy <= 0:
		return 0
	var vats = buildings.filter(func(b): return b.is_vat and b.team == h.team and not b.dead)
	if vats.is_empty():
		return 0
	var vat = vats[0]
	if U.dist(h, vat) > Config.DEPOSIT_RADIUS + vat.radius:
		return 0
	var n: int = h.candy
	h.candy = 0
	teams[h.team].candy += n
	h.deposited += n
	h.gold += n * 12
	h.gain_xp(n * 9)
	fx_ring(vat.position, vat.radius + 30, Config.team(h.team).color)
	fx_text(vat.position + Vector2(0, -70), "+%d" % n, Config.team(h.team).color)
	return n


# ---------- 回合 ----------
func _end_round() -> void:
	var a: int = teams[0].candy
	var b: int = teams[1].candy
	var w := -1 if a == b else (0 if a > b else 1)
	if w >= 0:
		teams[w].round_win[round_i - 1] = 1
	round_result = {"round": round_i, "a": a, "b": b, "w": w}
	round_over_t = 5.2
	log_msg("第 %d 轮结束：天辉 %d · 夜魇 %d%s" % [round_i, a, b,
		"（平局）" if w < 0 else " 胜：" + Config.team(w).name],
		Color("#a8f0a0") if w == 0 else Color("#ff9a8f"))
	for x in buildings:
		x.dead = false
		x.hp = x.max_hp0
	round_banner.emit(round_result)


func _next_round() -> void:
	var r := round_i
	teams[0].total[r - 1] = teams[0].candy
	teams[1].total[r - 1] = teams[1].candy
	if r >= Config.ROUNDS:
		_finish()
		return
	var carry := int(teams[0].candy * 0.35)
	var carry1 := int(teams[1].candy * 0.35)
	_start_round(r + 1)
	teams[0].candy = carry
	teams[1].candy = carry1
	if carry > 0 or carry1 > 0:
		log_msg("上轮优势结转：天辉 +%d · 夜魇 +%d" % [carry, carry1], Color("#8fd3ff"))


func _finish() -> void:
	for tm in teams:
		tm.score = tm.candy * Config.SCORE_PER_CANDY + tm.rosh_kills * Config.ROSH_SCORE \
			+ tm.round_win.count(1) * 120 + tm.wells_killed * 30 - tm.vats_lost * 60
	state = "over"
	game_over.emit()


# ---------- 特效 / 日志（由战场场景实现具体渲染） ----------
func log_msg(text: String, color := Color.WHITE) -> void:
	log_message.emit(text, color)


func fx_ring(p: Vector2, r: float, color: Color) -> void:
	if fx_root != null:
		fx_root.spawn_ring(p, r, color)


func fx_boom(p: Vector2, r: float, color: Color) -> void:
	if fx_root != null:
		fx_root.spawn_boom(p, r, color)


func fx_line(a: Vector2, b: Vector2, color: Color, life := 0.16, w := 2.5) -> void:
	if fx_root != null:
		fx_root.spawn_line(a, b, color, life, w)


func fx_text(p: Vector2, text: String, color: Color) -> void:
	if fx_root != null:
		fx_root.spawn_text(p, text, color)


func _shake(v: float) -> void:
	shake = maxf(shake, v)
