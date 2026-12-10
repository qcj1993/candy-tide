extends Node
# 糖果暗潮 · 游戏核心（autoload "Game"）—— PVE 波次守家（对标夜魇暗潮核心循环）
# 玩家 + 3 AI 队友守卫中央糖果基地；糖果军团从右侧 3 路按波次进攻；
# 击杀掉糖果 → 波间商店买升级；每 5 波一个 BOSS；守满 TOTAL_WAVES 波胜利。

signal log_message(text: String, color: Color)
signal round_banner(result: Dictionary)
signal game_over

var state := "menu"
var round_i := 0                 # 当前波次（0 = 尚未开打）
var phase := "inter"             # inter = 备战/商店, wave = 交战中
var t := 0.0                     # 本阶段剩余秒数
var diff := 1.0
var game_time := 0.0
var paused := false

var player = null
var heroes: Array = []           # 守方 4 英雄（team 0）
var creeps: Array = []           # 敌兵 + 野怪
var buildings: Array = []        # 基地 + 糖塔（team 0）
var camps: Array = []
var candies: Array = []
var roshan = null                # 复用为波次 BOSS「糖果海妖」
var rosh_spawned := false

var base = null                  # 基地建筑引用
var candy_total := 0             # 累计获得糖果（计分用）
var boss_wave := 0

var cam := Vector2(1300, 850)
var shake := 0.0
var bush_t := 0.0
var round_result: Dictionary = {}

var fx_root: Node2D = null   # 由战场场景注入
var world: Node2D = null


func player_team() -> int:
	return 0


# ---------- 新游戏 ----------
func new_game(hero_id: String, difficulty := 1.0) -> void:
	diff = difficulty
	round_i = 0
	game_time = 0.0
	candy_total = 0
	boss_wave = 0
	_clear_battlefield()

	var pool := Config.HEROES.filter(func(h): return h.id != hero_id)
	pool.shuffle()

	var pdef := Config.hero_by_id(hero_id)
	var b0: Vector2 = Config.team(0).base
	player = Hero.new()
	add_child(player)
	player.setup(pdef, 0, b0 + Vector2(-120, 0), true)
	heroes.append(player)
	for i in range(3):
		var h := Hero.new()
		add_child(h)
		h.setup(pool[i], 0, b0 + Vector2(U.randf_range(-180, -60), (i - 1) * 110), false)
		heroes.append(h)

	# 基地
	base = Building.new()
	add_child(base)
	var bd: Dictionary = Config.MAP.base
	base.setup({"team": 0, "pos": bd.pos, "hp": bd.hp, "r": bd.r, "is_vat": true,
		"atk": 0.0, "atk_range": 0.0, "name": "糖果基地"})
	buildings.append(base)
	# 糖塔
	for i in range(Config.TOWERS.size()):
		var td: Dictionary = Config.TOWERS[i]
		var tw := Building.new()
		add_child(tw)
		tw.setup({"team": 0, "pos": td.pos, "hp": 1300.0, "r": 40.0, "is_vat": false,
			"atk": 65.0, "atk_range": 340.0, "name": "糖塔 %d" % (i + 1), "lane": td.lane})
		buildings.append(tw)

	for c in Config.MAP.camps:
		var arr: Array = []
		for i in range(c.n):
			var u := Creep.new()
			add_child(u)
			u.setup({
				"team": -1, "neutral": true, "name": "野怪",
				"pos": c.pos + Vector2(U.randf_range(-46, 46), U.randf_range(-40, 40)),
				"home": c.pos, "max_hp": 320.0, "dmg0": 28.0, "spd0": 0.0,
				"range": 120.0, "candy_drop": U.irand(2, 5),
			})
			arr.append(u)
		for u in arr:
			u.camp = arr
		camps.append({"pos": c.pos, "units": arr, "alive": true, "respawn": 0.0})

	cam = player.position
	state = "play"
	_start_intermission(Config.FIRST_INTERMISSION)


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
	base = null


# ---------- 波次流程 ----------
func _start_intermission(dur: float) -> void:
	phase = "inter"
	t = dur
	round_i += 1
	# 清场残余敌兵
	for c in creeps:
		if is_instance_valid(c) and not c.neutral:
			c.queue_free()
	creeps = creeps.filter(func(c): return is_instance_valid(c) and c.neutral)
	if roshan != null and is_instance_valid(roshan):
		roshan.queue_free()
	roshan = null
	rosh_spawned = false
	# 英雄状态恢复 + 升级
	for h in heroes:
		h.dead = false
		h.dead_t = 0.0
		for k in h.buff:
			h.buff[k] = 0.0
		h.position = Config.team(0).base + Vector2(U.randf_range(-160, -40), U.randf_range(-140, 140))
		h.hp = h.max_hp_now()
		h.mana = h.mana_base
		h.gain_xp(150.0 + round_i * 40.0)
		if h.ai != null:
			h.ai.reset()
	# 糖塔修复
	for b in buildings:
		if not b.is_vat:
			b.dead = false
			b.hp = b.max_hp0
			b.visible = true
	bush_t = 2.0
	var is_boss: bool = round_i % Config.BOSS_EVERY == 0
	log_msg("第 %d 波备战！%s 商店已开（按 B 购买升级）" % [round_i,
		"⚠ 本波有 BOSS 糖果海妖！" if is_boss else ""],
		Color("#ff8a6b") if is_boss else Color("#8fd3ff"))


func _start_wave() -> void:
	phase = "wave"
	t = 0.0
	var is_boss: bool = round_i % Config.BOSS_EVERY == 0
	log_msg("第 %d 波 · 糖果军团进攻！" % round_i, Color("#ff9a8f"))
	_shake(5)
	# 3 路刷兵
	for lane in range(Config.LANES.size()):
		_spawn_lane_wave(lane, is_boss)
	if is_boss:
		boss_wave = round_i
		roshan = Roshan.new()
		add_child(roshan)
		roshan.setup(Config.MAP.boss_spawn, round_i)
		roshan.unit_name = "糖果海妖"
		rosh_spawned = true
		pick_rosh_target()
		log_msg("BOSS 糖果海妖登场！优先集火它！", Color("#ff5b5b"))
		_shake(16)


func _spawn_lane_wave(lane: int, is_boss: bool) -> void:
	var w := round_i
	var mul: float = (1.0 + w * 0.16) * diff
	var n := 4 + int(w * 0.8)
	var start: Vector2 = Config.LANES[lane][0]
	for i in range(n):
		var c := Creep.new()
		add_child(c)
		c.setup({
			"team": 1, "lane": lane, "wave": w, "name": "糖潮小兵",
			"pos": start + Vector2(U.randf_range(-50, 10), U.randf_range(-40, 40) + i * 26.0),
			"max_hp": 170.0 * mul, "dmg0": 18.0 * mul, "spd0": 150.0 + minf(40.0, w * 2.0),
			"range": 130.0, "candy_drop": 1,
		})
		creeps.append(c)
	if w % 2 == 0:
		for i in range(1 + w / 4):
			var c := Creep.new()
			add_child(c)
			c.setup({
				"team": 1, "lane": lane, "wave": w, "name": "糖甲巨兽", "baby": true,
				"pos": start + Vector2(U.randf_range(-40, 0), U.randf_range(-30, 30)),
				"max_hp": 700.0 * mul, "dmg0": 44.0 * mul, "spd0": 128.0,
				"range": 150.0, "candy_drop": 3,
			})
			creeps.append(c)


func _end_wave() -> void:
	var reward := 6 + round_i * 2
	teams_candy_bonus(reward)
	round_result = {"round": round_i, "a": candy_total, "b": 0, "w": 0}
	log_msg("第 %d 波守住了！全队 +%d 糖果" % [round_i, reward], Color("#a8f0a0"))
	round_banner.emit(round_result)
	if round_i >= Config.TOTAL_WAVES:
		_finish(true)
		return
	_start_intermission(Config.INTERMISSION)


func teams_candy_bonus(n: int) -> void:
	# 波次奖励直接均分给全体英雄随身糖果
	for h in heroes:
		h.candy += int(n / heroes.size())


# ---------- 击杀 ----------
func kill_unit(u, src) -> void:
	if u.dead:
		return
	u.dead = true
	u.dead_t = 0.0
	match u.kind:
		"hero":
			_shake(9)
			log_msg("%s 阵亡！%.0f 秒后复活" % [u.unit_name, Config.RESPAWN_BASE + u.level * Config.RESPAWN_PER_LVL],
				Color("#ff9a8f"))
			u.respawn_t = Config.RESPAWN_BASE + u.level * Config.RESPAWN_PER_LVL
			u.hp = 0
			u.visible = false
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
					src.gain_xp(50)
			else:
				# 敌兵：糖果直接飞向击杀者
				if src:
					_fly_candy(u.position, src, u.candy_drop)
					src.gold += 30
					src.gain_xp(30)
				else:
					_fly_candy(u.position, null, u.candy_drop)
			u.play_death()
		"bld":
			_shake(14)
			fx_boom(u.position, 110, Color("#ffb347"))
			if u.is_vat:
				log_msg("糖果基地被摧毁……防线失守", Color("#ff5b5b"))
				_finish(false)
			else:
				log_msg("%s 被摧毁！波间会自动重建" % u.unit_name, Color("#ffab6b"))
		"rosh":
			candy_total += 30
			for h in heroes:
				h.candy += 8
				h.gain_xp(260)
				h.gold += 240
			log_msg("击败糖果海妖！全队 +8 糖果 +260 经验", Color("#a8f0a0"))
			roshan.queue_free()
			roshan = null
			fx_boom(u.position, 180, Color("#ff6b6b"))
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

	if not paused:
		t -= dt
		if phase == "inter" and t <= 0:
			_start_wave()
		elif phase == "wave":
			var hostiles := 0
			for c in creeps:
				if not c.dead and not c.neutral:
					hostiles += 1
			if roshan != null and is_instance_valid(roshan) and not roshan.dead:
				hostiles += 1
			if hostiles == 0:
				_end_wave()

	# 糖丛刷糖（波次期间持续）
	if phase == "wave":
		bush_t -= dt
		if bush_t <= 0:
			bush_t = 8.0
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
			continue
		b.tick(dt)
		if not paused:
			_building_ai(b, dt)

	# 单位分离：同场单位圆形推挤，避免敌兵叠成一个点
	var solids: Array = []
	for c in creeps:
		if not c.dead:
			solids.append(c)
	for h in heroes:
		if not h.dead:
			solids.append(h)
	U.separate(solids)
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

	# BOSS
	if roshan != null and is_instance_valid(roshan):
		roshan.tick(dt)
		if not paused and not roshan.dead:
			_roshan_ai(roshan, dt)

	_update_candies(dt)
	Skills.skills_update(dt)

	# 镜头
	var k := 1.0 - pow(0.0016, dt)
	cam = cam.lerp(player.position, k)


# ---------- 刷糖丛 ----------
func _spawn_bush() -> void:
	if candies.size() > 40:
		return
	var b: Vector2 = U.pick(Config.MAP.bushes)
	for i in range(U.irand(2, 4)):
		candies.append({
			"pos": b + Vector2(U.randf_range(-70, 70), U.randf_range(-60, 60)),
			"t": 26.0, "vel": Vector2.ZERO, "fly": null,
		})
	fx_ring(b, 60, Color("#ffe08a"))


# ---------- BOSS（复用肉山框架：点名追击 + 范围光环） ----------
func pick_rosh_target() -> void:
	if roshan == null:
		return
	var alive = heroes.filter(func(h): return not h.dead)
	if alive.is_empty():
		return
	var best = null
	var bs := -1e18
	for h in alive:
		var s: float = float(h.candy) + h.level * 2.0
		if roshan.last_victim == h:
			s -= 999
		if s > bs:
			bs = s
			best = h
	roshan.target = best
	roshan.enraged = false
	roshan.state = "walk"
	roshan.state_t = 0.0
	if best != null and best.is_player:
		log_msg("糖果海妖盯上了你！跑起来！", Color("#ff5b5b"))
		_shake(6)
	elif best != null:
		log_msg("糖果海妖盯上了 %s" % best.unit_name, Color("#ffb05e"))


func _roshan_ai(r, dt: float) -> void:
	r.state_t -= dt
	if r.target == null or r.target.dead:
		pick_rosh_target()
		if r.target == null:
			return
	var t = r.target
	var d := U.dist(r, t)
	# 砸地：周期对周围所有英雄造成范围伤害+眩晕
	r.slam_t -= dt
	if r.slam_t <= 0:
		r.slam_t = 7.0
		_shake(12)
		fx_ring(r.position, 300, Color("#ff5b3b"))
		fx_ring(r.position, 180, Color("#ffb05e"))
		for h in heroes:
			if not h.dead and U.dist(h, r) < 300 + h.radius:
				h.take(60.0 + boss_wave * 10.0, r)
				h.do_stun(0.8)
	# 召唤：定期从小兵群补一波（增强压力，暗潮 BOSS 带小怪）
	r.summon_t -= dt
	if r.summon_t <= 0:
		r.summon_t = 14.0
		_summon_minions(r)
	if d > r.atk_range + 20:
		U.move_toward_pos(r, t.position, dt, r.spd())
		U.resolve_walls(r)
		r.aura_t -= dt
		if r.aura_t <= 0 and d < 260:
			r.aura_t = 2.2
			for h in heroes:
				if not h.dead and U.dist(h, r) < 240:
					h.take(50.0 + boss_wave * 8.0, r)
			fx_ring(r.position, 240, Color("#ff8a5e"))
	else:
		if r.state_t <= 0:
			r.state_t = 1.4
			_rosh_hit(r, t)


func _summon_minions(r) -> void:
	# 在 BOSS 身边召唤 2 个护卫小兵（走 BOSS 所在的中路）
	var n := 2 + int(boss_wave / 10)
	var w := boss_wave
	var mul: float = (1.0 + w * 0.16) * diff
	for i in range(n):
		var c := Creep.new()
		add_child(c)
		c.setup({
			"team": 1, "lane": 1, "wave": w, "name": "海妖护卫",
			"pos": r.position + Vector2(U.randf_range(-70, 70), U.randf_range(-70, 70)),
			"max_hp": 170.0 * mul, "dmg0": 18.0 * mul, "spd0": 150.0,
			"range": 130.0, "candy_drop": 1,
		})
		c.wp = 1  # 从中路段切入
		creeps.append(c)
	fx_ring(r.position, 90, Color("#c58cff"))
	log_msg("糖果海妖召唤了 %d 个护卫！" % n, Color("#c58cff"))


func _rosh_hit(r, t) -> void:
	t.take(r.dmg_now() * 0.8, r)
	fx_ring(t.position, 60, Color("#ff6b6b"))
	if t.dead:
		log_msg("糖果海妖处决了 %s！" % t.unit_name, Color("#ff5b5b"))
		r.last_victim = t
		pick_rosh_target()


# ---------- 糖塔 / 基地 AI ----------
func _building_ai(b, dt: float) -> void:
	if b.dmg_base <= 0:
		return
	var tgt = null
	var bd: float = b.atk_range * b.atk_range
	var candidates: Array = []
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
			var tower_lv := 0
			for h in heroes:
				tower_lv += h.up("tower")
			var dmg: float = b.dmg_base * (1.0 + 0.25 * float(tower_lv))
			tgt.take(dmg, b)
			if fx_root != null and tgt is Creep and not (tgt as Creep).neutral:
				fx_line(b.position + Vector2(0, -30), tgt.position + Vector2(0, -16),
					Color(0.55, 0.9, 1.0, 0.9), 0.12, 2.0)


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
			if c.dead or c.neutral:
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
	var arange: float = a.atk_range_now() if "atk_range_now" in a else a.atk_range
	var rr: float = arange + t.radius
	if U.dist(a, t) > rr:
		return
	a.cd.atk = a.atk_cd() if "atk_cd" in a else Config.ATK_CD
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
		else:
			# 近战挥砍：短促斜劈线 + 命中点火花
			var mid: Vector2 = (a.position + t.position) * 0.5
			var dir: Vector2 = (t.position - a.position).normalized()
			var perp := Vector2(-dir.y, dir.x) * 14.0
			fx_line(mid - perp - dir * 10.0, mid + perp + dir * 10.0, col.lightened(0.35), 0.13, 3.5)
			fx_ring(t.position + Vector2(0, -10), 20, col)
	if mine:
		fx_ring(t.position, 26, Color.WHITE)


# ---------- 糖果 ----------
func _update_candies(dt: float) -> void:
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
				candy_total += 1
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
					candy_total += 1
					drop = true
					break
		if drop:
			candies.remove_at(i)


# ---------- 升级商店（波间，任意位置可用） ----------
func buy_upgrade(uid: String) -> bool:
	var p = player
	if p == null:
		return false
	var list := Config.UPGRADES.filter(func(u): return u.id == uid)
	if list.is_empty():
		return false
	var udef: Dictionary = list[0]
	var lv: int = p.up(uid)
	if lv >= udef.costs.size():
		log_msg("%s 已满级" % udef.name, Color("#ffd76b"))
		return false
	var cost: int = udef.costs[lv]
	if p.candy < cost:
		log_msg("糖果不足（需 %d，你有 %d）" % [cost, p.candy], Color("#ff6b6b"))
		return false
	p.candy -= cost
	p.upg[uid] = lv + 1
	if uid == "hp":
		p.hp += 140.0
	log_msg("升级 %s → Lv%d" % [udef.name, lv + 1], Color("#9fe89a"))
	fx_ring(p.position, 50, Color("#ffd76b"))
	return true


# ---------- 胜负 ----------
func _finish(win: bool) -> void:
	state = "over"
	round_result = {"win": win, "waves": round_i, "candy": candy_total}
	if win:
		log_msg("守住了全部 %d 波！糖果基地固若金汤！" % Config.TOTAL_WAVES, Color("#ffd76b"))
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
